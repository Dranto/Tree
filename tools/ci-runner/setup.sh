#!/usr/bin/env bash
## Installe sur une machine Linux à nous (Ubuntu 24.04) plusieurs runners GitHub Actions pour la CI.
# Voir docs/ci-runners.md. À lancer une fois, en root, sur la machine neuve ; relançable sans danger.
#
#   sudo tools/ci-runner/setup.sh                          # paquets, utilisateurs, Godot (sans runner)
#   sudo RUNNER_TOKEN=XXXX tools/ci-runner/setup.sh        # + inscrit et démarre les runners
#
# Chaque runner a son propre utilisateur Unix (runner1, runner2…) : son HOME, donc son user:// de
# Godot et ses caches, ne se mélange pas avec ceux des autres jobs qui tournent en même temps.
# Chaque runner a aussi ses propres cœurs (CPUAffinity) : un banc de performance n'est pas faussé
# par un test visuel voisin.
#
# RUNNERS : nombre de runners (par défaut : un pour CORES_PAR_RUNNER cœurs logiques). Avec plus de
# runners que de tranches de cœurs, les runners se partagent les tranches (runner 5 avec runner 1…) :
# chaque job voit toujours CORES_PAR_RUNNER cœurs (nproc), un job seul va aussi vite, et la file
# d'attente disparaît ; deux jobs sur la même tranche vont chacun moins vite.
# RUNNER_TOKEN : jeton d'inscription à usage unique (Settings > Actions > Runners > New self-hosted
# runner, ou l'API registration-token), valable une heure. Il n'est écrit nulle part.
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "À lancer en root (sudo)"; exit 1; }
REPO_URL="${REPO_URL:-https://github.com/Dranto/Tree}"
LABELS="${RUNNER_LABELS:-ci}"
PREFIX="${RUNNER_PREFIX:-$(hostname -s)}"
GODOT_VERSION="${GODOT_VERSION:-4.7-stable}"
CORES=$(nproc)
CORES_PAR_RUNNER="${CORES_PAR_RUNNER:-4}"
RUNNERS="${RUNNERS:-$(( CORES / CORES_PAR_RUNNER ))}"
[ "$RUNNERS" -ge 1 ] || RUNNERS=1
export DEBIAN_FRONTEND=noninteractive

echo "== Paquets ($CORES cœurs, $RUNNERS runners de $CORES_PAR_RUNNER cœurs)"
apt-get update -q
apt-get install -yq curl ca-certificates unzip git jq python3 xvfb xauth ffmpeg mesa-utils \
  gh libgl1-mesa-dri libglx-mesa0 libegl1 libvulkan1 libicu74 libkrb5-3 zlib1g

# Le runner officiel, téléchargé une fois et copié pour chaque utilisateur.
ver=$(curl -fsSL https://api.github.com/repos/actions/runner/releases/latest | jq -r .tag_name | sed 's/^v//')
tgz=/opt/actions-runner-$ver.tgz
[ -f "$tgz" ] || curl -fsSL -o "$tgz" "https://github.com/actions/runner/releases/download/v$ver/actions-runner-linux-x64-$ver.tar.gz"

for i in $(seq 1 "$RUNNERS"); do
  user="runner$i"
  first=$(( ((i - 1) * CORES_PAR_RUNNER) % (CORES - CORES % CORES_PAR_RUNNER) ))
  last=$(( first + CORES_PAR_RUNNER - 1 ))
  echo "== $user (cœurs $first-$last)"
  id "$user" >/dev/null 2>&1 || useradd -m -s /bin/bash "$user"

  # Godot, au même endroit que tools/godot.sh (le cache de la CI le retrouve ensuite).
  sudo -u "$user" -H bash -c "
    set -e
    c=\$HOME/.cache/godot/$GODOT_VERSION
    b=\$c/Godot_v${GODOT_VERSION}_linux.x86_64
    if [ ! -x \"\$b\" ]; then
      mkdir -p \"\$c\"
      curl -fsSL --retry 3 -o \"\$c/godot.zip\" https://github.com/godotengine/godot-builds/releases/download/$GODOT_VERSION/Godot_v${GODOT_VERSION}_linux.x86_64.zip
      unzip -oq \"\$c/godot.zip\" -d \"\$c\" && rm -f \"\$c/godot.zip\" && chmod +x \"\$b\"
    fi
  "

  rdir="/home/$user/actions-runner"
  if [ ! -f "$rdir/.runner" ]; then
    if [ -z "${RUNNER_TOKEN:-}" ]; then
      echo "Pas de RUNNER_TOKEN : $user non inscrit"; continue
    fi
    sudo -u "$user" -H bash -c "
      set -e
      mkdir -p '$rdir' && cd '$rdir'
      tar xzf '$tgz'
      ./config.sh --unattended --url '$REPO_URL' --token '$RUNNER_TOKEN' --name '$PREFIX-$i' \
        --labels '$LABELS' --work _work --replace
    "
  fi

  # Service systemd à nous (plutôt que svc.sh) pour fixer les cœurs du runner.
  cat > "/etc/systemd/system/ci-runner-$i.service" <<UNIT
[Unit]
Description=Runner GitHub Actions $i (cœurs $first-$last)
After=network-online.target
Wants=network-online.target
[Service]
User=$user
WorkingDirectory=$rdir
ExecStart=$rdir/run.sh
CPUAffinity=$first-$last
Restart=always
RestartSec=10
KillMode=process
KillSignal=SIGTERM
TimeoutStopSec=5min
[Install]
WantedBy=multi-user.target
UNIT
done

# Ménage : les dossiers de travail des runners grossissent (checkouts, builds).
cat > /etc/cron.daily/ci-runner-menage <<'CRON'
#!/bin/sh
find /home/runner*/actions-runner/_work -mindepth 2 -maxdepth 2 -type d -mtime +3 -exec rm -rf {} + 2>/dev/null || true
CRON
chmod 755 /etc/cron.daily/ci-runner-menage

systemctl daemon-reload
for i in $(seq 1 "$RUNNERS"); do
  [ -f "/home/runner$i/actions-runner/.runner" ] && systemctl enable --now "ci-runner-$i.service"
done
echo
echo "Fini. État : systemctl status 'ci-runner-*'  ·  Runners : Settings > Actions > Runners"

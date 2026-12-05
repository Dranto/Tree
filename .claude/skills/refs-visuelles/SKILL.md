---
name: refs-visuelles
description: Régénérer ou reprendre les références des tests visuels d'Arborescence après un changement d'image voulu ou un rebase (refs-from-ci --in-ci, --update, scénario seul).
---
# Références des tests visuels

Un changement graphique voulu se livre **avec** ses références régénérées.

- **Un scénario seul, en local** (rapide) : `TEST_ONLY=<scénario> tools/visual-tests.sh`, puis
  `TEST_ONLY=<scénario> tools/visual-tests.sh --update` si l'écart est voulu. Les scénarios et
  leur poids sont dans `tools/visual-tests.sh`.
- **Après un rebase ou une fusion de develop** (préféré, le rendu de la CI fait foi) :
  ```
  git push
  tools/refs-from-ci.sh --in-ci        # ≈ 5 min, commite sur ci-refs/<branche>
  tools/refs-from-ci.sh --pull         # une fois le run fini
  git push
  ```
  Regarder les images avant de pousser. Ne pas supprimer `ci-refs/<branche>` (le proxy refuse).
- `tools/visual-tests.sh --update` complet en local : ≈ 10 min et réécrit tout (le rendu du
  conteneur diffère un peu de celui de la CI) ; à éviter sauf demande.
- Les artefacts GitHub (captures, `rapport.html`) sont injoignables depuis une session cloud :
  seul `--in-ci` puis `--pull` marche ici.

Pour la porte visuelle (petit ou grand changement) : skill `pr-develop`. Détails : `docs/ci.md`.

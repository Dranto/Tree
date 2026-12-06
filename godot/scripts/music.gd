## Musique dynamique en couches et ambiance sonore.
##
## Chaque région (et le monde, « ») a jusqu'à cinq couches de 24 s générées par le code (music_synth.gd) :
## sombre et lumineux (exploration, mélangées selon la vie du sol), combat (percussions et basse, ajoutées
## quand des Flétris sont proches), coeur (pendant le siège d'un Cœur) et boss (thème du boss, seul).
## Toutes les couches ont la même boucle et partent toujours au même point de l'horloge musicale : elles
## restent en phase, et passer de l'une à l'autre n'est qu'un fondu de volume, sans coupure ni silence.
## Une couche inaudible est arrêtée (rien à mixer) et relancée en phase quand elle remonte.
##
## L'ambiance sonore (vent, eau, oiseaux…) suit la même logique sur le bus « Ambiance » : une nappe de
## terre morte et une de terre vivante par région (assets/ambience/).
##
## Appels du jeu : set_mood(vie, région), set_combat(0 à 1), set_heart(0 à 1), set_boss(vrai/faux),
## duck(part) pour baisser un instant la musique sous un grand bruitage, follow_boss(arène) à chaque pas.
##
## Musiques de boss faites à la main (boss_track.gd, assets/music/hand/) : quand le boss du combat en a
## une, elle joue seule à la place des couches du code, qui se taisent (HAND_FADE, HAND_WORLD_OUT) ;
## l'ambiance descend à BED_HAND à l'approche, et se tait au combat (BED_BOSS). Un boss sans morceau garde la couche « boss » du code.
extends Node

const BUS := "Musique" # i18n: non (bus audio)
const AMB_BUS := "Ambiance" # i18n: non (bus audio)
const SfxScript = preload("res://scripts/sfx.gd")
const BossTrack = preload("res://scripts/boss_track.gd")
const RegionAudio = preload("res://scripts/region_audio.gd")
const Harmony = preload("res://scripts/harmony.gd")
## Durée des couches de musique (music_synth.gd › LOOP) ; les nappes d'ambiance bouclent sur 12 s.
const LOOP := 24.0
## Vitesses des fondus (part du mélange par seconde).
const REGION_FADE := 0.5
## Changement de région : chaque région a sa gamme, donc les deux musiques ne se chevauchent presque pas.
## L'ancienne s'éteint d'abord (REGION_OUT, part par seconde) ; la nouvelle ne monte qu'une fois l'ancienne
## sous REGION_OVERLAP (-16 dB environ). Une région n'est prise qu'après REGION_HOLD s de suite (on longe une
## frontière sans que la musique hésite).
const REGION_OUT := 1.0
const REGION_OVERLAP := 0.1
const REGION_HOLD := 0.8
const MIX_FADE := 0.5
const COMBAT_IN := 1.2
const COMBAT_OUT := 0.25
## Le combat reste dans la musique quelques secondes après le dernier Flétri proche (pas de va-et-vient).
const COMBAT_HOLD := 4.0
const HEART_FADE := 0.6
const BOSS_FADE := 0.8
## Fondu croisé (s) entre la musique du monde (couches du code) et un morceau de boss fait à la main :
## le monde s'efface pendant que le morceau monte (boss_track.gd › FADE_IN), sans rupture.
const HAND_FADE := 3.0
## … mais quand le morceau n'est pas dans la gamme de la région, le monde s'efface en HAND_FADE_CLASH s
## (les deux gammes ne s'entendent presque pas ensemble).
const HAND_FADE_CLASH := 0.8
const DUCK_RECOVER := 0.7
const SILENT_DB := -60.0
## Pendant un combat de boss (finale comprise), l'ambiance sonore se tait tout à fait : seuls restent la
## musique du boss et les bruitages (choix d'Antoine, 28/11).
const BED_BOSS := 0.0
## Sous un morceau de boss fait à la main (approche comprise), la musique du monde s'est tue quand le
## morceau a pris HAND_WORLD_OUT de sa part, et l'ambiance ne garde que BED_HAND de son volume.
const HAND_WORLD_OUT := 0.6
## … et dès HAND_WORLD_OUT_CLASH quand le morceau n'est pas dans la gamme de la région (la Mère-Ronce en
## la mineur sur le ré mineur de Ronce) : à l'approche de l'arène, les deux gammes ne s'entendent presque
## pas ensemble, et les bruitages passent sur la gamme du morceau dès qu'il domine (harmony).
const HAND_WORLD_OUT_CLASH := 0.15
const BED_HAND := 0.15

var enabled := true
var started := false
## Mélange visé et actuel entre sombre (0) et lumineux (1).
var target := 0.0
var mix := 0.0
var combat_target := 0.0
var combat := 0.0
var heart_target := 0.0
var heart := 0.0
var boss_target := 0.0
var boss := 0.0
var duck_gain := 1.0
var _combat_hold := 0.0
## Région dont on entend la musique ("" : le monde) et région de l'ambiance.
var region := ""
var bed_region := ""
## Région demandée par le jeu, pas encore prise (REGION_HOLD), et depuis combien de temps.
var _pending := ""
var _pending_t := 0.0
## Groupes de couches : id ("" : le monde) -> {"players": {couche: AudioStreamPlayer}, "gain": 0 à 1}.
var groups: Dictionary = {}
## Nappes d'ambiance : id -> {"players": {"mort": …, "vif": …}, "gain": 0 à 1}.
var beds: Dictionary = {}
## Position dans la boucle (s), recalée sur une couche qui joue.
var clock := 0.0
var _missing: Dictionary = {}
## Lecteur des morceaux de boss faits à la main, et part (0 à 1) dont ils remplacent les couches du code.
var hand: Node
var hand_k := 0.0
## Écran ouvert par-dessus le jeu (Arbre, carte, pause…) : la musique et l'ambiance passent derrière une
## cloison (filtre passe-bas doux sur leurs deux bus), comme entendues à travers la page.
const MUFFLE_HZ := 1400.0
const MUFFLE_OPEN_HZ := 20000.0
const MUFFLE_FADE := 4.0 # par seconde : ~0,25 s pour fermer ou rouvrir
var _muffle_by: Dictionary = {}
var muffle := 0.0 # 0 = rien, 1 = filtre complet


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	enabled = not SfxScript.is_silent_run()
	SfxScript.ensure_bus(BUS)
	SfxScript.ensure_bus(AMB_BUS)
	for bus in [BUS, AMB_BUS]:
		var i := AudioServer.get_bus_index(bus)
		if i >= 0 and _muffle_effect(i) < 0:
			var fx := AudioEffectLowPassFilter.new()
			fx.cutoff_hz = MUFFLE_OPEN_HZ
			AudioServer.add_bus_effect(i, fx)
			AudioServer.set_bus_effect_enabled(i, AudioServer.get_bus_effect_count(i) - 1, false)
	if not enabled:
		return
	hand = BossTrack.new()
	add_child(hand)
	_ensure_group("")
	_ensure_bed("")
	groups[""]["gain"] = 1.0
	beds[""]["gain"] = 1.0


## Garde la compatibilité avec les tests qui ajoutent des régions : rien à précharger, tout se crée à la demande.
func refresh_regions() -> void:
	_missing.clear()


func _ensure_group(id: String) -> bool:
	if groups.has(id):
		return true
	if _missing.has("m" + id):
		return false
	var style := {} if id == "" else RegionAudio.music_style(id)
	if id != "" and style.is_empty():
		_missing["m" + id] = true
		return false
	var players := {}
	for layer in RegionAudio.music_layers(style):
		var p := _layer(RegionAudio.music_path(id, layer), BUS)
		if p != null:
			players[layer] = p
	if players.is_empty():
		_missing["m" + id] = true
		return false
	groups[id] = {"players": players, "gain": 0.0}
	return true


func _ensure_bed(id: String) -> bool:
	if beds.has(id):
		return true
	if _missing.has("b" + id):
		return false
	if id != "" and RegionAudio.bed(id).is_empty():
		_missing["b" + id] = true
		return false
	var players := {}
	for file in RegionAudio.BED_STATES:
		var p := _layer(RegionAudio.bed_path(id, file), AMB_BUS)
		if p != null:
			players[file] = p
	if players.is_empty():
		_missing["b" + id] = true
		return false
	beds[id] = {"players": players, "gain": 0.0}
	return true


## Lecteur d'une piste en boucle (null si le fichier manque).
func _layer(path: String, bus: String) -> AudioStreamPlayer:
	if not ResourceLoader.exists(path) and not FileAccess.file_exists(path):
		return null
	var s := SfxScript.load_wav(path)
	if s == null:
		return null
	s = s.duplicate()
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(round(s.get_length() * s.mix_rate))
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.stream = s
	p.volume_db = SILENT_DB
	add_child(p)
	return p


## Lance la musique (sans effet si elle joue déjà).
func start() -> void:
	if not enabled or started:
		return
	started = true
	_apply()


func stop() -> void:
	started = false
	if hand != null:
		hand.stop()
	if enabled:
		for p in _all_players():
			p.stop()


func _all_players() -> Array:
	var out: Array = []
	for d in [groups, beds]:
		for id in d:
			out.append_array(d[id]["players"].values())
	return out


## vie : vie du sol sous le joueur, de 0 à 1. En dessous de 0,15 c'est la terre morte, au-dessus de 0,6 la prairie.
## reg : région où se trouve le joueur ("" : hors région, musique du monde).
func set_mood(vie: float, reg := "") -> void:
	target = smoothstep(0.15, 0.6, clampf(vie, 0.0, 1.0))
	var want := reg if reg != "" and enabled and _ensure_group(reg) else ""
	if want != _pending:
		_pending = want
		_pending_t = 0.0
	# Premier appel (rien ne joue encore) : la région est prise tout de suite.
	if want == region or _pending_t >= REGION_HOLD or not started:
		region = want
	bed_region = reg if reg != "" and enabled and _ensure_bed(reg) else ""


## Intensité du combat autour du joueur (0 : calme, 1 : mêlée). Retombe après COMBAT_HOLD secondes.
func set_combat(level: float) -> void:
	level = clampf(level, 0.0, 1.0)
	if level > 0.0:
		_combat_hold = COMBAT_HOLD
		combat_target = level


## Siège d'un Cœur en cours (1) ou non (0).
func set_heart(level: float) -> void:
	heart_target = clampf(level, 0.0, 1.0)


## Combat de boss en cours : le thème du boss de la région remplace les autres couches.
func set_boss(on: bool) -> void:
	boss_target = 1.0 if on else 0.0


## Arène en combat à ce pas (null : aucune) : le morceau du boss, s'il en a un, suit ses phases et sa fin.
func follow_boss(arena) -> void:
	if hand != null and started:
		hand.follow(arena)


## Approche d'une arène ouverte (null : aucune) : son morceau, s'il a une approche, monte avec
## « level » (0 → 1) sous la musique du monde, qui s'efface d'autant (boss_track.gd › approach).
## preview : l'aperçu d'une stèle de gardien (boucle de batterie du clip, guardian_stele.gd).
func approach_boss(arena, level: float, preview := false) -> void:
	if hand != null and started:
		hand.approach(arena, level, preview)


## Vrai pendant qu'un morceau de boss fait à la main tient la musique.
func hand_playing() -> bool:
	return hand != null and hand.active()


## Région dont on entend le plus la musique ("" : le monde).
func heard_region() -> String:
	var best := region
	var g := -1.0
	for id in groups:
		if float(groups[id]["gain"]) > g:
			g = float(groups[id]["gain"])
			best = id
	return best if g > 0.0 else region


## Ce qui sonne en ce moment (harmony.gd › context) : la gamme du morceau de boss fait à la main s'il joue,
## sinon la gamme et l'accord de la région qu'on entend. Les bruitages s'y accordent (sfx.gd).
func harmony() -> Dictionary:
	if hand_playing() and hand_k >= _world_out() * 0.5:
		var h := Harmony.hand_track(str(hand.boss_id))
		if not h.is_empty():
			return Harmony.context(h)
	return Harmony.context(Harmony.region(heard_region()), clock)


## Part du morceau de boss à laquelle la musique du monde s'est tue.
func _world_out() -> float:
	return HAND_WORLD_OUT if hand_in_key() else HAND_WORLD_OUT_CLASH


## Vrai si le morceau de boss qui joue (ou aucun) est dans la gamme de la région : le fondu reste long.
func hand_in_key() -> bool:
	if hand == null or str(hand.boss_id) == "":
		return true
	var h := Harmony.hand_track(str(hand.boss_id))
	if h.is_empty():
		return true
	var mine: Array = Harmony.region(region)["scale"].duplicate()
	var theirs: Array = h["scale"].duplicate()
	mine.sort()
	theirs.sort()
	return mine == theirs


## Baisse brève de la musique (part de 0 à 1) sous un grand bruitage (mort d'un boss, Cœur purifié…).
func duck(amount: float) -> void:
	duck_gain = minf(duck_gain, 1.0 - clampf(amount, 0.0, 1.0) * 0.7)


## Filtre la musique tant que ce contrôle est visible à l'écran (et le retire s'il disparaît de l'arbre).
func muffle_while_open(ctrl: Control, source: String) -> void:
	ctrl.visibility_changed.connect(func(): set_muffled(source, ctrl.is_visible_in_tree()))
	ctrl.tree_exiting.connect(func(): set_muffled(source, false))


## Un écran (« arbre », « carte », « pause »…) s'ouvre ou se ferme : tant qu'un seul reste ouvert, le son est filtré.
func set_muffled(source: String, on: bool) -> void:
	if on:
		_muffle_by[source] = true
	else:
		_muffle_by.erase(source)


static func _muffle_effect(bus_index: int) -> int:
	for e in AudioServer.get_bus_effect_count(bus_index):
		if AudioServer.get_bus_effect(bus_index, e) is AudioEffectLowPassFilter:
			return e
	return -1


func _tick_muffle(delta: float) -> void:
	var want := 1.0 if not _muffle_by.is_empty() else 0.0
	if is_equal_approx(muffle, want):
		return
	muffle = move_toward(muffle, want, MUFFLE_FADE * delta)
	# Le filtre se règle en fréquence, à l'oreille : l'interpolation est exponentielle.
	var hz := MUFFLE_OPEN_HZ * pow(MUFFLE_HZ / MUFFLE_OPEN_HZ, muffle)
	for bus in [BUS, AMB_BUS]:
		var i := AudioServer.get_bus_index(bus)
		var e := _muffle_effect(i) if i >= 0 else -1
		if e < 0:
			continue
		AudioServer.set_bus_effect_enabled(i, e, muffle > 0.0)
		(AudioServer.get_bus_effect(i, e) as AudioEffectLowPassFilter).cutoff_hz = hz


func _process(delta: float) -> void:
	_tick_muffle(delta)
	_combat_hold -= delta
	if _combat_hold <= 0.0:
		combat_target = 0.0
	mix = move_toward(mix, target, MIX_FADE * delta)
	combat = move_toward(combat, combat_target, (COMBAT_IN if combat_target > combat else COMBAT_OUT) * delta)
	heart = move_toward(heart, heart_target, HEART_FADE * delta)
	boss = move_toward(boss, boss_target, BOSS_FADE * delta)
	# L'approche d'une arène (boss_track.gd) ne prend que sa part : la musique du monde s'efface avec elle
	# (vite si le morceau n'est pas dans la gamme de la région : HAND_FADE_CLASH).
	var hand_want: float = hand.level() if hand != null else 0.0
	var hand_fade := HAND_FADE if hand_want >= 1.0 or hand_k > hand_want else 1.0
	if not hand_in_key():
		hand_fade = minf(hand_fade, HAND_FADE_CLASH)
	hand_k = move_toward(hand_k, hand_want, delta / hand_fade)
	duck_gain = move_toward(duck_gain, 1.0, DUCK_RECOVER * delta)
	_pending_t += delta
	var others := 0.0
	for id in groups:
		if id != region:
			others = maxf(others, float(groups[id]["gain"]))
	for id in groups:
		if id != region:
			groups[id]["gain"] = move_toward(groups[id]["gain"], 0.0, REGION_OUT * delta)
		elif others <= REGION_OVERLAP:
			groups[id]["gain"] = move_toward(groups[id]["gain"], 1.0, REGION_FADE * delta)
	for id in beds:
		beds[id]["gain"] = move_toward(beds[id]["gain"], 1.0 if id == bed_region else 0.0, REGION_FADE * delta)
	_tick_clock(delta)
	_apply()


## Horloge musicale : recalée sur une couche qui joue, sinon avancée à la main.
func _tick_clock(delta: float) -> void:
	for id in groups:
		for p in groups[id]["players"].values():
			if p.playing:
				clock = fposmod(p.get_playback_position() + AudioServer.get_time_since_last_mix(), LOOP)
				return
	clock = fposmod(clock + delta, LOOP)


## Volume de chaque couche d'un groupe (0 à 1), selon l'exploration, le combat, le Cœur et le boss.
func layer_gains(players: Dictionary) -> Dictionary:
	var has_boss := players.has("boss")
	var b := boss if has_boss else 0.0
	# Sans thème de boss, le combat en tient lieu.
	var c := maxf(combat, 0.0 if has_boss else boss)
	var explore := (1.0 - b) * (1.0 - 0.35 * c) * (1.0 - 0.5 * heart)
	return {
		"sombre": cos(mix * PI / 2.0) * explore,
		"lumineux": sin(mix * PI / 2.0) * explore,
		"combat": sin(c * PI / 2.0) * (1.0 - b),
		"coeur": sin(heart * PI / 2.0) * (1.0 - b),
		"boss": sin(b * PI / 2.0),
	}


## Mélange à puissance constante : le volume total reste stable pendant les fondus.
func _apply() -> void:
	if not enabled:
		return
	# Le morceau d'un boss passe seul : la musique du monde s'efface plus vite qu'il ne monte.
	var world_k := cos(clampf(hand_k / _world_out(), 0.0, 1.0) * PI / 2.0)
	var bed_k := 1.0 - (1.0 - BED_HAND) * hand_k
	for id in groups:
		var g: Dictionary = groups[id]
		var gains := layer_gains(g["players"])
		var reg_g := sin(float(g["gain"]) * PI / 2.0) * duck_gain * world_k
		for layer in g["players"]:
			_set_volume(g["players"][layer], float(gains.get(layer, 0.0)) * reg_g)
	for id in beds:
		var g: Dictionary = beds[id]
		var reg_g := sin(float(g["gain"]) * PI / 2.0) * minf(1.0 - (1.0 - BED_BOSS) * boss, bed_k)
		_set_volume(g["players"].get("mort"), cos(mix * PI / 2.0) * reg_g)
		_set_volume(g["players"].get("vif"), sin(mix * PI / 2.0) * reg_g)


func _set_volume(p: AudioStreamPlayer, lin: float) -> void:
	if p == null:
		return
	p.volume_db = _db(lin)
	if not started:
		return
	if lin >= 0.001 and not p.playing and p.stream != null:
		p.play(fposmod(clock, p.stream.get_length()))
	elif lin < 0.001 and p.playing:
		p.stop()


static func _db(lin: float) -> float:
	return SILENT_DB if lin < 0.001 else maxf(SILENT_DB, linear_to_db(lin))

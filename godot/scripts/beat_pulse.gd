## Rythme à l'image (jalon Vitrine, lot V1) : pendant les combats de boss, le tempo du morceau se lit
## sans le son (Steam lit les vidéos en muet). Rien ici ne change le jeu : ni dégâts, ni horaires des
## coups ; ce sont des courbes que les dessins lisent.
##
## L'arène en combat (boss_arena.gd, finale_arena.gd) appelle update(boss) à chaque image ; les dessins
## lisent ensuite, tant que active() est vrai :
##   - beat_env()  : 1 sur chaque temps, retombe en ~0,15 s (cercle de l'arène, trait d'encre) ;
##   - down_env()  : idem sur le premier temps de la mesure (temps fort) ;
##   - kick_env()  : idem sur chaque coup de grosse caisse du morceau (le cadre bat, screen_fx.gd) ;
##   - beats       : temps écoulés depuis le début du morceau (télégraphes, art.gd › telegraph).
## Grille : celle du morceau fait main (boss_sync.gd : horloge audio, ou temps du jeu sans son), sinon
## la couche « boss » du code (music_synth.gd, temps de BossBase.LOOP_BEAT) ; grosse caisse : la
## partition du boss (boss_score.gd, ou celle de la Flétrissure), à défaut les temps 1 et 3.
## Dosage : data/feel.json › rythme. « Réduire les effets » garde des pulsations plus douces (part
## reduced), cadre compris.
extends RefCounted

const Content = preload("res://scripts/content.gd")
const MusicSynth = preload("res://scripts/music_synth.gd")
## Durée d'un temps de la couche « boss » du code (comme BossBase.LOOP_BEAT).
const LOOP_BEAT := MusicSynth.CHORD_TIME / 4.0

## Image du dernier update (actif tant qu'il date de l'image courante ou de la précédente).
static var _frame := -100
## Temps écoulés depuis le début du morceau, temps par mesure, durée d'un temps (s).
static var beats := 0.0
static var bar_beats := 4
static var beat_len := 0.5
## 1 pendant le combat, plus bas pendant l'arrivée et les transformations (part « attente »).
static var level := 1.0
## Temps (compté comme beats) du dernier coup de grosse caisse.
static var kick_at := -INF
## Région du boss qui mène (couleur des pulsations), et sa couleur (liseré de l'arène).
static var region := ""
static var color := Color("c84b44")


## Appel d'un gardien (objectif à l'arrivée, 30/11) : hors combat, pendant que le début du morceau d'un
## boss monte au loin (boss_track.gd › approche), la veine, la feuille, la pierre du gardien à la graine
## et (à peine) le cadre battent sur ses temps. Vrai pour l'image où update_call l'a posé.
static var _calling := false
## Volume de l'appel (0 → 1) à la dernière image : le cadre ne bat qu'à proportion.
static var call_gain := 0.0


static func calling() -> bool:
	return _calling and active()


## Pose l'état du rythme depuis l'approche qui joue : « bars » mesures écoulées depuis le début du clip
## (horloge audio du lecteur), « data » le morceau (assets/music/hand/<boss>.json), « gain » le volume de
## l'approche (0 → 1). La grosse caisse : celle notée dans la section qui joue (coups › kick, en
## seizièmes), sinon les temps 1 et 3.
static func update_call(data: Dictionary, clip: String, bars: float, gain: float, from_region := "") -> void:
	if data.is_empty() or bars < 0.0:
		return
	var c: Dictionary = data.get("clips", {}).get(clip, {})
	bar_beats = int(data.get("bar_beats", 4))
	beat_len = 60.0 / maxf(1.0, float(data.get("bpm", 120.0)))
	# Le clip boucle sur sa dernière section : la mesure jouée dans le clip.
	var total := float(c.get("mesures", 0))
	var loop_from := float(c.get("boucle_depuis", 0))
	var in_clip := bars
	if total > 0.0 and bars >= total and loop_from < total:
		in_clip = loop_from + fposmod(bars - loop_from, total - loop_from)
	beats = bars * bar_beats
	kick_at = _call_kick(data, c, in_clip)
	if kick_at == -INF:
		kick_at = floorf(beats / 2.0) * 2.0
	else:
		kick_at += (bars - in_clip) * bar_beats
	level = clampf(feel("appel_base", 0.45) + feel("appel_gain", 1.0) * gain, 0.0, 1.0)
	region = from_region
	call_gain = gain
	_calling = true
	_frame = Engine.get_process_frames()


## Dernier coup de grosse caisse (en temps, compté comme « in_clip » × temps par mesure) de la section
## du clip qui joue, -INF si elle n'en note pas.
static func _call_kick(data: Dictionary, c: Dictionary, in_clip: float) -> float:
	var sections: Array = c.get("sections", [])
	var at := 0.0
	for name in sections:
		var sec: Dictionary = data.get("sections", {}).get(name, {})
		var m: Array = sec.get("mesures", [1, 1])
		var n := int(m[1]) - int(m[0]) + 1
		if in_clip < at + n:
			var kicks: Array = sec.get("coups", {}).get("kick", [])
			if kicks.is_empty():
				return -INF
			var bar_i := int(floor(in_clip - at))
			var sixteenth: float = (in_clip - floor(in_clip)) * 16.0
			# La mesure en cours, puis les précédentes de la section.
			for back in range(0, bar_i + 1):
				var hits: Array = kicks[(bar_i - back) % kicks.size()]
				var best := -1.0
				for h in hits:
					if back > 0 or float(h) <= sixteenth:
						best = maxf(best, float(h))
				if best >= 0.0:
					return (at + bar_i - back + best / 16.0) * bar_beats
			return -INF
		at += n
	return -INF


## Pose l'état du rythme pour cette image depuis le boss en combat (BossBase).
static func update(boss, from_region := "", col = null) -> void:
	if boss == null or not is_instance_valid(boss):
		return
	var s = boss.get("sync")
	if s != null and s.running:
		beats = boss.beats_now()
		bar_beats = int(s.beats)
		beat_len = boss.beat_len()
		level = feel("attente", 0.55) if s.stage != "" else 1.0
	else:
		bar_beats = 4
		beat_len = LOOP_BEAT
		beats = boss.loop_time() / beat_len
		level = 1.0
	kick_at = boss.last_kick(beats)
	if kick_at == -INF:
		kick_at = floorf(beats / 2.0) * 2.0
	region = from_region if from_region != "" else str(boss.get("region"))
	_calling = false
	if col is Color:
		color = col
	_frame = Engine.get_process_frames()


## Plus de combat : les pulsations s'arrêtent tout de suite (sans attendre l'image suivante).
static func stop() -> void:
	_frame = -100
	_calling = false


static func active() -> bool:
	return Engine.get_process_frames() - _frame <= 1


## Réglage de data/feel.json › rythme.
static func feel(key: String, default := 0.0) -> float:
	return float(Content.feel().get("rythme", {}).get(key, default))


## Part des pulsations gardée (1, ou « reduced » quand les effets sont réduits) × level ; 0 hors combat.
static func strength() -> float:
	if not active():
		return 0.0
	var k := feel("reduced", 0.35) if reduced() else 1.0
	return k * level


## « Réduire les effets » coché (Settings, lu par son nœud : ce script est chargé avant les autoloads
## par les tests qui préchargent art.gd).
static func reduced() -> bool:
	var ml := Engine.get_main_loop()
	if not ml is SceneTree:
		return false
	var st = (ml as SceneTree).root.get_node_or_null("Settings")
	return st != null and bool(st.reduce_effects)


## Courbe d'une pulsation : 1 à l'instant du coup, retombe en exponentielle (« decay » s).
static func _env(since_beats: float, decay: float) -> float:
	if since_beats < 0.0:
		return 0.0
	return exp(-since_beats * beat_len / maxf(decay, 0.01))


static func beat_env() -> float:
	return _env(fposmod(beats - shift(), 1.0), feel("decay", 0.15)) if active() else 0.0


static func down_env() -> float:
	return _env(fposmod(beats - shift(), float(bar_beats)), feel("decay_fort", 0.24)) if active() else 0.0


static func kick_env() -> float:
	return _env(beats - shift() - kick_at, feel("decay_kick", 0.11)) if active() else 0.0


## Décalage du rythme ressenti (Settings.rhythm_offset, ms) en temps : la fenêtre de l'esquive en
## mesure et les pulsations se décalent, jamais `beats` ni les attaques du boss (elles restent sur la
## musique entendue).
static func shift() -> float:
	var tree := Engine.get_main_loop() as SceneTree
	var st = tree.root.get_node_or_null("Settings") if tree != null else null
	return (float(st.rhythm_offset) if st != null else 0.0) / 1000.0 / maxf(beat_len, 0.01)


## Temps (en temps) d'ici le prochain temps.
static func to_next_beat() -> float:
	return 1.0 - fposmod(beats - shift(), 1.0)


## Écart (s) entre maintenant et le temps le plus proche du morceau (avant ou après) ; INF hors combat.
static func beat_offset() -> float:
	if not active():
		return INF
	var f := fposmod(beats - shift(), 1.0)
	return minf(f, 1.0 - f) * beat_len


## Vrai si maintenant tombe sur un temps du morceau, à « window » secondes près (esquive en mesure,
## jalon Vitrine E).
static func on_beat(window: float) -> bool:
	return beat_offset() <= window

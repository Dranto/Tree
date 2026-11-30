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
	if col is Color:
		color = col
	_frame = Engine.get_process_frames()


## Plus de combat : les pulsations s'arrêtent tout de suite (sans attendre l'image suivante).
static func stop() -> void:
	_frame = -100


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
	return _env(fposmod(beats, 1.0), feel("decay", 0.15)) if active() else 0.0


static func down_env() -> float:
	return _env(fposmod(beats, float(bar_beats)), feel("decay_fort", 0.24)) if active() else 0.0


static func kick_env() -> float:
	return _env(beats - kick_at, feel("decay_kick", 0.11)) if active() else 0.0


## Temps (en temps) d'ici le prochain temps.
static func to_next_beat() -> float:
	return 1.0 - fposmod(beats, 1.0)


## Écart (s) entre maintenant et le temps le plus proche du morceau (avant ou après) ; INF hors combat.
static func beat_offset() -> float:
	if not active():
		return INF
	var f := fposmod(beats, 1.0)
	return minf(f, 1.0 - f) * beat_len


## Vrai si maintenant tombe sur un temps du morceau, à « window » secondes près (esquive en mesure,
## jalon Vitrine E).
static func on_beat(window: float) -> bool:
	return beat_offset() <= window

## Gardien de lisière (jalon Vitrine, lot G) : un petit combat de boss sur le chemin du premier Cœur
## d'une région, pour qu'un boss arrive dans les dix premières minutes de la démo. Réglé par la section
## « gardien » de data/regions/<région>.json (script du boss, nom, place, rayon, échelle, sève ; format
## dans data/README.md › Régions). Une arène de boss (boss_arena.gd), en plus petit :
##   - fermée (le mur repousse, la gardienne dort) tant que le héros n'a pas le niveau « open_level »,
##     puis ouverte (aucun Cœur à purifier), sa brèche tournée vers « gate » (d'où l'on arrive) ;
##   - son combat tient sur les seize premières mesures du morceau du boss de la région (clip
##     « approche » : la montée, puis sa boucle de batterie, qui tourne jusqu'à la fin) : le gardien
##     s'éveille à la mesure « wake_bar », se bat déjà pendant la montée, et sa partition part avec la
##     batterie (boss_ronce_jeune.gd) ;
##   - vaincu : drapeau Regions.guardian_flag, sève seulement (ni point d'arbre, ni greffe, ni succès,
##     ni héritage), l'arène refleurit ;
##   - pas de rejeu, pas de phase exaltée au New Game+ (il revient à chaque cycle, à la taille du héros) ;
##   - son propre compte du Souffle (assist.gd › boss_key : « souffle_id »).
## Posé par main.gd (_place_guardians), rangé dans main.guardians ; main.active_arena le connaît.
extends "res://scripts/boss_arena.gd"

const Arenes = preload("res://scripts/world_art/arenes.gd")

## Ce vers quoi la brèche s'ouvre (le côté d'où l'on vient) : tient la place du Cœur de l'arène d'un
## boss (gate_angle, entrance lisent heart.center).
class Gate extends RefCounted:
	var center := Vector2.ZERO


var data: Dictionary = {}
## Compte du Souffle (assist.gd) à part de celui du boss de la région.
var souffle_id := ""
## Mesure du morceau où le gardien s'éveille (depuis le début du clip « approche »).
var wake_bar := 2
## Sève de sa mort : celle d'un boss (BossBase.xp_value) fois ce facteur.
var sap_mult := 1.0
## Niveau du héros à partir duquel la clairière s'ouvre (avant : un héros d'un niveau qui passe à côté
## de l'autel voisin s'y serait fait enfermer).
var open_level := 1


func configure(id: String) -> void:
	region = id
	data = Regions.section(id, "gardien")
	flag = Regions.guardian_flag(id)
	souffle_id = id + "_gardien"
	boss_script = load(str(data.get("script", "res://scripts/boss_ronce_jeune.gd")))
	boss_name = str(data.get("name", boss_name))
	bar_color = Regions.color(data.get("bar_color", "#c84b44"))
	phase_names = data.get("phases", [""])
	exalted_phase_names = []
	max_radius = float(data.get("radius", 200.0))
	min_radius = max_radius
	life_color = Regions.color(data.get("life_color", "#e0675e"))
	boss_scale = float(data.get("scale", 0.62))
	wake_bar = int(data.get("wake_bar", 2))
	sap_mult = float(data.get("sap", 1.0))
	open_level = int(data.get("open_level", 1))
	radius = max_radius
	var g := Regions.guardian(id)
	heart = Gate.new()
	heart.center = g.get("gate", Vector2.ZERO)


func _home() -> Vector2:
	return Regions.guardian(region).get("pos", Vector2.ZERO)


func _ready() -> void:
	super._ready()
	if not Game.flags.get(flag, false) and is_open():
		state = "ouverte"
		gap_open = 1.0


## Le héros a le niveau d'entrer.
func is_open() -> bool:
	return Game.level >= open_level


func _physics_process(delta: float) -> void:
	if state == "fermee" and not frozen and is_open():
		state = "ouverte"
	super._physics_process(delta)


## Moins de pièces que l'arène du boss (le mur est plus court), un peu plus petites, sans repère.
func _piece_descs() -> Array:
	var n := maxi(12, int(round(TAU * max_radius / 72.0)))
	var out: Array = art.arena_ring(self, n, Arenes.MUR_VARIANTES, [], 43)
	for d in out:
		d["size"] = float(d["size"]) * 0.85
	return out


## Les pièces du mur sont celles de la région (mêmes images cuites) ; pas de sol cuit (voir plus bas).
func bake_key(etat: String) -> String:
	if etat.begins_with("sol"):
		return "arene/%s_gardien/%s" % [region, etat]
	return super.bake_key(etat)


## Pas d'aire dessinée au sol : la clairière garde le sol du roncier (sur l'aire claire de l'arène d'un
## boss, les Flétris qui passent par là ne se détachaient plus assez, tests/paysages_test.gd). Le mur, le
## cercle du combat (draw_beat_ring) et la vague de vie de la victoire suffisent à la lire.
func _keep_floor_baked(_etat: String) -> void:
	pass


func bake_pending() -> bool:
	if not baked or not LieuxBake.enabled or DisplayServer.get_name() == "headless":
		return false
	return not LieuxBake.ready(bake_key(_etat()))


func draw_floor(_c: CanvasItem) -> void:
	pass


func draw_floor_in(_c: CanvasItem, _tile: Rect2) -> void:
	pass


## L'appel (objectif à l'arrivée, 30/11) : tant que le gardien attend, le début de son morceau (le clip
## « approche », celui de son combat) s'entend de loin, dès le sanctuaire de la Graine, et monte quand on
## s'en approche ; la veine et la pierre du gardien battent avec lui (beat_pulse.gd › update_call). À
## l'entrée, son combat reprend le clip au début, au volume de l'appel. Réglages : « appel » de la
## section « gardien » (portee : px depuis le mur où il s'éteint ; proche : volume au mur ; ferme : part
## gardée tant que la clairière est fermée, un battement lointain).
func approach_level() -> float:
	if main == null or main.player == null or Game.flags.get(flag, false):
		return 0.0
	if state != "ouverte" and state != "fermee":
		return 0.0
	var data := BossTrackRef.track_data(region)
	if data.is_empty() or not data["clips"].has("approche"):
		return 0.0
	return call_level(main.player.position.distance_to(center) - max_radius, state == "ouverte")


## Volume de l'appel à « d » px du mur (0 au-delà de la portée).
func call_level(d: float, open: bool) -> float:
	var cfg: Dictionary = data.get("appel", {})
	var reach := float(cfg.get("portee", 2000.0))
	var k := smoothstep(0.0, 1.0, 1.0 - clampf(d / reach, 0.0, 1.0))
	return k * float(cfg.get("proche", 0.6)) * (1.0 if open else float(cfg.get("ferme", 0.5)))


## Les seize premières mesures du morceau du boss : le clip « approche » (montée, puis boucle de
## batterie) ; le gardien s'éveille à wake_bar.
func _music_sync():
	if sync != null and sync.running:
		return sync
	sync = BossSync.for_region(region)
	if sync != null:
		if sync.data.get("clips", {}).has("approche"):
			sync.start("approche")
			sync.resume_bar = mini(wake_bar, sync.intro_bars)
		else:
			sync.start("intro_court")
	return sync


func replay_data() -> Dictionary:
	return {}


## Vaincu : le drapeau, la sève (déjà au sol, BossBase._die), l'arène refleurit. Rien d'autre.
func boss_defeated() -> void:
	state = "vaincue"
	if sync != null:
		sync.stop()
		sync = null
	gap_open = 1.0
	revive_k = 0.0
	shrinking = false
	shrink_warn = 0.0
	main.spawn_paused = false
	Game.flags[flag] = true
	Assist.note_boss_victory(self)
	Assist.clear_struggle()
	for i in 2:
		main.fx.ring(center, 40.0, max_radius * (0.6 + 0.4 * i), 0.9 + 0.4 * i, Color(0.6, 1.0, 0.55, 0.9), 5.0)
	main.screen_fx.glow(Art.ec("seve"), 0.4, 1.4)
	life_wave = 0.0
	life_step = 0.0
	bar.hide_bar()
	main.request_autosave()


## Robot du mode « -- --autotest=boss --region=<id> --gardien » : un build de test et le héros posé
## dans l'arène (aucun Cœur à purifier).
func autotest_begin() -> void:
	autotest_build(int(data.get("autotest_level", 7)), Regions.branch_of(region))
	main.player.hp = Game.stats["max_hp"]
	main.player.position = center + (heart.center - center).normalized() * (max_radius - 80.0)
	main.player.reset_physics_interpolation()
	print("AUTOTEST gardien : niveau %d, %d nœuds de la branche, dégâts %.1f, vie %d" % [Game.level, Game.allocated.size() - 1, Game.stats["damage"], int(Game.stats["max_hp"])])

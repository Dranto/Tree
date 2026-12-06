## Épreuve de l'étage III « La remontée de sève » (id « remontee ») : porter une goutte de sève d'îlot en îlot jusqu'à la faille à marée haute.
##
## La goutte attend sur la grande île d'une chambre (etages.json › "3" › remontee › depart). On la prend
## en la touchant, elle suit le héros au-dessus de la tête. Dans l'eau (Maree.depth > 0, sauf en esquive :
## l'esquive saute d'un îlot à l'autre), elle tremble et rapetisse ; au bout de GRACE secondes elle tombe
## et revient au départ du tronçon (la dernière grande île atteinte à sec : les « étapes » du JSON, le
## puits en dernier), sans dégâts. Au pied du puits, la faille boit la goutte quand la marée est haute
## (Maree.level() >= maree_min) : drapeau Etages.flag(3, "remontee"), la faille s'ouvre (etage_map.rift_open).
## Pas de texte ni d'écran : la goutte brille d'une colonne de lumière, la jauge de la faille monte avec l'eau.
## L'état n'est pas sauvegardé : une reprise remet la goutte au départ. Montée par etage_map._mount_trial.
extends Node2D

const SFX_GRAB := "ramasse"
const SFX_LOST := "chute"
const SFX_POUR := "coeur"

## Secondes dans l'eau avant que la goutte tombe.
const GRACE := 0.45
## Rayons de contact : prendre la goutte ; la verser dans la faille.
const GRAB_RADIUS := 46.0
const POUR_RADIUS := 80.0
## Durée du versement (s).
const POUR_TIME := 1.4
## Marée minimale pour que la faille boive.
const DEFAULT_TIDE := 0.6
## Hauteur de la goutte portée au-dessus du héros.
const CARRY_LIFT := 38.0

var map
var t := 0.0
## « attend » (au départ du tronçon), « portee », « versee » (versement en cours).
var state := "attend"
## Position de la goutte posée, et départs de tronçon (grandes îles, dans l'ordre : le départ, les étapes).
var drop := Vector2.ZERO
var halts: Array = []
var halt_r: Array = []
var halt_i := 0
## Temps passé dans l'eau avec la goutte (0 → GRACE).
var wet := 0.0
## Versement : avancée 0 → 1.
var pour_k := 0.0
var tide_min := DEFAULT_TIDE
## Compte pour les tests et le robot.
var lost_count := 0
var ready_ok := false
var _cargo: Node2D
var _drop_from := Vector2.ZERO
## Morts comptées par main au moment de prendre la goutte : main.player_died fait renaître le
## héros dans la même image (vie pleine, posé à l'arrivée), donc « hp <= 0 » ne se voit jamais ici.
var _deaths_at_grab := 0


func _init(etage_map = null) -> void:
	map = etage_map


func _ready() -> void:
	z_index = 1
	_resolve()


## Trouve les grandes îles du départ et des étapes dans la nappe montée ; faux tant qu'elle n'est pas là.
func _resolve() -> bool:
	var law = Maree.law()
	if law == null or law.shapes.is_empty():
		return false
	var cfg: Dictionary = Etages.value("remontee", {}, 3)
	tide_min = float(cfg.get("maree_min", DEFAULT_TIDE))
	var ids: Array = [str(cfg.get("depart", "vent"))]
	for e in cfg.get("etapes", ["puits"]):
		ids.append(str(e))
	halts = []
	halt_r = []
	for id in ids:
		var s := _main_island(law, id)
		if not s.is_empty():
			halts.append(s["pos"])
			halt_r.append(float(s["r"]) * 0.95)
	if halts.is_empty():
		return false
	halt_i = 0
	drop = halts[0]
	state = "attend"
	ready_ok = true
	return true


## Grande île de la salle « id » (« puits » : l'île du pied du puits), {} sinon.
static func _main_island(law, id: String) -> Dictionary:
	for s in law.shapes:
		if s["kind"] == "ilot" and s.get("main", false) and str(s.get("room", "")) == id:
			return s
	return {}


## Le chemin à suivre (le départ, les étapes, la faille), pour le robot et les tests.
func route() -> Array:
	var out: Array = halts.duplicate()
	if map != null:
		out.append(map.rift_point())
	return out


func rift() -> Vector2:
	return map.rift_point() if map != null else Vector2.ZERO


func _physics_process(delta: float) -> void:
	t += delta
	if map == null or map.main == null or map.main.player == null:
		return
	if not ready_ok and not _resolve():
		return
	var p = map.main.player
	match state:
		"attend":
			if p.hp > 0.0 and p.position.distance_to(drop) < GRAB_RADIUS + p.radius:
				_pick_up(p)
		"portee":
			_carry(p, delta)
		"versee":
			pour_k += delta / POUR_TIME
			if pour_k >= 1.0:
				_finish()
	Redessin.une_fois(self)


func _pick_up(p) -> void:
	state = "portee"
	wet = 0.0
	_deaths_at_grab = int(map.main.get("deaths")) if map.main.get("deaths") != null else 0
	_cargo = Node2D.new()
	_cargo.z_index = 2
	_cargo.draw.connect(_draw_cargo)
	p.add_child(_cargo)
	Sfx.play(SFX_GRAB, drop, 1.0)
	map.main.fx.ring(drop, 10.0, 90.0, 0.5, Color(_sap(), 0.8), 3.0)


func _carry(p, delta: float) -> void:
	if p.hp <= 0.0 or _died_since_grab():
		_lose(p.position, false)
		return
	var in_water: bool = Maree.depth(p.position) > 0.0 and p.dash_time <= 0.0
	if in_water:
		wet += delta
		if wet >= GRACE:
			_lose(p.position, true)
			return
	else:
		wet = maxf(0.0, wet - delta * 2.0)
	_cargo.queue_redraw()
	# Une grande île atteinte à sec devient le départ du tronçon.
	if not in_water and Maree.depth(p.position) <= 0.0:
		for i in range(halt_i + 1, halts.size()):
			if p.position.distance_to(halts[i]) < halt_r[i]:
				halt_i = i
				map.main.fx.ring(halts[i], 14.0, 120.0, 0.6, Color(_sap(), 0.7), 3.0)
				Sfx.play(SFX_GRAB, halts[i], 1.3)
	if halt_i == halts.size() - 1 and p.position.distance_to(rift()) < POUR_RADIUS and Maree.level() >= tide_min:
		_pour(p)


func _died_since_grab() -> bool:
	var d = map.main.get("deaths")
	return d != null and int(d) != _deaths_at_grab


## La goutte tombe : une ride, elle revient au départ du tronçon.
func _lose(at: Vector2, splash: bool) -> void:
	lost_count += 1
	state = "attend"
	wet = 0.0
	drop = halts[halt_i]
	_free_cargo()
	if splash:
		Maree.ripple(at, 1.4)
		Sfx.play(SFX_LOST, at, 1.2)
		map.main.fx.ring(at, 8.0, 70.0, 0.45, Color(_sap(), 0.8), 3.0)


func _free_cargo() -> void:
	if _cargo != null and is_instance_valid(_cargo):
		_cargo.queue_free()
	_cargo = null


func _pour(p) -> void:
	state = "versee"
	pour_k = 0.0
	_drop_from = p.position + Vector2(0.0, -CARRY_LIFT)
	_free_cargo()
	Sfx.play(SFX_POUR, rift())
	map.main.fx.ring(rift(), 10.0, 160.0, 0.9, Color(_sap(), 0.8), 4.0)


## Fin : le drapeau, la sauvegarde, et la faille s'ouvre.
func _finish() -> void:
	Game.flags[Etages.flag(3, "remontee")] = true
	SteamBridge.note_collection()
	map.main.request_autosave()
	map.main.fx.shake(0.15)
	Maree.ripple(rift(), 1.0)
	map.queue_redraw()
	_free_cargo()
	queue_free()


func _exit_tree() -> void:
	_free_cargo()


# --- Dessin ---

func _sap() -> Color:
	return Art.etc("nappe", "mousse_clair").lerp(Art.etc("nappe", "lueur"), 0.55)


## Goutte : une larme d'encre, pointe en haut.
static func _tear(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(c + Vector2(0.0, -r * 1.9))
	for i in 17:
		var a := -PI / 6.0 + (PI * 4.0 / 3.0) * i / 16.0
		pts.append(c + Vector2.from_angle(a) * r)
	return pts


func _draw_drop(ci: CanvasItem, at: Vector2, r: float, k := 1.0) -> void:
	var col := _sap()
	ci.draw_circle(at, r * 2.6, Color(col, 0.16 * k))
	ci.draw_circle(at, r * 1.7, Color(col, 0.22 * k))
	var tear := _tear(at, r)
	ci.draw_colored_polygon(tear, Color(col, 0.95 * k))
	Art.outline(ci, tear, Color(Art.etc("nappe", "trait"), k), Art.TRAIT)
	ci.draw_circle(at + Vector2(-r * 0.3, -r * 0.1), r * 0.22, Color(1, 1, 1, 0.7 * k))


func _draw() -> void:
	if not ready_ok or map == null or map.main == null or map.main.player == null:
		return
	_draw_fissure()
	if state == "attend":
		var bob := sin(t * 2.4) * 4.0
		# Colonne de lumière : visible de loin, sans texte ni repère à l'écran.
		var col := _sap()
		for i in 8:
			var y := -float(i) * 26.0
			draw_line(drop + Vector2(0.0, y - 14.0), drop + Vector2(0.0, y - 26.0), Color(col, 0.35 * (1.0 - i / 8.0)), 3.0)
		_draw_drop(self, drop + Vector2(0.0, -12.0 + bob), 11.0 * (1.0 + 0.06 * sin(t * 5.0)))
	elif state == "portee":
		for i in range(1, halts.size()):
			if i > halt_i:
				draw_arc(halts[i], 60.0, 0.0, TAU, 28, Color(_sap(), 0.22 + 0.08 * sin(t * 3.0)), 2.0)
	elif state == "versee":
		var k := Anim.ease_out(clampf(pour_k, 0.0, 1.0))
		var at := _drop_from.lerp(rift(), k) + Vector2(0.0, -sin(k * PI) * 30.0)
		_draw_drop(self, at, 11.0 * (1.0 - 0.7 * k), 1.0 - 0.4 * k)


## Goutte portée, dessinée sur le héros : elle tremble et rapetisse dans l'eau.
func _draw_cargo() -> void:
	if _cargo == null:
		return
	var k := wet / GRACE
	var shake := Vector2(sin(t * 60.0), cos(t * 53.0)) * 3.0 * k
	_draw_drop(_cargo, Vector2(0.0, -CARRY_LIFT) + shake + Vector2(0.0, sin(t * 4.0) * 2.0), 10.0 * (1.0 - 0.45 * k), 1.0 - 0.3 * k)


## La faille avant d'être ouverte : des fentes d'encre et une jauge d'eau qui monte avec la marée.
func _draw_fissure() -> void:
	var c := rift()
	var ink := Art.etc("nappe", "trait")
	var col := _sap()
	var level := Maree.level()
	var ready_now := state == "portee" and level >= tide_min
	draw_arc(c, 34.0, 0.0, TAU, 32, Color(ink, 0.55), 5.0)
	draw_arc(c, 34.0, -PI * 0.5, -PI * 0.5 + TAU * level, 32, Color(col, 0.75 if ready_now else 0.45), 3.0)
	for a in [0.4, 1.9, 3.3, 4.6]:
		var d := Vector2.from_angle(a)
		draw_line(c + d * 10.0, c + d * (22.0 + 8.0 * sin(a * 3.0)), Color(ink, 0.9), 3.0)
	if ready_now:
		draw_circle(c, 18.0 + 4.0 * sin(t * 6.0), Color(col, 0.35))

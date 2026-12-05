## Graine-boussole (objectif à l'arrivée, 30/11) : les sept pierres du sanctuaire de la Graine sont les
## sept gardiens de l'aventure. Le but se lit sans un mot dès le réveil, et à chaque retour à la graine :
##   - chaque pierre porte le signe d'un gardien, à la couleur de sa région, et se tient du côté de sa
##     région (la pierre la plus proche de l'axe du secteur) ; la pierre qui reste, en haut, est celle de
##     la Flétrissure, sombre ;
##   - « dormant » : le signe est gravé, éteint (région à venir, ou fermée dans la démo) ;
##   - « courant » : le gardien à vaincre maintenant (région de l'objectif suivi) ; son signe brille, bat
##     avec l'appel de son morceau (beat_pulse.gd) et un fil de sa couleur part de la pierre vers sa région ;
##   - « vaincu » : le signe garde sa couleur, des fleurs poussent au pied de la pierre ;
##   - « racines » : sa vraie forme aussi est vaincue, sous terre (descente_traces.gd) : en plus, des
##     radicelles claires couvrent la pierre.
## Dessin seulement : sanctuary.gd lit stone_kinds() et state() pour celui de la Graine.
extends RefCounted

const Regions = preload("res://scripts/regions.gd")
const Demo = preload("res://scripts/demo.gd")
const Lieux = preload("res://scripts/world_art/lieux.gd")
const Traces = preload("res://scripts/world_art/descente_traces.gd")

## Gardien de la pierre qui ne regarde aucune région : la Flétrissure, sous la graine.
const FLETRISSURE := "fletrissure"
## Longueur du fil (px du monde) depuis le pied de la pierre, et écart entre ses perles.
const THREAD_LEN := 260.0
const THREAD_STEP := 18.0
## Vitesse des perles du fil (px/s), vers la région.
const THREAD_FLOW := 40.0


## Autoload par son nœud (Game, Objectives) : les tests qui préchargent ce script le compilent avant
## les autoloads.
static func _node(n: String) -> Node:
	var ml := Engine.get_main_loop()
	return (ml as SceneTree).root.get_node_or_null(n) if ml is SceneTree else null


static func _flags() -> Dictionary:
	var g := _node("Game")
	return g.flags if g != null else {}


## Gardien de chaque pierre (index 0 à STONES - 1) : une région, ou FLETRISSURE. Chaque région prend,
## dans l'ordre des branches, la pierre libre la plus proche de l'axe de son secteur.
static func stone_kinds() -> Array:
	if not _kinds.is_empty():
		return _kinds.duplicate()
	var out: Array = []
	out.resize(Lieux.STONES)
	out.fill(FLETRISSURE)
	var free: Array = range(Lieux.STONES)
	for reg in Regions.ids():
		if free.is_empty():
			break
		var a := Regions.angle_of(reg)
		var best: int = free[0]
		var best_d := INF
		for i in free:
			var d := absf(angle_difference(stone_angle(i), a))
			if d < best_d:
				best_d = d
				best = i
		out[best] = reg
		free.erase(best)
	_kinds = out
	return out.duplicate()


## Pierres déjà réparties (elles ne changent pas en cours de partie), et gardien courant de l'image
## (lu par sept pierres et six stèles : une fois par image suffit).
static var _kinds: Array = []
static var _current := ""
static var _current_frame := -1


## Angle de la pierre i autour du centre (sans le petit écart de chaque sanctuaire).
static func stone_angle(i: int) -> float:
	return TAU * i / Lieux.STONES - PI / 2.0


## État d'un gardien : "racines" (vraie forme vaincue aussi), "vaincu", "courant" ou "dormant".
static func state(kind: String, flags = null) -> String:
	if flags == null:
		flags = _flags()
	if kind == FLETRISSURE:
		if bool(flags.get("finale_vaincue", false)): # Objectives.FINALE_WON
			return "vaincu"
		if Regions.all_purified(flags) and not Demo.active():
			return "courant"
		return "dormant"
	if bool(flags.get(Regions.boss_flag(kind), false)):
		return "racines" if Traces.stage(kind, flags) == "apres" else "vaincu"
	if not Demo.region_open(kind):
		return "dormant"
	return "courant" if current_region() == kind else "dormant"


## Région du gardien à vaincre maintenant : celle de l'objectif suivi, si son boss attend encore.
static func current_region() -> String:
	var f := Engine.get_process_frames()
	if f == _current_frame:
		return _current
	_current = _current_region()
	_current_frame = f
	return _current


## Oublie le gardien courant de l'image (tests : drapeaux changés dans la même image).
static func forget() -> void:
	_current_frame = -1


static func _current_region() -> String:
	var flags := _flags()
	var obj := _node("Objectives")
	var reg: String = obj.followed_region() if obj != null else ""
	if reg == "" or bool(flags.get(Regions.boss_flag(reg), false)):
		# Objectif commun (premier nœud) ou région finie : la première région pas encore libérée.
		for id in Regions.ids():
			if not bool(flags.get(Regions.boss_flag(id), false)) and Demo.region_open(id):
				return id
		return ""
	return reg


## Couleur d'un gardien : celle de sa région ; la Flétrissure est d'encre et de cendre.
static func color(kind: String) -> Color:
	if kind == FLETRISSURE:
		return Art.ec("cendre", "clair")
	return Regions.color(Regions.def(kind).get("color", "#e0d6b8"))


## Le signe d'un gardien, centré en c, d'une demi-taille s, trait w. Une forme par gardien (lisible sans
## la couleur, palettes-regions-daltonisme) :
## Ronce une épine sur sa tige, Spore un chapeau de champignon, Vent une spirale, Sève une goutte, Aube un
## soleil à huit rais, Racine une racine en trident, Flétrissure une graine fendue.
static func sigil(ci: CanvasItem, kind: String, c: Vector2, s: float, col: Color, w := 1.6) -> void:
	match kind:
		"ronce":
			ci.draw_line(c + Vector2(0, s), c + Vector2(0, -s), col, w, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(0, -s * 0.15), c + Vector2(s * 0.75, -s * 0.6), c + Vector2(0, -s * 0.45)]), col, w, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(0, s * 0.45), c + Vector2(-s * 0.75, s * 0.05), c + Vector2(0, s * 0.15)]), col, w, true)
		"spore":
			ci.draw_arc(c + Vector2(0, -s * 0.05), s, PI, TAU, 12, col, w, true)
			ci.draw_line(c + Vector2(-s, -s * 0.05), c + Vector2(s, -s * 0.05), col, w, true)
			ci.draw_line(c + Vector2(0, -s * 0.05), c + Vector2(0, s), col, w, true)
		"vent":
			var pts := PackedVector2Array()
			for k in 14:
				var u := float(k) / 13.0
				pts.append(c + Vector2.from_angle(u * TAU * 1.25 + PI) * s * (0.15 + 0.85 * u))
			ci.draw_polyline(pts, col, w, true)
		"seve":
			ci.draw_polyline(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.62, s * 0.25), c + Vector2(s * 0.4, s * 0.8),
				c + Vector2(0, s), c + Vector2(-s * 0.4, s * 0.8), c + Vector2(-s * 0.62, s * 0.25), c + Vector2(0, -s)]), col, w, true)
		"aube":
			ci.draw_circle(c, s * 0.32, col)
			for k in 8:
				var d := Vector2.from_angle(TAU * k / 8.0)
				ci.draw_line(c + d * s * 0.5, c + d * s * (1.0 if k % 2 == 0 else 0.78), col, w * 0.85, true)
		"racine":
			ci.draw_line(c + Vector2(0, -s), c + Vector2(0, s * 0.2), col, w, true)
			ci.draw_line(c + Vector2(0, s * 0.2), c + Vector2(-s * 0.8, s), col, w, true)
			ci.draw_line(c + Vector2(0, s * 0.2), c + Vector2(s * 0.8, s), col, w, true)
			ci.draw_line(c + Vector2(0, s * 0.2), c + Vector2(0, s), col, w, true)
		_:
			# Graine fendue : une amande, une fente en éclair.
			ci.draw_arc(c, s * 0.8, 0.0, TAU, 14, col, w, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-s * 0.1, -s * 0.8), c + Vector2(s * 0.2, -s * 0.15),
				c + Vector2(-s * 0.2, s * 0.2), c + Vector2(s * 0.1, s * 0.8)]), col, w, true)


## Vaincu, avec ou sans ses racines (« vaincu », « racines ») : couleurs gardées, fleurs au pied.
static func defeated(st: String) -> bool:
	return st == "vaincu" or st == "racines"


## Le signe sur la pierre (pied en p, penche lean) selon l'état ; beat : 0 à 1, pulsation de l'appel.
static func draw_on_stone(ci: CanvasItem, kind: String, p: Vector2, i: int, lean: float, st: String, t: float, beat := 0.0) -> void:
	var rc := Lieux.rune_pos(p, i, lean)
	var col := color(kind)
	var s := 5.5
	match st:
		"dormant":
			# Gravé, éteint : un creux sombre, un reflet clair d'un cheveu plus bas.
			sigil(ci, kind, rc + Vector2(0, 0.8), s, Color(1, 1, 1, 0.12), 1.4)
			sigil(ci, kind, rc, s, Color(Art.c("contour"), 0.55), 1.4)
		"courant":
			var pulse := 0.5 + 0.5 * sin(t * 2.6)
			var k := maxf(pulse * 0.6, beat)
			ci.draw_circle(rc, 13.0 + 5.0 * beat, Color(col, 0.14 + 0.24 * k))
			ci.draw_circle(rc, 6.5, Color(col, 0.12 + 0.18 * k))
			sigil(ci, kind, rc, s * (1.0 + 0.18 * beat), Color(Art.c("contour"), 0.8), 3.0)
			sigil(ci, kind, rc, s * (1.0 + 0.18 * beat), col.lightened(0.15 + 0.3 * beat), 1.7)
		_:
			if st == "racines":
				Traces.draw_rootlets(ci, p, Lieux.stone_height(i), lean, i, col)
			ci.draw_circle(rc, 8.0, Color(col, 0.14))
			sigil(ci, kind, rc, s, Color(Art.c("contour"), 0.7), 2.8)
			sigil(ci, kind, rc, s, col, 1.6)


## Fleurs au pied d'une pierre dont le gardien est vaincu (couleurs de sa région, toujours les mêmes).
static func draw_flowers(ci: CanvasItem, kind: String, p: Vector2, i: int) -> void:
	var col := color(kind)
	var tones := [col.lightened(0.35), Color(0.97, 0.95, 0.88), col.lightened(0.1)]
	var r := RandomNumberGenerator.new()
	r.seed = 4091 + 97 * i
	for k in 4:
		var at := p + Vector2(r.randf_range(-13.0, 13.0), r.randf_range(-2.0, 5.0))
		var tone: Color = tones[k % tones.size()]
		ci.draw_line(at, at + Vector2(0, -5), Art.mc("commun", "", "seve").darkened(0.3), 1.0, true)
		for petal in 5:
			ci.draw_circle(at + Vector2(0, -6) + Vector2.from_angle(TAU * petal / 5.0 + k) * 1.8, 1.4, tone)
		ci.draw_circle(at + Vector2(0, -6), 0.9, Color(0.95, 0.8, 0.35))


## Fil du gardien courant, au sol : des perles de sa couleur qui partent de sa pierre (pied en from)
## vers sa région (direction dir), plus vives sur les temps de l'appel.
static func draw_thread(ci: CanvasItem, kind: String, from: Vector2, dir: Vector2, t: float, alpha: float, beat := 0.0) -> void:
	if alpha <= 0.01:
		return
	var col := color(kind)
	var side := dir.orthogonal()
	var s := fmod(t * THREAD_FLOW, THREAD_STEP)
	while s < THREAD_LEN:
		var k := s / THREAD_LEN
		var fade := clampf(k * 6.0, 0.0, 1.0) * clampf((1.0 - k) * 2.5, 0.0, 1.0)
		var p := from + dir * s + side * sin(s * 0.03 - t * 1.4) * 4.0 * k
		var a := alpha * fade
		ci.draw_circle(p, 6.0 + 3.0 * beat, Color(col, (0.16 + 0.2 * beat) * a))
		ci.draw_circle(p, 3.0 + 1.0 * beat, Color(Art.c("contour"), 0.5 * a))
		ci.draw_circle(p, 2.2 + 1.0 * beat, Color(col.lightened(0.2), a))
		s += THREAD_STEP

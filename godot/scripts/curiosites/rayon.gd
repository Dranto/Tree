## Trouvaille d'Aube « Le rayon dévié » : un rayon tombe d'une faille ; trois cristaux, qui tournent d'un cran à chaque coup reçu, le renvoient ; bien orientés, il atteint une porte de verre fendue qui éclate.
##
## Entrée de regions/aube.json › curiosites : {"sorte": "rayon", "graft": "greffe_rayon_devie", ...}.
## Facultatif : « crans » (8, positions d'un cristal sur un tour), « depart » (crans de départ des trois
## cristaux). Le dessin du lieu (faille, cristaux, porte) est en repère local : CRYSTALS, SOURCE, DOOR.
## Le tracé ne connaît qu'une solution (A → B → C → porte) ; un cristal qui renvoie le rayon vers le
## suivant se fige (il brille et ne tourne plus), pour que le tir automatique ne le dérègle pas.
## Aucun texte : le rayon montre jusqu'où il va.
extends Curiosite

const Cible = preload("res://scripts/curiosites/aube_cible.gd")
const F = preload("res://scripts/world_art/falaise_outils.gd")
const O = preload("res://scripts/world_art/outils.gd")

## Faille d'où tombe le rayon, et sa direction (vers le premier cristal).
const SOURCE := Vector2(-150, -140)
const SOURCE_DIR := Vector2(0, 1)
## Les trois cristaux (repère local), et la porte de verre.
const CRYSTALS := [Vector2(-150, 40), Vector2(30, -140), Vector2(170, 0)]
const DOOR := Vector2(170, -190)
## Rayon d'un cristal (touché par le rayon, et par les coups), demi-largeur de la porte pour le rayon.
const CRYSTAL_R := 16.0
const DOOR_R := 22.0
## Longueur du rayon renvoyé, s'il ne touche rien.
const RAY_LEN := 360.0
## Temps entre deux crans (un coup multiple ne fait tourner que d'un cran).
const TURN_GAP := 0.35
## Durée du tour visible d'un cran, et temps de charge de la porte touchée avant qu'elle éclate.
const TURN_TIME := 0.16
const CHARGE := 0.9
## Distance au-delà de laquelle le lieu ne se redessine plus à chaque image.
const REDRAW_DIST := 1100.0
## Étendue du dessin autour du lieu (cristaux, porte, rayon perdu de RAY_LEN) : hors de la vue élargie
## d'autant, le redessin ne changerait pas l'image.
const VIEW_MARGIN := 640.0
## Les cristaux ne sont des cibles (main.big_enemies) qu'à moins de ACTIVE_DIST px du héros.
const ACTIVE_DIST := 900.0

var steps := 8
## Cran de chaque cristal, angle montré (il rattrape le cran) et temps depuis le dernier cran.
var notch: Array = []
var shown: Array = []
var gap: Array = []
## Cibles frappables (aube_cible.gd), une par cristal.
var targets: Array = []
## Dernier tracé : points du rayon (repère local) et noms touchés dans l'ordre (0, 1, 2 ou "porte").
var path: Array = []
var chain: Array = []
var charge := 0.0
## Porte éclatée (résolue) : éclats tombés, montrés par le dessin.
var broken := 0.0


func setup() -> void:
	steps = maxi(4, int(data.get("crans", 8)))
	var start: Array = data.get("depart", [3, 5, 2])
	for i in CRYSTALS.size():
		var n := int(start[i]) if i < start.size() else 0
		notch.append(posmod(n, steps))
		shown.append(_angle(i))
		gap.append(TURN_GAP)
	_trace()


func _ready() -> void:
	super._ready()
	var spots: Array = [position + SOURCE, position + DOOR]
	for c in CRYSTALS:
		spots.append(position + c)
	Cible.clear_decor(main, spots, 46.0)
	if done:
		return
	for i in CRYSTALS.size():
		var c := Cible.new()
		c.radius = CRYSTAL_R
		c.tag = "cristal"
		c.position = position + CRYSTALS[i]
		c.hit = _on_hit.bind(i)
		c.enter(main, get_parent() if get_parent() != null else self)
		targets.append(c)


func _exit_tree() -> void:
	for c in targets:
		if is_instance_valid(c):
			c.leave()
			c.queue_free()
	targets.clear()


## Angle (radians) du cran du cristal i.
func _angle(i: int) -> float:
	return TAU * float(notch[i]) / float(steps)


## Cran juste du cristal i : celui qui envoie le rayon vers l'élément suivant (porte pour le dernier).
func solution(i: int) -> int:
	var to: Vector2 = DOOR if i == CRYSTALS.size() - 1 else CRYSTALS[i + 1]
	return posmod(roundi((to - CRYSTALS[i]).angle() / TAU * steps), steps)


## Un coup sur le cristal i : un cran de plus, sauf s'il est figé ou qu'il vient de tourner.
func _on_hit(_c, _amount: float, _crit: bool, i: int) -> void:
	turn(i)


## Tourne le cristal i d'un cran (coup reçu) ; sans effet s'il est figé ou vient de tourner.
func turn(i: int) -> void:
	if done or locked(i) or gap[i] < TURN_GAP:
		return
	notch[i] = (int(notch[i]) + 1) % steps
	gap[i] = 0.0
	Sfx.play("aube_cristal", position + CRYSTALS[i])
	var before := chain.size()
	_trace()
	if chain.size() > before and main != null and main.get("fx") != null:
		main.fx.ring(position + CRYSTALS[i], 8.0, 60.0, 0.4, Color("fff4c8"), 2.0)
	Redessin.une_fois(self)


## Vrai si le cristal i renvoie déjà le rayon vers l'élément suivant du tracé (il ne tourne plus).
func locked(i: int) -> bool:
	var k := chain.find(i)
	return k >= 0 and k + 1 < chain.size()


## Suit le rayon depuis la faille : chaque cristal touché le renvoie dans la direction de son cran.
func _trace() -> void:
	path = [SOURCE]
	chain = []
	var from := SOURCE
	var dir := SOURCE_DIR
	var skip := -1
	for _i in CRYSTALS.size() + 1:
		var h := _first_hit(from, dir, skip)
		if h.is_empty():
			path.append(from + dir * RAY_LEN)
			break
		path.append(h["at"])
		# Un cristal déjà éclairé ne relance pas le rayon (pas de boucle) et ne fige pas celui qui l'y renvoie.
		if chain.has(h["what"]):
			break
		chain.append(h["what"])
		if str(h["what"]) == "porte":
			break
		var i: int = h["what"]
		from = CRYSTALS[i]
		dir = Vector2.from_angle(_angle(i))
		skip = i
	for i in targets.size():
		if is_instance_valid(targets[i]):
			targets[i].masked = locked(i)


## Premier élément touché par un rayon (départ, direction), sans « skip » : {at, what} ou {}.
func _first_hit(from: Vector2, dir: Vector2, skip: int) -> Dictionary:
	var best := {}
	var best_d := RAY_LEN
	var items: Array = []
	for i in CRYSTALS.size():
		if i != skip:
			items.append([i, CRYSTALS[i], CRYSTAL_R])
	items.append(["porte", DOOR, DOOR_R])
	for it in items:
		var rel: Vector2 = it[1] - from
		var along := rel.dot(dir)
		if along <= 0.0 or along > best_d:
			continue
		if absf(rel.cross(dir)) < float(it[2]):
			best_d = along
			best = {"at": it[1], "what": it[0]}
	return best


func tick(delta: float, dist: float) -> void:
	for c in targets:
		if is_instance_valid(c):
			c.set_active(dist < ACTIVE_DIST)
	for i in gap.size():
		gap[i] += delta
	# Le héros ne traverse pas les cristaux ni la porte.
	var p = main.player
	for c in CRYSTALS + [DOOR]:
		var w: Vector2 = position + c
		var r: float = CRYSTAL_R + float(p.radius)
		var off: Vector2 = p.position - w
		if off.length_squared() < r * r and off.length_squared() > 0.01:
			p.position = w + off.normalized() * r
	if chain.has("porte"):
		charge += delta
		if charge >= CHARGE:
			Sfx.play("aube_eclat", position + DOOR)
			if main.get("fx") != null:
				for k in 8:
					main.fx.ring(position + DOOR, 6.0, 40.0 + 12.0 * k, 0.5, Color("f2f7fa"), 2.0)
			solve(position + DOOR + Vector2(0, 46))
	else:
		charge = 0.0
	if dist < REDRAW_DIST and Redessin.vue(self, VIEW_MARGIN):
		Redessin.une_fois(self)


func _process(delta: float) -> void:
	var moving := false
	for i in shown.size():
		var target := _angle(i)
		var d := angle_difference(float(shown[i]), target)
		if absf(d) > 0.001:
			shown[i] = float(shown[i]) + d * minf(1.0, delta / TURN_TIME * 2.0)
			moving = true
	if done:
		broken = minf(1.0, broken + delta * 1.5)
	if (moving or done) and main != null and main.get("player") != null \
			and main.player.position.distance_to(position) < REDRAW_DIST and Redessin.vue(self, VIEW_MARGIN):
		Redessin.une_fois(self)


func on_solved() -> void:
	_trace()
	for c in targets:
		if is_instance_valid(c):
			c.leave()


func restore() -> void:
	for i in notch.size():
		notch[i] = solution(i)
		shown[i] = _angle(i)
	_trace()
	broken = 1.0
	for c in targets:
		if is_instance_valid(c):
			c.leave()


# --- Dessin ---

func _etat() -> String:
	if main != null and main.get("ground") != null:
		return "ravive" if main.ground.life_at(position) > 0.45 else "fletri"
	return "fletri"


func _draw() -> void:
	var etat := _etat()
	_draw_cliff(etat)
	_draw_door(etat)
	for i in CRYSTALS.size():
		_draw_crystal(i, etat)
	_draw_ray()


## Bloc de calcaire en surplomb, fendu : la lumière en tombe.
func _draw_cliff(etat: String) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5071
	F.block(self, SOURCE + Vector2(0, -6), 46.0, 34.0, r, etat)
	var crack := PackedVector2Array([SOURCE + Vector2(-3, -36), SOURCE + Vector2(2, -24), SOURCE + Vector2(-2, -14), SOURCE + Vector2(1, -4)])
	O.brush(self, crack, 5.0, Color("fff4c8", 0.35))
	O.brush(self, crack, 1.6, Color("fffde6", 0.95))


## Arche de calcaire et sa vitre fendue ; éclatée, des éclats au pied et une lueur d'or dedans.
func _draw_door(etat: String) -> void:
	var stone: Dictionary = F.pal(etat, "pierre")
	var glass: Dictionary = F.pal(etat, "verre")
	var base := DOOR + Vector2(0, 26)
	O.cast_shadow(self, base, 40.0, 70.0)
	var w := 22.0
	var h := 62.0
	var arch := PackedVector2Array()
	for k in 13:
		var a := PI + PI * k / 12.0
		arch.append(Vector2(base.x, base.y - h + 22.0) + Vector2(cos(a) * w, sin(a) * 22.0))
	var pane := PackedVector2Array([Vector2(base.x - w, base.y)])
	pane.append_array(arch)
	pane.append(Vector2(base.x + w, base.y))
	# Montants et cintre de pierre.
	var outer := PackedVector2Array([Vector2(base.x - w - 9, base.y + 2)])
	for k in 13:
		var a := PI + PI * k / 12.0
		outer.append(Vector2(base.x, base.y - h + 22.0) + Vector2(cos(a) * (w + 9.0), sin(a) * 31.0))
	outer.append(Vector2(base.x + w + 9, base.y + 2))
	O.part(self, outer, stone, 1.3, 0.8, 0.4)
	if broken < 1.0:
		var lit := clampf(charge / CHARGE, 0.0, 1.0)
		O.poly(self, pane, glass["ombre"].lerp(Color("fff4c8"), lit * 0.8))
		O.poly(self, PackedVector2Array([pane[0], pane[3], pane[6], pane[7]]), Color(glass["clair"].lerp(Color("fffde6"), lit), 0.85))
		# La fente.
		var c := base + Vector2(-3, -30)
		var crack := [c + Vector2(-14, -18), c + Vector2(-4, -6), c, c + Vector2(6, 10), c + Vector2(15, 24)]
		O.brush(self, PackedVector2Array(crack), 1.2, Color(glass["reflet"], 0.9))
		O.brush(self, PackedVector2Array([c, c + Vector2(12, -10), c + Vector2(20, -12)]), 1.0, Color(glass["reflet"], 0.7))
	if broken > 0.0:
		# Ouverte : le fond d'or, et les éclats tombés au pied.
		O.poly(self, pane, Color(Color("3a2c14"), broken))
		draw_circle(base + Vector2(0, -26), 14.0 * broken, Color("ffd162", 0.35 * broken))
		var r := RandomNumberGenerator.new()
		r.seed = 9183
		for k in 9:
			var p := base + Vector2(r.randf_range(-30, 30), r.randf_range(-2, 12) * broken + 2.0)
			var a := r.randf() * PI
			var d := Vector2.from_angle(a) * Vector2(1.0, 0.55) * r.randf_range(3.0, 6.0)
			var n := Vector2(-d.y, d.x) * 0.3
			O.poly(self, PackedVector2Array([p - d, p + n, p + d]), glass["clair"])
			O.poly(self, PackedVector2Array([p - d, p - n, p + d]), glass["ombre"])


## Cristal sur son socle à crans ; la facette claire montre où il renvoie la lumière.
func _draw_crystal(i: int, etat: String) -> void:
	var c: Vector2 = CRYSTALS[i]
	var stone: Dictionary = F.pal(etat, "roche")
	var glass: Dictionary = F.pal("ravive" if locked(i) or done else etat, "verre")
	var a: float = shown[i]
	var dir := Vector2.from_angle(a)
	O.cast_shadow(self, c + Vector2(0, 8), 27.0, 38.0)
	# Socle plat (vue de trois quarts) et ses crans.
	var socle := O.blob(c + Vector2(0, 6), 27.0, 13.0, 3.0 + i, 0.05)
	O.part(self, socle, stone, 1.1, 0.8, 0.2)
	for k in steps:
		var q := c + Vector2(0, 6) + Vector2.from_angle(TAU * k / steps) * Vector2(22.0, 10.5)
		draw_circle(q, 1.3, Color(stone["ombre"], 0.9))
	# Le cristal, penché vers son cran.
	var lean := dir.x * 0.35
	F.prism(self, c + Vector2(0, 4), 10.0, 40.0, lean, glass)
	# Bec de lumière : la facette qui renvoie le rayon.
	var tip := c + Vector2(0, -12) + dir * Vector2(20.0, 10.0)
	O.poly(self, PackedVector2Array([c + Vector2(0, -12) + dir.orthogonal() * 5.0, tip, c + Vector2(0, -12) - dir.orthogonal() * 5.0]), Color(glass["reflet"], 0.9))
	if locked(i) or done:
		draw_circle(c + Vector2(0, -16), 16.0, Color("fff4c8", 0.18 + 0.06 * sin(t * 3.0 + i)))


## Le rayon : un large voile d'or et un fil clair, qui tremblent un peu ; poussières dans la lumière.
func _draw_ray() -> void:
	if path.size() < 2:
		return
	var pts := PackedVector2Array()
	for k in path.size():
		var q: Vector2 = path[k]
		# Le rayon passe au niveau de la facette des cristaux et au milieu de la vitre.
		if k > 0 and q in CRYSTALS:
			q += Vector2(0, -12)
		elif k > 0 and q == DOOR:
			q += Vector2(0, -4)
		pts.append(q)
	var flick := 0.85 + 0.15 * sin(t * 7.0)
	draw_polyline(pts, Color("ffd162", 0.16 * flick), 14.0, true)
	draw_polyline(pts, Color("fff4c8", 0.45 * flick), 5.0, true)
	draw_polyline(pts, Color("fffde6", 0.95), 1.6, true)
	for k in range(1, pts.size()):
		var a: Vector2 = pts[k - 1]
		var b: Vector2 = pts[k]
		var n := int(a.distance_to(b) / 40.0)
		for j in n:
			var u := fposmod(float(j) / maxf(1.0, n) + t * 0.12, 1.0)
			var q := a.lerp(b, u) + (b - a).orthogonal().normalized() * sin(t * 2.0 + j * 1.7) * 4.0
			draw_circle(q, 1.1, Color("fffde6", 0.6))
	# Bout du rayon perdu : une tache de lumière au sol.
	if chain.is_empty() or str(chain[-1]) != "porte":
		var end: Vector2 = pts[pts.size() - 1]
		draw_set_transform(end, 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, 12.0, Color("ffd162", 0.25 * flick))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

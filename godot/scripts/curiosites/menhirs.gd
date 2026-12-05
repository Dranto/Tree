## Trouvaille « Les menhirs percés » (hauts plateaux de Vent) : trois menhirs troués sifflent chacun une note quand une rafale passe pendant que le héros s'abrite derrière eux ; quand les trois chantent ensemble (un accord dans la gamme de la zone), la cendre s'envole et découvre le nid oublié du Harfang.
##
## Entrée de regions/vent.json › curiosites : {"sorte": "menhirs", "menhirs": [[x, y], …] (px depuis
## le nid, au centre), "tenue": 32 (s pendant lesquelles un menhir continue de chanter)}.
## À l'abri : derrière le menhir dans le sens de la rafale en cours (Wind.active.dir), à moins de
## SHELTER_BACK px et SHELTER_SIDE px de son axe ; la rafale ne l'y pousse pas. Le réglage « Rafales »
## des options ne change rien à l'énigme.
extends Curiosite

const Wind = preload("res://scripts/wind.gd")
const Plateau = preload("res://scripts/decor_plateau.gd")
const O = preload("res://scripts/world_art/outils.gd")

## Rayon d'un menhir (obstacle) et sa hauteur (px).
const RADIUS := 22.0
const HEIGHT := 94.0
## Hauteur du trou dans la pierre.
const HOLE_Y := 60.0
## L'abri : profondeur derrière le menhir et demi-largeur.
const SHELTER_BACK := 120.0
const SHELTER_SIDE := 36.0
## Force de rafale (0 à 1) qui fait chanter un menhir.
const SING := 0.35
## Hauteurs demandées des trois notes (fondamentale, tierce, quinte) : Sfx les pose dans la gamme.
const NOTES := [1.0, 1.2599, 1.4983]

## Un menhir par entrée : {"pos": local, "hum": s de chant restantes, "body": nœud du calque trié}.
var stones: Array = []
var tenue := 32.0
## La cendre qui s'envole du nid (0 → 1).
var reveal := 0.0
var _etat := ""


class Body extends Node2D:
	var owner_curio
	var index := 0

	func _draw() -> void:
		owner_curio.draw_menhir(self, index)


func setup() -> void:
	tenue = float(data.get("tenue", tenue))
	var list: Array = data.get("menhirs", [[0, -130], [113, 65], [-113, 65]])
	var layer: Node = main.get("actors_layer") if main != null else null
	for i in list.size():
		var e = list[i]
		if not (e is Array and e.size() >= 2):
			continue
		var s := {"pos": Vector2(float(e[0]), float(e[1])), "hum": 0.0}
		var b := Body.new()
		b.owner_curio = self
		b.index = stones.size()
		if layer != null:
			b.position = position + s["pos"]
			layer.add_child(b)
		else:
			b.position = s["pos"]
			add_child(b)
		s["body"] = b
		stones.append(s)
	if layer != null:
		tree_exiting.connect(func():
			for s in stones:
				if is_instance_valid(s["body"]):
					s["body"].queue_free())


## Les menhirs arrêtent le héros (pas un obstacle du décor : flora.bushes reste celui du décor cuit).
func _physics_process(delta: float) -> void:
	super(delta)
	if main == null or main.get("player") == null:
		return
	var p = main.player
	if p.position.distance_to(position) > 400.0:
		return
	for s in stones:
		var c: Vector2 = position + s["pos"]
		var d: Vector2 = p.position - c
		var m: float = RADIUS + p.radius
		if d.length_squared() < m * m:
			p.position = c + (d.normalized() if d.length() > 0.01 else Vector2.DOWN) * m


func restore() -> void:
	reveal = 1.0
	Redessin.une_fois(self)
	for s in stones:
		Redessin.une_fois(s["body"])


## Vent de la région, ou null (tests sans région à vent).
func _wind():
	var w = Wind.active
	return w if w != null and is_instance_valid(w) else null


## Vrai si le héros (pos, monde) s'abrite derrière le menhir i quand le vent souffle vers « dir ».
func sheltered(i: int, pos: Vector2, dir: Vector2) -> bool:
	var rel: Vector2 = pos - (position + stones[i]["pos"])
	var along := rel.dot(dir)
	return along > RADIUS and along < SHELTER_BACK and absf(rel.dot(dir.orthogonal())) < SHELTER_SIDE


func singing() -> int:
	var n := 0
	for s in stones:
		if s["hum"] > 0.0:
			n += 1
	return n


func tick(delta: float, dist: float) -> void:
	for s in stones:
		if s["hum"] > 0.0:
			s["hum"] = maxf(0.0, s["hum"] - delta)
			if s["hum"] <= 0.0:
				Redessin.une_fois(s["body"])
	var w = _wind()
	if w == null or dist > 600.0:
		return
	var p = main.player
	for i in stones.size():
		if not sheltered(i, p.position, w.dir):
			continue
		# À l'abri, la rafale ne pousse pas (wind.gd pousse, on annule ici).
		if p.dash_time <= 0.0 and not main.in_boss_fight():
			p.position -= w.push_at(p.position) * delta
		if w.state == "rafale" and w.strength >= SING and stones[i]["hum"] <= 0.0:
			sing(i)
		break


## Le menhir i se met à chanter (sa note, un anneau clair) ; les trois ensemble résolvent l'énigme.
func sing(i: int) -> void:
	var s: Dictionary = stones[i]
	s["hum"] = tenue
	var at: Vector2 = position + s["pos"] + Vector2(0, -HOLE_Y)
	Sfx.play("vent_appel", at, NOTES[i % NOTES.size()])
	if main != null and main.get("fx") != null:
		main.fx.ring(at, 6.0, 60.0, 0.7, Art.ec("vent", "clair"), 3.0)
	Redessin.une_fois(s["body"])
	if singing() >= stones.size():
		solve(position)


func on_solved() -> void:
	for s in stones:
		s["hum"] = tenue
		Redessin.une_fois(s["body"])


func _process(delta: float) -> void:
	if done and reveal < 1.0:
		reveal = minf(1.0, reveal + delta / 1.6)
	if main == null or main.get("player") == null:
		return
	if main.player.position.distance_to(position) > 1500.0:
		return
	Redessin.une_fois(self)
	var e := _etat_at(position)
	var any := e != _etat
	_etat = e
	for s in stones:
		if any or s["hum"] > 0.0 or done:
			Redessin.une_fois(s["body"])
	# Après l'accord, les menhirs continuent de chanter doucement.
	if done:
		for s in stones:
			s["hum"] = maxf(s["hum"], 1.0)


func _etat_at(p: Vector2) -> String:
	if main != null and main.get("flora") != null and main.flora.get("ground") != null:
		return "ravive" if main.flora.ground.life_at(p) > main.flora.ALIVE else "fletri"
	return "fletri"


# --- Dessin ---

## Au sol : le tas de cendre sur le nid, qui s'envole sous le vent, puis le nid de brindilles.
func _draw() -> void:
	var w = _wind()
	var down: Vector2 = w.dir if w != null else Vector2(-0.76, -0.65)
	var etat := _etat if _etat != "" else "fletri"
	if reveal > 0.0:
		# Le nid : une large couronne de brindilles grises, des plumes de cendre, une coquille brisée.
		var k := Anim.ease_out(reveal)
		var twig: Dictionary = Plateau.P.pal(etat, "bois")
		O.poly(self, O.blob(Vector2.ZERO, 50.0, 22.0, 2.0, 0.1, 22), Color(0.04, 0.03, 0.05, 0.4 * k))
		O.poly(self, O.blob(Vector2(0, -2), 34.0, 13.0, 3.0, 0.1, 20), Color(twig["ombre"].darkened(0.3), 0.9 * k))
		var r := RandomNumberGenerator.new()
		r.seed = 7
		for i in 40:
			var a := r.randf() * TAU
			var rr := r.randf_range(0.75, 1.05)
			var c := Vector2(cos(a) * 42.0 * rr, sin(a) * 17.0 * rr - 3.0)
			var d := Vector2.from_angle(a + PI * 0.5 + r.randf_range(-0.6, 0.6)) * r.randf_range(10.0, 20.0)
			var col: Color = twig["reflet"] if i % 4 == 0 else (twig["clair"] if i % 4 != 1 else twig["ombre"])
			O.brush(self, PackedVector2Array([c - d, c + d * Vector2(1.0, 0.5)]), 2.0, Color(col, k))
		# Coquille brisée et duvet au creux du nid.
		O.part(self, O.blob(Vector2(-8, -4), 9.0, 6.0, 1.0, 0.1, 14), {"clair": Color(Plateau.P.pal("ravive", "plume"), k), "ombre": Color(Plateau.P.pal("fletri", "plume"), k), "reflet": Color(1, 1, 1, k)}, 1.0, 1.0, 0.6)
		O.part(self, O.blob(Vector2(10, -1), 7.0, 4.5, 2.0, 0.35, 12), {"clair": Color(Plateau.P.pal("ravive", "plume"), k), "ombre": Color(Plateau.P.pal("fletri", "plume"), k), "reflet": Color(1, 1, 1, k)}, 1.0, 1.0, 0.6)
		Plateau.P.feather(self, Vector2(-30, 4), -0.35, 30.0, "ravive", 0.2)
		Plateau.P.feather(self, Vector2(22, 8), -2.7, 24.0, "fletri", -0.2)
		Plateau.P.feather(self, Vector2(4, 14), -0.1, 20.0, "ravive", 0.1)
	if reveal < 1.0:
		# La cendre : un tas gris, effiloché sous le vent, qui part en mèches.
		var k := 1.0 - reveal
		var off := down * 60.0 * reveal
		O.poly(self, O.blob(off, 50.0 * (0.4 + 0.6 * k), 20.0 * k + 1.0, 4.0, 0.16, 20), Color(Art.mc("vent", "fletri", "pierre")["clair"].lerp(Color(0.5, 0.5, 0.52), 0.4), 0.9 * k))
		O.poly(self, O.blob(off + Vector2(-8, -6), 30.0 * k + 1.0, 10.0 * k + 1.0, 6.0, 0.2, 14), Color(Art.mc("vent", "fletri", "pierre")["reflet"], 0.6 * k))
		for i in 5:
			var p := off + down * (20.0 + 30.0 * i) * reveal + down.orthogonal() * (i - 2) * 8.0
			O.brush(self, O.curve(p, p + down * 10.0 + Vector2(0, -3), p + down * 22.0, 5), 1.4, Color(0.6, 0.6, 0.62, 0.5 * k * reveal))


## Un menhir percé (calque trié) : monolithe effilé, un trou ovale ; il luit et souffle quand il chante.
func draw_menhir(ci: CanvasItem, i: int) -> void:
	var etat := _etat if _etat != "" else "fletri"
	var st: Dictionary = Plateau.P.pal(etat, "pierre")
	var tilt: float = [-4.0, 3.0, -2.0][i % 3]
	var w := RADIUS * 0.95
	var hh: float = HEIGHT * float([1.0, 0.9, 1.08][i % 3])
	O.cast_shadow(ci, Vector2.ZERO, w * 2.4, hh, 0.34)
	var pts := PackedVector2Array([Vector2(-w, 3), Vector2(-w * 0.95 + tilt * 0.3, -hh * 0.35), Vector2(-w * 0.82 + tilt * 0.6, -hh * 0.7), Vector2(-w * 0.3 + tilt, -hh), Vector2(w * 0.5 + tilt, -hh * 0.93), Vector2(w * 0.85 + tilt * 0.6, -hh * 0.6), Vector2(w * 0.95 + tilt * 0.3, -hh * 0.3), Vector2(w, 3)])
	O.part(ci, pts, st, 1.5, 1.0, 0.5)
	for k in 3:
		var y: float = -hh * (0.18 + 0.2 * k) - (12.0 if k > 0 else 0.0)
		O.brush(ci, PackedVector2Array([Vector2(-w * 0.7, y + 2.0), Vector2(0, y), Vector2(w * 0.6, y + 3.0)]), 1.0, Color(st["ombre"], 0.75))
	var lichen: Color = Plateau.P.pal(etat, "lichen")
	O.poly(ci, O.blob(Vector2(-w * 0.35 + tilt * 0.7, -hh * 0.82), 4.0, 2.6, i, 0.25, 10), Color(lichen, 0.8))
	# Le trou : un ovale sombre au bord usé, traversé par le jour.
	var hole := Vector2(tilt * 0.45, -HOLE_Y * hh / HEIGHT)
	var hum: float = stones[i]["hum"]
	O.poly(ci, O.blob(hole, 9.0, 11.5, i * 3.0, 0.12, 16), Color(st["ombre"].darkened(0.5), 1.0))
	O.poly(ci, O.blob(hole + Vector2(1.0, 1.0), 6.0, 8.2, i * 5.0, 0.12, 14), Color(Art.ec("vent", "clair"), 0.4 + 0.5 * minf(1.0, hum)))
	ci.draw_arc(hole, 12.0, 0.0, TAU, 20, Color(st["reflet"], 0.55), Art.TRAIT_FIN, true)
	if hum > 0.0:
		O.poly(ci, O.blob(hole, 17.0, 19.0, 1.0, 0.05, 18), Color(Art.ec("vent", "clair"), 0.18 * clampf(hum / 3.0, 0.0, 1.0)))
	# Chant : des ondes qui sortent du trou sous le vent, et une lueur qui s'éteint avec la tenue.
	if hum > 0.0:
		var a := clampf(hum / 3.0, 0.0, 1.0)
		var w_ = _wind()
		var down: Vector2 = w_.dir if w_ != null else Vector2(-0.76, -0.65)
		for k in 3:
			var ph := fposmod(t * 0.8 + k / 3.0, 1.0)
			ci.draw_arc(hole + down * (12.0 + 46.0 * ph), 8.0 + 16.0 * ph, down.angle() - 0.9, down.angle() + 0.9, 12, Color(Art.ec("vent", "clair"), a * 0.8 * (1.0 - ph)), Art.TRAIT, true)
	var herbe: Dictionary = Plateau.P.pal(etat, "herbe")
	for k in 2:
		O.tuft(ci, Vector2((k * 2 - 1) * w * 0.9, 3.0), 9.0, herbe["clair"], herbe["ombre"], i * 7 + k, etat != "ravive")

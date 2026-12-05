## Trouvaille des galeries « Le Fouisseur » : une petite bête des terriers sort d'un trou, guette le héros, replonge et ressort plus loin ; la suivre de trou en trou à travers les galeries qui se ferment mène à son nid, où tombe la greffe. Perdue, elle retourne à son premier terrier.
##
## Entrée de etages.json › etages › 2 › curiosites : sa place (« chambre » + « decalage », ou « couloir »
## + « t ») est son premier terrier ; « trous » : les trous suivants, placés de la même façon, le dernier
## étant le nid. Facultatifs : « pres » (px, le héros assez près la fait plonger, 170), « vitesse » (px/s
## sous terre, 300), « perdu » (px, au-delà elle attend, 900), « oubli » (s passées au-delà avant qu'elle
## ne retourne au premier terrier, 8).
## Elle file sous terre en ligne droite (les portes de racines ne l'arrêtent pas) ; le héros, lui, doit
## faire avec les galeries qui se ferment.
extends Curiosite

const O = preload("res://scripts/world_art/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")

## Durée du plongeon et de la sortie (s).
const DIVE := 0.3
## Au-delà de cette distance au héros (px), elle n'est pas redessinée.
const VIEW := 1300.0
## Le premier terrier : elle ne sort qu'à moins de ceci du héros (px).
const EVEIL := 360.0
## Pas entre deux bosses de la galerie qu'elle creuse (px).
const RIDGE_STEP := 14.0

## « cache » (au premier terrier, pas encore sortie), « guette » (dehors à un trou), « plonge »,
## « file » (sous terre vers le trou suivant), « sort », « nid » (arrivée), « dort » (résolue).
var state := "cache"
## Trous, repère local : [0] = premier terrier (0, 0), le dernier = le nid.
var holes: Array = [Vector2.ZERO]
## Trou où elle est (ou d'où elle part).
var at_hole := 0
## Position de la bête (repère local).
var at := Vector2.ZERO
## 0 dehors, 1 sous terre.
var under := 1.0
## Temps passé loin d'elle (s).
var lost_t := 0.0
## Bosses de la galerie qu'elle creuse : [pos locale, instant].
var ridge: Array = []
## Le héros, pour qu'elle le regarde (repère local).
var _look := Vector2.DOWN
## Trous et nid, dessinés une fois (redessinés à la résolution).
var _ground: Node2D
var _step := 0.0


func pres() -> float:
	return float(data.get("pres", 170.0))


func nest() -> Vector2:
	return holes[holes.size() - 1]


func setup() -> void:
	z_index = 0
	var map = get_parent()
	holes = [Vector2.ZERO]
	if map != null and map.has_method("room"):
		for e in data.get("trous", []):
			if not e is Dictionary:
				continue
			var p = Curiosite.etage_position(e, map)
			if p != null:
				holes.append(p - position)
	_ground = Node2D.new()
	_ground.show_behind_parent = true
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	_reset()


func _reset() -> void:
	state = "cache"
	at_hole = 0
	at = Vector2.ZERO
	under = 1.0
	lost_t = 0.0


func restore() -> void:
	state = "dort"
	at_hole = holes.size() - 1
	at = nest()
	under = 0.0
	ridge.clear()
	Redessin.une_fois(self)
	if _ground != null:
		Redessin.une_fois(_ground)


func on_solved() -> void:
	state = "dort"
	Sfx.play("floraison", global_position + nest(), 1.1)
	if _ground != null:
		Redessin.une_fois(_ground)


## Position (monde) de la bête.
func beast_position() -> Vector2:
	return global_position + at


func tick(delta: float, dist: float) -> void:
	var pl: Vector2 = main.player.position
	var near := pl.distance_to(beast_position())
	_look = (pl - beast_position()).normalized() if near > 1.0 else _look
	match state:
		"cache":
			if near < EVEIL:
				state = "sort"
				Sfx.play("fouisseur", beast_position())
		"sort":
			under = maxf(0.0, under - delta / DIVE)
			if under <= 0.0:
				state = "nid" if at_hole == holes.size() - 1 else "guette"
		"guette":
			if near < pres():
				state = "plonge"
				Sfx.play("fouisseur", beast_position(), 0.9)
			elif _lost(delta, near):
				_back_home()
		"plonge":
			under = minf(1.0, under + delta / DIVE)
			if under >= 1.0:
				state = "file"
				ridge = [[at, t]]
		"file":
			var to: Vector2 = holes[at_hole + 1] - at
			var step := float(data.get("vitesse", 300.0)) * delta
			_step += step
			if to.length() <= step:
				at = holes[at_hole + 1]
				at_hole += 1
				state = "sort"
				Sfx.play("fouisseur", beast_position(), 1.1)
			else:
				at += to.normalized() * step
			if at.distance_to(ridge[-1][0]) >= RIDGE_STEP:
				ridge.append([at, t])
		"nid":
			if near < pres() * 0.8:
				solve(global_position + nest())
				return
			if _lost(delta, near):
				_back_home()
	# La galerie creusée s'efface.
	while not ridge.is_empty() and t - float(ridge[0][1]) > 5.0:
		ridge.pop_front()
	# Redessin seulement quand la bête ou sa galerie peuvent être à l'écran.
	if near < VIEW or (not ridge.is_empty() and main.player.position.distance_to(global_position + ridge[-1][0]) < VIEW):
		Redessin.une_fois(self)


## Le héros est-il loin depuis assez longtemps pour qu'elle l'oublie ?
func _lost(delta: float, near: float) -> bool:
	if at_hole == 0:
		return false
	lost_t = lost_t + delta if near > float(data.get("perdu", 900.0)) else 0.0
	return lost_t > float(data.get("oubli", 8.0))


## Perdue : elle replonge et retourne à son premier terrier.
func _back_home() -> void:
	_reset()
	ridge.clear()
	Redessin.une_fois(self)


# --- Dessin ---

func _pal() -> Dictionary:
	var pal := "galeries"
	var sol := Art.etc(pal, "sol")
	return {
		"trait": Art.etc(pal, "trait"), "lueur": Art.etc(pal, "lueur"), "terre": Art.etc(pal, "terre"),
		"sol": sol.lerp(Color("4a3324"), 0.55), "motte": sol.lerp(Color("9c6440"), 0.42),
		"bois": Art.bc("racine", "bois"), "bois_ombre": Art.bc("racine", "bois_ombre"), "chair": Art.bc("racine", "chair"),
		"ambre": Art.mc("racine", "ravive", "ambre"),
	}


func _draw_ground() -> void:
	var P := _pal()
	for i in holes.size() - 1:
		_draw_hole(holes[i], P, i == 0)
	_draw_nest(nest(), P)


func _draw() -> void:
	var P := _pal()
	_draw_ridge(P)
	if state == "cache" or state == "file":
		if state == "cache":
			# Deux points de lueur au fond du premier terrier.
			for s in [-1.0, 1.0]:
				draw_circle(Vector2(s * 3.0, -2.0), 1.3, Color(P["lueur"], 0.55 + 0.35 * sin(t * 1.3)))
		else:
			_draw_mound(at, P)
		return
	# Au nid, elle se tient devant l'entrée.
	_draw_beast(at + (Vector2(0, 20) if at_hole == holes.size() - 1 else Vector2.ZERO), 1.0 - under, P)


## Un trou : lèvre d'argile, ombre, déblais ; le premier terrier est un peu plus grand.
func _draw_hole(c: Vector2, P: Dictionary, first: bool) -> void:
	var r := 14.0 if first else 11.0
	O.poly(_ground, O.blob(c, r * 1.7, r * 0.9, c.x, 0.2, 18), Color(P["motte"], 0.9))
	O.poly(_ground, O.blob(c + Vector2(0, -1), r, r * 0.55, c.y, 0.12, 16), P["terre"])
	O.brush(_ground, PackedVector2Array([c + Vector2(-r, -1), c + Vector2(0, -r * 0.62), c + Vector2(r, -1)]), 1.6, Color(P["trait"], 0.8), 1.0, 1.0)
	# Griffures fraîches au bord (on reconnaît ses trous).
	for s in [-1.0, 1.0]:
		for j in 3:
			var b := c + Vector2(s * (r + 3.0 + j * 3.0), r * 0.35 + j * 1.5)
			_ground.draw_line(b, b + Vector2(s * 5.0, 2.0), Color(P["trait"], 0.6), 1.0)


## Le nid : un dôme de radicelles tressées sur une butte d'argile, une entrée sombre devant ; après, des
## fleurs de racine.
func _draw_nest(c: Vector2, P: Dictionary) -> void:
	O.cast_shadow(_ground, c + Vector2(0, 8), 110.0, 30.0, 0.32)
	O.poly(_ground, O.blob(c + Vector2(0, 2), 54.0, 26.0, 7.0, 0.15, 26), P["motte"])
	O.poly(_ground, O.blob(c + Vector2(0, -6), 44.0, 30.0, 9.0, 0.1, 26), P["bois_ombre"].darkened(0.3))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([id, "nid"])
	# Brins tressés en arceaux, du fond vers l'avant, plus clairs devant.
	for i in 22:
		var u := float(i) / 21.0
		var a0 := rng.randf_range(PI * 0.95, PI * 1.45)
		var a1 := rng.randf_range(PI * 1.55, PI * 2.05)
		var ry := lerpf(30.0, 18.0, u)
		var p0 := c + Vector2(cos(a0) * 46.0, sin(a0) * ry + 6.0)
		var p1 := c + Vector2(cos(a1) * 46.0, sin(a1) * ry + 6.0)
		var mid := (p0 + p1) * 0.5 + Vector2(rng.randf_range(-8, 8), -rng.randf_range(40.0, 56.0) * (1.0 - u * 0.45))
		var col: Color = P["bois_ombre"].lerp(P["bois"], u)
		O.brush(_ground, O.curve(p0, mid, p1, 10), 3.6, P["trait"], 0.4, 0.4)
		O.brush(_ground, O.curve(p0, mid, p1, 10), 2.2, col if i % 3 else P["chair"].lerp(col, 0.4), 0.4, 0.4)
	# Entrée sombre, lèvre d'argile.
	O.poly(_ground, O.blob(c + Vector2(0, 10), 22.0, 10.0, 3.0, 0.1, 16), P["motte"])
	O.poly(_ground, Ink.oval(c + Vector2(0, 8), 15.0, 8.0, 16), P["terre"])
	O.brush(_ground, PackedVector2Array([c + Vector2(-15, 8), c + Vector2(0, -1), c + Vector2(15, 8)]), 1.8, Color(P["trait"], 0.8), 1.0, 1.0)
	if done:
		for i in 5:
			O.flower(_ground, c + Vector2(-32.0 + i * 16.0, -26.0 - 8.0 * (i % 2)), 5.0, P["lueur"], P["ambre"], float(i))


## La galerie creusée : une file de petites bosses de terre fraîche qui s'affaissent.
func _draw_ridge(P: Dictionary) -> void:
	for i in ridge.size():
		var p: Vector2 = ridge[i][0]
		var age := clampf((t - float(ridge[i][1])) / 5.0, 0.0, 1.0)
		var s := 1.0 - age * 0.6
		O.poly(self, Ink.lumpy(p + Vector2(0, 2), 9.0 * s, 4.0 * s, 10, 0.2, 5.0, p.x), Color(P["motte"], 0.85 * (1.0 - age)))
		O.poly(self, Ink.lumpy(p + Vector2(-1, 0.5), 5.0 * s, 2.0 * s, 8, 0.2, 5.0, p.y), Color(P["sol"].lightened(0.2), 0.6 * (1.0 - age)))


## Sous terre, en route : la motte qui avance, la terre qui saute.
func _draw_mound(p: Vector2, P: Dictionary) -> void:
	var bob := absf(sin(_step * 0.12)) * 2.0
	O.poly(self, Ink.lumpy(p + Vector2(0, 3), 13.0, 6.0, 14, 0.18, 6.0, p.x), P["motte"])
	O.poly(self, Ink.lumpy(p + Vector2(-2, 1 - bob), 8.0, 3.0, 12, 0.15, 6.0, p.y), Color(P["sol"].lightened(0.25), 0.9))
	for j in 3:
		var u := fposmod(_step * 0.02 + j * 0.33, 1.0)
		draw_circle(p + Vector2((j - 1) * 6.0, -4.0 - 10.0 * sin(u * PI)), 1.6, Color(P["motte"], 1.0 - u))


## La bête : un corps en poire couvert d'un poil d'écorce rousse, une pelle de bois pâle en guise de
## museau, deux pattes-râteaux à trois griffes, une crête de radicelles sur le dos, deux petits yeux de
## lueur. « out » : 0 au fond du trou, 1 dehors.
func _draw_beast(p: Vector2, out: float, P: Dictionary) -> void:
	if out <= 0.0:
		return
	draw_set_transform(p, 0.0, Vector2(SCALE, SCALE))
	_beast(Vector2.ZERO, out, P)
	draw_set_transform(Vector2.ZERO)


## Échelle du dessin de la bête (dessinée à l'échelle 1).
const SCALE := 1.5


func _beast(p: Vector2, out: float, P: Dictionary) -> void:
	var h := 20.0
	var base := p + Vector2(0, (1.0 - out) * h * 0.9)
	var side := 1.0 if _look.x >= 0.0 else -1.0
	var bre := Anim.breathe(t, 0.04)
	O.cast_shadow(self, p + Vector2(0, 2), 22.0 * out, 7.0 * out, 0.3)
	var fur := {"clair": P["bois"].lerp(P["ambre"], 0.25), "ombre": P["bois_ombre"], "reflet": P["chair"]}
	# Crête de radicelles (derrière le corps), qui ondule.
	for i in 5:
		var b := base + Vector2(-side * (4.0 + i * 2.5), -h * (0.95 - i * 0.08))
		var tip := b + Vector2(-side * (6.0 + i), -7.0 + 1.5 * sin(t * 4.0 + i))
		O.brush(self, PackedVector2Array([b, (b + tip) * 0.5 + Vector2(0, -2), tip]), 3.2, P["trait"], 0.2, 0.9)
		O.brush(self, PackedVector2Array([b, (b + tip) * 0.5 + Vector2(0, -2), tip]), 2.0, P["bois"].lerp(P["chair"], 0.3 * (i % 2)), 0.2, 0.9)
	# Corps en poire, plus large en bas.
	var body := PackedVector2Array()
	for i in 20:
		var ang := TAU * i / 20.0
		# Poire : plus large en bas, la tête qui pointe vers l'avant.
		var rr := 1.0 + 0.25 * sin(ang) - 0.12 * cos(ang) * side
		body.append(base + Vector2(0, -h * 0.5) + Vector2(cos(ang) * 9.0 * (1.0 + bre) * rr, sin(ang) * h * 0.55))
	O.part(self, body, fur, 1.3, 1.0, 0.5)
	# Ventre plus clair.
	O.poly(self, Ink.oval(base + Vector2(side * 3.0, -h * 0.35), 5.0, 6.5, 12), Color(P["chair"], 0.55))
	# Museau-pelle : une plaque de bois pâle, plate, qui fouille l'air.
	var nose := base + Vector2(side * 9.0, -h * 0.72 + 1.5 * sin(t * 6.0))
	var plate := PackedVector2Array([nose + Vector2(-side * 3.0, -3.0), nose + Vector2(side * 7.0, -2.0), nose + Vector2(side * 9.0, 1.0), nose + Vector2(side * 6.0, 3.5), nose + Vector2(-side * 3.0, 2.5)])
	O.part(self, plate, {"clair": P["chair"], "ombre": P["bois_ombre"], "reflet": P["lueur"]}, 1.1, 1.0, 0.8)
	# Yeux de lueur, petits, au-dessus de la pelle.
	draw_circle(base + Vector2(side * 4.0, -h * 0.86), 1.6, P["trait"])
	draw_circle(base + Vector2(side * 4.3, -h * 0.87), 0.9, P["lueur"])
	# Pattes-râteaux posées au bord du trou, trois griffes pâles chacune.
	if out > 0.5:
		for s in [-1.0, 1.0]:
			var paw := base + Vector2(s * 7.0 + side * 2.0, -2.0)
			O.poly(self, Ink.oval(paw, 3.6, 2.4, 10), P["bois_ombre"])
			for j in 3:
				var tip := paw + Vector2(side * 2.0 + (j - 1) * 2.4, 3.6)
				O.brush(self, PackedVector2Array([paw + Vector2((j - 1) * 1.6, 0.5), tip]), 1.3, P["chair"], 0.0, 0.9)

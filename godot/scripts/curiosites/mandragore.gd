## Trouvaille de la forêt pétrifiée « La mandragore timide » : une petite mandragore vivante qui s'enterre si le héros approche en courant ; immobile 3 s à côté d'elle, elle ressort et file vers sa racine creuse en laissant une traînée de pousses, et la greffe tombe à l'entrée.
##
## Entrée de regions/racine.json › curiosites : « dist », « side » (sa place), « terrier » {dist, side}
## (la racine creuse, placée comme elle), facultatifs « peur » (px, rayon où une course l'effraie),
## « pres » (px, rayon où l'immobilité compte), « calme » (s d'immobilité), « vitesse » (px/s de sa fuite).
## Tout se lit dans le monde : la touffe qui tremble, la bosse de terre, la traînée.
extends Curiosite

const O = preload("res://scripts/world_art/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")

## Durée du plongeon et de la sortie (s).
const DIVE := 0.35
## Le héros « court » au-dessus de cette part de sa vitesse de marche (ou pendant une esquive).
const RUN_SHARE := 0.35
## Le héros est « immobile » sous cette vitesse (px/s).
const STILL := 14.0
## Loin d'elle plus longtemps que ceci (s), elle ressort guetter.
const FORGET := 4.0
## Au-delà de cette distance au héros (px), elle n'est pas redessinée.
const VIEW := 1100.0
## Pas entre deux pousses de la traînée (px).
const TRAIL_STEP := 16.0

## « guette » (dehors), « cachee » (sous terre), « fuite » (vers la racine creuse), « partie » (rentrée).
var state := "guette"
## Avancée du plongeon : 0 dehors, 1 sous terre.
var under := 0.0
## Immobilité du héros à côté d'elle (s).
var calm := 0.0
## Temps passé loin d'elle depuis qu'elle s'est cachée (s).
var away := 0.0
## Position de la mandragore (repère local : 0 = son trou de départ).
var at := Vector2.ZERO
## Racine creuse (repère local).
var den := Vector2(160, 0)
## Pousses de la traînée (repère local) et l'instant où chacune est sortie.
var trail: Array = []
var _last_player := Vector2.INF
var _walk := 0.0


func setup() -> void:
	var dd = data.get("terrier", null)
	if dd is Dictionary and main != null and region != "":
		den = Curiosite.surface_position(dd, region, main) - position
	elif dd is Array and dd.size() >= 2:
		den = Vector2(float(dd[0]), float(dd[1]))
	z_index = 0


func restore() -> void:
	state = "partie"
	at = den
	under = 1.0
	Redessin.une_fois(self)


func on_solved() -> void:
	state = "partie"
	at = den
	under = 1.0


## Vitesse du héros (px/s) depuis le dernier pas.
func _player_speed(delta: float) -> float:
	var p: Vector2 = main.player.position
	var v := 0.0
	if _last_player != Vector2.INF:
		v = p.distance_to(_last_player) / maxf(delta, 0.0001)
		if v > 2000.0:
			v = 0.0
	_last_player = p
	return v


func tick(delta: float, dist: float) -> void:
	var v := _player_speed(delta)
	var walk: float = Game.stats.get("move_speed", 220.0)
	var dashing: bool = float(main.player.get("dash_time") if main.player.get("dash_time") != null else 0.0) > 0.0
	var running := dashing or v > walk * RUN_SHARE
	var peur := float(data.get("peur", 230.0))
	var pres := float(data.get("pres", 110.0))
	match state:
		"guette", "cachee":
			# Le héros juste à côté et immobile : elle prend confiance.
			if dist < pres and v < STILL and not dashing:
				calm += delta
			else:
				calm = 0.0
			if state == "guette":
				under = maxf(0.0, under - delta / DIVE)
				if running and dist < peur:
					state = "cachee"
					away = 0.0
					Sfx.play("racine", global_position, 1.35)
			else:
				under = minf(1.0, under + delta / DIVE)
				away = away + delta if dist > peur * 1.8 else 0.0
				if away > FORGET:
					state = "guette"
			if calm >= float(data.get("calme", 3.0)):
				state = "fuite"
				under = 1.0
				trail = [[at, t]]
				Sfx.play("floraison", global_position, 1.2)
		"fuite":
			# Elle sort d'abord, puis trotte vers la racine creuse en semant des pousses.
			under = maxf(0.0, under - delta / DIVE)
			if under > 0.0:
				Redessin.une_fois(self)
				return
			var to := den - at
			var step := float(data.get("vitesse", 120.0)) * delta
			_walk += step / 6.0
			if to.length() <= step:
				at = den
				solve(global_position + den)
				return
			at += to.normalized() * step
			if at.distance_to(trail[-1][0]) >= TRAIL_STEP:
				trail.append([at, t])
	# Redessin seulement quand le héros peut la voir (sa touffe frémit sans cesse).
	if dist < VIEW or state == "fuite":
		Redessin.une_fois(self)


# --- Dessin ---

func _pal(key: String) -> Dictionary:
	return Art.mc("racine", "ravive", key)


## Échelle du dessin de la mandragore et de sa racine creuse (le dessin est fait à l'échelle 1).
const SCALE := 1.3


func _draw() -> void:
	draw_set_transform(den, 0.0, Vector2(SCALE, SCALE))
	_draw_den()
	draw_set_transform(Vector2.ZERO)
	_draw_trail()
	if state == "partie":
		draw_set_transform(den, 0.0, Vector2(SCALE, SCALE))
		_draw_peek(Vector2.ZERO)
		draw_set_transform(Vector2.ZERO)
		return
	draw_set_transform(at, 0.0, Vector2(SCALE, SCALE))
	if under > 0.0:
		_draw_mound(Vector2.ZERO)
	if under < 1.0:
		_draw_mandragore(Vector2.ZERO, 1.0 - under)
	draw_set_transform(Vector2.ZERO)


## Racine creuse : une arche de bois pétrifié couchée, un trou d'ombre dessous.
func _draw_den() -> void:
	var c := Vector2.ZERO
	var bois: Dictionary = _pal("bois") if done else Art.mc("racine", "fletri", "bois")
	O.cast_shadow(self, c, 70.0, 18.0, 0.3)
	O.poly(self, Ink.lumpy(c + Vector2(4, 3), 22.0, 11.0, 14, 0.12, 5.0, 1.0), Art.mc("commun", "", "encre_decor"))
	var arch := PackedVector2Array()
	for i in 13:
		var u := i / 12.0
		arch.append(c + Vector2(lerpf(-40.0, 42.0, u), -sin(PI * u) * 26.0 + 4.0))
	for i in range(12, -1, -1):
		var u := i / 12.0
		arch.append(c + Vector2(lerpf(-30.0, 32.0, u), -sin(PI * u) * 15.0 + 4.0))
	O.part(self, arch, bois, 1.4, 1.0, 0.5)
	# Grain du bois le long de l'arche.
	O.brush(self, O.curve(c + Vector2(-30, -2), c + Vector2(0, -30), c + Vector2(30, -2), 8), 0.9, Color(bois["ombre"], 0.7), 0.3, 0.3)
	# Trou sombre sous l'arche.
	O.poly(self, Ink.oval(c + Vector2(1, 0), 17.0, 7.0, 14), Color(Art.mc("commun", "", "encre_decor"), 0.92))
	if done:
		var mo: Dictionary = _pal("mousse")
		O.poly(self, Ink.lumpy(c + Vector2(-20, -16), 10.0, 4.0, 10, 0.2, 5.0, 2.0), mo["clair"])
		O.poly(self, Ink.lumpy(c + Vector2(22, -12), 8.0, 3.5, 10, 0.2, 5.0, 3.0), mo["ombre"])


## Traînée : de petites pousses vertes qui sortent l'une après l'autre (et restent jusqu'au soir).
func _draw_trail() -> void:
	if trail.is_empty():
		return
	var mo: Dictionary = _pal("mousse")
	for i in trail.size():
		var p: Vector2 = trail[i][0]
		var k := clampf((t - float(trail[i][1])) / 0.4, 0.0, 1.0)
		if k <= 0.0:
			continue
		var s := Anim.pop(k) if k < 1.0 else 1.0
		var side := -1.0 if i % 2 else 1.0
		var b := p + Vector2(side * 5.0, 2.0)
		O.poly(self, Ink.oval(b + Vector2(0, 1), 3.5 * s, 1.4 * s, 8), Color(Art.mc("racine", "ravive", "sol_sombre"), 0.5))
		O.poly(self, Ink.leaf(b, -PI / 2.0 - 0.6 * side, 7.0 * s, 3.4 * s, 0.1), mo["clair"])
		O.poly(self, Ink.leaf(b, -PI / 2.0 + 0.5 * side, 5.0 * s, 2.6 * s, 0.1), mo["ombre"])


## Sous terre : une petite bosse de terre fraîche, la pointe de la touffe qui tremble.
func _draw_mound(p: Vector2) -> void:
	var sol: Color = Art.mc("racine", "ravive", "sol_sombre")
	O.poly(self, Ink.lumpy(p + Vector2(0, 3), 13.0, 5.5, 14, 0.15, 6.0, p.x), sol)
	O.poly(self, Ink.lumpy(p + Vector2(-2, 1.5), 8.0, 3.0, 12, 0.15, 6.0, p.y), Color(Art.mc("racine", "ravive", "sol_clair"), 0.8))
	var mo: Dictionary = _pal("mousse")
	var shiver := 0.18 * sin(t * (22.0 if calm <= 0.0 else 6.0)) * (1.0 - clampf(calm / 3.0, 0.0, 1.0) * 0.7)
	for i in 3:
		var a := -PI / 2.0 + (i - 1) * 0.5 + shiver
		O.poly(self, Ink.leaf(p + Vector2(0, -1), a, 9.0 - absf(i - 1) * 2.0, 3.6, 0.08), mo["clair"] if i == 1 else mo["ombre"])


## Rentrée dans la racine creuse : la touffe qui dépasse du trou.
func _draw_peek(p: Vector2) -> void:
	var mo: Dictionary = _pal("mousse")
	for i in 4:
		var a := -PI / 2.0 + (i - 1.5) * 0.4 + 0.06 * sin(t * 2.0 + i)
		O.poly(self, Ink.leaf(p + Vector2(0, -2), a, 11.0 - absf(i - 1.5) * 2.0, 4.0, 0.08), mo["clair"] if i % 2 else mo["ombre"])


## La mandragore vivante : un navet clair et ridé, deux jambes-racines, une touffe verte ; des yeux
## fermés en croissant (elle n'a rien d'un Flétri). « out » : 0 sous terre, 1 dehors.
func _draw_mandragore(p: Vector2, out: float) -> void:
	var h := 22.0
	var rise := (1.0 - out) * h * 0.8
	var hop := 0.0
	if state == "fuite" and under <= 0.0:
		hop = -absf(sin(_walk)) * 3.0
	var base := p + Vector2(0, rise + hop)
	var corps := {"clair": Art.mc("racine", "ravive", "cendre"), "ombre": Art.mc("racine", "ravive", "pierre")["clair"], "reflet": Color("fff8e4")}
	var bois: Dictionary = _pal("bois")
	var mo: Dictionary = _pal("mousse")
	O.cast_shadow(self, p + Vector2(0, 1), 16.0 * (0.5 + 0.5 * out), h * out, 0.28)
	# Jambes-racines qui battent pendant la fuite.
	if out > 0.6:
		for sgn in [-1.0, 1.0]:
			var sw := sin(_walk + (0.0 if sgn > 0 else PI)) * 3.0 if state == "fuite" else 0.0
			O.brush(self, PackedVector2Array([base + Vector2(3.0 * sgn, -6.0), base + Vector2(5.0 * sgn + sw, -2.0), base + Vector2(4.0 * sgn + sw * 1.4, 1.0)]), 2.6, bois["clair"], 0.0, 0.8)
	# Touffe (derrière le corps), qui frémit.
	var top := base + Vector2(0, -h)
	for i in 5:
		var a := -PI / 2.0 + (i - 2) * 0.38 + 0.08 * sin(t * 3.0 + i)
		O.poly(self, Ink.leaf(top + Vector2(0, 3), a, 12.0 - absf(i - 2) * 2.0, 4.6, 0.08), mo["clair"] if i % 2 == 0 else mo["ombre"])
	# Corps : un navet plus large en haut, une radicelle sous lui.
	var body := PackedVector2Array([
		base + Vector2(-2.0, -4.0), base + Vector2(-7.5, -10.0), base + Vector2(-8.0, -16.0),
		top + Vector2(-5.5, 3.0), top + Vector2(0, 1.5), top + Vector2(5.5, 3.0),
		base + Vector2(8.0, -16.0), base + Vector2(7.5, -10.0), base + Vector2(2.0, -4.0)])
	O.part(self, body, corps, 1.4, 1.0, 0.6)
	O.brush(self, PackedVector2Array([base + Vector2(-3.5, -11.0), base + Vector2(-0.5, -10.0)]), 0.8, Color(bois["ombre"], 0.6), 0.2, 0.2)
	O.brush(self, PackedVector2Array([base + Vector2(1.5, -14.0), base + Vector2(4.5, -15.0)]), 0.8, Color(bois["ombre"], 0.6), 0.2, 0.2)
	# Yeux en croissant (fermés, timides), qui s'ouvrent un peu quand elle prend confiance.
	var look := 1.0 if state == "fuite" else clampf(calm / 3.0, 0.0, 1.0)
	var ink := Ink.encre()
	for sgn in [-1.0, 1.0]:
		var e := top + Vector2(3.0 * sgn, 6.0)
		if look > 0.5:
			draw_circle(e, 1.2, ink)
		else:
			draw_arc(e, 1.4, 0.2, PI - 0.2, 6, ink, 0.9, true)
	# Joues d'ambre.
	for sgn in [-1.0, 1.0]:
		O.poly(self, Ink.oval(top + Vector2(5.0 * sgn, 8.5), 1.6, 0.9, 8), Color(Art.mc("racine", "ravive", "ambre"), 0.5))

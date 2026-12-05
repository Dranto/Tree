## Trouvaille « Le ruisseau à remonter » (vallée des sources) : un filet d'eau à peine visible entre les fougères ; le remonter pas à pas sur son long détour mène à une source cachée qui jaillit.
##
## Entrée (regions/seve.json › curiosites) : la trouvaille est posée à l'embouchure (« dist », « side ») ;
## « chemin » donne les points du filet en remontant, [dx, dy] depuis l'embouchure, le dernier étant la
## source. Le héros remonte le fil s'il passe près des points dans l'ordre (à moins de PORTEE px, en
## sautant au plus SAUT points) ; s'éloigner de plus de PERDU px du dernier point atteint fait perdre le
## fil (on repart de l'embouchure). Arriver à la source sans avoir suivi le filet ne fait rien : ce n'est
## qu'un creux de pierres moussues, sec. Le fil remonté s'éclaircit ; un reflet descend le courant
## devant le héros pour montrer d'où vient l'eau.
extends Curiosite

const DecorVallee = preload("res://scripts/decor_vallee.gd")
const O = preload("res://scripts/world_art/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")

## Pas du filet (px entre deux points du tracé lissé).
const PAS := 36.0
const PORTEE := 75.0
const SAUT := 4
const PERDU := 560.0
## Le dessin ne s'anime que si le héros est à moins de cette distance du filet.
const VUE := 900.0

## Points du filet (repère local), de l'embouchure (0) à la source (dernier).
var pts := PackedVector2Array()
## Dernier point atteint en remontant (0 : l'embouchure).
var reached := 0
## Avancée affichée (suit « reached » en douceur).
var shown := 0.0
## Terre vivante autour (palette ravivée) : relu de loin en loin.
var live := false
var _life_clock := 0.0
var _draw_clock := 0.0
## Le héros est-il assez près pour animer le reflet.
var _near := false
## Brins de fougère le long du filet : [point, angle, longueur, côté].
var _ferns: Array = []
## Le fil vient d'être perdu : le filet remonté s'éteint (1 → 0).
var _lost := 0.0


func setup() -> void:
	var ctrl := PackedVector2Array([Vector2.ZERO])
	for c in data.get("chemin", []):
		if c is Array and c.size() >= 2:
			ctrl.append(Vector2(float(c[0]), float(c[1])))
	# Les points du filet s'écartent des buissons (un remonteur ne doit jamais être bloqué).
	if main != null and main.get("flora") != null:
		for i in range(1, ctrl.size()):
			ctrl[i] = main.flora.push_out(position + ctrl[i], 40.0) - position
	pts = _smooth(ctrl)
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	for i in range(1, pts.size() - 2, 2):
		var dir: Vector2 = (pts[i + 1] - pts[i - 1]).normalized()
		var side := 1.0 if r.randf() < 0.5 else -1.0
		_ferns.append([pts[i] + dir.orthogonal() * side * r.randf_range(8.0, 18.0), dir.angle() + side * r.randf_range(0.9, 1.6), r.randf_range(16.0, 26.0), side])
	_read_life()


func restore() -> void:
	reached = pts.size() - 1
	shown = reached
	Redessin.une_fois(self)


func on_solved() -> void:
	reached = pts.size() - 1
	shown = reached
	Redessin.une_fois(self)


## Point du filet le plus loin remonté (repère du monde).
func source_position() -> Vector2:
	return position + (pts[pts.size() - 1] if not pts.is_empty() else Vector2.ZERO)


func tick(delta: float, _dist: float) -> void:
	if pts.size() < 2:
		return
	var hero: Vector2 = main.player.position - position
	var last := pts.size() - 1
	# Remonter : le prochain point (ou l'un des SAUT suivants) touché.
	for k in range(SAUT, 0, -1):
		var i := reached + k
		if i <= last and hero.distance_to(pts[i]) < PORTEE:
			if reached == 0 or i / 6 != reached / 6:
				Sfx.play("seve_goutte", position + pts[i], 0.9 + 0.25 * float(i) / last)
			reached = i
			break
	# Perdre le fil.
	if reached > 0 and hero.distance_to(pts[reached]) > PERDU:
		_lost = 1.0
		reached = 0
	if reached >= last:
		solve(position + pts[last])
		return
	shown = move_toward(shown, reached, delta * 8.0)
	_lost = maxf(0.0, _lost - delta * 0.8)
	_life_clock -= delta
	if _life_clock <= 0.0:
		_life_clock = 2.0
		_read_life()
	# Animation légère, seulement près du héros.
	_near = hero.distance_to(pts[mini(reached, last)]) < VUE or hero.length() < VUE
	_draw_clock -= delta
	if _near and _draw_clock <= 0.0:
		_draw_clock = 1.0 / 20.0
		Redessin.une_fois(self)


func _read_life() -> void:
	var was := live
	if main != null and main.get("flora") != null and main.flora.get("ground") != null:
		live = main.flora.ground.life_at(position + pts[pts.size() / 2] if not pts.is_empty() else position) > main.flora.ALIVE
	if was != live:
		Redessin.une_fois(self)


## Catmull-Rom sur les points de contrôle, à pas à peu près réguliers (PAS).
static func _smooth(ctrl: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	if ctrl.size() < 2:
		return ctrl
	for s in ctrl.size() - 1:
		var p0: Vector2 = ctrl[maxi(s - 1, 0)]
		var p1: Vector2 = ctrl[s]
		var p2: Vector2 = ctrl[s + 1]
		var p3: Vector2 = ctrl[mini(s + 2, ctrl.size() - 1)]
		var n := maxi(2, int(ceil(p1.distance_to(p2) / PAS)))
		for j in n:
			var u := float(j) / n
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u * u + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u * u * u))
	out.append(ctrl[ctrl.size() - 1])
	return out


# --- Dessin ---

func _draw() -> void:
	if pts.size() < 2:
		return
	var etat := "ravive" if live or done else "fletri"
	var eau: Color = Art.mc("seve", etat, "eau")
	var reflet: Color = Art.mc("seve", "ravive", "eau_reflet")
	var last := pts.size() - 1
	var up := int(shown)
	# Le filet entier, à peine visible : un sillon humide, un fil de reflet très pâle.
	_ribbon(0, last, 3.4, Color(Ink.encre(), 0.32), 1.0)
	_ribbon(0, last, 1.0, Color(reflet, 0.16), 1.0)
	# L'embouchure : une langue de vase mouillée.
	O.poly(self, O.blob(Vector2(-6, 4), 20.0, 8.0, 3.0, 0.2, 16), Color(Ink.encre(), 0.3))
	O.poly(self, O.blob(Vector2(-4, 3), 14.0, 5.0, 5.0, 0.2, 14), Color(eau, 0.8))
	# Brins de fougère qui le cachent à demi.
	var fern: Dictionary = Art.mc("seve", "ravive" if live else "fletri", "fougere")
	for f in _ferns:
		O.poly(self, Ink.leaf(f[0], f[1], f[2], f[2] * 0.3, 0.12 * f[3]), fern["ombre"])
		O.poly(self, Ink.leaf(f[0] + Vector2(1, -1), f[1] - 0.25 * f[3], f[2] * 0.75, f[2] * 0.22, 0.12 * f[3]), fern["clair"])
	# Le fil remonté devient de l'eau (et s'éteint quand on le perd) ; une nuance, pas une lueur.
	if up > 0:
		_ribbon(0, up, 3.0, Art.mc("seve", "ravive", "eau"), 1.0)
		_ribbon(0, up, 1.0, Color(reflet, 0.25), 1.0)
	elif _lost > 0.0:
		_ribbon(0, last, 1.0, Color(reflet, 0.25 * _lost), 0.0)
	# Reflet qui descend le courant devant le héros : l'eau vient de là.
	if not done and _near:
		var span := 10
		var k := fposmod(t * 0.9, 1.0)
		var at := float(mini(up + span, last)) - k * span
		var i := clampi(int(at), 0, last - 1)
		var q: Vector2 = pts[i].lerp(pts[i + 1], at - i)
		var a := sin(k * PI)
		draw_circle(q, 2.4, Color(reflet, 0.8 * a))
		draw_circle(q + Vector2(-6, 0), 1.4, Color(reflet, 0.35 * a))
	_source(pts[last], etat)


## Trait d'eau le long des points a..b, ondulant un peu (le courant).
func _ribbon(a: int, b: int, w: float, col: Color, wob: float) -> void:
	if b <= a:
		return
	var line := PackedVector2Array()
	for i in range(a, b + 1):
		line.append(pts[i] + Vector2(0, sin(i * 1.7 + t * 2.0) * wob))
	draw_polyline(line, col, w, true)


## La source : creux de pierres moussues, sec et voilé de fougères tant qu'on n'a pas remonté le
## filet ; jaillissante une fois trouvée (eau claire, rides, cresson, fleur d'eau).
func _source(c: Vector2, etat: String) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(id) + 7
	var stone: Dictionary = Art.mc("seve", etat, "pierre")
	var rr := 34.0
	O.poly(self, O.blob(c + Vector2(2, 3), rr * 1.25, rr * 0.62, 3.0, 0.12, 24), Color(Ink.encre(), 0.4))
	if done:
		var eau: Color = Art.mc("seve", "ravive", "eau")
		var sheen: Color = Art.mc("seve", "ravive", "eau_reflet")
		O.poly(self, O.blob(c, rr * 1.15, rr * 0.56, 3.0, 0.12, 24), eau)
		for i in 3:
			var ph := fposmod(t * 0.5 + i / 3.0, 1.0)
			draw_arc(c, rr * (0.2 + 0.8 * ph), 0.0, TAU, 28, Color(sheen, 0.5 * (1.0 - ph)), 1.2, true)
		var cress: Dictionary = Art.mc("seve", "ravive", "feuillage")
		for i in 4:
			var a := r.randf() * TAU
			var p := c + Vector2(cos(a) * rr * 1.05, sin(a) * rr * 0.5)
			O.poly(self, Ink.oval(p, 4.0, 2.6, 8), cress["clair"] if i % 2 else cress["ombre"])
		O.flower(self, c + Vector2(rr * 0.3, -2), 4.0, Art.mc("seve", "ravive", "fleur_2"), Art.mc("seve", "ravive", "fleur_coeur"))
	else:
		O.poly(self, O.blob(c, rr * 1.1, rr * 0.52, 3.0, 0.14, 24), Art.mc("seve", etat, "sol_sombre"))
		# Plus on remonte, plus le creux suinte.
		var wet := clampf((shown / maxf(1.0, pts.size() - 1) - 0.6) / 0.4, 0.0, 1.0)
		if wet > 0.0:
			O.poly(self, O.blob(c, rr * 0.6 * wet, rr * 0.28 * wet, 5.0, 0.1, 18), Color(Art.mc("seve", "ravive", "eau"), 0.8))
	for i in 7:
		var a := TAU * i / 7.0 + r.randf_range(-0.2, 0.2)
		var p := c + Vector2(cos(a) * rr * 1.2, sin(a) * rr * 0.6)
		var s := r.randf_range(7.0, 11.0)
		O.part(self, Ink.lumpy(p, s, s * 0.7, 12, 0.1, 4.0, float(i)), stone, 1.0, 1.0, 0.5)
	if not done:
		# Les fougères voilent le creux.
		var fern: Dictionary = Art.mc("seve", "ravive" if live else "fletri", "fougere")
		for i in 5:
			var a := PI * (1.1 + 0.2 * i)
			O.part(self, Ink.leaf(c + Vector2(r.randf_range(-12, 12), rr * 0.3), a, rr * 0.9, rr * 0.22, 0.1), fern, 0.8, 1.0, 0.5)

## Trouvailles premières au sanctuaire de la Graine (chantier W3 du worldbuilding) : chacun des six secrets de région (« secret_<région> », altar.gd) laisse sa trace entre les pierres et la vasque, à sa prochaine visite : une graine, une truffe, un souffle dans l'herbe, une goutte qui ne sèche pas, un rai de lumière, une racine.
##
## Enfant du sanctuaire de la Graine (sanctuary.gd), posé par main.gd comme masques_graine.gd. Chaque trace
## se pose dans l'intervalle qui suit la pierre de son gardien (celle de la région, gardiens_pierres.gd), au
## rayon RING du centre : entre les pierres (rayon 70) et la vasque, loin des masques accrochés aux pierres
## et des places devant elles. Le drapeau « offrande_<région> » (sauvegardé, effacé au New Game+ avec le
## secret) dit qu'elle est posée ; sans lui, le secret trouvé attend que le héros revienne à la Graine
## (comme un masque d'avant), puis la trace pousse (GROW s) avec le motif de la Graine (sfx « graine_motif »).
## Aucun texte, aucun écran, aucun effet sur le jeu.
extends Node2D

const Lieux = preload("res://scripts/world_art/lieux.gd")
const Gardiens = preload("res://scripts/world_art/gardiens_pierres.gd")

## Préfixe du drapeau « trace posée » et du drapeau du secret (altar.gd : « secret_<région> »).
const PREFIX := "offrande_"
const SECRET := "secret_"
## Les six régions qui ont un secret, dans l'ordre des gardiens, et l'élément dont la trace prend sa couleur.
const REGIONS := ["ronce", "spore", "seve", "vent", "aube", "racine"]
const ELEMENT := {"ronce": "epine", "spore": "poison", "seve": "seve", "vent": "vent", "aube": "lumiere", "racine": "racine"}
## Rayon (px) où la trace est posée, autour du centre du sanctuaire.
const RING := 41.0
## Emprise d'une trace autour de sa place (px) : ce que la pierre de devant peut en cacher.
const SIZE := Rect2(-9, -13, 18, 16)
## À moins de VISIT px du centre, le héros voit la trace pousser ; elle met GROW s, la suivante part GAP s après.
const VISIT := 190.0
const GROW := 1.6
const GAP := 0.7
## Dessin (15 images par seconde au plus) seulement quand le sanctuaire est à l'écran.
const DRAW_EVERY := 1.0 / 15.0

var main
var sanct
var t := 0.0
## Trace en train de pousser ("" sinon) et son avancée (s).
var growing := ""
var grow_t := 0.0
var _gap := 0.0
var _since_draw := 1.0
## Place (local au sanctuaire) de chaque trace.
var slots := {}


func _ready() -> void:
	if sanct == null:
		sanct = get_parent()
	var kinds: Array = sanct.guardian_kinds
	var taken: Array = []
	for n in REGIONS.size():
		var reg: String = REGIONS[n]
		var i := kinds.find(reg)
		if i < 0:
			i = (n + 1) % Lieux.STONES
		var a0: float = sanct._piece_pos(i).angle()
		var a1: float = sanct._piece_pos((i + 1) % Lieux.STONES).angle()
		var d := fposmod(a1 - a0, TAU)
		slots[reg] = _best_spot(a0, d, taken)
		taken.append(slots[reg])


## Les pierres cachent ce qui est posé derrière elles (elles se dessinent par-dessus le sol) : dans
## l'intervalle d'angle [a0, a0 + d], la place dont l'emprise (SIZE) touche le moins une pierre ou la vasque,
## loin des traces déjà posées, de préférence au milieu de l'intervalle.
func _best_spot(a0: float, d: float, taken: Array) -> Vector2:
	var best := Vector2.from_angle(a0 + d * 0.5) * RING
	var best_score := INF
	for f: float in [0.5, 0.45, 0.55, 0.4, 0.6, 0.35, 0.65, 0.3, 0.7, 0.25, 0.75]:
		for r: float in [RING - 6.0, RING - 3.0, RING, RING + 3.0, RING + 6.0, RING + 9.0, RING + 12.0, RING + 15.0]:
			var p := Vector2.from_angle(a0 + d * f) * r
			var box := Rect2(p + SIZE.position, SIZE.size)
			var score := absf(f - 0.5) * 30.0 + absf(r - RING) * 0.4
			score += _overlap(box, Rect2(-17, -18, 34, 24)) * 5.0
			for i in Lieux.STONES:
				var foot: Vector2 = sanct._piece_pos(i)
				var h := Lieux.stone_height(i)
				score += _overlap(box, Rect2(foot.x - 13.0, foot.y - h, 26.0, h)) * 6.0
			for q in taken:
				score += maxf(0.0, 24.0 - p.distance_to(q)) * 8.0
			if score < best_score:
				best_score = score
				best = p
	return best


static func _overlap(a: Rect2, b: Rect2) -> float:
	var o := a.intersection(b)
	return o.size.x * o.size.y / 10.0 if o.has_area() else 0.0


## Trouvailles dont la trace est posée (ou en train de pousser), dans l'ordre des gardiens.
func placed() -> Array:
	var out: Array = []
	for reg in REGIONS:
		if bool(Game.flags.get(PREFIX + reg, false)):
			out.append(reg)
	return out


## Secrets trouvés dont la trace n'est pas encore posée.
func pending() -> Array:
	var out: Array = []
	for reg in REGIONS:
		if bool(Game.flags.get(SECRET + reg, false)) and not bool(Game.flags.get(PREFIX + reg, false)):
			out.append(reg)
	return out


func _physics_process(delta: float) -> void:
	t += delta
	if main == null or main.get("player") == null:
		return
	if not sanct.frozen:
		_step_grow(delta)
	_since_draw += delta
	if _since_draw >= DRAW_EVERY and sanct._near_view() and (growing != "" or not placed().is_empty()):
		_since_draw = 0.0
		queue_redraw()


## Une trace après l'autre, tant que le héros est à la Graine.
func _step_grow(delta: float) -> void:
	if growing != "":
		grow_t += delta
		if grow_t >= GROW:
			growing = ""
			_gap = GAP
			if main.has_method("request_autosave"):
				main.request_autosave()
		return
	_gap = maxf(0.0, _gap - delta)
	if _gap > 0.0:
		return
	if main.player.position.distance_to(sanct.position) > VISIT:
		return
	var todo := pending()
	if not todo.is_empty():
		place(str(todo[0]))


## Pose la trace de la région (drapeau aussitôt : une sauvegarde pendant la pousse la garde) : un anneau de
## sa couleur, le motif de la Graine.
func place(reg: String) -> void:
	Game.flags[PREFIX + reg] = true
	growing = reg
	grow_t = 0.0
	var at: Vector2 = sanct.position + slots.get(reg, Vector2.ZERO)
	if main.get("fx") != null:
		main.fx.ring(at, 4.0, 46.0, GROW * 0.6, Color(Art.ec(ELEMENT[reg], "clair"), 0.9), 3.0)
	Sfx.play("graine_motif", at)


# --- Dessin ---


func _draw() -> void:
	for reg in REGIONS:
		if not bool(Game.flags.get(PREFIX + reg, false)):
			continue
		var k := 1.0
		if growing == reg:
			k = clampf(grow_t / GROW, 0.0, 1.0)
		draw_set_transform(slots[reg], 0.0, Vector2.ONE)
		draw_trace(self, reg, k, t)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Trace de la région, centrée sur l'origine de la toile ; k (0 à 1) : la pousse ; time : l'horloge.
static func draw_trace(c: CanvasItem, reg: String, k: float, time: float) -> void:
	var e: float = Anim.ease_out(k)
	if e <= 0.0:
		return
	match reg:
		"ronce":
			_graine(c, e, time)
		"spore":
			_truffe(c, e, time)
		"seve":
			_goutte(c, e, time)
		"vent":
			_souffle(c, e, time)
		"aube":
			_rai(c, e, time)
		"racine":
			_racine(c, e, time)


static func _ombre(c: CanvasItem, rx: float, ry: float, a: float) -> void:
	c.draw_colored_polygon(Art.ellipse(Vector2(0, 1), rx, ry, 16), Color(Art.c("contour"), 0.3 * a))


## Une feuille (losange arrondi) du pied p, longueur l, angle a.
static func _feuille(c: CanvasItem, p: Vector2, l: float, a: float, col: Color) -> void:
	var d := Vector2.from_angle(a)
	var n := d.orthogonal()
	var pts := PackedVector2Array([p, p + d * l * 0.45 + n * l * 0.28, p + d * l, p + d * l * 0.45 - n * l * 0.28])
	c.draw_colored_polygon(pts, col)
	c.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(Art.c("contour"), 0.9), 1.0, true)
	c.draw_line(p, p + d * l * 0.85, Color(col.lightened(0.3), 0.8), 0.8, true)


## Ronce : la graine ancienne. Une amande dorée fendue, deux éclats de son enveloppe, une pousse à deux feuilles.
static func _graine(c: CanvasItem, e: float, time: float) -> void:
	var body := Art.ec("epine")
	_ombre(c, 9.0, 3.6, e)
	# Éclats de l'enveloppe, au sol : deux croissants de coque.
	for s in [-1.0, 1.0]:
		var p := Vector2(s * 8.5, -0.5)
		c.draw_arc(p, 3.2, PI * (0.1 if s > 0.0 else 0.9), PI * (0.9 if s > 0.0 else 1.9), 8, Color(Art.c("contour"), 0.9 * e), 3.0, true)
		c.draw_arc(p, 3.2, PI * (0.1 if s > 0.0 else 0.9), PI * (0.9 if s > 0.0 else 1.9), 8, Color(Art.ec("epine", "sombre").lightened(0.2), e), 1.5, true)
	# L'amande.
	var poly := PackedVector2Array()
	for q in Art.ellipse(Vector2.ZERO, 6.2, 3.7, 16):
		poly.append(q.rotated(-0.35) + Vector2(0, -3.4))
	c.draw_colored_polygon(poly, Color(body, e))
	c.draw_polyline(poly + PackedVector2Array([poly[0]]), Color(Art.c("contour"), e), 1.3, true)
	c.draw_line(Vector2(-4.6, -1.6), Vector2(4.8, -5.4), Color(Art.ec("epine", "sombre"), 0.9 * e), 1.0, true)
	c.draw_circle(Vector2(-1.8, -4.4), 1.3, Color(Art.ec("epine", "clair"), 0.8 * e))
	# La pousse : une tige et deux feuilles qui s'ouvrent.
	var top := Vector2(3.6, -5.8)
	var tip := top + Vector2(1.0 + 0.5 * sin(time * 1.1), -7.0 * e)
	c.draw_line(top, tip, Color(Art.c("contour"), e), 2.4, true)
	c.draw_line(top, tip, Color(Art.c("decor_vivant").lightened(0.35), e), 1.3, true)
	var leaf := Art.c("decor_vivant").lightened(0.3)
	var open := clampf((e - 0.35) / 0.65, 0.0, 1.0)
	_feuille(c, tip, 5.5 * open, -2.3 + 0.1 * sin(time * 1.3), Color(leaf, e))
	_feuille(c, tip, 5.5 * open, -0.85 - 0.1 * sin(time * 1.3), Color(leaf, e))


## Spore : la truffe. Une pelote sombre et bosselée, veinée de pâle, un fil de spores qui monte.
static func _truffe(c: CanvasItem, e: float, time: float) -> void:
	_ombre(c, 9.0, 3.8, e)
	var base := Art.ec("poison", "sombre").darkened(0.25)
	var pts := PackedVector2Array()
	var n := 14
	for i in n:
		var a := TAU * i / n
		var r := 6.0 + 1.1 * sin(i * 2.1 + 0.6) + 0.7 * sin(i * 4.7)
		pts.append(Vector2(cos(a) * r, -5.0 + sin(a) * r * 0.78))
	c.draw_colored_polygon(pts, Color(base, e))
	c.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(Art.c("contour"), e), 1.4, true)
	# Reflet et veines pâles.
	c.draw_arc(Vector2(-1.5, -6.5), 3.6, PI * 1.05, PI * 1.7, 8, Color(Art.ec("poison", "clair"), 0.55 * e), 1.1, true)
	for v in [[Vector2(-2.0, -3.0), Vector2(0.5, -4.5), Vector2(2.5, -3.2)], [Vector2(1.0, -7.0), Vector2(2.8, -6.0), Vector2(4.2, -6.8)]]:
		c.draw_polyline(PackedVector2Array(v), Color(Art.ec("poison", "clair"), 0.4 * e), 0.9, true)
	# Spores : trois points violets qui montent et s'éteignent.
	for i in 3:
		var u := fposmod(time * 0.22 + i / 3.0, 1.0)
		var p := Vector2(sin(i * 2.4 + time * 0.8) * 4.0, -12.0 - 22.0 * u)
		c.draw_circle(p, 1.5 - 0.5 * u, Color(Art.ec("poison", "clair"), 0.65 * sin(PI * u) * e))


## Sève : la goutte qui ne sèche pas. Un rond sombre d'humidité, une goutte claire debout au centre, un
## cercle qui s'ouvre à intervalle régulier et ne s'arrête pas.
static func _goutte(c: CanvasItem, e: float, time: float) -> void:
	var seve := Art.ec("seve")
	c.draw_colored_polygon(Art.ellipse(Vector2(0, 1), 10.0, 4.4, 18), Color(Art.ec("seve", "sombre"), 0.55 * e))
	for j in 2:
		var u := fposmod(time / 3.4 + j * 0.5, 1.0)
		var rx := 3.0 + 12.0 * Anim.ease_out(u)
		c.draw_arc(Vector2(0, 1), rx, 0.0, TAU, 28, Color(Art.ec("seve", "clair"), 0.55 * (1.0 - u) * e), 1.0, true)
	# La goutte : un rond pointu vers le haut.
	var d := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		var r := 3.6
		var p := Vector2(cos(a) * r, -3.6 + sin(a) * r * 1.0)
		d.append(p)
	d.insert(11, Vector2(0.0, -11.0 * e))
	c.draw_colored_polygon(d, Color(seve, e))
	c.draw_polyline(d + PackedVector2Array([d[0]]), Color(Art.c("contour"), e), 1.2, true)
	c.draw_circle(Vector2(-1.3, -4.6), 1.1, Color(Art.ec("seve", "clair"), e))
	c.draw_circle(Vector2(0, -3.6), 7.5, Color(seve, 0.08 * e))


## Vent : le souffle ancien. Quelques brins d'herbe qui se couchent tous du même côté, un souffle qui les
## traverse sans que rien ne bouge d'autre.
static func _souffle(c: CanvasItem, e: float, time: float) -> void:
	var col := Art.c("accent").darkened(0.18)
	var gust := 0.5 + 0.5 * sin(time * 1.5)
	for i in 8:
		var x := -9.0 + i * 2.6
		var h := (8.0 + 3.0 * sin(i * 1.7)) * e
		var bend := (3.0 + 4.0 * gust) * (0.7 + 0.3 * sin(i * 2.3 + time * 2.0))
		var a := Vector2(x, 1.0)
		var b := a + Vector2(bend * 0.4, -h * 0.6)
		var z := a + Vector2(bend, -h)
		var pts := PackedVector2Array([a, a.lerp(b, 0.5), b, b.lerp(z, 0.5), z])
		c.draw_polyline(pts, Color(Art.c("contour"), 0.9 * e), 2.5, true)
		c.draw_polyline(pts, Color(col, e), 1.3, true)
	# Le souffle : deux arcs clairs qui glissent de gauche à droite et s'effacent.
	for j in 2:
		var u := fposmod(time * 0.35 + j * 0.5, 1.0)
		var p := Vector2(-14.0 + 28.0 * u, -8.0 - 5.0 * j)
		var a := sin(PI * u) * 0.7 * e
		c.draw_arc(p + Vector2(-5.0, 0), 6.0, -0.9, 0.9, 8, Color(Art.ec("vent", "clair"), a), 1.1, true)
		c.draw_arc(p + Vector2(-2.0, 1.0), 3.5, -0.9, 0.9, 6, Color(Art.ec("vent", "clair"), a * 0.7), 0.9, true)


## Aube : la lumière première. Une tache claire sur la dalle et un rai fin et oblique qui y tombe, avec de
## la poussière dedans.
static func _rai(c: CanvasItem, e: float, time: float) -> void:
	var lum := Art.ec("lumiere", "clair")
	var br := 0.5 + 0.5 * sin(time * TAU / Anim.DUREE["respiration"])
	c.draw_colored_polygon(Art.ellipse(Vector2(0, 1), 11.0, 4.8, 18), Color(Art.ec("lumiere"), (0.2 + 0.08 * br) * e))
	c.draw_colored_polygon(Art.ellipse(Vector2(0, 1), 6.0, 2.6, 14), Color(lum, (0.45 + 0.15 * br) * e))
	var h := 58.0 * e
	var lean := 10.0
	for band in [[5.5, 0.22], [2.2, 0.42]]:
		var hw: float = band[0]
		var a: float = band[1] * (0.8 + 0.2 * br) * e
		var cl := Color(lum, a)
		var top := Color(lum, 0.0)
		c.draw_polygon(PackedVector2Array([Vector2(-hw, 0), Vector2(hw, 0), Vector2(hw + lean, -h), Vector2(-hw + lean, -h)]), PackedColorArray([cl, cl, top, top]))
	for i in 4:
		var u := fposmod(time * 0.14 + i / 4.0, 1.0)
		var p := Vector2(sin(i * 2.7 + time * 0.5) * 2.5 + lean * u, -4.0 - (h - 10.0) * u)
		c.draw_circle(p, 0.9, Color(lum, 0.9 * sin(PI * u) * e))


## Racine : la racine profonde. Une fente dans la dalle d'où sort un arceau de racine, deux radicelles.
static func _racine(c: CanvasItem, e: float, time: float) -> void:
	var col := Art.ec("racine")
	_ombre(c, 11.0, 3.6, e)
	# La fente.
	c.draw_polyline(PackedVector2Array([Vector2(-11, 3.0), Vector2(-5, 1.5), Vector2(-1, 3.0), Vector2(6, 1.0), Vector2(12, 2.6)]), Color(Art.c("contour"), 0.85 * e), 1.4, true)
	# La racine : sort de la fente, se dresse, se recourbe et replonge ; plus épaisse au pied.
	var pts := PackedVector2Array()
	var n := 14
	for i in n + 1:
		var u := float(i) / n
		var x := lerpf(-10.0, 10.0, u) + 1.5 * sin(u * 4.0)
		var y := 2.0 - 9.0 * e * sin(PI * pow(u, 0.7)) + 0.8 * sin(u * 8.0)
		pts.append(Vector2(x, y))
	for i in n:
		var w := lerpf(4.6, 2.0, float(i) / n)
		c.draw_line(pts[i], pts[i + 1], Color(Art.c("contour"), e), w + 1.8, true)
	for i in n:
		var w := lerpf(4.6, 2.0, float(i) / n)
		c.draw_line(pts[i], pts[i + 1], Color(col.lerp(Art.ec("racine", "sombre"), float(i) / n * 0.5), e), w, true)
	c.draw_polyline(pts.slice(1, 8), Color(Art.ec("racine", "clair"), 0.6 * e), 1.0, true)
	# Radicelles et une jeune feuille.
	var mid := pts[5]
	c.draw_polyline(PackedVector2Array([mid, mid + Vector2(-3.5, -1.0), mid + Vector2(-6.0, 1.0)]), Color(Art.c("contour"), e), 1.6, true)
	c.draw_polyline(PackedVector2Array([mid, mid + Vector2(-3.5, -1.0), mid + Vector2(-6.0, 1.0)]), Color(col.lightened(0.15), e), 0.8, true)
	var top := pts[7]
	_feuille(c, top, 4.5 * clampf((e - 0.4) / 0.6, 0.0, 1.0), -1.9 + 0.08 * sin(time * 1.2), Color(Art.ec("racine", "clair"), e))

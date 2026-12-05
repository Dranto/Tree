## Fruit de la graine (jalon 14, New Game+) : une fois la fin de l'aventure jouée (générique écrit
## dans l'herbe, Objectives.ENDING_SEEN), un fruit pousse au pied de la graine. Le joueur s'y tient une
## seconde (anneau qui se remplit, comme un sanctuaire) : le cycle suivant commence (Cycles.start_next).
## Aucun écran, aucun bouton. Pas de fruit dans la démo.
## Dessiné en code, au trait de la charte (30/11, « le fruit doit dire le passage au cycle suivant ») :
## un fruit de sève translucide sur un rameau ligneux (vrille, deux feuilles nervurées), côtes et
## hachures d'encre côté ombre, couronne de sépales. Dans sa chair, la graine du cycle suivant porte son
## chiffre romain gravé à l'or (le même chiffre pousse ensuite dans l'herbe, world_ending.gd). Au sol,
## des cernes de croissance, un par cycle déjà vécu plus le suivant. Au contact, la peau s'ouvre en deux
## et la graine s'éclaire. La veine de sève mène au fruit (sap_vein.gd) et, jusqu'à la première
## cueillette, un anneau de sève pulse autour (drapeau « tuto_fruit », comme les anneaux de l'arbre).
extends Node2D

const Demo = preload("res://scripts/demo.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")

## Drapeau de la première cueillette (gardé d'un cycle à l'autre, préfixe « tuto_ ») : l'anneau de
## découverte s'efface ensuite.
const SEEN_FLAG := "tuto_fruit"
## Échelle du dessin (le fruit du 28/11 avait un rayon de 15 px).
const SCALE := 1.6

## Place du fruit : au nord-est de la graine, entre les pierres du sanctuaire et le bord de l'oasis
## (la brèche de la finale est au sud).
const SPOT := Vector2(118.0, -96.0)
## Rayon de contact (px du monde) et temps à tenir (s).
const RADIUS := 56.0
const HOLD := 1.0
## Retombée de l'anneau quand le joueur s'éloigne (part de HOLD par seconde).
const DECAY := 2.0
## Pousse du fruit à son apparition (s).
const GROW := 1.4

var main
## Avancée du contact, de 0 à HOLD.
var progress := 0.0
## Pousse du fruit (0 : rien, 1 : mûr).
var grown := 0.0
var t := 0.0
## Le cycle suivant est lancé (on ne relance pas pendant le rechargement).
var picked := false


func _ready() -> void:
	position = spot()
	z_index = 0
	grown = 1.0 if ripe() else 0.0


## Place du fruit : au pied de la graine, ou au fond quand la fin s'y est jouée (jalon 15).
func spot() -> Vector2:
	if main != null and main.get("etage_map") != null and Etages.ending_at_fond():
		return main.etage_map.ending_center() + SPOT
	return SPOT


## Le fruit se voit et se cueille ici : partout à la surface, seulement au fond quand il y pousse (tous
## les étages se superposent autour de etage_map.ORIGIN : sans ce garde, il poussait aussi au pied de la
## lumière des étages I à III).
func here() -> bool:
	if main == null or main.get("etage_map") == null or not Etages.ending_at_fond():
		return true
	return Etages.current() >= Etages.FOND


## Le fruit est là : l'aventure est finie et sa fin jouée, hors de la démo.
func ripe() -> bool:
	if Demo.active() or picked:
		return false
	if not bool(Game.flags.get(Objectives.ENDING_SEEN, false)):
		return false
	# Pendant que la fin se joue (vagues, générique), le fruit attend le dernier nom.
	var qu = main.get("quest_ui") if main != null else null
	if qu != null and qu.get("world_ending") != null and qu.world_ending.active:
		return false
	return true


## Étendue du dessin autour du fruit (px) pour savoir s'il touche la vue.
const VIEW_MARGIN := 420.0


func _process(delta: float) -> void:
	t += delta
	position = spot()
	var r := ripe()
	var before := grown
	grown = clampf(grown + (delta / GROW if r else -delta / 0.4), 0.0, 1.0)
	# Hors de la vue (marge de son dessin comprise), pas de redessin : il est refait dès qu'il y revient.
	if (grown > 0.0 or before > 0.0) and Redessin.vue(self, VIEW_MARGIN):
		queue_redraw()


func _physics_process(delta: float) -> void:
	if main == null or picked or grown < 1.0 or not here():
		progress = 0.0
		return
	var p = main.player
	if p == null:
		return
	var near: bool = p.position.distance_squared_to(position) < RADIUS * RADIUS
	if near:
		progress += delta
		if progress >= HOLD:
			pick()
	else:
		progress = maxf(0.0, progress - delta * DECAY * HOLD)


## Le fruit est cueilli : onde de sève, puis le cycle suivant (sauvegarde et rechargement).
func pick() -> void:
	picked = true
	progress = HOLD
	Game.flags[SEEN_FLAG] = true
	# Point d'accroche son : « cycle_fruit » (passe d'Antoine) ; d'ici là, le son des Cœurs.
	Sfx.play("coeur", position)
	var at := position + fruit_center()
	if main.get("fx") != null:
		main.fx.ring(at, 10.0, RADIUS * 3.0, 0.9, Color(Art.ec("seve"), 0.9), 5.0)
		if not Settings.reduce_effects:
			# La peau éclate : pépins et lueurs de sève partent en gerbe.
			for i in 18:
				var dir := Vector2.from_angle(TAU * i / 18.0 + 0.2)
				main.fx.petal(at, dir * 160.0 + Vector2(0, -60), 1.4, 5.0, Color(Art.ec("seve", "clair"), 0.95))
				main.fx.glow_mote(at + dir * 12.0, dir * 40.0 + Vector2(0, -50), 1.6, 3.0, Color(Art.ec("seve", "clair"), 0.9))
	if main.get("screen_fx") != null:
		main.screen_fx.glow(Art.ec("seve"), 0.45, 1.2)
	Cycles.start_next(main)


## Le cycle que le fruit ouvre (celui qui suit le cycle en cours).
func next_cycle() -> int:
	return Cycles.current() + 1


## Centre du fruit par rapport au pied du rameau (px), pour les effets.
func fruit_center() -> Vector2:
	return Vector2(10.0, -32.0) * SCALE


func _draw() -> void:
	if grown <= 0.0 or not here():
		return
	var k := ease(grown, -2.0)
	var ink := Art.c("contour")
	var sap := Art.ec("seve")
	var light := Art.ec("seve", "clair")
	var gold := Color(0.78, 0.6, 0.22)
	var calm := Settings.reduce_effects
	var clock := 0.0 if calm else t
	var sway := sin(clock * 1.3) * 2.0
	var f := clampf(progress / HOLD, 0.0, 1.0)
	var S := SCALE
	var ground := Vector2(0.0, 30.0)
	# Cernes de croissance au sol : un par cycle vécu, plus celui qui vient (le plus clair).
	var rings := next_cycle()
	for i in rings:
		var rr := (22.0 + i * 9.0) * S * k
		var last := i == rings - 1
		var col := Color(light, (0.55 + 0.25 * sin(clock * 2.0)) * k) if last else Color(ink, 0.28 * k)
		_ellipse_arc(ground, rr, rr * 0.42, col, 2.0 if last else 1.2)
	# Anneau de découverte (jusqu'à la première cueillette, si les aides sont affichées).
	if not bool(Game.flags.get(SEEN_FLAG, false)) and Settings.show_hints:
		var pulse := 0.5 + 0.5 * sin(clock * 3.0)
		_ellipse_arc(ground, RADIUS * (1.32 + 0.1 * pulse), RADIUS * 0.5 * (1.32 + 0.1 * pulse), Color(light, (0.35 + 0.45 * pulse) * k), 3.0)
	Art.shadow(self, ground + Vector2(4.0, -6.0), 12.0 * S * k)
	# Rameau ligneux : un trait épais qui s'amincit, sorti du sol, courbé vers le fruit.
	var base := Vector2(-8.0, 30.0)
	var top := Vector2(4.0 + sway * 0.5, -46.0 * k) * Vector2(1.0, S * 0.75)
	var mid := base.lerp(top, 0.5) + Vector2(-16.0, 0.0)
	var stem := PackedVector2Array()
	for i in 13:
		var u := i / 12.0
		stem.append(base.lerp(mid, u).lerp(mid.lerp(top, u), u))
	var bark := PackedVector2Array()
	var back := PackedVector2Array()
	for i in stem.size():
		var u := float(i) / (stem.size() - 1)
		var dir := (stem[mini(i + 1, stem.size() - 1)] - stem[maxi(i - 1, 0)]).normalized()
		var w := lerpf(4.2, 1.4, u) * k
		bark.append(stem[i] + dir.orthogonal() * w)
		back.append(stem[i] - dir.orthogonal() * w)
	back.reverse()
	bark.append_array(back)
	Art.safe_polygon(self, bark, Color(0.36, 0.27, 0.17))
	Art.outline(self, bark, ink, 1.3)
	# Vrille en spirale qui part du rameau.
	var tendril := PackedVector2Array()
	var t0 := stem[9]
	var spiral_c := t0 + Vector2(-10.0, 4.0) * S * k
	for i in 28:
		var u := i / 27.0
		var ang := u * TAU * 1.5 + sin(clock * 0.9) * 0.08
		tendril.append(spiral_c + Vector2.from_angle(ang) * lerpf(9.0, 1.5, u) * S * k)
	draw_polyline(tendril, ink, 1.2, true)
	# Deux feuilles nervurées, la moitié ombrée hachurée.
	_leaf(stem[4], PI + 0.45 + sin(clock * 1.1) * 0.08, 26.0 * S * k, 8.5 * S * k, ink)
	_leaf(stem[8], -0.35 + sin(clock * 1.2 + 1.0) * 0.08, 20.0 * S * k, 7.0 * S * k, ink)
	# Le fruit est posé au bout du rameau, couronne de sépales en haut (comme une grenade).
	var r := 16.0 * S * k
	var c := top + Vector2(sway * 0.5, -r * 0.82)
	if r <= 1.0:
		return
	# Halo doux, en trois couches : on peut le toucher ; plus fort au contact.
	var pulse2 := 0.5 + 0.5 * sin(clock * 2.4)
	for j in 6:
		draw_circle(c, r * (1.15 + 0.16 * j + 0.15 * pulse2 + 0.3 * f), Color(light, (0.035 + 0.015 * pulse2 + 0.04 * f)))
	# Peau : deux moitiés lobées, qui s'écartent au contact.
	var open := f * r * 0.45
	var halves := []
	for side: float in [-1.0, 1.0]:
		var xf := Transform2D(side * f * 0.28, c + Vector2(side * open, -open * 0.1)) * Transform2D(0.0, -c)
		var half: PackedVector2Array = xf * _half_skin(c, r, side)
		halves.append([side, xf, half])
		Art.safe_polygon(self, half, Color(sap.darkened(0.15), 0.95))
		Art.safe_polygon(self, xf * _half_skin(c + Vector2(-0.12 * r, -0.1 * r), r * 0.82, side), Color(sap.lightened(0.12), 0.9))
		if side < 0.0:
			draw_circle(xf * (c + Vector2(-r * 0.45, -r * 0.4)), r * 0.16, Color(1, 1, 1, 0.45))
	# La graine du cycle suivant : on la devine à travers la peau, elle s'éclaire quand le fruit s'ouvre.
	_seed(c + Vector2(0.0, r * (0.08 - 0.12 * f)), r * (0.72 + 0.18 * f), gold, ink, 0.45 + 0.55 * f)
	for h in halves:
		var side: float = h[0]
		var xf: Transform2D = h[1]
		var half: PackedVector2Array = h[2]
		# Côté ombre (droite) hachuré à l'encre fine.
		if side > 0.0:
			var segs := Art.hatch_segments(xf * _half_skin(c + Vector2(r * 0.25, r * 0.1), r * 0.8, side), 5.0 * S)
			if not segs.is_empty():
				draw_multiline(segs, Color(ink, 0.22), 0.8, true)
		# Une côte par moitié.
		var rib := PackedVector2Array()
		for q in 9:
			var u := q / 8.0
			rib.append(xf * (c + Vector2(sin(u * PI) * r * 0.55 * side, lerpf(-r * 0.92, r * 0.95, u))))
		draw_polyline(rib, Color(ink, 0.4), 0.9, true)
		# Contour extérieur seulement : fermé, le fruit est d'une seule peau ; ouvert, la tranche
		# montre une chair claire.
		draw_polyline(half, ink, 1.6, true)
		if f > 0.02:
			# Tranche : un croissant de chair claire le long de la coupe.
			var top_p := half[0]
			var bot_p := half[half.size() - 1]
			var flesh := PackedVector2Array()
			for q in 9:
				flesh.append(top_p.lerp(bot_p, q / 8.0))
			for q in range(7, 0, -1):
				var u := q / 8.0
				flesh.append(top_p.lerp(bot_p, u) + Vector2(side, 0.0).rotated(side * f * 0.28) * sin(u * PI) * r * 0.22 * minf(1.0, f * 2.0))
			Art.safe_polygon(self, flesh, Color(0.86, 0.93, 0.7, minf(1.0, f * 3.0)))
			draw_polyline(flesh, Color(ink, minf(0.8, f * 2.0)), 1.0, true)
	# Couronne de sépales au sommet, ouverte vers le haut.
	var crown := c + Vector2(0.0, -r * 0.92)
	draw_circle(crown, r * 0.2, Color(sap.darkened(0.3)))
	for i in 5:
		var ang := -PI / 2.0 + (i - 2) * 0.38
		var d := Vector2.from_angle(ang)
		var tip := crown + d * r * (0.5 + 0.08 * (i % 2)) + Vector2(d.x * r * 0.25, 0.0)
		var sep := PackedVector2Array([crown + d.orthogonal() * 2.2, tip, crown - d.orthogonal() * 2.2])
		Art.safe_polygon(self, sep, sap.darkened(0.35))
		draw_polyline(PackedVector2Array([sep[0], sep[1], sep[2]]), ink, 1.2, true)
	# Lueurs qui montent du fruit ouvert.
	if f > 0.0 and not calm:
		for i in 5:
			var u := fmod(clock * 0.7 + i / 5.0, 1.0)
			draw_circle(c + Vector2(sin(i * 2.3 + clock) * r * 0.6, -u * r * 2.2), 2.0 * (1.0 - u) + 0.5, Color(light, f * (1.0 - u)))
	# Anneau de contact au sol, comme pour un sanctuaire.
	if progress > 0.0:
		var arc := PackedVector2Array()
		for i in 49:
			var a := -PI / 2.0 + TAU * f * i / 48.0
			arc.append(ground + Vector2(cos(a) * RADIUS * 1.15, sin(a) * RADIUS * 0.5 * 1.15))
		draw_polyline(arc, Color(light, 0.95), 3.0, true)


## Moitié de la peau (side -1 : gauche, 1 : droite) : un fruit rond à peine lobé, épaule plus large
## que le haut, comme une grenade.
func _half_skin(c: Vector2, r: float, side: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 17:
		var u := i / 16.0
		var a := -PI / 2.0 + u * PI
		var rad := r * (1.0 + 0.05 * sin(u * PI * 3.0))
		var p := Vector2(cos(a) * rad * side, sin(a) * rad * 0.94)
		if p.y < 0.0:
			p.x *= 0.82 + 0.18 * (1.0 + p.y / r)
		pts.append(c + p)
	return pts


## La graine du cycle suivant : une amande d'or pâle, son chiffre romain gravé.
func _seed(at: Vector2, size: float, gold: Color, ink: Color, k: float) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(at + Vector2(cos(a) * size * 0.62, sin(a) * size * (0.85 + 0.15 * sin(a))))
	draw_circle(at, size * 1.3, Color(gold.lightened(0.3), 0.18 * k))
	Art.safe_polygon(self, pts, Color(gold.lightened(0.35), 0.85 * k))
	Art.outline(self, pts, Color(ink, 0.8 * k), 1.1)
	var num := Cycles.roman(next_cycle())
	var font := UiTheme.serif(UiTheme.WEIGHT_BOLD)
	var fs := int(round(size * 0.95))
	var w := font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var o := at + Vector2(-w / 2.0, fs * 0.34)
	draw_string(font, o, num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.42, 0.3, 0.06, k))


## Feuille en amande nervurée, la moitié du dessous hachurée.
func _leaf(at: Vector2, angle: float, length: float, width: float, ink: Color) -> void:
	if length < 2.0:
		return
	var dir := Vector2.from_angle(angle)
	var side := dir.orthogonal()
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	for i in 13:
		var u := i / 12.0
		upper.append(at + dir * length * u + side * sin(u * PI) * width)
		lower.append(at + dir * length * u - side * sin(u * PI) * width)
	var leaf := upper.duplicate()
	var lr := lower.duplicate()
	lr.reverse()
	leaf.append_array(lr.slice(1, lr.size() - 1))
	Art.safe_polygon(self, leaf, Art.ec("seve").darkened(0.25))
	var shade := lower.duplicate()
	var spine := PackedVector2Array()
	for i in 13:
		spine.append(at + dir * length * (i / 12.0))
	spine.reverse()
	shade.append_array(spine)
	var segs := Art.hatch_segments(shade, 3.5)
	if not segs.is_empty():
		draw_multiline(segs, Color(ink, 0.3), 0.8, true)
	Art.outline(self, leaf, ink, 1.3)
	draw_line(at, at + dir * length * 0.92, ink, 1.0, true)
	for i in 3:
		var u := 0.28 + i * 0.22
		var p := at + dir * length * u
		draw_line(p, p + (dir * 0.6 + side).normalized() * width * 0.7, Color(ink, 0.7), 0.8, true)
		draw_line(p, p + (dir * 0.6 - side).normalized() * width * 0.7, Color(ink, 0.7), 0.8, true)


## Ellipse au sol (cernes, anneau de découverte).
func _ellipse_arc(at: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
	if rx < 1.0 or col.a <= 0.01:
		return
	var pts := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48.0
		pts.append(at + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, width, true)

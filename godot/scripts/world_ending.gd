## Fin de l'aventure jouée dans le monde (jalon 11), à la place de l'épilogue écrit et de l'écran de
## générique : la Flétrissure vaincue, le joueur remonte au pied de la graine, des vagues de vie
## partent de la graine vers tout le monde, et le nom du jeu (Loc.game_name, « Arborescence ») pousse
## en grand dans l'herbe au pied de la graine, pendant que le joueur se promène. Pas d'autre nom ni de
## remerciements (choix d'Antoine, 29/11). Aucun écran, aucune pause, aucun bouton : le menu pause
## garde « Retour au titre ».
##
## Une fois la fin vue (Objectives.ENDING_SEEN, dans la sauvegarde), le nom reste écrit dans l'herbe :
## on peut revenir le voir.
##
## New Game+ (30/11) : au cycle 2 et suivants, tant que la fin du cycle n'est pas jouée, c'est le chiffre
## romain du cycle (Cycles.roman) qui est écrit au même endroit, de la même encre : il pousse quand la
## vague de flétrissure du début du cycle est passée (cycle_wave.gd), puis reste. La fin du cycle
## remplace le chiffre par le nom.
## Dessiné sous les acteurs (main.gd), comme la veine de sève.
extends Node2D

const Regions = preload("res://scripts/regions.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const Content = preload("res://scripts/content.gd")

## Le nom du jeu : sous le pied de la graine (pixels du monde), taille des lettres, instant (s) où il
## commence à pousser (après les premières vagues), durée de sa pousse, et durée de toute la fin.
const TITLE_Y := 210.0
const TITLE_SIZE := 150
const TITLE_AT := 2.4
const GROW := 4.0
const DURATION := 22.0
## Rayon (pixels du monde) au-delà duquel le nom ne se dessine plus (le joueur est loin).
const SEEN := 2200.0
## Taille du chiffre du cycle (New Game+), plus grand que le nom : il est court.
const NUMERAL_SIZE := 230
## Le nom du jeu, écrit pâle sous le chiffre du cycle (il y reste de la fin du cycle d'avant) : taille des
## lettres, ligne de base sous le pied du chiffre (px), opacité de l'encre.
const MEMORY_SIZE := 78
const MEMORY_Y := 168.0
const MEMORY_ALPHA := 0.26
## Nombre de vagues de vie qui partent de la graine, et leur écart (s).
const WAVES := 4
const WAVE_GAP := 1.4

var main
## La fin est en cours (vagues et noms qui apparaissent) ; t compte depuis son début.
var active := false
var t := -1.0
## Le nom écrit dans l'herbe (Loc.game_name).
var title := ""
var _waves_sent := 0
## La vie part de la brèche (juste au-dessus de là où la Flétrissure est morte) ; chaque région
## reverdit quand le front l'atteint (sol des régions, ground.set_purified, par paliers).
var _from := Vector2.ZERO
var _purified := {}
## Vitesse du front de vie (px/s) : il atteint le bord du monde avec la dernière vague.
const FRONT_SPEED := 1400.0
## Pied de la graine : là où le joueur remonte de la finale (sinon le centre du monde).
var center := Vector2.ZERO
## Le chiffre du cycle est écrit à la place du nom (cycle 2 et suivants, fin du cycle pas encore vue).
var numeral := false


func _ready() -> void:
	title = Loc.game_name()
	center = _center_of(main)
	if bool(Game.flags.get(Objectives.ENDING_SEEN, false)):
		# Partie reprise après la fin : les noms sont déjà écrits.
		t = INF
	else:
		setup_numeral()


## Cycle 2 et suivants, fin du cycle pas encore vue : le chiffre du cycle à la place du nom. Il pousse
## après la vague du début du cycle ; une partie reprise l'a déjà.
func setup_numeral() -> void:
	if Cycles.current() < 2 or bool(Game.flags.get(Objectives.ENDING_SEEN, false)):
		return
	# Le chiffre du cycle s'écrit au pied de la graine, même quand la fin se joue au fond.
	center = main.finale.entrance() if main != null and is_instance_valid(main) and main.get("finale") != null else Vector2.ZERO
	numeral = true
	title = Cycles.roman(Cycles.current())
	_blades = []
	t = -1.0 if Cycles.wave_pending() >= 2 else INF


static func _center_of(m) -> Vector2:
	# La descente (jalon 15) : la fin se joue au fond, sous le puits de lumière.
	if m != null and is_instance_valid(m) and m.get("etage_map") != null and Etages.ending_at_fond():
		return m.etage_map.ending_center()
	if m != null and is_instance_valid(m) and m.get("finale") != null:
		return m.finale.entrance()
	return Vector2.ZERO


## Lance la fin : drapeau posé (elle ne reviendra pas), le joueur au pied de la graine, sauvegarde.
func begin(m) -> void:
	main = m
	var at_fond := Etages.ending_at_fond()
	Game.flags[Objectives.ENDING_SEEN] = true
	if at_fond:
		Game.flags[Etages.ENDING_AT_FOND] = true
	# Le nom remplace le chiffre du cycle.
	numeral = false
	title = Loc.game_name()
	_blades = []
	active = true
	t = 0.0
	_waves_sent = 0
	if main.get("finale") != null:
		main.finale.bring_up()
	center = _center_of(main)
	main.spawn_paused = true
	_prng.seed = 4242
	_from = main.finale.descent_point() if main.get("finale") != null else Vector2.ZERO
	_purified = {}
	main.screen_fx.glow(Art.ec("seve"), 0.5, 3.0)
	Sfx.play("coeur")
	# Le motif de la Graine, grave, sous le cœur (graine_motif_grave, synth.gd).
	main.get_tree().create_timer(1.2).timeout.connect(func(): Sfx.play("graine_motif_grave"))
	main.save_game()


## Instant de la fin (tests, captures) : les vagues dues partent, le nom pousse.
func set_time(seconds: float) -> void:
	t = seconds
	_step()
	queue_redraw()


## Durée de la fin : ensuite les Flétris reviennent.
func duration() -> float:
	return DURATION


## Horloge du vent dans l'herbe une fois la fin passée.
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta
	if numeral and not active:
		# Le chiffre pousse quand la vague de flétrissure est passée.
		if t < 0.0 and Cycles.wave_pending() < 2:
			t = TITLE_AT
		elif t >= 0.0 and t != INF:
			t += delta
			if t >= TITLE_AT + GROW:
				t = INF
		if t == INF:
			_settled_redraw(delta)
		elif t >= 0.0:
			queue_redraw()
		return
	if not active:
		if t == INF:
			_settled_redraw(delta)
		return
	# La fin attend que le héros soit sorti de la brèche (finale_arena.gd › bring_up).
	if main != null and is_instance_valid(main) and main.get("finale") != null and main.finale.ascent_waiting():
		return
	t += delta
	_step()
	queue_redraw()


## Nom (ou chiffre) déjà poussé : seule l'herbe ondule, lentement. En jeu (main.gd), il n'est redessiné
## que settled_period fois par seconde au plus et seulement à l'écran : son dessin (220 brins, fleurs,
## lettres) coûtait ~8 ms par image dans le banc de fin de partie. 0 : à chaque image (captures).
static var settled_period := 0.0
var _settled_wait := 0.0
## Boîte du nom et de son herbe autour de title_pos (pixels du monde, large pour le chiffre).
const SETTLED_BOX := Rect2(-1100.0, -200.0, 2200.0, 430.0)


func _settled_redraw(delta: float) -> void:
	if settled_period <= 0.0:
		queue_redraw()
		return
	_settled_wait -= delta
	if _settled_wait > 0.0:
		return
	_settled_wait = settled_period
	var view := get_viewport_transform().affine_inverse() * Rect2(Vector2.ZERO, get_viewport_rect().size)
	if view.intersects(Rect2(title_pos() + SETTLED_BOX.position, SETTLED_BOX.size)):
		queue_redraw()


func _step() -> void:
	if main == null or not is_instance_valid(main):
		return
	while _waves_sent < WAVES and t >= _waves_sent * WAVE_GAP:
		var r := Regions.WORLD_HALF * (0.35 + 0.65 * float(_waves_sent + 1) / WAVES) * 1.5
		main.ground.paint_wave(_from, r, 2.0)
		# Chaque vague part de la brèche dans une gerbe de pétales et de lueurs.
		if not Settings.reduce_effects and main.get("fx") != null:
			for i in 40:
				var dir := Vector2.from_angle(TAU * i / 40.0 + _prng.randf_range(-0.08, 0.08))
				if i % 2 == 0:
					main.fx.petal(_from, dir * _prng.randf_range(250.0, 600.0), _prng.randf_range(1.6, 2.6), _prng.randf_range(6.0, 10.0), Color(Art.ec(["seve", "lumiere", "vent", "poison"][i % 4], "clair"), 0.95))
				else:
					main.fx.mote(_from, dir * _prng.randf_range(500.0, 1000.0), _prng.randf_range(0.4, 0.8), 3.0, Color(Art.ec("seve", "clair"), 0.95))
		if _waves_sent == 0:
			main.flora.spawn_patch(_from, 620.0, 40, Art.ec("seve", "clair"), 2.0, 620.0)
		else:
			# Chaque vague suivante fait fleurir une partie des régions, à leurs couleurs.
			for rid in Regions.ids():
				if Regions.ids().find(rid) % (WAVES - 1) == (_waves_sent - 1):
					var tint := Regions.color(Regions.def(rid).get("color", "#7fd36b"))
					main.flora.spawn_patch(Regions.center(rid), 900.0, 40, tint, 2.0, 900.0)
		_waves_sent += 1
	# Les régions reverdissent quand le front de vie les atteint, par paliers d'un dixième.
	for id in Regions.ids():
		var d := _from.distance_to(Regions.center(id))
		var k := snappedf(clampf((t * FRONT_SPEED - d + 900.0) / 1800.0, 0.0, 1.0), 0.1)
		if k > float(_purified.get(id, -1.0)):
			_purified[id] = k
			main.ground.set_purified(id, maxf(k, main.ground.purified_of(id)))
	_particles()
	if active and t >= duration():
		for id in Regions.ids():
			main.ground.set_purified(id, 1.0)
		active = false
		t = INF
		if not main.in_boss_fight():
			main.spawn_paused = false


var _prng := RandomNumberGenerator.new()


## Pendant la fin : des pétales aux couleurs des régions volent autour du héros, portés par le vent,
## et des lueurs de sève montent de l'herbe et le rejoignent ; plus nombreux au début.
func _particles() -> void:
	if not active or Settings.reduce_effects or main.get("fx") == null or main.player == null:
		return
	var fx = main.fx
	var p: Vector2 = main.player.position
	var k := clampf(1.0 - t / maxf(duration(), 1.0), 0.25, 1.0)
	var ids := Regions.ids()
	if _prng.randf() < 0.9 * k and not ids.is_empty():
		var rid: String = ids[_prng.randi() % ids.size()]
		var tint := Regions.color(Regions.def(rid).get("color", "#7fd36b")).lightened(0.25)
		fx.petal(p + Vector2(_prng.randf_range(-900.0, 300.0), _prng.randf_range(-520.0, 420.0)), Vector2(_prng.randf_range(120.0, 220.0), _prng.randf_range(-30.0, 10.0)), _prng.randf_range(3.0, 5.0), _prng.randf_range(6.0, 10.0), Color(tint, 0.9))
	if _prng.randf() < 0.6 * k:
		var a := _prng.randf() * TAU
		fx.glow_mote(p + Vector2.from_angle(a) * _prng.randf_range(250.0, 600.0), Vector2(0.0, -40.0), 2.4, 3.0, Color(Art.ec("seve", "clair"), 0.9), true)


## Pousse du nom (0 à 1).
func title_k() -> float:
	if t == INF:
		return 1.0
	if t < 0.0:
		return 0.0
	return clampf((t - TITLE_AT) / GROW, 0.0, 1.0)


## Où s'écrit le nom : centré sous le pied de la graine.
func title_pos() -> Vector2:
	return center + Vector2(0.0, TITLE_Y)


## Brins d'herbe autour du nom, tirés une fois (graine fixe) : position le long du nom (-1 à 1),
## hauteur, inclinaison, retard de pousse, et une fleur au bout de certains.
var _blades: Array = []


func _blades_for(w: float) -> Array:
	if not _blades.is_empty():
		return _blades
	var r := RandomNumberGenerator.new()
	r.seed = 1789
	var n := 220
	for i in n:
		var u := r.randf_range(-1.0, 1.0)
		var front := r.randf() < 0.62
		_blades.append({
			"x": u * (w / 2.0 + 60.0),
			"y": r.randf_range(-4.0, 20.0) if front else r.randf_range(-60.0, -4.0),
			"h": r.randf_range(26.0, 72.0) * (1.0 - 0.5 * absf(u) * absf(u)),
			"lean": r.randf_range(-0.35, 0.35),
			"delay": absf(u) * 0.45 + r.randf_range(0.0, 0.15),
			"front": front,
			"flower": r.randf() < 0.1,
			"tint": r.randi() % 6,
		})
	return _blades


## Le nom écrit au fond ne se lit qu'au fond : tous les étages se superposent autour du même centre
## (sans ce garde, il poussait aussi au pied de la lumière des étages I à III).
func readable_here() -> bool:
	if main == null or not is_instance_valid(main) or main.get("etage_map") == null:
		return true
	return center != main.etage_map.ending_center() or Etages.current() >= Etages.FOND


func _draw() -> void:
	if t < 0.0 or title == "":
		return
	if main != null and is_instance_valid(main) and main.player != null:
		# Loin de la graine, rien à dessiner.
		if main.player.position.distance_to(center) > SEEN:
			return
		if not readable_here():
			return
	var k := title_k()
	if k <= 0.0:
		return
	var font := UiTheme.serif(UiTheme.WEIGHT_BOLD, 6)
	var at := title_pos()
	var size := NUMERAL_SIZE if numeral else TITLE_SIZE
	var w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var blades := _blades_for(w)
	# Herbe derrière les lettres, puis le nom (encre gravée, liseré d'herbe claire), puis l'herbe
	# devant, qui pousse par-dessus le pied des lettres : le nom est posé dans l'herbe.
	_draw_blades(blades, at, k, false)
	# Les lettres montent du sol et prennent leur encre.
	var a := Anim.ease_out(clampf(k * 1.4, 0.0, 1.0))
	var o := Vector2(at.x - w / 2.0, at.y + (1.0 - a) * 18.0)
	var ink := Color(0.1, 0.14, 0.07, a)
	draw_string_outline(font, o, title, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 12, Color(0.93, 0.95, 0.82, 0.5 * a))
	draw_string_outline(font, o, title, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 3, Color(0.42, 0.3, 0.06, 0.9 * a))
	draw_string(font, o, title, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
	# Trait d'encre fine sous le nom, qui s'allonge depuis le milieu, avec deux feuilles à ses bouts.
	var line_k := Anim.ease_in_out(clampf(k * 1.6 - 0.3, 0.0, 1.0))
	if line_k > 0.0:
		var half := (w / 2.0 + 30.0) * line_k
		var ly := at.y + 34.0
		var gold := Color(0.42, 0.3, 0.06, 0.85 * a)
		draw_line(Vector2(at.x - half, ly), Vector2(at.x + half, ly), gold, 1.6, true)
		for sgn in [-1.0, 1.0]:
			_leaf(Vector2(at.x + sgn * half, ly), Vector2(sgn, -0.5).normalized(), 26.0 * line_k, gold)
		# Le temps de la partie, sous le trait.
		if main != null and is_instance_valid(main):
			var tf := UiTheme.serif(UiTheme.WEIGHT_REGULAR, 6)
			var ts := Loc.play_time(main.elapsed)
			var tw := tf.get_string_size(ts, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
			draw_string(tf, Vector2(at.x - tw / 2.0, at.y + 82.0), ts, HORIZONTAL_ALIGNMENT_LEFT, -1, 34,
				Color(0.1, 0.14, 0.07, 0.8 * a * line_k))
	_draw_blades(blades, at, k, true)
	if numeral:
		_draw_memory(font, at, a)


## Le souvenir du cycle d'avant (worldbuilding W4) : sous le chiffre, le nom du jeu qu'y a écrit la fin du cycle
## précédent, pâli, sans herbe, plus petit ; la vraie fin du cycle en cours le fera de nouveau pousser en grand.
func _draw_memory(font: Font, at: Vector2, a: float) -> void:
	var nom := Loc.game_name()
	var w := font.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, MEMORY_SIZE).x
	var o := Vector2(at.x - w / 2.0, at.y + MEMORY_Y)
	var al := MEMORY_ALPHA * a
	draw_string_outline(font, o, nom, HORIZONTAL_ALIGNMENT_LEFT, -1, MEMORY_SIZE, 6, Color(0.93, 0.95, 0.82, 0.4 * al))
	draw_string(font, o, nom, HORIZONTAL_ALIGNMENT_LEFT, -1, MEMORY_SIZE, Color(0.1, 0.14, 0.07, al))


## Les brins (derrière ou devant les lettres), qui poussent du milieu vers les bouts et ondulent.
## Tous les brins d'une rangée partent en un seul tableau de triangles et un seul trait (deux appels
## de rendu au lieu de deux par brin) : le nom poussé dans l'herbe coûtait ~4 ms par dessin dans le
## banc de fin de partie (docs/performances.md, jalon perf lot 2).
func _draw_blades(blades: Array, at: Vector2, k: float, front: bool) -> void:
	var clock := t if t != INF else _clock
	if Settings.reduce_effects:
		clock = 0.0
	var ids := Regions.ids()
	var green := Color(0.2, 0.36, 0.13, 0.95) if front else Color(0.3, 0.46, 0.2, 0.8)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var lines := PackedVector2Array()
	var flowers: Array = []
	for i in blades.size():
		var b: Dictionary = blades[i]
		if bool(b["front"]) != front:
			continue
		var g := Anim.ease_out(clampf((k - float(b["delay"])) / 0.55, 0.0, 1.0))
		if g <= 0.0:
			continue
		var base := at + Vector2(float(b["x"]), float(b["y"]) + 10.0)
		var sway := float(b["lean"]) + sin(clock * 1.3 + float(b["x"]) * 0.02) * 0.08
		var h := float(b["h"]) * g
		var tip := base + Vector2(sin(sway) * h, -cos(sway) * h)
		var mid := base.lerp(tip, 0.5) + Vector2(sin(sway) * h * 0.12, 0.0)
		var o := pts.size()
		pts.append_array([base + Vector2(-3.6, 0.0), mid + Vector2(-1.8, 0.0), tip, mid + Vector2(1.8, 0.0), base + Vector2(3.6, 0.0)])
		for j in 5:
			cols.append(green)
		idx.append_array([o, o + 1, o + 3, o + 1, o + 2, o + 3, o, o + 3, o + 4])
		lines.append_array([base, mid, mid, tip])
		if bool(b["flower"]) and g >= 1.0 and not ids.is_empty():
			flowers.append([tip, sway, int(b["tint"])])
	if pts.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)
	draw_multiline(lines, Color(0.1, 0.14, 0.07, 0.55), 1.0, true)
	for f in flowers:
		var rid: String = ids[int(f[2]) % ids.size()]
		var petal := Regions.color(Regions.def(rid).get("color", "#7fd36b")).lightened(0.3)
		for p in 5:
			draw_circle(f[0] + Vector2.from_angle(TAU * p / 5.0 + f[1]) * 3.2, 2.4, petal)
		draw_circle(f[0], 1.6, Color(0.42, 0.3, 0.06))


## Feuille d'encre fine : deux arcs de « from » vers « dir », longueur « size ».
func _leaf(from: Vector2, dir: Vector2, size: float, col: Color) -> void:
	if size <= 0.5:
		return
	var tip := from + dir * size
	var n := dir.orthogonal() * size * 0.3
	var mid := from.lerp(tip, 0.5)
	var pts := PackedVector2Array([from, mid + n, tip, mid - n, from])
	draw_colored_polygon(pts.slice(0, 4), Color(0.3, 0.46, 0.2, col.a * 0.8))
	draw_polyline(pts, col, 1.2, true)

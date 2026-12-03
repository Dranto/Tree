## Feuille de sève au bord de l'écran (jalon 11) : quand le prochain lieu de l'aventure est hors
## champ, une feuille dorée se pose au bord de l'écran, pointée vers lui. Aucun texte : le suivi
## d'objectif écrit et la distance en mètres ont disparu (l'histoire se lit dans le monde, voir
## sap_vein.gd pour la veine au sol). Dessin seulement.
##
## Glyphe de la carte (jalon 14.5, lot O : un testeur n'a pas trouvé la carte ni la finale) : à côté
## de la feuille, la touche de la carte et une petite carte pliée, sans phrase ni pause :
## - « carte_debut » : au début de l'aventure, dès les premiers pas faits (étape « bouger » du
##   tutoriel) et tant qu'aucune région n'est purifiée ; s'efface après HINT_MAX secondes d'affichage
##   ou dès que la carte s'ouvre ;
## - « carte » : la première fois qu'une région est purifiée ; s'efface après HINT_MAX secondes
##   d'affichage ou dès que la carte s'ouvre ;
## - « carte_finale » : quand la brèche de la finale s'ouvre ; reste jusqu'à l'ouverture de la carte
##   ou jusqu'à ce que le joueur arrive près de la brèche (HINT_FOUND).
## Drapeaux « tuto_carte_debut », « tuto_carte » et « tuto_carte_finale » (Game.flags, sauvegarde) ; réglage « Afficher les
## aides » (Settings.show_hints) : coupe tout.
extends Control

const UiTheme = preload("res://scripts/ui_theme.gd")
const Regions = preload("res://scripts/regions.gd")
const Controls = preload("res://scripts/controls_text.gd")
const PadGlyphs = preload("res://scripts/pad_glyphs.gd")
const Glyphs = preload("res://scripts/tutorial_glyphs.gd")
const BeatPulse = preload("res://scripts/beat_pulse.gd")

const HINT_START := "carte_debut"
const HINT_REGION := "carte"
const HINT_FINALE := "carte_finale"
## Durée maximale d'affichage des glyphes « début » et « région purifiée » (s).
const HINT_MAX := 20.0
## Le joueur arrive à moins de cette distance de la brèche : il l'a trouvée, le glyphe s'en va.
const HINT_FOUND := 700.0
## Écart entre la feuille et le glyphe, vers le centre de l'écran.
const HINT_GAP := 62.0

## Distance au bord de l'écran où se pose la feuille.
const EDGE := 56.0

var main
var t := 0.0
## Objectif suivi, relu quatre fois par seconde.
var _followed: Dictionary = {}
var _check := 0.0
## Glyphe de la carte dû ("" : aucun), son temps d'affichage et son opacité.
var hint := ""
var hint_shown := 0.0
var hint_alpha := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Compatibilité : plus rien à remettre à jour (aucun texte).
func refresh() -> void:
	pass


func _process(delta: float) -> void:
	t += delta
	_check -= delta
	if _check <= 0.0:
		_check = 0.25
		_followed = Objectives.followed()
		var due := hint_due()
		if due != hint:
			hint_shown = 0.0
		hint = due
	var show := _hint_can_show()
	if show and (hint == HINT_REGION or hint == HINT_START):
		hint_shown += delta
		if hint_shown > HINT_MAX:
			Game.flags[Glyphs.flag(hint)] = true
			hint = ""
			show = false
	hint_alpha = move_toward(hint_alpha, 1.0 if show else 0.0, delta * (2.5 if show else 4.0))
	queue_redraw()


## Glyphe de la carte dû maintenant : HINT_FINALE, HINT_REGION, HINT_START ou "".
static func hint_due() -> String:
	if not Settings.show_hints:
		return ""
	var f := Game.flags
	if bool(f.get(Objectives.FINALE_OPEN, false)) and not bool(f.get(Objectives.FINALE_WON, false)) and not Glyphs.done(HINT_FINALE):
		return HINT_FINALE
	var purified := false
	for reg in Regions.ids():
		if bool(f.get(Regions.boss_flag(reg), false)):
			purified = true
			break
	if purified:
		return HINT_REGION if not Glyphs.done(HINT_REGION) else ""
	# Début de l'aventure : après les premiers pas, pour ne pas montrer deux touches à la fois.
	if Glyphs.done("bouger") and not Glyphs.done(HINT_START):
		return HINT_START
	return ""


## La carte vient de s'ouvrir (quest_ui.gd) : les glyphes dus sont appris.
static func map_opened() -> void:
	var due := hint_due()
	if due != "":
		Game.flags[Glyphs.flag(due)] = true
	# Qui ouvre la carte connaît sa touche : le glyphe du début n'a plus lieu d'être.
	Game.flags[Glyphs.flag(HINT_START)] = true
	# Une finale ouverte sans glyphe vu : la région purifiée est apprise du même coup.
	if due == HINT_FINALE and not Glyphs.done(HINT_REGION):
		Game.flags[Glyphs.flag(HINT_REGION)] = true


## Le glyphe se montre près de la feuille seulement (sans feuille, le lieu est à l'écran), hors pause,
## et pour la finale tant que le joueur n'est pas arrivé près de la brèche.
func _hint_can_show() -> bool:
	if hint == "" or get_tree().paused or not is_visible_in_tree():
		return false
	if main == null or not is_instance_valid(main) or main.player == null:
		return false
	if hint == HINT_FINALE:
		var f = main.get("finale")
		if f != null and (f.holds(main.player.position) or main.player.position.distance_to(f.descent_point()) < HINT_FOUND):
			return false
	return not leaf_at().is_empty()


## Glyphe visible à l'écran ("" : aucun) — pour les tests.
func visible_hint() -> String:
	return hint if hint_alpha > 0.05 else ""


## Position de la feuille à l'écran et sa direction, ou un tableau vide quand la cible se voit.
func leaf_at() -> Array:
	if main == null or not is_instance_valid(main) or main.player == null:
		return []
	var target = Objectives.target_pos(_followed)
	if target == null:
		return []
	var to_screen: Vector2 = get_viewport().get_canvas_transform() * (target as Vector2)
	var inner := Rect2(Vector2(EDGE, EDGE), size - Vector2(EDGE, EDGE) * 2.0)
	if inner.has_point(to_screen):
		return []
	var c := size / 2.0
	var d := to_screen - c
	if d.length() < 1.0:
		return []
	var k := minf(inner.size.x / 2.0 / maxf(absf(d.x), 0.001), inner.size.y / 2.0 / maxf(absf(d.y), 0.001))
	return [c + d * k, d.normalized()]


func _draw() -> void:
	var at := leaf_at()
	if at.is_empty():
		return
	var pos: Vector2 = at[0]
	var dir: Vector2 = at[1]
	var side := dir.orthogonal()
	var sway := 0.12 * sin(t * 2.2)
	dir = dir.rotated(sway)
	side = dir.orthogonal()
	var pulse := 0.75 + 0.25 * sin(t * 3.0)
	# Appel d'un boss au loin (beat_pulse.gd) : la feuille bat sur sa grosse caisse.
	var kick := BeatPulse.kick_env() * BeatPulse.strength() if BeatPulse.calling() else 0.0
	pulse = maxf(pulse, kick)
	var grow := 1.0 + BeatPulse.feel("feuille", 0.3) * kick
	var gold := Color(UiTheme.GOLD, 0.9 * pulse)
	if kick > 0.05:
		draw_circle(pos, 22.0 * grow, Color(UiTheme.GOLD, 0.18 * kick))
	# Une feuille : deux arcs qui se rejoignent à la pointe (vers la cible) et à la queue.
	var tip := pos + dir * 18.0 * grow
	var tail := pos - dir * 14.0 * grow
	var pts := PackedVector2Array()
	for i in 9:
		var k := float(i) / 8.0
		pts.append(tail.lerp(tip, k) + side * sin(k * PI) * 9.0 * grow)
	for i in range(7, 0, -1):
		var k := float(i) / 8.0
		pts.append(tail.lerp(tip, k) - side * sin(k * PI) * 9.0 * grow)
	draw_colored_polygon(pts, gold)
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(0.05, 0.05, 0.04, 0.7), 1.5, true)
	# La nervure et la queue.
	draw_line(tail - dir * 6.0, tip - dir * 3.0, Color(0.32, 0.22, 0.08, 0.8 * pulse), 1.5, true)
	if hint_alpha > 0.01:
		_draw_hint(pos - at[1] * HINT_GAP, hint_alpha * (0.85 + 0.15 * sin(t * 4.0)))


## La touche de la carte (ou le bouton de la manette) et, à sa gauche, une petite carte pliée.
func _draw_hint(c: Vector2, a: float) -> void:
	var pad := Settings.pad_active()
	var label := Controls.action_label("toggle_map", true)
	var kw := 34.0 if pad else Glyphs.key_width(label)
	var total := 26.0 + 8.0 + kw
	# Le glyphe reste entier à l'écran.
	c.x = clampf(c.x, total / 2.0 + 8.0, size.x - total / 2.0 - 8.0)
	c.y = clampf(c.y, 24.0, size.y - 24.0)
	c.y += 2.5 * sin(t * 3.2)
	var map_c := Vector2(c.x - total / 2.0 + 13.0, c.y)
	draw_map_icon(self, map_c, a)
	var key_c := Vector2(c.x + total / 2.0 - kw / 2.0, c.y)
	if pad:
		PadGlyphs.draw_row(self, key_c, [Settings.pad_code("toggle_map")], a, 30.0)
	else:
		Glyphs.draw_key(self, key_c, label, a)


## Une carte pliée en trois volets, un trajet en pointillés et la feuille d'or au bout.
static func draw_map_icon(ci: CanvasItem, c: Vector2, a: float) -> void:
	var w := 26.0
	var h := 22.0
	var x0 := c.x - w / 2.0
	var y0 := c.y - h / 2.0
	var paper := Color(UiTheme.PAPER_DARK, 0.92 * a)
	var line := Color(UiTheme.GOLD, 0.95 * a)
	# Trois volets en accordéon : le volet du milieu est plus bas d'un cheveu (le pli).
	var folds := [0.0, w / 3.0, 2.0 * w / 3.0, w]
	for i in 3:
		var dy := 2.0 if i == 1 else 0.0
		var quad := PackedVector2Array([Vector2(x0 + folds[i], y0 + dy), Vector2(x0 + folds[i + 1], y0 + 2.0 - dy),
			Vector2(x0 + folds[i + 1], y0 + h + 2.0 - dy), Vector2(x0 + folds[i], y0 + h + dy)])
		ci.draw_colored_polygon(PackedVector2Array([quad[0] + Vector2(0, 3), quad[1] + Vector2(0, 3), quad[2] + Vector2(0, 3), quad[3] + Vector2(0, 3)]), Color(0, 0, 0, 0.3 * a))
		ci.draw_colored_polygon(quad, paper)
		var outline := quad.duplicate()
		outline.append(quad[0])
		ci.draw_polyline(outline, line, 1.5, true)
	# Le trajet : trois tirets qui serpentent jusqu'au point d'or.
	var route := [Vector2(x0 + 4.0, y0 + h - 4.0), Vector2(x0 + 10.0, y0 + 10.0), Vector2(x0 + 17.0, y0 + 15.0), Vector2(x0 + 22.0, y0 + 6.0)]
	for i in 3:
		ci.draw_line(route[i], route[i].lerp(route[i + 1], 0.6), Color(Art.ec("seve", "clair"), 0.9 * a), 1.5, true)
	ci.draw_circle(route[3], 2.6, Color(UiTheme.GOLD, a))

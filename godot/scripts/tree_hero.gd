## Panneau « Héros » de l'Arbre de vie : le Porte-Graine tel que le build le fait, et ce que changerait le nœud survolé.
##
## Même place que Statistiques et Builds (en haut à droite, l'un ferme l'autre), ouvert par le bouton
## « Héros » de la barre. Un panneau, pas un écran : l'arbre reste utilisable derrière.
## - En grand, le héros actuel (vrai dessin de l'Esprit masqué, scripts/creature_art/heros/esprit.gd,
##   apparence de hero_look.gd : tenue selon les branches, arme selon l'attaque de base).
## - Au survol d'un nœud qu'on peut apprendre (ou d'un nœud du plan), le héros « avant → après » et ce qui
##   change en clair (palier de la tenue, branche qui s'y mêle, forme d'attaque, ornements de l'arme).
## - « Au fil des paliers » : la tenue du build à chacun des paliers (graine, anneaux 4, 8 et 12), les
##   paliers atteints en plein, les suivants en pointillé.
## Le dessin est fixe (pas d'animation) : il n'est refait qu'au changement d'apparence ou de survol.
extends PanelContainer

const UiTheme = preload("res://scripts/ui_theme.gd")
const HeroLook = preload("res://scripts/hero_look.gd")
const HeroBake = preload("res://scripts/hero_bake.gd")
const Esprit = preload("res://scripts/creature_art/heros/esprit.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")
const AttackScript = preload("res://scripts/attack.gd")
const SkillTree = preload("res://scripts/skill_tree.gd")

const DIM := Color(0.731, 0.683, 0.574)
const WIDTH := 372.0

## Écran de l'arbre (tree_ui.gd : hover) et outils (tree_panels.gd : planner, aperçu du chemin).
var ui
var panels
## Apparence actuelle et apparence après le nœud survolé ({} sans aperçu).
var now := {}
var next := {}
## Lignes « ce qui change » de l'aperçu (vide sans aperçu).
var lines: Array = []
var _sub: Label
var _stage: Control
var _change_box: VBoxContainer
var _steps: Control
var _sig := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -WIDTH - 16.0
	offset_right = -16.0
	offset_top = 104.0
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var title := Label.new()
	title.text = Loc.key("Héros")
	title.add_theme_font_override("font", UiTheme.font(true))
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", UiTheme.GOLD)
	box.add_child(title)
	_sub = _label(box, 14, DIM)
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.custom_minimum_size = Vector2(WIDTH - 24.0, 250.0)
	_stage.draw.connect(_draw_stage)
	box.add_child(_stage)
	_change_box = VBoxContainer.new()
	_change_box.add_theme_constant_override("separation", 2)
	box.add_child(_change_box)
	var steps_title := _label(box, 17, UiTheme.INK)
	steps_title.text = Loc.key("Au fil des paliers")
	_steps = Control.new()
	_steps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steps.custom_minimum_size = Vector2(WIDTH - 24.0, 128.0)
	_steps.draw.connect(_draw_steps)
	box.add_child(_steps)
	Game.tree_changed.connect(refresh)
	visibility_changed.connect(refresh)
	resized.connect(_fit)
	refresh()


func _label(parent: Node, size: int, col: Color) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(WIDTH - 24.0, 0)
	l.add_theme_font_size_override("font_size", UiTheme.legible(size))
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


func _process(_delta: float) -> void:
	if visible:
		refresh()


## Hauteur de la scène du héros selon la place sous la barre (petites fenêtres : plus petite).
func _fit() -> void:
	if _stage == null or not is_inside_tree():
		return
	var room := get_viewport_rect().size.y - offset_top - 16.0 - 330.0
	var h := clampf(room, 170.0, 250.0)
	if absf(_stage.custom_minimum_size.y - h) > 0.5:
		_stage.custom_minimum_size.y = h


## Nœuds que l'aperçu ajouterait : le chemin vers le nœud survolé (avec le plan en mode plan), ou tout
## le plan quand on survole un de ses nœuds. Vide : pas d'aperçu.
func _preview_add(id: int) -> Array:
	if id < 0 or panels == null or Game.tree == null or Game.allocated.has(id):
		return []
	var pv: Dictionary = panels._preview_for(id)
	if panels.planner.plan_has(id):
		return panels.planner.plan.duplicate()
	var path: Array = pv.get("path", [])
	if path.is_empty():
		return []
	return (panels.planner.plan if panels.plan_mode else []) + path


## Recalcule les apparences si l'arbre, le plan ou le survol ont changé, et redessine.
func refresh() -> void:
	if not is_inside_tree() or not visible or Game.tree == null:
		return
	var hover: int = ui.hover if ui != null else -1
	var plan_n: int = panels.planner.plan.size() if panels != null else 0
	var plan_on: bool = panels.plan_mode if panels != null else false
	var sig := "%d/%d/%d/%s/%d" % [hover, Game.allocated.size(), plan_n, plan_on, Game.active_build if "active_build" in Game else 0]
	if sig == _sig:
		return
	_sig = sig
	_fit()
	now = HeroLook.current()
	next = {}
	var add := _preview_add(hover)
	if not add.is_empty():
		var sim: Dictionary = panels.planner.simulate(add)
		var owned: Array = Game.allocated.keys() + add
		next = HeroLook.compute(Game.tree.nodes, owned, sim["attack"])
	lines = changes(now, next) if not next.is_empty() else []
	_sub.text = describe(now)
	for c in _change_box.get_children():
		_change_box.remove_child(c)
		c.queue_free()
	if next.is_empty():
		_label(_change_box, 14, DIM).text = Loc.key("Survole un nœud pour voir ce qu'il changerait.")
	else:
		_label(_change_box, 17, UiTheme.INK).text = Loc.key("Ce que changerait le nœud")
		var shown: Array = lines if not lines.is_empty() else [Loc.t("Rien ne se voit : ce nœud agit sur les statistiques.")]
		for s in shown:
			_label(_change_box, 15, UiTheme.INK if not lines.is_empty() else DIM).text = "• " + s
	_stage.queue_redraw()
	_steps.queue_redraw()


# --- Textes ---

static func palier(look: Dictionary) -> int:
	var e := float(look.get("evol", 0.0))
	var p := 0
	for i in HeroLook.EVOL.size():
		if e >= HeroLook.EVOL[i] - 0.001:
			p = i
	return p


static func _branch_name(id: String) -> String:
	for b in SkillTree.BRANCHES:
		if str(b.get("id", "")) == id:
			return Loc.data(str(b.get("name", id)))
	return id


## Branches de la tenue, de la plus forte à la plus faible.
static func branches_of(look: Dictionary) -> Array:
	var v: Dictionary = look.get("voie", {})
	var ks: Array = v.keys()
	ks.sort_custom(func(a, b): return v[a] > v[b] or (v[a] == v[b] and str(a) < str(b)))
	return ks


static func _mod_name(m: String) -> String:
	return Loc.data(str(AttackScript.mods().get(m, {}).get("name", m)))


## Une ligne : branches de la tenue, palier, arme et ornements.
static func describe(look: Dictionary) -> String:
	var bs := branches_of(look)
	var names: Array = []
	for b in bs.slice(0, 2):
		names.append(_branch_name(b))
	var who: String = " + ".join(names) if not names.is_empty() else Loc.t("Sans branche")
	var p := palier(look)
	var lvl: String = Loc.t("sans palier") if p == 0 else Loc.t("palier %d") % p
	var arme := AttackScript._form_name(str(look.get("forme", "")))
	var mods: Array = []
	for m in look.get("mods", []):
		mods.append(_mod_name(m).to_lower())
	if not mods.is_empty():
		arme += " (" + ", ".join(mods) + ")"
	return "%s · %s · %s" % [who, lvl, arme]


## Ce qui change à l'œil entre deux apparences (tenue puis arme), en phrases courtes.
static func changes(before: Dictionary, after: Dictionary) -> Array:
	var out: Array = []
	var pa := palier(before)
	var pb := palier(after)
	if pb > pa:
		out.append(Loc.t("Tenue : palier %d atteint, elle se renforce") % pb)
	elif pb < pa:
		out.append(Loc.t("Tenue : retour au palier %d") % pb)
	var ba := branches_of(before)
	var bb := branches_of(after)
	if not bb.is_empty() and (ba.is_empty() or ba[0] != bb[0]):
		out.append(Loc.t("Tenue : la branche %s domine") % _branch_name(bb[0]))
	for b in bb:
		if not b in ba and b != bb[0]:
			out.append(Loc.t("Tenue : %s s'y mêle") % _branch_name(b))
	for b in ba:
		if not b in bb:
			out.append(Loc.t("Tenue : %s s'efface") % _branch_name(b))
	var fa := str(before.get("forme", ""))
	var fb := str(after.get("forme", ""))
	if fa != fb:
		out.append(Loc.t("Arme : %s → %s") % [AttackScript._form_name(fa), AttackScript._form_name(fb)])
	var ma: Array = before.get("mods", [])
	var mb: Array = after.get("mods", [])
	for m in mb:
		if not m in ma:
			out.append(Loc.t("Arme : + %s") % _mod_name(m).to_lower())
	for m in ma:
		if not m in mb:
			out.append(Loc.t("Arme : − %s") % _mod_name(m).to_lower())
	return out


# --- Dessin ---

## Le héros, pieds en feet ; k : échelle par rapport au jeu (rayon 14). Sans rendu : rien.
static func draw_hero(ci: CanvasItem, feet: Vector2, k: float, look: Dictionary) -> void:
	if DisplayServer.get_name() == "headless" or look.is_empty():
		return
	var o := look.duplicate()
	o["t"] = 0.6
	o["look"] = 0.0
	o["vol"] = false
	Esprit.draw(ci, feet, HeroBake.h_for(float(look.get("evol", 0.0))) * k, o)
	Ink.flash = 0.0
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_stage() -> void:
	var s := _stage.size
	var r := Rect2(Vector2.ZERO, s)
	_stage.draw_rect(r, Color(Art.c("papier_sombre"), 0.7))
	_stage.draw_rect(r, Color(UiTheme.GOLD, 0.35), false, 1.0)
	var font := UiTheme.font()
	var fs := UiTheme.legible(14)
	var base := s.y - fs - 26.0
	if next.is_empty():
		draw_hero(_stage, Vector2(s.x * 0.5, base), s.y / 80.0, now)
		return
	var k := s.y / 108.0
	draw_hero(_stage, Vector2(s.x * 0.25, base), k, now)
	draw_hero(_stage, Vector2(s.x * 0.75, base), k, next)
	_arrow(_stage, Vector2(s.x * 0.44, s.y * 0.5), Vector2(s.x * 0.56, s.y * 0.5))
	_stage.draw_string(font, Vector2(0, s.y - 8.0), Loc.t("Maintenant"), HORIZONTAL_ALIGNMENT_CENTER, s.x * 0.5, fs, DIM)
	_stage.draw_string(font, Vector2(s.x * 0.5, s.y - 8.0), Loc.t("Avec ce nœud"), HORIZONTAL_ALIGNMENT_CENTER, s.x * 0.5, fs, UiTheme.GOLD)


static func _arrow(ci: CanvasItem, a: Vector2, c: Vector2) -> void:
	var col := Color(UiTheme.GOLD, 0.9)
	var mid := (a + c) * 0.5 + Vector2(0, -8)
	var pts := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		pts.append(a.lerp(mid, t).lerp(mid.lerp(c, t), t))
	ci.draw_polyline(pts, col, 2.0, true)
	var d := (c - pts[10]).normalized()
	ci.draw_colored_polygon(PackedVector2Array([c, c - d * 10 + d.orthogonal() * 5, c - d * 10 - d.orthogonal() * 5]), col)


func _draw_steps() -> void:
	var s := _steps.size
	var n: int = HeroLook.EVOL.size()
	var gap := 6.0
	var cw := (s.x - gap * (n - 1)) / n
	var font := UiTheme.font()
	var fs := UiTheme.legible(13)
	var reached := palier(now)
	var target := palier(next) if not next.is_empty() else reached
	for i in n:
		var c := Rect2(Vector2(i * (cw + gap), 0), Vector2(cw, s.y))
		_steps.draw_rect(c, Color(Art.c("papier_sombre"), 0.6))
		var look := now.duplicate()
		look["evol"] = HeroLook.EVOL[i]
		if i > reached and i <= target:
			look = next.duplicate()
			look["evol"] = HeroLook.EVOL[i]
		draw_hero(_steps, c.position + Vector2(cw * 0.5, s.y - fs - 16.0), (s.y - fs) / 82.0, look)
		var col := DIM
		if i > target:
			_steps.draw_rect(c.grow(-1), Color(UiTheme.PAPER, 0.55))
			_dashed(_steps, c, Color(UiTheme.GOLD, 0.4))
		elif i > reached:
			_steps.draw_rect(c, Color(UiTheme.GOLD, 0.85), false, 1.0)
			col = UiTheme.GOLD
		else:
			_steps.draw_rect(c, Color(UiTheme.GOLD, 0.4), false, 1.0)
		_steps.draw_string(font, c.position + Vector2(0, s.y - 6.0), stage_name(i), HORIZONTAL_ALIGNMENT_CENTER, cw, fs, col)


## Nom d'un palier : la graine, puis l'anneau de son nœud clé.
static func stage_name(i: int) -> String:
	if i == 0:
		return Loc.t("Graine")
	return Loc.t("Anneau %d") % HeroLook.PALIERS[i - 1]


static func _dashed(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		ci.draw_dashed_line(pts[i], pts[i + 1], col, 1.0, 5.0)

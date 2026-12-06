## Carte du monde (touche M), dessinée par le code : terre ravivée, le secteur de chaque région (Ronce, Spore,
## Vent…), sanctuaires, autels et secrets trouvés, Cœur et arène de chaque région, position du joueur et objectif ;
## trouvailles (curiosite.gd : vues en signe creux, résolues en plein) et masques d'avant ramassés ; le boss d'une
## région vaincu, ce qui y reste à trouver (sanctuaires, autels, secret, trouvailles, masques) paraît, cerclé de
## pointillés. Sous terre, la même carte montre l'étage où l'on est (_draw_etage).
## La légende et l'avancement de chaque région sont lus dans data/regions/<id>.json et les drapeaux de la partie :
## une région ajoutée par ses fichiers apparaît d'elle-même. Le jeu est en pause tant qu'elle est ouverte
## (voir quest_ui.gd).
extends Control

const UiTheme = preload("res://scripts/ui_theme.gd")
const Regions = preload("res://scripts/regions.gd")
const Demo = preload("res://scripts/demo.gd")
const Content = preload("res://scripts/content.gd")
const RegionUi = preload("res://scripts/region_ui.gd")
const WorldEdge = preload("res://scripts/world_edge.gd")

const TEX_SIZE := 160
## Couleurs des lieux à trouver : sanctuaire, autel, secret (l'or du butin, comme sa lueur dans la cendre).
const SANCTUARY_COLOR := Color("9ad7ff")
const ALTAR_COLOR := Color("f2d06b")
var SECRET_COLOR: Color = Art.c("butin")
## Trouvailles (curiosite.gd) : crosse de fougère verte ; masques d'avant (groupe « masque ») : ivoire.
var CURIO_COLOR: Color = Art.c("accent")
var MASK_COLOR: Color = Art.c("joueur")
const MASK_GROUP := "masque"
const DEAD := Color(0.17, 0.16, 0.18)
const ALIVE := Color(0.33, 0.6, 0.27)

var main
var _view: Control
var _panel: PanelContainer
var _legend: VBoxContainer
var t := 0.0
## Régions purifiées depuis la dernière ouverture de la carte (quest_ui, célébration) : à l'ouverture,
## leur secteur reverdit et leur sceau se brise sous les yeux du joueur (REVEAL_TIME secondes).
var pending_reveal: Array = []
## Animations en cours : région -> instant (t) où elle a commencé.
var _reveal: Dictionary = {}
const REVEAL_TIME := 3.2


## Un signe de la légende, avec la même forme que sur la carte.
class Glyph extends Control:
	var kind := ""
	var color := Color.WHITE
	var filled := true
	var painter

	func _init() -> void:
		custom_minimum_size = Vector2(22, 22)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		painter.draw_glyph(self, kind, size / 2.0, color, filled, 1.0)


## La carte elle-même : se découpe aux bords du cadre pour que la région de Ronce, qui déborde
## du monde, ne sorte pas du dessin.
class MapView extends Control:
	var owner_map

	func _draw() -> void:
		owner_map.draw_map(self)


## Le bord du monde (world_edge.gd) dans la marge du cadre : dessiné une fois à l'ouverture, sous la carte.
class EdgeView extends Control:
	var owner_map

	func _draw() -> void:
		owner_map.draw_edge(self)


var _edge_view: Control
var _tex: ImageTexture


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.make()
	visible = false
	Music.muffle_while_open(self, "carte")
	mouse_filter = Control.MOUSE_FILTER_STOP
	_edge_view = EdgeView.new()
	_edge_view.owner_map = self
	_edge_view.clip_contents = true
	_edge_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_edge_view)
	_view = MapView.new()
	_view.owner_map = self
	_view.clip_contents = true
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(290, 0)
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_panel.add_child(v)
	# Jalon 11 : plus de texte d'objectif sur la carte ; le prochain lieu y est marqué par sa feuille.
	_label(v, Loc.key("LÉGENDE"), 14, UiTheme.SOFT)
	_legend = VBoxContainer.new()
	# Serré (jalon 14.5 : une entrée de plus, « Arène ouverte ») pour tenir en 1280x720, même en pseudo-langue.
	_legend.add_theme_constant_override("separation", 1)
	v.add_child(_legend)
	_label(v, Loc.key("M ou Échap : fermer"), 14, Color(0.606, 0.567, 0.476))
	resized.connect(_layout)


## La légende : un signe par région (avec son avancement), puis les signes communs. Reconstruite à chaque
## ouverture, car l'avancement change.
func _build_legend() -> void:
	for c in _legend.get_children():
		_legend.remove_child(c)
		c.queue_free()
	if _etage() > 0:
		_build_etage_legend(_etage())
		return
	_legend_row(["land", Color("5c9a45"), Loc.t("Terre ravivée"), ""])
	for reg in Regions.ids():
		var sub := RegionUi.summary(reg)
		var st := RegionUi.state(reg)
		_legend_row(["region", RegionUi.tint(reg), RegionUi.full_name(reg), sub + ("  ·  " + st if st != "" and sub != "" else st)])
	for e in [
		["seed", UiTheme.GOLD, Loc.t("La graine"), ""],
		["breach", _breach_color(), Loc.t(RegionUi.UNDER_SEED_NAME), RegionUi.finale_summary()],
		["sanctuary", SANCTUARY_COLOR, Loc.t("Sanctuaire"), ""],
		["altar", ALTAR_COLOR, Loc.t("Autel découvert"), ""],
		["heart", Color("c84b44"), Loc.t("Cœur de flétrissure"), Loc.t("trois par région")],
		["seal", Color("e0675e"), Loc.t("Arène du boss"), Loc.t("scellée tant qu'un Cœur vit")],
		["arena_open", Color("e0675e"), Loc.t("Arène ouverte"), ""],
		["player", Color.WHITE, Loc.t("Toi"), ""],
	]:
		_legend_row(e)
		# Secrets et lieux restants : seulement quand la carte en montre (un secret trouvé, un boss vaincu),
		# pour garder la légende courte au début.
		if e[0] == "altar":
			_found_rows(0)


## Lignes de la légende pour ce qui se trouve en plus (secrets, trouvailles, masques) et ce qui reste :
## seulement les signes que la carte montre (étage 0 : la surface), pour garder la légende courte.
func _found_rows(etage: int) -> void:
	var shown := shown_kinds(etage)
	for e in [["secret", SECRET_COLOR, Loc.t("Secret trouvé")], ["curio", CURIO_COLOR, Loc.t("Trouvaille")], ["mask", MASK_COLOR, Loc.t("Masque d'avant")]]:
		if shown.has(e[0]):
			_legend_row([e[0], e[1], e[2], ""])
	if shown.has("remaining"):
		_legend_row(["remaining" if etage == 0 else "remaining_curio", ALTAR_COLOR if etage == 0 else CURIO_COLOR, Loc.t("Reste à trouver"), ""])


## Signes que la carte montre à cet étage (0 : la surface) parmi « secret », « curio », « mask » et
## « remaining » (un lieu restant, cerclé de pointillés).
func shown_kinds(etage: int) -> Dictionary:
	var out := {}
	if main == null:
		return out
	for e in _spot_kinds():
		if e[1] == "sanctuary" or e[1] == "altar":
			if etage == 0 and not out.has("remaining"):
				for n in main.get_tree().get_nodes_in_group(e[0]):
					if _spot_state(n, e, etage) == 2:
						out["remaining"] = true
						break
			continue
		for n in main.get_tree().get_nodes_in_group(e[0]):
			var st := _spot_state(n, e, etage)
			if st > 0:
				out[e[1]] = true
			if st == 2:
				out["remaining"] = true
	return out


func _legend_row(e: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var holder := HBoxContainer.new()
	var g := Glyph.new()
	g.kind = e[0]
	g.color = e[1]
	g.painter = self
	holder.add_child(g)
	row.add_child(holder)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	_label(col, e[2], 15, Color(0.899, 0.84, 0.706))
	if str(e[3]) != "":
		var sub := _label(col, e[3], 14, Color(0.671, 0.627, 0.526))
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.custom_minimum_size.x = 215.0
	_legend.add_child(row)


func _label(parent: Node, text: String, size_px: int, color: Color, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", UiTheme.fs(size_px))
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", UiTheme.font(true))
	parent.add_child(l)
	return l


## Le cadre carré de la carte : à gauche, sous le titre, et la colonne de droite pour le reste.
func _layout() -> void:
	var side := minf(size.y - 130.0, size.x - 400.0)
	_view.position = Vector2(40, 90)
	_view.size = Vector2(side, side)
	_edge_view.position = _view.position
	_edge_view.size = _view.size
	_edge_view.queue_redraw()
	_panel.reset_size()
	# Le panneau (objectif et légende) descend jusqu'au bas de l'écran au plus : s'il est plus haut
	# que la place sous le titre, il remonte.
	_panel.position = Vector2(size.x - _panel.size.x - 40.0, clampf(size.y - _panel.size.y - 12.0, 12.0, 90.0))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.03, 0.94))
	UiAudit.draw_text(self, "carte", UiTheme.font(true), Vector2(40, 66), Loc.t("Carte"), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UiTheme.GOLD)


func open() -> void:
	_reveal = {}
	for reg in pending_reveal:
		_reveal[reg] = t + 0.35
	pending_reveal = []
	_build_legend()
	_layout()
	if _etage() == 0:
		_rebuild_texture()
	_refresh_goal()
	if not visible:
		Sfx.play("carte_ouvre")
	visible = true
	queue_redraw()


func close() -> void:
	if visible:
		Sfx.play("carte_ferme")
	visible = false


func _refresh_goal() -> void:
	_layout()


func _process(delta: float) -> void:
	if not visible:
		return
	t += delta
	# La terre se ravive même si le jeu est en pause (vague en cours) : on redessine à un rythme calme.
	_view.queue_redraw()


## Carte de la vie du sol : une image ré-échantillonnée à l'ouverture.
func _rebuild_texture() -> void:
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGB8)
	var half: float = main.world_half
	for y in TEX_SIZE:
		for x in TEX_SIZE:
			var p := Vector2((x + 0.5) / TEX_SIZE * 2.0 - 1.0, (y + 0.5) / TEX_SIZE * 2.0 - 1.0) * half
			var life: float = main.ground.life_at(p)
			var grain := 0.012 * sin(float(x) * 1.7 + float(y) * 2.3)
			img.set_pixel(x, y, DEAD.lerp(ALIVE, clampf(life * 1.15, 0.0, 1.0)) + Color(grain, grain, grain, 0.0))
	_tex = ImageTexture.create_from_image(img)


## Place du monde carré (± world_half) dans le cadre : au centre, la marge autour montre le bord du monde.
func world_rect(view_size: Vector2) -> Rect2:
	var side := view_size.x / (1.0 + 2.0 * WorldEdge.MAP_MARGIN)
	return Rect2((view_size - Vector2(side, side)) * 0.5, Vector2(side, side))


## Passage du monde au cadre : le monde carré (± world_half) remplit le carré central du cadre.
func to_map(p: Vector2, view_size: Vector2) -> Vector2:
	var half: float = main.world_half
	var r := world_rect(view_size)
	return r.position + (p / half * 0.5 + Vector2(0.5, 0.5)) * r.size


func draw_edge(v: Control) -> void:
	# Sous terre, pas de bord du monde : la terre de l'étage remplit le cadre (_draw_etage).
	if _etage() > 0:
		return
	WorldEdge.draw_map_frame(v, Rect2(Vector2.ZERO, v.size), world_rect(v.size))


func draw_map(v: Control) -> void:
	if main == null or not is_instance_valid(main):
		return
	if _etage() > 0:
		UiAudit.begin("carte")
		UiAudit.text("carte", Rect2(Vector2(40, 36), Vector2(70, 36)), Loc.t("Carte"), "titre")
		_draw_etage(v, _etage())
		UiAudit.scan_controls("carte", self)
		return
	if _tex == null:
		return
	UiAudit.begin("carte")
	UiAudit.text("carte", Rect2(Vector2(40, 36), Vector2(70, 36)), Loc.t("Carte"), "titre")
	var s := v.size
	var font := UiTheme.font(true)
	var wr := world_rect(s)
	v.draw_texture_rect(_tex, wr, false)
	# Chaque région : un secteur teinté, borné par ses deux bords et le cercle intérieur.
	_name_rects.clear()
	for reg in Regions.ids():
		_draw_region(v, reg, s, font)
	if Demo.active():
		_draw_demo_wall(v, s)

	# La graine.
	var seed_at := to_map(Vector2.ZERO, s)
	draw_glyph(v, "seed", seed_at, UiTheme.GOLD, true, 1.0)
	_seed_label(v, font, seed_at, Loc.t("Graine"))
	# La brèche à son pied (la finale) : un anneau qui s'allume quand toutes les régions sont purifiées.
	# Ouverte (jalon 14.5) : elle bat en braise et son sceau brisé s'écarte, plus grand que la graine.
	var finale_open := bool(Game.flags.get("finale_ouverte", false)) and not bool(Game.flags.get("finale_vaincue", false))
	if finale_open:
		draw_embers(v, seed_at, t, 1.5)
		draw_seal(v, seed_at, _breach_color(), 0.55, 1.45)
	draw_glyph(v, "breach", seed_at, _breach_color(), true, 1.0)
	if finale_open:
		_text(v, font, seed_at + Vector2(14, 36), Loc.t("Brèche"), Color(_breach_color(), 0.95))

	# Sanctuaires, autels et secrets du monde (groupes « sanctuaire », « autel » et « secret ») : ce qui
	# est trouvé est plein. Une fois le boss d'une région vaincu, ce qui y reste à trouver (pour qui veut
	# tout raviver) paraît aussi : un signe creux dans un cercle d'encre en pointillés.
	# Les trouvailles (vues : signe creux ; résolues : plein) et les masques d'avant (ramassés) aussi.
	_draw_spots(v, 0, func(p): return to_map(p, s))

	# Les Cœurs et l'arène de chaque région : l'arène est scellée tant qu'un Cœur vit, ouverte ensuite,
	# et son sceau brisé une fois le boss vaincu.
	for reg in main.arenas:
		# Démo : les régions fermées n'ont ni Cœurs ni arène sur la carte, seulement la ronce.
		if not Demo.region_open(reg):
			continue
		var list: Array = main.region_hearts.get(reg, [main.hearts[reg]]) if "region_hearts" in main else [main.hearts[reg]]
		for heart in list:
			var hc := to_map(heart.center, s)
			draw_glyph(v, "heart", hc, Color("7fd36b") if heart.flag_set() else Color("c84b44"), true, 0.8 if not heart.great else 1.0)
		var arena = main.arenas[reg]
		var beaten := bool(Game.flags.get(arena.flag, false))
		var open_ := bool(Game.flags.get(Regions.heart_flag(reg), false))
		var ac := to_map(arena.center, s)
		var rk := _reveal_k(reg)
		if beaten and rk < 1.0:
			# Le sceau se brise pendant l'animation de la région qui reverdit.
			draw_seal(v, ac, RegionUi.tint(reg).lightened(0.15), rk)
		elif beaten:
			draw_glyph(v, "arena", ac, Color("7fd36b"), true, 1.0)
			draw_seal(v, ac, Color("7fd36b"), 1.0)
		elif open_:
			# Boss ouvert (jalon 14.5) : l'arène bat en braise, on voit d'un coup d'œil où aller.
			draw_embers(v, ac, t, 1.0)
			draw_glyph(v, "arena", ac, RegionUi.tint(reg).lightened(0.15), true, 1.0)
		else:
			draw_seal(v, ac, RegionUi.tint(reg).lightened(0.15), 0.0)
		# À gauche de l'icône ; un nom plus long (autre langue) recule pour ne pas la recouvrir.
		var arena_label := Loc.t("Arène")
		var arena_w := font.get_string_size(arena_label, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_PX).x
		_text(v, font, ac + Vector2(minf(-70.0, -16.0 - arena_w), 4), arena_label, UiTheme.INK)
		var n := Regions.hearts_done(reg, Game.flags)
		var total := Demo.hearts_needed(reg)
		n = mini(n, total)
		var label := Loc.t("Cœurs %d / %d") % [n, total] if total > 1 else Loc.t("Cœur")
		var gc := to_map(main.hearts[reg].center, s)
		_text(v, font, gc + Vector2(-60, 26), label, UiTheme.INK)

	# Objectif : un anneau qui bat autour de la cible.
	var goal = Objectives.target_pos(Objectives.followed())
	if goal != null:
		var gc := to_map(goal, s)
		# Le trajet du joueur à l'objectif, en pointillés : il passe d'une région à l'autre.
		var from := to_map(main.map_position(main.player.position), s)
		var dash := 9.0
		var span := from.distance_to(gc)
		var dir := (gc - from).normalized()
		var k := fmod(t * 24.0, dash * 2.0)
		while k < span - 14.0:
			var a := from + dir * maxf(k, 14.0)
			var b := from + dir * minf(k + dash, span - 14.0)
			if k + dash > 14.0:
				v.draw_line(a, b, Color(UiTheme.GOLD, 0.45), 2.0)
			k += dash * 2.0
		var pulse := 0.5 + 0.5 * sin(t * 4.0)
		v.draw_arc(gc, 13.0 + 4.0 * pulse, 0.0, TAU, 28, Color(UiTheme.GOLD, 0.9 - 0.4 * pulse), 2.0)

	# Le joueur, tourné vers sa visée.
	draw_glyph(v, "player", to_map(main.map_position(main.player.position), s), Color.WHITE, true, 1.0, main.player.aim.angle())
	v.draw_rect(wr, Color(UiTheme.GOLD, 0.5), false, 2.0)
	UiAudit.scan_controls("carte", self)


## Secteur d'une région sur la carte, et son nom (« map_name » de data/regions/<id>.json).
func _draw_region(v: Control, reg: String, s: Vector2, font: Font) -> void:
	var tint: Color = Game.tree.branch_color(Content.tree().get("branches", []).find(Regions.branch_of(reg)))
	var a := Regions.angle_of(reg)
	var h := Regions.half_width()
	var far: float = main.world_half * 2.0
	var pts := PackedVector2Array()
	for i in 13:
		pts.append(to_map(Vector2.from_angle(a - h + 2.0 * h * i / 12.0) * Regions.INNER, s))
	for i in 13:
		pts.append(to_map(Vector2.from_angle(a + h - 2.0 * h * i / 12.0) * far, s))
	# Le secteur est rogné au carré du monde (la marge du cadre montre le bord, pas la région).
	var wr := world_rect(s)
	var square := PackedVector2Array([wr.position, Vector2(wr.end.x, wr.position.y), wr.end, Vector2(wr.position.x, wr.end.y)])
	for poly in Geometry2D.intersect_polygons(pts, square):
		v.draw_colored_polygon(poly, Color(tint, 0.13))
	if not Demo.region_open(reg):
		_draw_closed(v, reg, s, font, pts, square, tint)
		return
	# Région purifiée : un voile vert ; à l'ouverture qui suit sa purification, il avance de la graine
	# vers le bord du monde (la région reverdit sous les yeux du joueur).
	if bool(Game.flags.get(Regions.boss_flag(reg), false)):
		var k := _reveal_k(reg)
		var reach_ := lerpf(Regions.INNER, far, Anim.ease_out(k))
		var green := PackedVector2Array()
		for i in 13:
			green.append(to_map(Vector2.from_angle(a - h + 2.0 * h * i / 12.0) * Regions.INNER, s))
		for i in 13:
			green.append(to_map(Vector2.from_angle(a + h - 2.0 * h * i / 12.0) * reach_, s))
		for poly in Geometry2D.intersect_polygons(green, square):
			v.draw_colored_polygon(poly, Color(ALIVE.lightened(0.2), 0.16 + 0.2 * (1.0 - k) * float(k > 0.0)))
		if k < 1.0 and k > 0.0:
			var front := PackedVector2Array()
			for i in 25:
				var d := Vector2.from_angle(a - h + 2.0 * h * i / 24.0)
				front.append(to_map(d * minf(reach_, Regions.reach(d.angle())), s))
			v.draw_polyline(front, Color(Color("b8f09a"), 0.9 * (1.0 - k)), 3.0)
	var edge1 := PackedVector2Array([to_map(Vector2.from_angle(a - h) * Regions.INNER, s), to_map(Vector2.from_angle(a - h) * Regions.reach(a - h), s)])
	var edge2 := PackedVector2Array([to_map(Vector2.from_angle(a + h) * Regions.INNER, s), to_map(Vector2.from_angle(a + h) * Regions.reach(a + h), s)])
	v.draw_polyline(edge1, Color(tint, 0.55), 1.5)
	v.draw_polyline(edge2, Color(tint, 0.55), 1.5)
	var arc := PackedVector2Array()
	for i in 25:
		arc.append(to_map(Vector2.from_angle(a - h + 2.0 * h * i / 24.0) * Regions.INNER, s))
	v.draw_polyline(arc, Color(tint, 0.55), 1.5)
	# Nom de la région, vers le milieu du secteur.
	var label := RegionUi.short_name(reg)
	var name_at := to_map(Vector2.from_angle(a) * 1000.0, s)
	var name_w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, 15).x
	_name_rects.append(Rect2(name_at + Vector2(-name_w / 2.0, -font.get_ascent(15)), Vector2(name_w, font.get_height(15))))
	UiAudit.draw_text(v, "carte", font, name_at + Vector2(-name_w / 2.0, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(tint.lightened(0.25), 0.95), v.get_global_transform())
	# Région complète (tout y est trouvé) : un trait d'or sous son nom, fin comme un trait de plume.
	if RegionUi.complete(reg):
		var y := name_at.y + 5.0
		var x0 := name_at.x - name_w / 2.0
		var x1 := name_at.x + name_w / 2.0
		v.draw_line(Vector2(x0, y), Vector2(x1, y), Color(0.0464, 0.0433, 0.0364, 0.8), 3.0)
		v.draw_line(Vector2(x0, y), Vector2(x1, y), Color(UiTheme.GOLD, 0.9), 1.2)
		v.draw_circle(Vector2(x0 - 3.0, y), 1.8, UiTheme.GOLD)
		v.draw_circle(Vector2(x1 + 3.0, y), 1.8, UiTheme.GOLD)


## « Graine » : à droite de l'icône ; si ce texte (plus long dans une autre langue) recouvre le nom d'une région,
## au-dessus, puis en dessous, centré.
func _seed_label(v: Control, font: Font, seed_at: Vector2, label: String) -> void:
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_PX).x
	var h := font.get_height(TEXT_PX)
	var asc := font.get_ascent(TEXT_PX)
	var spots := [Vector2(14, 5), Vector2(-w / 2.0, -22), Vector2(-w / 2.0, 34)]
	var pos: Vector2 = seed_at + spots[0]
	for sp in spots:
		var r := Rect2(seed_at + sp + Vector2(0, -asc), Vector2(w, h))
		var clear := true
		for nr in _name_rects:
			if r.intersects(nr):
				clear = false
		if clear:
			pos = seed_at + sp
			break
	_text(v, font, pos, label, Color(UiTheme.GOLD, 0.9))


## Démo : région fermée, voilée de sombre et bordée de ronce (demo_wall.gd) ; son nom reste, éteint.
func _draw_closed(v: Control, reg: String, s: Vector2, font: Font, pts: PackedVector2Array, square: PackedVector2Array, tint: Color) -> void:
	for poly in Geometry2D.intersect_polygons(pts, square):
		v.draw_colored_polygon(poly, Color(0.035, 0.02, 0.025, 0.62))
	var a := Regions.angle_of(reg)
	var label := str(Regions.def(reg).get("map_name", reg.capitalize()))
	var name_at := to_map(Vector2.from_angle(a) * 1000.0, s)
	var name_w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, 15).x
	UiAudit.draw_text(v, "carte", font, name_at + Vector2(-name_w / 2.0, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(tint.lightened(0.1), 0.55), v.get_global_transform())


## Démo : la ronce qui ferme les autres régions (demo.gd › wall_pieces), une fois pour toute la carte.
func _draw_demo_wall(v: Control, s: Vector2) -> void:
	for piece in Demo.wall_pieces():
		var line := PackedVector2Array()
		var len := Demo.piece_length(piece)
		var n := maxi(2, int(len / 120.0))
		for i in n + 1:
			line.append(to_map(Demo.wall_at(piece, len * i / n, 30.0), s))
		v.draw_polyline(line, Color(0.06, 0.025, 0.03, 0.9), 6.0)
		v.draw_polyline(line, Color(0.55, 0.2, 0.2, 0.9), 2.5)
		for i in range(1, line.size() - 1, 2):
			var dir := (line[i + 1] - line[i - 1]).normalized()
			var nm := dir.orthogonal()
			v.draw_colored_polygon(PackedVector2Array([line[i] - dir * 2.5, line[i] + dir * 2.5, line[i] + nm * 6.0 + dir * 2.0]), Color(0.55, 0.2, 0.2, 0.9))


## Texte posé sur la carte, avec un liseré sombre pour rester lisible sur toutes les teintes.
var _name_rects: Array = []
const TEXT_PX := 15


func _text(v: Control, font: Font, pos: Vector2, s: String, color: Color) -> void:
	v.draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.8))
	UiAudit.draw_text(v, "carte", font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, color, v.get_global_transform())


## Étage de la descente où se tient le héros (etage_map.gd), 0 en surface (et dans le creux de la finale).
func _etage() -> int:
	if main == null or not is_instance_valid(main) or not main.has_method("in_etage") or not main.in_etage():
		return 0
	return int(main.etage_map.built)


## Les lieux à trouver : [groupe, signe, couleur, préfixe du drapeau, suffixe du drapeau « vu » ("" : aucun)].
func _spot_kinds() -> Array:
	return [
		["sanctuaire", "sanctuary", SANCTUARY_COLOR, "sanctuaire_", ""],
		["autel", "altar", ALTAR_COLOR, "autel_", ""],
		["secret", "secret", SECRET_COLOR, "secret_", ""],
		[Curiosite.GROUP, "curio", CURIO_COLOR, "curio_", "_vu"],
		[MASK_GROUP, "mask", MASK_COLOR, "masque_", ""],
	]


## Ce que la carte montre d'un lieu « n » de la sorte « e » à l'étage donné : 0 rien, 1 son signe (plein
## s'il est trouvé, creux s'il est seulement vu ou s'il s'agit d'un sanctuaire), 2 un lieu qui reste à
## trouver (creux, cerclé de pointillés) : la région purifiée, ou l'étage fait.
func _spot_state(n: Node, e: Array, etage: int) -> int:
	var at = n.get("etage")
	if (int(at) if at != null else 0) != etage:
		return 0
	if etage == 0 and not Demo.region_open(Regions.region_at(n.position)):
		return 0
	var id := str(n.get("id"))
	if bool(Game.flags.get(e[3] + id, false)):
		return 1
	if (remaining_shown(Regions.region_at(n.position)) if etage == 0 else Etages.done(etage)):
		return 2
	if e[4] != "" and bool(Game.flags.get(e[3] + id + e[4], false)):
		return 1
	return 1 if e[1] == "sanctuary" else 0


## Les lieux de l'étage (0 : la surface) sur la carte ; « to » passe d'une position du monde au cadre.
func _draw_spots(v: Control, etage: int, to: Callable) -> void:
	for e in _spot_kinds():
		for n in main.get_tree().get_nodes_in_group(e[0]):
			var st := _spot_state(n, e, etage)
			if st == 0:
				continue
			var at: Vector2 = to.call(n.position)
			if st == 2:
				draw_remaining(v, at, t, _reveal_k(Regions.region_at(n.position)) if etage == 0 else 1.0)
			draw_glyph(v, e[1], at, e[2], bool(Game.flags.get(e[3] + str(n.get("id")), false)), 1.0)


## Passage d'une position de l'étage monté au cadre : l'étage entier (etage_map.extent) le remplit.
func etage_to_map(p: Vector2, view_size: Vector2) -> Vector2:
	var m = main.etage_map
	return view_size * 0.5 + (p - m.ORIGIN) * (view_size.x * 0.5 / maxf(float(m.extent), 400.0))


## Sous terre, la carte montre l'étage où l'on est (jalon 15) : la terre, les chambres et leurs couloirs
## à l'encre, le puits de lumière au centre, la faille une fois ouverte, le sceau de chaque gardien (brisé
## quand il est vaincu), les trouvailles et masques de l'étage (restants cerclés une fois l'étage fait), le héros.
func _draw_etage(v: Control, n: int) -> void:
	var m = main.etage_map
	var s := v.size
	var font := UiTheme.font(true)
	var pal := str(m.palette)
	var k := s.x * 0.5 / maxf(float(m.extent), 400.0)
	var to := func(p): return etage_to_map(p, s)
	var ink := Art.etc(pal, "trait")
	var soil := Art.etc(pal, "sol")
	var glow := Art.etc(pal, "lueur")
	_name_rects.clear()
	v.draw_rect(Rect2(Vector2.ZERO, s), Art.etc(pal, "terre"))
	# Grain de la terre : quelques points fixes, pour que le fond ne soit pas un aplat.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1500 + n
	for i in 140:
		var q := Vector2(rng.randf() * s.x, rng.randf() * s.y)
		v.draw_circle(q, rng.randf_range(0.6, 1.8), Color(soil, 0.35))
	# Les galeries : un trait d'encre, puis la terre foulée par-dessus.
	for pass_ in 2:
		var col := ink if pass_ == 0 else soil
		var grow := 7.0 if pass_ == 0 else 0.0
		for co in m.corridors:
			var a: Vector2 = to.call(co["a"])
			var b: Vector2 = to.call(co["b"])
			v.draw_line(a, b, col, float(co["w"]) * k + grow)
			v.draw_circle(a, (float(co["w"]) * k + grow) * 0.5, col)
			v.draw_circle(b, (float(co["w"]) * k + grow) * 0.5, col)
		for rm in m.rooms:
			v.draw_circle(to.call(rm["pos"]), float(rm["r"]) * k + grow * 0.5, col)
	# Chaque chambre : un fil de la teinte de sa région et son nom.
	for rm in m.rooms:
		var reg := str(rm["region"])
		if rm["kind"] != "chambre" or reg == "" or not Regions.ids().has(reg):
			continue
		var c: Vector2 = to.call(rm["pos"])
		var r := float(rm["r"]) * k
		var tint := RegionUi.tint(reg)
		v.draw_arc(c, r - 4.0, 0.0, TAU, 48, Color(tint, 0.6), 2.0)
		var label := RegionUi.short_name(reg)
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_PX).x
		_text(v, font, c + Vector2(-w * 0.5, r - 12.0), label, Color(tint.lightened(0.3), 0.95))
	# Le puits de lumière (remonte à la surface) et la faille au nord (descend), une fois ouverte.
	var wc: Vector2 = to.call(m.ORIGIN)
	v.draw_circle(wc, float(m.SHAFT_RADIUS) * k * 1.6, Color(glow, 0.12))
	draw_glyph(v, "well", wc, glow, true, 1.0)
	if m.rift_open():
		var rc: Vector2 = to.call(m.rift_point())
		draw_embers(v, rc, t, 0.8)
		draw_glyph(v, "rift", rc, Color("e0675e"), true, 1.0)
	# Les gardiens : un sceau dans leur chambre, brisé et vert une fois vaincus.
	for a in m.arenas:
		if not is_instance_valid(a):
			continue
		var ac: Vector2 = to.call(a.room_pos)
		if bool(Game.flags.get(Etages.flag(n, a.guardian), false)):
			draw_glyph(v, "arena", ac, Color("7fd36b"), true, 1.0)
			draw_seal(v, ac, Color("7fd36b"), 1.0)
		else:
			draw_seal(v, ac, Color(str(a.cfg.get("couleur", "#e0675e"))).lightened(0.15), 0.0)
	_draw_spots(v, n, to)
	draw_glyph(v, "player", to.call(main.player.position), Color.WHITE, true, 1.0, main.player.aim.angle())
	v.draw_rect(Rect2(Vector2.ZERO, s), Color(UiTheme.GOLD, 0.5), false, 2.0)


const ROMAN := ["", "I", "II", "III"]


## La légende sous terre : l'étage et son avancement, puis ses signes.
func _build_etage_legend(n: int) -> void:
	var p := RegionUi.etage_progress(n)
	var parts: Array = []
	if p["gardiens"][1] > 0:
		parts.append((Loc.t("%d / %d gardien") if p["gardiens"][1] == 1 else Loc.t("%d / %d gardiens")) % p["gardiens"])
	if p["fait"]:
		parts.append_array(RegionUi.found_parts(p))
	var title := Loc.t("Le fond") if n >= Etages.FOND or n >= ROMAN.size() else Loc.t("Étage %s") % ROMAN[n]
	var pal := str(main.etage_map.palette)
	_legend_row(["etage", Art.etc(pal, "sol").lightened(0.25), title, " · ".join(parts)])
	_legend_row(["well", Art.etc(pal, "lueur"), Loc.t("Puits de lumière"), Loc.t("s'y tenir remonte à la surface")])
	if main.etage_map.rift_open():
		_legend_row(["rift", Color("e0675e"), Loc.t("Faille"), Loc.t("s'y tenir descend plus bas")])
	if p["gardiens"][1] > 0:
		_legend_row(["seal", Color("e0675e"), Loc.t("Gardien"), Loc.t("son sceau se brise quand il tombe")])
	_found_rows(n)
	_legend_row(["player", Color.WHITE, Loc.t("Toi"), ""])


## Avancée (0 à 1) de l'animation d'une région qui reverdit sur la carte ; 1 sans animation.
func _reveal_k(reg: String) -> float:
	if not _reveal.has(reg):
		return 1.0
	return clampf((t - float(_reveal[reg])) / REVEAL_TIME, 0.0, 1.0)


## Sceau d'une arène : un anneau à sept pointes, entier tant que les Cœurs vivent (k = 0) ; ses éclats
## s'écartent et s'éteignent à mesure qu'il se brise (k de 0 à 1).
static func draw_seal(ci: CanvasItem, c: Vector2, color: Color, k: float, scale := 1.0) -> void:
	var dark := Color(0.04, 0.05, 0.04, 0.9)
	var spread := 9.0 * k * k * scale
	var fade := 1.0 - 0.75 * k
	var r := 13.0 * scale
	for i in 7:
		var a0 := TAU * i / 7.0 - PI / 2.0
		var off := Vector2.from_angle(a0 + PI / 7.0) * spread
		ci.draw_arc(c + off, r, a0 + 0.06, a0 + TAU / 7.0 - 0.06, 6, Color(dark, dark.a * fade), 5.0)
		ci.draw_arc(c + off, r, a0 + 0.06, a0 + TAU / 7.0 - 0.06, 6, Color(color, fade), 2.5)
		var tip := c + off + Vector2.from_angle(a0) * r
		ci.draw_line(tip, tip + Vector2.from_angle(a0) * 5.0 * scale, Color(color, fade), 2.0)
	if scale != 1.0:
		return
	if k <= 0.0:
		# Le verrou au centre : scellée.
		ci.draw_rect(Rect2(c - Vector2(4, 2), Vector2(8, 7)), color)
		ci.draw_arc(c + Vector2(0, -2), 3.5, PI, TAU, 8, color, 1.8)
	elif k < 1.0:
		ci.draw_circle(c, 3.0 + 9.0 * k, Color(Color("d8ffc0"), 0.6 * (1.0 - k)))


## Braise d'un lieu ouvert (arène dont le boss attend, brèche de la finale) : un halo qui bat et
## quelques étincelles qui montent. « k » : taille ; « time » : horloge de la carte (0 : image fixe).
static func draw_embers(ci: CanvasItem, c: Vector2, time: float, k: float) -> void:
	var ember: Color = Art.bc("braise")
	var core: Color = Art.bc("braise_coeur")
	var pulse := 0.5 + 0.5 * sin(time * 3.4)
	ci.draw_circle(c, (17.0 + 6.0 * pulse) * k, Color(ember, 0.1 + 0.08 * pulse))
	ci.draw_circle(c, (13.0 + 3.0 * pulse) * k, Color(ember, 0.16 + 0.1 * pulse))
	ci.draw_arc(c, (18.0 + 7.0 * pulse) * k, 0.0, TAU, 32, Color(ember, 0.55 * (1.0 - pulse) + 0.2), 2.0)
	for i in 5:
		var f := fposmod(time * 0.6 + i * 0.2, 1.0)
		var x := (i - 2.0) * 5.0 * k + 2.0 * sin(time * 2.0 + i)
		ci.draw_circle(c + Vector2(x, -(8.0 + f * 18.0) * k), 1.6 * (1.0 - f) + 0.6, Color(core, 0.85 * sin(PI * f)))


## Couleur de la brèche sous la graine : éteinte tant qu'elle est scellée, rouge braise ouverte, verte vaincue.
## Les lieux qui restent à trouver dans une région paraissent quand son boss est vaincu.
static func remaining_shown(reg: String, flags: Dictionary = Game.flags) -> bool:
	return bool(flags.get(Regions.boss_flag(reg), false))


## Cercle d'encre en pointillés autour d'un lieu qui reste à trouver ; il respire doucement, et se trace
## pendant la reverdie de la région (k de 0 à 1).
static func draw_remaining(ci: CanvasItem, c: Vector2, time: float, k: float, radius := 15.0) -> void:
	if k <= 0.0:
		return
	var b := 0.5 + 0.5 * sin(time * TAU / Anim.DUREE["respiration"])
	var r := radius + 1.5 * b
	var n := 10
	var span := TAU * Anim.ease_out(k)
	for i in n:
		var a0 := TAU * i / n + time * 0.15
		var a1 := a0 + TAU / n * 0.55
		if TAU * i / n > span:
			break
		ci.draw_arc(c, r, a0, a1, 4, Color(0.0464, 0.0433, 0.0364, 0.8), 3.5)
		ci.draw_arc(c, r, a0, a1, 4, Color(UiTheme.INK, 0.55 + 0.3 * b), 1.5)


func _breach_color() -> Color:
	if bool(Game.flags.get("finale_vaincue", false)):
		return Color("7fd36b")
	if bool(Game.flags.get("finale_ouverte", false)):
		return Color("e0675e")
	return Color(0.599, 0.56, 0.47)


## Un signe de la carte (ou de la légende), centré sur « c ».
func draw_glyph(ci: CanvasItem, kind: String, c: Vector2, color: Color, filled: bool, k: float, angle := 0.0) -> void:
	var dark := Color(0.0464, 0.0433, 0.0364, 0.9)
	match kind:
		"land":
			ci.draw_rect(Rect2(c - Vector2(9, 7), Vector2(18, 14)), color)
		"region":
			ci.draw_rect(Rect2(c - Vector2(9, 7), Vector2(18, 14)), Color(color, 0.3))
			ci.draw_rect(Rect2(c - Vector2(9, 7), Vector2(18, 14)), Color(color, 0.8), false, 1.5)
		"seed":
			ci.draw_circle(c, 6.0 * k, dark)
			ci.draw_circle(c, 4.0 * k, color)
			ci.draw_line(c + Vector2(0, 4), c + Vector2(0, 9), color, 2.0)
		"breach":
			# Un anneau brisé autour de la graine : la brèche par où l'on descend affronter la Flétrissure.
			for i in 3:
				var a0 := TAU * i / 3.0 + 0.25
				ci.draw_arc(c, 12.0 * k, a0, a0 + 1.4, 10, dark, 4.5)
				ci.draw_arc(c, 12.0 * k, a0, a0 + 1.4, 10, color, 2.5)
		"sanctuary":
			var pts := PackedVector2Array([c + Vector2(0, -9), c + Vector2(7, 0), c + Vector2(0, 9), c + Vector2(-7, 0)])
			if filled:
				ci.draw_colored_polygon(pts, color)
			var line := pts.duplicate()
			line.append(pts[0])
			ci.draw_polyline(line, color if not filled else dark, 1.5)
		"altar":
			var pts := PackedVector2Array([c + Vector2(0, -8), c + Vector2(8, 6), c + Vector2(-8, 6)])
			var line := pts.duplicate()
			line.append(pts[0])
			if filled:
				ci.draw_colored_polygon(pts, color)
				ci.draw_polyline(line, dark, 1.5)
			else:
				ci.draw_polyline(line, dark, 3.5)
				ci.draw_polyline(line, color, 1.5)
		"secret":
			# Une étincelle à quatre branches : la lueur d'or dans la cendre.
			var pts := PackedVector2Array()
			for i in 8:
				var r := (9.0 if i % 2 == 0 else 3.2) * k
				pts.append(c + Vector2.from_angle(TAU * i / 8.0 - PI / 2.0) * r)
			var line := pts.duplicate()
			line.append(pts[0])
			if filled:
				ci.draw_colored_polygon(pts, color)
				ci.draw_polyline(line, dark, 1.5)
			else:
				ci.draw_polyline(line, dark, 3.5)
				ci.draw_polyline(line, color, 1.5)
		"remaining":
			draw_remaining(ci, c, 0.0, 1.0, 10.5)
			draw_glyph(ci, "altar", c + Vector2(0, 0.5), color, false, k)
		"remaining_curio":
			draw_remaining(ci, c, 0.0, 1.0, 10.5)
			draw_glyph(ci, "curio", c, color, false, k * 0.85)
		"curio":
			# Une crosse de fougère : la trouvaille, curiosité qui se déroule.
			var pts := PackedVector2Array()
			for i in 15:
				var u := float(i) / 14.0
				var a := -PI * 0.5 + u * TAU * 1.35
				pts.append(c + Vector2(1.0, -1.5) * k + Vector2.from_angle(a) * (7.5 - 6.0 * u) * k)
			pts.insert(0, c + Vector2(-2.0, 9.0) * k)
			ci.draw_polyline(pts, dark, 4.5 if filled else 3.5)
			ci.draw_polyline(pts, color if filled else Color(color, 0.7), 2.4 if filled else 1.4)
			if filled:
				ci.draw_circle(pts[pts.size() - 1], 2.0 * k, color)
		"mask":
			# Un masque fendu d'avant : ovale, deux yeux en amande, une fêlure.
			var pts := PackedVector2Array()
			for i in 16:
				var a := TAU * i / 16.0
				pts.append(c + Vector2(cos(a) * 7.5, sin(a) * 9.5) * k)
			var line := pts.duplicate()
			line.append(pts[0])
			if filled:
				ci.draw_colored_polygon(pts, color)
				ci.draw_polyline(line, dark, 1.5)
			else:
				ci.draw_polyline(line, dark, 3.5)
				ci.draw_polyline(line, color, 1.5)
			var eye := dark if filled else color
			for sx in [-1.0, 1.0]:
				ci.draw_line(c + Vector2(sx * 1.4, -2.4) * k, c + Vector2(sx * 5.0, -1.2) * k, eye, 1.8)
			ci.draw_polyline(PackedVector2Array([c + Vector2(1.5, -8.0) * k, c + Vector2(0.2, -4.5) * k, c + Vector2(1.6, -1.0) * k, c + Vector2(0.0, 3.0) * k]), eye, 1.2)
		"well":
			ci.draw_circle(c, 10.0 * k, Color(color, 0.25))
			ci.draw_arc(c, 8.0 * k, 0.0, TAU, 24, dark, 4.0)
			ci.draw_arc(c, 8.0 * k, 0.0, TAU, 24, color, 2.0)
			ci.draw_circle(c, 3.0 * k, color)
		"rift":
			var pts := PackedVector2Array([c + Vector2(-2, -10) * k, c + Vector2(2, -4) * k, c + Vector2(-2, 1) * k, c + Vector2(2, 6) * k, c + Vector2(0, 10) * k])
			ci.draw_polyline(pts, dark, 5.0)
			ci.draw_polyline(pts, color, 2.5)
		"etage":
			ci.draw_circle(c, 8.0 * k, Color(color, 0.35))
			ci.draw_arc(c, 8.0 * k, 0.0, TAU, 24, Color(color, 0.85), 1.5)
		"heart":
			ci.draw_circle(c, 9.0 * k, dark)
			ci.draw_circle(c, 6.5 * k, color)
			for i in 8:
				var d := Vector2.from_angle(TAU * i / 8.0)
				ci.draw_line(c + d * 8.0 * k, c + d * 13.0 * k, color, 2.0)
		"seal":
			draw_seal(ci, c, color, 0.0)
		"arena_open":
			draw_embers(ci, c, 0.6, 0.55)
			draw_glyph(ci, "arena", c, color, true, k)
		"arena":
			ci.draw_arc(c, 11.0, 0.0, TAU, 28, dark, 5.0)
			ci.draw_arc(c, 11.0, 0.0, TAU, 28, color, 3.0)
			ci.draw_circle(c, 3.5, color)
		"player":
			var f := Vector2.from_angle(angle)
			var o := f.orthogonal()
			var pts := PackedVector2Array([c + f * 10.0, c - f * 7.0 + o * 7.0, c - f * 3.0, c - f * 7.0 - o * 7.0])
			ci.draw_colored_polygon(pts, color)
			var line := pts.duplicate()
			line.append(pts[0])
			ci.draw_polyline(line, dark, 1.5)

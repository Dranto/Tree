## Écran de l'Arbre de vie : déplacement, zoom, apprentissage et oubli des nœuds.
## Le jeu est en pause tant que l'arbre est ouvert.
##
## Le dessin est réparti en couches pour ne pas tout redessiner à chaque image :
## - la couche fixe (_static) : fond, silhouette de l'arbre (tronc et maîtresses branches), liens,
##   nœuds et icônes, en coordonnées de l'arbre. Elle est dessinée dans une image (_cache_vp), un peu
##   plus grande que l'écran, qui n'est refaite que quand l'arbre change, quand le zoom s'arrête, ou
##   quand on sort de l'image en se déplaçant. À chaque image, _view ne fait que la poser à l'écran
##   (agrandie ou réduite pendant un zoom, en attendant d'être refaite) ;
## - l'ambiance (_ambient) : pollen de sève qui monte doucement, en coordonnées de l'écran ;
## - la couche animée (_anim, enfant de _world) : pulsation des nœuds disponibles et survol ;
## - la couche de vie (_life, enfant de _world) : sève, éclosions, halos qui respirent, braises, onde d'ouverture ;
##   _world ne dessine rien : il place ces deux couches en coordonnées de l'arbre ;
## - les libellés (_labels) : noms des branches et des nœuds, en taille fixe à l'écran, placés sans chevauchement ;
## - l'interface (_overlay) : en-tête, bandeau des outils et infobulle.
## Le dessin lui-même (médaillons, silhouette, animations) est dans tree_art.gd, selon la charte (Art, Anim).
extends Control

## Ouverture (true) ou fermeture (false) de l'arbre.
signal toggled(open: bool)

const SkillTree = preload("res://scripts/skill_tree.gd")
const TreePanels = preload("res://scripts/tree_panels.gd")
const TreeGrafts = preload("res://scripts/tree_grafts.gd")
const TreePad = preload("res://scripts/tree_pad.gd")
const TreeLegend = preload("res://scripts/tree_legend.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const TreeArt = preload("res://scripts/tree_art.gd")

const Effects = preload("res://scripts/effects.gd")
const Content = preload("res://scripts/content.gd")
const AttackScript = preload("res://scripts/attack.gd")
const Demo = preload("res://scripts/demo.gd")

const RADIUS := {
	"root": 26.0, "small": 11.0, "notable": 18.0, "keystone": 26.0,
	"skill": 23.0, "mutation": 20.0, "mastery": 19.0, "withered": 18.0, "attack": 21.0,
}
const KIND_LABEL := { # i18n (début)
	"root": "Origine", "small": "Nœud", "notable": "Nœud notable", "keystone": "Nœud clé",
	"skill": "Compétence", "mutation": "Mutation", "mastery": "Maîtrise", "withered": "Nœud flétri",
	"attack": "Attaque de base",
} # i18n (fin)
## Couleurs de la cendre qui couvre un nœud flétri tant qu'il n'est pas libéré.
const ASH := Color(0.56, 0.55, 0.52)
const ASH_DARK := Color(0.17, 0.17, 0.165)
const LOCK_COLOR := Color("e0675e")

const BG := Color(0.041, 0.0383, 0.0322)
const HEADER_H := 64.0
## Hauteur de la barre d'outils sous l'en-tête (recherche, plan, résumé : tree_panels.gd),
## que l'arbre cadré et ses libellés ne doivent pas recouvrir.
const TOOLBAR_H := 52.0
## Marge entre le bord de l'écran (ou l'en-tête) et tout ce qui est dessiné.
const MARGIN := 14.0
const ZOOM_MAX := 2.5
## Le zoom minimal laisse un peu de marge autour de la vue d'ensemble.
const ZOOM_MIN_FACTOR := 0.85

## Niveaux de détail selon le zoom.
## Vue d'ensemble (zoom < LOD_ALL) : branches, nœuds clés, notables, et seulement les petits nœuds appris ou disponibles.
## Zoom moyen : tous les nœuds. Zoom proche (zoom >= LOD_CLOSE) : icônes et noms des notables.
const LOD_OVERVIEW := 0
const LOD_MEDIUM := 1
const LOD_CLOSE := 2
const LOD_ALL := 0.32
const LOD_NEAR := 0.8

## Taille minimale à l'écran (en pixels) des nœuds importants, pour qu'ils restent visibles dézoomés.
const MIN_SCREEN_RADIUS := {
	"root": 9.0, "keystone": 8.0, "notable": 5.0, "small": 0.0,
	"skill": 7.0, "mutation": 6.0, "mastery": 6.0, "withered": 5.0, "attack": 6.0,
}

## Taille des textes (pixels à l'écran, quel que soit le zoom).
const FONT_BRANCH := 30
const FONT_KEYSTONE := 15
const FONT_NOTABLE := 14
const FONT_ROOT := 15
const TOOLTIP_MAX_W := 380.0
## Largeur de la colonne du médaillon, à gauche du nom dans l'infobulle.
const TIP_BADGE := 44.0
## Couleurs des lignes de l'infobulle : secondaires et principales.
const TIP_DIM := Color(0.731, 0.683, 0.574)
const TIP_INK := Color(0.995, 0.93, 0.781)
## Marge de chaque côté du nom de la touche, dans le rappel « Maj : détails ».
const KEYCAP_PAD := 6.0

var cam := Vector2.ZERO:
	set(v):
		cam = v.limit_length(_extent()) if Game.tree != null else v
		_view_changed(false)
var zoom := 0.55:
	set(v):
		zoom = clampf(v, min_zoom if min_zoom > 0.0 else 0.05, ZOOM_MAX)
		_view_changed(true)
var hover := -1:
	set(v):
		if v == hover:
			return
		hover = v
		_hover_since = 0.0
		if is_node_ready():
			_anim.queue_redraw()
			_overlay.queue_redraw()
var mouse := Vector2.ZERO:
	set(v):
		mouse = v
		if is_node_ready() and hover >= 0:
			_overlay.queue_redraw()
var min_zoom := 0.0
## Infobulle détaillée : vrai tant que Maj est maintenue (clavier), ou après un clic du stick gauche
## (manette, qui bascule). Le jeu est en pause dans l'arbre : Maj n'y esquive pas.
var detail := false:
	set(v):
		if v == detail:
			return
		detail = v
		if is_node_ready():
			_overlay.queue_redraw()
			if legend != null:
				legend.refresh()
var _detail_key := false
var _detail_pad := false
## Légende des formes de nœuds (tree_legend.gd), en bas à droite.
var legend
var dragging := false
var drag_moved := 0.0
var font: Font
var t := 0.0
## Outils de planification (recherche, chemins, plan, résumé) : voir tree_panels.gd.
var panels
## Couronne de greffes (tree_grafts.gd), en bas à gauche : indépendante des nœuds de l'arbre.
var grafts_panel
## Manette (tree_pad.gd) : saut de nœud en nœud, curseur libre, zoom aux gâchettes, zones des panneaux.
var pad

## Rectangles (à l'écran) des textes dessinés par la couche des libellés, pour les contrôles automatiques.
var label_rects: Array[Rect2] = []

## Faux pour sauter l'onde d'ouverture (bancs de captures qui photographient l'arbre juste après l'ouverture).
var play_intro := true
## En-tête de l'image partagée (picture) : vide hors de la prise de vue.
var picture_caption := ""
var _ambient: Control
var _world: Node2D
var _anim: Node2D
var _life: Node2D
var _labels: Control
var _overlay: Control
var _states := {}
var _available: Array = []
## Icône de chaque nœud (TreeArt.icon_of), calculée une fois.
var _icons := {}
## Temps écoulé depuis l'ouverture de l'arbre (onde de sève) et depuis le dernier changement de survol.
var _intro := INF
var _hover_since := INF
## Cernes de croissance du fond, calculés une fois.
var _rings: Array = []
## Nœuds appris et nœuds flétris couverts de cendre : ceux que la couche de vie anime.
var _owned_ids: Array = []
var _ashen_ids: Array = []
## Démo : nœuds que seul le jeu complet ouvre (demo.gd › node_closed), cerclés d'une ronce.
var _demo_ids: Array = []
var _extent_cache := -1.0
## true tant que le joueur n'a ni zoomé ni bougé : la vue se recadre si la fenêtre change de taille.
var _fitted := false
var _opened_once := false
var _lod := -1
var _can_buy := false
## Nœuds appris dont le choix (maîtrise, mutation) reste à faire : ils pulsent.
var _pending: Array = []
## Raison du verrou des nœuds à règle (flétri, mutation sans compétence, incompatible).
var _locks := {}
## Fenêtre de choix d'une maîtrise ou d'une mutation (nœuds Control), et nœuds qui attendent la leur.
var _choice: Control = null
var _choice_id := -1
var _choice_queue: Array = []
## Liens courbes : points de chaque lien (CURVE_SEGS + 1 points), calculés une fois par arbre.
const CURVE_SEGS := 8
## Courbure d'un lien, en part de sa longueur.
const CURVE_BEND := 0.15
var _curves: Array = []
var _curve_tree = null
## Liens appris, avec le sens de la sève (de l'origine vers l'extérieur) : [indice du lien, inversé, phase].
var _sap: Array = []
## Nœuds en train d'éclore : identifiant → temps écoulé.
var _blooms := {}
const BLOOM_DUR := 0.95
## Avant d'éclore, la sève coule jusqu'au nœud depuis son voisin appris : durée du trajet, et
## décalage entre deux nœuds appris ensemble (un chemin entier s'allume de proche en proche).
const SAP_FLOW := 0.32
const SAP_STAGGER := 0.14
var _bloom_from := {}
var _bloom_queue := 0.0
## Jalon Éclat G (data/feel.json › tree). Nœuds clés, maîtrises et mutations qui s'ouvrent en grande
## fleur ; nœuds oubliés qui se fanent (identifiant → temps écoulé, négatif tant qu'il attend la
## vague) et voisin vers lequel la sève reflue ; étincelles de la vague d'une bascule de build ;
## contours lumineux (à la place de l'éclair quand il est coupé) ; éclair d'écran doux.
var _big := {}
var _wilts := {}
var _wilt_to := {}
var _glints := {}
var _contours := {}
## Héritage d'un gardien tout juste ouvert (scripts/heritage.gd) : la cendre tombe de ses nœuds la
## première fois qu'on ouvre l'arbre après la victoire (identifiant → temps écoulé, négatif tant qu'il attend).
var _ash_falls := {}
const ASH_FALL_TIME := 2.2
var _wave := -1.0
var _flash_k := 0.0
var _flash_col := Color.WHITE
var _flash_times: Array = []
var _prev_owned := {}
var _switching := false
var _diff := {"added": [], "removed": []}
var _diff_queued := false
## Lien entre deux nœuds : Vector2i(petit, grand) → indice du lien.
var _edge_index := {}
## Squelette de l'arbre (TreeArt.skeleton) : quels liens sont des branches, et leur poids.
var _skel := {}
## Hauteur de la sève dans chaque branche (0 à 1 de l'étendue) : le nœud appris le plus éloigné.
var _branch_sap: Array = []
## Liens déjà mis en triangles (_link_batches), et numéro des états des nœuds.
var _link_cache := {}
var _states_version := 0

## Image de la couche fixe (voir en tête du fichier). CACHE_PAD : marge de l'image autour de l'écran
## (en part de sa taille). Pendant un zoom à la molette, l'image est seulement agrandie ou réduite,
## et refaite quand le zoom s'arrête (CACHE_SETTLE s) ou s'écarte trop (CACHE_RATIO).
const CACHE_PAD := 0.1
const CACHE_SETTLE := 0.12
const CACHE_RATIO := Vector2(0.75, 1.45)
const CACHE_GAP := 0.2
const CACHE_JUMP := Vector2(0.55, 1.8)
const CACHE_AHEAD := 0.7
var _cache_time := -INF
var _cache_vp: SubViewport
var _static: Node2D
## Ce que la couche fixe a enregistré (ses commandes de dessin restent valables tant que les états,
## le niveau de détail et à peu près le zoom ne changent pas : refaire l'image ne la redessine pas).
var _rec := {}
## Fond et silhouette, précalculés une fois dans une image carrée (en coordonnées de l'arbre).
const BACKDROP_PX := 2048
var _backdrop_vp: SubViewport
var _backdrop: Node2D
var _backdrop_quad: Node2D
## Vrai quand l'écran de l'arbre, opaque, recouvre tout : la fenêtre n'a pas besoin d'être effacée.
var _no_clear := false
var _backdrop_version := -1
var _backdrop_wait := 0
var _view: Control
var _cache_ok := false
var _cache_zoom := 1.0
var _cache_cam := Vector2.ZERO
var _cache_logical := Vector2.ZERO
var _cache_px := 1.0
## Zoom à la molette en douceur : zoom visé (0 : aucun) et point de l'écran qui reste fixe.
## ZOOM_EASE : vitesse à laquelle la vue rejoint le zoom visé (environ 0,15 s pour un cran).
const ZOOM_EASE := 22.0
var _zoom_goal := 0.0
var _zoom_anchor := Vector2.ZERO
## Trajet en cours vers une vue (glide_to) ; GLIDE_DUR : sa durée.
const GLIDE_DUR := 0.42
var _glide := {}
## Temps depuis le dernier changement de vue venu de la souris (molette, glisser).
var _idle := 0.0
var _interactive := false
## Ouverture (0 → 1) : l'arbre grandit un peu et s'éclaire. Fermeture : une image qui s'efface.
const OPEN_DUR := 0.4
var _open := 1.0
var _closing: TextureRect = null
## Repères de test (tests/tree_align_test.gd) : petits carrés de couleur pure posés à des points de
## l'arbre dans le fond (« backdrop »), la couche fixe (« world ») et la couche de vie (« life »).
## Le test vérifie qu'ils tombent à l'écran là où to_screen() les attend, image par image.
var test_marks := {}
## Rendu sans mélange pour poser l'image opaque de la couche fixe (moins coûteux en rendu logiciel).
static var _opaque_mat: ShaderMaterial = null
var _backdrop_mat: ShaderMaterial = null
## Pose du fond cuit : quatre lectures filtrées autour du point (soft en texels), pour fondre les
## marches d'escalier quand le fond est agrandi ; soft = 0 hors du zoom proche (une seule lecture utile).
const BACKDROP_SOFT := """shader_type canvas_item;
render_mode blend_disabled;
uniform float soft = 0.0;
varying vec4 vcol;
void vertex() {
	vcol = COLOR;
}
void fragment() {
	vec2 d = TEXTURE_PIXEL_SIZE * soft;
	COLOR = vcol * 0.25 * (texture(TEXTURE, UV + vec2(-d.x, -d.y)) + texture(TEXTURE, UV + vec2(d.x, -d.y))
		+ texture(TEXTURE, UV + vec2(-d.x, d.y)) + texture(TEXTURE, UV + d));
}
"""


class Layer extends Node2D:
	var ui
	var kind := "world"
	func _draw() -> void:
		match kind:
			"world":
				ui._draw_world(self)
			"anim":
				ui._draw_anim(self)
			"life":
				ui._draw_life(self)
			"backdrop":
				ui._draw_backdrop(self)
			"quad":
				ui._draw_backdrop_quad(self)


class Overlay extends Control:
	var ui
	var kind := ""
	func _draw() -> void:
		if kind == "labels":
			ui._draw_labels(self)
		elif kind == "view":
			ui._draw_view(self)
		elif kind == "ambient":
			ui._draw_ambient(self)
		else:
			ui._draw_overlay(self)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	Music.muffle_while_open(self, "arbre")
	focus_mode = Control.FOCUS_NONE
	# Pas d'interpolation physique dans l'arbre (et ses images en cache) : avec elle (réglage du projet),
	# un Node2D déplacé en dehors d'un pas physique est dessiné entre son ancienne et sa nouvelle place.
	# À plus d'une image par pas physique (vraie carte graphique, 144 Hz), l'image en cache était
	# enregistrée à mi-chemin et les couches vivantes traînaient : le fond se décalait des nœuds.
	# Les SubViewport n'en héritent pas : chacune est réglée à part (_cache_vp, _backdrop_vp).
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	font = ThemeDB.fallback_font
	_rings = TreeArt.growth_rings(SkillTree.RINGS, SkillTree.RING_GAP)
	# Image de la couche fixe : rendue à part, une fois, puis posée à l'écran par _view.
	_cache_vp = SubViewport.new()
	_cache_vp.disable_3d = true
	_cache_vp.transparent_bg = false
	_cache_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_cache_vp.size = Vector2i(2, 2)
	_cache_vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cache_vp)
	_static = Layer.new()
	_static.ui = self
	_cache_vp.add_child(_static)
	if _opaque_mat == null:
		var sh := Shader.new()
		sh.code = "shader_type canvas_item;\nrender_mode blend_disabled;\n"
		_opaque_mat = ShaderMaterial.new()
		_opaque_mat.shader = sh
	# Le fond précalculé est opaque : posé sous la couche fixe, sans mélange.
	_backdrop_quad = Layer.new()
	_backdrop_quad.ui = self
	_backdrop_quad.kind = "quad"
	_backdrop_quad.z_index = -1
	# Le fond est cuit à BACKDROP_PX : de près, un texel couvre plusieurs pixels et les bords crénelés de
	# la cuisson deviennent des marches d'escalier. Filtré et adouci d'un texel quand il est agrandi
	# (BACKDROP_SOFT), le bord des régions reste doux. Sans mélange : l'image est opaque.
	var soft_sh := Shader.new()
	soft_sh.code = BACKDROP_SOFT
	_backdrop_mat = ShaderMaterial.new()
	_backdrop_mat.shader = soft_sh
	_backdrop_quad.material = _backdrop_mat
	_backdrop_quad.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_static.add_child(_backdrop_quad)
	_backdrop_vp = SubViewport.new()
	_backdrop_vp.disable_3d = true
	_backdrop_vp.transparent_bg = false
	_backdrop_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_backdrop_vp.size = Vector2i(BACKDROP_PX, BACKDROP_PX)
	_backdrop_vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_backdrop_vp)
	_backdrop = Layer.new()
	_backdrop.ui = self
	_backdrop.kind = "backdrop"
	_backdrop_vp.add_child(_backdrop)
	_view = _make_overlay("view")
	_ambient = _make_overlay("ambient")
	_world = Layer.new()
	_world.ui = self
	_world.kind = "none"
	add_child(_world)
	_anim = Layer.new()
	_anim.ui = self
	_anim.kind = "anim"
	_world.add_child(_anim)
	# La sève et l'éclosion ont leur propre couche : elles bougent à chaque image, le reste de l'animation non.
	_life = Layer.new()
	_life.ui = self
	_life.kind = "life"
	_world.add_child(_life)
	_labels = _make_overlay("labels")
	# La légende est sous l'infobulle (_overlay, qui laisse passer la souris) mais reçoit ses clics.
	legend = TreeLegend.new()
	legend.ui = self
	add_child(legend)
	_overlay = _make_overlay("overlay")
	# Les outils passent au-dessus des couches dessinées, pour recevoir les clics de leurs boutons.
	panels = TreePanels.new()
	panels.ui = self
	add_child(panels)
	grafts_panel = TreeGrafts.new()
	grafts_panel.ui = self
	add_child(grafts_panel)
	pad = TreePad.new()
	pad.ui = self
	add_child(pad)
	Game.tree_changed.connect(_on_tree_changed)
	Game.node_allocated.connect(_on_node_allocated)
	Game.build_switched.connect(func(_i): _switching = true)
	resized.connect(_on_resized)


func _make_overlay(kind: String) -> Control:
	var c := Overlay.new()
	c.ui = self
	c.kind = kind
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


func _input(event: InputEvent) -> void:
	if _choice != null:
		# Tab ou Échap ferment la fenêtre de choix (le choix reste à faire), pas l'arbre.
		if event.is_action_pressed("toggle_tree") or event.is_action_pressed("ui_cancel"):
			_choice_queue.clear()
			close_choice(false)
			get_viewport().set_input_as_handled()
		return
	if panels.captures_keys():
		return
	var key := event as InputEventKey
	if visible and key != null and (key.keycode == KEY_SHIFT or key.physical_keycode == KEY_SHIFT) and not key.echo:
		set_detail_key(key.pressed)
	if event.is_action_pressed("toggle_tree"):
		# Fermé, l'arbre ne s'ouvre pas par-dessus un jeu déjà figé (pause, options, carte).
		if not visible and get_tree().paused:
			return
		toggle()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		toggle()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# Maj relâchée hors de la fenêtre (perte du focus) : le détail se replie quand même.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _detail_key:
		set_detail_key(false)


## Maj maintenue ou relâchée : l'infobulle se déplie ou se replie.
func set_detail_key(on: bool) -> void:
	_detail_key = on
	if on:
		Game.flags["tuto_detail"] = true
	detail = _detail_key or _detail_pad


## Clic du stick gauche (manette) : bascule le détail de l'infobulle.
func toggle_detail_pad() -> void:
	_detail_pad = not _detail_pad
	Game.flags["tuto_detail"] = true
	detail = _detail_key or _detail_pad


func toggle() -> void:
	_choice_queue.clear()
	_detail_key = false
	_detail_pad = false
	detail = false
	close_choice(false)
	if visible:
		_play_close()
		_set_no_clear(false)
	elif _closing != null:
		_closing.queue_free()
		_closing = null
	visible = not visible
	get_tree().paused = visible
	Sfx.play("page_ouvre" if visible else "page_ferme")
	dragging = false
	if visible:
		_refresh_states()
		min_zoom = fit_zoom() * ZOOM_MIN_FACTOR
		# Première ouverture : l'arbre entier tient à l'écran. Ensuite, la vue reste où le joueur l'a laissée.
		if not _opened_once:
			_opened_once = true
			fit_view()
		else:
			zoom = zoom
		_intro = 0.0 if play_intro and not Settings.reduce_effects else INF
		_open = 0.0 if play_intro and not Settings.reduce_effects else 1.0
		_world.modulate.a = 1.0
		_blooms.clear()
		_clear_effects()
		_start_ash_falls()
		_invalidate()
		_view_changed(true)
		_redraw_all()
	toggled.emit(visible)


## Cadre la vue pour que l'arbre entier et les noms des branches tiennent à l'écran (tout de suite).
func fit_view() -> void:
	_glide = {}
	_zoom_goal = 0.0
	min_zoom = fit_zoom() * ZOOM_MIN_FACTOR
	zoom = fit_zoom()
	cam = Vector2.ZERO
	_fitted = true


## Image de l'arbre entier, pour la partager (bouton « Enregistrer l'image » des builds,
## build_share.gd) : vue d'ensemble, sans outils, légende ni infobulle, et un en-tête au nom du jeu
## avec « caption » (build, niveau). La vue et les panneaux reviennent ensuite comme ils étaient.
## Coroutine : attendre son résultat (await ui.picture(...)).
func picture(caption: String) -> Image:
	var keep := {"cam": cam, "zoom": zoom, "fitted": _fitted, "min": min_zoom, "hover": hover, "detail": detail}
	var hidden: Array = []
	for c in [panels, grafts_panel, legend, pad]:
		if c != null and c.visible:
			c.visible = false
			hidden.append(c)
	_glide = {}
	hover = -1
	detail = false
	picture_caption = caption
	fit_view()
	_invalidate()
	_overlay.queue_redraw()
	# Une image pour refaire la couche fixe (_process), une pour l'afficher, une de marge.
	for i in 3:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	picture_caption = ""
	for c in hidden:
		c.visible = true
	_fitted = keep["fitted"]
	min_zoom = keep["min"]
	zoom = keep["zoom"]
	cam = keep["cam"]
	hover = keep["hover"]
	detail = keep["detail"]
	_invalidate()
	_overlay.queue_redraw()
	return img


func _on_resized() -> void:
	_invalidate()
	if legend != null:
		legend.refresh()
	if not visible or size.x <= 0.0:
		return
	min_zoom = fit_zoom() * ZOOM_MIN_FACTOR
	if _fitted:
		fit_view()
	else:
		zoom = zoom
	_redraw_all()


func _on_tree_changed() -> void:
	_refresh_states()
	_invalidate()
	_redraw_all()


## Un nœud vient d'être appris : il éclôt (petite animation), si l'arbre est à l'écran.
func _redraw_all() -> void:
	if not is_node_ready():
		return
	queue_redraw()
	_view.queue_redraw()
	_ambient.queue_redraw()
	_anim.queue_redraw()
	_life.queue_redraw()
	_labels.queue_redraw()
	_overlay.queue_redraw()


## La couche fixe doit être refaite (l'arbre ou ses états ont changé, ou la taille de l'écran).
func _invalidate() -> void:
	_cache_ok = false


func _view_changed(zoom_changed: bool) -> void:
	if not is_node_ready():
		return
	_idle = 0.0
	var s := _open_scale()
	_update_snap()
	_world.position = view_center() - cam * zoom * s + _snap
	_world.scale = Vector2(zoom, zoom) * s
	# La couche fixe n'est pas redessinée ici : _process décide quand refaire son image.
	if zoom_changed:
		_lod = lod()
		_anim.queue_redraw()
		_life.queue_redraw()
	_view.queue_redraw()
	_labels.queue_redraw()
	_overlay.queue_redraw()


## Agrandissement de l'ouverture : l'arbre passe de 94 % à 100 % de sa taille.
func _open_scale() -> float:
	return lerpf(0.94, 1.0, Anim.ease_out(_open))


func _process(delta: float) -> void:
	# La couche fixe est une image ; l'ambiance, la couche animée et la couche de vie
	# (petites, et limitées à ce qui est à l'écran) sont redessinées à chaque image.
	if not visible:
		return
	t += delta
	_idle += delta
	if _open < 1.0:
		_open = minf(_open + delta / OPEN_DUR, 1.0)
		var s := _open_scale()
		_update_snap()
		_world.position = view_center() - cam * zoom * s + _snap
		_world.scale = Vector2(zoom, zoom) * s
		_view.queue_redraw()
		_labels.modulate.a = Anim.ease_out(_open)
	elif _labels.modulate.a < 1.0:
		_labels.modulate.a = 1.0
	_ease_view(delta)
	_update_cache()
	_hover_since += delta
	for id in _blooms.keys():
		var before: float = _blooms[id]
		_blooms[id] += delta
		if before < 0.0 and _blooms[id] >= 0.0 and _big.has(id):
			_flower_burst(id)
		if _blooms[id] >= _bloom_dur(id):
			_blooms.erase(id)
			_bloom_from.erase(id)
			_big.erase(id)
	_step_effects(delta)
	_bloom_queue = maxf(0.0, _bloom_queue - delta)
	if _intro < TreeArt.INTRO_DUR:
		_intro += delta
		# L'arbre se dévoile derrière l'onde de sève.
		_world.modulate.a = lerpf(0.35, 1.0, Anim.ease_out(minf(_intro / (TreeArt.INTRO_DUR * 0.6), 1.0)))
		_view.queue_redraw()
	if not Settings.reduce_effects:
		_ambient.queue_redraw()
	_anim.queue_redraw()
	_life.queue_redraw()


# --- Géométrie ---

func lod() -> int:
	return lod_for(zoom)


func lod_for(z: float) -> int:
	if z < LOD_ALL:
		return LOD_OVERVIEW
	if z >= LOD_NEAR:
		return LOD_CLOSE
	return LOD_MEDIUM


func to_tree(p: Vector2) -> Vector2:
	return (p - view_center() - _snap) / zoom + cam


func to_screen(p: Vector2) -> Vector2:
	return (p - cam) * zoom + view_center() + _snap


## Centre de la zone de l'arbre (sous l'en-tête et la barre d'outils) : là où se place la caméra.
func view_center() -> Vector2:
	return _view_area().get_center()


## Rayon de l'arbre (centre au bord du nœud le plus éloigné), en coordonnées de l'arbre.
func _extent() -> float:
	if _extent_cache < 0.0:
		_extent_cache = 0.0
		for n in Game.tree.nodes:
			_extent_cache = maxf(_extent_cache, n["pos"].length() + RADIUS[n["type"]])
	return _extent_cache


## Zone de l'écran où l'arbre et les libellés peuvent être dessinés (sous l'en-tête, avec une marge).
func _view_area() -> Rect2:
	var top := HEADER_H + TOOLBAR_H
	return Rect2(MARGIN, top + MARGIN, size.x - 2.0 * MARGIN, size.y - top - 2.0 * MARGIN)


## Rayon d'un nœud tel que dessiné : les nœuds importants gardent une taille minimale à l'écran.
func _radius(n: Dictionary, z: float) -> float:
	return maxf(RADIUS[n["type"]], MIN_SCREEN_RADIUS[n["type"]] / z)


## Un nœud est-il dessiné à ce niveau de détail ? En vue d'ensemble, les petits nœuds verrouillés sont cachés.
func _shown(n: Dictionary, level: int) -> bool:
	return level != LOD_OVERVIEW or n["type"] != "small" or _states.get(n["id"], "locked") != "locked"


## Rectangle à l'écran du nom d'une branche, posé juste à l'extérieur de l'arbre dans sa direction.
func _branch_label_rect(bi: int, z: float, c: Vector2) -> Rect2:
	var sector := TAU / SkillTree.BRANCHES.size()
	var d := Vector2.from_angle((bi + 0.5) * sector - PI / 2.0)
	var anchor := (d * _extent() - c) * z + view_center() + d * 12.0
	var s := _text_size(Loc.data(SkillTree.BRANCHES[bi]["name"]), FONT_BRANCH)
	return Rect2(anchor - Vector2(s.x * (1.0 - d.x) / 2.0, s.y * (1.0 - d.y) / 2.0), s)


func _text_size(text: String, fs: int) -> Vector2:
	return Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, font.get_height(fs))


## Plus grand zoom pour lequel l'arbre entier et les six noms de branches tiennent dans l'écran.
func fit_zoom() -> float:
	if size.x <= 0.0 or size.y <= 0.0:
		return 0.3
	var area := _view_area()
	var z := ZOOM_MAX
	while z > 0.02:
		var rr := _extent() * z
		var c := view_center()
		var ok := c.x - rr >= area.position.x and c.x + rr <= area.end.x and c.y - rr >= area.position.y and c.y + rr <= area.end.y
		if ok:
			for bi in SkillTree.BRANCHES.size():
				if not area.encloses(_branch_label_rect(bi, z, Vector2.ZERO)):
					ok = false
					break
		if ok:
			return z
		z *= 0.98
	return z


func pick(p: Vector2) -> int:
	var tp := to_tree(p)
	var level := lod()
	var best := -1
	var bd := INF
	for n in Game.tree.nodes:
		if not _shown(n, level):
			continue
		var r: float = _radius(n, zoom) + 4.0 / zoom
		var d := tp.distance_squared_to(n["pos"])
		if d < r * r and d < bd:
			bd = d
			best = n["id"]
	return best


func zoom_at(p: Vector2, factor: float) -> void:
	var before := to_tree(p)
	_interactive = true
	zoom = zoom * factor
	cam = before - (p - view_center()) / zoom
	_fitted = false


## Zoom à la molette : chaque cran change le zoom visé, que la vue rejoint en douceur (_ease_view),
## le point sous le curseur restant sous le curseur.
func zoom_smooth(p: Vector2, factor: float) -> void:
	_glide = {}
	if Settings.reduce_effects:
		zoom_at(p, factor)
		return
	var base := _zoom_goal if _zoom_goal > 0.0 else zoom
	_zoom_goal = clampf(base * factor, min_zoom if min_zoom > 0.0 else 0.05, ZOOM_MAX)
	_zoom_anchor = p
	_interactive = true
	_fitted = false


## Trajet en douceur vers une vue (recherche, vue d'ensemble) : le zoom passe par un léger recul
## quand le trajet est long, pour qu'on voie d'où l'on part et où l'on arrive.
func glide_to(to_cam: Vector2, to_zoom: float, fitted := false) -> void:
	_zoom_goal = 0.0
	to_zoom = clampf(to_zoom, min_zoom if min_zoom > 0.0 else 0.05, ZOOM_MAX)
	if Settings.reduce_effects or not visible:
		zoom = to_zoom
		cam = to_cam
		_fitted = fitted
		return
	var travel := (to_cam - cam).length() * minf(zoom, to_zoom) / maxf(size.x, 1.0)
	_glide = {"cam": cam, "zoom": zoom, "to_cam": to_cam, "to_zoom": to_zoom, "k": 0.0,
		"dip": clampf(travel * 0.5, 0.0, 0.35), "fitted": fitted}
	_interactive = true
	_fitted = false


## Vue d'ensemble, en douceur (bouton, touche Origine).
func glide_fit() -> void:
	min_zoom = fit_zoom() * ZOOM_MIN_FACTOR
	glide_to(Vector2.ZERO, fit_zoom(), true)


## Fait avancer le zoom à la molette et les trajets (appelé à chaque image).
func _ease_view(delta: float) -> void:
	if not _glide.is_empty():
		_glide["k"] = minf(_glide["k"] + delta / GLIDE_DUR, 1.0)
		var e: float = Anim.ease_in_out(_glide["k"])
		# Zoom interpolé en échelle logarithmique (régulier à l'œil), avec un recul au milieu.
		var z: float = exp(lerpf(log(_glide["zoom"]), log(_glide["to_zoom"]), e)) * (1.0 - _glide["dip"] * sin(PI * e))
		_interactive = true
		zoom = z
		cam = (_glide["cam"] as Vector2).lerp(_glide["to_cam"], e)
		if _glide["k"] >= 1.0:
			_fitted = _glide["fitted"]
			_glide = {}
		return
	if _zoom_goal <= 0.0:
		return
	var before := to_tree(_zoom_anchor)
	var r := log(_zoom_goal / zoom)
	if absf(r) < 0.002:
		zoom = _zoom_goal
		_zoom_goal = 0.0
	else:
		zoom = zoom * exp(r * (1.0 - exp(-delta * ZOOM_EASE)))
	_interactive = true
	cam = before - (_zoom_anchor - view_center()) / zoom


# --- Entrées ---

func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb:
		# La molette sur un panneau (Résumé, Builds, greffes…) remonte jusqu'ici même quand le panneau
		# l'arrête (mouse_force_pass_scroll_events) : elle ne zoome que sur l'arbre lui-même.
		if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and not _wheel_on_tree():
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_smooth(mb.position, 1.15)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_smooth(mb.position, 1.0 / 1.15)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				# Saisir la vue arrête un trajet ou un zoom en cours.
				_glide = {}
				_zoom_goal = 0.0
				dragging = true
				drag_moved = 0.0
			else:
				dragging = false
				if drag_moved < 6.0:
					var id := pick(mb.position)
					if id >= 0:
						click(id)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and not mb.pressed:
			var id := pick(mb.position)
			if id >= 0:
				panels.right_click(id)
		hover = pick(mb.position)
		return
	var mm := event as InputEventMouseMotion
	if mm:
		mouse = mm.position
		if dragging:
			drag_moved += mm.relative.length()
			if mm.relative != Vector2.ZERO:
				_interactive = true
				cam -= mm.relative / zoom
				_fitted = false
		hover = pick(mouse)


# --- États ---

## Vrai si le pointeur est sur l'arbre et non sur un panneau posé par-dessus.
func _wheel_on_tree() -> bool:
	var hovered := get_viewport().gui_get_hovered_control()
	return hovered == null or hovered == self


func _state(id: int) -> String:
	if Game.allocated.has(id):
		return "owned"
	if Game.lock_reason(id) != "":
		return "locked"
	for m in Game.tree.nodes[id]["neighbors"]:
		if Game.allocated.has(m):
			return "available"
	return "locked"


func _refresh_states() -> void:
	_states_version += 1
	_states = {}
	_available = []
	_pending = []
	_locks = {}
	_owned_ids = []
	_ashen_ids = []
	_demo_ids = []
	for n in Game.tree.nodes:
		var id: int = n["id"]
		var st := _state(id)
		_states[id] = st
		if st == "owned" and n["type"] != "root":
			_owned_ids.append(id)
		if _ashen(n):
			_ashen_ids.append(id)
		if st != "owned" and Demo.node_closed(n):
			_demo_ids.append(id)
		if st == "available":
			_available.append(id)
		elif st == "owned":
			if Game.needs_choice(id):
				_pending.append(id)
		else:
			var why: String = Game.lock_reason(id)
			if why != "":
				_locks[id] = why
	_can_buy = Game.points > 0
	_ensure_curves()
	_branch_sap = []
	_branch_sap.resize(SkillTree.BRANCHES.size())
	_branch_sap.fill(0.0)
	for id in _owned_ids:
		var n: Dictionary = Game.tree.nodes[id]
		if n["branch"] >= 0:
			_branch_sap[n["branch"]] = maxf(_branch_sap[n["branch"]], minf(n["pos"].length() / (0.93 * _extent()), 1.0))
	_sap = []
	var edges: Array = Game.tree.edges
	for i in edges.size():
		var e: Vector2i = edges[i]
		if _states[e.x] == "owned" and _states[e.y] == "owned":
			var na: Dictionary = Game.tree.nodes[e.x]
			var nb: Dictionary = Game.tree.nodes[e.y]
			_sap.append([i, na["pos"].length_squared() > nb["pos"].length_squared(), fposmod(float(i) * 0.6180339, 1.0)])
	_track_changes()


## Vrai si le nœud est encore couvert de cendre : nœud flétri, ou nœud d'une grappe d'héritage
## (scripts/heritage.gd) dont le gardien n'est pas vaincu.
func _ashen(n: Dictionary) -> bool:
	return n["requires_flag"] != "" and not Game.flags.get(n["requires_flag"], false)


## Ouverture de l'arbre : les héritages ouverts depuis la dernière visite perdent leur cendre, les
## nœuds les plus proches de la graine d'abord. Le drapeau « <drapeau>_vu » retient qu'on l'a vu.
func _start_ash_falls() -> void:
	var tree = Game.tree
	var fresh: Array = []
	var seen := {}
	for n in tree.nodes:
		var fl: String = n["requires_flag"]
		if fl == "" or not Heritage.is_heritage_flag(fl) or not Game.flags.get(fl, false):
			continue
		if Game.flags.get(fl + Heritage.SEEN_SUFFIX, false):
			continue
		seen[fl] = true
		fresh.append(n["id"])
	for fl in seen:
		Game.flags[fl + Heritage.SEEN_SUFFIX] = true
	if fresh.is_empty() or Settings.reduce_effects:
		return
	fresh.sort_custom(func(a, b): return tree.nodes[a]["pos"].length() < tree.nodes[b]["pos"].length())
	for i in fresh.size():
		_ash_falls[fresh[i]] = -0.6 - 0.18 * i


# --- Clics et fenêtre de choix ---

## Clic sur un nœud : apprendre (par les outils de l'arbre), ou ouvrir le choix d'un nœud appris.
func click(id: int) -> void:
	var n: Dictionary = Game.tree.nodes[id]
	if Game.allocated.has(id):
		if not n["choices"].is_empty():
			if n["type"] == "mutation" and Game.choice_index(id) >= 0:
				panels.say(Loc.t("Une mutation est définitive : oublie ce nœud (clic droit) pour en choisir une autre."))
			else:
				open_choice(id)
		return
	if not panels.plan_mode:
		# Un nœud à règle (flétri, mutation sans sa compétence, incompatible) dit pourquoi il résiste.
		var set: Dictionary = Game.allocated.duplicate()
		for step in panels.planner.path_to(id):
			var why: String = Game.lock_reason(step, set)
			if why != "":
				panels.say(why if step == id else Loc.t("Ce chemin passe par « %s ». %s") % [SkillTree.node_name(Game.tree.nodes[step]), why])
				return
			set[step] = true
	panels.click(id)


func _on_node_allocated(node: Dictionary) -> void:
	if visible and not Settings.reduce_effects:
		# La sève part du voisin déjà appris le plus proche de la graine, puis le nœud éclôt.
		# Les nœuds d'un même chemin s'allument l'un après l'autre.
		var id: int = node["id"]
		var from := -1
		for m in node["neighbors"]:
			if Game.allocated.has(m) and (from < 0 or Game.tree.nodes[m]["pos"].length() < Game.tree.nodes[from]["pos"].length()):
				from = m
		_blooms[id] = -SAP_FLOW - _bloom_queue if from >= 0 else -_bloom_queue
		if from >= 0:
			_bloom_from[id] = from
		_bloom_queue += SAP_STAGGER
	elif visible:
		_blooms[node["id"]] = 0.0
	if visible and not Settings.reduce_effects and node["type"] in BIG_TYPES:
		_big[node["id"]] = true
	if visible and not node["choices"].is_empty() and Game.choice_index(node["id"]) < 0:
		_choice_queue.append(node["id"])
		_next_choice.call_deferred()


func _next_choice() -> void:
	while _choice == null and not _choice_queue.is_empty():
		var id: int = _choice_queue.pop_front()
		if visible and Game.needs_choice(id):
			open_choice(id)


## Ouvre la fenêtre de choix d'une maîtrise ou d'une mutation apprise.
func open_choice(id: int) -> void:
	close_choice(false)
	var n: Dictionary = Game.tree.nodes[id]
	if n["choices"].is_empty() or not Game.allocated.has(id):
		return
	_choice_id = id
	hover = -1
	var current: int = Game.choice_index(id)
	_choice = Control.new()
	_choice.theme = UiTheme.make()
	_choice.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_choice)
	_choice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choice.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choice.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title := Label.new()
	title.text = SkillTree.node_name(n)
	title.add_theme_font_override("font", UiTheme.font(true))
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Game.tree.node_color(n))
	box.add_child(title)
	var sub := Label.new()
	if n["type"] == "mutation":
		sub.text = Loc.t("Choisis comment « %s » se transforme. Le choix tient tant que ce nœud reste appris.") % Loc.data(str(Content.skills().get(n["mutates"], {}).get("name", n["mutates"])))
	else:
		sub.text = "Choisis un bonus. Tu pourras en changer quand tu veux, sans rien dépenser."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(560, 0)
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color(0.785, 0.733, 0.616))
	box.add_child(sub)
	var first: Button = null
	for i in n["choices"].size():
		var ch: Dictionary = n["choices"][i]
		var b := Button.new()
		var lines := PackedStringArray([Loc.data(str(ch.get("name", ""))) + (Loc.t("   (choix actuel)") if i == current else "")])
		for e in ch.get("effects", []):
			var line := Effects.describe(e)
			if line != "":
				lines.append(line)
		b.text = "\n".join(lines)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(560, 0)
		b.add_theme_font_size_override("font_size", 17)
		if i == current:
			b.add_theme_color_override("font_color", UiTheme.GOLD)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(_pick_choice.bind(i))
		box.add_child(b)
		if first == null or i == current:
			first = b
	var later := Button.new()
	later.text = Loc.key("Fermer") if current >= 0 else Loc.key("Plus tard")
	later.add_theme_font_size_override("font_size", 15)
	later.size_flags_horizontal = Control.SIZE_SHRINK_END
	later.pressed.connect(func():
		_choice_queue.clear()
		close_choice(false))
	box.add_child(later)
	if first != null:
		first.grab_focus.call_deferred()
	panel.resized.connect(_overlay.queue_redraw)
	_overlay.queue_redraw()


func choice_open() -> bool:
	return _choice != null


func _pick_choice(index: int) -> void:
	var id := _choice_id
	var name_of: String = Loc.data(str(Game.tree.nodes[id]["choices"][index].get("name", "")))
	if Game.set_choice(id, index):
		panels.say(Loc.t("%s : %s") % [SkillTree.node_name(Game.tree.nodes[id]), name_of])
		var scene := get_tree().current_scene if is_inside_tree() else null
		if scene != null and scene.has_method("request_autosave"):
			scene.request_autosave()
	close_choice()


func close_choice(next := true) -> void:
	if _choice != null:
		_choice.queue_free()
		_choice = null
		_choice_id = -1
		if is_node_ready():
			_overlay.queue_redraw()
	if next:
		_next_choice()


## Icône d'un nœud (la même que partout ailleurs : Art.icon), calculée une fois par arbre.
func icon_of(n: Dictionary) -> String:
	if not _icons.has(n["id"]):
		_icons[n["id"]] = TreeArt.icon_of(n)
	return _icons[n["id"]]


# --- Couche fixe ---

## Pollen de sève (couche d'ambiance, en coordonnées de l'écran).
func _draw_ambient(c: CanvasItem) -> void:
	if not Settings.reduce_effects:
		TreeArt.motes(c, size, t)


## Calcule la courbe de chaque lien : une courbe de Bézier dont le milieu est écarté de côté,
## du côté (stable) que choisit l'identifiant du lien, pour que l'arbre ait l'air de branches.
func _ensure_curves() -> void:
	var tree = Game.tree
	if _curve_tree == tree and _curves.size() == tree.edges.size():
		return
	_curve_tree = tree
	_curves = []
	_icons = {}
	_edge_index = {}
	for i in tree.edges.size():
		_edge_index[tree.edges[i]] = i
	_skel = TreeArt.skeleton(tree.nodes, tree.edges)
	for e in tree.edges:
		var a: Vector2 = tree.nodes[e.x]["pos"]
		var b: Vector2 = tree.nodes[e.y]["pos"]
		var d := b - a
		var side := 1.0 if ((e.x * 73856093) ^ (e.y * 19349663)) & 8 != 0 else -1.0
		var ctrl := (a + b) * 0.5 + d.orthogonal() * CURVE_BEND * side
		var pts := PackedVector2Array()
		for i in CURVE_SEGS + 1:
			var k := float(i) / CURVE_SEGS
			pts.append(a.lerp(ctrl, k).lerp(ctrl.lerp(b, k), k))
		_curves.append(pts)


## Points d'un lien, un sur `step` (la courbe complète a CURVE_SEGS + 1 points).
func _curve_line(idx: int, step: int) -> PackedVector2Array:
	var pts: PackedVector2Array = _curves[idx]
	if step <= 1:
		return pts
	var out := PackedVector2Array()
	for j in range(0, CURVE_SEGS + 1, step):
		out.append(pts[j])
	return out


## Ajoute à `out` les segments d'un lien, deux points par segment, avec un point sur `step`.
func _curve_segments(out: PackedVector2Array, idx: int, step: int) -> void:
	var pts: PackedVector2Array = _curves[idx]
	var i := 0
	while i < CURVE_SEGS:
		out.append(pts[i])
		out.append(pts[mini(i + step, CURVE_SEGS)])
		i += step


## Point d'un lien à la position k (0 à 1), du côté `reversed` ou non.
func _curve_at(idx: int, k: float, reversed: bool) -> Vector2:
	var pts: PackedVector2Array = _curves[idx]
	if reversed:
		k = 1.0 - k
	var f := clampf(k, 0.0, 1.0) * CURVE_SEGS
	var i := mini(int(f), CURVE_SEGS - 1)
	return pts[i].lerp(pts[i + 1], f - i)


func _draw_world(c: CanvasItem) -> void:
	if _rec.is_empty():
		return
	var tree = Game.tree
	var z: float = _rec["zoom"]
	var level := lod_for(z)
	# Le fond et la silhouette sont posés dessous (_draw_backdrop_quad) ; ici, ce qui est dans la
	# zone enregistrée.
	var area: Rect2 = _rec["area"]
	var keep := area.grow(80.0 / z + 40.0)
	_backdrop_quad.queue_redraw()
	# Marges : brume, cernes, radicelles et spores au-delà de l'arbre (seulement si l'écran y atteint).
	TreeArt.margin(c, _extent(), _branch_colors(), area, z)

	# Feuillage des maîtresses branches, sous le réseau (piste 10, gravure riche).
	# Vue d'ensemble : houppiers par région, qui s'effacent en zoomant (lot C).
	var mass := 1.0 - smoothstep(LOD_ALL * 0.85, LOD_ALL * 1.6, z)
	if TreeArt.botanique > 1:
		TreeArt.crowns(c, _extent(), _branch_colors(), z, keep, mass)
		TreeArt.limbs_foliage(c, _extent(), _branch_colors(), z, keep)
	var batches := _link_batches(level, z)
	if TreeArt.botanique > 1 and level != LOD_OVERVIEW:
		# Ombres portées des branches de bois, à l'opposé de la lumière (en haut à gauche), sous le réseau.
		var is_wood: PackedByteArray = _skel["tree"]
		var wgt: PackedFloat32Array = _skel["weight"]
		var shade := Color(0.0, 0.0, 0.0, 0.2)
		for i in tree.edges.size():
			if is_wood[i] != 1 or wgt[i] < 2.0:
				continue
			var pts: PackedVector2Array = _curves[i]
			if not (keep.has_point(pts[0]) or keep.has_point(pts[CURVE_SEGS])):
				continue
			var lw := TreeArt.limb_width(wgt[i])
			var off := TreeArt.LIGHT_SHADOW * lw * 0.45
			var moved := PackedVector2Array()
			for q in pts:
				moved.append(q + off)
			c.draw_polyline(moved, shade, lw * 0.9)
	TreeArt.flush(c, batches[0])
	TreeArt.flush(c, batches[1])
	if TreeArt.botanique > 0 and level != LOD_OVERVIEW:
		# Planche botanique : écorce gravée sur les liens du squelette qui portent du bois, feuilles sur les plus gros.
		var is_tree: PackedByteArray = _skel["tree"]
		var weight: PackedFloat32Array = _skel["weight"]
		for i in tree.edges.size():
			if is_tree[i] != 1 or weight[i] < 2.0:
				continue
			var pts: PackedVector2Array = _curves[i]
			if not (keep.has_point(pts[0]) or keep.has_point(pts[CURVE_SEGS])):
				continue
			var e: Vector2i = tree.edges[i]
			var line := pts if int(_skel["outer"][i]) == e.y else pts.duplicate()
			if int(_skel["outer"][i]) != e.y:
				line.reverse()
			var lw := TreeArt.limb_width(weight[i])
			var lit: bool = _states[e.x] == "owned" and _states[e.y] == "owned"
			var ink := Color(Art.c("contour"), 0.45) if lit else Color(_edge_color(e).lightened(0.15), 0.3)
			TreeArt.engrave_limb(c, line, lw, TreeArt.limb_width(maxf(1.0, weight[i] - 1.0)) * 0.85, z, TreeArt.botanique, ink)
			if TreeArt.botanique > 1 and weight[i] >= 4.0:
				TreeArt.link_leaves(c, pts, _edge_color(e).darkened(0.35), clampf(lw * 0.7, 5.0, 9.0), i)
	if level == LOD_CLOSE:
		for entry in _sap:
			var i: int = entry[0]
			var pts: PackedVector2Array = _curves[i]
			if keep.has_point(pts[0]) or keep.has_point(pts[CURVE_SEGS]):
				var col: Color = _edge_color(tree.edges[i])
				var w := TreeArt.limb_width(_skel["weight"][i]) if _skel["tree"][i] == 1 else 4.0
				TreeArt.link_leaves(c, pts, col, clampf(w * 0.7, 5.0, 9.0), i)

	var w := 1.0 / z
	# Ombres, volume, anneaux intérieurs et reflets seulement de près.
	var detail := level == LOD_CLOSE
	for n in tree.nodes:
		if not _shown(n, level) or not keep.has_point(n["pos"]):
			continue
		var st: String = _states[n["id"]]
		var p: Vector2 = n["pos"]
		var r := _radius(n, z)
		var col: Color = tree.node_color(n)
		var kind: String = n["type"]
		if kind == "small":
			TreeArt.pearl(c, p, r, st, col, w, detail)
			_draw_seam(c, n, p, r, st, w)
			continue
		if kind == "root":
			TreeArt.seed_node(c, p, r, col, w, detail)
			continue
		# Vue d'ensemble : les nœuds majeurs sortent en relief au-dessus des houppiers.
		var raised := TreeArt.botanique > 1 and level != LOD_CLOSE and not _ashen(n)
		if raised:
			TreeArt.relief_shadow(c, shape_points(kind, p, r), p, r)
		draw_node(c, n, p, r, st, w, level)
		if raised:
			TreeArt.relief_light(c, p, r, w)
		_draw_seam(c, n, p, r * (1.12 if kind == "keystone" else 1.0), st, w)
	_draw_demo_thicket(c, z, level, keep)
	_draw_test_marks(c, "world", 3.0 / z)


## Nœud de frontière hybride : anneau aux deux couleurs, chacune du côté de sa branche.
func _draw_seam(c: CanvasItem, n: Dictionary, p: Vector2, r: float, st: String, w: float) -> void:
	if n["border"] < 0:
		return
	var tree = Game.tree
	TreeArt.border_seam(c, p, r, SkillTree.border_dir(n), tree.branch_color(n["branch"]), tree.branch_color(n["border"]), "locked" if _ashen(n) else st, w)


## Lots de triangles des liens (écorce, puis branches apprises), gardés tant que les états des
## nœuds, le niveau de détail et à peu près le zoom ne changent pas : refaire l'image de la couche
## fixe pendant un zoom ne recalcule pas les liens.
func _link_batches(level: int, z: float) -> Array:
	var key := [level, _states_version]
	if _link_cache.get("key", []) == key and absf(log(z / float(_link_cache["z"]))) < 0.35:
		return _link_cache["batches"]
	var tree = Game.tree
	# Liens : les branches du squelette s'affinent du tronc vers les feuilles (d'autant plus épaisses
	# qu'elles portent de nœuds) ; les autres liens restent fins. Écorce sombre, sauf ceux qui partent
	# d'un nœud appris (teintés de leur branche). Tout en un seul lot de triangles.
	_ensure_curves()
	var step := 4 if level == LOD_OVERVIEW else (2 if level == LOD_MEDIUM else 1)
	var px := 1.0 / z
	var base := TreeArt.batch()
	var lit := TreeArt.batch()
	var edges: Array = tree.edges
	var is_tree: PackedByteArray = _skel["tree"]
	var weight: PackedFloat32Array = _skel["weight"]
	for i in edges.size():
		var e: Vector2i = edges[i]
		var oa: bool = _states[e.x] == "owned"
		var ob: bool = _states[e.y] == "owned"
		var col: Color = _edge_color(e)
		var line := _curve_line(i, step)
		var w0: float
		var w1: float
		if is_tree[i] == 1:
			w0 = TreeArt.limb_width(weight[i])
			w1 = TreeArt.limb_width(maxf(1.0, weight[i] - 1.0)) * 0.85
		else:
			w0 = 2.4
			w1 = 2.4
		# Le lien part du côté de la graine : la ligne est dans le sens de l'arête (e.x → e.y).
		if int(_skel["outer"][i]) == e.x:
			var tmp := w0
			w0 = w1
			w1 = tmp
		w0 = maxf(w0, 1.6 * px)
		w1 = maxf(w1, 1.2 * px)
		if oa and ob:
			continue
		var bk := TreeArt.bark(col)
		if oa or ob:
			var hc := col.lerp(Art.c("texte"), 0.3)
			TreeArt.strip(base, line, w0 + 2.4 * px, w1 + 2.4 * px, Color(Art.c("contour"), 0.7), Color(Art.c("contour"), 0.7))
			TreeArt.strip(base, line, w0, w1, Color(hc.darkened(0.35), 0.85) if oa else Color(bk, 0.9), Color(hc.darkened(0.35), 0.85) if ob else Color(bk, 0.9))
		elif is_tree[i] == 1:
			TreeArt.strip(base, line, w0 + 2.4 * px, w1 + 2.4 * px, Color(Art.c("contour"), 0.55), Color(Art.c("contour"), 0.55))
			TreeArt.strip(base, line, w0, w1, Color(bk.lightened(0.08), 0.9), Color(bk.lightened(0.08), 0.9))
			if level != LOD_OVERVIEW:
				TreeArt.strip(base, line, w0 * 0.3, w1 * 0.3, Color(col.darkened(0.55), 0.35), Color(col.darkened(0.55), 0.35))
		else:
			TreeArt.strip(base, line, w0, w1, Color(Art.c("brume").lightened(0.1), 0.22), Color(Art.c("brume").lightened(0.1), 0.22))
	# Branches apprises : écorce sombre dessous, cœur coloré, filet de sève dessus, feuilles de près.
	for entry in _sap:
		var i: int = entry[0]
		var e: Vector2i = edges[i]
		var col: Color = _edge_color(e)
		var line := _curve_line(i, step)
		var w := TreeArt.limb_width(weight[i]) if is_tree[i] == 1 else 4.0
		var w0 := maxf(w, 4.0 * px)
		var w1 := maxf(w * 0.85, 3.0 * px)
		if int(_skel["outer"][i]) == e.x:
			var tmp := w0
			w0 = w1
			w1 = tmp
		var light := col.lerp(Art.ec("seve", "clair"), 0.35)
		TreeArt.strip(lit, line, w0 * 1.3 + 3.0 * px, w1 * 1.3 + 3.0 * px, Color(Art.c("contour"), 0.85), Color(Art.c("contour"), 0.85))
		TreeArt.strip(lit, line, w0 * 1.15, w1 * 1.15, col.darkened(0.3), col.darkened(0.3))
		TreeArt.strip(lit, line, w0 * 0.75, w1 * 0.75, col, col)
		TreeArt.strip(lit, line, maxf(w0 * 0.28, px), maxf(w1 * 0.28, px), Color(light, 0.75), Color(light, 0.75))
	_link_cache = {"key": key, "z": z, "batches": [base, lit]}
	return [base, lit]


## Dessine un nœud (tout sauf les petits et la graine) : son médaillon à la forme de son type,
## puis ce qui le distingue (icône, rameau, points de choix, cendre). Sert à la couche fixe
## et au médaillon de l'infobulle.
func draw_node(c: CanvasItem, n: Dictionary, p: Vector2, r: float, st: String, w: float, level: int) -> void:
	var col: Color = Game.tree.node_color(n)
	var kind: String = n["type"]
	var detail := level == LOD_CLOSE
	var ashen := _ashen(n)
	var shape := shape_points(kind, p, r)
	var ring_w := maxf(2.0, 1.2 * w) + w
	if ashen:
		# Cendre : médaillon gris, quel que soit l'état.
		TreeArt.medallion(c, shape, p, r, "locked", Art.c("brume").lightened(0.25), w, detail, ring_w)
	else:
		TreeArt.medallion(c, shape, p, r, st, col, w, detail, ring_w)
	if kind == "keystone" and detail:
		# Nœud clé : une seconde couronne autour du losange.
		var crown := shape_points(kind, p, r * 1.28)
		crown.append(crown[0])
		c.draw_polyline(crown, Color(col, 0.55 if st != "locked" else 0.22), maxf(1.5, w))
	var ic := Color(UiTheme.PAPER, 0.9) if st == "owned" else Color(col.r, col.g, col.b, 0.9 if st == "available" else 0.55)
	if ashen and kind != "withered":
		# Nœud d'une grappe d'héritage encore fermée : sa forme se devine sous la cendre, sans icône.
		_draw_ash(c, n, p, r, w)
		return
	match kind:
		"notable", "keystone", "skill", "attack":
			if level == LOD_CLOSE:
				TreeArt.node_icon(c, icon_of(n), p, r * (0.66 if kind == "notable" else (0.5 if kind == "attack" else 0.6)), st, col)
			elif kind == "notable":
				c.draw_circle(p, r * 0.36, col.lerp(Color.WHITE, 0.6) if st == "owned" else Color(col, 0.45))
		"mutation":
			if level != LOD_OVERVIEW:
				_draw_fork(c, p + Vector2(0, r * 0.12), r * 0.42, ic, maxf(r * 0.11, 1.2 * w))
		"mastery":
			if level != LOD_OVERVIEW:
				_draw_mastery_dots(c, n, p, r, st, ic, w)
		"withered":
			if ashen:
				_draw_ash(c, n, p, r, w)
			elif level == LOD_CLOSE:
				TreeArt.node_icon(c, icon_of(n), p, r * 0.66, st, col)
			else:
				c.draw_circle(p, r * 0.36, col.lerp(Color.WHITE, 0.6) if st == "owned" else Color(col, 0.45))


## Couleur d'un lien : celle de son nœud extérieur (mêlée pour un nœud de frontière hybride).
func _edge_color(e: Vector2i) -> Color:
	var n: Dictionary = Game.tree.nodes[e.y]
	return Game.tree.node_color(n if n["branch"] >= 0 else Game.tree.nodes[e.x])


## Contour d'un nœud selon son type (vide = cercle, pour un notable) : losange pour un nœud clé,
## hexagone pour une compétence, triangle pour une mutation, carré pour une maîtrise,
## disque fendu pour un nœud flétri, étoile à quatre épines pour un nœud
## qui change l'attaque de base.
func shape_points(kind: String, p: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	match kind:
		"keystone":
			pts = PackedVector2Array([p + Vector2(0, -r * 1.15), p + Vector2(r, 0), p + Vector2(0, r * 1.15), p + Vector2(-r, 0)])
		"skill":
			for i in 6:
				pts.append(p + Vector2.from_angle(i * TAU / 6.0 - PI / 2.0) * r * 1.08)
		"mutation":
			for i in 3:
				pts.append(p + Vector2(0, r * 0.12) + Vector2.from_angle(i * TAU / 3.0 - PI / 2.0) * r * 1.3)
		"mastery":
			var h := r * 0.9
			pts = PackedVector2Array([p + Vector2(-h, -h), p + Vector2(h, -h), p + Vector2(h, h), p + Vector2(-h, h)])
		"withered":
			# Disque fendu : un contour irrégulier, toujours le même.
			for i in 11:
				var k := 0.86 + 0.14 * absf(sin(i * 2.7 + 0.6))
				pts.append(p + Vector2.from_angle(i * TAU / 11.0 - PI / 2.0) * r * k * 1.05)
		"attack":
			# Étoile à quatre épines : l'attaque de base.
			for i in 8:
				var rr := r * (1.25 if i % 2 == 0 else 0.62)
				pts.append(p + Vector2.from_angle(i * TAU / 8.0 - PI / 2.0) * rr)
	return pts


## Échantillon d'une forme de nœud pour la légende (tree_legend.gd), comme au zoom moyen : kind est
## un type de nœud, ou « border » pour un nœud de frontière (anneau aux couleurs de deux branches).
func draw_kind_sample(c: CanvasItem, kind: String, p: Vector2, r: float, col: Color) -> void:
	var st := "available"
	var ring_w := 1.8
	var ic := Color(col, 0.9)
	match kind:
		"small":
			TreeArt.pearl(c, p, r * 0.55, st, col, 0.8, false, Vector2.UP)
		"border":
			var tree = Game.tree
			TreeArt.medallion(c, PackedVector2Array(), p, r * 0.78, st, col, 0.6, false, ring_w)
			c.draw_circle(p, r * 0.28, Color(col, 0.45))
			var a: Color = tree.branch_color(0) if tree != null else UiTheme.RED
			var b: Color = tree.branch_color(1) if tree != null else UiTheme.LEAF
			TreeArt.border_seam(c, p, r * 0.78, Vector2.RIGHT, a, b, st, 0.6)
		"withered":
			# Comme dans l'arbre tant qu'il n'est pas libéré : médaillon de cendre fendu.
			TreeArt.medallion(c, shape_points(kind, p, r), p, r, "locked", Art.c("brume").lightened(0.25), 0.6, false, ring_w)
			_draw_ash(c, {"uid": "legende"}, p, r, 0.8)
		_:
			var sr := r * (0.8 if kind in ["mutation", "attack"] else 1.0)
			TreeArt.medallion(c, shape_points(kind, p, sr), p, sr, st, col, 0.6, false, ring_w)
			match kind:
				"notable":
					c.draw_circle(p, r * 0.32, Color(col, 0.45))
				"mutation":
					_draw_fork(c, p + Vector2(0, sr * 0.12), sr * 0.42, ic, maxf(sr * 0.11, 1.2))
				"mastery":
					for i in 3:
						var q := p + Vector2((i - 1) * r * 0.5, 0)
						if i == 1:
							c.draw_circle(q, r * 0.17, ic)
						else:
							c.draw_arc(q, r * 0.14, 0.0, TAU, 10, ic, 1.0)


## Mutation : un rameau qui se divise en deux.
func _draw_fork(c: CanvasItem, p: Vector2, s: float, col: Color, lw: float) -> void:
	c.draw_line(p + Vector2(0, s), p, col, lw)
	c.draw_line(p, p + Vector2(-s * 0.8, -s * 0.9), col, lw)
	c.draw_line(p, p + Vector2(s * 0.8, -s * 0.9), col, lw)


## Maîtrise : un point par choix, celui qui est choisi est plein.
func _draw_mastery_dots(c: CanvasItem, n: Dictionary, p: Vector2, r: float, st: String, col: Color, w: float) -> void:
	var count: int = n["choices"].size()
	var chosen: int = Game.choice_index(n["id"]) if st == "owned" else -1
	var gap := r * 0.52
	for i in count:
		var q := p + Vector2((i - (count - 1) / 2.0) * gap, 0)
		if i == chosen:
			c.draw_circle(q, r * 0.2, col)
		else:
			c.draw_arc(q, r * 0.15, 0.0, TAU, 12, col, maxf(r * 0.07, w))


## Nœud flétri : fissures et flocons de cendre, toujours aux mêmes endroits pour un nœud donné.
func _draw_ash(c: CanvasItem, n: Dictionary, p: Vector2, r: float, w: float) -> void:
	var lw := maxf(r * 0.09, w)
	var crack := Color(ASH, 0.85)
	c.draw_polyline(PackedVector2Array([p + Vector2(-r * 0.15, -r * 0.8), p + Vector2(r * 0.1, -r * 0.3), p + Vector2(-r * 0.2, r * 0.1), p + Vector2(r * 0.05, r * 0.75)]), crack, lw)
	c.draw_line(p + Vector2(r * 0.1, -r * 0.3), p + Vector2(r * 0.6, -r * 0.1), crack, lw)
	c.draw_line(p + Vector2(-r * 0.2, r * 0.1), p + Vector2(-r * 0.65, r * 0.35), crack, lw)
	var h: int = absi(hash(n["uid"]))
	for i in 7:
		var a := (h % 1000) / 1000.0 * TAU + i * 0.9
		var d := r * (1.25 + 0.35 * ((h >> (i * 3)) & 7) / 7.0)
		c.draw_circle(p + Vector2.from_angle(a) * d, r * (0.07 + 0.05 * ((h >> (i * 2)) & 3) / 3.0), Color(ASH, 0.55))


## Démo : les nœuds que seul le jeu complet ouvre disparaissent sous une ronce épaisse, comme les
## régions fermées du monde (demo_wall.gd) : masses sombres, tiges à épines et baies, d'un nœud fermé
## à l'autre le long de leurs liens. Dessiné dans la couche fixe (une fois par vue). L'infobulle
## dit seulement « Dans le jeu complet. ».
const THICKET_DARK := Color(0.075, 0.04, 0.05, 0.94)
const THICKET_STEM := Color(0.17, 0.085, 0.1)
const THICKET_LIGHT := Color(0.3, 0.15, 0.17, 0.85)
const THICKET_THORN := Color(0.36, 0.19, 0.2)
const THICKET_BERRY := Color(0.72, 0.17, 0.2)


func _draw_demo_thicket(c: CanvasItem, z: float, level: int, keep: Rect2) -> void:
	if _demo_ids.is_empty():
		return
	var tree = Game.tree
	var closed := {}
	for id in _demo_ids:
		closed[id] = true
	var w := 1.0 / z
	# Les liens entre deux nœuds fermés : une haie continue.
	for e in tree.edges:
		if not (closed.has(e.x) and closed.has(e.y)):
			continue
		var a: Vector2 = tree.nodes[e.x]["pos"]
		var b: Vector2 = tree.nodes[e.y]["pos"]
		if not (keep.has_point(a) or keep.has_point(b)):
			continue
		var r := minf(_radius(tree.nodes[e.x], z), _radius(tree.nodes[e.y], z))
		c.draw_line(a, b, THICKET_DARK, r * 2.6, true)
		_thorny_stem(c, a, b, maxf(r * 0.35, 1.5 * w), hash([e.x, e.y]))
	for id in _demo_ids:
		var n: Dictionary = tree.nodes[id]
		var p: Vector2 = n["pos"]
		if not keep.has_point(p):
			continue
		var r := _radius(n, z)
		var h: int = absi(hash(n["uid"]))
		c.draw_colored_polygon(Art.ellipse(p, r * 1.75, r * 1.5, 14), THICKET_DARK)
		for k in 3:
			var a := float((h >> (k * 4)) & 15) / 16.0 * PI + k * 1.1
			var dir := Vector2.from_angle(a)
			_thorny_stem(c, p - dir * r * 1.9, p + dir * r * 1.9, maxf(r * 0.3, 1.5 * w), h + k)
		if h % 3 == 0:
			var bp := p + Vector2.from_angle(float(h % 628) / 100.0) * r * 0.9
			c.draw_circle(bp, maxf(r * 0.2, 1.2 * w), THICKET_BERRY)
			c.draw_circle(bp - Vector2(1, 1) * r * 0.06, maxf(r * 0.07, 0.6 * w), Color(1, 0.7, 0.7, 0.7))


## Tige de ronce légèrement courbée de « a » à « b », épines de part et d'autre.
func _thorny_stem(c: CanvasItem, a: Vector2, b: Vector2, width: float, salt: int) -> void:
	var dir := (b - a).normalized()
	var nm := dir.orthogonal()
	var bend := (float(absi(salt) % 7) - 3.0) / 3.0 * a.distance_to(b) * 0.12
	var pts := PackedVector2Array()
	for i in 6:
		var t := i / 5.0
		pts.append(a.lerp(b, t) + nm * sin(t * PI) * bend)
	c.draw_polyline(pts, THICKET_STEM, width, true)
	c.draw_polyline(pts, THICKET_LIGHT, width * 0.35, true)
	for i in range(1, 5):
		var d := (pts[i + 1] - pts[i - 1]).normalized()
		var o := d.orthogonal() * (1.0 if (i + salt) % 2 == 0 else -1.0)
		var base := pts[i]
		c.draw_colored_polygon(PackedVector2Array([base - d * width * 0.7, base + d * width * 0.7, base + (o + d * 0.6).normalized() * width * 2.4]), THICKET_THORN)


# --- Couche animée ---

func _draw_anim(c: CanvasItem) -> void:
	var tree = Game.tree
	var w := 1.0 / zoom
	var view := _tree_view(40.0 / zoom)
	if _can_buy:
		var level := lod()
		for id in _available:
			var n: Dictionary = tree.nodes[id]
			if not _shown(n, level) or not view.has_point(n["pos"]):
				continue
			var r := _radius(n, zoom) * (1.3 if n["type"] == "mutation" else 1.0)
			TreeArt.invite(c, n["pos"], r, tree.node_color(n), t, w, id * 0.7)
	# Un choix reste à faire sur ces nœuds appris : anneau doré qui pulse.
	if not _pending.is_empty():
		var beat := 0.5 + 0.5 * sin(t * 5.0)
		for id in _pending:
			var n: Dictionary = tree.nodes[id]
			var rr := _radius(n, zoom) * 1.35 + maxf(3.0, 3.0 * w)
			c.draw_arc(n["pos"], rr, 0.0, TAU, 32, Color(UiTheme.GOLD, 0.4 + 0.6 * beat), maxf(3.0, 2.0 * w))
			var a := t * 1.2
			c.draw_arc(n["pos"], rr + maxf(5.0, 5.0 * w), a, a + PI * 0.6, 12, Color(UiTheme.GOLD, 0.5), maxf(2.0, 1.4 * w))
			c.draw_arc(n["pos"], rr + maxf(5.0, 5.0 * w), a + PI, a + PI * 1.6, 12, Color(UiTheme.GOLD, 0.5), maxf(2.0, 1.4 * w))
	if hover >= 0:
		var n: Dictionary = tree.nodes[hover]
		TreeArt.hover_mark(c, n["pos"], _radius(n, zoom), tree.node_color(n), t, _hover_since, w)
	# Plan, chemin vers le nœud survolé et résultats de la recherche.
	panels.draw_overlay(c)


## Partie de l'arbre visible à l'écran (coordonnées de l'arbre), agrandie de margin.
func _tree_view(margin: float) -> Rect2:
	return Rect2(to_tree(Vector2.ZERO), size / zoom).grow(margin)


# --- Image de la couche fixe ---

## Pixels réels par unité de l'interface (l'étirement de la fenêtre) : l'image est nette à toute résolution.
func _pixel_scale() -> float:
	var vp := get_viewport()
	return vp.get_final_transform().get_scale().x if vp != null else 1.0


## Refait l'image de la couche fixe si elle ne correspond plus à la vue. Pendant un zoom ou un
## déplacement à la souris, l'image en cours est agrandie ou déplacée, et refaite seulement quand
## le mouvement s'arrête, quand elle s'écarte trop du zoom, ou quand l'écran sort de l'image.
func _update_cache() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	if _backdrop_wait > 0:
		_backdrop_wait -= 1
		if _backdrop_wait == 0:
			_cache_ok = false
	if not _cache_ok or not _interactive:
		if not _cache_ok or zoom != _cache_zoom or cam != _cache_cam:
			_render_cache()
		return
	var k := zoom / _cache_zoom
	var covered := _cache_rect().encloses(Rect2(Vector2.ZERO, size))
	# Pendant le mouvement, au plus une image refaite tous les CACHE_GAP s.
	# Un saut de zoom (bouton « Vue d'ensemble », recherche) ne doit pas laisser une image périmée
	# (un rectangle aux bords durs dans le vide) : on la refait tout de suite.
	# L'écran qui sort de l'image (glisser vite) la fait refaire tout de suite : sinon une bande vide,
	# aux bords durs, suivait le bord de l'image jusqu'à CACHE_GAP s (une trentaine d'images à 144 Hz).
	var jump := k < CACHE_JUMP.x or k > CACHE_JUMP.y
	var rushed := not covered or jump or ((k < CACHE_RATIO.x or k > CACHE_RATIO.y) and t - _cache_time >= CACHE_GAP)
	if rushed:
		# En dézoomant, l'image est faite un peu plus loin que la vue : elle couvre l'écran plus longtemps.
		_render_cache(zoom * (CACHE_AHEAD if k < 1.0 else 1.0))
	elif k != 1.0 and _idle >= CACHE_SETTLE:
		_render_cache()
	elif _idle >= CACHE_SETTLE and covered:
		_interactive = false


## Demande le rendu d'une image (SubViewport) pour cette image-ci, avec l'état actuel de ses nœuds.
## Remettre UPDATE_ONCE sur une image qui l'a déjà ne relance rien : on repasse par UPDATE_DISABLED.
## L'image et la géométrie qui la pose à l'écran (_cache_cam, _cache_zoom) changent ensemble, dans la
## même image : rien ne peut les désaccorder. (L'ancien décalage « d'une image » venait de
## l'interpolation physique, coupée dans _ready, et non d'un rendu en retard.)
func _render_once(vp: SubViewport) -> void:
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## Replace les couches vivantes sur l'image de la couche fixe (calage au pixel, _snap).
func _place_layers() -> void:
	_update_snap()
	var os := _open_scale()
	_world.position = view_center() - cam * zoom * os + _snap
	_world.scale = Vector2(zoom, zoom) * os
	_view.queue_redraw()
	_labels.queue_redraw()


func _render_cache(rz := -1.0) -> void:
	if rz <= 0.0:
		rz = zoom
	var ps := _pixel_scale()
	# Taille en pixels entiers d'abord : l'image se pose alors sans être étirée d'une fraction de pixel.
	var px := Vector2i((size * (1.0 + 2.0 * CACHE_PAD) * ps).ceil())
	_cache_logical = Vector2(px) / ps
	if _cache_vp.size != px:
		_cache_vp.size = px
	_cache_px = ps
	_cache_zoom = rz
	_cache_cam = cam
	if _backdrop_version != _states_version:
		_render_backdrop()
	# La couche fixe n'est réenregistrée que si ses états, son niveau de détail ou (de plus de 30 %)
	# son zoom ont changé, ou si l'image sort de la zone qu'elle a enregistrée.
	var area := Rect2(cam - _cache_logical / 2.0 / rz, _cache_logical / rz)
	if _rec.get("version", -1) != _states_version or _rec["level"] != lod_for(rz) or absf(log(rz / float(_rec["zoom"]))) > 0.3 \
			or not (_rec["area"] as Rect2).encloses(area):
		_rec = {"version": _states_version, "level": lod_for(rz), "zoom": rz, "area": area.grow(maxf(area.size.x, area.size.y) * 0.5)}
		_static.queue_redraw()
	_static.scale = Vector2.ONE * rz * ps
	_static.position = (_cache_logical / 2.0 - cam * rz) * ps
	_render_once(_cache_vp)
	_cache_time = t
	_cache_ok = true
	_interactive = false
	_place_layers()


## Rayon (coordonnées de l'arbre) du carré couvert par l'image du fond et de la silhouette.
func _backdrop_radius() -> float:
	return _extent() * 1.25


## Refait l'image du fond et de la silhouette (la sève monte dans les branches quand on apprend).
## L'image de la couche fixe est refaite à l'image suivante, une fois celle-ci prête.
func _render_backdrop() -> void:
	_backdrop_version = _states_version
	var k := BACKDROP_PX / (2.0 * _backdrop_radius())
	_backdrop.scale = Vector2(k, k)
	_backdrop.position = Vector2.ONE * BACKDROP_PX / 2.0
	_backdrop.queue_redraw()
	_render_once(_backdrop_vp)
	_backdrop_wait = 2


## Pose l'image du fond (opaque) et remplit de la couleur du fond ce qu'elle ne couvre pas.
func _draw_backdrop_quad(c: CanvasItem) -> void:
	if _rec.is_empty():
		return
	var area: Rect2 = _rec["area"]
	var br := _backdrop_radius()
	var sq := Rect2(-br, -br, 2.0 * br, 2.0 * br)
	var cut := area.intersection(sq)
	if cut.size.x <= 0.0 or cut.size.y <= 0.0:
		c.draw_rect(area, BG)
		return
	# Les bandes autour du carré : dessus, dessous, gauche, droite.
	for r in [Rect2(area.position.x, area.position.y, area.size.x, cut.position.y - area.position.y),
			Rect2(area.position.x, cut.end.y, area.size.x, area.end.y - cut.end.y),
			Rect2(area.position.x, cut.position.y, cut.position.x - area.position.x, cut.size.y),
			Rect2(cut.end.x, cut.position.y, area.end.x - cut.end.x, cut.size.y)]:
		if r.size.x > 0.0 and r.size.y > 0.0:
			c.draw_rect(r, BG)
	# Pixels d'écran par texel du fond : au-delà de 1,5, on adoucit (jusqu'à un texel et demi vers 4).
	var mag := c.get_global_transform().get_scale().x * 2.0 * br / BACKDROP_PX
	_backdrop_mat.set_shader_parameter("soft", clampf((mag - 1.5) / 2.5, 0.0, 1.0) * 1.5)
	c.draw_texture_rect(_backdrop_vp.get_texture(), sq, false)


func _branch_colors() -> Array:
	var colors: Array = []
	for bi in SkillTree.BRANCHES.size():
		colors.append(Game.tree.branch_color(bi))
	return colors


func _draw_backdrop(c: CanvasItem) -> void:
	var br := _backdrop_radius()
	c.draw_rect(Rect2(-br, -br, 2.0 * br, 2.0 * br), BG)
	var colors: Array = _branch_colors()
	var z := _backdrop.scale.x
	TreeArt.background(c, _extent(), colors, _rings, z)
	TreeArt.silhouette(c, _extent(), colors, _branch_sap, z)
	_draw_test_marks(c, "backdrop", 4.0 / z)


## Décalage (moins d'un pixel) qui pose l'image de la couche fixe sur la grille des pixels réels.
## Les couches vivantes (_world) et les libellés le reprennent : sinon, pendant un déplacement,
## les halos et les libellés bougeraient d'un demi-pixel par rapport aux nœuds de l'image.
var _snap := Vector2.ZERO


func _update_snap() -> void:
	var rect := _cache_rect()
	if _cache_ok and absf(rect.size.x - _cache_logical.x) < 0.01:
		_snap = (rect.position * _cache_px).round() / _cache_px - rect.position
	else:
		_snap = Vector2.ZERO


## Où l'image de la couche fixe se pose à l'écran pour la vue actuelle (avec l'agrandissement
## de l'ouverture, centré sur la zone de l'arbre).
func _cache_rect() -> Rect2:
	var s := zoom * _open_scale()
	var origin := ((-_cache_logical / 2.0) / _cache_zoom + _cache_cam - cam) * s + view_center()
	return Rect2(origin, _cache_logical * s / _cache_zoom)


## Pose l'image de la couche fixe (couche _view). Nette au pixel près quand le zoom est le sien ;
## sans mélange quand elle est opaque et couvre tout l'écran (le cas habituel).
func _draw_view(c: CanvasItem) -> void:
	if not _cache_ok:
		c.draw_rect(Rect2(Vector2.ZERO, size), BG)
		return
	var rect := _cache_rect()
	var alpha := _world.modulate.a
	var exact := absf(rect.size.x - _cache_logical.x) < 0.01
	if exact:
		rect.position = (rect.position * _cache_px).round() / _cache_px
	var whole := rect.encloses(Rect2(Vector2.ZERO, size))
	if not whole or alpha < 1.0:
		c.draw_rect(Rect2(Vector2.ZERO, size), BG)
	c.draw_texture_rect(_cache_vp.get_texture(), rect, false, Color(1, 1, 1, alpha))
	var opaque := whole and alpha >= 1.0
	if (c.material != null) != opaque:
		c.set_deferred("material", _opaque_mat if opaque else null)
	_set_no_clear.call_deferred(opaque)
	var filter := CanvasItem.TEXTURE_FILTER_NEAREST if exact else CanvasItem.TEXTURE_FILTER_LINEAR
	if c.texture_filter != filter:
		c.set_deferred("texture_filter", filter)


## L'arbre opaque recouvre toute la fenêtre : inutile de l'effacer avant chaque image.
func _set_no_clear(on: bool) -> void:
	on = on and visible and is_inside_tree()
	if on == _no_clear or not is_inside_tree():
		return
	_no_clear = on
	RenderingServer.viewport_set_clear_mode(get_viewport().get_viewport_rid(),
		RenderingServer.VIEWPORT_CLEAR_NEVER if on else RenderingServer.VIEWPORT_CLEAR_ALWAYS)


func _exit_tree() -> void:
	_set_no_clear(false)


## Fermeture : l'image de l'arbre reste un instant au-dessus du jeu, se réduit et s'efface.
func _play_close() -> void:
	if Settings.reduce_effects or not _cache_ok or get_parent() == null:
		return
	if _closing != null:
		_closing.queue_free()
	var rect := _cache_rect()
	_closing = TextureRect.new()
	_closing.texture = _cache_vp.get_texture()
	_closing.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_closing.stretch_mode = TextureRect.STRETCH_SCALE
	_closing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_closing.position = rect.position
	_closing.size = rect.size
	_closing.pivot_offset = view_center() - rect.position
	get_parent().add_child(_closing)
	var snap := _closing
	var tw := snap.create_tween().set_parallel(true)
	tw.tween_property(snap, "modulate:a", 0.0, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(snap, "scale", Vector2(0.95, 0.95), 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.chain().tween_callback(func():
		if _closing == snap:
			_closing = null
		snap.queue_free())



func _draw_life(c: CanvasItem) -> void:
	var tree = Game.tree
	var level := lod()
	var view := _tree_view(60.0 / zoom)
	# La graine d'origine rayonne.
	var root: Dictionary = tree.nodes[0]
	if view.has_point(root["pos"]):
		# Après la Flétrissure (« Six bras ») : les grands rayons prennent les couleurs des six branches.
		var arms: Array = []
		if Game.flags.get(Heritage.FINALE_FLAG, false):
			for bi in SkillTree.BRANCHES.size():
				arms.append(tree.branch_color(bi))
		TreeArt.seed_rays(c, root["pos"], _radius(root, zoom), tree.branch_color(-1), t, arms)
	# Les nœuds appris respirent ; les nœuds flétris couverts de cendre fument.
	for id in _owned_ids:
		var n: Dictionary = tree.nodes[id]
		if view.has_point(n["pos"]):
			TreeArt.owned_halo(c, n["pos"], _radius(n, zoom), tree.node_color(n), t, id * 1.3)
	if level != LOD_OVERVIEW:
		for id in _ashen_ids:
			var n: Dictionary = tree.nodes[id]
			if view.has_point(n["pos"]):
				TreeArt.embers(c, n["pos"], _radius(n, zoom), t, id)
	_draw_sap(c)
	_draw_blooms(c)
	_draw_effects(c, view)
	_draw_test_marks(c, "life", 3.0 / zoom)
	# Ouverture : une onde de sève part de la graine et parcourt l'arbre.
	if _intro < TreeArt.INTRO_DUR:
		var k := _intro / TreeArt.INTRO_DUR
		var rr := _extent() * 1.05 * Anim.ease_out(k)
		var col := Art.ec("seve", "clair")
		c.draw_arc(Vector2.ZERO, rr, 0.0, TAU, 96, Color(col, 0.45 * (1.0 - k)), maxf(4.0, 14.0 * (1.0 - k)) / zoom)
		c.draw_arc(Vector2.ZERO, rr * 0.9, 0.0, TAU, 96, Color(col, 0.15 * (1.0 - k)), maxf(8.0, 40.0 * (1.0 - k)) / zoom)


func _draw_test_marks(c: CanvasItem, layer: String, half: float) -> void:
	if test_marks.is_empty():
		return
	var spec: Dictionary = test_marks.get(layer, {})
	for p in spec.get("points", []):
		c.draw_rect(Rect2(p - Vector2.ONE * maxf(half, spec.get("min_half", 0.0)), Vector2.ONE * 2.0 * maxf(half, spec.get("min_half", 0.0))), spec["color"])


## Sève : de petites lueurs qui circulent le long des liens appris, de l'origine vers l'extérieur.
func _draw_sap(c: CanvasItem) -> void:
	if _sap.is_empty():
		return
	var tree = Game.tree
	var base := maxf(6.0, 2.5 / zoom)
	var view := _tree_view(base * 4.0)
	for entry in _sap:
		var i: int = entry[0]
		var reversed: bool = entry[1]
		# Un passage dure environ 2 s, suivi d'une pause : les lueurs ne forment pas un défilé régulier.
		var u := fposmod(t * 0.5 + entry[2] * 1.7, 1.7)
		if u > 1.0:
			continue
		var head := _curve_at(i, u, reversed)
		if not view.has_point(head):
			continue
		var col: Color = _edge_color(tree.edges[i]).lerp(Color.WHITE, 0.55)
		var fade := sin(u * PI)
		if TreeArt.botanique > 0 and _skel["tree"][i] == 1:
			# Planche botanique : la sève coule dans le fil du bois (côté lumière de la branche) et suit
			# sa courbe, au lieu de couper au plus court.
			var lw := TreeArt.limb_width(_skel["weight"][i])
			var trail := PackedVector2Array()
			var cols := PackedColorArray()
			for j in 7:
				var uj := maxf(u - 0.18 * (1.0 - j / 6.0), 0.0)
				var a := _curve_at(i, maxf(uj - 0.01, 0.0), reversed)
				var b := _curve_at(i, minf(uj + 0.01, 1.0), reversed)
				var side := (b - a).orthogonal().normalized()
				if side.dot(TreeArt.LIGHT_SHADOW) > 0.0:
					side = -side
				trail.append(_curve_at(i, uj, reversed) + side * lw * 0.22)
				cols.append(Color(col, (0.1 + 0.5 * j / 6.0) * fade))
			head = trail[6]
			c.draw_polyline_colors(trail, cols, base * 0.5)
		else:
			var tail := _curve_at(i, maxf(u - 0.18, 0.0), reversed)
			var mid := _curve_at(i, maxf(u - 0.09, 0.0), reversed)
			c.draw_line(tail, mid, Color(col, 0.25 * fade), base * 0.4)
			c.draw_line(mid, head, Color(col, 0.55 * fade), base * 0.55)
		c.draw_circle(head, base * 1.25, Color(col, 0.18 * fade))
		c.draw_circle(head, base * 0.5, Color(col, 0.95 * fade))
		c.draw_circle(head, base * 0.22, Color(1, 1, 1, fade))


## Éclosion d'un nœud appris (TreeArt.bloom).
## Avant d'éclore (temps négatif), une goutte de sève coule le long du lien depuis le voisin appris.
func _draw_blooms(c: CanvasItem) -> void:
	var tree = Game.tree
	for id in _blooms:
		var n: Dictionary = tree.nodes[id]
		var k: float = _blooms[id]
		var col: Color = tree.node_color(n)
		if k < 0.0:
			if k > -SAP_FLOW and _bloom_from.has(id):
				var from: int = _bloom_from[id]
				var ei: int = _edge_index.get(Vector2i(mini(id, from), maxi(id, from)), -1)
				if ei >= 0:
					var u := 1.0 + k / SAP_FLOW
					var reversed: bool = tree.edges[ei].x == id
					TreeArt.sap_drop(c, _curve_at(ei, Anim.ease_in_out(u), reversed), _curve_at(ei, maxf(Anim.ease_in_out(u) - 0.2, 0.0), reversed), col, maxf(6.0, 2.5 / zoom))
			continue
		if _big.has(id):
			var cfg := _cfg("flower")
			TreeArt.flower(c, n["pos"], _radius(n, zoom), col, k / _bloom_dur(id), int(cfg.get("petals", 14)), 1.0 / zoom, id, float(cfg.get("reach", 9.0)), Settings.reduce_effects)
			continue
		var petals := 6 if n["type"] == "small" else (8 if n["type"] == "notable" else 10)
		TreeArt.bloom(c, n["pos"], _radius(n, zoom), col, k / BLOOM_DUR, petals, 1.0 / zoom, id)


# --- Apprendre, oublier, recomposer (jalon Éclat G) ---

const BIG_TYPES := ["keystone", "mastery", "mutation"]


func _cfg(section: String) -> Dictionary:
	return Content.feel().get("tree", {}).get(section, {})


## Durée de l'éclosion d'un nœud : plus longue pour la grande fleur.
func _bloom_dur(id: int) -> float:
	return float(_cfg("flower").get("time", 1.5)) if _big.has(id) else BLOOM_DUR


## Vrai s'il reste une animation à jouer (les tests attendent qu'elle finisse).
func effects_active() -> bool:
	return not (_blooms.is_empty() and _wilts.is_empty() and _glints.is_empty() and _contours.is_empty() and _ash_falls.is_empty()) or _wave >= 0.0 or _flash_k > 0.0 or _diff_queued


func _clear_effects() -> void:
	_big.clear()
	_wilts.clear()
	_wilt_to.clear()
	_glints.clear()
	_contours.clear()
	_ash_falls.clear()
	_wave = -1.0
	_flash_k = 0.0
	_flash_times.clear()
	_diff = {"added": [], "removed": []}
	_switching = false


## Début de la grande fleur : éclair d'écran doux (jamais plus de « flash_per_second » par seconde),
## ou, s'il est coupé (Réglages) ou déjà trop fréquent, un simple contour lumineux autour du nœud.
func _flower_burst(id: int) -> void:
	var cfg := _cfg("flower")
	_flash_times = _flash_times.filter(func(x): return t - x < 1.0)
	if Settings.flash_strength() > 0.0 and _flash_times.size() < int(cfg.get("flash_per_second", 3)):
		_flash_times.append(t)
		_flash_k = 1.0
		_flash_col = Game.tree.node_color(Game.tree.nodes[id]).lerp(Color.WHITE, 0.6)
	else:
		_contours[id] = 0.0


func _step_effects(delta: float) -> void:
	if _flash_k > 0.0:
		_flash_k = maxf(0.0, _flash_k - delta / maxf(float(_cfg("flower").get("flash_time", 0.4)), 0.05))
		_overlay.queue_redraw()
	var wt := float(_cfg("wilt").get("time", 0.9))
	for id in _wilts.keys():
		_wilts[id] += delta
		if _wilts[id] >= wt:
			_wilts.erase(id)
			_wilt_to.erase(id)
	var gt := float(_cfg("recompose").get("glint_time", 0.5))
	for id in _glints.keys():
		_glints[id] += delta
		if _glints[id] >= gt:
			_glints.erase(id)
	for id in _contours.keys():
		_contours[id] += delta
		if _contours[id] >= 0.6:
			_contours.erase(id)
	for id in _ash_falls.keys():
		_ash_falls[id] += delta
		if _ash_falls[id] >= ASH_FALL_TIME:
			_ash_falls.erase(id)
	if _wave >= 0.0:
		_wave += delta
		if _wave >= float(_cfg("recompose").get("time", 1.2)) + 0.4:
			_wave = -1.0


## Compare les nœuds appris à ceux d'avant : ce qui a disparu se fane, ce qui est apparu sans passer
## par node_allocated (bascule de build) s'allume. Le travail se fait une fois par image
## (call_deferred), quand Game a fini d'émettre (une bascule émet build_switched en dernier).
func _track_changes() -> void:
	var now := {}
	for id in _owned_ids:
		now[id] = true
	var added: Array = _diff["added"]
	var removed: Array = _diff["removed"]
	for id in now:
		if not _prev_owned.has(id):
			added.append(id)
	for id in _prev_owned:
		if not now.has(id):
			removed.append(id)
	_prev_owned = now
	if visible and not _diff_queued and not (added.is_empty() and removed.is_empty()):
		_diff_queued = true
		_apply_changes.call_deferred()
	elif not visible:
		_diff = {"added": [], "removed": []}
		_switching = false


func _apply_changes() -> void:
	_diff_queued = false
	var added: Array = _diff["added"]
	var removed: Array = _diff["removed"]
	_diff = {"added": [], "removed": []}
	var switching := _switching
	_switching = false
	if not visible:
		return
	var tree = Game.tree
	var rcfg := _cfg("recompose")
	var wave: bool = switching or added.size() + removed.size() >= int(rcfg.get("wave_min", 12))
	var reduced := Settings.reduce_effects
	if wave:
		var cap := int(rcfg.get("max", 90))
		if reduced:
			cap = maxi(cap / 3, 1)
		var span := float(rcfg.get("time", 1.2))
		var ext := _extent()
		var by_dist := func(a, b): return tree.nodes[a]["pos"].length() < tree.nodes[b]["pos"].length()
		added.sort_custom(by_dist)
		removed.sort_custom(by_dist)
		# Une vague part de la graine : chaque nœud réagit quand elle passe, les plus proches d'abord.
		for pass_i in 2:
			var list: Array = added if pass_i == 0 else removed
			var step := maxi(ceili(float(list.size()) / cap), 1)
			for i in range(0, list.size(), step):
				var id: int = list[i]
				var delay := span * clampf(tree.nodes[id]["pos"].length() / ext, 0.0, 1.0)
				if pass_i == 0:
					if not _blooms.has(id):
						_glints[id] = -delay
				else:
					_wilts[id] = -delay
					_wilt_to[id] = -1
		_wave = 0.0
		return
	# Un ou quelques oublis : la sève reflue du nœud vers son voisin le plus proche de la graine, puis il se fane.
	if reduced:
		return
	var wcfg := _cfg("wilt")
	var order := removed.duplicate()
	order.sort_custom(func(a, b): return tree.nodes[a]["pos"].length() > tree.nodes[b]["pos"].length())
	var delay := 0.0
	for id in order:
		var to := -1
		for m in tree.nodes[id]["neighbors"]:
			if Game.allocated.has(m) and (to < 0 or tree.nodes[m]["pos"].length() < tree.nodes[to]["pos"].length()):
				to = m
		_wilts[id] = -delay
		_wilt_to[id] = to
		delay = minf(delay + float(wcfg.get("stagger", 0.06)), float(wcfg.get("stagger_max", 0.6)))
	for id in added:
		if not _blooms.has(id):
			_blooms[id] = 0.0


func _draw_effects(c: CanvasItem, view: Rect2) -> void:
	var tree = Game.tree
	var reduced := Settings.reduce_effects
	var w := 1.0 / zoom
	var wcfg := _cfg("wilt")
	var wt := float(wcfg.get("time", 0.9))
	var flow := float(wcfg.get("flow", 0.35))
	for id in _wilts:
		var e: float = _wilts[id]
		if e < 0.0:
			# Le nœud oublié est déjà éteint dans la couche fixe : il garde sa lueur jusqu'à la vague.
			e = 0.0
		var n: Dictionary = tree.nodes[id]
		if not view.has_point(n["pos"]):
			continue
		var k := e / wt
		var col: Color = tree.node_color(n)
		var to: int = _wilt_to.get(id, -1)
		if to >= 0 and k < flow:
			var ei: int = _edge_index.get(Vector2i(mini(id, to), maxi(id, to)), -1)
			if ei >= 0:
				var u := Anim.ease_in_out(k / flow)
				var reversed: bool = tree.edges[ei].y == id
				TreeArt.sap_drop(c, _curve_at(ei, u, reversed), _curve_at(ei, maxf(u - 0.2, 0.0), reversed), col, maxf(6.0, 2.5 / zoom))
		TreeArt.wilt(c, n["pos"], _radius(n, zoom), col, k, w, id, reduced)
	for id in _glints:
		var e: float = _glints[id]
		if e < 0.0:
			continue
		var n: Dictionary = tree.nodes[id]
		if view.has_point(n["pos"]):
			TreeArt.glint(c, n["pos"], _radius(n, zoom), tree.node_color(n), e / float(_cfg("recompose").get("glint_time", 0.5)), w)
	for id in _contours:
		var n: Dictionary = tree.nodes[id]
		if view.has_point(n["pos"]):
			TreeArt.contour(c, n["pos"], _radius(n, zoom), tree.node_color(n), _contours[id] / 0.6, w)
	for id in _ash_falls:
		var e: float = _ash_falls[id]
		var n: Dictionary = tree.nodes[id]
		if view.has_point(n["pos"]):
			TreeArt.ash_fall(c, n["pos"], _radius(n, zoom), maxf(e, 0.0) / ASH_FALL_TIME, id, w, reduced)
	if _wave >= 0.0:
		var span := float(_cfg("recompose").get("time", 1.2))
		var k := minf(_wave / span, 1.0)
		var rr := _extent() * Anim.ease_out(k)
		var fade := 1.0 - maxf(0.0, _wave - span) / 0.4
		var col := Art.ec("seve", "clair")
		c.draw_arc(Vector2.ZERO, rr, 0.0, TAU, 96, Color(col, 0.5 * (1.0 - k * 0.6) * fade), maxf(4.0, 12.0 / zoom))
		if not reduced:
			c.draw_arc(Vector2.ZERO, rr * 0.92, 0.0, TAU, 96, Color(col, 0.16 * fade), maxf(8.0, 34.0 / zoom))


# --- Libellés ---

## Place les libellés visibles sans chevauchement. Chaque entrée : [rect, texte, taille, couleur].
## Ordre de priorité : noms des branches, origine, nœuds clés, puis notables (zoom proche seulement).
## Un libellé essaie quatre places autour de son nœud (dessous, dessus, droite, gauche), puis plus loin ;
## s'il n'en trouve aucune dans l'écran et libre, il n'est pas dessiné.
func layout_labels() -> Array:
	var out: Array = []
	var area := _view_area()
	var placed: Array[Rect2] = []
	var tree = Game.tree
	for bi in SkillTree.BRANCHES.size():
		var rect := _branch_label_rect(bi, zoom, cam)
		if area.encloses(rect) and not _hits(rect, placed):
			placed.append(rect)
			out.append([rect, Loc.data(SkillTree.BRANCHES[bi]["name"]), FONT_BRANCH, tree.branch_color(bi)])

	var level := lod()
	var cands: Array = []
	# Les disques des nœuds importants à l'écran sont des obstacles : aucun texte ne les recouvre.
	var discs: Array[Rect2] = []
	# Les petits nœuds appris ou disponibles (ceux sur lesquels on clique) aussi.
	var hidden := {}
	for id in _demo_ids:
		hidden[id] = true
	for n in tree.nodes:
		if n["type"] == "small" and _states.get(n["id"], "locked") == "locked":
			continue
		# Démo : un nœud sous la ronce n'a pas d'étiquette.
		if hidden.has(n["id"]):
			continue
		var sp := to_screen(n["pos"])
		var sr := _radius(n, zoom) * zoom
		if not area.grow(sr).has_point(sp):
			continue
		discs.append(Rect2(sp - Vector2(sr, sr), Vector2(sr, sr) * 2.0))
		if n["type"] == "small":
			continue
		if not n["type"] in ["root", "keystone", "skill"] and level != LOD_CLOSE:
			continue
		if n["name"] == "":
			continue
		var prio: int = {"root": 0, "keystone": 1, "skill": 1}.get(n["type"], 2)
		cands.append([prio, n, sp, sr])
	cands.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1]["id"] < b[1]["id"])

	for cand in cands:
		var n: Dictionary = cand[1]
		var sp: Vector2 = cand[2]
		var sr: float = cand[3]
		var fs: int = {"root": FONT_ROOT, "keystone": FONT_KEYSTONE, "skill": FONT_KEYSTONE}.get(n["type"], FONT_NOTABLE)
		var label := SkillTree.node_name(n)
		var ts := _text_size(label, fs)
		# Quatre places collées au nœud, puis les mêmes un peu plus loin (autour de l'origine, très entourée).
		var tries := []
		for gap in [4.0, 4.0 + maxf(14.0, sr * 1.5)]:
			tries.append_array([
				Vector2(sp.x - ts.x / 2.0, sp.y + sr + gap),
				Vector2(sp.x - ts.x / 2.0, sp.y - sr - gap - ts.y),
				Vector2(sp.x + sr + gap + 2.0, sp.y - ts.y / 2.0),
				Vector2(sp.x - sr - gap - 2.0 - ts.x, sp.y - ts.y / 2.0),
			])
		for pos in tries:
			var rect := Rect2(pos, ts)
			if not area.encloses(rect) or _hits(rect, placed) or _hits(rect.grow(-1.0), discs):
				continue
			placed.append(rect)
			var st: String = _states.get(n["id"], "locked")
			var col := Color(0.927, 0.867, 0.728, 0.75)
			if n["type"] == "root":
				col = UiTheme.GOLD
			elif st == "owned":
				col = Color(1, 1, 1, 0.95)
			elif not n["type"] in ["keystone", "skill"]:
				col = Color(0.874, 0.817, 0.686, 0.7)
			out.append([rect, label, fs, col])
			break
	return out


func _hits(r: Rect2, rects: Array[Rect2]) -> bool:
	for o in rects:
		if r.intersects(o):
			return true
	return false


func _draw_labels(c: CanvasItem) -> void:
	label_rects.clear()
	for l in layout_labels():
		var rect: Rect2 = l[0]
		var base := Vector2(rect.position.x, rect.position.y + font.get_ascent(l[2]))
		# Fond léger : le texte reste lisible sur les liens et les nœuds qu'il croise.
		c.draw_rect(rect.grow(2.0), Color(BG, 0.55))
		c.draw_string_outline(font, base, l[1], HORIZONTAL_ALIGNMENT_LEFT, -1, l[2], maxi(3, int(l[2] / 4.0)), Color(BG, 0.9))
		c.draw_string(font, base, l[1], HORIZONTAL_ALIGNMENT_LEFT, -1, l[2], l[3])
		label_rects.append(rect)
	_audit_texts()


# --- En-tête et infobulle ---

func _draw_overlay(c: CanvasItem) -> void:
	var tree = Game.tree
	# En-tête, puis bandeau des outils : l'arbre commence sous eux, rien ne se dessine dessous.
	c.draw_rect(Rect2(0, 0, size.x, HEADER_H), Color(0.0642, 0.06, 0.0504))
	c.draw_rect(Rect2(0, HEADER_H, size.x, TOOLBAR_H), Color(0.051, 0.0477, 0.04))
	c.draw_line(Vector2(0, HEADER_H), Vector2(size.x, HEADER_H), Color(UiTheme.GOLD, 0.12), 1.0)
	c.draw_line(Vector2(0, HEADER_H + TOOLBAR_H), Vector2(size.x, HEADER_H + TOOLBAR_H), Color(UiTheme.GOLD, 0.18), 1.0)
	# Un fondu sous le bandeau, pour que l'arbre y glisse doucement.
	for i in 6:
		c.draw_rect(Rect2(0, HEADER_H + TOOLBAR_H + 1 + i * 3, size.x, 3), Color(BG, 0.35 * (1.0 - i / 6.0)))
	if picture_caption != "":
		_draw_picture_header(c)
		return
	c.draw_string(font, Vector2(24, 30), tr("Arbre de vie"), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UiTheme.INK)
	var pts_col := UiTheme.GOLD if Game.points > 0 else UiTheme.SOFT
	c.draw_string(font, Vector2(24, 57), tr("%d point(s) à placer  ·  Niveau %d  ·  %d / %d nœuds") % [Game.points, Game.level, Game.allocated.size(), tree.nodes.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, pts_col)
	c.draw_string(font, Vector2(0, 30), help_text(), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 24, UiTheme.legible(14), Color(0.785, 0.733, 0.616))
	c.draw_string(font, Vector2(0, 52), tr("Chaque nœud appris ravive la région du monde située dans sa direction."), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 24, UiTheme.legible(14), UiTheme.GOLD)
	if hover >= 0:
		_draw_tooltip(c, tree.nodes[hover], _states.get(hover, _state(hover)))
	if _flash_k > 0.0:
		# Éclair doux sur l'arbre (sous le bandeau), qui retombe vite.
		var top := HEADER_H + TOOLBAR_H
		c.draw_rect(Rect2(0, top, size.x, size.y - top), Color(_flash_col, _flash_k * float(_cfg("flower").get("flash_alpha", 0.14)) * Settings.flash_strength()))
	_audit_texts()


## En-tête de l'image partagée : le nom du jeu, le build et la partie, sans aide ni outils.
func _draw_picture_header(c: CanvasItem) -> void:
	var title_font: Font = UiTheme.font(true)
	c.draw_string(title_font, Vector2(24, 50), "Arborescence", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, UiTheme.GOLD) # i18n: non (nom du jeu)
	c.draw_string(font, Vector2(24, HEADER_H + 34), picture_caption, HORIZONTAL_ALIGNMENT_LEFT, size.x - 48, 20, UiTheme.INK)
	c.draw_string(font, Vector2(0, 46), tr("Arbre de vie"), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 24, 22, UiTheme.SOFT)


## Aide de l'en-tête : souris, ou manette quand la dernière entrée en vient (tree_pad.gd).
func help_text() -> String:
	if pad != null and Settings.pad_active():
		return pad.help_text()
	return tr("Clic : apprendre (un nœud ou tout un chemin)   ·   Clic droit : oublier   ·   Glisser : se déplacer   ·   Molette : zoom   ·   Tab / Échap : fermer")


func queue_redraw_header() -> void:
	if is_node_ready():
		_overlay.queue_redraw()


## Déclare au registre d'audit des tests visuels (UiAudit) tous les textes de l'écran :
## libellés placés, en-tête et infobulle. Reconstruit en entier à chaque appel, car les
## libellés et l'en-tête sont dessinés par deux couches différentes. Sans effet hors des tests.
func _audit_texts() -> void:
	if not UiAudit.enabled:
		return
	UiAudit.begin("arbre")
	var branch_names := {}
	for b in SkillTree.BRANCHES:
		branch_names[Loc.data(b["name"])] = true
	for l in layout_labels():
		UiAudit.text("arbre", l[0], l[1], "", branch_names.has(l[1]) and l[2] == FONT_BRANCH)
	var tree = Game.tree
	UiAudit.text_at("arbre", font, Vector2(24, 30), tr("Arbre de vie"), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Transform2D.IDENTITY, "entete", true)
	UiAudit.text_at("arbre", font, Vector2(24, 57), tr("%d point(s) à placer  ·  Niveau %d  ·  %d / %d nœuds") % [Game.points, Game.level, Game.allocated.size(), tree.nodes.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Transform2D.IDENTITY, "entete", true)
	UiAudit.text_at("arbre", font, Vector2(0, 30), help_text(), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 24, UiTheme.legible(14), Transform2D.IDENTITY, "entete", true)
	UiAudit.text_at("arbre", font, Vector2(0, 52), tr("Chaque nœud appris ravive la région du monde située dans sa direction."), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 24, UiTheme.legible(14), Transform2D.IDENTITY, "entete", true)
	if hover >= 0:
		var lines := tooltip_lines(tree.nodes[hover], _states.get(hover, _state(hover)))
		var rect := tooltip_rect(lines)
		var places := _tooltip_layout(lines)
		for i in lines.size():
			var l: Array = lines[i]
			var at: Vector2 = rect.position + Vector2(places[i][0], places[i][1])
			UiAudit.text("arbre", Rect2(at.x, at.y - font.get_ascent(l[1]), _line_width(l), font.get_height(l[1])), l[0], "infobulle", false, Color(0, 0, 0, 0), false, l[1])
	# Fenêtre de choix d'une maîtrise ou d'une mutation (nœuds Control).
	if legend != null:
		legend.audit()
	if _choice != null:
		UiAudit.scan_controls("arbre", _choice)
	if grafts_panel != null and grafts_panel.visible:
		UiAudit.scan_controls("arbre", grafts_panel)


## Lignes de l'infobulle d'un nœud : [texte, taille, couleur, segments], déjà coupées à la largeur
## maximale. Les segments (RichText) colorent les mots-clés (dégâts, poison, vie…) ; une cinquième
## valeur « touche » marque le rappel « Maj : détails », dessiné en touche de clavier.
## Courte par défaut (nom, type, effets, choix, ce que fait le clic) ; avec le détail (Maj maintenue,
## ou L3 à la manette) : synergies, grappe, résonance et statistiques avant → après.
func tooltip_lines(n: Dictionary, st: String, full := detail) -> Array:
	var tree = Game.tree
	var raw: Array = []
	# Démo : un nœud hors démo existe, mais on ne lit pas ce qu'il fait.
	if _demo_ids.has(n["id"]):
		return [[Loc.t(Game.DEMO_LOCK), 15, LOCK_COLOR, [[Loc.t(Game.DEMO_LOCK), LOCK_COLOR, ""]]]]
	var bname: String = Loc.data(SkillTree.BRANCHES[n["branch"]]["name"]) if n["branch"] >= 0 else ""
	raw.append([SkillTree.node_name(n), 18, tree.node_color(n)])
	var sub: String = Loc.t(KIND_LABEL[n["type"]])
	if n["border"] >= 0:
		sub += Loc.t(" · frontière %s et %s · anneau %d") % [bname, Loc.data(SkillTree.BRANCHES[n["border"]]["name"]), n["ring"]]
	elif bname != "":
		sub += Loc.t(" · %s · anneau %d") % [bname, n["ring"]]
	var dim := TIP_DIM
	var ink := TIP_INK
	raw.append([sub, 15, dim])
	for e in n["effects"]:
		var line := Effects.describe(e)
		if line != "":
			raw.append(["• " + line, 14, ink, true])
	if n["desc"] != "":
		raw.append(["• " + Loc.data(n["desc"]), 14, ink, true])
	# « Six bras » : la Flétrissure vaincue, la graine reprend ses six bras (scripts/heritage.gd).
	if n["type"] == "root" and Game.flags.get(Heritage.FINALE_FLAG, false):
		raw.append(["• " + Loc.t("Six bras : la Flétrissure est vaincue, tu peux porter deux nœuds clés d'héritage à la fois."), 14, ink, true])
	var id: int = n["id"]
	var more := false
	# Synergies où entre la forme ou le modificateur d'attaque du nœud (data/synergies.json) :
	# en or celles qui sont actives. Une synergie active se lit toujours ; les possibles, au détail.
	var attack_effects: Array = n["effects"].duplicate()
	for ch in n["choices"]:
		attack_effects.append_array(ch.get("effects", []))
	for h in AttackScript.synergy_hints(attack_effects, Game.attack()):
		if h[1] or full:
			raw.append(["◆ " + h[0], 13, UiTheme.GOLD if h[1] else dim, true])
		else:
			more = true
	# Maîtrise ou mutation : tous les choix, celui qui est fait en doré.
	if not n["choices"].is_empty():
		var chosen: int = Game.choice_index(id) if st == "owned" else -1
		if n["type"] == "mutation":
			raw.append([Loc.t("Transforme « %s » : un seul choix") % Loc.data(str(Content.skills().get(n["mutates"], {}).get("name", n["mutates"]))), 15, dim])
		else:
			raw.append([Loc.t("Un bonus à choisir, modifiable à tout moment"), 15, dim])
		for i in n["choices"].size():
			var ch: Dictionary = n["choices"][i]
			var text := Loc.t("› %s : %s") % [Loc.data(str(ch.get("name", ""))), SkillTree.describe_effects(ch.get("effects", []))]
			raw.append([text + (Loc.t("  (choisi)") if i == chosen else ""), 14, UiTheme.GOLD if i == chosen else (ink if chosen < 0 else dim), true])
		if st == "owned" and chosen < 0:
			raw.append([Loc.t("Clic pour faire ton choix"), 15, UiTheme.GOLD])
		elif st == "owned" and n["type"] == "mastery":
			raw.append([Loc.t("Clic pour changer de bonus"), 15, UiTheme.GOLD])
	# Grappe écrite à la main : avancement et bonus de grappe complète.
	if n["cluster"] != "" and tree.clusters.has(n["cluster"]):
		if full:
			var cl: Dictionary = tree.clusters[n["cluster"]]
			var prog: Array = Game.cluster_progress(n["cluster"])
			raw.append([Loc.t("Grappe « %s » : %d / %d nœuds") % [Loc.data(cl["name"]), prog[0], prog[1]], 15, dim])
			if not cl["effects"].is_empty():
				raw.append([Loc.t("Grappe complète : %s") % SkillTree.describe_effects(cl["effects"]), 15, UiTheme.GOLD if prog[0] == prog[1] else dim, true])
		else:
			more = true
	# Résonance de la branche (des deux branches pour un nœud de frontière) : le prochain palier.
	for bi in [n["branch"], n["border"]]:
		if bi < 0:
			continue
		bname = Loc.data(SkillTree.BRANCHES[bi]["name"])
		var tiers = SkillTree.BRANCHES[bi].get("resonance", [])
		if tiers is Array and not tiers.is_empty():
			if not full:
				more = true
				continue
			var count: int = Game.branch_count(bi)
			var next := {}
			for tier in tiers:
				if count < int(tier.get("count", 0)):
					next = tier
					break
			if next.is_empty():
				raw.append([Loc.t("Résonance de %s : tous les paliers atteints (%d nœuds)") % [bname, count], 15, UiTheme.GOLD])
			else:
				raw.append([Loc.t("Résonance de %s : %d / %d nœuds, puis %s") % [bname, count, int(next["count"]), SkillTree.describe_effects(next.get("effects", []))], 15, dim, true])
	# Ce qu'apporte un nœud appris : les statistiques sans lui → avec lui.
	if st == "owned" and n["type"] != "root":
		if full:
			var gives: Array = panels.planner.preview_without(id)
			if not gives.is_empty():
				raw.append([Loc.t("Ce nœud apporte :"), 15, dim])
				for c in gives:
					raw.append(["   " + c["text"], 14, TreePanels.PLAN, true])
		else:
			more = true
	if st != "owned" and _locks.has(id):
		raw.append([_locks[id], 15, LOCK_COLOR])
	else:
		var tail: Array = panels.tooltip_lines(n, st, full)
		if not full and panels.has_changes(n, st):
			more = true
		for l in tail:
			raw.append(l)
	var maxw := minf(TOOLTIP_MAX_W, size.x - 2.0 * MARGIN - 28.0)
	var lines: Array = []
	for l in raw:
		var fs: int = UiTheme.legible(l[1])
		var runs := RichText.split(l[0], l[2]) if l.size() > 3 and l[3] else [[l[0], l[2], ""]]
		for part in RichText.wrap(runs, font, fs, maxw):
			lines.append([RichText.plain(part), fs, l[2], part])
	# Rappel discret : la touche qui déplie le détail (ou le replie, à la manette).
	var hint := detail_hint(full, more)
	if hint != "":
		var fs := UiTheme.legible(13)
		lines.append([hint, fs, dim, [[hint, dim, ""]], "touche"])
	return lines


## Texte du rappel de la touche de détail : « Maj : détails » (clavier, s'il y a plus à lire),
## « L3 : détails » ou « L3 : résumé » (manette, où la touche bascule). "" : pas de rappel.
func detail_hint(full: bool, more: bool) -> String:
	if not Settings.show_hints:
		return ""
	if pad != null and Settings.pad_active():
		var b := Settings.pad_name_of(JOY_BUTTON_LEFT_STICK)
		if full:
			return Loc.t("%s : résumé") % b
		return Loc.t("%s : détails") % b if more else ""
	if full or not more:
		return ""
	return Loc.t("%s : détails") % Settings.key_name(KEY_SHIFT)


## Nom de la touche (premier mot, avant « : ») d'une ligne de rappel, dessiné dans une touche.
func _key_part(text: String) -> String:
	var i := text.find(" : ")
	if i < 0:
		i = text.find(": ")
	return text.substr(0, i) if i > 0 else ""


## Largeur dessinée d'une ligne de l'infobulle (glyphes des mots-clés et touche comprises).
func _line_width(l: Array) -> float:
	var w := RichText.measure(font, l[3], l[1]) if l.size() > 3 else font.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1]).x
	if l.size() > 4 and l[4] == "touche":
		w += KEYCAP_PAD * 2.0
	return w


## Place de chaque ligne de l'infobulle, par rapport à son coin : [décalage x, ligne de base y].
## Les premières lignes (nom et type) laissent à gauche la place du médaillon du nœud ; un trait
## les sépare du reste.
func _tooltip_layout(lines: Array) -> Array:
	var out: Array = []
	var y := 10.0
	var head := true
	for i in lines.size():
		var l: Array = lines[i]
		if head and y >= TIP_BADGE + 6.0:
			head = false
			y = maxf(y, TIP_BADGE + 4.0) + 8.0
		y += l[1] + 4.0
		out.append([14.0 + (TIP_BADGE if head else 0.0), y])
		y += 4.0
	return out


## Rectangle de l'infobulle : à côté de la souris, retourné si besoin, et toujours dans l'écran.
func tooltip_rect(lines: Array) -> Rect2:
	var w := 0.0
	var places := _tooltip_layout(lines)
	for i in lines.size():
		w = maxf(w, places[i][0] + _line_width(lines[i]))
	var h: float = (places[-1][1] if not places.is_empty() else 0.0) + 12.0
	w += 14.0
	var pos := mouse + Vector2(18, 18)
	# Bord droit : celui de l'écran, ou celui du panneau ouvert à droite (Statistiques, Builds, Héros) quand
	# la souris est à sa gauche : l'infobulle ne passe pas dessous.
	var right := size.x - MARGIN
	var panel_x: float = panels.right_panel_left() - get_global_rect().position.x if panels != null else INF
	if mouse.x < panel_x:
		right = minf(right, panel_x - 8.0)
	if pos.x + w > right:
		pos.x = mouse.x - w - 18.0
	if pos.y + h > size.y - MARGIN:
		pos.y = mouse.y - h - 18.0
	pos.x = clampf(pos.x, MARGIN, maxf(MARGIN, right - w))
	pos.y = clampf(pos.y, HEADER_H + 6.0, maxf(HEADER_H + 6.0, size.y - MARGIN - h))
	return Rect2(pos, Vector2(w, h))


func _draw_tooltip(c: CanvasItem, n: Dictionary, st: String) -> void:
	var lines := tooltip_lines(n, st)
	var rect := tooltip_rect(lines)
	var col: Color = THICKET_THORN if _demo_ids.has(n["id"]) else Game.tree.node_color(n)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.0553, 0.0517, 0.0434, 0.97)
	box.border_color = Color(col, 0.45)
	box.set_border_width_all(1)
	box.set_corner_radius_all(9)
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_size = 10
	box.shadow_offset = Vector2(0, 4)
	box.draw(c.get_canvas_item(), rect)
	# Liseré à la couleur de la branche en haut.
	c.draw_rect(Rect2(rect.position + Vector2(10, 0), Vector2(rect.size.x - 20, 3)), col)
	# Médaillon du nœud, comme dans l'arbre.
	var bp := rect.position + Vector2(14 + TIP_BADGE * 0.4, 10 + TIP_BADGE * 0.45)
	var br := TIP_BADGE * 0.36
	if _demo_ids.has(n["id"]):
		# Démo : le médaillon est un nœud de ronce, rien ne dit ce qu'il cache.
		c.draw_circle(bp, br * 0.85, THICKET_DARK)
		_thorny_stem(c, bp - Vector2(br, br * 0.4), bp + Vector2(br, br * 0.4), 2.0, 1)
		_thorny_stem(c, bp + Vector2(-br * 0.4, br), bp + Vector2(br * 0.4, -br), 2.0, 2)
	else:
		match n["type"]:
			"small":
				TreeArt.pearl(c, bp, br * 0.7, st, col, 1.0, true, Vector2.UP)
			"root":
				TreeArt.seed_node(c, bp, br, col, 1.0, true)
			_:
				draw_node(c, n, bp, br, st, 1.0, LOD_CLOSE)
	var places := _tooltip_layout(lines)
	for i in lines.size():
		var l: Array = lines[i]
		if i > 0 and places[i][0] < places[i - 1][0]:
			var sy: float = rect.position.y + places[i][1] - l[1] - 10.0
			c.draw_line(Vector2(rect.position.x + 14, sy), Vector2(rect.end.x - 14, sy), Color(col, 0.25), 1.0)
		var at: Vector2 = rect.position + Vector2(places[i][0], places[i][1])
		if l.size() > 4 and l[4] == "touche":
			_draw_key_line(c, at, l)
		elif l.size() > 3:
			RichText.draw_runs(c, font, at, l[3], l[1])
		else:
			c.draw_string(font, at, l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1], l[2])


## Rappel « Maj : détails » : le nom de la touche dans une petite touche dessinée à l'encre, puis le reste.
func _draw_key_line(c: CanvasItem, at: Vector2, l: Array) -> void:
	var text: String = l[0]
	var fs: int = l[1]
	var key := _key_part(text)
	var rest := text.substr(key.length())
	var kw := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var asc := font.get_ascent(fs)
	var box := Rect2(at + Vector2(0, -asc - 2.0), Vector2(kw + KEYCAP_PAD * 2.0 - 2.0, asc + font.get_descent(fs) + 3.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiTheme.GOLD, 0.08)
	sb.border_color = Color(l[2], 0.75)
	sb.set_border_width_all(1)
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(3)
	sb.draw(c.get_canvas_item(), box)
	c.draw_string(font, at + Vector2(KEYCAP_PAD - 1.0, 0), key, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiTheme.INK)
	c.draw_string(font, at + Vector2(kw + KEYCAP_PAD * 2.0, 0), rest, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, l[2])

## Stèles des gardiens (objectif à l'arrivée, 30/11) : six stèles au bord de l'îlot de la Graine, une par
## région, du côté de sa région. Chacune porte, dans une niche cerclée de la couleur de sa région, le
## portrait de son gardien, dessiné par le code (son script de creature_art, rendu une fois) et passé à
## l'encre. Le but et l'attrait se lisent sans un mot dès le réveil : six gardiens, chacun sur sa musique.
##   - en passant devant, quelques mesures de son morceau (la boucle de batterie du clip « approche »,
##     boss_track.gd › approach en aperçu) montent sous la musique du monde ; le portrait reprend ses
##     couleurs et bat sur les temps (beat_pulse.gd), son nom s'affiche ;
##   - le gardien à vaincre maintenant (gardiens_pierres.gd › state « courant ») : cadre plus vif ;
##   - vaincu : le portrait garde ses couleurs, des fleurs poussent au pied de la stèle ;
##   - sa vraie forme vaincue aussi (gardiens_pierres.gd › state « racines », descente_traces.gd) : la
##     vraie forme paraît en filigrane derrière le gardien, dans la niche, pâle comme un dessin sous la
##     gravure (ce qui le tenait, sous la terre).
## Aucune collision, aucun effet sur la partie : apparence et son seulement. Posées par main.gd.
extends Node2D

const Lieux = preload("res://scripts/world_art/lieux.gd")
const O = preload("res://scripts/world_art/outils.gd")
const Gardiens = preload("res://scripts/world_art/gardiens_pierres.gd")
const Regions = preload("res://scripts/regions.gd")
const BeatPulse = preload("res://scripts/beat_pulse.gd")
const BossTrack = preload("res://scripts/boss_track.gd")
const Cuisson = preload("res://scripts/boss_art/cuisson.gd")
const Prompt = preload("res://scripts/prompt.gd")
const INK_SHADER = preload("res://shaders/stele_encre.gdshader")
const LieuxBake = preload("res://scripts/world_bake/lieux_bake.gd")
const Traces = preload("res://scripts/world_art/descente_traces.gd")
## Pierre cuite (lieux_bake.gd) : la même pour les six stèles.
const BAKE_SET := "steles"
const BAKE_BOX := Rect2(-44, -110, 132, 142)

## Distance des stèles au centre de la Graine (px du monde), au bord de l'îlot ; écart à l'axe de leur
## région (rad), pour laisser libres la veine et le fil du gardien qui le suivent.
const RING := 270.0
const SHIFT := 0.22
## Aperçu : rien au-delà de FAR px de la stèle, PREVIEW_MAX (volume de l'aperçu) en deçà de CLOSE px.
const FAR := 190.0
const CLOSE := 60.0
const PREVIEW_MAX := 0.85
## Stèle : demi-largeur et hauteur (px du monde) ; niche du portrait (centre, demi-taille).
const HALF_W := 29.0
const HEIGHT := 102.0
const NICHE := Vector2(0, -60)
const NICHE_HALF := Vector2(21, 25)
## Rendu du portrait : suréchantillonné SS fois.
const SS := 3
## Vraie forme en filigrane (état « racines ») : script de dessin de chaque vraie forme, échelle, place
## des pieds dans la niche ; teinte du filigrane (éclaircie jusqu'au papier, mi-transparente).
const GHOSTS := {
	"spore": ["res://scripts/creature_art/descente/_mycelium.gd", 0.24, Vector2(0, 24)],
	"aube": ["res://scripts/creature_art/descente/_nymphe.gd", 0.2, Vector2(0, 25)],
	"ronce": ["res://scripts/creature_art/descente/_rhizome.gd", 0.21, Vector2(0, 25)],
	"vent": ["res://scripts/creature_art/descente/_harfang_terre.gd", 0.2, Vector2(0, 25)],
	"seve": ["res://scripts/creature_art/descente/_buveur.gd", 0.17, Vector2(0, 25)],
	"racine": ["res://scripts/creature_art/descente/_socle.gd", 0.16, Vector2(0, 25)],
}
const GHOST_TINT := Color(2.4, 2.25, 1.9, 0.5)

## Script de dessin du gardien de chaque région ; échelle (px du portrait par px du boss) et place des
## pieds dans la niche (px, depuis son centre) : chaque boss y tient en entier.
const ARTS := {
	"ronce": ["res://scripts/creature_art/ronce/_mere_ronce.gd", 0.23, Vector2(0, 21)],
	"spore": ["res://scripts/creature_art/spore/_amanite_mere.gd", 0.24, Vector2(0, 19)],
	"seve": ["res://scripts/creature_art/seve/_saule_exsangue.gd", 0.21, Vector2(0, 21)],
	"vent": ["res://scripts/creature_art/vent/_harfang.gd", 0.19, Vector2(0, 23)],
	"aube": ["res://scripts/creature_art/aube/_phalene.gd", 0.22, Vector2(0, 24)],
	"racine": ["res://scripts/creature_art/racine/_ancien.gd", 0.18, Vector2(0, 23)],
}

var main
var region := ""
var arena = null
var t := 0.0
## Proximité du héros (0 → 1) et couleur reprise par le portrait (suit la proximité, plus lente).
var near := 0.0
var alive := 0.0
var state := "dormant"
var frozen := false
var _since_draw := 1.0
var body: Node2D
var portrait: Node2D
var live: Node2D
## Dernier dessin : rien ne bouge (gardien dormant ou vaincu, héros loin, pas de morceau) ; on ne
## redessine qu'au changement.
var _still := false
## Prochaine lecture de l'état du gardien (s) : quatre fois par seconde suffit.
var _state_t := 0.0
var _baked_epoch := -1
var _vp: SubViewport
var _mat: ShaderMaterial
var _epoch := -1
## Le filigrane est rendu dans le portrait (relu à chaque changement d'état).
var _ghost := false
var _ghost_painter: Node2D


## Place de la stèle d'une région autour de la Graine (avant l'écart des buissons).
static func spot(reg: String) -> Vector2:
	return Vector2.from_angle(Regions.angle_of(reg) + SHIFT) * RING


## Volume de l'aperçu à d px de la stèle.
static func preview_at(d: float) -> float:
	return smoothstep(FAR, CLOSE, d) * PREVIEW_MAX


## Le morceau de ce gardien a un aperçu (clip « approche »).
func has_preview() -> bool:
	var data := BossTrack.track_data(region)
	return not data.is_empty() and data["clips"].has("approche")


## Volume de l'aperçu voulu à ce pas (0 : rien) : le héros devant la stèle, hors combat et hors siège.
func preview_level() -> float:
	if main == null or main.player == null or arena == null or frozen or not has_preview():
		return 0.0
	if main.has_method("siege_heart") and main.siege_heart() != null:
		return 0.0
	return preview_at(main.player.position.distance_to(position))


## Pulsation du morceau de ce gardien (0 → 1) quand c'est lui qui joue.
func beat() -> float:
	if not BeatPulse.calling() or BeatPulse.region != region:
		return 0.0
	return maxf(BeatPulse.beat_env(), BeatPulse.down_env()) * BeatPulse.strength()


func title() -> String:
	return Loc.data(arena.boss_name) if arena != null else ""


class Body extends Node2D:
	var stele

	func _draw() -> void:
		stele.draw_body(self)


class Live extends Node2D:
	var stele

	func _draw() -> void:
		stele.draw_live(self)


class Portrait extends Node2D:
	var stele

	func _draw() -> void:
		stele.draw_portrait(self)


func _ready() -> void:
	body = Body.new()
	body.stele = self
	body.name = "Stele_" + region  # i18n: non (nom de nœud)
	LieuxBake.prepare(body)
	portrait = Portrait.new()
	portrait.stele = self
	_mat = ShaderMaterial.new()
	_mat.shader = INK_SHADER
	portrait.material = _mat
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	live = Live.new()
	live.stele = self
	body.add_child(live)
	body.add_child(portrait)
	var layer: Node = main.get("actors_layer") if main != null else null
	if layer != null:
		body.position = position
		layer.add_child(body)
	else:
		add_child(body)
	tree_exiting.connect(func(): if is_instance_valid(body) and body.get_parent() != self: body.queue_free())
	state = Gardiens.state(region)
	alive = _alive_target()


## Rend le portrait une fois (et après un changement de palette) dans un petit SubViewport.
func _render_portrait() -> void:
	if Cuisson.no_render() or not ARTS.has(region):
		return
	if _vp == null:
		_vp = SubViewport.new()
		_vp.transparent_bg = true
		_vp.disable_3d = true
		_vp.size = Vector2i(NICHE_HALF * 2.0 * SS)
		_ghost_painter = Node2D.new()
		_ghost_painter.modulate = GHOST_TINT
		_ghost_painter.draw.connect(func(): _paint_ghost(_ghost_painter))
		_vp.add_child(_ghost_painter)
		var painter := Node2D.new()
		painter.draw.connect(func(): _paint_boss(painter))
		_vp.add_child(painter)
		add_child(_vp)
	_ghost = state == "racines"
	_ghost_painter.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_epoch = Cuisson.epoch


func _paint_boss(ci: CanvasItem) -> void:
	var a: Array = ARTS[region]
	var art = load(a[0])
	var k: float = a[1] * SS
	ci.draw_set_transform((NICHE_HALF + a[2]) * SS, 0.0, Vector2(k, k))
	for layer in ["body", "live"]:
		art.draw(ci, Vector2.ZERO, art.HEIGHT, {"phase": 1, "t": 0.0, "layer": layer})
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## La vraie forme, derrière le gardien : son dessin, plus grand que lui, estompé par le nœud
## (modulate) puis passé à l'encre avec le reste du portrait.
func _paint_ghost(ci: CanvasItem) -> void:
	if not _ghost or not GHOSTS.has(region):
		return
	var a: Array = GHOSTS[region]
	var art = load(a[0])
	var k: float = a[1] * SS
	ci.draw_set_transform((NICHE_HALF + a[2]) * SS, 0.0, Vector2(k, k))
	art.draw(ci, Vector2.ZERO, art.HEIGHT, {"pose": 0, "t": 0.0})
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


func _alive_target() -> float:
	if Gardiens.defeated(state):
		return 1.0
	return clampf(near * 1.4, 0.0, 1.0)


func _process(delta: float) -> void:
	t += delta
	if main == null or main.player == null:
		return
	var d: float = main.player.position.distance_to(position)
	if d > 1400.0:
		return
	if _epoch != Cuisson.epoch:
		_render_portrait()
		body.queue_redraw()
		_still = false
	# Une image cuite est apparue ou a été rendue : la pierre se redessine (tache blanche sinon).
	if _baked_epoch != LieuxBake.epoch:
		_baked_epoch = LieuxBake.epoch
		body.queue_redraw()
	near = smoothstep(FAR, CLOSE, d)
	_since_draw += delta
	if _since_draw < 1.0 / 30.0 - 0.001:
		return
	_since_draw = 0.0
	var was := state
	_state_t -= 1.0 / 30.0
	if _state_t <= 0.0:
		_state_t = 0.25
		state = Gardiens.state(region)
	var target := _alive_target()
	var b := beat()
	# Rien ne bouge : un seul dessin, gardé jusqu'au prochain changement (banc : la graine à l'écran).
	var still := state != "courant" and near <= 0.0 and b <= 0.0 and is_equal_approx(alive, target)
	if still and _still and was == state:
		return
	_still = still
	alive = move_toward(alive, target, delta * 2.0 + 1.0 / 30.0)
	_mat.set_shader_parameter("ink", 1.0 - alive * 0.9)
	_mat.set_shader_parameter("glow", 0.35 * b)
	if was != state:
		queue_redraw()
		if (state == "racines") != _ghost:
			_render_portrait()
	live.queue_redraw()
	portrait.queue_redraw()


## Au sol : les fleurs d'un gardien vaincu (ce nœud, sous les acteurs).
func _draw() -> void:
	if Gardiens.defeated(state):
		Gardiens.draw_flowers(self, region, Vector2(0, 4), 3 + region.length())


## La pierre de la stèle : cuite (un quadrilatère texturé), sinon dessinée en direct en attendant.
func draw_body(ci: CanvasItem) -> void:
	if LieuxBake.draw(ci, BAKE_SET, "pierre"):
		return
	if is_inside_tree():
		LieuxBake.request(self, BAKE_SET, [{"key": "pierre", "box": BAKE_BOX, "paint": func(c): paint_stone(c)}])
	paint_stone(ci)


static func paint_stone(ci: CanvasItem) -> void:
	var st: Dictionary = Lieux.pierre("", true)
	O.cast_shadow(ci, Vector2.ZERO, HALF_W * 2.6, HEIGHT, 0.34)
	# Socle, puis la stèle : un bloc droit à tête arrondie.
	O.part(ci, PackedVector2Array([Vector2(-HALF_W - 6, 3), Vector2(-HALF_W - 4, -8), Vector2(HALF_W + 4, -8), Vector2(HALF_W + 6, 3)]), st, 1.6, 0.9, 0.4)
	var pts := PackedVector2Array([Vector2(-HALF_W, -6), Vector2(-HALF_W + 1, -HEIGHT + 22)])
	for k in 9:
		var a := PI + PI * k / 8.0
		pts.append(Vector2(0, -HEIGHT + 22) + Vector2(cos(a) * (HALF_W - 1), sin(a) * 22.0))
	pts.append(Vector2(HALF_W, -6))
	O.part(ci, pts, st, 1.6, 1.0, 0.5)


## Ce qui change : la niche, son cadre de la couleur de la région, le signe ; le nom à l'approche.
func draw_live(ci: CanvasItem) -> void:
	var col := Gardiens.color(region)
	var b := beat()
	# Niche du portrait : un creux sombre, cerclé de la couleur de la région.
	var r := Rect2(NICHE - NICHE_HALF, NICHE_HALF * 2.0)
	ci.draw_rect(r.grow(1.0), Color(Art.c("contour"), 0.85))
	ci.draw_rect(r, Color(0.86, 0.81, 0.68).darkened(0.25 * (1.0 - alive)))
	var lit := 0.55
	if state == "courant":
		lit = 0.85 + 0.15 * sin(t * 2.6)
	elif Gardiens.defeated(state):
		lit = 1.0
	lit = maxf(lit, near)
	if lit > 0.6 or b > 0.0:
		ci.draw_rect(r.grow(5.0 + 4.0 * b), Color(col, (0.12 + 0.25 * b) * lit), false, 6.0)
	ci.draw_rect(r.grow(2.5), Color(Art.c("contour"), 0.9), false, 3.6)
	ci.draw_rect(r.grow(2.5), Color(col, lit).lightened(0.25 * b), false, 2.0)
	# Signe du gardien, gravé sous la niche (le même que sur sa pierre du sanctuaire).
	var sc := Vector2(0, -20)
	if state == "dormant" and near < 0.3:
		Gardiens.sigil(ci, region, sc + Vector2(0, 0.8), 5.0, Color(1, 1, 1, 0.12), 1.4)
		Gardiens.sigil(ci, region, sc, 5.0, Color(Art.c("contour"), 0.55), 1.4)
	else:
		Gardiens.sigil(ci, region, sc, 5.0, Color(Art.c("contour"), 0.75), 2.8)
		Gardiens.sigil(ci, region, sc, 5.0, col.lightened(0.2 * b), 1.6)
	# Le nom du gardien, quand on passe devant.
	var show := clampf((near - 0.35) / 0.4, 0.0, 1.0)
	if show > 0.02 and arena != null:
		var font := ThemeDB.fallback_font
		var name_txt := title()
		var w := font.get_string_size(name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var pos := Vector2(-w / 2.0, -HEIGHT - 16.0)
		ci.draw_string_outline(font, pos, name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(Art.c("contour"), 0.9 * show))
		ci.draw_string(font, pos, name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(col.lightened(0.45), show))


## Le portrait (matériau d'encre de ce nœud) : il gonfle un peu sur les temps du morceau.
func draw_portrait(ci: CanvasItem) -> void:
	if _vp == null:
		return
	var b := beat()
	var k := 1.0 + 0.06 * b
	var half := NICHE_HALF * k
	ci.draw_texture_rect(_vp.get_texture(), Rect2(NICHE - half + Vector2(0, NICHE_HALF.y * (1.0 - k)), half * 2.0), false)

## Loi « nuit » de l'étage I, l'humus (jalon 15, tâche N) : le noir presque complet, ouvert par quelques
## sources de lumière, en une seule passe plein écran (shaders/etage_nuit.gdshader).
##
## Sources : le masque du héros (rayon moyen), la lumière qui tombe du puits, les champignons
## phosphorescents (etage_decor.gd › lights_near), les coups portés et les compétences (éclairs brefs),
## les projectiles (ceux des Flétris luisent plus fort), et les Flétris au moment où ils frappent : leur
## annonce les éclaire, plus fort vers le coup (calé sur les temps du morceau quand BeatPulse est actif).
## Hors de la lumière, un Flétri n'est pas visible : seuls ses yeux luisent (sauf la Courtilière aveugle, sans yeux). Les annonces d'attaque restent
## toujours lisibles : Art.telegraph les signale (night_hook), elles sont redessinées par-dessus le noir à
## l'encre claire.
##
## La loi s'applique à tous : API lisible par les ennemis (E), les épreuves (P) et les vraies formes
## (vague 2) : Nuit.active(), Nuit.light_at(pos), Nuit.lit(pos), Nuit.add_light(pos, rayon, durée),
## Nuit.dim_mask(k, durée) (masque du héros réduit ou éteint un moment), Nuit.mask_factor().
## Réglage d'accessibilité : « Nuit plus claire » (Settings.bright_night).
## Crochets des trouvailles (curiosites/fente.gd, lucioles.gd) : les nœuds du groupe « nuit_lueur »
## peuvent éclairer (night_lights() -> [[pos, rayon, intensité]]) et se dessiner par-dessus le noir
## (draw_over_night(ci, xf), xf : repère du monde vers l'écran) ; Nuit.set_mask_gain(k) agrandit la
## lanterne du masque (1 : rayon normal).
class_name Nuit
extends CanvasLayer

const Projectile = preload("res://scripts/projectile.gd")
const BeatPulse = preload("res://scripts/beat_pulse.gd")

const MAX_LIGHTS := 64
## Au-dessus : un point est « éclairé » (lit).
const LIT := 0.35
## Masque du héros : rayon (px du monde), intensité.
const MASK_RADIUS := 250.0
## Puits : la lumière qui tombe d'en haut.
const SHAFT_RADIUS := 330.0
## Noir : opacité au plus sombre ; lumière minimale partout, et avec « nuit plus claire ».
const NIGHT_ALPHA := 0.95
const AMBIENT := 0.04
const AMBIENT_BRIGHT := 0.32
const BRIGHT_RADIUS := 1.3
## Éclair d'un coup porté et d'une compétence (rayon, durée).
const HIT_LIGHT := [95.0, 0.2]
const SKILL_LIGHT := [220.0, 0.35]
## Une annonce reste dessinée par-dessus le noir ce temps après son dernier dessin (s).
const TELE_KEEP := 0.06
## Groupe des lueurs posées par d'autres scripts (voir l'en-tête).
const GLOW_GROUP := "nuit_lueur"

static var current: Nuit

var main
## Désactivée (captures de décor, tests) : rien n'est assombri.
var disabled := false
## Sources de passage : [pos, rayon, durée, âge].
var _flashes: Array = []
## Annonces vues ce pas : [polygone (monde), progression, frappe, âge].
var _teles: Array = []
## Sources du pas (monde) : [pos, rayon, intensité] — pour light_at.
var _world: Array = []
var _rect: ColorRect
var _mat: ShaderMaterial
var _over: Node2D
var t := 0.0
## Masque du héros réduit (dim_mask) : facteur, temps restant, retour en fondu.
var _mask_k := 1.0
var _mask_t := 0.0
var _mask_back := 1.0
const MASK_BACK := 0.4
## Lanterne du masque agrandie (lucioles de l'humus) : multiplie le rayon du masque.
var mask_gain := 1.0


## La nuit tombe-t-elle sur l'étage en cours ?
static func active() -> bool:
	return current != null and is_instance_valid(current) and not current.disabled and current.visible


## Lumière en un point du monde (0 noir, 1 plein jour). Sans nuit : 1.
static func light_at(pos: Vector2) -> float:
	if not active():
		return 1.0
	return current._light_at(pos)


static func lit(pos: Vector2) -> bool:
	return light_at(pos) >= LIT


## Une lumière brève (éclair d'un coup, d'une compétence, d'une épreuve…), durée en s.
## intensite : 0-1 (1 : plein jour au centre). La lumière décroît pendant sa durée.
static func add_light(pos: Vector2, rayon: float, duree: float, intensite := 1.0) -> void:
	if active():
		current._flashes.append([pos, rayon, maxf(0.01, duree), 0.0, clampf(intensite, 0.0, 1.0)])


## Réduit le masque du héros (vraies formes, épreuves : « le masque s'éteint ») : son rayon et son
## intensité sont multipliés par k (0 : éteint) pendant duree s, puis reviennent en fondu (0,4 s).
static func dim_mask(k: float, duree: float) -> void:
	if active():
		current._mask_k = clampf(k, 0.0, 1.0)
		current._mask_t = maxf(0.0, duree)


## Facteur courant du masque du héros (1 : plein).
static func mask_factor() -> float:
	return current._mask_now() if active() else 1.0


## Agrandit (k > 1) la lanterne du masque sur l'étage en cours ; 1 la rend normale.
static func set_mask_gain(k: float) -> void:
	if current != null and is_instance_valid(current):
		current.mask_gain = maxf(0.1, k)


## Crochet d'Art.telegraph : une annonce dessinée par ci.
static func _on_telegraph(ci: CanvasItem, forme: Dictionary, progression: float, frappe: float) -> void:
	if not active() or not is_instance_valid(ci):
		return
	var poly := ci.get_global_transform() * Art.telegraph_polygon(forme, 1.0)
	current._teles.append([poly, progression, frappe, 0.0])


func _ready() -> void:
	layer = 1
	_rect = ColorRect.new()
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/etage_nuit.gdshader")
	_rect.material = _mat
	add_child(_rect)
	_over = Over.new()
	_over.nuit = self
	add_child(_over)
	current = self
	Art.night_hook = Nuit._on_telegraph


func _exit_tree() -> void:
	if current == self:
		current = null
		Art.night_hook = Callable()


func _process(delta: float) -> void:
	t += delta
	_rect.visible = not disabled
	_over.visible = not disabled
	if _mask_t > 0.0:
		_mask_t -= delta
		_mask_back = 0.0
	elif _mask_back < 1.0:
		_mask_back = minf(1.0, _mask_back + delta / MASK_BACK)
	for f in _flashes:
		f[3] += delta
	_flashes = _flashes.filter(func(f): return f[3] < f[2])
	for tl in _teles:
		tl[3] += delta
	_teles = _teles.filter(func(tl): return tl[3] <= TELE_KEEP)
	if disabled or main == null or main.player == null:
		return
	_gather()
	_push()
	_over.queue_redraw()


func _mask_now() -> float:
	if _mask_t > 0.0:
		return _mask_k
	return lerpf(_mask_k, 1.0, _mask_back)


func bright() -> bool:
	return Settings.bright_night


## Toutes les sources du pas, en coordonnées du monde : [pos, rayon, intensité].
func _gather() -> void:
	var out: Array = []
	var k := BRIGHT_RADIUS if bright() else 1.0
	var p = main.player
	var mk := _mask_now()
	if mk > 0.01:
		out.append([p.position + Vector2(0, -18), MASK_RADIUS * k * mask_gain * (0.4 + 0.6 * mk), mk])
	var em = main.etage_map
	if em != null and em.built > 0:
		out.append([em.shaft_point(), SHAFT_RADIUS * k, 0.9])
		if em.rift_open():
			out.append([em.rift_point(), 120.0 * k, 0.6])
	for f in _flashes:
		var u: float = f[3] / f[2]
		out.append([f[0], f[1] * k, (1.0 - u * u) * float(f[4])])
	# Flétris : l'annonce d'un coup les éclaire, plus fort vers la frappe (et sur les temps du morceau).
	var cam_c := _cam_center()
	var reach := _reach()
	var beat := BeatPulse.active()
	for e in main.enemies:
		if not is_instance_valid(e) or e.dead or e.position.distance_squared_to(cam_c) > reach * reach:
			continue
		var r := float(e.radius)
		if e is BossBase:
			out.append([e.position, maxf(160.0, r * 3.0) * k, 0.55])
			continue
		var s := str(e.get("state"))
		var w := 0.0
		if s == "windup":
			w = 0.35 + 0.65 * float(e.windup_ratio())
			if beat:
				w = clampf(w * (0.75 + 0.5 * BeatPulse.beat_env()), 0.0, 1.0)
		elif s == "charge":
			w = 0.9
		var st := float(e.get("strike_t")) if e.get("strike_t") != null else -1.0
		if st >= 0.0:
			w = maxf(w, 1.0 - st / 0.22)
		if w > 0.0:
			out.append([e.position + Vector2(0, -r * 0.6), (r * 2.6 + 60.0) * k, w])
	# Projectiles : ceux des Flétris luisent (on voit venir le tir), ceux du héros un peu.
	if main.get("projectiles_layer") != null:
		for pr in main.projectiles_layer.get_children():
			if not pr is Node2D or pr.position.distance_squared_to(cam_c) > reach * reach:
				continue
			var mine: bool = pr.get_script() == Projectile
			out.append([pr.position, (55.0 if mine else 80.0) * k, 0.55 if mine else 0.85])
	if em != null and em.decor != null:
		out.append_array(em.decor.lights_near(cam_c, reach))
	for n in get_tree().get_nodes_in_group(GLOW_GROUP):
		if n.has_method("night_lights"):
			out.append_array(n.night_lights())
	_world = out


func _cam_center() -> Vector2:
	var cam := get_viewport().get_camera_2d()
	return cam.get_screen_center_position() if cam != null else main.player.position


func _reach() -> float:
	var cam := get_viewport().get_camera_2d()
	var z := cam.zoom.x if cam != null else 1.0
	return get_viewport().get_visible_rect().size.length() * 0.5 / maxf(z, 0.05) + 300.0


func _push() -> void:
	var xf := get_viewport().get_canvas_transform()
	var z := xf.get_scale().x
	var arr := PackedVector4Array()
	var view := get_viewport().get_visible_rect()
	for l in _world:
		if arr.size() >= MAX_LIGHTS:
			break
		var sp: Vector2 = xf * l[0]
		var rr: float = l[1] * z
		if sp.x < -rr or sp.y < -rr or sp.x > view.size.x + rr or sp.y > view.size.y + rr:
			continue
		arr.append(Vector4(sp.x, sp.y, rr, l[2]))
	var n := arr.size()
	arr.resize(MAX_LIGHTS)
	_mat.set_shader_parameter("lights", arr)
	_mat.set_shader_parameter("count", n)
	_mat.set_shader_parameter("size", view.size)
	var night := Art.etc(str(main.etage_map.palette) if main.etage_map != null else "humus", "nuit")
	_mat.set_shader_parameter("night", Color(night, NIGHT_ALPHA))
	_mat.set_shader_parameter("ambient", AMBIENT_BRIGHT if bright() else AMBIENT)


func _light_at(pos: Vector2) -> float:
	var dark := 1.0 - (AMBIENT_BRIGHT if bright() else AMBIENT)
	for l in _world:
		var d: Vector2 = (pos - l[0]) * Vector2(1.0, 1.35)
		var r: float = l[1]
		var k := 1.0 - smoothstep(r * 0.2, r, d.length())
		dark *= 1.0 - clampf(float(l[2]) * k, 0.0, 1.0)
	return 1.0 - dark


## Par-dessus le noir : les annonces d'attaque à l'encre claire, et les yeux des Flétris restés dans
## l'ombre.
class Over extends Node2D:
	var nuit

	func _draw() -> void:
		if nuit == null or nuit.main == null:
			return
		var xf := get_viewport().get_canvas_transform()
		var z := xf.get_scale().x
		var danger := Art.c("danger")
		var ink := danger.lerp(Color.WHITE, 0.45)
		for tl in nuit._teles:
			var poly: PackedVector2Array = xf * tl[0]
			if poly.size() < 3:
				continue
			var p: float = clampf(tl[1], 0.0, 1.0)
			var strike: float = tl[2]
			var a := 0.55 + 0.4 * p if strike < 0.0 else 0.9 * (1.0 - clampf(strike, 0.0, 1.0))
			Art.fill_safe(self, poly, Color(danger, 0.04 + 0.06 * p))
			var closed := poly.duplicate()
			closed.append(poly[0])
			draw_polyline(closed, Color(ink, a), maxf(1.5, Art.TRAIT * z), true)
		for n in get_tree().get_nodes_in_group(GLOW_GROUP):
			if n.has_method("draw_over_night"):
				n.draw_over_night(self, xf)
		var eyes := Art.etc(str(nuit.main.etage_map.palette), "yeux")
		for e in nuit.main.enemies:
			if not is_instance_valid(e) or e.dead or e is BossBase:
				continue
			# La Courtilière aveugle (F-F) n'a plus d'yeux : rien ne la trahit dans le noir.
			if e.get("data") is Dictionary and e.data.get("aveugle", false):
				continue
			var l: float = nuit._light_at(e.position)
			if l >= LIT:
				continue
			var r := float(e.radius)
			var c: Vector2 = xf * (e.position + Vector2(0, -r * 1.05))
			var blink := 0.0 if fmod(nuit.t * 0.7 + e.position.x * 0.013, 3.1) < 0.12 else 1.0
			var a := (1.0 - l / LIT) * blink
			var gap := maxf(2.0, r * 0.3 * z)
			var s := maxf(1.2, r * 0.09 * z)
			# Flétri terré de l'humus (W7) : ses yeux sont voilés de lait, une pupille sombre sous la taie.
			if int(e.get("etage_look")) == 1:
				var milk := Art.etc("humus", "chair")
				for sx in [-1.0, 1.0]:
					var q := c + Vector2(sx * gap, 0)
					draw_circle(q, s * 2.4, Color(milk, 0.14 * a))
					draw_circle(q, s * 1.35, Color(milk, 0.85 * a))
					draw_circle(q + Vector2(0, s * 0.15), s * 0.5, Color(Art.etc("humus", "trait"), 0.7 * a))
				continue
			for sx in [-1.0, 1.0]:
				draw_circle(c + Vector2(sx * gap, 0), s * 2.2, Color(eyes, 0.18 * a))
				draw_circle(c + Vector2(sx * gap, 0), s, Color(eyes.lightened(0.3), 0.95 * a))

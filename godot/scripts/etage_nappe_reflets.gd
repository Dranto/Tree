## Reflets de l'étage III « La nappe » : à marée haute, l'eau de chaque chambre renvoie, à l'envers, la silhouette du gardien de surface de sa région.
##
## Les six gardiens (dessins de guardian_stele.gd › ARTS) sont cuits une fois en silhouettes retournées dans un
## petit SubViewport (une case par région) ; chaque chambre a sa place d'eau libre (loin des îlots, racines et
## cuvettes), où le reflet monte avec la marée (shaders/nappe_reflet.gdshader : bandes qui ondulent, sur l'eau
## seulement, d'après le relief cuit de la marée). Rien
## sans écran (--headless), ni dans la chambre d'un gardien d'étage en plein combat.
extends Node2D

const GuardianStele = preload("res://scripts/guardian_stele.gd")
const REFLET_SHADER = preload("res://shaders/nappe_reflet.gdshader")

## Taille d'une case de la cuisson (px).
const CELL := 192
## Marée à partir de laquelle le reflet paraît, et où il est plein.
const FROM := 0.55
const FULL := 0.9
## Le héros doit être à moins de cette distance pour qu'on le dessine.
const VUE := 1100.0
## Eau libre minimale autour d'une place (px) ; le reflet ne se pose que sur l'eau (shader).
const MIN_CLEAR := 40.0

var law
## Une place par chambre : {room, region, pos, cell}.
var spots: Array = []
var _vp: SubViewport
var _mat: ShaderMaterial
var _regions: Array = []
var t := 0.0
var _shown := 0.0


func _ready() -> void:
	if law == null or law.map == null:
		return
	var map = law.map
	for rm in map.rooms:
		if rm["kind"] != "chambre" or not GuardianStele.ARTS.has(str(rm["region"])):
			continue
		var reg := str(rm["region"])
		if not reg in _regions:
			_regions.append(reg)
		var p := spot_in(rm)
		if p != Vector2.INF:
			spots.append({"room": str(rm["id"]), "region": reg, "pos": p, "cell": _regions.find(reg)})
	if DisplayServer.get_name() == "headless" or spots.is_empty():
		return
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.size = Vector2i(CELL * _regions.size(), CELL)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var painter := Node2D.new()
	painter.draw.connect(func(): _paint(painter))
	_vp.add_child(painter)
	add_child(_vp)
	_mat = ShaderMaterial.new()
	_mat.shader = REFLET_SHADER
	material = _mat


## Place d'eau libre dans une chambre : le point (sur une couronne autour du centre) le plus loin de
## tout relief qui sort de l'eau à marée haute ; Vector2.INF s'il n'y en a pas d'assez large.
func spot_in(rm: Dictionary) -> Vector2:
	var best := Vector2.INF
	var best_clear := MIN_CLEAR
	var c: Vector2 = rm["pos"]
	for ring in [0.45, 0.6, 0.72]:
		for i in 16:
			var p: Vector2 = c + Vector2.from_angle(TAU * i / 16.0) * rm["r"] * ring
			var clear := _clearance(p, rm)
			if clear > best_clear:
				best_clear = clear
				best = p
	return best


func _clearance(p: Vector2, rm: Dictionary) -> float:
	var clear: float = rm["r"] - p.distance_to(rm["pos"])
	for s in law.shapes:
		var d: float
		if s["kind"] == "ilot":
			d = p.distance_to(s["pos"]) - law.dry_radius(s)
		else:
			d = p.distance_to(Geometry2D.get_closest_point_to_segment(p, s["a"], s["b"])) - law.dry_radius(s)
		clear = minf(clear, d)
	for h in law.hollows:
		clear = minf(clear, p.distance_to(h["pos"]) - h["r"])
	return clear


func _paint(ci: CanvasItem) -> void:
	for i in _regions.size():
		var a: Array = GuardianStele.ARTS[_regions[i]]
		var art = load(a[0])
		# Même cadrage que le portrait de la stèle, agrandi à la case et retourné : les pieds en haut.
		var k: float = CELL / (GuardianStele.NICHE_HALF.y * 2.0)
		var s: float = a[1] * k
		ci.draw_set_transform(Vector2(CELL * (i + 0.5), CELL - (GuardianStele.NICHE_HALF.y + a[2].y) * k), 0.0, Vector2(s, -s))
		for layer in ["body", "live"]:
			art.draw(ci, Vector2.ZERO, art.HEIGHT, {"phase": 1, "t": 0.0, "layer": layer})
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


func _process(delta: float) -> void:
	if _vp == null or law.map.main == null or law.map.main.player == null:
		return
	t += delta
	var want := smoothstep(FROM, FULL, law._level)
	_shown = move_toward(_shown, want, delta * 0.5)
	if _shown > 0.0 or want > 0.0:
		_mat.set_shader_parameter("tint", Color(Art.etc(str(law.map.palette), "eau_reflet"), 0.2 * _shown))
		_mat.set_shader_parameter("wave", t * 1.6)
		_mat.set_shader_parameter("amount", 1.0 if not Settings.reduce_effects else 0.3)
		_mat.set_shader_parameter("water_h", law.water_h())
		if law._tex != null:
			_mat.set_shader_parameter("relief", law._tex)
			_mat.set_shader_parameter("relief_rect", Vector4(law.bounds.position.x, law.bounds.position.y, law.bounds.size.x, law.bounds.size.y))
		queue_redraw()


func _draw() -> void:
	if _vp == null or _shown <= 0.01:
		return
	var p: Vector2 = law.map.main.player.position
	var fight = law.map.active_arena() if law.map.has_method("active_arena") else null
	var tex := _vp.get_texture()
	for s in spots:
		if s["pos"].distance_to(p) > VUE:
			continue
		if fight != null and str(fight.room_id) == s["room"]:
			continue
		# À l'envers (cuit retourné) : les pieds en haut de la place, la tête vers le bas, dans l'eau.
		var src := Rect2(CELL * s["cell"], 0, CELL, CELL)
		draw_texture_rect_region(tex, Rect2(s["pos"] + Vector2(-CELL * 0.5, -CELL * 0.3), Vector2(CELL, CELL)), src)

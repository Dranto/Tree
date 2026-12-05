## Trouvaille « La grande marée basse » (étage III, la nappe) : une marée sur quatre descend plus bas et découvre, au fond d'une cuvette, un haut-fond où une moule ouverte garde sa perle ; la prendre et sortir de la cuvette avant le retour de l'eau.
##
## Entrée (etages.json › etages › 3 › curiosites) : « chambre » et « decalage » (le milieu de la cuvette),
## « creux » ({r, fond, ilot, haut}) : la loi de la marée (etage_maree.gd) creuse la cuvette et y pose le
## haut-fond avant de cuire son relief, et la grande marée basse vient de « maree › grande ». À marée
## ordinaire, le haut-fond reste sous l'eau : une tache plus claire dans l'eau sombre, une lueur de nacre.
## Le courant de la cuvette rejette au bord qui reste dans son eau (la règle de l'eau de la Remontée :
## sans dégâts, l'esquive y échappe) ; la perle portée retombe alors dans sa moule. Sortir de la cuvette
## avec la perle la donne : la greffe tombe au bord. Aucun texte : tout se lit dans l'eau.
extends Curiosite

const O = preload("res://scripts/world_art/outils.gd")

## Secondes dans l'eau de la cuvette avant que le courant rejette le héros au bord.
const GRACE := 0.6
## Part du rayon de la cuvette où le courant tire (le reste est sa pente, qu'on remonte).
const COURANT := 0.72
## Hauteur d'eau (relief) à partir de laquelle on est « dans l'eau » de la cuvette.
const MOUILLE := 0.015
## Prendre la perle : distance au haut-fond.
const PRISE := 40.0
## Hauteur de la perle portée au-dessus du héros.
const LEVE := 58.0
## Le dessin ne s'anime que si le héros est à moins de cette distance.
const VUE := 900.0

## Rayon de la cuvette, du haut-fond.
var r := 110.0
var shoal_r := 22.0
## La perle : « moule » (dans la moule), « portee » (sur le héros), « prise » (donnée).
var pearl := "moule"
## Temps passé dans l'eau de la cuvette (0 → GRACE).
var wet := 0.0
## Le courant a rejeté le héros : nombre de fois (tests).
var thrown := 0
var _bed: Node2D
var _glint: Node2D
var _cargo: Node2D
var _near := false
var _ripple_t := 0.0
## Morts comptées par main à la prise de la perle (main.player_died fait renaître le héros dans
## la même image : « hp <= 0 » seul ne se voit jamais).
var _deaths_at_take := 0


func setup() -> void:
	var cr: Dictionary = data.get("creux", {})
	r = float(cr.get("r", r))
	shoal_r = float(cr.get("ilot", shoal_r))
	# Le haut-fond, la moule et sa lueur sous l'eau : la nappe les recouvre comme le reste de son lit.
	var under: Node2D = Maree.under_layer()
	var host: Node2D = under if under != null else self
	_bed = Node2D.new()
	_bed.name = "maree_basse_lit"  # i18n: non (nom de nœud)
	_bed.position = position if host != self else Vector2.ZERO
	_bed.draw.connect(_draw_bed)
	host.add_child(_bed)
	_glint = Node2D.new()
	_glint.name = "maree_basse_nacre"  # i18n: non (nom de nœud)
	_glint.position = _bed.position
	_glint.draw.connect(_draw_glint)
	host.add_child(_glint)
	tree_exiting.connect(_free_nodes)


func _free_nodes() -> void:
	for n in [_bed, _glint]:
		if is_instance_valid(n) and n.get_parent() != self:
			n.queue_free()
	_drop_cargo()


func tick(delta: float, dist: float) -> void:
	var p = main.player
	_near = dist < VUE
	if _near:
		Redessin.une_fois(_glint)
	if p == null:
		return
	# Le courant : rester dans l'eau de la cuvette ramène au bord (l'esquive y échappe).
	var in_bowl := dist < r * COURANT
	var deep := Maree.depth(p.position) > MOUILLE
	if in_bowl and deep and p.dash_time <= 0.0:
		wet += delta
		if wet >= GRACE:
			_throw_out(p)
	else:
		wet = maxf(0.0, wet - delta * 2.0)
	# Un remous trahit la cuvette tant qu'elle est pleine.
	_ripple_t -= delta
	if _near and _ripple_t <= 0.0:
		_ripple_t = 0.9
		if Maree.depth(position) > 0.05:
			Maree.ripple(position + Vector2.from_angle(t * 1.7) * r * 0.4, 0.35)
	match pearl:
		"moule":
			if dist < shoal_r + PRISE and Maree.depth(position) <= 0.0 and p.hp > 0.0:
				_take(p)
		"portee":
			if p.hp <= 0.0 or _deaths() != _deaths_at_take:
				_back_to_shell(p.position)
			elif dist > r and not deep:
				_give(p)
	if _cargo != null:
		Redessin.une_fois(_cargo)


## Le courant rejette le héros sur la pente de la cuvette, du côté où il était ; la perle retombe.
func _throw_out(p) -> void:
	wet = 0.0
	thrown += 1
	var from: Vector2 = p.position
	var dir := (from - position).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var to := position + dir * (r + 26.0)
	if main.get("etage_map") != null and main.etage_map != null:
		to = main.etage_map.keep_inside(to, 20.0)
	p.position = to
	if p.has_method("reset_physics_interpolation"):
		p.reset_physics_interpolation()
	Maree.ripple(from, 1.0)
	Maree.ripple(to, 0.6)
	Sfx.play("chute", from)
	if pearl == "portee":
		_back_to_shell(from)


func _deaths() -> int:
	var d = main.get("deaths") if main != null else null
	return int(d) if d != null else 0


func _take(p) -> void:
	pearl = "portee"
	_deaths_at_take = _deaths()
	_cargo = Node2D.new()
	_cargo.name = "perle_portee"  # i18n: non (nom de nœud)
	_cargo.z_index = 2
	_cargo.draw.connect(_draw_cargo)
	p.add_child(_cargo)
	Sfx.play("ramasse", position)
	if main.get("fx") != null:
		main.fx.ring(position, 8.0, 70.0, 0.5, Color(_pal("eau_reflet"), 0.8), 3.0)
	Redessin.une_fois(_glint)


func _back_to_shell(at: Vector2) -> void:
	_drop_cargo()
	pearl = "moule"
	if main != null and main.get("fx") != null:
		main.fx.ring(at, 6.0, 40.0, 0.4, Color(_pal("eau_reflet"), 0.6), 2.0)
	Redessin.une_fois(_glint)


func _give(p) -> void:
	_drop_cargo()
	pearl = "prise"
	solve(p.position)


func _drop_cargo() -> void:
	if _cargo != null and is_instance_valid(_cargo):
		_cargo.queue_free()
	_cargo = null


func on_solved() -> void:
	pearl = "prise"
	Redessin.une_fois(_glint)
	Redessin.une_fois(_bed)


func restore() -> void:
	pearl = "prise"
	_drop_cargo()
	if _glint != null:
		Redessin.une_fois(_glint)
	if _bed != null:
		Redessin.une_fois(_bed)


# --- Dessin ---

func _pal(k: String) -> Color:
	var map = main.get("etage_map") if main != null else null
	return Art.etc(str(map.palette) if map != null else "nappe", k)


## Le haut-fond (une butte de vase et de roche, comme les îlots de la nappe) et la moule ouverte.
func _draw_bed() -> void:
	var ci := _bed
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	# Fond de la cuvette : vase plus sombre, quelques coquilles vides en couronne.
	O.poly(ci, O.blob(Vector2.ZERO, r * 0.62, r * 0.54, 3.1, 0.14, 40), Color(_pal("eau_fond"), 0.55))
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf_range(-0.2, 0.2)
		var q := Vector2.from_angle(a) * r * rng.randf_range(0.5, 0.75) * Vector2(1.0, 0.86)
		_valve(ci, q, rng.randf_range(4.0, 6.5), rng.randf() * TAU, 0.0)
	var mound := O.blob(Vector2.ZERO, shoal_r + 8.0, (shoal_r + 8.0) * 0.82, 7.7, 0.18, 30)
	O.poly(ci, O.blob(O.SHADOW_DIR * shoal_r * 0.3, shoal_r + 12.0, (shoal_r + 12.0) * 0.78, 8.1, 0.12, 24), Color(0.02, 0.03, 0.04, 0.35))
	O.part(ci, mound, {"ombre": _pal("vase").lerp(_pal("roche"), 0.4), "clair": _pal("roche"), "reflet": _pal("roche_clair")}, 1.6, 1.0, 0.3)
	for i in 5:
		var a := rng.randf() * TAU
		O.pebble(ci, Vector2.from_angle(a) * (shoal_r + rng.randf_range(2.0, 10.0)) * Vector2(1.0, 0.86), rng.randf_range(3.0, 5.0), {"ombre": _pal("vase"), "clair": _pal("roche"), "reflet": _pal("roche_clair")}, rng.randf() * 9.0)
	# La moule perlière : deux valves sombres, ouvertes tant que la perle y est.
	var open := 0.0 if done else 1.0
	_mussel(ci, Vector2(-2.0, -3.0), 13.0, -0.35, open)


func _valve(ci: CanvasItem, c: Vector2, s: float, a: float, open: float) -> void:
	var d := Vector2.from_angle(a)
	var n := d.orthogonal()
	var pts := PackedVector2Array()
	for i in 11:
		var u := float(i) / 10.0
		pts.append(c + d * (u - 0.5) * s * 2.0 + n * sin(u * PI) * s * (0.55 + 0.25 * open))
	pts.append(c - d * s)
	O.poly(ci, pts, Color(_pal("trait").lerp(_pal("eau_fond"), 0.4), 0.9))
	O.brush(ci, pts, 1.0, Color(_pal("pale"), 0.25), 0.0, 0.0)


## Moule d'eau douce : valve du dessous nacrée à l'intérieur, valve du dessus relevée (« open » 0 → 1).
func _mussel(ci: CanvasItem, c: Vector2, s: float, a: float, open: float) -> void:
	var d := Vector2.from_angle(a)
	var n := d.orthogonal()
	var low := PackedVector2Array()
	var nacre := PackedVector2Array()
	for i in 13:
		var u := float(i) / 12.0
		low.append(c + d * (u - 0.5) * s * 2.2 + n * sin(u * PI) * s * 0.62)
		nacre.append(c + d * (u - 0.5) * s * 1.8 + n * sin(u * PI) * s * 0.42)
	low.append(c + d * s * 1.1)
	O.poly(ci, low, _pal("trait").lerp(_pal("eau_fond"), 0.3))
	if open > 0.0:
		O.poly(ci, nacre, _pal("eau_reflet").lerp(_pal("pale"), 0.4).darkened(0.15))
	var up := PackedVector2Array()
	var lift := -0.55 - 0.9 * open
	for i in 13:
		var u := float(i) / 12.0
		up.append(c + d * (u - 0.5) * s * 2.2 + n * sin(u * PI) * s * 0.62 * lift)
	up.append(c + d * s * 1.1)
	O.poly(ci, up, _pal("trait").lerp(_pal("racine"), 0.25))
	for k in 3:
		var w := 0.35 + 0.2 * k
		var arc := PackedVector2Array()
		for i in 9:
			var u := float(i) / 8.0
			arc.append(c + d * (u - 0.5) * s * 2.2 * w + n * sin(u * PI) * s * 0.62 * lift * w)
		O.brush(ci, arc, 0.9, Color(_pal("pale"), 0.3), 0.0, 0.0)


## La perle dans sa moule : un point de nacre qui luit (plus fort à la grande marée basse).
func _draw_glint() -> void:
	if pearl != "moule" or done:
		return
	var at := Vector2(-2.0, -5.0)
	var k := 0.6 + 0.4 * sin(t * 2.2)
	var near_low := 1.0 if Maree.great_low() else 0.55
	_glint.draw_circle(at, 20.0, Color(_pal("lueur"), 0.1 * k * near_low))
	_glint.draw_circle(at, 9.0, Color(_pal("lueur"), 0.18 * k * near_low))
	_draw_pearl(_glint, at, 5.0, 1.0)


func _draw_pearl(ci: CanvasItem, at: Vector2, rad: float, alpha: float) -> void:
	ci.draw_circle(at, rad + 1.0, Color(_pal("trait"), 0.7 * alpha))
	ci.draw_circle(at, rad, Color(_pal("pale").lerp(_pal("eau_reflet"), 0.5), alpha))
	ci.draw_circle(at + Vector2(-rad * 0.35, -rad * 0.35), rad * 0.35, Color(_pal("lueur"), 0.9 * alpha))


## La perle portée au-dessus du héros : elle tremble quand l'eau de la cuvette tire.
func _draw_cargo() -> void:
	if _cargo == null:
		return
	var k := wet / GRACE
	var shake := Vector2(sin(t * 60.0), cos(t * 53.0)) * 3.0 * k
	var at := Vector2(0.0, -LEVE + sin(t * 4.0) * 2.0) + shake
	_cargo.draw_circle(at, 16.0, Color(_pal("lueur"), 0.1))
	_draw_pearl(_cargo, at, 6.0, 1.0)

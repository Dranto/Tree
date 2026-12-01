## Premier plan (graphismes, vague C, piste 7) : quelques branches et ronces floues qui entrent par les
## bords de l'écran, entre le monde et le HUD, avec un léger décalage de parallaxe quand la caméra bouge.
##
## Perf (rendu logiciel) : les grands aplats transparents coûtent cher, donc seulement aux coins droits
## (le HUD occupe la gauche et le bas-centre), petits, et dessinés une seule fois par région et par
## taille d'écran : le canevas garde les commandes, la parallaxe et le fondu ne bougent que la position
## et la modulation du nœud (aucun redessin à chaque image).
##
## Réglages : feel.json › premier_plan. Apparence seulement : aucune collision, rien ne s'y cache (en
## cadrage large, arènes et boss, le premier plan s'efface presque).
extends Node2D

const Encre = preload("res://scripts/encre_fx.gd")
const Content = preload("res://scripts/content.gd")

var main: Node
var _region := ""
var _size := Vector2.ZERO
var _alpha := -1.0


static func _f(key: String, default: float) -> float:
	var s: Dictionary = Content.feel().get("premier_plan", {})
	return float(s.get(key, default))


func _process(delta: float) -> void:
	if main == null or main.camera == null:
		return
	var cam: Camera2D = main.camera
	var size := get_viewport_rect().size
	var c := cam.get_screen_center_position()
	var reg: String = main.region_at(c)
	if reg != _region or size != _size:
		_region = reg
		_size = size
		queue_redraw()
	# Parallaxe bornée : le premier plan glisse un peu plus vite que le monde, sans jamais quitter son coin.
	var px := _f("parallaxe", 18.0)
	position = Vector2(sin(c.x / 520.0), sin(c.y / 430.0)) * px
	# Plus proche en exploration (zoom 1,35) ; presque effacé quand tout doit tenir à l'écran.
	var z := clampf((cam.zoom.x - 1.0) / 0.35, 0.0, 1.0)
	var target := _f("force", 1.0) * lerpf(_f("large", 0.5), 1.0, z)
	_alpha = target if _alpha < 0.0 else lerpf(_alpha, target, 1.0 - exp(-delta * 3.0))
	modulate.a = _alpha


func _ink() -> Color:
	var base := Art.c("decor").darkened(0.45)
	var tint = Art.BESTIAIRE.get(_region, {}).get("ombre", null)
	if tint is Color:
		base = base.lerp(tint.darkened(0.5), 0.22)
	return base


func _draw() -> void:
	if _size == Vector2.ZERO:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(_region + "premier_plan")
	var ink := _ink()
	var s := minf(_size.x, _size.y) * _f("taille", 0.3)
	# Coin haut droit : une branche qui tombe d'en haut, feuilles et épines.
	_branche(rng, Vector2(_size.x + 20.0, -10.0), Vector2(-0.8, 0.6).normalized(), s * 1.15, ink)
	_branche(rng, Vector2(_size.x * 0.86, -24.0), Vector2(-0.25, 1.0).normalized(), s * 0.7, ink)
	# Bord droit, au-dessus de la réserve des compétences : une tige de ronce qui entre de côté.
	_branche(rng, Vector2(_size.x + 16.0, _size.y * 0.62), Vector2(-1.0, -0.2).normalized(), s * 0.8, ink)


## Une branche : tige courbe effilée, rameaux, feuilles en amande et épines. Dessinée deux fois : un
## halo large et pâle (flou du premier plan, hors de la mise au point) puis le cœur plus dense.
func _branche(rng: RandomNumberGenerator, from: Vector2, dir: Vector2, length: float, ink: Color) -> void:
	var bend := rng.randf_range(-0.9, 0.9)
	var pts := PackedVector2Array()
	var n := 14
	for i in n + 1:
		var u := float(i) / n
		var d := dir.rotated(bend * u * u)
		pts.append(from + d * length * u + d.orthogonal() * sin(u * 3.0 + bend) * length * 0.05)
	var w0 := length * 0.1
	var leaves := []
	for k in rng.randi_range(4, 6):
		var u := rng.randf_range(0.25, 0.95)
		var i := clampi(int(u * n), 1, n - 1)
		var side := 1.0 if k % 2 == 0 else -1.0
		var tang := (pts[i + 1] - pts[i - 1]).normalized()
		leaves.append([pts[i], tang.rotated(side * rng.randf_range(0.6, 1.1)), length * rng.randf_range(0.22, 0.34), rng.randf() < 0.3])
	# Flou : deux halos de plus en plus larges et pâles sous le cœur (hors de la mise au point).
	for pass_i in 3:
		var grow: float = [3.0, 1.7, 1.0][pass_i]
		var col := Color(ink, [0.1, 0.18, 0.62][pass_i])
		var widths := PackedFloat32Array()
		for i in n + 1:
			var u := float(i) / n
			widths.append(maxf(w0 * (1.0 - u * 0.85) * grow, 1.0))
		Encre.ruban(self, pts, widths, col)
		for l in leaves:
			_feuille(l[0], l[1], l[2], col, grow, l[3])


func _feuille(p: Vector2, d: Vector2, lg: float, col: Color, grow: float, epine: bool) -> void:
	var o := d.orthogonal()
	if epine:
		# Épine de ronce : un triangle court et crochu.
		var t := lg * 0.35
		var a := PackedVector2Array([p + o * t * 0.18 * grow, p + d * t + o * t * 0.25, p - o * t * 0.18 * grow])
		draw_colored_polygon(a, col)
		return
	var pts := PackedVector2Array()
	var m := 10
	for i in m + 1:
		var u := float(i) / m
		pts.append(p + d * lg * u + o * sin(u * PI) * lg * 0.22 * grow)
	for i in range(m - 1, 0, -1):
		var u := float(i) / m
		pts.append(p + d * lg * u - o * sin(u * PI) * lg * 0.22 * grow)
	draw_colored_polygon(pts, col)

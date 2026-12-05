## Trouvaille de l'humus « Ce que la lumière cache » : des traces de vers luisants sur la paroi d'un couloir, visibles seulement dans le noir ; immobile au pied, loin de toute lumière, le masque du héros baisse, les traces se rejoignent en une fente, et trois coups l'ouvrent.
##
## Entrée de etages.json › etages › 1 › curiosites : « couloir » [a, b] et « t », « decalage » (au pied de
## la paroi nord du couloir, que la vue de trois quarts montre). Facultatifs : « pres » (px, rayon où
## l'immobilité compte), « calme » (s d'immobilité avant que le masque baisse), « revele » (s de noir
## pour que la fente apparaisse), « coups » (coups pour l'ouvrir).
## Lu de la loi « nuit » (etage_nuit.gd, sans la changer) : Nuit.light_at, Nuit.dim_mask, et le groupe
## Nuit.GLOW_GROUP pour se dessiner par-dessus le noir. La lanterne du masque efface les traces : elles ne
## luisent que là où il fait noir. Aucun texte : tout se lit sur la paroi.
extends Curiosite

const Cible = preload("res://scripts/curiosites/aube_cible.gd")
const O = preload("res://scripts/world_art/outils.gd")

## Le héros est « immobile » sous cette vitesse (px/s).
const STILL := 14.0
## Masque au plus bas pendant l'attente (part de son rayon et de sa lumière).
const DIM := 0.08
## Hauteur de la fente sur la paroi (px, vers le haut depuis le pied) et sa demi-largeur ouverte.
const CRACK_H := 78.0
const CRACK_W := 9.0
## Les traces ne se redessinent qu'à moins de cette distance du centre de l'écran (px).
const VIEW := 1300.0

## « cachee » (traces seules), « visible » (la fente se voit, frappable), « ouverte » (résolue).
var state := "cachee"
## Attente immobile du héros (s), avancée du masque qui baisse (0-1) et de la fente qui se montre (0-1).
var quiet := 0.0
var lull := 0.0
var reveal := 0.0
## Coups reçus et éclat du dernier (s).
var hits := 0
var flash := 0.0
## Traces des vers (repère local, sur la paroi) : listes de points ; tracé de la fente (du pied au haut).
var trails: Array = []
var crack := PackedVector2Array()
var target = null
var _last_player := Vector2.INF


func setup() -> void:
	add_to_group(Nuit.GLOW_GROUP)
	z_index = 0
	var r := RandomNumberGenerator.new()
	r.seed = hash(id + "fente")
	# La fente : une ligne brisée du pied vers le haut de la paroi.
	crack = PackedVector2Array()
	var x := 0.0
	for i in 9:
		var f := i / 8.0
		crack.append(Vector2(x, -6.0 - CRACK_H * f))
		x = clampf(x + r.randf_range(-6.0, 6.0), -8.0, 8.0)
	# Les traces partent du tracé de la fente et errent sur la paroi.
	trails = []
	for i in 8:
		var start: Vector2 = crack[r.randi_range(1, crack.size() - 2)]
		var ang := (-1.0 if i % 2 == 0 else 1.0) * r.randf_range(0.2, 1.2) + (PI if i % 2 == 0 else 0.0)
		var p := start
		var pts: Array = [p]
		for j in r.randi_range(9, 16):
			ang += r.randf_range(-0.6, 0.6)
			p += Vector2.from_angle(ang) * r.randf_range(5.0, 8.0)
			p.y = clampf(p.y, -CRACK_H - 6.0, -8.0)
			pts.append(p)
		trails.append(pts)


func restore() -> void:
	state = "ouverte"
	reveal = 1.0
	hits = int(data.get("coups", 3))
	_drop_target()
	Redessin.une_fois(self)


func on_solved() -> void:
	state = "ouverte"
	_drop_target()
	if Nuit.active():
		Nuit.add_light(global_position + Vector2(0, -40), 160.0, 0.6, 0.8)


func _exit_tree() -> void:
	_drop_target()


func _drop_target() -> void:
	if target != null and is_instance_valid(target):
		target.leave()
		target.queue_free()
	target = null


## Lumière ambiante de la nuit en cours (le noir le plus profond).
static func _ambient() -> float:
	return Nuit.AMBIENT_BRIGHT if Settings.bright_night else Nuit.AMBIENT


## Noir au pied de la fente (0 : éclairé, 1 : noir complet). Sans nuit (captures) : noir.
func darkness() -> float:
	if not Nuit.active():
		return 1.0
	var l := Nuit.light_at(global_position + Vector2(0, -CRACK_H * 0.5))
	var amb := _ambient()
	return 1.0 - smoothstep(amb + 0.02, Nuit.LIT, l)


func _player_speed(delta: float) -> float:
	var p: Vector2 = main.player.position
	var v := 0.0
	if _last_player != Vector2.INF:
		v = p.distance_to(_last_player) / maxf(delta, 0.0001)
		if v > 2000.0:
			v = 0.0
	_last_player = p
	return v


func tick(delta: float, dist: float) -> void:
	flash = maxf(0.0, flash - delta)
	var v := _player_speed(delta)
	if state == "visible":
		return
	var dash: float = float(main.player.get("dash_time")) if main.player.get("dash_time") != null else 0.0
	var still := dist < float(data.get("pres", 170.0)) and v < STILL and dash <= 0.0
	quiet = quiet + delta if still else 0.0
	# Immobile assez longtemps : le halo du masque baisse, peu à peu.
	if quiet >= float(data.get("calme", 1.0)):
		lull = minf(1.0, lull + delta / 1.2)
	else:
		lull = maxf(0.0, lull - delta / 0.4)
	if lull > 0.0:
		Nuit.dim_mask(lerpf(1.0, DIM, lull), 0.15)
	# Dans le vrai noir, les traces se rejoignent ; sinon elles se défont.
	if lull >= 1.0 and darkness() > 0.6:
		reveal = minf(1.0, reveal + delta / float(data.get("revele", 1.6)))
	elif reveal < 1.0:
		reveal = maxf(0.0, reveal - delta / 2.5)
	if reveal >= 1.0:
		_show()
	Redessin.une_fois(self)


## La fente apparaît : elle devient frappable (le tir automatique la prend).
func _show() -> void:
	state = "visible"
	lull = 0.0
	Sfx.play("floraison", global_position, 0.75)
	if Nuit.active():
		Nuit.add_light(global_position + Vector2(0, -40), 90.0, 0.5, 0.5)
	target = Cible.new()
	target.radius = 22.0
	target.tag = "fente"
	target.position = position + Vector2(0, -36)
	target.hit = _on_hit
	target.enter(main, get_parent() if get_parent() != null else self)


func _on_hit(_c, _amount: float, _crit: bool) -> void:
	if state != "visible" or flash > 0.18:
		return
	hits += 1
	flash = 0.3
	Sfx.play("racine_ecorce", global_position, 0.9 + 0.1 * hits)
	if Nuit.active():
		Nuit.add_light(global_position + Vector2(0, -40), 70.0, 0.25, 0.6)
	if hits >= int(data.get("coups", 3)):
		solve(global_position + Vector2(0, 46))
	Redessin.une_fois(self)


func _process(_delta: float) -> void:
	if state == "visible" or flash > 0.0:
		Redessin.une_fois(self)


## Ouverture de la fente (0 : trait, 1 : ouverte).
func _opening() -> float:
	if state == "ouverte":
		return 1.0
	if state == "visible":
		return 0.15 + 0.85 * float(hits) / maxf(1.0, float(data.get("coups", 3)))
	return 0.0


## La fente dans le monde (sous le noir) : son ombre, ses lèvres de terre.
func _draw() -> void:
	var k := _opening()
	if k <= 0.0:
		return
	var ink := Art.etc("humus", "trait")
	var lip := Art.etc("humus", "strate_haut").lightened(0.15)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in crack.size():
		var f := float(i) / (crack.size() - 1)
		var w := CRACK_W * k * sin(PI * clampf(f * 0.9 + 0.05, 0.0, 1.0))
		left.append(crack[i] + Vector2(-w, 0))
		right.append(crack[i] + Vector2(w, 0))
	var poly := left.duplicate()
	var back := right.duplicate()
	back.reverse()
	poly.append_array(back)
	Art.fill_safe(self, poly, Color(ink, 0.95))
	draw_polyline(left, Color(lip, 0.8), 1.4, true)
	draw_polyline(right, Color(lip.darkened(0.3), 0.8), 1.2, true)
	if flash > 0.0:
		draw_circle(Vector2(0, -CRACK_H * 0.5), 14.0 + 30.0 * (0.3 - flash), Color(Art.etc("humus", "ver"), flash))


## Par-dessus le noir (crochet de la loi) : les traces qui luisent là où il fait noir, puis la fente.
func draw_over_night(ci: CanvasItem, xf: Transform2D) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam != null and cam.get_screen_center_position().distance_to(global_position) > VIEW:
		return
	var z := xf.get_scale().x
	var col := Art.etc("humus", "ver")
	var dark := darkness()
	var base := global_position
	# Les traces : faibles de loin, plus vives à mesure que la fente se montre ; effacées par la lumière.
	var a := dark * (0.35 + 0.65 * reveal) if state == "cachee" else dark * 0.25
	if a > 0.02:
		for pts in trails:
			var n: int = pts.size()
			# Les traces glissent vers la fente quand elle se montre.
			for j in n:
				var q: Vector2 = pts[j]
				var nearest: Vector2 = crack[clampi(int((-q.y - 6.0) / CRACK_H * 8.0), 0, crack.size() - 1)]
				q = q.lerp(nearest, reveal * 0.7)
				var s := xf * (base + q)
				var tw := 0.6 + 0.4 * sin(t * 2.3 + j * 0.9 + q.x)
				ci.draw_circle(s, maxf(0.8, 1.3 * z), Color(col, a * tw))
				if j % 3 == 0:
					ci.draw_circle(s, maxf(2.0, 4.0 * z), Color(col, 0.12 * a * tw))
	# La fente, dès qu'elle se dessine : un fil de lueur le long de son tracé.
	var k := maxf(reveal, _opening())
	if k > 0.05:
		var line := PackedVector2Array()
		for q in crack:
			line.append(xf * (base + q))
		var glow := 0.25 + 0.6 * k if state != "ouverte" else 0.35
		ci.draw_polyline(line, Color(col, glow * maxf(dark, 0.3) * 0.35), maxf(3.0, 7.0 * z), true)
		ci.draw_polyline(line, Color(col.lightened(0.3), glow * maxf(dark, 0.3)), maxf(1.0, 1.6 * z), true)

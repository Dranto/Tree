## Moment de la mort du héros (étude des facettes, point 4) : 0,6 s au ralenti là où il est tombé, il se
## défait en feuilles et en encre aux couleurs de sa voie, et son masque reste un instant au sol.
##
## Purement visuel : main.player_died a déjà tout réglé (sève lâchée, ennemis dissipés, renaissance au
## sanctuaire). Pendant le moment, la caméra reste sur le lieu de la chute (moments.gd › hold_view) et le
## héros, déjà au sanctuaire, attend caché et immobile (player.fallen) ; à la fin, il renaît en pousse et
## l'écran de mort apparaît. Jamais en rejeu, pour le robot d'équilibrage, le banc ou l'autotest
## (allowed). Durées : data/feel.json › chute_heros (secondes réelles, le ralenti ne les allonge pas).
class_name HeroFall
extends Node2D

const Esprit = preload("res://scripts/creature_art/heros/esprit.gd")
const MasquesAvant = preload("res://scripts/creature_art/heros/masques_avant.gd")
const K = preload("res://scripts/creature_art/heros/commun.gd")
const Encre = preload("res://scripts/encre_fx.gd")
const Content = preload("res://scripts/content.gd")

## Tests : le moment joue aussi sans rendu (--headless), où il est d'habitude sauté.
static var forced := false

var main
## Temps réel écoulé depuis la chute (s).
var t := 0.0
var facing := 0.0
var side := 1.0
## Apparence du héros au moment de la chute (hero_look.gd) : voie, palier, masque porté.
var look := {}
## Fin du moment (le héros renaît) déjà jouée.
var done := false
## Appelé une fois, à la fin du moment (main : renaissance visible, voile, écran de mort).
var on_done: Callable
var _leaves: Array = []
var _drops: Array = []
var _body: Node2D
var _mask: Node2D


## Vrai si la mort de ce main a droit à son moment (main.player_died a déjà écarté le rejeu et le robot
## d'équilibrage).
static func allowed(m) -> bool:
	if m == null or m.benchmark or m.autotest or m.build_bot != null:
		return false
	var game = m.get_node_or_null("/root/Game") if m is Node else null  # i18n: non
	if game != null and game.replay:
		return false
	return forced or DisplayServer.get_name() != "headless"


static func feel(key: String, default := 0.0) -> float:
	return float(Content.feel().get("chute_heros", {}).get(key, default))


## Durée du moment (s réelles) : la renaissance attend jusque-là.
static func duration() -> float:
	return feel("duree", 0.6)


## Le masque reste au sol encore autant après la renaissance (s réelles), puis s'efface.
static func mask_stay() -> float:
	return feel("masque", 1.2)


func setup(m, at: Vector2, face: float, side_: float, look_: Dictionary) -> void:
	main = m
	# Repère aux pieds du héros (at est le centre de son dessin, rayon 14).
	position = at + Vector2(0, 14.0)
	facing = face
	side = side_ if side_ != 0.0 else (1.0 if cos(face) >= 0.0 else -1.0)
	look = look_
	# Au-dessus des acteurs triés en profondeur (comme le héros caché derrière un boss).
	z_index = 1
	_body = _Layer.new()
	_body.drawer = _draw_body
	add_child(_body)
	_mask = _Layer.new()
	_mask.drawer = _draw_mask
	add_child(_mask)
	_seed_pieces()


## Feuilles et gouttes d'encre : chacune prend la couleur d'une branche de la voie, en proportion.
func _seed_pieces() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(look.get("voie", {})) ^ 0x5eed
	var ways := _ways()
	var n := SkillFx.amount(int(feel("feuilles", 26)))
	for i in n:
		var b := _pick(ways, (i + 0.5) / n)
		var pal := K.leaves(b)
		_leaves.append({
			"b": b, "col": pal["clair"] if i % 3 != 0 else pal["ombre"],
			# Départ sur la silhouette (pieds en 0), de bas en haut.
			"from": Vector2(rng.randf_range(-9.0, 9.0), -rng.randf_range(2.0, 34.0)),
			"start": 0.06 + 0.5 * float(i) / n + rng.randf_range(0.0, 0.06),
			"vel": Vector2(side * rng.randf_range(10.0, 60.0) + rng.randf_range(-35.0, 35.0), -rng.randf_range(30.0, 85.0)),
			"spin": rng.randf_range(-7.0, 7.0), "len": rng.randf_range(5.5, 8.5), "rot": rng.randf() * TAU,
		})
	var m := SkillFx.amount(int(feel("gouttes", 9)))
	for i in m:
		var b := _pick(ways, (i + 0.5) / m)
		_drops.append({
			"col": K.accent(b),
			"from": Vector2(rng.randf_range(-7.0, 7.0), -rng.randf_range(10.0, 30.0)),
			"to": Vector2(rng.randf_range(-22.0, 22.0), rng.randf_range(-3.0, 6.0)),
			"start": 0.12 + 0.45 * float(i) / m, "r": rng.randf_range(3.0, 5.0),
		})


## Branches de la voie et leurs parts cumulées ([[branche, cumul]], « aucun » sans voie).
func _ways() -> Array:
	var w: Dictionary = Esprit.weights(look)
	var out := []
	var acc := 0.0
	for b in Esprit.BRANCHES:
		if float(w[b]) > 0.0:
			acc += float(w[b])
			out.append([b, acc])
	if out.is_empty():
		out.append(["aucun", 1.0])
	return out


static func _pick(ways: Array, u: float) -> String:
	for wb in ways:
		if u <= float(wb[1]) + 0.0001:
			return wb[0]
	return ways[-1][0]


func _process(delta: float) -> void:
	# Temps réel : delta est ralenti avec le jeu (comme moments.gd).
	t += clampf(delta / maxf(Engine.time_scale, 0.01), 0.0, 0.1)
	# La sève laissée au sol se lève sous le masque, pendant la fin du moment.
	var sap = main.get("lost_sap") if main != null else null
	if not done and sap != null and is_instance_valid(sap):
		sap.modulate.a = smoothstep(0.5, 1.0, progress())
	if not done and t >= duration():
		finish()
	if t >= duration() + mask_stay():
		queue_free()
		return
	_body.queue_redraw()
	_mask.queue_redraw()


## Fin du moment : la renaissance se voit (main). Appelée aussi tout de suite si une autre chute arrive.
func finish() -> void:
	if done:
		return
	done = true
	var sap = main.get("lost_sap") if main != null else null
	if sap != null and is_instance_valid(sap):
		sap.modulate.a = 1.0
	if on_done.is_valid():
		on_done.call()


## Avancement du moment, de 0 (chute) à 1 (renaissance).
func progress() -> float:
	return clampf(t / maxf(duration(), 0.01), 0.0, 1.0)


func _draw() -> void:
	var k := progress()
	# Lavis d'encre au sol, à la couleur de la branche dominante : il s'étale puis pâlit.
	var dom := HeroArt._dominant(look)
	var g := Anim.ease_out(clampf(k / 0.7, 0.0, 1.0))
	var fade := 1.0 - clampf((t - duration()) / maxf(mask_stay(), 0.01), 0.0, 1.0)
	if g > 0.0:
		Encre.lavis(self, Vector2(0, 2), 8.0 + 18.0 * g, Color(K.accent(dom), 0.28 * fade * (1.0 - 0.4 * k)), 7, 0.45)
	# Gouttes d'encre : elles tombent du corps et s'écrasent en petites taches.
	for d in _drops:
		var u := clampf((t - float(d["start"])) / 0.22, 0.0, 1.0)
		if u <= 0.0:
			continue
		var c: Color = d["col"]
		var p: Vector2 = (d["from"] as Vector2).lerp(d["to"], u) + Vector2(0, -10.0 * sin(u * PI))
		if u < 1.0:
			Encre.disque(self, p, float(d["r"]) * 0.6, Color(c, 0.9))
		else:
			Encre.lavis(self, d["to"], float(d["r"]) * (1.0 + 0.4 * k), Color(c, 0.75 * fade), int(d["r"] * 10.0), 0.55)


## Le corps : il se fane (HeroArt › wither), s'affaisse et pâlit, pendant que les feuilles s'envolent.
func _draw_body(ci: Node2D) -> void:
	var k := progress()
	var gone := smoothstep(0.3, 0.85, k)
	if gone < 1.0:
		ci.self_modulate.a = 1.0 - gone
		HeroArt.draw(ci, Vector2(0, -14.0), 14.0, facing, {"t": t, "wither": Anim.ease_out(clampf(k / 0.55, 0.0, 1.0)), "side": side})
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for l in _leaves:
		var u := t - float(l["start"])
		if u <= 0.0:
			continue
		var life := 0.7
		var a := 1.0 - clampf(u / life, 0.0, 1.0)
		if a <= 0.0:
			continue
		var v: Vector2 = l["vel"]
		# Elles montent, le vent les emporte du côté du regard, elles tournoient.
		var p: Vector2 = l["from"] + v * u + Vector2(side * 40.0 * u * u + sin(u * 9.0 + float(l["rot"])) * 3.0, 0.0)
		var col: Color = l["col"]
		var pts := HeroArt.leaf_pts(p, float(l["len"]), float(l["rot"]) + float(l["spin"]) * u)
		ci.draw_colored_polygon(pts, Color(col, a))
		# Un fil d'encre autour : la feuille se lit sur le sol sombre comme sur l'herbe.
		pts.append(pts[0])
		ci.draw_polyline(pts, Color(Art.bc("encre"), 0.55 * a), 1.0, true)


## Le masque : il se détache à hauteur de tête, tombe, rebondit et reste couché au sol, puis s'efface.
func _draw_mask(ci: Node2D) -> void:
	var k := progress()
	var evol := float(look.get("evol", 0.0))
	var u := lerpf(54.0, 40.0, evol) / 100.0
	var an: Dictionary = Esprit.anchors(look)
	var head: Vector2 = Vector2((an["mask"] as Vector2).x * side, (an["mask"] as Vector2).y) * u
	var rest := Vector2(side * 9.0, -2.0)
	var drop := clampf((k - 0.22) / 0.45, 0.0, 1.0)
	var pos: Vector2
	var rot := 0.0
	var flat := 1.0
	if drop <= 0.0:
		pos = head
	elif drop < 1.0:
		# Chute en arc, un petit rebond aux trois quarts.
		var f := Anim.ease_in(minf(drop / 0.75, 1.0))
		pos = head.lerp(rest, f)
		if drop > 0.75:
			pos.y -= 4.0 * sin((drop - 0.75) / 0.25 * PI)
		rot = side * 1.35 * Anim.ease_out(drop)
		flat = lerpf(1.0, 0.62, Anim.ease_out(drop))
	else:
		pos = rest
		rot = side * 1.35
		flat = 0.62
	var fade := 1.0 - clampf((t - duration()) / maxf(mask_stay(), 0.01), 0.0, 1.0)
	ci.self_modulate.a = fade
	if fade <= 0.0 or DisplayServer.get_name() == "headless":
		return
	if drop >= 1.0:
		# Ombre portée du masque couché.
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		Encre.disque(ci, rest + Vector2(0, 3), 7.0 * u / 0.4, Color(Art.c("decor").darkened(0.5), 0.3))
	var rm := float(an["rm"])
	var xf := Transform2D(rot, Vector2(u * side, u * flat), 0.0, pos)
	var dom := HeroArt._dominant(look)
	var avant := str(look.get("masque", ""))
	# La lueur des fentes s'éteint à mesure que le masque se pose.
	var glow := 1.0 - 0.8 * drop
	if avant != "":
		MasquesAvant.draw(ci, xf, Vector2.ZERO, rm, avant, {"t": t, "glow": 0.55 * glow})
	else:
		Esprit._mask(ci, xf, Vector2.ZERO, rm, K.progress(look), K.accent(dom), Color(K.glow(dom), glow), 0.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Calque de dessin (corps, masque) : chacun a son propre fondu.
class _Layer extends Node2D:
	var drawer: Callable

	func _draw() -> void:
		drawer.call(self)

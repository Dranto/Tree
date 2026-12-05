## Trouvaille de l'humus « Les lucioles égarées » : une luciole perdue dans chacune des six chambres ; chacune rejoint la lanterne du masque (sa lumière grandit un peu sur l'étage) ; les six ramenées au bord du puits l'allument, et la greffe tombe.
##
## Entrée de etages.json › etages › 1 › curiosites : « chambre » « puits » et « decalage » (où tombe la
## greffe, au bord du puits). Facultatifs : « attrape » (px, distance où une luciole rejoint le héros),
## « caches » (chambres des gardiens : la luciole se cache dans un couloir voisin, voir _hideout),
## « bord » (px du centre du puits où les lucioles s'y posent), « gain » (agrandissement de la lanterne
## par luciole). « vu » vaut 1 : la trouvaille compte comme vue (carte) à la première luciole prise,
## pas dès l'arrivée au puits. Avancée gardée dans les drapeaux « lucioles_humus_<chambre> » (pas « curio_ » : seule la
## trouvaille entière compte pour la carte).
## Lu de la loi « nuit » sans la changer : Nuit.set_mask_gain, groupe Nuit.GLOW_GROUP (elles éclairent un
## peu et se dessinent par-dessus le noir). Aucun texte.
extends Curiosite

## Préfixe des drapeaux d'avancée (une luciole ramenée par chambre).
const FLAG := "lucioles_humus_"
## Vol vers le bord du puits (s), avant que la greffe tombe.
const LIGHT_UP := 1.6
## Une luciole perdue se tient à cette part du rayon de sa chambre, côté extérieur.
const HOME := 0.55

## Une luciole par chambre : {chambre, home (monde), pos (monde), etat : « perdue », « suit », « puits »}.
var flies: Array = []
## Vol vers le puits en cours (s, -1 : pas encore).
var landing := -1.0
var _shaft := Vector2.ZERO


func setup() -> void:
	add_to_group(Nuit.GLOW_GROUP)
	var map = get_parent() if get_parent() != null and get_parent().has_method("room") else null
	if map == null and main != null:
		map = main.get("etage_map")
	flies = []
	if map == null:
		return
	_shaft = map.shaft_point() if map.has_method("shaft_point") else global_position
	var i := 0
	for rm in map.rooms:
		if str(rm.get("kind", "")) != "chambre":
			continue
		var rid := str(rm["id"])
		var out: Vector2 = (rm["pos"] - _shaft).normalized()
		var a := out.angle() + (0.7 if i % 2 == 0 else -0.7)
		var home: Vector2 = rm["pos"] + Vector2.from_angle(a) * float(rm["r"]) * HOME
		var hid = _hideout(map, rid)
		if hid != null:
			home = hid
		var st := "suit" if bool(Game.flags.get(FLAG + rid, false)) else "perdue"
		flies.append({"chambre": rid, "home": home, "pos": home if st == "perdue" else _hero_pos(), "etat": st, "i": i})
		i += 1
	_apply_gain()


## Cachette hors de la chambre (« caches » : {chambre: [voisine, t]}) : dans le couloir de l'anneau vers
## la voisine, au pied de sa paroi nord. Pour les chambres des gardiens : la prendre ne réveille personne.
func _hideout(map, rid: String):
	var caches = data.get("caches", {})
	if not caches is Dictionary or not caches.has(rid):
		return null
	var c: Array = caches[rid]
	var a: Dictionary = map.room(rid)
	var b: Dictionary = map.room(str(c[0]))
	if a.is_empty() or b.is_empty():
		return null
	var w := 190.0
	for co in map.corridors:
		if (co["a"].is_equal_approx(a["pos"]) and co["b"].is_equal_approx(b["pos"])) or (co["a"].is_equal_approx(b["pos"]) and co["b"].is_equal_approx(a["pos"])):
			w = float(co["w"])
	var n: Vector2 = (b["pos"] - a["pos"]).orthogonal().normalized()
	if n.y > 0.0:
		n = -n
	return a["pos"].lerp(b["pos"], float(c[1]) if c.size() > 1 else 0.5) + n * w * 0.3


func restore() -> void:
	for f in flies:
		f["etat"] = "puits"
		f["pos"] = _rim(f["i"])
	landing = LIGHT_UP
	_apply_gain()
	Redessin.une_fois(self)


func on_solved() -> void:
	for f in flies:
		f["etat"] = "puits"
	_apply_gain()


## Lucioles ramenées (qui suivent le héros ou posées au puits).
func gathered() -> int:
	var n := 0
	for f in flies:
		if f["etat"] != "perdue":
			n += 1
	return n


## Lanterne du masque : un peu plus grande par luciole ramenée.
func _apply_gain() -> void:
	Nuit.set_mask_gain(1.0 + float(data.get("gain", 0.06)) * gathered())


func _hero_pos() -> Vector2:
	if main != null and main.get("player") != null:
		return main.player.global_position
	return global_position


## Place de la luciole i au bord du puits (un anneau vu de trois quarts).
func _rim(i: int) -> Vector2:
	var a := TAU * i / maxf(1.0, flies.size()) - PI * 0.5 + t * 0.25
	var r := float(data.get("bord", 230.0))
	return _shaft + Vector2(cos(a) * r, sin(a) * r * 0.62) + Vector2(0, -10)


func tick(_delta: float, _dist: float) -> void:
	if flies.is_empty():
		return
	var hero := _hero_pos()
	var catch_r := float(data.get("attrape", 70.0))
	for f in flies:
		if f["etat"] == "perdue" and hero.distance_to(f["pos"]) < catch_r:
			f["etat"] = "suit"
			Game.flags[FLAG + str(f["chambre"])] = true
			# Vue (carte) à la première luciole prise, pas en arrivant au puits (« vu » : 1 px).
			if not seen:
				seen = true
				Game.flags[flag() + "_vu"] = true
			Sfx.play("ramasse", f["pos"], 1.0 + 0.12 * gathered())
			if Nuit.active():
				Nuit.add_light(f["pos"], 120.0, 0.5, 0.7)
			_apply_gain()
	# Les six ramenées au bord du puits : elles s'y posent et l'allument.
	if landing < 0.0 and gathered() >= flies.size() and hero.distance_to(_shaft) < float(data.get("bord", 230.0)) + 90.0:
		landing = 0.0
		for f in flies:
			f["etat"] = "puits"
		Sfx.play("floraison", _shaft, 1.2)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if landing >= 0.0 and landing < LIGHT_UP:
		landing += delta
		if landing >= LIGHT_UP and not done:
			solve(global_position)


func _process(delta: float) -> void:
	var hero := _hero_pos()
	for f in flies:
		var i: int = f["i"]
		var to: Vector2
		match str(f["etat"]):
			"perdue":
				# Elle erre en petites boucles autour de sa place.
				to = f["home"] + Vector2(sin(t * 0.9 + i * 1.7) * 46.0, sin(t * 1.3 + i) * 28.0)
			"suit":
				# Autour de la lanterne du masque, en couronne.
				var a := t * 1.4 + TAU * i / maxf(1.0, flies.size())
				to = hero + Vector2(cos(a) * 34.0, sin(a) * 18.0 - 44.0 + sin(t * 3.0 + i) * 5.0)
			_:
				to = _rim(i)
		f["pos"] = (f["pos"] as Vector2).lerp(to, clampf(delta * 4.0, 0.0, 1.0))
	if not Nuit.active():
		Redessin.une_fois(self)


## Lumières (crochet de la loi) : chaque luciole un peu, et l'anneau du puits allumé une fois résolue.
func night_lights() -> Array:
	var out: Array = []
	for f in flies:
		var k := 0.45 if f["etat"] != "puits" else 0.4 + 0.45 * clampf(landing / LIGHT_UP, 0.0, 1.0)
		out.append([f["pos"], 70.0 if f["etat"] != "puits" else 110.0, k])
	return out


## Par-dessus le noir : le halo et le cœur de chaque luciole, qui clignent.
func draw_over_night(ci: CanvasItem, xf: Transform2D) -> void:
	var z := xf.get_scale().x
	var view := ci.get_viewport_rect().grow(40.0)
	var col := Art.etc("humus", "luciole")
	for f in flies:
		var s: Vector2 = xf * (f["pos"] as Vector2)
		if not view.has_point(s):
			continue
		var i: int = f["i"]
		var blink := 0.55 + 0.45 * sin(t * (2.1 + 0.3 * i) + i * 2.0)
		if f["etat"] == "perdue":
			# Égarée : elle s'éteint presque, puis repart.
			blink *= 0.35 + 0.65 * clampf(sin(t * 0.7 + i * 1.3) * 1.5 + 0.8, 0.0, 1.0)
		if f["etat"] == "puits":
			# Posée au bord du puits : elle luit franchement, sans s'éteindre.
			blink = 0.8 + 0.2 * blink
			ci.draw_circle(s, maxf(10.0, 30.0 * z), Color(col, 0.07 * blink))
		ci.draw_circle(s, maxf(6.0, 18.0 * z), Color(col, 0.08 * blink))
		ci.draw_circle(s, maxf(3.0, 7.0 * z), Color(col, 0.25 * blink))
		ci.draw_circle(s, maxf(1.0, 2.0 * z), Color(col.lightened(0.4), 0.95 * blink))


## Sans nuit (captures du décor) : les lucioles dessinées dans le monde.
func _draw() -> void:
	if Nuit.active():
		return
	var col := Art.etc("humus", "luciole")
	for f in flies:
		var p: Vector2 = to_local(f["pos"])
		draw_circle(p, 6.0, Color(col, 0.25))
		draw_circle(p, 2.2, col.lightened(0.3))

## Ce qui bouge dans le décor de l'humus (finitions D1, enfant d'etage_decor.gd) : radicelles et fils de mycélium qui se balancent sur les parois, gouttes et filets de terre qui tombent de la lèvre, cloportes, vers de terre, papillons de nuit autour des champignons qui luisent, bouffées de spores ; dessin seul, à l'écran seulement.
##
## Tout est tiré une fois au montage de l'étage (graine fixe : un même endroit vit toujours pareil), puis
## animé par le temps du décor ; rien n'est cuit, rien n'a de collision ni n'éclaire la nuit (seules les
## lueurs d'etage_decor.gd éclairent) : on voit ces vies près du masque, des champignons et de la mousse.
## Avec « Réduire les effets » : un tiers seulement.
extends Node2D

const Paint = preload("res://scripts/world_art/etage_paint.gd")

var decor
## Listes tirées au montage : fils, gouttes, filets de terre, bestioles, vers, papillons, spores.
var threads: Array = []
var drips: Array = []
var dust: Array = []
var critters: Array = []
var worms: Array = []
var moths: Array = []
var puffs: Array = []
var _pal := ""


func _process(_delta: float) -> void:
	if decor != null and decor.built > 0 and decor.map != null and decor.map.main != null \
			and decor.map.main.player != null and decor.map.holds(decor.map.main.player.position):
		queue_redraw()


## Tire les vies de l'étage (seulement l'humus).
func build(g: Dictionary, palette: String) -> void:
	clear()
	_pal = palette
	if palette != "humus":
		return
	for rm in g["rooms"]:
		var r := RandomNumberGenerator.new()
		r.seed = hash([g["n"], rm["id"], "vie"])
		var rr := float(rm["r"])
		var big: bool = rm["kind"] != "puits"
		# Radicelles et fils qui pendent de la lèvre au nord.
		for i in (18 if big else 10):
			var a := r.randf_range(-PI + 0.25, -0.25)
			var k := Paint.hk(a)
			if k < 0.4:
				continue
			var top := Paint.wall_pt(rm, a, 1.0) + Vector2(0, 2)
			var myc := r.randf() < 0.45
			threads.append({"top": top, "len": Paint.room_h(rm) * k * r.randf_range(0.18, 0.5), "w": r.randf_range(0.9, 1.8) if myc else r.randf_range(1.4, 2.6),
				"myc": myc, "ph": r.randf() * TAU, "sp": r.randf_range(0.5, 1.1), "amp": r.randf_range(3.0, 7.0), "bead": r.randf() < 0.4})
		# Gouttes : du bout d'une racine du rideau jusqu'au pied de la paroi.
		for i in (5 if big else 2):
			var a := r.randf_range(-PI + 0.4, -0.4)
			var k := Paint.hk(a)
			if k < 0.4:
				continue
			var top := Paint.wall_pt(rm, a, r.randf_range(0.55, 0.85))
			var foot := Paint.wall_pt(rm, a, 0.0, -r.randf_range(10.0, 24.0))
			drips.append({"top": top, "foot": foot, "per": r.randf_range(2.2, 4.8), "ph": r.randf()})
		# Filets de terre qui s'éboulent de la lèvre.
		for i in (4 if big else 2):
			var a := r.randf_range(-PI + 0.3, -0.3)
			if Paint.hk(a) < 0.35:
				continue
			dust.append({"top": Paint.wall_pt(rm, a, 1.0, -2.0), "foot": Paint.wall_pt(rm, a, 0.0, -6.0), "per": r.randf_range(5.0, 11.0), "ph": r.randf()})
		# Cloportes et scarabées : ils errent dans la bande du bord, s'arrêtent, repartent.
		for i in (7 if big else 3):
			var a := r.randf() * TAU
			var home: Vector2 = rm["pos"] + Vector2.from_angle(a) * rr * r.randf_range(0.7, 0.88) * Vector2(1.0, 0.92)
			critters.append({"home": home, "rad": r.randf_range(18.0, 46.0), "sp": r.randf_range(0.12, 0.3) * (1.0 if r.randf() < 0.5 else -1.0),
				"ph": r.randf() * TAU, "s": r.randf_range(2.6, 4.2), "beetle": r.randf() < 0.35, "pause": r.randf_range(0.3, 0.6)})
		# Vers de terre qui sortent du sol, s'étirent et rentrent.
		for i in (4 if big else 2):
			var a := r.randf() * TAU
			var p: Vector2 = rm["pos"] + Vector2.from_angle(a) * rr * r.randf_range(0.35, 0.85) * Vector2(1.0, 0.92)
			worms.append({"pos": p, "dir": r.randf_range(-0.6, 0.6) + (PI if r.randf() < 0.5 else 0.0), "per": r.randf_range(6.0, 11.0), "ph": r.randf(), "len": r.randf_range(10.0, 16.0)})
	# Papillons de nuit autour des grands champignons qui luisent ; bouffées de spores de leurs chapeaux.
	var gr := RandomNumberGenerator.new()
	gr.seed = hash([g["n"], "papillons"])
	for gl in Paint.glow_spots(g):
		var cap: Array = gl["caps"][0]
		var top: Vector2 = gl["pos"] + cap[0] + Vector2(0, -float(cap[1]) * 3.2)
		if gr.randf() < 0.6:
			for j in gr.randi_range(1, 2):
				moths.append({"c": top + Vector2(0, -10), "rx": gr.randf_range(14.0, 26.0), "ry": gr.randf_range(7.0, 13.0), "sp": gr.randf_range(1.4, 2.4) * (1.0 if gr.randf() < 0.5 else -1.0), "ph": gr.randf() * TAU})
		puffs.append({"top": top, "per": gr.randf_range(4.0, 8.0), "ph": gr.randf(), "s": float(cap[1])})


func clear() -> void:
	threads = []
	drips = []
	dust = []
	critters = []
	worms = []
	moths = []
	puffs = []


func _draw() -> void:
	if decor == null or decor.built <= 0 or _pal != "humus":
		return
	var cam := get_viewport().get_camera_2d()
	var c: Vector2 = cam.get_screen_center_position() if cam != null else Vector2.ZERO
	var half: Vector2 = get_viewport().get_visible_rect().size * 0.5 / (cam.zoom if cam != null else Vector2.ONE) + Vector2(60, 200)
	var view := Rect2(c - half, half * 2.0)
	var t: float = decor.t
	var step := 3 if Settings.reduce_effects else 1
	var ink := Art.etc(_pal, "trait")
	var fil := Art.etc(_pal, "fil")
	var bark := Art.etc(_pal, "racine_ombre").lightened(0.08)
	var bark_l := Art.etc(_pal, "racine")
	var water := Art.etc(_pal, "champi_lueur")
	var earth := Art.etc(_pal, "terreau").lightened(0.2)
	# Fils et radicelles qui se balancent (le bout bouge, le haut tient).
	for i in range(0, threads.size(), step):
		var th: Dictionary = threads[i]
		var top: Vector2 = th["top"]
		if not view.has_point(top):
			continue
		var l: float = th["len"]
		var sw: float = sin(t * th["sp"] + th["ph"]) * th["amp"] + sin(t * th["sp"] * 2.3 + th["ph"] * 1.7) * th["amp"] * 0.3
		var pts := PackedVector2Array()
		for j in 6:
			var u := j / 5.0
			pts.append(top + Vector2(sw * u * u, l * u))
		if th["myc"]:
			draw_polyline(pts, Color(fil, 0.45), th["w"], true)
			if th["bead"]:
				draw_circle(pts[5], 1.6, Color(fil, 0.8))
		else:
			draw_polyline(pts, Color(ink, 0.85), th["w"] + 1.2, true)
			draw_polyline(pts, bark, th["w"], true)
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2]]), bark_l, th["w"] * 0.4, true)
			if th["bead"]:
				# Une goutte qui perle au bout de la radicelle.
				var k := fposmod(t * 0.3 + th["ph"], 1.0)
				draw_circle(pts[5] + Vector2(0, 2.0 + k * 1.5), 0.8 + k * 1.2, Color(water, 0.35 + 0.4 * k))
	# Gouttes qui tombent, puis un rond dans la terre mouillée.
	for i in range(0, drips.size(), step):
		var d: Dictionary = drips[i]
		var top: Vector2 = d["top"]
		var foot: Vector2 = d["foot"]
		if not view.has_point(foot):
			continue
		var u := fposmod(t / d["per"] + d["ph"], 1.0)
		var fall := 0.3
		draw_circle(top + Vector2(0, 2), 1.2 + 1.2 * clampf(u / 0.5, 0.0, 1.0) if u > fall else 1.2, Color(water, 0.55))
		if u < fall:
			var f := (u / fall) * (u / fall)
			var p := top.lerp(foot, f)
			draw_line(p - Vector2(0, 4.0 * f + 1.0), p, Color(water, 0.75), 1.6, true)
		elif u < fall + 0.35:
			var k := (u - fall) / 0.35
			draw_polyline(_ell(foot, 3.0 + 12.0 * k, (3.0 + 12.0 * k) * 0.45), Color(water, 0.45 * (1.0 - k)), 1.0, true)
	# Filets de terre : quelques grains qui roulent le long de la paroi, une bouffée au pied.
	for i in range(0, dust.size(), step):
		var d: Dictionary = dust[i]
		var foot: Vector2 = d["foot"]
		if not view.has_point(foot):
			continue
		var u := fposmod(t / d["per"] + d["ph"], 1.0)
		if u > 0.3:
			continue
		var k := u / 0.3
		for j in 6:
			var f := clampf(k * 1.3 - j * 0.06, 0.0, 1.0)
			if f <= 0.0 or f >= 1.0:
				continue
			var p: Vector2 = (d["top"] as Vector2).lerp(foot, f * f) + Vector2(sin(j * 2.1) * 2.0, 0)
			draw_circle(p, 1.0 + (j % 2) * 0.5, Color(earth, 0.9))
		if k > 0.7:
			var q := (k - 0.7) / 0.3
			draw_colored_polygon(_ell_fill(foot, 4.0 + 10.0 * q, 2.0 + 4.0 * q), Color(earth, 0.35 * (1.0 - q)))
	# Cloportes et scarabées.
	for i in range(0, critters.size(), step):
		var cr: Dictionary = critters[i]
		var home: Vector2 = cr["home"]
		if not view.has_point(home):
			continue
		# Marche par à-coups : la phase avance, s'arrête un peu, repart.
		var raw: float = t * absf(cr["sp"]) + cr["ph"]
		var cyc := fposmod(raw, 1.0)
		var walk: float = floorf(raw) + clampf(cyc / (1.0 - cr["pause"]), 0.0, 1.0)
		var a: float = walk * signf(cr["sp"]) * 1.7 + cr["ph"]
		var rad: float = cr["rad"]
		var p := home + Vector2(cos(a) * rad + sin(a * 2.3) * rad * 0.3, sin(a) * rad * 0.55)
		var head := Vector2(-sin(a) * rad + cos(a * 2.3) * rad * 0.69, cos(a) * rad * 0.55).normalized() * signf(cr["sp"])
		var moving: bool = cyc < 1.0 - cr["pause"]
		_bug(p, head, cr["s"], cr["beetle"], t if moving else 0.0)
	# Vers de terre.
	for i in range(0, worms.size(), step):
		var w: Dictionary = worms[i]
		var p: Vector2 = w["pos"]
		if not view.has_point(p):
			continue
		var u := fposmod(t / w["per"] + w["ph"], 1.0)
		var out := clampf(sin(u * PI / 0.45), 0.0, 1.0) if u < 0.45 else 0.0
		draw_colored_polygon(_ell_fill(p, 4.0, 2.0), Color(ink, 0.6))
		if out <= 0.02:
			continue
		var l: float = w["len"] * out
		var dir := Vector2.from_angle(w["dir"])
		var pts := PackedVector2Array()
		for j in 7:
			var v := j / 6.0
			pts.append(p + dir * l * v * 0.6 + Vector2(0, -l * v * 0.7) + dir.orthogonal() * sin(v * 4.0 + t * 3.0) * 2.0 * v)
		draw_polyline(pts, Color(ink, 0.8), 3.4, true)
		draw_polyline(pts, Art.etc(_pal, "ver_terre"), 2.4, true)
		draw_circle(pts[6], 1.3, Art.etc(_pal, "ver_terre").lightened(0.2))
	# Papillons de nuit qui tournent autour des chapeaux qui luisent.
	for i in range(0, moths.size(), step):
		var m: Dictionary = moths[i]
		var cc: Vector2 = m["c"]
		if not view.has_point(cc):
			continue
		var a: float = t * m["sp"] + m["ph"]
		var p := cc + Vector2(cos(a) * m["rx"], sin(a) * m["ry"] + sin(a * 3.1) * 3.0)
		var flap := absf(sin(t * 22.0 + m["ph"]))
		var wcol := fil.darkened(0.15)
		for sx in [-1.0, 1.0]:
			draw_colored_polygon(PackedVector2Array([p, p + Vector2(sx * 4.5, -2.5 * flap - 0.5), p + Vector2(sx * 3.5, 1.5)]), Color(wcol, 0.85))
		draw_circle(p, 0.9, ink)
	# Bouffées de spores : quelques points clairs qui montent et s'éteignent.
	for i in range(0, puffs.size(), step):
		var pf: Dictionary = puffs[i]
		var top: Vector2 = pf["top"]
		if not view.has_point(top):
			continue
		var u := fposmod(t / pf["per"] + pf["ph"], 1.0)
		if u > 0.4:
			continue
		var k := u / 0.4
		for j in 6:
			var ang := -PI * 0.5 + (j - 2.5) * 0.35
			var q := top + Vector2.from_angle(ang) * (4.0 + 22.0 * k) + Vector2(sin(t * 2.0 + j) * 2.0, -10.0 * k)
			draw_circle(q, 1.1 + 0.4 * (j % 2), Color(water.lightened(0.3), 0.8 * (1.0 - k)))


## Un cloporte (anneaux, antennes) ou un scarabée (élytres luisants), tourné vers head ; pattes qui
## bougent quand il marche (t > 0).
func _bug(p: Vector2, head: Vector2, s: float, beetle: bool, t: float) -> void:
	var ink := Art.etc(_pal, "trait")
	var body := Art.etc(_pal, "scarabee" if beetle else "cloporte")
	var hi := Art.etc(_pal, "scarabee_reflet" if beetle else "cloporte_reflet")
	var side := head.orthogonal()
	draw_colored_polygon(_ell_fill(p + Vector2(1.0, 1.2), s * 1.2, s * 0.7), Color(ink, 0.4))
	for j in 3:
		var o := (j - 1) * s * 0.55
		var w := sin(t * 18.0 + j * 2.0) * 0.6 if t > 0.0 else 0.0
		for sx in [-1.0, 1.0]:
			var b := p + head * o
			draw_line(b, b + side * sx * s * 1.05 + head * (w * sx) * s * 0.4, ink, 0.8, true)
	var pts := PackedVector2Array()
	for j in 12:
		var a := TAU * j / 12.0
		pts.append(p + head * cos(a) * s * 1.1 + side * sin(a) * s * 0.62)
	draw_colored_polygon(pts, body)
	draw_polyline(pts + PackedVector2Array([pts[0]]), ink, 0.8, true)
	if beetle:
		draw_line(p - head * s * 0.9, p + head * s * 0.6, ink, 0.7, true)
	else:
		for j in 3:
			var o := (j - 1) * s * 0.45
			draw_line(p + head * o + side * s * 0.55, p + head * o - side * s * 0.55, Color(ink, 0.7), 0.6, true)
	draw_circle(p + head * s * 0.2 - side * s * 0.2, s * 0.25, Color(hi, 0.8))
	var hd := p + head * s * 1.1
	for sx in [-1.0, 1.0]:
		draw_line(hd, hd + head * s * 0.8 + side * sx * s * 0.5, ink, 0.6, true)


func _ell(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := _ell_fill(c, rx, ry)
	pts.append(pts[0])
	return pts


func _ell_fill(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for j in 14:
		var a := TAU * j / 14.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts

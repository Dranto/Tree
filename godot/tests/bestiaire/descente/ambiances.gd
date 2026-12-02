## Planche D du jalon 15 : une vignette d'ambiance par étage de la descente, à l'échelle du jeu, avec
## l'Esprit masqué : I l'humus dans le noir (la lumière du masque), II les galeries (murs qui bougent en
## mesure), III la nappe à marée haute, et le fond (la racine pivot dans sa grotte).
##   tools/godot.sh --xvfb -s res://tests/bestiaire/descente/ambiances.gd -- DOSSIER
extends SceneTree

const Bake = preload("res://tests/bestiaire/bake.gd")
const C = preload("res://tests/bestiaire/commun.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")
const P = preload("res://tests/bestiaire/descente/planche.gd")
const Mycelium = preload("res://scripts/creature_art/descente/_mycelium.gd")
const Racine = preload("res://scripts/creature_art/descente/_racine_fletrissure.gd")
const Rhizome = preload("res://scripts/creature_art/descente/_rhizome.gd")

const W := 1600
const H := 900
## Échelle du jeu (1600×900 : 1 px du jeu = 1 px de la vignette).
const S := 1.0


func _initialize() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var b := Bake.new(self)
	for id in ["humus", "galeries", "nappe", "fond"]:
		var img := await b.bake(Vector2i(W, H), Callable(self, "_" + id), 2)
		img.save_png(out.path_join("etage_%s.png" % id))
		print("ambiance ", id)
	quit(0)


static func hero(ci: CanvasItem, p: Vector2) -> void:
	C.draw_after(ci, "heros", p, S, {"t": 0.4, "look": 0.1})


## Anneau sombre (r0 → r1) autour de c : la nuit qui mange tout hors de la lumière.
static func annulus(ci: CanvasItem, c: Vector2, r0: float, r1: float, col: Color, flat := 0.62) -> void:
	var n := 48
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var q := PackedVector2Array([c + Vector2(cos(a0) * r0, sin(a0) * r0 * flat), c + Vector2(cos(a0) * r1, sin(a0) * r1 * flat),
			c + Vector2(cos(a1) * r1, sin(a1) * r1 * flat), c + Vector2(cos(a1) * r0, sin(a1) * r0 * flat)])
		ci.draw_colored_polygon(q, col)


static func darkness(ci: CanvasItem, c: Vector2, r: float, alpha: float, tint := Color.BLACK) -> void:
	for i in 8:
		var u := i / 7.0
		annulus(ci, c, r * (0.55 + 0.6 * u), 3000.0, Color(tint, alpha * 0.16))


## I « L'humus » : nuit de terre ; seule la lueur du masque montre le sol, les fils, les petits chapeaux ;
## au loin, des yeux de Flétris et des chapeaux phosphorescents ; à droite le bord du puits central.
func _humus(ci: CanvasItem) -> void:
	P.ground(ci, Rect2(0, 0, W, H), 1, 5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var xf := Ink.frame(Vector2.ZERO, 100.0, false)
	for i in 70:
		var a := Vector2(rng.randf() * W, rng.randf() * H)
		D.hypha(ci, xf, a, a + Vector2(rng.randf_range(-120, 120), rng.randf_range(-50, 50)), 1.6, Color(D.c(1, "fil"), 0.55), 6.0, i)
	# Puits central : un grand trou rond, bord d'humus, fils qui y plongent.
	var well := Vector2(1310, 300)
	ci.draw_colored_polygon(Art.ellipse(well, 230, 120, 48), D.c(1, "sol_clair"))
	ci.draw_colored_polygon(Art.ellipse(well + Vector2(0, 6), 200, 100, 48), Color("050403"))
	for i in 14:
		var a := PI * (0.05 + 0.9 * i / 13.0) + PI
		var p := well + Vector2(cos(a) * 210, sin(a) * 110)
		D.hypha(ci, xf, p, p + Vector2(cos(a) * -40, 50), 2.2, Color(D.c(1, "fil"), 0.8), 4.0, i)
	# Petits chapeaux pâles et roches.
	for i in 40:
		var p := Vector2(rng.randf() * W, rng.randf_range(80, H))
		var f := Ink.frame(p, 60.0 + rng.randf() * 40.0, rng.randf() < 0.5)
		Ink.part(ci, f, PackedVector2Array([Vector2(-3, 0), Vector2(-2, -40), Vector2(2, -40), Vector2(3, 0)]), D.pal(1, "chair"), 1.5)
		Ink.part(ci, f, Ink.oval(Vector2(0, -42), 14, 8, 16), D.pal(1, "chapeau") if i % 3 else D.pal(1, "chair"), 1.6)
	# Ennemis tapis dans le noir : paires d'yeux de braise.
	var eyes := [Vector2(240, 220), Vector2(520, 130), Vector2(1080, 640), Vector2(1450, 760), Vector2(180, 700), Vector2(860, 110)]
	var hp := Vector2(760, 520)
	# Nuit.
	darkness(ci, hp, 520.0, 0.9)
	for e: Vector2 in eyes:
		for s in [-1.0, 1.0]:
			Ink.ember(ci, Ink.frame(e + Vector2(s * 9, 0), 100.0, false), Ink.oval(Vector2.ZERO, 0.05, 0.03, 8), 0.3)
			ci.draw_colored_polygon(Art.ellipse(e + Vector2(s * 9, 0), 4.5, 2.4, 10), Art.bc("braise"))
	# Chapeaux phosphorescents (repères lumineux dans le noir).
	for i in 9:
		var p := Vector2(rng.randf() * W, rng.randf() * H)
		if p.distance_to(hp) < 300:
			continue
		Ink.halo(ci, p, 36.0, Color("b9f0ff"), 1.2)
		ci.draw_colored_polygon(Art.ellipse(p, 7, 4, 10), Color("dffaff"))
	# Lueur du masque autour du héros (chaude, douce).
	Ink.halo(ci, hp + Vector2(0, -30), 160.0, Color("fff4d8"), 0.35)
	hero(ci, hp)


## II « Les galeries » : couloirs d'argile vus de 3/4 ; un pan de mur en train de glisser (en mesure),
## poussière et traits de mouvement ; racines au plafond, lampes de braise, le corps du Rhizome qui passe.
func _galeries(ci: CanvasItem) -> void:
	P.ground(ci, Rect2(0, 0, W, H), 2, 9)
	var walls := [Rect2(0, 0, W, 170), Rect2(0, 760, W, 140), Rect2(560, 330, 160, 300), Rect2(1060, 170, 150, 260), Rect2(1060, 560, 150, 200), Rect2(0, 420, 300, 140)]
	var shift := Vector2(0, 48)
	for i in walls.size():
		var r: Rect2 = walls[i]
		if i == 3:
			# Le pan qui bouge : sillon à l'ancienne place, traits de mouvement, poussière.
			ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 10), Vector2(r.size.x, shift.y + 10)), D.c(2, "tache"))
			for k in 4:
				var x := r.position.x + 20 + k * 36
				Ink.brush(ci, Ink.frame(Vector2.ZERO, 100.0, false), PackedVector2Array([Vector2(x, r.position.y - 20), Vector2(x, r.position.y + 30)]), 4.0, Color(D.c(2, "brume"), 0.5))
			r.position += shift
			D.ash_flakes(ci, Ink.frame(Vector2.ZERO, 100.0, false), r.end + Vector2(-r.size.x * 0.5, 0), Vector2(0, 30), 4.0, 40, 0.3, 3.0, D.c(2, "brume"), 0.7)
		_wall_block(ci, r, i)
	# Racines qui pendent des murs, lampes de braise (vers luisants).
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var xf := Ink.frame(Vector2.ZERO, 100.0, false)
	for i in 22:
		var x := rng.randf() * W
		Ink.brush(ci, xf, PackedVector2Array([Vector2(x, 150), Vector2(x + 6, 190), Vector2(x - 4, 220 + rng.randf() * 40)]), 3.0, Art.bc("racine", "bois"), 1.0, 0.0)
	for p: Vector2 in [Vector2(420, 200), Vector2(900, 210), Vector2(1400, 220), Vector2(300, 740), Vector2(860, 730)]:
		Ink.halo(ci, p, 70.0, Art.bc("braise"), 1.2)
		ci.draw_circle(p, 6.0, Art.bc("braise_coeur"))
	# Le corps du Rhizome qui traverse un mur au fond (arche).
	var rxf := Ink.frame(Vector2(1380, 520), 120.0, false)
	var pts := PackedVector2Array()
	for k in 11:
		var u := k / 10.0
		pts.append(Vector2(-90 + 180 * u, -90 * sin(PI * u)))
	D.coil(ci, rxf, pts, 10.0, 10.0, Rhizome.flesh(0.0), D.c(2, "cendre"))
	D.hole(ci, rxf, Vector2(-90, 0), 16, 7)
	D.hole(ci, rxf, Vector2(90, 0), 16, 7)
	hero(ci, Vector2(840, 520))
	darkness(ci, Vector2(840, 480), 700.0, 0.5, Color("140806"))


## Un bloc de mur d'argile : face avant (sombre), dessus (clair), strates, encre.
static func _wall_block(ci: CanvasItem, r: Rect2, salt: int) -> void:
	var top := 40.0
	var face := Rect2(r.position + Vector2(0, r.size.y - top - 30), Vector2(r.size.x, top + 30))
	var xf := Ink.frame(Vector2.ZERO, 100.0, false)
	var outline := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	Ink.ink_world(ci, outline, 3.0)
	ci.draw_rect(r, D.c(2, "argile").lerp(D.c(2, "argile_reflet"), 0.25))
	ci.draw_rect(face, D.c(2, "argile_ombre").lerp(D.c(2, "argile"), 0.4))
	ci.draw_rect(Rect2(face.position + Vector2(0, face.size.y - 12), Vector2(face.size.x, 12)), D.c(2, "argile_ombre"))
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	for k in int(r.size.x * r.size.y / 3000.0):
		var p := r.position + Vector2(rng.randf() * r.size.x, rng.randf() * (r.size.y - top - 30))
		ci.draw_colored_polygon(Art.ellipse(p, rng.randf_range(6, 14), 3, 10), Color(D.c(2, "argile_ombre"), 0.5))
	for k in int(r.size.x / 40.0):
		var x := r.position.x + 10 + k * 40 + rng.randf() * 10
		Ink.brush(ci, xf, PackedVector2Array([Vector2(x, r.end.y - 4), Vector2(x + 4, r.end.y + 18), Vector2(x - 3, r.end.y + 30 + rng.randf() * 20)]), 2.6, Art.bc("racine", "bois"), 1.0, 0.0)
	for k in 2:
		var y := face.position.y + 14 + k * 14
		Ink.brush(ci, xf, PackedVector2Array([Vector2(face.position.x + 4, y), Vector2(face.get_center().x, y + 2), Vector2(face.end.x - 4, y - 1)]), 1.6, D.c(2, "argile_ombre"))


## III « La nappe » à marée haute : l'eau couvre tout sauf des îlots de pierre et les racines du Saule ;
## rais de lumière qui tombent des fissures, reflets, ondes ; le héros sur un îlot.
func _nappe(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(0, 0, W, H), D.c(3, "eau").darkened(0.35))
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var xf := Ink.frame(Vector2.ZERO, 100.0, false)
	# Fond vu au travers : dalles noyées.
	for i in 40:
		var p := Vector2(rng.randf() * W, rng.randf() * H)
		ci.draw_colored_polygon(Art.ellipse(p, rng.randf_range(30, 90), rng.randf_range(14, 36), 14), Color(D.c(3, "roche_ombre"), 0.35))
	# Reflets de surface.
	for i in 60:
		var p := Vector2(rng.randf() * W, rng.randf() * H)
		Ink.brush(ci, xf, PackedVector2Array([p, p + Vector2(rng.randf_range(20, 60), 0)]), 2.0, Color(D.c(3, "eau_reflet"), 0.35))
	# Îlots de pierre (le reste est sous l'eau à marée haute) ; bordés d'écume.
	var isles := [[Vector2(800, 560), 150.0, 70.0], [Vector2(300, 300), 110.0, 50.0], [Vector2(1300, 260), 90.0, 40.0], [Vector2(1250, 720), 120.0, 46.0], [Vector2(420, 760), 70.0, 30.0]]
	for isle: Array in isles:
		var c: Vector2 = isle[0]
		ci.draw_colored_polygon(Art.ellipse(c + Vector2(0, 8), isle[1] * 1.08, isle[2] * 1.15, 30), Color(D.c(3, "eau_reflet"), 0.35))
		D.rock(ci, xf, c, isle[1], isle[2], c.x * 0.01, D.pal(3, "roche"), 3.0)
		for k in 4:
			Ink.part(ci, xf, Ink.lumpy(c + Vector2(rng.randf_range(-isle[1], isle[1]) * 0.6, rng.randf_range(-isle[2], isle[2]) * 0.4), 18, 7, 12, 0.3, 4.0, k), {"clair": D.c(3, "feuille"), "ombre": D.c(3, "feuille").darkened(0.5)}, 1.2, 1.0, 0.0)
		D.ripples(ci, xf, c + Vector2(0, isle[2] * 0.7), isle[1] * 0.9, 2, c.x, D.c(3, "eau_reflet"))
	# Racines-tuyaux du Buveur qui sortent de l'eau, au loin.
	for k in 4:
		var a := Vector2(80 + k * 90, 520 + k * 30)
		var b := a + Vector2(70, -10)
		var pts := PackedVector2Array([a, a.lerp(b, 0.5) + Vector2(0, -60), b])
		Ink.brush(ci, xf, pts, 22.0, Ink.encre(), 0.8, 0.8)
		Ink.brush(ci, xf, pts, 18.0, D.c(3, "bois"), 0.8, 0.8)
		D.ripples(ci, xf, a, 20, 2, k, D.c(3, "eau_reflet"))
		D.ripples(ci, xf, b, 20, 2, k + 0.5, D.c(3, "eau_reflet"))
	# Rais de lumière froide depuis les fissures du plafond.
	for p: Vector2 in [Vector2(520, -40), Vector2(1100, -40), Vector2(1480, -40)]:
		D.ray(ci, xf, p, PI * 0.5 + 0.15, 900.0, 120.0, D.c(3, "eau_reflet"), 1.2)
	hero(ci, Vector2(800, 560))
	darkness(ci, Vector2(800, 460), 750.0, 0.45, Color("06121a"))


## Le fond : grotte de cendre, la racine pivot qui descend du plafond, braise au sol, le héros minuscule.
func _fond(ci: CanvasItem) -> void:
	P.ground(ci, Rect2(0, 0, W, H), 4, 13)
	Racine.draw(ci, Vector2(800, 520), Racine.HEIGHT, {"t": 0.5, "pose": 0})
	hero(ci, Vector2(800, 800))
	darkness(ci, Vector2(800, 520), 800.0, 0.55, Color("0e0708"))

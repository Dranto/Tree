## Le Socle (vraie forme de l'Ancien pétrifié, gardien de l'étage III « La nappe », planche D du
## jalon 15) : la roche-mère elle-même. Tout son corps est sous le sol ; on n'en voit que le visage,
## immense, affleurant au fond de l'arène, et deux mains de pierre qui sortent de la dalle. Repos : yeux
## clos, mains à plat, l'eau dort dans les fissures ; geste : un poing levé pour frapper, l'autre main
## ouverte qui ramasse ; phase 5 : visage fendu de braise, les deux poings levés, éclats en suspens.
## Pose (o) : t, pose (0 repos, 1 geste, 2 phase 5), flip.
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")

const HEIGHT := 200.0


static func stone(rage := 0.0) -> Dictionary:
	var p := D.pal(3, "roche")
	if rage > 0.0:
		p["ombre"] = p["ombre"].lerp(Art.bc("ronge"), 0.3)
	return p


static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	var t: float = o.get("t", 0.0)
	var pose: int = o.get("pose", 0)
	var rage := 1.0 if pose == 2 else 0.0
	var xf := Ink.frame(feet, h, o.get("flip", false))
	var st := stone(rage)
	# En jeu, la dalle et le visage sont cuits (« layer » body) ; en direct (« live »), les gouttes qui
	# coulent du front.
	var layer: String = o.get("layer", "")
	if layer == "live":
		_drips(ci, xf, Vector2(0, -44), t)
		return
	# Dalle : plaques de pierre, eau dans les joints.
	var slab := Ink.lumpy(Vector2(0, -10), 165.0, 52.0, 44, 0.05, 9.0)
	Ink.part(ci, xf, slab, {"clair": D.c(3, "roche").darkened(0.35), "ombre": D.c(3, "roche_ombre").darkened(0.3)}, 2.0, 0.6, 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k in 16:
		var a := rng.randf() * TAU
		var p := Vector2(cos(a) * rng.randf_range(40, 150), -10.0 + sin(a) * rng.randf_range(14, 46))
		var q := p + Vector2(rng.randf_range(-30, 30), rng.randf_range(-8, 8))
		Ink.brush(ci, xf, PackedVector2Array([p, p.lerp(q, 0.5) + Vector2(3, -2), q]), 2.4, D.c(3, "eau_clair") if rage == 0.0 else Art.bc("braise"))
	# Visage : affleure au fond, le menton sous la dalle.
	_face(ci, xf, Vector2(0, -44), t, pose, st, layer == "body")
	# En jeu (boss_socle.gd), les mains bougent : le boss les dessine lui-même (« hands » faux).
	if not o.get("hands", true):
		return
	# Mains : à plat (repos) ; poing levé + main ouverte (geste) ; deux poings levés (phase 5).
	match pose:
		0:
			_hand(ci, xf, Vector2(-112, 8), 0.0, -1.0, 0.0, false, st, t)
			_hand(ci, xf, Vector2(112, 10), 0.0, 1.0, 0.0, false, st, t)
		1:
			_hand(ci, xf, Vector2(-108, 6), 0.0, -1.0, 0.25, false, st, t)
			_hand(ci, xf, Vector2(104, 4), 0.0, 1.0, 1.0, true, st, t)
		_:
			_hand(ci, xf, Vector2(-112, 4), 0.0, -1.0, 1.15, true, st, t)
			_hand(ci, xf, Vector2(112, 4), 0.0, 1.0, 1.0, true, st, t)
			for k in 12:
				var p := Vector2(rng.randf_range(-150, 150), rng.randf_range(-170, -100))
				D.rock(ci, xf, p + Vector2(0, 3.0 * sin(t * 1.5 + k)), rng.randf_range(3, 8), rng.randf_range(3, 6), k, st, 1.2)
			Ink.sparks(ci, xf, Vector2(0, -60), Vector2(0, -1), 6, t, 1.8, 1.0)


## Visage de pierre : front en surplomb, orbites profondes, nez en coin, bouche-faille, mousse.
static func _face(ci: CanvasItem, xf: Transform2D, c: Vector2, t: float, pose: int, st: Dictionary, o_live_drips_off := false) -> void:
	var rage := 1.0 if pose == 2 else 0.0
	var head := PackedVector2Array([Vector2(-70, 34), Vector2(-76, 0), Vector2(-66, -40), Vector2(-40, -66), Vector2(0, -74), Vector2(42, -66), Vector2(70, -40), Vector2(78, 0), Vector2(72, 34)])
	var hx := Transform2D(0.0, c)
	Ink.part(ci, xf, hx * head, st, 3.0, 1.0, 0.5)
	# Facettes du crâne (arêtes claires).
	for f in [[Vector2(-60, -36), Vector2(-30, -58)], [Vector2(30, -60), Vector2(62, -34)], [Vector2(-10, -70), Vector2(-2, -50)]]:
		Ink.brush(ci, xf, hx * PackedVector2Array([f[0], f[1]]), 1.6, D.c(3, "roche_reflet"))
	# Arcades : deux blocs en surplomb.
	for s in [-1.0, 1.0]:
		var ridge := PackedVector2Array([Vector2(s * 8, -26), Vector2(s * 26, -36), Vector2(s * 54, -30), Vector2(s * 52, -20), Vector2(s * 12, -16)])
		Ink.part(ci, xf, hx * ridge, st, 2.0, 1.0, 0.0)
		var socket := Ink.lumpy(Vector2(s * 30, -10), 17.0, 9.0, 14, 0.15, 4.0, s)
		Ink.flat(ci, xf, hx * socket, D.c(3, "roche_ombre").darkened(0.5), 1.4)
		if pose == 0:
			Ink.brush(ci, xf, hx * PackedVector2Array([Vector2(s * 16, -10), Vector2(s * 30, -6), Vector2(s * 44, -10)]), 2.0, D.c(3, "roche_ombre").darkened(0.7))
		else:
			D.eye(ci, xf, hx * Vector2(s * 30, -9), 9.0, 0.7, 0.05 + 0.3 * rage)
	# Nez en coin.
	Ink.part(ci, xf, hx * PackedVector2Array([Vector2(0, -16), Vector2(10, 10), Vector2(2, 14), Vector2(-8, 10)]), st, 1.8, 1.0, 0.0)
	# Bouche : faille (fermée, puis béante sur l'eau noire, puis braise).
	var mo := [3.0, 10.0, 14.0][pose] as float
	var mouth := PackedVector2Array([Vector2(-34, 24), Vector2(-14, 24 - mo * 0.2), Vector2(8, 23), Vector2(34, 25), Vector2(20, 25 + mo), Vector2(-6, 26 + mo * 1.1), Vector2(-26, 25 + mo * 0.7)])
	Ink.flat(ci, xf, hx * mouth, D.c(3, "roche_ombre").darkened(0.7), 1.8)
	if pose >= 1:
		for k in 6:
			var x := -26.0 + k * 10.0
			D.rock(ci, xf, hx * Vector2(x, 26 + mo * 0.15), 3.5, 3.0, k, st, 1.0)
	if pose == 2:
		Ink.ember(ci, xf, hx * Ink.oval(Vector2(0, 28 + mo * 0.5), 14.0, mo * 0.35, 14), 0.0)
		for cr in [[Vector2(-8, -70), Vector2(-14, -40), Vector2(-4, -20)], [Vector2(44, -60), Vector2(30, -30), Vector2(42, 0), Vector2(30, 30)], [Vector2(-60, -20), Vector2(-44, 4), Vector2(-56, 30)]]:
			var pts := PackedVector2Array()
			for q: Vector2 in cr:
				pts.append(hx * q)
			D.crack(ci, xf, pts, 2.2, 1.0)
	# Mousse et lichen de la nappe sur le front, gouttes qui coulent.
	var moss := {"clair": D.c(3, "feuille"), "ombre": D.c(3, "feuille").darkened(0.5)}
	for k in 6:
		Ink.part(ci, xf, hx * Ink.lumpy(Vector2(-50 + k * 20.0, -58 + 10.0 * absf(k - 2.5) / 2.5 - 4.0 * (k % 2)), 9.0, 4.0, 12, 0.3, 4.0, k), moss, 1.0, 1.0, 0.0)
	if not o_live_drips_off:
		_drips(ci, xf, c, t)
	# Rive : le bas du visage s'enfonce dans la dalle (bourrelet de gravats).
	for k in 11:
		var x := -74.0 + k * 14.8
		D.rock(ci, xf, hx * Vector2(x, 34 + 3.0 * sin(k * 1.7)), 9.0, 6.0, k * 0.7, st, 1.6)


## Main de pierre : pos (poignet au sol), side (-1 gauche), lift (0 à plat → 1 levée haut), fist.
static func _hand(ci: CanvasItem, xf: Transform2D, pos: Vector2, _a: float, side: float, lift: float, fist: bool, st: Dictionary, t: float) -> void:
	# Mains agrandies (retour d'Antoine, 2/12) : chaque main est une menace à elle seule.
	xf = xf * Transform2D(0.0, Vector2(1.4, 1.4), 0.0, pos) * Transform2D(0.0, -pos)
	# Avant-bras qui sort du sol (vu seulement quand la main est levée).
	var wrist := pos + Vector2(-side * 8.0 * lift, -72.0 * lift)
	Ink.flat(ci, xf, Ink.lumpy(pos + Vector2(0, 4), 26.0, 9.0, 16, 0.2, 5.0), D.c(3, "tache"), 1.6)
	if lift > 0.05:
		var arm := PackedVector2Array([pos + Vector2(-24, 4), pos + Vector2(-26, -20 * lift), wrist + Vector2(-19, 0), wrist + Vector2(19, 0), pos + Vector2(25, -24 * lift), pos + Vector2(24, 4)])
		Ink.part(ci, xf, arm, st, 2.4, 1.0, 0.0)
		for k in 3:
			var y := lerpf(pos.y, wrist.y, 0.25 + k * 0.25)
			Ink.brush(ci, xf, PackedVector2Array([Vector2(pos.x - 14, y), Vector2(pos.x + 2, y + 3), Vector2(pos.x + 15, y - 1)]), 1.4, D.c(3, "roche_ombre"))
		# Gravats qui tombent du bras levé.
		for k in 4:
			var u := fposmod(t * 0.7 + k * 0.25, 1.0)
			D.rock(ci, xf, wrist.lerp(pos, u) + Vector2(side * (16.0 + 6.0 * k), 0), 2.6, 2.0, k, st, 0.8)
	if fist:
		var f := wrist + Vector2(0, -16)
		Ink.part(ci, xf, Ink.lumpy(f, 32.0, 25.0, 18, 0.12, 4.0, side), st, 2.6, 1.0, 0.5)
		for k in 4:
			var kx := -19.0 + k * 12.6
			D.rock(ci, xf, f + Vector2(kx, -19.0 + absf(k - 1.5) * 2.0), 7.5, 6.0, k * 0.8 + side, st, 1.6)
		D.rock(ci, xf, f + Vector2(-side * 22.0, 4.0), 7.0, 9.0, 0.4, st, 1.6)
		return
	# Main ouverte : paume, quatre doigts en segments, pouce.
	var palm_c := wrist + Vector2(0, -6.0 - 8.0 * lift)
	Ink.part(ci, xf, Ink.lumpy(palm_c, 30.0, 15.0 + 6.0 * lift, 16, 0.1, 4.0, side), st, 2.4, 1.0, 0.3)
	for k in 4:
		var a := -PI * 0.5 + side * (-0.55 + k * 0.42)
		var base := palm_c + Vector2(cos(a) * 24.0, sin(a) * 12.0)
		var d := Vector2(cos(a), sin(a) * (0.5 + 0.45 * lift))
		for j in 3:
			var q := base + d * (j * 11.0 + 5.0)
			D.rock(ci, xf, q, 7.4 - j * 1.1, 5.4 - j * 0.7, k + j * 0.5, st, 1.4)
	var thumb := palm_c + Vector2(side * -20.0, 4.0)
	D.rock(ci, xf, thumb + Vector2(side * -8.0, 0), 7.5, 5.6, 1.1, st, 1.4)
	D.rock(ci, xf, thumb + Vector2(side * -19.0, -2.0), 6.2, 5.0, 2.1, st, 1.4)


## Une main posée en jeu : poignet en « at » (repère de ci), échelle h comme draw ; side -1 gauche.
static func hand(ci: CanvasItem, at: Vector2, h: float, side: float, lift: float, fist: bool, rage: float, t: float) -> void:
	var xf := Ink.frame(at, h, false)
	_hand(ci, xf, Vector2.ZERO, 0.0, side, lift, fist, stone(rage), t)


## Gouttes qui coulent du front (c : centre du visage).
static func _drips(ci: CanvasItem, xf: Transform2D, c: Vector2, t: float) -> void:
	for k in 3:
		var x := -40.0 + k * 40.0
		var u := fposmod(t * 0.5 + k * 0.3, 1.0)
		ci.draw_circle(xf * (c + Vector2(x, -50 + u * 60.0)), 1.8 * xf.get_scale().x, Color(D.c(3, "eau_reflet"), 0.8 * (1.0 - u)))

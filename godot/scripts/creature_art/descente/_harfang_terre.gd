## Le Harfang terré (vraie forme du Harfang de cendre, gardien de l'étage II « Les galeries », planche D
## du jalon 15) : la chouette tombée dans la terre, trapue, les ailes brûlées jusqu'aux tiges. Elle couve
## dans son terrier, se dresse pour souffler un cône de cendre, et en phase 5 sa poitrine s'ouvre sur
## un foyer, une tempête de cendre tourne autour d'elle.
## Pose (o) : t, pose (0 repos, 1 geste, 2 phase 5), flip.
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")

const HEIGHT := 175.0


static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	var t: float = o.get("t", 0.0)
	var pose: int = o.get("pose", 0)
	var rage := 1.0 if pose == 2 else 0.0
	var xf := Ink.frame(feet, h, o.get("flip", false))
	var plume := D.pal(2, "plume")
	var cendre := D.c(2, "cendre")
	# Terrier : cratère d'argile, mottes (pas en vol : « terrier » faux).
	if o.get("terrier", true):
		Ink.ground_shadow(ci, xf, Vector2(4, 0), 62.0)
		Ink.part(ci, xf, Ink.lumpy(Vector2(0, 2), 70.0, 22.0, 30, 0.12, 9.0), D.pal(2, "argile"), 2.2, 1.0, 0.0)
		Ink.flat(ci, xf, Ink.lumpy(Vector2(0, 0), 52.0, 14.0, 26, 0.08, 7.0), D.c(2, "tache"))
		for k in 7:
			D.rock(ci, xf, Vector2(-64 + k * 21.0, 12.0 + 4.0 * sin(k * 2.0)), 6.0, 4.0, k * 0.9, D.pal(2, "argile"), 1.4)
	var rise := [0.0, 10.0, 16.0][pose] as float
	var bx := Transform2D(0.0, Vector2(0, -rise))
	# Ailes brûlées derrière le corps : tiges noires, lambeaux de plume, braise au bout.
	var open := [0.15, 0.85, 1.0][pose] as float
	for s in [-1.0, 1.0]:
		_wing(ci, xf, bx, s, open, t, rage)
	# Pattes : serres dans la terre.
	for s in [-1.0, 1.0]:
		for k in 3:
			var b := Vector2(s * 14.0, -6.0)
			Ink.brush(ci, xf, bx * PackedVector2Array([b, b + Vector2(s * (3.0 + k * 5.0) - 6.0, 10.0 + rise * 0.8), b + Vector2(s * (5.0 + k * 6.0) - 6.0, 14.0 + rise)]), 3.0, Ink.encre(), 1.0, 0.0)
	# Corps trapu (presque sans cou), plumes en écailles, cendre qui s'en détache.
	var body := Ink.lumpy(Vector2(0, -50), 34.0, 48.0, 44, 0.16, 19.0)
	Ink.part(ci, xf, bx * body, plume, 2.8)
	var bib := Ink.oval(Vector2(4, -42), 20.0, 32.0, 22)
	Ink.part(ci, xf, bx * bib, {"clair": cendre, "ombre": cendre.darkened(0.35), "reflet": Color.WHITE}, 0.0, 1.0, 0.4)
	for r in 6:
		for k in 4:
			var p := Vector2(-10 + k * 7.0 + (r % 2) * 3.5, -66 + r * 9.0)
			Ink.brush(ci, xf, bx * PackedVector2Array([p + Vector2(-3.5, -1), p + Vector2(0, 2.5), p + Vector2(3.5, -1)]), 1.1, D.c(2, "plume_ombre"))
	if pose == 2:
		# Foyer dans la poitrine : les plumes s'écartent sur la braise.
		var hearth := Ink.lumpy(Vector2(4, -44), 13.0, 16.0, 18, 0.25, 6.0)
		Ink.halo(ci, xf * (bx * Vector2(4, -44)), 26.0 * xf.get_scale().x, Art.bc("braise"), 0.8)
		Ink.ember(ci, xf, bx * hearth, 0.0)
		for k in 5:
			var a := -PI * 0.5 + (k - 2) * 0.5
			D.crack(ci, xf, bx * PackedVector2Array([Vector2(4, -44) + Vector2.from_angle(a) * 14.0, Vector2(4, -44) + Vector2.from_angle(a + 0.1) * 26.0]), 1.2, 1.0)
	# Tête : disque facial pâle, aigrettes roussies, deux grands yeux de braise, bec.
	var hx := bx * Transform2D(0.12 * open if pose == 1 else 0.0, Vector2(6.0 * open if pose == 1 else 0.0, -96))
	var head := Ink.lumpy(Vector2(0, 4), 33.0, 20.0, 34, 0.14, 13.0)
	Ink.part(ci, xf, hx * head, plume, 2.6)
	for s in [-1.0, 1.0]:
		var tuft := Ink.thorn(Vector2(s * 18.0, -14.0), -PI * 0.5 + s * 0.5, 16.0, 9.0, s * 0.2)
		Ink.part(ci, xf, hx * tuft, plume, 1.8)
		Ink.sparks(ci, xf, hx * Vector2(s * 24.0, -28.0), Vector2(0, -0.8), 2, t + s, 1.2, 0.8)
		var disc := Ink.oval(Vector2(s * 11.0, 1.0), 12.0, 11.0, 20)
		Ink.part(ci, xf, hx * disc, {"clair": cendre, "ombre": cendre.darkened(0.3)}, 1.2, 1.0, 0.0)
		var lid := 0.35 if pose == 0 else 1.0
		var e := Vector2(s * 11.0, 1.0)
		var eye := PackedVector2Array([e + Vector2(-s * 8.0, -2.0), e + Vector2(-s * 1.0, -5.5 * lid), e + Vector2(s * 8.0, -0.5), e + Vector2(0, 4.5 * lid)])
		Ink.ember(ci, xf, hx * eye, 0.05 + 0.1 * pose)
		# Arcade de plumes brûlées au-dessus de l'œil : regard dur.
		Ink.brush(ci, xf, hx * PackedVector2Array([e + Vector2(-s * 11.0, -13.0), e + Vector2(0, -8.5), e + Vector2(s * 10.0, -3.0)]), 2.6, D.c(2, "plume_ombre"), 0.0, 1.0)
	var beak_open := 6.0 if pose >= 1 else 0.0
	Ink.part(ci, xf, hx * PackedVector2Array([Vector2(-8, 4), Vector2(8, 4), Vector2(7, 14), Vector2(2, 26), Vector2(-3, 30), Vector2(-2, 24), Vector2(-6, 14)]), {"clair": Color("d9b56a"), "ombre": Color("7a5a2a")}, 1.8, 1.0, 0.0)
	if beak_open > 0.0:
		Ink.flat(ci, xf, hx * Ink.oval(Vector2(-1, 30 + beak_open * 0.4), 6.0, beak_open * 0.7, 12), Art.bc("ronge"))
		Ink.part(ci, xf, hx * PackedVector2Array([Vector2(-6, 30 + beak_open), Vector2(5, 30 + beak_open), Vector2(-1, 37 + beak_open)]), {"clair": Color("d9b56a"), "ombre": Color("7a5a2a")}, 1.2, 1.0, 0.0)
	# Souffle de cendre (geste) : un cône de flocons gris et de braises vers l'avant-bas.
	if pose >= 1:
		var mouth := hx * Vector2(0, 34 + beak_open)
		D.ash_flakes(ci, xf, mouth, Vector2(120, 50), 0.4, 90, t, 2.8, cendre, 1.0)
		Ink.sparks(ci, xf, mouth + Vector2(30, 12), Vector2(1, 0.3), 6, t, 1.6, 0.9)
	# Cendre qui tombe toujours de la bête ; tempête en phase 5.
	D.ash_flakes(ci, xf, bx * Vector2(-20, -60), Vector2(-10, 60), 0.5, 10, t, 1.6, cendre, 0.8)
	if pose == 2:
		for i in 3:
			var r := 80.0 + i * 22.0
			var pts := PackedVector2Array()
			for k in 30:
				var a := PI * 1.15 + k / 29.0 * PI * 1.5 + t * 0.3 + i
				pts.append(Vector2(cos(a) * r, -50.0 + sin(a) * r * 0.55))
			Ink.brush(ci, xf, pts, 3.0 - i * 0.6, Color(cendre, 0.45), 0.0, 0.0)
		D.ash_flakes(ci, xf, Vector2(-100, -120), Vector2(200, 60), 0.5, 60, t, 2.4, cendre, 0.9)


## Aile brûlée : tiges de plumes noircies en éventail, lambeaux gris entre elles, braise aux bouts.
static func _wing(ci: CanvasItem, xf: Transform2D, bx: Transform2D, s: float, open: float, t: float, rage: float) -> void:
	var sh := Vector2(s * 22.0, -70.0)
	var n := 6
	var tips := []
	for k in n:
		var u := k / float(n - 1)
		var a := lerpf(PI * 0.5 + 0.25, -PI * 0.15 - 0.55 * open, u)
		var l := lerpf(30.0, 46.0 + 50.0 * open, sin(PI * (0.3 + 0.6 * u)))
		var d := Vector2(cos(a) * s, -sin(a) * 0.9 - 0.25)
		if open < 0.3:
			d = Vector2(s * 0.45, 0.85).lerp(d, open * 2.0).normalized()
			l *= 0.8
		tips.append(sh + d * l)
	# Lambeaux de plumes (membrane grise déchirée) entre les tiges.
	for k in n - 1:
		var a: Vector2 = tips[k]
		var b: Vector2 = tips[k + 1]
		var mid := sh.lerp(a.lerp(b, 0.5), 0.72 - 0.18 * float(k % 2))
		var rag := PackedVector2Array([sh, sh.lerp(a, 0.8), mid, sh.lerp(b, 0.7)])
		Ink.part(ci, xf, bx * rag, {"clair": D.c(2, "plume"), "ombre": D.c(2, "plume_ombre")}, 1.4, 0.8, 0.0)
		Ink.brush(ci, xf, bx * PackedVector2Array([sh.lerp(a, 0.75), mid]), 1.6, Art.bc("braise").darkened(0.2 - 0.2 * rage), 0.0, 0.0)
	for k in n:
		var tip: Vector2 = tips[k]
		Ink.brush(ci, xf, bx * PackedVector2Array([sh, sh.lerp(tip, 0.5) + Vector2(0, -3), tip]), 3.4, Ink.encre(), 1.0, 0.0)
		Ink.brush(ci, xf, bx * PackedVector2Array([sh, sh.lerp(tip, 0.5) + Vector2(0, -3), tip]), 1.6, D.c(2, "plume_ombre").lightened(0.1), 1.0, 0.0)
		Ink.ember(ci, xf, bx * Ink.thorn(tip, (tip - sh).angle(), 6.0, 2.4), 0.0)
		if open > 0.5:
			Ink.sparks(ci, xf, bx * tip, Vector2(0, -0.7), 2, t + k, 1.1, 0.7)

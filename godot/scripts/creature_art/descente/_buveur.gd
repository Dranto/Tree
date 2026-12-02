## Le Buveur de nappe (vraie forme du Saule exsangue, gardien de l'étage III « La nappe », planche D du
## jalon 15) : le Saule descendu jusqu'à l'eau. Ses racines sont des tuyaux qui pompent la nappe (des
## gorgées remontent dedans), son tronc creux a un visage qui boit, ses branches pleurent de l'eau.
## Geste : il aspire (l'eau baisse, la berge mouillée se voit) et recrache en pluie par les branches ;
## phase 5 : tronc gonflé, veines d'eau qui luisent, cascades, marée haute autour de lui.
## Pose (o) : t, pose (0 repos, 1 geste, 2 phase 5), flip.
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")

const HEIGHT := 200.0


static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	var t: float = o.get("t", 0.0)
	var pose: int = o.get("pose", 0)
	var rage := 1.0 if pose == 2 else 0.0
	var xf := Ink.frame(feet, h, o.get("flip", false))
	var bois := D.pal(3, "bois")
	var refl := D.c(3, "eau_reflet")
	# En jeu (boss_buveur.gd), le corps est cuit (« layer » body) et ce qui bouge dessiné en direct
	# (« live ») ; la mare est dessinée par le boss sous le corps (« pool » faux), au niveau de la marée.
	var layer: String = o.get("layer", "")
	var body := layer != "live"
	var live := layer != "body"
	if body and o.get("pool", true):
		# Mare : niveau qui baisse pendant le geste (berge mouillée), déborde en phase 5.
		pool(ci, xf, [1.0, 0.72, 1.25][pose] as float, t, pose == 1)
	if live and pose == 1:
		# Tourbillon d'aspiration autour du pied.
		for k in 3:
			var pts := PackedVector2Array()
			for i in 24:
				var a := i / 23.0 * PI * 1.6 + k * 2.1 + t
				var r := 60.0 - i * 1.6 - k * 6.0
				pts.append(Vector2(cos(a) * r, 4.0 + sin(a) * r * 0.3))
			Ink.brush(ci, xf, pts, 2.0, Color(refl, 0.6))
	# Racines-tuyaux : sortent de l'eau, s'arquent, replongent ; gorgées qui remontent vers le tronc.
	# Pied de saule : beaucoup de racines basses, à peine arquées, en éventail tout autour du tronc.
	for i in 13:
		var ang := PI * (-0.12 + 1.24 * i / 12.0) + 0.05 * sin(i * 2.3)
		var reach := 92.0 + 26.0 * float(i % 3) + 10.0 * sin(i * 1.7)
		var tip := Vector2(cos(ang) * reach, sin(ang) * reach * 0.34 + 8.0)
		var base := Vector2(cos(ang) * 30.0, sin(ang) * 8.0 - 2.0)
		_root(ci, xf, tip, base, -8.0 - 5.0 * float(i % 3), 4.6 - 0.6 * float(i % 3), bois, t + i * 0.37, pose, i, body, live)
	if body:
		_trunk(ci, xf, pose, rage, bois)
	# Visage : creux du tronc, deux yeux de braise noyés (en direct : ils suivent les temps).
	var fy := -48.0
	if live:
		D.eye(ci, xf, Vector2(-9, fy), 3.6, 0.6 if pose == 0 else 1.0, 0.3 + 0.4 * pose + 0.3 * float(o.get("glow", 0.0)))
		D.eye(ci, xf, Vector2(10, fy - 2), 4.0, 0.6 if pose == 0 else 1.0, 0.3 + 0.4 * pose + 0.3 * float(o.get("glow", 0.0)))
	var crown := Vector2(0, -96)
	if body:
		_crown(ci, xf, crown, t, pose)
	if live and pose >= 1:
		# Pluie recrachée par les bouts des branches.
		for k in 6:
			var a := -PI * 0.5 + (k - 2.5) * 0.5
			D.jet(ci, xf, crown + Vector2(cos(a) * 70.0, sin(a) * 40.0), a, 50.0 + 10.0 * (k % 2), 1.8, t + k * 0.2, 3, 0.9)
	if live and pose == 2:
		D.ripples(ci, xf, Vector2(0, -2), 30.0, 3, t * 2.0, Color.WHITE)
	if live and rage > 0.0:
		Ink.sparks(ci, xf, Vector2(0, fy), Vector2(0, -1), 4, t, 1.4, 0.8)


## Mare au pied du tronc, à « lvl » de sa taille (1 : pleine) ; dry : la berge mouillée se voit.
static func pool(ci: CanvasItem, xf: Transform2D, lvl: float, t: float, dry := false) -> void:
	Ink.flat(ci, xf, Ink.lumpy(Vector2(0, 4), 120.0, 36.0, 40, 0.06, 9.0), D.c(3, "sol_clair").lightened(0.08), 2.0)
	if dry:
		Ink.flat(ci, xf, Ink.lumpy(Vector2(0, 4), 112.0, 33.0, 40, 0.06, 9.0), D.c(3, "tache"))
	if lvl > 0.05:
		Ink.flat(ci, xf, Ink.lumpy(Vector2(0, 4), 110.0 * lvl, 32.0 * lvl, 40, 0.05, 7.0), D.c(3, "eau"))
		Ink.flat(ci, xf, Ink.lumpy(Vector2(-14, 0), 80.0 * lvl, 20.0 * lvl, 32, 0.05, 6.0), Color(D.c(3, "eau_clair"), 0.55))
		D.ripples(ci, xf, Vector2(0, 2), 70.0 * lvl, 3, t, D.c(3, "eau_reflet"))


static func _trunk(ci: CanvasItem, xf: Transform2D, pose: int, rage: float, bois: Dictionary) -> void:
	var refl := D.c(3, "eau_reflet")
	# Tronc creux, noueux, gonflé en phase 5 ; visage qui boit.
	var sw := 1.0 + 0.22 * rage + 0.06 * (1 if pose == 1 else 0)
	var trunk := PackedVector2Array()
	for i in 11:
		var u := i / 10.0
		trunk.append(Vector2(-(lerpf(40.0, 15.0, pow(u, 0.55)) + 4.0 * sin(u * 9.0)) * sw - 6.0 * u, -u * 92.0))
	for i in range(10, -1, -1):
		var u := i / 10.0
		trunk.append(Vector2((lerpf(42.0, 16.0, pow(u, 0.55)) + 4.0 * sin(u * 8.0 + 1.0)) * sw + 2.0 * u, -u * 92.0))
	Ink.part(ci, xf, trunk, bois, 2.8)
	for k in 6:
		var x := -20.0 + k * 8.0
		Ink.brush(ci, xf, PackedVector2Array([Vector2(x * 1.4 * sw, -4), Vector2((x + 3.0 * sin(k)) * sw, -40), Vector2(x * 0.45, -88)]), 1.2, D.c(3, "bois_ombre"))
	if rage > 0.0 or pose == 1:
		# Veines d'eau qui luisent sous l'écorce (montée de la sève-eau).
		for k in 4:
			var x := -14.0 + k * 9.0
			var pts := PackedVector2Array([Vector2(x * sw, -6), Vector2((x - 4) * sw, -36), Vector2((x + 3) * sw, -70), Vector2(x * 0.6, -98)])
			if not Ink.mono:
				Ink.brush(ci, xf, pts, 5.0, Color(D.c(3, "veine"), 0.25 + 0.2 * rage))
			Ink.brush(ci, xf, pts, 1.8, D.c(3, "veine").lerp(Color.WHITE, 0.3 * rage))
	# Visage : creux du tronc (les yeux de braise sont en direct), bouche qui boit (tire l'eau en filets).
	var fy := -48.0
	Ink.flat(ci, xf, Ink.lumpy(Vector2(-9, fy), 8.0, 6.0, 12, 0.2, 4.0), D.c(3, "tache"), 1.6)
	Ink.flat(ci, xf, Ink.lumpy(Vector2(10, fy - 2), 9.0, 6.5, 12, 0.2, 4.0, 1.0), D.c(3, "tache"), 1.6)
	var mo := [4.0, 10.0, 12.0][pose] as float
	Ink.flat(ci, xf, Ink.lumpy(Vector2(1, fy + 20), 11.0, mo * 0.6, 16, 0.15, 5.0), D.c(3, "tache").darkened(0.5), 1.6)
	if pose == 1:
		for k in 3:
			var pts := PackedVector2Array([Vector2(-30 + k * 30, 0), Vector2(-14 + k * 14, -24), Vector2(1, fy + 22)])
			Ink.brush(ci, xf, pts, 2.4, Color(refl, 0.75))
	elif pose == 2:
		# Cascade de la bouche.
		for k in 4:
			var x := -6.0 + k * 4.0
			Ink.brush(ci, xf, PackedVector2Array([Vector2(x, fy + 22), Vector2(x + 2, fy + 50), Vector2(x - 1, -2)]), 3.0, Color(refl, 0.8), 1.0, 0.0)


## Cime : bouquet de branches qui retombent en longues chevelures de feuilles.
static func _crown(ci: CanvasItem, xf: Transform2D, crown: Vector2, t: float, pose: int) -> void:
	# Branches maîtresses, puis la masse de la cime (feuillage sombre), puis les chevelures devant.
	for k in 7:
		var a := -PI * 0.5 + (k - 3) * 0.42
		var b := crown + Vector2(cos(a) * 62.0, sin(a) * 34.0)
		Ink.brush(ci, xf, PackedVector2Array([crown + Vector2(0, 10), crown.lerp(b, 0.5) + Vector2(0, -10), b]), 6.0, D.c(3, "bois_ombre"), 1.0, 0.0)
	var mass := Ink.lumpy(crown + Vector2(0, -22), 72.0, 40.0, 48, 0.22, 19.0)
	Ink.part(ci, xf, mass, {"clair": D.c(3, "feuille").darkened(0.42), "ombre": D.c(3, "feuille").darkened(0.68), "reflet": D.c(3, "feuille").darkened(0.1)}, 2.4, 0.7, 0.4)
	for k in 9:
		var q := crown + Vector2(-56.0 + k * 14.0, -34.0 + 14.0 * absf(k - 4) / 4.0 + 5.0 * sin(k * 1.9))
		Ink.flat(ci, xf, Ink.lumpy(q, 12.0, 7.0, 14, 0.25, 5.0, k), D.c(3, "feuille").darkened(0.3))
	for k in 15:
		var u := k / 14.0
		var b := crown + Vector2(lerpf(-70.0, 70.0, u), -4.0 - 16.0 * sin(PI * u) + 4.0 * sin(k * 2.3))
		var l := 60.0 + 34.0 * absf(u - 0.5) * 2.0 - 12.0 * float(k % 3)
		_weep(ci, xf, b, (u - 0.5) * 20.0, l, t + k * 0.4, pose, k)


## Racine-tuyau de a (dans l'eau, loin) à b (pied du tronc), arquée vers apex ; gorgées qui remontent.
static func _root(ci: CanvasItem, xf: Transform2D, a: Vector2, b: Vector2, apex: float, w: float, bois: Dictionary, t: float, pose: int, i: int, body := true, live := true) -> void:
	var pts := PackedVector2Array()
	for k in 11:
		var u := k / 10.0
		pts.append(a.lerp(b, u) + Vector2(0, apex * sin(PI * u)))
	if body:
		Ink.brush(ci, xf, pts, w * 2.0 + 2.4, Ink.encre(), 0.9, 1.0)
		Ink.brush(ci, xf, pts, w * 2.0, bois["clair"], 0.9, 1.0)
		Ink.brush(ci, xf, pts, w * 0.7, Color(bois["reflet"], 0.6), 0.5, 0.5)
	if not live:
		return
	# Gorgées : bosses le long du tuyau (une au repos, plusieurs au geste).
	var n := 1 if pose == 0 else 3
	for g in n:
		var u := fposmod(t * 0.45 + g / float(n) + i * 0.13, 1.0)
		var k := int(u * 9.0)
		var p := pts[k].lerp(pts[k + 1], u * 9.0 - k)
		Ink.part(ci, xf, Ink.oval(p, w * 1.5, w * 1.3, 14), bois, 1.6, 1.0, 0.8)
		if pose >= 1:
			Ink.flat(ci, xf, Ink.oval(p + Vector2(-1, -1), w * 0.6, w * 0.45, 10), Color(D.c(3, "veine"), 0.7))
	# Bouche de la racine dans l'eau : ondes.
	D.ripples(ci, xf, a + Vector2(0, 2), 12.0, 2, t, D.c(3, "eau_reflet"))


## Chevelure de saule : un fil qui retombe, des feuilles en amande le long.
static func _weep(ci: CanvasItem, xf: Transform2D, b: Vector2, dx: float, l: float, t: float, pose: int, k: int) -> void:
	var pts := PackedVector2Array()
	for i in 9:
		var u := i / 8.0
		pts.append(b + Vector2(dx * u + 6.0 * sin(t * 1.3 + u * 3.0) * u, -10.0 * sin(PI * u * 0.5) + l * u * u))
	Ink.brush(ci, xf, pts, 1.6, D.c(3, "bois_ombre"))
	var leaf := {"clair": D.c(3, "feuille"), "ombre": D.c(3, "feuille").darkened(0.45), "reflet": Color("e9f6d6")}
	for i in range(2, 9):
		var p := pts[i]
		var s := -1.0 if (i + k) % 2 == 0 else 1.0
		Ink.part(ci, xf, Ink.leaf(p, PI * 0.5 + s * 0.6, 9.0, 3.6, 0.05 * s), leaf, 0.9, 1.0, 0.0)
	if pose >= 1 and k % 2 == 0:
		ci.draw_circle(xf * (pts[8] + Vector2(0, 6)), 1.8 * xf.get_scale().x, Color(D.c(3, "eau_reflet"), 0.8))

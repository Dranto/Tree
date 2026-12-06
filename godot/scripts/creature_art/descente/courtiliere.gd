## Courtilière aveugle (étage I, l'humus), « Bestiaire d'herbier » : une courtilière (taupe-grillon) qui vit
## dans le noir de l'humus depuis si longtemps qu'elle en a perdu la couleur et les yeux : chair pâle de
## cave, deux pelles énormes pour fouir, un corselet de velours brun fendu par la braise, des fils de
## mycélium accrochés au dos. Là où étaient ses yeux, deux taies de lait. Un Flétri né de la loi de la nuit
## (enemy_behaviors/lucifuge.gd) : on ne la voit qu'à la lumière.
## Sous terre (pose « under ») : un sillon de terre qui ondule. Elle s'enterre ou remonte (« digging » de
## 0, dehors, à 1, dessous). Éblouie (état « ebloui ») : les pelles repliées devant la tête, elle tremble.
## Annonce : elle se ramasse, pelles levées ; charge : tendue en avant, pelles devant ; frappe : les pelles
## retombent.
##
## Pose : t, walk, moving, k, state, charge, strike, hit, look ; under (0/1), digging (0 → 1).
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const R = preload("res://scripts/creature_art/racine/outils.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")

## 100 unités en px du jeu : une bête basse et longue (~25 px de haut, ~60 de long, comme une Mandragore).
const HEIGHT := 50.0
## Collier d'élite (moteur) : sur le corselet.
const NECK := Vector2(4, -38)
## Le regard ne change rien (elle est aveugle) : un seul regard cuit.
const LOOKS := false
## Poses propres du comportement « lucifuge » (contrat moteur) : sous terre, l'entrée ou la sortie en 4
## images, éblouie en boucle.
const CUSTOM := {"under": 1, "digging": 4, "state:ebloui": 4}


static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	var p := R.read(o)
	Ink.flash = p["hit"]
	var base := Ink.frame(feet, h, p["flip"])
	var under: float = o.get("under", 0.0)
	var dig: float = o.get("digging", 0.0)
	# À la cuisson, les clés déclarées avant valent 1 pendant les suivantes (contrat moteur) : l'état
	# « ebloui » passe avant « digging », qui passe avant « under ».
	if p["state"] != "ebloui":
		if dig > 0.0:
			_digging(ci, base, p, dig)
			return
		if under > 0.0:
			_furrow(ci, base, p["t"], maxf(p["mv"], 0.6), 1.0)
			return
	Ink.ground_shadow(ci, base, Vector2(-6, 0), 52.0)
	_body(ci, base, p)


## Palettes : chair de cave (corps), velours (corselet, pelles), aile repliée.
static func pal(nom: String) -> Dictionary:
	var hu := "humus"
	match nom:
		"velours":
			var c := Art.etc(hu, "racine").lerp(Art.etc(hu, "chapeau_ombre"), 0.25)
			return {"clair": c.lightened(0.12), "ombre": Art.etc(hu, "racine_ombre"), "reflet": Art.etc(hu, "racine_reflet")}
		"aile":
			return {"clair": Art.etc(hu, "chair_ombre").darkened(0.2), "ombre": Art.etc(hu, "chair_ombre").darkened(0.5), "reflet": Art.etc(hu, "chair")}
	var c := Art.etc(hu, "chair").lerp(Art.etc(hu, "chair_ombre"), 0.22)
	return {"clair": c, "ombre": Art.etc(hu, "chair_ombre").darkened(0.1), "reflet": D.c(1, "chair_reflet")}


## Le corps debout (repère base : pieds en 0, tournée vers la droite).
static func _body(ci: CanvasItem, base: Transform2D, p: Dictionary) -> void:
	var t: float = p["t"]
	var walk: float = p["walk"]
	var mv: float = p["mv"]
	var hit: float = p["hit"]
	var k: float = p["k"] if p["state"] == "windup" else 0.0
	var charge := 1.0 if p["state"] == "charge" else 0.0
	var dazzled := 1.0 if p["state"] == "ebloui" else 0.0
	var recover := 1.0 if p["state"] == "recover" else 0.0
	var strike: float = p["strike"]
	var slam := 0.0 if strike < 0.0 else clampf(1.0 - strike, 0.0, 1.0)
	# Elle se ramasse à l'annonce (recul, avant levé), se tend à la charge, tremble éblouie.
	var shiver := sin(t * 55.0) * 1.2 * dazzled
	var bob := -absf(sin(walk)) * 1.6 * mv + sin(t * TAU / 2.4) * 0.6
	var lean := -0.16 * k + 0.1 * charge - 0.08 * dazzled + 0.05 * hit
	var sq := Vector2(1.0 - 0.08 * k + 0.12 * charge + 0.06 * hit, 1.0 + 0.06 * k - 0.08 * charge - 0.08 * hit)
	var xf := base * Transform2D(lean, sq, 0.0, Vector2(-8.0 * k + 10.0 * charge + shiver, bob))
	var chair := pal("chair")
	var vel := pal("velours")
	var far_leg: Color = chair["ombre"].darkened(0.25)
	# Pattes du fond (milieu et arrière), fines, qui battent.
	var sw := sin(walk) * 7.0 * mv
	R.leg(ci, xf, xf * Vector2(-8, -16), Vector2(-14 - sw, 0), far_leg, 0.75)
	R.leg(ci, xf, xf * Vector2(-30, -14), Vector2(-50 + sw, 0), far_leg, 0.8)
	# Pelle du fond.
	var dig_a := sin(walk * 2.0) * 0.5 * mv
	var raise := 1.1 * k + 1.5 * dazzled - 0.4 * charge - 0.9 * slam
	_shovel(ci, xf, Vector2(26, -22), 0.35 - raise * 0.8 - dig_a, vel, 0.85, true)
	# Cerques (deux pointes au bout du ventre) et ventre mou, annelé.
	for q: Vector2 in [Vector2(-66, -22), Vector2(-64, -14)]:
		Ink.brush(ci, xf, PackedVector2Array([Vector2(-56, -20), q + Vector2(-6, sin(t * 3.0 + q.y) * 1.5)]), 2.4, chair["ombre"], 0.8, 0.0)
	var belly := Ink.lumpy(Vector2(-32, -24), 28.0, 15.0 + 1.5 * sin(t * TAU / 2.4), 22, 0.05, 6.0)
	Ink.part(ci, xf, belly, chair, 2.4, 1.0, 0.6)
	for i in 5:
		var x := -50.0 + i * 8.0
		Ink.brush(ci, xf, PackedVector2Array([Vector2(x, -36 + absf(x + 32) * 0.12), Vector2(x - 2.0, -24), Vector2(x, -12)]), 1.1, chair["ombre"].darkened(0.1), 0.5, 0.5)
	# Ailes repliées, courtes, sur le ventre ; brûlées au bout.
	var wing := PackedVector2Array([Vector2(-6, -40), Vector2(-24, -42), Vector2(-46, -36), Vector2(-50, -30), Vector2(-30, -31), Vector2(-8, -32)])
	Ink.part(ci, xf, wing, pal("aile"), 1.6, 1.0, 0.5)
	for v: float in [-36.0, -33.0]:
		Ink.brush(ci, xf, PackedVector2Array([Vector2(-8, v - 2.0), Vector2(-28, v - 3.0), Vector2(-44, v + 1.0)]), 0.8, Art.etc("humus", "chair_ombre").darkened(0.45))
	Ink.flat(ci, xf, Ink.lumpy(Vector2(-47, -33), 4.0, 3.0, 10, 0.3, 4.0), Art.bc("ronge"))
	if not Ink.mono:
		Ink.brush(ci, xf, PackedVector2Array([Vector2(-50, -30), Vector2(-46, -36)]), 1.0, Art.bc("braise").darkened(0.15))
	# Fils de mycélium accrochés au dos, qui traînent.
	if not Ink.mono:
		var fil := Color(Art.etc("humus", "fil"), 0.75)
		D.hypha(ci, xf, Vector2(-20, -40), Vector2(-48, -46 + sin(t * 2.0) * 2.0), 0.9, fil, 3.0, 0.4)
		D.hypha(ci, xf, Vector2(-2, -46), Vector2(-30, -54 + sin(t * 2.3 + 1.0) * 2.0), 0.8, fil, 2.5, 1.7)
	# Corselet : un casque de velours bombé, fendu de braise.
	var shield := PackedVector2Array([Vector2(-10, -24), Vector2(-12, -38), Vector2(-4, -48), Vector2(10, -50), Vector2(22, -44), Vector2(25, -32), Vector2(18, -22), Vector2(4, -19)])
	Ink.part(ci, xf, shield, vel, 2.4, 1.0, 1.0)
	Ink.brush(ci, xf, PackedVector2Array([Vector2(-6, -44), Vector2(8, -47), Vector2(18, -42)]), 1.2, vel["reflet"], 0.6, 0.6)
	# Fente de braise en biais, qui se ramifie (là où la Flétrissure a crevé le velours).
	var crack := PackedVector2Array([Vector2(-6, -44), Vector2(2, -40), Vector2(6, -33), Vector2(14, -30)])
	Ink.brush(ci, xf, crack, 3.4, Ink.encre())
	Ink.brush(ci, xf, PackedVector2Array([Vector2(2, -40), Vector2(8, -45)]), 2.4, Ink.encre())
	if not Ink.mono:
		var glow := 0.3 + 0.6 * maxf(k, charge)
		Ink.brush(ci, xf, crack, 1.5, Art.bc("braise").lerp(Art.bc("braise_coeur"), glow * 0.5), 0.4, 0.4)
		Ink.brush(ci, xf, PackedVector2Array([Vector2(2, -40), Vector2(7.5, -44.5)]), 1.0, Art.bc("braise"), 0.0, 0.6)
		Ink.halo(ci, xf * Vector2(4, -37), 6.0 * xf.get_scale().abs().x, Art.bc("braise"), glow)
	# Patte du milieu, devant.
	R.leg(ci, xf, xf * Vector2(-4, -18), Vector2(4 + sw, 0), chair["ombre"], 0.8)
	# Tête : petite, ronde, sans yeux ; deux taies de lait ; antennes courtes qui tâtent ; pièces de la bouche.
	var head := Ink.lumpy(Vector2(31, -32), 9.5, 8.5, 16, 0.05, 4.0)
	Ink.part(ci, xf, head, chair, 2.2, 1.0, 0.8)
	var milk := Art.etc("humus", "chair").lerp(Color.WHITE, 0.4)
	Ink.flat(ci, xf, Ink.oval(Vector2(33, -35.5), 2.6, 1.4, 12, -0.35), milk, 0.6)
	for j in 2:
		var a := -0.5 - j * 0.45 + 0.25 * sin(t * (4.0 + j) + j) - 0.3 * dazzled
		var b0 := Vector2(37, -38 + j * 2.0)
		Ink.brush(ci, xf, PackedVector2Array([b0, b0 + Vector2.from_angle(a) * 9.0, b0 + Vector2.from_angle(a + 0.35) * 17.0]), 1.2, chair["ombre"].darkened(0.2), 1.0, 0.0)
	var jaw := 0.25 * maxf(k, slam)
	Ink.brush(ci, xf, PackedVector2Array([Vector2(37, -28), Vector2(42, -26 + 3.0 * jaw), Vector2(40, -23)]), 1.6, vel["ombre"])
	Ink.brush(ci, xf, PackedVector2Array([Vector2(36, -27), Vector2(40, -22 - 3.0 * jaw)]), 1.3, vel["ombre"])
	# Pelle de devant : la grande, qui fouit en marchant.
	_shovel(ci, xf, Vector2(22, -22), 0.55 - raise - dig_a * 1.2, vel, 1.0, false)
	if recover > 0.0:
		R.dazed(ci, xf, Vector2(10, -60), t, 14.0, 0.8)
	if dazzled > 0.0 and not Ink.mono:
		Ink.halo(ci, xf * Vector2(30, -36), 14.0 * xf.get_scale().abs().x, Art.etc("humus", "lueur"), 0.8 + 0.3 * sin(t * 9.0))


## Pelle de fouisseuse : bras court et large (de l'épaule sh, angle a), main plate en râteau de quatre dents.
static func _shovel(ci: CanvasItem, xf: Transform2D, sh: Vector2, a: float, pal_: Dictionary, s: float, back: bool) -> void:
	var d := Vector2.from_angle(a)
	var n := d.orthogonal()
	var el := sh + d * 11.0 * s
	var arm := PackedVector2Array([sh - n * 4.5 * s, el - n * 4.0 * s, el + n * 4.0 * s, sh + n * 4.5 * s])
	var pp := pal_ if not back else {"clair": pal_["ombre"], "ombre": pal_["ombre"].darkened(0.3), "reflet": pal_["clair"]}
	Ink.part(ci, xf, arm, pp, 1.8, 1.0, 0.4)
	var hand_d := Vector2.from_angle(a + 0.5)
	var hn := hand_d.orthogonal()
	var palm := PackedVector2Array([el - hn * 4.5 * s, el + hand_d * 8.0 * s - hn * 6.5 * s, el + hand_d * 9.5 * s + hn * 5.0 * s, el + hn * 4.0 * s])
	Ink.part(ci, xf, palm, pp, 1.8, 1.0, 0.6)
	for i in 4:
		var u := float(i) / 3.0
		var root := (el + hand_d * 8.0 * s - hn * 6.5 * s).lerp(el + hand_d * 9.5 * s + hn * 5.0 * s, u)
		Ink.part(ci, xf, Ink.thorn(root, a + 0.5 + (u - 0.5) * 0.5, 5.5 * s, 2.6 * s, 0.2), pp, 1.0, 1.0, 0.3)


static func _soil() -> Dictionary:
	var c := Art.etc("humus", "terreau").lerp(Art.etc("humus", "sol"), 0.5)
	return {"clair": c.lightened(0.14), "ombre": c.darkened(0.25), "reflet": Art.etc("humus", "feuille_2")}


## Sous terre : un sillon de terre qui ondule (mottes qui se soulèvent et retombent derrière), k : force.
static func _furrow(ci: CanvasItem, base: Transform2D, t: float, mv: float, k: float) -> void:
	var soil := _soil()
	Ink.ground_shadow(ci, base, Vector2(-10, 0), 38.0)
	for i in 5:
		var x := 14.0 - i * 14.0
		var lift := 0.55 + 0.45 * sin(t * 9.0 * mv - i * 1.1)
		var q := Vector2(x, -3.0 - 4.0 * lift * k)
		Ink.part(ci, base, Ink.lumpy(q, 11.0 - i * 1.2, (6.0 + 3.0 * lift) * k, 14, 0.25, 5.0, i), soil, 1.6, 1.0, 0.3)
	# Le bout des pelles qui affleure à l'avant du sillon.
	var d := 0.5 + 0.5 * sin(t * 12.0 * mv)
	for j in 2:
		var root := Vector2(24 + j * 4.0, -4.0)
		Ink.part(ci, base, Ink.thorn(root, -1.2 - 0.4 * d + j * 0.3, 7.0, 2.6, 0.2), pal("velours"), 1.0, 1.0, 0.3)


## S'enterre (dig 0 → 1) ou remonte (1 → 0) : la tête plonge la première dans une butte, la lèvre de terre
## cache ce qui est déjà dessous.
static func _digging(ci: CanvasItem, base: Transform2D, p: Dictionary, dig: float) -> void:
	var t: float = p["t"]
	var soil := _soil()
	Ink.ground_shadow(ci, base, Vector2(-4, 0), 48.0 - 10.0 * dig)
	Ink.flat(ci, base, Ink.lumpy(Vector2(16, -2), 26.0, 8.0, 20, 0.2, 6.0), soil["ombre"].darkened(0.3))
	var sink := Transform2D(0.5 * dig, Vector2(1.0, 1.0 - 0.35 * dig), 0.0, Vector2(18.0 * dig, 26.0 * dig))
	var q := p.duplicate()
	q["state"] = ""
	q["walk"] = t * 9.0
	q["mv"] = 1.0
	_body(ci, base * sink, q)
	# Lèvre de terre devant, mottes projetées en arrière.
	var lip := Ink.lumpy(Vector2(20, -4), 28.0 * (0.6 + 0.4 * dig), 9.0 * (0.5 + 0.5 * dig), 22, 0.22, 7.0, 0.4)
	for i in lip.size():
		lip[i].y = minf(lip[i].y, -1.0)
	Ink.part(ci, base, lip, soil, 2.0, 1.0, 0.3)
	for i in 4:
		var u := fposmod(t * 2.5 + i * 0.25, 1.0)
		var m := Vector2(10.0 - u * 40.0, -10.0 - sin(u * PI) * 22.0)
		Ink.part(ci, base, Ink.lumpy(m, 3.0, 2.4, 8, 0.3, 3.0, i), soil, 1.0, 1.0, 0.0)

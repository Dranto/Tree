## Faune de Racine (tâche F) : le pic, l'écureuil, la luciole des sous-bois, et le bousier (trouvailles R4) qui
## roule une boule de cendre que la mousse gagne sur la terre ravivée. Petite vie de la forêt ravivée, bruns
## de la région, crête rouge, vert sève. Contrat : creature_art/vie/outils.gd.
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const V = preload("res://scripts/creature_art/vie/outils.gd")

const FORMES := {
	"pic": {"h": 41.0, "poses": {"repos": 2, "vol": 4}},
	"ecureuil": {"h": 41.0, "poses": {"repos": 2, "marche": 4}},
	"luciole": {"h": 37.0, "poses": {"vol": 4}},
	"bousier": {"h": 34.0, "poses": {"repos": 2, "marche": 4}},
}


static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	var xf := Ink.frame(feet, h, false)
	match o.get("sp", ""):
		"pic":
			V.bird(ci, xf, o, {"back": {"clair": Color("3a3a3e"), "ombre": Color("1a1a1e"), "reflet": Color("7a7a82")}, "belly": {"clair": Color("e8dcc4"), "ombre": Color("a8987a"), "reflet": Color.WHITE},
				"wing": {"clair": Color("46464c"), "ombre": Color("1e1e22"), "reflet": Color("fff6e0")}, "mark": Color("d9432e"), "len": 14.0, "beak": Color("6a6a70"), "beak_len": 7.0})
		"ecureuil": _ecureuil(ci, xf, o)
		"bousier": _bousier(ci, xf, o)
		"luciole":
			V.firefly(ci, xf, sin(o.get("walk", 0.0)), V.pal("racine", 0.6), Color("ffd890"))


## Écureuil roux : queue en panache dressée, joues claires, oreilles à pinceaux, une noisette entre les pattes.
static func _ecureuil(ci: CanvasItem, xf: Transform2D, o: Dictionary) -> void:
	var t: float = o.get("t", 0.0)
	var walk: float = o.get("walk", 0.0)
	var mv: float = o.get("moving", 0.0)
	var br := V.breath(t)
	Ink.ground_shadow(ci, xf, Vector2(0, 0), 24.0)
	var fur := {"clair": Color("c4683a"), "ombre": Color("78341c"), "reflet": Color("eca070")}
	var far := V.tint(fur, Color.BLACK, 0.25)
	var bound := absf(sin(walk)) * 7.0 * mv
	var x2 := Transform2D(0.0, Vector2(0, -bound)) * xf
	var ext := sin(walk) * mv
	# Queue en panache qui monte derrière le dos.
	var tail := PackedVector2Array()
	var tail_l := PackedVector2Array()
	for i in 14:
		var u := i / 13.0
		var c := Vector2(-18.0 - 12.0 * sin(u * 2.4) + 3.0 * ext, -22.0 - 56.0 * u)
		var w := 7.0 + 9.0 * sin(PI * minf(u * 1.15, 1.0)) + br * 0.6
		tail.append(c + Vector2(-w * 0.6, 0))
		tail_l.append(c + Vector2(w * 0.6 + 2.0, 0))
	tail_l.reverse()
	tail.append_array(tail_l)
	V.part(ci, x2, tail, far, 1.8, 1.0, 0.6)
	V.stroke(ci, x2, PackedVector2Array([Vector2(-22, -30), Vector2(-27, -50), Vector2(-24, -70)]), 1.0, fur["reflet"], false)
	V.limb(ci, xf, Vector2(-8, -16), Vector2(-16 - 6 * ext, -7), Vector2(-20 - 9 * ext, 0), 3.4, far["clair"])
	V.part(ci, x2, Ink.oval(Vector2(-2, -28), 14.0, 17.0 + 0.7 * br, 22, 0.2), fur, 2.0, 1.0, 0.8)
	V.part(ci, x2, Ink.oval(Vector2(6, -24), 8.0, 11.0, 16, 0.2), V.cream(), 0.0, 1.0, 0.3)
	# Tête ronde, oreilles à pinceaux, œil, museau, noisette.
	V.part(ci, x2, PackedVector2Array([Vector2(8, -46), Vector2(8, -58), Vector2(13, -49)]), far, 1.1, 1.0, 0.4)
	V.part(ci, x2, PackedVector2Array([Vector2(15, -46), Vector2(17, -58), Vector2(21, -47)]), fur, 1.1, 1.0, 0.5)
	V.part(ci, x2, Ink.oval(Vector2(15, -40), 10.0, 9.0, 16), fur, 1.7, 1.0, 0.8)
	V.part(ci, x2, Ink.oval(Vector2(21, -37), 6.0, 5.0, 12), V.cream(), 1.0, 1.0, 0.3)
	V.blob(ci, x2, Vector2(26, -39), 1.8, 1.6, {"clair": Color("3a2a2a"), "ombre": Color("1a1010"), "reflet": Color("7a6a6a")}, 0.0, 0.0, 0.0)
	V.eye(ci, x2, Vector2(19, -42), 2.6, 0.0)
	V.blob(ci, x2, Vector2(17, -25), 4.2, 3.6, {"clair": Color("c9a066"), "ombre": Color("7a5a30"), "reflet": Color("ecd29a")}, 1.0, 0.0, 0.6)
	V.limb(ci, x2, Vector2(10, -22), Vector2(16, -16), Vector2(18 + 3 * ext, -10), 3.0, fur["clair"])
	V.limb(ci, xf, Vector2(8, -14), Vector2(12 + 5 * ext, -6), Vector2(16 + 8 * ext, 0), 3.0, fur["clair"])


## Bousier : un scarabée bronze, tête basse, qui pousse à reculons une boule de cendre plus grosse que lui ;
## la boule tourne en roulant et la mousse verte la gagne par plaques (il ne vit que sur la terre ravivée).
static func _bousier(ci: CanvasItem, xf: Transform2D, o: Dictionary) -> void:
	var walk: float = o.get("walk", 0.0)
	var mv: float = o.get("moving", 0.0)
	var br := V.breath(o.get("t", 0.0))
	Ink.ground_shadow(ci, xf, Vector2(4, 0), 34.0)
	var shell := {"clair": Color("5a4a2a"), "ombre": Color("2a2014"), "reflet": Color("c8a860")}
	var leg := Color("1e160e")
	# Pattes : les arrière levées contre la boule, les autres au sol.
	for i in 3:
		var hx := -10.0 + i * 9.0
		var f := V.foot(Vector2(hx - 4.0, 0.0), walk, i * 2.1, 5.0, 4.0, mv)
		V.limb(ci, xf, Vector2(hx, -10), Vector2(hx - 5, -6), f, 2.4, leg)
	V.limb(ci, xf, Vector2(-14, -14), Vector2(-20, -20), Vector2(-24, -18 + 2.0 * sin(walk) * mv), 2.4, leg)
	# Corps : élytres bombées, tête en pelle vers le sol (à droite), boule à gauche.
	var body := Ink.oval(Vector2(-4, -15), 15.0, 11.0 + 0.6 * br, 20)
	for i in body.size():
		body[i].y = minf(body[i].y, -5.0)
	V.part(ci, xf, body, shell, 1.8, 1.0, 1.0)
	V.stroke(ci, xf, PackedVector2Array([Vector2(-4, -26), Vector2(-4, -6)]), 1.0, Color("140e08"), false)
	V.part(ci, xf, PackedVector2Array([Vector2(9, -14), Vector2(19, -9), Vector2(20, -4), Vector2(10, -5)]), shell, 1.2, 1.0, 0.5)
	for k in 3:
		V.stroke(ci, xf, PackedVector2Array([Vector2(13 + k * 2.5, -9), Vector2(15 + k * 2.5, -5)]), 0.8, Color("140e08"), false)
	# La boule : cendre grise, plaques de mousse qui tournent avec elle.
	var c := Vector2(-36, -15)
	var r := 15.0
	V.blob(ci, xf, c, r, r, {"clair": Color("9a9286"), "ombre": Color("5e574e"), "reflet": Color("d8d0c0")}, 1.8, 0.0, 0.6)
	var moss := {"clair": Color("9aa448"), "ombre": Color("5a6626"), "reflet": Color("ccd480")}
	var spin := -walk * 0.5
	for k in 4:
		var a := spin + k * TAU / 4.0 + (0.6 if k % 2 else 0.0)
		var d := r * (0.45 + 0.15 * (k % 2))
		var q := c + Vector2(cos(a) * d, sin(a) * d * 0.9)
		V.blob(ci, xf, q, 6.5 - (k % 2) * 1.5, 5.2 - (k % 2), moss, 0.0, a, 0.4)
	V.sprout(ci, xf, c + Vector2(cos(spin) * r * 0.8, sin(spin) * r * 0.8), spin, 5.0, V.sap(), br, 1)

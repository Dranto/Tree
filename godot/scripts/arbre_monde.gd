## L'Arbre-Monde à la Graine (worldbuilding W5) : au centre du sanctuaire de la Graine, une souche fendue où brûle la flamme, qui pousse avec l'aventure : une pousse par région purifiée, une tige après la Flétrissure, l'arbre entier après la vraie fin, dépouillé au cycle suivant.
##
## Stades lus dans les drapeaux existants (aucun drapeau de jeu en plus) : <région>_boss_vaincu (pousses,
## de la couleur de l'élément de la région, comme les six feuilles de la pousse du creux sous la graine),
## finale_vaincue (tige), Objectives.ENDING_SEEN (arbre entier), Cycles.current() ≥ 2 (dépouillé : le
## tronc et les branches restent, sans feuilles, tant que la fin du cycle n'est pas jouée).
## Ce qui est montré est gardé dans le drapeau « arbre_monde » (masque de bits, effacé au New Game+) : ce
## qui manque pousse à la visite suivante, l'un après l'autre, avec le motif de la Graine (synth.gd).
##
## Dessin : le pied (souche, tronc, branches, pousses) est un nœud du calque trié (main.actors_layer),
## posé juste derrière la vasque pour que la flamme brûle dans la fente ; la couronne et ses branches sont
## un autre nœud du calque, trié juste devant le pied (la couronne passe devant les stèles du nord). Les racines au sol sont un calque du sanctuaire
## (sous les acteurs). Rien n'est redessiné hors des pousses : les commandes de dessin restent en place.
## Aucun texte, aucun écran, aucun effet sur le jeu.
extends Node2D

const Regions = preload("res://scripts/regions.gd")
const Demo = preload("res://scripts/demo.gd")
const O = preload("res://scripts/world_art/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")
const LieuxBake = preload("res://scripts/world_bake/lieux_bake.gd")

## Drapeau de ce qui est montré (bits : régions dans l'ordre de REGIONS, puis tige, puis arbre).
const FLAG := "arbre_monde"
## Les six régions dans l'ordre de leurs pousses, et l'élément de la charte qui colore chacune (le même
## que les bras de la Flétrissure et les feuilles de la pousse du creux, boss_art/finale.gd).
const REGIONS := ["ronce", "spore", "seve", "vent", "aube", "racine"]
const ELEMENT := {"ronce": "epine", "spore": "poison", "seve": "seve", "vent": "vent", "aube": "lumiere", "racine": "racine"}
const BIT_TIGE := 1 << 6
const BIT_ARBRE := 1 << 7
## Pied de l'arbre par rapport au centre du sanctuaire : juste derrière la vasque (pied en (0, 4)).
const FOOT := Vector2(0.0, -1.0)
## Le héros voit pousser ce qui manque à moins de VISIT px du centre ; une pousse dure GROW s, la tige
## GROW_TIGE, l'arbre GROW_ARBRE ; GAP s entre deux.
const VISIT := 620.0
const GROW := 1.8
const GROW_TIGE := 2.6
const GROW_ARBRE := 4.5
const GAP := 0.5
## Couronne (local au pied) : centre et demi-axes de l'ellipse des masses de feuilles.
const CROWN_C := Vector2(0.0, -272.0)
const CROWN_R := Vector2(168.0, 96.0)
## Place de la couronne dans le tri en profondeur (par rapport au pied) : juste devant le pied, donc
## devant les stèles du nord (guardian_stele.gd, anneau de 270 px) qu'elle recouvre, comme un arbre
## planté devant elles ; le héros passe dessous quand il va au nord du tronc.
const CROWN_SORT := 2.0
## Cuisson (world_bake/lieux_bake.gd) : boîtes des trois images d'un stade, autour de leur pied
## (couronne : pied de l'arbre ; racines : pied de l'arbre aussi). Hors pousse, l'arbre n'est que trois
## quadrilatères texturés (dessiné en direct, il doublait les appels de rendu à la Graine).
const BOX_FOOT := Rect2(-84.0, -210.0, 196.0, 252.0)
const BOX_CROWN := Rect2(-240.0, -460.0, 480.0, 352.0)
const BOX_GROUND := Rect2(-104.0, -26.0, 208.0, 54.0)
## Dessin pendant une pousse : 30 images par seconde au plus.
const DRAW_EVERY := 1.0 / 30.0

## Banc (« -- --arbre-entier ») : l'arbre entier aux six pousses, quels que soient les drapeaux.
static var forced_full := false

var main
var sanct
## Bits montrés (FLAG) et bit en train de pousser (0 sinon), avec son avancée (0 à 1).
var shown := 0
var growing := 0
var grow_k := 0.0
var _gap := 0.0
var _since_draw := 1.0
var crown: Node2D
var ground: Node2D
## Jeu cuit du stade montré, et numéro des lieux cuits au dernier dessin.
var _set := ""
var _epoch := -1
var _touch := 0.0


class Layer extends Node2D:
	var fn: Callable

	func _draw() -> void:
		fn.call(self)


func _ready() -> void:
	shown = int(Game.flags.get(FLAG, 0))
	LieuxBake.prepare(self)
	crown = Layer.new()
	LieuxBake.prepare(crown)
	crown.fn = _draw_crown
	crown.name = "Couronne"  # i18n: non (nom de nœud)
	var layer: Node = main.get("actors_layer") if main != null else null
	if layer != null:
		crown.position = position + Vector2(0.0, CROWN_SORT)
		layer.add_child(crown)
		tree_exiting.connect(func(): if is_instance_valid(crown): crown.queue_free())
	else:
		crown.position = Vector2(0.0, CROWN_SORT)
		add_child(crown)
	if sanct != null:
		ground = Layer.new()
		LieuxBake.prepare(ground)
		ground.fn = _draw_ground
		ground.name = "RacinesArbre"  # i18n: non (nom de nœud)
		sanct.add_child(ground)
		# Au-dessus de la dalle, sous les traces et les masques posés.
		sanct.move_child(ground, 1)


## Bits visés par l'état de la partie.
static func target_bits(flags: Dictionary) -> int:
	var bits := 0
	for i in REGIONS.size():
		if bool(flags.get(Regions.boss_flag(REGIONS[i]), false)):
			bits |= 1 << i
	if bool(flags.get(Objectives.FINALE_WON, false)):
		bits |= BIT_TIGE
	if bool(flags.get(Objectives.ENDING_SEEN, false)):
		bits |= BIT_ARBRE
	return bits


## Dépouillé : cycle 2 et suivants (le tronc du cycle d'avant reste).
static func bare() -> bool:
	return Cycles.current() >= 2


## Nom du stade montré : « souche », « pousses », « tige », « arbre » ou « depouille » (tests, captures).
func stage() -> String:
	if shown & BIT_ARBRE:
		return "arbre"
	if bare():
		return "depouille"
	if shown & BIT_TIGE:
		return "tige"
	return "pousses" if shown & 63 else "souche"


## Montre d'un coup tout ce qui est dû (robots, bancs, tests).
func snap() -> void:
	shown |= target_bits(Game.flags)
	Game.flags[FLAG] = shown
	growing = 0
	_redraw_all()


func _redraw_all() -> void:
	queue_redraw()
	if crown != null:
		crown.queue_redraw()
	if ground != null:
		ground.queue_redraw()


func _process(delta: float) -> void:
	if main == null or main.get("player") == null:
		return
	# Une image cuite est apparue ou a été rendue : on se redessine (sinon les commandes gardées
	# pointeraient vers une texture libérée).
	if _epoch != LieuxBake.epoch:
		_epoch = LieuxBake.epoch
		_redraw_all()
	_touch -= delta
	if _touch <= 0.0 and _set != "":
		_touch = 1.0
		LieuxBake.touch(_set)
	if growing != 0:
		_since_draw += delta
		if _since_draw >= DRAW_EVERY:
			_since_draw = 0.0
			_redraw_all()


func _physics_process(delta: float) -> void:
	if main == null or main.get("player") == null:
		return
	if sanct != null and sanct.frozen:
		if shown != target_bits(Game.flags) | shown:
			snap()
		return
	if growing != 0:
		var span := GROW_ARBRE if growing == BIT_ARBRE else (GROW_TIGE if growing == BIT_TIGE else GROW)
		grow_k = minf(1.0, grow_k + delta / span)
		if grow_k >= 1.0:
			growing = 0
			_gap = GAP
			_redraw_all()
		return
	_gap = maxf(0.0, _gap - delta)
	if _gap > 0.0 or main.player.position.distance_to(position) > VISIT:
		return
	# Pendant que la fin se joue au pied de la graine, l'arbre attend que le nom ait poussé.
	var todo := target_bits(Game.flags) & ~shown
	if todo == 0:
		return
	for b in [1, 2, 4, 8, 16, 32, BIT_TIGE, BIT_ARBRE]:
		if todo & b:
			grow(b)
			return


## Fait pousser un stade (bit) : drapeau aussitôt (une sauvegarde pendant la pousse le garde), puis le
## motif de la Graine (grave pour l'arbre entier).
func grow(bit: int) -> void:
	shown |= bit
	Game.flags[FLAG] = shown
	growing = bit
	grow_k = 0.0
	_since_draw = 1.0
	Sfx.play("graine_motif_grave" if bit == BIT_ARBRE else "graine_motif", position)
	if main != null and main.has_method("request_autosave"):
		main.request_autosave()


## Avancée d'un stade : 0 pas montré, 1 montré, entre les deux pendant sa pousse.
func _k(bit: int) -> float:
	if not shown & bit:
		return 0.0
	return Anim.ease_out(grow_k) if growing == bit else 1.0


## Pousse de l'arbre entier (0 à 1) : le nom écrit au pied de l'arbre en écho de la vraie fin
## (world_ending.gd › surface_echo) pousse avec lui.
func crown_k() -> float:
	return _k(BIT_ARBRE)


## Paramètres du dessin : pousses par région, tige, bois adulte, feuilles, bourgeons.
func params() -> Dictionary:
	if forced_full:
		var all := {}
		for reg in REGIONS:
			all[reg] = 1.0
		return {"shoots": all, "tige": 1.0, "wood": 1.0, "leaf": 1.0, "buds": 0.0, "life": 1.0, "bare": false}
	var shoots := {}
	var life := 0.0
	for i in REGIONS.size():
		var k := _k(1 << i)
		shoots[REGIONS[i]] = k
		life += k / 6.0
	var tige := _k(BIT_TIGE)
	var arbre := _k(BIT_ARBRE)
	if bare():
		return {"shoots": shoots, "tige": 1.0, "wood": 1.0, "leaf": arbre, "buds": tige, "life": 0.55 + 0.45 * arbre, "bare": true}
	return {"shoots": shoots, "tige": tige, "wood": arbre, "leaf": arbre, "buds": 0.0, "life": clampf(0.35 * life + 0.35 * tige + 0.3 * arbre, 0.0, 1.0), "bare": false}


# --- Dessin ---


static func _bark(life: float, bare_wood: bool) -> Dictionary:
	var dead: Dictionary = Art.mc("commun", "", "ecorce")
	var vive: Dictionary = Art.mc("commun", "", "ecorce_vive")
	var out := {}
	for key in ["clair", "ombre", "reflet"]:
		var c: Color = dead[key].lerp(vive[key], life)
		out[key] = c.lerp(Color(c.v, c.v, c.v), 0.25) if bare_wood else c
	return out


static func _leaves() -> Dictionary:
	return Art.mc("commun", "", "feuillage_monde")


static func _elem_pal(reg: String) -> Dictionary:
	var col: Color = Art.ec(ELEMENT[reg]).lerp(Art.c("decor_vivant"), 0.25)
	return {"clair": col, "ombre": col.darkened(0.35), "reflet": col.lightened(0.4)}


## Membre effilé (polygone à encre) le long d'une courbe : largeur w0 au pied, w1 au bout.
static func _limb(pts: PackedVector2Array, w0: float, w1: float) -> PackedVector2Array:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var u := float(i) / maxf(1.0, n - 1)
		var d := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var w := lerpf(w0, w1, u) * 0.5
		left.append(pts[i] + d.orthogonal() * w)
		right.append(pts[i] - d.orthogonal() * w)
	right.reverse()
	left.append_array(right)
	return left


## Courbe coupée à la part k de sa longueur (pousse qui monte).
static func _cut(pts: PackedVector2Array, k: float) -> PackedVector2Array:
	if k >= 1.0:
		return pts
	var n := pts.size() - 1
	var f := k * n
	var i := int(f)
	var out := pts.slice(0, i + 1)
	if i < n:
		out.append(pts[i].lerp(pts[i + 1], f - i))
	return out


## Deux moitiés de la souche, de part et d'autre de la fente où brûle la flamme (côté sx : -1 gauche,
## 1 droite).
static func _half(sx: float) -> PackedVector2Array:
	var pts := PackedVector2Array([Vector2(-11, 4), Vector2(-13, -10), Vector2(-15, -27), Vector2(-20, -32), Vector2(-23, -42),
		Vector2(-27, -34), Vector2(-31, -37), Vector2(-34, -29), Vector2(-37, -18), Vector2(-44, -6), Vector2(-50, 2), Vector2(-40, 6)])
	if sx > 0.0:
		var alt := PackedVector2Array()
		for p in pts:
			alt.append(Vector2(-p.x * 0.94, p.y * (0.9 if p.y < -20.0 else 1.0)))
		return alt
	return pts


## Fourche : le tronc monte de la fente puis s'ouvre en deux branches maîtresses (la pierre du nord se
## voit entre elles). young 0 : jeune tige ; 1 : tronc adulte.
static func _fork(young: float) -> Dictionary:
	var fork := Vector2(0, lerpf(-48.0, -54.0, young))
	var limbs := []
	for sx: float in [-1.0, 1.0]:
		var top := Vector2(sx * lerpf(22.0, 50.0, young), lerpf(-104.0, -178.0, young))
		var ctrl := Vector2(sx * lerpf(16.0, 44.0, young), lerpf(-78.0, -112.0, young))
		limbs.append(O.curve(fork, ctrl, top, 10))
	return {"base": O.curve(Vector2(0, -16), Vector2(1.5, -32), fork, 6), "fork": fork, "limbs": limbs}


## Pied : tronc, branches, souche, pousses, la graine dans la fente.
func _draw() -> void:
	if not _baked(self, "pied", Vector2.ZERO):
		paint_foot(self, params(), 0.0)


## Jeu cuit du stade montré (« » pendant une pousse : dessin direct).
func bake_key() -> String:
	if growing != 0:
		return ""
	return "arbre/%d/%d/%d" % [shown, int(bare()), int(forced_full)]


## Dessine l'image cuite « part » si elle est prête ; sinon demande la cuisson du stade et rend faux.
func _baked(ci: CanvasItem, part: String, at: Vector2) -> bool:
	var key := bake_key()
	if key == "":
		return false
	if key != _set:
		if _set != "":
			LieuxBake.release(_set)
		_set = key
	if LieuxBake.draw(ci, key, part, at):
		return true
	if is_inside_tree():
		var pr := params()
		LieuxBake.request(self, key, [
			{"key": "pied", "box": BOX_FOOT, "paint": func(c): paint_foot(c, pr, 0.0)},
			{"key": "couronne", "box": BOX_CROWN, "paint": func(c): paint_crown(c, pr)},
			{"key": "racines", "box": BOX_GROUND, "paint": func(c): paint_ground(c, pr, Vector2.ZERO)}], {"trim": true})
	return false


static func paint_foot(ci: CanvasItem, pr: Dictionary, t: float) -> void:
	var tige: float = pr["tige"]
	var wood: float = pr["wood"]
	var bark := _bark(pr["life"], pr["bare"])
	O.cast_shadow(ci, Vector2(0, 2), 96.0, 40.0 + 120.0 * wood, 0.3)
	# Le creux de la fente, sombre, derrière la flamme.
	O.poly(ci, PackedVector2Array([Vector2(-13, 2), Vector2(-9, -30), Vector2(-4, -46), Vector2(4, -47), Vector2(9, -31), Vector2(13, 2)]), Color(bark["ombre"].darkened(0.55), 0.95))
	# Tronc et branches maîtresses, derrière la souche.
	if tige > 0.0:
		var f := _fork(wood)
		var base: PackedVector2Array = f["base"]
		var tk := clampf(tige * 2.0, 0.0, 1.0)
		var lk := clampf(tige * 2.0 - 1.0, 0.0, 1.0)
		var w_base := lerpf(7.0, 30.0, wood)
		var w_fork := lerpf(5.0, 20.0, wood)
		O.part(ci, _limb(_cut(base, tk), w_base, lerpf(w_base, w_fork, tk)), bark, 1.8, 1.0, 0.4)
		var tips := []
		if lk > 0.0:
			for li in 2:
				var limb: PackedVector2Array = _cut(f["limbs"][li], lk)
				O.part(ci, _limb(limb, w_fork * 0.72, lerpf(2.0, 10.0, wood) * lk + 1.0), bark, 1.6, 1.0, 0.4)
				# Sillons d'écorce sur le flanc à l'ombre.
				if wood > 0.3:
					var sh := PackedVector2Array()
					for p in limb:
						sh.append(p + Vector2(2.5, 0))
					O.brush(ci, sh, 1.2, Color(bark["ombre"], 0.6 * wood), 0.2, 0.3)
				tips.append(limb[limb.size() - 1])
		# Jeunes feuilles de la tige : six, aux couleurs des éléments (comme la pousse du creux), qui
		# tombent quand la couronne vient.
		var young := (1.0 - wood) * lk
		if young > 0.0 and not pr["bare"]:
			for i in REGIONS.size():
				var li := 0 if i < 3 else 1
				var tip: Vector2 = tips[li] if li < tips.size() else Vector2.ZERO
				var ang := -PI / 2.0 + (i % 3 - 1) * 0.62 + (-0.25 if li == 0 else 0.25)
				O.part(ci, Ink.leaf(tip, ang, 22.0 * young, 11.0 * young, 0.05 * (i % 3 - 1)), _elem_pal(REGIONS[i]), 1.3, 1.0, 0.5)
	else:
		# La graine dans la fente, dorée, qui attend.
		var g := Vector2(0, -45)
		ci.draw_circle(g, 9.0, Color(Art.c("butin"), 0.16))
		O.part(ci, Ink.oval(g, 4.0, 6.0, 14), {"clair": Color(0.86, 0.68, 0.3), "ombre": Color(0.55, 0.38, 0.16), "reflet": Color(1.0, 0.92, 0.66)}, 1.2, 1.0, 0.6)
		ci.draw_polyline(PackedVector2Array([g + Vector2(-0.5, -5.5), g + Vector2(0.8, -1.0), g + Vector2(-0.6, 2.0)]), Color(0.3, 0.2, 0.1, 0.8), 1.0, true)
	# La souche fendue.
	for sx: float in [-1.0, 1.0]:
		var h := _half(sx)
		O.part(ci, h, bark, 1.8, 1.0, 0.35)
		# Le bois à nu dans la fente : clair, strié.
		var inner := sx * 13.0
		for j in 4:
			var y0 := -6.0 - j * 7.0
			ci.draw_line(Vector2(inner, y0), Vector2(inner + sx * (4.0 + j), y0 - 5.0), Color(bark["reflet"], 0.55), 1.0, true)
		# Sillons d'écorce.
		for j in 3:
			var x := sx * (22.0 + j * 7.0)
			ci.draw_line(Vector2(x, 2), Vector2(x - sx * 1.5, -22.0 + j * 4.0), Color(bark["ombre"], 0.7), 1.1, true)
	# Les pousses : une par région purifiée, sortie de la moitié tournée vers sa région.
	var shoots: Dictionary = pr["shoots"]
	for i in REGIONS.size():
		var reg: String = REGIONS[i]
		var k: float = shoots[reg]
		if k <= 0.0:
			continue
		var dir := Vector2.from_angle(Regions.angle_of(reg))
		var sx := -1.0 if dir.x < 0.0 else 1.0
		var b := Vector2(sx * (19.0 + 9.0 * absf(dir.x) + 3.0 * (i % 2)), -30.0 + 6.0 * absf(dir.x) + (4.0 if dir.y > 0.0 else 0.0))
		var tip := b + Vector2(dir.x * 18.0, -26.0 + dir.y * 6.0) * k
		var stem := O.curve(b, b.lerp(tip, 0.5) + Vector2(-dir.x * 4.0, -3.0), tip, 6)
		var pal := _elem_pal(reg)
		O.brush(ci, stem, 3.2, Ink.encre(), 0.3, 0.0)
		O.brush(ci, stem, 1.8, pal["ombre"].lerp(Color("6fae58"), 0.4), 0.3, 0.0)
		if k > 0.3:
			var lk := (k - 0.3) / 0.7
			O.part(ci, Ink.leaf(stem[3], (tip - b).angle() + sx * 0.9, 11.0 * lk, 5.5 * lk, 0.1), pal, 1.0, 1.0, 0.5)
			O.part(ci, Ink.leaf(tip, (tip - b).angle(), 13.0 * lk, 6.5 * lk, -0.05), pal, 1.0, 1.0, 0.5)


## Branche qui se divise (comme le grand arbre du décor, world_art/decor.gd) ; ses bouts vont dans ends.
static func _branch(ci: CanvasItem, from: Vector2, dir: Vector2, l: float, w: float, depth: int, r: RandomNumberGenerator, bark: Dictionary, ends: Array) -> void:
	if l < 2.0:
		return
	var bend := dir.rotated(r.randf_range(-0.3, 0.3))
	var to := from + bend * l
	var mid := from.lerp(to, 0.5) + dir.orthogonal() * r.randf_range(-0.12, 0.12) * l
	var pts := O.curve(from, mid, to, 6)
	O.brush(ci, pts, w + 1.4, Ink.encre(), 1.0, 0.0)
	O.brush(ci, pts, w, bark["clair"], 1.0, 0.0)
	if depth <= 0:
		ends.append(to)
		return
	for s in [-1.0, 1.0]:
		_branch(ci, from.lerp(to, r.randf_range(0.6, 0.9)), dir.rotated(s * r.randf_range(0.35, 0.65)), l * r.randf_range(0.55, 0.7), w * 0.62, depth - 1, r, bark, ends)


## Couronne : masses de feuilles autour de CROWN_C, de l'arrière vers l'avant, et les fleurs des régions
## purifiées du côté de leur région.
func _draw_crown(ci: CanvasItem) -> void:
	if _baked(ci, "couronne", Vector2(0.0, -CROWN_SORT)):
		return
	ci.draw_set_transform(Vector2(0.0, -CROWN_SORT))
	paint_crown(ci, params())
	ci.draw_set_transform(Vector2.ZERO)


## Branches qui portent la couronne (bois adulte), dessinées avec elle.
static func paint_branches(ci: CanvasItem, pr: Dictionary) -> void:
	var wood: float = pr["wood"]
	if wood <= 0.0 or pr["tige"] < 1.0:
		return
	var bark := _bark(pr["life"], pr["bare"])
	var f := _fork(wood)
	var r := RandomNumberGenerator.new()
	r.seed = 4401
	var ends := []
	for li in 2:
		var sx := -1.0 if li == 0 else 1.0
		var limb: PackedVector2Array = f["limbs"][li]
		var top: Vector2 = limb[limb.size() - 1]
		for b in [[-0.95, 0.9], [-0.55, 1.0], [-0.15, 0.8]]:
			var dir := Vector2(sx * absf(cos(b[0] * PI * 0.5 + 0.6)), -1.0).rotated(sx * b[0] * 0.9).normalized()
			_branch(ci, top, dir, 70.0 * b[1] * wood, lerpf(2.0, 8.0, wood), 2, r, bark, ends)
		# Une branche basse vers l'extérieur.
		_branch(ci, limb[5], Vector2(sx, -0.5).normalized(), 64.0 * wood, lerpf(1.5, 6.0, wood), 2, r, bark, ends)
	# Bourgeons d'un cycle dépouillé, une fois la Flétrissure vaincue.
	var buds: float = pr["buds"]
	if buds > 0.0 and pr["leaf"] < 1.0:
		var lf := _leaves()
		for i in ends.size():
			var e: Vector2 = ends[i]
			O.part(ci, Ink.leaf(e, -PI * 0.5 + (i % 3 - 1) * 0.7, 9.0 * buds, 4.5 * buds, 0.1), lf, 0.8, 1.0, 0.3)


static func paint_crown(ci: CanvasItem, pr: Dictionary) -> void:
	paint_branches(ci, pr)
	var leaf: float = pr["leaf"]
	if leaf <= 0.0:
		return
	var lf := _leaves()
	var r := RandomNumberGenerator.new()
	r.seed = 9157
	# Masses : un anneau irrégulier autour du centre, plus de masses en haut (le houppier se bombe),
	# quelques-unes qui retombent sous le bord.
	var masses := []
	for i in 20:
		var a := -PI + TAU * i / 20.0 + r.randf_range(-0.08, 0.08)
		var rr := r.randf_range(0.78, 1.0)
		var c := CROWN_C + Vector2(cos(a) * CROWN_R.x, sin(a) * CROWN_R.y) * rr
		masses.append([c, r.randf_range(30.0, 48.0) * (1.1 if sin(a) < 0.0 else 0.9), 8 + i])
	for i in 8:
		var a := TAU * i / 8.0 + 0.4
		masses.append([CROWN_C + Vector2(cos(a), sin(a)) * CROWN_R * r.randf_range(0.3, 0.55), r.randf_range(42.0, 56.0), i])
	for i in 5:
		var x := -0.75 + 0.375 * i
		masses.append([CROWN_C + Vector2(x * CROWN_R.x, CROWN_R.y * r.randf_range(0.95, 1.15)), r.randf_range(22.0, 30.0), 28 + i])
	masses.sort_custom(func(x, y): return x[0].y < y[0].y)
	var n := 33.0
	var shade := Color(lf["ombre"].darkened(0.35), 0.95)
	var drawn := []
	for ms in masses:
		# Les masses éclosent l'une après l'autre, du cœur vers le bord.
		var k := clampf((leaf - float(ms[2]) / n * 0.55) / 0.45, 0.0, 1.0)
		if k <= 0.0:
			continue
		var s: float = ms[1] * Anim.ease_out(k)
		var c: Vector2 = ms[0]
		var blob := Ink.lumpy(c, s, s * 0.78, 30, 0.12, 7.0 + float(ms[2] % 4), c.x * 0.37)
		# Ombre propre : le bas de la masse, plus sombre (la lumière vient d'en haut à gauche).
		O.poly(ci, Ink.lumpy(c + Vector2(s * 0.12, s * 0.2), s * 0.98, s * 0.74, 30, 0.12, 7.0, c.x * 0.37), shade)
		O.part(ci, blob, lf, 1.3, 1.0, 0.55)
		drawn.append([c, s])
	# Hachures d'encre fine dans le bas des masses (côté ombre), comme les planches de l'herbier.
	for d in drawn:
		var c: Vector2 = d[0]
		var s: float = d[1]
		if c.y < CROWN_C.y - CROWN_R.y * 0.2:
			continue
		for j in 4:
			var y := c.y + s * (0.15 + 0.13 * j)
			var hw := s * 0.55 * sqrt(maxf(0.0, 1.0 - pow((y - c.y) / (s * 0.78), 2.0)))
			ci.draw_line(Vector2(c.x - hw * 0.2, y), Vector2(c.x + hw, y - s * 0.12), Color(Ink.encre(), 0.22), 0.9, true)
	# Feuilles détachées sur le bord du haut, en reflets.
	for i in 18:
		var a := -PI + PI * r.randf()
		var p := CROWN_C + Vector2(cos(a) * CROWN_R.x, sin(a) * CROWN_R.y) * r.randf_range(0.55, 1.05) + Vector2(0, -20)
		O.part(ci, Ink.leaf(p, a + r.randf_range(-0.6, 0.6), 10.0 * leaf, 5.0 * leaf, 0.1), {"clair": lf["reflet"], "ombre": lf["clair"], "reflet": Color.WHITE}, 0.7, 1.0, 0.2)
	# Fleurs des régions purifiées, du côté de leur région.
	var shoots: Dictionary = pr["shoots"]
	for reg in REGIONS:
		if shoots[reg] <= 0.0:
			continue
		var a := Regions.angle_of(reg)
		var col := Art.ec(ELEMENT[reg])
		for j in 7:
			var u := a + r.randf_range(-0.5, 0.5)
			var p := CROWN_C + Vector2(cos(u), sin(u)) * CROWN_R * r.randf_range(0.3, 0.95)
			O.flower(ci, p, r.randf_range(4.5, 6.5) * leaf, col, Art.c("butin").lightened(0.3), r.randf() * TAU, leaf)


## Racines au sol (calque du sanctuaire) : elles s'étalent avec la vie de l'arbre.
func _draw_ground(ci: CanvasItem) -> void:
	if not _baked(ci, "racines", FOOT):
		paint_ground(ci, params(), FOOT)


static func paint_ground(ci: CanvasItem, pr: Dictionary, at: Vector2) -> void:
	var bark := _bark(pr["life"], pr["bare"])
	var tige: float = pr["tige"]
	var wood: float = pr["wood"]
	var reach := 18.0 + 22.0 * tige + 26.0 * wood
	var w := 4.0 + 4.0 * wood
	# Contreforts qui serpentent sur la dalle, vers l'avant et les côtés (vue de trois quarts).
	var roots := [[PI * 0.06, 1.0, 0.25], [PI * 0.24, 0.75, -0.3], [PI * 0.78, 0.8, 0.3], [PI * 0.95, 1.0, -0.2], [PI * 0.62, 0.45, 0.2], [PI * 0.4, 0.4, -0.25]]
	for rt in roots:
		var a: float = rt[0]
		var d := Vector2(cos(a), sin(a) * 0.45)
		var b := at + Vector2(cos(a) * 26.0, 2.0 + sin(a) * 4.0)
		var tip := b + d * reach * float(rt[1])
		var mid := b.lerp(tip, 0.5) + d.orthogonal() * reach * float(rt[2]) * 0.4
		var pts := O.curve(b, mid, tip, 8)
		O.brush(ci, pts, w + 1.8, Color(Ink.encre(), 0.75), 0.0, 1.0)
		O.brush(ci, pts, w, bark["clair"], 0.0, 1.0)
		O.brush(ci, pts.slice(0, 5), w * 0.35, Color(bark["reflet"], 0.5), 0.0, 1.0)

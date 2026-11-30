## MAQUETTE (non branchée au jeu) : trois directions pour un Esprit masqué plus organique.
##   « a » Trait d'herbier : même silhouette, rendu repris (courbes lissées, encre vivante, modelé doux).
##   « b » Galet de mousse : « a » + silhouette arrondie (capuche ronde, cape en cloche, masque bombé,
##         bois en branche courbe, pieds-racines, ourlet irrégulier).
##   « c » Bouture vivante : « b » + la tenue POUSSE (cape en feuilles qui se recouvrent, liane enroulée,
##         bourgeons sur les bois, asymétrie).
## Même API que esprit.gd : draw(ci, feet, h, o) avec o["style"] = "a" | "b" | "c".
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const K = preload("res://scripts/creature_art/heros/commun.gd")
const Arme = preload("res://scripts/creature_art/heros/arme.gd")
const Sylve = preload("res://scripts/creature_art/heros/sylve.gd")
const E = preload("res://scripts/creature_art/heros/esprit.gd")

const HEIGHT := 56.0

## Finitions (style « b2 ») : encre minimale côté lumière, liseré de lumière sur les bords éclairés.
static var mink := 0.35
static var rim := 0.0


# ---------------------------------------------------------------- outils « organiques »

static func h1(i: float, s: float) -> float:
	return fposmod(sin(i * 12.9898 + s * 78.233) * 43758.5453, 1.0)


## Catmull-Rom fermée : chaque segment devient n points (coins arrondis, pas de polygone visible).
static func smooth(pts: PackedVector2Array, n := 4, closed := true) -> PackedVector2Array:
	var out := PackedVector2Array()
	var m := pts.size()
	var last := m if closed else m - 1
	for i in last:
		var p0 := pts[(i - 1 + m) % m] if closed or i > 0 else pts[0]
		var p1 := pts[i]
		var p2 := pts[(i + 1) % m]
		var p3 := pts[(i + 2) % m] if closed or i + 2 < m else pts[m - 1]
		for j in n:
			var t := j / float(n)
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	if not closed:
		out.append(pts[m - 1])
	return out


## Légère irrégularité stable le long du contour (pas deux bords pareils).
static func wobble(pts: PackedVector2Array, amp: float, seed: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var m := pts.size()
	for i in m:
		var d := (pts[(i + 1) % m] - pts[(i - 1 + m) % m]).normalized().orthogonal()
		var n := sin(i * 0.37 + seed) * 0.6 + sin(i * 0.91 + seed * 2.3) * 0.4
		out.append(pts[i] + d * n * amp)
	return out


## Encre vivante : trait plus épais côté ombre, plus fin (presque rompu) côté lumière, pression variable.
static func ink_live(ci: CanvasItem, w: PackedVector2Array, iw: float, seed: float) -> void:
	var m := w.size()
	if m < 3:
		return
	# Sens du contour : on veut la normale vers l'extérieur.
	var area := 0.0
	for i in m:
		area += w[i].cross(w[(i + 1) % m])
	var sg := 1.0 if area > 0.0 else -1.0
	var outer := PackedVector2Array()
	for i in m:
		var d := (w[(i + 1) % m] - w[(i - 1 + m) % m]).normalized()
		var nrm := -d.orthogonal() * sg
		var shadow := clampf(0.5 - 0.5 * nrm.dot(Ink.LIGHT), 0.0, 1.0)
		var pr := 0.75 + 0.25 * sin(i * 0.23 + seed) + 0.15 * sin(i * 0.71 + seed * 3.0)
		var k := iw * Ink.INK * (mink + (1.5 - mink) * shadow) * pr
		outer.append(w[i] + nrm * k)
	Ink._poly(ci, outer, Ink.encre())


## Modelé doux : ombre, demi-teinte, lumière en croissant (terminateur courbe), petit reflet ovale.
static func fill_soft(ci: CanvasItem, w: PackedVector2Array, pal: Dictionary, lit := 1.0, shine := 1.0) -> void:
	Ink._poly(ci, w, Ink.shade(pal["ombre"]))
	if Ink.mono:
		return
	var r := Rect2(w[0], Vector2.ZERO)
	for q in w:
		r = r.expand(q)
	var c := r.get_center()
	var s := maxf(r.size.x, r.size.y)
	var mid: Color = pal["ombre"].lerp(pal["clair"], 0.5)
	if lit > 0.0:
		var e1 := Ink.oval(c + Ink.LIGHT * s * 0.1 * lit, r.size.x * 0.7, r.size.y * 0.66, 40)
		for poly in Geometry2D.intersect_polygons(w, e1):
			Ink._poly(ci, poly, Ink.shade(mid))
		var e2 := Ink.oval(c + Ink.LIGHT * s * 0.3 * lit, r.size.x * 0.62, r.size.y * 0.6, 40)
		for poly in Geometry2D.intersect_polygons(w, e2):
			Ink._poly(ci, poly, Ink.shade(pal["clair"]))
	if shine > 0.0 and pal.has("reflet"):
		var e3 := Ink.oval(c + Ink.LIGHT * s * 0.3, r.size.x * 0.12, r.size.y * 0.07, 18, -0.6)
		for poly in Geometry2D.intersect_polygons(w, e3):
			Ink._poly(ci, poly, Color(Ink.shade(pal["reflet"]), 0.45 * shine))


## Hachures à la plume côté ombre (quelques traits courts, effilés, qui suivent la forme).
static func hatch(ci: CanvasItem, w: PackedVector2Array, col: Color, n: int, len: float, seed: float, u: float) -> void:
	if Ink.mono or n <= 0:
		return
	var m := w.size()
	var area := 0.0
	for i in m:
		area += w[i].cross(w[(i + 1) % m])
	var sg := 1.0 if area > 0.0 else -1.0
	var cand: Array = []
	for i in m:
		var d := (w[(i + 1) % m] - w[(i - 1 + m) % m]).normalized()
		var nrm := -d.orthogonal() * sg
		if nrm.dot(Ink.LIGHT) < -0.45:
			cand.append([i, nrm, d])
	if cand.is_empty():
		return
	for j in n:
		var pick: Array = cand[int(h1(j, seed) * cand.size()) % cand.size()]
		var q: Vector2 = w[pick[0]]
		var nrm: Vector2 = pick[1]
		var l := len * u * (0.6 + 0.6 * h1(j + 7, seed))
		var a := q - nrm * 1.5 * u
		var b := a - nrm * l + (pick[2] as Vector2) * l * 0.35
		var pts := PackedVector2Array([a, a.lerp(b, 0.5) - nrm * 0.6 * u, b])
		Ink.brush(ci, Transform2D.IDENTITY, pts, 1.1 * u, Color(col, 0.55), 0.6, 0.0)


## La pièce « organique » : lissée, encre vivante, modelé doux, hachures.
static func opart(ci: CanvasItem, xf: Transform2D, pts: PackedVector2Array, pal: Dictionary, ink: float, seed: float, hat := 0, wob := 0.35, sm := 3) -> void:
	var loc := smooth(pts, sm) if sm > 1 else pts
	if wob > 0.0:
		loc = wobble(loc, wob, seed)
	var w := xf * loc
	var k := xf.get_scale().abs().x
	if ink > 0.0:
		ink_live(ci, w, ink * k, seed)
	fill_soft(ci, w, pal)
	if rim > 0.0 and hat > 0 and not Ink.mono and pal.has("reflet"):
		_rim(ci, w, pal["reflet"], k)
	if hat > 0:
		hatch(ci, w, Ink.shade(pal["ombre"]).darkened(0.45), hat, 5.0, seed, k)


## Liseré de lumière : un fil clair, effilé, le long des bords tournés vers la lumière.
static func _rim(ci: CanvasItem, w: PackedVector2Array, col: Color, k: float) -> void:
	var m := w.size()
	var area := 0.0
	for i in m:
		area += w[i].cross(w[(i + 1) % m])
	var sg := 1.0 if area > 0.0 else -1.0
	var run := PackedVector2Array()
	for i in m + 1:
		var q := w[i % m]
		var d := (w[(i + 1) % m] - w[(i - 1 + m) % m]).normalized()
		var nrm := -d.orthogonal() * sg
		if nrm.dot(Ink.LIGHT) > 0.35:
			run.append(q - nrm * 1.6 * k)
		else:
			if run.size() >= 3:
				Ink.brush(ci, Transform2D.IDENTITY, run, 1.3 * k * rim, Color(Ink.shade(col), 0.55), 0.0, 0.0)
			run = PackedVector2Array()
	if run.size() >= 3:
		Ink.brush(ci, Transform2D.IDENTITY, run, 1.3 * k * rim, Color(Ink.shade(col), 0.55), 0.0, 0.0)


## Branche de bois vivante : tige courbe effilée, rameaux de longueurs inégales, bourgeons.
static func branch(ci: CanvasItem, xf: Transform2D, b: Vector2, a0: float, l: float, bend: float, wd: float, seed: float, far: bool, tipf: Callable, buds: float) -> void:
	var wood := Color("8a6a4a").darkened(0.28 if far else 0.0)
	var pts := PackedVector2Array()
	for i in 7:
		var k := i / 6.0
		var a := a0 + bend * k * k
		pts.append(b + Vector2.from_angle(a0) * l * k + Vector2.from_angle(a).orthogonal() * bend * l * 0.25 * k * k)
	Ink.brush(ci, xf, pts, wd + 2.2, Ink.encre(), 1.0, 0.05)
	Ink.brush(ci, xf, pts, wd, wood, 1.0, 0.05)
	Ink.brush(ci, xf, PackedVector2Array([pts[0], pts[2], pts[4]]), wd * 0.3, wood.lightened(0.25), 0.5, 0.0)
	var nt := 1 + int(l > 14.0) + int(l > 22.0)
	for j in nt:
		var at := 0.35 + 0.22 * j + 0.08 * h1(j, seed)
		var ib := clampi(roundi(at * 6.0), 1, 5)
		var q := pts[ib]
		var side := 1.0 if (j % 2 == 0) else -1.0
		var ta := a0 + bend * at * at + side * (0.75 + 0.3 * h1(j + 3, seed))
		var tl := l * (0.22 + 0.2 * h1(j + 5, seed))
		var tw := PackedVector2Array([q, q + Vector2.from_angle(ta) * tl * 0.55, q + Vector2.from_angle(ta - side * 0.35) * tl])
		Ink.brush(ci, xf, tw, wd * 0.7 + 1.6, Ink.encre(), 1.0, 0.05)
		Ink.brush(ci, xf, tw, wd * 0.7, wood, 1.0, 0.05)
		tipf.call(tw[2], ta - side * 0.35, j)
	tipf.call(pts[6], a0 + bend, 9)
	if buds > 0.0 and not Ink.mono:
		for j in 3:
			var q := pts[1 + j * 2]
			K.leaf(ci, xf, q, a0 + (1.3 if j % 2 == 0 else -1.3), 3.5 + 4.0 * buds * (0.6 + 0.4 * h1(j, seed + 1.0)), 2.4, K.leaves("aucun"), 0.08, 0.6)


# ---------------------------------------------------------------- dessin

static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	var style: String = o.get("style", "b")
	var t: float = o.get("t", 0.0)
	var walk: float = o.get("walk", 0.0)
	var mv: float = o.get("moving", 0.0)
	var look: float = o.get("look", 0.0)
	var cast: float = o.get("cast", 0.0)
	var p := K.progress(o)
	var w := E.weights(o)
	var dom := "aucun"
	var sec := ""
	var best := 0.0
	for br in E.BRANCHES:
		if w[br] > best:
			best = w[br]
			dom = br
	for br in E.BRANCHES:
		if br != dom and w[br] >= 0.25 and (sec == "" or w[br] > w[sec]):
			sec = br
	var s := {}
	for br in E.BRANCHES:
		s[br] = w[br] * p
	var flip := cos(look) < 0.0
	var rnd := style != "a"
	var grow := style == "c"
	var fin := style == "b2"
	mink = 0.7 if fin else 0.35
	rim = 1.0 if fin else 0.0
	var masque: String = o.get("masque", "")
	Ink.flash = o.get("hit", 0.0)
	var base := Ink.frame(feet, h * (0.62 + 0.38 * p), flip)
	var u := absf(base.get_scale().y)
	var acc := K.accent(dom)
	var acc2 := K.accent(sec) if sec != "" else acc
	var gl := K.glow(dom)
	var lv := K.leaves(dom)
	var dark := {"clair": lv["ombre"], "ombre": lv["ombre"].darkened(0.35), "reflet": lv["clair"]}
	K.aura(ci, base, t, p, acc)
	Ink.ground_shadow(ci, base, Vector2.ZERO, 18.0 + 8.0 * p)
	# Respiration : le haut du corps se soulève un peu plus que le bas (pas un simple rebond).
	var breath := sin(t * TAU / 3.2)
	var bob := sin(t * TAU / 2.4) * 1.2 - absf(sin(walk)) * 3.0 * mv
	var xf := base * Transform2D(0.06 * mv, Vector2.ONE, 0.0, Vector2(0, bob))
	var legl := (10.0 + 14.0 * p) if not rnd else (7.0 + 9.0 * p)
	var ch := (30.0 + 26.0 * p) if not rnd else (33.0 + 29.0 * p)
	var top := -legl - ch
	var rm := (17.0 - 2.0 * p) if not rnd else (18.5 - 2.0 * p)
	var mc := Vector2(3.0, top - rm * 0.5 - breath * 0.6)
	var sway := sin(t * 1.7)
	var sh: float = 9.0 + 5.0 * p + 3.0 * s["racine"]
	var hem: float = 15.0 + 12.0 * p + 4.0 * s["racine"]
	if rnd:
		hem *= 1.08
	var seed := 3.7
	var tipf := func(q: Vector2, a: float, j: int) -> void:
		_tip(ci, xf, q, a, dom, acc, gl, p, t, j)

	# --- Derrière : ailes, traîne, écharpe, bois lointain ---
	if s["aube"] > 0.1:
		E._wings(ci, xf, Vector2(-2, top + 8.0), s["aube"], t)
	if s["seve"] > 0.1:
		for j in 3:
			var a := PI * (0.62 + j * 0.06) + 0.06 * sin(t * 1.5 + j)
			K.leaf(ci, xf, Vector2(-4, top + 10.0), a, (16.0 + 30.0 * s["seve"]) * (1.0 - j * 0.18), 9.0, {"clair": Color(Art.ec("seve", "clair"), 0.8), "ombre": Color(Art.ec("seve"), 0.65), "reflet": Color.WHITE}, 0.04 + 0.03 * j, 0.8)
	if p > 0.15:
		var ns := 2 if s["vent"] > 0.3 else 1
		for k2 in ns:
			var sl := (10.0 + 52.0 * p) * (1.0 - k2 * 0.25)
			var sc := PackedVector2Array()
			for i in 9:
				var k := i / 8.0
				# Écharpe : l'onde se propage avec retard (le bout traîne derrière le cou).
				sc.append(Vector2(-2.0 - sl * 0.8 * k, top + 4.0 + k2 * 3.0 + sin(k * 3.2 - t * 2.4 + k2) * 4.5 * k * k + sl * (0.55 - 0.25 * s["vent"]) * k * k))
			Ink.brush(ci, xf, sc, 8.8, Ink.encre(), 1.0, 0.0)
			Ink.brush(ci, xf, sc, 6.4, acc2.lerp(K.CREME, 0.15 + 0.2 * k2), 1.0, 0.0)
			if rnd:
				Ink.brush(ci, xf, sc, 2.0, acc2.lerp(K.CREME, 0.5), 0.6, 0.0)
			if s["vent"] > 0.3:
				for i in [4, 6, 8]:
					K.leaf(ci, xf, sc[i], PI * 0.75 + 0.3 * sin(t * 2.0 + i), 7.0, 3.4, {"clair": Color("e8f2fa"), "ombre": Color("8fb4e0")}, 0.04, 0.8)
	if p > 0.25:
		if rnd:
			branch(ci, xf, mc + Vector2(-rm * 0.5, -rm * 0.72), -PI * 0.5 - 0.7, 8.0 + 24.0 * p, -0.5, 3.2 + 1.2 * p, seed + 11.0, true, tipf, s[dom] if grow else 0.0)
		else:
			Sylve._antler(ci, xf, mc + Vector2(-rm * 0.55, -rm * 0.7), -1.0, p, dom, acc, gl, t, true)
	if s["aube"] > 0.1 and not Ink.mono:
		var ring := Ink.oval(mc + Vector2(-3, -2), rm * (1.4 + 0.2 * s["aube"]), rm * (1.4 + 0.2 * s["aube"]), 48)
		ring.append(ring[0])
		ci.draw_polyline(xf * ring, Color(Art.FEUILLES_BUILD["aube"]["accent"], 0.9 * s["aube"]), 2.2 * u, true)
		Ink.halo(ci, xf * (mc + Vector2(-3, -2)), rm * 1.6 * u, Art.ec("lumiere"), 0.6 * s["aube"])

	# --- Capuche : ronde, qui enveloppe le masque, pointe molle qui retombe en arrière ---
	var hood := PackedVector2Array()
	if rnd:
		var hc := mc + Vector2(-3.5, -1.0)
		for i in 18:
			var a := TAU * i / 18.0
			var rr := rm * (1.24 + 0.04 * sin(a * 3.0 + 1.0))
			var q := hc + Vector2(cos(a) * rr * 1.02, sin(a) * rr)
			# Pointe de la capuche : en haut à l'arrière, molle.
			var tip := clampf(1.0 - absf(wrapf(a - (-PI * 0.72), -PI, PI)) / 0.6, 0.0, 1.0)
			q += Vector2(-1.0, -0.35) * tip * tip * rm * (0.55 + 0.1 * sway)
			hood.append(q)
		opart(ci, xf, hood, dark, 2.0, seed + 1.0, 2, 0.25)
	else:
		opart(ci, xf, Ink.oval(mc + Vector2(-3.0, -1.0), rm * 1.18, rm * 1.15, 20), dark, 2.0, seed + 1.0, 1, 0.2, 2)

	# --- Jambes et pieds ---
	var sw := sin(walk) * 6.0 * mv
	for j in 2:
		var x := (3.0 if j == 0 else -4.0)
		var f := Vector2(x + (sw if j == 0 else -sw), 0)
		var pts := PackedVector2Array([Vector2(x, -legl - 3), Vector2(x + 1.2, -legl * 0.45), f + Vector2(0.4, -2)])
		var lw: float = 5.6 + 1.5 * s["racine"] + (1.2 if rnd else 0.0)
		Ink.brush(ci, xf, pts, lw, Ink.encre(), 1.0, 1.0)
		Ink.brush(ci, xf, pts, lw - 2.2, Color("5b4636") if j == 0 else Color("3f3026"), 1.0, 1.0)
		if rnd:
			# Pied-racine : arrondi, avec deux radicelles qui touchent le sol.
			var foot := PackedVector2Array([f + Vector2(-3.5, -0.5), f + Vector2(-2.5, -3.6), f + Vector2(1.5, -4.0), f + Vector2(5.5, -1.6), f + Vector2(5.0, 0.4), f + Vector2(-0.5, 0.6)])
			opart(ci, xf, foot, {"clair": Color("6a5240"), "ombre": Color("3f3026")}, 1.0, seed + j, 0, 0.0)
			if j == 0:
				Ink.brush(ci, xf, PackedVector2Array([f + Vector2(4.5, -0.2), f + Vector2(7.5, 0.6), f + Vector2(9.0, 0.2)]), 1.0, Color("3f3026"), 1.0, 0.0)
		else:
			Ink.part(ci, xf, Ink.leaf(f + Vector2(-3, -1.5), 0.0, 9.0, 4.0), {"clair": Color("5b4636"), "ombre": Color("3f3026")}, 1.0, 1.0, 0.0)

	# --- Cape ---
	var cape := _cape_round(top, legl, sh, hem, p, dom, sway, t, seed, fin) if rnd else _cape_a(top, legl, sh, hem, p, dom, sway, seed)
	var cpal := {"clair": lv["ombre"].lightened(0.14), "ombre": lv["ombre"].darkened(0.38), "reflet": lv["clair"]}
	opart(ci, xf, cape, cpal, 2.2, seed + 2.0, 6 if rnd else 4, 0.3, 1)
	# Plis : courbes, de longueurs inégales, qui partent du cou et s'ouvrent vers l'ourlet.
	for j in 4:
		var x0 := -sh * 0.5 + j * sh * 0.32
		var x1 := lerpf(-hem * 0.9, hem * 0.7, j / 3.0) + sway * 1.5 * (j / 3.0)
		var y1 := -legl - 2.0 - 5.0 * h1(j, seed)
		var fold := PackedVector2Array([Vector2(x0, top + 9.0 + 3.0 * h1(j + 2, seed)), Vector2(lerpf(x0, x1, 0.5) - 1.5, lerpf(top, y1, 0.55)), Vector2(x1, y1)])
		Ink.brush(ci, xf, fold, 1.4 if j != 1 else 1.0, cpal["ombre"].darkened(0.25), 0.0, 0.0)
	if grow:
		_cape_leaves(ci, xf, top, legl, hem, sh, p, lv, dark, t, seed)
	# Plastron : amande crème qui épouse la cape (plus de quadrilatère).
	var opn := PackedVector2Array()
	var bot := -legl + (2.0 if rnd else 4.0)
	opn.append(Vector2(0.5, top + 5.0))
	opn.append(Vector2(5.5, top + 6.0))
	opn.append(Vector2(hem * 0.42, lerpf(top, bot, 0.6)))
	opn.append(Vector2(hem * 0.5 + sway, bot))
	opn.append(Vector2(hem * 0.12, bot + 1.5))
	opn.append(Vector2(-hem * 0.12, bot))
	opn.append(Vector2(-1.5, lerpf(top, bot, 0.45)))
	opart(ci, xf, opn, {"clair": K.CREME, "ombre": K.CREME.darkened(0.2), "reflet": Color.WHITE}, 1.0, seed + 4.0, 1, 0.2, 3 if rnd else 2)
	if fin:
		# Plis du plastron et fermoir en graine de bois au col.
		for j in 2:
			var x0 := 1.5 + j * 3.5
			Ink.brush(ci, xf, PackedVector2Array([Vector2(x0, top + 12.0), Vector2(x0 + hem * 0.08 + j, lerpf(top, bot, 0.6)), Vector2(x0 + hem * 0.12 + j * 2.0, bot - 2.0)]), 1.0, Color(K.CREME.darkened(0.3), 0.7), 0.0, 0.0)
		opart(ci, xf, Ink.oval(Vector2(3.2, top + 6.5), 2.2, 2.8, 10), {"clair": Color("a27c56"), "ombre": Color("5e4430"), "reflet": Color("d8b88a")}, 0.9, seed + 9.0, 0, 0.0, 2)
		Ink.brush(ci, xf, PackedVector2Array([Vector2(3.2, top + 4.2), Vector2(3.4, top + 8.8)]), 0.7, Color("3f3026"), 0.0, 0.0)
	# Ourlet teint : une bande de couleur qui épouse les dents de la cape (plus de zigzag tracé à part).
	var band := PackedVector2Array()
	var yl := -legl + (2.5 if rnd else 1.0) + (1.8 if fin else 0.0)
	for i in 13:
		var k := i / 12.0
		band.append(Vector2(lerpf(hem * 1.6, -hem * 1.8, k), yl + sin(k * 7.0 + seed) * 1.2 + sway * k))
	band.append(Vector2(-hem * 1.8, 40.0))
	band.append(Vector2(hem * 1.6, 40.0))
	var hc: Color = acc if dom != "aube" else Art.c("or")
	var capes := smooth(cape, 1 if not rnd else 1)
	for poly in Geometry2D.intersect_polygons(capes, band):
		fill_soft(ci, xf * poly, {"clair": hc.lerp(lv["ombre"], 0.35 if fin else 0.15), "ombre": hc.lerp(lv["ombre"], 0.62 if fin else 0.45)}, 1.0, 0.0)
	E._cape_overlay(ci, xf, top, legl, hem, s, t, cpal)
	E._shoulders(ci, xf, Vector2(0, top + 3.0), sh, p, dom, s, lv, dark, t, sway)
	if sec != "" and s[sec] > 0.15:
		E._shoulders(ci, xf, Vector2(-2, top + 6.0), sh * 0.8, p * 0.6, sec, s, K.leaves(sec), {"clair": K.leaves(sec)["ombre"], "ombre": K.leaves(sec)["ombre"].darkened(0.3)}, t, sway)
	if grow and p > 0.3:
		_vine(ci, xf, top, legl, hem, sh, p, acc, lv, t, seed)
	# Cœur.
	var core := Vector2(4.0, top + 16.0 + 6.0 * p)
	if p > 0.3:
		var k := (p - 0.3) / 0.7
		if not Ink.mono:
			for i in 5:
				var a := -PI * 0.5 + (i - 2) * 0.7 + 0.15 * h1(i, seed)
				var vl := 12.0 * k * (0.7 + 0.5 * h1(i + 4, seed))
				var vein := PackedVector2Array([core, core + Vector2.from_angle(a) * vl * 0.5 + Vector2(1, 2), core + Vector2.from_angle(a + 0.3) * vl])
				Ink.brush(ci, xf, vein, 1.2, Color(gl, 0.8 * k), 1.0, 0.0)
			Ink.halo(ci, xf * core, 8.0 * u * (0.6 + k), gl, (0.8 + k) * (0.85 + 0.15 * breath))
		opart(ci, xf, Ink.oval(core, 2.6 + 1.6 * k, 3.2 + 1.8 * k, 12), {"clair": gl, "ombre": gl.darkened(0.3), "reflet": Color.WHITE}, 1.0, seed + 5.0, 0, 0.0, 2)

	# --- Masque ---
	if masque != "":
		mask_id(ci, xf, mc, rm, p, acc, gl, cast, masque, t)
	else:
		_mask(ci, xf, mc, rm, p, acc, acc2, gl, cast, rnd, seed)
	E._headgear(ci, xf, mc, rm, s, dom, lv, t, sway, p)
	if p > 0.25 and s["spore"] < 0.5:
		if rnd:
			branch(ci, xf, mc + Vector2(rm * 0.3, -rm * 0.85), -PI * 0.5 + 0.35, 10.0 + 28.0 * p, 0.45, 3.6 + 1.4 * p, seed + 21.0, false, tipf, s[dom] if grow else 0.0)
		else:
			Sylve._antler(ci, xf, mc + Vector2(rm * 0.35, -rm * 0.8), 1.0, p, dom, acc, gl, t, false)

	# --- Bras et arme (inchangés : l'arme a son propre lot) ---
	var forme: String = o.get("forme", "graine" if dom == "aucun" or p < 0.3 else E.FORME_DE[dom])
	var mods: Array = o.get("mods", [])
	var a: float = o.get("a", -1.0)
	var sp := Vector2(sh - 3.0, top + 6.0)
	var hand := Arme.pose(forme, sp, top, p, a, t)
	var c := {"p": p, "t": t, "u": u, "acc": acc, "gl": gl, "lv": lv, "a": a, "vol": o.get("vol", true)}
	var devant: bool = Arme.DEVANT.has(forme)
	var armed := {}
	if not devant:
		armed = Arme.draw(ci, xf, hand, forme, mods, c)
	if rnd:
		# Bras : manche de cape qui s'évase, main en moufle de bois.
		var elbow := sp.lerp(hand, 0.5) + (hand - sp).orthogonal().normalized() * -2.5
		var sleeve := PackedVector2Array([sp, elbow, hand])
		Ink.brush(ci, xf, sleeve, 9.6, Ink.encre(), 1.0, 0.7)
		if fin:
			# Manche de la cape (même étoffe), poignet crème.
			Ink.brush(ci, xf, sleeve, 7.2, cpal["clair"], 1.0, 0.7)
			Ink.brush(ci, xf, PackedVector2Array([sp, elbow]), 1.6, cpal["reflet"], 0.3, 0.0)
			var cuff := hand + (sp - hand).normalized() * 3.2
			Ink.part(ci, xf, Ink.oval(cuff, 3.4, 3.0, 10, (hand - sp).angle()), {"clair": K.CREME, "ombre": K.CREME.darkened(0.2)}, 0.8, 1.0, 0.0)
		else:
			Ink.brush(ci, xf, sleeve, 7.2, cpal["clair"].lerp(K.CREME, 0.7), 1.0, 0.7)
			Ink.brush(ci, xf, PackedVector2Array([sp, elbow]), 2.0, K.CREME.darkened(0.2), 0.3, 0.0)
		opart(ci, xf, Ink.oval(hand + Vector2(0.4, 0.2), 3.2, 2.8, 8), {"clair": Color("6a5240"), "ombre": Color("3f3026")}, 1.0, seed + 6.0, 0, 0.0)
	else:
		var arm := PackedVector2Array([sp, sp.lerp(hand, 0.5) + (hand - sp).orthogonal().normalized() * -2.0, hand])
		Ink.brush(ci, xf, arm, 8.4, Ink.encre(), 1.0, 0.5)
		Ink.brush(ci, xf, arm, 6.2, K.CREME, 1.0, 0.5)
		Ink.part(ci, xf, Ink.oval(hand, 2.8, 2.6, 10), {"clair": Color("5b4636"), "ombre": Color("3f3026")}, 1.0)
	if devant:
		armed = Arme.draw(ci, xf, hand, forme, mods, c)
	Arme.ornaments(ci, armed)
	# Feuilles-glyphes en orbite, à maturité (orbites inégales).
	if p > 0.7 and not Ink.mono:
		var k := (p - 0.7) / 0.3
		for i in 3:
			var ga := t * (1.0 + 0.15 * i) + i * TAU / 3.0
			var q := Vector2(cos(ga) * (hem + 10.0 + 4.0 * i), top + 10.0 + i * 4.0 + sin(ga) * (7.0 + 2.0 * i))
			Ink.halo(ci, xf * q, 6.0 * u, gl, k)
			Ink.flat(ci, xf, Ink.leaf(q + Vector2(-3, 0), ga + PI * 0.5, 7.0, 3.6, 0.06), Color(gl.lerp(Color.WHITE, 0.3), k), 0.6)


static func _tip(ci: CanvasItem, xf: Transform2D, q: Vector2, a: float, dom: String, acc: Color, gl: Color, p: float, t: float, j: int) -> void:
	var k := clampf((p - 0.25) / 0.75, 0.0, 1.0)
	if dom == "ronce":
		# Baies en grappe de tailles inégales (pas de boule unique parfaite).
		for i in 2 + int(j == 9):
			var r := (1.8 + 1.1 * k) * (1.0 - 0.22 * i)
			var qq := q + Vector2.from_angle(a + 1.6 * i - 0.8) * (r * 1.1 * i)
			opart(ci, xf, Ink.oval(qq, r, r * 0.92, 10), {"clair": acc, "ombre": acc.darkened(0.45), "reflet": Color.WHITE}, 0.8, j * 3.0 + i, 0, 0.0, 2)
	else:
		Sylve._tip(ci, xf, q, a, dom, acc, gl, k, t)


## Masque bombé : contour en goutte légèrement asymétrique (3/4), joue fuyante dans l'ombre, arête du nez,
## veinure du bois clair. Toujours des fentes, jamais de grands yeux ronds.
static func _mask(ci: CanvasItem, xf: Transform2D, mc: Vector2, rm: float, p: float, acc: Color, acc2: Color, gl: Color, cast: float, rnd: bool, seed: float) -> void:
	var mask := PackedVector2Array()
	var n := 20 if rnd else 32
	for i in n:
		var a := TAU * i / n
		var d := Vector2(cos(a), sin(a))
		var r := Vector2(rm * 0.86, rm)
		if d.y > 0.0:
			r.x *= 1.0 - (0.30 if rnd else 0.35) * d.y * d.y
			r.y *= 1.0 + 0.12 * d.y
		if rnd:
			# 3/4 : le côté qui regarde (+x) est plus plat, l'autre fuit en arrondi.
			r.x *= 1.0 + (0.06 if d.x < 0.0 else -0.04) * absf(d.x)
		mask.append(mc + d * r)
	var mpal := {"clair": Color("fbf6e8"), "ombre": Color("d6c6a6"), "reflet": Color.WHITE}
	if rnd:
		opart(ci, xf, mask, mpal, 2.0, seed + 7.0, 0, 0.12, 2)
		if not Ink.mono:
			# Joue fuyante : un croissant d'ombre chaude côté arrière.
			var cheek := Ink.oval(mc + Vector2(-rm * 0.55, rm * 0.05), rm * 0.5, rm * 0.95, 24)
			for poly in Geometry2D.intersect_polygons(xf * smooth(mask, 2), xf * cheek):
				Ink._poly(ci, poly, Color(Color("b9a37e"), 0.45))
			# Veinure du bois : deux fils très pâles qui suivent le bombé.
			for j in 2:
				var y := -rm * (0.55 - 0.5 * j)
				Ink.brush(ci, xf, PackedVector2Array([mc + Vector2(-rm * 0.5, y + 2.0), mc + Vector2(-rm * 0.05, y - 1.0), mc + Vector2(rm * 0.45, y + 1.0)]), 0.7, Color(Color("c9b48e"), 0.55), 0.0, 0.0)
		# Arête du nez, courbe, et menton qui se creuse.
		Ink.brush(ci, xf, smooth(PackedVector2Array([mc + Vector2(rm * 0.36, -rm * 0.3), mc + Vector2(rm * 0.5, rm * 0.12), mc + Vector2(rm * 0.4, rm * 0.34), mc + Vector2(rm * 0.28, rm * 0.4)]), 3, false), 1.3, Color(Color("b7a37f"), 0.6), 0.0, 0.0)
	else:
		opart(ci, xf, mask, mpal, 2.0, seed + 7.0, 0, 0.1, 1)
		Ink.brush(ci, xf, PackedVector2Array([mc + Vector2(rm * 0.38, -rm * 0.25), mc + Vector2(rm * 0.5, rm * 0.25), mc + Vector2(rm * 0.36, rm * 0.36)]), 1.2, Color("c9b99a"), 0.4, 0.4)
	if p > 0.2:
		var k := clampf((p - 0.2) / 0.5, 0.0, 1.0)
		# Peintures : coups de pinceau effilés (pas des amandes identiques).
		Ink.brush(ci, xf, PackedVector2Array([mc + Vector2(rm * 0.06, -rm * 0.95), mc + Vector2(rm * 0.1, -rm * 0.7), mc + Vector2(rm * 0.05, -rm * (0.95 - 0.55 * k))]), 3.0 * k, acc, 0.0, 0.0)
		Ink.brush(ci, xf, PackedVector2Array([mc + Vector2(-rm * 0.2, rm * 0.12), mc + Vector2(-rm * 0.16, rm * 0.32), mc + Vector2(-rm * 0.22, rm * (0.12 + 0.45 * k))]), 2.6 * k, acc, 0.0, 0.0)
		Ink.brush(ci, xf, PackedVector2Array([mc + Vector2(rm * 0.6, rm * 0.1), mc + Vector2(rm * 0.62, rm * 0.25), mc + Vector2(rm * 0.58, rm * (0.1 + 0.35 * k))]), 2.0 * k, acc2, 0.0, 0.0)
	if p > 0.7:
		var k := (p - 0.7) / 0.3
		for q: Vector2 in [mc + Vector2(-rm * 0.48, -rm * 0.45), mc + Vector2(rm * 0.6, -rm * 0.5)]:
			Ink.flat(ci, xf, Ink.oval(q, 1.4 * k, 1.2 * k, 8), acc)
	K.slit(ci, xf, mc + Vector2(-rm * 0.12, -rm * 0.08), -0.22, 8.0 + 1.0 * p, 4.4, gl, 0.6 + 0.6 * p + cast)
	K.slit(ci, xf, mc + Vector2(rm * 0.5, -rm * 0.1), -0.34, 5.2, 3.4, gl, 0.6 + 0.6 * p + cast)
	if rnd:
		# Paupière d'ombre au-dessus des fentes (le masque a un relief).
		for q: Vector3 in [Vector3(-rm * 0.12, -rm * 0.08, 8.0), Vector3(rm * 0.5, -rm * 0.1, 5.2)]:
			var c0 := mc + Vector2(q.x, q.y - 2.6)
			Ink.brush(ci, xf, PackedVector2Array([c0 + Vector2(-q.z * 0.5, 1.0), c0 + Vector2(0, -0.6), c0 + Vector2(q.z * 0.5, 0.2)]), 1.0, Color(Color("a8946a"), 0.7), 0.0, 0.0)


## Cape « a » : mêmes proportions qu'aujourd'hui, mais ourlet irrégulier (dents inégales, pointes arrondies).
static func _cape_a(top: float, legl: float, sh: float, hem: float, p: float, dom: String, sway: float, seed: float) -> PackedVector2Array:
	var cape := E._cape(top, legl, sh, hem, p, dom, sway)
	for i in range(3, cape.size() - 1):
		var q := cape[i]
		if q.y > -legl + 3.0:
			q.y = -legl + 2.0 + (q.y + legl - 2.0) * (0.6 + 0.7 * h1(i, seed))
			q.x += (h1(i + 11, seed) - 0.5) * 2.0
		cape[i] = q
	# Flancs légèrement galbés.
	cape.insert(2, Vector2(sh + (hem - sh) * 0.45 + 1.5, lerpf(top + 4.0, -legl, 0.45)))
	cape.insert(cape.size() - 1, Vector2(-sh - (hem - sh) * 0.55 - 2.0, lerpf(top + 4.0, -legl, 0.5)))
	return cape


## Cape « b » : en cloche. Épaules rondes, flancs galbés, dos plus ample que l'avant (3/4), ourlet qui
## ondule avec retard et dont la découpe dit la branche, toujours inégale.
static func _cape_round(top: float, legl: float, sh: float, hem: float, p: float, dom: String, sway: float, t: float, seed: float, fin := false) -> PackedVector2Array:
	var y0 := top + 3.0
	var yb := -legl + 1.0
	var cape := PackedVector2Array([
		Vector2(-sh * 0.55, y0), Vector2(sh * 0.5, y0),
		Vector2(sh * 1.25, y0 + 4.0),
		Vector2(lerpf(sh, hem, 0.6) + 2.0, lerpf(y0, yb, 0.3)),
		Vector2(hem * 0.95 + 0.3 * sway, lerpf(y0, yb, 0.65)),
		Vector2(hem + 1.2 * sway, yb - 1.0)])
	var nt := 3 + roundi(3.0 * p)
	var depth := 4.5 + 5.0 * p
	match dom:
		"ronce":
			nt += 2
			depth *= 1.25
		"vent":
			depth *= 1.5
		"racine":
			depth *= 0.55
		"seve", "spore":
			depth *= 0.75
	var back := -hem * 1.12 - 5.0 * p
	var sub := 7
	var n := nt * sub
	for i in range(1, n):
		var k := i / float(n)
		var x := lerpf(hem, back, k)
		# Onde qui se propage le long de l'ourlet (le dos suit le mouvement avec retard).
		var y := yb + sway * k * 2.0 + sin(k * 5.0 - t * 1.6) * 0.9 * k
		var ph := fposmod(k * nt, 1.0)
		var ti := floori(k * nt)
		var dd := depth * (0.45 + 1.0 * h1(ti, seed))
		match dom:
			"ronce", "vent", "aucun":
				# Dents en feuille : flanc doux d'un côté, pointe arrondie.
				var sk := pow(ph, 0.8 + 0.5 * h1(ti + 3, seed))
				if fin:
					# Feuille de ronce : ventre arrondi, petite pointe au bout.
					y += dd * (0.62 * sin(PI * sk) + 0.38 * pow(sin(PI * sk), 6.0))
				else:
					y += dd * pow(sin(PI * sk), 1.1)
				if dom == "vent":
					x -= 2.0 * sin(PI * ph)
			_:
				y += dd * sin(PI * ph)
		cape.append(Vector2(x, y))
	cape.append(Vector2(back + sway, yb - 1.0))
	cape.append(Vector2(-hem * 1.05 + 0.6 * sway, lerpf(y0, yb, 0.62)))
	cape.append(Vector2(lerpf(-sh, -hem, 0.6) - 2.0, lerpf(y0, yb, 0.3)))
	cape.append(Vector2(-sh * 1.3, y0 + 4.5))
	return cape


## « c » : la cape se couvre de feuilles qui poussent, en écailles qui se recouvrent, tailles inégales.
static func _cape_leaves(ci: CanvasItem, xf: Transform2D, top: float, legl: float, hem: float, sh: float, p: float, lv: Dictionary, dark: Dictionary, t: float, seed: float) -> void:
	var rows := 1 + roundi(3.0 * p)
	for r in rows:
		var yr := lerpf(-legl - 3.0, top + 14.0, r / 4.0)
		var wd := lerpf(hem, sh * 1.1, r / 4.0)
		var nl := 4 + (3 - r)
		for j in nl:
			var k := (j + 0.5 * (r % 2)) / float(nl)
			var x := lerpf(-wd * 1.05, wd * 0.6, k)
			var q := Vector2(x, yr + 2.0 * h1(j + r * 10, seed))
			var l := (7.0 + 6.0 * p) * (0.75 + 0.5 * h1(j * 3 + r, seed + 2.0))
			var a := PI * 0.5 + 0.35 * (h1(j + r * 5, seed + 4.0) - 0.5) + 0.04 * sin(t * 1.3 + j)
			K.leaf(ci, xf, q, a, l, l * 0.55, lv if (j + r) % 3 != 0 else dark, 0.06 * (h1(j, seed) - 0.5), 0.9)


## « c » : liane qui s'enroule autour du corps, avec feuilles et une fleur de la couleur de la branche.
static func _vine(ci: CanvasItem, xf: Transform2D, top: float, legl: float, hem: float, sh: float, p: float, acc: Color, lv: Dictionary, t: float, seed: float) -> void:
	var pts := PackedVector2Array()
	var turns := 0.75 + 0.25 * p
	for i in 21:
		var k := i / 20.0
		var y := lerpf(-legl - 2.0, top + 8.0, k)
		var wd := lerpf(hem * 0.95, sh * 1.05, k)
		pts.append(Vector2(-cos(k * TAU * turns + 0.4) * wd * (0.85 + 0.15 * h1(i, seed)), y + sin(k * TAU * turns) * 4.0 * (1.0 - k)))
	Ink.brush(ci, xf, pts, 3.2, Ink.encre(), 1.0, 0.3)
	Ink.brush(ci, xf, pts, 1.8, Color("4c6a34"), 1.0, 0.3)
	for i in [3, 7, 11, 15, 18]:
		var a := -PI * 0.5 + (1.0 if i % 2 == 0 else -1.0) * 0.9
		K.leaf(ci, xf, pts[i], a, 5.0 + 3.0 * h1(i, seed), 3.0, lv, 0.1, 0.7)
	var fl := pts[12]
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		Ink.part(ci, xf, Ink.leaf(fl, a, 3.6 * p + 1.5, 2.6), {"clair": acc.lightened(0.25), "ombre": acc.darkened(0.2)}, 0.6, 1.0, 0.0)
	Ink.flat(ci, xf, Ink.oval(fl, 1.1, 1.1, 8), Color("f3d77a"))


# ---------------------------------------------------------------- identités du masque

const MBOIS := {"clair": Color("fbf6e8"), "ombre": Color("d6c6a6"), "reflet": Color.WHITE}


## Contour du masque selon l'identité (repère local, centre mc, rayon rm).
static func mask_shape(mc: Vector2, rm: float, kind: String) -> PackedVector2Array:
	var pts := PackedVector2Array()
	match kind:
		"feuille":
			# Une feuille : pointe en haut (le pétiole), pointe douce au menton, ventre plein, bord à peine ondulé.
			var n := 16
			var right := PackedVector2Array()
			var left := PackedVector2Array()
			for i in n + 1:
				var u := i / float(n)
				var y := lerpf(-rm * 1.15, rm * 1.05, u)
				var wd := rm * 0.95 * pow(sin(PI * pow(u, 0.85)), 0.7)
				var wob := 0.5 * sin(i * 2.1)
				right.append(mc + Vector2(rm * 0.08 + wd * 0.92 + wob, y))
				left.append(mc + Vector2(rm * 0.08 - wd * 1.05 - wob, y))
			pts.append_array(right)
			left.reverse()
			for i in range(1, left.size() - 1):
				pts.append(left[i])
		"graine":
			# Une graine : pointe en haut (là où elle germe), base ronde et pleine.
			for i in 24:
				var a := TAU * i / 24.0
				var d := Vector2(cos(a), sin(a))
				var r := Vector2(rm * 0.88, rm)
				if d.y < 0.0:
					r.x *= 1.0 - 0.42 * d.y * d.y
					r.y *= 1.0 + 0.2 * pow(-d.y, 3.0)
				else:
					r.x *= 1.0 - 0.12 * d.y * d.y
				r.x *= 1.0 + (0.06 if d.x < 0.0 else -0.04) * absf(d.x)
				pts.append(mc + d * r)
		_:
			for i in 24:
				var a := TAU * i / 24.0
				var d := Vector2(cos(a), sin(a))
				var r := Vector2(rm * 0.9, rm)
				if d.y > 0.0:
					r.x *= 1.0 - 0.22 * d.y * d.y
				r.x *= 1.0 + (0.06 if d.x < 0.0 else -0.04) * absf(d.x)
				pts.append(mc + d * r)
	return pts


## Le masque, avec son signe propre :
##   graine : fendu de haut en bas, la fente laisse passer la lueur de la branche ; une pousse sort de la
##            pointe. La fente s'allonge et se ramifie avec la progression (kintsugi de sève).
##   feuille : une nervure centrale fait l'arête du nez, des nervures latérales peintes ; pétiole enroulé.
##   cernes : les cernes d'un tronc coupé tournent autour d'un œil ; un cerne de plus à chaque palier.
static func mask_id(ci: CanvasItem, xf: Transform2D, mc: Vector2, rm: float, p: float, acc: Color, gl: Color, cast: float, kind: String, t: float) -> void:
	var mask := mask_shape(mc, rm, kind)
	var sm := smooth(mask, 2)
	opart(ci, xf, mask, MBOIS, 2.0, 17.0, 0, 0.1, 2)
	var u := xf.get_scale().abs().x
	var w := xf * sm
	if not Ink.mono:
		var cheek := Ink.oval(mc + Vector2(-rm * 0.6, rm * 0.05), rm * 0.5, rm * 1.0, 24)
		for poly in Geometry2D.intersect_polygons(w, xf * cheek):
			Ink._poly(ci, poly, Color(Color("b9a37e"), 0.4))
	var e1 := mc + Vector2(-rm * 0.14, -rm * 0.06)
	var e2 := mc + Vector2(rm * 0.5, -rm * 0.08)
	match kind:
		"graine":
			var k := clampf(p, 0.0, 1.0)
			var y_end := lerpf(-rm * 0.35, rm * 0.95, k)
			var crack := PackedVector2Array([mc + Vector2(rm * 0.1, -rm * 1.18)])
			# Fente franche : peu de brisures, un seul crochet entre les yeux.
			var xs := [0.16, 0.08, 0.2, 0.12, 0.17]
			var n := 4
			for i in range(1, n + 1):
				var v := i / float(n)
				var y := lerpf(-rm * 1.18, y_end, v)
				crack.append(mc + Vector2(rm * float(xs[i]), y))
			# Fente : encre, puis lueur au cœur (la couleur de la branche).
			_jag(ci, xf, crack, 1.7 + 0.9 * k, Ink.encre())
			if not Ink.mono:
				Ink.halo(ci, xf * crack[1], (3.0 + 3.0 * k) * u, gl, 0.4 + 0.5 * k + cast)
				_jag(ci, xf, crack, 0.7 + 0.6 * k, gl.lerp(Color.WHITE, 0.25))
			if k > 0.45:
				# Rameaux de la fente, comme une réparation d'or.
				for j in 2:
					var b0 := crack[2 + j]
					var sd := -1.0 if j == 0 else 1.0
					var br := PackedVector2Array([b0, b0 + Vector2(sd * rm * 0.18, rm * 0.08), b0 + Vector2(sd * rm * 0.3 * (k - 0.3), rm * 0.2)])
					_jag(ci, xf, br, 1.1, Ink.encre())
					_jag(ci, xf, br, 0.45, gl)
			# Pousse qui sort de la pointe.
			var tip := mc + Vector2(rm * 0.1, -rm * 1.16)
			var stem_top := tip + Vector2(-rm * 0.05, -rm * (0.18 + 0.28 * k))
			Ink.brush(ci, xf, PackedVector2Array([tip, tip.lerp(stem_top, 0.5) + Vector2(rm * 0.05, 0), stem_top]), 2.4, Ink.encre(), 1.0, 0.3)
			Ink.brush(ci, xf, PackedVector2Array([tip, tip.lerp(stem_top, 0.5) + Vector2(rm * 0.05, 0), stem_top]), 1.2, Color("6f8f45"), 1.0, 0.3)
			K.leaf(ci, xf, stem_top, -PI * 0.5 - 0.9, rm * (0.25 + 0.2 * k), rm * 0.16, K.leaves("aucun"), 0.08, 0.8)
			K.leaf(ci, xf, stem_top, -PI * 0.5 + 0.8, rm * (0.2 + 0.18 * k), rm * 0.14, K.leaves("aucun"), -0.08, 0.8)
			# Larme peinte : la seule peinture, à la couleur de la branche.
			Ink.brush(ci, xf, PackedVector2Array([e1 + Vector2(-rm * 0.06, rm * 0.2), e1 + Vector2(-rm * 0.04, rm * 0.42), e1 + Vector2(-rm * 0.08, rm * 0.62)]), 2.6, acc, 0.0, 0.0)
		"feuille":
			var top := mc + Vector2(rm * 0.05, -rm * 1.1)
			var chin := mc + Vector2(rm * 0.2, rm * 1.0)
			var vein := smooth(PackedVector2Array([top, mc + Vector2(rm * 0.2, -rm * 0.5), mc + Vector2(rm * 0.3, rm * 0.1), mc + Vector2(rm * 0.28, rm * 0.55), chin]), 3, false)
			Ink.brush(ci, xf, vein, 2.0, Color("a8946a"), 0.6, 0.0)
			Ink.brush(ci, xf, vein, 0.8, Color.WHITE, 0.4, 0.0)
			for j in 4:
				var q: Vector2 = vein[3 + j * 3]
				for sd: float in [-1.0, 1.0]:
					if j == 1:
						continue
					var l := rm * (0.55 - 0.08 * j) * (1.1 if sd < 0.0 else 0.75)
					var side := PackedVector2Array([q, q + Vector2(sd * l * 0.45, -l * 0.3), q + Vector2(sd * l * 0.8, -l * 0.75)])
					Ink.brush(ci, xf, side, 1.4, Color("b7a37f"), 0.8, 0.0)
			# La nervure du front prend la couleur de la branche.
			var vtop := PackedVector2Array()
			for i in 6:
				vtop.append(vein[i])
			Ink.brush(ci, xf, vtop, 2.4, acc, 0.6, 0.0)
			# Pétiole enroulé au sommet.
			var curl := PackedVector2Array()
			for i in 10:
				var a := -PI * 0.5 + i * 0.5
				var rr := rm * (0.28 - 0.022 * i)
				curl.append(top + Vector2(-rm * 0.02, -rm * 0.3) + Vector2(cos(a), sin(a)) * rr + Vector2(0, rm * 0.28 * (1.0 - i / 9.0)))
			Ink.brush(ci, xf, curl, 3.0, Ink.encre(), 1.0, 0.0)
			Ink.brush(ci, xf, curl, 1.6, Color("8a6a4a"), 1.0, 0.0)
		"cernes":
			# Cernes autour de l'œil arrière ; un cerne par palier, légèrement ondulés.
			var nr := 2 + roundi(4.0 * p)
			for j in nr:
				var r := rm * (0.32 + 0.17 * j)
				var ring := PackedVector2Array()
				for i in 41:
					var a := TAU * i / 40.0
					var rr := r * (1.0 + 0.04 * sin(a * 3.0 + j * 1.7))
					ring.append(e1 + Vector2(cos(a) * rr * 1.05, sin(a) * rr * 0.95))
				var segs := PackedVector2Array()
				for q in ring:
					if Geometry2D.is_point_in_polygon(xf * q, w):
						segs.append(q)
					elif segs.size() > 2:
						Ink.brush(ci, xf, segs, 1.5 if j % 2 == 0 else 1.0, Color("9c8660"), 0.0, 0.0)
						segs = PackedVector2Array()
					else:
						segs = PackedVector2Array()
				if segs.size() > 2:
					Ink.brush(ci, xf, segs, 1.5 if j % 2 == 0 else 1.0, Color("9c8660"), 0.0, 0.0)
			# Fente radiale du bois sec, et la couleur de la branche dans le dernier cerne.
			Ink.brush(ci, xf, PackedVector2Array([e1 + Vector2(rm * 0.1, rm * 0.25), e1 + Vector2(rm * 0.2, rm * 0.55), e1 + Vector2(rm * 0.18, rm * 0.95)]), 1.8, Color("8a7650"), 0.6, 0.0)
			# Le cœur des cernes (autour de l'œil) prend la couleur de la branche.
			var heart := PackedVector2Array()
			for i in 25:
				var a := TAU * i / 24.0
				heart.append(e1 + Vector2(cos(a) * rm * 0.24, sin(a) * rm * 0.2))
			Ink.brush(ci, xf, heart, 1.8, acc, 1.0, 1.0)
	K.slit(ci, xf, e1, -0.22, 8.0 + 1.0 * p, 4.4, gl, 0.6 + 0.6 * p + cast)
	K.slit(ci, xf, e2, -0.34, 5.2, 3.4, gl, 0.6 + 0.6 * p + cast)
	for q: Vector3 in [Vector3(e1.x, e1.y, 8.0), Vector3(e2.x, e2.y, 5.2)]:
		var c0 := Vector2(q.x, q.y - 2.6)
		Ink.brush(ci, xf, PackedVector2Array([c0 + Vector2(-q.z * 0.5, 1.0), c0 + Vector2(0, -0.6), c0 + Vector2(q.z * 0.5, 0.2)]), 1.0, Color(Color("a8946a"), 0.7), 0.0, 0.0)


## Fente à arêtes vives (pas de lissage) : demi-largeur hw au départ, effilée jusqu'à la pointe.
static func _jag(ci: CanvasItem, xf: Transform2D, pts: PackedVector2Array, hw: float, col: Color) -> void:
	if Ink.mono or pts.size() < 2:
		return
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var v := i / float(n - 1)
		var d := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized().orthogonal()
		var wv := hw * (1.0 - 0.85 * v) * (1.25 if i % 2 == 1 else 0.85)
		left.append(pts[i] + d * wv)
		right.append(pts[i] - d * wv)
	right.reverse()
	left.append_array(right)
	Ink._poly(ci, xf * left, Ink.shade(col) if col != Ink.encre() else col)

## Porte-Graine : l'« Esprit masqué ». Un petit esprit de la forêt sous un masque de bois clair en forme de
## graine, fendu du front vers le menton (la lueur de la branche passe par la fente, une pousse sort de la
## pointe ; la fente s'allonge et se ramifie avec la progression). Dessin « Galet de mousse » (30/11) :
## capuche ronde, cape en cloche, encre à pression et modelé doux (organique.gd), aucune forme répétée à
## l'identique. Le corps reste le même ; la TENUE suit les branches prises (mêlées dans un build hybride)
## et l'ARME suit la forme d'attaque et les modifications d'attaque prises (arme.gd).
##
## Tenue, par branche (la force de chaque trait = part de la branche × progression) :
##   Ronce  : cape vert sombre à ourlet en épines, liane de ronce et baies, épaulière d'épines, couronne
##            d'épines sur la capuche.
##   Sève   : cape à ourlet en pétales, veines lumineuses, traîne de pétales translucides, collerette de
##            pétales, bois à pointes lumineuses.
##   Racine : cape lourde d'écorce et de mousse, racines qui pendent, épaulière d'écorce, racines
##            enroulées aux jambes.
##   Vent   : cape de plumes en rangs, double écharpe, mantelet de plumes, plumes sur la capuche.
##   Spore  : chapeau-champignon à pois sur la capuche, cape à lamelles et pois, fils de mycélium.
##   Aube   : ailes de phalène dans le dos, auréole derrière la tête, éclats de verre aux épaules,
##            liseré doré.
##
## Pose : t, walk, moving, look, hit, cast ; voie {branche: poids} ou build ; evol (0 → 1) ou stade ;
## forme (data/attack.json › forms) ; mods (liste de data/attack.json › mods) ; masque (masque d'avant
## porté à la place de la graine fendue, masques_avant.gd ; "" : celui du build).
extends RefCounted

const Ink = preload("res://scripts/creature_art/ink.gd")
const K = preload("res://scripts/creature_art/heros/commun.gd")
const Arme = preload("res://scripts/creature_art/heros/arme.gd")
const Sylve = preload("res://scripts/creature_art/heros/sylve.gd")
const O = preload("res://scripts/creature_art/heros/organique.gd")
const MasquesAvant = preload("res://scripts/creature_art/heros/masques_avant.gd")

const HEIGHT := 56.0
const BRANCHES := ["ronce", "seve", "racine", "vent", "spore", "aube"]
## Forme d'attaque de la branche, quand la pose n'en donne pas.
const FORME_DE := {"ronce": "fouet", "seve": "perle", "racine": "massue", "vent": "lame", "spore": "spore_lobee", "aube": "rayon"}
const BARK := {"clair": Color("a27c56"), "ombre": Color("5e4430"), "reflet": Color("d8b88a")}
const BONE := {"clair": Color("e6d2a8"), "ombre": Color("a8946a")}
const MASQUE := {"clair": Color("fbf6e8"), "ombre": Color("d6c6a6"), "reflet": Color.WHITE}


static func weights(o: Dictionary) -> Dictionary:
	var w: Dictionary = {}
	if o.has("voie"):
		w = o["voie"]
	elif o.get("build", "aucun") != "aucun":
		w = {o["build"]: 1.0}
	var tot := 0.0
	for b in w:
		tot += float(w[b])
	var out := {}
	for b in BRANCHES:
		out[b] = float(w.get(b, 0.0)) / tot if tot > 0.0 else 0.0
	return out


static func draw(ci: CanvasItem, feet: Vector2, h: float, o := {}) -> void:
	var t: float = o.get("t", 0.0)
	var walk: float = o.get("walk", 0.0)
	var mv: float = o.get("moving", 0.0)
	var look: float = o.get("look", 0.0)
	var cast: float = o.get("cast", 0.0)
	var p := K.progress(o)
	var w := weights(o)
	var dom := "aucun"
	var sec := ""
	var best := 0.0
	for b in BRANCHES:
		if w[b] > best:
			best = w[b]
			dom = b
	for b in BRANCHES:
		if b != dom and w[b] >= 0.25 and (sec == "" or w[b] > w[sec]):
			sec = b
	var s := {}
	for b in BRANCHES:
		s[b] = w[b] * p
	var flip := cos(look) < 0.0
	# Couches (cuisson en jeu, hero_bake.gd) : « corps » sans le bras ni l'arme, « bras » le bras et
	# l'arme seuls, dans le repère immobile du corps (le moteur y rejoue le rebond et la visée).
	var couche: String = o.get("couche", "")
	var corps := couche != "bras"
	var bras := couche != "corps"
	Ink.flash = o.get("hit", 0.0)
	var base := Ink.frame(feet, h * (0.62 + 0.38 * p), flip)
	var u := absf(base.get_scale().y)
	var acc := K.accent(dom)
	var gl := K.glow(dom)
	var lv := K.leaves(dom)
	var dark := {"clair": lv["ombre"], "ombre": lv["ombre"].darkened(0.35), "reflet": lv["clair"]}
	if corps:
		K.aura(ci, base, t, p, acc)
		Ink.ground_shadow(ci, base, Vector2.ZERO, 18.0 + 8.0 * p)
	var g := geom(p, s["racine"])
	var legl: float = g["legl"]
	var top: float = g["top"]
	var rm: float = g["rm"]
	var sh: float = g["sh"]
	var hem: float = g["hem"]
	# Respiration : le masque se soulève un peu, la cape non (pas un simple rebond d'un bloc).
	var breath := sin(t * TAU / 3.2)
	var bob := sin(t * TAU / 2.4) * 1.2 - absf(sin(walk)) * 3.0 * mv
	if couche == "bras":
		bob = 0.0
		mv = 0.0
		breath = 0.0
	var xf := base * Transform2D(0.06 * mv, Vector2.ONE, 0.0, Vector2(0, bob))
	var mc: Vector2 = g["mask"] - Vector2(0, breath * 0.6)
	var sway := sin(t * 1.7)
	var cpal := {"clair": lv["ombre"].lightened(0.14), "ombre": lv["ombre"].darkened(0.38), "reflet": lv["clair"]}
	var tipf := func(q: Vector2, a: float, j: int) -> void:
		_tip(ci, xf, q, a, dom, acc, gl, p, t, j)
	if corps:
		# --- Derrière ---
		if s["aube"] > 0.1:
			_wings(ci, xf, Vector2(-2, top + 8.0), s["aube"], t)
		if s["seve"] > 0.1:
			for j in 3:
				var a := PI * (0.62 + j * 0.06) + 0.06 * sin(t * 1.5 + j)
				K.leaf(ci, xf, Vector2(-4, top + 10.0), a, (16.0 + 30.0 * s["seve"]) * (1.0 - j * 0.18), 9.0, {"clair": Color(Art.ec("seve", "clair"), 0.8), "ombre": Color(Art.ec("seve"), 0.65), "reflet": Color.WHITE}, 0.04 + 0.03 * j, 0.8)
		if s["spore"] > 0.1:
			for j in 5:
				var x: float = -hem * 0.8 + j * 4.0
				Ink.tendril(ci, xf, Vector2(x, -legl + 4.0), PI * 0.5 + 0.2, 6.0 + 10.0 * s["spore"], 1.2, 1.0, Color("e2d0f2"), sin(t * 1.3 + j))
		# Écharpe(s) : couleur de la branche secondaire (un hybride se lit à l'écharpe) ; l'onde part du cou
		# et le bout traîne derrière.
		if p > 0.15:
			var acc2 := K.accent(sec) if sec != "" else acc
			var ns := 2 if s["vent"] > 0.3 else 1
			for k2 in ns:
				var sl := (10.0 + 52.0 * p) * (1.0 - k2 * 0.25)
				var sc := PackedVector2Array()
				for i in 9:
					var k := i / 8.0
					sc.append(Vector2(-2.0 - sl * 0.8 * k, top + 4.0 + k2 * 3.0 + sin(k * 3.2 - t * 2.4 + k2) * 4.5 * k * k + sl * (0.55 - 0.25 * s["vent"]) * k * k))
				Ink.brush(ci, xf, sc, 8.8, Ink.encre(), 1.0, 0.0)
				Ink.brush(ci, xf, sc, 6.4, acc2.lerp(K.CREME, 0.15 + 0.2 * k2), 1.0, 0.0)
				Ink.brush(ci, xf, sc, 2.0, acc2.lerp(K.CREME, 0.5), 0.6, 0.0)
				if s["vent"] > 0.3:
					for i in [4, 6, 8]:
						K.leaf(ci, xf, sc[i], PI * 0.75 + 0.3 * sin(t * 2.0 + i), 7.0, 3.4, {"clair": Color("e8f2fa"), "ombre": Color("8fb4e0")}, 0.04, 0.8)
		if p > 0.25:
			O.branch(ci, xf, mc + Vector2(-rm * 0.5, -rm * 0.72), -PI * 0.5 - 0.7, 8.0 + 24.0 * p, -0.5, 3.2 + 1.2 * p, 14.7, true, tipf)
		if s["aube"] > 0.1 and not Ink.mono:
			# Auréole derrière la tête.
			var ring := Ink.oval(mc + Vector2(-3, -2), rm * (1.4 + 0.2 * s["aube"]), rm * (1.4 + 0.2 * s["aube"]), 48)
			ring.append(ring[0])
			ci.draw_polyline(xf * ring, Color(Art.FEUILLES_BUILD["aube"]["accent"], 0.9 * s["aube"]), 2.2 * u, true)
			Ink.halo(ci, xf * (mc + Vector2(-3, -2)), rm * 1.6 * u, Art.ec("lumiere"), 0.6 * s["aube"])
		# Capuche ronde qui enveloppe le masque, pointe molle qui retombe en arrière.
		O.opart(ci, xf, _hood(mc, rm, sway - 1.5 * mv), dark, 2.0, 4.7, 2, 0.25)
		# Jambes courtes, pieds-racines.
		var sw := sin(walk) * 6.0 * mv
		for j in 2:
			var x := (3.0 if j == 0 else -4.0)
			var f := Vector2(x + (sw if j == 0 else -sw), 0)
			var pts := PackedVector2Array([Vector2(x, -legl - 3), Vector2(x + 1.2, -legl * 0.45), f + Vector2(0.4, -2)])
			var lw: float = 6.8 + 1.5 * s["racine"]
			Ink.brush(ci, xf, pts, lw, Ink.encre(), 1.0, 1.0)
			Ink.brush(ci, xf, pts, lw - 2.2, Color("5b4636") if j == 0 else Color("3f3026"), 1.0, 1.0)
			if s["racine"] > 0.2:
				for k in 3:
					var q := Vector2(x + 0.5, -legl * (0.25 + k * 0.22))
					Ink.brush(ci, xf, PackedVector2Array([q + Vector2(-3, -1), q + Vector2(3, 1.5)]), 1.6, Art.ec("racine"), 1.0, 1.0)
			var foot := PackedVector2Array([f + Vector2(-3.5, -0.5), f + Vector2(-2.5, -3.6), f + Vector2(1.5, -4.0), f + Vector2(5.5, -1.6), f + Vector2(5.0, 0.4), f + Vector2(-0.5, 0.6)])
			O.opart(ci, xf, foot, {"clair": Color("6a5240"), "ombre": Color("3f3026")}, 1.0, 3.7 + j, 0, 0.0)
			if j == 0:
				Ink.brush(ci, xf, PackedVector2Array([f + Vector2(4.5, -0.2), f + Vector2(7.5, 0.6), f + Vector2(9.0, 0.2)]), 1.0, Color("3f3026"), 1.0, 0.0)
		# --- Cape en cloche ---
		var cape := _cape_bell(top, legl, sh * (1.0 + 0.025 * breath), hem, p, dom, sway, t, mv)
		O.opart(ci, xf, cape, cpal, 2.2, 5.7, 6, 0.3, 1)
		# Plis : courbes, de longueurs inégales, qui partent du cou et s'ouvrent vers l'ourlet.
		for j in 4:
			var x0 := -sh * 0.5 + j * sh * 0.32
			var x1 := lerpf(-hem * 0.9, hem * 0.7, j / 3.0) + sway * 1.5 * (j / 3.0)
			var y1 := -legl - 2.0 - 5.0 * O.h1(j, 3.7)
			var fold := PackedVector2Array([Vector2(x0, top + 9.0 + 3.0 * O.h1(j + 2, 3.7)), Vector2(lerpf(x0, x1, 0.5) - 1.5, lerpf(top, y1, 0.55)), Vector2(x1, y1)])
			Ink.brush(ci, xf, fold, 1.4 if j != 1 else 1.0, cpal["ombre"].darkened(0.25), 0.0, 0.0)
		# Plastron : amande crème qui épouse la cape, deux plis.
		var bot := -legl + 2.0
		var opn := PackedVector2Array([Vector2(0.5, top + 5.0), Vector2(5.5, top + 6.0), Vector2(hem * 0.42, lerpf(top, bot, 0.6)), Vector2(hem * 0.5 + sway, bot), Vector2(hem * 0.12, bot + 1.5), Vector2(-hem * 0.12, bot), Vector2(-1.5, lerpf(top, bot, 0.45))])
		O.opart(ci, xf, opn, {"clair": K.CREME, "ombre": K.CREME.darkened(0.2), "reflet": Color.WHITE}, 1.0, 7.7, 1, 0.2, 3)
		for j in 2:
			var x0 := 1.5 + j * 3.5
			Ink.brush(ci, xf, PackedVector2Array([Vector2(x0, top + 12.0), Vector2(x0 + hem * 0.08 + j, lerpf(top, bot, 0.6)), Vector2(x0 + hem * 0.12 + j * 2.0, bot - 2.0)]), 1.0, Color(K.CREME.darkened(0.3), 0.7), 0.0, 0.0)
		# Ourlet teint : les dents de la cape prennent la couleur de la branche, en ton sourd.
		var band := PackedVector2Array()
		var yl := -legl + 4.3
		for i in 13:
			var k := i / 12.0
			band.append(Vector2(lerpf(hem * 1.6, -hem * 1.8, k), yl + sin(k * 7.0 + 3.7) * 1.2 + sway * k))
		band.append(Vector2(-hem * 1.8, 40.0))
		band.append(Vector2(hem * 1.6, 40.0))
		var hc: Color = acc if dom != "aube" else Art.c("or")
		if not Ink.mono:
			for poly in Geometry2D.intersect_polygons(cape, band):
				O.fill_soft(ci, xf * poly, {"clair": hc.lerp(lv["ombre"], 0.35), "ombre": hc.lerp(lv["ombre"], 0.62)}, 1.0, 0.0)
		_cape_overlay(ci, xf, top, legl, hem, s, t, cpal)
		_shoulders(ci, xf, Vector2(0, top + 3.0), sh, p, dom, s, lv, dark, t, sway)
		if sec != "" and s[sec] > 0.15:
			_shoulders(ci, xf, Vector2(-2, top + 6.0), sh * 0.8, p * 0.6, sec, s, K.leaves(sec), {"clair": K.leaves(sec)["ombre"], "ombre": K.leaves(sec)["ombre"].darkened(0.3)}, t, sway)
		# Fermoir en graine de bois au col.
		O.opart(ci, xf, Ink.oval(Vector2(3.2, top + 6.5), 2.2, 2.8, 10), BARK, 0.9, 9.7, 0, 0.0, 2)
		Ink.brush(ci, xf, PackedVector2Array([Vector2(3.2, top + 4.2), Vector2(3.4, top + 8.8)]), 0.7, Color("3f3026"), 0.0, 0.0)
		# Cœur sur la poitrine : veines inégales, la lueur bat avec la respiration.
		var core: Vector2 = g["core"]
		if p > 0.3:
			var k := (p - 0.3) / 0.7
			if not Ink.mono:
				for i in 5:
					var a := -PI * 0.5 + (i - 2) * 0.7 + 0.15 * O.h1(i, 3.7)
					var vl := 12.0 * k * (0.7 + 0.5 * O.h1(i + 4, 3.7))
					var vein := PackedVector2Array([core, core + Vector2.from_angle(a) * vl * 0.5 + Vector2(1, 2), core + Vector2.from_angle(a + 0.3) * vl])
					Ink.brush(ci, xf, vein, 1.2, Color(gl, 0.8 * k), 1.0, 0.0)
				Ink.halo(ci, xf * core, 8.0 * u * (0.6 + k), gl, (0.8 + k) * (0.85 + 0.15 * breath))
			O.opart(ci, xf, Ink.oval(core, 2.6 + 1.6 * k, 3.2 + 1.8 * k, 12), {"clair": gl, "ombre": gl.darkened(0.3), "reflet": Color.WHITE}, 1.0, 8.7, 0, 0.0, 2)
		# --- Masque : la graine fendue, ou un masque d'avant porté (cosmétique, masques_avant.gd) ---
		var avant: String = o.get("masque", "")
		if Masques.is_cycle(avant):
			# Le masque d'un cycle d'avant (masques.gd › cycle_look) : la graine fendue d'alors, réparée à l'or.
			draw_cycle_mask(ci, xf, mc, rm, Masques.cycle_look(avant), cast)
		elif avant != "":
			MasquesAvant.draw(ci, xf, mc, rm, avant, {"t": t, "glow": 0.55 + 0.45 * cast})
		else:
			_mask(ci, xf, mc, rm, p, acc, gl, cast)
		_headgear(ci, xf, mc, rm, s, dom, lv, t, sway, p)
		if avant == "" and p > 0.25 and s["spore"] < 0.5:
			O.branch(ci, xf, mc + Vector2(rm * 0.3, -rm * 0.85), -PI * 0.5 + 0.35, 10.0 + 28.0 * p, 0.45, 3.6 + 1.4 * p, 24.7, false, tipf)
	if bras:
		# --- Arme : une vraie arme par forme d'attaque, animée par « a » (0 → 1 : une attaque ; < 0 : repos) ---
		var forme: String = o.get("forme", "graine" if dom == "aucun" or p < 0.3 else FORME_DE[dom])
		var mods: Array = o.get("mods", [])
		var a: float = o.get("a", -1.0)
		var sp: Vector2 = g["shoulder"]
		var hand := Arme.pose(forme, sp, top, p, a, t)
		var c := {"p": p, "t": t, "u": u, "acc": acc, "gl": gl, "lv": lv, "a": a, "vol": o.get("vol", true)}
		# Visée : le bras et l'arme pivotent autour de l'épaule vers la cible (vers le haut : négatif).
		var vise: float = o.get("vise", 0.0)
		if vise != 0.0:
			xf = xf * Transform2D(vise, sp - sp.rotated(vise))
		var devant: bool = Arme.DEVANT.has(forme)
		var armed := {}
		if not devant:
			armed = Arme.draw(ci, xf, hand, forme, mods, c)
		# Bras : manche dans l'étoffe de la cape, poignet crème, main en moufle de bois.
		var elbow := sp.lerp(hand, 0.5) + (hand - sp).orthogonal().normalized() * -2.5
		var sleeve := PackedVector2Array([sp, elbow, hand])
		Ink.brush(ci, xf, sleeve, 9.6, Ink.encre(), 1.0, 0.7)
		Ink.brush(ci, xf, sleeve, 7.2, cpal["clair"], 1.0, 0.7)
		Ink.brush(ci, xf, PackedVector2Array([sp, elbow]), 1.6, cpal["reflet"], 0.3, 0.0)
		var cuff := hand + (sp - hand).normalized() * 3.2
		Ink.part(ci, xf, Ink.oval(cuff, 3.4, 3.0, 10, (hand - sp).angle()), {"clair": K.CREME, "ombre": K.CREME.darkened(0.2)}, 0.8, 1.0, 0.0)
		O.opart(ci, xf, Ink.oval(hand + Vector2(0.4, 0.2), 3.2, 2.8, 8), {"clair": Color("6a5240"), "ombre": Color("3f3026")}, 1.0, 9.7, 0, 0.0)
		if devant:
			armed = Arme.draw(ci, xf, hand, forme, mods, c)
		Arme.ornaments(ci, armed)
	if corps:
		# Feuilles-glyphes en orbite, à maturité (orbites inégales).
		if p > 0.7 and not Ink.mono and K.glyphes:
			var k := (p - 0.7) / 0.3
			for i in 3:
				var ga := t * (1.0 + 0.15 * i) + i * TAU / 3.0
				var q := Vector2(cos(ga) * (hem + 10.0 + 4.0 * i), top + 10.0 + i * 4.0 + sin(ga) * (7.0 + 2.0 * i))
				Ink.halo(ci, xf * q, 6.0 * u, gl, k)
				Ink.flat(ci, xf, Ink.leaf(q + Vector2(-3, 0), ga + PI * 0.5, 7.0, 3.6, 0.06), Color(gl.lerp(Color.WHITE, 0.3), k), 0.6)


## Proportions (unités locales, pieds en 0) : jambes courtes, corps en cloche, grosse tête ronde.
static func geom(p: float, racine := 0.0) -> Dictionary:
	var legl := 7.0 + 9.0 * p
	var ch := 33.0 + 29.0 * p
	var top := -legl - ch
	var rm := 18.5 - 2.0 * p
	var sh: float = 9.0 + 5.0 * p + 3.0 * racine
	var hem: float = (15.0 + 12.0 * p + 4.0 * racine) * 1.08
	return {"legl": legl, "top": top, "rm": rm, "sh": sh, "hem": hem, "mask": Vector2(3.0, top - rm * 0.5), "core": Vector2(4.0, top + 16.0 + 6.0 * p), "shoulder": Vector2(sh - 3.0, top + 6.0)}


## Repères du dessin (unités locales, pieds en 0, regard vers +x) : centre du masque, cœur, épaule,
## haut du corps, et le facteur d'échelle du repère (h × facteur = px pour 100 unités).
static func anchors(o: Dictionary) -> Dictionary:
	var p := K.progress(o)
	var g := geom(p, weights(o)["racine"] * p)
	return {"mask": g["mask"], "rm": g["rm"], "core": g["core"], "shoulder": g["shoulder"], "top": g["top"], "scale": 0.62 + 0.38 * p}


## Capuche : ronde, elle enveloppe le masque ; sa pointe molle retombe en arrière et suit le vent.
static func _hood(mc: Vector2, rm: float, sway: float) -> PackedVector2Array:
	var hood := PackedVector2Array()
	var hc := mc + Vector2(-3.5, -1.0)
	for i in 18:
		var a := TAU * i / 18.0
		var rr := rm * (1.24 + 0.04 * sin(a * 3.0 + 1.0))
		var q := hc + Vector2(cos(a) * rr * 1.02, sin(a) * rr)
		var tip := clampf(1.0 - absf(wrapf(a - (-PI * 0.72), -PI, PI)) / 0.6, 0.0, 1.0)
		q += Vector2(-1.0, -0.35) * tip * tip * rm * (0.55 + 0.1 * sway)
		hood.append(q)
	return hood


## Cape en cloche : épaules rondes, flancs galbés, dos plus ample que l'avant (3/4), ourlet qui ondule
## avec retard ; la découpe des dents dit la branche, toujours inégale.
static func _cape_bell(top: float, legl: float, sh: float, hem: float, p: float, dom: String, sway: float, t: float, trail := 0.0) -> PackedVector2Array:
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
	var n := nt * 7
	for i in range(1, n):
		var k := i / float(n)
		var x := lerpf(hem, back, k)
		var y := yb + sway * k * 2.0 + sin(k * 5.0 - t * 1.6) * 0.9 * k
		var ph := fposmod(k * nt, 1.0)
		var ti := floori(k * nt)
		var dd := depth * (0.45 + 1.0 * O.h1(ti, 3.7))
		var sk := pow(ph, 0.8 + 0.5 * O.h1(ti + 3, 3.7))
		match dom:
			"ronce", "aucun":
				# Feuille de ronce : ventre arrondi, petite pointe au bout.
				y += dd * (0.62 * sin(PI * sk) + 0.38 * pow(sin(PI * sk), 6.0))
			"vent":
				# Plume : pointe effilée qui part vers l'arrière.
				y += dd * pow(sin(PI * sk), 1.4)
				x -= 2.0 * sin(PI * ph)
			"aube":
				# Liseré d'éclats : dents fines et nettes.
				y += dd * pow(sin(PI * sk), 2.2)
			_:
				# Pétales, écorce, lamelles : festons arrondis.
				y += dd * sin(PI * ph)
		# En marche, le bas de la cape traîne derrière et se soulève un peu (le dos plus que l'avant).
		x -= trail * (2.0 + 4.0 * k)
		y -= trail * 1.5 * k
		cape.append(Vector2(x, y))
	cape.append(Vector2(back + sway - trail * 6.5, yb - 1.0 - trail * 1.5))
	cape.append(Vector2(-hem * 1.05 + 0.6 * sway, lerpf(y0, yb, 0.62)))
	cape.append(Vector2(lerpf(-sh, -hem, 0.6) - 2.0, lerpf(y0, yb, 0.3)))
	cape.append(Vector2(-sh * 1.3, y0 + 4.5))
	return cape


## Pointes des bois : baies de ronce en grappes inégales ; les autres branches comme avant (sylve.gd).
static func _tip(ci: CanvasItem, xf: Transform2D, q: Vector2, a: float, dom: String, acc: Color, gl: Color, p: float, t: float, j: int) -> void:
	var k := clampf((p - 0.25) / 0.75, 0.0, 1.0)
	if dom == "ronce":
		for i in 2 + int(j == 9):
			var r := (1.8 + 1.1 * k) * (1.0 - 0.22 * i)
			var qq := q + Vector2.from_angle(a + 1.6 * i - 0.8) * (r * 1.1 * i)
			O.opart(ci, xf, Ink.oval(qq, r, r * 0.92, 10), {"clair": acc, "ombre": acc.darkened(0.45), "reflet": Color.WHITE}, 0.8, j * 3.0 + i, 0, 0.0, 2)
	else:
		Sylve._tip(ci, xf, q, a, dom, acc, gl, k, t)


## Masque « graine fendue » : bois clair en forme de graine, pointe en haut (là où elle germe). Une fente
## le traverse du front vers le menton et laisse passer la lueur de la branche ; elle s'allonge avec la
## progression puis se ramifie (deux rameaux au plus). Une pousse sort de la pointe. Une seule larme peinte,
## à la couleur de la branche. Toujours des fentes pour les yeux, jamais de sourcils ni d'yeux ronds.
static func mask_shape(mc: Vector2, rm: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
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
	return pts


## Le masque du héros seul, comme il était à la fin d'un cycle (masques.gd › cycle_look : voie, evol) : la
## graine fendue de sa branche dominante et de son palier, sa fente réparée à l'or (le cycle l'a refermée).
## Posé au sanctuaire de la Graine (masques_graine.gd) ou porté (cosmétique).
static func draw_cycle_mask(ci: CanvasItem, xf: Transform2D, mc: Vector2, rm: float, look: Dictionary, cast := 0.0) -> void:
	var w := weights(look)
	var dom := "aucun"
	var best := 0.0
	for b in BRANCHES:
		if w[b] > best:
			best = w[b]
			dom = b
	_mask(ci, xf, mc, rm, K.progress(look), K.accent(dom), K.glow(dom), cast, true)


## mend : la fente est réparée à l'or (masque d'un cycle fini), quelle que soit la progression.
static func _mask(ci: CanvasItem, xf: Transform2D, mc: Vector2, rm: float, p: float, acc: Color, gl: Color, cast: float, mend := false) -> void:
	var mask := mask_shape(mc, rm)
	O.opart(ci, xf, mask, MASQUE, 2.0, 17.0, 0, 0.1, 2)
	var u := xf.get_scale().abs().x
	var e1 := mc + Vector2(-rm * 0.14, -rm * 0.06)
	var e2 := mc + Vector2(rm * 0.5, -rm * 0.08)
	if not Ink.mono:
		# Joue fuyante (3/4) : un croissant d'ombre chaude côté arrière.
		var w := xf * O.smooth(mask, 2)
		for poly in Geometry2D.intersect_polygons(w, xf * Ink.oval(mc + Vector2(-rm * 0.6, rm * 0.05), rm * 0.5, rm * 1.0, 24)):
			Ink._poly(ci, poly, Color(Color("b9a37e"), 0.4))
		# Veinure du bois : deux fils pâles qui suivent le bombé.
		for j in 2:
			var y := -rm * (0.62 - 0.5 * j)
			Ink.brush(ci, xf, PackedVector2Array([mc + Vector2(-rm * 0.55, y + 2.0), mc + Vector2(-rm * 0.3, y - 0.5), mc + Vector2(-rm * 0.05, y + 0.5)]), 0.7, Color(Color("c9b48e"), 0.5), 0.0, 0.0)
	# La fente : franche, peu de brisures, elle descend avec la progression.
	var k := clampf(p, 0.0, 1.0)
	var y_end := lerpf(-rm * 0.35, rm * 0.95, k)
	var xs := [0.1, 0.16, 0.08, 0.2, 0.12]
	var crack := PackedVector2Array()
	for i in 5:
		crack.append(mc + Vector2(rm * float(xs[i]), lerpf(-rm * 1.18, y_end, i / 4.0)))
	O.jag(ci, xf, crack, 1.7 + 0.9 * k, Ink.encre())
	if not Ink.mono:
		Ink.halo(ci, xf * crack[1], (3.0 + 3.0 * k) * u, gl, 0.4 + 0.5 * k + cast)
	O.jag(ci, xf, crack, 0.7 + 0.6 * k, Color("e0b84e") if mend else gl.lerp(Color.WHITE, 0.25))
	if k > 0.45 or mend:
		# Deux rameaux, comme une réparation d'or.
		for j in 2:
			var b0 := crack[2 + j]
			var sd := -1.0 if j == 0 else 1.0
			var br := PackedVector2Array([b0, b0 + Vector2(sd * rm * 0.18, rm * 0.08), b0 + Vector2(sd * rm * 0.3 * (maxf(k - 0.3, 0.3) if mend else k - 0.3), rm * 0.2)])
			O.jag(ci, xf, br, 1.1, Ink.encre())
			O.jag(ci, xf, br, 0.45, gl)
	# La pousse qui sort de la pointe grandit avec le héros.
	var tip := mc + Vector2(rm * 0.1, -rm * 1.16)
	var stem_top := tip + Vector2(-rm * 0.05, -rm * (0.18 + 0.28 * k))
	var stem := PackedVector2Array([tip, tip.lerp(stem_top, 0.5) + Vector2(rm * 0.05, 0), stem_top])
	Ink.brush(ci, xf, stem, 2.4, Ink.encre(), 1.0, 0.3)
	Ink.brush(ci, xf, stem, 1.2, Color("6f8f45"), 1.0, 0.3)
	K.leaf(ci, xf, stem_top, -PI * 0.5 - 0.9, rm * (0.25 + 0.2 * k), rm * 0.16, K.leaves("aucun"), 0.08, 0.8)
	K.leaf(ci, xf, stem_top, -PI * 0.5 + 0.8, rm * (0.2 + 0.18 * k), rm * 0.14, K.leaves("aucun"), -0.08, 0.8)
	# Larme peinte sous l'œil, à la couleur de la branche.
	Ink.brush(ci, xf, PackedVector2Array([e1 + Vector2(-rm * 0.06, rm * 0.2), e1 + Vector2(-rm * 0.04, rm * 0.42), e1 + Vector2(-rm * 0.08, rm * 0.62)]), 2.6, acc, 0.0, 0.0)
	K.slit(ci, xf, e1, -0.22, 8.0 + 1.0 * p, 4.4, gl, 0.6 + 0.6 * p + cast)
	K.slit(ci, xf, e2, -0.34, 5.2, 3.4, gl, 0.6 + 0.6 * p + cast)
	# Paupière d'ombre au-dessus des fentes : le masque a un relief.
	for q: Vector3 in [Vector3(e1.x, e1.y, 8.0), Vector3(e2.x, e2.y, 5.2)]:
		var c0 := Vector2(q.x, q.y - 2.6)
		Ink.brush(ci, xf, PackedVector2Array([c0 + Vector2(-q.z * 0.5, 1.0), c0 + Vector2(0, -0.6), c0 + Vector2(q.z * 0.5, 0.2)]), 1.0, Color(Color("a8946a"), 0.7), 0.0, 0.0)


static func _cape_overlay(ci: CanvasItem, xf: Transform2D, top: float, legl: float, hem: float, s: Dictionary, t: float, cpal: Dictionary) -> void:
	for x: float in [-5.0, 4.0]:
		Ink.brush(ci, xf, PackedVector2Array([Vector2(x * 0.5, top + 8.0), Vector2(x, (top - legl) * 0.5), Vector2(x * 1.5, -legl)]), 1.2, cpal["ombre"].darkened(0.1))
	if s["ronce"] > 0.15:
		var a := Vector2(-hem * 0.8, -legl - 2.0)
		var b := Vector2(hem * 0.2, top + 10.0)
		var pts := PackedVector2Array()
		for i in 9:
			var k := i / 8.0
			pts.append(a.lerp(b, k) + Vector2(0, sin(k * 9.0) * 2.0))
		Ink.brush(ci, xf, pts, 3.6, Ink.encre(), 1.0, 1.0)
		Ink.brush(ci, xf, pts, 2.2, Color("6b2a40"), 1.0, 1.0)
		for i in [2, 4, 6]:
			Ink.part(ci, xf, Ink.thorn(pts[i], -PI * 0.6 + (i % 4) * 0.6, 3.6 * s["ronce"] + 1.0, 1.8), {"clair": Art.bc("os"), "ombre": Art.bc("os").darkened(0.3)}, 0.6, 1.0, 0.0)
		for i in roundi(3.0 * s["ronce"]):
			Ink.part(ci, xf, Ink.oval(pts[1 + i * 3] + Vector2(1, 3), 2.0, 2.0, 10), {"clair": Color("d4485a"), "ombre": Color("7a1e30"), "reflet": Color.WHITE}, 0.7)
	if s["racine"] > 0.15:
		for q: Vector3 in [Vector3(-hem * 0.5, top + 14.0, 5.0), Vector3(-hem * 0.2, (top - legl) * 0.45, 4.0), Vector3(-hem * 0.75, -legl - 6.0, 4.0)]:
			Ink.flat(ci, xf, Ink.lumpy(Vector2(q.x, q.y), q.z * (0.6 + 0.6 * s["racine"]), q.z * 0.7, 12, 0.25, 4.0), Color(Art.FEUILLES_BUILD["racine"]["clair"], 0.95))
		for j in 4:
			var x := -hem + j * hem * 0.45
			Ink.tendril(ci, xf, Vector2(x, -legl + 2.0), PI * 0.5, 4.0 + 8.0 * s["racine"], 0.6, 1.4, Art.ec("racine", "sombre").lightened(0.2), sin(t + j) * 0.3)
	if s["seve"] > 0.15 and not Ink.mono:
		for j in 3:
			var x := -hem * 0.7 + j * hem * 0.35
			Ink.brush(ci, xf, PackedVector2Array([Vector2(x * 0.3, top + 8.0), Vector2(x * 0.7, (top - legl) * 0.5), Vector2(x, -legl - 1.0)]), 1.4, Color(Art.ec("seve", "clair"), 0.8 * s["seve"]), 0.0, 0.0)
	if s["spore"] > 0.15:
		for q: Vector2 in [Vector2(-hem * 0.5, top + 14.0), Vector2(-hem * 0.25, (top - legl) * 0.55), Vector2(-hem * 0.7, -legl - 7.0), Vector2(-hem * 0.05, -legl - 10.0)]:
			Ink.flat(ci, xf, Ink.oval(q, 2.2 * s["spore"] + 0.8, 1.8 * s["spore"] + 0.6, 10), Color("efe2f5"))
	if s["vent"] > 0.15:
		for r in 2:
			for j in 4:
				var q := Vector2(-hem * 0.85 + j * hem * 0.35, top + 14.0 + r * 12.0)
				Ink.part(ci, xf, Ink.leaf(q, PI * 0.55, 8.0 * s["vent"] + 3.0, 4.0), {"clair": Color("c8daea"), "ombre": Color("6e88a8")}, 0.7, 1.0, 0.0)
	if s["aube"] > 0.15 and not Ink.mono:
		Ink.brush(ci, xf, PackedVector2Array([Vector2(1.0, top + 5.0), Vector2(hem * 0.3, (top - legl) * 0.5), Vector2(hem * 0.55, -legl + 3.0)]), 1.6, Art.c("or"), 0.0, 0.0)


## Collerette, épaulières : la pièce de tenue qui dit la branche au premier coup d'œil.
static func _shoulders(ci: CanvasItem, xf: Transform2D, b: Vector2, sh: float, p: float, br: String, s: Dictionary, lv: Dictionary, dark: Dictionary, t: float, sway: float) -> void:
	var k := clampf(p, 0.0, 1.0)
	match br:
		"ronce":
			for i in 3 + roundi(4.0 * k):
				var a := PI * (0.12 + 0.76 * i / (2.0 + 4.0 * k))
				K.leaf(ci, xf, b, a, 9.0 + 6.0 * k, 5.0, lv if i % 2 == 0 else dark, 0.05, 1.0)
			for i in 3:
				Ink.part(ci, xf, Ink.thorn(b + Vector2(sh * 0.6 + i * 2.0, 1.0), -PI * 0.5 + 0.4 * (i - 0.5), (6.0 + 8.0 * k) * (0.7 + 0.5 * O.h1(i, 4.1)), 3.0, 0.1 + 0.15 * O.h1(i + 2, 4.1)), {"clair": Art.bc("os"), "ombre": Art.bc("os").darkened(0.3)}, 0.9, 1.0, 0.0)
		"seve":
			for i in 5:
				var a := PI * (0.05 + 0.9 * i / 4.0)
				K.leaf(ci, xf, b, a, 10.0 + 7.0 * k, 8.0, {"clair": Color(Art.ec("seve", "clair"), 0.9), "ombre": Art.ec("seve"), "reflet": Color.WHITE}, 0.06, 0.9)
		"racine":
			for q: Vector2 in [Vector2(sh * 0.55, 2.0), Vector2(-sh * 0.6, 2.5)]:
				Ink.part(ci, xf, Ink.lumpy(b + q, 6.0 + 4.0 * k, 4.6 + 2.0 * k, 14, 0.12, 3.0), BARK, 1.6, 1.0, 0.4)
				Ink.flat(ci, xf, Ink.lumpy(b + q + Vector2(-1, -3.0 - 1.5 * k), 4.0 + 2.0 * k, 1.8, 10, 0.3, 5.0), Art.FEUILLES_BUILD["racine"]["clair"])
		"vent":
			for r in 2:
				for i in 5:
					var a := PI * (0.1 + 0.8 * i / 4.0)
					K.leaf(ci, xf, b + Vector2(0, r * 3.0), a, (11.0 + 7.0 * k) * (1.0 - r * 0.2), 4.4, {"clair": Color("e8f2fa") if r == 0 else Color("a4bcd4"), "ombre": Color("6e88a8"), "reflet": Color.WHITE}, 0.03, 0.9)
		"spore":
			for q: Vector2 in [Vector2(sh * 0.55, 1.0), Vector2(-sh * 0.6, 2.0)]:
				var cap := PackedVector2Array()
				for i in 13:
					var a := PI + PI * i / 12.0
					cap.append(b + q + Vector2(cos(a) * (6.0 + 3.0 * k), sin(a) * (4.0 + 2.0 * k)))
				Ink.part(ci, xf, cap, {"clair": Color("a07cc0"), "ombre": Color("4a3560"), "reflet": Color("e2d0f2")}, 1.4, 1.0, 0.5)
				Ink.flat(ci, xf, Ink.oval(b + q + Vector2(-1, -2.5), 1.3, 1.1, 8), Color("efe2f5"))
		"aube":
			for i in 4:
				var a := -PI * (0.25 + 0.17 * i)
				var q := b + Vector2(sh * 0.3 - i * 3.0, 2.0)
				var sh2 := Ink.thorn(q, a, 8.0 + 7.0 * k, 4.0)
				Ink.part(ci, xf, sh2, {"clair": Color(Color("fffde6"), 0.9), "ombre": Color("d9b860"), "reflet": Color.WHITE}, 0.9, 1.0, 1.0)
			if not Ink.mono:
				Ink.halo(ci, xf * (b + Vector2(0, -4)), 8.0 * xf.get_scale().abs().x, Art.ec("lumiere"), 0.5 * k)
		_:
			for i in 3 + roundi(4.0 * k):
				var a := PI * (0.15 + 0.7 * i / (2.0 + 4.0 * k)) + 0.05 * sway
				K.leaf(ci, xf, b, a, 9.0 + 7.0 * k, 5.0 + 2.0 * k, lv if i % 2 == 0 else dark, 0.05, 1.0)


## Coiffe : pousse au début, puis couronne d'épines, chapeau-champignon, plumes, mousse, pétales.
static func _headgear(ci: CanvasItem, xf: Transform2D, mc: Vector2, rm: float, s: Dictionary, dom: String, lv: Dictionary, t: float, sway: float, p: float) -> void:
	if p < 0.6:
		var k := 1.0 - p / 0.6
		Ink.brush(ci, xf, PackedVector2Array([mc + Vector2(0, -rm * 1.05), mc + Vector2(1, -rm * 1.4)]), 2.2, lv["ombre"], 1.0, 0.4)
		K.leaf(ci, xf, mc + Vector2(1, -rm * 1.4), -2.4 + 0.1 * sway, 9.0 * k, 5.0 * k, lv)
		K.leaf(ci, xf, mc + Vector2(1, -rm * 1.4), -0.7 + 0.1 * sway, 8.0 * k, 4.6 * k, lv)
	if s["ronce"] > 0.2:
		for i in 5:
			var a := -PI * (0.85 - i * 0.17)
			var q := mc + Vector2(-3, -1) + Vector2.from_angle(a) * rm * 1.12
			# Couronne d'épines : longueurs et courbures inégales, pas des cônes en série.
			var l: float = (4.0 + 6.0 * s["ronce"]) * (0.65 + 0.7 * O.h1(i, 2.3))
			Ink.part(ci, xf, Ink.thorn(q, a + 0.25 * (O.h1(i + 5, 2.3) - 0.5), l, 2.6, 0.25 * (O.h1(i + 9, 2.3) - 0.5)), {"clair": Art.bc("os"), "ombre": Art.bc("os").darkened(0.3)}, 0.8, 1.0, 0.0)
	if s["racine"] > 0.2:
		Ink.flat(ci, xf, Ink.lumpy(mc + Vector2(-6, -rm * 1.02), rm * 0.7 * s["racine"] + 2.0, 3.0, 14, 0.3, 6.0), Art.FEUILLES_BUILD["racine"]["clair"])
	if s["vent"] > 0.2:
		for i in 3:
			var a := PI * 1.1 + i * 0.12 + 0.1 * sin(t * 2.5 + i)
			K.leaf(ci, xf, mc + Vector2(-rm * 0.7, -rm * 0.6), a, 10.0 + 10.0 * s["vent"], 4.0, {"clair": Color("e8f2fa"), "ombre": Color("8fb4e0"), "reflet": Color.WHITE}, -0.04, 0.9)
	if s["spore"] > 0.2:
		# Chapeau-champignon : large bord, pois clairs.
		var k: float = s["spore"]
		var c0 := mc + Vector2(-2, -rm * 0.85)
		var cap := PackedVector2Array()
		for i in 21:
			var a := PI + PI * i / 20.0
			cap.append(c0 + Vector2(cos(a) * rm * (1.0 + 0.7 * k), sin(a) * rm * (0.55 + 0.35 * k)))
		cap.append(c0 + Vector2(rm * 0.9, rm * 0.12))
		cap.append(c0 + Vector2(-rm * 0.9, rm * 0.12))
		Ink.part(ci, xf, cap, {"clair": Color("a07cc0"), "ombre": Color("4a3560"), "reflet": Color("e2d0f2")}, 2.0, 1.0, 0.6)
		for q: Vector2 in [Vector2(-0.5, -0.45), Vector2(0.15, -0.7), Vector2(0.6, -0.3), Vector2(-0.1, -0.2)]:
			Ink.flat(ci, xf, Ink.oval(c0 + Vector2(q.x * rm * (1.0 + 0.7 * k), q.y * rm * (0.55 + 0.35 * k)), 2.2, 1.8, 10), Color("efe2f5"))
		if not Ink.mono:
			for j in 3:
				var kk := fposmod(t * 0.4 + j * 0.33, 1.0)
				ci.draw_circle(xf * (c0 + Vector2(-rm + j * rm, 4.0 + kk * 16.0)), 1.1 * xf.get_scale().abs().x, Color(Color("d6c0ff"), 0.8 * (1.0 - kk)))
	if s["seve"] > 0.2:
		for i in 4:
			var a := -PI * (0.95 - i * 0.12)
			K.leaf(ci, xf, mc + Vector2(-3, -1) + Vector2.from_angle(a) * rm * 1.05, a, 6.0 + 6.0 * s["seve"], 4.6, {"clair": Color(Art.ec("seve", "clair"), 0.9), "ombre": Art.ec("seve"), "reflet": Color.WHITE}, 0.0, 0.8)


## Ailes de phalène (Aube), translucides, avec un œil doré.
static func _wings(ci: CanvasItem, xf: Transform2D, b: Vector2, k: float, t: float) -> void:
	var flap := 0.08 * sin(t * 2.0)
	for j in 2:
		var a := -PI * (0.78 + 0.1 * j) + flap
		var l := (18.0 + 26.0 * k) * (1.0 - j * 0.25)
		var wing := Ink.leaf(b, a, l, l * 0.75, 0.05)
		Ink.part(ci, xf, wing, {"clair": Color(Color("fff4c8"), 0.85), "ombre": Color(Color("d9b860"), 0.7), "reflet": Color.WHITE}, 1.2, 1.0, 0.8)
		var eye := b + Vector2.from_angle(a) * l * 0.6
		Ink.flat(ci, xf, Ink.oval(eye, l * 0.12, l * 0.12, 12), Art.FEUILLES_BUILD["aube"]["accent"], 0.6)
		Ink.flat(ci, xf, Ink.oval(eye, l * 0.05, l * 0.05, 8), Color("6e5a2e"))

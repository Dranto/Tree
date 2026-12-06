## Passe-racine (étage II, les galeries ; F-F « un Flétri par étage ») : né de la loi des murs, un Flétri fait
## des mêmes racines que les portes et les haies qui ferment les galeries en mesure (etage_murs.gd, autoload
## Murs). Il marche lentement vers le héros et le fouette de ses racines (« windup » : couloir au sol, puis
## « lash_len » px, « lash_damage »). Quand une porte ou une haie frémit avant de se fermer (Murs.warning)
## à moins de « reach » px, il y court (« vers_mur ») et s'y fond (« fondu » : caché, intouchable,
## inoffensif) ; au temps où elle se ferme, il ressort de la racine du côté du héros, là où elle passe le
## plus près de lui (« sort », « emerge » s), et le fouette aussitôt : un mur qui se ferme ne protège pas de
## lui. Il reste un moment à découvert après chaque coup (« recover »).
## Hors de la loi des murs (tests, surface), il ne fait que marcher et fouetter.
extends EnemyBehavior

## Arrivé au mur : à moins de cette marge du bord de la racine (px, en plus de son rayon).
const ARRIVE := 10.0
## Fondu dans une racine qui ne se ferme pas : il en ressort au bout de ce temps (s).
const FONDU_MAX := 4.0
## Un « Dans la racine » au plus toutes les DODGE_TEXT secondes.
const DODGE_TEXT := 0.8


func step(e, delta: float, dir: Vector2, dist: float, slow: float) -> void:
	var data: Dictionary = e.data
	e.cd -= delta
	var murs = law()
	match e.state:
		"vers_mur":
			var w := wall(murs, e.get_meta("mur", ""))
			if w.is_empty() or (not w["closing"] and not w["solid"]):
				e.state = ""
				return
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(e.position, w["a"], w["b"])
			var to: Vector2 = q - e.position
			var lim: float = w["half"] + e.radius + ARRIVE
			if to.length() <= lim or w["solid"]:
				e.state = "fondu"
				e.state_t = FONDU_MAX
				e.position = q
				return
			e.position += to.normalized() * float(data["rush_speed"]) * slow * delta
		"fondu":
			e.state_t -= delta
			var w := wall(murs, e.get_meta("mur", ""))
			if w.is_empty() or w["solid"] or e.state_t <= 0.0:
				emerge(e, w)
		"sort":
			e.state_t -= delta
			if e.state_t <= 0.0:
				_windup(e, dir)
		"windup":
			e.state_t -= delta
			if e.state_t <= 0.0:
				lash(e)
		"recover":
			e.state_t -= delta
			if e.state_t <= 0.0:
				e.state = ""
		_:
			var near := closing_near(murs, e.position, float(data["reach"]))
			if near != "":
				e.set_meta("mur", near)
				e.state = "vers_mur"
				return
			if e.cd <= 0.0 and dist < float(data["lash_len"]) * 0.85:
				_windup(e, dir)
				return
			e.position += dir * e.speed * slow * delta


## La loi des murs (autoload « Murs ») quand elle tient l'étage, sinon null. Pas de nom d'autoload dans
## ce script : les tests le chargent sans elle.
static func law():
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var m = tree.root.get_node_or_null("Murs") # i18n: non (nom de nœud)
	return m if m != null and m.active() else null


## Racines de la loi : "g<i>" (porte du couloir i) ou "h<i>" (haie de la chambre i) ->
## {a, b, half, solid (fermée en ce moment), closing (frémit avant de se fermer)} ; {} si inconnue.
static func wall(murs, id: String) -> Dictionary:
	if murs == null or id.length() < 2:
		return {}
	var i := int(id.substr(1))
	if id[0] == "g":
		if i < 0 or i >= murs.gates.size():
			return {}
		var g: Dictionary = murs.gates[i]
		var reach: float = g["w"] * 0.5 + 40.0
		return {"a": g["mid"] - g["across"] * reach, "b": g["mid"] + g["across"] * reach, "half": murs.HALF,
			"solid": murs.k_gate[i] >= murs.SOLID, "closing": murs.warning(i) > 0.0 and murs.next_closed[i]}
	if i < 0 or i >= murs.hedges.size():
		return {}
	var h: Dictionary = murs.hedges[i]
	return {"a": h["a"], "b": h["b"], "half": murs.HALF * 0.8,
		"solid": murs.k_hedge[i] >= murs.SOLID, "closing": murs.hedge_warning(i) > 0.0 and murs.next_hedge_up[i]}


## La racine qui va se fermer la plus proche de pos (à moins de reach px), "" sinon.
static func closing_near(murs, pos: Vector2, reach: float) -> String:
	if murs == null:
		return ""
	var best := ""
	var best_d := reach
	for kind in ["g", "h"]:
		var n: int = murs.gates.size() if kind == "g" else murs.hedges.size()
		for i in n:
			var w := wall(murs, "%s%d" % [kind, i])
			if w.is_empty() or not w["closing"]:
				continue
			var d := pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, w["a"], w["b"]))
			if d < best_d:
				best_d = d
				best = "%s%d" % [kind, i]
	return best


## Il ressort de la racine, du côté du héros, là où elle passe le plus près de lui.
static func emerge(e, w: Dictionary) -> void:
	var p: Vector2 = e.main.player.position
	if not w.is_empty():
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, w["a"], w["b"])
		var n: Vector2 = (w["b"] - w["a"]).normalized().orthogonal()
		if n.dot(p - q) < 0.0:
			n = -n
		e.position = q + n * (float(w["half"]) + e.radius + 4.0)
	if e.main.get("etage_map") != null and e.main.in_etage():
		e.position = e.main.etage_map.keep_inside(e.position, e.radius)
	e.state = "sort"
	e.state_t = float(e.data["emerge"])
	e.remove_meta("mur")
	if e.main.get("fx") != null:
		e.main.fx.ring(e.position, e.radius, e.radius * 3.0, 0.3, Color(Art.etc("galeries", "racine_reflet"), 0.8), 2.5)


static func _windup(e, dir: Vector2) -> void:
	e.state = "windup"
	e.state_t = float(e.data["windup"])
	e.attack_dir = dir if dir != Vector2.ZERO else Vector2.RIGHT


## Le fouet de racines : le héros dans le couloir annoncé est blessé.
static func lash(e) -> void:
	var data: Dictionary = e.data
	e.state = "recover"
	e.state_t = float(data["recover"])
	e.cd = float(data["cooldown"]) * e.cd_mult
	e.strike_t = 0.0
	var p = e.main.player
	var a: Vector2 = e.position
	var b: Vector2 = e.position + e.attack_dir * float(data["lash_len"])
	var q := Geometry2D.get_closest_point_to_segment(p.position, a, b)
	if p.position.distance_to(q) < float(data["lash_width"]) * 0.5 + p.radius * 0.5:
		p.take_hit(float(data["lash_damage"]) * e.damage_scale, e)


static func hidden_in_wall(e) -> bool:
	return e.state == "fondu"


func dodge(e) -> bool:
	if not hidden_in_wall(e):
		return false
	var now: float = e.t
	if now - float(e.get_meta("esquive", -10.0)) > DODGE_TEXT and e.main.get("fx") != null:
		e.set_meta("esquive", now)
		e.main.fx.text(e.position + Vector2(0, -e.radius * 2.4), Loc.t("Dans la racine"), Art.etc("galeries", "racine_reflet"), 14, 0.6)
	return true


func harmless(e) -> bool:
	return hidden_in_wall(e) or e.state == "sort"


func hidden(e) -> bool:
	return hidden_in_wall(e)


func draw_attack(e, k: float, hit: float) -> void:
	var ln := float(e.data["lash_len"])
	var forme := {"type": "ligne", "de": Vector2.ZERO, "a": e.attack_dir * ln, "largeur": float(e.data["lash_width"])}
	if e.state == "windup":
		Art.telegraph(e.gc, forme, k, -1.0, e.t)
	elif hit >= 0.0:
		Art.telegraph(e.gc, forme, 1.0, hit, e.t)


## Dans la racine : seul un nœud de racines dépasse (« fondu ») ; il en sort (« sort » de 1 à 0).
func pose(e, o: Dictionary) -> void:
	match e.state:
		"fondu":
			o["fondu"] = 1.0
			o["live"] = true
		"sort":
			o["sort"] = clampf(e.state_t / maxf(0.01, float(e.data["emerge"])), 0.0, 1.0)
			o["live"] = true
		"vers_mur":
			o["moving"] = 1.0

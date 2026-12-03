## Monde vivant du Marais (région spore) : réactions propres, ajoutées à celles de world_life.gd.
##
## Exemple du contrat d'une région (aucun registre : world_life.gd charge
## res://scripts/world_art/<région>_vivant.gd s'il existe) :
##   static func react(life, kind, pos, force) -> bool : appelée avant la réaction commune ; vrai la
##     remplace, faux s'y ajoute ;
##   static func ambient(life, delta) : chaque image, quand le héros est dans la région.
## Dessin seul : life.add_bit, life.add_mark, life.push, life.decor_near, life.col.
##
## Marais : bouffées de spores des champignons secoués (coups, charges) ; un coup lourd ou une ruée
## soulève aussi les spores du sol ; un coup près d'une mare l'éclabousse ; au repos, les champignons
## vivants lâchent quelques spores luisantes et les mares croupies remontent des bulles.
## Détails vivants (petits secrets, plan du 3/12) : sur le bord des mares ravivées, des rainettes guettent
## et plongent quand le héros passe ; rouler (ruée) sous un chapeau géant lui fait lâcher un nuage de spores.
extends RefCounted

const DecorMarais = preload("res://scripts/decor_marais.gd")

static var _clock := 0.0
static var _bubble_clock := 0.0
static var _dash_clock := 0.0
static var _frog_clock := 0.0
## Mares qui ont déjà leur rainette, et chapeaux géants qui viennent de lâcher leur nuage : id → horloge.
static var _frog_pools := {}
static var _cap_rest := {}
static var _now := 0.0

## Rainettes au bord des mares : au plus FROGS à la fois, une mare en reçoit une de loin en loin
## (FROG_REST s) ; elle plonge quand le héros passe à moins de FROG_SCARE px.
const FROGS := 4
const FROG_REST := 30.0
const FROG_SCARE := 130.0
## Chapeau géant secoué par une ruée sous son ourlet : repos avant le nuage suivant.
const CAP_REST := 4.0


## Un coup ou une charge près des champignons : une bouffée de spores qui monte.
static func react(life, kind: String, pos: Vector2, force: float) -> bool:
	if not (kind in ["heavy", "hit", "charge", "blast"]):
		return false
	var n := 0
	var pooled := false
	for t in life.decor_near(pos, 120.0):
		if _is_mushroom(t) and n < 3:
			n += 1
			_puff(life, t, 3 if kind == "heavy" else 2)
		elif not pooled and t.get_script() == DecorMarais.DecorPool and kind != "charge":
			pooled = true
			life.splash(t.position.lerp(pos, 0.5), 0.8 * force)
	if kind == "heavy" or kind == "blast":
		_ground_puff(life, pos, 4)
	return false


## Au repos, les champignons vivants proches lâchent de loin en loin quelques spores luisantes ; les
## mares flétries remontent des bulles ; la ruée soulève les spores du sol.
static func ambient(life, delta: float) -> void:
	var p = life.main.player
	_now += delta
	_frogs(life, p, delta)
	_caps(life, p)
	_clock -= delta
	_bubble_clock -= delta
	_dash_clock -= delta
	if p.dash_time > 0.0 and _dash_clock <= 0.0:
		_dash_clock = 0.12
		_ground_puff(life, p.position + Vector2(0.0, p.radius * 0.8), 1)
	if _bubble_clock <= 0.0:
		_bubble_clock = 0.9
		for t in life.decor_near(p.position, 420.0):
			if t.get_script() == DecorMarais.DecorPool and not t.alive and life.rng.randf() < 0.45:
				var sz := float(t.get("size") if t.get("size") != null else 1.0)
				var at: Vector2 = t.position + Vector2(life.rng.randf_range(-16.0, 16.0), life.rng.randf_range(-4.0, 4.0)) * sz
				life.add_mark("ride", at, 0.9, life.col("spore", "eau"), 0.3, 0.8)
				life.add_bit("goutte", at, 2.0, Vector2.ZERO, 30.0, Color(life.col("spore", "spore"), 0.7), 0.5, 0.5)
				break
	if _clock > 0.0:
		return
	_clock = 1.4
	for t in life.decor_near(p.position, 360.0):
		if _is_mushroom(t) and t.alive and life.rng.randf() < 0.5:
			_puff(life, t, 1)
			return


## Champignon du Marais : l'ancien dessin (DecorMarais.DecorMushroom) ou un objet de la planche W.
static func _is_mushroom(t) -> bool:
	if t.get_script() == DecorMarais.DecorMushroom:
		return true
	var k = t.get("kind")
	return k != null and str(k) in ["champignon", "chapeau_geant"]


static func _puff(life, t, n: int) -> void:
	var h := 26.0 * float(t.get("size") if t.get("size") != null else 1.0)
	if t.get("kind") != null:
		h *= 3.0
	for i in life._qty(n):
		var v: Vector2 = Vector2(life.rng.randf_range(-22.0, 22.0), life.rng.randf_range(-8.0, 6.0))
		life.add_bit("spore", t.position + Vector2(life.rng.randf_range(-8.0, 8.0), 0.0), h, v, 14.0, life.col("spore", "spore"), 0.7, 2.8, 0.6)


## Spores soulevées du sol (coup lourd, ruée) : basses, qui retombent lentement.
static func _ground_puff(life, pos: Vector2, n: int) -> void:
	for i in life._qty(n):
		var v: Vector2 = Vector2.from_angle(life.rng.randf() * TAU) * life.rng.randf_range(18.0, 46.0)
		life.add_bit("spore", pos + v * 0.2, 3.0, v, life.rng.randf_range(24.0, 40.0), life.col("spore", "spore"), 0.6, 2.4, 0.8)


# --- Détails vivants : rainettes qui plongent, chapeaux géants ---

## Rainettes : une neuve sur le bord d'une mare ravivée un peu à l'écart ; celles qui guettent plongent
## dans leur mare quand le héros approche, et disparaissent dans une éclaboussure.
static func _frogs(life, p, delta: float) -> void:
	var mine := 0
	for a in life.fauna:
		if not a.has("mare"):
			continue
		mine += 1
		if not a["plonge"] and a["state"] == "repos":
			a["timer"] = 99.0
			if a["pos"].distance_to(p.position) < FROG_SCARE:
				_dive(a)
	for a in life.fauna.filter(func(x): return x.has("mare") and x["plonge"] and x["state"] == "repos"):
		life.fauna.erase(a)
		life.splash(a["mare"], 0.7)
		Sfx.play("spore_piege", a["mare"])
	_frog_clock -= delta
	if _frog_clock > 0.0 or mine >= FROGS:
		return
	_frog_clock = 1.5
	for t in life.decor_near(p.position, 560.0):
		if t.get_script() != DecorMarais.DecorPool or not t.alive:
			continue
		var d: float = t.position.distance_to(p.position)
		var key: int = t.get_instance_id()
		if d < 260.0 or _now - float(_frog_pools.get(key, -FROG_REST)) < FROG_REST:
			continue
		_frog_pools[key] = _now
		var rr := 34.0 * float(t.get("size") if t.get("size") != null else 1.0)
		var a: float = life.rng.randf() * TAU
		var edge: Vector2 = t.position + Vector2(cos(a), sin(a) * 0.5) * rr * 1.15
		var f: Dictionary = life.make_beast("rainette", false, edge, "spore")
		f["mare"] = t.position
		f["plonge"] = false
		f["timer"] = 99.0
		f["face"] = signf(t.position.x - edge.x) if absf(t.position.x - edge.x) > 1.0 else 1.0
		life.fauna.append(f)
		return


## Un bond dans la mare : la rainette retombe dans l'eau (_upd_hop de world_life.gd la pose, puis _frogs l'efface).
static func _dive(a: Dictionary) -> void:
	a["plonge"] = true
	a["state"] = "fuite"
	a["vz"] = 130.0
	# Temps de vol : 2 × 130 / 520 (gravité de _upd_hop).
	a["v"] = (a["mare"] - a["pos"]) / 0.5
	a["face"] = signf(a["v"].x) if absf(a["v"].x) > 1.0 else a["face"]


## Ruée sous un chapeau géant : il frémit et lâche un nuage de spores qui retombe autour de son pied.
static func _caps(life, p) -> void:
	if p.dash_time <= 0.0:
		return
	for t in life.decor_near(p.position, 260.0):
		var k = t.get("kind")
		if k == null or str(k) != "chapeau_geant":
			continue
		var h := 247.5 * float(t.get("size") if t.get("size") != null else 1.0)
		var rel: Vector2 = p.position - t.position
		var key: int = t.get_instance_id()
		if Vector2(rel.x, rel.y * 2.0).length() > h * 0.42 or _now - float(_cap_rest.get(key, -CAP_REST)) < CAP_REST:
			continue
		_cap_rest[key] = _now
		cap_cloud(life, t.position, h)
		life.push(t.position, h * 0.5, 0.8)


## Nuage d'un chapeau géant de hauteur h posé en « at » : des spores tombent de tout l'ourlet.
static func cap_cloud(life, at: Vector2, h: float) -> void:
	var cw := h * 0.46
	for i in life._qty(18):
		var u: float = life.rng.randf_range(-1.0, 1.0)
		var from := at + Vector2(u * cw, life.rng.randf_range(-4.0, 10.0))
		var v := Vector2(u * life.rng.randf_range(10.0, 34.0), life.rng.randf_range(-6.0, 10.0))
		life.add_bit("spore", from, h * life.rng.randf_range(0.6, 0.8), v, life.rng.randf_range(-30.0, -8.0), life.col("spore", "spore"), 0.9, 3.2, 0.9)
	_ground_puff(life, at, 6)
	Sfx.play("spore_nuage", at)

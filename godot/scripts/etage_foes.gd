## Ennemis d'étage (jalon 15 E, « Le puits ») : peuplement et apparitions des Flétris sous terre, par chambre, avec les sortes de sa région de surface, et ce que la loi de l'étage change à leur comportement.
##
## - Peuplement : à l'arrivée dans un étage, chaque chambre reçoit ses habitants (« peuplement », loin du héros) ; ensuite des apparitions régulières (« intervalle », « salve », « plafond », « par_chambre ») dans les chambres hors de l'écran (« distance »). Réglages : data/etages.json › ennemis (étage puis « defaut »).
## - Menace : plus haute qu'en surface (« menace_facteur » × la menace au fond d'une région, plancher « menace_plancher »), sans équilibrage fin.
## - Tous les ennemis restent dans les salles et couloirs (etage_map.keep_inside).
## - Lois (data/etages.json › loi) : lues par leur API quand elle existe (nœud « Nuit », « Murs » ou « Maree » à la racine, voir LAWS) ; sans elle, comportement normal. nuit : la Luciole flétrie est la seule lumière ennemie, la Sporule éclate en lumière ; murs : les ennemis s'arrêtent aux racines fermées, le Termite suit le chemin ouvert, le Scarabée les traverse ; maree : la Sangsue nage vite dans l'eau, le Crapaud rejoint les îlots, les traînées du Traîne-vase restent à marée basse.
extends RefCounted

const Enemy = preload("res://scripts/enemy.gd")
const Difficulty = preload("res://scripts/difficulty.gd")

## Nœud (autoload) qui porte l'API de chaque loi.
const LAWS := {"nuit": "Nuit", "murs": "Murs", "maree": "Maree"}  # i18n: non

var main
var _filled := -1
var _timer := 1.0
var _law = null
var _law_id := ""
var _law_clock := 0.0


func _init(m) -> void:
	main = m


## Réglage d'ennemis de l'étage en cours (data/etages.json › ennemis, étage puis « defaut »).
func cfg(key: String, default = null):
	var c = Etages.value("ennemis", {})
	if c is Dictionary and c.has(key):
		return c[key]
	return default


## Un pas de jeu du monde quand le héros est dans un étage : peuplement, apparitions, loi.
func step(delta: float) -> void:
	_refresh_law()
	if main.etage_map.built <= 0 or not Etages.active():
		return
	var n: int = main.etage_map.built
	if _filled != n:
		_filled = n
		_populate()
	if main.spawn_paused or not bool(cfg("actif", true)):
		_timer = maxf(_timer, 0.5)
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = float(cfg("intervalle", 2.4))
		for i in int(cfg("salve", 1)):
			if main.enemies.size() < int(cfg("plafond", 16)):
				spawn_one(false)


## Le héros quitte l'étage (ou en change) : le prochain étage se peuple à neuf.
func reset() -> void:
	_filled = -1
	_timer = 2.0


func _populate() -> void:
	var per := int(cfg("peuplement", 2))
	for room in _chambers():
		for i in per:
			if main.enemies.size() < int(cfg("plafond", 16)) + _chambers().size() * per:
				_spawn_in(room, true)


## Les chambres (pas le puits) de l'étage monté.
func _chambers() -> Array:
	return main.etage_map.rooms.filter(func(r): return r["kind"] == "chambre")


## Fait naître un ennemi dans une chambre tirée au hasard ; vrai si l'un est né.
func spawn_one(fill: bool) -> bool:
	var rooms := _chambers()
	if rooms.is_empty():
		return false
	for attempt in 8:
		var room: Dictionary = rooms[main.rng.randi() % rooms.size()]
		if _spawn_in(room, fill) != null:
			return true
	return false


## Ennemi né dans la chambre donnée, hors de l'écran du héros (null si aucune place).
func _spawn_in(room: Dictionary, fill: bool):
	if _alive_in(room) >= int(cfg("par_chambre", 4)):
		return null
	var dist: Array = cfg("distance", [720.0, 1700.0])
	var lo := float(dist[0])
	var hi := float(dist[1]) if not fill else 99999.0
	for attempt in 6:
		var pos: Vector2 = room["pos"] + Vector2.from_angle(main.rng.randf() * TAU) * (float(room["r"]) - 90.0) * sqrt(main.rng.randf())
		var d: float = pos.distance_to(main.player.position)
		if d < lo or d > hi:
			continue
		var kind = _pick_kind(str(room.get("region", "")))
		var e = main.spawn_enemy_kind(kind, pos, threat())
		main._roll_elite(e, pos)
		return e
	return null


func _alive_in(room: Dictionary) -> int:
	var n := 0
	var r2 := float(room["r"]) * float(room["r"])
	for e in main.enemies:
		if is_instance_valid(e) and not e.dead and e.position.distance_squared_to(room["pos"]) <= r2:
			n += 1
	return n


## Menace sous terre : plus haute qu'à la surface (le fond d'une région du niveau du héros) et jamais sous le plancher de l'étage.
func threat() -> float:
	var base: float = Difficulty.threat(Game.level, 1.0, main.hearts_purified(), Game.total_points())
	return maxf(float(cfg("menace_plancher", 1.5)), base * float(cfg("menace_facteur", 1.2)))


## Sorte à faire naître dans une chambre : une sorte de sa région de surface (poids de regions/<id>.json › spawn › kinds, ou « sortes » de data/etages.json › ennemis), sinon un Flétri ordinaire.
func _pick_kind(region: String):
	var rng: RandomNumberGenerator = main.rng
	var own = cfg("sortes", {})
	var pool: Dictionary = {}
	if own is Dictionary and own.get(region) is Dictionary:
		pool = own[region]
	elif main.region_spawn.has(region):
		pool = main.region_spawn[region].get("kinds", {})
	if pool.is_empty() or rng.randf() >= float(cfg("part_region", 0.85)):
		return main._ordinary_kind()
	var total := 0.0
	for k in pool:
		total += float(pool[k])
	var pick := rng.randf() * total
	var id := ""
	for k in pool:
		id = k
		pick -= float(pool[k])
		if pick <= 0.0:
			break
	if id == "" or not Enemy.KIND_INDEX.has(id):
		return main._ordinary_kind()
	# Un Nid fait naître ses petits : pas plus de « max_nests » à la fois (réglage de la région).
	if Enemy.KINDS[Enemy.kind_index(id)].get("behavior", "") == "nest":
		var most := int(main.region_spawn.get(region, {}).get("max_nests", 2))
		if main.enemies.filter(func(x): return x.behavior == "nest").size() >= most:
			return main._ordinary_kind()
	return id


# --- Lois ---

## Cherche l'API de la loi de l'étage (nœud « Nuit », « Murs » ou « Maree » à la racine), une fois par quart de seconde.
func _refresh_law() -> void:
	_law_clock -= 1.0 / 60.0
	if _law_clock > 0.0 and _law != null and is_instance_valid(_law):
		return
	_law_clock = 0.25
	_law_id = str(Etages.value("loi", ""))
	var node_name: String = LAWS.get(_law_id, "")
	_law = main.get_tree().root.get_node_or_null(node_name) if node_name != "" else null


## L'API de la loi en cours, ou null (loi absente ou pas encore écrite).
func law():
	return _law if _law != null and is_instance_valid(_law) else null


## Avant le pas d'un ennemi (enemy.gd) : retient où il se tient.
func before(e) -> void:
	e.set_meta("etage_prev", e.position)


## Après le pas d'un ennemi : le tient dans les salles, applique ce que sa loi change.
func after(e, delta: float) -> void:
	var prev: Vector2 = e.get_meta("etage_prev", e.position)
	var l = law()
	if l != null:
		match _law_id:
			"nuit":
				_nuit_step(e, l, delta)
			"murs":
				_murs_step(e, l, prev)
			"maree":
				_maree_step(e, l, prev)
	e.position = main.etage_map.keep_inside(e.position, e.radius)


func _nuit_step(e, l, delta: float) -> void:
	# La Luciole flétrie : seule lumière ennemie, elle éclaire autour d'elle.
	if e.kind_id == "luciole" and l.has_method("add_light"):
		var c: Dictionary = cfg("lumieres", {})
		var every := float(c.get("luciole_pas", 0.2))
		var left := float(e.get_meta("etage_glow", 0.0)) - delta
		if left <= 0.0:
			l.add_light(e.position, float(c.get("luciole_rayon", 170.0)), every * 1.5)
			left = every
		e.set_meta("etage_glow", left)


func _murs_step(e, l, prev: Vector2) -> void:
	if not l.has_method("blocked"):
		return
	# Le Scarabée perce-écorce traverse les racines fermées.
	if e.kind_id == "scarabee":
		return
	# Le Termite de cendre suit le chemin ouvert quand un mur le sépare du héros.
	if e.kind_id == "termite" and l.has_method("path") and l.blocked(e.position, main.player.position):
		var way = l.path(e.position, main.player.position)
		if way is Array and way.size() > 0:
			var target = way[0]
			if way.size() > 1 and Vector2(target).distance_to(e.position) < 24.0:
				target = way[1]
			e.position = prev + (Vector2(target) - prev).normalized() * e.speed * get_physics_step()
			return
	# Les autres s'arrêtent au pied d'une racine fermée.
	if l.blocked(prev, e.position):
		e.position = prev


func _maree_step(e, l, prev: Vector2) -> void:
	if not l.has_method("flooded") or not l.flooded(e.position):
		return
	var moved: Vector2 = e.position - prev
	match e.kind_id:
		# La Sangsue de vase nage vite dans l'eau.
		"sangsue_vase":
			e.position += moved * float(cfg("eau", {}).get("sangsue_vitesse", 0.7))
		# Le Crapaud saute d'îlot en îlot : dans l'eau, il file vers l'îlot le plus proche.
		"crapaud":
			if l.has_method("islands"):
				var isle := _nearest_island(l.islands(), e.position)
				if isle != Vector2.INF:
					e.position += (isle - e.position).normalized() * e.speed * get_physics_step()


## Centre de l'îlot le plus proche (îlots : Vector2 ou {pos}), INF s'il n'y en a pas.
func _nearest_island(list, from: Vector2) -> Vector2:
	var best := Vector2.INF
	if not list is Array:
		return best
	for i in list:
		var p: Vector2 = i if i is Vector2 else (i.get("pos", Vector2.INF) if i is Dictionary else Vector2.INF)
		if p != Vector2.INF and (best == Vector2.INF or p.distance_squared_to(from) < best.distance_squared_to(from)):
			best = p
	return best


## À sa mort (enemy.gd) : la Sporule éclate en lumière sous la loi de la nuit.
func on_death(e) -> void:
	if _law_id == "nuit" and e.kind_id == "sporule":
		var l = law()
		if l != null and l.has_method("add_light"):
			var c: Dictionary = cfg("lumieres", {})
			l.add_light(e.position, float(c.get("sporule_rayon", 230.0)), float(c.get("sporule_duree", 1.6)))


## Durée de vie d'une traînée du Traîne-vase : plus longue à marée basse, écourtée à marée haute (loi maree).
func puddle_life(base: float) -> float:
	var l = law()
	if _law_id == "maree" and l != null and l.has_method("level"):
		return base * lerpf(float(cfg("eau", {}).get("trainee_basse", 1.6)), float(cfg("eau", {}).get("trainee_haute", 0.5)), clampf(float(l.level()), 0.0, 1.0))
	return base


static func get_physics_step() -> float:
	return 1.0 / float(maxi(1, Engine.physics_ticks_per_second))

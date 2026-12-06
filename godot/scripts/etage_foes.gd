## Ennemis d'étage (jalon 15 E, « Le puits ») : peuplement et apparitions des Flétris sous terre, par chambre, avec les sortes de sa région de surface, et ce que la loi de l'étage change à leur comportement.
##
## - Peuplement : à l'arrivée dans un étage, chaque chambre reçoit ses habitants (« peuplement », loin du héros) ; ensuite des apparitions régulières (« intervalle », « salve », « plafond », « par_chambre ») dans les chambres hors de l'écran (« distance »). Réglages : data/etages.json › ennemis (étage puis « defaut »).
## - Menace : plus haute qu'en surface (« menace_facteur » × la menace au fond d'une région, plancher « menace_plancher »), sans équilibrage fin.
## - Tous les ennemis restent dans les salles et couloirs (etage_map.keep_inside).
## - Sortes propres (F-F) : chaque étage a un Flétri né de sa loi (data/etages.json › ennemis › propres) : la Courtilière aveugle de l'humus (enemy_behaviors/lucifuge.gd), le Passe-racine des galeries (rootwalker.gd), le Silure de la nappe (swimmer.gd).
## - Lois (data/etages.json › loi) : lues par leur API quand la loi est en place (Nuit, Murs, Maree) ; sinon comportement normal. nuit : la Luciole flétrie est la seule lumière ennemie, la Sporule éclate en lumière ; murs : les ennemis s'arrêtent aux racines fermées, le Termite suit le chemin ouvert, le Scarabée les traverse ; maree : la Sangsue nage vite dans l'eau, le Crapaud rejoint les îlots, les traînées du Traîne-vase restent à marée basse.
extends RefCounted

const Enemy = preload("res://scripts/enemy.gd")
const Difficulty = preload("res://scripts/difficulty.gd")

var main
var _filled := -1
var _timer := 1.0
var _law_id := ""
## Réglages de l'étage lus par cfg(), et l'étage et le pas de jeu où ils l'ont été.
var _cfg = null
var _cfg_n := -1
var _cfg_frame := -1


func _init(m) -> void:
	main = m


## Réglage d'ennemis de l'étage en cours (data/etages.json › ennemis, étage puis « defaut »).
## Les réglages sont relus une fois par pas de jeu (et à chaque changement d'étage) : Etages.value
## fusionne et recopie le dictionnaire à chaque appel, plusieurs fois par ennemi et par pas sinon.
func cfg(key: String, default = null):
	var n := Etages.current()
	var f := Engine.get_physics_frames()
	if n != _cfg_n or f != _cfg_frame:
		_cfg_n = n
		_cfg_frame = f
		_cfg = Etages.value("ennemis", {})
	var c = _cfg
	if c is Dictionary and c.has(key):
		return c[key]
	return default


## Un pas de jeu du monde quand le héros est dans un étage : peuplement, apparitions, loi.
func step(delta: float) -> void:
	_law_id = str(Etages.value("loi", ""))
	if main.etage_map.built <= 0 or not Etages.active():
		return
	# Rien ne naît pendant une pause des apparitions (combat de boss, captures du banc visuel).
	if main.spawn_paused or not bool(cfg("actif", true)):
		_timer = maxf(_timer, 0.5)
		return
	var n: int = main.etage_map.built
	if _filled != n:
		_filled = n
		_populate()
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
	var native := _pick_native()
	if native != "":
		return native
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


## Sorte propre à l'étage (F-F, née de sa loi : data/etages.json › ennemis › propres, id : part des
## apparitions), au plus « propres_max » vivantes à la fois ; "" sinon.
func _pick_native() -> String:
	var own = cfg("propres", {})
	if not own is Dictionary or own.is_empty():
		return ""
	var most := int(cfg("propres_max", 4))
	for id in own:
		if not Enemy.KIND_INDEX.has(id) or main.rng.randf() >= float(own[id]):
			continue
		if main.enemies.filter(func(x): return is_instance_valid(x) and not x.dead and x.kind_id == id).size() < most:
			return id
	return ""


# --- Lois ---

## Avant le pas d'un ennemi (enemy.gd) : retient où il se tient.
func before(e) -> void:
	e.set_meta("etage_prev", e.position)


## Après le pas d'un ennemi : applique ce que sa loi change (etage_nuit.gd, etage_murs.gd, etage_maree.gd), puis le tient dans les salles.
func after(e, delta: float) -> void:
	var prev: Vector2 = e.get_meta("etage_prev", e.position)
	match _law_id:
		"nuit":
			if Nuit.active():
				_nuit_step(e, delta)
		"murs":
			if Murs.active():
				_murs_step(e, prev)
		"maree":
			if Maree.law() != null:
				_maree_step(e, prev)
	# Sous terre, la Courtilière aveugle passe dans la roche (cachée et inoffensive) : elle ne remonte que dans les salles.
	# Fondu dans une racine, le Passe-racine reste dedans (rootwalker.gd le fait ressortir du côté du héros).
	if (e.behavior == "lucifuge" or e.behavior == "rootwalker") and e.hidden():
		return
	# Les murs retiennent tout le monde (etage_map.keep_inside) sauf le Scarabée perce-écorce, qui les traverse.
	if _law_id == "murs" and e.kind_id == "scarabee":
		e.position = main.etage_map.keep_in_rooms(e.position, e.radius)
	else:
		e.position = main.etage_map.keep_inside(e.position, e.radius)


func _nuit_step(e, delta: float) -> void:
	# La Luciole flétrie : seule lumière ennemie, elle éclaire autour d'elle.
	if e.kind_id == "luciole":
		var c: Dictionary = cfg("lumieres", {})
		var every := float(c.get("luciole_pas", 0.2))
		var left := float(e.get_meta("etage_glow", 0.0)) - delta
		if left <= 0.0:
			Nuit.add_light(e.position, float(c.get("luciole_rayon", 170.0)), every * 1.5)
			left = every
		e.set_meta("etage_glow", left)


func _murs_step(e, prev: Vector2) -> void:
	if e.kind_id != "termite":
		return
	# Le Termite de cendre suit le chemin ouvert quand un mur le sépare du héros.
	if e.kind_id == "termite" and Murs.blocked(e.position, main.player.position):
		# Même longueur de pas que son comportement vient de faire : un Termite ralenti (sol vivant,
		# éblouissement) ou figé dans son élan ne file pas à pleine vitesse le long des murs.
		var step: float = (e.position - prev).length()
		var target: Vector2 = Murs.steer(e.position, main.player.position)
		if step > 0.0 and target != prev:
			e.position = prev + (target - prev).normalized() * step


func _maree_step(e, prev: Vector2) -> void:
	if not Maree.flooded(e.position):
		return
	var moved: Vector2 = e.position - prev
	match e.kind_id:
		# La Sangsue de vase nage vite dans l'eau.
		"sangsue_vase":
			e.position += moved * float(cfg("eau", {}).get("sangsue_vitesse", 0.7))
		# Le Crapaud saute d'îlot en îlot : dans l'eau, il file vers l'îlot le plus proche.
		"crapaud":
			var isle := _nearest_island(Maree.islands(), e.position)
			# Figé dans l'élan d'une attaque (pas de pas ce tour-ci) : il ne glisse pas vers l'îlot.
			if isle != Vector2.INF and moved != Vector2.ZERO:
				e.position += (isle - e.position).normalized() * e.speed * get_physics_step()


## Centre de l'îlot le plus proche (îlots de Maree.islands() : {kind: "ilot", pos}), INF s'il n'y en a pas.
func _nearest_island(list: Array, from: Vector2) -> Vector2:
	var best := Vector2.INF
	for i in list:
		if i is Dictionary and i.get("kind", "") == "ilot":
			var p: Vector2 = i["pos"]
			if best == Vector2.INF or p.distance_squared_to(from) < best.distance_squared_to(from):
				best = p
	return best


## À sa mort (enemy.gd) : la Sporule éclate en lumière sous la loi de la nuit.
func on_death(e) -> void:
	if _law_id == "nuit" and e.kind_id == "sporule" and Nuit.active():
		var c: Dictionary = cfg("lumieres", {})
		Nuit.add_light(e.position, float(c.get("sporule_rayon", 230.0)), float(c.get("sporule_duree", 1.6)))


## Durée de vie d'une traînée du Traîne-vase : plus longue à marée basse, écourtée à marée haute (loi maree).
func puddle_life(base: float) -> float:
	if _law_id == "maree" and Maree.law() != null:
		var eau: Dictionary = cfg("eau", {})
		return base * lerpf(float(eau.get("trainee_basse", 1.6)), float(eau.get("trainee_haute", 0.5)), clampf(Maree.level(), 0.0, 1.0))
	return base


static func get_physics_step() -> float:
	return 1.0 / float(maxi(1, Engine.physics_ticks_per_second))

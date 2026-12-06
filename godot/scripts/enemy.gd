## Les Flétris : créatures de cendre qui traquent le Porte-Graine.
## Les sortes d'ennemis sont décrites dans res://data/enemies.json (statistiques, comportement,
## région, résistances) ; le comportement lui-même est écrit ici :
##   chase   : poursuit le joueur (Flétri, Cendreux, Colosse, Rejeton)
##   shooter : garde ses distances et tire une épine, annoncée par une visée visible (Tireur d'épines)
##   charger : s'arrête, annonce un couloir au sol, puis charge en ligne droite (Chargeur)
##   nest    : immobile, fait naître des Rejetons après avoir enflé (Nid de ronces)
##   kite    : fuit le joueur trop proche, puis s'arrête et crache un éventail de cendre (Cracheur de cendre)
##   guard   : avance derrière les autres et réduit les dégâts de ses voisins (Gardien d'écorce)
##   bomber  : poursuit le joueur ; à sa mort, il éclate après une annonce au sol (Boursouflé)
## Élites : un ennemi tiré au hasard reçoit un ou deux modificateurs (« affixes », section
## « elites » de difficulty.json) : plus de vie, une aura et une couronne magenta, un signe par
## modificateur et un nom au-dessus de lui.
## Dessin : la silhouette de chaque sorte est dans fletri_art.gd (charte graphique).
extends Node2D

const Content = preload("res://scripts/content.gd")
const Thorn = preload("res://scripts/enemy_thorn.gd")
const Difficulty = preload("res://scripts/difficulty.gd")
const Blast = preload("res://scripts/enemy_blast.gd")
const FletriArt = preload("res://scripts/fletri_art.gd")
const Remains = preload("res://scripts/enemy_remains.gd")
const DrawBatch = preload("res://scripts/draw_batch.gd")
const Silhouettes = preload("res://scripts/silhouette_cache.gd")
const Sprites = preload("res://scripts/sprite_bake.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")
const EtageAccessoires = preload("res://scripts/etage_accessoires.gd")

## Sortes d'ennemis, dans l'ordre de enemies.json (les trois premières sont les Flétris d'origine).
static var KINDS: Array = Content._load("enemies").get("kinds", [])
## Indice de chaque sorte par identifiant.
static var KIND_INDEX: Dictionary = _index_kinds()
## Réglages des élites et de leurs modificateurs (section « elites » de difficulty.json).
static var ELITES: Dictionary = Content._load("difficulty").get("elites", {})
## Comportements : un fichier par comportement dans BEHAVIORS_DIR (classe EnemyBehavior), choisi
## par le champ « behavior » de la sorte (registre : behavior_of).
const BEHAVIORS_DIR := "res://scripts/enemy_behaviors/"
static var _behaviors: Dictionary = {}

## Rayon du plus gros ennemi (Nid de ronces) : marge des recherches dans la grille spatiale.
## validate_kinds() vérifie qu'aucune sorte ne le dépasse.
const MAX_RADIUS := 26.0

var main
## Rang dans main.enemies au dernier pas de jeu (sert à ne traiter chaque paire qu'une fois).
var index := -1
var kind := 0
var kind_id := "fletri"
var behavior := "chase"
## Objet du comportement (partagé entre tous les ennemis qui l'ont).
var _behavior: EnemyBehavior = null
var region := ""
var data: Dictionary = {}
var power := 1.0
var hp := 30.0
var max_hp := 30.0
var speed := 85.0
var damage := 10.0
## Facteur des dégâts (menace et choix de difficulté), appliqué aussi aux charges et aux épines tirées.
var damage_scale := 1.0
var radius := 14.0
var xp_value := 3.0
var color := Color.GRAY
## Part des dégâts ignorée par branche de l'arbre (ex. {"ronce": 0.25}), voir main.branch_factor().
var resist: Dictionary = {}
## Immobile : les autres ennemis ne le poussent pas (Nid).
var anchored := false
var poison_dps := 0.0
var poison_time := 0.0
## Saignement : jusqu'à BLEED_MAX_STACKS piqûres, chacune [dégâts par seconde, secondes restantes].
## Les dégâts tombent par à-coups toutes les BLEED_TICK secondes (évènement « on_bleed_tick »).
const BLEED_MAX_STACKS := 5
const BLEED_TICK := 0.5
var bleed_stacks: Array = []
var bleed_clock := 0.0
## Enraciné : immobile tant que root_time > 0 (il frappe toujours au contact).
var root_time := 0.0
## Ébloui (Aube) : tant que dazzle_time > 0, il avance moins vite (DAZZLE_SLOW), frappe moins fort au
## contact (DAZZLE_WEAK) et les coups du joueur
## ont dazzle_value de chance de critique en plus contre lui (main.dazzle_of).
const DAZZLE_SLOW := 0.75
const DAZZLE_WEAK := 0.75
var dazzle_time := 0.0
var dazzle_value := 0.0
## Perce-armure (Scarabée perce-écorce, région de Racine) : part de l'armure du joueur que ses coups
## ignorent (« armor_pierce » de enemies.json, lu par player.take_hit).
var armor_pierce := 0.0
var hit_flash := 0.0
## Durée de l'éclair du dernier coup, recul visible (part du rayon) et sa direction (fuyant le Porte-Graine).
var hit_flash_dur := 0.08
var hit_kick := 0.2
var hit_dir := Vector2.ZERO
var dead := false
var t := 0.0
## Comportement : "" (déplacement), "windup" (attaque annoncée), "charge", "recover".
var state := ""
var state_t := 0.0
var cd := 0.0
## Direction verrouillée au début de l'annonce (charge, tir).
var attack_dir := Vector2.RIGHT
var travelled := 0.0
var strafe := 1.0
var young: Array = []
## Gardien d'écorce proche : part des dégâts ignorée, et secondes restantes de la protection.
var guard_cut := 0.0
var guard_time := 0.0
var guard_from := Vector2.ZERO

## --- Élite ---
var elite := false
## Modificateurs de l'élite (clés de « elites.affixes »), contrat partagé avec le butin et les objectifs.
var affixes: Array[String] = []
var elite_name := ""
## Multiplicateur des temps de recharge (« rapide »).
var cd_mult := 1.0
var enraged := false
## Bouclier d'écorce : absorbe les dégâts avant la vie, se reforme après un temps sans coup.
var shield := 0.0
var max_shield := 0.0
var shield_wait := 0.0
## Attaque d'un modificateur (« epines », « invocateur ») : annonce en cours et recharges.
var aff_state := ""
var aff_t := 0.0
var aff_cd: Dictionary = {}
## Voilé : le point où il va reparaître (monde), pendant son annonce.
var blink_to := Vector2.ZERO


static func _index_kinds() -> Dictionary:
	var out := {}
	for i in KINDS.size():
		out[str(KINDS[i].get("id", ""))] = i
	return out


## Comportement partagé de ce nom (scripts/enemy_behaviors/<nom>.gd), chargé la première fois ;
## à défaut, la marche droit sur le joueur.
static func behavior_of(name: String) -> EnemyBehavior:
	if not _behaviors.has(name):
		var path := BEHAVIORS_DIR + name + ".gd"
		if ResourceLoader.exists(path):
			_behaviors[name] = load(path).new()
		else:
			push_error("Comportement d'ennemi inconnu : " + name)
			_behaviors[name] = EnemyBehavior.new()
	return _behaviors[name]


static func kind_index(id: String) -> int:
	return KIND_INDEX.get(id, -1)


## Erreurs de enemies.json (appelée par check_data.gd).
static func validate_kinds() -> PackedStringArray:
	var errors := PackedStringArray()
	if KINDS.size() < 3:
		errors.append("enemies.json : il faut au moins les trois Flétris d'origine")
	var seen := {}
	for k in KINDS:
		var id := str(k.get("id", ""))
		if id == "" or seen.has(id):
			errors.append("enemies.json : identifiant absent ou en double « %s »" % id)
		seen[id] = true
		for f in ["name", "hp", "speed", "damage", "radius", "xp", "color"]:
			if not k.has(f):
				errors.append("enemies.json, %s : champ « %s » manquant" % [id, f])
		if not ResourceLoader.exists(BEHAVIORS_DIR + str(k.get("behavior", "")) + ".gd"):
			errors.append("enemies.json, %s : comportement inconnu « %s »" % [id, k.get("behavior", "")])
		if float(k.get("radius", 0.0)) > MAX_RADIUS:
			errors.append("enemies.json, %s : rayon supérieur à MAX_RADIUS (%d)" % [id, MAX_RADIUS])
		if k.get("behavior", "") == "nest" and not KIND_INDEX.has(str(k.get("spawn", ""))):
			errors.append("enemies.json, %s : sorte à faire naître inconnue « %s »" % [id, k.get("spawn", "")])
	for id in ELITES.get("excluded", []):
		if not KIND_INDEX.has(id):
			errors.append("enemies.json, élites : sorte exclue inconnue « %s »" % id)
	var known := ["rapide", "enrage", "ecorce", "epines", "invocateur", "voile", "siphon", "remanent"]
	for a in ELITES.get("affixes", {}):
		if not a in known:
			errors.append("enemies.json, élites : modificateur sans code « %s »" % a)
		elif not ELITES["affixes"][a].has("name"):
			errors.append("enemies.json, élites : modificateur « %s » sans nom" % a)
	var inv: Dictionary = ELITES.get("affixes", {}).get("invocateur", {})
	if not inv.is_empty() and not KIND_INDEX.has(str(inv.get("spawn", ""))):
		errors.append("enemies.json, élites : sorte invoquée inconnue « %s »" % inv.get("spawn", ""))
	# Apparitions de chaque région (data/regions/<id>.json, « spawn ») et Flétris ordinaires.
	var Regions = load("res://scripts/regions.gd")
	var spawn := {}
	for reg in Regions.ids():
		spawn[reg] = Regions.section(reg, "spawn")
	spawn["ordinaires"] = Content._load("enemies").get("ordinary", {})
	for reg in spawn:
		for field in ["kinds", "min_level", "max_alive"]:
			for id in spawn[reg].get(field, {}):
				if not KIND_INDEX.has(id):
					errors.append("apparitions de %s (%s) : sorte inconnue « %s »" % [reg, field, id])
	return errors


## k : indice dans KINDS ou identifiant (« tireur »).
func setup(k, p: float) -> void:
	kind = k if k is int else kind_index(str(k))
	data = KINDS[kind]
	kind_id = data["id"]
	behavior = data.get("behavior", "chase")
	_behavior = behavior_of(behavior)
	region = data.get("region", "")
	resist = data.get("resist", {})
	armor_pierce = float(data.get("armor_pierce", 0.0))
	anchored = _behavior.anchored
	# Mise à l'échelle selon la menace (main.threat) et le choix de difficulté des options.
	power = p
	damage_scale = Difficulty.damage_factor(p) * Difficulty.damage_mult()
	max_hp = data["hp"] * Difficulty.hp_factor(p) * Difficulty.hp_mult()
	hp = max_hp
	speed = data["speed"] * Difficulty.speed_factor(p)
	damage = data["damage"] * damage_scale
	radius = data["radius"]
	xp_value = data["xp"] * Difficulty.xp_factor(p)
	# Teinte du corps (charte) : sert aussi aux éclats de sa mort (fx.death).
	color = FletriArt.body_color(kind_id)
	t = randf() * 10.0
	# Les attaques ne partent pas toutes en même temps.
	cd = float(data.get("cooldown", 0.0)) * randf_range(0.4, 1.0)
	strafe = 1.0 if randf() < 0.5 else -1.0


## Caché (la Mandragore sous terre) : le tir automatique du joueur ne le prend pas pour cible.
func hidden() -> bool:
	return _behavior.hidden(self)


## Sorte qui peut devenir une élite (ni le Nid, ni ses Rejetons, ni une élite déjà faite).
func can_be_elite() -> bool:
	return not elite and not kind_id in ELITES.get("excluded", [])


## Modificateurs que cette sorte peut recevoir (le Gardien d'écorce n'a pas de bouclier d'écorce en plus).
func allowed_affixes() -> Array:
	var out := []
	var cycle: int = Difficulty.cycle_now()
	for a in ELITES.get("affixes", {}):
		if a in data.get("no_affix", []):
			continue
		# Modificateurs du New Game+ (« cycle_min » dans difficulty.json › elites › affixes).
		if cycle < int(ELITES["affixes"][a].get("cycle_min", 1)):
			continue
		out.append(a)
	return out


## Fait de cet ennemi une élite avec ces modificateurs. À appeler après setup().
func make_elite(list: Array) -> void:
	elite = true
	affixes.clear()
	var cfg: Dictionary = ELITES.get("affixes", {})
	var adjectives := PackedStringArray()
	for a in list:
		if cfg.has(a) and not a in affixes:
			affixes.append(a)
			adjectives.append(Loc.data(str(cfg[a]["name"])))
	# Nom d'élite : « Flétri cendreux et rapide » (traduit à la naissance de l'élite).
	elite_name = Loc.tc("%s %s", "élite : nom puis modificateurs") % [Loc.data(str(data["name"])), Loc.t(" et ").join(adjectives)]
	max_hp *= float(ELITES.get("hp", 3.0))
	hp = max_hp
	damage *= float(ELITES.get("damage", 1.25))
	radius = minf(MAX_RADIUS, radius * float(ELITES.get("radius", 1.2)))
	xp_value *= float(ELITES.get("xp", 5.0))
	_elite_look()
	if "rapide" in affixes:
		speed *= float(cfg["rapide"].get("speed", 1.4))
		cd_mult = float(cfg["rapide"].get("cooldown", 0.7))
		cd *= cd_mult
	if "ecorce" in affixes:
		max_shield = max_hp * float(cfg["ecorce"].get("shield", 0.5))
		shield = max_shield
	for a in ["epines", "invocateur", "voile", "siphon"]:
		if a in affixes:
			aff_cd[a] = float(cfg[a]["cooldown"]) * randf_range(0.5, 1.0)


## Animation seulement (marche, regard, éclairs) : suit la fréquence d'affichage.
func _process(delta: float) -> void:
	t += delta
	_animate(delta)
	_redraw_parts(delta)


## Logique à pas fixe : comportement, contact avec le joueur, poison.
func _physics_process(delta: float) -> void:
	if dead:
		return
	hit_flash -= delta
	var p = main.player
	var to: Vector2 = p.position - position
	var dist := to.length()
	var dir := to / dist if dist > 1.0 else Vector2.ZERO
	# La terre vivante ralentit les Flétris.
	var slow := 0.6 if main.ground.life_at(position) > 0.45 else 1.0
	if root_time > 0.0:
		# Enraciné : immobile (le tir et la charge sont suspendus), il frappe toujours au contact.
		root_time -= delta
	else:
		if dazzle_time > 0.0:
			slow *= DAZZLE_SLOW
		var under: bool = main.in_etage()
		if under:
			main.etage_foes.before(self)
		_behavior.step(self, delta, dir, dist, slow)
		if under:
			main.etage_foes.after(self, delta)
		if elite:
			_elite_step(delta, dist)
	if guard_time > 0.0:
		guard_time -= delta
	if dazzle_time > 0.0:
		dazzle_time -= delta
	var hit := damage
	if state == "charge":
		hit = float(data.get("charge_damage", damage)) * damage_scale
	if dazzle_time > 0.0:
		hit *= DAZZLE_WEAK
	if dist < radius + p.radius and not _behavior.harmless(self):
		p.take_hit(hit, self)
	if poison_time > 0.0:
		poison_time -= delta
		take_damage(poison_dps * delta, false, true)
	if not bleed_stacks.is_empty():
		_bleed_step(delta)


## Saignement : fait avancer les piqûres et inflige leurs dégâts toutes les BLEED_TICK secondes.
func _bleed_step(delta: float) -> void:
	bleed_clock += delta
	if bleed_clock < BLEED_TICK:
		return
	var step := bleed_clock
	bleed_clock = 0.0
	var dps := 0.0
	for st in bleed_stacks:
		dps += st[0] * minf(step, st[1]) / step
		st[1] -= step
	bleed_stacks = bleed_stacks.filter(func(st): return st[1] > 0.0)
	var amount := dps * step
	if amount <= 0.0:
		return
	take_damage(amount, false, true)
	if main.has_method("on_bleed_tick"):
		main.on_bleed_tick(self, amount)


## États posés par les compétences et les effets (contrat partagé avec l'arbre et le boss) :
##   « saignement » : value = dégâts par seconde pendant duration, cumulable BLEED_MAX_STACKS fois
##                    (au-delà, la piqûre la plus faible est remplacée si la nouvelle est plus forte) ;
##   « enracine »   : immobilisé pendant duration (value ignorée) ;
##   « ebloui »     : ébloui pendant duration (Aube), value = chance de critique en plus contre lui
##                    (la plus forte des deux est gardée).
func apply_status(status: String, value: float, duration: float) -> void:
	if dead or duration <= 0.0:
		return
	match status:
		"saignement":
			if value <= 0.0:
				return
			if bleed_stacks.size() < BLEED_MAX_STACKS:
				bleed_stacks.append([value, duration])
			else:
				var weakest := 0
				for i in bleed_stacks.size():
					if bleed_stacks[i][0] < bleed_stacks[weakest][0]:
						weakest = i
				if value >= bleed_stacks[weakest][0]:
					bleed_stacks[weakest] = [value, duration]
		"enracine":
			# Une sorte marquée "no_root": true dans enemies.json (colosse de la forêt pétrifiée) ne se laisse pas retenir.
			if data.get("no_root", false) or get("no_root") == true:
				return
			var fresh := root_time <= 0.0
			root_time = maxf(root_time, duration)
			if fresh and main.has_method("on_enemy_rooted"):
				main.on_enemy_rooted(self)
		"ebloui":
			dazzle_value = maxf(dazzle_value if dazzle_time > 0.0 else 0.0, value)
			dazzle_time = maxf(dazzle_time, duration)
		_:
			push_warning("État d'ennemi inconnu : " + status)


## Saignée : consomme tous les saignements et renvoie mult × les dégâts qu'ils auraient
## encore infligés (à appliquer par l'appelant).
func burst_bleed(mult: float) -> float:
	# L'éclatement (Saignée) frappe juste après : sa mort sera « sang » (enemy_remains.gd).
	_burst_hint = true
	var left := 0.0
	for st in bleed_stacks:
		left += st[0] * maxf(0.0, st[1])
	bleed_stacks = []
	bleed_clock = 0.0
	return left * mult


func is_bleeding() -> bool:
	return not bleed_stacks.is_empty()


## Progression de l'annonce en cours, de 0 (début) à 1 (l'attaque part).
func windup_ratio() -> float:
	if state != "windup":
		return 0.0
	return clampf(1.0 - state_t / maxf(0.01, float(data.get("windup", 1.0))), 0.0, 1.0)


## Tire une épine (ou une boule de cendre) depuis le bord de la silhouette.
func _shoot(d: Vector2, spd: float, dmg: float, life: float, look := "") -> void:
	var th = Thorn.new()
	th.main = main
	th.position = position + d * (radius + 6.0)
	th.vel = d * spd
	th.damage = dmg * damage_scale
	th.life = life
	th.look = look
	main.projectiles_layer.add_child(th)


## Modificateurs d'élite actifs à chaque pas : rage, bouclier, couronne d'épines, invocation.
func _elite_step(delta: float, dist: float) -> void:
	var cfg: Dictionary = ELITES["affixes"]
	if "enrage" in affixes and not enraged and hp < max_hp * float(cfg["enrage"].get("below", 0.5)):
		enraged = true
		speed *= float(cfg["enrage"].get("speed", 1.3))
		damage *= float(cfg["enrage"].get("damage", 1.5))
		if main.get("fx") != null:
			main.fx.ring(position, radius, radius * 3.0, 0.4, Art.ec("cendre"), 4.0)
			main.fx.text(position + Vector2(0, -radius - 30), Loc.t("Enragé !"), Art.ec("cendre", "clair"), 16, 1.0)
	if max_shield > 0.0:
		shield_wait -= delta
		if shield_wait <= 0.0 and shield < max_shield:
			shield = minf(max_shield, shield + max_shield * float(cfg["ecorce"].get("regen", 0.25)) * delta)
	if aff_state != "":
		aff_t -= delta
		if aff_t <= 0.0:
			_affix_attack(aff_state)
			aff_state = ""
		return
	for a in aff_cd:
		aff_cd[a] -= delta
		if aff_cd[a] <= 0.0 and dist < 900.0:
			if a == "invocateur":
				young = young.filter(func(y): return is_instance_valid(y) and not y.dead)
				if young.size() >= int(cfg[a].get("max_young", 4)):
					aff_cd[a] = 1.0
					continue
			# Voilé : il ne saute que s'il est loin du héros (et jamais une sorte immobile).
			if a == "voile":
				if anchored or dist < float(cfg[a].get("range_min", 260.0)):
					aff_cd[a] = 1.0
					continue
				blink_to = _blink_target()
			# Siphonneur : le cercle ne s'annonce que si le héros est tout près.
			if a == "siphon" and dist > float(cfg[a].get("radius", 300.0)) * 1.1:
				aff_cd[a] = 0.5
				continue
			aff_state = a
			aff_t = float(cfg[a].get("windup", 0.7))
			aff_cd[a] = float(cfg[a]["cooldown"]) * cd_mult
			return


func _affix_attack(a: String) -> void:
	var c: Dictionary = ELITES["affixes"][a]
	match a:
		"epines":
			var n := int(c.get("count", 10))
			var phase := randf() * TAU
			for i in n:
				_shoot(Vector2.from_angle(phase + TAU * i / n), float(c["shot_speed"]), float(c["shot_damage"]), float(c["shot_life"]))
			strike_t = 0.0
		"invocateur":
			for i in int(c.get("count", 2)):
				var at := position + Vector2.from_angle(randf() * TAU) * (radius + 16.0)
				main.spawn_enemy_kind(c["spawn"], at, power, self)
		"voile":
			# Il disparaît d'ici et reparaît là où l'annonce l'a marqué (gardé dans le monde).
			var from := position
			position = blink_to
			if main.get("fx") != null:
				main.fx.ring(from, radius * 0.4, radius * 2.2, 0.35, Art.ec("vent", "clair"), 3.0)
				main.fx.ring(position, radius * 2.2, radius * 0.4, 0.35, Art.ec("vent"), 3.0)
		"siphon":
			# Sève volée à qui reste dans le cercle : le siphonneur se soigne du même coup.
			var p = main.player
			if p.position.distance_to(position) < float(c.get("radius", 300.0)) + p.radius:
				p.take_hit(float(c.get("damage", 9.0)) * damage_scale, null)
				hp = minf(max_hp, hp + max_hp * float(c.get("heal", 0.12)))
				if main.get("fx") != null:
					main.fx.ring(p.position, p.radius, p.radius * 2.6, 0.35, Art.ec("seve"), 3.0)
					main.fx.ring(position, radius * 2.0, radius, 0.35, Art.ec("seve", "clair"), 3.0)


## Voilé : où il reparaîtra, près du héros, dans les limites du monde.
func _blink_target() -> Vector2:
	var c: Dictionary = ELITES["affixes"]["voile"]
	var p = main.player
	var half: float = float(main.WORLD_HALF) - 40.0
	var at: Vector2 = p.position + Vector2.from_angle(randf() * TAU) * (float(c.get("distance", 150.0)) + radius)
	# Sous terre : jamais dans la roche hors des chambres (l'annonce s'y dessinait, hors d'atteinte).
	if main.has_method("in_etage") and main.in_etage() and main.get("etage_map") != null:
		at = main.etage_map.keep_inside(at, radius)
	return at.clamp(Vector2(-half, -half), Vector2(half, half))


## Rémanent : à sa mort, une poche de cendre s'annonce au sol puis éclate (comme le Boursouflé).
func _leave_afterblast() -> void:
	var c: Dictionary = ELITES["affixes"]["remanent"]
	var b = Blast.new()
	b.main = main
	b.position = position
	b.radius = float(c.get("radius", 130.0))
	b.delay = float(c.get("delay", 1.1))
	b.damage = float(c.get("damage", 18.0)) * damage_scale
	b.enemy_damage = float(c.get("enemy_damage", 30.0)) * power
	b.color = Art.ec("saignement")
	# Différé (on est dans le parcours des ennemis) ; pas posé si le héros est mort entre-temps
	# (main.player_died a vidé les tirs).
	var m = main
	var deaths = m.get("deaths")
	(func():
		if is_instance_valid(m) and m.get("deaths") == deaths:
			m.projectiles_layer.add_child(b)
		else:
			b.free()).call_deferred()


## Progression de l'annonce d'un modificateur d'élite, de 0 à 1.
func affix_ratio() -> float:
	if aff_state == "":
		return 0.0
	var w := float(ELITES["affixes"][aff_state].get("windup", 0.7))
	return clampf(1.0 - aff_t / maxf(0.01, w), 0.0, 1.0)


## « poison_resist » de la sorte (enemies.json) : part du poison ignorée (Lichen cuirassé du marais).
func apply_poison(dps: float, duration: float) -> void:
	dps *= 1.0 - float(data.get("poison_resist", 0.0))
	poison_dps = maxf(poison_dps if poison_time > 0.0 else 0.0, dps)
	poison_time = maxf(poison_time, duration)


## Tué d'office (Cœur purifié, boss vaincu : tout ce qui est près tombe) : ni esquive, ni garde,
## ni écorce ne le sauvent ; même mort et mêmes restes qu'un coup direct.
func purge() -> void:
	if dead:
		return
	guard_time = 0.0
	shield = 0.0
	_purging = true
	take_damage(hp + 1.0, false)
	_purging = false


var _purging := false


func take_damage(amount: float, crit: bool, dot := false) -> void:
	if dead:
		return
	if not dot and not _purging and _behavior.dodge(self):
		return
	if guard_time > 0.0:
		amount *= 1.0 - guard_cut
	amount *= _behavior.damage_mult(self)
	var shown := amount
	if max_shield > 0.0:
		shield_wait = float(ELITES["affixes"]["ecorce"].get("regen_delay", 4.0))
		var soak := minf(shield, amount)
		shield -= soak
		amount -= soak
	var before := hp
	hp -= amount
	if _over:
		# Barre de vie : redessinée au prochain tour du calque des états (_over_step).
		if over_period > 0.0:
			_over_hit = true
		else:
			_over.queue_redraw()
	if not dot:
		_hit_feel(shown, crit)
	if hp <= 0.0:
		dead = true
		_behavior.on_death(self)
		if main.in_etage():
			main.etage_foes.on_death(self)
		if "remanent" in affixes:
			_leave_afterblast()
		_leave_remains(amount - maxf(before, 0.0), dot)
		main.on_enemy_killed(self)
		queue_free()
	_burst_hint = false


## Ressenti d'un coup direct (data/feel.json) : éclair, recul visible à l'opposé du Porte-Graine,
## éclats, et pour un coup lourd ou critique, secousse et arrêt sur image. Rien ne change le jeu.
func _hit_feel(shown: float, crit: bool) -> void:
	var heavy: bool = shown >= max_hp * main.fx.feel("heavy", "enemy_frac", 0.4)
	hit_flash_dur = main.fx.feel("recoil", "flash_crit" if crit else "flash", 0.08)
	hit_flash = hit_flash_dur
	hit_kick = main.fx.feel("recoil", "crit" if crit else ("heavy" if heavy else "normal"), 0.2)
	if elite:
		hit_kick *= main.fx.feel("recoil", "elite", 0.6)
	var from: Vector2 = position - main.player.position if main.player != null else -face
	hit_dir = from.normalized() if from.length() > 0.5 else -face
	main.fx.impact(position, shown, crit, radius, "", heavy)


# --- Animation (apparence seulement : rien ici ne change le jeu) ---

## Direction du regard (lissée), phase de la marche et part de la pleine course.
var face := Vector2.RIGHT
var walk := 0.0
var moving := 0.0
var _last_pos := Vector2.INF
## Temps depuis le dernier coup parti (tir, crachat, couronne d'épines), -1 sinon : éclair de la frappe.
var strike_t := -1.0
const STRIKE_TIME := 0.22


func _animate(delta: float) -> void:
	if _last_pos == Vector2.INF:
		_last_pos = position
	var moved := minf(position.distance_to(_last_pos), speed * delta * 2.0)
	_last_pos = position
	var v := moved / maxf(delta, 0.001)
	moving = lerpf(moving, clampf(v / maxf(speed, 1.0), 0.0, 1.0), 1.0 - exp(-8.0 * delta))
	walk += v * delta / maxf(radius * 0.9, 4.0)
	face = face.slerp(_target_face(), 1.0 - exp(-12.0 * delta)).normalized()
	if strike_t >= 0.0:
		strike_t += delta
		if strike_t > STRIKE_TIME:
			strike_t = -1.0


func _target_face() -> Vector2:
	if state != "":
		return attack_dir
	if main == null or main.player == null:
		return face
	var to: Vector2 = main.player.position - position
	return to.normalized() if to.length() > 1.0 else face


## Vrai entre Enemy.burst_bleed et le coup qui suit (éclatement de la Saignée).
var _burst_hint := false


## Mort : la silhouette meurt selon l'élément du coup final (enemy_remains.gd : fumée, éclats,
## tranche, cendres au vent, lumière, pierre, sève), puis une pousse de vie sort à sa place.
## excess : dégâts au-delà de la vie restante (surpuissance) ; dot : coup d'un état (poison, saignement).
## Apparence seulement : rien ici ne change le jeu.
func _leave_remains(excess := 0.0, dot := false) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var r = Remains.new()
	r.kind_id = kind_id
	r.radius = radius
	# Sprites cuits : la mort part de l'image affichée, du même côté.
	r.face = Vector2(_side, 0.0) if _sprite != null else face
	r.sprite = Remains.enemy_frame(self)
	r.side = _side
	r.elite = elite
	r.position = position
	r.color = color
	var fx = main.get("fx") if main != null else null
	if fx != null and "hit_branch" in fx:
		var by := ""
		if _burst_hint:
			by = "saignement"
		elif dot:
			by = "poison" if poison_time > 0.0 else ("saignement" if is_bleeding() else "")
		r.style = Remains.death_style(fx.hit_branch, fx.hit_form, fx.hit_element, by)
		var from: Vector2 = position - main.player.position if main.player != null else hit_dir
		r.dir = from.normalized() if from.length() > 0.5 else (hit_dir if hit_dir != Vector2.ZERO else Vector2.RIGHT)
		r.power = fx.overkill_power(excess, max_hp)
		if elite and main.has_method("region_at"):
			r.region = main.region_at(position)
		# Série de tués rapprochés : seulement les coups du héros (pas la purification du Cœur).
		if fx.player_hit or dot or _burst_hint:
			fx.note_kill()
	# Mort en série : les restes apparaissent au fil des pas suivants (main.death_fx).
	if main != null and main.has_method("death_fx"):
		main.death_fx(func(): parent.add_child.call_deferred(r))
	else:
		parent.call_deferred("add_child", r)


# --- Dessin ---

## Pose transmise au dessin de la silhouette (fletri_art.gd).
func pose() -> Dictionary:
	var o := {"walk": walk, "moving": moving, "state": state, "k": windup_ratio()}
	if hit_flash > 0.0:
		o["flash"] = clampf(hit_flash / maxf(hit_flash_dur, 0.01), 0.0, 1.0)
	if strike_t >= 0.0:
		o["strike"] = strike_t / STRIKE_TIME
	if enraged:
		o["tint"] = Color(Art.ec("cendre"), 0.28)
	elif poison_time > 0.0:
		# Teinte légère : sur les corps clairs des communs (cendre grise, #151), 0,3 de violet les
		# faisait passer pour des Flétris de Spore ; l'état se lit surtout par ses bulles (_draw_over).
		o["tint"] = Color(Art.ec("poison"), 0.14)
	elif not bleed_stacks.is_empty():
		o["tint"] = Color(Art.ec("saignement", "clair"), 0.22)
	_behavior.pose(self, o)
	return o


## Couches : le sol (ombre, aura, annonce, dessous de l'élite) ; la silhouette et ce qui la recouvre
## (états, signes d'élite, barre de vie) par deux enfants.
## Rendu par défaut (sprite_bake.gd) : la silhouette est une image cuite (un quadrilatère), retournée
## gauche/droite, redessinée 24 fois par seconde ; le sol est une Part posée sur la couche du sol de
## main.gd (enemy_ground_layer), sous tous les acteurs : les annonces ne passent jamais sur un Flétri.
## Ancien rendu (« --no-sprites ») : la silhouette n'est redessinée qu'une douzaine de fois par
## seconde, et pas hors de l'écran (plus souvent pendant une action) ; entre deux dessins, elle tourne
## avec le regard ; le sol est dessiné par l'ennemi lui-même.
class Part extends Node2D:
	var e
	var top := false
	## Sprite cuit (sprite_bake.gd) : dessine l'image de l'atlas.
	var sprite := false
	## Couche du sol (ombre, annonces, auras).
	var ground := false

	func _draw() -> void:
		if ground:
			e._draw_ground(self)
		elif sprite:
			e._draw_sprite(self)
		elif top:
			e._draw_over(self)
		else:
			e._draw_body(self)


const BODY_PERIOD := 1.0 / 12.0
var _body: Part
var _over: Part
var _body_face := Vector2.RIGHT
var _body_clock := 0.0
## Rendu cuit : l'image de l'atlas, son côté (1 : droite, -1 : gauche), son inclinaison (ancien dessin),
## le regard cuit (sorte dessinée, indice dans Sprites.LOOKS), et vrai si la pose vient de l'atlas.
var _sprite: Part
var _ground: Part
var _side := 1.0
var _tilt := 0.0
var _look := 1
var _baked := false
## Toile des annonces (draw_attack des comportements) : le sol, ou l'ennemi lui-même.
var gc: CanvasItem = self
## Le sol a encore quelque chose à effacer (une annonce vient de finir).
var _ground_dirty := false
const SPRITE_PERIOD := 1.0 / 24.0


func _ready() -> void:
	_body = Part.new()
	_body.e = self
	add_child(_body)
	if Sprites.enabled:
		_sprite = Part.new()
		_sprite.e = self
		_sprite.sprite = true
		etage_look = _etage_look()
		_sprite.material = Sprites.material(elite, etage_look)
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(_sprite)
		_ground = Part.new()
		_ground.e = self
		_ground.ground = true
		var layer = main.get("enemy_ground_layer") if main != null else null
		if layer != null:
			layer.add_child(_ground)
			_ground.position = position
		else:
			_ground.show_behind_parent = true
			add_child(_ground)
		Sprites.request(kind_id)
	_over = Part.new()
	_over.e = self
	_over.top = true
	add_child(_over)
	_body_clock = randf() * BODY_PERIOD
	_body_face = face if is_processing() else _target_face()
	_side = 1.0 if _body_face.x >= 0.0 else -1.0


func _exit_tree() -> void:
	if _ground != null and is_instance_valid(_ground) and _ground.get_parent() != self:
		_ground.queue_free()


## Variante d'étage (W7, Flétris terrés) : 0 en surface, sinon le numéro lu par sprite_tint.gdshader
## (Sprites.ETAGE_LOOKS), fixé à la naissance d'après la palette de l'étage où le Flétri naît.
var etage_look := 0


func _etage_look() -> int:
	# Pas d'autoload ici (les tests préchargent ce script) : la palette vient de la carte d'étage du monde.
	if main == null or not main.has_method("in_etage") or not main.in_etage():
		return 0
	# Un Flétri né de l'étage (F-F, région « descente ») a déjà ses couleurs : ni teinte ni accessoire.
	if str(data.get("region", "")) == "descente":
		return 0
	return Sprites.look_of(str(main.etage_map.palette))


## Atlas de l'élite d'une sorte qui dessine elle-même ses marques (DRAWS_ELITE), "" sinon.
var _elite_key := ""


func _atlas_key() -> String:
	return _elite_key if _elite_key != "" else kind_id


## Élite faite après la naissance (make_elite) : liseré doré par le matériau du sprite, ou atlas
## d'élite de la sorte (cuit à la demande, collier à la couleur de la région où elle est née).
func _elite_look() -> void:
	if _sprite == null:
		return
	if elite and _draws_elite():
		if elite_region == "" and main != null and main.has_method("region_at"):
			elite_region = main.region_at(position)
		_elite_key = Sprites.elite_key(kind_id, elite_region)
		Sprites.request(kind_id, {"elite": true, "region": elite_region})
	_sprite.material = Sprites.material(elite and not _draws_elite(), etage_look)
	_sprite.queue_redraw()


## Script de dessin « Bestiaire d'herbier » de la sorte (null : ancien dessin).
func _art():
	return Sprites.script_of(kind_id) if _sprite != null else null


func _draws_elite() -> bool:
	var art = _art()
	return art != null and bool(Sprites._const(art, "DRAWS_ELITE", false))


func _ground_redraw() -> void:
	if _ground != null:
		_ground.queue_redraw()
	else:
		queue_redraw()


## Redessine ce qui bouge, et seulement cela (appelé par _process).
func _redraw_parts(delta: float) -> void:
	var busy := (state != "" and not _behavior.calm(self)) or hit_flash > 0.0 or strike_t >= 0.0 or aff_state != ""
	if busy or behavior == "guard" or elite:
		_ground_redraw()
		_ground_dirty = true
	elif _ground_dirty:
		_ground_dirty = false
		_ground_redraw()
	if _sprite != null and is_processing():
		if _ground != null and _ground.get_parent() != self:
			_ground.position = position
		_redraw_sprite(delta, busy)
		return
	_body_clock -= delta
	var turn := absf(angle_difference(_body_face.angle(), face.angle()))
	if (busy or turn > 0.3 or _body_clock <= 0.0) and _on_screen():
		_body_clock += BODY_PERIOD
		if _body_clock < 0.0:
			_body_clock = BODY_PERIOD
		_body_face = face
		_body.queue_redraw()
	_body.rotation = angle_difference(_body_face.angle(), face.angle())
	# Recul du coup reçu : poussé d'un coup, il revient en douceur (apparence seulement).
	var kk := clampf(hit_flash / maxf(hit_flash_dur, 0.01), 0.0, 1.0)
	var knock := (hit_dir if hit_dir != Vector2.ZERO else -face) * radius * hit_kick * kk * kk
	_body.position = knock
	_over.position = knock
	_over_step(delta)


## États, barre de vie et signes d'élite (_draw_over). En fin de partie, chaque Flétri porte poison,
## saignement, racines et éblouissement à la fois et il est touché à chaque image : redessiné à chaque
## image, ce calque coûtait ~0,1 ms par Flétri (20 ms par image à 200 Flétris, banc --bench-save).
## En jeu (OVER_PERIOD > 0, voir main.gd), il est redessiné au plus 24 fois par seconde, comme l'image
## cuite du corps, et pas hors de l'écran ; les captures le redessinent à chaque image, comme avant.
static var over_period := 0.0
var _over_clock := 0.0

func _over_step(delta := 0.0) -> void:
	var live := root_time > 0.0 or poison_time > 0.0 or dazzle_time > 0.0 or not bleed_stacks.is_empty() or guard_time > 0.0
	if not (elite or live or _over_dirty or _over_hit):
		return
	if over_period > 0.0:
		_over_clock -= delta
		if _over_clock > 0.0 or not _on_screen():
			return
		_over_clock = maxf(_over_clock + over_period * (2.0 if lod_level() >= 1 else 1.0), 0.0)
	_over_dirty = live
	_over_hit = false
	_over.queue_redraw()


## Rendu cuit : retournement gauche/droite au lieu de tourner, regard cuit en trois angles, image de
## l'atlas redessinée 24 fois par seconde (une image ne coûte qu'un quadrilatère).
func _redraw_sprite(delta: float, busy: bool) -> void:
	_body_clock -= delta
	var fc: Array = Sprites.facing(face, _side)
	var flip: bool = fc[0] != _side
	if (busy or flip or fc[2] != _look or _body_clock <= 0.0) and _on_screen():
		var period := SPRITE_PERIOD * (2.0 if lod_level() >= 2 and not elite else 1.0)
		_body_clock += period
		if _body_clock < 0.0:
			_body_clock = period
		_side = fc[0]
		_tilt = fc[1]
		_look = fc[2]
		var a = Sprites.atlas_of(_atlas_key())
		if a == null or (_elite_key != "" and not Sprites.atlases.has(_elite_key)):
			# Pas encore cuite, ou rendue pour tenir le budget de mémoire : cuite (ou relue) bientôt.
			Sprites.request(kind_id)
			if _elite_key != "":
				Sprites.request(kind_id, {"elite": true, "region": elite_region})
		var cooked: bool = a != null and Sprites.usable(pose(), a)
		_sprite.queue_redraw()
		if not cooked or _baked != cooked:
			_body.queue_redraw()
		if _baked != cooked or flip:
			# L'ombre suit le côté (et n'est plus dessinée par le dessin direct).
			_ground_redraw()
		_baked = cooked
		if flip and etage_look > 0:
			_over.queue_redraw()
	_body.rotation = 0.0
	var kk := clampf(hit_flash / maxf(hit_flash_dur, 0.01), 0.0, 1.0)
	var knock := (hit_dir if hit_dir != Vector2.ZERO else -face) * radius * hit_kick * kk * kk
	_body.position = knock
	_sprite.position = knock
	_over.position = knock
	_over_step(delta)


func _draw_sprite(ci: CanvasItem) -> void:
	if not is_processing():
		# Flétri figé (galeries) : l'image de sa pose si la sorte est cuite.
		var fc: Array = Sprites.facing(_target_face(), _side)
		_side = fc[0]
		_tilt = fc[1]
		_look = fc[2]
		_baked = Sprites.draw(ci, _atlas_key(), radius, _side, _tilt, t, pose(), _look)
		return
	if _baked:
		Sprites.draw(ci, _atlas_key(), radius, _side, _tilt, t, pose(), _look)


## Hors de l'écran (avec une marge), la silhouette n'est pas redessinée.
func _on_screen() -> bool:
	var vp := get_viewport()
	if vp == null:
		return true
	var view := vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()
	return view.grow(radius * 3.0 + 40.0).has_point(global_position)


## Vrai tant qu'un état visible vient de finir : un dernier dessin l'efface.
var _over_dirty := false
## Touché depuis le dernier dessin du calque des états (barre de vie à refaire).
var _over_hit := false


func _draw() -> void:
	if _ground == null:
		_draw_ground(self)


## Le sol de l'ennemi : ombre (rendu cuit), aura du gardien, annonce de l'attaque, dessous de l'élite.
func _draw_ground(ci: CanvasItem) -> void:
	gc = ci
	var f := face if is_processing() else _target_face()
	if _ground != null:
		_draw_shadow(ci)
	if behavior == "guard":
		_draw_guard_aura()
	_draw_attack(f)
	if elite:
		_draw_elite_under(f)
	gc = self


## Ombre au sol du rendu cuit : relevée à la cuisson (sorte dessinée) ou celle de l'ancien dessin.
func _draw_shadow(ci: CanvasItem) -> void:
	var a = Sprites.atlas_of(_atlas_key())
	if a == null or not a.scripted:
		if _art() != null and not _baked:
			return
		var sr := radius * (1.15 if behavior == "nest" else 1.0)
		ci.draw_colored_polygon(Art.ellipse(Vector2(0, sr * Art.OMBRE_DECALAGE * 0.5), sr * 1.05, sr * 0.75, 18), Art.c("ombre"))
		return
	if not _baked and is_processing():
		return
	var k: float = Sprites.size_of(a, radius)
	var c: Vector2 = a.shadow_c * k
	c.x *= _side
	ci.draw_colored_polygon(Art.ellipse(c, a.shadow_r.x * k, a.shadow_r.y * k, 24), Art.c("ombre"))


## Lot de triangles partagé : la silhouette entière part en un seul appel de rendu.
static var _batch = DrawBatch.new()

func _draw_body(ci: CanvasItem) -> void:
	var f := _body_face if is_processing() else _target_face()
	if _sprite != null:
		# Rendu cuit : l'atlas dessine la pose ; sinon, dessin direct, retourné aussi.
		if _baked:
			return
		Sprites.fallback += 1
		f = Vector2(_side, 0.0)
		var art = _art()
		if art != null:
			_draw_art_direct(ci, art)
			return
	# L'ombre tourne avec la silhouette entre deux dessins : on la garde ronde et centrée.
	var sr := radius * (1.15 if behavior == "nest" else 1.0)
	var o := pose()
	# Les Flétris figés (galeries, planches de la charte) gardent le tracé exact de leur pose.
	if _sprite == null and is_processing() and Silhouettes.cacheable(o):
		Silhouettes.draw(ci, kind_id, radius, sr, f, t, o)
		return
	Silhouettes.live += 1
	if _sprite == null:
		_batch.draw_colored_polygon(Art.ellipse(Vector2(0, sr * Art.OMBRE_DECALAGE * 0.5), sr * 1.05, sr * 0.75, 14), Art.c("ombre"))
	FletriArt.draw(_batch, kind_id, Vector2.ZERO, radius, f, t, o)
	_batch.flush(ci)


## Dessin direct d'une sorte dessinée, en attendant sa cuisson (ou figée sans atlas).
func _draw_art_direct(ci: CanvasItem, art) -> void:
	var o := pose()
	var p := o.duplicate()
	p["t"] = t
	var look := face.angle() if _side > 0.0 else PI - face.angle()
	p["look"] = clampf(wrapf(look, -PI, PI), -0.6, 0.6)
	if o.has("flash"):
		p["hit"] = o["flash"]
	if state == "charge":
		p["charge"] = 1.0
	if elite and _draws_elite():
		p["elite"] = true
		p["region"] = elite_region
	var k := Sprites.ELITE_SCALE if elite else 1.0
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(k * _side, k))
	art.draw(ci, Sprites._feet(float(data.get("radius", radius))), float(art.HEIGHT), p)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	Ink.flash = 0.0


## Haut du dessin (pixels du jeu, relatif à la position) : la barre de vie et le nom passent au-dessus.
func _top_y() -> float:
	var art = _art()
	if art == null:
		return -radius
	var a = Sprites.atlas_of(_atlas_key())
	if a != null:
		return a.top * Sprites.size_of(a, radius)
	return Sprites.FEET * float(data.get("radius", radius)) - float(art.HEIGHT) * (Sprites.ELITE_SCALE if elite else 1.0)


## Centre des signes d'état : le milieu du corps d'une sorte dessinée, la position sinon.
func _mid() -> Vector2:
	if _art() == null:
		return Vector2.ZERO
	return Vector2(0, (_top_y() + Sprites.FEET * radius) * 0.5)


## Niveau de détail des Flétris selon leur nombre (étude du 2/12, docs/performances.md, choix d'Antoine) :
## 0 : tout ; 1 : états en un seul appel de rendu par Flétri (sans lissage des traits), redessinés
## deux fois moins souvent, trois gouttes de saignement au plus ; 2 : un point de couleur par état
## au-dessus de la tête, et l'image du corps redessinée 12 fois par seconde. Posé par main.gd selon le
## nombre de Flétris, en jeu et au banc seulement (0 dans les tests et les captures) ; lod_force
## (« -- --lod=N ») le fixe.
const LOD_1 := 60
const LOD_2 := 90
## Écart avant de remonter d'un niveau (évite de basculer à chaque Flétri qui naît ou meurt).
const LOD_HYST := 8


static func lod_for(n: int, current: int) -> int:
	var up := 2 if n > LOD_2 else (1 if n > LOD_1 else 0)
	if up >= current:
		return up
	# Redescendre seulement nettement sous le seuil.
	if current == 2 and n > LOD_2 - LOD_HYST:
		return 2
	if current >= 1 and n > LOD_1 - LOD_HYST:
		return 1
	return up
static var lod := 0
static var lod_force := _lod_arg()


static func _lod_arg() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lod="):
			return int(a.substr(6))
	return -1

static var _lod_batch = null


static func lod_level() -> int:
	return lod if lod_force < 0 else lod_force


func _draw_over(ci: CanvasItem) -> void:
	var level := lod_level()
	if level >= 2:
		_draw_over_pips(ci)
		return
	if etage_look > 0:
		var a = Sprites.atlas_of(_atlas_key())
		if a != null:
			var fr: Dictionary = Sprites.frame(_atlas_key())
			if not fr.is_empty():
				var k: float = Sprites.size_of(a, radius)
				var rc: Rect2 = fr["rect"]
				EtageAccessoires.draw(ci, etage_look, Rect2(rc.position * k, rc.size * k), _side)
	if level >= 1:
		if _lod_batch == null:
			_lod_batch = DrawBatch.new()
		_lod_batch.clear()
		_draw_states(_lod_batch, 3)
		_lod_batch.flush(ci)
	else:
		_draw_states(ci, 1000)
	if guard_time > 0.0:
		_draw_guarded(ci)
	if elite:
		_draw_elite_over(ci)
	_draw_bar(ci)


## Niveau 2 : un point par état (couleur de l'élément, liseré d'encre) au-dessus de la tête.
func _draw_over_pips(ci: CanvasItem) -> void:
	var els: Array = []
	if root_time > 0.0:
		els.append("racine")
	if poison_time > 0.0:
		els.append("poison")
	if dazzle_time > 0.0:
		els.append("lumiere")
	if not bleed_stacks.is_empty():
		els.append("saignement")
	if not els.is_empty():
		if _lod_batch == null:
			_lod_batch = DrawBatch.new()
		_lod_batch.clear()
		var y := _top_y() - 4.0
		var step := 7.0
		var x0 := -step * (els.size() - 1) / 2.0
		for i in els.size():
			var c := Vector2(x0 + i * step, y)
			_lod_batch.disc(c, 3.6, Art.c("contour"), 10)
			_lod_batch.disc(c, 2.6, Art.ec(els[i], "clair"), 10)
		_lod_batch.flush(ci)
	if guard_time > 0.0:
		_draw_guarded(ci)
	if elite:
		_draw_elite_over(ci)
	_draw_bar(ci)


## États : le motif de l'élément de chaque effet (charte, § 3). max_drops : gouttes de saignement au plus.
func _draw_states(ci, max_drops: int) -> void:
	var mid := _mid()
	if root_time > 0.0:
		Art.status(ci, "racine", mid, radius, t)
	if poison_time > 0.0:
		Art.status(ci, "poison", mid, radius, t)
	if dazzle_time > 0.0:
		Art.status(ci, "lumiere", mid, radius, t)
	if not bleed_stacks.is_empty():
		Art.status(ci, "saignement", mid, radius, t * 1.25)
		# Une goutte par piqûre, en arc au-dessus de la tête.
		var n := mini(bleed_stacks.size(), max_drops)
		for i in n:
			var a := -PI / 2.0 + (i - (n - 1) / 2.0) * 0.4
			Art._drop(ci, Vector2.from_angle(a) * radius * 1.15 + (Vector2(0, _top_y() + radius) if mid != Vector2.ZERO else Vector2.ZERO), maxf(1.8, radius * 0.11), Art.ec("saignement", "clair"))


## Barre de vie (et bouclier d'écorce) : seulement quand il est entamé.
func _draw_bar(ci: CanvasItem) -> void:
	if hp >= max_hp and (max_shield <= 0.0 or shield >= max_shield):
		return
	var w := maxf(radius * 2.0, 22.0)
	var y := _top_y() - (radius * 0.95 + 14.0 if elite else 11.0)
	ci.draw_rect(Rect2(-w / 2.0 - 1.0, y - 1.0, w + 2.0, 5.0), Color(Art.c("contour"), 0.85))
	ci.draw_rect(Rect2(-w / 2.0, y, w * clampf(hp / max_hp, 0.0, 1.0), 3.0), Art.c("danger"))
	if max_shield > 0.0 and shield > 0.0:
		ci.draw_rect(Rect2(-w / 2.0, y - 4.0, w * clampf(shield / max_shield, 0.0, 1.0), 2.5), Art.ec("racine", "clair"))


## Annonce de l'attaque en cours, puis éclair de la frappe : toujours Art.telegraph (charte, § 6).
func _draw_attack(f: Vector2) -> void:
	var k := windup_ratio()
	var hit := strike_t / STRIKE_TIME if strike_t >= 0.0 else -1.0
	_behavior.draw_attack(self, k, hit)
	if elite and aff_state == "epines":
		Art.telegraph(gc, {"type": "cercle", "centre": Vector2.ZERO, "rayon": radius * 2.8}, affix_ratio(), -1.0, t)
	elif elite and aff_state == "siphon":
		Art.telegraph(gc, {"type": "cercle", "centre": Vector2.ZERO, "rayon": float(ELITES["affixes"]["siphon"].get("radius", 300.0))}, affix_ratio(), -1.0, t)
	elif elite and hit >= 0.0 and behavior in ["chase", "guard", "charger", "bomber"] and "epines" in affixes:
		Art.telegraph(gc, {"type": "cercle", "centre": Vector2.ZERO, "rayon": radius * 2.8}, 1.0, hit, t)


## Aura du Gardien d'écorce : un cercle de racines au sol, deux nœuds qui en font le tour.
func _draw_guard_aura() -> void:
	var aura := float(data.get("aura", 160.0))
	var col := Art.ec("racine")
	gc.draw_arc(Vector2.ZERO, aura, 0.0, TAU, 64, Color(col, 0.16), Art.TRAIT, true)
	for i in 2:
		var a := t * 0.4 + i * PI
		gc.draw_arc(Vector2.ZERO, aura, a, a + 0.7, 10, Color(col, 0.45), Art.TRAIT, true)
		gc.draw_circle(Vector2.from_angle(a + 0.7) * aura, 3.5, Color(Art.ec("racine", "clair"), 0.6))


## Protégé par un Gardien d'écorce : une racine le relie au gardien, une plaque d'écorce le couvre.
func _draw_guarded(ci: CanvasItem) -> void:
	var bark := Art.ec("racine", "clair")
	var to := guard_from - position
	if to.length() > radius + 4.0:
		ci.draw_line(to.normalized() * radius, to * 0.5, Color(Art.ec("racine"), 0.4), Art.TRAIT_FIN, true)
	var dir := to.normalized() if to.length() > 1.0 else Vector2.UP
	var a := dir.angle() + PI
	ci.draw_arc(Vector2.ZERO, radius + 4.0, a - 0.9, a + 0.9, 12, Art.ec("racine", "sombre"), Art.TRAIT_FORT, true)
	ci.draw_arc(Vector2.ZERO, radius + 4.0, a - 0.8, a + 0.8, 12, bark, Art.TRAIT_FIN, true)


## Région où l'élite est née (couleur de son collier).
var elite_region := ""


## Collier d'élite d'une sorte dessinée : une torsade à la couleur de la région, liserée d'or, posée au
## point NECK du script, et une gemme de corruption.
func _draw_collar(ci: CanvasItem) -> void:
	var a = Sprites.atlas_of(_atlas_key())
	if a == null:
		return
	if elite_region == "" and main != null and main.has_method("region_at"):
		elite_region = main.region_at(position)
	var reg := elite_region if Art.BESTIAIRE.has(elite_region) else str(data.get("region", ""))
	var band: Color = Art.bc(reg, "clair") if Art.BESTIAIRE.has(reg) else Art.c("elite")
	var k: float = Sprites.size_of(a, radius)
	var c: Vector2 = a.neck * k
	c.x *= _side
	var w := maxf(radius * 0.55, 6.0)
	var hh := maxf(radius * 0.18, 2.4)
	var gold := Art.c("or")
	var ring := Art.ellipse(c, w, hh, 18)
	ci.draw_colored_polygon(Art.ellipse(c + Vector2(0, 0.8), w + 1.6, hh + 1.6, 18), Art.bc("encre"))
	ci.draw_colored_polygon(ring, band)
	ring.append(ring[0])
	ci.draw_polyline(ring, gold, 1.4, true)
	# Torsade : trois perles d'or sur le devant.
	for i in 3:
		var q := c + Vector2((i - 1) * w * 0.5 * _side, hh * 0.55)
		ci.draw_circle(q, maxf(hh * 0.45, 1.3), gold)
	var g := c + Vector2(w * 0.15 * _side, hh * 0.9)
	var gs := maxf(radius * 0.14, 2.2) * (1.0 + 0.12 * sin(t * 4.0))
	ci.draw_colored_polygon(PackedVector2Array([g + Vector2(0, -gs), g + Vector2(gs * 0.7, 0), g + Vector2(0, gs), g + Vector2(-gs * 0.7, 0)]), Art.c("elite"))


## Couleur du signe d'un modificateur : celle de son élément (charte), sinon la sienne.
const AFFIX_ELEMENT := {"enrage": "cendre", "ecorce": "racine", "epines": "epine", "invocateur": "poison", "voile": "vent", "siphon": "seve", "remanent": "saignement"}

func _affix_color(a: String) -> Color:
	if AFFIX_ELEMENT.has(a):
		return Art.ec(AFFIX_ELEMENT[a])
	return Color(ELITES.get("affixes", {}).get(a, {}).get("color", "#ffffff"))


## Sous une élite : aura magenta en tirets qui tournent, couronne de pointes, signes des modificateurs.
func _draw_elite_under(f: Vector2) -> void:
	var r := radius
	var col := Art.c("elite")
	var pulse := 0.5 + 0.5 * sin(t * 3.0)
	gc.draw_circle(Vector2.ZERO, r * 1.75, Color(col, 0.06 + 0.03 * pulse))
	gc.draw_circle(Vector2.ZERO, r * 1.38, Color(col, 0.09))
	for i in 10:
		var a := i * TAU / 10.0 + t * 0.5
		gc.draw_arc(Vector2.ZERO, r * 1.6, a, a + 0.36, 6, Color(col, 0.7), Art.TRAIT_FIN, true)
	if "rapide" in affixes:
		# Traînées de vitesse derrière lui.
		var c := _affix_color("rapide")
		for i in 3:
			var u := fposmod(t * 2.2 + i / 3.0, 1.0)
			var side := f.orthogonal() * r * (i - 1) * 0.55
			var from := -f * r * (1.0 + 0.4 * u) + side
			gc.draw_line(from, from - f * r * (0.6 + 0.6 * (1.0 - u)), Color(c, 0.75 * (1.0 - u)), Art.TRAIT, true)
	if "epines" in affixes:
		# Couronne d'épines d'os, qui s'allongent pendant l'annonce.
		var k := affix_ratio()
		var n := int(ELITES["affixes"]["epines"].get("count", 10))
		for i in n:
			var d := Vector2.from_angle(i * TAU / n + t * 0.3)
			FletriArt._spike(gc, Transform2D(), d * r * 0.95, d, r * (0.3 + 0.8 * k), Art.ec("epine", "clair"), {})
	if "invocateur" in affixes:
		var c := _affix_color("invocateur")
		var k := affix_ratio()
		var ring := r * (1.7 - 0.5 * k)
		if aff_state == "invocateur":
			# Cercle d'invocation qui se referme (ce n'est pas un coup : pas de rouge).
			gc.draw_arc(Vector2.ZERO, r * (2.8 - 1.1 * k), 0.0, TAU, 40, Color(c, 0.3 + 0.5 * k), Art.TRAIT, true)
		for i in 3:
			var a := t * 1.8 + i * TAU / 3.0
			var q := Vector2.from_angle(a) * ring
			gc.draw_circle(q, r * 0.16, Color(c, 0.3))
			gc.draw_arc(q, r * 0.12, 0.0, TAU, 10, Art.ec("poison", "clair"), Art.TRAIT_FIN, true)
	if "voile" in affixes:
		# Deux contours de brume qui flottent de part et d'autre ; pendant l'annonce, le point d'arrivée
		# se resserre (ce n'est pas un coup : pas de rouge).
		var c := _affix_color("voile")
		for i in 2:
			var a := t * 1.3 + i * PI
			gc.draw_arc(Vector2.from_angle(a) * r * 0.45, r * 1.05, 0.0, TAU, 20, Color(c, 0.28), Art.TRAIT_FIN, true)
		if aff_state == "voile":
			var k := affix_ratio()
			var to := blink_to - position
			gc.draw_arc(to, r * (2.4 - 1.2 * k), 0.0, TAU, 28, Color(c, 0.35 + 0.5 * k), Art.TRAIT, true)
			gc.draw_circle(to, r * 0.5 * k, Color(Art.ec("vent", "clair"), 0.25 * k))
	if "siphon" in affixes:
		# Filets de sève qui montent vers lui ; le cercle annoncé est dessiné par _draw_attack.
		var c := _affix_color("siphon")
		for i in 3:
			var u := fposmod(t * 0.9 + i / 3.0, 1.0)
			var d := Vector2.from_angle(i * TAU / 3.0 + 0.6)
			gc.draw_circle(d * r * (2.0 - 1.1 * u), r * 0.1 * (1.0 - 0.5 * u), Color(c, 0.8 * (1.0 - u * 0.6)))
	if "remanent" in affixes:
		# Cercle de cendre en tirets, à la taille de la poche qu'il laissera à sa mort.
		var c := _affix_color("remanent")
		var br := float(ELITES["affixes"]["remanent"].get("radius", 130.0))
		for i in 12:
			var a := i * TAU / 12.0 - t * 0.25
			gc.draw_arc(Vector2.ZERO, br, a, a + 0.16, 4, Color(c, 0.3), Art.TRAIT_FIN, true)
	# Couronne de pointes : la marque des élites (moitié éclairée, moitié dans l'ombre). Une sorte
	# dessinée porte à la place un collier de sa région et un liseré doré (_draw_collar, sprite_tint).
	if _art() != null:
		return
	for i in 5:
		var d := Vector2.from_angle(-PI / 2.0 + (i - 2) * 0.42)
		FletriArt._spike(gc, Transform2D(), d * r * 0.78, d, r * (0.85 if i == 2 else 0.68), col, {})


## Par-dessus une élite : gemme de corruption, flammes de la rage, plaques d'écorce, signes, nom.
func _draw_elite_over(ci: CanvasItem) -> void:
	var r := radius
	var col := Art.c("elite")
	if _art() != null:
		if not _draws_elite():
			_draw_collar(ci)
	else:
		var g := Vector2(r * 0.05, -r * 0.55)
		ci.draw_circle(g, r * (0.22 + 0.05 * sin(t * 4.0)), Color(col, 0.25))
		ci.draw_colored_polygon(PackedVector2Array([g + Vector2(0, -r * 0.17), g + Vector2(r * 0.12, 0), g + Vector2(0, r * 0.17), g + Vector2(-r * 0.12, 0)]), col)
		ci.draw_circle(g + Vector2(-r * 0.03, -r * 0.05), maxf(r * 0.04, 1.0), Color.WHITE)
	if "enrage" in affixes:
		# Braises qui s'envolent : quelques-unes au calme, une gerbe une fois enragé.
		var n := 7 if enraged else 3
		for i in n:
			var u := fposmod(t * (1.4 if enraged else 0.8) + i / float(n), 1.0)
			var q := Vector2(sin(i * 2.3 + t * 2.0) * r * 0.8, -r * (0.2 + 1.5 * u))
			FletriArt._flake(ci, q, r * 0.09 * (1.0 - 0.5 * u), Color(Art.ec("cendre", "clair") if i % 2 else Art.ec("cendre"), 1.0 - u))
	if max_shield > 0.0 and shield > 0.0:
		# Plaques d'écorce autour du corps, d'autant plus nombreuses que le bouclier est plein.
		var plates := int(ceil(8.0 * shield / max_shield))
		for i in plates:
			var a0 := TAU * i / 8.0 - PI / 2.0 + 0.1
			ci.draw_arc(Vector2.ZERO, r + 7.0, a0, a0 + TAU / 8.0 - 0.2, 6, Art.ec("racine", "sombre"), 7.0, true)
			ci.draw_arc(Vector2.ZERO, r + 7.5, a0 + 0.04, a0 + TAU / 8.0 - 0.24, 6, Art.ec("racine"), 3.5, true)
			ci.draw_arc(Vector2.ZERO, r + 9.0, a0 + 0.1, a0 + TAU / 16.0, 4, Art.ec("racine", "clair"), 1.2, true)
	# Signes des modificateurs : un médaillon par modificateur sous la silhouette.
	var s := 11.0
	for i in affixes.size():
		var a: String = affixes[i]
		var at := Vector2((i - (affixes.size() - 1) / 2.0) * (s * 2.0 + 3.0), r + s + 5.0)
		var c := _affix_color(a)
		ci.draw_circle(at, s, Art.c("contour"))
		ci.draw_circle(at, s - 1.5, c.darkened(0.75))
		ci.draw_arc(at, s - 1.0, 0.0, TAU, 20, c, Art.TRAIT_FIN, true)
		if AFFIX_ELEMENT.has(a):
			Art.icon(ci, AFFIX_ELEMENT[a], Rect2(at - Vector2(s, s) * 0.75, Vector2(s, s) * 1.5), c)
		else:
			# « Rapide » : deux chevrons.
			for j in 2:
				var x := at.x - s * 0.35 + j * s * 0.4
				ci.draw_polyline(PackedVector2Array([Vector2(x - s * 0.2, at.y - s * 0.38), Vector2(x + s * 0.18, at.y), Vector2(x - s * 0.2, at.y + s * 0.38)]), c, Art.TRAIT, true)
	var font := ThemeDB.fallback_font
	var size := 12
	var w := font.get_string_size(elite_name, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := Vector2(-w / 2.0, _top_y() - (r * 0.95 + 14.0) - 7.0)
	ci.draw_string_outline(font, pos, elite_name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(Art.c("contour"), 0.9))
	ci.draw_string(font, pos, elite_name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col.lerp(Color.WHITE, 0.55))

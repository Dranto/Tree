## Actions que les effets déclenchés peuvent lancer (champ « do » dans res://data/).
## Chaque action reçoit ses paramètres « p » (l'effet tel qu'écrit dans les données) et le
## contexte « ctx » de l'évènement : ctx["main"] (scène de jeu), ctx["stats"], et selon
## l'évènement ctx["enemy"] ou ctx["base"]. Elle renvoie true si elle prend l'évènement en charge.
## Pour ajouter une action : l'écrire ici et la déclarer dans Content.ACTIONS.
extends RefCounted


static func run(action: String, p: Dictionary, ctx: Dictionary) -> bool:
	match action:
		"reduce_cooldown":
			return _reduce_cooldown(p, ctx)
		"spread_poison":
			return _spread_poison(p, ctx)
		"explode":
			return _explode(p, ctx)
		"survive":
			return _survive(p, ctx)
		"apply_status":
			return _apply_status(p, ctx)
		"heal":
			return _heal(p, ctx)
		"burst":
			return _burst(p, ctx)
		"status_area":
			return _status_area(p, ctx)
		"attack_salvo":
			return _attack_salvo(p, ctx)
		"cloud":
			return _cloud(p, ctx)
		"gust":
			return _gust(p, ctx)
		"tornado":
			return _tornado(p, ctx)
		"ray":
			return _ray(p, ctx)
		"overflow":
			return _overflow(p, ctx)
	push_warning("Action d'effet inconnue : " + action)
	return false


## Réduit la recharge de l'esquive (« dash »), d'une compétence, ou de toutes (« skills »).
static func _reduce_cooldown(p: Dictionary, ctx: Dictionary) -> bool:
	var player = ctx["main"].player
	if p["target"] == "dash":
		player.dash_cd = maxf(0.0, player.dash_cd - p["value"])
	elif p["target"] == "skills":
		for k in player.cds:
			player.cds[k] = maxf(0.0, player.cds[k] - p["value"])
	elif player.cds.has(p["target"]):
		player.cds[p["target"]] = maxf(0.0, player.cds[p["target"]] - p["value"])
	return true


## L'ennemi vaincu transmet son poison aux ennemis proches.
static func _spread_poison(p: Dictionary, ctx: Dictionary) -> bool:
	var main = ctx["main"]
	var e = ctx["enemy"]
	var radius: float = p["radius"]
	main.fx.ring(e.position, 10.0, radius, 0.4, Color(p.get("color", "#ffffff")), 4.0)
	for other in main.enemies_near(e.position, radius, false):
		if other != e:
			other.apply_poison(e.poison_dps, p["duration"])
	return true


## Le coup touche aussi les ennemis proches, pour une fraction de ses dégâts.
static func _explode(p: Dictionary, ctx: Dictionary) -> bool:
	var main = ctx["main"]
	var e = ctx["enemy"]
	var radius: float = p["radius"] * ctx["stats"]["area"]
	main.fx.ring(e.position, 10.0, radius, 0.3, Color(p.get("color", "#ffffff")), 4.0)
	for other in main.enemies_near(e.position, radius, false):
		if other != e and not other.dead:
			main.player_hit_enemy(other, ctx["base"] * p["factor"], false)
	return true


## Le joueur survit à un coup mortel.
static func _survive(p: Dictionary, ctx: Dictionary) -> bool:
	var main = ctx["main"]
	var player = main.player
	# Jamais plus que la vie maximale (une greffe qui laisse 60 points à un héros qui en a moins).
	player.hp = minf(float(p["hp"]), float(ctx.get("stats", {}).get("max_hp", p["hp"])))
	player.invuln = maxf(player.invuln, float(p.get("invuln", 0.0)))
	if p.has("label"):
		main.fx.text(player.position + Vector2(0, -50), Loc.data(str(p["label"])), Color(p.get("color", "#ffffff")), 22, 1.5)
	return true


## Pose un état sur l'ennemi de l'évènement : « saignement » (value = dégâts par seconde) ou
## « enracine ». Avec "scale": "base", value est une fraction des dégâts du coup (ctx["base"]).
## Les durées suivent bleed_duration / root_duration du joueur.
static func _apply_status(p: Dictionary, ctx: Dictionary) -> bool:
	var e = ctx.get("enemy")
	if e == null or not is_instance_valid(e) or e.dead:
		return false
	var value: float = p["value"]
	if p.get("scale", "") == "base":
		value *= float(ctx.get("base", 0.0))
	var duration: float = p["duration"]
	var s: Dictionary = ctx["stats"]
	if p["status"] == "saignement":
		duration *= s.get("bleed_duration", 1.0)
	elif p["status"] == "enracine":
		duration *= s.get("root_duration", 1.0)
	e.apply_status(p["status"], value, duration)
	return true


## Soigne le joueur d'une fraction de sa vie maximale.
static func _heal(p: Dictionary, ctx: Dictionary) -> bool:
	var main = ctx["main"]
	main.player.heal(ctx["stats"]["max_hp"] * p["value"])
	return true


## Centre d'une action de zone : le joueur (« at »: "player", par défaut) ou l'ennemi de l'évènement.
static func _center(p: Dictionary, ctx: Dictionary):
	if p.get("at", "player") == "enemy":
		var e = ctx.get("enemy")
		if e == null or not is_instance_valid(e):
			return null
		return e.position
	return ctx["main"].player.position


## Base des dégâts d'une action : les dégâts du joueur, ou avec « scale » une autre statistique
## (« thorns », « max_hp », « armor » × 100, « regen »…) ou « base » (la valeur de l'évènement).
static func _scale_of(p: Dictionary, ctx: Dictionary) -> float:
	var s: Dictionary = ctx["stats"]
	var key: String = str(p.get("scale", "damage"))
	if key == "base":
		return float(ctx.get("base", 0.0))
	if key == "armor":
		return float(s.get("armor", 0.0)) * 100.0
	return float(s.get(key, 0.0))


## Trop-plein de sève : « ratio » du soin qui dépasse la vie maximale (ctx["base"]) remplit une réserve ;
## quand elle atteint « threshold » × la vie maximale, elle éclate en onde : « factor » × la réserve
## (× dégâts de zone) autour du joueur, rayon « radius » × taille des zones.
static func _overflow(p: Dictionary, ctx: Dictionary) -> bool:
	var main = ctx["main"]
	var pl = main.player
	var s: Dictionary = ctx["stats"]
	# Le soin rendu par l'onde elle-même (vol de vie sur ses coups) ne remplit pas la réserve : sinon
	# onde → vol de vie → trop-plein → onde… sans fin dans une foule (pile d'appels saturée).
	if pl.has_meta("overflow_wave"):
		return false
	pl.sap_charge += float(ctx.get("base", 0.0)) * float(p["ratio"])
	var need: float = float(p["threshold"]) * float(s.get("max_hp", 100.0))
	if pl.sap_charge < need:
		return false
	var charge: float = pl.sap_charge
	pl.sap_charge = 0.0
	var radius: float = float(p["radius"]) * s.get("area", 1.0)
	main.fx.ring(pl.position, 14.0, radius, 0.4, Color(p.get("color", "#7fd36b")), 5.0)
	var dmg: float = charge * float(p["factor"]) * s.get("area_damage", 1.0)
	pl.set_meta("overflow_wave", true)
	for other in main.enemies_near(pl.position, radius):
		if not other.dead:
			main.player_hit_enemy(other, dmg, false, str(p.get("branch", "seve")))
	pl.remove_meta("overflow_wave")
	return true


## Onde d'épines : blesse les ennemis autour du centre pour « factor » × les dégâts du joueur
## (× dégâts de zone, rayon × taille des zones). C'est un coup de Ronce, sauf « branch » (Racine :
## les échardes de la Riposte).
static func _burst(p: Dictionary, ctx: Dictionary) -> bool:
	var at = _center(p, ctx)
	if at == null:
		return false
	var main = ctx["main"]
	var s: Dictionary = ctx["stats"]
	var radius: float = p["radius"] * s.get("area", 1.0)
	main.fx.ring(at, 12.0, radius, 0.3, Color(p.get("color", "#ffffff")), 4.0)
	var dmg: float = _scale_of(p, ctx) * p["factor"] * s.get("area_damage", 1.0)
	var source = ctx.get("enemy")
	for other in main.enemies_near(at, radius):
		if other != source and not other.dead:
			main.player_hit_enemy(other, dmg, false, str(p.get("branch", "ronce")))
	return true


## Pose un état (« enracine », « saignement ») sur les ennemis autour du centre. Avec "scale": "damage",
## value est une fraction des dégâts du joueur. Durées multipliées comme pour apply_status.
static func _status_area(p: Dictionary, ctx: Dictionary) -> bool:
	var at = _center(p, ctx)
	if at == null:
		return false
	var main = ctx["main"]
	var s: Dictionary = ctx["stats"]
	var radius: float = p["radius"] * s.get("area", 1.0)
	var value: float = p["value"]
	if p.get("scale", "") == "damage":
		value *= s.get("damage", 0.0)
	var duration: float = p["duration"]
	if p["status"] == "saignement":
		duration *= s.get("bleed_duration", 1.0)
	elif p["status"] == "enracine":
		duration *= s.get("root_duration", 1.0)
	main.fx.ring(at, radius * 0.2, radius, 0.45, Color(p.get("color", "#ffffff")), 5.0)
	for e in main.enemies_near(at, radius):
		if not e.dead:
			e.apply_status(p["status"], value, duration)
	return true


## Salve de l'attaque de base tout autour du joueur, avec sa forme et ses modificateurs actuels
## (attack.gd) : « count » directions.
static func _attack_salvo(p: Dictionary, ctx: Dictionary) -> bool:
	var main = ctx["main"]
	if main == null or not "player" in main or main.player == null or not "attack_rt" in main.player:
		return false
	load("res://scripts/attack.gd").salvo(main.player, int(p["count"]))
	return true


## Nuage de spores au sol autour du joueur ou de l'ennemi de l'évènement (« at ») : pendant
## « duration » s, « factor » × dégâts du joueur × dégâts de zone par seconde aux ennemis dedans,
## qu'il empoisonne aussi (rayon × taille des zones). C'est un coup de Spore.
static func _cloud(p: Dictionary, ctx: Dictionary) -> bool:
	var at = _center(p, ctx)
	if at == null:
		return false
	var main = ctx["main"]
	var s: Dictionary = ctx["stats"]
	var tick := 0.5
	var dps: float = s.get("damage", 0.0) * float(p["factor"]) * s.get("area_damage", 1.0)
	load("res://scripts/attack.gd").cloud(main, at, float(p["radius"]) * s.get("area", 1.0), float(p["duration"]), tick,
		dps * tick, int(p.get("max", 12)), "effet")
	return true


## Rafale (Vent) : blesse les ennemis autour du centre pour « factor » × les dégâts du joueur
## (× dégâts de zone, rayon × taille des zones) et les repousse de « push » pixels. Coup de Vent.
static func _gust(p: Dictionary, ctx: Dictionary) -> bool:
	var at = _center(p, ctx)
	if at == null:
		return false
	var main = ctx["main"]
	var s: Dictionary = ctx["stats"]
	var radius: float = p["radius"] * s.get("area", 1.0)
	var push: float = float(p.get("push", 0.0))
	if "skill_fx" in main and main.skill_fx != null:
		main.skill_fx.play("appel_air", {"pos": at, "r": radius / 0.45, "pull": 0.0, "dur": 0.3})
	var dmg: float = s.get("damage", 0.0) * p["factor"] * s.get("area_damage", 1.0)
	var source = ctx.get("enemy")
	for other in main.enemies_near(at, radius):
		if other == source or other.dead:
			continue
		main.player_hit_enemy(other, dmg, false, "vent")
		var d: Vector2 = other.position - at
		if push > 0.0 and d.length() > 0.1:
			load("res://scripts/vent.gd").push(other, d.normalized() * push)
	return true


## Tornade (Vent) : fait naître une tornade (réglages de skills.json › tornade, « factor » × ses
## dégâts et sa durée) au centre, lancée dans la direction joueur → centre. La compétence n'a pas
## besoin d'être acquise.
static func _tornado(p: Dictionary, ctx: Dictionary) -> bool:
	var at = _center(p, ctx)
	var main = ctx["main"]
	if at == null or main == null or not "player" in main or main.player == null:
		return false
	var pl = main.player
	if not pl.has_method("skill_object"):
		return false
	var tor = pl.skill_object("tornade")
	if tor == null:
		return false
	var dir: Vector2 = at - pl.position
	dir = dir.normalized() if dir.length() > 1.0 else pl.aim
	tor.spawn(pl, at, dir, pl.skill("tornade"), ctx["stats"], 0.0, float(p["factor"]))
	return true


## Rayon (Aube) : un rayon de lumière part de l'ennemi de l'évènement vers l'ennemi le plus proche à
## moins de « reach » px (260 par défaut) : « factor » × dégâts du joueur × dégâts des projectiles.
static func _ray(p: Dictionary, ctx: Dictionary) -> bool:
	var e = ctx.get("enemy")
	var main = ctx["main"]
	if e == null or not is_instance_valid(e) or main == null:
		return false
	var reach := float(p.get("reach", 260.0))
	var best = null
	var best_d := INF
	for o in main.enemies_near(e.position, reach):
		if o == e or o.dead:
			continue
		var d: float = o.position.distance_squared_to(e.position)
		if d < best_d:
			best_d = d
			best = o
	if best == null:
		return false
	var s: Dictionary = ctx["stats"]
	var dir: Vector2 = (best.position - e.position).normalized()
	var dmg: float = s.get("damage", 0.0) * float(p["factor"]) * s.get("projectile_damage", 1.0)
	load("res://scripts/attack.gd").beam_line(main, e.position, dir, sqrt(best_d) + 30.0, 10.0, dmg, {"form": "rayon_greffe"}, "aube", false, e)
	return true


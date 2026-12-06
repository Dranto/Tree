## Difficulté du jeu : menace des ennemis, apparitions, courbe d'expérience et choix
## Facile / Normal / Difficile. Toutes les constantes sont dans res://data/difficulty.json.
##
## La menace d'un ennemi dépend de la progression du joueur (son niveau), de l'endroit où il
## naît (profondeur dans la région) et des Cœurs de flétrissure purifiés, jamais du temps passé.
## Logique pure (aucun nœud) : utilisée par main.gd, enemy.gd, game.gd, boss.gd et build_bot.gd.
extends RefCounted

const Content = preload("res://scripts/content.gd")
const MODES := ["facile", "normal", "difficile"]


static func data() -> Dictionary:
	return Content._load("difficulty")


## Une section de difficulty.json (dictionnaire vide si elle manque).
static func section(name: String) -> Dictionary:
	return _section(name)


static func _section(name: String) -> Dictionary:
	var d = data().get(name, {})
	return d if d is Dictionary else {}


## Menace d'un ennemi né à cette profondeur (0 au bord de la région, 1 au fond), pour un joueur
## de ce niveau, avec ce nombre de Cœurs purifiés. 1 = un Flétri du début de partie.
static func threat(level: int, depth: float, hearts: int, points := -1) -> float:
	var t := _section("threat")
	var steps: float = float(level - 1) * float(t.get("per_level", 0.1))
	var max_v: float = float(t.get("max", 99.0))
	# Menace sur les points d'arbre (jalon 14.5 : retour du testeur, « le build devient vite bien plus fort
	# que les ennemis »). Désactivée par défaut (threat › points › enabled). Quand elle est active, les
	# points gagnés (niveaux + boss, Cœurs, autels, secrets) remplacent le niveau, et la pente s'accroît
	# au-delà de « free » points : + quad × (points − free)².
	var pt: Dictionary = t.get("points", {}) if t.get("points", {}) is Dictionary else {}
	if bool(pt.get("enabled", false)) and points >= 0:
		var over := maxf(float(points) - float(pt.get("free", 12.0)), 0.0)
		steps = float(pt.get("per_point", t.get("per_level", 0.1))) * float(points - 1) + float(pt.get("quad", 0.0)) * over * over
		max_v = float(pt.get("max", max_v))
	var soft := float(pt.get("soft", t.get("soft", 0.0))) if bool(pt.get("enabled", false)) and points >= 0 else float(t.get("soft", 0.0))
	var v: float = float(t.get("base", 1.0)) \
		+ steps \
		+ float(t.get("depth", 0.0)) * clampf(depth, 0.0, 1.0) \
		+ float(t.get("per_heart", 0.0)) * hearts
	# New Game+ : un plancher de menace par cycle (data/cycles.json › threat_floor), 0 au cycle 1.
	v = maxf(v, float(cycle_value("threat_floor", 0.0)))
	return soft_cap(v, max_v, soft)


## Plafond doux (équilibrage du 5/12, demande d'Antoine : un plafond en dur rend la fin trop simple une
## fois atteint) : au-delà de cap, la valeur monte encore, à « soft » fois sa pente (0 : plafond en dur).
static func soft_cap(v: float, cap: float, soft: float) -> float:
	return v if v <= cap else cap + maxf(soft, 0.0) * (v - cap)


## Autoload Cycles (jalon 14), null hors du jeu (outils sans autoloads).
static func _cycles():
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Cycles") if tree != null else null  # i18n: non


## Cycle en cours (1 = première aventure) ; 1 hors du jeu.
static func cycle_now() -> int:
	var cycles = _cycles()
	return int(cycles.current()) if cycles != null else 1


## Valeur du cycle en cours (data/cycles.json), « default » hors du jeu.
static func cycle_value(key: String, default = null):
	var cycles = _cycles()
	return cycles.value(key, default) if cycles != null else default


## Facteurs appliqués aux statistiques d'un ennemi de menace p (avant le choix de difficulté).
static func hp_factor(p: float) -> float:
	return 1.0 + float(_section("scaling").get("hp", 1.0)) * (p - 1.0)


## Les dégâts ont en plus un multiplicateur général (« damage_mult ») : la vie et la régénération
## du joueur sont faibles au début, et c'est la durée des combats qui fait la difficulté.
static func damage_factor(p: float) -> float:
	var s := _section("scaling")
	return float(s.get("damage_mult", 1.0)) * (1.0 + float(s.get("damage", 0.5)) * (p - 1.0))


static func speed_factor(p: float) -> float:
	return 1.0 + float(_section("scaling").get("speed", 0.04)) * (p - 1.0)


## Expérience d'un ennemi de menace p. « scaling › xp_points » : part du surplus de menace dû aux points
## d'arbre (menace sur les points, au-delà de ce que donnerait le niveau seul) qui compte pour l'expérience.
## 1 : tout compte (avant le 5/12 : plus de points donnaient plus d'expérience, donc plus de points, niveau
## 57-65 au bout de la surface au robot) ; 0 : l'expérience suit le niveau (niveau 35-37 : trop lent) ; 0,5.
static func xp_factor(p: float, points := -1, level := -1) -> float:
	var share := float(_section("scaling").get("xp_points", 1.0))
	if share < 1.0:
		p = maxf(1.0, p - (1.0 - share) * points_surplus(points, level))
	return 1.0 + float(_section("scaling").get("xp", 1.0)) * (p - 1.0)


## Surplus de menace dû aux points d'arbre (menace sur les points activée) : écart entre la pente des points
## et celle du niveau, jamais négatif. Sans points ni niveau donnés : ceux de la partie en cours.
static func points_surplus(points := -1, level := -1) -> float:
	var t := _section("threat")
	var pt: Dictionary = t.get("points", {}) if t.get("points", {}) is Dictionary else {}
	if not bool(pt.get("enabled", false)):
		return 0.0
	if points < 0 or level < 0:
		var tree := Engine.get_main_loop() as SceneTree
		var game = tree.root.get_node_or_null("Game") if tree != null else null  # i18n: non
		if game == null:
			return 0.0
		points = int(game.total_points()) if points < 0 else points
		level = int(game.level) if level < 0 else level
	var over := maxf(float(points) - float(pt.get("free", 12.0)), 0.0)
	var by_points := float(pt.get("per_point", t.get("per_level", 0.1))) * float(points - 1) + float(pt.get("quad", 0.0)) * over * over
	var by_level := float(level - 1) * float(t.get("per_level", 0.1))
	return maxf(0.0, by_points - by_level)


## Expérience pour passer du niveau donné au suivant.
static func xp_to_next(level: int) -> float:
	var x := _section("xp")
	var l := float(level - 1)
	return float(x.get("base", 10.0)) + float(x.get("per_level", 10.0)) * l + float(x.get("quad", 0.0)) * l * l


## Durée visée (en minutes) pour passer du niveau donné au suivant (robot d'équilibrage).
static func target_minutes(level: int) -> float:
	var x := _section("xp")
	return minf(float(x.get("target_max", 2.5)), float(x.get("target_start", 1.0)) + float(x.get("target_per_level", 0.25)) * (level - 1))


## Secondes entre deux salves d'apparitions (avant l'accélération en profondeur).
static func spawn_interval(level: int) -> float:
	var s := _section("spawn")
	return maxf(float(s.get("interval_min", 0.4)), float(s.get("interval_base", 1.3)) - float(s.get("interval_per_level", 0.03)) * (level - 1))


## Accélération du compte à rebours des apparitions à cette profondeur.
static func spawn_speedup(depth: float) -> float:
	return 1.0 + float(_section("spawn").get("depth_speedup", 0.0)) * clampf(depth, 0.0, 1.0)


## Nombre d'ennemis à l'écran au plus : calme près de la graine, dense au fond du roncier.
static func spawn_cap(level: int, depth: float) -> int:
	var c: Dictionary = _section("spawn").get("cap", {})
	var v := lerpf(float(c.get("near", 20)), float(c.get("far", 80)), clampf(depth, 0.0, 1.0)) + float(c.get("per_level", 0.0)) * (level - 1)
	return mini(int(v), int(c.get("max", 120)))


## Ennemis par salve.
static func spawn_burst(level: int, depth: float) -> int:
	var b: Dictionary = _section("spawn").get("burst", {})
	var v := lerpf(float(b.get("near", 1)), float(b.get("far", 3)), clampf(depth, 0.0, 1.0)) + float(b.get("per_level", 0.0)) * (level - 1)
	return clampi(int(v), 1, int(b.get("max", 6)))


## Réglages d'un mode de difficulté (« facile », « normal », « difficile ») : nom, vie, dégâts.
static func mode(id: String) -> Dictionary:
	var modes: Dictionary = _section("modes")
	var m = modes.get(id, modes.get("normal", {}))
	return m if m is Dictionary else {}


static func mode_name(id: String) -> String:
	return Loc.data(str(mode(id).get("name", id)))


## Multiplicateurs du mode choisi dans les options (Settings.difficulty).
static func hp_mult() -> float:
	return float(mode(_current()).get("hp", 1.0))


static func damage_mult() -> float:
	return float(mode(_current()).get("damage", 1.0))


## Multiplicateur de vie d'un boss régional (data/difficulty.json › bosses › hp).
## Multiplicateur des dégâts d'un boss par région (bosses › damage, 1 sinon ; gardiens d'étage : leur id).
static func boss_damage_factor(region_id: String) -> float:
	var h = _section("bosses").get("damage", {})
	return float(h.get(region_id, 1.0)) if h is Dictionary else 1.0


static func boss_hp_factor(region_id: String) -> float:
	var h = _section("bosses").get("hp", {})
	return float(h.get(region_id, 1.0)) if h is Dictionary else 1.0


## Verrou de phase des boss (data/difficulty.json › bosses › phase_lock, retour du 2e testeur) : un coup
## ne fait pas passer deux phases d'un coup, et chaque phase dure au moins min_time secondes de combat.
## Coupé (main.gd) pour les tests automatiques et les bancs, qui achèvent les boss d'un coup ; les
## robots d'aventure et de zone le rallument (ils jouent les combats pour de vrai).
static var phase_lock_off := false


static func phase_lock_on() -> bool:
	if phase_lock_off:
		return false
	var pl = _section("bosses").get("phase_lock", {})
	return pl is Dictionary and bool(pl.get("enabled", false))


static func phase_lock_min_time() -> float:
	var pl = _section("bosses").get("phase_lock", {})
	return float(pl.get("min_time", 0.0)) if pl is Dictionary else 0.0


## Durée minimale de la dernière phase (phase_lock › last_min_time, min_time sinon) : le boss y reste à 1
## point de vie tant qu'elle n'a pas duré autant, au moment où ses attaques sont les plus denses.
static func phase_lock_last_min_time() -> float:
	var pl = _section("bosses").get("phase_lock", {})
	return float(pl.get("last_min_time", pl.get("min_time", 0.0))) if pl is Dictionary else 0.0


## Boss selon la puissance (data/difficulty.json › bosses › power, retour du 2e testeur : un héros
## monté haut faisait fondre les boss, dont la vie ne suivait le niveau qu'en ligne droite). Au-delà de
## « free » points d'arbre gagnés (Game.total_points), vie × (1 + hp_quad × surplus²) et dégâts
## × (1 + damage_quad × surplus²), plafonnés à max_hp / max_damage. 1 hors du jeu ou désactivé.
static func boss_power_hp(points := -1) -> float:
	return _boss_power("hp_quad", "max_hp", points)


static func boss_power_damage(points := -1) -> float:
	return _boss_power("damage_quad", "max_damage", points)


static func _boss_power(quad_key: String, max_key: String, points: int) -> float:
	var pw = _section("bosses").get("power", {})
	if not (pw is Dictionary) or not bool(pw.get("enabled", false)):
		return 1.0
	if points < 0:
		var tree := Engine.get_main_loop() as SceneTree
		var game = tree.root.get_node_or_null("Game") if tree != null else null  # i18n: non
		if game == null:
			return 1.0
		points = int(game.total_points())
	var over := maxf(float(points) - float(pw.get("free", 12.0)), 0.0)
	# Plafond doux propre à la vie (soft_hp) et aux dégâts (soft_damage), « soft » sinon : une vie qui
	# monte trop fait des boss-éponges au New Game+ (combats de 6-8 min sans danger, série J du 5/12).
	# Un cycle peut remplacer le sien (data/cycles.json › boss_soft_hp : 0 au New Game+, où level_hp fait
	# déjà monter la vie des boss).
	var soft_key := "soft_hp" if quad_key == "hp_quad" else "soft_damage"
	var soft := float(cycle_value("boss_" + soft_key, pw.get(soft_key, pw.get("soft", 0.0))))
	return soft_cap(1.0 + float(pw.get(quad_key, 0.0)) * over * over, float(pw.get(max_key, 1.0)), soft)


## Esquive en mesure pendant les boss (data/difficulty.json › esquive_mesure).
static func beat_dodge() -> Dictionary:
	return _section("esquive_mesure")


## Réglages des coups reçus punis (data/difficulty.json › punish).
static func punish() -> Dictionary:
	return _section("punish")


static func _current() -> String:
	var settings = Engine.get_main_loop().root.get_node_or_null("Settings") if Engine.get_main_loop() is SceneTree else null
	if settings != null and "difficulty" in settings:
		return settings.difficulty
	return "normal"


static func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var d := data()
	if d.is_empty():
		errors.append("difficulty.json est absent, vide ou illisible")
		return errors
	for section in ["threat", "scaling", "xp", "spawn", "modes", "bosses", "punish"]:
		if not d.get(section) is Dictionary:
			errors.append("difficulty.json : section « %s » manquante" % section)
	for m in MODES:
		var md = d.get("modes", {}).get(m)
		if not md is Dictionary:
			errors.append("difficulty.json : mode « %s » manquant" % m)
			continue
		for f in ["name", "hp", "damage"]:
			if not md.has(f):
				errors.append("difficulty.json, mode %s : champ « %s » manquant" % [m, f])
	for l in range(1, 41):
		if xp_to_next(l) <= 0.0:
			errors.append("difficulty.json : expérience du niveau %d nulle ou négative" % l)
			break
		if l > 1 and xp_to_next(l) < xp_to_next(l - 1):
			errors.append("difficulty.json : la courbe d'expérience baisse au niveau %d" % l)
			break
	if spawn_cap(1, 0.0) < 1 or spawn_interval(1) <= 0.0:
		errors.append("difficulty.json : apparitions impossibles (plafond ou cadence)")
	return errors

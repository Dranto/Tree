## Souffle : la difficulté dynamique (29/11). Une aide invisible, sans texte ni écran, qui ne
## s'éveille qu'après l'échec au même endroit et s'éteint à la victoire.
##
## - Boss qui fatigue : chaque défaite face au même boss lui retire un peu de vie et de dégâts (au
##   plus quelques défaites comptées) ; il porte des fissures d'encre dès la deuxième.
## - Cœur qui cède : chaque siège perdu au même Cœur raccourcit le temps à tenir et allège ses vagues.
## - Difficulté passagère : plusieurs morts dans la même région en peu de temps ; la sève soigne plus
##   et les coups en font perdre moins, jusqu'à ce que le joueur tienne de nouveau.
## - Sève qui attend : une seconde mort avant d'avoir repris sa sève garde la plus grosse flaque.
##
## Son intensité suit le mode de difficulté (Difficile le coupe) et baisse au New Game+. Le robot
## d'équilibrage ne l'a jamais (disabled), pour que ses mesures restent comparables.
## Les compteurs des boss et des Cœurs vivent dans Game.flags (« souffle_boss_<arène> »,
## « souffle_coeur_<drapeau> ») : ils suivent la sauvegarde et repartent de zéro à chaque cycle.
## Réglages : data/difficulty.json › assist et › sap_heal.
extends RefCounted

const Difficulty = preload("res://scripts/difficulty.gd")

## Coupé pour les robots et les bancs (main.gd le pose au lancement).
static var disabled := false
## Morts récentes : [{"region", "t"}] en secondes de jeu (main.elapsed). Pas sauvegardées : une
## passe difficile ne survit pas à un redémarrage du jeu.
static var _deaths: Array = []
## Soin de la sève de la seconde en cours (part de la vie max) et son début (main.elapsed).
static var _heal_spent := 0.0
static var _heal_since := -1000.0


static func cfg() -> Dictionary:
	var d = Difficulty.data().get("assist", {})
	return d if d is Dictionary else {}


static func heal_cfg() -> Dictionary:
	var d = Difficulty.data().get("sap_heal", {})
	return d if d is Dictionary else {}


static func _game():
	var loop = Engine.get_main_loop()
	return loop.root.get_node_or_null("Game") if loop is SceneTree else null


## Intensité du Souffle : 0 coupé (Difficile, robot), 1 en Normal, plus en Facile, moins au New Game+.
static func strength() -> float:
	if disabled:
		return 0.0
	var k := float(cfg().get("modes", {}).get(Difficulty._current(), 1.0))
	if Difficulty.cycle_now() > 1:
		k *= float(cfg().get("cycle", 1.0))
	return maxf(0.0, k)


static func _flags() -> Dictionary:
	var g = _game()
	return g.flags if g != null else {}


static func _count(key: String) -> int:
	return int(_flags().get(key, 0))


# --- Boss ---

static func boss_key(arena) -> String:
	# Un gardien (guardian_arena.gd) a son compte à lui, à côté de celui du boss de sa région.
	var own = arena.get("souffle_id") if arena != null else null
	if own != null and str(own) != "":
		return "souffle_boss_" + str(own)
	return "souffle_boss_" + str(arena.get("region") if arena != null else "")


## Défaites comptées face au boss de cette arène (plafonnées).
static func boss_defeats(arena) -> int:
	return mini(_count(boss_key(arena)), int(cfg().get("boss_max", 4)))


static func note_boss_defeat(arena) -> void:
	if strength() <= 0.0 or arena == null:
		return
	var k := boss_key(arena)
	_flags()[k] = _count(k) + 1


static func note_boss_victory(arena) -> void:
	if arena != null:
		_flags().erase(boss_key(arena))


## Multiplicateur de la vie du boss de cette arène (1 sans défaite).
static func boss_hp_mult(arena) -> float:
	return maxf(0.2, 1.0 - float(cfg().get("boss_hp", 0.0)) * boss_defeats(arena) * strength())


## Multiplicateur de ses dégâts.
static func boss_damage_mult(arena) -> float:
	return maxf(0.2, 1.0 - float(cfg().get("boss_damage", 0.0)) * boss_defeats(arena) * strength())


## Nombre de fissures dessinées sur le boss (0 tant qu'il n'a pas assez gagné).
static func boss_cracks(arena) -> int:
	if strength() <= 0.0:
		return 0
	var n := boss_defeats(arena) - int(cfg().get("cracks_from", 2)) + 1
	return maxi(0, n)


# --- Cœurs ---

static func heart_key(flag: String) -> String:
	return "souffle_coeur_" + flag


static func heart_fails(flag: String) -> int:
	return mini(_count(heart_key(flag)), int(cfg().get("heart_max", 3)))


static func note_heart_fail(flag: String) -> void:
	if strength() <= 0.0:
		return
	var k := heart_key(flag)
	_flags()[k] = _count(k) + 1


static func note_heart_victory(flag: String) -> void:
	_flags().erase(heart_key(flag))


## Multiplicateur du temps à tenir le siège de ce Cœur.
static func heart_hold_mult(flag: String) -> float:
	return maxf(0.3, 1.0 - float(cfg().get("heart_hold", 0.0)) * heart_fails(flag) * strength())


## Créatures retirées de chaque vague de ce Cœur.
static func heart_wave_cut(flag: String) -> int:
	return roundi(float(cfg().get("heart_wave", 0)) * heart_fails(flag) * minf(strength(), 1.0))


# --- Difficulté passagère dans une région ---

static func note_death(region: String, t: float) -> void:
	if strength() <= 0.0:
		return
	_deaths.append({"region": region, "t": t})
	var window := float(cfg().get("struggle_window", 600.0))
	_deaths = _deaths.filter(func(d): return t - float(d["t"]) <= window)


## Une victoire (boss, Cœur) efface la passe difficile.
static func clear_struggle() -> void:
	_deaths.clear()


## Vrai si le joueur bute dans cette région : assez de morts récentes.
static func struggling(region: String, t: float) -> bool:
	if strength() <= 0.0:
		return false
	var window := float(cfg().get("struggle_window", 600.0))
	var need := int(cfg().get("struggle_deaths", 2))
	if Difficulty._current() == "facile":
		need = int(cfg().get("facile_struggle_deaths", need))
	var n := 0
	for d in _deaths:
		if d["region"] == region and t - float(d["t"]) <= window:
			n += 1
	return n >= maxi(1, need)


## Multiplicateur de la perte de sève sur coup (1 hors passe difficile).
static func sap_loss_mult(region: String, t: float) -> float:
	return float(cfg().get("struggle_sap_loss", 1.0)) if struggling(region, t) else 1.0


## Seconde mort avant d'avoir repris sa sève : la plus grosse flaque reste.
static func keeps_sap() -> bool:
	return strength() > 0.0 and bool(cfg().get("keep_sap", false))


# --- La sève soigne ---

## Vie rendue par une essence ramassée (en points de vie), compte tenu du plafond par seconde.
## Ne dépasse jamais la vie qui manque : pas de trop-plein.
static func sap_heal(max_hp: float, missing: float, region: String, t: float) -> float:
	var h := heal_cfg()
	if missing <= 0.0 or h.is_empty():
		return 0.0
	var k := float(h.get("modes", {}).get(Difficulty._current(), 1.0))
	if struggling(region, t):
		k *= float(cfg().get("struggle_heal", 1.0))
	if k <= 0.0:
		return 0.0
	if t - _heal_since >= 1.0 or t < _heal_since:
		_heal_since = t
		_heal_spent = 0.0
	var room := float(h.get("per_second", 1.0)) * k - _heal_spent
	var frac := minf(float(h.get("per_orb", 0.0)) * k, room)
	if frac <= 0.0:
		return 0.0
	_heal_spent += frac
	return minf(frac * max_hp, missing)


## Remise à zéro (tests, nouvelle partie).
static func reset() -> void:
	_deaths.clear()
	_heal_spent = 0.0
	_heal_since = -1000.0

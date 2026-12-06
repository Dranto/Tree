## Note d'un combat rejoué (pierre de rejeu, jalon « points forts » P4) : 0 à 5 pétales, gravés sur la pierre.
##
## Pendant le rejeu, boss_arena.gd compte ce que fait le héros (compteurs de player.gd : esquives et
## compétences lancées en mesure, esquives, coups reçus). À la victoire, petals() en tire la note :
##   - 1 pétale : le gardien est vaincu (une défaite ne note rien) ;
##   - 1 : assez de gestes en mesure à la minute (« per_minute ») ;
##   - 1 : la plupart des esquives tombent sur le temps (« dodge_share », au moins « dodge_min » esquives) ;
##   - 1 : peu de coups reçus (au plus « hits_few ») ;
##   - 1 : aucun coup reçu.
## Cinq pétales : « Sans fausse note » (succès Steam NOTE_<RÉGION>, steam_bridge.gd). Le meilleur rejeu de
## chaque gardien est gardé dans un drapeau (flag()) : la seule trace que le rejeu laisse dans la partie.
## Aucun classement, aucun écran : la note se lit sur la pierre. Réglages : data/difficulty.json › rejeu_mesure.
extends RefCounted

const Difficulty = preload("res://scripts/difficulty.gd")

const MAX := 5


## Drapeau du meilleur rejeu d'un gardien (nombre de pétales, sauvegardé avec les autres drapeaux).
static func flag(region: String) -> String:
	return "rejeu_petales_" + region


## Meilleure note gardée (0 si jamais rejoué ni gagné).
static func best(flags: Dictionary, region: String) -> int:
	return clampi(int(flags.get(flag(region), 0)), 0, MAX)


## Garde la note si elle bat la meilleure ; vrai si elle a été gardée.
static func record(flags: Dictionary, region: String, petals_won: int) -> bool:
	if petals_won <= best(flags, region):
		return false
	flags[flag(region)] = clampi(petals_won, 0, MAX)
	return true


## Les compteurs du héros à un instant (ceux de player.gd ; beat_skills vient de l'accent d'encre P5 et
## vaut 0 tant qu'il n'existe pas).
static func counters(player) -> Dictionary:
	var out := {"beat_dodges": 0, "beat_skills": 0, "dashes": 0, "hits": 0}
	if player == null:
		return out
	for k in out:
		var v = player.get(k)
		if v != null:
			out[k] = int(v)
	return out


## Ce qui s'est passé entre deux relevés de counters(), avec la durée du combat.
static func delta(from: Dictionary, to: Dictionary, seconds: float) -> Dictionary:
	var out := {"seconds": seconds}
	for k in from:
		out[k] = maxi(0, int(to.get(k, 0)) - int(from[k]))
	return out


## Note d'un rejeu : « stats » vient de delta(), « won » dit si le gardien est tombé.
static func petals(stats: Dictionary, won: bool, cfg := {}) -> int:
	if not won:
		return 0
	if cfg.is_empty():
		cfg = Difficulty.replay_score()
	var n := 1
	var minutes := maxf(float(stats.get("seconds", 0.0)) / 60.0, 1.0 / 60.0)
	var beats := int(stats.get("beat_dodges", 0)) + int(stats.get("beat_skills", 0))
	if beats / minutes >= float(cfg.get("per_minute", 6.0)):
		n += 1
	var dashes := int(stats.get("dashes", 0))
	if dashes >= int(cfg.get("dodge_min", 6)) and float(stats.get("beat_dodges", 0)) / dashes >= float(cfg.get("dodge_share", 0.75)):
		n += 1
	var hits := int(stats.get("hits", 0))
	if hits <= int(cfg.get("hits_few", 4)):
		n += 1
	if hits == 0:
		n += 1
	return n

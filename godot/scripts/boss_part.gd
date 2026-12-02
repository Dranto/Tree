## Partie frappable d'un boss hors de son centre (vraies formes de la descente) : même interface qu'un ennemi, chaque coup reçu est renvoyé au boss.
##
## Inscrite dans main.big_enemies (main.enemies_near la trouve comme un boss) ; elle ne se dessine pas :
## le boss la dessine. Les états (poison, saignement, entrave, éblouissement) vont au boss.
extends Node2D

var boss
var radius := 24.0
var dead := false
## Coefficient des dégâts renvoyés au boss.
var mult := 1.0
## Nom libre donné par le boss (chapeau, fil…).
var tag := ""
var index := -1
var anchored := true
var resist := {}
var behavior := "boss"
var armor_pierce := 0.0
var xp_value := 0.0
var color := Color("3a2a2c")
## Dégâts reçus depuis sa naissance (lu par le boss).
var taken := 0.0


func _get_statuses() -> Dictionary:
	return boss.statuses if boss != null else {}


var statuses: Dictionary:
	get:
		return _get_statuses()

var poison_time: float:
	get:
		return boss.poison_time if boss != null else 0.0

var poison_dps: float:
	get:
		return boss.poison_dps if boss != null else 0.0

var hp: float:
	get:
		return boss.hp if boss != null else 0.0

var max_hp: float:
	get:
		return boss.max_hp if boss != null else 1.0


func take_damage(amount: float, crit: bool, dot := false) -> void:
	if dead or boss == null or boss.dead:
		return
	if dot:
		return
	taken += amount * mult
	boss.on_part_hit(self, amount * mult, crit)


func apply_poison(dps: float, duration: float) -> void:
	if boss != null and not boss.dead:
		boss.apply_poison(dps, duration)


func apply_status(status: String, value: float, duration: float) -> void:
	if boss != null and not boss.dead:
		boss.apply_status(status, value, duration)


func burst_bleed(m: float) -> float:
	return boss.burst_bleed(m) if boss != null else 0.0


func is_bleeding() -> bool:
	return boss != null and boss.is_bleeding()

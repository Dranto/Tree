## Cible frappable d'une trouvaille d'Aube (cristaux du rayon dévié, reflet) : même interface qu'un ennemi, inscrite dans main.big_enemies, chaque coup reçu est renvoyé à sa trouvaille.
##
## Comme boss_part.gd : elle ne se dessine pas (la trouvaille la dessine), les états (poison,
## saignement…) ne prennent pas, et elle se pose en coordonnées du monde (sous le parent de la
## trouvaille). « hit » : appelé à chaque coup direct, (cible, dégâts, critique).
extends Node2D

var main
var radius := 16.0
var dead := false
var index := -1
var anchored := true
var resist := {}
var behavior := "curiosite"
var armor_pierce := 0.0
var xp_value := 0.0
var color := Color("8cb4c2")
var hp := 1.0
var max_hp := 1.0
var poison_time := 0.0
var poison_dps := 0.0
var statuses := {}
## Le tir automatique du joueur ne la prend pas pour cible (elle reste frappable par un coup perdu).
var masked := false
## Appelé à chaque coup direct : func(cible, dégâts, critique).
var hit := Callable()
## Nom libre donné par la trouvaille (cristal, reflet).
var tag := ""


## Inscrit la cible dans le monde de « m », sous « parent » (même repère que la trouvaille).
func enter(m, parent: Node) -> void:
	main = m
	parent.add_child(self)
	if m != null and "big_enemies" in m and not m.big_enemies.has(self):
		m.big_enemies.append(self)


## Inscrite dans main.big_enemies (frappable) ou non : une trouvaille loin du héros retire ses cibles,
## pour ne pas allonger les recherches d'ennemis (main.enemies_near) dans tout le monde.
func set_active(on: bool) -> void:
	if dead or main == null or not ("big_enemies" in main):
		return
	var has: bool = main.big_enemies.has(self)
	if on and not has:
		main.big_enemies.append(self)
	elif not on and has:
		main.big_enemies.erase(self)


## Retire la cible des ennemis (elle ne se libère pas).
func leave() -> void:
	dead = true
	if main != null and "big_enemies" in main:
		main.big_enemies.erase(self)


func _exit_tree() -> void:
	if main != null and "big_enemies" in main:
		main.big_enemies.erase(self)


func hidden() -> bool:
	return masked


func take_damage(amount: float, crit: bool, dot := false) -> void:
	if dead or dot:
		return
	if hit.is_valid():
		hit.call(self, amount, crit)


func apply_poison(_dps: float, _duration: float) -> void:
	pass


func apply_status(_status: String, _value: float, _duration: float) -> void:
	pass


func burst_bleed(_m: float) -> float:
	return 0.0


func is_bleeding() -> bool:
	return false


## Cache les éléments de décor sans collision (arbres, éclats) posés sur la trouvaille : à moins de r px
## de chaque point (monde). Les obstacles restent (la trouvaille en est déjà écartée).
static func clear_decor(m, points: Array, r: float) -> void:
	if m == null or m.get("flora") == null:
		return
	for q in points:
		for t in m.flora.decor_near(q, r):
			if not t in m.flora.bushes:
				t.visible = false

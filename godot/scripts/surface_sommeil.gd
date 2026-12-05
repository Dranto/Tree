## Sous terre, la surface dort : ses lieux (sol, décor, autels, Cœurs, arènes, sanctuaires…) ne tournent plus et ne passent plus au rendu tant que le héros est dans un étage.
##
## Les étages (jalon 15) sont posés hors du carré du monde, dans la même scène : sans ce sommeil, la
## surface entière continuait de tourner (autels, 18 Cœurs, 25 sanctuaires, arènes, bord du monde…) et
## ses ~1500 nœuds de décor passaient au tri du rendu à chaque image, loin de la caméra. Rien de la
## surface n'est visible ni atteignable depuis un étage : l'image ne change pas (tests visuels humus,
## nappe). Ce qui sert aussi sous terre reste éveillé : la flore et les trouvailles.
##
## Le sommeil passe par process_mode (logique) et par RenderingServer.canvas_item_set_visible (rendu) :
## la propriété visible des nœuds ne bouge pas, ce qui ne relance pas leur _draw au réveil (piège de
## Godot 4, voir docs/performances.md) et laisse intactes les règles qui la lisent.
class_name SurfaceSommeil
extends RefCounted

## Scripts des nœuds de la surface, enfants directs de main ou du calque trié (actors_layer).
## La flore n'y est pas : les fleurs des Flétris tués dans un étage y poussent aussi, et le décor cuit
## des chambres passe par elle (DecorBake.install).
const SCRIPTS := ["ground.gd", "world_edge.gd", "heart.gd", "boss_arena.gd", "finale_arena.gd",
	"sanctuary.gd", "replay_stone.gd", "guardian_stele.gd", "cycle_fruit.gd", "marsh_puddles.gd",
	"demo_wall.gd", "arbre_monde.gd", "ruine_pierre.gd"]

var main: Node
## Vrai pendant le sommeil.
var asleep := false
## [nœud, process_mode d'avant] des nœuds endormis.
var _slept: Array = []
## Le héros vient d'arriver sous terre : la surface tourne encore un pas avant de dormir.
var _pending := false


func _init(m: Node) -> void:
	main = m


## À chaque pas de jeu : endort la surface quand le héros entre dans un étage, la réveille quand il en sort.
## Le sommeil attend un pas de jeu : main tourne avant ses enfants, et une partie chargée sous terre
## endormait Cœurs, arènes et autels avant leur premier pas, celui où ils relisent leurs drapeaux (ils
## restaient « flétri », « fermée », éteints pour la carte, les objectifs et le robot jusqu'au retour).
func sync(under: bool) -> void:
	if not under:
		_pending = false
		if asleep:
			wake()
		return
	if asleep:
		return
	if not _pending:
		_pending = true
		return
	_pending = false
	asleep = true
	_sleep()


## Réveille tout ce qui dort (sortie d'un étage, ou avant de quitter la scène).
func wake() -> void:
	asleep = false
	for pair in _slept:
		var n = pair[0]
		if is_instance_valid(n):
			n.process_mode = pair[1]
			RenderingServer.canvas_item_set_visible(n.get_canvas_item(), n.visible)
	_slept.clear()


func _sleep() -> void:
	_slept.clear()
	var etage = main.get("etage_map")
	for n in main.get_children():
		# Ce qui se tient dans l'étage reste éveillé : le fruit du cycle suivant pousse au fond (cycle_fruit.gd).
		if n is Node2D and _surface_script(n) and not (etage != null and etage.holds(n.global_position)):
			_put(n)
	# Le calque des lieux à récompense : autels et masques de la surface. Les trouvailles restent éveillées :
	# certaines, posées à l'origine, agissent dans un étage (les lucioles de l'humus éclairent sa nuit).
	var rewards = main.get("rewards_layer")
	if rewards != null:
		for n in rewards.get_children():
			if n is Node2D and not n.is_in_group(Curiosite.GROUP) and etage != null and not etage.holds(n.global_position):
				_put(n)
	var actors = main.get("actors_layer")
	if actors == null:
		return
	for n in actors.get_children():
		if not n is Node2D or n == main.get("enemies_layer") or n == main.get("player"):
			continue
		if n.get_script() == null and n.get_child_count() > 0:
			# Le calque trié du décor (flora.trees_parent) : nœud par nœud, ce qui est dans l'étage reste.
			for c in n.get_children():
				if c is Node2D and etage != null and not etage.holds(c.global_position):
					_put(c)
		# Ce que les lieux de la surface posent dans le calque trié (pieds des sanctuaires, corps des
		# Cœurs, pierres) ; ce qui est dans l'étage reste éveillé.
		elif _surface_script(n) or (etage != null and not etage.holds(n.global_position)):
			_put(n)


func _put(n: Node2D) -> void:
	_slept.append([n, n.process_mode])
	n.process_mode = Node.PROCESS_MODE_DISABLED
	RenderingServer.canvas_item_set_visible(n.get_canvas_item(), false)


func _surface_script(n: Node) -> bool:
	var s = n.get_script()
	return s != null and s.resource_path.get_file() in SCRIPTS

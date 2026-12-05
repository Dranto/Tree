class_name Heritage
## Héritages des gardiens (étude « Branches d'héritage », 29/11) : chaque boss vaincu ouvre dans
## l'arbre une grappe près du tronc, couverte de cendre jusque-là (data/branches/<branche>.json ›
## clusters, grappe portant « requires_flag » : "<région>_heritage"). Battre sa phase exaltée
## (New Game+, cycle 2 et après) ouvre en plus le nœud « exalté » de la grappe ("<région>_heritage_exalte").
##
## Ces drapeaux ne sont pas remis à zéro au cycle suivant (Cycles.kept_flags) : un héritage gagné
## reste ouvert, contrairement au drapeau du boss lui-même. Une partie d'avant les héritages les
## retrouve au chargement (sync, appelé par save_game.gd › apply).
##
## Les vraies formes de la descente (jalon 15, tâche H) font de même : le gardien d'un étage vaincu
## (drapeau Etages.flag(n, id), « etage<n>_<id> ») pose « etage<n>_<id>_heritage », qui ouvre son nœud clé
## dans l'arbre (grappe d'un seul nœud, data/branches/<branche>.json › clusters › etage_<id>). Le drapeau
## d'héritage suit la même règle que les autres : gardé d'un cycle à l'autre, retrouvé au chargement.
##
## Nœuds clés d'héritage (« heritage »: true sur un nœud clé de grappe) : on n'en porte qu'un à la
## fois, deux après la Flétrissure (« Six bras », lu dans l'infobulle de la graine et ses rayons aux
## couleurs des six branches ; data/tree.json › heritage). Game.lock_reason les ferme au-delà.
## En finale, le bras du gardien dont on porte l'héritage nous reconnaît (boss_finale.gd › KIN).
## Le premier passage dans l'arbre après la victoire fait tomber la cendre de la grappe
## (tree_ui.gd › _start_ash_falls, drapeau "<région>_heritage_vu").

const Content = preload("res://scripts/content.gd")

const SUFFIX := "_heritage"
const EXALTED_SUFFIX := "_heritage_exalte"
const SEEN_SUFFIX := "_vu"
## Drapeau de la Flétrissure vaincue (Objectives.FINALE_WON), qui ouvre un second nœud clé d'héritage.
const FINALE_FLAG := "finale_heritage"


## Drapeau de l'héritage d'une région (« ronce_heritage »).
static func flag(region: String) -> String:
	return region + SUFFIX


## Drapeau du nœud exalté d'une région (« ronce_heritage_exalte »).
static func exalted_flag(region: String) -> String:
	return region + EXALTED_SUFFIX


## Vrai si ce drapeau fait partie des héritages (gardé d'un cycle à l'autre).
static func is_heritage_flag(key: String) -> bool:
	return key == FINALE_FLAG or key == FINALE_FLAG + SEEN_SUFFIX or key.contains(SUFFIX)


## Un boss de région vient de tomber : son héritage s'ouvre, et le nœud exalté si le combat avait
## sa phase exaltée (« exalted », Cycles.exalted() au moment de la victoire).
static func on_boss_defeated(flags: Dictionary, region: String, exalted: bool) -> void:
	flags[flag(region)] = true
	if exalted:
		flags[exalted_flag(region)] = true


## Drapeau de l'héritage de la vraie forme « id » de l'étage n (« etage1_mycelium_heritage »).
static func etage_flag(n: int, id: String) -> String:
	return "etage%d_%s%s" % [n, id, SUFFIX]


## Un gardien de la descente vient de tomber : son nœud clé d'héritage s'ouvre.
static func on_etage_defeated(flags: Dictionary, n: int, id: String) -> void:
	flags[etage_flag(n, id)] = true


## La Flétrissure vient de tomber.
static func on_finale_defeated(flags: Dictionary) -> void:
	flags[FINALE_FLAG] = true


## Partie chargée : un boss déjà vaincu (ou une aventure déjà finie, cycle 2 et après : tous les boss
## l'ont été au moins une fois) ouvre son héritage. Ne retire jamais rien.
static func sync(flags: Dictionary, cycle: int, regions: Array) -> void:
	for r in regions:
		var id := str(r)
		if flags.get(id + "_boss_vaincu", false) or cycle >= 2:
			flags[flag(id)] = true
	if flags.get("finale_vaincue", false) or cycle >= 2:
		flags[FINALE_FLAG] = true
	# Vraies formes de la descente : seul un gardien d'étage déjà vaincu ouvre son héritage, même au
	# cycle 2 et après (la descente est facultative : finir la surface ne dit rien des étages). Un
	# héritage gagné à un cycle passé est gardé par son propre drapeau (Cycles.kept_flags).
	var floors = Content.etages().get("etages", {})
	if not floors is Dictionary:
		return
	for n in floors:
		var f = floors[n]
		if not f is Dictionary:
			continue
		var ids: Array = []
		if f.get("gardiens_cfg") is Dictionary:
			ids.append_array(f["gardiens_cfg"].keys())
		if f.get("heritages") is Array:
			for g in f["heritages"]:
				if not str(g) in ids:
					ids.append(str(g))
		if f.get("gardiens") is Array:
			for g in f["gardiens"]:
				if not str(g) in ids:
					ids.append(str(g))
		for g in ids:
			if flags.get("etage%s_%s" % [n, g], false):
				flags[etage_flag(int(n), str(g))] = true


## Régions dont un nœud clé d'héritage est appris (« allocated » : ensemble des nœuds appris).
## Sert à la finale : les bras de la Flétrissure reconnaissent ces héritages (boss_finale.gd › KIN).
static func worn_regions(tree, allocated: Dictionary) -> Array:
	var out: Array = []
	for id in allocated:
		if int(id) >= tree.nodes.size():
			continue
		var n: Dictionary = tree.nodes[int(id)]
		var fl := str(n.get("requires_flag", ""))
		if n.get("heritage", false) and fl.ends_with(SUFFIX) and not fl.begins_with("etage"):
			var r := fl.trim_suffix(SUFFIX)
			if not r in out:
				out.append(r)
	return out


## Nombre de nœuds clés d'héritage portés à la fois (data/tree.json › heritage).
static func keystone_limit(flags: Dictionary) -> int:
	var cfg = Content.tree().get("heritage", {})
	if not cfg is Dictionary:
		cfg = {}
	var n := int(cfg.get("keystones", 1))
	if flags.get(FINALE_FLAG, false):
		n += int(cfg.get("after_finale", 1))
	return maxi(n, 1)

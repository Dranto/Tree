## Sauvegarde et chargement de la partie (autoload « SaveGame »).
##
## Format : un fichier JSON lisible dans user://saves/, versionné.
## {
##   "format": "seve-save", "version": 10, "saved_at": <unix>,
##   "game":  {"level", "xp", "points", "kills", "flags",
##             "cycle", "crown_kept",              # cycle du New Game+ et couronne gardée (version 9)
##             "etage", "etage_max"},              # étage de la descente et plus profond atteint (version 10)
##   "tree":  {"allocated": [uid, …],            # identifiants stables, pas des index
##             "choices": {uid: choix},          # maîtrises et mutations (depuis la version 2)
##             "crown": [greffe ou "", …],       # couronne de greffes, un élément par emplacement (version 7)
##             "inventory": [greffe, …],         # greffes possédées, posées ou non (depuis la version 3)
##             "builds": [{} ou {"name", "allocated", "choices", "crown", "plan"}, …],  # builds enregistrés (version 8)
##             "active_build": index},           # emplacement du build actif (ses champs = ceux du dessus)
##   "world": {"elapsed", "player": {"x", "y", "hp"},
##             "ground_grafts": [[x, y, greffe], …],   # greffes tombées, pas encore ramassées (version 3)
##             "life_map": <PNG en base64>, "flowers": [[x, y, couleur, taille, pétales], …]}
## }
##
## L'attaque de base (forme et modificateurs, attack.gd) n'est pas sauvegardée : elle se recalcule
## depuis les nœuds appris, les choix et la couronne de greffes.
##
## Tolérance à l'évolution du jeu :
## - les nœuds sont enregistrés par uid ; un uid disparu ou un nœud qui n'est plus relié
##   à la graine est ignoré et son point est rendu (voir Game.restore_allocation) ;
## - chaque champ manquant prend sa valeur par défaut ;
## - quand le format change, on incrémente VERSION et on ajoute une étape dans _migrate().
##   Un fichier venant d'une version plus récente du jeu est refusé et mis de côté.
## - chaque version a un fichier d'exemple (tests/fixtures/saves/, tools/fixtures-sauvegardes.py) que
##   tests/migration_test.gd charge sans perte : en ajouter un avec chaque nouvelle version.
## L'écriture passe par un fichier temporaire, et la sauvegarde précédente est gardée en .bak.
extends Node

const Demo = preload("res://scripts/demo.gd")

const Regions = preload("res://scripts/regions.gd")

const FORMAT := "seve-save"
const VERSION := 10
## Trois places (F-E, 6/12) : user://saves/partie_<1..3>.json, choisies dans le menu du titre. « slot » est la
## place de la partie en cours (celle que lisent et écrivent les appels sans chemin).
const SLOTS := 3
const SLOT_PATH := "user://saves/partie_%d.json"
## Ancien fichier unique, repris à la place 1 par migrate_legacy().
const LEGACY_PATH := "user://saves/partie.json"
var slot := 1


static func path_of(n: int) -> String:
	return SLOT_PATH % clampi(n, 1, SLOTS)


## Chemin de la partie en cours quand « path » est vide.
func _p(path: String) -> String:
	return path if path != "" else path_of(slot)


## Reprend l'ancien fichier unique (et sa copie .bak) à la place 1, s'il n'y a pas déjà une partie là.
## Sans effet autrement ; ne perd jamais un fichier. Renvoie vrai si quelque chose a été repris.
static func migrate_legacy() -> bool:
	if not FileAccess.file_exists(LEGACY_PATH):
		return false
	var dest := path_of(1)
	if FileAccess.file_exists(dest):
		return false
	var old := ProjectSettings.globalize_path(LEGACY_PATH)
	var new := ProjectSettings.globalize_path(dest)
	var ok := DirAccess.rename_absolute(old, new) == OK
	if ok and FileAccess.file_exists(LEGACY_PATH + ".bak"):
		DirAccess.rename_absolute(old + ".bak", new + ".bak")
	return ok


func _ready() -> void:
	migrate_legacy()


## Résumés des trois places ({} pour une place vide ou illisible), avec leur numéro dans « slot ».
func slots() -> Array:
	var out: Array = []
	for n in range(1, SLOTS + 1):
		var sum := peek(path_of(n))
		sum["slot"] = n
		out.append(sum)
	return out


## Place de la dernière partie jouée (la sauvegarde la plus récente), 0 s'il n'y en a aucune.
func latest_slot() -> int:
	var best := 0
	var best_at := -1
	for sum in slots():
		if not sum.has("level"):
			continue
		var at := int(sum.get("saved_at", 0))
		if at > best_at:
			best_at = at
			best = int(sum["slot"])
	return best


## Y a-t-il une partie sur l'une des places ?
func any_save() -> bool:
	for n in range(1, SLOTS + 1):
		if has_save(path_of(n)):
			return true
	return false

## Dernière erreur de chargement, lisible (vide si tout va bien).
var last_error := ""
## Dernier fichier lu par _read illisible en JSON (tronqué, abîmé), et non simplement d'un autre format.
var _garbled := false


func has_save(path := "") -> bool:
	return FileAccess.file_exists(_p(path))


func delete_save(path := "") -> void:
	path = _p(path)
	for p in [path, path + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Résumé de la sauvegarde pour un menu « Continuer » ({} si absente ou illisible).
func peek(path := "") -> Dictionary:
	path = _p(path)
	var data := _read(path)
	if data.is_empty():
		return {}
	var g: Dictionary = data.get("game", {})
	var t: Dictionary = data.get("tree", {})
	var w: Dictionary = data.get("world", {})
	return {
		"level": int(g.get("level", 1)),
		"nodes": (t.get("allocated", []) as Array).size(),
		"play_time": float(w.get("elapsed", 0.0)),
		"saved_at": int(data.get("saved_at", 0)),
		# Cycle du New Game+ (1 = première aventure) : l'écran titre le dit à partir du cycle 2.
		"cycle": maxi(1, int(g.get("cycle", 1))),
		# L'aventure est finie (la Flétrissure vaincue sous la graine) : l'écran titre le dit.
		"ended": bool(g.get("flags", {}).get("finale_vaincue", false)) if g.get("flags") is Dictionary else false,
		# Étage de la descente où la partie reprend (0 = surface).
		"etage": clampi(int(g.get("etage", 0)), 0, 4),
	}


## Construit le dictionnaire de sauvegarde à partir de l'état du jeu.
func capture(main) -> Dictionary:
	var world := {}
	if main != null:
		world = {
			"elapsed": main.elapsed,
			"player": _player_entry(main),
			"life_map": Marshalls.raw_to_base64(main.ground.export_map()),
			"flowers": main.flora.export_flowers(),
			"ground_grafts": main.export_ground_grafts() if main.has_method("export_ground_grafts") else [],
		}
	Game.store_active_build()
	return {
		"format": FORMAT,
		"version": VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"game": {
			"level": Game.level,
			"xp": Game.xp,
			"points": Game.points,
			"kills": Game.kills,
			"flags": Game.flags.duplicate(true),
			"cycle": Game.cycle,
			"crown_kept": Game.crown_kept,
			"etage": Game.etage,
			"etage_max": Game.etage_max,
		},
		"tree": {"allocated": Game.allocated_uids(), "choices": Game.choices.duplicate(), "crown": Game.crown.duplicate(), "inventory": Game.graft_inventory.duplicate(),
			"builds": Game.builds.duplicate(true), "active_build": Game.active_build},
		"world": world,
	}


func save_now(main, path := "") -> bool:
	return write(capture(main), _p(path))


## Écrit un dictionnaire de sauvegarde (capture, éventuellement retouchée : voir Cycles.start_next).
func write(data: Dictionary, path := "") -> bool:
	path = _p(path)
	var text := JSON.stringify(data, "\t")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Sauvegarde impossible : %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(text)
	f.close()
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(abs_path, abs_path + ".bak")
	var ok := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), abs_path) == OK
	if ok:
		SteamBridge.cloud_push(path)
	return ok


## Position et vie du joueur à sauvegarder. Pendant le combat de boss, le joueur est noté devant
## l'arène, avec toute sa vie : reprendre la partie ne le pose pas contre la Mère-Ronce, et le
## combat recommence quand il y entre (elle se rendort, comme après une mort). Sous la graine
## (finale), il est noté au pied de la graine, à côté de la brèche.
func _player_entry(main) -> Dictionary:
	var pos: Vector2 = main.player.position
	var hp: float = main.player.hp
	if main.get("arena") != null and main.active_arena() != null:
		pos = main.active_arena().entrance()
		hp = Game.stats["max_hp"]
	elif main.get("finale") != null and main.finale.holds(pos):
		pos = main.finale.entrance()
	elif main.get("etage_map") != null and main.etage_map.holds(pos):
		# Dans un étage : il reprendra au puits de l'étage (etage_map.resume), toute la vie gardée.
		pos = main.etage_map.landing()
	return {"x": pos.x, "y": pos.y, "hp": hp}


## Charge la sauvegarde dans le jeu en cours. Renvoie false si elle est absente ou refusée ;
## dans ce cas l'état du jeu n'est pas modifié et last_error explique pourquoi.
func load_into(main, path := "") -> bool:
	path = _p(path)
	last_error = ""
	if not has_save(path):
		last_error = Loc.t("aucune sauvegarde")
		return false
	var data := _read(path)
	if data.is_empty():
		var why := last_error
		var garbled := _garbled
		_set_aside(path)
		# Fichier tronqué ou abîmé (coupure pendant l'écriture, Cloud) : la copie d'avant (write › .bak)
		# reprend la partie, au lieu d'en commencer une nouvelle à côté d'une copie saine.
		var bak := path + ".bak"
		if garbled and FileAccess.file_exists(bak):
			data = _read(bak)
		if data.is_empty():
			last_error = why
			return false
		push_warning("Sauvegarde refusée (abîmée) : reprise depuis la copie précédente (%s)" % bak)
	apply(data, main)
	return true


## Applique un dictionnaire de sauvegarde (déjà migré) à l'état du jeu.
func apply(data: Dictionary, main) -> void:
	var g: Dictionary = data.get("game", {})
	Game.reset()
	Game.level = maxi(1, int(g.get("level", 1)))
	Game.xp = maxf(0.0, float(g.get("xp", 0.0)))
	Game.points = maxi(0, int(g.get("points", Game.level)))
	Game.kills = maxi(0, int(g.get("kills", 0)))
	var flags = g.get("flags", {})
	Game.flags = flags.duplicate(true) if flags is Dictionary else {}
	Game.cycle = maxi(1, int(g.get("cycle", 1)))
	Game.crown_kept = maxi(0, int(g.get("crown_kept", 0)))
	Game.etage = clampi(int(g.get("etage", 0)), 0, Etages.LAST)
	Game.etage_max = clampi(maxi(int(g.get("etage_max", 0)), Game.etage), 0, Etages.LAST)
	# Descente fermée (démo, etages.json › actif) : une partie du jeu complet enregistrée sous terre
	# reprend en surface, au lieu de rouvrir un étage que rien d'autre ne sait montrer.
	if not Etages.active():
		Game.etage = 0
	# Héritages des gardiens déjà vaincus (partie d'avant les héritages) : le format ne change pas.
	Heritage.sync(Game.flags, Game.cycle, Regions.ids())
	var t: Dictionary = data.get("tree", {})
	var uids = t.get("allocated", [])
	var refunded := Game.restore_allocation(uids if uids is Array else [])
	Game.restore_extras(t.get("choices", {}), t.get("crown", []), t.get("inventory", []))
	Game.restore_builds(t.get("builds", []), t.get("active_build", 0))
	# Succès Steam des boss déjà vaincus (sauvegarde d'avant Steam ou d'une autre machine).
	SteamBridge.sync_achievements(Game.flags)
	if refunded > 0:
		print("Sauvegarde : %d nœud(s) absent(s) de l'arbre actuel, point(s) rendu(s)." % refunded)

	if main == null:
		return
	var w: Dictionary = data.get("world", {})
	main.elapsed = maxf(0.0, float(w.get("elapsed", 0.0)))
	var map_b64 := str(w.get("life_map", ""))
	if map_b64 != "":
		main.ground.import_map(Marshalls.base64_to_raw(map_b64))
	var flowers = w.get("flowers", [])
	if flowers is Array:
		main.flora.import_flowers(flowers)
	var dropped = w.get("ground_grafts", [])
	if dropped is Array and main.has_method("import_ground_grafts"):
		main.import_ground_grafts(dropped)
	var p: Dictionary = w.get("player", {})
	var h: float = main.world_half
	main.player.position = Vector2(float(p.get("x", 0.0)), float(p.get("y", 0.0))).clamp(Vector2(-h, -h), Vector2(h, h))
	# Démo (demo.gd) : une partie du jeu complet reprise dans la démo, le héros au-delà de la ronce qui
	# ferme les autres régions, repart de la graine. Le format ne change pas : la démo lit et écrit la
	# même sauvegarde que le jeu complet.
	if main.get("demo_wall") != null and not Demo.allowed(main.player.position, main.player.radius):
		main.player.position = Vector2.ZERO
	main.player.hp = clampf(float(p.get("hp", Game.stats["max_hp"])), 1.0, Game.stats["max_hp"])
	# Descente (jalon 15) : sous la surface, la carte de l'étage se monte et le héros reprend au puits.
	if main.get("etage_map") != null:
		main.etage_map.resume()


## Lit, valide et migre un fichier. Renvoie {} en cas d'échec (last_error renseigné).
func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		last_error = Loc.t("aucune sauvegarde")
		return {}
	# JSON.new().parse plutôt que JSON.parse_string : un fichier tronqué est un cas prévu (voir
	# load_into), pas une erreur à crier dans la console.
	var json := JSON.new()
	var parsed = json.data if json.parse(FileAccess.get_file_as_string(path)) == OK else null
	_garbled = not (parsed is Dictionary)
	if not (parsed is Dictionary) or parsed.get("format", "") != FORMAT:
		last_error = Loc.t("fichier illisible ou d'un autre format")
		return {}
	var version := int(parsed.get("version", 0))
	if version > VERSION:
		last_error = Loc.t("sauvegarde créée par une version plus récente du jeu (format %d > %d)") % [version, VERSION]
		return {}
	return _migrate(parsed)


## Met à jour une sauvegarde ancienne vers le format courant, une version à la fois.
func _migrate(data: Dictionary) -> Dictionary:
	if int(data.get("version", 0)) < 1:
		data["version"] = 1
	# Version 2 : choix des maîtrises et mutations, greffes posées. Une partie de la version 1
	# n'en a aucun ; les nœuds appris que les grappes ont remplacés sont rendus au chargement.
	if int(data["version"]) == 1:
		if not data.get("tree") is Dictionary:
			data["tree"] = {}
		data["tree"]["choices"] = {}
		data["tree"]["grafts"] = {}
		data["version"] = 2
	# Version 3 : inventaire des greffes et greffes tombées au sol. Les greffes déjà posées entrent
	# dans l'inventaire ; les points du boss et du Cœur, donnés par l'ancienne version, sont notés
	# comme donnés pour ne pas l'être une seconde fois (Game.grant_points).
	if int(data["version"]) == 2:
		if not data.get("tree") is Dictionary:
			data["tree"] = {}
		var inv: Array = []
		var placed = data["tree"].get("grafts", {})
		if placed is Dictionary:
			for uid in placed:
				if not inv.has(str(placed[uid])):
					inv.append(str(placed[uid]))
		data["tree"]["inventory"] = inv
		if not data.get("game") is Dictionary:
			data["game"] = {}
		if not data["game"].get("flags") is Dictionary:
			data["game"]["flags"] = {}
		var f: Dictionary = data["game"]["flags"]
		if f.get("ronce_boss_vaincu", false):
			f["points_ronce_boss"] = true
		if f.get("ronce_coeur_purifie", false):
			f["points_ronce_coeur"] = true
		if data.get("world") is Dictionary:
			data["world"]["ground_grafts"] = []
		data["version"] = 3
	# Version 4 (jalon 7, plusieurs régions) : la fin de la tranche de Ronce devient la séquence
	# « région purifiée » de Ronce (« fin_ronce_vue » -> « ronce_fin_vue »). La fin de l'aventure
	# (« fin_aventure_vue ») n'est pas notée : d'autres régions attendent maintenant le joueur.
	if int(data["version"]) == 3:
		if not data.get("game") is Dictionary:
			data["game"] = {}
		if not data["game"].get("flags") is Dictionary:
			data["game"]["flags"] = {}
		var f: Dictionary = data["game"]["flags"]
		for old in f.keys():
			var key := str(old)
			if key.begins_with("fin_") and key.ends_with("_vue") and key != "fin_aventure_vue":
				var reg := key.substr(4, key.length() - 8)
				f[reg + "_fin_vue"] = f[old]
				f.erase(old)
		data["version"] = 4
	# Version 5 (jalon 9, la finale sous la graine) : « fin_aventure_vue » veut dire maintenant
	# « épilogue vu, après la finale ». Une partie qui avait vu l'ancienne fin (le texte de fin
	# après le dernier boss de région) ne l'a pas vue : la finale s'ouvre au chargement, puisque
	# toutes ses régions sont purifiées. Les drapeaux de la finale sont faux par défaut.
	if int(data["version"]) == 4:
		if not data.get("game") is Dictionary:
			data["game"] = {}
		if not data["game"].get("flags") is Dictionary:
			data["game"]["flags"] = {}
		var f: Dictionary = data["game"]["flags"]
		if not f.get("finale_vaincue", false):
			f.erase("fin_aventure_vue")
		data["version"] = 5
	# Version 6 (jalon 10, trois Cœurs par région) : chaque Cœur a son drapeau
	# (« <région>_coeur<n>_purifie »). Une région dont le Cœur était purifié en version 5 a tous ses
	# Cœurs purifiés : son arène était ouverte (ou son boss vaincu), elle le reste, et sa récompense
	# déjà donnée ne l'est pas une seconde fois (« points_<région>_coeur » est gardé).
	if int(data["version"]) == 5:
		if not data.get("game") is Dictionary:
			data["game"] = {}
		if not data["game"].get("flags") is Dictionary:
			data["game"]["flags"] = {}
		var f: Dictionary = data["game"]["flags"]
		for key in f.keys():
			var k := str(key)
			if k.ends_with("_coeur_purifie") and bool(f[key]):
				var reg := k.trim_suffix("_coeur_purifie")
				var n := Regions.heart_count(reg) if Regions.exists(reg) else 1
				for i in n:
					f[Regions.heart_part_flag(reg, i)] = true
		data["version"] = 6
	# Version 7 (jalon 11, greffes indépendantes de l'arbre) : les emplacements de greffe de l'arbre
	# deviennent des nœuds ordinaires (d'autres uid) ; les greffes posées passent dans la couronne,
	# celles des emplacements appris d'abord, tant qu'elle a des emplacements ouverts (les autres
	# restent dans l'inventaire). Les points des emplacements appris sont rendus au chargement
	# (uid disparus : Game.restore_allocation).
	if int(data["version"]) == 6:
		if not data.get("tree") is Dictionary:
			data["tree"] = {}
		var tr: Dictionary = data["tree"]
		var placed = tr.get("grafts", {})
		var learned := {}
		if tr.get("allocated") is Array:
			for uid in tr["allocated"]:
				learned[str(uid)] = true
		var first: Array = []
		var later: Array = []
		if placed is Dictionary:
			var uids: Array = placed.keys()
			uids.sort()
			for uid in uids:
				var gid := str(placed[uid])
				if first.has(gid) or later.has(gid):
					continue
				(first if learned.has(str(uid)) else later).append(gid)
		var flags = data.get("game", {}).get("flags", {}) if data.get("game") is Dictionary else {}
		var open: int = Game.crown_size(flags if flags is Dictionary else {})
		var crown: Array = (first + later).slice(0, open)
		var inv: Array = tr.get("inventory", []) if tr.get("inventory") is Array else []
		for gid in first + later:
			if not inv.has(gid):
				inv.append(gid)
		tr["inventory"] = inv
		tr["crown"] = crown
		tr.erase("grafts")
		data["version"] = 7
	# Version 8 (jalon 11, builds multiples) : plusieurs builds enregistrés. Le build de la partie
	# devient le premier emplacement (Game.restore_builds le remplit), les autres sont vides.
	if int(data["version"]) == 7:
		if not data.get("tree") is Dictionary:
			data["tree"] = {}
		data["tree"]["builds"] = []
		data["tree"]["active_build"] = 0
		data["version"] = 8
	# Version 9 (jalon 14, New Game+) : le cycle de l'aventure et la couronne gardée d'un cycle à
	# l'autre. Une partie d'avant est dans sa première aventure.
	if int(data["version"]) == 8:
		if not data.get("game") is Dictionary:
			data["game"] = {}
		data["game"]["cycle"] = 1
		data["game"]["crown_kept"] = 0
		data["version"] = 9
	# Version 10 (jalon 15, la descente) : l'étage du héros et le plus profond atteint. Une partie
	# d'avant reste à la surface.
	if int(data["version"]) == 9:
		if not data.get("game") is Dictionary:
			data["game"] = {}
		data["game"]["etage"] = 0
		data["game"]["etage_max"] = 0
		data["version"] = 10
	return data


## Met de côté un fichier refusé pour ne pas l'écraser à la prochaine sauvegarde automatique.
func _set_aside(path: String) -> void:
	var abs_path := ProjectSettings.globalize_path(path)
	var dest := "%s.refusee-%d" % [abs_path, int(Time.get_unix_time_from_system())]
	DirAccess.rename_absolute(abs_path, dest)
	push_warning("Sauvegarde refusée (%s), mise de côté : %s" % [last_error, dest])

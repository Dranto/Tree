## Partage de builds (jalon Vitrine, lot S) : un code de build à copier et coller, et une image de
## l'arbre à enregistrer. Le panneau des builds (tree_builds.gd) en porte les boutons.
##
## Le code : « ARB1- » puis le build (nœuds appris, choix des maîtrises et mutations, greffes posées,
## plan, nom) en JSON compressé, précédé d'une somme de contrôle, en base64 sans « + » ni « / » (il passe dans une URL ou un message).
## Les nœuds sont nommés par leurs identifiants stables (uid) : un code reste lisible d'une version
## du jeu à l'autre ; ce qui n'existe plus est ignoré.
##
## Coller un code ne donne rien : il remplit un emplacement de build vide, que « Charger » applique
## avec les points et l'essence de la partie (Game.switch_build). Les nœuds que la partie n'a pas
## encore ouverts (cendre, jeu complet, héritage en trop) passent dans le plan du build, et seules
## les greffes déjà trouvées sont posées.
extends RefCounted

const Demo = preload("res://scripts/demo.gd")

const PREFIX := "ARB1-" # i18n: non (préfixe du code)
const MAX_DATA := 1 << 20
const CHECK_BYTES := 4


## Code d'un build (un emplacement de Game.builds, ou Game.capture_build()).
static func encode(build: Dictionary) -> String:
	var data := {
		"a": (build.get("allocated", []) as Array).map(func(u): return str(u)),
		"c": build.get("choices", {}),
		"g": (build.get("crown", []) as Array).map(func(g): return str(g)),
	}
	var plan := str(build.get("plan", ""))
	if plan != "":
		data["p"] = plan.split(",", false)
	var nm := str(build.get("name", "")).strip_edges()
	if nm != "":
		data["n"] = nm.left(24)
	var raw := JSON.stringify(data).to_utf8_buffer()
	var packed := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	packed = _check(packed) + packed
	var b64 := Marshalls.raw_to_base64(packed).replace("+", "-").replace("/", "_").trim_suffix("=").trim_suffix("=")
	return PREFIX + b64


## Build lu dans un code ({} si le code est illisible) : {"allocated", "choices", "crown", "plan", "name"}.
## Accepte un code entouré d'espaces ou coupé par des retours à la ligne (copié d'un message).
static func decode(code: String) -> Dictionary:
	var s := code.strip_edges()
	for ws in [" ", "\n", "\r", "\t"]:
		s = s.replace(ws, "")
	if not s.begins_with(PREFIX):
		return {}
	s = s.substr(PREFIX.length()).replace("-", "+").replace("_", "/")
	if s.is_empty():
		return {}
	# Contrôlés avant d'être lus : un code tronqué ou retouché est refusé sans erreur du moteur.
	if s.length() % 4 == 1 or RegEx.create_from_string("^[A-Za-z0-9+/]+$").search(s) == null:
		return {}
	while s.length() % 4 != 0:
		s += "="
	var bytes := Marshalls.base64_to_raw(s)
	if bytes.size() <= CHECK_BYTES:
		return {}
	var packed := bytes.slice(CHECK_BYTES)
	if bytes.slice(0, CHECK_BYTES) != _check(packed):
		return {}
	var raw := packed.decompress_dynamic(MAX_DATA, FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty():
		return {}
	var data = JSON.parse_string(raw.get_string_from_utf8())
	if not data is Dictionary or not data.get("a") is Array:
		return {}
	var out := {"allocated": [], "choices": {}, "crown": [], "plan": "", "name": ""}
	for u in data["a"]:
		out["allocated"].append(str(u))
	if data.get("c") is Dictionary:
		for k in data["c"]:
			out["choices"][str(k)] = str(data["c"][k])
	if data.get("g") is Array:
		for g in data["g"]:
			out["crown"].append(str(g))
	if data.get("p") is Array:
		out["plan"] = ",".join(PackedStringArray((data["p"] as Array).map(func(u): return str(u))))
	out["name"] = str(data.get("n", "")).strip_edges().left(24)
	return out


## Somme de contrôle des données compressées (les premiers octets de leur SHA-256).
static func _check(packed: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(packed)
	return ctx.finish().slice(0, CHECK_BYTES)


## Premier emplacement vide (pas le build actif), ou -1.
static func free_slot(game) -> int:
	for i in game.build_slots():
		if game.build_empty(i):
			return i
	return -1


## Range un build lu dans un code dans l'emplacement « slot », à la mesure de la partie : les nœuds
## joignables depuis la graine et déjà ouverts restent « appris » (Charger les prendra, tant qu'il y a
## des points) ; les autres vont au plan. Les greffes que la partie n'a pas sont laissées de côté.
## Renvoie {"ok", "nodes", "planned", "grafts", "missing_grafts", "unknown"}.
static func store(game, build: Dictionary, slot: int) -> Dictionary:
	var res := {"ok": false, "nodes": 0, "planned": 0, "grafts": 0, "missing_grafts": 0, "unknown": 0}
	game._fit_builds()
	if build.is_empty() or slot < 0 or slot >= game.build_slots() or slot == game.active_build:
		return res
	var tree = game.tree
	var wanted := {}
	for uid in build.get("allocated", []):
		var id: int = tree.id_for_uid(str(uid))
		if id > 0:
			wanted[id] = true
		elif id < 0:
			res["unknown"] += 1
	# Depuis la graine, à travers les nœuds du build que cette partie peut apprendre. Une mutation
	# attend sa compétence : on repasse tant que l'ensemble grandit.
	var kept := {0: true}
	var grew := true
	while grew:
		grew = false
		var queue: Array = kept.keys()
		var head := 0
		while head < queue.size():
			var u: int = queue[head]
			head += 1
			var next: Array = tree.nodes[u]["neighbors"].duplicate()
			next.sort()
			for v in next:
				if wanted.has(v) and not kept.has(v) and _open(game, v, kept):
					kept[v] = true
					queue.append(v)
					grew = true
	var allocated: Array = []
	for id in kept:
		if id != 0:
			allocated.append(tree.nodes[id]["uid"])
	allocated.sort()
	var plan := PackedStringArray()
	var ids: Array = wanted.keys()
	ids.sort()
	for id in ids:
		if not kept.has(id):
			plan.append(tree.nodes[id]["uid"])
	for uid in str(build.get("plan", "")).split(",", false):
		var id: int = tree.id_for_uid(uid)
		if id > 0 and not kept.has(id) and not plan.has(uid):
			plan.append(uid)
	var crown: Array = []
	for g in build.get("crown", []):
		var gid := str(g)
		if gid == "":
			crown.append("")
		elif game.graft_inventory.has(gid):
			crown.append(gid)
			res["grafts"] += 1
		else:
			crown.append("")
			res["missing_grafts"] += 1
	var b := {"allocated": allocated, "choices": (build.get("choices", {}) as Dictionary).duplicate(), "crown": crown, "plan": ",".join(plan)}
	var nm := str(build.get("name", "")).strip_edges()
	if nm != "":
		b["name"] = nm
	elif game.builds[slot].has("name"):
		b["name"] = game.builds[slot]["name"]
	game.builds[slot] = b
	game.tree_changed.emit()
	res["ok"] = true
	res["nodes"] = allocated.size()
	res["planned"] = plan.size()
	return res


## Vrai si la partie peut apprendre ce nœud à côté de « owned » : pas sous la cendre, pas réservé au
## jeu complet, et sans règle qui l'interdise (mutation sans sa compétence, exclusion, héritage en trop).
static func _open(game, id: int, owned: Dictionary) -> bool:
	var n: Dictionary = game.tree.nodes[id]
	if Demo.node_closed(n):
		return false
	var flag: String = n["requires_flag"]
	if flag != "" and not game.flags.get(flag, false):
		return false
	return game.lock_reason(id, owned) == ""


# --- Image de l'arbre ---

## Dossier où ranger les images : « Images/Arborescence » du système, sinon user://images.
static func picture_dir() -> String:
	var pics := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if pics != "" and DirAccess.dir_exists_absolute(pics):
		return pics.path_join("Arborescence") # i18n: non (nom du dossier)
	return ProjectSettings.globalize_path("user://images")


## Nom de fichier sans caractère interdit (Windows) : « arbre-<build>-<date>.png ».
static func picture_name(build_name: String) -> String:
	var safe := ""
	for ch in build_name.strip_edges().to_lower():
		safe += ch if (ch.is_valid_ascii_identifier() or ch.is_valid_int() or ch.unicode_at(0) > 127) else "-"
	while safe.contains("--"):
		safe = safe.replace("--", "-")
	safe = safe.trim_prefix("-").trim_suffix("-")
	var d := Time.get_datetime_dict_from_system()
	var stamp := "%04d%02d%02d-%02d%02d%02d" % [d["year"], d["month"], d["day"], d["hour"], d["minute"], d["second"]]
	return "arbre-%s%s.png" % ["" if safe == "" else safe + "-", stamp]


## Enregistre l'image ; renvoie le chemin complet, ou "" en cas d'échec.
static func save_picture(img: Image, build_name: String, dir := "") -> String:
	if img == null or img.is_empty():
		return ""
	if dir == "":
		dir = picture_dir()
	if DirAccess.make_dir_recursive_absolute(dir) != OK and not DirAccess.dir_exists_absolute(dir):
		return ""
	var path := dir.path_join(picture_name(build_name))
	return path if img.save_png(path) == OK else ""


## Planche carrée du build (build_board.gd) faite de l'image de l'arbre (ui.picture) : héros du build, nom,
## code. « host » porte le SubViewport le temps du rendu. Coroutine. Sans rendu (tests sans écran) ou en cas
## d'échec, renvoie l'image de l'arbre telle quelle ; l'image rendue est toujours neuve.
static func board(host: Node, tree_img: Image, build: Dictionary, caption: String, look: Dictionary, top := 140) -> Image:
	if host == null or tree_img == null or tree_img.is_empty() or DisplayServer.get_name() == "headless":
		return tree_img
	# Chargé ici et non en tête : il dépend des autoloads, absents des tests en script seul.
	var Board = load("res://scripts/build_board.gd")
	var vp := SubViewport.new()
	vp.size = Vector2i(Board.SIDE, Board.SIDE)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var b = Board.new()
	b.tree_img = Board.crop(tree_img, top)
	b.build_name = str(build.get("name", "")).strip_edges()
	b.caption = caption
	b.code = encode(build)
	b.look = look
	vp.add_child(b)
	host.add_child(vp)
	for i in 3:
		await RenderingServer.frame_post_draw
	var out := vp.get_texture().get_image()
	vp.queue_free()
	return out if out != null and not out.is_empty() else tree_img

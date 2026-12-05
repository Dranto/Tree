## Masques d'avant (secrets, data/masques.json) : données, drapeaux et pose des dix masques fendus des Porte-Graine d'avant, en surface et dans les étages.
##
## Un masque se ramasse au contact (masque_avant.gd), sans récompense propre : drapeau masque_<id>.
## À la visite suivante du sanctuaire de la Graine, il s'accroche à une pierre (masques_graine.gd,
## drapeau masque_<id>_pierre). À « greffe_a » masques accrochés, la greffe « greffe » tombe au sol
## (masque_greffe) ; à « porter_a », se tenir devant une pierre fait porter son masque à la place du
## masque du build (masque_porte = id, "" pour le masque du build ; apparence seulement, hero_look.gd).
## Tous ces drapeaux commencent par « masque_ » et sont gardés d'un cycle à l'autre (Cycles.KEEP_PREFIXES).
##
## Le masque du héros (worldbuilding W4, 5/12) : à la fin d'un cycle (Cycles.advance_state), son masque, la
## graine fendue du build, est noté (masque_cycle_<n> = « branche:palier », cycle_note) ; au cycle suivant il se
## pose, intact (sa fente réparée à l'or), au pied de la pierre de la Flétrissure (masques_graine.gd,
## masque_cycle_<n>_pierre) et se porte comme un masque d'avant (id « cycle_<n> », hors des dix : il n'entre
## dans aucun compte). Ces drapeaux commencent aussi par « masque_ » : gardés d'un cycle à l'autre.
## Groupe des masques posés : « masque » (nœuds avec « id » et « etage », 0 en surface), lu par la carte.
class_name Masques
extends RefCounted

const Regions = preload("res://scripts/regions.gd")
const Content = preload("res://scripts/content.gd")
const Dessin = preload("res://scripts/creature_art/heros/masques_avant.gd")

const PATH := "res://data/masques.json"
const GROUP := "masque"
const PREFIX := "masque_"
const GRAFT_FLAG := "masque_greffe"
const WORN_FLAG := "masque_porte"
## Masque du héros, noté à la fin du cycle n : drapeau « masque_cycle_<n> », id « cycle_<n> ».
const CYCLE_FLAG := "masque_cycle_"
const CYCLE_ID := "cycle_"

static var _data: Dictionary = {}


## Contenu de data/masques.json (lu une fois ; reload() pour les tests).
static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_data = d
	return _data


static func reload() -> void:
	_data = {}


static func value(key: String, default = null):
	return data().get(key, default)


## Toutes les entrées (dans l'ordre du fichier).
static func all() -> Array:
	return data().get("masques", [])


static func ids() -> Array:
	return all().map(func(e): return str(e.get("id", "")))


static func entry(id: String) -> Dictionary:
	for e in all():
		if str(e.get("id", "")) == id:
			return e
	return {}


# --- Drapeaux ---

static func found(id: String, flags = null) -> bool:
	var f: Dictionary = game_flags() if flags == null else flags
	return bool(f.get(PREFIX + id, false))


static func hung(id: String, flags = null) -> bool:
	var f: Dictionary = game_flags() if flags == null else flags
	return bool(f.get(PREFIX + id + "_pierre", false))


static func found_count(flags = null) -> int:
	return ids().filter(func(i): return found(i, flags)).size()


static func hung_count(flags = null) -> int:
	return ids().filter(func(i): return hung(i, flags)).size()


## Masques ramassés pas encore accrochés aux pierres de la Graine.
static func to_hang(flags = null) -> Array:
	return ids().filter(func(i): return found(i, flags) and not hung(i, flags))


## Drapeaux de la partie (autoload Game, lu à l'exécution : hero_look.gd charge ce script avant les
## autoloads) ; vide sans Game (tests de dessin).
static func game_flags() -> Dictionary:
	var ml := Engine.get_main_loop()
	var game = ml.root.get_node_or_null("Game") if ml is SceneTree else null
	return game.flags if game != null else {}


## Masque d'avant porté ("" : le masque du build).
static func worn() -> String:
	var w := str(game_flags().get(WORN_FLAG, ""))
	return w if w != "" and (ids().has(w) or cycle_ids().has(w)) else ""


## Le masque peut-il se porter ? (tous accrochés, porter_a atteint).
static func can_wear(flags = null) -> bool:
	return hung_count(flags) >= int(value("porter_a", 10))


# --- Le masque du héros, d'un cycle à l'autre ---

static func is_cycle(id: String) -> bool:
	return id.begins_with(CYCLE_ID)


## Numéro du cycle d'un id « cycle_<n> » (0 si ce n'en est pas un).
static func cycle_of(id: String) -> int:
	return int(id.substr(CYCLE_ID.length())) if is_cycle(id) else 0


## Les masques du héros notés (« cycle_1 », « cycle_2 »…), du plus ancien au plus récent.
static func cycle_ids(flags = null) -> Array:
	var f: Dictionary = game_flags() if flags == null else flags
	var ns: Array = []
	for k in f:
		var key := str(k)
		if key.begins_with(CYCLE_FLAG) and key.substr(CYCLE_FLAG.length()).is_valid_int():
			ns.append(int(key.substr(CYCLE_FLAG.length())))
	ns.sort()
	return ns.map(func(n): return CYCLE_ID + str(n))


## Notés mais pas encore posés au sanctuaire de la Graine.
static func cycles_to_lay(flags = null) -> Array:
	return cycle_ids(flags).filter(func(i): return not hung(i, flags))


## Posés (portables).
static func cycles_laid(flags = null) -> Array:
	return cycle_ids(flags).filter(func(i): return hung(i, flags))


## Note le masque du héros à la fin du cycle n. look : HeroLook.current() (branche dominante et palier).
static func cycle_note(n: int, look: Dictionary, flags: Dictionary) -> void:
	var dom := "aucun"
	var best := 0.0
	var voie: Dictionary = look.get("voie", {})
	for b in voie:
		if float(voie[b]) > best:
			best = float(voie[b])
			dom = str(b)
	flags[CYCLE_FLAG + str(n)] = "%s:%.2f" % [dom, float(look.get("evol", 0.0))]


## Apparence du masque noté d'un id « cycle_<n> » : {voie, evol}, comme celle du héros (esprit.gd).
static func cycle_look(id: String, flags = null) -> Dictionary:
	var f: Dictionary = game_flags() if flags == null else flags
	var parts := str(f.get(PREFIX + id, "")).split(":")
	if parts.size() < 2 or parts[0] == "aucun":
		return {"voie": {}, "evol": float(parts[1]) if parts.size() >= 2 else 0.0}
	return {"voie": {parts[0]: 1.0}, "evol": float(parts[1])}


## Se tenir devant une pierre peut-il faire porter un masque ? (dix masques accrochés, ou un masque du héros posé).
static func wear_open(flags = null) -> bool:
	return can_wear(flags) or not cycles_laid(flags).is_empty()


# --- Pose ---

## Les masques de surface (près de leur trouvaille), ajoutés sous parent ; ceux déjà ramassés aussi
## (le nœud se cache) pour que la carte et les tests les trouvent.
static func spawn_surface(m, parent: Node) -> Array:
	var out: Array = []
	for e in all():
		if not e.has("region"):
			continue
		var n = load("res://scripts/masque_avant.gd").new()
		n.main = m
		n.id = str(e["id"])
		n.region = str(e["region"])
		n.position = surface_position(e, m)
		parent.add_child(n)
		out.append(n)
	return out


## Les masques de l'étage n (chambre + décalage), posés sur la carte d'étage map.
static func spawn_etage(m, map, n: int, parent: Node) -> Array:
	var out: Array = []
	for e in all():
		if int(e.get("etage", 0)) != n or n <= 0:
			continue
		var r: Dictionary = map.room(str(e.get("chambre", "puits")))
		if r.is_empty():
			push_warning("Masque « %s » : chambre introuvable à l'étage %d" % [e.get("id", "?"), n])
			continue
		var d: Array = e.get("decalage", [0, 0])
		var node = load("res://scripts/masque_avant.gd").new()
		node.main = m
		node.id = str(e["id"])
		node.etage = n
		node.region = str(r.get("region", ""))
		node.after = str(e.get("apres", ""))
		node.position = r["pos"] + Vector2(float(d[0]), float(d[1]))
		parent.add_child(node)
		out.append(node)
	return out


## Place d'un masque de surface : la trouvaille « pres_de » de sa région, décalée de « ecart », hors
## des buissons.
static func surface_position(e: Dictionary, m = null) -> Vector2:
	var reg := str(e.get("region", ""))
	var near := {}
	for c in Regions.def(reg).get("curiosites", []):
		if c is Dictionary and str(c.get("id", "")) == str(e.get("pres_de", "")):
			near = c
	var base: Vector2 = load("res://scripts/curiosite.gd").surface_position(near, reg, m) if not near.is_empty() else Regions.place(reg, {"dist": 1800.0, "side": 0.0})
	var ec: Array = e.get("ecart", [0, 0])
	var p := base + Vector2(float(ec[0]), float(ec[1]))
	var h := Regions.WORLD_HALF - 160.0
	p = p.clamp(Vector2(-h, -h), Vector2(h, h))
	if m != null and m.get("flora") != null:
		p = m.flora.push_out(p, 40.0)
	return p


## Erreurs de data/masques.json (check_data.gd, tests).
static func validate() -> Array:
	var errs: Array = []
	var seen := {}
	var stones := {}
	for e in all():
		var id := str(e.get("id", ""))
		if id == "" or seen.has(id):
			errs.append("masques.json : id vide ou en double (%s)" % id)
		seen[id] = true
		if not Dessin.IDS.has(id):
			errs.append("masques.json : « %s » n'a pas de dessin (masques_avant.gd › IDS)" % id)
		if e.has("region"):
			if not Regions.ids().has(str(e["region"])):
				errs.append("masques.json : région inconnue pour « %s »" % id)
			else:
				var ok := false
				for c in Regions.def(str(e["region"])).get("curiosites", []):
					ok = ok or (c is Dictionary and str(c.get("id", "")) == str(e.get("pres_de", "")))
				if not ok:
					errs.append("masques.json : « %s » n'est près d'aucune trouvaille de sa région (pres_de)" % id)
		elif int(e.get("etage", 0)) <= 0:
			errs.append("masques.json : « %s » n'a ni région ni étage" % id)
		var key := "%s/%d" % [e.get("pierre", ""), int(e.get("crochet", 0))]
		if stones.has(key):
			errs.append("masques.json : deux masques au même crochet (%s)" % key)
		stones[key] = true
	if not Content.grafts().has(str(value("greffe", ""))):
		errs.append("masques.json : greffe inconnue")
	return errs

## Étages de la descente sous les racines (autoload « Etages », jalon 15 « Le puits ») : lecture de
## data/etages.json, déblocage des étages et vraie fin au fond.
##
## L'étage où se tient le héros vit dans Game.etage (0 = surface, 1-3 = étages, 4 = le fond) et le plus
## profond atteint dans Game.etage_max, tous deux sauvegardés (version 10). Game.etage_entered(n) part à
## chaque changement (surface comprise). La carte d'un étage et le puits sont dans etage_map.gd.
##
## Lecture, pour tous les systèmes (ennemis, lois, épreuves, gardiens, musique…) :
## - Etages.current() : l'étage en cours (« -- --etage=N » l'impose au lancement) ;
## - Etages.value("clé", défaut, n = étage en cours) : la valeur de « clé » pour l'étage n, lue dans
##   etages.json › etages › "<n>", sinon dans « defaut » ; deux dictionnaires se fusionnent (la clé de
##   l'étage l'emporte), ce qui permet de ne changer qu'une partie de « carte ».
## Déblocage : l'étage n est fait quand chaque id de « gardiens » et l'« epreuve » de l'étage ont leur
## drapeau Etages.flag(n, id) = « etage<n>_<id> » dans Game.flags. Un étage sans gardien ni épreuve
## décrits est fait d'office (le socle se joue avant que les vagues suivantes les ajoutent).
extends Node

## Un gardien d'étage est vaincu (etage_arene.gd) : héritages, succès… Son drapeau est déjà posé.
signal guardian_defeated(n: int, id: String)

const PATH := "res://data/etages.json"
## Étages : 1 à LAST - 1 ; LAST est le fond (la racine de la Flétrissure, la vraie fin).
const FOND := 4
const LAST := FOND
## Drapeau posé quand le fond est fait (vraie fin due).
const FOND_WON := "fond_vaincu"
## Drapeau posé quand la Flétrissure de surface s'est enfoncée et que le puits s'est ouvert.
const WELL_OPEN := "puits_ouvert"
## Drapeau posé quand la fin de l'aventure s'est jouée au fond (sinon, partie d'avant le jalon 15 :
## le nom et le fruit restent au pied de la graine).
const ENDING_AT_FOND := "fin_au_fond"

## Étage imposé par « -- --etage=N » (tests, essais), -1 sinon. Appliqué à Game au lancement d'une
## partie (etage_map.gd), puis oublié : on peut remonter.
var forced := -1
## Les tests peuvent couper la descente (fin de l'aventure à la surface, comme avant le jalon 15).
var override_active = null
var _data: Dictionary = {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--etage="):
			forced = clampi(int(arg.get_slice("=", 1)), 0, LAST)
	_data = load_data()


## Lit data/etages.json (sans cache : les tests peuvent relire après une modification).
static func load_data() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		push_error("Fichier de données introuvable : " + PATH)
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(PATH)) != OK:
		push_error("%s, ligne %d : %s" % [PATH, json.get_error_line(), json.get_error_message()])
		return {}
	return json.data if json.data is Dictionary else {}


## Relit le fichier (tests).
func reload() -> void:
	_data = load_data()


## La descente existe dans cette partie : « actif » dans etages.json, hors de la démo.
func active() -> bool:
	if override_active != null:
		return bool(override_active)
	if Game.is_demo():
		return false
	return bool(_data.get("actif", false))


## L'étage où se tient le héros (0 = surface).
func current() -> int:
	return clampi(int(Game.etage), 0, LAST)


## Vrai sous la surface (étages et fond).
func below() -> bool:
	return current() > 0


## Valeur de « key » pour l'étage n (l'étage en cours par défaut) ; « default » si ni l'étage ni
## « defaut » ne la donnent. Les dictionnaires et tableaux renvoyés sont des copies.
func value(key: String, default = null, n := -1):
	return resolve(_data, key, default, current() if n < 0 else n)


## Règle de lecture, sans état (testable sur des données à part).
static func resolve(data: Dictionary, key: String, default, n: int):
	var base: Dictionary = data.get("defaut", {}) if data.get("defaut") is Dictionary else {}
	var floors: Dictionary = data.get("etages", {}) if data.get("etages") is Dictionary else {}
	var own = floors.get(str(n), {})
	var has_own: bool = own is Dictionary and (own as Dictionary).has(key)
	if not has_own and not base.has(key):
		return default
	var v = own[key] if has_own else base[key]
	if has_own and v is Dictionary and base.get(key) is Dictionary:
		var merged: Dictionary = (base[key] as Dictionary).duplicate(true)
		merged.merge(v, true)
		return merged
	if v is Dictionary or v is Array:
		return v.duplicate(true)
	return v


# --- Drapeaux et déblocage ---

## Drapeau d'un gardien ou d'une épreuve de l'étage n : « etage<n>_<id> ».
static func flag(n: int, id: String) -> String:
	return "etage%d_%s" % [n, id]


## Ids à faire pour finir l'étage n : ses gardiens, puis son épreuve.
func requirements(n: int) -> Array:
	var out: Array = []
	for g in value("gardiens", [], n):
		out.append(str(g))
	var ep := str(value("epreuve", "", n))
	if ep != "":
		out.append(ep)
	return out


## L'étage n est fait : tous ses gardiens et son épreuve ont leur drapeau.
func done(n: int, flags = null) -> bool:
	var f: Dictionary = flags if flags is Dictionary else Game.flags
	for id in requirements(n):
		if not bool(f.get(flag(n, str(id)), false)):
			return false
	return true


## L'étage n est ouvert : la surface toujours ; l'étage 1 quand le puits est ouvert ; l'étage n + 1
## quand l'étage n est fait (le fond quand l'étage 3 l'est).
func unlocked(n: int, flags = null) -> bool:
	var f: Dictionary = flags if flags is Dictionary else Game.flags
	if n <= 0:
		return true
	if n > LAST or not bool(f.get(WELL_OPEN, false)):
		return false
	for k in range(1, n):
		if not done(k, f):
			return false
	return true


## L'étage le plus profond ouvert.
func deepest_open(flags = null) -> int:
	var n := 0
	while n < LAST and unlocked(n + 1, flags):
		n += 1
	return n


## Où mène le puits de la surface : le plus profond atteint (Game.etage_max), ou l'étage d'après
## s'il est ouvert (jamais plus d'un étage neuf d'un coup) ; au moins l'étage 1.
func well_target() -> int:
	return clampi(mini(deepest_open(), int(Game.etage_max) + 1), 1, LAST)


## Note l'arrivée à l'étage n (sans rien déplacer : etage_map.gd s'en charge) ; le signal part si
## l'étage change.
func set_current(n: int) -> void:
	n = clampi(n, 0, LAST)
	var before := int(Game.etage)
	Game.etage = n
	Game.etage_max = maxi(int(Game.etage_max), n)
	if n != before:
		Game.etage_entered.emit(n)


## La vraie fin est due (au fond) : le fond est atteint et fait.
func ending_due() -> bool:
	return active() and int(Game.etage_max) >= FOND and done(FOND) and bool(Game.flags.get(FOND_WON, false))


## La fin de l'aventure se joue au fond (descente active, ou fin déjà vue au fond).
func ending_at_fond() -> bool:
	if bool(Game.flags.get(Objectives.ENDING_SEEN, false)):
		return bool(Game.flags.get(ENDING_AT_FOND, false))
	return active()

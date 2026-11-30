## Liste de souhaits de la démo (jalon Vitrine, lot V4) : en démo seulement, un bouton qui ouvre la
## page Steam du jeu complet : à l'écran titre, au menu pause, et dans le monde après la victoire
## sur la Mère-Ronce et près du sceau de la graine (wishlist_card.gd).
##
## L'identifiant du jeu complet est « app_id » de res://data/steam.json (« demo_app_id » est celui de
## la démo). Dans l'overlay Steam (GodotSteam activateGameOverlayToStore) quand Steam est là et que
## l'overlay est actif, sinon dans le navigateur (store.steampowered.com/app/<id>). Dans le jeu
## complet, rien : available() est faux et aucun bouton n'est ajouté.
##
## Statique, sans autoload : un test lancé par « -s » peut précharger ce script.
extends RefCounted

const Demo = preload("res://scripts/demo.gd")
const Content = preload("res://scripts/content.gd")

## App ID de test de Valve, si data/steam.json manque (même repli que SteamBridge).
const TEST_APP_ID := 480
const STORE_URL := "https://store.steampowered.com/app/%d"


## Le bouton existe : seulement dans la démo.
static func available() -> bool:
	return Demo.active()


## Identifiant Steam du jeu complet (pas celui de la démo).
static func app_id() -> int:
	var id := int(Content._load("steam").get("app_id", TEST_APP_ID))
	return id if id > 0 else TEST_APP_ID


static func url() -> String:
	return STORE_URL % app_id()


## Ouvre la page du jeu complet : « overlay » si elle s'est ouverte dans l'overlay Steam, « navigateur »
## sinon, « » hors démo. « bridge » : la passerelle Steam (l'autoload SteamBridge par défaut).
static func open(bridge = null) -> String:
	if not available():
		return ""
	if bridge != null and bridge.open_store(app_id()):
		return "overlay"
	OS.shell_open(url())
	return "navigateur"

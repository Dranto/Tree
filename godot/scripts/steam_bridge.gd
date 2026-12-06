## Passerelle Steam (autoload « SteamBridge », jalon 12 D).
##
## Steam est FACULTATIF : la bibliothèque GodotSteam (GDExtension, dans addons/godotsteam, posée par
## tools/steam-fetch.sh et absente du dépôt) et le client Steam peuvent manquer. Dans ce cas, tout
## ce fichier est sans effet et le jeu tourne exactement pareil (tests, CI, éditeur sans Steam).
## Le singleton « Steam » n'est jamais nommé directement : il est pris par Engine.get_singleton, et
## les tests en posent un faux avec attach() (tests/steam_fake.gd).
##
## Ce qu'il fait quand Steam est là :
##   - succès : un par boss (ACHIEVEMENTS), débloqués à la mort du boss (boss_arena.gd,
##     finale_arena.gd) et rattrapés au chargement d'une sauvegarde où le boss est déjà vaincu
##     (save_game.gd › apply → sync_achievements) ;
##   - Steam Cloud : la sauvegarde (user://saves/partie.json) et les options (user://settings.cfg)
##     sont envoyées après chaque écriture ; au lancement, la copie la plus récente gagne (date
##     « saved_at » de la sauvegarde, date du fichier pour les options) ;
##   - présence enrichie : la région où se trouve le héros (set_region, appelé par main.gd ; dans un étage : humus, galeries, nappe, fond) ;
##     les textes sont dans steam/rich_presence.vdf, à déposer sur Steamworks ;
##   - frise de l'enregistrement de jeu (Steam Timeline) : marqueurs d'entrée, de phase et de victoire des boss,
##     d'entrée dans un étage, de vraie forme vaincue et de fin, et état « Combat : … » pendant un boss
##     (timeline_event, boss_entered…) ; sans les fonctions Timeline dans GodotSteam, sans effet ;
##   - liste de souhaits de la démo : open_store() ouvre la page du jeu complet dans l'overlay (wishlist.gd) ;
##   - Steam Deck : is_deck() (échelle de texte par défaut, settings.gd) et clavier virtuel pour
##     renommer un build (tree_builds.gd › show_keyboard / ask_text).
##
## App ID : un seul endroit, res://data/steam.json (« app_id » pour le jeu, « demo_app_id » pour la
## démo). 480 = « Spacewar », l'App ID de test de Valve, en attendant ceux du jeu. Il est transmis à
## l'API Steam par la variable SteamAppId : pas besoin de steam_appid.txt à côté de l'exécutable.
##
## Vérification d'un build exporté : « -- --steam-probe » écrit l'état de Steam et la liste des
## fonctions GodotSteam utilisées ici qui manqueraient, puis quitte (tools/export-smoke.sh, CI).
extends Node

const Content = preload("res://scripts/content.gd")
const Demo = preload("res://scripts/demo.gd")

## App ID de test de Valve, si data/steam.json manque.
const TEST_APP_ID := 480
## Identifiants des succès, à créer à l'identique sur Steamworks (textes : steam/succes.md).
const BOSS_ACHIEVEMENTS := ["BOSS_RONCE", "BOSS_SPORE", "BOSS_VENT", "BOSS_SEVE", "BOSS_AUBE", "BOSS_RACINE", "BOSS_FINALE"]
## Succès du New Game+ (jalon 14 S) : finir le cycle N, c'est vaincre la Flétrissure pendant ce cycle.
## Pas de succès au-delà du cycle 3 (contenu nouveau jusque-là) : finir le cycle 4 compte pour CYCLE_3.
const CYCLE_ACHIEVEMENTS := {2: "CYCLE_2", 3: "CYCLE_3"}
## Succès de la descente (jalon 15, chantier S) : un par vraie forme (gardien d'étage), posé à
## Etages.guardian_defeated, et DESCENTE à la vraie fin au fond (Etages.FOND_WON). Succès → [étage, gardien]
## (le drapeau est Etages.flag(étage, gardien)).
const FORME_ACHIEVEMENTS := {"FORME_MYCELIUM": [1, "mycelium"], "FORME_NYMPHE": [1, "nymphe"],
	"FORME_RHIZOME": [2, "rhizome"], "FORME_HARFANG": [2, "harfang"],
	"FORME_BUVEUR": [3, "buveur"], "FORME_SOCLE": [3, "socle"], "FORME_RACINE": [4, "racine"]}
const DESCENTE_ACHIEVEMENT := "DESCENTE"
## Succès du contenu facultatif (chantier F-E, 6/12) : les trois épreuves des étages, les dix masques
## d'avant, toutes les trouvailles, et la Mère-Ronce et la Flétrissure vaincues en Difficile. Cumulatifs
## d'un cycle à l'autre : ce qui est fait est noté par un drapeau « succes_… » (gardé par Cycles.KEEP_PREFIXES),
## car les drapeaux d'épreuve et de trouvaille reviennent à zéro à chaque cycle. Rien dans la démo.
const COLLECTION_ACHIEVEMENTS := ["TROIS_EPREUVES", "DIX_MASQUES", "TROUVAILLES", "RONCE_DIFFICILE", "FINALE_DIFFICILE"]
const SUCCES_PREFIX := "succes_"
## Épreuves de la descente : [étage, id] (drapeau Etages.flag).
const EPREUVES := [[1, "larve"], [2, "greffe"], [3, "remontee"]]
const Regions = preload("res://scripts/regions.gd")
const ACHIEVEMENTS := BOSS_ACHIEVEMENTS + ["CYCLE_2", "CYCLE_3"] + ["FORME_MYCELIUM", "FORME_NYMPHE",
	"FORME_RHIZOME", "FORME_HARFANG", "FORME_BUVEUR", "FORME_SOCLE", "FORME_RACINE", "DESCENTE"] + COLLECTION_ACHIEVEMENTS
## Drapeau d'aventure de la Flétrissure vaincue (Objectives.FINALE_WON).
const FINALE_FLAG := "finale_vaincue"
## Fichiers suivis par Steam Cloud : chemin local → nom dans le Cloud.
## Les trois places de sauvegarde (save_game.gd) ; l'ancien « partie.json » du Cloud est repris à la place 1.
const SAVE_PATH := "user://saves/partie_1.json"
const SETTINGS_PATH := "user://settings.cfg"
const LEGACY_CLOUD_NAME := "partie.json"
const CLOUD_FILES := {SAVE_PATH: "partie_1.json", "user://saves/partie_2.json": "partie_2.json",
	"user://saves/partie_3.json": "partie_3.json", SETTINGS_PATH: "settings.cfg"}
## Fonctions du singleton GodotSteam appelées par ce fichier (vérifiées par --steam-probe).
## isSteamRunningOnSteamDeck n'y est pas : GodotSteam 4.24 ne l'a plus ; le Deck se reconnaît alors
## à la variable SteamDeck=1 que Steam pose sur la console (detect_deck).
## Nombre d'arguments passés par ce fichier à chaque fonction (la sonde vérifie que GodotSteam les accepte).
const API := {"steamInitEx": 0, "run_callbacks": 0, "setAchievement": 1, "storeStats": 0,  # i18n: non
	"setRichPresence": 2, "clearRichPresence": 0, "isCloudEnabledForAccount": 0,  # i18n: non
	"isCloudEnabledForApp": 0, "fileExists": 1, "fileWrite": 3, "fileRead": 2, "getFileSize": 1,  # i18n: non
	"getFileTimestamp": 1, "isSteamInBigPictureMode": 0, "showFloatingGamepadTextInput": 5,  # i18n: non
	"showGamepadTextInput": 5, "activateGameOverlayToStore": 2, "isOverlayEnabled": 0,  # i18n: non
	"addInstantaneousTimelineEvent": 6, "setTimelineGameMode": 1, "setTimelineTooltip": 2, "clearTimelineTooltip": 1}  # i18n: non
## Frise de l'enregistrement de jeu Steam (Timeline) : icônes fournies par Steam, mode « en jeu »
## (TimelineGameMode PLAYING) et priorité des événements (0 à 1000), clip proposé pour les victoires.
const TIMELINE_PLAYING := 1
const CLIP_STANDARD := 1
const CLIP_FEATURED := 2
## Mode du clavier flottant du Deck : une seule ligne (EFloatingGamepadTextInputMode).
const FLOATING_SINGLE_LINE := 0

## Le singleton Steam (ou un faux, dans les tests) ; null sans Steam.
## L'overlay Steam vient de s'ouvrir (Maj+Tab, bouton Steam du Deck) : la partie se met en pause (main.gd),
## la fenêtre gardant le focus pendant l'overlay.
signal overlay_opened

var _steam = null
var _region := ""
## Succès déjà envoyés pendant cette session (évite de rappeler Steam à chaque chargement).
var _unlocked := {}
## Saisie en cours au clavier virtuel plein écran : fonction rappelée avec le texte.
var _text_callback := Callable()
## Raison de l'absence de Steam, pour le journal et les tests.
var status := "inactif"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	# « --no-steam » ignore Steam ; sinon on tente, sans rien exiger.
	if "--no-steam" in args or not Engine.has_singleton("Steam"):
		status = "absent"
		set_process(false)
	else:
		_start(Engine.get_singleton("Steam"))
	if "--steam-probe" in args:
		_probe.call_deferred()
	var game := get_node_or_null("/root/Game")
	if game != null and not game.etage_entered.is_connected(_on_etage_entered):
		game.etage_entered.connect(_on_etage_entered)
	var etages := get_node_or_null("/root/Etages")
	if etages != null and not etages.guardian_defeated.is_connected(_on_guardian_defeated):
		etages.guardian_defeated.connect(_on_guardian_defeated)


## Identifiant Steam de ce build : celui de la démo dans un build démo, sinon celui du jeu.
static func app_id() -> int:
	var d := Content._load("steam")
	var id = d.get("demo_app_id" if Demo.active() else "app_id", d.get("app_id", TEST_APP_ID))
	return int(id) if int(id) > 0 else TEST_APP_ID


## Succès de ce build : un par boss et un par cycle fini du NG+ ; dans la démo (sans NG+), seulement
## celui de la Mère-Ronce.
static func achievements() -> Array:
	if not Demo.active():
		return ACHIEVEMENTS
	var demo = Content._load("steam").get("demo_achievements", ["BOSS_RONCE"])
	return ACHIEVEMENTS.filter(func(id): return id in demo)


## Succès de la vraie forme du gardien « id » de l'étage n (« » si ce gardien n'en a pas).
static func forme_achievement(n: int, id: String) -> String:
	for a in FORME_ACHIEVEMENTS:
		if FORME_ACHIEVEMENTS[a] == [n, id]:
			return a
	return ""


## Le héros arrive dans un étage de la descente (Game.etage_entered) : un marqueur sur la frise.
func _on_etage_entered(n: int) -> void:
	if n >= 1:
		timeline_event(Loc.t("Descente : étage %d") % n, "", "steam_flag", 400)  # i18n: non


## Un gardien d'étage vient de mourir (Etages.guardian_defeated) : sa vraie forme, et DESCENTE si c'était
## la racine de la Flétrissure, au fond.
func _on_guardian_defeated(n: int, id: String) -> void:
	var a := forme_achievement(n, id)
	timeline_event(Loc.t("Vraie forme vaincue"), "", "steam_crown", 900, CLIP_FEATURED)  # i18n: non
	timeline_state("")
	if a != "":
		unlock(a)
	if n >= 4 and id == "racine":
		unlock(DESCENTE_ACHIEVEMENT)


## Fonctions de API absentes d'un objet Steam, ou qui n'acceptent pas ce nombre d'arguments
## (version de GodotSteam incompatible).
static func missing_api(steam) -> Array:
	if steam == null:
		return API.keys()
	var sig := {}
	for m in steam.get_method_list():
		sig[m["name"]] = m
	var out: Array = []
	for name in API:
		if not steam.has_method(name):
			out.append(name)
		elif sig.has(name):
			var total: int = (sig[name]["args"] as Array).size()
			var optional: int = (sig[name]["default_args"] as Array).size()
			var vararg: bool = int(sig[name].get("flags", 0)) & METHOD_FLAG_VARARG != 0
			if API[name] < total - optional or (API[name] > total and not vararg):
				out.append("%s (%d arguments, attend %d à %d)" % [name, API[name], total - optional, total])  # i18n: non
	return out


## « --steam-probe » : bilan pour la CI et pour Antoine, puis sortie.
func _probe() -> void:
	var lib := Engine.has_singleton("Steam")
	print("STEAM-PROBE bibliotheque=%s statut=%s app_id=%d demo=%s" % ["oui" if lib else "non", status, app_id(), Demo.active()])  # i18n: non
	if lib:
		var steam = Engine.get_singleton("Steam")
		if steam.has_method("get_godotsteam_version"):
			print("STEAM-PROBE GodotSteam %s" % str(steam.get_godotsteam_version()))  # i18n: non
		var miss := missing_api(steam)
		print("STEAM-PROBE fonctions manquantes : %s" % (", ".join(miss) if not miss.is_empty() else "aucune"))  # i18n: non
		if not miss.is_empty():
			# Noms voisins, pour retrouver une fonction renommée par GodotSteam.
			var names: Array = []
			for m in steam.get_method_list():
				var n: String = m["name"]
				if n.containsn("deck") or n.containsn("version") or n.containsn("bigpicture"):  # i18n: non
					names.append(n)
			print("STEAM-PROBE fonctions voisines : %s" % ", ".join(names))  # i18n: non
	get_tree().quit(0)


func _process(_delta: float) -> void:
	if _steam != null:
		_steam.run_callbacks()


## Branche un objet Steam (le vrai singleton ou un faux) et l'initialise. Renvoie true si Steam répond.
func attach(steam) -> bool:
	_steam = null
	_unlocked = {}
	_region = ""
	Loc.steam_language = ""
	if steam == null:
		status = "absent"
		set_process(false)
		return false
	return _start(steam)


func _start(steam) -> bool:
	# Lu par l'API Steam au démarrage, comme steam_appid.txt (lancement hors du client Steam).
	var id := app_id()
	OS.set_environment("SteamAppId", str(id))  # i18n: non
	OS.set_environment("SteamGameId", str(id))  # i18n: non
	var res = steam.steamInitEx() if steam.has_method("steamInitEx") else steam.steamInit()  # i18n: non
	var ok := false
	if res is Dictionary:
		ok = int(res.get("status", 1)) == 0
		status = "actif" if ok else "refusé : %s" % str(res.get("verbal", res))  # i18n: non
	else:
		ok = bool(res)
		status = "actif" if ok else "refusé"  # i18n: non
	if not ok:
		print("Steam : %s (le jeu continue sans Steam)." % status)
		set_process(false)
		return false
	_steam = steam
	set_process(true)
	# Langue du jeu choisie dans Steam : elle passe avant celle du système (Loc.resolve, « Automatique »).
	if _steam.has_method("getCurrentGameLanguage"):  # i18n: non
		Loc.steam_language = str(_steam.getCurrentGameLanguage())
	print("Steam : actif (App ID %d)." % id)
	if _steam.has_signal("gamepad_text_input_dismissed"):
		_steam.connect("gamepad_text_input_dismissed", _on_text_dismissed)
	if _steam.has_signal("overlay_toggled") and not _steam.is_connected("overlay_toggled", _on_overlay):  # i18n: non
		_steam.connect("overlay_toggled", _on_overlay)  # i18n: non
	cloud_pull()
	return true


func active() -> bool:
	return _steam != null


# --- Succès ---

## Succès d'un boss de région (« ronce » → BOSS_RONCE ; « finale » → BOSS_FINALE).
static func boss_achievement(region: String) -> String:
	return "BOSS_" + region.to_upper()


## Succès des cycles finis quand la Flétrissure meurt au cycle « cycle » : CYCLE_2 au cycle 2,
## CYCLE_2 et CYCLE_3 au cycle 3 et au-delà. Vide au cycle 1 (la première fin a BOSS_FINALE).
static func cycle_achievements(cycle: int) -> Array:
	var out: Array = []
	for n in CYCLE_ACHIEVEMENTS:
		if cycle >= n:
			out.append(CYCLE_ACHIEVEMENTS[n])
	return out


## La Flétrissure vient de mourir : BOSS_FINALE et, au NG+, le succès du cycle fini.
func unlock_finale(cycle: int) -> void:
	unlock(boss_achievement("finale"))
	for id in cycle_achievements(cycle):
		unlock(id)


## Débloque un succès. Sans effet sans Steam ou pour un identifiant inconnu.
func unlock(id: String) -> void:
	if _steam == null or not (id in achievements()) or _unlocked.has(id):
		return
	_unlocked[id] = true
	_steam.setAchievement(id)
	_steam.storeStats()


## Succès mérités d'après les drapeaux d'aventure (boss vaincus) et le cycle en cours (« cycle » ;
## Cycles.current() par défaut), dans l'ordre de achievements(). Les drapeaux d'aventure reviennent à
## zéro à chaque cycle : la Flétrissure vaincue au cycle N a fini le cycle N.
static func earned(flags: Dictionary, cycle := -1) -> Array:
	var out: Array = []
	var n: int = cycle if cycle >= 1 else Cycles.current()
	# Les drapeaux d'aventure reviennent à zéro à chaque cycle, mais être au cycle n > 1, c'est avoir fini
	# le cycle n - 1 : tous les boss de région sont vaincus et ses succès de cycle sont dus.
	var past := cycle_achievements(n - 1) if n > 1 else []
	for id in achievements():
		# Les drapeaux d'étage reviennent à zéro au cycle suivant ; l'héritage du gardien (gardé d'un cycle à
		# l'autre, Heritage.etage_flag) dit qu'il a été vaincu à un cycle passé.
		if id in COLLECTION_ACHIEVEMENTS:
			if collection_done(id, flags):
				out.append(id)
			continue
		if id == DESCENTE_ACHIEVEMENT:
			if bool(flags.get("fond_vaincu", false)) or bool(flags.get("etage4_racine_heritage", false)):  # Etages.FOND_WON
				out.append(id)
			continue
		if FORME_ACHIEVEMENTS.has(id):
			var e: Array = FORME_ACHIEVEMENTS[id]
			var g := "etage%d_%s" % [e[0], e[1]]  # Etages.flag
			if bool(flags.get(g, false)) or bool(flags.get(g + "_heritage", false)):
				out.append(id)
			continue
		if id.begins_with("CYCLE_"):
			if id in past or (bool(flags.get(FINALE_FLAG, false)) and id in cycle_achievements(n)):
				out.append(id)
			continue
		var region: String = id.trim_prefix("BOSS_").to_lower()
		var flag: String = FINALE_FLAG if region == "finale" else region + "_boss_vaincu"
		if n > 1 or bool(flags.get(flag, false)):
			out.append(id)
	return out


## Identifiants de toutes les trouvailles (surface et étages).
static func curio_ids() -> Array:
	var out: Array = []
	for reg in Regions.ids():
		for e in Regions.def(reg).get("curiosites", []):
			if e is Dictionary:
				out.append(str(e.get("id", "")))
	for n in range(1, 4):
		for e in Etages.value("curiosites", [], n):
			if e is Dictionary:
				out.append(str(e.get("id", "")))
	return out


## Note dans « flags » ce que les drapeaux du cycle disent d'épreuves et de trouvailles faites : ces drapeaux
## reviennent à zéro au cycle suivant, pas les « succes_… ».
static func latch_collection(flags: Dictionary) -> void:
	for e in EPREUVES:
		if bool(flags.get(Etages.flag(e[0], e[1]), false)):
			flags[SUCCES_PREFIX + "epreuve_" + str(e[1])] = true
	for id in curio_ids():
		if bool(flags.get("curio_" + id, false)):
			flags[SUCCES_PREFIX + "curio_" + id] = true


## Drapeau « succes_… » posé à la victoire sur un boss en Difficile (région « ronce » ou « finale »).
static func hard_flag(region: String) -> String:
	return SUCCES_PREFIX + region + "_difficile"


## Le succès du contenu facultatif « id » est-il mérité d'après ces drapeaux ?
static func collection_done(id: String, flags: Dictionary) -> bool:
	var f := flags.duplicate()
	latch_collection(f)
	match id:
		"TROIS_EPREUVES":
			return EPREUVES.all(func(e): return bool(f.get(SUCCES_PREFIX + "epreuve_" + str(e[1]), false)))
		"DIX_MASQUES":
			return Masques.found_count(f) >= Masques.ids().size()
		"TROUVAILLES":
			return curio_ids().all(func(c): return bool(f.get(SUCCES_PREFIX + "curio_" + c, false)))
		"RONCE_DIFFICILE":
			return bool(f.get(hard_flag("ronce"), false))
		"FINALE_DIFFICILE":
			return bool(f.get(hard_flag("finale"), false))
	return false


## Une épreuve, une trouvaille ou un masque vient d'être fait, ou un boss vaincu en Difficile : note ce qui
## compte et débloque ce qui est mérité. « hard_region » : région du boss vaincu en Difficile (« » sinon).
func note_collection(hard_region := "") -> void:
	if hard_region in ["ronce", "finale"] and Settings.difficulty == "difficile":
		Game.flags[hard_flag(hard_region)] = true
	latch_collection(Game.flags)
	for id in COLLECTION_ACHIEVEMENTS:
		if id in achievements() and collection_done(id, Game.flags):
			unlock(id)


## Rattrapage : débloque les succès des boss déjà vaincus (sauvegarde d'avant Steam, autre machine).
func sync_achievements(flags: Dictionary) -> void:
	for id in earned(flags):
		unlock(id)


# --- Frise de l'enregistrement (Steam Timeline) ---

## Pose un marqueur sur la frise à l'instant présent. Sans Steam, ou avec une GodotSteam sans Timeline,
## sans effet. Les textes sont déjà traduits par l'appelant (Loc.t).
func timeline_event(title: String, description: String, icon: String, priority := 500, clip := 0) -> void:
	if _steam == null or not _steam.has_method("addInstantaneousTimelineEvent"):  # i18n: non
		return
	if _steam.has_method("setTimelineGameMode"):  # i18n: non
		_steam.setTimelineGameMode(TIMELINE_PLAYING)  # i18n: non
	_steam.addInstantaneousTimelineEvent(title, description, icon, priority, 0.0, clip)  # i18n: non


## État de la frise (la bande de texte) : « » l'efface. Utilisé pendant un combat de boss.
func timeline_state(text: String) -> void:
	if _steam == null:
		return
	if text == "":
		if _steam.has_method("clearTimelineTooltip"):  # i18n: non
			_steam.clearTimelineTooltip(0.0)  # i18n: non
	elif _steam.has_method("setTimelineTooltip"):  # i18n: non
		_steam.setTimelineTooltip(text, 0.0)  # i18n: non


## Un boss entre en scène : marqueur d'entrée et état « combat » jusqu'à sa fin.
func boss_entered(boss_name: String) -> void:
	var nm := Loc.data(boss_name)
	timeline_event(Loc.t("%s : le combat commence") % nm, "", "steam_attack", 600)  # i18n: non
	timeline_state(Loc.t("Combat : %s") % nm)  # i18n: non


## Un boss change de phase.
func boss_phase(boss_name: String, phase: int) -> void:
	timeline_event(Loc.t("%s : phase %d") % [Loc.data(boss_name), phase], "", "steam_starburst", 450)  # i18n: non


## Un boss de région (ou la Flétrissure) est vaincu.
func boss_won(boss_name: String) -> void:
	timeline_event(Loc.t("Victoire : %s") % Loc.data(boss_name), "", "steam_completed", 800, CLIP_FEATURED)  # i18n: non
	timeline_state("")


## La vraie fin de l'aventure commence.
func ending_begun() -> void:
	timeline_event(Loc.t("La fin"), "", "steam_ribbon", 1000, CLIP_FEATURED)  # i18n: non


# --- Présence enrichie ---

## Jeton de présence de l'étage n (steam/rich_presence.vdf : #Region_humus…) ; « » hors des étages.
static func etage_presence(n: int) -> String:
	return ["", "humus", "galeries", "nappe", "fond"][clampi(n, 0, 4)]


## Région où se trouve le héros (« ronce »… ou « finale » sous la graine). Envoyé seulement s'il change.
func set_region(region: String) -> void:
	if _steam == null or region == _region:
		return
	_region = region
	if region == "":
		_steam.clearRichPresence()
		return
	# Jetons de steam/rich_presence.vdf : « #Explore » affiche « {#Region_%region%} ».
	_steam.setRichPresence("region", region)
	_steam.setRichPresence("steam_display", "#Explore")  # i18n: non


# --- Steam Cloud ---

func _cloud_on() -> bool:
	return _steam != null and _steam.isCloudEnabledForAccount() and _steam.isCloudEnabledForApp()


## Envoie un fichier suivi (après son écriture). Sans effet sans Steam ou hors CLOUD_FILES.
func cloud_push(path: String) -> void:
	if not CLOUD_FILES.has(path) or not _cloud_on() or not FileAccess.file_exists(path):
		return
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return
	_steam.fileWrite(CLOUD_FILES[path], bytes, bytes.size())


## Au lancement : pour chaque fichier suivi, garde la copie la plus récente (Cloud ou disque).
func cloud_pull() -> void:
	if not _cloud_on():
		return
	# Une seule place avant les trois : le fichier du Cloud « partie.json » devient la place 1 (sur le disque
	# d'abord, car SaveGame n'a pas encore tourné), puis le Cloud suit son nom neuf.
	preload("res://scripts/save_game.gd").migrate_legacy()
	if _steam.fileExists(LEGACY_CLOUD_NAME) and not _steam.fileExists(CLOUD_FILES[SAVE_PATH]):
		var old: PackedByteArray = _cloud_read(LEGACY_CLOUD_NAME)
		if not old.is_empty():
			_steam.fileWrite(CLOUD_FILES[SAVE_PATH], old, old.size())
	for path in CLOUD_FILES:
		var name: String = CLOUD_FILES[path]
		var has_local := FileAccess.file_exists(path)
		if not _steam.fileExists(name):
			if has_local:
				cloud_push(path)
			continue
		var remote: PackedByteArray = _cloud_read(name)
		if remote.is_empty():
			continue
		if not has_local:
			_write_local(path, remote)
			continue
		var local := FileAccess.get_file_as_bytes(path)
		if local == remote:
			continue
		var local_date := _date(path, local, FileAccess.get_modified_time(path))
		var remote_date := _date(path, remote, int(_steam.getFileTimestamp(name)))
		if remote_date > local_date:
			_write_local(path, remote)
			print("Steam Cloud : %s plus récent dans le Cloud, repris." % name)
		elif local_date > remote_date:
			cloud_push(path)


func _cloud_read(name: String) -> PackedByteArray:
	var size := int(_steam.getFileSize(name))
	if size <= 0:
		return PackedByteArray()
	var res = _steam.fileRead(name, size)
	if res is Dictionary:
		var buf = res.get("buf", PackedByteArray())
		return buf if buf is PackedByteArray else PackedByteArray()
	return res if res is PackedByteArray else PackedByteArray()


## Date d'une copie : « saved_at » pour la sauvegarde (la même sur toutes les machines), sinon
## la date du fichier. Une sauvegarde illisible (tronquée par une coupure pendant l'écriture) est la
## plus vieille : elle ne remplace jamais une copie saine, ni dans le Cloud ni sur le disque.
static func _date(path: String, bytes: PackedByteArray, fallback: int) -> int:
	if path.begins_with("user://saves/partie_"):
		# JSON.new().parse : une copie abîmée est un cas prévu, pas une erreur à crier dans la console.
		var json := JSON.new()
		var parsed = json.data if json.parse(bytes.get_string_from_utf8()) == OK else null
		if not (parsed is Dictionary):
			return -1
		if parsed.has("saved_at"):
			return int(parsed["saved_at"])
	return fallback


## Écrit la copie du Cloud sur le disque ; l'ancienne copie locale est gardée en .bak.
static func _write_local(path: String, bytes: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(abs_path, abs_path + ".bak")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_buffer(bytes)
		f.close()


# --- Page de boutique ---

## Ouvre la page boutique du jeu « id » dans l'overlay Steam. Renvoie false sans Steam ou si l'overlay
## est coupé : l'appelant ouvre alors le navigateur.
func open_store(id: int) -> bool:
	if _steam == null or not _steam.has_method("activateGameOverlayToStore"):  # i18n: non
		return false
	if _steam.has_method("isOverlayEnabled") and not bool(_steam.isOverlayEnabled()):  # i18n: non
		return false
	# 0 : k_EOverlayToStoreFlag_None, la page sans rien ajouter au panier.
	_steam.activateGameOverlayToStore(id, 0)
	return true


# --- Steam Deck et clavier virtuel ---

## Vrai sur un Steam Deck (variable posée par Steam, ou API Steam). Statique : settings.gd s'en sert
## avant que l'autoload soit prêt.
static func detect_deck(steam = null) -> bool:
	if OS.get_environment("SteamDeck") == "1":
		return true
	if steam == null and Engine.has_singleton("Steam"):
		steam = Engine.get_singleton("Steam")
	return steam != null and steam.has_method("isSteamRunningOnSteamDeck") and bool(steam.isSteamRunningOnSteamDeck())  # i18n: non


func is_deck() -> bool:
	return detect_deck(_steam)


## Le clavier virtuel de Steam est utilisable (Deck, ou Steam en mode Big Picture).
func text_input_available() -> bool:
	if _steam == null:
		return false
	return is_deck() or bool(_steam.isSteamInBigPictureMode())


## Clavier flottant du Deck sous un champ de texte qui vient de prendre le focus (saisie directe
## dans le champ). Renvoie false s'il n'a pas pu s'ouvrir.
func show_keyboard(edit: Control) -> bool:
	if not text_input_available() or not is_instance_valid(edit):
		return false
	var r := edit.get_viewport().get_screen_transform() * edit.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, edit.size)
	return bool(_steam.showFloatingGamepadTextInput(FLOATING_SINGLE_LINE, int(r.position.x), int(r.position.y), int(r.size.x), int(r.size.y)))


## Saisie au clavier virtuel plein écran de Steam (à la manette) : callback(texte) est rappelée si
## le joueur valide. Renvoie false si le clavier n'a pas pu s'ouvrir.
func ask_text(description: String, current: String, max_length: int, callback: Callable) -> bool:
	if not text_input_available():
		return false
	# 0, 0 : texte normal, une seule ligne (EGamepadTextInputMode, EGamepadTextInputLineMode).
	if not bool(_steam.showGamepadTextInput(0, 0, description, max_length, current)):
		return false
	_text_callback = callback
	return true


## Fin de la saisie plein écran. Selon la version de GodotSteam, le texte vient avec le signal ou
## se lit avec getEnteredGamepadTextInput.
func _on_text_dismissed(submitted = false, text = null, _app_id = null) -> void:
	var cb := _text_callback
	_text_callback = Callable()
	if not bool(submitted) or not cb.is_valid():
		return
	if text == null and _steam != null and _steam.has_method("getEnteredGamepadTextInput"):  # i18n: non
		text = _steam.getEnteredGamepadTextInput()
	if text is Dictionary:
		text = text.get("text", "")
	cb.call(str(text))


## Overlay Steam ouvert ou fermé. Selon la version de GodotSteam : (actif) ou (actif, par le joueur, app).
func _on_overlay(is_active = false, _user_initiated = null, _app_id = null) -> void:
	if bool(is_active):
		overlay_opened.emit()

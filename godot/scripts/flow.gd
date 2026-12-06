## Enchaînement des écrans : titre, nouvelle partie, reprise, retour au titre.
## Points d'entrée « Continuer » et « Nouvelle partie » : la sauvegarde viendra se brancher
## sur has_save() et load_save() sans toucher aux menus.
extends Node

const TITLE_SCENE := "res://scenes/title.tscn"
const GAME_SCENE := "res://scenes/main.tscn"
const LoadingScreen = preload("res://scripts/loading_screen.gd")
## Part du filet de l'écran de chargement : lecture de la scène de jeu (en arrière-plan), puis
## construction du monde (main.gd, étalée sur plusieurs images). Le reste va à la préparation du monde.
const LOAD_SHARE := 0.08
const LAUNCH_SHARE := 0.25
## Fondu d'entrée de l'écran de chargement au clic (s).
const FADE_IN := 0.2

## Mis à vrai par le mode de test automatique pour passer l'écran titre.
var skip_title := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--autotest" or a == "--benchmark" or a.begins_with("--autotest="):
			skip_title = true


## Vrai quand la partie qui démarre doit reprendre la sauvegarde (lu par la scène de jeu).
var continue_requested := false
## Vrai quand la partie qui démarre vient de « Nouvelle partie » (lu et remis à faux par la scène
## de jeu) : le premier Flétri y arrive seul (tutoriel discret, main.gd). Les tests qui ouvrent la
## scène de jeu directement ne l'ont pas.
var fresh_game := false


## Autoload de sauvegarde, s'il existe : les menus n'en dépendent pas.
func _save_node() -> Node:
	return get_node_or_null("/root/SaveGame")


## Vrai s'il existe une partie à reprendre.
func has_save() -> bool:
	var s := _save_node()
	return s != null and (s.any_save() if s.has_method("any_save") else s.has_method("has_save") and s.has_save())


## Résumé de la sauvegarde pour le bouton « Continuer » ({} si aucun).
func save_summary() -> Dictionary:
	var s := _save_node()
	if s != null and s.has_method("latest_slot") and has_save():
		var n: int = s.latest_slot()
		return s.peek(s.path_of(n)) if n > 0 else {}
	return {}


## Résumés des trois places de sauvegarde (voir SaveGame.slots), [] sans autoload de sauvegarde.
func save_slots() -> Array:
	var s := _save_node()
	return s.slots() if s != null and s.has_method("slots") else []


## « slot » : place choisie (1 à 3) ; 0 : celle de la partie en cours.
func _use_slot(slot: int) -> void:
	var s := _save_node()
	if slot > 0 and s != null and "slot" in s:
		s.slot = clampi(slot, 1, 3)


func new_game(slot := 0) -> void:
	if _launch != null:
		return
	_use_slot(slot)
	continue_requested = false
	fresh_game = true
	Game.reset()
	_open_game()


## « Continuer » : la dernière partie jouée (slot 0), ou la place donnée.
func continue_game(slot := 0) -> void:
	if not has_save() or _launch != null:
		return
	if slot <= 0:
		var s := _save_node()
		slot = s.latest_slot() if s != null and s.has_method("latest_slot") else 0
	_use_slot(slot)
	continue_requested = true
	Game.reset()
	_open_game()


## Recharge la scène de jeu (passage au cycle suivant, Cycles.start_next) : « Continuer » si
## continue_requested est vrai, sinon l'état de Game tel quel.
func reload_game() -> void:
	if _launch != null:
		return
	fresh_game = false
	_open_game()


func go_title() -> void:
	_open(TITLE_SCENE)


func quit() -> void:
	get_tree().quit()


func _open(path: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(path)


# --- Lancement d'une partie (29/11, « gel avant le chargement ») ---
# Avant, le clic figeait l'image plusieurs secondes avant l'écran de chargement : lecture de la scène
# de jeu et de tous ses scripts (~2 s), puis construction du monde dans la même image (décor composé
# ~3 s, Cœurs et arènes ~1 s). Maintenant l'écran de chargement apparaît en fondu dès le clic, la
# scène se lit sur un autre fil, et main.gd construit le monde en plusieurs images sous l'écran, qui
# passe ensuite à la préparation du monde (world_preload.gd) sans clignoter.
# Pas dans les tests sans fenêtre, ni avec le titre passé (robots) ; « -- --lancement-direct » revient
# à l'ancien enchaînement (mesures avant / après).

## Calque de l'écran de chargement pendant le lancement (null hors lancement).
var _launch: CanvasLayer = null
var _launch_screen: Control = null


## Vrai pendant un lancement, jusqu'à ce que la préparation du monde reprenne l'écran.
func launching() -> bool:
	return _launch_screen != null


func _launch_wanted() -> bool:
	return DisplayServer.get_name() != "headless" and not skip_title and not "--lancement-direct" in OS.get_cmdline_user_args()


func _open_game() -> void:
	if not _launch_wanted():
		_open(GAME_SCENE)
		return
	var tree := get_tree()
	# Passage au cycle suivant : la partie qui se termine s'arrête sous l'écran.
	if tree.current_scene != null and tree.current_scene.has_method("save_game"):
		tree.paused = true
	_launch = CanvasLayer.new()
	_launch.layer = 100
	_launch.process_mode = Node.PROCESS_MODE_ALWAYS
	_launch_screen = LoadingScreen.new()
	_launch_screen.modulate.a = 0.0
	_launch.add_child(_launch_screen)
	tree.root.add_child(_launch)
	var tw := _launch_screen.create_tween()
	tw.tween_property(_launch_screen, "modulate:a", 1.0, FADE_IN)
	var t0 := Time.get_ticks_msec()
	var packed: PackedScene = null
	if ResourceLoader.load_threaded_request(GAME_SCENE) == OK:
		var prog := []
		while ResourceLoader.load_threaded_get_status(GAME_SCENE, prog) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_launch_screen.progress = LOAD_SHARE * float(prog[0]) if not prog.is_empty() else 0.0
			await tree.process_frame
		packed = ResourceLoader.load_threaded_get(GAME_SCENE) as PackedScene
	_launch_screen.progress = LOAD_SHARE
	# L'écran est entièrement couvrant avant que la scène change.
	while tw.is_running():
		await tree.process_frame
	print("LANCEMENT : scène lue en %d ms" % (Time.get_ticks_msec() - t0))  # i18n: non
	tree.paused = false
	if packed != null:
		tree.change_scene_to_packed(packed)
	else:
		tree.change_scene_to_file(GAME_SCENE)


## Avancée de la construction du monde (main.gd, 0 à 1) sur l'écran du lancement.
func launch_progress(p: float) -> void:
	if _launch_screen != null:
		_launch_screen.progress = LOAD_SHARE + (LAUNCH_SHARE - LOAD_SHARE) * clampf(p, 0.0, 1.0)


## La préparation du monde reprend l'écran du lancement (null hors lancement).
func take_launch_screen(owner_node: Node) -> Control:
	if _launch_screen == null:
		return null
	var s := _launch_screen
	s.reparent(owner_node, false)
	s.progress = LAUNCH_SHARE
	_end_launch()
	return s


## Fin du lancement sans préparation du monde : l'écran s'efface sur le monde.
func launch_finished() -> void:
	if _launch_screen == null:
		_end_launch()
		return
	var s := _launch_screen
	s.blocking = false
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 0.0, 0.35)
	var layer := _launch
	tw.tween_callback(layer.queue_free)
	_launch = null
	_launch_screen = null


func _end_launch() -> void:
	if _launch != null:
		_launch.queue_free()
	_launch = null
	_launch_screen = null

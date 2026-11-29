## Banc du lancement d'une partie (29/11, « gel avant le chargement ») : depuis l'écran titre, clique
## « Nouvelle partie » (ou « Continuer ») puis mesure chaque image jusqu'à la fin de la préparation du
## monde, et quitte. Ce qui compte : la plus longue image figée et le délai avant que l'écran réagisse.
##   tools/godot.sh --xvfb -- --mesure-lancement                       # nouvelle partie
##   tools/godot.sh --xvfb -- --mesure-lancement=continuer             # reprise (il faut une sauvegarde)
##   tools/godot.sh --xvfb -- --mesure-lancement --lancement-direct    # l'ancien enchaînement
extends Node

const TIMEOUT_MSEC := 180000

var _t0 := 0
var _last := 0
var _frames: PackedInt32Array = []
var _first_change := -1


static func wanted() -> String:
	for a in OS.get_cmdline_user_args():
		if a == "--mesure-lancement":
			return "nouvelle"
		if a.begins_with("--mesure-lancement="):
			return a.get_slice("=", 1)
	return ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var mode := wanted()
	await get_tree().create_timer(2.0).timeout
	_t0 = Time.get_ticks_usec()
	_last = _t0
	if mode == "continuer":
		Flow.continue_game()
	else:
		Flow.new_game()


func _process(_delta: float) -> void:
	if _t0 == 0:
		return
	var now := Time.get_ticks_usec()
	_frames.append(int((now - _last) / 1000))
	_last = now
	# L'écran réagit : l'écran de chargement du lancement, ou celui de la préparation (ancien enchaînement).
	var m = get_tree().current_scene
	if _first_change < 0 and (Flow.launching() or (m != null and m.get("world_preload") != null)):
		_first_change = int((now - _t0) / 1000)
	var prep_done: bool = m != null and m.has_method("save_game") and not Flow.launching() and (m.world_preload == null or m.world_preload.done)
	if prep_done or (now - _t0) / 1000 > TIMEOUT_MSEC:
		var worst := 0
		var over := [0, 0, 0]
		for f in _frames:
			worst = maxi(worst, f)
			over[0] += 1 if f > 100 else 0
			over[1] += 1 if f > 250 else 0
			over[2] += 1 if f > 500 else 0
		print("LANCEMENT mesure : écran changé à %d ms, fin à %d ms, %d images, pire %d ms, >100 ms %d, >250 ms %d, >500 ms %d" % [  # i18n: non
			_first_change, (now - _t0) / 1000, _frames.size(), worst, over[0], over[1], over[2]])
		var big := PackedStringArray()
		for f in _frames:
			if f > 100:
				big.append(str(f))
		print("LANCEMENT images >100 ms : ", ", ".join(big))  # i18n: non
		_t0 = 0
		# « -- --capture » : l'image du monde une fois l'écran effacé (godot/autotest/lancement.png).
		if "--capture" in OS.get_cmdline_user_args():
			await get_tree().create_timer(1.5, true).timeout
			await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://autotest"))
			get_viewport().get_texture().get_image().save_png("res://autotest/lancement.png")
		get_tree().quit()

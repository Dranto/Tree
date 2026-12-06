extends Node
## Signalement des bugs : journal de la session (version, machine, état du jeu, erreurs groupées), repère des plantages et rapport à joindre (fichier ou presse-papiers), sans rien envoyer en ligne.
##
## Godot écrit déjà son journal dans user://logs/godot.log (les cinq dernières sessions sont gardées,
## debug/file_logging). Ce nœud y ajoute ce qui sert à reproduire un bug :
##   - au lancement, une ligne « machine » (version du jeu, système, processeur, carte graphique, écran,
##     langue, Steam) ; puis une ligne d'état quand la région, l'étage, le cycle ou le niveau change,
##     et toutes les cinq minutes (images par seconde, mémoire) ;
##   - un Logger (OS.add_logger) qui garde en mémoire les dernières lignes et groupe les erreurs
##     identiques (une erreur répétée à chaque image ne noie pas le reste) avec leur pile d'appels
##     (debug/settings/gdscript/always_track_call_stacks, aussi dans le jeu exporté) ;
##   - un repère de session ouvert (user://logs/session-ouverte) : s'il est encore là au lancement
##     suivant, la session précédente s'est arrêtée sans quitter (plantage, arrêt forcé) et son
##     journal entre en entier dans le rapport.
## Options › Jeu › « Signaler un problème » écrit user://rapport-de-bug.txt (tout, avec la sauvegarde
## et les options) et ouvre son dossier, ou copie un résumé court à coller dans un message.
## Rien n'est envoyé : le joueur choisit de joindre le fichier. Les chemins du dossier personnel sont
## remplacés par « ~ » (nom d'utilisateur du système).
##
## Textes du rapport : pour le développeur, en français, jamais traduits. # i18n: non (début)

const Demo = preload("res://scripts/demo.gd")

const REPORT_PATH := "user://rapport-de-bug.txt"
const LOG_DIR := "user://logs"
const SESSION_MARK := "user://logs/session-ouverte"
## Lignes gardées en mémoire (tout ce que Godot écrit dans le journal pendant la session).
const KEEP_LINES := 600
## Erreurs différentes gardées (les suivantes ne sont plus que comptées).
const KEEP_ERRORS := 40
## Ligne d'état même sans changement, toutes les … secondes.
const HEARTBEAT := 300.0
## Lignes du journal dans le résumé copié (le fichier les a toutes).
const SHORT_LINES := 60
## Lignes du journal de la session précédente quand elle s'est bien terminée.
const PREVIOUS_LINES := 200

## La session précédente s'est arrêtée sans quitter (plantage, arrêt forcé) : rapport conseillé.
var previous_crashed := false
## Journal de la session précédente (chemin user://, « » si aucun).
var previous_log := ""
var started_unix := 0.0

var _logger: Recorder = null
var _state := ""
var _since_beat := 0.0
var _poll := 0.0


## Reçoit tout ce que Godot écrit (print, push_error, erreurs de script, plantage du moteur). Appelé
## depuis n'importe quel fil : tout passe par le verrou, et rien ici n'écrit soi-même dans le journal.
class Recorder extends Logger:
	var lines: Array[String] = []
	## clé (fichier:ligne + message) → {text, count, first, stack}
	var errors := {}
	var error_order: Array[String] = []
	var error_total := 0
	var dropped := 0
	var _lock := Mutex.new()

	func _log_message(message: String, error: bool) -> void:
		_lock.lock()
		for line in message.strip_edges(false, true).split("\n"):
			_push(("! " if error else "") + line)
		_lock.unlock()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		var kind: String = ["ERREUR", "AVERTISSEMENT", "ERREUR DE SCRIPT", "ERREUR DE SHADER"][clampi(error_type, 0, 3)]
		var what := rationale if rationale != "" else code
		var where := "%s:%d (%s)" % [file, line, function]
		var stack := ""
		for bt in script_backtraces:
			if bt != null and not bt.is_empty():
				stack += bt.format(2, 2)
		var key := where + " " + what
		_lock.lock()
		error_total += 1
		_push("%s : %s @ %s" % [kind, what, where])
		if errors.has(key):
			errors[key].count += 1
		elif errors.size() < KEEP_ERRORS:
			errors[key] = {"text": "%s : %s\n  @ %s" % [kind, what, where], "count": 1,
				"first": Time.get_time_string_from_system(), "stack": stack.strip_edges(false, true)}
			error_order.append(key)
		else:
			dropped += 1
		_lock.unlock()

	func _push(line: String) -> void:
		lines.append(line)
		if lines.size() > KEEP_LINES:
			lines = lines.slice(lines.size() - KEEP_LINES)

	func snapshot() -> Dictionary:
		_lock.lock()
		var out := {"lines": lines.duplicate(), "errors": error_order.map(func(k): return errors[k].duplicate()),
			"total": error_total, "dropped": dropped}
		_lock.unlock()
		return out


func _init() -> void:
	# Dès la création (deuxième autoload) : les erreurs des autres autoloads sont aussi gardées.
	started_unix = Time.get_unix_time_from_system()
	_logger = Recorder.new()
	OS.add_logger(_logger)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	previous_crashed = FileAccess.file_exists(SESSION_MARK)
	previous_log = _find_previous_log()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LOG_DIR))
	var f := FileAccess.open(SESSION_MARK, FileAccess.WRITE)
	if f != null:
		f.store_string(Time.get_datetime_string_from_system())
		f.close()
	print("[signalement] machine : " + machine_line())
	if previous_crashed:
		print("[signalement] la session précédente s'est arrêtée sans quitter (journal : %s)" % previous_log.get_file())
	_watch_game.call_deferred()


## Ligne d'état aussi à chaque cycle, étage ou niveau (Game est créé après ce nœud).
func _watch_game() -> void:
	Game.cycle_started.connect(func(_c): _note_state(true))
	Game.etage_entered.connect(func(_e): _note_state(true))
	Game.leveled_up.connect(func(_l): _note_state(true))


func _exit_tree() -> void:
	# Fin normale (quitter, fermer la fenêtre) : la session n'a pas planté.
	if FileAccess.file_exists(SESSION_MARK):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION_MARK))
	if _logger != null:
		OS.remove_logger(_logger)


func _process(delta: float) -> void:
	_since_beat += delta
	_poll += delta
	if _poll < 3.0:
		return
	_poll = 0.0
	_note_state(_since_beat >= HEARTBEAT)


## Écrit la ligne d'état si elle a changé (ou « force »). Les images par seconde et la mémoire ne
## comptent pas comme un changement.
func _note_state(force := false) -> void:
	var s := state_line()
	if s == _state and not force:
		return
	_state = s
	_since_beat = 0.0
	print("[signalement] état : %s · %d img/s · %s" % [s, Engine.get_frames_per_second(), String.humanize_size(OS.get_static_memory_usage())])


## Où en est la partie, en une ligne : scène, région, étage, cycle, niveau, temps de jeu.
func state_line() -> String:
	var scene := get_tree().current_scene if is_inside_tree() else null
	var parts: Array[String] = []
	parts.append("scène " + (scene.scene_file_path.get_file().get_basename() if scene != null and scene.scene_file_path != "" else "?"))
	if scene != null and scene.has_method("region_at") and scene.get("player") is Node2D:
		parts.append("région " + str(scene.region_at(scene.player.position)))
		parts.append("position (%d, %d)" % [int(scene.player.position.x), int(scene.player.position.y)])
		parts.append("temps %d min" % int(float(scene.get("elapsed")) / 60.0))
	parts.append("étage %d" % Game.etage)
	parts.append("cycle %d" % Game.cycle)
	parts.append("niveau %d" % Game.level)
	parts.append("difficulté " + str(Settings.difficulty))
	return ", ".join(parts)


## Version du jeu et machine, en une ligne.
func machine_line() -> String:
	var v := Engine.get_version_info()
	var screen := DisplayServer.screen_get_size() if DisplayServer.get_name() != "headless" else Vector2i.ZERO
	var mem: Dictionary = OS.get_memory_info()
	var hz := DisplayServer.screen_get_refresh_rate() if DisplayServer.get_name() != "headless" else -1.0
	var parts: Array[String] = [
		"Arborescence %s%s%s" % [ProjectSettings.get_setting("application/config/version", "?"),
			" démo" if Demo.active() else "", "" if OS.has_feature("template") else " (développement)"],
		"Godot %s" % v.get("string", "?"),
		"%s %s" % [OS.get_name(), OS.get_version()],
		"processeur %s (%d fils)" % [OS.get_processor_name(), OS.get_processor_count()],
		"mémoire %s" % String.humanize_size(int(mem.get("physical", 0))),
		"carte %s %s (%s)" % [RenderingServer.get_video_adapter_vendor(), RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()],
		"écran %dx%d%s, fenêtre %s" % [screen.x, screen.y, " à %d Hz" % roundi(hz) if hz > 0.0 else "", "plein écran" if Settings.fullscreen else "fenêtrée"],
		"langue %s (système %s)" % [TranslationServer.get_locale(), OS.get_locale()],
		"Steam %s" % ("connecté" if SteamBridge.active() else "absent"),
	]
	return " · ".join(parts)


## Rapport complet (fichier) ou court (presse-papiers, à coller dans un message).
func build_report(full := true) -> String:
	var snap: Dictionary = _logger.snapshot() if _logger != null else {"lines": [], "errors": [], "total": 0, "dropped": 0}
	var out := PackedStringArray()
	out.append("=== Rapport de bug d'Arborescence ===")
	out.append("Écrit le %s, session ouverte depuis %d min." % [Time.get_datetime_string_from_system(), int((Time.get_unix_time_from_system() - started_unix) / 60.0)])
	out.append("Décris en quelques mots ce qui s'est passé, puis joins ce fichier à ton message.")
	out.append("")
	out.append(machine_line())
	out.append("État : " + state_line())
	if previous_crashed:
		out.append("La session précédente s'est arrêtée sans quitter (plantage ou arrêt forcé).")
	var save: Dictionary = SaveGame.peek()
	out.append("Sauvegarde : " + (JSON.stringify(save) if not save.is_empty() else "aucune"))
	out.append("")
	var errs: Array = snap.errors
	out.append("--- Erreurs de la session : %d (%d différentes%s) ---" % [snap.total, errs.size(), ", %d autres non gardées" % snap.dropped if snap.dropped > 0 else ""])
	for e in errs:
		out.append("[x%d, dès %s] %s" % [e.count, e.first, e.text])
		if full and e.stack != "":
			out.append(e.stack)
	out.append("")
	var lines: Array = snap.lines
	if not full:
		lines = lines.slice(maxi(0, lines.size() - SHORT_LINES))
	out.append("--- Journal de la session (%d dernières lignes) ---" % lines.size())
	out.append("\n".join(PackedStringArray(lines)))
	if full:
		if previous_log != "":
			var prev := FileAccess.get_file_as_string(previous_log).split("\n")
			if not previous_crashed:
				prev = prev.slice(maxi(0, prev.size() - PREVIOUS_LINES))
			out.append("")
			out.append("--- Session précédente (%s, %s) ---" % [previous_log.get_file(), "arrêtée sans quitter" if previous_crashed else "fin normale"])
			out.append("\n".join(prev))
		for extra in [[Settings.PATH, "Options"], [SaveGame.DEFAULT_PATH, "Sauvegarde complète"]]:
			if FileAccess.file_exists(extra[0]):
				out.append("")
				out.append("--- %s (%s) ---" % [extra[1], extra[0]])
				out.append(FileAccess.get_file_as_string(extra[0]))
	return scrub("\n".join(out))


## Écrit le rapport complet dans user://rapport-de-bug.txt ; renvoie son chemin sur le disque (« » si échec).
func write_report() -> String:
	var f := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("rapport de bug : écriture impossible (%s)" % error_string(FileAccess.get_open_error()))
		return ""
	f.store_string(build_report(true))
	f.close()
	return ProjectSettings.globalize_path(REPORT_PATH)


## Écrit le rapport et ouvre son dossier, le fichier choisi. Renvoie le chemin montré au joueur.
func open_report() -> String:
	var path := write_report()
	if path != "" and DisplayServer.get_name() != "headless":
		if OS.shell_show_in_file_manager(path) != OK:
			OS.shell_open(path.get_base_dir())
	return scrub(path)


## Copie le résumé court dans le presse-papiers.
func copy_report() -> void:
	DisplayServer.clipboard_set(build_report(false))


## Remplace le dossier personnel (qui contient le nom d'utilisateur du système) par « ~ ».
static func scrub(text: String) -> String:
	for key in ["USERPROFILE", "HOME"]:
		var home := OS.get_environment(key)
		if home.length() > 3:
			text = text.replace(home, "~").replace(home.replace("\\", "/"), "~")
	return text


## Journal le plus récent d'une session passée (Godot renomme godot.log au lancement suivant).
func _find_previous_log() -> String:
	var best := ""
	var best_time := 0
	var current: String = ProjectSettings.get_setting("debug/file_logging/log_path", "user://logs/godot.log")
	for name in DirAccess.get_files_at(LOG_DIR):
		var p := LOG_DIR.path_join(name)
		if not name.ends_with(".log") or p == current:
			continue
		var t := FileAccess.get_modified_time(p)
		if t > best_time:
			best_time = t
			best = p
	return best

# i18n: non (fin)

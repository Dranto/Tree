## Test du signalement des bugs (scripts/signalement.gd) : erreurs groupées, journal gardé en mémoire, repère des plantages, rapport complet et court, chemins personnels masqués.
## Lancer : tools/godot.sh --headless -s res://tests/signalement_test.gd
extends SceneTree

# Le script de l'autoload, pas un preload : compilé avant les autoloads, il ne trouverait pas Game.
var SignalementScript: GDScript
var failures := 0


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  ÉCHEC ", what)


func _initialize() -> void:
	# Une image d'abord : les autoloads sont prêts, et les nœuds ajoutés reçoivent _ready.
	await process_frame
	var s = root.get_node_or_null("Signalement")
	check(s != null, "autoload Signalement présent")
	SignalementScript = s.get_script()

	# Erreurs groupées : la même erreur répétée ne compte qu'une entrée, avec son nombre.
	var rec = SignalementScript.Recorder.new()
	var none: Array[ScriptBacktrace] = []
	for i in 3:
		rec._log_error("tick", "res://scripts/x.gd", 12, "", "valeur nulle", false, Logger.ERROR_TYPE_SCRIPT, none)
	rec._log_error("tick", "res://scripts/y.gd", 4, "cond", "", false, Logger.ERROR_TYPE_WARNING, none)
	rec._log_message("bonjour\nmonde\n", false)
	var snap: Dictionary = rec.snapshot()
	check(snap.total == 4, "quatre erreurs comptées")
	check(snap.errors.size() == 2, "deux erreurs différentes gardées")
	check(snap.errors[0].count == 3, "l'erreur répétée compte trois fois")
	check(snap.errors[0].text.contains("ERREUR DE SCRIPT") and snap.errors[0].text.contains("x.gd:12"), "type et lieu de l'erreur")
	check(snap.errors[1].text.contains("AVERTISSEMENT : cond"), "sans explication, le code de la condition")
	check(snap.lines.has("bonjour") and snap.lines.has("monde"), "messages gardés ligne à ligne")
	for i in SignalementScript.KEEP_LINES + 50:
		rec._log_message("ligne %d" % i, false)
	check(rec.snapshot().lines.size() == SignalementScript.KEEP_LINES, "journal en mémoire borné")
	for i in SignalementScript.KEEP_ERRORS + 5:
		rec._log_error("f", "res://z.gd", i, "", "e%d" % i, false, Logger.ERROR_TYPE_ERROR, none)
	snap = rec.snapshot()
	check(snap.errors.size() == SignalementScript.KEEP_ERRORS and snap.dropped == 7, "erreurs différentes bornées, les autres comptées")

	# Le vrai journal de la session passe par l'autoload.
	print("repère du test signalement")
	var full: String = s.build_report(true)
	var short: String = s.build_report(false)
	check(full.contains("=== Rapport de bug d'Arborescence ===") and full.contains("Arborescence " + str(ProjectSettings.get_setting("application/config/version"))), "en-tête et version")
	check(full.contains("État : scène"), "ligne d'état")
	check(full.contains("repère du test signalement"), "le rapport reprend le journal de la session")
	check(short.length() <= full.length(), "le résumé n'est pas plus long que le rapport")
	check(not short.contains("--- Options"), "le résumé n'a ni options ni sauvegarde")

	var path: String = s.write_report()
	check(path != "" and FileAccess.file_exists(SignalementScript.REPORT_PATH), "rapport écrit dans user://")

	var home := OS.get_environment("HOME")
	if home.length() > 3:
		check(SignalementScript.scrub("journal " + home + "/x.log") == "journal ~/x.log", "dossier personnel remplacé par ~")

	# Repère de session : présent au lancement = la session précédente n'a pas quitté proprement.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SignalementScript.SESSION_MARK))
	var a = SignalementScript.new()
	root.add_child(a)
	check(not a.previous_crashed, "sans repère, pas de plantage")
	check(FileAccess.file_exists(SignalementScript.SESSION_MARK), "le repère est posé au lancement")
	root.remove_child(a)
	a.free()
	check(not FileAccess.file_exists(SignalementScript.SESSION_MARK), "et retiré à la fin normale")
	var f := FileAccess.open(SignalementScript.SESSION_MARK, FileAccess.WRITE)
	f.store_string("x")
	f.close()
	var b = SignalementScript.new()
	root.add_child(b)
	check(b.previous_crashed, "repère resté : la session précédente s'est arrêtée sans quitter")
	check(b.build_report(true).contains("arrêtée sans quitter"), "le rapport le dit")
	root.remove_child(b)
	b.free()

	print("RÉSULTAT ", "ok" if failures == 0 else "%d échec(s)" % failures)
	quit(1 if failures > 0 else 0)

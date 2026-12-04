## Test du temps de jeu affiché (chantier J des finitions) : format court « 12 h 34 » / « 12h 34 » / « 34 min »,
## en français et en anglais ; l'écran titre, la pause et la fin l'écrivent avec Loc.play_time.
## Lancer : tools/godot.sh --headless -s res://tests/play_time_test.gd
extends SceneTree

var failures := 0


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  ÉCHEC ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Loc.apply("fr")
	check(Loc.play_time(0.0) == "0 min", "zéro : « 0 min » (« %s »)" % Loc.play_time(0.0))
	check(Loc.play_time(34.0 * 60.0 + 59.0) == "34 min", "34 min")
	check(Loc.play_time(3600.0) == "1 h 00", "une heure pile : « 1 h 00 » (« %s »)" % Loc.play_time(3600.0))
	check(Loc.play_time(12.0 * 3600.0 + 34.0 * 60.0 + 10.0) == "12 h 34", "12 h 34")
	check(Loc.play_time(-5.0) == "0 min", "négatif ramené à zéro")
	Loc.apply("en")
	check(Loc.play_time(12.0 * 3600.0 + 34.0 * 60.0) == "12h 34", "anglais : « 12h 34 » (« %s »)" % Loc.play_time(12.0 * 3600.0 + 34.0 * 60.0))
	check(Loc.play_time(5.0 * 60.0) == "5 min", "anglais : 5 min")
	Loc.apply("fr")
	print("RÉSULTAT : %s" % ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)

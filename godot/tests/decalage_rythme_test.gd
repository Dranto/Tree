## Décalage du rythme (réglage Settings.rhythm_offset) : la fenêtre de l'esquive en mesure et les
## pulsations se décalent, `beats` (donc les attaques du boss) ne bouge pas ; le réglage est borné et
## sauvegardé ; l'essai de l'onglet Son calcule l'écart moyen des appuis.
## Lancer : tools/godot.sh --headless --fixed-fps 60 -s res://tests/decalage_rythme_test.gd
## Ne lit ni n'écrit la sauvegarde de partie.
extends SceneTree

const BeatPulse = preload("res://scripts/beat_pulse.gd")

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
	var settings = root.get_node("Settings")
	settings.set_rhythm_offset(999)
	check(settings.rhythm_offset == 300, "borné à +300 ms")
	settings.set_rhythm_offset(-999)
	check(settings.rhythm_offset == -300, "borné à −300 ms")
	settings.set_rhythm_offset(0)
	# Un temps tout juste passé de 40 ms, à 120 BPM (temps = 0,5 s).
	BeatPulse.beat_len = 0.5
	BeatPulse.beats = 10.0 + 0.04 / 0.5
	BeatPulse._frame = Engine.get_process_frames()
	check(absf(BeatPulse.beat_offset() - 0.04) < 0.001, "sans décalage : 40 ms après le temps")
	settings.set_rhythm_offset(40)
	check(BeatPulse.beat_offset() < 0.001, "décalage +40 ms : l'appui se cale sur le temps ressenti")
	check(BeatPulse.beats == 10.0 + 0.04 / 0.5, "`beats` (attaques du boss) ne bouge pas")
	settings.set_rhythm_offset(-40)
	check(absf(BeatPulse.beat_offset() - 0.08) < 0.001, "décalage −40 ms : l'écart grandit")
	settings.set_rhythm_offset(0)
	# Essai de l'onglet Son.
	var panel = load("res://scripts/options_panel.gd").new()
	panel.rhythm_t0 = 100.0
	panel.rhythm_info = Label.new()
	panel.rhythm_apply_btn = Button.new()
	check(panel.rhythm_average() == INF, "sans appui : pas de moyenne")
	panel.rhythm_press(100.0 + 0.6 * 3 + 0.050)
	panel.rhythm_press(100.0 + 0.6 * 4 + 0.030)
	panel.rhythm_press(100.0 + 0.6 * 5 + 0.040)
	check(absf(panel.rhythm_average() - 40.0) < 0.5, "moyenne des écarts : +40 ms (%.1f)" % panel.rhythm_average())
	check(not panel.rhythm_apply_btn.disabled, "« Caler » possible après 3 appuis")
	panel.rhythm_press(100.0 + 0.6 * 6 + 0.300 - 0.0001 + 0.0)
	panel.free()
	print("décalage du rythme : %s" % ("OK" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)

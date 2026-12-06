## Sonde de latence du banc (« -- --bench-latence ») : appuis simulés depuis un autre fil, temps jusqu'à l'image qui les montre dessinée.
class_name LatenceSonde
extends Node

## Un appui simulé toutes les 80 à 220 ms, à un moment quelconque de l'image, comme une vraie main.
const PAUSE_MIN_US := 80000
const PAUSE_MAX_US := 220000
const ACTION := &"sonde_latence"

var actif := false
var _fil: Thread
var _fin := false
var _verrou := Mutex.new()
var _depart := {}   # numéro de l'appui → instant de l'appui (µs)
var _vus: Array = []   # numéros reçus par le jeu pendant cette image
var _mesures := PackedFloat64Array()


func _ready() -> void:
	process_priority = -1000
	_fil = Thread.new()
	_fil.start(_boucle)


func _exit_tree() -> void:
	_fin = true
	if _fil != null and _fil.is_started():
		_fil.wait_to_finish()


func _boucle() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var n := 0
	while not _fin:
		OS.delay_usec(rng.randi_range(PAUSE_MIN_US, PAUSE_MAX_US))
		if not actif:
			continue
		n += 1
		var ev := InputEventAction.new()
		ev.action = ACTION
		ev.pressed = true
		ev.event_index = n
		_verrou.lock()
		_depart[n] = Time.get_ticks_usec()
		_verrou.unlock()
		Input.parse_input_event(ev)


func _input(event: InputEvent) -> void:
	if event is InputEventAction and event.action == ACTION:
		_vus.append(event.event_index)
		get_viewport().set_input_as_handled()


## Début de l'image suivante : l'image où l'appui a été lu est déjà confiée au rendu. La file du fil
## de rendu étant dans l'ordre, ce rappel s'exécute quand cette image est dessinée et présentée
## (aussitôt en rendu sur le fil principal).
func _process(_delta: float) -> void:
	if _vus.is_empty():
		return
	var ids := _vus.duplicate()
	_vus.clear()
	RenderingServer.call_on_render_thread(_dessinee.bind(ids))


func _dessinee(ids: Array) -> void:
	var now := Time.get_ticks_usec()
	_verrou.lock()
	for id in ids:
		if _depart.has(id):
			_mesures.append((now - _depart[id]) / 1000.0)
			_depart.erase(id)
	_verrou.unlock()


func rapport() -> String:
	_verrou.lock()
	var m := _mesures.duplicate()
	_verrou.unlock()
	if m.is_empty():
		return "BENCHMARK latence : aucune mesure"  # i18n: non
	m.sort()
	var total := 0.0
	for v in m:
		total += v
	return "BENCHMARK latence appui → image dessinée : moyenne %.1f ms, médiane %.1f ms, 95e centile %.1f ms (%d appuis)" % [total / m.size(), m[m.size() / 2], m[mini(m.size() - 1, int(m.size() * 0.95))], m.size()]  # i18n: non

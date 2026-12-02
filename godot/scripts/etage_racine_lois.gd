## Lois des étages mêlées au fond pendant le combat de la Racine de la Flétrissure (jalon 15 V4) : nuit, murs, marée, une par phase.
##
## Le fond n'a pas de loi propre (data/etages.json › 4) : la Racine reprend celles des trois étages
## qu'elle a nourris, une par phase, puis les trois ensemble (vraie_forme_racine.gd › fond_law_for) :
## phase 2 la nuit de l'humus, phase 3 les murs des galeries, phase 4 la marée de la nappe, phase 5
## les trois, plus douces. Tout est retiré quand le combat se termine (clear).
extends Node

var boss
## Lois posées (noms : nuit, murs, maree).
var on: Array = []


func set_phase(n: int) -> void:
	var want: Array = boss.fond_law_for(n) if boss != null else []
	for law in on.duplicate():
		if not (law in want):
			_off(law)
	for law in want:
		if not (law in on):
			_on(law, n)


func clear() -> void:
	for law in on.duplicate():
		_off(law)


func _on(law: String, _n: int) -> void:
	on.append(law)


func _off(law: String) -> void:
	on.erase(law)

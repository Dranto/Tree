## Sorte de trouvaille factice pour tests/curiosite_test.gd : se résout quand le héros reste à moins de 60 px pendant « tenir » secondes, et compte ses appels.
extends Curiosite

var setups := 0
var ticks := 0
var solved_calls := 0
var restored := 0
var held := 0.0


func setup() -> void:
	setups += 1


func tick(delta: float, dist: float) -> void:
	ticks += 1
	held = held + delta if dist < 60.0 else 0.0
	if held >= float(data.get("tenir", 0.5)):
		solve()


func on_solved() -> void:
	solved_calls += 1


func restore() -> void:
	restored += 1

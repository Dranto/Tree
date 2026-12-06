## Silure de nappe (étage III, la nappe ; F-F « un Flétri par étage ») : né de la loi de la marée (etage_maree.gd,
## classe Maree). Dans l'eau (« nage »), il file vite (« swim_speed ») sans quitter l'eau, à peine visible :
## une nageoire et un sillage ; les coups directs passent au-dessus de lui (« Sous l'eau ») et il ne blesse
## pas au contact. À portée (« range »), il se cabre (« windup » : couloir au sol) et bondit (« charge » :
## « charge_speed », « charge_dist », « charge_damage ») ; retombé dans l'eau, il reste un moment à la
## surface (« recover »), à découvert, puis replonge. Retombé au sec, ou laissé au sec quand la marée
## descend, il s'échoue (« echoue ») : il se tord sur le flanc, rampe lentement vers l'eau la plus proche
## (« flop_speed ») et prend plus de coups (« stranded_mult ») ; la marée revenue, il replonge.
## Hors de la loi de la marée (tests, surface), il ne fait que nager à découvert et bondir.
extends EnemyBehavior

## Rampe vers l'eau : il cherche l'eau dans ces directions autour de lui, jusqu'à SEEK px.
const SEEK := 260.0
## Un « Sous l'eau » au plus toutes les DODGE_TEXT secondes.
const DODGE_TEXT := 0.8


func step(e, delta: float, dir: Vector2, dist: float, slow: float) -> void:
	var data: Dictionary = e.data
	e.cd -= delta
	var wet := in_water(e.position)
	match e.state:
		"windup":
			e.state_t -= delta
			if e.state_t <= 0.0:
				e.state = "charge"
				e.travelled = 0.0
		"charge":
			var step_len: float = float(data["charge_speed"]) * delta
			var before: Vector2 = e.position
			e.position += e.attack_dir * step_len
			e.travelled += step_len
			if e.travelled >= float(data["charge_dist"]) or before == e.position:
				e.cd = float(data["cooldown"]) * e.cd_mult
				if wet or not law_on():
					e.state = "recover"
					e.state_t = float(data["recover"])
					Maree.ripple(e.position, 1.2)
				else:
					_strand(e)
		"recover":
			e.state_t -= delta
			if not wet and law_on():
				_strand(e)
			elif e.state_t <= 0.0:
				e.state = ""
		"echoue":
			if wet:
				e.state = ""
				Maree.ripple(e.position, 1.0)
				return
			var to_water := _toward_water(e)
			if to_water != Vector2.ZERO:
				e.position += to_water * float(data["flop_speed"]) * delta
		_:
			if law_on() and not wet:
				_strand(e)
				return
			if e.cd <= 0.0 and dist < float(data["range"]):
				e.state = "windup"
				e.state_t = float(data["windup"])
				e.attack_dir = dir
				return
			var next: Vector2 = e.position + dir * float(data["swim_speed"]) * delta
			if law_on() and not in_water(next):
				# Il ne quitte pas l'eau en nageant : il longe la berge (l'une des deux directions de travers).
				next = e.position
				for side: float in [1.0, -1.0]:
					var q: Vector2 = e.position + (dir + dir.orthogonal() * side * 1.5).normalized() * float(data["swim_speed"]) * delta
					if in_water(q):
						next = q
						break
			e.position = next


static func law_on() -> bool:
	return Maree.law() != null


static func in_water(pos: Vector2) -> bool:
	return Maree.flooded(pos)


static func _strand(e) -> void:
	e.state = "echoue"
	e.state_t = 0.0
	if e.main.get("fx") != null:
		e.main.fx.ring(e.position, e.radius, e.radius * 2.5, 0.3, Color(Art.etc("nappe", "eau_reflet"), 0.7), 2.0)


## Direction de l'eau la plus proche (douze directions, jusqu'à SEEK px), zéro s'il n'y en a pas.
static func _toward_water(e) -> Vector2:
	for r: float in [40.0, 90.0, 160.0, SEEK]:
		for i in 12:
			var d := Vector2.from_angle(i * TAU / 12.0)
			if in_water(e.position + d * r):
				return d
	return Vector2.ZERO


## Nage sous l'eau : à peine visible, hors d'atteinte des coups directs.
static func submerged(e) -> bool:
	return law_on() and e.state == "" and in_water(e.position)


func dodge(e) -> bool:
	if not submerged(e):
		return false
	var now: float = e.t
	if now - float(e.get_meta("esquive", -10.0)) > DODGE_TEXT and e.main.get("fx") != null:
		e.set_meta("esquive", now)
		e.main.fx.text(e.position + Vector2(0, -e.radius * 2.0), Loc.t("Sous l'eau"), Art.etc("nappe", "eau_reflet"), 14, 0.6)
		Maree.ripple(e.position, 0.6)
	return true


func harmless(e) -> bool:
	return submerged(e)


func hidden(e) -> bool:
	return submerged(e)


## Échoué : il prend plus de coups.
func damage_mult(e) -> float:
	return float(e.data.get("stranded_mult", 1.6)) if e.state == "echoue" else 1.0


func draw_attack(e, k: float, _hit: float) -> void:
	var ln := float(e.data["charge_dist"])
	if e.state == "windup":
		Art.telegraph(e.gc, {"type": "ligne", "de": Vector2.ZERO, "a": e.attack_dir * ln, "largeur": e.radius * 2.0}, k, -1.0, e.t)
	elif e.state == "charge":
		var from: Vector2 = -e.attack_dir * e.travelled
		Art.telegraph(e.gc, {"type": "ligne", "de": from, "a": from + e.attack_dir * ln, "largeur": e.radius * 2.0}, 1.0, e.travelled / ln, e.t)


## Sous l'eau : une nageoire et un sillage (« swim ») ; échoué : état « echoue » (cuit en boucle).
func pose(e, o: Dictionary) -> void:
	if submerged(e):
		o["swim"] = 1.0
		o["live"] = true

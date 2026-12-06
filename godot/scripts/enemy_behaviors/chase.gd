## Flétri ordinaire : marche droit sur le joueur et frappe au contact (comportement par défaut).
## Avec « quake » dans sa sorte (le Menhir flétri) : toutes les « cooldown » secondes, à portée
## (« range »), il s'arrête et annonce un grand cercle (« quake_windup »), puis frappe le sol en rafale :
## « pulses » anneaux qui s'élargissent jusqu'à « quake_radius », un tous les « pulse_gap » secondes
## (« quake_damage » à qui s'y trouve), avant de repartir (« quake_recover »). Une esquive bien placée passe
## entre deux anneaux.
extends EnemyBehavior


func step(e, delta: float, dir: Vector2, dist: float, slow: float) -> void:
	var data: Dictionary = e.data
	if not data.has("quake"):
		e.position += dir * e.speed * slow * delta
		return
	e.cd -= delta
	match e.state:
		"windup":
			e.state_t -= delta
			if e.state_t <= 0.0:
				e.state = "quake"
				e.travelled = 0.0   # nombre d'anneaux déjà frappés
				e.state_t = 0.0
		"quake":
			e.state_t -= delta
			if e.state_t <= 0.0:
				_pulse(e, int(e.travelled))
				e.travelled += 1.0
				e.state_t = float(data["pulse_gap"])
				if int(e.travelled) >= int(data["pulses"]):
					e.state = "recover"
					e.state_t = float(data["quake_recover"])
					e.cd = float(data["cooldown"]) * e.cd_mult
		"recover":
			e.state_t -= delta
			if e.state_t <= 0.0:
				e.state = ""
		_:
			if e.cd <= 0.0 and dist < float(data["range"]):
				e.state = "windup"
				e.state_t = float(data["quake_windup"])
				e.attack_dir = dir
				return
			e.position += dir * e.speed * slow * delta


func _pulse(e, i: int) -> void:
	var data: Dictionary = e.data
	var n := int(data["pulses"])
	var r := float(data["quake_radius"]) * float(i + 1) / n
	var p = e.main.player
	var d: float = p.position.distance_to(e.position)
	if absf(d - r) < float(data.get("band", 34.0)) + p.radius * 0.5:
		p.take_hit(float(data["quake_damage"]) * e.damage_scale, e)
	if e.main.get("fx") != null:
		e.main.fx.ring(e.position, r * 0.8, r, 0.3, Color(Art.ec("vent", "clair"), 0.8), 4.0)
		e.main.fx.shake(1.5 + i)


func draw_attack(e, k: float, _hit: float) -> void:
	if not e.data.has("quake"):
		return
	var r := float(e.data["quake_radius"])
	if e.state == "windup":
		Art.telegraph(e.gc, {"type": "cercle", "centre": Vector2.ZERO, "rayon": r}, k, -1.0, e.t)
	elif e.state == "quake":
		Art.telegraph(e.gc, {"type": "cercle", "centre": Vector2.ZERO, "rayon": r}, 1.0, e.travelled / float(e.data["pulses"]), e.t)

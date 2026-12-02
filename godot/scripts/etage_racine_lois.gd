## Lois des étages mêlées au fond pendant le combat de la Racine de la Flétrissure (jalon 15 V4) : nuit, murs, marée, une par phase.
##
## Le fond n'a pas de loi propre (data/etages.json › 4) : la Racine reprend celles des trois étages
## qu'elle a nourris, une par phase, puis les trois ensemble (vraie_forme_racine.gd › fond_law_for) :
## phase 2 la nuit de l'humus, phase 3 les murs des galeries, phase 4 la marée de la nappe, phase 5
## les trois, plus douces. Tout est retiré quand le combat se termine (clear).
##   - nuit : la passe de l'humus (Nuit, etage_nuit.gd) ; l'œil-cœur de la Racine éclaire autour du
##     pivot (plus fort pendant ses annonces), le rayon du balayage éclaire où il passe ; en phase 5,
##     une lueur de braise adoucit le noir de toute la chambre ;
##   - murs : comme les portes des galeries (etage_murs.gd), des haies de racines partent du mur de
##     l'arène vers le pivot, sans jamais l'atteindre, et changent toutes les deux mesures de son
##     morceau ; elles frémissent deux temps avant, poussent en un demi-temps, repoussent le héros sans
##     le blesser. Trois haies levées sur six en phase 3, deux en phase 5 ;
##   - maree : la loi de la nappe (Maree, etage_maree.gd) montée sur la carte du fond le temps de la
##     phase : l'eau monte et descend sur la musique, îlots et racines affleurent, l'eau ralentit tout
##     le monde (réglages : etages.json › "4" › maree).
extends Node

const MAREE_PATH := "res://scripts/etage_maree.gd"

const NuitRef = preload("res://scripts/etage_nuit.gd")
const RacineArt = preload("res://scripts/boss_art/racine_fletrissure.gd")

## Lumière de l'œil (rayon, intensité au repos, pendant une annonce) ; lueur douce de la phase 5.
const EYE_LIGHT := [300.0, 0.55, 0.95]
const SOFT_LIGHT := [0.85, 0.3]
## Haies de racines : places (angles), levées par phase, temps entre deux changements, annonce (temps),
## pousse (temps), bout intérieur (part du rayon de l'arène), demi-épaisseur (px), graine.
const WALLS := {"places": 6, "up": {3: 3, 5: 2}, "every": 8.0, "warn": 2.0, "grow": 0.5, "inner": 0.42, "half": 26.0, "seed": 4471}

var boss
## Lois posées (noms : nuit, murs, maree).
var on: Array = []
## Nuit posée par le combat (null : aucune, ou celle de l'étage).
var nuit: Node = null
var _beam_t := 0.0
## Haies : levées (bool par place), celles de la prochaine mesure, pousse (0 → 1 par place), mesure en
## cours (-1 : pas encore), dessin.
var walls_up: Array = []
var walls_next: Array = []
var walls_k: PackedFloat32Array = PackedFloat32Array()
var walls_at := -1
var walls_node: Node2D = null
var walls_phase := 0
## Marée montée par le combat (null : aucune).
var maree: Node = null


func set_phase(n: int) -> void:
	walls_phase = n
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


func _on(law: String, n: int) -> void:
	on.append(law)
	match law:
		"maree":
			var map = boss.main.etage_map
			if ResourceLoader.exists(MAREE_PATH) and map != null:
				maree = load(MAREE_PATH).new(map)
				map.add_child(maree)
		"murs":
			_walls_on(n)
		"nuit":
			if not NuitRef.active():
				nuit = NuitRef.new()
				nuit.main = boss.main
				boss.main.add_child(nuit)


func _off(law: String) -> void:
	on.erase(law)
	match law:
		"maree":
			if maree != null and is_instance_valid(maree):
				maree.queue_free()
			maree = null
		"murs":
			if walls_node != null and is_instance_valid(walls_node):
				walls_node.queue_free()
			walls_node = null
			walls_up = []
			walls_k = PackedFloat32Array()
		"nuit":
			if nuit != null and is_instance_valid(nuit):
				nuit.queue_free()
			nuit = null


# --- Murs ---

func _walls_on(n: int) -> void:
	walls_phase = n
	var places: int = WALLS["places"]
	walls_up = []
	walls_next = []
	walls_k = PackedFloat32Array()
	for i in places:
		walls_up.append(false)
		walls_next.append(false)
		walls_k.append(0.0)
	walls_at = -1
	walls_node = Walls.new()
	walls_node.lois = self
	var host: Node = boss.arena.props if boss.arena.get("props") != null else boss.arena
	host.add_child(walls_node)


## Haies levées à la mesure m (tirées, reproductibles).
func walls_state(m: int) -> Array:
	var places: int = WALLS["places"]
	var up: int = WALLS["up"][5] if walls_phase >= 5 else WALLS["up"][3]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WALLS["seed"]) + m * 7919
	var idx: Array = range(places)
	for i in range(places - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = idx[i]
		idx[i] = idx[j]
		idx[j] = tmp
	var out: Array = []
	for i in places:
		out.append(i in idx.slice(0, up))
	return out


## Segment d'une haie : du mur de l'arène vers le pivot ({a, b}).
func wall_seg(i: int) -> Dictionary:
	var arena = boss.arena
	var a := TAU * (i + 0.5) / float(WALLS["places"]) - PI * 0.5
	var dir := Vector2.from_angle(a)
	return {"a": arena.center + dir * (arena.radius + 10.0), "b": arena.center + dir * arena.radius * WALLS["inner"]}


## Frémissement d'une haie qui va changer (0 → 1 pendant l'annonce), 0 sinon.
func wall_warning(i: int) -> float:
	if walls_at < 0 or i >= walls_next.size() or walls_next[i] == walls_up[i]:
		return 0.0
	var b: float = boss.beats_now()
	var left: float = (walls_at + 1) * float(WALLS["every"]) - b
	return clampf(1.0 - left / float(WALLS["warn"]), 0.0, 1.0) if left <= float(WALLS["warn"]) else 0.0


func _walls_step(delta: float) -> void:
	if walls_up.is_empty() or boss.dead:
		return
	var m := int(floor(boss.beats_now() / float(WALLS["every"])))
	if m != walls_at:
		if walls_at < 0:
			walls_up = walls_state(m)
		else:
			walls_up = walls_next
		walls_at = m
		walls_next = walls_state(m + 1)
		Sfx.play("annonce", boss.arena.center)
	var grow: float = delta / maxf(0.05, float(WALLS["grow"]) * boss.beat_len())
	for i in walls_k.size():
		walls_k[i] = clampf(walls_k[i] + (grow if walls_up[i] else -grow), 0.0, 1.0)
	# Elles repoussent le héros (sans le blesser), comme les portes des galeries.
	var p = boss.main.player
	for i in walls_k.size():
		if walls_k[i] < 0.35:
			continue
		var sg := wall_seg(i)
		var q := Geometry2D.get_closest_point_to_segment(p.position, sg["a"], sg["b"])
		var lim: float = float(WALLS["half"]) + p.radius
		var d: float = p.position.distance_to(q)
		if d < lim:
			var nrm: Vector2 = (p.position - q) / d if d > 0.01 else (sg["b"] - sg["a"]).normalized().orthogonal()
			p.position = q + nrm * (lim + 0.5)


## Une haie de racines dessinée au sol (sous les personnages).
class Walls extends Node2D:
	var lois

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if lois == null or lois.boss == null or not is_instance_valid(lois.boss):
			return
		var t: float = lois.boss.t
		var ink := Art.c("contour")
		var bois := Color("4a3a36")
		var clair := Color("8c7a72")
		for i in lois.walls_k.size():
			var k: float = lois.walls_k[i]
			var warn: float = lois.wall_warning(i)
			var sg: Dictionary = lois.wall_seg(i)
			var a: Vector2 = sg["a"]
			var b: Vector2 = sg["b"]
			var along := (b - a).normalized()
			var across := along.orthogonal()
			if warn > 0.0:
				# Annonce : le sol se fend le long de la haie qui va bouger.
				var shake := sin(t * 30.0 + i) * 3.0 * warn
				draw_line(a + across * shake, a.lerp(b, 0.2 + 0.8 * warn) + across * shake, Color(Art.c("danger"), 0.35 + 0.4 * warn), Art.TRAIT, true)
			if k <= 0.02:
				continue
			var half: float = float(lois.WALLS["half"]) * Anim.ease_out(k)
			var n := 9
			for j in n:
				var u := (j + 0.5) / n
				var c := a.lerp(b, u) + across * sin(j * 2.1 + i) * 6.0
				var h := half * (1.1 + 0.3 * sin(j * 1.7 + i * 3.0))
				var pts := PackedVector2Array([c - across * h, c - along * 8.0 + Vector2(0, -h * 0.9), c + across * h * 0.8])
				draw_polyline(pts, ink, 9.0, true)
				draw_polyline(pts, bois, 6.0, true)
				draw_line(pts[0].lerp(pts[1], 0.3), pts[1], Color(clair, 0.6), 2.0, true)
				if j % 3 == 1:
					draw_circle(pts[1], 2.5, Color(Art.bc("braise"), 0.7 * k))


func _physics_process(delta: float) -> void:
	if boss != null and is_instance_valid(boss) and "murs" in on:
		_walls_step(delta)


func _process(delta: float) -> void:
	if boss == null or not is_instance_valid(boss) or not ("nuit" in on) or not NuitRef.active():
		return
	# L'œil-cœur éclaire autour du pivot ; une lumière brève renouvelée à chaque image.
	var eye: Vector2 = boss.anchor + Vector2(0, boss.radius * 0.3) + RacineArt.EYE * boss.art_h() / 100.0
	var k: float = EYE_LIGHT[2] if boss.stage == "annonce" else EYE_LIGHT[1]
	if boss.dead:
		k *= 1.0 - clampf(boss.dying / maxf(boss.death_time, 0.01), 0.0, 1.0)
	NuitRef.add_light(eye, EYE_LIGHT[0], 0.08, k)
	if on.size() > 1:
		NuitRef.add_light(boss.arena.center, boss.arena.radius * SOFT_LIGHT[0], 0.08, SOFT_LIGHT[1])
	# Le rayon de verre éclaire où il passe.
	_beam_t -= delta
	if boss.attack == "balayage" and boss.stage == "frappe" and _beam_t <= 0.0:
		_beam_t = 0.05
		var dir := Vector2.from_angle(boss.beam_angle())
		for i in 4:
			NuitRef.add_light(boss.anchor + dir * (120.0 + 160.0 * i), 120.0, 0.12, 0.8)

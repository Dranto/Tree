## Flétris vivants hors combat (worldbuilding W6, 5/12) : au loin, des Flétris de décor portent de la cendre au Cœur, rongent la lisière de la terre ravivée ou s'inclinent vers l'arène de leur gardien sur les temps de son appel, et se défont en cendre dès que le Porte-Graine approche.
##
## Apparence seulement : ces Flétris ne sont pas des ennemis (ni dans main.enemies, ni visés, ni
## touchés, ni comptés), ils naissent hors de l'écran avec leur propre tirage et ne changent rien au
## combat, aux apparitions ni à la menace. Trois gestes :
##   - porteur : près d'un Cœur encore flétri, il ramasse de la cendre au loin et la dépose au pied du
##     Cœur, puis repart en chercher (la cendre posée reste un moment au sol) ;
##   - rongeur : sur la terre morte, au bord de la terre ravivée, il ronge la lisière (brins arrachés,
##     cendre) et guette entre deux bouchées ;
##   - fidèle : dans la région d'un gardien qui attend, tourné vers son arène, il s'incline ; pendant
##     l'appel du gardien (beat_pulse.gd › calling), sur chaque temps du morceau.
## Repéré (le héros à moins de « notice » px), il se tourne vers lui, puis s'enfonce en cendre ; aucun
## autre ne revient près de là avant « quiet_time » secondes.
## Coût borné : au plus « cap » à la fois (un tiers avec « Réduire les effets »), un tirage de place
## toutes les « tick » secondes, l'image cuite des Flétris (sprite_bake.gd) redessinée 24 fois par
## seconde et seulement à l'écran. Rien sous terre, ni sous la graine, ni pendant un combat de boss.
## Réglages : data/feel.json › world › fletris.
extends Node2D

const Content = preload("res://scripts/content.gd")
const Regions = preload("res://scripts/regions.gd")
const Sprites = preload("res://scripts/sprite_bake.gd")
const BeatPulse = preload("res://scripts/beat_pulse.gd")
const Demo = preload("res://scripts/demo.gd")
const Enemy = preload("res://scripts/enemy.gd")

## Coupé (tests visuels autres que « fletris_vie », bancs).
static var off := false
const GESTES := ["porteur", "rongeur", "fidele"]
const REDRAW := 1.0 / 24.0

var main
var cfg := {}
var rng := RandomNumberGenerator.new()
## Flétris de décor en vie (nœuds Vignette, enfants de ce nœud).
var list: Array = []
## Endroits où un Flétri vient d'être repéré : [position, temps de fin].
var quiet: Array = []
var clock := 0.0
var _tick := 0.0
var _radius := {}


## Un Flétri de décor : sa place (position du nœud, aux pieds), son corps (enfant tourné et écrasé
## depuis les pieds : révérence, bouchées, enfoncement), son geste et sa phase.
class Vignette extends Node2D:
	var mgr
	var kind := "fletri"
	var geste := "porteur"
	var reg := ""
	var r := 14.0
	## Cœur (porteur), point de terre vivante (rongeur) ou centre de l'arène (fidèle).
	var anchor := Vector2.ZERO
	var goal := Vector2.ZERO
	var phase := ""
	var ph_t := 0.0
	var t := 0.0
	var walk := 0.0
	var moving := 0.0
	var face := Vector2.RIGHT
	var side := 1.0
	var look := 1
	## Penché vers l'avant (0 → 1), cendre portée (0 → 1), enfoncé (0 → 1).
	var bow := 0.0
	var carry := 0.0
	var sink := 0.0
	var dropped := false
	var bits_t := 0.0
	var redraw_t := 0.0
	var body: Node2D
	## La cendre portée, au-dessus du corps et penchée avec lui, sans le matériau de teinte des sprites.
	var top: Node2D

	func _ready() -> void:
		body = Body.new()
		body.v = self
		body.material = Sprites.material(false)
		body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(body)
		top = Charge.new()
		top.v = self
		body.add_child(top)

	func _draw() -> void:
		mgr._draw_shadow(self)


class Body extends Node2D:
	var v

	func _draw() -> void:
		v.mgr._draw_body(v, self)


class Charge extends Node2D:
	var v

	func _draw() -> void:
		if v.carry > 0.01:
			v.mgr._draw_ash_ball(v, self)


func _init() -> void:
	name = "FletrisVie" # i18n: non
	y_sort_enabled = true
	rng.seed = 60601
	cfg = Content.feel().get("world", {}).get("fletris", {})


func _num(key: String, default: float) -> float:
	return float(cfg.get(key, default))


func _geste(g: String, key: String, default: float) -> float:
	return float(cfg.get(g, {}).get(key, default))


func cap() -> int:
	var n := int(_num("cap", 6))
	return maxi(1, int(round(n / 3.0))) if Settings.reduce_effects else n


## Sortes dessinées pour un geste dans une région (feel.json › world › fletris › kinds).
func kinds_for(reg: String) -> Array:
	var k: Dictionary = cfg.get("kinds", {})
	return k.get(reg, k.get("commun", ["fletri"]))


func radius_of(kind: String) -> float:
	if not _radius.has(kind):
		var i: int = Enemy.kind_index(kind)
		_radius[kind] = float(Enemy.KINDS[i].get("radius", 14.0)) if i >= 0 else 14.0
	return _radius[kind]


## Vrai quand les Flétris de décor n'ont pas leur place : sous terre, sous la graine, en combat de boss.
func _asleep() -> bool:
	if off or main == null or main.player == null:
		return true
	if main.underground():
		return true
	return main.active_arena() != null


func _view() -> Rect2:
	var vp := get_viewport()
	if vp == null:
		return Rect2(main.player.position - Vector2(800, 450), Vector2(1600, 900))
	return vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()


func _process(delta: float) -> void:
	clock += delta
	if _asleep():
		if not list.is_empty():
			clear()
		return
	var p = main.player
	quiet = quiet.filter(func(q): return float(q[1]) > clock)
	var far := _num("far", 1500.0)
	for v in list.duplicate():
		if v.position.distance_squared_to(p.position) > far * far:
			_remove(v)
			continue
		_step(v, delta, p)
	_tick -= delta
	if _tick <= 0.0:
		_tick = _num("tick", 0.5)
		if list.size() < cap():
			_try_spawn(p)


func clear() -> void:
	for v in list:
		v.queue_free()
	list.clear()


func _remove(v) -> void:
	list.erase(v)
	v.queue_free()


# ---------------------------------------------------------------- naissance

## Tire une place pour un geste possible ici : hors de l'écran, pas trop loin, loin d'un endroit où un
## Flétri vient d'être repéré.
func _try_spawn(p) -> void:
	var reg := Regions.region_at(p.position)
	var order := GESTES.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = order[i]
		order[i] = order[j]
		order[j] = tmp
	for g in order:
		if _count(g) >= int(_geste(g, "max", 2)):
			continue
		var ok := false
		match g:
			"porteur":
				ok = _spawn_porteur(p)
			"rongeur":
				ok = _spawn_rongeur(p, reg)
			"fidele":
				ok = _spawn_fidele(p, reg)
		if ok:
			return


func _count(g: String) -> int:
	var n := 0
	for v in list:
		if v.geste == g:
			n += 1
	return n


## Place libre pour un Flétri de décor : hors de la vue (avec une marge), dans le monde, hors d'un
## buisson et de la terre vivante, loin des autres et des endroits calmes.
func _free(at: Vector2, view: Rect2, r: float) -> bool:
	if view.grow(_num("margin", 50.0) + r * 3.0).has_point(at):
		return false
	var half: float = main.WORLD_HALF
	if absf(at.x) > half - 40.0 or absf(at.y) > half - 40.0:
		return false
	if main.get("demo_wall") != null and not Demo.allowed(at, 30.0):
		return false
	if main.ground != null and main.ground.life_at(at) > 0.4:
		return false
	if main.flora != null and main.flora.push_out(at, r).distance_squared_to(at) > 1.0:
		return false
	if Regions.region_at(at) == "":
		return false
	for q in quiet:
		if at.distance_to(q[0]) < _num("quiet_radius", 650.0):
			return false
	for v in list:
		if at.distance_to(v.position) < 70.0:
			return false
	return true


## Distance de naissance : juste au-delà du bord de la vue.
func _ring(view: Rect2) -> Vector2:
	var half := view.size * 0.5
	return Vector2(half.length() * 0.55, half.length() + _num("beyond", 260.0))


func _spawn_porteur(p) -> bool:
	var view := _view()
	var best = null
	var reach := _geste("porteur", "reach", 1300.0)
	for reg in main.region_hearts:
		for h in main.region_hearts[reg]:
			if not is_instance_valid(h) or h.state != "fletri":
				continue
			var d: float = h.center.distance_to(p.position)
			if d < reach and (best == null or d < best.center.distance_to(p.position)):
				best = h
	if best == null:
		return false
	var kinds := kinds_for(best.region)
	var kind: String = kinds[rng.randi() % kinds.size()]
	var r := radius_of(kind)
	for attempt in 6:
		var a := rng.randf() * TAU
		var at: Vector2 = best.center + Vector2.from_angle(a) * rng.randf_range(_geste("porteur", "out_min", 170.0), _geste("porteur", "out_max", 320.0))
		if not _free(at, view, r) or at.distance_to(p.position) < _num("notice", 240.0) + 120.0:
			continue
		var v := _make(kind, "porteur", best.region, at)
		v.anchor = best.center
		v.set_meta("heart", best)
		# Il naît chargé, en route vers le Cœur.
		v.carry = 1.0
		_set_phase(v, "aller")
		v.goal = _heart_foot(v)
		return true
	return false


func _heart_foot(v) -> Vector2:
	var h = v.get_meta("heart")
	var d: Vector2 = (v.position - h.center)
	d = d.normalized() if d.length() > 1.0 else Vector2.DOWN
	return h.center + d.rotated(rng.randf_range(-0.35, 0.35)) * (float(h.body_radius) + v.r + 6.0)


func _spawn_rongeur(p, _reg: String) -> bool:
	if main.ground == null:
		return false
	var view := _view()
	var ring := _ring(view)
	var step := _geste("rongeur", "probe", 70.0)
	for attempt in 8:
		var at: Vector2 = p.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(ring.x, ring.y)
		if main.ground.life_at(at) > 0.25:
			continue
		# La lisière : un point de terre vivante tout près.
		var to := Vector2.INF
		var a0 := rng.randf() * TAU
		for i in 8:
			var q := at + Vector2.from_angle(a0 + i * TAU / 8.0) * step
			if main.ground.life_at(q) > 0.55:
				to = q
				break
		if to == Vector2.INF:
			continue
		var reg := Regions.region_at(at)
		var kinds := kinds_for(reg)
		var kind: String = kinds[rng.randi() % kinds.size()]
		if not _free(at, view, radius_of(kind)):
			continue
		var v := _make(kind, "rongeur", reg, at)
		v.anchor = to
		v.face = (to - at).normalized()
		_set_phase(v, "ronge")
		v.ph_t = rng.randf() * 0.8
		return true
	return false


func _spawn_fidele(p, reg: String) -> bool:
	var arena = main.arenas.get(reg)
	if arena == null or not is_instance_valid(arena) or Game.flags.get(arena.flag, false):
		return false
	var d: float = arena.center.distance_to(p.position)
	if d > _geste("fidele", "reach", 2200.0) or d < float(arena.radius) + 80.0:
		return false
	var view := _view()
	var ring := _ring(view)
	var toward: Vector2 = (arena.center - p.position).normalized()
	var kinds := kinds_for(reg)
	for attempt in 6:
		var at: Vector2 = p.position + toward.rotated(rng.randf_range(-1.3, 1.3)) * rng.randf_range(ring.x, ring.y)
		var kind: String = kinds[rng.randi() % kinds.size()]
		if not _free(at, view, radius_of(kind)) or at.distance_to(arena.center) < float(arena.radius) + 60.0:
			continue
		var v := _make(kind, "fidele", reg, at)
		v.anchor = arena.center
		v.face = (arena.center - at).normalized()
		_set_phase(v, "prie")
		v.t = rng.randf() * 10.0
		return true
	return false


func _make(kind: String, geste: String, reg: String, at: Vector2) -> Vignette:
	var v := Vignette.new()
	v.mgr = self
	v.kind = kind
	v.geste = geste
	v.reg = reg
	v.r = radius_of(kind)
	v.position = at
	v.t = rng.randf() * 10.0
	Sprites.request(kind)
	add_child(v)
	list.append(v)
	return v


## Pose un Flétri de décor à une place donnée (tests, captures) : la naissance hors de l'écran est sautée.
func place(kind: String, geste: String, at: Vector2, anchor: Vector2, heart = null) -> Vignette:
	var v := _make(kind, geste, Regions.region_at(at), at)
	v.anchor = anchor
	v.face = (anchor - at).normalized() if anchor.distance_to(at) > 1.0 else Vector2.RIGHT
	match geste:
		"porteur":
			if heart != null:
				v.set_meta("heart", heart)
			v.carry = 1.0
			_set_phase(v, "aller")
			v.goal = anchor
		"rongeur":
			_set_phase(v, "ronge")
		_:
			_set_phase(v, "prie")
	return v


# ---------------------------------------------------------------- vie

func _set_phase(v, ph: String) -> void:
	v.phase = ph
	v.ph_t = 0.0
	v.dropped = false


func _step(v, delta: float, p) -> void:
	v.t += delta
	v.ph_t += delta
	var to_hero: Vector2 = p.position - v.position
	if v.phase == "terre":
		v.sink = clampf(v.ph_t / _num("sink_time", 0.9), 0.0, 1.0)
		v.bow = lerpf(v.bow, 0.0, 1.0 - exp(-10.0 * delta))
		if v.sink >= 1.0:
			_remove(v)
			return
	elif v.phase == "remarque":
		v.face = to_hero.normalized()
		v.bow = lerpf(v.bow, 0.0, 1.0 - exp(-14.0 * delta))
		v.moving = lerpf(v.moving, 0.0, 1.0 - exp(-10.0 * delta))
		if v.ph_t >= _num("notice_time", 0.45):
			_set_phase(v, "terre")
			_crumble(v)
	elif to_hero.length() < _num("notice", 240.0) or _gone(v):
		_set_phase(v, "remarque")
		quiet.append([v.position, clock + _num("quiet_time", 20.0)])
	else:
		match v.geste:
			"porteur":
				_step_porteur(v, delta)
			"rongeur":
				_step_rongeur(v, delta)
			_:
				_step_fidele(v, delta)
	_show(v, delta)


## Plus de raison d'être là : le Cœur purifié, le gardien vaincu.
func _gone(v) -> bool:
	if v.geste == "porteur" and v.has_meta("heart"):
		var h = v.get_meta("heart")
		return not is_instance_valid(h) or h.state != "fletri"
	if v.geste == "fidele":
		var arena = main.arenas.get(v.reg)
		return arena == null or Game.flags.get(arena.flag, false)
	return false


func _walk_to(v, delta: float) -> bool:
	var d: Vector2 = v.goal - v.position
	if d.length() < 5.0:
		v.moving = lerpf(v.moving, 0.0, 1.0 - exp(-10.0 * delta))
		return true
	var spd := _geste(v.geste, "speed", 34.0)
	var stepv: Vector2 = d.normalized() * minf(spd * delta, d.length())
	var at: Vector2 = v.position + stepv
	if main.flora != null:
		at = main.flora.push_out(at, v.r)
	v.position = at
	v.walk += spd * delta / maxf(v.r * 0.9, 4.0)
	v.moving = lerpf(v.moving, 1.0, 1.0 - exp(-8.0 * delta))
	v.face = d.normalized()
	# Coincé (un buisson sur le chemin) : il renonce et repart.
	return v.ph_t > _geste(v.geste, "give_up", 14.0)


func _step_porteur(v, delta: float) -> void:
	var pose_t := _geste("porteur", "pose_time", 1.3)
	match v.phase:
		"aller":
			v.bow = lerpf(v.bow, 0.12, 1.0 - exp(-6.0 * delta))
			if _walk_to(v, delta):
				_set_phase(v, "pose")
		"pose":
			v.face = (v.anchor - v.position).normalized()
			var u: float = v.ph_t / pose_t
			v.bow = sin(PI * clampf(u, 0.0, 1.0))
			if u >= 0.5 and not v.dropped:
				v.dropped = true
				v.carry = 0.0
				_drop_ash(v)
			if u >= 1.0:
				_set_phase(v, "retour")
				var h = v.get_meta("heart")
				var a := rng.randf() * TAU
				v.goal = h.center + Vector2.from_angle(a) * rng.randf_range(_geste("porteur", "out_min", 170.0), _geste("porteur", "out_max", 320.0))
		"retour":
			v.bow = lerpf(v.bow, 0.0, 1.0 - exp(-6.0 * delta))
			if _walk_to(v, delta):
				_set_phase(v, "ramasse")
		"ramasse":
			var u: float = v.ph_t / pose_t
			v.bow = sin(PI * clampf(u, 0.0, 1.0))
			if u >= 0.5 and not v.dropped:
				v.dropped = true
				v.carry = 1.0
				_dust(v, v.position + Vector2(v.side * v.r * 0.9, 0.0), 2)
			if u >= 1.0:
				_set_phase(v, "aller")
				v.goal = _heart_foot(v)


func _step_rongeur(v, delta: float) -> void:
	v.moving = lerpf(v.moving, 0.0, 1.0 - exp(-10.0 * delta))
	match v.phase:
		"ronge":
			v.face = (v.anchor - v.position).normalized()
			var rate := _geste("rongeur", "rate", 7.0)
			v.bow = 0.55 + 0.3 * absf(sin(v.t * rate))
			v.bits_t -= delta
			if v.bits_t <= 0.0:
				v.bits_t = _geste("rongeur", "bit_every", 0.4)
				_gnaw_bit(v)
			if v.ph_t >= _geste("rongeur", "gnaw_time", 2.2):
				_set_phase(v, "guette")
		"guette":
			v.bow = lerpf(v.bow, 0.0, 1.0 - exp(-8.0 * delta))
			# Il relève la tête et regarde d'un côté puis de l'autre.
			var u: float = v.ph_t
			v.face = (v.anchor - v.position).normalized().rotated(0.9 * sin(u * 2.4))
			if v.ph_t >= _geste("rongeur", "watch_time", 1.1):
				_set_phase(v, "ronge")
				# Une bouchée gagne un peu de terrain : il avance d'un pas vers la lisière.
				var d: Vector2 = v.anchor - v.position
				if d.length() > v.r * 2.0:
					v.position += d.normalized() * 3.0


func _step_fidele(v, delta: float) -> void:
	v.moving = lerpf(v.moving, 0.0, 1.0 - exp(-10.0 * delta))
	v.face = (v.anchor - v.position).normalized()
	var target: float
	if BeatPulse.calling():
		# Pendant l'appel du gardien : une révérence sur chaque temps du morceau.
		target = clampf(BeatPulse.beat_env() * _geste("fidele", "beat_gain", 1.1), 0.0, 1.0)
		v.bow = maxf(target, lerpf(v.bow, target, 1.0 - exp(-12.0 * delta)))
	else:
		var period := _geste("fidele", "period", 3.4)
		target = pow(maxf(0.0, sin(v.t * TAU / period)), 3.0) * _geste("fidele", "rest_bow", 0.8)
		v.bow = lerpf(v.bow, target, 1.0 - exp(-8.0 * delta))


# ---------------------------------------------------------------- cendre (monde vivant)

func _life():
	var wfx = main.get("world_fx")
	return wfx.life if wfx != null else null


func _drop_ash(v) -> void:
	var life = _life()
	var at: Vector2 = v.position + Vector2(v.side * v.r * 0.9, 2.0)
	if life != null:
		life.add_mark("cendre", at, _geste("porteur", "ash_time", 9.0), life.col(v.reg, "cendre"), 1.3, 0.2)
	_dust(v, at, 4)


func _dust(v, at: Vector2, n: int) -> void:
	var life = _life()
	if life == null:
		return
	for i in n:
		life.add_bit("cendre", at, rng.randf_range(4.0, 12.0), Vector2(rng.randf_range(-14, 14), rng.randf_range(-8, 4)),
			rng.randf_range(20.0, 50.0), life.col(v.reg, "cendre"), rng.randf_range(0.6, 0.9), 1.1)


func _gnaw_bit(v) -> void:
	var life = _life()
	if life == null:
		return
	var mouth: Vector2 = v.position + v.face * v.r * 1.1
	var back: Vector2 = -v.face
	life.add_bit("feuille", mouth, rng.randf_range(6.0, 12.0), back.rotated(rng.randf_range(-0.8, 0.8)) * rng.randf_range(20.0, 40.0),
		rng.randf_range(40.0, 70.0), life.col(v.reg, "pousse"), rng.randf_range(0.5, 0.8), 1.0, 0.6)
	if rng.randf() < 0.5:
		life.add_bit("cendre", mouth, 6.0, Vector2(rng.randf_range(-8, 8), -4.0), 30.0, life.col(v.reg, "cendre"), 0.6, 0.9)


## Repéré : il s'effondre en cendre, qui monte un peu puis retombe.
func _crumble(v) -> void:
	var life = _life()
	if life == null:
		return
	life.add_mark("cendre", v.position, _num("ash_time", 4.0), life.col(v.reg, "cendre"), v.r / 12.0, 0.3)
	for i in 6:
		life.add_bit("cendre", v.position + Vector2(rng.randf_range(-v.r, v.r), -rng.randf_range(0.0, v.r * 2.0)),
			rng.randf_range(8.0, 24.0), Vector2(rng.randf_range(-18, 18), rng.randf_range(-12, 6)), rng.randf_range(30.0, 70.0),
			life.col(v.reg, "cendre"), rng.randf_range(0.7, 1.1), 1.4)


# ---------------------------------------------------------------- dessin

## Regard, révérence et enfoncement sur le corps ; redessin au plus 24 fois par seconde, à l'écran.
func _show(v, delta: float) -> void:
	var fc: Array = Sprites.facing(v.face, v.side)
	var flip: bool = fc[0] != v.side
	v.side = fc[0]
	var li: int = fc[2]
	# Tête baissée dans la révérence ou la bouchée.
	if v.bow > 0.45:
		li = 2
	var b: Node2D = v.body
	if b == null:
		return
	b.rotation = v.side * v.bow * _num("bow_angle", 0.62)
	b.scale = Vector2(1.0 + 0.05 * v.bow, (1.0 - 0.06 * v.bow) * (1.0 - 0.85 * v.sink))
	v.modulate.a = 1.0 - v.sink * v.sink
	v.redraw_t -= delta
	if (flip or li != v.look or v.redraw_t <= 0.0) and _on_screen(v):
		v.redraw_t = REDRAW
		v.look = li
		b.queue_redraw()
		if v.top != null and (v.carry > 0.01 or v.top.get_meta("had", false)):
			v.top.set_meta("had", v.carry > 0.01)
			v.top.queue_redraw()
		if flip:
			v.queue_redraw()


func _on_screen(v) -> bool:
	return _view().grow(v.r * 3.0 + 40.0).has_point(v.position)


func _pose(v) -> Dictionary:
	return {"walk": v.walk, "moving": v.moving, "state": ""}


func _draw_shadow(v) -> void:
	var a = Sprites.atlas_of(v.kind)
	if a == null:
		Sprites.request(v.kind)
		return
	var k: float = Sprites.size_of(a, v.r)
	if a.scripted:
		var c: Vector2 = a.shadow_c * k
		c.x *= v.side
		v.draw_colored_polygon(Art.ellipse(c, a.shadow_r.x * k, a.shadow_r.y * k, 20), Art.c("ombre"))
	else:
		v.draw_colored_polygon(Art.ellipse(Vector2(0, v.r * Art.OMBRE_DECALAGE * 0.5), v.r * 1.05, v.r * 0.75, 16), Art.c("ombre"))


func _draw_body(v, ci: CanvasItem) -> void:
	if not Sprites.draw(ci, v.kind, v.r, v.side, 0.0, v.t, _pose(v), v.look):
		Sprites.request(v.kind)


## La cendre portée : une boule grise sur le dos, une braise qui couve dedans.
func _draw_ash_ball(v, ci: CanvasItem) -> void:
	var fr: Dictionary = Sprites.frame(v.kind, _pose(v), v.t)
	var top: float = -v.r * 2.6
	var cx := 0.0
	if not fr.is_empty():
		var rect: Rect2 = fr["rect"]
		top = rect.position.y
		cx = (rect.position.x + rect.size.x * 0.35) * v.side
	var bob: float = -absf(sin(v.walk)) * 2.0 * v.moving
	var rr: float = v.r * 0.42 * v.carry
	var c := Vector2(cx - v.side * v.r * 0.25, top + 9.0 + rr * 0.9 + bob)
	ci.draw_colored_polygon(Art.ellipse(c, rr * 1.12, rr, 14), Art.c("contour"))
	var life = _life()
	var ash: Color = life.col(v.reg, "cendre") if life != null else Color(0.55, 0.52, 0.5)
	ci.draw_colored_polygon(Art.ellipse(c + Vector2(0, -0.6), rr * 0.95, rr * 0.82, 14), Color(ash, 1.0))
	var glow: float = 0.55 + 0.45 * sin(v.t * 3.1)
	ci.draw_colored_polygon(Art.ellipse(c + Vector2(rr * 0.15, rr * 0.2), rr * 0.32, rr * 0.24, 10), Color(Art.ec("cendre", "clair"), glow))

## Trouvaille d'Aube « Le reflet » : une grande vitre renvoie l'image du héros ; qui s'y attarde en voit sortir son reflet (même tenue, même arme), qui se bat avec sa forme d'attaque ; vaincu, il éclate.
##
## Entrée de regions/aube.json › curiosites : {"sorte": "reflet", "graft": "greffe_reflet", ...}.
## Réglages facultatifs : « appel » (s à rester devant la vitre, 0,8), « devant » (px, 100), « fuite »
## (px de la vitre au-delà desquels le reflet rentre : duel refusé, 560), « coup » (part de la vie maximale
## du héros par coup reçu, 0,12), « duree » (s de l'attaque du héros pour en venir à bout, 10).
## Le reflet reprend la forme d'attaque du héros (attack.gd) : tir (éclats de verre en éventail ou en
## rafale), coup en arc (corps à corps) ou rayon, chaque fois annoncé au sol. Mourir, ou s'éloigner, le
## fait rentrer dans la vitre, guéri. Dessin : le vrai héros (HeroArt, atlas de la tenue du moment), en
## verre. Aucun texte.
extends Curiosite

const Cible = preload("res://scripts/curiosites/aube_cible.gd")
const AttackScript = preload("res://scripts/attack.gd")
const Thorn = preload("res://scripts/enemy_thorn.gd")
const F = preload("res://scripts/world_art/falaise_outils.gd")
const O = preload("res://scripts/world_art/outils.gd")

## Vitre : demi-largeur et hauteur (repère local, pied au point de la trouvaille).
const PANE_W := 30.0
const PANE_H := 104.0
## Durées : sortie de la vitre, retour, annonce d'un coup, coup.
const OUT_TIME := 0.8
const BACK_TIME := 0.6
const WINDUP := 0.55
const STRIKE := 0.22
## Le reflet ne s'éloigne pas de sa vitre de plus de LEASH px.
const LEASH := 420.0
const REDRAW_DIST := 1000.0

## « vitre » (dedans), « sort », « duel », « rentre ».
var state := "vitre"
var state_t := 0.0
## Position du reflet (monde), sa cible frappable, sa vie.
var rp := Vector2.ZERO
var cible
var hp := 1.0
var max_hp := 1.0
## Forme d'attaque copiée au début du duel ({form, mods}) et sa définition (attack.json).
var st: Dictionary = {}
var form: Dictionary = {}
## Attaque : recharge, annonce en cours, direction verrouillée, tirs en file [délai, direction].
var cd := 1.0
var windup := -1.0
var strike := -1.0
var aim := Vector2.DOWN
var queue: Array = []
## Dessin : marche, phase du pas, côté, éclair d'un coup reçu.
var walk := 0.0
var step := 0.0
var move := Vector2.ZERO
var hurt := 0.0
var near_t := 0.0
## Vitre brisée (résolue), de 0 à 1.
var broken := 0.0
var body: Node2D


func setup() -> void:
	body = Node2D.new()
	body.modulate = Color(0.72, 0.9, 1.2, 0.85)
	body.draw.connect(_draw_reflet)
	add_child(body)


func _ready() -> void:
	super._ready()
	Cible.clear_decor(main, [position, position + Vector2(0, -50)], 56.0)


func _exit_tree() -> void:
	_drop_target()


func _drop_target() -> void:
	if cible != null and is_instance_valid(cible):
		cible.leave()
		cible.queue_free()
	cible = null


## Points de vie du reflet : « duree » secondes de l'attaque du héros.
func reflet_hp() -> float:
	var p = main.player if main != null else null
	var dps: float = AttackScript.hit_damage(p, st) / maxf(0.05, AttackScript.interval(Game.stats, st))
	return maxf(20.0, dps * float(data.get("duree", 10.0)))


func tick(delta: float, dist: float) -> void:
	state_t += delta
	hurt = maxf(0.0, hurt - delta * 4.0)
	var p = main.player
	var away: float = p.position.distance_to(position)
	var fallen: bool = p.hp <= 0.0 or float(p.get("reborn") if p.get("reborn") != null else 1.0) < 1.0
	match state:
		"vitre":
			# S'attarder devant la vitre : le reflet en sort.
			var front: bool = p.position.y > position.y - 10.0 and away < float(data.get("devant", 100.0))
			near_t = near_t + delta if front and not fallen else 0.0
			if near_t >= float(data.get("appel", 0.8)):
				_begin()
		"sort":
			rp = position.lerp(position + Vector2(0, 46), Anim.ease_out(clampf(state_t / OUT_TIME, 0.0, 1.0)))
			if fallen or away > float(data.get("fuite", 560.0)):
				_back()
			elif state_t >= OUT_TIME:
				state = "duel"
				state_t = 0.0
				cible.masked = false
		"duel":
			if fallen or away > float(data.get("fuite", 560.0)):
				_back()
			else:
				_fight(delta, p)
		"rentre":
			rp = rp.lerp(position + Vector2(0, 8), minf(1.0, delta * 6.0))
			if state_t >= BACK_TIME:
				state = "vitre"
				state_t = 0.0
	if cible != null and is_instance_valid(cible):
		cible.position = rp
	if dist < REDRAW_DIST:
		Redessin.une_fois(self)
		Redessin.une_fois(body)


## Le reflet sort de la vitre : il copie la forme d'attaque du moment.
func _begin() -> void:
	var cur := AttackScript.current()
	st = {"form": str(cur.get("form", AttackScript.start_form())), "mods": {}, "factor": 0.0}
	form = AttackScript.form_def(st)
	max_hp = reflet_hp()
	hp = max_hp
	state = "sort"
	state_t = 0.0
	near_t = 0.0
	rp = position
	cd = 1.0
	windup = -1.0
	strike = -1.0
	queue.clear()
	cible = Cible.new()
	cible.radius = 14.0
	cible.tag = "reflet"
	cible.masked = true
	cible.position = rp
	cible.hp = hp
	cible.max_hp = max_hp
	cible.hit = _on_hit
	cible.enter(main, get_parent() if get_parent() != null else self)
	Sfx.play("aube_reflet", position)


## Duel refusé ou héros tombé : le reflet rentre dans la vitre, guéri.
func _back() -> void:
	if state == "rentre" or state == "vitre":
		return
	state = "rentre"
	state_t = 0.0
	windup = -1.0
	strike = -1.0
	queue.clear()
	_drop_target()
	Sfx.play("aube_reflet", position, 0.8)


func _on_hit(_c, amount: float, crit: bool) -> void:
	if state != "duel":
		return
	hp -= amount
	hurt = 1.0
	if cible != null:
		cible.hp = hp
	if main.get("fx") != null and crit:
		main.fx.ring(rp, 6.0, 30.0, 0.25, Color("f2f7fa"), 2.0)
	if hp <= 0.0:
		var at := rp
		_drop_target()
		state = "vitre"
		Sfx.play("aube_eclat", at)
		if main.get("fx") != null:
			for k in 6:
				main.fx.ring(at, 4.0, 30.0 + 14.0 * k, 0.5, Color("e8f6fa"), 2.0)
		solve(at)


## Une image de duel : se placer selon la forme, annoncer, frapper.
func _fight(delta: float, p) -> void:
	var kind := str(form.get("kind", "projectile"))
	var reach := float(form.get("range", 400.0))
	var want := 90.0 if kind == "melee" else clampf(reach * 0.5, 180.0, 300.0)
	var to: Vector2 = p.position - rp
	var d := to.length()
	var dir := to / maxf(d, 0.001)
	var speed: float = float(Game.stats.get("move_speed", 220.0)) * 0.75
	var mv := Vector2.ZERO
	if windup < 0.0 and strike < 0.0:
		# Se tenir à sa distance, en tournant autour du héros.
		var side := dir.orthogonal() * (1.0 if fmod(t, 6.0) < 3.0 else -1.0)
		mv = (dir * clampf((d - want) / 60.0, -1.0, 1.0) + side * 0.45).limit_length(1.0)
	var np := rp + mv * speed * delta
	var off := np - position
	if off.length() > LEASH:
		np = position + off.limit_length(LEASH)
	if main.get("flora") != null:
		np = main.flora.push_out(np, 12.0)
	move = (np - rp) / maxf(delta, 0.001)
	walk = clampf(move.length() / maxf(speed, 1.0), 0.0, 1.0)
	step += move.length() * delta * 0.09
	rp = np
	# File de tirs (rafale).
	for q in queue.duplicate():
		q[0] -= delta
		if q[0] <= 0.0:
			_shoot(q[1])
			queue.erase(q)
	cd -= delta
	if windup >= 0.0:
		windup += delta
		if windup >= WINDUP:
			windup = -1.0
			strike = 0.0
			_release(kind, p)
	elif strike >= 0.0:
		strike += delta
		if strike >= STRIKE:
			strike = -1.0
	elif cd <= 0.0 and d < reach + 40.0:
		windup = 0.0
		aim = dir
		Sfx.play("annonce", rp)
	if windup >= 0.0 and windup < WINDUP * 0.6:
		aim = dir


## Le coup part : éclats, arc ou rayon, selon la forme copiée.
func _release(kind: String, p) -> void:
	cd = AttackScript.interval(Game.stats, st) * 2.2 + 0.4
	var reach := float(form.get("range", 400.0))
	match kind:
		"melee":
			var arc := float(form.get("arc", 1.6))
			var off: Vector2 = p.position - rp
			if off.length() < reach + float(p.radius) and absf(angle_difference(aim.angle(), off.angle())) < arc / 2.0:
				_hurt(p)
			Sfx.play("fouet", rp)
		"beam":
			var w := float(form.get("width", 26.0)) + 6.0
			var off: Vector2 = p.position - rp
			var along := off.dot(aim)
			if along > 0.0 and along < reach * 0.8 and absf(off.cross(aim)) < w / 2.0 + float(p.radius):
				_hurt(p)
			Sfx.play("aube_rayon", rp)
		_:
			var burst := clampi(int(form.get("burst", 1)), 1, 4)
			var spread := float(form.get("spread", 0.15))
			for b in burst:
				for k in [-1, 0, 1]:
					queue.append([float(form.get("burst_gap", 0.06)) * b, aim.rotated(spread * 1.6 * k)])
			Sfx.play("aube_eclat", rp)


func _shoot(d: Vector2) -> void:
	var th = Thorn.new()
	th.main = main
	th.position = rp + d * 18.0
	var spd := clampf(float(form.get("speed", 600.0)) * 0.5, 260.0, 420.0)
	th.vel = d * spd
	th.damage = _damage()
	th.life = float(form.get("range", 500.0)) / spd
	th.look = "verre"
	var layer = main.get("projectiles_layer")
	(layer if layer != null else get_parent()).add_child(th)


func _damage() -> float:
	return float(Game.stats.get("max_hp", 100.0)) * float(data.get("coup", 0.12))


func _hurt(p) -> void:
	if p.invuln <= 0.0:
		p.take_hit(_damage(), cible)


func on_solved() -> void:
	broken = 0.01


func restore() -> void:
	broken = 1.0
	state = "vitre"
	_drop_target()


func _process(delta: float) -> void:
	if broken > 0.0 and broken < 1.0:
		broken = minf(1.0, broken + delta * 1.5)
		Redessin.une_fois(self)


# --- Dessin ---

func _etat() -> String:
	if main != null and main.get("ground") != null:
		return "ravive" if main.ground.life_at(position) > 0.45 else "fletri"
	return "fletri"


## La vitre debout dans son cadre de calcaire ; dedans, l'image du héros proche.
func _draw() -> void:
	var etat := _etat()
	var stone: Dictionary = F.pal(etat, "pierre")
	var glass: Dictionary = F.pal(etat, "verre")
	O.cast_shadow(self, Vector2(0, 4), PANE_W + 16.0, PANE_H)
	var frame := PackedVector2Array([Vector2(-PANE_W - 9, 6), Vector2(-PANE_W - 9, -PANE_H - 6), Vector2(-PANE_W + 2, -PANE_H - 16),
		Vector2(PANE_W - 2, -PANE_H - 16), Vector2(PANE_W + 9, -PANE_H - 6), Vector2(PANE_W + 9, 6)])
	O.part(self, frame, stone, 1.3, 0.8, 0.4)
	var pane := PackedVector2Array([Vector2(-PANE_W, 0), Vector2(-PANE_W, -PANE_H), Vector2(-PANE_W + 6, -PANE_H - 6),
		Vector2(PANE_W - 6, -PANE_H - 6), Vector2(PANE_W, -PANE_H), Vector2(PANE_W, 0)])
	O.poly(self, pane, glass["ombre"].darkened(0.15))
	O.poly(self, PackedVector2Array([pane[0], pane[1], pane[2], Vector2(0, -PANE_H - 6), Vector2(-6, 0)]), Color(glass["clair"], 0.35))
	# Socle.
	var r := RandomNumberGenerator.new()
	r.seed = 4417
	F.block(self, Vector2(0, 14), PANE_W + 14.0, 9.0, r, etat)
	if not done and state == "vitre" and main != null and main.get("player") != null:
		_draw_inside(glass)
	# Reflets obliques sur le verre.
	for k in 2:
		var x := -PANE_W + 10.0 + 16.0 * k
		draw_line(Vector2(x, -18), Vector2(x + 14, -PANE_H + 10), Color(glass["reflet"], 0.45 - 0.15 * k), 1.6 - 0.6 * k, true)
	if broken > 0.0:
		_draw_broken(glass, etat)
	if state == "duel" and (windup >= 0.0 or strike >= 0.0):
		_draw_tell()


## L'image du héros dans la vitre : il s'y voit tant qu'il est devant.
func _draw_inside(glass: Dictionary) -> void:
	var p = main.player
	var rel: Vector2 = p.position - position
	if rel.length() > 320.0 or rel.y < -10.0:
		return
	var k := clampf(1.0 - (rel.length() - 60.0) / 260.0, 0.0, 1.0)
	var ps: Dictionary = p.pose() if p.has_method("pose") else {}
	ps["hurt"] = 0.0
	ps["low"] = 0.0
	var at := Vector2(clampf(rel.x * 0.3, -PANE_W + 12, PANE_W - 12), -PANE_H * 0.32)
	if near_t > 0.0:
		# Il s'avance dans la vitre avant d'en sortir.
		at.y += 10.0 * near_t
	# Image miroir : la vitre renvoie le regard (la composante vers elle s'inverse).
	var f: Vector2 = p.facing() if p.has_method("facing") else Vector2.UP
	var face := Vector2(f.x, -f.y).angle()
	ps["side"] = 1.0 if f.x >= 0.0 else -1.0
	HeroArt.draw(self, at, 12.0 + 2.0 * near_t, face, ps)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(-PANE_W, -PANE_H, PANE_W * 2.0, PANE_H), Color(glass["ombre"], 0.5 * (1.0 - k) + 0.25), true)


## Vitre éclatée : une étoile de fentes, des éclats au sol, le cadre vide.
func _draw_broken(glass: Dictionary, _etat_: String) -> void:
	var c := Vector2(0, -PANE_H * 0.5)
	for k in 9:
		var a := TAU * k / 9.0 + 0.3
		var l := 20.0 + 24.0 * fmod(k * 0.37, 1.0)
		draw_line(c, c + Vector2.from_angle(a) * l * Vector2(1.0, 1.6) * minf(1.0, broken * 2.0), Color(glass["reflet"], 0.9), 1.2, true)
	draw_circle(c, 10.0 * broken, Color(glass["ombre"].darkened(0.4), 0.9))
	var r := RandomNumberGenerator.new()
	r.seed = 2207
	for k in 12:
		var p := Vector2(r.randf_range(-40, 40), r.randf_range(10, 26) * broken)
		var d := Vector2.from_angle(r.randf() * PI) * Vector2(1.0, 0.55) * r.randf_range(3.0, 6.5)
		var n := Vector2(-d.y, d.x) * 0.3
		O.poly(self, PackedVector2Array([p - d, p + n, p + d]), glass["clair"])
		O.poly(self, PackedVector2Array([p - d, p - n, p + d]), glass["ombre"])


## Annonce du coup du reflet au sol (repère local) : arc, ligne ou éventail, couleur de danger.
func _draw_tell() -> void:
	var c := rp - position
	var k := clampf(windup / WINDUP, 0.0, 1.0) if windup >= 0.0 else 1.0
	var col := Color(Art.c("danger"), 0.18 + 0.3 * k)
	var kind := str(form.get("kind", "projectile"))
	var reach := float(form.get("range", 400.0))
	match kind:
		"melee":
			var arc := float(form.get("arc", 1.6))
			var pts := PackedVector2Array([c])
			for j in 13:
				pts.append(c + Vector2.from_angle(aim.angle() - arc / 2.0 + arc * j / 12.0) * reach * (0.4 + 0.6 * k))
			draw_colored_polygon(pts, col)
		"beam":
			var w := float(form.get("width", 26.0)) + 6.0
			draw_line(c, c + aim * reach * 0.8, col, w * (0.3 + 0.7 * k), true)
		_:
			var spread := float(form.get("spread", 0.15))
			for j in [-1, 0, 1]:
				draw_line(c, c + aim.rotated(spread * 1.6 * j) * 120.0 * k, col, 3.0, true)


## Le reflet hors de la vitre : le héros, en verre, tourné vers lui ; sa vie au-dessus.
func _draw_reflet() -> void:
	if state == "vitre":
		return
	var c := rp - position
	var p = main.player if main != null else null
	var face := aim.angle()
	if p != null:
		face = (p.position - rp).angle()
	var a := -1.0
	if windup >= 0.0:
		a = 0.5 * windup / WINDUP
	elif strike >= 0.0:
		a = 0.5 + 0.5 * strike / STRIKE
	var appear := 1.0
	var alpha := 1.0
	if state == "sort":
		appear = clampf(state_t / OUT_TIME, 0.0, 1.0)
	elif state == "rentre":
		alpha = 1.0 - clampf(state_t / BACK_TIME, 0.0, 1.0)
	body.modulate.a = 0.85 * alpha * (0.4 + 0.6 * appear)
	var ps := {"t": t, "walk": walk, "step": step, "move": move.normalized(), "hurt": hurt, "a": a,
		"side": 1.0 if cos(face) >= 0.0 else -1.0}
	HeroArt.draw(body, c, 14.0, face, ps)
	body.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Arêtes de verre : le reflet n'est qu'une image.
	body.draw_line(c + Vector2(-9, -30), c + Vector2(-2, -6), Color(1, 1, 1, 0.5), 1.2, true)
	body.draw_line(c + Vector2(5, -26), c + Vector2(9, -12), Color(1, 1, 1, 0.35), 1.0, true)
	if state == "duel":
		body.draw_set_transform(c, 0.0, Vector2.ONE)
		HeroArt.Entour.life_bar(body, clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0), 30.0, 38.0, false)
		body.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Masques d'avant au sanctuaire de la Graine (masques.gd) : chaque masque ramassé s'y accroche à une pierre à la visite suivante ; à cinq, une greffe tombe ; à dix, se tenir devant une pierre fait porter son masque (cosmétique), s'y tenir de nouveau rend le masque du build.
##
## Enfant du sanctuaire de la Graine (sanctuary.gd), posé par main.gd. Les masques accrochés sont dessinés
## par un nœud par pierre (Hook) dans le calque trié des acteurs, juste devant sa pierre. Les places
## « devant les pierres » (où se tenir pour porter un masque) sont dessinées ici, au sol, avec l'invite
## commune (prompt.gd), seulement quand les dix masques sont accrochés. Aucun texte, aucun écran.
extends Node2D

const Dessin = preload("res://scripts/creature_art/heros/masques_avant.gd")
const Lieux = preload("res://scripts/world_art/lieux.gd")
const Gardiens = preload("res://scripts/world_art/gardiens_pierres.gd")
const Prompt = preload("res://scripts/prompt.gd")

## Distance au centre de la Graine à laquelle les masques ramassés s'accrochent (px).
const VISIT := 150.0
## Un masque met HANG s à descendre sur sa pierre ; le suivant part GAP s plus tard.
const HANG := 0.9
const GAP := 0.45
## Rayon des masques accrochés (px), écart des places devant les pierres (px au-delà de la pierre),
## rayon d'une place et temps à s'y tenir pour changer de masque (s).
const HUNG_R := 9.5
const FRONT := 36.0
const SPOT_R := 18.0
const HOLD := 1.2
## L'invite des places n'apparaît qu'à moins de SHOW px du centre.
const SHOW := 220.0

var main
var sanct
var t := 0.0
## Masque en train de s'accrocher ("" sinon) et son avancée (s).
var hanging := ""
var hang_t := 0.0
var _gap := 0.0
## Place où le héros se tient (indice de pierre, -1 : aucune), avancée (s), et place déjà servie
## (il faut en sortir avant de changer de nouveau).
var spot := -1
var hold := 0.0
var served := -1
var hooks: Array = []
## Pierre (indice) de chaque masque : id → [pierre, crochet].
var where := {}
var _since_draw := 1.0


class Hook extends Node2D:
	var owner_graine
	var i := 0

	func _draw() -> void:
		owner_graine.draw_hook(self, i)


func _ready() -> void:
	if sanct == null:
		sanct = get_parent()
	var kinds: Array = sanct.guardian_kinds
	for e in Masques.all():
		var k := str(e.get("pierre", Gardiens.FLETRISSURE))
		var i := kinds.find(k)
		if i < 0:
			i = kinds.find(Gardiens.FLETRISSURE)
		if i < 0:
			i = 0
		where[str(e["id"])] = [i, int(e.get("crochet", 0))]
	var layer: Node = main.get("actors_layer") if main != null else null
	for i in Lieux.STONES:
		var h := Hook.new()
		h.owner_graine = self
		h.i = i
		h.name = "Masques%d" % i  # i18n: non (nom de nœud)
		# Juste devant la pierre dans le tri en profondeur.
		if layer != null:
			h.position = sanct.position + sanct._piece_pos(i) + Vector2(0, 0.6)
			layer.add_child(h)
		else:
			h.position = sanct._piece_pos(i) + Vector2(0, 0.6)
			add_child(h)
		hooks.append(h)
	tree_exiting.connect(_free_hooks)


func _free_hooks() -> void:
	for h in hooks:
		if is_instance_valid(h) and h.get_parent() != self:
			h.queue_free()
	hooks.clear()


## Masques (ids) accrochés ou en train de l'être à la pierre i, rangés par crochet.
func masks_on(i: int) -> Array:
	var out: Array = []
	for id in where:
		if where[id][0] == i:
			out.append(id)
	out.sort_custom(func(a, b): return where[a][1] < where[b][1])
	return out


## Place où se tenir devant la pierre i (local au sanctuaire).
func spot_pos(i: int) -> Vector2:
	var p: Vector2 = sanct._piece_pos(i)
	return p + p.normalized() * FRONT


## Pierres qui portent au moins un masque accroché.
func stones_with_masks() -> Array:
	var out: Array = []
	for i in Lieux.STONES:
		if masks_on(i).any(func(id): return Masques.hung(id)):
			out.append(i)
	return out


func _physics_process(delta: float) -> void:
	t += delta
	if main == null or main.get("player") == null:
		return
	var rel: Vector2 = main.player.position - sanct.position
	var d := rel.length()
	if d > SHOW and hanging == "":
		# Loin de la Graine : rien à accrocher ni à porter.
		spot = -1
		served = -1
		hold = 0.0
		_gap = 0.0
		return
	_step_hang(delta, d)
	_step_wear(delta, rel)
	_since_draw += delta
	if (d < SHOW and Masques.can_wear()) and _since_draw >= 1.0 / 15.0:
		_since_draw = 0.0
		queue_redraw()


## Accrochage : un masque après l'autre, tant que le héros est à la Graine.
func _step_hang(delta: float, d: float) -> void:
	if hanging != "":
		hang_t += delta
		_redraw_stone(where[hanging][0])
		if hang_t >= HANG:
			_redraw_stone(where[hanging][0])
			hanging = ""
			_gap = GAP
			_after_hang()
		return
	_gap = maxf(0.0, _gap - delta)
	if _gap > 0.0 or d > VISIT:
		return
	var todo := Masques.to_hang()
	if todo.is_empty():
		return
	hang(str(todo[0]))


## Accroche un masque ramassé (drapeau aussitôt : une sauvegarde pendant l'animation le garde).
func hang(id: String) -> void:
	Game.flags[Masques.PREFIX + id + "_pierre"] = true
	hanging = id
	hang_t = 0.0
	Sfx.play("ramasse", sanct.position)


## Après un accrochage : la greffe à cinq, l'éclat à dix.
func _after_hang() -> void:
	Sfx.play("graine_motif", sanct.position)
	var n := Masques.hung_count()
	if n >= int(Masques.value("greffe_a", 5)) and not Game.flags.get(Masques.GRAFT_FLAG, false):
		Game.flags[Masques.GRAFT_FLAG] = true
		var g := str(Masques.value("greffe", ""))
		var at: Vector2 = sanct.position + Vector2(0, 105)
		if main.has_method("drop_graft") and not Game.has_graft(g):
			main.drop_graft(at, g)
		if main.get("fx") != null:
			main.fx.ring(at, 12.0, 120.0, 0.7, Art.c("or"), 4.0)
		Sfx.play("floraison", at)
	if Masques.can_wear() and n == int(Masques.value("porter_a", 10)) and Masques.to_hang().is_empty():
		if main.get("fx") != null:
			main.fx.ring(sanct.position, 30.0, 200.0, 1.0, Art.c("or"), 5.0)
		if main.has_method("revive"):
			main.revive(sanct.position, 160.0, Art.c("or"), 0.8)
	if main.has_method("request_autosave"):
		main.request_autosave()


## Porter : se tenir HOLD s devant une pierre. Masques de la pierre puis masque du build, en boucle.
func _step_wear(delta: float, rel: Vector2) -> void:
	if not Masques.can_wear():
		spot = -1
		hold = 0.0
		return
	var at := -1
	for i in stones_with_masks():
		if rel.distance_to(spot_pos(i)) < SPOT_R:
			at = i
	if at != spot:
		spot = at
		hold = 0.0
	if at < 0:
		served = -1
		return
	if served == at:
		return
	hold += delta
	if hold >= HOLD:
		served = at
		hold = 0.0
		wear_next(at)


## Masque suivant de la pierre i : ses masques dans l'ordre des crochets, puis celui du build.
func wear_next(i: int) -> String:
	var ms := masks_on(i).filter(func(id): return Masques.hung(id))
	var cur := Masques.worn()
	var k := ms.find(cur)
	var next := ""
	if k < 0:
		next = str(ms[0]) if not ms.is_empty() else ""
	elif k + 1 < ms.size():
		next = str(ms[k + 1])
	wear(next)
	return next


## Porte le masque d'avant id ("" : rend le masque du build). Apparence seulement ; choix sauvegardé.
func wear(id: String) -> void:
	var before := Masques.worn()
	Game.flags[Masques.WORN_FLAG] = id
	for i in Lieux.STONES:
		_redraw_stone(i)
	if main.get("player") != null and main.player.has_method("refresh_look"):
		main.player.refresh_look()
	var col: Color = Dessin.glow_color(id) if id != "" else Art.ec("seve", "clair")
	if main.get("fx") != null:
		main.fx.ring(main.player.position, 8.0, 70.0, 0.6, col, 3.0)
	Sfx.play("noeud" if id != "" else "seve", main.player.position)
	if before != id and main.has_method("request_autosave"):
		main.request_autosave()


func _redraw_stone(i: int) -> void:
	if i >= 0 and i < hooks.size() and is_instance_valid(hooks[i]):
		hooks[i].queue_redraw()


# --- Dessin ---

## Places devant les pierres (au sol) : seulement quand les dix masques sont accrochés.
func _draw() -> void:
	if not Masques.can_wear() or main == null or main.get("player") == null:
		return
	var rel: Vector2 = main.player.position - sanct.position
	if rel.length() > SHOW:
		return
	var worn := Masques.worn()
	for i in stones_with_masks():
		var p := spot_pos(i)
		var near := Prompt.nearness(rel.distance_to(p), SPOT_R)
		var col: Color = Dessin.glow_color(masks_on(i)[0])
		if masks_on(i).has(worn):
			col = Art.ec("seve", "clair")
		draw_set_transform(p, 0.0, Vector2(1.0, 0.6))
		draw_arc(Vector2.ZERO, SPOT_R, 0.0, TAU, 28, Color(col, 0.18 + 0.12 * sin(t * 1.7 + i)), 1.6, true)
		Prompt.draw(self, SPOT_R, (hold / HOLD) if spot == i and served != i else 0.0, t, near * 0.8, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Masques accrochés à la pierre i (hook : pied de la pierre) : un lien de fibre noué autour de la pierre,
## sous le signe du gardien, et le masque qui pend contre elle (deux côte à côte s'il y en a deux). Le
## masque porté laisse son lien vide.
func draw_hook(c: CanvasItem, i: int) -> void:
	var lean: float = sanct.stone_lean(i)
	var hh := Lieux.stone_height(i)
	var worn := Masques.worn()
	var ms := masks_on(i).filter(func(id): return Masques.hung(id) or id == hanging)
	if ms.is_empty():
		return
	# Le lien autour de la pierre.
	var band := hh * 0.42
	var half := hh * 0.34 * 0.62
	var bl := Vector2(-half + lean * band, -band + 1.0)
	var br := Vector2(half + lean * band, -band - 1.0)
	c.draw_line(bl, br, Art.c("contour"), 2.2, true)
	c.draw_line(bl, br, Color("b89a6a"), 1.1, true)
	for n in ms.size():
		var id: String = ms[n]
		var x := 0.0 if ms.size() == 1 else (-7.5 if n == 0 else 8.0)
		var y := hh * 0.2 - (0.0 if n == 0 else 2.0)
		var knot := Vector2(x * 0.5 + lean * band, -band)
		c.draw_circle(knot, 1.6, Art.c("contour"))
		if id == worn:
			# Lien vide : un brin qui pend.
			c.draw_line(knot, knot + Vector2(0.5, 7.0), Color(Art.c("contour"), 0.8), 1.0, true)
			continue
		var k := 1.0
		var swing := 0.0
		if id == hanging:
			k = clampf(hang_t / HANG, 0.0, 1.0)
			swing = 0.35 * (1.0 - k) * sin(k * 14.0)
		var drop := (1.0 - Anim.ease_out(k)) * 26.0
		var mc := Vector2(x + lean * y, -y - HUNG_R - drop)
		var xf := Transform2D(swing, Vector2.ONE, 0.0, knot)
		var local := mc - knot
		for sd in [-1.0, 1.0]:
			c.draw_line(knot, knot + (local + Vector2(sd * HUNG_R * 0.65, -HUNG_R * 0.55)).rotated(swing), Color(Art.c("contour"), 0.85), 1.0, true)
		Dessin.draw(c, xf, local, HUNG_R, id, {"t": t, "glow": 0.3})

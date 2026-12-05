## Trouvaille du marais « Le rond qui chante » : cinq champignons autour d'une mare chantent chacun une note de la gamme de la zone ; celui du centre rejoue une phrase à l'approche, la rejouer en marchant sur eux fait lever un tronc creux.
##
## Entrée (regions/spore.json › curiosites) : {"sorte": "rond", "phrase": [indices des champignons, 0 à 4],
## "ecoute" (px : le centre chante quand le héros entre dans ce rayon)}. Les champignons du cercle vont du
## grave à l'aigu dans le sens des aiguilles d'une montre, en partant du haut ; leurs notes sont des degrés
## de la gamme de la zone (harmony.gd : tonique, tierce, quarte, quinte, septième du mode du marais).
## Marcher sur un champignon le fait chanter ; une fausse note éteint tout le rond, et le centre rechante.
## Pour qui n'entend pas : le centre prend la teinte du champignon qu'il chante et lui envoie une spore.
extends Curiosite

const Harmony = preload("res://scripts/harmony.gd")
const Decor = preload("res://scripts/world_art/decor.gd")
const DecorCompose = preload("res://scripts/world_bake/decor_compose.gd")
const O = preload("res://scripts/world_art/outils.gd")

## Son d'une note (synth.gd, une seule note de marimba sur la tonique du marais).
const SOUND := "spore_rond"
## Degrés du mode pris pour les cinq champignons (rangs dans la gamme : 1, 3, 4, 5, 7).
const DEGREES := [0, 2, 3, 4, 6]
## Le cercle (ellipse vue de trois quarts) et la mare.
const RING := Vector2(200.0, 120.0)
const POOL := Vector2(104.0, 54.0)
## Taille des champignons (decor.gd › champignon) : du cercle, du centre.
const SIZE_RING := 0.5
const SIZE_CENTER := 0.68
## Un pas sur le champignon (px du pied).
const TOUCH := 38.0
## Écart entre deux notes de la phrase, silence avant de la rechanter, durée du rond éteint.
const NOTE_GAP := 0.62
const REPLAY := 9.0
const WAIT_INPUT := 7.0
const DARK_TIME := 1.8
## Le héros qui s'éloigne au-delà de ce rayon remet la phrase à zéro.
const LEAVE := 560.0
## Durée de la levée du tronc creux.
const RISE_TIME := 2.2

## Phrase à rejouer (indices des champignons) et où on en est.
var phrase: Array = [2, 4, 3, 1, 0]
var progress := 0
## « attente », « chant » (le centre chante), « ecoute » (au héros), « eteint » (fausse note).
var state := "attente"
var timer := 0.0
var sung := 0
var idle := 0.0
## Lueur de chaque champignon du cercle (0 → 1) et du centre, teinte du centre.
var glow: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var held: Array = [false, false, false, false, false]
var center_glow := 0.0
var center_col := Color.WHITE
var dark := 0.0
## Le héros est sur ce champignon (un pas ne compte qu'en y entrant).
var inside: Array = [false, false, false, false, false]
## Spores qui volent du centre vers un champignon : [départ (0 → 1), indice].
var motes: Array = []
## Levée du tronc (0 → 1).
var rise := 0.0
## Notes jouées (demi-tons au-dessus de la tonique), lues par les tests.
var notes_played: Array = []
var etat := "fletri"
var _etat_timer := 0.0
var _fond: Node2D
var _player: AudioStreamPlayer


func setup() -> void:
	var p = data.get("phrase", phrase)
	if p is Array and not p.is_empty():
		phrase = p.map(func(i): return clampi(int(i), 0, 4))
	_fond = Fond.new()
	_fond.rond = self
	_fond.show_behind_parent = true
	add_child(_fond)
	_update_etat()


## Pied du champignon i du cercle (local), du haut dans le sens des aiguilles d'une montre.
static func ring_pos(i: int) -> Vector2:
	var a := -PI * 0.5 + TAU * i / 5.0
	return Vector2(cos(a) * RING.x, sin(a) * RING.y)


## Teinte de chaque note (éléments de la charte, du grave à l'aigu).
static func note_color(i: int) -> Color:
	return Art.ec(["poison", "vent", "seve", "lumiere", "epine"][i % 5], "clair")


## Demi-tons au-dessus de la tonique de la zone pour le champignon i.
static func interval(i: int) -> int:
	var h := Harmony.region("spore")
	var mode: Array = Harmony.MODES.get(str(h["mode"]), Harmony.MODES["eolien"])
	return int(mode[DEGREES[i % 5] % mode.size()])


## Classe de hauteur (do = 0) de la note du champignon i.
static func pitch_class(i: int) -> int:
	return posmod(int(Harmony.region("spore")["tonic"]) + interval(i), 12)


func tick(delta: float, dist: float) -> void:
	_fade(delta)
	_update_etat_slow(delta)
	timer -= delta
	var listen := float(data.get("ecoute", 300.0))
	if dist > LEAVE:
		progress = 0
		_unhold()
		if state != "eteint":
			state = "attente"
		timer = minf(timer, 0.0)
	_steps()
	match state:
		"attente":
			if dist < listen and timer <= 0.0:
				_start_phrase()
		"chant":
			if timer <= 0.0:
				if sung >= phrase.size():
					state = "ecoute"
					idle = 0.0
				else:
					_sing_center(int(phrase[sung]))
					sung += 1
					timer = NOTE_GAP
		"ecoute":
			idle += delta
			if idle > (WAIT_INPUT if progress > 0 else REPLAY) and dist < listen * 1.6:
				progress = 0
				_unhold()
				_start_phrase()
		"eteint":
			if timer <= 0.0:
				state = "attente"
				timer = 0.6
	if state != "attente" or center_glow > 0.01 or not motes.is_empty() or dark > 0.0:
		Redessin.une_fois(self)


## Pas du héros sur les champignons du cercle.
func _steps() -> void:
	if main == null or main.get("player") == null:
		return
	var hp: Vector2 = main.player.position - position
	for i in 5:
		var on := hp.distance_to(ring_pos(i)) < TOUCH
		if on and not inside[i]:
			_step_on(i)
		inside[i] = on


## Le héros marche sur le champignon i : il chante ; juste, la phrase avance ; faux, tout s'éteint.
func _step_on(i: int) -> void:
	if state == "eteint":
		return
	_sing(i, position + ring_pos(i))
	glow[i] = 1.0
	_puff(position + ring_pos(i), note_color(i), 2)
	if state == "chant":
		state = "ecoute"
	idle = 0.0
	if int(phrase[progress]) == i:
		held[i] = true
		progress += 1
		if progress >= phrase.size():
			solve(position + Vector2(0, -POOL.y - 34.0))
	else:
		_fail()


func _fail() -> void:
	state = "eteint"
	timer = DARK_TIME
	dark = 1.0
	progress = 0
	_unhold()
	for i in 5:
		glow[i] = 0.0
	center_glow = 0.0
	Sfx.play("spore_piege", position)
	if main != null and main.get("world_fx") != null:
		main.world_fx.react("blast", position, 0.6)


func _unhold() -> void:
	for i in 5:
		held[i] = false


func _start_phrase() -> void:
	state = "chant"
	sung = 0
	timer = 0.35
	progress = 0
	_unhold()


## Le centre chante la note i : il prend sa teinte et envoie une spore vers le champignon.
func _sing_center(i: int) -> void:
	_sing(i, position)
	center_glow = 1.0
	center_col = note_color(i)
	motes.append([t, i])


func _sing(i: int, at: Vector2) -> void:
	notes_played.append(interval(i))
	if not Sfx.enabled or not Sfx.has_sound(SOUND):
		return
	if _player == null:
		_player = AudioStreamPlayer.new()
		_player.bus = Sfx.BUS
		add_child(_player)
	var st = Sfx.streams[SOUND]
	_player.stream = st[0] if st is Array else st
	# Le son est rendu sur la tonique du marais : la note est un degré exact de la gamme de la zone.
	var base := posmod(roundi(Harmony.midi(370.0)), 12)
	var semis := interval(i) + posmod(int(Harmony.region("spore")["tonic"]) - base + 6, 12) - 6
	_player.pitch_scale = pow(2.0, semis / 12.0)
	var d := 0.0
	if is_instance_valid(Sfx.listener):
		d = Sfx.listener.global_position.distance_to(at)
	_player.volume_db = -14.0 * d / Sfx.HEARING - 2.0
	_player.play()


func _fade(delta: float) -> void:
	for i in 5:
		var floor_v := 0.45 if held[i] else 0.0
		glow[i] = maxf(floor_v, glow[i] - delta * 1.6) if glow[i] > floor_v else floor_v
	center_glow = maxf(0.0, center_glow - delta * 1.8)
	dark = maxf(0.0, dark - delta / DARK_TIME)
	motes = motes.filter(func(m): return t - float(m[0]) < 0.6)


func _puff(at: Vector2, col: Color, n: int) -> void:
	if main == null or main.get("world_fx") == null or main.world_fx.get("life") == null:
		return
	var life = main.world_fx.life
	for k in n:
		var v := Vector2(life.rng.randf_range(-16.0, 16.0), life.rng.randf_range(-6.0, 4.0))
		life.add_bit("spore", at + Vector2(life.rng.randf_range(-6.0, 6.0), 0.0), 40.0, v, 14.0, Color(col.lightened(0.4), 0.8), 0.7, 2.2, 0.6)


func _update_etat_slow(delta: float) -> void:
	_etat_timer -= delta
	if _etat_timer <= 0.0:
		_etat_timer = 1.0
		_update_etat()


## Le rond suit la terre : flétri tant que la vie n'a pas repris autour de la mare.
func _update_etat() -> void:
	var e := "fletri"
	if done or (main != null and main.get("ground") != null and main.ground.life_at(position) > 0.45):
		e = "ravive"
	if e != etat:
		etat = e
		if _fond != null:
			Redessin.une_fois(_fond)


func on_solved() -> void:
	state = "leve"
	for i in 5:
		held[i] = true
		glow[i] = 1.0
	center_glow = 1.0
	center_col = Art.c("butin")
	_update_etat()
	set_process(true)
	Sfx.play("spore_flaque", position)
	if main != null and main.get("world_fx") != null and main.world_fx.get("life") != null:
		main.world_fx.life.splash(position + Vector2(0, -POOL.y * 0.6), 1.2)


func restore() -> void:
	state = "leve"
	rise = 1.0
	for i in 5:
		held[i] = true
		glow[i] = 0.45
	_update_etat()


func _process(delta: float) -> void:
	if done and rise < 1.0:
		rise = minf(1.0, rise + delta / RISE_TIME)
		_fade(delta)
		if _fond != null:
			Redessin.une_fois(_fond)
		Redessin.une_fois(self)
		if main != null and main.get("world_fx") != null and main.world_fx.get("life") != null and int(rise * 30.0) % 6 == 0:
			main.world_fx.life.add_mark("ride", position + Vector2(randf_range(-30, 30), -POOL.y * 0.5), 0.8, Art.mc("spore", "ravive", "eau"), 0.6, 0.9)


# --- Dessin ---

## Lueurs, spores qui volent et rond éteint, au-dessus des champignons (redessiné quand ça bouge).
func _draw() -> void:
	var a := 1.0 - 0.75 * dark
	for i in 5:
		var top := ring_pos(i) + Vector2(0, -Decor.HEIGHT["champignon"] * SIZE_RING * 0.8)
		var g: float = glow[i]
		if g > 0.01:
			var c := note_color(i)
			draw_circle(top, 26.0 * (0.6 + 0.4 * g), Color(c, 0.16 * g))
			draw_circle(top, 13.0, Color(c.lightened(0.3), 0.28 * g))
		if dark > 0.0:
			draw_circle(top + Vector2(0, 4), 18.0, Color(Art.c("contour"), 0.35 * dark))
	var ctop := Vector2(0, -Decor.HEIGHT["champignon"] * SIZE_CENTER * 0.8)
	if center_glow > 0.01:
		draw_circle(ctop, 34.0, Color(center_col, 0.18 * center_glow * a))
		draw_circle(ctop, 16.0, Color(center_col.lightened(0.35), 0.35 * center_glow * a))
	for m in motes:
		var k := clampf((t - float(m[0])) / 0.6, 0.0, 1.0)
		var to := ring_pos(int(m[1])) + Vector2(0, -Decor.HEIGHT["champignon"] * SIZE_RING * 0.8)
		var p := ctop.lerp(to, Anim.ease_out(k)) + Vector2(0, -sin(k * PI) * 30.0)
		var c := note_color(int(m[1]))
		draw_circle(p, 6.0, Color(c, 0.25 * (1.0 - k * 0.5)))
		draw_circle(p, 2.6, Color(c.lightened(0.5), 0.9 * (1.0 - k * 0.5)))
	if dark > 0.0:
		draw_circle(ctop + Vector2(0, 6), 24.0, Color(Art.c("contour"), 0.3 * dark))


## Mare, champignons et tronc creux : dessinés une fois, repris quand l'état de la terre change.
class Fond extends Node2D:
	var rond

	func _draw() -> void:
		var e: String = rond.etat
		var m := DecorCompose.Etat.new()
		m.region = "spore"
		m.etat = e
		_pool(e)
		_fairy_ring(e)
		if rond.rise > 0.0:
			_trunk(e, rond.rise)
		# Du fond vers l'avant : les champignons du haut d'abord.
		var order := [0, 1, 4, 2, 3]
		var drawn_center := false
		for i in order:
			var p: Vector2 = rond.ring_pos(i)
			if p.y > 0.0 and not drawn_center:
				drawn_center = true
				_center(m)
			Decor.draw(self, {"kind": "champignon", "at": p, "size": SIZE_RING, "seed": 4100 + i * 37, "flip": i % 2 == 0}, m)
		if not drawn_center:
			_center(m)

	## Rond de sorcière : un anneau d'herbe plus sombre et de petits chapeaux qui relie les cinq champignons.
	func _fairy_ring(e: String) -> void:
		var grass: Color = Art.mc("spore", e, "touffe_2")
		var spot: Color = Art.mc("spore", e, "cendre") if e == "fletri" else Art.mc("spore", "ravive", "lueur")
		var pts := PackedVector2Array()
		for i in 49:
			var a := TAU * i / 48.0
			pts.append(Vector2(cos(a) * RING.x, sin(a) * RING.y))
		draw_polyline(pts, Color(grass, 0.5), 9.0, true)
		draw_polyline(pts, Color(grass.darkened(0.2), 0.45), 3.0, true)
		for i in 30:
			var a := TAU * (i + 0.5) / 30.0 + 0.07 * sin(i * 2.3)
			var p := Vector2(cos(a) * RING.x, sin(a) * RING.y) + Vector2(0, 3.0 * sin(i * 1.7))
			draw_circle(p, 2.2, Color(spot, 0.7))
			draw_circle(p + Vector2(-0.6, -0.6), 1.0, Color(spot.lightened(0.3), 0.8))

	func _center(m) -> void:
		# Îlot de mousse au milieu de la mare, le sixième champignon dessus.
		var moss: Color = Art.mc("spore", m.etat, "touffe")
		O.poly(self, O.blob(Vector2(0, 2), 30.0, 12.0, 3.0, 0.2, 18), moss.darkened(0.15))
		Decor.draw(self, {"kind": "champignon", "at": Vector2.ZERO, "size": SIZE_CENTER, "seed": 4099, "flip": false}, m)

	func _pool(e: String) -> void:
		var water: Color = Art.mc("spore", e, "eau")
		var shine: Color = Art.mc("spore", e, "eau_reflet")
		var rim := O.blob(Vector2.ZERO, POOL.x + 10.0, POOL.y + 7.0, 11.0, 0.12, 30)
		O.poly(self, rim, Art.mc("spore", e, "sol_sombre"))
		var pts := O.blob(Vector2.ZERO, POOL.x, POOL.y, 7.0, 0.1, 30)
		O.poly(self, pts, water)
		Art.outline(self, pts, Color(Art.c("contour"), 0.55), Art.TRAIT_FIN)
		for k in 3:
			var c := Vector2(-POOL.x * 0.35 + k * 22.0, -POOL.y * 0.35 + k * 6.0)
			draw_arc(c, 14.0 + k * 4.0, PI * 1.1, PI * 1.6, 8, Color(shine, 0.55), 1.2, true)
		# Roseaux au bord.
		var m := DecorCompose.Etat.new()
		m.region = "spore"
		m.etat = e
		Decor.draw(self, {"kind": "roseaux", "at": Vector2(POOL.x + 4.0, -6.0), "size": 0.55, "seed": 4200, "flip": false}, m)
		Decor.draw(self, {"kind": "roseaux", "at": Vector2(-POOL.x - 2.0, 4.0), "size": 0.45, "seed": 4201, "flip": true}, m)

	## Tronc creux qui sort de l'eau au fond de la mare (k : 0 → 1).
	func _trunk(e: String, k: float) -> void:
		var bois: Dictionary = Art.mc("spore", e, "bois")
		var base := Vector2(0, -POOL.y * 0.55)
		var h := 78.0 * Anim.ease_out_back(k, 1.2)
		var w := 30.0
		var body := PackedVector2Array([base + Vector2(-w - 6, 4), base + Vector2(-w, -h), base + Vector2(w, -h - 4), base + Vector2(w + 6, 4)])
		O.part(self, body, bois, 1.5, 1.0, 0.4)
		# Ouverture du creux (côté du héros) et bord du haut.
		O.poly(self, O.Ink.oval(base + Vector2(0, -h * 0.42), w * 0.45, h * 0.28, 16), Art.c("contour").lightened(0.06))
		O.part(self, O.Ink.oval(base + Vector2(0, -h - 2), w, 8.0, 18), {"clair": bois["reflet"], "ombre": bois["clair"]}, 1.2, 1.0, 0.0)
		draw_arc(base + Vector2(0, -h - 2), w * 0.55, 0, TAU, 14, Color(bois["ombre"], 0.8), 1.0, true)
		# Eau qui ruisselle et mousse.
		var water: Color = Art.mc("spore", e, "eau_reflet")
		for i in 4:
			var x := -w * 0.7 + i * w * 0.45
			draw_line(base + Vector2(x, -h * 0.9), base + Vector2(x + 2, -h * 0.3), Color(water, 0.5 * (1.0 - k * 0.6)), 1.2, true)
		O.poly(self, O.blob(base + Vector2(-w * 0.3, -h + 2), w * 0.5, 6.0, 2.0, 0.3, 14), Art.mc("spore", e, "touffe"))

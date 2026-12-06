## Masque d'avant posé dans le monde (masques.gd) : un masque fendu de Porte-Graine d'avant, à demi couché dans l'herbe ou la terre, qui luit faiblement par sa fente ; ramassé au contact, sans récompense propre.
extends Node2D

const Dessin = preload("res://scripts/creature_art/heros/masques_avant.gd")

## Rayon du masque couché (px du monde).
const R := 11.0
## Redessiné au plus REDRAW fois par seconde, seulement si le héros est à moins de NEAR px.
const REDRAW := 12.0
const NEAR := 900.0
## Envol après le ramassage (s).
const RISE := 0.9

var main
var id := ""
var region := ""
## Étage (0 en surface, 4 au fond).
var etage := 0
## Drapeau sans lequel le masque n'apparaît pas (le fond : fond_vaincu).
var after := ""
var taken := false
var t := 0.0
## Temps depuis le ramassage (envol), < 0 tant qu'il est au sol.
var rise := -1.0
var _since_draw := 1.0
## Relecture des drapeaux (pris ailleurs, « apres ») toutes les CHECK s.
const CHECK := 0.25
var _check := 0.0


func _ready() -> void:
	add_to_group(Masques.GROUP)
	taken = Masques.found(id)
	visible = not taken and _open()


func _open() -> bool:
	return after == "" or bool(Game.flags.get(after, false))


func _contact() -> float:
	return float(Masques.value("contact", 34.0))


func _physics_process(delta: float) -> void:
	t += delta
	if rise >= 0.0:
		rise += delta
		modulate.a = 1.0 - pow(clampf(rise / RISE, 0.0, 1.0), 2.0)
		queue_redraw()
		if rise >= RISE:
			rise = -1.0
			visible = false
			modulate.a = 1.0
		return
	if taken:
		# Pris : plus rien à faire (le banc de performance part de la Graine, les masques sont loin).
		set_physics_process(false)
		return
	_check -= delta
	if _check <= 0.0:
		_check = CHECK
		if Masques.found(id):
			# Partie chargée, ou masque pris ailleurs (tests) : il n'est plus là.
			taken = true
			visible = false
			return
		visible = _open()
	if not visible or main == null or main.get("player") == null:
		return
	var d: float = main.player.position.distance_to(position)
	_since_draw += delta
	if d < NEAR and _since_draw >= 1.0 / REDRAW:
		_since_draw = 0.0
		queue_redraw()
	if d < _contact():
		take()


## Ramasse le masque : drapeau, son, petit anneau ; il s'élève et s'efface.
func take() -> void:
	if taken:
		return
	taken = true
	Game.flags[Masques.PREFIX + id] = true
	SteamBridge.note_collection()
	rise = 0.0
	Sfx.play("greffe", position)
	if main != null:
		if main.get("fx") != null:
			main.fx.ring(position, 10.0, 90.0, 0.6, Dessin.glow_color(id), 3.0)
		if main.has_method("request_autosave"):
			main.request_autosave()
	queue_redraw()


func _draw() -> void:
	if rise >= 0.0:
		# Envol : il se redresse, monte et pâlit.
		var k := clampf(rise / RISE, 0.0, 1.0)
		var e := Anim.ease_out(k)
		var xf := Transform2D(0.0, Vector2.ONE * (1.0 + 0.3 * e), 0.0, Vector2(0, -50.0 * e))
		Dessin.draw(self, xf, Vector2.ZERO, R, id, {"t": t, "glow": 0.6 + 0.4 * e})
		return
	# Ombre, puis le masque couché sur le dos, un peu de biais, à demi pris dans le sol.
	draw_circle(Vector2(0, 3), R * 1.1, Color(Art.c("contour"), 0.18))
	var tilt := -0.5 + 0.15 * sin(hash(id) % 7)
	var xf := Transform2D(tilt, Vector2(1.0, 0.62), 0.0, Vector2(0, -2))
	Dessin.draw(self, xf, Vector2.ZERO, R, id, {"t": t, "glow": 0.25 + 0.2 * maxf(0.0, sin(t * 1.3))})
	# Quelques brins devant (herbe en surface, radicelles dans les étages) : il est caché, pas exposé.
	var blade := Color("5e8a36") if etage == 0 else Color("5e4430")
	for i in 5:
		var x := -R * 1.1 + i * R * 0.55
		var h := R * (0.6 + 0.35 * ((i * 37) % 5) / 4.0)
		draw_line(Vector2(x, R * 0.45), Vector2(x + R * 0.15 * sin(t * 1.1 + i), R * 0.45 - h), Color(blade, 0.85), 1.4, true)

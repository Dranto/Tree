## Pierre de rejeu : une pierre levée posée près du sanctuaire voisin d'une arène de boss. Une fois le
## boss vaincu, s'y tenir REPLAY_HOLD secondes relance le combat (boss_arena.start_replay) : même boss,
## même morceau, cycle courant. Le rejeu ne touche pas la partie (Game.replay) et n'a pas de classement :
## seule la durée est affichée (barre du boss, annonce de fin ; ici, le temps du dernier rejeu ou, à
## défaut, une durée indicative « boss › replay › minutes » à régler). La pierre porte cinq pétales
## gravés : ceux du meilleur rejeu gagné sont remplis (replay_score.gd, gardé dans un drapeau).
##
## Invisible tant que le boss n'est pas vaincu. Posée par main.gd (_place_replay_stones).
extends Node2D

const Prompt = preload("res://scripts/prompt.gd")
const Lieux = preload("res://scripts/world_art/lieux.gd")
const BossArena = preload("res://scripts/boss_arena.gd")
const ReplayScore = preload("res://scripts/replay_score.gd")

## Rayon où se tenir, secondes à y passer.
const RADIUS := 46.0
const REPLAY_HOLD := 1.6
const DECAY := 1.0

var main
var arena
var progress := 0.0
var t := 0.0
var frozen := false


func title() -> String:
	return Loc.t("Rejouer %s") % Loc.data(arena.boss_name)


## Ligne de durée sous le titre : le dernier rejeu, sinon l'ordre de grandeur annoncé par les données.
func duration_text() -> String:
	if arena.replay_last > 0.0:
		return Loc.t("dernier rejeu : %s") % BossArena.clock(arena.replay_last)
	return Loc.t("environ %d min") % int(arena.replay_data().get("minutes", 3))


func _active() -> bool:
	return arena != null and arena.can_replay()


func _physics_process(delta: float) -> void:
	if frozen or not _active():
		progress = 0.0
		return
	var near: bool = main.player.position.distance_squared_to(position) < RADIUS * RADIUS and main.player.hp > 0.0
	if near:
		progress += delta
		if progress >= REPLAY_HOLD:
			progress = 0.0
			Sfx.play("floraison", position)
			arena.start_replay(position + Vector2(0, 30))
	else:
		progress = maxf(0.0, progress - delta * DECAY)


## La pierre et son texte, dans le calque trié en profondeur (main.actors_layer) : le héros passe
## devant ou derrière. La dalle et l'invite restent au sol (ce nœud).
class Body extends Node2D:
	var stone

	func _draw() -> void:
		stone.draw_body(self)


var body: Node2D


func _ready() -> void:
	body = Body.new()
	body.stone = self
	body.name = "PierreDeRejeu"  # i18n: non (nom de nœud)
	var layer: Node = main.get("actors_layer") if main != null else null
	if layer != null:
		body.position = position
		layer.add_child(body)
	else:
		add_child(body)
	tree_exiting.connect(func(): if is_instance_valid(body) and body.get_parent() != self: body.queue_free())
	visible = false
	body.visible = false


func _process(delta: float) -> void:
	t += delta
	var vis: bool = arena != null and (_active() or arena.replaying)
	if visible != vis:
		visible = vis
		body.visible = vis
	if vis and main.player.position.distance_squared_to(position) < 1000.0 * 1000.0:
		queue_redraw()
		body.queue_redraw()


## Dalle et invite (au sol).
func _draw() -> void:
	if arena == null or not _active():
		return
	Lieux.sanct_dalle(self, arena.region, Vector2.ZERO, RADIUS + 6.0, true)
	var near: float = Prompt.nearness(main.player.position.distance_to(position), RADIUS)
	Prompt.draw(self, RADIUS, progress / REPLAY_HOLD, t, near, Art.c("danger"))


## Cinq pétales gravés en fleur sur la face de la pierre (à la place de la graine des pierres du
## sanctuaire) : les « won » premiers, ceux du meilleur rejeu, sont remplis d'encre de sève ; les autres
## restent des creux dans la pierre.
func draw_petals(ci: CanvasItem, c: Vector2, won: int) -> void:
	var st: Dictionary = Lieux.pierre(arena.region, true)
	var hollow := Color(st["ombre"].darkened(0.45), 0.85)
	var fill: Color = Art.mc("commun", "", "seve")
	var glow := 0.5 + 0.5 * sin(t * 2.4)
	if won > 0:
		ci.draw_circle(c, 10.0, Color(fill, 0.08 + 0.08 * glow))
	for i in ReplayScore.MAX:
		var a := TAU * i / ReplayScore.MAX - PI / 2.0
		var pc := c + Vector2.from_angle(a) * 5.2
		var pts := _petal(pc, a)
		if i < won:
			ci.draw_colored_polygon(pts, Color(fill, 0.9))
			ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(Art.c("contour"), 0.8), 0.9, true)
		else:
			ci.draw_polyline(pts + PackedVector2Array([pts[0]]), hollow, 1.0, true)
	ci.draw_circle(c, 1.3, hollow if won == 0 else Color(fill.lightened(0.3), 0.95))


## Un pétale en amande, long de 8 px, pointé vers l'extérieur (angle a).
static func _petal(pc: Vector2, a: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 10:
		var u := TAU * k / 10.0
		pts.append(pc + Vector2(cos(u) * 4.0, sin(u) * 2.1).rotated(a))
	return pts


## La pierre, plus haute que celles du sanctuaire, marquée d'une rose d'épines ; le titre et la durée
## s'affichent à l'approche.
func draw_body(ci: CanvasItem) -> void:
	if arena == null or not _active():
		return
	var rose := Art.c("danger")
	var pulse := 0.5 + 0.5 * sin(t * 2.2)
	Lieux.sanct_stone(ci, arena.region, Vector2(0, 6), 3, true, true, 0.0, false)
	draw_petals(ci, Lieux.rune_pos(Vector2(0, 6), 3), ReplayScore.best(Game.flags, arena.region))
	var c := Vector2(0, -54)
	ci.draw_circle(c, 15.0, Color(rose, 0.12 + 0.12 * pulse))
	for i in 5:
		var a := TAU * i / 5.0 - PI / 2.0 + t * 0.2
		ci.draw_arc(c + Vector2.from_angle(a) * 5.5, 5.5, a - 2.2, a + 2.2, 8, Color(Art.c("contour"), 0.9), Art.TRAIT + 1.4, true)
		ci.draw_arc(c + Vector2.from_angle(a) * 5.5, 5.5, a - 2.2, a + 2.2, 8, rose.lightened(0.2), Art.TRAIT, true)
	var near: float = Prompt.nearness(main.player.position.distance_to(position), RADIUS)
	if near > 0.05:
		var font := ThemeDB.fallback_font
		for line in [[title(), 16, 96.0], [duration_text(), 13, 78.0]]:
			var w := font.get_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[1]).x
			var pos := Vector2(-w / 2.0, -line[2] - 12.0)
			ci.draw_string_outline(font, pos, line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[1], 5, Color(Art.c("contour"), 0.9 * near))
			ci.draw_string(font, pos, line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[1], Color(0.96, 0.93, 0.82, near))

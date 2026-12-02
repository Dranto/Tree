## Veine de sève (jalon 11) : l'orientation sans texte. Un filet de gouttes de sève court sur le sol,
## du joueur vers le prochain lieu de l'aventure (Objectives.followed › target_pos : sanctuaire, Cœur,
## arène, région suivante, brèche de la finale). Les gouttes avancent vers la cible : on suit le
## courant. Dessinée sous les acteurs (main.gd), comme le repère de déplacement.
##
## - En combat (ennemi proche, siège d'un Cœur, boss), sous terre et pendant la fin, elle s'efface ;
##   elle se rallume doucement quand le calme revient.
## - Près de la cible, elle se raccourcit puis disparaît : on voit le lieu. Sauf vers la brèche de la
##   finale (ou le sceau de la démo), une fente étroite au pied de la graine, à côté du sanctuaire :
##   la veine coule jusque dedans (NEAR_BREACH) et ses dernières gouttes y tombent (jalon 14.5, un
##   testeur a cherché la fin cinq minutes autour de la graine).
## - Une fois la fin vue, elle mène au fruit de la graine, l'entrée du cycle suivant (New Game+).
## Couleur : Art.ec("seve", "clair"), la sève vivante.
##
## Appel d'un boss au loin (objectif à l'arrivée, 30/11) : tant que le début de son morceau monte
## (beat_pulse.gd › calling), les gouttes gonflent sur chaque temps, plus fort sur le premier : suivre la
## veine, c'est suivre la musique.
extends Node2D

const BeatPulse = preload("res://scripts/beat_pulse.gd")

## Longueur maximale du filet (pixels du monde) et écart entre deux gouttes.
const LENGTH := 520.0
const STEP := 26.0
## Le filet part à cette distance du joueur (il ne cache pas le héros).
const START := 46.0
## En deçà de cette distance de la cible, la veine s'efface : le lieu est à l'écran.
const NEAR := 260.0
## Vers la brèche : la veine s'efface seulement quand le joueur est presque dedans.
const NEAR_BREACH := 70.0
## Vers le fruit de la graine (New Game+) : la veine coule jusqu'à lui, comme vers la brèche.
const NEAR_FRUIT := 60.0
## Vitesse du courant (pixels par seconde) et ampleur de l'ondulation.
const FLOW := 70.0
const WAVE := 9.0
## Un ennemi à moins de cette distance du joueur : combat, la veine s'efface.
const FIGHT_NEAR := 380.0

var main
var t := 0.0
## Opacité actuelle (0 à 1) : monte et descend doucement.
var alpha := 0.0
var _target = null
var _check := 0.0
var _calm := true
## Distance d'effacement pour la cible actuelle (NEAR ou NEAR_BREACH).
var near := NEAR


func _ready() -> void:
	z_index = 0


## Faut-il montrer la veine maintenant ? (cible connue, pas de combat, pas trop près.)
func wanted() -> bool:
	if main == null or not is_instance_valid(main) or main.player == null:
		return false
	if _target == null or not _calm:
		return false
	return (_target as Vector2).distance_to(main.player.position) > near


func _process(delta: float) -> void:
	t += delta
	_check -= delta
	if main == null or not is_instance_valid(main) or main.player == null:
		return
	# La cible et le calme sont relus quatre fois par seconde (assez pour un filet qui suit).
	if _check <= 0.0:
		_check = 0.25
		var fruit = fruit_target()
		if fruit != null:
			# New Game+ : la fin vue, la veine mène au fruit de la graine (cycle_fruit.gd).
			_target = fruit
			near = NEAR_FRUIT
		else:
			var o := Objectives.followed()
			_target = Objectives.target_pos(o)
			near = NEAR_BREACH if breach_target(o) else NEAR
		_calm = _is_calm()
	# Un combat de boss ou un siège qui commence éteint la veine tout de suite.
	if main.in_boss_fight() or main.siege_heart() != null:
		_calm = false
		alpha = 0.0
	var goal := 1.0 if wanted() else 0.0
	alpha = move_toward(alpha, goal, delta * (0.8 if goal > alpha else 2.5))
	if alpha > 0.0 or visible:
		queue_redraw()


## Le fruit de la graine est mûr (fin de l'aventure vue, générique passé) : sa place, sinon null.
func fruit_target():
	var f = main.get("cycle_fruit")
	if f == null or not is_instance_valid(f) or not bool(Game.flags.get(Objectives.ENDING_SEEN, false)):
		return null
	if not f.ripe() or float(f.grown) < 1.0:
		return null
	# Fruit au fond (jalon 15) : à la surface, la veine mène au puits.
	var em = main.get("etage_map")
	if em != null and em.built <= 0 and Etages.ending_at_fond():
		return em.WELL
	return (f as Node2D).position


## L'objectif vise la brèche au pied de la graine (finale, ou sceau de la démo), pas l'arène dessous.
func breach_target(o: Dictionary) -> bool:
	var kind := str(o.get("target", {}).get("type", ""))
	if kind == "demo_seal":
		return true
	if kind != "finale":
		return false
	var f = main.get("finale")
	return f == null or not f.holds(main.player.position)


func _is_calm() -> bool:
	if main.in_boss_fight() or main.siege_heart() != null:
		return false
	if main.has_method("underground") and main.underground():
		return false
	# Après la fin, la veine ne mène plus qu'au fruit de la graine (New Game+).
	if bool(Game.flags.get(Objectives.ENDING_SEEN, false)) and fruit_target() == null:
		return false
	for e in main.enemies_near(main.player.position, FIGHT_NEAR):
		return false
	return true


func _draw() -> void:
	if alpha <= 0.01 or _target == null or main == null or main.player == null:
		return
	var from: Vector2 = main.player.position
	var to: Vector2 = _target
	var d := to - from
	var dist := d.length()
	if dist < 1.0:
		return
	var dir := d / dist
	var side := dir.orthogonal()
	var reach := minf(LENGTH, dist - near * 0.6)
	if reach <= START:
		return
	var col := Art.ec("seve", "clair")
	var deep := Art.ec("seve")
	# Gouttes qui avancent : chacune glisse de STEP par cycle, apparaît au départ et s'éteint au bout.
	var shift := fmod(t * FLOW, STEP)
	var s := START + shift
	var beat := 0.0
	if BeatPulse.calling():
		beat = maxf(BeatPulse.beat_env() * 0.6, BeatPulse.down_env()) * BeatPulse.strength()
	while s < reach:
		var k := (s - START) / (reach - START)
		# Fondu à l'entrée et à la sortie du filet.
		var fade := clampf(k * 4.0, 0.0, 1.0) * clampf((1.0 - k) * 3.0, 0.0, 1.0)
		var wave := sin(s * 0.022 - t * 1.6) * WAVE * (0.4 + k)
		var p := from + dir * s + side * wave
		var pulse := 0.8 + 0.2 * sin(t * 5.0 - s * 0.05)
		var a := alpha * fade * pulse
		var swell := 1.0 + BeatPulse.feel("veine", 0.7) * beat
		draw_circle(p, 9.0 * swell, Color(deep, (0.2 + 0.15 * beat) * a))
		draw_circle(p, 4.5 * swell, Color(col, 0.9 * a))
		draw_circle(p, 2.0 * swell, Color(1, 1, 0.92, 0.8 * a))
		s += STEP

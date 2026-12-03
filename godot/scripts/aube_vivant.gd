## Détails vivants des falaises de verre (région d'Aube, sans récompense) : les éclats de verre tintent dans la gamme sous le pas du héros, et des lucioles viennent tourner autour de sa lanterne quand il reste immobile.
##
## Posé par decor_falaise.gd › spawn (un nœud pour la région, enfant de la flore). Léger : une recherche
## d'éclats dans la grille du décor toutes les STEP_EVERY s, seulement quand le héros marche dans la
## région ; les lucioles ne se dessinent que pendant le repos. Le tintement (« aube_tinte ») est accordé
## sur la gamme de la zone par Sfx (harmony.gd).
extends Node2D

const Regions = preload("res://scripts/regions.gd")

## Recherche des éclats sous le pas : toutes les STEP_EVERY s, à moins de STEP_R px des pieds.
const STEP_EVERY := 0.08
const STEP_R := 20.0
## Un même éclat ne tinte qu'une fois tant qu'on ne l'a pas quitté ; deux tintements au plus par seconde.
const TINT_GAP := 0.45
## Lucioles : après REST_AFTER s de repos, LUCIOLES lucioles autour de la lanterne.
const REST_AFTER := 2.5
const LUCIOLES := 5

var flora
var region := "aube"
## Classe des éclats au sol (decor_falaise.gd › Shards), donnée par le décor.
var shard_class
var _clock := 0.0
var _since_tint := 1.0
var _last_shard = null
## Présence des lucioles (0 → 1) et leur temps propre.
var glow := 0.0
var _t := 0.0
## Tintements joués (tests).
var tints := 0


func _ready() -> void:
	z_index = 20
	set_process(true)


func _main():
	return flora.get_parent() if flora != null else null


func _physics_process(delta: float) -> void:
	_clock += delta
	_since_tint += delta
	if _clock < STEP_EVERY:
		return
	_clock = 0.0
	var m = _main()
	if m == null or m.get("player") == null:
		return
	var p = m.player
	if Regions.region_at(p.position) != region or float(p.get("walk")) < 0.2:
		_last_shard = null
		return
	var feet: Vector2 = p.position + Vector2(0, 10)
	var under = null
	for t in flora.decor_near(feet, STEP_R + 16.0):
		if shard_class != null and is_instance_of(t, shard_class):
			var off: Vector2 = t.position - feet
			if absf(off.x) < 16.0 * t.size + 4.0 and absf(off.y) < 8.0 * t.size + 4.0:
				under = t
				break
	if under != null and under != _last_shard and _since_tint >= TINT_GAP:
		_since_tint = 0.0
		tints += 1
		Sfx.play("aube_tinte", under.position)
	_last_shard = under


func _process(delta: float) -> void:
	_t += delta
	var m = _main()
	var want := 0.0
	if m != null and m.get("player") != null and m.get("world_fx") != null and not Settings.reduce_effects:
		if Regions.region_at(m.player.position) == region and float(m.world_fx.rest_t) > REST_AFTER:
			want = 1.0
	var was := glow
	glow = move_toward(glow, want, delta * (0.5 if want > 0.0 else 1.5))
	if glow > 0.0 or was > 0.0:
		queue_redraw()


## Lucioles d'or autour de la lanterne du héros : elles arrivent une à une et tournent lentement.
func _draw() -> void:
	if glow <= 0.0:
		return
	var m = _main()
	if m == null or m.get("player") == null:
		return
	var p = m.player
	var side: float = 1.0 if p.facing().x >= 0.0 else -1.0
	var lantern: Vector2 = p.position + Vector2(10.0 * side, -16.0)
	var col: Color = Art.MONDE["vivant"]["aube"]["luciole"]
	for i in LUCIOLES:
		var k := clampf(glow * LUCIOLES - i, 0.0, 1.0)
		if k <= 0.0:
			continue
		var a := _t * (0.5 + 0.13 * i) + i * TAU / LUCIOLES
		var r := (28.0 + 9.0 * sin(_t * 0.7 + i * 1.9)) * (0.6 + 0.4 * k) + (1.0 - k) * 60.0
		var q := lantern + Vector2(cos(a) * r, sin(a) * r * 0.6 - 4.0 * sin(_t * 1.3 + i))
		var blink := 0.55 + 0.45 * sin(_t * 3.1 + i * 2.3)
		draw_circle(q, 7.0, Color(col, 0.16 * blink * k))
		draw_circle(q, 3.2, Color(col, 0.35 * blink * k))
		draw_circle(q, 1.6, Color(col.lightened(0.5), 0.95 * blink * k))

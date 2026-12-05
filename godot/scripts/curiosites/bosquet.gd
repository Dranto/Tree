## Trouvaille de la forêt pétrifiée « Le bosquet qui reverdit » : quatre grands arbres de pierre autour d'une souche, reliés à elle par leurs racines ; chacun reprend ses feuilles quand la terre revit autour de lui (carte de vie de ground.gd), et quand les quatre ont reverdi, un fruit pousse sur la souche et tombe.
##
## Entrée de regions/racine.json › curiosites : « dist », « side » (le centre du bosquet), facultatifs
## « cercle » (px, rayon du cercle des arbres), « seuil » (vie moyenne du sol, 0 à 1, autour d'un arbre
## pour qu'il reverdisse). La terre revit en purifiant des Flétris tout autour (main.gd › ground.paint),
## ou par les compétences qui font fleurir. La vie des Cœurs n'arrive pas jusque-là.
extends Curiosite

const O = preload("res://scripts/world_art/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")
const DecorForet = preload("res://scripts/decor_foret.gd")

## Nombre d'arbres du bosquet.
const COUNT := 4
## Taille des arbres (les arbres ordinaires vont de 0,8 à 1,4).
const TREE_SIZE := 2.0
## Écart des points où la vie du sol est lue autour du pied d'un arbre (px).
const PROBE := 46.0
## Intervalle entre deux lectures de la vie (s).
const CHECK := 0.3
## Durée de la pousse du fruit avant sa chute (s).
const FRUIT_TIME := 1.8

## Les quatre arbres (DecorForet.StoneTree), rangés dans le calque trié du décor.
var trees: Array = []
## Pieds des arbres (repère local).
var feet: Array = []
## Instant où chaque arbre a reverdi (-1 : pas encore).
var woke: Array = []
## Pousse du fruit (0 à 1), -1 avant que les quatre aient reverdi.
var fruit := -1.0
var _check := 0.0
## Instant du dernier arbre réveillé (redessin seulement pendant sa lueur).
var _last_woke := -10.0


func setup() -> void:
	var rc := float(data.get("cercle", 150.0))
	for i in COUNT:
		var a := PI / 4.0 + i * TAU / COUNT
		feet.append(Vector2(cos(a) * rc, sin(a) * rc * 0.72))
		woke.append(-1.0)
	_clear_decor(rc + 70.0)
	var host: Node = self
	if main != null and main.get("flora") != null and main.flora.trees_parent != null:
		host = main.flora.trees_parent
	for i in COUNT:
		var tr := DecorForet.StoneTree.new()
		tr.size = TREE_SIZE
		tr.tree_seed = hash(id) + i * 7919
		tr.position = feet[i] if host == self else position + feet[i]
		tr.tall = 52.0 * TREE_SIZE * 0.8
		host.add_child(tr)
		trees.append(tr)
	tree_exiting.connect(_free_trees)


## Écarte les éléments du décor ordinaire posés dans le bosquet (les obstacles restent).
func _clear_decor(r: float) -> void:
	if main == null or main.get("flora") == null:
		return
	var fl = main.flora
	var solid: Array = fl.get("bushes") if fl.get("bushes") != null else []
	for tr in fl.trees.duplicate():
		if tr in solid or tr in fl.landmarks:
			continue
		if tr.position.distance_to(position) < r:
			fl.remove_tree(tr)


func _free_trees() -> void:
	for tr in trees:
		if is_instance_valid(tr) and tr.get_parent() != self:
			tr.queue_free()


func restore() -> void:
	for i in COUNT:
		woke[i] = 0.0
		if i < trees.size() and not trees[i].alive:
			trees[i].revive(false)
	fruit = -1.0
	Redessin.une_fois(self)


## Vie moyenne du sol autour du pied de l'arbre i (0 à 1).
func life_around(i: int) -> float:
	if main == null or main.get("ground") == null:
		return 0.0
	var foot: Vector2 = position + feet[i]
	var s: float = main.ground.life_at(foot)
	for k in 4:
		s += main.ground.life_at(foot + Vector2.from_angle(k * TAU / 4.0) * PROBE)
	return s / 5.0


func alive_count() -> int:
	var n := 0
	for w in woke:
		if w >= 0.0:
			n += 1
	return n


func tick(delta: float, _dist: float) -> void:
	if fruit >= 0.0:
		fruit = minf(1.0, fruit + delta / FRUIT_TIME)
		if fruit >= 1.0:
			solve(position + Vector2(0, -4))
		Redessin.une_fois(self)
		return
	_check -= delta
	if _check > 0.0:
		# La lueur d'ambre court le long d'une racine pendant 1,2 s après un réveil.
		if t - _last_woke < 1.3:
			Redessin.une_fois(self)
		return
	_check = CHECK
	var seuil := float(data.get("seuil", 0.55))
	var changed := false
	for i in COUNT:
		if woke[i] >= 0.0 or life_around(i) < seuil:
			continue
		woke[i] = t
		_last_woke = t
		changed = true
		if i < trees.size():
			trees[i].revive(true)
		var p: Vector2 = position + feet[i]
		Sfx.play("floraison", p, 0.9 + 0.08 * alive_count())
		if main != null and main.get("fx") != null:
			main.fx.ring(p, 14.0, 90.0, 0.7, Art.mc("racine", "ravive", "feuille"), 3.0)
	if alive_count() == COUNT:
		fruit = 0.0
		Sfx.play("floraison", position, 1.3)
	if changed:
		Redessin.une_fois(self)


# --- Dessin : la souche du milieu, les racines qui la relient aux arbres, le fruit ---

func _draw() -> void:
	var stone: Dictionary = Art.mc("racine", "fletri", "bois")
	var wood: Dictionary = Art.mc("racine", "ravive", "bois")
	var ink: Color = Art.mc("commun", "", "encre_decor")
	# Racines : de chaque pied vers la souche, pierre tant que l'arbre dort, bois dès qu'il a reverdi ;
	# une lueur d'ambre court le long de la racine juste après.
	for i in COUNT:
		var f: Vector2 = feet[i]
		var a := f * 0.88
		var b := f * 0.18
		var mid := a.lerp(b, 0.5) + f.orthogonal().normalized() * 9.0 * (1.0 if i % 2 else -1.0)
		var pts := O.curve(a, mid, b, 8)
		var alive: bool = woke[i] >= 0.0
		var pal: Dictionary = wood if alive else stone
		O.brush(self, pts, 7.5, ink, 0.1, 0.5)
		O.brush(self, pts, 6.0, pal["ombre"], 0.1, 0.5)
		O.brush(self, O.curve(a + Vector2(-0.8, -1.4), mid + Vector2(-0.8, -1.4), b, 8), 2.2, pal["clair"], 0.2, 0.6)
		if alive:
			var k := clampf((t - float(woke[i])) / 1.2, 0.0, 1.0)
			if k < 1.0:
				var q := a.lerp(b, k)
				draw_circle(q, 5.0 * (1.0 - k * 0.5), Color(Art.mc("racine", "ravive", "ambre"), 0.8 * (1.0 - k)))
			var mo: Dictionary = Art.mc("racine", "ravive", "mousse")
			O.poly(self, Ink.lumpy(mid + Vector2(0, -2), 7.0, 3.0, 10, 0.2, 5.0, float(i)), mo["clair"])
	# Souche du milieu : sa tranche aux cernes ; vivante dès que les quatre ont reverdi.
	var all := alive_count() == COUNT
	var sp: Dictionary = wood if all else stone
	O.cast_shadow(self, Vector2.ZERO, 46.0, 12.0, 0.3)
	var side := PackedVector2Array([Vector2(-22, -6), Vector2(-23, 4), Vector2(-12, 9), Vector2(12, 9), Vector2(23, 4), Vector2(22, -6)])
	O.part(self, side, sp, 1.4, 1.0, 0.4)
	O.poly(self, Ink.oval(Vector2(0, -6), 22.0, 8.0, 20), ink)
	O.poly(self, Ink.oval(Vector2(0, -6.5), 20.5, 7.0, 20), sp["reflet"].lerp(sp["clair"], 0.4))
	for k in 3:
		draw_arc(Vector2(0, -6.5), 5.0 + k * 5.0, 0.0, TAU, 18, Color(sp["ombre"], 0.55), 0.8, true)
	if done:
		# Une jeune pousse sur la souche, là où le fruit est tombé.
		var mo: Dictionary = Art.mc("racine", "ravive", "mousse")
		O.brush(self, PackedVector2Array([Vector2(0, -6), Vector2(1, -14), Vector2(-1, -20)]), 1.4, mo["ombre"], 0.0, 0.6)
		O.poly(self, Ink.leaf(Vector2(0, -15), -PI * 0.8, 9.0, 4.5, 0.1), mo["clair"])
		O.poly(self, Ink.leaf(Vector2(0, -18), -PI * 0.2, 8.0, 4.0, -0.1), mo["clair"])
	elif fruit >= 0.0:
		_draw_fruit(fruit)


## Le fruit : une tige qui sort de la souche, un fruit d'ambre qui gonfle, puis se détache.
func _draw_fruit(k: float) -> void:
	var mo: Dictionary = Art.mc("racine", "ravive", "mousse")
	var grow := clampf(k / 0.7, 0.0, 1.0)
	var stem_top := Vector2(0, -6 - 26.0 * grow)
	O.brush(self, PackedVector2Array([Vector2(0, -6), Vector2(2, -6 - 13.0 * grow), stem_top]), 1.8, mo["ombre"], 0.0, 0.5)
	O.poly(self, Ink.leaf(stem_top + Vector2(0, 4), -PI * 0.85, 8.0 * grow, 4.0 * grow, 0.1), mo["clair"])
	var r := 7.0 * Anim.pop(grow)
	if r < 0.5:
		return
	var p := stem_top + Vector2(0, r * 0.8)
	draw_circle(p + Vector2(0.6, 0.8), r + 1.2, Ink.encre())
	draw_circle(p, r, Art.mc("racine", "ravive", "veine"))
	draw_circle(p + Vector2(-r * 0.3, -r * 0.3), r * 0.45, Art.mc("racine", "ravive", "ambre"))
	draw_circle(p + Vector2(-r * 0.4, -r * 0.45), r * 0.18, Color(1, 1, 1, 0.6))

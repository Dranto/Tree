## Trouvaille « La bouture du Saule » (vallée des sources) : après le Saule exsangue, une bouture pousse près de son étang ; elle grandit d'un cran chaque fois que le héros revient à un sanctuaire ravivé de la vallée, et, grande, donne sa greffe ; au cycle suivant elle est déjà là, plus haute.
##
## Les crans : un par sanctuaire de la vallée (région « seve ») ravivé où le héros revient se tenir une
## fois la bouture sortie (drapeau « curio_<id>_<sanctuaire> »), CRANS en tout. Le sanctuaire lâche
## alors une lueur de sève, et la bouture boit (une goutte tombe sur elle, elle pousse d'un coup).
## Grande, elle se résout quand le héros vient à côté (PRES px).
## New Game+ : GARDE (gardé par Cycles d'un cycle à l'autre) compte les cycles où elle a donné sa
## greffe ; elle est alors là dès le début, plus haute, avec min(GARDE, 2) crans d'avance.
extends Curiosite

const DecorVallee = preload("res://scripts/decor_vallee.gd")
const O = preload("res://scripts/world_art/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")

const CRANS := 4
const PRES := 80.0
## Rayon du cercle d'un sanctuaire (sanctuary.gd › RADIUS) + une marge.
const CERCLE := 72.0
## Drapeau gardé au New Game+ (Cycles.KEEP_FLAGS) : nombre de cycles où la bouture a donné sa greffe.
const GARDE := "seve_bouture_cycles"
const VUE := 900.0

## Région dont les sanctuaires la nourrissent.
var vallee := "seve"
## Taille affichée (suit les crans en douceur), et goutte qui tombe (1 → 0) au dernier cran.
var shown := 0.0
var _drop := 0.0
var _draw_clock := 0.0


func setup() -> void:
	vallee = str(data.get("vallee", "seve"))
	shown = float(notches())
	visible = out()


func restore() -> void:
	shown = CRANS
	visible = true
	Redessin.une_fois(self)


func on_solved() -> void:
	Game.flags[GARDE] = kept() + 1
	shown = CRANS
	Redessin.une_fois(self)


## Cycles où elle a déjà donné sa greffe (New Game+).
static func kept() -> int:
	return int(Game.flags.get(GARDE, 0))


## Sortie de terre : le boss de la vallée est vaincu, ou elle a déjà poussé à un cycle d'avant.
func out() -> bool:
	return done or kept() > 0 or bool(Game.flags.get(vallee + "_boss_vaincu", false))


## Crans gagnés : un par sanctuaire où le héros est revenu, plus l'avance des cycles d'avant.
func notches() -> int:
	var n := mini(kept(), 2)
	for site in Regions.def(vallee).get("sanctuaries", []):
		if Game.flags.get("%s_s_%s" % [flag(), str(site.get("id", ""))], false):
			n += 1
	return mini(n, CRANS)


func tick(delta: float, dist: float) -> void:
	if not out():
		visible = false
		return
	visible = true
	if notches() < CRANS:
		_drink()
	elif dist < PRES:
		solve(position)
		return
	shown = move_toward(shown, float(notches()), delta * 0.8)
	_drop = maxf(0.0, _drop - delta * 1.5)
	_draw_clock -= delta
	if dist < VUE and _draw_clock <= 0.0:
		_draw_clock = 1.0 / 15.0
		Redessin.une_fois(self)


## Le héros revient se tenir dans un sanctuaire ravivé de la vallée : un cran de plus.
func _drink() -> void:
	var p: Vector2 = main.player.position
	for s in get_tree().get_nodes_in_group("sanctuaire"):
		if str(s.get("region")) != vallee or not s.has_method("is_lit") or not s.is_lit():
			continue
		var key := "%s_s_%s" % [flag(), str(s.get("id"))]
		if Game.flags.get(key, false) or p.distance_to(s.position) > CERCLE:
			continue
		Game.flags[key] = true
		_drop = 1.0
		Sfx.play("floraison", s.position)
		if main.get("fx") != null:
			main.fx.ring(s.position, 10.0, 110.0, 0.9, Art.mc("seve", "ravive", "seve")["clair"], 3.0)
		Sfx.play("seve_goutte", position)
		return


# --- Dessin ---

func _draw() -> void:
	if not visible:
		return
	var g := clampf(shown / CRANS, 0.0, 1.0)
	var big := 1.0 + 0.18 * mini(kept(), 4)
	var live := g > 0.2 or done
	var etat := "ravive" if live else "fletri"
	var bois: Dictionary = Art.mc("seve", etat, "bois")
	var saule: Dictionary = Art.mc("seve", "ravive", "saule")
	var sway := sin(t * 1.3) * (1.5 + 2.0 * g)
	# Butte de vase et sa flaque.
	O.cast_shadow(self, Vector2(0, 3), 34.0 + 26.0 * g, 14.0 + 8.0 * g, 0.28)
	O.poly(self, O.blob(Vector2(0, 2), 18.0 + 14.0 * g, 7.0 + 4.0 * g, 2.0, 0.15, 18), Art.mc("seve", etat, "sol_sombre"))
	if g >= 0.5:
		O.poly(self, O.blob(Vector2(10, 5), 9.0 + 8.0 * g, 3.5 + 2.0 * g, 5.0, 0.1, 16), Color(Art.mc("seve", "ravive", "eau"), 0.9))
	# Tige : une baguette de saule plantée, qui s'épaissit et se courbe en grandissant.
	var h := (24.0 + 70.0 * g) * big
	var top := Vector2(sway, -h)
	var stem := O.curve(Vector2.ZERO, Vector2(-4.0 - 4.0 * g, -h * 0.55), top, 8)
	O.brush(self, stem, 2.2 + 3.0 * g * big, bois["ombre"], 1.0, 0.3)
	O.brush(self, stem, 1.2 + 1.6 * g * big, bois["clair"], 1.0, 0.2)
	# Bourgeons (petite) puis rideaux qui retombent (grande).
	var strands := int(round(1.0 + 7.0 * g)) if live else 0
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	for i in strands:
		var u := r.randf_range(-1.0, 1.0)
		var a := top + Vector2(u * (6.0 + 16.0 * g) * big, r.randf_range(0.0, 5.0))
		DecorVallee.V.strand(self, a, (12.0 + 46.0 * g) * big * r.randf_range(0.7, 1.0), u * 0.15, 2.0 + 1.6 * g, saule["clair"], saule["reflet"], true, i + 11)
	for i in 3:
		var q: Vector2 = stem[2 + i * 2] if stem.size() > 2 + i * 2 else top
		O.poly(self, Ink.leaf(q, PI * (1.2 + 0.6 * (i % 2)), 5.0 + 4.0 * g, 2.2, 0.1), saule["ombre"] if not live else saule["clair"])
	if done or g >= 1.0:
		for i in 3:
			O.flower(self, top + Vector2(r.randf_range(-14.0, 14.0), r.randf_range(2.0, 14.0)) * big, 2.6, Art.mc("seve", "ravive", "fleur"), Art.mc("seve", "ravive", "fleur_coeur"), r.randf() * TAU)
	# Goutte de sève qui tombe sur elle quand elle gagne un cran.
	if _drop > 0.0:
		var y := lerpf(-h - 60.0, -h * 0.4, 1.0 - _drop)
		draw_circle(Vector2(sway, y), 3.2, Color(Art.mc("seve", "ravive", "seve")["clair"], _drop))

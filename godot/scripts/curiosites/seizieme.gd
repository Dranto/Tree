## Trouvaille des galeries « La porte de la seizième mesure » : une niche de racines contre la paroi d'une chambre, dont la porte ne s'ouvre qu'une mesure sur seize de la loi des murs, annoncée par une note à part ; au fond, un bourgeon de lumière, et la greffe.
##
## Entrée de etages.json › etages › 2 › curiosites : « chambre » et « decalage » (centre de la niche),
## facultatifs « cycle » (mesures par ouverture, 16), « rayon » (px, rayon de la niche, 70), « porte »
## (demi-ouverture de la porte, radians, 0,62). La porte regarde le centre de la chambre.
## Horloge : les mesures de la loi des murs (Murs.measure, Murs.phase) ; hors de la loi, une horloge à
## elle au même tempo. Seize nœuds sur l'arceau de la porte s'allument un à un, mesure après mesure :
## quand le dernier s'allume, la note sonne seule, deux temps avant, et les racines de la porte rentrent
## pendant une mesure. La niche retient le héros comme une porte des galeries (sans dégâts).
extends Curiosite

const O = preload("res://scripts/world_art/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")
const MusicSynth = preload("res://scripts/music_synth.gd")

## Durée d'un temps (s), celle de la loi des murs ; mesure de TEMPS temps hors de la loi.
const BEAT := MusicSynth.CHORD_TIME / 4.0
const TEMPS := 8
## La note sonne ANNONCE temps avant l'ouverture (comme l'annonce des portes des galeries).
const ANNONCE := 2.0
## Demi-épaisseur de la palissade (px) : comme une porte des galeries.
const HALF := 16.0
## La porte retient à partir de cette pousse (comme Murs.SOLID).
const SOLID := 0.35
## Le bourgeon se prend à moins de ceci du centre (px).
const PRISE := 26.0
## Au-delà de cette distance au héros (px), la niche n'est pas redessinée.
const VIEW := 1200.0
## Pas entre deux racines de la palissade (px, le long du cercle).
const PAS := 17.0

## Pousse de la porte : 0 rentrée (ouverte), 1 fermée.
var k := 1.0
## Direction de la porte (vers le centre de la chambre), repère local.
var door_dir := Vector2.UP
## Mesure en cours (horloge de la loi ou la sienne) et place dans la mesure (0 → TEMPS).
var measure := 0
var beat_in := 0.0
## Le héros était-il dans la niche au pas d'avant ?
var inside := false
## Note déjà jouée pour cette ouverture (numéro de la mesure d'ouverture).
var _rung := -1
## Instant (t) de la dernière note : l'arceau s'illumine.
var _ring_t := -10.0
var _own_beats := 0.0
## Couches de dessin : le bourgeon (animé) et la palissade de devant avec l'arceau ; le fond et la
## palissade de devant ne se redessinent que quand la porte ou l'arceau changent.
var _bud: Node2D
var _front: Node2D
var _sig := Vector4(-1, -1, -1, -1)


func cycle() -> int:
	return maxi(2, int(data.get("cycle", 16)))


func radius() -> float:
	return float(data.get("rayon", 70.0))


func half_door() -> float:
	return float(data.get("porte", 0.62))


func setup() -> void:
	z_index = 0
	_bud = Node2D.new()
	_bud.draw.connect(func(): _draw_bud(_pal()))
	add_child(_bud)
	_front = Node2D.new()
	_front.draw.connect(_draw_front)
	add_child(_front)
	var map = get_parent()
	if map != null and map.has_method("room") and data.has("chambre"):
		var rm: Dictionary = map.room(str(data["chambre"]))
		if not rm.is_empty() and rm["pos"].distance_to(position) > 1.0:
			door_dir = (rm["pos"] - position).normalized()


func restore() -> void:
	k = 0.0
	_refresh(true)


func on_solved() -> void:
	_refresh(true)


## Redessine les couches qui ont changé (proche du héros seulement).
func _refresh(force := false) -> void:
	if _bud == null:
		return
	var ring := clampf(1.0 - (t - _ring_t) / 3.0, 0.0, 1.0)
	var sig := Vector4(snappedf(k, 0.02), float(lit()), snappedf(ring, 0.05), 1.0 if done else 0.0)
	if force or sig != _sig:
		_sig = sig
		Redessin.une_fois(self)
		Redessin.une_fois(_front)
	Redessin.une_fois(_bud)


# --- Horloge ---

## Lit la mesure en cours : celle de la loi des murs, sinon la sienne (même tempo).
func _clock(delta: float) -> void:
	if Murs.active():
		measure = Murs.measure
		beat_in = Murs.phase()
		return
	_own_beats += delta / BEAT
	measure = floori(_own_beats / TEMPS)
	beat_in = fposmod(_own_beats, float(TEMPS))


## La mesure m est-elle celle où la porte s'ouvre (la seizième) ?
func opens_at(m: int) -> bool:
	return posmod(m, cycle()) == cycle() - 1


## Nœuds allumés sur l'arceau (1 → cycle) : un de plus par mesure, tous pendant l'ouverture.
func lit() -> int:
	return posmod(measure, cycle()) + 1


## La porte laisse-t-elle passer en ce moment ?
func passable() -> bool:
	return done or k < SOLID


# --- Pas de jeu ---

func _physics_process(delta: float) -> void:
	_clock(delta)
	super._physics_process(delta)
	if done:
		k = move_toward(k, 0.0, delta / (BEAT * 0.5))
		_hold_player()
		if main != null and main.get("player") != null and main.player.position.distance_to(position) < VIEW:
			_refresh()


func tick(delta: float, dist: float) -> void:
	var want := 0.0 if opens_at(measure) else 1.0
	k = move_toward(k, want, delta / (BEAT * 0.5))
	# La note à part : deux temps avant l'ouverture, une fois.
	if opens_at(measure + 1) and beat_in >= TEMPS - ANNONCE and _rung != measure + 1:
		_rung = measure + 1
		_ring_t = t
		Sfx.play("seizieme", position)
	_hold_player()
	if dist < PRISE and inside:
		solve(position)
		return
	if dist < VIEW:
		_refresh()


## Retient le héros d'un côté de la palissade (sauf par la porte ouverte), du côté où il était.
func _hold_player() -> void:
	if main == null or main.get("player") == null:
		return
	var pl = main.player
	var rel: Vector2 = pl.position - position
	var d := rel.length()
	var pr: float = float(pl.get("radius")) if pl.get("radius") != null else 14.0
	var r := radius()
	var dir := rel / d if d > 0.01 else -door_dir
	var at_door := absf(dir.angle_to(door_dir)) < half_door() - 0.08
	if passable() and at_door:
		inside = d < r
		return
	if inside and d > r - HALF - pr:
		pl.position = position + dir * (r - HALF - pr - 0.5)
	elif not inside and d < r + HALF + pr:
		pl.position = position + dir * (r + HALF + pr + 0.5)


# --- Dessin ---

func _pal() -> Dictionary:
	var pal := "galeries"
	return {
		"trait": Art.etc(pal, "trait"), "lueur": Art.etc(pal, "lueur"), "terre": Art.etc(pal, "terre"),
		"bois": Art.bc("racine", "bois"), "bois_ombre": Art.bc("racine", "bois_ombre"), "chair": Art.bc("racine", "chair"),
		"ambre": Art.mc("racine", "ravive", "ambre"),
	}


func _draw() -> void:
	var P := _pal()
	var r := radius()
	# Fond de la niche : terre creusée, plus sombre.
	O.cast_shadow(self, Vector2(0, 6), r * 2.4, r * 1.1, 0.3)
	O.poly(self, O.blob(Vector2.ZERO, r * 0.98, r * 0.62, 31.0, 0.1, 28), Color(P["terre"], 0.75))
	var posts := _posts(P)
	# Racines du fond (au-dessus du centre à l'écran), puis le bourgeon, puis celles de devant.
	for po in posts:
		if po[0].y <= 0.0:
			_post(self, po, P)


## Palissade de devant (par-dessus le bourgeon), sa lueur, l'arceau.
func _draw_front() -> void:
	var P := _pal()
	for po in _posts(P):
		if po[0].y > 0.0:
			_post(_front, po, P)
	# La lumière du bourgeon passe entre les racines de devant.
	if not done:
		Ink.halo(_front, Vector2(0, -44), 48.0, Color(P["lueur"], 0.22), 1.0)
	_draw_arch(_front, P)


## Racines de la palissade : [base, hauteur, penche, n°] ; celles de la porte rentrent avec k.
func _posts(_P: Dictionary) -> Array:
	var r := radius()
	var n := maxi(12, int(TAU * r / PAS))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var out: Array = []
	for i in n:
		var a := TAU * i / n
		var dir := Vector2.from_angle(a)
		var tall := rng.randf_range(40.0, 66.0)
		var lean := rng.randf_range(-1.2, 1.2)
		var off := absf(dir.angle_to(door_dir))
		var grow := 1.0
		if off < half_door():
			# Les racines de la porte : du bord vers le milieu, comme une porte des galeries.
			var reach := 1.0 - off / half_door()
			grow = clampf((Anim.ease_out(k) - reach * 0.7) / 0.3, 0.0, 1.0)
		if grow <= 0.02:
			continue
		var base := Vector2(dir.x * r, dir.y * r * 0.62)
		out.append([base, tall * grow, lean, i, grow])
	out.sort_custom(func(x, y): return x[0].y < y[0].y)
	return out


func _post(ci: CanvasItem, po: Array, P: Dictionary) -> void:
	var base: Vector2 = po[0]
	var hgt: float = po[1]
	var lean: float = po[2]
	var top := base + Vector2(lean * 12.0, -hgt)
	var side := signf(lean + 0.01)
	var curl := top + Vector2(side * 9.0, 4.0)
	var pts := PackedVector2Array([base, base + Vector2(-lean * 4.0, -hgt * 0.4), top, curl])
	var w := 10.0 * (0.55 + 0.45 * float(po[4]))
	O.brush(ci, pts, w + 3.5, P["trait"], 1.0, 0.0)
	O.brush(ci, pts, w, P["bois_ombre"] if int(po[3]) % 3 == 0 else P["bois"], 1.0, 0.0)
	O.brush(ci, PackedVector2Array([base + Vector2(-w * 0.25, 0), pts[1] + Vector2(-w * 0.28, 0), top]), w * 0.28, Color(P["chair"], 0.55), 0.8, 0.0)
	if done and int(po[3]) % 3 == 1:
		O.flower(ci, curl, 5.0, P["lueur"], P["ambre"], float(po[3]))


## Le bourgeon de lumière au fond (avant la prise) ; après, une couronne de radicelles en fleur.
func _draw_bud(P: Dictionary) -> void:
	var c := Vector2(0, -2)
	if done:
		for i in 5:
			O.flower(_bud, c + Vector2.from_angle(TAU * i / 5.0) * Vector2(18, 10), 5.0, P["lueur"], P["ambre"], float(i))
		return
	var pulse := 0.5 + 0.5 * sin(t * 2.2)
	var top := c + Vector2(2.0 * sin(t * 0.9), -40.0)
	Ink.halo(_bud, top, 30.0 + 6.0 * pulse, Color(P["lueur"], 0.4), 1.0)
	# Une tige de racine qui monte du sol de la niche, deux feuilles, le bourgeon de lumière en haut.
	var stem := O.curve(c, c + Vector2(-8, -20), top + Vector2(0, 8), 10)
	O.brush(_bud, stem, 5.0, P["trait"], 0.5, 0.2)
	O.brush(_bud, stem, 3.2, P["bois"], 0.5, 0.2)
	for sd in [-1.0, 1.0]:
		O.poly(_bud, Ink.leaf(c + Vector2(-4, -18), -PI / 2.0 + sd * 1.0, 14.0, 6.0, 0.1), P["bois_ombre"])
	O.poly(_bud, Ink.oval(top, 8.0, 10.0, 16), P["trait"])
	O.poly(_bud, Ink.oval(top, 6.5, 8.5, 16), P["lueur"])
	O.poly(_bud, Ink.oval(top + Vector2(-2, -3), 2.4, 3.2, 10), Color(1, 1, 1, 0.7))


## L'arceau de la porte : seize nœuds de racine, allumés un par mesure ; la note fait briller l'arceau.
func _draw_arch(ci: CanvasItem, P: Dictionary) -> void:
	var r := radius()
	var a0 := door_dir.angle()
	var ends: Array = []
	for s in [-1.0, 1.0]:
		var d := Vector2.from_angle(a0 + s * half_door())
		ends.append(Vector2(d.x * r, d.y * r * 0.62))
	var lift := 78.0
	var arch := O.curve(ends[0] + Vector2(0, -lift * 0.7), (ends[0] + ends[1]) * 0.5 + Vector2(0, -lift * 1.25), ends[1] + Vector2(0, -lift * 0.7), 18)
	O.brush(ci, arch, 12.0, P["trait"], 0.3, 0.3)
	O.brush(ci, arch, 8.0, P["bois"], 0.3, 0.3)
	var n := cycle()
	var on := cycle() if done else lit()
	var ring := clampf(1.0 - (t - _ring_t) / 3.0, 0.0, 1.0)
	for i in n:
		var u := (i + 0.5) / n
		var idx := u * (arch.size() - 1)
		var p := arch[int(idx)].lerp(arch[mini(int(idx) + 1, arch.size() - 1)], idx - int(idx))
		var lit_k := 1.0 if i < on else 0.0
		if lit_k > 0.0:
			Ink.halo(ci, p, 9.0 + 6.0 * ring, Color(P["lueur"], 0.25 + 0.4 * ring), 1.0)
		ci.draw_circle(p, 5.0, P["trait"])
		ci.draw_circle(p, 3.6, P["bois_ombre"].lerp(P["lueur"], lit_k * 0.9))

## Moments forts (jalon Éclat, tâche A) : impact frames, caméra et ralenti. Nœud de main.gd
## (main.moments). Rien ici ne change le jeu : ni dégâts, ni vie, ni portée, ni recharge. Le
## joueur garde toujours la main (pas de pause, pas d'écran à lire, pas de cinématique).
##
## Noms convenus avec les autres tâches du jalon :
##   impact_frame(force, cibles, style)  « encre » (noir et blanc) ou « region » (couleurs de la région inversées)
##   slowmo(duree, vitesse)              ralenti en rampe (Engine.time_scale), un seul à la fois
##   camera_kick(direction, force)       à-coup de la caméra dans le sens du coup
##   zoom_pulse(force, duree)            zoom bref vers l'impact puis retour doux
##   focus(position, duree)              la caméra cadre un point puis revient au héros
## Un moment plus fort remplace un plus faible en cours, jamais l'inverse.
##
## Dosage : data/feel.json, sections « impact_frame », « camera » et « slowmo ».
## Options du joueur (jalon 11 K) :
##   - Settings.flash_strength() dose l'impact frame ; à 0, elle devient un simple contour lumineux
##     autour des cibles, sans fond ni inversion de l'écran ;
##   - Settings.shake_strength() dose l'à-coup, le zoom et le cadrage ; à 0, la caméra est immobile ;
##   - Settings.hitstop_strength() dose le ralenti ; à 0, le jeu garde sa vitesse.
## Photosensibilité (WCAG 2.3.1) : jamais plus de impact_frame › max_per_second éclairs par seconde ;
## au-delà, l'impact frame perd son alternance, puis n'est plus qu'un contour.
##
## Boss (phase, mort) : la concentration (boss_moment) précède l'impact frame : le ralenti s'enfonce,
## l'écran se referme vers le boss en couleur de région, des traits d'encre sont aspirés vers lui ;
## puis l'impact frame éclate, tenue plus longtemps, et retombe en fondu (rayons et onde qui
## s'éloignent, silhouettes qui reprennent leurs couleurs). Les critiques lourds n'ont plus d'impact
## frame : un trait d'encre discret (fx.gd › ink_mark). Dosage : feel.json › boss_impact.
##
## Impact frame : pendant 2 ou 3 images affichées (en temps réel, pas en temps de jeu), un fond uni
## couvre le monde (au-dessus du sol, des décors et des effets, sous le HUD) et les cibles passent
## devant, en silhouette d'une seule couleur (shaders/silhouette.gdshader appliqué à leur propre
## dessin : héros, Flétris, boss, Cœur). Un Flétri qui vient de mourir est redessiné depuis le cache
## des silhouettes (silhouette_cache.gd), puisque son nœud disparaît.
## Sprites cuits (sprite_bake.gd, refonte des personnages) : l'image cuite d'un Flétri passe en
## silhouette par shaders/silhouette_sprite.gdshader (atlas prémultiplié, teinte d'état dans la
## couleur du dessin : un Flétri qui clignote sous le coup garde sa forme), et un Flétri mort est
## redessiné depuis son image cuite (enemy_remains.gd › enemy_frame) quand il en avait une.
extends Node2D

const SilhouetteShader = preload("res://shaders/silhouette.gdshader")
const SilhouetteCache = preload("res://scripts/silhouette_cache.gd")
const SilhouetteSpriteShader = preload("res://shaders/silhouette_sprite.gdshader")
const Sprites = preload("res://scripts/sprite_bake.gd")
const Remains = preload("res://scripts/enemy_remains.gd")
const Content = preload("res://scripts/content.gd")
const Regions = preload("res://scripts/regions.gd")

## Plans de dessin : le fond de l'impact frame au-dessus de tout le monde, les silhouettes devant.
const Z_BACK := 4000
const Z_SIL := 4001
const STYLES := ["encre", "region"]

var main

# --- Impact frame en cours (vide si aucune) ---
## {force, style, seq (variantes « A »/« B »), i (variante affichée), t (secondes réelles),
##  min_time, region, outline (vrai : contour seul), pos}
var _frame := {}
## Nœuds passés en silhouette, avec ce qu'il faut pour les rendre tels quels :
## {node, z, zrel, mats: [[canvas_item, material, use_parent_material]]}.
var _sil: Array = []
## Silhouettes redessinées (Flétri déjà mort) : {kind, pos, r, face}.
var _ghosts: Array = []
var _ghost_node: Node2D
var _mat: ShaderMaterial
## Même rôle pour les images cuites (atlas prémultiplié).
var _ghost_sprites: Node2D
var _mat_sprite: ShaderMaterial
## Concentration d'un grand moment de boss avant l'impact frame (vide si aucune) :
## {key, t, dur, pos, node, force, region, burst (Callable(pos)), streaks: [{a, o, v, w}]}.
var _gather := {}
## Nombre de concentrations lancées (tests).
var gathers := 0
## Instant (horloge réelle) du dernier drop qui a éclaté.
var _last_drop := -10.0
## Instants (secondes réelles) des éclairs de la dernière seconde.
var _flashes: Array = []
## Chance de critique du dernier coup du joueur (posée par main.player_hit_enemy).
var crit_chance := 0.0
var _rng := RandomNumberGenerator.new()

# --- Ralenti ---
## {t, dur, speed (vitesse visée, option comprise), ramp_in, ramp_out}
var _slow := {}

# --- Caméra ---
var _kick := Vector2.ZERO
var _zoom := {}
var _focus := {}
## Cadrage durable (px écran, réglé par une scène : la Flétrissure qui grandit lève le cadre pour garder
## sa ramure à l'écran). Ce n'est pas une secousse : il reste même à secousses coupées.
var frame_bias := Vector2.ZERO
## Zoom de base de la caméra (1 en jeu ; la bande-annonce, tools/steam/vitrine.gd, recule pour la finale).
## L'option « Zoom de la caméra » (Settings.camera_zoom) le multiplie.
var zoom_base := 1.0
## Dernier zoom de base appliqué à la caméra (un changement d'option ou de zoom_base la remet à jour).
var _zoom_seen := 1.0
## Distorsion du dernier coup en cours (final_blow.gd), ou null.
var _warp = null
var _cam_dirty := false

# --- Cadrage selon la situation (vague A de l'étude graphique, 1/12) ---
## La caméra se rapproche du héros quand rien ne presse, recule un peu dans la foule et montre tout
## dans les arènes, les sièges de Cœur et la finale. Réglages : data/feel.json › cadrage.
## Faux : seul zoom_base compte (vitrine, bande-annonce).
var framing := true
## Vrai : le cadrage se pose tout de suite au lieu de glisser (tests visuels, captures).
var framing_instant := false
## Zoom du cadrage en cours (multiplie zoom_base) ; glisse vers _frame_target.
var frame_zoom := 1.0
var _frame_target := -1.0
## « proche » (exploration), « foule », « large » (arène, siège, finale) ou « aucun » (cadrage coupé).
var frame_kind := "aucun"
var _frame_hold := 0.0
var _crowd_low := 0.0
var _frame_check := 0.0

## Horloge en secondes réelles (avance même pendant un arrêt sur image ou un ralenti).
var _clock := 0.0
## Figé (tests visuels) : l'impact frame en cours reste affichée.
var frozen := false

## Compteurs (lus par tests/moments_test.gd).
var impact_frames := 0
var outline_frames := 0
var slowmos := 0
var last_style := ""
var last_seq: Array = []
## Image affichée de l'impact frame en cours : couleurs du fond et des silhouettes (tests).
var shown_back := Color.TRANSPARENT
var shown_sil := Color.TRANSPARENT


func _ready() -> void:
	_rng.seed = 5309  # tirages des moments : toujours les mêmes (parties rejouables)
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Après fx.gd : la secousse de l'image est déjà calculée quand la caméra est posée.
	process_priority = 100
	z_index = Z_BACK
	z_as_relative = false
	_mat = ShaderMaterial.new()
	_mat.shader = SilhouetteShader
	_ghost_node = Node2D.new()
	_ghost_node.z_index = Z_SIL
	_ghost_node.z_as_relative = false
	_ghost_node.material = _mat
	_ghost_node.draw.connect(_draw_ghosts)
	add_child(_ghost_node)
	_mat_sprite = ShaderMaterial.new()
	_mat_sprite.shader = SilhouetteSpriteShader
	_ghost_sprites = Node2D.new()
	_ghost_sprites.z_index = Z_SIL
	_ghost_sprites.z_as_relative = false
	_ghost_sprites.material = _mat_sprite
	_ghost_sprites.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ghost_sprites.draw.connect(_draw_ghost_sprites)
	add_child(_ghost_sprites)
	if main != null and main.has_signal("elite_killed"):
		main.elite_killed.connect(on_elite_kill)
	if main != null:
		paper(true)


## Lumière et papier du monde (shaders/herbier.gdshaderinc), réglés par data/feel.json › papier.
## Coupés (zéro) hors du jeu : titre, arbre, galeries et tests de dessin gardent leurs couleurs.
static func paper(on: bool) -> void:
	var v := Vector4.ZERO
	if on:
		v = Vector4(feel("papier", "lumiere", 0.22), feel("papier", "chaleur", 0.9), 0.0, 0.0)
	RenderingServer.global_shader_parameter_set("herbier_light", v)


## Vue de la caméra pour la lumière de la planche (herbier.gdshaderinc) : centre et demi-taille (monde).
func _paper_view(cam: Camera2D) -> void:
	var half := get_viewport().get_visible_rect().size * 0.5 / maxf(cam.zoom.x, 0.01)
	var c := cam.get_screen_center_position()
	var v := Vector4(c.x, c.y, half.x, half.y)
	if v != _paper_seen:
		_paper_seen = v
		RenderingServer.global_shader_parameter_set("herbier_view", v)


var _paper_seen := Vector4.ZERO
var _trait_seen := Vector2(-1.0, -1.0)


## Trait vivant (shaders/trait_vivant.gdshaderinc) : amplitude et numéro du tirage du tremblement du
## héros et des boss, réglés par data/feel.json › trait_vivant. Coupé si les effets sont réduits ;
## en pause, le tirage ne change plus (_clock avance quand même : il est figé ici).
func _trait_vivant() -> void:
	if main == null:
		return
	var amp := 0.0 if Settings.reduce_effects else feel("trait_vivant", "amplitude", 0.0)
	var step := _trait_seen.y
	if not get_tree().paused:
		step = floorf(_clock * feel("trait_vivant", "cadence", 8.0))
	var v := Vector2(amp, fmod(step, 997.0))
	if v != _trait_seen:
		_trait_seen = v
		RenderingServer.global_shader_parameter_set("trait_vivant", v)


func _exit_tree() -> void:
	if main != null:
		paper(false)
		RenderingServer.global_shader_parameter_set("trait_vivant", Vector2.ZERO)
	_end_frame()
	if not _slow.is_empty():
		_slow = {}
		Engine.time_scale = 1.0


## Réglage de data/feel.json (section, clé), ou la valeur par défaut.
static func feel(section: String, key: String, default := 0.0) -> float:
	return float(Content.feel().get(section, {}).get(key, default))


## Réglage non numérique de data/feel.json (couleur, table).
static func feel_v(section: String, key: String, default: Variant) -> Variant:
	return Content.feel().get(section, {}).get(key, default)


func _benchmark() -> bool:
	return main != null and "benchmark" in main and main.benchmark


# =============================================================================================
# Impact frames
# =============================================================================================

## Lance une impact frame. force : 0 à 1 (au moins impact_frame › strong : alternance avec la
## variante inverse en « encre »). cibles : nœuds (Node2D) passés en silhouette, ou silhouettes à
## redessiner {kind, pos, r, face} ; le héros et les Flétris proches de la première cible
## s'ajoutent d'eux-mêmes. style : « encre » ou « region » (region_id : la région dont on prend les
## couleurs ; vide, celle où se trouve la première cible). Vrai si elle est lancée.
## hold (> 0) : chaque variante tient « hold » secondes réelles (le dernier coup du boss final), au
## lieu de deux ou trois images.
## opts (grands moments de boss) : frames (nombre d'images), per (durée de chacune), alternate (vrai :
## alternance avec la variante inverse, même en « region »), release (secondes réelles de fondu
## après la dernière image, avec rayons et onde qui s'éloignent du point d'impact).
func impact_frame(force: float, cibles: Array = [], style := "encre", region_id := "", hold := 0.0, opts := {}) -> bool:
	if not style in STYLES or _benchmark() or not is_inside_tree():
		return false
	if not _frame.is_empty() and force <= float(_frame["force"]):
		return false
	_end_frame()
	var at := _first_pos(cibles)
	var outline := Settings.flash_strength() <= 0.0
	var seq: Array = ["A"]
	var strong := force >= feel("impact_frame", "strong", 0.8)
	var frames := int(feel("impact_frame", "frames_strong" if strong else "frames", 3.0 if strong else 2.0))
	frames = clampi(int(opts.get("frames", frames)), 1, 5)
	if not outline:
		# Photosensibilité : chaque passage d'un fond à l'autre est un éclair.
		var room := _flash_room()
		if room <= 0:
			outline = true
		else:
			var alternate: bool = strong and (style == "encre" or bool(opts.get("alternate", false))) and room >= 2 and frames >= 3
			seq = []
			for i in (2 if hold > 0.0 else frames):
				seq.append("B" if alternate and i % 2 == 1 else "A")
			_flashes.append(_now())
			if alternate:
				_flashes.append(_now())
	if outline:
		seq = []
		for i in frames:
			seq.append("A")
	if region_id == "" and style == "region":
		region_id = _region_of(at)
	_frame = {"force": force, "style": style, "seq": seq, "i": 0, "t": 0.0,
		"min_time": feel("impact_frame", "min_time", 0.03), "region": region_id, "outline": outline, "pos": at,
		"fresh": true, "hold": hold, "age": 0.0, "release": float(opts.get("release", 0.0)), "rel_t": -1.0,
		"per": float(opts.get("per", feel("impact_frame", "frame_time_strong" if strong else "frame_time", 0.09 if strong else 0.06)))}
	_collect(cibles, at, outline)
	if outline:
		outline_frames += 1
	else:
		impact_frames += 1
	last_style = style
	last_seq = seq.duplicate()
	_apply_variant()
	return true


## Tirage 0-1 propre aux moments (jamais main.rng : la partie reste rejouable à l'identique).
func _roll() -> float:
	return _rng.randf()


## Vrai pendant une impact frame.
func in_impact_frame() -> bool:
	return not _frame.is_empty()


## Nombre d'éclairs encore permis dans la seconde (photosensibilité).
func _flash_room() -> int:
	var now := _now()
	_flashes = _flashes.filter(func(t): return now - float(t) < 1.0)
	return int(feel("impact_frame", "max_per_second", 3.0)) - _flashes.size()


func _now() -> float:
	return _clock


func _first_pos(cibles: Array) -> Vector2:
	for c in cibles:
		if c is Dictionary and c.has("pos"):
			return c["pos"]
		if c is Node2D and is_instance_valid(c):
			return c.global_position
	if main != null and main.player != null:
		return main.player.position
	return Vector2.ZERO


func _region_of(at: Vector2) -> String:
	if main == null:
		return ""
	if main.has_method("underground") and main.underground():
		return "finale"
	return str(main.region_at(at)) if main.has_method("region_at") else ""


## Le héros, les cibles et les Flétris proches de la première cible.
func _collect(cibles: Array, at: Vector2, outline: bool) -> void:
	var nodes: Array = []
	if main != null and main.player != null:
		nodes.append(main.player)
	for c in cibles:
		if c is Dictionary:
			_ghosts.append(c)
		elif c is Node2D and is_instance_valid(c) and not c in nodes:
			nodes.append(c)
	if main != null and main.has_method("enemies_near"):
		var cap := int(feel("impact_frame", "near_max", 8.0))
		var near: Array = main.enemies_near(at, feel("impact_frame", "near_radius", 340.0), false)
		near.sort_custom(func(a, b): return a.position.distance_squared_to(at) < b.position.distance_squared_to(at))
		for e in near:
			if cap <= 0:
				break
			if is_instance_valid(e) and not e in nodes and not e.is_queued_for_deletion():
				nodes.append(e)
				cap -= 1
	for n in nodes:
		if outline:
			_sil.append({"node": n, "outline_only": true})
		else:
			_lift(n)
	_ghost_node.queue_redraw()
	_ghost_sprites.queue_redraw()


## Passe un nœud devant le fond, en silhouette (lui et ses enfants dessinés).
func _lift(n: Node2D) -> void:
	var entry := {"node": n, "z": n.z_index, "zrel": n.z_as_relative, "mats": []}
	n.z_as_relative = false
	n.z_index = Z_SIL
	var stack: Array = [n]
	while not stack.is_empty():
		var ci = stack.pop_back()
		if ci is CanvasItem:
			entry["mats"].append([ci, ci.material, ci.use_parent_material])
			# Image cuite (atlas prémultiplié) : sa propre silhouette, lue dans la texture.
			ci.material = _mat_sprite if Sprites.is_material(ci.material) else _mat
		for ch in ci.get_children():
			if ch is CanvasItem:
				stack.append(ch)
	_sil.append(entry)


func _end_frame() -> void:
	for entry in _sil:
		if entry.get("outline_only", false):
			continue
		var n = entry["node"]
		if is_instance_valid(n):
			n.z_index = entry["z"]
			n.z_as_relative = entry["zrel"]
		for m in entry["mats"]:
			if is_instance_valid(m[0]):
				m[0].material = m[1]
				m[0].use_parent_material = m[2]
	_sil = []
	var had := not _ghosts.is_empty()
	_ghosts = []
	if had and _ghost_node != null:
		_ghost_node.queue_redraw()
		_ghost_sprites.queue_redraw()
	if not _frame.is_empty():
		_frame = {}
		queue_redraw()
	shown_back = Color.TRANSPARENT
	shown_sil = Color.TRANSPARENT


## Couleurs de la variante affichée : fond et silhouettes.
func colors(style: String, variant: String, region_id: String) -> Array:
	var paper: Color = Color(str(feel_v("impact_frame", "papier", "#efe6cf")))
	var ink: Color = Color(str(feel_v("impact_frame", "encre", "#140f0c")))
	if style == "region":
		var col := region_color(region_id)
		var back := complement(col)
		return [col, back] if variant == "B" else [back, col]
	return [ink, paper] if variant == "B" else [paper, ink]


## Couleur d'une région pour l'impact frame (impact_frame › region_colors, sinon celle de son fichier).
static func region_color(region_id: String) -> Color:
	var named: Dictionary = feel_v("impact_frame", "region_colors", {})
	if named.has(region_id):
		return Color(str(named[region_id]))
	if region_id != "" and Regions.exists(region_id):
		var spec = Regions.def(region_id).get("color", "")
		if str(spec) != "":
			return Regions.color(spec)
	return Color(str(named.get("defaut", "#e0675e")))


## Couleur complémentaire (teinte opposée), un peu assombrie pour que la silhouette ressorte.
static func complement(col: Color) -> Color:
	var v := clampf(col.v * feel("impact_frame", "region_back_value", 0.82), 0.0, 1.0)
	return Color.from_hsv(fposmod(col.h + 0.5, 1.0), col.s, v)


func _apply_variant() -> void:
	if _frame.is_empty():
		return
	var seq: Array = _frame["seq"]
	var variant: String = seq[mini(int(_frame["i"]), seq.size() - 1)]
	var cols := colors(_frame["style"], variant, _frame["region"])
	var k := clampf(Settings.flash_strength(), 0.0, 1.0)
	if _frame["outline"]:
		shown_back = Color.TRANSPARENT
		shown_sil = Color.TRANSPARENT
	else:
		shown_back = Color(cols[0], k)
		shown_sil = cols[1]
		for m in [_mat, _mat_sprite]:
			m.set_shader_parameter("tint", cols[1])
			m.set_shader_parameter("amount", k)
	queue_redraw()
	_ghost_node.queue_redraw()
	_ghost_sprites.queue_redraw()


func _step_frame(real: float) -> void:
	if _frame.is_empty() or frozen:
		return
	# La première variante est affichée au moins une image entière (lancée dans cette image).
	if _frame["fresh"]:
		_frame["fresh"] = false
		return
	_frame["age"] += real
	if float(_frame["rel_t"]) >= 0.0:
		_step_release(real)
		return
	_frame["t"] += real
	# Chaque image dure « per » secondes réelles : « hold » (dernier coup), sinon frame_time
	# (frame_time_strong pour les coups très forts). Trop brèves, elles faisaient un simple flash.
	var per := float(_frame.get("hold", 0.0))
	if per <= 0.0:
		per = float(_frame.get("per", 0.06))
	var at := int(float(_frame["t"]) / maxf(per, 0.001))
	if at >= _frame["seq"].size():
		if float(_frame["release"]) > 0.0 and not _frame["outline"]:
			_frame["rel_t"] = 0.0
			_step_release(0.0)
		else:
			_end_frame()
	elif at != int(_frame["i"]):
		_frame["i"] = at
		_apply_variant()


## Fondu de l'impact frame d'un boss : le fond pâlit et les silhouettes reprennent leurs couleurs,
## en douceur (pas d'éclair : rien ne passe d'un coup d'une couleur à l'autre).
func _step_release(real: float) -> void:
	_frame["rel_t"] += real
	var u := clampf(float(_frame["rel_t"]) / maxf(float(_frame["release"]), 0.001), 0.0, 1.0)
	if u >= 1.0:
		_end_frame()
		return
	var k := clampf(Settings.flash_strength(), 0.0, 1.0) * (1.0 - smoothstep(0.0, 1.0, u))
	var seq: Array = _frame["seq"]
	var cols := colors(_frame["style"], seq[seq.size() - 1], _frame["region"])
	shown_back = Color(cols[0], k)
	shown_sil = cols[1]
	for m in [_mat, _mat_sprite]:
		m.set_shader_parameter("amount", k)
	queue_redraw()
	_ghost_node.queue_redraw()
	_ghost_sprites.queue_redraw()


func _draw() -> void:
	if not _gather.is_empty():
		_draw_gather()
	if _frame.is_empty():
		return
	if _frame["outline"]:
		# Sans éclair : un contour lumineux autour de chaque cible, l'écran reste tel quel.
		var light := Art.c("danger_eclair")
		var w := 3.0 + 2.0 * float(_frame["force"])
		for entry in _sil:
			var n = entry["node"]
			if is_instance_valid(n):
				draw_arc(n.global_position, float(n.get("radius") if n.get("radius") != null else 16.0) + 7.0, 0.0, TAU, 40, Color(light, 0.9), w, true)
		for g in _ghosts:
			draw_arc(g["pos"], float(g.get("r", 16.0)) + 7.0, 0.0, TAU, 40, Color(light, 0.9), w, true)
		return
	if shown_back.a <= 0.0:
		return
	var vp := get_viewport()
	var rect: Rect2 = vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()
	draw_rect(rect.grow(64.0), shown_back)
	_draw_rays(rect)
	if float(_frame.get("release", 0.0)) > 0.0:
		_draw_burst(rect)


## Traits de vitesse : des coins fins qui partent du point d'impact vers les bords, à la couleur
## des silhouettes (le regard va au coup). Tirés d'une graine fixe par impact frame.
func _draw_rays(rect: Rect2) -> void:
	var n := int(feel("impact_frame", "rays", 14.0) * (0.6 + 0.4 * float(_frame["force"])))
	if n <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 9137 + impact_frames
	var at: Vector2 = _frame["pos"]
	var far := rect.size.length()
	var inner := feel("impact_frame", "rays_inner", 110.0)
	var col := Color(shown_sil, shown_back.a * 0.9)
	# Explosion d'un boss : les rayons jaillissent du point d'impact, puis s'en éloignent pendant le fondu.
	var reach := 1.0
	if float(_frame.get("release", 0.0)) > 0.0:
		var age := float(_frame.get("age", 0.0))
		reach = Anim.ease_out(clampf(age / feel("boss_impact", "rays_out", 0.16), 0.0, 1.0))
		inner += far * 0.45 * Anim.ease_out(clampf(float(_frame["rel_t"]) / maxf(float(_frame["release"]), 0.001), 0.0, 1.0))
	for i in n:
		var a := TAU * (i + rng.randf_range(-0.35, 0.35)) / n
		var d := Vector2.from_angle(a)
		var w := rng.randf_range(0.006, 0.02) * far
		var r0 := inner * rng.randf_range(0.9, 1.8)
		var r1 := lerpf(r0, far, reach)
		if r1 - r0 < 4.0:
			continue
		draw_colored_polygon(PackedVector2Array([at + d * r0, at + d * r1 + d.orthogonal() * w * reach, at + d * r1 - d.orthogonal() * w * reach]), col)


func _draw_ghosts() -> void:
	if _frame.is_empty() or _frame["outline"]:
		return
	for g in _ghosts:
		if str(g.get("kind", "")) == "" or not g.get("sprite", {}).is_empty():
			continue
		_ghost_node.draw_set_transform(g["pos"])
		SilhouetteCache.draw(_ghost_node, str(g["kind"]), float(g.get("r", 14.0)), 0.01,
			g.get("face", Vector2.RIGHT), 0.0, {})
	_ghost_node.draw_set_transform(Vector2.ZERO)


## Flétris morts qui avaient une image cuite : redessinés depuis elle, du même côté, à leur taille.
func _draw_ghost_sprites() -> void:
	if _frame.is_empty() or _frame["outline"]:
		return
	for g in _ghosts:
		var f: Dictionary = g.get("sprite", {})
		if f.is_empty():
			continue
		var k := float(g.get("r", f["r"])) / maxf(float(f["r"]), 0.01)
		_ghost_sprites.draw_set_transform(g["pos"], 0.0, Vector2(k * float(f.get("side", 1.0)), k))
		# Couleur du dessin : rgb blanc, part de teinte nulle (pas de teinte d'état).
		_ghost_sprites.draw_texture_rect_region(f["tex"], f["rect"], f["src"], Color(1, 1, 1, 1))
	_ghost_sprites.draw_set_transform(Vector2.ZERO)


# =============================================================================================
# Ralenti
# =============================================================================================

## Ralenti : le jeu passe en douceur à « vitesse » (0 à 1), y reste, puis revient à 1, en « duree »
## secondes réelles. Le joueur garde la main. Un seul à la fois : un ralenti plus profond remplace
## celui en cours, un plus léger est ignoré. Vrai s'il est lancé.
## floor (> 0) : vitesse plancher propre à ce ralenti, au lieu de slowmo › min_speed.
func slowmo(duree: float, vitesse: float, floor_ := -1.0) -> bool:
	var k := clampf(Settings.hitstop_strength(), 0.0, 1.0)
	if k <= 0.0 or duree <= 0.0 or _benchmark():
		return false
	var speed := lerpf(1.0, clampf(vitesse, floor_ if floor_ > 0.0 else feel("slowmo", "min_speed", 0.2), 1.0), k)
	if speed >= 0.999:
		return false
	if not _slow.is_empty() and speed >= float(_slow["speed"]):
		return false
	var ramp_in := minf(feel("slowmo", "ramp_in", 0.12), duree * 0.5)
	var ramp_out := minf(feel("slowmo", "ramp_out", 0.4), duree * 0.5)
	_slow = {"t": 0.0, "dur": duree, "speed": speed, "ramp_in": ramp_in, "ramp_out": ramp_out}
	slowmos += 1
	_apply_time()
	return true


## Vitesse du ralenti en cours (1 sans ralenti). fx.gd la combine avec l'arrêt sur image.
func speed() -> float:
	if _slow.is_empty():
		return 1.0
	var t: float = _slow["t"]
	var dur: float = _slow["dur"]
	var s: float = _slow["speed"]
	if t < _slow["ramp_in"]:
		return lerpf(1.0, s, smoothstep(0.0, 1.0, t / maxf(_slow["ramp_in"], 0.001)))
	var out_from: float = dur - float(_slow["ramp_out"])
	if t > out_from:
		return lerpf(s, 1.0, smoothstep(0.0, 1.0, (t - out_from) / maxf(_slow["ramp_out"], 0.001)))
	return s


func in_slowmo() -> bool:
	return not _slow.is_empty()


func _step_slow(real: float) -> void:
	if _slow.is_empty():
		return
	_slow["t"] += real
	if _slow["t"] >= _slow["dur"]:
		_slow = {}
	_apply_time()


## Vitesse du jeu = arrêt sur image (fx.gd) × ralenti : les deux cohabitent sans s'écraser.
func _apply_time() -> void:
	if main != null and main.get("fx") != null:
		main.fx._apply_time()
	else:
		Engine.time_scale = speed()


# =============================================================================================
# Caméra
# =============================================================================================

## À-coup de la caméra de quelques pixels dans le sens du coup (force de 0 à 1, cumulée).
func camera_kick(direction: Vector2, force: float) -> void:
	var k := Settings.shake_strength()
	if k <= 0.0 or direction.length() < 0.001 or _benchmark():
		return
	_kick += direction.normalized() * clampf(force, 0.0, 1.0) * feel("camera", "kick_px", 9.0) * k
	var cap := feel("camera", "kick_px", 9.0) * 1.5
	if _kick.length() > cap:
		_kick = _kick.normalized() * cap
	_cam_dirty = true


## Zoom bref vers l'impact (force de 0 à 1) puis retour doux, en « duree » secondes réelles.
## Le zoom ne fait que rapprocher : rien de plus que d'habitude n'entre à l'écran.
## rise : part de la durée passée à zoomer (lente montée pendant la concentration d'un boss).
func zoom_pulse(force: float, duree: float, rise := 0.18) -> void:
	if Settings.shake_strength() <= 0.0 or duree <= 0.0 or _benchmark():
		return
	if not _zoom.is_empty() and force <= float(_zoom["force"]) * _envelope(_zoom, 0.25):
		return
	_zoom = {"t": 0.0, "dur": duree, "force": clampf(force, 0.0, 1.0), "rise": clampf(rise, 0.05, 0.9)}
	_cam_dirty = true


## La caméra glisse vers « position » (une part du chemin, plafonnée) puis revient au héros.
## rise : part de la durée passée à y aller (0,3 : un coup d'œil ; près de 1 : une approche lente,
## puis un retour bref, comme pendant la charge d'un boss). reach (> 0) : part du chemin et plafond
## en pixels propres à ce cadrage, au lieu de feel.json › camera (focus_frac, focus_max).
func focus(position_: Vector2, duree: float, rise := 0.3, frac := -1.0, reach := -1.0) -> void:
	if Settings.shake_strength() <= 0.0 or duree <= 0.0 or _benchmark():
		return
	_focus = {"t": 0.0, "dur": duree, "pos": position_, "rise": clampf(rise, 0.05, 0.95), "frac": frac, "reach": reach}
	_cam_dirty = true


## Courbe d'un effet bref : montée rapide (part « rise » de la durée), puis retour doux.
static func _envelope(e: Dictionary, rise := 0.2) -> float:
	var k := clampf(float(e["t"]) / maxf(float(e["dur"]), 0.001), 0.0, 1.0)
	if k < rise:
		return Anim.ease_out(k / rise)
	return 1.0 - smoothstep(0.0, 1.0, (k - rise) / (1.0 - rise))


func zoom_now() -> float:
	var base := zoom_base * frame_zoom * Settings.camera_zoom_scale()
	if _zoom.is_empty():
		return base
	return base + float(_zoom["force"]) * feel("camera", "zoom_max", 0.12) * Settings.shake_strength() * _envelope(_zoom, float(_zoom.get("rise", 0.18)))


## Cadrage voulu maintenant : « large » si une arène, un siège ou la finale doit tenir à l'écran,
## « foule » si les Flétris se pressent autour du héros, sinon « proche ».
func _frame_wanted() -> String:
	var p = main.player
	if main.has_method("in_boss_fight") and main.in_boss_fight():
		return "large"
	if main.has_method("underground") and main.underground():
		return "large"
	var pos: Vector2 = p.position
	var ahead := feel("cadrage", "approche", 320.0)
	for a in main.get("arenas").values() if main.get("arenas") != null else []:
		if is_instance_valid(a) and a.state != "vaincue" and a.state != "fermee" \
				and pos.distance_to(a.center) < a.max_radius + ahead:
			return "large"
	for h in main.get("all_hearts") if main.get("all_hearts") != null else []:
		if is_instance_valid(h) and h.state != "purifie" and pos.distance_to(h.center) < h.zone + ahead:
			return "large"
	if main.get("finale") != null and is_instance_valid(main.finale) and main.finale.holds(pos):
		return "large"
	var weight := 0.0
	for e in main.enemies_near(pos, feel("cadrage", "foule_rayon", 560.0), false):
		weight += 3.0 if e.get("elite") == true else 1.0
	if frame_kind == "foule":
		# On ne quitte la foule qu'après foule_delai secondes sous le seuil de sortie.
		_crowd_low = _crowd_low + 0.25 if weight <= feel("cadrage", "foule_sortie", 4.0) else 0.0
		return "proche" if _crowd_low >= feel("cadrage", "foule_delai", 2.5) else "foule"
	return "foule" if weight >= feel("cadrage", "foule_entree", 9.0) else "proche"


## Fait avancer le cadrage ; vrai si le zoom a bougé.
func _step_framing(real: float) -> bool:
	var target := 1.0
	var kind := "aucun"
	if framing and main != null and main.get("player") != null and is_instance_valid(main.player):
		_frame_check -= real
		_frame_hold += real
		kind = frame_kind
		if _frame_check <= 0.0 or framing_instant or frame_kind == "aucun":
			_frame_check = 0.25
			var want := _frame_wanted()
			# « large » passe tout de suite (rien ne doit sortir de l'écran) ; le reste attend un peu
			# entre deux changements, pour que la caméra ne respire pas sans cesse.
			if want != frame_kind and (want == "large" or framing_instant or frame_kind == "aucun" \
					or _frame_hold >= feel("cadrage", "tenue", 3.0)):
				frame_kind = want
				_frame_hold = 0.0
				_crowd_low = 0.0
			kind = frame_kind
		target = feel("cadrage", kind, 1.0)
	else:
		frame_kind = "aucun"
	if framing_instant or _frame_target < 0.0:
		_frame_target = target
		var moved := frame_zoom != target
		frame_zoom = target
		return moved
	_frame_target = target
	if frame_zoom == target:
		return false
	# Glissement amorti : ~95 % du chemin en 3/vitesse secondes.
	frame_zoom = lerpf(frame_zoom, target, 1.0 - exp(-feel("cadrage", "vitesse", 2.2) * real))
	if absf(frame_zoom - target) < 0.002:
		frame_zoom = target
	return true


## Moment de la mort (hero_fall.gd) : la caméra reste là où le héros est tombé (null : elle le suit).
## Indépendant des réglages de secousse : sans cela, la chute se jouerait hors de l'écran.
var hold_at = null


func hold_view(at) -> void:
	hold_at = at
	_cam_dirty = true


func hold_offset() -> Vector2:
	if hold_at == null or main == null or main.player == null:
		return Vector2.ZERO
	return (hold_at as Vector2) - main.player.position


func focus_offset() -> Vector2:
	if _focus.is_empty() or main == null or main.player == null:
		return Vector2.ZERO
	var to: Vector2 = _focus["pos"] - main.player.position
	var frac := float(_focus.get("frac", -1.0))
	var reach := float(_focus.get("reach", -1.0))
	to *= frac if frac > 0.0 else feel("camera", "focus_frac", 0.4)
	to = to.limit_length(reach if reach > 0.0 else feel("camera", "focus_max", 160.0))
	return to * Settings.shake_strength() * _envelope(_focus, float(_focus.get("rise", 0.3)))


func _step_camera(real: float) -> void:
	for e in [_zoom, _focus]:
		if not e.is_empty():
			e["t"] += real
	if not _zoom.is_empty() and _zoom["t"] >= _zoom["dur"]:
		_zoom = {}
	if not _focus.is_empty() and _focus["t"] >= _focus["dur"]:
		_focus = {}
	_kick *= exp(-feel("camera", "kick_decay", 16.0) * real)
	if _kick.length() < 0.05:
		_kick = Vector2.ZERO
	var cam: Camera2D = main.camera if main != null and main.get("camera") != null else null
	if cam == null or not is_instance_valid(cam):
		return
	if _step_framing(real):
		_cam_dirty = true
	var shake: Vector2 = main.fx.shake_offset if main.get("fx") != null else Vector2.ZERO
	var active := _kick != Vector2.ZERO or not _zoom.is_empty() or not _focus.is_empty()
	if Settings.shake_strength() <= 0.0:
		_kick = Vector2.ZERO
		_zoom = {}
		_focus = {}
		active = false
	if hold_at != null:
		active = true
	# Zoom de base changé (option « Zoom de la caméra », cadrage d'une scène) : appliqué aussitôt.
	var base := zoom_base * Settings.camera_zoom_scale()
	if base != _zoom_seen:
		_zoom_seen = base
		_cam_dirty = true
	if active or _cam_dirty or shake != Vector2.ZERO or cam.offset != frame_bias:
		cam.offset = frame_bias + shake + _kick + focus_offset() + hold_offset()
		var z := zoom_now()
		if cam.zoom.x != z:
			cam.zoom = Vector2(z, z)
	_cam_dirty = active
	_paper_view(cam)


func _process(delta: float) -> void:
	# Temps réel : delta est ralenti avec le jeu (comme dans fx.gd), et suit --fixed-fps.
	var real := clampf(delta / maxf(Engine.time_scale, 0.01), 0.0, 0.1)
	_clock += real
	_trait_vivant()
	if get_tree().paused:
		# Menu ouvert : rien ne bouge et le jeu ne reste pas ralenti derrière le menu.
		_end_frame()
		if Engine.time_scale != 1.0:
			Engine.time_scale = 1.0
		return
	_step_gather(real)
	_step_frame(real)
	_step_slow(real)
	_step_camera(real)


# =============================================================================================
# Accroches (fx.gd, heart.gd, main.elite_killed)
# =============================================================================================

## Critique lourd (fx.impact) : plus d'impact frame (réservées aux boss, elles noyaient l'écran) ;
## fx.gd dessine un trait d'encre discret sur la cible, ici un petit à-coup dans le sens du coup.
func on_crit_heavy(pos: Vector2) -> void:
	if main != null and main.player != null:
		camera_kick(pos - main.player.position, feel("camera", "crit_heavy_kick", 0.5))


## Mort d'une élite (main.elite_killed) : impact frame « encre » forte (alternance papier/encre),
## à-coup et zoom bref. Pas de ralenti (réservé aux Cœurs et aux boss).
func on_elite_kill(e) -> void:
	if e == null or not is_instance_valid(e):
		return
	var ghost := {"kind": str(e.get("kind_id")), "pos": e.position, "r": float(e.radius), "face": e.get("face") if e.get("face") is Vector2 else Vector2.RIGHT,
		"sprite": Remains.enemy_frame(e)}
	impact_frame(feel("impact_frame", "elite_kill", 0.85), [ghost], "encre")
	Rumble.play("elite_kill")
	if main != null and main.player != null:
		camera_kick(e.position - main.player.position, feel("camera", "elite_kick", 0.8))
	zoom_pulse(feel("camera", "elite_zoom", 0.25), feel("camera", "elite_zoom_time", 0.35))


func _boss() -> Node2D:
	if main == null or not main.has_method("active_arena"):
		return null
	var a = main.active_arena()
	if a == null:
		return null
	var b = a.get("boss")
	return b if b != null and is_instance_valid(b) else null


## Changement de phase d'un boss (fx.boss_phase) : concentration vers le boss, puis impact frame
## aux couleurs de la région qui éclate et retombe en fondu ; cadrage, zoom et ralenti.
## burst (Callable(pos)) : l'onde et la secousse de fx.gd, lancées avec l'explosion. Vrai si le
## moment s'en charge (sinon fx.gd les lance tout de suite).
func on_boss_phase(pos: Vector2, burst := Callable()) -> bool:
	return boss_moment("boss_phase", _boss(), pos, burst)


## Mort d'un boss (fx.boss_kill) : la plus longue concentration, puis la plus forte impact frame,
## en alternance, qui retombe lentement ; long ralenti. Le boss final a son propre dernier coup.
func on_boss_kill(pos: Vector2, burst := Callable()) -> bool:
	var b := _boss()
	if b != null and b.get("grand_finale") == true:
		_final_blow(b, pos)
		return false
	return boss_moment("boss_kill", b, pos, burst)


## Grand moment de boss (key : « boss_phase » ou « boss_kill », réglages feel.json › boss_impact) :
##   1. concentration (gather s réelles) : le ralenti s'enfonce, la caméra glisse et zoome vers le
##      boss, l'écran se referme sur lui dans la couleur complémentaire de la région, des traits
##      d'encre sont aspirés vers lui de plus en plus vite ;
##   2. explosion : impact frame « region » tenue frames × per s, rayons qui jaillissent, onde ;
##   3. fondu (release s) : rayons et onde s'éloignent, le fond pâlit, les silhouettes reprennent
##      leurs couleurs.
## Sans éclairs (option à 0, effets réduits) : pas de concentration, l'impact frame est un contour.
## opts : gather (durée imposée de la concentration, ex. le temps qui reste avant le drop), style
## (« region » par défaut, « encre » pour le drop), manual (vrai : la concentration attend
## explode_now(), au plus gather + manual_margin s ; le drop la fait éclater sur le premier temps).
func boss_moment(key: String, b: Node2D, pos: Vector2, burst := Callable(), opts := {}) -> bool:
	if _benchmark() or not is_inside_tree():
		return false
	var force := feel("impact_frame", key, 1.0)
	if not _gather.is_empty() and force <= float(_gather["force"]):
		# Un moment plus faible pendant la concentration d'un plus fort : son onde part quand même.
		if burst.is_valid():
			burst.call(pos)
		return true
	var gather := float(opts.get("gather", feel("boss_impact", key + "_gather", 0.6)))
	var manual := bool(opts.get("manual", false))
	if Settings.flash_strength() <= 0.0:
		manual = false
		gather = 0.0
	var region := _region_of(pos)
	var streaks: Array = []
	for i in int(feel("boss_impact", "streaks", 22.0)):
		streaks.append({"a": TAU * (i + _roll() * 0.8) / feel("boss_impact", "streaks", 22.0), "o": _roll(),
			"v": 1.2 + _roll() * 1.3, "w": 0.6 + _roll() * 0.9})
	_gather = {"key": key, "t": 0.0, "dur": gather, "pos": pos, "node": b, "force": force, "region": region,
		"burst": burst, "streaks": streaks, "style": str(opts.get("style", "region")), "manual": manual,
		"limit": gather + feel("boss_impact", "manual_margin", 0.6)}
	gathers += 1
	var total := gather + feel("boss_impact", key + "_after", 1.0)
	# Ralenti, cadrage et zoom couvrent les deux temps : ils montent pendant la concentration.
	# Le drop : pas de ralenti (l'attente suit la grille du morceau, et sans son le temps du jeu la
	# compte : un ralenti la décalerait) ; le combat reprend en mesure, à pleine vitesse.
	var slow_dur := 0.0 if key == "boss_drop" else feel("slowmo", key, 1.0)
	if slow_dur > 0.0:
		slowmo(slow_dur, feel("slowmo", key + "_speed", 0.4), feel("slowmo", key + "_speed", 0.4))
	var rise := clampf(gather / maxf(total, 0.01), 0.1, 0.8)
	focus(pos, maxf(total, feel("camera", key + "_focus", 1.0)), rise)
	zoom_pulse(feel("camera", key + "_zoom", 0.5), maxf(total, feel("camera", key + "_zoom_time", 0.8)), rise)
	if gather <= 0.0:
		_explode()
	else:
		queue_redraw()
	return true


func in_gather() -> bool:
	return not _gather.is_empty()


func _gather_pos() -> Vector2:
	var n = _gather.get("node")
	if n != null and is_instance_valid(n) and n is Node2D:
		_gather["pos"] = n.global_position
	return _gather["pos"]


func _step_gather(real: float) -> void:
	if _gather.is_empty() or frozen:
		return
	_gather["t"] += real
	_gather_pos()
	# L'image tremble de plus en plus fort pendant la concentration (dosé par l'option des secousses).
	if main != null and main.get("fx") != null:
		var u := clampf(float(_gather["t"]) / maxf(float(_gather["dur"]), 0.001), 0.0, 1.0)
		main.fx.shake(feel("boss_impact", "gather_tremble", 0.5) * u * u * real * 4.0)
	var end := float(_gather["limit"]) if _gather.get("manual", false) else float(_gather["dur"])
	if float(_gather["t"]) >= end:
		_explode()
	else:
		queue_redraw()


## Le combat reprend sur le premier temps (BossBase._music_resume) : la concentration du drop éclate
## maintenant ; sans concentration en cours (son coupé, drop trop court), l'impact frame éclate tout
## de suite. Rien si ce drop vient d'éclater.
func boss_drop(b: Node2D) -> void:
	if not _gather.is_empty() and _gather["key"] == "boss_drop":
		_explode()
		return
	if _clock - _last_drop < 0.8:
		return
	boss_moment("boss_drop", b, b.global_position if b != null else Vector2.ZERO, Callable(), {"gather": 0.0, "style": "encre"})


## Début de la concentration du drop, « left » s avant la reprise (BossBase._follow_music).
func boss_drop_gather(b: Node2D, left: float) -> bool:
	return boss_moment("boss_drop", b, b.global_position, Callable(), {"gather": left, "style": "encre", "manual": true})


## Explose la concentration en cours, s'il y en a une.
func explode_now() -> void:
	if not _gather.is_empty():
		_explode()


## Fin de la concentration : l'impact frame éclate, avec l'onde et la secousse de fx.gd.
func _explode() -> void:
	var g := _gather
	_gather = {}
	var key: String = g["key"]
	var pos := _gather_pos_of(g)
	var b = g.get("node")
	var cibles: Array = [b] if b != null and is_instance_valid(b) else [{"pos": pos, "r": 40.0, "kind": ""}]
	if key == "boss_drop":
		_last_drop = _clock
	impact_frame(float(g["force"]), cibles, str(g.get("style", "region")), str(g["region"]), 0.0, {
		"frames": int(feel("boss_impact", key + "_frames", 3.0)),
		"per": feel("boss_impact", key + "_per", 0.12),
		"alternate": feel("boss_impact", key + "_alternate", 0.0) > 0.0,
		"release": feel("boss_impact", key + "_release", 0.5)})
	var burst: Callable = g["burst"]
	if burst.is_valid():
		burst.call(pos)
	if key == "boss_phase" or key == "boss_drop":
		Rumble.play("boss_phase")
	else:
		Rumble.play("boss_kill")
	if main != null and main.player != null:
		camera_kick(pos - main.player.position, 1.0)
	queue_redraw()


func _gather_pos_of(g: Dictionary) -> Vector2:
	var n = g.get("node")
	if n != null and is_instance_valid(n) and n is Node2D:
		return n.global_position
	return g["pos"]


## Concentration : l'écran se referme vers le boss (anneau de la couleur du fond de l'impact frame
## qui se resserre), traits d'encre aspirés vers lui, cercles qui se contractent, point qui s'allume.
## Tout monte en continu (aucun éclair) ; dosé par l'option des éclairs.
func _draw_gather() -> void:
	var k := clampf(Settings.flash_strength(), 0.0, 1.0)
	if k <= 0.0:
		return
	var u := clampf(float(_gather["t"]) / maxf(float(_gather["dur"]), 0.001), 0.0, 1.0)
	var e := u * u
	var at: Vector2 = _gather["pos"]
	var cols := colors("region", "A", str(_gather["region"]))
	var back: Color = cols[0]
	var sil: Color = cols[1]
	if _gather.get("style", "region") == "encre":
		# Drop : l'encre se referme sur le boss, les traits aspirés sont du papier.
		cols = colors("encre", "B", "")
		back = cols[0]
		sil = cols[1]
	var vp := get_viewport()
	var rect: Rect2 = vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()
	var far := 0.0
	for c in [rect.position, rect.end, Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y)]:
		far = maxf(far, at.distance_to(c))
	far += 40.0
	var core := feel("boss_impact", "gather_core", 170.0)
	# L'écran se referme : anneau du bord jusqu'à un rayon qui se resserre, bord intérieur adouci.
	var inner := lerpf(far, core, Anim.ease_out(u))
	var dark := feel("boss_impact", "gather_veil", 0.78) * e * k
	if far - inner > 1.0:
		draw_arc(at, (far + inner) * 0.5, 0.0, TAU, 72, Color(back, dark), far - inner, true)
		for j in 3:
			var soft := 26.0 * (j + 1)
			draw_arc(at, inner - soft * 0.5, 0.0, TAU, 72, Color(back, dark * (0.55 - 0.17 * j)), soft, true)
	# Traits aspirés : chacun file du bord vers le boss, de plus en plus vite, de plus en plus long.
	var t := float(_gather["t"])
	for s in _gather["streaks"]:
		var d := Vector2.from_angle(float(s["a"]))
		var ph := fposmod(float(s["o"]) + t * float(s["v"]) * (0.8 + 2.2 * u), 1.0)
		var head := lerpf(far, core * 0.35, ph * ph)
		var length := (40.0 + 260.0 * e) * float(s["w"])
		var tail := minf(head + length, far)
		var w := (1.5 + 4.5 * e) * float(s["w"])
		var a := (0.25 + 0.75 * u) * k * smoothstep(0.0, 0.15, ph) * (1.0 - smoothstep(0.85, 1.0, ph))
		if tail - head < 2.0 or a <= 0.01:
			continue
		var side := d.orthogonal()
		draw_colored_polygon(PackedVector2Array([at + d * head, at + d * tail + side * w, at + d * tail - side * w]), Color(sil, a))
	# Cercles qui se contractent vers le point d'impact, de plus en plus serrés.
	for j in 3:
		var c := fposmod(t * (1.4 + 2.6 * u) + j / 3.0, 1.0)
		var r := lerpf(core * 1.6, 6.0, c * c)
		draw_arc(at, r, 0.0, TAU, 48, Color(sil, 0.7 * k * u * (1.0 - c)), 2.0 + 3.0 * e, true)
	# Le point d'impact se charge.
	draw_circle(at, 3.0 + 14.0 * e, Color(sil, 0.85 * k * u))


## Explosion d'un boss : une onde de la couleur des silhouettes part du point d'impact et s'éloigne,
## puis une seconde, plus fine (l'impact se propage au lieu de s'éteindre net).
func _draw_burst(rect: Rect2) -> void:
	var at: Vector2 = _frame["pos"]
	var age := float(_frame.get("age", 0.0))
	var span := float(_frame["seq"].size()) * float(_frame["per"]) + float(_frame["release"])
	var far := rect.size.length() * 0.6
	var k := clampf(Settings.flash_strength(), 0.0, 1.0)
	var waves := int(feel("boss_impact", "waves", 3.0))
	for j in waves:
		var u := clampf((age - 0.22 * j) / maxf(span * (0.7 + 0.15 * j), 0.01), 0.0, 1.0)
		if u <= 0.0 or u >= 1.0:
			continue
		var r := far * Anim.ease_out(u)
		var col := Color(shown_sil, (1.0 - u) * k * (0.95 - 0.25 * j))
		draw_arc(at, r, 0.0, TAU, 96, col, (34.0 - 9.0 * j) * (1.0 - u) + 2.0, true)
	# Éclaboussure d'encre : des taches projetées du point d'impact, qui ralentissent et pâlissent.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4421 + impact_frames
	var fly := Anim.ease_out(clampf(age / maxf(span * 0.6, 0.01), 0.0, 1.0))
	var fade := 1.0 - smoothstep(0.55, 1.0, clampf(age / maxf(span, 0.01), 0.0, 1.0))
	for i in int(feel("boss_impact", "blots", 16.0)):
		var d := Vector2.from_angle(rng.randf() * TAU)
		var dist := rng.randf_range(0.25, 0.85) * far * fly
		var size := rng.randf_range(10.0, 34.0) * (0.6 + 0.4 * fly)
		var c := at + d * dist
		var col := Color(shown_sil, 0.9 * k * fade)
		draw_circle(c, size, col)
		# Coulure : deux gouttes derrière la tache, vers le point d'impact.
		draw_circle(c - d * size * 1.5, size * 0.45, col)
		draw_circle(c - d * size * 2.4, size * 0.25, col)


## Cœur purifié (heart.gd › purify) : impact frame aux couleurs de la région du Cœur, ralenti.
func on_heart(heart) -> void:
	if heart == null:
		return
	var center: Vector2 = heart.get("center") if heart.get("center") is Vector2 else heart.position
	var body = heart.get("body")
	var cibles: Array = [body] if body is Node2D and is_instance_valid(body) else [{"pos": center, "r": 40.0, "kind": ""}]
	impact_frame(feel("impact_frame", "heart", 0.95), cibles, "region", str(heart.get("region")) if heart.get("region") != null else "")
	Rumble.play("heart")
	_big_moment("heart", center)


## Le dernier coup du boss final : une impact frame en encre tenue longtemps (papier, puis encre),
## un ralenti presque à l'arrêt, et tout l'affichage qui se distord (final_blow.gd). Dosage :
## feel.json › final_blow.
func _final_blow(b: Node2D, pos: Vector2) -> void:
	impact_frame(1.0, [b], "encre", "", feel("final_blow", "hold", 0.42))
	focus(pos, feel("final_blow", "focus", 3.2), 0.15, 0.6, 300.0)
	zoom_pulse(1.0, feel("final_blow", "zoom_time", 2.6))
	slowmo(feel("final_blow", "slowmo", 3.4), feel("final_blow", "speed", 0.05), feel("final_blow", "speed", 0.05))
	if Settings.reduce_effects or Settings.shake_strength() <= 0.0 or _benchmark():
		return
	var warp = load("res://scripts/final_blow.gd").new()
	warp.main = main
	get_tree().root.add_child(warp)
	warp.start(b, pos, Settings.shake_strength())
	_warp = warp


## Arrête tout moment en cours (impact frame, ralenti, caméra, distorsion) : tests visuels.
func stop_all() -> void:
	_gather = {}
	_end_frame()
	_slow = {}
	_zoom = {}
	_focus = {}
	_apply_time()
	if _warp != null and is_instance_valid(_warp):
		_warp.queue_free()
	_warp = null


func _big_moment(key: String, pos: Vector2) -> void:
	focus(pos, feel("camera", key + "_focus", 1.0))
	zoom_pulse(feel("camera", key + "_zoom", 0.5), feel("camera", key + "_zoom_time", 0.8))
	slowmo(feel("slowmo", key, 1.0), feel("slowmo", key + "_speed", 0.4))

## Cœur de flétrissure d'une région (trois par région depuis le jalon 10, posés par main.gd aux
## emplacements « heart › spots » du fichier de la région, voir Regions.heart_spots) : une structure
## qui fait naître des Flétris tant qu'elle vit. Pour la purifier, le Porte-Graine tient la zone qui
## l'entoure pendant hold_time secondes, sous des vagues d'ennemis. La purification pose son drapeau
## (« <région>_coeur<n>_purifie », Regions.heart_part_flag) et lance une vague de vie ; avec le
## dernier Cœur de la région, le drapeau de la région (« <région>_coeur_purifie ») est posé et
## l'arène du boss s'ouvre (boss_arena.gd). Les réglages (zone, durée, vagues, textes) sont lus dans
## la section « heart » de data/regions/<région>.json ; un emplacement peut changer la zone, la durée,
## la vague de vie et la taille du Cœur. Sans section, ceux du Cœur de Ronce.
##
## Ce nœud est au niveau du sol (sous les personnages) : il dessine la zone à tenir. Le Cœur
## lui-même (Body) est rangé dans le calque trié en profondeur, avec les arbres et les personnages.
extends Node2D

signal purified
## Crochets visuels (sans logique de jeu), pour les événements du monde (refonte du monde, tâche E) :
## chaque seconde tenue pendant le siège (k : avancée, 0 à 1), et l'éclosion de la purification
## (aussi au chargement d'une partie où il l'est déjà : with_wave faux). Voir on_siege_tick, on_purified.
signal siege_ticked(k: float)
signal bloomed(with_wave: bool)

const BossBar = preload("res://scripts/boss_bar.gd")
const Assist = preload("res://scripts/assist.gd")
const Difficulty = preload("res://scripts/difficulty.gd")
const Content = preload("res://scripts/content.gd")
const Regions = preload("res://scripts/regions.gd")
const EnemyScript = preload("res://scripts/enemy.gd")
const LieuxBake = preload("res://scripts/world_bake/lieux_bake.gd")
const Demo = preload("res://scripts/demo.gd")

## Position de repli sans scène de jeu (main.region_center) : dans la direction de la branche
## Ronce de l'arbre (milieu de son secteur), à mi-distance du bord du monde.
const FALLBACK_CENTER := Vector2(750.0, -1299.0)
## Hors de la zone, l'avancée retombe lentement (jamais d'un coup, même après une mort).
const DECAY := 0.5
## Rayon du Grand Cœur lui-même (obstacle) ; les autres Cœurs de la région sont plus petits (« size »).
const BODY_RADIUS := 44.0
## Le Cœur ne s'anime et ne fait naître des Flétris que si le joueur est à moins de WAKE.
const WAKE := 800.0
## Grande vague de vie à la purification : durée.
const LIFE_TIME := 2.2
## Éclosion visuelle de la purification : le Cœur flétri fond dans le purifié, qui s'ouvre (s).
const BLOOM_TIME := 1.1

var main
## Région du Cœur (data/regions/<région>.json) et son drapeau de purification.
var region := "ronce"
## Rang du Cœur dans sa région (0, 1, 2), nombre de Cœurs de la région, et son drapeau à lui
## (« ronce_coeur1_purifie »). Le drapeau de la région (region_flag) ouvre l'arène.
var index := 0
var count := 1
var flag := "ronce_coeur1_purifie"
var region_flag := "ronce_coeur_purifie"
## Le Grand Cœur, au centre de la région et au pied de l'arène (Regions.heart_spots › great).
var great := true
## Taille du Cœur (1 pour le Grand Cœur) et rayon de son obstacle.
var size := 1.0
var body_radius := BODY_RADIUS
var title := "Cœur de flétrissure" # i18n (traduit à l'affichage)
## Rayon de la zone à tenir, et durée à y passer.
var zone := 240.0
var hold_time := 30.0
## Flétris nés au repos : un toutes les spawn_every secondes, idle_max en même temps au plus.
var spawn_every := 3.5
var idle_max := 6
var idle_kind := "fletri"
## Vagues pendant le siège : une toutes les wave_every secondes, de plus en plus fournies
## (wave_base + wave_growth par vague). Chaque ennemi est l'une des deux sortes de wave_kinds (la
## seconde avec la chance second_share) ; à partir de la vague big_from, le premier est big_kind.
var wave_every := 6.0
var wave_base := 4
var wave_growth := 2
var wave_kinds: Array = ["fletri", "cendreux"]
var second_share := 0.4
var big_kind := "colosse"
var big_from := 2
## Plafonds du siège (équilibrage du 5/12, data/difficulty.json › siege, ou waves › max / max_alive de la
## région) : une vague n'amène pas plus de wave_max créatures, et aucune ne naît tant que alive_max nées du
## siège vivent encore. Sans eux, un siège qui traîne (le héros sort et rentre dans la zone) envoie des
## vagues toujours plus grosses : 4 + 1 par vague, 79 créatures par vague au bout de 7 minutes.
var wave_max := 99
var alive_max := 999
## Grande vague de vie à la purification : rayon final et couleur des fleurs.
var life_radius := 820.0
var life_color := Color.WHITE
var center := FALLBACK_CENTER
## Emplacement lu dans le fichier de la région (sans scène de jeu : celui du centre).
var _spot := {}
## "fletri" (en sommeil), "siege" (zone tenue, vagues) ou "purifie".
var state := "fletri"
## Secondes passées à tenir la zone (0 à hold_time).
var progress := 0.0
var wave_index := 0
var wave_timer := 0.0
var spawn_timer := 2.0
## Flétris nés du Cœur encore en vie.
var spawned: Array = []
## Avancée de la vague de vie (secondes), -1 quand elle est finie ou n'a pas eu lieu.
var life_wave := -1.0
var life_step := 0.0
var t := 0.0
## Temps depuis le dernier dessin (voir _process : redessiné 30 fois par seconde au plus pendant
## le siège, 15 sinon, comme les autres objets animés, docs/performances.md).
var _since_draw := 1.0
## Figé par les tests visuels : la logique ne tourne plus, l'état posé reste affiché.
var frozen := false
var rng := RandomNumberGenerator.new()
var body: Node2D
var bar
## Veines de corruption au sol : [angle, longueur, courbure], tirées une fois.
var _veins: Array = []
## Éclosion (1 à la purification, retombe à 0 en BLOOM_TIME) et secousse d'un battement de siège.
var bloom := 0.0
var jolt := 0.0
## Secondes entières de siège déjà annoncées (on_siege_tick).
var _ticks := 0


## Le Cœur lui-même, dessiné autour de son pied dans le calque trié en profondeur.
class Body extends Node2D:
	var heart

	func _draw() -> void:
		heart.draw_body(self)


## Lit les réglages du Cœur dans le fichier de la région (appelé par _ready).
func configure(id: String) -> void:
	region = id
	region_flag = Regions.heart_flag(id)
	var spots: Array = Regions.heart_spots(id) if Regions.exists(id) else []
	count = maxi(1, spots.size())
	index = clampi(index, 0, count - 1)
	flag = Regions.heart_part_flag(id, index)
	var h := Regions.section(id, "heart")
	title = str(h.get("name", title))
	zone = float(h.get("zone", zone))
	hold_time = float(h.get("hold_time", hold_time))
	if not spots.is_empty():
		_spot = spots[index]
		title = str(_spot["name"])
		zone = float(_spot["zone"])
		hold_time = float(_spot["hold_time"])
		size = float(_spot["size"])
		great = bool(_spot["great"])
	body_radius = BODY_RADIUS * size
	var w: Dictionary = h.get("waves", {})
	wave_every = float(w.get("every", wave_every))
	wave_base = int(w.get("base", wave_base))
	wave_growth = int(w.get("growth", wave_growth))
	wave_kinds = w.get("kinds", wave_kinds)
	second_share = float(w.get("second_share", second_share))
	big_kind = str(w.get("big", big_kind))
	big_from = int(w.get("big_from", big_from))
	var sg: Dictionary = Difficulty.section("siege")
	wave_max = int(w.get("max", sg.get("wave_max", wave_max)))
	alive_max = int(w.get("max_alive", sg.get("alive_max", alive_max)))
	var idle: Dictionary = h.get("idle", {})
	spawn_every = float(idle.get("every", spawn_every))
	idle_max = int(idle.get("max", idle_max))
	idle_kind = str(idle.get("kind", idle_kind))
	life_radius = float(_spot.get("life_radius", h.get("life_radius", life_radius)))
	life_color = Regions.color(h.get("life_color", "saignement/clair"))


func _ready() -> void:
	configure(region)
	if not _spot.is_empty():
		center = _spot["pos"]
	elif main.has_method("region_center"):
		center = main.region_center(region)
	# Tirage propre à chaque Cœur (le Grand Cœur de chaque région garde l'ancien).
	Game.seed_rng(rng, 3 + 10 * maxi(0, Regions.ids().find(region)) + (0 if great else 100 * (index + 1)))
	var shape := RandomNumberGenerator.new()
	shape.seed = 41
	for i in 11:
		_veins.append([TAU * i / 11.0 + shape.randf_range(-0.2, 0.2), shape.randf_range(0.55, 1.0), shape.randf_range(-0.5, 0.5)])
	body = Body.new()
	body.heart = self
	body.position = center
	LieuxBake.prepare(body)
	main.actors_layer.add_child(body)
	bar = BossBar.new()
	main.hud.get_parent().add_child(bar)


## La partie se ferme (retour au titre, sortie) : les images cuites des lieux sont rendues.
func _exit_tree() -> void:
	LieuxBake.clear()


func is_purified() -> bool:
	return state == "purifie"


## Le drapeau du Cœur ou celui de la région (qui vaut pour tous ses Cœurs) est posé.
func flag_set() -> bool:
	return bool(Game.flags.get(flag, false)) or bool(Game.flags.get(region_flag, false))


func _process(delta: float) -> void:
	t += delta
	bloom = maxf(0.0, bloom - delta / BLOOM_TIME)
	jolt = maxf(0.0, jolt - delta * 3.0)
	# Rien à animer quand le Cœur est loin de l'écran (avec trois régions, deux Cœurs tombaient
	# souvent à moins de 1600 px du joueur sans être visibles) : on regarde le cadre de la caméra.
	_since_draw += delta
	if _since_draw < (1.0 / 30.0 if state == "siege" or bloom > 0.0 else 1.0 / 15.0) - 0.001:
		return
	if not frozen and main.player.position.distance_squared_to(center) < 1600.0 * 1600.0 and _near_view():
		_since_draw = 0.0
		_keep_baked()
		queue_redraw()
		body.queue_redraw()


## Le Cœur (zone comprise, plus une marge) touche le cadre visible.
func _near_view() -> bool:
	var vp := get_viewport()
	if vp == null:
		return true
	var view := vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()
	return view.grow(zone + 420.0).has_point(center)


func _physics_process(delta: float) -> void:
	if frozen:
		return
	# Le drapeau fait foi : une partie chargée retrouve le Cœur déjà purifié.
	if flag_set() and state != "purifie":
		_set_purified(false)
	if state == "purifie":
		_life_wave_step(delta)
		return
	# Banc du Cœur : le siège attend que l'approche soit cuite (main.bench_prepared).
	if main.benchmark and (main.bench_scene != "coeur" or not main.bench_prepared()):
		return
	var p = main.player
	var to: Vector2 = p.position - center
	var d := to.length()
	if d < body_radius + p.radius and d > 0.01:
		p.position = center + to / d * (body_radius + p.radius)
	spawned = spawned.filter(func(e): return is_instance_valid(e) and not e.dead and not e.is_queued_for_deletion())
	if d < zone:
		if state == "fletri":
			state = "siege"
			wave_index = 0
			wave_timer = 1.0
		progress += delta
		if state == "siege" and int(progress) > _ticks:
			_ticks = int(progress)
			on_siege_tick(ratio())
	else:
		progress = maxf(0.0, progress - delta * DECAY)
		_ticks = mini(_ticks, int(progress))
		if state == "siege" and progress <= 0.0:
			state = "fletri"
	if state == "siege":
		wave_timer -= delta
		if wave_timer <= 0.0:
			wave_timer = wave_every
			_spawn_wave()
		# Un seul siège affiché à la fois : celui du Cœur assiégé le plus proche. Un siège laissé en plan
		# (sa flétrissure regagne du terrain) ne superpose plus sa barre à celle du nouveau (retour du 28/11).
		if shows_bar():
			update_bar(d < zone)
		else:
			bar.hide_bar()
		if progress >= hold():
			purify()
	else:
		bar.hide_bar()
		if d < WAKE:
			spawn_timer -= delta
			if spawn_timer <= 0.0:
				spawn_timer = spawn_every
				if spawned.size() < idle_max:
					_spawn(center + Vector2.from_angle(rng.randf() * TAU) * (body_radius + 30.0), idle_kind)


## Vrai si ce Cœur porte la barre de siège : il est assiégé et c'est le plus proche du joueur parmi
## les Cœurs assiégés.
func shows_bar() -> bool:
	if state != "siege":
		return false
	var p = main.player
	var mine: float = p.position.distance_squared_to(center)
	if "all_hearts" in main:
		for h in main.all_hearts:
			if h != self and is_instance_valid(h) and h.state == "siege" and p.position.distance_squared_to(h.center) < mine:
				return false
	return true


## Temps à tenir réellement : hold_time, raccourci par le Souffle (assist.gd) après des sièges perdus.
func hold() -> float:
	return hold_time * Assist.heart_hold_mult(flag)


## Le joueur est mort pendant le siège : le Cœur se rendort, tout est à recommencer.
## Renvoie true s'il y avait un siège en cours.
func reset_siege() -> bool:
	if state != "siege":
		return false
	state = "fletri"
	progress = 0.0
	_ticks = 0
	wave_index = 0
	wave_timer = 0.0
	spawn_timer = 2.0
	spawned = []
	bar.hide_bar()
	return true


## Barre du siège : ce qu'il reste de flétrissure, et le temps à tenir encore.
func update_bar(inside: bool) -> void:
	bar.show_bar(Loc.data(title), 1.0 - progress / hold(),
		Loc.t("Tiens la zone : %d s") % ceili(hold() - progress) if inside else Loc.t("Reviens dans la zone : la flétrissure regagne du terrain"), Art.ec("cendre", "sombre").lerp(Art.c("danger"), 0.5))


## Une vague arrive d'un même côté, en arc, juste hors de la zone.
func _spawn_wave() -> void:
	# Souffle (assist.gd) : un Cœur où le joueur a déjà échoué envoie des vagues un peu plus légères.
	var count := maxi(1, mini(wave_base + wave_growth * wave_index, wave_max) - Assist.heart_wave_cut(flag))
	count = mini(count, maxi(0, alive_max - spawned.size()))
	var base := rng.randf() * TAU
	for i in count:
		var kind: String = wave_kinds[1] if rng.randf() < second_share else wave_kinds[0]
		if wave_index >= big_from and i == 0:
			kind = big_kind
		var a := base + rng.randf_range(-0.7, 0.7)
		_spawn(center + Vector2.from_angle(a) * rng.randf_range(zone + 190.0, zone + 300.0), kind)
	main.fx.ring(center, body_radius, zone, 0.5, Color(Art.ec("cendre"), 0.7), 4.0)
	wave_index += 1


func _spawn(pos: Vector2, kind: String) -> void:
	var e = main.spawn_enemy_at(pos, EnemyScript.kind_index(kind))
	spawned.append(e)


## Purifie le Cœur : drapeau, vague de vie, ennemis proches purifiés. Le dernier Cœur de la région
## pose le drapeau de la région, donne sa récompense et ouvre l'arène.
func purify() -> void:
	if state == "purifie":
		return
	Game.flags[flag] = true
	# Souffle (assist.gd) : la purification efface l'aide de ce Cœur et la passe difficile.
	Assist.note_heart_victory(flag)
	Assist.clear_struggle()
	_set_purified(true)
	Sfx.play("coeur", center)
	if main.get("moments") != null:
		main.moments.on_heart(self)
	var done := Regions.hearts_done(region, Game.flags) if Regions.exists(region) else count
	var needed := Demo.hearts_needed(region) if Regions.exists(region) else count
	if done >= needed:
		Game.flags[region_flag] = true
		# Récompense de la région (« heart › reward ») : une fois, avec le dernier Cœur.
		var reward: Dictionary = Content.rewards().get("coeur", {}).get(region, {})
		Game.grant_points(int(reward.get("points", 1)), "coeur", region + "_coeur")
	for i in 3:
		main.fx.ring(center, body_radius, life_radius * (0.4 + 0.3 * i), 0.9 + 0.5 * i, Color(Art.ec("seve"), 0.9), 6.0)
	for e in main.enemies_near(center, zone + 420.0):
		if e.has_method("purge"):
			e.purge()
		else:
			e.take_damage(e.hp + 1.0, false)
	main.request_autosave()
	purified.emit()


func _set_purified(with_wave: bool) -> void:
	state = "purifie"
	progress = hold_time
	spawned = []
	life_wave = 0.0 if with_wave else -1.0
	life_step = 0.0
	if bar != null:
		bar.hide_bar()
	on_purified(with_wave)
	queue_redraw()
	body.queue_redraw()


## Crochet visuel : une seconde de plus tenue pendant le siège. Le Cœur sursaute (il cède) ; les
## événements du monde s'y accrochent (siege_ticked).
func on_siege_tick(k: float) -> void:
	jolt = 1.0
	siege_ticked.emit(k)


## Crochet visuel : le Cœur éclôt (with_wave : vraie purification, faux : partie chargée).
func on_purified(with_wave: bool) -> void:
	bloom = 1.0 if with_wave else 0.0
	bloomed.emit(with_wave)


## La vie avance en vague depuis le Cœur : le sol reverdit par anneaux de plus en plus larges.
func _life_wave_step(delta: float) -> void:
	if life_wave < 0.0:
		return
	life_wave += delta
	life_step -= delta
	if life_step <= 0.0:
		life_step = 0.12
		var k := clampf(life_wave / LIFE_TIME, 0.0, 1.0)
		var r := lerpf(140.0, life_radius, k)
		main.ground.paint(center, r, 0.3)
		main.flora.spawn_patch(center, r, 7, life_color)
	if life_wave >= LIFE_TIME:
		life_wave = -1.0


## Zone à tenir, au sol : quelques veines de corruption, un anneau en tirets couleur de braise,
## et l'arc de sève qui se remplit avec l'avancée. Purifié : une clairière qui respire.
func _draw() -> void:
	var seve := Art.ec("seve")
	if state == "purifie":
		var b := 0.5 + 0.5 * sin(t * TAU / Anim.DUREE["respiration"])
		draw_circle(center, zone * 0.62, Color(seve, 0.05 + 0.03 * b))
		draw_arc(center, zone * 0.62, 0.0, TAU, 72, Color(seve, 0.12 + 0.06 * b), Art.TRAIT, true)
		return
	# Démo : le Cœur d'une région fermée reste visible derrière la haie, sans sa zone à tenir (son anneau
	# passait par-dessus la ronce, dans la région de la démo).
	if not Demo.region_open(region):
		return
	var k := clampf(progress / hold(), 0.0, 1.0)
	var braise := Art.ec("cendre")
	var siege := state == "siege"
	draw_circle(center, zone, Color(Art.ec("cendre", "sombre"), 0.16 if siege else 0.1))
	for v in _veins:
		var a: float = v[0]
		var pts := PackedVector2Array()
		for i in 7:
			var u := i / 6.0
			pts.append(center + Vector2.from_angle(a + v[2] * u * u) * lerpf(body_radius * 0.6, zone * v[1], u))
		# La vie remonte les veines depuis le bord à mesure que la zone est tenue.
		draw_polyline(pts, Color(Art.c("ennemi").darkened(0.45), 0.7).lerp(Color(Art.c("decor_vivant"), 0.7), k), 5.0, true)
		var glow := braise.lerp(seve, k)
		glow.a = 0.25 + 0.2 * sin(t * 3.0 + a)
		draw_polyline(pts, glow, Art.TRAIT_FIN, true)
	var pulse := 0.5 + 0.5 * sin(t * (5.0 if siege else 2.0))
	var ring := braise.lerp(Art.ec("cendre", "clair"), pulse * 0.5)
	ring.a = 0.7 if siege else 0.4
	# Anneau en tirets : la limite de la zone, qui tourne lentement.
	var dashes := 40
	for i in dashes:
		var a0 := TAU * i / dashes + t * 0.08
		draw_arc(center, zone, a0, a0 + TAU / dashes * 0.55, 4, ring, Art.TRAIT_FORT if siege else Art.TRAIT, true)
	if k > 0.0:
		draw_arc(center, zone - 10.0, 0.0, TAU, 96, Color(Art.c("contour"), 0.35), 8.0, true)
		draw_arc(center, zone - 10.0, -PI / 2.0, -PI / 2.0 + TAU * k, 96, seve, 6.0, true)
		draw_circle(center + Vector2.from_angle(-PI / 2.0 + TAU * k) * (zone - 10.0), 5.0, Art.ec("seve", "clair"))


## Le Cœur lui-même, dessiné par les dessins de sa région (Regions.art : scripts/region_art/<art>.gd,
## region_art.gd par défaut), vu de trois quarts, pied au sol. Sa partie fixe est cuite en images
## (LieuxBake : flétri, flétri qui a cédé, purifié) : le flétri fond dans celui qui a cédé à mesure que
## la zone est tenue, il bat (plus vite pendant le siège) et sursaute à chaque seconde tenue ; purifié,
## il éclôt (fondu et ouverture) puis respire. Sa partie animée (lueur, braises, halo) est dessinée à
## chaque image. Sans images cuites (pas encore, ou sans rendu), tout est dessiné en direct.
func draw_body(c: CanvasItem) -> void:
	var art := _art()
	var key := _bake_key()
	var k := ratio()
	var p := pulse()
	# Respiration lente à peine visible (la silhouette reste stable), battement franc pendant le siège.
	var sq := 1.0 + (p - 1.0) * (0.7 if state == "siege" else 0.25) + 0.03 * jolt
	var shake := sin(t * 60.0) * 1.5 * jolt
	if state == "purifie":
		if bloom > 0.0:
			# Éclosion : le flétri s'efface pendant que le purifié s'ouvre depuis le sol.
			var u := Anim.ease_out(1.0 - bloom)
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 1.0 + 0.08 * bloom))
			_body_image(c, art, key, "f1", false, 1.0, Color(1, 1, 1, bloom))
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(0.75 + 0.25 * u, 0.55 + 0.45 * u))
			_body_image(c, art, key, "p", true, 1.0, Color(1, 1, 1, u))
		else:
			var b := 0.5 + 0.5 * sin(t * TAU / Anim.DUREE["respiration"])
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 1.0 + 0.015 * b))
			_body_image(c, art, key, "p", true, 1.0, Color.WHITE)
	else:
		c.draw_set_transform(Vector2(shake, 0.0), 0.0, Vector2(1.0 / sqrt(sq), sq))
		_body_image(c, art, key, "f0", false, 0.0, Color.WHITE)
		if k > 0.0:
			_body_image(c, art, key, "f1", false, 1.0, Color(1, 1, 1, k))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	art.heart_live(c, self, size)


## Une image du Cœur : cuite si elle l'est, sinon dessinée en direct (alpha : fondu).
func _body_image(c: CanvasItem, art: GDScript, key: String, cell: String, pur: bool, k: float, mod: Color) -> void:
	if mod.a <= 0.01:
		return
	# Les images cuites ne vont que sur un nœud qui a le matériau des lieux cuits (une planche qui fait
	# dessiner le Cœur ailleurs le dessine en direct, sans dépendre de ce qui a déjà été cuit).
	if c.material != null and LieuxBake.draw(c, key, cell, Vector2.ZERO, 1.0, mod):
		return
	if mod.a < 0.5:
		return
	art.heart_body(c, region, size, pur, k)


func _art() -> GDScript:
	return Regions.art(region) if Regions.exists(region) else load(Regions.BASE_ART)


## Jeu d'images cuites du Cœur : par région et par taille (deux petits Cœurs d'une région le partagent).
func _bake_key() -> String:
	if _key_region != region or _key_size != size:
		_key_region = region
		_key_size = size
		_key = "coeur/%s/%.2f" % [region, size]
	return _key


## La clé est gardée (elle est demandée à chaque dessin) : refaite si la région ou la taille changent.
var _key := ""
var _key_region := ""
var _key_size := -1.0


## Cuit les images du Cœur quand il approche de l'écran (LieuxBake rend les plus anciennes au-delà
## de son budget).
func _keep_baked() -> void:
	if main == null or main.get("player") == null:
		return
	var key := _bake_key()
	if LieuxBake.ready(key):
		return
	var art := _art()
	var s := size
	var reg := region
	var jobs := []
	for st in [["f0", false, 0.0], ["f1", false, 1.0], ["p", true, 1.0]]:
		var pur: bool = st[1]
		var kk: float = st[2]
		jobs.append({"key": st[0], "box": art.heart_box(s), "paint": func(ci): art.heart_body(ci, reg, s, pur, kk)})
	LieuxBake.request(self, key, jobs)


## Battement du Cœur (autour de 1) : plus rapide pendant le siège.
func pulse() -> float:
	return 1.0 + 0.05 * sin(t * (7.0 if state == "siege" else TAU / Anim.DUREE["respiration"]))


## Avancée de la purification (0 à 1).
func ratio() -> float:
	return clampf(progress / hold(), 0.0, 1.0)

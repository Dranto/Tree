## Arène du boss d'une région (une par région, posée par main.gd) : un cercle muré au-delà du Cœur de
## flétrissure (Regions.arena_center). Réglée par la section « boss » de data/regions/<région>.json
## (script du boss, nom, barre, phases, taille de l'arène, textes) ; sans elle, l'arène de la
## Mère-Ronce. Son sol et son mur sont dessinés par les dessins de la région (Regions.art : ronces du
## roncier par défaut, champignons de Spore, pierres levées de Vent…).
##
## - "fermee"  : tant que les Cœurs de la région ne sont pas tous purifiés, son mur (de ronces mortes dans le roncier) en interdit l'entrée ;
## - "ouverte" : le Cœur est purifié, le mur s'écarte ; y entrer réveille le boss ;
## - "combat"  : le mur se referme derrière le joueur ; il peut se resserrer (start_shrink) ;
## - "vaincue" : Game.flags["<région>_boss_vaincu"] est posé, l'arène refleurit.
##
## Mourir pendant le combat ramène à la graine (main.player_died) : le boss se rendort avec toute
## sa vie, mais le Cœur reste purifié et l'arène ouverte.
## Ce nœud est au niveau du sol (sous les personnages) ; le boss (boss_<région>.gd, BossBase) est
## rangé avec les ennemis.
##
## Arène en décor (refonte du monde, vague 3 A ; contrat dans region_art.gd) : pour une région dont
## l'art le dit (arena_baked), le mur est fait de pièces de décor (ArenaPiece) posées dans le calque
## trié en profondeur (main.actors_layer) et cuites par lieux_bake.gd ; le sol est sur un calque fixe,
## redessiné quand l'état change. La brèche s'ouvre en animation, le mur tremble aux phases et aux coups
## du boss (et le monde vivant le sait : world_life.event « boss_phase », « boss_hit »), suit le rayon
## quand il se resserre, et refleurit après la victoire. Dessin seul : le combat lit toujours radius,
## state et gap_open comme avant.
extends Node2D

const BossSync = preload("res://scripts/boss_sync.gd")
const Assist = preload("res://scripts/assist.gd")
const BossBar = preload("res://scripts/boss_bar.gd")
const Content = preload("res://scripts/content.gd")
const Regions = preload("res://scripts/regions.gd")
const Demo = preload("res://scripts/demo.gd")
const BossEclat = preload("res://scripts/boss_eclat.gd")
const LieuxBake = preload("res://scripts/world_bake/lieux_bake.gd")
const BeatPulse = preload("res://scripts/beat_pulse.gd")
const ReplayScore = preload("res://scripts/replay_score.gd")
const Traces = preload("res://scripts/world_art/descente_traces.gd")

## Fondu des pièces vers leur image ravivée après la victoire (secondes).
const REVIVE_TIME := 2.0
## Pièce qui cache le héros ou le boss : opacité visée.
const SEE_THROUGH := 0.42
## Résolution du sol cuit (pixels de l'image par pixel du monde) : un sol doux supporte d'être cuit bas.
const FLOOR_SCALE := 0.5
## Résolution des pièces du mur : 1 pixel d'image par pixel du monde (lissées par le suréchantillonnage
## de la cuisson), lues sans mipmaps : en rendu logiciel, le filtrage trilinéaire de dizaines de grandes
## images qui se chevauchent coûtait plus que tout le reste de l'arène.
const PIECE_SCALE := 1.0

const SHRINK_WARN := 1.6
const SHRINK_SPEED := 30.0
const WALL_DAMAGE := 8.0
## Points du boss si « boss › reward » du fichier de la région ne les donne pas.
const REWARD_POINTS := 2

var main
var heart
## Région de l'arène, son drapeau et son boss (script BossBase, nom, barre, phases, textes).
var region := "ronce"
var flag := "ronce_boss_vaincu"
var boss_script: GDScript
var boss_name := "La Mère-Ronce" # i18n
var bar_color := Color("c84b44")
## Noms des phases au cycle 2 et après (boss › phases_exaltees, une de plus) ; vide : phase_names.
var exalted_phase_names: Array = []
var phase_names: Array = ["Phase 1 sur 3", "Phase 2 sur 3 : les bourgeons éclosent", "Phase 3 sur 3 : les ronces se resserrent"] # i18n
## Rayon de l'arène, rayon final quand elle se resserre, et distance entre le Cœur et son centre
## (vers l'extérieur du monde).
var max_radius := 470.0
var min_radius := 310.0
var offset := 800.0
## Fleurs de la vague de vie après la victoire.
var life_color := Color("e0675e")
var center := Vector2.ZERO
var radius := 470.0
var state := "fermee"
var boss
var bar
var t := 0.0
## Ouverture du mur (0 fermé, 1 ouvert), animée.
var gap_open := 0.0
var shrink_warn := 0.0
var shrinking := false
## Vague de vie après la victoire (secondes), -1 sinon.
var life_wave := -1.0
var life_step := 0.0
## Combats perdus depuis le lancement (sert au robot du mode autotest).
var defeats := 0

## Combat rejoué (replay_stone.gd) : le boss est déjà vaincu, ce combat ne touche à rien de la partie
## (ni drapeau, ni points, ni greffe, ni sève, ni succès, ni mort comptée), sauf la note en pétales du
## meilleur rejeu gagné et son succès « Sans fausse note » (_note_replay). Pas de classement : la durée
## n'est qu'affichée, la note se lit sur la pierre.
var replaying := false
var replay_time := 0.0
## Où ramener le héros après un rejeu perdu (la pierre de rejeu).
var replay_from := Vector2.ZERO
## Durée du dernier rejeu de cette session (secondes), ou 0.
var replay_last := 0.0
## Compteurs du héros au début du rejeu (ReplayScore.counters), et la note du dernier rejeu gagné
## (pétales, ReplayScore.petals ; -1 avant le premier) avec ce qui l'a faite.
var replay_counters := {}
var replay_petals := -1
var replay_stats := {}
## Figée par les tests visuels.
var frozen := false
## Forme du mur : un décalage et une taille par ronce, tirés une fois.
var _wall: Array = []
var rng := RandomNumberGenerator.new()
## Arrivée, phases et mort signatures du boss (boss_eclat.gd), créé au premier combat.
var eclat

# Robot du mode « -- --autotest=boss ».
var auto_time := 0.0
## Durée maximale du combat du robot (« -- --autotest=boss ») avant l'échec.
var auto_max := 300.0
var auto_done := false
var auto_shots := {}
var auto_boss_left := 1.0

## Arène en décor (vague 3 A) : dessins de la région, pièces du mur et calque du sol.
var art: GDScript
var baked := false
var pieces: Array = []
var _descs: Array = []
var _floor: Node2D
var _floor_key := ""
## Tremblement du mur (phase du boss : 1 puis retombe), frisson (coup reçu par le boss).
var quake := 0.0
var shiver := 0.0
## Fondu vers le ravivé après la victoire (0 → 1).
var revive_k := 1.0
var _seen_phase := 0
var _seen_hp := -1.0
var _hit_cd := 0.0
var _pieces_sig := ""
var _pieces_move: Array = []
var _pieces_geo: Array = []
var _pieces_fade_done := true
var _live_clock := 0.0


## Une pièce du mur (ou un repère), triée en profondeur avec les personnages.
class ArenaPiece extends Node2D:
	var arena
	var i := 0

	func _draw() -> void:
		arena.draw_piece(self, i)


## Calque du sol de l'arène (fixe).
class FloorLayer extends Node2D:
	var arena

	func _draw() -> void:
		arena.draw_floor(self)


## Lit les réglages de l'arène et de son boss dans le fichier de la région (appelé par _ready).
func configure(id: String) -> void:
	region = id
	flag = Regions.boss_flag(id)
	var b := Regions.section(id, "boss")
	boss_script = load(str(b.get("script", "res://scripts/boss_ronce.gd")))
	boss_name = str(b.get("name", boss_name))
	bar_color = Regions.color(b.get("bar_color", "#c84b44"))
	phase_names = b.get("phases", phase_names)
	# Cycle 2 et après : une phase exaltée de plus (BossBase.is_exalted_phase), noms à part.
	exalted_phase_names = b.get("phases_exaltees", [])
	var ar: Dictionary = b.get("arena", {})
	max_radius = float(ar.get("radius", max_radius))
	min_radius = float(ar.get("radius_min", min_radius))
	offset = float(ar.get("offset", offset))
	life_color = Regions.color(ar.get("life_color", "#e0675e"))
	radius = max_radius


func _ready() -> void:
	configure(region)
	if Regions.exists(region):
		center = Regions.arena_center(region)
	else:
		var dir: Vector2 = heart.center.normalized() if heart.center.length() > 1.0 else Vector2.UP
		var limit: float = main.world_half - max_radius - Regions.WORLD_MARGIN
		center = (heart.center + dir * offset).clamp(Vector2(-limit, -limit), Vector2(limit, limit))
	var shape := RandomNumberGenerator.new()
	shape.seed = 97
	for i in 72:
		_wall.append([shape.randf_range(-0.03, 0.03), shape.randf_range(0.7, 1.3), shape.randf_range(-1.0, 1.0)])
	Game.seed_rng(rng, 4 + 10 * maxi(0, Regions.ids().find(region)))
	art = Regions.art(region) if Regions.exists(region) else load(Regions.BASE_ART)
	baked = art.has_method("arena_baked") and art.arena_baked(region)
	if baked:
		_build_pieces()
	bar = BossBar.new()
	# Marques des phases sur la barre : celles du boss (lues sur un boss jamais posé dans le monde).
	var probe = boss_script.new()
	bar.marks = probe.phase_limits
	probe.free()
	main.hud.get_parent().add_child(bar)


## Arène guérie au stade adulte : son gardien est vaincu et sa vraie forme aussi, sous terre
## (descente_traces.gd). Lu par draw_victory des boss de région (jeune saule → grand saule…).
func adult() -> bool:
	return state == "vaincue" and Traces.stage(region) == "apres"


func in_combat() -> bool:
	return state == "combat"


## Point devant la brèche, côté Cœur, hors de la zone qui réveille la Mère-Ronce : là où l'on
## reprend une partie sauvegardée pendant le combat, et où la sève attend après une mort dans l'arène.
func entrance() -> Vector2:
	var dir: Vector2 = (heart.center - center).normalized() if heart.center.distance_to(center) > 1.0 else Vector2.DOWN
	return center + dir * (max_radius + 70.0)


func _process(delta: float) -> void:
	t += delta
	beat_step()
	quake = maxf(0.0, quake - delta / 0.9)
	shiver = maxf(0.0, shiver - delta / 0.25)
	revive_k = 1.0 if frozen else minf(1.0, revive_k + delta / REVIVE_TIME)
	# Redessinée seulement quand elle touche le cadre de la caméra : les murs des régions (champignons,
	# pierres levées) coûtent plus cher que l'ancien mur de ronces.
	var near: bool = main.player.position.distance_squared_to(center) < 1900.0 * 1900.0 and _near_view()
	if near and not frozen:
		queue_redraw()
	if baked and near:
		_live_clock -= delta
		_sync_pieces()


## L'arène (mur compris, plus une marge) touche le cadre visible.
func _near_view() -> bool:
	var vp := get_viewport()
	if vp == null:
		return true
	var view := vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()
	return view.grow(max_radius + 120.0).has_point(center)


func _physics_process(delta: float) -> void:
	if frozen:
		return
	if sync != null:
		sync.tick(delta)
	var p = main.player
	var to: Vector2 = p.position - center
	var d := to.length()
	# Les drapeaux font foi (partie chargée, Cœur purifié à l'instant).
	if Game.flags.get(flag, false) and not replaying:
		if state != "vaincue":
			state = "vaincue"
			gap_open = 1.0
	elif state == "fermee" and Game.flags.get(Regions.heart_flag(region), false):
		state = "ouverte"
	match state:
		"fermee":
			if d < max_radius + p.radius + 16.0:
				var out: Vector2 = to / d if d > 0.01 else (heart.center - center).normalized()
				p.position = center + out * (max_radius + p.radius + 16.0)
		"ouverte":
			gap_open = minf(1.0, gap_open + delta / 1.5)
			if d < max_radius - 70.0 and (not main.benchmark or (main.bench_scene == "boss" and main.bench_prepared())):
				_start_fight()
		"combat":
			if not is_instance_valid(boss) or boss.is_queued_for_deletion():
				_fight_lost()
				return
			gap_open = maxf(0.0, gap_open - delta / 0.6)
			if replaying:
				replay_time += delta
			_shrink_step(delta)
			var limit: float = radius - p.radius - 10.0
			if d > limit:
				p.position = center + to / maxf(d, 0.01) * limit
				p.take_hit(WALL_DAMAGE * boss.damage_scale, null)
			update_bar()
			_watch_boss(delta)
		"vaincue":
			bar.hide_bar()
			_life_wave_step(delta)


func update_bar() -> void:
	var names: Array = exalted_phase_names if boss.exalted and not exalted_phase_names.is_empty() else phase_names
	var sub := Loc.data(str(names[mini(boss.phase, names.size()) - 1]))
	if replaying:
		sub += "  ·  " + clock(replay_time)
	bar.show_bar(Loc.data(boss_name), boss.hp / boss.max_hp, sub, bar_color)


## Combat calé sur le morceau du boss (boss_sync.gd), s'il en a un ; null sinon.
var sync = null


## Approche (boss_track.gd › approach) : le début du morceau du boss se fait entendre à APPROACH_RANGE px
## de la zone qui le réveille, et monte jusqu'à elle.
const APPROACH_RANGE := 1300.0
## Le long du mur, jusqu'à APPROACH_FULL px dehors, on n'entend plus que l'intro du morceau.
const APPROACH_FULL := 500.0
const BossTrackRef = preload("res://scripts/boss_track.gd")


## Part du morceau du boss à l'approche (0 → 1, selon la distance du héros) : 0 si l'arène n'est
## pas ouverte ou si le boss n'a pas d'approche dans son morceau. Lu par main.gd à chaque pas.
func approach_level() -> float:
	if state != "ouverte" or main == null or main.player == null:
		return 0.0
	var data := BossTrackRef.track_data(region)
	if data.is_empty() or not data["clips"].has("approche"):
		return 0.0
	var d: float = main.player.position.distance_to(center) - max_radius - APPROACH_FULL
	return smoothstep(0.0, 1.0, 1.0 - clampf(d / APPROACH_RANGE, 0.0, 1.0))


## L'appel (objectif à l'arrivée, 30/11) : tant que le boss attend, le début de son morceau s'entend de
## loin, dès la graine, et monte à mesure qu'on s'approche ; étouffé tant que ses Cœurs ne sont pas
## purifiés. La veine, la feuille et sa pierre à la graine battent avec lui (beat_pulse.gd ›
## update_call). Réglages : « boss › appel » de la région (portee, proche, ferme) ; sans section, pas
## d'appel. Muet pendant un siège.
func call_level() -> float:
	if main == null or main.player == null or Game.flags.get(flag, false):
		return 0.0
	if state != "ouverte" and state != "fermee":
		return 0.0
	var cfg: Dictionary = Regions.section(region, "boss").get("appel", {})
	if cfg.is_empty() or not Demo.region_open(region):
		return 0.0
	if main.has_method("siege_heart") and main.siege_heart() != null:
		return 0.0
	var data := BossTrackRef.track_data(region)
	if data.is_empty() or not data["clips"].has("approche"):
		return 0.0
	return call_at(main.player.position.distance_to(center) - max_radius, state == "ouverte", cfg)


## Volume de l'appel à « d » px du mur (0 au-delà de la portée).
static func call_at(d: float, open: bool, cfg: Dictionary) -> float:
	var k := smoothstep(0.0, 1.0, 1.0 - clampf(d / float(cfg.get("portee", 2600.0)), 0.0, 1.0))
	return k * float(cfg.get("proche", 0.6)) * (1.0 if open else float(cfg.get("ferme", 0.45)))


## Vrai pendant que le morceau du boss joue hors combat (la finale : la descente). Lu par boss_track.gd.
func music_on() -> bool:
	return in_combat()


## Grille du morceau pour un nouveau combat : celle déjà lancée (descente de la finale), sinon une
## nouvelle, avec l'intro courte (l'arrivée dans l'arène ne dure que l'invocation).
func _music_sync():
	if sync != null and sync.running:
		return sync
	sync = BossSync.for_region(region)
	if sync != null:
		sync.start("intro_court")
	return sync


func _start_fight() -> void:
	state = "combat"
	radius = max_radius
	_seen_phase = 0
	_seen_hp = -1.0
	shrinking = false
	shrink_warn = 0.0
	main.spawn_paused = true
	# Le mur se referme : les Flétris restés dehors ne prennent pas part au combat.
	for e in main.enemies:
		if is_instance_valid(e) and not e.dead and e.position.distance_to(center) > max_radius:
			e.dead = true
			e.queue_free()
	boss = boss_script.new()
	boss.main = main
	boss.arena = self
	boss.region = region
	boss.position = center
	# Morceau du boss : il émerge pendant l'intro et frappe au premier temps de la première boucle.
	var s = _music_sync()
	if s != null:
		boss.sync = s
		boss.intro_time = maxf(boss.intro_time, s.left())
		boss.intro = boss.intro_time
	main.enemies_layer.add_child(boss)
	main.enemies.append(boss)
	main.big_enemies.append(boss)
	# Arrivée signature : le mur pousse dans la matière de la région, le sol se fend, le boss émerge.
	if eclat == null:
		eclat = BossEclat.new()
		eclat.setup(self)
	eclat.arrive(boss)
	main.fx.ring(center, 30.0, max_radius, 0.8, Color(1.0, 0.45, 0.3, 0.8), 6.0)
	# Entrée dans l'arène : le mur se referme, l'écran rougit sur les bords et tremble.
	main.screen_fx.glow(Art.c("danger"), 0.45, main.screen_fx.FADE_ARENA * 1.6)
	main.fx.shake(0.45)
	main.fx.hitstop(0.05)


## Le joueur est mort : la Mère-Ronce a disparu avec les autres ennemis. Elle reviendra avec toute
## sa vie ; le Cœur reste purifié et l'arène ouverte.
func _fight_lost() -> void:
	if replaying:
		replay_end(false)
		return
	defeats += 1
	state = "ouverte"
	boss = null
	if sync != null:
		sync.stop()
		sync = null
	if eclat != null:
		eclat.clear()
	radius = max_radius
	shrinking = false
	shrink_warn = 0.0
	main.spawn_paused = false
	bar.hide_bar()


## Appelé par la Mère-Ronce quand elle meurt : drapeau, points d'arbre, l'arène refleurit.
func boss_defeated() -> void:
	if replaying:
		replay_end(true)
		return
	state = "vaincue"
	if sync != null:
		sync.stop()
		sync = null
	gap_open = 1.0
	revive_k = 0.0
	shrinking = false
	shrink_warn = 0.0
	main.spawn_paused = false
	Game.flags[flag] = true
	# Héritage du gardien (scripts/heritage.gd) : sa grappe de l'arbre s'ouvre, et son nœud exalté
	# quand le combat avait sa phase exaltée (cycle 2 et après).
	Heritage.on_boss_defeated(Game.flags, region, Cycles.exalted())
	# Souffle (assist.gd) : la victoire efface l'aide de ce combat et la passe difficile.
	Assist.note_boss_victory(self)
	Assist.clear_struggle()
	SteamBridge.unlock(SteamBridge.boss_achievement(region))
	# Récompense (« boss › reward » de la région) : points d'arbre, donnés une seule fois, et une greffe au sol.
	var reward: Dictionary = Content.rewards().get("boss", {}).get(region, {})
	Game.grant_points(int(reward.get("points", REWARD_POINTS)), "boss", region + "_boss")
	# Au New Game+, une greffe de cycle remplace celle du boss si on l'a déjà (Game.reward_graft).
	var graft := Game.reward_graft(str(reward["graft"]), "boss") if str(reward.get("graft", "")) != "" else ""
	if graft != "":
		main.drop_graft(center, graft)
	for i in 3:
		main.fx.ring(center, 40.0, max_radius * (0.5 + 0.3 * i), 0.9 + 0.4 * i, Color(0.6, 1.0, 0.55, 0.9), 6.0)
	# Sortie de l'arène : un éclat de sève sur les bords de l'écran, qui s'éteint doucement.
	main.screen_fx.glow(Art.ec("seve"), 0.5, 1.6)
	life_wave = 0.0
	life_step = 0.0
	bar.hide_bar()
	main.request_autosave()


## Données du rejeu (« boss › replay » de la région), vides si ce boss ne se rejoue pas.
func replay_data() -> Dictionary:
	return Regions.section(region, "boss").get("replay", {})


## Le boss est vaincu et la pierre de rejeu peut le relancer : rien d'autre ne se joue en ce moment.
func can_replay() -> bool:
	return not frozen and not replay_data().is_empty() and state == "vaincue" and not Game.replay \
		and bool(Game.flags.get(flag, false)) and not main.in_boss_fight() and main.siege_heart() == null \
		and not (main.quest_ui != null and (main.quest_ui.fanfare.active or main.quest_ui.world_ending.active))


## « 2:41 » pour 161 secondes.
static func clock(seconds: float) -> String:
	var n := int(maxf(seconds, 0.0))
	return "%d:%02d" % [n / 60, n % 60]


## Relance le combat contre le boss vaincu : le héros est posé dans l'arène, du côté du Cœur, et le
## combat commence comme la première fois (même morceau, mêmes phases, cycle courant). « from » :
## la pierre, où l'on revient si l'on tombe.
func start_replay(from: Vector2) -> void:
	if not can_replay():
		return
	replaying = true
	Game.replay = true
	replay_time = 0.0
	replay_from = from
	replay_counters = ReplayScore.counters(main.player)
	main.screen_fx.fade(Art.c("decor").darkened(0.5), 1.0, 0.0, main.screen_fx.FADE_DEATH)
	var dir: Vector2 = (heart.center - center).normalized() if heart.center.distance_to(center) > 1.0 else Vector2.DOWN
	main.player.position = center + dir * (max_radius - 150.0)
	main.player.invuln = 1.5
	main.player.reset_physics_interpolation()
	main.camera.reset_smoothing()
	state = "ouverte"
	_start_fight()


## Fin du rejeu : victoire (le héros reste dans l'arène refleurie) ou défaite (il revient à la pierre,
## avec toute sa vie, sans rien perdre ; voir main.player_died). La durée est annoncée, rien n'est gardé.
func replay_end(won: bool) -> void:
	var took := replay_time
	replaying = false
	Game.replay = false
	if sync != null:
		sync.stop()
		sync = null
	if not won:
		if eclat != null:
			eclat.clear()
		boss = null
	radius = max_radius
	shrinking = false
	shrink_warn = 0.0
	main.spawn_paused = false
	bar.hide_bar()
	state = "vaincue"
	gap_open = 1.0
	if won:
		replay_last = took
		_note_replay(took)
		revive_k = 0.0
		for i in 3:
			main.fx.ring(center, 40.0, max_radius * (0.5 + 0.3 * i), 0.9 + 0.4 * i, Color(0.6, 1.0, 0.55, 0.9), 6.0)
		main.screen_fx.glow(Art.ec("seve"), 0.5, 1.6)
		main.hud.banner(Loc.t("%s rejouée : vaincue en %s") % [Loc.data(boss_name), clock(took)])
	else:
		main.hud.banner(Loc.t("%s rejouée : tu as tenu %s") % [Loc.data(boss_name), clock(took)])


## Note du rejeu gagné (replay_score.gd) : pétales gravés sur la pierre ; la meilleure est gardée dans
## un drapeau (seule trace du rejeu dans la partie) et cinq pétales donnent « Sans fausse note ».
func _note_replay(took: float) -> void:
	replay_stats = ReplayScore.delta(replay_counters, ReplayScore.counters(main.player), took)
	replay_petals = ReplayScore.petals(replay_stats, true)
	if ReplayScore.record(Game.flags, region, replay_petals):
		main.request_autosave()
	if replay_petals >= ReplayScore.MAX:
		SteamBridge.unlock(SteamBridge.note_achievement(region))


## Phase 3 : le nouveau bord est annoncé au sol, puis le mur avance jusqu'à lui.
func start_shrink() -> void:
	shrink_warn = SHRINK_WARN
	shrinking = true


func _shrink_step(delta: float) -> void:
	if not shrinking:
		return
	if shrink_warn > 0.0:
		shrink_warn -= delta
		return
	radius = maxf(min_radius, radius - SHRINK_SPEED * delta)
	if radius <= min_radius:
		shrinking = false


func _life_wave_step(delta: float) -> void:
	if life_wave < 0.0:
		return
	life_wave += delta
	life_step -= delta
	if life_step <= 0.0:
		life_step = 0.12
		var r := lerpf(120.0, max_radius * 1.25, clampf(life_wave / 2.0, 0.0, 1.0))
		main.ground.paint(center, r, 0.3)
		main.flora.spawn_patch(center, r, 7, life_color)
	if life_wave >= 2.0:
		life_wave = -1.0


func _draw() -> void:
	# Sol et mur de l'arène : les dessins de la région (Regions.art, region_art.gd par défaut). En décor
	# (vague 3 A), le sol est sur son calque et le mur en pièces : ici, seulement ce qui bouge au sol.
	if baked:
		art.arena_live(self, self)
	else:
		art.draw_arena_floor(self, self)
	# Annonce du resserrement : le futur bord clignote au sol.
	if shrinking:
		var blink := 0.5 + 0.5 * sin(t * 12.0)
		draw_arc(center, min_radius, 0.0, TAU, 96, Color(1.0, 0.35, 0.2, 0.35 + 0.5 * blink), 5.0)
		for i in 24:
			var dir := Vector2.from_angle(TAU * i / 24.0)
			draw_line(center + dir * (radius - 24.0), center + dir * lerpf(radius - 24.0, min_radius + 8.0, 0.3 + 0.2 * blink), Color(1.0, 0.35, 0.2, 0.35), 3.0)
	if not baked:
		art.draw_arena_wall(self, self)
	draw_beat_ring(radius)
	# Le boss endormi, puis ce qui pousse à sa place : dessinés par son script (BossBase).
	if state == "ouverte" or state == "fermee":
		boss_script.draw_sleeper(self)
	elif state == "vaincue":
		boss_script.draw_victory(self)


# --- Rythme à l'image (jalon Vitrine V1, beat_pulse.gd) ---


## Vrai tant que cette arène mène le rythme (BeatPulse).
var _beat_lead := false


## En combat, le boss donne le tempo aux dessins (cercle, trait d'encre, télégraphes, cadre).
func beat_step() -> void:
	if frozen:
		return
	if state == "combat" and is_instance_valid(boss) and not boss.dead:
		BeatPulse.update(boss, region, bar_color)
		_beat_lead = true
	elif _beat_lead:
		# Seule l'arène qui menait le rythme l'arrête.
		_beat_lead = false
		if BeatPulse.active() and BeatPulse.region == region:
			BeatPulse.stop()


## Le bord de l'arène bat sur les temps : un trait d'encre qui s'épaissit sur chaque temps, plus fort
## sur le temps fort, et une onde à la couleur de la région qui part du bord vers l'intérieur au
## premier temps de chaque mesure. « r » : rayon du bord.
func draw_beat_ring(r: float) -> void:
	if state != "combat" or frozen:
		return
	var k := BeatPulse.strength()
	if k <= 0.0:
		return
	var be := BeatPulse.beat_env()
	var de := BeatPulse.down_env()
	var kick := BeatPulse.kick_env()
	var ink := Art.c("contour")
	var col := bar_color
	var edge := r - BeatPulse.feel("retrait", 14.0)
	var w := BeatPulse.feel("trait", 2.0) + BeatPulse.feel("trait_temps", 3.0) * k * maxf(be, de)
	# Trait d'encre au bord : toujours là pendant le combat, plus épais et plus sombre sur les temps.
	draw_arc(center, edge, 0.0, TAU, 128, Color(ink, 0.22 + 0.38 * k * maxf(be, de)), w, true)
	# Liseré de la région collé au trait, qui s'allume sur la grosse caisse.
	draw_arc(center, edge - w * 0.5 - 2.0, 0.0, TAU, 128, Color(col, 0.18 * k + 0.55 * k * kick), 1.5 + 2.0 * k * kick, true)
	# Temps fort : une onde fine part du bord vers l'intérieur et s'efface.
	var u := fposmod(BeatPulse.beats, float(BeatPulse.bar_beats)) * BeatPulse.beat_len
	var span := BeatPulse.feel("onde_duree", 0.55)
	if u < span:
		var f := u / span
		draw_arc(center, edge - BeatPulse.feel("onde_portee", 70.0) * Anim.ease_out(f), 0.0, TAU, 128, Color(col, 0.5 * k * (1.0 - f)), 2.5 * (1.0 - f) + 0.5, true)


# --- Arène en décor (vague 3 A) ---


func _build_pieces() -> void:
	_floor = FloorLayer.new()
	LieuxBake.prepare(_floor)
	_floor.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_floor.arena = self
	_floor.show_behind_parent = true
	add_child(_floor)
	# Le sol de l'arène est porté par les carrés du sol en cache (ground.gd › floor_hosts).
	var g = main.get("ground") if main != null else null
	if g != null and g.has_method("hosts_floors") and g.hosts_floors():
		_in_ground = g
		_floor.visible = false
		g.add_floor_host(self)
	_descs = art.arena_pieces(region, self)
	var layer: Node = main.get("actors_layer") if main != null else null
	for i in _descs.size():
		var pc := ArenaPiece.new()
		pc.arena = self
		pc.i = i
		pc.name = "Arene_%s_%d" % [region, i]  # i18n: non (nom de nœud)
		LieuxBake.prepare(pc)
		pc.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		# main pose encore ses enfants pendant notre _ready : la pièce rejoint le calque juste après.
		if layer != null:
			layer.add_child.call_deferred(pc)
		else:
			add_child(pc)
		var d: Dictionary = _descs[i]
		pc.position = center + Vector2.from_angle(float(d["ang"])) * ((max_radius if not d["ring"] else radius) + float(d["out"]))
		pieces.append(pc)
	tree_exiting.connect(_free_pieces)
	# Pas de cuisson pendant le _ready : la racine pose encore ses enfants (le SubViewport de la cuisson
	# n'y entrerait pas et l'atlas sortirait vide). _process s'en charge dès la première image.


func _free_pieces() -> void:
	for pc in pieces:
		if is_instance_valid(pc) and pc.get_parent() != self:
			pc.queue_free()
	pieces.clear()


## Ouverture de la pièce à l'angle « ang » (0 en place, 1 rentrée sous terre) : la brèche s'ouvre du
## milieu vers les bords, à mesure que gap_open monte.
func gap_k(ang: float) -> float:
	if gap_open <= 0.0:
		return 0.0
	var half := 0.42 * gap_open
	var d := absf(wrapf(ang - art.gate_angle(self), -PI, PI))
	return clampf((half + 0.03 - d) / 0.08, 0.0, 1.0) * minf(1.0, gap_open * 3.0)


## Banc du boss : les pièces et le sol de l'arène ne sont pas encore cuits (main.bench_prepared).
func bake_pending() -> bool:
	if not baked or not LieuxBake.enabled or DisplayServer.get_name() == "headless":
		return false
	return not (LieuxBake.ready(bake_key(_etat())) and LieuxBake.ready(bake_key("sol_fletri")))


## Jeu cuit d'un état.
func bake_key(etat: String) -> String:
	return "arene/%s/%s" % [region, etat]


func _etat() -> String:
	return "ravive" if state == "vaincue" else "fletri"


func _keep_baked(etat: String) -> void:
	var key := bake_key(etat)
	if LieuxBake.ready(key):
		return
	var a: GDScript = art
	var reg := region
	var jobs := []
	for k in art.arena_piece_keys(region):
		var kk: String = k
		jobs.append({"key": kk, "box": art.arena_piece_box(region, kk), "paint": func(ci): a.arena_piece(ci, reg, kk, etat)})
	LieuxBake.request(self, key, jobs, {"trim": true, "scale": PIECE_SCALE, "mipmaps": false})


## Sol cuit d'un état : une seule image douce (résolution FLOOR_SCALE), au lieu de centaines de formes
## redessinées à chaque image.
func _keep_floor_baked(etat: String) -> void:
	var key := bake_key("sol_" + etat)
	if LieuxBake.ready(key):
		return
	var a: GDScript = art
	var proxy := {"center": Vector2.ZERO, "max_radius": max_radius}
	var R := max_radius * 1.06 + 30.0
	LieuxBake.request(self, key, [{"key": "sol", "box": Rect2(-R, -R, 2.0 * R, 2.0 * R), "paint": func(ci): a.arena_floor(ci, proxy, etat)}],
		{"scale": FLOOR_SCALE, "trim": true, "mipmaps": false})


## Place, ouvre, fait trembler et estompe les pièces ; les redessine quand ce qu'elles montrent change.
func _sync_pieces() -> void:
	if pieces.is_empty():
		return
	var etat := _etat()
	_keep_baked(etat)
	if etat == "ravive" and revive_k < 1.0:
		_keep_baked("fletri")
	var fetat := "ravive" if etat == "ravive" and revive_k >= 0.5 else "fletri"
	_keep_floor_baked(fetat)
	var fkey := fetat + str(LieuxBake.ready(bake_key("sol_" + fetat)))
	if _in_ground != null:
		LieuxBake.touch(bake_key("sol_" + fetat))
	if fkey != _floor_key:
		_floor_key = fkey
		_floor.queue_redraw()
		if _in_ground != null:
			_in_ground.refresh_area(_floor_area())
	var sig := "%s|%s|%d|%d|%d" % [state, etat, int(LieuxBake.ready(bake_key("fletri"))), int(LieuxBake.ready(bake_key("ravive"))), int(revive_k * 20.0)]
	var redraw := sig != _pieces_sig
	_pieces_sig = sig
	# Lueurs du combat : redessinées 15 fois par seconde.
	var live_redraw := false
	if state == "combat" and _live_clock <= 0.0:
		_live_clock = 1.0 / 15.0
		live_redraw = true
	var p = main.player if main != null else null
	var hidden: Array = []
	if p != null:
		hidden.append(p.position)
	if is_instance_valid(boss):
		hidden.append(boss.position)
	# Rien n'a bougé (ni le mur, ni le héros, ni le boss) : les pièces restent comme elles sont.
	var moving := [snappedf(radius, 0.1), snappedf(gap_open, 0.001), snappedf(quake, 0.01), snappedf(shiver, 0.01), hidden, _pieces_fade_done]
	if moving == _pieces_move and not redraw:
		if live_redraw:
			for pc in pieces:
				if pc.i % 3 == 0:
					pc.queue_redraw()
		return
	_pieces_move = moving
	_pieces_fade_done = true
	# La place des pièces ne dépend que du mur (rayon, brèche, secousses) : refaite seulement quand il
	# change ; le héros et le boss qui bougent ne changent que la transparence (~0,3 ms gagnée par image).
	var geo := [moving[0], moving[1], moving[2], moving[3], redraw]
	var place: bool = geo != _pieces_geo or quake > 0.0 or shiver > 0.0
	_pieces_geo = geo
	var tint := Color(1.0, 0.82, 0.78) if state == "combat" else Color.WHITE
	for pc in pieces:
		var d: Dictionary = _descs[pc.i]
		var sz: float = d["size"]
		if place:
			var ang: float = d["ang"]
			var dir := Vector2.from_angle(ang)
			var o := gap_k(ang) if d["ring"] else 0.0
			var r: float = (radius if d["ring"] else max_radius) * (1.0 + float(_wall[pc.i % _wall.size()][0]) * 0.5) + float(d["out"]) + 34.0 * o
			pc.position = center + dir * r
			pc.visible = o < 0.97
			var fl := -1.0 if d["flip"] else 1.0
			pc.scale = Vector2(fl * sz * (1.0 + 0.12 * o), sz * (1.0 - 0.9 * o))
			# Les bords de la brèche s'écartent ; le mur tremble aux phases, frissonne aux coups.
			var side := signf(wrapf(ang - art.gate_angle(self), -PI, PI))
			var jig := sin(t * 31.0 + pc.i * 1.9) * (0.07 * quake + 0.025 * shiver)
			pc.rotation = side * 0.35 * o + jig
		# Une pièce qui cache le héros ou le boss s'estompe.
		var see := 1.0
		var box: Rect2 = _box_of(d["key"])
		for h in hidden:
			var rel: Vector2 = h - pc.position
			if rel.y < 0.0 and rel.y > box.position.y * sz * 0.85 and absf(rel.x) < box.size.x * 0.4 * sz:
				see = SEE_THROUGH
		var alpha := lerpf(pc.modulate.a, see, 0.25) if not frozen else see
		if absf(alpha - see) > 0.01:
			_pieces_fade_done = false
		else:
			alpha = see
		var m := Color(tint, alpha)
		if pc.modulate != m:
			pc.modulate = m
		if redraw or (live_redraw and pc.i % 3 == 0):
			pc.queue_redraw()


## Boîte d'une pièce (art.arena_piece_box), gardée : _sync_pieces la lit pour chaque pièce à chaque image.
var _boxes := {}


func _box_of(key: String) -> Rect2:
	var b = _boxes.get(key)
	if b == null:
		b = art.arena_piece_box(region, key)
		_boxes[key] = b
	return b


## Dessin d'une pièce : image cuite de l'état (fondue depuis la flétrie après la victoire), dessin direct
## tant qu'elle n'est pas cuite, puis ce qui bouge dessus.
func draw_piece(c: CanvasItem, i: int) -> void:
	var key: String = _descs[i]["key"]
	var etat := _etat()
	if etat == "ravive" and revive_k < 1.0:
		if not LieuxBake.draw(c, bake_key("fletri"), key) and revive_k < 0.5:
			art.arena_piece(c, region, key, "fletri")
		if not LieuxBake.draw(c, bake_key("ravive"), key, Vector2.ZERO, 1.0, Color(1, 1, 1, revive_k)) and revive_k >= 0.5:
			art.arena_piece(c, region, key, "ravive")
	elif not LieuxBake.draw(c, bake_key(etat), key):
		art.arena_piece(c, region, key, etat)
	art.arena_piece_live(c, region, key, self, i)


## Sol porté par les carrés du sol (ground.gd), ou null : calque _floor.
var _in_ground = null


## Rectangle (monde) que couvre le sol cuit de l'arène.
func _floor_area() -> Rect2:
	var R := max_radius * 1.06 + 30.0
	return Rect2(center - Vector2(R, R), Vector2(2.0 * R, 2.0 * R)).grow(8.0)


## Dessin du sol dans un carré du sol (ground.gd › FloorOverlay) : l'image cuite seulement (rien tant
## qu'elle n'est pas prête ; le carré est refait quand elle arrive, voir _sync_pieces).
func draw_floor_in(c: CanvasItem, tile: Rect2) -> void:
	if not tile.intersects(_floor_area()):
		return
	var etat := "ravive" if state == "vaincue" and revive_k >= 0.5 else "fletri"
	LieuxBake.draw(c, bake_key("sol_" + etat), "sol", center)


func draw_floor(c: CanvasItem) -> void:
	var etat := "ravive" if state == "vaincue" and revive_k >= 0.5 else "fletri"
	if not LieuxBake.draw(c, bake_key("sol_" + etat), "sol", center):
		art.arena_floor(c, self, etat)


## Le boss change de phase ou est touché : le mur tremble, le monde vivant réagit (world_life.event).
func _watch_boss(delta: float) -> void:
	if frozen or not is_instance_valid(boss):
		return
	_hit_cd -= delta
	var ph := int(boss.phase)
	if ph > _seen_phase:
		if _seen_phase > 0:
			quake = 1.0
			_life_event("boss_phase", center, {"phase": ph, "r": max_radius * 1.35})
		_seen_phase = ph
	var hp: float = boss.hp
	if _seen_hp >= 0.0 and hp < _seen_hp - 0.001 and _hit_cd <= 0.0:
		_hit_cd = 0.25
		shiver = 1.0
		_life_event("boss_hit", boss.position, {})
	_seen_hp = hp


func _life_event(kind: String, pos: Vector2, data: Dictionary) -> void:
	var wfx = main.get("world_fx") if main != null else null
	var life = wfx.get("life") if wfx != null else null
	if life != null:
		life.event(kind, pos, data)


# --- Robot du mode « -- --autotest=boss » ---

## Prépare le combat : un build de test (niveau 12, points placés dans la branche de la région), le
## Cœur déjà purifié et le joueur posé dans l'arène.
func autotest_begin() -> void:
	autotest_build(12, Regions.branch_of(region))
	Game.flags[Regions.heart_flag(region)] = true
	main.player.hp = Game.stats["max_hp"]
	main.player.position = center + (heart.center - center).normalized() * (max_radius - 110.0)
	main.player.reset_physics_interpolation()
	print("AUTOTEST boss : niveau %d, %d nœuds de la branche, dégâts %.1f, vie %d" % [Game.level, Game.allocated.size() - 1, Game.stats["damage"], int(Game.stats["max_hp"])])


## Build de test des robots de boss : monte au niveau « level » et place tous les points dans la
## branche « branch » (nœuds clés d'abord, puis ceux qui augmentent les dégâts ou la cadence).
static func autotest_build(level: int, branch: String) -> void:
	while Game.level < level:
		Game.add_xp(Game.xp_to_next())
	var bi := maxi(0, Content.tree().get("branches", []).find(branch))
	while Game.points > 0:
		var options: Array = []
		for n in Game.tree.nodes:
			if n["branch"] == bi and n["border"] < 0 and Game.can_allocate(n["id"]):
				options.append(n)
		if options.is_empty():
			break
		options.sort_custom(func(a, b):
			if (a["type"] == "keystone") != (b["type"] == "keystone"):
				return a["type"] == "keystone"
			# Puis les nœuds qui augmentent les dégâts ou la cadence : un robot qui se contente
			# de la première grappe venue allongeait le combat de plusieurs minutes (région Vent).
			var sa := _autotest_node_score(a)
			var sb := _autotest_node_score(b)
			if sa != sb:
				return sa > sb
			return a["ring"] < b["ring"] if a["ring"] != b["ring"] else a["id"] < b["id"])
		Game.allocate(options[0]["id"])


## Intérêt d'un nœud pour le build de test : nombre d'effets qui touchent aux dégâts, à la cadence
## ou à l'attaque de base.
static func _autotest_node_score(n: Dictionary) -> int:
	var score := 0
	for e in n.get("effects", []):
		if e is Dictionary:
			if e.has("attack_form") or e.has("attack_mod"):
				score += 1
			elif str(e.get("stat", "")) in ["damage", "projectile_damage", "fire_rate", "crit_chance", "crit_mult"]:
				score += 1
	return score


## Le robot tourne autour du boss et choisit, parmi quelques pas possibles, l'endroit
## que les attaques annoncées toucheront le plus tard.
func bot_input(p) -> Dictionary:
	if state != "combat" or not is_instance_valid(boss) or boss.dead:
		var mv: Vector2 = center - p.position
		return {"move": mv.normalized() if state == "ouverte" and mv.length() > 60.0 else Vector2.ZERO, "aim": center, "dash": false}
	var target: Vector2 = boss.position
	var best_d := 240.0 * 240.0
	for e in boss.minions:
		if is_instance_valid(e) and not e.dead:
			var d2: float = e.position.distance_squared_to(p.position)
			if d2 < best_d:
				best_d = d2
				target = e.position
	var rel: Vector2 = p.position - center
	var ring: float = boss.bot_ring(radius)
	# Attaque de base au corps à corps (le fouet de Ronce, ~135 px) : le robot se rapproche pour
	# toucher le boss, sauf quand celui-ci annonce une attaque que l'anneau lointain évite.
	var reach: float = p.attack_range()
	if boss.attack == "" or boss.stage == "annonce":
		var melee_ring: float = boss.radius + maxf(reach * 0.4, 60.0)
		if melee_ring < ring:
			ring = maxf(melee_ring, boss.radius + 55.0)
	var pref := center + Vector2.from_angle(rel.angle() + 0.45) * ring
	var here: float = boss.danger_time(p.position)
	var best_pos: Vector2 = p.position
	var best_score := -INF
	var options: Array = [p.position, p.position + (pref - p.position).limit_length(90.0)]
	for i in 12:
		options.append(p.position + Vector2.from_angle(TAU * i / 12.0) * 90.0)
	for o in options:
		var c: Vector2 = o
		var dc := c.distance_to(center)
		if dc > radius - 40.0 or dc < boss.radius + 50.0:
			continue
		var score: float = minf(boss.danger_time(c), 2.0) * 100.0 - c.distance_to(pref) * 0.5
		for e in boss.minions:
			if is_instance_valid(e) and not e.dead and e.position.distance_to(c) < 70.0:
				score -= 60.0
		if score > best_score:
			best_score = score
			best_pos = c
	var move: Vector2 = best_pos - p.position
	return {"move": move.normalized() if move.length() > 4.0 else Vector2.ZERO, "aim": target, "dash": here < 0.2}


## Suit le combat : captures à chaque phase, puis fin sur une victoire, une défaite, ou un échec
## si le combat dure plus de 5 minutes.
func autotest_step(delta: float) -> void:
	if auto_done:
		return
	auto_time += delta
	if state == "combat" and is_instance_valid(boss) and not boss.dead:
		auto_boss_left = boss.hp / boss.max_hp
		if int(auto_time / 10.0) != int((auto_time - delta) / 10.0):
			print("AUTOTEST boss : %3d s  phase %d  vie du boss %d %%  vie du joueur %d" % [int(auto_time), boss.phase, roundi(auto_boss_left * 100.0), int(main.player.hp)])
		var key := "boss_phase%d" % boss.phase
		if not auto_shots.has(key) and boss.attack != "" and boss.stage == "annonce":
			auto_shots[key] = true
			main._capture(key)
	if state == "vaincue":
		_autotest_end("victoire", 0)
	elif defeats > 0:
		_autotest_end("défaite", 0) # i18n: non
	elif auto_time >= auto_max:
		_autotest_end("ÉCHEC, combat non terminé", 1) # i18n: non


func _autotest_end(result: String, code: int) -> void:
	auto_done = true
	var left := 0.0 if state == "vaincue" else auto_boss_left
	print("AUTOTEST boss : %s en %.1f s  (vie du boss %d %%, vie du joueur %d, drapeaux %s)" % [result, auto_time, roundi(left * 100.0), int(main.player.hp), JSON.stringify(Game.flags)])
	await get_tree().create_timer(1.0).timeout
	await main._capture("boss_fin")
	get_tree().quit(code)

## Scène principale : assemble le monde, le joueur, les Flétris et l'interface.
extends Node2D

const WORLD_HALF := Regions.WORLD_HALF
## Correspondance entre l'arbre de vie et le monde : un nœud ravive la région
## située dans la même direction que lui, à une distance proportionnelle à son anneau.
const TREE_TO_WORLD := 2.1

const Ground = preload("res://scripts/ground.gd")
const WorldEdge = preload("res://scripts/world_edge.gd")
const CycleFruit = preload("res://scripts/cycle_fruit.gd")
const EtageMap = preload("res://scripts/etage_map.gd")
const EtageLarve = preload("res://scripts/etage_larve.gd")
const EtageFoes = preload("res://scripts/etage_foes.gd")
const EtageGreffe = preload("res://scripts/etage_greffe.gd")
const Flora = preload("res://scripts/flora.gd")
const Fx = preload("res://scripts/fx.gd")
const PerfOverlay = preload("res://scripts/perf_overlay.gd")
const WorldFx = preload("res://scripts/world_fx.gd")
const FletrisVie = preload("res://scripts/fletris_vie.gd")
const ScreenFx = preload("res://scripts/screen_fx.gd")
const PremierPlan = preload("res://scripts/premier_plan.gd")
const Moments = preload("res://scripts/moments.gd")
const Ambience = preload("res://scripts/ambience.gd")
const Player = preload("res://scripts/player.gd")
const MoveMarker = preload("res://scripts/move_marker.gd")
const TargetMarker = preload("res://scripts/target_marker.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Projectile = preload("res://scripts/projectile.gd")
const Orb = preload("res://scripts/orb.gd")
const Assist = preload("res://scripts/assist.gd")
const Hud = preload("res://scripts/hud.gd")
const TreeUI = preload("res://scripts/tree_ui.gd")
const PauseMenu = preload("res://scripts/pause_menu.gd")
const SpatialGrid = preload("res://scripts/spatial_grid.gd")
const EncreFx = preload("res://scripts/encre_fx.gd")
const BLEED_BASE_DURATION := 4.0
const Heart = preload("res://scripts/heart.gd")
const BossArena = preload("res://scripts/boss_arena.gd")
const FinaleArena = preload("res://scripts/finale_arena.gd")
const Regions = preload("res://scripts/regions.gd")
const WorldPreload = preload("res://scripts/world_preload.gd")
const Content = preload("res://scripts/content.gd")
## Menace des ennemis, apparitions et choix de difficulté : res://data/difficulty.json.
const Difficulty = preload("res://scripts/difficulty.gd")
const QuestUi = preload("res://scripts/quest_ui.gd")
const CycleWave = preload("res://scripts/cycle_wave.gd")
const Sanctuary = preload("res://scripts/sanctuary.gd")
const MasquesGraine = preload("res://scripts/masques_graine.gd")
const GraineOffrandes = preload("res://scripts/graine_offrandes.gd")
const ReplayStone = preload("res://scripts/replay_stone.gd")
const GuardianStele = preload("res://scripts/guardian_stele.gd")
const DescenteRacines = preload("res://scripts/descente_racines.gd")
const LostSap = preload("res://scripts/lost_sap.gd")
const Altar = preload("res://scripts/altar.gd")
const GraftPickup = preload("res://scripts/graft_pickup.gd")
## Démo (jalon 12 E) : régions hors démo fermées par une ronce épaisse (demo.gd, demo_wall.gd).
const Demo = preload("res://scripts/demo.gd")
const DemoWall = preload("res://scripts/demo_wall.gd")
const BeatPulse = preload("res://scripts/beat_pulse.gd")
const BossTrack = preload("res://scripts/boss_track.gd")

## Apparitions par région (sortes du roncier, part selon la distance) : res://data/enemies.json.
var region_spawn: Dictionary = _region_spawns()
## Flétris ordinaires (poids, niveau minimal, nombre maximal en vie) : « ordinary » de enemies.json.
var ordinary_spawn: Dictionary = Content._load("enemies").get("ordinary", {})

## Une élite vient d'être vaincue (contrat partagé : butin, objectif « vaincre trois élites »).
signal elite_killed(enemy)
## Dernier état connu de la purification du Cœur de chaque région (identifiant -> vrai).
var regions_purified := {}
const BuildBot = preload("res://scripts/build_bot.gd")
## Prototype de la refonte du monde (vague 0 P), éteint par défaut : décor cuit et composé.
const DecorBake = preload("res://scripts/world_bake/decor_bake.gd")
const DecorCompose = preload("res://scripts/world_bake/decor_compose.gd")

var world_half := WORLD_HALF
var ground
var world_edge
## Haie de la démo (demo_wall.gd), null hors démo.
var demo_wall = null
var flora
var fx
## Un monde qui réagit (world_fx.gd) : herbe couchée, traces, repos, montée de niveau, greffe, sanctuaire.
var world_fx
var screen_fx
## Moments forts : impact frames, caméra, ralenti (moments.gd).
var moments
## Signatures visuelles des attaques du héros (skill_fx.gd). Moitié du dessus : au-dessus des acteurs,
## sous les projectiles (les menaces restent devant).
var skill_fx: SkillFx
## Attaque de base : signatures (fouet, fourche, ricochet…) et zones au sol (ronces vives, traînée),
## voir attack_fx.gd. C'est le nœud du dessus ; son jumeau du sol est sous les acteurs.
var attack_fx: AttackFx
var player
var hud
var tree_ui
var pause_menu
## Objectifs : suivi à l'écran, journal (J), carte (M) et fin de la tranche (quest_ui.gd).
var quest_ui
## Monde fané du cycle (cycle_wave.gd) : teinte du cycle et vague de flétrissure.
var cycle_wave
var orbs_layer: Node2D
## Repère au sol de la destination du clic droit (mode de déplacement « moba »).
var move_marker: Node2D
var target_marker: Node2D
var enemies_layer: Node2D
## Flétris de décor hors combat : cendre portée au Cœur, lisière rongée, révérence vers l'arène (fletris_vie.gd).
var fletris_vie
## Couche du sol des Flétris (enemy.gd › Part « ground »), sous les acteurs.
var enemy_ground_layer: Node2D
## Dernière région dont les sortes ont été demandées à la cuisson.
var _sprites_region := "?"
var projectiles_layer: Node2D
## Calque trié en profondeur (Y-sort) : arbres du décor, Flétris et joueur.
var actors_layer: Node2D
## Calque des lieux à récompense de la surface (autels, trouvailles, masques).
var rewards_layer: Node2D
## Sous terre, la surface dort (surface_sommeil.gd).
var surface_sommeil: SurfaceSommeil
## Flétris rangés par cases, reconstruite à chaque pas de jeu (voir enemies_near).
var grid = SpatialGrid.new()
var enemies: Array = []
## Dégâts du coup de racines en cours (contexte de l'évènement « root »), 0 hors de ce coup.
var root_hit_base := 0.0
## Coup en cours d'une forme ou d'une compétence d'Aube (attack.gd › beam, skills/lance_aube.gd) :
## chance de critique ajoutée, et part de dégâts en plus quand il est critique (« incandescence »).
var hit_crit_bonus := 0.0
var hit_crit_extra := 0.0
## Ennemis trop gros pour la grille spatiale (boss) : testés à part dans enemies_near.
var big_enemies: Array = []
## Cœur de flétrissure et arène de la Mère-Ronce (région de Ronce).
var heart
var arena
## Grand Cœur (celui du centre, au pied de l'arène) et arène de chaque région (identifiant -> nœud),
## dans l'ordre des régions.
var hearts: Dictionary = {}
var arenas: Dictionary = {}
## Tous les Cœurs de chaque région (identifiant -> liste, trois depuis le jalon 10), et tous ensemble.
var region_hearts: Dictionary = {}
## Écran de chargement du lancement (null une fois fini ou quand il n'y en a pas).
var world_preload = null
## Lancement depuis l'écran titre (flow.gd) : le monde se construit en plusieurs images sous l'écran
## de chargement, l'arbre en pause, au lieu d'une seule image figée de plusieurs secondes.
var _staged := false
var all_hearts: Array = []
## Arène de la finale, sous la graine (finale_arena.gd) : ouverte quand toutes les régions sont purifiées.
var finale
## Fruit de la graine du New Game+ (cycle_fruit.gd), après la fin de l'aventure.
var cycle_fruit
## Descente sous les racines (jalon 15, etage_map.gd) : carte de l'étage en cours et puits de la surface.
var etage_map
## Épreuve de la Larve aveugle (étage I, etage_larve.gd).
var etage_larve
## Ennemis d'étage : peuplement, apparitions et effet de la loi (etage_foes.gd).
var etage_foes
## Épreuve de la Greffe tenue (étage II, etage_greffe.gd).
var etage_greffe
## Sanctuaires (sanctuary.gd), points de renaissance ; et sève perdue au sol (lost_sap.gd, ou null).
var sanctuaries: Array = []
## Masques d'avant de la surface (masque_avant.gd) et leurs pierres à la Graine (masques_graine.gd).
var masques: Array = []
var masques_graine
## Trouvailles premières posées entre les pierres et la vasque de la Graine (graine_offrandes.gd).
var graine_offrandes
var replay_stones: Array = []
## Stèles des gardiens autour de la Graine (guardian_stele.gd), une par région.
var steles: Array = []
## Racines de cendre des gardiens vaincus dont la vraie forme attend (descente_racines.gd).
var descente_racines: Node2D
var lost_sap = null
var camera: Camera2D
## Autels et secrets de la région (altar.gd), sous les personnages.
var altars: Array = []
## Trouvailles de surface (curiosite.gd, regions/<id>.json › curiosites).
var curiosites: Array = []
## Vrai pendant un combat de boss : plus aucun Flétri ne naît autour du joueur.
var spawn_paused := false
var spawn_timer := 1.5
var elapsed := 0.0
var rng := RandomNumberGenerator.new()
## Mode de test automatique (lancer avec « -- --autotest ») : un robot joue, apprend des nœuds
## et enregistre des captures dans godot/autotest/ avant de quitter.
var autotest := false
## « -- --autotest=boss » : le robot est posé dans l'arène de la Mère-Ronce avec un build de test.
var autotest_boss := false
var autotest_time := 0.0
var autotest_shots := [3.0, 25.0, 55.0]
var autotest_done := false
## Robot d'équilibrage (« -- --autotest=build:<nom> », voir build_bot.gd) : joue un build type.
var build_bot = null
## Robot « zone complète » (tests/zone_test.gd, voir zone_bot.gd) : joue la zone jusqu'au boss.
var zone_bot = null
## Sauvegarde à reprendre même en mode robot (tests de reprise) ; vide sinon.
var resume_from := ""
var deaths := 0
## Sauvegarde automatique (désactivée en autotest) : périodique et après chaque changement.
## Coupée tant que _ready n'a pas chargé la partie : pendant l'écran de chargement (construction étalée
## sur plusieurs images), fermer la fenêtre écrasait la sauvegarde par une partie vierge (Game.reset).
const AUTOSAVE_EVERY := 60.0
var autosave_enabled := false
var autosave_timer := AUTOSAVE_EVERY
var autosave_pending := false
## Banc de performance (« -- --benchmark ») : le robot joue face à 120 Flétris pendant
## bench_time secondes (après BENCH_WARMUP de mise en route), puis le temps par image s'affiche.
## Options (docs/performances.md) : « --bench-time=S » (durée), « --hide=sol,ennemis,... »
## (cache des calques pour mesurer leur coût), « --profile » (temps par script, avec
## tools/perf-profile.sh qui instrumente une copie du projet).
const BENCH_ENEMIES := 120
const BENCH_WARMUP := 3.0
var bench_time := 30.0
var benchmark := false
## Scène du banc (« --bench-scene=coeur » ou « boss », vide : 120 Flétris). « coeur » : le siège
## du Cœur avec ses vagues jusqu'à la purification ; « boss » : le combat de la Mère-Ronce, du
## début à la victoire. Le héros a le build du robot du boss (niveau 12, points dans Ronce).
var bench_scene := ""
## « --bench-kinds=fletri,tireur » : seules ces sortes naissent ; « --bench-shot=x.png » : capture
## à la fin du banc (sans le rendu direct à l'écran, qui rend l'image illisible).
var bench_kinds := PackedStringArray()
var bench_shot := ""
var bench_clock := 0.0
## Prototype de la refonte du monde (vague 0 P) : « --bench-at=ronce » joue le banc au milieu du
## Roncier (zone de test du décor composé), « --bench-run=V » y fait traverser le héros à V px/s
## (marche 220, Ruée 1400) pour compter les carrés de sol construits.
var bench_origin := Vector2.ZERO
var bench_orbit := 900.0
var bench_run := 0.0
var _bench_tiles := [0, 0]
var bench_last_usec := 0
## Banc du boss : le combat commence quand ce qui se cuit à l'approche de l'arène est prêt (bord du
## monde, pièces et sol de l'arène). En jeu, le héros y arrive à pied et tout est cuit avant le combat ;
## le banc, lui, pose le héros dans l'arène dès la première image : sans cette attente, il mesurait la
## cuisson du bord (images de 40 à 90 ms pendant 5 s) au lieu du combat. Au plus BENCH_PREP_MAX images.
const BENCH_PREP_MAX := 900
var _bench_prep_frames := 0
var _bench_prep_done := false
## Banc du Cœur : images de suite sans cuisson (voir bench_prepared).
const BENCH_PREP_CALM := 30
var _bench_calm := 0
var _bench_calm_frame := -1
var bench_frames: PackedFloat32Array = PackedFloat32Array()
## À-coups du banc : images de plus de HITCH_MS, avec l'heure, la région et ce qui a coûté (profil).
const HITCH_MS := 50.0
var bench_hitches: Array = []
var bench_cpu := {"process": 0.0, "physics": 0.0, "samples": 0}
## Temps de chaque image découpé : scripts et dessins (de process_frame à frame_pre_draw), puis
## rendu (de frame_pre_draw à frame_post_draw), en microsecondes cumulées.
var bench_seg := {"script": 0, "render": 0, "n": 0}
## « --bench-latence » : sonde de latence appui → image dessinée (scripts/latence_sonde.gd).
var bench_latence: LatenceSonde = null
var _seg_start := 0
var _seg_pre := 0


func _ready() -> void:
	_staged = Flow.launching() and get_tree().current_scene == self
	if _staged:
		get_tree().paused = true
		# Le monde reste caché sous l'écran jusqu'à la fin de la préparation (reveal_world) : son
		# premier dessin, encore direct (rien n'est cuit), coûtait à lui seul ~2 s d'image figée.
		visible = false
	Game.seed_rng(rng)
	_setup_input()
	# Un banc de test peut activer le robot avant d'ajouter la scène (pas de sauvegarde dans ce mode).
	autotest_boss = "--autotest=boss" in OS.get_cmdline_user_args()
	autotest = autotest or autotest_boss or "--autotest" in OS.get_cmdline_user_args()
	benchmark = "--benchmark" in OS.get_cmdline_user_args()
	# Moteur de créatures (sprite_bake.gd) : les Flétris sont des images cuites ; « --no-sprites »
	# revient au dessin direct. Les sortes communes sont cuites au démarrage, celles d'une région à son
	# entrée (_sprites_step), toute autre à sa première apparition.
	Enemy.Sprites.configure()
	if Enemy.Sprites.enabled:
		for kr in Enemy.Sprites.region_kinds(""):
			Enemy.Sprites.request(kr[0])
	build_bot = BuildBot.from_cmdline()
	if build_bot != null:
		autotest = true
		autotest_shots = []
	if benchmark:
		_benchmark_setup()
		# Le robot joue, sans captures ni fin de partie, et rien n'est sauvegardé.
		autotest = true
		autotest_shots = []
		autotest_done = true
		if Game.forced_seed < 0:
			rng.seed = 1
	# Souffle (difficulté dynamique, assist.gd) : jamais pour les robots ni les bancs, dont les
	# mesures doivent rester comparables.
	Assist.disabled = autotest or build_bot != null or benchmark
	# Verrou de phase des boss : coupé pour les tests (lancés par « -s », ils achèvent un boss d'un coup)
	# et les bancs ; les robots d'aventure et de zone le rallument.
	var args := OS.get_cmdline_args()
	Difficulty.phase_lock_off = autotest or benchmark or "-s" in args or "--script" in args
	Assist.reset()
	if autotest:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://autotest"))

	await _launch_step(0.02)
	ground = Ground.new()
	add_child(ground)
	await _launch_step(0.1)
	# Le décor du bord du monde, juste au-dessus du sol (voir world_edge.gd).
	world_edge = WorldEdge.new()
	world_edge.main = self
	add_child(world_edge)
	# Les arbres du décor, les Flétris et le joueur partagent un calque trié en profondeur :
	# un personnage plus haut à l'écran qu'un arbre passe derrière lui.
	actors_layer = Node2D.new()
	actors_layer.y_sort_enabled = true
	var trees_layer := Node2D.new()
	trees_layer.y_sort_enabled = true
	actors_layer.add_child(trees_layer)
	flora = Flora.new()
	flora.ground = ground
	flora.trees_parent = trees_layer
	DecorCompose.configure()
	# En lancement, le décor se plante région par région, une image chacune (flora.build).
	flora.deferred_build = _staged
	add_child(flora)
	if _staged:
		await flora.build(func(f: float): await _launch_step(0.1 + 0.6 * f))
	# Décor cuit (refonte du monde, vague 1 D) : un atlas par région, cuit quand elle entre dans le
	# champ ; « --decor-direct » revient au dessin direct.
	DecorBake.configure()
	DecorBake.install(flora)
	orbs_layer = Node2D.new()
	add_child(orbs_layer)
	# Signatures des attaques du héros : une moitié sous les acteurs, l'autre au-dessus des acteurs mais sous
	# les projectiles.
	var sfx_pair := SkillFx.make_pair()
	add_child(sfx_pair[0])
	skill_fx = sfx_pair[1]
	var afx_pair := AttackFx.make_pair(self)
	add_child(afx_pair[0])
	attack_fx = afx_pair[1]
	# Repère de destination du déplacement au clic droit (mode « moba »), sous les acteurs.
	move_marker = MoveMarker.new()
	move_marker.main = self
	add_child(move_marker)
	# Cible de l'attaque automatique et portée, sous les acteurs.
	target_marker = TargetMarker.new()
	target_marker.main = self
	add_child(target_marker)
	# Sol des Flétris (rendu cuit) : ombres, annonces d'attaque, auras, sous tous les acteurs.
	enemy_ground_layer = Node2D.new()
	add_child(enemy_ground_layer)
	add_child(actors_layer)
	enemies_layer = Node2D.new()
	enemies_layer.y_sort_enabled = true
	actors_layer.add_child(enemies_layer)
	# Flétris de décor qui vivent hors combat, triés avec les acteurs (fletris_vie.gd ; apparence seulement).
	fletris_vie = FletrisVie.new()
	fletris_vie.main = self
	actors_layer.add_child(fletris_vie)
	player = Player.new()
	player.main = self
	player.position = bench_origin
	actors_layer.add_child(player)
	projectiles_layer = Node2D.new()
	add_child(skill_fx)
	add_child(attack_fx)
	# Les menaces devant les effets du héros (retour du 2e testeur) : projectiles et annonces des
	# boss (boss_base.gd › overlay) passent au-dessus des signatures de compétences et d'attaques.
	add_child(projectiles_layer)
	fx = Fx.new()
	fx.main = self
	add_child(fx)
	# Traces, herbe couchée et graine du repos : au niveau du sol, sous les acteurs ; le reste (spirale,
	# greffe, colonne de lumière) au-dessus (world_fx.gd).
	world_fx = WorldFx.new()
	world_fx.setup(self)
	add_child(world_fx)
	move_child(world_fx, flora.get_index() + 1)
	add_child(world_fx.over)
	moments = Moments.new()
	moments.main = self
	add_child(moments)
	var ambience = Ambience.new()
	ambience.main = self
	add_child(ambience)

	var cam := Camera2D.new()
	# Avec l'interpolation physique, Godot force ce mode et le dit dans la sortie : on le choisit
	# avant d'activer le lissage (qui le vérifie).
	cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 8.0
	player.add_child(cam)
	cam.make_current()
	camera = cam

	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 5
	add_child(hud_layer)
	# Premier plan (branches floues aux coins) : sous le HUD, caché avec lui quand l'arbre s'ouvre.
	var premier_plan := PremierPlan.new()
	premier_plan.main = self
	hud_layer.add_child(premier_plan)
	hud = Hud.new()
	hud.main = self
	hud_layer.add_child(hud)

	var tree_layer := CanvasLayer.new()
	tree_layer.layer = 10
	tree_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(tree_layer)
	tree_ui = TreeUI.new()
	tree_layer.add_child(tree_ui)
	# L'arbre couvre tout l'écran : le monde et le HUD ne sont plus dessinés tant qu'il est ouvert.
	tree_ui.toggled.connect(func(open: bool):
		visible = not open
		hud_layer.visible = not open
		# Transition : l'écran s'ouvre depuis un voile sombre, à l'ouverture comme à la fermeture.
		screen_fx.fade(Art.c("decor"), 0.7, 0.0, ScreenFx.FADE_PANEL))

	# Effets d'écran (vignette de dégâts, transitions) : au-dessus de l'arbre, sous le menu pause.
	screen_fx = ScreenFx.new()
	screen_fx.main = self
	add_child(screen_fx)

	var pause_layer := CanvasLayer.new()
	pause_layer.layer = 20
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pause_layer)
	pause_menu = PauseMenu.new()
	pause_menu.main = self
	pause_layer.add_child(pause_menu)

	await _launch_step(0.72)
	# Les Cœurs et l'arène de chaque région (data/regions/<id>.json) : leurs marques au sol se
	# dessinent sous les personnages. heart et arena restent ceux de la région suivie (la première).
	var region_i := 0
	for id in Regions.ids():
		region_i += 1
		await _launch_step(0.72 + 0.25 * region_i / float(Regions.ids().size()))
		var list: Array = []
		var h = null
		for i in Regions.heart_count(id):
			var hi = Heart.new()
			hi.main = self
			hi.region = id
			hi.index = i
			list.append(hi)
			all_hearts.append(hi)
			add_child(hi)
			move_child(hi, actors_layer.get_index())
		for hi in list:
			if h == null or hi.great:
				h = hi
		var a = BossArena.new()
		a.main = self
		a.heart = h
		a.region = id
		hearts[id] = h
		region_hearts[id] = list
		arenas[id] = a
		add_child(a)
		move_child(a, actors_layer.get_index())
		if heart == null or id == focus_region():
			heart = h
			arena = a
	# La finale, sous la graine (hors du carré du monde, voir finale_arena.gd). Le robot des boss la
	# joue avec « -- --autotest=boss --region=finale ».
	finale = FinaleArena.new()
	finale.main = self
	add_child(finale)
	move_child(finale, actors_layer.get_index())
	if focus_region() == "finale":
		arena = finale
	# La descente (jalon 15) : la carte des étages, hors du carré du monde, et le puits de la surface.
	etage_foes = EtageFoes.new(self)
	surface_sommeil = SurfaceSommeil.new(self)
	Game.etage_entered.connect(func(_n): etage_foes.reset())
	etage_map = EtageMap.new()
	etage_map.main = self
	add_child(etage_map)
	move_child(etage_map, actors_layer.get_index())
	etage_larve = EtageLarve.new()
	etage_larve.main = self
	add_child(etage_larve)
	move_child(etage_larve, actors_layer.get_index())
	etage_greffe = EtageGreffe.new()
	etage_greffe.main = self
	add_child(etage_greffe)
	move_child(etage_greffe, actors_layer.get_index())
	_place_sanctuaries()
	_place_replay_stones()
	_place_steles()
	# New Game+ : le fruit de la graine, après la fin de l'aventure (cycle_fruit.gd).
	cycle_fruit = CycleFruit.new()
	cycle_fruit.main = self
	add_child(cycle_fruit)
	move_child(cycle_fruit, actors_layer.get_index())
	rewards_layer = Node2D.new()
	add_child(rewards_layer)
	move_child(rewards_layer, actors_layer.get_index())
	altars = Altar.spawn_all(self, rewards_layer)
	curiosites = Curiosite.spawn_regions(self, rewards_layer)
	masques = Masques.spawn_surface(self, rewards_layer)
	# Démo : la ronce épaisse qui ferme les autres régions, au-dessus des acteurs (le héros passe
	# dessous sans jamais la traverser) ; le sceau de la graine pulse après la fin de la démo.
	if Demo.active():
		demo_wall = DemoWall.new()
		demo_wall.main = self
		add_child(demo_wall)
		move_child(demo_wall, actors_layer.get_index() + 1)

	Sfx.listener = player
	Music.start()
	Game.node_allocated.connect(_on_node_allocated)
	Game.leveled_up.connect(_on_level_up)

	# Une oasis de départ autour de la graine.
	ground.paint(Vector2.ZERO, 260.0, 1.0)
	flora.spawn_patch(Vector2.ZERO, 200.0, 14, Color("7fd36b"))

	# Reprise de la partie sauvegardée : seulement si l'écran titre l'a demandé (« Continuer »).
	# « Nouvelle partie » repart de zéro, et la première sauvegarde automatique remplace l'ancienne.
	autosave_enabled = not autotest
	var loaded := false
	if resume_from != "":
		loaded = SaveGame.load_into(self, resume_from)
	elif not autotest and Flow.continue_requested and not "--new-game" in OS.get_cmdline_user_args():
		loaded = SaveGame.load_into(self)
		if not loaded and SaveGame.last_error != Loc.t("aucune sauvegarde"):
			hud.banner(Loc.t("Sauvegarde illisible (%s) : nouvelle partie.") % SaveGame.last_error)
	if not loaded:
		Game.reset()
		# « -- --etage=N » : la partie commence à cet étage (SaveGame.apply le fait après un chargement).
		etage_map.resume()
	else:
		player.reset_physics_interpolation()
		cam.reset_smoothing()
	Flow.continue_requested = false
	_fresh_game = Flow.fresh_game and not loaded
	Flow.fresh_game = false
	# Après la reprise de la partie : le premier contrôle des objectifs rattrape l'état sans annonce.
	quest_ui = QuestUi.new()
	quest_ui.main = self
	add_child(quest_ui)
	# Monde fané du cycle (New Game+) : teinte du cycle, vague de flétrissure au début d'un cycle.
	cycle_wave = CycleWave.new()
	cycle_wave.main = self
	add_child(cycle_wave)
	Game.tree_changed.connect(request_autosave)
	# Overlay Steam ouvert : la fenêtre garde le focus, la pause vient de Steam (même réglage).
	SteamBridge.overlay_opened.connect(_pause_on_focus_loss)
	if autotest_boss:
		arena.autotest_begin()
	# Banc lancé depuis un export (mesure sur une vraie machine) : affichage comme en jeu.
	_set_direct_to_screen(get_tree().current_scene == self and ((benchmark and bench_shot == "" and not OS.has_feature("template")) or "--rendu-direct" in OS.get_cmdline_user_args()))
	# En jeu et dans le banc, les carrés de sol salis sont refaits peu à peu (pas pendant une capture).
	# De même, le calque des états des Flétris est redessiné 24 fois par seconde au plus (enemy.gd).
	Enemy.over_period = 0.0
	QuestUi.WorldEnding.settled_period = 0.0
	catch_up_light = false
	if get_tree().current_scene == self and (not autotest or benchmark):
		# Compteur de performance (F3, ou « -- --compteur ») : mesure sur une vraie machine.
		add_child(PerfOverlay.new())
		QuestUi.WorldEnding.settled_period = 1.0 / 12.0
		ground.tile_budget = ground.TILE_BUDGET
		Enemy.over_period = 1.0 / 24.0
		catch_up_light = true
	if benchmark and bench_scene == "coeur":
		_bench_coeur_begin()
	if benchmark:
		_benchmark_hide({"sol": ground, "decor": trees_layer, "fleurs": flora, "ennemis": enemies_layer, "sol_ennemis": enemy_ground_layer,
			"joueur": player, "acteurs": actors_layer, "effets": fx, "ambiance": ambience, "hud": hud_layer, "monde": self,
			"bord": world_edge, "vivant": world_fx, "vivant_dessus": world_fx.over, "competences": skill_fx})
	if _staged:
		Flow.launch_progress(1.0)
		get_tree().paused = false
	# Écran de chargement : tout ce qui se cuisait à l'entrée d'une zone est cuit d'avance (world_preload.gd).
	if WorldPreload.wanted(self):
		world_preload = WorldPreload.new()
		world_preload.main = self
		add_child(world_preload)
		world_preload.run()
	elif _staged:
		await reveal_world()
		Flow.launch_finished()
	# New Game+ : un cycle qui vient de commencer par le fruit de la graine l'annonce (cycles.gd).
	Cycles.main_ready(self)


## Montre le monde caché pendant le lancement (voir _staged) et laisse passer son premier dessin
## sous l'écran de chargement, encore opaque.
func reveal_world() -> void:
	if visible:
		return
	visible = true
	await get_tree().process_frame
	await get_tree().process_frame


## Une étape de la construction du monde en lancement (voir _staged) : l'écran avance et une image
## passe. Hors lancement, rien (tout reste dans la même image, comme dans les tests).
func _launch_step(p: float) -> void:
	if not _staged:
		return
	Flow.launch_progress(p)
	await get_tree().process_frame


## Demande une sauvegarde automatique, regroupée sur une seconde (fonctionne aussi en pause).
func request_autosave() -> void:
	# Combat rejoué : la partie enregistrée reste celle d'avant.
	if not autosave_enabled or autosave_pending or Game.replay:
		return
	autosave_pending = true
	await get_tree().create_timer(1.0, true).timeout
	autosave_pending = false
	if is_inside_tree():
		save_game()


func save_game() -> void:
	autosave_timer = AUTOSAVE_EVERY
	if autosave_enabled and not Game.replay:
		SaveGame.save_now(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_pause_on_focus_loss()


## La fenêtre perd le focus (Alt-Tab…) : le menu pause s'ouvre, si le réglage le demande et si
## rien n'a déjà figé le jeu (arbre, carte, autre menu). Jamais pendant un test ou un banc.
func _pause_on_focus_loss() -> bool:
	if not Settings.pause_on_focus_loss or autotest or benchmark or pause_menu == null:
		return false
	if get_tree().paused or pause_menu.visible:
		return false
	pause_menu.open()
	return true


## Quitter la scène (« Retour au titre » ou « Quitter » du menu pause) sauvegarde la partie.
func _exit_tree() -> void:
	Sfx.listener = null
	Sfx.boss_region = ""
	# Steam : plus de région affichée une fois revenu au titre (ou le jeu quitté).
	SteamBridge.set_region("")
	_set_direct_to_screen(false)
	save_game()


func _setup_input() -> void:
	# Toutes les commandes (déplacement, esquive, arbre, carte, journal, barre de compétences) sont
	# réassignables : settings.gd les crée et les adapte au mode de déplacement.
	Settings.apply_bindings()


## Mesure du banc de performance : une fois par image affichée.
func _process(delta: float) -> void:
	if benchmark:
		_benchmark_frame(delta)
	# Niveau de détail des Flétris selon leur nombre (enemy.gd › lod), en jeu et au banc.
	Enemy.lod = Enemy.lod_for(enemies.size(), Enemy.lod) if catch_up_light else 0
	# Effets des attaques et compétences au même niveau de détail (encre_fx.gd › leger).
	EncreFx.leger = Enemy.lod_level()
	_sprites_step()


## Moteur de créatures : demande la cuisson des sortes de la région où entre le héros, et cuit ce qui
## est demandé (une ou deux images de rendu ; dessin direct en attendant). Apparence seulement.
func _sprites_step() -> void:
	if not Enemy.Sprites.enabled:
		return
	if player != null and Engine.get_process_frames() % 30 == 0:
		var here := Regions.region_at(player.position)
		if here != _sprites_region:
			_sprites_region = here
			for kr in Enemy.Sprites.region_kinds(here):
				Enemy.Sprites.request(kr[0])
			for k in _cycle_mix_kinds(here):
				Enemy.Sprites.request(k)
	Enemy.Sprites.pump(self)


## Logique de jeu à pas fixe (60 pas par seconde, quelle que soit la machine).
## Le joueur, les Flétris, les graines, les essences et les nuages avancent aussi dans
## leur _physics_process ; l'affichage est interpolé entre deux pas (project.godot).
## Dernière image où la séparation et les buissons ont été faits (voir _physics_process).
var _world_frame := -1
## Vrai en jeu et au banc (posé dans _ready) ; faux dans les tests et les captures : séparation et
## buissons à chaque pas, comme avant, pour que les parties rejouées restent identiques.
static var catch_up_light := false


func _physics_process(delta: float) -> void:
	_death_fx_step()
	elapsed += delta
	if surface_sommeil != null:
		surface_sommeil.sync(in_etage())
	# La musique suit la vie du sol sous le joueur ; sous la graine, celle de la finale
	# (data/audio.json › regions › finale, la musique du monde tant qu'elle n'est pas écrite).
	var under := underground()
	if quest_ui != null and quest_ui.world_ending.active and not (finale != null and finale.holds(player.position)):
		# La fin jouée dans le monde (ou au fond) : la musique du générique (data/audio.json › regions › generique).
		Music.set_mood(1.0, "generique")
	elif in_etage():
		# Étages : la musique de l'étage (data/etages.json › musique ; la finale en attendant).
		Music.set_mood(0.3, str(Etages.value("musique", "finale")))
	elif under:
		Music.set_mood(finale.music_life(), "finale")
	else:
		Music.set_mood(ground.life_at(player.position), Regions.region_at(player.position))
	# Présence enrichie Steam : la région du héros (sans effet sans Steam).
	if Engine.get_physics_frames() % 60 == 0:
		var here := "finale" if under else Regions.region_at(player.position)
		if in_etage():
			# Étages : « humus », « galeries », « nappe », « fond » (steam/rich_presence.vdf).
			here = SteamBridge.etage_presence(Etages.current())
		SteamBridge.set_region(here if here != "" else "graine")
	if Music.enabled and Engine.get_physics_frames() % 6 == 0:
		_music_state()
	# Morceau de boss fait à la main : suivi à chaque pas, pour que le drop parte à la mesure qui suit
	# vraiment le changement de phase (boss_track.gd).
	if Music.enabled:
		var ma = active_arena()
		if ma == null and finale != null and finale.music_on():
			ma = finale
		if ma == null and not under:
			# Approche d'une arène ouverte : le début du morceau de son boss monte avec la distance.
			var near = arenas.get(Regions.region_at(player.position))
			var lvl: float = near.approach_level() if near != null else 0.0
			# L'appel d'un boss qui attend s'entend de plus loin (dès la graine) : le plus fort l'emporte.
			for a in arenas.values():
				var cl: float = a.call_level()
				if cl > lvl:
					near = a
					lvl = cl
			# Devant une stèle de gardien, quelques mesures de son morceau (aperçu : sa batterie).
			var preview := false
			for st in steles:
				var sl: float = st.preview_level()
				if sl > lvl:
					near = st.arena
					lvl = sl
					preview = true
			Music.approach_boss(near, lvl, preview)
			_call_pulse()
		Music.follow_boss(ma)
	# Bruitages du combat de boss : plus bas, à la version du boss, accordés sur son morceau (sfx.gd).
	var fight = active_arena()
	Sfx.boss_region = str(fight.region) if fight != null else ""
	autosave_timer -= delta
	if autosave_timer <= 0.0:
		save_game()
	if autotest:
		_autotest_step(delta)
	enemies = enemies.filter(func(e): return is_instance_valid(e) and not e.dead)
	if benchmark:
		player.invuln = maxf(player.invuln, 1.0)
		if bench_run > 0.0:
			# Aller-retour sur 1800 px en travers du Roncier, à vitesse constante.
			var side := bench_origin.normalized().orthogonal() if bench_origin != Vector2.ZERO else Vector2.RIGHT
			var u := fposmod(bench_clock * bench_run, 3600.0)
			player.position = bench_origin + side * (absf(u - 1800.0) - 900.0)
		if bench_scene == "zones":
			player.position = _bench_zones_pos()
		if bench_scene.begins_with("etage") and in_etage():
			_bench_etage_step()
		while bench_scene == "" and enemies.size() < BENCH_ENEMIES:
			_spawn_enemy()
	_rebuild_grid()
	# Image en retard (plusieurs pas de jeu dans la même image, fin de partie sur un PC modeste) : la
	# séparation des Flétris et la sortie des buissons ne se font qu'au premier pas de l'image. Ces
	# deux passes coûtaient ~0,7 ms par pas, et chaque pas de plus rendait l'image suivante plus
	# lente encore (docs/performances.md, jalon perf lot 2). À un pas par image, rien ne change.
	var frame := Engine.get_process_frames()
	if frame != _world_frame or not catch_up_light:
		_world_frame = frame
		_separate()
		_push_out_of_bushes()
	_watch_region_state()
	_sync_lost_sap()

	# Apparitions : plus nombreuses et plus serrées au fond du roncier, calmes près de la graine.
	# Elles suivent le niveau et la zone, jamais le temps passé (data/difficulty.json).
	if in_etage():
		# Sous terre : les chambres de l'étage ont leurs habitants (data/etages.json › ennemis).
		etage_foes.step(delta)
		return
	var depth := _region_depth(player.position)
	spawn_timer -= delta * Difficulty.spawn_speedup(depth)
	# Rien ne naît pendant un combat de boss, ni sous la graine.
	if spawn_paused or under:
		spawn_timer = maxf(spawn_timer, 0.5)
	var cap := Difficulty.spawn_cap(Game.level, depth)
	if _first_fletri_step(delta):
		return
	if spawn_timer <= 0.0:
		spawn_timer = Difficulty.spawn_interval(Game.level)
		for i in Difficulty.spawn_burst(Game.level, depth):
			if enemies.size() < cap:
				_spawn_enemy()


## Appel d'un boss au loin (objectif à l'arrivée) : pendant que le début de son morceau monte, la veine,
## la feuille et la pierre du gardien à la graine battent sur ses temps (beat_pulse.gd › update_call).
func _call_pulse() -> void:
	var hand = Music.get("hand")
	if hand == null or not hand.has_method("approach_bars"):
		return
	var bars: float = hand.approach_bars()
	if bars < 0.0 or float(hand.approach_gain) <= 0.01:
		return
	var id := str(hand.boss_id)
	BeatPulse.update_call(BossTrack.track_data(id), str(hand.clip_start), bars, float(hand.approach_gain), id)


## Tutoriel discret (jalon 11) : dans une nouvelle partie, le premier Flétri arrive seul, sur le
## chemin de Ronce ; rien d'autre ne naît tant qu'il vit (au plus FIRST_FLETRI_MAX secondes). On le
## voit tomber sous l'attaque automatique et la terre reverdir : tuer, c'est soigner.
## Une fois passé, le drapeau « tuto_premier_fletri » (sauvegarde) l'empêche de revenir.
const FIRST_FLETRI_MAX := 25.0
var _first_fletri = null
var _first_fletri_t := 0.0
## La partie vient de « Nouvelle partie » (Flow.fresh_game, lu au démarrage).
var _fresh_game := false


## Vrai tant que le premier Flétri occupe la scène (les apparitions ordinaires attendent).
func _first_fletri_step(delta: float) -> bool:
	if not _fresh_game or Game.flags.get("tuto_premier_fletri", false) or autotest or benchmark:
		return false
	if _first_fletri == null and (Game.level > 2 or Game.kills > 0):
		# Partie déjà commencée (sauvegarde d'avant le jalon 11) : rien à apprendre.
		return false
	if _first_fletri == null:
		var ids: Array = Regions.ids()
		var toward: Vector2 = Regions.center("ronce" if "ronce" in ids else str(ids[0])) if not ids.is_empty() else Vector2.RIGHT
		var pos: Vector2 = player.position + (toward - player.position).normalized() * 620.0
		_first_fletri = spawn_enemy_kind(_pick_kind(pos), pos, threat(pos))
		_first_fletri_t = 0.0
		return true
	_first_fletri_t += delta
	if not is_instance_valid(_first_fletri) or _first_fletri.dead or _first_fletri_t > FIRST_FLETRI_MAX:
		Game.flags["tuto_premier_fletri"] = true
		spawn_timer = maxf(spawn_timer, 2.0)
		return false
	return true


func _rebuild_grid() -> void:
	grid.clear()
	# grid.insert() déroulé ici (un appel de moins par Flétri et par pas) : mêmes cases, même ordre.
	var cells: Dictionary = grid.cells
	for i in enemies.size():
		var e = enemies[i]
		e.index = i
		var p: Vector2 = e.position
		var k: int = (floori(p.x / SpatialGrid.CELL) + SpatialGrid.KEY_OFF) * SpatialGrid.KEY_ROW + floori(p.y / SpatialGrid.CELL) + SpatialGrid.KEY_OFF
		var list = cells.get(k)
		if list == null:
			cells[k] = [e]
		else:
			list.append(e)


## Flétris vivants dont le corps touche le disque donné (centre, rayon), trouvés par la grille.
## Avec touch_body = false, c'est leur centre qui doit être dans le disque.
func enemies_near(center: Vector2, radius: float, touch_body := true) -> Array:
	var out: Array = []
	# Marge : les Flétris ont pu bouger depuis la reconstruction de la grille.
	for e in grid.query(center, radius + Enemy.MAX_RADIUS + 8.0):
		if is_instance_valid(e) and not e.dead:
			var r: float = radius + (e.radius if touch_body else 0.0)
			if e.radius <= Enemy.MAX_RADIUS and e.position.distance_squared_to(center) < r * r:
				out.append(e)
	for e in big_enemies:
		if is_instance_valid(e) and not e.dead:
			var r: float = radius + (e.radius if touch_body else 0.0)
			if e.position.distance_squared_to(center) < r * r:
				out.append(e)
	return out


## Évite que les Flétris s'empilent en un seul point (voisins trouvés par la grille).
func _separate() -> void:
	# Même calcul, même ordre que de pousser les nœuds un à un, mais sur des tableaux locaux :
	# lire et écrire la position d'un nœud coûte cher, et ce calcul touche des centaines de paires
	# par pas (docs/performances.md). Les positions sont recopiées dans les nœuds à la fin.
	var n := enemies.size()
	var pos := PackedVector2Array()
	var rad := PackedFloat64Array()
	var anchored := PackedByteArray()
	pos.resize(n)
	rad.resize(n)
	anchored.resize(n)
	var cells := {}
	for i in n:
		var e = enemies[i]
		pos[i] = e.position
		rad[i] = e.radius
		anchored[i] = 1 if e.anchored else 0
		var key := Vector2i(floori(pos[i].x / SpatialGrid.CELL), floori(pos[i].y / SpatialGrid.CELL))
		if cells.has(key):
			cells[key].append(i)
		else:
			cells[key] = PackedInt32Array([i])
	var moved := false
	for i in n:
		# Même recherche que grid.query(position, rayon + MAX_RADIUS), avec la position du moment.
		var reach: float = rad[i] + Enemy.MAX_RADIUS
		var c0 := pos[i] - Vector2(reach, reach)
		var c1 := pos[i] + Vector2(reach, reach)
		var lo := Vector2i(floori(c0.x / SpatialGrid.CELL), floori(c0.y / SpatialGrid.CELL))
		var hi := Vector2i(floori(c1.x / SpatialGrid.CELL), floori(c1.y / SpatialGrid.CELL))
		for cy in range(lo.y, hi.y + 1):
			for cx in range(lo.x, hi.x + 1):
				var list = cells.get(Vector2i(cx, cy))
				if list == null:
					continue
				for j in list:
					if j <= i:
						continue
					var d: Vector2 = pos[j] - pos[i]
					var min_d: float = rad[i] + rad[j]
					var l2 := d.length_squared()
					if l2 < min_d * min_d and l2 > 0.01:
						var l := sqrt(l2)
						var push := d / l * (min_d - l) * 0.5
						# Un ennemi ancré (Nid) ne bouge pas : l'autre est poussé deux fois plus.
						if anchored[i]:
							pos[j] += push * (0.0 if anchored[j] else 2.0)
						elif anchored[j]:
							pos[i] -= push * 2.0
						else:
							pos[i] -= push
							pos[j] += push
						moved = true
	if moved:
		for i in n:
			if enemies[i].position != pos[i]:
				enemies[i].position = pos[i]


## Les buissons d'épines du roncier sont des obstacles pour le joueur et les ennemis.
func _push_out_of_bushes() -> void:
	# Loin des buissons (aucun dans le voisinage 3 × 3 de son carré), flora.push_out rend la position
	# telle quelle : le même test est fait ici, sans appel. La position est réécrite dans tous les cas
	# (même inchangée, l'écrire compte pour l'interpolation physique : docs/performances.md, jalon 12).
	var near: Dictionary = flora.bush_near
	var cell: float = Flora.BUSH_CELL
	for e in enemies:
		if not e.anchored:
			var p: Vector2 = e.position
			if near.has(Vector2i(floori(p.x / cell), floori(p.y / cell))):
				p = flora.push_out(p, e.radius)
			e.position = p
	player.position = flora.push_out(player.position, player.radius)
	# Démo : personne ne franchit la ronce qui ferme les autres régions.
	if demo_wall != null:
		for e in enemies:
			if not e.anchored:
				e.position = Demo.keep_inside(e.position, e.radius)
		player.position = clamp_to_world(player.position)


## Suit les drapeaux d'aventure posés par les Cœurs de flétrissure : la terre de chaque région
## s'apaise d'un cran par Cœur purifié.
func _watch_region_state() -> void:
	for id in Regions.ids():
		var done := Regions.hearts_done(id, Game.flags)
		# Tous les Cœurs purifiés sans le drapeau de la région (drapeaux posés un à un par un test ou
		# une sauvegarde bricolée) : il est posé, l'arène s'ouvre.
		if done >= Demo.hearts_needed(id) and not Game.flags.get(Regions.heart_flag(id), false):
			Game.flags[Regions.heart_flag(id)] = true
		var k := float(done) / float(maxi(1, Regions.heart_count(id)))
		if k != float(regions_purified.get(id, 0.0)):
			regions_purified[id] = k
			ground.set_purified(id, k)


# --- Régions du monde (voir regions.gd) ---

## Région suivie par les robots et le mode « -- --autotest=boss » : celle de « -- --region=<id> »,
## sinon la première. main.heart et main.arena sont les siens.
static func focus_region() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--region="):
			return arg.substr(9)
	return Regions.ids()[0] if not Regions.ids().is_empty() else ""


## Arène où un combat de boss a lieu (celle d'une région ou la finale), ou null.
func active_arena():
	for a in arenas.values():
		if a.in_combat():
			return a
	if finale != null and finale.in_combat():
		return finale
	if etage_map != null and etage_map.built > 0:
		return etage_map.active_arena()
	return null


## Vrai quand le joueur est sous la graine (arène de la finale ou étage de la descente, hors du carré
## du monde).
func underground() -> bool:
	return player != null and ((finale != null and finale.holds(player.position)) or in_etage())


## Vrai quand le joueur est dans un étage de la descente (etage_map.gd).
func in_etage() -> bool:
	return etage_map != null and player != null and etage_map.holds(player.position)


## Borne une position au monde carré (± world_half) ; sous la graine, l'arène de la finale la tient ;
## dans un étage, ses salles et couloirs.
func clamp_to_world(pos: Vector2) -> Vector2:
	if finale != null and finale.holds(pos):
		return pos
	if etage_map != null and etage_map.holds(pos):
		return etage_map.keep_inside(pos, player.radius if player != null else 0.0)
	if demo_wall != null:
		pos = Demo.keep_inside(pos, player.radius if player != null else 0.0)
	return pos.clamp(Vector2(-world_half, -world_half), Vector2(world_half, world_half))


## Position à montrer sur la carte du monde : sous la graine, la brèche à son pied.
func map_position(pos: Vector2) -> Vector2:
	if etage_map != null and etage_map.holds(pos):
		return etage_map.WELL
	return finale.descent_point() if finale != null and finale.holds(pos) else pos


## Couches de la musique (music.gd) : combat selon les Flétris proches (une élite compte triple), siège
## d'un Cœur où se tient le joueur, combat de boss.
func _music_state() -> void:
	var n := 0.0
	for e in enemies_near(player.position, 560.0, false):
		n += 3.0 if e.get("elite") == true else 1.0
	Music.set_combat(clampf(n / 6.0, 0.0, 1.0))
	var h = siege_heart()
	Music.set_heart(1.0 if h != null and h.center.distance_to(player.position) < h.zone * 1.3 else 0.0)
	Music.set_boss(in_boss_fight())


## Vrai pendant un combat de boss, dans n'importe quelle région.
func in_boss_fight() -> bool:
	return active_arena() != null


## Cœur assiégé en ce moment, ou null.
func siege_heart():
	for h in all_hearts:
		if h.state == "siege":
			return h
	return null


## Cœur de la région à purifier le plus proche de « from » (le Grand Cœur quand tous le sont), ou null.
func next_heart(region: String, from: Vector2):
	var best = null
	var best_d := INF
	for h in region_hearts.get(region, []):
		if h.state == "purifie" or h.flag_set():
			continue
		var d: float = h.center.distance_squared_to(from)
		if d < best_d:
			best_d = d
			best = h
	return best if best != null else hearts.get(region)


## Apparitions de chaque région (« spawn » de data/regions/<id>.json).
static func _region_spawns() -> Dictionary:
	var out := {}
	for id in Regions.ids():
		var sp := Regions.section(id, "spawn")
		if not sp.is_empty():
			out[id] = sp
	return out


## Région du monde à cette position : son identifiant ("ronce" dans le roncier), "" ailleurs.
func region_at(pos: Vector2) -> String:
	return Regions.region_at(pos)


## Centre d'une région (là où se dresse son Cœur de flétrissure).
func region_center(id: String) -> Vector2:
	return Regions.center(id)


## Profondeur dans une région, de 0 (au bord, près de la graine) à 1 (au fond).
func _region_depth(pos: Vector2) -> float:
	var reg := region_at(pos)
	if reg == "" or not region_spawn.has(reg):
		return 0.0
	return clampf((pos.length() - Regions.INNER) / (float(region_spawn[reg].get("far", 2400.0)) - Regions.INNER), 0.0, 1.0)


## Facteur des dégâts d'une branche de l'arbre sur un ennemi : les ennemis du roncier
## ignorent 25 % des dégâts de Ronce (« resist » dans enemies.json), ce qui pousse à mélanger
## les branches. Sans branche (""), ou pour un ennemi sans résistances, le facteur vaut 1.
func branch_factor(e, branch: String) -> float:
	if branch == "" or not ("resist" in e):
		return 1.0
	return 1.0 - float(e.resist.get(branch, 0.0))


## Menace d'un ennemi né à cet endroit : niveau du joueur, profondeur dans la région et Cœurs
## de flétrissure purifiés (voir difficulty.gd). Sans position : là où se tient le joueur.
func threat(pos = null) -> float:
	var at: Vector2 = player.position if pos == null else pos
	return Difficulty.threat(Game.level, _region_depth(at), hearts_purified(), Game.total_points())


## Ancien nom de threat(), gardé le temps du jalon 4 : menace là où se tient le joueur.
func power() -> float:
	return threat()


## Nombre de régions dont tous les Cœurs de flétrissure sont purifiés (la menace en tient compte).
func hearts_purified() -> int:
	var n := 0
	for id in Regions.ids():
		if Game.flags.get(Regions.heart_flag(id), false):
			n += 1
	return n


func _spawn_enemy() -> void:
	if in_etage():
		etage_foes.spawn_one(false)
		return
	var pos := Vector2.ZERO
	# Démo : un endroit derrière la ronce est ramené contre la haie, ce qui peut tomber tout près du
	# héros (vu à 94 px, jalon 13 A). Faute d'endroit libre, on garde le plus éloigné du héros.
	var fallback := Vector2.INF
	var tries := 8 if demo_wall != null else 4
	# La vie repousse les Flétris : on évite de les faire naître en terre ravivée.
	for attempt in tries:
		var a := rng.randf() * TAU
		pos = player.position + Vector2.from_angle(a) * rng.randf_range(760.0, 980.0)
		pos = pos.clamp(Vector2(-WORLD_HALF, -WORLD_HALF), Vector2(WORLD_HALF, WORLD_HALF))
		if demo_wall != null and not Demo.allowed(pos, 30.0):
			var inside := Demo.keep_inside(pos, 30.0)
			if fallback == Vector2.INF or inside.distance_squared_to(player.position) > fallback.distance_squared_to(player.position):
				fallback = inside
			pos = fallback
			continue
		if ground.life_at(pos) < 0.5:
			break
	var e = spawn_enemy_kind(_pick_kind(pos), pos, threat(pos))
	_roll_elite(e, pos)


## Sorte d'ennemi à faire naître ici : une sorte du roncier, ou un Flétri ordinaire.
func _pick_kind(pos: Vector2):
	if not bench_kinds.is_empty():
		return bench_kinds[rng.randi() % bench_kinds.size()]
	var reg := region_at(pos)
	if Cycles.exalted():
		var mixed := _cycle_mix_kind(reg, pos)
		if mixed != "":
			return mixed
	elif _variety(pos) > 0.0:
		var varied := _cycle_mix_kind(reg, pos, _variety_mix(), float(Difficulty.section("variety").get("share", 0.0)) * _variety(pos))
		if varied != "":
			return varied
	if region_spawn.has(reg):
		var regional := _region_kind(reg, pos)
		if regional != "":
			return regional
	return _ordinary_kind()


## New Game+ (jalon 14 M) : Flétri d'une autre région mêlé aux habitués. data/cycles.json › mix,
## par région où naît l'ennemi (« ordinaires » hors région) : « share » des apparitions, sortes
## tirées selon leurs poids, « min_dist » : distance minimale à la graine par sorte. "" : pas de mélange.
## mix et share : une autre table (même forme) et une autre part, pour la variété du cycle 1 (_variety).
func _cycle_mix_kind(reg: String, pos: Vector2, mix = null, share := -1.0) -> String:
	var entry = (Cycles.value("mix", {}) if mix == null else mix).get(reg if reg != "" else "ordinaires", null)
	if not entry is Dictionary or rng.randf() >= (float(entry.get("share", 0.0)) if share < 0.0 else share):
		return ""
	var min_dist: Dictionary = entry.get("min_dist", {})
	var kinds := {}
	var total := 0.0
	for k in entry.get("kinds", {}):
		if pos.length() >= float(min_dist.get(k, 0.0)) and Enemy.KIND_INDEX.has(k):
			kinds[k] = float(entry["kinds"][k])
			total += kinds[k]
	var pick := rng.randf() * total
	for k in kinds:
		pick -= kinds[k]
		if pick <= 0.0:
			return k
	return ""


## Sortes mêlées aux habitués d'une région au cycle en cours (cuites à l'entrée dans la région).
func _cycle_mix_kinds(reg: String) -> Array:
	var mix = Cycles.value("mix", {}) if Cycles.exalted() else (_variety_mix() if _variety(player.position if player != null else Vector2.ZERO) > 0.0 else {})
	var entry = mix.get(reg if reg != "" else "ordinaires", null) if mix is Dictionary else null
	return entry.get("kinds", {}).keys() if entry is Dictionary else []


## Variété au cycle 1 (équilibrage du 5/12, demande d'Antoine : des monstres plus variés en plus de plus
## gros quand le héros est fort). De 0 sous difficulty.json › variety › from (menace) à 1 à « full » ; au
## cycle 1 seulement (le New Game+ a son propre mélange). Elle mêle aux habitués, pour « share » × ce
## facteur des apparitions, les sortes du mélange du cycle 2 (cycles.json › mix), et rend les élites plus
## fréquentes (× elite_mult au plein).
func _variety(pos: Vector2) -> float:
	var v: Dictionary = Difficulty.section("variety")
	if v.is_empty() or Cycles.exalted() or not bool(v.get("enabled", false)):
		return 0.0
	var lo := float(v.get("from", 99.0))
	var hi := maxf(float(v.get("full", lo + 1.0)), lo + 0.01)
	return clampf((threat(pos) - lo) / (hi - lo), 0.0, 1.0)


func _variety_mix() -> Dictionary:
	var m = Cycles.value("mix", {}, 2)
	return m if m is Dictionary else {}


## Flétri ordinaire tiré selon les poids de « ordinary », parmi les sortes permises à ce niveau
## et pas déjà trop nombreuses.
func _ordinary_kind() -> String:
	var kinds: Dictionary = ordinary_spawn.get("kinds", {"fletri": 1.0})
	var min_level: Dictionary = ordinary_spawn.get("min_level", {})
	var max_alive: Dictionary = ordinary_spawn.get("max_alive", {})
	var allowed := {}
	var total := 0.0
	for k in kinds:
		if Game.level < int(min_level.get(k, 1)):
			continue
		if max_alive.has(k) and enemies.filter(func(e): return e.get("kind_id") == k).size() >= int(max_alive[k]):
			continue
		allowed[k] = float(kinds[k])
		total += float(kinds[k])
	var pick := rng.randf() * total
	for k in allowed:
		pick -= allowed[k]
		if pick <= 0.0:
			return k
	return "fletri"


## Tirage d'une élite : rare près de la graine, un peu moins au fond d'une région ; au plus
## « max_alive » en même temps. Réglages : section « elites » de difficulty.json.
func _roll_elite(e, pos: Vector2) -> void:
	var cfg: Dictionary = Enemy.ELITES
	if cfg.is_empty() or Game.level < int(cfg.get("min_level", 1)) or not e.can_be_elite():
		return
	var chance := lerpf(float(cfg.get("chance", 0.01)), float(cfg.get("chance_far", 0.03)), _region_depth(pos))
	# New Game+ : data/cycles.json › elites (chance × chance_mult, plus d'élites à la fois, plus de doubles).
	var cyc: Dictionary = Cycles.value("elites", {})
	chance *= float(cyc.get("chance_mult", 1.0))
	chance *= lerpf(1.0, float(Difficulty.section("variety").get("elite_mult", 1.0)), _variety(pos))
	if rng.randf() >= chance:
		return
	if enemies.filter(func(x): return x.get("elite") == true).size() >= int(cyc.get("max_alive", cfg.get("max_alive", 2))):
		return
	make_elite(e, rng.randf() < float(cyc.get("two_affixes", cfg.get("two_affixes", 0.0))) and Game.level >= int(cfg.get("two_affixes_level", 1)))


## Fait d'un ennemi une élite à un ou deux modificateurs tirés selon leurs poids.
func make_elite(e, two := false) -> void:
	var pool: Array = e.allowed_affixes()
	var picked: Array = []
	for n in (2 if two else 1):
		var total := 0.0
		for a in pool:
			total += float(Enemy.ELITES["affixes"][a].get("weight", 1.0))
		var pick := rng.randf() * total
		var chosen := ""
		for a in pool:
			pick -= float(Enemy.ELITES["affixes"][a].get("weight", 1.0))
			if pick <= 0.0:
				chosen = a
				break
		# Arrondi des poids : le dernier tirage peut finir juste au-dessus de zéro.
		if chosen == "" and not pool.is_empty():
			chosen = pool.back()
		if chosen != "":
			picked.append(chosen)
			pool.erase(chosen)
	# Aucun modificateur permis à cette sorte : pas d'élite (sans nom ni signe).
	if picked.is_empty():
		return
	e.make_elite(picked)


## Sorte du roncier à faire naître ici, ou "" pour un Flétri ordinaire. La part des ennemis de la
## région grandit avec la distance à la graine, et baisse une fois son Cœur purifié.
func _region_kind(reg: String, pos: Vector2) -> String:
	var sp: Dictionary = region_spawn[reg]
	var share := lerpf(sp.get("share_near", 0.25), sp.get("share_far", 0.8), _region_depth(pos))
	if Game.flags.get(Regions.heart_flag(reg), false):
		share *= float(sp.get("purified_factor", 1.0))
	if rng.randf() >= share:
		return ""
	# Les colosses d'une région (« min_dist ») vivent loin de la graine : près d'elle, on tire parmi
	# les autres sortes. Sans ce garde, un héros de niveau 3 qui part vers une région voisine de
	# celles de Sève et d'Aube tombait sur des Souches, des Quartz et des Menhirs à 150-170 PV.
	var min_dist: Dictionary = sp.get("min_dist", {})
	var kinds := {}
	var total := 0.0
	for k in sp.get("kinds", {}):
		if pos.length() >= float(min_dist.get(k, 0.0)):
			kinds[k] = float(sp["kinds"][k])
			total += kinds[k]
	var pick := rng.randf() * total
	var id := ""
	for k in kinds:
		id = k
		pick -= kinds[k]
		if pick <= 0.0:
			break
	if id == "":
		return ""
	if Enemy.KINDS[Enemy.kind_index(id)].get("behavior", "") == "nest":
		var nests := enemies.filter(func(e): return e.behavior == "nest").size()
		if pos.length() < float(sp.get("nest_min_dist", 0.0)) or nests >= int(sp.get("max_nests", 3)):
			# Trop près de la graine ou trop de nids : une des deux sortes de repli, à pile ou face.
			var fallback: Array = sp.get("nest_fallback", ["chargeur", "tireur"])
			id = fallback[0] if rng.randf() < 0.5 else fallback[1]
	return id


## Fait naître un ennemi d'une sorte donnée (indice ou identifiant de enemies.json).
## « parent » : le Nid qui l'a fait naître (il compte ses petits).
func spawn_enemy_kind(kind, pos: Vector2, pwr: float, parent = null):
	var e = Enemy.new()
	e.main = self
	e.position = pos
	e.setup(kind, pwr)
	enemies_layer.add_child(e)
	enemies.append(e)
	if parent != null:
		parent.young.append(e)
	return e


## Fait naître un Flétri d'un type donné à un endroit précis (vagues du Cœur, petits du boss).
func spawn_enemy_at(pos: Vector2, kind: int):
	var e = Enemy.new()
	e.main = self
	e.position = pos
	e.setup(kind, threat(pos))
	enemies_layer.add_child(e)
	enemies.append(e)
	return e


func spawn_projectile(pos: Vector2, vel: Vector2, damage: float, pierce: int, size := 1.0):
	var p = Projectile.new()
	p.main = self
	p.position = pos
	p.vel = vel
	p.damage = damage
	p.pierce = pierce
	p.radius *= size
	projectiles_layer.add_child(p)
	return p


## Applique un coup du joueur : critique, poison, vol de vie, effets déclenchés par un critique.
## « branch » : branche de l'arbre d'où vient le coup (« ronce » pour les épines, la Couronne
## d'épines et les compétences de Ronce), pour les résistances des ennemis de région.
## Renvoie true si le coup a porté (vie ou bouclier entamé, ou ennemi tué) : un Flétri qui esquive
## (planeur en vol, fouisseur sous terre) ou un boss qui attend ne prend ni les effets au coup ni les états.
func player_hit_enemy(e, base: float, can_explode := true, branch := "") -> bool:
	# Loi « nuit » (etage_nuit.gd) : un coup porté éclaire un instant.
	Nuit.add_light(e.position, Nuit.HIT_LIGHT[0], Nuit.HIT_LIGHT[1])
	var s: Dictionary = Game.stats
	var dmg := base * branch_factor(e, branch)
	# Un ennemi ébloui (Aube) est plus souvent frappé en critique.
	var crit_chance: float = s["crit"] + hit_crit_bonus + dazzle_of(e); moments.crit_chance = crit_chance; var crit: bool = rng.randf() < crit_chance
	if crit:
		dmg *= s["crit_mult"] * (1.0 + hit_crit_extra)
	# Les étincelles du coup prennent la couleur de son élément (charte) : racines, épines de Ronce, lumière d'Aube.
	fx.hit_element = "racine" if root_hit_base > 0.0 or branch == "racine" else ("epine" if branch == "ronce" else ("lumiere" if branch == "aube" else ""))
	fx.hit_branch = branch
	fx.player_hit = true
	# Coup porté ou non : un Flétri qui esquive (planeur en vol, fouisseur sous terre), un boss qui
	# attend la musique ou se transforme ne perd rien, et ne donne ni poison, ni saignement, ni vol de vie.
	var hp_before: float = float(e.hp)
	var shield_before = e.get("shield")
	e.take_damage(dmg, crit)
	var landed: bool = e.dead or float(e.hp) < hp_before or (shield_before != null and float(e.shield) < float(shield_before))
	fx.player_hit = false
	fx.hit_branch = ""
	world_fx.on_hit(e.position, branch, fx.hit_element, crit, s["poison"] > 0.0, s["bleed"] > 0.0)
	fx.hit_element = ""
	Sfx.play(enemy_sound(e, "sound_crit" if crit else "sound_hit", "critique" if crit else "impact"), e.position)
	if s["poison"] > 0.0 and landed:
		e.apply_poison(dmg * s["poison"], 3.0)
	if s["bleed"] > 0.0 and landed and not e.dead:
		e.apply_status("saignement", dmg * s["bleed"], BLEED_BASE_DURATION * s["bleed_duration"])
	if s["lifesteal"] > 0.0 and landed:
		player.heal(dmg * s["lifesteal"])
	if crit and can_explode and landed:
		Game.fire("crit", enemy_ctx(e, base))
	return landed


## Chance de critique en plus contre un ennemi ébloui (état « ebloui » d'Aube), 0 sinon.
func dazzle_of(e) -> float:
	if "dazzle_time" in e:
		return e.dazzle_value if e.dazzle_time > 0.0 else 0.0
	if "statuses" in e:
		return float(e.statuses.get("ebloui", {}).get("value", 0.0))
	return 0.0


## Contexte d'un évènement qui vise un ennemi, avec les états des conditions « cible_… ».
func enemy_ctx(e, base: float) -> Dictionary:
	# La Mère-Ronce garde ses états dans « statuses » plutôt que dans bleed_stacks / root_time.
	var bleeding := 0.0
	var rooted := 0.0
	if "bleed_stacks" in e:
		bleeding = float(e.bleed_stacks.size())
		rooted = e.root_time
	elif "statuses" in e:
		bleeding = float(e.statuses.get("saignement", {}).get("stacks", 0))
		rooted = float(e.statuses.get("enracine", {}).get("time", 0.0))
	return {
		"main": self, "enemy": e, "base": base,
		"cible_empoisonnee": e.poison_time,
		"cible_saignante": bleeding,
		"cible_enracinee": rooted,
		"cible_eblouie": 1.0 if dazzle_of(e) > 0.0 else 0.0,
	}


## Un coup au corps à corps (fouet) a touché un ennemi.
func on_melee_hit(e, base: float) -> void:
	Game.fire("melee_hit", enemy_ctx(e, base))


## À-coup de saignement sur un ennemi (appelé par enemy.gd).
func on_bleed_tick(e, amount: float) -> void:
	Game.fire("bleed_tick", enemy_ctx(e, amount))


## Un ennemi vient d'être enraciné (appelé par enemy.gd).
func on_enemy_rooted(e) -> void:
	Game.fire("root", enemy_ctx(e, root_hit_base))


func damage_area(center: Vector2, radius: float, amount: float, knockback: float, branch := "") -> void:
	for e in enemies_near(center, radius):
		if e.dead:
			continue
		var d: Vector2 = e.position - center
		player_hit_enemy(e, amount, true, branch)
		if knockback > 0.0 and d.length() > 0.1 and not e.anchored:
			e.position += d.normalized() * knockback


## Son d'un ennemi : celui de sa sorte dans enemies.json (« sound_hit », « sound_crit », « sound_death »),
## à défaut « fallback ». Les boss n'ont pas de sorte : leur son vient de leur script.
func enemy_sound(e, key: String, fallback: String) -> String:
	var k = e.get("kind")
	if k is int and k >= 0 and k < Enemy.KINDS.size():
		return str(Enemy.KINDS[k].get(key, fallback))
	return fallback


func on_enemy_killed(e) -> void:
	if not Game.replay:
		Game.kills += 1
	# Une élite laisse une gerbe d'essences, et parfois une greffe (tâche B).
	var is_elite: bool = e.get("elite") == true
	# Monde vivant (world_life.gd) : l'herbe se redresse, la faune proche s'enfuit.
	world_fx.react("death", e.position, 1.5 if is_elite else 1.0)
	# Une élite meurt avec un son à elle (s'il existe, sinon celui de sa sorte).
	Sfx.play("mort_elite" if is_elite and Sfx.has_sound("mort_elite") else enemy_sound(e, "sound_death", "mort"), e.position)
	var n_orbs := 6 if is_elite else 1
	if Game.replay:
		n_orbs = 0   # combat rejoué : pas de sève
	for i in n_orbs:
		var o = Orb.new()
		o.main = self
		o.position = e.position + (Vector2.from_angle(TAU * i / n_orbs) * 22.0 if n_orbs > 1 else Vector2.ZERO)
		o.value = e.xp_value / n_orbs
		orbs_layer.call_deferred("add_child", o)
	if is_elite:
		_on_elite_killed(e)
	# Chaque Flétri purifié rend un peu de vie au sol. Les tirages se font tout de suite (même
	# suite de hasard), les effets peuvent attendre quelques pas lors d'une mort en série.
	var pos: Vector2 = e.position
	var r: float = e.radius
	var col: Color = e.color
	var flower := Vector2.INF
	if rng.randf() < 0.6:
		flower = pos + Vector2(rng.randf_range(-14, 14), rng.randf_range(-14, 14))
	# La vie rendue au sol reste immédiate : le sol regroupe les retouches d'une même image en un
	# seul nouveau rendu de ses carrés (ground.gd), les étaler en ferait plusieurs.
	ground.paint(pos, 46.0 + r, 0.3)
	death_fx(func():
		if flower != Vector2.INF:
			flora.add_flower(flower)
		fx.ring(pos, r, r * 2.5, 0.35, Color(0.85, 0.95, 0.75, 0.8), 3.0)
		fx.death(pos, r, col, ground.life_at(pos) > 0.45, is_elite))
	Game.fire("kill", enemy_ctx(e, 0.0))


## Effets d'une mort (fleur, anneau, éclats, restes) : tout de suite, sauf lors d'une
## mort en série (purification du Cœur, grande attaque) où ils sont étalés sur les pas suivants,
## DEATH_FX_PER_STEP au plus par pas de jeu. Sans cela, 40 morts d'un coup faisaient une image
## de plus de 100 ms (docs/performances.md).
const DEATH_FX_PER_STEP := 6
var _death_fx_left := DEATH_FX_PER_STEP
var _death_fx_queue: Array[Callable] = []

func death_fx(c: Callable) -> void:
	if _death_fx_left > 0 and _death_fx_queue.is_empty():
		_death_fx_left -= 1
		c.call()
	else:
		_death_fx_queue.append(c)


func _death_fx_step() -> void:
	_death_fx_left = DEATH_FX_PER_STEP
	while _death_fx_left > 0 and not _death_fx_queue.is_empty():
		_death_fx_left -= 1
		_death_fx_queue.pop_front().call()


## Fait tomber une greffe au sol, à ramasser (contrat de la tâche B). id vide : une greffe tirée
## parmi celles des élites (Game.roll_graft("elite")). Ne fait rien (renvoie null) s'il n'y a rien
## à donner, ou si la greffe est déjà possédée ou déjà au sol.
func drop_graft(pos: Vector2, id := ""):
	if id == "":
		id = Game.roll_graft("elite")
	if id == "" or Game.has_graft(id) or not Content.grafts().has(id):
		return null
	for g in orbs_layer.get_children():
		if g is GraftPickup and g.graft_id == id and not g.is_queued_for_deletion():
			return null
	var g = GraftPickup.new()
	g.main = self
	g.graft_id = id
	g.position = pos
	Game.grafts_on_ground[id] = true
	orbs_layer.call_deferred("add_child", g)
	return g


## Greffes au sol pas encore ramassées, pour la sauvegarde : [[x, y, greffe], …].
func export_ground_grafts() -> Array:
	var out: Array = []
	for g in orbs_layer.get_children():
		if g is GraftPickup and not g.is_queued_for_deletion():
			out.append([g.position.x, g.position.y, g.graft_id])
	return out


func import_ground_grafts(list: Array) -> void:
	for g in orbs_layer.get_children():
		if g is GraftPickup:
			g.queue_free()
	for item in list:
		if item is Array and item.size() >= 3:
			var g = drop_graft(Vector2(float(item[0]), float(item[1])), str(item[2]))
			if g != null:
				g.pop = 0.0


func _on_elite_killed(e) -> void:
	fx.ring(e.position, e.radius, e.radius * 4.0, 0.6, Color("f2c75a"), 5.0)
	fx.text(e.position + Vector2(0, -e.radius - 30), Loc.t("%s vaincu") % e.elite_name, Color("f2c75a"), 18, 1.6)
	if Game.graft_pool("elite").is_empty():
		# Toutes les greffes d'élite sont trouvées : l'élite lâche à la place une goutte de sève dorée.
		if not Game.replay:
			var o = Orb.new()
			o.main = self
			o.golden = true
			o.position = e.position
			o.value = e.xp_value * float(Enemy.ELITES.get("gold_xp", 1.0))
			orbs_layer.call_deferred("add_child", o)
	elif rng.randf() < float(Enemy.ELITES.get("graft_chance", 0.0)):
		drop_graft(e.position)
	elite_killed.emit(e)


func player_died() -> void:
	# Combat rejoué : tomber ne coûte rien (ni sève lâchée, ni mort comptée, ni Souffle).
	if Game.replay:
		_replay_died()
		return
	deaths += 1
	if Objectives.main == self:
		Objectives.note_death()
	# Robot d'équilibrage : la mort est seulement comptée, le joueur repart sur place avec toute
	# sa vie. Sinon chaque mort vide l'écran et offre des ennemis frais et faciles, et le build
	# qui meurt le plus semble le plus fort.
	if build_bot != null:
		player.hp = Game.stats["max_hp"]
		player.invuln = 1.0
		return
	# Un combat en cours se remet à zéro : siège du Cœur à recommencer, Mère-Ronce rendormie
	# (elle disparaît avec les autres ennemis, voir boss_arena._fight_lost).
	var reset := ""
	var fight = active_arena()
	# Souffle (assist.gd) : la défaite est comptée face à ce boss ou à ce Cœur, et la mort dans
	# la région ; le monde se montre un peu plus clément au prochain essai.
	Assist.note_death(region_at(player.position), elapsed)
	if fight != null:
		reset = "boss"
		Assist.note_boss_defeat(fight)
	else:
		for h in all_hearts:
			if h.reset_siege():
				reset = "coeur"
				Assist.note_heart_fail(h.flag)
		if etage_greffe != null and etage_greffe.reset_siege():
			reset = "coeur"
	for e in enemies:
		if is_instance_valid(e):
			# Mort tout de suite : un poison ou un saignement ne le tue plus dans cette image (kill,
			# orbes de sève au sol juste après la sève perdue, effets « kill »). Pas un boss : « dead »
			# veut dire vaincu pour sa musique (boss_track.gd) ; son arène voit le combat perdu.
			if not e is BossBase:
				e.dead = true
			e.queue_free()
	enemies.clear()
	for p in projectiles_layer.get_children():
		p.queue_free()
	# L'expérience non dépensée reste au sol ; celle d'une mort précédente, pas reprise, est perdue.
	# Les points et les nœuds de l'arbre ne sont jamais perdus.
	var lost := float(Game.flags.get("seve_perdue", 0.0))
	var dropped := Game.xp
	Game.xp = 0.0
	# Tombé face à la Mère-Ronce : la sève attend devant l'arène, pour la reprendre sans relancer
	# le combat. Ailleurs, là où le joueur est tombé.
	var sap_at: Vector2 = fight.entrance() if reset == "boss" else player.position
	# Souffle : une seconde mort avant d'avoir repris sa sève garde la plus grosse des deux flaques.
	var keep_old: bool = Assist.keeps_sap() and lost > 0.0 and lost >= dropped
	if keep_old:
		# La flaque d'avant reste au sol (c'est elle que l'écran montre), la sève de cette vie est perdue.
		var kept := lost
		lost = dropped
		dropped = kept
	elif dropped > 0.0:
		Game.flags["seve_perdue"] = dropped
		Game.flags["seve_perdue_x"] = sap_at.x
		Game.flags["seve_perdue_y"] = sap_at.y
		# Les étages se superposent autour du même centre : la flaque n'existe qu'à son étage.
		Game.flags["seve_perdue_etage"] = Etages.current()
	else:
		_clear_lost_sap_flags()
	_sync_lost_sap()
	var spot = current_sanctuary()
	player.respawn(respawn_point())
	player.reset_physics_interpolation()
	camera.reset_smoothing()
	if spot != null:
		spot.inside = true   # déjà dans le cercle : pas de second message « tu renaîtras ici »
	Sfx.play("chute")
	# Mort puis renaissance : l'écran tombe dans le noir rougeâtre et remonte, la sève jaillit au sanctuaire.
	screen_fx.fade(Art.c("decor").darkened(0.5), 1.0, 0.0, ScreenFx.FADE_DEATH)
	fx.ring(player.position, 16.0, 150.0, 0.9, Art.ec("seve"), 5.0)
	fx.pickup(player.position, "seve", 10)
	# Où attend la sève montrée par l'écran : là où il est tombé, devant l'arène, ou la flaque d'avant.
	var where := "ancienne" if keep_old else ("arene" if reset == "boss" else "chute")
	hud.show_death({"place": spot.place if spot != null else "de la Graine", # i18n: non (lieu jamais affiché)
		 "dropped": dropped, "lost": lost, "reset": reset, "where": where, "points": Game.points})
	# Les annonces de l'endroit où il est tombé n'ont plus lieu d'être.
	hud.drop_combat_banners()
	request_autosave()


## Le héros tombe pendant un rejeu : tout s'arrête, il revient à la pierre avec toute sa vie.
func _replay_died() -> void:
	var fight = active_arena()
	for e in enemies:
		if is_instance_valid(e):
			# Mort tout de suite : un poison ou un saignement ne le tue plus dans cette image (kill,
			# orbes de sève au sol juste après la sève perdue, effets « kill »). Pas un boss : « dead »
			# veut dire vaincu pour sa musique (boss_track.gd) ; son arène voit le combat perdu.
			if not e is BossBase:
				e.dead = true
			e.queue_free()
	enemies.clear()
	for p in projectiles_layer.get_children():
		p.queue_free()
	var back: Vector2 = fight.replay_from if fight != null else respawn_point()
	if fight != null:
		fight.replay_end(false)
	else:
		Game.replay = false
	player.respawn(back)
	player.reset_physics_interpolation()
	camera.reset_smoothing()
	Sfx.play("chute")
	screen_fx.fade(Art.c("decor").darkened(0.5), 1.0, 0.0, ScreenFx.FADE_DEATH)
	hud.drop_combat_banners()


# --- Sanctuaires et sève perdue ---

## Pose les sanctuaires (la Graine et ceux des régions), écartés des buissons d'épines (la graine
## reste au centre).
func _place_sanctuaries() -> void:
	for site in Sanctuary.sites():
		var s = Sanctuary.new()
		s.main = self
		s.setup(site)
		var pos: Vector2 = Sanctuary.site_position(site)
		if pos != Vector2.ZERO:
			for i in 6:
				pos = flora.push_out(pos, Sanctuary.RADIUS + 10.0)
		s.position = pos
		s.frozen = build_bot != null or benchmark
		add_child(s)
		move_child(s, actors_layer.get_index())
		sanctuaries.append(s)
		if site["id"] == "graine":
			# Masques d'avant : ils s'accrochent aux pierres de la Graine (masques_graine.gd).
			masques_graine = MasquesGraine.new()
			masques_graine.main = self
			masques_graine.sanct = s
			s.add_child(masques_graine)
			# Trouvailles premières : la trace de chaque secret de région (graine_offrandes.gd).
			graine_offrandes = GraineOffrandes.new()
			graine_offrandes.main = self
			graine_offrandes.sanct = s
			s.add_child(graine_offrandes)


## Stèles des gardiens : une par région, au bord de l'îlot de la Graine, du côté de sa région
## (guardian_stele.gd), écartées des buissons.
func _place_steles() -> void:
	for reg in Regions.ids():
		var st = GuardianStele.new()
		st.main = self
		st.region = reg
		st.arena = arenas.get(reg)
		var pos: Vector2 = GuardianStele.spot(reg)
		for i in 6:
			pos = flora.push_out(pos, GuardianStele.HALF_W + 14.0)
		st.position = pos
		st.frozen = build_bot != null or benchmark
		add_child(st)
		move_child(st, actors_layer.get_index())
		steles.append(st)
	descente_racines = DescenteRacines.new()
	descente_racines.main = self
	add_child(descente_racines)
	move_child(descente_racines, actors_layer.get_index())


## Pierres de rejeu : une par arène dont le boss se rejoue (« boss › replay »), à côté du sanctuaire de
## la région le plus proche de l'arène, sur le côté (hors de l'axe qui mène à l'arène).
func _place_replay_stones() -> void:
	for a in arenas.values():
		if a.replay_data().is_empty():
			continue
		var near = null
		for s in sanctuaries:
			if s.region == a.region and (near == null or s.position.distance_to(a.center) < near.position.distance_to(a.center)):
				near = s
		if near == null:
			continue
		# À côté du sanctuaire, du côté qui laisse de la place : la pierre de l'Épine tombait dans la
		# clairière du Nid de l'aîné (s'y tenir pour rejouer réveillait le Nid, qui pondait pendant le rejeu).
		var side: Vector2 = (a.center - near.position).normalized().rotated(PI / 2.0)
		var pos := _replay_stone_spot(near.position, side)
		var other := _replay_stone_spot(near.position, -side)
		if _replay_stone_room(pos, a.region) < 0.0 and _replay_stone_room(other, a.region) > _replay_stone_room(pos, a.region):
			pos = other
		var st = ReplayStone.new()
		st.main = self
		st.arena = a
		st.position = pos
		st.frozen = build_bot != null or benchmark
		add_child(st)
		move_child(st, actors_layer.get_index())
		replay_stones.append(st)


func _replay_stone_spot(from: Vector2, side: Vector2) -> Vector2:
	var pos: Vector2 = from + side * (Sanctuary.RADIUS + ReplayStone.RADIUS + 60.0)
	for i in 6:
		pos = flora.push_out(pos, ReplayStone.RADIUS + 10.0)
	return pos


## Place libre autour d'une pierre de rejeu (px), négative quand elle empiète sur une trouvaille (sa
## clairière, sa zone ou ses racines) ou sur un autel de la région. Les lieux sont lus dans les données :
## les pierres sont posées avant eux.
static func _replay_stone_room(pos: Vector2, reg: String) -> float:
	var room := INF
	for e in Regions.def(reg).get("curiosites", []):
		if not e is Dictionary:
			continue
		var r := maxf(float(e.get("rayon", 70.0)), maxf(float(e.get("clairiere", 0.0)), float(e.get("racines", 0.0))))
		room = minf(room, pos.distance_to(Curiosite.surface_position(e, reg)) - r - ReplayStone.RADIUS)
	for kind in ["altars", "secrets"]:
		for e in Regions.def(reg).get(kind, []):
			var spot: Dictionary = e.duplicate()
			spot["region"] = reg
			room = minf(room, pos.distance_to(Altar.position_of(spot)) - 70.0 - ReplayStone.RADIUS)
	return room


## Sanctuaire d'identifiant donné, ou null.
func sanctuary(id: String):
	for s in sanctuaries:
		if s.id == id:
			return s
	return null


## Sanctuaire où le joueur renaîtra : le dernier ravivé ou visité (Game.flags["renaissance"]),
## la Graine par défaut.
func current_sanctuary():
	var s = sanctuary(str(Game.flags.get("renaissance", "graine")))
	if s == null or not s.is_lit():
		s = sanctuary("graine")
	return s


## Point de renaissance : centre du sanctuaire courant (la graine sans sanctuaire).
func respawn_point() -> Vector2:
	# Dans un étage, on renaît au pied de son puits (le gardien se rendort, etage_arene.gd).
	if in_etage():
		return etage_map.landing()
	var s = current_sanctuary()
	return s.position if s != null else Vector2.ZERO


func _clear_lost_sap_flags() -> void:
	for k in ["seve_perdue", "seve_perdue_x", "seve_perdue_y", "seve_perdue_etage"]:
		Game.flags.erase(k)


## Fait correspondre le nœud de la sève perdue aux drapeaux (partie chargée, nouvelle partie, mort).
func _sync_lost_sap() -> void:
	var amount := float(Game.flags.get("seve_perdue", 0.0))
	# Tombée à un autre étage (ou en surface) : elle attend là-bas, rien ne se montre ici.
	if int(Game.flags.get("seve_perdue_etage", Etages.current())) != Etages.current():
		amount = 0.0
	var pos := Vector2(float(Game.flags.get("seve_perdue_x", 0.0)), float(Game.flags.get("seve_perdue_y", 0.0)))
	if lost_sap != null and (not is_instance_valid(lost_sap) or amount <= 0.0 or lost_sap.position != pos or lost_sap.amount != amount):
		if is_instance_valid(lost_sap):
			lost_sap.queue_free()
		lost_sap = null
	if amount > 0.0 and lost_sap == null:
		lost_sap = LostSap.new()
		lost_sap.main = self
		lost_sap.position = pos
		lost_sap.amount = amount
		orbs_layer.add_child(lost_sap)


## Le joueur a touché sa sève perdue : il reprend toute son expérience.
func recover_sap() -> void:
	if lost_sap == null or not is_instance_valid(lost_sap):
		return
	var amount: float = lost_sap.amount
	var at: Vector2 = lost_sap.position
	_clear_lost_sap_flags()
	_sync_lost_sap()
	Game.add_xp(amount)
	Sfx.play("seve", at)
	# La sève revient à lui : onde, gerbe qui file vers le joueur et éclat doré sur les bords.
	fx.ring(at, 10.0, 120.0, 0.6, Color("e8d36b"), 5.0)
	fx.ring(at, 4.0, 60.0, 0.35, Art.c("danger_eclair"), 3.0)
	fx.pickup(at, "seve", 16, player.position)
	# Une gerbe de gouttes rejoint l'anneau du niveau, qui retrouve sa part en pointillés.
	if hud != null:
		for i in 8:
			hud.sap_drop(at + Vector2.from_angle(TAU * i / 8.0) * 22.0)
	screen_fx.glow(Art.c("or"), 0.25, 0.8)
	request_autosave()


func _on_node_allocated(node: Dictionary) -> void:
	if node["id"] == 0:
		return
	var world_pos: Vector2 = node["pos"] * TREE_TO_WORLD
	var radius := 200.0
	if node["type"] == "notable":
		radius = 280.0
	elif node["type"] == "keystone":
		radius = 380.0
	revive(world_pos, radius, Game.tree.node_color(node))


## Vague de vie : l'herbe avance depuis le point ravivé (ground.WAVE_TIME secondes),
## les arbres et ronces reverdissent et les fleurs éclosent au passage du front.
func revive(world_pos: Vector2, radius: float, tint: Color, strength := 0.9) -> void:
	ground.paint_wave(world_pos, radius, strength)
	flora.spawn_patch(world_pos, radius * 0.8, int(radius / 18.0), tint, ground.WAVE_TIME, radius)


func _on_level_up(lvl: int) -> void:
	# Spirale de sève et couronne de feuilles (world_fx.gd), à la place de l'anneau doré d'avant.
	world_fx.level_up()
	fx.pickup(player.position, "seve", 12)
	# Plus d'annonce : la touche de l'Arbre de vie pulse dans le HUD (glyphe, hud.gd) tant qu'un point attend.
	request_autosave()
	player.heal(Game.stats["max_hp"] * 0.25, true)


# --- Mode de test automatique ---

## Commandes du robot : tourne autour de la graine en visant le Flétri le plus proche.
func bot_input(p) -> Dictionary:
	if etage_larve != null and etage_larve.bot_drive:
		return etage_larve.bot_input(p)
	if zone_bot != null:
		return zone_bot.input(self, p)
	if autotest_boss:
		return arena.bot_input(p)
	if benchmark and bench_scene == "coeur":
		return _bench_coeur_input(p)
	var target: Vector2 = p.position + Vector2.RIGHT * 100.0
	var best := INF
	for e in enemies:
		if is_instance_valid(e) and not e.dead:
			var d: float = e.position.distance_squared_to(p.position)
			if d < best:
				best = d
				target = e.position
	if build_bot != null and build_bot.run:
		return build_bot.run_input(self, p, target, best)
	if build_bot != null:
		var styled: Dictionary = build_bot.steer(p, target, best, Game.stats["max_hp"])
		if not styled.is_empty():
			return styled
	var orbit := bench_origin + Vector2.from_angle(elapsed * 0.35) * minf(bench_orbit, 200.0 + elapsed * 20.0)
	var mv: Vector2 = orbit - p.position
	mv = mv.normalized() if mv.length() > 40.0 else Vector2.ZERO
	return {"move": mv, "aim": target, "dash": best < 50.0 * 50.0}


func _autotest_step(delta: float) -> void:
	if zone_bot != null:
		zone_bot.step(self, delta)
		return
	if autotest_boss:
		if benchmark:
			if arena.state == "vaincue" and bench_clock > BENCH_WARMUP + 1.0:
				_finish_benchmark()
		else:
			arena.autotest_step(delta)
		return
	autotest_time += delta
	if build_bot != null and build_bot.run:
		# Partie complète : expérience réelle depuis le niveau 1 (voir build_bot.run_step).
		if build_bot.run_step(self, delta) and not autotest_done:
			autotest_done = true
			get_tree().quit()
		return
	if build_bot != null:
		# Niveau figé : tous les builds se mesurent avec les mêmes points et la même difficulté.
		Game.xp = 0.0
		build_bot.spend(Game)
		if autotest_time >= build_bot.duration and not autotest_done:
			autotest_done = true
			print(build_bot.report(Game, autotest_time, deaths))
			get_tree().quit()
		return
	Game.add_xp(delta * 6.0)
	while Game.points > 0:
		var options: Array = []
		for n in Game.tree.nodes:
			if Game.can_allocate(n["id"]):
				options.append(n)
		if options.is_empty():
			break
		options.sort_custom(func(a, b): return a["type"] == "keystone" and b["type"] != "keystone")
		var pick: Dictionary = options[0] if options[0]["type"] == "keystone" else options[rng.randi() % options.size()]
		Game.allocate(pick["id"])
	if autotest_shots.size() > 0 and autotest_time >= autotest_shots[0]:
		_capture("play_%02d" % int(autotest_shots.pop_front()))
	if autotest_time >= 60.0 and not autotest_done:
		autotest_done = true
		_finish_autotest()


func _capture(shot_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://autotest/%s.png" % shot_name)
	print("AUTOTEST capture %s  niveau=%d  noeuds=%d  ennemis=%d  monde=%.1f%%  vie=%d  fps=%d" % [shot_name, Game.level, Game.allocated.size(), enemies.size(), minf(100.0, ground.ratio() / 0.67 * 100.0), int(player.hp), Engine.get_frames_per_second()])


func _finish_autotest() -> void:
	pause_menu.open()
	await get_tree().create_timer(0.4).timeout
	await _capture("pause")
	pause_menu.close()
	tree_ui.toggle()
	await get_tree().create_timer(0.5).timeout
	await _capture("tree")
	print("AUTOTEST fini : tués=%d" % Game.kills)
	# Aucun son en cours à la fermeture : un flux encore lu (AudioStreamPlayback) reste sinon compté
	# comme « fuite à la sortie » une fois sur trois ou quatre.
	_stop_all_audio(get_tree().root)
	await get_tree().create_timer(0.6, true, false, true).timeout   # le fil audio libère les lectures arrêtées
	get_tree().quit()


## Arrête tous les lecteurs audio de l'arbre (fin du robot, avant de quitter).
func _stop_all_audio(node: Node) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D:
		node.stop()
	for c in node.get_children():
		_stop_all_audio(c)


# --- Banc de performance ---

## Appelé à chaque image : mesure le temps écoulé depuis l'image précédente. À chaque pas de jeu,
## _physics_process garde 120 Flétris en jeu et rend le joueur invulnérable (pas de mort qui viderait l'écran).
func _benchmark_frame(delta: float) -> void:
	var now := Time.get_ticks_usec()
	if not bench_prepared():
		_bench_prep_frames += 1
		bench_last_usec = now
		return
	bench_clock += delta
	if bench_clock > BENCH_WARMUP and bench_frames.is_empty():
		Prof.reset()
		_bench_phys0 = Engine.get_physics_frames()
		_bench_tiles = [ground.tiles_built, ground.tiles_redrawn]
		Ground.GroundLayers.reset_stats()
		if bench_latence != null:
			bench_latence.actif = true
	if bench_clock > BENCH_WARMUP and bench_last_usec > 0:
		var ms := (now - bench_last_usec) / 1000.0
		bench_frames.append(ms)
		if ms > HITCH_MS and bench_scene in ["zones", "coeur"]:
			bench_hitches.append([bench_clock - BENCH_WARMUP, ms, Regions.region_at(player.position), Prof.frame_top(6)])
		bench_cpu["process"] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		bench_cpu["physics"] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		bench_cpu["samples"] += 1
	bench_last_usec = now
	Prof.frame_reset()
	if bench_clock >= BENCH_WARMUP + bench_time:
		_finish_benchmark()


## Une ligne du résultat du banc : affichée, et gardée pour « --bench-out=<fichier> » (export sans console,
## sous Windows : tools/banc-vraie-machine.bat).
var _bench_lines: PackedStringArray = []
## Pas de jeu au début de la mesure (« pas de jeu par image » : au-delà de 16,7 ms par image, Godot en
## joue plusieurs par image).
var _bench_phys0 := 0
var bench_out := ""


func _bp(line: String) -> void:
	print(line)
	_bench_lines.append(line)


func _bench_write() -> void:
	if bench_out == "":
		return
	var f := FileAccess.open(bench_out, FileAccess.READ_WRITE if FileAccess.file_exists(bench_out) else FileAccess.WRITE)
	if f == null:
		push_warning("--bench-out : impossible d'écrire %s" % bench_out)
		return
	f.seek_end()
	f.store_string("== %s %s (%s, %s)\n" % [" ".join(OS.get_cmdline_user_args()), Time.get_datetime_string_from_system(), OS.get_name(), RenderingServer.get_video_adapter_name()])
	for line in _bench_lines:
		f.store_string(line + "\n")
	f.close()


func _finish_benchmark() -> void:
	benchmark = false
	_bench_lines.clear()
	var sorted := bench_frames.duplicate()
	sorted.sort()
	var n := sorted.size()
	var total := 0.0
	for v in sorted:
		total += v
	var avg := total / maxf(1.0, n)
	var p99: float = sorted[mini(n - 1, int(n * 0.99))] if n > 0 else 0.0
	var worst: float = sorted[n - 1] if n > 0 else 0.0
	var k: float = maxf(1.0, bench_cpu["samples"])
	match bench_scene:
		"coeur":
			_bp("BENCHMARK vague du Cœur, %.0f s, %d images (siège : %s)" % [bench_clock - BENCH_WARMUP, n, heart.state])
		"zones":
			_bp("BENCHMARK tour des régions, %.0f s, %d images, %d à-coups de plus de %.0f ms" % [bench_clock - BENCH_WARMUP, n, bench_hitches.size(), HITCH_MS])
		"boss":
			_bp("BENCHMARK combat du boss, %.0f s, %d images (arène : %s)" % [bench_clock - BENCH_WARMUP, n, arena.state])
		var sc when sc.begins_with("etage"):
			_bp("BENCHMARK étage %d (%s), %.0f s, %d images, %d Flétris, décor : %d carreaux (%.1f Mo), %d éléments" % [etage_map.built, str(Etages.value("loi", "")), bench_clock - BENCH_WARMUP, n, enemies.size(), etage_map.decor.tiles.size(), etage_map.decor.tile_bytes / 1048576.0, etage_map.decor.decor.size()])
		_:
			_bp("BENCHMARK %d Flétris, %.0f s, %d images" % [BENCH_ENEMIES, bench_time, n])
	_bp("BENCHMARK temps par image : moyen %.2f ms (%.1f images/s), 99e centile %.2f ms, pire %.2f ms" % [avg, 1000.0 / maxf(avg, 0.001), p99, worst])
	_bp("BENCHMARK scripts par image : _process %.2f ms, _physics_process %.2f ms" % [bench_cpu["process"] / k, bench_cpu["physics"] / k])
	_bp("BENCHMARK pas de jeu par image : %.2f (carte : %s)" % [(Engine.get_physics_frames() - _bench_phys0) / maxf(1.0, n), RenderingServer.get_video_adapter_name()])
	var sn: float = maxf(1.0, bench_seg["n"])
	_bp("BENCHMARK découpage par image : scripts et dessins %.2f ms, rendu %.2f ms" % [bench_seg["script"] / 1000.0 / sn, bench_seg["render"] / 1000.0 / sn])
	if bench_latence != null:
		bench_latence.actif = false
		_bp(bench_latence.rapport())
	_bp("BENCHMARK rendu de la dernière image : %d appels de rendu, %d objets" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
	for line in Prof.report(n):
		_bp(line)
	for line in Prof.spike_report():
		_bp(line)
	for h in bench_hitches:
		_bp("A-COUP %6.2f s %7.1f ms %-8s %s" % [h[0], h[1], h[2], h[3]])
	var sil = Enemy.Silhouettes
	_bp("BENCHMARK silhouettes : %d dessins en cache, %d calculées pour le cache (%d maillages gardés), %d calculées en action" % [sil.hits, sil.misses, sil._meshes.size() + sil._old.size(), sil.live])
	var secs := maxf(0.001, bench_clock - BENCH_WARMUP)
	_bp("BENCHMARK sol : %d carrés construits (%.1f/s), %d refaits (%.1f/s), carré de %d px" % [ground.tiles_built - _bench_tiles[0], (ground.tiles_built - _bench_tiles[0]) / secs, ground.tiles_redrawn - _bench_tiles[1], (ground.tiles_redrawn - _bench_tiles[1]) / secs, ground.tile_px])
	if ground.layered:
		var gs := Ground.GroundLayers.stats()
		_bp("BENCHMARK sol en couches : %d calques dessinés, %.2f ms chacun, %d sommets chacun" % [gs["draws"], gs["usec"] / 1000.0 / maxf(1.0, gs["draws"]), gs["verts"] / maxi(1, gs["draws"])])
	_bp("BENCHMARK décor : %d éléments, %d à l'écran du départ, cuit %s (%d dessins cuits, %d en direct), atlas %.1f Mo (%d régions), cuisson %.0f ms (%d images, cache %d)" % [flora.trees.size(), DecorCompose.count_in_screen(flora, bench_origin), "oui" if DecorBake.enabled else "non", DecorBake.drawn, DecorBake.fallback, DecorBake.total_bytes() / 1048576.0, DecorBake.atlases.size(), DecorBake.bake_usec / 1000.0, DecorBake.jobs_baked, DecorBake.cache_hits])
	_bp("BENCHMARK partie : niveau %d, tués %d, fleurs %d" % [Game.level, Game.kills, flora.flowers.size()])
	var kinds := {}
	for e in enemies:
		# Les boss sont aussi dans la liste, sans sorte.
		var kid = e.get("kind_id") if is_instance_valid(e) else null
		if kid != null:
			kinds[kid] = kinds.get(kid, 0) + 1
	_bp("BENCHMARK sortes à l'écran : %s" % str(kinds))
	# Empreinte de l'état du jeu (graine fixe, --fixed-fps) : le rendu, cuit ou non, ne la change pas
	# (tools/sprites-determinisme.sh compare « --no-sprites » et le rendu cuit).
	var dig := [Game.kills, Game.level, player.position.snapped(Vector2(0.01, 0.01)), snappedf(player.hp, 0.01)]
	for e in enemies:
		if is_instance_valid(e):
			dig.append([str(e.get("kind_id")), e.position.snapped(Vector2(0.01, 0.01)), snappedf(float(e.get("hp")), 0.01)])
	_bp("BENCHMARK empreinte du jeu : %08x (%d ennemis, %d tués)" % [hash(dig) & 0xffffffff, enemies.size(), Game.kills])
	if bench_shot != "":
		get_viewport().get_texture().get_image().save_png(bench_shot)
	var spr = Enemy.Sprites
	if spr.enabled:
		_bp("BENCHMARK sprites ×%.0f : %d atlas, %.1f Mo, cuisson %.0f ms (calcul %.0f ms), %d du cache, %d images de l'atlas, %d dessins directs" % [spr.scale, spr.atlases.size(), spr.total_bytes() / 1048576.0, spr.bake_usec / 1000.0, spr.build_usec / 1000.0, spr.cache_hits, spr.drawn, spr.fallback])
	_bench_write()
	get_tree().quit()


## Rendu direct à l'écran : le jeu est dessiné droit dans la fenêtre, sans passer par la texture
## du viewport puis une recopie plein écran. Mêmes pixels (tests/direct_screen_test.gd), mais
## l'image n'est plus lisible par get_texture(). Gain mesuré : 5 à 15 ms par image en rendu
## logiciel selon la résolution (docs/performances.md). Actif seulement dans le banc, ou en jeu avec
## l'option --rendu-direct : sur certaines machines (Windows, jeu intégré à l'éditeur de Godot 4.4+),
## la fenêtre ne montrait plus rien de neuf et restait figée sur l'écran titre.
func _set_direct_to_screen(on: bool) -> void:
	RenderingServer.viewport_set_render_direct_to_screen(get_viewport().get_viewport_rid(), on)



## Banc d'un étage (« --bench-scene=etage1 », 2, 3 ; jalon 15) : le héros fait le tour de l'anneau des
## chambres à vitesse constante (chambres et couloirs), BENCH_ETAGE_ENEMIES Flétris autour de lui (ceux de
## la surface en attendant les ennemis d'étage), sous la loi de l'étage.
const BENCH_ETAGE_ENEMIES := 30
const BENCH_ETAGE_SPEED := 220.0


func _bench_etage_step() -> void:
	var c: Vector2 = etage_map.ORIGIN
	var ring := float((Etages.value("carte", {}) as Dictionary).get("rayon_anneau", 1150.0))
	var a := bench_clock * BENCH_ETAGE_SPEED / maxf(ring, 1.0) - PI * 0.5
	player.position = etage_map.keep_inside(c + Vector2.from_angle(a) * ring, player.radius)
	var kinds := [0, 1, 3, 9]
	var i := 0
	while enemies.size() < BENCH_ETAGE_ENEMIES and i < 8:
		i += 1
		var q: Vector2 = etage_map.keep_inside(player.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(260.0, 520.0), 20.0)
		spawn_enemy_at(q, kinds[rng.randi() % kinds.size()])


## Bancs du boss et du Cœur : vrai quand les cuissons de l'approche sont finies (voir BENCH_PREP_MAX). Les
## autres bancs commencent tout de suite.
## Le Cœur : la préparation du monde du jeu (world_preload.gd : Flétris de la région, décor, fonds du bord),
## puis les bandes du bord et le décor en vue. En jeu, l'écran de chargement et la marche jusqu'au Cœur
## les cuisent ; le banc, qui pose le héros au Cœur dès la première image, mesurait ces cuissons (les 8
## premières secondes) et les Flétris cuits à froid au lieu du siège.
func bench_prepared() -> bool:
	if _bench_prep_done or (bench_scene != "boss" and bench_scene != "coeur" and not bench_scene.begins_with("etage") and resume_from == ""):
		return true
	# La finale (finale_arena.gd) lance son combat tout de suite : le banc ne l'attend pas.
	var busy := false
	if bench_scene.begins_with("etage"):
		# Étage : les carreaux du décor autour du héros et les atlas des régions des chambres.
		busy = etage_map == null or etage_map.built <= 0 or not etage_map.decor.all_baked() or DecorBake.pending()
		_bench_calm = 0 if busy else _bench_calm + 1
		busy = _bench_calm < BENCH_PREP_CALM
	if bench_scene == "coeur" or (bench_scene == "" and resume_from != ""):
		# Le bord prépare une tuile par image : il est prêt quand rien n'a été mis en cuisson depuis
		# BENCH_PREP_CALM images.
		var f := Engine.get_process_frames()
		if f != _bench_calm_frame:
			_bench_calm_frame = f
			busy = (world_preload != null and not world_preload.done) or (world_edge != null and world_edge.pending() > 0) or DecorBake.pending()
			_bench_calm = 0 if busy else _bench_calm + 1
		busy = _bench_calm < BENCH_PREP_CALM
	elif bench_scene.begins_with("etage"):
		pass
	elif arena != null and arena.has_method("bake_pending"):
		busy = arena.bake_pending() or (world_edge != null and world_edge.pending() > 0) or DecorBake.pending()
	if not busy or _bench_prep_frames >= BENCH_PREP_MAX:
		_bench_prep_done = true
		print("BENCHMARK préparation du %s : %d images (cuissons de l'approche)" % ["combat" if bench_scene == "boss" else "siège" if bench_scene == "coeur" else "banc", _bench_prep_frames])
	return _bench_prep_done


## Options du banc et découpage de chaque image (voir bench_seg).
func _benchmark_setup() -> void:
	Prof.on = "--profile" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bench-scene="):
			bench_scene = a.substr(14)
			# Durées par défaut : le siège dure 30 s, puis la purification ; le boss, 60 s de combat.
			bench_time = 36.0 if bench_scene == "coeur" else 60.0
			autotest_boss = bench_scene == "boss"
			if bench_scene.begins_with("etage"):
				Etages.forced = clampi(int(bench_scene.substr(5)), 1, Etages.LAST)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bench-time="):
			bench_time = maxf(1.0, float(a.substr(13)))
		elif a.begins_with("--bench-kinds="):
			bench_kinds = a.substr(14).split(",")
		elif a.begins_with("--bench-shot="):
			bench_shot = a.substr(13)
		elif a == "--bench-at=ronce":
			bench_origin = DecorCompose.test_center()
			bench_orbit = 380.0
		elif a.begins_with("--bench-orbit="):
			bench_orbit = float(a.substr(14))
		elif a.begins_with("--bench-run="):
			bench_run = maxf(0.0, float(a.substr(12)))
		elif a.begins_with("--bench-out="):
			bench_out = a.substr(12)
		elif a == "--bench-latence":
			bench_latence = LatenceSonde.new()
			add_child(bench_latence)
		elif a.begins_with("--bench-save="):
			# Fin de partie chargée : le build, les greffes et le monde d'une sauvegarde (le héros joue
			# avec ses sorts et ses attaques cumulées face aux 120 Flétris).
			resume_from = a.substr(13)
	get_tree().process_frame.connect(func(): _seg_start = Time.get_ticks_usec())
	RenderingServer.frame_pre_draw.connect(func(): _seg_pre = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func():
		if bench_clock > BENCH_WARMUP and _seg_start > 0 and _seg_pre >= _seg_start:
			bench_seg["script"] += _seg_pre - _seg_start
			bench_seg["render"] += Time.get_ticks_usec() - _seg_pre
			bench_seg["n"] += 1)


## « --hide=sol,ennemis » : cache ces calques pendant le banc (la différence de temps dit leur coût).
func _benchmark_hide(layers: Dictionary) -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--hide="):
			continue
		for key in a.substr(7).split(","):
			if layers.has(key):
				layers[key].visible = false
			else:
				push_warning("--hide : calque inconnu « %s » (%s)" % [key, ", ".join(layers.keys())])


## Banc « zones » : le héros fait le tour des six régions à la vitesse de la marche (ou à
## « --bench-run=V » px/s), sur un cercle de rayon bench_orbit autour de la graine (1300 par défaut) :
## il franchit chaque frontière, comme un joueur qui change de zone. Les Flétris naissent comme en jeu.
func _bench_zones_pos() -> Vector2:
	var r := bench_orbit if bench_orbit != 900.0 else 1300.0
	var v := bench_run if bench_run > 0.0 else 220.0
	return Vector2.from_angle(-PI / 2.0 + maxf(0.0, bench_clock) * v / r) * r


## Banc « coeur » : le build du robot du boss, le héros posé au bord de la zone du Cœur.
func _bench_coeur_begin() -> void:
	while Game.level < 12:
		Game.add_xp(Game.xp_to_next())
	while Game.points > 0:
		var options: Array = []
		for n in Game.tree.nodes:
			if n["branch"] == 0 and n["border"] < 0 and Game.can_allocate(n["id"]):
				options.append(n)
		if options.is_empty():
			break
		options.sort_custom(func(a, b):
			if (a["type"] == "keystone") != (b["type"] == "keystone"):
				return a["type"] == "keystone"
			return a["ring"] < b["ring"] if a["ring"] != b["ring"] else a["id"] < b["id"])
		Game.allocate(options[0]["id"])
	player.hp = Game.stats["max_hp"]
	player.position = heart.center + Vector2(0, heart.zone * 0.6)


## Banc « coeur » : le robot reste dans la zone et vise le Flétri le plus proche.
func _bench_coeur_input(p) -> Dictionary:
	var target: Vector2 = p.position + Vector2.RIGHT * 100.0
	var best := INF
	for e in enemies:
		if is_instance_valid(e) and not e.dead:
			var d: float = e.position.distance_squared_to(p.position)
			if d < best:
				best = d
				target = e.position
	var spot: Vector2 = heart.center + Vector2.from_angle(elapsed * 0.5) * heart.zone * 0.6
	var mv: Vector2 = spot - p.position
	mv = mv.normalized() if mv.length() > 30.0 else Vector2.ZERO
	return {"move": mv, "aim": target, "dash": false}

## Carte des étages de la descente et puits (jalon 15 « Le puits », main.etage_map) : la carte compacte
## de l'étage en cours (six chambres en anneau autour du puits central, reliées par des couloirs),
## décrite dans data/etages.json › carte et chambres, posée hors du carré du monde (ORIGIN) comme le
## creux de la finale ; le puits de la surface, au pied de la graine, qui s'ouvre quand la Flétrissure
## vaincue s'enfonce ; les passages de l'un à l'autre, sans écran ni menu.
##
## - Surface : la finale gagnée (drapeau finale_vaincue), le héros remonte (finale_arena.bring_up), la
##   brèche s'élargit en puits (drapeau Etages.WELL_OPEN). Se tenir HOLD secondes dans le puits descend
##   à Etages.well_target() (le plus profond ouvert).
## - Étage : on arrive au pied du puits de lumière (landing) ; se tenir dans la lumière (le centre)
##   remonte à la surface (arrêté, STILL) ; quand l'étage est fait (Etages.done), une faille s'ouvre au nord du puits :
##   s'y tenir descend à l'étage suivant (le fond après l'étage 3).
## - Le fond : fait (Etages.done(FOND)), il pose Etages.FOND_WON ; la fin de l'aventure s'y joue
##   (quest_ui.gd › world_ending.gd), le fruit du cycle suivant y pousse (cycle_fruit.gd).
##
## Géométrie : des disques (puits, chambres) et des couloirs (segments épais) ; keep_inside y tient les
## acteurs. Le dessin est direct (quelques formes : rien à cuire) ; la vague 1 y posera le décor des
## chambres (decor_<sorte>.gd de leur région, palette de l'étage) et les lois.
extends Node2D

const Regions = preload("res://scripts/regions.gd")
const FinaleArena = preload("res://scripts/finale_arena.gd")
const EtageArene = preload("res://scripts/etage_arene.gd")
const EtageDecor = preload("res://scripts/etage_decor.gd")
const EtageRemontee = preload("res://scripts/etage_remontee.gd")

## Centre des étages : hors du monde, au nord (le creux de la finale est au sud), assez loin pour que
## l'écran le plus large ne voie jamais le bord du monde.
const ORIGIN := Vector2(0.0, -(Regions.WORLD_HALF + 6000.0))
## Puits de la surface : à la place de la brèche de la finale, au pied de la graine.
const WELL := FinaleArena.DESCENT
const WELL_RADIUS := 64.0
## Lumière du puits (au centre de l'étage, remonte) et faille (au nord, descend) : rayons de contact.
const SHAFT_RADIUS := 70.0
const RIFT_RADIUS := 60.0
const RIFT_OFFSET := Vector2(0.0, -150.0)
## Arrivée : au sud de la lumière.
const LANDING_OFFSET := Vector2(0.0, 130.0)
## Secondes à se tenir dans le puits, la lumière ou la faille.
const HOLD := 1.0
## La lumière ne remonte que le héros arrêté (player.gd › walk, vitesse lissée rapportée à sa vitesse de
## marche, sous ce seuil) : la traverser lentement (ralenti dans l'eau, poussé par un Flétri) ne compte pas.
const STILL := 0.2
## Le fond est fait (V4 : la racine de la Flétrissure vaincue ; d'office tant qu'elle n'est pas décrite) :
## la vraie fin est due (Etages.FOND_WON).
func _check_fond() -> void:
	if Etages.current() >= Etages.FOND and Etages.done(Etages.FOND) and not bool(Game.flags.get(Etages.FOND_WON, false)):
		Game.flags[Etages.FOND_WON] = true
		SteamBridge.unlock(SteamBridge.DESCENTE_ACHIEVEMENT)
		main.request_autosave()


## Ouverture du puits à la surface : délai après la remontée, durée de l'ouverture (s).
const OPEN_DELAY := 1.2
const OPEN_TIME := 2.6
## Passage d'un lieu à l'autre : chute ou montée à l'encre (s).
const PASS_TIME := 0.9

var main
## Étage dont la carte est montée (0 : aucune).
var built := 0
## Formes marchables : disques {id, region, pos, r, kind ("puits" | "chambre")} et couloirs {a, b, w}.
var rooms: Array = []
var corridors: Array = []
## Arènes des gardiens de l'étage monté (etage_arene.gd, une par id de gardiens_cfg).
var arenas: Array = []
## Rayon (depuis ORIGIN) qui contient toute la carte, marge comprise.
var extent := 0.0
var palette := "gris"

## Contact en cours (0 → HOLD) et lieu tenu ("puits", "lumiere", "faille", "").
var hold := 0.0
var holding := ""
## Le héros a quitté le point d'arrivée : y revenir compte (pas de remontée en arrivant).
var armed := false
## Ouverture du puits de surface : -1 avant, puis temps écoulé ; open_k : 0 fermé → 1 ouvert.
var open_t := -1.0
var open_k := 0.0
var _wait := 0.0
var t := 0.0
## Décor commun des chambres (etage_decor.gd, tâche N) et ce qui se dessine au-dessus de lui (lumière du
## puits, faille, cercle du contact).
var decor
var _top: Node2D
## Loi « nuit » de l'étage (etage_nuit.gd), quand elle s'applique.
var nuit: Nuit


func _ready() -> void:
	z_index = 0
	if bool(Game.flags.get(Etages.WELL_OPEN, false)):
		open_k = 1.0
	if main != null and main.get("ground") != null:
		main.ground.covers.append(self)
	decor = EtageDecor.new()
	decor.map = self
	add_child(decor)
	_top = Top.new()
	_top.map = self
	add_child(_top)


## Après le chargement d'une partie (save_game.gd) ou au lancement : monte la carte de l'étage en
## cours et pose le héros au pied du puits. « -- --etage=N » impose l'étage (une seule fois).
func resume() -> void:
	if Etages.forced >= 0:
		var n := Etages.forced
		Etages.forced = -1
		if n > 0:
			Game.flags[Etages.WELL_OPEN] = true
			open_k = 1.0
		Game.etage_max = maxi(Game.etage_max, n)
		Etages.set_current(n)
	if bool(Game.flags.get(Etages.WELL_OPEN, false)):
		open_k = 1.0
	if Etages.current() > 0:
		build(Etages.current())
		_place_player(landing())
	else:
		built = 0
		Murs.detach()
		if decor != null:
			decor.clear()
		_set_law("")
		_mount_law(0)
		_free_arenas()
	queue_redraw()


# --- Géométrie ---

## Monte la carte de l'étage n (data/etages.json › carte, chambres).
func build(n: int) -> void:
	built = n
	rooms = []
	corridors = []
	palette = str(Etages.value("palette", "gris", n))
	var c: Dictionary = Etages.value("carte", {}, n)
	var ring := float(c.get("rayon_anneau", 1150.0))
	var room_r := float(c.get("rayon_chambre", 340.0))
	var well_r := float(c.get("rayon_puits", 280.0))
	var width := float(c.get("largeur_couloir", 190.0))
	rooms.append({"id": "puits", "region": "", "pos": ORIGIN, "r": well_r, "kind": "puits"})
	var list: Array = Etages.value("chambres", [], n) if ring > 0.0 else []
	for i in list.size():
		var ch: Dictionary = list[i] if list[i] is Dictionary else {"id": str(list[i])}
		var reg := str(ch.get("region", ""))
		var a := TAU * i / maxf(1.0, list.size()) - PI * 0.5
		if ch.has("angle"):
			a = deg_to_rad(float(ch["angle"]))
		elif reg != "" and Regions.ids().has(reg):
			a = Regions.angle_of(reg)
		var d := float(ch.get("distance", ring))
		rooms.append({"id": str(ch.get("id", reg)), "region": reg, "pos": ORIGIN + Vector2.from_angle(a) * d,
			"r": float(ch.get("rayon", room_r)), "kind": "chambre"})
	var links := str(c.get("couloirs", "anneau+rayons"))
	var chambers := rooms.slice(1)
	if links.contains("rayons"):
		for ch in chambers:
			corridors.append({"a": ORIGIN, "b": ch["pos"], "w": width})
	if links.contains("anneau") and chambers.size() > 1:
		# L'anneau relie chaque chambre à sa voisine d'angle.
		var sorted := chambers.duplicate()
		sorted.sort_custom(func(x, y): return (x["pos"] - ORIGIN).angle() < (y["pos"] - ORIGIN).angle())
		for i in sorted.size():
			var nb = sorted[(i + 1) % sorted.size()]
			if sorted.size() > 2 or i == 0:
				corridors.append({"a": sorted[i]["pos"], "b": nb["pos"], "w": width})
	extent = 0.0
	for r in rooms:
		extent = maxf(extent, (r["pos"] - ORIGIN).length() + r["r"])
	extent += 200.0
	# Loi de l'étage II (murs en mesure) : portes de racines dans les couloirs (etage_murs.gd) ; avant le
	# décor commun, dont la cuisson appelle extra_paint.
	Murs.attach(self, n)
	# La marée aussi, pour la même raison (le lit de la nappe est cuit dans les carreaux).
	_mount_law(n)
	if decor != null:
		decor.build(n)
	_set_law(str(Etages.value("loi", "", n)))
	_build_arenas(n)
	_build_curiosites(n)
	queue_redraw()


## Trouvailles de l'étage n (etages.json › curiosites, curiosite.gd) ; celles de l'étage d'avant partent.
var curiosites: Array = []
## Masques d'avant de l'étage (masque_avant.gd).
var masques: Array = []


func _build_curiosites(n: int) -> void:
	for c in curiosites + masques:
		if is_instance_valid(c):
			c.queue_free()
	curiosites = []
	masques = []
	if main == null:
		return
	curiosites = Curiosite.spawn_etage(main, self, n, self)
	# Masques d'avant de l'étage (masques.gd).
	masques = Masques.spawn_etage(main, self, n, self)


## Lois d'étage : « nuit » (humus) a son nœud ; les autres lois (G, T) se branchent ici.
func _set_law(loi: String) -> void:
	if loi == "nuit":
		if nuit == null:
			nuit = Nuit.new()
			nuit.main = main
			main.add_child(nuit)
	elif nuit != null:
		nuit.queue_free()
		nuit = null


## Crochet du décor commun (etage_decor._paint_over), pendant la cuisson de chaque carreau : les détails
## propres à la loi de l'étage (galeries : etage_galeries.paint_extra).
func extra_paint(ci: CanvasItem, rect: Rect2, _g: Dictionary) -> void:
	if Murs.active() and Murs.art != null and is_instance_valid(Murs.art):
		Murs.art.paint_extra(ci, rect)
	if law != null and is_instance_valid(law) and law.has_method("paint_extra"):
		law.paint_extra(ci, rect)


## Arènes des gardiens de l'étage n (etages.json › gardiens_cfg), sous les personnages comme celles
## des régions. Celles de l'étage d'avant partent.
func _build_arenas(n: int) -> void:
	_free_arenas()
	if main == null or main.get("hud") == null:
		return
	for id in EtageArene.guardians_of(n):
		var a = EtageArene.new()
		a.main = main
		a.etage = n
		a.guardian = str(id)
		arenas.append(a)
		main.add_child(a)
		if main.get("actors_layer") != null:
			main.move_child(a, main.actors_layer.get_index())


func _free_arenas() -> void:
	for a in arenas:
		if is_instance_valid(a):
			a.queue_free()
	arenas = []


## Arène d'étage où un combat a lieu, ou null (main.active_arena).
func active_arena():
	for a in arenas:
		if is_instance_valid(a) and a.in_combat():
			return a
	return null


## Arène du gardien « id » de l'étage monté, ou null.
func arena_of(id: String):
	for a in arenas:
		if is_instance_valid(a) and a.guardian == id:
			return a
	return null


## Loi de l'étage (data/etages.json › loi), montée en enfant de la carte : « maree » (etage_maree.gd).
## (La nuit, plein écran, se monte sur main : _set_law.)
var law: Node = null


func _mount_law(n: int) -> void:
	_mount_trial(n)
	var loi := str(Etages.value("loi", "", n)) if n > 0 else ""
	if law != null and is_instance_valid(law):
		if law.get_meta("loi", "") == loi and law.get_meta("etage", 0) == n:
			return
		law.queue_free()
		remove_child(law)
	law = null
	match loi:
		"maree":
			law = Maree.new(self)
	if law != null:
		law.set_meta("loi", loi)
		law.set_meta("etage", n)
		add_child(law)


## Épreuve de l'étage (etages.json › epreuve) en cours : « remontee » (etage_remontee.gd, III), tant que
## son drapeau n'est pas posé.
var trial: Node2D = null


func _mount_trial(n: int) -> void:
	var id := str(Etages.value("epreuve", "", n)) if n > 0 else ""
	var want: bool = id == "remontee" and not bool(Game.flags.get(Etages.flag(n, id), false))
	if trial != null and is_instance_valid(trial):
		if want and trial.get_meta("etage", 0) == n:
			return
		trial.queue_free()
		remove_child(trial)
	trial = null
	if want:
		trial = EtageRemontee.new(self)
		trial.set_meta("etage", n)
		add_child(trial)


## Chambre d'id donné (vague 1 : décor, épreuves, gardiens), {} sinon.
func room(id: String) -> Dictionary:
	for r in rooms:
		if r["id"] == id:
			return r
	return {}


## La position est-elle dans l'étage monté (carte et terre autour) ?
func holds(pos: Vector2) -> bool:
	return built > 0 and pos.distance_squared_to(ORIGIN) < (extent + 600.0) * (extent + 600.0)


## Distance (négative dedans) au bord marchable le plus proche, pour un acteur de rayon r.
func _inside(pos: Vector2, r: float) -> bool:
	for rm in rooms:
		if pos.distance_squared_to(rm["pos"]) <= pow(maxf(0.0, rm["r"] - r), 2.0):
			return true
	for co in corridors:
		var q := Geometry2D.get_closest_point_to_segment(pos, co["a"], co["b"])
		if pos.distance_squared_to(q) <= pow(maxf(0.0, co["w"] * 0.5 - r), 2.0):
			return true
	return false


## Ramène une position (acteur de rayon r) dans les salles et couloirs de l'étage.
func keep_inside(pos: Vector2, r := 0.0) -> Vector2:
	if built <= 0:
		return pos
	return Murs.keep_out(_keep_in(pos, r), r)


## Comme keep_inside, sans les racines des galeries : les salles et couloirs seuls (le Scarabée perce-écorce traverse les murs).
func keep_in_rooms(pos: Vector2, r := 0.0) -> Vector2:
	return _keep_in(pos, r) if built > 0 else pos


func _keep_in(pos: Vector2, r: float) -> Vector2:
	if _inside(pos, r):
		return pos
	var best := ORIGIN
	var best_d := INF
	for rm in rooms:
		var lim: float = maxf(0.0, rm["r"] - r - 0.5)
		var q: Vector2 = rm["pos"] + (pos - rm["pos"]).limit_length(lim)
		var d := pos.distance_squared_to(q)
		if d < best_d:
			best_d = d
			best = q
	for co in corridors:
		var on := Geometry2D.get_closest_point_to_segment(pos, co["a"], co["b"])
		var lim: float = maxf(0.0, co["w"] * 0.5 - r - 0.5)
		var q: Vector2 = on + (pos - on).limit_length(lim)
		var d := pos.distance_squared_to(q)
		if d < best_d:
			best_d = d
			best = q
	return best


## Point d'arrivée dans l'étage (au sud de la lumière du puits) ; aussi la reprise d'une partie.
func landing() -> Vector2:
	return ORIGIN + LANDING_OFFSET


## Lumière du puits (remonte) et faille (descend) de l'étage.
func shaft_point() -> Vector2:
	return ORIGIN


func rift_point() -> Vector2:
	return ORIGIN + RIFT_OFFSET


## Centre de la fin de l'aventure au fond (le nom s'écrit dessous, world_ending.gd › TITLE_Y).
func ending_center() -> Vector2:
	return ORIGIN


## La faille vers l'étage suivant est ouverte.
func rift_open() -> bool:
	return built > 0 and built < Etages.LAST and Etages.unlocked(built + 1)


## Ce qui cache le sol du monde (ground.gd › covers) : la terre de l'étage, quand il est monté.
func covers_rect(rect: Rect2) -> bool:
	if built <= 0:
		return false
	var half := extent + 2400.0
	return Rect2(ORIGIN - Vector2.ONE * half, Vector2.ONE * half * 2.0).encloses(rect)


# --- Pas de jeu ---

func _physics_process(delta: float) -> void:
	t += delta
	if main == null or main.player == null:
		return
	_open_step(delta)
	var p = main.player
	if Etages.current() > 0 and built != Etages.current():
		build(Etages.current())
	elif Etages.current() == 0 and built > 0:
		# Revenu à la surface sans passer par le puits (cycle suivant sans rechargement) : la carte part.
		go_to(0)
		return
	_check_fond()
	var spot := ""
	if Etages.current() > 0:
		if p.position.distance_to(shaft_point()) < SHAFT_RADIUS:
			spot = "lumiere" if float(p.walk) < STILL else ""
		elif rift_open() and p.position.distance_to(rift_point()) < RIFT_RADIUS:
			spot = "faille"
		if p.position.distance_to(landing()) > SHAFT_RADIUS + 40.0:
			armed = true
	elif open_k >= 1.0 and Etages.active() and p.position.distance_to(WELL) < WELL_RADIUS:
		spot = "puits"
		armed = true
	var busy: bool = main.in_boss_fight() or (main.get("finale") != null and (main.finale.descending or main.finale.ascending))
	if spot == "" or busy or (spot == "lumiere" and not armed):
		hold = maxf(0.0, hold - delta * 2.0)
		holding = "" if hold <= 0.0 else holding
		return
	if spot != holding:
		hold = 0.0
	holding = spot
	hold += delta
	if hold >= HOLD:
		hold = 0.0
		holding = ""
		match spot:
			"puits":
				go_to(Etages.well_target())
			"lumiere":
				go_to(0)
			"faille":
				go_to(built + 1)


## Ouverture du puits à la surface : la Flétrissure vaincue (et sa floraison passée), le héros
## remonte, puis la brèche s'élargit en puits.
func _open_step(delta: float) -> void:
	if open_t < 0.0 and open_k > 0.0 and not bool(Game.flags.get(Etages.WELL_OPEN, false)):
		# Cycle suivant (drapeaux remis à zéro) : le puits est refermé.
		open_k = 0.0
		queue_redraw()
	if not Etages.active() or bool(Game.flags.get(Etages.WELL_OPEN, false)):
		if open_t >= 0.0:
			open_t += delta
			open_k = clampf(open_t / OPEN_TIME, 0.0, 1.0)
			if open_k >= 1.0:
				open_t = -1.0
			queue_redraw()
		return
	if not bool(Game.flags.get(Objectives.FINALE_WON, false)) or Game.replay:
		_wait = 0.0
		return
	var f = main.get("finale")
	if f != null:
		if f.life_wave >= 0.0 or f.ascending:
			return
		if f.holds(main.player.position):
			_wait += delta
			if _wait >= OPEN_DELAY:
				_wait = 0.0
				f.bring_up()
			return
	_wait += delta
	if _wait < OPEN_DELAY:
		return
	open_well()


## Le sol s'ouvre sous la graine : le puits (drapeau Etages.WELL_OPEN, sauvegardé).
func open_well() -> void:
	Game.flags[Etages.WELL_OPEN] = true
	open_t = 0.0
	open_k = 0.0
	main.fx.shake(0.5)
	for i in 3:
		main.fx.ring(WELL, 12.0, 140.0 + 120.0 * i, 0.8 + 0.3 * i, Color(_lueur(0), 0.8), 5.0)
	main.screen_fx.glow(Art.c("decor"), 0.35, 1.6)
	# Accroche son : « puits_ouvert » (synth.gd).
	Sfx.play("puits_ouvert", WELL)
	# Le motif de la Graine, grave, quand les cloches se sont tues (graine_motif_grave, synth.gd).
	get_tree().create_timer(1.6).timeout.connect(func(): Sfx.play("graine_motif_grave", WELL))
	main.request_autosave()


## Passe à l'étage n (0 : la surface), sans écran : chute (ou montée) à l'encre. Les Flétris d'ici
## restent ici (ils disparaissent) ; la sauvegarde suit.
func go_to(n: int) -> void:
	n = clampi(n, 0, Etages.LAST)
	for e in main.enemies:
		if is_instance_valid(e) and not e is BossBase:
			e.dead = true
			e.queue_free()
	main.enemies = main.enemies.filter(func(e): return is_instance_valid(e) and not e.dead)
	# Les tirs en vol restent aussi : tous les étages se superposent autour de ORIGIN, un tir parti
	# juste avant la faille toucherait le héros à l'arrivée.
	if main.get("projectiles_layer") != null:
		for p in main.projectiles_layer.get_children():
			p.queue_free()
	var going_down := n > Etages.current()
	Etages.set_current(n)
	armed = false
	hold = 0.0
	holding = ""
	var at := WELL + Vector2(0.0, WELL_RADIUS + 60.0)
	if n > 0:
		build(n)
		at = landing()
	else:
		built = 0
		Murs.detach()
		if decor != null:
			decor.clear()
		_set_law("")
		_mount_law(0)
		_free_arenas()
	_place_player(at)
	_check_fond()
	var ink := Art.etc(palette if n > 0 else "gris", "trait")
	main.screen_fx.fade(ink, 1.0, 0.0, PASS_TIME)
	main.fx.ring(at, 12.0, 150.0, 0.8, Color(_lueur(n), 0.8), 4.0)
	if going_down:
		main.fx.shake(0.3)
	queue_redraw()
	main.request_autosave()


func _place_player(at: Vector2) -> void:
	var p = main.player
	p.position = at
	if p.has_method("clear_destination"):
		p.clear_destination()
	p.reset_physics_interpolation()
	if main.get("camera") != null and main.camera != null:
		main.camera.reset_smoothing()


func _lueur(n: int) -> Color:
	return Art.etc(str(Etages.value("palette", "gris", n)) if n > 0 else "gris", "lueur")


# --- Dessin ---

func _process(_delta: float) -> void:
	if main == null or main.player == null:
		return
	var p: Vector2 = main.player.position
	if holds(p) or (open_k > 0.0 and p.distance_squared_to(WELL) < 1600.0 * 1600.0):
		queue_redraw()
		if _top != null:
			_top.queue_redraw()


func _draw() -> void:
	if main == null or main.player == null:
		return
	if open_k > 0.0 and Etages.current() == 0:
		_draw_well()
	if built > 0 and holds(main.player.position):
		_draw_floor()


## Le puits au pied de la graine : un trou d'encre qui s'élargit, une lèvre de terre, l'anneau du contact.
func _draw_well() -> void:
	var k := Anim.ease_out(open_k)
	var r := WELL_RADIUS * (0.3 + 0.7 * k)
	var lip := Art.etc("humus", "sol")
	draw_colored_polygon(Art.ellipse(WELL, r * 1.35, r * 0.95, 28), Color(lip, 0.9 * k))
	draw_colored_polygon(Art.ellipse(WELL, r, r * 0.66, 28), Art.etc("humus", "terre"))
	Art.outline(self, Art.ellipse(WELL, r * 1.35, r * 0.95, 28), Art.etc("humus", "trait"), Art.TRAIT)
	_draw_hold(self, WELL, r * 1.5, "puits")


## L'étage : la terre, les salles et couloirs, la lumière du puits, la faille.
func _draw_floor() -> void:
	var terre := Art.etc(palette, "terre")
	var sol := Art.etc(palette, "sol")
	var ink := Art.etc(palette, "trait")
	var half := extent + 2400.0
	draw_rect(Rect2(ORIGIN - Vector2.ONE * half, Vector2.ONE * half * 2.0), terre)
	# Bords à l'encre (un peu plus larges), puis le sol par-dessus.
	for co in corridors:
		draw_line(co["a"], co["b"], ink, co["w"] + Art.TRAIT_FORT * 2.0)
	for rm in rooms:
		draw_circle(rm["pos"], rm["r"] + Art.TRAIT_FORT, ink)
	for co in corridors:
		draw_line(co["a"], co["b"], sol, co["w"])
		draw_circle(co["a"], co["w"] * 0.5, sol)
		draw_circle(co["b"], co["w"] * 0.5, sol)
	for rm in rooms:
		draw_circle(rm["pos"], rm["r"], sol.lightened(0.04) if rm["kind"] == "chambre" else sol)


## Au-dessus du décor des chambres : la lumière qui tombe du puits, la faille.
func _draw_top(ci: CanvasItem) -> void:
	if built <= 0 or main == null or main.player == null or not holds(main.player.position):
		return
	var terre := Art.etc(palette, "terre")
	var ink := Art.etc(palette, "trait")
	var lueur := Art.etc(palette, "lueur")
	var pulse := 0.5 + 0.5 * sin(t * 1.6)
	ci.draw_colored_polygon(Art.ellipse(shaft_point(), SHAFT_RADIUS * 1.6, SHAFT_RADIUS * 1.1, 28), Color(lueur, 0.10 + 0.05 * pulse))
	ci.draw_colored_polygon(Art.ellipse(shaft_point(), SHAFT_RADIUS, SHAFT_RADIUS * 0.7, 28), Color(lueur, 0.22 + 0.08 * pulse))
	_draw_hold(ci, shaft_point(), SHAFT_RADIUS * 1.2, "lumiere")
	if rift_open():
		var rp := rift_point()
		var pts := PackedVector2Array([rp + Vector2(-RIFT_RADIUS, 0), rp + Vector2(-12, -14), rp + Vector2(0, -RIFT_RADIUS * 0.5),
			rp + Vector2(14, -10), rp + Vector2(RIFT_RADIUS, 0), rp + Vector2(10, 12), rp + Vector2(0, RIFT_RADIUS * 0.45), rp + Vector2(-14, 10)])
		ci.draw_colored_polygon(pts, terre)
		Art.outline(ci, pts, ink, Art.TRAIT)
		_draw_hold(ci, rp, RIFT_RADIUS * 1.3, "faille")


class Top extends Node2D:
	var map

	func _draw() -> void:
		map._draw_top(self)


func _draw_hold(ci: CanvasItem, at: Vector2, r: float, spot: String) -> void:
	if holding != spot or hold <= 0.0:
		return
	var k := clampf(hold / HOLD, 0.0, 1.0)
	ci.draw_arc(at, r, -PI * 0.5, -PI * 0.5 + TAU * k, 40, Color(Art.ec("seve", "clair"), 0.9), Art.TRAIT)

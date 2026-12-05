## Arène d'un gardien de la descente (jalon 15, vague 2) : le combat d'une vraie forme (BossBase) dans une chambre d'un étage, décrit par etages.json › gardiens_cfg.
##
## Socle commun des vraies formes (V1 Mycélium et Nymphe, V2 Rhizome et Harfang terré, V3 Buveur et
## Socle, V4 Racine) : la même interface que l'arène d'une région (boss_arena.gd, dont elle hérite),
## donc un boss d'étage s'écrit comme un boss de surface (extends BossBase, arena.center,
## arena.radius, arena.boss_defeated…). Ce qui change :
##   - réglages dans data/etages.json › etages › "<n>" › gardiens_cfg › <id> (voir data/README.md ›
##     Étages) : script, nom, chambre, rayon, couleur, phases (cinq noms), musique, points, greffe,
##     apres (gardiens à vaincre avant celui-ci) ;
##   - pas de Cœur ni de mur fermé : la chambre est ouverte ; y entrer (à moins de rayon − 70 px du
##     centre) réveille le gardien ; un mur de racines se referme sur le bord pendant le combat ;
##   - vaincu : drapeau Etages.flag(n, id) (« etage<n>_<id> », compté par Etages.done), signal
##     Etages.guardian_defeated(n, id) (héritages, succès), points et greffe, sauvegarde ;
##   - le héros tombe : il renaît au pied du puits de l'étage, le gardien se rendort avec toute sa vie ;
##   - « props » : nœud où le boss pose ses objets d'arène (chapeaux, têtes, îlots…) ; vidé quand le
##     combat se termine, gagné ou perdu (signal « reset(won) ») ;
##   - relocate(centre, rayon) : l'arène se déplace avec un gardien qui change de chambre (Rhizome).
## Les arènes de l'étage en cours sont créées par etage_map.build ; main.active_arena les voit.
extends "res://scripts/boss_arena.gd"

const EtagesRef = preload("res://scripts/etages.gd")

## Le combat est fini (gagné ou perdu, rejeu compris) : les objets d'arène du boss sont déjà effacés.
signal reset(won: bool)
## Le gardien s'éveille (boss déjà posé) : la loi de l'étage peut se régler pour le combat.
signal started(boss)

## Étage (1-3, 4 = le fond) et id du gardien (clé de gardiens_cfg, suffixe du drapeau).
var etage := 0
var guardian := ""
var cfg: Dictionary = {}
## Chambre d'etage_map où il se tient (id), et son disque.
var room_id := ""
var room_pos := Vector2.ZERO
var room_r := 0.0
## Couleurs de l'étage (Art.ETAGES : trait, lueur).
var ink := Color.BLACK
var glow := Color.WHITE
## Objets d'arène posés par le boss (enfants), effacés à la fin du combat.
var props: Node2D
## Fermeture du mur de racines (0 ouvert → 1 fermé).
var close_k := 0.0
## Trajet en cours (travel) : le mur est ouvert, le combat attend que le héros entre dans la nouvelle arène.
var travelling := false
## Matière dessinée par boss_eclat.gd (mur, onde, phases, mort), voir _place.
var eclat_material := ""
## Gardien endormi ou vaincu, rien qui bouge au bord : dessin rafraîchi à SLEEP_HZ seulement
## (le souffle du dormeur reste lisible ; à 60 images/s, deux dormeurs coûtaient ~2,5 ms par image).
const SLEEP_HZ := 15.0
var _calm := 0.0


## Réglages du gardien « id » de l'étage n (etages.json › gardiens_cfg), {} s'il n'est pas décrit.
static func config(n: int, id: String) -> Dictionary:
	var all = Etages.value("gardiens_cfg", {}, n)
	var c = all.get(id, {}) if all is Dictionary else {}
	return c if c is Dictionary else {}


## Ids des gardiens décrits pour l'étage n (ordre du JSON).
static func guardians_of(n: int) -> Array:
	var all = Etages.value("gardiens_cfg", {}, n)
	return all.keys() if all is Dictionary else []


func configure(_id: String) -> void:
	cfg = config(etage, guardian)
	# La région de l'arène est l'id du gardien : morceau (assets/music/hand/<musique>.json, point
	# d'accroche boss_<id>), souffle (assist.gd), rythme (beat_pulse.gd) et cycles.json › bosses.
	region = str(cfg.get("musique", guardian))
	flag = EtagesRef.flag(etage, guardian)
	boss_script = load(str(cfg.get("script", "res://scripts/boss_base.gd")))
	boss_name = str(cfg.get("nom", guardian))
	bar_color = Color(str(cfg.get("couleur", "#c84b44")))
	phase_names = cfg.get("phases", [])
	exalted_phase_names = cfg.get("phases_exaltees", [])
	eclat_material = str(cfg.get("matiere", ""))
	life_color = Color(str(cfg.get("couleur_vie", "#7fc96b")))


func _ready() -> void:
	configure(guardian)
	_place()
	var pal := str(Etages.value("palette", "gris", etage))
	ink = Art.etc(pal, "trait")
	glow = Art.etc(pal, "lueur")
	baked = false
	art = null
	Game.seed_rng(rng, 900 + 10 * etage + guardian.hash() % 97)
	props = Node2D.new()
	props.name = "props"
	add_child(props)
	state = "vaincue" if bool(Game.flags.get(flag, false)) else "ouverte"
	gap_open = 1.0
	bar = BossBar.new()
	var probe = boss_script.new()
	bar.marks = probe.phase_limits
	probe.free()
	main.hud.get_parent().add_child(bar)


func _exit_tree() -> void:
	# Arène retirée en plein combat (carte refaite) : la musique du gardien s'arrête et les Flétris
	# reviennent, comme après une défaite.
	if state == "combat":
		if sync != null:
			sync.stop()
			sync = null
		if main != null:
			main.spawn_paused = false
	if is_instance_valid(bar):
		bar.queue_free()
	if is_instance_valid(boss):
		boss.queue_free()
	if eclat != null and is_instance_valid(eclat):
		eclat.clear()


## Centre et rayon : la chambre « chambre » de la carte (« puits », ou « fond » / rien = le centre
## du fond, ending_center), rayon « rayon » sinon celui de la chambre moins 30 px.
func _place() -> void:
	room_id = str(cfg.get("chambre", "fond"))
	var map = main.etage_map
	var rm: Dictionary = map.room(room_id) if room_id != "fond" else {}
	if rm.is_empty():
		room_pos = map.ending_center() if room_id == "fond" or room_id == "" else map.ORIGIN
		room_r = float(Etages.value("carte", {}, etage).get("rayon_puits", 280.0))
	else:
		room_pos = rm["pos"]
		room_r = float(rm["r"])
	# Matière des signatures (boss_eclat.gd) : « matiere », sinon celle de la région de la chambre,
	# sinon celle de la finale (puits, fond) : jamais les ronces de la Mère par défaut.
	if str(cfg.get("matiere", "")) == "":
		var reg := str(rm.get("region", ""))
		eclat_material = BossEclat.material_of(reg) if reg != "" else "finale"
	center = room_pos
	max_radius = float(cfg.get("rayon", room_r - 30.0))
	min_radius = float(cfg.get("rayon_min", max_radius * 0.7))
	radius = max_radius


## Le gardien change de place (et l'arène avec lui) : nouveau centre et rayon, mur compris. Le héros
## n'est pas déplacé : à l'appelant de laisser un passage (mur ouvert, close_k) pendant le trajet.
func relocate(at: Vector2, r := -1.0) -> void:
	center = at
	if r > 0.0:
		max_radius = r
		radius = r
		min_radius = minf(min_radius, r)
	queue_redraw()


## Le combat change de salle (Rhizome, Harfang en phase 5) : le mur s'ouvre, l'arène prend son nouveau
## centre ; elle se referme quand le héros y est entré (à moins de rayon − 60 px). Le boss lit
## « travelling » pour attendre.
func travel(at: Vector2, r := -1.0) -> void:
	relocate(at, r)
	travelling = true


## Vrai : le gardien reste endormi quoi qu'il arrive (scénarios du banc visuel qui traversent sa chambre).
var keep_asleep := false


## Le gardien peut s'éveiller : pas encore vaincu, et ceux de « apres » le sont.
func ready_to_wake() -> bool:
	if keep_asleep:
		return false
	# Banc d'étage (main.gd, SCENE=etage<n>) : le tour de l'anneau traverse les chambres ; les
	# gardiens y dorment pour mesurer l'étage seul (le combat a son banc, SCENE=boss).
	if main.get("benchmark") and str(main.get("bench_scene")).begins_with("etage"):
		return false
	for id in cfg.get("apres", []):
		if not bool(Game.flags.get(EtagesRef.flag(etage, str(id)), false)):
			return false
	return true


## Là où l'on reprend et où la sève attend après une chute : le pied du puits de l'étage.
func entrance() -> Vector2:
	return main.etage_map.landing()


func approach_level() -> float:
	return 0.0


func call_level() -> float:
	return 0.0


func replay_data() -> Dictionary:
	return {}


## Robot (robot d'aventure, build_bot) : celui des arènes de surface (boss_arena.gd), avec en plus :
##   - les tirs des vraies formes (« shots » de forme_galeries.gd) vus d'avance sur leur trajectoire ;
##   - dès qu'une zone annoncée le couvre, le point voisin sûr le plus proche (atteint à pied avant le
##     coup), sinon l'esquive (intouchable) au dernier moment ;
##   - les obstacles : arches du corps (boss.bot_blocked), racines et bords de l'étage (keep_inside) ;
##   - un gardien qui change de chambre : le robot le suit (le robot de surface ne sort pas de l'arène).
func bot_input(p) -> Dictionary:
	var inp: Dictionary = super.bot_input(p)
	if state != "combat" or not is_instance_valid(boss) or boss.dead:
		return inp
	inp["dash"] = false
	# Gestes où il faut seulement ne pas s'arrêter (les poings de la Racine) : le boss donne le pas.
	var step: Vector2 = boss.bot_move(p) if boss.has_method("bot_move") else Vector2.ZERO
	if step != Vector2.ZERO:
		# Le pas donné, détourné seulement par les obstacles (racines des lois, arches).
		var go: Vector2 = step
		for k in 9:
			var turn: float = (k + 1) / 2 * 0.35 * (1.0 if k % 2 == 1 else -1.0)
			var c: Vector2 = p.position + step.rotated(turn) * 60.0
			if _bot_free(p, c):
				go = step.rotated(turn)
				break
		inp["move"] = go
		inp["dash"] = boss.has_method("bot_dash") and boss.bot_dash(p)
		return inp
	var here := _bot_danger(p.position)
	var calm := here >= 1.9
	# Au calme : tourner autour du corps du gardien (anchor : il n'est pas toujours au centre de
	# l'arène, la Racine pend au nord, la tête du Rhizome sort n'importe où), au corps à corps entre
	# deux coups ; hors de l'arène, vers son centre.
	var body: Vector2 = boss.anchor
	var rel: Vector2 = p.position - body
	var around: float = boss.bot_ring(radius)
	if boss.attack == "" or boss.stage == "annonce":
		around = minf(around, maxf(boss.radius + maxf(p.attack_range() * 0.4, 60.0), boss.radius + 55.0))
	var want: Vector2 = body + Vector2.from_angle(rel.angle() + 0.45) * around
	if want.distance_to(center) > radius - 50.0:
		want = center + (want - center).limit_length(radius - 50.0)
	if p.position.distance_to(center) > radius - 40.0:
		want = center
	var speed: float = maxf(float(Game.stats.get("move_speed", 220.0)), 60.0)
	var best: Vector2 = p.position
	var best_score := -INF
	var best_reach := INF
	for ring in [30.0, 60.0, 95.0, 140.0]:
		for i in 16:
			var c: Vector2 = p.position + Vector2.from_angle(TAU * i / 16.0) * ring
			if not _bot_free(p, c):
				continue
			var dt: float = _bot_danger(c)
			var safe: bool = dt >= 1.5 or dt > here + 0.6
			var score: float
			if calm:
				score = (1000.0 if dt >= 1.5 else 0.0) - c.distance_to(want)
			else:
				# Le plus proche des points sûrs (sortir de la zone au plus vite), puis le plus sûr.
				score = (1000.0 if safe else 0.0) - ring * 2.0 + minf(dt, 2.0) * 40.0
				# Garder le cap choisi (pas d'hésitation d'une image à l'autre).
				if _bot_goal != Vector2.INF and c.distance_to(_bot_goal) < 40.0:
					score += 50.0
			if score > best_score:
				best_score = score
				best = c
				best_reach = ring / speed if safe else INF
	_bot_goal = Vector2.INF if calm else best
	var move: Vector2 = best - p.position
	if calm and want.distance_to(p.position) < 8.0:
		move = Vector2.ZERO
	inp["move"] = move.normalized() if move.length() > 4.0 else Vector2.ZERO
	# L'esquive (intouchable DASH_TIME + 0,08 s) au dernier moment : elle couvre la frappe, et n'est pas
	# gâchée sur un coup qu'on pouvait fuir à pied (celle de boss_arena.gd part dès 0,2 s).
	inp["dash"] = not calm and best_reach + 0.06 >= here and here < 0.12
	return inp


## Le héros peut-il aller tout droit jusqu'à « c » : dans l'arène (sauf trajet vers une autre chambre),
## hors des arches du gardien, des racines et des bords de l'étage.
func _bot_free(p, c: Vector2) -> bool:
	if c.distance_to(center) > radius - 40.0 and c.distance_to(center) > p.position.distance_to(center) - 1.0:
		return false
	if boss.has_method("bot_blocked") and boss.bot_blocked(p.position, c, p.radius):
		return false
	var map = main.etage_map
	var mid: Vector2 = (p.position + c) * 0.5
	return map.keep_inside(c, p.radius).distance_to(c) <= 1.0 and map.keep_inside(mid, p.radius).distance_to(mid) <= 1.0


var _bot_goal := Vector2.INF


## Pire temps (s) avant qu'un coup touche « pos » : zones du gardien (danger_time) et tirs en vol.
func _bot_danger(pos: Vector2) -> float:
	var best: float = minf(boss.danger_time(pos), 2.0)
	var shots = boss.get("shots")
	if shots is Array:
		for s in shots:
			var v: Vector2 = s["vel"]
			var rel: Vector2 = pos - (s["pos"] as Vector2)
			var vv := v.length_squared()
			var tt := clampf(rel.dot(v) / vv, 0.0, 1.2) if vv > 1.0 else 0.0
			if (rel - v * tt).length() < float(s["r"]) + 34.0:
				best = minf(best, tt)
	return best


func _physics_process(delta: float) -> void:
	if frozen or main.etage_map.built != etage:
		return
	if sync != null:
		sync.tick(delta)
	var p = main.player
	var to: Vector2 = p.position - center
	var d := to.length()
	if bool(Game.flags.get(flag, false)) and state != "vaincue" and state != "combat":
		state = "vaincue"
	match state:
		"ouverte":
			close_k = maxf(0.0, close_k - delta / 0.8)
			if d < max_radius - 70.0 and ready_to_wake() and not main.in_boss_fight():
				_start_fight()
		"combat":
			if not is_instance_valid(boss) or boss.is_queued_for_deletion():
				_fight_lost()
				return
			if travelling:
				close_k = maxf(0.0, close_k - delta / 0.5)
				if d < radius - 60.0:
					travelling = false
			else:
				close_k = minf(1.0, close_k + delta / 0.6)
			_shrink_step(delta)
			# Le mur de racines tient le héros (sans dégâts : la loi des galeries ne blesse pas non plus).
			var limit: float = radius - p.radius - 10.0
			if d > limit and close_k > 0.5:
				p.position = center + to / maxf(d, 0.01) * limit
			update_bar()
			_watch_boss(delta)
		"vaincue":
			close_k = maxf(0.0, close_k - delta / 1.2)
			bar.hide_bar()
			_life_wave_step(delta)


## Barre : sans noms de phases dans gardiens_cfg, « Phase n sur m ».
func update_bar() -> void:
	if not phase_names.is_empty():
		super.update_bar()
		return
	var total: int = boss.phase_limits.size() + 1
	bar.show_bar(Loc.data(boss_name), boss.hp / boss.max_hp, Loc.t("Phase %d sur %d") % [boss.phase, total], bar_color)


func _start_fight() -> void:
	close_k = 0.0
	travelling = false
	super._start_fight()
	started.emit(boss)


func _fight_lost() -> void:
	super._fight_lost()
	travelling = false
	_place()
	_clear_props()
	reset.emit(false)


## Appelé par le boss à sa mort : drapeau d'étage, points, greffe, sauvegarde.
func boss_defeated() -> void:
	state = "vaincue"
	travelling = false
	if sync != null:
		sync.stop()
		sync = null
	revive_k = 0.0
	shrinking = false
	shrink_warn = 0.0
	main.spawn_paused = false
	Game.flags[flag] = true
	# Héritage de la vraie forme : son nœud clé s'ouvre dans l'arbre (scripts/heritage.gd).
	Heritage.on_etage_defeated(Game.flags, etage, guardian)
	Assist.note_boss_victory(self)
	Assist.clear_struggle()
	Game.grant_points(int(cfg.get("points", REWARD_POINTS)), "boss", flag)
	var graft := str(cfg.get("greffe", ""))
	if graft != "":
		graft = Game.reward_graft(graft, "boss")
		if graft != "":
			main.drop_graft(center, graft)
	for i in 3:
		main.fx.ring(center, 40.0, max_radius * (0.5 + 0.3 * i), 0.9 + 0.4 * i, Color(glow, 0.9), 6.0)
	main.screen_fx.glow(Art.ec("seve"), 0.5, 1.6)
	life_wave = 0.0
	life_step = 0.0
	bar.hide_bar()
	_clear_props()
	reset.emit(true)
	Etages.guardian_defeated.emit(etage, guardian)
	main.etage_map.queue_redraw()
	main.request_autosave()


func _life_wave_step(delta: float) -> void:
	# Sous terre, pas de sol du monde à repeindre : seulement l'onde (dessinée ici).
	if life_wave < 0.0:
		return
	life_wave += delta
	if life_wave >= 2.0:
		life_wave = -1.0


func _clear_props() -> void:
	for c in props.get_children():
		c.queue_free()


func _process(delta: float) -> void:
	t += delta
	beat_step()
	quake = maxf(0.0, quake - delta / 0.9)
	shiver = maxf(0.0, shiver - delta / 0.25)
	revive_k = 1.0 if frozen else minf(1.0, revive_k + delta / REVIVE_TIME)
	if main.etage_map.built != etage or not _near_view():
		return
	if state == "combat" or close_k > 0.0 or life_wave >= 0.0 or shrinking:
		_calm = 0.0
		queue_redraw()
		return
	_calm -= delta
	if _calm <= 0.0:
		_calm = 1.0 / SLEEP_HZ
		queue_redraw()


# --- Dessin : mur de racines de l'étage, gardien endormi ---

func _draw() -> void:
	if main.etage_map.built != etage:
		return
	if close_k > 0.0:
		_draw_root_wall(radius, close_k)
	if shrinking:
		var blink := 0.5 + 0.5 * sin(t * 12.0)
		draw_arc(center, min_radius, 0.0, TAU, 96, Color(Art.c("danger"), 0.35 + 0.5 * blink), 5.0)
	draw_beat_ring(radius)
	if life_wave >= 0.0:
		var f := clampf(life_wave / 2.0, 0.0, 1.0)
		draw_arc(center, lerpf(60.0, max_radius, Anim.ease_out(f)), 0.0, TAU, 96, Color(life_color, 0.6 * (1.0 - f)), 6.0 * (1.0 - f) + 1.0, true)
	if state == "ouverte":
		boss_script.draw_sleeper(self)
	elif state == "vaincue":
		boss_script.draw_victory(self)


## Mur de racines au bord (k : 0 rentré dans le sol → 1 dressé) : des racines qui sortent du sol en
## arcs, un liseré de la lueur de l'étage, qui tremblent aux phases (quake) et aux coups (shiver).
func _draw_root_wall(r: float, k: float) -> void:
	var n := maxi(36, int(r / 9.0))
	var base := Color(ink, 0.85 * k)
	draw_arc(center, r, 0.0, TAU, 128, Color(glow, 0.25 * k), 3.0, true)
	for i in n:
		var a := TAU * (i + 0.5 * (i % 2)) / n
		var jit := sin(i * 12.9898) * 0.5
		var shake := (quake * 6.0 + shiver * 3.0) * sin(t * 40.0 + i)
		var dir := Vector2.from_angle(a)
		var tang := dir.orthogonal()
		var h := (18.0 + 14.0 * absf(jit)) * Anim.ease_out(k)
		var root := center + dir * (r + 6.0 + shake)
		var tip := root + dir * h * 0.4 + tang * (h * 0.6 * signf(jit + 0.01)) - Vector2(0.0, h)
		var mid := (root + tip) * 0.5 + dir * 4.0
		draw_polyline(PackedVector2Array([root, mid, tip]), base, 3.0 + 2.0 * absf(jit), true)
		if i % 3 == 0:
			draw_circle(tip, 2.2, Color(glow, 0.5 * k))

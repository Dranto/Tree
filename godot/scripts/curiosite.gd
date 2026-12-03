## Trouvaille d'une zone (petits secrets et contenus optionnels) : socle commun des énigmes et défis facultatifs des régions et des étages, décrits par « curiosites » dans data/regions/<id>.json et data/etages.json.
##
## Chaque entrée de « curiosites » : {"id", "sorte", "graft", "points" (1), ...}, et sa place :
##   - en surface (regions/<id>.json) : « dist » (distance à la graine) et « side » (-1 à 1 dans le
##     secteur de la région), comme les autels ;
##   - dans un étage (etages.json › etages › <n>) : « chambre » (id d'une chambre ou « puits ») et
##     « decalage » [x, y] depuis son centre ; ou « couloir » [a, b] (deux chambres) et « t » (0 à 1).
## La sorte choisit le script : res://scripts/curiosites/<sorte>.gd (extends Curiosite), ou « script »
## pour un chemin donné (tests). Le reste de l'entrée est libre : la sorte le lit dans « data ».
##
## Ce que fait le socle : la place, les drapeaux (« curio_<id> » une fois résolue, « curio_<id>_vu »
## quand le héros l'a approchée à moins de « vu » px), la récompense (point d'arbre une seule fois, la
## greffe prévue au sol ou, au New Game+, une greffe de cycle des secrets : Game.reward_graft), la vague
## de vie, le son et la sauvegarde automatique. Une partie chargée retrouve ses trouvailles résolues.
## La sorte fait le reste : son énigme (tick, appelé à pas fixe tant qu'elle n'est pas résolue), son
## dessin (_draw ou ses propres nœuds), puis solve(). Aucun texte, aucun écran : tout se lit dans le monde.
class_name Curiosite
extends Node2D

## La trouvaille vient d'être résolue (récompense donnée).
signal solved

const Regions = preload("res://scripts/regions.gd")

## Groupe des trouvailles posées (carte, robots, tests) : nœuds avec « id », « region » et « etage ».
const GROUP := "curiosite"
## Distance par défaut à laquelle le héros l'a « vue » (drapeau _vu, pour la carte).
const SEEN_DIST := 220.0
## Avertir d'une entrée mal décrite (les tests qui en posent exprès le coupent).
static var warn := true

var main
var data: Dictionary = {}
var id := ""
var sorte := ""
## Région de la trouvaille (en surface), ou région de sa chambre dans un étage ("" au puits).
var region := ""
## Étage de la descente (0 : surface).
var etage := 0
var done := false
var seen := false
var t := 0.0


# --- Création ---

## Toutes les trouvailles de surface (regions/<id>.json › curiosites), ajoutées sous « parent ».
static func spawn_regions(m, parent: Node) -> Array:
	var out: Array = []
	for reg in Regions.ids():
		for e in Regions.def(reg).get("curiosites", []):
			if not e is Dictionary:
				continue
			var n := create(e)
			if n == null:
				continue
			n.main = m
			n.region = reg
			n.position = surface_position(e, reg, m)
			parent.add_child(n)
			out.append(n)
	return out


## Trouvailles de l'étage n (etages.json › etages › n › curiosites), posées sur la carte d'étage.
static func spawn_etage(m, map, n: int, parent: Node) -> Array:
	var out: Array = []
	for e in Etages.value("curiosites", [], n):
		if not e is Dictionary:
			continue
		var pos = etage_position(e, map)
		if pos == null:
			if warn:
				push_warning("Curiosité « %s » : chambre ou couloir introuvable à l'étage %d" % [e.get("id", "?"), n])
			continue
		var c := create(e)
		if c == null:
			continue
		c.main = m
		c.etage = n
		c.region = str(map.room(str(e.get("chambre", ""))).get("region", "")) if e.has("chambre") else ""
		c.position = pos
		parent.add_child(c)
		out.append(c)
	return out


## Nouvelle trouvaille de la sorte de l'entrée, ou null (sorte inconnue : avertissement).
static func create(e: Dictionary) -> Curiosite:
	var path := str(e.get("script", "res://scripts/curiosites/%s.gd" % str(e.get("sorte", ""))))
	if not ResourceLoader.exists(path):
		if warn:
			push_warning("Curiosité « %s » : script introuvable (%s)" % [e.get("id", "?"), path])
		return null
	var c = load(path).new()
	if not c is Curiosite:
		if warn:
			push_warning("Curiosité « %s » : %s n'étend pas Curiosite" % [e.get("id", "?"), path])
		return null
	c.data = e
	c.id = str(e.get("id", ""))
	c.sorte = str(e.get("sorte", ""))
	return c


## Place en surface : comme les autels (altar.gd › position_of), hors des buissons si « libre » n'est
## pas faux (une sorte qui se cache dans un roncier le demande).
static func surface_position(e: Dictionary, reg: String, m = null) -> Vector2:
	var ang: float = Regions.angle_of(reg) + float(e.get("side", 0.0)) * Regions.half_width()
	var p := Vector2.from_angle(ang) * float(e.get("dist", 1500.0))
	var h := Regions.WORLD_HALF - 200.0
	p = p.clamp(Vector2(-h, -h), Vector2(h, h))
	if bool(e.get("libre", true)) and m != null and m.get("flora") != null:
		p = m.flora.push_out(p, float(e.get("rayon", 70.0)))
	return p


## Place dans un étage : centre d'une chambre + décalage, ou point d'un couloir ; null si absent.
static func etage_position(e: Dictionary, map):
	var off := Vector2.ZERO
	var d = e.get("decalage", [0, 0])
	if d is Array and d.size() >= 2:
		off = Vector2(float(d[0]), float(d[1]))
	if e.has("couloir"):
		var ab: Array = e["couloir"]
		if ab.size() < 2:
			return null
		var a: Dictionary = map.room(str(ab[0]))
		var b: Dictionary = map.room(str(ab[1]))
		if a.is_empty() or b.is_empty():
			return null
		return a["pos"].lerp(b["pos"], clampf(float(e.get("t", 0.5)), 0.0, 1.0)) + off
	var r: Dictionary = map.room(str(e.get("chambre", "puits")))
	if r.is_empty():
		return null
	return r["pos"] + off


# --- État ---

func flag() -> String:
	return "curio_" + id


func _ready() -> void:
	add_to_group(GROUP)
	done = bool(Game.flags.get(flag(), false))
	seen = done or bool(Game.flags.get(flag() + "_vu", false))
	setup()
	if done:
		restore()


## Logique à pas fixe : vue, puis énigme de la sorte tant qu'elle n'est pas résolue.
func _physics_process(delta: float) -> void:
	t += delta
	# Les drapeaux font foi : une partie chargée après la création la retrouve résolue.
	if not done and Game.flags.get(flag(), false):
		done = true
		seen = true
		restore()
	if main == null or main.get("player") == null:
		return
	var d: float = main.player.position.distance_to(position)
	if not seen and d < float(data.get("vu", SEEN_DIST)):
		seen = true
		Game.flags[flag() + "_vu"] = true
	if not done:
		tick(delta, d)


## Résout la trouvaille : drapeau, point d'arbre (une fois), greffe au sol, vague de vie, son.
## « at » : où tombe la greffe et part la vague (défaut : la trouvaille). Sans effet si déjà résolue.
func solve(at = null) -> void:
	if done:
		return
	var p: Vector2 = position if at == null else at
	done = true
	seen = true
	Game.flags[flag()] = true
	Game.flags[flag() + "_vu"] = true
	Game.grant_points(int(data.get("points", 1)), "secret", flag())
	# La greffe prévue ; au New Game+ (déjà possédée), une greffe de cycle des secrets.
	var g := Game.reward_graft(str(data.get("graft", "")), "secret")
	if main != null:
		if g != "" and not Game.has_graft(g) and main.has_method("drop_graft"):
			main.drop_graft(p + Vector2(0, 40), g)
		if main.has_method("revive"):
			main.revive(p, float(data.get("vie", 150.0)), Art.c("or"), 0.8)
		if main.get("fx") != null:
			main.fx.ring(p, 20.0, 170.0, 0.8, Art.c("or"), 5.0)
		if main.has_method("request_autosave"):
			main.request_autosave()
	Sfx.play("coeur", p)
	on_solved()
	solved.emit()
	queue_redraw()


# --- À surcharger par la sorte ---

## Prépare la sorte (nœuds, état) ; « done » est déjà lu.
func setup() -> void:
	pass


## Énigme, à pas fixe, tant que la trouvaille n'est pas résolue ; « dist » : distance au héros.
func tick(_delta: float, _dist: float) -> void:
	pass


## Après la résolution (récompense déjà donnée) : la sorte montre ce qui a changé.
func on_solved() -> void:
	pass


## Partie chargée ou sorte recréée alors que la trouvaille est déjà résolue : état final, sans récompense.
func restore() -> void:
	pass

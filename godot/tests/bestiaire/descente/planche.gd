## Planche D du jalon 15 (« La descente ») : les vraies formes des gardiens d'étage en trois poses
## (repos, geste, phase 5) sur le sol de leur étage, avec l'Esprit masqué à l'échelle du jeu.
##   tools/godot.sh --xvfb -s res://tests/bestiaire/descente/planche.gd -- DOSSIER [id …]
extends SceneTree

const Bake = preload("res://tests/bestiaire/bake.gd")
const C = preload("res://tests/bestiaire/commun.gd")
const D = preload("res://scripts/creature_art/descente/outils.gd")

## id : script, étage, nom, largeur relative (unités de part et d'autre des pieds), temps de chaque pose.
const FORMES := {
	"mycelium": {"etage": 1, "nom": "Mycélium", "w": 175.0, "up": 125.0},
	"nymphe": {"etage": 1, "nom": "Nymphe", "w": 130.0, "up": 125.0},
	"rhizome": {"etage": 2, "nom": "Rhizome", "w": 175.0, "up": 125.0},
	"harfang_terre": {"etage": 2, "nom": "Harfang terré", "w": 140.0, "up": 120.0},
	"buveur": {"etage": 3, "nom": "Buveur de nappe", "w": 160.0, "up": 125.0},
	"socle": {"etage": 3, "nom": "Socle", "w": 175.0, "up": 125.0},
	"racine_fletrissure": {"etage": 4, "nom": "Racine de la Flétrissure", "w": 185.0, "up": 135.0, "scale": 0.85},
}
const POSES := ["repos", "geste", "phase 5"]


func _initialize() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	_run.call_deferred()


## Sol d'un étage : fond, taches, grains (graine fixe).
static func ground(ci: CanvasItem, rect: Rect2, etage: int, seed := 7) -> void:
	ci.draw_rect(rect, D.c(etage, "sol"))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var n := int(rect.get_area() / 1400.0)
	for i in n:
		var p := rect.position + Vector2(rng.randf() * rect.size.x, rng.randf() * rect.size.y)
		var rr := rng.randf_range(8.0, 30.0)
		ci.draw_colored_polygon(Art.ellipse(p, rr * 1.6, rr * 0.6, 16), Color(D.c(etage, "tache"), 0.5))
	for i in n / 2:
		var p := rect.position + Vector2(rng.randf() * rect.size.x, rng.randf() * rect.size.y)
		ci.draw_circle(p, rng.randf_range(0.8, 2.0), Color(D.c(etage, "sol_clair").lightened(0.2), 0.5))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var ids: Array = args.slice(1) if args.size() > 1 else FORMES.keys()
	var b := Bake.new(self)
	for id in ids:
		var f: Dictionary = FORMES[id]
		var art = load("res://scripts/creature_art/descente/_%s.gd" % id)
		var cw := 900
		var ch := 700
		var scale: float = f.get("scale", 1.4)
		var img := await b.bake(Vector2i(cw * 3, ch + 60), func(ci):
			ground(ci, Rect2(0, 0, cw * 3, ch + 60), f["etage"], 11)
			for i in 3:
				var feet := Vector2(cw * (i + 0.5), ch * 0.80)
				art.draw(ci, feet, art.HEIGHT * scale, {"t": 0.6 + i * 0.9, "pose": i})
				if i < 2:
					ci.draw_line(Vector2(cw * (i + 1), 20), Vector2(cw * (i + 1), ch + 40), Color(1, 1, 1, 0.12), 2.0)
			# L'Esprit masqué à la même échelle (×1,55 du jeu), dans la case du repos.
			C.draw_after(ci, "heros", Vector2(cw * 0.12, ch * 0.92), C.S1080 * scale / C.S1080, {"t": 0.4, "look": 0.1}), 2)
		img.save_png(out.path_join("%s.png" % id))
		print("planche ", id)
	quit(0)

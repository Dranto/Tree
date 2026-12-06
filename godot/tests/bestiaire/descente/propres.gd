## Aperçu des Flétris nés sous terre (F-F, scripts/creature_art/descente/<sorte>.gd) : une rangée de poses en
## grand (dont celles de leur comportement) et la même rangée à la taille réelle 1080p, sur le sol de l'étage.
## tools/godot.sh --xvfb -s res://tests/bestiaire/descente/propres.gd -- sortie.png sorte
extends SceneTree

const Bake = preload("res://tests/bestiaire/bake.gd")
const C = preload("res://tests/bestiaire/commun.gd")
const Sortes = preload("res://tests/bestiaire/sortes.gd")

## Poses de chaque sorte (en plus du repos, de la marche, de l'annonce, de la frappe et du coup reçu).
const EXTRA := {
	"courtiliere": [{"state": "ebloui", "t": 0.2}, {"state": "charge", "charge": 1.0, "moving": 1.0}, {"digging": 0.5, "t": 0.3}, {"under": 1.0, "moving": 1.0, "t": 0.4}],
	"silure": [{"state": "charge", "charge": 1.0, "moving": 1.0}, {"swim": 1.0, "moving": 1.0, "t": 0.3}, {"state": "echoue", "t": 0.2}, {"state": "echoue", "t": 0.5}],
	"passe_racine": [{"fondu": 1.0, "t": 0.3}, {"sort": 0.6, "t": 0.3}, {"sort": 0.2, "t": 0.3}],
}


func _initialize() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var kind: String = args[1]
	var art = load("res://scripts/creature_art/descente/%s.gd" % kind)
	var etage := 1
	for k in Sortes.kinds():
		if k["id"] == kind:
			etage = k["etage"]
	var b := Bake.new(self)
	var poses := [{"t": 0.4}, {"walk": 1.2, "moving": 1.0}, {"k": 0.8, "t": 0.3, "state": "windup"}, {"strike": 0.2}, {"hit": 1.0}, {"state": "recover", "t": 0.5}]
	poses.append_array(EXTRA.get(kind, []))
	var cell := 280
	var canvas := Image.create(cell * poses.size(), 460, false, Image.FORMAT_RGBA8)
	var g: Array = C.ground_colors(Sortes.ground_region("descente", etage))
	canvas.fill(g[1])
	for i in poses.size():
		var o: Dictionary = poses[i]
		var img := await b.bake(Vector2i(cell, 280), func(ci): art.draw(ci, Vector2(cell * 0.5 + 25, 230), 160.0, o))
		canvas.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(i * cell, 0))
		var small := await b.bake(Vector2i(160, 140), func(ci): art.draw(ci, Vector2(80, 110), art.HEIGHT * Sortes.S1080, o))
		canvas.blend_rect(small, Rect2i(Vector2i.ZERO, small.get_size()), Vector2i(i * cell + 60, 300))
	canvas.save_png(out)
	quit(0)

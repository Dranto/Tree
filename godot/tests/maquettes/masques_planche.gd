## Planche « B peaufinée + identités du masque » (maquette).
##   tools/godot.sh --xvfb --resolution 2560x1440 -s res://tests/maquettes/masques_planche.gd -- sortie.png
extends SceneTree

const Bake = preload("res://tests/bestiaire/bake.gd")
const C = preload("res://tests/bestiaire/commun.gd")
const Orga = preload("res://tests/maquettes/esprit_organique.gd")
const K = preload("res://scripts/creature_art/heros/commun.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")

const W := 2560
const H := 1440

var b
var font: FontFile
var canvas: Image
var labels: Array = []


func _initialize() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	b = Bake.new(self)
	font = load("res://assets/fonts/CormorantGaramond-Herbier.ttf")
	canvas = Image.create(W, H, false, Image.FORMAT_RGBA8)
	canvas.fill(Art.c("papier_sombre"))
	_text("Direction B peaufinée, et trois identités pour le masque", Vector2(24, 6), 40, Art.c("or"))
	_text("Ronce maîtrisée. Finitions : encre jamais rompue, liseré de lumière, ourlet en feuilles de ronce teintes, manche de cape, fermoir en graine, plis du plastron.", Vector2(24, 60), 19, Art.c("texte_doux"))
	var heads := [
		["B (première maquette)", "b", ""],
		["B peaufinée (masque actuel)", "b2", ""],
		["1 · Graine fendue", "b2", "graine"],
		["2 · Feuille", "b2", "feuille"],
		["3 · Cernes", "b2", "cernes"],
	]
	var cw := 504
	var ch := 700
	for i in heads.size():
		var o := {"build": "ronce", "evol": 1.0, "forme": "fouet", "mods": ["fourche", "saignement"], "t": 0.9, "look": 0.2, "style": heads[i][1], "masque": heads[i][2]}
		var x := 12 + i * (cw + 4)
		var img: Image = await b.bake(Vector2i(cw, ch), func(ci):
			ci.draw_rect(Rect2(0, 0, cw, ch), Art.c("papier"))
			Orga.draw(ci, Vector2(cw * 0.46, ch - 50), Orga.HEIGHT * 5.6 * C.S1080, o)
			Ink.flash = 0.0)
		canvas.blend_rect(img, Rect2i(0, 0, cw, ch), Vector2i(x, 100))
		_text(heads[i][0], Vector2(x + 14, 108), 26, Art.c("or") if i >= 2 else Art.c("texte"))
	# Ligne du bas : chaque masque grandit avec le héros, et doit rester lisible en icône.
	var kinds := [["graine", "La fente s'allonge et se ramifie, la pousse grandit."], ["feuille", "Les nervures se colorent, le pétiole s'enroule."], ["cernes", "Un cerne de plus à chaque palier, comme l'âge d'un arbre."]]
	var bw := 840
	for j in kinds.size():
		var kind: String = kinds[j][0]
		var x := 12 + j * (bw + 6)
		var img: Image = await b.bake(Vector2i(bw, 620), func(ci):
			ci.draw_rect(Rect2(0, 0, bw, 620), Art.c("papier"))
			for s in 3:
				var p: float = [0.0, 0.5, 1.0][s]
				_head(ci, Vector2(110 + s * 190, 250), 4.2, p, kind)
			# Icônes : 96, 48, 24 px, puis silhouette seule.
			ci.draw_rect(Rect2(0, 420, bw, 200), Color("e9dfc6"))
			var xs := [90.0, 230.0, 320.0]
			var sz := [96.0, 48.0, 24.0]
			for s in 3:
				ci.draw_circle(Vector2(xs[s], 520), sz[s] * 0.55, Art.FEUILLES_BUILD["ronce"]["accent"].darkened(0.3))
				_head(ci, Vector2(xs[s], 520), sz[s] / 46.0, 1.0, kind, false)
			Ink.mono = true
			Ink.mono_col = Color("2a2018")
			_head(ci, Vector2(470, 520), 96.0 / 46.0, 1.0, kind, false)
			_head(ci, Vector2(600, 520), 48.0 / 46.0, 1.0, kind, false)
			Ink.mono = false)
		canvas.blend_rect(img, Rect2i(0, 0, bw, 620), Vector2i(x, 808))
		_text(["1 · Graine fendue", "2 · Feuille", "3 · Cernes"][j], Vector2(x + 14, 814), 26, Art.c("or"))
		_text(kinds[j][1], Vector2(x + 14, 848), 18, Art.c("texte_doux"))
		_text("départ          palier 50 %          maîtrisé", Vector2(x + 70, 1178), 17, Art.c("texte_doux"))
		_text("icônes 96, 48, 24 px          silhouette seule", Vector2(x + 40, 1236), 16, Color("5a4a38"))
	var tex := TextureRect.new()
	tex.texture = ImageTexture.create_from_image(canvas)
	root.add_child(tex)
	for l in labels:
		root.add_child(l)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	quit(0)


## Tête seule : capuche ronde et masque (k = px par unité).
func _head(ci: CanvasItem, c: Vector2, k: float, p: float, kind: String, hood := true) -> void:
	var xf := Transform2D(0.0, Vector2(k, k), 0.0, c)
	var rm := 18.5 - 2.0 * p
	var lv := K.leaves("ronce")
	if hood:
		var dark := {"clair": lv["ombre"], "ombre": lv["ombre"].darkened(0.35), "reflet": lv["clair"]}
		Orga.rim = 1.0
		Orga.mink = 0.7
		Orga.opart(ci, xf, Ink.oval(Vector2(-3.5, -1.0), rm * 1.26, rm * 1.24, 18), dark, 2.0, 4.0, 2, 0.25)
	Orga.mask_id(ci, xf, Vector2.ZERO, rm, p, K.accent("ronce"), K.glow("ronce"), 0.0, kind, 0.9)


func _text(s: String, pos: Vector2, size: int, col: Color) -> void:
	var l := Label.new()
	l.text = s
	l.position = pos
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var ls := LabelSettings.new()
	ls.font = font
	ls.font_size = size
	ls.font_color = col
	ls.outline_size = 4
	ls.outline_color = Art.c("papier")
	l.label_settings = ls
	labels.append(l)

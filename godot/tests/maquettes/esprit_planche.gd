## Planche avant/après des directions « Esprit plus organique » (maquette, voir esprit_organique.gd).
##   tools/godot.sh --xvfb --resolution 2560x1440 -s res://tests/maquettes/esprit_planche.gd -- sortie.png [zoom]
extends SceneTree

const Bake = preload("res://tests/bestiaire/bake.gd")
const C = preload("res://tests/bestiaire/commun.gd")
const Esprit = preload("res://scripts/creature_art/heros/esprit.gd")
const Orga = preload("res://tests/maquettes/esprit_organique.gd")

const W := 2560
const H := 1440
const TOP := 128
const LW := 250
const CW := 385
const RH := 326

var b
var font: FontFile
var canvas: Image
var labels: Array = []


func _initialize() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var zoom := args.size() > 1
	b = Bake.new(self)
	font = load("res://assets/fonts/CormorantGaramond-Herbier.ttf")
	canvas = Image.create(W, H, false, Image.FORMAT_RGBA8)
	canvas.fill(Art.c("papier_sombre"))
	var cols := [
		["Ronce · départ", {"build": "ronce", "evol": 0.0}, []],
		["Ronce · palier 66 %", {"build": "ronce", "evol": 0.66, "forme": "echarde"}, ["fourche"]],
		["Ronce · maîtrisée", {"build": "ronce", "evol": 1.0, "forme": "fouet"}, ["fourche", "saignement"]],
		["Sève · maîtrisée", {"build": "seve", "evol": 1.0}, []],
		["Vent · maîtrisée", {"build": "vent", "evol": 1.0}, []],
		["Ronce + Vent", {"voie": {"ronce": 0.6, "vent": 0.4}, "evol": 1.0, "forme": "lame"}, ["trainee"]],
	]
	var rows := [
		["Avant", "aujourd'hui", ""],
		["A · Trait d'herbier", "même silhouette,\nrendu repris", "a"],
		["B · Galet de mousse", "silhouette arrondie\n(recommandée)", "b"],
		["C · Bouture vivante", "B + la tenue pousse", "c"],
	]
	if zoom:
		_text("Zoom ×2 : Ronce maîtrisée, avant puis A, B, C", Vector2(24, 14), 40, Art.c("or"))
		var cw := 620
		for r in rows.size():
			var o: Dictionary = cols[2][1].duplicate()
			o["mods"] = cols[2][2]
			o["t"] = 0.9
			o["look"] = 0.2
			o["style"] = rows[r][2]
			var x := 20 + r * (cw + 12)
			var img: Image = await b.bake(Vector2i(cw, 1300), func(ci):
				ci.draw_rect(Rect2(0, 0, cw, 1300), Art.c("papier"))
				_draw(ci, Vector2(cw * 0.47, 1240), Esprit.HEIGHT * 8.0 * C.S1080, o)
				C.Ink.flash = 0.0)
			canvas.blend_rect(img, Rect2i(0, 0, cw, 1300), Vector2i(x, 80))
			_text(rows[r][0], Vector2(x + 14, 90), 30, Art.c("or"))
	else:
		_text("Esprit masqué : vers un dessin plus organique", Vector2(24, 6), 40, Art.c("or"))
		_text("Même masque, mêmes règles (fentes lumineuses, pas de sourcils, tenue et arme selon le build). En grand : ×2,3 la taille en 1080p ; en petit, dans l'encart : la vraie taille en jeu.", Vector2(24, 72), 19, Art.c("texte_doux"))
		for i in cols.size():
			_text(cols[i][0], Vector2(LW + 16 + i * CW + 10, TOP - 32), 21, Art.c("texte"))
		for r in rows.size():
			var y := TOP + r * RH
			_text(rows[r][0], Vector2(20, y + 24), 26, Art.c("or") if r > 0 else Art.c("texte"))
			_text(rows[r][1], Vector2(20, y + 62), 18, Art.c("texte_doux"))
			for i in cols.size():
				var o: Dictionary = cols[i][1].duplicate()
				o["mods"] = cols[i][2]
				o["t"] = 0.5 + i * 0.37
				o["look"] = 0.2
				o["style"] = rows[r][2]
				var x := LW + 16 + i * CW
				var dom := "vent" if i == 4 else ("seve" if i == 3 else "ronce")
				var img: Image = await b.bake(Vector2i(CW - 8, RH - 8), func(ci):
					ci.draw_rect(Rect2(0, 0, CW - 8, RH - 8), Art.c("papier"))
					C.draw_ground(ci, Rect2(CW - 112, RH - 108, 96, 92), dom if dom != "seve" else "ronce", 3 + i)
					_draw(ci, Vector2(CW * 0.38, RH - 40), Esprit.HEIGHT * 2.3 * C.S1080, o)
					_draw(ci, Vector2(CW - 64, RH - 30), Esprit.HEIGHT * C.S1080, o)
					C.Ink.flash = 0.0)
				canvas.blend_rect(img, Rect2i(0, 0, CW - 8, RH - 8), Vector2i(x, y + 4))
	var tex := TextureRect.new()
	tex.texture = ImageTexture.create_from_image(canvas)
	root.add_child(tex)
	for l in labels:
		root.add_child(l)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	quit(0)


func _draw(ci: CanvasItem, feet: Vector2, h: float, o: Dictionary) -> void:
	if o["style"] == "":
		Esprit.draw(ci, feet, h, o)
	else:
		Orga.draw(ci, feet, h, o)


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

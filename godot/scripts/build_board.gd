## Planche carrée d'un build, prête à poster : l'arbre gravé, le héros dans la tenue du build (même dessin
## que le panneau « Héros »), le nom du build et son code. Dessinée par le code dans un SubViewport
## (build_share.gd : board) ; le texte reste lisible à l'échelle d'export (≥ 12 px).
extends Control

const UiTheme = preload("res://scripts/ui_theme.gd")
const TreeHero = preload("res://scripts/tree_hero.gd")

const SIDE := 1600
const HEAD_H := 150.0
const FOOT_H := 210.0
const MARGIN := 40.0
const HERO_W := 360.0
const HERO_H := 430.0

var tree_img: Image
var build_name := ""
var caption := ""
var code := ""
var look := {}
var _tex: ImageTexture


func _ready() -> void:
	size = Vector2(SIDE, SIDE)
	if tree_img != null and not tree_img.is_empty():
		# Une Image neuve pour la texture (rendu sur un autre fil) : jamais celle du jeu.
		_tex = ImageTexture.create_from_image(tree_img.duplicate())
	queue_redraw()


## Zone de l'arbre : tout ce qui est entre l'en-tête et le pied.
static func tree_rect() -> Rect2:
	return Rect2(0.0, HEAD_H, SIDE, SIDE - HEAD_H - FOOT_H)


## Part de l'image de l'arbre qu'on garde (le rapport de la zone, centrée), sous les bandeaux de l'écran.
static func crop(img: Image, top: int) -> Image:
	var r := tree_rect()
	var h := img.get_height() - top
	var w := img.get_width()
	var want := r.size.x / r.size.y
	var cw := mini(w, int(h * want))
	var ch := mini(h, int(cw / want))
	var x := (w - cw) / 2
	var y := top + (h - ch) / 2
	return img.get_region(Rect2i(x, y, cw, ch))


func _draw() -> void:
	var bg: Color = Art.c("papier_sombre")
	draw_rect(Rect2(0, 0, SIDE, SIDE), bg)
	var tr_ := tree_rect()
	if _tex != null:
		draw_texture_rect(_tex, tr_, false)
	# Fondu de l'arbre vers l'en-tête et le pied.
	for i in 10:
		var a := 0.8 * (1.0 - i / 10.0)
		draw_rect(Rect2(0, tr_.position.y + i * 3, SIDE, 3), Color(bg, a))
		draw_rect(Rect2(0, tr_.end.y - (i + 1) * 3, SIDE, 3), Color(bg, a))
	var title: Font = UiTheme.font(true)
	var font: Font = UiTheme.font()
	draw_string(title, Vector2(MARGIN, 66), "Arborescence", HORIZONTAL_ALIGNMENT_LEFT, -1, 60, UiTheme.GOLD) # i18n: non (nom du jeu)
	draw_string(title, Vector2(MARGIN, 112), build_name, HORIZONTAL_ALIGNMENT_LEFT, SIDE - 2.0 * MARGIN, 40, UiTheme.INK)
	draw_string(font, Vector2(MARGIN, 138), caption, HORIZONTAL_ALIGNMENT_LEFT, SIDE - 2.0 * MARGIN, 24, UiTheme.SOFT)
	draw_line(Vector2(MARGIN, HEAD_H - 4.0), Vector2(SIDE - MARGIN, HEAD_H - 4.0), Color(UiTheme.GOLD, 0.45), 1.5)
	_draw_hero_card(tr_)
	# Pied : le code, à copier dans « Coller un code ».
	var fy := tr_.end.y
	draw_line(Vector2(MARGIN, fy + 4.0), Vector2(SIDE - MARGIN, fy + 4.0), Color(UiTheme.GOLD, 0.45), 1.5)
	draw_string(font, Vector2(MARGIN, fy + 34.0), Loc.t("Code du build"), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UiTheme.GOLD)
	draw_multiline_string(font, Vector2(MARGIN, fy + 66.0), code, HORIZONTAL_ALIGNMENT_LEFT, SIDE - 2.0 * MARGIN, 20, 6, UiTheme.SOFT, TextServer.BREAK_GRAPHEME_BOUND)


## Le héros du build dans un cadre en bas à gauche de l'arbre, avec son palier.
func _draw_hero_card(tr_: Rect2) -> void:
	if look.is_empty():
		return
	var r := Rect2(MARGIN, tr_.end.y - HERO_H - 24.0, HERO_W, HERO_H)
	draw_rect(r, Color(Art.c("papier_sombre"), 0.88))
	draw_rect(r, Color(UiTheme.GOLD, 0.5), false, 2.0)
	var font: Font = UiTheme.font()
	var base := r.end.y - 84.0
	TreeHero.draw_hero(self, Vector2(r.position.x + r.size.x * 0.5, base), r.size.y / 85.0, look)
	var palier := TreeHero.stage_name(TreeHero.palier(look))
	draw_string(font, Vector2(r.position.x, r.end.y - 22.0), palier, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, UiTheme.GOLD)

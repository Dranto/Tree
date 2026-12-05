## Pierre de sanctuaire effondré au pied de la ruine de chaque région (worldbuilding W5) : une pierre levée brisée qui porte, gravés, le signe des Porte-Graine et celui du gardien de la région, sa tête tombée dans l'herbe et un morceau de vasque fendue. La ruine se lit comme un ancien sanctuaire.
##
## Posée par main.gd devant le repère « ruine » de la région (data/regions/<id>.json › landmarks), dans le
## calque trié (main.actors_layer), sans obstacle. Le gardien de la région vaincu, le signe du gardien
## prend sa couleur et celui des Porte-Graine luit faiblement de sève, comme les pierres de la Graine.
## Dessin fixe : redessiné seulement quand l'état du gardien change. Aucun texte, aucun effet sur le jeu.
extends Node2D

const Regions = preload("res://scripts/regions.gd")
const Lieux = preload("res://scripts/world_art/lieux.gd")
const Gardiens = preload("res://scripts/world_art/gardiens_pierres.gd")
const Signe = preload("res://scripts/world_art/signe_porte_graine.gd")
const O = preload("res://scripts/world_art/outils.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")

## Écart (px du monde) entre le pied du repère « ruine » et la pierre, par région (le dessin de chaque
## ruine a sa largeur) ; côté : -1 la pierre penche vers la gauche.
const OFFSET := {"ronce": Vector2(-96, 30), "spore": Vector2(-70, 34), "seve": Vector2(-78, 30), "vent": Vector2(-88, 30),
	"aube": Vector2(-90, 34), "racine": Vector2(-84, 30)}
## Hauteur de la pierre brisée.
const H := 48.0

var region := ""
var defeated := false
var _check := 0.0


## Place de la pierre de la région : devant la ruine posée par la flore (même calcul que
## flora._spawn_landmarks), ou Vector2.INF si la région n'a pas de ruine.
static func spot(reg: String, flora) -> Vector2:
	for l in Regions.def(reg).get("landmarks", []):
		if str(l.get("kind", "")) != "ruine":
			continue
		var p := Regions.place(reg, l)
		if flora != null:
			# Le repère le plus proche de sa place prévue (la flore l'a écarté des buissons).
			var best := 200.0
			var near := p
			for t in flora.landmarks:
				if is_instance_valid(t) and t.position.distance_to(p) < best:
					best = t.position.distance_to(p)
					near = t.position
			p = near
		return p + OFFSET.get(reg, Vector2(-80, 30))
	return Vector2.INF


func _ready() -> void:
	defeated = _is_defeated()
	set_process(true)


func _is_defeated() -> bool:
	return bool(Game.flags.get(Regions.boss_flag(region), false))


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = 1.0
	var d := _is_defeated()
	if d != defeated:
		defeated = d
		queue_redraw()


func _draw() -> void:
	paint(self, region, defeated)


## La pierre brisée (pied en (0, 0)), sa tête couchée à droite, un morceau de vasque à gauche.
static func paint(ci: CanvasItem, reg: String, lit: bool) -> void:
	var st: Dictionary = Lieux.pierre(reg, lit)
	# Morceau de vasque fendue, à demi enfoui.
	var v := Vector2(-30, 6)
	O.part(ci, PackedVector2Array([v + Vector2(-12, 0), v + Vector2(-13, -8), v + Vector2(-2, -10), v + Vector2(2, -4), v + Vector2(-1, 1)]), st, 1.3, 1.0, 0.3)
	O.poly(ci, Ink.oval(v + Vector2(-6, -8), 6.0, 1.8, 10), Color(0.05, 0.04, 0.05, 0.8))
	# Tête tombée de la pierre : couchée dans l'herbe, cassure vers la pierre.
	var f := Vector2(26, 8)
	O.cast_shadow(ci, f, 34.0, 8.0, 0.28)
	O.part(ci, PackedVector2Array([f + Vector2(-16, 1), f + Vector2(-13, -6), f + Vector2(-9, -9), f + Vector2(-4, -6), f + Vector2(8, -10), f + Vector2(17, -6), f + Vector2(18, 1)]), st, 1.4, 1.0, 0.4)
	# La pierre brisée, qui penche.
	var w := 15.0
	var lean := -0.1
	O.cast_shadow(ci, Vector2.ZERO, w * 1.6, H, 0.32)
	var pts := PackedVector2Array([Vector2(-w * 0.55, 1), Vector2(-w * 0.6 + lean * H * 0.6, -H * 0.6), Vector2(-w * 0.5 + lean * H, -H),
		Vector2(-w * 0.15 + lean * H, -H + 6), Vector2(w * 0.1 + lean * H, -H - 3), Vector2(w * 0.3 + lean * H, -H + 5), Vector2(w * 0.55 + lean * H, -H + 1),
		Vector2(w * 0.6 + lean * H * 0.5, -H * 0.5), Vector2(w * 0.55, 1)])
	O.part(ci, pts, st, 1.6, 1.0, 0.45)
	# Gravés : le signe des Porte-Graine en haut, celui du gardien dessous.
	var top := Vector2(lean * H * 0.8, -H * 0.72)
	var dark := Color(st["ombre"].darkened(0.45), 0.9)
	if lit:
		Signe.glow(ci, top, 0.85, Art.mc("commun", "", "seve"), 0.55)
	else:
		Signe.draw(ci, top, 0.85, dark, 1.1)
	var g := Vector2(lean * H * 0.4, -H * 0.3)
	var col := Gardiens.color(reg) if lit else dark
	Gardiens.sigil(ci, reg, g, 4.6, col, 1.3)
	if lit:
		var tt := Lieux.touffe(reg)
		O.tuft(ci, Vector2(w * 0.45, 2), 10.0, tt[0], tt[1], 11)
		O.tuft(ci, f + Vector2(-14, 3), 8.0, tt[1], tt[0], 5)

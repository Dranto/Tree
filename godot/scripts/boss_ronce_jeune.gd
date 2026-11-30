## La Jeune Ronce, gardienne de la lisière du roncier (jalon Vitrine, lot G ; arène : guardian_arena.gd,
## réglée par data/regions/ronce.json › gardien). Une pousse de la Mère-Ronce : même dessin, plus petite
## (« scale » de l'arène), une seule phase d'environ une minute et demie, ses gestes à elle en moins
## ample (volée, fouet, racines ; ni invocation, ni étreinte, ni phase exaltée).
##
## Sur les seize premières mesures de ronce.wav (clip « approche » : huit mesures de montée, puis huit de
## batterie qui bouclent) :
##   - elle sort de terre pendant les premières mesures (l'arène la tient jusqu'à wake_bar) ;
##   - pendant la montée, elle attaque au gré de ses pauses (PHASES, plus lentes que sa mère) ;
##   - quand la batterie entre (mesure LOOP_BAR, celle où la boucle commence), une couronne d'épines
##     jaillit d'elle et sa partition prend la main : chaque attaque tombe sur son temps, et la batterie
##     lance des pouls et des aiguilles (DRUMS_POWER, plus doux que ceux de la Mère-Ronce) ; une onde
##     franche sur la première mesure de chaque phrase seulement.
## Sans morceau (son coupé, robots), même grille sur le temps du jeu (boss_sync.gd).
extends "res://scripts/boss_ronce.gd"

## Taille du dessin et du corps (la Mère-Ronce : 1).
const SCALE := 0.62
## Vie : environ la moitié de celle de sa mère (BossRonce.BASE_HP, HP_PER_LEVEL) : ~90 s pour un
## joueur, moitié moins pour le robot des boss (build tout en branche).
const YOUNG_BASE_HP := 450.0
const YOUNG_HP_PER_LEVEL := 150.0
## Ses coups blessent un peu moins que ceux de sa mère.
const YOUNG_DAMAGE := 0.8
const YOUNG_CONTACT := 10.0
## Pendant la montée du morceau : pauses entre deux attaques, ordre, ampleur.
const YOUNG_PHASES := {
	1: {"gap": 2.1, "order": ["volee", "racines", "fouets"], "thorns": 5, "volleys": 1, "roots": 2, "whips": 1, "minions": 0},
}
## Sa partition sur la boucle de batterie de l'approche (« approche_boucle », huit mesures : deux phrases).
const YOUNG_SCORE := {
	1: {"loop": "approche_boucle", "phrases": [
		{"coups": [[0, "volee"], [5, "fouets"], [10, "racines"], [13, "volee"]], "ondes": [0]},
		{"coups": [[0, "fouets"], [6, "volee"], [9, "racines"], [12, "fouets"]], "ondes": [0]},
	]},
}
const YOUNG_DRUMS_POWER := {
	1: {"ondes": [0], "pulse": 150.0, "roll": 0, "roll_grid": 4, "spark": 1, "spark_grid": 4, "prick": 0},
}
## Portée de son fouet (celui de sa mère : WHIP › length).
const YOUNG_WHIP := 200.0

## Vrai une fois la batterie entrée (la couronne d'épines a jailli).
var drums_in := false


func _setup() -> void:
	super._setup()
	body_scale = SCALE
	body_radius = RADIUS * SCALE
	base_hp = YOUNG_BASE_HP
	hp_per_level = YOUNG_HP_PER_LEVEL
	contact_damage = YOUNG_CONTACT
	phase_limits = []
	phases_cfg = YOUNG_PHASES
	drums_power = YOUNG_DRUMS_POWER
	whip_length = YOUNG_WHIP
	score = BossScore.new(self, YOUNG_SCORE, YOUNG_DRUMS_POWER, ANNOUNCE_BEATS, {"onde": WAVE["lead"], "pouls": PULSE["lead"], "piqure": PRICK["lead"]}, DRUMS)
	score.min_announce = MIN_ANNOUNCE


func _ready() -> void:
	super._ready()
	damage_scale *= YOUNG_DAMAGE
	var k = arena.get("sap_mult") if arena != null else null
	if k != null:
		xp_value *= float(k)


## Ni attaque nouvelle ni phase exaltée au New Game+.
func _exalt_setup() -> void:
	exalted = false


## Mesure où la boucle de batterie commence (« boucle_depuis » du clip de départ), -1 sans morceau.
func loop_bar() -> int:
	if sync == null:
		return -1
	var c: Dictionary = sync.data.get("clips", {}).get(sync.intro_clip, {})
	return int(c.get("boucle_depuis", sync.intro_bars))


## La partition ne mène qu'une fois la batterie entrée ; pendant la montée, les pauses de PHASES.
func on_music_grid() -> bool:
	if not super.on_music_grid():
		return false
	var lb := loop_bar()
	score.loop_bar = lb
	return sync.bars_now() >= float(lb) - 0.001


func _fight_step(delta: float) -> void:
	if not drums_in and on_music_grid():
		drums_in = true
		_drums_burst()
	super._fight_step(delta)


## La batterie entre : une couronne d'épines jaillit d'elle (comme sa mère sur le drop).
func _drums_burst() -> void:
	main.fx.shake(0.6)
	main.fx.ring(anchor, radius, 260.0, 0.6, Color(1.0, 0.45, 0.3, 0.85), 6.0)
	if Settings.reduce_effects:
		return
	for i in 16:
		var dir := Vector2.from_angle(TAU * i / 16.0 + 0.2)
		main.fx.mote(anchor + dir * radius * 0.7, dir * 520.0, 0.5, 3.5, Color(Art.ec("epine", "clair"), 0.95))

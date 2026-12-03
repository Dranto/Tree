## Planche des sprites de la surface : chaque chose que le jeu dessine en surface (héros, Flétris et élites,
## boss et leurs phases, formes guéries, faune, lieux, projectiles, décor), rendue une à une par les vrais
## dessins du code, sur fond transparent, plus un manifeste (manifeste.json) que tools/planche-sprites.py
## assemble en planche légendée, rangée par région. Scène et non script -s : autels et secrets lisent Game.
##   tools/godot.sh --xvfb --audio-driver Dummy res://tests/planche_sprites/scene.tscn -- --out=DOSSIER [--echelle=2]
extends Node

const Sortes = preload("res://tests/bestiaire/sortes.gd")
const Ink = preload("res://scripts/creature_art/ink.gd")
const Esprit = preload("res://scripts/creature_art/heros/esprit.gd")
const Vie = preload("res://scripts/world_life_vie.gd")
const Lieux = preload("res://scripts/world_art/lieux.gd")
const Projectile = preload("res://scripts/projectile.gd")
const Thorn = preload("res://scripts/enemy_thorn.gd")
const Feather = preload("res://scripts/vent_feather.gd")
const Blast = preload("res://scripts/enemy_blast.gd")
const Altar = preload("res://scripts/altar.gd")
const Compose = preload("res://scripts/world_bake/decor_compose.gd")
const Flora = preload("res://scripts/flora.gd")
const Finale = preload("res://scripts/boss_finale.gd")
const Exalte = preload("res://scripts/boss_art/exalte.gd")
const Sprites = preload("res://scripts/sprite_bake.gd")

const REGIONS := ["ronce", "spore", "vent", "seve", "aube", "racine"]
const NOM_REGION := {"commun": "Flétris communs", "ronce": "Ronce : le roncier", "spore": "Spore : le marais", "vent": "Vent : les hauts plateaux",
	"seve": "Sève : la vallée des sources", "aube": "Aube : les falaises de verre", "racine": "Racine : la forêt pétrifiée"}
const BRANCHE := {"ronce": "Ronce", "seve": "Sève", "racine": "Racine", "vent": "Vent", "spore": "Spore", "aube": "Aube"}
const FAUNE := {"pieride": "Piéride", "fauvette": "Fauvette", "coccinelle": "Coccinelle", "luciole": "Luciole", "rainette": "Rainette",
	"escargot": "Escargot", "alouette": "Alouette", "martinet": "Martinet", "lievre": "Lièvre", "grenouille": "Grenouille",
	"libellule": "Libellule", "triton": "Triton", "papillon_nacre": "Papillon nacré", "colombe": "Colombe", "pic": "Pic", "ecureuil": "Écureuil"}
const ARME := {"graine": "Graine", "echarde": "Écharde", "fouet": "Fouet", "ronce_vive": "Ronce vive", "spore_lobee": "Spore lobée", "dard": "Dard",
	"lame": "Lame", "bourrasque": "Bourrasque", "perle": "Perle", "rayon": "Rayon", "massue": "Massue"}
const TIR := {"graine": "Graine", "epine": "Épine (Volée)", "echarde": "Écharde", "ronce_vive": "Ronce vive", "eclat": "Éclat",
	"spore_lobee": "Spore lobée", "dard": "Dard", "lame": "Lame de vent", "perle": "Perle de sève"}
## Boss de région : dessin, nom, poses [libellé, options] ; « sol » : le dessin a un calque de sol à part.
const BOSS := {
	"ronce": {"art": "ronce/_mere_ronce", "nom": "La Mère-Ronce", "sol": true, "poses": [
		["phase 1", {"phase": 1}], ["phase 2", {"phase": 2}], ["phase 3", {"phase": 3}], ["endormie", {"sleep": true}],
		["vaincue", {"groupe": "vaincu"}]]},
	"spore": {"art": "spore/_amanite_mere", "nom": "L'Amanite-Mère", "poses": [
		["phase 1", {"t": 0.4}], ["nuages", {"t": 1.1, "attack": "nuages", "k": 0.85}],
		["phase 2, spirale", {"t": 2.0, "phase": 2, "lift": 1.0, "attack": "spirale", "k": 0.7}],
		["phase 3, onde", {"t": 0.7, "phase": 3, "lift": 1.0, "attack": "onde", "k": 0.9, "swell": 1.09}],
		["mort", {"t": 1.5, "phase": 3, "die": 0.5, "ash": 0.6}], ["endormie", "sleeper"], ["guérie", "healed"]]},
	"vent": {"art": "vent/_harfang", "nom": "Le Harfang de cendre", "poses": [
		["repos", {"t": 1.0, "flap": 0.3}], ["annonce", {"t": 1.0, "flap": 0.9, "k": 0.9, "bristle": 1.0}],
		["piqué", {"t": 1.0, "fold": 1.0, "dive": 1.0, "k": 1.0, "alt": 20.0}],
		["rage", {"t": 1.0, "flap": 1.25, "k": 1.0, "bristle": 1.0, "rage": 1.0}],
		["épuisé", {"t": 1.0, "flap": -0.45, "fold": 0.55, "tired": 1.0, "alt": 8.0, "rage": 0.5}],
		["endormi", {"t": 1.0, "sleep": 1.0}], ["guéri", {"t": 1.0, "gueri": true}]]},
	"seve": {"art": "seve/_saule_exsangue", "nom": "Le Saule exsangue", "poses": [
		["phase 1", {"t": 0.4}], ["rideau", {"t": 1.1, "attack": "rideau", "k": 0.85, "aim": 1.0}],
		["phase 2, siphon", {"t": 2.0, "phase": 2, "attack": "siphon", "k": 0.6, "stage": "frappe"}],
		["phase 3, graines", {"t": 0.7, "phase": 3, "attack": "graines", "k": 0.9}],
		["mort", {"t": 1.5, "phase": 3, "die": 0.5, "ash": 0.6}], ["endormi", "sleeper"], ["guéri", "healed"]]},
	"aube": {"art": "aube/_phalene", "nom": "La Phalène de verre", "poses": [
		["repos", {"t": 1.0, "beat": 0.2}], ["annonce", {"t": 1.0, "beat": 0.35, "open": 1.25, "glow": 1.0, "k": 1.0}],
		["rage", {"t": 1.0, "beat": 1.0, "glow": 0.5, "k": 1.0, "rage": 1.0}],
		["fêlée", {"t": 1.0, "beat": -0.3, "open": 0.7, "dk": 0.5, "crack": 0.7, "rage": 1.0}],
		["endormie", {"t": 1.0, "beat": -0.1, "open": 0.6, "sleep": 1.0, "alt": 10.0}], ["guérie", {"t": 1.0, "gueri": true}]]},
	"racine": {"art": "racine/_ancien", "nom": "L'Ancien pétrifié", "sol": true, "poses": [
		["phase 1", {"phase": 1}], ["phase 2", {"phase": 2}], ["phase 3", {"phase": 3}], ["endormi", {"sleep": true}],
		["vaincu", {"groupe": "vaincu"}]]},
}
## Pose de la phase exaltée (la plus forte de chaque boss).
const EXALTE := {"ronce": 2, "spore": 3, "vent": 3, "seve": 3, "aube": 2, "racine": 2}
const FINALE := [
	["phase 1", {"phase": 1}], ["phase 2, annonce", {"phase": 2, "k": 0.9, "lit": 3}],
	["seconde forme", {"phase": 3, "form": 1.0, "k": 0.8, "lit": 4, "lit2": 5}], ["mort", {"phase": 3, "form": 1.0, "die": 0.45}],
	["endormie", {"phase": 0, "wake": 0.0}],
]
const VRAIES := [["descente/_mycelium", "Le Mycélium (vraie forme de l'Amanite-Mère)"], ["descente/_nymphe", "La Nymphe (vraie forme de la Phalène)"],
	["descente/_rhizome", "Le Rhizome (vraie forme de la Mère-Ronce)"], ["descente/_harfang_terre", "Le Harfang terré (vraie forme du Harfang)"],
	["descente/_buveur", "Le Buveur de nappe (vraie forme du Saule)"], ["descente/_socle", "Le Socle (vraie forme de l'Ancien)"],
	["descente/_racine_fletrissure", "La Racine de la Flétrissure (fond)"]]
## Obstacles du semis de chaque région (en plus des objets composés de decor_compose.gd › LISIERES).
const SEMIS := {
	"ronce": [["DecorBramble", "Buisson d'épines", 1.0], ["DecorBush", "Fourré", 1.0]],
	"spore": [["marais:DecorMushroom", "Champignon", 1.0], ["marais:DecorPool", "Mare", 1.0], ["marais:DecorLog", "Tronc couché", 1.0], ["marais:DecorReeds", "Roseaux", 1.0]],
	"vent": [["plateau:Stone", "Pierre", 1.0]],
	"seve": [["vallee:Spring", "Source", 1.0], ["vallee:MossRock", "Rocher moussu", 1.0]],
	"aube": [["falaise:Crystals", "Cristaux", 1.0], ["falaise:Cliff", "Falaise", 1.0]],
	"racine": [["foret:GiantRoot", "Racine géante", 1.0], ["foret:Scree", "Éboulis", 1.0]],
}
const DECOR_NOM := {"arbre": "Arbre", "grand_arbre": "Grand arbre", "haie": "Haie", "buisson": "Buisson", "rocher": "Rocher", "muret": "Muret",
	"ruine": "Ruine", "champignon": "Champignon", "chapeau_geant": "Chapeau géant", "tronc": "Tronc", "roseaux": "Roseaux", "fougere": "Fougère",
	"Grass": "Herbes", "Twisted": "Arbre tordu", "Cairn": "Cairn", "Dolmen": "Dolmen", "Fern": "Fougère", "Cattail": "Massettes", "Liana": "Liane",
	"Willow": "Saule", "Shards": "Éclats", "Cluster": "Grappe de cristal", "Bleached": "Arbre blanchi", "Arch": "Arche", "Spire": "Aiguille",
	"Stump": "Souche", "RootArch": "Racine en arceau", "StoneTree": "Arbre de pierre", "Ancient": "Arbre de pierre géant"}

var S := 3.0
var SS := 2
var out := ""
var manifest := []
var n := 0


class FakePlayer extends Node2D:
	var radius := 10.0
	var invuln := 0.0


class FakeMain extends Node2D:
	var player: Node2D
	var flora = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--echelle="):
			S = float(a.substr(10))
	if out == "":
		out = ProjectSettings.globalize_path("user://planche_sprites")
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


## Rend un élément : fill(holder) remplit un Node2D dont l'origine est le pied de l'élément, à l'échelle du
## jeu (px du monde) ; l'image fait size px (planche), pied en anchor. Rognée au dessin puis enregistrée.
func shot(section: String, group: String, label: String, size: Vector2, anchor: Vector2, fill: Callable, extra := {}) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(size * SS)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var h := Node2D.new()
	h.position = anchor * SS
	h.scale = Vector2(S * SS, S * SS)
	vp.add_child(h)
	fill.call(h)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	img.convert(Image.FORMAT_RGBA8)
	if SS > 1:
		img.resize(int(size.x), int(size.y), Image.INTERPOLATE_LANCZOS)
	var box := img.get_used_rect()
	Ink.flash = 0.0
	Ink.ash = 0.0
	Ink.mono = false
	if box.size.x < 2 or box.size.y < 2:
		push_warning("planche : rien de dessiné pour %s / %s" % [section, label])
		return
	img = img.get_region(box.grow(2).intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	n += 1
	var file := "%04d.png" % n
	img.save_png(out.path_join(file))
	var e := {"file": file, "section": section, "group": group, "label": label}
	e.merge(extra)
	manifest.append(e)


## fill() pour un dessin statique : draw(ci) au moment du rendu.
static func paint(f: Callable) -> Callable:
	return func(h: Node2D): h.draw.connect(func(): f.call(h))


## Taille d'image pour un dessin de hauteur ht (px du jeu) : large et haute, pied aux 3/4.
## Large exprès : l'image est rognée au dessin ensuite (ailes levées, vol, aura).
func box_for(ht: float, wide := 3.4, tall := 2.8) -> Array:
	var sz := Vector2(maxf(ht * wide, 80.0), maxf(ht * tall, 80.0)) * S
	return [sz, Vector2(sz.x * 0.5, sz.y * 0.72)]


func creature(section: String, group: String, label: String, art, h: float, o: Dictionary, extra := {}) -> void:
	var b := box_for(h)
	await shot(section, group, label, b[0], b[1], paint(func(ci): art.draw(ci, Vector2.ZERO, h, o)), extra)


func _run() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	var meta := {"sections": {}, "or": Art.c("or").to_html(false), "echelle": S}
	for reg in ["commun"] + REGIONS:
		var r: String = reg if reg != "commun" else "ronce"
		var sol: Color = Art.MONDE.get(r, {}).get("fletri", {}).get("sol", Color("4a3a30"))
		meta["sections"][reg] = {"titre": NOM_REGION[reg], "sol": sol.to_html(false)}
	meta["sections"]["heros"] = {"titre": "Le Porte-Graine (l'Esprit masqué)", "sol": Color("4a4038").to_html(false)}
	meta["sections"]["finale"] = {"titre": "La Flétrissure (boss final)", "sol": Color("2a2224").to_html(false)}
	meta["sections"]["descente"] = {"titre": "Annexe, sous la surface : les vraies formes des gardiens (planche D du jalon 15)", "sol": Color("2e2a26").to_html(false)}
	await _heros()
	await _ennemis()
	for reg in REGIONS:
		await _boss(reg)
		await _vie(reg)
		await _lieux(reg)
		await _decor(reg)
	await _vie("commun")
	await _projectiles()
	await _finale()
	await _descente()
	meta["elements"] = manifest
	var f := FileAccess.open(out.path_join("manifeste.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(meta, "\t"))
	f.close()
	print("planche : %d éléments dans %s (%d s)" % [manifest.size(), out, (Time.get_ticks_msec() - t0) / 1000])
	get_tree().quit(0)


func _heros() -> void:
	var hh: float = Esprit.HEIGHT
	await creature("heros", "Héros selon le build", "Graine (début)", Esprit, hh, {"t": 0.4, "look": 0.25, "evol": 0.0})
	for br in BRANCHE:
		await creature("heros", "Héros selon le build", "Build %s, palier final" % BRANCHE[br], Esprit, hh, {"t": 0.4, "look": 0.25, "build": br, "evol": 1.0})
	await creature("heros", "Héros selon le build", "Hybride Ronce + Vent", Esprit, hh, {"t": 0.4, "look": 0.25, "voie": {"ronce": 0.6, "vent": 0.4}, "evol": 1.0})
	await creature("heros", "Héros selon le build", "Hybride Sève + Aube", Esprit, hh, {"t": 0.4, "look": 0.25, "voie": {"seve": 0.55, "aube": 0.45}, "evol": 1.0})
	await creature("heros", "Héros en mouvement", "Marche", Esprit, hh, {"t": 0.4, "build": "ronce", "evol": 0.6, "walk": 1.2, "moving": 1.0})
	await creature("heros", "Héros en mouvement", "Coup", Esprit, hh, {"t": 0.4, "build": "ronce", "evol": 0.6, "a": 0.5})
	await creature("heros", "Héros en mouvement", "Touché", Esprit, hh, {"t": 0.4, "build": "ronce", "evol": 0.6, "hit": 1.0})
	await creature("heros", "Héros en mouvement", "Sort", Esprit, hh, {"t": 0.4, "build": "seve", "evol": 0.6, "cast": 0.6})
	var dom := {"fouet": "ronce", "ronce_vive": "ronce", "echarde": "ronce", "perle": "seve", "massue": "racine", "lame": "vent", "bourrasque": "vent",
		"spore_lobee": "spore", "dard": "spore", "rayon": "aube", "graine": "ronce"}
	for f in ARME:
		await creature("heros", "Armes (au coup)", ARME[f], Esprit, hh, {"t": 0.4, "build": dom[f], "evol": 0.8, "forme": f, "a": 0.5})


func _ennemis() -> void:
	for k in Sortes.kinds():
		if k["script"] == null:
			continue
		var art = k["script"]
		var reg: String = k["region"]
		var ereg := reg if reg != "commun" else "ronce"
		var h: float = art.HEIGHT
		await creature(reg, "Flétris", k["nom"], art, h, {"t": 0.4, "look": 0.25})
		await creature(reg, "Flétris en action", k["nom"] + ", annonce", art, h, Sortes.pose("annonce", 0.8))
		# Élite : dessinée ×1,15, collier de la région et liseré d'or (comme enemy.gd › _draw_collar et sprite_tint).
		var eh := h * Sprites.ELITE_SCALE
		var draws := bool(Sprites._const(art, "DRAWS_ELITE", false))
		var neck: Vector2 = Sprites._const(art, "NECK", Vector2(0, -50))
		var rr: float = k["r"]
		if draws:
			await creature(reg, "Élites", k["nom"] + ", élite", art, eh, {"t": 0.4, "look": 0.25, "elite": true, "region": ereg})
		else:
			var b := box_for(eh)
			var elite_paint := func(ci: CanvasItem) -> void:
				art.draw(ci, Vector2.ZERO, eh, {"t": 0.4, "look": 0.25})
				_collar(ci, neck * eh / 100.0, rr, ereg)
			await shot(reg, "Élites", k["nom"] + ", élite", b[0], b[1], paint(elite_paint), {"outline": true})


func _collar(ci: CanvasItem, c: Vector2, radius: float, reg: String) -> void:
	var band: Color = Art.bc(reg, "clair") if Art.BESTIAIRE.has(reg) else Art.c("elite")
	var w := maxf(radius * 0.55, 6.0)
	var hh := maxf(radius * 0.18, 2.4)
	var gold := Art.c("or")
	var ring := Art.ellipse(c, w, hh, 18)
	ci.draw_colored_polygon(Art.ellipse(c + Vector2(0, 0.8), w + 1.6, hh + 1.6, 18), Art.bc("encre"))
	ci.draw_colored_polygon(ring, band)
	ring.append(ring[0])
	ci.draw_polyline(ring, gold, 1.4, true)
	for i in 3:
		ci.draw_circle(c + Vector2((i - 1) * w * 0.5, hh * 0.55), maxf(hh * 0.45, 1.3), gold)
	var g := c + Vector2(w * 0.15, hh * 0.9)
	var gs := maxf(radius * 0.14, 2.2)
	ci.draw_colored_polygon(PackedVector2Array([g + Vector2(0, -gs), g + Vector2(gs * 0.7, 0), g + Vector2(0, gs), g + Vector2(-gs * 0.7, 0)]), Art.c("elite"))


func _boss(reg: String) -> void:
	var d: Dictionary = BOSS[reg]
	var art = load("res://scripts/creature_art/%s.gd" % d["art"])
	var h: float = art.HEIGHT
	var g: String = "Boss : " + str(d["nom"])
	var b := box_for(h, 3.6, 3.0)
	for p in d["poses"]:
		var o = p[1]
		var f: Callable
		if o is String and o == "sleeper":
			f = paint(func(ci): art.draw_sleeper(ci, Vector2.ZERO, h, 0.5, true))
		elif o is String and o == "healed":
			f = paint(func(ci): art.draw_healed(ci, Vector2(0, -h * 0.3), 1.0, 0.5))
		elif d.get("sol", false) and not o.has("groupe"):
			f = paint(func(ci):
				var og: Dictionary = o.duplicate()
				og["groupe"] = "sol"
				art.draw(ci, Vector2.ZERO, h, og)
				art.draw(ci, Vector2.ZERO, h, o))
		else:
			f = paint(func(ci): art.draw(ci, Vector2.ZERO, h, o))
		await shot(reg, g, p[0], b[0], b[1], f)
	# Phase exaltée (New Game+, cycle 2 et plus) : la dernière phase avec la couronne de flammes d'encre.
	var last = d["poses"][EXALTE[reg]][1]
	await shot(reg, g, "exaltée (New Game+)", b[0] * 1.2, b[1] * 1.2, paint(func(ci):
		if d.get("sol", false):
			var og: Dictionary = last.duplicate()
			og["groupe"] = "sol"
			art.draw(ci, Vector2.ZERO, h, og)
		art.draw(ci, Vector2.ZERO, h, last)
		Exalte.aura(ci, Vector2(0, -h * 0.5), h * 0.5, 1.0, 0.6, 0.8)))


func _vie(reg: String) -> void:
	var g = Vie.script_of(reg, "gueri")
	if g != null:
		var names := {}
		for k in Sortes.kinds():
			names[k["id"]] = k["nom"]
		for id in g.FORMES:
			var fh: float = g.FORMES[id]["h"]
			var poses: Dictionary = g.FORMES[id]["poses"]
			var rest := "repos" if poses.has("repos") else "vol"
			await creature(reg, "Formes guéries (Flétris rendus à la vie)", names.get(id, id) + ", guéri", g, fh, Vie.pose_of(id, rest, 0, int(poses[rest])))
	var f = Vie.script_of(reg, "faune")
	if f != null:
		for id in f.FORMES:
			var fh: float = f.FORMES[id]["h"]
			var poses: Dictionary = f.FORMES[id]["poses"]
			for pose in poses:
				await creature(reg, "Faune", "%s, %s" % [FAUNE.get(id, id), pose], f, fh, Vie.pose_of(id, pose, 0, int(poses[pose])))


func _lieux(reg: String) -> void:
	var g := "Lieux"
	for st in [["fletri", false, "éteint"], ["ravive", true, "ravivé"]]:
		await shot(reg, g, "Sanctuaire, " + st[2], Vector2(320, 240) * S, Vector2(160, 150) * S, paint(func(ci):
			Lieux.sanctuary_stones(ci, reg, Vector2.ZERO, st[0], st[1], true)
			Lieux.sanctuary_center(ci, reg, Vector2.ZERO, st[0], st[1], 0.6)
			Lieux.sanctuary_stones(ci, reg, Vector2.ZERO, st[0], st[1], false)))
	await shot(reg, g, "Autel, éteint", Vector2(160, 130) * S, Vector2(80, 100) * S, paint(func(ci):
		Lieux.altar_table(ci, reg, Vector2.ZERO, false)))
	await shot(reg, g, "Autel, ravivé (greffe)", Vector2(160, 150) * S, Vector2(80, 120) * S, paint(func(ci):
		Lieux.altar(ci, reg, Vector2.ZERO, "ravive", 0.6)))
	for lit in [false, true]:
		await shot(reg, g, "Secret, " + ("ravivé" if lit else "enfoui"), Vector2(120, 110) * S, Vector2(60, 70) * S, func(hold: Node2D):
			var fm := FakeMain.new()
			fm.player = FakePlayer.new()
			fm.player.position = Vector2(4000, 0)
			fm.add_child(fm.player)
			hold.add_child(fm)
			var a = Altar.new()
			a.kind = "secret"
			a.region = reg
			a.id = "planche"
			a.main = fm
			hold.add_child(a)
			a.set_process(false)
			a.set_physics_process(false)
			a.active = lit
			a.t = 0.6
			fm.player.position = Vector2.ZERO
			a.queue_redraw())
	await shot(reg, g, "Cœur flétri", Vector2(360, 300) * S, Vector2(180, 220) * S, paint(func(ci):
		Lieux.heart(ci, reg, Vector2.ZERO, 1.0, false, 0.0, 0.6)))
	await shot(reg, g, "Cœur purifié", Vector2(360, 300) * S, Vector2(180, 220) * S, paint(func(ci):
		Lieux.heart(ci, reg, Vector2.ZERO, 1.0, true, 0.0, 0.6)))


## Un élément de décor (nœud du jeu) mort puis vivant, côte à côte dans la même image.
func _decor_node(sort: String, reg: String, size: float, alive: bool):
	var t
	if sort.begins_with("marais:") or sort.begins_with("Decor"):
		if sort.begins_with("Decor"):
			t = Flora.DecorBramble.new() if sort == "DecorBramble" else Flora.DecorBush.new()
		else:
			var s = load("res://scripts/decor_marais.gd")
			t = s.get_script_constant_map().get(sort.get_slice(":", 1)).new()
	else:
		t = Compose._make(sort, reg)
	if t == null:
		return null
	t.size = size
	t.tree_seed = 7
	if alive:
		t.alive = true
		t.leaf = 1.0
	if t.get("region") != null and t.get("region") is String:
		t.region = reg
	return t


func _decor(reg: String) -> void:
	var lis: Dictionary = Compose.LISIERES[reg]
	var sorts := []
	for key in ["bord", "grappe", "grand"]:
		for e in lis[key]:
			var sz: float = e[2] if key == "grand" else (e[1] + e[2]) * 0.5
			var found := false
			for s in sorts:
				if s[0] == e[0]:
					found = true
					s[1] = maxf(s[1], sz)
			if not found:
				sorts.append([e[0], sz, ""])
	var reperes := {}
	for k in lis["repere"]:
		var e: Array = lis["repere"][k]
		if not reperes.has(e[0]):
			reperes[e[0]] = true
			sorts.append([e[0], e[1], "repère"])
	for e in SEMIS.get(reg, []):
		sorts.append([e[0], e[2], e[1]])
	var seen := {}
	for s in sorts:
		var key := "%s@%.2f" % [s[0], s[1]]
		if seen.has(key):
			continue
		seen[key] = true
		var sort: String = s[0]
		var short := sort.get_slice(":", 1) if ":" in sort else sort
		var label: String = DECOR_NOM.get(short, s[2] if s[2] != "" and s[2] != "repère" else short)
		if s[2] == "repère":
			label += " (repère)"
		var ht: float = Compose.height_of(sort, s[1])
		if ht <= 0.0:
			ht = 60.0
		var wd := maxf(ht * 2.6, 90.0)
		await shot(reg, "Décor (flétri puis ravivé)", label, Vector2(wd * 2.0 + 40, ht * 1.5 + 60) * S, Vector2(wd * 0.5 + 10, ht * 1.2 + 30) * S, func(hold: Node2D):
			for i in 2:
				var t = _decor_node(sort, reg, s[1], i == 1)
				if t == null:
					return
				t.position = Vector2(i * (wd + 20), 0)
				hold.add_child(t)
				t.set_process(false))


func _projectiles() -> void:
	var g := "Projectiles du héros"
	for st in TIR:
		await shot("heros", g, TIR[st], Vector2(120, 80) * S, Vector2(60, 40) * S, paint(func(ci): Projectile.draw_shot(ci, st, Vector2.RIGHT, 7.0)))
	await shot("heros", g, "Tir renforcé", Vector2(120, 80) * S, Vector2(60, 40) * S, paint(func(ci): Projectile.draw_shot(ci, "graine", Vector2.RIGHT, 7.0, true)))
	var looks := [["", "ronce", "Épine d'os (Tireur d'épines)"], ["cendre", "commun", "Boule de cendre (Cracheur)"], ["verre", "aube", "Éclat de verre (Colosse de quartz)"]]
	for l in looks:
		await shot(l[1], "Projectiles des Flétris", l[2], Vector2(120, 80) * S, Vector2(70, 40) * S, func(hold: Node2D):
			var p = Thorn.new()
			p.look = l[0]
			hold.add_child(p)
			p.set_physics_process(false))
	await shot("vent", "Projectiles des Flétris", "Plume de cendre (Planeur)", Vector2(120, 80) * S, Vector2(60, 40) * S, func(hold: Node2D):
		var p = Feather.new()
		hold.add_child(p)
		p.set_physics_process(false))
	await shot("commun", "Projectiles des Flétris", "Poche de spores (Boursouflé, au sol)", Vector2(240, 160) * S, Vector2(120, 80) * S, func(hold: Node2D):
		var p = Blast.new()
		p.t = 0.6
		hold.add_child(p)
		p.set_physics_process(false)
		p.set_process(false)
		p.queue_redraw())


func _finale() -> void:
	var r := 100.0
	for p in FINALE:
		var o: Dictionary = p[1]
		await shot("finale", "La Flétrissure", p[0], Vector2(r * 5.6, r * 5.0) * S, Vector2(r * 2.8, r * 3.7) * S, paint(func(ci):
			Finale.draw_floor(ci, Vector2.ZERO, r, 0.8, int(o.get("phase", 1)), float(o.get("die", 0.0)), float(o.get("form", 0.0)))
			Finale.draw_colossus(ci, Vector2.ZERO, r, 0.8, int(o.get("phase", 1)), float(o.get("k", 0.0)), int(o.get("lit", -1)), float(o.get("die", 0.0)),
				float(o.get("wake", 1.0)), func(col): return col, int(o.get("lit2", -1)), float(o.get("form", 0.0)))))


func _descente() -> void:
	for v in VRAIES:
		var art = load("res://scripts/creature_art/%s.gd" % v[0])
		var h: float = art.HEIGHT
		var b := box_for(h, 4.4, 3.2)
		await shot("descente", "Vraies formes", v[1], b[0], b[1], paint(func(ci): art.draw(ci, Vector2.ZERO, h, {"t": 0.6})))

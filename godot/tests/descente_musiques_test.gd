## Musiques provisoires de la descente (jalon 15, tâche M ; tools/musiques-descente.py) :
##   - chaque vraie forme (mycelium, nymphe, rhizome, harfang_terre, buveur, socle, racine_fletrissure) a son
##     morceau dans assets/music/hand/<id>.json : intro (et approche quand la surface en a une), cinq boucles (cinq phases), quatre drops
##     (drop_n mène à la phase n + 1), fin ; tous ses fichiers existent et le flux se construit ;
##   - sa gamme est déclarée (audio.json › <id> › hand_track) et reprend celle du morceau d'Antoine dont il
##     part (même tonalité : aucun son ne sonne faux) ;
##   - les phases 4 et 5 sont des sections ajoutées, pas celles de la surface ;
##   - chaque étage a son ambiance (audio.json › humus, galeries, nappe, fond) dont les couches existent.
## Lancer : tools/godot.sh --headless -s res://tests/descente_musiques_test.gd
extends SceneTree

const BossTrack = preload("res://scripts/boss_track.gd")
const RegionAudio = preload("res://scripts/region_audio.gd")
const Harmony = preload("res://scripts/harmony.gd")

## Vraie forme -> région de surface dont elle reprend le morceau ("" : rendu propre, gamme donnée).
const FORMS := {
	"mycelium": "spore", "nymphe": "aube", "rhizome": "ronce", "harfang_terre": "vent",
	"buveur": "seve", "racine_fletrissure": "finale", "socle": "",
}
const ETAGES := ["humus", "galeries", "nappe", "fond"]

var failures := 0


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  ÉCHEC ", what)


func _initialize() -> void:
	for id in FORMS:
		_form(id, FORMS[id])
	_etages()
	print("RÉSULTAT : " + ("tout est bon" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _form(id: String, surface: String) -> void:
	print(id)
	var d := BossTrack.track_data(id)
	check(not d.is_empty(), "%s.json existe" % id)
	if d.is_empty():
		return
	var names: Array = BossTrack.clip_names(d)
	for need in ["intro", "drop_1", "drop_2", "drop_3", "drop_4", "fin"]:
		check(need in names, "%s : clip « %s »" % [id, need])
	var secs: Dictionary = d.get("sections", {})
	for n in range(1, 6):
		check(secs.has("boucle_%d" % n), "%s : boucle_%d (phase %d)" % [id, n, n])
	check(secs.has("boucle_4") and secs.has("boucle_5") and int(secs["boucle_4"]["mesures"][0]) > 1, "%s : phases 4 et 5 = sections ajoutées" % id)
	check(not secs.has("boucle_6"), "%s : cinq phases, pas six" % id)
	var stream := BossTrack.build_stream(d)
	check(stream != null, "%s : le flux interactif se construit (tous les .ogg sont là)" % id)
	var ht = RegionAudio.of(id).get("hand_track", {})
	check(ht is Dictionary and not ht.is_empty(), "audio.json › %s › hand_track déclarée" % id)
	if surface != "":
		var theirs = RegionAudio.of(surface).get("hand_track", {})
		check(ht.get("tonique") == theirs.get("tonique") and ht.get("mode") == theirs.get("mode"), "%s : même tonalité que le morceau de %s (%s %s)" % [id, surface, ht.get("tonique"), ht.get("mode")])
		var a: Array = Harmony.hand_track(id)["scale"].duplicate()
		var b: Array = Harmony.hand_track(surface)["scale"].duplicate()
		a.sort()
		b.sort()
		check(a == b, "%s : les bruitages s'accordent sur la même gamme" % id)
	else:
		check(ht.get("tonique") == "do" and ht.get("mode") == "eolien", "%s : do mineur (ancien-theme.mid d'Antoine)" % id)


func _etages() -> void:
	print("Ambiances d'étage")
	var styles := RegionAudio.all_music_styles()
	for id in ETAGES:
		check(styles.has(id), "audio.json › %s : musique d'étage" % id)
		if not styles.has(id):
			continue
		for layer in RegionAudio.music_layers(styles[id]):
			check(FileAccess.file_exists(RegionAudio.music_path(id, layer)), "%s : couche « %s » écrite" % [id, layer])
		for state in ["mort", "vif"]:
			check(FileAccess.file_exists("res://assets/ambience/%s_%s.wav" % [id, state]), "%s : nappe d'ambiance « %s » écrite" % [id, state])

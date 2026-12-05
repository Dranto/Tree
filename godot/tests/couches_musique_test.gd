## Test des morceaux faits main en couches (layered_track.gd) : le thème de l'écran titre et le Puits des étages.
##   - les deux morceaux sont complets : couches lues, toutes de la même longueur (intro + boucle, mesures
##     entières), gamme déclarée (audio.json › regions › <id> › hand_track) ;
##   - écran titre : le socle à la nouvelle partie, une couche par gardien vaincu, toutes au cycle 2,
##     la couche « puits » quand la partie reprend sous terre ; SaveGame.peek donne les gardiens vaincus ;
##   - étages : chaque étage nomme des couches du Puits, une de plus par étage ; le Puits est au temps de la
##     musique du code (80 BPM) et tient l'horloge des lois d'étage ;
##   - le lecteur joue pour de vrai : volumes des couches, fondu, horloge du morceau, arrêt ;
##   - un morceau absent ne joue pas (la musique du code garde la main).
## Lancer : tools/godot.sh --headless -s res://tests/couches_musique_test.gd
extends SceneTree

const LayeredTrack = preload("res://scripts/layered_track.gd")
const MusicSynth = preload("res://scripts/music_synth.gd")
const Harmony = preload("res://scripts/harmony.gd")
const GUARDIANS := ["ronce", "spore", "vent", "seve", "aube", "racine", "finale"]

var failures := 0


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  ÉCHEC ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var MusicScript = root.get_node("Music")
	var SaveScript = root.get_node("SaveGame")
	var EtagesScript = root.get_node("Etages")
	print("Morceaux complets")
	for id in ["titre", "puits"]:
		var data := LayeredTrack.data_of(id)
		check(not data.is_empty(), "%s : assets/music/hand/%s.json lu" % [id, id])
		if data.is_empty():
			continue
		var built := LayeredTrack.build(data)
		check(built.size() == 2, "%s : toutes les couches se chargent" % id)
		var want := (int(data["intro_mesures"]) + int(data["boucle_mesures"])) * LayeredTrack.bar_time(data)
		var bad: Array = []
		for nm in data["couches"]:
			var p: String = LayeredTrack.DIR + str(data["couches"][nm])
			var ogg := AudioStreamOggVorbis.load_from_file(p) if not ResourceLoader.exists(p) else load(p)
			if ogg == null or absf(ogg.get_length() - want) > 0.05:
				bad.append(nm)
		check(bad.is_empty(), "%s : chaque couche dure intro + boucle (%.2f s)%s" % [id, want, "" if bad.is_empty() else " : " + ", ".join(bad)])
		check(not Harmony.hand_track(id).is_empty(), "%s : gamme déclarée (hand_track)" % id)
	check(Harmony.hand_track("titre").get("mode", "") == "dorien" and Harmony.hand_track("puits").get("mode", "") == "phrygien", "titre en ré dorien, Puits en ré phrygien")

	print("Écran titre : couches gagnées")
	var names: Array = (LayeredTrack.data_of("titre").get("couches", {}) as Dictionary).keys()
	for g in GUARDIANS:
		check(g in names, "le titre a une couche « %s »" % g)
	check(MusicScript.title_layers({}, names).keys() == ["socle"], "nouvelle partie : le socle seul")
	var two: Dictionary = MusicScript.title_layers({"gardiens": ["ronce", "vent"], "cycle": 1}, names)
	check(two.has("ronce") and two.has("vent") and not two.has("spore") and two.has("socle"), "deux gardiens vaincus : leurs deux couches")
	var all: Dictionary = MusicScript.title_layers({"gardiens": [], "cycle": 2}, names)
	check(GUARDIANS.all(func(g): return all.has(g)) and not all.has("puits"), "cycle 2 : toutes les couches des gardiens")
	check(MusicScript.title_layers({"etage": 2}, names).has("puits"), "partie reprise sous terre : la couche du Puits")
	var won: Array = SaveScript._guardians_won({"ronce_boss_vaincu": true, "spore_boss_vaincu": false, "finale_vaincue": true, "autre": true})
	check(won == ["ronce", "finale"], "SaveGame.peek : gardiens vaincus d'après les drapeaux (%s)" % [won])

	print("Étages : le Puits")
	var puits: Array = (LayeredTrack.data_of("puits").get("couches", {}) as Dictionary).keys()
	var etages: Dictionary = EtagesScript.load_data()
	check(str(EtagesScript.resolve(etages, "musique_couches", "", 1)) == "puits", "les étages jouent le Puits")
	var prev := 0
	var ok_layers := true
	for n in range(1, 5):
		var c: Array = EtagesScript.resolve(etages, "couches", [], n)
		ok_layers = ok_layers and c.size() == prev + 1 and c.all(func(x): return x in puits)
		prev = c.size()
	check(ok_layers, "une couche du Puits de plus à chaque étage, toutes présentes")

	print("Lecteur")
	var track = LayeredTrack.new()
	root.add_child(track)
	check(not track.play("absent_essai", {"socle": 1.0}) and not track.active(), "morceau absent : rien ne joue")
	check(track.play("puits", {"socle": 1.0}, false, 30.0), "le Puits part")
	check(track.keeps_grid(MusicSynth.CHORD_TIME / 4.0, int(round(MusicScript.LOOP / (MusicSynth.CHORD_TIME / 4.0)))), "le Puits tient l'horloge de la musique du code")
	check(absf(track.song_time() - 30.0) < 0.3, "parti où en était l'horloge (%.2f s)" % track.song_time())
	await _frames(30)
	var vol: Dictionary = {}
	for nm in track.layers:
		vol[nm] = track.stream.get_sync_stream_volume(int(track.layers[nm]))
	check(vol["socle"] > -6.0 and vol["fond"] <= LayeredTrack.SILENT_DB + 0.1, "socle entendu, fond muet (%s)" % [vol])
	check(track.player.playing and track.level() > 0.0, "le morceau monte")
	track.set_gains({"socle": 1.0, "fond": 1.0})
	track.settle()
	check(track.stream.get_sync_stream_volume(int(track.layers["fond"])) > -1.0, "une couche gagnée monte")
	track.stop()
	track.master = 0.01
	await _frames(10)
	check(track.track_id == "" and not track.player.playing, "arrêt après le fondu")
	track.queue_free()
	quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame

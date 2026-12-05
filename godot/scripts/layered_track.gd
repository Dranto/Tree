## Morceaux faits main en couches (écran titre, étages) : toutes les pistes partent ensemble et restent en phase, chacune monte ou se tait selon la partie.
##
## Fichiers (tools/couches.sh) : assets/music/hand/<id>.json et assets/music/hand/<id>/<couche>.ogg.
## Chaque ogg = l'intro (jouée une fois) puis la boucle, toutes de la même longueur : l'ogg reboucle sur
## sa boucle (loop_offset) à l'échantillon près. Les couches sont mêlées par un AudioStreamSynchronized :
## une seule lecture, aucune dérive entre les pistes ; le volume de chacune suit set_gains en douceur.
## Format du .json et de la fiche : data/README.md › Son (docs/data/son.md).
extends Node

const DIR := "res://assets/music/hand/"
const BUS := "Musique" # i18n: non (bus audio)
const SILENT_DB := -60.0
## Vitesse (part par seconde) à laquelle une couche monte ou se tait.
const LAYER_FADE := 0.25
## Fondu (part par seconde) du morceau entier quand il part ou qu'on le quitte.
const TRACK_FADE := 0.5

## Morceau en cours ("" : aucun) et ses couches : nom -> index dans le flux.
var track_id := ""
var layers: Dictionary = {}
var player: AudioStreamPlayer
var stream: AudioStreamSynchronized
## Volume visé et actuel de chaque couche (0 à 1), et du morceau entier.
var targets: Dictionary = {}
var gains: Dictionary = {}
var master := 0.0
var master_target := 0.0
## Volume extérieur posé par music.gd à chaque pas (duck, morceau de boss qui prend la place).
var outer := 1.0
var dir := DIR
## Instant (µs, horloge réelle) où le premier échantillon du morceau est sorti : l'horloge du morceau.
var _t0_us := 0
static var _cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = AudioStreamPlayer.new()
	player.bus = BUS if AudioServer.get_bus_index(BUS) >= 0 else "Master"
	add_child(player)


## Données du morceau « id » ({} sans fichier ou sans couche lisible).
static func data_of(id: String, from := DIR) -> Dictionary:
	var key := from + id
	if _cache.has(key):
		return _cache[key]
	var out := {}
	var path := from + id + ".json"
	if id != "" and FileAccess.file_exists(path):
		var d = JSON.parse_string(FileAccess.get_file_as_string(path))
		if d is Dictionary and d.get("couches") is Dictionary and not (d["couches"] as Dictionary).is_empty():
			out = d
	_cache[key] = out
	return out


## Vrai si le morceau « id » existe en couches.
static func has_track(id: String, from := DIR) -> bool:
	return not data_of(id, from).is_empty()


## Durée (s) d'une mesure du morceau.
static func bar_time(data: Dictionary) -> float:
	return 60.0 / float(data.get("bpm", 120.0)) * float(data.get("bar_beats", 4))


## Flux synchronisé du morceau : une piste par couche, chacune bouclée sur sa boucle.
static func build(data: Dictionary, from := DIR) -> Array:
	var bar := bar_time(data)
	var couches: Dictionary = data["couches"]
	var s := AudioStreamSynchronized.new()
	var names: Array = couches.keys()
	names.sort()
	s.stream_count = names.size()
	for i in names.size():
		var p: String = from + str(couches[names[i]])
		var ogg: AudioStreamOggVorbis = null
		if ResourceLoader.exists(p):
			ogg = load(p) as AudioStreamOggVorbis
		elif FileAccess.file_exists(p):
			ogg = AudioStreamOggVorbis.load_from_file(p)
		if ogg == null:
			push_warning("Morceau en couches : %s manquant" % p)
			return []
		ogg = ogg.duplicate()
		ogg.bpm = float(data.get("bpm", 120.0))
		ogg.bar_beats = int(data.get("bar_beats", 4))
		ogg.loop = true
		ogg.beat_count = (int(data.get("intro_mesures", 0)) + int(data.get("boucle_mesures", 0))) * ogg.bar_beats
		ogg.loop_offset = float(data.get("intro_mesures", 0)) * bar
		s.set_sync_stream(i, ogg)
		s.set_sync_stream_volume(i, SILENT_DB)
	return [s, names]


## Joue le morceau « id » (s'il n'est pas déjà en cours) avec les couches de « want » (nom -> 0 à 1) ;
## « id » vide, ou un morceau absent : ce qui joue s'éteint. Rend vrai si le morceau joue.
## instant : le morceau part à plein volume (écran titre : son intro tient lieu de fondu).
## start_at : où partir dans le morceau (s), pour reprendre l'horloge qui tourne déjà (étages).
func play(id: String, want: Dictionary, instant := false, start_at := 0.0) -> bool:
	if id != track_id or stream == null:
		var data := data_of(id, dir)
		if data.is_empty():
			stop()
			return false
		var built := build(data, dir)
		if built.is_empty():
			stop()
			return false
		player.stop()
		stream = built[0]
		layers.clear()
		gains.clear()
		for i in (built[1] as Array).size():
			layers[built[1][i]] = i
			gains[built[1][i]] = 0.0
		track_id = id
		master = 1.0 if instant else 0.0
		player.stream = stream
		player.volume_db = SILENT_DB
		set_gains(want)
		# Au départ, les couches voulues sont déjà là : seul le morceau entier monte.
		for nm in targets:
			gains[nm] = targets[nm]
		master_target = 1.0
		_apply()
		player.play(start_at)
		_t0_us = Time.get_ticks_usec() + int((AudioServer.get_time_to_next_mix() + AudioServer.get_output_latency() - start_at) * 1e6)
		return true
	master_target = 1.0
	set_gains(want)
	return true


## Couches voulues (nom -> 0 à 1) ; une couche absente du dictionnaire se tait.
func set_gains(want: Dictionary) -> void:
	targets.clear()
	for nm in layers:
		targets[nm] = clampf(float(want.get(nm, 0.0)), 0.0, 1.0)


## Pose tout de suite les volumes visés (premier écran, tests).
func settle() -> void:
	master = master_target
	for nm in targets:
		gains[nm] = targets[nm]
	_apply()


## Le morceau s'éteint en douceur, puis s'arrête.
func stop() -> void:
	master_target = 0.0


## Temps (s) écoulé dans le morceau depuis son départ, boucle repliée : intro une fois, puis la boucle.
## Sur l'horloge réelle (le ralenti du jeu ne la touche pas), comme le son.
func song_time() -> float:
	var data := data_of(track_id, dir)
	if data.is_empty():
		return 0.0
	var t := maxf(0.0, (Time.get_ticks_usec() - _t0_us) / 1e6)
	var bar := bar_time(data)
	var intro := float(data.get("intro_mesures", 0)) * bar
	var loop := float(data.get("boucle_mesures", 0)) * bar
	if t < intro or loop <= 0.0:
		return t
	return intro + fposmod(t - intro, loop)


## Vrai si le morceau peut tenir l'horloge des couches du code (music.gd › clock) : même temps
## (« beat » s par temps) et une intro d'un nombre entier de boucles du code (« per_loop » temps).
func keeps_grid(beat: float, per_loop: int) -> bool:
	var data := data_of(track_id, dir)
	if data.is_empty() or not active():
		return false
	var beats := int(data.get("bar_beats", 4))
	var ok_tempo := absf(60.0 / float(data.get("bpm", 0.0)) - beat) < 0.0005
	var intro_beats := int(data.get("intro_mesures", 0)) * beats
	var loop_beats := int(data.get("boucle_mesures", 0)) * beats
	return ok_tempo and intro_beats % per_loop == 0 and loop_beats % per_loop == 0


func active() -> bool:
	return track_id != "" and master_target > 0.0


## Part du morceau dans la musique (0 à 1) : la musique du monde se tait d'autant (music.gd).
func level() -> float:
	return master if track_id != "" else 0.0


func _process(delta: float) -> void:
	if track_id == "":
		return
	master = move_toward(master, master_target, TRACK_FADE * delta)
	for nm in gains:
		gains[nm] = move_toward(float(gains[nm]), float(targets.get(nm, 0.0)), LAYER_FADE * delta)
	if master <= 0.0 and master_target <= 0.0:
		player.stop()
		stream = null
		player.stream = null
		track_id = ""
		layers.clear()
		return
	_apply()


## Volumes : chaque couche à puissance constante, le tout sous « outer » (duck de music.gd).
func _apply() -> void:
	if stream == null:
		return
	for nm in layers:
		stream.set_sync_stream_volume(int(layers[nm]), _db(sin(float(gains[nm]) * PI / 2.0)))
	player.volume_db = _db(sin(master * PI / 2.0) * outer)


static func _db(lin: float) -> float:
	return SILENT_DB if lin < 0.001 else maxf(SILENT_DB, linear_to_db(lin))

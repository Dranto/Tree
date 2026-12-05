## Trouvaille « La graine noyée » (étage III, la nappe) : une graine que la marée porte de chambre en chambre et laisse échouée à chaque marée basse, chaque fois ailleurs ; on ne l'attrape qu'échouée.
##
## Entrée (etages.json › etages › 3 › curiosites) : « echoue » (chambres où elle peut s'échouer, dans
## l'ordre du tour de l'étage ; les chambres des gardiens et de l'épreuve sont laissées de côté), la place
## (« chambre » : puits) ne sert qu'à la poser. Le trajet suit l'horloge de la marée (Maree.cycle()) :
## échouée autour de chaque marée basse au bord d'un îlot de la chambre suivante du tour (un îlot tiré
## à chaque marée), elle flotte le reste du temps en longeant les murs des chambres et les couloirs du
## tour, toujours dans le même sens : on apprend à l'attendre. À la toucher échouée, elle est prise.
## Aucun texte : une graine pâle qui luit, des rides là où elle flotte.
extends Curiosite

## Demi-largeur (en part d'une marée) de la fenêtre où elle reste échouée autour de chaque marée basse.
const ECHOUE := 0.17
## L'attraper : distance au héros.
const PRISE := 38.0
## Distance au mur où elle longe une chambre.
const BORD := 48.0
## Écart au bord d'un îlot où elle s'échoue (sur la berge, au sec à marée basse, noyée à marée haute).
const BERGE := 22.0
## Le dessin ne s'anime que si le héros est à moins de cette distance.
const VUE := 1100.0

## Chambres du tour de l'étage (ids, dans l'ordre des angles autour du puits) et celles où elle s'échoue.
var ring: Array = []
var stops: Array = []
## Places d'échouage par chambre : id → [Vector2].
var spots := {}
## État : échouée (et à quelle marée), ou flottante.
var stranded := false
var tide_index := 0
var _path := PackedVector2Array()
var _path_len := PackedFloat32Array()
var _path_for := -999
var _ripple_t := 0.0
var _map


func setup() -> void:
	_map = main.get("etage_map") if main != null else null
	var law = Maree.law()
	if _map == null or law == null:
		return
	# Le tour : les chambres rangées par angle autour du puits.
	var rooms: Array = _map.rooms.filter(func(rm): return rm["kind"] == "chambre")
	var origin: Vector2 = _map.room("puits").get("pos", Vector2.ZERO)
	rooms.sort_custom(func(a, b): return (a["pos"] - origin).angle() < (b["pos"] - origin).angle())
	ring = rooms.map(func(rm): return str(rm["id"]))
	for id_ in data.get("echoue", []):
		if str(id_) in ring:
			stops.append(str(id_))
	stops.sort_custom(func(a, b): return ring.find(a) < ring.find(b))
	# Places d'échouage : la berge des petits îlots de chaque chambre, côté mur, loin des cuvettes.
	for rid in stops:
		var rm: Dictionary = _map.room(rid)
		var list: Array = []
		for s in law.shapes:
			if s["kind"] != "ilot" or s.get("main", false) or str(s.get("room", "")) != rid:
				continue
			for k in 8:
				var dir: Vector2 = (s["pos"] - rm["pos"]).normalized().rotated(PI * 0.25 * k)
				var q: Vector2 = s["pos"] + dir * (s["r"] + BERGE)
				if _map.keep_inside(q, 24.0) == q and _clear_of_hollows(law, q) and _shore(law, q):
					list.append(q)
					break
		if not list.is_empty():
			spots[rid] = list
	stops = stops.filter(func(rid): return spots.has(rid))
	_follow(true)


## Berge : au sec à la marée basse ordinaire, sous l'eau à marée haute (marge de part et d'autre).
func _shore(law, q: Vector2) -> bool:
	var h: float = law.ground(q)
	return h > float(law.cfg.get("basse", 0.18)) + 0.05 and h < float(law.cfg.get("haute", 0.8)) - 0.05


func _clear_of_hollows(law, q: Vector2) -> bool:
	for h in law.hollows:
		if q.distance_to(h["pos"]) < h["r"] + 40.0:
			return false
	return true


func tick(delta: float, dist: float) -> void:
	if stops.is_empty() or Maree.law() == null:
		return
	_follow(false)
	var p = main.player
	if stranded and p != null and p.hp > 0.0 and p.position.distance_to(position) < PRISE:
		solve(position)
		return
	if dist < VUE:
		Redessin.une_fois(self)
		_ripple_t -= delta
		if not stranded and _ripple_t <= 0.0 and Maree.flooded(position):
			_ripple_t = 0.7
			Maree.ripple(position, 0.3)


## Place de la graine selon l'horloge de la marée : échouée autour des basses, flottante entre deux.
func _follow(_first: bool) -> void:
	var x := Maree.cycle() + ECHOUE
	var j := int(floor(x))
	var local := x - j
	if local < ECHOUE * 2.0:
		tide_index = j
		position = spot_of(j)
		# Une vraie forme qui tient la marée haute la laisse flotter sur place.
		stranded = Maree.depth(position) <= 0.0
		return
	stranded = false
	if _path_for != j:
		_build_path(spot_of(j), spot_of(j + 1), stop_of(j), stop_of(j + 1))
		_path_for = j
	var k := (local - ECHOUE * 2.0) / (1.0 - ECHOUE * 2.0)
	position = _along(Anim.ease_in_out(k))


## Chambre où elle s'échoue à la marée n : la suivante du tour à chaque marée.
func stop_of(n: int) -> String:
	return stops[posmod(n, stops.size())]


## Place d'échouage à la marée n : un îlot de sa chambre, tiré pour cette marée.
func spot_of(n: int) -> Vector2:
	var list: Array = spots[stop_of(n)]
	return list[posmod(hash([id, n]), list.size())]


## Trajet d'une chambre à la suivante du tour : vers le mur, le long du mur jusqu'au couloir, le couloir,
## puis de même dans chaque chambre traversée jusqu'à la place d'échouage.
func _build_path(from: Vector2, to: Vector2, a: String, b: String) -> void:
	var pts := PackedVector2Array([from])
	var i := ring.find(a)
	var cur := a
	var enter_angle: float = (from - _map.room(a)["pos"]).angle()
	while true:
		var rm: Dictionary = _map.room(cur)
		var c: Vector2 = rm["pos"]
		var rr: float = rm["r"] - BORD
		if cur == b:
			var end_angle: float = (to - c).angle()
			_arc(pts, c, rr, enter_angle, end_angle)
			pts.append(to)
			break
		var nxt: String = ring[(i + 1) % ring.size()]
		var nc: Vector2 = _map.room(nxt)["pos"]
		var out_angle: float = (nc - c).angle()
		_arc(pts, c, rr, enter_angle, out_angle)
		var nr: float = _map.room(nxt)["r"] - BORD
		pts.append(nc + (c - nc).normalized() * nr)
		enter_angle = (c - nc).angle()
		cur = nxt
		i += 1
		if i > ring.size() * 2:
			break
	_path = pts
	_path_len = PackedFloat32Array([0.0])
	for k in range(1, pts.size()):
		_path_len.append(_path_len[k - 1] + pts[k - 1].distance_to(pts[k]))


func _arc(pts: PackedVector2Array, c: Vector2, rr: float, a0: float, a1: float) -> void:
	var da := wrapf(a1 - a0, -PI, PI)
	var n := maxi(1, int(ceil(absf(da) / 0.2)))
	for k in range(n + 1):
		pts.append(c + Vector2.from_angle(a0 + da * k / n) * rr)


func _along(k: float) -> Vector2:
	if _path.size() < 2:
		return position
	var want := clampf(k, 0.0, 1.0) * _path_len[_path_len.size() - 1]
	for i in range(1, _path.size()):
		if _path_len[i] >= want:
			var seg := _path_len[i] - _path_len[i - 1]
			var u := 0.0 if seg <= 0.0 else (want - _path_len[i - 1]) / seg
			return _path[i - 1].lerp(_path[i], u)
	return _path[_path.size() - 1]


func restore() -> void:
	visible = false


func on_solved() -> void:
	visible = false


# --- Dessin ---

func _pal(k: String) -> Color:
	return Art.etc(str(_map.palette) if _map != null else "nappe", k)


## La graine : une amande pâle à la coque striée, un germe recourbé ; échouée, couchée dans la vase et
## luisante ; flottante, à demi dans l'eau, qui tourne doucement.
func _draw() -> void:
	if done or stops.is_empty():
		return
	var wet := 0.0 if stranded else 1.0
	var a := 0.4 * sin(t * 0.8) * wet + (0.0 if wet > 0.0 else -0.5)
	var bob := Vector2(0.0, sin(t * 2.0) * 1.5 * wet)
	var k := 0.6 + 0.4 * sin(t * (3.0 if stranded else 1.4))
	draw_circle(bob, 22.0, Color(_pal("lueur"), (0.12 if stranded else 0.06) * k))
	if stranded:
		draw_colored_polygon(_almond(Vector2(2.0, 5.0), 14.0, 8.5, a), Color(0.02, 0.03, 0.04, 0.35))
	var body := _almond(bob, 13.0, 8.0, a)
	draw_colored_polygon(body, _pal("pale").lerp(_pal("mousse_clair"), 0.3))
	var d := Vector2.from_angle(a)
	var n := d.orthogonal()
	for s in [-0.45, 0.0, 0.45]:
		draw_line(bob - d * 9.0 + n * s * 6.5, bob + d * 9.0 + n * s * 6.5, Color(_pal("trait"), 0.35), 1.0, true)
	draw_polyline(body + PackedVector2Array([body[0]]), Color(_pal("trait"), 0.85), 1.4, true)
	# Le germe, recourbé, qui sort de la pointe.
	var tip := bob + d * 13.0
	var sprout := PackedVector2Array([tip, tip + d * 5.0 - n * 2.5, tip + d * 6.5 - n * 8.0, tip + d * 3.0 - n * 11.0])
	draw_polyline(sprout, Color(_pal("mousse_clair"), 0.95), 1.8, true)
	draw_circle(bob - d * 4.0 - n * 2.5, 2.0, Color(_pal("eau_reflet"), 0.7))
	if not stranded:
		# À demi dans l'eau : la ligne de flottaison.
		draw_line(bob + Vector2(-17.0, 4.0), bob + Vector2(17.0, 4.0), Color(_pal("eau_reflet"), 0.45), 1.2, true)


static func _almond(c: Vector2, l: float, w: float, a: float) -> PackedVector2Array:
	var d := Vector2.from_angle(a)
	var n := d.orthogonal()
	var pts := PackedVector2Array()
	for i in 16:
		var u := TAU * i / 16.0
		var x := cos(u)
		var y := sin(u) * (1.0 - 0.25 * x)
		pts.append(c + d * x * l + n * y * w)
	return pts

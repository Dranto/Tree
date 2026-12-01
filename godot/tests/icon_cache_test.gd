## Test des médaillons cuits de l'interface (scripts/icon_cache.gd) : un médaillon tiré du cache doit
## donner, à l'arrondi près, les mêmes pixels que le même médaillon dessiné en direct, à l'échelle 1 et
## à une échelle d'écran quelconque (fenêtre agrandie), sur un décalage d'une fraction de pixel.
## Rendu réel : tools/godot.sh --xvfb -s res://tests/icon_cache_test.gd
extends SceneTree

const IconCache = preload("res://scripts/icon_cache.gd")
const Art = preload("res://scripts/art.gd")
## Écart toléré par canal (sur 255) : passage en alpha droit et retour, en 8 bits.
const TOLERANCE := 6
## Pixels tolérés au-delà de TOLERANCE, par cas (cinq médaillons, ~20 000 pixels).
const MAX_PIXELS := 8
const IDS := ["fouet", "racines", "attaque_graine", "vie", "nova"]

var failures := 0


class Board extends Control:
	var cached := false
	var origin := Vector2.ZERO

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.1, 0.08))
		for i in IDS.size():
			var r := Rect2(origin + Vector2(i * 80.0 + 0.37 * i, 13.6), Vector2(56.0 + i * 2.5, 56.0 + i * 2.5))
			if cached:
				IconCache.badge(self, IDS[i], r)
			else:
				Art.icon_badge(self, IDS[i], r)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for k in [1.0, 1.5, 0.8]:
		await _case(k)
	if IconCache.baked == 0:
		printerr("ÉCHEC : aucun médaillon cuit")
		failures += 1
	print("icon_cache_test : %s" % ("OK" if failures == 0 else "%d échec(s)" % failures))
	quit(1 if failures > 0 else 0)


func _case(k: float) -> void:
	var layer := CanvasLayer.new()
	layer.scale = Vector2(k, k)
	root.add_child(layer)
	var a := Board.new()
	a.size = Vector2(440, 100)
	a.position = Vector2(10.25, 10.5)
	var b := Board.new()
	b.cached = true
	b.size = a.size
	b.position = a.position + Vector2(0, 120)
	layer.add_child(a)
	layer.add_child(b)
	for i in 8:
		await process_frame
	b.queue_redraw()
	for i in 3:
		await process_frame
	var img := root.get_texture().get_image()
	var worst := 0
	var diff := 0
	var oy := roundi(120.0 * k)
	var x0 := int(floor(a.position.x * k))
	var y0 := int(floor(a.position.y * k))
	for y in range(y0, y0 + int(a.size.y * k)):
		for x in range(x0, x0 + int(a.size.x * k)):
			if x >= img.get_width() or y + oy >= img.get_height():
				continue
			var ca := img.get_pixel(x, y)
			var cb := img.get_pixel(x, y + oy)
			var d := roundi(maxf(maxf(absf(ca.r - cb.r), absf(ca.g - cb.g)), absf(ca.b - cb.b)) * 255.0)
			worst = maxi(worst, d)
			if d > TOLERANCE:
				diff += 1
	# Quelques pixels isolés peuvent différer (décalage sous le pixel arrondi au 1/1024 dans la clé).
	if diff > MAX_PIXELS:
		printerr("ÉCHEC : échelle %.2f, %d pixels à plus de %d/255 (pire %d)" % [k, diff, TOLERANCE, worst])
		failures += 1
	else:
		print("échelle %.2f : %d pixels à plus de %d/255 (pire %d)" % [k, diff, TOLERANCE, worst])
	layer.queue_free()
	await process_frame

## Grille spatiale : range les Flétris par cases pour ne tester que les voisins proches
## (collisions des graines, séparation, zones de dégâts) au lieu de toutes les paires.
## Reconstruite à chaque pas de jeu ; l'ordre des résultats est stable (ordre d'insertion),
## pour que deux parties avec la même graine restent identiques.
extends RefCounted

## Côté d'une case : plus grand que le plus gros Flétri (diamètre 50).
const CELL := 64.0

var cells: Dictionary = {}  # clé entière de la case -> Array

## Clé d'une case : entière (plus rapide à hacher qu'un Vector2i), x et y décalés pour rester positifs.
const KEY_OFF := 1 << 15
const KEY_ROW := 1 << 16


func clear() -> void:
	cells.clear()


func _key(p: Vector2) -> int:
	return (floori(p.x / CELL) + KEY_OFF) * KEY_ROW + floori(p.y / CELL) + KEY_OFF


func insert(item, p: Vector2) -> void:
	var k := _key(p)
	var list = cells.get(k)
	if list == null:
		cells[k] = [item]
	else:
		list.append(item)


## Tous les éléments rangés dans les cases que touche le disque (centre, rayon).
## À l'appelant de vérifier la distance exacte.
func query(center: Vector2, radius: float) -> Array:
	var out: Array = []
	var a := center - Vector2(radius, radius)
	var b := center + Vector2(radius, radius)
	var ax := floori(a.x / CELL)
	var ay := floori(a.y / CELL)
	var bx := floori(b.x / CELL)
	var by := floori(b.y / CELL)
	for y in range(ay, by + 1):
		for x in range(ax, bx + 1):
			var list = cells.get((x + KEY_OFF) * KEY_ROW + y + KEY_OFF)
			if list != null:
				out.append_array(list)
	return out

## Éléments dessinés de l'interface en jeu : emplacement de compétence, barre de vie et repères du coin.
## Tout est vectoriel (charte graphique : Art, Anim) ; hud.gd les assemble et leur donne les valeurs.
extends RefCounted

const UiTheme = preload("res://scripts/ui_theme.gd")
const PadGlyphs = preload("res://scripts/pad_glyphs.gd")
const IconCache = preload("res://scripts/icon_cache.gd")
const Encre = preload("res://scripts/encre_fx.gd")
## Captures des tests visuels : WorldLife.still fige aussi les anneaux animés de la réserve.
const WorldLife = preload("res://scripts/world_life.gd")


## Un emplacement de la barre de compétences : médaillon d'icône, recharge en arc, touche.
## Trois états : une compétence, « libre » (débloqué, sans compétence : un simple anneau discret)
## et « verrouillé » (pas encore débloqué : masqué, il apparaît quand l'Arbre l'ouvre).
class Slot extends Control:
	enum { SKILL, FREE, LOCKED }
	## Diamètre du médaillon : les deux emplacements « souris » sont plus gros que les secondaires.
	const SIZE := 56.0
	const SIZE_MOUSE := 66.0
	## Genre de l'emplacement : touche du clavier, clic gauche ou clic droit de la souris.
	enum { KEY, MOUSE_LEFT, MOUSE_RIGHT }
	var kind := KEY
	## Emplacement « souris » dont l'entrée est une touche (mode MOBA) : il s'affiche avec sa touche.
	var as_key := false
	## Demande d'échange de deux emplacements (glisser-déposer) : de, vers.
	signal swap_requested(from: int, to: int)
	## Compétence de la réserve déposée sur cet emplacement : compétence, emplacement.
	signal place_requested(id: String, to: int)
	## Une compétence de la réserve est prise (hud.gd) : l'emplacement débloqué l'attend (anneau d'or).
	var receiving := false
	var diam := SIZE
	var index := 0
	var state := LOCKED
	var skill_id := ""
	var ratio := 0.0
	var seconds := 0.0
	var key_text := ""
	## Temps écoulé depuis la fin de la recharge (éclat « prête »), et depuis l'apparition.
	var ready_t := 1.0
	var born_t := 1.0
	var _was_skill := false
	var _applied := false
	var _drawn_as_key := false
	## Libellés lus par les tests ; le nom complet est dans l'infobulle.
	var name_label := Label.new()
	var key_label := Label.new()

	func _init() -> void:
		custom_minimum_size = Vector2(SIZE + 8.0, SIZE + 24.0)
		mouse_filter = Control.MOUSE_FILTER_STOP

	## Ces deux libellés ne sont jamais dans l'arbre : sans cela, ils restent « orphelins » à la sortie du jeu.
	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			if is_instance_valid(name_label):
				name_label.free()
			if is_instance_valid(key_label):
				key_label.free()

	## Fixe le genre (et donc la taille) de l'emplacement.
	func set_kind(k: int) -> void:
		kind = k
		diam = SIZE_MOUSE if k != KEY else SIZE
		custom_minimum_size = Vector2(diam + 8.0, diam + (34.0 if k != KEY else 24.0))
		queue_redraw()

	## Appelée à chaque image par hud.gd : l'emplacement n'est redessiné que si ce qu'il montre change.
	func apply(new_state: int, id: String, new_ratio: float, secs: float, keys: String, tip: String) -> void:
		if _applied and new_state == state and id == skill_id and new_ratio == ratio and keys == key_text \
				and tip == tooltip_text and as_key == _drawn_as_key \
				and (new_ratio <= 0.0 or _secs_text(secs) == _secs_text(seconds)):
			return
		_applied = true
		_drawn_as_key = as_key
		if new_state == SKILL and not _was_skill:
			born_t = 0.0
		if state == SKILL and new_state == SKILL and ratio > 0.0 and new_ratio <= 0.0:
			ready_t = 0.0
		_was_skill = new_state == SKILL
		state = new_state
		skill_id = id
		ratio = new_ratio
		seconds = secs
		key_text = keys
		tooltip_text = tip
		visible = state != LOCKED
		queue_redraw()

	## Glisser une compétence : l'emplacement d'arrivée échange sa compétence avec celle-ci.
	func _get_drag_data(_at: Vector2) -> Variant:
		if state != SKILL:
			return null
		var preview := Control.new()
		var badge := Control.new()
		badge.custom_minimum_size = Vector2(SIZE, SIZE)
		badge.size = Vector2(SIZE, SIZE)
		badge.position = -badge.size / 2.0
		badge.draw.connect(func(): Art.icon_badge(badge, skill_id, Rect2(Vector2.ZERO, Vector2(SIZE, SIZE))))
		preview.add_child(badge)
		set_drag_preview(preview)
		return {"slot": index}

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		if state == LOCKED or not data is Dictionary:
			return false
		return data.has("reserve") or (data.has("slot") and int(data["slot"]) != index)

	func _drop_data(_at: Vector2, data: Variant) -> void:
		if data.has("reserve"):
			place_requested.emit(str(data["reserve"]), index)
		else:
			swap_requested.emit(int(data["slot"]), index)

	## Allume ou éteint l'anneau d'attente (compétence de la réserve prise).
	func set_receiving(on: bool) -> void:
		if on != receiving:
			receiving = on
			queue_redraw()

	func _process(delta: float) -> void:
		if receiving:
			queue_redraw()
		if ready_t < 1.0 or born_t < 1.0:
			ready_t += delta
			born_t += delta
			queue_redraw()

	## Secondes de recharge affichées (vide sous 0,1 s).
	static func _secs_text(secs: float) -> String:
		if secs < 0.1:
			return ""
		return "%d" % ceili(secs) if secs >= 1.0 else "%.1f" % secs

	func _draw() -> void:
		var font := UiTheme.font(true)
		var c := Vector2(size.x / 2.0, diam / 2.0 + 2.0)
		var r := diam / 2.0
		match state:
			FREE:
				# Débloqué mais vide : un anneau pointillé, presque invisible.
				for i in 16:
					var a := TAU * i / 16.0
					draw_arc(c, r * 0.8, a, a + TAU / 32.0, 4, Color(Art.c("texte_doux"), 0.35), 1.5, true)
			SKILL:
				var grow := Anim.pop(born_t / Anim.DUREE["apparition"]) if born_t < 1.0 else 1.0
				var col := Art.icon_color(skill_id)
				var rr := r * clampf(grow, 0.0, 1.2)
				if ready_t < 0.35 and ratio <= 0.0:
					# Prête : le médaillon gonfle un instant (jalon Éclat).
					rr *= 1.0 + 0.12 * sin(ready_t / 0.35 * PI)
				var rect := Rect2(c - Vector2(rr, rr), Vector2(rr, rr) * 2.0)
				# Au repos, médaillon cuit (icon_cache.gd) ; pendant qu'il pousse ou pulse, dessin direct.
				if rr == r:
					IconCache.badge(self, skill_id, rect)
				else:
					Art.icon_badge(self, skill_id, rect)
				if ratio > 0.0:
					# Recharge : voile sombre qui se retire dans le sens des aiguilles d'une montre,
					# puis anneau coloré qui se referme.
					var pts := PackedVector2Array([c])
					var a0 := -PI / 2.0
					var start := a0 + TAU * (1.0 - ratio)
					var n := maxi(int(48.0 * ratio), 2)
					for i in n + 1:
						pts.append(c + Vector2.from_angle(start + TAU * ratio * i / n) * rr * 0.9)
					# Le voile couvre la part restante, de « start » jusqu'en haut.
					var veil := Color(0.03, 0.04, 0.04, 0.62)
					if ratio > 0.995:
						draw_circle(c, rr * 0.9, veil)
					elif ratio > 0.01:
						draw_colored_polygon(pts, veil)
					# Recharge : un arc d'encre tracé au pinceau (vague C, HUD Herbier).
					Encre.arc(self, c, rr + 3.0, a0, a0 + TAU * (1.0 - ratio), Color(col, 0.9), 2.5)
					if seconds >= 0.1:
						var txt := _secs_text(seconds)
						var fs := 20
						var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
						var p := Vector2(c.x - w / 2.0, c.y + fs * 0.36)
						UiTheme.draw_text(self, font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Art.c("texte"))
				if ready_t < 0.35:
					# Prête : un éclair d'anneau qui s'élargit.
					var k := ready_t / 0.35
					draw_arc(c, rr + 3.0 + 8.0 * Anim.ease_out(k), 0.0, TAU, 48, Color(col.lerp(Color.WHITE, 0.5), 1.0 - k), 3.0 * (1.0 - k) + 1.0, true)
					draw_circle(c, rr * 0.9, Color(col.lerp(Color.WHITE, 0.6), 0.35 * (1.0 - k)))
		if receiving and state != LOCKED:
			# Une compétence de la réserve attend sa place : anneau d'or en tirets qui tourne doucement.
			var spin := 0.0 if WorldLife.still else Time.get_ticks_msec() / 1000.0 * 0.6
			for i in 12:
				var a := spin + TAU * i / 12.0
				draw_arc(c, r + 5.0, a, a + TAU / 24.0, 4, Color(Art.c("or"), 0.9), 2.0, true)
		if state != LOCKED and key_text.begins_with("pad:"):
			# Manette : le glyphe du bouton sous le médaillon.
			PadGlyphs.draw(self, Vector2(size.x / 2.0, diam + 13.0), int(key_text.substr(4)), 1.0 if state == SKILL else 0.6, 22.0)
		elif state != LOCKED and kind != KEY and not as_key:
			# Clic de la souris : une petite souris dont le bouton utilisé est allumé.
			var on2 := state == SKILL
			var m := Vector2(size.x / 2.0, diam + 16.0)
			var body_r := Rect2(m + Vector2(-10.0, -13.0), Vector2(20.0, 28.0))
			var ink := Art.c("texte") if on2 else Art.c("texte_doux")
			var shell := StyleBoxFlat.new()
			shell.bg_color = Color(Art.c("contour"), 0.9)
			shell.border_color = Color(ink, 0.95)
			shell.set_border_width_all(2)
			shell.set_corner_radius_all(9)
			draw_style_box(shell, body_r)
			# Le bouton utilisé est rempli d'or, l'autre reste vide.
			var btn := StyleBoxFlat.new()
			btn.bg_color = Color(Art.c("or"), 0.95 if on2 else 0.55)
			btn.set_corner_radius_all(0)
			if kind == MOUSE_LEFT:
				btn.corner_radius_top_left = 8
			else:
				btn.corner_radius_top_right = 8
			var bx := body_r.position.x + (2.0 if kind == MOUSE_LEFT else 10.0)
			draw_style_box(btn, Rect2(Vector2(bx, body_r.position.y + 2.0), Vector2(8.0, 10.0)))
			draw_line(body_r.position + Vector2(10.0, 2.0), body_r.position + Vector2(10.0, 12.0), Color(ink, 0.95), 1.5)
			draw_line(body_r.position + Vector2(2.0, 12.0), body_r.position + Vector2(18.0, 12.0), Color(ink, 0.95), 1.5)
		elif state != LOCKED and key_text != "":
			# Touche : une petite plaque sous le médaillon.
			var fs2 := UiTheme.MIN_HUD_SIZE
			var w2 := font.get_string_size(key_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs2).x
			var plate := Rect2(Vector2(size.x / 2.0 - w2 / 2.0 - 6.0, diam + 5.0), Vector2(w2 + 12.0, 19.0))
			var on := state == SKILL
			draw_rect(plate, Color(Art.c("contour"), 0.92 if on else 0.8))
			draw_rect(plate, Color(Art.c("texte_doux"), 0.7 if on else 0.4), false, 1.0)
			draw_string(font, plate.position + Vector2(6.0, 15.0), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2,
				Art.c("texte") if on else Art.c("texte_doux"))


## Réserve : les compétences acquises qui n'ont pas de place sur la barre, en petits médaillons posés
## sur des tiges d'herbier, à droite de la barre. Elles ne se lancent pas d'ici : on les glisse sur un
## emplacement, ou on en prend une (clic, ou bouton de la réserve à la manette) puis on presse la
## commande de l'emplacement voulu. Toutes restent visibles : au-delà de ROW_MAX, la réserve passe sur
## deux puis trois rangs.
class Reserve extends Control:
	const DIAM := 34.0
	const CELL := 42.0
	const ROW_MAX := 6
	## Place à gauche pour le glyphe du bouton de la manette.
	const PAD_W := 34.0
	## Clic sur une compétence de la réserve (hud.gd la fait prendre au joueur).
	signal picked(id: String)
	var ids: Array = []
	var pick_id := ""
	## Bouton de la manette qui parcourt la réserve (JOY_BUTTON_INVALID : souris et clavier).
	var pad_code := JOY_BUTTON_INVALID
	var tips: Dictionary = {}
	var _hover := -1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	## Rangs et colonnes pour n compétences (toutes visibles).
	static func grid(n: int) -> Vector2i:
		var rows := 1 if n <= ROW_MAX else (2 if n <= ROW_MAX * 2 else 3)
		return Vector2i(ceili(float(n) / rows), rows)

	func set_content(new_ids: Array, new_pick: String, new_pad: int, new_tips: Dictionary) -> void:
		if new_ids == ids and new_pick == pick_id and new_pad == pad_code and new_tips == tips:
			if pick_id != "":
				queue_redraw()
			return
		ids = new_ids.duplicate()
		pick_id = new_pick
		pad_code = new_pad
		tips = new_tips
		var g := grid(ids.size())
		custom_minimum_size = Vector2(_left() + g.x * CELL, g.y * CELL) if not ids.is_empty() else Vector2.ZERO
		size = custom_minimum_size
		visible = not ids.is_empty()
		if _hover >= ids.size():
			_hover = -1
		tooltip_text = str(tips.get(ids[_hover], "")) if _hover >= 0 else ""
		queue_redraw()

	func _left() -> float:
		return PAD_W if pad_code != JOY_BUTTON_INVALID else 4.0

	## Centre du médaillon k : rangs remplis de gauche à droite, le premier rang en bas (près du sol).
	func center(k: int) -> Vector2:
		var g := grid(ids.size())
		var row := k / g.x
		var col := k % g.x
		return Vector2(_left() + (col + 0.5) * CELL, size.y - (row + 0.5) * CELL)

	func index_at(at: Vector2) -> int:
		for k in ids.size():
			if at.distance_to(center(k)) <= CELL / 2.0:
				return k
		return -1

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var k := index_at(event.position)
			if k != _hover:
				_hover = k
				tooltip_text = str(tips.get(ids[k], "")) if k >= 0 else ""
				queue_redraw()
		var mb := event as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var k := index_at(mb.position)
			if k >= 0:
				picked.emit(ids[k])
				accept_event()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT and _hover >= 0:
			_hover = -1
			queue_redraw()

	func _get_drag_data(at: Vector2) -> Variant:
		var k := index_at(at)
		if k < 0:
			return null
		var id: String = ids[k]
		var preview := Control.new()
		var badge := Control.new()
		badge.size = Vector2(Slot.SIZE, Slot.SIZE)
		badge.position = -badge.size / 2.0
		badge.draw.connect(func(): Art.icon_badge(badge, id, Rect2(Vector2.ZERO, Vector2(Slot.SIZE, Slot.SIZE))))
		preview.add_child(badge)
		set_drag_preview(preview)
		return {"reserve": id}

	func _draw() -> void:
		if ids.is_empty():
			return
		var g := grid(ids.size())
		var ink := Art.c("texte_doux")
		# Tiges d'herbier : une ligne d'encre fine par rang, qui porte les médaillons, avec une feuille au bout.
		for row in g.y:
			var n := mini(g.x, ids.size() - row * g.x)
			var a := center(row * g.x) + Vector2(-CELL * 0.45, 4.0)
			var b := center(row * g.x + n - 1) + Vector2(CELL * 0.45, -2.0)
			var pts := PackedVector2Array()
			for i in 13:
				var t := i / 12.0
				pts.append(a.lerp(b, t) + Vector2(0, sin(t * PI) * 5.0))
			draw_polyline(pts, Color(ink, 0.45), 1.3, true)
			var leaf := b + Vector2(5.0, -3.0)
			draw_colored_polygon(PackedVector2Array([b, leaf + Vector2(4, -4), leaf + Vector2(6, 2)]), Color(ink, 0.45))
		for k in ids.size():
			var id: String = ids[k]
			var c := center(k)
			var r := DIAM / 2.0
			var on := id == pick_id
			if on:
				c.y -= 5.0
				r *= 1.12
			elif k == _hover:
				r *= 1.06
			IconCache.badge(self, id, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0))
			if on:
				var pulse := 1.0 if WorldLife.still else 0.6 + 0.4 * sin(Time.get_ticks_msec() / 1000.0 * 6.0)
				draw_arc(c, r + 3.0, 0.0, TAU, 40, Color(Art.c("or"), pulse), 2.5, true)
			elif k != _hover:
				# Au repos : voile léger, la réserve reste en retrait de la barre (elle ne se lance pas d'ici).
				draw_circle(c, r * 0.94, Color(0.03, 0.04, 0.04, 0.3))
		if pad_code != JOY_BUTTON_INVALID:
			PadGlyphs.draw(self, Vector2(PAD_W / 2.0, size.y - CELL / 2.0), pad_code, 1.0 if pick_id != "" else 0.75, 22.0)


## Barre de vie : plaque arrondie, remplissage, traînée claire qui rattrape les dégâts, chiffres.
class Vital extends Control:
	var ratio := 1.0
	var ghost := 1.0
	var text := ""
	var flash := 0.0
	var _prev := 1.0
	## Soin bloqué par un coup reçu (player.heal_block) : le remplissage se grise et une goutte grise
	## attend au bout de la barre (le soin reviendra).
	var blocked := false
	## Filet de sève (jalon 14.5) : la vie regagnée (vol de vie, régénération, compétences de la Sève)
	## se voit en vert clair entre heal_from et ratio, puis se fond dans la barre.
	var heal_from := 1.0
	const HEAL_FADE := 0.3

	func _init() -> void:
		custom_minimum_size = Vector2(300, 26)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_value(v: float, label: String, heal_blocked := false) -> void:
		if heal_blocked != blocked:
			blocked = heal_blocked
			queue_redraw()
		if v == ratio and label == text:
			return
		if v < _prev - 0.001:
			flash = 1.0
			heal_from = v
		elif v > _prev:
			heal_from = minf(heal_from, _prev)
		_prev = v
		ratio = v
		text = label
		if ghost < ratio:
			ghost = ratio
		queue_redraw()

	## Redessinée seulement pendant l'éclair d'un coup reçu et le rattrapage de la traînée.
	func _process(delta: float) -> void:
		if flash <= 0.0 and ghost <= ratio and heal_from >= ratio:
			return
		if flash > 0.0:
			flash = maxf(0.0, flash - delta / 0.25)
		if heal_from < ratio:
			heal_from = minf(ratio, heal_from + delta * HEAL_FADE)
		else:
			heal_from = ratio
		if ghost > ratio:
			ghost = maxf(ratio, ghost - delta * 0.35)
		queue_redraw()

	## Barre de vie en tige (vague C de l'étude graphique, HUD Herbier) : une tige creuse, plus
	## épaisse près du cœur, qui se remplit de sève rouge ; contour d'encre, bourgeons tous les quarts.
	func _tige(x0: float, x1: float, x_end: float, inset := 0.0) -> PackedVector2Array:
		var top := PackedVector2Array()
		var bot := PackedVector2Array()
		var cy := size.y * 0.5
		var n := maxi(3, int((x1 - x0) / 10.0))
		for i in n + 1:
			var x := lerpf(x0, x1, float(i) / n)
			var u := clampf((x - 22.0) / maxf(x_end - 22.0, 1.0), 0.0, 1.0)
			# Plus épaisse près du cœur, la pointe s'arrondit au bout.
			var tip := sqrt(clampf((x_end + 2.0 - x) / 10.0, 0.0, 1.0))
			var half := lerpf(size.y * 0.42, size.y * 0.27, u) * maxf(tip, 0.25) - inset
			var y := cy + sin(u * 5.0) * 1.2
			top.append(Vector2(x, y - half))
			bot.append(Vector2(x, y + half))
		bot.reverse()
		top.append_array(bot)
		return top

	func _draw() -> void:
		var x0 := 22.0
		var x1 := size.x - 4.0
		var shell := _tige(x0 - 2.0, x1 + 2.0, x1, -2.0)
		draw_colored_polygon(shell, Art.c("contour"))
		draw_colored_polygon(_tige(x0, x1, x1), Color(0.16, 0.05, 0.06))
		var span := x1 - x0
		if ghost > ratio:
			draw_colored_polygon(_tige(x0, x0 + span * ghost, x1), Color(Art.c("danger_eclair"), 0.55))
		var fill := Color(0.78, 0.25, 0.25).lerp(Color.WHITE, 0.6 * flash)
		if blocked:
			fill = Color(0.5, 0.36, 0.4)
		var fw := span * ratio
		if fw > 1.0:
			draw_colored_polygon(_tige(x0, x0 + fw, x1), fill)
			# Reflet : une fine bande claire le long du haut de la tige.
			var hi := _tige(x0 + 2.0, x0 + maxf(fw - 2.0, 3.0), x1, size.y * 0.2)
			var half_n := hi.size() / 2
			draw_polyline(hi.slice(0, half_n), Color(1, 1, 1, 0.18), 2.0, true)
		if heal_from < ratio - 0.002:
			draw_colored_polygon(_tige(x0 + span * heal_from, x0 + fw, x1), Color(Art.ec("seve", "clair"), 0.8))
		# Bourgeons d'encre tous les quarts : la tige se lit d'un coup d'œil.
		for q: float in [0.25, 0.5, 0.75]:
			var bx := x0 + span * q
			var u: float = q
			var half := lerpf(size.y * 0.42, size.y * 0.27, u) - 1.5
			var y := size.y * 0.5 + sin(u * 5.0) * 1.2 - half
			# Bourgeon : une petite feuille penchée vers la droite, comme sur une tige.
			var bud := Color(0.55, 0.2, 0.2) if ratio >= q else Color(0.3, 0.12, 0.12)
			var leaf := PackedVector2Array([Vector2(bx - 4.0, y + 1.5), Vector2(bx - 1.0, y - 3.0), Vector2(bx + 5.0, y - 5.5), Vector2(bx + 2.5, y - 0.5), Vector2(bx + 1.0, y + 1.5)])
			draw_colored_polygon(leaf, bud)
			leaf.append(leaf[0])
			draw_polyline(leaf, Art.c("contour"), 1.0, true)
		var outline := _tige(x0 - 1.0, x1 + 1.0, x1, -1.0)
		outline.append(outline[0])
		draw_polyline(outline, Color(Art.c("contour"), 0.9), 1.2, true)
		var back := Rect2(Vector2(x0, 3), Vector2(span, size.y - 6))
		if blocked:
			# Goutte grise posée au bout du remplissage : le soin attend.
			var p := back.position + Vector2(fw, -3.0)
			var drop := PackedVector2Array([Vector2(0, -6), Vector2(2.6, -1.8), Vector2(3.3, 1.2), Vector2(1.8, 3.6),
				Vector2(0, 4.2), Vector2(-1.8, 3.6), Vector2(-3.3, 1.2), Vector2(-2.6, -1.8)])
			for j in drop.size():
				drop[j] = p + drop[j]
			draw_colored_polygon(drop, Color(0.62, 0.6, 0.56))
			draw_polyline(drop + PackedVector2Array([drop[0]]), Art.c("contour"), 1.0, true)
		# Cœur de vie, à gauche : l'icône de la charte dans son médaillon.
		IconCache.badge(self, "vie", Rect2(Vector2(0, 0), Vector2(size.y, size.y)))
		var font := UiTheme.font(true)
		UiTheme.draw_text(self, font, back.position + Vector2(8, back.size.y - 4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.MIN_HUD_SIZE, Art.c("texte"), 4)


## Coin d'informations : médaillon de niveau cerclé par l'expérience, points à dépenser,
## monde ravivé (anneau) et Flétris purifiés. Peu de texte, des repères.
##
## La sève, c'est l'expérience (jalon 14.5, un testeur ne comprenait ni la mécanique ni son intérêt) :
## l'anneau du niveau est le seul anneau vert du coin, et tout ce qui touche à la sève s'y voit, sans
## chiffre ni phrase :
## - chaque goutte ramassée file de l'endroit du ramassage jusqu'à l'anneau, qui s'éclaire (add_drop) ;
## - un coup qui coûte de la sève vide une part de l'anneau en rouge sève, des gouttes en tombent
##   (même avec les chiffres de dégâts masqués) ;
## - la sève restée au sol après une mort est montrée en pointillés au bout de l'anneau ;
## - découverte : tant que le premier niveau n'est pas gagné (« tuto_seve »), les gouttes sont plus
##   grosses et l'anneau rayonne à leur arrivée ; la première perte (« tuto_seve_perte ») dure deux
##   fois plus longtemps et secoue l'anneau. « Afficher les aides » coupe ces deux renforts.
## L'anneau du monde ravivé est passé à l'or pour ne plus être confondu avec la sève.
class Corner extends Control:
	## Centre et rayon du médaillon de niveau (l'anneau de sève).
	const RING_C := Vector2(30, 33)
	const RING_R := 25.0
	## Durée du vol d'une goutte jusqu'à l'anneau, gouttes en vol au plus.
	const DROP_TIME := 0.5
	const DROP_MAX := 12
	## Durée de la marque d'une perte de sève, de l'éclat d'une goutte arrivée.
	const LOSS_TIME := 1.4
	const GAIN_TIME := 0.45
	var level := 1
	var xp := 0.0
	## Part de l'expérience du niveau restée au sol (sève perdue, lost_sap.gd), de 0 à 1.
	var ground := 0.0
	## Gouttes en vol : {"from": départ (coordonnées locales), "t": avancée de 0 à 1, "big": découverte}.
	var drops: Array = []
	var gain_t := 1.0
	## Perte en cours : part vidée de l'anneau (de loss_from à loss_to), avancée de 0 à 1, durée.
	var loss_from := 0.0
	var loss_to := 0.0
	var loss_t := 1.0
	var loss_dur := LOSS_TIME
	var loss_strong := false
	var points := 0
	var tree_key := "Tab" # i18n: non (nom de touche)
	var world := 0.0
	var kills := 0
	var t := 0.0
	var _prev_points := 0
	var points_t := 1.0
	var _prev_level := 1
	var level_t := 1.0
	## Une greffe ramassée n'a pas encore été vue dans l'Arbre : une feuille d'or pulse contre l'anneau.
	var new_graft := false

	func _init() -> void:
		custom_minimum_size = Vector2(210, 66)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_values(lv: int, xp_ratio: float, pts: int, key: String, revived: float, k: int, on_ground := 0.0) -> void:
		if lv == level and xp_ratio == xp and pts == points and key == tree_key and revived == world and k == kills and on_ground == ground:
			return
		if pts > _prev_points:
			points_t = 0.0
		if lv > _prev_level:
			level_t = 0.0
			# Premier niveau gagné : le lien gouttes → anneau → niveau est fait, la découverte s'arrête.
			Game.flags["tuto_seve"] = true
		elif lv == level and xp_ratio < xp - 0.002:
			_lose(xp_ratio, xp)
		ground = on_ground
		_prev_points = pts
		_prev_level = lv
		level = lv
		xp = xp_ratio
		points = pts
		tree_key = key
		world = revived
		kills = k
		queue_redraw()

	func set_new_graft(on: bool) -> void:
		if on != new_graft:
			new_graft = on
			queue_redraw()

	## Feuille d'or posée sur le bas de l'anneau, qui pulse tant qu'une greffe n'a pas été vue.
	func _draw_graft_leaf(c: Vector2) -> void:
		var pulse := 0.5 + 0.5 * sin(t * TAU / 1.2)
		var p := c + Vector2(RING_R * 0.78, RING_R * 0.78)
		var sz := 8.0 + 1.5 * pulse
		var leaf := PackedVector2Array([Vector2(0, -1.0), Vector2(0.62, -0.25), Vector2(0.5, 0.45), Vector2(0, 1.0),
				Vector2(-0.5, 0.45), Vector2(-0.62, -0.25)])
		for j in leaf.size():
			leaf[j] = p + leaf[j] * sz
		draw_colored_polygon(leaf, Color(Art.c("or"), 0.75 + 0.25 * pulse))
		var outline := leaf.duplicate()
		outline.append(leaf[0])
		draw_polyline(outline, Art.c("contour"), 1.5, true)
		draw_line(p + Vector2(0, sz * 0.8), p + Vector2(0, -sz * 0.5), Art.c("contour"), 1.0, true)

	## Découverte de la sève : premier niveau pas encore gagné, aides affichées.
	func discovering() -> bool:
		return Settings.show_hints and not bool(Game.flags.get("tuto_seve", false))

	## Une goutte de sève ramassée en « from » (coordonnées locales) : elle file jusqu'à l'anneau.
	func add_drop(from: Vector2) -> void:
		if drops.size() >= DROP_MAX:
			return
		drops.append({"from": from, "t": 0.0, "big": discovering()})

	## Sève perdue (coup reçu, mort) : la part de l'anneau entre « to » et « from » se vide en rouge.
	func _lose(to: float, from: float) -> void:
		loss_to = maxf(loss_to, from) if loss_t < 1.0 else from
		loss_from = to
		loss_t = 0.0
		loss_strong = Settings.show_hints and not bool(Game.flags.get("tuto_seve_perte", false))
		loss_dur = LOSS_TIME * (2.0 if loss_strong else 1.0)
		if loss_strong:
			Game.flags["tuto_seve_perte"] = true

	func _process(delta: float) -> void:
		t += delta
		points_t += delta
		level_t += delta
		var moving := not drops.is_empty() or gain_t < 1.0 or loss_t < 1.0
		for d in drops:
			d["t"] += delta / DROP_TIME
		for i in range(drops.size() - 1, -1, -1):
			if drops[i]["t"] >= 1.0:
				drops.remove_at(i)
				gain_t = 0.0
		gain_t = minf(1.0, gain_t + delta / GAIN_TIME)
		loss_t = minf(1.0, loss_t + delta / loss_dur)
		if moving or points > 0 or new_graft or points_t < 1.0 or level_t < 1.0:
			queue_redraw()

	## New Game+ (30/11) : à partir du cycle 2, un cartouche d'or au chiffre romain du cycle se pose
	## sur le bas du médaillon, comme sur les icônes des succès de cycle.
	func _draw_cycle(c: Vector2, r: float) -> void:
		var n := Cycles.current()
		if n < 2:
			return
		var font := UiTheme.font(true)
		var num := Cycles.roman(n)
		var fs := UiTheme.MIN_HUD_SIZE
		var w := font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var box := Rect2(c + Vector2(-w / 2.0 - 7.0, r - 9.0), Vector2(w + 14.0, 17.0))
		draw_rect(Rect2(box.position + Vector2(0, 2), box.size), Art.c("ombre"))
		draw_rect(box, Color(0.16, 0.13, 0.08))
		draw_rect(box, Art.c("or"), false, 1.5)
		# Petites encoches aux bouts, comme un cartouche gravé.
		for sx in [box.position.x, box.end.x]:
			draw_line(Vector2(sx, box.position.y + 4.0), Vector2(sx, box.end.y - 4.0), Art.c("contour"), 1.0)
		UiTheme.draw_text(self, font, Vector2(c.x - w / 2.0, box.end.y - 3.5), num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Art.c("or"), 2)

	## Point de l'anneau de sève pour une part « f » (0 en haut, sens horaire).
	static func ring_point(f: float, r := RING_R - 1.5) -> Vector2:
		return RING_C + Vector2.from_angle(-PI / 2.0 + TAU * f) * r

	## L'anneau de sève : part au sol en pointillés, perte en rouge qui s'efface, éclat des gouttes, gouttes en vol.
	func _draw_sap(c: Vector2, r: float) -> void:
		var clair := Art.ec("seve", "clair")
		if ground > 0.0 and xp < 1.0:
			var end := minf(1.0, xp + ground)
			var n := maxi(1, int((end - xp) * 28.0))
			for i in n:
				var a0 := -PI / 2.0 + TAU * lerpf(xp, end, float(i) / n)
				var a1 := -PI / 2.0 + TAU * lerpf(xp, end, (i + 0.55) / n)
				draw_arc(c, r - 1.5, a0, a1, 4, Color(clair, 0.75), 3.0, true)
		if loss_t < 1.0 and loss_to > loss_from:
			var k := loss_t
			var red := Art.ec("saignement")
			var a0 := -PI / 2.0 + TAU * loss_from
			var a1 := -PI / 2.0 + TAU * minf(1.0, loss_to)
			draw_arc(c, r - 1.5, a0, a1, 24, Color(red, 1.0 - k), 4.0 if loss_strong else 3.0, true)
			# Les gouttes qui s'en échappent tombent sous le médaillon.
			var mid := ring_point((loss_from + minf(1.0, loss_to)) / 2.0)
			var count := 5 if loss_strong else 3
			for i in count:
				var off := Vector2((i - (count - 1) / 2.0) * 5.0, 6.0 + 34.0 * k * k + 4.0 * i)
				draw_circle(mid + off, 2.4 if loss_strong else 1.8, Color(Art.ec("seve"), 1.0 - k))
		if gain_t < 1.0:
			var g := 1.0 - gain_t
			var big := discovering()
			draw_arc(c, r + 2.0 + (6.0 if big else 3.0) * Anim.ease_out(gain_t), 0.0, TAU, 40, Color(clair, (0.9 if big else 0.5) * g), 2.0, true)
			if big:
				draw_circle(c, r + 4.0, Color(clair, 0.12 * g))
		for d in drops:
			var u := Anim.ease_in(float(d["t"]))
			var from: Vector2 = d["from"]
			var to := c + (from - c).normalized() * (r + 2.0)
			var side := (to - from).orthogonal().normalized()
			var p := from.lerp(to, u) + side * sin(PI * u) * minf(60.0, from.distance_to(to) * 0.15)
			var sz := (5.0 if d["big"] else 3.4) * (1.0 - 0.3 * u)
			var drop := PackedVector2Array([Vector2(0, -1.5), Vector2(0.62, -0.42), Vector2(0.78, 0.3), Vector2(0.42, 0.85),
				Vector2(0, 1.0), Vector2(-0.42, 0.85), Vector2(-0.78, 0.3), Vector2(-0.62, -0.42)])
			for j in drop.size():
				drop[j] = p + drop[j] * sz
			draw_colored_polygon(drop, Art.ec("seve"))
			draw_circle(p + Vector2(-0.25, 0.0) * sz, sz * 0.3, clair)

	func _draw() -> void:
		var font := UiTheme.font(true)
		var soft := UiTheme.font(false)
		# Niveau : disque sombre, anneau d'expérience qui se remplit, chiffre au centre.
		var c := RING_C
		var r := RING_R
		# Première perte de sève : l'anneau tremble un instant.
		if loss_strong and loss_t < 0.3:
			c += Vector2(sin(t * 70.0), cos(t * 53.0)) * 2.0 * (1.0 - loss_t / 0.3)
		var pop := 1.0 + 0.25 * (1.0 - Anim.ease_out(level_t / 0.5)) if level_t < 0.5 else 1.0
		draw_circle(c + Vector2(0, 2), r * pop, Art.c("ombre"))
		draw_circle(c, r * pop, Art.c("contour"))
		draw_circle(c, (r - 3.0) * pop, Color(0.128, 0.12, 0.101))
		draw_arc(c, r - 1.5, 0.0, TAU, 40, Color(0.228, 0.213, 0.179), 3.0, true)
		if xp > 0.0:
			draw_arc(c, r - 1.5, -PI / 2.0, -PI / 2.0 + TAU * clampf(xp, 0.0, 1.0), 48, Art.c("accent"), 3.0, true)
		_draw_sap(c, r)
		var lv := str(level)
		var fs := 22 if level < 100 else 16
		var w := font.get_string_size(lv, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		UiTheme.draw_text(self, font, c + Vector2(-w / 2.0, fs * 0.36), lv, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Art.c("texte"), 3)
		_draw_cycle(c, r)
		if new_graft:
			_draw_graft_leaf(c)
		# Points à dépenser : un repère or qui pulse tant qu'il en reste.
		var x := 68.0
		if points > 0:
			var pulse := 0.5 + 0.5 * sin(t * TAU / 1.2)
			var chip := Rect2(Vector2(x, 4), Vector2(size.x - x, 26))
			draw_rect(chip, Color(Art.c("or"), 0.14 + 0.14 * pulse))
			draw_rect(chip, Color(Art.c("or"), 0.55 + 0.4 * pulse), false, 1.5)
			Art.icon(self, "competence", Rect2(chip.position + Vector2(3, 1), Vector2(24, 24)))
			var s1 := "+%d" % points
			UiTheme.draw_text(self, font, chip.position + Vector2(30, 19), s1, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Art.c("or"), 4)
			var kw := font.get_string_size(s1, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			if tree_key.begins_with("pad:"):
				var code := int(tree_key.substr(4))
				PadGlyphs.draw(self, chip.position + Vector2(36 + kw + PadGlyphs.width(code, 18.0) / 2.0, 13), code, 1.0, 18.0)
			else:
				UiTheme.draw_text(self, soft, chip.position + Vector2(36 + kw, 19), tree_key, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.MIN_HUD_SIZE, Art.c("texte"), 4)
			if points_t < 0.4:
				var k := points_t / 0.4
				draw_rect(chip.grow(6.0 * Anim.ease_out(k)), Color(Art.c("or"), 0.8 * (1.0 - k)), false, 2.0)
		# Monde ravivé (anneau) et Flétris purifiés (cendre).
		var cy := 46.0
		var cr := 8.0
		var wc := Vector2(x + cr, cy)
		draw_arc(wc, cr, 0.0, TAU, 24, Color(0.243, 0.227, 0.19), 3.0, true)
		if world > 0.0:
			draw_arc(wc, cr, -PI / 2.0, -PI / 2.0 + TAU * clampf(world, 0.0, 1.0), 32, Art.c("or"), 3.0, true)
		UiTheme.draw_text(self, font, Vector2(x + 2 * cr + 6, cy + 6), "%d %%" % roundi(world * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.MIN_HUD_SIZE + 1, Art.c("texte"))
		var kx := x + 80.0
		Art.icon(self, "cendre", Rect2(Vector2(kx, cy - 10), Vector2(20, 20)), Art.c("texte_doux"))
		UiTheme.draw_text(self, font, Vector2(kx + 23, cy + 6), str(kills), HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.MIN_HUD_SIZE + 1, Art.c("texte"))


## Attaque de base en cours : la forme principale, puis les formes en écho (plus petites), puis un
## losange doré par synergie active (data/synergies.json). Masquée tant qu'il n'y a qu'une forme
## et aucune synergie. L'infobulle détaille tout (Attack.describe).
class AttackStrip extends Control:
	const MAIN := 34.0
	const ECHO := 26.0
	const GAP := 6.0
	const PIP := 9.0
	var forms_shown: Array = []
	var synergies_shown: Array = []
	## Temps depuis la dernière synergie gagnée (éclat doré).
	var glow_t := 1.0

	func _init() -> void:
		custom_minimum_size = Vector2(MAIN, MAIN + 4.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		visible = false

	## Appelée à chaque image par hud.gd ; ne redessine que si l'attaque a changé.
	func set_attack(form_ids: Array, syn: Array, tip: String) -> void:
		if form_ids == forms_shown and syn == synergies_shown:
			return
		if syn.size() > synergies_shown.size() and not forms_shown.is_empty():
			glow_t = 0.0
		forms_shown = form_ids.duplicate()
		synergies_shown = syn.duplicate()
		tooltip_text = tip
		visible = form_ids.size() > 1 or not syn.is_empty()
		var w := MAIN + (form_ids.size() - 1) * (ECHO + GAP)
		if not syn.is_empty():
			w += GAP * 2.0 + syn.size() * (PIP * 2.0 + 4.0)
		custom_minimum_size = Vector2(w, MAIN + 4.0)
		size = custom_minimum_size
		queue_redraw()

	func _process(delta: float) -> void:
		if glow_t < 1.0:
			glow_t += delta
			queue_redraw()

	func _draw() -> void:
		if forms_shown.is_empty():
			return
		var cy := MAIN / 2.0 + 2.0
		var x := 0.0
		for i in forms_shown.size():
			var d := MAIN if i == 0 else ECHO
			if i > 0:
				# Un lien fin : l'écho tire avec la forme principale.
				draw_line(Vector2(x - GAP - 1.0, cy), Vector2(x + 1.0, cy), Color(Art.c("or"), 0.55), 2.0, true)
			IconCache.badge(self, "attaque_" + str(forms_shown[i]), Rect2(Vector2(x, cy - d / 2.0), Vector2(d, d)))
			x += d + GAP
		if synergies_shown.is_empty():
			return
		x += GAP
		var gold := Art.c("or")
		for i in synergies_shown.size():
			var c := Vector2(x + PIP, cy)
			var k := 1.0 + (0.35 * (1.0 - glow_t) if glow_t < 1.0 and i == synergies_shown.size() - 1 else 0.0)
			var r := PIP * k
			var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.8, 0), c + Vector2(0, r), c + Vector2(-r * 0.8, 0)])
			draw_colored_polygon(pts, Art.c("contour"))
			var inner := PackedVector2Array()
			for p in pts:
				inner.append(c + (p - c) * 0.72)
			draw_colored_polygon(inner, gold)
			draw_colored_polygon(PackedVector2Array([inner[0], inner[1], c]), gold.lerp(Color.WHITE, 0.45))
			if glow_t < 1.0 and i == synergies_shown.size() - 1:
				draw_arc(c, r + 6.0 * glow_t, 0.0, TAU, 24, Color(gold, 1.0 - glow_t), 2.0, true)
			x += PIP * 2.0 + 4.0

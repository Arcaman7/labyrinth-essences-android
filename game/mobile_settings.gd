extends Control
signal saved(layout: Dictionary, fps: int, move_float: bool, attack_float: bool, muted: bool)
const FONT = preload("res://assets/NotoSans-Bold.ttf")
const INK = Color("111e27")
const PALE = Color("e5eef0")
const DIM = Color("9fb5bd")
const GOLD = Color("edc57d")
const NAMES = ["", "ДВИЖЕНИЕ", "АТАКА", "УВОРОТ", "УМЕНИЕ 1", "УМЕНИЕ 2", "УМЕНИЕ 3"]
const RAD = [0.0, 54.0, 64.0, 36.0, 37.0, 35.0, 35.0]
const HIT = [0.0, 54.0, 67.0, 41.0, 42.0, 39.0, 39.0]
var viewport_safe: = Rect2(0, 0, 960, 540)
var committed: Dictionary = {}
var draft: Dictionary = {}
var fps: = 60
var draft_fps: = 60
var move_float: = true
var attack_float: = false
var draft_move_float: = true
var draft_attack_float: = false
var audio_muted: = false
var draft_audio_muted: = false
var open: = false
var editing: = false
var allowed: = false
var selected: = 2
var pointer: = -1
var drag_start: = Vector2.ZERO
var drag_offset: = Vector2.ZERO
var dragged_id: = 0
var armed: = ""
var message: = ""
var style_cache: Dictionary = {}

func setup(value: Variant, cap: int, move_mode: Variant = null, attack_mode: Variant = null, muted: bool = false) -> void :
	fps = 30 if cap == 30 else 60
	committed = decode(value)
	move_float = bool(move_mode) if move_mode != null else committed.is_empty()
	attack_float = bool(attack_mode) if attack_mode != null else false
	audio_muted = muted
	apply_cap()

func apply_cap() -> void :

	Engine.max_fps = fps

func decode(value: Variant) -> Dictionary:
	if not value is Dictionary or value.size() != 6: return {}
	var result: Dictionary = {}
	for id in range(1, 7):
		var r: Variant = value.get(id, value.get(str(id)))
		if not r is Vector3 or not r.is_finite() or not (r.x >= 0.0 and r.x <= 1.0 and r.y >= 0.0 and r.y <= 1.0 and r.z >= 0.8 and r.z <= 1.45): return {}
		result[id] = r
	return result

func viewport_change(area: Rect2) -> void :
	viewport_safe = area
	pointer = -1;dragged_id = 0;armed = ""
	queue_redraw()

func sync(state: int, confirm: bool, muted: bool = false) -> void :
	audio_muted = muted
	var visible_launcher: = state in [0, 2] and not confirm
	if allowed != visible_launcher:
		allowed = visible_launcher
		if not allowed and open: close()
		queue_redraw()

func launcher() -> Rect2:
	return Rect2(viewport_safe.end.x - 151, viewport_safe.position.y + 63, 133, 43)

func toolbar() -> Rect2:
	return Rect2(viewport_safe.position + Vector2(12, 9), Vector2(maxf(2, viewport_safe.size.x - 24), 128))

func buttons() -> Dictionary:
	var p: = toolbar()
	var wref: = p.size.x
	var W: = clampf((wref - 48) / 5.0, 86.0, 166.0)
	var x: = p.position.x + 12
	var y: = p.position.y + 45
	var s: = p.position.y + 87
	var R: = p.end.x - 12
	var option: = Rect2(x, y, W, 36)
	var ret: Dictionary = {"fps60": option, "fps30": Rect2(x + W + 8, y, W, 36), "edit": Rect2(x + 2.0 * (W + 8), y, W, 36), 
		"save": Rect2(R - W, y, W, 36), "back": Rect2(R - 2.0 * W - 8, y, W, 36)}
	if editing:
		ret["less"] = Rect2(x, s, 55, 34)
		ret["more"] = Rect2(x + 63, s, 55, 34)
		ret["reset"] = Rect2(R - W, s, W, 34)
	else:
		var region: = Rect2(p.position.x + 14, p.end.y + 79, p.size.x - 28, 49)
		var half: float = (region.size.x - 12) * 0.5
		ret["move_mode"] = Rect2(region.position, Vector2(half, 49))
		ret["attack_mode"] = Rect2(region.position + Vector2(half + 12, 0), Vector2(half, 49))
		ret["audio"] = Rect2(p.position + Vector2(14, 86), Vector2(150, 36))
	return ret

func default_at(id: int) -> Vector2:
	var end: = viewport_safe.end
	var attack: = end - Vector2(87, 87)
	match id:
		1: return Vector2(viewport_safe.position.x + 117, end.y - 122)
		2: return attack
		3: return attack - Vector2(15, 117)
		4: return attack + Vector2(-116, 12)
		5: return attack - Vector2(116, 108)
		6: return attack - Vector2(209, 34)
	return attack

func limited(p: Vector2, id: int, k: float) -> Vector2:
	var r: float = float(HIT[id]) * k + 10.0
	var tl: = viewport_safe.position + Vector2(r, r + 180.0)
	var br: = viewport_safe.end - Vector2(r, r + (9.0 if id == 2 else 0.0))
	return p.clamp(tl, Vector2(maxf(tl.x, br.x), maxf(tl.y, br.y)))

func definition(id: int, layout: Dictionary) -> Vector3:
	if layout.has(id): return layout[id]
	var p: Vector2 = (default_at(id) - viewport_safe.position) / viewport_safe.size
	return Vector3(p.x, p.y, 1.0)

func place(id: int, layout: Dictionary) -> Vector2:
	var v: = definition(id, layout)
	var p: = viewport_safe.position + viewport_safe.size * Vector2(v.x, v.y)
	return limited(p, id, v.z)

func active() -> bool:
	return not committed.is_empty() or not move_float or attack_float

func route(point: Vector2) -> int:

	if not viewport_safe.has_point(point) or point.y < viewport_safe.position.y + 177.0: return 0
	var control: = hit(point, committed, HIT)
	if control > 0: return control
	var split: = viewport_safe.get_center().x
	if move_float and point.x < split - 8.0: return 1
	if attack_float and point.x >= split + 8.0: return 2
	return 0

func controls(anchors: Dictionary = {}) -> Dictionary:
	var result: Dictionary = {}
	if not active(): return result
	for id in range(1, 7):
		var floating: = id == 1 and move_float or id == 2 and attack_float
		if id == 1 and floating and not anchors.has(id): continue
		var scale: float = definition(id, committed).z
		var center: Vector2 = limited(anchors[id], id, scale) if anchors.has(id) and floating else place(id, committed)
		result[id] = [center, scale, id == 2 and floating and not anchors.has(id)]
	return result

func hit(point: Vector2, layout: Dictionary, size_table: Array) -> int:
	var lowest: = INF
	var found: = 0
	for id in range(1, 7):
		var k: float = definition(id, layout).z
		var distance: = point.distance_squared_to(place(id, layout))
		if distance <= pow(float(size_table[id]) * k, 2.0) and distance < lowest:
			found = id;lowest = distance
	return found

func candidate(id: int, p: Vector2, k: float) -> bool:
	p = limited(p, id, k)
	for j in range(1, 7):
		if j == id: continue
		var reach: float = float(HIT[id]) * k + float(HIT[j]) * definition(j, draft).z + 5.0
		if p.distance_squared_to(place(j, draft)) < reach * reach:
			message = "Разведите кнопки, чтобы нажатия не пересекались."
			return false
	var unit: Vector2 = (p - viewport_safe.position) / viewport_safe.size
	if draft.is_empty():
		for j in range(1, 7): draft[j] = definition(j, {})
	draft[id] = Vector3(unit.x, unit.y, k)
	message = ""
	queue_redraw()
	return true

func begin() -> void :
	open = true
	editing = false
	draft = committed.duplicate()
	draft_fps = fps
	draft_move_float = move_float;draft_attack_float = attack_float
	draft_audio_muted = audio_muted
	pointer = -1;dragged_id = 0;armed = ""
	message = ""
	queue_redraw()

func close() -> void :
	open = false
	editing = false
	pointer = -1;dragged_id = 0;armed = ""
	queue_redraw()

func action(which: String) -> void :
	match which:
		"fps60": draft_fps = 60
		"fps30": draft_fps = 30
		"audio": draft_audio_muted = not draft_audio_muted
		"move_mode": draft_move_float = not draft_move_float
		"attack_mode": draft_attack_float = not draft_attack_float
		"edit": editing = not editing;message = ""
		"reset": draft.clear();selected = 2;draft_move_float = true;draft_attack_float = false;message = "Раскладка сброшена. Нажмите «Сохранить»."
		"less", "more":
			var k: float = definition(selected, draft).z
			var new_k: = clampf(snappedf(k + (0.1 if which == "more" else - 0.1), 0.05), 0.8, 1.45)
			if not is_equal_approx(new_k, k): candidate(selected, place(selected, draft), new_k)
		"back": close()
		"save":
			committed = draft.duplicate()
			fps = draft_fps
			move_float = draft_move_float;attack_float = draft_attack_float
			audio_muted = draft_audio_muted
			apply_cap()
			saved.emit(committed.duplicate(), fps, move_float, attack_float, audio_muted)
			close()
	queue_redraw()

func which_button(p: Vector2) -> String:
	for k in buttons():
		if buttons()[k].has_point(p): return k
	return ""

func input_event(e: InputEvent) -> bool:
	if not open and not allowed: return false
	if e is InputEventKey:
		if open and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE: close();return true
		return open
	var id: = -1
	var mode: = -1
	var p: = Vector2.ZERO
	if e is InputEventScreenTouch:
		id = e.index;p = e.position;mode = 0 if e.pressed else 2
	elif e is InputEventScreenDrag:
		id = e.index;p = e.position;mode = 1
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		id = 100;p = e.position;mode = 0 if e.pressed else 2
	elif e is InputEventMouseMotion:
		id = 100;p = e.position;mode = 1
	if mode < 0: return open
	if not open:
		if mode == 0 and launcher().has_point(p): begin();return true
		return false
	if mode == 0 and pointer < 0:
		pointer = id;armed = which_button(p)
		if armed.is_empty() and editing:
			dragged_id = hit(p, draft, RAD)
			if dragged_id > 0:
				selected = dragged_id
				drag_start = p
				drag_offset = place(selected, draft) - p
		queue_redraw()
	elif id == pointer and mode == 1 and dragged_id > 0 and p.distance_squared_to(drag_start) > 9.0:
		candidate(dragged_id, p + drag_offset, definition(dragged_id, draft).z)
		queue_redraw()
	elif id == pointer and mode == 2:
		var final_action: = armed
		pointer = -1;armed = "";dragged_id = 0
		if not final_action.is_empty() and final_action == which_button(p): action(final_action)
	return true

func text_at(s: String, p: Vector2, px: int, color: Color = PALE, center: bool = false) -> void :
	if center: p.x -= FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
	draw_string(FONT, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func tile(rect: Rect2, bg: Color, edge: Color) -> void :
	var k: = Vector2i(bg.to_rgba32(), edge.to_rgba32())
	var st: StyleBoxFlat = style_cache.get(k)
	if st == null:
		st = StyleBoxFlat.new();st.bg_color = bg;st.border_color = edge
		st.set_corner_radius_all(8);st.set_border_width_all(1);style_cache[k] = st
	draw_style_box(st, rect)

func label_button(r: Rect2, s: String, chosen: bool = false) -> void :
	tile(r, Color("3c352b") if chosen else Color("273e49"), GOLD if chosen else Color("526b74"))
	text_at(s, r.get_center() + Vector2(0, 5), 14, PALE, true)

func _draw() -> void :
	if not open:
		if allowed: label_button(launcher(), "НАСТРОЙКИ")
		return
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0.035, 0.06, 0.076, 0.98 if not editing else 0.93))
	var top: = toolbar()
	tile(top, INK, Color("50646a"))
	text_at("Настройки", top.position + Vector2(14, 29), 23)
	var names: = {"fps60": "60 FPS", "fps30": "30 FPS", "edit": "РАСКЛАДКА", "save": "СОХРАНИТЬ", "back": "НАЗАД", "less": "−", "more": "+", "reset": "СБРОСИТЬ"}
	names["audio"] = "ЗВУК · " + ("ВЫКЛ" if draft_audio_muted else "ВКЛ")
	names["move_mode"] = "ДВИЖЕНИЕ · " + ("ПОД ПАЛЬЦЕМ" if draft_move_float else "ФИКСИРОВАНО")
	names["attack_mode"] = "АТАКА · " + ("ПОД ПАЛЬЦЕМ" if draft_attack_float else "ФИКСИРОВАНО")
	var menu: = buttons()
	for k in menu:
		label_button(menu[k], names[k], (k == "fps60" and draft_fps == 60) or (k == "fps30" and draft_fps == 30) or (k == "edit" and editing) or k == "save")
	var x: = top.position.x + 14
	var y: = top.position.y + 109
	if editing:
		var q: = definition(selected, draft)
		text_at("%s · %d%%" % [NAMES[selected], roundi(q.z * 100.0)], Vector2(x + 122, y), 14, GOLD)
		text_at("Перетащите фиксированную кнопку. Для любого режима размер меняется через − и +.", Vector2(x, top.end.y + 26), 14, DIM)
		if not message.is_empty(): text_at(message, Vector2(x, top.end.y + 47), 13, GOLD)
		for id in range(1, 7):
			var p: = place(id, draft)
			var r: float = float(RAD[id]) * definition(id, draft).z
			draw_circle(p, r, Color("283d49") if id != selected else Color("594b39"), true, -1, true)
			draw_arc(p, r, 0.0, TAU, 56, GOLD if id == selected else Color("7896a0"), 2, true)
			text_at(NAMES[id], p + Vector2(0, 4), int(clampf(r * 0.3, 9, 16)), PALE, true)
	else:
		text_at("Музыка и эффекты. 30 FPS снижает нагрузку, не меняя скорость боя.", Vector2(x + 169, y), 14, DIM)
		text_at("Управление", Vector2(x, top.end.y + 55), 24, GOLD)
		text_at("Под пальцем: движение в левой половине, атака в правой.", Vector2(x, top.end.y + 159), 15, PALE)
		text_at("Коснитесь для удара или потяните для прицеливания.", Vector2(x, top.end.y + 186), 14, DIM)
		text_at("В «Раскладке» можно перетащить и увеличить кнопки. Затем нажмите «Сохранить».", Vector2(x, top.end.y + 216), 14, DIM)

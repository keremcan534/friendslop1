class_name PropPainter
extends RefCounted
## Placeholder drawings for the wall props, keyed by the prop ids in data/shift/wall_layout.json.
## Drop art/sprites/<prop id>/idle_01.png in and RoomProp uses that picture instead.

static func paint(ci: CanvasItem, id: String, size: Vector2, s: Dictionary, time: float) -> void:
	match id:
		"doorway": _doorway(ci, size, s, time)
		"wall_pipe": _wall_pipe(ci, size, s, time)
		"lamp": _lamp(ci, size, s, time)
		"light_switch": _light_switch(ci, size, s, time)
		"heater": _heater(ci, size, s, time)
		"puddle": _puddle(ci, size, s, time)
		"shutter": _shutter(ci, size, s, time)
		"shutter_handle": _shutter_handle(ci, size, s)
		"peephole": _peephole(ci, size, s)
		"wipe_cloth": _wipe_cloth(ci, size, s, time)
		"tool_board": _tool_board(ci, size)
		"harmonica": _harmonica(ci, size, s, time)
		"dirty_rag": _dirty_rag(ci, size, s)
		"slam_lever": _slam_lever(ci, size, s)
		"hush_sign": _hush_sign(ci, size, s, time)
		"service_bell": _service_bell(ci, size, s)
		"dirty_stack": _dirty_stack(ci, size, s)
		"sink_water": _sink_water(ci, size, s, time)
		"water_gauge": _water_gauge(ci, size, s, time)
		"drain_plug": _drain_plug(ci, size, s)
		"boiler_pipe": _boiler_pipe(ci, size, s, time)
		"vent": _vent(ci, size, s, time)
		"broom": _broom(ci, size, s)
		"gauge": _gauge(ci, size, s, time)
		"valve": _valve(ci, size, s, time)
		"rack": _rack(ci, size, s, time)
		_:
			Ink.box(ci, Rect2(Vector2.ZERO, size), Ink.PAPER)
			Ink.text(ci, size * 0.5, id, 20)

# --- Left wall -------------------------------------------------------------------------------

static func _doorway(ci: CanvasItem, size: Vector2, s: Dictionary, time: float) -> void:
	var frame := 46.0
	Ink.box(ci, Rect2(Vector2.ZERO, size), Ink.WOOD, 6.0)
	for i in range(1, 6):
		var y := size.y * float(i) / 6.0
		Ink.line(ci, Vector2(8, y), Vector2(frame - 6, y + 14), 2.0, Ink.WOOD_DARK)
		Ink.line(ci, Vector2(size.x - frame + 6, y), Vector2(size.x - 8, y - 12), 2.0, Ink.WOOD_DARK)
	var hole := Rect2(frame, frame, size.x - frame * 2.0, size.y - frame)
	Ink.box(ci, hole, Ink.DARK, 5.0)
	# A corridor fading into black gives the shadow something to stand in.
	var far := Rect2(hole.position + hole.size * Vector2(0.3, 0.2), hole.size * Vector2(0.4, 0.62))
	var tone := Color(0.17, 0.13, 0.10)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(hole.position.x, hole.end.y), Vector2(hole.end.x, hole.end.y), far.end, Vector2(far.position.x, far.end.y)]), tone)
	for corner in [hole.position, Vector2(hole.end.x, hole.position.y)]:
		Ink.line(ci, corner, far.position if corner.x < size.x * 0.5 else Vector2(far.end.x, far.position.y), 2.5, tone)
	ci.draw_rect(far, Color(0.03, 0.025, 0.025))
	var presence := float(s.get("presence", 0.0))
	if presence <= 0.01:
		return
	MonsterPainter.door_shadow(ci, Vector2(size.x * 0.5, hole.end.y), MonsterPainter.door_half_size(hole.size, presence, time), presence, time)

static func _wall_pipe(ci: CanvasItem, size: Vector2, s: Dictionary, time: float) -> void:
	var mid := size.x * 0.5
	Ink.box(ci, Rect2(mid - 26, 0, 52, size.y), Ink.STEEL, 5.0)
	ci.draw_rect(Rect2(mid - 16, 4, 9, size.y - 8), Color(Ink.STEEL_LIGHT, 0.7))
	for y in [0.18, 0.55, 0.9]:
		Ink.box(ci, Rect2(mid - 38, size.y * y, 76, 34), Ink.STEEL_DARK, 4.0, 6.0)
		Ink.bolt(ci, Vector2(mid - 24, size.y * y + 17), 5.0)
		Ink.bolt(ci, Vector2(mid + 24, size.y * y + 17), 5.0)
	if bool(s.get("leaking", false)):
		for i in range(3):
			var fall := fposmod(time * 0.9 + float(i) * 0.33, 1.0)
			Ink.oval(ci, Vector2(mid + 30, size.y * 0.93 + fall * size.y * 0.07), 6.0, 10.0, Ink.MURK.lightened(0.25), 2.0)

static func _lamp(ci: CanvasItem, size: Vector2, s: Dictionary, _time: float) -> void:
	var lit := bool(s.get("lit", true))
	# The kitchen painting already has this lamp, but the shutter now hides its bulb.
	var painted := bool(s.get("painted_in_backdrop", false))
	var mid := size.x * 0.5
	var bulb := Vector2(mid, size.y * (0.98 if painted else 0.80))
	if lit:
		var glow := float(s.get("glow", 1.0))
		for i in range(4):
			ci.draw_circle(bulb, 60.0 + 46.0 * float(i), Color(Ink.GLOW, 0.085 * glow))
	if not painted:
		Ink.line(ci, Vector2(mid, 0), Vector2(mid, size.y * 0.42), 6.0)
		Ink.shape(ci, PackedVector2Array([
			Vector2(mid - 20, size.y * 0.38), Vector2(mid + 20, size.y * 0.38),
			Vector2(size.x - 4, size.y * 0.70), Vector2(4, size.y * 0.70)
		]), Color(0.32, 0.38, 0.33), 5.0)
		Ink.oval(ci, Vector2(mid, size.y * 0.70), size.x * 0.48, 9.0, Color(0.20, 0.22, 0.19), 4.0)
	else:
		Ink.box(ci, Rect2(mid - 17, size.y * 0.64, 34, 24), Ink.BRASS_DARK, 4.0, 5.0)
	var bulb_size := Vector2(32, 40) if painted else Vector2(24, 30)
	Ink.oval(ci, bulb, bulb_size.x, bulb_size.y, Ink.GLOW if lit else Color(0.36, 0.33, 0.28), 4.0)
	if lit:
		Ink.oval(ci, bulb + Vector2(0, 4), bulb_size.x * 0.5, bulb_size.y * 0.5, Color(1, 0.97, 0.86), 0.0)

static func _light_switch(ci: CanvasItem, size: Vector2, s: Dictionary, time: float) -> void:
	var plate := Rect2(size.x * 0.12, 0, size.x * 0.76, size.y * 0.82)
	Ink.box(ci, plate, Ink.BRASS, 5.0, 14.0)
	Ink.box(ci, plate.grow(-13), Ink.BRASS_DARK, 3.0, 8.0)
	Ink.bolt(ci, Vector2(size.x * 0.5, 11), 5.0)
	Ink.bolt(ci, Vector2(size.x * 0.5, plate.end.y - 11), 5.0)
	var on := bool(s.get("on", true))
	var hinge := plate.get_center()
	var tip := hinge + Vector2(0, -56 if on else 56)
	Ink.line(ci, hinge, tip, 24.0)
	Ink.line(ci, hinge, tip, 15.0, Ink.CREAM)
	Ink.oval(ci, tip, 17.0, 17.0, Ink.CREAM, 4.0)
	Ink.oval(ci, hinge, 15.0, 15.0, Ink.STEEL, 4.0)
	ci.draw_circle(plate.position + Vector2(18, 20), 6.0, Ink.GLOW if bool(s.get("lit", true)) else Ink.WARN.darkened(0.3))
	if bool(s.get("shorted", false)):
		Ink.sparks(ci, hinge, time, 78.0)

static func _heater(ci: CanvasItem, size: Vector2, s: Dictionary, time: float) -> void:
	var body := Rect2(8, 24, size.x - 16, size.y - 54)
	Ink.box(ci, body, Ink.STEEL_DARK, 6.0, 22.0)
	var heat := float(s.get("heat", 0.0))
	for i in range(5):
		var y := body.position.y + 34.0 + float(i) * (body.size.y - 62.0) / 4.0
		var coil := Color(0.30, 0.22, 0.18).lerp(Color(0.98, 0.52, 0.22), heat * (0.86 + 0.14 * sin(time * 3.0 + float(i))))
		Ink.line(ci, Vector2(body.position.x + 26, y), Vector2(body.end.x - 26, y), 13.0)
		Ink.line(ci, Vector2(body.position.x + 26, y), Vector2(body.end.x - 26, y), 7.0, coil)
	for x in [0.33, 0.66]:
		Ink.line(ci, Vector2(size.x * x, body.position.y + 8), Vector2(size.x * x, body.end.y - 8), 5.0)
	Ink.box(ci, Rect2(30, size.y - 30, 44, 26), Ink.STEEL, 4.0)
	Ink.box(ci, Rect2(size.x - 74, size.y - 30, 44, 26), Ink.STEEL, 4.0)
	# The hum, drawn: little waves above the heater while it runs.
	if heat > 0.2:
		for i in range(3):
			var points := PackedVector2Array()
			for k in range(9):
				points.append(Vector2(size.x * (0.28 + 0.22 * float(i)) + float(k) * 6.0 - 24.0, 8.0 + sin(time * 5.0 + float(k) * 0.9 + float(i)) * 5.0))
			ci.draw_polyline(points, Color(Ink.GLOW, 0.5 * heat), 3.0, true)

static func _puddle(ci: CanvasItem, size: Vector2, s: Dictionary, time: float) -> void:
	var amount := float(s.get("amount", 0.0))
	if amount <= 0.01:
		return
	var center := size * 0.5
	var rx := size.x * 0.5 * lerpf(0.18, 1.0, amount)
	var ry := size.y * 0.5 * lerpf(0.3, 1.0, amount)
	Ink.oval(ci, center, rx, ry, Color(Ink.MURK, 0.88), 4.0)
	Ink.oval(ci, center + Vector2(-rx * 0.2, -ry * 0.15), rx * 0.55, ry * 0.45, Color(Ink.MURK.lightened(0.18), 0.8), 0.0)
	for i in range(3):
		var x := center.x + rx * (-0.5 + 0.42 * float(i)) + sin(time * 1.4 + float(i)) * 9.0
		Ink.line(ci, Vector2(x - 36, center.y - ry * 0.3), Vector2(x + 30, center.y - ry * 0.36), 4.0, Color(Ink.CREAM, 0.45))
	if bool(s.get("shorted", false)):
		Ink.sparks(ci, center + Vector2(rx * 0.45, -10), time + 0.4, 90.0)

# --- Centre wall -----------------------------------------------------------------------------

static func _shutter(ci: CanvasItem, size: Vector2, s: Dictionary, time: float) -> void:
	var open := float(s.get("open", 0.0))
	var shake := float(s.get("shake", 0.0)) * sin(time * 62.0) * 5.0
	var drop := size.y * (1.0 - open)
	Ink.box(ci, Rect2(-6, -18, size.x + 12, 24), Ink.STEEL_DARK, 5.0)
	if drop > 4.0:
		var slat := size.y / 9.0
		# Slats are pinned to the bottom edge so they visibly travel upward.
		var y := drop
		var index := 0
		while y > 0.0:
			var top := maxf(0.0, y - slat)
			var tone := Ink.STEEL if index % 2 == 0 else Ink.STEEL.darkened(0.10)
			ci.draw_rect(Rect2(shake, top, size.x, y - top), tone)
			Ink.line(ci, Vector2(shake, y), Vector2(size.x + shake, y), 3.5)
			ci.draw_rect(Rect2(shake + 6, top + 4, size.x - 12, 4), Color(Ink.STEEL_LIGHT, 0.55))
			y = top
			index += 1
		Ink.box(ci, Rect2(shake - 2, drop - 16, size.x + 4, 20), Ink.STEEL_DARK, 4.0)
		Ink.line(ci, Vector2(3, 0), Vector2(3, drop), 6.0)
		Ink.line(ci, Vector2(size.x - 3, 0), Vector2(size.x - 3, drop), 6.0)
	# Something pressing against the slats bends the light under the sill.
	var shadow := float(s.get("shadow", 0.0))
	if shadow > 0.0 and open <= 0.0:
		Ink.oval(ci, Vector2(size.x * (0.5 + 0.28 * sin(time * 0.7)), size.y - 5), 92.0, 9.0, Color(Ink.DARK, 0.85 * shadow), 0.0)

static func _shutter_handle(ci: CanvasItem, size: Vector2, s: Dictionary) -> void:
	if float(s.get("open", 0.0)) > 0.05:
		return
	var pressed := 5.0 if bool(s.get("pressed", false)) else 0.0
	var y := size.y * 0.42 + pressed
	for x in [0.14, 0.86]:
		Ink.box(ci, Rect2(size.x * x - 18, y - 26, 36, 52), Ink.STEEL_DARK, 4.0, 8.0)
		Ink.bolt(ci, Vector2(size.x * x, y - 14), 5.0)
	Ink.line(ci, Vector2(size.x * 0.14, y + 10), Vector2(size.x * 0.86, y + 10), 28.0)
	Ink.line(ci, Vector2(size.x * 0.14, y + 10), Vector2(size.x * 0.86, y + 10), 19.0, Ink.BRASS)
	Ink.line(ci, Vector2(size.x * 0.2, y + 5), Vector2(size.x * 0.8, y + 5), 4.0, Ink.CREAM)

static func _peephole(ci: CanvasItem, size: Vector2, s: Dictionary) -> void:
	if float(s.get("open", 0.0)) > 0.05:
		return
	var center := Vector2(size.x * 0.5, size.y * 0.44)
	Ink.oval(ci, center, 62.0, 62.0, Ink.BRASS, 6.0)
	Ink.oval(ci, center, 45.0, 45.0, Ink.BRASS_DARK, 4.0)
	Ink.oval(ci, center, 36.0, 36.0, Color(0.05, 0.05, 0.06), 4.0)
	ci.draw_circle(center, 34.0, Color(Ink.STEAM, 0.85 * float(s.get("fog", 0.0))))
	ci.draw_arc(center, 25.0, PI * 1.05, PI * 1.5, 10, Color(Ink.CREAM, 0.7), 5.0, true)
	for i in range(4):
		var angle := PI * 0.25 + PI * 0.5 * float(i)
		Ink.bolt(ci, center + Vector2(cos(angle), sin(angle)) * 53.0, 4.5)

static func _wipe_cloth(ci: CanvasItem, size: Vector2, s: Dictionary, time: float) -> void:
	if float(s.get("open", 0.0)) > 0.05:
		return
	var sway := sin(time * 26.0) * 14.0 if bool(s.get("wiping", false)) else 0.0
	var mid := size.x * 0.5 + sway
	Ink.bolt(ci, Vector2(size.x * 0.5, 10), 8.0)
	Ink.shape(ci, PackedVector2Array([
		Vector2(size.x * 0.5, 10), Vector2(mid + 30, 34), Vector2(mid + 38, 80), Vector2(mid + 14, 72),
		Vector2(mid - 6, 86), Vector2(mid - 36, 74), Vector2(mid - 28, 32)
	]), Ink.CREAM, 4.0)
	Ink.line(ci, Vector2(mid - 12, 34), Vector2(mid - 16, 70), 3.0, Ink.PAPER.darkened(0.2))
	Ink.line(ci, Vector2(mid + 12, 34), Vector2(mid + 16, 66), 3.0, Ink.PAPER.darkened(0.2))

static func _tool_board(ci: CanvasItem, size: Vector2) -> void:
	Ink.box(ci, Rect2(Vector2.ZERO, size), Ink.WOOD, 6.0, 10.0)
	for i in range(1, 4):
		var y := size.y * float(i) / 4.0
		Ink.line(ci, Vector2(8, y), Vector2(size.x - 8, y + 5), 2.0, Ink.WOOD_DARK)
	for corner in [Vector2(18, 18), Vector2(size.x - 18, 18), Vector2(18, size.y - 18), size - Vector2(18, 18)]:
		Ink.bolt(ci, corner, 6.0)

static func _harmonica(ci: CanvasItem, size: Vector2, s: Dictionary, time: float) -> void:
	var held := float(s.get("held", 0.0))
	var lift := -12.0 if held > 0.0 else 0.0
	var body := Rect2(12, size.y * 0.30 + lift, size.x - 24, 46)
	Ink.box(ci, body, Ink.BRASS, 4.5, 12.0)
	Ink.box(ci, Rect2(body.position + Vector2(8, 13), Vector2(body.size.x - 16, 20)), Ink.WOOD_DARK, 3.0)
	for i in range(1, 8):
		var x := body.position.x + 8.0 + (body.size.x - 16.0) * float(i) / 8.0
		Ink.line(ci, Vector2(x, body.position.y + 13), Vector2(x, body.position.y + 33), 3.0, Ink.BRASS)
	if held > 0.0:
		ci.draw_rect(Rect2(body.position.x, body.end.y + 8, body.size.x * held, 8), Ink.GLOW)
		for i in range(3):
			var life := fposmod(time * 1.3 + float(i) * 0.33, 1.0)
			Ink.text(ci, Vector2(30.0 + float(i) * 44.0, body.position.y - life * 62.0), "♪", 34, Color(Ink.CREAM, 1.0 - life))

static func _dirty_rag(ci: CanvasItem, size: Vector2, s: Dictionary) -> void:
	var used := float(s.get("used", 0.0))
	var bucket := Rect2(size.x * 0.18, size.y * 0.36, size.x * 0.64, size.y * 0.36)
	Ink.shape(ci, PackedVector2Array([
		bucket.position, Vector2(bucket.end.x, bucket.position.y),
		bucket.end - Vector2(10, 0), Vector2(bucket.position.x + 10, bucket.end.y)
	]), Ink.STEEL, 4.5)
	Ink.oval(ci, Vector2(size.x * 0.5, bucket.position.y), bucket.size.x * 0.5, 11.0, Ink.MURK, 4.0)
	Ink.shape(ci, PackedVector2Array([
		Vector2(size.x * 0.34, bucket.position.y - 24), Vector2(size.x * 0.60, bucket.position.y - 30),
		Vector2(size.x * 0.74, bucket.position.y + 26), Vector2(size.x * 0.60, bucket.position.y + 14),
		Vector2(size.x * 0.48, bucket.position.y + 34), Vector2(size.x * 0.36, bucket.position.y + 12)
	]), Color(0.55, 0.50, 0.36), 4.0)
	if used > 0.0:
		for i in range(6):
			var angle := -PI * (0.12 + 0.15 * float(i))
			Ink.oval(ci, Vector2(size.x * 0.5, bucket.position.y) + Vector2(cos(angle), sin(angle)) * (1.0 - used) * 120.0, 8.0, 8.0, Ink.MURK.lightened(0.2), 2.5)

static func _slam_lever(ci: CanvasItem, size: Vector2, s: Dictionary) -> void:
	var slam := float(s.get("used", 0.0))
	Ink.box(ci, Rect2(size.x * 0.3, 20, size.x * 0.4, size.y * 0.72), Ink.STEEL_DARK, 5.0, 10.0)
	Ink.line(ci, Vector2(size.x * 0.5, 40), Vector2(size.x * 0.5, size.y * 0.66), 9.0, Ink.DARK)
	var knob := Vector2(size.x * 0.5, lerpf(52.0, size.y * 0.62, slam))
	Ink.line(ci, knob - Vector2(size.x * 0.42, 0), knob + Vector2(size.x * 0.42, 0), 32.0)
	Ink.line(ci, knob - Vector2(size.x * 0.42, 0), knob + Vector2(size.x * 0.42, 0), 22.0, Ink.WARN)
	Ink.line(ci, knob + Vector2(-size.x * 0.36, -5), knob + Vector2(size.x * 0.36, -5), 4.0, Color(Ink.CREAM, 0.6))

static func _hush_sign(ci: CanvasItem, size: Vector2, s: Dictionary, time: float) -> void:
	var listening := float(s.get("listening", 0.0))
	var alert := bool(s.get("alert", false))
	var card := Rect2(6, 10, size.x - 12, size.y - 56)
	Ink.line(ci, Vector2(size.x * 0.5, 0), Vector2(size.x * 0.2, 16), 3.0)
	Ink.line(ci, Vector2(size.x * 0.5, 0), Vector2(size.x * 0.8, 16), 3.0)
	var pulse := 0.5 + 0.5 * sin(time * 9.0)
	Ink.box(ci, card, Ink.CREAM.lerp(Ink.WARN, 0.55 * pulse if alert else 0.0), 5.0, 8.0)
	var face := card.get_center() + Vector2(0, -8)
	Ink.oval(ci, face, 44.0, 50.0, Ink.PAPER, 4.5)
	Ink.line(ci, face + Vector2(-26, -14), face + Vector2(-8, -10), 5.0)
	Ink.line(ci, face + Vector2(26, -14), face + Vector2(8, -10), 5.0)
	Ink.oval(ci, face + Vector2(0, 20), 13.0, 9.0, Ink.WOOD_DARK, 3.0)
	Ink.line(ci, face + Vector2(6, 62), face + Vector2(0, 8), 19.0)
	Ink.line(ci, face + Vector2(6, 62), face + Vector2(0, 8), 12.0, Ink.CREAM)
	if listening > 0.0:
		ci.draw_rect(Rect2(card.position + Vector2(8, card.size.y - 16), Vector2((card.size.x - 16) * listening, 9)), Ink.WARN)

static func _service_bell(ci: CanvasItem, size: Vector2, s: Dictionary) -> void:
	var used := float(s.get("used", 0.0))
	var base := Vector2(size.x * 0.5, size.y * 0.72)
	var lean := sin(used * 34.0) * 7.0 * used
	Ink.oval(ci, base + Vector2(0, 8), 70.0, 22.0, Ink.WOOD_DARK, 5.0)
	var dome := PackedVector2Array()
	for i in range(15):
		var angle := PI + PI * float(i) / 14.0
		dome.append(base + Vector2(cos(angle) * 58.0 + lean, sin(angle) * 66.0))
	Ink.shape(ci, dome, Ink.BRASS, 5.0)
	ci.draw_arc(base + Vector2(lean, 0), 44.0, PI * 1.12, PI * 1.42, 8, Ink.CREAM, 6.0, true)
	Ink.line(ci, base + Vector2(lean, -66), base + Vector2(lean, -78 + used * 8.0), 9.0)
	Ink.oval(ci, base + Vector2(lean, -82 + used * 8.0), 12.0, 10.0, Ink.BRASS, 4.0)
	if used > 0.0:
		for side in [-1.0, 1.0]:
			ci.draw_arc(base + Vector2(0, -36), 70.0 + (1.0 - used) * 50.0, PI * 0.5 - side * PI * 0.5 - 0.5, PI * 0.5 - side * PI * 0.5 + 0.5, 8, Color(Ink.CREAM, used), 5.0, true)

static func _dirty_stack(ci: CanvasItem, size: Vector2, s: Dictionary) -> void:
	var count := int(s.get("count", 0))
	var y := size.y - 14.0
	for i in range(mini(count, 12)):
		var lean := sin(float(i) * 1.9) * 9.0
		var center := Vector2(size.x * 0.5 + lean, y - float(i) * 18.0)
		Ink.oval(ci, center, 82.0, 17.0, Ink.CREAM.darkened(0.08 + 0.05 * float(i % 3)), 4.0)
		Ink.oval(ci, center + Vector2(-20 + 13 * (i % 4), -2), 24.0, 6.0, Color(0.42, 0.33, 0.18, 0.85), 0.0)

static func _sink_water(ci: CanvasItem, size: Vector2, s: Dictionary, time: float) -> void:
	var level := float(s.get("level", 0.0))
	if level < 0.12:
		return
	var center := Vector2(size.x * 0.5, size.y * 0.52 - level * 20.0)
	var grow := lerpf(0.6, 1.0, level)
	Ink.oval(ci, center, size.x * 0.43 * grow, size.y * 0.40 * grow, Color(Ink.MURK, 0.30 + 0.55 * level), 3.0 if level > 0.55 else 0.0)
	for i in range(4):
		var x := center.x + size.x * 0.24 * grow * sin(float(i) * 1.7 + time * 0.3)
		var y := center.y + size.y * 0.2 * grow * cos(float(i) * 2.3)
		Ink.line(ci, Vector2(x - 34, y), Vector2(x + 34, y - 3), 3.0, Color(Ink.CREAM, 0.30 * level))
	if bool(s.get("leaking", false)):
		for i in range(5):
			var x := size.x * (0.14 + 0.18 * float(i))
			var flow := 0.8 + 0.2 * sin(time * 7.0 + float(i) * 1.8)
			Ink.line(ci, Vector2(x, size.y * 0.86), Vector2(x, size.y * 0.86 + 150.0 * flow), 17.0, Color(Ink.LINE, 0.7))
			Ink.line(ci, Vector2(x, size.y * 0.86), Vector2(x, size.y * 0.86 + 148.0 * flow), 11.0, Color(Ink.MURK.lightened(0.15), 0.95))

static func _water_gauge(ci: CanvasItem, size: Vector2, s: Dictionary, time: float) -> void:
	var tube := Rect2(6, 6, size.x - 12, size.y - 12)
	Ink.box(ci, tube.grow(6), Ink.BRASS, 4.0, 14.0)
	Ink.box(ci, tube, Color(0.16, 0.15, 0.13), 3.0, 9.0)
	var level := float(s.get("level", 0.0))
	var danger := level >= float(s.get("leak_at", 0.8))
	var height := (tube.size.y - 8.0) * level
	var tone := Ink.WARN if danger and sin(time * 12.0) > 0.0 else Ink.MURK.lightened(0.2)
	ci.draw_rect(Rect2(tube.position.x + 4, tube.end.y - 4 - height, tube.size.x - 8, height), tone)
	var mark := tube.end.y - 4.0 - (tube.size.y - 8.0) * float(s.get("leak_at", 0.8))
	Ink.line(ci, Vector2(0, mark), Vector2(size.x, mark), 4.0, Ink.WARN)

static func _drain_plug(ci: CanvasItem, size: Vector2, s: Dictionary) -> void:
	var pulled := float(s.get("draining", 0.0))
	var top := Vector2(size.x * 0.5, 0)
	var plug := Vector2(size.x * 0.5, size.y * 0.52 - pulled * 22.0)
	var beads := 7
	for i in range(beads):
		Ink.oval(ci, top.lerp(plug - Vector2(0, 22), float(i) / float(beads - 1)), 5.5, 5.5, Ink.STEEL_LIGHT, 2.5)
	Ink.oval(ci, plug, 40.0, 24.0, Color(0.20, 0.18, 0.17), 5.0)
	Ink.oval(ci, plug - Vector2(0, 9), 33.0, 16.0, Color(0.31, 0.28, 0.26), 4.0)
	ci.draw_arc(plug - Vector2(0, 21), 12.0, 0.0, TAU, 14, Ink.STEEL_LIGHT, 5.0, true)

# --- Right wall ------------------------------------------------------------------------------

static func _boiler_pipe(ci: CanvasItem, size: Vector2, s: Dictionary, time: float) -> void:
	var level := int(s.get("warning", 0))
	var tremble := sin(time * 70.0) * 2.5 * float(level)
	var mid := size.x * 0.5 + tremble
	Ink.box(ci, Rect2(mid - 34, 0, 68, 190), Ink.STEEL, 5.0)
	Ink.box(ci, Rect2(mid - 48, 120, 96, 34), Ink.STEEL_DARK, 4.0, 6.0)
	var tank := Rect2(mid - 150, 158, 300, 830)
	Ink.box(ci, tank, Ink.STEEL.lerp(Color(0.62, 0.36, 0.26), 0.16 * float(level)), 7.0, 58.0)
	ci.draw_rect(Rect2(tank.position + Vector2(26, 60), Vector2(18, tank.size.y - 120)), Color(Ink.STEEL_LIGHT, 0.55))
	Ink.shade(ci, Rect2(tank.position.x + 190, tank.position.y + 40, 104, tank.size.y - 80), 0.0, 0.4)
	for y in [0.12, 0.44, 0.76]:
		var band: float = tank.position.y + tank.size.y * y + 200.0
		if band > tank.end.y - 40.0:
			continue
		Ink.box(ci, Rect2(tank.position.x - 6, band, tank.size.x + 12, 26), Ink.STEEL_DARK, 4.0)
		for i in range(5):
			Ink.bolt(ci, Vector2(tank.position.x + 24.0 + 63.0 * float(i), band + 13), 5.0)
	Ink.box(ci, Rect2(mid - 62, 890, 124, 74), Ink.DARK, 5.0, 10.0)
	ci.draw_rect(Rect2(mid - 48, 904, 96, 46), Color(0.95, 0.50, 0.20, 0.55 + 0.2 * sin(time * 6.0)))
	for i in range(1, 5):
		Ink.line(ci, Vector2(mid - 48.0 + 19.0 * float(i), 902), Vector2(mid - 48.0 + 19.0 * float(i), 952), 5.0)
	Ink.steam(ci, Vector2(mid + 30, 128), Vector2(80, -130), 0.35 * float(level) + 0.9 * float(s.get("venting", 0.0)), time)
	Ink.steam(ci, Vector2(mid - 30, 128), Vector2(-90, -120), 0.3 * float(level) + 0.9 * float(s.get("venting", 0.0)), time + 0.5)

static func _vent(ci: CanvasItem, size: Vector2, s: Dictionary, time: float) -> void:
	var active := bool(s.get("active", false))
	var danger := float(s.get("danger", 0.0))
	var jolt := float(s.get("hit", 0.0))
	var shake := Vector2.ZERO
	if active:
		shake = Vector2(sin(time * 47.0), cos(time * 39.0)) * (1.5 + danger * 4.0)
	shake += Vector2(0, -10.0 * jolt)
	var body := Rect2(shake + Vector2(0, 0), Vector2(size.x, size.y * 0.8))
	Ink.box(ci, body, Ink.STEEL, 6.0, 12.0)
	var hole := body.grow(-32)
	Ink.box(ci, hole, Color(0.035, 0.03, 0.03), 5.0)
	if active:
		MonsterPainter.vent_lurker(ci, hole, danger, time)
	var bars := 8
	for i in range(bars):
		var y := hole.position.y + hole.size.y * (float(i) + 0.5) / float(bars)
		Ink.line(ci, Vector2(hole.position.x, y), Vector2(hole.end.x, y), 13.0)
		Ink.line(ci, Vector2(hole.position.x, y - 1), Vector2(hole.end.x, y - 1), 7.0, Ink.STEEL_LIGHT)
	for corner in [Vector2(17, 17), Vector2(body.size.x - 17, 17), Vector2(17, body.size.y - 17), body.size - Vector2(17, 17)]:
		Ink.bolt(ci, body.position + corner, 8.0)
	if active:
		for i in range(12):
			var life := fposmod(time * 0.7 + float(i) * 0.083, 1.0)
			var x := size.x * fposmod(float(i) * 0.37 + 0.1, 1.0)
			ci.draw_circle(Vector2(x + sin(time * 3.0 + float(i)) * 6.0, size.y * 0.8 + life * 190.0), 5.0 - life * 2.5, Color(Ink.PAPER, 0.85 * (1.0 - life)))

static func _broom(ci: CanvasItem, size: Vector2, s: Dictionary) -> void:
	# swing 1 → 0: the broom flies up and left into the grate, then falls back.
	var swing := float(s.get("swing", 0.0))
	var lift := sin(swing * PI)
	var pivot := Vector2(size.x * 0.5, size.y * 0.94)
	var angle := lerpf(0.07, -0.62, lift)
	var up := Vector2(sin(angle), -cos(angle))
	var side := Vector2(-up.y, up.x)
	pivot += Vector2(-40, -90) * lift
	var top := pivot + up * size.y * 0.86
	Ink.line(ci, pivot, top, 24.0)
	Ink.line(ci, pivot, top, 15.0, Ink.WOOD.lightened(0.15))
	# Bristles up, so the head is what strikes the grate.
	var collar := top - up * 26.0
	if bool(s.get("wrapped", false)):
		Ink.shape(ci, PackedVector2Array([collar - side * 44, collar + side * 44, top + up * 78 + side * 58, top + up * 78 - side * 58]), Ink.CREAM, 5.0)
		for i in range(3):
			var at := collar.lerp(top + up * 78.0, 0.25 + 0.25 * float(i))
			Ink.line(ci, at - side * 50, at + side * 50, 4.0, Ink.WOOD_DARK)
	else:
		Ink.shape(ci, PackedVector2Array([collar - side * 30, collar + side * 30, top + up * 78 + side * 56, top + up * 78 - side * 56]), Color(0.74, 0.58, 0.30), 5.0)
		for i in range(5):
			var spread := -1.0 + 0.5 * float(i)
			Ink.line(ci, collar + side * 22.0 * spread, top + up * 74.0 + side * 46.0 * spread, 3.0, Ink.WOOD_DARK)
	Ink.line(ci, collar - side * 33, collar + side * 33, 13.0, Ink.LINE)
	Ink.line(ci, collar - side * 29, collar + side * 29, 7.0, Ink.WARN.darkened(0.15))

static func _gauge(ci: CanvasItem, size: Vector2, s: Dictionary, time: float) -> void:
	var tremble := float(int(s.get("warning", 0))) * 0.03 * sin(time * 40.0)
	dial(ci, size * 0.5, minf(size.x, size.y) * 0.46, float(s.get("ratio", 0.0)) + tremble,
		float(s.get("warn_at", 0.65)), float(s.get("critical_at", 0.85)))

## Round brass dial shared by the boiler gauge and the noise and shadow meters.
static func dial(ci: CanvasItem, center: Vector2, radius: float, ratio: float, warn_at: float, critical_at: float) -> void:
	Ink.oval(ci, center, radius, radius, Ink.BRASS, 6.0)
	Ink.oval(ci, center, radius * 0.82, radius * 0.82, Ink.CREAM, 4.0)
	var start := PI * 0.75
	var sweep := PI * 1.5
	ci.draw_arc(center, radius * 0.66, start + sweep * warn_at, start + sweep * critical_at, 16, Ink.BRASS, radius * 0.13)
	ci.draw_arc(center, radius * 0.66, start + sweep * critical_at, start + sweep, 16, Ink.WARN, radius * 0.13)
	for i in range(11):
		var angle := start + sweep * float(i) / 10.0
		var dir := Vector2(cos(angle), sin(angle))
		Ink.line(ci, center + dir * radius * 0.60, center + dir * radius * (0.75 if i % 5 == 0 else 0.70), 3.0)
	var needle := start + sweep * clampf(ratio, 0.0, 1.0)
	var to := Vector2(cos(needle), sin(needle))
	Ink.line(ci, center - to * radius * 0.16, center + to * radius * 0.62, maxf(4.0, radius * 0.07), Ink.WARN.darkened(0.35))
	Ink.oval(ci, center, radius * 0.11, radius * 0.11, Ink.BRASS_DARK, 3.0)

static func _valve(ci: CanvasItem, size: Vector2, s: Dictionary, time: float) -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.44)
	var radius := size.x * 0.40
	var turn := float(s.get("turn", 0.0))
	var level := int(s.get("warning", 0))
	var tone := Ink.WARN.lerp(Ink.GLOW, 0.25 + 0.25 * sin(time * 9.0)) if level >= 2 else Ink.WARN
	Ink.oval(ci, center, radius * 0.40, radius * 0.40, Ink.STEEL_DARK, 5.0)
	for i in range(5):
		var angle := turn + TAU * float(i) / 5.0
		var rim := center + Vector2(cos(angle), sin(angle)) * radius
		Ink.line(ci, center, rim, 23.0)
		Ink.line(ci, center, rim, 14.0, tone)
	ci.draw_arc(center, radius, 0.0, TAU, 40, Ink.LINE, 31.0, true)
	ci.draw_arc(center, radius, 0.0, TAU, 40, tone, 21.0, true)
	ci.draw_arc(center, radius + 4.0, PI * 1.1, PI * 1.6, 12, Color(Ink.CREAM, 0.55), 5.0, true)
	Ink.oval(ci, center, 21.0, 21.0, Ink.BRASS, 4.0)
	Ink.steam(ci, center + Vector2(radius, 0), Vector2(150, -70), float(s.get("venting", 0.0)), time, 34.0)

static func _rack(ci: CanvasItem, size: Vector2, s: Dictionary, time: float) -> void:
	var count := int(s.get("count", 0))
	var bundle := maxi(1, int(s.get("bundle", 5)))
	Ink.box(ci, Rect2(0, size.y - 66, size.x, 40), Ink.WOOD, 6.0)
	Ink.box(ci, Rect2(26, size.y - 26, 40, 26), Ink.WOOD_DARK, 5.0)
	Ink.box(ci, Rect2(size.x - 66, size.y - 26, 40, 26), Ink.WOOD_DARK, 5.0)
	for x in [0.05, 0.95]:
		Ink.box(ci, Rect2(size.x * x - 12, 20, 24, size.y - 86), Ink.WOOD, 5.0)
	var shelves := 3
	for shelf in range(shelves):
		var y := size.y - 74.0 - float(shelf) * (size.y - 130.0) / 3.0
		if shelf > 0:
			Ink.box(ci, Rect2(size.x * 0.05, y, size.x * 0.9, 18), Ink.WOOD.lightened(0.08), 4.0)
		for i in range(bundle):
			var index := shelf * bundle + i
			var x := size.x * 0.14 + size.x * 0.72 * (float(i) + 0.5) / float(bundle)
			if index < count:
				_standing_plate(ci, Vector2(x, y - 58), time, index, count >= bundle and index < bundle)
			else:
				Ink.line(ci, Vector2(x, y - 4), Vector2(x, y - 34), 6.0, Ink.WOOD_DARK)

static func _standing_plate(ci: CanvasItem, center: Vector2, time: float, index: int, glint: bool) -> void:
	Ink.oval(ci, center, 34.0, 56.0, Ink.CREAM, 5.0)
	Ink.oval(ci, center + Vector2(3, 0), 21.0, 38.0, Ink.PAPER, 3.0)
	if glint:
		var phase := fposmod(time * 0.8 - float(index) * 0.14, 1.6)
		if phase < 0.5:
			var r := 26.0 * sin(phase * TAU)
			var at := center + Vector2(12, -26)
			Ink.line(ci, at - Vector2(r, 0), at + Vector2(r, 0), 5.0, Color.WHITE)
			Ink.line(ci, at - Vector2(0, r), at + Vector2(0, r), 5.0, Color.WHITE)

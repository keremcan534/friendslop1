class_name PropPainter
extends RefCounted
## Everything on the walls that moves or changes. The still parts are in the rendered wall
## pictures; this puts the rendered moving parts, light effects and needles on top of them.
## Prop ids are the ones in data/shift/wall_layout.json.

const WET := Color(0.085, 0.085, 0.055)
const WET_LIGHT := Color(0.42, 0.42, 0.33)
const EMBER := Color(1.0, 0.42, 0.14)
## The slam lever travels this far down its track.
const LEVER_TRAVEL := 168.0
const PLATE_STEP := 10.5
const RACK_CELL := Vector2(99, 124)

static func paint(p: RoomProp, s: Dictionary, time: float) -> void:
	match p.prop_id:
		"doorway": _doorway(p, s, time)
		"wall_pipe": _wall_pipe(p, s, time)
		"light_switch": _light_switch(p, s, time)
		"heater": _heater(p, s, time)
		"puddle": _puddle(p, s, time)
		"shutter": _shutter(p, s, time)
		"shutter_handle": pass
		"peephole": _peephole(p, s)
		"wipe_cloth": _wipe_cloth(p, s, time)
		"harmonica": _harmonica(p, s, time)
		"dirty_rag": _dirty_rag(p, s)
		"slam_lever": p.draw_art("center_slam_lever", Vector2(0, LEVER_TRAVEL * float(s.get("used", 0.0))))
		"hush_sign": _hush_sign(p, s, time)
		"service_bell": _service_bell(p, s)
		"dirty_stack": _dirty_stack(p, s)
		"sink_water": _sink_water(p, s, time)
		"water_gauge": _water_gauge(p, s, time)
		"drain_plug": p.draw_art("center_drain_plug", Vector2(0, -20.0 * float(s.get("draining", 0.0))))
		"boiler_pipe": _boiler_pipe(p, s, time)
		"vent": _vent(p, s, time)
		"broom": _broom(p, s)
		"gauge": _gauge(p, s, time)
		"valve": _valve(p, s, time)
		"rack": _rack(p, s, time)
		_: Ink.text(p, p.size * 0.5, p.prop_id, 20, Ink.CREAM)

# --- Shared bits -----------------------------------------------------------------------------

## Things that can leave their place cast this shadow; the wall picture does not contain it.
static func _cast(p: RoomProp, picture_name: String, offset: Vector2, reach: Vector2, angle: float = 0.0, pivot: Vector2 = Vector2.ZERO, clip_top: float = -INF) -> void:
	for i in range(3):
		p.draw_art(picture_name, offset + reach * (0.6 + 0.4 * float(i)), Color(0, 0, 0, 0.20), angle, pivot, clip_top)

static func _drop(p: RoomProp, at: Vector2, length: float, alpha: float) -> void:
	p.draw_line(at, at + Vector2(0, length), Color(WET_LIGHT, 0.75 * alpha), 3.0, true)
	p.draw_circle(at + Vector2(0, length), 3.0, Color(WET_LIGHT.lightened(0.3), alpha))

# --- Left wall -------------------------------------------------------------------------------

static func _doorway(p: RoomProp, s: Dictionary, time: float) -> void:
	var presence := float(s.get("presence", 0.0))
	if presence <= 0.01:
		return
	# A cold light far down the corridor, so there is something to see the shape against.
	var glow := Color(0.36, 0.46, 0.50, 0.26 * minf(1.0, 0.35 + presence))
	Ink.soft(p, p.size * Vector2(0.5, 0.42), p.size * Vector2(0.49, 0.40), glow)
	MonsterPainter.door_shadow(p, Vector2(p.size.x * 0.5, p.size.y), MonsterPainter.door_half_size(p.size, presence, time), presence, time)

static func _wall_pipe(p: RoomProp, s: Dictionary, time: float) -> void:
	if not bool(s.get("leaking", false)):
		return
	for i in range(4):
		var fall := fposmod(time * 0.9 + float(i) * 0.27, 1.0)
		_drop(p, Vector2(p.size.x * (0.40 + 0.11 * float(i % 3)), 690.0 + fall * fall * 320.0), 10.0 + 14.0 * fall, 1.0)

static func _light_switch(p: RoomProp, s: Dictionary, time: float) -> void:
	p.draw_art("left_light_switch_on" if bool(s.get("on", true)) else "left_light_switch_off")
	var jewel := p.spot("jewel")
	var lamp := Color(Ink.GLOW, 0.9) if bool(s.get("lit", true)) else Color(0.55, 0.12, 0.07, 0.9)
	Ink.soft(p, jewel, Vector2(15, 15), Color(lamp, 0.35))
	p.draw_circle(jewel, 4.5, lamp)
	if bool(s.get("shorted", false)):
		Ink.sparks(p, p.spot("lever"), time, 78.0)

static func _heater(p: RoomProp, s: Dictionary, time: float) -> void:
	var heat := float(s.get("heat", 0.0))
	if heat <= 0.2:
		return
	# The bars breathe with the mains hum, and the air above them trembles.
	Ink.soft(p, p.size * Vector2(0.5, 0.55), p.size * Vector2(0.62, 0.50), Color(EMBER, 0.10 * heat * (0.6 + 0.4 * sin(time * 3.0))))
	for i in range(3):
		var points := PackedVector2Array()
		for k in range(12):
			points.append(Vector2(p.size.x * (0.26 + 0.24 * float(i)) + sin(time * 4.0 + float(k) * 0.8 + float(i)) * 4.0, 6.0 - float(k) * 5.0))
		p.draw_polyline(points, Color(Ink.GLOW, 0.13 * heat), 3.0, true)

static func _puddle(p: RoomProp, s: Dictionary, time: float) -> void:
	var amount := float(s.get("amount", 0.0))
	if amount <= 0.01:
		return
	var center := p.size * 0.5
	var reach := p.size * 0.5 * Vector2(lerpf(0.18, 1.0, amount), lerpf(0.3, 1.0, amount))
	# Still water shows the wall upside down, mirrored where the wall meets the floor.
	var floor_line := WallArt.spot("LEFT", "pipe_foot").y - 60.0
	var edge := PackedVector2Array()
	var mirrored := PackedVector2Array()
	for i in range(72):
		var angle := TAU * float(i) / 72.0
		var bulge := 1.0 - 0.10 * (0.5 + 0.5 * sin(angle * 3.0 + 1.3)) - 0.07 * (0.5 + 0.5 * sin(angle * 7.0))
		var at := center + Vector2(cos(angle), sin(angle)) * reach * bulge
		var on_wall := p.position_on_wall(at)
		edge.append(at)
		mirrored.append(Vector2(on_wall.x + 5.0 * sin(time * 1.6 + angle * 5.0), floor_line - (on_wall.y - floor_line) * 2.4) / WallArt.WALL_SIZE)
	p.draw_colored_polygon(edge, Color(WET, 0.55))
	p.draw_colored_polygon(edge, Color(0.80, 0.84, 0.86, 0.62), mirrored, p.get_art("left_room"))
	edge.append(edge[0])
	p.draw_polyline(edge, Color(0.80, 0.82, 0.78, 0.16), 2.0, true)
	if bool(s.get("shorted", false)):
		Ink.sparks(p, center + Vector2(reach.x * 0.45, -10), time + 0.4, 90.0)

# --- Centre wall -----------------------------------------------------------------------------

static func _shutter(p: RoomProp, s: Dictionary, time: float) -> void:
	# Something standing right behind the slats blocks the light under the shutter.
	var shadow := float(s.get("shadow", 0.0))
	if shadow > 0.0 and float(s.get("open", 0.0)) <= 0.0:
		Ink.soft(p, Vector2(p.size.x * (0.5 + 0.28 * sin(time * 0.7)), p.size.y - 6.0), Vector2(130, 26), Color(0, 0, 0, 0.95 * shadow))

static func _peephole(p: RoomProp, s: Dictionary) -> void:
	var fog := float(s.get("fog", 0.0))
	if fog <= 0.01 or float(s.get("open", 0.0)) > 0.02:
		return
	p.draw_circle(p.spot("peephole"), WallArt.spot_radius("CENTER", "peephole") * 1.1, Color(0.72, 0.73, 0.68, 0.72 * fog), true, -1.0, true)

static func _wipe_cloth(p: RoomProp, s: Dictionary, time: float) -> void:
	var hatch := WallArt.hatch()
	var offset := Vector2(0, -float(s.get("open", 0.0)) * hatch.size.y)
	if bool(s.get("wiping", false)):
		var cloth := WallArt.rect("center_wipe_cloth")
		offset += WallArt.spot("CENTER", "peephole") - cloth.get_center() + Vector2(sin(time * 17.0) * 26.0, cos(time * 13.0) * 12.0)
	_cast(p, "center_wipe_cloth", offset, Vector2(4, 7), 0.0, Vector2.ZERO, hatch.position.y)
	p.draw_art("center_wipe_cloth", offset, Color.WHITE, 0.0, Vector2.ZERO, hatch.position.y)

static func _harmonica(p: RoomProp, s: Dictionary, time: float) -> void:
	var held := float(s.get("held", 0.0))
	p.draw_art("center_harmonica", Vector2(0, -12.0 if held > 0.0 else 0.0))
	if held <= 0.0:
		return
	p.draw_rect(Rect2(8, p.size.y - 42.0, (p.size.x - 16.0) * held, 6), Ink.GLOW)
	for i in range(3):
		var life := fposmod(time * 1.3 + float(i) * 0.33, 1.0)
		Ink.text(p, Vector2(24.0 + float(i) * 38.0, 34.0 - life * 62.0), "♪", 32, Color(Ink.CREAM, 0.9 * (1.0 - life)))

static func _dirty_rag(p: RoomProp, s: Dictionary) -> void:
	var used := float(s.get("used", 0.0))
	var throw := Vector2(26, 34) * sin(used * PI)
	_cast(p, "center_dirty_rag", throw, Vector2(-5, 7))
	p.draw_art("center_dirty_rag", throw)
	if used > 0.0:
		for i in range(7):
			var angle := -PI * (0.05 + 0.15 * float(i))
			var flight := 1.0 - used
			var at := p.size * Vector2(0.5, 0.45) + Vector2(cos(angle), sin(angle)) * flight * 130.0 + Vector2(0, flight * flight * 90.0)
			p.draw_circle(at, 5.0, Color(WET_LIGHT, used))

static func _hush_sign(p: RoomProp, s: Dictionary, time: float) -> void:
	var alert := bool(s.get("alert", false))
	var pulse := 0.5 + 0.5 * sin(time * 9.0)
	p.draw_art("center_hush_sign", Vector2.ZERO, Color.WHITE.lerp(Color(1.9, 0.50, 0.34), pulse) if alert else Color.WHITE)
	var listening := float(s.get("listening", 0.0))
	if listening > 0.0:
		var sign_rect := WallArt.rect("center_hush_sign")
		var from := p.to_prop(Vector2(sign_rect.position.x + 14.0, sign_rect.end.y - 22.0))
		p.draw_rect(Rect2(from, Vector2((sign_rect.size.x - 28.0) * listening, 8)), Ink.WARN)

static func _service_bell(p: RoomProp, s: Dictionary) -> void:
	var used := float(s.get("used", 0.0))
	if used <= 0.0:
		return
	var center := Vector2(p.size.x * 0.5, 68.0)
	Ink.soft(p, center, Vector2(80, 80), Color(Ink.GLOW, 0.30 * used))
	for side in [-1.0, 1.0]:
		for ring in range(2):
			var middle: float = PI * 0.5 - side * PI * 0.5
			p.draw_arc(center, 72.0 + (1.0 - used) * 46.0 + 14.0 * float(ring), middle - 0.5, middle + 0.5, 10, Color(Ink.CREAM, 0.7 * used), 3.0, true)

static func _dirty_stack(p: RoomProp, s: Dictionary) -> void:
	var count := mini(int(s.get("count", 0)), 12)
	if count > 0:
		var lowest := WallArt.rect("center_dirty_plate")
		Ink.soft(p, p.to_prop(lowest.get_center()) + Vector2(0, 12), lowest.size * Vector2(0.60, 0.56), Color(0, 0, 0, 0.85))
	for i in range(count):
		p.draw_art("center_dirty_plate", Vector2(sin(float(i) * 1.9) * 6.0, -PLATE_STEP * float(i)))

static func _sink_water(p: RoomProp, s: Dictionary, time: float) -> void:
	var level := float(s.get("level", 0.0))
	if level >= 0.12:
		p.draw_art("center_sink_water", Vector2(0, lerpf(9.0, 0.0, level)), Color(1, 1, 1, smoothstep(0.12, 0.62, level)))
	if not bool(s.get("leaking", false)):
		return
	var rim := p.to_prop(WallArt.spot("CENTER", "sink_front")).y
	for i in range(6):
		var x := p.size.x * (0.10 + 0.158 * float(i)) + 9.0 * sin(float(i) * 2.3)
		var width := 11.0 + 7.0 * sin(float(i) * 1.7 + 1.0) + 2.0 * sin(time * 7.0 + float(i) * 1.8)
		var bottom := p.size.y
		p.draw_colored_polygon(PackedVector2Array([
			Vector2(x - width, rim - 5.0), Vector2(x + width, rim - 5.0), Vector2(x + width * 0.45, rim + 40.0),
			Vector2(x + width * 0.55, bottom), Vector2(x - width * 0.55, bottom), Vector2(x - width * 0.45, rim + 40.0)
		]), Color(WET.lightened(0.10), 0.80))
		p.draw_line(Vector2(x - width * 0.18, rim + 4.0), Vector2(x - width * 0.12, bottom), Color(WET_LIGHT.lightened(0.25), 0.45), 2.5, true)
		_drop(p, Vector2(x + width * 0.2, rim + fposmod(time * 420.0 + float(i) * 57.0, bottom - rim - 20.0)), 16.0, 0.7)

static func _water_gauge(p: RoomProp, s: Dictionary, time: float) -> void:
	var low := p.spot("gauge_low")
	var high := p.spot("gauge_high")
	var level := float(s.get("level", 0.0))
	var leak_at := float(s.get("leak_at", 0.8))
	var tone := Color(0.40, 0.46, 0.30)
	if level >= leak_at and sin(time * 12.0) > 0.0:
		tone = Ink.WARN
	var top := lerpf(low.y, high.y, level)
	p.draw_rect(Rect2(low.x - 7.0, top, 14.0, low.y - top), Color(tone, 0.88))
	p.draw_rect(Rect2(low.x - 5.0, top, 3.0, low.y - top), Color(1, 1, 1, 0.20))
	p.draw_line(Vector2(low.x - 8.0, top), Vector2(low.x + 8.0, top), Color(tone.lightened(0.4), 0.9), 2.0)
	var mark := lerpf(low.y, high.y, leak_at)
	p.draw_line(Vector2(low.x - 17.0, mark), Vector2(low.x + 17.0, mark), Ink.WARN, 3.0)

# --- Right wall ------------------------------------------------------------------------------

static func _boiler_pipe(p: RoomProp, s: Dictionary, time: float) -> void:
	var level := float(int(s.get("warning", 0)))
	var venting := float(s.get("venting", 0.0))
	# The fire breathes all the time and the iron starts to glow when the pressure climbs.
	var fire := Vector2(p.size.x * 0.56, p.size.y - 190.0)
	Ink.soft(p, fire, Vector2(150, 95), Color(EMBER, 0.10 + 0.05 * sin(time * 6.0) + 0.05 * sin(time * 13.7)))
	if level > 0.0:
		Ink.soft(p, p.size * Vector2(0.5, 0.45), Vector2(150, 380), Color(EMBER, (0.13 + 0.05 * sin(time * 9.0)) * level))
	var top := p.spot("boiler_top")
	Ink.steam(p, top + Vector2(36, 0), Vector2(90, -120), 0.35 * level + 0.9 * venting, time)
	Ink.steam(p, top + Vector2(-36, 0), Vector2(-100, -110), 0.3 * level + 0.9 * venting, time + 0.5)

static func _vent(p: RoomProp, s: Dictionary, time: float) -> void:
	var active := bool(s.get("active", false))
	var danger := float(s.get("danger", 0.0))
	var shake := Vector2(0, -9.0 * float(s.get("hit", 0.0)))
	if active:
		shake += Vector2(sin(time * 47.0), cos(time * 39.0)) * (1.5 + danger * 4.0)
		var hole := WallArt.spot_rect("RIGHT", "vent_hole")
		hole.position = p.to_prop(hole.position)
		MonsterPainter.vent_lurker(p, hole, danger, time)
	p.draw_art("right_vent", shake)
	if active:
		for i in range(16):
			var life := fposmod(time * 0.7 + float(i) * 0.083, 1.0)
			var x := p.size.x * fposmod(float(i) * 0.37 + 0.1, 1.0)
			p.draw_circle(Vector2(x + sin(time * 3.0 + float(i)) * 6.0, p.size.y + life * 200.0), 3.2 - life * 1.6, Color(0.62, 0.56, 0.45, 0.7 * (1.0 - life)))

static func _broom(p: RoomProp, s: Dictionary) -> void:
	# swing 1 → 0: the broom flies up and right into the grate, then falls back.
	var lift := sin(float(s.get("swing", 0.0)) * PI)
	var broom := "right_broom_wrapped" if bool(s.get("wrapped", false)) else "right_broom"
	var foot := p.spot("broom_foot")
	_cast(p, broom, Vector2(70, -170) * lift, Vector2(9, 8) * (1.0 + 0.8 * lift), 0.42 * lift, foot)
	p.draw_art(broom, Vector2(70, -170) * lift, Color.WHITE, 0.42 * lift, foot)

static func _gauge(p: RoomProp, s: Dictionary, time: float) -> void:
	var tremble := float(int(s.get("warning", 0))) * 0.03 * sin(time * 40.0)
	needle(p, p.spot("gauge"), WallArt.spot_radius("RIGHT", "gauge"), float(s.get("ratio", 0.0)) + tremble,
		float(s.get("warn_at", 0.65)), float(s.get("critical_at", 0.85)))

## Danger zones and needle for a rendered dial face.
static func needle(ci: CanvasItem, center: Vector2, radius: float, ratio: float, warn_at: float, critical_at: float) -> void:
	var start := PI * 0.75
	var sweep := PI * 1.5
	ci.draw_arc(center, radius * 0.62, start + sweep * warn_at, start + sweep * critical_at, 16, Color(0.72, 0.47, 0.13, 0.80), radius * 0.10, true)
	ci.draw_arc(center, radius * 0.62, start + sweep * critical_at, start + sweep, 16, Color(0.60, 0.13, 0.07, 0.88), radius * 0.10, true)
	var angle := start + sweep * clampf(ratio, 0.0, 1.0)
	var to := Vector2(cos(angle), sin(angle))
	var side := Vector2(-to.y, to.x) * radius * 0.045
	var shade := Vector2(2, 3)
	var shape := PackedVector2Array([center - to * radius * 0.20 + side, center + to * radius * 0.80, center - to * radius * 0.20 - side])
	ci.draw_colored_polygon(PackedVector2Array([shape[0] + shade, shape[1] + shade, shape[2] + shade]), Color(0, 0, 0, 0.35))
	ci.draw_colored_polygon(shape, Color(0.14, 0.05, 0.035))
	ci.draw_circle(center, radius * 0.10, Color(0.30, 0.21, 0.09), true, -1.0, true)

## The rendered boiler gauge, reused as the face of the small meters on the screen.
static func dial_face(ci: CanvasItem, center: Vector2, radius: float, texture: Texture2D) -> void:
	var source := WallArt.spot("RIGHT", "gauge")
	var source_radius := WallArt.spot_radius("RIGHT", "gauge") * 1.15
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in range(48):
		var dir := Vector2.from_angle(TAU * float(i) / 48.0)
		points.append(center + dir * radius)
		uvs.append((source + dir * source_radius) / WallArt.WALL_SIZE)
	ci.draw_circle(center, radius + 3.0, Color(0, 0, 0, 0.6), true, -1.0, true)
	ci.draw_colored_polygon(points, Color(1.12, 1.08, 1.02), uvs, texture)

## Ink version of the dial for the boiler jumpscare.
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
	var hand := start + sweep * clampf(ratio, 0.0, 1.0)
	var to := Vector2(cos(hand), sin(hand))
	Ink.line(ci, center - to * radius * 0.16, center + to * radius * 0.62, maxf(4.0, radius * 0.07), Ink.WARN.darkened(0.35))
	Ink.oval(ci, center, radius * 0.11, radius * 0.11, Ink.BRASS_DARK, 3.0)

static func _valve(p: RoomProp, s: Dictionary, time: float) -> void:
	var level := int(s.get("warning", 0))
	var center := p.spot("valve")
	var tint := Color.WHITE
	if level >= 2:
		var pulse := 0.5 + 0.5 * sin(time * 9.0)
		Ink.soft(p, center, Vector2(125, 125), Color(EMBER, 0.35 * pulse))
		tint = Color.WHITE.lerp(Color(1.8, 1.25, 0.9), pulse)
	p.draw_art("right_valve", Vector2.ZERO, tint, float(s.get("turn", 0.0)), center)
	Ink.steam(p, center + Vector2(90, 0), Vector2(150, -70), float(s.get("venting", 0.0)), time, 34.0)

static func _rack(p: RoomProp, s: Dictionary, time: float) -> void:
	var count := int(s.get("count", 0))
	var bundle := maxi(1, int(s.get("bundle", 5)))
	var cells := WallArt.spot_points("RIGHT", "rack_cells")
	for i in range(mini(count, cells.size())):
		Ink.soft(p, p.to_prop(cells[i]) + Vector2(9, 12), RACK_CELL * 0.56, Color(0, 0, 0, 0.62))
		p.draw_art_cell("right_rack", Rect2(cells[i] - RACK_CELL * 0.5, RACK_CELL))
		if count >= bundle and i < bundle:
			_glint(p, p.to_prop(cells[i]) + Vector2(16, -22), fposmod(time * 0.8 - float(i) * 0.14, 1.6))

static func _glint(p: RoomProp, at: Vector2, phase: float) -> void:
	if phase >= 0.5:
		return
	var reach := 24.0 * sin(phase * TAU)
	p.draw_line(at - Vector2(reach, 0), at + Vector2(reach, 0), Color(1, 0.98, 0.9, 0.9), 2.5, true)
	p.draw_line(at - Vector2(0, reach), at + Vector2(0, reach), Color(1, 0.98, 0.9, 0.9), 2.5, true)

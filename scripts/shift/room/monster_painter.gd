class_name MonsterPainter
extends RefCounted
## Placeholder monsters: dim silhouettes for the walls and peephole, and full jumpscare faces.
## A real sprite in art/sprites/<id>/ replaces the jumpscare face.

const BODY := Color(0.05, 0.04, 0.045)
const EYE := Color(0.95, 0.90, 0.72)

# --- Wall silhouettes ------------------------------------------------------------------------

static func door_shadow(ci: CanvasItem, floor_center: Vector2, half: Vector2, presence: float, time: float) -> void:
	var w := half.x
	var h := half.y
	var body := PackedVector2Array([
		floor_center + Vector2(-w * 0.86, 0),
		floor_center + Vector2(-w * 0.95, -h * 0.42),
		floor_center + Vector2(-w * 0.62, -h * 0.66),
		floor_center + Vector2(-w * 0.44, -h * 0.88),
		floor_center + Vector2(0, -h * 0.99),
		floor_center + Vector2(w * 0.44, -h * 0.88),
		floor_center + Vector2(w * 0.62, -h * 0.66),
		floor_center + Vector2(w * 0.95, -h * 0.42),
		floor_center + Vector2(w * 0.86, 0)
	])
	ci.draw_colored_polygon(body, Color(0.015, 0.012, 0.014, 0.55 + 0.45 * presence))
	door_eyes(ci, floor_center + Vector2(0, -h * 0.78), w, presence, time)

## Half-size of the doorway shadow, shared by the doorway itself and its glow in the dark.
static func door_half_size(hole: Vector2, presence: float, time: float) -> Vector2:
	var grow := lerpf(0.55, 1.0, presence) * (1.0 + sin(time * 2.6) * 0.045)
	return hole * Vector2(0.5 * grow, 0.92 * grow)

static func door_eyes(ci: CanvasItem, center: Vector2, width: float, presence: float, time: float) -> void:
	var blink := 0.12 if fposmod(time, 3.7) < 0.12 else 1.0
	for side in [-1.0, 1.0]:
		Ink.eye(ci, center + Vector2(side * width * 0.24, 0), 15.0 + 9.0 * presence, Vector2(0.4, 0.3), Color(EYE, 0.45 + 0.55 * presence), blink)

static func vent_lurker(ci: CanvasItem, hole: Rect2, danger: float, time: float) -> void:
	var center := hole.get_center() + Vector2(sin(time * 1.3) * hole.size.x * 0.12, 10)
	Ink.oval(ci, center, hole.size.x * 0.24, hole.size.y * 0.44, Color(0.13, 0.11, 0.10), 0.0)
	for side in [-1.0, 1.0]:
		Ink.eye(ci, center + Vector2(side * 38.0, -14), 22.0 + danger * 10.0, Vector2(sin(time * 2.0) * 0.6, 0.2), EYE)
	for hand in [-1.0, 1.0]:
		var at := Vector2(hole.get_center().x + hand * hole.size.x * 0.34, hole.end.y - 26.0 + sin(time * 11.0 + hand) * 16.0)
		for finger in range(3):
			Ink.line(ci, at + Vector2(-16.0 + 16.0 * float(finger), 12), at + Vector2(-20.0 + 20.0 * float(finger), -34), 9.0, Color(0.78, 0.72, 0.58))

# --- Peephole silhouettes --------------------------------------------------------------------

## Draws one shutter monster standing at floor_y inside the peephole. fade 0–1 is its opacity.
static func silhouette(ci: CanvasItem, id: String, floor_center: Vector2, scale: float, fade: float, time: float) -> void:
	var body := Color(BODY, fade)
	var eyes := Color(EYE, fade)
	match id:
		"bell_watcher": _bell_watcher(ci, floor_center, scale, body, eyes, time)
		"melody_fiend": _melody_fiend(ci, floor_center, scale, body, eyes, time)
		"grease_gremlin": _grease_gremlin(ci, floor_center, scale, body, eyes, time)
		"blind_mimic": _blind_mimic(ci, floor_center, scale, body, eyes, time)
		"fast_lunger": _fast_lunger(ci, floor_center, scale, body, eyes, time)
		_:
			Ink.oval(ci, floor_center + Vector2(0, -150) * scale, 90.0 * scale, 150.0 * scale, body, 0.0)
			for side in [-1.0, 1.0]:
				_glow_eye(ci, floor_center + Vector2(side * 34.0, -200) * scale, 16.0 * scale, eyes)

static func _glow_eye(ci: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	ci.draw_circle(center, radius * 2.0, Color(color, color.a * 0.16))
	ci.draw_circle(center, radius, color)
	ci.draw_circle(center, radius * 0.42, Color(BODY, color.a))

static func _bell_watcher(ci: CanvasItem, at: Vector2, k: float, body: Color, eyes: Color, time: float) -> void:
	# Tall and stiff with a bell for a head and one unblinking eye.
	var sway := sin(time * 1.6) * 10.0 * k
	ci.draw_colored_polygon(PackedVector2Array([
		at + Vector2(-46, 0) * k, at + Vector2(-34, -230) * k, at + Vector2(34, -230) * k, at + Vector2(46, 0) * k
	]), body)
	var head := at + Vector2(sway, -250 * k)
	var dome := PackedVector2Array([head + Vector2(-112, 34) * k, head + Vector2(-86, 12) * k])
	for i in range(11):
		var angle := PI + PI * float(i) / 10.0
		dome.append(head + Vector2(cos(angle) * 76.0, sin(angle) * 118.0) * k)
	dome.append(head + Vector2(86, 12) * k)
	dome.append(head + Vector2(112, 34) * k)
	ci.draw_colored_polygon(dome, body)
	ci.draw_circle(head + Vector2(0, -124) * k, 15.0 * k, body)
	_glow_eye(ci, head + Vector2(0, -34) * k, 30.0 * k, eyes)
	var hand := at + Vector2(118, -150 + sin(time * 7.0) * 12.0) * k
	ci.draw_line(at + Vector2(30, -200) * k, hand, body, 17.0 * k, true)
	ci.draw_colored_polygon(PackedVector2Array([hand + Vector2(-26, 40) * k, hand + Vector2(-13, 0) * k, hand + Vector2(13, 0) * k, hand + Vector2(26, 40) * k]), body)
	ci.draw_arc(hand + Vector2(0, 22) * k, 42.0 * k, -0.5, 0.5, 6, Color(eyes, eyes.a * 0.6), 4.0 * k, true)

static func _melody_fiend(ci: CanvasItem, at: Vector2, k: float, body: Color, eyes: Color, time: float) -> void:
	# Round singer with a gramophone horn for a mouth; closed, dreamy eyes.
	var sway := sin(time * 2.4) * 22.0 * k
	ci.draw_colored_polygon(Ink.oval_points(at + Vector2(sway * 0.4, -90 * k), 104.0 * k, 110.0 * k), body)
	var head := at + Vector2(sway, -236 * k)
	ci.draw_colored_polygon(Ink.oval_points(head, 82.0 * k, 78.0 * k), body)
	for side in [-1.0, 1.0]:
		ci.draw_arc(head + Vector2(side * 34.0, -22) * k, 17.0 * k, 0.15, PI - 0.15, 8, eyes, 7.0 * k, true)
	var bell := head + Vector2(150, 34) * k
	ci.draw_colored_polygon(PackedVector2Array([head + Vector2(30, 16) * k, bell + Vector2(0, -74) * k, bell + Vector2(26, 0) * k, bell + Vector2(0, 74) * k, head + Vector2(30, 46) * k]), body)
	ci.draw_arc(bell, 66.0 * k, -PI * 0.42, PI * 0.42, 12, Color(eyes, eyes.a * 0.55), 6.0 * k, true)
	for i in range(3):
		var life := fposmod(time * 0.5 + float(i) / 3.0, 1.0)
		Ink.text(ci, bell + Vector2(20.0 + life * 90.0, -20.0 - life * 150.0 + sin(time * 3.0 + float(i)) * 14.0) * k, "♪" if i % 2 == 0 else "♫", int(52.0 * k), Color(eyes, eyes.a * (1.0 - life)))

static func _grease_gremlin(ci: CanvasItem, at: Vector2, k: float, body: Color, eyes: Color, time: float) -> void:
	# Low, dripping lump gripping the sill with a huge grin.
	var squash := 1.0 + sin(time * 5.0) * 0.05
	ci.draw_colored_polygon(Ink.oval_points(at + Vector2(0, -62 * k), 168.0 * k * squash, 96.0 * k / squash), body)
	for i in range(5):
		var x := -120.0 + 60.0 * float(i)
		var drip := 26.0 + 22.0 * fposmod(time * 0.4 + float(i) * 0.31, 1.0)
		ci.draw_line(at + Vector2(x, -30) * k, at + Vector2(x, drip) * k, body, 19.0 * k, true)
		ci.draw_circle(at + Vector2(x, drip) * k, 12.0 * k, body)
	for ear in [-1.0, 1.0]:
		ci.draw_colored_polygon(PackedVector2Array([at + Vector2(ear * 70, -132) * k, at + Vector2(ear * 128, -212) * k, at + Vector2(ear * 128, -108) * k]), body)
	_glow_eye(ci, at + Vector2(-54, -100) * k, 27.0 * k, eyes)
	_glow_eye(ci, at + Vector2(52, -92) * k, 17.0 * k, eyes)
	var grin := PackedVector2Array()
	for i in range(13):
		var u := float(i) / 12.0
		grin.append(at + Vector2(lerpf(-92.0, 92.0, u), -44.0 + sin(u * PI) * 26.0 + (9.0 if i % 2 == 0 else -9.0)) * k)
	ci.draw_polyline(grin, eyes, 7.0 * k, true)

static func _blind_mimic(ci: CanvasItem, at: Vector2, k: float, body: Color, eyes: Color, time: float) -> void:
	# Smooth, eyeless head with enormous ears, tilted to listen. It wears a cook's hat.
	var tilt := sin(time * 0.9) * 0.10 + 0.16
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-96, 0) * k, at + Vector2(-60, -150) * k, at + Vector2(60, -150) * k, at + Vector2(96, 0) * k]), body)
	var head := at + Vector2(0, -210) * k
	var turn := Transform2D(tilt, head)
	ci.draw_colored_polygon(turn * Ink.oval_points(Vector2.ZERO, 72.0 * k, 92.0 * k), body)
	for side in [-1.0, 1.0]:
		var twitch := sin(time * 13.0) * 5.0 if fposmod(time, 1.7) < 0.35 else 0.0
		ci.draw_colored_polygon(turn * Ink.oval_points(Vector2(side * (112.0 + twitch), -12) * k, 54.0 * k, 82.0 * k), body)
		ci.draw_polyline(turn * Ink.oval_points(Vector2(side * (112.0 + twitch), -12) * k, 30.0 * k, 54.0 * k), Color(eyes, eyes.a * 0.65), 5.0 * k, true)
	ci.draw_colored_polygon(turn * PackedVector2Array([Vector2(-58, -70) * k, Vector2(-82, -150) * k, Vector2(-30, -176) * k, Vector2(30, -176) * k, Vector2(82, -150) * k, Vector2(58, -70) * k]), body)
	# Stitched lids instead of eyes.
	for side in [-1.0, 1.0]:
		var from := turn * (Vector2(side * 14.0, -14) * k)
		var to := turn * (Vector2(side * 50.0, -14) * k)
		ci.draw_line(from, to, eyes, 5.0 * k, true)
		for i in range(4):
			var p := from.lerp(to, (float(i) + 0.5) / 4.0)
			ci.draw_line(p + Vector2(0, -9) * k, p + Vector2(0, 9) * k, eyes, 3.5 * k, true)

static func _fast_lunger(ci: CanvasItem, at: Vector2, k: float, body: Color, eyes: Color, time: float) -> void:
	# Crouched, all elbows and long reaching arms.
	ci.draw_colored_polygon(Ink.oval_points(at + Vector2(0, -92) * k, 96.0 * k, 74.0 * k), body)
	for side in [-1.0, 1.0]:
		for limb in range(3):
			var reach := 128.0 + 36.0 * float(limb)
			var elbow := at + Vector2(side * reach, -190.0 + 62.0 * float(limb) + sin(time * 9.0 + float(limb) * 2.0) * 9.0) * k
			var claw := at + Vector2(side * (reach + 22.0), 8.0 - 16.0 * float(limb)) * k
			ci.draw_line(at + Vector2(side * 50.0, -96) * k, elbow, body, 21.0 * k, true)
			ci.draw_line(elbow, claw, body, 15.0 * k, true)
			ci.draw_circle(elbow, 12.0 * k, body)
			for finger in range(3):
				ci.draw_line(claw, claw + Vector2(side * (8.0 + 10.0 * float(finger)), 26.0 - 7.0 * float(finger)) * k, body, 6.0 * k, true)
	var head := at + Vector2(sin(time * 17.0) * 4.0, -170) * k
	ci.draw_colored_polygon(Ink.oval_points(head, 66.0 * k, 54.0 * k), body)
	var hot := Color(0.95, 0.42, 0.25, eyes.a)
	for side in [-1.0, 1.0]:
		ci.draw_colored_polygon(PackedVector2Array([head + Vector2(side * 12, -4) * k, head + Vector2(side * 46, -28) * k, head + Vector2(side * 38, 4) * k]), hot)

# --- Jumpscare faces -------------------------------------------------------------------------

## Full-screen placeholder face for an attribution key without its own sprite.
static func face(ci: CanvasItem, attribution: String, center: Vector2, r: float, time: float) -> void:
	match attribution:
		"peephole_stare": _giant_eye(ci, center, r, time)
		"heat_valve": _boiler_blast(ci, center, r, time)
		_: _screaming_face(ci, attribution, center, r, time)

static func _giant_eye(ci: CanvasItem, center: Vector2, r: float, time: float) -> void:
	ci.draw_circle(center, r * 1.35, Color(0.02, 0.015, 0.015))
	Ink.oval(ci, center, r * 1.22, r * 0.96, Ink.CREAM, 10.0)
	for i in range(14):
		var angle := TAU * float(i) / 14.0
		var dir := Vector2(cos(angle) * 1.2, sin(angle) * 0.94)
		Ink.line(ci, center + dir * r, center + dir * r * 0.62 + Vector2(sin(float(i) * 3.0), cos(float(i))) * 24.0, 5.0, Ink.WARN)
	var pupil := center + Vector2(sin(time * 23.0), cos(time * 19.0)) * r * 0.05
	Ink.oval(ci, pupil, r * 0.52, r * 0.52, Ink.BRASS, 8.0)
	Ink.oval(ci, pupil, r * 0.16, r * 0.42, Ink.LINE, 0.0)
	ci.draw_circle(pupil + Vector2(-r * 0.2, -r * 0.22), r * 0.09, Color.WHITE)

static func _boiler_blast(ci: CanvasItem, center: Vector2, r: float, time: float) -> void:
	var burst := PackedVector2Array()
	for i in range(36):
		var angle := TAU * float(i) / 36.0
		var reach := r * (1.55 if i % 2 == 0 else 1.05) * (1.0 + 0.06 * sin(time * 31.0 + float(i)))
		burst.append(center + Vector2(cos(angle), sin(angle)) * reach)
	Ink.shape(ci, burst, Color(0.95, 0.60, 0.25), 9.0)
	PropPainter.dial(ci, center, r * 0.86, 1.0 + 0.04 * sin(time * 50.0), 0.65, 0.85)
	for side in [-1.0, 1.0]:
		Ink.eye(ci, center + Vector2(side * r * 0.32, -r * 0.24), r * 0.24, Vector2(-side * 0.4, 0.3), Color.WHITE)
	Ink.oval(ci, center + Vector2(0, r * 0.36), r * 0.34, r * 0.27, Ink.LINE, 0.0)
	Ink.steam(ci, center + Vector2(-r, r * 0.3), Vector2(-r * 0.8, -r * 0.7), 1.0, time, r * 0.24)
	Ink.steam(ci, center + Vector2(r, r * 0.3), Vector2(r * 0.8, -r * 0.7), 1.0, time + 0.4, r * 0.24)

static func _screaming_face(ci: CanvasItem, attribution: String, center: Vector2, r: float, time: float) -> void:
	var skin := Color(0.16, 0.13, 0.12)
	var eye_radius := r * 0.30
	var spread := 0.36
	match attribution:
		"shutter_bell_watcher":
			skin = Ink.BRASS_DARK
			var bell := PackedVector2Array([center + Vector2(-r * 1.25, r * 0.86), center + Vector2(-r * 0.98, r * 0.5)])
			for i in range(13):
				var angle := PI + PI * float(i) / 12.0
				bell.append(center + Vector2(cos(angle) * r * 0.92, sin(angle) * r * 1.3 + r * 0.1))
			bell.append(center + Vector2(r * 0.98, r * 0.5))
			bell.append(center + Vector2(r * 1.25, r * 0.86))
			Ink.shape(ci, bell, skin, 9.0)
		"shutter_grease_gremlin":
			skin = Color(0.33, 0.31, 0.16)
			for ear in [-1.0, 1.0]:
				Ink.shape(ci, PackedVector2Array([center + Vector2(ear * r * 0.6, -r * 0.5), center + Vector2(ear * r * 1.45, -r * 1.15), center + Vector2(ear * r * 1.05, r * 0.05)]), skin, 9.0)
			Ink.oval(ci, center, r * 1.22, r * 0.96, skin, 9.0)
			for i in range(7):
				var x := center.x + r * (-0.96 + 0.32 * float(i))
				Ink.line(ci, Vector2(x, center.y + r * 0.7), Vector2(x, center.y + r * (1.05 + 0.2 * fposmod(time + float(i) * 0.3, 1.0))), 24.0, skin)
		"shutter_melody_fiend":
			skin = Color(0.30, 0.17, 0.17)
			Ink.oval(ci, center, r * 1.02, r * 1.02, skin, 9.0)
			for i in range(8):
				var angle := TAU * float(i) / 8.0 + time * 0.8
				Ink.text(ci, center + Vector2(cos(angle), sin(angle)) * r * 1.32, "♪", int(r * 0.42), Ink.CREAM)
		"shutter_blind_mimic":
			skin = Color(0.72, 0.64, 0.52)
			for ear in [-1.0, 1.0]:
				Ink.oval(ci, center + Vector2(ear * r * 1.12, -r * 0.1), r * 0.46, r * 0.72, skin.darkened(0.12), 9.0)
			Ink.oval(ci, center, r * 0.92, r * 1.1, skin, 9.0)
		"shutter_fast_lunger", "vent_monster":
			skin = Color(0.36, 0.33, 0.29) if attribution == "vent_monster" else Color(0.26, 0.13, 0.12)
			for side in [-1.0, 1.0]:
				for i in range(4):
					var from := center + Vector2(side * r * 0.5, r * (-0.4 + 0.35 * float(i)))
					var elbow := center + Vector2(side * r * (1.35 + 0.12 * float(i)), r * (-1.1 + 0.62 * float(i)))
					Ink.line(ci, from, elbow, 52.0, skin)
					Ink.line(ci, elbow, center + Vector2(side * r * (1.0 + 0.2 * float(i)), r * (0.2 + 0.36 * float(i))), 34.0, skin)
			Ink.oval(ci, center, r * 0.96, r * 1.0, skin, 9.0)
		_:
			var lumps := PackedVector2Array()
			for i in range(24):
				var angle := TAU * float(i) / 24.0
				lumps.append(center + Vector2(cos(angle), sin(angle)) * r * (1.12 + 0.10 * sin(time * 9.0 + float(i) * 2.6)))
			Ink.shape(ci, lumps, skin, 9.0)
	var glare := Vector2(sin(time * 21.0), cos(time * 17.0)) * 0.25
	if attribution == "shutter_blind_mimic":
		for side in [-1.0, 1.0]:
			var at := center + Vector2(side * r * spread, -r * 0.28)
			Ink.line(ci, at - Vector2(r * 0.2, 0), at + Vector2(r * 0.2, 0), 14.0)
			for i in range(4):
				Ink.line(ci, at + Vector2(r * (-0.15 + 0.1 * float(i)), -r * 0.09), at + Vector2(r * (-0.15 + 0.1 * float(i)), r * 0.09), 8.0)
	elif attribution == "shutter_bell_watcher":
		Ink.eye(ci, center + Vector2(0, -r * 0.34), r * 0.42, glare, Ink.CREAM)
	else:
		for side in [-1.0, 1.0]:
			var at := center + Vector2(side * r * spread, -r * 0.3)
			Ink.eye(ci, at, eye_radius, glare, Ink.CREAM)
			# Slanted lids turn the round cartoon eyes into a glare.
			Ink.shape(ci, PackedVector2Array([
				at + Vector2(side * r * 0.32, -r * 0.40), at + Vector2(side * r * 0.32, -r * 0.24),
				at + Vector2(-side * r * 0.30, -r * 0.02), at + Vector2(-side * r * 0.30, -r * 0.36)
			]), skin.darkened(0.15), 7.0)
	_jaws(ci, center + Vector2(0, r * 0.42), r * 0.62, r * (0.34 + 0.05 * sin(time * 27.0)))
	if attribution == "vent_monster":
		# It is still pushing the grate in front of itself.
		for i in range(5):
			var y := center.y + r * (-1.0 + 0.48 * float(i))
			Ink.line(ci, Vector2(center.x - r * 1.5, y - 18), Vector2(center.x + r * 1.5, y + 14), 26.0)
			Ink.line(ci, Vector2(center.x - r * 1.5, y - 18), Vector2(center.x + r * 1.5, y + 14), 16.0, Ink.STEEL)

static func _jaws(ci: CanvasItem, center: Vector2, half_width: float, half_height: float) -> void:
	Ink.oval(ci, center, half_width, half_height, Color(0.28, 0.05, 0.05), 9.0)
	var teeth := 8
	for i in range(teeth):
		var x0 := -half_width * 0.86 + half_width * 1.72 * float(i) / float(teeth)
		var x1 := x0 + half_width * 1.72 / float(teeth)
		var mid := (x0 + x1) * 0.5
		var rim := half_height * sqrt(maxf(0.0, 1.0 - pow(mid / half_width, 2.0)))
		var bite := half_height * 0.52
		Ink.shape(ci, PackedVector2Array([center + Vector2(x0, -rim * 0.94), center + Vector2(x1, -rim * 0.94), center + Vector2(mid, -rim + bite)]), Ink.CREAM, 4.0)
		Ink.shape(ci, PackedVector2Array([center + Vector2(x0, rim * 0.94), center + Vector2(x1, rim * 0.94), center + Vector2(mid, rim - bite * 0.8)]), Ink.CREAM, 4.0)

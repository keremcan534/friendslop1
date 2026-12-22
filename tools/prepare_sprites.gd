extends SceneTree

const ARTIFACT_DIR := "C:/Users/Kerem/.gemini/antigravity/brain/f6273f55-15e9-4787-9a4a-dca34abe71c7"
const BG_KITCHEN_SRC := ARTIFACT_DIR + "/kitchen_dishpit_bg_1797925293112.jpg"
const BG_LEDGER_SRC := ARTIFACT_DIR + "/evening_home_ledger_bg_1797925311674.jpg"
const SHEET_A_SRC := ARTIFACT_DIR + "/sprite_sheet_a_kitchen_props_1797925296461.jpg"
const SHEET_B_SRC := ARTIFACT_DIR + "/sprite_sheet_b_genie_horror_1797925314160.jpg"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art/backgrounds"))
	_convert_bg(BG_KITCHEN_SRC, "res://art/backgrounds/kitchen_bg.png")
	_convert_bg(BG_LEDGER_SRC, "res://art/backgrounds/home_ledger_bg.png")

	_slice_2x2(SHEET_A_SRC, [
		["chomping_pot", "idle_01"],
		["chomping_pot", "telegraph_01"],
		["cracked_mug", "idle_01"],
		["whispering_kettle", "idle_01"]
	])
	_slice_2x2(SHEET_B_SRC, [
		["magic_lamp", "idle_01"],
		["genie", "idle_01"],
		["sealed_eye_plate", "idle_01"],
		["kitchen_shadow", "jumpscare_01"]
	])
	# Also provide kitchen_shadow idle frame & chomping_pot bite frame
	_copy_sprite("res://art/sprites/kitchen_shadow/jumpscare_01.png", "res://art/sprites/kitchen_shadow/idle_01.png")
	_copy_sprite("res://art/sprites/chomping_pot/telegraph_01.png", "res://art/sprites/chomping_pot/bite_01.png")

	_generate_normal_dish("res://art/sprites/dish_normal/idle_01.png")
	_generate_sponge("res://art/sprites/sponge/idle_01.png")
	print("Prepared all 1930s Rubber Hose backgrounds and sprites successfully.")
	quit(0)

func _convert_bg(src: String, dst_res: String) -> void:
	var img := Image.new()
	if img.load(src) != OK:
		push_error("Failed to load bg: " + src)
		return
	img.resize(1920, 1080, Image.INTERPOLATE_LANCZOS)
	img.save_png(ProjectSettings.globalize_path(dst_res))

func _copy_sprite(src_res: String, dst_res: String) -> void:
	var img := Image.new()
	if img.load(ProjectSettings.globalize_path(src_res)) == OK:
		img.save_png(ProjectSettings.globalize_path(dst_res))

func _slice_2x2(src: String, targets: Array) -> void:
	var sheet := Image.new()
	if sheet.load(src) != OK:
		push_error("Failed to load sprite sheet: " + src)
		return
	sheet.convert(Image.FORMAT_RGBA8)
	var hw := sheet.get_width() / 2
	var hh := sheet.get_height() / 2
	var rects := [
		Rect2i(0, 0, hw, hh),
		Rect2i(hw, 0, hw, hh),
		Rect2i(0, hh, hw, hh),
		Rect2i(hw, hh, hw, hh)
	]
	for i in range(4):
		var sub := sheet.get_region(rects[i])
		var cleaned := _flood_remove_white_bg(sub)
		var entity: String = targets[i][0]
		var fname: String = targets[i][1]
		var out_dir := ProjectSettings.globalize_path("res://art/sprites/" + entity)
		DirAccess.make_dir_recursive_absolute(out_dir)
		cleaned.save_png(out_dir + "/" + fname + ".png")

func _flood_remove_white_bg(src: Image) -> Image:
	var img := src.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var visited := PackedByteArray()
	visited.resize(w * h)
	var queue := PackedInt32Array()

	# Seed all border pixels that are bright/near-white
	for x in range(w):
		for y: int in [0, h - 1]:
			var c := img.get_pixel(x, y)
			if _is_bg_white(c):
				var idx: int = y * w + x
				if visited[idx] == 0:
					visited[idx] = 1
					queue.append(idx)
	for y in range(h):
		for x: int in [0, w - 1]:
			var c := img.get_pixel(x, y)
			if _is_bg_white(c):
				var idx: int = y * w + x
				if visited[idx] == 0:
					visited[idx] = 1
					queue.append(idx)

	var head := 0
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while head < queue.size():
		var idx: int = queue[head]
		head += 1
		var x: int = idx % w
		var y: int = idx / w
		img.set_pixel(x, y, Color(0, 0, 0, 0))
		for off: Vector2i in dirs:
			var nx: int = x + off.x
			var ny: int = y + off.y
			if nx >= 0 and nx < w and ny >= 0 and ny < h:
				var nidx: int = ny * w + nx
				if visited[nidx] == 0 and _is_bg_white(img.get_pixel(nx, ny)):
					visited[nidx] = 1
					queue.append(nidx)

	# Soften 1-pixel white fringe adjacent to alpha 0
	var soft := img.duplicate() as Image
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var c := img.get_pixel(x, y)
			if c.a > 0.0 and c.r > 0.84 and c.g > 0.84 and c.b > 0.82:
				if img.get_pixel(x - 1, y).a == 0.0 or img.get_pixel(x + 1, y).a == 0.0 or img.get_pixel(x, y - 1).a == 0.0 or img.get_pixel(x, y + 1).a == 0.0:
					soft.set_pixel(x, y, Color(c.r, c.g, c.b, 0.25))

	# Trim transparent margin and resize neatly to 384px max dimension
	var used := soft.get_used_rect()
	if used.size.x > 16 and used.size.y > 16:
		var pad := 8
		var rx := maxi(0, used.position.x - pad)
		var ry := maxi(0, used.position.y - pad)
		var rw := mini(w - rx, used.size.x + pad * 2)
		var rh := mini(h - ry, used.size.y + pad * 2)
		soft = soft.get_region(Rect2i(rx, ry, rw, rh))
	var max_dim := maxi(soft.get_width(), soft.get_height())
	if max_dim > 384:
		var sc := 384.0 / float(max_dim)
		soft.resize(int(soft.get_width() * sc), int(soft.get_height() * sc), Image.INTERPOLATE_LANCZOS)
	return soft

func _is_bg_white(c: Color) -> bool:
	return c.r > 0.87 and c.g > 0.87 and c.b > 0.85 and absf(c.r - c.b) < 0.08

func _generate_normal_dish(dst_res: String) -> void:
	var out_dir := ProjectSettings.globalize_path(dst_res.get_base_dir())
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := Image.create(320, 320, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ink := Color(0.09, 0.07, 0.06, 1.0)
	var rim := Color(0.91, 0.85, 0.72, 1.0)
	var inner := Color(0.96, 0.92, 0.82, 1.0)
	var ring := Color(0.32, 0.25, 0.18, 1.0)
	for y in range(320):
		for x in range(320):
			var d := Vector2(x - 160, y - 160).length()
			if d <= 148.0 and d >= 136.0:
				img.set_pixel(x, y, ink)
			elif d < 136.0 and d >= 106.0:
				img.set_pixel(x, y, rim)
			elif d < 106.0 and d >= 100.0:
				img.set_pixel(x, y, ring)
			elif d < 100.0:
				img.set_pixel(x, y, inner)
	img.save_png(ProjectSettings.globalize_path(dst_res))

func _generate_sponge(dst_res: String) -> void:
	var out_dir := ProjectSettings.globalize_path(dst_res.get_base_dir())
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := Image.create(128, 96, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ink := Color(0.09, 0.07, 0.06, 1.0)
	var yellow := Color(0.89, 0.75, 0.36, 1.0)
	var scrub := Color(0.28, 0.36, 0.22, 1.0)
	for y in range(10, 86):
		for x in range(10, 118):
			var border := x < 16 or x > 111 or y < 16 or y > 79
			if border:
				img.set_pixel(x, y, ink)
			elif y < 30:
				img.set_pixel(x, y, scrub)
			else:
				img.set_pixel(x, y, yellow)
	img.save_png(ProjectSettings.globalize_path(dst_res))

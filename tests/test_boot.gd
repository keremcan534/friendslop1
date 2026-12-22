extends RefCounted

func run(t) -> void:
	t.assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_width", 0)), 1920, "viewport_width must be 1920")
	t.assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_height", 0)), 1080, "viewport_height must be 1080")
	t.assert_eq(str(ProjectSettings.get_setting("display/window/stretch/mode", "")), "canvas_items", "stretch mode must be canvas_items")
	t.assert_true(AudioServer.get_bus_index("SFX") != -1, "SFX audio bus must exist")
	t.assert_true(AudioServer.get_bus_index("Ambience") != -1, "Ambience audio bus must exist")
	t.assert_true(AudioServer.get_bus_index("UI") != -1, "UI audio bus must exist")
	t.assert_true(AudioServer.get_bus_index("Jumpscare") != -1, "Jumpscare audio bus must exist")

extends Node

const DEFAULT_BASE_DIR := "user://saves"
const DEFAULT_SLOT := "slot_1"

func _slot_dir(slot_id: String, base_dir: String) -> String:
	return base_dir.rstrip("/") + "/" + slot_id

func save_morning_snapshot(slot_id: String = DEFAULT_SLOT, base_dir: String = DEFAULT_BASE_DIR) -> String:
	var dir_path := _slot_dir(slot_id, base_dir)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var snapshot_id := "day_%04d_%03d" % [GameState.year, GameState.day_in_year]
	var file_path := dir_path + "/" + snapshot_id + ".json"

	var payload := {
		"snapshot_id": snapshot_id,
		"year": GameState.year,
		"day_in_year": GameState.day_in_year,
		"season_id": GameState.get_current_season_id(),
		"cash": GameState.cash,
		"state": GameState.to_dict()
	}
	var f := FileAccess.open(file_path, FileAccess.WRITE)
	if f == null:
		push_error("SaveManager failed to open write file: " + file_path)
		return ""
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	return snapshot_id

func _parse_json_safe(text: String) -> Variant:
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return null
	return parser.data

func list_snapshots(slot_id: String = DEFAULT_SLOT, base_dir: String = DEFAULT_BASE_DIR) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var dir_path := _slot_dir(slot_id, base_dir)
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return result
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			var fpath := dir_path + "/" + fname
			var parsed = _parse_json_safe(FileAccess.get_file_as_string(fpath))
			if parsed is Dictionary and parsed.has("state") and parsed["state"] is Dictionary:
				result.append({
					"snapshot_id": str(parsed.get("snapshot_id", fname.get_basename())),
					"year": int(parsed.get("year", 1)),
					"day_in_year": int(parsed.get("day_in_year", 1)),
					"season_id": str(parsed.get("season_id", "spring")),
					"cash": int(parsed.get("cash", 0))
				})
		fname = dir.get_next()
	dir.list_dir_end()
	result.sort_custom(func(a, b): return str(a["snapshot_id"]) < str(b["snapshot_id"]))
	return result

func get_latest_snapshot_id(slot_id: String = DEFAULT_SLOT, base_dir: String = DEFAULT_BASE_DIR) -> String:
	var snaps := list_snapshots(slot_id, base_dir)
	if snaps.is_empty():
		return ""
	return str(snaps[snaps.size() - 1]["snapshot_id"])

func rewind_to_snapshot(snapshot_id: String, slot_id: String = DEFAULT_SLOT, base_dir: String = DEFAULT_BASE_DIR) -> Dictionary:
	var file_path := _slot_dir(slot_id, base_dir) + "/" + snapshot_id + ".json"
	if not FileAccess.file_exists(file_path):
		return {"ok": false, "error": "snapshot_not_found"}
	var text := FileAccess.get_file_as_string(file_path)
	var parsed = _parse_json_safe(text)
	if not (parsed is Dictionary) or not parsed.has("state") or not (parsed["state"] is Dictionary):
		return {"ok": false, "error": "corrupt_snapshot"}
	GameState.from_dict(parsed["state"])
	return {"ok": true, "error": ""}

extends Node

const DEFAULT_BASE_DIR := "user://saves"
const DEFAULT_SLOT := "slot_1"

func _slot_dir(slot_id: String, base_dir: String) -> String:
	return base_dir.rstrip("/") + "/" + slot_id

func clear_slot(slot_id: String = DEFAULT_SLOT, base_dir: String = DEFAULT_BASE_DIR) -> void:
	var dir_path := _slot_dir(slot_id, base_dir)
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and (fname.ends_with(".json") or fname.ends_with(".tmp")):
			dir.remove(fname)
		fname = dir.get_next()
	dir.list_dir_end()

func truncate_after_snapshot(snapshot_id: String, slot_id: String = DEFAULT_SLOT, base_dir: String = DEFAULT_BASE_DIR) -> void:
	var dir_path := _slot_dir(slot_id, base_dir)
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			var stem := fname.get_basename()
			if stem > snapshot_id:
				dir.remove(fname)
		fname = dir.get_next()
	dir.list_dir_end()

func save_morning_snapshot(slot_id: String = DEFAULT_SLOT, base_dir: String = DEFAULT_BASE_DIR) -> String:
	var dir_path := _slot_dir(slot_id, base_dir)
	var abs_dir := ProjectSettings.globalize_path(dir_path)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var snapshot_id := "day_%04d_%03d" % [GameState.year, GameState.day_in_year]
	var file_path := dir_path + "/" + snapshot_id + ".json"
	var tmp_path := file_path + ".tmp"

	var payload := {
		"snapshot_id": snapshot_id,
		"year": GameState.year,
		"day_in_year": GameState.day_in_year,
		"season_id": GameState.get_current_season_id(),
		"cash": GameState.cash,
		"state": GameState.to_dict()
	}
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		push_error("SaveManager failed to open temp write file: " + tmp_path)
		return ""
	f.store_string(JSON.stringify(payload, "  "))
	f.flush()
	f.close()

	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_dst := ProjectSettings.globalize_path(file_path)
	if FileAccess.file_exists(file_path):
		DirAccess.remove_absolute(abs_dst)
	var err := DirAccess.rename_absolute(abs_tmp, abs_dst)
	if err != OK:
		push_error("SaveManager atomic rename failed: %d" % err)
		return ""
	return snapshot_id

func _parse_json_safe(text: String) -> Variant:
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return null
	return parser.data

func _validate_state_schema(state: Variant) -> bool:
	if not (state is Dictionary):
		return false
	var s: Dictionary = state
	for req_num in ["year", "day_in_year", "cash"]:
		if not s.has(req_num):
			return false
		var v = s[req_num]
		if not (v is int or v is float):
			return false
	if s.has("owned_upgrades") and not (s["owned_upgrades"] is Array):
		return false
	if s.has("story_flags") and not (s["story_flags"] is Dictionary):
		return false
	if s.has("anomaly_affinity") and not (s["anomaly_affinity"] is Dictionary):
		return false
	if s.has("family"):
		if not (s["family"] is Dictionary):
			return false
		var fam: Dictionary = s["family"]
		for k in fam.keys():
			if not (fam[k] is Dictionary):
				return false
			var m: Dictionary = fam[k]
			if m.has("health") and not (m["health"] is int or m["health"] is float):
				return false
	return true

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
			if parsed is Dictionary and _validate_state_schema(parsed.get("state")):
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
	if not (parsed is Dictionary) or not _validate_state_schema(parsed.get("state")):
		return {"ok": false, "error": "corrupt_snapshot"}
	GameState.from_dict(parsed["state"])
	return {"ok": true, "error": ""}

extends RefCounted

func run(t) -> void:
	var root: Window = t.root
	var l10n = root.get_node_or_null("LocalizationService")
	var db = root.get_node_or_null("ContentDB")
	var platform = root.get_node_or_null("PlatformService")
	t.assert_true(l10n != null, "LocalizationService autoload must exist")
	t.assert_true(db != null, "ContentDB autoload must exist")
	t.assert_true(platform != null, "PlatformService autoload must exist")
	if l10n == null or db == null or platform == null:
		return

	# Default locale TR + diacritics integrity
	t.assert_eq(l10n.get_locale(), "tr", "default locale must be tr")
	var new_game_tr: String = l10n.tr_key("menu.new_game")
	t.assert_true(new_game_tr != "menu.new_game" and new_game_tr.length() > 0, "menu.new_game must resolve in tr")
	var diacritic_sample: String = l10n.tr_key("test.diacritics_probe")
	for ch in ["ğ", "ş", "ı", "İ", "ö", "ü", "ç"]:
		t.assert_true(diacritic_sample.contains(ch), "TR diacritic must survive JSON roundtrip: " + ch)

	# Switch to EN and verify signal
	var captured := {"locale": ""}
	var cb := func(loc: String): captured["locale"] = loc
	l10n.locale_changed.connect(cb)
	l10n.set_locale("en")
	t.assert_eq(captured["locale"], "en", "locale_changed must emit en")
	t.assert_eq(l10n.get_locale(), "en", "get_locale must be en")
	var new_game_en: String = l10n.tr_key("menu.new_game")
	t.assert_true(new_game_en != new_game_tr and new_game_en != "menu.new_game", "en translation must differ from tr")

	# Review Focus #1: fallback on missing key & missing locale key
	t.assert_eq(l10n.tr_key("nonexistent.totally.missing.key"), "nonexistent.totally.missing.key", "missing key everywhere returns key safely")
	var fallback_val: String = l10n.tr_key("test.tr_only_fallback_probe")
	t.assert_true(fallback_val != "test.tr_only_fallback_probe" and fallback_val.length() > 0, "missing en key must fall back to tr")
	l10n.set_locale("xx_invalid")
	t.assert_eq(l10n.get_locale(), "tr", "invalid locale must fall back to tr")
	l10n.locale_changed.disconnect(cb)

	# 4 seasons across 60 days
	t.assert_eq(db.get_season_for_day(1).get("id", ""), "spring", "day 1 is spring")
	t.assert_eq(db.get_season_for_day(15).get("id", ""), "spring", "day 15 is spring")
	t.assert_eq(db.get_season_for_day(16).get("id", ""), "summer", "day 16 is summer")
	t.assert_eq(db.get_season_for_day(31).get("id", ""), "autumn", "day 31 is autumn")
	t.assert_eq(db.get_season_for_day(46).get("id", ""), "winter", "day 46 is winter")
	t.assert_eq(db.get_season_for_day(60).get("id", ""), "winter", "day 60 is winter")

	# 5 anomaly archetypes
	var anomalies: Array = db.get_all_anomalies()
	var ids: Array = []
	var archetypes: Dictionary = {}
	for a in anomalies:
		ids.append(a.get("id", ""))
		archetypes[a.get("id", "")] = a.get("archetype", "")
	t.assert_eq(archetypes.get("chomping_pot", ""), "combat", "chomping_pot is combat")
	t.assert_eq(archetypes.get("sealed_eye_plate", ""), "puzzle", "sealed_eye_plate is puzzle")
	t.assert_eq(archetypes.get("whispering_kettle", ""), "riddle", "whispering_kettle is riddle")
	t.assert_eq(archetypes.get("cracked_mug", ""), "chat", "cracked_mug is chat")
	t.assert_eq(archetypes.get("magic_lamp", ""), "genie", "magic_lamp is genie")

	# Riddle pools & Genie wishes in both locales
	for loc in ["tr", "en"]:
		var riddles: Array = db.get_riddle_pool(loc)
		t.assert_true(riddles.size() >= 6, "riddle pool >= 6 for " + loc)
		for r in riddles:
			t.assert_eq(r.get("choices", []).size(), 3, "each riddle must have 3 choices")
			var ci := int(r.get("correct_index", -1))
			t.assert_true(ci >= 0 and ci < 3, "correct_index must be 0..2")
		var wishes: Array = db.get_genie_wishes(loc)
		t.assert_eq(wishes.size(), 3, "3 genie wishes for " + loc)
		var chat: Dictionary = db.get_chat_script("cracked_mug", loc)
		t.assert_true(chat.get("turns", []).size() >= 2, "cracked_mug chat must have >=2 turns in " + loc)

	# 4 family members
	var family: Array = db.get_family_profiles()
	var fam_ids: Array = []
	for f in family:
		fam_ids.append(f.get("id", ""))
	t.assert_eq(fam_ids, ["spouse", "mother_in_law", "older_child", "younger_child"], "exact 4 family profiles")

	# Upgrades, chef modifiers, events, notes, platform stub
	t.assert_true(db.get_upgrades().size() >= 5, "at least 5 seasonal upgrades")
	t.assert_true(db.get_chef_modifiers().size() >= 4, "at least 4 chef modifiers")
	t.assert_true(db.get_evening_event("winter", 46, "tr").has("text"), "evening event must load")
	t.assert_true(db.get_shift_note("spring", 1, "tr").has("text"), "shift note must load")
	t.assert_eq(platform.is_steam_active(), false, "PlatformService stub returns false before Steam SDK")

extends Node2D
## The ending page alone, at chosen ages, without a room. Env: KEYS (models), AGES, OUT, LANG_CODE; VIEWS yaw:pitch,... draws
## the first model from each angle instead. Not a suite.
const Page := preload("res://scripts/creatures/ending_page.gd")
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const View := preload("res://scripts/creatures/trial_view.gd")
const Ink := preload("res://scripts/creatures/creature_ink.gd")


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("1b2233"))
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/trial_ending.json"))
	var lang := OS.get_environment("LANG_CODE")
	var langs := lang.split(",") if lang != "" else PackedStringArray(["en"])
	var keys := OS.get_environment("KEYS").split(",")
	var ages := OS.get_environment("AGES").split_floats(",")
	var spec := SpellSpec.new()
	spec.subject = "fire"
	spec.form = "lance"
	var n := 0
	var views := OS.get_environment("VIEWS").split(",",false)
	if not views.is_empty():
		for i in views.size()-1:
			keys.append(keys[0])
	for j in keys.size():
		var key := keys[j]
		Loc.apply(langs[j % langs.size()])
		if not views.is_empty():
			cfg.plate.value.views[key] = Array(views[j].split_floats(":"))
			Ink._done.clear()
		for a in ages:
			var t := Time.get_ticks_msec()
			var page := Page.new()
			page.plate = Ink.plate(key, cfg.plate.value, cfg.folded.value)
			print(key, " strokes ", page.plate.strokes.size(), " ms ", Time.get_ticks_msec() - t)
			var name := CreatureDirector.creature_name(key)
			page.title = View.strings().get(name,name)
			page.kind = OS.get_environment("KIND") if OS.has_environment("KIND") else "plain"
			page.line = Loc.t("Fire had the last word.")
			if page.kind == "leaf":
				page.title = Loc.t(Course.TITLES[j])
				page.line = Loc.t("At midnight a forgotten voice calls from the lecture hall.")
				page.next = Loc.t(Course.TITLES[j+1])
				page.rooms = 5
				page.emblem = j
			page.times = cfg.times.value.ordinary
			page.tint = Color("f37c1b")
			page.sigil = GlyphShapes.build("M")
			page.facts.assign([{"icon": "first", "text": Loc.t("New page in the bestiary")}, {"icon": "spell", "text": SpellNames.of(spec), "path": GlyphShapes.build("M")}, {"icon": "whole", "text": Loc.t("Not a scratch on you")}])
			add_child(page)
			var k := get_viewport_rect().size.x / (ages.size() if keys.size() == 1 else 4) / 610.0
			page.scale = Vector2.ONE * k
			page.position = Vector2(n % (ages.size() if keys.size() == 1 else 4) * 610, n / (ages.size() if keys.size() == 1 else 4) * 810) * k
			page.show_age(a)
			n += 1
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	get_tree().quit()

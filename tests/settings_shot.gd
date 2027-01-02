extends Node
## Stills of the settings page alone (main.gd -- --probe settings_shot): SHOT_DIR=dir, LANGS=en,de (codes). No academy
## behind it, so it takes seconds. Prints where the last row ends.
const ROWS := [["language", "Language"], ["audio", "Sound"], ["buttons", "Draw with left click"], ["motion", "Normal shake"],
	["vision", "Color aid off"], ["names", "Spell names", "Discoveries"], ["book_size", "Book size", "Medium"], ["guidance", "Guidance on"],
	["aim", "Aim sensitivity", 100], ["draw", "Draw sensitivity", 100], ["back", "Back"]]


func _ready() -> void:
	var ui := HubUI.new()
	add_child(ui)
	for code: String in OS.get_environment("LANGS").split(",", false):
		Loc.apply(code)
		ui.open_pause(ROWS, "settings", "", "names")
		for i in 4:
			await get_tree().process_frame
		var low := 0.0
		for b: Node in ui.pause.find_children("*", "Button", true, false):
			low = maxf(low, (b as Button).get_global_rect().end.y)
		print("SETTINGS %s end %.0f of %.0f" % [code, low, ui.vsize().y])
		if DisplayServer.get_name() != "headless":
			get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR") + "/settings_%s.png" % code)
	get_tree().quit()

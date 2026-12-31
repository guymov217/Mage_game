extends SceneTree
## Every glyph of the game on one sheet, drawn from the shapes the recognizer reads (docs/tech/glyph_reading.md):
##   godot --headless --path . --script res://tests/casting/glyph_sheet.gd -- out.json
func _init() -> void:
	var out := []
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json")).schools
	for r: Dictionary in rows:
		var pts := []
		for p: Vector2 in GlyphShapes.build(String(r.symbol)):
			pts.append([snappedf(p.x, 0.001), snappedf(p.y, 0.001)])
		out.append({"id": r.id, "symbol": r.symbol, "color": r.color, "points": pts})
	FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string(JSON.stringify(out))
	quit()

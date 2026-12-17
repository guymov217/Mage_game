extends Node
## (Clothes, docs/tech/clothes.md 2.10, 7.17) Torn cloth never reads as a wound: every cloth state's colour (char, frost)
## is far from the wound reds, the cloth's inward faces draw its lining (never flesh), a torn edge shows light thread, and
## the embers glow dimmer than fire.

var t


func test_cloth_never_reads_as_a_wound() -> void:
	var reds := [Color(0.55, 0.05, 0.05), Color(0.7, 0.12, 0.1), Color(0.42, 0.04, 0.05)]
	var sh := FileAccess.get_file_as_string("res://shaders/voxel_body.gdshader")
	var looks := {"char": Fire.CHAR, "frost": Fire.FROST}
	for k in looks:
		var col: Color = looks[k]
		for r: Color in reds:
			var d := Vector3(col.r - r.r, col.g - r.g, col.b - r.b).length()
			t.check(d > 0.25, "%s is far from the wound's red (%.2f)" % [k, d])
	t.check(sh.contains("cloth_in") and sh.contains("cloth_inside"), "the cloth's inward faces draw its lining, never flesh")
	t.check(Tuning.f("cloth.ember_glow") < 1.0, "embers glow dimmer than the fire (%.2f)" % Tuning.f("cloth.ember_glow"))
	t.check(Tuning.f("cloth.thread_light") > 0.0, "a torn edge shows light thread, not red")

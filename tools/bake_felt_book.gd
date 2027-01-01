extends SceneTree
## Makes the parts of the spellbook that never change (scripts/ordan/book/felt_book.gd) into meshes: art/book/felt_*.res
##   <godot> --headless --path . -s tools/bake_felt_book.gd
const OUT := "res://art/book/felt_%s.res"


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var Book: GDScript = load("res://scripts/ordan/book/felt_book.gd")          # (now that the autoloads are there)
	var zero := Vector3(0, 0, Book.PAGE)
	for row: Array in [["left", Book.half(-1), zero], ["right", Book.half(1), zero], ["spine", Book.spine(), Vector3(0, 0, 4)], ["leaf", Book.leaf(), Vector3.ZERO]]:
		var t := Time.get_ticks_msec()
		var mesh: ArrayMesh = row[1].mesh(row[2], Book.CELL)
		ResourceSaver.save(mesh, OUT % row[0], ResourceSaver.FLAG_COMPRESS)
		print("BAKED ", row[0], " ", row[1].cells.size(), " cells, ", mesh.surface_get_array_len(0) / 4, " faces, ", Time.get_ticks_msec() - t, " ms, ",
			FileAccess.get_file_as_bytes(OUT % row[0]).size() / 1024, " KB")
	quit()

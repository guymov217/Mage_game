extends Node3D
const Trellis := preload("res://scripts/creatures/pot_trellis.gd")
var t


func _panel(dx: float) -> Breakable:
	return Breakable.make(self,"ac_wood_screen","wood",Vector3(dx,0,0),0.0,
		Courtyard._box(Vector3(2.4,1.82,0.16)),Vector3(0,0.91,0),[],{},true)


func test_bark_replaces_the_practice_target_even_on_its_pieces() -> void:
	var ordinary := _panel(-4.0)
	var tall := _panel(0.0)
	var yard := _panel(4.0)
	Trellis.dress(ordinary)
	Trellis.dress(tall,true)
	t.check(ordinary.visual.has_node("Shoots") and not tall.visual.has_node("Shoots"),"the tall trellis has its own canopy")
	for prop in [ordinary,tall]:
		var untouched := true
		var painted: Array = VoxelArt._mesh_instances(prop.visual)
		for face: MeshInstance3D in painted:
			untouched = untouched and face.material_override==Trellis._timber
		t.check(not painted.is_empty() and untouched,"the planted screen ignores target colours")
		prop._assemble()
		var pieces := 0
		for piece: Dictionary in prop._chunks:
			if piece.node.material_override==Trellis._timber:
				pieces += 1
		t.check(pieces>0 and pieces==prop._chunks.size(),"chips retain the bark")
	for face: MeshInstance3D in VoxelArt._mesh_instances(yard.visual):
		t.check(face.material_override!=Trellis._timber,"ordinary practice has no tree material")
	yard._assemble()
	for piece: Dictionary in yard._chunks:
		t.check(piece.node.material_override!=Trellis._timber,"cached pieces keep their original materials")
	for prop in [ordinary,tall,yard]:
		prop.queue_free()
	await get_tree().process_frame

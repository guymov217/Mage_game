extends Node
## Exercise the actual displayed cells through refolds, cancellation and knot loss.
const Visual := preload("res://scripts/creatures/creature_visual.gd")
const Fold := preload("res://scripts/creatures/fold_map.gd")
var t


func _load(v: Node3D, key: String) -> void:
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string("res://art/creatures/catalog.json"))
	for entry: Dictionary in catalog:
		if entry.id==key:
			var size: Array = entry.size_m
			v.load_art(key, Vector3(size[0],size[1],size[2]))
			return


func _pose() -> Dictionary:
	return {"age":0.3, "serial":1, "memory":{}, "telegraph":0.0, "stagger":0.0}


# Imported mesh colours are linear and can lose one byte step in the renderer.
func _has_rgb(colors: PackedColorArray, wanted: Color) -> bool:
	for c in colors:
		if absi(c.r8-wanted.r8)<=1 and absi(c.g8-wanted.g8)<=1 and absi(c.b8-wanted.b8)<=1:
			return true
	return false


func test_paper_palette_on_resting_meshes_and_moving_cells() -> void:
	var sheet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/folding.json"))
	var paper := Color(String(sheet.look.palette.paper))
	var edge := Color(String(sheet.look.palette.torn_edge))
	t.eq(Visual.FoldlingSurface.INKS.tear,edge,"moving tear ink")
	var v := Visual.new()
	add_child(v)
	for key: String in ["foldling_crane","foldling_frog","foldling_box","foldling_sheet"]:
		_load(v,key)
		var moving := Visual.FoldlingSurface._colors(key)
		var rest := PackedColorArray()
		var same_ink := true
		for part in v._parts:
			for i in part.mesh.get_surface_count():
				rest.append_array(part.mesh.surface_get_arrays(i)[Mesh.ARRAY_COLOR])
				var mat := part.get_surface_override_material(i) as ShaderMaterial
				same_ink = same_ink and mat.get_shader_parameter("torn_edge")==edge
		t.check(same_ink,key+" torn fibres on resting surfaces")
		t.check(_has_rgb(moving,paper) and _has_rgb(moving,edge),key+" VOX colours during a fold")
		t.check(_has_rgb(rest,paper.srgb_to_linear()) and _has_rgb(rest,edge.srgb_to_linear()),key+" GLB colours at rest")
	v.free()


func test_torn_sheet_and_scorched_edges_survive_all_four_folds() -> void:
	var v := Visual.new()
	add_child(v)
	_load(v,"foldling_crane")
	var cut := [201,301,904,295,639,218]
	var keys := []
	for id: int in cut:
		keys.append(v.paper_key(id))
	t.eq(v.remove_keys(keys),6,"six holes")
	t.eq(v.part_name_at(keys[0]),Fold.part("foldling_crane",cut[0]),"removed keys keep their sections")
	t.eq(v.paper_id(keys[0]),cut[0],"removed keys keep their source IDs")
	v.mark_paper([64,65],"ember")
	v.mark_paper([33],"crease")
	v.mark_paper([34],"burn")
	var pose := _pose()
	for target: String in ["foldling_frog","foldling_box","foldling_sheet","foldling_crane"]:
		pose.memory = {"fold_target":target,"fold_start":0.5,"fold_steps":0}
		for step in range(5):
			pose.age = 0.4+step*0.1
			pose.memory.fold_steps = step
			v.animate(pose,0.01)
			t.eq(v._paper._moving.multimesh.visible_instance_count,1194,"no hole filled in during fold")
			var pos := Fold.step_position(v._model,target,920,step)
			t.check(v.posed_point(v.paper_key(920)).is_equal_approx(v.transform*pos),"pose follows the mapped cell")
		_load(v,target)
		pose.memory = {}
		v.animate(pose,0.01)
		t.eq(v.cell_count(),1194,"same surviving cells after fold")
		for id: int in cut:
			t.eq(v.paper_key(id),Vector3i(-1,-1,-1),"same hole after fold")
		t.eq(v._paper.damage[64],"ember","glowing edge keeps its paper address")
		t.eq(v._paper.damage[33],"crease","crumple follows its sheet coordinates")
		t.eq(v._paper.damage[34],"burn","burnt paper stays charred")
	v.clear_embers()
	t.eq(v._paper.damage[64],"burn","dousing fire leaves soot")
	v.free()


func test_knot_damage_and_interrupted_turns() -> void:
	var v := Visual.new()
	add_child(v)
	_load(v,"foldling_crane")
	t.eq(v.knot_remaining(),216,"rune has six cubed actual voxels")
	var first := v.damage_knot(v.knot_center(),0.096)
	t.check(first>0 and v.knot_loss()<0.5,"a first bolt can open a partial wound")
	var pose := _pose()
	pose.memory = {"fold_target":"foldling_box","fold_steps":2}
	v.animate(pose,0.01)
	t.check(v._paper._moving.visible,"crease presents the moving voxels")
	pose.memory = {}
	v.animate(pose,0.01)
	t.check(not v._paper._moving.visible and v._parts[0].visible,"cancel restores rest model")
	_load(v,"foldling_sheet")
	t.eq(v.knot_remaining(),216-first,"knot wound persists across poses")
	t.eq(v.cell_count(),1200,"rune material is separate from page")
	v.damage_knot(v.knot_center(),0.096)
	t.check(v.knot_loss()>0.5,"two bolts penetrate more than half the knot")
	v.fade_knot()
	t.check(v._paper._faded,"collapsed knot is inert")
	v.free()


func test_crumpled_page_opens_with_the_same_holes() -> void:
	var v := Visual.new()
	add_child(v)
	_load(v,"foldling_frog")
	v.remove_keys([v.paper_key(99),v.paper_key(765)])
	var pose := _pose()
	pose.memory = {"grip_start":0.1,"grip_end":0.5,"crumpled":1.0}
	pose.age = 0.6
	v.animate(pose,0.01)
	var ball: PackedVector3Array = v._paper.positions
	t.eq(v._paper._moving.multimesh.visible_instance_count,1198,"holes stay open during grip")
	var seen := {}
	for point in ball:
		seen[point] = true
	t.eq(seen.size(),1200,"even removed cells have unique positions in the ball")
	pose.memory = {"open_until":3.0,"fold_target":"foldling_sheet"}
	pose.age = 1.0
	v.animate(pose,0.01)
	t.check(v._paper.positions==ball,"release starts at the compressed pose")
	pose.age = 2.99
	v.animate(pose,0.01)
	t.check(v._paper.positions==Fold.positions("foldling_sheet"),"release leads into the open sheet")
	_load(v,"foldling_sheet")
	t.eq(v.paper_key(765),Vector3i(-1,-1,-1),"refolding did not repair the hole")
	v.free()

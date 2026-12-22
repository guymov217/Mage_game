extends Node
## Compare the projected edge masks with the actual rest poses and a
## damaged sheet. The camera regression covers fragment colour at 12 m.
const Visual := preload("res://scripts/creatures/creature_visual.gd")
const Paper := preload("res://scripts/creatures/foldling_surface.gd")
var t


func _page() -> Visual:
	CreatureDirector.encounters()
	var v := Visual.new()
	add_child(v)
	return v


func _texel(v: Visual, id: int) -> Color:
	var p := v._paper.keys[id]
	var i := p.x+v._dims.x*(p.y+v._dims.y*p.z)
	return v._image.get_pixel(i%1024,i/1024)


func test_edges_only_on_exposed_columns_of_all_four_poses() -> void:
	var v := _page()
	for key: String in ["foldling_sheet","foldling_box","foldling_crane","foldling_frog"]:
		v.load_art(key,CreatureDirector._art[key])
		var marked := 0
		var clean := true
		for id in v._paper.keys.size():
			var edge := _texel(v,id)
			if edge.a>0.0:
				marked += 1
			clean = clean and edge.r==0.0
		t.check(marked>0 and marked<1000 and clean,key+" the page interior is not a grid or a wound")
		if key=="foldling_sheet":
			t.eq(marked,136,"only the four outer sides of a 40 by 30 sheet")
		var material := v._parts[0].get_surface_override_material(0) as ShaderMaterial
		t.check(material.shader!=Visual._shader and v.knot_remaining()==216,"paper-only shader, separate gold knot")
	v.load_art("ink_drop",CreatureDirector._art["ink_drop"])
	var plain := v._parts[0].get_surface_override_material(0) as ShaderMaterial
	t.check(v._image.get_format()==Image.FORMAT_R8 and plain.shader==Visual._shader,"other creature keeps its original material")
	v.free()


func test_holes_and_damage_keep_a_separate_channel_during_a_fold() -> void:
	var v := _page()
	v.load_art("foldling_sheet",CreatureDirector._art["foldling_sheet"])
	t.eq(_texel(v,249).a,0.0,"uncut interior")
	v.remove_keys([v.paper_key(250)])
	var lip := _texel(v,249)
	t.check(_texel(v,250).r==1.0 and lip.r>0.05 and roundi(lip.a*15.0)==2,"cut exposes only the right side of its left neighbour")
	v.mark_paper([249],"ember")
	t.check(_texel(v,249).r>0.48 and _texel(v,249).a==lip.a,"ember does not erase a seam")
	v.mark_paper([249],"clear")
	t.check(_texel(v,249).r==0.0 and _texel(v,249).a==lip.a,"dousing preserves exposure")
	var pose := {"age":0.3,"serial":1,"telegraph":0.0,"stagger":0.0,
			"memory":{"fold_target":"foldling_crane","fold_steps":0}}
	for stage in 5:
		pose.memory.fold_steps = stage
		v.animate(pose,0.01)
		var moving := v._paper._moving_edges
		if stage==0:
			t.eq(roundi(moving[249].a*15.0),2,"same cut at the start of the turn")
		t.eq(v._paper._moving.multimesh.visible_instance_count,1199,"the missing cell stays absent")
		t.eq(v._paper._rune.multimesh.visible_instance_count,216,"knot remains separate at every step")
	v.free()


# The sparse version is an independent reference for each of the twelve
# neighbouring columns, including collapsed plies and negative coordinates.
func _expected(points: PackedVector3Array, unit: float, holes: Dictionary) -> PackedColorArray:
	var axes := [{},{},{}]
	var keys: Array[Vector3i] = []
	for id in points.size():
		var p := Vector3i((points[id]/unit+Vector3.ONE*0.001).floor())
		keys.append(p)
		if not holes.has(id):
			axes[0][Vector2i(p.y,p.z)] = true
			axes[1][Vector2i(p.x,p.z)] = true
			axes[2][Vector2i(p.x,p.y)] = true
	var colors := PackedColorArray()
	for p: Vector3i in keys:
		colors.append(Color(0.0,_open(Vector2i(p.y,p.z),axes[0]),
				_open(Vector2i(p.x,p.z),axes[1]),_open(Vector2i(p.x,p.y),axes[2])))
	return colors


func _open(p: Vector2i, occupied: Dictionary) -> float:
	var bits := int(not occupied.has(p+Vector2i.LEFT)) + 2*int(not occupied.has(p+Vector2i.RIGHT))
	bits += 4*int(not occupied.has(p+Vector2i.UP)) + 8*int(not occupied.has(p+Vector2i.DOWN))
	return bits/15.0


func test_scratch_projection_preserves_crease_masks_and_reopens_cut_sides() -> void:
	var v := _page()
	v.load_art("foldling_crane",CreatureDirector._art["foldling_crane"])
	var pose := {"age":0.3,"serial":1,"telegraph":0.0,"stagger":0.0,"memory":{}}
	for target: String in ["foldling_frog","foldling_box","foldling_sheet","foldling_crane"]:
		pose.memory = {"fold_target":target,"fold_steps":0}
		for step in 5:
			pose.memory.fold_steps = step
			v.animate(pose,0.01)
			var want := _expected(v._paper.positions,v.voxel_m,v._holes)
			t.check(v._paper._moving_edges==want,"%s fold %d matches sparse projection" % [target,step])
			if step==2:
				v.mark_paper([249],"ember")
				v.animate(pose,0.01)
				t.check(v._paper._moving_edges==want,"dye does not move a margin")
				var cell := v.paper_key(250+v._holes.size())
				v.remove_keys([cell])
				v.animate(pose,0.01)
				t.check(v._paper._moving_edges==_expected(v._paper.positions,v.voxel_m,v._holes),
						"new cut during a fold updates the displayed mask immediately")
		v.load_art(target,CreatureDirector._art[target])
		pose.memory = {}
		v.animate(pose,0.01)
	v.free()


func test_cancelled_turn_restores_frayed_page_without_losing_ink() -> void:
	var v := _page()
	v.load_art("foldling_sheet",CreatureDirector._art["foldling_sheet"])
	var pose := {"age":0.3,"serial":1,"telegraph":0.0,"stagger":0.0,
			"memory":{"fold_target":"foldling_crane","fold_steps":2}}
	v.animate(pose,0.01)
	v.remove_keys([v.paper_key(250)])
	v.mark_paper([249],"ember")
	v.animate(pose,0.01)
	t.eq(v._paper._edge_holes,0,"hidden rest texture is not projected during the turn")
	pose.memory = {}
	v.animate(pose,0.01)
	var seam := _texel(v,249)
	t.check(roundi(seam.a*15.0)==2 and seam.r>0.48,"restored paper keeps the new edge and the ember")
	t.check(_texel(v,250).r==1.0 and not v._paper._moving.visible,"old pose still has a hole")
	v.free()

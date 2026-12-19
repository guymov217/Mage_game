extends Node
## Geometry checks independent of animation, damage effects and combat.
const Fold = preload("res://scripts/creatures/fold_map.gd")
const KEYS := ["foldling_sheet","foldling_box","foldling_frog","foldling_crane"]
var t


func test_each_voxel_has_one_material_address_and_the_right_part() -> void:
	var names: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/creatures/cell_parts.json"))
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string("res://art/creatures/catalog.json"))
	for row: Dictionary in catalog:
		var key: String = row.id
		if key not in KEYS:
			continue
		var src := FileAccess.get_file_as_bytes("res://art/creatures/voxels/"+key+".vox")
		var parts := Marshalls.base64_to_raw(names[key]).decompress(Fold.COUNT,FileAccess.COMPRESSION_DEFLATE)
		var order: PackedInt32Array = Fold.ids(key)
		var positions: PackedVector3Array = Fold.positions(key)
		var unique := {}
		var size := Vector3(src.decode_u32(32),src.decode_u32(40),src.decode_u32(36))
		for i in order.size():
			var id := order[i]
			var off := 60+4*i
			var cell := Vector3(src[off],src[off+2],size.z-1-src[off+1])
			var local := (cell+Vector3.ONE*0.5-size*0.5)*float(row.voxel_m)
			if not positions[id].is_equal_approx(local) or Fold.part(key,id) != row.parts[parts[i]]:
				t.check(false,"bad material position or anatomical section "+key+" "+str(i))
				return
			unique[id] = true
		t.eq(unique.size(),1200,"all paper cells used once by "+key)


func test_box_hole_unfolds_into_twelve_mirrored_holes() -> void:
	var pts: PackedVector3Array = Fold.positions("foldling_box")
	var holes := {}
	for id in pts.size():
		var p := pts[id]
		if is_equal_approx(p.x,-0.10) and is_equal_approx(p.z,0.06):
			holes[id] = true
	t.eq(holes.size(),12,"hole goes through all twelve plies")
	# x lies two cells inside the pleats, z six inside an even row.
	for x in [12,17,32,37]:
		for y in [6,13,26]:
			t.check(holes.has(x+y*40),"mirrored crease at "+str(Vector2i(x,y)))
	t.check(Fold.rune_center("foldling_box").length() < 0.021,"seal sits in the middle of the block")
	for id in pts.size():
		if Fold.is_rune(id):
			t.check(pts[id].length() < 0.15,"seal stays in the core")


func test_losing_one_wing_locks_the_crane_only_at_half() -> void:
	var holes := {}
	for id in 1200:
		if Fold.part("foldling_crane",id) == "wing_l":
			holes[id] = true
			if holes.size()==149:
				t.check(not Fold.locked("foldling_crane",holes),"149 of 300 wing cells")
			if holes.size()==150:
				break
	t.check(Fold.locked("foldling_crane",holes),"a half-lost wing locks flight")
	t.check(not Fold.locked("foldling_box",holes),"the same page can still form a block")
	t.eq(Fold.rune_loss(holes),0.0,"wing cuts do not touch the central seal")


func _continuous(pose: PackedVector3Array) -> bool:
	for i in pose.size():
		var p := pose[i]
		for stride in [1,40]:
			if i<stride or (stride==1 and i%40==0):
				continue
			var delta: Vector3 = (p-pose[i-stride]).abs()
			if maxf(delta.x,maxf(delta.y,delta.z))>0.04001:
				return false
	return true


func test_each_of_four_crease_steps_has_a_reverse_and_exact_endpoints() -> void:
	for src: String in KEYS:
		for dst: String in KEYS:
			if src == dst:
				continue
			var previous: PackedVector3Array = Fold.positions(src)
			t.check(Fold.step_positions(src,dst,0)==previous,src+" starts in rest space")
			for step in range(1,5):
				var pose: PackedVector3Array = Fold.step_positions(src,dst,step)
				t.eq(pose.size(),1200,"one pose per material cell")
				t.check(pose != previous,"crease step visibly changes shape")
				if step<4:
					t.check(_continuous(pose),"all sheet neighbours touch in "+src+" → "+dst+" step "+str(step))
				t.check(pose == Fold.step_positions(dst,src,4-step),"crease path is reversible")
				previous = pose
			t.check(previous == Fold.positions(dst),"arrives in "+dst)


func test_side_strips_form_mirrored_limbs_and_two_plies_per_wing() -> void:
	var crane := Fold.positions("foldling_crane")
	var frog := Fold.positions("foldling_frog")
	for y in 30:
		for x in 10:
			var left := x + 40*y
			var right := 39-x + 40*y
			var other_ply := x + 40*(29-y)
			# The crane banks, so the wings differ in altitude but share
			# the same plan and each half-page lands on the other ply.
			var mate := Vector3(-crane[right].x,crane[left].y,crane[right].z)
			var second := crane[left]+Vector3.UP*(0.04 if y<15 else -0.04)
			var pair := crane[left].is_equal_approx(mate) and second.is_equal_approx(crane[other_ply])
			t.check(pair,"wing strip keeps its mirror and ply at "+str(left))
			t.check(frog[left].is_equal_approx(frog[right]*Vector3(-1,1,1)),"paired leg cells at "+str(left))

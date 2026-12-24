extends Node
## Some seconds after a defeat nothing of a creature hangs in the air: every loose piece rests on something, and it is a lump
## that fills its own box (a piece made of cells far apart lies on a corner of a box nobody sees, and looks hung up).
const FILL := 0.045       # the least share of its box a piece's cells may fill (a bent scrap fills little)
const SMALL := 0.35       # (a piece no longer than this cannot look hung up, whatever its box holds)
var t


func test_nothing_hangs() -> void:
	var seen := {}
	for row: Dictionary in CreatureDirector.encounters():
		if seen.has(row.id):
			continue
		seen[row.id] = true
		await _one(row.id)


func _one(id: String) -> void:
	var d := CreatureDirector.open(self,CreatureDirector.index_of(id),true)
	for i in 10:
		await get_tree().physics_frame
	var bodies: Array = d.active.duplicate()
	for a: Creature in bodies:
		a.next_attack = INF
		a.erase_cells(_near(a),true,Vector3.RIGHT)   # (the last blow takes its piece, as a blow does)
		d.defeat(a)
	for i in 60*8:
		await get_tree().physics_frame
	var hung := []
	for piece in get_tree().get_nodes_in_group(Creature.CHIP_GROUP):
		if not d.is_ancestor_of(piece) and not d.yard.is_ancestor_of(piece) or not piece is Chunk:
			continue
		var box: Vector3 = piece.half*2.0
		if maxf(box.x,maxf(box.y,box.z)) > SMALL and piece.has_meta("cells_m3") and float(piece.get_meta("cells_m3"))/(box.x*box.y*box.z) < FILL:
			hung.append("%s is a spread-out piece (%.1f m)" % [piece.name,box.length()])
		elif piece.global_position.y > 0.5 and piece.linear_velocity.length() < 0.4 and not piece.test_move(piece.global_transform,Vector3.DOWN*0.12):
			hung.append("%s hangs %.1f m up" % [piece.name,piece.global_position.y])
	for a in bodies:
		if not is_instance_valid(a):
			continue
		for part: VoxelPart in a.parts:
			if is_instance_valid(part) and part.alive_count > 0 and not part.freeze and part.global_position.y > 0.8 \
					and part.linear_velocity.length() < 0.3 and not part.test_move(part.global_transform,Vector3.DOWN*0.15):
				hung.append("%s hangs %.1f m up" % [part.name,part.global_position.y])
	t.eq(hung,[],"%s: all of it came down" % id)
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame


## The cells next to one on its hide, as a middling blow takes them.
func _near(a: Creature) -> Array:
	var keys: Array = a.visual.cells.keys()
	if keys.is_empty():
		return []
	var at: Vector3i = keys[keys.size()/2]
	return keys.filter(func(k: Vector3i) -> bool: return Vector3(k-at).length() < 3.5)

extends Node
## (Phase 3, task P3-1; Guy's standing order: bodies are never hollow) A spell's fire on a wizard in the courtyard, with
## Fire.tick run by Matter (nothing burned in Ordan before: only Wrecksmith's Match ran it): the fire spot chars the robe,
## burns through it into the flesh, and down to the bone, which stays (scorched). What it bares is read off the body's own
## bone and organ data, never off a colour.

var t

const ROBE_PAINT := 2     # (FineBody paint id of the robe's cloth, as tests/test_verify_wizard_body.gd)


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _key(p: VoxelPart, i: int) -> Vector3i:
	return Vector3i(p.fx[i], p.fy[i], p.fz[i])


func _painted(p: VoxelPart, paint: int) -> Dictionary:
	var out := {}
	if not p.fine.has("cells"):
		return out
	var cells: PackedInt32Array = p.fine.cells
	for s in cells.size() / FineBody.CELL:
		if cells[s * FineBody.CELL + 8] == paint:
			out[Vector3i(cells[s * FineBody.CELL + 3], cells[s * FineBody.CELL + 4], cells[s * FineBody.CELL + 5])] = true
	return out


## What the burn bares on `p`: live voxels with a voxel of it gone beside them, by what they are.
func _bared(p: VoxelPart) -> Dictionary:
	var n := {"flesh": 0, "bone": 0, "organ": 0}
	for i in p.fx.size():
		if not p.alive[i]:
			continue
		var open := false
		for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			var j := p._cell(p.fx[i] + d.x, p.fy[i] + d.y, p.fz[i] + d.z)
			if j >= 0 and not p.alive[j]:
				open = true
				break
		if not open:
			continue
		if p.bone[i] != 0:
			n.bone += 1
		elif p.organ.size() > i and p.organ[i] != 0:
			n.organ += 1
		else:
			n.flesh += 1
	return n


## A fire spell held on `part` of the second wizard (a fire HitEvent with no blow, renewed each second as a beam would),
## burning for `secs`; returns what it did.
func _burn(c: Courtyard, part: VoxelPart, secs: int) -> Dictionary:
	var f: Fighter = (c.wizards[1] as Wizard).f
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var robe0 := _painted(part, ROBE_PAINT)
	var alive0 := part.alive.duplicate()
	var ft0 := c.matter.fire_ticks
	for s in secs:
		var d := src - part.global_position
		d.y = 0.0
		var at := part.global_position + d.normalized() * (maxf(part.half_ext.x, part.half_ext.z) + 0.01)
		var ev := HitEvent.new()
		ev.kind = "burn"
		ev.school = "fire"
		ev.heat = 1.0
		ev.point = at
		ev.velocity = -d.normalized()
		SpellHits.apply(ev, f, part, 0.0, at)
		part.hp = 1000.0
		await _steps(120)
	var dead := {}
	for i in part.fx.size():
		if alive0[i] and not part.alive[i]:
			dead[_key(part, i)] = true
	var torn := 0
	for k in robe0:
		if dead.has(k):
			torn += 1
	var charred := 0
	for i in part.fx.size():
		if part.alive[i] and part.colors[i].get_luminance() < 0.12:
			charred += 1
	return {"robe": robe0.size(), "dead": dead.size(), "torn": torn, "bared": _bared(part), "charred": charred, "fire_ticks": c.matter.fire_ticks - ft0, "severed": part.severed}


func test_a_fire_spot_burns_through_the_robe_into_flesh_and_bone() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var fo: VoxelPart = f.arm.L.fore
	var r := await _burn(c, fo, 7)
	print("     forearm: %s" % [r])
	t.check(r.fire_ticks > 700, "Matter ran Fire.tick while it burned (%d)" % r.fire_ticks)
	t.check(r.robe > 0 and r.torn > 0, "the sleeve's cloth burned away (%d of %d robe cells)" % [r.torn, r.robe])
	t.check(r.dead > 20, "the fire ate into the arm (%d voxels)" % r.dead)
	t.check(r.bared.flesh > 0, "it opens onto flesh (%d)" % r.bared.flesh)
	t.check(r.bared.bone > 0, "and down to the bone, which stays (%d bared)" % r.bared.bone)
	t.check(r.charred > 0, "what is left round it is charred (%d)" % r.charred)
	var tor := f.torso
	var rt := await _burn(c, tor, 5)
	print("     trunk: %s" % [rt])
	t.check(rt.torn > 0 and rt.dead > 20 and rt.bared.flesh > 0, "on the trunk too: robe gone, flesh beneath (%d torn, %d gone, %d flesh bared)" % [rt.torn, rt.dead, rt.bared.flesh])
	t.check(rt.bared.flesh + rt.bared.bone + rt.bared.organ > rt.dead / 4, "never hollow: the burn's floor is body, not a shell")
	c.queue_free()
	Physique.forced = ""

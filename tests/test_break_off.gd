extends "res://tests/duel_a_kit.gd"
## Guy, 25 Dec: a blow breaks little off a boss or a creature, and what a cut parts from the body's base comes off and falls, whole.


func _open(id: String) -> Creature:
	for i in CreatureDirector.encounters().size():
		if CreatureDirector.encounters()[i].id == id:
			var d := CreatureDirector.open(self,i,true)
			for k in 10:
				await get_tree().physics_frame
			d.set_physics_process(false)
			return d.active[0]
	return null


func _fallen() -> Array:
	return Chunk.all.filter(func(c): return is_instance_valid(c) and c.has_meta("cut_off"))


## Everything of it that no longer hangs together with the biggest lump (cells, over the whole body, at rest), leaving out what
## already floated: the cells of `apart`.
func _adrift(a: Creature, apart: Dictionary) -> Array:
	var seen := {}
	var lumps := []
	for start: Vector3i in a.visual.cells:
		if seen.has(start):
			continue
		var lump := [start]
		seen[start] = true
		var i := 0
		while i < lump.size():
			for step: Vector3i in [Vector3i.RIGHT,Vector3i.LEFT,Vector3i.UP,Vector3i.DOWN,Vector3i.BACK,Vector3i.FORWARD]:
				var k: Vector3i = lump[i]+step
				if a.visual.cells.has(k) and not seen.has(k):
					seen[k] = true
					lump.append(k)
			i += 1
		lumps.append(lump)
	lumps.sort_custom(func(x,y): return x.size() > y.size())
	var out := []
	for lump: Array in lumps.slice(1):
		if not lump.any(func(k): return apart.has(k)) and not _beside(a,lump):
			out.append(lump)
	return out


## Whether it sits right by the body (or by what does): a leaf that never quite touched its twig.
func _beside(a: Creature, lump: Array) -> bool:
	var own := {}
	for k: Vector3i in lump:
		own[k] = true
	for k: Vector3i in lump:
		for x in range(-2,3):
			for y in range(-2,3):
				for z in range(-2,3):
					if a.visual.cells.has(k+Vector3i(x,y,z)) and not own.has(k+Vector3i(x,y,z)):
						return true
	return false


func _cut(a: Creature, axis: int, share: float) -> void:
	var lo := 1000
	var hi := 0
	for k: Vector3i in a.visual.cells:
		lo = mini(lo,k[axis])
		hi = maxi(hi,k[axis])
	var at := lo+roundi((hi-lo)*share)
	var apart := {}
	var before: int = a.visual.cell_count()
	var had := _fallen().size()
	for part: Creature.Core in a.parts:
		if part.strikes == 0:
			a.note_floating(part)
		part.strikes += 1
		for idx: int in part.anchor_cells:
			if part.anchor_cells[idx] > 0:
				apart[part.grid_key(idx)] = true
	var slab: Array = a.visual.cells.keys().filter(func(k): return absi(k[axis]-at) <= 1)
	var t0 := Time.get_ticks_usec()
	a.erase_cells(slab,true)
	a.drop_cut(a.parts.duplicate(),Vector3.DOWN,"")
	var ms := (Time.get_ticks_usec()-t0)/1000.0
	var fell := _fallen()
	var lost: int = before-slab.size()-a.visual.cell_count()
	print("CUT ",a.cid," of ",before," slab ",slab.size()," fell ",lost," pieces ",fell.size()-had," ms ",ms," parts ",a.visual._names)
	t.check(lost > before/30 and fell.size() > had,"%s: what the cut parted came off (%d cells in %d pieces)" % [a.cid,lost,fell.size()-had])
	var drift := _adrift(a,apart)
	t.check(drift.is_empty(),"%s: nothing of it is left hanging in the air (%s)" % [a.cid,drift.map(func(l): return "%d of %s" % [l.size(),a._section(l[0])])])
	for part: Creature.Core in a.parts:
		var hung := {}
		for loose in part.loose_lumps():
			var id: int = part.anchor_cells.get(loose[0],0)
			t.check(id <= 0 or not hung.has(id),"%s: of a piece that hung free, one is left" % a.cid)
			hung[id] = true
	var top: Chunk = fell[-1] if not fell.is_empty() else null
	var y := top.global_position.y if top else 0.0
	for i in 90:
		await get_tree().physics_frame
	t.check(top != null and is_instance_valid(top) and (top.global_position.y < y-0.1 or y < 0.6),"%s: and it falls" % a.cid)


func test_a_whale_cut_in_two_drops_its_tail() -> void:
	var a := await _open("ink_whale")
	await _cut(a,2,0.3)
	a.director.yard.queue_free()


func test_other_bodies_cut_across_drop_the_cut_half() -> void:
	for row: Array in [["mirror_double",1,0.7],["root_lurker",1,0.5]]:
		var a := await _open(row[0])
		await _cut(a,row[1],row[2])
		a.director.yard.queue_free()
		await get_tree().physics_frame


func test_the_lecturer_not_his_board_is_the_base() -> void:
	var a := await _open("forgotten_lecturer")
	var whole := {}
	for k: Vector3i in a.visual.cells:
		whole[a._section(k)] = int(whole.get(a._section(k),0))+1
	await _cut(a,1,0.62)
	for id: String in ["mantle","slate"]:
		t.check(a.part_left(id)*3 > int(whole[id]),"%s: most of it is still there (%d of %d)" % [id,a.part_left(id),whole[id]])
	a.director.yard.queue_free()


func test_a_blow_breaks_out_little_and_still_wears_it_down() -> void:
	for id: String in ["ink_whale","moth_mother","alchemy_toad"]:
		var a := await _open(id)
		if a == null:
			continue
		var whole: int = a.visual.cell_count()
		a.pending_hit = {}
		# On the skin, where a spell meets it; found as quickly as surely.
		var off := 0
		var spots := []
		for n in 6:
			var from := a.pos()+Vector3(sin(n*1.1),0.25*sin(n*2.3),cos(n*1.1))*4.0
			var least := INF
			var frames := a._frames()
			for k: Vector3i in a.visual.cells:
				least = minf(least,a.cell_world(k,frames).distance_to(from))
			var skin := a.cell_world(a._nearest(from))
			off += int(skin.distance_to(from) > least+0.002)
			spots.append(skin+(from-skin).normalized()*0.08)
		t.check(off == 0,"%s: the nearest of it is found (%d wrong)" % [id,off])
		var t0 := Time.get_ticks_usec()
		var took := a.chip(spots[0],a.pos()-spots[0],12.0,"earth")
		var worn := a.lost_fraction()*whole
		var worth := a.last_wear
		var crater := a.last_cells.size()
		var ms := [(Time.get_ticks_usec()-t0)/1000.0]
		for n in range(1,6):
			t0 = Time.get_ticks_usec()
			a.chip(spots[n],a.pos()-spots[n],12.0,"earth")
			ms.append((Time.get_ticks_usec()-t0)/1000.0)
		print("BLOW ",id," of ",whole," took ",took," worth ",worth," ms ",ms)
		t.check(took > 0 and took < whole*0.03,"%s: one ordinary blow takes little of it (%d of %d)" % [id,took,whole])
		t.check(worth > crater*2.2 and worn > crater*2.2,"%s: but wears it as much as before (%.0f)" % [id,worn])
		a.director.yard.queue_free()
		await get_tree().physics_frame

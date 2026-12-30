extends Node
## The props that a blow can break (Breakable), on Wrecksmith's maps and on Ordan's courtyard cover (ac_column, ac_low_wall): a light tap does nothing and a hard blow does harm by its square; a weapon pressed on one is one touch, not a hundred; a swung war hammer breaks a stone
## where a dagger does not; what breaks is the footprint the bots go round and the shape a man runs into, both gone with it; its pieces (made beforehand, tools/gen_map_art.py) are named for what holds up what, and what nothing
## holds up falls; the pieces lie on their own layer, which meets the sand and each other and no man and no weapon, and they are not more than a number.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _match(map: String, extra := {}) -> Match:
	seed(5)
	var m := Match.new()
	add_child(m)
	var o := {"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 5, "decrees": [], "hazards": [], "arena": map, "loadout": {"main": "gladius", "off": ""}}
	o.merge(extra, true)
	m.setup(o)
	return m

func _first(model: String) -> Breakable:
	for b in Breakable.all:
		if b.model == model and not b.broken:
			return b
	return null

func test_each_map_has_its_breakable_props_and_the_bots_are_told_of_each() -> void:
	for spec in [["temple", 25], ["hippodrome", 16]]:
		var m := _match(spec[0])
		await _steps(4)
		var obs: Array = ArenaMap.obstacles_of(m.arena)
		t.check(Breakable.all.size() == int(spec[1]), "%s: %d props can be broken (%d)" % [spec[0], int(spec[1]), Breakable.all.size()])
		var told := 0
		for b in Breakable.all:
			if obs.has(b.foot):
				told += 1
		t.check(told == Breakable.all.size(), "%s: and every one has its footprint in what the bots are told (%d)" % [spec[0], told])
		m.queue_free()
		await _steps(4)
	t.check(Breakable.all.is_empty(), "none is left when the maps are gone (%d)" % Breakable.all.size())

## The pieces of every model: named for their litres, whether they stand on the ground and which pieces they touch; the touching is mutual, and everything that stands on nothing is held by something that does.
## Ordan's cover (tools/gen_ordan_art.py, scripts/ordan/courtyard.gd), with no Match: a floor and the props on it.
const AC_MODELS := [["ac_column", "marble"], ["ac_low_wall", "stone"]]

func _ac_court(n_columns := 1) -> Node3D:
	var h := Node3D.new()
	add_child(h)
	var fl := StaticBody3D.new()
	fl.collision_layer = VoxelPart.LAYER_WORLD
	fl.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(60, 1, 60)
	cs.shape = bs
	fl.add_child(cs)
	h.add_child(fl)
	fl.position = Vector3(0, -0.5, 0)
	for i in n_columns:
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.32
		cyl.height = 4.5
		Breakable.make(h, "ac_column", "marble", Vector3((i % 4) * 3.0 - 4.5, 0, (i / 4) * 3.0 - 4.5), 0.0, cyl, Vector3(0, 2.25, 0), [], {}, false, 1.5)
	var box := BoxShape3D.new()
	box.size = Vector3(3.1, 0.92, 0.6)
	Breakable.make(h, "ac_low_wall", "stone", Vector3(0, 0, 9.0), PI / 2.0, box, Vector3(0, 0.46, 0), [], {}, false, 1.0)
	return h

func test_the_pieces_of_every_prop_are_one_whole_that_stands_on_the_ground() -> void:
	for spec in AC_MODELS:
		var model: String = spec[0]
		var tpl := VoxelArt.make(model + "_chunks")
		t.check(tpl != null, "%s: its pieces are made" % model)
		if tpl == null:
			continue
		var names := []
		for ch in tpl.get_children():
			if ch is MeshInstance3D:
				names.append(String(ch.name))
		names.sort()
		tpl.free()
		var re := RegEx.new()
		re.compile("^c\\d+_l\\d+_g[01]_n(x|\\d+(-\\d+)*)$")
		var bad := 0
		var ground := 0
		var nb := []
		for nm in names:
			if re.search(nm) == null:
				bad += 1
			var parts: PackedStringArray = nm.split("_")
			if parts[2] == "g1":
				ground += 1
			var list := []
			if parts[3] != "nx":
				for q in parts[3].substr(1).split("-"):
					list.append(int(q))
			nb.append(list)
		var asym := 0
		for i in nb.size():
			for j in nb[i]:
				if j >= nb.size() or not (nb[j] as Array).has(i):
					asym += 1
		t.check(names.size() >= 8 and bad == 0 and ground >= 1 and asym == 0, "%s: %d pieces, %d badly named, %d on the ground, %d one-way touches" % [model, names.size(), bad, ground, asym])
		# Held: from the pieces on the ground, through touching pieces, every piece is reached.
		var held := {}
		var queue := []
		for i in nb.size():
			if names[i].contains("_g1_"):
				held[i] = true
				queue.append(i)
		while not queue.is_empty():
			var i: int = queue.pop_back()
			for j in nb[i]:
				if not held.has(j):
					held[j] = true
					queue.append(j)
		t.check(held.size() == nb.size(), "%s: every piece is held up by the ground through the others (%d of %d)" % [model, held.size(), nb.size()])
	await _steps(1)

func test_a_light_tap_does_nothing_a_blow_does_harm_by_its_square() -> void:
	var m := _match("temple")
	await _steps(4)
	var prop := _first("stele")
	var at := prop.global_position + Vector3(0, 1.0, 0)
	var dir := Vector3(0, 0, 1)
	var hp0 := prop.hp
	t.check(not prop.struck(at, 5.0, dir) and is_equal_approx(prop.hp, hp0), "a tap of 5 N s does nothing")
	t.check(prop.struck(at, 10.0, dir) and is_equal_approx(hp0 - prop.hp, 10.0 * 10.0 * Breakable.DAMAGE_K), "a blow of 10 takes %.1f" % (hp0 - prop.hp))
	var hp1 := prop.hp
	prop.struck(at, 20.0, dir)
	t.check(is_equal_approx(hp1 - prop.hp, 20.0 * 20.0 * Breakable.DAMAGE_K), "and one of 20 takes four times as much (%.1f)" % (hp1 - prop.hp))
	m.queue_free()
	await _steps(4)

func test_a_hard_blow_breaks_it_and_the_shape_and_the_footprint_go() -> void:
	var m := _match("temple")
	await _steps(4)
	var prop := _first("stele")
	var obs: Array = ArenaMap.obstacles_of(m.arena)
	var n_obs := obs.size()
	var n_props := Breakable.all.size()
	var where := prop.global_position
	var space: PhysicsDirectSpaceState3D = m.me.f.torso.get_world_3d().direct_space_state
	var before := space.intersect_ray(PhysicsRayQueryParameters3D.create(where + Vector3(0, 6.0, 0), where + Vector3(0, -1.0, 0), VoxelPart.LAYER_WORLD))
	t.check(not before.is_empty() and before.position.y > 1.5, "it stands there: a ray down meets its top (%.2f m)" % (before.position.y if not before.is_empty() else -1.0))
	var broke := {"n": 0}
	prop.broke.connect(func(_p): broke.n += 1)
	prop.struck(where + Vector3(0, 1.0, 0), 120.0, Vector3(0, 0, 1))
	await _steps(3)
	t.check(broke.n == 1 and not is_instance_valid(prop), "a blow of 120 breaks it, once")
	t.check(obs.size() == n_obs - 1 and Breakable.all.size() == n_props - 1, "its footprint is gone from what the bots are told, and it from the props")
	var after := space.intersect_ray(PhysicsRayQueryParameters3D.create(where + Vector3(0, 6.0, 0), where + Vector3(0, -1.0, 0), VoxelPart.LAYER_WORLD))
	t.check(not after.is_empty() and after.position.y < 0.1, "and where it stood a ray goes down to the floor (%.2f m)" % (after.position.y if not after.is_empty() else -9.0))
	m.queue_free()
	await _steps(4)

## A weapon that stays on it presses every step: that is one touch. A second touch, after it has been lifted, is another.
func test_pressing_on_it_is_one_touch_not_a_hundred_blows() -> void:
	var m := _match("temple")
	await _steps(4)
	var prop := _first("stele")
	var at := prop.global_position + Vector3(0, 1.0, 0)
	var hp0 := prop.hp
	for i in 100:
		prop.note(at, 10.0, Vector3(0, 0, 1))
		await get_tree().physics_frame
	var one := hp0 - prop.hp
	t.check(is_equal_approx(one, 10.0 * 10.0 * Breakable.DAMAGE_K), "a hundred steps of pressing with 10 took what one blow of 10 does (%.1f)" % one)
	await _steps(12)
	prop.note(at, 10.0, Vector3(0, 0, 1))
	await _steps(3)
	t.check(is_equal_approx(hp0 - prop.hp, 2.0 * 10.0 * 10.0 * Breakable.DAMAGE_K), "and a touch after it has been lifted is a second blow (%.1f)" % (hp0 - prop.hp))
	prop.note(at, 30.0, Vector3(0, 0, 1))
	await _steps(3)
	var harder := hp0 - prop.hp - 2.0 * 10.0 * 10.0 * Breakable.DAMAGE_K
	t.check(harder > 0.0 and harder < 30.0 * 30.0 * Breakable.DAMAGE_K + 0.01, "a harder blow in the same touch counts for what it adds to the hardest before it (%.1f)" % harder)
	m.queue_free()
	await _steps(4)

## The real control: the man swings the weapon down on a stone in front of him.
func _swing_at_stone(key: String) -> Dictionary:
	var m := _match("temple", {"loadout": {"main": key, "off": ""}})
	await _steps(4)
	var f: Fighter = m.me.f
	var at := f.torso.global_position * Vector3(1, 0, 1) + Vector3(0, 0, 1.25)
	var obs := []
	ArenaMap._rect(obs, at, 0.45, 0.25)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.9, 1.9, 0.5)
	var prop := Breakable.make(m, "stele", "stone", at, 0.0, shape, Vector3(0, 0.95, 0), obs, obs[0], false)
	var res := {"blows": 0, "J": 0.0, "broken": false, "hp": prop.hp_max, "hp_max": prop.hp_max, "dull": 0.0, "lost": 0}
	var wpn = f.weapons.R
	var n0: int = wpn.alive_count() if wpn != null else 0
	prop.hit.connect(func(p, _a, J, _d):
		res.blows += 1
		res.J = maxf(res.J, J)
		res.hp = p.hp)
	prop.broke.connect(func(_p): res.broken = true)
	var st := {"y": 0.15, "power": false}
	m.me.drive = func(_e): return {"main": {"x": 0.1, "y": st.y}, "power": st.power, "look": {"yaw": 0.0, "pitch": -0.2}}
	await _steps(90)
	for rep in 3:
		if res.broken:
			break
		for i in 60:
			st.y = lerpf(0.15, 1.4, minf(1.0, i / 40.0))
			st.power = false
			await get_tree().physics_frame
		for i in 90:
			st.y = lerpf(1.4, -1.6, minf(1.0, i / 40.0))
			st.power = true
			await get_tree().physics_frame
	if wpn != null and is_instance_valid(wpn):
		res.dull = float(wpn.dull)
		res.lost = n0 - int(wpn.alive_count())
	m.queue_free()
	await _steps(4)
	return res

func test_a_swung_war_hammer_breaks_a_stone_and_a_dagger_does_not() -> void:
	var hammer := await _swing_at_stone("warhammer")
	t.check(hammer.blows >= 1 and hammer.J > 25.0, "a war hammer's swing is a blow of %.0f N s (%d blows in three swings)" % [hammer.J, hammer.blows])
	t.check(hammer.broken or hammer.hp < hammer.hp_max * 0.4, "and three of them break the stone or all but (%.0f of %.0f left)" % [hammer.hp, hammer.hp_max])
	var dagger := await _swing_at_stone("dagger")
	t.check(dagger.hp == dagger.hp_max and not dagger.broken, "a dagger's swings leave it whole (%.0f of %.0f)" % [dagger.hp, dagger.hp_max])
	var sword := await _swing_at_stone("gladius")
	t.check(sword.blows >= 1 and sword.hp < sword.hp_max and not sword.broken, "a sword chips it, no more in three swings (%.0f of %.0f left, %d blows)" % [sword.hp, sword.hp_max, sword.blows])
	t.check(float(sword.dull) > 0.0 or int(sword.lost) > 0, "and the stone takes the edge off the sword, or a chip of it (dulled %.3f, %d voxels off: user, striking a map's things harms the weapon)" % [float(sword.dull), int(sword.lost)])

## The pieces, made as they would be in a drawing match (the renderer of this run draws nothing, so the pieces have no volume of their own, but they are named, and they are bodies).
func test_what_nothing_holds_up_falls_and_the_pieces_lie_where_they_are_let() -> void:
	var h := _ac_court()
	await _steps(4)
	var prop := _first("ac_column")
	prop._assemble()
	t.check(prop._assembled and prop._chunks.size() >= 12, "the column is a set of %d pieces" % prop._chunks.size())
	var at := prop.global_position + Vector3(0, 1.0, 0)
	var steps := 0
	var unheld_ever := 0
	# Knock the grounded pieces out one at a time: after each, whatever is left is held by the ground, and the pieces that came off lie on their own layer.
	while prop._alive_count() > 0 and steps < 60:
		var pick := -1
		for i in prop._chunks.size():
			if prop._chunks[i].alive and prop._chunks[i].ground:
				pick = i
				break
		if pick < 0:
			break
		prop._release(pick, at, Vector3(0, 0, 1), 20.0, 0.5)
		prop._let_fall(at, Vector3(0, 0, 1), 20.0)
		var held := {}
		var queue := []
		for i in prop._chunks.size():
			if prop._chunks[i].alive and prop._chunks[i].ground:
				held[i] = true
				queue.append(i)
		while not queue.is_empty():
			var i: int = queue.pop_back()
			for j in prop._chunks[i].nb:
				if j < prop._chunks.size() and prop._chunks[j].alive and not held.has(j):
					held[j] = true
					queue.append(j)
		if held.size() != prop._alive_count():
			unheld_ever += 1
		steps += 1
	t.check(unheld_ever == 0 and prop._alive_count() == 0, "after each piece knocked out, every piece left is held up by the ground; the last goes (%d times one was not)" % unheld_ever)
	var wrong := 0
	for p in Breakable.pieces:
		var solid := VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE
		if p.collision_layer != Breakable.LAYER_RUBBLE or (p.collision_mask & solid) != solid or (p.collision_mask & VoxelPart.LAYER_DEBRIS) != 0:
			wrong += 1
	t.check(Breakable.pieces.size() >= 12 and wrong == 0, "%d pieces lie about, each solid to a man, a blade and the dead (user: not see-through), not to the small debris (%d are not)" % [Breakable.pieces.size(), wrong])
	t.check((Breakable.LAYER_RUBBLE & (VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_DEBRIS | VoxelPart.LAYER_CORPSE)) == 0, "(the layer is no other's)")
	h.queue_free()
	await _steps(4)

func test_the_pieces_are_not_more_than_the_cap_and_come_to_rest() -> void:
	# Sixteen columns of 16 pieces and a wall of 13: more pieces than the cap, so the oldest must go.
	var h := _ac_court(16)
	await _steps(4)
	for b in Breakable.all.duplicate():
		if is_instance_valid(b):
			b._assemble()
			# (Piece by piece: a break of its own welds them into a few bodies, far under the cap. test_smash has that.)
			for i in b._chunks.size():
				b._release(i, b.global_position + Vector3(0, 1.0, 0), Vector3(1, 0, 0), 150.0, 1.0)
			b._gone()
	await _steps(2)
	t.check(Breakable.pieces.size() == Breakable.CAP, "%d pieces after 269 were let go: the oldest went past the cap of %d" % [Breakable.pieces.size(), Breakable.CAP])
	await _steps(120 * 9)
	var still := 0
	for p in Breakable.pieces:
		if is_instance_valid(p) and p.freeze:
			still += 1
	t.check(float(still) >= 0.97 * float(Breakable.pieces.size()), "after nine seconds %d of %d have come to rest, fixed where they lie (and cost nothing more)" % [still, Breakable.pieces.size()])
	var low := 0
	for p in Breakable.pieces:
		if is_instance_valid(p) and p.global_position.y < -1.0:
			low += 1
	t.check(low == 0, "none fell through the floor (%d)" % low)
	h.queue_free()
	await _steps(4)

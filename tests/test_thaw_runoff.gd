extends "res://tests/pair_wave_kit.gd"
const BATCH := ["thaw_runoff"]
const ClothKit := preload("res://tests/cloth_kit.gd")


func test_carrier_paints_the_needle_at_flight_speed_and_after_cooling() -> void:
	var state := {"hot":true, "bare":false}
	var paint := preload("res://scripts/duel/pairs/thaw_runoff_art.gd").needle.bind(1.0,state)
	var hot: Array = paint.call(0.05,19.0)
	state.hot = false
	state.bare = true
	var bare: Array = paint.call(0.1,17.0)
	t.check(not bare.is_empty() and hot.size() > bare.size(),"the three-faced point gives way to a smaller core")


func test_every_thaw_runoff_form_on_a_wizard() -> void:
	await forms_on_a_man(BATCH)


func test_every_thaw_runoff_form_on_a_creature() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_uses_thaw_runoff_too() -> void:
	await from_the_other_seat(BATCH)


func test_ward_keeps_the_target_dry() -> void:
	var m := await plain({"book":wide()})
	await lane(m,6.0)
	var ci := m.court.caster
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,20)
	var c := await rival_casts(m,BOOK.thaw_runoff)
	if t.check(c != null,"a paid Thaw from the other seat"):
		var told: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(told.has("ward") and not told.has("paid_off") and not told.has("puddle"),"the pane stops the missile and the water")
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


func test_thaw_runoff_bolt_takes_matter_off_a_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK.thaw_runoff)
	if t.check(c != null,"a paid Thaw"):
		var told: Dictionary = c.told
		t.check(await until(HZ*2,func(): return told.has("draining")),"material reaches the toad")
		t.check(await until(HZ*2,func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells),"real creature damage through the director")
	await shut(d)


func _chill(f: Fighter,p: VoxelPart) -> void:
	var h := ClothKit.ev("stab","ice",p.global_position,Vector3.RIGHT,1.0)
	h.heat = -1.0
	SpellHits.element_side(h,f,p,h.point)
	t.check(p.frozen_until > VoxelPart.clock(),"the ordinary ice fixture actually freezes the part")


func test_a_high_puncture_has_travel_time_and_leaves_the_head_dry() -> void:
	var m := await plain()
	await lane(m,5.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.thaw_runoff,"bolt",f.torso.global_position)
	if t.check(c != null and c.thrown.size() == 1,"ice then fire in flight"):
		var told: Dictionary = c.told
		var foot: VoxelPart = RuneTrap.shins_of(f)[0]
		t.check(c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after,"paid drawing")
		_chill(f,foot)
		_chill(f,f.head)
		if t.check(await until(HZ,func(): return told.has("draining")),"the point entered"):
			t.check(told.has("stabbed") and told.has("scalded"),"one hot stab")
			t.check(float(Matter.current.read(foot).wet) < 0.01,"boots are dry on contact")
			if t.check(await until(HZ,func(): return told.has("puddle")),"the runoff reached the feet"):
				t.check(float(Matter.current.read(foot).wet) > 0.4 and foot.frozen_until <= VoxelPart.clock(),"a lower joint thaws")
				t.check(float(Matter.current.read(f.head).wet) < 0.01 and f.head.frozen_until > VoxelPart.clock(),"nothing ran up to the head")
				t.check(not Fire.is_burning(f) and pairs_of(m).soaked(told.puddle),"shared puddle without fire")
				var art := []
				c.paint(art)
				t.check(art.size() > 28,"a dark streak with visible drops")
	await Kit.close(self,m)


func test_a_low_spike_leaves_the_chest_and_arms_frozen() -> void:
	var m := await plain()
	await lane(m,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)
	f.teleport(at+Vector3(0,0,-4.4),true)
	var c := await cast_pair(m,BOOK.thaw_runoff,"rune",at)
	if t.check(c != null,"a paid thigh snare"):
		var told: Dictionary = c.told
		await Kit.steps(self,HZ)
		f.teleport(at,true)
		var lower: VoxelPart = RuneTrap.shins_of(f)[0]
		_chill(f,lower)
		_chill(f,f.torso)
		if t.check(await until(HZ,func(): return told.has("puddle")),"the rune actually discharged"):
			t.check(String(told.stabbed).begins_with("thigh"),"a thigh stab")
			t.check(float(Matter.current.read(lower).wet) > 0.4 and lower.frozen_until <= VoxelPart.clock(),"runoff reaches the boot")
			t.check(float(Matter.current.read(f.torso).wet) < 0.01 and f.torso.frozen_until > VoxelPart.clock(),"the chest stays frozen")
			t.check(float(Matter.current.read(f.head).wet) < 0.01,"no broad splash")
	await Kit.close(self,m)


func test_fire_removes_the_point_while_water_only_cools_the_tip() -> void:
	for school: String in ["fire","water"]:
		var m := await plain()
		await lane(m,6.5)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK.thaw_runoff,"bolt",f.torso.global_position)
		if t.check(c != null and c.thrown.size() == 1,"a real shard"):
			var p: SolidPieces.Piece = c.thrown.front()
			var told: Dictionary = c.told
			pairs_of(m).touch(school,"blunt",p.pos)
			t.check(told.has("melted" if school == "fire" else "cooled"),"an actual counter in flight")
			if t.check(await until(HZ*2,func(): return told.has("puddle")),"water still reaches the floor"):
				t.eq(told.has("stabbed"),school == "water","only a cooled shard can still puncture")
				t.eq(told.has("paid_off"),school == "water","the melted splash does not push or injure")
				t.check(not told.has("scalded") and not Fire.is_burning(f),"neither counter permits a scald")
				t.check(float(Matter.current.read(RuneTrap.shins_of(f)[0]).wet) > 0.4,"a wet boot remains")
		await Kit.close(self,m)


func test_the_low_spillways_leave_real_firing_lanes() -> void:
	var m := await plain()
	await lane(m,7.0)
	var target := foot_of(m.wizard(1).f) - Vector3.RIGHT * 2.0
	var c := await cast_pair(m,BOOK.thaw_runoff,"wall",target)
	if t.check(c != null,"a paid wall of melting teeth"):
		await Kit.steps(self,HZ / 2)
		var low := 0
		var high := 0
		var normal: Vector3 = c.flat_aim()
		var space := m.court.get_world_3d().direct_space_state
		for s: Dictionary in c.panes:
			if not t.check(is_instance_valid(s.body),"the test wall has clear ground"):
				continue
			var eye: Vector3 = s.at + UP * 1.27
			var ray := PhysicsRayQueryParameters3D.create(eye-normal*0.46,eye+normal*0.46,VoxelPart.LAYER_WORLD)
			var contact := space.intersect_ray(ray)
			if float(s.h) < 1.27:
				t.check(contact.is_empty(),"a chest shot clears the outlet")
				low += 1
			else:
				t.eq(contact.get("collider"),s.body,"a tooth stops the same shot")
				high += 1
			var ankle := eye - UP
			var leg_ray := PhysicsRayQueryParameters3D.create(ankle-normal*0.46,ankle+normal*0.46,VoxelPart.LAYER_WORLD)
			t.eq(space.intersect_ray(leg_ray).get("collider"),s.body,"no gap at the feet")
		t.check(low > 0 and high > 0,"both ice heights were present")
	await Kit.close(self,m)

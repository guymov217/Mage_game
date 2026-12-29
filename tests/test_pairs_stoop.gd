extends "res://tests/dark_floor_kit.gd"
const ID := "stoop"
const ORDER := "beasts+air"
var _ground_wall := false


func cast_at(d: CreatureDirector, a: Creature, symbols: Array, form := "bolt") -> Node:
	_ground_wall = form=="wall" and symbols==BOOK[ID]
	if _ground_wall:
		# Start the stroke later so the row can meet the toad after its hop.
		await Kit.steps(self,44)
	var c := await super(d,a,symbols,form)
	_ground_wall = false
	if is_instance_valid(c) and form=="wall" and symbols==BOOK[ID]:
		t.check(c.row_at.is_finite() and not c.birds.is_empty(),"the wall climbs from an actual marked lane")
		print("STOOP_ROW mark=",c.row_at," body=",a.pos()," axis=",c.row_dir)
	return c


func look(d: CreatureDirector,at: Vector3) -> void:
	if _ground_wall:
		# Mark the open floor beside the beast, clear of its front skin.
		# This leaves its overhead path inside the row while it moves.
		var side := (at-d.player()).slide(UP).normalized().cross(UP)
		at = at.slide(UP)+side*1.24
	super(d,at)


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has("beak") and notes.beak.fighter==a and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	await aperture_bot(ORDER)


func _shelter(m: DuelMatch,at: Vector3,dimensions: Vector3) -> StaticBody3D:
	var barrier := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = dimensions
	shape.shape = slab
	barrier.add_child(shape)
	barrier.collision_layer = VoxelPart.LAYER_WORLD
	m.court.add_child(barrier)
	barrier.global_position = at
	return barrier


func test_a_low_wall_does_not_intercept_a_high_crane() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.74,5.0)
	var f := m.wizard(1).f
	var middle := foot_of(m.wizard(0).f).lerp(foot_of(f),0.5)
	_shelter(m,middle+UP*0.91,Vector3(0.28,1.82,3.1))
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(c.birds.size()==1,"physical crane at release"):
			var bird: Node3D = c.birds[0]
			if t.check(await until(HZ,func():return is_instance_valid(bird) and bird.global_position.x>middle.x),"physically crossed the cover"):
				t.check(bird.global_position.y>2.18 and bird.has_meta(&"raised_by"),"hull and height over wall")
			if t.check(await until(HZ,func():return notes.has("downwind")),"hit after crossing"):
				t.check(notes.beak==f.head and notes.downwind.y<0.0 and notes.downwind.x>0.0,"head strike with downward and outward shove")
	await Kit.close(self,m)


func test_real_cover_over_the_head_stops_a_dive() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.25,5.0)
	var f := m.wizard(1).f
	var blows := gravity_hits(m,f,ORDER)
	_shelter(m,foot_of(f)+UP*2.54,Vector3(2.83,0.19,2.7))
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,ceili((Tuning.f("combo.beasts.bite_time")+0.13)*HZ))
		t.check(notes.has("aloft") and notes.has("roof") and not notes.has("pressure") and blows.is_empty(),"no roof penetration")
		t.check(not is_instance_valid(c) or c.birds.is_empty(),"the Bolt times out")
	await Kit.close(self,m)


func test_sidestep_consumes_an_attempt_then_the_crane_climbs_again() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.3,5.0)
	var f := m.wizard(1).f
	var blows := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("committed")),"first descent telegraphed"):
			var old: Vector3 = notes.committed
			# Sidestep into open sky. Keep the stance with the body so
			# stale floor anchors cannot drag it back across the pillar.
			var step := Vector3.BACK*2.09
			f.teleport(foot_of(f)+step,true)
			for pose: Variant in f.feet.values():
				if pose!=null:
					for key: String in ["anchor","from","land"]:
						pose[key] += step
			var head := f.head.global_position
			t.check(c.birds[0].clear(head,head+UP*2.0),"the sidestep leaves the head exposed")
			if t.check(await until(HZ,func():return notes.has("missed")),"step out of the fixed dive"):
				t.check(notes.missed==old and blows.is_empty(),"no remote hit on the moved target")
				t.check(await until(2*HZ,func():return not blows.is_empty()),"second dive reaches the exposed head")
				print("STOOP_STEP initial=",old," last=",notes.committed," dives=",notes.dives," events=",notes.keys())
				t.check(notes.dives==2 and notes.dives<=Tuning.i("combo.swoop.dives") and blows.size()==1,"one hit after a real miss")
	await Kit.close(self,m)


func test_a_paid_crane_disperses_live_steam_at_contact() -> void:
	var m := await duel()
	await lane(m,7.52,5.0)
	var f := m.wizard(1).f
	var mist := await cast_pair(m,BOOK.steam_cloud,"wall",foot_of(f)+Vector3.LEFT*0.91)
	if t.check(is_instance_valid(mist) and mist.spec.form=="wall" and mist.spec.subject=="fire" and mist.spec.payload=="water" and mist.ev.mana_after<mist.ev.mana_before,"real paid vents"):
		var steam_notes: Dictionary = mist.told
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(HZ*2,func():return notes.has("gust")),"wingbeat reaches the foe")
			t.check(steam_notes.has("scattered") and notes.get("pressure",-1)==f.get_instance_id(),"actual live parcels were moved at the paid impact")
	await Kit.close(self,m)

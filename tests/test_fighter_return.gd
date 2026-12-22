extends Node
## A physics contact is sampled before a seat returns. The old bodies
## remain valid until the end of this step, although their transforms do not.
const Kit := preload("res://tests/duel_c_kit.gd")
const DT := 1.0 / 120.0
var t


func test_burst_drops_a_pending_piece_of_retired_cover() -> void:
	var live := Breakable.new()
	add_child(live)
	var pending := {"breakable":live}
	t.check(BurstFx._live_prop(live), "live cover remains in the cone")
	t.check(not SolidLink.is_global(null, &"Breakable") and not SolidLink.is_global(7, &"Breakable"), "only props")
	live.queue_free()
	t.check(not BurstFx._live_prop(live), "queued debris is no longer solid")
	await get_tree().process_frame
	t.check(not is_instance_valid(pending.breakable), "fixture has genuinely left")
	t.check(not SolidLink.is_global(pending.breakable, &"Breakable"), "no type check on a stale reference")
	t.check(not BurstFx._live_prop(pending.breakable), "no hit or sound for stale cover")


func test_return_between_contact_sample_and_wand_pull() -> void:
	var m := Kit.start(self, {"arena":"greenhouse", "mode":"net", "party":true,
		"open_arena":true, "players":7, "dedicated":true, "probe":true, "seed":804024})
	m._fight()
	await Kit.steps(self,24)
	var f := m.wizard(0).f
	var wand: Weapon = f.weapons.R
	var live := m.wizard(1).f.torso
	var old := m.wizard(6)
	var body := old.f.torso
	var head := old.f.head
	var arm: VoxelPart = old.f.arm.R.fore
	var old_wand: Weapon = old.f.weapons.R
	var grip := f.hand_world("R")
	# Supply only the contact cache. Let the real controller build the
	# temporary collision exceptions and the partial hold on a third part.
	f._touch_frame = Engine.get_physics_frames()
	f._touch_w[wand] = [body,head]
	f.hand_lead.R = grip + (grip-body.global_position).normalized()*0.4
	f._free_wedged("R",wand,Fighter.WEDGE_T)
	if not t.check(f.unwedge.size()==2 and wand.get_collision_exceptions().has(body),
			"two live parts get real temporary exceptions"):
		await Kit.close(self,m)
		return
	f._touch_w[wand] = [arm]
	f._free_wedged("R",wand,DT)
	t.check(f.wedge_t.R.has(arm) and f.unwedge.size()==2,"partly held arm and two live timers")
	# One timer just became due, another has time left. An earlier weapon
	# can also be the detached endpoint of a scheduled clearance check.
	f.unwedge[0][2] = f.time
	old_wand.add_collision_exception_with(live)
	f.unwedge.append([old_wand,live,f.time,f.time+1.5])
	var retiring := VoxelPart.new()
	retiring.fighter = live.fighter
	m.court.add_child(retiring)
	retiring.global_position = live.global_position
	retiring.queue_free()
	var gone := VoxelPart.new()
	f._touch_w[wand] = [body,head,arm,retiring,gone,live,f.torso]
	gone.free()
	m.court.rules._out(old,"ring_out")
	m.respawn(6,m.court.spawns[6].position,0.0)
	t.check(is_instance_valid(body) and not body.is_inside_tree() and not old_wand.is_inside_tree(),
		"detached endpoints still await deletion")
	t.check(m.wizard(6).f.torso!=body and m.life[6]==1,"the seat now has a different body")
	f.hand_lead.R = grip + (grip-live.global_position).normalized()*0.4
	f._free_wedged("R",wand,DT)
	t.check(f.wedge_t.R.size()==1 and is_equal_approx(float(f.wedge_t.R.get(live,0.0)),DT),
		"only the other live opponent accrues hold time")
	t.check(f.unwedge.is_empty() and not wand.get_collision_exceptions().has(body)
		and not wand.get_collision_exceptions().has(head),"both old exceptions cleared even before expiry")
	# A valid contact in the same cache must still progress normally.
	f._free_wedged("R",wand,Fighter.WEDGE_T)
	t.check(f.unwedge.size()==1 and f.unwedge[0][1]==live and wand.get_collision_exceptions().has(live),
		"the remaining live opponent still releases the wand")
	f._touch_w[wand] = []
	f.time += 1.6
	f._free_wedged("R",wand,DT)
	t.check(f.unwedge.is_empty() and not wand.get_collision_exceptions().has(live),
		"ordinary collision restored after the hard limit")
	await Kit.close(self,m)

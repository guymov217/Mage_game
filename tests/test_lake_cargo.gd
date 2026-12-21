extends "res://tests/duel_a_kit.gd"

const Kit = preload("res://tests/duel_c_kit.gd")
const World = preload("res://scripts/duel/duel_world.gd")


func test_lake_supplies_stop_shots_burn_and_break_for_every_guest() -> void:
	var opts := {"mode": "net", "party": true, "players": 4, "arena": "lake", "dedicated": true}
	var m := Kit.start(self, opts)
	var world := World.new()
	world.bind(m, true)
	await Kit.steps(self, 4)
	var layout := DuelMatch.Arenas.layout(m.court)
	var freight: Array = m.court.cargo
	t.eq(freight.size(), 12, "one set of provisions per start")
	var seen := {}
	for prop: Breakable in freight:
		var p := prop.global_position
		var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p, VoxelPart.LAYER_WORLD)
		var hit := m.court.get_world_3d().direct_space_state.intersect_ray(ray)
		t.check(hit.get("collider") == prop and prop.solid_rubble, "individual collision and rubble")
		seen[prop.model] = true
	t.eq(seen.keys(), ["hub_crate", "hub_barrel", "hub_brazier"], "three silhouettes")
	var cask: Breakable = freight[1]
	var coal: Breakable = freight[2]
	m.court.matter.contact_prop(cask, cask.position + Vector3.UP * 0.5, "fire")
	m.court.matter.contact_prop(coal, coal.position + Vector3.UP * 0.5, "fire")
	t.check(m.court.matter.prop_state(cask).burning and not m.court.matter.prop_state(coal).burning, "only wooden fuel ignites")
	m.court.matter.contact_prop(cask, cask.position + Vector3.UP * 0.5, "water")
	t.check(not m.court.matter.prop_state(cask).burning, "water douses cargo")
	for prop: Breakable in [freight[0], cask, coal]:
		prop.struck(prop.global_position + Vector3.UP * 0.5, 2400, Vector3.DOWN)
		t.check(prop.broken, "can smash " + prop.model)
	var batch := world.drain()
	await Kit.close(self, m)
	opts.erase("dedicated")
	opts.replica = true
	opts.local_slot = 3
	var guest := Kit.start(self, opts)
	world.bind(guest, false)
	t.eq(DuelMatch.Arenas.layout(guest.court), layout, "replica has identical positions")
	t.check(world.apply(batch), "fire and destruction replicate")
	for i in 3:
		t.check(guest.court.cargo[i].broken, "guest loses matching cover")
	await Kit.close(self, guest)

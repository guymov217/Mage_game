extends "res://tests/duel_a_kit.gd"

const Arenas = preload("res://scripts/duel/duel_arenas.gd")
const Kit = preload("res://tests/duel_c_kit.gd")
const Queue = preload("res://scripts/duel/league/match_queue.gd")


func test_pool_and_private_arguments() -> void:
	t.eq(Arenas.from_args([]), "courtyard", "private default")
	t.eq(Arenas.from_args(["--duel-party"]), "lake", "party default")
	t.eq(Arenas.from_args(["--duel-party", "--duel-map", "library"]), "library", "explicit choice")
	t.eq(Arenas.from_args(["--duel-map", "res://maps"]), "", "never accept remote resource names")
	t.eq(Arenas.from_args(["--duel-map"]), "", "missing value")
	t.check(Arenas.valid("lake") and not Arenas.valid("lake", true), "thaw mechanic remains in casual play")
	var m := Kit.start(self, {"mode": "net", "dedicated": true, "arena": "lake", "ranked": true, "party": true})
	t.eq(m.opts.arena, "courtyard", "ranked fallback")
	t.check(not m.opts.party and not m.court.has_node("PartyRules"), "no party pulses")
	await Kit.close(self, m)


func test_social_queue_cannot_touch_the_two_ordinary_queues() -> void:
	var line := Queue.new()
	var rookie := {"games": 0, "rating": 1500.0, "eligible": false}
	var vet := {"games": 20, "rating": 1800.0, "eligible": true}
	t.check(not line.add(6, true, vet, false, true), "mutually exclusive")
	line.add(2, true, vet)
	line.add(3, false, rookie)
	line.add(4, false, vet, false, true)
	t.check(line.take().is_empty(), "three independent pools")
	line.add(5, false, rookie, false, true)
	t.eq(line.take(), [4, 5, false, true], "friends of any experience")
	t.check(line.take().is_empty(), "ordinary entries preserved")


func _floor(c: Courtyard) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(0.5, 1.0, 0.5), Vector3(0.5, -1.0, 0.5), VoxelPart.LAYER_WORLD)
	var hit := c.get_world_3d().direct_space_state.intersect_ray(ray)
	return float(hit.position.y) if hit.has("position") else INF


func test_lake_barrier_repairs_both_directions_and_restores_collision() -> void:
	var m := Kit.start(self, {"mode": "net", "arena": "lake", "replica": true, "local_slot": 1})
	await Kit.steps(self, 3)
	var c := m.court
	var centre := Vector2i(10, 9)
	var layout := Arenas.layout(c)
	t.check(absf(_floor(c)) < 0.01, "ice at the walking plane")
	t.check(Arenas.restore_ice(c, [centre]), "initial snapshot with one open cell")
	await Kit.steps(self, 2)
	t.check(absf(_floor(c) - Tuning.f("lake.bed_y_m")) < 0.01, "open patch exposes real bed")
	t.check(not Arenas.restore_ice(c, [centre, centre]), "duplicate")
	t.check(not Arenas.restore_ice(c, [Vector2i(-1, -1)]), "out of bounds")
	t.check(not Arenas.apply_ice(c, {"cell": centre, "frozen": 1}), "flag must be boolean")
	t.eq(c.get_node("LakeIce").snapshot(), [centre], "malformed data cannot change collision")
	t.check(Arenas.restore_ice(c, [Vector2i(9, 9)]), "missed freeze and thaw during rejoin")
	await Kit.steps(self, 2)
	t.check(absf(_floor(c)) < 0.01, "ice collider restored")
	t.eq(Arenas.layout(c), layout, "state changes preserve the arena identifier")
	t.check(Arenas.apply_ice(c, {"cell": Vector2i(9, 9), "frozen": true}), "reliable refreeze")
	t.eq(c.get_node("LakeIce").snapshot(), [], "fully frozen")
	await Kit.close(self, m)

extends "res://tests/pair_wave_kit.gd"
## The first seven pairs from outside the ordinary book in Wave 2.
const FIRST_SEVEN := ["pulse","grove","hoarfrost","burning_glass","nightglass","icicle","leech"]


func test_wide_book_first_draws() -> void:
	await noisy_bolts(FIRST_SEVEN)


func test_the_walls_are_different_in_silhouette() -> void:
	await distinct_walls(FIRST_SEVEN)


func _carries(who: Creature, field: String) -> bool:
	if not is_instance_valid(who) or not is_instance_valid(Matter.current):
		return false
	for p: VoxelPart in who.parts:
		if is_instance_valid(p) and not p.severed and float(Matter.current.read(p)[field]) > 0.001:
			return true
	return false


func test_pair_contacts_reach_creature_matter() -> void:
	for row: Array in [["pulse", "charge"], ["grove", "wet"]]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var way := (d.player() - a.pos()).slide(UP).normalized()
		d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * 5.0, true)
		await Kit.steps(self, 20)
		t.check(not _carries(a, row[1]), "clean matter before " + row[0])
		var c := await cast_at(d, a, BOOK[row[0]])
		if t.check(is_instance_valid(c), "paid story bolt " + row[0]):
			var id: int = c.trial_id
			t.check(await until(2 * HZ, func(): return is_instance_valid(a) and a.last_spell_id == id and _carries(a, row[1])),
				"%s leaves %s on a live creature part" % row)
		await shut(d)

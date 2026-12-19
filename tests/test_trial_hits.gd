extends Node
## Creature attacks on the wizard land where they touch him (the struck part, at the contact point),
## solid matter lodges or bounces and never vanishes, a stray shot hits the creature in its way,
## and a boss's puzzle part loses surface voxels to a wrong answer without being broken open.
## (CLAUDE.md: every hit takes voxels at the point of impact and knocks back; spell matter is solid.)
var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _room(key: String) -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of(key), true)
	await _steps(3)
	for a: Creature in d.active:
		a.stagger = 60.0   # hold the AI: the test fires the shots
	return d


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	Physique.forced = ""
	await _steps(2)


func _shin(d: CreatureDirector) -> VoxelPart:
	for p: VoxelPart in d.wizard.f.parts:
		if String(p.part_name).begins_with("shin"):
			return p
	return null


func _landed(d: CreatureDirector) -> Array:
	var got: Array = []
	d.yard.hits.landed.connect(func(ev: HitEvent, f: Fighter, part: VoxelPart, _res: Dictionary) -> void:
		if f == d.wizard.f:
			got.append({"ev": ev, "part": part}))
	return got


func test_a_shot_at_the_shin_lands_on_the_shin_and_its_stone_lodges() -> void:
	var d := await _room("root_lurker")
	var a: Creature = d.active[0]
	var shin := _shin(d)
	t.check(shin != null, "the wizard has a shin")
	if shin == null:
		await _close(d)
		return
	var got := _landed(d)
	var aim := shin.global_position
	var front := d.wizard.f.torso.global_basis.z
	var origin := aim + Vector3(front.x, 0.0, front.z).normalized() * 3.0
	d.shoot_from(a, origin, "earth", aim)
	for i in 90:
		await _steps(1)
		if not got.is_empty():
			break
	t.check(not got.is_empty(), "the hostile stone reached the wizard")
	if not got.is_empty():
		var ev: HitEvent = got[0].ev
		var part: VoxelPart = got[0].part
		t.check(part != d.wizard.f.torso, "it struck a limb, not the torso centre (%s)" % part.part_name)
		t.check(String(part.part_name).begins_with("shin") or String(part.part_name).begins_with("foot") or String(part.part_name).begins_with("thigh"),
				"the leg it was aimed at took it (%s)" % part.part_name)
		t.check(ev.point.distance_to(aim) < 0.35, "the blow is at the contact point (%.2f m from the aim)" % ev.point.distance_to(aim))
		t.check(ev.point.y < d.wizard.f.torso.global_position.y - 0.4, "low, not at the trunk")
	t.check(d.projectiles.lodged_on_wizard() >= 1, "the stone lodged in the struck part, it did not vanish")
	await _close(d)


func test_water_splashes_and_ice_lodges() -> void:
	var d := await _room("root_lurker")
	var a: Creature = d.active[0]
	var aim := d.wizard.f.torso.global_position + Vector3.UP * 0.1
	var front := d.wizard.f.torso.global_basis.z
	var origin := aim + Vector3(front.x, 0.0, front.z).normalized() * 3.0
	var debris_before: int = d.projectiles._debris.size()
	d.shoot_from(a, origin, "water", aim)
	await _steps(70)
	t.eq(d.projectiles.lodged_on_wizard(), 0, "water does not lodge")
	t.check(d.projectiles._debris.size() > debris_before, "water splashed as real drops")
	d.shoot_from(a, origin, "ice", aim)
	await _steps(70)
	t.check(d.projectiles.lodged_on_wizard() >= 1, "an ice shard lodges")
	await _close(d)


func test_a_stray_shot_hits_the_creature_in_its_way() -> void:
	var d := await _room("glyph_moth")
	t.check(d.active.size() >= 2, "a swarm of moths")
	if d.active.size() >= 2:
		var shooter: Creature = d.active[0]
		var other: Creature = d.active[1]
		var before := other.lost_fraction()
		var origin := other.pos() + (shooter.pos() - other.pos()).normalized() * 1.2
		d.shoot_from(shooter, origin, "earth", other.pos())
		await _steps(40)
		t.check(not is_instance_valid(other) or not other.alive or other.lost_fraction() > before,
				"the moth in the way lost voxels instead of the shot vanishing")
	await _close(d)


func _cells(a: Creature, section: String) -> int:
	return int(a._remaining.get(section, 0))


func test_a_wrong_answer_chips_a_puzzle_part_but_never_breaks_it_open() -> void:
	var d := await _room("open_tome")
	var a: Creature = d.active[0]
	var whole := _cells(a, "bookmark")
	t.check(whole > 0, "the tome has a bookmark")
	d.impact(a, "earth", "bolt", 1.0, a.part_target("bookmark"), Vector3.RIGHT, "", "bookmark")
	await _steps(2)
	var once := _cells(a, "bookmark")
	t.check(once < whole, "a wrong answer still takes voxels where it hit (%d of %d)" % [whole - once, whole])
	for i in 25:
		if not a.alive:
			break
		d.impact(a, "earth", "bolt", 1.0, a.part_target("bookmark"), Vector3.RIGHT, "", "bookmark")
		await _steps(1)
	var floor_share := float(CreatureDirector._balance.guarded_floor)
	t.check(_cells(a, "bookmark") >= ceili(whole * floor_share), "the bookmark keeps its guarded floor (%d of %d)" % [_cells(a, "bookmark"), whole])
	t.check(a.alive and not d.finished, "wrong answers never solve the puzzle")
	t.check(a.active_part("bookmark"), "the bookmark is still there to burn")
	await _close(d)


func test_creature_bodies_report_their_contacts() -> void:
	var d := await _room("root_lurker")
	var a: Creature = d.active[0]
	var core: VoxelPart = a.torso
	t.check(core.contact_monitor, "a creature body reports contacts")
	# The override hands its contacts to VoxelPart (Combat.report, a severed piece lying down) before the clamp.
	var src: String = (load("res://scripts/creatures/creature.gd") as GDScript).source_code
	t.check(src.contains("super._integrate_forces(body_state)"), "Core calls VoxelPart._integrate_forces")
	await _close(d)


func test_a_defeated_page_keeps_burning_where_it_lies() -> void:
	var d := await _room("foldling_crane")
	var a: Creature = d.active[0]
	a.stagger = 0.0
	d.impact(a, "air", "bolt", 1.0, a.pos(), Vector3.RIGHT)
	for i in 90:
		await _steps(1)
		if a.model_id == "foldling_sheet":
			break
	d.impact(a, "fire", "bolt", 1.0, a.pos() + a.torso.global_basis.x * a.extent.x * 0.4, Vector3.RIGHT)
	for i in 600:
		await _steps(1)
		if not a.alive or d.fallen.has(a):
			break
	t.check(d.fallen.has(a), "the burning page was defeated")
	var at_death: int = a.visual.cell_count()
	var burning: int = a.memory.burning.size()
	t.check(burning > 0, "it was still alight when it fell (%d cells)" % burning)
	await _steps(60)
	t.check(not is_instance_valid(a) or a.visual.cell_count() < at_death,
			"the fire goes on eating the fallen page (%d -> %d cells)" % [at_death, a.visual.cell_count() if is_instance_valid(a) else 0])
	await _close(d)

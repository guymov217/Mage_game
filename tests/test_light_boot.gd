extends Node
## Ordan's shared physics data remain eager. A gladiator match can still
## read its own old campaign and all beast anatomy, independent of order.
var t


func test_wizard_boot_has_shared_data_without_the_arena_tables() -> void:
	# Other legacy suites may already have touched the singleton.
	var fresh := preload("res://scripts/autoload/data.gd").new()
	add_child(fresh)
	t.eq(fresh.body_parts.size(), 10, "all ten fighter sections")
	t.check(not fresh.material("wood").is_empty() and fresh.armor.size()>0, "physical materials and armour")
	t.check(fresh.body_def("torso").voxels[0].size()==7, "human organs ready before building a wizard")
	t.check(fresh._legacy.is_empty(), "no legacy campaign or beast cells at startup")
	var ladder := fresh.campaign
	t.check(ladder.enemies.has("hoplite") and is_same(ladder, fresh.campaign), "campaign parsed and cached")
	t.check(not fresh._legacy.has("beasts"), "campaign access does not build any monsters")
	fresh.load_all(false)
	t.check(fresh._legacy.is_empty() and not ladder.is_empty(), "reset drops the cache without mutating a reader's tables")


func test_legacy_bodies_still_share_parts_and_receive_organs() -> void:
	# Reuse the real singleton so the full gate never holds two bestiaries.
	var creatures := Data.beasts
	t.check(is_same(creatures, Data.beasts), "the same dictionary on subsequent access")
	t.check(creatures.has("phoenix") and creatures.has("dragon"), "original and myth bestiaries")
	t.check(is_same(creatures.lion.parts, creatures.nemean.parts), "a shared lion body")
	var with_organs := false
	for part in creatures.lion.parts:
		for cell in part.voxels:
			if cell.size()==6 and int(cell[5])!=Anatomy.NONE:
				with_organs = true
				break
		if with_organs:
			break
	t.check(with_organs, "beast anatomy passed through the ordinary organ builder")

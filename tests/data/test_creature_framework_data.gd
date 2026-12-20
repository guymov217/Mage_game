extends OrdanTest
## The shared creature framework's data (docs/bestiary/FRAMEWORK.md, REACTIONS.md 2.12, 4.1, 5.10). Pure: no scene.
## - data/creatures/react.json has every shared key the layer reads, a row for every creature of the bestiary with a mount, tiers,
##   max tier and matter, and no take_k without its why;
## - the GDScript oracle (CreatureReactData.predict, the formula CreatureKnock runs) gives the rows tools/react_oracle.py wrote
##   (data/creatures/react_oracle.json) for every creature and spell, to 1 mm/s and the same tier;
## - the ladder of REACTIONS 4.1: a medium fire Bolt rocks or staggers everything, a great charged earth Bolt staggers or more in
##   every boss phase, air on the moth throws it;
## - KnockbackModel's wizard defaults are unchanged by the creature ladders (the wizard's numbers, the wizard's tiers);
## - every design file loads through CreatureDef, and every move of every file on every difficulty tier is telegraphed >= 0.3 s
##   (CreatureDef.telegraph_of, which CreatureMoves runs), and every tier set has the four tiers.

const SHARED_KEYS := ["take_ref", "hit_down_k", "stagger_dv_k", "blast_take_x", "react_window_s", "rock_delay_s", "rock_delay_cap_s",
	"interrupt_cooldown_s", "knockdown_cooldown_s", "creature_max_share", "fly_cap", "getup_s", "down_s", "reel_s", "tk_hold_s",
	"tk_grip_s", "tk_float_mps", "cc_immunity_s", "lying_k", "flight_s", "chip_dmg_per_Ns", "sever_Ns_per_kg23", "sever_blunt_k",
	"falter_k", "falter_s", "read", "styles", "statuses", "flash", "flash_s", "matter_resist", "cries", "anim", "moves"]


func test_react_json_has_every_key_and_row() -> void:
	var sh := CreatureReactData.shared()
	for k: String in SHARED_KEYS:
		check(sh.has(k), "react.json shared has %s" % k)
	var rows: Dictionary = CreatureReactData.data().creatures
	check(rows.size() >= 21, "a row for every creature and boss (%d)" % rows.size())
	for id: String in rows:
		var r: Dictionary = rows[id]
		check(r.has("mount") and r.has("tier_dv") and r.has("max_tier") and r.has("matter") and r.has("M"), "%s: mount, tiers, max tier, matter, mass" % id)
		if r.has("take_k") and not r.has("take_k_why"):
			near(float(r.take_k), CreatureReactData.take_k(r, CreatureReactData.f("J_ref_fallback")), 0.002, "%s: its take_k is the rule's (none of its own without a why)" % id)
		check(String(sh.styles.get(String(r.matter), "")) != "" or String(r.matter) == "wizard" or r.has("style"), "%s: its matter has a flinch style" % id)


func test_gdscript_oracle_equals_the_python_rows() -> void:
	var o: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/react_oracle.json"))
	var spells: Array = o.spells
	var bad := 0
	var n := 0
	for id: String in o.rows:
		var row := CreatureReactData.of(id)
		var want: Array = o.rows[id]
		for i in spells.size():
			var s: Array = spells[i]
			var blast: Array = s[3] if s[3] is Array else []
			var got := CreatureReactData.predict(row, String(s[1]), float(s[2]), blast, "", -1.0, CreatureReactData.f("J_ref_fallback"))
			n += 1
			if absf(float(got[0]) - float(want[i][0])) > 0.001 or int(got[1]) != int(want[i][1]):
				bad += 1
				if bad <= 6:
					report("%s / %s: gd %.4f %s, py %.4f %s" % [id, s[0], got[0], got[1], want[i][0], want[i][1]])
	check(bad == 0, "GDScript oracle == python oracle on %d (creature, spell) pairs (%d differ)" % [n, bad])


func test_the_ladder() -> void:
	var jr := CreatureReactData.f("J_ref_fallback")
	for id: String in CreatureReactData.data().creatures:
		var row := CreatureReactData.of(id)
		var med := CreatureReactData.predict(row, "fire", jr, [], "", -1.0, jr)
		check(int(med[1]) <= KnockbackModel.STAGGER, "%s: a medium fire Bolt rocks or staggers it (%s)" % [id, KnockbackModel.TIER_NAMES[int(med[1])]])
		check(float(med[0]) > 0.0, "%s: every hit moves it" % id)
		var phases: Array = (row.get("phases", {}) as Dictionary).keys()
		if phases.is_empty():
			phases = [""]
		for ph: String in phases:
			var great := CreatureReactData.predict(row, "earth", 386.4, [], ph, -1.0, jr)
			check(int(great[1]) >= KnockbackModel.STAGGER, "%s %s: a great charged earth Bolt staggers it or more (%s)" % [id, ph, KnockbackModel.TIER_NAMES[int(great[1])]])
	var moth := CreatureReactData.of("glyph_moth")
	check(int(CreatureReactData.predict(moth, "air", 24.8, [], "", -1.0, jr)[1]) == KnockbackModel.FLY, "a medium air Bolt throws a glyph moth")
	var bell := CreatureReactData.of("living_bell")
	check(int(CreatureReactData.predict(bell, "earth", 2000.0, [], "", -1.0, jr)[1]) <= KnockbackModel.DOWN, "a bell never flies (max tier)")


func test_wizard_defaults_unchanged() -> void:
	var t: Array = Tuning.arr("knockback.tier_dv")
	eq(KnockbackModel.tier_of(float(t[0]) * 0.5), KnockbackModel.ROCK, "wizard: under a is a rock")
	eq(KnockbackModel.tier_of(float(t[0]) * 1.01), KnockbackModel.STAGGER, "wizard: past a is a stagger")
	eq(KnockbackModel.tier_of(float(t[1]) * 1.01), KnockbackModel.DOWN, "wizard: a blast past b knocks down")
	eq(KnockbackModel.tier_of(float(t[1]) * 1.01, true), KnockbackModel.DOWN if float(t[1]) * 1.01 >= Tuning.f("knockback.hit_down_dv") else KnockbackModel.STAGGER, "wizard: a point hit knocks down from hit_down_dv")
	eq(KnockbackModel.tier_of(float(t[2]) * 1.01), KnockbackModel.FLY, "wizard: past c he flies")
	near(KnockbackModel.tier_cap(9.0, KnockbackModel.STAGGER), Tuning.f("knockback.stagger_dv_max"), 0.0001, "wizard: the stagger cap is his")
	# (a creature with no fly line never flies)
	eq(KnockbackModel.tier_of(99.0, false, [1.0, 2.0, null]), KnockbackModel.DOWN, "a ladder with no c: never a throw")


func test_every_file_loads_and_every_tell_is_read() -> void:
	var ids := CreatureDef.ids()
	check(ids.size() >= 19, "every design file is there (%d)" % ids.size())
	var moves := 0
	for id: String in ids:
		var d := CreatureDef.load_def(id)
		check(not d.is_empty(), "%s loads" % id)
		var tiers: Dictionary = d.tiers
		for name: String in CreatureDef.TIERS:
			check(tiers.has(name), "%s has the %s tier" % [id, name])
		for name: String in CreatureDef.TIERS:
			for mid: String in d.moves:
				moves += 1
				var tell := CreatureDef.telegraph_of(d, mid, name)
				if not check(tell >= 0.3 - 0.0001, "%s %s on %s: telegraphed %.2f s >= 0.3 s" % [id, mid, name, tell]):
					return
	check(moves > 40, "the files' moves were read (%d move x tier)" % moves)

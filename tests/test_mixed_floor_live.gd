extends "res://tests/duel_a_kit.gd"
## A paid player stroke aimed short of the opponent. The mixed field reaches him
## only with its outer prong. Fire + Light instead raises a Flare here.
const Kit := preload("res://tests/duel_c_kit.gd")
const Takeover := preload("res://tests/lab_pair_kit.gd")
const Example := preload("res://tests/test_school_contact.gd")
const Rise := preload("res://scripts/spells/duel_raise.gd")
const Field := preload("res://scripts/duel/school_floor.gd")
const Contact := preload("res://scripts/duel/school_contact.gd")
const Flare := preload("res://scripts/duel/pairs/flare.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")


func _play(a: String,mode: String,b := "light") -> void:
	var pair := [Grammar.school(a).symbol,Grammar.school(b).symbol]
	var m := Kit.start(self,{"mode":"bot","party":true,"school_lab":true,"probe":true,"clear_lane":true,
		"round_s":120.0,"final_test_at_s":110.0,"school_symbols":pair})
	if not t.check(await Kit.fight(self,m),"lab opens"):
		await Kit.close(self,m)
		return
	var f := m.wizard(1).f
	f.teleport(Vector3(6,0,-1.5),true)
	m.wizard(0).f.teleport(Vector3(6,0,3),true)
	await Kit.steps(self,48)
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	var cs: Caster = m.casters[0]
	var pairs := m.court.get_node("UniquePairs")
	var prior: int = pairs.serial
	var pen := Example.new()
	var stroke := pen._path(m,pair,"raise")
	pen.free()
	if not t.check(stroke!=null,"clean mixed Raise "+str(pair)):
		await Kit.close(self,m)
		return
	await draw(m.court,stroke)
	var feet := RuneTrap.feet_of(f)
	var mark: Vector3 = feet[0]+Vector3.BACK*1.02
	if mode=="miss":
		mark = (feet[0]+feet[1])*0.5 + Vector3.RIGHT*1.02
	mark.y = 0
	if not t.check(cs.charge!=null and cs.fire({"point":mark}),"release on clear stone"):
		await Kit.close(self,m)
		return
	var ev := cs.last_event
	t.eq([ev.spec.subject, ev.spec.payload, ev.spec.form], [a, b, "raise"], "actual order and ending")
	t.check(ev.stroke != null and ev.mana_before > ev.mana_after and is_equal_approx(cs.pool.mana, ev.mana_after)
			and is_equal_approx(ev.mana_before - ev.mana_after, ev.spec.mana_cost),
			"one drawn Raise paid at its quoted cost")
	var field: Field
	var columns := 0
	for child in m.court.get_children():
		if child is Rise and child.spec==cs.last_event.spec:
			columns += 1
			field = child.coupling
	var live: Contact = m.court.get_node("PartyMagic").lab.contact
	if a == "fire" and b == "light":
		# Flare owns this Raise. Its burning pillar cannot also trigger a native jet or a second payload.
		var flare := pairs.last as Flare
		if t.check(is_instance_valid(flare) and flare.ev == ev and flare.source == m.wizard(0).f
				and flare.cast_id == prior + 1 and ev.get_meta(&"unique_pair", -1) == flare.cast_id
				and flare.screens.size() == 1 and flare.screens[0].kind == "raise", "one paid Flare pillar"):
			var blows := []
			m.court.hits.landed.connect(func(hit: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
				if who == f and hit.caster_id == ev.slot and hit.get_meta(&"pair", "") == "fire+light":
					blows.append(hit.momentum()))
			var lit := false
			var origin := f.torso.global_position
			var travel := 0.0
			for i in 138:
				await Kit.steps(self,1)
				travel = maxf(travel, (f.torso.global_position - origin).slide(Vector3.UP).length())
				lit = lit or (flare.told.get("white") == f and flare._burns(f) and Reveal.marked(f))
			var spent := float(flare._given.get(f.get_instance_id(), 0.0))
			t.check(lit and flare.told.get("paid_off") == f and travel > 0.01, "a real flame revealed and moved the opponent")
			t.check(blows.size() == 1 and is_equal_approx(blows[0], spent) and spent > 0.0 and spent <= flare.budget + 0.0001,
					"one landed blow within the Flare budget")
			t.check(pairs.serial == prior + 1 and columns == 0 and live.pending.is_empty() and live.last.is_empty(),
					"no second cast, native column or mixed reply")
		await Kit.close(self,m)
		return
	t.check(columns == 1 and pairs.serial == prior and not ev.has_meta(&"unique_pair"), "only the arena owns this column")
	if not t.check(field!=null and cs.pool.mana<Tuning.f("mana.max"),"paid field in arena"):
		await Kit.close(self,m)
		return
	var before := f.torso.global_position
	var peak := 0.0
	var shift := 0.0
	var pending := false
	var ward := Knockback.rune_ward_check
	if mode=="ward":
		Knockback.rune_ward_check = func(who: Fighter) -> float: return 80.0 if who==f else -INF
	for i in 138:
		await Kit.steps(self,1)
		var delta := f.torso.global_position-before
		peak = maxf(peak,delta.y)
		shift = maxf(shift,delta.slide(Vector3.UP).length())
		if not live.pending.is_empty() and not pending:
			pending = true
			t.check(field.sampled,"secondary branch after warning, outside the native column")
	Knockback.rune_ward_check = ward
	t.check(field.sampled and not field.lines.is_empty(),"one marked sample")
	t.eq(field.replaces,a=="levitation","only the native cast keeps its original column")
	if mode!="hit":
		t.check(not pending and live.last.is_empty(),mode+" prevents any response")
	elif t.check(pending and live.last.get("outcome")=="resolved","branch contacts living opponent"):
		var first: Vector3 = live.last.first
		var second: Vector3 = live.last.reply
		t.check(first.length()+second.length()<=float(live.last.budget)+0.0001,"one paid movement cap")
		t.check(not second.is_zero_approx() and shift>0.01,"real horizontal motion")
		if a=="levitation":
			t.check(first.y>0 and peak>0.01,"rising first beat")
		else:
			t.check(first.is_zero_approx(),"outer lane never duplicates native hit")
	print("   ",a," + ",b," ",mode," peak ",peak," shift ",shift," report ",live.last)
	await Kit.close(self,m)


## Fire, then Beasts is the one mixed Raise the Lab's own floor still answers; every other order belongs to its pair.
func test_live_mixed_prongs_hit_miss_and_respect_ward() -> void:
	await _play("fire","miss","beasts")
	await _play("fire","ward","beasts")


func test_levitation_then_light_is_the_beacon() -> void:
	var lab: Node = Takeover.with(self,t)
	var lamp: Dictionary = await lab.owned("beacon","raise",func(told: Dictionary) -> bool: return told.has("pressure") and told.has("contact_flash"))
	t.check(not lamp.is_empty() and lamp.hits==1,"one paid touch of the light")
	lab.queue_free()


func test_native_raise_branch_spends_only_its_payload() -> void:
	# Beasts still has a forward prong outside the Fire column. Light now owns a separate Flare.
	await _play("fire","hit","beasts")
	await _play("fire","hit")

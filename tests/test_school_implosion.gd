extends "res://tests/duel_a_kit.gd"
## Paid controller input and delayed physical receipts. Only initial
## placement, the new roof, a counter-shot and a portal are fixtures.
const Kit := preload("res://tests/duel_c_kit.gd")
const Guide := preload("res://tests/test_school_picker.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Trial := preload("res://scripts/duel/school_bolt.gd")
const Fold := preload("res://scripts/duel/school_implosion.gd")
const Doors := preload("res://scripts/duel/school_portals.gd")
const Bench := preload("res://tests/ink_balance_kit.gd")
const U := Vector3.UP
const SIDE := ["two_bars","infinity"]
const TOP := ["infinity","two_bars"]


func _room(ids: Array) -> DuelMatch:
	var m := Kit.start(self,{"mode":"bot","party":true,"school_lab":true,"probe":true,"clear_lane":true,
		"round_s":120.0,"final_test_at_s":110.0,"school_symbols":ids.duplicate()})
	m.court.caster.human = false
	m.court.caster.frame_clock = true
	m.court.magister.frame_clock = true
	var start := (m.court.spawns[0] as Marker3D).global_position
	var end := (m.court.spawns[1] as Marker3D).global_position
	m.wizard(1).f.teleport(start.lerp(end,0.5))
	t.check(await Kit.fight(self,m),"live offline lab")
	await Kit.steps(self,48)
	return m


func _aim(c: Courtyard, point: Vector3) -> void:
	var cam := c.magister
	for i in 7:
		var v := point - cam.global_position
		cam.yaw = atan2(v.x,v.z)
		cam.pitch = atan2(v.y,Vector2(v.x,v.z).length())
		cam.place(0.0)


func _cast(m: DuelMatch, ids: Array, point: Vector3) -> Fold:
	var c := m.court
	var pen := Guide.GuidePen.new(12)
	pen.direction = Picker.flick(ids[-1])
	var ink := pen.draw({"symbols":ids,"ending":"bolt","size":0.23,"speed":1.2,"noise":0.0,"comma_s":0.55,
		"events":true,"hz":120,"screen":get_viewport().get_visible_rect().size})
	_aim(c,point)
	await draw(c,ink,c.caster.wand_hand())
	if not t.check(c.caster.charged(),"actual charge " + str(ids)):
		return null
	var ev := c.casting.charge.ev as CastEvent
	var s := ev.spec
	print("   fold read ",ids," ",s.subject," ",s.payload," ",s.form," quality ",s.quality," polarity ",s.polarity,
		" price ",ev.mana_before-ev.mana_after," power ",s.power)
	if not t.check(Fold.matches(ev) and Bench.Ledger.matches(ev,ids) and Trial.Wire.paid(m,ev)
			and is_equal_approx(ev.mana_before-ev.mana_after,s.mana_cost),"exact two-glyph payment"):
		return null
	var mx := Grammar.matrix_entry(s.subject,s.payload)
	t.check(mx.tier == "control" and (mx.get("name","") == "Implosion") == (ids == SIDE)
		and is_equal_approx(Grammar.extras(s).cost_parts.tier,Tuning.f("combo.tier_cost_control")),"catalogue and control tier")
	m.networked = true
	t.check(not Trial.Wire.paid(m,ev),"no online release")
	m.networked = false
	await frames(12)
	_aim(c,point)
	await tap(c,c.caster.wand_hand())
	var lab: Trial = c.get_node("PartyMagic").lab
	if not t.check(lab.fold != null and lab.fold.stage == "warning" and not ev.auto_fired and ev.fired_at > ev.charged_at
			and ev.get_meta(&"fold_cast",-1) == lab.serial,"aim click places the warning at " + str(ev.lock_point)):
		return null
	var serial := lab.serial
	lab.launch(ev)
	t.check(lab.serial == serial and lab.fold.last.cast == serial and lab.fold.shot == null,"one price and no early hit")
	return lab.fold


func _roof(c: Courtyard, point: Vector3) -> void:
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.6,0.12,2.6)
	shape.shape = box
	block.add_child(shape)
	block.collision_layer = VoxelPart.LAYER_WORLD
	c.add_child(block)
	block.global_position = point


func _case(mode: String) -> void:
	var down := mode in ["drop","above","leave","roof"]
	var ids := TOP if down else SIDE
	var m := await _room(ids)
	var foe := m.wizard(1).f
	var c := m.court
	var ci: CasterInput = m.inputs[1]
	var guard := DuelWard.of(m.wizard(1))
	var ledger := Bench.Ledger.new()
	ledger.symbols = ids
	ledger.test = m.wizard(0).f
	ledger.foe = foe
	ledger.lab = c.get_node("PartyMagic").lab
	(c.get_node("DuelSpells") as DuelSpells).released.connect(ledger._release.bind(m))
	c.solid.contacted.connect(ledger._contact)
	var hits := []
	c.hits.landed.connect(func(ev,f,_part,_res):
		if f == foe:
			hits.append(ev))
	var target := foe.torso.global_position
	if mode == "floor":
		target = target.slide(U) + Vector3.RIGHT * 1.50
	var fold := await _cast(m,ids,target)
	if fold == null:
		await Kit.close(self,m)
		return
	var r := fold.last
	var before := foe.torso.global_position
	var toward := (fold.mouth - before).slide(U)
	var toward_unit := toward.normalized()
	var exit := fold.mouth
	t.check(fold.down == down and (toward.length() < 0.3 if down else toward.length() > 1.0),
		"fixed exit over or beside the locked point")
	if mode in ["ward","above","away"]:
		m.cams[1].yaw = atan2(toward.x,toward.z) + (PI if mode == "away" else 0.0)
		m.cams[1].pitch = deg_to_rad(65.0) if down else (deg_to_rad(-60.0) if mode == "away" else 0.0)
		ci.press(1-ci.wand_hand())
	elif mode == "leave":
		m.cams[1].yaw = 0.0
		ci.move_axis = Vector2.RIGHT
	elif mode == "immune":
		t.check(RuneTrap.claim_control(foe,0.15),"existing immunity")
	elif mode == "close":
		# The real Space tool owns the mark, lifetime and collision plane.
		var gates := Doors.new()
		fold.lab.add_child(gates)
		fold.lab.portals = gates
		t.check(gates.mark(exit.slide(U),Vector3.FORWARD,false,fold.source) and gates.gates.size() == 1,
			"real Space mark near the warning")
	await Kit.steps(self,28)
	t.check(hits.is_empty() and r.claims == 0 and fold.shot == null and fold.stage == "warning" \
		and fold.mouth.is_equal_approx(exit),"no force or tracking before warning ends")
	if mode == "roof":
		_roof(c,fold.anchor + U*2.62)
	elif mode == "floor":
		m._final_test()
	elif mode == "cancel":
		var from := exit + Vector3.FORWARD * 1.20
		var cancel := SpellPhysics.bolt({"caster":foe,"cast":60214,"school":"arcane","from":from,
			"to":exit,"size":0,"speed":12.0,"J":2.0,"charge":1.0})
		t.check(cancel != null and cancel.in_flight(),"incoming Arcane bolt")
	var fell := false
	var nearest := 0.0
	var farthest := 0.0
	for i in 124:
		await Kit.steps(self,1)
		ledger.sample(m)
		fell = fell or foe.state == "down"
		var step := (foe.torso.global_position - before).dot(toward_unit)
		nearest = maxf(nearest,step)
		farthest = minf(farthest,step)
	ci.move_axis = Vector2.ZERO
	print("   fold ",mode," ",r.result," t ",r.contact_s," shifts ",nearest," ",farthest,
		" push ",r.push," pull ",r.pull," fell ",fell," hits ",hits.size()," claims ",r.claims," ward ",guard.strikes.size())
	t.check(fold.stage == "" and not fold.is_physics_processing() and fold.shot == null and fold not in c.solid.blade_walls
		and fold.lab.contact.pending.is_empty() and fold.lab.contact.last.is_empty(),"no stale ring or generic follow-up")
	if mode in ["cancel","roof"]:
		t.check(hits.is_empty() and r.claims == 0 and r.result == ("closed" if mode == "cancel" else "cover")
			and not ledger.by_id.has(r.cast),"cancelled before projectile existed")
	else:
		var left := DuelBot.new()
		left.caster = m.casters[0]
		var row := ledger.report(left)
		left.free()
		t.check(row.exact == 1 and row.bills[0].ok and row.unlinked == 0,"one paid physical sweep linked")
		if mode in ["ward","above"]:
			t.check(r.result == "ward" and hits.is_empty() and r.claims == 0 and guard.strikes.size() == 1
				and row.blocked == 1 and row.direct == 0, "one Ward charge from exit direction")
			ci.unpress(1-ci.wand_hand())
		elif mode == "leave":
			t.check(hits.is_empty() and r.claims == 0 and row.direct == 0
				and (foe.torso.global_position-before).slide(U).length() > 0.51,"normal input sidesteps sphere")
		else:
			t.check(hits.size() == 1 and not hits[0].can_sever and hits[0].momentum() <= float(fold.fired.J)+0.001
				and float(r.contact_s) >= Fold.WARN_S and row.direct == 1,"one paid blunt hit after warning")
			if mode == "immune":
				t.check(r.claims == 0 and r.spent == 0.0 and r.result == "contact","no control through immunity")
			else:
				t.check(r.claims == 1 and r.spent > 0.0 and r.spent <= r.budget + 0.001,"one bounded control")
				if down:
					t.check(r.result == "drop" and fell and r.push.y < -0.10 and r.pull.is_zero_approx(),"vertical knockdown")
				else:
					t.check(r.result == "blast" and r.pull.dot(toward_unit) > 0.01 and r.push.dot(toward_unit) < -0.1
						and nearest > 0.002 and farthest < -0.02,"first pulled, then thrown past the starting point")
					if mode == "close":
						t.check(r.closed and fold.lab.portals.gates.is_empty(),"collapse dispels the nearby gate")
					if mode == "away":
						t.check(guard.up and guard.strikes.is_empty(),"an averted Ward takes neither cost nor effect")
						ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


func test_implosion_pulls_and_bursts_or_stops_at_a_turned_ward() -> void:
	for mode: String in ["close","floor","ward","away","cancel","immune"]:
		await _case(mode)


func test_reverse_sphere_can_be_dodged_roofed_or_guarded_overhead() -> void:
	for mode: String in ["drop","above","leave","roof"]:
		await _case(mode)


func test_distinct_hints_and_reduced_motion_warnings() -> void:
	var old := Loc.code()
	Loc.apply("en")
	var english := [Picker.bolt_hint(SIDE),Picker.bolt_hint(TOP)]
	for lang: Array in Loc.LANGS:
		Loc.apply(lang[0])
		var lines := [Picker.bolt_hint(SIDE),Picker.bolt_hint(TOP)]
		t.check(lines[0] != lines[1] and not lines.has(""),"distinct directions " + str(lang[0]))
		for i in 2:
			var w := HubFonts.face(true).get_string_size(Loc.t("Bolt") + "   ·   " + lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
			t.check(w <= 888 and (lang[0] == "en" or lines[i] != english[i]),"localized and fits " + str(lang[0]))
	Loc.apply(old)
	var fx := Fold.Art.new()
	add_child(fx)
	for down in [false,true]:
		fx.quiet = down
		for phase: String in ["warning","pull","flight"]:
			fx.paint(down,U,U*3.5,Vector3.ZERO,Vector3.RIGHT,0.19 if phase == "warning" else 0.51,
				Fold.WARN_S,U*2.55,phase)
			t.eq(fx.pen.get_surface_count(),1,"one visible surface " + phase)
	fx.queue_free()

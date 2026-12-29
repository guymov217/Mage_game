extends "res://tests/shine_kit.gd"
const ID := "rubber_carom"
const ORDER := "alchemy+size"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await shine_bot(ORDER)
	await friendly_lens(ID, ORDER)



func test_advancing_rival() -> void:
	await moving_lens(ID, ORDER)
	for mode: String in ["front","side","size","denied"]:
		await _bank_guard(mode)


func test_real_lob_removes_one_piece_then_banks_and_deflates() -> void:
	var m := await duel()
	await lane(m,8.4,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var center := me.torso.global_position.lerp(f.torso.global_position,0.47)
	var box := BoxShape3D.new()
	box.size = Vector3(0.19,0.95,0.74)
	var b := Breakable.make(m.court,"","stone",center,0.0,box,Vector3.ZERO,[],{},false,50.0)
	b.has_chunk_model = false
	await Kit.steps(self,5)
	var c := await cast_pair(m,BOOK[ID],"bolt",center)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("piece_taken")),"one actual small prop"):
			t.check(not is_instance_valid(b) or b.broken,"the old shape has gone")
			if t.check(await until(2*HZ,func():return notes.has("banks")),"collision and rebound"):
				t.check(c.made and c.neutral and c.bounces==1,"first bank turns neutral")
				var pt: Vector3 = c.ball.at
				c.felt("size",pt,0.44,1.0,center)
				t.check(c.ball.is_empty() and notes.has("flat"),"counter away the hazard")
	await Kit.close(self,m)


func test_compression_then_deep_cut() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.3,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("rubber_on")),"a real contacted shell"):
			var p: VoxelPart = notes.rubber_on
			for kind: String in ["blunt","cut"]:
				var h := HitEvent.new()
				h.caster_id = 0
				h.school = "earth" if kind=="blunt" else "blades"
				h.kind = kind
				h.mass_kg = 1.0
				h.velocity = Vector3.LEFT*(8.0 if kind=="blunt" else 2.0*Tuning.f("combo.rubber.puncture_J"))
				h.point = p.global_position
				h.can_sever = false
				HitQueue.current.push(h,f,p,h.momentum(),h.point,663 if kind=="blunt" else 664,Vector3.LEFT)
				m.court.hits.drain()
				if kind=="blunt":
					t.check(notes.has("spring") and p.has_meta(&"ord_rubber_carom"),"one spring on the actual piece")
				else:
					t.check(notes.has("punctured") and not p.has_meta(&"ord_rubber_carom"),"a deep cut releases that piece")
	await Kit.close(self,m)


# Keep the last sidestep reproducible. Just before the real Nova opens,
# give the runner a mostly tangential velocity across its incoming face.
# The guard, spell, collision, hit queue and response all use the game.
class BankStep extends Node:
	var cast: Node
	var target: Fighter
	var incoming := Vector3.ZERO
	var reflected := Vector3.ZERO
	var covers_blow := false
	var covers_bounce := false
	var gap := INF
	var radius := 0.0
	var clear_path := false

	func _physics_process(dt: float) -> void:
		if not is_instance_valid(cast) or cast.marks.is_empty() or not incoming.is_zero_approx():
			return
		var mark: Dictionary = cast.marks[0]
		if float(cast.age) + dt < float(mark.due):
			return
		var shin: VoxelPart = cast.leg(target)
		if not is_instance_valid(shin):
			return
		# Sample the Nova's real range and both sight lines on the opening tick.
		gap = cast.flat_gap(target,mark.at)
		radius = float(mark.r)
		clear_path = cast.sees(mark.at+Vector3.UP*0.7,shin.global_position) and cast.sees(mark.at+Vector3.UP*0.15,shin.global_position)
		incoming = (shin.global_position - (mark.at as Vector3)).slide(Vector3.UP).normalized()
		var step := incoming.cross(Vector3.UP)*3.2 - incoming*0.17
		target.torso.linear_velocity = step
		reflected = step.bounce(incoming).normalized()
		covers_blow = DuelWard.covers(target,incoming)
		covers_bounce = DuelWard.covers(target,reflected)


# The strike is already queued. Immunity is removed as soon as the
# real receiver reports whether this specific event was blocked.
class BankBlock extends Node:
	var hits: HitQueue
	var target: Fighter
	var serial: int
	var wound: HitEvent

	func _physics_process(_dt: float) -> void:
		if wound != null:
			return
		for row: Dictionary in hits._q:
			if row.f == target and row.ev.get_meta(&"transmute_owner",0) == serial:
				wound = row.ev
				target.untouchable = true
				break


func _bank_guard(mode: String) -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	# Same settled close lane as the paid Rubber Carom Nova in pair_wave_kit.
	# The wands and planted feet separate the bodies further during drawing.
	await lane(m,1.5,2.6)
	var f := m.wizard(1).f
	var ci: CasterInput = m.inputs[1]
	var front := mode == "front"
	if mode in ["front","side"]:
		var face := Vector3.LEFT if front else Vector3(0.45,0,-1)
		aim_at(m, f.torso.global_position + face*10.0, 1)
		ci.press(1-ci.wand_hand())
		await Kit.steps(self,22)
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova") and t.check(not c.marks.is_empty(),"the paid Nova has not opened yet"):
		var w := BankStep.new()
		w.target = f
		w.cast = c
		w.process_physics_priority = c.process_physics_priority - 1
		m.court.add_child(w)
		var notes: Dictionary = c.told
		var serial := c.get_instance_id()
		var slot := int(c.source.slot)
		var blows := []
		var shoves := []
		var gate: BankBlock
		if mode == "denied":
			gate = BankBlock.new()
			gate.hits = m.court.hits
			gate.target = f
			gate.serial = serial
			gate.process_physics_priority = gate.hits.process_physics_priority - 1
			m.court.add_child(gate)
		m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, part: VoxelPart, res: Dictionary) -> void:
			if body != f or h.caster_id != slot or h.get_meta(&"transmute_owner",0) != serial:
				return
			blows.append({"h":h,"p":part,"accepted":not res.is_empty() and not res.get("blocked",false)})
			if mode == "denied":
				f.untouchable = false
			if mode == "size":
				# The real blow landed. A local Size counter arrives before
				# the material settles and cannot undo that wound.
				pairs_of(m).touch("size","bolt",h.point))
		Knockback.current.pushed.connect(func(body: Fighter, info: Dictionary) -> void:
			if body == f and info.get("school","") == "size":
				shoves.append(info.v))
		await Kit.steps(self,HZ/2)
		print("RUBBER_RANGE ",mode," actual=",w.gap," radius=",w.radius," clear=",w.clear_path," blows=",blows.size())
		t.check(w.gap>0.0 and w.gap<=w.radius and w.clear_path,
				mode+" moving shin in the open Nova lane (gap %.3f, radius %.3f, clear %s)" % [w.gap,w.radius,w.clear_path])
		t.check(not w.incoming.is_zero_approx() and notes.has("landed"),mode+" actual Nova crosses the moving shin")
		if mode in ["front","side"]:
			t.check(w.covers_blow == front and w.covers_bounce != front,mode+" the Ward covers just one of the two directions")
		if mode == "denied":
			f.untouchable = false
			t.check(blows.size()==1 and gate.wound==blows[0].h and not blows[0].accepted
					and shoves.is_empty() and not notes.has("paid_off") and not notes.has("rubber_on"),
					"the refused queued hit cannot grant an early kick or late rubber")
		elif front:
			t.check(notes.has("ward") and blows.is_empty() and shoves.is_empty() and not notes.has("rubber_on")
					and not notes.has("paid_off"),"a frontal guard prevents wound, pad and rebound")
		elif t.check(blows.size()==1 and blows[0].accepted,mode+" only the real incoming contact makes one wound"):
			var limb: VoxelPart = blows[0].p
			var h: HitEvent = blows[0].h
			t.check(h.velocity.slide(Vector3.UP).normalized().dot(w.incoming)>0.98 and not notes.has("ward"),
					mode+" the wound follows the incoming wave")
			if mode == "size":
				t.check(shoves.is_empty() and not notes.has("rubber_on") and not limb.has_meta(&"ord_rubber_carom"),
						"Size stops the pending rubber effect")
			else:
				t.check(shoves.size()==1 and shoves[0].slide(Vector3.UP).normalized().dot(w.reflected)>0.94
						and notes.get("rubber_on")==limb and limb.has_meta(&"ord_rubber_carom"),
						"the accepted limb springs along the reflected stride")
	if mode in ["front","side"]:
		ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)

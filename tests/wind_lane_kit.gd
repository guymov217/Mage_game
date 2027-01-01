extends "res://tests/pair_robe_kit.gd"


func windy_paid(c: Node, id: String, form: String) -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == GlyphBank.school_of(BOOK[id][0]) and c.spec.payload == GlyphBank.school_of(BOOK[id][1])
		and c.spec.form == form, id + " paid exact hand and ending")


func windy_ward(id: String) -> void:
	var m := await duel({"seed":frontal_gust_seed()} if id == "backdraft_lots" else {})
	# The side lane contains a nearer metal conductor. Keep the
	# walking Bolt on dry floor between the two wizards.
	await lane(m, 5.0, 2.6 if id in ["feral_shock","sprite"] else 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK[id])
	if windy_paid(c, id, "bolt"):
		var marks: Dictionary = c.told
		var hits: Dictionary = c.struck
		if id == "backdraft_lots":
			t.check(c.ticket.tickets.size() == 1 and c.ticket.tickets[0].id in ["air", "metal", "ice", "earth"],
				"one physical frontal card, not an overhead gust")
		# A dry spark-beast walks the lane. Hold the real ward through
		# its full Bolt lifetime and require the runner itself to stop.
		var travel := ceili(HZ*Tuning.f("combo.beasts.bite_time")) if id=="feral_shock" else HZ
		await Kit.steps(self, travel)
		if id=="feral_shock":
			print("FERAL_WARD ",marks.keys())
			t.check(marks.has("crawl") and marks.has("repelled"),"the crawling animal retires at the ward")
		t.check(marks.has("ward") and hits.is_empty() and not marks.has("paid_off") and not marks.has("pressure"), "Ward keeps wind out")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func windy_bot(key: String) -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "book ready"):
		m.bot.set_physics_process(false)
		var fan := key == "air+arcane"
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": me.pos + Vector3.LEFT * 8.6, "vel": Vector3.ZERO, "slot": 0,
			"airborne": false, "down": false, "drawing": true, "ward": false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe, ["nova", "wall", "bolt", "beam", "burst"]):
				if row.pair == key:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "clear distant attack")
		foe.ward = true
		t.eq(offer.call(), "", "do not spend into a Ward")
		foe.ward = false
		foe.airborne = true
		t.eq(offer.call(), "" if fan else "bolt", "select the ruled front on the ground")
		foe.airborne = false
		foe.drawing = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		foe.vel = Vector3.RIGHT * 4.91 if fan else Vector3.ZERO
		t.eq(offer.call(), "burst" if fan else "beam", "broad fan for a runner, column for a still target")
		foe.pos = me.pos + Vector3.LEFT * 2.55
		foe.vel = Vector3.RIGHT * 4.91
		foe.drawing = true
		t.eq(offer.call(), "nova" if fan else "burst", "make space against a charge")
	await Kit.close(self, m)


const WISP_REPLIES := ["hand_puppet", "overgrowth",
	"cloud_spark", "smoke_lid", "whisper_back",
	"wraith", "shadow_hands", "night_vine", "dark_wand", "blind_ribbon", "dark_bleed", "dark_well",
	"mute", "blackout", "shade_step", "doppelganger"]


const VIEWER_SLEEVES := ["open_eye", "swoon", "calm", "startled_release", "iron_mind", "gaze_vine", "ringing_gaze", "gaze_lift", "evil_eye", "mind_lot", "view_lot"]


func windy_sleeve(id: String) -> void:
	# Feet spread during the draw. A short sleeve must be in actual contact
	# range when struck, and the same paid cast must fail from outside it.
	if id in ["even_step", "jetstream", "delusion", "hindsight"] or id in VIEWER_SLEEVES or id in WISP_REPLIES:
		await _wind_cloth(id, false, true)
		await _wind_cloth(id, true, true)
	else:
		await _wind_cloth(id, true, false)


func _wind_gap(c: Node, me: Fighter, f: Fighter, close: bool, label: String) -> void:
	var target := f.torso
	var start := me.torso.global_position
	var face := target.to_global(target.to_local(start).clamp(-target.half_ext, target.half_ext))
	var gap := start.distance_to(face)
	var clear: bool = c.sees(start, face)
	print("WIND %s close=%s at_contact=%.3f reach=%.3f clear=%s" % [label, close, gap, c.cfg.reach_m, clear])
	t.check(c.coat > 0.0 and clear and (gap <= float(c.cfg.reach_m)) == close,
		"only the close attacker is inside actual sleeve reach in an open lane")


func _wind_cloth(id: String, close: bool, measure: bool) -> void:
	# Draw before contact on the same open lane as the live bolt
	# sweep, then close the gap for the two consecutive strikes.
	var options := {"foe":"still","pairs_both_seats":true} if id=="last_crash" else ({"foe":"still"} if measure else {})
	var m := await lab_match(BOOK[id],options)
	if id=="last_crash":
		await lane(m,4.9,5.93)
	else:
		await lane(m, 1.61 if close else 5.0, 5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	if id=="last_crash":
		# Quote the real pressure roll used by the live incoming Bolt.
		call("tone_seed",m,"chaos+sound","sound","imbue")
	if id in ["mind_lot","view_lot"]:
		call("mind_seed",m,"psychic+chaos" if id=="mind_lot" else "chaos+psychic","light" if id=="mind_lot" else "psychic","imbue")
	var c := await cast_pair(m, BOOK[id], "imbue", f.torso.global_position, 0.16)
	if windy_paid(c, id, "imbue"):
		var marks: Dictionary = c.told
		var applied := []
		c.body_affected.connect(func(who: Fighter): applied.append(who.get_instance_id()))
		if id=="tide_dice" and close:
			# The native jet reaches 1.60 m. The other sleeve fixtures
			# start at 1.61 m before allowing for the wand hand.
			f.teleport(foot_of(me) + Vector3.RIGHT * 1.29, true)
			await Kit.steps(self, 9)
		if id=="last_crash" and close:
			_arc_stance(f,foot_of(me)+Vector3.RIGHT*1.43)
			await Kit.steps(self,9)
			var rolled: Node = c.actor
			if is_instance_valid(rolled):
				print("PRESSURE_ROLL ", c.roll_ids, " gap=", me.torso.global_position.distance_to(f.torso.global_position), " coat=", c.coat, " live=", rolled.get_parent()==c, " serial=",rolled.cast_id==c.cast_id, " trials=",rolled.trial_id==c.trial_id)
			if not t.check(is_instance_valid(rolled) and rolled.source==me and rolled.get_parent()==c and rolled.cast_id==c.cast_id
					and rolled.trial_id==c.trial_id and rolled.spec.subject=="sound" and rolled.spec.payload=="sound" and c.coat>0.0
					and is_instance_valid(rolled.brushes(f,me.torso.global_position,float(rolled.cfg.coat_m))),"the paid pressure mantle is in reach before either hit"):
				await Kit.close(self,m)
				return
		if id in ["wild_deck","paper_menagerie"] and close:
			# The paper animal answers at contact distance. After both
			# stances settle, put the actual attacker within reach.
			f.teleport(foot_of(me) + Vector3.RIGHT * 1.43, true)
			await Kit.steps(self, 9)
			print("PAPER_COAT ",id," gap=",me.torso.global_position.distance_to(f.torso.global_position)," marks=",marks.keys())
		if measure:
			if close:
				# Close only after the draw. Both stances have time to settle.
				if id in ["delusion", "hindsight"] or id in VIEWER_SLEEVES:
					_arc_stance(f, foot_of(me) + Vector3.RIGHT * 1.43)
				else:
					f.teleport(foot_of(me) + Vector3.RIGHT * 1.43, true)
				await Kit.steps(self, 9)
			if id in ["delusion", "hindsight"] or id in VIEWER_SLEEVES:
				# The sleeve checks the viewer's eyes and ground distance.
				aim_at(m, me.torso.global_position, 1)
				await Kit.steps(self, 4)
				var gap: float = c.flat_gap(f, c.feet_point())
				var lens: Node = c.actor if id in ["mind_lot","view_lot"] else c
				if not t.check(is_instance_valid(lens) and lens.source==me and lens.cast_id==c.cast_id and lens.trial_id==c.trial_id,"the installed viewer belongs to this release"):
					await Kit.close(self,m)
					return
				var reach: float = lens.gaze.coat_m
				print("GAZE_SLEEVE close=", close, " distance=", gap, " reach=", reach, " facing=", lens.facing(f))
				t.check(c.coat > 0.0 and lens.facing(f) and (gap <= reach) == close, "only the close viewer is in reach")
			else:
				_wind_gap(c, me, f, close, id)
		var receipts := []
		if id in WISP_REPLIES:
			var origin := me.torso.global_position
			var limb: VoxelPart = c.brushes(f, origin, float(c.cfg.reach_m))
			var visible: bool = is_instance_valid(limb) and c.sees(origin, limb.global_position)
			print("WISP_CLOTH ", id, " close=", close, " visible=", visible, " reach=", c.cfg.reach_m,
					" limb=", limb.part_name if is_instance_valid(limb) else "none", " sender=", f.get_instance_id())
			t.check(c.targetable(f) and visible == close, "actual exposed sender inside only the near sleeve")
			var key: String = c.spec.subject+"+"+c.spec.payload
			m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, part: VoxelPart, res: Dictionary) -> void:
				if h.caster_id != me.slot or h.get_meta(&"pair","") != key:
					return
				print("WISP_RECEIPT ", id, " recipient=", who.get_instance_id(), " part=", part.part_name,
						" momentum=", h.momentum(), " blocked=", res.get("blocked",false), " stopped=", res.get("stopped",false))
				t.check(part.fighter == who and h.point.is_finite() and h.momentum() > 0.0,
						"the return carries momentum into its original body part")
				receipts.append(who.get_instance_id()))
		for i in 2:
			var h := HitEvent.new()
			h.caster_id = f.slot
			h.school = "earth"
			h.kind = "blunt"
			h.velocity = Vector3.LEFT * 9.0
			h.mass_kg = 1.0
			HitQueue.current.push(h, me, me.torso, 9.0, me.torso.global_position + Vector3.RIGHT * 0.1, 77 + i, Vector3.LEFT)
		m.court.hits.drain()
		t.check(c.coat <= 0.0 and marks.has("shed") and applied.is_empty(), "one deferred reply")
		if close:
			t.check(await until(HZ, func(): return marks.has("returned")), "contact answered by a real air strike")
			await Kit.steps(self, 10)
			t.check(applied == [f.get_instance_id()] and marks.get("pressure") == f.get_instance_id(), "the right wizard once")
			if id in VIEWER_SLEEVES:
				var seen: VoxelPart = marks.get("brow")
				t.check(is_instance_valid(seen) and seen.fighter == f and marks.get("returned") == f.get_instance_id(),
					"one physical brow contact names the actual attacking viewer")
			if id == "delusion":
				var brow: VoxelPart = marks.get("brow")
				t.check(is_instance_valid(brow) and brow.fighter == f and marks.get("private_view") == f.get_instance_id(), "the sender owns both the brow hit and the private view")
		else:
			await Kit.steps(self, HZ)
			t.check(applied.is_empty() and not marks.has("returned") and not marks.has("pressure"), "a distant attacker spends the coat but escapes the wind")
		if id in WISP_REPLIES:
			print("WISP_REPLY ", id, " close=", close, " receipts=", receipts, " paid=", applied, " notes=", marks.keys())
			t.check(receipts == ([f.get_instance_id()] if close else []), "only the nearby attacker receives exactly one queued strike")
			if close:
				t.eq(marks.get("returned"), f.get_instance_id(), "return names the actual attacker")
	await Kit.close(self, m)


func windy_beast(id: String, stray: bool) -> void:
	var d := await room("alchemy_toad")
	var beast: Creature = d.active[0]
	var target := beast.get_instance_id()
	var me := d.wizard.f
	if id in ["white_leash","stargrains"]:
		# The tether or hand orbit follows its owner. Set up in reach before
		# drawing so that repositioning for the strike cannot snap it.
		var toward := (d.player() - beast.pos()).slide(UP).normalized()
		me.teleport(beast.pos().slide(UP) + toward * 2.55, true)
		await Kit.steps(self, 20)
	var c := await coat_in_room(d, beast, BOOK[id])
	if windy_paid(c, id, "imbue"):
		var marks: Dictionary = c.told
		var applied := []
		c.body_affected.connect(func(who: Fighter): applied.append(who.get_instance_id()))
		if id=="springpost" and not stray:
			# The root needs soil beneath its attacker. Wait for the
			# first landing before stepping into striking range.
			if not t.check(await until(HZ,func():
					if not is_instance_valid(c) or not is_instance_valid(beast) or beast.in_air():
						return false
					var ground_at: Vector3 = c.ground(beast.pos())
					return ground_at.is_finite() and not c._soil(ground_at).is_empty()),
					"the living sender planted its feet on soil"):
				await shut(d)
				return
		var approach := Vector3(beast.pos().x, 0.0, beast.pos().z) + beast.brain.gaze_axis().slide(UP).normalized() * 1.41
		if id in ["wyrm","size_thief","mantis","retriever","iron_beetle","locked_fold","juggler","fish","white_leash","vine_tail","mender","shuffle_pack","flanker"]:
			# Move the wizard in short steps so the live companion can sweep
			# the path. A single long teleport breaks the coat before the blow.
			var start := foot_of(me)
			var steps := maxi(1,ceili(start.distance_to(approach)/0.72))
			for i: int in steps:
				me.teleport(start.lerp(approach,float(i+1)/steps),true)
				await Kit.steps(self,12 if id == "white_leash" else 2)
			if not t.check(is_instance_valid(c) and c.coat>0.0 and c.pets.size()==1 and c.pets[0].waiting
					and not marks.has("blocked") and not marks.has("snapped") and applied.is_empty(),"the companion stays live until the strike"):
				await shut(d)
				return
		elif id=="springpost" and not stray:
			_arc_stance(me,approach)
		else:
			me.teleport(approach,true)
		await Kit.steps(self, 3)
		var before: int = beast.visual.cell_count()
		me.untouchable = false
		if stray:
			t.check(d.strike_at(d.player() + UP * 2.0, "earth", 0.4), "falling debris")
		else:
			d.strike(beast, "earth", 0.4)
		d.yard.hits.drain()
		var consumed := marks.has("shed")
		if id=="lucky_prop" and marks.has("burst_coat"):
			# PropDrive stores the true incoming direction for the next physics step.
			consumed = is_instance_valid(c.actor) and c.actor.cast_id==c.cast_id and c.actor.source==me and c.actor.get_meta(&"rolled_receipt","")=="animation+chaos" and c.actor.coat<=0.0 and not c.actor._answer.is_empty()
			print("PROP_QUEUED ",id," stray=",stray," consumed=",consumed," reentry=",not applied.is_empty())
		t.check(consumed and c.coat <= 0.0 and applied.is_empty(), "no re-entry from the hit queue")
		if stray:
			await Kit.steps(self, 22)
			t.check(applied.is_empty() and not marks.has("returned"), "never choose a nearby bystander")
		else:
			t.check(await until(HZ, func(): return not is_instance_valid(beast) or not beast.alive or beast.visual.cell_count() < before), "the attacking beast loses cells")
			# A room lands the wound first. A queued coat reads the receipt
			# in its next physics step. Check the full list after that step,
			# including any duplicate callbacks, independent of frame pacing.
			# A reply that travels (a rolling heap) is still under way when something else has already cost him a cell.
			await until(HZ, func(): return not applied.is_empty())
			await Kit.steps(self, 4)
			var detail := "%s target=%d bodies=%s marks=%s" % [id, target, applied, marks.keys()]
			if is_instance_valid(beast):
				detail += " trial=%d cells=%d alive=%s part=%s cause=%s" % [beast.last_spell_id,
					before - beast.visual.cell_count(), beast.alive, beast.last_part, beast.memory.get("died", "")]
			print("COAT_REPLY ", detail)
			t.check(applied == [target] and marks.get("returned") == target and marks.get("pressure") == target,
				"one reply to the real attacker, " + detail)
	await shut(d)

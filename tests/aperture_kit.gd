extends "res://tests/measure_kit.gd"


func aperture_bot(pair: String) -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.6, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
		var eyes := BotEyes.new(0.0)
		t.check(eyes.see(m.court, m.inputs[1], 10.0).is_empty(), "reaction gap")
		var foe: Dictionary = eyes.see(m.court, m.inputs[1], 10.0 + eyes.reaction_s).get("foe", {})
		if t.check(foe.has("drawing") and foe.has("ward"), "actual delayed snapshot"):
			var axis := ((foe.pos as Vector3) - (me.pos as Vector3)).normalized()
			foe.merge({"airborne": false, "vel": Vector3.ZERO, "ward":false, "drawing":false, "down":false}, true)
			var expanding := pair == "lightning+size"
			var offer := func() -> String:
				for row: Dictionary in m.bot._pairs.reasons(me, foe):
					if row.pair == pair:
						return row.form
				return ""
			foe.pos = me.pos + axis * 8.6
			t.eq(offer.call(), "bolt", "do not offer short cones at distance")
			foe.ward = true
			t.eq(offer.call(), "", "do not spend a paid shot into the pane")
			foe.ward = false
			foe.pos = me.pos + axis * 5.1
			t.eq(offer.call(), "beam", "a near still target")
			foe.vel = axis * 4.1
			t.eq(offer.call(), "rune" if pair == "size+lightning" else "wall", "catch his next footfall")
			foe.airborne = true
			t.eq(offer.call(), "", "he is off the floor")
			foe.airborne = false
			foe.pos = me.pos + axis * 2.16
			t.eq(offer.call(), "nova" if expanding else "burst", "commit to the near answer")
			foe.ward = true
			t.eq(offer.call(), "", "even at short range stop at a ward")
	await Kit.close(self,m)


func moving_aperture(id: String, order: String) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m,5.0 if id=="clapstones" else 5.6,5.93 if id=="clapstones" else (2.6 if id=="sprite" else 5.0))
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,order)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[id],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[id],"bolt",0.24,first))
	if t.check(ci.charged(),"a real Bolt is waiting"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.53)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"actual motion at release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,id,"bolt"):
			var notes: Dictionary = c.told
			var actor := c.get_instance_id()
			var given: Dictionary = c._given if id in ["scaled_awake","thorn_ball","water_hammer","clapstones","seam_roots","root_jack"] else {}
			var limit: float = c.budget if id in ["scaled_awake","thorn_ball","water_hammer","clapstones","seam_roots","root_jack"] else 0.0
			var travel := ceili(HZ*Tuning.f("combo.beasts.bite_time")) if id=="feral_shock" else HZ
			t.check(await until(travel,func():return not hits.is_empty()),"intercept the advancing rival")
			if id=="feral_shock":
				print("FERAL_INTERCEPT ",notes.keys())
				t.check(notes.has("crawl") and notes.has("bite") and notes.get("pressure")==f.get_instance_id(),"the runner closed on this rival")
			await Kit.steps(self,HZ/2)
			if id in ["seam_roots","root_jack"]:
				# These roots record the actual struck limb, not a pressure marker.
				# Same-cast blows to the same shin merge in HitQueue.
				var marker := "rock_hit" if id=="seam_roots" else "levered"
				var limb := notes.get(marker) as VoxelPart
				var spent := float(given.get(f.get_instance_id(),0.0))
				var delivered := 0.0
				var limbs := []
				var primary := 0
				for row: Dictionary in hits:
					var h: HitEvent = row.h
					var hit_part: VoxelPart = row.part
					t.check(hit_part.fighter==f and h.caster_id==0 and h.momentum()>0.0 and not h.can_sever
							and hit_part not in limbs,"one physical hit per limb on this moving rival")
					limbs.append(hit_part)
					delivered += h.momentum()
					if hit_part==limb:
						primary += 1
						t.eq(h.school,"earth" if id=="seam_roots" else "nature","native impact school")
					else:
						t.check(id=="root_jack" and h.school=="earth" and hit_part in RuneTrap.shins_of(f),
								"only the other ankle may receive the follow-through")
				t.check(primary==1 and notes.get("paid_off")==f and (hits.size()==1 if id=="seam_roots" else notes.get("knot")==f),
						"one paid root contact on this advancing rival: "+str([hits.size(),notes.keys()]))
				t.check(delivered>0.0 and delivered<=spent+0.001 and spent<=limit+0.001,
						"the root and its payload share one paid budget")
			elif id in ["water_hammer","clapstones"]:
				if t.check(hits.size()==2 and notes.get("pressure")==f.get_instance_id(),
						"both paid contacts on the advancing rival: "+str([hits.size(),notes.keys()])):
					var first_hit: HitEvent = hits[0].h
					var second_hit: HitEvent = hits[1].h
					var sum_j := first_hit.momentum()+second_hit.momentum()
					var total_j := float(given.get(f.get_instance_id(),0.0))
					t.check(first_hit!=second_hit and first_hit.caster_id==0 and second_hit.caster_id==0
							and hits[0].part.fighter==f and hits[1].part.fighter==f,"same moving target and paid hand")
					t.check(sum_j>0.0 and sum_j<=limit+0.001 and absf(sum_j-total_j)<0.001,"one measured budget")
					if id=="water_hammer":
						t.check(first_hit.school=="water" and second_hit.school=="sound" and second_hit.velocity.y>0.0
								and hits[0].part==notes.get("washed") and hits[1].part==notes.get("soles"),
								"the jet reaches this body before the jolt through its feet")
					else:
						t.check(first_hit.get_meta(&"clap_side",-1)==0 and second_hit.get_meta(&"clap_side",-1)==1
								and hits[0].part==hits[1].part and hits[0].part==notes.get("clapped")
								and first_hit.point.distance_to(second_hit.point)>0.05
								and (first_hit.velocity*first_hit.mass_kg+second_hit.velocity*second_hit.mass_kg).length()<0.01,
								"the opposing faces close together on one moving limb")
			elif id=="thorn_ball":
				# The root prong and the animal contact the moving target separately.
				if t.check(hits.size()==2, "one root and one rolling bite, got %d hits %s" % [hits.size(),notes.keys()]):
					var prong: HitEvent = hits[0].h
					var bite: HitEvent = hits[1].h
					t.check(prong.kind=="blunt" and prong.school=="nature" and prong.velocity.y>0.0
							and hits[0].part==notes.get("sprout"), "this sprout lifts the moving shin")
					t.check(bite!=prong and bite.kind=="cut" and bite.school=="beasts"
							and hits[1].part==notes.get("bite") and notes.get("pressure")==f.get_instance_id(),
							"the rolling hunter cuts the same rival")
					var spent := float(given.get(f.get_instance_id(),0.0))
					t.check(spent>0.0 and spent<=limit+0.001 and prong.momentum()+bite.momentum()<=limit+0.001,
							"prong and rolling hunter spend one cast budget")
			elif id=="scaled_awake":
				# The bead strikes first. A separate awakened body must
				# pay for its cut from this same cast's remaining impulse.
				if t.check(hits.size()==2, "exactly one bead and one hunter cut on the moving rival"):
					var bead: HitEvent = hits[0].h
					var bite: HitEvent = hits[1].h
					t.check(bead.get_meta(&"transmute_owner",0)==actor and bead.school=="alchemy"
							and notes.get("contact")==hits[0].part, "the moving target took this bead")
					t.check(bite!=bead and bite.kind=="cut" and bite.school=="beasts" and notes.get("awake",0)>0
							and notes.get("bite")==hits[1].part and notes.get("pressure")==f.get_instance_id(),
							"this awakened hunter bit the same rival")
					var spent := float(given.get(f.get_instance_id(),0.0))
					t.check(spent>0.0 and spent<=limit+0.001, "the two hits share one cast budget")
			else:
				t.check(notes.has("pressure") and hits.size()==1,"one hit on this moving body")
	await Kit.close(self,m)


func cancel_shot(id: String, order: String) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m,8.16,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,order)
	var c := await cast_pair(m,BOOK[id],"bolt",f.torso.global_position)
	if windy_paid(c,id,"bolt") and t.check(c.thrown.size()==1,"one physical carrier"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		t.check(p.in_flight(),"real flight")
		pairs_of(m).touch("earth","bolt",p.pos)
		await Kit.steps(self,HZ)
		t.check(not p.in_flight() and marks.has("grounded") and hits.is_empty(),"earth actually stopped the shot")
	await Kit.close(self,m)

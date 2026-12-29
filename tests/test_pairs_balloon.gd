extends "res://tests/size_wind_kit.gd"
const ID := "balloon"
const ORDER := "size+levitation"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"all endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_bot_opportunities_and_team() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.7,5.0)
	if t.check(await until(HZ,func(): return m.bot._pairs != null),"bot book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position,"slot":0,"vel":Vector3.ZERO,
			"airborne":false,"down":false,"drawing":false,"ward":false}
		var plain := {"symbols":["square"],"ending":"rune"}
		var picked := false
		for i in 48:
			var plan: Dictionary = m.bot._pairs.attack(me,foe,BOOK[ID],plain)
			if plan.symbols == BOOK[ID] and plan.ending == "bolt":
				picked = true
				break
		t.check(picked,"the actual attack chooser selects Size before Levitation")
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair == ORDER:
					return row.form
			return ""
		foe.pos = me.pos + Vector3.LEFT*5.1
		t.eq(offer.call(),"","leave a quiet lane for Hanging Lens")
		foe.drawing = true
		t.eq(offer.call(),"beam","lift the stationary pen")
		foe.drawing = false
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","intercept a running target")
		foe.airborne = true
		t.eq(offer.call(),"","no wall on a jumper")
		foe.airborne = false
		foe.pos = me.pos + Vector3.LEFT*2.16
		t.eq(offer.call(),"burst","punish a rush")
		foe.ward = true
		t.eq(offer.call(),"","do not spend into a Ward")
	await Kit.close(self,m)


func test_first_release_and_wall_profile() -> void:
	await noisy_bolts([ID])
	await distinct_walls([ID,"hanging_lens"])


func test_paid_growth_reverse_and_restoration() -> void:
	for back in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,10.4,5.0)
		var f := m.wizard(1).f
		var at := f.torso.global_position
		var mass := f.torso.mass
		var c := await small_cast(m,ID,at) if back else await cast_pair(m,BOOK[ID],"bolt",at)
		if windy_paid(c,ID,"bolt") and t.check(c.thrown.size() == 1,"single shell"):
			var p: SolidPieces.Piece = c.thrown[0]
			var start := Vector2(p.radius,p.mass_kg)
			c.quiet = true
			var shell: Array = c._picture(0.1,0.0,p.get_meta(&"waxing_lens"))
			t.check(shell.size() > 20 and shell == c._picture(0.7,0.0,p.get_meta(&"waxing_lens")),"reduced motion keeps the faceted silhouette still")
			var notes: Dictionary = c.told
			await Kit.steps(self,24)
			t.check(p.in_flight() and c.reverse == back and (p.radius < start.x and p.mass_kg < start.y if back else p.radius > start.x and p.mass_kg > start.y),"radius and physical mass follow polarity")
			if t.check(await until(HZ,func(): return notes.has("inflated")),"actual paid hit inflates"):
				var y := f.torso.global_position.y
				var cubes := []
				c.paint(cubes)
				t.check(cubes.size() > shell.size(),"visible seams and bobbing hat on the affected body")
				var step := Tuning.f("size.payload_step_down" if back else "size.payload_step_up")
				t.check(notes.inflated == f.get_instance_id() and is_equal_approx(f.torso.get_meta(&"measure_bulk",0.0),step),"single signed size step")
				t.check(f.torso.mass < mass if back else f.torso.mass > mass,"limb load changed")
				var expiry: float = RuneTrap._cc_until[f.get_instance_id()]
				await Kit.steps(self,48)
				var rise := f.torso.global_position.y - y
				print("BALLOON reverse=",back," rise=",rise," mass=",mass," -> ",f.torso.mass," notes=",notes.keys())
				t.check(rise > 0.15 and rise <= Tuning.f("levitation.max_drift_m"),"physical controlled ascent")
				t.check(await until(HZ*2,func(): return notes.has("popped")),"natural pop")
				t.check(not f.has_meta(&"measure_owner") and is_equal_approx(f.torso.mass,mass) and not f.torso.has_meta(&"measure_bulk"),"load restored")
				t.eq(RuneTrap._cc_until[f.get_instance_id()],expiry,"no control renewal")
		await Kit.close(self,m)


func test_push_gust_cut_and_counters() -> void:
	for stop: String in ["cut","gravity","size","retire"]:
		var m := await duel()
		await lane(m,5.6,5.0)
		var f := m.wizard(1).f
		var mass := f.torso.mass
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func(): return notes.has("inflated")),"lift before "+stop):
				await Kit.steps(self,24)
				var before := Knockback.com_velocity(f)
				var at := f.torso.global_position
				var d := Vector3.FORWARD
				Knockback.push_only(f,Knockback.body_mass(f)/Knockback.school_k("air"),d,at,"air")
				pairs_of(m).touch("air","bolt",at,0.0,at-d)
				var boost := float(notes.get("bob_mps",0.0))
				await Kit.steps(self,2)
				t.check(boost > 0 and notes.get("bob_mps") == boost and (Knockback.com_velocity(f)-before).dot(d) > 0.04,"one bounded boost for push plus air")
				pairs_of(m).touch("air","bolt",f.torso.global_position)
				await Kit.steps(self,2)
				t.check(float(notes.get("bob_mps",0.0)) > boost and float(notes.get("bob_mps",0.0)) <= Tuning.f("combo.max_push"),"a later gust moves him again")
				var spent := float(notes.get("bob_mps",0.0))
				c.gust(f.torso.global_position,1.0)
				await Kit.steps(self,2)
				t.check(float(notes.get("bob_mps",0.0)) > spent,"direct fan also fills the balloon")
				at = f.torso.global_position
				pairs_of(m).touch("earth","cut",at,200.0)
				pairs_of(m).touch("blades","bolt",at)
				t.check(f.has_meta(&"measure_owner"),"neither hard contact nor a blade notification is a wound")
				if stop == "cut":
					var part: VoxelPart = f.by_name.forearmL
					var h := HitEvent.new()
					h.school = "ice"
					h.kind = "cut"
					h.caster_id = 0
					h.point = part.global_position
					h.velocity = part.global_basis.x.normalized()*22.0
					h.mass_kg = 26.0/22.0
					SpellHits.set_edge(h,part.global_basis.z.normalized())
					var count := part.alive_count
					m.court.hits.push(h,f,part,26.0,h.point,807,h.velocity.normalized())
					m.court.hits.drain()
					t.check(part.alive_count < count and notes.has("cut"),"actual queue cut reaches flesh")
				elif stop == "retire":
					c.retire()
				else:
					pairs_of(m).touch(stop,"bolt",at)
				t.check(notes.has("restored") and not f.has_meta(&"measure_owner") and is_equal_approx(f.torso.mass,mass),"release on "+stop)
				t.check(not RuneTrap.claim_control(f,0.1),"popping leaves shared immunity intact")
		await Kit.close(self,m)


func test_immune_target_takes_only_the_paid_contact() -> void:
	var m := await duel()
	await lane(m,5.5,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(RuneTrap.claim_control(f,0.1),"prior control"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func(): return notes.has("paid_off")),"ordinary paid hit")
		t.check(not notes.has("inflated") and not f.has_meta(&"measure_owner"),"no second control")
	await Kit.close(self,m)


func test_imbue_escape_and_held_release() -> void:
	for form: String in ["imbue","beam"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,5.0,5.0)
		var f := m.wizard(0 if form == "imbue" else 1).f
		var c := await cast_pair(m,BOOK[ID],form,m.wizard(1).f.torso.global_position,0.16 if form == "imbue" else 0.23)
		if windy_paid(c,ID,form):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func(): return notes.has("inflated")),"wearer or lane target lifts"):
				var y := f.torso.global_position.y
				await Kit.steps(self,38)
				t.check(f.torso.global_position.y > y + 0.1 and notes.inflated == f.get_instance_id(),"real ascent")
				if form == "beam":
					t.check(m.casters[0].beam_held() and not c.jet.is_empty(),"live lane")
					m.court.caster.unpress(m.court.caster.wand_hand())
					await Kit.steps(self,4)
					t.check(c.jet.is_empty() and c.held < 0,"release closes lane")
				c.retire()
				t.check(not f.has_meta(&"measure_owner"),"retirement cleans up")
		await Kit.close(self,m)


func test_wall_cargo_and_raised_platform() -> void:
	for form: String in ["wall","raise"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,8.1,5.0)
		var at := foot_of(m.wizard(1).f)-Vector3.RIGHT*2.9
		var c := await cast_pair(m,BOOK[ID],form,at)
		if windy_paid(c,ID,form) and t.check(not c.marks.is_empty(),"real marked floor"):
			var centre: Vector3 = c.marks[c.marks.size()/2].at
			if form == "wall":
				var b := loose_chip(m,centre+UP*0.17)
				var mass := b.mass
				if t.check(await until(HZ,func(): return b.has_meta(&"ord_loose_measure")),"wall borrows a real chip"):
					await Kit.steps(self,40)
					t.check(b.global_position.y > centre.y+0.28 and b.mass > mass,"swollen debris lifted")
					c.retire()
					t.check(not b.has_meta(&"ord_loose_measure") and is_equal_approx(b.mass,mass) and b.is_in_group(&"ammo"),"chip given back")
			elif t.check(await until(HZ,func(): return c.told.has("deck")),"deck raised"):
				var b: AnimatableBody3D = c.fields[0].deck
				var cubes := []
				c.paint(cubes)
				t.check(not cubes.is_empty(),"visible deck")
				await Kit.steps(self,HZ/2)
				var hit := b.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(centre+UP*1.5,centre,VoxelPart.LAYER_WORLD))
				t.check(hit.get("collider") == b and b.global_position.y > centre.y+0.5,"real floating floor")
				pairs_of(m).touch("gravity","bolt",centre)
				await Kit.steps(self,2)
				t.check(not is_instance_valid(b),"gravity removes support")
		await Kit.close(self,m)


func test_cover_and_low_ceiling() -> void:
	for roof in [false,true]:
		var m := await duel()
		await lane(m,6.8,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if roof:
				flue_cover(m.court,f.head.global_position+UP*(f.head.half_ext.y+0.36),Vector3(4.0,0.12,3.0))
			else:
				flue_cover(m.court,m.wizard(0).tip().lerp(f.torso.global_position,0.5),Vector3(0.18,3.0,3.0))
			await Kit.steps(self,HZ)
			if roof:
				t.check(notes.has("inflated") and notes.has("roof") and notes.has("popped"),"impact below a low ceiling ends the lift")
			else:
				t.check(not notes.has("pressure") and not notes.has("inflated"),"nearer solid intercepts the shell")
			t.check(f.alive and not f.has_meta(&"measure_owner"),"no stranded body")
		await Kit.close(self,m)


func test_director_receipt_and_change_of_side() -> void:
	for allied in [false,true]:
		var d := await room("alchemy_toad")
		d.caster.draw_then_aim = true
		var a: Creature = d.active[0]
		var origin := a.pos()
		var skin := a.visual.scale
		var w := _watch_sweep(pairs_in(d),d.caster,a,ID,"bolt")
		var receipts := []
		d.impact_landed.connect(func(_h: HitEvent, body: Creature, p: VoxelPart, result: Dictionary, trial: int):
			if body == a and trial == w.trial and trial > 0 and p.fighter == a and not result.is_empty():
				receipts.append(not w.affected and not a.has_meta(&"measure_owner"))
				if allied:
					a.memory.summoner = d.caster.wizard.f.slot)
		var c := await cast_at(d,a,BOOK[ID])
		if _paid_sweep(w,d.caster,c,ID) and t.check(_story_receipt(c,ID,"bolt") and d.projectiles.event_for(w.trial) == c.ev,"exact enrolled stroke"):
			var notes: Dictionary = c.told
			t.check((a.pos()-origin).slide(UP).length() > 0.01,"moving before impact")
			t.check(await until(HZ,func(): return not receipts.is_empty()),"real trial receipt")
			await Kit.steps(self,5)
			t.check(receipts == [true] and a.visual.cell_count() < w.before,"damage before rider")
			if allied:
				t.check(not w.affected and not notes.has("inflated"),"new ally has no rider")
			else:
				t.check(w.affected and notes.get("inflated") == w.target and a.visual.scale.x > skin.x,"the same creature grows")
				a.memory.summoner = d.caster.wizard.f.slot
				await Kit.steps(self,3)
			t.check(not a.has_meta(&"measure_owner") and not a.visual.has_meta(&"measure_pose_scale") and a.visual.scale.is_equal_approx(skin),"skin and ownership restored")
			a.memory.erase("summoner")
		await shut(d)


func test_raise_supports_the_casting_wizard() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.1,5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"raise",foot_of(m.wizard(1).f)-Vector3.RIGHT*2.9)
	if windy_paid(c,ID,"raise") and t.check(not c.marks.is_empty(),"Raise marked"):
		var base: Vector3 = c.marks[0].at
		f.teleport(base,true)
		await Kit.steps(self,45)
		var y := f.torso.global_position.y
		await Kit.steps(self,HZ)
		print("BALLOON deck rider rise=",f.torso.global_position.y-y)
		t.check(c.told.has("deck") and f.torso.global_position.y > y+0.35,"caster rides the physical platform")
		await Kit.steps(self,HZ*2)
		t.check(f.alive and f.torso.global_position.y < y+0.3,"safe landing")
	await Kit.close(self,m)


func test_rejected_shell_cannot_float_a_body() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.21,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size() == 1,"one shell"):
		var piece: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		var waiting: Dictionary = c._measure_hits.waiting
		var contact := {}
		m.court.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary):
			if p == piece and hit.get("fighter") == f and waiting.size() == 1:
				contact["h"] = waiting.keys()[0]
				f.untouchable = true)
		m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, _part: VoxelPart, res: Dictionary):
			if body == f and contact.get("h") == h:
				contact["denied"] = res.is_empty() or res.get("blocked",false))
		t.check(await until(HZ,func(): return contact.get("denied",false)),"queue refused this same swept hit")
		f.untouchable = false
		await Kit.steps(self,5)
		t.check(waiting.is_empty() and not notes.has("pressure") and not notes.has("inflated") and not f.has_meta(&"measure_owner"),"no rider on a refused hit")
	await Kit.close(self,m)

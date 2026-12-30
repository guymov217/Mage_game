extends "res://tests/clutter_kit.gd"
const ID := "iron_coat"
const ORDER := "animation+alchemy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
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


func test_actual_moving_target() -> void:
	await _moving(ID,ORDER)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_real_body_contact_in_a_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==who),"physical contact on a live toad")
	await shut(d)


const Magnet := preload("res://scripts/duel/pairs/iron_sense.gd")
const Arc := preload("res://scripts/duel/pairs/plate_arc.gd")
const Pulse := preload("res://scripts/duel/pairs/pulse_arc.gd")


func test_paid_charge_makes_a_real_conductor_and_tearing_cells_releases_exact_kilos() -> void:
	var m := await duel()
	await lane(m,5.63,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	t.check(Magnet.armour(f)==null and Arc.plate(f)==null,"cloth alone is not plate")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("mail")),"the paid impact settled before dressing"):
			var q: Dictionary = c.panels[f.get_instance_id()]
			var p: VoxelPart = q.p
			var before := p.mass
			var carried := f.carried_kg()
			var load_kg: float = q.kg
			t.check(notes.has("lifted") and hits.size()==1 and _slots(m,0)==0,"one prop impact without a summon")
			t.check(Magnet.armour(f)==p and Arc.plate(f)==p and Pulse.conductive(c,f),"a real magnet and both arc readers agree")
			var holes := PackedInt32Array(q.live.keys())
			t.check(q.cloth.open_all(holes)>0,"the plated cloth is torn away")
			t.check(Magnet.armour(f)==null and Arc.plate(f)==null and not c.iron_wet(f),"no stale path even before advance")
			await Kit.steps(self,2)
			t.check(is_equal_approx(before-p.mass,load_kg) and is_equal_approx(carried-f.carried_kg(),load_kg),"only the extra load was removed")
	await Kit.close(self,m)


func test_partial_robe_tear_preserves_only_the_surviving_iron_cells() -> void:
	var m := await duel()
	await lane(m,5.77,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f) and _bare_loadout(m.wizard(0).f),"original wizard robes")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var uid := f.get_instance_id()
		if t.check(await until(HZ*2,func():return notes.get("mail",0)==uid) and c.panels.has(uid),"paid charge reached live cloth"):
			var q: Dictionary = c.panels[uid]
			var p: VoxelPart = q.p
			var count: int = q.live.size()
			t.check(hits.size()==1 and hits[0].part==p and hits[0].h.momentum()>0.0 and notes.has("lifted"),"a physical prop hit this wearer once")
			if t.check(q.cell.is_empty() and q.f==f and p.fighter==f and q.cloth==ClothLayer.surface(p,false) and is_instance_valid(q.cloth) and count>1 and count<=int(c.cfg.mail_cells),"local patch on the actual surviving robe"):
				var before := p.mass
				var total: float = q.kg
				var each: float = q.each
				var hole := int(q.live.keys()[0])
				t.check(each>0.0 and is_equal_approx(total,each*count) and q.cloth.open_all(PackedInt32Array([hole]),false)==1,"one iron-covered cloth cell torn away")
				await Kit.steps(self,2)
				t.check(q.live.size()==count-1 and not q.live.has(hole) and is_equal_approx(before-p.mass,each) and is_equal_approx(c.mail_load(f),total-each),"only surviving iron cells retain their load")
				t.check(c.iron_part(f)==p and Magnet.armour(f)==p and Arc.plate(f)==p,"remaining mail still conducts")
				pairs_of(m).alchemy_contact(p.to_global(q.lp))
				t.check(c.iron_part(f)==null and c.mail_load(f)==0.0 and not f.has_meta(&"ord_iron_coat") and not c.panels.has(uid),"reversal clears the remaining lease")
				t.check(is_equal_approx(before-p.mass,total) and q.cloth.opened(hole) and _bare_loadout(f) and hits.size()==1,"no repaired hole, extra weight, armor or second hit")
	await Kit.close(self,m)


func test_coat_stops_a_light_edge_then_reverse_glyph_takes_the_metal_off() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.31,5.0)
	var f := m.wizard(0).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue") and t.check(c.panels.has(f.get_instance_id()),"a real prop supplied mail"):
		var q: Dictionary = c.panels[f.get_instance_id()]
		var p: VoxelPart = q.p
		var before := p.mass
		var kg: float = q.kg
		t.check(q.cell.is_empty() and q.own and p==f.torso and _bare_loadout(f) and not f.has_meta(&"ord_iron_lift_coat"),"charged cloth only, independent of Iron Lift")
		# Start outside the body and aim at an unobstructed patch on the
		# chest. The ordinary SolidPieces sweep and hit queue must agree.
		var enemy := m.wizard(1).f
		var best := INF
		var origin := Vector3.INF
		var target := Vector3.INF
		var world := p.get_world_3d().direct_space_state
		var tested := 0
		var reached := 0
		for cell: int in q.live:
			if not c._solid(q,cell):
				continue
			var lp: Vector3 = q.live[cell]
			var site := p.to_global(lp)
			# The selected real garment patch is not necessarily on the
			# front face. Approach the actual nearest exposed voxel.
			for outward: Vector3 in [lp.normalized(),Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT,Vector3.UP,Vector3.DOWN]:
				if lp.dot(outward)<=0.0:
					continue
				tested += 1
				var away := (p.global_basis*outward).normalized()
				var start := site+away*0.57
				var ray := PhysicsRayQueryParameters3D.create(start,site-away*0.33,VoxelPart.LAYER_BODY|VoxelPart.LAYER_WORLD)
				ray.hit_from_inside = true
				var first: Dictionary = world.intersect_ray(ray)
				if first.is_empty() and not p.voxels_within(lp,0.08*f.S,1).is_empty() and not origin.is_finite():
					# The projectile also probes exposed living voxels between hull shapes.
					origin = start
					target = site
				if first.get("collider")!=p:
					continue
				reached += 1
				var surface: Vector3 = first.position
				var normal: Vector3 = first.normal
				var score := site.distance_to(surface)+0.04*(1.0-normal.dot(away))
				if score<best and normal.dot(away)>0.56 and start.distance_to(surface)>0.22:
					best = score
					origin = start
					target = site
		print("IRON_AIM torso=",p.half_ext," test=",tested," reached=",reached," closest=",best," radius=",0.095*f.S," first=",q.live.values()[0])
		if not t.check(origin.is_finite() and target.is_finite(),"open approach to the live mail"):
			await Kit.close(self,m)
			return
		var contacts := []
		var blows := []
		var original: int = c.cast_id
		m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, struck_part: VoxelPart, result: Dictionary) -> void:
			if body==f and h.caster_id==enemy.slot and h.school=="blades" and h.kind=="cut":
				blows.append({"part":struck_part,"point":h.point,"J":h.momentum(),"result":result}))
		var edge: SolidPieces.Piece = m.court.solid.spawn({"mat":"blade_fragment","cast":914917,"school":"blades","form":"bolt",
			"caster":enemy,"pos":origin,"vel":origin.direction_to(target)*25.7,"mass_kg":0.10,"size_m":0.039,
			"g":0.0,"draw":false,"can_sever":false,"on_contact":func(piece: SolidPieces.Piece,info: Dictionary):
				if info.first:
					contacts.append({"id":piece.id,"part":info.part,"at":info.at,"J":info.J})})
		var arrived: bool = await until(HZ/3,func():return not blows.is_empty())
		print("IRON_EDGE physical ",contacts," applied ",blows," cast ",original)
		t.check(arrived and contacts.size()==1 and contacts[0].id==edge.id and contacts[0].part==p
			and contacts[0].J>0.0 and blows.size()==1 and blows[0].part==p and blows[0].point.distance_to(contacts[0].at)<0.05
			and blows[0].J>0.0 and blows[0].J<=float(c.cfg.soft_J) and c.told.get("glance")==p
			and blows[0].result.get("iron_coat",false) and blows[0].result.get("stopped",false),
			"light edge turned against the actual mail")
		pairs_of(m).alchemy_contact(p.global_position)
		t.check(is_equal_approx(before-p.mass,kg) and not c.iron_wet(f) and not f.has_meta(&"ord_iron_coat"),"counter restores exactly one load")
		c.unmake(p.global_position,1.1)
		t.check(is_equal_approx(before-p.mass,kg),"counter is idempotent")
	await Kit.close(self,m)


func test_empty_yard_gives_no_mail_and_allied_charges_never_iron_or_injure() -> void:
	for answer: String in ["empty","friend"]:
		if "--diag-cases-only" in OS.get_cmdline_user_args() and OS.get_environment("ORDAN_EV_REPAIR")=="1":
			if answer!="empty":
				continue
			print("EV_ONLY iron_coat/empty")
		var m := await lab_match(BOOK[ID]) if answer=="empty" else await duel()
		await lane(m,5.81,5.0)
		var f := m.wizard(1).f
		var me := m.wizard(0).f
		if answer=="empty":
			await _no_chairs(m,me.torso.global_position)
		else:
			for player: Fighter in [me,f]:
				player.set_meta(&"duel_players",4)
				player.set_meta(&"duel_side",0)
		var hits := gravity_hits(m,f,ORDER)
		var n := _voxels(f)
		var form := "imbue" if answer=="empty" else "bolt"
		var c := await cast_pair(m,BOOK[ID],form,f.torso.global_position)
		if windy_paid(c,ID,form):
			var notes: Dictionary = c.told
			await Kit.steps(self,HZ)
			t.check(notes.has("no_prop" if answer=="empty" else "lifted"),"the decision used real stock")
			t.check(hits.is_empty() and not notes.has("mail") and not f.has_meta(&"ord_iron_coat") and not me.has_meta(&"ord_iron_coat") and n==_voxels(f),"no unpaid armour or friendly impact")
		await Kit.close(self,m)


func test_a_hostile_patch_loses_its_pull_and_mass_on_a_real_side_change() -> void:
	var m := await duel()
	await lane(m,5.77,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("mail")),"paid iron wrap"):
			var q: Dictionary = c.panels[f.get_instance_id()]
			var p: VoxelPart = q.p
			var before := p.mass
			var load_kg: float = q.kg
			t.check(load_kg>0.0 and c.iron_part(f)==p,"pressure on the exact struck part")
			for player: Fighter in [me,f]:
				player.set_meta(&"duel_players",4)
				player.set_meta(&"duel_side",0)
			t.check(c.iron_part(f)==null and c.mail_load(f)==0.0 and not c.turn_edge(f,p,q.lp,0.1),"no magnetic, carried or cutting lease survives allegiance")
			await Kit.steps(self,2)
			t.check(not f.has_meta(&"ord_iron_coat") and is_equal_approx(before-p.mass,load_kg),"the single added mass was released")
	await Kit.close(self,m)


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	var cells := f.armor_cells(f.by_name.keys())
	if cells.all!=0 or cells.on!=0:
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true

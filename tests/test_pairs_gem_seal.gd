extends "res://tests/dark_floor_kit.gd"
const ID := "gem_seal"
const ORDER := "alchemy+arcane"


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
	await moving_aperture(ID,ORDER)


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
		t.eq(offer.call(),"wall","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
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


func _knock_on(f: Fighter,p: VoxelPart,kind: String,j: float) -> Dictionary:
	var at := p.to_global(Vector3.BACK*p.half_ext.z)
	return f.apply_hit(p,{"type":kind,"point":at,"dir":-p.global_basis.z.normalized(),"axis":p.global_basis.x.normalized(),"impulse":j,"hardness":0.64,"sharpness":0.83,"nosever":true,"bone_safe":true})


func test_lob_deflects_a_direct_cut_then_a_real_heavy_blow_cracks_the_piece() -> void:
	var m := await duel()
	await lane(m,5.87,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("sealed")),"the bead hardened a real exposed section"):
			var p: VoxelPart = notes.sealed
			var hp := p.hp
			var res := _knock_on(f,p,"edge",3.17)
			t.check(hits.size()==1 and notes.get("pressure")==f.get_instance_id(),"one small physical shove despite the defensive contact")
			t.check(res.get("armor_mat","")=="emerald" and notes.has("glanced") and hp==p.hp,"a light edge glanced off this exact piece")
			t.check(not p.has_meta(&"ord_lens"),"the reverse order produces no amplified hit")
			_knock_on(f,p,"blunt",11.3)
			t.check(notes.has("cracked") and not p.has_meta(&"transmute_locked"),"a heavy blunt blow broke the gem")
	await Kit.close(self,m)


# Historical method names keep the gate inventory stable. A wizard wears
# cosmetics only. The seal must belong to the contact, never the garment.
func _wardrobe(f: Fighter) -> Array:
	var records := []
	for p: VoxelPart in f.parts:
		for ad: Dictionary in p.get_meta(&"armor",[]):
			records.append([p.get_instance_id(),ad.id,ad.mat,ad.alive,ad.node.get_instance_id() if is_instance_valid(ad.node) else 0])
	return records


func _unchanged(f: Fighter,records: Array) -> bool:
	if not is_zero_approx(f.armor_weight()) or _wardrobe(f)!=records:
		return false
	for p: VoxelPart in f.parts:
		for ad: Dictionary in p.get_meta(&"armor",[]):
			if not Fighter._cosmetic(ad.id) or ad.mat=="emerald" or ad.has("forge_owner") or ad.has("transmute_locked"):
				return false
	return true


func _surface(c: Node,f: Fighter,p: VoxelPart,records: Array) -> bool:
	var q: Dictionary = c.gems.get(p.get_instance_id(),{})
	return q.get("p")==p and p.fighter==f and q.f==f and q.cell.is_empty() and q.base=="" and c.told.get("whole",true)==false and c._live_gem(q) and _unchanged(f,records)


func test_ally_plate_keeps_its_true_identity_through_reverse_and_space() -> void:
	var m := await duel()
	await lane(m,6.08,5.0)
	var f := m.wizard(1).f
	var wardrobe := _wardrobe(f)
	t.check(_unchanged(f,wardrobe) and _unchanged(m.wizard(0).f,_wardrobe(m.wizard(0).f)),"both ordinary wizards have zero physical armor")
	for body: Fighter in [m.wizard(0).f,f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var before := _voxels(f)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("sealed")),"one real exposed ally surface was selected"):
			var p: VoxelPart = notes.sealed
			if t.check(_surface(c,f,p,wardrobe),"the spell facet has no clothing cell or material"):
				var id := p.get_instance_id()
				var a: Vector3 = p.to_global(c.gems[id].lp)
				t.check(hits.is_empty() and before==_voxels(f),"the ally was neither struck nor wounded")
				pairs_of(m).alchemy_contact(a)
				t.check(_surface(c,f,p,wardrobe),"reverse alchemy cannot move the bound spell or touch the costume")
				pairs_of(m).touch("space","bolt",a)
				t.check(notes.get("unbound")==id and not c.gems.has(id) and not p.has_meta(&"transmute_locked") and _unchanged(f,wardrobe),"Space released the same surface without changing clothing")
	await Kit.close(self,m)


func _cover(m: DuelMatch,f: Fighter) -> Breakable:
	var hull := BoxShape3D.new()
	hull.size = Vector3(0.49,2.46,2.32)
	var b := Breakable.make(m.court,"ac_low_wall","stone",foot_of(f)+Vector3.LEFT*1.78,0.0,hull,UP*1.23,[],{},false)
	b.has_chunk_model = false
	b.litres_total = 7.6
	return b


func test_cover_keeps_real_health_on_light_knocks_and_spends_it_on_a_heavy_one() -> void:
	var m := await duel()
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	var b := _cover(m,f)
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",b.global_position+UP*1.12)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.get("cover")==b),"the targeted real breakable owns the seal"):
			t.check(c.source==m.wizard(0).f and c.blocks.get(b.get_instance_id(),{}).get("b")==b and b.get_meta(&"transmute_locked",false)==c and not notes.has("cracked") and b.hp<b.hp_max,"the paid bead spent its real impulse before sealing that surviving block")
			var initial := b.hp
			t.check(c.defend_prop(b,3.81),"this live seal intercepts a light strike even below the masonry damage threshold")
			b.struck(b.global_position+UP,3.81,Vector3.RIGHT)
			t.check(b.hp==initial and b.has_meta(&"transmute_locked"),"a light blow was turned")
			b.struck(b.global_position+UP,15.92,Vector3.RIGHT)
			t.check((b.broken or b.hp<initial) and notes.get("cracked")==b and not b.has_meta(&"transmute_locked"),"heavy contact reaches the same cover")
	await Kit.close(self,m)


func test_a_second_bead_cannot_replace_a_locked_piece() -> void:
	var m := await duel()
	await lane(m,6.09,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("sealed")),"a green stamped surface"):
			var p: VoxelPart = notes.sealed
			var b := await cast_pair(m,BOOK["hollow_cover"],"bolt",p.global_position)
			if windy_paid(b,"hollow_cover","bolt"):
				var other: Dictionary = b.told
				t.check(await until(HZ,func():return other.has("locked_piece")),"one later transmuting bead met this locked section")
				t.check(other.get("locked_piece")==p and p.get_meta(&"transmute_locked")==c and not other.has("hatch"),"the original lock and material survived")
	await Kit.close(self,m)


func test_the_real_sealed_plate_turns_a_cut_but_replacing_it_drops_the_lease() -> void:
	var m := await duel()
	await lane(m,6.08,5.0)
	var f := m.wizard(1).f
	var wardrobe := _wardrobe(f)
	t.check(_unchanged(f,wardrobe) and _unchanged(m.wizard(0).f,_wardrobe(m.wizard(0).f)),"both ordinary wizards have zero physical armor")
	for body: Fighter in [m.wizard(0).f,f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("sealed")),"an allied wizard's actual body was sealed"):
			var p: VoxelPart = notes.sealed
			if t.check(_surface(c,f,p,wardrobe),"the spell has no armor or equipment claim"):
				var id := p.get_instance_id()
				var cut_site: Vector3 = c.gems[id].lp
				var at := p.to_global(cut_site)
				var hp := p.hp
				var edge := {"type":"edge","point":at,"dir":-p.global_basis.z.normalized(),"axis":p.global_basis.x.normalized(),"impulse":3.17,"hardness":0.64,"sharpness":0.83,"nosever":true,"bone_safe":true}
				var res := f.apply_hit(p,edge.duplicate())
				t.check(res.get("blocked",false) and res.get("armor_mat","")=="emerald" and notes.get("glanced")==p and hp==p.hp and hits.is_empty() and _surface(c,f,p,wardrobe),"the live enchantment alone turned the light cut")
				_knock_on(f,p,"blunt",11.3)
				t.check(notes.get("cracked")==p and not c.gems.has(id) and not p.has_meta(&"transmute_locked"),"the real heavy blow removes that spell")
				await Kit.steps(self,3)
				edge.point = p.to_global(cut_site)
				var bare_hit := f.apply_hit(p,edge)
				t.check(not bare_hit.get("blocked",false) and bare_hit.get("armor_mat","")!="emerald" and not p.has_meta(&"transmute_locked") and _unchanged(f,wardrobe),"the same cut has no stale protection and no garment inherits the effect")
	await Kit.close(self,m)

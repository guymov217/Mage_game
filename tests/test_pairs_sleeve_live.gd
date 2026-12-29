extends "res://tests/parade_kit.gd"
## Different from AT5's pair-versus-pair Bolt. A native Ray re-samples its
## source after the fire click. Check that actual contact path through a seal.
const CUFF_ID := "sleeve_gate"


func _cuff_hand(symbols: Array, form: String) -> Stroke:
	var pen := Guide.GuidePen.new(12)
	pen.direction = Picker.flick(symbols[-1])
	return pen.draw({"symbols":symbols,"ending":form,"size":0.21,"noise":0.16,"speed":1.12,
		"comma_s":0.55,"events":true,"hz":HZ,"screen":get_viewport().get_visible_rect().size})


func _pen_ticks(path: Stroke) -> int:
	return ceili(maxf(path.released_at,path.times[-1])*HZ)


func _cuff_charge_both(m: DuelMatch) -> void:
	# Finish both drawings together, before firing either one. The second
	# player's hand can then release inside the real, unextended opening.
	var paths := [_cuff_hand(BOOK[CUFF_ID],"bolt"),_cuff_hand(["M"],"beam")]
	var end := maxi(_pen_ticks(paths[0]),_pen_ticks(paths[1]))
	var cursors := [1,1]
	for step in range(1,end+1):
		for i in 2:
			var path: Stroke = paths[i]
			var at := step - (end-_pen_ticks(path))
			if at <= 0:
				continue
			var ci: CasterInput = m.inputs[i]
			if at == 1:
				ci.press(ci.wand_hand())
			while cursors[i] < path.size() and path.times[cursors[i]] <= float(at)/HZ:
				ci.look(path.points[cursors[i]]-path.points[cursors[i]-1])
				cursors[i] += 1
		await Kit.steps(self,1)
	for i in 2:
		var ci: CasterInput = m.inputs[i]
		ci.unpress(ci.wand_hand())
	await Kit.steps(self,4)


func _cuff_at(hand_id: int, cuff_id: int, steps: int) -> bool:
	for frame in range(steps+1):
		var hand := instance_from_id(hand_id) as Fighter
		if not is_instance_valid(hand):
			return false
		if hand.has_meta(&"ord_sleeve"):
			var linked: Variant = hand.get_meta(&"ord_sleeve")
			return is_instance_valid(linked) and linked.get_instance_id() == cuff_id
		if frame < steps:
			await Kit.steps(self,1)
	return false


func _live_reply(m: DuelMatch) -> void:
	var one: CasterInput = m.inputs[0]
	var two: CasterInput = m.inputs[1]
	var caster: Caster = m.casters[1]
	var f := caster.wizard.f
	var beam_ev: CastEvent = caster.charge.ev
	if not t.check(beam_ev.fired_at<0.0 and not beam_ev.has_meta(&"ord_sleeve_fire"),"the drawing did not choose a mouth"):
		return
	var released := []
	var spells := m.court.get_node("DuelSpells") as DuelSpells
	spells.released.connect(func(event: CastEvent, effects: Array):
		if event == beam_ev:
			released.append_array(effects))
	aim_at(m,f.torso.global_position)
	one.press(one.wand_hand())
	await Kit.steps(self,2)
	one.unpress(one.wand_hand())
	var cuff: Node = pairs_of(m).last
	if not windy_paid(cuff,CUFF_ID,"bolt"):
		return
	var cuff_id: int = cuff.get_instance_id()
	if not t.check(await _cuff_at(f.get_instance_id(),cuff_id,HZ/2), "the real hand was threaded before it replied"):
		return
	aim_at(m,m.wizard(0).f.torso.global_position,1)
	two.press(two.wand_hand())
	await Kit.steps(self,10)
	if not t.check(released.size()==1 and released[0] is BeamFx and caster.beam_held() and caster.last_event==beam_ev \
			and beam_ev.spec.subject=="fire" and beam_ev.spec.payload.is_empty() and beam_ev.spec.form=="beam" \
			and beam_ev.mana_before>beam_ev.mana_after and beam_ev.stroke!=null and not beam_ev.auto_fired \
			and beam_ev.charged_at>=0.0 and beam_ev.fired_at>beam_ev.charged_at \
			and int(beam_ev.get_meta(&"ord_sleeve_fire",0))==cuff_id,"second hand paid for one ordinary held Ray"):
		return
	var ray := released[0] as BeamFx
	var reach := VfxData.f("vfx.orb.reach_m")
	var far: Vector3 = ray.contact.get("point",Vector3.INF)
	var root := ray._origin - ray.beam_dir*reach
	var wand := caster.wizard.tip()
	t.check(root.y > wand.y+0.32 and root.distance_to(ray.tip())<0.18,"sustained physical sweep begins at the upper exit")
	t.check(far.is_finite() and far.distance_to(ray._origin)>0.45 and ray._origin.direction_to(far).dot(ray.beam_dir)>0.995,
		"the live contact query follows that displaced axis")
	var desire: Vector3 = caster.beam_aim()-wand
	t.check(ray.beam_dir.dot(desire.normalized())>0.95,"a shifted origin cannot retarget the shot")
	pairs_of(m).touch("arcane","bolt",root)
	await Kit.steps(self,10)
	t.check(caster.beam_held() and not f.has_meta(&"ord_sleeve") and released.size()==1 and caster.last_event==beam_ev,
		"the Arcane seal frees the hand without a new attack")
	t.check((ray._origin-ray.beam_dir*reach).distance_to(caster.wizard.tip())<0.18,"the very same sweep now starts at the wand")


func test_threaded_native_ray_keeps_its_mouth_until_the_seal() -> void:
	var m := await duel()
	await lane(m,3.2,5.0)
	await _cuff_charge_both(m)
	if t.check(m.inputs[0].charged() and m.inputs[1].charged(),"both real drawings charged once"):
		await _live_reply(m)
	var ci: CasterInput = m.inputs[1]
	if ci.fire_held:
		ci.unpress(ci.wand_hand())
	await Kit.close(self,m)


func _story_reply(d: CreatureDirector, a: Creature, ray_event: CastEvent) -> void:
	var pos := a.pos()
	var aim := d.player()
	d.shoot(a,"water",aim)
	var wet: Dictionary = d.projectiles._shots.back()
	t.check(wet.enemy and wet.beast_id==a.get_instance_id() and wet.pos.y>pos.y+0.32,
		"a normal ranged reply is physically offset")
	t.check((wet.v as Vector3).normalized().dot(pos.direction_to(aim))>0.999,"ordinary shots keep the aimed direction")
	var pad := pos+Vector3.RIGHT*1.43+UP*0.23
	d.shoot_from(a,pad,"ice",aim)
	var fixed: Dictionary = d.projectiles._shots.back()
	t.check((fixed.pos as Vector3).is_equal_approx(pad),"an explicit remote emitter cannot be stolen")
	d.projectiles.replay(a,ray_event,aim)
	var field: Dictionary = d.projectiles._fields.back()
	await Kit.steps(self,7)
	if not t.check(field.enemy and field.source==a and field.spec==ray_event.spec and field.has("contact") and field.has("start"),
			"native creature replay of the real drawing reached the collision sweep"):
		return
	var exit: Vector3 = field.start
	t.check(exit.y>a.pos().y+0.32 and exit.direction_to(field.contact.point).dot(field.axis)>0.99,
		"the held reply stays above the creature and collides along its original bearing")
	pairs_in(d).touch("size","bolt",exit)
	await Kit.steps(self,7)
	t.check(not a.has_meta(&"ord_sleeve") and d.projectiles._fields.has(field) and (field.start as Vector3).distance_to(a.pos())<0.18,
		"Size restores the same live field to its natural origin")


func test_creature_reply_and_remote_emitter_do_not_share_an_origin() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var ci := d.yard.caster
	look(d,d.player()+UP*5.0+Vector3.FORWARD*3.0)
	await draw(d.yard,_cuff_hand(["M"],"beam"),ci.wand_hand())
	if ci.charged():
		ci.press(ci.wand_hand())
		await Kit.steps(self,3)
		ci.unpress(ci.wand_hand())
	await Kit.steps(self,6)
	var ray := d.last_cast
	if t.check(ray!=null and ray.spec.subject=="fire" and ray.spec.form=="beam" and ray.stroke!=null and
			ray.mana_before>ray.mana_after and not ray.auto_fired,"save the paid Ray for the creature replay"):
		var toward := (d.player()-a.pos()).slide(UP).normalized()
		d.wizard.f.teleport(Vector3(a.pos().x,d.player().y-d.wizard.f.torso.global_position.y,a.pos().z)+toward*3.2,true)
		await Kit.steps(self,20)
		var cuff := await cast_at(d,a,BOOK[CUFF_ID],"bolt")
		if t.check(cuff!=null and cuff.ev==d.last_cast and cuff.ev.stroke!=null and cuff.ev.mana_before>cuff.ev.mana_after \
				and cuff.ev.spec.subject=="size" and cuff.ev.spec.payload=="space","a separate paid portal reached the room"):
			if t.check(await _cuff_at(a.get_instance_id(),cuff.get_instance_id(),HZ), "the toad has a valid hand exit"):
				await _story_reply(d,a,ray)
	await shut(d)

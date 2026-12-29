extends "res://tests/glass_rule_kit.gd"


func shade_bot(pair: String) -> void:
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
			foe.facing = atan2(-axis.x,-axis.z)
			var offer := func() -> String:
				for row: Dictionary in m.bot._pairs.reasons(me, foe):
					if row.pair == pair:
						return row.form
				return ""
			foe.pos = me.pos + axis * 8.6
			t.eq(offer.call(), "bolt", "do not offer short cones at distance")
			foe.airborne = true
			t.eq(offer.call(),"" if pair=="shadow+space" else "bolt","a passage needs a grounded body")
			foe.airborne = false
			foe.ward = true
			t.eq(offer.call(), "", "do not spend a paid shot into the pane")
			foe.ward = false
			foe.pos = me.pos + axis * 5.1
			t.eq(offer.call(), "beam", "a near still target")
			foe.vel = axis * 4.1
			t.eq(offer.call(), "rune" if pair != "illusion+shadow" else "wall", "catch his next footfall")
			foe.airborne = true
			t.eq(offer.call(), "", "he is off the floor")
			foe.airborne = false
			foe.pos = me.pos + axis * 2.16
			t.eq(offer.call(), "burst", "commit to the near answer")
			foe.ward = true
			t.eq(offer.call(), "", "even at short range stop at a ward")
	await Kit.close(self,m)


func assert_silent_appearance(image: Node3D, owner: Wizard, other: Wizard) -> void:
	if not t.check(is_instance_valid(image) and image.visible and image._caster==owner.f,"the actual wizard supplies the copy"):
		return
	var src := [owner.f.head.fine.get("mi"),owner.hat.mi]
	if DisplayServer.get_name()!="headless":
		owner._update_wand()
		src.append(owner.f.torso.fine.get("mi"))
		src.append(owner.hands.get("L"))
		src.append(owner.hands.get("R"))
		src.append_array(owner._wand_draw.get_children())
	image._pose()
	var delta := image.global_position-owner.f.torso.global_position
	var parts: Dictionary = image._pieces
	t.check(not parts.has(other.hat.mi.get_instance_id()) and not parts.has(other.f.head.fine.mi.get_instance_id()),"no spectator gear")
	for worn: GeometryInstance3D in src:
		if not t.check(is_instance_valid(worn) and parts.has(worn.get_instance_id()),"each worn part has a twin"):
			continue
		var twin: GeometryInstance3D = parts[worn.get_instance_id()].image
		var same := false
		if worn is MultiMeshInstance3D:
			same = twin is MultiMeshInstance3D and (twin as MultiMeshInstance3D).multimesh==(worn as MultiMeshInstance3D).multimesh
		elif worn is MeshInstance3D:
			same = twin is MeshInstance3D and (twin as MeshInstance3D).mesh==(worn as MeshInstance3D).mesh
		t.check(twin!=worn and same and twin.visible and twin.material_override==worn.material_override
				and twin.material_overlay==worn.material_overlay and twin.transparency==0.0,"same visible part and dye")
		t.check(twin.global_transform.is_equal_approx(worn.global_transform.translated(delta)),"the live pose and scale match")
		t.check(twin.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"this image has no second shadow")
	t.check(image.find_children("*","Light3D",true,false).is_empty()
			and image.find_children("*","CollisionObject3D",true,false).is_empty()
			and image.find_children("*","AudioStreamPlayer3D",true,false).is_empty(),"no extra lamp, body or footfall")

extends Node
## Chapter 7. Walk, draw, aim and hit the illuminated glass with a paid follow-up.
## All input via CasterInput. Only observe the real projectile's terminal sweep.
const Prism := preload("res://scripts/creatures/mirror_boss.gd")
const View := preload("res://scripts/creatures/trial_view.gd")
const HZ := 120
var t
var end := {}


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _gesture(ci: CasterInput, glyph: String, form: String, size: float, hold: float, key: int) -> void:
	var st := StrokeSynth.new(key).draw({"symbol":glyph,"ending":form,"noise":0.0,"size":size,
			"events":true,"hz":HZ,"screen":get_viewport().get_visible_rect().size,"charge_s":hold,"speed":1.20})
	var hand := ci.wand_hand()
	ci.press(hand)
	var end_t := maxf(st.released_at,st.times[-1])
	var i := 1
	var fr := 0
	while true:
		fr += 1
		var tt := float(fr)/HZ
		while i<st.size() and st.times[i]<=tt:
			ci.look(st.points[i]-st.points[i-1])
			i += 1
		await _steps(1)
		if tt>=end_t and i>=st.size():
			break
	ci.unpress(hand)
	await _steps(4)


func _observe(shot: Dictionary, d: CreatureDirector, a: Creature) -> void:
	end = {"id":shot.id,"last":a.last_spell_id,"part":a.last_part,"same":shot.id==a.last_spell_id,
			"clock":d.clock,"p":str(shot.pos),"radius":shot.radius,"speed":shot.v.length()}


func _run_pair(d: CreatureDirector, ui: View, limb: String) -> void:
	var ci := d.yard.caster
	var a := d.active[0]
	var m := a.memory
	# Let the opening story line finish, so a player can actually see the hint.
	await _steps(8*HZ+6)
	for i in 390:
		if d.player().x>=-2.38 or d.player().distance_to(a.pos())<1.75 or d.finished:
			break
		ci.move_axis = Vector2(ci.cam.flat_right().x,ci.cam.flat_forward().x)
		await _steps(1)
	ci.move_axis = Vector2.ZERO
	await _steps(12)
	if not t.check(d.player().x>-3.4 and d.player().x<0.0 and not d.finished,"walk up to the seam"):
		return
	await _gesture(ci,"three_arcs","nova",0.17,0.65,94023)
	if not t.check(d.caster.events.size()==1 and m.tuned.has(limb),"charged Sound reveals "+limb):
		print("RING_FINISH setup ",m.tuned," x=",d.player().x," targets=",a.pos())
		return
	var ring: CastEvent = d.caster.events[0]
	if not t.check(Prism._held_note(a,ring) and d.projectiles.event_for(a.last_spell_id)==ring \
			and a.active_part(limb) and m.cracks.get(limb)==1 and m.stage==0,"paid Nova made one crack"):
		return
	await _steps(42)
	var prompt := ui._resonance_hint(a)
	t.eq(prompt,Loc.t("Aim an Earth Bolt at a glowing arm or boot."),"Earth is still unknown")
	# The camera is above the wand. Back off until the robe no longer
	# hides the boots behind its upper folds on that steep sightline.
	for i in 150:
		if d.player().distance_to(a.pos()) >= 3.4:
			break
		ci.move_axis = Vector2(-ci.cam.flat_right().x,-ci.cam.flat_forward().x)
		await _steps(1)
	ci.move_axis = Vector2.ZERO
	await _steps(6)
	await _gesture(ci,"square","bolt",0.105,0.0,hash("squarebolt") & 0xffff)
	if not t.check(ci.charged() and d.caster.events.size()==2,"second stroke held for manual aim"):
		print("RING_FINISH second ",d.caster.last_event.to_dict())
		return
	var rock: CastEvent = d.caster.events[1]
	var paid := rock.mana_before-rock.mana_after
	if not t.check(rock.spec.subject=="earth" and rock.spec.form=="bolt" and paid>0.0 \
			and not rock.spec.backfire and rock.spec.copies==1,"a real paid Earth Bolt"):
		print("RING_FINISH unexpected ",rock.to_dict())
		return
	var mesh := a.visual.get_node(limb) as MeshInstance3D
	var target := Vector3.ZERO
	# Its arms fly while it cuts: he lets the cut go by, then aims. (The charged spell waits a second and a half for him.)
	var calm := 0
	for i in 100:
		var life = m.get("life")
		calm = 0 if life != null and life.doing() in ["glass_sweep","blow"] else calm+1
		if calm > 40:
			break
		await _steps(1)
	# Follow the outer fork on the shoe or the arm surface between the
	# fork and the middle of the limb. Only turn the live camera.
	for i in 33:
		target = preload("res://scripts/creatures/mirror_boss_art.gd").tuned_at(a,limb)
		if limb.begins_with("boot"):
			var side := -1.0 if limb.ends_with("_l") else 1.0
			target += mesh.global_basis.x*side*0.047+Vector3.UP*0.024
		else:
			target = target.lerp(a.part_target(limb),0.5)
		BotAim.turn(ci,target,Vector2.ZERO,170.0,1.0/HZ)
		await _steps(1)
	var marks := {}
	for id: String in m.tuned:
		marks[id] = str(Prism.Art.tuned_at(a,id))
	d.projectiles.bolt_observer = _observe.bind(d,a)
	var hand := ci.wand_hand()
	ci.press(hand)
	ci.unpress(hand)
	for i in 145:
		if not end.is_empty() or d.finished:
			break
		await _steps(1)
	print("RING_FINISH ",JSON.stringify({"limb":limb,"nova_mana":ring.mana_before-ring.mana_after,
			"bolt_mana":paid,"form":rock.spec.form,"body":rock.spec.subject,"size":rock.result.size_ratio,
			"target":str(target),"at_release":marks,"aim":str(rock.lock_point),"tip":str(rock.tip),"arc":rock.spec.arc,
			"first":ring.fired_at,"second":rock.fired_at,"auto":rock.auto_fired,"hit":end,
			"active":a.active_part(limb),"marks":m.tuned.keys(),"cracks":m.cracks,"stage":m.stage,
			"returns":m.returns.size(),"before":prompt,"after":ui._resonance_hint(a)}))
	t.check(not rock.auto_fired and rock.fired_at>rock.charged_at and rock.charged_at>ring.fired_at \
			and end.get("same",false) and (end.part==limb or end.part=="mantle") and d.projectiles.event_for(end.id)==rock,
			"the ordinary camera fired this Bolt into the chosen limb")
	t.check(not a.active_part(limb) and not m.tuned.has(limb) and m.cracks.get(limb)==2,
			"the follow-up breaks "+limb)
	for other: String in Prism.LIMBS:
		if other!=limb:
			t.check(a.active_part(other),"unselected "+other+" stays attached")
	t.check(m.stage==0 and m.fresh.size()==2 and m.fresh[0].ev==ring and m.fresh[1].ev==rock \
			and m.returns.is_empty() and not d.finished,"the mirror keeps its two releases and all planes")
	t.check(ui._resonance_hint(a).is_empty() and "earth" in Prism._recent(a),"do not bait a second Earth Bolt")


func _try(limb: String) -> void:
	end = {}
	var d := CreatureDirector.open(self,CreatureDirector.index_of("mirror_double"),true,false,AcademySession.saved_look(),"")
	d.set_meta("story_beat",29)
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.human = false
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	var ui := View.new()
	ui.d = d
	await _run_pair(d,ui,limb)
	d.projectiles.bolt_observer = Callable()
	ui.free()
	d.cancel()
	d.yard.queue_free()
	await get_tree().process_frame
	await _steps(3)
	Physique.forced = ""


func test_aim_at_the_glowing_boot() -> void:
	await _try("boot_l")


func test_aim_at_the_glowing_arm() -> void:
	await _try("arm_l")

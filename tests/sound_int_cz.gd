extends "res://tests/pair_robe_kit.gd"
## godot --headless --fixed-fps 120 --path . -- --probe sound_int_cz
const BATCH := ["wound_spark", "crimson_chain", "thorn_crown", "blood_thread", "wound_briar", "red_hedge"]
const Watch := preload("res://tests/runner.gd").ScriptWatch
const HOLD := 144
const RECEIPT := {"wound_spark": "pressure", "crimson_chain": "pressure", "thorn_crown": "pressure", "blood_thread": "pressure", "wound_briar": "pressure", "red_hedge": "pressure"}
const SURFACE := {"crimson_chain": "entry", "blood_thread": "iron_target", "red_hedge": "thorn", "wound_briar": "sprout"}
const RIDERS := {"crimson_chain": ["cut"]}
const SITES := {}
const PRICE_SPLITS := {"wound_spark": [13, "vein_spark_price"], "thorn_crown": [13, "thorn_price"], "wound_briar": [13, "briar_price"]}
const SPAN := {"wound_spark": "charge"}
var errors := []


# SoundDirector starts the second school's voice in its idle callback.
# Observe the same active players before a costly physics frame can pass.
class VoiceListener extends Node:
	var sample: Callable

	func _process(_dt: float) -> void:
		sample.call()


func check(ok: bool, label: String) -> bool:
	if not ok and label not in errors:
		errors.append(label)
	return ok


func _ready() -> void:
	t = self
	var watch := Watch.new()
	OS.add_logger(watch)
	await get_tree().process_frame
	var passed := 0
	var total := 0
	var selector := OS.get_environment("ORDAN_SOUND_CASES")
	var selected := selector.split(",",false)
	var expected := 36 if selector.is_empty() else selected.size()
	for id: String in BATCH:
		for form: String in ["bolt","beam"]:
			for scene: String in ["duel","ward","toad"]:
				var label := id+"/"+form+"/"+scene
				if not selector.is_empty() and label not in selected:
					continue
				print("LIVE_BEGIN ",label)
				seed(1234)
				errors.clear()
				total += 1
				var result: Dictionary = await _case(id,form,scene)
				var fault := watch.take()
				check(fault.is_empty(),fault)
				if not result.is_empty() and errors.is_empty():
					passed += 1
				print("LIVE ",id," ",form," ",scene," ",JSON.stringify(result)," errors=",JSON.stringify(errors))
	OS.remove_logger(watch)
	print("LIVE_TOTAL ",passed,"/",total)
	get_tree().quit(0 if passed == total and expected > 0 and total == expected else 1)


func _case(id: String, form: String, scene: String) -> Dictionary:
	var m: DuelMatch
	var d: CreatureDirector
	var target: Fighter
	var ward: DuelWard
	if scene == "toad":
		d = await room("alchemy_toad")
		d.caster.draw_then_aim = true
		target = d.active[0]
	else:
		m = await duel({"wands":[0,2]} if id=="thorn_crown" else {})
		await lane(m,6.91 if id=="blood_thread" else 5.82,2.6 if id in ["wound_spark","crimson_chain"] else 5.0)
		if scene=="duel":
			m.wizard(1).f.set_armor_pieces([])
			await Kit.steps(self,6)
		target = m.wizard(1).f
		if scene == "ward":
			var defender: CasterInput = m.inputs[1]
			defender.press(1 - defender.wand_hand())
			await Kit.steps(self,22)
			ward = DuelWard.of_fighter(target)
			check(ward != null and ward.up,"raised Ward")
	# A 25-point hit stops at the uncracked 75 line. Only
	# then draw again on the same unrefilled Ward, never on a new one.
	var opening := ward != null
	var result: Dictionary = await _observe(id,form,m,d,target,ward,opening)
	if opening and not result.is_empty() and result.ward_after == 75.0:
		var first := result.duplicate(true)
		check(ward.up and ward.strikes.size() == 1 and ward.stage == 0,"first release paid and stopped")
		result = await _observe(id,form,m,d,target,ward)
		if not result.is_empty():
			result["first_shot"] = first
	if d != null:
		await shut(d)
	else:
		if ward != null:
			m.inputs[1].unpress(1 - m.inputs[1].wand_hand())
		await Kit.close(self,m)
	return result


func _sheet(pen: Caster, symbols: Array, form: String, first: int, size: float) -> Stroke:
	var hand: StrokeSynth = Guide.GuidePen.new(12 + first) if form == "bolt" else StrokeSynth.new(12 + first)
	if form == "bolt":
		hand.direction = Picker.flick(symbols[-1])
	return practised(pen,symbols,form,{"symbols":symbols,"ending":form,"noise":0.0,"size":size,
		"speed":1.2,"comma_s":0.55,"events":true,"hz":HZ,"screen":get_viewport().get_visible_rect().size},hand,first)


func _observe(id: String, form: String, m: DuelMatch, d: CreatureDirector, f: Fighter, ward: DuelWard, opening := false) -> Dictionary:
	var hold_ticks := HOLD
	var court: Courtyard = d.yard if d else m.court
	var pen: Caster = d.caster if d else m.casters[0]
	var ci := court.caster
	var home := pairs_in(d) if d else pairs_of(m)
	var sd := court.sound
	var symbols: Array = BOOK[id]
	var lead := GlyphBank.school_of(symbols[0])
	var answer := GlyphBank.school_of(symbols[1])
	var ray := form == "beam"
	var watch_ticks := hold_ticks+72 if ray else 198
	check(Engine.physics_ticks_per_second == HZ and AudioServer.get_bus_index(&"SFX") >= 0,"120 Hz and SFX bus")
	var w := _watch_sweep(home,pen,f,id,form)
	if not check(not w.is_empty(),"order has a direct-contact witness"):
		return {}
	var origin := f.torso.global_position
	var hp := ward.hp if ward else 0.0
	var strike_start := ward.strikes.size() if ward else 0
	var stage_start := ward.stage if ward else 0
	var cue_start := ward.cues.size() if ward else 0
	var hits := []
	var surfaces := []
	var rewards := []
	var debit := {}
	var voices := []
	var marks := {}
	var material := {}
	var observed := {}
	var original_hit := {}
	var held_samples := 0
	# Read the target while the node still exists. An AI death or a
	# delayed effect cannot retroactively grant a different actor credit.
	home.said.connect(func(actor: Node, name_: String):
		if actor.get_instance_id()!=w.release:
			return
		if SURFACE.get(id,"")==name_ and not material.has("part"):
			var piece := actor.told[name_] as VoxelPart
			if check(is_instance_valid(piece) and piece.fighter==f and f.get_instance_id()==w.target,"actual target limb"):
				material.merge({"part":piece.get_instance_id(),"part_name":String(piece.part_name),"target":w.target},true)
		if lead=="blood" and name_=="skin":
			if check(d!=null and actor.told[name_]==f and f.get_instance_id()==w.target,"creature tissue"):
				material["skin"]=w.target
		if id=="crimson_chain" and name_=="wet_part":
			var wet_limb := actor.told[name_] as VoxelPart
			if check(is_instance_valid(wet_limb) and wet_limb.fighter==f,"enemy cut wetted"):
				material["wet_part"]=wet_limb.get_instance_id()
		if id=="thorn_crown" and name_=="disarmed":
			var crown: Dictionary = actor.crowns.get(w.target,{})
			var iron := crown.get("w") as Weapon
			if check(crown.get("f")==f and actor.told[name_]==w.target and is_instance_valid(iron) and iron.freeze and not is_instance_valid(iron.holder),"actual wand released"):
				material.merge({"disarmed":w.target,"wand":iron.get_instance_id()})
		if id=="blood_thread" and name_ in ["pin","stitched"] and not material.has(name_):
			var actual := instance_from_id(int(actor.told[name_])) as VoxelPart
			if check(is_instance_valid(actual) and actual.fighter==f and not actual.severed and not actual.missing,"surviving pinned section"):
				material[name_]=actual.get_instance_id()
		if d and id=="red_hedge" and name_=="wood" and not material.has("wood"):
			# Creature impacts use the trial's own section. The growing stand,
			# unlike the wizard's cut callback, is observable in both rooms.
			for trunk: Dictionary in actor.stand.trees:
				var timber := trunk.get("body") as Breakable
				if not is_instance_valid(timber) or timber.get_parent()!=actor or timber.pid!=trunk.pid or timber.kind!="wood" or timber.broken:
					continue
				var shape := timber.whole_shape
				if not is_instance_valid(shape) or shape.disabled or timber.collision_layer==0 or not timber.is_inside_tree():
					continue
				var cylinder := shape.shape as CylinderShape3D
				if cylinder!=null and cylinder.height>0.0 and cylinder.radius>0.0 and actor.stand.cast==actor:
					material["wood"]={"body":timber.get_instance_id(),"owner":actor.get_instance_id(),"height":cylinder.height,"radius":cylinder.radius}
					break
		if id=="red_hedge" and name_=="scratched" and not material.has("scratch"):
			var scratch := actor.told[name_] as VoxelPart
			if check(is_instance_valid(scratch) and scratch.fighter==f and scratch.bleed>0.0,"fresh scratch"):
				material["scratch"]=scratch.get_instance_id()
		if not ward and name_ in SITES.get(id,[]):
			var site: Vector3 = actor.told[name_]
			if check(site.is_finite(),"real glint or heard point"):
				if not material.has("sites"):
					material["sites"]={}
				if not material.sites.has(name_):
					material.sites[name_]=[site.x,site.y,site.z]
		if name_=="paid_off" and d:
			# The creature director later constructs a trial event. Capture
			# the exact paid source event before its actor can retire.
			for queued: Dictionary in actor.home.room.waiting:
				if queued.a==f and queued.cast==actor and queued.id==w.trial and float(queued.J)>0.0:
					_cz_native(material,original_hit,queued.contact,pen,w,lead,answer)
		if not observed.has(name_):
			observed[name_] = snappedf(float(actor.age),0.0001)
		if name_==RECEIPT[id] and actor.told[name_] is int and actor.told[name_]==w.target:
			marks[name_] = w.target
		if name_=="paid_off":
			var receiver: Fighter = actor.told[name_]
			if check(is_instance_valid(receiver) and receiver.get_instance_id()==w.target,"effect on the paid enemy"):
				rewards.append({"serial":actor.cast_id,"target":receiver.get_instance_id(),"time":snappedf(sd.clock,0.001)})
		elif name_=="ward":
			debit["serial"]=actor.cast_id
			debit["time"]=snappedf(sd.clock,0.001))
	# SoundDirector plays through either accepted landed or the exact paid
	# actor's body_affected signal. Keep both clocks, including tick zero.
	var landed_at := []
	var affected_at := []
	home.child_entered_tree.connect(func(child: Node) -> void:
		if child.get_instance_id() == w.release:
			child.body_affected.connect(func(body: Fighter) -> void:
				check(body.get_instance_id() == w.target,"effect receiver")
				affected_at.append(snappedf(sd.clock,0.001))))
	# CreatureDirector rebuilds the hit for AI with caster_id -1.
	# The trial maps to the paid event, while audio retains the original slot.
	if d:
		d.impact_landed.connect(func(h: HitEvent, a: Creature, p: VoxelPart, res: Dictionary, trial: int):
			if trial == w.trial and trial > 0:
				check(a == f and p.fighter == f,"trial receiver")
				surfaces.append(_surface(h,p,w.target))
				hits.append(_accepted(res))
				landed_at.append(snappedf(sd.clock,0.001)))
		look(d,f.pos())
	else:
		court.hits.landed.connect(func(h: HitEvent, body: Fighter, p: VoxelPart, res: Dictionary):
			if h.get_meta(&"pair","") == lead + "+" + answer:
				check(body == f and p.fighter == f and h.caster_id == pen.wizard.f.slot,"duel receiver")
				_cz_native(material,original_hit,h,pen,w,lead,answer)
				surfaces.append(_surface(h,p,w.target))
				hits.append(_accepted(res))
				landed_at.append(snappedf(sd.clock,0.001)))
		aim_at(m,f.torso.global_position)
	if strike_start == 0:
		pen.pool.mana = Tuning.f("mana.max")
	var start := sd.events_log.size()
	var size := 0.23
	# The charge pays before manual release. Read the ledger across both phases.
	var debt_before := pen.pool.blood_debt_total
	await draw_until(court,pen,symbols,form,func(first: int): return _sheet(pen,symbols,form,first,size))
	if not check(ci.charged(),"draw and charge"):
		return {}
	if id=="thorn_crown" and m!=null and not ward:
		var ground_stock := foot_of(f)+Vector3.BACK*1.13+Vector3.UP*0.151
		var ingot := m.court.solid.spawn({"mat":"metal_ingot","school":"metal","size_m":0.23,"mass_kg":1.22,
			"kind":"blunt","caster":f,"pos":ground_stock,"vel":Vector3.ZERO,"can_sever":false})
		ingot.state = SolidPieces.REST
		ingot.ground = true
	await Kit.steps(self,5)
	if d:
		look(d,f.pos())
	else:
		aim_at(m,f.torso.global_position)
	var moved := (origin - f.torso.global_position).slide(UP).length()
	var fx := VfxDirector.current if ward else null
	var pane := {}
	var seen := {"voices":voices,"routes":{}}
	if is_instance_valid(fx):
		seen["cue_start"] = fx.cues.fired.size()
	var who := String(pen.wizard.name)
	var dest := "impact:%d:%d" % [pen.wizard.f.slot,f.get_instance_id() if d else f.slot]
	var cues := ["spell."+lead+".cast","form."+form,"spell."+answer+".cast"]
	var impact := "spell."+answer+".impact"
	var bed := "spell."+lead+".ray"
	var wanted := cues + [impact,bed]
	var live := {}
	# AudioStreamPlayer plays in wall time even in a fixed-fps run. A
	# heavy first impact can outlast a short cue before the next frame.
	# Inspect the live SFX voices after SoundDirector receives the cast.
	var quote := {}
	pen.cast.connect(func(release: CastEvent) -> void:
		quote["ev"] = release
		quote["observed"] = pen.pool.blood_debt_total-debt_before
		_sample(sd,wanted,seen,live,fx,pane), CONNECT_ONE_SHOT)
	var listener := VoiceListener.new()
	listener.sample = _sample.bind(sd,wanted,seen,live,fx,pane)
	listener.process_priority = sd.process_priority+1
	sd.add_child(listener)
	ci.press(ci.wand_hand())
	await frames(1)
	var c: Node = home.last
	if not _paid_sweep(w,pen,c,id):
		ci.unpress(ci.wand_hand())
		return {}
	var ev: CastEvent = c.ev
	var rolled := {}
	var cash := "mana"
	var ex := Grammar.extras(ev.spec)
	var price := 1.0
	for factor: Variant in ex.cost_parts.values():
		price *= float(factor)
	var ticket := {"quote":price,"arm":0,"opening":0.0,"share":0.0}
	if lead=="blood":
		cash="split" if PRICE_SPLITS.has(id) else "blood"
		var base := float(Grammar.school("blood").base_cost)
		var tariff := maxf(base,float(Grammar.school(answer).base_cost))
		ticket.share=base/tariff if PRICE_SPLITS.has(id) else 1.0
		check(ex.paid_in_blood and is_equal_approx(float(ex.cost_parts.base),tariff) and is_equal_approx(base,12.0),"quoted blood share")
		if PRICE_SPLITS.has(id):
			check(ex.get(PRICE_SPLITS[id][1],false) and is_equal_approx(tariff,float(PRICE_SPLITS[id][0])),"split price")
		else:
			check(id=="red_veil" and is_equal_approx(base,tariff),"blood alone")
		var side := CastBody.side_of(ev.hand)
		var fore: VoxelPart = pen.wizard.f.arm[side].fore
		if check(is_instance_valid(fore) and fore.fighter==pen.wizard.f and not fore.missing and not fore.severed and fore.bleed>0.0 and ev.open_cut>0.0,"personal casting-arm wound"):
			ticket.arm=fore.get_instance_id()
			ticket.opening=ev.open_cut
	else:
		check(not ex.paid_in_blood and answer=="blood","reverse order pays mana")
	check(price>0.0 and is_equal_approx(ev.spec.mana_cost,price*(1.0-float(ticket.share))) and is_equal_approx(ev.blood_debt,price*float(ticket.share)*Tuning.f("blood.debt_rate")),"exact native price")
	var personal := _story_receipt(c,id,form)
	check(personal and ev == pen.last_event and not ev.auto_fired,"manual receipt")
	if d:
		check(w.trial > 0 and d.projectiles.event_for(w.trial) == ev and moved > 0.01,"moving trial")
	check(c.source == pen.wizard.f and ev.slot == pen.wizard.f.slot and c.cast_id == ev.get_meta(&"unique_pair",-1),
		"same caster, receipt and slot")
	var serial: int = c.cast_id
	var mana_debit := ev.mana_before-ev.mana_after
	var blood_debit := ev.blood_debt
	var charged_debt := float(quote.get("observed",-1.0))
	check(quote.get("ev")==ev and not ev.has_meta(&"paid_from_bowl") and mana_debit+blood_debit>0.0
		and is_equal_approx(mana_debit,ev.spec.mana_cost) and is_equal_approx(charged_debt,blood_debit),"personal payment")
	check(is_equal_approx(blood_debit,ev.spec.blood_debt)
		and is_equal_approx(ev.wound_bleed,blood_debit*Tuning.f("blood.debt_bleed_per_mana")),"actual personal wound charge")
	check(ev.charged_at>=0.0 and ev.fired_at>ev.charged_at and ev.spec==c.spec,"separate manual charge and release")
	var notes: Dictionary = c.told
	var blocked: Dictionary = c.blocked
	var channel := {}
	var fade_tick := -1
	var stop_tick := -1
	var contact_tick := -1
	var loss := 0
	var mana := pen.pool.mana
	var blood_start := pen.pool.blood_debt_total
	var blood_drain := 0.0
	var drain := 0.0
	for tick: int in watch_ticks:
		if contact_tick < 0 and (not hits.is_empty() or (ward and ward.strikes.size() > strike_start)):
			contact_tick = tick
		if tick == (hold_ticks if ray else 1):
			drain = mana - pen.pool.mana
			blood_drain = pen.pool.blood_debt_total-blood_start
			var held_s := float(hold_ticks)/HZ if ray else 0.0
			check(is_equal_approx(blood_drain,blood_debit*held_s) and (not ray or is_equal_approx(drain,mana_debit*held_s)),"held resource drain")
			ci.unpress(ci.wand_hand())
		_sample(sd,wanted,seen,live,fx,pane)
		if ray and tick < hold_ticks:
			if channel.is_empty() and sd._streams.size() == 1:
				channel = sd._streams[0]
			if check(pen.beam_held() and pen.beam_state().get("ev") == ev and not channel.is_empty()
				and sd._streams.size() == 1 and is_same(channel,sd._streams[0])
				and channel.info.rate >= 0 and channel.ev == ev and channel.source == pen and channel.who == who and channel.info.ev == bed
				and sd.busy(channel.player) and channel.player.playing and is_same(sd._info[channel.player],channel.info)
				and channel.player.bus == &"SFX" and channel.player.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD,"live held Ray"):
				held_samples += 1
		elif ray and not channel.is_empty():
			if fade_tick < 0 and channel.info.rate < 0 and channel.info.env < 1.0:
				fade_tick = tick
			# A reused player belongs to another sound after the old voice stops.
			if stop_tick < 0 and (not is_same(sd._info[channel.player],channel.info)
					or (not sd.busy(channel.player) and not channel.player.playing)):
				stop_tick = tick
		if d:
			_sweep_loss(w,f)
			loss = w.lost
		else:
			loss = maxi(loss,w.before - _voxels(f))
		await frames(1)
	if is_instance_valid(listener):
		listener.set_process(false)
		listener.queue_free()
	var events := []
	var impacts := []
	var times := []
	for e: Dictionary in sd.events_log.slice(start):
		var key: String = e.ev
		if key.begins_with("spell.") and key.ends_with(".impact"):
			check(e.who == dest and key == impact,"unexpected impact route")
		if e.who == who and (key.begins_with("form.") or
			(key.begins_with("spell.") and (key.ends_with(".cast") or key.ends_with(".ray")))):
			events.append(e.ev)
			times.append([e.ev,e.t])
		if e.who.begins_with("impact:"):
			check(e.t in landed_at or e.t in affected_at,"impact outside contact")
			impacts.append(e.who + "|" + e.ev)
			times.append([e.ev,e.t])
	check(events == ([bed] if ray else []) + cues,"release order")
	for key: String in events:
		check(live.get(key,[]).size() == 1,"sample "+key)
	if ray:
		check(drain+blood_drain > 0 and contact_tick >= 0 and contact_tick < hold_ticks,"paid contact during hold")
		check(fade_tick > hold_ticks and stop_tick > fade_tick and not pen.beam_held()
			and sd._streams.is_empty(),"fade and stop")
	check(contact_tick>=0,"genuine contact after release")
	var shield_link := ""
	if ward:
		check(debit.get("serial",0)==serial and rewards.is_empty(),"one paid release owned this block")
		shield_link="actor" if blocked.has(w.target) else ""
	else:
		check(debit.is_empty() and not rewards.is_empty() and marks.get(RECEIPT[id],-1)==w.target
			and notes.has("paid_off") and (d!=null or w.landed),"damage and pressure on this receiver")
		check(rewards.size()==affected_at.size(),"each body effect names its recipient")
	check(marks.is_empty() if ward else marks.size()==1 and marks.get(RECEIPT[id],0)==w.target,"specific body contact or clean block")
	if not ward:
		var native: Dictionary = material.get("native",{})
		var direct: HitEvent = original_hit.get("event")
		check(direct!=null,"original hit recorded")
		if direct!=null:
			# When a creature is hit, paid_off precedes the final metadata on the same live HitEvent.
			if lead=="blood":
				native["link"]=int(direct.get_meta(&"red_eye",-1))
				material["depth"]=float(direct.get_meta(&"depth_k",0.0))
				material["wet"]=direct.wet
				check(direct.kind=="cut" and material.depth>0.0 and material.wet>0.0 and (d==null or material.get("skin",0)==w.target),"wet cut on real opponent")
			if lead=="lightning":
				native["link"]=int(direct.get_meta(&"ord_crimson_chain",-1))
				check(not direct.get_meta(&"current_link",true),"direct current")
			if lead in ["blood","sound","light","psychic"]:
				check(direct.get_meta(&"school_trial",false),"direct school trial")
		var link: int = serial if lead=="psychic" else (int(w.release) if lead in ["blood","metal","lightning"] else 0)
		check(native.get("link",-1)==link and native.get("actor")==w.release and native.get("target")==w.target,"original impact and cast")
		if not native.is_empty():
			native["serial"]=serial
		if id in SURFACE:
			check(material.get("target")==w.target and int(material.get("part",0))>0 and material.get("part_name")==native.get("part_name",""),"source and named limb agree")
		if id in RIDERS:
			for mark: String in RIDERS[id]:
				if notes.get(mark,-1)==w.target:
					material.merge({"rider":mark,"victim":notes[mark]})
					break
			check(material.get("victim")==w.target,"specific enemy rider")
		if id in SPAN:
			var magnitude := float(notes.get(SPAN[id],0.0))
			check(magnitude>0.0,"positive native magnitude")
			material["span"]=magnitude
		for tag: String in SITES.get(id,[]):
			check(material.get("sites",{}).has(tag),"site "+tag)
		match id:
			"wound_spark":
				material["gain"]=float(notes.get("gain",0.0))
				material["cuts"]=int(notes.get("cuts",-1))
				check(material.cuts>=0 and material.gain>=1.0 and not notes.has("grounded"),"charged surviving wound")
			"crimson_chain":
				if direct!=null:
					material["charge"]=direct.charge_e
					check(direct.charge_e>0.0 and not notes.has("grounded") and material.get("wet_part",0)==material.get("part",-1),"charged entry cut")
			"thorn_crown":
				if d:
					check(not notes.has("disarmed") and not notes.has("pricked"),"unarmed creature took a true cut")
				else:
					material["distance"]=float(notes.get("distance",0.0))
					check(material.get("disarmed",0)==w.target and material.distance>0.0,"metal wand in flight")
			"blood_thread":
				var lodged: int = material.get("pin",0)
				check(lodged>0 and surfaces.any(func(s: Dictionary):return s.part==lodged),"iron pin in struck section")
				if d:
					check(not notes.has("stitched"),"creature section only")
				else:
					check(lodged==material.get("part",-1) and lodged==material.get("stitched",-1),"stitch in paid pin")
			"wound_briar":
				check(not notes.has("plate"),"briar on tissue")
			"red_hedge":
				if d:
					check(not notes.has("clean") and not notes.has("scratched") and not notes.has("offered") and not notes.has("drank"),"creature has no wizard blood callback")
					check(material.get("wood",{}).get("owner",0)==w.release and notes.has("seed") and notes.has("wood"),"own solid thorn stand")
				else:
					material["clean"]=notes.get("clean",0)
					check(material.clean==w.target and (not material.has("scratch") or (d==null and material.scratch==material.part)),"fresh target before scratch")
			"luminous_blood":
				if direct!=null:
					material["heat"]=direct.heat
					check(is_equal_approx(direct.heat,0.2),"lit contact")
			"swoon":
				material["seen"]=int(notes.get("seen",-1))
				check(rewards.size()==1 and material.seen>=0,"one true gaze and observed cuts")
			"red_tide":
				material["tide"]=notes.get("washed",notes.get("mist",""))
				check(direct!=null and material.tide==direct.part,"pressure on the same wet surface")
	if ward:
		var cracks := Tuning.arr("defense.ward_crack_frac")
		var capacity := Tuning.f("defense.ward_durability")
		var expected := 0
		for fraction: float in cracks:
			if ward.hp < capacity*fraction:
				expected += 1
		var requested := ward.cues.slice(cue_start)
		check(ward.up and ward.stage == expected and stage_start == 0,"actual Ward stage")
		if opening and ward.hp == capacity*float(cracks[0]):
			check(hp == capacity and expected == 0 and requested.is_empty() and pane.is_empty(),
				"no early crack on boundary")
		else:
			check(expected in [1,2] and requested.size() == expected and pane.size() == expected,
				"every crossed threshold has one cue")
			for n: int in expected:
				var cue := "ward_crack_%d" % (n+1)
				check(requested.size() > n and requested[n].cue == cue and pane.get(cue) == "cast_%s.wav" % cue,
					"live crack")
		var strikes := ward.strikes.slice(strike_start)
		var cost := 0.0
		for strike: Dictionary in strikes:
			check(float(strike.cost) > 0 and not strike.broke and strike.at.is_finite()
				and is_equal_approx(float(strike.hp),ward.hp),"real positive pane debit")
			cost += float(strike.cost)
		check(ward.hp < hp and is_equal_approx(hp - ward.hp,cost) and notes.has("ward"),"Ward cost")
		check(strikes.size() == 1 and (not ray or shield_link!=""),"one Ward strike")
		check(hits.is_empty() and affected_at.is_empty() and impacts.is_empty() and not live.has(impact)
			and _open_cells(f) == w.opened and loss == 0 and w.struck.is_empty() and not w.affected
			and not notes.has("pressure") and not notes.has("paid_off"),"no phantom body")
	else:
		check(hits.all(func(ok): return ok),"accepted hits")
		check(w.affected and w.struck.has(w.target) and loss > 0 and not hits.is_empty()
			and notes.has("paid_off"),"accepted damage")
		check(not affected_at.is_empty() and not impacts.is_empty() and impacts.size() <= hits.size() and impacts.all(func(x): return x == dest + "|" + impact)
			and live.get(impact,[]).size() == impacts.size(),"impact")
	return {"hold_ticks":hold_ticks if ray else 0,"who":who,"dest":dest,"paid":ev.mana_before-ev.mana_after+ev.blood_debt,
		"payment":cash,"ticket":ticket,"rolled":rolled,"material":material,"mana_debit":mana_debit,"blood_debit":blood_debit,
		"wound_bleed":ev.wound_bleed,"blood_drain":blood_drain,"charged_debt":charged_debt,
		"ward_strikes":ward.strikes.size()-strike_start if ward else 0,"drain":drain,"pane":pane,"trial":w.trial,"times":times,
		"moved":moved,"events":events,"live":live,"hits":hits,"impacts":impacts,"loss":loss,
		"serial":serial,"target":w.target,"surfaces":surfaces,"rewards":rewards,
		"pressure":notes.get("pressure",0),"debit":debit,"shield_link":shield_link,
		"voices":voices,"held_samples":held_samples,"marks":marks,"observed":observed.duplicate(),
		"landed_at":landed_at,"affected_at":affected_at,
		"ward_before":hp,"ward_after":ward.hp if ward else 0.0,"stage_before":stage_start,"stage_after":ward.stage if ward else 0,
		"ward":hp-ward.hp if ward else 0,"contact":contact_tick,"fade":fade_tick,"stop":stop_tick,"notes":notes.keys()}


func _surface(hit: HitEvent, part: VoxelPart, target: int) -> Dictionary:
	var point := hit.point
	check(is_instance_valid(part) and is_instance_valid(part.fighter)
		and part.fighter.get_instance_id()==target and point.is_finite(),"real material and finite position")
	return {"target":part.fighter.get_instance_id(),"part":part.get_instance_id(),
		"at":[point.x,point.y,point.z],"school":hit.school,"kind":hit.kind,"momentum":hit.momentum(),"down":hit.velocity.normalized().dot(Vector3.DOWN)}


func _accepted(res: Dictionary) -> bool:
	for key: String in ["blocked","deflected","cocoon","stone","clot"]:
		if res.get(key,false):
			return false
	return res.has("removed")


# A pooled player may be reused. Count each distinct playback once,
# even when a held Ray lands a second time.
func _sample(sd: SoundDirector, wanted: Array, seen: Dictionary, live: Dictionary,
		fx: VfxDirector, pane: Dictionary) -> void:
	for p: Node in sd._info:
		var key: String = sd._info[p].ev
		if key not in wanted:
			continue
		if is_same(seen.get(p),sd._info[p]):
			# The field may arm after a material hit starts playing.
			if sd.busy(p) and p.playing and seen.routes.has(p):
				_route_sample(p,sd._info[p],seen.routes[p])
			continue
		if not check(p is AudioStreamPlayer3D and sd._info[p].has("physical")
				and sd._info[p].has("owner_label"),"SoundDirector spatial route"):
			continue
		if sd.busy(p) and p.playing and p.bus == &"SFX" and p.stream.get_length() > 0:
			for path: String in SoundBank.files_of(key):
				if p.stream == SoundBank.stream(path):
					seen[p] = sd._info[p]
					var route := {"key":key,"owner":sd._info[p].owner_label}
					_route_sample(p,sd._info[p],route)
					seen.routes[p] = route
					seen.voices.append(route)
					if not live.has(key):
						live[key] = []
					live[key].append(path.get_file())
					break
	if is_instance_valid(fx):
		for e: Dictionary in fx.cues.fired.slice(int(seen["cue_start"])):
			if e.played and String(e.cue).begins_with("ward_crack_"):
				for player: AudioStreamPlayer3D in fx.cues._players:
					if player.playing and player.bus == &"SFX" and player.stream == fx.cues._streams.get(e.file):
						pane[e.cue] = e.file.get_file()


func _route_sample(player: AudioStreamPlayer3D, info: Dictionary, sample: Dictionary) -> void:
	var emitter: Vector3 = info.physical
	var heard := player.global_position
	check(emitter.is_finite() and heard.is_finite() and is_finite(player.volume_db),"finite spatial signal")
	if sample.has("at") and player.volume_db > -99.9 and emitter.is_equal_approx(heard):
		return
	sample["from"] = [emitter.x,emitter.y,emitter.z]
	sample["at"] = [heard.x,heard.y,heard.z]
	sample["db"] = player.volume_db


func _cz_native(proof: Dictionary,original: Dictionary,h: HitEvent,pen: Caster,w: Dictionary,lead: String,answer: String) -> void:
	if proof.has("native"):
		return
	var pair_key := lead+"+"+answer
	var link := 0
	if lead=="psychic":
		link=int(h.get_meta(&"mind_cast",-1))
	elif lead=="metal":
		link=int(h.get_meta(&"measured_cast",-1))
	check(h.get_meta(&"pair","")==pair_key and h.caster_id==pen.wizard.f.slot and h.school==lead and h.point.is_finite() and h.momentum()>0.0
		and h.get_meta(&"bone_safe",false) and not h.part.is_empty(),"actual source blow")
	original["event"]=h
	proof["native"]={"pair":h.get_meta(&"pair",""),"target":w.target,"actor":w.release,"at":[h.point.x,h.point.y,h.point.z],
		"school":h.school,"kind":h.kind,"momentum":h.momentum(),"link":link,"part_name":h.part,"safe":h.get_meta(&"bone_safe",false)}

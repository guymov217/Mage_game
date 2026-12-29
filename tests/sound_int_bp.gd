extends "res://tests/pair_robe_kit.gd"
## godot --headless --fixed-fps 120 --path . -- --probe sound_int_bp
const BATCH := ["pop_up", "herder", "wild_deck", "paper_menagerie", "fate", "undertow_gate"]
const Watch := preload("res://tests/runner.gd").ScriptWatch
const HOLD := 144
const RECEIPT := {"pop_up": "pressure", "herder": "rammed", "wild_deck": "pressure", "paper_menagerie": "pressure", "fate": "pressure", "undertow_gate": "opening_hit"}
const PropReader := preload("res://scripts/duel/pairs/prop_stock.gd")
const DECK := ["wild_deck","paper_menagerie","fate"]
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
		if id=="herder" and form=="beam":
			# The furniture needs a ground approach. Use the same five-metre
			# lane as the moving-toad Ray test, before drawing or charging.
			var at: Vector3 = target.pos()
			var toward := (d.player()-at).slide(UP).normalized()
			d.wizard.f.teleport(Vector3(at.x,d.player().y-d.wizard.f.torso.global_position.y,at.z)+toward*5.0,true)
			await Kit.steps(self,20)
	else:
		m = await duel()
		await lane(m,5.0,5.0)
		target = m.wizard(1).f
		if scene == "ward":
			var defender: CasterInput = m.inputs[1]
			defender.press(1 - defender.wand_hand())
			await Kit.steps(self,22)
			ward = DuelWard.of_fighter(target)
			check(ward != null and ward.up,"raised Ward")
	# A 25-point hit stops at the uncracked 75 line. Only
	# then draw again on the same unrefilled Ward, never on a new one.
	var opening := ward != null and (form == "bolt" or id=="pop_up")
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
	await _supply_bench(id,court,pen.wizard.f,f.torso.global_position)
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
	var charge_owner := pen.wizard.f.get_instance_id()
	var stock := {}
	var stock_contact := []
	var voices := []
	var marks := {}
	var held_samples := 0
	# Read the target while the node still exists. An AI death or a
	# delayed effect cannot retroactively grant a different actor credit.
	home.said.connect(func(actor: Node, name_: String):
		if actor.get_instance_id()!=w.release:
			if id not in DECK:
				return
			var parent := actor.get_parent()
			if not is_instance_valid(parent) or parent.get_instance_id()!=w.release:
				return
			if not check(actor in parent.plays and actor.ev.stroke==parent.ev.stroke and actor.cast_id==parent.cast_id
					and actor.trial_id==parent.trial_id and actor.source==parent.source and is_same(actor.struck,parent.struck)
					and actor.get_meta(&"rolled_receipt","")==lead+"+"+answer,"paid deck child"):
				return
		if name_==RECEIPT[id]:
			var mark: Variant = actor.told[name_]
			if name_ in ["contact","opening_hit","washed","hit"]:
				if not check(is_instance_valid(mark) and mark is VoxelPart and mark.fighter==f,"paid physical contact limb"):
					return
				mark = mark.fighter.get_instance_id()
			marks[name_] = mark
			check(mark==w.target,"paid effect owner")
		if name_=="paid_off":
			var receiver: Fighter = actor.told[name_]
			if check(is_instance_valid(receiver) and receiver.get_instance_id()==w.target,"effect on the paid enemy"):
				rewards.append({"serial":actor.cast_id,"target":receiver.get_instance_id(),"time":snappedf(sd.clock,0.001)})
		elif name_=="ward":
			debit["serial"]=actor.cast_id
			debit["time"]=snappedf(sd.clock,0.001))
	if id=="pop_up":
		court.solid.contacted.connect(func(piece: SolidPieces.Piece, info: Dictionary):
			if not piece.has_meta(&"unique_pair"):
				return
			var actor: Variant = piece.get_meta(&"unique_pair")
			if not is_instance_valid(actor) or actor.get_instance_id()!=w.release:
				return
			var receiver: Fighter = info.get("fighter")
			if not is_instance_valid(receiver) or receiver.get_instance_id()!=w.target:
				return
			var stop := bool(info.get("ward",false))
			var at: Vector3=info.at
			check(is_instance_valid(piece.caster) and piece.caster.get_instance_id()==charge_owner
				and piece.cast==actor.cast_id and info.first and at.is_finite(),"stock contact belongs to the release")
			check((stop and piece.ward_hit and piece.ward_f==w.target) or
				(not stop and info.body and is_instance_valid(info.part) and info.part.fighter==receiver),
				"lifted object struck the measured pane or body")
			stock_contact.append({"serial":piece.cast,"target":receiver.get_instance_id(),"piece":piece.id,
				"ward":stop,"point":[at.x,at.y,at.z]}))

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
	if id in ["pop_up","herder"]:
		var item := PropReader.nearest(court,pen.wizard.f.torso.global_position,false,id=="pop_up")
		if not check(not item.is_empty() and is_instance_valid(item.body),"a physical object is available on release"):
			return {}
		stock={"id":item.body.get_instance_id(),"model":item.model,"kind":item.kind,"kg":item.kg}
	ci.press(ci.wand_hand())
	await frames(1)
	var c: Node = home.last
	if not _paid_sweep(w,pen,c,id):
		ci.unpress(ci.wand_hand())
		return {}
	var ev: CastEvent = c.ev
	check(_story_receipt(c,id,form) and ev == pen.last_event and not ev.auto_fired,"manual receipt")
	if d:
		check(w.trial > 0 and d.projectiles.event_for(w.trial) == ev and moved > 0.01,"moving trial")
	check(c.source == pen.wizard.f and ev.slot == pen.wizard.f.slot and c.cast_id == ev.get_meta(&"unique_pair",-1),
		"same caster, receipt and slot")
	var serial: int = c.cast_id
	var rolled := {}
	if id in DECK:
		var ticket_name := &"ord_fate" if id=="fate" else &"ord_menagerie"
		var ticket: Dictionary = ev.spec.get_meta(ticket_name,{})
		if not check(not ticket.is_empty() and ticket==c.ticket and ticket.tickets.size()==1
				and c.roll_ids.size()==1 and c.plays.size()==1 and is_instance_valid(c.actor),"one quoted native child"):
			ci.unpress(ci.wand_hand())
			return {}
		var native: String = ticket.tickets[0].order
		var features: Dictionary = Grammar.extras(ev.spec).cost_parts
		var quoted := 1.0
		for factor: Variant in features.values():
			quoted *= float(factor)
		check(c.settled==native and c.roll_ids==[native] and c.told.rolled==native and c.told.paid_orders==1
			and c.actor.get_parent()==c and c.actor.cast_id==serial and c.actor.source==c.source and c.actor.ev.stroke==ev.stroke
			and c.actor.spec.subject+"+"+c.actor.spec.payload==native and c.actor.spec.form==form
			and c.actor.get_meta(&"rolled_receipt","")==lead+"+"+answer and is_same(c.actor.struck,c.struck),"sealed child identity")
		check(is_equal_approx(float(features.base),float(ticket.price.base)) and is_equal_approx(float(features.tier),float(ticket.price.tier))
			and is_equal_approx(quoted,ev.spec.mana_cost+ev.blood_debt/Tuning.f("blood.debt_rate")),"actual rolled tariff")
		rolled={"order":native,"receipt":lead+"+"+answer,"price":ticket.price.base,"tier":ticket.price.tier,
			"serial":ticket.serial,"cast_id":serial,"count":ticket.count,"quoted":quoted}
	var split_price: bool = id=="wild_deck" and rolled.get("order","")=="blood+beasts"
	var mana_debit := ev.mana_before-ev.mana_after
	var blood_debit := ev.blood_debt
	var charged_debt := float(quote.get("observed",-1.0))
	check(quote.get("ev")==ev and not ev.has_meta(&"paid_from_bowl") and mana_debit>0.0
		and is_equal_approx(mana_debit,ev.spec.mana_cost) and is_equal_approx(charged_debt,blood_debit),"personal payment")
	check(is_equal_approx(blood_debit,mana_debit*2.25 if split_price else 0.0)
		and is_equal_approx(ev.wound_bleed,blood_debit*Tuning.f("blood.debt_bleed_per_mana")),"blood split and wound")
	check(ev.charged_at>=0.0 and ev.fired_at>ev.charged_at and ev.spec==c.spec,"separate manual charge and release")
	var claimed: Dictionary = c.prop if not stock.is_empty() else {}
	var notes: Dictionary = c.told
	var blocked: Dictionary = c.blocked
	var channel := {}
	var fade_tick := -1
	var stop_tick := -1
	var contact_tick := -1
	var turn_exit := false
	var announced := {}
	var loss := 0
	var mana := pen.pool.mana
	var blood_start := pen.pool.blood_debt_total
	var blood_drain := 0.0
	var drain := 0.0
	for tick: int in watch_ticks:
		if ward and id=="undertow_gate" and not turn_exit and is_instance_valid(c) and not c.marks.is_empty():
			var mouth: Dictionary = c.marks[0].gate
			if check(not mouth.is_empty() and mouth.born<=c.age and mouth.passes==0 and mouth.exit.is_finite()
					and mouth.due>c.age,"declared entrance before pulse"):
				announced = mouth
				aim_at(m,mouth.exit,1)
				turn_exit = true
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
		check(drain > 0 and contact_tick >= 0 and contact_tick < hold_ticks,"paid contact during hold")
		check(fade_tick > hold_ticks and stop_tick > fade_tick and not pen.beam_held()
			and sd._streams.is_empty(),"fade and stop")
	check(contact_tick>=0,"genuine contact after release")
	check(turn_exit==(ward!=null and id=="undertow_gate") and (not turn_exit or announced.get("passes",0)==1),"face the announced gate")
	if not stock.is_empty():
		var original := instance_from_id(int(stock.id)) as CollisionObject3D
		var gone := not is_instance_valid(original) or (original.is_queued_for_deletion() and original.collision_layer==0)
		check(gone and not claimed.has("body") and claimed.get("id",0)==stock.id and not notes.has("no_prop")
			and claimed.get("model","")==stock.model and claimed.get("kind","")==stock.kind
			and is_equal_approx(float(claimed.get("kg",-1.0)),float(stock.kg)),"the selected item was consumed")
		stock["claimed"]=claimed.get("id",0)
		stock["gone"]=gone
		if id=="pop_up":
			check(notes.has("lifted") and int(notes.get("charges",0))==1 and stock_contact.size()==1
				and stock_contact[0].ward==(ward!=null),"one binding and one true sweep")
		else:
			check(notes.get("woke",0)==stock.id and is_equal_approx(float(notes.get("mass",-1.0)),float(stock.kg)),"woken furniture identity")
	var shield_link := ""
	if ward:
		check(debit.get("serial",0)==serial and rewards.is_empty(),"one paid release owned this block")
		shield_link="stock" if id=="pop_up" and stock_contact.size()==1 else ("actor" if blocked.has(w.target) else "")
	else:
		check(debit.is_empty() and not rewards.is_empty() and notes.get("pressure",-1)==w.target
			and notes.has("paid_off") and (d!=null or w.landed),"damage and pressure on this receiver")
		check(rewards.size()==affected_at.size(),"each body effect names its recipient")
	check(marks.is_empty() if ward else marks.get(RECEIPT[id],-1)==w.target,"specific body contact or clean block")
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
			for n in expected:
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
		"payment":"split" if split_price else "mana","mana_debit":mana_debit,"blood_debit":blood_debit,
		"wound_bleed":ev.wound_bleed,"blood_drain":blood_drain,"charged_debt":charged_debt,
		"ward_strikes":ward.strikes.size()-strike_start if ward else 0,"drain":drain,"pane":pane,"trial":w.trial,"times":times,
		"moved":moved,"events":events,"live":live,"hits":hits,"impacts":impacts,"loss":loss,
		"serial":serial,"target":w.target,"surfaces":surfaces,"rewards":rewards,
		"pressure":notes.get("pressure",0),"debit":debit,"shield_link":shield_link,
		"rolled":rolled,"turn_exit":turn_exit,"stock":stock,"stock_contact":stock_contact,"charges":notes.get("charges",0),
		"voices":voices,"held_samples":held_samples,"marks":marks,
		"landed_at":landed_at,"affected_at":affected_at,
		"ward_before":hp,"ward_after":ward.hp if ward else 0.0,"stage_before":stage_start,"stage_after":ward.stage if ward else 0,
		"ward":hp-ward.hp if ward else 0,"contact":contact_tick,"fade":fade_tick,"stop":stop_tick,"notes":notes.keys()}


func _surface(hit: HitEvent, part: VoxelPart, target: int) -> Dictionary:
	var point := hit.point
	check(is_instance_valid(part) and is_instance_valid(part.fighter)
		and part.fighter.get_instance_id()==target and point.is_finite(),"real material and finite position")
	return {"target":part.fighter.get_instance_id(),"part":part.get_instance_id(),
		"at":[point.x,point.y,point.z],"school":hit.school,"kind":hit.kind,"momentum":hit.momentum()}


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


func _supply_bench(id: String, yard: Courtyard, f: Fighter, target: Vector3) -> void:
	if id not in ["pop_up","herder"]:
		return
	const Shelf := preload("res://scripts/duel/pairs/prop_stock.gd")
	var at := f.torso.global_position
	if Shelf.nearest(yard,at,false).is_empty():
		var slab := BoxShape3D.new()
		slab.size = Vector3(0.89,0.73,0.43)
		var base := foot_of(f) + at.direction_to(target).cross(UP).normalized() * 1.87
		Breakable.make(yard,"env_bench","wood",base,0.0,slab,UP*0.37,[],{},false)
		await Kit.steps(self,3)
	check(not Shelf.nearest(yard,f.torso.global_position,false).is_empty(),id + " has tangible, reachable stock")

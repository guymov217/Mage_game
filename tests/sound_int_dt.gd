extends "res://tests/pair_robe_kit.gd"
## godot --headless --fixed-fps 120 --path . -- --probe sound_int_dt
const BATCH := ["ash_newt", "hearth_hound", "firewild"]
const Watch := preload("res://tests/runner.gd").ScriptWatch
const HOLD := 144
const RECEIPT := {"ash_newt": "pressure", "hearth_hound": "pressure", "firewild": "paid_off"}
const MindCards := preload("res://scripts/duel/pairs/mind_lots.gd")
const ToneCards := preload("res://scripts/duel/pairs/tone_lots.gd")
const DRAW_IDS := {"mind_lot":"light","view_lot":"psychic","tone_lot":"sound","last_crash":"sound"}
const STOCK := ["evil_eye","unwatched","dance","prop_blast"]
const SKY := ["fault_bell"]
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
	var expected := 6*BATCH.size() if selector.is_empty() else selected.size()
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
		m = await duel()
		await lane(m,4.32 if id=="unwatched" else 5.89,5.0)
		if scene=="duel" or id in SKY:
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
	var shield_piece := {}
	var voices := []
	var marks := {}
	var material := {}
	var observed := {}
	var robes := [_fv_robe(pen.wizard)]
	if m!=null:
		robes.append(_fv_robe(m.wizard(1)))
	var original_hit := {}
	var card_receipt := {"actors":[],"releases":[]} if id in DRAW_IDS else {}
	var supplies := []
	var overhead := {}
	var is_block := ward!=null and id not in SKY
	if id in STOCK:
		# Same real wood fixture as ClutterKit. Every item is bound to a
		# Breakable before any gesture. No contact, damage or debit is injected.
		var a: Vector3 = pen.wizard.f.torso.global_position
		var axis: Vector3 = (f.torso.global_position-a).slide(UP).normalized()
		var stations: Array[Vector3] = []
		if d:
			for offset: float in [1.31,2.63,4.83]:
				stations.append((f as Creature).pos()-axis*offset-axis.cross(UP)*1.12)
		else:
			stations.append(foot_of(pen.wizard.f)+axis.cross(UP)*1.17)
			if id=="dance":
				stations.append(foot_of(f)-axis*0.59+axis.cross(UP)*0.62)
			if not is_block and id in ["unwatched","evil_eye"]:
				var rival: Wizard = m.wizard(1)
				var facing := axis if id=="unwatched" else -axis
				rival.face_yaw = atan2(facing.x,facing.z)
				m.inputs[1].cam.yaw = rival.face_yaw
		for at: Vector3 in stations:
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.43,0.62,0.46)
			var b := Breakable.make(court,"ac_low_wall","wood",at,0.0,shape,UP*0.36,[],{},false,0.31)
			b.has_chunk_model = false
			supplies.append(b.get_instance_id())
		await Kit.steps(self,2)
	if m!=null and id in DRAW_IDS and (not ward or opening):
		_deck_seed(m,lead+"+"+answer,DRAW_IDS[id],form)
	var owner_serial: int = home.serial+1
	var held_samples := 0
	home.said.connect(func(actor: Node, name_: String):
		if actor.cast_id!=owner_serial:
			return
		var uid := actor.get_instance_id()
		if uid!=w.release:
			var root_actor: Node = actor.get_parent()
			if not is_instance_valid(root_actor) or root_actor.get_instance_id()!=w.release or id not in DRAW_IDS:
				return
			if not check(actor.source==pen.wizard.f and actor.trial_id==w.trial and actor.cast_id==root_actor.cast_id
					and actor.get_meta(&"rolled_receipt","")==lead+"+"+answer,"original paid child"):
				return
			if not is_same(root_actor.told,actor.told):
				return
		if id in SKY and ward and name_=="paid_off" and overhead.is_empty():
			check(ward.up and ward.hp==hp and ward.strikes.size()==strike_start,"frontal Ward up on overhead arrival")
			overhead["landed"]=true
		if not observed.has(name_):
			observed[name_] = snappedf(float(actor.age),0.0001)
		if name_==RECEIPT[id] and actor.told[name_] is int and actor.told[name_]==w.target:
			marks[name_] = w.target
		if name_=="quarry" and id=="unwatched" and (d!=null or is_block):
			# ClutterKit's illuminated stool cannot hide from a facing
			# defender. The same actor must then physically reach the Ward.
			var tool: Node3D = actor.walkers.back()
			actor.lit_segment(tool.global_position-UP*0.11,tool.global_position+UP*0.16,0.18)
		if name_=="paid_off":
			var receiver: Fighter = actor.told[name_]
			if check(is_instance_valid(receiver) and receiver.get_instance_id()==w.target,"effect on the paid enemy"):
				if RECEIPT[id]=="paid_off":
					marks["paid_off"]=w.target
				rewards.append({"serial":actor.cast_id,"target":receiver.get_instance_id(),"time":snappedf(sd.clock,0.001)})
		elif name_=="ward":
			# Physical projectiles debit via SpellPhysics before PropDrive
			# reports the block. The piece owns the defender receipt.
			if id=="prop_blast" and is_block and ray:
				for piece: SolidPieces.Piece in actor.thrown:
					if piece.ward_hit and piece.ward_f==w.target and actor._same_charge(piece):
						check(actor.get_instance_id()==w.release and piece.cast==owner_serial and piece.caster==pen.wizard.f
							and piece.get_meta(&"unique_pair")==actor and actor.prop.get("id",0)!=0 and actor.prop.get("kg",0.0)>0.0
							and actor.prop.get("id",0) in supplies and shield_piece.is_empty(),"same actor, prop, shield and thrown piece")
						shield_piece["owner"]=actor.get_instance_id()
						shield_piece["target"]=piece.ward_f
						shield_piece["cast"]=piece.cast
			debit["serial"]=actor.cast_id
			debit["time"]=snappedf(sd.clock,0.001))
	var landed_at := []
	var affected_at := []
	home.child_entered_tree.connect(func(child: Node) -> void:
		if child.get_instance_id() == w.release and child.cast_id==owner_serial:
			if id in DRAW_IDS:
				child.child_entered_tree.connect(func(card_actor: Node) -> void:
					if card_actor.get_meta(&"rolled_receipt","")!=lead+"+"+answer:
						return
					var hit_key: String = card_actor.spec.subject+"+"+card_actor.spec.payload
					var defn: Dictionary = MindCards.row(home.table(),hit_key) if "psychic" in [lead,answer] else ToneCards.row(home.table(),hit_key)
					if check(card_actor.get_parent()==child and card_actor.cast_id==owner_serial and card_actor.trial_id==w.trial and card_actor.source==pen.wizard.f
							and card_actor.ev.stroke==child.ev.stroke and card_actor.ev!=child.ev and card_actor.ev.spec==card_actor.spec and card_actor.spec.form==form
							and card_actor.get_script().resource_path==defn.get("script","") and card_actor.get_instance_id() not in card_receipt.actors
							and card_actor.budget<=child.budget+0.001,"distinct native child under original cap"):
						card_receipt.actors.append(card_actor.get_instance_id())
						card_receipt.releases.append(hit_key))
			child.body_affected.connect(func(body: Fighter) -> void:
				check(body.get_instance_id() == w.target,"effect receiver")
				affected_at.append(snappedf(sd.clock,0.001))))
	# CreatureDirector rebuilds the hit for AI with caster_id -1.
	# The trial maps to the paid event, while audio retains the original slot.
	if d:
		d.impact_landed.connect(func(h: HitEvent, a: Creature, p: VoxelPart, res: Dictionary, trial: int):
			if trial == w.trial and trial > 0:
				check(a == f and p.fighter == f and d.projectiles.event_for(trial)==pen.last_event,"trial receiver")
				# The director consumes the waiting list before emitting this signal.
				# Its in-flight spell retains the exact source HitEvent, including the real hit point.
				var spell: SpellSpec = d._blow.get("spec")
				if check(spell!=null and d._blow.id==w.target and spell.has_meta(&"pair_contact"),"trial contains original physical hit"):
					var earlier: HitEvent = spell.get_meta(&"pair_contact")
					check(earlier.point.is_equal_approx(h.point) and earlier.school==h.school and earlier.kind==h.kind,"trial hit geometry")
					_fv_native(material,original_hit,earlier,pen,w,lead,answer)
				surfaces.append(_surface(h,p,w.target))
				hits.append(_accepted(res))
				landed_at.append(snappedf(sd.clock,0.001)))
		look(d,f.pos())
	else:
		court.hits.landed.connect(func(h: HitEvent, body: Fighter, p: VoxelPart, res: Dictionary):
			if h.get_meta(&"pair","") == lead + "+" + answer:
				check(body == f and p.fighter == f and h.caster_id == pen.wizard.f.slot,"duel receiver")
				_fv_native(material,original_hit,h,pen,w,lead,answer)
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
	var first_path := _sheet(pen,symbols,form,0,size)
	# Distinct real gestures only if the first impact stops exactly on 75.
	if id=="hearth_hound" and form=="bolt" and ward!=null and not opening:
		# A second full-size pen gesture from neutral. Do not tap for an
		# echo, top up mana, refresh the shield, or retry a failed read.
		await get_tree().physics_frame
		if not check(ci.can_begin(ci.wand_hand()) and ci.state()=="idle" and is_zero_approx(ci.arm_load)
				and ward.up and ward.hp==75.0 and ward.strikes.size()==1,
				"uninterrupted second press state="+ci.state()+" load="+str(ci.arm_load)):
			return {}
		first_path = _sheet(pen,symbols,form,1,0.257)
	var cursor := pen.events.size()
	await draw_wall_grid([ci],[first_path])
	if not check(_fv_receipt(ci,first_path,symbols,cursor,form),"first live stroke, one payment and exact sample clock, opening="+str(opening)+" read="+str(pen.read_as)):
		return {}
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
	if m!=null:
		for seat in 2:
			var rival: Fighter = m.wizard(seat).f
			check(rival.armor_cells(rival.by_name.keys())==robes[seat].cells and rival.armor_weight()==0.0,"no armor before or after contact")
	ci.press(ci.wand_hand())
	# The director launches a creature trial on the next physics tick.
	# Real Ward interception still has to be read before retirement.
	if d!=null:
		await frames(1)
	# An intercepted paid Bolt retires on the same tick. Capture its
	# real event and dictionaries synchronously, before freeing.
	var c: Node = home.last
	if not _paid_sweep(w,pen,c,id):
		ci.unpress(ci.wand_hand())
		return {}
	var ev: CastEvent = c.ev
	var rolled := card_receipt
	if id in DRAW_IDS:
		_ticket_of(c,ev,id,lead,answer,form,rolled,d==null)
	var cash := "mana"
	var ex := Grammar.extras(ev.spec)
	var price := 1.0
	for factor: Variant in ex.cost_parts.values():
		price *= float(factor)
	var ticket := {"quote":price,"arm":0,"opening":0.0,"share":0.0}
	check(not ex.get("paid_in_blood",false),"ordinary mana")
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
	# Preserve the original object receipt even when the impact retires the actor.
	var launched: Dictionary = c.prop.duplicate() if id=="prop_blast" else {}
	var seed_bolt: SolidPieces.Piece
	var seed_trace := {}
	if id=="firewild" and not ray and is_block:
		for shot: SolidPieces.Piece in SolidPieces.current.pieces:
			if shot.caster==pen.wizard.f and shot.cast==serial and shot.get_meta(&"unique_pair",null)==c:
				check(seed_bolt==null and shot.school=="fire" and not shot.ward_hit,"one launched seed before guard")
				seed_bolt = shot
		check(seed_bolt!=null,"actual seed launched by the paid actor")
	if d==null:
		await frames(1)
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
		if overhead.get("landed",false) and not overhead.has("released"):
			var opponent: CasterInput = m.inputs[1]
			opponent.unpress(1-opponent.wand_hand())
			overhead["released"]=true
		if contact_tick < 0 and (not hits.is_empty() or (ward and ward.strikes.size() > strike_start)):
			contact_tick = tick
			if seed_bolt!=null and check(seed_bolt.ward_hit and seed_bolt.ward_f==w.target and seed_bolt.cast==serial
					and seed_bolt.caster==pen.wizard.f and ward.strikes.size()==strike_start+1 and debit.is_empty(),"same seed hit the real defender"):
				seed_trace = {"id":seed_bolt.id,"serial":seed_bolt.cast,"owner":seed_bolt.caster.get_instance_id(),"target":seed_bolt.ward_f,"school":seed_bolt.school}
				debit["serial"]=seed_bolt.cast
				debit["time"]=snappedf(sd.clock,0.001)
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
	if m!=null:
		for seat in 2:
			var rival: Fighter = m.wizard(seat).f
			check(rival.armor_cells(rival.by_name.keys())==robes[seat].cells and rival.armor_weight()==0.0,"no armor before or after contact")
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
	if is_block:
		check(debit.get("serial",0)==serial and rewards.is_empty(),"one paid release owned this block")
		shield_link="seed" if not seed_trace.is_empty() else ("actor" if blocked.has(w.target) else "")
		if id=="prop_blast" and ray and not blocked.has(w.target):
			if check(shield_piece.get("owner",0)==w.release and shield_piece.get("target",0)==w.target and shield_piece.get("cast",0)==serial,
					"the thrown object owns this shield contact"):
				shield_link="actor"
	else:
		check(debit.is_empty() and not rewards.is_empty() and marks.get(RECEIPT[id],-1)==w.target
			and notes.has("paid_off") and (d!=null or w.landed),"damage and pressure on this receiver")
		check(rewards.size()==affected_at.size(),"each body effect names its recipient")
	check(marks.is_empty() if is_block else marks.size()==1 and marks.get(RECEIPT[id],0)==w.target,"specific body contact or clean block")
	if not is_block:
		var native: Dictionary = material.get("native",{})
		var direct: HitEvent = original_hit.get("event")
		if check(direct!=null and not native.is_empty(),"original hit recorded"):
			var rolled_uid := int(direct.get_meta(&"rolled_actor",0))
			native["serial"]=serial
			native["safe"]=bool(direct.get_meta(&"bone_safe",false))
			native["school_trial"]=bool(direct.get_meta(&"school_trial",false))
			native["delegate"]=rolled_uid
			check(native.actor==w.release and native.target==w.target,"accepted trial and paid target")
			if id in DRAW_IDS:
				var index: int = rolled.actors.find(rolled_uid)
				check(index>=0 and direct.school in rolled.releases[index].split("+"),"actual native child hit")
			else:
				check(rolled_uid==0 and direct.school in [lead,answer],"one paid actor")
			if id=="prop_blast":
				var item: int = launched.get("id",0)
				check(item in supplies and launched.get("kind")=="wood" and float(launched.get("kg",0.0))>0.0
					and direct.get_meta(&"origin_piece",-1)==item and notes.has("lifted"),"stock ID on projectile")
				material["stock"]=item
			if id=="unwatched":
				var board: Dictionary = notes.get("chair_landed",{})
				var piece := int(direct.get_meta(&"origin_piece",0))
				if check(piece in supplies and board.get("piece",0)==piece and notes.get("woke",0)==piece,"same wooden chair on arrival"):
					check(direct.part==board.limb and direct.point.is_equal_approx(board.at) and board.pilot==direct.caster_id,"same limb and exact point")
					material["stock"]=piece
			if id in SKY and ward:
				check(overhead.get("released",false) and hp==100.0 and ward.hp==hp and ward.strikes.size()==strike_start
					and ward.cues.size()==cue_start and pane.is_empty() and not notes.has("ward"),"intact frontal Ward")
	if is_block:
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
		check(ward.hp < hp and is_equal_approx(hp - ward.hp,cost) and (notes.has("ward") or (shield_link=="seed" and strikes.size()==1 and strikes[0].school==seed_trace.school)),"Ward cost")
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
		"payment":cash,"ticket":ticket,"robes":robes,"rolled":rolled,"material":material,"mana_debit":mana_debit,"blood_debit":blood_debit,
		"wound_bleed":ev.wound_bleed,"blood_drain":blood_drain,"charged_debt":charged_debt,
		"ward_strikes":ward.strikes.size()-strike_start if ward else 0,"drain":drain,"pane":pane,"trial":w.trial,"times":times,
		"moved":moved,"events":events,"live":live,"hits":hits,"impacts":impacts,"loss":loss,
		"serial":serial,"target":w.target,"surfaces":surfaces,"rewards":rewards,
		"pressure":notes.get("pressure",0),"debit":debit,"shield_link":shield_link,"seed_block":seed_trace,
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

func _fv_robe(body: Wizard) -> Dictionary:
	var f: Fighter = body.f
	var plates := 0
	for part: VoxelPart in f.parts:
		for ad: Dictionary in part.get_meta(&"armor",[]):
			if not Fighter._cosmetic(ad.id):
				plates+=1
	var cells := f.armor_cells(f.by_name.keys())
	var mass := f.armor_weight()
	var extra := 0
	for item: Variant in f.weapons.values():
		if item!=null and item!=body._wand:
			extra+=1
	var standard: bool = is_instance_valid(body._wand) and body.held_wand()==body._wand
	check(mass==0.0 and plates==0 and cells.all==0 and cells.on==0 and extra==0 and standard,"wizard in ordinary robe with original wand")
	return {"slot":f.slot,"body":f.get_instance_id(),"plates":plates,"cells":cells,"kg":mass,"extra":extra,"wand":standard}


func _fv_native(proof: Dictionary,original: Dictionary,h: HitEvent,pen: Caster,w: Dictionary,lead: String,answer: String) -> void:
	if original.has("event"):
		return
	check(h.get_meta(&"pair","")==lead+"+"+answer and h.caster_id==pen.wizard.f.slot and h.point.is_finite() and h.momentum()>0.0
		and not h.part.is_empty(),"actual source blow")
	original["event"]=h
	proof["native"]={"pair":h.get_meta(&"pair",""),"target":w.target,"actor":w.release,"at":[h.point.x,h.point.y,h.point.z],
		"school":h.school,"kind":h.kind,"momentum":h.momentum(),"part_name":h.part}


func _ticket_of(c: Node,ev: CastEvent,id: String,lead: String,answer: String,form: String,rolled: Dictionary,is_wizard: bool) -> void:
	var mind := "psychic" in [lead,answer]
	var token: StringName = MindCards.TICKET if mind else ToneCards.TICKET
	var ticket: Dictionary = ev.spec.get_meta(token,{})
	if not check(not ticket.is_empty() and ev.stroke.get_meta(token,{})==ticket and ticket.serial==c.cast_id
			and ticket.form==form and ticket.payer==c.source.get_instance_id() and ticket.origin==lead+"+"+answer and ticket.tickets.size()==1
			and ticket==c.ticket,"one paid deal on the original stroke"):
		return
	var first := lead=="chaos"
	var cfg: Dictionary = Tuning.value(c.home.table()[ticket.origin].tuning)
	var seed_value: int = c.home.room.seed_of()
	var card: Dictionary = ticket.tickets[0]
	var order: String = card.order
	var opts: Array
	var offered: Dictionary
	if mind:
		var full := MindCards.pool(c.home.table(),form,first,bool(ticket.stock),bool(ticket.slots),bool(ticket.arm))
		opts = MindCards.narrow(full,card.known,first)
		offered = MindCards.draw(opts,cfg,ticket.serial,seed_value,first)
	else:
		opts = ToneCards.pool(c.home.table(),form,first,bool(ticket.stock),bool(ticket.slots))
		offered = ToneCards.draw(opts,cfg,ticket.serial,seed_value,first)
	var pick := {"id":card.id,"order":order,"hint":card.hint}
	check(offered==pick and card.id in opts and ticket.deck==opts and ticket.seed==seed_value,"issued native ticket")
	if is_wizard and ticket.serial==200000001:
		check(card.id==DRAW_IDS[id],"ordinary room outcome")
	var expected := MindCards.Price.tariff(order)
	var cost: Dictionary = Grammar.extras(ev.spec).cost_parts
	check(not opts.is_empty() and ticket.count==opts.size() and ticket.price==expected and is_equal_approx(float(expected.base),float(cost.base))
		and is_equal_approx(float(expected.tier),float(cost.tier)),"live registered offer and exact tariff")
	rolled.merge({"receipt":ticket.origin,"price":ticket.price.base,"tier":ticket.price.tier,"serial":ticket.serial,"cast_id":c.cast_id,
		"count":ticket.count,"seed":seed_value,"stock":int(ticket.stock),"slots":bool(ticket.get("slots",false)),"card":pick,
		"viewer":int(card.get("viewer",0)),"payer":ticket.payer,"trial":c.trial_id,"order":order,"pool":opts})


func _deck_seed(m: DuelMatch,key: String,id: String,form: String) -> void:
	var first := key.begins_with("chaos+")
	var mind := key.contains("psychic")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var home := pairs_of(m)
	var probe := SpellSpec.new()
	probe.subject = key.split("+")[0]
	probe.payload = key.split("+")[1]
	probe.form = form
	var point := m.wizard(1).f.torso.global_position
	var offered := MindCards.deal(home,probe,m.wizard(0).f,point,home.serial+1) if mind else ToneCards.deal(home,probe,m.wizard(0).f,point,home.serial+1)
	if not check(not offered.is_empty() and id in offered.deck,"a real room can roll "+id):
		return
	for seed_value in range(1,55001):
		var card := MindCards.draw(offered.deck,cfg,home.serial+1,seed_value,first) if mind else ToneCards.draw(offered.deck,cfg,home.serial+1,seed_value,first)
		if card.id==id:
			m.opts["seed"] = seed_value
			return
	check(false,"a native seed selects the intended launch")


static func _fv_receipt(ci: CasterInput, path: Stroke, symbols: Array, first_event: int, ending: String) -> bool:
	var actual := ci.last_stroke
	if actual==null or not ci.frame_clock or actual.size()!=path.size() or path.size()<3:
		print("FV_INPUT invalid sample count ",-1 if actual==null else actual.size()," planned ",path.size()," state ",ci.state())
		return false
	var drift := 0.0
	var clock_error := 0.0
	var ties := 0
	for k in range(1,path.size()):
		if actual.times[k]<=actual.times[k-1]:
			ties+=1
		drift = maxf(drift,(actual.points[k]-actual.points[0]).distance_to(path.points[k]-path.points[0]))
		clock_error = maxf(clock_error,absf(actual.times[k]-path.times[k]))
	var caster := ci.caster
	var input_result: String = caster.read_as
	var opts := caster.read_opts()
	var sheet: RecognitionResult = caster.recognizer.recognize(path,opts)
	var paid := false
	var order := GlyphBank.school_of(symbols[0])+"+"+GlyphBank.school_of(symbols[1])
	var charged := ""
	var instant := ""
	# Only the live sweep supplies a pre-draw event cursor. Films and
	# paired duel hands still require the paid spell at the wand tip.
	var ev: CastEvent = caster.last_event
	var fresh := first_event == -1 or caster.events.size() == first_event + 1
	if fresh and ev!=null and not caster.events.is_empty() and caster.events[-1]==ev \
			and ev.caster==caster.wizard and ev.stroke==actual and ev.result!=null and ev.spec!=null:
		var name_on_cast := ev.spec.subject+"+"+ev.spec.payload+"/"+ev.spec.form
		# Only fired forms wait at the wand. Nova leaves on release in both control modes.
		var waits_for_aim := caster.draw_then_aim and Caster.is_fired_form(ending)
		if waits_for_aim and ci.charged() and caster.charge.ev==ev \
				and ev.charged_at==ev.time and ev.fired_at<0.0 and ev.out_time<0.0:
			charged = name_on_cast
		elif first_event>=0 and not waits_for_aim and not ci.charged() \
				and ev.charged_at<0.0 and not ev.auto_fired and ev.fired_at==ev.time and ev.out_time==ev.time:
			instant = name_on_cast
		paid = (ev.mana_after<ev.mana_before or ev.blood_debt>0.0) and not ev.result.echo \
			and ev.spec.quality==RecognitionResult.Quality.CLEAN and ev.result.ending==ending and not ev.spec.backfire
	var release_error := absf(actual.released_at*HZ-_wall_release_tick(path))
	print("FV_INPUT ",JSON.stringify({"order":order,"pressed":ending,"sheet":sheet.ending,"actual":input_result,
		"charged":charged,"instant":instant,"paid":paid,"fresh":fresh,"mana":caster.pool.mana,
		"echo":ev.result.echo if ev!=null and ev.result!=null else null,
		"ties":ties,"clock_error":clock_error,"drift":drift,"release_error":release_error,
		"quality":ev.result.quality if ev!=null and ev.result!=null else -1}))
	return sheet.ending==ending and input_result==ending and (charged==order+"/"+ending or instant==order+"/"+ending) and paid and ties==0 \
		and clock_error<0.00001 and drift<0.02 and release_error<0.001

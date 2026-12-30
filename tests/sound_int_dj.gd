extends "res://tests/pair_robe_kit.gd"
## godot --headless --fixed-fps 120 --path . -- --probe sound_int_dj
const BATCH := ["volatile", "patchwork", "lucky_prop", "spinning_prop", "carousel", "flip_drop"]
const Watch := preload("res://tests/runner.gd").ScriptWatch
const HOLD := 144
const RECEIPT := {"volatile": "pressure", "patchwork": "pressure", "lucky_prop": "pressure", "spinning_prop": "pressure", "carousel": "pressure", "flip_drop": "pressure"}
const DjBrass := preload("res://scripts/duel/pairs/brass_lots.gd")
const DjDraw := preload("res://scripts/duel/pairs/prop_draw_lots.gd")
const DjWheel := preload("res://scripts/duel/pairs/wheel_lots.gd")
const DRAW_IDS := {"volatile": "water", "patchwork": "water", "lucky_prop": "arcane", "spinning_prop": "fire", "orb_wheel": "space", "light_lot": "telekinesis"}
const WOOD := ["lucky_prop", "spinning_prop", "ceiling_drop", "twin_fall"]
const CHILDREN := ["patchwork", "lucky_prop", "spinning_prop", "light_lot"]
const TIMBER := ["twin_fall"]
const SKY := ["flip_drop"]
const SURFACE := {"volatile": "contact"}
const RIDERS := {"carousel": ["orbit"]}
const SITES := {"flip_drop": ["marker", "landed"]}
const SPAN := {}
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
		var key: String = GlyphBank.school_of(BOOK[id][0])+"+"+GlyphBank.school_of(BOOK[id][1])
		m = await duel({"seed":brass_seed(key,DRAW_IDS[id],form)} if id in ["volatile","patchwork"] else {})
		await lane(m,8.54 if id=="volatile" and form=="beam" and scene=="duel" else 5.86,5.93)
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
	var voices := []
	var marks := {}
	var material := {}
	var observed := {}
	var robes := [_dj_robe(pen.wizard)]
	if m!=null:
		robes.append(_dj_robe(m.wizard(1)))
	var rolled_speed := 0.0
	var original_hit := {}
	var card_receipt := {"actors":[],"script":""} if id in DRAW_IDS else {}
	var supplies := []
	var carrier := {}
	var overhead := {}
	var is_block := ward!=null and id not in SKY
	if id in WOOD:
		var a: Vector3 = pen.wizard.f.torso.global_position.slide(UP)
		var b := f.torso.global_position.slide(UP)
		var across := (a-b).normalized()
		var flank := across.cross(UP) if d else Vector3.BACK
		supplies.append(_wood_item(court,a+flank*1.17))
		supplies.append(_wood_item(court,b+flank*(2.72 if d and id=="spinning_prop" and ray else 1.17)))
		if d:
			for step: float in [1.31,2.63,4.83]:
				supplies.append(_wood_item(court,b+across*step+flank*(2.74 if id=="spinning_prop" and ray else 1.12)))
		await Kit.steps(self,2)
	if m!=null and (not ward or opening):
		if id in ["lucky_prop","spinning_prop"]:
			prop_draw_seed(m,lead+"+"+answer,DRAW_IDS[id],form,0)
		elif id in ["orb_wheel","light_lot"]:
			wheel_seed(m,lead+"+"+answer,DRAW_IDS[id],form)
	var owner_serial: int = home.serial+1
	var held_samples := 0
	# Read the target while the node still exists. An AI death or a
	# delayed effect cannot retroactively grant a different actor credit.
	home.said.connect(func(actor: Node, name_: String):
		if actor.cast_id!=owner_serial:
			return
		var uid := actor.get_instance_id()
		if uid!=w.release:
			var root_actor: Node = actor.get_parent()
			if not is_instance_valid(root_actor) or root_actor.get_instance_id()!=w.release or id not in CHILDREN:
				return
			if not check(actor.source==pen.wizard.f and actor.trial_id==w.trial and actor.cast_id==root_actor.cast_id and is_same(actor.blocked,root_actor.blocked)
					and (actor in root_actor.plays or (id=="spinning_prop" and actor==root_actor.hand and actor.ev==root_actor.ev and actor.get_meta(&"rolled_arrival",false) and is_same(actor.struck,root_actor.struck) and is_same(actor.told,root_actor.told))) and actor.get_meta(&"rolled_receipt","")==lead+"+"+answer,
					"original child and paid receipt"):
				return
		if name_=="orders" and id in CHILDREN and uid==w.release:
			var child: Node = actor.plays.back()
			if check(is_instance_valid(child) and actor.told.orders==actor.roll_ids and actor.roll_ids.back()==actor.settled and actor.told.paid_orders==1
					and actor.plays.size()==actor.roll_ids.size() and child.get_parent()==actor and child.cast_id==actor.cast_id and child.ev.spec==child.spec and child.ev!=actor.ev
					and child.source==actor.source and child.ev.stroke==actor.ev.stroke and child.trial_id==actor.trial_id
					and child.spec.subject+"+"+child.spec.payload==actor.settled and child.spec.form==form
					and child.get_meta(&"rolled_receipt","")==lead+"+"+answer and is_same(child.struck,actor.struck)
					and is_same(child.blocked,actor.blocked) and child.budget<=actor.budget+0.001 and actor.budget<=home.room.limits().max_J+0.001,
					"physical native actor under original cap"):
				var child_name: String = child.get_script().resource_path.get_file().get_basename()
				check(card_receipt.script in ["",child_name] and child.get_instance_id() not in card_receipt.actors,"distinct delegate of the same outcome")
				card_receipt.script=child_name
				card_receipt.actors.append(child.get_instance_id())
		if SURFACE.get(id,"")==name_ and not material.has("part"):
			var piece := actor.told[name_] as VoxelPart
			if check(is_instance_valid(piece) and piece.fighter==f and f.get_instance_id()==w.target,"actual target limb"):
				material.merge({"part":piece.get_instance_id(),"part_name":String(piece.part_name),"target":w.target},true)
		if not is_block and name_ in SITES.get(id,[]) and not material.get("sites",{}).has(name_):
			var at: Vector3 = actor.told[name_]
			if check(at.is_finite(),"finite marked site"):
				if not material.has("sites"):
					material["sites"]={}
				material.sites[name_]=[at.x,at.y,at.z]
		if not is_block and id in WOOD and not material.has("stock"):
			var item := 0
			if id=="ceiling_drop" and name_=="watching" and actor.told.watching==w.target:
				item=actor.claimed.get(w.target,0)
			elif id=="twin_fall" and name_=="together":
				item=actor.told.together
			elif id=="lucky_prop" and name_=="carrier":
				item=actor.told.carrier
			elif id=="spinning_prop" and name_=="nipped":
				item=actor.told.nipped
			elif id=="spinning_prop" and name_=="figure":
				item=actor.told.figure
			if item!=0 and check(item in supplies,"the actual supplied wooden object"):
				material["stock"]={"item":item,"room":supplies.duplicate()}
		if name_=="paid_off" and d:
			for queued: Dictionary in actor.home.room.waiting:
				if queued.a==f and queued.cast==actor and queued.id==w.trial and float(queued.J)>0.0 and queued.spec==actor.spec and queued.at.is_equal_approx(queued.contact.point):
					_dj_native(material,original_hit,queued.contact,pen,w,lead,answer)
		if id=="flip_drop" and ward and name_=="paid_off" and overhead.is_empty():
			check(ward.up and ward.hp==hp and ward.strikes.size()==strike_start,"frontal Ward still up when hit from above")
			overhead["landed"]=true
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
			if (id in TIMBER or (id=="lucky_prop" and actor.spec.payload in ["arcane","space"] and "prop" in actor)) and actor.prop.get("id",0) in supplies:
				for piece: SolidPieces.Piece in actor.thrown:
					if piece.ward_hit and piece.ward_f==w.target and piece.cast==actor.cast_id and piece.get_meta(&"unique_pair")==actor and piece.caster==actor.source and piece.school=="animation" and piece.mass_kg>0.0:
						check(carrier.is_empty(),"one physical block")
						carrier.merge({"piece":piece.get_instance_id(),"target":piece.ward_f,"serial":piece.cast,"kg":piece.mass_kg,"prop":int(actor.prop.id),"school":piece.school})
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
				check(a == f and p.fighter == f and d.projectiles.event_for(trial)==pen.last_event,"trial receiver")
				var paid_parent: Node = instance_from_id(w.release)
				if is_instance_valid(paid_parent) and id in CHILDREN:
					paid_parent=paid_parent.actor
				if is_instance_valid(paid_parent) and ("_bench_contacts" in paid_parent or "_wisp_hits" in paid_parent):
					var is_wisp: bool = "_wisp_hits" in paid_parent
					var pending: Dictionary = paid_parent._wisp_hits.waiting if is_wisp else paid_parent._bench_contacts.waiting
					for earlier: HitEvent in pending:
						var q: Dictionary = pending[earlier]
						var arrival: Dictionary = earlier.get_meta(&"forge_arrival",{})
						if q.f!=a or q.h!=earlier or q.get("arrival",{}).get("h")!=earlier or arrival.get("target")!=w.target or arrival.get("trial")!=trial:
							continue
						if not is_wisp and arrival.get("receiver")!=p:
							continue
						if is_wisp and (not is_instance_valid(q.p) or q.p.fighter!=a or q.arrival.get("f")!=a or q.arrival.get("p")!=q.p or earlier.get_meta(&"rolled_actor",0)!=paid_parent.get_instance_id()):
							continue
						if earlier.point.is_equal_approx(h.point) and earlier.school==h.school and earlier.part==String(q.p.part_name):
							_dj_native(material,original_hit,earlier,pen,w,lead,answer)
				surfaces.append(_surface(h,p,w.target))
				hits.append(_accepted(res))
				landed_at.append(snappedf(sd.clock,0.001)))
		look(d,f.pos())
	else:
		court.hits.landed.connect(func(h: HitEvent, body: Fighter, p: VoxelPart, res: Dictionary):
			if h.get_meta(&"pair","") == lead + "+" + answer:
				check(body == f and p.fighter == f and h.caster_id == pen.wizard.f.slot,"duel receiver")
				_dj_native(material,original_hit,h,pen,w,lead,answer)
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
	if m!=null:
		for seat in 2:
			var rival: Fighter = m.wizard(seat).f
			check(rival.armor_cells(rival.by_name.keys())==robes[seat].cells and rival.armor_weight()==0.0,"no armor before or after contact")
	ci.press(ci.wand_hand())
	await frames(1)
	var c: Node = home.last
	if not _paid_sweep(w,pen,c,id):
		ci.unpress(ci.wand_hand())
		return {}
	var ev: CastEvent = c.ev
	var rolled := card_receipt
	if id in DRAW_IDS:
		_ticket_of(c,ev,id,lead,answer,form,rolled,d==null)
	var moving_prop: bool = id in TIMBER or (id=="lucky_prop" and rolled.get("order") in ["animation+arcane","animation+space"])
	if moving_prop:
		var ram: Node = c if id in TIMBER else c.actor
		check(ram.prop.get("id",0) in supplies and int(ram.prop.id)>0 and ram.prop.get("kind","")=="wood" and c.told.has("lifted") and not ram.prop.has("body"),"real wood taken")
		material.merge({"id":int(ram.prop.id),"kg":float(ram.prop.get("kg",0.0))})
	var cash := "mana"
	var ex := Grammar.extras(ev.spec)
	var price := 1.0
	for factor: Variant in ex.cost_parts.values():
		price *= float(factor)
	var ticket := {"quote":price,"arm":0,"opening":0.0,"share":0.0}
	if id in DRAW_IDS and rolled.get("blood",false):
		var tariff := float(ex.cost_parts.base)
		var base := float(Grammar.school("blood").base_cost)
		ticket.share=minf(1.0,base/tariff)
		cash="split" if ticket.share<1.0 else "blood"
		check(ex.paid_in_blood and is_equal_approx(base,12.0) and tariff==rolled.price and rolled.arm
				and ex.get("hound_price",false),"actual blood share")
		var side := CastBody.side_of(ev.hand)
		var fore: VoxelPart = pen.wizard.f.arm[side].fore
		if check(is_instance_valid(fore) and fore.fighter==pen.wizard.f and not fore.missing and not fore.severed and fore.bleed>0.0 and ev.open_cut>0.0,"personal casting-arm wound"):
			ticket.arm=fore.get_instance_id()
			ticket.opening=ev.open_cut
	else:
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
		if id in DRAW_IDS and d==null and not is_block and not rewards.is_empty():
			rolled_speed=maxf(rolled_speed,f.torso.linear_velocity.length())
		if overhead.get("landed",false) and not overhead.has("released"):
			var opponent: CasterInput = m.inputs[1]
			opponent.unpress(1-opponent.wand_hand())
			overhead["released"]=true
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
		shield_link="actor" if blocked.has(w.target) else ""
		if moving_prop and not carrier.is_empty():
			if check(carrier.get("serial",0)==serial and carrier.get("target",0)==w.target and carrier.get("prop",0)==material.get("id",-1),"same physical wood block"):
				material["carrier"]=carrier
				shield_link="prop"
	else:
		check(debit.is_empty() and not rewards.is_empty() and marks.get(RECEIPT[id],-1)==w.target
			and notes.has("paid_off") and (d!=null or w.landed),"damage and pressure on this receiver")
		check(rewards.size()==affected_at.size(),"each body effect names its recipient")
	check(marks.is_empty() if is_block else marks.size()==1 and marks.get(RECEIPT[id],0)==w.target,"specific body contact or clean block")
	if not is_block:
		var native: Dictionary = material.get("native",{})
		var direct: HitEvent = original_hit.get("event")
		if check(direct!=null and not native.is_empty(),"original hit recorded"):
			var link := 0
			var rolled_uid := int(direct.get_meta(&"rolled_actor",0))
			native["serial"]=serial
			native["safe"]=bool(direct.get_meta(&"bone_safe",false))
			native["school_trial"]=bool(direct.get_meta(&"school_trial",false))
			native["delegate"]=rolled_uid
			check(native.actor==w.release and native.target==w.target,"accepted trial and paid target")
			# FigureCast marks its direct hit by limb, original actor and school.
			if id=="spinning_prop" and rolled.order=="fire+animation":
				var touched := notes.get("direct") as VoxelPart
				check(is_instance_valid(touched) and touched.fighter==f and String(touched.part_name)==native.part_name and direct.school=="fire","Cinder Chair direct contact")
			else:
				check(native.school_trial,"native school marker")
			if id in CHILDREN:
				check(rolled_uid>0 and rolled_uid in rolled.actors and direct.school in rolled.order.split("+"),"exact paid roll landed")
				if moving_prop:
					check(direct.get_meta(&"gauge_body",false) and direct.school=="arcane" and notes.get("carrier")==material.get("id"),"paid native ram")
					material["gauge"]=true
			else:
				check(rolled_uid==0 and direct.kind=="blunt","no delegation")
				if lead=="alchemy":
					link=int(direct.get_meta(&"transmute_owner",-1))
					check(link==w.release,"native school trace")
				if id in TIMBER:
					check(direct.get_meta(&"gauge_body",false) and direct.school==answer and int(notes.get("charges",0))>0,"physical carrier and actual charge")
					material["gauge"]=true
			native["link"]=link
		if id in SURFACE:
			check(material.get("target")==w.target and int(material.get("part",0))>0 and material.get("part_name")==native.get("part_name",""),"source and named limb agree")
		if id in RIDERS:
			for mark: String in RIDERS[id]:
				if notes.get(mark,-1)==w.target:
					material.merge({"rider":mark,"victim":notes[mark]})
					break
			check(material.get("victim")==w.target,"specific enemy rider")
		for tag: String in SITES.get(id,[]):
			check(material.get("sites",{}).has(tag),"site "+tag)
		if id in SKY:
			check(surfaces.any(func(s: Dictionary):return s.target==w.target and s.down>0.99 and s.school=="gravity"),"vertical hit")
			if ward:
				check(overhead.get("released",false) and hp==100.0 and ward.hp==hp and ward.strikes.size()==strike_start and ward.cues.size()==cue_start
					and pane.is_empty() and not notes.has("ward"),"frontal Ward remains intact")
		if id in DRAW_IDS and d==null:
			check(rolled_speed>0.7,"rolled recoil")
			material["speed_mps"]=rolled_speed
		if id=="orb_wheel":
			rolled.order=notes.get("rolled","")
			check(notes.has("settled_gate") and rolled.order.begins_with("levitation+") and rolled.order.trim_prefix("levitation+") in rolled.pool,"registered choice on real contact")
		if id=="volatile":
			check(int(notes.get("lit",0)) in range(1,1+(int(Tuning.value("lab.volatile").chain_n) if ray else 1)) and notes.has("timer"),"real lit bead within the form cap")
		if id=="springboard":
			check(float(notes.get("pad_up",0))>0.0,"actual spring launch")
		if id=="steel_disc":
			var bank: Vector3 = notes.get("body_bank",Vector3.ZERO)
			check(bank.is_finite() and not bank.is_zero_approx(),"real bank")
		if id=="flip_drop":
			check(notes.get("beast_tipped" if d else "pressed")==w.target,"real downward strike")
		if id in WOOD:
			if id in ["spinning_prop","lucky_prop"] and not material.has("stock"):
				check(rolled.stock>0 and not supplies.is_empty() and not notes.has("figure") and not notes.has("carrier"),"bare direct payload with real room stock")
				material["stock"]={"item":0,"room":supplies.duplicate()}
			else:
				check(material.get("stock",{}).get("item",0) in supplies,"registered physical prop")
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
		"payment":cash,"ticket":ticket,"robes":robes,"rolled":rolled,"material":material,"mana_debit":mana_debit,"blood_debit":blood_debit,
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

func _dj_robe(body: Wizard) -> Dictionary:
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


func _wood_item(court: Node3D,at: Vector3) -> int:
	var shape := BoxShape3D.new()
	shape.size=Vector3(0.43,0.62,0.46)
	var wood := Breakable.make(court,"ac_low_wall","wood",at,0.0,shape,UP*0.36,[],{},false,0.31)
	wood.has_chunk_model=false
	check(is_instance_valid(wood) and not wood.broken and wood.collision_layer!=0 and wood.is_inside_tree(),"real wood in room")
	return wood.get_instance_id()


func _dj_native(proof: Dictionary,original: Dictionary,h: HitEvent,pen: Caster,w: Dictionary,lead: String,answer: String) -> void:
	if original.has("event"):
		return
	check(h.get_meta(&"pair","")==lead+"+"+answer and h.caster_id==pen.wizard.f.slot and h.point.is_finite() and h.momentum()>0.0
		and (not h.part.is_empty() or (h.school=="animation" and h.get_meta(&"origin_piece",0)!=0)),"actual source blow")
	original["event"]=h
	proof["native"]={"pair":h.get_meta(&"pair",""),"target":w.target,"actor":w.release,"at":[h.point.x,h.point.y,h.point.z],
		"school":h.school,"kind":h.kind,"momentum":h.momentum(),"part_name":h.part}


func _ticket_of(c: Node,ev: CastEvent,id: String,lead: String,answer: String,form: String,rolled: Dictionary,is_wizard: bool) -> void:
	var brass := id in ["volatile","patchwork"]
	var wheel := id in ["orb_wheel","light_lot"]
	var token: StringName = DjBrass.TICKET if brass else (DjWheel.TICKET if wheel else DjDraw.TICKET)
	var ticket: Dictionary = ev.spec.get_meta(token,{})
	if not check(not ticket.is_empty() and ev.stroke.get_meta(token,{})==ticket and ticket.serial==c.cast_id
			and ticket.form==form and ticket.payer==c.source.get_instance_id() and ticket.origin==lead+"+"+answer,"one paid native quote"):
		return
	var first := lead=="chaos"
	var opts: Array
	if brass:
		opts=DjBrass.pool(c.home.table(),form,first,bool(ticket.stock),bool(ticket.slots),bool(ticket.ally),bool(ticket.arm))
	elif wheel:
		opts=DjWheel.pool(c.home.table(),form,first)
	else:
		opts=DjDraw.pool(c.home.table(),form,first,int(ticket.stock),bool(ticket.slots),bool(ticket.ally),bool(ticket.arm))
	var cfg: Dictionary = Tuning.value(c.home.table()[ticket.origin].tuning)
	var seed_value: int = c.home.room.seed_of()
	var card := {}
	var order := ""
	var expected: Dictionary
	if id=="orb_wheel":
		check(c.options==opts and ticket.tickets.is_empty() and not ticket.blood,"open wheel")
		expected=DjWheel.Price.tariff(ticket.origin)
		for face: String in opts:
			var quote := DjWheel.Price.tariff(DjWheel.order(face,false))
			expected.tier=maxf(float(expected.tier),float(quote.tier))
		expected.total=float(expected.base)*float(expected.tier)
	else:
		if not check(ticket.tickets.size()==1 and ticket==c.ticket and c.told.get("paid_orders")==1,"one registered deal"):
			return
		card=ticket.tickets[0]
		var offered: Dictionary
		if brass:
			offered=DjBrass.draw(opts,cfg,ticket.serial,seed_value,first)
		elif wheel:
			offered=DjWheel.draw(opts,cfg,ticket.serial,seed_value,first)
		else:
			offered=DjDraw.draw(opts,cfg,ticket.serial,seed_value,first)
		order=card.order
		check(offered==card and card.id in opts and (c.hidden==card.id if id=="volatile" else c.settled==order and c.told.get("rolled")==order),"actual issued ticket")
		if is_wizard and ticket.serial==200000001:
			check(card.id==DRAW_IDS[id],"ordinary room outcome")
		expected=DjBrass.Price.tariff(order)
		if not first:
			expected.base=maxf(float(expected.base),float(Grammar.school("chaos").base_cost))
			expected.total=float(expected.base)*float(expected.tier)
	var cost: Dictionary = Grammar.extras(ev.spec).cost_parts
	check(not opts.is_empty() and ticket.count==opts.size() and not ticket.get("ally",false)
		and ticket.price==expected and is_equal_approx(float(expected.base),float(cost.base)) and is_equal_approx(float(expected.tier),float(cost.tier))
		and ticket.blood==(order in ["blood+alchemy","blood+animation"]),"live registered offer and exact tariff")
	if id not in CHILDREN:
		rolled.script=c.get_script().resource_path.get_file().get_basename()
	rolled.merge({"receipt":ticket.origin,"price":ticket.price.base,"tier":ticket.price.tier,"serial":ticket.serial,"cast_id":c.cast_id,
		"count":ticket.count,"seed":seed_value,"stock":int(ticket.stock),"slots":bool(ticket.get("slots",false)),"card":card,"blood":ticket.blood,
		"arm":ticket.get("arm",false),"payer":ticket.payer,"ally":ticket.get("ally",false),"trial":c.trial_id,"order":order,"pool":opts})


func brass_seed(key: String,id: String,form := "bolt",ally := false,wrong := false) -> int:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	var dry := DjBrass.pool(Pairs.table(),form,first,false,true,ally)
	var full := DjBrass.pool(Pairs.table(),form,first,true,true,ally)
	for seed_value: int in range(1,55001):
		var a := DjBrass.draw(dry,cfg,serial,seed_value,first)
		var b := DjBrass.draw(full,cfg,serial,seed_value,first)
		if a.id==id and b.id==id and (not wrong or (a.hint!=id and b.hint!=id)):
			return seed_value
	check(false,"a deterministic registered roll")
	return -1


func prop_draw_seed(m: DuelMatch,key: String,id: String,form := "bolt",seat := 0,wrong := false) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var home := pairs_of(m)
	var f := m.wizard(seat).f
	var mask := DjDraw.availability(home,f)
	var deck := DjDraw.pool(Pairs.table(),form,first,mask,DjDraw.RoomSeats.summon_space(home,f),false,DjDraw.can_pay(f))
	if not check(id in deck,"fixture supports "+id):
		return
	for seed_value: int in range(1,55001):
		var card := DjDraw.draw(deck,cfg,home.serial+1,seed_value,first)
		if card.id==id and (not wrong or card.hint!=id):
			m.opts["seed"] = seed_value
			return
	check(false,"a deterministic room seed selects the registered order")


func wheel_seed(m: DuelMatch,key: String,id: String,form := "bolt",wrong := false) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var home := pairs_of(m)
	var deck := DjWheel.pool(Pairs.table(),form,first)
	if not check(id in deck,"room supports "+id):
		return
	for seed_value: int in range(1,55001):
		if not first:
			var die := VfxSeed.rng(home.serial+1,"wheel.1",seed_value)
			if DjWheel.Die.pick(deck,die)==id:
				m.opts["seed"] = seed_value
				return
		else:
			var card := DjWheel.draw(deck,cfg,home.serial+1,seed_value,true)
			if card.id==id and (not wrong or card.hint!=id):
				m.opts["seed"] = seed_value
				return
	check(false,"a native seed selects the intended launch")

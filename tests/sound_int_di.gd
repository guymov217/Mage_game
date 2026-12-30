extends "res://tests/drop_draw_kit.gd"
## godot --headless --fixed-fps 120 --path . -- --probe sound_int_di
const BATCH := ["prop_drop", "heavy_walk", "last_colour", "falling_lot", "iron_march", "iron_coat"]
const Watch := preload("res://tests/runner.gd").ScriptWatch
const HOLD := 144
const RECEIPT := {"prop_drop": "pressure", "heavy_walk": "pressure", "last_colour": "pressure", "falling_lot": "pressure", "iron_march": "pressure", "iron_coat": "pressure"}
const DRAW_IDS := {"late_bloom": "arcane", "growing_lot": "water", "last_colour": "water", "falling_lot": "earth"}
const WOOD := ["wicker", "green_wood", "iron_march", "iron_coat", "prop_drop", "heavy_walk"]
const TIMBER := ["green_wood", "iron_coat"]
const SKY := ["plumb_drop", "prop_drop", "last_colour"]
const SURFACE := {"iron_march": "contact"}
const RIDERS := {}
const SITES := {"prop_drop": ["marker", "landed"], "heavy_walk": ["marker", "landed"], "last_colour": ["marker", "landed"], "falling_lot": ["marker", "ceiling", "landed"]}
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
		m = await duel({"seed":_normal_room(id,form)} if id in DRAW_IDS else {})
		var gap := 4.19 if id=="heavy_walk" else (5.77 if id=="iron_coat" else 5.86)
		await lane(m,gap,5.93)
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
	var robes := [_dh_robe(pen.wizard)]
	if m!=null:
		robes.append(_dh_robe(m.wizard(1)))
	var rolled_speed := 0.0
	var detail := {}
	if ward and id=="last_colour":
		detail={"lower":[],"raised":[],"at":-1.0,"slam":0}
		ward.lowered.connect(func(wiz: Wizard):
			detail.lower.append([ward.clock,ward.button,wiz.f.get_instance_id()]))
		ward.raised.connect(func(wiz: Wizard):
			detail.raised.append([ward.clock,ward.button,wiz.f.get_instance_id()]))
	if id=="heavy_walk" and d and ray:
		# Walk into charging range before choosing the loose prop or beginning the stroke.
		var before: Vector3 = d.player().slide(UP)
		var approach: Vector3 = (f.torso.global_position.slide(UP)-before).normalized()
		var gap0 := before.distance_to(f.torso.global_position.slide(UP))
		for stride in 92:
			look(d,f.torso.global_position)
			if (d.player().slide(UP)-before).dot(approach)>1.68:
				break
			ci.move_axis=Vector2(0,1)
			await Kit.steps(self,1)
		ci.move_axis=Vector2.ZERO
		await Kit.steps(self,8)
		detail={"start":gap0,"walk":(d.player().slide(UP)-before).dot(approach),"finish":d.player().slide(UP).distance_to(f.torso.global_position.slide(UP))}
		check(detail.walk>1.0 and detail.finish<detail.start,"natural approach to a living enemy")
	var original_hit := {}
	var card_receipt := {"actors":[],"script":""} if id in DRAW_IDS else {}
	var supplies := []
	var supply_id := 0
	var carrier := {}
	var is_block := ward!=null and id not in SKY
	if id in WOOD and (not is_block or id in TIMBER or id=="heavy_walk"):
		var a: Vector3 = pen.wizard.f.torso.global_position.slide(UP)
		var b := f.torso.global_position.slide(UP)
		var across := (a-b).normalized()
		var flank := across.cross(UP) if d else Vector3.BACK
		if id in TIMBER or id=="heavy_walk":
			supplies.append(_wood_item(court,a+flank*1.17))
		else:
			var span: float = 0.72 if id=="iron_march" and ray else 1.17
			var near_ := b+across*0.67 if id=="iron_march" and ray else b
			supplies.append(_wood_item(court,near_+flank*span))
			if d:
				for step: float in [1.31,2.63,4.83]:
					supplies.append(_wood_item(court,b+across*step+across.cross(UP)*1.12))
		supply_id=supplies[0]
	var held_samples := 0
	# Read the target while the node still exists. An AI death or a
	# delayed effect cannot retroactively grant a different actor credit.
	home.said.connect(func(actor: Node, name_: String):
		var uid := actor.get_instance_id()
		if uid!=w.release:
			var root_actor: Node = actor.get_parent()
			if not is_instance_valid(root_actor) or root_actor.get_instance_id()!=w.release or id not in DRAW_IDS:
				return
			var clock: bool = id=="falling_lot" and actor==root_actor.watch
			if not check(actor.source==pen.wizard.f and actor.trial_id==w.trial and actor.cast_id==root_actor.cast_id and is_same(actor.blocked,root_actor.blocked)
					and ((clock and actor.host_roll==root_actor) or (actor in root_actor.plays and actor.get_meta(&"rolled_receipt","")==lead+"+"+answer)),
					"actual released child or its payment clock"):
				return
		if name_=="orders" and id in DRAW_IDS and uid==w.release:
			var child: Node = actor.plays.back()
			var sid := "bolt" if id=="falling_lot" else form
			if check(is_instance_valid(child) and actor.told.orders==actor.roll_ids and actor.roll_ids.back()==actor.settled and actor.told.paid_orders==1
					and actor.plays.size()==actor.roll_ids.size() and child.get_parent()==actor and child.cast_id==actor.cast_id and child.ev.spec==child.spec and child.ev!=actor.ev
					and child.source==actor.source and child.ev.stroke==actor.ev.stroke and child.trial_id==actor.trial_id
					and child.spec.subject+"+"+child.spec.payload==actor.settled and child.spec.form==sid
					and child.get_meta(&"rolled_receipt","")==lead+"+"+answer and is_same(child.struck,actor.struck)
					and is_same(child.blocked,actor.blocked) and child.budget<=actor.budget+0.001 and actor.budget<=home.room.limits().max_J+0.001,
					"physical native actor under original cap"):
				var child_name: String = child.get_script().resource_path.get_file().get_basename()
				check(card_receipt.script in ["",child_name] and child.get_instance_id() not in card_receipt.actors,"distinct delegate of the same outcome")
				card_receipt.script=child_name
				card_receipt.actors.append(child.get_instance_id())
				if id=="falling_lot":
					check(child.ev.tip==actor.ceiling and child.ev.get_meta(&"ord_drop_anchor")==actor.site.at and actor.ceiling.y>actor.site.at.y,"native release from actual warning")
		if SURFACE.get(id,"")==name_ and not material.has("part"):
			var piece := actor.told[name_] as VoxelPart
			if check(is_instance_valid(piece) and piece.fighter==f and f.get_instance_id()==w.target,"actual target limb"):
				material.merge({"part":piece.get_instance_id(),"part_name":String(piece.part_name),"target":w.target},true)
		if name_=="leaden" and id in ["plumb_well","plumb_drop"] and not material.has("lead"):
			var band: Dictionary = actor.lead.worn.get(w.target,{})
			if check(band.get("f")==f and actor.told.leaden==w.target and band.p==actor.told.lead_bead and band.p.fighter==f
					and band.cell.is_empty() and band.mass>0.0 and not band.own,"lead on the struck bare limb"):
				material["lead"]={"part":band.p.get_instance_id(),"target":w.target,"kg":band.mass}
		if name_=="added" and id=="iron_coat" and not material.has("mail"):
			var sewn: Dictionary = actor.panels.get(w.target,{})
			if check(sewn.get("f")==f and actor.told.mail==w.target and sewn.p.fighter==f and sewn.cell.is_empty()
					and is_instance_valid(sewn.cloth) and sewn.cloth==ClothLayer.surface(sewn.p,false)
					and not sewn.own and not sewn.live.is_empty() and sewn.kg==actor.told.added and sewn.kg>0.0,"actual cloth lease"):
				material["mail"]={"part":sewn.p.get_instance_id(),"target":w.target,"kg":sewn.kg,"cells":sewn.live.size()}
		if (id=="wicker" and name_=="woven") or (id=="iron_march" and name_=="march") or (id in ["prop_drop","heavy_walk"] and name_=="awake"):
			var tool: Node = actor.walker if name_=="awake" else actor.walkers.back()
			if not material.has("walker") and check(is_instance_valid(tool) and tool.pilot==actor.source and tool.origin_id==actor.told[name_] and tool.origin_id in supplies
					and tool.hp>0.0 and (name_!="awake" or tool.origin_id==actor.told.offered) and (id!="iron_march" or tool.material=="iron"),"real wood awakened"):
				material.merge({"timber":tool.origin_id,"walker":tool.get_instance_id()})
		if name_ in SITES.get(id,[]) and not material.get("sites",{}).has(name_):
			var at: Vector3 = actor.told[name_]
			if check(at.is_finite(),"finite marked site"):
				if not material.has("sites"):
					material["sites"]={}
				material.sites[name_]=[at.x,at.y,at.z]
				if id in ["prop_drop","plumb_drop"] and name_=="marker" and form=="bolt":
					var signs: Array = actor.marks
					if check(actor.sky and not actor.wet and signs.size()==1 and signs[0].at==at and is_equal_approx(signs[0].k,1.0),"full dry drop"):
						var landing_k := float(signs[0].k)
						if id=="prop_drop":
							landing_k*=float(signs[0].item.k)
						material["fall"]={"actor":uid,"wet":bool(actor.wet),"small":actor.spec.size_class==RecognitionResult.Size.SMALL,"k":landing_k,"sky":bool(actor.sky)}
		if id=="falling_lot" and ward and ray and uid!=w.release and id in DRAW_IDS and uid==card_receipt.get("clock",0) and name_=="ward":
			if detail.has("mark"):
				var centre: Vector3 = detail.mark
				detail["block"]=actor.flat_gap(f,centre)
				detail["watch"]=uid
				check(detail.block<0.49 and ward.up and actor.blocked.has(w.target),"the marked warning was intercepted by this Ward")
		if ward and id=="last_colour":
			if name_=="paid_off":
				check(ward.button and ward.up and ward.hp==hp and actor.told.paid_off==f,"raised at the original vertical hit")
				detail.at=ward.clock
			if name_=="slam" and actor.told.slam==f:
				detail.slam=w.target
		if name_=="paid_off" and d:
			for queued: Dictionary in actor.home.room.waiting:
				if queued.a==f and queued.cast==actor and queued.id==w.trial and float(queued.J)>0.0 and queued.spec==actor.spec and queued.at.is_equal_approx(queued.contact.point):
					if material.has("fall") and not material.fall.has("part") and queued.contact.school=="gravity":
						var surface: Array = actor._last_surface.get(w.target,[])
						if check(surface.size()==3 and surface[0].fighter==f and surface[1].is_equal_approx(queued.at) and queued.contact.part==String(surface[0].part_name),"same gravity proxy and part"):
							material.fall.merge({"target":w.target,"part":surface[0].get_instance_id(),"core":surface[0]==f.head or surface[0]==f.torso})
					_dh_native(material,original_hit,queued.contact,pen,w,lead,answer)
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
			if id in TIMBER and actor.prop.get("id",0)==supply_id:
				for piece: SolidPieces.Piece in actor.thrown:
					if piece.ward_hit and piece.ward_f==w.target and piece.cast==actor.cast_id and piece.get_meta(&"unique_pair")==actor and piece.caster==actor.source and piece.school=="animation" and piece.mass_kg>0.0:
						check(carrier.is_empty(),"one physical block")
						carrier.merge({"piece":piece.get_instance_id(),"target":piece.ward_f,"serial":piece.cast,"kg":piece.mass_kg,"prop":supply_id,"school":piece.school})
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
				if is_instance_valid(paid_parent) and id in TIMBER:
					var pending: Dictionary = paid_parent._bench_contacts.waiting
					for earlier: HitEvent in pending:
						var q: Dictionary = pending[earlier]
						var arrival: Dictionary = earlier.get_meta(&"forge_arrival",{})
						if q.f!=a or q.h!=earlier or q.get("arrival",{}).get("h")!=earlier or arrival.get("target")!=w.target or arrival.get("trial")!=trial:
							continue
						if id in TIMBER and arrival.get("receiver")!=p:
							continue
						if earlier.point.is_equal_approx(h.point) and earlier.school==h.school and earlier.part==String(q.p.part_name):
							_dh_native(material,original_hit,earlier,pen,w,lead,answer)
				surfaces.append(_surface(h,p,w.target))
				hits.append(_accepted(res))
				landed_at.append(snappedf(sd.clock,0.001)))
		look(d,f.pos())
	else:
		court.hits.landed.connect(func(h: HitEvent, body: Fighter, p: VoxelPart, res: Dictionary):
			if h.get_meta(&"pair","") == lead + "+" + answer:
				check(body == f and p.fighter == f and h.caster_id == pen.wizard.f.slot,"duel receiver")
				if material.has("fall") and not material.fall.has("part") and h.school=="gravity":
					check(h.part==String(p.part_name),"same dry strike and part")
					material.fall.merge({"target":w.target,"part":p.get_instance_id(),"core":p==f.head or p==f.torso})
				_dh_native(material,original_hit,h,pen,w,lead,answer)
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
	if d and id=="heavy_walk" and ray:
		# A fixed-heading walker cannot chase a toad. Close with the paid
		# charge ready, then release into the short lane on a grounded body.
		detail["armed"]=(d.player()-f.torso.global_position).slide(UP).length()
		detail["route"]=[]
		detail["strides"]=0
		for stride in 135:
			if not ci.charged():
				break
			look(d,f.torso.global_position)
			var space_m: float = (d.player()-f.torso.global_position).slide(UP).length()
			if space_m<=1.84 and not f.in_air():
				break
			ci.move_axis=Vector2(0,1) if space_m>1.84 else Vector2.ZERO
			if not ci.move_axis.is_zero_approx():
				detail.strides+=1
			await Kit.steps(self,1)
		ci.move_axis=Vector2.ZERO
		detail["release"]=(d.player()-f.torso.global_position).slide(UP).length()
		check(ci.charged() and detail.strides>0 and detail.release<detail.armed,"the same charge carried toward the moving toad")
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
	if id in TIMBER:
		check(c.prop.get("id",0)==supply_id and supply_id>0 and c.prop.get("kind","")=="wood" and c.told.has("lifted") and not c.prop.has("body"),"real wood taken")
		material.merge({"id":supply_id,"kg":float(c.prop.get("kg",0.0))})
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
				and ex.get("hound_price" if id=="growing_lot" else "pool_price",false),"actual blood share")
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
		if d and id=="heavy_walk" and ray and tick<hold_ticks and is_instance_valid(c) and is_instance_valid(c.walker) and is_instance_valid(f.torso):
			var tool: Variant = c.walker
			if tick%12==0:
				var a: Vector3 = tool.global_position
				var b: Vector3 = f.torso.global_position
				detail.route.append([tick,tool.get_instance_id(),tool.prints,a.x,a.y,a.z,b.x,b.y,b.z])
		if id=="falling_lot" and ward and ray and material.has("sites"):
			# The ordinary stream ends at the forward face of the pane.
			# Defend the visible first warning with a normal short step.
			if not detail.has("mark"):
				var centre := Vector3(material.sites.marker[0],material.sites.marker[1],material.sites.marker[2])
				detail.merge({"mark":centre,"initial":(centre-f.torso.global_position).slide(UP).length(),"steps":0})
			var delta: Vector3 = (detail.mark-f.torso.global_position).slide(UP)
			var guard: CasterInput = m.inputs[1]
			guard.move_axis=Vector2.ZERO
			if tick<47 and debit.is_empty() and delta.length()>0.20:
				var toward := delta.normalized()
				guard.move_axis=Vector2(toward.dot(guard.cam.flat_right()),toward.dot(guard.cam.flat_forward()))*minf(0.88,delta.length()*2.1)
				detail.steps+=1
		if id in DRAW_IDS and d==null and not is_block and not rewards.is_empty():
			rolled_speed=maxf(rolled_speed,f.torso.linear_velocity.length())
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
		if id in TIMBER and not carrier.is_empty():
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
			check(native.school_trial and native.actor==w.release and native.target==w.target,"accepted trial and paid target")
			if id in DRAW_IDS:
				check(rolled_uid>0 and rolled_uid in rolled.actors and direct.school in rolled.order.split("+"),"exact paid roll landed")
			else:
				check(rolled_uid==0 and direct.kind=="blunt","no delegation")
				if lead in ["life","alchemy"]:
					link=int(direct.get_meta({"life":"living_scale","alchemy":"transmute_owner"}[lead],-1))
					check(link==w.release,"native school trace")
				if id in TIMBER:
					check(direct.get_meta(&"gauge_body",false) and direct.school==answer and int(notes.get("charges",0))>0,"physical carrier and actual charge")
					material["gauge"]=true
				if id in ["heavy_walk","prop_drop"]:
					check(int(direct.get_meta(&"origin_piece",0))==material.get("timber",-1) and (id!="heavy_walk" or notes.get("ram",0)==material.get("timber",-1)),"original prop was the striker")
			native["link"]=link
			if id in ["prop_drop","plumb_drop"] and not ray:
				var fall: Dictionary = material.get("fall",{})
				if check(fall.get("target")==w.target and fall.actor==w.release,"same dry gravity event"):
					check(native.safe==(fall.small or fall.core or fall.k<0.74),"dry limb safety follows actual mass and struck part")
			elif id not in DRAW_IDS or rolled.order in ["gravity+water","water+life","life+arcane"]:
				check(native.safe,"protected hit")
			if id not in DRAW_IDS or d==null:
				material["crush"]=float(direct.get_meta(&"crush",0.0))
				check(material.crush>0.0,"positive pit")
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
				var raises := 0
				if id=="last_colour":
					check(detail.at>=0.0 and detail.slam==w.target and notes.has("wet") and notes.has("wave"),"actual native wet slam")
					var calls: Array = ward.cues.slice(cue_start)
					raises=detail.raised.size()
					check(calls.size()==raises and detail.lower.size()==raises+int(not ward.up),"each returning Ward owns one cue")
					for i in detail.lower.size():
						var low: Array = detail.lower[i]
						check(low[0]>=detail.at and low[1] and low[2]==w.target,"lowered only after the real hit")
						if i<raises and i<calls.size():
							var up: Array = detail.raised[i]
							check(up[0]>=low[0] and up[1] and up[2]==w.target and calls[i].cue=="ward_raise" and calls[i].t==up[0],"held button re-raises after slam")
					detail["cues"]=calls.duplicate(true)
					detail["up"]=ward.up
				check(hp==100.0 and ward.hp==hp and ward.strikes.size()==strike_start and ward.cues.size()==cue_start+raises
					and pane.is_empty() and not notes.has("ward"),"frontal Ward remains intact")
		if id in DRAW_IDS and d==null:
			check(rolled_speed>0.7,"rolled recoil")
			material["speed_mps"]=rolled_speed
			if id=="late_bloom":
				check(notes.get("parasite")==w.target and notes.has("scale_hit"),"parasite on the intended living target")
			if id=="growing_lot":
				check(notes.get("soaked")==f,"real water on the target")
		if id in ["plumb_drop","plumb_well"] and d==null:
			check(material.has("lead"),"actual added mass")
		if id=="iron_coat" and d==null:
			check(material.has("mail"),"real cloth")
		if id in ["wicker","iron_march","prop_drop","heavy_walk"]:
			check(material.has("walker") and (id!="wicker" or float(notes.get("start_hp",0.0))>0.0),"real moving timber")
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
	if d and id=="heavy_walk" and ray:
		check(not detail.route.is_empty() and notes.has("weight") and notes.get("ram",0)==material.get("timber",-1),"the paid walking timber reached its own toad")
	if id=="falling_lot" and ward and ray:
		check(detail.get("steps",0)>0 and detail.get("watch")==rolled.clock and detail.initial>=0.49 and detail.get("block",INF)<0.49,"an actual step under the first column")
		detail.erase("mark")
	if not detail.is_empty():
		material["route_detail"]=detail.duplicate(true)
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

func _dh_robe(body: Wizard) -> Dictionary:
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


func _normal_room(id: String,form: String) -> int:
	var recipe: String = GlyphBank.school_of(BOOK[id][0])+"+"+GlyphBank.school_of(BOOK[id][1])
	var school: String = DRAW_IDS[id]
	return drop_seed(recipe,school,form)


func _wood_item(court: Node3D,at: Vector3) -> int:
	var shape := BoxShape3D.new()
	shape.size=Vector3(0.43,0.62,0.46)
	var wood := Breakable.make(court,"ac_low_wall","wood",at,0.0,shape,UP*0.36,[],{},false,0.31)
	wood.has_chunk_model=false
	check(is_instance_valid(wood) and not wood.broken and wood.collision_layer!=0 and wood.is_inside_tree(),"real wood in room")
	return wood.get_instance_id()


func _dh_native(proof: Dictionary,original: Dictionary,h: HitEvent,pen: Caster,w: Dictionary,lead: String,answer: String) -> void:
	if original.has("event"):
		return
	check(h.get_meta(&"pair","")==lead+"+"+answer and h.caster_id==pen.wizard.f.slot and h.point.is_finite() and h.momentum()>0.0
		and (not h.part.is_empty() or (h.school=="animation" and h.get_meta(&"origin_piece",0)!=0)),"actual source blow")
	original["event"]=h
	proof["native"]={"pair":h.get_meta(&"pair",""),"target":w.target,"actor":w.release,"at":[h.point.x,h.point.y,h.point.z],
		"school":h.school,"kind":h.kind,"momentum":h.momentum(),"part_name":h.part}


func _ticket_of(c: Node,ev: CastEvent,id: String,lead: String,answer: String,form: String,rolled: Dictionary,is_wizard: bool) -> void:
	var ticket: Dictionary = ev.spec.get_meta(SkyLots.TICKET,{})
	if not check(not ticket.is_empty() and ticket==c.ticket and ev.stroke.get_meta(SkyLots.TICKET,{})==ticket
			and ticket.tickets.size()==1 and ticket.serial==c.cast_id and ticket.form==form and ticket.payer==c.source.get_instance_id()
			and ticket.origin==lead+"+"+answer and c.told.paid_orders==1,"one paid native quote"):
		return
	var card: Dictionary = ticket.tickets[0]
	var first := lead=="chaos"
	var opts := SkyLots.pool(c.home.table(),form,first,ticket.stock==1,bool(ticket.slots),bool(ticket.arm))
	var cfg: Dictionary = Tuning.value(c.home.table()[ticket.origin].tuning)
	var seed_value: int = c.home.room.seed_of()
	var expected := SkyLots.Price.tariff(card.order)
	if not first:
		expected.base=maxf(float(expected.base),float(Grammar.school("chaos").base_cost))
		expected.total=float(expected.base)*float(expected.tier)
	var cost: Dictionary = Grammar.extras(ev.spec).cost_parts
	check(c.settled==card.order and c.told.rolled==card.order and ticket.count==opts.size() and not ticket.get("ally",false)
		and card==SkyLots.draw(opts,cfg,ticket.serial,seed_value,first)
		and ticket.price==expected and is_equal_approx(float(expected.base),float(cost.base)) and is_equal_approx(float(expected.tier),float(cost.tier))
		and ticket.blood==(card.order in ["blood+life","gravity+blood"]),"actual live roll and native price")
	if is_wizard and ticket.serial==200000001:
		check(card.id==DRAW_IDS[id],"ordinary room outcome")
	var watch_id := 0
	if id=="falling_lot" and check(is_instance_valid(c.watch) and c.watch.host_roll==c and c.watch.source==c.source and c.watch.cast_id==ticket.serial,"actual warning clock"):
		watch_id=c.watch.get_instance_id()
	rolled.merge({"receipt":ticket.origin,"price":ticket.price.base,"tier":ticket.price.tier,"serial":ticket.serial,"cast_id":c.cast_id,
		"count":ticket.count,"seed":seed_value,"stock":ticket.stock,"slots":ticket.slots,"card":card,"blood":ticket.blood,
		"arm":ticket.arm,"payer":ticket.payer,"ally":ticket.get("ally",false),"trial":c.trial_id,"order":c.settled,"clock":watch_id})

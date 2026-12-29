extends "res://tests/ap_live_sound.gd"
## --probe ar_live_sound [id[,id...]] [bolt|beam|all] [duel|ward|toad|all]
## The AP fixture raises a real Ward, enables campaign draw-then-aim and
## closes each room. Use its bank/player sampler and practised stroke sheet.
const AR := {
	"ar_bigfoot":"arcane+size", "ar_cushion":"life+size", "dusk_spire":"size+shadow",
	"hopvine":"size+life", "red_lens":"size+blood", "ar_seam":"blood+size"
}


func _ready() -> void:
	t = self
	var args := OS.get_cmdline_user_args()
	var ids: Array = Array(args[2].split(",")) if args.size() > 2 else AR.keys()
	var forms := ["bolt","beam"]
	var rooms := ["duel","ward","toad"]
	if args.size() > 3 and args[3] != "all":
		forms = [args[3]]
	if args.size() > 4 and args[4] != "all":
		rooms = [args[4]]
	var unique := {}
	for id: String in ids:
		unique[id] = true
	if ids.is_empty() or ids.size() != unique.size() or not ids.all(func(id): return AR.has(id)) \
			or forms[0] not in ["bolt","beam"] or rooms[0] not in ["duel","ward","toad"] or args.size() > 5:
		printerr("Invalid AR sound selection")
		get_tree().quit(2)
		return
	var watch := Watch.new()
	OS.add_logger(watch)
	await get_tree().process_frame
	var passed := 0
	var total := ids.size() * forms.size() * rooms.size()
	for id: String in ids:
		for form: String in forms:
			for scene: String in rooms:
				seed(1234)
				errors.clear()
				var start := Time.get_ticks_msec()
				var result := await _case(id,form,scene)
				var fault := watch.take()
				check(fault.is_empty(),fault)
				check(not result.is_empty(),"no complete observation")
				result["ms"] = Time.get_ticks_msec() - start
				result["case"] = [id,form,scene]
				result["errors"] = errors
				if errors.is_empty():
					passed += 1
				print("AR_SOUND ",JSON.stringify(result))
	OS.remove_logger(watch)
	print("AR_TOTAL ",passed,"/",total)
	get_tree().quit(0 if passed == total else 1)


# Collect physical evidence while it still exists, including short controls
# that can expire well before the audio observation ends.
func _effect(id: String, c: Node, f: Fighter, proof: Dictionary) -> void:
	var target := f.get_instance_id()
	match id:
		"ar_bigfoot":
			for q: Dictionary in c.loads:
				var limb: VoxelPart = q.part
				if q.f == f and is_instance_valid(limb) and limb.fighter == f and limb.get_meta(&"measure_limb_owner",0) == c.get_instance_id() \
						and limb.get_meta(&"measure_bulk",1.0) == q.factor and q.factor > 1.0 and q.parts[0][1] > 0.0:
					proof["scale"] = q.factor
		"ar_cushion":
			for q: Dictionary in c.fields:
				if q.ext.y > 0 and c._inside(q,q.mid,0.0):
					proof["pod"] = maxf(proof.get("pod",0.0),q.ext.y)
		"dusk_spire":
			for q: Dictionary in c.plumes:
				var h: float = c.height(q)
				if h < 0.1:
					continue
				var at: Vector3 = q.at + UP * h * 0.5
				var side: Vector3 = c.flat_aim().cross(UP) * (float(c.cfg.width_m) + 0.25)
				# Cross the real raised smoke, then clear the whole column.
				var above := UP * (Tuning.f("combo.dark_column.height_m") + 0.2)
				if c.obscures(at-side,at+side) and not c.obscures(at-side+above,at+side+above):
					proof["screen"] = maxf(proof.get("screen",0.0),h)
		"hopvine":
			var knot: Variant = c.knots.get(target)
			if knot != null and knot.f == f and knot.valid() and is_same(f.get_meta(&"psychic_step",false),knot):
				proof["legs"] = knot.limbs.size()
		"red_lens":
			if c.used.has(target) and f.stagger > 0.0 and c.told.get("flinch") == target:
				proof["stagger"] = maxf(proof.get("stagger",0.0),f.stagger)
			var p: VoxelPart = c.told.get("shallow")
			if is_instance_valid(p) and p.fighter == f and p.bleed + p.artery > 0.0:
				proof["cut"] = p.bleed + p.artery
		"ar_seam":
			for q: Dictionary in c.lips.values():
				if q.f == f and q.cells > 0 and q.gain > 0.0 and q.p.get_meta(&"blood_finger",null) == c:
					proof["lip"] = q.cells
			for q: Dictionary in c.stitches:
				if q.f == f and q.anchor.holds() and f.has_meta(&"wrung_wound"):
					proof["pace"] = f.get_meta(&"wrung_wound")


# A minimum-momentum uncharged Bolt can stop at 75 HP exactly. The
# first crack requires a strict crossing. Hold before the actual flick.
func _ward_bolt(pen: Caster, symbols: Array, first: int, size: float) -> Stroke:
	var hand := Guide.GuidePen.new(12 + first)
	hand.direction = Picker.flick(symbols[-1])
	return practised(pen,symbols,"bolt",{"symbols":symbols,"ending":"bolt","size":size,
		"charge_s":0.25,"noise":0.0,"speed":1.2,"comma_s":0.55,"events":true,
		"hz":HZ,"screen":get_viewport().get_visible_rect().size},hand,first)


func _observe(id: String, form: String, m: DuelMatch, d: CreatureDirector, f: Fighter, ward: DuelWard) -> Dictionary:
	var court: Courtyard = d.yard if d else m.court
	var pen: Caster = d.caster if d else m.casters[0]
	var ci := court.caster
	var home := pairs_in(d) if d else pairs_of(m)
	var sd := court.sound
	var symbols: Array = BOOK[id]
	var lead := GlyphBank.school_of(symbols[0])
	var answer := GlyphBank.school_of(symbols[1])
	var ray := form == "beam"
	check(Engine.physics_ticks_per_second == HZ and AudioServer.get_bus_index(&"SFX") >= 0,"120 Hz and SFX bus")
	var w := _watch_sweep(home,pen,f,id,form)
	var origin := f.torso.global_position
	var hp := ward.hp if ward else 0.0
	var hits := []
	var receipts := []
	var proof := {}
	var blood := lead == "blood"
	check(lead + "+" + answer == AR[id] and not w.is_empty(),"ordered sweep witness")
	check(pen.draw_then_aim,"draw then aim")
	var debt := pen.pool.blood_debt_total
	var collisions := []
	court.solid.contacted.connect(func(piece: SolidPieces.Piece, hit: Dictionary):
		var owner: Node = piece.get_meta(&"unique_pair",null)
		if not is_instance_valid(owner) or owner.get_instance_id() != w.release or not hit.get("first",false):
			return
		check(piece.caster == pen.wizard.f and piece.cast == owner.cast_id and piece.school == lead,"owned projectile")
		check(hit.get("fighter") == f and hit.get("ward",false) == (ward != null),"projectile receiver")
		collisions.append(piece.id))
	var before_mass := {}
	for part: VoxelPart in f.parts:
		if is_instance_valid(part):
			before_mass[part.get_instance_id()] = part.mass
	# CreatureDirector rebuilds the hit for AI with caster_id -1.
	# The trial maps to the paid event, while audio retains the original slot.
	if d:
		d.impact_landed.connect(func(_h: HitEvent, a: Creature, p: VoxelPart, res: Dictionary, trial: int):
			if trial == w.trial and trial > 0:
				check(a == f and p.fighter == f,"trial receiver")
				receipts.append([snappedf(sd.clock,0.001),p.part_name])
				hits.append(_accepted(res) and not res.get("refused",false) and not res.get("stopped",false)))
		look(d,f.pos())
	else:
		court.hits.landed.connect(func(h: HitEvent, body: Fighter, p: VoxelPart, res: Dictionary):
			if body == f and h.caster_id == pen.wizard.f.slot:
				check(h.get_meta(&"pair","") == AR[id],"exact hit pair")
				check(body == f and p.fighter == f and h.caster_id == pen.wizard.f.slot,"duel receiver")
				receipts.append([snappedf(sd.clock,0.001),p.part_name])
				hits.append(_accepted(res) and not res.get("refused",false) and not res.get("stopped",false)))
		aim_at(m,f.torso.global_position)
	pen.pool.mana = Tuning.f("mana.max")
	var start := sd.events_log.size()
	var size := 0.36 if ward and form == "bolt" and lead == "size" else 0.23
	var charging := ward != null and not ray and id in ["ar_bigfoot","ar_seam"]
	await draw_until(court,pen,symbols,form,func(first: int):
		return _ward_bolt(pen,symbols,first,size) if charging else _sheet(pen,symbols,form,first,size))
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
	var seen := {}
	var who := String(pen.wizard.name)
	var dest := "impact:%d:%d" % [pen.wizard.f.slot,f.get_instance_id() if d else f.slot]
	var cues := ["spell."+lead+".cast","form."+form,"spell."+answer+".cast"]
	var impact := "spell."+answer+".impact"
	var bed := "spell."+lead+".ray"
	var wanted := cues + [impact,bed]
	var live := {}
	# A trial contact can run an entire destruction pass inside the first
	# physics step. Sample the actual one-shots at release as well as each
	# subsequent frame. Godot audio advances on a separate wall clock.
	ci.press(ci.wand_hand())
	_sample(sd,wanted,seen,live,fx,pane)
	var immediate := live.keys()
	var wall := Time.get_ticks_usec()
	await frames(1)
	var first_ms := (Time.get_ticks_usec() - wall) / 1000.0
	var still_playing := []
	for player: Node in seen:
		if player.playing and is_same(seen[player],sd._info.get(player)):
			still_playing.append(seen[player].ev)
	var c: Node = home.last
	if w.is_empty() or not _paid_sweep(w,pen,c,id):
		ci.unpress(ci.wand_hand())
		return {}
	var ev: CastEvent = c.ev
	check(_story_receipt(c,id,form) and ev == pen.last_event and not ev.auto_fired,"manual receipt")
	check(c.source == pen.wizard.f and ev.fired_at >= ev.charged_at and ev.charged_at >= 0.0,"charged owner")
	if charging:
		check(ev.spec.charge > 1.0,"recognised pre-flick charge")
	var release_cost := ev.blood_debt if blood else ev.mana_before - ev.mana_after
	if blood:
		check(pen.pool.blood_debt_total - debt >= release_cost - 0.001 and ev.open_cut > 0.0,"actual forearm price")
	if d:
		check(w.trial > 0 and d.projectiles.event_for(w.trial) == ev and moved > 0.01,"moving trial")
	var notes: Dictionary = c.told
	var blocked: Dictionary = c.blocked
	var channel := {}
	var fade_tick := -1
	var stop_tick := -1
	var contact_tick := -1
	var loss := 0
	var mana := pen.pool.mana
	var drain := 0.0
	var start_debt := pen.pool.blood_debt_total
	var cut := ev.open_cut
	var fading := []
	var live_ticks := 0
	var stream_ticks := 0
	for tick in HZ:
		if contact_tick < 0 and (not hits.is_empty() or (ward and not ward.strikes.is_empty())):
			contact_tick = tick
		if tick == (HOLD if ray else 1):
			drain = pen.pool.blood_debt_total - start_debt if blood else mana - pen.pool.mana
			if ray and blood:
				check(ev.open_cut > cut,"Ray deepened the price cut")
			ci.unpress(ci.wand_hand())
		_sample(sd,wanted,seen,live,fx,pane)
		if is_instance_valid(c):
			_effect(id,c,f,proof)
			if id == "ar_bigfoot" and not c.loads.is_empty():
				var part: VoxelPart = c.loads.front().part
				if is_instance_valid(part) and part.mass > float(before_mass.get(part.get_instance_id(),INF)):
					proof["mass"] = part.mass
			if ray and tick < HOLD and c.held >= 0.0:
				var line: Dictionary = c.ray if id == "ar_bigfoot" else c.jet
				if not line.is_empty() and line.from.distance_to(line.to) > 0.0:
					stream_ticks += 1
		if not ray:
			check(not pen.beam_held() and sd._streams.is_empty() and not live.has(bed),"Bolt without Ray")
		if ray and tick < HOLD:
			if channel.is_empty() and sd._streams.size() == 1:
				channel = sd._streams[0]
			if check(pen.beam_held() and pen.beam_state().get("ev") == ev and not channel.is_empty()
				and sd._streams.size() == 1 and is_same(channel,sd._streams[0])
				and channel.info.rate >= 0 and channel.ev == ev and channel.source == pen and channel.who == who and channel.info.ev == bed
				and sd.busy(channel.player) and channel.player.playing and is_same(sd._info[channel.player],channel.info)
				and channel.player.bus == &"SFX" and channel.player.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD,"live held Ray"):
				live_ticks += 1
		elif ray and not channel.is_empty():
			if channel.info.rate < 0 and sd.busy(channel.player) and is_same(sd._info[channel.player],channel.info):
				fading.append(float(channel.info.env))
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
	check(collisions.size() == (0 if ray else 1),"one real Bolt sweep or continuous Ray")
	var events := []
	var impacts := []
	var times := []
	var release_times := []
	var impact_times := []
	for e: Dictionary in sd.events_log.slice(start):
		if e.who == who and (e.ev.begins_with("form.") or e.ev.ends_with(".cast") or e.ev.ends_with(".ray")):
			release_times.append(float(e.t))
			events.append(e.ev)
			times.append([e.ev,e.t])
		if e.who.begins_with("impact:"):
			impact_times.append(float(e.t))
			impacts.append(e.who + "|" + e.ev)
			times.append([e.ev,e.t])
	check(events == ([bed] if ray else []) + cues,"release order")
	if events.size() >= 3:
		check(release_times[-3] == release_times[-2] and release_times[-1] > release_times[-2],"delayed payload answer")
	for key: String in events:
		check(live.get(key,[]).size() == 1,"sample "+key)
	if ray:
		check(live_ticks == HOLD and stream_ticks >= HOLD-1,"sustained held geometry and loop")
		check(fading.size() >= 2 and fading.front() > fading.back(),"falling envelope")
		check(drain > 0 and contact_tick >= 0 and contact_tick < HOLD,"paid contact during hold")
		check(fade_tick > HOLD and stop_tick > fade_tick and not pen.beam_held()
			and sd._streams.is_empty(),"fade and stop")
	if ward:
		check(proof.is_empty(),"no Ward rider")
		check(ward.strikes.size() == 1 and ward.strikes[0].school == lead and ward.strikes[0].hp < Tuning.f("defense.ward_durability") * float(Tuning.arr("defense.ward_crack_frac")[0]),"crossed crack threshold")
		check(pane.has("ward_crack_1"),"live crack")
		check(ward.hp < hp and ward.strikes.size() == 1 and notes.has("ward") and (not ray or blocked.has(w.target)),"Ward cost")
		check(hits.is_empty() and impacts.is_empty() and not live.has(impact)
			and _open_cells(f) == w.opened and loss == 0 and w.struck.is_empty() and not w.affected
			and not notes.has("pressure") and not notes.has("paid_off"),"no phantom body")
	else:
		check(not proof.is_empty(),"physical pair response")
		if id == "ar_bigfoot":
			check(proof.has("mass") and proof.has("scale"),"owned scaled limb")
		if id == "red_lens":
			check(proof.has("stagger") and (d != null or proof.has("cut")),"flinch and fresh wizard wound")
		for stamp: float in impact_times:
			check(receipts.any(func(r): return absf(r[0]-stamp) < 0.001),"impact at receipt")
		check(hits.all(func(ok): return ok),"accepted hits")
		check(w.affected and w.struck.has(w.target) and loss > 0 and not hits.is_empty(),"accepted damage")
		check(not impacts.is_empty() and impacts.all(func(x): return x == dest + "|" + impact)
			and live.get(impact,[]).size() == impacts.size(),"impact")
	return {"immediate":immediate,"first_ms":first_ms,"next":still_playing,
		"charge":ev.spec.charge,"sweeps":collisions.size(),"proof":proof,"held":live_ticks,"stream":stream_ticks,"receipts":receipts,
		"who":who,"dest":dest,"currency":"blood" if blood else "mana","paid":release_cost,"drain":drain,"pane":pane,"trial":w.trial,"times":times,
		"moved":moved,"events":events,"live":live,"hits":hits,"impacts":impacts,"loss":loss,
		"ward":hp-ward.hp if ward else 0,"contact":contact_tick,"fade":fade_tick,"stop":stop_tick,"notes":notes.keys()}

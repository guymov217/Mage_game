extends "res://tests/ap_live_sound.gd"
## godot --headless --fixed-fps 120 --path . -- --probe aq_live_sound
const ORDERS := ["balloon","pinweight","wrench","wand_scale","scale_vertigo","sundial"]
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
var trace := {}
var actor: Node
var victim: Fighter
var order: String
var frame: int
var ledger: Dictionary
var pieces := {}
var flights := {}
var loop_info := {}


func _ready() -> void:
	t = self
	var watch := Watch.new()
	OS.add_logger(watch)
	await get_tree().process_frame
	var passed := 0
	var total := 0
	for id: String in ORDERS:
		if ONLY != "" and ONLY != id:
			continue
		for form: String in ["bolt","beam"]:
			for scene: String in ["duel","ward","toad"]:
				seed(1234)
				errors.clear()
				total += 1
				var result: Dictionary = await _case(id,form,scene)
				var fault := watch.take()
				check(fault.is_empty(),fault)
				if not result.is_empty() and errors.is_empty():
					passed += 1
				print("AQ ",id," ",form," ",scene," ",JSON.stringify(result)," errors=",errors)
	OS.remove_logger(watch)
	print("AQ_TOTAL ",passed,"/",total)
	get_tree().quit(0 if passed == total and total > 0 else 1)


# Keep the complete AP assertions, including the one-strike Ward test.
# Install observers before the release because a Ray can hit on its first step.
func _observe(id: String, form: String, m: DuelMatch, d: CreatureDirector, f: Fighter, ward: DuelWard) -> Dictionary:
	var court: Courtyard = d.yard if d else m.court
	var home := pairs_in(d) if d else pairs_of(m)
	var pen: Caster = d.caster if d else m.casters[0]
	var ray := form == "beam"
	var target := f.get_instance_id()
	var key := GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1])
	if id == "wrench" and m and not ward and not ray:
		f.set_armor_pieces(["lorica","manica"])
		await Kit.steps(self,6)
	if id == "sundial":
		# Real light, fixed in the yard. The projection still needs clear
		# sight from the fixture to the moving torso and ground beneath it.
		var lamp := OmniLight3D.new()
		court.add_child(lamp)
		lamp.global_position = f.torso.global_position + Vector3(0.18,3.8,0)
		lamp.light_energy = 14.0
		lamp.omni_range = 15.0
	if m and id in ["wand_scale","scale_vertigo"]:
		aim_at(m,pen.wizard.f.torso.global_position,1)
	order = id
	victim = f
	actor = null
	ledger = {}
	pieces = {}
	flights = {}
	loop_info = {}
	frame = 0
	trace = {"ring":0,"responses":0,"release":0,"lane":0,"decline":0,"pane_pieces":[],"blocked":false,"cc":false,"target":target}
	var data := trace
	court.caster.hold_committed.connect(func(): data.ring += 1)
	home.child_entered_tree.connect(func(child: Node):
		var c := child as SweepCast
		if c == null or c.source != pen.wizard.f or c.spec.subject + "+" + c.spec.payload != key or c.spec.form != form:
			return
		data.release += 1
		actor = c
		ledger = c._given
		data.cap = c.budget
		data.mass = Knockback.body_mass(f)
		data.blood = f.blood
		data.start_y = f.torso.global_position.y
		check(c.ev.caster == pen.wizard and c.ev.slot == pen.wizard.f.slot and c.ev.stroke != null and c.ev.result != null
			and c.ev.result.glyphs.map(func(g): return g.symbol) == BOOK[id] and c.ev.mana_before > c.ev.mana_after,"ordered controller event")
		c.body_affected.connect(func(body: Fighter):
			check(body == f,"response on intended body")
			data.responses += 1))
	court.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary):
		if not hit.get("ward",false) or not is_instance_valid(actor) or not is_same(p.get_meta(&"unique_pair",null),actor):
			return
		check(p.caster == pen.wizard.f and p.ward_f == target and hit.fighter == f and p.ward_hit,"physical pane receiver")
		var serial := p.get_instance_id()
		check(not pieces.has(serial),"duplicate pane contact")
		pieces[serial] = p
		data.pane_pieces.append([str(serial),p.mass_kg,hit.speed,p.charge_k]))
	var result := await super(id,form,m,d,f,ward)
	if result.is_empty():
		return {}
	result["aq"] = data
	var paid := float(ledger.get(target,0.0))
	data.spent = paid
	check(data.release == 1 and data.ring == int(ray),"one launch and correct hold ring")
	check(result.times.size() >= 3 and result.events.size() == (4 if ray else 3),"complete release samples")
	if result.times.size() >= 3:
		var delay := -1.0
		for row: Array in result.times:
			if row[0] == "spell." + key.get_slice("+",1) + ".cast":
				delay = float(row[1]) - float(result.times[0][1])
		data.answer_s = delay
		check(delay >= 0.072 - 0.001 and delay <= 0.072 + 1.0/HZ + 0.001,"delayed payload")
	if ray:
		check(data.lane > 0 and data.decline > 0 and (not is_instance_valid(actor) or actor.held < 0.0),"lane and falling loop envelope")
	else:
		check(flights.size() == 1,"single Bolt in flight")
		check(data.lane == 0 and loop_info.is_empty() and court.sound._streams.is_empty() and not pen.beam_held(),"Bolt never streams")
	if ward:
		data.strikes = ward.strikes.map(func(s): return [s.school,s.cost,s.hp])
		data.stage = ward.stage
		if not ray:
			check(pieces.size() == 1 and flights.has(pieces.keys()[0]),"Bolt reached pane")
		check(paid == 0 and data.responses == 0 and not data.cc and not data.has("effect")
			and f.blood >= data.blood and f.alive and is_equal_approx(data.mass,Knockback.body_mass(f)),"Ward preserves blood, mass and control")
		if id == "pinweight":
			# Release retires any rivet still airborne. Account for it
			# separately and require a one-to-one bill for actual contacts.
			data.retired_in_air = 0
			for serial in flights:
				var slug: SolidPieces.Piece = flights[serial]
				if not pieces.has(serial):
					check(ray and slug.state == SolidPieces.GONE and not slug.ward_hit and slug.contacts == 0,"unspent rivet retired")
					data.retired_in_air += 1
			check(pieces.size() == ward.strikes.size() and pieces.size() + data.retired_in_air == flights.size()
				and flights.size() == data.get("sent",0),"each rivet accounted for")
		return result
	check(paid > 0 and paid <= float(data.cap) + 0.001 and ledger.size() == 1 and data.responses == 1,"one receiver and capped impulse")
	check(result.hits.size() == result.impacts.size() and result.hits.size() == (2 if ray and id == "wrench" else 1),"one live impact per receipt")
	if id == "scale_vertigo" and d:
		check(not data.has("effect") and not data.cc and not f.has_meta(&"scale_vertigo"),"no placement hand on toad")
	elif id == "wrench" and (ray or d):
		check(not data.cc and "bare" in result.notes and "plate" not in result.notes,"bare metal response")
		if ray:
			check("pulses" in result.notes,"held magnet pulse")
	else:
		check(data.has("effect") and data.cc,"physical rider and control window")
	if id == "pinweight":
		check(data.get("sent",0) > 1 if ray else data.get("sent",0) == 1,"Ray feeds, Bolt does not")
		if ray:
			check(not f.has_meta(&"measure_owner") and court.solid.lodged_on(f).is_empty(),"released press")
	if id == "wand_scale" and ray:
		check("second" in result.notes and data.get("focus",0.0) >= 1.0,"sustained gaze")
	if id == "scale_vertigo" and m and data.has("effect"):
		await _ground_reply(m,f,data)
	return result


# Called once per observation step by the AP probe, including during fade.
func _sample(sd: SoundDirector, wanted: Array, seen: Dictionary, live: Dictionary, fx: VfxDirector, pane: Dictionary) -> void:
	super(sd,wanted,seen,live,fx,pane)
	if loop_info.is_empty() and sd._streams.size() == 1:
		loop_info = sd._streams[0].info
	if not loop_info.is_empty():
		var env := float(loop_info.env)
		if loop_info.rate < 0 and env < float(trace.get("env",env)):
			trace.decline += 1
		trace.env = env
	frame += 1
	if not is_instance_valid(actor):
		return
	var c := actor
	var f := victim
	var fid := f.get_instance_id()
	for p: SolidPieces.Piece in c.thrown:
		if p.in_flight() and not flights.has(p.get_instance_id()):
			check(p.caster == c.source and p.cast == c.cast_id and is_same(p.get_meta(&"unique_pair",null),c)
				and p.vel.length() > 0,"moving piece from paid cast")
			flights[p.get_instance_id()] = p
			trace.flights = flights.size()
	if c.held >= 0.0 and not c.jet.is_empty() and c.ev.held_fn.is_valid() and c.ev.held_fn.call():
		trace.lane += 1
	if c.blocked.has(fid):
		trace.blocked = true
	if float(RuneTrap._cc_until.get(fid,-1.0)) > RuneTrap.clock():
		trace.cc = true
	if order == "pinweight":
		trace.sent = c.sent
	if order == "wand_scale" and c.grips.has(fid):
		trace.focus = maxf(trace.get("focus",0.0),c.grips[fid].focus)
	if trace.has("effect"):
		if order == "balloon" and c.changes.has(fid):
			trace.rise = maxf(trace.rise,f.torso.global_position.y - float(c.changes[fid].start.y))
		return
	match order:
		"balloon", "pinweight", "sundial":
			var q: Dictionary = c.pins.get(fid,{}) if order == "pinweight" else c.changes.get(fid,{})
			if q.is_empty() or f.get_meta(&"measure_owner",0) != c.get_instance_id():
				return
			var mass := Knockback.body_mass(f)
			var k := float(q.k)
			if (mass - float(trace.mass)) * (k - 1.0) <= 0 or not is_equal_approx(f.torso.get_meta(&"measure_bulk",1.0),k):
				return
			if order == "balloon":
				var rise := f.torso.global_position.y - float(q.start.y)
				if rise <= 0.0:
					return
				trace.rise = rise
				check(k > 1.0,"expanded shell")
			elif order == "pinweight":
				check(q.slug.state == SolidPieces.LODGED and q.slug.part.fighter == f and is_equal_approx(k,Tuning.f("size.min_scale")),"lodged on shrinking body")
			else:
				check(c.told.has("projected") and not c.told.has("dark") and not c.dials.is_empty(),"real shadow projection")
				if not c.dials.is_empty():
					var sh: Dictionary = c.dials[0].sh
					trace.shadow = sh.length
					check(sh.foot.is_finite() and sh.tip.is_finite() and sh.score > 0 and is_equal_approx(k,Tuning.f("size.payload_step_up" if sh.grow else "size.payload_step_down")),"projection to size")
			trace.effect = [frame,k,mass]
		"wrench":
			for q: Dictionary in c.tugs:
				if q.spent > 0 and q.part.fighter == f and q.tile.ad.get("forge_owner",0) == c.get_instance_id():
					check(c.tugs.size() == 1 and q.spent <= c.cfg.pull_mps,"one bounded plate pull")
					trace.effect = [frame,q.spent]
		"wand_scale":
			if c.grips.has(fid) and f.get_meta(&"aq_wand_scale",0) == c.get_instance_id():
				var g = c.grips[fid]
				if f is Creature:
					if g.k < 1.0 and is_equal_approx(g.k,f.get_meta(&"aq_jaw",1.0)):
						trace.effect = [frame,g.k]
				elif g.rod.holder == f and g.rod.mass > g.original.mass and g.rod.reach > g.original.reach:
					trace.effect = [frame,g.rod.mass,g.rod.reach]
				if trace.has("effect"):
					check(Sight.sees(c,f,Sight.point(c.source)),"facing gaze")
		"scale_vertigo":
			if f.has_meta(&"scale_vertigo") and f.get_meta(&"scale_vertigo") == c and c.viewer == f and c._active():
				trace.effect = [frame,c.until_s]


# Separate from the measured audio window. Verify the marked seat really
# places a shorter Rune, using the intended lock stored by the game.
func _ground_reply(m: DuelMatch, f: Fighter, data: Dictionary) -> void:
	var rune := await rival_casts(m,BOOK["scale_vertigo"],"rune")
	if not check(_story_receipt(rune,"scale_vertigo","rune") and rune.source == f and rune.ev.has_meta(&"scale_vertigo") and not rune.trap.is_empty(),"paid distorted Rune"):
		return
	var origin := f.torso.global_position
	var intended: Vector3 = (rune.ev.get_meta(&"scale_vertigo") - origin).slide(UP)
	var actual: Vector3 = (rune.trap.at - origin).slide(UP)
	data.range_m = [intended.length(),actual.length()]
	check(intended.length() > 3.0 and actual.distance_to(intended*Tuning.f("combo.vertigo.range_mult")) < 0.08,"actual ground correction")

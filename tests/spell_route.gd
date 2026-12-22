extends "res://tests/duel_a_kit.gd"
## Opt-in, through the wand and the court. Run via tools/spell_route.py.
## Probe only: no tests/runner discovery, ranked seats, progress or save edits.
const Kit := preload("res://tests/duel_c_kit.gd")
const Guide := preload("res://tests/test_school_picker.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const SchoolBolt := preload("res://scripts/duel/school_bolt.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")
const HZ := 120
const TOTAL := 812
const PREFIX := "ORDAN_ROUTE "
# Ordered subject + payload -> release metadata, physical school. Resolve
# from the verified drawing, never from whichever piece happened to arrive.
const CARRIERS := {
	"gravity+water": ["tide_cast", "water"],
	"space+beasts": ["beast_ticket", "beasts"],
	"beasts+space": ["beast_ticket", "beasts"],
	"time+sound": ["resonance", "time"],
	"sound+time": ["resonance", "sound"],
}


# Owned by the signals of one court. Use object identity, never reuse a cast
# number across rooms or count an Earth flake as the missile that launched it.
class Witness extends RefCounted:
	var strokes: Array[Stroke] = []
	var refused: Array[CastEvent] = []
	var casts: Array[CastEvent] = []
	var releases: Array[CastEvent] = []
	var effects: Array = []
	var reactions: Array = []
	var strengths: Array = []
	var contacts := {}
	var landed := {}
	var fired_tick := -1
	var serial_before := -1
	var ticket := ""
	var launch_serial := -1
	var spawn_ticks := -1
	var struck_part: VoxelPart
	var struck_at := Vector3.ZERO
	var carrier_landed := false
	var trial_body: SolidPieces.Piece
	var lab: SchoolBolt
	var foe: Fighter

	func watch(m: DuelMatch) -> void:
		foe = m.wizard(1).f
		lab = m.court.get_node("PartyMagic").get("lab") as SchoolBolt
		serial_before = lab.serial
		var ci := m.court.caster
		var cs := m.court.casting
		ci.stroke_released.connect(_stroke)
		cs.cast.connect(_cast)
		cs.refused.connect(_refused)
		(m.court.get_node("DuelSpells") as DuelSpells).released.connect(_launched)
		lab.reacted.connect(_reaction)
		m.court.solid.contacted.connect(_contact)
		m.court.hits.landed.connect(_landed)

	func _landed(ev: HitEvent, f: Fighter, part: VoxelPart, _result: Dictionary) -> void:
		if f == foe and ev.caster_id == 0 and ev.spell_name == "bolt":
			landed[ev.school + "/" + str(part.part_name)] = true
			if part == struck_part and ev.point == struck_at and ev.has_meta(&"school_trial") \
					and trial_body != null and ev.school == trial_body.school:
				carrier_landed = true

	func _stroke(s: Stroke, _at: Vector3) -> void:
		strokes.append(s)

	func _cast(ev: CastEvent) -> void:
		casts.append(ev)

	func _refused(ev: CastEvent) -> void:
		refused.append(ev)

	func _launched(ev: CastEvent, copies: Array) -> void:
		releases.append(ev)
		effects = copies.duplicate()
		trial_body = lab.last_body
		fired_tick = Engine.get_physics_frames()
		var plan: Array = CARRIERS.get(ev.spec.subject + "+" + ev.spec.payload, [])
		if not plan.is_empty() and ev.has_meta(plan[0]) and ev.get_meta(plan[0]) is int:
			ticket = plan[0]
			launch_serial = ev.get_meta(ticket)
			if trial_body != null:
				spawn_ticks = 0

	# A marked drop or a running beast can launch long after released.
	# Latch the first body only. A later retry cannot erase a missed bite.
	func observe_spawn() -> void:
		if trial_body == null and ticket in ["tide_cast", "beast_ticket"] and lab.last_body != null:
			trial_body = lab.last_body
			spawn_ticks = Engine.get_physics_frames() - fired_tick

	# Sample the target and gate at release, before the warning expires.
	# A wall can deny a correctly aimed blink even on the clear lane.
	func inspect_gate(ev: CastEvent, target: Vector3, row: Dictionary) -> void:
		var beast := lab.beast
		if ticket != "beast_ticket" or not is_instance_valid(beast):
			return
		row.lock_m = ev.tip.distance_to(ev.lock_point)
		row.lock_target_m = ev.lock_point.distance_to(target)
		row.lock_xyz = [ev.lock_point.x, ev.lock_point.y, ev.lock_point.z]
		row.target_xyz = [target.x, target.y, target.z]
		row.mark_xyz = [beast.mark.x, beast.mark.y, beast.mark.z]
		if not beast.gullet and not beast.fired.is_empty():
			row.gate_xyz = [beast.gate.x, beast.gate.y, beast.gate.z]
			row.gate_in_bounds = beast.duel.court._return_bounds().has_point(Vector2(beast.gate.x, beast.gate.z))
			row.gate_clear = lab._clear(beast.mark, beast.gate)

	func ended_without_body(row: Dictionary) -> bool:
		if ticket == "beast_ticket" and is_instance_valid(lab.beast) and lab.beast.stage.is_empty():
			row.launch_result = lab.beast.last.get("result", "")
			row.bite_attempts = lab.beast.attempts
			return true
		if ticket == "tide_cast" and is_instance_valid(lab.tide) and lab.tide.stage.is_empty():
			row.launch_result = lab.tide.last.get("result", "")
			return true
		return false

	func owns_body(ev: CastEvent, p: SolidPieces.Piece) -> bool:
		if p != trial_body or p != lab.last_body or p.cast != launch_serial or p.owner_id != launch_serial \
				or not p.on_contact.is_valid() or ev.get_meta(ticket, -1) != launch_serial:
			return false
		# The specialized launcher clears its live pointer on impact.
		# The bound contact callback and launch record still identify it.
		var handler := p.on_contact.get_object()
		var fired: Dictionary
		match ticket:
			"tide_cast":
				if handler != lab.tide or not lab.tide.drop:
					return false
				fired = lab.tide.fired
			"beast_ticket":
				if handler != lab.beast or lab.beast.gullet != (ev.spec.subject == "beasts") or lab.beast.attempts != 1:
					return false
				fired = lab.beast.fired
			"resonance":
				if handler != lab.resonance or lab.resonance.shell != (ev.spec.subject == "time"):
					return false
				fired = lab.resonance.fired
			_:
				return false
		return handler.get("foe") == foe and handler.get("source") == ev.caster.f \
			and fired.get("cast") == launch_serial and fired.get("caster") == p.caster \
			and fired.get("school") == p.school and fired.get("on_contact") == p.on_contact

	func _reaction(school: String, _at: Vector3, k: float) -> void:
		reactions.append(school)
		strengths.append(k)

	func _contact(piece: SolidPieces.Piece, info: Dictionary) -> void:
		if contacts.has(piece) or not info.get("first", false):
			return
		observe_spawn() # A short sweep can strike on its spawn tick.
		var part := info.get("part") as VoxelPart
		var target: bool = info.get("body", false) and info.get("fighter") == foe \
			and is_instance_valid(part) and part.fighter == foe and not part.severed
		if not ticket.is_empty() and piece == trial_body:
			target = target and not part.missing and lab._live(foe) and not info.get("ward", false)
			if target:
				struck_part = part
				struck_at = info.at
		contacts[piece] = {"hit_target": target, "part": str(part.part_name) if is_instance_valid(part) else "",
			"surface": str(info.kind), "ward": piece.ward_hit or info.get("curtain", false),
			"impulse_ns": float(info.J), "contact_mps": float(info.get("speed", 0.0)),
			"travel_ticks": Engine.get_physics_frames() - fired_tick}

	func primary() -> SolidPieces.Piece:
		if trial_body != null:
			return trial_body
		if effects.size() != 1 or not is_instance_valid(effects[0]):
			return null
		var fx := effects[0] as SpellFx
		return fx.piece as SolidPieces.Piece if fx != null else null


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var first := int(OS.get_environment("ORDAN_ROUTE_FIRST"))
	var count := int(OS.get_environment("ORDAN_ROUTE_COUNT"))
	var gate_space := OS.get_environment("ORDAN_ROUTE_GATE_SPACE") == "1"
	if OS.get_environment("ORDAN_QA_CAPTURE") != "script" or DisplayServer.get_name() != "headless" \
			or (gate_space and (first != 559 or count != 1)) \
			or Engine.physics_ticks_per_second != HZ or first < 1 or count < 1 or first + count > TOTAL + 1:
		printerr("Expected a bounded headless script run via tools/spell_route.py")
		get_tree().quit(2)
		return
	await frames(2)
	var pen := Guide.GuidePen.new(12)
	var symbols := GlyphShapes.all_symbols()
	var index := 0
	# Advance the same pen over skipped plans, preserving the guide suite's
	# seed, speed variation and pauses even when a batch starts halfway in.
	for n in [1, 2]:
		for a: String in symbols:
			for b: String in symbols if n == 2 else [""]:
				index += 1
				if index >= first + count:
					break
				var ids := [a, b] if n == 2 else [a]
				pen.direction = Picker.flick(ids[-1])
				var st := pen.draw({"symbols": ids, "ending": "bolt", "noise": 0.0,
					"size": 0.23, "speed": 1.2, "comma_s": 0.55, "events": true,
					"hz": HZ, "screen": get_viewport().get_visible_rect().size})
				if index < first:
					continue
				var order := []
				for symbol: String in ids:
					order.append(GlyphBank.school_of(symbol))
				var row := {"case": index, "order": order, "symbols": ids, "attempt": index - first + 1}
				var m := Kit.start(self, {"mode": "bot", "party": true, "school_lab": true,
					"school_symbols": ids, "probe": true, "clear_lane": true, "arena": "courtyard",
					"foe": "dummy", "seed": 7, "headless": true, "round_s": 120.0, "final_test_at_s": 110.0})
				row.status = await _try_one(m, st, row, gate_space)
				await Kit.close(self, m)
				print(PREFIX + JSON.stringify(row))
				if index == first + count - 1:
					get_tree().quit(0)
					return
	get_tree().quit(2)


func _aim(c: Courtyard, target: Vector3) -> void:
	# Turn the local camera like test_school_tether. The fire click still
	# acquires its aim point from the game's own live crosshair ray.
	var cam := c.magister
	for i in 7:
		var v := target - cam.global_position
		cam.yaw = atan2(v.x, v.z)
		cam.pitch = atan2(v.y, Vector2(v.x, v.z).length())
		cam.place(0.0)


func _voxels(f: Fighter) -> int:
	var count := 0
	for part: VoxelPart in f.parts:
		if not part.severed:
			count += part.alive_count
	return count


func _identify(ev: CastEvent, row: Dictionary) -> void:
	var r := ev.result
	var s := ev.spec
	var glyphs := []
	var schools := []
	var forward := true
	for g in r.glyphs:
		glyphs.append(g.symbol)
		schools.append(g.school)
		forward = forward and g.polarity == RecognitionResult.Polarity.NORMAL
	row.merge({"read": schools, "glyphs": glyphs, "forward": forward, "ending": r.ending,
		"subject": s.subject, "payload": s.payload, "form": s.form, "copies": s.copies,
		"clean": r.quality == RecognitionResult.Quality.CLEAN and s.quality == RecognitionResult.Quality.CLEAN \
			and not s.backfire and not r.echo, "accuracy": r.accuracy, "draw_s": r.duration_s,
		"mana_before": ev.mana_before, "mana": ev.mana_before - ev.mana_after, "debt": ev.blood_debt, "quoted_debt": s.blood_debt, "bleed": ev.wound_bleed,
		"focus": ev.focus_before - ev.focus_after, "quoted_mana": s.mana_cost,
		"charged_at": ev.charged_at, "fired_at": ev.fired_at, "auto": ev.auto_fired})


func _recognition(row: Dictionary) -> String:
	if row.glyphs != row.symbols or row.read != row.order or not row.forward or row.ending != "bolt":
		return "misread"
	var payload: String = row.order[1] if row.order.size() == 2 else ""
	if row.subject != row.order[0] or row.payload != payload or row.form != "bolt" or row.copies != 1:
		return "substituted"
	if not row.clean:
		return "unclean"
	if row.mana + row.debt <= 0.0 or absf(row.debt - row.quoted_debt) > 0.001 \
			or absf(row.mana - minf(row.quoted_mana, row.mana_before)) > 0.001:
		return "payment"
	return ""


func _reaction_ok(w: Witness, p: SolidPieces.Piece, row: Dictionary, m: DuelMatch) -> bool:
	if row.route != "lab":
		if not w.reactions.is_empty():
			return false
		if row.payload.is_empty():
			return not p.has_meta("mix")
		if not p.has_meta("mix"):
			return false
		var mix := p.get_meta("mix") as Mix
		if not is_instance_valid(mix) or mix.spec != w.casts[0].spec or mix.cast_id != p.cast:
			return false
		row.mix = mix.kind
		return not mix.kind.is_empty() and mix.key == row.subject + "+" + row.payload
	# The shared contact budget plays a double once. Chaos resolves in place
	# to one deterministic volatile school. Preserve both original order and
	# actual reaction, even when two different inputs end up the same.
	var wanted := []
	for school: String in row.order:
		if not wanted.is_empty() and row.subject == row.payload:
			break
		wanted.append(SchoolBolt.VOLATILE[posmod(p.cast + int(m.opts.seed), SchoolBolt.VOLATILE.size())] \
			if school == "chaos" else school)
	var total := 0.0
	for strength: float in w.strengths:
		if not is_finite(strength) or strength <= 0:
			return false
		total += strength
	return w.reactions == wanted and total <= 1.0001


# A phantom stops on the same body but transfers no momentum. Require the
# actual perception hook to change the target a bot would see. Light as the
# payload clears the illusion immediately after its timed decoy is placed.
func _phantom(w: Witness, p: SolidPieces.Piece, row: Dictionary, m: DuelMatch) -> bool:
	if row.route != "lab" or row.subject != "illusion" or p.cls != "phantom" \
			or SpellContact.cf(p.cls, "real_share", -1.0) != 0.0 or row.impulse_ns != 0.0:
		return false
	var at := m.wizard(0).f.torso.global_position
	var seen := w.lab.perceived({"slot": 0, "pos": at, "arm": at, "head": at, "orb": {}})
	if not seen.has("pos") or w.lab.trick_after <= m.clock:
		return false
	row.decoy_m = at.distance_to(seen.pos)
	if row.payload == "light":
		row.illusion = "dispelled"
		return w.lab.mirrors.is_empty() and row.decoy_m == 0.0
	if row.decoy_m <= 0.01:
		return false
	if row.payload == "illusion":
		row.illusion = "echoes"
		return is_instance_valid(w.lab.perception) and w.lab.perception.kind == "illusion" \
			and not w.lab.perception.echoes.is_empty()
	row.illusion = "decoy"
	return w.lab.mirrors.get(0, {}).get("id", "") == "illusion"


func _try_one(m: DuelMatch, st: Stroke, row: Dictionary, gate_space: bool) -> String:
	var c := m.court
	var ci := c.caster
	var cs := c.casting
	ci.human = true # local slot, unlike the scripted opponent
	ci.capture_mouse = false
	ci.frame_clock = true
	c.magister.frame_clock = true
	if not await Kit.fight(self, m):
		return "no_fight"
	if gate_space:
		# Separate single-case fixture. Keep the original court and caster.
		# Move the dummy to the lane midpoint once, before settling and
		# drawing. The camera, clearances and hit rules remain in charge.
		if row.case != 559 or row.order != ["space", "beasts"] or row.symbols != ["two_bars", "claws"] \
				or m.networked or not m.opts.school_lab or m.opts.arena != "courtyard" or m.opts.foe != "dummy" \
				or not m.opts.get("probe", false) or not m.opts.get("clear_lane", false):
			return "wrong_room"
		var start := (c.spawns[0] as Marker3D).global_position
		var end := (c.spawns[1] as Marker3D).global_position
		m.wizard(1).f.teleport(start.lerp(end, 0.5), true)
		row.gate_space = true
	await frames(45)
	if m.networked or not m.opts.school_lab or m.inputs[0] != ci or not ci.human or not ci.frame_clock \
			or not cs.draw_then_aim or not c.has_node("SchoolPicker") or m.opts.school_symbols != row.symbols:
		return "wrong_room"
	if not cs.form_allowed("bolt"):
		return "denied"
	for glyph: String in row.symbols:
		if glyph not in cs.symbols:
			return "denied"
	var w := Witness.new()
	w.watch(m)
	var foe := w.foe
	if not w.lab._live(foe) or not w.lab._live(m.wizard(0).f):
		return "inactive"
	_aim(c, foe.torso.global_position)
	var start_tick := Engine.get_physics_frames()
	await draw(c, st, ci.wand_hand())
	row.draw_ticks = Engine.get_physics_frames() - start_tick
	if w.strokes.size() != 1 or w.strokes[0].size() < 2:
		return "no_stroke"
	if not w.refused.is_empty():
		_identify(w.refused[0], row)
		return "refused"
	if not ci.charged():
		if cs.last_event != null:
			_identify(cs.last_event, row)
			return "no_charge"
		return "fizzle"
	var ev := cs.charge.ev as CastEvent
	if ev == null or ev.stroke != w.strokes[0] or ev.caster != m.wizard(0) or ev.slot != 0:
		return "unmatched"
	# Spend the normal aiming time while holding the charge. No manual
	# Caster.fire, aim override, focus reset or mana top-up.
	await frames(15)
	if not ci.charged() or not w.lab._live(foe) or not w.lab._live(m.wizard(0).f):
		return "interrupted"
	var before := foe.torso.global_position
	var initial_blood := foe.blood
	var voxels := _voxels(foe)
	row.range_m = m.wizard(0).f.torso.global_position.distance_to(before)
	# The dummy can shift naturally during the stroke. Report the distance
	# at release and enforce the same 5–7 m window as the receipt reader.
	if gate_space and not (5.0 <= row.range_m and row.range_m <= 7.0):
		return "wrong_room"
	_aim(c, before)
	await tap(c, ci.wand_hand())
	_identify(ev, row)
	if w.casts != [ev] or w.releases != [ev] or cs.events.size() != 1 or ev.auto_fired \
			or ev.charged_at < 0.0 or ev.fired_at <= ev.charged_at:
		return "unmatched"
	var issue := _recognition(row)
	if issue != "":
		return issue
	var trial := SchoolBolt.takes(ev.spec)
	row.route = "lab" if trial else ("mix" if not ev.spec.payload.is_empty() else "standard")
	var plan: Array = CARRIERS.get(row.subject + "+" + row.payload, [])
	var school := ev.spec.subject
	if not plan.is_empty():
		row.launch_ticket = w.ticket
		row.launch_serial = w.launch_serial
		if not trial or not w.effects.is_empty() or w.ticket != plan[0] or w.launch_serial != w.serial_before + 1 \
				or w.launch_serial != w.lab.serial or not SchoolBolt.Wire.paid(m, ev):
			return "wrong_ticket"
		school = plan[1]
		w.inspect_gate(ev, before, row)
		# Resonance launches immediately. Only the warning-based casts
		# can spend part of the three-second contact window waiting.
		if w.ticket != "resonance":
			while w.trial_body == null and Engine.get_physics_frames() - w.fired_tick <= HZ * 3:
				if m.court != c or m.phase != "fight" or not w.lab._live(foe) or not w.lab._live(ev.caster.f):
					return "interrupted"
				if w.lab.serial != w.launch_serial or w.releases != [ev]:
					return "duplicate"
				w.observe_spawn()
				if w.trial_body == null:
					if w.ended_without_body(row):
						break
					await frames(1)
	else:
		for i in 12:
			if w.primary() != null:
				break
			await frames(1)
	var p := w.primary()
	if p == null:
		return "no_projectile"
	row.body = p.school
	if not plan.is_empty():
		row.piece_serial = p.cast
		row.spawn_ticks = w.spawn_ticks
		if not w.owns_body(ev, p) or (row.spawn_ticks != 0 if w.ticket == "resonance" else row.spawn_ticks <= 0):
			return "wrong_projectile"
	if p.caster != ev.caster.f or p.form != "bolt" or p.school != school:
		return "wrong_projectile"
	if trial:
		if not w.effects.is_empty() or not p.has_meta("school_trial") or p.cast != w.lab.serial:
			return "wrong_projectile"
	elif w.effects.size() != 1 or w.effects[0].id != p.cast or p.has_meta("school_trial"):
		return "wrong_projectile"
	for i in HZ * 3:
		if w.contacts.has(p):
			break
		if not plan.is_empty() and Engine.get_physics_frames() - w.fired_tick >= HZ * 3:
			break
		if m.court != c or m.phase != "fight" or not w.lab._live(foe):
			return "interrupted"
		await frames(1)
	if not w.contacts.has(p):
		return "miss"
	row.merge(w.contacts[p])
	row.reactions = w.reactions.duplicate()
	row.strengths = w.strengths.duplicate()
	if row.ward or not row.hit_target:
		return "blocked"
	if not plan.is_empty() and (row.travel_ticks < row.spawn_ticks or row.travel_ticks > HZ * 3 \
			or not w.owns_body(ev, p) or w.lab.serial != row.launch_serial):
		return "wrong_contact"
	if not _reaction_ok(w, p, row, m):
		return "wrong_reaction"
	var phantom := _phantom(w, p, row, m)
	if row.travel_ticks <= 0 or (not phantom and row.impulse_ns <= 0.0):
		return "no_transfer"
	# Sample displacement and injury after 250 ms of simulation, including
	# deferred hit processing. These are observations, never pass thresholds.
	await frames(30)
	if not is_instance_valid(foe) or not is_instance_valid(foe.torso) or m.court != c:
		return "interrupted"
	if w.casts != [ev] or w.releases != [ev] or w.reactions != row.reactions:
		return "duplicate"
	row.applied_ns = 0.0
	for blow: Dictionary in c.solid.blows:
		if blow.cast == p.cast and blow.fighter == foe and blow.school == p.school and blow.part == row.part:
			if not plan.is_empty() and (not w.carrier_landed or blow.at != w.struck_at):
				continue
			row.applied_ns = float(blow.J)
			break
	if phantom:
		if row.applied_ns != 0.0 or not w.landed.is_empty():
			return "phantom_blow"
	elif row.applied_ns <= 0.0 or not w.landed.has(p.school + "/" + row.part):
		return "unapplied"
	row.blood_loss = initial_blood - foe.blood
	row.voxels_lost = voxels - _voxels(foe)
	row.displacement_m = before.distance_to(foe.torso.global_position)
	row.stance = foe.state
	return "phantom" if phantom else "hit"

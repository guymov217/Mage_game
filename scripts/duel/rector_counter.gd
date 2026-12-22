extends Node
## Both duelists may write a bare glyph while their Ward is actually up.
## The live collision owns the contact. Nothing returns on expiry, at
## range, through a wall or at a side or rear hit.

signal armed(slot: int, school: String)
signal deflected(slot: int, school: String, point: Vector3)
var court: Courtyard
var seats: Array
var pens := [{},{}]
var charges := [{},{}]
var ledger := {}
var _listening := false
var clock := 0.0
var reflected := 0


func setup(room: Courtyard, casters: Array) -> void:
	court = room
	seats = casters
	court.solid.set_meta(&"exam_counter",contact)


## Dots split a receipt. Two Bolts of the same school, even on the same
## tick, never borrow one another's refund. The bot cannot read the ledger.
func _price(ev: CastEvent, effects: Array) -> void:
	if ev.spec!=null and ev.spec.form=="bolt" and not ev.spec.backfire:
		var paid := maxf(0.0,ev.mana_before-ev.mana_after)/maxi(1,ev.spec.copies)
		for fx: SpellFx in effects:
			ledger[fx.id] = paid


func _exit_tree() -> void:
	if is_instance_valid(court) and is_instance_valid(court.solid):
		court.solid.remove_meta(&"exam_counter")


func _can(slot: int) -> bool:
	var cs: Caster = seats[slot]
	var ci := cs.input
	var hand := ci.wand_hand()
	return ci.state()=="ward" and hand>=0 and ci.holds_wand(hand) and ci.can_cast and not ci.charged() \
		and not ci.held_from("draw") and not ci.drawing and cs.wizard.f.alive


func begin(slot: int) -> bool:
	if not pens[slot].is_empty() or not _can(slot):
		return false
	var cs: Caster = seats[slot]
	var ci := cs.input
	var s := Stroke.new()
	s.screen_size = get_viewport().get_visible_rect().size
	s.crosshair = s.screen_size*0.5
	s.hand = ci.wand_hand()
	s.dominant_hand = ci.dominant_hand
	s.add(s.crosshair,0.0)
	var trace := WandTrace.start(cs.wizard,ci.cam.aim_hit().point,s)
	trace.add_point(s.crosshair)
	ci.cam.overlay.begin_pen(s.screen_size,s)
	ci.cam.frozen = true
	pens[slot] = {"s":s,"at":ci.now(),"trace":trace,"point":s.crosshair}
	charges[slot] = {}
	return true


func draw(slot: int, relative: Vector2) -> void:
	var rec: Dictionary = pens[slot]
	if rec.is_empty() or not relative.is_finite():
		return
	var ci: CasterInput = seats[slot].input
	var s: Stroke = rec.s
	var elapsed := maxf(ci.now()-rec.at,s.times[-1])
	rec.point += relative
	var point: Vector2 = rec.point
	if ci.tremor_frac>0.0:
		point += ci.tremor.offset(elapsed,ci.tremor_frac*s.screen_height())
	s.add(point,elapsed)
	rec.trace.add_point(point)
	ci.cam.overlay.move_pen(rec.point)


func _reading(cs: Caster) -> Dictionary:
	return cs.read_opts()


func end(slot: int, cancel := false) -> String:
	var rec: Dictionary = pens[slot]
	if rec.is_empty():
		return ""
	pens[slot] = {}
	var cs: Caster = seats[slot]
	var ci := cs.input
	ci.cam.overlay.end_pen()
	ci.cam.frozen = false
	var trace: WandTrace = rec.trace
	var s: Stroke = rec.s
	s.released_at = maxf(s.times[-1],ci.now()-rec.at)
	trace.release()
	if cancel or not _can(slot) or s.size()<6:
		return ""
	var result := cs.recognizer.recognize(s,_reading(cs))
	if result.echo or result.glyphs.size()!=1 or result.ending!="burst" or result.quality!=RecognitionResult.Quality.CLEAN:
		trace.ash(Color("a99490"),0.44)
		return ""
	var school := Grammar.school_of(result.subject())
	if school=="":
		return ""
	trace.set_trace_color(Caster.school_color(school))
	trace.flash()
	charges[slot] = {"until":clock+Tuning.f("defense.counter_window_s"),"school":school}
	armed.emit(slot,school)
	return school


func _input(ev: InputEvent) -> void:
	if seats.is_empty():
		return
	var ci: CasterInput = seats[0].input
	if not ci.human:
		return
	var active: bool = not pens[0].is_empty()
	if ci.capture_mouse and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		if active:
			end(0,true)
		return
	if ev is InputEventMouseMotion and active:
		draw(0,ci.mouse_delta(ev.relative,true))
		get_viewport().set_input_as_handled()
	elif ev is InputEventMouseButton:
		if ev.button_index==MOUSE_BUTTON_MIDDLE and ev.pressed and active:
			end(0,true)
			get_viewport().set_input_as_handled()
		if ev.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			return
		if ci.hand_of_button(ev.button_index)==ci.wand_hand():
			if ev.pressed and begin(0):
				get_viewport().set_input_as_handled()
			elif not ev.pressed and active:
				end(0)
				get_viewport().set_input_as_handled()
		elif active and not ev.pressed:
			end(0,true)
	elif active and ev is InputEventKey and ev.keycode==KEY_ESCAPE:
		end(0,true)


func _physics_process(dt: float) -> void:
	clock += dt
	if not _listening:
		var spells := court.get_node_or_null("DuelSpells") as DuelSpells
		if spells!=null:
			spells.released.connect(_price)
			_listening = true
	for slot in 2:
		var live := _can(slot)
		if not pens[slot].is_empty() and not live:
			end(slot,true)
		if not charges[slot].is_empty() and (clock>charges[slot].until or not live):
			charges[slot] = {}


## Called only at SpellPhysics.ward_contact, after the normal coverage,
## sweep, obstructions, expiry and dodge checks. Reuse this flying piece.
func contact(p: SolidPieces.Piece, defender: Fighter, at: Vector3) -> bool:
	if p.form!="bolt" or p.school=="chaos" or p.state!=SolidPieces.FLY or p.ward_hit:
		return false
	var slot := defender.slot
	if slot not in [0,1] or charges[slot].is_empty() or clock>charges[slot].until:
		return false
	var cs: Caster = seats[slot]
	if cs.wizard.f!=defender or p.caster!=seats[1-slot].wizard.f or not _can(slot):
		return false
	if not DuelWard.covers(defender,p.vel) or Grammar.school(p.school).get("counter","")!=charges[slot].school:
		return false
	var focus: Vector3 = cs.input.cam.aim_hit().point
	var axis := at.direction_to(focus)
	var normal := SpellContact.deflect_normal(p.vel,axis)
	if axis.is_zero_approx() or normal.is_zero_approx() or axis.dot(cs.input.cam.flat_forward())<0.01:
		return false
	charges[slot] = {}
	var power := Tuning.f("defense.deflect_power")
	p.vel = p.vel.bounce(normal)*power
	p.p0 *= power
	p.pos = at+axis*(p.radius+0.02)
	p.prev = p.pos
	p.basis = SolidPieces.basis_fwd(p.vel)
	p.prev_basis = p.basis
	p.caster = defender
	p.contacts = 0
	p.hit_age = -1.0
	var paid := float(ledger.get(p.cast,0.0))
	ledger.erase(p.cast)
	cs.pool.mana = minf(Tuning.f("mana.max"),cs.pool.mana+paid*Tuning.f("defense.deflect_mana_refund"))
	DuelWard.take(defender,0.0,at,p.school)
	reflected += 1
	deflected.emit(slot,p.school,at)
	return true

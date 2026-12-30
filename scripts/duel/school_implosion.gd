extends Node
## One paid pair, one fixed mouth, one short sweep. The warning itself
## cannot hurt anyone. A late sidestep can still beat the falling sphere.
const Art := preload("res://scripts/duel/school_implosion_art.gd")
const U := Vector3.UP
const WARN_S := 0.42
const DRAW_S := 0.13
const OFFSET_M := 2.12
const REACH_M := 3.0
const HEIGHT_M := 3.50
const RING_M := 0.66
const PULL_K := 0.30
const OVERHEAD_DEG := 45.0
var lab
var duel: DuelMatch
var source: Fighter
var foe: Fighter
var shot: SolidPieces.Piece
var fired := {}
var last := {}
var stage := ""
var down := false
var age := 0.0
var anchor := Vector3.ZERO
var mouth := Vector3.ZERO
var entry := Vector3.ZERO
var side := Vector3.RIGHT
var art: Art
var _claimed := false
var _high := false


static func matches(ev: CastEvent) -> bool:
	var s := ev.spec
	return s != null and s.form == "bolt" and s.subject in ["space","arcane"] and s.payload in ["space","arcane"] \
		and s.subject != s.payload and s.quality == RecognitionResult.Quality.CLEAN and s.polarity == RecognitionResult.Polarity.NORMAL \
		and s.copies == 1 and s.bounces == 0 and not s.homing and not s.backfire and is_finite(s.power) and s.power > 0.0 \
		and ev.result != null and ev.result.glyphs.size() == 2 and not ev.result.echo \
		and ev.result.glyphs[0].symbol == ("two_bars" if s.subject == "space" else "infinity") \
		and ev.result.glyphs[1].symbol == ("two_bars" if s.payload == "space" else "infinity") \
		and not Grammar.extras(s).get("echo",false) and not Grammar.extras(s).has("payload2")


func _ready() -> void:
	lab = get_parent()
	duel = lab.duel
	set_physics_process(false)


func _live() -> bool:
	return is_instance_valid(duel) and lab._active() and duel.opts.players == 2 \
		and not duel.opts.get("coop",false) and not duel.opts.get("cup",false) and not duel.opts.get("ranked",false) \
		and lab._live(source) and lab._live(foe) and SolidPieces.current == duel.court.solid


func release(ev: CastEvent, plan: Dictionary, serial: int) -> void:
	if ev.has_meta(&"fold_cast") or ev.fired_at < 0.0:
		return
	ev.set_meta(&"fold_cast",serial)
	_end()
	source = ev.caster.f
	foe = duel.wizard(1).f
	down = ev.spec.subject == "arcane"
	age = 0.0
	_claimed = false
	_high = false
	var share := Tuning.f("combo.payload_share")
	var budget := float(lab.cfg.dv_mps) * clampf(ev.spec.power,0.0,1.0)
	last = {"result":"", "cast":serial, "budget":budget, "spent":0.0, "pull":Vector3.ZERO, "push":Vector3.ZERO,
		"claims":0, "closed":false, "contact_s":-1.0, "motion":budget * share, "momentum":plan.momentum}
	# Reserve the whole damaging share for the outgoing sweep. No extra
	# hit on entry or on the intake, and a lighter cap on head contact.
	var impulse := minf(float(plan.momentum) * share,Tuning.f("rune.leg_J_max") * (0.35 if down else 1.0))
	fired = {"caster":source,"cast":serial,"school":ev.spec.subject,"effects":plan.effects,"on_contact":_impact,
		"charge":ev.spec.charge,"size":ev.spec.size_class,"draw":false,"speed":plan.speed,"J":impulse}
	if not _live() or impulse <= 0.0 or not _place(ev):
		_end("cover")
		return
	stage = "warning"
	duel.court.solid.blade_walls.append(self)
	set_physics_process(true)
	if DisplayServer.get_name() != "headless":
		art = Art.new()
		duel.court.add_child(art)
		art.quiet = is_instance_valid(duel.court.hud) and duel.court.hud.reduce_motion
	_sound("cast.spark",0.88)
	_paint()


# A direct lock plants a ring beside the target. A floor lock selects
# the exit itself. Both are fixed at the click, never at detonation.
func _place(ev: CastEvent) -> bool:
	var point := ev.lock_point
	var flat := ev.aim_dir.slide(U).normalized()
	if not point.is_finite() or not flat.is_finite() or flat.is_zero_approx() or not ev.tip.is_finite():
		return false
	side = flat.cross(U)
	var chest := foe.torso.global_position
	var direct := (point - chest).slide(U).length() <= 0.55 and absf(point.y - chest.y) < 0.90
	var base := chest if direct else point
	var step := Tuning.f("rune.step_h_m")
	var h: Dictionary = lab.get_parent().slide._ray(base + U * step, Vector3(base.x,-step,base.z))
	if h.is_empty() or h.normal.y < 0.90 or absf(h.position.y) > step:
		return false
	anchor = h.position
	var centre := anchor + U * 1.20
	if not lab._clear(ev.tip,centre):
		return false
	entry = centre - flat * 0.46 if down else ev.tip
	if down:
		mouth = anchor + U * HEIGHT_M
	else:
		mouth = centre + side * OFFSET_M if direct else centre
	var bounds := duel.court._return_bounds()
	return bounds.has_point(Vector2(anchor.x,anchor.z)) and bounds.has_point(Vector2(mouth.x,mouth.z)) \
		and _clear_exit() and _clear_entry()


func _clear_entry() -> bool:
	return lab._clear(entry,anchor + U * 1.20)


func _clear_exit() -> bool:
	return lab._clear(anchor + U * 0.08,mouth) and lab._clear(anchor + U * 1.20,mouth)


func _physics_process(dt: float) -> void:
	if not _live():
		_end("lost")
		return
	age += dt
	if stage == "warning":
		if not _high and age >= WARN_S * 0.61:
			_high = true
			_sound("cast.spark",1.23)
		if age + 0.000001 >= WARN_S:
			if not _clear_exit() or not _clear_entry():
				_end("cover")
				return
			if down:
				_fire(-U)
			else:
				_collapse()
	elif stage == "pull" and age + 0.000001 >= WARN_S + DRAW_S:
		# Re-evaluate which side of the fixed ring he is now on.
		# Once launched, the wave never bends to follow him.
		var offset := (foe.torso.global_position - mouth).slide(U)
		if not _clear_exit() or not _clear_entry() or not lab._clear(mouth,foe.torso.global_position):
			_end("cover")
		elif offset.length() > REACH_M or DuelDodge.passing(foe):
			_end("outside")
		else:
			_fire(offset.normalized() if offset.length() > 0.04 else -side)
	elif stage == "flight":
		if shot == null or not shot.in_flight() or shot.ward_hit or shot.has_meta(&"space_crossed") \
				or shot.pos.distance_to(mouth) >= (HEIGHT_M if down else REACH_M) or shot.age > 0.45:
			_end("spent")
	_paint()


func _collapse() -> void:
	stage = "pull"
	# The Lab's paid Bolt also closes nearby ordered doors.
	preload("res://scripts/duel/pairs/fold_latch.gd").silence(duel.court,self,mouth,Tuning.f("combo.implosion.close_radius_m"))
	_sound("spell.space.cast", 0.72)
	var doors: Node = lab.portals
	if is_instance_valid(doors):
		for gate: Dictionary in doors.gates:
			if mouth.distance_to(gate.at) <= Tuning.f("combo.implosion.close_radius_m") and lab._clear(mouth,gate.at + U * 0.12):
				last.closed = doors.dispel(gate.at)
				break
	var chest := foe.torso.global_position
	var toward := (mouth - chest).slide(U)
	if toward.length() > REACH_M or toward.length() < 0.04 or not lab._clear(mouth,chest) \
			or DuelWard.covers(foe,-toward) or not _claim():
		return
	last.pull = lab.contact._apply(foe,"space",toward.normalized() * float(last.motion) * PULL_K)
	last.spent += (last.pull as Vector3).length()


func _claim() -> bool:
	# Ward direction is resolved at the ring or on the incoming sphere.
	# Looking down at a rune offers no extra protection against this Bolt.
	if not _live() or foe.state != "stand" or Knockback.guarded(foe) or DuelDodge.passing(foe) \
			or not duel.wizard(1).dash_v.is_zero_approx() or not lab.contact.pending.is_empty():
		return false
	if _claimed:
		return true
	if duel.clock < float(lab.ready_at.get(1,-1.0)) or not RuneTrap.claim_control(foe,0.60):
		return false
	lab.ready_at[1] = duel.clock + float(lab.cfg.cooldown_s)
	_claimed = true
	last.claims = 1
	return true


func _fire(direction: Vector3) -> void:
	stage = "flight"
	fired["from"] = mouth
	fired["to"] = mouth + direction
	shot = SpellPhysics.bolt(fired)
	if shot == null:
		_end("lost")
		return
	shot.set_meta(&"school_trial",true)
	shot.can_sever = false
	shot.bounces = 0
	shot.kind = "blunt"
	shot.heat = 0.0
	shot.wet = 0.0
	shot.charge = 0.0
	duel.court.solid.set_cast_cap(fired.cast,fired.J)
	lab.last_body = shot
	_sound("spell.space.cast" if down else "spell.arcane.cast", 0.96 if down else 1.09)


func _impact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if p != shot or p.cast != fired.cast or stage != "flight":
		return
	# A glancing force bead must not buy a second limb hit.
	p.state = SolidPieces.GONE
	p.fade = 0.0
	last.contact_s = age
	if p.ward_hit or hit.get("ward",false):
		_end("ward")
		return
	if not _live() or not hit.first or hit.get("curtain",false) or p.has_meta(&"space_crossed") \
			or not hit.body or hit.fighter != foe or hit.part.severed or hit.part.missing:
		_end("miss")
		return
	for school: String in fired.effects:
		lab.reacted.emit(school,hit.at,fired.effects[school])
	if not _claim():
		_end("contact")
		return
	if down:
		# Spend the movement budget vertically via the ordinary fall,
		# including the no-juggling and collision guards.
		var wish := -U * float(last.budget)
		var dv := Knockback._cap(foe,wish).limit_length(float(last.budget))
		var push := Knockback.rune_push(foe,Knockback.body_mass(foe)*dv.length(),dv,-1.0,[],0.0,0.0,"arcane")
		last.push = push.get("v",Vector3.ZERO)
	else:
		var outward := (hit.dir as Vector3).slide(U).normalized()
		last.push = lab.contact._apply(foe,"arcane",outward * float(last.motion))
	last.spent += (last.push as Vector3).length()
	_end("drop" if down else "blast")


func crossing(_start: Vector3,_motion: Vector3,_kind: String,_reach := 0.0) -> Dictionary:
	return {}


# SolidPieces already shortened the segment to the first physical
# obstruction. A passing Arcane Bolt can snuff the warning, not the
# launched force. A straight-down shot needs an upward-facing Ward.
func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if p.state != SolidPieces.FLY or p.form != "bolt" or p.contacts != 0 or p.ward_hit \
			or p.has_meta(&"space_crossed") or motion.is_zero_approx() or not _live():
		return {}
	if stage == "warning" and p.school == "arcane":
		var t := clampf((mouth - p.pos).dot(motion) / motion.length_squared(),0.0,1.0)
		var at := p.pos + t * motion
		if at.distance_to(mouth) <= RING_M and lab._clear(at,mouth):
			return {"curtain":self,"at":at,"fraction":t,"counter":true}
	elif down and stage == "flight" and p == shot and motion.y < 0.0 and _overhead():
		var chest := foe.torso.global_position
		var t := (chest.y + 0.98 - p.pos.y) / motion.y
		var at := p.pos + t * motion
		if t >= 0.0 and t <= 1.0 and (at - chest).slide(U).length() <= 0.51 and lab._clear(at,chest):
			return {"curtain":self,"at":at,"fraction":t,"counter":false}
	return {}


func _overhead() -> bool:
	return DuelWard.held(duel.wizard(1)) and DuelWard.rune_pitch(foe) <= -OVERHEAD_DEG


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if not _live():
		return false
	if cut.counter and stage == "warning" and p.school == "arcane":
		_sound("cast.spark",0.63)
		_end("closed")
		return false
	if stage != "flight" or p != shot or not down or not _overhead():
		return false
	p.contacts += 1
	p.hit_age = p.age
	p.pos = cut.at
	SpellPhysics.ward_contact(duel.court.solid,p,foe,cut.at,{})
	return true


func _sound(id: String, pitch: float) -> void:
	if is_instance_valid(duel.court.sound):
		var note := duel.court.sound.play(id,mouth,"fold",-6.0)
		if is_instance_valid(note):
			note.set("pitch_scale",pitch)


func _paint() -> void:
	if is_instance_valid(art):
		art.paint(down,entry,mouth,anchor,side,age,WARN_S,shot.pos if shot != null else mouth,stage)


func _exit_tree() -> void:
	_end()


func _end(why := "") -> void:
	if not why.is_empty():
		last.result = why
	if is_instance_valid(duel) and is_instance_valid(duel.court) and is_instance_valid(duel.court.solid):
		duel.court.solid.blade_walls.erase(self)
	if shot != null and shot.in_flight():
		shot.state = SolidPieces.GONE
		shot.fade = 0.0
	shot = null
	if is_instance_valid(art):
		art.queue_free()
	art = null
	stage = ""
	set_physics_process(false)

extends "res://scripts/duel/pairs/wind_bones.gd"
## Necromancy + Air. The skeleton commits to a direction as it
## inhales. Its answer to a hit is recoil, never a hold or a pull.
const Art := preload("res://scripts/duel/pairs/bellows_art.gd")
const Impact := preload("res://scripts/duel/pairs/measure_body.gd")
var bare := Vector3.INF
var waking := 0.0
var rest := 0.0
var punches := {}
var target: Fighter
var launched := -1.0
var _lob := {}
var _receipts := Impact.Contacts.new()


func start() -> void:
	court.hits.landed.connect(_receive_punch)
	super()


func release_look() -> Dictionary:
	return {"chunks": Rib.BONE, "sparks": [Rib.MINT, Rib.WIND[0]], "light": Rib.MINT, "n": 15}


func busy() -> bool:
	return super() or bare.is_finite() or not _lob.is_empty()


func bolt() -> void:
	_lance(ev.aim_dir, 1.0)
	cue("stone_whistle", ev.tip)


func _lance(way: Vector3, k: float) -> void:
	var p := throw_body("necromancy", budget * k, _land.bind(k), Art.flight, ev.tip, way, by_size("speed_mps"))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false
		p.g = 0.0
		p.kind = "blunt"
		if spec.form == "burst":
			p.set_meta(&"ice_orbit_share", k)


func burst() -> void:
	for i in int(cfg.burst_n):
		var a := lerpf(-0.21, 0.21, float(i) / (int(cfg.burst_n) - 1))
		_lance(ev.aim_dir.rotated(UP, a), 1.0 / int(cfg.burst_n))
	cue("bone_click", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var dir: Vector3 = hit.dir
	var at: Vector3 = hit.at
	if hit.get("fighter") != null:
		pressure(hit.fighter, hit.part, at, dir, k, float(cfg.push_mps))
		if blocked.has(hit.fighter.get_instance_id()):
			return
	else:
		at += (hit.normal as Vector3) * 0.08
	_blast(at, dir, float(cfg.lance_m), k * Tuning.f("combo.payload_share"), true)
	note("spear", at)


func _air(at: Vector3, way: Vector3, r: float, radial: bool) -> void:
	var d := way.slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	pulse(at, d, r, radial, float(cfg.blast_s))
	for other in home._alive():
		if other != self and not other.retired:
			other.gust(at, minf(r, float(cfg.cloud_m)))
	note("breath", at)


func _blast(at: Vector3, way: Vector3, r: float, k: float, radial: bool) -> void:
	_air(at, way, r, radial)
	for item: Array in near(at, r):
		var part: VoxelPart = item[2]
		var d := (part.global_position - at).slide(UP).normalized()
		if not radial and way.dot(d) < 0.2:
			continue
		if d.is_zero_approx():
			d = way
		pressure(item[0], part, part.global_position, d, k, float(cfg.push_mps))


func nova() -> void:
	_blast(source.torso.global_position - UP * 0.26, flat_aim(), float(cfg.ring_m), 0.85, true)
	cue("hand_out", feet_point())


func raise() -> void:
	var foot := spot_ahead()
	if not foot.is_finite():
		return
	lasting = true
	var stock := Hands.nearest(self, foot, float(cfg.bone_m))
	if not assemble(stock, foot, flat_aim(), 1.0):
		# The carried bone point can still crack and puff, but no
		# skeleton appears without a free slot, loose remains and room.
		bare = foot
		cue("bone_click", foot)


func imbue() -> void:
	set_coat(_shed)
	cue("bone_click", ev.tip)


func _shed(h: HitEvent, part: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(part):
		return
	coat = 0.0
	var d := (-h.velocity).slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	_lob = {"at": part.global_position, "dir": d}
	note("shed", part)


func _sigh() -> void:
	if age < next_breath:
		return
	next_breath = age + float(cfg.beat_s)
	if not jet.is_empty():
		var hit: Dictionary = jet.hit
		if hit.get("fighter") != null:
			pressure(hit.fighter, hit.part, jet.to, jet.dir, 0.68, float(cfg.push_mps))
			if blocked.has(hit.fighter.get_instance_id()):
				return
		_blast(jet.to - jet.dir * 0.06, jet.dir, float(cfg.lance_m), float(cfg.beam_k), true)


func _trip() -> void:
	if not trap.is_empty():
		var f := sprung(true)
		if is_instance_valid(f):
			var at: Vector3 = trap.at + UP * 0.38
			var p := brushes(f, at, float(cfg.rune_m) + 0.71) if f is Creature else leg(f)
			if is_instance_valid(p) and sees(at, p.global_position):
				trap.clear()
				var d := (f.torso.global_position - at).slide(UP).normalized()
				if d.is_zero_approx():
					d = flat_aim()
				var j := pressure(f, p, p.global_position, d, 0.89, float(cfg.push_mps))
				if j > 0.0:
					_air(at, d, 1.85, true)
					note("sprang", at)
	if age < float(cfg.arm_s):
		return
	for foot: Vector3 in posts:
		var core := foot + UP * 0.92
		for item: Array in near(core, float(cfg.gate_m)):
			if not eligible(item[0]):
				continue
			# A single row opens all its ribs at once.
			for bay: Vector3 in posts:
				var lip := bay + UP * 0.93
				for contact: Array in near(lip, float(cfg.gate_m) + 0.36):
					var part: VoxelPart = contact[2]
					pressure(contact[0], part, part.global_position, flat_aim(), 0.88, float(cfg.push_mps))
				pulse(lip, flat_aim(), 2.63, false)
			posts.clear()
			_air(core, flat_aim(), float(cfg.cloud_m), false)
			note("exhaled")
			return


func _ready_for(f: Fighter) -> bool:
	return eligible(f) and Impact.hostile(self,f) and int(punches.get(f.get_instance_id(), 0)) < 2 and left_for(f) > 0.1


func act(dt: float) -> void:
	var w := walker
	if waking <= 0.0:
		w.recover_hand(dt)
	w.fist = move_toward(w.fist, 0.0, dt * 3.4)
	if w.air:
		_fly(w, dt)
		return
	if rest > 0.0:
		rest = maxf(0.0, rest - dt)
		w.breath = move_toward(w.breath, 0.0, dt * 4.2)
		return
	var origin := w.global_position + UP * 1.04
	if waking > 0.0:
		waking = maxf(0.0, waking - dt)
		w.breath = 1.0 - waking / float(cfg.wind_s)
		w.fist = smoothstep(0.35,1.0,w.breath)
		var touch := w.swing_hand(w.breath)
		if not touch.is_empty() or waking <= 0.0:
			waking = 0.0
			w.breath = 0.0
			rest = float(cfg.retry_s)
			if touch.is_empty():
				note("miss")
			else:
				_punch(w,touch)
		return
	var best := INF
	var aim := Vector3.INF
	for f: Fighter in others():
		if not _ready_for(f):
			continue
		var p := skin_at(f, origin)
		if preload("res://scripts/duel/pairs/scent_hunt.gd").prefer(f, source, target if aim.is_finite() else null, p.distance_to(origin), best) and w.clear_to(p):
			best = p.distance_to(origin)
			aim = p
			target = f
	if not aim.is_finite():
		return
	var d := (aim - origin).slide(UP).normalized()
	if not d.is_zero_approx():
		w.face = d
	if best <= float(cfg.reach_m):
		# Fix height and heading here. A moving foe can duck or sidestep.
		w.wind_hand(aim,float(cfg.reach_m) + float(cfg.reach_skin_m),1.0)
		waking = float(cfg.wind_s)
		cue("hand_open", origin)
		note("inhale", origin)
		return
	var dest := w.floor_at(w.global_position + w.face * dt * float(cfg.walk_mps))
	if not dest.is_finite():
		return
	var start := w.global_position
	w.move_and_collide(dest - start)
	w.stride += 6.1 * w.global_position.distance_to(start)


func _punch(w: Walker, touch: Dictionary) -> void:
	var part: VoxelPart = touch.part
	var at: Vector3 = touch.at
	var axis: Vector3 = touch.way.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = w.face
	if not _ready_for(target) or not is_instance_valid(part) or part.fighter != target or part.missing or part.severed or part.stone:
		note("miss")
		return
	if warded(target,axis,at,spec.subject):
		return
	var braced := Pivot.braced(target,w.face,float(cfg.brace_m))
	var low := Pivot.low(target)
	var amount := float(cfg.breath_k) * (0.38 if braced or low else 1.0)
	var cells: int = (target as Creature).visual.cell_count() if target is Creature and trial_id <= 0 else 0
	var h := blow(target,part,at,axis,budget * float(cfg.hit_k) * amount,spec.subject)
	if h == null:
		return
	h.set_meta(&"bone_safe",true)
	# Normal duel contacts must reach Knockback.on_hit through SpellHits.
	if trial_id > 0:
		h.set_meta(&"school_trial",true)
	eats(h,float(cfg.bite_m) * sqrt(amount))
	# HitQueue applies this one point impulse. No second blast or extra body push.
	var share_ := Tuning.f("spell.payload_push_blast") * Tuning.f("combo.payload_share")
	var v := float(cfg.push_mps) * (1.0 + share_) * clampf(sqrt(spec.power * float(cfg.breath_k)),0.68,1.0)
	var mass := Knockback.body_mass(target)
	if target is Creature:
		mass = minf(mass,Knockback.body_mass(source)) * maxf(0.2,float(home.room.yields(target)))
	var cap := minf(float(home.room.limits().dv_mps),v) * mass
	var impulse := maxf(0.001,KnockbackModel.hit_P(h.momentum(),1.0,target.in_air()))
	# The air payload sets the speed of the shove, as in pressure().
	# Scale the single contact to that speed instead of paying a second push.
	var gain := minf(0.09,cap / impulse) if braced or low else cap / impulse
	KnockbackModel.set_push(h,gain)
	_receipts.watch(h,target,part,cells,self,{"at":at,"w":w,"axis":axis,"braced":braced,"low":low,"J":impulse * gain})


func _receive_punch(h: HitEvent, f: Fighter, part: VoxelPart, result: Dictionary) -> void:
	if not retired and _receipts.read(h,f,part,result) and not f is Creature and is_instance_valid(source):
		_finish_punches()


func _finish_punches() -> void:
	for row: Dictionary in _receipts.take(self):
		if not is_instance_valid(walker) or row.w != walker or walker.dead or not _ready_for_receiver(row.f):
			continue
		var id: int = row.f.get_instance_id()
		punches[id] = int(punches.get(id,0)) + 1
		splash(row.at,UP - row.axis,9,2.64,0.068,Rib.WIND)
		note("pressure",row.f)
		if row.braced or row.low:
			note("braced" if row.braced else "low",row.f)
			continue
		_rebound(walker,row.f,row.p,row.at,row.axis,row.J)


func _ready_for_receiver(f: Fighter) -> bool:
	# The last legal punch may have spent the entire remaining budget.
	return eligible(f) and Impact.hostile(self,f) and int(punches.get(f.get_instance_id(),0)) < 2


func _rebound(w: Walker, f: Fighter, p: VoxelPart, at: Vector3, axis: Vector3, j: float) -> void:
	# The receipt may arrive on a later frame. Carry its actual surface
	# through instead of reading this frame's latest hit on the fighter.
	pay_off_at(f,axis,0.0,Rib.print_of(),"air",p,at)
	_air(at, axis, float(cfg.cloud_m), false)
	# Equal opposite impulse before the safety ceiling. No steering or
	# second punch until the feet touch the floor and recovery is over.
	var speed := minf(j / float(cfg.mass_kg), float(cfg.rebound_mps))
	w.velocity = -axis * speed + UP * float(cfg.hop_mps)
	w.air = true
	launched = age
	note("punch", f)
	note("kickback", {"at": w.global_position, "axis": axis, "v": w.velocity, "J": j, "point":at})
	cue("hand_close", at)


func _fly(w: Walker, dt: float) -> void:
	w.velocity += Vector3.DOWN * 9.81 * dt
	var hit := w.move_and_collide(w.velocity * dt)
	if hit != null:
		var n := hit.get_normal()
		if n.y >= 0.62 and w.velocity.y <= 0.0:
			w.air = false
			w.velocity = Vector3.ZERO
			rest = float(cfg.stun_s)
			note("landed", w.global_position)
			cue("bone_click", w.global_position)
			return
		if w.velocity.dot(n) < 0.0:
			w.velocity = w.velocity.bounce(n) * float(cfg.skid)
			note("bounced", w.global_position)
	w.velocity = w.velocity.move_toward(UP * w.velocity.y, dt * float(cfg.drag))
	if age - launched > 1.65 or w.global_position.y < -2.0:
		w.retire()


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if retired:
		return
	if school == "life":
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
				p.state = SolidPieces.GONE
				note("dust")
		if bare.is_finite() and near_flat(bare, at, r):
			bare = Vector3.INF
			note("dust")
	elif school == "earth" and is_instance_valid(walker) and walker.gap(at) < r and not walker.air:
		waking = 0.0
		_receipts.waiting.clear()
		rest = float(cfg.retry_s)
		note("stopped")


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if not _receipts.waiting.is_empty():
		_finish_punches()
	if bare.is_finite() and age > float(cfg.rise_s):
		_blast(bare + UP * 0.72, flat_aim(), float(cfg.bare_m), 0.59, true)
		note("puff_only")
		bare = Vector3.INF
	if not _lob.is_empty():
		_blast(_lob.at, _lob.dir, float(cfg.coat_m), 0.77, false)
		_lob.clear()
	jet = stream(dt)
	if not jet.is_empty():
		_sigh()
	_trip()


func retire() -> void:
	_receipts.waiting.clear()
	super()
	bare = Vector3.INF
	_lob.clear()


func paint(out: Array) -> void:
	Art.paint(self, out)

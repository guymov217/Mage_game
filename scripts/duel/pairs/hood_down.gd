extends "res://scripts/duel/pairs/shade_body.gd"
## Shadow + Telekinesis. The wisp spends the body share at the point
## of impact. One hand spends the rest at the brim, never on a tow.
const Wisp := preload("res://scripts/duel/pairs/shadow_wisp.gd")
const Art := preload("res://scripts/duel/pairs/hood_down_art.gd")
const Visor := preload("res://scripts/duel/pairs/hood_visor.gd")
var look := {"bright": false, "haze": false}
var grips := []
var flaps := []
var wave := Vector3.INF
var arc := 0.0
var reach := 0.0
var _next_scan := 0.0


func start() -> void:
	# After the head's interpolated pose. The cloth stays on the same mesh.
	process_priority = 2
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.FELT, "sparks": [], "light": Color.BLACK, "n": 11}


func busy() -> bool:
	return super() or not grips.is_empty() or not flaps.is_empty() or wave.is_finite()


func bolt() -> void:
	var p := throw_body("shadow", budget, _arrived.bind(1.0), Art.wisp.bind(look), ev.tip, ev.aim_dir, by_size("wisp_mps"))
	if p != null:
		Wisp.launch(self, p)


func burst() -> void:
	wave = feet_point() + UP * 1.1
	arc = deg_to_rad(float(cfg.fan_deg))
	reach = float(cfg.fan_m)
	cue("mud_out", wave)


func nova() -> void:
	wave = feet_point() + UP
	arc = PI
	reach = float(cfg.nova_m)
	cue("mud_out", wave)


func stream_path(line: Dictionary) -> void:
	var h: Dictionary = line.hit
	if h.get("fighter") != null:
		touch_body(h.fighter, h.part, line.to, line.dir, 0.69)


func wall() -> void:
	posts = row(int(cfg.wall_n), maxf(1.84, spec.radius_m))
	if not posts.is_empty():
		cue("mud_out", posts[posts.size() / 2])


func raise() -> void:
	rise = spot_ahead()
	if rise.is_finite():
		cue("mud_out", rise)


func stepped(f: Fighter, at: Vector3) -> void:
	var p := brushes(f, at, float(cfg.rune_m) + 0.38) if f is Creature else f.torso
	if p == null:
		p = leg(f)
	if is_instance_valid(p):
		touch_body(f, p, p.global_position, at.direction_to(p.global_position), 0.88)


func imbue() -> void:
	set_coat(_ruffle)


func _ruffle(_h: HitEvent, part: VoxelPart) -> void:
	if not retired and coat > 0.0 and is_instance_valid(part):
		# The dark lining is fragile. A landed blow can strip it first.
		coat = 0.0
		_flap(part.global_position)
		note("shed", part)


func shelter_flash(f: Fighter) -> bool:
	if retired or coat <= 0.0 or source != f or not is_instance_valid(f) or not f.alive:
		return false
	coat = 0.0
	_flap(f.head.global_position if is_instance_valid(f.head) else f.torso.global_position)
	note("shaded", f)
	note("shed", f)
	return true


func _flap(at: Vector3) -> void:
	flaps.append({"at": at, "born": age})
	splash(at, UP, 9, 1.8, 0.052, Art.FELT, 0.0)
	cue("hand_close", at)
	if is_instance_valid(court.sound):
		court.sound.play("world.robe_sudden", at, "hood_down")


func on_ground(at: Vector3, k: float) -> void:
	_flap(at)
	# A hat already on the ground takes only the hand's little flip.
	for f: Fighter in others():
		var w := f.get_parent() as Wizard
		if not is_instance_valid(w) or not is_instance_valid(w.hat) or not w.hat.flown:
			continue
		var loose := w.hat.body_
		if is_instance_valid(loose) and loose.global_position.distance_to(at) < 0.68 and sees(at + UP * 0.03, loose.global_position):
			var impulse := minf(budget * k * Tuning.f("combo.payload_share"), loose.mass * 1.72)
			loose.apply_impulse((UP + flat_aim() * 0.41).normalized() * impulse, flat_aim() * 0.09)
			note("flip", loose)
			return


func _sweep() -> void:
	var u := clampf(age / float(cfg.sweep_s), 0.0, 1.0)
	for item: Array in near(wave, reach * u):
		var p: VoxelPart = item[2]
		var dir := (p.global_position - wave).slide(UP).normalized()
		if dir.is_zero_approx():
			dir = flat_aim()
		if flat_aim().angle_to(dir) <= arc:
			touch_body(item[0], p, p.global_position, dir, 0.76)
	if u >= 1.0:
		wave = Vector3.INF


func _snatch(foot: Vector3, radius: float, pillar: bool) -> void:
	var core := foot + UP
	for item: Array in near(core, radius):
		var f: Fighter = item[0]
		if not targetable(f):
			continue
		var p: VoxelPart = item[2]
		var dir := core.direction_to(p.global_position) if pillar else flat_aim()
		touch_body(f, p, p.global_position, dir, 0.82)
		if pillar:
			rise = Vector3.INF
			return


func touch_body(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, k: float) -> void:
	if not targetable(f) or not is_instance_valid(part) or part.severed or part.missing:
		return
	way = flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, way, at, "shadow"):
		return
	var total := budget * k
	var hand_j := total * Tuning.f("combo.payload_share")
	var h := blow(f, part, at, way, total - hand_j, "shadow")
	if h == null:
		return
	_scuff(h, float(cfg.pit_m) * sqrt(k))
	var power := clampf(sqrt(spec.power * k), 0.48, 1.0)
	var forward := way.slide(UP).normalized()
	if forward.is_zero_approx():
		forward = flat_aim()
	if not Knockback.guarded(f):
		_tug(f, part, hand_j, power)
	var speed := maxf(Tuning.f("shadow.impact_floor"), float(cfg.shove_mps) * power)
	pay_off(f, forward, speed / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.dust(), "shadow")


func _scuff(h: HitEvent, depth: float) -> void:
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, depth)


func _tug(f: Fighter, part: VoxelPart, available: float, power: float) -> void:
	var head := f.head
	if not is_instance_valid(head) or head.severed or head.missing:
		if not f is Creature:
			return
		head = part
	var w := f.get_parent() as Wizard
	var hat := w.hat if is_instance_valid(w) else null
	var covered := is_instance_valid(hat) and not hat.flown and is_instance_valid(hat.mi)
	var face := head.global_basis.z.normalized()
	var pull := (face * 0.51 - UP).normalized()
	# A tiny separate nick just under the brim, never a second full hit.
	if not f is Creature and part != head:
		var scratch := minf(1.46, available * 0.18)
		var nick := blow(f, head, head.global_position - UP * 0.036, -face, scratch, "shadow")
		if nick != null:
			_scuff(nick, float(cfg.eye_m) * power)
			available -= scratch
	var cap := float(cfg.pull_mps if covered else cfg.bare_mps)
	var j := minf(available, head.mass * cap * power * float(home.room.yields(f)))
	if not head.freeze and j > 0.0:
		head.apply_impulse(pull * j, face * minf(head.half_ext.z, 0.1))
		_given[f.get_instance_id()] = float(_given.get(f.get_instance_id(), 0.0)) + j
		note("nod", j)
	_flap(head.global_position + UP * 0.16)
	if f is Creature:
		var pause := float(cfg.nod_s) * power * float(home.room.dazes(f))
		if RuneTrap.claim_control(f, pause):
			f.stagger = maxf(f.stagger, pause)
			note("beast_nod", f)
	elif not covered:
		note("bare_nod", f)
	elif not home.blinded(f) and not hat.has_meta(&"hood_owner"):
		var span := minf(2.0, float(cfg.span_s) * power * float(home.room.dazes(f)))
		if span > 0.0 and RuneTrap.claim_control(f, span):
			# The same hand that snaps the head forward catches the brim.
			# Steady it for the initial jolt only. A lost plate still lets it fly.
			hat.hold_t = maxf(hat.hold_t, minf(span, Tuning.f("knockback.hat_hold_s")))
			home.blind(f, span)
			hat.set_meta(&"hood_owner", cast_id)
			var mark := {"f": f, "hat": hat, "token": f.get_meta(&"pair_blind"), "born": age,
				"end": age + span, "lift": 0.0, "view": null, "brim": Art.front(hat)}
			if home.room.mine(f) and DisplayServer.get_name() != "headless":
				mark.view = Visor.new()
				mark.view.still = is_instance_valid(court.hud) and court.hud.reduce_motion
				add_child(mark.view)
			grips.append(mark)
			note("covered", f)


func _can_lift(f: Fighter) -> bool:
	var hand: Caster = home.room.hand(f.slot)
	if not is_instance_valid(hand) or not is_instance_valid(hand.input) or hand.input.drawing or not hand.input.ward_held():
		return false
	var side := "L" if hand.wizard.wand_side() == "R" else "R"
	return CastBody.hand_there(hand.wizard, side) and not hand.wizard.hauled.has(side)


func _follow(mark: Dictionary, dt: float) -> void:
	var f: Fighter = mark.f if is_instance_valid(mark.f) else null
	if (not is_instance_valid(f) or not f.alive or age >= float(mark.end)
			or not is_instance_valid(f.head) or f.head.missing or f.head.severed
			or not is_instance_valid(mark.hat) or mark.hat.flown or not is_instance_valid(mark.hat.mi)
			or mark.hat.get_meta(&"hood_owner", -1) != cast_id or f.get_meta(&"pair_blind", -1.0) != mark.token):
		_free_hat(mark, "released")
		return
	if _can_lift(f):
		mark.lift = minf(1.0, float(mark.lift) + dt / Tuning.f("combo.hood_down.fix_s"))
		f.set_meta(&"lift_brim", mark.lift)
		if mark.lift >= 1.0:
			_free_hat(mark, "lifted")
			cue("hand_open", f.head.global_position)
	else:
		mark.lift = 0.0
		if f.has_meta(&"lift_brim"):
			f.remove_meta(&"lift_brim")


static func head_pose(head: VoxelPart) -> Transform3D:
	return head.mmi.global_transform if is_instance_valid(head.mmi) else head.global_transform


func _free_hat(mark: Dictionary, why: String) -> void:
	if is_instance_valid(mark.f):
		var f: Fighter = mark.f
		if f.get_meta(&"pair_blind", -1.0) == mark.token:
			f.remove_meta(&"pair_blind")
		if f.has_meta(&"lift_brim"):
			f.remove_meta(&"lift_brim")
	if is_instance_valid(mark.hat) and mark.hat.get_meta(&"hood_owner", -1) == cast_id:
		var hat: WizardHat = mark.hat
		hat.remove_meta(&"hood_owner")
		if not hat.flown and is_instance_valid(hat.mi) and hat.mi.is_inside_tree() and is_instance_valid(hat.head) and hat.head.is_inside_tree():
			hat.mi.global_transform = head_pose(hat.head)
	if is_instance_valid(mark.view):
		mark.view.visible = false
		mark.view.queue_free()
	grips.erase(mark)
	if is_instance_valid(home):
		note(why)


func _process(dt: float) -> void:
	for mark: Dictionary in grips:
		if not is_instance_valid(mark.f) or not is_instance_valid(mark.hat) or mark.hat.flown or not is_instance_valid(mark.hat.mi):
			continue
		var hat: WizardHat = mark.hat
		if not is_instance_valid(hat.head) or hat.get_meta(&"hood_owner", -1) != cast_id:
			continue
		# Frame-relative, never compound a previous rendered tilt.
		var u := Art.press(self, mark)
		var angle := deg_to_rad(float(cfg.tilt_deg)) * u
		var offset := Vector3.DOWN * float(cfg.drop_m) * u * hat.f.S
		hat.mi.global_transform = head_pose(hat.head) * Transform3D(Basis(Vector3.RIGHT, angle), offset)
		if is_instance_valid(mark.view):
			mark.view.lower(u)
	super(dt)


func arcane(at: Vector3, r: float) -> void:
	for mark: Dictionary in grips.duplicate():
		if is_instance_valid(mark.f) and brushes(mark.f, at, r) != null:
			_free_hat(mark, "broken")
	for foot: Vector3 in posts.duplicate():
		if foot.distance_to(at) < r or (foot + UP).distance_to(at) < r:
			posts.erase(foot)
	if rise.is_finite() and rise.distance_to(at) < r:
		rise = Vector3.INF
	if not trap.is_empty() and at.distance_to(trap.at) < r:
		trap.clear()
	if coat > 0.0 and is_instance_valid(source) and brushes(source, at, r) != null:
		coat = 0.0
		note("shed")


func felt(school: String, at: Vector3, r: float, _energy: float, from: Vector3) -> void:
	if school == "light":
		Wisp.bend(self, look, at, r, from)


func lit_segment(a: Vector3, b: Vector3, width: float, _skin: Fighter) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			Wisp.bend(self, look, Geometry3D.get_closest_point_to_segment(p.pos, a, b), width, a)


func hazard(at: Vector3) -> Vector3:
	if rise.is_finite() and near_flat(rise, at, float(cfg.raise_reach_m)):
		return rise
	for p: Vector3 in posts:
		if near_flat(p, at, float(cfg.wall_hit_m)):
			return p
	return Vector3.INF


func work(dt: float) -> void:
	if retired:
		return
	super(dt)
	Wisp.travel(self, look)
	for mark: Dictionary in grips.duplicate():
		_follow(mark, dt)
	for e: Dictionary in flaps.duplicate():
		if age > float(e.born) + float(cfg.slap_s):
			flaps.erase(e)
	if wave.is_finite():
		_sweep()
	if age < _next_scan:
		return
	_next_scan = age + 0.05
	for foot: Vector3 in posts:
		_snatch(foot, float(cfg.wall_hit_m), false)
	if rise.is_finite():
		if age > float(cfg.raise_s):
			rise = Vector3.INF
		elif age > 0.18:
			_snatch(rise, float(cfg.raise_reach_m), true)


func retire() -> void:
	super()
	wave = Vector3.INF
	flaps.clear()
	for mark: Dictionary in grips.duplicate():
		_free_hat(mark, "retired")


func _exit_tree() -> void:
	for mark: Dictionary in grips.duplicate():
		_free_hat(mark, "released")
	super()


func paint(out: Array) -> void:
	Art.paint(self, out)

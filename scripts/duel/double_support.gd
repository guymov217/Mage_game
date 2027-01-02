extends Node
## One per School Lab round. Called once, after the shared body/terrain hit
## and Ward gate. No extra spell, impact, price, hit queue or detached timer.
const Art := preload("res://scripts/duel/school_fx.gd")
const Cue := preload("res://scripts/duel/root_quiet_art.gd")
const PULSE_S := 0.65
const MAX_LOSS := 4.0
const SILENCE_S := 1.5
const CUES := 4

var _quiet: CasterInput
var _victim: Fighter
var _muted_light := false
var _remaining := 0.0
var _mute: Cue
var _blood_after := -1.0


func _ready() -> void:
	set_physics_process(false)


func resolve(lab, id: String, caster: Fighter, f: Fighter, part: VoxelPart,
		at: Vector3, axis: Vector3, k: float, _reverse: bool) -> Vector3:
	# The lab has already reversed the horizontal axis for inverted casts.
	k = clampf(k, 0.0, 1.0)
	if k <= 0.0 or not lab._active() or not lab._live(caster):
		return Vector3.ZERO
	if id == "life":
		_mend(lab.duel.court, caster, k * float(lab.cfg.heal))
		return Vector3.ZERO
	if id == "sound":
		lab._debris("sound", at, axis, k, {})
	var jump := f == null
	if jump:
		# In a two-seat lab a dry lightning jump starts on scenery. Never
		# bounce back to the same body or to the caster.
		if id not in ["lightning", "sound"]:
			return Vector3.ZERO
		var rival: Fighter = lab._other(caster, at)
		if not lab._live(rival):
			return Vector3.ZERO
		f = rival
		part = f.torso
		var dest := part.global_position
		if dest.distance_to(at) > float(lab.cfg.radius_m) or not lab._clear(at, dest):
			return Vector3.ZERO
	if f == caster or not lab._live(f) or not _attached(part) or DuelDodge.passing(f):
		return Vector3.ZERO
	if DuelWard.held(lab.duel.wizard(f.slot)) or Knockback.rune_ward_k(f) < 1.0:
		return Vector3.ZERO
	match id:
		"blood":
			if lab.duel.clock >= _blood_after and _pulse(lab.duel.court, f, k) > 0.0:
				_blood_after = float(lab.duel.clock) + float(lab.cfg.cooldown_s)
		"lightning":
			# Single charge budget. A wet body can still share that charge
			# between its wet limbs through the ordinary Lightning handler.
			if jump:
				_arc(lab.duel.court, at, part.global_position)
			at = part.global_position if jump else at
			var lift: Vector3 = lab._reaction("lightning", caster, f, part, at, axis, k, {})
			lift.y = maxf(lift.y, float(lab.cfg.dv_mps) * k * 0.35)
			return lift
		"sound":
			if lab.friends != null:
				lab.friends.cork(f, k)      # (there more than two may be fighting: one cork a wand)
			else:
				_quiet_wand(lab, f, k)
	return Vector3.ZERO


static func _attached(p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.missing and not p.severed


# VoxelPart.bleed_step also counts a fading stump separately from the
# ordinary and arterial streams. Read its rate without advancing its timer.
static func _flow(p: VoxelPart) -> float:
	return p.bleed + p.artery + (2.5 * maxf(0.0, 1.0 - p.stump_t / 12.0) if p.stump else 0.0)


static func _mend(court: Node3D, caster: Fighter, heal: float) -> void:
	# Fighter.staunch() is for between bouts and clears death timers too.
	# Here only close existing wounds and a single hairline fracture.
	var repaired := false
	var cues := 0
	for p: VoxelPart in caster.parts:
		if not _attached(p) or SpellHits.cauterized(p):
			continue
		var crack := not repaired and p.fracture == 1 and not p.fractured and p.hp > 0.0
		if not crack and _flow(p) <= 0.0:
			continue
		if crack:
			p.fracture = 0
			repaired = true
		if preload("res://scripts/duel/pairs/life_suture.gd").extract(p):
			continue
		p.bleed = 0.0
		p.artery = 0.0
		if p.stump:
			p.stump_t = maxf(p.stump_t, 12.0)
		if cues < CUES or crack:
			_bloom(court, p, "life")
			cues += 1
	caster.blood = minf(100.0, caster.blood + heal)
	Matter.douse_part(caster.torso)


static func _pulse(court: Node3D, f: Fighter, k: float) -> float:
	var flow := 0.0
	var cues := 0
	for p: VoxelPart in f.parts:
		if not _attached(p) or _flow(p) <= 0.0:
			continue
		flow += _flow(p)
		if cues < CUES:
			_bloom(court, p, "blood")
			cues += 1
	# A single extra beat, not a new wound or repeated damage. Leave at
	# least one unit of blood. The actual cuts still clot at normal speed.
	var loss := minf(maxf(0.0, f.blood - 1.0), minf(MAX_LOSS, f.blood_lost(flow, PULSE_S)) * k)
	f.blood -= loss
	return loss


static func _bloom(court: Node3D, p: VoxelPart, id: String) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(court):
		return
	var bloom: Variant = Art.Impact.play(court, p.global_position, id, "", 0.52, 0.31)
	if bloom != null:
		bloom.follow = p


func _quiet_wand(lab, f: Fighter, k: float) -> void:
	var ci: CasterInput = lab.duel.inputs[f.slot]
	var now := float(lab.duel.clock)
	if is_instance_valid(_quiet) or not is_instance_valid(ci) or ci.trial_guard or not ci.holds.is_empty():
		return
	if f.state != "stand" or Knockback.guarded(f) or now < float(lab.ready_at.get(f.slot, -1.0)):
		return
	var span := SILENCE_S * k
	if not RuneTrap.claim_control(f, span):
		return
	lab.ready_at[f.slot] = now + span + float(lab.cfg.cooldown_s)
	# The wand-only guard blocks new drawing and clicks to fire. Do not
	# cancel strokes, discard stored shots, or freeze walking and dodging.
	_remaining = span
	_quiet = ci
	_victim = f
	_quiet.trial_guard = true
	_muted_light = not ci.wizard.tip_light_off
	ci.wizard.tip_light_off = true
	_mute = Cue.mute(lab.duel.court, ci.wizard, span)
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	_remaining -= dt
	if _remaining <= 0.0 or not is_instance_valid(_quiet) or not is_instance_valid(_quiet.wizard) \
			or not is_instance_valid(_victim) or not _victim.alive or _quiet.wizard.f != _victim \
			or _quiet.ward_held() or not _quiet.trial_guard or not _quiet.holds.is_empty():
		_release()
	elif is_instance_valid(_mute):
		_mute.track(_quiet.wizard.tip(), _remaining)


func _release() -> void:
	if is_instance_valid(_quiet) and is_instance_valid(_quiet.wizard) and _quiet.wizard.f == _victim:
		# Raising a Ward breaks the resonance. It owns its own trial_guard
		# from now until it lowers. Never clear a new life or a live Ward.
		if not _quiet.ward_held():
			_quiet.trial_guard = false
		if _muted_light:
			_quiet.wizard.tip_light_off = false
	if is_instance_valid(_mute):
		_mute.hide()
		_mute.queue_free()
	_mute = null
	_victim = null
	_quiet = null
	set_physics_process(false)


func _exit_tree() -> void:
	_release()


# Thin hot core between two visible endpoints. The short impact effect
# owns the ribbon so pausing or replacing the court cannot orphan an arc.
static func _arc(court: Node3D, start: Vector3, finish: Vector3) -> void:
	if DisplayServer.get_name() == "headless" or start.distance_squared_to(finish) < 0.01:
		return
	var spark: Node3D = Art.Impact.play(court, finish, "lightning", "", 0.22, 0.54)
	if spark == null:
		return
	var forward := start.direction_to(finish)
	var side := forward.cross(Vector3.UP if absf(forward.y) < 0.9 else Vector3.RIGHT).normalized()
	var normal := forward.cross(side)
	var mesh := ImmediateMesh.new()
	var ribbon := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	var p := start
	for i in range(1, 9):
		var q := start.lerp(finish, float(i) / 8.0)
		if i < 8:
			q += (side * sin(i * 2.4) + normal * cos(i * 3.3)) * 0.09
		for width: Vector3 in [side * 0.032, normal * 0.021]:
			mesh.surface_set_color(Color("ffb413") if width.length() > 0.025 else Color("ffffcd"))
			for v: Vector3 in [p - width, p + width, q + width, p - width, q + width, q - width]:
				mesh.surface_add_vertex(v - start)
		p = q
	mesh.surface_end()
	ribbon.mesh = mesh
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ribbon.top_level = true
	spark.add_child(ribbon)
	ribbon.global_position = start

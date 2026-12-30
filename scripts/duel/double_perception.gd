extends Node
## Transient, offline School Lab perception. BotEyes still owns visibility,
## reaction delay, actual projectiles and the decision whether to attack.
const Mirage := preload("res://scripts/duel/mirage_art.gd")
const Impact := preload("res://scripts/duel/school_impact.gd")
const SCHOOLS := ["shadow", "light", "psychic", "illusion"]
const UP := Vector3.UP
var kind := ""
var echoes := PackedVector3Array()
var _lab
var _duel: DuelMatch
var _caster: Fighter
var _foe: Fighter
var _origin := Vector3.ZERO
var _start := Vector3.ZERO
var _forward := Vector3.FORWARD
var _side := Vector3.RIGHT
var _born := 0.0
var _expires := 0.0
var _light_ready := -1.0
var _contact_tick := 0
var _frame := -1
var _art: Tableau
var _copies: Array[Mirage] = []


func _ready() -> void:
	set_physics_process(false)


func resolve(lab, id: String, caster: Fighter, f: Fighter, part: VoxelPart, at: Vector3,
		axis: Vector3, k: float, reverse: bool) -> Vector3:
	if lab != get_parent() or id not in SCHOOLS or k <= 0.0 or not at.is_finite():
		return Vector3.ZERO
	var duel: DuelMatch = lab.duel
	if not is_instance_valid(duel) or duel.networked or not duel.opts.get("school_lab", false) \
			or duel.opts.get("ranked", false) or duel.opts.players != 2 or not lab._active() \
			or not lab._live(caster) or caster.slot != 0:
		return Vector3.ZERO
	var foe := duel.wizard(1).f
	if is_instance_valid(foe) and foe.has_meta(&"ord_clear_mind") and id in ["illusion","psychic"]:
		return Vector3.ZERO
	if not lab._live(foe) or (f != null and (f != foe or not is_instance_valid(part) or part.severed)):
		return Vector3.ZERO
	var radius := float(lab.cfg.radius_m)
	var here := caster.torso.global_position
	var there := foe.torso.global_position
	var near: bool = at.distance_to(there) <= radius and lab._clear(at, there)
	var local: bool = at.distance_to(here) <= radius and lab._clear(at, here)
	if id == "light" and (kind != "shadow" or local):
		# An image may be outside both wizards' fields. A direct reveal
		# there still works but does not buy an extra stage light.
		lab.reveal_images(at)
	if not near and not (local and id in ["shadow", "light"]):
		return Vector3.ZERO
	if id == "light":
		# Cleansing is always allowed. Repeated bolts cannot prolong stage light.
		if near:
			lab.clear_mirrors()
			if kind != "light":
				dispel()
		if duel.clock < _light_ready or kind != "":
			return Vector3.ZERO
	else:
		if duel.clock < lab.trick_after or (near and Knockback.rune_ward_k(foe) < 1.0):
			return Vector3.ZERO
		if id == "psychic" and not _sight(lab, here, there):
			return Vector3.ZERO
		dispel()
	_lab = lab
	_duel = duel
	_caster = caster
	_foe = foe
	_origin = at
	_start = here
	_forward = Vector3(there.x - here.x, 0, there.z - here.z).normalized()
	if _forward.is_zero_approx():
		_forward = axis if not axis.is_zero_approx() else Vector3.FORWARD
	_side = _forward.cross(UP) * (-1.0 if reverse else 1.0)
	_born = duel.clock
	_expires = _born + float(lab.cfg.max_s) * clampf(k, 0.0, 1.0)
	kind = id
	if id == "illusion" or id == "psychic":
		_project()
		if echoes.is_empty():
			dispel()
			return Vector3.ZERO
	if id == "psychic":
		_contact_tick = Engine.get_physics_frames()
		foe.hit_taken.connect(_release)
	var next := _expires + float(lab.cfg.cooldown_s)
	if id == "light":
		_light_ready = next
		# Only a lit adversary suppresses the single-school deception.
		if near:
			lab.trick_after = maxf(lab.trick_after, _expires)
	else:
		lab.trick_after = next
	set_physics_process(true)
	if not duel.headless() and DisplayServer.get_name() != "headless":
		_art = Tableau.new()
		add_child(_art)
		_art.prepare(_forward)
		_paint()
	return Vector3.ZERO


func _sight(lab, a: Vector3, b: Vector3) -> bool:
	if not lab._clear(a, b):
		return false
	var mist: Matter = lab.duel.court.matter
	if is_instance_valid(mist) and mist.obscures(a, b):
		return false
	var spells: Node = lab.duel.court.get_node_or_null("DuelSpells")
	if spells != null:
		for effect in spells.get_children():
			if effect.has_method("obscures") and effect.obscures(a, b):
				return false
	return true


func _active() -> bool:
	return kind != "" and is_instance_valid(_duel) and _duel.clock < _expires \
		and is_instance_valid(_lab) and is_instance_valid(_duel.court) and _lab._active() \
		and _lab._live(_caster) and _lab._live(_foe)


func _release(_fighter: Fighter, _info: Dictionary) -> void:
	# The contact that creates the reflection also queues a normal blow.
	if Engine.get_physics_frames() > _contact_tick + 1:
		dispel()


func dispel() -> void:
	if is_instance_valid(_foe) and _foe.hit_taken.is_connected(_release):
		_foe.hit_taken.disconnect(_release)
	if is_instance_valid(_art):
		_art.hide()
		_art.queue_free()
		_art = null
	for image in _copies:
		image.hide()
		image.queue_free()
	_copies.clear()
	kind = ""
	echoes.clear()
	_frame = -1
	set_physics_process(false)


func _inside(p: Vector3) -> bool:
	return p.distance_to(_origin) <= float(_lab.cfg.radius_m) and _lab._clear(_origin, p)


func reveal_at(at: Vector3) -> void:
	if not _active():
		return
	if kind == "shadow" and _inside(at):
		dispel()
	elif kind == "illusion":
		for p in echoes:
			if p.distance_to(at) <= float(_lab.cfg.radius_m) and _lab._clear(at, p):
				dispel()
				return


func veiled(source: Wizard) -> bool:
	if kind != "shadow" or not is_instance_valid(source) or not _active():
		return false
	if source.f != _caster and source.f != _foe:
		return false
	return _inside(source.f.torso.global_position)


func perceived(human: Dictionary) -> Variant:
	if not _active() or human.get("slot", -1) != _caster.slot:
		return null
	if kind == "shadow":
		if not _inside(human.pos):
			return null
		# A concealed trace still leaves a moving, targetable body, a real
		# charged orb, danger warnings and every launched projectile visible.
		var quiet := human.duplicate()
		quiet.drawing = false
		quiet.colors = []
		quiet.erase("pair")
		return quiet
	if echoes.is_empty() or kind == "light":
		return null
	if _foe.has_meta(&"ord_clear_mind") and kind in ["illusion","psychic"]:
		return null
	if kind == "psychic" and not _sight(_lab, human.pos, _foe.torso.global_position):
		dispel()
		return null
	for p in echoes:
		if not _lab._clear(human.pos, p) or not _lab._clear(_foe.torso.global_position, p):
			continue
		var fake := human.duplicate()
		var shift: Vector3 = p - human.pos
		for key in ["pos", "head", "arm"]:
			if fake.has(key):
				fake[key] += shift
		# Only the drawing is copied. Never manufacture a charge or shot.
		fake.orb = {}
		if kind == "psychic":
			fake.vel = -human.get("vel", Vector3.ZERO)
		return fake
	return null


func _project() -> void:
	echoes.clear()
	var p := _caster.torso.global_position
	var radius := float(_lab.cfg.radius_m)
	var age := _duel.clock - _born
	var fan := 0.48 + 0.52 * smoothstep(0, float(_lab.cfg.echo_s), age)
	var mirrored := kind == "psychic"
	var motion := p - _start
	motion.y = 0.0
	for i in (1 if mirrored else 3):
		var width := 0.37 if i == 0 else (-0.41 if i == 1 else 0.72)
		var depth := 0.56 if i < 2 else 0.32
		var spot := p + (_side * width + _forward * depth) * radius * fan
		if mirrored:
			# Fixed mirror centre, opposite horizontal movement. An excessive
			# separation or a new wall breaks the link instead of teleporting.
			spot = p - motion * 2.0 + (_side * width + _forward * depth) * radius
		if spot.distance_to(p) > radius or not _lab._clear(p, spot):
			continue
		if not _lab._clear(p + UP * 0.49, spot + UP * 0.49):
			continue
		echoes.append(spot)


func _physics_process(_dt: float) -> void:
	if not _active():
		dispel()
		return
	var tick := int(30.0 * (_duel.clock - _born))
	if tick == _frame:
		return
	_frame = tick
	if kind == "psychic" and not _sight(_lab, _caster.torso.global_position, _foe.torso.global_position):
		dispel()
		return
	if kind in ["illusion", "psychic"]:
		_project()
		if echoes.is_empty():
			dispel()
			return
	if is_instance_valid(_art):
		_paint()


func _paint() -> void:
	var elapsed := _duel.clock - _born
	var radius := float(_lab.cfg.radius_m)
	var duration := _expires - _born
	var trace: WandTrace = _duel.inputs[_caster.slot].trace
	# Real clothes on all three projections. The shared pen draws only
	# the dashed wand strokes, never a second layer of paper silhouettes.
	if kind == "illusion":
		_pose_copies(duration - elapsed)
		if not is_instance_valid(trace) or trace.pts.size() < 2:
			_art.pen.clear_surfaces()
			return
	_art.begin_pose(_origin, elapsed / maxf(0.001, duration), kind)
	if kind == "shadow" or kind == "light":
		var ys := _foe if _foe.torso.global_position.distance_to(_origin) < _caster.torso.global_position.distance_to(_origin) else _caster
		var floor_y := ys.torso.global_position.y - ys.torso_y * ys.S
		_art.field(elapsed, radius, floor_y, kind == "shadow")
		if kind == "light":
			for w: Fighter in [_caster, _foe]:
				var pos := w.torso.global_position
				if not _inside(pos):
					continue
				var look: Vector3 = _duel.cams[w.slot].look_dir()
				var to_light := pos.direction_to(_origin)
				if to_light.is_zero_approx():
					to_light = -_forward if w == _foe else _forward
				if look.dot(to_light) > 0.0:
					_art.crown(pos, elapsed)
	elif kind == "illusion":
		var tip := _duel.wizard(_caster.slot).tip() - _caster.torso.global_position
		for p in echoes:
			_art.stroke(_art.to_local(p), _art.to_local(p + tip), trace)
	else:
		for i in echoes.size():
			_art.figure(echoes[i], trace, elapsed, i)
	_art.pen.surface_end()


func _pose_copies(left: float) -> void:
	for i in echoes.size():
		if i==_copies.size():
			var image := Mirage.new()
			add_child(image)
			image.place(_caster, echoes[i], left)
			_copies.append(image)
		else:
			_copies[i].show()
			_copies[i].global_position = echoes[i]
	for i in range(echoes.size(),_copies.size()):
		_copies[i].hide()


# One depth-tested mesh for fields, psychic silhouettes and wand trails.
class Tableau extends Impact:
	func prepare(forward: Vector3) -> void:
		set_process(false)
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		basis = Basis(forward.cross(U), U, -forward)
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh = pen

	func begin_pose(at: Vector3, u: float, school: String) -> void:
		global_position = at
		pen.clear_surfaces()
		pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
		tint = Color(PALETTE[school][0])
		glow = Color(PALETTE[school][1])
		alpha = 1.0 - smoothstep(0.71, 1.0, u)
		stroke_count = 0

	func field(seconds: float, r: float, y: float, night: bool) -> void:
		# Sparse scalloped ribs and low sills keep opponents readable.
		var floor_at := U * (y - global_position.y + 0.045)
		for i in 12:
			var a := i * TAU / 12.0 + seconds * 0.19
			var d := _rad(a)
			var edge := d.cross(U)
			var p := floor_at + d * r
			var q := floor_at + _rad(a + TAU / 12) * r
			var knot := (p + q) * 0.5 + U * (0.11 + 0.05 * sin(i + seconds * 3.8))
			_line(p, knot, 0.035, glow)
			_line(knot, q, 0.037, tint.lerp(glow, 0.46))
			_blade(p, U * 0.33 - d * 0.1, edge * 0.088, tint)
			if night:
				var spring := p + U * 1.38
				var joint := floor_at + d * r * 0.68 + U * 2.54
				var tip := floor_at + d * r * 0.17 + U * 3.03
				_tri(p, spring - edge * 0.28, spring + edge * 0.28, Color(tint, 0.2))
				_tri(spring - edge * 0.28, spring + edge * 0.28, joint, Color(tint, 0.19))
				_line(p, spring, 0.018, Color(glow, 0.47))
				_line(spring, joint, 0.029, Color(glow, 0.51))
				_line(joint, tip, 0.037, Color(tint.lerp(glow, 0.47), 0.74))
			elif i % 2 == 0:
				var top := floor_at + U * 3.12 + d * 0.52
				_facet(top, Vector3(0.092, 0.163, 0.096), glow)
				_tri(top, p - edge * 0.46, p + edge * 0.46, Color(glow, 0.096))
				_line(p, top, 0.012, Color(tint, 0.36))

	func crown(pos: Vector3, seconds: float) -> void:
		var p := to_local(pos) + U * (1.32 + sin(seconds * 6.1) * 0.041)
		for i in 8:
			var d := _face(i * PI * 0.25)
			_blade(p, d * (0.085 if i % 2 else 0.186), d.cross(Z) * 0.029, glow)
		for i in 4:
			_facet(p + _rad(i * PI * 0.5 + seconds * 1.94) * 0.25, Vector3(0.022, 0.048, 0.021), tint)

	func figure(pos: Vector3, trace: WandTrace, seconds: float, seat: int) -> void:
		var p := to_local(pos)
		var head := p + U * 0.36
		var brim := head + U * 0.14
		var cape := Color(tint.lerp(glow, 0.29), 0.28)
		var rim := Color(glow, 0.72)
		for s: float in [-1.0, 1.0]:
			var shoulder := p + X * 0.22 * s + U * 0.13
			var foot := p + X * s * 0.34 - U * 0.88 + Z * 0.09
			var cuff := p + X * s * 0.33 - U * 0.11 - Z * 0.29
			_tri(shoulder, foot, p - U * 0.77, cape)
			_tri(shoulder, p + U * 0.2, p - U * 0.77, cape)
			_line(shoulder, foot, 0.021, rim)
			_line(shoulder, cuff, 0.102, Color(tint, 0.6))
			_line(foot, p - U * 0.77, 0.029, glow)
			_facet(head + X * s * 0.064 - Z * 0.117, Vector3(0.035,0.024,0.025), glow)
		_facet(head, Vector3(0.148, 0.167, 0.13), cape)
		_arc(brim, X * 0.31, Z * 0.31, 0.0, TAU, 0.043, rim, 10)
		_blade(brim - U * 0.09, U * 0.59 + X * 0.13, X * 0.21, cape)
		var hand := p + X * 0.33 - U * 0.11 - Z * 0.29
		var tip := hand + Vector3(0.08, 0.27 + sin(6.0 * seconds + seat) * 0.052, -0.28)
		_line(hand, tip, 0.041, glow)
		if not is_instance_valid(trace) or trace.pts.size() < 2:
			return
		stroke(p, tip, trace)


	func stroke(p: Vector3, tip: Vector3, trace: WandTrace) -> void:
		var rim := Color(glow, 0.72)
		# The stroke is sampled in its original order without touching
		# input. Dashes and a lighter trail identify an incorporeal copy.
		var prev := tip
		var n := mini(24, trace.pts.size())
		for j in n:
			var index := roundi(float(j) * (trace.pts.size() - 1) / (n - 1))
			var q := trace.local_of(trace.pts[index]).limit_length(0.61)
			var at := p + Vector3(0, 0.31, -0.89) + q
			if j > 0 and j % 3 != 0:
				_line(prev, at, 0.031, rim)
			prev = at
		_line(tip, prev, 0.012, Color(tint, 0.64))
		_facet(prev, Vector3.ONE * 0.038, glow)

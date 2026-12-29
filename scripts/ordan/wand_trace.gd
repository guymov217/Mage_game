class_name WandTrace
extends Node3D
## The stroke's trace in the world (docs/DESIGN.md, "היריב עדיין קורא את הקסם"): the glyph glows about a metre in front of
## the wand (trace.distance_m). Screen-right moves the pen to the caster's right.
## The light is readable from either side of its plane. It lives in the world,
## so every camera sees it (the foe's too). It grows while the stroke is drawn, unshaded and additive, white-gold until the
## glyph's school is known (set_trace_color), sparks at the pen's end; released, it fades out in trace.fade_s and is gone.
## Parts (step 3, the caster's live reading): a comma starts a new part (mark_part) and each part takes its own glyph's
## colour (set_part_color: a chain reads blue then orange), carried per vertex; flash() is the comma's blink ("הקו מהבהב
## ברגע שהפסיק נקלט").
##
## The plane: n = from the wand's tip toward the locked point; up = the world's up laid on the plane; the stroke's screen x
## runs along n x up for the caster and up x n for an opponent facing the caster, its screen y (down) along -up. The
## actor basis remains (up x n, up, n): a point of the glyph is (view_x * dx, -dy, 0) * k in it, k = trace.size_m_per_screen_h / the
## screen's height, (dx, dy) the pen's offset from the crosshair (where the stroke starts).

var lock_point := Vector3.ZERO
var normal := Vector3.FORWARD     # n: toward the locked point
var up_dir := Vector3.UP
var crosshair := Vector2(800, 450)
var m_per_px := 0.0026
var _unscaled_m_per_px := m_per_px
var pts := PackedVector2Array()   # the pen's samples kept for the line (screen px)
var released := false
var fade := 1.0                   # 1 while drawn and at the release, down to 0 over trace.fade_s, then freed
var color := Color.WHITE          # the whole trace's colour (set_trace_color); parts may differ (part_colors)
var dim := 1.0                    # brightness against a live trace (a cancelled one: trace.cancel_energy, grey ash)
var blur := 0.0                   # 0..1: a ringing head blurs the line ("מכה בראש: הקו מטושטש"): wider, softer, no hot core
var part_starts: Array[int] = [0] # the index in pts where each part starts (a comma starts the next)
var part_colors: Array[Color] = []
var hold_k := -1.0                # 0..1: the held flick at the pen on its way to a Beam (hold_ring); < 0: no ring
var flash_k := 0.0                # the comma's blink: 1 at the flash, down to 0 over trace.comma_flash_s
var part_ends: Array[Color] = []  # a part drawn as a run from its colour into this one (a mixture: set_part_gradient); alpha 0 = none

var core: MeshInstance3D
var ring: MeshInstance3D          # the hold ring (made the first time a flick is held)
var halo: MeshInstance3D
var sparks: CPUParticles3D
var _core_mat: ShaderMaterial
var _halo_mat: ShaderMaterial
var _ink_mat: ShaderMaterial
var _wizard: Wizard
var _has_source := false
var _offset := Vector3.ZERO      # the glyph's centre from his trunk at the lock (it walks with him while drawn)
var _min_step := 1.5
var _line_dirty := false
var centre_px := Vector2.ZERO     # the glyph's middle on the screen so far (px from the crosshair), eased: it is kept centred
var shrink := -1.0                # >= 0: the released glyph is shrinking into the wand's tip (a charged spell), this far (0..1)
var _shrink_from := Transform3D()
var _view_x := -1.0

# UV.x is cumulative path length in metres. Both light passes and the dark
# deposit share this edge. It stays fixed on the line when the pen moves.
const BLOT_MASK := """
uniform vec3 ink_blot = vec3(0.0);
float stain(vec2 uv) {
	if (ink_blot.x <= 0.0) { return 0.0; }
	float t = uv.x / ink_blot.x;
	float width = mix(ink_blot.y, ink_blot.z, fract(floor(t) * 0.618034));
	float edge = abs(fract(t) - 0.5) * ink_blot.x;
	float taper = 1.0 - 0.23 * pow(abs(uv.y * 2.0 - 1.0), 3.0);
	return (1.0 - smoothstep(-0.003, 0.003, edge - width * taper * 0.5)) * smoothstep(0.0, 0.006, width);
}
"""

# Additive ribbons alone can only reveal the background. A mix pass puts
# opaque blue-black pigment in the gap even against a bright stone floor.
const INK_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 pigment : source_color;
uniform float fade = 1.0;
""" + BLOT_MASK + """
void fragment() {
	float rim = abs(UV.y * 2.0 - 1.0);
	float gloss = 1.0 - smoothstep(0.0, 0.18, abs(UV.y - 0.21));
	ALBEDO = pigment.rgb * (1.0 + gloss * 3.0);
	ALPHA = stain(UV) * (1.0 - smoothstep(0.7, 1.0, rim)) * fade;
}
"""

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float energy = 3.0;
uniform float fade = 1.0;
uniform float soft = 1.0;
uniform float hot = 0.0;
uniform float sat = 1.0;
""" + BLOT_MASK + """
varying vec3 part_col;
void vertex() {
	part_col = COLOR.rgb;
}
void fragment() {
	float across = 1.0 - abs(UV.y * 2.0 - 1.0);
	float a = pow(clamp(across, 0.0, 1.0), soft);
	// the hue kept through the filmic tonemap, which bleaches a bright colour toward yellow-white: the colour saturated
	// (raised to `sat`), then brought up to `energy` by the square root of its brightest channel (a dark school, earth,
	// glows dimmer than fire, not the same gold)
	vec3 cs = pow(max(part_col, vec3(0.0)), vec3(sat));
	float m = max(max(cs.r, cs.g), max(cs.b, 0.02));
	ALBEDO = cs * tint.rgb * energy / sqrt(m) + vec3(hot) * pow(clamp(across, 0.0, 1.0), 8.0);
	a *= 1.0 - stain(UV);
	ALPHA = clamp(a * tint.a * fade, 0.0, 1.0);
}
"""
## The hold ring at the pen (docs/tech/glyph_reading.md A1): a dim circle that fills clockwise from the top while a flick
## is held; full, it opens into the Beam reticle's two arcs. A dark rim keeps it readable on bright stone.
const RING_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform float k = 0.0;
uniform float w = 0.16;
uniform float gap = 0.0;
uniform float energy = 1.4;
uniform float cut = 0.0;   // 0..1: the ring breaks (break_ring): five shards slide out and fade, the unfilled ones first
uniform vec3 ink : source_color = vec3(1.0);
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float turn = fract(atan(q.x, -q.y) / TAU);
	float shard = (floor(turn * 5.0) + 0.5) / 5.0;
	float broken = step(0.0001, cut);
	q = q * mix(1.0, 1.45, broken) - vec2(sin(shard * TAU), -cos(shard * TAU)) * 0.38 * cut;
	float d = abs(length(q) - (1.0 - 1.6 * w));
	float line = 1.0 - smoothstep(0.35 * w, 0.5 * w, d);
	float rim = 1.0 - smoothstep(0.8 * w, 1.3 * w, d);
	float side = abs(atan(q.y, abs(q.x)));
	float open = step(gap, side);
	float on = step(turn, k);
	ALBEDO = mix(vec3(0.01, 0.015, 0.03), ink * energy * mix(0.35, 1.0, on), line);
	ALPHA = open * max(line * mix(0.55, 1.0, on), rim * 0.55);
	float crack = abs(fract(turn * 5.0) - 0.5);
	ALPHA *= mix(1.0, (1.0 - smoothstep(0.38, 0.42, crack)) * (1.0 - cut * cut), broken);
}
"""
static var _ring_shader: Shader
static var _shader: Shader
static var _ink_shader: Shader


## A trace for `w`'s stroke, locked on `lock`: the plane set about a metre in front of his wand's tip, facing the point.
static func start(w: Wizard, lock: Vector3, stroke: Stroke) -> WandTrace:
	var t := WandTrace.new()
	t.name = "WandTrace"
	w.get_parent().add_child(t)
	t.begin(w, lock, stroke)
	WandConduct.follow(w, t)   # (the wand conducts it: scripts/ordan/wand_conduct.gd)
	return t


func begin(w: Wizard, lock: Vector3, stroke: Stroke) -> void:
	_wizard = w
	_has_source = true
	lock_point = lock
	crosshair = stroke.crosshair
	m_per_px = Tuning.f("trace.size_m_per_screen_h") / stroke.screen_height()
	var borrowed: Weapon = w.held_wand()
	if is_instance_valid(borrowed) and borrowed.has_meta(&"heartwood_twigs"):
		set_meta(&"ord_nib_speed",minf(Tuning.f("combo.regrow.wand_drag"),float(get_meta(&"ord_nib_speed",1.0))))
	_unscaled_m_per_px = m_per_px
	_min_step = Tuning.f("trace.min_step_px") * stroke.screen_height() / 900.0
	var tip := w.tip()
	var n := lock - tip
	if n.length() < 0.5:
		n = Vector3(sin(w.face_yaw), 0.0, cos(w.face_yaw))
	normal = n.normalized()
	var u := Vector3.UP - normal * normal.dot(Vector3.UP)
	up_dir = u.normalized() if u.length() > 0.05 else Vector3(sin(w.face_yaw), 0.0, cos(w.face_yaw))
	var centre := tip + normal * Tuning.f("trace.distance_m") + up_dir * Tuning.f("trace.lift_m")
	_offset = centre - _trunk()
	global_transform = Transform3D(Basis(up_dir.cross(normal), up_dir, normal), centre)
	_face_view()
	color = Color.hex((Tuning.i("trace.color_hex") << 8) | 0xff)
	part_colors = [color]
	part_ends = [Color(0, 0, 0, 0)]
	_build_nodes()
	for k in stroke.size():
		add_point(stroke.points[k])


func _trunk() -> Vector3:
	if is_instance_valid(_wizard) and is_instance_valid(_wizard.f) and is_instance_valid(_wizard.f.torso) and _wizard.f.torso.is_inside_tree():
		return _wizard.f.torso.global_position
	return global_position


## Only the displayed ink changes sides. The actor's conducting basis, input
## and network samples stay independent of which camera a spectator chooses.
func _face_view() -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	# Hide just the rendered ink. A bot observing from another angle
	# must still evaluate its own sightline and distance independently.
	var room := get_parent() as Courtyard
	if room != null and is_instance_valid(core) and ((room.relics != null and room.relics.fog > 0.0) or room.has_node("PartyMagic") or room.has_node("UniquePairs")):
		var show_ink: bool = not eye is MagisterCam or (is_instance_valid(eye.wizard) and eye.wizard.is_inside_tree() \
				and is_instance_valid(_wizard) and _wizard.is_inside_tree() and room.can_read_trace(eye.wizard, _wizard))
		if is_instance_valid(_wizard) and _wizard.has_meta(&"dark_wand"):
			show_ink = false
		core.visible = show_ink
		halo.visible = show_ink
		sparks.visible = show_ink
	var side := (eye.global_position - global_position).dot(normal)
	var x := 1.0 if side > 0.0 else -1.0
	if x != _view_x:
		_view_x = x
		_line_dirty = true


func right_dir() -> Vector3:
	return global_transform.basis.x * _view_x


## Where the pen's screen point `p` lies on the glyph, in the world.
func world_of(p: Vector2) -> Vector3:
	return global_transform * local_of(p)


func local_of(p: Vector2) -> Vector3:
	var q := p - crosshair - centre_px
	return Vector3(_view_x * q.x, -q.y, 0.0) * m_per_px


## The middle of the glyph's box so far, from the crosshair (px).
func box_centre() -> Vector2:
	if pts.is_empty():
		return Vector2.ZERO
	var lo := pts[0]
	var hi := pts[0]
	for p in pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	return (lo + hi) * 0.5 - crosshair


## A pen sample: the line grows to it (samples nearer than trace.min_step_px to the last add nothing).
func add_point(p: Vector2) -> void:
	if released:
		return
	if pts.size() > 0 and pts[pts.size() - 1].distance_to(p) < _min_step:
		return
	pts.append(p)
	_fit_sample(p)
	# A polling mouse can deliver dozens of motions in one frame. Keep all
	# points available to the reader now, but upload only the final ribbons.
	_line_dirty = true


## The pen and the world trace both shrink uniformly for a large drawing.
## The controller, ribbon widths and sparks use this same world transform.
func _fit_sample(p: Vector2) -> void:
	m_per_px = minf(m_per_px, _unscaled_m_per_px * RuneCrosshair.fit_pen(p - crosshair, crosshair))


## Replicas get whole, downsampled paths. An earlier extreme may have been
## skipped in a later packet, so the scale can only shrink until release.
func replace_samples(samples: PackedVector2Array) -> void:
	pts = samples
	for p in samples:
		_fit_sample(p)
	_line_dirty = true


## The glyph's colour once its school is known (the recognizer's hook; white-gold until then): the whole trace, every part.
func set_trace_color(c: Color) -> void:
	color = c
	for i in part_colors.size():
		part_colors[i] = c
		part_ends[i] = Color(0, 0, 0, 0)
	_line_dirty = true
	_apply()


## A comma: what is drawn from now on is the next part (the next glyph, or the ending after a charge), white-gold until
## its own school is read. Returns the new part's index.
func mark_part() -> int:
	if pts.size() <= part_starts[part_starts.size() - 1]:
		return part_starts.size() - 1   # (nothing drawn since the last mark: the same part)
	part_starts.append(pts.size())
	part_colors.append(Color.hex((Tuning.i("trace.color_hex") << 8) | 0xff))
	part_ends.append(Color(0, 0, 0, 0))
	return part_starts.size() - 1


func part_count() -> int:
	return part_starts.size()


## Part `i`'s colour (its glyph's school, as read).
func set_part_color(i: int, c: Color) -> void:
	if i < 0 or i >= part_colors.size() or (part_colors[i].is_equal_approx(c) and part_ends[i].a <= 0.0):
		return
	part_colors[i] = c
	part_ends[i] = Color(0, 0, 0, 0)
	if part_colors.size() == 1:
		color = c
	_line_dirty = true


## A mixture ("תערובת: יוצא צירוף של שני הסמלים הקרובים"): part `i` runs from colour `a` at its start into `b` at its end,
## the two schools it was read between.
func set_part_gradient(i: int, a: Color, b: Color) -> void:
	if i < 0 or i >= part_colors.size():
		return
	part_colors[i] = a
	part_ends[i] = Color(b.r, b.g, b.b, 1.0)
	if part_colors.size() == 1:
		color = a
	_line_dirty = true


## The colour the line has at its sample `k` (a gradient part's blend included).
func line_color(k: int) -> Color:
	var i := 0
	for j in part_starts.size():
		if k >= part_starts[j]:
			i = j
	if part_ends[i].a <= 0.0:
		return part_colors[i]
	var k0: int = part_starts[i]
	var k1: int = (part_starts[i + 1] if i + 1 < part_starts.size() else pts.size()) - 1
	var u := clampf(float(k - k0) / maxf(1.0, float(k1 - k0)), 0.0, 1.0)
	return part_colors[i].lerp(Color(part_ends[i].r, part_ends[i].g, part_ends[i].b, 1.0), smoothstep(0.25, 0.75, u))


func part_color(i: int) -> Color:
	return part_colors[clampi(i, 0, part_colors.size() - 1)]


## The colour at pen sample `k` of the line (its part's).
func color_at(k: int) -> Color:
	var i := 0
	for j in part_starts.size():
		if k >= part_starts[j]:
			i = j
	return part_colors[i]


## The comma's blink: the line flares for trace.comma_flash_s.
## A blow to his head blurs the line while it rings (Caster: injury.head_hit_s): 0 = sharp, 1 = fully blurred.
func set_blur(b: float) -> void:
	b = clampf(b, 0.0, 1.0)
	if is_equal_approx(b, blur):
		return
	blur = b
	_line_dirty = true
	_apply()


func flash() -> void:
	flash_k = 1.0
	_apply()


## A held flick on its way to a Beam (Caster): `k` 0..1 fills the ring at the pen, 1 is the moment the release becomes a
## Beam (the line blinks as at a comma and the ring opens into the Beam's reticle); below 0 there is no ring. The ring is
## in the world like the line, so the foe sees the same commitment.
func hold_ring(k: float) -> void:
	if released:
		k = -1.0
	var was := hold_k
	hold_k = k
	if k < 0.0:
		if ring != null:
			ring.visible = false
		return
	if ring == null:
		if _ring_shader == null:
			_ring_shader = Shader.new()
			_ring_shader.code = RING_SHADER
		ring = MeshInstance3D.new()
		ring.name = "HoldRing"
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE * 2.0 * Tuning.f("trace.hold_ring_r_m")
		ring.mesh = qm
		var mat := ShaderMaterial.new()
		mat.shader = _ring_shader
		mat.render_priority = 2
		mat.set_shader_parameter("w", Tuning.f("trace.hold_ring_w_frac"))
		mat.set_shader_parameter("energy", Tuning.f("trace.energy"))
		ring.material_override = mat
		add_child(ring)
	var m := ring.material_override as ShaderMaterial
	var full := k >= 1.0
	m.set_shader_parameter("k", clampf(k, 0.0, 1.0))
	m.set_shader_parameter("ink", line_color(pts.size() - 1).lerp(Color.WHITE, 0.5 if full else 0.15))
	m.set_shader_parameter("gap", deg_to_rad(float((Tuning.value("hud.reticle_px") as Dictionary)["beam_gap_deg"])) * 0.5 if full else 0.0)
	_place_ring()
	if full and was >= 0.0 and was < 1.0:
		flash()


## The hold was cut short at `k` (CasterInput.cut_hold): the ring stays where it was for trace.hold_cut_s, split into
## shards that slide apart, lit as far as it had filled. It leaves the line, which may already be on its way to the wand.
func break_ring(k: float) -> void:
	if ring == null or not is_inside_tree():
		return
	var shards := ring
	ring = null
	var at := shards.global_transform
	remove_child(shards)
	get_parent().add_child(shards)
	# (the broken quad is larger, so the shards have room to leave: the shader draws the ring at its old size)
	shards.global_transform = at.scaled_local(Vector3(1.45, 1.45, 1.0))
	shards.name = "HoldRingBroken"
	shards.visible = not is_instance_valid(_wizard) or not _wizard.has_meta(&"dark_wand")
	var m := shards.material_override as ShaderMaterial
	m.set_shader_parameter("k", k)
	m.set_shader_parameter("cut", 0.001)
	var tw := shards.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("cut", v), 0.001, 1.0, Tuning.f("trace.hold_cut_s"))
	tw.tween_callback(shards.queue_free)


func _place_ring() -> void:
	if ring == null or hold_k < 0.0 or pts.is_empty():
		return
	ring.visible = core.visible
	ring.position = local_of(pts[pts.size() - 1])
	ring.scale = Vector3(_view_x, 1.0, 1.0)


## A cancelled stroke turns to ash ("ביטול": "העקבה הופכת אפורה ונעלמת"): the line and its last sparks dull grey `c` at
## `energy` of a live line's brightness (additive light, so grey is a dim, uncoloured line), then it fades as released.
func ash(c: Color, energy: float) -> void:
	dim = energy
	if sparks != null:
		var g := Gradient.new()
		g.set_color(0, Color(c.r, c.g, c.b, 0.7))
		g.set_color(1, Color(c.r, c.g, c.b, 0.0))
		sparks.color_ramp = g
		var sm: StandardMaterial3D = null
		if sparks.mesh is QuadMesh:
			sm = (sparks.mesh as QuadMesh).material as StandardMaterial3D
		if sm != null:
			sm.albedo_color = Color(energy, energy, energy, 1.0)
	set_trace_color(c)


## The button came up: the line stops growing and fades out in trace.fade_s.
func release() -> void:
	released = true
	hold_ring(-1.0)
	if sparks != null:
		sparks.emitting = false


## Draw-then-aim (DESIGN "צייר, ואז כוון": "הסמל מתכווץ אל הקצה והופך לכדור זוהר בצבע האסכולה"): the released glyph,
## in its final colours, is drawn into `w`'s wand tip over trace.shrink_s (it eases in, accelerating into the tip),
## shrinking to nothing as it arrives; the orb there is the VFX's (ChargeView). It is freed when it is in.
func shrink_into(w: Wizard) -> void:
	_wizard = w
	released = true
	hold_ring(-1.0)
	shrink = 0.0
	_shrink_from = global_transform
	if sparks != null:
		sparks.emitting = false


func _shrink_step(dt: float) -> void:
	shrink = minf(1.0, shrink + dt / maxf(0.01, Tuning.f("trace.shrink_s")))
	var k := shrink * shrink   # (eases in: it accelerates into the tip)
	var tip := _wizard.tip() if _wizard != null and is_instance_valid(_wizard) else _shrink_from.origin
	var b := _shrink_from.basis.orthonormalized().scaled(Vector3.ONE * maxf(1.0 - k, 0.001))
	global_transform = Transform3D(b, _shrink_from.origin.lerp(tip, k))
	if shrink >= 1.0:
		fade = 0.0
		queue_free()


func _process(dt: float) -> void:
	# A trace belongs to the courtyard, so it can outlive its caster during
	# a respawn. Never show the retired wizard's ink to a spectator.
	if _has_source and (not is_instance_valid(_wizard) or not _wizard.is_inside_tree() or _wizard.is_queued_for_deletion()):
		hide()
		queue_free()
		return
	_face_view()
	# Finish the final batch even when the button came up in the same
	# frame. A released or shrinking line no longer recentres.
	if released and _line_dirty:
		_rebuild()
	if shrink >= 0.0:
		_shrink_step(dt)
		return
	if flash_k > 0.0:
		flash_k = maxf(0.0, flash_k - dt / maxf(0.01, Tuning.f("trace.comma_flash_s")))
		_apply()
	if not released:
		# Drawn while he walks: the glyph walks with him (smoothly; the wand's own shake is not in it), facing the point.
		var want := _trunk() + _offset
		if has_meta(&"ord_waited_jolt"):
			var snap: Dictionary = get_meta(&"ord_waited_jolt")
			snap.left = maxf(0.0,float(snap.left)-dt)
			want += right_dir() * float(snap.px) * m_per_px * smoothstep(0.0,float(snap.span),float(snap.left))
			if snap.left <= 0.0:
				remove_meta(&"ord_waited_jolt")
		var k := clampf(dt * Tuning.f("trace.follow_rate"), 0.0, 1.0)
		var at := global_position.lerp(want, k)
		global_position = at
		# Kept centred in front of the wand as it grows (the stroke starts at the crosshair, wherever the glyph goes).
		var cw := box_centre()
		if centre_px.distance_to(cw) > 0.01:
			centre_px = centre_px.lerp(cw, clampf(dt * Tuning.f("trace.centre_rate"), 0.0, 1.0))
			_line_dirty = true
		if _line_dirty:
			_rebuild()
		_place_ring()
		return
	fade -= dt / maxf(0.01, Tuning.f("trace.fade_s"))
	if fade <= 0.0:
		fade = 0.0
		queue_free()
		return
	_apply()


func _build_nodes() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	_core_mat = ShaderMaterial.new()
	_core_mat.shader = _shader
	_halo_mat = ShaderMaterial.new()
	_halo_mat.shader = _shader
	core = MeshInstance3D.new()
	core.name = "Core"
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.material_override = _core_mat
	add_child(core)
	halo = MeshInstance3D.new()
	halo.name = "Halo"
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.material_override = _halo_mat
	add_child(halo)
	sparks = CPUParticles3D.new()
	sparks.name = "Sparks"
	sparks.amount = Tuning.i("trace.sparks")
	sparks.lifetime = 0.35
	sparks.local_coords = false
	sparks.emitting = true
	sparks.direction = Vector3(0, 0, 1)
	sparks.spread = 70.0
	sparks.initial_velocity_min = 0.25
	sparks.initial_velocity_max = 0.9
	sparks.gravity = Vector3(0, -1.6, 0)
	sparks.scale_amount_min = 0.5
	sparks.scale_amount_max = 1.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.018, 0.018)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.vertex_color_use_as_albedo = true
	sm.albedo_color = Color(1.6, 1.3, 0.8, 1.0)
	qm.material = sm
	sparks.mesh = qm
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.95, 0.8, 1.0))
	grad.set_color(1, Color(1.0, 0.6, 0.2, 0.0))
	sparks.color_ramp = grad
	add_child(sparks)
	_apply()


## Ink interrupts the light along the ribbon's arc length. The original pen
## samples stay intact for the recognizer, which applies the accuracy penalty.
func set_ink_blot(blot: Vector3, pigment: Color) -> void:
	if _core_mat == null:
		return
	_core_mat.set_shader_parameter("ink_blot", blot)
	_halo_mat.set_shader_parameter("ink_blot", blot)
	if blot.x <= 0.0:
		_core_mat.next_pass = null
		return
	if _ink_mat == null:
		if _ink_shader == null:
			_ink_shader = Shader.new()
			_ink_shader.code = INK_SHADER
		_ink_mat = ShaderMaterial.new()
		_ink_mat.shader = _ink_shader
		_ink_mat.render_priority = 1
		_ink_mat.set_shader_parameter("pigment", pigment)
	if _core_mat.next_pass == null:
		_core_mat.next_pass = _ink_mat
	_ink_mat.set_shader_parameter("ink_blot", blot)


func _apply() -> void:
	if _core_mat == null:
		return
	var e := Tuning.f("trace.energy") * (1.0 + Tuning.f("trace.comma_flash_gain") * flash_k) * dim
	_core_mat.set_shader_parameter("tint", Color(1.0, 1.0, 1.0, 1.0))
	_core_mat.set_shader_parameter("energy", e)
	_core_mat.set_shader_parameter("fade", fade)
	if _ink_mat != null:
		_ink_mat.set_shader_parameter("fade", fade)
	_core_mat.set_shader_parameter("soft", 0.6 + Tuning.f("trace.head_hit_blur_soft") * blur)
	_core_mat.set_shader_parameter("sat", Tuning.f("trace.saturation"))
	_halo_mat.set_shader_parameter("sat", Tuning.f("trace.saturation"))
	# (a cancelled line is ash: no white-hot centre, only its dull grey, "העקבה הופכת אפורה")
	var hot_k := 1.0 if dim >= 1.0 else 0.0
	_core_mat.set_shader_parameter("hot", Tuning.f("trace.hot_core") * (1.0 + Tuning.f("trace.comma_flash_gain") * flash_k) * (1.0 - Tuning.f("trace.head_hit_blur_hot") * blur) * hot_k)
	_halo_mat.set_shader_parameter("tint", Color(1.0, 1.0, 1.0, Tuning.f("trace.halo_alpha")))
	_halo_mat.set_shader_parameter("energy", e * 0.9)
	_halo_mat.set_shader_parameter("fade", fade)
	_halo_mat.set_shader_parameter("soft", 1.6)


## The line as a ribbon in the glyph's plane: each sample a pair of vertices across it (mitred at the corners, the mitre
## held to twice the width), UV.y across (the shader's soft edge), each vertex its point's colour (`colors`, or white).
static func ribbon(points: Array, half_w: float, colors: PackedColorArray = PackedColorArray()) -> ArrayMesh:
	var am := ArrayMesh.new()
	var n := points.size()
	if n < 2:
		return am
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var u := 0.0
	for i in n:
		var p: Vector3 = points[i]
		var d_in := (p - (points[i - 1] as Vector3)) if i > 0 else ((points[1] as Vector3) - p)
		var d_out := ((points[i + 1] as Vector3) - p) if i < n - 1 else d_in
		var a := Vector2(d_in.x, d_in.y).normalized()
		var b := Vector2(d_out.x, d_out.y).normalized()
		var na := Vector2(-a.y, a.x)
		var nb := Vector2(-b.y, b.x)
		var m := (na + nb)
		var miter := na if m.length() < 1e-3 else m.normalized()
		var len_k := 1.0 / maxf(0.5, miter.dot(na))
		var off := Vector3(miter.x, miter.y, 0.0) * half_w * len_k
		verts.append(p - off)
		verts.append(p + off)
		if i > 0:
			u += d_in.length()
		uvs.append(Vector2(u, 0.0))
		uvs.append(Vector2(u, 1.0))
		var c := colors[i] if i < colors.size() else Color.WHITE
		cols.append(c)
		cols.append(c)
		if i > 0:
			var k := (i - 1) * 2
			idx.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am


func _rebuild() -> void:
	if core == null:
		return
	_line_dirty = false
	var local: Array = []
	var cols := PackedColorArray()
	for k in pts.size():
		local.append(local_of(pts[k]))
		cols.append(line_color(k))
	var widen := 1.0 + Tuning.f("trace.head_hit_blur_widen") * blur
	core.mesh = ribbon(local, Tuning.f("trace.width_m") * 0.5 * widen, cols)
	halo.mesh = ribbon(local, Tuning.f("trace.halo_width_m") * 0.5 * widen, cols)
	if sparks != null and not local.is_empty():
		sparks.position = local[local.size() - 1]

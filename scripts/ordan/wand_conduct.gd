class_name WandConduct
extends Node3D
## The wand conducts the glyph (docs/DESIGN.md, "היריב עדיין קורא את הקסם", Guy's decision): while a stroke is drawn the wand
## hand moves a little with it, like a conductor's: the wand's tip traces the glyph small (aim.conduct_scale of it, held to
## aim.conduct_max_m), a thin thread of light runs from the tip to the pen's point on the glyph and the tip glows in the
## trace's colour, and the wand keeps pointing roughly at the locked point (aim.conduct_max_off_deg).
##
## The motion goes through the physical arm only: Wizard.wand_mark's hand mark (Fighter.control's "main"/"off" x and y,
## Fighter.hand_target_local) is moved by mark() (solved so the tip, not the hand, goes where it is asked), never a mesh or
## a teleport; so a cracked or broken arm, a blow or a severed forearm act on it as on any other motion of that arm. Two
## things in Fighter shaped it: a mark sent faster than 1.2 of his size a second is a sword's swing (the elbow locked, the
## hand thrown out for 0.35 s), so shape() holds the wand hand's mark under aim.mark_max_speed_mps; and an elbow low and
## across him is put out of his trunk aside (_elbow_clear) with the hand left a span short, so the figure is drawn a little
## up (aim.conduct_lift_m). Nothing of the stroke is read but the trace's own line (WandTrace.pts): the samples, their
## times and the glyph's place are untouched, and a bot's stroke (pen_to, no mouse) moves the wand the same way.
##
## The offset is the pen's point on the glyph from the figure's middle (centre_px), laid in the world by the trace's own
## basis, so the tip draws the glyph the same way round as the foe reads it (the caster, behind, sees it mirrored as he
## sees the glyph). It follows through two soft steps (aim.conduct_tau_s each), a little ahead (aim.conduct_lead_s: the
## arm comes to its mark that much late), no faster than aim.conduct_max_speed_mps, and goes back to nothing between
## strokes.

var wizard: Wizard
var trace: WandTrace               # the trace being conducted (and fading after the release); null when there is none
var off := Vector3.ZERO            # the tip's offset from where the wand points, now (world, smoothed)
var trim := Vector2.ZERO           # added to the wand's mark while he draws: what the wand really lies at, off the line its
                                   # mark asks (its weight, a weak or hurt arm, a left hand's grip), trued out slowly
var hold := 1.0                    # 1; less while the wand strays more than aim.conduct_max_off_deg off the locked point
var off_deg := 0.0                 # the wand's angle off the line to the locked point, last physics step (deg; 0: not drawing)
var _mid := Vector3.ZERO           # the first soft step
var centre_px := Vector2.ZERO      # the middle the tip's figure is drawn round (px from the crosshair): the glyph's box so
                                   # far, eased slowly (aim.conduct_centre_rate) so a glyph keeps its shape and a chain
                                   # drawn across the screen is brought back round the point
var thread_core: MeshInstance3D
var thread_halo: MeshInstance3D
var tip_glow: MeshInstance3D
var _core_mat: ShaderMaterial
var _halo_mat: ShaderMaterial
var _glow_mat: ShaderMaterial

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float energy = 2.5;
uniform float fade = 1.0;
uniform float soft = 1.0;
void fragment() {
	float f = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = tint.rgb * energy;
	ALPHA = clamp(pow(f, soft) * tint.a * fade, 0.0, 1.0);
}
"""
static var _shader: Shader


## The conductor of `w`'s wand (one per wizard, a child of him; Wizard.spawn).
static func attach(w: Wizard) -> WandConduct:
	var c := WandConduct.new()
	c.name = "WandConduct"
	c.wizard = w
	w.add_child(c)
	return c


## A stroke's trace has begun (WandTrace.start): conduct it, from rest.
static func follow(w: Wizard, t: WandTrace) -> void:
	if w == null or w.conduct == null:
		return
	w.conduct.trace = t
	w.conduct.off = Vector3.ZERO
	w.conduct._mid = Vector3.ZERO
	w.conduct.hold = 1.0
	w.conduct.centre_px = Vector2.ZERO
	w.conduct.trim = Vector2.ZERO


func _ready() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	_core_mat = _mat()
	_halo_mat = _mat()
	_glow_mat = _mat()
	thread_core = _tube("ThreadCore", _core_mat)
	thread_halo = _tube("ThreadHalo", _halo_mat)
	tip_glow = MeshInstance3D.new()
	tip_glow.name = "TipGlow"
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 12
	sm.rings = 6
	tip_glow.mesh = sm
	tip_glow.material_override = _glow_mat
	tip_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tip_glow.top_level = true
	tip_glow.visible = false
	add_child(tip_glow)


func _mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader
	return m


func _tube(nm: String, mat: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.5
	cm.height = 1.0
	cm.radial_segments = 8
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	mi.visible = false
	add_child(mi)
	return mi


## The trace being drawn now (null when none is, or it was let go).
func drawing_trace() -> WandTrace:
	if trace == null or not is_instance_valid(trace) or trace.released or trace.pts.is_empty():
		return null
	return trace


## Where the tip is asked to be taken from where the wand points (world): the pen's point on the glyph from its middle,
## aim.conduct_scale of it, at most aim.conduct_max_m across and up.
func wanted() -> Vector3:
	var tr := drawing_trace()
	if tr == null or wizard == null or wizard.aim_point == null:
		return Vector3.ZERO
	var q := tr.pts[tr.pts.size() - 1] - tr.crosshair - centre_px
	var v := Vector2(q.x, -q.y) * tr.m_per_px * Tuning.f("aim.conduct_scale")
	var lim := Tuning.f("aim.conduct_max_m")
	# (Drawn a little up off the point: an arm kept off his trunk - see aim.conduct_lift_m.)
	return tr.global_transform.basis.orthonormalized() * Vector3(clampf(v.x, -lim, lim), clampf(v.y, -lim, lim) + Tuning.f("aim.conduct_lift_m"), 0.0)


## The wand hand's mark `m0` (Wizard.wand_mark: the wand on the locked point) moved so the wand's tip goes `off` from
## where it would be: the tip's place for a mark is the hand's (Fighter.hand_target_local) and the wand's length along the
## line the mark points a held blade (Fighter's aim_dir), and that is solved for the mark (a few Newton steps on the two
## numbers). The hand and the wand both move: a little of the wrist's turn, most of it the forearm's.
func mark(m0: Dictionary, side: String) -> Dictionary:
	var want := tip_offset()
	var wpn := wizard.held_wand() if wizard != null else null
	if wpn == null:
		return m0
	if want.length_squared() < 1e-10:
		var out0 := m0.duplicate()
		out0.x = clampf(float(m0.x) + trim.x, -1.2, 1.2)
		out0.y = clampf(float(m0.y) + trim.y, -0.5, 1.2)
		return out0
	var reach := (wpn.tip_world() - wizard.f.hand_world(side)).length()
	var m := Vector2(float(m0.x), float(m0.y)) + trim
	var goal := tip_at(m, side, reach) + Vector2(want.x, want.y)
	var eps := 0.01
	for i in 4:
		var now := tip_at(m, side, reach)
		var e := goal - now
		if e.length() < 1e-4:
			break
		var jx := (tip_at(m + Vector2(eps, 0.0), side, reach) - now) / eps
		var jy := (tip_at(m + Vector2(0.0, eps), side, reach) - now) / eps
		var det := jx.x * jy.y - jy.x * jx.y
		if absf(det) < 1e-6:
			break
		var dm := Vector2((e.x * jy.y - jy.x * e.y) / det, (jx.x * e.y - e.x * jx.y) / det)
		m = Vector2(clampf(m.x + dm.limit_length(0.4).x, -1.2, 1.2), clampf(m.y + dm.limit_length(0.4).y, -0.5, 1.2))
	var out := m0.duplicate()
	out.x = m.x
	out.y = m.y
	return out


## What his arms are told this step (Wizard.drive_input), the wand hand's mark moved no faster than aim.mark_max_speed_mps
## (its place, Fighter.hand_target_local, in his own frame): Fighter takes a mark sent faster than 1.2 of his size a second
## for a sword's swing, locks the elbow and throws the hand out to the end of a straight arm for 0.35 s (arm_drive.cpp
## swing_hold) - a wand arm flung out at the lock and held out after the release, and the conducting's small figure turned
## into a straight-armed sweep. Kept under it: the arm rises to the point, conducts and settles back as an arm, not a blade.
var _mark_was: Variant = null      # the wand hand's mark sent the step before ([x, y]), and its key
var _mark_key := ""
func shape(inp: Dictionary, dt: float) -> Dictionary:
	if wizard == null or wizard.f == null:
		return inp
	var side := wizard.wand_side()
	var key := "main" if side == wizard.f.two_side else "off"
	var want: Variant = inp.get(key)
	if not (want is Dictionary):
		return inp
	var m := Vector2(float((want as Dictionary).get("x", 0.0)), float((want as Dictionary).get("y", 0.0)))
	if _mark_was is Vector2 and _mark_key == key:
		var was: Vector2 = _mark_was
		var h0: Vector3 = wizard.f.hand_target_local(side, {"x": was.x, "y": was.y}, 0.0)
		var h1: Vector3 = wizard.f.hand_target_local(side, {"x": m.x, "y": m.y}, 0.0)
		var room := Tuning.f("aim.mark_max_speed_mps") * wizard.f.S * dt
		var d := h1.distance_to(h0)
		if d > room:
			m = was.lerp(m, room / d)
	_mark_was = m
	_mark_key = key
	if is_equal_approx(m.x, float((want as Dictionary).get("x", 0.0))) and is_equal_approx(m.y, float((want as Dictionary).get("y", 0.0))):
		return inp
	var out := inp.duplicate()
	var mk := (want as Dictionary).duplicate()
	mk.x = m.x
	mk.y = m.y
	out[key] = mk
	return out


## The tip's offset asked now, in his own frame (held back while the wand strays off the locked point).
func tip_offset() -> Vector3:
	if wizard == null or wizard.f == null or wizard.aim_point == null:
		return Vector3.ZERO
	return Quaternion(Vector3.UP, wizard.f.yaw).inverse() * (off * hold)


## Where the wand's tip is for mark `m` (his own frame, across and up): the hand's place and the line the blade is laid on.
func tip_at(m: Vector2, side: String, reach: float) -> Vector2:
	var hand: Vector3 = wizard.f.hand_target_local(side, {"x": m.x, "y": m.y}, 0.0)
	var d := aim_dir(m)
	return Vector2(hand.x + d.x * reach, hand.y + d.y * reach)


## The mark that lays a held blade along `d` (his own frame): aim_dir inverted, held to the range a calm arm takes (not a
## low stoop, not over the head).
static func mark_of(d: Vector3) -> Vector2:
	d.z = maxf(d.z, 0.15)
	d = d.normalized()
	var r := minf(1.0, acos(clampf(d.z, -1.0, 1.0)) / (PI * 0.5))
	var az := Vector2(-d.x, d.y)
	if az.length() < 1e-6:
		return Vector2.ZERO
	az = az.normalized()
	return Vector2(clampf(2.0 * r * az.x, -1.2, 1.2), clampf(1.6 * r * az.y, -0.5, 1.2))


## Fighter's aim_dir (the C++ core's ad_weapon_aim): the way a held blade is laid for mark `m`, in his own frame.
static func aim_dir(m: Vector2) -> Vector3:
	var r := Vector2(m.x / 2.0, m.y / 1.6).length()
	if r < 1e-5:
		return Vector3(0.0, 0.0, 1.0)
	var th := minf(r, 1.0) * PI * 0.5
	var az := m.normalized()
	return Vector3(-az.x * sin(th), az.y * sin(th), cos(th))


func _physics_process(dt: float) -> void:
	var tr := drawing_trace()
	if tr != null:
		centre_px = centre_px.lerp(tr.box_centre(), clampf(dt * Tuning.f("aim.conduct_centre_rate"), 0.0, 1.0))
	var want := wanted()
	var k := 1.0 - exp(-dt / maxf(1e-4, Tuning.f("aim.conduct_tau_s")))
	var was := _mid
	_mid = _mid.lerp(want, k)
	# Asked a little ahead along the way the pen is going (aim.conduct_lead_s): the arm comes to its mark that much late.
	var ahead := (_mid + (_mid - was) / maxf(dt, 1e-4) * Tuning.f("aim.conduct_lead_s")).limit_length(Tuning.f("aim.conduct_max_m") * sqrt(2.0))
	var step := (ahead - off) * k
	off += step.limit_length(Tuning.f("aim.conduct_max_speed_mps") * dt)
	# The wand keeps pointing roughly at the locked point: strayed past the bound, the conducting is held back (it comes
	# back slowly once the wand is on the point again).
	off_deg = 0.0
	var wpn := wizard.held_wand() if wizard != null else null
	if wpn != null and wizard.aim_point is Vector3:
		var tip := wpn.tip_world()
		var foot := wpn.global_transform * Vector3.ZERO
		off_deg = rad_to_deg((tip - foot).normalized().angle_to(((wizard.aim_point as Vector3) - tip).normalized()))
		# The wand trued onto the line its mark asks: the mark sent last step against the mark the wand really lies at.
		if _mark_was is Vector2:
			var lies := mark_of(Quaternion(Vector3.UP, wizard.f.yaw).inverse() * (tip - foot))
			var lim := Tuning.f("aim.trim_max")
			# Learnt only while the tip is (nearly) on its line: the figure's own lag is not the wand's lie, and trued
			# into it the trim runs after the arm and throws the figure out (a left hand drawing across his body).
			var still := clampf(1.0 - off.length() / Tuning.f("aim.trim_still_m"), 0.0, 1.0)
			trim += ((_mark_was as Vector2) - trim - lies) * Tuning.f("aim.trim_rate") * still * dt
			trim = Vector2(clampf(trim.x, -lim, lim), clampf(trim.y, -lim, lim))
		if off_deg > Tuning.f("aim.conduct_max_off_deg"):
			hold = maxf(0.0, hold - dt / 0.15)
		else:
			hold = minf(1.0, hold + dt / 0.6)
	else:
		hold = 1.0
		trim = trim.lerp(Vector2.ZERO, clampf(dt * Tuning.f("aim.trim_rate"), 0.0, 1.0))


func _process(_dt: float) -> void:
	_show()


## The thread from the tip to the pen's point on the glyph and the tip's glow: in the trace's colour, fading with it.
func _show() -> void:
	var live := trace != null and is_instance_valid(trace) and trace.is_inside_tree() and not trace.pts.is_empty() \
		and wizard != null and wizard.f != null and wizard.f.alive and wizard.held_wand() != null
	thread_core.visible = live
	thread_halo.visible = live
	tip_glow.visible = live
	if not live:
		if trace != null and not is_instance_valid(trace):
			trace = null
		return
	var c := thread_color()
	var a := wizard.tip()
	var b := trace.world_of(trace.pts[trace.pts.size() - 1])
	var fade := trace.fade
	_tint(_core_mat, c, 1.0, Tuning.f("trace.thread_energy"), fade, 0.8)
	_tint(_halo_mat, c, Tuning.f("trace.halo_alpha"), Tuning.f("trace.thread_energy") * 0.7, fade, 1.6)
	_tint(_glow_mat, c, 0.9, Tuning.f("trace.thread_energy"), fade, 1.4)
	_lay(thread_core, a, b, Tuning.f("trace.thread_width_m"))
	_lay(thread_halo, a, b, Tuning.f("trace.thread_halo_m"))
	var r := Tuning.f("trace.tip_glow_m")
	tip_glow.global_transform = Transform3D(Basis.from_scale(Vector3(r, r, r)), a)


## The trace's colour at its pen end (the line's own, a part's when it is cut in parts; grey once cancelled).
func thread_color() -> Color:
	if trace.has_method("color_at"):
		return trace.call("color_at", trace.pts.size() - 1)
	return trace.color


static func _tint(m: ShaderMaterial, c: Color, alpha: float, energy: float, fade: float, soft: float) -> void:
	m.set_shader_parameter("tint", Color(c.r, c.g, c.b, alpha))
	m.set_shader_parameter("energy", energy)
	m.set_shader_parameter("fade", fade)
	m.set_shader_parameter("soft", soft)


## A unit tube laid from `a` to `b`, `w` across.
static func _lay(mi: MeshInstance3D, a: Vector3, b: Vector3, w: float) -> void:
	var d := b - a
	var ln := d.length()
	if ln < 1e-4:
		mi.visible = false
		return
	var y := d / ln
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	mi.global_transform = Transform3D(Basis(x * w, y * ln, z * w), (a + b) * 0.5)

class_name ChargeView
extends Node3D
## What a charged spell shows while it waits at the wand's tip (docs/DESIGN.md "צייר, ואז כוון" 3-4; docs/style/hud_hub.md
## A4; docs/tech/duel_core.md 4.2 and package A item 4-5). One per charge (Caster._charge), freed when it leaves.
##   The ORB: SpellPresenter holds one draw-only charge until this view closes.
##     Headless (tests) there is no orb. The mana glow stays the tip's steady halo (Wizard.set_mana_glow); the orb is drawn
##     over it, so the foe reads both. In the last hud.fuse_flash_s the hum rises (sound cue "charge_hum_rise", request R6).
##   The RETICLE (the caster's camera only): RuneCrosshair morphs to the form's reticle with the fuse ring burning down in
##     the school's colour, shaken by a broken wand arm (Caster.reticle_shake).
##   The WORLD GHOST (the caster's own layer, MagisterCam.caster_layer: the foe never sees it), cream ink at hud.ghost_alpha:
##     a Wall's footprint on the floor under the crosshair, across the view, with faint upright edges, turning with the
##     view; when this wall is one too many (duel.max_walls, Caster.walls_standing) the wall that will fall is crossed out
##     ("חומה שלישית מפילה את הראשונה"). A Rune's glyph and broken trigger edge where the seal will be
##     carved: moved back from a ledge as RuneTrap.clear_of_ledge moves it (rune.ledge_clear_m), with a dotted line from the
##     crosshair's point; the oldest of his waiting runes that will go out (rune.max_waiting) is crossed out. A summon's
##     ground ring with its upright tick. An arcing Bolt's dotted trajectory and landing ring. Straight Bolts and Beams have
##     no ghost (the beam shows itself).

const Vision := preload("res://scripts/ordan/vision.gd")
const SchoolCharge := preload("res://scripts/duel/school_charge.gd")

var caster: Caster
var ch: ChargedSpell
var orb: SpellFx = null              ## the VFX effect playing the orb (null headless or with no VFX)
var _school_charge: SchoolCharge
var hummed := false                 ## the hum's rise was cued (the last hud.fuse_flash_s)
var ghost: MeshInstance3D
var ghost_kind := ""                ## what the ghost drew last frame: "" | wall | rune | summon | arc (tests)
var ghost_info := {}                ## and where: {at, carve_at, falls: [walls' points], goes_out: rune point} (tests)
var _profile := "standard"
var _im: ImmediateMesh
static var _mat: StandardMaterial3D
var _rune_cache := {}               ## {from: Vector3, at: Vector3}: the carve point last worked out (ledge probes are rays)


static func open(c: Caster, charge_: ChargedSpell) -> ChargeView:
	var v := ChargeView.new()
	v.name = "ChargeView_" + c.wizard.name
	v.caster = c
	v.ch = charge_
	var holder := c.wizard.get_parent()
	holder.add_child(v)
	v._ghost_nodes()
	v._open_orb(holder)
	v._update(0.0)
	return v


## The charge left, fizzled or was dropped: the orb goes (the executor plays the spell from the tip), the reticle goes back
## to the crosshair, the ghost is gone.
func close(fired := false) -> void:
	if _school_charge != null:
		_school_charge.hide()
	if fired:
		SpellPresenter.fire_orb(orb)
	else:
		SpellPresenter.drop(orb)
	orb = null
	var ov := _overlay()
	if ov != null:
		ov.form = ""
		ov.held_spec = null
		ov.fuse = -1.0
		ov.fuse_left_s = -1.0
		ov.shake = Vector2.ZERO
	queue_free()


func _overlay() -> RuneCrosshair:
	if caster == null or caster.input == null or caster.input.cam == null or not is_instance_valid(caster.input.cam):
		return null
	return caster.input.cam.overlay


func _open_orb(holder: Node) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var player := caster.input != null and is_instance_valid(caster.input.cam) and caster.input.cam.current
	var m := DuelMatch.current
	if is_instance_valid(m) and m.court == holder and (m.opts.has("full_magic") \
			or (player and m.opts.get("school_lab", false) and m.casters[0] == caster)) and load("res://scripts/duel/school_bolt.gd").takes(ch.ev.spec):
		_school_charge = SchoolCharge.new()
		add_child(_school_charge)
		_school_charge.configure(ch.ev.spec)
		return
	orb = SpellPresenter.orb(SpellPresenter.director(holder), ch.ev.spec, caster.wizard.tip,
		{"mana_frac": caster.pool.mana / maxf(Tuning.f("mana.max"), 1e-6),
		"view": "caster" if player else "", "threat": not player})


func _process(dt: float) -> void:
	_update(dt)


func _update(_dt: float) -> void:
	if caster == null or not is_instance_valid(caster) or ch == null or caster.charge != ch:
		return
	var now := caster.clock
	var frac := ch.frac_left(now)
	var left_s := ch.left_s(now)
	if is_instance_valid(orb):
		orb.orb_left_s = left_s
		orb.orb_fraction_left = frac
	var ov := _overlay()
	if ov != null:
		ov.form = RuneCrosshair.reticle_of(ch.form)
		ov.held_spec = ch.ev.spec
		ov.fuse = frac
		ov.fuse_left_s = left_s
		ov.fuse_color = Caster.school_color(ch.school)
		ov.shake = caster.reticle_shake()
	if not hummed and left_s <= Tuning.f("hud.fuse_flash_s"):
		hummed = true
		var d := VfxDirector.current
		if d != null and is_instance_valid(d) and d.cues != null:
			d.cues.schedule("charge_hum_rise", d.frame, caster.wizard.tip(), int(ch.t0 * 1000.0))
	_draw_ghost()


# ------------------------------------------------------------------------------------------------ the world ghost

func _ghost_nodes() -> void:
	_im = ImmediateMesh.new()
	ghost = MeshInstance3D.new()
	ghost.name = "Ghost"
	ghost.mesh = _im
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.layers = MagisterCam.caster_layer(caster.wizard.slot)
	ghost.top_level = true
	ghost.material_override = ghost_material()
	add_child(ghost)


static func ghost_material() -> StandardMaterial3D:
	# Only the vertices vary between previews. Retain the shared shader
	# even when nobody is aiming, so release never rebuilds it.
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.vertex_color_use_as_albedo = true
		_mat.no_depth_test = false
	return _mat


## The ghost's ink: cream at hud.ghost_alpha.
static func ink() -> Color:
	var c := Color.hex((Tuning.i("hud.ghost_hex") << 8) | 0xff)
	c.a = Tuning.f("hud.ghost_alpha")
	return c


## The floor under `p` (a ray down against the world), or `p` dropped to the courtyard's floor height when none.
func floor_under(p: Vector3) -> Vector3:
	if not is_inside_tree():
		return Vector3(p.x, 0.0, p.z)
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * Tuning.f("rune.ledge_probe_up_m"), p + Vector3.DOWN * Tuning.f("aim.max_range_m"), VoxelPart.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3(p.x, 0.0, p.z)


func _draw_ghost() -> void:
	_im.clear_surfaces()
	ghost_kind = ""
	ghost_info = {}
	var spec := ch.ev.spec
	var hit := caster.aim_at()
	if _school_charge != null:
		# (a foe's seal turns to whoever watches this screen)
		var watching := caster.input.cam as Camera3D
		if not watching.current and get_viewport().get_camera_3d() != null:
			watching = get_viewport().get_camera_3d()
		_school_charge.follow(caster.wizard.tip(), hit.point, watching.global_basis,
			caster.clock - ch.t0, ch.left_s(caster.clock))
		# Lab bolts launch along the reticle and do not use the native arc.
		return
	if is_instance_valid(orb):
		# Seat the orb beyond the tip in the current aiming direction.
		# The temporary bolt's placeholder target is fixed in world space.
		var dir := caster.wizard.tip().direction_to(hit.point)
		if not dir.is_zero_approx():
			orb.aim = dir
	var at := floor_under(hit.point as Vector3)
	var cam := caster.input.cam if caster.input != null else null
	var fwd := cam.flat_forward() if cam != null and is_instance_valid(cam) else Vector3(sin(caster.wizard.face_yaw), 0.0, cos(caster.wizard.face_yaw))
	_profile = Vision.mode()
	var col := ink()
	var w := Tuning.f("hud.ghost_line_m")
	if _profile!="standard":
		col = Color(Color.WHITE,0.94)
		w *= 1.37
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var drew := false
	match ch.form:
		"wall":
			ghost_kind = "wall"
			ghost_info = {"at": at, "falls": []}
			_wall_outline(at, fwd, spec.radius_m, col, w, true)
			var standing := caster.walls_standing()
			var over := standing.size() + maxi(1, spec.copies) - Tuning.i("duel.max_walls")
			for i in clampi(over, 0, standing.size()):
				var wl: Dictionary = standing[i]
				var wat := floor_under(wl.at as Vector3)
				(ghost_info.falls as Array).append(wat)
				_wall_outline(wat, wl.dir as Vector3, float(wl.radius), col, w, false)
				_cross(wat, float(wl.radius) * Tuning.f("hud.ghost_cross_k"), col, w)
			drew = true
		"rune":
			ghost_kind = "rune"
			var carve := carve_point(at)
			var R := RuneTrap.radius_of(spec.subject, spec.size_class)
			ghost_info = {"at": at, "carve_at": carve, "radius": R, "goes_out": null}
			_rune_preview(carve, R, fwd, col, w)
			if carve.distance_to(at) > Tuning.f("rune.ledge_step_m") * 0.5:
				_dotted(at, carve, col, w)
			var mine := RuneTrap.waiting.filter(func(o): return is_instance_valid(o) and (o as RuneTrap).caster == caster.wizard.f and (o as RuneTrap).state == "wait")
			if mine.size() >= Tuning.i("rune.max_waiting"):
				var old := mine[0] as RuneTrap
				ghost_info["goes_out"] = old.global_position
				_cross(old.global_position, old.R * Tuning.f("hud.ghost_cross_k"), col, w)
			drew = true
		"raise":
			ghost_kind = "summon"
			ghost_info = {"at": at}
			_ring(at, spec.radius_m, col, w, 0)
			_upright(at, Tuning.f("hud.wall_ghost_edge_m"), fwd.cross(Vector3.UP), col, w)
			drew = true
		_:
			if spec.arc and is_fired_shot(ch.form):
				ghost_kind = "arc"
				var tip := caster.wizard.tip()
				ghost_info = {"at": hit.point, "from": tip}
				_arc(tip, hit.point as Vector3, col, w)
				_ring(floor_under(hit.point as Vector3), spec.radius_m, col, w, 0)
				drew = true
	if drew:
		_im.surface_end()
	else:
		_im.clear_surfaces()


static func is_fired_shot(form_: String) -> bool:
	return form_ in ["bolt", "mark", "tether"]


## Where a rune aimed at `at` will really be carved: back from a ledge by RuneTrap's own rule (clear_of_ledge: the first
## point back along the line to the caster with floor all round within rune.ledge_clear_m). Worked out again only when
## the point moved by rune.ledge_step_m (the probes are rays).
func carve_point(at: Vector3) -> Vector3:
	if _rune_cache.has("from") and (_rune_cache.from as Vector3).distance_to(at) < Tuning.f("rune.ledge_step_m"):
		return _rune_cache.at
	var c := clear_of_ledge(at)
	_rune_cache = {"from": at, "at": c}
	return c


## RuneTrap.floor_at, from here: is there floor within rune.ledge_drop_m below height `y0` at `p`?
func floor_at(p: Vector3, y0: float) -> bool:
	if not is_inside_tree():
		return true
	var top := Vector3(p.x, y0 + Tuning.f("rune.ledge_probe_up_m"), p.z)
	var q := PhysicsRayQueryParameters3D.create(top, Vector3(p.x, y0 - Tuning.f("rune.ledge_drop_m"), p.z), VoxelPart.LAYER_WORLD)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## RuneTrap.near_ledge, from here.
func near_ledge(p: Vector3) -> bool:
	var step := Tuning.f("rune.ledge_step_m")
	var n := Tuning.i("rune.ledge_probe_dirs")
	var rings := int(ceil(Tuning.f("rune.ledge_clear_m") / step))
	for k in range(0, rings + 1):
		var rr := minf(float(k) * step, Tuning.f("rune.ledge_clear_m"))
		for i in (n if k > 0 else 1):
			var a := TAU * float(i) / float(n)
			if not floor_at(p + Vector3(cos(a), 0.0, sin(a)) * rr, p.y):
				return true
	return false


## RuneTrap.clear_of_ledge, from here (the carve's aim is the caster's flat aim; back toward the caster).
func clear_of_ledge(at: Vector3) -> Vector3:
	if not near_ledge(at):
		return at
	var aim := Vector3(caster.wizard.tip().x - at.x, 0.0, caster.wizard.tip().z - at.z)
	var back := aim.normalized() if aim.length() > 0.01 else Vector3.BACK
	var reach := Tuning.f("rune.ledge_clear_m") * Tuning.f("rune.ledge_back_k")
	var f := caster.wizard.f
	if f != null and is_instance_valid(f) and f.torso != null:
		var to_c := Vector3(f.torso.global_position.x - at.x, 0.0, f.torso.global_position.z - at.z)
		if to_c.length() > 0.01:
			back = to_c.normalized()
			reach = to_c.length()
	var step := Tuning.f("rune.ledge_step_m")
	var d := step
	while d <= reach + 0.0001:
		var p := at + back * d
		if floor_at(p, at.y) and not near_ledge(p):
			return p
		d += step
	return at + back * reach


# ------------------------------------------------------------------------------------------------ ghost ink

func _quad(a: Vector3, b: Vector3, side: Vector3, col: Color) -> void:
	if _profile!="standard":
		# Two adjacent dark strokes, never a second translucent surface on
		# the same pixels. Same depth test, collision and private eye layer.
		for edge: float in [-1.0,1.0]:
			var d := side*edge
			_strip([a+d,a+d*1.92,b+d*1.92,b+d], Color(Vision.RIM,0.88))
	_strip([a-side,a+side,b+side,b-side],col)


func _strip(v: Array, col: Color) -> void:
	for idx: int in [0, 1, 2, 0, 2, 3]:
		_im.surface_set_color(col)
		_im.surface_add_vertex(v[idx])


## A flat stroke of ink on the floor from `a` to `b`, `w` wide, lifted off it a little.
func _seg(a: Vector3, b: Vector3, col: Color, w: float) -> void:
	var d := b - a
	if d.length() < 1e-4:
		return
	var lift := Vector3.UP * Tuning.f("hud.ghost_lift_m")
	var side := d.normalized().cross(Vector3.UP)
	if side.length() < 1e-3:
		side = Vector3.RIGHT
	_quad(a + lift, b + lift, side.normalized() * w * 0.5, col)


func _upright(at: Vector3, h: float, across: Vector3, col: Color, w: float) -> void:
	_quad(at, at + Vector3.UP * h, across.normalized() * w * 0.5, col)


## The edge remains at the true trigger radius. The caster sees the same
## glyph, in the same direction, before releasing and after the carve.
func _rune_preview(center: Vector3, radius: float, fwd: Vector3, ink_col: Color, width: float) -> void:
	var side := fwd.cross(Vector3.UP).normalized()
	var shade := Caster.school_color(ch.school).lerp(ink_col, 0.42)
	if _profile!="standard":
		shade = Vision.tone(_profile,false,ink_col)
	shade.a = ink_col.a
	var edge := Color(shade, shade.a * 0.72)
	var n := Tuning.i("hud.rune_ghost_notches")
	for i in n:
		var mid := TAU * float(i) / n
		var axis := fwd.rotated(Vector3.UP, mid)
		var tangent := axis.cross(Vector3.UP)
		var base := center + axis * radius
		_upright(base, radius * (0.14 if i % 2 == 0 else 0.08), tangent, shade, width * 1.4)
		for sign_: float in [-1.0, 1.0]:
			var previous := base
			for step in range(1, 4):
				var angle := sign_ * PI * step / (4.0 * n)
				var next := center + axis.rotated(Vector3.UP, angle) * radius
				_seg(previous, next, edge, width)
				previous = next
			_seg(base, base - axis * radius * 0.13 + tangent * sign_ * radius * 0.065, shade, width)
	var path := _rune_glyph(ch.school)
	for i in range(1, path.size()):
		var a := path[i - 1] * radius
		var b := path[i] * radius
		_seg(center + side * a.x - fwd * a.y, center + side * b.x - fwd * b.y, ink_col, width * 1.9)


var _glyph_points := PackedVector2Array()


func _rune_glyph(id: String) -> PackedVector2Array:
	if not _glyph_points.is_empty():
		return _glyph_points
	var path := GlyphShapes.build(Grammar.school(id).symbol)
	var bounds := Rect2(path[0], Vector2.ZERO)
	for p in path:
		bounds = bounds.expand(p)
	for i in path.size():
		var p := (path[i] - bounds.get_center()) * (0.94 / maxf(bounds.size.x, bounds.size.y))
		if i == 0 or i == path.size() - 1 or p.distance_to(_glyph_points[-1]) > 0.10:
			_glyph_points.append(p)
	return _glyph_points


func _ring(c: Vector3, r: float, col: Color, w: float, notches: int) -> void:
	var n := Tuning.i("hud.ghost_ring_segs")
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		_seg(c + Vector3(cos(a0), 0.0, sin(a0)) * r, c + Vector3(cos(a1), 0.0, sin(a1)) * r, col, w)
	for j in notches:
		var a := TAU * float(j) / float(notches)
		var d := Vector3(cos(a), 0.0, sin(a))
		_seg(c + d * r * (1.0 - Tuning.f("hud.rune_ghost_notch_k")), c + d * r, col, w)


## A wall's footprint across `dir` (the view, flat): `half` either side, hud.wall_ghost_depth_m deep; `edges` its upright
## ends (the wall to be raised; a wall that will fall is drawn flat and crossed).
func _wall_outline(at: Vector3, dir: Vector3, half: float, col: Color, w: float, edges: bool) -> void:
	var f := Vector3(dir.x, 0.0, dir.z)
	f = f.normalized() if f.length() > 1e-3 else Vector3.FORWARD
	var r := f.cross(Vector3.UP).normalized() * half
	var dd := f * Tuning.f("hud.wall_ghost_depth_m") * 0.5
	var c := [at - r - dd, at + r - dd, at + r + dd, at - r + dd]
	for i in 4:
		_seg(c[i], c[(i + 1) % 4], col, w)
	if edges:
		_upright(at - r, Tuning.f("hud.wall_ghost_edge_m"), f, col, w)
		_upright(at + r, Tuning.f("hud.wall_ghost_edge_m"), f, col, w)


func _cross(c: Vector3, r: float, col: Color, w: float) -> void:
	var s := r * 0.7071
	_seg(c + Vector3(-s, 0.0, -s), c + Vector3(s, 0.0, s), col, w)
	_seg(c + Vector3(-s, 0.0, s), c + Vector3(s, 0.0, -s), col, w)


func _dotted(a: Vector3, b: Vector3, col: Color, w: float) -> void:
	var n := Tuning.i("hud.arc_ghost_dots")
	for i in n:
		if i % 2 == 0:
			_seg(a.lerp(b, float(i) / float(n)), a.lerp(b, float(i + 1) / float(n)), col, w)


## An arcing missile's path from `a` to `b`: a parabola rising hud.arc_ghost_rise_k of the distance, dotted.
func _arc(a: Vector3, b: Vector3, col: Color, w: float) -> void:
	var n := Tuning.i("hud.arc_ghost_dots") * 2
	var h := a.distance_to(b) * Tuning.f("hud.arc_ghost_rise_k")
	for i in n:
		if i % 2 != 0:
			continue
		var t0 := float(i) / float(n)
		var t1 := float(i + 1) / float(n)
		var p0 := a.lerp(b, t0) + Vector3.UP * h * 4.0 * t0 * (1.0 - t0)
		var p1 := a.lerp(b, t1) + Vector3.UP * h * 4.0 * t1 * (1.0 - t1)
		var d := p1 - p0
		var side := d.cross(Vector3.UP)
		side = side.normalized() if side.length() > 1e-4 else Vector3.RIGHT
		_quad(p0, p1, side * w * 0.5, col)

extends CanvasLayer
## A party pulse is read from the same round clock on either machine. Only
## presentation here. The referee owns every impulse (party_rules.gd).
## The ink stays by the top edge. The sparks at every active player's feet
## point along the pulse's direction, even when the players swap sides.

const Dance := preload("res://scripts/duel/party_dance.gd")
const TINT := {"dance": Dance.TINT, "rebound": Color("ffd970"), "pull": Color("d6a1ff"), "launch": Color("ffbe54"), "repel": Color("60f3ed"),
	"spark": Color("fff380"), "quake": Color("ff956c"), "crab": Color("ff5264"),
	"whirl": Color("ff92cb"), "leap": Color("ffd983"), "rush": Color("76eaff")}
const IMPACT := {"dance": "cast.perfect", "rebound": "cast.perfect", "pull": "cast.release", "launch": "cast.perfect", "repel": "ward.crack",
	"spark": "cast.perfect", "quake": "ward.crack", "crab": "cast.perfect",
	"whirl": "cast.release", "leap": "cast.perfect", "rush": "cast.perfect"}
const LETTERS := preload("res://scripts/duel/team_insignia.gd").LETTERS

var duel: DuelMatch
var _rules: Script = load("res://scripts/duel/party_rules.gd")
var _mark: Control
var _title: Label
var _hint: Label
var _count: Label
var _directions := []
var _seats: Array[int] = []
var _forecast := {}
var _glints: VoxelShape
var _warned := -1
var _fired := -1
var _id := ""
var _due := 0.0
var _warning: float
var _after: float
var _starts := []
var _centre := Vector3.ZERO
var _holder := -1
var _carrier_foot := -1
var _scale := 1.0


static func attach(m: DuelMatch) -> Node:
	if not m.opts.get("party", false) or m.opts.get("ranked", false) or m.opts.get("dedicated", false):
		return null
	var existing := m.court.get_node_or_null("PartyView")
	if existing != null:
		return existing
	var view := new()
	view.name = "PartyView"
	view.duel = m
	m.court.add_child(view)
	return view


func _ready() -> void:
	layer = 6
	_warning = Tuning.f("party.warning_s")
	_after = Tuning.f("party.after_s")
	_mark = Control.new()
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mark)
	_mark.draw.connect(_draw_mark)
	_title = Label.new()
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_theme_font_override("font", OrdanFonts.name_font(Loc.code()))
	_title.add_theme_color_override("font_color", OrdanHud.ink())
	_title.add_theme_color_override("font_outline_color", OrdanHud.rim(Tuning.f("hud.scrim_a")))
	_title.add_theme_constant_override("outline_size", Tuning.i("hud.outline_px"))
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_mark.add_child(_title)
	_hint = _title.duplicate() as Label
	_count = _title.duplicate() as Label
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mark.add_child(_hint)
	_mark.add_child(_count)
	get_viewport().size_changed.connect(_fit)
	_fit()
	_glints = VoxelShape.new()
	_glints.name = "PartyGlints"
	# Each rendered frame rebuilds the sparks directly from the shared clock.
	_glints.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	duel.court.add_child(_glints)
	_display(false)


func _fit() -> void:
	var screen := _mark.get_viewport_rect().size
	_scale = clampf(minf(screen.y / 900.0, screen.x / 1300.0), 0.65, 2.5)
	_mark.position = Vector2(maxf(37.0 * _scale, screen.x * 0.05), maxf(38.0 * _scale, screen.y * Tuning.f("hud.dial_top_frac")))
	_title.position = Vector2(33, -27) * _scale
	_title.size = Vector2(207, 30) * _scale
	_hint.position = Vector2(33, 0) * _scale
	_hint.size = Vector2(251, 25) * _scale
	_count.position = Vector2(240, -27) * _scale
	_count.size = Vector2(44, 30) * _scale
	_fit_label(_title, 21)
	_fit_label(_hint, 16)
	_count.add_theme_font_size_override("font_size", roundi(20 * _scale))


func _fit_label(label: Label, px: int) -> void:
	var font := label.get_theme_font("font")
	var point := roundi(px * _scale)
	while point > 10 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x > label.size.x:
		point -= 1
	label.add_theme_font_size_override("font_size", point)


func _display(on: bool) -> void:
	_mark.visible = on
	_glints.visible = on


## Ray queries stay on the physics tick, also on spectators. Only
## forecast movement while the new warning is visible. The next live
## pose owns every landing, even if the final warning packet was lost.
func _physics_process(_dt: float) -> void:
	if _id == "rebound" and _due > 0.0 and _mark.visible and duel.court == get_parent():
		_forecast = _rules.rebound_plan(duel, _holder)
	elif _id == "dance" and _due > 0.0 and _mark.visible and duel.court == get_parent():
		_forecast = Dance.plan(duel)


func _process(_dt: float) -> void:
	if duel.court != get_parent() or duel.decided or duel.phase not in ["fight", "final_test"] or duel.court.rules.over:
		_display(false)
		return
	var cue: Dictionary = _rules.current(duel)
	_due = cue.due
	if cue.id == "" or _due > _warning or _due <= -_after:
		_display(false)
		return
	var feet := []
	var track: bool = _due > 0.0 or _fired < cue.index
	var carrier := int(cue.get("holder", -1))
	if track:
		_directions.clear()
		_seats.clear()
		_carrier_foot = -1
	for slot in duel.court.wizards.size():
		if duel.is_out(slot):
			continue
		if _rules.shielded(duel, slot):
			continue
		var w := duel.wizard(slot)
		if not is_instance_valid(w) or not is_instance_valid(w.f) or not is_instance_valid(w.f.torso):
			continue
		var at := w.f.torso.global_position
		var low := INF
		for shin: VoxelPart in RuneTrap.shins_of(w.f):
			low = minf(low, shin.to_global(Vector3.DOWN * shin.half_ext.y).y)
		at.y = (low if is_finite(low) else at.y) + 0.12
		if track:
			if slot == carrier:
				_carrier_foot = feet.size()
			if cue.id in ["rebound", "dance"]:
				_seats.append(slot)
			_directions.append(_rules.facing(duel, slot))
		feet.append(at)
	if feet.size() < 2 or (cue.id in ["spark", "rebound"] and _carrier_foot < 0):
		_display(false)
		return
	_display(true)
	_id = cue.id
	_count.text = "%.1f" % maxf(0, _due) if _due > 0 else ""
	if cue.index > _warned or (track and carrier != _holder):
		var new_event: bool = cue.index > _warned
		_warned = cue.index
		_holder = carrier
		match _id:
			"pull": _title.text = Loc.t("Gravity pull")
			"launch": _title.text = Loc.t("Sky launch")
			"repel": _title.text = Loc.t("Repulsion")
			"whirl": _title.text = Loc.t("Whirlwind")
			"leap": _title.text = Loc.t("Wild leap")
			"rush": _title.text = Loc.t("Mana rush")
			"spark": _title.text = Loc.t("Living spark")
			"rebound": _title.text = Loc.t("Boomerang spark")
			"quake": _title.text = Loc.t("Ground quake")
			"crab": _title.text = Loc.t("Crab shuffle")
			"dance":
				_title.text = Loc.t("Partner waltz")
				_forecast.clear()
		_hint.text = Loc.t("Dash to dodge")
		if _id == "leap":
			_hint.text = Loc.t("Face your landing")
		elif _id == "rush":
			_hint.text = Loc.t("Mana and dashes restored")
		elif _id in ["quake", "crab"]:
			_hint.text = Loc.t("Jump or dash")
		elif _id == "dance":
			_hint.text = Loc.t("Pairs hop! Jump or dash")
		elif _id == "rebound":
			if _holder == int(duel.opts.get("local_slot", 0)):
				_hint.text = Loc.t("You glow! Dodge the return")
			else:
				_hint.text = Loc.t("Face %s with Ward or dash") % LETTERS.substr(_holder, 1)
		elif _id == "spark":
			if _holder == int(duel.opts.get("local_slot", 0)):
				_hint.text = Loc.t("You glow! Chase a rival")
			else:
				_hint.text = Loc.t("Avoid %s or dash") % LETTERS.substr(_holder, 1)
		_hint.add_theme_color_override("font_color", TINT[_id])
		_count.add_theme_color_override("font_color", TINT[_id])
		_fit_label(_title, 21)
		_fit_label(_hint, 16)
		if _due > 0.0 and new_event:
			_sound("cast.spark")
	if _due <= 0.0 and cue.index > _fired:
		_fired = cue.index
		_starts = feet
		_centre = _rules.center(duel)
		_sound(IMPACT[_id])
	var fade := smoothstep(0.0, 0.15, _warning - _due) * smoothstep(0.0, _after * 0.65, _after + _due)
	_mark.modulate.a = fade
	_mark.queue_redraw()
	if _due > 0.0:
		_centre = _rules.center(duel)
	_sparks(feet if _due > 0.0 else _starts, fade)


func _sound(event: String) -> void:
	if duel.court.sound != null:
		var local := duel.wizard(int(duel.opts.get("local_slot", 0)))
		if is_instance_valid(local) and is_instance_valid(local.f) and is_instance_valid(local.f.torso):
			duel.court.sound.play(event, local.f.torso.global_position, "PartyView")


## The timer burns down to a diamond. Paired arrows converge for pull,
## fly apart for repel, and climb in sequence for launch.
func _draw_mark() -> void:
	var left := clampf(_due / _warning, 0.0, 1.0)
	var flash := maxf(0.0, 1.0 - absf(_due) * 4.0)
	var col: Color = TINT[_id]
	var rim := OrdanHud.rim(0.85)
	var s := _scale * (1.0 + flash * 0.18)
	_mark.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _scale)
	_mark.draw_rect(Rect2(-33, -32, 330, 64), Color("10152ed9"))
	_mark.draw_line(Vector2(-33, 32), Vector2(297, 32), col, 1.5)
	_mark.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * s)
	_mark.draw_circle(Vector2.ZERO, 20, rim, false, 4.0, true)
	_mark.draw_circle(Vector2.ZERO, 20, Color(col, 0.4), false, 1.5, true)
	var end := -PI * 0.5 + TAU * left
	if left > 0.0:
		_mark.draw_arc(Vector2.ZERO, 20, -PI * 0.5, end, 48, col, 2.5, true)
		_mark.draw_circle(Vector2.from_angle(end) * 20, 2.5, OrdanHud.ink(), true, -1, true)
	if _id == "rush":
		_mark.draw_rect(Rect2(-11, -3, 22, 6), col)
		_mark.draw_rect(Rect2(-3, -11, 6, 22), col)
		return
	if _id in ["spark", "rebound"]:
		var rays := PackedVector2Array()
		for i in 16:
			var radius := 14.0 if i % 4 == 0 else (9.0 if i % 2 == 0 else 4.0)
			rays.append(Vector2.from_angle(i * TAU / 16.0 - _due) * radius)
		_mark.draw_colored_polygon(rays, col)
		_mark.draw_circle(Vector2.ZERO, 4.0, Color.WHITE)
		return
	if _id == "dance":
		for side: int in [-1, 1]:
			var heel := Vector2(side * 6.0, side * sin(left * TAU * 2.0) * 3.5)
			var shade := Dance.HEEL if side < 0 else col
			_mark.draw_rect(Rect2(heel - Vector2(3, 8), Vector2(6, 10)), shade)
			_mark.draw_rect(Rect2(heel + Vector2(-4 - 2 * side, 1), Vector2(10, 5)), shade)
			_mark.draw_line(heel + Vector2(-4 - 2 * side, 7), heel + Vector2(6 - 2 * side, 7), Color.WHITE, 1.5)
		return
	if _id == "quake":
		var shift := 2.0 * sin(_due * 23.0)
		var crack := PackedVector2Array([Vector2(-14, 7), Vector2(-6, 7 + shift),
			Vector2(-2, -1), Vector2(1, 10), Vector2(6, 6 - shift), Vector2(14, 6)])
		_mark.draw_polyline(crack, col, 2.5, true)
		_mark.draw_circle(Vector2(0, -7 - absf(shift)), 4.0, OrdanHud.ink())
		return
	for i in 2:
		var dir := Vector2.RIGHT if i == 0 else Vector2.LEFT
		if _id == "pull":
			dir = -dir
		var move := fposmod((_warning - _due) * 1.6, 1.0)
		var tip := dir * (lerpf(-7.0, -2.0, move) if _id == "pull" else lerpf(8.0, 13.0, move))
		if _id == "launch":
			dir = Vector2.UP
			tip = dir * (-2.0 + i * 9.0 + move * 5.0)
		elif _id == "crab":
			dir = Vector2.RIGHT
			tip = dir * (-2.0 + i * 9.0 + move * 5.0)
		elif _id == "leap":
			dir = Vector2(1, -1).normalized()
			tip = dir * (-2.0 + i * 9.0 + move * 5.0)
		elif _id == "whirl":
			var angle := PI * i - move * PI
			_mark.draw_arc(Vector2.ZERO, 10, angle, angle + 1.85, 16, col, 2.5, true)
			tip = Vector2.from_angle(angle) * 10
			dir = Vector2.from_angle(angle - PI * 0.5)
		var side := dir.orthogonal() * 6
		var back := tip - dir * 6
		var pts := PackedVector2Array([back - side, tip, back + side])
		_mark.draw_polyline(pts, rim, 6.0, true)
		_mark.draw_polyline(pts, col.lerp(Color.WHITE, flash), 3.0, true)


## One batched, emissive voxel mesh. An orbit builds at the feet, then
## breaks into directional trails from the ACTUAL launch positions. Using
## clock time for each arc avoids extra particles on a retried snapshot.
func _sparks(feet: Array, fade: float) -> void:
	var tint: Color = TINT[_id]
	var cubes := []
	var age := maxf(0.0, -_due)
	var charge := clampf(1.0 - _due / _warning, 0.0, 1.0)
	if _id == "dance":
		# A forecast only. Never fake an impact if the pair jumped or
		# a peer missed the last frame. The public bodies show the step.
		if _due > 0.0:
			for i in mini(feet.size(), _seats.size()):
				if _forecast.has(_seats[i]):
					Dance.shoes(cubes, feet[i], _forecast[_seats[i]], charge)
		_glints.set_cubes(cubes)
		_glints.set_fade(fade, 1.0)
		return
	if _id == "rebound":
		_boomerang(cubes, feet, tint, charge, age)
		_glints.set_cubes(cubes)
		_glints.set_fade(fade, 1.0)
		return
	if _id == "spark":
		_centre = feet[_carrier_foot]
		_live_spark(cubes, tint, charge, age)
	for idx in feet.size():
		var foot: Vector3 = feet[idx]
		if _id == "spark" and (idx == _carrier_foot or _rules.spark_strength(_centre, foot) <= 0.0):
			continue
		var dir := _centre - foot
		dir.y = 0.0
		dir = dir.normalized()
		if _id in ["repel", "spark"]:
			dir = -dir
		if _id == "launch":
			dir = Vector3.UP
		elif _id == "leap":
			dir = _directions[idx]
		elif _id == "crab":
			dir = _directions[idx].cross(Vector3.UP)
			if _due > 0.0:
				_crab(cubes, foot, dir, tint, charge)
		elif _id == "quake":
			dir = -_directions[idx]
			if _due > 0.0:
				_fissures(cubes, foot, tint, charge)
				continue
		elif _id == "whirl":
			dir = Vector3(-dir.z, 0, dir.x)
		elif _id == "rush":
			dir = Vector3.UP
		if _due > 0.0 and _id in ["leap", "whirl", "spark", "crab"]:
			# Point along the actual launch axis so the player can turn
			# during the countdown to choose an opening between obstacles.
			for j in 8:
				var offset := j * 0.15 + fposmod(charge * 3.0, 1.0) * 0.15
				var point := foot + dir * (0.5 + offset)
				cubes.append(VoxelShape.cube(point, 0.08, tint, 1.8, 0.0))
				if j >= 5:
					for sign_ in [-1, 1]:
						cubes.append(VoxelShape.cube(point + dir.cross(Vector3.UP) * float(sign_ * (7 - j)) * 0.1, 0.08, tint, 1.9, 0.0))
		for i in 24:
			var a := i * TAU / 24.0 + charge * charge * TAU
			var radial := Vector3(cos(a), 0, sin(a))
			var r := lerpf(0.84, 0.47, charge) if _id == "pull" else lerpf(0.46, 0.78, charge)
			var p := foot + radial * r
			var hot := (i % 6 == 0)
			var ink := OrdanHud.ink() if hot else tint
			if _due > 0.0:
				p.y += (0.08 + 0.08 * sin(3 * a)) * charge
				if _id == "whirl":
					p.y += (i % 12) * 0.098 * charge
				elif _id == "rush":
					p.y += fposmod(charge * 2.0 + float(i % 6) / 6.0, 1.0) * 1.45
				cubes.append(VoxelShape.cube(p, 0.068 if hot else 0.04, ink, 1.6, 0.0))
			else:
				var spread := 0.5 + float((i * 7) % 11) / 11.0
				var velocity := dir * (1.6 + spread) + radial * (spread - 0.9 if _id == "pull" else spread)
				if _id == "rush":
					velocity = Vector3.UP * (2.0 + spread) - radial * 1.55
				elif _id == "quake":
					velocity += Vector3.UP * (2.2 + spread)
				elif _id == "whirl":
					velocity += Vector3(-radial.z, 0, radial.x) * 2.5
				velocity += Vector3.UP * (1.0 + spread)
				for k in 3:
					var t := maxf(0.0, age - k * 0.035)
					var q := p + t * velocity + Vector3.DOWN * (4.9 * t * t)
					cubes.append(VoxelShape.cube(q, (0.08 - k * 0.022) * fade, ink, 2.1 - k * 0.45, 0.0))
	_glints.set_cubes(cubes)
	_glints.set_fade(fade, 1.0 + maxf(0.0, 1.0 - absf(_due) * 5))


## The spark sprouts two little wings. A single moving chevron points
## out of a struck player's shoes. Twin blue chevrons leave a ready Ward
## and the selected return appears at the carrier's own feet.
func _boomerang(cubes: Array, feet: Array, tint: Color, charge: float, age: float) -> void:
	var foot: Vector3 = feet[_carrier_foot]
	var camera := get_viewport().get_camera_3d()
	var scale_k := 0.54 if camera != null and camera == duel.cams[_holder] else 1.0
	var right := camera.global_basis.x if camera != null else Vector3.RIGHT
	var up := Vector3.UP
	var tip := foot + up * (2.43 + 0.08 * sin(charge * TAU * 2.0))
	if _due <= 0.0:
		# One quiet puff at the source. Do not guess who dodged on the host.
		for i in 22:
			var axis := Vector3.RIGHT.rotated(up, i * TAU / 22.0)
			var p := tip + (axis * (0.9 + 0.4 * (i % 3)) + up * (1.55 - age * 4.9)) * age
			cubes.append(VoxelShape.cube(p, 0.084 * scale_k, tint, 1.34, 0.0))
		return
	for i in range(-2, 3):
		for j in range(-2, 3):
			if absi(i) + absi(j) <= 2:
				var p := tip + (right * i + up * j) * (0.093 * scale_k)
				cubes.append(VoxelShape.cube(p, 0.102 * scale_k, tint if i * j != 0 else Color.WHITE, 1.95, 0.0))
	for side: int in [-1, 1]:
		for i in 6:
			var flap := 0.31 * sin(charge * TAU * 4.0) * float(i + 1) / 6.0
			var edge := right * side * (0.24 + 0.092 * i) + up * (0.042 * i + flap)
			for j in (1 + (i % 2) + int(i < 4)):
				var p := tip + (edge - up * 0.081 * j) * scale_k
				cubes.append(VoxelShape.cube(p, 0.096 * scale_k, Color("9cfcf1") if j == 0 else Color("6780fc"), 1.44, 0.0))
	if _forecast.get("holder", -1) != _holder:
		return
	for i in mini(feet.size(), _seats.size()):
		var slot := _seats[i]
		var guarded: bool = _forecast.guards.has(slot)
		var arrow: Vector3 = _forecast.guards[slot] if guarded else _forecast.arrows.get(slot, Vector3.ZERO)
		if arrow.is_zero_approx():
			continue
		var axis := arrow.normalized()
		var lateral := axis.cross(up)
		var ink := Color("73fff2") if guarded or slot == _holder else tint
		var travel := fposmod(charge * 3.0, 1.0)
		for j in (2 if guarded else 1):
			var apex: Vector3 = feet[i] + axis * (0.92 + travel * 0.62 - 0.34 * j) + up * (0.19 if guarded else 0.03)
			for k in range(-4, 5):
				var q := apex - axis * (0.069 * absi(k)) + lateral * (0.071 * k)
				cubes.append(VoxelShape.cube(q, 0.094, Color.WHITE if k == 0 else ink, 1.8, 0.0))


## One little crab scuttles along the warning arrow, snapping its claws
## on alternating steps. All cubes share the existing glint batch.
static func _crab(cubes: Array, foot: Vector3, right: Vector3, tint: Color, charge: float) -> void:
	var step := sin(charge * TAU * 4.0)
	var at := foot + right * (0.56 + charge * 0.56) + Vector3.UP * (0.31 + absf(step) * 0.05)
	for i in range(-2, 3):
		cubes.append(VoxelShape.cube(at + right * i * 0.085, 0.105, tint, 1.1, 0.0))
		if abs(i) < 2:
			cubes.append(VoxelShape.cube(at + right * i * 0.085 + Vector3.UP * 0.082, 0.102, tint, 1.1, 0.0))
	for sign_: int in [-1, 1]:
		var side := right * sign_
		var eye := at + side * 0.108 + Vector3.UP * 0.167
		cubes.append(VoxelShape.cube(eye, 0.082, Color.WHITE, 1.45, 0.0))
		for i in 3:
			var lift := 0.035 * step * sign_ * (-1 if i == 1 else 1)
			var toe := at + side * (0.085 + i * 0.093) - Vector3.UP * (0.094 + lift)
			cubes.append(VoxelShape.cube(toe, 0.068, tint, 1.35, 0.0))
		var claw := at + side * 0.29 + Vector3.UP * (0.058 + 0.036 * step * sign_)
		cubes.append(VoxelShape.cube(claw, 0.116, tint, 1.2, 0.0))
		for gap: int in [-1, 1]:
			var tip := claw + Vector3.UP * 0.08 + side * gap * (0.05 + step * sign_ * 0.022)
			cubes.append(VoxelShape.cube(tip, 0.062, tint, 1.35, 0.0))


## A three-dimensional star floats over the carrier's hat. A dotted
## boundary tracks the actual radius, then races out from the carrier.
func _live_spark(cubes: Array, tint: Color, charge: float, age: float) -> void:
	var reach := Tuning.f("party.spark_radius_m")
	var radius := reach if _due > 0.0 else reach * (1.0 - pow(1.0 - age / _after, 3.0))
	for i in 96:
		var a := TAU * i / 96.0 + charge * 0.3
		var radial := Vector3(cos(a), 0, sin(a))
		var p := _centre + radial * radius
		p.y = 0.09
		cubes.append(VoxelShape.cube(p, 0.13 if i % 4 == 0 else 0.08, tint, 1.45, 0.0))
	if _due <= 0.0:
		return
	# In the close shoulder view the mark must leave the reticle clear.
	var close: bool = duel.cams[_holder] == get_viewport().get_camera_3d()
	var size := 0.52 if close else 1.0
	var star := _centre + Vector3.UP * (2.45 + 0.11 * sin(15.0 * charge))
	cubes.append(VoxelShape.cube(star, 0.22 * size, Color.WHITE, 2.5, 0.0))
	for axis: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.FORWARD]:
		var ray := axis.rotated(Vector3.UP, TAU * charge)
		for k in [-3, -2, -1, 1, 2, 3]:
			var p := star + ray * float(k) * 0.12 * size
			cubes.append(VoxelShape.cube(p, (0.15 - absf(k) * 0.025) * size, tint, 2.2, 0.0))
	for i in 16:
		var a := TAU * i / 16.0
		var p := _centre + Vector3(cos(a), 0, sin(a)) * lerpf(0.95, 0.45, charge)
		cubes.append(VoxelShape.cube(p, 0.096, tint, 2.0, 0.0))


## Four cracks converge under each threatened player in jagged steps.
func _fissures(cubes: Array, foot: Vector3, tint: Color, charge: float) -> void:
	for arm in 4:
		var axis := Vector3.RIGHT.rotated(Vector3.UP, arm * PI * 0.5 + 0.4)
		for i in 10:
			var length := lerpf(1.3, 0.25, charge) + i * 0.11
			var point := foot + axis * length + axis.cross(Vector3.UP) * 0.09 * (1 if (i & 2) != 0 else -1)
			point.y += absf(sin(charge * 24.0 + i)) * charge * 0.16
			cubes.append(VoxelShape.cube(point, 0.1, OrdanHud.ink() if i == 0 else tint, 1.75, 0.0))

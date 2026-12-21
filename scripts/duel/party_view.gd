extends CanvasLayer
## A party pulse is read from the same round clock on either machine. Only
## presentation here. The referee owns every impulse (party_rules.gd).
## The ink stays by the top edge. The sparks at every active player's feet
## point along the pulse's direction, even when the players swap sides.

const TINT := {"pull": Color("d6a1ff"), "launch": Color("ffbe54"), "repel": Color("60f3ed")}
const IMPACT := {"pull": "cast.release", "launch": "cast.perfect", "repel": "ward.crack"}

var duel: DuelMatch
var _rules: Script = load("res://scripts/duel/party_rules.gd")
var _mark: Control
var _title: Label
var _glints: VoxelShape
var _warned := -1
var _fired := -1
var _id := ""
var _due := 0.0
var _warning: float
var _after: float
var _starts := []
var _centre := Vector3.ZERO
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
	_mark.position = Vector2(screen.x * 0.05, screen.y * Tuning.f("hud.dial_top_frac"))
	_title.add_theme_font_size_override("font_size", roundi(Tuning.f("hud.caption_px") * 1.25 * _scale))
	_title.position = Vector2(33, -23) * _scale
	_title.size = Vector2(screen.x * 0.32, 46 * _scale)


func _display(on: bool) -> void:
	_mark.visible = on
	_glints.visible = on


func _process(_dt: float) -> void:
	if duel.court != get_parent() or duel.decided or duel.phase not in ["fight", "final_test"] or duel.court.rules.over:
		_display(false)
		return
	var cue: Dictionary = _rules.cue(duel.round_i, duel.clock)
	_due = cue.due
	if _due > _warning or _due <= -_after:
		_display(false)
		return
	var feet := []
	for slot in duel.court.wizards.size():
		if duel.is_out(slot):
			continue
		var w := duel.wizard(slot)
		if not is_instance_valid(w) or not is_instance_valid(w.f) or not is_instance_valid(w.f.torso):
			continue
		var at := w.f.torso.global_position
		var low := INF
		for shin: VoxelPart in RuneTrap.shins_of(w.f):
			low = minf(low, shin.to_global(Vector3.DOWN * shin.half_ext.y).y)
		at.y = (low if is_finite(low) else at.y) + 0.12
		feet.append(at)
	if feet.size() < 2:
		_display(false)
		return
	_display(true)
	_id = cue.id
	if cue.index > _warned:
		_warned = cue.index
		match _id:
			"pull": _title.text = Loc.t("Gravity pull")
			"launch": _title.text = Loc.t("Sky launch")
			"repel": _title.text = Loc.t("Repulsion")
		if _due > 0.0:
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
	_mark.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * s)
	_mark.draw_circle(Vector2.ZERO, 20, rim, false, 4.0, true)
	_mark.draw_circle(Vector2.ZERO, 20, Color(col, 0.4), false, 1.5, true)
	var end := -PI * 0.5 + TAU * left
	if left > 0.0:
		_mark.draw_arc(Vector2.ZERO, 20, -PI * 0.5, end, 48, col, 2.5, true)
		_mark.draw_circle(Vector2.from_angle(end) * 20, 2.5, OrdanHud.ink(), true, -1, true)
	for i in 2:
		var dir := Vector2.RIGHT if i == 0 else Vector2.LEFT
		if _id == "pull":
			dir = -dir
		var move := fposmod((_warning - _due) * 1.6, 1.0)
		var tip := dir * (lerpf(-7.0, -2.0, move) if _id == "pull" else lerpf(8.0, 13.0, move))
		if _id == "launch":
			dir = Vector2.UP
			tip = dir * (-2.0 + i * 9.0 + move * 5.0)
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
	for foot: Vector3 in feet:
		var dir := _centre - foot
		dir.y = 0.0
		dir = dir.normalized()
		if _id == "repel":
			dir = -dir
		if _id == "launch":
			dir = Vector3.UP
		for i in 24:
			var a := i * TAU / 24.0 + charge * charge * TAU
			var radial := Vector3(cos(a), 0, sin(a))
			var r := lerpf(0.84, 0.47, charge) if _id == "pull" else lerpf(0.46, 0.78, charge)
			var p := foot + radial * r
			var hot := (i % 6 == 0)
			var ink := OrdanHud.ink() if hot else tint
			if _due > 0.0:
				p.y += (0.08 + 0.08 * sin(3 * a)) * charge
				cubes.append(VoxelShape.cube(p, 0.068 if hot else 0.04, ink, 1.6, 0.0))
			else:
				var spread := 0.5 + float((i * 7) % 11) / 11.0
				var velocity := dir * (1.6 + spread) + radial * (spread - 0.9 if _id == "pull" else spread)
				velocity += Vector3.UP * (1.0 + spread)
				for k in 3:
					var t := maxf(0.0, age - k * 0.035)
					var q := p + t * velocity + Vector3.DOWN * (4.9 * t * t)
					cubes.append(VoxelShape.cube(q, (0.08 - k * 0.022) * fade, ink, 2.1 - k * 0.45, 0.0))
	_glints.set_cubes(cubes)
	_glints.set_fade(fade, 1.0 + maxf(0.0, 1.0 - absf(_due) * 5))

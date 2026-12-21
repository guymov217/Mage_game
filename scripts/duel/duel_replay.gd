class_name DuelReplay
extends Node
## The replay between rounds (docs/DESIGN.md "לולאות המשחק": "בין הסיבובים יש 10 שניות עם חזרה על הקסם המכריע מנקודת
## המבט של המפסיד"; docs/tech/duel_core.md 4.4; docs/style/hud_hub.md A5/A7). The kill cam's recorder idea
## (scripts/game/killcam.gd: part transforms at 30 Hz, the bodies keep their final damage), not its class: while the round
## is fought it keeps the last duel.replay_s, sampled duel.replay_hz times a second, of both bodies' part transforms, both
## duellists' camera poses and both casters' visible traces (the WandTrace's points in the world and their colour). At the
## round's end (after the beat; windowed only) it plays them back from the LOSER's camera with the decisive spell's glyph
## drawn over the frame and its name: the bodies are posed from the tape (frozen; the court is freed after it anyway). A
## drawn round replays nothing. Headless the tape is kept and never played (tests read it).

var court: Courtyard
var duel: DuelMatch
var tape: Array = []               ## [{t, bodies: [[Transform3D per part] per slot], cams: [Transform3D or null], traces: [{pts, color} or {}]}]
var decisive: Dictionary = {}      ## {slot, name, color, points}: the winner's last spell (DuelMatch)
var playing := false
var play_t := 0.0
var _next_t := 0.0
var _cam: Camera3D
var _ui: CanvasLayer
var _glyph: Control
var _name: Label
var _lines: MeshInstance3D
var _loser := -1


static func attach(c: Courtyard, m: DuelMatch) -> DuelReplay:
	var r := DuelReplay.new()
	r.name = "DuelReplay"
	r.court = c
	r.duel = m
	c.add_child(r)
	return r


## Seconds of tape kept now.
func tape_s() -> float:
	if tape.size() < 2:
		return 0.0
	return float(tape[-1].t) - float(tape[0].t)


## The round's clock `t`: a sample every 1 / duel.replay_hz, the tape trimmed to the last duel.replay_s.
func record(t: float) -> void:
	if playing or t + 1e-6 < _next_t:
		return
	_next_t = t + 1.0 / maxf(1.0, Tuning.f("duel.replay_hz"))
	var bodies := []
	var cams := []
	var traces := []
	for s in 2:
		var w := _wizard(s)
		var parts := []
		if w != null and w.f != null:
			for p: VoxelPart in w.f.parts:
				parts.append(p.global_transform if is_instance_valid(p) and p.is_inside_tree() else Transform3D())
		bodies.append(parts)
		var cam: Variant = duel.cams[s] if duel != null else null
		cams.append((cam as Camera3D).global_transform if cam is Camera3D and is_instance_valid(cam) and (cam as Camera3D).is_inside_tree() else null)
		traces.append(_trace_of(s))
	tape.append({"t": t, "bodies": bodies, "cams": cams, "traces": traces})
	if duel != null and duel.archive != null:
		duel.archive.capture(duel, tape[-1])
	var keep := Tuning.f("duel.replay_s")
	while tape.size() > 1 and float(tape[-1].t) - float(tape[0].t) > keep + 1e-6:
		tape.pop_front()


func _wizard(s: int) -> Wizard:
	if court == null or not is_instance_valid(court) or court.wizards.size() <= s:
		return null
	return court.wizards[s]


## Slot `s`'s visible trace now (the one being drawn, or the last one while it fades): its points in the world, at most
## 64, and its colour; {} when none shows.
func _trace_of(s: int) -> Dictionary:
	var ci: CasterInput = duel.inputs[s] if duel != null else null
	if ci == null or not is_instance_valid(ci):
		return {}
	var wt: WandTrace = ci.trace if ci.trace != null and is_instance_valid(ci.trace) else null
	if wt == null and ci.last_trace != null and is_instance_valid(ci.last_trace) and ci.last_trace.fade > 0.0:
		wt = ci.last_trace
	if wt == null or wt.pts.size() < 2:
		return {}
	var out := PackedVector3Array()
	var step := maxi(1, int(ceil(wt.pts.size() / 64.0)))
	for i in range(0, wt.pts.size(), step):
		out.append(wt.world_of(wt.pts[i]))
	return {"pts": out, "color": wt.color}


## Play the tape back from `loser`'s camera (windowed; a drawn round, loser -1, plays nothing).
func play(loser: int, dec: Dictionary) -> void:
	if loser < 0 or tape.is_empty() or court == null:
		return
	decisive = dec
	_loser = loser
	playing = true
	play_t = 0.0
	for s in 2:
		var w := _wizard(s)
		if w != null and w.f != null:
			for p: VoxelPart in w.f.parts:
				if is_instance_valid(p):
					p.freeze = true
	_cam = Camera3D.new()
	_cam.name = "ReplayCam"
	_cam.fov = Tuning.f("camera.fov_deg")
	court.add_child(_cam)
	_cam.current = true
	_lines = MeshInstance3D.new()
	_lines.name = "ReplayTraces"
	_lines.mesh = ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = true
	_lines.material_override = mat
	court.add_child(_lines)
	_ui = CanvasLayer.new()
	_ui.name = "ReplayUI"
	_ui.layer = 6
	court.add_child(_ui)
	_glyph = Control.new()
	_glyph.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glyph.draw.connect(_draw_glyph)
	_ui.add_child(_glyph)
	_name = Label.new()
	var spell_name := String(dec.get("name", ""))
	_name.text = Loc.t("Replay") + ("   ·   " + spell_name if spell_name != "" else "")
	_name.add_theme_font_override("font", OrdanFonts.name_font(Loc.code()))
	var k := 900.0
	if court.is_inside_tree():
		k = court.get_viewport().get_visible_rect().size.y
	_name.add_theme_font_size_override("font_size", int(round(Tuning.f("hud.replay_name_px") * k / 900.0)))
	_name.add_theme_constant_override("outline_size", 2)
	_name.add_theme_color_override("font_color", OrdanHud.ink())
	_name.add_theme_color_override("font_outline_color", OrdanHud.rim())
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_name.offset_left = -400
	_name.offset_right = 400
	_name.offset_top = -k * Tuning.f("hud.replay_name_y")
	_name.offset_bottom = _name.offset_top + k * 0.06
	_ui.add_child(_name)
	_apply(0)


func stop_playback() -> void:
	playing = false
	for n: Node in [_cam, _lines, _ui]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_cam = null
	_lines = null
	_ui = null


func _process(dt: float) -> void:
	if not playing or tape.is_empty():
		return
	# The tape is shorter than the intermission. Play it once in slow
	# motion through the interval, without holding its last frame for 7 s.
	play_t += dt * tape_s() / maxf(duel.between_s(), 0.001)
	var t0 := float(tape[0].t)
	var i := 0
	while i < tape.size() - 1 and float(tape[i + 1].t) - t0 <= play_t:
		i += 1
	var a := float(tape[i].t)
	var b := float(tape[mini(i + 1, tape.size() - 1)].t)
	_apply(i, clampf((t0 + play_t - a) / maxf(b - a, 0.000001), 0.0, 1.0))


## Pose the bodies, the camera and the traces as the tape had them at sample `i`.
func _apply(i: int, weight := 0.0) -> void:
	var fr: Dictionary = tape[clampi(i, 0, tape.size() - 1)]
	var following: Dictionary = tape[mini(i + 1, tape.size() - 1)]
	for s in 2:
		var w := _wizard(s)
		if w == null or w.f == null:
			continue
		var xs: Array = fr.bodies[s]
		var next_xs: Array = following.bodies[s]
		for k in mini(xs.size(), w.f.parts.size()):
			var p: VoxelPart = w.f.parts[k]
			if is_instance_valid(p) and p.is_inside_tree():
				var x: Transform3D = xs[k]
				p.global_transform = x.interpolate_with(next_xs[k], weight) if k < next_xs.size() else x
	var ct: Variant = fr.cams[_loser] if _loser >= 0 else null
	if ct is Transform3D and _cam != null:
		var next_ct: Variant = following.cams[_loser]
		_cam.global_transform = (ct as Transform3D).interpolate_with(next_ct, weight) if next_ct is Transform3D else ct
	if _lines != null:
		var im := _lines.mesh as ImmediateMesh
		im.clear_surfaces()
		for s in 2:
			var td: Dictionary = fr.traces[s]
			var pts: PackedVector3Array = td.get("pts", PackedVector3Array())
			if pts.size() < 2:
				continue
			im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
			for p in pts:
				im.surface_set_color(td.get("color", Color.WHITE))
				im.surface_add_vertex(p)
			im.surface_end()
	if _glyph != null:
		_glyph.queue_redraw()


## The decisive spell's glyph over the frame (low centre, in its school's colour, the HUD's dark rim under it).
func _draw_glyph() -> void:
	var pts: PackedVector2Array = decisive.get("points", PackedVector2Array())
	if pts.size() < 2:
		return
	var vs := _glyph.get_viewport_rect().size
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		box = box.expand(p)
	var side := vs.y * Tuning.f("hud.replay_glyph_frac")
	var sc := side / maxf(1.0, maxf(box.size.x, box.size.y))
	var centre := Vector2(vs.x * 0.5, vs.y * (1.0 - Tuning.f("hud.replay_name_y") - Tuning.f("hud.replay_glyph_frac") * 0.6))
	var line := PackedVector2Array()
	for p in pts:
		line.append(centre + (p - box.get_center()) * sc)
	var c: Color = decisive.get("color", Color.WHITE)
	_glyph.draw_polyline(line, OrdanHud.rim(), maxf(2.0, vs.y / 900.0 * 6.0), true)
	_glyph.draw_polyline(line, c.lerp(Color.WHITE, 0.35), maxf(1.5, vs.y / 900.0 * 3.0), true)

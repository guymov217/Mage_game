extends Control
## Group HUD. The connection owns the local seat. Following another wizard
## only switches the view, leaving the seat and its commands untouched.
const Teams := preload("res://scripts/duel/team_insignia.gd")
const Landing := preload("res://scripts/duel/landing_beat.gd")
const LETTERS := Teams.LETTERS
const BADGE_STEP := 47
const MINT := Color("94ecd9")
const LILAC := Color("dec3ff")
const SKY := Color("83defe")
const GOLD := Color("f0c87b")
const MASK := VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | Breakable.LAYER_RUBBLE

var duel: DuelMatch
var slot: int
var watching := -1
var _lens: MagisterCam
var _hidden_layer := 0
var _had_overlay := false
var markers := {}
var _clear := {}
var _camera: Camera3D
var _font: Font
var _scale := 1.0
var _you: String
var _out: String
var _gust: Variant
var _teams := false
var _sides := []
var _open := false
var _coop := false
var _goal := ""
var _scores := []
var _order := []
var _departed := 0
var _fallen := {}        # a guest's: who went out, and since when (landing_beat.gd guest_holds)
var _falling := false


static func attach(hud: OrdanHud) -> Control:
	var roster := new()
	roster.name = "PartyRoster"
	roster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roster.duel = hud.duel
	roster.slot = hud.slot
	roster._font = OrdanFonts.name_font(Loc.code())
	roster._you = Loc.t("You")
	roster._out = Loc.t("Out")
	roster._teams = hud.duel.opts.get("teams", false)
	roster._open = hud.duel.opts.get("open_arena", false)
	roster._coop = hud.duel.opts.get("coop", false)
	if roster._open:
		roster._goal = Loc.t("First to %d points") % Tuning.i("open.score_target")
	if roster._teams:
		roster._sides = [Loc.t("Your team"), Loc.t("Opponents")]
		if not hud.duel.opts.get("dedicated", false) and preload("res://scripts/duel/team_gust.gd").enabled(hud.duel):
			roster._gust = load("res://scripts/duel/team_gust_cue.gd").attach(hud.duel)
	hud.add_child(roster)
	roster.get_viewport().size_changed.connect(roster._fit)
	roster._fit()
	return roster


func _fit() -> void:
	var screen := get_viewport_rect().size
	_scale = clampf(minf(screen.y / 900.0, screen.x / 1300.0), 0.6, 3.0)
	if _coop:
		size = Vector2(228, 115) * _scale
	elif _open:
		size = Vector2(213, 33 + 28 * duel.score.size() + 31) * _scale
	elif _teams:
		size = Vector2(160 + BADGE_STEP * (duel.score.size() >> 1), 127) * _scale
	else:
		size = Vector2(220, 31 * (duel.score.size() + 1)) * _scale
	position = Vector2(screen.x * 0.95 - size.x, screen.y * 0.05)


func _active() -> bool:
	return is_instance_valid(duel) and not duel._building and is_instance_valid(duel.court) and duel.score.size() > (1 if _coop else 2) \
		and not (duel.opts.get("dedicated", false) and duel.headless())


## The only valid views belong to live wizards already in this match.
## Choose in stable seat order, independent of score changes. In teams
## a fallen wizard must never be able to switch to an opponent.
func _eligible(i: int) -> bool:
	if i < 0 or i >= duel.cams.size() or i == slot or duel.is_out(i):
		return false
	if (_teams or _coop) and not duel.same_team(slot, i):
		return false
	if not is_instance_valid(duel.cams[i]):
		return false
	var cam := duel.cams[i] as MagisterCam
	return is_instance_valid(cam) and cam.is_inside_tree() and not cam.is_queued_for_deletion() \
		and cam.get_viewport() == get_viewport() and cam.wizard == duel.wizard(i)


func _manual() -> bool:
	return not duel.opts.get("ranked", false) and not duel.opts.get("cup", false) \
		and not duel.opts.get("dedicated", false) and not duel.decided and not duel.court.rules.over \
		and duel.phase in ["fight", "final_test"] and duel.is_out(slot)


func _choices() -> Array[int]:
	var seats: Array[int] = []
	if _manual():
		for i in duel.score.size():
			if _eligible(i):
				seats.append(i)
	return seats


## A followed camera shows the world. Keep the wizard's own world preview
## layer and drawing reticle private. The caster, yaw and input stay put.
func _release_lens() -> void:
	if is_instance_valid(_lens):
		_lens.cull_mask |= _hidden_layer
		if is_instance_valid(_lens.overlay):
			_lens.overlay.visible = _had_overlay
	_lens = null
	_hidden_layer = 0


func _exit_tree() -> void:
	_release_lens()


func _select(i: int) -> void:
	_release_lens()
	watching = i
	markers.clear()
	_clear.clear()
	_camera = null
	if watching >= 0 and _manual():
		_lens = duel.cams[i] as MagisterCam
		_hidden_layer = _lens.cull_mask & MagisterCam.caster_layer(i)
		_lens.cull_mask &= ~_hidden_layer
		_had_overlay = _lens.overlay.visible
		_lens.overlay.hide()
	queue_redraw()


func _follow() -> void:
	# Out flags also arrive in full snapshots, without a death signal.
	var previous := watching
	if not duel.is_out(slot):
		if previous >= 0:
			_select(-1)
	elif duel.beat != null and duel.beat.holds(slot if previous < 0 else previous):
		return     # (the referee's own eyes: the view stays with him until he has landed)
	elif _falling and duel.beat == null:
		return     # (a guest's too)
	elif not _eligible(watching):
		var start := slot if previous < 0 else previous
		var next := -1
		for offset in range(1, duel.score.size()):
			var i := (start + offset) % duel.score.size()
			if _eligible(i):
				next = i
				break
		if next != previous:
			_select(next)
	if watching >= 0 or previous >= 0:
		var index := watching if watching >= 0 else slot
		var camera: Camera3D = duel.cams[index]
		var current := get_viewport().get_camera_3d()
		if current != null and not duel.cams.has(current):
			return
		if is_instance_valid(camera) and not camera.current:
			camera.current = true


## This runs after the normal input handlers and GUI. No command or camera
## instruction ever goes on the wire. Keys are inert during a mouse release,
## pause, focus change, overlay, replay or while the local seat is alive.
func _unhandled_input(event: InputEvent) -> void:
	if _watch_event(event, Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and get_window().has_focus()):
		get_viewport().set_input_as_handled()


func _watch_event(event: InputEvent, captured: bool) -> bool:
	if not captured or watching < 0 or not is_visible_in_tree() or not _active() or not _manual() \
			or get_tree().paused or not can_process() or get_viewport().gui_get_focus_owner() != null \
			or not _eligible(watching) or get_viewport().get_camera_3d() != duel.cams[watching]:
		return false
	var modified := event as InputEventWithModifiers
	if modified == null or modified.alt_pressed or modified.ctrl_pressed or modified.meta_pressed or modified.shift_pressed:
		return false
	var direction := 0
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
		if key in [KEY_LEFT, KEY_RIGHT]:
			direction = 1 if key == KEY_RIGHT else -1
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			direction = 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
	if direction == 0:
		return false
	var choices := _choices()
	if choices.size() < 2:
		return false
	var index := posmod(choices.find(watching) + direction, choices.size())
	_select(choices[index])
	duel.cams[watching].current = true
	return true


func _physics_process(_dt: float) -> void:
	_clear.clear()
	if is_instance_valid(_gust):
		_gust.hide()
	if not _active():
		return
	if not duel.is_out(slot):
		_fallen.clear()
	_falling = Landing.guest_holds(duel, slot if watching < 0 else watching, _fallen, _dt)
	_camera = get_viewport().get_camera_3d()
	if not is_instance_valid(_camera):
		return
	var exclude: Array[RID] = []
	if _camera is MagisterCam:
		exclude = (_camera as MagisterCam).own_rids()
	var space := _camera.get_world_3d().direct_space_state
	# Sample once for all heads. A replica has only visual fields here,
	# a local arena has active spell reactions and material clouds.
	var cover: Array[Node] = [duel.court.matter]
	for effect in duel.court.get_node("DuelSpells").get_children():
		if effect.has_method("obscures") and not effect.is_queued_for_deletion():
			cover.append(effect)
	if is_instance_valid(_gust):
		_gust.update_cue(duel, slot, _camera, cover)
	for i in duel.score.size():
		if i == slot or i == watching or duel.is_out(i):
			continue
		var f := duel.wizard(i).f
		if not is_instance_valid(f) or not is_instance_valid(f.head) or f.head.missing or f.head.severed:
			continue
		var at := f.head.global_position
		if not _camera.is_position_in_frustum(at):
			continue
		# Check the head itself. The space above a low wall may be visible
		# even when the player is fully concealed behind it.
		var ray := PhysicsRayQueryParameters3D.create(_camera.global_position, at, MASK, exclude)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or (hit.collider is VoxelPart and hit.collider.fighter == f):
			_clear[i] = f.head
			for effect in cover:
				if effect.obscures(_camera.global_position, at):
					_clear.erase(i)
					break


func refresh() -> void:
	markers.clear()
	if not _active():
		hide()
		return
	show()
	_follow()
	if _open:
		_refresh_scores()
	if is_instance_valid(_camera) and _camera.current and duel.phase in ["bow", "fight", "final_test"]:
		for i: int in _clear:
			if i == watching or duel.is_out(i) or not is_instance_valid(_clear[i]):
				continue
			var head: VoxelPart = _clear[i]
			if not head.is_inside_tree() or head != duel.wizard(i).f.head:
				continue
			var at := head.global_position + Vector3.UP * 0.62
			if _camera.is_position_in_frustum(at):
				var point := _camera.unproject_position(at)
				if not get_rect().grow((24 if _teams or _open or _coop else 14) * _scale).has_point(point):
					markers[i] = point
	queue_redraw()


func _text(value: String, centre: Vector2, width: float, px: float, col: Color) -> void:
	var fs := maxi(11, roundi(px * _scale))
	while fs > 11 and _font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	var at := (centre + Vector2(-width * 0.5, (_font.get_ascent(fs) - _font.get_descent(fs)) * 0.5)).round()
	draw_string_outline(_font, at, value, HORIZONTAL_ALIGNMENT_CENTER, width, fs, 2, OrdanHud.rim(col.a * 0.8))
	draw_string(_font, at, value, HORIZONTAL_ALIGNMENT_CENTER, width, fs, col)


func _draw() -> void:
	if not _active():
		return
	# Tower lights can pass directly behind the score as the camera turns.
	var guide := is_instance_valid(_gust) and bool(_gust.visible)
	var h := size.y - (0.0 if watching >= 0 or guide else 31.0 * _scale)
	var panel := Rect2(-7 * _scale, -4 * _scale, size.x + 14 * _scale, h + 8 * _scale)
	draw_rect(panel, Color(0.035, 0.055, 0.105, 0.67))
	if _coop:
		_draw_allies()
	elif _open:
		_draw_open()
	elif _teams:
		_draw_teams()
		if guide and watching < 0:
			_text(_gust.tip, Vector2(size.x * 0.5, size.y - 15 * _scale), size.x - 8 * _scale, 16, MINT)
	else:
		_draw_solos(panel)
	if watching >= 0:
		_draw_watch()
	for i: int in markers:
		var point: Vector2 = markers[i] - position
		if _teams or _coop:
			Teams.mark(self, point, 15 * _scale, _coop or duel.same_team(slot, i))
		elif _open and _protected(i):
			_shield(point, 17 * _scale)
		_text(LETTERS.substr(i, 1), point, 36 * _scale, 19, OrdanHud.ink(0.94))


## Reuse the roster's footer and localized name. The keycaps and wheel
## disappear when there is just one survivor. No extra HUD panel.
func _draw_watch() -> void:
	var label := Loc.t("Watching %s") % LETTERS.substr(watching, 1)
	var seats := _choices()
	var y := size.y - 14 * _scale
	if seats.size() < 2 or not seats.has(watching):
		_text(label, Vector2(size.x * 0.5, y), size.x, 17, LILAC)
		return
	var k := _scale
	draw_rect(Rect2(0, y - 14*k, size.x, 28*k), Color(LILAC, 0.09))
	draw_line(Vector2(0, y - 14*k), Vector2(size.x, y - 14*k), Color(LILAC, 0.36), k)
	for side: float in [-1.0, 1.0]:
		var key := Vector2(size.x * 0.5 + side * (size.x * 0.5 - 14*k), y)
		draw_rect(Rect2(key - Vector2(11, 9)*k, Vector2(22, 18)*k), Color(LILAC, 0.16))
		var tip := key + Vector2(side * 5, 0)*k
		draw_line(key - Vector2(side * 6, 0)*k, tip, LILAC, 1.7*k, true)
		for dy: float in [-4.0,4.0]:
			draw_line(tip, tip + Vector2(-side*4, dy)*k, LILAC, 1.7*k, true)
	var mouse := Vector2(40*k, y)
	draw_arc(mouse - Vector2.UP*2*k, 6*k, 0, PI, 10, LILAC, 1.3*k, true)
	draw_arc(mouse + Vector2.UP*2*k, 6*k, PI, TAU, 10, LILAC, 1.3*k, true)
	for x: float in [-6.0, 6.0]:
		draw_line(mouse + Vector2(x,-2)*k, mouse + Vector2(x,2)*k, LILAC, 1.3*k, true)
	draw_line(mouse - Vector2.UP*k, mouse + Vector2.UP*5*k, GOLD, 2.4*k, true)
	_text(label, Vector2(size.x * 0.5 - 9*k, y), size.x - 122*k, 17, LILAC)
	_text("%d/%d" % [seats.find(watching) + 1, seats.size()], Vector2(size.x - 48*k, y), 34*k, 15, GOLD)


func _watched_badge(i: int, centre: Vector2) -> void:
	if i != watching or not _manual():
		return
	for side: float in [-1.0, 1.0]:
		var tip := centre + Vector2(17.5 * side, 0) * _scale
		for dy: float in [-3.0, 3.0]:
			draw_line(tip, tip + Vector2(side * 3.0, dy) * _scale, LILAC, 1.8 * _scale, true)


func _draw_allies() -> void:
	var count := duel.score.size()
	var alive := 0
	for i in count:
		var out := duel.is_out(i)
		if not out:
			alive += 1
		var centre := Vector2(114 + (2 * i - count + 1) * 26, 51) * _scale
		Teams.mark(self, centre, 15 * _scale, true, out)
		_watched_badge(i, centre)
		_text(LETTERS[i], centre, 30 * _scale, 19, OrdanHud.ink(0.55 if out else 1.0))
		if out:
			var d := Vector2(12, -12) * _scale
			draw_line(centre - d, centre + d, Teams.tint(false), 2 * _scale, true)
		if i == slot or out:
			_text(_you if i == slot else _out, centre + Vector2(0, 24) * _scale, 50 * _scale, 14, Teams.tint(i==slot))
	_text(Loc.t("Your team") + "   %d / %d" % [alive, count], Vector2(114, 14) * _scale, 220 * _scale, 19, Teams.tint(true))
	draw_line(Vector2(0, 29) * _scale, Vector2(228, 29) * _scale, Color(Teams.tint(true), 0.5), _scale)


func _refresh_scores() -> void:
	# The referee ignores disconnected players at the time limit. A
	# temporarily eliminated player stays in contention at the same rank.
	var departed := _departed
	if duel.phase in ["bow", "fight"] and not duel.court.rules.over:
		departed = 0
		for i in duel.score.size():
			if duel.is_out(i) and float(duel.return_at[i]) == 0.0:
				departed |= 1 << i
	if _scores != duel.score or _departed != departed:
		_departed = departed
		_scores = duel.score.duplicate()
		_order = Teams.score_order(_scores, _departed)


func _protected(i: int) -> bool:
	return float(duel.protected_until[i]) > duel.clock and not duel.is_out(i)


## Use only authoritative times. A disconnected seat never counts down,
## and a late pose or a missed elimination signal can still restore play.
func life_notice() -> String:
	if not _open or duel.phase != "fight" or duel.decided:
		return ""
	if duel.is_out(slot) and float(duel.return_at[slot]) > 0.0:
		return Loc.t("Respawn in %d s") % maxi(0, ceili(float(duel.return_at[slot]) - duel.clock))
	if _protected(slot):
		return Loc.t("Protected for %d s") % ceili(float(duel.protected_until[slot]) - duel.clock)
	return ""


func life_rect() -> Rect2:
	var screen := get_viewport_rect().size
	var width := minf(screen.x * 0.44, 412 * _scale)
	var height := (42 if duel.is_out(slot) else 68) * _scale
	var corner := Vector2((screen.x - width) * 0.5, screen.y * 0.14 - 20 * _scale)
	return Rect2(corner, Vector2(width, height))


func _shield(point: Vector2, r: float) -> void:
	var outline := PackedVector2Array()
	for p: Vector2 in [Vector2(-0.85, -0.73), Vector2(0, -1), Vector2(0.85, -0.73),
			Vector2(0.8, 0.37), Vector2(0, 1.09), Vector2(-0.8, 0.37)]:
		outline.append(point + p * r)
	draw_colored_polygon(outline, Teams.BASE)
	outline.append(outline[0])
	draw_polyline(outline, SKY, maxf(1.2, r * 0.12), true)


func _draw_open() -> void:
	_text(_goal, Vector2(106, 15) * _scale, 202 * _scale, 18, GOLD)
	draw_line(Vector2(0, 31) * _scale, Vector2(213, 31) * _scale, Color(GOLD, 0.7), _scale)
	var rank := 1
	for row in _order.size():
		var i: int = _order[row]
		var y := 47 + row * 28
		if row > 0 and _scores[i] != _scores[_order[row - 1]]:
			rank = row + 1
		var color := MINT if i == slot else (LILAC if i == watching else OrdanHud.ink())
		if i == slot:
			draw_rect(Rect2(Vector2(0, y - 13) * _scale, Vector2(213, 26) * _scale), Color(MINT, 0.14))
			draw_line(Vector2(0, y - 12) * _scale, Vector2(0, y + 12) * _scale, MINT, 2 * _scale)
		var status := _you if i == slot else ""
		if duel.is_out(i):
			color.a = 0.64
			status = _out
			if float(duel.return_at[i]) > 0.0:
				status = Teams.time_text(float(duel.return_at[i]) - duel.clock)
		elif _protected(i):
			_shield(Vector2(53, y) * _scale, 12 * _scale)
		if (_departed & (1 << i)) == 0:
			_text(str(rank), Vector2(17, y) * _scale, 25 * _scale, 15, GOLD if rank == 1 and int(_scores[i]) > 0 else OrdanHud.ink(0.66))
		_watched_badge(i, Vector2(53, y) * _scale)
		_text(LETTERS[i], Vector2(53, y) * _scale, 32 * _scale, 18, color)
		_text(status, Vector2(116, y) * _scale, 91 * _scale, 15, color)
		_text(str(_scores[i]), Vector2(191, y) * _scale, 38 * _scale, 21, color)
	var notice := life_notice()
	if notice.is_empty():
		return
	var returning := duel.is_out(slot)
	var tone := LILAC if returning else SKY
	var duration := Tuning.f("open.respawn_s") if returning else Tuning.f("open.protection_s")
	var until := float(duel.return_at[slot]) if returning else float(duel.protected_until[slot])
	var fraction := clampf((until - duel.clock) / duration, 0.0, 1.0)
	var panel := life_rect()
	panel.position -= position
	var width := panel.size.x
	var centre := panel.position + Vector2(width * 0.5, 20 * _scale)
	draw_rect(panel, Teams.BASE)
	_text(notice, centre, width - 16 * _scale, 23, tone)
	if not returning:
		_text(Loc.t("Drawing ends protection."), centre + Vector2(0, 29) * _scale, width - 16 * _scale, 17, OrdanHud.ink())
	draw_line(Vector2(panel.position.x, panel.end.y), panel.end, Color(tone, 0.25), 3 * _scale)
	draw_line(Vector2(panel.end.x - width * fraction, panel.end.y), panel.end, tone, 3 * _scale)


func _draw_teams() -> void:
	# One point total per team. Mirror the lobby's left-to-right order
	# from top to bottom, even after this player is knocked out.
	var members := duel.score.size() >> 1
	for row in 2:
		var col := Teams.tint(row==0)
		var y := 24 + 48 * row
		var leader := Teams.leader(slot, row, duel.score.size())
		draw_line(Vector2(1, y - 17) * _scale, Vector2(1, y + 17) * _scale, col, 2 * _scale, true)
		_text(_sides[row], Vector2(63, y) * _scale, 114 * _scale, 18, col)
		_text(str(duel.score[leader]), Vector2(size.x - 18 * _scale, y * _scale), 32 * _scale, 26, OrdanHud.ink())
		for member in members:
			var i := leader + member
			var centre := Vector2(148 + BADGE_STEP * member, y) * _scale
			var out := duel.is_out(i)
			Teams.mark(self, centre, 14 * _scale, row == 0, out)
			_watched_badge(i, centre)
			_text(LETTERS[i], centre, 30 * _scale, 18, OrdanHud.ink(0.5 if out else 1.0))
			if out:
				var d := Vector2(11, -11) * _scale
				draw_line(centre - d, centre + d, col, 2 * _scale, true)
			if i == slot:
				var tip := centre - Vector2(16, 0) * _scale
				draw_colored_polygon([tip + Vector2(-6, -5) * _scale, tip, tip + Vector2(-6, 5) * _scale], col)


func _draw_solos(panel: Rect2) -> void:
	draw_line(panel.position, panel.position + Vector2(panel.size.x, 0), Color(LILAC, 0.68), 1.5 * _scale)
	for i in duel.score.size():
		var out := duel.is_out(i)
		var col := MINT if i == slot else (LILAC if i == watching else OrdanHud.ink())
		var y := (i * 31 + 15) * _scale
		var id := Vector2(166 * _scale, y)
		if i == slot:
			var tip := id - Vector2(23, 0) * _scale
			draw_colored_polygon([tip + Vector2(-6, -5) * _scale, tip, tip + Vector2(-6, 5) * _scale], MINT)
		if out:
			col.a = 0.62
		var status := _out if out else (_you if i == slot else "")
		if status != "":
			_text(status, Vector2(64 * _scale, y), 128 * _scale, 17, col)
		_watched_badge(i, id)
		_text(LETTERS.substr(i, 1), id, 34 * _scale, 21, col)
		_text(str(duel.score[i]), Vector2(203 * _scale, y), 34 * _scale, 21, col)
		if out:
			draw_line(id - Vector2(11, 0) * _scale, id + Vector2(11, 0) * _scale, col, 2 * _scale, true)

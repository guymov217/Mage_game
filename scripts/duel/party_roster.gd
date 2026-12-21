extends Control
## Group HUD. The connection owns the local seat. Following another wizard
## only switches the view, leaving the seat and its commands untouched.
const Teams := preload("res://scripts/duel/team_insignia.gd")
const LETTERS := Teams.LETTERS
const BADGE_STEP := 47
const MINT := Color("94ecd9")
const LILAC := Color("dec3ff")
const MASK := VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | Breakable.LAYER_RUBBLE

var duel: DuelMatch
var slot: int
var watching := -1
var markers := {}
var _clear := {}
var _camera: Camera3D
var _font: Font
var _scale := 1.0
var _you: String
var _out: String
var _teams := false
var _sides := []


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
	if roster._teams:
		roster._sides = [Loc.t("Your team"), Loc.t("Opponents")]
	hud.add_child(roster)
	roster.get_viewport().size_changed.connect(roster._fit)
	roster._fit()
	return roster


func _fit() -> void:
	var screen := get_viewport_rect().size
	_scale = clampf(minf(screen.y / 900.0, screen.x / 1300.0), 0.6, 3.0)
	if _teams:
		size = Vector2(160 + BADGE_STEP * (duel.score.size() >> 1), 127) * _scale
	else:
		size = Vector2(220, 31 * (duel.score.size() + 1)) * _scale
	position = Vector2(screen.x * 0.95 - size.x, screen.y * 0.05)


func _active() -> bool:
	return is_instance_valid(duel) and not duel._building and is_instance_valid(duel.court) and duel.score.size() > 2 \
		and not (duel.opts.get("dedicated", false) and duel.headless())


func _follow() -> void:
	# Out flags also arrive in full snapshots, without a death signal.
	var previous := watching
	if not duel.is_out(slot):
		watching = -1
	elif watching < 0 or duel.is_out(watching):
		var start := slot if watching < 0 else watching
		watching = -1
		for offset in range(1, duel.score.size()):
			var i := (start + offset) % duel.score.size()
			if _teams and not duel.same_team(slot, i):
				continue
			if not duel.is_out(i) and is_instance_valid(duel.cams[i]):
				watching = i
				break
	if watching >= 0 or previous >= 0:
		var index := watching if watching >= 0 else slot
		var camera: Camera3D = duel.cams[index]
		if is_instance_valid(camera) and not camera.current:
			camera.current = true


func _physics_process(_dt: float) -> void:
	_clear.clear()
	if not _active():
		return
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
	if is_instance_valid(_camera) and _camera.current and duel.phase in ["bow", "fight", "final_test"]:
		for i: int in _clear:
			var head: VoxelPart = _clear[i]
			if i == watching or duel.is_out(i) or not is_instance_valid(head):
				continue
			var at := head.global_position + Vector3.UP * 0.62
			if _camera.is_position_in_frustum(at):
				var point := _camera.unproject_position(at)
				if not get_rect().grow((24 if _teams else 14) * _scale).has_point(point):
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
	var h := size.y - (0.0 if watching >= 0 else 31.0 * _scale)
	var panel := Rect2(-7 * _scale, -4 * _scale, size.x + 14 * _scale, h + 8 * _scale)
	draw_rect(panel, Color(0.035, 0.055, 0.105, 0.67))
	if _teams:
		_draw_teams()
	else:
		_draw_solos(panel)
	if watching >= 0:
		var label := Loc.t("Watching %s") % LETTERS.substr(watching, 1)
		_text(label, Vector2(size.x * 0.5, size.y - 14 * _scale), size.x, 17, LILAC)
	for i: int in markers:
		var point: Vector2 = markers[i] - position
		if _teams:
			Teams.mark(self, point, 15 * _scale, duel.same_team(slot, i))
		_text(LETTERS.substr(i, 1), point, 36 * _scale, 19, OrdanHud.ink(0.94))


func _draw_teams() -> void:
	# One point total per team. Mirror the lobby's left-to-right order
	# from top to bottom, even after this player is knocked out.
	var members := duel.score.size() >> 1
	for row in 2:
		var col := Teams.ALLY if row == 0 else Teams.FOE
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
		_text(LETTERS.substr(i, 1), id, 34 * _scale, 21, col)
		_text(str(duel.score[i]), Vector2(203 * _scale, y), 34 * _scale, 21, col)
		if out:
			draw_line(id - Vector2(11, 0) * _scale, id + Vector2(11, 0) * _scale, col, 2 * _scale, true)

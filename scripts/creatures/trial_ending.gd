extends CanvasLayer
## How a room ends (docs/tech/stage_ending.md). The last blow lands and the death has its beat; a winner who was knocked down
## gets up; then the eye eases round to him and what is left, and the room's page comes up from the remains, is inked in and
## sealed with wax in the school that won. Five weights: an ordinary room, a room won before (short), a boss, the end of a
## chapter (its own leaf lands on the page) and a defeat (a sketch, no seal). Offline only: a trial always is. It plays by
## itself. The keys work the instant they show; a key held or pressed as the last blow lands does nothing; Space or a click
## finishes the drawing. What a page looks like: ending_page.gd.
const Page := preload("res://scripts/creatures/ending_page.gd")
const Ink := preload("res://scripts/creatures/creature_ink.gd")
const CONFIG := "res://data/creatures/trial_ending.json"
const ChapterDuel := preload("res://scripts/ordan/hub/chapter_duel.gd")
const COLS := 8
const ROWS := 18
## What the finishing school did, in one line. Any other school: the last.
const LINES := {
	"fire": "Fire had the last word.",
	"water": "The water carried it away.",
	"earth": "A stone settled it.",
	"air": "The wind took what was left.",
	"ice": "The cold held it still.",
	"telekinesis": "An unseen hand ended it.",
	"": "The last word was yours.",
}
const SOLVED := "This room has told you its secret."
const DEFEAT := "This page is not finished yet."
static var _config := {}
var d
var view
var weight := "ordinary"
var since := 0.0                # game seconds since the last blow
var age := -1.0                 # and since the beat was over (below 0: still in it)
var page: Page                  # the page on top
var lens: Camera3D
var on_screen: PackedStringArray = []
var sheets: Array[Dictionary] = []   # {page, art, times, from (age it starts at), shift, done}
var _times := {}
var _ui: Control
var _task := -1
var _from := Transform3D()
var _from_fov := 60.0
var _to := Transform3D()
var _about := Vector3.ZERO      # what the eye turns about: the wizard's chest
var _start := Vector2.ZERO      # where on the screen the page rises from
var _school := ""
var _held := {}
var _lamp: OmniLight3D
var _lamp_at := 0.0
var _loose := false
var _solid := {}                # what his body meets, kept while he gets up {part: layer, mask}
var _fell := false              # knocked over at the end: "not a scratch" would be a strange thing to say


static func cfg(key: String) -> Variant:
	if _config.is_empty():
		_config = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
	return _config[key].value


## How much of an ending this room gets.
static func weigh(d_: Variant) -> String:
	if not d_.victory:
		return "defeat"
	if d_.get_meta("replay", false):
		return "short"
	return "boss" if d_.has_meta("chapter_end") or d_.mystery == null and bool(d_.encounters()[d_.room].boss) else "ordinary"


func _ready() -> void:
	layer = 7
	process_priority = 5   # (after the wizard's drawn place for this frame)
	weight = weigh(d)
	_times = (cfg("times") as Dictionary)[weight]
	_ui = Control.new()
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.draw.connect(_paint)
	add_child(_ui)
	# The hands are taken off the wand, and what the fight wrote on the screen goes.
	for key: Key in [KEY_ENTER, KEY_KP_ENTER, KEY_HOME, KEY_SPACE, KEY_T, KEY_P, KEY_G]:
		if Input.is_key_pressed(key):
			_held[key] = true
	var hand: CasterInput = d.yard.caster
	hand.set_process_input(false)
	for key in hand.keys:
		hand.keys[key] = false
	d.wizard.move_world = Vector3.ZERO
	SpellLabel.clear(d.wizard)
	if d.yard.hud != null:
		d.yard.hud.visible = false
	# The plate is drawn on a worker while the beat plays.
	var id := _subject()
	if id != "":
		set_meta("model", id)
		_task = WorkerThreadPool.add_task(Ink.plate.bind(id, cfg("plate"), cfg("folded")))


## The creature on the page: the one that fell last, or the one that is still standing. None in a puzzle room.
func _subject() -> String:
	if not d.victory and not d.active.is_empty() and is_instance_valid(d.active[0]):
		return d.active[0].cid
	return String(d.tally.last.get("id", ""))


## The page is written from the fight that was.
func _begin() -> void:
	# (a fire that took a moment to finish its work is still his; one that burned on for long is not his last word)
	if float(d.tally.ago) > float(cfg("credit_s")):
		d.tally.spec = null
	var cast: CastEvent = d.last_cast
	var spec: SpellSpec = d.tally.spec if d.tally.spec != null else (cast.spec if cast != null else null)
	_school = spec.subject if spec != null else "arcane"
	var id := _subject()
	page = Page.new()
	# (the creature's own name, whatever shape it fell in)
	page.title = view.word(d.label_for(id)) if id != "" else view.room_name
	page.tint = Wizard.school_color(_school)
	page.sigil = _path(_school)
	page.times = _times
	var closing: String = view.closing()
	if not d.victory:
		page.kind = "begun"
		page.share = float(cfg("defeat_share"))
		page.line = Loc.t(DEFEAT)
	else:
		if weight == "boss" or d.has_meta("chapter_end"):
			page.kind = "boss"
		if closing != "" and not d.has_meta("chapter_end"):
			page.line = closing
		elif id == "":
			page.line = Loc.t(SOLVED)
		else:
			page.line = Loc.t(LINES.get(_school if d.tally.spec != null else "", LINES[""]))
		page.facts = _facts()
	if id == "" and spec != null:
		for school: String in [spec.subject, spec.payload]:
			if school != "" and _path(school).size() > 1:
				page.marks.append({"path": _path(school), "color": Wizard.school_color(school)})
	_lay(page, _times, 0.0, Vector2.ZERO)
	if d.victory and d.has_meta("chapter_end") and weight != "short":
		var chapter: int = d.get_meta("chapter_end")
		var titles: Array = d.yard.get_parent().TITLES
		var leaf := Page.new()
		leaf.kind = "leaf"
		leaf.title = Loc.t(titles[chapter])
		leaf.line = closing
		leaf.rooms = d.yard.get_parent().pages(chapter)
		leaf.emblem = int((cfg("chapter_emblem") as Array)[chapter])
		leaf.tint = Color(String((cfg("chapter_hex") as Array)[chapter]))
		leaf.next = Loc.t(titles[chapter + 1]) if chapter + 1 < titles.size() else Loc.t("Academy Rector")
		leaf.times = (cfg("times") as Dictionary).leaf
		var shift: Array = cfg("leaf_shift")
		_lay(leaf, leaf.times, float(_times.press) + float(cfg("leaf_after_s")), Vector2(float(shift[0]), float(shift[1])))
	var seen: Camera3D = d.yard.magister
	_from = seen.global_transform
	_from_fov = seen.fov
	var remains: Vector3 = d.tally.last.get("at", d.player() + d.aim() * 2.0)
	if not d.victory and not d.active.is_empty() and is_instance_valid(d.active[0]):
		remains = d.active[0].pos()
	elif d.mystery and d.tally.last.is_empty():
		remains = d.mystery.focus()
	_start = seen.unproject_position(remains) if not seen.is_position_behind(remains) else _ui.get_viewport_rect().size * 0.5
	_compose(remains)


func _path(school: String) -> PackedVector2Array:
	var symbol: String = d.glyph(school)
	return GlyphShapes.build(symbol) if symbol != "" else PackedVector2Array()


func _lay(p: Page, times: Dictionary, from: float, shift: Vector2) -> void:
	var art := SubViewport.new()
	art.disable_3d = true
	art.transparent_bg = true
	art.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	art.gui_disable_input = true
	add_child(art)
	art.add_child(p)
	p.show_age(-1.0)
	sheets.append({"page": p, "art": art, "times": times, "from": from, "shift": shift, "pressed": false})


## At most three, each one read from this fight.
func _facts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if d.tally.first:
		out.append({"icon": "first", "text": Loc.t("New page in the bestiary")})
	if d.tally.spec != null:
		out.append({"icon": "spell", "text": SpellNames.of(d.tally.spec), "path": page.sigil})
	elif d.last_cast != null and d.tally.last.is_empty():
		out.append({"icon": "spell", "text": SpellNames.of(d.last_cast.spec), "path": page.sigil})
	if int(d.tally.hits) == 0 and not _fell and not d.tally.last.is_empty():
		out.append({"icon": "whole", "text": Loc.t("Not a scratch on you")})
	out.append({"icon": "time", "text": "%d:%02d" % [int(d.clock) / 60, int(d.clock) % 60]})
	return out.slice(0, 3)


## The composed view: from the side, low, the wizard and the remains together in the free part of the screen, the page in the
## rest. The turns are tried in the data's order, each to both sides, and then from farther off; the first one that sees both
## freely and has the wizard whole in frame is taken. A wizard who lies on the floor is seen from above.
func _compose(remains: Vector3) -> void:
	var c: Dictionary = cfg("camera")
	_about = d.wizard.f.torso.global_position
	var down := not _up()
	var out := remains - _about
	out.y = 0.0
	if out.length() > float(c.remains_m):
		out = out.normalized() * float(c.remains_m)
	var group := _about + out * (0.25 if down else 0.5)
	var back := _from.origin - _about
	var now := atan2(back.x, back.z)
	var size := _ui.get_viewport_rect().size
	var half := tan(deg_to_rad(float(c.fov)) * 0.5) * size.x / maxf(1.0, size.y)
	var prefs: Variant = Save.get_value("settings", {})
	var still: bool = prefs is Dictionary and prefs.get("camera_motion", "") in ["off", "reduced"]
	var near := maxf(float(c.reach_m), (out.length() * 0.5 + 0.7) / maxf(0.1, half * 0.46))
	var best := -INF
	var step := 0
	for k: float in c.back_off:
		for i in (1 if still else (c.turns_deg as Array).size()):
			for side: float in [1.0, -1.0]:
				var turn := 0.0 if still else deg_to_rad(float(c.turns_deg[i])) * side
				var way := Vector3(sin(now + turn), 0, cos(now + turn))
				var eye := group + way * near * k + Vector3.UP * (float(c.down_rise_m) if down else float(c.rise_m)) * k
				var aim := Basis.looking_at(group + Vector3.UP * float(c.aim_y_m) - eye, Vector3.UP)
				var view_at := Transform3D(aim.rotated(Vector3.UP, atan(float(c.group_x) * half)), eye)
				var score := -float(i) - (0.0 if side > 0.0 else 0.5) - step * 12.0
				for spot: Vector3 in [_about, _about + Vector3.UP * 0.6, _about + out + Vector3.UP * 0.2, group]:
					if _blocked(spot, eye):
						score -= 100.0
				score -= 60.0 * _outside(view_at, half, size.x / maxf(1.0, size.y))
				# What is left belongs in the free part too (a boss is large and far off), beside the wizard and not behind him.
				var him := _seen_x(view_at, half, _about)
				var it := _seen_x(view_at, half, remains)
				score -= 45.0 * maxf(0.0, maxf(float(c.free[0]) + 0.05 - it, it - float(c.free[2])))
				if out.length() > 0.5:
					score -= 40.0 * maxf(0.0, 0.14 - absf(it - him))
				if score > best:
					best = score
					_to = view_at
		step += 1
	lens = Camera3D.new()
	lens.name = "EndingCamera"
	lens.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	lens.cull_mask = d.yard.magister.cull_mask
	lens.near = d.yard.magister.near
	lens.far = d.yard.magister.far
	d.add_child(lens)
	lens.top_level = true
	lens.fov = _from_fov
	lens.global_transform = _from
	lens.make_current()


func _seen_x(at: Transform3D, half: float, point: Vector3) -> float:
	var p := at.affine_inverse() * point
	return 0.5 + 0.5 * p.x / (-p.z * half) if p.z < -0.2 else 3.0


## How far the wizard's body reaches out of the free part of the screen, in screens (0: he is whole in it).
func _outside(at: Transform3D, half: float, aspect: float) -> float:
	var free: Array = (cfg("camera") as Dictionary).free
	var to := at.affine_inverse()
	var over := 0.0
	for part: Node3D in d.wizard.f.parts:
		if not is_instance_valid(part) or part.get("severed") == true:
			continue
		var p := to * part.global_position
		if p.z > -0.2:
			return 9.0
		var x := 0.5 + 0.5 * p.x / (-p.z * half)
		var y := 0.5 - 0.5 * p.y / (-p.z * half / aspect)
		over = maxf(over, maxf(maxf(float(free[0]) - x, x - float(free[2])), maxf(float(free[1]) - y, y - float(free[3]))))
	return over


func _blocked(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, VoxelPart.LAYER_WORLD)
	q.hit_from_inside = false
	var hit: Dictionary = d.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _process(dt: float) -> void:
	visible = not d.guide.asking
	since += dt
	for key: Key in _held.keys():
		if not Input.is_key_pressed(key):
			_held.erase(key)
	if age < 0.0:
		if since < float(_times.beat) or d.victory and not _up() and since < float(cfg("stand_s")):
			return
		age = 0.0
		_begin()
	else:
		age += dt
	if _task >= 0 and (WorkerThreadPool.is_task_completed(_task) or age >= float(_times.ink)):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		(sheets[0].page as Page).plate = Ink.plate(get_meta("model"), cfg("plate"), cfg("folded"))
	_look()
	if _lamp != null:
		_lamp.light_energy = 3.6 * exp(-(age - _lamp_at) * 3.0)
	for sheet in sheets:
		var t: float = age - sheet.from
		if not sheet.pressed and t >= float(sheet.times.press):
			sheet.pressed = true
			_thud(sheet.page)
		(sheet.page as Page).show_age(t)
		var h := _tall() * float(cfg("page_share")) * float(cfg("page_sharp"))
		var fine := Vector2i((Page.SIZE * (h / Page.SIZE.y)).round())
		if (sheet.art as SubViewport).size != fine:
			(sheet.art as SubViewport).size = fine
			(sheet.page as Page).scale = Vector2(fine) / Page.SIZE
	_ui.queue_redraw()


## On his feet, and not standing on paper only (state "stand" is also the first instant of a fall).
func _up() -> bool:
	var f: Fighter = d.wizard.f
	return f.state == "stand" and f.torso.global_basis.y.y > float((cfg("rise") as Dictionary).upright)


## He has won, so he does not lie there: he gets up at once, as fast as one who is given a hand, with his back straight.
## (Among the pieces of what he felled the common rise can end bent double, head down.)
func _physics_process(_dt: float) -> void:
	var f: Fighter = d.wizard.f
	if _loose and (_up() or since > float(cfg("stand_s")) * 1.5):
		# Solid again, now that he stands (on top of what lies there, as any man who walks over it).
		_loose = false
		for part: RigidBody3D in _solid:
			if is_instance_valid(part) and part.get("severed") != true:
				part.collision_layer = _solid[part].x
				part.collision_mask = _solid[part].y
		f.set_standing(f.state == "stand")
	if not d.victory or age >= 0.0:
		return
	if f.state == "down":
		f.down_timer = minf(f.down_timer, 0.0)
	if f.state != "rising" and f.torso.global_basis.y.y > float((cfg("rise") as Dictionary).upright):
		return
	_fell = true
	if not _loose:
		# The pieces of what he felled do not pin him under them.
		_loose = true
		for part: RigidBody3D in f.parts + f.weapons.values():
			if is_instance_valid(part) and part.get("severed") != true:
				_solid[part] = Vector2i(part.collision_layer, part.collision_mask)
				part.collision_layer = 0
				part.collision_mask = VoxelPart.LAYER_WORLD
	if f.state == "rising" and f.rise_t > 0.25:
		# (nor does his wand, caught under a stone, nor the edge of a table: the rise itself carries him from here on)
		for part: RigidBody3D in _solid:
			if is_instance_valid(part):
				part.collision_mask = 0
	f.help_t = maxf(f.help_t, 0.1)
	var rise: Dictionary = cfg("rise")
	for part: RigidBody3D in [f.torso, f.head]:
		if not is_instance_valid(part) or part.get("severed") == true:
			continue
		var way := Quaternion(part.global_basis.y.normalized(), Vector3.UP)
		var angle := way.get_angle()
		if angle > 0.05:
			part.angular_velocity = part.angular_velocity.lerp(way.get_axis().normalized() * minf(angle * float(rise.back_rate), float(rise.back_max)), float(rise.back_share))


## May this key act now? Not in the first instant, and not one that was already down when the last blow landed.
func takes(key: Key) -> bool:
	return since >= float(cfg("arm_s")) and not _held.has(key)


## Space or a click: the drawing on top is finished at once. Enter goes on without waiting for any of it.
func _input(event: InputEvent) -> void:
	var tap: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
		or event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE
	if tap and visible and since >= float(cfg("arm_s")) and not _held.has(KEY_SPACE):
		rush()


func rush() -> void:
	if age < 0.0:
		since = INF
		_process(0.0)
	for sheet in sheets:
		var whole := float(sheet.from) + (float(sheet.times.press) if float(sheet.times.press) < 100.0 else float(sheet.times.line)) + 0.3
		if age < whole:
			age = whole
			return


## Round the wizard, never through him: angle, distance and height each ease from the player's own eye to the composed view.
func _look() -> void:
	var k := clampf((age - float(_times.camera)) / float(_times.turn), 0.0, 1.0)
	k = k * k * k * (k * (k * 6.0 - 15.0) + 10.0)
	var a := _from.origin - _about
	var b := _to.origin - _about
	var from := atan2(a.x, a.z)
	var angle := from + wrapf(atan2(b.x, b.z) - from, -PI, PI) * k
	var reach := lerpf(Vector2(a.x, a.z).length(), Vector2(b.x, b.z).length(), k)
	# (a slow drift keeps the held view alive)
	angle += 0.012 * maxf(0.0, age - 1.4) / (1.0 + 0.15 * maxf(0.0, age - 1.4))
	var eye := _about + Vector3(sin(angle) * reach, lerpf(a.y, b.y, k), cos(angle) * reach)
	var turn := Basis(Quaternion(_from.basis.orthonormalized()).slerp(Quaternion(_to.basis.orthonormalized()), k))
	lens.global_transform = Transform3D(turn, eye)
	lens.fov = lerpf(_from_fov, float((cfg("camera") as Dictionary).fov), k)


func _thud(p: Page) -> void:
	var at := lens.global_position - lens.global_basis.z * 1.5
	var bank := SoundDirector.current
	var large := p.kind in ["boss", "leaf"]
	if bank != null:
		bank.play("world.wood_hit", at, "ending", 0.0 if large else -3.0)
		var own := "spell.%s.impact" % _school
		bank.play("spell.placeholder.impact" if SoundBank.event(own).is_empty() else own, at, "ending", -11.0 if large else -15.0)
		if p.kind == "leaf":
			bank.play("world.market_bell", at, "ending", -10.0)
	if _lamp == null:
		_lamp = OmniLight3D.new()
		_lamp.omni_range = 5.0
		_lamp.shadow_enabled = false
		d.add_child(_lamp)
		_lamp.top_level = true
	_lamp_at = age
	_lamp.light_color = p.tint
	_lamp.global_position = _about + (lens.global_position - _about).normalized() * 1.5 + lens.global_basis.x * 0.9 + Vector3.UP * 0.4


# ------------------------------------------------------------------------------------------------ the sheet

## The height everything is measured by: the screen's, but no more than its width allows a page beside the wizard.
func _tall() -> float:
	var size := _ui.get_viewport_rect().size
	return minf(size.y, size.x * float(cfg("tall_share")))


## Where a flying page is now: its middle on the screen, its height, how far it is still rolled up (1: a scroll) and turned.
func pose(sheet: Dictionary) -> Dictionary:
	var size := _ui.size
	var t: float = age - sheet.from
	var k := clampf((t - float(sheet.times.page)) / float(sheet.times.fly), 0.0, 1.0)
	var ease_k := 1.0 - pow(1.0 - k, 3.0)
	var at: Array = cfg("page_at")
	var home := size * (Vector2(float(at[0]), float(at[1])) + (sheet.shift as Vector2))
	var mid := _start.lerp(home, ease_k) + Vector2(0, -size.y * 0.16 * sin(k * PI) * (1.0 - k))
	# (a page lying under gives a little when the next one is sealed on it)
	var knock := 0.0
	for one in sheets:
		var hit: float = age - one.from - float(one.times.press)
		if hit >= 0.0 and one.from >= sheet.from:
			knock += exp(-hit * 11.0) * sin(hit * 34.0)
	var idle := sin(age * 1.3) * 0.004
	var first: bool = sheet == sheets[0]
	return {"at": mid + Vector2(0, knock * 9.0), "h": _tall() * float(cfg("page_share")) * lerpf(0.02, 1.0, ease_k),
		"roll": 1.0 - smoothstep(0.3, 1.0, k), "lean": deg_to_rad(float(cfg("page_tilt_deg"))) * (1.0 if first else -0.55) * (1.0 + 3.0 * (1.0 - ease_k)) + knock * 0.012 + idle,
		"turn": -0.16 + 1.1 * (1.0 - ease_k) + idle * 2.0, "k": k}


## The page is a real sheet: rolled up it is a scroll, open it keeps a slight bow, and the light falls on it as it bends.
func _sheet(now: Dictionary) -> Dictionary:
	var h: float = now.h
	var w := h * Page.SIZE.x / Page.SIZE.y
	var curl := 0.32 + 6.2 * float(now.roll)
	var spin := Basis(Vector3.FORWARD, -float(now.lean)) * Basis(Vector3.UP, float(now.turn))
	var points: PackedVector2Array = []
	var uvs: PackedVector2Array = []
	var tones: PackedColorArray = []
	var deep: Array[Vector2] = []
	var lamp := Vector3(-0.42, -0.5, 0.76).normalized()
	for j in ROWS + 1:
		var v := float(j) / ROWS
		var bend := (v - 0.5) * curl
		var row_z := 0.0
		for i in COLS + 1:
			var u := float(i) / COLS
			var p := spin * Vector3((u - 0.5) * w, sin(bend) / curl * h, (1.0 - cos(bend)) / curl * h)
			var n := spin * Vector3(0, -sin(bend), cos(bend))
			var k := 2.6 * h / (2.6 * h - p.z)
			points.append((now.at as Vector2) + Vector2(p.x, p.y) * k)
			uvs.append(Vector2(u, v))
			# The outside of the roll is the back of the sheet: lit as any paper, a shade browner.
			var behind := n.z < 0.0
			var lit := clampf(0.42 + 0.66 * absf(n.dot(lamp)), 0.0, 1.06) * (0.86 if behind else 1.0)
			tones.append(Color(lit, lit * (0.93 if behind else 0.985), lit * (0.80 if behind else 0.95)))
			row_z += p.z
		deep.append(Vector2(row_z, j))
	return {"points": points, "uvs": uvs, "tones": tones, "deep": deep}


## The open pages' box on the screen (tests: it never lies over the wizard).
func page_box() -> Rect2:
	var box := Rect2()
	for one in sheets:
		for p: Vector2 in _sheet(pose(one)).points:
			box = Rect2(p, Vector2.ZERO) if box == Rect2() else box.expand(p)
	return box


func _paint() -> void:
	on_screen.clear()
	for one in sheets:
		if age - float(one.from) > float(one.times.page):
			_paint_sheet(one)
			on_screen.append_array((one.page as Page).on_screen)
	if age >= float(_times.keys):
		_keys()


func _paint_sheet(one: Dictionary) -> void:
	var now := pose(one)
	var sheet := _sheet(now)
	var deep: Array[Vector2] = sheet.deep
	var order := range(ROWS)
	order.sort_custom(func(a: int, b: int) -> bool: return deep[a].x + deep[a+1].x < deep[b].x + deep[b+1].x)
	var indices: PackedInt32Array = []
	for j: int in order:
		for i in COLS:
			var a := j * (COLS + 1) + i
			indices.append_array([a, a + 1, a + COLS + 2, a, a + COLS + 2, a + COLS + 1])
	var points: PackedVector2Array = sheet.points
	var item := _ui.get_canvas_item()
	var open := 1.0 - float(now.roll)
	for step in 4:
		var shade: PackedVector2Array = []
		var mid: Vector2 = now.at
		for p in points:
			shade.append(mid + (p - mid) * (0.985 + 0.012 * step) + Vector2(9, 15) * open)
		RenderingServer.canvas_item_add_triangle_array(item, indices, shade, PackedColorArray([Color(0.01, 0.01, 0.03, 0.13 * open)]))
	RenderingServer.canvas_item_add_triangle_array(item, indices, points, sheet.tones, sheet.uvs, PackedInt32Array(), PackedFloat32Array(),
			(one.art as SubViewport).get_texture().get_rid())


## Each choice once, small, under the page.
func _keys() -> void:
	var size := _ui.size
	var k := _tall() / 900.0
	var at: Array = cfg("page_at")
	var mid := size.x * float(at[0])
	# (from the middle of the page down)
	var row := func(share: float) -> float: return size.y * float(at[1]) + _tall() * (share - float(at[1]))
	var a := clampf((age - float(_times.keys)) / 0.12 + 0.4, 0.0, 1.0)
	var width := 600.0 * k
	var x := mid - width * 0.5
	var small := Color("e9ddc4", a * 0.86)
	var course: bool = d.has_meta("course_step")
	var first: String = view.result_action(course, d.get_meta("course_step", 1), d.get_meta("course_total", 1)) if course else "PgDn   ·   " + view.word("Next")
	if course and d.victory and d.has_meta("margin_school"):
		var glyph := String(d.get_meta("margin_school"))
		first += "       G  ·  " + (Loc.t("Learn %s") % Loc.t(glyph.capitalize()))
	_line(first, Vector2(x, row.call(0.912)), 24 * k, Color("f2d79a", a), width)
	var y := 0.947
	if d.victory and d.has_meta("chapter_duel"):
		var more: String = ChapterDuel.caption(d.get_meta("chapter_duel"))
		if d.has_meta("casual_hall"):
			more += "          P  ·  " + Loc.t("Casual duel")
		_line(more, Vector2(x, row.call(y)), 18 * k, Color("90dccc", a), width)
		y = 0.975
	elif d.guide.offers():
		_line("Tab   ·   " + Loc.t("Hold for a hint"), Vector2(x, row.call(y)), 18 * k, Color("90dccc", a), width)
		y = 0.975
	_line(("Home   ·   " + view.word("Retry") + "          " if (d.victory and not d.get_meta("one_way", false)) or not course else "") + ("Esc" if course else "B") + "   ·   " + view.word("Return"), Vector2(x, row.call(y)), 18 * k, small, width)


func _line(text: String, at: Vector2, px: float, tint: Color, width: float) -> void:
	on_screen.append(text)
	var face := HubFonts.face(false)
	var size := HubFonts.size_for(px)
	var wide := face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if wide > width:
		size = floori(size * width / wide)
	_ui.draw_string_outline(face, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, 6, Color(0.02, 0.03, 0.07, 0.62 * tint.a))
	_ui.draw_string(face, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, tint)

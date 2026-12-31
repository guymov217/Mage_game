extends Control
## The compass at the top of the screen (docs/tech/academy_guidance.md): which way the next task is, what it is and how far, and
## the words of whoever is speaking, over their head. It is there only in the academy, and only while there is a task (Guy, 25
## December): after the story it is gone, until the player picks somewhere to go. Where it is, and the way there, are academy_guide.gd's.
const Lesson = preload("res://scripts/ordan/hub/lesson_panel.gd")
const Path := preload("res://scripts/ordan/hub/academy_path.gd")
const Ink := preload("res://scripts/ordan/hub/academy_map_ink.gd")
const LAST := "guide_last"          # the step shown last, so a finished one can be ticked off
const TOP := 18.0
const PAD := 15.0
const HIGH := 82.0                  # the compass and its two lines
const HALF := 230.0                 # half the compass (px at 1400 wide)
const VIEW := 80.0                  # and the degrees it holds to either side
const TICK := 15
const BESIDE := 0.8                 # a bubble hangs to the left of its speaker, who stays in view
const WRAP := 330.0                 # the widest line of a bubble
# Story contacts can also be requested directly from Chapters. They use the
# existing map route, so the HUD and in-world guide share one destination.
const Course = Lesson.Course
const Exam = Path.Exam
const KEY := Lesson.KEY
const PUPILS := Lesson.PUPILS
const HOSTS := Path.GIVERS
const Trail = preload("res://scripts/ordan/hub/campus_path.gd")
# The strip is anchored to the center of the screen, with room for its
# arrow on either end. Use its real bounds for other HUD elements.
const CARD := Rect2(-HALF-26.0,TOP-1.0,(HALF+26.0)*2.0,HIGH+5.0)
var corner: Vector2:
	get: return Vector2(size.x * 0.5, 0.0)
var scale_ui: float:
	get: return _k
var chapter := -1
var story_station := -1
var destination: HubSpot
var trail: Trail
var session: Node
var target := -1                    # a class the player picked in the journal (its table), or -1
var elapsed := 0.0
var shown := ""                     # the step on the line
var done_title := ""                # a step just finished: its title with a check
var said_box := Rect2()             # what somebody is saying, on the screen (nothing: no area)
var _since := 0.0
var _led := true
var _k := 1.0


static func contact(station: int) -> String:
	return Loc.t("Talk to %s") % Path.who_at(station)


static func saved_seals() -> int:
	return Lesson.saved_seals()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if is_instance_valid(session):
		follow(-1)


func _world() -> Node3D:
	return session.guide if session != null and is_instance_valid(session.guide) else null


func _process(dt: float) -> void:
	var world := _world()
	var active: bool = world != null and world.active() and not session._busy and not session.ui.paused \
		and session.card_for == null and not world.hub.in_yard()
	visible = active and ((world.led and world.way.size() >= 2) or done_title != "")
	if is_instance_valid(trail):
		trail.visible = visible and is_instance_valid(destination) and session.focus != destination \
			and (target >= 0 or story_at(story_station))
	if not active:
		return
	elapsed += dt
	_since += dt
	if world.led != _led:
		_led = world.led
		_since = 0.0
	var id := String(world.step.get("id", ""))
	if id != shown:
		shown = id
		_since = 0.0
		var last := String(Save.get_value(LAST, ""))
		var before := Path.find(last) if last != "" and last != id else {}
		# A finished step is ticked off while the player is led, and so is the chapter that ends it.
		var hand_over: bool = before.get("id", "") == "chapter_0"
		done_title = String(before.title) if before.get("done", false) and (world.led or hand_over) else ""
		if id != "" and last != id and not world.step.get("picked", false):
			Save.set_value(LAST, id)
		if done_title != "":
			Sfx.ui("tick", 0.36)
	if done_title != "" and _since > Tuning.f("guide.check_s"):
		done_title = ""
		_since = 0.0
	queue_redraw()


func follow(subject: int) -> void:
	target = -1
	chapter = Course.resume_chapter()
	story_station = -1 if Exam.complete() else HOSTS[chapter]
	destination = null
	var hub := session.scene as AcademyHub
	if hub == null:
		return
	if subject >= 0 and subject < Lesson.SUBJECTS.size():
		# Pick once. The student does not change when the player turns a corner.
		var best := INF
		for i in hub.study_spots.size():
			if Lesson.Life.school_at(i) != Lesson.SUBJECTS[subject]:
				continue
			var dist := hub.player_pos().distance_squared_to(hub.study_spots[i].global_position)
			if dist < best:
				target = i
				best = dist
	var station := target if target >= 0 else story_station
	if station == Path.LIO:
		destination = hub.astronomy_spot
	elif station >= 0 and station < hub.study_spots.size():
		destination = hub.study_spots[station]
	elif Exam.complete() and not Exam.graduated():
		for spot: HubSpot in hub.spots:
			if spot.verb == "Academy Rector":
				destination = spot
				break
	if _world() != null and hub.wizard != null:
		_world().refresh()


## Chapters can request a pupil for the next unread chapter directly.
## Walking away restores the usual route.
func follow_story() -> void:
	follow(-1)
	var world := _world()
	if world == null:
		return
	# Lio is the stargazer, not a table. Use his chapter offer on the
	# ordinary route, clearing any previous person picked on the map.
	if story_station == Path.LIO or story_station == -1 or not is_instance_valid(destination):
		world.lead()
		return
	var p := destination.global_position
	world.visit({"id": "story_host_%d" % story_station, "person": true, "station": story_station,
		"name": Path.who_at(story_station), "line": Course.TITLES[chapter], "goal": Vector2(p.x, -p.z)})


func story_at(station: int) -> bool:
	if target >= 0 or station < 0 or station != story_station or _world() == null:
		return false
	return _world().step.get("place_id", "") == "story_host_%d" % station


## The line's words: [title, who and where].
func words() -> Array[String]:
	var world := _world()
	if world == null or world.step.is_empty():
		return ["", ""]
	var step: Dictionary = world.step
	var parts: Array[String] = []
	for part: String in [String(step.who), String(step.place)]:
		if part != "":
			parts.append(Loc.t(part))
	if story_at(story_station):
		return [Loc.t(String(step.title)), contact(story_station)]
	return [Loc.t(String(step.title)), "   ·   ".join(parts)]


func _draw() -> void:
	var world := _world()
	if world == null or not visible:
		return
	_k = minf(size.x / 1400.0, size.y / 790.0)
	if _k <= 0.0:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * _k)
	_compass(world)
	_words(world)
	_bubble(world)


## How far to the right of straight ahead the next task lies (degrees, -180..180).
func bearing(world: Node3D) -> float:
	var cam: Camera3D = world.hub.magister
	var to: Vector3 = world.toward - world.hub.player_pos()
	var ahead := -cam.global_basis.z
	return rad_to_deg(Vector2(ahead.x, ahead.z).angle_to(Vector2(to.x, to.z)))


## Where a direction is on the strip, and how clear it is there: it thins out toward the ends.
func _on_strip(degrees: float) -> Vector2:
	var u := degrees / VIEW
	return Vector2(u * HALF, 1.0 - smoothstep(0.62, 1.0, absf(u)))


func _compass(world: Node3D) -> void:
	if world.way.size() < 2 or not world.led or not is_instance_valid(world.hub.magister):
		return
	var mid := corner / _k + Vector2(0.0, TOP + 14.0)
	var none := Color(Lesson.INK, 0.0)
	var full := Color(Lesson.INK, 0.78)
	# A soft shade behind all of it: the words are read over a lit rose window as over the night.
	for side: float in [-1.0, 1.0]:
		var veil := Color(Lesson.INK, 0.62)
		draw_polygon(PackedVector2Array([Vector2(mid.x, mid.y + 14), Vector2(mid.x + side * 230.0, mid.y + 14), Vector2(mid.x + side * 190.0, TOP + HIGH + 4), Vector2(mid.x, TOP + HIGH + 4)]),
			PackedColorArray([veil, none, none, veil]))
	for side: float in [-1.0, 1.0]:
		var x0 := mid.x
		var x1 := mid.x + side * HALF * 0.55
		var x2 := mid.x + side * (HALF + 26.0)
		for q: Array in [[x0, x1, full, full], [x1, x2, full, none]]:
			draw_polygon(PackedVector2Array([Vector2(q[0], mid.y - 13), Vector2(q[1], mid.y - 13), Vector2(q[1], mid.y + 13), Vector2(q[0], mid.y + 13)]),
				PackedColorArray([q[2], q[3], q[3], q[2]]))
			draw_polygon(PackedVector2Array([Vector2(q[0], mid.y + 13), Vector2(q[1], mid.y + 13), Vector2(q[1], mid.y + 14.5), Vector2(q[0], mid.y + 14.5)]),
				PackedColorArray([Color(Lesson.GOLD, q[2].a * 0.7), Color(Lesson.GOLD, q[3].a * 0.7), Color(Lesson.GOLD, q[3].a * 0.7), Color(Lesson.GOLD, q[2].a * 0.7)]))
	# The ticks belong to the academy, not to the screen: they pass by as he turns.
	var ahead: Vector3 = -world.hub.magister.global_basis.z
	var yaw := rad_to_deg(atan2(ahead.x, -ahead.z))
	for d in range(0, 360, TICK):
		var off := wrapf(d - yaw, -180.0, 180.0)
		if absf(off) >= VIEW:
			continue
		var p := _on_strip(off)
		var tall := 8.0 if d % 90 == 0 else (5.5 if d % 45 == 0 else 3.0)
		draw_line(mid + Vector2(p.x, 9.0), mid + Vector2(p.x, 9.0 - tall * 1.6), Color(Lesson.PAPER, p.y * (0.75 if d % 45 == 0 else 0.4)), 1.6, true)
	draw_colored_polygon(PackedVector2Array([mid + Vector2(-6, -15), mid + Vector2(6, -15), mid + Vector2(0, -8)]), Lesson.PAPER)
	var way := bearing(world)
	var ink := Ink.new()
	ink.on = self
	if absf(way) < VIEW * 0.92:
		ink.goal(mid + Vector2(_on_strip(way).x, -1.0), 11.0)
		return
	# Out of the strip: it waits at the end he should turn to.
	var side := signf(way)
	var end := mid + Vector2(side * (HALF - 4.0), -1.0)
	var nudge := Vector2(side * 2.5 * sin(elapsed * 4.0), 0)
	ink.goal(end, 11.0)
	for w: Array in [[6.0, Color(Lesson.INK, 0.85)], [3.0, Lesson.GOLD]]:
		draw_polyline(PackedVector2Array([end + nudge + Vector2(side * 17, -8), end + nudge + Vector2(side * 25, 0), end + nudge + Vector2(side * 17, 8)]), w[1], w[0], true)


func _line(face: Font, y: float, text: String, px: int, tint: Color, shift := 0.0) -> float:
	var w := face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := Vector2(size.x / _k * 0.5 - w * 0.5 + shift, y)
	draw_string_outline(face, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 7, Color(Lesson.INK, 0.85 * tint.a))
	draw_string(face, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
	return at.x + w


func _words(world: Node3D) -> void:
	var bold := HubFonts.face(true)
	var face := HubFonts.face()
	if done_title != "":
		var name_ := Loc.t(done_title)
		_line(bold, TOP + 54, name_, 22, Lesson.MINT, 14.0)
		var c := Vector2(size.x / _k * 0.5 - bold.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x * 0.5 - 12.0, TOP + 47)
		draw_polyline(PackedVector2Array([c + Vector2(-8, 0), c + Vector2(-2, 6), c + Vector2(9, -7)]), Lesson.MINT, 3.2, true)
		return
	var text := words()
	if text[0] == "" or world.way.size() < 2 or not world.led:
		return
	var hold := Tuning.f("guide.line_bright_s")
	var light := lerpf(1.0, Tuning.f("guide.line_dim"), smoothstep(hold, hold + 1.5, _since))
	_line(bold, TOP + 52, text[0], 22, Color(Lesson.PAPER, light))
	var under := text[1] + ("   ·   " if text[1] != "" else "") + "%d m" % roundi(world.left())
	var cap := 'F4'
	if session.ui.pad:
		var hub := session.scene as AcademyHub
		cap = 'Y' if hub != null and not hub.in_yard() and hub.queued.is_empty() and not hub.found and not hub.book_open else ""
	var end := _line(face, TOP + 74, under, 17, Color(Lesson.PAPER, 0.85 * light), -19.0 if cap != "" else 0.0)
	if cap != "":
		var box := Rect2(end + 10.0, TOP + 59, 28, 20)
		draw_rect(box, Color(Lesson.INK, 0.6 * light))
		draw_rect(box, Color(Lesson.PAPER, 0.45 * light), false, 1.2)
		draw_string(face, box.position + Vector2(0, 15), cap, HORIZONTAL_ALIGNMENT_CENTER, 28, 14, Color(Lesson.PAPER, 0.85 * light))


## Who speaks says it over their own head, never in the middle of the view.
func _bubble(world: Node3D) -> void:
	var cam: Camera3D = world.hub.magister
	said_box = Rect2()
	if world.said == "" or not is_instance_valid(cam) or cam.is_position_behind(world.said_at):
		return
	var area := size / _k
	var px := HubFonts.size_for(Tuning.f("guide.bubble_px"))
	var face := HubFonts.face()
	var bold := HubFonts.face(true)
	var flat := face.get_string_size(world.said, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var w := maxf(minf(flat + 2.0, WRAP), bold.get_string_size(world.said_by, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x)
	var tall := face.get_multiline_string_size(world.said, HORIZONTAL_ALIGNMENT_LEFT, w, px).y
	var box := Vector2(w + PAD * 2.0, tall + 42.0)
	var mouth := cam.unproject_position(world.said_at) / _k
	var bubble_corner := Vector2(clampf(mouth.x - box.x * BESIDE, 24.0, area.x - box.x - 24.0), clampf(mouth.y - box.y - 16.0, TOP + HIGH + 14.0, area.y - box.y - 120.0))
	said_box = Rect2(bubble_corner * _k, box * _k)
	draw_rect(Rect2(bubble_corner + Vector2(0, 4), box), Color("04051266"))
	draw_rect(Rect2(bubble_corner, box), Color(Lesson.INK, 0.93))
	draw_rect(Rect2(bubble_corner, box), Color("a08053"), false, 1.3, true)
	if mouth.x > bubble_corner.x + 14.0 and mouth.x < bubble_corner.x + box.x - 14.0 and mouth.y > bubble_corner.y + box.y:
		var root := Vector2(mouth.x, bubble_corner.y + box.y)
		draw_colored_polygon(PackedVector2Array([root + Vector2(-9, -1), root + Vector2(9, -1), root + Vector2(0, 12)]), Color("a08053"))
	draw_string(bold, bubble_corner + Vector2(PAD, 24), world.said_by, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Lesson.GOLD)
	draw_multiline_string(face, bubble_corner + Vector2(PAD, 30 + face.get_ascent(px)), world.said, HORIZONTAL_ALIGNMENT_LEFT, w, px, -1, Lesson.PAPER)

extends "res://scripts/ordan/hub/lesson_panel.gd"
## Exactly one active destination. A selected class temporarily takes the
## place of the story. No extra tasks or progress flags gate a chapter.
const Exam = preload("res://scripts/ordan/hub/exam_board.gd")
const Trail = preload("res://scripts/ordan/hub/campus_path.gd")
const HOSTS := [0,2,3,1,4,5,6,7]
const CARD := Rect2(24,24,340,108)
var session: Node
var target := -1
var chapter := -1
var intro := false
var story_station := -1
var destination: HubSpot
var trail: Trail
var _cooldown := 0.0


static func contact(station: int) -> String:
	return Loc.t("Talk to %s") % String(PUPILS[station]).capitalize()


func _ready() -> void:
	super._ready()
	follow(-1)


func follow(subject: int) -> void:
	target = -1
	chapter = Course.resume_chapter()
	intro = subject < 0 and Course.story_completed() == 0
	story_station = -1 if Exam.complete() else HOSTS[chapter]
	destination = null
	_cooldown = 0.0
	var hub := session.scene as AcademyHub
	if hub == null:
		return
	if subject >= 0 and subject < SUBJECTS.size():
		# Pick once. The student does not change when the player turns a corner.
		var best := INF
		for i in hub.study_spots.size():
			if Life.school_at(i) != SUBJECTS[subject]:
				continue
			var dist := hub.player_pos().distance_squared_to(hub.study_spots[i].global_position)
			if dist < best:
				target = i
				best = dist
	var station := target if target >= 0 else story_station
	if station >= 0 and station < hub.study_spots.size():
		destination = hub.study_spots[station]
	elif Exam.complete() and not Exam.graduated():
		for spot: HubSpot in hub.spots:
			if spot.verb == "Academy Rector":
				destination = spot
				break


func _process(dt: float) -> void:
	var active: bool = is_instance_valid(session) and session.state == "hub" and not session._busy \
		and session.overlay == null and not session.ui.paused and session.ui.book == null \
		and session.card_for == null and is_instance_valid(destination) and not session.guide_hidden \
		and session.scene is AcademyHub and session.scene.queued == "" and not session.scene.in_yard()
	visible = active
	if is_instance_valid(trail):
		trail.visible = active and session.focus != destination
	if not active:
		return
	if not session.headless and session.focus != destination:
		if not is_instance_valid(trail):
			trail = Trail.new()
			session.scene.add_child(trail)
		_cooldown -= dt
		if _cooldown <= 0.0:
			_cooldown = 0.17
			trail.refresh(session.scene,destination)
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(session) or not is_instance_valid(destination) or not session.scene is AcademyHub:
		return
	var hub := session.scene as AcademyHub
	var cam := hub.magister
	if not is_instance_valid(cam) or size.x <= 0 or size.y <= 0:
		return
	begin()
	var station := target if target >= 0 else story_station
	var label := Loc.t("Story")
	var title := Loc.t("Academy Rector")
	var action := Loc.t("The Great Hall")
	if station >= 0:
		title = contact(station)
		if target >= 0:
			label = Loc.t("Classes")
			action = Loc.t(Life.school_at(station).capitalize())
		else:
			label += "    /    " + Loc.t("Chapter %d") % (chapter+1)
			action = Loc.t(Course.TITLES[chapter])
	var there: bool = session.focus == destination
	var meters := roundi(hub.player_pos().distance_to(destination.global_position))
	plate(CARD,INK,GOLD)
	line(label,Vector2(41,52),226,17,GOLD,true)
	line("F4",Vector2(305,52),45,17,DIM,true,true)
	line(title,Vector2(41,87),306,27,PAPER,true)
	line(action,Vector2(41,115),232,19,DIM)
	var indicator := ("A" if session.ui.pad else "E") if there else str(meters)+" m"
	line(indicator,Vector2(285,115),65,19,MINT,true,true)

	# Remain on the screen edge when the player is facing the wrong way.
	# Never cover the interaction prompt, hero card or the aiming point.
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*scale_ui)
	var area := size/scale_ui
	var at := destination.global_position + Vector3.UP*1.08
	var arrow := Vector2.ZERO
	var star: Vector2
	if cam.is_position_behind(at):
		arrow = Vector2.RIGHT if cam.to_local(at).x >= 0 else Vector2.LEFT
		star = Vector2(area.x-42 if arrow.x>0 else 42.0,area.y*0.5)
	else:
		var pos := cam.unproject_position(at)/scale_ui
		star = pos.clamp(Vector2(42,42),area-Vector2(42,104))
		if pos != star:
			arrow = (pos-star).normalized()
	if star.x < corner.x/scale_ui+391 and star.y < corner.y/scale_ui+158:
		star.y = corner.y/scale_ui+158
	var prompt: Control = session.ui.prompt
	if is_instance_valid(prompt):
		var occupied := prompt.get_global_rect().grow(26.0*scale_ui)
		if occupied.has_point(star*scale_ui):
			star.y = maxf(42.0,occupied.position.y/scale_ui)
	if star.distance_to(area*0.5)<40:
		star.y = area.y*0.5-44
	draw_circle(star,18,INK)
	draw_arc(star,18.0,0,TAU,28,GOLD,1.3,true)
	if arrow != Vector2.ZERO:
		var side := arrow.orthogonal()*7.0
		draw_polyline(PackedVector2Array([star+side-arrow*3,star+arrow*6,star-side-arrow*3]),GOLD,3,true)
	else:
		var points := PackedVector2Array()
		for i in 8:
			points.append(star+Vector2.UP.rotated(TAU*i/8.0)*(13 if i%2==0 else 4))
		draw_colored_polygon(points,GOLD)

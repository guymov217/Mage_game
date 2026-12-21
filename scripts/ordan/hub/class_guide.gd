extends Control
## One quiet marker, only for a tracked class. No labels on every pupil.
const Lesson = preload("res://scripts/ordan/hub/lesson_panel.gd")
var session: Node
var target := -1
var elapsed := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(dt: float) -> void:
	var active: bool = session != null and session.state == "hub" and not session._busy and session.overlay == null and not session.ui.paused and session.ui.book == null and session.scene != null and session.scene.queued == "" and not session.scene.in_yard()
	visible = active and target >= 0
	if visible:
		elapsed += dt
		queue_redraw()


func follow(subject: int) -> void:
	target = -1
	var hub := session.scene as AcademyHub
	if subject < 0 or subject >= Lesson.SUBJECTS.size() or hub == null:
		return
	# Pick once. The student does not change when the player turns a corner.
	var best := INF
	for i in hub.study_spots.size():
		if Lesson.Life.school_at(i) != Lesson.SUBJECTS[subject]:
			continue
		var dist := hub.player_pos().distance_squared_to(hub.study_spots[i].global_position)
		if dist < best:
			target = i
			best = dist


func _draw() -> void:
	if not is_instance_valid(session) or session.state != "hub" or session.overlay != null:
		return
	var hub := session.scene as AcademyHub
	if not is_instance_valid(hub) or not is_instance_valid(hub.magister):
		return
	var k := minf(size.x/1400.,size.y/790.)
	if k <= 0:
		return
	var area := size/k
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE*k)
	var face := HubFonts.face(true)
	var header := 'F4     '+Loc.t("Class journal")
	var width := maxf(170.0,face.get_string_size(header,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+34.0)
	draw_rect(Rect2(23,23,width,42),Lesson.INK)
	draw_rect(Rect2(23,23,3,42),Lesson.GOLD)
	draw_string(face,Vector2(40,51),header,HORIZONTAL_ALIGNMENT_LEFT,-1,20,Lesson.GOLD)
	if target < 0 or target >= hub.study_spots.size():
		return
	var cam := hub.magister
	var group := hub.study_spots[target]
	var at := group.global_position + Vector3.UP*1.18
	var point := cam.unproject_position(at)/k
	var lo := Vector2(118,119)
	var hi := area-Vector2(118,104)
	var heading := 0
	if cam.is_position_behind(at):
		heading = 1 if cam.to_local(at).x >= 0 else -1
		point = Vector2(hi.x if heading > 0 else lo.x,area.y*0.5)
	elif point.x < lo.x or point.x > hi.x:
		heading = -1 if point.x < lo.x else 1
	point = point.clamp(lo,hi)
	var ext := Vector2(103,19)
	draw_rect(Rect2(point-ext,ext*2),Lesson.INK)
	var meters := roundi(hub.player_pos().distance_to(group.global_position))
	var school := Loc.t(Lesson.Life.school_at(target).capitalize())
	var caption := school+"   "+str(meters)+" m"
	var font_size := mini(20, floori(3700.0/maxf(1.0,face.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x)))
	draw_string(face,point+Vector2(-100,7),caption,HORIZONTAL_ALIGNMENT_CENTER,200,font_size,Lesson.PAPER)
	var star := point+Vector2(0,37+3*sin(elapsed*3))
	if heading != 0:
		star = point+Vector2(heading*(79+3*sin(elapsed*3)),37)
		draw_polyline(PackedVector2Array([star+Vector2(0,-7),star+Vector2(heading*8,0),star+Vector2(0,7)]),Lesson.GOLD,3,true)
	else:
		var points := PackedVector2Array()
		for i in 8:
			points.append(star+Vector2.UP.rotated(TAU*i/8.0)*(15 if i%2 == 0 else 5))
		draw_colored_polygon(points,Lesson.GOLD)

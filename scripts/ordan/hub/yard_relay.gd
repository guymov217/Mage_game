extends Node3D
## The practice-yard pupils watch the *existing* practice shot and the prop
## it actually struck. No second ray, hit box, spell modifier or score save.
const Art := preload("res://scripts/ordan/hub/yard_relay_art.gd")
# Map anchors, not references to a particular incarnation of a Breakable.
# The first course has three clear lines from the usual yard arrival.
const STOPS := [
	Vector3(-22.5,0,11), Vector3(-25,0,15.5), Vector3(-28.5,0,11.5),
	Vector3(-31,0,18), Vector3(-21,0,19.5), Vector3(-36.5,0,9), Vector3(-36.5,0,14)]
const ROUTES := [[0,1,5],[2,4,6],[3,0,6]]
const FINALE := 4.75
const RESET := 1.35

var records: Dictionary = {}
var route := 0
var mark := -1
var lit: Array[int] = []
var ink: Array[Color] = []
var witness: Art
var still := false
var _inside := false
var _away := RESET
var _festival := 0.0
var _age := 0.0
var _last_hit := Vector3.ZERO
var _since_hit := 30.0
var _next_view := -1.0
var _welcome := 0.0


func setup(repair: HubRepair) -> void:
	for r: HubRepair.Rec in repair.recs:
		if r.zone!="yard" or r.model not in ["hub_dummy","hub_target"]:
			continue
		var index := STOPS.find(r.xform.origin)
		if index>=0:
			records[index] = r
	repair.repaired.connect(_repaired)
	_select()
	set_process(false)


func decorate(cube: BoxMesh, stamps: int, reduced: bool) -> void:
	add_to_group(&"ordan_motion_preferences")
	still = reduced
	witness = Art.new()
	add_child(witness)
	witness.build(cube,stamps)
	set_process(true)


func set_motion_preference(mode: String) -> void:
	still = mode in ["reduced","off"]
	_next_view = -1.0


func _up(i: int) -> bool:
	var r: HubRepair.Rec = records.get(i)
	return r!=null and is_instance_valid(r.b) and not r.b.broken and not r.b.is_queued_for_deletion()


func _repaired(_prop: Breakable) -> void:
	if mark<0 and _festival<=0.0:
		_select()


func _select() -> void:
	mark = -1
	_next_view = -1.0
	if lit.size()>=3:
		return
	var wanted: int = ROUTES[route][lit.size()]
	# Ordinary practice may already have broken the next target. Preserve
	# earned lanterns and prefer another intact prop of the same shape.
	var nearest := INF
	for i in STOPS.size():
		if i in lit or not _up(i):
			continue
		var distance: float = STOPS[wanted].distance_to(STOPS[i])
		if (i<5)!=(wanted<5):
			distance += 30.0
		if distance<nearest:
			mark = i
			nearest = distance


func _start(course: int) -> void:
	route = course
	_festival = 0.0
	_since_hit = 30.0
	lit.clear()
	ink.clear()
	_select()


func contact(prop: Breakable, at: Vector3, colour: Color) -> void:
	# Only the recognizer-driven route in AcademyHub connects this signal.
	# prop may have broken in the very blow that earned the lantern.
	if mark<0 or not get_parent().in_yard():
		return
	var r: HubRepair.Rec = records[mark]
	if r.b!=prop:
		return
	lit.append(mark)
	ink.append(colour)
	_last_hit = at
	_since_hit = 0.0
	if lit.size()==3:
		_festival = FINALE
	_select()
	if witness and DisplayServer.get_name()!="headless":
		Sfx.play("pickup" if lit.size()==3 else "tick",at,0.4)


# Leaving for more than a step returns the easy course. Staying put offers
# another arrangement after the display. Misses and slow drawing cost nothing.
func _physics_process(dt: float) -> void:
	_age += dt
	_since_hit += dt
	var in_yard: bool = get_parent().in_yard()
	if not in_yard:
		if _inside:
			_inside = false
			_next_view = -1.0
		if _away<RESET:
			_away += dt
			if _away>=RESET:
				_start(0)
		return
	if not _inside:
		_inside = true
		if _away>=RESET:
			_welcome = _age + 6.0
		_next_view = -1.0
	_away = 0.0
	if _festival>0.0:
		_festival -= dt
		if _festival<=0.0:
			_start((route+1)%ROUTES.size())
	elif mark>=0 and not _up(mark):
		_select()


func _process(_dt: float) -> void:
	if _age<_next_view:
		return
	var cam := get_viewport().get_camera_3d()
	var hub: Variant = get_parent()
	if cam==null:
		witness.visible = false
		_next_view = _age+0.26
		return
	var eye := to_local(cam.global_position)
	witness.visible = eye.distance_squared_to(Vector3(-28,2,14))<32.0*32.0
	if not witness.visible:
		_next_view = _age+0.28
		return
	_next_view = _age+(0.12 if still or not _inside else 1.0/30.0)
	var show: bool = _inside and cam==hub.magister and not hub.book_open and not (hub.ui and (hub.ui.paused or hub.ui.book))
	var feet: Vector3 = to_local(hub.player_pos())
	var sight := -cam.global_basis.z
	var prize: int = mark if mark>=0 else (lit[-1] if _festival>0.0 else -1)
	var point: Vector3 = STOPS[prize] if prize>=0 else Vector3.ZERO
	witness.paint(eye,sight,feet,_age,still,ink,show and prize>=0,point,prize>=5,
		to_local(_last_hit),_since_hit,_age<_welcome)

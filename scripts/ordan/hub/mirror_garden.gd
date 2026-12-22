extends Node3D
## Moth Hall meets the Mirror Hall. The wizard crosses the real orchard
## on foot. The game never grants a spell, badge or campaign checkpoint.
const Art := preload("res://scripts/ordan/hub/mirror_garden_art.gd")
const START := Vector3(0,0,5.55)
const CENTRE := Vector3(0,0,11.15)
const ROUTES := [[0,3,4],[5,0,2,4],[2,5,1,3,4]]
const WAKE := 0.58
const LAND := 0.14
const CROSS := 0.74
const SHOW := 4.8
const HELP := 3.2
const RADIUS := 0.91
var route := 0
var running := false
var rescued: Array[int] = []
var wake := 0.0
var finale := 0.0
var age := 0.0
var since := 0.0
var hinted := false
var still := false
var art: Art
var _last := -1
var _rest := 0.0
var _away := 0.0
var _next_view := 0.0


static func pad(i: int) -> Vector3:
	return CENTRE + Vector3(-2.78 if i%2 == 0 else 2.78,0,(floori(i*0.5)-1)*2.86)


func source() -> int:
	if not running or finale > 0.0:
		return -1
	return ROUTES[route][rescued.size()]


func target() -> int:
	var i := source()
	return (i ^ 1) if i >= 0 else -1


func _reset() -> void:
	if finale > 0:
		route = (route+1)%ROUTES.size()
	wake = 0.0
	running = false
	rescued.clear()
	finale = 0.0
	hinted = false
	since = 0.0
	_last = -1
	_rest = 0.0


## One decision per landing. The centre line is not a tile. Walking
## through a wrong answer only reveals a thread toward its partner.
func step(feet: Vector3, dt: float) -> bool:
	if not feet.is_finite() or dt<=0.0:
		return false
	age += dt
	var p := Vector3(feet.x,0,feet.z)
	if absf(p.x)>6.5 or p.z<3.0 or p.z>16.9 or feet.y>2.0 or feet.y<0.0:
		wake = 0.0
		_away += dt
		_rest = 0.0
		if running and _away >= 1.25:
			_reset()
		return false
	_away = 0.0
	if not running:
		wake = wake+dt if p.distance_squared_to(START)<=1.0 else 0.0
		if wake>=WAKE:
			running = true
			since = 0.0
			return true
		return false
	since += dt
	if finale > 0.0:
		if finale <= dt:
			_reset()
		else:
			finale -= dt
		return false
	if since<CROSS:
		return false
	var landing := -1
	for i in 6:
		if pad(i).distance_squared_to(p)<=RADIUS*RADIUS:
			landing = i
			break
	if landing != _last:
		_last = landing
		_rest = 0.0
	if landing<0:
		return false
	_rest += dt
	if _rest<LAND:
		return false
	if landing!=target():
		hinted = true
		return false
	rescued.append(landing)
	since = 0.0
	hinted = false
	_rest = 0.0
	if rescued.size()==ROUTES[route].size():
		finale = SHOW
	return true


func decorate(cube: BoxMesh) -> void:
	var prefs: Variant = Save.get_value("settings",{})
	if prefs is Dictionary:
		set_motion_preference(str(prefs.get("camera_motion","normal")))
	add_to_group(&"ordan_motion_preferences")
	art = Art.new()
	add_child(art)
	art.build(self,cube)


func set_motion_preference(mode: String) -> void:
	still = mode in ["off","reduced"]
	_next_view = 0.0


func _physics_process(dt: float) -> void:
	var hub: Variant = get_parent()
	if not is_instance_valid(hub.wizard) or not is_instance_valid(hub.caster):
		if running:
			_reset()
		if art:
			art.visible = false
		return
	var player: Vector3 = to_local(hub.player_pos())
	var near := CENTRE.distance_squared_to(player)<24.0*24.0
	var session: Node = hub.get_parent()
	var busy: bool = hub.book_open or hub.queued!="" or (hub.ui and (hub.ui.paused or hub.ui.book)) \
		or (session is AcademySession and (session._busy or session.overlay != null))
	if busy:
		if art and art.caption:
			art.caption.visible = false
		return
	if step(player,dt) and art:
		var cue := "pickup" if finale>0.0 else "tick"
		Sfx.play(cue,hub.player_pos(),0.28)
		_next_view = 0.0
	if art == null:
		return
	art.visible = near
	if near and age >= _next_view and is_instance_valid(hub.magister):
		var eye: Vector3 = to_local(hub.magister.global_position)
		var sight: Vector3 = -hub.magister.global_basis.z
		art.paint(self,player,eye,sight)
		_next_view = age + (0.13 if still or player.z < 0 else 1.0/28.0)

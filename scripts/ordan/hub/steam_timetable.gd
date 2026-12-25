extends RefCounted
## Two schools trade a demonstration at the existing evening bell. The visitor
## is walker 2, already on the library lane. All motion is in campus space.
const Art := preload("res://scripts/ordan/hub/steam_skiff.gd")
const LIBRARY := 14
const TOWER := 4
const VISITOR := 2
const HOSTS := [LIBRARY,TOWER]
const FIRE := 0
const WATER := 1
const CAPACITY := 204
const KEY_Z := 1.36
const RUN := 5.6
const TRACK := [Vector3(-16.51,0,-10.85),Vector3(-16.04,0,-9.31),Vector3(-14.4,0,-8.83),
	Vector3(-11.25,0,-8.83),Vector3(-9.65,0,-8.97),Vector3(9.62,0,-8.97),
	Vector3(10.52,0,-9.42),Vector3(10.78,0,-10.27)]
var _lengths := PackedFloat32Array([0.0])
var _leg := 42.0
var _dock := 18.0
var _second := 8.0
var _entered := -1.0
var _standing := -1
var _armed := false
var _picked_at := -100.0
var _picked := -1
var _school := FIRE
var stamps := 0
var mastered := false
var _caption: Label3D
var _next_hint := -1.0
var _near := -1


func _init() -> void:
	for j in range(1,TRACK.size()):
		_lengths.append(_lengths[-1]+TRACK[j-1].distance_to(TRACK[j]))


func setup(life) -> void:
	_leg = 2.0 * life.CYCLE_S
	_dock = life.BREAK_S
	_second = life.PRACTICE_S
	if DisplayServer.get_name()=="headless":
		return
	_caption = Label3D.new()
	_caption.visible = false
	_caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_caption.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_caption.modulate = Color("fff1cd")
	_caption.outline_modulate = Color("110f24")
	_caption.outline_size = 15
	_caption.shaded = false
	# Keep nearby letters readable across the arch and the tower lamp.
	# The current-room, player distance and facing tests still gate the sign.
	_caption.no_depth_test = true
	_caption.render_priority = 1
	life.add_child(_caption)


func history(panel, seals: int) -> void:
	var fire := int(panel.SUBJECTS.find("fire"))
	var water := int(panel.SUBJECTS.find("water"))
	mastered = bool(seals & (1<<fire)) and bool(seals & (1<<water))
	stamps = 0
	for j in panel.Course.BOOK.size():
		if panel.Course.bookmark(j) == panel.Course.pages(j):
			stamps |= 1<<j


static func key_at(first: int) -> Vector3:
	return Vector3(-0.56 if first==FIRE else 0.56,0,KEY_Z)


func host_at(t: float) -> int:
	return LIBRARY if fposmod(t,2.0*_leg) < _leg else TOWER


func visiting(i: int, t: float) -> bool:
	return i==host_at(t) and fposmod(t,_leg)<_dock


func progress(t: float) -> float:
	var k := clampf((fposmod(t,_leg)-_dock)/(_leg-_dock),0.0,1.0)
	return k if host_at(t)==LIBRARY else 1.0-k


func position_at(t: float) -> Vector3:
	var distance := _lengths[-1]*progress(t)
	for j in range(1,TRACK.size()):
		if distance<=_lengths[j]:
			var a: Vector3 = TRACK[j-1]
			return a.lerp(TRACK[j],inverse_lerp(_lengths[j-1],_lengths[j],distance))
	return TRACK[-1]


func heading(t: float) -> float:
	var look := position_at(t+0.45)-position_at(t-0.45)
	var stopped := PI*0.5 if host_at(t)==LIBRARY else -PI*0.5
	if look.length_squared()<0.0001:
		return stopped
	var phase := fposmod(t,_leg)
	var weight := smoothstep(_dock-0.46,_dock+0.16,phase)
	if phase < 1.0:
		weight = 1.0-smoothstep(0.0,0.46,phase)
	return lerp_angle(stopped,atan2(look.x,look.z),weight)


func selected(i: int, t: float) -> bool:
	return i==_picked and t>=_picked_at and t-_picked_at<RUN


## A brief deliberate step. Staying on a key cannot restart the lesson and
## passing over a corner at running speed never steals an input.
func step(i: int, relative: Vector3, t: float) -> bool:
	var hit := -1
	if i in HOSTS and relative.y>0.4 and relative.y<1.65:
		for first in 2:
			var d := relative-key_at(first)
			if absf(d.x)<0.43 and absf(d.z)<0.40:
				hit = i*2+first
	if hit!=_standing:
		_entered = t
		_standing = hit
		_armed = hit>=0
	if not _armed or t-_entered<0.16:
		return false
	_armed = false
	_picked = i
	_school = hit%2
	_picked_at = t
	_next_hint = -1.0
	return true


func _available(life) -> bool:
	if life._assignment >= 0:
		return false
	var hub: Variant = life.get_parent()
	if hub == null or not hub.has_method("player_pos"):
		return false
	var ui: Variant = hub.ui
	if ui and (ui.paused or ui.book!=null):
		return false
	var session: Variant = hub.get_parent()
	return session==null or not session.has_method("open_class") or (session.overlay==null and session.in_hub and not session._busy)


func update(life, player: Vector3, camera: Camera3D) -> void:
	var at := -1
	var local := Vector3.ZERO
	var now: float = life._time
	if player.is_finite() and _available(life):
		for i: int in HOSTS:
			if i==LIBRARY and player.x>-12.65:
				continue
			local = player-life._class_feet[i]
			if local.x*local.x+local.z*local.z<12.25:
				at = i
				break
	if step(at,local,now):
		life._last_sample[at] = -1.0
	if _caption==null:
		return
	if at<0:
		_caption.visible = false
		_near = -1
		return
	var p: Vector3 = life._class_feet[at]+Vector3.UP*3.34
	if at == LIBRARY:
		p.x -= 0.22
	var delta: Vector3 = life.to_global(p)-camera.global_position
	_caption.visible = -camera.global_basis.z.dot(delta.normalized()) > 0.80 and not life.someone_speaks
	_caption.position = p
	if now<_next_hint and _near==at:
		return
	_next_hint = now+0.15
	_near = at
	var dest := Loc.t("The Lab Tower") if host_at(now)==LIBRARY else Loc.t("The Library")
	var left := ceili(_leg-fposmod(now,_leg))
	var timetable := "%s   ·   %s   0:%02d" % [Loc.t("Next stop"),dest,left]
	var action := Loc.t("Step on Fire or Water to choose the first spell.")
	if selected(at,now):
		action = Loc.t("Fire first. Steam lifts the boat.") if _school==FIRE else Loc.t("Water first. Steam pushes the boat forward.")
	var text := timetable+"\n"+action
	if _caption.text!=text:
		_caption.text = text
		_caption.font = HubFonts.face(true)
		_caption.font_size = HubFonts.size_for(48)
		var size := _caption.font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_CENTER,-1,_caption.font_size)
		_caption.pixel_size = minf(0.0054,(3.24 if at==LIBRARY else 4.55)/maxf(size.x,1.0))


func first_at(i: int, t: float) -> int:
	if selected(i,t):
		return _school
	var main := WATER if i==LIBRARY else FIRE
	return main if fposmod(t,_leg)<_second else 1-main


func fraction(i: int, t: float) -> float:
	if selected(i,t):
		return clampf((t-_picked_at)/RUN,0.0,1.0)
	var phase := fposmod(t,_leg)
	return phase/_second if phase<_second else (phase-_second)/(_dock-_second)


func directing(i: int, right: bool, t: float) -> float:
	if not selected(i,t) and not visiting(i,t):
		return 0.0
	var k := fraction(i,t)
	var starts := (first_at(i,t)==WATER)==right
	var u := k if starts else k-0.14
	return smoothstep(0.0,0.12,u)*(1.0-smoothstep(0.23,0.46,u))


## Paint the timetable even between visits. The regular school lesson then
## occupies the rest of the same batch. Assignments and praise have priority.
func paint(life, i: int, detail: bool, still: bool) -> bool:
	var now: float = life._time
	var active := selected(i,now) or visiting(i,now)
	var first := first_at(i,now)
	var k := fraction(i,now)
	if still:
		k = 0.54
		if not selected(i,now):
			first = WATER if i==LIBRARY else FIRE
	var marker := progress(now) if not still else (0.0 if host_at(now)==LIBRARY else 1.0)
	Art.route(life,marker,stamps,detail)
	if detail:
		Art.keys(life,key_at(FIRE),key_at(WATER),first if active else -1)
	if not active or life._success[i]>now:
		return false
	Art.show(life,first==FIRE,k,life._story_stage,mastered,detail)
	return true

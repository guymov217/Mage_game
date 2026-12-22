extends Node3D
## Student theatre in the northern crescent. Only chapters actually finished
## by this player enter the programme. No paid cast, checkpoint or new input.
const Art := preload("res://scripts/ordan/hub/memory_stage_art.gd")
const STAGE := Vector3(0,0,-69.2)
const STAR := STAGE+Vector3(0,0,2.52)
const POSTS := [Vector3(11.8,0,5.23),Vector3(-24.1,0,-53.4),Vector3(24.1,0,-53.4)]
const NOTES := [
	"Help us make steam for our first show!",
	"Nera found her page. Can you light her lamp again?",
	"You saved Liri's seed. Let's grow another!",
	"The storm is gone. We kept the weather jar.",
	"The keeper is free. We saved the atlas ribbons.",
	"Remember the whale? We made a tiny one.",
	"The lamps are safe from the Mother of Moths.",
	"The mirrors stopped ticking. Find the real heart.",
	"The Rector is waiting. Play the organ once more.",
	"You earned the Rector's seal! Teach us to summon a crane."
]
# The rescue scenes recall schools in use order, not new compound spells.
# Chapter 3 lights the lens before steam. Chapter 9 is the graduation encore.
const CHOICES := [
	["fire","water","earth"], ["water","earth","fire"], ["air","earth","water"],
	["water","lightning","fire"], ["blades","ice","fire"], ["earth","ice","water"],
	["air","water","earth"], ["blood","arcane","time"], ["earth","sound","ice"],
	["beasts","ice","earth"]
]
const PARTS := [
	[0,1],[2,1],[2,0,1],[1,2,0],[0,0,2],[1,1,0],[2,2,1],[1,1,0],[1,2,0],[1,2,0,0]
]
const ARRIVE := 0.54
const BEAT := 1.02
const BOW := 4.85
const ASSIST := 5.5
const WELCOME := "Find our stage behind the Great Hall."
const TAKE_MARK := "Stand on the star to watch us."
const WATCH := "Remember the glowing symbols."
const ANSWER := "Aim at the symbols and choose them in order."
const AGAIN := "Step off the star and back on for another show."
var playlist: Array[int] = [0]
var index := 0
var scene_id := 0
var progress := 0
var phase := "rest"
var time := 0.0
var elapsed := 0.0
var assist := false
var mistaken := -1
var _ready_time := 0.0
var _away := 0.0
var _armed := true
var _cool := 0.0
var _next_view := 0.0
var _choice: Array[HubSpot] = []
var still := false
var art: Art
var posts: Array[Art] = []


static func programme() -> Array[int]:
	# Read these once as a hub is entered. A later shortcut or practice-win
	# checkpoint is never evidence of finishing a specific chapter.
	var course = load("res://scripts/ordan/hub/academy_course.gd")
	var exam = load("res://scripts/ordan/hub/exam_board.gd")
	var list: Array[int] = []
	if exam.graduated():
		list.append(9)
	for i in range(course.BOOK.size()-1,-1,-1):
		if course.bookmark(i)==course.pages(i):
			list.append(i+1)
	list.append(0)
	return list


static func seat(i: int) -> Vector3:
	return STAGE + Vector3((i-1)*1.55,1.44,0.19 if i!=1 else 0.0)


func setup(hub, life) -> void:
	playlist = programme()
	scene_id = playlist[0]
	for i in 3:
		# Use the hub's reach, focused-spot test and action binding. These
		# self-lit markers have no point lights, colliders or input handlers.
		var choice := HubSpot.new()
		choice.name = "MemoryGlyph%d" % i
		choice.position = seat(i)
		choice.verb = school(i).capitalize()
		choice.enabled = false
		choice.reach = Tuning.f("hub.use_reach_m")
		choice.size = 0.47
		choice.action = _answer.bind(i)
		add_child(choice)
		_choice.append(choice)
		hub.spots.append(choice)
	if life==null:
		return
	still = life._paper_still
	add_to_group(&"ordan_motion_preferences")
	art = _display(life._cube,STAGE,-1)
	for i in POSTS.size():
		posts.append(_display(life._cube,POSTS[i],i))


func _display(mesh: BoxMesh, point: Vector3, which: int) -> Art:
	var display := Art.new()
	display.position = point
	add_child(display)
	display.build(mesh,which)
	return display


func set_motion_preference(mode: String) -> void:
	still = mode in ["off","reduced"]
	_next_view = 0.0


func school(i: int) -> String:
	return CHOICES[scene_id][i]


func score() -> Array:
	return PARTS[scene_id]


func next() -> int:
	return score()[progress] if phase=="answer" else -1


func preview() -> int:
	if phase=="show":
		var beat := floori(elapsed/BEAT)
		return score()[beat] if beat<score().size() and fposmod(elapsed,BEAT)<0.78 else -1
	return next() if assist else -1


func prompt() -> String:
	match phase:
		"show": return Loc.t(WATCH)
		"answer":
			if assist:
				return Loc.t(ANSWER)+"   ·   "+Loc.t(school(next()).capitalize())
			return Loc.t(ANSWER)
		"bow": return Loc.t(AGAIN)
	return Loc.t(TAKE_MARK if _armed else AGAIN)


func _change(to: String) -> void:
	phase = to
	elapsed = 0.0
	_ready_time = 0.0
	mistaken = -1
	assist = false
	_next_view = 0.0


func _pick_next() -> void:
	index = (index+1)%playlist.size()
	scene_id = playlist[index]
	for i in _choice.size():
		_choice[i].verb = school(i).capitalize()
	progress = 0
	_change("rest")


func step(p: Vector3, dt: float) -> void:
	if not p.is_finite() or dt<=0.0:
		return
	time += dt
	elapsed += dt
	_cool = maxf(0.0,_cool-dt)
	var delta := (p-STAR).slide(Vector3.UP)
	var on_mark := delta.length_squared()<0.83*0.83 and p.y>=0.3 and p.y<=1.72
	if not on_mark:
		_ready_time = 0.0
		_armed = true
	if phase=="bow":
		if elapsed>=BOW:
			_pick_next()
		return
	if delta.length_squared()>6.8*6.8 or p.y>3.0 or p.y<0.0:
		_away += dt
		if phase!="rest" and _away>1.35:
			progress = 0
			_change("rest")
		return
	_away = 0.0
	match phase:
		"rest":
			if _armed and on_mark:
				_ready_time += dt
				if _ready_time>=ARRIVE:
					_armed = false
					_change("show")
		"show":
			if elapsed>=score().size()*BEAT:
				_change("answer")
		"answer":
			if elapsed>ASSIST:
				assist = true
			if elapsed>0.74:
				mistaken = -1


func choose(i: int) -> bool:
	if phase!="answer" or _cool>0.0 or i<0 or i>2:
		return false
	_next_view = 0.0
	_cool = 0.21
	elapsed = 0.0
	if i!=next():
		mistaken = i
		assist = true
		return false
	mistaken = -1
	assist = false
	progress += 1
	if progress>=score().size():
		_change("bow")
	return true


func _blocked(hub) -> bool:
	if not is_instance_valid(hub.wizard) or not is_instance_valid(hub.caster) or not is_instance_valid(hub.magister):
		return true
	if hub.queued!="" or hub.book_open or (hub.ui and (hub.ui.paused or hub.ui.book)):
		return true
	var session: Node = hub.get_parent()
	return session is AcademySession and (session._busy or not session.in_hub or session.overlay!=null or session.state!="hub")


func _answer(i: int) -> void:
	var hub: Variant = get_parent()
	if _blocked(hub) or not _choice[i].enabled or hub.pick_spot()!=_choice[i]:
		return
	if choose(i) and phase=="bow" and art and DisplayServer.get_name()!="headless":
		Sfx.play("pickup",STAGE+Vector3.UP*2.0,0.33)


func _physics_process(dt: float) -> void:
	var hub: Variant = get_parent()
	var blocked := _blocked(hub)
	if blocked:
		for choice in _choice:
			choice.enabled = false
		if art:
			art.hide_caption()
			for courier in posts:
				courier.hide_caption()
		return
	var player := to_local(hub.player_pos())
	step(player,dt)
	# The three symbols face south. Only accept answers from this side, so
	# nobody standing at the Tower of the Mind sees a mirrored prompt.
	var available := phase=="answer" and player.z>STAGE.z+0.58 and player.y<2.0 and player.y>0.0
	for choice in _choice:
		choice.enabled = available
	if not art or time<_next_view:
		return
	var cam: Camera3D = hub.magister
	var eye := to_local(cam.global_position)
	var axis := -cam.global_basis.z
	var near := art.view(player,eye,axis,self,scene_id)
	for i in posts.size():
		near = posts[i].view(player,eye,axis,self,playlist[i%playlist.size()]) or near
	_next_view = time+(0.12 if still else (1.0/24.0 if near else 0.25))

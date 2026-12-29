extends "res://scripts/duel/pairs/land_cast.gd"
## A tumble commits to one quarter turn and one landing. The same slot
## cannot be both a moving summon and a wall at the same time.
const OCHRE := Color("e09946")
const FOLD := Color("9c4a26")
const PAPER := Color("f7d390")
var cover: Rock
var queue := []
var wave_end := 0.0
var launched := 0
var cushioned := false


func start() -> void:
	cover = Rock.new(self)
	super()


func created(_body: Runner) -> void:
	launched += 1
	note("launched",launched)


func nova() -> void:
	for i: int in [0,2,1,3]:
		var d := flat_aim().rotated(UP,PI*0.5*i)
		queue.append({"a":start_at+d*0.69,"d":d})
	wave_end = age+float(cfg.queue_s)
	_march()


func wall() -> void:
	var at := spot_ahead()
	if not at.is_finite():
		return
	for i: int in [-1,1]:
		var point := at+across*float(i)*0.47-flat_aim()*1.48
		var body := send(point,flat_aim(),float(cfg.run_s))
		if body!=null:
			body.ready_at = age+float(cfg.arm_s)


func _march() -> void:
	if age>=wave_end:
		queue.clear()
	while not queue.is_empty() and Fold.Slots.enough(self):
		var q: Dictionary = queue.pop_front()
		send(q.a,q.d,float(cfg.run_s),true)


func glacier_cover() -> bool:
	return cover!=null and cover.active()


func _settle(body: Runner) -> void:
	if body.dead:
		return
	var at := body.floor_at(body.global_position,2.8)
	var d := body.face
	var width := float(cfg.width_m)*(0.82 if body.small else 1.0)
	body.retire("folded")
	if not at.is_finite():
		return
	for shift: Vector3 in [Vector3.ZERO,-d*0.71,-d*1.2,d.cross(UP)*0.94,-d.cross(UP)*0.94]:
		var foot := ground(at+shift)
		if not foot.is_finite() or absf(at.y-foot.y)>0.19 or not sees(at+UP*0.29,foot+UP*0.29):
			continue
		var block := cover.plant(foot,Vector3(width,width*0.81,width))
		if block!=null:
			note("blocks",cover.blocks.size())
			note("placed",foot)
			return
	note("no_room",at)


func _start_roll(body: Runner) -> void:
	var guard := spec.form=="raise" and body.steps==0
	var q := body.target(float(cfg.guard_m) if guard else float(cfg.seek_m),false)
	if guard and q.is_empty():
		return
	if not q.is_empty() and spec.form not in ["wall","nova"] and not body.turned:
		var d := ((q.at as Vector3)-body.global_position).slide(UP).normalized()
		if not d.is_zero_approx():
			body.face = d
	var a := body.global_position
	var end := body.floor_at(a+body.face*float(cfg.step_m))
	if not end.is_finite() or absf(a.y-end.y)>0.24 or not body.clear_line(a+UP*0.24,end+UP*0.24):
		_settle(body)
		return
	body.mode = "roll"
	body.route = {"a":a,"b":end,"start":age,"turn":body.angle}
	body.steps += 1
	note("roll",body.face)


func _ram(body: Runner) -> bool:
	if body.turned:
		return false
	var q := body.target(float(cfg.bite_m),false)
	if q.is_empty() or ((q.at as Vector3)-body.global_position).slide(UP).dot(body.face)<-0.167:
		return false
	var mass := float(cfg.mass_kg)*Tuning.f("combo.payload_share")*(0.67 if body.small else 1.0)
	var momentum := mass*float(cfg.step_m)/float(cfg.roll_s)
	if not impact(body,q,minf(budget*float(cfg.hit_k),momentum),clampf(momentum*0.367,0.97,float(cfg.kick_mps))):
		return body.dead
	note("ram",momentum)
	_settle(body)
	return true


func _cushion() -> void:
	if cushioned or coat<=0.0 or (source.state!="down" and source.torso.linear_velocity.y>-3.7):
		return
	cushioned = true
	for part: VoxelPart in source.parts:
		if part.missing or part.severed or part.freeze or part.linear_velocity.y>=0.0:
			continue
		part.apply_central_impulse(UP*part.mass*minf(-part.linear_velocity.y*0.58,3.25))
	var at := feet_point()
	for i: int in [-1,1]:
		var foot := ground(at+across*float(i)*0.98)
		if foot.is_finite() and sees(at+UP*0.22,foot+UP*0.22):
			cover.plant(foot,Vector3(0.595,0.429,0.595))
	note("cushion",at)
	coat = 0.0
	note("shed")


func before_step(_dt: float) -> void:
	cover.step()
	if not queue.is_empty():
		_march()
	if not trap.is_empty():
		return
	if spec.form=="imbue":
		_cushion()


func advance(pet: Fold,dt: float) -> void:
	if not trap.is_empty():
		return
	var body := pet as Runner
	if body.mode=="ready":
		_start_roll(body)
		if body.dead or body.mode!="roll":
			return
	if _ram(body):
		return
	var q := body.route
	var u := clampf((age-float(q.start)+dt)/float(cfg.roll_s),0.0,1.0)
	var next := (q.a as Vector3).lerp(q.b,u)+UP*sin(PI*u)*0.118
	body.angle = float(q.turn)+PI*0.5*u
	var collision := body.move_and_collide(next-body.global_position)
	if collision!=null:
		_settle(body)
		return
	if _ram(body) or u<1.0:
		return
	body.mode = "ready"
	body.ready_at = age+float(cfg.beat_s)
	splash(body.global_position,UP,6,1.95,0.071,Rock.STONE)
	cue("rock_knock",body.global_position)
	note("landing",body.steps)
	var limit := 2 if spec.form in ["wall","nova"] else int(cfg.steps_n)
	if body.turned or body.steps>=limit or body.until-age<float(cfg.roll_s)+float(cfg.beat_s):
		_settle(body)


func gust(at: Vector3,r: float) -> void:
	for body: Runner in pets:
		if body.mode!="roll" or body.global_position.distance_to(at)>r+0.29:
			continue
		var side := body.face.cross(UP)
		if side.dot(body.global_position-at)<0.0:
			side = -side
		var spot := body.floor_at(body.route.b+side*float(cfg.wind_m))
		if spot.is_finite() and body.clear_line(body.global_position+UP*0.24,spot+UP*0.24):
			body.route.a = body.global_position
			body.route.b = spot
			body.route.turn = body.angle
			body.route.start = age
			note("blown",spot)


func repel(body: Runner) -> void:
	if not trap.is_empty():
		trap.clear()
		note("sprung",true)
	body.emerge(true)
	body.mode = "ready"
	body.turned = true
	body.face = -body.face
	body.ready_at = age
	note("scared",body.get_instance_id())


func busy() -> bool:
	return super() or not queue.is_empty() or glacier_cover()


func retire() -> void:
	queue.clear()
	if cover!=null:
		cover.close()
	super()


func paint(out: Array) -> void:
	super(out)
	cover.paint(out)
	for body: Runner in pets:
		if not body.exposed:
			continue
		var k := 0.79 if body.small else 1.0
		var side := body.face.cross(UP)
		var d := body.face.rotated(side,-body.angle)
		var up := UP.rotated(side,-body.angle)
		var center := body.global_position+UP*0.34*k
		for i in range(-1,2):
			for j in range(-1,2):
				for l in range(-1,2):
					var a := center+(d*i+up*j+side*l)*0.196*k
					var seam := i==j or j==-l
					out.append(VoxelShape.cube(a,0.218*k,PAPER if seam else (OCHRE if j!=0 else FOLD),0.19))
		for sign_: float in [-1.0,1.0]:
			out.append(VoxelShape.cube(center+(d*0.307+up*0.121+side*sign_*0.142)*k,0.079*k,INK,0.0))
			Ink.line(out,center+(d*0.242+side*sign_*0.289)*k,center+(d*0.43+side*sign_*0.36+up*0.078)*k,0.084*k,PAPER)

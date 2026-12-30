extends CreatureMotion
## The Forgotten Lecturer. He floats and never stands still: the robe streams behind him, he turns his head to his pupil and back
## to the board, mutters into his beard, beats time with the pointer and leafs through his notes. Before a blow he leans back and
## raises the pointer; the blow brings it down and shakes the slate on its easel.
func pose(dt: float) -> void:
	var yard: Courtyard = a.director.get("yard") as Courtyard if is_instance_valid(a.director) else null
	var reduced := is_instance_valid(yard) and is_instance_valid(yard.hud) and yard.hud.reduce_motion
	var k := soft("motion",0.32 if reduced else 1.0,9.0,dt)
	var rear := wind*(1.0-fire)
	var p := player()
	var look := soft("look",clampf(atan2(p.x+0.5,maxf(0.6,p.z)),-1.0,1.0),4.0,dt)
	# Now and then he looks over at the board instead.
	var board := soft("board",1.0 if sin(t*0.47) > 0.72 and wind < 0.05 else 0.0,3.5,dt)
	var turned := look*(1.0-board)+0.95*board
	var h := a.extent.y
	b.shift[_i("hover")] += Vector3(0.012*h*sin(t*0.8),0.024*h*sin(t*1.9)+0.02*h*rear-0.03*h*fire,0.010*h*sin(t*1.1))
	_bend("hover",Vector3(0.07*sin(t*1.3)-0.10*rear+0.16*fire,turned*0.22,0.07*sin(t*0.9)))
	_bend("chest",Vector3(0.06*sin(t*1.9-0.6)-0.16*rear+0.26*fire,turned*0.20,0.05*sin(t*1.1-0.5)))
	grow("chest",Vector3(1.0+0.02*sin(t*1.9),1.0+0.02*sin(t*1.9),1.0))
	_bend("head",Vector3(0.10*sin(t*1.7)-0.12*rear+0.22*fire,turned*0.45,0.10*sin(t*0.73)))
	var talk := maxf(0.0,sin(t*0.61+0.8))*absf(sin(t*6.1))
	_bend("beard",Vector3(-0.20*talk-0.35*rear+0.06*sin(t*2.1),0,0.08*sin(t*1.5)))
	_bend("hat",Vector3(0.05*sin(t*1.7-0.8),0.06*sin(t*1.2),0.08*sin(t*1.3-0.6)))
	_bend("tassel",Vector3(0.30*sin(t*2.4),0,0.28*sin(t*1.9)))
	# The robe: one wave from the belt to the last tail.
	var flow := t*2.3
	for i in 4:
		var id: String = ["skirt_1","skirt_2","tail_1","tail_2"][i]
		var sway := [0.10,0.16,0.24,0.34][i] as float
		_bend(id,Vector3(0,sway*sin(flow-i*0.95),sway*0.85*sin(flow*0.8-i*0.9+0.6)-0.10*rear+0.16*fire*(i+1)*0.4))
	# His hands.
	var time := sin(t*2.6)
	_bend("arm_r1",Vector3(0.10*sin(t*1.3)-0.35*rear+0.55*fire,0,0.16*time*(1.0-wind)+0.55*rear-0.65*fire))
	_bend("arm_r2",Vector3(-0.25*rear+0.35*fire,0.15*sin(t*1.7),0.20*sin(t*2.6-0.7)*(1.0-wind)+0.35*rear-0.45*fire))
	_bend("pointer",Vector3(0.14*sin(t*2.6-1.2),0,0.22*sin(t*2.6-1.3)+0.40*rear-0.80*fire))
	_bend("arm_l1",Vector3(0.12*sin(t*1.2+1.0),0,0.12*sin(t*1.1)-0.18*rear+0.25*fire))
	_bend("arm_l2",Vector3(0.13*sin(t*1.5),0.12*sin(t*1.2),0.10*sin(t*1.6)))
	_bend("notes",Vector3(0.10*sin(t*2.2),0.13*sin(t*1.4),0.14*sin(t*1.8)))
	# His ruler over the whole hall: the arm goes up and beats time, and it is the arm that comes down first.
	var lift := build("ruler",dt)*k
	var tick := lift*k*maxf(0.0,sin(t*13.0))
	var stroke := after("ruler")*k
	var elbow := after("ruler",0.05)*k
	var rap := after("ruler",0.10)*k
	_bend("arm_r1",Vector3(-0.30*lift+0.55*stroke,0.35*lift-0.30*stroke,0.80*lift+0.12*tick-stroke))
	_bend("arm_r2",Vector3(-0.10*lift+0.35*elbow,0,0.20*lift+0.16*tick-0.55*elbow))
	_bend("pointer",Vector3(0.45*lift+0.35*rap,0,-0.35*lift+0.30*tick-0.60*rap))
	b.shift[_i("hover")] += Vector3(-0.03*h*lift,0.05*h*lift-0.05*h*after("ruler",0.08)*k,0.10*h*elbow)
	_bend("chest",Vector3(-0.20*lift+0.42*rap,-0.30*lift+0.45*after("ruler",0.08)*k,-0.08*lift))
	_bend("head",Vector3(-0.08*lift+0.26*after("ruler",0.16)*k,0,0))
	_bend("arm_l1",Vector3(0.10*lift,0,-0.25*lift+0.20*after("ruler",0.12)*k))
	# The room's things answer him: the slate rocks on its easel, and jumps at a blow; his books slide and hop.
	_chalk(dt,k)
	# CreatureVisual pins the furniture in world space while the books
	# spring open. Keep its bones still too, so the visible cells and
	# their swept contacts stay with the stack as the teacher recoils.
	if a.memory.has("slate_frame"):
		return
	var jolt := maxf(fire,after("ruler",0.12))*sin(t*31.0)*k
	_bend("easel",Vector3(0.02*sin(t*0.9),0,0.018*sin(t*1.1)+0.03*jolt))
	_bend("slate",Vector3(0.045*sin(t*1.1)+0.05*jolt,0.035*sin(t*0.7),0.035*sin(t*1.1-0.6)+0.05*jolt))
	b.shift[_i("books")] += Vector3.UP*h*0.012*(absf(jolt)*2.0+maxf(0.0,sin(t*1.3))*0.5)
	_bend("books",Vector3(0,0.10*sin(t*0.8),0.05*jolt))


## The slate stays readable. The lecturer looks along his pointer when a
## desk changes, checks his notes, then nods at each accepted answer.
func _chalk(dt: float, k: float) -> void:
	var m := a.memory
	var move := String(m.get("move",""))
	var seat: Vector3 = m.get("seat",Vector3.INF)
	var side := 0.0
	if move == "lesson" and seat.is_finite():
		side = clampf(a.torso.to_local(seat).x/3.0,-1.0,1.0)
	var point := soft("point",side,7.0,dt)*k
	var read := soft("read",1.0 if move == "lesson" else 0.0,6.0,dt)*k
	var nod_yes := beat(a.age-float(m.get("flourish",-INF)),0.65)*k
	_bend("head",Vector3(0.14*read+0.32*nod_yes,0.32*point,0))
	_bend("arm_r2",Vector3(0,0.26*point,-0.09*read))
	_bend("arm_l1",Vector3(-0.25*read,0,-0.16*read))
	_bend("notes",Vector3(-0.24*read+0.35*nod_yes,0,0.18*nod_yes))
	_bend("beard",Vector3(-0.22*beat(a.age-float(m.get("flourish",-INF))-0.09,0.62)*k,0,0))
	# He points into the class before sending chalk. For the eraser clap
	# he opens both arms wide, bringing them in as the dust flies.
	var warning := move in ["last_chalk","red_correction","pointer_rap","chalk_stub"]
	var scold := soft("scold",wind if warning else 0.0,13.0,dt)*k
	var cast := soft("cast",1.0 if move == "last_flight" else 0.0,16.0,dt)*k
	var spread := soft("spread",wind if move == "eraser_clap" else 0.0,10.0,dt)*k
	var clap := fire*k if a.age < float(m.get("dust_until",-INF)) else 0.0
	_bend("arm_r1",Vector3(-0.22*scold+0.18*cast,0.23*scold,0.42*spread-0.30*clap))
	_bend("arm_l1",Vector3(-0.26*clap,0.25*clap,-0.42*spread+0.32*clap))
	_bend("pointer",Vector3(0.52*scold-0.34*cast,-0.36*cast,0.30*scold))
	if a.memory.has("slate_frame"):
		return
	# The easel loads backwards before a ram. Books rise when the base
	# drives forward, then settle a fraction after the lecturer.
	var load_up := soft("brace",wind if move == "easel_ram" else 0.0,10.0,dt)*k
	var since := a.age-float(m.get("ram_at",-INF))
	var ram := beat(since,0.57)*k
	_bend("easel",Vector3(-0.09*load_up+0.10*ram,0,0))
	_bend("hover",Vector3(0.16*load_up-0.18*ram,0,0))
	b.shift[_i("books")].y += 0.075*k*beat(since-0.07,0.46)
	_bend("tassel",Vector3(-0.28*ram,0,0.22*nod_yes))


func limp() -> void:
	_bend("head",Vector3(0.45,0,0.2))
	_bend("chest",Vector3(0.3,0,0))
	_bend("arm_r1",Vector3(0.1,0,-0.6))
	_bend("arm_l1",Vector3(0.1,0,0.4))
	_bend("slate",Vector3(-0.08,0,0.07))

extends CreatureMotion
## The Mirror Double. A duellist in glass: weight on one leg and then the other, the robe swinging a beat behind, the wand hand
## tracing before it strikes. It steps when it moves and leans into it, draws the wand back over its shoulder and thrusts.
var _copies := 0
var _returned := -INF
var _volley_at := -INF
var _thrown := -INF


func pose(dt: float) -> void:
	var yard: Courtyard = a.director.get("yard") as Courtyard if is_instance_valid(a.director) else null
	var reduced := is_instance_valid(yard) and is_instance_valid(yard.hud) and yard.hud.reduce_motion
	var k := soft("motion",0.32 if reduced else 1.0,9.0,dt)
	var rear := wind*(1.0-fire)
	var p := player()
	var look := soft("look",clampf(atan2(p.x,maxf(0.5,p.z)),-0.8,0.8),5.0,dt)
	var go := soft("go",clampf(speed/1.6,0.0,1.0),6.0,dt)
	var h := a.extent.y
	_stride += dt*lerpf(1.9,8.5,go)
	var s := sin(_stride)
	var c := cos(_stride)
	# Its weight passes from leg to leg; at a run the legs reach.
	b.shift[_i("hips")] += Vector3(0.010*h*s,0.008*h*absf(c)*(0.4+go)-0.018*h*rear,0.02*h*(fire-rear*0.6))
	_bend("hips",Vector3(0.05*go*signf(vel.z+0.001)+0.08*fire-0.06*rear,0.10*s-0.18*rear+0.25*fire,0.05*s))
	_bend("leg_l",Vector3((0.10+0.40*go)*s-0.20*fire,0,-0.05*s))
	_bend("leg_r",Vector3(-(0.10+0.40*go)*s+0.14*rear,0,-0.05*s))
	_bend("chest",Vector3(0.05*sin(t*1.8)-0.10*rear+0.24*fire,look*0.25-0.32*rear+0.45*fire,-0.07*s))
	grow("chest",Vector3(1.0+0.02*sin(t*1.8),1.0+0.02*sin(t*1.8),1.0))
	_bend("head",Vector3(0.06*sin(t*1.3)+0.06*rear,look*0.5+0.2*rear-0.25*fire,0.08*sin(t*0.9)))
	for i in 3:
		_bend("hat_%d" % (i+1),Vector3(0.07*(i+1)*sin(t*1.7-i*0.8)-0.10*fire,0,0.07*(i+1)*sin(_stride*0.5-i*0.7)))
	# The robe: each panel follows the hips late, and flares at a turn or a thrust.
	var flare := 0.06+0.10*go+0.18*fire
	for i in 4:
		var n: String = ["front","left","back","right"][i]
		var out: Vector3 = [Vector3(-1,0,0),Vector3(0,0,-1),Vector3(1,0,0),Vector3(0,0,1)][i]
		_bend("robe_"+n,out*(flare+0.10*sin(t*2.1-i*1.4))+Vector3(0.12*go*sin(_stride-1.0),0,0.10*sin(_stride-0.9)))
	# The wand hand draws small circles, cocks back and thrusts; the other arm balances it.
	var ring := t*2.7
	_bend("arm_r1",Vector3(0.12*sin(ring)-0.35*rear-0.75*fire,0.10*cos(ring),0.14*cos(ring)+0.45*rear-0.10*fire))
	_bend("arm_r2",Vector3(0.16*sin(ring-0.6)-0.55*rear-0.35*fire,0.12*cos(ring),0.12*cos(ring-0.6)))
	_bend("wand",Vector3(0.20*sin(ring-1.1)-0.60*rear+0.95*fire,0,0.22*cos(ring-1.1)))
	_bend("arm_l1",Vector3(0.12*sin(t*1.4)+0.25*go*s+0.25*rear+0.35*fire,0,-0.10*sin(t*1.1)-0.22*rear-0.30*fire))
	_bend("arm_l2",Vector3(-0.20*rear+0.12*sin(t*1.4-0.7),0,-0.14*sin(t*1.1-0.6)))
	# A cut of its own: the shoulder leads, then the arm, then the staff, and the hips go with it.
	# Alternate forehand and backhand. Only the final swing plants the
	# leading foot and commits the body low enough to get the staff stuck.
	var left := int(a.memory.get("cuts",0))
	var side := soft("blade_side",-1.0 if left%2 else 1.0,13.0,dt)
	var cut := build("glass_sweep",dt)*k
	var led := after("glass_sweep")*k
	var arm := after("glass_sweep",0.07)*k
	var tip := after("glass_sweep",0.14)*k
	var plant := (0.6*cut+led) if left == 0 else 0.0
	b.shift[_i("hips")].y -= h*0.023*plant
	_bend("leg_l",Vector3(-0.18*plant,0,-0.06*plant))
	_bend("leg_r",Vector3(0.14*plant,0,0.06*plant))
	_bend("hips",Vector3(0.10*led,(-0.22*cut+0.38*led)*side,0))
	_bend("chest",Vector3(-0.08*cut+0.22*led,(-0.42*cut+0.62*led)*side,0.10*cut))
	_bend("head",Vector3(0,(0.45*cut-0.60*led)*side,0))
	_bend("arm_r1",Vector3(-0.20*cut-0.45*arm,(-0.30*cut+0.55*arm)*side,0.55*cut-0.55*arm))
	_bend("arm_r2",Vector3(-0.35*cut-0.20*arm,0.40*arm*side,0.25*cut-0.30*arm))
	_bend("wand",Vector3(-0.70*cut+0.85*tip,0,0.50*cut-0.75*tip))
	_bend("arm_l1",Vector3(0,0,-0.35*cut-0.25*led))
	# Its staff stands fast in the floor: it hangs on it, and tugs.
	var held := soft("held",1.0 if a.age < float(a.memory.get("stuck_until",-1.0)) else 0.0,9.0,dt)
	var tug := held*k*pow(maxf(0.0,sin(t*6.2)),3.0)
	b.shift[_i("hips")] += Vector3(0,-0.035*h*held,-0.03*h*tug)
	_bend("hips",Vector3(0.14*held-0.10*tug,0,0.05*tug))
	_bend("chest",Vector3(0.42*held-0.30*tug,0.20*held,0))
	_bend("head",Vector3(-0.30*held+0.15*tug,0,0.10*tug))
	_bend("arm_r1",Vector3(-0.20*held+0.15*tug,0,-0.50*held+0.12*tug))
	_bend("arm_r2",Vector3(0.20*held,0,-0.30*held))
	_bend("wand",Vector3(0.75*held,0,-0.35*held+0.10*tug))
	_bend("arm_l1",Vector3(-0.45*held,0.30*held,0.10*held))
	_glass_magic(dt,k)
	for i in 3:
		var id := "echo_%d" % (i+1)
		b.shift[_i(id)] += Vector3(sin(t*1.3+i*2.0),1.5*sin(t*1.7+i*2.4),cos(t*1.1+i))*h*0.022
		_bend(id,Vector3(0.2*sin(t*1.2+i),t*0.7+i,0.25*sin(t*0.9+i*1.7)))
	_bend("glints",Vector3(0,0.25*sin(t*0.6),0.05*sin(t*1.9)))
var _stride := 0.0


## Glass gathers at the hands before a fan. Follow the shots themselves:
## the second and third shard or reflection have no new creature telegraph.
func _glass_magic(dt: float, k: float) -> void:
	var m := a.memory
	var move := String(m.get("move",""))
	var fan := soft("fan",wind if move in ["shard_volley","shatter_burst"] else 0.0,10.0,dt)*k
	var firing := float(m.get("volley_at",0.0))
	if firing > 0.0 and firing != _volley_at:
		_thrown = t
	_volley_at = firing
	var fling := k*maxf(beat(t-_thrown,0.26),beat(a.age-float(m.get("burst_at",-INF)),0.54))
	var pane := soft("glass",1.0 if a.age < float(m.get("pane_until",-INF)) else wind if move == "mirror_pane" else 0.0,9.0,dt)*k
	_bend("arm_l1",Vector3(-0.25*pane,-0.22*fan,0.24*fan-0.28*fling-0.34*pane))
	_bend("arm_r1",Vector3(0,0.24*fan,-0.24*fan+0.22*fling))
	_bend("wand",Vector3(0.32*fling,0,0.23*fan))
	# The outgoing spell originates on the same side as the wizard's wand.
	var copies := int(m.get("copy_count",0))
	if copies > _copies:
		_returned = t
	_copies = copies
	var draw := soft("catch",wind if move == "reflection" else 0.0,14.0,dt)*k
	var send := beat(t-_returned,0.34)*k
	if draw+send > 0.001:
		var right := true
		if a.director is CreatureDirector and is_instance_valid(a.director.wizard):
			right = a.director.wizard.wand_side() != "L"
			if not a.active_part("arm_r" if right else "arm_l"):
				right = not right
		var sign_x := 1.0 if right else -1.0
		_bend("arm_r2" if right else "arm_l2",Vector3(-0.25*draw+0.20*send,-0.25*sign_x*send,0.34*sign_x*(draw-send)))
		_bend("chest",Vector3(0.10*send,sign_x*(0.12*draw-0.20*send),0))
	var crack := beat(a.age-float(m.get("cracked_at",-INF)),0.60)*k
	_bend("head",Vector3(-0.19*crack,0,0.22*crack))
	_bend("chest",Vector3(-0.20*crack,0,0.09*crack))


func limp() -> void:
	_bend("chest",Vector3(0.35,0,0.1))
	_bend("head",Vector3(0.5,0.2,0.15))
	_bend("arm_r1",Vector3(0.2,0,-0.4))
	_bend("arm_l1",Vector3(0.2,0,0.35))
	_bend("leg_l",Vector3(-0.25,0,0))

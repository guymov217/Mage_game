extends CreatureMotion
const Impact := preload("res://scripts/creatures/motion/impact_motion.gd")
## The Devouring Cloud. It boils: its eight heads swell and roll over one another in turn, round and round. Hungry, it is drawn
## in towards its own eye; before a blow it piles up and trembles; the blow bursts out of it. Its lightning whips as it hangs.
func pose(dt: float) -> void:
	var rear := wind*(1.0-fire)
	var hungry := soft("hungry",1.0 if a.memory.get("hungry",false) else 0.0,2.0,dt)
	var stiff := 0.25 if a.age < float(a.memory.get("frozen_until",-1.0)) else 1.0
	_roll += dt*(1.35+1.3*wind+0.8*hungry)*stiff
	var h := a.extent.y
	# Each blow gathers somewhere else in it: a bolt in the belly and then in the flank towards him, a rain in the sagging belly
	# that drags the crown down, hail in the rim as it curls under. Closing its eye it parts in the middle and the rim runs round.
	if wind > 0.02 and String(a.memory.get("storm_move","")) != "":
		_blow = a.memory.storm_move
	var bolts := 1.0 if _blow in ["storm_bolt","chain_storm"] else 0.0
	var heavy := 1.0 if _blow == "downdraft" else 0.0
	var hail := 1.0 if _blow == "hail_return" else 0.0
	var p := player()
	var parts := maxf(build("eye",dt),soft("parts",hungry,1.5,dt)*0.5)
	_roll += dt*2.2*parts*stiff
	for i in 8:
		var id := "lobe_%d" % (i+1)
		var way := b.at[_i(id)]-b.at[_i("core")]
		way = Vector3(way.x,way.y,0).normalized()
		var low := maxf(0.0,-way.y)
		var side := maxf(0.0,way.x*signf(p.x+0.001))
		var belly := smoothstep(0.0,0.6,wind)*(1.0-fire)
		var flank := smoothstep(0.45,1.0,wind)*(1.0-fire)
		grow(id,Vector3.ONE*(1.0+bolts*(0.26*low*belly*(1.0-0.6*flank)+0.30*side*flank)+heavy*0.34*low*belly-0.10*parts))
		b.shift[_i(id)] += a.extent.y*(way*(0.05*parts+bolts*(0.05*side*flank+0.09*side*fire))
			+Vector3.DOWN*heavy*(0.10*low+0.05)*belly+Vector3.DOWN*heavy*0.07*fire)
		_bend(id,Vector3(0,0,-signf(way.x+0.001)*hail*(0.42*belly*(1.0-low)-0.35*fire)))
	for i in 8:
		var id := "lobe_%d" % (i+1)
		var s := sin(_roll-i*TAU/8.0*2.0)
		var c := cos(_roll-i*TAU/8.0*2.0)
		var out := (b.frame[_i(id)].z).normalized()
		grow(id,Vector3(1.0+0.13*s+0.10*rear,1.0+0.13*s+0.10*rear,1.0+0.10*c-0.14*hungry+0.16*fire))
		b.shift[_i(id)] += out*h*(0.026*c+0.02*rear-0.035*hungry*(0.6+0.4*s)+0.04*fire)+Vector3.UP*h*0.02*rear*sin(t*21.0+i)
		_bend(id,Vector3(0.10*c,0.16*s,0.14*c))
	_bend("core",Vector3(0.05*sin(t*0.7),0.07*sin(t*0.5),0.05*sin(t*0.9)))
	var pull := 1.0+0.07*sin(_roll*2.0)+0.10*hungry*absf(sin(t*3.1))-0.10*rear+0.14*fire
	grow("eye",Vector3(pull,pull,1.0+0.10*sin(_roll*2.0-1.0)))
	for i in 3:
		_bend("bolt_%d" % (i+1),Vector3(0.20*sin(t*5.3-i),0,0.26*sin(t*4.1-i*1.2)+0.12*rear*sin(t*37.0)))
	_bend("fork_l",Vector3(0,0,0.35*sin(t*3.7)))
	_bend("fork_r",Vector3(0.2*sin(t*4.4),0,0.30*sin(t*3.3+1.0)))
	_discharge()


## Lightning gathers in a crook then lashes down. Hail loads the outer
## lobes, gusts sweep both forks together across the lane.
func _discharge() -> void:
	var h := Impact.blow(a,["sky_bolt","walking_bolts","hail_fall","hail_wall","gust_lanes"])
	if h.is_empty():
		return
	var k := Impact.stroke(h)
	if h.name in ["sky_bolt","walking_bolts"]:
		_bend("bolt_1",Vector3(-0.16,0.0,-0.24)*k)
		_bend("bolt_2",Vector3(0.27,0.0,0.54)*k)
		_bend("bolt_3",Vector3(-0.12,0.0,-0.44)*k)
		var flare := 0.33*k*Impact.flourish()
		_bend("fork_l",Vector3(0,0,-flare))
		_bend("fork_r",Vector3(0,0,flare))
	elif h.name == "gust_lanes":
		var path: Vector3 = a.torso.global_basis.orthonormalized().inverse()*h.dir
		var sweep := Vector3(path.z,0,-path.x)*0.48*k
		_bend("fork_l",sweep)
		_bend("fork_r",sweep)
		_bend("bolt_1",sweep*0.55)
	else:
		_bend("fork_l",Vector3(0,0,-0.42*k))
		_bend("fork_r",Vector3(0,0,0.42*k))
		for id: String in ["lobe_4","lobe_6"]:
			grow(id,Vector3(1.0,1.0+0.18*k,1.0+0.12*k))


var _roll := 0.0
var _blow := ""

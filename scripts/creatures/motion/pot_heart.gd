extends CreatureMotion
const Impact := preload("res://scripts/creatures/motion/impact_motion.gd")
## The Heart of the Pot. An old tree that wakes: the trunk sways and twists with the crown after it, the roots crawl and grip
## one after another, the two boughs are its arms, the jar swings under the right one, and the face frowns after the wizard.
## Before a blow it draws up and spreads its arms; the blow throws the whole crown forward. Laid open, it sags round its heart.
const TRUNK := ["trunk_1","trunk_2","trunk_3"]


func pose(dt: float) -> void:
	var m := a.memory
	open_ = soft("open",1.0 if int(m.get("stage",0)) == 2 else 0.0,2.5,dt)
	var hurt := float(m.get("heart_hits",0))
	var rage := soft("rage",minf(1.0,hurt*0.35),1.0,dt)
	var up := 1.0-0.7*open_
	var pace := 1.0+0.6*rage
	var rear := wind*(1.0-fire)
	var p := player()
	# Its trunk twists towards him; hiding its jar, it twists on away from him, and never brings the jar round again.
	var hides: bool = String(a.memory.get("guard","")) != "" or int(a.memory.get("stage",0)) == 1
	var look := soft("look",clampf(atan2(p.x,maxf(0.8,p.z)),-0.9,0.9)*(-0.25 if hides else 1.0-open_),2.0,dt)
	# The trunk: a slow sway that climbs it, a twist towards him, a rear and a throw.
	for i in 3:
		var k := (i+1)/3.0
		var s := t*0.9*pace-i*0.7
		_bend(TRUNK[i],Vector3(0.055*k*sin(s*0.8)-0.11*rear+0.17*fire*k+0.10*open_,look*0.22,0.075*k*sin(s)+0.07*open_*sin(t*0.6)))
	# Turning its jar away it winds itself up like a wrung cloth, root to crown, and unwinds past its rest.
	var wring := soft("wring",{"tell":-1.0,"turn":1.0}.get(String(a.memory.get("guard","")),0.0)*float(a.memory.get("guard_sign",0.0)),7.0,dt)
	for i in 3:
		_bend(TRUNK[i],Vector3(0.05*absf(wring),0.15*wring*(i+1)/3.0,0))
	_bend("crown",Vector3(0,0.22*soft("wring_late",wring,4.0,dt),0))
	# Its crown of thorns closes over the bare heart: the boughs draw together and up.
	var shut := soft("shut",1.0 if a.memory.get("crowned",false) else 0.0,3.0,dt)
	grow("crown",Vector3(1.0-0.12*shut,1.0+0.05*shut,1.0-0.12*shut))
	_bend("crown_l",Vector3(0,0,-0.45*shut))
	_bend("crown_r",Vector3(0,0,0.40*shut))
	_bend("crown_far",Vector3(0,0,0.35*shut))
	_bend("arm_l1",Vector3(0,0,-0.25*shut))
	# The crown lags behind it and shivers when it is hurt or about to strike.
	var shake := (0.05*rear+0.03*rage)*sin(t*23.0)
	_bend("crown",Vector3(0.06*sin(t*1.1-1.4)+0.12*fire,0.05*sin(t*0.7),0.08*sin(t*0.9-2.0)+shake))
	var breath := sin(t*1.25*pace)
	grow("crown",Vector3.ONE*(1.0+0.022*breath+0.05*rear-0.04*fire))
	_bend("crown_l",Vector3(0.05*sin(t*1.7),0,0.12*sin(t*1.3-1.0)+shake))
	_bend("crown_r",Vector3(0.05*sin(t*1.5+2.0),0,0.12*sin(t*1.2-2.2)-shake))
	_bend("crown_far",Vector3(0.10*sin(t*1.9),0,0.15*sin(t*1.6-0.8)))
	# Its arms: the left claws the air, the right carries the jar and guards it.
	for i in 3:
		var k := [0.5,0.8,1.2][i] as float
		var l := sin(t*1.15*pace-i*0.8)
		_bend("arm_l%d" % (i+1),Vector3(k*(0.12*sin(t*0.8-i)+0.35*rear*0.5-0.55*fire),0,k*(-0.15*l*up-0.34*rear+0.42*fire+0.22*open_)))
		_bend("arm_r%d" % (i+1),Vector3(k*(0.06*sin(t*0.9-i+1.0)-0.10*fire),0,k*(0.06*sin(t*1.0-i*0.8+1.6)*up+0.12*rear-0.14*fire-0.08*open_)))
	_bend("twig_l",Vector3(0.10*sin(t*1.4),0,0.16*sin(t*1.25-1.2)-0.2*rear+0.3*fire))
	_bend("jar",Vector3(0.11*sin(t*1.9),0,0.13*sin(t*2.5)))
	# The face.
	_bend("face",Vector3(0.10*sin(t*0.9)-0.16*rear+0.2*fire,look*0.35,0.09*sin(t*0.63)))
	var groan := maxf(0.0,sin(t*0.71))*maxf(0.0,sin(t*2.3))
	_bend("jaw",Vector3(soft("jaw",0.10+0.30*groan+0.55*rear+0.35*fire+0.4*open_,9.0,dt),0,0.05*sin(t*1.7)))
	# The roots grip in turn, as feet do; at a blow they all clench.
	for i in 6:
		var s := sin(t*0.95*pace-i*TAU/6.0)
		var lift := maxf(0.0,s)
		var side := cos(t*0.95*pace-i*TAU/6.0)
		nod("root_%d" % (i+1),-(0.17*lift+0.12*rear)*up)
		turn("root_%d" % (i+1),0.15*side*up)
		nod("toe_%d" % (i+1),(0.34*lift+0.30*rear-0.2*fire)*up)
		turn("toe_%d" % (i+1),0.20*cos(t*0.95*pace-i*TAU/6.0-0.8)*up)
	_claw()


## A single root jabs, a fan rakes sideways and a burst throws the claw out.
## The other bough is supporting the jar and must stay steady for aiming.
func _claw() -> void:
	var h := Impact.blow(a,["root_lane","root_fan","root_arms","crown_burst"])
	if h.is_empty():
		return
	var sweep := 0.0
	match String(h.name):
		"root_fan":
			sweep = 0.16
		"root_arms":
			sweep = 0.18*signf(float(h.spin))
		"crown_burst":
			sweep = -0.14
	var k := Impact.stroke(h)
	_bend("arm_l1",Vector3(0.055,-sweep,-0.13)*k)
	_bend("arm_l2",Vector3(0.04,-sweep*0.5,-0.08)*k)
	_bend("arm_l3",Vector3(0.0,0.0,0.16)*k)
	_bend("jaw",Vector3(0.19 if h.name == "crown_burst" else 0.08,0,0)*maxf(0.0,-k))
	_bend("twig_l",Vector3(0,0,-0.25*k*Impact.flourish()))


func limp() -> void:
	for id: String in ["arm_l2","arm_l3"]:
		_bend(id,Vector3(0.1,0,0.3))
	for id: String in ["arm_r2","arm_r3"]:
		_bend(id,Vector3(0.1,0,-0.2))
	_bend("jaw",Vector3(0.6,0,0))

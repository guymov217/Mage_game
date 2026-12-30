extends CreatureMotion
const Impact := preload("res://scripts/creatures/motion/impact_motion.gd")
## The Open Tome. It breathes: its boards flex, and a wave rolls out over the pages from the spine as if someone leafed through
## it. Its loose leaves turn and curl, the ribbon hangs out of it like a tongue and licks. Before a blow the boards draw back and
## the pages riffle; the blow snaps everything shut towards the wizard.
const SPINE := Vector3(0.0,0.73,-0.68)


## `up`: radians the outer end of a page or a board rises towards the reader.
func _lift(id: String, up: float) -> void:
	_bend(id,SPINE*(up if id.contains("_l") else -up))


func pose(dt: float) -> void:
	var rear := wind*(1.0-fire)
	open_ = soft("open",1.0 if int(a.memory.get("stage",0)) >= 2 else 0.0,2.0,dt)
	var breath := sin(t*1.5)
	var rush := 1.0+2.2*wind
	_leaf_t += dt*rush
	for w: String in ["l","r"]:
		var off := 0.0 if w == "l" else 1.1
		_lift("board_%s1" % w,0.07*breath-0.10*rear+0.16*fire)
		_lift("board_%s2" % w,0.10*sin(t*1.5-0.7)-0.16*rear+0.26*fire)
		for i in 3:
			# (each third of a page tops the one before it: a wave, not a flap)
			var s := _leaf_t*2.7-i*1.25+off
			_lift("page_%s%d" % [w,i+1],(0.09+0.05*i)*sin(s)+0.05+0.10*rear*sin(t*19.0-i)+0.22*fire)
			turn("page_%s%d" % [w,i+1],0.03*sin(_leaf_t*1.9+i))
			var c := _leaf_t*1.6-i*0.9+off*2.0
			_lift("leaf_%s%d" % [w,i+1],(0.20+0.13*i)*sin(c)+0.25*rear-0.45*fire)
			_bend("leaf_%s%d" % [w,i+1],Vector3(0.10*sin(c*0.7+i),0,0))
	# Its clap (memory.clap_k: under 0 the boards lie open past flat, over 0 they close on each other): the boards lead, every
	# page is a little later than the one before it, and the loose leaves come last.
	var k := float(a.memory.get("clap_k",0.0))
	var late := soft("clap",k,11.0,dt)
	var last := soft("clap_leaf",k,7.0,dt)
	var leaf := after("board_clap",0.10,0.7)
	var turned := sin(PI*rise) if act == "page_turn" else 0.0
	for w: String in ["l","r"]:
		_lift("board_%s1" % w,0.66*k)
		_lift("board_%s2" % w,0.34*k)
		for i in 3:
			_lift("page_%s%d" % [w,i+1],(late-k)*(0.22+0.10*i)+0.16*leaf*sin(t*30.0-i))
			_lift("leaf_%s%d" % [w,i+1],last*[0.62,0.20,0.10][i]+turned*[0.55,0.25,0.15][i])
	_bend("spine",Vector3(-0.16*maxf(0.0,-k)+0.14*maxf(0.0,late),0,0))
	for i in 3:
		_bend("mark_%d" % (i+1),Vector3(0.35*(late-k),0,0))
		_bend("mark_%d" % (i+1),Vector3(0.20*sin(t*2.2-i*0.9)-0.30*rear+0.55*fire,0,0.17*sin(t*1.6-i*0.8)))
	var gaze := soft("look",clampf(atan2(player().x,maxf(1.0,player().z)),-0.6,0.6),2.5,dt)
	_bend("spine",Vector3(0.05*sin(t*1.1)-0.07*rear+0.12*fire,gaze*0.25,0.06*sin(t*0.8)))
	b.shift[_i("sparks")] += Vector3(0.0,a.extent.y*0.02*sin(t*3.0),0.0)
	_bend("sparks",Vector3(0,0,0.16*sin(t*0.9)))
	_fold()


## A hall page rolls away from the half that is about to lift. Ink lines
## split the leaves outward, a blot gathers them in a narrow point.
func _fold() -> void:
	var h := Impact.blow(a,["page_turn","ink_blot","ink_lines"])
	if h.is_empty():
		return
	var k := Impact.stroke(h)
	var side := signf(float(h.at.z)-a.home.z)
	var curl := Impact.flourish()
	for w: String in ["l","r"]:
		var mirror := -1.0 if w == "l" else 1.0
		if h.name == "page_turn":
			# The hall's crease runs along world X. Match the motion to
			# the side actually marked, even if the player has crossed it.
			var sweep := a.torso.global_basis.orthonormalized().inverse()*Vector3.RIGHT*side*k
			_bend("page_%s2" % w,sweep*0.23)
			_bend("page_%s3" % w,sweep*0.34)
			_bend("leaf_%s2" % w,sweep*0.38)
		else:
			_lift("leaf_%s1" % w,k*(0.38 if h.name == "ink_blot" else -0.32))
			_lift("page_%s2" % w,0.21*k)
			turn("leaf_%s2" % w,mirror*0.30*k)
		_lift("leaf_%s3" % w,-0.40*k*curl)


var _leaf_t := 0.0


func limp() -> void:
	for w: String in ["l","r"]:
		_lift("board_%s2" % w,-0.12)
		for i in 3:
			_lift("page_%s%d" % [w,i+1],0.05)
			_lift("leaf_%s%d" % [w,i+1],-0.2)
	for i in 3:
		_bend("mark_%d" % (i+1),Vector3(0.12,0,0))

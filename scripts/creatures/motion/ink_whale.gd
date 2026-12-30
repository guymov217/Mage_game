extends CreatureMotion
const Impact := preload("res://scripts/creatures/motion/impact_motion.gd")
## The Ink Whale. The chest is what swims; from it one wave runs back to the flukes, larger and later the farther it goes, as a
## whale beats up and down. The head looks for him, the jaw sings, gapes before a blow and snaps on it, the fins scull and spread
## in the air. Thrown out on the stone it is a heavy animal out of water: it sags, heaves, slaps its tail and gapes for breath.
const TAIL := ["back","loin","tail","stock","fluke"]
const SPINE := ["head","neck","back","loin","tail","stock","fluke"]
var _beat := 0.0
var _slap := 0.0
var _leap := INF                    # how long ago it leapt, and ran its head into something
var _knock := INF
var _was := ""
var _crashes := 0


func pose(dt: float) -> void:
	var m := a.memory
	var mode := String(m.get("mode","breach"))
	var dazed: bool = mode == "breach" and a.age < float(m.get("dazed_until",-1.0))
	var air := soft("air",1.0 if mode in ["leap","surface","dive"] else 0.0,7.0,dt)
	open_ = soft("open",1.0 if dazed else 0.0,4.0,dt)
	var up := 1.0-open_
	# The beat: slow at rest, hard in a leap; its strength is its own, not only its speed's.
	_beat += dt*TAU*lerpf(float(row.beat_hz[0]),float(row.beat_hz[1]),clampf(speed/9.0+air*0.35+fire*0.5,0.0,1.0))
	var strong := lerpf(float(row.beat_rad[0]),float(row.beat_rad[1]),clampf(speed/9.0+air*0.5,0.0,1.0))*(1.0-0.75*open_)
	for i in TAIL.size():
		var k := (i+1.0)/TAIL.size()
		nod(TAIL[i],strong*(0.35+k)*sin(_beat-i*0.75)-0.10*wind*k+0.24*fire*k)
		turn(TAIL[i],0.20*(0.3+k)*sin(t*0.9-i*0.6)*up)
	nod("neck",-0.30*strong*sin(_beat+0.7))
	# It looks for him: blind to where it swims, never to where he stands.
	var p := player()
	var way := atan2(-p.z,maxf(0.6,absf(p.x)))*(1.0 if p.x > -2.0 else 0.35)
	var look := soft("look",clampf(way,-0.8,0.8)*up*(1.0-0.7*air),3.0,dt)
	turn("neck",look*0.55)
	turn("head",look*0.6)
	roll("neck",0.05*sin(t*0.7)*up)
	# The whole animal sways on its tail, rises on a breath, draws back before a blow and throws itself after it.
	var foot := b.at[_i("fluke")]
	lean("chest",foot,Vector3(0.10*sin(t*0.61)*up,0.0,(0.09*sin(_beat*0.5)+0.10*sin(t*0.83))*up*(1.0-air)+0.20*wind*(1.0-fire)-0.34*fire))
	b.shift[_i("chest")] += Vector3.UP*a.extent.y*(0.030*sin(t*1.3)*up-0.05*wind+0.03*fire)
	# Breath, song and blow. It rears before it strikes and comes down on it.
	var breath := sin(t*TAU*float(row.breath_hz)*(1.0+1.6*open_))
	grow("back",Vector3(1.0+0.035*breath,1.0+0.035*breath,1.0))
	var rear := wind*(1.0-fire)
	nod("neck",0.34*rear-0.55*fire+0.13*sin(t*0.9)*up)
	nod("head",0.26*rear-0.40*fire+0.12*sin(t*1.1-0.8)*up)
	var song := maxf(0.0,sin(t*0.83))*maxf(0.0,sin(t*3.1))*0.42
	var gape := (song+0.07)*up*(1.0-air)+0.95*rear+0.45*air*absf(sin(_beat*0.5))+open_*(0.30+0.24*breath)
	nod("jaw",-soft("jaw",gape*(1.0-0.9*fire),16.0 if fire > 0.3 else 8.0,dt))
	# A leap goes through it as one wave, the head first and the flukes last; coming down it is the head again that dips first.
	_leap += dt
	_knock += dt
	if mode == "leap" and _was != "leap":
		_leap = 0.0
	_was = mode
	var hits := int(m.get("crashes",0))+int(dazed)
	if hits > _crashes:
		_knock = 0.0
	_crashes = hits
	var falls := soft("falls",clampf(-a.torso.linear_velocity.y/7.0,0.0,1.0)*air,6.0,dt)
	for i in SPINE.size():
		var wave := beat(_leap-i*0.075,0.62)
		var after_ := beat(_leap-0.38-i*0.075,0.8)
		nod(SPINE[i],[0.34,0.30,0.16,0.18,0.20,0.24,0.32][i]*(wave-0.55*after_)-[0.20,0.22,0.08,0.06,0.0,-0.06,-0.10][i]*falls)
		# (Its head has met the stone: it stops, and all that comes behind it runs up into it.)
		nod(SPINE[i],[-0.55,0.42,-0.16,0.20,-0.18,0.24,-0.30][i]*beat(_knock-i*0.035,0.75))
	b.shift[_i("chest")] -= Vector3(a.extent.x*0.05,0,0)*beat(_knock,0.6)
	# The fins scull in turn, spread wide in the air and brace before a blow.
	for s: String in ["near","far"]:
		var side := 1.0 if s == "near" else -1.0
		var scull := sin(_beat*0.8+(0.0 if side > 0.0 else 0.9))
		for i in 3:
			var id := "fin_%s_%d" % [s,i+1]
			var k := [0.55,0.35,0.30][i] as float
			nod(id,k*(0.95*scull*(1.0-open_)+1.1*air+0.9*rear-1.0*fire-0.45*open_+0.12*breath*open_))
			turn(id,k*0.7*sin(_beat*0.8-i*0.7)*side)
	for i in 3:
		turn("dorsal_%d" % (i+1),0.26*(i+1)*0.6*sin(t*1.6-i*0.8))
		nod("dorsal_%d" % (i+1),0.22*(i+1)*0.6*sin(_beat-1.5-i*0.7))
	# Helpless: the whole length sinks, and now and then the tail comes up and falls.
	if open_ > 0.01:
		_slap = fmod(_slap+dt,1.55)
		var lift := pow(sin(PI*clampf(_slap/0.8,0.0,1.0)),1.4)*(1.0 if _slap < 0.52 else 1.25)
		nod("neck",-0.30*open_)
		nod("head",-0.22*open_+0.05*sin(t*9.0)*open_)
		roll("neck",0.16*sin(t*2.3)*open_)
		for i in TAIL.size():
			nod(TAIL[i],open_*(-0.10+0.26*lift*(0.4+0.2*i)))
			turn(TAIL[i],open_*0.13*sin(t*2.3-i*0.8))
	var lid := lids(dt)*lerpf(1.0,0.45,open_)*(1.0-0.35*rear)
	for e: String in ["eye_near","eye_far"]:
		grow(e,Vector3(1.0,1.0,1.0))
		b.size[_i(e)] = Vector3(1.0,lid,1.0)
	# The ink it stands in stays on the floor when it leaps, and draws together under it.
	var off := maxf(0.0,a.torso.global_position.y-a.extent.y*0.5-0.05)
	b.shift[_i("pool")] += a.torso.global_basis.inverse()*Vector3.DOWN*off
	grow("pool",Vector3.ONE*lerpf(1.0,0.45,clampf(off/2.5,0.0,1.0)))
	_breach(m,mode,dazed)


## Its fins pull water up and thrust down when the rim actually bursts.
## If the body is delayed under the floor, stay braced until it emerges.
## Being thrown onto the stone also sets 'breach' but is never an attack.
func _breach(m: Dictionary, mode: String, dazed: bool) -> void:
	if dazed or not m.has("since"):
		return
	var k := 0.0
	if mode == "surface" and m.get("move","") == "rim":
		k = smoothstep(0.0,0.8,(a.age-float(m.since))/maxf(0.01,float(m.rise_at)-float(m.since)))
	elif mode == "breach" and a.age-float(m.since) < 0.48:
		var age := a.age-float(m.since)
		k = lerpf(1.0,-1.0,smoothstep(0.0,0.1,age))*(1.0-smoothstep(0.12,0.48,age))
	else:
		return
	var sweep := Impact.flourish()
	for s: String in ["near","far"]:
		var side := 1.0 if s == "near" else -1.0
		_bend("fin_%s_1" % s,Vector3(-0.41,-0.16,0.0)*side*k)
		_bend("fin_%s_2" % s,Vector3(-0.20,0.0,0.0)*side*k)
		_bend("fin_%s_3" % s,Vector3(0.32,0.0,0.0)*side*k*sweep)
	for i in 3:
		_bend("dorsal_%d" % (i+1),Vector3(0,0,-0.17*k*sweep))


func limp() -> void:
	nod("neck",-0.32)
	nod("head",-0.30)
	nod("jaw",-0.42)
	for i in TAIL.size():
		nod(TAIL[i],-0.13)
	for s: String in ["near","far"]:
		for i in 3:
			nod("fin_%s_%d" % [s,i+1],-0.3)
	for e: String in ["eye_near","eye_far"]:
		b.size[_i(e)] = Vector3(1.0,0.12,1.0)

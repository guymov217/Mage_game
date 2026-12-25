extends CreatureMotion
## The Root Lurker. A snake that happens to be a plant: a slow S climbs the stalk without end, the hooked head hangs over him and
## follows him, every leaf stirs on its own stem and the roots knead the floor. It coils down before the snare and whips it out.
func pose(dt: float) -> void:
	var p := player()
	var way := soft("look",clampf(wrapf(atan2(p.x,p.z)-1.2,-PI,PI),-0.9,0.9),3.0,dt)
	var rear := wind*(1.0-fire)
	var fast := 1.0+1.2*wind
	for i in 7:
		var k := (i+1)/7.0
		var id := "stalk_%d" % (i+1)
		_bend(id,Vector3(0.12*k*cos(t*1.7-i*0.85),way*0.13,(0.10+0.07*k)*sin(t*1.7-i*0.85)))
		# Coil: the lower half folds back and the head comes down over it; the whip unrolls from the foot up.
		nod(id,(0.17 if i%2 else -0.21)*rear)
		_bend(id,Vector3(0.20*fire*k,0,-0.20*fire*k))
	_bend("hook",Vector3(-0.35*rear+0.75*fire+0.13*sin(t*2.6),0.16*sin(t*1.9),0.12*sin(t*2.1)))
	for i in 12:
		var id := "leaf_%d" % (i+1)
		nod(id,(0.24+0.12*wind)*sin(t*(2.1+0.13*i)*fast+i*1.7)-0.45*rear+0.5*fire)
		turn(id,0.17*sin(t*(1.6+0.11*i)+i*2.3))
	for i in 4:
		var s := t*1.4*fast-i*PI*0.5
		nod("root_%d" % (i+1),-0.22*maxf(0.0,sin(s))-0.18*rear)
		turn("root_%d" % (i+1),0.20*cos(s))


func limp() -> void:
	for i in 7:
		_bend("stalk_%d" % (i+1),Vector3(0.10,0,-0.14))
	for i in 12:
		nod("leaf_%d" % (i+1),0.5)

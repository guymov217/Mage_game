extends CreatureMotion
## The Wandering Echo. A sound has no rest: the wave runs through its curl from the foot to the tip, and its two copies repeat it
## late and smaller. It winds itself tight before it calls, and the call throws the whole curl open.
func pose(_dt: float) -> void:
	var rear := wind*(1.0-fire)
	var hush := 0.3 if String(a.memory.get("state","")) in ["silenced","frozen"] else 1.0
	_t += _dt*(1.0+1.6*wind)*hush
	var s := _t*3.4
	_bend("heart",Vector3(0.10*sin(s*0.5),0.12*sin(s*0.37),0.10*sin(s*0.6)))
	for i in 2:
		_bend("foot_%d" % (i+1),Vector3(0.10*cos(s+i),0.12*sin(s*0.8+i),(0.15+0.07*i)*sin(s+(i+1)*0.8)-0.16*rear+0.34*fire))
		_bend("after_%d" % (i+1),Vector3(0.10*cos(s-2.0),0,0.20*sin(s-2.2-i*0.8)+0.25*fire))
		_bend("again_%d" % (i+1),Vector3(0.10*cos(s-1.1),0,0.22*sin(s-1.3-i*0.8)+0.25*fire))
	for i in 4:
		_bend("curl_%d" % (i+1),Vector3(0.08*cos(s-i*0.8),0.10*sin(s*0.7-i),(0.12+0.05*i)*sin(s-(i+1)*0.85)+0.17*rear-0.30*fire))
	var ring := 1.0+0.05*sin(s)-0.12*rear+0.20*fire
	grow("lights",Vector3.ONE*ring)
	roll("lights",_t*0.6)
var _t := 0.0


func limp() -> void:
	for i in 4:
		_bend("curl_%d" % (i+1),Vector3(0.1,0,0.2))
	for i in 2:
		_bend("foot_%d" % (i+1),Vector3(0,0,-0.2))

extends "res://scripts/creatures/courses/course.gd"
## The Toad brews in its own belly. It leaps at him from anywhere in the hall, belly first, the shadow of the landing on the
## floor before it; and what it has brewed decides what the landing does. Amber: the slabs jump. Fire: the splash goes on
## burning where it fell. Frost: a wave runs out from it along the floor, to be jumped. Boiling: all it has left, leap after
## leap. After the last leap of a brew it sits there out of breath, mouth open, and there it can be hurt: twice, and it spits
## the brew out and mixes the next. Fed too much it bursts its brew just the same. A blow on the head ends the last one.
var bout := {}       # {phase, at, left, hurt, shade}


func falls(a: Creature) -> bool:
	if part >= row.brews.size()-1 and (bout.is_empty() or bout.phase == "winded"):
		return false
	if a.visual.cell_count() == 0:
		return false
	if part > 0 and (bout.is_empty() or bout.phase != "winded"):
		# (between two brews, or in the air: it only gulps, and goes for him)
		_mend(a)
		return true
	_mend(a)
	_spoil(a)
	return true


func _mend(a: Creature) -> void:
	var b = a.brain
	b.overload_t = -1.0
	a.memory.no_interrupt = false
	a.memory.jar = []
	a.memory.swallows = []
	if not a.active_part("head") or not a.active_part("jar") or a.lost_fraction() > 0.35:
		whole(a)


func brew() -> Dictionary:
	return row.brews[mini(part,row.brews.size()-1)]


func tick(_dt: float) -> void:
	if bout.is_empty() and now() > (num("first_s") if part == 0 else num("mix_s")) and not d.active.is_empty():
		var a: Creature = d.active[0]
		if not a.moves.busy() and a.brain.overload_t < 0.0 and (a.rx == null or not a.rx.busy()):
			bout = {"phase":"crouch","at":d.clock,"left":int(brew().leaps),"hurt":0}
			_crouch(a)


func _crouch(a: Creature) -> void:
	bout.phase = "crouch"
	bout.at = d.clock
	a.moves.interrupt("leap")
	ghost(a)
	a.memory.state = "slam"
	a.memory.gape = false
	if a.anim != null:
		a.anim.pose("belly_slam@ant1",0.3)
	var land: Dictionary = row.landing
	bout.shade = Ground.of(a).open(land,{"at":keep(him(),num("land_edge_m")),"tell":float(brew().tell),"look":brew().look,"school":brew().school,"cue":"windup",
		"track":func(h: Dictionary) -> void: h.at = keep(him(),num("land_edge_m"))})


func drives(a: Creature, dt: float) -> bool:
	if bout.is_empty():
		return false
	var b = a.brain
	b.clock += dt
	if a.rx != null and a.rx.lying() and bout.phase != "leap":
		return false
	var h: Dictionary = bout.shade
	var t: float = d.clock-float(bout.at)
	match String(bout.phase):
		"crouch":
			b.go("attack")
			a.face(h.at,dt*2.0)
			_sway(a,1.0+0.03*sin(t*30.0),1.0-0.14*minf(1.0,t*2.0))
			var left := Ground.eta(h)
			if left <= num("fly_s"):
				# Its aim is locked: it goes up now and comes down as the floor strikes.
				bout.fly = maxf(0.2,left)
				bout.from = a.pos()
				bout.phase = "leap"
				bout.at = d.clock
				if a.anim != null:
					a.anim.pose("belly_slam@str0",0.12)
				d.cue(a,"slam_leap")
		"leap":
			b.go("attack")
			var k := minf(1.0,t/float(bout.fly))
			var over: Vector3 = (bout.from as Vector3).lerp(flat(h.at)+U*a.home.y,k)+U*4.0*num("leap_m")*k*(1.0-k)
			slip(a,over,INF,dt)
			a.face(d.player(),dt*2.0)
			_sway(a,0.94-0.05*sin(k*PI),1.10+0.10*cos(k*PI))
			if h.phase != "tell":
				bout.phase = "sit"
				bout.at = d.clock
				_splash(a,h.at)
				bout.left -= 1
		"sit":
			_off(a,dt)
			var press := exp(-t*7.0)
			_sway(a,1.0+0.22*press,1.0-0.30*press)
			if t > float(brew().sit_s):
				if int(bout.left) > 0:
					_crouch(a)
				else:
					bout.phase = "winded"
					bout.at = d.clock
					a.memory.gape = true
					a.memory.state = "winded"
					Life.of(a).now("winded",num("winded_s"))
					if a.anim != null:
						a.anim.pose("tongue_lash@ant0",0.25)
					d.cue(a,"weakness")
		"winded":
			# It pants: the belly swells and sinks, the head hangs.
			b.go("hurt")
			a.face(d.player(),dt*0.5)
			_off(a,dt)
			var pant := sin(t*9.0)
			_sway(a,1.0+0.07*pant,0.94+0.05*pant)
			if t > num("winded_s"):
				bout.left = int(brew().leaps)
				a.memory.gape = false
				_crouch(a)
	return true


## It never sits on him: what it came down on it slides off.
func _off(a: Creature, dt: float) -> void:
	var gap := flat(a.pos())-him()
	if gap.length() < num("off_m"):
		var out := gap.normalized() if gap.length() > 0.05 else -flat(him()).normalized()
		slip(a,keep(him()+out*num("off_m"),num("land_edge_m"))+U*a.pos().y,num("off_mps"),dt)


func _sway(a: Creature, wide: float, high: float) -> void:
	a.memory.shape_k = {"stretch":Vector3(wide,high,wide),"rot":Vector3.ZERO,"rise":0.0}


## What this brew does where it lands.
func _splash(a: Creature, at: Vector3) -> void:
	var g := Ground.of(a)
	match String(brew().kind):
		"fire":
			g.open(row.puddle,{"at":flat(at)})
		"frost":
			for i in int(num("wave_rings")):
				g.open(row.wave,{"at":flat(at),"r0":float(row.landing.r1)+num("wave_m")*i,"r1":float(row.landing.r1)+num("wave_m")*(i+1),"wait":num("wave_gap_s")*i})
		"boil":
			g.open(row.puddle,{"at":flat(at)})
			g.open(row.wave,{"at":flat(at),"r0":float(row.landing.r1),"r1":float(row.landing.r1)+num("wave_m")})
	d.flash(flat(at)+U*0.3,Color(String(brew().tint)),1.0)


func guards(_a: Creature) -> bool:
	return part < row.brews.size()-1 or bout.is_empty() or bout.phase != "winded"


func took(a: Creature, school: String, _payload: String, _form: String, at: Vector3) -> bool:
	if bout.is_empty() or bout.phase != "winded":
		return false
	if part >= row.brews.size()-1:
		return false
	if int(bout.get("spell",-1)) == a.last_spell_id and a.last_spell_id > 0:
		return true
	bout.spell = a.last_spell_id
	bout.hurt += 1
	d.flash(at,Color(String(brew().tint)),0.6)
	a.kick((flat(a.pos()-d.player()).normalized()*1.2+U*1.0)*a.total_mass())
	if int(bout.hurt) >= int(brew().hurts):
		_spoil(a)
	elif school != "":
		bout.at = maxf(float(bout.at),d.clock-num("winded_s")+num("again_s"))   # (there is time for the second one)
	return true


## The brew goes sour: it retches it out and mixes the next.
func _spoil(a: Creature) -> void:
	turn(mini(part+1,row.brews.size()-1))
	Ground.of(a).cancel("toad_landing")
	bout = {}
	a.memory.state = "sit"
	a.memory.gape = false
	a.memory.erase("shape_k")
	a.memory.potion_tint = Color(String(brew().tint))
	d.cue(a,"swallow")
	for i in 6:
		d.flash(a.part_target("jar")+Vector3(rng.randf_range(-0.4,0.4),0.2*i,rng.randf_range(-0.4,0.4)),Color(String(brew().tint)),0.4)

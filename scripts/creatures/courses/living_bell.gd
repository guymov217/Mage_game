extends "res://scripts/creatures/courses/course.gd"
## The Bell comes off its beam. The answer that used to silence it breaks only the strap: it falls, and a bell on the floor is
## a wheel of bronze. It rocks, picks its line through him and rolls down it, through benches and screens, until something
## stops it; a blow while it takes its run costs it its count, and that roll is the last of the row. Whatever stops it makes
## it toll, rings that run over the floor with room to stand between them. Then it lies on its side and hums, its mouth to
## him: a blow there cracks it. Each crack goes farther round, and it rolls more often and faster, and tolls more rings; the
## third one goes all the way.
var roll := {}       # {phase, at, spin, lane, left, from, dir, far}
var crack := 0
var _shell := Vector3.INF
var _r := 0.8
var _cracks: VoxelShape
var _spell := -1


func falls(a: Creature) -> bool:
	if a.visual.cell_count() == 0 or crack >= int(num("cracks")):
		return false
	if roll.is_empty():
		_drop(a)
	return true


func _drop(a: Creature) -> void:
	turn(1)
	var b = a.brain
	a.moves.interrupt("mount")
	b.waves.clear()
	b.hum_left = -1.0
	b.swing = 0.0
	b.amp = 0.0
	a.memory.bell_wave = false
	a.memory.clapper_frozen_until = -1.0
	a.memory.strap_until = -1.0
	a.memory.state = "fallen"
	a.memory.one_piece = true      # (its headstock is bolted on: Creature._let_unheld)
	_shell = a.torso.to_local(a.part_target("shell"))
	var lo := INF
	var hi := -INF
	for k: Vector3i in a.visual.cells:
		if a._section(k) == "shell":
			lo = minf(lo,float(k.x))
			hi = maxf(hi,float(k.x))
	_r = clampf((hi-lo+1.0)*float(a.visual.voxel_m)*0.5,0.5,1.1)
	for part_: String in ["corbel","pennant"]:
		if a.active_part(part_):
			a.sever_piece(part_)
	ghost(a)
	d.cue(a,"creak")
	roll = {"phase":"fall","at":d.clock,"spin":0.0,"tip":0.0,"v":0.0,"p":a.torso.to_global(_shell),"dir":a.pos().direction_to(d.player()).slide(U).normalized(),"left":0}
	roll.shock = Ground.of(a).open(row.shock,{"at":flat(roll.p),"cue":"fall"})


func rolls() -> int:
	return int(row.rolls[mini(crack,row.rolls.size()-1)])


func fast() -> float:
	return num("roll_mps")*(1.0+num("faster")*crack)


func drives(a: Creature, dt: float) -> bool:
	if roll.is_empty():
		return false
	var b = a.brain
	b.clock += dt
	b.go("down")
	b.swing = 0.0
	var t: float = d.clock-float(roll.at)
	match String(roll.phase):
		"fall":
			# It hangs by a thread until the floor under it has shown the blow, then it drops and tips over.
			if roll.shock.phase != "tell" or Ground.eta(roll.shock) < num("drop_s"):
				roll.v += 9.81*2.2*dt
				roll.p.y = maxf(_r,float(roll.p.y)-float(roll.v)*dt)
				roll.tip = move_toward(float(roll.tip),1.0,dt*3.2)
			else:
				roll.tip = 0.10*sin(t*17.0)*minf(1.0,t*2.0)
			if float(roll.p.y) <= _r+0.001 and roll.shock.phase != "tell":
				d.cue(a,"land")
				roll.tip = 1.0
				_line(a)
		"rock":
			# Back and forth, wider and wider: it takes its run.
			sweep(roll.lane,fast())
			var k := clampf(t/float(roll.lane.near),0.0,1.0)
			roll.spin = float(roll.base)-(0.25+0.5*k)*sin(t*(7.0+4.0*k))
			roll.p = (roll.from as Vector3)+U*_r-(roll.dir as Vector3)*0.35*k*absf(sin(t*7.0))
			if t >= float(roll.lane.near):
				roll.phase = "roll"
				roll.at = d.clock
				d.cue(a,"slam")
		"roll":
			sweep(roll.lane,fast())
			var step := fast()*dt
			var ahead: Dictionary = d.projectiles._ray(flat(roll.p)+U*0.7,flat(roll.p)+U*0.7+(roll.dir as Vector3)*(_r+step+0.1))
			if not ahead.is_empty() and ahead.collider is Breakable and not ahead.collider.broken:
				ahead.collider.burst_now(ahead.position,roll.dir,120.0)
				ahead = {}
			roll.gone += step
			roll.p += (roll.dir as Vector3)*step
			roll.spin = float(roll.spin)+step/_r
			if float(roll.gone) >= float(roll.far) or not ahead.is_empty():
				_clang(a)
		"clang":
			# Stopped dead: it bounces back and shivers, and the toll runs out from it.
			var back := exp(-t*4.0)
			roll.p = (roll.stop as Vector3)-(roll.dir as Vector3)*0.5*(1.0-back)+U*0.16*absf(sin(t*13.0))*back
			roll.spin = float(roll.base)-0.7*(1.0-back)+0.06*sin(t*60.0)*back
			if t > float(roll.wait):
				roll.left -= 1
				if int(roll.left) > 0:
					_line(a,false)
				else:
					roll.phase = "hum"
					roll.at = d.clock
					roll.base = roll.spin
					Life.of(a).now("hum",num("hum_s"))
					d.cue(a,"hum")
		"hum":
			# On its side, its mouth to him, humming itself out.
			var to: Vector3 = (him()-flat(roll.p)).normalized()
			roll.face = (roll.get("face",roll.dir) as Vector3).slerp(to,minf(1.0,dt*2.2)).normalized()
			roll.spin = float(roll.base)+0.16*sin(t*5.0)
			roll.p.y = _r+0.03*absf(sin(t*31.0))
			if t > num("hum_s"):
				_line(a)
	_pose(a)
	_paint(a,t)
	return true


## The bronze where the wheel is: its mouth to the side while it rolls, to him while it lies.
func _pose(a: Creature) -> void:
	var dir: Vector3 = roll.dir
	var lying := dir.cross(U)
	if roll.phase == "hum":
		lying = -(roll.get("face",dir) as Vector3)
	elif roll.has("face"):
		roll.erase("face")
	var up := U.slerp(lying,float(roll.tip)).normalized() if absf(U.dot(lying)) < 0.999 else lying
	var fwd := dir if absf(dir.dot(up)) < 0.9 else up.cross(U).normalized()
	var side := up.cross(fwd).normalized()
	fwd = side.cross(up).normalized()
	var turned := Basis(up,-float(roll.spin)) if roll.phase != "hum" else Basis(up,0.3*sin(float(roll.spin)*2.0))
	var basis := turned*Basis(side,up,fwd)
	a.set_pose(Transform3D(basis,(roll.p as Vector3)-basis*_shell))
	for part_: VoxelPart in a.parts:
		if is_instance_valid(part_):
			part_.linear_velocity = Vector3.ZERO
			part_.angular_velocity = Vector3.ZERO
			part_.gravity_scale = 0.0


func _line(a: Creature, first := true) -> void:
	if first:
		roll.left = rolls()
	var from := flat(roll.p)
	var to := him()-from
	var dir := to.normalized() if to.length() > 0.3 else -from.normalized()
	var far := to.length()+num("past_m")
	var end := keep(from+dir*far)
	roll.merge({"phase":"rock","at":d.clock,"from":from,"dir":from.direction_to(end),"far":from.distance_to(end),"gone":0.0,"base":roll.spin},true)
	roll.lane = Ground.of(a).open(row.lane,{"at":from,"dir":roll.dir,"r1":roll.far,"cue":"creak"})
	sweep(roll.lane,fast())


func _clang(a: Creature) -> void:
	roll.phase = "clang"
	roll.at = d.clock
	roll.stop = roll.p
	roll.base = roll.spin
	var n := int(row.tolls[mini(crack,row.tolls.size()-1)])
	var gap := num("ring_gap_m")
	for i in n:
		var r0 := num("ring_from_m")+gap*2.0*i+(gap if int(roll.left)%2 == 0 else 0.0)
		Ground.of(a).open(row.ring,{"at":flat(roll.p),"r0":r0,"r1":r0+gap,"wait":num("ring_every_s")*i,"sound":row.ring.sound if i == 0 else ""})
	roll.wait = num("clang_s")+num("ring_every_s")*(n-1)
	d.cue(a,"toll")
	d.flash(roll.p,Color("ffe09d"),1.2)
	a.brain._ring(num("erase_m"),"self")
	a.brain.waves[-1].done = false


func tick(dt: float) -> void:
	if not roll.is_empty() and not d.active.is_empty():
		d.active[0].brain._waves(dt)   # (the toll still shakes a stroke out of his hand)


func guards(_a: Creature) -> bool:
	return not roll.is_empty() and (roll.phase != "hum" or crack < int(num("cracks"))-1)


func took(a: Creature, _school: String, _payload: String, form: String, at: Vector3) -> bool:
	if roll.is_empty():
		return false
	if _spell == a.last_spell_id and _spell > 0:
		return true
	_spell = a.last_spell_id
	if roll.phase != "hum":
		d.flash(at,Color("ffe09d"),0.3)
		if roll.phase == "rock" and form in ["bolt","burst","nova"] and int(roll.left) > 1:
			# Struck while it takes its run it loses the count: this roll is its last before it lies down.
			roll.left = 1
			roll.base = float(roll.base)-num("jolt")
			d.cue(a,"toll")
		return true
	crack += 1
	d.cue(a,"weakness")
	sound("world.column_crack",at)
	d.flash(at,Color("fff0c0"),0.9)
	roll.cracked = {"at":a.torso.to_local(at)}
	if crack >= int(num("cracks")):
		a.memory.died = "cracked"
		if is_instance_valid(_cracks):
			_cracks.queue_free()
		for mine: VoxelPart in a.parts:
			if is_instance_valid(mine):
				mine.gravity_scale = 1.0
		d.defeat(a)
		return true
	_line(a)
	return true


## The cracks: dark seams with light in them, from the lip toward the crown, one more for each blow.
func _paint(a: Creature, t: float) -> void:
	if d.yard.headless or crack == 0:
		return
	if not is_instance_valid(_cracks):
		_cracks = VoxelShape.new()
		a.add_child(_cracks)
		_cracks.top_level = true
	_cracks.global_transform = a.torso.global_transform
	var out := []
	for c in crack:
		var seed_ := 2.1*c+0.4
		for i in 16:
			var f := i/15.0
			var ang := seed_+0.22*sin(i*1.9+c)+0.35*f*c
			var r := _r*lerpf(1.0,0.62,f)+0.02
			var y := lerpf(-0.75,0.55,f)*_r
			out.append([_shell+Vector3(cos(ang)*r,y,sin(ang)*r),0.075,Color("ffb45a").lerp(Color("fff0c0"),0.5+0.5*sin(t*9.0+i)),1.6,0.0])
	_cracks.set_cubes(out)

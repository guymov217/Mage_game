extends "res://scripts/duel/pairs/loom_wisp.gd"
## A travelling wisp is vulnerable to light. A landed well instead bends
## optical casts into the centre. Its gravity is one short horizontal tug.
const Sink := preload("res://scripts/duel/pairs/lens_sink.gd")
const Lamps := preload("res://scripts/duel/pairs/snuffer_lamps.gd")
const Cargo := preload("res://scripts/duel/pairs/hour_cargo.gd")
const RIM := Color("eedbb7")
const DUSK := Color("b17ad6")
var claims := {}
var tugs := {}
var bends := []
var hooded := {}
var _scan := 0.0
var _flash := 0


func start() -> void:
	add_to_group(Sink.WELLS)
	super()


func plume(q: Dictionary) -> void:
	q["lens"] = Tuning.f("combo.dark_well.lens_m")*(0.69 if q.kind=="wall" else 1.0)
	if q.kind=="raise":
		q.lens *= 1.18
	q["reach"] = minf(float(cfg.well_m),float(q.r)+0.65)
	note("well",q.at)


func nova() -> void:
	super()
	_bloom(wave,float(cfg.well_m),"centre")


func _active(q: Dictionary) -> bool:
	return not retired and q.alive and age>=float(q.armed) and age<float(q.end) and (q.kind!="coat" or coat>0.0)


func find_path(c: Node,a: Vector3,b: Vector3,flash: bool) -> Dictionary:
	if flash and spec.form=="burst" and _flash!=0 and _flash!=c.get_instance_id():
		return {}
	var axis := a.direction_to(b)
	var distance := a.distance_to(b)
	var best := INF
	var answer := {}
	for q: Dictionary in mounts:
		if not _active(q):
			continue
		var centre: Vector3 = q.at
		var offset := centre-a
		var along := clampf(offset.dot(axis),0.0,distance)
		var side := (a+axis*along).distance_squared_to(centre)
		var r2 := float(q.lens)*float(q.lens)
		if side>=r2:
			continue
		# A little way into the visible disc, before the contact point.
		var bend := maxf(0.0,along-sqrt(r2-side)*0.79)
		if bend>=best:
			continue
		var turn := a+axis*bend
		if not sees(turn,centre):
			continue
		best = bend
		answer = {"cast":self,"turn":turn,"core":centre,"axis":axis,"flash":flash}
	return answer


func consume_path(c: Node,path: Dictionary) -> void:
	if retired or path.get("cast")!=self:
		return
	if path.flash and spec.form=="burst":
		_flash = c.get_instance_id()
	if bends.size()<7:
		bends.append({"a":path.turn,"b":path.core,"t":age,"d":path.axis})
	note("flash_eaten" if path.flash else "ray_eaten",path.turn)


func _nearest(at: Vector3,light := false) -> Dictionary:
	var best := INF
	var ans := {}
	for q: Dictionary in mounts:
		if not _active(q) or (q.kind=="coat" and not light):
			continue
		var r := float(q.lens) if light else float(q.reach)
		var dist := at.distance_squared_to(q.at)
		if dist<r*r and dist<best and sees(at,q.at):
			best = dist
			ans = q
	return ans


func _refresh_lamps() -> void:
	for id: int in hooded.keys():
		var lamp: Light3D = hooded[id]
		if not is_instance_valid(lamp) or _nearest(lamp.global_position,true).is_empty():
			Lamps.release(lamp,get_instance_id())
			hooded.erase(id)
	for lamp: Light3D in Lamps.fixtures(court):
		if hooded.has(lamp.get_instance_id()) or _nearest(lamp.global_position,true).is_empty():
			continue
		if Lamps.claim(lamp,get_instance_id(),court):
			hooded[lamp.get_instance_id()] = lamp
			note("extinguished",lamp.get_instance_id())


func _collect() -> void:
	var count := 0
	for obj: Node in get_tree().get_nodes_in_group(&"ammo"):
		if count>=7:
			break
		if not Cargo.available(self,obj):
			continue
		var b := obj as Breakable.Piece
		if b.freeze or b.linear_velocity.length()>5.4:
			continue
		var q := _nearest(b.global_position+UP*0.08)
		if q.is_empty():
			continue
		var gap := ((q.at as Vector3)-b.global_position).slide(UP)
		if gap.length()<0.17:
			continue
		var dv := (gap.limit_length(1.83)-b.linear_velocity.slide(UP)).limit_length(0.49)
		b.apply_central_impulse(dv*b.mass)
		count += 1
		note("debris",b.get_instance_id())


func _allowed_tug(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not home.can_hit(f) or f==source or friend(f):
		return false
	if blocked.has(f.get_instance_id()) or Knockback.guarded(f) or DuelDodge.passing(f) or is_instance_valid(f.grabbed_by):
		return false
	if f.state in ["down","rising"] or not is_instance_valid(f.torso):
		return false
	if f is Creature:
		var beast := f as Creature
		if beast.boss or beast.reactor().guarded() or int(beast.memory.get("summoner",-1))==source.slot:
			return false
	return home.room.yields(f)>0.0


func _offer(f: Fighter) -> void:
	var id := f.get_instance_id()
	if claims.has(id) or not _allowed_tug(f) or Tuning.i("combo.zone_control_hits")<1:
		return
	var q := _nearest(f.torso.global_position)
	if q.is_empty():
		return
	claims[id] = true
	var span := minf(float(cfg.drag_s),float(q.end)-age)*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<0.066 or not RuneTrap.claim_control(f,span):
		return
	tugs[id] = {"f":f,"q":q,"end":age+span}
	note("drawn",id)


func _guide(grip: Dictionary,dt: float) -> bool:
	var f: Fighter = grip.f
	var q: Dictionary = grip.q
	if not _active(q) or age>=float(grip.end) or not _allowed_tug(f):
		return false
	var pos := f.torso.global_position
	if pos.distance_to(q.at)>float(q.reach) or not sees(pos,q.at):
		return false
	var d := ((q.at as Vector3)-pos).slide(UP)
	var strength := minf(1.0,spec.power*Tuning.f("combo.payload_share"))
	var wanted := d.normalized()*minf(d.length()*4.9,float(cfg.pull_mps)*strength)
	wanted += f.torso.linear_velocity.slide(UP)*Tuning.f("combo.min_move_mult")
	return carry(f,wanted.limit_length(Tuning.f("combo.max_push")),float(cfg.accel)*strength,dt)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school=="levitation":
		for f: Fighter in others():
			if not is_instance_valid(f.torso) or f.torso.global_position.distance_to(at)>r+0.63 or not sees(at,f.torso.global_position):
				continue
			var id := f.get_instance_id()
			claims[id] = true
			if tugs.erase(id):
				note("freed",id)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	while not bends.is_empty() and age-float(bends[0].t)>0.21:
		bends.pop_front()
	if age>=_scan:
		_scan = age+float(cfg.scan_s)
		if not mounts.is_empty() or not hooded.is_empty():
			_refresh_lamps()
		if not mounts.is_empty():
			_collect()
			for f: Fighter in others():
				_offer(f)
	for id: int in tugs.keys():
		if not _guide(tugs[id],dt):
			tugs.erase(id)


func busy() -> bool:
	return super() or not tugs.is_empty() or not bends.is_empty()


func retire() -> void:
	for lamp: Light3D in hooded.values():
		Lamps.release(lamp,get_instance_id())
	hooded.clear()
	tugs.clear()
	bends.clear()
	super()


func _exit_tree() -> void:
	if not retired:
		retire()
	super()


func paint(out: Array) -> void:
	super(out)
	var shift := 0.0 if _quiet else age*1.89
	for q: Dictionary in mounts:
		if not q.alive:
			continue
		var r := float(q.lens)*clampf((age-float(q.start))*5.1,0.25,1.0)
		var core: Vector3 = q.at
		var axis := flat_aim().cross(UP)
		var normal := (flat_aim()+UP*0.44).normalized()
		if _active(q):
			out.append(VoxelShape.cube(core,r*0.51,Night.INK[0],0.0))
		for n in 3:
			var cross_ := normal.rotated(axis,n*0.71)
			for j in 27:
				var d := axis.rotated(cross_,j*TAU/27.0+shift)
				var a := core+d*(r*(0.41+0.183*n))
				var color := RIM if j%9==0 else (DUSK if (j+n)%5==0 else Night.INK[1])
				out.append(VoxelShape.cube(a,r*(0.083+n*0.014),color,0.0))
		for j in 12:
			var d := axis.rotated(UP,2.4*j+shift)
			var u := fposmod(j*0.38+shift*0.18,1.0)
			var at := core+d*r*(1.12-u*0.71)+UP*r*(0.52-u)
			out.append(VoxelShape.cube(at,0.077,Night.INK[2],0.0))
	for q: Dictionary in bends:
		var mid: Vector3 = q.a+q.d*0.39
		for j in 12:
			var u := j/11.0
			var a: Vector3 = q.a.lerp(mid,u)
			var b: Vector3 = mid.lerp(q.b,u)
			out.append(VoxelShape.cube(a.lerp(b,u),0.091,RIM,0.75))
	for lamp: Light3D in hooded.values():
		if not is_instance_valid(lamp):
			continue
		var q := _nearest(lamp.global_position,true)
		if q.is_empty():
			continue
		var at := lamp.global_position
		for j in 7:
			var u := j/7.0
			out.append(VoxelShape.cube(at.lerp(q.at,u)+UP*0.31*sin(u*PI),0.078,RIM,0.24))

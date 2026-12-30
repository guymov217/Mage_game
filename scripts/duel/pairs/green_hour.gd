extends "res://scripts/duel/pairs/amber_window.gd"
## Healing stays on the arena clock. Losing blood uses the victim's
## bubble clock. A pulse is spent even when its patient has left.
var patients := {}
var tendrils := {}
var buds := []
var hush := {}
var next_search := 0.0


func sheltered_bleed(f: Fighter) -> float:
	if retired or not Suture.friendly(self,f) or hush.has(f.get_instance_id()):
		return 1.0
	for q: Dictionary in pockets:
		if occupied(f,q) and not q.get("scorched",false):
			return clockwork.speed(f)
	return 1.0


func _stitch(f: Fighter,again: bool) -> void:
	if ev.has_meta(&"ord_bloom_patient") and (not is_instance_valid(f) or ev.get_meta(&"ord_bloom_patient")!=f.get_instance_id()):
		return
	var cuts := Suture.wounds(f)
	if cuts.is_empty() or not Suture.close(cuts[0]):
		return
	var p: VoxelPart = cuts[0]
	buds.append({"p":p,"born":age})
	splash(p.global_position,UP,7,1.31,0.056,[accent,Art.HONEY,paint_edge],0.89)
	note("midpoint" if again else "stitched",p.get_instance_id())


func _shelter(f: Fighter,q: Dictionary) -> void:
	if ev.has_meta(&"ord_bloom_patient") and (not is_instance_valid(f) or ev.get_meta(&"ord_bloom_patient")!=f.get_instance_id()):
		return
	if not Suture.friendly(self,f) or not occupied(f,q) or q.get("scorched",false):
		return
	var id := f.get_instance_id()
	if patients.has(id) or hush.has(id):
		return
	var mid := (float(q.born)+float(q.end))*0.5
	patients[id] = {"f":f,"q":q,"mid":mid,"done":age>=mid}
	_stitch(f,false)


func _soak(f: Fighter,p: VoxelPart,q: Dictionary) -> void:
	if not _allowed(f) or not _live(p) or q.get("scorched",false) or p.fighter!=f:
		return
	var id := f.get_instance_id()
	if tendrils.has(id) or hush.has(id):
		return
	var k := float(cfg.damp_w)*Tuning.f("combo.payload_share")
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p,k)
	else:
		return
	tendrils[id] = {"p":p,"f":f,"end":q.end}
	note("coated",id)


func prepare(f: Fighter,p: VoxelPart,_h: HitEvent,_axis: Vector3,_k: float,q: Dictionary) -> void:
	_soak(f,p,q)


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if f!=source and Suture.friendly(self,f) and _live(p) and p.fighter==f:
		var id := f.get_instance_id()
		if not _touched.has(id) and home.can_hit(f):
			_touched[id] = true
			var a := f.torso.global_position
			var q := _pocket(a,a)
			if not q.is_empty():
				_sync(0.0)
				_shelter(f,q)
		return
	super(f,p,at,d,k)


func clothe() -> void:
	var a := source.torso.global_position
	var q := _pocket(a,a)
	if not q.is_empty():
		q["worn"] = true
		q.r = 0.74
		_shelter(source,q)


func _trigger() -> void:
	super()
	if trap.is_empty() or age<float(trap.arm):
		return
	for f: Fighter in Growth.bodies():
		if not Suture.friendly(self,f) or f.in_air() or flat_gap(f,trap.at)>float(trap.r) or not sees(trap.at+UP*0.14,f.torso.global_position):
			continue
		var a: Vector3 = trap.at+UP*0.85
		trap.clear()
		_pocket(a,a)
		note("sprung",f)
		return


func advance(dt: float) -> void:
	super(dt)
	for p: SolidPieces.Piece in thrown:
		if p.caster!=source or not p.in_flight() or not sees(p.pos,p.pos+p.vel*dt*2.5):
			continue
		var hit := meet_friend(p)
		if not hit.is_empty():
			_contact(p,hit,float(p.get_meta(&"hour_shot",1.0)))
	for q: Dictionary in pockets:
		if q.get("worn",false) and coat>0.0:
			q.a = source.torso.global_position
			q.b = q.a
	if not pockets.is_empty() and age>=next_search:
		next_search = age+float(cfg.scan_s)
		for f: Fighter in Growth.bodies():
			if not is_instance_valid(f) or not f.alive:
				continue
			for q: Dictionary in pockets:
				if not occupied(f,q) or q.get("scorched",false):
					continue
				if Suture.friendly(self,f):
					_shelter(f,q)
				elif _allowed(f):
					_soak(f,f.torso,q)
				break
	for row: Dictionary in patients.values():
		if row.done or age<float(row.mid):
			continue
		row.done = true
		if not is_instance_valid(row.f) or not Suture.friendly(self,row.f) or hush.has(row.f.get_instance_id()):
			continue
		if row.q in pockets and not row.q.get("scorched",false) and occupied(row.f,row.q):
			_stitch(row.f,true)
	buds = buds.filter(func(x):return _live(x.p) and age-float(x.born)<0.47)


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	for q: Dictionary in pockets:
		var a := closest(q,at)
		if at.distance_to(a)<=r+0.24 and sees(at,a):
			q["scorched"] = true
			note("burnt",a)
	for f: Fighter in Growth.bodies():
		if not home.can_hit(f) or not is_instance_valid(brushes(f,at,r)):
			continue
		var id := f.get_instance_id()
		if (tendrils.has(id) or patients.has(id)) and sees(at,f.torso.global_position):
			hush[id] = true
			note("burnt",id)


func picture(out: Array,t: float) -> void:
	var x := flat_aim().cross(UP)
	if spec.form=="wall" and not retired:
		# A high arch of paired leaves marks the stitching shelter.
		for site: Dictionary in sites:
			var fork: Vector3 = site.at+UP*1.48
			Ink.line(out,fork-UP*0.81,fork,0.106,paint_edge)
			for side: float in [-1.0,1.0]:
				var branch := x*side
				var bud := fork+branch*0.48+UP*(0.83+0.046*sin(t*3.0+side))
				var vein := fork.lerp(bud,0.53)
				for wing: float in [-1.0,1.0]:
					var edge := vein+(branch-UP*0.53)*wing*0.19
					Ink.line(out,fork,edge,0.153,paint_edge,0.44)
					Ink.line(out,edge,bud,0.14,accent,0.78)
				out.append(VoxelShape.cube(bud,0.15,Art.HONEY,0.84))
	for q: Dictionary in pockets:
		if q.get("scorched",false):
			continue
		var root: Vector3 = q.a-UP*minf(float(q.r)*0.59,0.77)
		for i in 5:
			var dir := x.rotated(UP,TAU*i/5.0+t*0.56)
			var elbow := root+dir*0.37+UP*0.52
			var end := elbow+dir*(0.26+sin(t*4.1+i)*0.066)+UP*0.41
			Ink.line(out,root,elbow,0.097,paint_edge,0.53)
			Ink.line(out,elbow,end,0.083,accent,0.91)
			Ink.line(out,end,elbow+UP*0.27,0.066,Art.HONEY,0.82)
	for q: Dictionary in tendrils.values():
		if not is_instance_valid(q.f) or not _live(q.p) or age>=float(q.end) or hush.has(q.f.get_instance_id()):
			continue
		var a: Vector3 = q.p.global_position
		for i in 5:
			var dir := x.rotated(UP,i*2.4+t)
			var tip := a+dir*0.34-UP*(0.21+sin(t*5.3+i)*0.11)
			Ink.line(out,a+UP*0.25,tip,0.082,paint_edge,0.69)
			out.append(VoxelShape.cube(tip,0.089,Art.FOAM,1.27))
	for q: Dictionary in buds:
		if not _live(q.p):
			continue
		for n in 4:
			var a: Vector3 = q.p.global_position+x*(n-1.5)*0.114
			Ink.line(out,a-UP*0.14+x*0.069,a+UP*0.18-x*0.069,0.062,accent,1.31)
			out.append(VoxelShape.cube(a+UP*0.24,0.061,Color("dc5250"),0.63))

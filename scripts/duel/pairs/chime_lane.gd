extends "res://scripts/duel/pairs/pressure_front.gd"
## The bright lanes follow sampled solid ground. The entrance alarm
## is silent between steps, and each plate remembers its own cells.
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const TAG := &"ord_sapphire"
const AZURE := Color("3976f3")
var tiles := []
var plates := []
var listeners := {}
var alarm_at := 0.0


func release_look() -> Dictionary:
	return {"chunks":[SKY,AZURE],"light":MINT,"sparks":[MINT,Color.WHITE],"n":14}


func initial(q: Dictionary) -> void:
	q["metal"] = Forge.pick(q.f,q.p,q.at,float(cfg.plate_m))


func heard(q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	_alarm(f,p.global_position)
	var c: Dictionary = q.metal
	if p.has_meta(TAG) or not Forge.attached(c):
		return
	if not c.ad.on[c.ci]:
		var other := Forge.pick(f,p,p.to_global(c.lp),float(cfg.plate_m))
		if other.is_empty() or not is_same(c.ad,other.ad):
			return
		c = other
	if not Forge.take(self,c):
		return
	var cells := {}
	for item: Array in f._armor_near(p,c.lp,float(cfg.patch_m)*f.S):
		if is_same(item[0],c.ad) and not c.ad.get("anvil",{}).has(item[1]) and c.ad.on[item[1]]:
			cells[int(item[1])] = c.ad.pts[item[1]]
			if cells.size()>=int(cfg.plate_n):
				break
	if cells.is_empty():
		Forge.release(self,c)
		return
	c.ad["sapphire_cells"] = cells
	p.set_meta(TAG,self)
	plates.append({"c":c,"cells":cells,"end":age+float(cfg.field_s),"crack":false})
	note("faceted",p)


func _intact(q: Dictionary) -> bool:
	var c: Dictionary = q.c
	return Forge.live(self,c) and eligible(c.f) and c.p.has_meta(TAG) and c.p.get_meta(TAG)==self and is_same(c.ad.get("sapphire_cells",{}),q.cells)


func struck_gem(p: VoxelPart,j: float,at := Vector3.INF) -> void:
	if j<float(cfg.blunt_j):
		return
	for q: Dictionary in plates:
		if q.c.p!=p or not _intact(q):
			continue
		# A torso contains many cells. A blow to the back cannot
		# shatter a small sapphire inlay on the front.
		if not at.is_finite() or _touches(q,at,0.13):
			q.crack = true


func _touches(q: Dictionary,at: Vector3,r: float) -> bool:
	var p: VoxelPart = q.c.p
	for i: int in q.cells:
		if q.c.ad.on[i] and p.to_global(q.cells[i]).distance_to(at)<=r:
			return true
	return false


func _end_plate(q: Dictionary,crack: bool) -> void:
	plates.erase(q)
	var c: Dictionary = q.c
	var real := crack and _intact(q) and bool(Data.material("sapphire").get("brittle",false))
	if c.p!=null and is_instance_valid(c.p) and c.p.has_meta(TAG) and c.p.get_meta(TAG)==self:
		c.p.remove_meta(TAG)
	if is_same(c.ad.get("sapphire_cells",{}),q.cells):
		c.ad.erase("sapphire_cells")
	Forge.release(self,c)
	if real:
		for i: int in q.cells:
			if c.ad.on[i]:
				c.f._knock_plate(c.p,c.ad,i,UP,0.0,false)
		note("shattered",c.p)
		cue("splinter_burst",c.p.global_position)
		splash(c.p.global_position,UP,10,1.64,0.04,[AZURE,SKY])


func _alarm(f: Fighter,a: Vector3) -> void:
	if not eligible(f):
		return
	var id := f.get_instance_id()
	if listeners.has(id) and age<listeners[id].next:
		return
	Reveal.mark(self,f)
	listeners[id] = {"f":f,"until":age+float(cfg.ping_s),"next":age+float(cfg.chime_s),"at":a,"last":a}
	note("rang",a)
	if age>=alarm_at:
		cue("snow_glint",a)
		alarm_at = age+0.077


func _clear(id: int) -> void:
	Reveal.clear(self,listeners[id].f)
	listeners.erase(id)


func _tile(at: Vector3,origin: Vector3,d: Vector3) -> void:
	if tiles.size()>=int(cfg.tile_n):
		return
	var p := ground(at,2.77)
	if not p.is_finite() or absf(at.y-p.y)>2.41 or not sees(origin,p+UP*0.13):
		return
	for q: Dictionary in tiles:
		if p.distance_to(q.at)<float(cfg.pitch_m)*0.64:
			return
	var ray := PhysicsRayQueryParameters3D.create(p+UP*0.11,p-UP*0.14,MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<0.78:
		return
	tiles.append({"at":p,"d":d,"rid":hit.rid,"born":age,"end":age+float(cfg.field_s),"ring":-1.0})
	note("sapphire",p)


func _touch_arc(q: Dictionary,old: float,now: float) -> void:
	super(q,old,now)
	if muted or q.blocked or q.seed or tiles.size()>=int(cfg.tile_n) or now<float(q.get("tile_at",0.0)):
		return
	q.tile_at = now+float(cfg.pitch_m)
	if not q.ring:
		_tile(q.at,q.from,q.dir)
	elif now>=float(q.reach)-float(cfg.pitch_m):
		for i in 16:
			var d := flat_aim().rotated(UP,TAU*i/16.0)
			_tile(q.from+d*now,q.from,d)


func _new_site(at: Vector3,r: float,k: float) -> void:
	super(at,r,k)
	_tile(at+UP*0.14,at+UP*0.5,flat_aim())


func _stable(q: Dictionary) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(q.at+UP*0.1,q.at-UP*0.14,MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.rid==q.rid


func advance(dt: float,read: bool) -> void:
	super(dt,read)
	for q: Dictionary in plates.duplicate():
		if q.crack or age>=q.end or not _intact(q):
			_end_plate(q,q.crack)
	for id: int in listeners.keys():
		var q: Dictionary = listeners[id]
		if not eligible(q.f) or age>=q.until:
			_clear(id)
	if not read or tiles.is_empty():
		return
	var bodies := others()
	for q: Dictionary in tiles.duplicate():
		if age>=q.end or not _stable(q):
			tiles.erase(q)
			continue
		for f: Fighter in bodies:
			if not eligible(f) or f.in_air() or flat_gap(f,q.at)>float(cfg.tile_m):
				continue
			var p := leg(f)
			if not is_instance_valid(p) or absf(q.at.y-p.global_position.y)>0.92 or not sees(q.at+UP*0.076,p.global_position):
				continue
			var state: Dictionary = listeners.get(f.get_instance_id(),{})
			if not state.is_empty() and (age<state.next or state.last.distance_to(p.global_position)<0.12):
				continue
			if f.torso.linear_velocity.slide(UP).length()<float(cfg.step_mps):
				continue
			# A new overlay may be closer to the foot than the old
			# sounding floor. The actual standing surface owns this step.
			var ray := PhysicsRayQueryParameters3D.create(p.global_position+UP*0.04,p.global_position-UP*1.16,MASK)
			var below := get_world_3d().direct_space_state.intersect_ray(ray)
			if below.is_empty() or below.rid!=q.rid:
				continue
			q.ring = age
			_alarm(f,p.global_position)


func _touch_gems(at: Vector3,r: float,crack: bool) -> void:
	for q: Dictionary in plates.duplicate():
		if not _intact(q):
			continue
		var p: Vector3 = q.c.p.to_global(q.c.lp)
		if _touches(q,at,r+0.13) and sees(at,p):
			_end_plate(q,crack)
	for q: Dictionary in tiles.duplicate():
		if at.distance_to(q.at)<=r+0.29 and sees(at+UP*0.09,q.at+UP*0.09):
			tiles.erase(q)
			note("broken" if crack else "undone",q.at)


func unmake(at: Vector3,r: float) -> void:
	_touch_gems(at,r,false)


func felt(school: String,at: Vector3,r: float,j: float,from: Vector3) -> void:
	super(school,at,r,j,from)
	if school=="sound" or (school in ["earth","metal","arcane"] and j>=float(cfg.blunt_j)):
		_touch_gems(at,r,true)


func active() -> bool:
	return super() or not tiles.is_empty() or not plates.is_empty() or not listeners.is_empty()


func retire() -> void:
	for id: int in listeners.keys():
		_clear(id)
	for q: Dictionary in plates.duplicate():
		_end_plate(q,false)
	tiles.clear()
	super()


func _flame(out: Array,at: Vector3,k: float,t: float,seed: int) -> void:
	for i in 3:
		var d := flat_aim().rotated(UP,seed+i*TAU/3.0)
		var mid := at+UP*k*0.43+d*0.24
		Ink.line(out,at,mid,0.098,AZURE)
		Ink.line(out,mid,at+UP*k,0.074,MINT)


func _details(out: Array,t: float) -> void:
	super(out,t)
	for q: Dictionary in tiles:
		var axis: Vector3 = (q.d as Vector3).slide(UP).normalized()
		var side := axis.cross(UP)
		var a: Vector3 = q.at+UP*0.045
		for i in 3:
			var offset := axis*(i-1)*0.19
			var v := side*(0.37 if i==1 else 0.24)
			var ring_age := age-float(q.ring)
			var ringing := ring_age>=0.0 and ring_age<0.24
			if i==1 and ringing:
				# The centre key rises only when the actual support rings.
				var high := 0.116 if quiet else 0.14*sin(PI*ring_age/0.24)
				Ink.line(out,a-v,a-v+UP*high,0.064,AZURE)
				Ink.line(out,a+v,a+v+UP*high,0.064,AZURE)
				offset += UP*high
			Ink.line(out,a+offset-v,a+offset+v,0.077,MINT if ringing else AZURE)
		if age>=q.ring and age-q.ring<0.24:
			var height := 0.36 if quiet else (age-float(q.ring))*2.7
			out.append(VoxelShape.cube(a+UP*height,0.15,Color.WHITE,0.88))
	for q: Dictionary in plates:
		if _intact(q):
			for i: int in q.cells:
				if q.c.ad.on[i]:
					out.append(VoxelShape.cube(q.c.p.to_global(q.cells[i]),0.057,SKY if i%3==0 else AZURE,0.81))

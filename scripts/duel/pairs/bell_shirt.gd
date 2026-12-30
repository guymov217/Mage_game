extends "res://scripts/duel/pairs/wearable_bead.gd"
## A real garment moves the bell. A second, paid piece of the cast
## can bite its wearer only once, on a later concussion or a Nova.
const Layer := preload("res://scripts/duel/pairs/tincture_layer.gd")
const Pen := preload("res://scripts/duel/pairs/private_stroke.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const TAG := &"ord_sapphire"
const POST := &"ord_sounding_post"
const BLUE := Color("5264ff")
const DEW := Color("82f7fa")
var bells := []
var panels := []
var signs := []
var checked := {}


func bead_ink() -> Color:
	return BLUE


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	# Snapshot the actual fitting before yielding to body_affected.
	if not eligible(f) or not is_instance_valid(p):
		return null
	var old := Plate.pick(f,p,at,maxf(0.12,p.half_ext.length()*1.16),false)
	var locked := p.has_meta(&"transmute_locked")
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null and pending.has(h.get_instance_id()):
		var stamp: Dictionary = pending[h.get_instance_id()]
		stamp["old"] = old
		stamp["locked"] = locked
	return h


func _bind(q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if not eligible(f) or not is_instance_valid(p) or p.has_meta(TAG) or p.fighter!=f or p.missing or p.severed or p.freeze or p.stone or checked.has(f.get_instance_id()):
		return
	var old_cell: Dictionary = q.get("old",{})
	if q.get("locked",true) or p.has_meta(&"transmute_locked") or (not old_cell.is_empty() and not Plate.attached(old_cell)):
		return
	var a := Layer.fit(self,f,p,q.at,float(cfg.kg_share),float(cfg.cap_kg))
	if a.is_empty():
		return
	if old_cell.is_empty()!=a.cell.is_empty() or (not old_cell.is_empty() and not is_same(old_cell.ad,a.cell.ad)):
		Layer.release(self,a)
		return
	checked[f.get_instance_id()] = true
	var old := ""
	if not a.cell.is_empty():
		old = String(a.cell.ad.mat)
		a.cell.ad.mat = "sapphire"
		f._armor_dirty = true
		f.armor_changed()
	p.set_meta(TAG,self)
	var b := {"a":a,"local_contact":p.to_local(q.at),"base":old,"end":age+float(cfg.sing_s),"next":age,"dim":0.0,"revealed":false,"crack":false,"at":p.global_position,"quiet":0.0}
	bells.append(b)
	note("fitted",p)
	if spec.form in ["nova","rune"]:
		b.crack = true


func _whole(q: Dictionary) -> bool:
	var a: Dictionary = q.a
	return Layer.live(self,a) and eligible(a.f) and a.p.has_meta(TAG) and a.p.get_meta(TAG)==self and (a.cell.is_empty() or a.cell.ad.mat=="sapphire")


func _remove(q: Dictionary) -> void:
	bells.erase(q)
	var a: Dictionary = q.a
	if q.revealed:
		Reveal.clear(self,a.f)
	if is_instance_valid(a.p) and a.p.has_meta(TAG) and a.p.get_meta(TAG)==self:
		a.p.remove_meta(TAG)
	if not a.cell.is_empty() and a.cell.ad.get("forge_owner",0)==get_instance_id() and a.cell.ad.mat=="sapphire":
		a.cell.ad.mat = q.base
		if is_instance_valid(a.f):
			a.f._armor_dirty = true
			a.f.armor_changed()
	Layer.release(self,a)


func struck_gem(p: VoxelPart,j: float,_at := Vector3.INF) -> void:
	if j>=float(cfg.shatter_j):
		for q: Dictionary in bells:
			if q.a.p==p and _whole(q):
				q.crack = true


func _break(q: Dictionary) -> void:
	if not _whole(q) or not bool(Data.material("sapphire").get("shatter",false)):
		_remove(q)
		return
	var f: Fighter = q.a.f
	var p: VoxelPart = q.a.p
	var at := p.to_global(q.local_contact)
	var d := at.direction_to(p.global_position)
	if not q.a.cell.is_empty():
		at = p.to_global(q.a.cell.lp)
		d = at.direction_to(p.global_position)
	if d.is_zero_approx():
		d = flat_aim()
	_remove(q)
	var h := blow(f,p,at,d,budget*float(cfg.shard_k),"alchemy","stab")
	if h==null:
		return
	pending.erase(h.get_instance_id())
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.stab_m))
	if not f is Creature:
		var length := minf(0.114,0.032+float((SolidPieces.r("lodge.proud_max_m") as Dictionary).get(SolidPieces.part_group(String(p.part_name)),0.078)))
		var cubes := []
		for i in 4:
			cubes.append(VoxelShape.cube(Vector3(0.0,0.0,(i-1.5)*length*0.25),length*(0.21+0.032*i),BLUE if i%2 else DEW,0.79))
		court.solid.after_strike(h,p,{"mat":"glass_shard","school":"alchemy","form":spec.form,"cast":cast_id,"caster":source,"owner_id":get_instance_id(),"kind":"point","size_m":length,"thick_m":length*0.32,"mass_kg":minf(0.044,h.mass_kg),"cubes":cubes})
	note("shard",p)
	cue("splinter_burst",at)
	splash(at,-d,8,1.54,0.044,[BLUE,DEW])


func _chime(at: Vector3) -> void:
	cue("snow_glint",at)
	signs.append({"at":at,"born":age})
	note("chime",at)


func _moving(q: Dictionary) -> bool:
	var p: VoxelPart = q.a.p
	var pen := Pen.pen(self,q.a.f)
	return p.linear_velocity.length()>Tuning.f("combo.chime.move_threshold") or p.angular_velocity.length()>float(cfg.turn_rps) or (pen!=null and pen.drawing)


func _ring(q: Dictionary) -> void:
	if not _whole(q) or age>=q.end:
		_remove(q)
		return
	if q.crack:
		_break(q)
		return
	if q.revealed and age>=q.dim:
		Reveal.clear(self,q.a.f)
		q.revealed = false
	if age<q.next or age<q.quiet or not _moving(q):
		return
	q.next = age+float(cfg.repeat_s)
	q.dim = age+float(cfg.ping_s)
	q.revealed = true
	Reveal.mark(self,q.a.f)
	_chime(q.a.p.global_position)


func obstacle(b: Breakable,a: Vector3,_normal: Vector3,_way: Vector3) -> void:
	if retired or not is_instance_valid(b) or not court.is_ancestor_of(b) or b.broken or b.is_queued_for_deletion() or b.has_meta(POST) or b.has_meta(&"ord_living_pier") or b.kind not in ["stone","marble","wood"] or panels.size()>=int(cfg.panel_n):
		return
	var size := Growth.box_of(b).size
	if size.length()>float(cfg.panel_m) or size.y<0.49:
		return
	panels.append({"b":b,"at":a,"end":age+float(cfg.sing_s),"kind":b.kind,"next":age,"quiet":0.0})
	b.set_meta(POST,self)
	b.kind = "glass"
	b.hit.connect(_knock)
	note("crystal",b)


func _knock(b: Breakable,at: Vector3,_power: float,_d: Vector3) -> void:
	for q: Dictionary in panels:
		if q.b==b and _real(q) and age>=q.next and age>=q.quiet:
			_chime(at)
			q.next = age+float(cfg.repeat_s)


func _real(q: Dictionary) -> bool:
	return is_instance_valid(q.b) and q.b.is_inside_tree() and not q.b.broken and not q.b.is_queued_for_deletion() and q.b.kind=="glass" and q.b.has_meta(POST) and q.b.get_meta(POST)==self


func _free_panel(q: Dictionary,crack: bool) -> void:
	panels.erase(q)
	if not is_instance_valid(q.b):
		return
	if q.b.hit.is_connected(_knock):
		q.b.hit.disconnect(_knock)
	if not q.b.has_meta(POST) or q.b.get_meta(POST)!=self:
		return
	var live := _real(q)
	q.b.remove_meta(POST)
	if live and crack:
		q.b.collapse(q.at,flat_aim(),Breakable.J_MIN)
		note("glass",q.at)
	elif live:
		q.b.kind = q.kind


func _near(q: Dictionary,at: Vector3,r: float) -> bool:
	var box := Growth.box_of(q.b)
	var point := at.clamp(box.position,box.end)
	var shape: CollisionShape3D = q.b.whole_shape
	if is_instance_valid(shape) and shape.shape is CylinderShape3D:
		var shaft := shape.shape as CylinderShape3D
		var local := shape.to_local(at)
		point = shape.to_global(local.slide(UP).limit_length(shaft.radius)+UP*clampf(local.y,-shaft.height*0.5,shaft.height*0.5))
	elif is_instance_valid(shape) and shape.shape is BoxShape3D:
		var extent := (shape.shape as BoxShape3D).size*0.5
		point = shape.to_global(shape.to_local(at).clamp(-extent,extent))
	if at.distance_to(point)>r+0.07:
		return false
	var ray := PhysicsRayQueryParameters3D.create(at,point,MASK,[q.b.get_rid()])
	return at.is_equal_approx(point) or get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func attend(_dt: float) -> void:
	for q: Dictionary in bells.duplicate():
		_ring(q)
	for q: Dictionary in panels.duplicate():
		if age>=q.end or not _real(q):
			_free_panel(q,false)
		elif age>=q.next and age>=q.quiet:
			for f: Fighter in others():
				if eligible(f) and not f.in_air() and f.torso.linear_velocity.slide(UP).length()>Tuning.f("combo.chime.move_threshold") and _near(q,f.torso.global_position,0.53):
					_chime(f.torso.global_position)
					q.next = age+float(cfg.repeat_s)
					break
	signs = signs.filter(func(s):return age-s.born<float(cfg.ping_s))


func _reached(q: Dictionary,at: Vector3,r: float) -> bool:
	return _whole(q) and at.distance_to(q.a.p.global_position)<=r+0.22 and sees(at,q.a.p.global_position)


func felt(school: String,at: Vector3,r: float,power: float,from: Vector3) -> void:
	super(school,at,r,power,from)
	if school=="sound":
		for q: Dictionary in bells:
			if _reached(q,at,r):
				q.crack = true
		for q: Dictionary in panels.duplicate():
			if _real(q) and _near(q,at,r):
				_free_panel(q,true)


func gust(at: Vector3,r: float) -> void:
	for q: Dictionary in bells:
		if _reached(q,at,r):
			q.quiet = age+float(cfg.hush_s)
			if q.revealed:
				Reveal.clear(self,q.a.f)
				q.revealed = false
			note("hushed",q.a.p)
	for q: Dictionary in panels:
		if _real(q) and _near(q,at,r):
			q.quiet = age+float(cfg.hush_s)


func reverse_wear(at: Vector3,r: float) -> void:
	for q: Dictionary in bells.duplicate():
		if _reached(q,at,r):
			_remove(q)
			note("restored",at)
	for q: Dictionary in panels.duplicate():
		if _real(q) and _near(q,at,r):
			_free_panel(q,false)


func lasting_wear() -> bool:
	return not bells.is_empty() or not panels.is_empty() or not signs.is_empty()


func release_wear() -> void:
	for q: Dictionary in bells.duplicate():
		_remove(q)
	for q: Dictionary in panels.duplicate():
		_free_panel(q,false)
	signs.clear()


func details(out: Array) -> void:
	for q: Dictionary in bells:
		if not _whole(q):
			continue
		var p: VoxelPart = q.a.p
		var sounding: bool = q.revealed and age<q.dim and age>=q.quiet
		var swivel := 0.0 if quiet or not sounding else sin(29.0*(float(q.dim)-age))*0.089
		var hook := p.to_global((Vector3.FORWARD-UP*0.25)*p.half_ext)
		var bob := hook-UP*0.132+p.global_basis.x*swivel
		Etch.line(out,hook,bob,0.037,DEW if sounding else BLUE,0.51)
		out.append(VoxelShape.cube(bob,0.086,Color("ffcf75") if sounding else BLUE,0.75))
		for i in 7:
			var d := Vector3(cos(i*TAU/7.0),0.0,sin(i*TAU/7.0))
			var a := p.to_global((d+UP*0.71)*p.half_ext)
			var b := p.to_global((d-UP*0.42)*p.half_ext)
			Etch.line(out,a,b,0.059,BLUE,0.61)
			out.append(VoxelShape.cube(b-UP*0.044,0.068,DEW,1.11))
	for q: Dictionary in panels:
		if _real(q):
			for i in 4:
				var a: Vector3 = q.at+flat_aim().cross(UP)*(i-1.5)*0.14
				Etch.line(out,a-UP*0.22,a+UP*(0.25+0.14*(i%2)),0.083,BLUE,0.8)
	for q: Dictionary in signs:
		var k := (age-float(q.born))/float(cfg.ping_s)
		for i in 6:
			var d := flat_aim().rotated(UP,i*TAU/6.0)
			var a: Vector3 = q.at+UP*k*0.59+d*(0.15+0.34*k)
			Etch.line(out,a,a+UP*(1.0-k)*0.23,0.044,DEW,0.96)

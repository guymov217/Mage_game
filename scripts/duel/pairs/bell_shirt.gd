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
	b["wind"] = 0.0
	b["fired"] = false
	b["ready"] = age+float(cfg.repeat_s)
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


# The clapper takes two running beats to swing all the way back.
# Read the wizard's intent AND the movement it actually produced.
# A hit, drawing gesture, moving floor or idle ragdoll cannot wind it.
const Echo := preload("res://scripts/duel/pairs/echo_bank.gd")
var flights := []


func _runaway(q: Dictionary,dt: float) -> void:
	if q.fired or not is_instance_valid(q.a.cloth):
		return
	var f: Fighter = q.a.f
	var runner := f.get_parent() as Wizard
	if runner==null or runner.f!=f or not f.alive or not mobile(f) or f.state!="stand" or age<q.quiet or age<q.ready or f.torso.freeze:
		q.wind = 0.0
		return
	var wish := runner.move_world.slide(UP)
	var pace := Knockback.com_velocity(f).slide(UP)
	if wish.length_squared()<0.36 or pace.dot(wish.normalized())<1.1:
		if q.wind>=0.5:
			note("brake",q.a.p)
		q.wind = 0.0
		return
	var before: float = q.wind
	q.wind = minf(1.0,before+dt/(2.0*float(cfg.repeat_s)))
	var p: VoxelPart = q.a.p
	var pin := p.to_global(q.a.cloth.lay.pos[q.a.seed])
	if before<0.5 and q.wind>=0.5:
		note("winding",pin)
		if DisplayServer.get_name()!="headless":
			Sfx.play("bell",pin,0.24)
	if q.wind<1.0:
		return
	q.fired = true
	q.wind = 0.0
	var aim := pace.normalized()
	if warded(f,aim,pin,"sound"):
		return
	var speed := minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps))
	# It is the heavy alchemical casting snapping against cloth, not
	# a second, ranged sound pulse. Match the physical key's material.
	var gain := Tuning.f("knockback.gain_hit")*Knockback.school_k("alchemy")
	if gain<=0.0 or speed<=0.0:
		return
	var upstroke := (aim+UP*0.53).normalized()
	# No extra wound. The pin stays on the same patch, so a player
	# may still shatter it with one of the usual paid counters.
	var paid := Knockback.push_only(f,Knockback.body_mass(f)*speed/gain,upstroke,pin,"alchemy",false,p)
	if paid<=0.0:
		return
	note("peal",{"at":pin,"part":str(p.part_name),"way":aim,"cap":speed})
	cue("brand_clang",pin)
	if f.state=="down":
		flights.append(Echo.start(self,f))
	if not quiet:
		splash(pin,-aim,8,1.5,0.045,[BLUE,DEW,BELL_BRASS],0.24)


func _ring(q: Dictionary,dt := 0.0) -> void:
	if not _whole(q) or age>=q.end:
		_remove(q)
		return
	if q.crack:
		_break(q)
		return
	if q.revealed and age>=q.dim:
		Reveal.clear(self,q.a.f)
		q.revealed = false
	if dt>0.0:
		_runaway(q,dt)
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


func attend(dt: float) -> void:
	for i in range(flights.size()-1,-1,-1):
		if not Echo.step(self,flights[i]):
			flights.remove_at(i)
	for q: Dictionary in bells.duplicate():
		_ring(q,dt)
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
	return not flights.is_empty() or not bells.is_empty() or not panels.is_empty() or not signs.is_empty()


func release_wear() -> void:
	flights.clear()
	for q: Dictionary in bells.duplicate():
		_remove(q)
	for q: Dictionary in panels.duplicate():
		_free_panel(q,false)
	signs.clear()


# Each row of the hollow casting has a radius, a drop from the loop
# and a facet count. Keep the flared rim open for the swinging clapper.
const BELL_ROWS := [
	[0.041,0.100,6],[0.082,0.129,11],[0.101,0.168,13],
	[0.106,0.212,14],[0.111,0.256,15],[0.126,0.297,16],
	[0.151,0.331,19],[0.188,0.362,24],[0.194,0.395,24],
]
const BELL_BRASS := Color("ffb52b")
const BELL_EDGE := Color("fff1a4")
const BELL_SHADE := Color("a55421")
var _bell_shell := []


func _bell_casting() -> Array:
	if not _bell_shell.is_empty():
		return _bell_shell
	for row in BELL_ROWS.size():
		var level: Array = BELL_ROWS[row]
		var radius := float(level[0])
		var count := int(level[2])
		var brass := row in [0,1,6,8]
		for i in count:
			var angle := TAU*i/count
			var offset := Vector3(sin(angle)*radius,float(level[1]),cos(angle)*radius)
			# A fixed enamel highlight on both faces stays readable in shadow.
			var shine := cos(2.0*angle+0.99)
			var ink := Color("2359c8") if shine>0.0 else Color("152877")
			if brass:
				ink = BELL_EDGE if shine>0.77 else BELL_BRASS if shine>-0.41 else BELL_SHADE
			elif row==7:
				ink = Color("263b83") if shine>0.0 else Color("101845")
			elif shine>0.82:
				ink = DEW if row<4 else Color("51baff")
			_bell_shell.append([offset,ink,row])
	return _bell_shell


func _bell_art(out: Array,q: Dictionary) -> void:
	var p: VoxelPart = q.a.p
	var local: Vector3 = q.local_contact
	if is_instance_valid(q.a.cloth) and q.a.seed>=0:
		local = q.a.cloth.lay.pos[q.a.seed]
	elif not q.a.cell.is_empty():
		local = q.a.cell.lp
	var pin := p.to_global(local)
	var outward := (pin-p.global_position).slide(UP)
	var owner_: Fighter = q.a.f
	if is_instance_valid(owner_.torso):
		var from_chest := (pin-owner_.torso.global_position).slide(UP)
		if from_chest.length_squared()>0.001:
			outward = from_chest
	outward = -flat_aim() if outward.length_squared()<0.0001 else outward.normalized()
	var wind := clampf(float(q.get("wind",0.0)),0.0,1.0)
	var live: bool = q.revealed and age<q.dim and age>=q.quiet
	var hot := bool(q.get("fired",false))
	var beat := clampf((float(q.dim)-age)/float(cfg.ping_s),0.0,1.0) if live else 0.0
	var amp := 0.0 if quiet else maxf(beat,wind)
	var phase := age*18.0
	var side := outward.cross(UP)
	var down := (-UP+outward*0.19+side*(sin(phase)*0.58*amp)).normalized()
	var across := side.slide(down).normalized()
	var face := down.cross(across)
	var k := 1.0 if quiet else 1.0+0.37*wind
	# Keep the loop attached even on a low shin. A short lifted bracket
	# lets the rim clear the floor without moving the true contact.
	var pivot := pin+outward*(0.155*k)+UP*0.054
	pivot.y = maxf(pivot.y,owner_.ground_level+0.53*k)
	var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
	if eye!=null:
		var lens: Dictionary = Tuning.value("lab.eye")
		var distance := eye.global_position.distance_to(pivot+down*0.26*k)
		k *= smoothstep(float(lens.near_m),float(lens.clear_m),distance)
	if k<0.04:
		return
	var frame := Basis(across,down,face).scaled(Vector3.ONE*k)
	Etch.line(out,pin,pivot,0.054*k,Color("6d3140"),0.25)
	out.append(VoxelShape.cube(pin,0.081*k,BELL_BRASS,0.69))
	Etch.line(out,pivot-across*0.049*k,pivot+across*0.056*k,0.039*k,BELL_EDGE,0.70)
	for hand: int in [-1,1]:
		var a := pivot+across*0.055*hand*k
		Etch.line(out,a,a+down*0.106*k,0.041*k,BELL_BRASS,0.60)
	var glow := 0.35 if quiet else amp
	var tint := Color("ff652b") if hot else BELL_EDGE
	for cell: Array in _bell_casting():
		var row: int = cell[2]
		var light := 0.55 if row in [0,1,6,8] else 0.39
		var ink: Color = cell[1]
		if row==7 and (live or wind>0.0):
			ink = tint if wind>0.72 or hot else DEW
			light = 0.99+0.36*glow
		out.append(VoxelShape.cube(pivot+frame*cell[0],(0.056 if row!=7 else 0.058)*k,ink,light))
	# The clapper swings a fraction behind the body, striking the lip.
	var hinge := pivot+down*(0.242*k)
	var bob := hinge+(down+across*0.72*amp*sin(phase-1.42)).normalized()*0.235*k
	Etch.line(out,hinge,bob,0.042*k,BELL_SHADE,0.32)
	out.append(VoxelShape.cube(bob,0.093*k,BELL_BRASS,0.78))
	out.append(VoxelShape.cube(bob+(face+down)*0.035*k,0.049*k,BELL_EDGE,1.03))
	if live and not quiet:
		var star := pivot+frame*Vector3(-0.119,0.311,0.111)
		var span := 0.091*k*sin(PI*beat)
		for axis: Vector3 in [across,down]:
			Etch.line(out,star-axis*span,star+axis*span,0.031*k,Color.WHITE,1.37)


func _bell_note(out: Array,q: Dictionary) -> void:
	var u := clampf((age-float(q.born))/float(cfg.ping_s),0.0,1.0)
	var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
	var side := eye.global_basis.x if eye!=null else flat_aim().cross(UP)
	var offset := 0.0 if quiet else sin(PI*u)*0.14
	var rise := 0.37 if quiet else 0.19+0.53*u
	var head: Vector3 = q.at+UP*rise+side*(0.27+offset)
	var top := head+UP*0.223+side*0.075
	Etch.line(out,head+side*0.046,top,0.042,DEW,1.08)
	Etch.line(out,top,top+side*0.125-UP*0.065,0.056,DEW,1.08)
	out.append(VoxelShape.cube(head,0.092,BELL_BRASS,1.03))
	out.append(VoxelShape.cube(head-side*0.048-UP*0.014,0.078,BELL_EDGE,1.03))


func details(out: Array) -> void:
	for q: Dictionary in bells:
		if _whole(q):
			_bell_art(out,q)
	for q: Dictionary in panels:
		if _real(q):
			for i in 4:
				var a: Vector3 = q.at+flat_aim().cross(UP)*(i-1.5)*0.14
				Etch.line(out,a-UP*0.22,a+UP*(0.25+0.14*(i%2)),0.083,BLUE,0.8)
	for q: Dictionary in signs:
		_bell_note(out,q)

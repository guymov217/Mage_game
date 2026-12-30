extends RefCounted
## One physical facet per drawing. A stopped ray cannot emit through it,
## and a consumed ray does not also burn through the original light path.
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const Socket := preload("res://scripts/duel/pairs/emerald_socket.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const DARK := Color("790726")
const RED := Color("f50c3d")
const WHITE := Color("ffd3a7")
const UP := Vector3.UP
var mount := {}
var beams := []
var used := {}
var claimed := false
var dark_until := 0.0


static func redirect(ray: Node,a: Vector3,b: Vector3,k: float) -> bool:
	if not is_instance_valid(ray) or ray.retired or not is_instance_valid(ray.source) or not ray.source.alive or k<=0.0 or not a.is_finite() or not b.is_finite() or a.distance_squared_to(b)<0.0004:
		return false
	if not Data.material("ruby").get("lasing",false):
		return false
	var nearest := INF
	var skin: Node
	var at := Vector3.INF
	for other: Node in ray.home._alive():
		if other==ray or other.retired or not other.has_method(&"ruby_site"):
			continue
		var pos: Vector3 = other.ruby_site(ray,a,b)
		if pos.is_finite() and a.distance_to(pos)<nearest:
			nearest = a.distance_to(pos)
			at = pos
			skin = other
	if not is_instance_valid(skin):
		return false
	return skin.gem.cast_red(skin,ray,at,a.direction_to(b),k)


func _wear(c: Node,f: Fighter) -> Dictionary:
	var w := Socket.wand(f)
	if not is_instance_valid(w) or w.has_meta(&"ord_gem_owner"):
		return {}
	var slots := []
	var saved := {}
	var pts := w.voxel_places()
	for i: int in w.vox.size():
		if w.alive[i] and w.vox[i][4]!="grip":
			slots.append(i)
	if slots.is_empty():
		return {}
	slots.sort_custom(func(a: int,b: int):return pts[a].length_squared()>pts[b].length_squared())
	slots.resize(maxi(1,ceili(slots.size()*Tuning.f("combo.payload_share"))))
	w.vox = w.vox.duplicate(true)
	w.set_meta(&"ord_gem_owner",c)
	for i: int in slots:
		saved[i] = w.vox[i][3]
		w.vox[i][3] = "ruby"
		w.refresh_gem(i)
	return {"w":w,"saved":saved}


func _mount(c: Node,q: Dictionary) -> void:
	mount = q
	claimed = true
	mount["end"] = c.age+float(c.cfg.facet_s)
	c.note("ruby",q.kind)
	c.cue("prism_split",point())


func fit(c: Node,f: Fighter,p: VoxelPart,at: Vector3,whole: bool) -> void:
	if claimed or not valid_part(c,f,p) or p.has_meta(&"ord_ruby") or p.has_meta(&"transmute_locked"):
		return
	var q := {"p":p,"f":f,"kind":"skin","cell":{},"lp":p.to_local(at),"r":float(c.cfg.plate_m)*Tuning.f("combo.payload_share")*f.S}
	if c.spec.form=="imbue" and not whole:
		var held := _wear(c,f)
		if not held.is_empty():
			q.merge(held)
			q.kind = "wand"
	if q.kind!="wand":
		var cell := Forge.pick(f,p,at,float(c.cfg.plate_m)*f.S,false)
		if not cell.is_empty():
			if not Forge.take(c,cell,whole):
				return
			q.kind = "plate"
			q.lp = cell.lp
			q.cell = cell
			var indices := {}
			for i: int in cell.ad.on.size():
				if cell.ad.on[i] and (whole or q.lp.distance_to(cell.ad.pts[i])<=float(q.r)):
					indices[i] = true
			cell.ad["ruby_cells"] = indices
		p.set_meta(&"ord_ruby",c)
	_mount(c,q)


func surface(c: Node,a: Vector3,axis: Vector3,wide: float,height: float) -> void:
	if not claimed and a.is_finite():
		_mount(c,{"kind":"wall","at":a,"axis":axis,"wide":wide,"height":height})


func loose(c: Node,p: Node3D) -> void:
	if not claimed and is_instance_valid(p) and not p.has_meta(&"ord_gem_owner"):
		p.set_meta(&"ord_gem_owner",c)
		var original: Variant = p.get_meta(&"kind","stone")
		p.set_meta(&"kind","ruby")
		_mount(c,{"kind":"loose","obj":p,"was":original,"r":0.155})


func point() -> Vector3:
	match mount.kind:
		"wall":return mount.at
		"loose":return mount.obj.global_position
		"wand":return mount.w.material_centre("ruby")
	return mount.p.to_global(mount.lp)


func valid_part(c: Node,f: Fighter,p: VoxelPart) -> bool:
	return is_instance_valid(f) and f.alive and is_instance_valid(p) and p.fighter==f and not p.severed and not p.missing and not p.stone and f!=c.source and Garden.opponent(c,f)


func live(c: Node) -> bool:
	if mount.is_empty() or c.retired or c.age>=float(mount.end) or not is_instance_valid(c.source) or not c.source.alive:
		return false
	if mount.kind=="wall":
		return true
	if mount.kind=="loose":
		return is_instance_valid(mount.obj) and not mount.obj.is_queued_for_deletion() and mount.obj.has_meta(&"ord_gem_owner") and mount.obj.get_meta(&"ord_gem_owner")==c
	if not valid_part(c,mount.f,mount.p):
		return false
	if mount.kind=="wand":
		return is_instance_valid(mount.w) and Socket.wand(mount.f)==mount.w and mount.w.has_meta(&"ord_gem_owner") and mount.w.get_meta(&"ord_gem_owner")==c and mount.w.material_count(["ruby"])>0
	return mount.p.has_meta(&"ord_ruby") and mount.p.get_meta(&"ord_ruby")==c and (mount.cell.is_empty() or Forge.live(c,mount.cell))


func remove(c: Node) -> void:
	if mount.is_empty():
		return
	if mount.kind=="loose" and is_instance_valid(mount.obj) and mount.obj.has_meta(&"ord_gem_owner") and mount.obj.get_meta(&"ord_gem_owner")==c:
		mount.obj.remove_meta(&"ord_gem_owner")
		mount.obj.set_meta(&"kind",mount.was)
	if mount.kind=="wand" and is_instance_valid(mount.w) and mount.w.has_meta(&"ord_gem_owner") and mount.w.get_meta(&"ord_gem_owner")==c:
		var w: Weapon = mount.w
		w.remove_meta(&"ord_gem_owner")
		for i: int in mount.saved:
			if i<w.vox.size() and w.vox[i][3]=="ruby":
				w.vox[i][3] = mount.saved[i]
				w.refresh_gem(i)
	if mount.has("p") and is_instance_valid(mount.p) and mount.p.has_meta(&"ord_ruby") and mount.p.get_meta(&"ord_ruby")==c:
		mount.p.remove_meta(&"ord_ruby")
	if not mount.get("cell",{}).is_empty() and mount.cell.ad.get("forge_owner",0)==c.get_instance_id():
		mount.cell.ad.erase("ruby_cells")
		Forge.release(c,mount.cell)
	mount = {}


func update(c: Node) -> void:
	if not live(c):
		remove(c)
	beams = beams.filter(func(q):return float(q.end)>c.age)


func reach(c: Node,ray: Node,a: Vector3,b: Vector3) -> Vector3:
	if not live(c) or ray.home!=c.home or c.age<dark_until:
		return Vector3.INF
	var centre := point()
	var spot := Geometry3D.get_closest_point_to_segment(centre,a,b)
	if mount.kind=="wall":
		var normal: Vector3 = mount.axis
		var plane := Plane(normal,centre)
		var cross_: Variant = plane.intersects_segment(a,b)
		if cross_==null:
			return Vector3.INF
		spot = cross_
		if absf((spot-centre).dot(normal.cross(UP)))>float(mount.wide) or absf(spot.y-centre.y)>float(mount.height):
			return Vector3.INF
	elif mount.kind=="plate":
		var nearest := INF
		var ad: Dictionary = mount.cell.ad
		for i: int in ad.ruby_cells:
			if not ad.on[i]:
				continue
			var at: Vector3 = mount.p.to_global(ad.pts[i])
			var s := Geometry3D.get_closest_point_to_segment(at,a,b)
			if at.distance_to(s)<nearest:
				nearest = at.distance_to(s)
				spot = s
		if nearest>0.102:
			return Vector3.INF
	elif centre.distance_to(spot)>float(mount.r)+0.05:
		return Vector3.INF
	if a.distance_to(spot)<0.02 or not c.sees(a,spot) or c.home.obscures(a,spot):
		return Vector3.INF
	var check := SpellPhysics.beam_contact(a,spot,ray.source)
	var first: Fighter = check.get("fighter")
	if check.get("ward",false) or (is_instance_valid(first) and first!=mount.get("f")):
		return Vector3.INF
	if mount.has("f") and (DuelWard.covers(mount.f,a.direction_to(b)) or not Garden.opponent(ray,mount.f)):
		return Vector3.INF
	return spot

func _burn(c: Node,ray: Node,f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,power: float,share: float) -> bool:
	if not valid_part(c,f,p) or f==ray.source or not Garden.opponent(ray,f) or DuelWard.covers(f,d) or c.blocked.has(f.get_instance_id()):
		return false
	var impulse := minf(float(ray.budget),float(c.budget))*power*share
	var h: HitEvent = c.blow(f,p,at,d,impulse,"light","burn",0.48*power)
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"ord_ruby_hole",c.cast_id)
	c.eats(h,float(c.cfg.ruby_pit_m)*sqrt(power))
	c.note("seared",f.get_instance_id())
	return true


func cast_red(c: Node,ray: Node,spot: Vector3,d: Vector3,k: float) -> bool:
	if not live(c):
		return false
	# A held ray can meet the same facet on several beats. Reach was
	# checked again for this exact segment. Keep intercepting it without
	# creating a second burn or letting a normal white strike through.
	if used.has(ray.cast_id):
		c.note("held_ray",ray.cast_id)
		return true
	var power := clampf(float(ray.spec.power)*k*Tuning.f("combo.ruby.lase_mult"),0.0,1.0)
	if power<=0.0:
		return false
	var wearer: Fighter
	if mount.kind in ["skin","plate"]:
		wearer = mount.f
		if not _burn(c,ray,wearer,mount.p,spot,d,power,0.32):
			return false
	used[ray.cast_id] = true
	var start := spot+d*0.071
	var end := start+d*float(c.cfg.lase_m)
	var hit := SpellPhysics.beam_contact(start,end,wearer)
	end = hit.get("at",end)
	if c.home.obscures(start,end):
		end = start
	elif is_instance_valid(hit.get("fighter")) and not hit.get("ward",false) and hit.fighter!=wearer:
		_burn(c,ray,hit.fighter,hit.get("part"),end,d,power,0.14 if wearer!=null else 0.39)
	beams.append({"a":spot,"b":end,"end":c.age+0.24})
	c.note("lased",spot)
	c.cue("prism_split",spot)
	return true


func undo(c: Node,at: Vector3,r: float) -> void:
	if live(c) and point().distance_to(at)<r+0.28 and c.sees(at,point()):
		c.note("undone",point())
		remove(c)


func dim(c: Node,at: Vector3,r: float) -> void:
	if live(c) and point().distance_to(at)<r+0.26 and c.sees(at,point()):
		dark_until = c.age+0.69
		c.note("darkened",point())


func draw(c: Node,out: Array) -> void:
	if live(c):
		var a := point()
		var glow := DARK if c.age<dark_until else RED
		if mount.kind=="wall":
			for i in 11:
				var offset: Vector3 = mount.axis.cross(UP)*(i-5)*float(mount.wide)*0.2
				var h := float(mount.height)
				Ink.line(out,a+offset-UP*h,a+offset+UP*h*0.92,0.093,DARK,0.54)
				Ink.line(out,a+offset-UP*h*0.38,a+offset+UP*h*0.77+mount.axis*0.081,0.052,glow,1.04)
		if mount.kind=="plate":
			var ad: Dictionary = mount.cell.ad
			var n := 0
			for i: int in ad.ruby_cells:
				if ad.on[i]:
					out.append(VoxelShape.cube(mount.p.to_global(ad.pts[i]),0.066,glow if n%2 else DARK,0.86))
					n += 1
					if n>=64:
						break
		var mount_frame: Basis = mount.p.global_basis if mount.has("p") else Basis.IDENTITY
		for j in 6:
			var d := mount_frame*Vector3.RIGHT.rotated(Vector3.FORWARD,TAU*j/6.0)
			var b := a+d*0.119
			Ink.line(out,a+mount_frame.z*0.087,b,0.077,glow,1.06)
			Ink.line(out,a-mount_frame.z*0.15,b,0.082,DARK,0.84)
			if j%2==0 and c.age>=dark_until:
				out.append(VoxelShape.cube(b,0.038,WHITE,1.12))
	for q: Dictionary in beams:
		if q.a.distance_to(q.b)>0.04:
			Ink.line(out,q.a,q.b,0.081,RED,1.15)
			Ink.line(out,q.a,q.b,0.035,WHITE,1.2)

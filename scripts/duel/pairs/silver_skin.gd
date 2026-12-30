extends RefCounted
## One finite plane in the existing optical query. Its material becomes
## a sink or remains a mirror. Never change the arena's collision mask.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const Lens := preload("res://scripts/duel/pairs/lens_sink.gd")
const Optic := preload("res://scripts/duel/pairs/burning_ray.gd")
const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const UP := Vector3.UP
const BLACK := Color("151229")
const SLATE := Color("49405c")
const SILVER := Color("9cd7f7")
const HOT := Color("fffde0")
var plates := []
var streaks := []


func place(c: Node,at: Vector3,n: Vector3,r: float,anchor: Node3D=null,mode: String="silver",watch: Dictionary={}) -> Dictionary:
	if not at.is_finite() or not n.is_finite() or n.is_zero_approx() or r<=0.0:
		return {}
	var normal := n.normalized()
	if anchor is VoxelPart and (anchor.missing or anchor.severed):
		return {}
	for old: Dictionary in plates:
		if old.anchor==anchor and old.mode==mode and old.at.distance_to(at)<minf(0.28,0.54*r) and old.n.dot(normal)>0.88:
			return old
	if plates.size()>=int(c.cfg.faces_n):
		plates.pop_front()
	var span := float(c.cfg.black_s) if mode in ["thin","black","tip"] else Tuning.f("combo.silvering.life_s")
	var q := {"at":at,"n":normal,"r":r,"anchor":anchor,"follows":is_instance_valid(anchor),"mode":mode,"watch":watch,"born":c.age,"end":c.age+span,"cold":mode in ["black","tip"],"prop":false}
	if q.follows:
		q["lp"] = anchor.to_local(at)
		q["ln"] = anchor.global_basis.inverse()*normal
		q.prop = anchor is Breakable
		if anchor is VoxelPart:
			q["f"] = anchor.fighter
	plates.append(q)
	c.note("polished",at)
	return q


func _ok(c: Node,q: Dictionary) -> bool:
	if c.retired or c.age>=q.end or not is_instance_valid(c.source) or not c.source.alive:
		return false
	if q.mode in ["tip","shield"] and c.coat<=0.0:
		return false
	if q.follows:
		if not is_instance_valid(q.anchor):
			return false
		var anchor: Node3D = q.anchor
		if anchor.is_queued_for_deletion() or not anchor.is_inside_tree():
			return false
		if q.prop and anchor.broken:
			return false
		if anchor is VoxelPart:
			if not is_instance_valid(q.f) or not q.f.alive or anchor.fighter!=q.f or anchor.missing or anchor.severed or (q.f!=c.source and not Garden.still_opposed(c.source,q.f)):
				return false
			if not q.watch.is_empty() and (not Forge.attached(q.watch) or not q.watch.ad.on[q.watch.ci]):
				return false
		q.at = anchor.to_global(q.lp)
		q.n = (anchor.global_basis*q.ln).normalized()
	if not q.cold and q.mode=="thin" and c.age-q.born>=Tuning.f("combo.tarnish.s"):
		q.cold = true
		c.note("tarnished",q.at)
	return true


func update(c: Node) -> void:
	for q: Dictionary in plates.duplicate():
		if not _ok(c,q):
			plates.erase(q)
	while not streaks.is_empty() and c.age>=streaks.front().end:
		streaks.pop_front()


func nearest(c: Node,a: Vector3,b: Vector3,flash: bool) -> Dictionary:
	var best := INF
	var found := {}
	if not a.is_finite() or not b.is_finite() or a.is_equal_approx(b):
		return found
	var axis := a.direction_to(b)
	var far := a.distance_to(b)
	for q: Dictionary in plates:
		if not _ok(c,q) or (flash and not q.cold) or (q.mode=="thin" and not q.cold):
			continue
		var n: Vector3 = q.n
		var den := n.dot(axis)
		if absf(den)<0.025:
			continue
		var t: float = (q.at-a).dot(n)/den
		if t<=0.012 or t>far+0.008 or t>=best:
			continue
		var point := a+axis*minf(t,far)
		if point.distance_to(q.at)>float(q.r):
			continue
		found = {"turn":point,"core":point,"axis":axis,"q":q,"cast":c,"bank":not q.cold}
		best = t
	return found


func release(c: Node,ray: Node,lens: Dictionary) -> void:
	var q: Dictionary = lens.q
	if not plates.has(q) or not _ok(c,q):
		return
	if q.cold:
		c.note("swallowed",lens.turn)
		c.cue("steam_hiss",lens.turn)
		c.splash(lens.turn,-lens.axis,5,0.74,0.052,[BLACK,SLATE,SILVER],0.47)
		return
	if q.mode in ["shield","tile","prism"]:
		plates.erase(q)
		if q.mode=="shield":
			c.coat = 0.0
		if q.mode in ["prism","tile"]:
			q.cold = true
			q.mode = "black"
			plates.append(q)
	bank(c,ray,lens.turn,lens.axis,q.n,1.0)


func bank(c: Node,ray: Node,at: Vector3,axis: Vector3,normal: Vector3,k: float) -> void:
	if not is_instance_valid(ray) or ray.retired or not is_instance_valid(ray.source) or not ray.source.alive or not ray.has_method(&"blow"):
		return
	var d := axis.bounce(normal.normalized()).normalized()
	var far: float = float(ray.cfg.get("beam_m",c.cfg.beam_m))-ray.ev.tip.distance_to(at)
	if far<0.16:
		return
	var a := at+d*0.034
	var b: Vector3 = at+d*far
	var hit := SpellPhysics.beam_contact(a,b)
	if not hit.is_empty() and a.distance_to(hit.at)<=a.distance_to(b)+0.001:
		b = hit.at
	else:
		hit = {}
	var shadow := Optic._shadow(ray,a,b,false)
	var lid := Lens.nearest(ray,a,b)
	var deflected: Vector3 = shadow.at
	var stopped := false
	if deflected.is_finite() and (lid.is_empty() or a.distance_to(deflected)<=a.distance_to(lid.turn)):
		# The *nearest* blocker alone spends its charge. A later moon
		# must remain live behind a nearer opaque lens.
		Optic._shadow(ray,a,b,true)
		b = deflected
		Contacts.intercept(ray,shadow.piece,a,b)
		stopped = true
	elif not lid.is_empty():
		b = lid.turn
		if not lid.get("bank",false):
			lid.cast.consume_path(ray,lid)
		stopped = true
	streaks.append({"a":at,"b":b,"end":c.age+0.19})
	if streaks.size()>14:
		streaks.pop_front()
	c.note("bank",b)
	c.cue("snow_glint",at)
	Contacts.light(ray,a,b)
	if stopped or hit.is_empty():
		return
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if not is_instance_valid(p) or p.missing or p.severed or not is_instance_valid(f) or p.fighter!=f or not ray.home.can_hit(f) or ray.struck.has(f.get_instance_id()) or ray.blocked.has(f.get_instance_id()):
		return
	# Only a hostile mirror can send an attack back into its sender.
	if f==ray.source:
		if not Garden.opponent(c,f):
			return
	elif not Garden.opponent(ray,f):
		return
	if ray.warded(f,d,b,"light"):
		return
	var share := Tuning.f("combo.glance.rebound_power")*clampf(k,0.0,1.0)
	var h: HitEvent = ray.blow(f,p,b,d,ray.budget*share,"light","burn",0.2)
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	ray.eats(h,0.038*sqrt(share))
	var look := {"kind":"plaster","colors":[HOT,SILVER],"emit":0.93,"fill":0.12,"climb_s":0.086,"burn_s":0.2,"linger_s":0.28}
	var push := d.slide(UP)
	ray.pay_off(f,push.normalized() if not push.is_zero_approx() else ray.flat_aim(),Tuning.f("combo.min_body_impact"),look,"light")
	ray.note("pressure",f.get_instance_id())
	c.note("bank_hit",f)


func chip(c: Node,h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if c.retired or res.is_empty() or res.get("blocked",false) or h.kind!="blunt" or h.get_meta(&"transmute_owner",-1)==c.get_instance_id():
		return
	for q: Dictionary in plates.duplicate():
		if _ok(c,q) and q.anchor==p and q.get("f")==f and h.point.distance_to(q.at)<=q.r+0.1:
			_break(c,q)


func reverse(c: Node,at: Vector3,r: float,shards: bool) -> void:
	for q: Dictionary in plates.duplicate():
		if _ok(c,q) and at.distance_to(q.at)<=r+q.r and c.sees(at,q.at+q.n*0.034):
			if shards and not q.cold:
				_break(c,q)
			elif not shards:
				plates.erase(q)
				c.note("undone",q.at)


func _break(c: Node,q: Dictionary) -> void:
	plates.erase(q)
	c.note("chipped",q.at)
	c.splash(q.at,q.n,11,1.71,0.057,[SILVER,BLACK,HOT],0.44)
	c.cue("prism_split",q.at)


func paint(c: Node,out: Array) -> void:
	for q: Dictionary in plates:
		if not _ok(c,q):
			continue
		var n: Vector3 = q.n
		var a: Vector3 = q.at+n*0.026
		var side := n.cross(UP if absf(n.y)<0.91 else Vector3.RIGHT).normalized()
		var u := 1.0 if q.cold else clampf((c.age-float(q.born))/Tuning.f("combo.tarnish.s"),0.0,1.0) if q.mode=="thin" else 0.0
		var shade := SILVER.lerp(BLACK,u)
		var gleam := HOT.lerp(SLATE,u)
		var r := float(q.r)
		for i in 8:
			var d := side.rotated(n,TAU*i/8.0)
			var edge := a+d*r
			var next := a+d.rotated(n,PI/4.0)*r
			Ink.line(out,a,edge,minf(0.19,r*0.31),shade,0.17)
			Ink.line(out,edge,next,0.049,gleam,0.53)
			Ink.line(out,edge,next.lerp(a,0.45),0.044,shade,0.29)
		for i in range(-1,2):
			var d := side.rotated(n,0.88)
			var mid := a+n*0.023+d.cross(n)*r*(0.24*i+0.17*sin(c.age*3.7))
			Ink.line(out,mid-d*r*0.32,mid+d*r*0.41,0.056,gleam,0.53)
	for s: Dictionary in streaks:
		Ink.line(out,s.a,s.b,0.082,HOT,1.31)
		Ink.line(out,s.a+UP*0.036,s.b+UP*0.036,0.039,SILVER,0.61)

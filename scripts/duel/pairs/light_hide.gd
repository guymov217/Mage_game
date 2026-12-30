extends "res://scripts/duel/pairs/rescue_seed.gd"
## A friendly seed trades protection for lower carried mass. The
## blade opportunity is at the patch, even if the iron plate is large.
const Hide := preload("res://scripts/duel/pairs/hide_patch.gd")
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
var wraps := {}
var promises := {}
var lashes := {}
var slips := []


func palette() -> Array:
	return [Hide.BARK,Hide.GRAIN,Hide.PALE,Color("acee74")]


func eligible(f: Fighter,single := 0) -> bool:
	return super(f,single) and Garden.opponent(self,f)


func _apply(f: Fighter,p: VoxelPart,cell: Dictionary,ally: bool) -> void:
	if retired or not is_instance_valid(f) or not f.alive or not home.can_hit(f) or not Hide.clear(p) or p.fighter!=f:
		return
	if not (Suture.friendly(self,f) if ally else Garden.still_opposed(source,f)):
		return
	if not cell.is_empty() and (not Forge.attached(cell) or not ClashSound.is_metal(cell.ad.mat)):
		return
	var q := Hide.tan(self,f,p,cell,false,ally)
	if q.is_empty():
		return
	var id := f.get_instance_id()
	wraps[p.get_instance_id()] = q
	if not lashes.has(id):
		lashes[id] = {"n":0,"due":0.0}
	lashes[id].n += 1
	lashes[id].due = age+float(cfg.lash_s)
	note("lightened" if ally else "tanned",p)
	note("patches",wraps.size())
	cue("palm_runes_seal",p.global_position)


func _patch(f: Fighter,p: VoxelPart,at: Vector3) -> Dictionary:
	var q := Forge.pick(f,p,at,float(cfg.plate_m)*f.S,false)
	if q.is_empty() or ClashSound.is_metal(q.ad.mat):
		return q
	return {}


func aid(f: Fighter,p: VoxelPart,_way: Vector3) -> void:
	var q := Hide.heavy(f)
	if q.is_empty() and spec.form=="nova":
		return
	if spec.form not in ["nova","imbue"]:
		var direct := _patch(f,p,p.global_position)
		if not direct.is_empty():
			q = direct
	_apply(f,p if q.is_empty() else q.p,q,true)


func imbue() -> void:
	super()
	_assist(source)


func received(f: Fighter,p: VoxelPart,at: Vector3,_d: Vector3,_k: float) -> void:
	if f is Creature:
		# An unarmoured beast has no iron to convert. A supple patch
		# still shows the site of the real contact.
		slips.append({"a":at,"born":age})
		return
	var cell := _patch(f,p,at)
	promises[f.get_instance_id()] = {"f":f,"p":p,"cell":cell,"when":age,"at":at}
	if not court.hits.landed.is_connected(_landed_patch):
		court.hits.landed.connect(_landed_patch)


func _landed_patch(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or h.get_meta(&"living_scale",0)!=get_instance_id() or not is_instance_valid(f):
		return
	var id := f.get_instance_id()
	var q: Dictionary = promises.get(id,{})
	if q.is_empty() or q.f!=f or q.p!=p:
		return
	promises.erase(id)
	if age-float(q.when)>0.23 or res.is_empty() or res.get("stone",false) or res.get("clot",false) or res.get("cocoon",false) or (res.get("blocked",false) and not res.get("armor",false)):
		return
	if not q.cell.is_empty() and Forge.attached(q.cell) and not q.cell.ad.on[q.cell.ci]:
		var other := _patch(f,p,q.at)
		if other.is_empty() or not is_same(q.cell.ad,other.ad):
			return
		q.cell = other
	_apply(f,p,q.cell,false)


func _lane(dt: float) -> void:
	super(dt)
	if retired or jet.is_empty() or not is_instance_valid(jet.hit.get("fighter")):
		return
	var f: Fighter = jet.hit.fighter
	var id := f.get_instance_id()
	if not lashes.has(id) or lashes[id].n>=int(cfg.lash_max) or age<float(lashes[id].due):
		return
	var p: VoxelPart = jet.hit.get("part")
	lashes[id].due = age+float(cfg.lash_s)
	if not Hide.clear(p) or p.fighter!=f or f is Creature or DuelDodge.passing(f):
		return
	var q := _patch(f,p,jet.to)
	if q.is_empty() or (not friend(f) and warded(f,jet.dir,jet.to,"life")):
		return
	_apply(f,p,q,Suture.friendly(self,f))


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	if retired or p.state!=SolidPieces.FLY or not cut.has("stem") or not roots.has(cut.stem) or not Hedge.living(self,cut.stem):
		return false
	if p.mat in ["metal_needle","metal_shard","metal_ingot","blade","blade_fragment"] and not p.has_meta(&"ord_leather_fall"):
		if not is_instance_valid(p.caster) or not Garden.opponent(self,p.caster):
			return false
		p.set_meta(&"ord_leather_fall",true)
		p.mat = "debris_light"
		p.mass_kg *= float(cfg.soft_k)
		p.vel *= float(cfg.soft_k)
		p.kind = "blunt"
		p.can_sever = false
		p.g = 9.8
		p.g_after = 9.8
		slips.append({"a":cut.at,"born":age})
		note("softened",p.cast)
		cue("root_snap",cut.at)
		return false
	if p.has_meta(&"ord_leather_fall"):
		return false
	return super(p,cut)


func soft_wand(f: Fighter) -> bool:
	for q: Dictionary in wraps.values():
		if q.f==f and q.has("wand") and Hide.live(self,q):
			return true
	return false


func _release(id: int) -> void:
	var q: Dictionary = wraps[id]
	wraps.erase(id)
	Hide.drop(self,q)


func upkeep(dt: float) -> void:
	super(dt)
	for id: int in wraps.keys():
		var q: Dictionary = wraps[id]
		if not Hide.live(self,q) or not home.can_hit(q.f) or not (Suture.friendly(self,q.f) if q.ally else Garden.still_opposed(source,q.f)):
			_release(id)
	for id: int in promises.keys():
		if age-float(promises[id].when)>0.23:
			promises.erase(id)
	slips = slips.filter(func(q):return age-float(q.born)<0.43)


func unmake(at: Vector3,r: float) -> void:
	if retired:
		return
	for id: int in promises.keys():
		if at.distance_to(promises[id].at)<=r+0.17:
			promises.erase(id)
	for id: int in wraps.keys():
		var q: Dictionary = wraps[id]
		if not Hide.live(self,q):
			_release(id)
			continue
		var a: Vector3 = q.wand.global_position if q.has("wand") else q.p.to_global(q.lp)
		if at.distance_to(a)<=r+0.24 and sees(at,a):
			_release(id)
			note("restored",q.p)
			cue("orb_seat",a)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="fire":
		flame(at,r)


func extra() -> bool:
	return super() or not wraps.is_empty() or not promises.is_empty() or not slips.is_empty()


func _wipe() -> void:
	for id: int in wraps.keys():
		_release(id)
	promises.clear()
	lashes.clear()
	slips.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_landed_patch):
		court.hits.landed.disconnect(_landed_patch)


func stop_all() -> void:
	_wipe()
	super()


func _exit_tree() -> void:
	_wipe()
	super()


func details(out: Array) -> void:
	super(out)
	if held>=0.0 and not jet.is_empty():
		var ray_head: Vector3 = jet.from
		var ray_tail: Vector3 = jet.to
		var steps := clampi(ceili(ray_head.distance_to(ray_tail)/0.063),1,264)
		var phase := 0.0 if quiet else age*6.63
		for bead: int in steps:
			var along := (bead+0.5)/steps
			var lit := fposmod(along*4.0-phase,1.0)<0.21
			var point := ray_head.lerp(ray_tail,along)
			out.append(VoxelShape.cube(point,0.077+(0.019 if lit else 0.0),Hide.PALE if lit else Hide.GRAIN,1.27 if lit else 0.89))
	if spec.form=="wall":
		# Pairs of light hides peel outwards from the growing stems.
		var rib_side := flat_aim().cross(UP)
		var rib_time := 0.0 if quiet else age
		for skin: Dictionary in marks+fields:
			var bend := 0.075*sin(rib_time*5.2)
			var rib: Vector3 = skin.at+UP*(1.05+bend)
			for flap: int in [-1,1]:
				var edge := rib+rib_side*flap*minf(float(skin.r),0.43)+UP*(0.39+bend)
				var folded := rib+rib_side*flap*0.23-UP*0.27
				Ink.line(out,rib,edge,0.105,Hide.PALE,1.14)
				Ink.line(out,edge,folded,0.12,Hide.GRAIN,0.91)
				Ink.line(out,folded,rib,0.092,Hide.BARK,0.58)
				Ink.line(out,folded,folded.lerp(edge,0.4)+rib_side*flap*0.11,0.077,Hide.PALE,0.95)
	var t := 0.0 if quiet else age
	for q: Dictionary in wraps.values():
		if not Hide.live(self,q):
			continue
		Hide.grain(out,q,t)
		var a: Vector3 = q.wand.global_position if q.has("wand") else q.p.to_global(q.lp)
		var across := flat_aim().cross(UP)
		for i in range(-2,3):
			var b := a+across*i*0.078+UP*(0.117-0.017*absf(i))
			var tip := b-UP*(0.217+0.054*sin(t*4.31+i))
			Ink.line(out,b,tip,0.079,Hide.GRAIN if i%2 else Hide.BARK,0.62)
			Ink.line(out,tip,tip+across*0.052,0.049,Hide.PALE,1.03)
	for q: Dictionary in slips:
		var u := clampf((age-float(q.born))/0.43,0.0,1.0)
		for i in 6:
			var d := Vector3.RIGHT.rotated(UP,i*2.4)
			var a: Vector3 = q.a+d*0.31*u-UP*0.33*u*u
			Ink.line(out,a,a+d*0.12,0.072,Hide.PALE if i%2 else Hide.BARK,0.94)

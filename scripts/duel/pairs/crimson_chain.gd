extends "res://scripts/duel/pairs/plate_arc.gd"
## The current waits for the real burn before it tries the next jump.
## A living cut can be closed in that gap. A sealed entry cannot relay.
const Tissue := preload("res://scripts/duel/pairs/edge_flow.gd")
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
const RED := Color("d43858")
const PINK := Color("ff8892")
var pending := {}
var live_cuts := {}
var hops := []
var visited := []


func start() -> void:
	court.hits.landed.connect(_confirmed)
	super()


func release_look() -> Dictionary:
	return {"chunks":[GOLD,RED,WHITE],"sparks":[GOLD,PINK],"light":GOLD,"n":11}


func eligible(f: Fighter) -> bool:
	if not is_instance_valid(f) or not super(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f)


func sprung(settle := false) -> Fighter:
	if trap.is_empty() or age<float(trap.arm):
		return null
	for f: Fighter in others():
		if not eligible(f) or f.in_air() or flat_gap(f,trap.at)>float(trap.r) or not sees(trap.at+UP*0.12,f.torso.global_position):
			continue
		if settle and trap.get("landing",0)!=f.get_instance_id():
			trap["landing"] = f.get_instance_id()
			return null
		note("sprung",f)
		return f
	trap.erase("landing")
	return null


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null and pending.has(f.get_instance_id()):
		h.set_meta(&"ord_crimson_chain",get_instance_id())
		pending[f.get_instance_id()].hit = h
	return h


func zap(f: Fighter,p: VoxelPart,a: Vector3,d: Vector3,k: float,linked: bool) -> bool:
	if not eligible(f) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
		return false
	var id := f.get_instance_id()
	if struck.has(id):
		if spec.form!="beam" or not live_cuts.has(id) or not _open(live_cuts[id]):
			return false
		return super(f,p,a,d,k,linked)
	pending[id] = {"id":id,"f":f,"p":p,"at":p.to_local(a),"hit":null,"approved":false,
		"before":f.visual.cell_count() if f is Creature else 0,"until":age+0.24,"linked":linked,"scale":k}
	if not super(f,p,a,d,k,linked):
		pending.erase(id)
		return false
	return true


func _confirmed(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if retired or not is_instance_valid(f) or h.get_meta(&"ord_crimson_chain",0)!=get_instance_id():
		return
	var q: Dictionary = pending.get(f.get_instance_id(),{})
	if q.is_empty() or q.hit!=h or q.p!=p or not is_instance_valid(p):
		return
	if result.is_empty() or result.get("blocked",false) or result.get("cocoon",false) or result.get("clot",false) or result.get("stopped",false) or result.get("deflected",false):
		pending.erase(q.id)
		return
	q.approved = f is Creature or Tissue.tissue(result,p)


func _valid(q: Dictionary) -> bool:
	return is_instance_valid(q.f) and eligible(q.f) and is_instance_valid(q.p) and q.p.fighter==q.f and not q.p.missing and not q.p.severed and not q.p.stone


func _open(q: Dictionary) -> bool:
	if not _valid(q) or q.p.has_meta(&"clot_cuff") or SpellHits.cauterized(q.p):
		return false
	return q.f is Creature or Suture._open(q.p)


func _split(q: Dictionary) -> void:
	if not _valid(q) or SpellHits.cauterized(q.p) or q.p.has_meta(&"clot_cuff") or not is_instance_valid(Matter.current):
		note("sealed",q.id)
		return
	var p: VoxelPart = q.p
	var share := Tuning.f("combo.chain_link_share" if q.linked else "combo.payload_share")
	var effect := share*clampf(spec.power,0.54,1.0)
	if not q.f is Creature:
		var increase := minf(float(cfg.extra_flow),p.bleed*(Tuning.f("blades.serrated_bleed_mult")-1.0)*effect)
		var room_left := maxf(0.0,Tuning.f("blades.wound_bleed_cap")-p.bleed)
		p.bleed += minf(room_left,maxf(increase,float(cfg.entry_flow)*effect))
		p.wound(q.at,0.057)
	q["wet_base"] = float(Matter.current.read(p).wet)
	Matter.current.add_part(p,"wet",float(Grammar.element("blood").wet)*effect)
	q["wet_added"] = maxf(0.0,float(Matter.current.read(p).wet)-float(q.wet_base))
	q["end"] = age+float(cfg.carry_s)
	q["born"] = age
	live_cuts[q.id] = q
	note("cut",q.id)
	note("wet_part",p)
	cue("fuse_spit",p.global_position)
	if spec.form!="imbue" and quota>0:
		hops.append({"from":q,"due":age+float(cfg.relay_s)})


func _seal(q: Dictionary) -> void:
	if is_instance_valid(q.p) and is_instance_valid(Matter.current):
		var above := maxf(0.0,float(Matter.current.read(q.p).wet)-float(q.wet_base))
		Matter.current.add_part(q.p,"wet",-minf(above,float(q.wet_added)))
	live_cuts.erase(q.id)
	note("closed",q.id)


func fork(hit: Dictionary,_skip := Vector3.INF) -> void:
	if hit.is_empty() or quota<=0 or spec.form=="imbue" or is_instance_valid(hit.get("f")):
		return
	if hit.kind in ["metal","pool"]:
		_hop(hit)


func _hop(previous: Dictionary) -> void:
	if quota<=0 or retired:
		return
	var pool := []
	for site: Dictionary in Wire.conductors(self,previous.at):
		if site.has("f") and (not eligible(site.f) or struck.has(site.f.get_instance_id())):
			continue
		if site.get("prop")!=null and site.prop==previous.get("prop"):
			continue
		if not visited.any(func(point):return point.distance_to(site.at)<0.16):
			pool.append(site)
	var target := Wire.nearest(self,pool,previous.at,Tuning.f("lightning.chain_range_m"),Vector3.ZERO,previous)
	if target.is_empty():
		return
	visited.append(previous.at)
	quota -= 1
	var link := {"a":previous.at,"b":target.at,"k":Tuning.f("combo.chain_link_share"),"linked":true}
	var hit := route(link,previous,target,true)
	if not hit.is_empty():
		note("links",Tuning.i("lightning.chain_links")-quota)
		if not is_instance_valid(hit.get("f")) and hit.kind in ["metal","pool"]:
			_hop(hit)


func tick_images(_dt: float) -> void:
	for q: Dictionary in pending.values():
		if not _valid(q) or age>=float(q.until):
			pending.erase(q.id)
			continue
		if q.f is Creature:
			if not (q.approved or (trial_id>0 and q.f.last_spell_id==trial_id)) or q.f.visual.cell_count()>=int(q.before):
				continue
		elif not q.approved:
			continue
		pending.erase(q.id)
		_split(q)
	for q: Dictionary in live_cuts.values():
		if not _open(q) or age>=float(q.end):
			_seal(q)
	for ticket: Dictionary in hops.duplicate():
		var q: Dictionary = ticket.from
		if not live_cuts.has(q.id):
			hops.erase(ticket)
		elif age>=float(ticket.due):
			hops.erase(ticket)
			if _open(q) and Wire.wet(self,q.f):
				_hop({"at":q.p.to_global(q.at),"f":q.f,"part":q.p,"kind":"wet"})


func felt(school: String,at: Vector3,r: float,power: float,origin: Vector3) -> void:
	super(school,at,r,power,origin)
	if retired or school not in ["life","earth"]:
		return
	for q: Dictionary in live_cuts.values():
		if not is_instance_valid(q.p) or at.distance_to(q.p.global_position)>r+0.19 or not sees(at,q.p.global_position):
			continue
		if school=="life":
			Suture.close(q.p)
		else:
			note("grounded",at)
		_seal(q)


func lingering() -> bool:
	return not pending.is_empty() or not live_cuts.is_empty() or not hops.is_empty()


func end_images() -> void:
	for q: Dictionary in live_cuts.values():
		_seal(q)
	hops.clear()
	pending.clear()


func _exit_tree() -> void:
	end_images()
	super()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in live_cuts.values():
		if not is_instance_valid(q.p):
			continue
		var a: Vector3 = q.p.to_global(q.at)
		var side := flat_aim().cross(UP)
		for i in 4:
			var axis := side.rotated(flat_aim(),TAU*i/4.0)
			var b := a+axis*0.23+UP*0.08
			var drop := b+axis*0.091-UP*(0.14+0.084*sin(4.0*age+i))
			Ink.line(out,a,b,0.042,GOLD,1.19)
			Ink.line(out,b,drop,0.055,RED,0.38)
			out.append(VoxelShape.cube(drop,0.067,PINK,1.14))

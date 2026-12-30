extends "res://scripts/duel/pairs/rescue_seed.gd"
## A reactive seal is a single right to the next real cut. Marking
## does not spend it. A wound never starts another hit or free cast.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const SEAL := &"ord_life_seal"
const MINT := Color("83ffe0")
const BONE := Color("fff9df")
const LEAF := Color("36bf59")
var seals := {}
var wait_for_seal := 0.0
var sealed_once := {}
var threads := []


func palette() -> Array:
	return [Color("165943"),LEAF,MINT,BONE]


func eligible(f: Fighter,single := 0) -> bool:
	return super(f,single) and Garden.opponent(self,f)


func _store(f: Fighter,p: VoxelPart,ally: bool) -> void:
	if retired or not is_instance_valid(f) or not f.alive or f.has_meta(SEAL) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return
	if (ally and not Suture.friendly(self,f)) or (not ally and not Garden.opponent(self,f)):
		return
	var id := f.get_instance_id()
	if sealed_once.has(id):
		return
	sealed_once[id] = true
	seals[id] = {"f":f,"ally":ally,"p":p,"end":age+Tuning.f("combo.life_arcane.hold_s"),"charge":0.0}
	f.set_meta(SEAL,self)
	note("stored" if ally else "parasite",id)
	cue("palm_runes_seal",p.global_position)


func aid(f: Fighter,p: VoxelPart,_flat: Vector3) -> void:
	_store(f,p,true)


func received(f: Fighter,p: VoxelPart,_at: Vector3,_d: Vector3,_k: float) -> void:
	# Story resolves its creatures separately. Wizard hits always use
	# HitQueue and only a non-rejected receipt may install a parasite.
	if f is Creature:
		_store(f,p,false)
		return
	if not court.hits.landed.is_connected(_seal_receipt):
		court.hits.landed.connect(_seal_receipt)
	wait_for_seal = age+0.21


func _seal_receipt(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if retired or h.get_meta(&"living_scale",0)!=get_instance_id() or f is Creature or age>=wait_for_seal:
		return
	if result.is_empty() or result.get("blocked",false) or result.get("cocoon",false) or result.get("clot",false):
		return
	if home.can_hit(f) and not DuelDodge.passing(f):
		_store(f,p,false)


func imbue() -> void:
	super()
	_store(source,source.torso,true)


func _valid_seal(q: Dictionary) -> bool:
	if retired or q.is_empty() or age>=float(q.end) or not is_instance_valid(source) or not source.alive or not home.live():
		return false
	if not is_instance_valid(q.f) or not q.f.alive or not q.f.has_meta(SEAL) or q.f.get_meta(SEAL)!=self or not is_instance_valid(q.p) or q.p.fighter!=q.f or q.p.severed or q.p.missing:
		return false
	if q.ally:
		return Suture.friendly(self,q.f)
	return Garden.still_opposed(source,q.f)


func _spend(id: int) -> void:
	var q: Dictionary = seals[id]
	seals.erase(id)
	if is_instance_valid(q.f) and q.f.has_meta(SEAL) and q.f.get_meta(SEAL)==self:
		q.f.remove_meta(SEAL)


func fresh_cut(f: Fighter,p: VoxelPart,loss: float,prior: Vector2) -> void:
	if retired or loss<=0.0 or not is_instance_valid(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or p.has_meta(&"rime_stump") or p.has_meta(&"cocoon_dry") or SpellHits.cauterized(p):
		return
	var id := f.get_instance_id()
	var q: Dictionary = seals.get(id,{})
	if not _valid_seal(q):
		return
	if not f is Creature and p.bleed<=prior.x and p.artery<=prior.y:
		return
	_spend(id)
	if q.ally:
		# Keep earlier bleeding even when two attacks share a queue.
		p.bleed = minf(p.bleed,prior.x)
		p.artery = minf(p.artery,prior.y)
		note("closed",p)
	else:
		var cap := float(cfg.heal_cap)*(1.0+float(q.charge)*0.25)
		var transfer := minf(cap,loss*Tuning.f("combo.payload_share"))
		var gain := minf(transfer,maxf(0.0,100.0-source.blood))
		source.blood += gain
		note("paid_from",p)
		note("cut_damage",loss)
		note("gain",gain)
	threads.append({"a":p.global_position,"born":age,"ally":q.ally})
	cue("hand_close",p.global_position)


func _lane(dt: float) -> void:
	super(dt)
	if jet.is_empty():
		return
	for q: Dictionary in seals.values():
		if not _valid_seal(q):
			continue
		var a: Vector3 = q.f.torso.global_position
		var near_pt := Geometry3D.get_closest_point_to_segment(a,jet.from,jet.to)
		if a.distance_to(near_pt)>float(cfg.beam_width)+0.19 or not sees(jet.from,a):
			continue
		var old := float(q.charge)
		q.charge = minf(1.0,old+dt/float(cfg.beam_charge))
		if q.ally:
			q.end += (float(q.charge)-old)*float(cfg.beam_charge)
		note("charged",q.charge)


func upkeep(dt: float) -> void:
	super(dt)
	for id: int in seals.keys():
		if not _valid_seal(seals[id]):
			_spend(id)
	threads = threads.filter(func(q):return age-float(q.born)<float(cfg.flash_s))


func _break_at(at: Vector3,r: float) -> void:
	for id: int in seals.keys():
		var q: Dictionary = seals[id]
		if not _valid_seal(q):
			_spend(id)
			continue
		var a: Vector3 = q.p.global_position
		var b: Vector3 = q.f.torso.global_position
		if (a.distance_to(at)<r+0.27 and sees(at,a)) or (b.distance_to(at)<r+0.43 and sees(at,b)):
			_spend(id)
			note("cleared",id)


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	if not retired:
		_break_at(at,r)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired:
		return
	if school=="fire":
		flame(at,r)
	elif school=="space":
		_break_at(at,r)
		disperse(at,r)


func extra() -> bool:
	return super() or age<wait_for_seal or not seals.is_empty() or not threads.is_empty()


func stop_all() -> void:
	wait_for_seal = 0.0
	for id: int in seals.keys():
		_spend(id)
	threads.clear()
	super()


func _exit_tree() -> void:
	for id: int in seals.keys():
		_spend(id)
	super()


func details(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in seals.values():
		if not _valid_seal(q):
			continue
		var centre: Vector3 = q.p.global_position
		var n := (source.torso.global_position-centre).slide(UP).normalized()
		if n.is_zero_approx():
			n = flat_aim()
		var side := n.cross(UP)
		centre += n*0.154
		var radius := 0.22+float(q.charge)*0.07
		for j: int in [-1,1]:
			var d := side*float(j)
			var a := centre-UP*radius
			var b := centre+UP*radius
			var peak := centre+d*radius*(0.9+0.09*cos(t*3.7))
			Ink.line(out,a,peak,0.076,LEAF,1.12)
			Ink.line(out,peak,b,0.061,BONE,1.17)
			if not q.ally:
				Ink.line(out,peak,centre-UP*radius*0.28,0.069,MINT,1.19)
			else:
				Ink.line(out,centre,peak,0.069,BONE,1.12)
		Ink.line(out,centre-UP*radius*0.61,centre+UP*radius*0.61,0.068,BONE,1.19)
	for q: Dictionary in threads:
		var u := clampf((age-float(q.born))/float(cfg.flash_s),0.0,1.0)
		if q.ally:
			for i in 8:
				var radial := Vector3.RIGHT.rotated(UP,TAU*i/8.0)
				Ink.line(out,q.a+radial*0.45*(1.0-u),q.a+UP*(0.31-u*0.26),0.077,BONE,1.11-u)
		elif is_instance_valid(source) and is_instance_valid(source.torso):
			var home_at := source.torso.global_position
			var prev: Vector3 = q.a
			for i in range(1,18):
				var j := i/17.0
				var tip: Vector3 = q.a.lerp(home_at,j)+UP*(sin(j*PI)*0.39)
				if absf(u-j)<0.22:
					Ink.line(out,prev,tip,0.093,MINT if i%2 else BONE,1.17)
				prev = tip

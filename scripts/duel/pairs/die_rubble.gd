extends "res://scripts/duel/pairs/grave_deck.gd"
## A rolled payload leaves usable matter after the native impact.
## Debris is spent physics, never another spell or free second wound.
const RockDie := preload("res://scripts/duel/pairs/earth_lots.gd")
const CLAY := Color("aa7855")
const SLATE := Color("54434f")
const ROCKS := {
	"earth":["stone_chunk","stone",Color("a08570")],
	"ice":["ice_chunk","brittle",Color("82dff8")],
	"metal":["metal_ingot","metal",Color("bf7162")],
	"necromancy":["bone_chunk","bone",Color("efdfb8")],
	"nature":["wood_club","organic",Color("a5683e")],
	"alchemy":["stone_shard","stone",Color("978288")],
	"light":["glass_shard","brittle",Color("c8efea")],
	"shadow":["wood_stake","organic",Color("302833")]}
var card_id := ""
var fixed := false
var fallen := []
var laid := []
var locations := []
var residue := ""
var ice_contact := {}


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(RockDie.TICKET,{}).duplicate(true)
	if ticket.is_empty():
		ticket = RockDie.deal(home,spec,source,cast_id)
	var key := spec.subject+"+"+spec.payload
	if ticket.get("origin","")!=key or ticket.get("form","")!=spec.form:
		ticket = {}
		return
	if not ticket.tickets.is_empty():
		card_id = ticket.tickets[0].id
		hint = ticket.tickets[0].hint


func release_look() -> Dictionary:
	_seed()
	var tint := Die.color(hint) if not hint.is_empty() else PINK
	return {"chunks":[CLAY,tint,SLATE],"sparks":[SLATE,tint],"light":CLAY,"n":13}


func _setup() -> void:
	if not lasting:
		super()
	if card_id=="earth":
		boost = maxf(boost,Tuning.f("combo.double_power"))


func _actual(id: String) -> SpellSpec:
	var s := SpellSpec.new()
	for field: String in spec.to_dict():
		s.set(field,spec.get(field))
	for tag: StringName in spec.get_meta_list():
		s.set_meta(tag,spec.get_meta(tag))
	s.subject = id if caster_first else "earth"
	s.payload = "earth" if caster_first else id
	s.combo = Grammar.reaction_name(s.subject,s.payload)
	s.color = Die.color(s.subject)
	s.power = minf(2.25,spec.power*boost)
	var parts := Grammar.name_parts(s.subject,s.payload,s.form,false,"",s.size_class)
	s.name = Grammar.name_from_parts(parts)
	return s


func _play(card: Dictionary,index: int,total: int) -> void:
	if card.id not in RockDie.pool(home.table(),spec.form,caster_first,true):
		return
	super(card,index,total)


func start() -> void:
	court.solid.contacted.connect(_floor_contact)
	super()
	if retired or not is_instance_valid(actor):
		return
	note("reveal",actor.spec.name)
	spec.name = "Chaos: "+actor.spec.name
	cue("prism_split",ev.tip)


func _landed(f: Fighter) -> void:
	if retired or not is_instance_valid(f) or f==source or not is_instance_valid(f.torso):
		return
	if not struck.has(f.get_instance_id()) or (not f is Creature and friend(f)):
		return
	if f is Creature and is_instance_valid(source) and int(f.memory.get("summoner",-1))==source.slot:
		return
	super(f)
	_deposit(f.torso.global_position-flat_aim()*0.42)


func _floor_contact(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or not is_instance_valid(actor) or p.cast!=cast_id or p.caster!=source or p.ward_hit:
		return
	if not hit.get("first",false) or hit.get("curtain",false) or not p.has_meta(&"unique_pair") or p.get_meta(&"unique_pair")!=actor:
		return
	if not hit.get("body",false):
		_deposit(hit.at+hit.normal*0.17)
		return
	# Permafrost hands its stone to SolidPieces. Its native recoil precedes
	# HitQueue, so require the actual queued blow on this exact limb as well.
	if caster_first or card_id!="ice" or spec.form!="bolt" or not ice_contact.is_empty() or told.has("ice_contact"):
		return
	var f: Fighter = hit.get("fighter")
	var part: VoxelPart = hit.get("part")
	if not is_instance_valid(f) or not is_instance_valid(part) or part.fighter!=f or f==source or friend(f) \
			or hit.J<=0.0 or blocked.has(f.get_instance_id()) or struck.has(f.get_instance_id()) \
			or actor.get_meta(&"rolled_receipt","")!="earth+chaos" or actor.cast_id!=cast_id or actor.source!=source \
			or actor.ev!=ev or ev.get_meta(&"unique_pair",-1)!=cast_id or not home.room.spent(ev) \
			or told.get("struck")!=f or told.get("paid_off")!=f or not p.get_meta(&"school_trial",false):
		return
	ice_contact = {"f":f,"part":part,"at":hit.at,"school":p.school,"form":p.form}
	court.hits.landed.connect(_ice_landed)


func _ice_landed(h: HitEvent, f: Fighter, part: VoxelPart, _result: Dictionary) -> void:
	if ice_contact.is_empty() or _result.is_empty() or retired or not is_instance_valid(source) or not is_instance_valid(actor) \
			or f!=ice_contact.f or part!=ice_contact.part or h.caster_id!=source.slot or not h.get_meta(&"school_trial",false) \
			or h.get_meta(&"pair","")!="earth+chaos" or h.get_meta(&"rolled_native",-1)!=actor.get_instance_id() \
			or h.get_meta(&"rolled_cast_id",-1)!=cast_id or h.get_meta(&"rolled_trial",-1)!=trial_id \
			or h.school!=ice_contact.school or h.spell_name!=ice_contact.form or not h.point.is_equal_approx(ice_contact.at) \
			or h.momentum()<=0.0 or h.momentum()>budget+0.001 or blocked.has(f.get_instance_id()) or struck.has(f.get_instance_id()):
		return
	court.hits.landed.disconnect(_ice_landed)
	var at: Vector3 = ice_contact.at
	ice_contact.clear()
	struck[f.get_instance_id()] = true
	note("ice_contact",{"part":part,"at":at,"hit":h})
	super._landed(f)
	_deposit(at)


func _fragment(m: float,tint: Color,n: int) -> Array:
	var out := [VoxelShape.cube(Vector3.ZERO,m,tint,0.12)]
	for i in 4:
		var v := Vector3.RIGHT.rotated(UP,n*0.54+i*1.57)
		var offset := v*0.44+UP*0.27
		if residue=="necromancy":
			offset = Vector3.RIGHT*(0.68 if i%2 else -0.68)+UP*(0.16 if i<2 else -0.16)
		if residue in ["light","ice"]:
			offset = (UP*(i*0.18)+v*0.28)
		out.append(VoxelShape.cube(offset*m,m*(0.62 if i%2 else 0.45),tint.lightened(0.19) if i%2 else tint.darkened(0.18),0.25))
	return out


func _deposit(at: Vector3) -> void:
	if not at.is_finite() or card_id.is_empty() or locations.size()>=int(cfg.sites):
		return
	for a: Vector3 in locations:
		if a.distance_to(at)<float(cfg.spacing_m):
			return
	locations.append(at)
	fixed = true
	residue = "earth" if caster_first else card_id
	var kind: Array = ROCKS[residue]
	var cap := mini(int(cfg.pieces),maxi(0,Tuning.i("duel.loose_pieces_cap")-court.solid.pieces.size()-Breakable.pieces.size()))
	var tally := 0
	for i: int in cap:
		var side := flat_aim().rotated(UP,TAU*i/cap+0.56)
		var m := float(cfg.grain_m)*(0.91+0.13*(i%3))
		var start := at+UP*0.14+side*0.12
		if not sees(at,start):
			continue
		var p: SolidPieces.Piece = court.solid.spawn({"cast":cast_id,"school":residue,"mat":kind[0],"cls":kind[1],"kind":"blunt",
			"mass_kg":float(cfg.grain_kg),"size_m":m,"can_sever":false,"energy":false,"heat":0.0,"wet":0.0,"charge":0.0,
			"clash":false,"pos":start,"vel":side*float(cfg.pop_mps)+UP*(0.46+0.27*i),"cubes":_fragment(m,kind[2],i)})
		if p==null:
			break
		p.state = SolidPieces.LOOSE
		p.hits = p.bounces+1
		p.set_meta(&"rubble_die",cast_id)
		fallen.append({"piece":p,"at":p.pos})
		tally += 1
	if tally>0:
		note("residue",residue)
		note("stones",tally)
		cue("bone_click" if residue=="necromancy" else "impact_stone",at)


func _drop(q: Dictionary,why: String) -> bool:
	if not fallen.has(q):
		return false
	var p: SolidPieces.Piece = q.piece
	if p.state in [SolidPieces.LOOSE,SolidPieces.REST]:
		p.state = SolidPieces.GONE
	laid.erase(q)
	fallen.erase(q)
	note(why,q.at)
	return true


func take_cleaver_back(q: Dictionary) -> bool:
	return laid.has(q) and q.piece.state==SolidPieces.REST and _drop(q,"claimed")


func iron_sites(list: Array,ignore: Fighter) -> void:
	for c: Node in _live_plays():
		if c.has_method(&"iron_sites"):
			c.iron_sites(list,ignore)
	if residue=="metal":
		for q: Dictionary in fallen:
			if q.piece.state in [SolidPieces.REST,SolidPieces.LOOSE]:
				list.append({"at":q.piece.pos})


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	if residue not in ["ice","nature","shadow"]:
		return
	for q: Dictionary in fallen.duplicate():
		var p: SolidPieces.Piece = q.piece
		if at.distance_to(p.pos)>r+p.radius or not sees(at,p.pos):
			continue
		var ice := residue=="ice"
		if _drop(q,"melted" if ice else "kindled"):
			cue("steam_hiss" if ice else "wildfire_catch",p.pos)
			if not ice:
				home.scar.mark(p.pos,0.22,"char")
				home.touch("fire","burn",p.pos,0.0,Vector3.INF,self)


func ice_points() -> Array:
	var sites := []
	for c: Node in _live_plays():
		sites.append_array(c.ice_points())
	if residue in ["ice","light"]:
		for q: Dictionary in laid:
			sites.append(q.at)
	return sites


func gust(at: Vector3,r: float) -> void:
	if not caster_first:
		var incoming := {}
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and p.cast==cast_id and at.distance_to(p.pos)<=r+p.radius and not p.has_meta(&"die_gust"):
				incoming[p] = p.vel
		super(at,r)
		for p: SolidPieces.Piece in incoming:
			p.set_meta(&"die_gust",true)
			if p.in_flight() and p.vel.is_equal_approx(incoming[p]) and sees(at,p.pos):
				p.vel = p.vel.rotated(UP,0.48 if p.vel.cross(p.pos-at).y>=0.0 else -0.48)
				note("deflected",p.pos)
	for q: Dictionary in fallen:
		var p: SolidPieces.Piece = q.piece
		if p.state not in [SolidPieces.REST,SolidPieces.LOOSE] or at.distance_to(p.pos)>r+p.radius or not sees(at,p.pos):
			continue
		var away := (p.pos-at).slide(UP).normalized()
		if away.is_zero_approx():
			away = flat_aim().cross(UP)
		p.vel = (away+UP*0.41).normalized()*float(cfg.scatter_mps)
		p.state = SolidPieces.LOOSE
		p.rest_t = 0.0
		laid.erase(q)
		note("scattered",p.id)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if school=="time" and not caster_first:
		if not retired and is_instance_valid(actor) and _hit_roll(actor,at,r):
			fixed = true
			note("time_fixed",card_id)
		return
	if caster_first and school=="air":
		return
	super(school,at,r,energy,from_)


func step(dt: float) -> void:
	super(dt)
	if retired:
		return
	if _live_plays().is_empty():
		lasting = false
	for q: Dictionary in fallen.duplicate():
		var p: SolidPieces.Piece = q.piece
		q.at = p.pos
		if p.fade_s>0.0 or p.state not in [SolidPieces.REST,SolidPieces.LOOSE]:
			laid.erase(q)
			fallen.erase(q)
		elif p.state==SolidPieces.REST:
			# Resting ammo persists to the round boundary. The global
			# eviction cap and a pickup always win over this timer.
			p.rest_t = 0.0
			if not laid.has(q):
				laid.append(q)
				note("loose",p.id)
		else:
			laid.erase(q)


func over() -> bool:
	return (retired or fallen.is_empty()) and super()


func retire() -> void:
	for q: Dictionary in fallen.duplicate():
		_drop(q,"expired")
	super()


func _marks(out: Array) -> void:
	if card_id.is_empty() or retired:
		return
	var tint := Die.color(card_id if fixed else hint)
	var d := flat_aim()
	var side := d.cross(UP)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.cast==cast_id and p.caster==source:
			var size := maxf(0.087,p.radius)
			for i in 9:
				var q := side.rotated(d,i*TAU/9.0+(0.0 if quiet else age*5.7))
				var at := p.pos+q*size*1.22
				out.append(VoxelShape.cube(at,size*0.71,CLAY if i%3 else SLATE,0.17))
				Etch.line(out,at-d*size*0.93,at-d*size*0.12,0.04,tint,1.07)
	if age<float(cfg.mark_s):
		for j in range(-2,3):
			var a := ev.tip+ev.aim_dir*0.35+side*j*0.091
			var v := ev.aim_dir*(0.62+0.055*j)
			Etch.line(out,a,a+v*0.48+UP*0.066,0.063,CLAY,0.21)
			Etch.line(out,a+v*0.48+UP*0.066,a+v,0.047,tint,1.01)

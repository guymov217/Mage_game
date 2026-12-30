extends "res://scripts/duel/pairs/hanging_lens.gd"
## The external loss is settled once, by the shared room ledger.
## A fragile bubble never stops or reflects the projectile that pops it.
const Ledger := preload("res://scripts/duel/pairs/blood_ledger.gd")
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
const Sweep := preload("res://scripts/duel/pairs/ground_arc.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const CUP := &"ord_blood_bubble"
const RED := Color("bd1446")
const LILAC := Color("d5b3ff")
var ledger: Node
var bubbles := {}
var settled := {}
var receipts := {}
var trial_drops := {}
var spills := []


class Cup extends RefCounted:
	var cast: WeakRef
	var id: int
	var told: Dictionary

	# Live ledgers can credit the first receipt via the same cast notes.
	# Preserve a weak link to the owner for late settlement.
	func note(event: String,value: Variant) -> void:
		var c: Node = cast.get_ref()
		if is_instance_valid(c):
			c.note(event,value)

	func drain_open() -> bool:
		var c: Node = cast.get_ref()
		return is_instance_valid(c) and c.collecting(id,self)

	func capture(p: VoxelPart,flow: float,dt: float) -> void:
		if flow<=0.0 or not drain_open() or p.get_instance_id()!=id:
			return
		var c: Node = cast.get_ref()
		var f := p.fighter as Fighter
		c.ledger.claim(self,f,f.blood_lost(flow,dt))

	func deposit(actual: float) -> float:
		if actual<=0.0 or not drain_open():
			return 0.0
		var c: Node = cast.get_ref()
		var q: Dictionary = c.bubbles[id]
		var amount := clampf(float(c.cfg.cap)-float(q.volume),0.0,actual)
		q.volume += amount
		if amount>0.0:
			c.note("stored",q.volume)
			if not told.has("drawn_from"):
				note("drawn_from",q.f)
		return amount


func start() -> void:
	ledger = Ledger.ensure(home)
	court.hits.landed.connect(_landed_bubble)
	if trial_id>0:
		home.room.d.impact_landed.connect(_trial_film)
	super()


func release_look() -> Dictionary:
	return {"chunks":[LILAC,RED],"sparks":[Color.WHITE,RED],"light":LILAC,"n":13}


func eligible(f: Fighter,single := 0) -> bool:
	if not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or not super(f,single) or DuelDodge.passing(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f)


func measure(_f: Fighter,_p: VoxelPart) -> float:
	return 1.0


func imbue() -> void:
	super()
	_bind(source,source.torso,source.torso.global_position,true)


func _open(q: Dictionary) -> void:
	if spec.form!="raise":
		super(q)
		return
	var a: Vector3 = q.at+UP*float(cfg.high_m)
	if not sees(ev.tip,a):
		return
	var goal := a
	var best := float(cfg.seek_m)
	for f: Fighter in others():
		if not eligible(f):
			continue
		for p: VoxelPart in Suture.wounds(f,a):
			var dist := a.distance_to(p.global_position)
			if dist<best and sees(a,p.global_position):
				goal = p.global_position
				best = dist
	var d := a.direction_to(goal)
	_gate(a,goal,flat_aim() if d.is_zero_approx() else d,float(q.r),"slide",float(q.k))
	note("landed",q.at)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null:
		h.set_meta(&"bubble_impact",get_instance_id())
		receipts[h.get_instance_id()] = age+0.23
		if trial_id>0 and f is Creature:
			trial_drops[h.get_instance_id()] = {"contact":h,"target":f,"before":(f as Creature).visual.cell_count()}
	return h


# The room combines momentum at the first contact and rebuilds the HitEvent.
# Only the accepted creature section of our original paid strike gets a film.
func _trial_film(actual: HitEvent,f: Creature,p: VoxelPart,res: Dictionary,trial: int) -> void:
	if retired or trial_id<=0 or trial!=trial_id or actual==null or actual.school!="levitation":
		return
	if not is_instance_valid(f) or not is_instance_valid(p) or p.fighter!=f or not f.alive:
		return
	if res.is_empty() or res.get("blocked",false) or res.get("cocoon",false) or res.get("clot",false) or res.get("stopped",false) or res.get("deflected",false):
		return
	for pending_id: int in trial_drops.keys():
		var pending_drop: Dictionary = trial_drops[pending_id]
		var original: HitEvent = pending_drop.contact
		if pending_drop.target!=f or original.point!=actual.point or original.school!=actual.school:
			continue
		if original.get_meta(&"bubble_impact",0)!=get_instance_id() or original.get_instance_id()!=pending_id:
			continue
		trial_drops.erase(pending_id)
		if receipts.has(pending_id) and age<float(receipts[pending_id]) and f.visual.cell_count()<int(pending_drop.before):
			_landed_bubble(original,f,p,res)
		return


func _landed_bubble(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or res.is_empty() or res.get("blocked",false) or res.get("cocoon",false) or res.get("clot",false):
		return
	if h.get_meta(&"bubble_impact",0)==get_instance_id() and res.get("armor",false) and not res.get("pierced_armor",false):
		receipts.erase(h.get_instance_id())
		return
	if h.get_meta(&"bubble_impact",0)==get_instance_id():
		if receipts.erase(h.get_instance_id()) and eligible(f) and is_instance_valid(p) and p.fighter==f:
			_bind(f,p,h.point,false)
		return
	for q: Dictionary in bubbles.values():
		if q.f==f and _safe(q) and (q.p==p or _centre(q).distance_to(h.point)<_radius(q)+0.17):
			_pop(q,"struck")
			break


func _bind(f: Fighter,contact: VoxelPart,at: Vector3,self_coat: bool) -> void:
	if settled.has(f.get_instance_id()) or not is_instance_valid(contact) or contact.severed or contact.missing or contact.stone:
		return
	settled[f.get_instance_id()] = true
	if f is Creature:
		# Creature skin uses surviving cells, not human wound storage.
		# The thin membrane bursts on contact and stores no blood.
		if is_instance_valid(Matter.current):
			Matter.current.wet_part(contact,float(cfg.film_wet))
			_splash_at(at,float(cfg.film_wet),f)
			note("film",f.get_instance_id())
		return
	var parts := Suture.wounds(f,at)
	if parts.is_empty() and not self_coat and not SpellHits.cauterized(contact) and not contact.has_meta(&"clot_cuff") and contact.prosthetic=="":
		contact.bleed = float(cfg.nick)
		parts.append(contact)
	var limit := 3 if spec.form=="burst" else (int(cfg.bags) if spec.form in ["nova","wall"] else 1)
	for p: VoxelPart in parts:
		if limit<=0:
			break
		if p.has_meta(CUP) or p.stone or p.freeze or SpellHits.cauterized(p) or p.has_meta(&"blood_finger") or p.has_meta(&"clot_cuff") or not sees(at,p.global_position):
			continue
		var cup := Cup.new()
		cup.id = p.get_instance_id()
		cup.cast = weakref(self)
		cup.told = told
		p.set_meta(CUP,cup)
		bubbles[cup.id] = {"id":cup.id,"cup":cup,"f":f,"p":p,"volume":0.0,"hand":0.0,"end":age+float(cfg.store_s)}
		limit -= 1
		note("cupped",cup.id)


func _safe(q: Dictionary) -> bool:
	if retired or not is_instance_valid(source) or not source.alive or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p):
		return false
	if q.p.severed or q.p.missing or q.p.fighter!=q.f or not q.p.has_meta(CUP) or q.p.get_meta(CUP)!=q.cup:
		return false
	return spec.form=="imbue" if q.f==source else eligible(q.f)


func collecting(id: int,cup: Cup) -> bool:
	var q: Dictionary = bubbles.get(id,{})
	return not q.is_empty() and q.cup==cup and age<float(q.end) and _safe(q) and not q.p.freeze and not q.p.stone and float(q.volume)<float(cfg.cap)


func _centre(q: Dictionary) -> Vector3:
	var p: VoxelPart = q.p
	return p.global_position+UP*(p.half_ext.y+0.14)+p.global_basis.x*0.138


func _radius(q: Dictionary) -> float:
	var volume := float(q.volume)*Tuning.f("combo.blood_bubble.mult")
	return float(cfg.empty_m)+float(cfg.grow_m)*sqrt(minf(1.0,volume/float(cfg.cap)))


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if retired or p.ward_hit or p.state!=SolidPieces.FLY or p.has_meta(&"catcher_hold"):
		return {}
	var best := INF
	var cut := {}
	for q: Dictionary in bubbles.values():
		if not _safe(q):
			continue
		var at := _centre(q)
		var u := Sweep.entry(p.pos,p.pos+motion,at,_radius(q)+p.radius)
		if is_finite(u) and u<best and sees(p.pos.lerp(p.pos+motion,u),at):
			best = u
			cut = {"curtain":self,"fraction":u,"bag":q.id}
	return cut


func intercept(_p: SolidPieces.Piece,cut: Dictionary) -> bool:
	if bubbles.has(cut.get("bag",0)):
		var q: Dictionary = bubbles[cut.bag]
		if _safe(q):
			_pop(q,"struck")
	return false


func _empty(q: Dictionary) -> void:
	if is_instance_valid(q.p) and q.p.has_meta(CUP) and q.p.get_meta(CUP)==q.cup:
		q.p.remove_meta(CUP)
	bubbles.erase(q.id)


func _splash_at(at: Vector3,wet: float,except: Fighter = null) -> void:
	spills.append({"at":at,"born":age})
	if not is_instance_valid(Matter.current):
		return
	var r := Tuning.f("combo.blood_bubble.splash_m")
	for f: Fighter in Growth.bodies():
		if f==except or not is_instance_valid(f) or not home.can_hit(f) or DuelDodge.passing(f):
			continue
		# The caster risks a splash. Never soak a friendly summon or ally.
		if f!=source and not eligible(f):
			continue
		var p := brushes(f,at,r)
		if is_instance_valid(p) and sees(at,p.global_position):
			Matter.current.wet_part(p,wet)
			if not f is Creature:
				ClothLayer.soak(f,p,at,wet)


func _pop(q: Dictionary,why: String) -> void:
	if not bubbles.has(q.id):
		return
	var at := _centre(q)
	_empty(q)
	note(why,q.id)
	if float(q.volume)<=0.0:
		return
	if q.f==source and spec.form=="imbue" and why=="hand":
		source.blood = minf(100.0,source.blood+float(q.volume))
		note("drank",q.volume)
		return
	_splash_at(at,minf(float(cfg.wet_cap),float(q.volume)*Tuning.f("combo.blood_bubble.mult")))
	cue("orb_seat",at)


func upkeep(dt: float) -> void:
	super(dt)
	for id: int in receipts.keys():
		if age>=float(receipts[id]):
			receipts.erase(id)
			trial_drops.erase(id)
	for q: Dictionary in bubbles.values():
		if not _safe(q) or not Suture._open(q.p) or SpellHits.cauterized(q.p) or q.p.stone:
			_empty(q)
			continue
		if age>=float(q.end):
			_pop(q,"overflow")
			continue
		var ward := DuelWard.of_fighter(q.f)
		q.hand = float(q.hand)+dt if is_instance_valid(ward) and ward.up else 0.0
		if float(q.hand)>=Tuning.f("combo.blood_bubble.pop_s"):
			_pop(q,"hand")
	spills = spills.filter(func(q):return age-float(q.born)<0.37)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired:
		return
	if school=="gravity":
		super(school,at,r,energy,origin)
	for q: Dictionary in bubbles.values():
		if not _safe(q) or _centre(q).distance_to(at)>r+_radius(q) or not sees(at,_centre(q)):
			continue
		if school=="life":
			Suture.close(q.p)
			_empty(q)
			note("healed",q.id)
		elif school=="gravity":
			_pop(q,"dropped_bag")


func extra() -> bool:
	return super() or not bubbles.is_empty() or not spills.is_empty() or not receipts.is_empty()


func stop_all() -> void:
	for q: Dictionary in bubbles.values():
		_empty(q)
	receipts.clear()
	trial_drops.clear()
	spills.clear()
	super()


func paint(out: Array) -> void:
	if spec.form=="wall" and not retired:
		var halo_axis := flat_aim().cross(UP)
		for lens_site: Dictionary in marks:
			var unfurl := clampf((age-float(lens_site.born))/float(cfg.arm_s),0.08,1.0)
			var lens_pos: Vector3 = lens_site.at+UP*float(cfg.high_m)*unfurl
			var shell_r := minf(0.34,float(lens_site.r)*0.35)*sqrt(unfurl)
			for shell_i: int in 13:
				var shell_a := TAU*shell_i/13.0
				var shell_pt := lens_pos+(halo_axis*sin(shell_a)+UP*cos(shell_a))*shell_r
				out.append(VoxelShape.cube(shell_pt,0.103,LILAC if shell_i<3 else RED,0.96))
			out.append(VoxelShape.cube(lens_pos-UP*shell_r*0.43,0.144,RED,1.07))
	if spec.form=="beam" and held>=0.0 and not retired and not jet.is_empty():
		var bead_steps := clampi(ceili(jet.from.distance_to(jet.to)/0.16),1,102)
		for bead_i: int in bead_steps:
			var bead_at: Vector3 = jet.from.lerp(jet.to,(bead_i+0.5)/bead_steps)
			out.append(VoxelShape.cube(bead_at,0.12,RED if bead_i%7 else LILAC,0.87))
	super(out)
	for gate: Dictionary in gates:
		out.append(VoxelShape.cube(gate.at,0.164,RED,1.09))
	for q: Dictionary in bubbles.values():
		if not _safe(q):
			continue
		var a := _centre(q)
		var r := _radius(q)
		Ink.line(out,q.p.global_position,a,0.057,RED,0.88)
		for i in 17:
			var side := Vector3.RIGHT.rotated(UP,i*2.4+age)
			var y := i/8.0-1.0
			var point := a+side*r*sqrt(maxf(0.0,1.0-y*y))+UP*y*r
			out.append(VoxelShape.cube(point,0.71*r,Color.WHITE if i==12 else (LILAC if i%4==0 else RED),0.62))
	for q: Dictionary in spills:
		var u := clampf((age-float(q.born))/0.37,0.0,1.0)
		for i in 13:
			var d := Vector3.RIGHT.rotated(UP,i*2.4)
			var a: Vector3 = q.at+d*(u*0.92)+UP*(0.24*sin(PI*u)-u*u*0.37)
			Ink.line(out,a,a+d*0.112,0.087,RED if i%2 else LILAC,0.89)

extends "res://scripts/duel/pairs/transmute_cast.gd"
## A paid bead fixes one hidden contact. The carrier can change position
## and ownership of a loose piece, never the rolled price or the shooter.
const Cards := preload("res://scripts/duel/pairs/brass_lots.gd")
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Plan := preload("res://scripts/duel/school_bolt.gd")
const FUSE := Color("ff4dbc")
const SOOT := Color("3e2947")
var ticket := {}
var charges := []
var plumes := []
var hidden := ""
var clue := ""
var boost := 1.0
var plays := []
var detonated := {}
var impacts := {}
var armed_n := 0
var lane_set := false
var spent := false
var sender_uid := 0
var wick_start := Vector3.ZERO
var wick_age := 0.0


func start() -> void:
	if not is_instance_valid(source) or not source.alive or not is_instance_valid(ev.caster) or ev.caster.f!=source or ev.slot!=source.slot:
		retire()
		return
	ticket = spec.get_meta(Cards.TICKET,{})
	if ticket.is_empty() and ev.stroke!=null:
		ticket = ev.stroke.get_meta(Cards.TICKET,{})
	if ticket.get("origin","")!="alchemy+chaos" or ticket.get("form","")!=spec.form or ticket.get("payer",-1)!=source.get_instance_id() or ticket.get("tickets",[]).size()!=1:
		retire()
		return
	var card: Dictionary = ticket.tickets[0]
	var pool := Cards.pool(home.table(),spec.form,false,bool(ticket.stock),bool(ticket.slots))
	if card.id not in pool or Cards.order(card.id,false)!=card.order or card.hint!="chaos":
		retire()
		return
	hidden = card.id
	boost = Tuning.f("chaos.power_ranked" if duel!=null and duel.opts.get("ranked",false) else "chaos.power")
	budget = minf(float(home.room.limits().max_J),budget*boost)
	var die := VfxSeed.rng(cast_id,"volatile.colour",home.room.seed_of())
	clue = hidden if pool.size()==1 or die.randf()<float(cfg.tell) else Die.pick(pool,die,hidden)
	court.solid.contacted.connect(_collider)
	court.hits.landed.connect(_receipt)
	note("paid_orders",1)
	super()


func imbue() -> void:
	# The inert seal listens for one accepted physical hit on this robe.
	super()


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var holder: Fighter = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by as Fighter
		if is_instance_valid(holder) and holder!=source and eligible(holder):
			_reply = coat_grab(holder,source.torso.global_position)
			coat = 0.0
			note("shed")
	if _reply.is_empty():
		return
	var reply := _reply
	_reply = {}
	var a: Vector3 = reply.at
	for f: Fighter in others():
		if f==source or not eligible(f) or not coat_from(f,reply):
			continue
		var p := brushes(f,a,float(cfg.coat_m))
		if is_instance_valid(p) and sees(a,p.global_position):
			# The ordinary receipt arms the fuse only on accepted contact.
			sender_uid = f.get_instance_id()
			wick_start = a
			_impact(f,p,p.global_position,a.direction_to(p.global_position),0.86,false)
		break


func eligible(f: Fighter,single := 0) -> bool:
	return super(f,single) and Garden.opponent(self,f)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster!=source or p.has_meta(&"catcher_hold"):
		return
	if p.has_meta(&"bead_turned"):
		note("inert",p.id)
		return
	super(p,hit)


func _sweep(_q: Dictionary) -> void:
	# A floor trap fires the explosive contact, never a second bead.
	pass


func present(q: Dictionary) -> void:
	if spec.form=="beam" or spec.form in ["bolt","burst"]:
		return
	var a: Vector3 = q.at+UP*(1.07 if spec.form=="raise" else 0.26)
	if spec.form=="nova":
		var armed_props := 0
		for node: Variant in Breakable.pieces:
			if not is_instance_valid(node) or not node is Breakable.Piece or node.is_queued_for_deletion() or not court.is_ancestor_of(node):
				continue
			if node.global_position.distance_to(a)>float(cfg.nova_m) or node.has_meta(&"ord_fuse") or preload("res://scripts/duel/pairs/prop_stock.gd")._busy_piece(node):
				continue
			var miss: Array[RID] = [node.get_rid()]
			var ray := PhysicsRayQueryParameters3D.create(a,node.global_position,MASK,miss)
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				_arm(node.global_position,node)
				armed_props += 1
				if armed_props==int(cfg.fan_n):
					break
		if armed_props==0:
			for i: int in int(cfg.fan_n):
				var spot := ground(a+flat_aim().rotated(UP,i*TAU/float(cfg.fan_n))*1.92)
				if spot.is_finite() and sees(a,spot+UP*0.13):
					_arm(spot+UP*0.13)
	else:
		_arm(a,null,{},spec.form=="rune")


func _lane(dt: float) -> void:
	super(dt)
	if lane_set or jet.is_empty():
		return
	lane_set = true
	if not jet.hit.is_empty() and is_instance_valid(jet.hit.get("fighter")) and not eligible(jet.hit.fighter):
		return
	for i in range(1,int(cfg.chain_n)):
		var a: Vector3 = jet.to-jet.dir*(1.36*i)
		if (a-jet.from).dot(jet.dir)<0.71:
			break
		var base := ground(a)
		if base.is_finite() and sees(a,base+UP*0.12):
			_arm(base+UP*0.12)


func obstacle(b: Breakable,a: Vector3,n: Vector3,_d: Vector3) -> void:
	if not b.has_meta(&"ord_fuse"):
		_arm(a+n*0.09,b)


func pave(_piece: SolidPieces.Piece,hit: Dictionary) -> bool:
	if not is_instance_valid(SolidPieces.breakable_of(hit.get("collider"))):
		_arm(hit.at+hit.normal*0.11)
	return true


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,minf(j,budget*float(cfg.hit_k)),school,kind,heat)
	if h!=null:
		if f is Creature:
			if not f.reactor().guarded() and home.room.yields(f)>0.0:
				_arm(at,p)
		else:
			impacts[h] = {"f":f,"p":p,"lp":p.to_local(h.point),"due":age+0.21}
	return h


func _receipt(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or not is_instance_valid(f) or not is_instance_valid(p):
		return
	if impacts.has(h):
		var q: Dictionary = impacts[h]
		impacts.erase(h)
		if f!=q.f or p!=q.p or not eligible(f) or p.missing or p.severed or p.fighter!=f:
			return
		if res.is_empty() or res.get("blocked",false) or res.get("cocoon",false) or res.get("clot",false) or res.get("stone",false):
			return
		var a := p.to_global(q.lp)
		var cell := Plate.pick(f,p,a,float(cfg.plate_m)*f.S,false)
		if not cell.is_empty() and not Plate.take(self,cell,true):
			return
		_arm(a,p,cell)
		return
	if h.get_meta(&"pair","")=="alchemy+chaos" or h.kind!="blunt" or res.get("blocked",false):
		return
	for q: Dictionary in charges:
		if q.node==p and _where(q).distance_to(h.point)<float(cfg.plate_m):
			q.fuse = 0.0


func _arm(a: Vector3,node: Node3D=null,cell: Dictionary={},trip := false) -> void:
	var cap := int(cfg.chain_n) if spec.form=="beam" else (int(cfg.wall_n) if spec.form=="wall" else (int(cfg.fan_n) if spec.form in ["nova","burst"] else 1))
	if retired or armed_n>=cap or not a.is_finite() or (node!=null and node.has_meta(&"ord_fuse")):
		Plate.release(self,cell)
		return
	var range_s := Tuning.arr("combo.volatile.fuse_s")
	var die := VfxSeed.rng(cast_id,"volatile.timer",home.room.seed_of())
	var span := die.randf_range(float(range_s[0]),float(range_s[1]))
	if spec.form in ["nova","wall","raise"]:
		span = lerpf(float(range_s[0]),float(range_s[1]),die.randf()*0.59)
	if spec.form=="beam":
		span = minf(span,float(range_s[1])-int(cfg.chain_n)*float(cfg.wire_s))+armed_n*float(cfg.wire_s)
	var q := {"node":node,"owner":null,"lp":Vector3.ZERO,"at":a,"cell":cell,"fuse":0.0 if trip else span,"frost":0.0,
		"attached":node!=null,"v":Vector3.ZERO,"free":false,"blink":false,"cloth":null,"spot":-1}
	if node!=null:
		node.set_meta(&"ord_fuse",self)
		q.lp = node.to_local(a)
		if node is VoxelPart:
			q.owner = node.fighter
			if cell.is_empty() and not node.fighter is Creature:
				var cloth := ClothLayer.surface(node)
				if is_instance_valid(cloth):
					for i: int in cloth.lay.near(q.lp,float(cfg.plate_m)):
						if not cloth.opened(i) and cloth.over_live(i) and cloth.is_cloth(i):
							q.cloth = cloth
							q.spot = i
							break
	if spec.form=="imbue":
		if not is_instance_valid(q.owner) or q.owner.get_instance_id()!=sender_uid:
			_release(q)
			return
		wick_age = age
		note("tagged_sender",sender_uid)
	charges.append(q)
	armed_n += 1
	note("lit",armed_n)
	note("timer",q.fuse)
	cue("charge_hum_rise",a)


func _where(q: Dictionary) -> Vector3:
	if q.attached and is_instance_valid(q.node):
		return q.node.to_global(q.lp)
	return q.at


func _release(q: Dictionary) -> void:
	if is_instance_valid(q.node) and q.node.has_meta(&"ord_fuse") and q.node.get_meta(&"ord_fuse")==self:
		q.node.remove_meta(&"ord_fuse")
	Plate.release(self,q.cell)
	q.attached = false
	q.cell = {}
	q.node = null
	q.cloth = null
	q.owner = null


func _toss(q: Dictionary,v: Vector3) -> void:
	q.at = _where(q)
	_release(q)
	q.v = v
	q.free = true
	note("shed_charge",q.at)


func _collider(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or p.cast==cast_id or p.ward_hit or not hit.get("first",false) or not hit.has("at"):
		return
	for q: Dictionary in charges:
		var a := _where(q)
		if a.distance_to(hit.at)>0.55 or (not sees(a,hit.at) and hit.get("collider")!=q.node):
			continue
		if p.school=="telekinesis":
			_toss(q,p.vel.normalized()*float(cfg.launch_mps)+UP*2.06)
		elif p.kind=="blunt" and p.school not in ["time","alchemy"]:
			q.fuse = 0.0


func _handoff(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	# The delayed contact uses a real native actor with its launch suppressed.
	# It cannot spend another bead, cast, stock roll, or charge of mana.
	var key := "alchemy+"+hidden
	var row: Dictionary = home.table().get(key,{})
	if row.is_empty() or spec.form not in row.forms or hidden in ["alchemy","chaos"]:
		return
	if spent and (plays.is_empty() or not is_instance_valid(plays[0]) or plays[0].retired):
		return
	if spent:
		_pass_contact(plays[0],f,p,at,d,k,key)
		return
	spent = true
	var rolled := SpellSpec.new()
	for name_: String in spec.to_dict():
		rolled.set(name_,spec.get(name_))
	rolled.payload = hidden
	rolled.color = Die.color(hidden)
	rolled.combo = Grammar.reaction_name("alchemy",hidden)
	rolled.power = minf(2.25,spec.power*boost)*Tuning.f("combo.payload_share")
	rolled.name = Grammar.name_from_parts(Grammar.name_parts("alchemy",hidden,rolled.form,false,"",rolled.size_class))
	var event := CastEvent.new()
	for entry: Dictionary in ev.get_property_list():
		if int(entry.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:
			event.set(entry.name,ev.get(entry.name))
	event.spec = rolled
	event.lock_point = at
	var child: Node = load(row.script).new()
	child.home = home
	child.source = source
	child.court = court
	child.duel = duel
	child.ev = event
	child.spec = rolled
	child.cfg = Tuning.value(row.tuning).duplicate(true)
	child.budget = budget*Tuning.f("combo.payload_share")
	child.share = Plan.recipe(rolled,home.room.limits()).effects
	child.trial_id = trial_id
	child.cast_id = cast_id
	child.rng = VfxSeed.rng(cast_id,"volatile.contact",home.room.seed_of())
	child.blocked = blocked
	child.set_meta(&"rolled_arrival",true)
	child.set_meta(&"rolled_receipt","alchemy+chaos")
	add_child(child)
	plays.append(child)
	child.start()
	if not child.retired:
		_pass_contact(child,f,p,at,d,k,key)


func _pass_contact(child: Node,f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,key: String) -> void:
	var hit := false
	if child.has_method(&"impact") and hidden=="fire":
		hit = child.impact(f,p,at,d,k)
	elif child.has_method(&"_tap") and hidden in ["water","earth"]:
		hit = child._tap(f,p,at,d,k)
	elif child.has_method(&"_impact"):
		hit = child._impact(f,p,at,d,k,false)
	if hit:
		note("released_contact",key)


func _burst_charge(q: Dictionary) -> void:
	var a := _where(q)
	var node: Variant = q.node
	_release(q)
	charges.erase(q)
	var reply := spec.form=="imbue"
	if reply and (not is_instance_valid(node) or not node is VoxelPart or not is_instance_valid(node.fighter) or node.fighter.get_instance_id()!=sender_uid or not eligible(node.fighter)):
		note("inert",a)
		return
	var radius := Tuning.f("combo.volatile.radius_m")
	var tint := Die.color(hidden)
	note("rolled","alchemy+"+hidden)
	note("blast",a)
	if reply:
		splash(a,UP,6,1.04,0.042,[tint,Etch.GOLD,FUSE],0.63)
	else:
		splash(a,UP,17,3.01,0.073,[tint,Etch.GOLD,FUSE],1.21)
	plumes.append({"at":a,"start":age})
	cue("rock_knock",a)
	if is_instance_valid(node) and node is Breakable and not node.broken:
		node.collapse(a,flat_aim(),minf(11.0,budget*float(cfg.blast_k)))
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not court.is_ancestor_of(f) or DuelDodge.passing(f):
			continue
		if f!=source and not eligible(f):
			continue
		var id := f.get_instance_id()
		if (reply and (id!=sender_uid or f==source)) or detonated.has(id):
			continue
		var p: VoxelPart = node as VoxelPart if reply else brushes(f,a,radius)
		if not is_instance_valid(p) or p.missing or p.severed or not sees(a,p.global_position):
			continue
		var d := a.direction_to(p.global_position)
		if d.is_zero_approx():
			d = flat_aim()
		if f!=source and warded(f,d,p.global_position,"alchemy"):
			continue
		var k := clampf(1.0-a.distance_to(p.global_position)/radius,0.21,1.0)
		var h := super.blow(f,p,p.global_position,d,budget*float(cfg.blast_k)*k,"chaos")
		if h==null:
			continue
		Die.dress(h,hidden,spec.power*k)
		eats(h,float(cfg.pit_m)*sqrt(k))
		pay_off(f,d,float(cfg.blast_mps)*k,Etch.pay(false),"chaos")
		detonated[id] = true
		if f==source:
			note("caught_self",id)
		else:
			note("pressure",id)
			_handoff(f,p,p.global_position,d,k)


func travel(dt: float) -> void:
	for h: HitEvent in impacts.keys():
		if age>=float(impacts[h].due):
			impacts.erase(h)
	for q: Dictionary in charges.duplicate():
		if q.attached:
			if not is_instance_valid(q.node) or q.node.is_queued_for_deletion():
				_toss(q,Vector3.DOWN)
			elif q.node is VoxelPart and (not is_instance_valid(q.owner) or not q.owner.alive or q.node.fighter!=q.owner or not Garden.still_opposed(source,q.owner)):
				_release(q)
				charges.erase(q)
				continue
			elif q.node is VoxelPart and (q.node.missing or q.node.severed or (not q.cell.is_empty() and not Plate.live(self,q.cell)) or (q.cloth!=null and (not q.cloth.live() or q.cloth.opened(q.spot) or not q.cloth.over_live(q.spot)))):
				_toss(q,flat_aim().cross(UP)*2.1+UP*0.57)
			else:
				q.at = _where(q)
		if q.free:
			q.v += Vector3.DOWN*9.81*dt
			var next: Vector3 = q.at+q.v*dt
			var ray := PhysicsRayQueryParameters3D.create(q.at,next,MASK)
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty():
				q.at = hit.position+hit.normal*0.065
				q.free = false
			else:
				q.at = next
		if spec.form=="wall" and q.frost<=0.0:
			for person: Fighter in others():
				if eligible(person) and flat_gap(person,q.at)<0.67 and sees(q.at,person.torso.global_position):
					q.fuse = 0.0
					break
		if q.frost>0.0:
			q.frost = maxf(0.0,q.frost-dt)
			continue
		q.fuse -= dt
		if q.fuse<=0.5 and not q.blink:
			q.blink = true
			note("flicker",clue)
		if q.fuse<=0.0:
			_burst_charge(q)
	while not plumes.is_empty() and age-float(plumes[0].start)>0.31:
		plumes.pop_front()


func counter(at: Vector3,r: float) -> void:
	for q: Dictionary in charges.duplicate():
		var a := _where(q)
		if a.distance_to(at)<=r+0.19 and sees(a,at):
			_release(q)
			charges.erase(q)
			note("inert",a)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	for q: Dictionary in charges:
		var a := _where(q)
		if a.distance_to(at)>r+0.24 or not sees(a,at):
			continue
		match school:
			"time":
				if not q.get("paused",false):
					q.frost = float(cfg.ice_s)
					q["paused"] = true
				note("paused",a)
			"telekinesis":
				var d := from.direction_to(a) if from.is_finite() else -flat_aim()
				_toss(q,d*float(cfg.launch_mps)+UP*2.17)
			"fire","lightning":
				q.fuse = 0.0
	for actor: Variant in plays:
		if is_instance_valid(actor) and not actor.retired:
			actor.felt(school,at,r,energy,from)


func flame(at: Vector3,r: float) -> void:
	felt("fire",at,r,0.0,Vector3.INF)


func spark(at: Vector3,r: float) -> void:
	felt("lightning",at,r,0.0,Vector3.INF)


func extra() -> bool:
	return not impacts.is_empty() or not charges.is_empty() or not plumes.is_empty() or plays.any(func(c):return is_instance_valid(c))


func clear_all() -> void:
	for q: Dictionary in charges:
		_release(q)
	charges.clear()
	impacts.clear()
	plumes.clear()
	for actor: Variant in plays:
		if is_instance_valid(actor) and not actor.retired:
			actor.retire()
	plays.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_receipt):
		court.hits.landed.disconnect(_receipt)
	if is_instance_valid(court) and is_instance_valid(court.solid) and court.solid.contacted.is_connected(_collider):
		court.solid.contacted.disconnect(_collider)


func paint(out: Array) -> void:
	if spec.form=="imbue" and coat>0.0:
		# A dark clasp on the wand, with no lit fuse on the wearer.
		if is_instance_valid(ev.caster):
			var a: Vector3 = ev.caster.tip()
			var across := flat_aim().cross(UP)*0.066
			Etch.line(out,a-across,a+across,0.044,SOOT,0.12)
			Etch.line(out,a-across,a+UP*0.068,0.028,Etch.GOLD,0.23)
		return
	super(out)


func details(out: Array) -> void:
	if not retired and held>=0.0 and not jet.is_empty():
		var gleam_from: Vector3 = jet.from
		var gleam_to: Vector3 = jet.to
		var gleam_axis := gleam_from.direction_to(gleam_to)
		var gleam_span := gleam_from.distance_to(gleam_to)
		var gleam_side := gleam_axis.cross(UP if absf(gleam_axis.y)<0.97 else Vector3.FORWARD).normalized()
		var gleam_steps := clampi(ceili(gleam_span/0.087),1,268)
		var gleam_phase := 0.0 if quiet else age*2.81
		for facet_ix: int in gleam_steps:
			var facet_u := (facet_ix+0.5)/float(gleam_steps)
			var facet_lit := fposmod(facet_u*7.0-gleam_phase,1.0)<0.21
			var facet_p := gleam_from.lerp(gleam_to,facet_u)
			out.append(VoxelShape.cube(facet_p,0.111 if facet_lit else 0.092,Color("fff3a0") if facet_lit else Color("fa518e"),1.39 if facet_lit else 0.81))
		# A stopped ray folds back against the pane. Open air gets no impact burst.
		var gleam_hit: Dictionary = jet.get("hit",{})
		if gleam_hit.get("ward",false) and gleam_span>0.24:
			for fold_side: int in [-1,1]:
				for fold_ix: int in 4:
					var folded := gleam_to-gleam_axis*(0.044+0.036*fold_ix)+gleam_side*fold_side*(0.067+0.054*fold_ix)
					out.append(VoxelShape.cube(folded,0.084,Color("b9fcff"),1.41))
	# A live fuse burns down over a broad, faceted retort.
	if spec.form=="wall":
		for fuse_mark: Dictionary in charges:
			var fuse_base := _where(fuse_mark)
			var fuse_side := flat_aim().cross(UP)
			for fuse_hand: int in [-1,1]:
				var fuse_joint := fuse_base+UP*0.14+fuse_side*fuse_hand*0.211
				Etch.line(out,fuse_base-UP*0.109,fuse_joint,0.109,SOOT,0.21)
				Etch.line(out,fuse_joint,fuse_base+UP*0.478,0.095,FUSE,0.97)
			var fuse_tip := fuse_base+UP*(0.487+clampf(float(fuse_mark.fuse),0.0,1.2)*0.27)
			Etch.line(out,fuse_base+UP*0.47,fuse_tip,0.09,Etch.GOLD,1.12)
			out.append(VoxelShape.cube(fuse_tip,0.144,Etch.GOLD,1.51))
	for bloom_q: Dictionary in plumes:
		var bloom_t := clampf((age-float(bloom_q.start))/0.31,0.0,1.0)
		for bloom_i: int in 7:
			var bloom_arm := Vector3.RIGHT.rotated(UP,TAU*bloom_i/7.0)
			var bloom_at: Vector3 = bloom_q.at+bloom_arm*(0.18 if quiet else 0.11+0.48*bloom_t)
			out.append(VoxelShape.cube(bloom_at+UP*(0.07 if quiet else sin(bloom_t*PI)*0.24),0.128-0.075*bloom_t,FUSE,1.27))
	var side := flat_aim().cross(UP)
	var t := 0.0 if quiet else age
	for q: Dictionary in charges:
		var a := _where(q)
		if spec.form=="imbue" and q.attached and age-wick_age<0.16:
			var t0 := clampf((age-wick_age)/0.16,0.0,1.0)
			var tip := wick_start.lerp(a,t0)
			var tail := wick_start.lerp(a,maxf(0.0,t0-0.38))
			if not tip.is_equal_approx(tail):
				Etch.line(out,tail,tip,0.034,FUSE,1.2)
			out.append(VoxelShape.cube(tip,0.081,Etch.GOLD,1.61))
			for j in range(-1,2):
				Etch.line(out,tip,tip+UP*(0.074+0.035*absf(j))+side*(0.064*j),0.023,FUSE,1.39)
			continue
		var tint := Etch.TEAL if q.frost>0.0 else (Die.color(clue) if q.blink else FUSE)
		for i in range(-1,2):
			var b := a+side*i*0.081
			Etch.line(out,b-UP*0.081,b+UP*(0.123-0.044*absf(i)),0.092,SOOT,0.34)
			out.append(VoxelShape.cube(b+UP*0.041+flat_aim()*0.067,0.056,tint,1.17))
		var u := a+UP*0.119
		var peak := u+UP*(0.09+0.12*minf(q.fuse,1.0))+side*0.11
		Etch.line(out,u,peak,0.049,Etch.GOLD,1.12)
		for j in 4:
			var d := side*cos(t*5.4+j*1.57)+UP*sin(t*5.4+j*1.57)
			Etch.line(out,peak,peak+d*(0.08+0.024*sin(t*11.0+j)),0.038,tint,1.51)
	for q: Dictionary in plumes:
		var u := (age-float(q.start))/0.31
		if spec.form=="imbue":
			for j in 6:
				var angle := TAU*j/6.0
				var inward := (side*cos(angle)+UP*sin(angle))*(1.0-u)
				Etch.line(out,q.at+inward*0.41,q.at+inward*0.16,0.041,Die.color(hidden) if j%2 else Etch.GOLD,1.34)
			continue
		for j in 11:
			var d := flat_aim().rotated(UP,j*TAU/11.0)+UP*(0.17+0.43*absf(sin(j)))
			var a: Vector3 = q.at+d*u*1.86
			Etch.line(out,a,a+d*0.32*(1.0-u),0.067,Die.color(hidden) if j%2 else FUSE,1.37)

extends "res://scripts/duel/pairs/grave_deck.gd"
## The first body and its price are fixed on the pen. Each channel beat
## may spend only a share of the same receipt and a supported tariff.
const Cards := preload("res://scripts/duel/pairs/volta_lots.gd")
const Wire := preload("res://scripts/duel/pairs/arc_path.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const BLUE := Color("9cddff")
var beat_no := 0
var next_beat := 0.0
var chosen := []
var reading := []
var open_channel := false


const InlayTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _inlay_edges := []


func _inlay_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	InlayTrace.inlay_contact(h,f,p,res,self,_inlay_edges)


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(Cards.TICKET,{})
	if ticket.is_empty() and ev.stroke!=null:
		ticket = ev.stroke.get_meta(Cards.TICKET,{})
	if not ticket.is_empty() and not ticket.get("tickets",[]).is_empty():
		hint = ticket.tickets[0].hint


func release_look() -> Dictionary:
	_seed()
	var tint := Die.color(hint) if not hint.is_empty() else PINK
	return {"chunks":[GOLD,PINK,tint],"sparks":[tint,GOLD],"light":tint,"n":13}


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_inlay_strike)
	_seed()
	var n := 3 if spec.form=="burst" else 1
	if ticket.get("origin","")!="chaos+lightning" or ticket.get("form","")!=spec.form or ticket.get("payer",-1)!=source.get_instance_id() or ticket.get("tickets",[]).size()!=n:
		retire()
		return
	var pool := Cards.pool(home.table(),spec.form,true,bool(ticket.stock),bool(ticket.slots),false,bool(ticket.arm))
	if ticket.deck!=pool:
		retire()
		return
	for card: Dictionary in ticket.tickets:
		if card.id not in pool or card.hint not in pool or card.order!=Cards.order(card.id,true) or (card.id=="blood" and (not ticket.blood or ev.blood_debt<=0.0)):
			retire()
			return
		if n>1:
			pool.erase(card.id)
	super()
	if retired:
		return
	open_channel = spec.form=="beam"
	beat_no = 1
	next_beat = age+float(cfg.beat_s)


func _axis(index: int) -> Vector3:
	if spec.form=="burst":
		return ev.aim_dir.rotated(UP,float([0,-1,1][index])*float(cfg.fan_rad))
	if spec.form=="beam" and ev.aim_fn.is_valid():
		var mark: Vector3 = ev.aim_fn.call()
		return ev.caster.tip().direction_to(mark)
	return ev.aim_dir


func _event(rolled: SpellSpec,index: int,_total: int) -> CastEvent:
	var draw := CastEvent.new()
	for field: Dictionary in ev.get_property_list():
		if int(field.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:
			draw.set(field.name,ev.get(field.name))
	for key: StringName in ev.get_meta_list():
		draw.set_meta(key,ev.get_meta(key))
	draw.spec = rolled
	draw.aim_dir = _axis(index)
	if spec.form=="burst":
		var reach := ev.tip.distance_to(ev.lock_point) if ev.lock_point.is_finite() else 4.3
		draw.lock_point = ev.tip+draw.aim_dir*clampf(reach,1.4,6.1)
		draw.aim_fn = Callable()
	elif spec.form=="beam":
		draw.tip = ev.caster.tip()
		draw.lock_point = ev.aim_fn.call() if ev.aim_fn.is_valid() else ev.lock_point
	return draw


func _actual(id: String) -> SpellSpec:
	var rolled := super(id)
	if spec.form=="burst":
		# Three independently drawn lines, not three entire fans.
		rolled.form = "bolt"
		rolled.power /= 3.0
	elif spec.form=="beam":
		rolled.power /= float(cfg.beat_n)
		rolled.duration_s = minf(spec.duration_s,float(cfg.beat_s))
	rolled.name = Grammar.name_from_parts(Grammar.name_parts(rolled.subject,rolled.payload,rolled.form,false,"",rolled.size_class))
	return rolled


func _play(card: Dictionary,index: int,total: int) -> void:
	if retired:
		return
	var dir := _axis(index)
	var f := Cards.target(home,source,dir)
	if spec.form in ["bolt","burst","beam"] and is_instance_valid(f) and Garden.opponent(self,f):
		var tip: Vector3 = ev.caster.tip() if spec.form=="beam" else ev.tip
		var mid := f.torso.global_position
		if DuelWard.covers(f,dir) and sees(tip,mid):
			var touch := Wire.segment(self,tip,mid,{},{"f":f},true)
			if touch.kind in ["ward","grounded"]:
				note("intercept",touch.at)
				return
	# One native projectile, spell or field per line. The handler
	# inherits identity, room, human draw, caster and the paid trial.
	var before := plays.size()
	super(card,index,int(cfg.beat_n) if spec.form=="beam" else total)
	if plays.size()>before:
		chosen.append(card.id)
		reading.append(card.charged)
		note("charge_history",reading.duplicate())
		note("native",chosen.duplicate())


func _next_charge() -> void:
	if not open_channel or age<next_beat:
		return
	if beat_no>=int(cfg.beat_n) or age>=spec.duration_s or (ev.held_fn.is_valid() and not ev.held_fn.call()):
		open_channel = false
		return
	for child: Node in _live_plays():
		if "held" in child:
			child.held = -1.0
	var options := []
	var stocked := not Cards.Stock.nearest(court,source.torso.global_position,false).is_empty()
	var available := Cards.pool(home.table(),"beam",true,stocked,Cards.RoomSeats.summon_space(home,source),false,false)
	for id: String in available:
		var price := Cards.Price.tariff(Cards.order(id,true))
		if float(price.total)<=float(ticket.price.total)+0.001:
			options.append(id)
	if options.is_empty():
		open_channel = false
		return
	var live := Cards.loaded(home,Cards.target(home,source,_axis(0)))
	var card := Cards.draw(options,cfg,int(ticket.serial),int(ticket.seed),true,beat_no,live)
	_play(card,beat_no,int(cfg.beat_n))
	beat_no += 1
	next_beat = age+float(cfg.beat_s)
	_keep_identity()


func step(dt: float) -> void:
	super(dt)
	if not retired:
		_next_charge()


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	if school=="earth" and open_channel:
		var a := ev.caster.tip()
		var b := a+_axis(0)*18.0
		var on_line := Geometry3D.get_closest_point_to_segment(at,a,b)
		if on_line.distance_to(at)<=r and sees(a,on_line):
			open_channel = false
			note("grounded",at)
			retire()
			return
	super(school,at,r,energy,from)
	if retired or told.has("rewound"):
		open_channel = false


func retire() -> void:
	open_channel = false
	super()


func over() -> bool:
	return not open_channel and super()


func _marks(out: Array) -> void:
	var inlay_path := {}
	if open_channel:
		for inlay_child: Node in _live_plays():
			if not is_instance_valid(inlay_child) or not ("held" in inlay_child) or float(inlay_child.held)<0.0:
				continue
			for inlay_key: String in ["jet","strand","ray"]:
				if inlay_key in inlay_child and inlay_child.get(inlay_key) is Dictionary and not inlay_child.get(inlay_key).is_empty():
					inlay_path = inlay_child.get(inlay_key)
					break
			if not inlay_path.is_empty():
				break
	InlayTrace.filigree(self,out,_inlay_edges,inlay_path,Color("9d76ee"),Color("bcfaff"),7)
	if retired or chosen.is_empty():
		return
	var last := chosen.size()-1
	var hot := bool(reading[last])
	var hand: Vector3 = ev.caster.tip() if open_channel else ev.tip
	var t := age if not quiet else 0.21
	if age>float(cfg.mark_s) and not open_channel:
		return
	var tint := Die.color(hint).lerp(Die.color(chosen[last]),smoothstep(0.0,float(cfg.settle_s),age))
	for i in 5:
		var d := flat_aim().cross(UP).rotated(flat_aim(),TAU*i/5.0+t*2.71)
		var tip := hand+d*(0.26+0.05*sin(t*12.0+i))
		var kink := hand.lerp(tip,0.51)+UP*(0.064 if i%2 else -0.08)
		Etch.line(out,hand,kink,0.045,GOLD,1.05)
		Etch.line(out,kink,tip,0.067,tint,1.04)
		if hot:
			Etch.line(out,tip,tip+flat_aim()*0.27-d*0.09,0.048,BLUE,1.37)
		else:
			out.append(VoxelShape.cube(tip-UP*0.064,0.081,PINK,0.87))

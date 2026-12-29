extends "res://scripts/duel/pairs/prop_drive.gd"
## The weapon is a loan, never an inventory clone. A physical sweep owns
## contact while its mesh rides the sweep. Earth leaves a blunt striker.
const Loan := preload("res://scripts/duel/pairs/rib_stock.gd")
const Ready := preload("res://scripts/duel/pairs/hook_line.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const COBALT := Color("3d4472")
const JADE := Color("50edca")
const IVORY := Color("fff0c9")
const BRASS := Color("d99248")
var used_metal := {}
var rack := {"items":[],"dir":Vector3.FORWARD}
var borrowed: Weapon
var keen := false
var dull := false
var ended := false
var ledger := {}
var arcs := []
var jet := {}


static func sword(w: Weapon) -> bool:
	if not is_instance_valid(w) or w.is_shield or w.sound_class() not in ["sword","great"]:
		return false
	var remain := 0
	var edges := 0
	for i: int in w.vox.size():
		if w.vox[i][4]!="edge":
			continue
		edges += 1
		if w.alive[i] and w.vox[i][3] in ["steel","iron","metal","bronze"]:
			remain += 1
	return remain>=4 and remain*2>=edges


func _wand(w: Weapon) -> bool:
	var targets := others()
	targets.append(source)
	for f: Fighter in targets:
		if not is_instance_valid(f) or f is Creature:
			continue
		var caster: Caster = home.room.hand(f.slot)
		if is_instance_valid(caster) and is_instance_valid(caster.wizard) and caster.wizard._wand==w:
			return true
	return false


func _borrow() -> Weapon:
	if not is_instance_valid(Combat.current):
		return null
	var point := source.torso.global_position
	var tune: Dictionary = Tuning.value("combo.animation")
	var best := INF
	var result: Weapon
	for w: Variant in Combat.current.loose_weapons:
		if not is_instance_valid(w) or not w is Weapon or not Loan._free(self,w) or w.freeze or not w.visible or w.collision_layer==0:
			continue
		if is_instance_valid(w.holder) or w.stuck!=null or w.welded or w.is_shield or w.chain_links.size()>0 or is_instance_valid(w.chain_parent):
			continue
		var gap := point.distance_to(w.global_position)
		if gap>float(tune.prop_reach) or w.linear_velocity.length()>float(cfg.loose_mps) or not Loan.clear(self,{"guard":null},w,point,w.global_position):
			continue
		var wand := _wand(w)
		var live := not wand and sword(w)
		if not live and not wand and not w.vox.any(func(v): return v[4]=="edge"):
			continue
		var rank := gap+(0.0 if live else float(tune.prop_reach))
		if rank<best:
			best = rank
			result = w
			keen = live
	return result


func start() -> void:
	court.hits.landed.connect(_confirm)
	borrowed = _borrow()
	if borrowed==null:
		super()
		return
	var tune: Dictionary = Tuning.value("combo.animation")
	var k := clampf(sqrt(borrowed.mass/float(tune.weight_kg)),float(tune.min_k),1.0)
	prop = {"at":borrowed.global_position,"kg":borrowed.mass,"k":k,"kind":"weapon","id":borrowed.get_instance_id()}
	rack.dir = flat_aim()
	Loan.attach(self,rack,borrowed)
	note("lifted",prop.at)
	note("sword",keen)
	cue("hand_out",prop.at)
	if DisplayServer.get_name()!="headless":
		vox = VoxelShape.new()
		vox.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(vox)
	call(spec.form)


func _can_end() -> bool:
	return not ended and not dull and keen and is_instance_valid(borrowed) and sword(borrowed) and spec.form in ["bolt","beam","burst","nova"] and not spec.has_meta(&"ord_blades_roll") and not has_meta(&"rolled_receipt")


func _opened(f: Fighter,p: VoxelPart,at: Vector3) -> bool:
	return not f is Creature and not p.stone and p.frozen_until<=VoxelPart.clock() and not SpellHits.turned_by_ice(p,"cut","blades") and Ready.prepared(f,p,at)


func _chips(f: Fighter,p: VoxelPart) -> int:
	if f.sever_rules.is_empty():
		return Tuning.i("chip.vox_min")
	var axis: int = p._root_axis()[0] if p.def.get("ca")!=null else 1
	var layers := maxi(1,p.grid[axis])
	var fraction := float(f.sever_rules.get("stage_lost_share",0.0))
	return maxi(0,ceili(fraction*float(p.fx.size())/layers)-1)


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if not is_instance_valid(f) or not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or f==source or DuelDodge.passing(f):
		return
	if (not f is Creature and friend(f)) or warded(f,d,at,"animation"):
		return
	var point := at if f is Creature else _comes_in(p,at,d)
	var qualified := _can_end() and _opened(f,p,point)
	var strength := k*(float(cfg.body_k) if dull else float(cfg.cut_k))
	var h := blow(f,p,at,d,budget*strength,"blades","blunt" if dull else "cut")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"lost_edge",get_instance_id())
	SpellHits.set_cast(h,ledger)
	if not f is Creature:
		var limit := _chips(f,p)
		if _opened(f,p,point):
			limit = maxi(limit,p.fx.size()-p.alive_count+Tuning.i("chip.vox_min"))
		h.set_meta(&"drop_limit",limit)
	if dull:
		eats(h,float(cfg.chip_m)*sqrt(k))
		note("knock",p.part_name)
	else:
		var side := d.cross(UP).normalized()
		if side.is_zero_approx():
			side = flat_aim().cross(UP)
		SpellHits.set_edge(h,side*float(cfg.edge_m))
		h.set_meta(&"depth_k",float(cfg.depth_k)*sqrt(k))
		if qualified:
			h.set_meta(&"stage_before",p.get_instance_id())
			note("qualified",p)
		note("cut",p.part_name)
	if not _touched.has(f.get_instance_id()):
		_touched[f.get_instance_id()] = true
		var way := d.slide(UP).normalized()
		pay_off(f,flat_aim() if way.is_zero_approx() else way,float(cfg.recoil_mps)*sqrt(k),_flash(),"blades")
	note("pressure",f.get_instance_id())
	arcs.append({"at":at,"d":d,"born":age})
	cue("impact_blades_body",at)


func _confirm(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or ended or dull or not keen or h.get_meta(&"lost_edge",0)!=get_instance_id() or not h.has_meta(&"stage_before"):
		return
	if not is_instance_valid(p) or h.get_meta(&"stage_before")!=p.get_instance_id() or p.fighter!=f or not home.can_hit(f) or friend(f):
		return
	if float(res.get("dmg",0.0))<=0.0 or res.get("blocked",false) or res.get("stopped",false) or not _opened(f,p,h.point) or ledger.has("severed_part"):
		return
	var kept := PackedInt32Array()
	for i: int in p.alive.size():
		if p.alive[i]:
			kept.append(i)
	if kept.is_empty():
		return
	var detached := {"severed":[],"removed":[]}
	f.sever(p,detached,kept)
	if p.severed:
		ended = true
		ledger["severed_part"] = p.part_name
		h.set_meta(&"severed_part",p.part_name)
		note("finished",p)
		cue("bone_click",h.point)


func _advance(_dt: float) -> void:
	arcs = arcs.filter(func(a): return age-float(a.born)<0.31)
	if rack.items.is_empty():
		return
	if not is_instance_valid(borrowed) or is_instance_valid(borrowed.holder) or borrowed.get_meta(Loan.KEY,0)!=get_instance_id():
		retire()
		return
	var points := _points()
	if not points.is_empty():
		var u := clampf(age/float(cfg.wind_s),0.0,1.0)
		borrowed.global_position = (prop.at as Vector3).lerp(points[0],u)+UP*sin(u*PI)*0.62
		borrowed.global_basis = Basis(UP,atan2(flat_aim().x,flat_aim().z))*Basis(Vector3.RIGHT,PI*0.5)*Basis(UP,age*11.0)
	elif not busy() and coat<=0.0 and held<0.0:
		_return_it()


func _return_it() -> void:
	for entry: Dictionary in rack.items.duplicate():
		Loan.release(self,rack,entry)


func _drop_payload() -> void:
	_return_it()
	arcs.clear()


func _exit_tree() -> void:
	_return_it()
	super()


func felt(school: String,at: Vector3,r: float,energy: float,away: Vector3) -> void:
	super(school,at,r,energy,away)
	if retired or dull or school!="earth":
		return
	for spot: Vector3 in _points():
		if spot.distance_to(at)<=r+0.28:
			dull = true
			note("blunted",spot)
			splash(spot,UP,10,1.8,0.051,[BRASS,COBALT])
			cue("brand_clang",spot)
			return


func _flash() -> Dictionary:
	return Ink.pay(true)


func release_look() -> Dictionary:
	return {"chunks":[COBALT,BRASS],"sparks":[IVORY,JADE],"light":JADE,"n":14}


func _break(at: Vector3,way: Vector3) -> void:
	splash(at,way,13,2.9,0.057,[BRASS,IVORY,COBALT] if dull else [JADE,IVORY,COBALT])


func _flight() -> Callable:
	return _sickle


func _sickle(t: float,_speed: float) -> Array:
	var out := []
	var side := Vector3.RIGHT.rotated(Vector3.FORWARD,t*13.0)
	var edge := BRASS if dull else JADE
	for i in 15:
		var u := (i-7)/7.0
		var p := side*(u*0.42)+Vector3.FORWARD*(0.17-0.31*u*u)
		out.append(VoxelShape.cube(p,0.072,IVORY if i%2 else edge,1.18))
		out.append(VoxelShape.cube(p-Vector3.FORWARD*0.081,0.091,COBALT,0.22))
		if i%2:
			out.append(VoxelShape.cube(p-Vector3.FORWARD*(0.14+0.07*cos(18.0*t+i)),0.048,edge,0.93))
	return out


func stream(dt: float) -> Dictionary:
	jet = super(dt)
	return jet


func paint(out: Array) -> void:
	if not retired and held>=0.0 and not jet.is_empty():
		var beam_a: Vector3 = jet.from
		var beam_b: Vector3 = jet.to
		for strip in 9:
			Ink.line(out,beam_a.lerp(beam_b,strip/9.0),beam_a.lerp(beam_b,(strip+1)/9.0),0.088,IVORY if strip%4 else JADE,1.18)
	var side := flat_aim().cross(UP)
	var edge := BRASS if dull else JADE
	if not wake.is_empty() and not prop.is_empty():
		var u := minf(1.0,age/float(cfg.wind_s))
		var p := (prop.at as Vector3).lerp(wake.from,u)+UP*0.62*sin(u*PI)
		Ink.line(out,p-side*0.28,p+side*0.28,0.08,edge,1.36)
		Ink.line(out,p,p-UP*0.38,0.11,BRASS)
	for a: Dictionary in arcs:
		var u := minf((age-float(a.born))/0.31,1.0)
		for i in 15:
			var d := side.rotated((a.d as Vector3).normalized(),(i-7)*0.17+u*3.0)
			out.append(VoxelShape.cube(a.at+d*(0.14+u*0.45),0.078*(1.0-u),edge if i%2 else IVORY,1.31))
	for spot: Vector3 in _points():
		if not wake.is_empty() or thrown.any(func(p):return p.in_flight()):
			continue
		var barricade := is_instance_valid(gate)
		var n := 9 if barricade else 5
		for i: int in n:
			var path := side if barricade else side.rotated(UP,TAU*i/n+age*1.7)
			var foot := spot+path*((i-4)*float(cfg.wall_half_m)*0.24 if barricade else 0.26)
			var top := foot+UP*((0.95 if barricade else 0.41)+sin(i*1.3+age*4.5)*0.12)
			Ink.line(out,foot,top,0.092,COBALT,0.12)
			Ink.line(out,foot+path*0.062,top+UP*0.094,0.053,edge,1.11)
			Ink.line(out,foot-side*0.14,foot+side*0.14,0.071,BRASS)

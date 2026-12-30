extends "res://scripts/duel/pairs/force_order.gd"
## A knock is stored on a particular body. Sound never radiates from
## the impact to adjacent heroes, glass, floor ice or a second helmet.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const MINT := Color("85ffeb")
var waiting := {}
var rings := []
var response := {}
var damped := {}
var next_tap := {}
var screen: SolidPieces


func start() -> void:
	super()
	if spec.form=="wall" and is_instance_valid(court.solid):
		screen = court.solid
		screen.blade_walls.append(self)


func _allowed(f: Fighter) -> bool:
	if not super(f) or friend(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		if summoner_slot>=0 and (summoner_slot==source.slot or SpellHits.teammate(summoner_slot,source)):
			return false
	return true


func burst() -> void:
	var closest := float(cfg.burst_m)
	var axis := ev.aim_dir
	for f: Fighter in others():
		if not _allowed(f) or not is_instance_valid(f.torso):
			continue
		var a := f.torso.global_position
		var gap := a.distance_to(ev.tip)
		var d := ev.tip.direction_to(a)
		if gap<closest and d.dot(ev.aim_dir)>=cos(deg_to_rad(float(cfg.burst_deg))) and sees(ev.tip,a):
			axis = d
			closest = gap
	_send(axis,0.94)
	cue("hand_open",ev.tip)


func _contact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if p.caster!=source or p.has_meta(&"catcher_hold"):
		return
	if p.has_meta(&"ord_knock_quiet") and is_instance_valid(hit.get("fighter")):
		damped[hit.fighter.get_instance_id()] = true
	super(p,hit,k)


func _wears(f: Fighter) -> bool:
	if f is Creature:
		return false
	for p: VoxelPart in [f.head,f.torso]:
		if not _live(p) or p.fighter!=f:
			continue
		for ad: Dictionary in p.get_meta(&"armor",[]):
			if not Fighter._cosmetic(ad.id) and ClashSound.is_metal(ad.mat) and int(ad.alive)>0 and ad.on.find(1)>=0 and is_instance_valid(ad.node) and not ad.node.is_queued_for_deletion():
				return true
	return false


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not _allowed(f) or not _live(p) or p.fighter!=f:
		return false
	var metal := _wears(f)
	if not super(f,p,at,d,k):
		return false
	var id := f.get_instance_id()
	waiting[id] = {"f":f,"part":p,"metal":metal,"due":age+float(cfg.focus_s),"born":age}
	next_tap[id] = age+float(cfg.beam_gap)
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	return true


func _brittle(f: Fighter) -> void:
	if f is Creature:
		return
	# Rime listens to the normal HitQueue impact itself. Only the
	# actual owner's hand-made glass and ice guards are handled here.
	if f.has_meta(&"ord_puck_skin"):
		var shell: Variant = f.get_meta(&"ord_puck_skin")
		if is_instance_valid(shell) and shell.has_method("shrink_back") and shell.changes.has(f.get_instance_id()):
			var state: Dictionary = shell.changes[f.get_instance_id()]
			if state.f==f:
				shell.shrink_back(state)
				note("cracked_skin",f.get_instance_id())
	for p: VoxelPart in f.parts:
		if not _live(p) or p.fighter!=f:
			continue
		if p.has_meta(&"ord_glass_plate"):
			var glaze: Variant = p.get_meta(&"ord_glass_plate")
			if is_instance_valid(glaze) and glaze.has_method("_drop_shell"):
				for state: Dictionary in glaze.shells.duplicate():
					if state.p==p and state.f==f:
						glaze._drop_shell(state,true)
						note("cracked_glass",p)
						break
		for ad: Dictionary in p.get_meta(&"armor",[]):
			if Fighter._cosmetic(ad.id) or ad.mat not in ["ice","glass","crystal"] or ad.has("forge_owner") or not ad.get("anvil",{}).is_empty():
				continue
			var i: int = ad.on.find(1)
			if i>=0 and is_instance_valid(ad.node):
				f._knock_plate(p,ad,i,flat_aim(),0.0)
				f.armor_changed()
				note("cracked_plate",p)


func _ring(q: Dictionary) -> void:
	var f: Fighter = q.f
	var id := f.get_instance_id()
	if damped.has(id) or not _allowed(f):
		return
	_brittle(f)
	var p := f.head if _live(f.head) else f.torso
	rings.append({"p":p,"metal":q.metal,"born":age})
	cue("brand_clang" if q.metal else "splinter_burst",p.global_position)
	note("metal" if q.metal else "plain",id)
	if Knockback.guarded(f) or f.state!="stand" or is_instance_valid(f.grabbed_by) or (f is Creature and (f.boss or f.reactor().guarded())):
		return
	var span := float(cfg.knock_s)*clampf(float(home.room.dazes(f)),0.0,1.0)
	if q.metal:
		span *= Tuning.f("combo.arcane_sound.helm_mult")
	if span>0.05 and Tuning.i("combo.zone_control_hits")>=1 and RuneTrap.claim_control(f,span):
		f.stagger = maxf(f.stagger,span)
		note("dazed",id)
		note("span",span)


func answer(h: HitEvent,p: VoxelPart) -> void:
	response = coat_hit(h,p.global_position)
	coat = 0.0


func _reply() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var grabbing_body: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		response = coat_grab(grabbing_body,source.torso.global_position)
		coat = 0.0
		note("shed")
	if response.is_empty():
		return
	for f: Fighter in others():
		if not _allowed(f) or not coat_from(f,response):
			continue
		var p := brushes(f,response.at,float(cfg.coat_m))
		if _live(p) and sees(response.at,p.global_position):
			_touch(f,p,p.global_position,p.global_position-response.at,0.88)
		break
	response.clear()


func sustain(f: Fighter,_dt: float) -> void:
	var id := f.get_instance_id()
	if not _allowed(f) or age<float(next_tap.get(id,INF)) or ray.is_empty() or left_for(f)<0.13:
		return
	var p: VoxelPart = ray.hit.get("part")
	if not _live(p) or p.fighter!=f:
		return
	next_tap[id] = age+float(cfg.beam_gap)
	var h := blow(f,p,ray.to,ray.dir,budget*0.15,"arcane")
	if h!=null:
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"school_trial",true)
		eats(h,float(cfg.gouge_m)*0.41)
		pay_off(f,ray.dir,0.53/maxf(0.1,Tuning.f("knockback.gain_hit")),Art.pay(false),"arcane")
		note("sustained",id)


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if retired or motion.is_zero_approx() or p.ward_hit or p.state!=SolidPieces.FLY or not is_instance_valid(p.caster) or not p.caster is Fighter or not _allowed(p.caster):
		return {}
	var best := {}
	for site: Dictionary in sites:
		if age<float(site.ready):
			continue
		var half := Vector3(0.46,0.96,0.46)+Vector3.ONE*p.radius
		var box := AABB(site.at+UP*1.04-half,half*2.0)
		if box.has_point(p.pos):
			continue
		var a: Variant = box.intersects_segment(p.pos,p.pos+motion)
		if a==null or not sees(p.pos,a):
			continue
		var u := p.pos.distance_to(a)/motion.length()
		if u<float(best.get("fraction",INF)):
			best = {"curtain":self,"at":a,"fraction":u,"site":site}
	return best


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	if retired or p.state!=SolidPieces.FLY or not sites.has(cut.site) or not is_instance_valid(p.caster) or not p.caster is Fighter or not _allowed(p.caster):
		return false
	sites.erase(cut.site)
	if p.school=="space":
		note("swallowed",cut.at)
		return false
	var f: Fighter = p.caster
	var part := f.head if _live(f.head) else f.torso
	p.pos = cut.at
	p.state = SolidPieces.GONE
	p.outcome = "blocked"
	if cut.at.distance_to(part.global_position)<=float(cfg.beam_m) and sees(cut.at,part.global_position):
		_touch(f,part,part.global_position,part.global_position-cut.at,0.73)
	note("intercepted",p.cast)
	return true


func advance(_dt: float) -> void:
	if not home.live():
		retire()
		return
	_reply()
	for id: int in waiting.keys():
		var q: Dictionary = waiting[id]
		if age>=float(q.due):
			waiting.erase(id)
			if is_instance_valid(q.f) and is_instance_valid(q.f.torso):
				_ring(q)
	rings = rings.filter(func(q):return age-float(q.born)<0.43 and _live(q.p))


func gust(at: Vector3,r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=r+p.radius and sees(at,p.pos):
			p.set_meta(&"ord_knock_quiet",true)
			note("damped",p.id)
	for id: int in waiting.keys():
		var q: Dictionary = waiting[id]
		if is_instance_valid(q.f) and brushes(q.f,at,r)!=null and sees(at,q.f.torso.global_position):
			damped[id] = true
			note("damped",id)


func cancel_at(at: Vector3,r: float,_school: String) -> void:
	if coat>0.0 and source.torso.global_position.distance_to(at)<=r+0.47:
		coat = 0.0
	for id: int in waiting.keys():
		var q: Dictionary = waiting[id]
		if is_instance_valid(q.f) and brushes(q.f,at,r)!=null:
			waiting.erase(id)


func clear_objects() -> void:
	if is_instance_valid(screen):
		screen.blade_walls.erase(self)
	rings.clear()
	waiting.clear()
	response.clear()


func active() -> bool:
	return not waiting.is_empty() or not rings.is_empty() or not response.is_empty()


func picture(out: Array,t: float) -> void:
	for q: Dictionary in rings:
		if not _live(q.p):
			continue
		var u := clampf((age-float(q.born))/0.43,0.0,1.0)
		var a: Vector3 = q.p.global_position
		for j in 3:
			var r := (0.82-fposmod(u+0.18*j,1.0)*0.67)*(1.17 if q.metal else 0.87)
			var n := flat_aim().rotated(UP,(j-1)*0.63)
			var side := n.cross(UP)
			var prev := a+side*r
			for i in range(1,13):
				var p := a+side.rotated(n,TAU*i/12.0)*r
				Ink.line(out,prev,p,0.055,MINT if j%2 else Art.WHITE,0.97)
				prev = p
	if spec.form=="wall":
		for q: Dictionary in sites:
			var d := flat_aim().cross(UP)
			var a: Vector3 = q.at+UP*0.13
			for i in 5:
				var p := a+d*(i-2)*0.18
				Ink.line(out,p,p+UP*(1.67+sin(t*3.91+i)*0.09),0.066,MINT if i%2 else Art.WHITE,0.82)

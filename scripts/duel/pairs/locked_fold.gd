extends "res://scripts/duel/pairs/amber_pack.gd"
## The same paper beast before and after the seal is removed. A full
## rock still crumples it. Imbue interposes before a blade cuts cloth.
const Ram := preload("res://scripts/duel/pairs/locked_hunter.gd")
const COAT := &"ord_locked_fold"
const PEARL := Color("fffef8")
const SLATE := Color("435082")
const NIGHT := Color("25234f")
const CERULEAN := Color("7de0fc")
var waiting_turn := 0
var next_hit := {}
var woven := false
var launched := 0


func initial(pet: Pet) -> float:
	return 0.78 if pet.small else 1.0


func introduce(a: Vector3,d: Vector3,life: float,small := false) -> Pet:
	if retired or not a.is_finite() or not is_instance_valid(source) or not source.alive:
		return null
	var foot := ground(a+UP*0.19)
	if not foot.is_finite() or not sees(ev.tip,foot+UP*0.31):
		return null
	var pet := Ram.new()
	if not pet.unfold(self,foot,d,life,0,small,float(cfg.hp)):
		pet.free()
		return null
	if not pet.fit(initial(pet)):
		pet.retire("blocked_floor")
		return null
	pet.track.append(pet.global_position)
	sent = true
	launched += 1
	note("appeared",pet.get_instance_id())
	note("count",launched)
	cue("orb_seat",foot)
	return pet


func burst() -> void:
	var d := flat_aim()
	introduce(start_at+d*0.83,d,float(cfg.rush_s))


func raise() -> void:
	introduce(start_at+flat_aim()*0.86,flat_aim(),INF)


func nova() -> void:
	waiting_turn = 3
	_deploy()


func _deploy() -> void:
	while waiting_turn>0 and pets.size()<Tuning.i("duel.max_summons"):
		if not preload("res://scripts/duel/pairs/bone_crawler.gd").enough(self):
			return
		var d := flat_aim().rotated(UP,[0.0,-1.24,1.24][3-waiting_turn])
		waiting_turn -= 1
		introduce(start_at+d*0.89,d,float(cfg.rush_s),true)


func imbue() -> void:
	super()
	if coat<=0.0 or source.has_meta(COAT):
		return
	source.set_meta(COAT,weakref(self))
	woven = true
	note("scales")


func _unwear() -> void:
	if woven and is_instance_valid(source) and source.has_meta(COAT) and source.get_meta(COAT).get_ref()==self:
		source.remove_meta(COAT)
	woven = false


func turn_cut(f: Fighter,p: VoxelPart,h: HitEvent,j: float) -> bool:
	if retired or not woven or coat<=0.0 or f!=source or not f.alive or pets.is_empty() or not is_instance_valid(p):
		return false
	if p.fighter!=f or p.missing or p.severed or p.stone or p.part_name not in ["torso","forearmL","forearmR"] and p!=f.torso:
		return false
	if h.kind!="cut" or j<=0.0 or h.caster_id==source.slot or (h.caster_id>=0 and SpellHits.teammate(h.caster_id,source)):
		return false
	if not is_instance_valid(pets[0]) or pets[0].dead or pets[0].cut_back:
		return false
	_unwear()
	_shed(h,p)
	splash(p.global_position,-h.velocity.normalized(),11,2.1,0.057,[PEARL,CERULEAN,SLATE],1.14)
	cue("brand_clang",p.global_position)
	note("turned",p)
	return true


func unbind(pet: Pet) -> void:
	if not is_instance_valid(pet) or pet.dead or pet.cut_back:
		return
	pet.cut_back = true
	if pet.waiting:
		_unwear()
	splash(pet.global_position+pet.hull.position,UP,10,1.76,0.061,[PEARL,CERULEAN],1.07)
	cue("hand_open",pet.global_position)
	note("unbound",pet.get_instance_id())


func take_contact(pet: Pet,school: String,kind: String,damage: float) -> void:
	if pet.dead or damage<=0.0:
		return
	var paper := school in ["air","blades","fire"] or kind in ["cut","burn"]
	if paper and not pet.cut_back:
		damage /= 3.0
		note("resisted",damage)
		cue("brand_clang",pet.global_position)
	else:
		note("full_hit",damage)
	pet.hp -= damage
	if pet.hp<=0.0:
		if pet.waiting:
			_unwear()
		pet.retire("crumpled")


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired:
		return
	if school=="psychic" and not pets.is_empty() and pets[0].waiting and source.torso.global_position.distance_to(at)<r+0.25:
		pets[0].retire("scared")
		coat = 0.0
	if pets.is_empty():
		_unwear()
		return
	if school not in ["space","air","blades","fire"]:
		return
	for pet: Pet in pets.duplicate():
		if (pet.global_position+pet.hull.position).distance_to(at)>r+0.25*pet.amount and not (pet.waiting and source.torso.global_position.distance_to(at)<=r+0.25):
			continue
		if school=="space":
			unbind(pet)
		elif energy>0.0:
			take_contact(pet,school,"",clampf(energy*float(cfg.field_k),0.16,1.4))


func strike_pet(pet: Pet,q: Dictionary,_squeeze := false) -> bool:
	var id: int = q.f.get_instance_id()
	if age<float(next_hit.get(id,0.0)):
		return false
	var locked := not pet.cut_back
	var original := pet.mass_kg
	if not locked:
		pet.mass_kg *= float(cfg.loose_k)
	var landed_now := super(pet,q,locked)
	pet.mass_kg = original
	if not landed_now:
		return false
	next_hit[id] = age+float(cfg.rest_s)
	if locked:
		cue("orb_seat",q.at)
		note("ram",q.p)
	else:
		note("paper",q.p)
	if spec.form=="nova":
		pet.until = age+0.31
	return true


func advance(pet: Pet,dt: float) -> void:
	var pace := float(cfg.step_mps)*(0.79 if pet.cut_back else 1.0)
	var guard := spec.form=="raise"
	var ring := spec.form=="nova"
	var lane := spec.form=="wall"
	var home_at := feet_point() if guard else center
	var q := pet.choose(float(cfg.seek_m),false)
	if not q.is_empty():
		var delta: Vector3 = (q.at-home_at).slide(UP)
		var toward: Vector3 = (q.at-pet.global_position).slide(UP)
		if (guard and delta.length()>float(cfg.guard_m)) or (ring and (delta.length()>float(cfg.ring_m) or toward.dot(delta)<=0.0)) \
			or (lane and absf(delta.dot(flat_aim()))>float(cfg.wall_m)) or (spec.form=="burst" and delta.normalized().dot(flat_aim())<0.51):
			q.clear()
	if not q.is_empty() and q.gap<=float(cfg.bite_m)*sqrt(pet.amount):
		var d: Vector3 = (q.at-pet.global_position).slide(UP).normalized()
		if not d.is_zero_approx():
			pet.face = d
		strike_pet(pet,q,true)
		return
	var goal := Vector3.INF
	if target_point.is_finite():
		goal = target_point
	elif not q.is_empty():
		goal = q.at
	elif guard:
		goal = home_at+flat_aim()*0.91
	elif lane:
		pet.orbit += dt*3.24
		goal = center-across*cos(pet.orbit)*float(cfg.half_m)
	elif spec.form in ["nova","burst","bolt"]:
		goal = pet.global_position+pet.face*0.93
	if goal.is_finite():
		pet.walk(goal,dt,pace)


func maintain(_dt: float) -> void:
	if woven and (coat<=0.0 or pets.is_empty() or not source.alive):
		_unwear()
	if waiting_turn>0:
		if age>float(cfg.queue_s):
			waiting_turn = 0
		else:
			_deploy()


func extra() -> bool:
	return waiting_turn>0


func leave() -> void:
	_unwear()
	waiting_turn = 0


func _scales(out: Array) -> void:
	var d := flat_aim()
	for key: String in ["torso","forearmL","forearmR"]:
		var p: VoxelPart = source.torso if key=="torso" else source.by_name.get(key)
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var k := 1.0 if p==source.torso else 0.58
		for i in 3:
			var a := p.global_position+d*0.185*k+UP*(1-i)*0.123*k
			for s: float in [-1.0,1.0]:
				var b := a+across*s*0.197*k
				Ink.line(out,a-UP*0.069*k,b,0.071*k,SLATE)
				Ink.line(out,a-UP*0.098*k,b-UP*0.033*k,0.044*k,PEARL,1.06)


func paint(out: Array) -> void:
	super(out)
	if woven:
		_scales(out)
	for pet: Pet in pets:
		if not is_instance_valid(pet) or pet.dead:
			continue
		var k := pet.amount*(0.73 if pet.waiting else 1.0)
		var d := pet.face
		var x := d.cross(UP)
		var a := pet.global_position+pet.hull.position
		var lift := 0.0 if quiet else sin(floorf(pet.path*13.0)*PI*0.5)
		var ram := 1.0-clampf((age-pet.snap)/0.21,0.0,1.0)
		var seam := OCHRE if pet.cut_back else PEARL
		var face := PAPER if pet.cut_back else SLATE
		var glow := 0.14 if pet.cut_back else 1.17
		for i in range(-2,3):
			var plate := a+d*0.103*i*k
			out.append(VoxelShape.cube(plate,(0.315-absf(i)*0.039)*k,face,0.15))
			var ridge := plate+UP*(0.203-absf(i)*0.023)*k
			for s: float in [-1.0,1.0]:
				var edge := plate+(x*s*0.19-d*0.07)*k
				Ink.line(out,ridge,edge,0.054*k,seam,glow)
				Ink.line(out,edge,edge-UP*0.102*k,0.075*k,NIGHT)
		for s: float in [-1.0,1.0]:
			var brow := a+(d*(0.28+ram*0.151)+x*s*0.105+UP*0.049)*k
			var crown := brow+(x*s*0.113+UP*(0.197 if not pet.cut_back else 0.07)+d*0.034)*k
			Ink.line(out,brow,crown,0.104*k,face)
			Ink.line(out,crown,crown+(d*0.138-UP*0.086)*k,0.068*k,seam,glow)
			Ink.line(out,brow,brow-x*s*0.113*k,0.141*k,face)
			out.append(VoxelShape.cube(brow+d*0.079*k,0.068*k,GOLD,1.09))
			for j: float in [-1.0,1.0]:
				var base := a+(x*s*0.122+d*j*0.164)*k
				var foot := base+(d*lift*s*j*0.084-UP*(0.273-maxf(0.0,lift*j*s)*0.082))*k
				Ink.line(out,base,foot,0.105*k,NIGHT)
				out.append(VoxelShape.cube(foot,0.111*k,seam,glow))

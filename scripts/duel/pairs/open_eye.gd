extends "res://scripts/duel/pairs/psychic_gaze.gd"
## Light burns away existing confusion. It never gives a new crown,
## excuses a fresh control during immunity or punches an ally.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const Flare := preload("res://scripts/duel/pairs/glare_flash.gd")
const Pulse := preload("res://scripts/duel/pairs/pair_contacts.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const GOLD := Color("ffe3a2")
const WHITE := Color("fffee9")
var patches := []
var stars := []
var warmed := {}
var quiet := false


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func core() -> Color:
	return WHITE


func _ally(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or DuelDodge.passing(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot>=0 and (summoner_slot==source.slot or SpellHits.teammate(summoner_slot,source))
	return f==source or friend(f)


func _dark(at: Vector3) -> bool:
	for q: Dictionary in patches:
		if age<float(q.end) and q.at.distance_to(at)<=q.r and sees(q.at,at):
			return true
	return false


func shade(at: Vector3,r: float) -> void:
	if not retired:
		patches.append({"at":at,"r":r+0.19,"end":age+float(cfg.dark_s)})


# A rolled gaze sends its own cleansing light through the outer actor.
# Ignore exactly that reflected pulse. Other lights still dispel this coat.
var _washing: Fighter


func lit_segment(a: Vector3, b: Vector3, width: float, skin: Fighter) -> void:
	if is_instance_valid(_washing) and skin==_washing:
		return
	super(a,b,width,skin)


func _wash(f: Fighter) -> bool:
	var id := f.get_instance_id()
	if warmed.has(id):
		return false
	var at := Sight.point(f)
	if not at.is_finite() or _dark(at):
		note("snuffed",id)
		return false
	warmed[id] = true
	var old := Mind.current(f)
	if old!=null:
		old.release()
	# Targeted segments reach the installed phantom and gaze hooks.
	# The carrier is excluded by PairContacts.
	_washing = f
	Pulse.light(self,at-UP*0.079,at,f)
	_washing = null
	if f.has_meta(&"ord_swapped_eyes"):
		var swap := f.get_meta(&"ord_swapped_eyes") as Node
		if is_instance_valid(swap) and swap.viewers.has(id):
			swap._close(swap.viewers[id])
	if f.has_meta(&"ord_swoon"):
		var faint := f.get_meta(&"ord_swoon") as Node
		if is_instance_valid(faint) and faint.faints.has(id):
			faint._awaken(id)
	stars.append({"f":f,"born":age,"ally":_ally(f)})
	note("cleansed",id)
	cue("orb_seat",at)
	return true


func _strike_eye(f: Fighter) -> bool:
	if retired or _broken or not is_instance_valid(f) or f==source:
		return false
	if _ally(f):
		if not warmed.has(f.get_instance_id()) and (spec.form=="nova" or facing(f)) and sees(Sight.point(source),Sight.point(f)):
			return _wash(f)
		return false
	return Garden.opponent(self,f) and not f.has_meta(&"ord_clear_mind") and super(f)


func _meet(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster!=source or p.has_meta(&"catcher_hold") or retired or hit.get("curtain",false):
		return
	if p.ward_hit or hit.get("ward",false):
		p.state = SolidPieces.GONE
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f) and f!=source and _ally(f) and not p.has_meta(&"unfocused"):
		p.state = SolidPieces.GONE
		if not _strike_eye(f):
			_through(p,f,hit.at,hit.dir)
		return
	super(p,hit)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if coat>0.0:
		super(h,p)


func nova() -> void:
	super()
	for f: Fighter in Growth.bodies():
		if f!=source and _ally(f) and flat_gap(f,source.torso.global_position)<=spec.radius_m and sees(source.torso.global_position,f.torso.global_position):
			_strike_eye(f)


func imbue() -> void:
	super()
	_wash(source)


func gazed(f: Fighter,_p: VoxelPart,at: Vector3,first: bool) -> void:
	if not first:
		return
	var id := f.get_instance_id()
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	if not _wash(f) or Tuning.i("combo.zone_control_hits")<1:
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var eye := Sight.point(source)
	var origin := at+at.direction_to(eye)*0.64
	var span := float(cfg.flash_s)*Tuning.f("combo.open_eye.mult")
	if Flare.flash(self,origin,float(cfg.flash_m),span,1.37,false,f)>0:
		note("blinded",id)
		splash(at,UP,14,1.76,0.076,[GOLD,Lens.ROSE,WHITE],1.54)


func _ally_beam() -> void:
	if held<0.0 or jet.is_empty() or _broken or jet.hit.get("ward",false):
		return
	for f: Fighter in Growth.bodies():
		if f==source or not _ally(f):
			continue
		var a := f.torso.global_position
		var contact := Geometry3D.get_closest_point_to_segment(a,jet.from,jet.to)
		if contact.distance_to(a)<float(cfg.friend_m) and sees(jet.from,a):
			_strike_eye(f)


func work(dt: float) -> void:
	if retired:
		return
	if not home.live() or not is_instance_valid(source) or not source.alive:
		retire()
		return
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.caster!=source or p.ward_hit or p.has_meta(&"catcher_hold") or p.has_meta(&"unfocused"):
			continue
		if not sees(p.pos,p.pos+p.vel*dt*2.5):
			continue
		var hit := meet_friend(p)
		if not hit.is_empty():
			_meet(p,hit)
	super(dt)
	if retired:
		return
	if spec.form=="beam":
		_ally_beam()
	patches = patches.filter(func(q):return age<q.end)
	stars = stars.filter(func(q):return is_instance_valid(q.f) and q.f.alive and age<q.born+float(cfg.after_s))


func busy() -> bool:
	return super() or not stars.is_empty()


func retire() -> void:
	stars.clear()
	patches.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in stars:
		var eye := Sight.point(q.f)
		if not eye.is_finite():
			continue
		var u := clampf((age-float(q.born))/float(cfg.after_s),0,1)
		var side := flat_aim().cross(UP)
		for i in 12:
			var a := i*TAU/12.0
			var d := side*cos(a)+UP*sin(a)
			var r := 0.39 if quiet else 0.2+u*0.51
			var from := eye+d*r
			var point := from+d*(0.23 if i%3 else 0.37)*(1-u)
			if q.ally:
				point += UP*0.19
			Ink.line(out,from,point,maxf(0.029,0.096*(1.0-u)),Lens.ROSE if q.ally else WHITE,1.53-u)

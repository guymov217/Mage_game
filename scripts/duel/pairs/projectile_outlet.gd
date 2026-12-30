extends "res://scripts/duel/pairs/door_cast.gd"
## One exit keeps the original aim. Neither the mouth nor the target
## tracks an opponent once the warning starts.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
var sender: Node
var index := 0
var spent := {}


func wall() -> void:
	note("wall_to_bolt")
	bolt()


func burst() -> void:
	var a := spot_ahead()
	if not a.is_finite():
		return
	for i in 3:
		index = i
		var b := ground(a+flat_aim().cross(UP)*float(cfg.split_m)*[0.0,1.0,-1.0][i])
		if b.is_finite() and sees(ev.tip,b+UP*0.59):
			_point(b,float(cfg.burst_m),1.0)


func exit_vector(at: Vector3) -> Vector3:
	var card: Dictionary = sender.ticket.tickets[index]
	var step := flat_aim().cross(UP)*float(card.flip)*float(cfg.side_m)
	if spec.form=="burst" and index!=0:
		step = flat_aim().cross(UP)*float(cfg.side_m)*(1.0 if index==1 else -1.0)
	var high := UP*float(cfg.side_h)
	if not Mouth.clear(self,at,at+step+high,0.31):
		step = -step
	return step+high


func _point(at: Vector3,r: float,k: float,wait := 0.0,single := 0) -> void:
	var n := marks.size()
	super(at,r,k,wait,single)
	if marks.size()==n:
		return
	var q: Dictionary = marks.back()
	q["index"] = index
	q["revealed"] = false
	q["goal"] = at+UP*0.98
	q["victim"] = null
	var best := r
	for f: Fighter in others():
		if not eligible(f,single) or not is_instance_valid(f.torso):
			continue
		var gap := flat_gap(f,at)
		if gap>best or not sees(q.exit,f.torso.global_position) or (spec.form=="burst" and index!=0 and gap>0.75):
			continue
		q.victim = f
		q.goal = f.torso.global_position
		best = gap
	# A single ticket cannot fund an entire ring of duplicate Bolts.
	if spec.form in ["beam","nova"] and (q.victim==null or n>0):
		marks.erase(q)
		if not marks.is_empty():
			note("exit",marks[0].exit)


func after(_dt: float) -> void:
	if not is_instance_valid(sender) or sender.retired:
		retire()
		return
	for q: Dictionary in marks:
		if not q.revealed and age>=float(q.due)-Tuning.f("combo.chaos.space_reveal_s"):
			q.revealed = true
			note("reveal",sender.ticket.tickets[q.index].id)
			cue("bubble_pop",q.exit)


func unfold(q: Dictionary) -> void:
	if not is_instance_valid(sender) or sender.retired or spent.has(q.index):
		return
	spent[q.index] = true
	if not sees(q.exit,q.goal):
		note("blocked_exit",q.exit)
		return
	if is_instance_valid(q.victim):
		var f: Fighter = q.victim
		if not eligible(f,q.single) or not is_instance_valid(f.torso):
			return
		if brushes(f,q.goal,0.26)!=null and Mouth.guarded(self,f,q.gate,f.torso.global_position,"chaos"):
			return
	elif q.single!=0:
		return
	sender.dispatch(q)


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("ffacfa"),1.02)
	if not is_instance_valid(sender):
		return
	for q: Dictionary in marks+fields:
		var card: Dictionary = sender.ticket.tickets[q.index]
		var tint := Die.color(card.id) if q.revealed else Die.color("chaos")
		var side: Vector3 = q.dir.cross(UP)
		for j in 15:
			var v: Vector3 = side.rotated(q.dir,TAU*j/15.0)
			var p: Vector3 = q.exit+v*0.57
			out.append(VoxelShape.cube(p,0.097 if j%3 else 0.143,tint,1.07))

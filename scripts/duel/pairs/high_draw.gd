extends "res://scripts/duel/pairs/sure_hand.gd"
## Two body cards with replacement. A tie stays on the upper strand.
## Only the winning native actor ever enters the world.
var claimants := {}
var flicker := 0.0


func release_look() -> Dictionary:
	_seed()
	if ticket.is_empty():
		return {"chunks":[PEARL,PINK],"sparks":[PINK],"light":PINK,"n":9}
	var card: Dictionary = ticket.tickets[0]
	var a := Die.color(card.first_hint)
	var b := Die.color(card.second_hint)
	return {"chunks":[PINK,a,b],"sparks":[a,b],"light":PINK,"n":15}


func start() -> void:
	flicker = Tuning.f("combo.chaos.arcane_flicker_s")
	super()
	if not retired and not plays.is_empty():
		var card: Dictionary = ticket.tickets[0]
		note("two_tells",[card.first_hint,card.second_hint])


func _actual(id: String) -> SpellSpec:
	var rolled := super(id)
	if spec.form=="burst":
		# The paid Burst has three lines, not three more Bursts.
		rolled.form = "bolt"
		rolled.copies = 1
		rolled.power /= float(ticket.tickets.size())
		rolled.name = Grammar.name_from_parts(Grammar.name_parts(rolled.subject,rolled.payload,rolled.form,false,"",rolled.size_class))
	return rolled


func _event(rolled: SpellSpec,index: int,total: int) -> CastEvent:
	var draw := super(rolled,index,total)
	if total>1:
		var yaw := [0.0,-1.0,1.0]
		draw.aim_dir = ev.aim_dir.rotated(UP,deg_to_rad(float(cfg.half_deg))*float(yaw[index])).normalized()
		var reach := ev.tip.distance_to(ev.lock_point) if ev.lock_point.is_finite() else float(cfg.beam_m)
		draw.lock_point = ev.tip+draw.aim_dir*reach
		draw.press_point = draw.lock_point
		draw.set_meta(&"ord_high_lines",claimants)
	return draw


func _marks(out: Array) -> void:
	if ticket.is_empty() or not is_instance_valid(source) or flicker<=0.0:
		return
	var spin := 0.0 if quiet else age*14.0
	var fade := clampf((age-flicker*0.6)/(flicker*0.4),0.0,1.0)
	var flash := 0.0 if quiet else maxf(0.0,1.0-absf(age-flicker)/0.085)
	var side := flat_aim().cross(UP)
	for child: Node in _live_plays():
		var card: Dictionary = ticket.tickets[int(child.get_meta(&"grave_index",0))]
		var centers := []
		for p: SolidPieces.Piece in _flights(child):
			centers.append(p.pos)
		var d: Vector3 = child.ev.aim_dir
		if centers.is_empty() and age<float(cfg.mark_s):
			centers.append(ev.tip+d*0.81)
		for center: Vector3 in centers:
			for strand in 2:
				var won: bool = (strand==0)==(card.id==card.a)
				var weight := 1.0 if won else 1.0-fade
				if weight<0.01:
					continue
				var tint := Die.color(card.first_hint if strand==0 else card.second_hint)
				if won:
					tint = tint.lerp(Die.color(card.id),fade).lerp(PEARL,flash)
				var sign_ := 1.0 if strand==0 else -1.0
				for k in 7:
					var step_ := float(k)/6.0
					var angle := spin-step_*1.7
					var r := sign_*(0.077+0.109*step_)*weight
					var pos := center+(UP*cos(angle)+side*sin(angle))*r-d*(0.54*step_)
					out.append(VoxelShape.cube(pos,(0.079-0.033*step_)*weight,tint.lerp(PINK,0.42*step_),0.95+flash*0.23))
			if flash>0.0:
				out.append(VoxelShape.cube(center,0.101+0.061*flash,PEARL,1.06))

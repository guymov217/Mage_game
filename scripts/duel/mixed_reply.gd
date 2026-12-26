extends RefCounted
## The first school's delivered impulse is the input to the second.
## Local coordinates are right, up, forward. The defender can take a
## step between beats. No extra hit, stun, damage or target selection.
const U := Vector3.UP


static func reply(id: String, axis: Vector3, lead: Vector3, sample: Vector3, travel: Vector3) -> Vector3:
	if lead.is_zero_approx():
		return sample
	var side := axis.cross(U)
	var f := lead.dot(axis)
	var r := lead.dot(side)
	var h := lead.y
	var flat := lead.slide(U)
	var step := travel.slide(U).limit_length(1.0)
	var lift := clampf(travel.y,-1.0,1.0)
	var along := step.dot(axis)
	var across := step.dot(side)
	var turn := Vector3.ZERO
	match id:
		"fire":
			# Convection sends a sideways slide up as a column.
			turn = U*(absf(r)+maxf(0.0,lift)) + axis*f - side*across
		"water":
			# Energy from a fall becomes a forward surge along the floor.
			turn = flat + step + axis*maxf(0.0,-h-lift)
		"earth":
			turn = -step - flat*0.6 - U*maxf(0.0,h+lift)
		"air":
			turn = side*(f+along) - axis*r + U*absf(h)
		"ice":
			# Cutting across the first skid carries a sliding foot sideways.
			turn = step + side*(r+across) - U*absf(h)*0.35
		"lightning":
			turn = side*(h-lift) + U*absf(f+along) - axis*r
		"telekinesis":
			turn = -lead - step - U*lift
		"levitation":
			turn = U*(flat.length()+maxf(0.0,-lift)) - flat*0.45
		"metal":
			turn = -side*(r+across) - U*(absf(f)+absf(along)) - axis*maxf(0.0,h)
		"psychic":
			turn = -side*(f+across) - axis*(r+along) + U*h
		"shadow":
			turn = -flat - U*absf(h) - step.rotated(U,PI*0.25)
		"necromancy":
			turn = U*maxf(0.0,-h-lift) - axis*absf(r) + side*f
		"life":
			turn = U*maxf(0.0,-h-lift) - step*0.5 - side*r
		"blood":
			turn = -axis*(absf(h)+absf(r)) - U*absf(f+along) - side*across
		"arcane":
			# Straighten the initial deflection into a line.
			turn = axis*lead.length() - side*(r+across)
		"time":
			# Rewind displacement. A stationary target gives little back.
			turn = -travel*1.5 + lead*0.25
		"blades":
			turn = side*(absf(f)+absf(h)) - axis*across + U*r
		"gravity":
			turn = -U*(flat.length()+absf(lift)) - step - axis*h
		"space":
			turn = side*(f+along) - axis*(r+across) - U*h
		"alchemy":
			turn = side*(h+lift) + U*(f+along) + axis*(r+across)
		"size":
			turn = lead*(1.0+absf(lift)) + U*step.length()
		"illusion":
			turn = side*(across-r) + axis*f - U*lift
		"sound":
			turn = flat.bounce(axis) - step + U*maxf(0.0,h+lift)
		"nature":
			turn = -step*1.6 - U*(absf(lift)+maxf(0.0,h)) - flat*0.35
		"light":
			turn = axis*absf(h+lift) + U*absf(f) - side*(r+across)
		"animation":
			turn = (flat+step).rotated(U,-PI*0.5) + U*r
		"beasts":
			turn = step*1.4 + flat + U*maxf(0.0,-h)
		"chaos":
			# Ground contacts can carry Chaos directly. A Bolt has already
			# selected its element and must never be rolled again.
			turn = lead.bounce(side) - step.rotated(U,PI*0.5)
	# Preserve the payload's role. A perfectly opposed transfer can
	# arrest the reply. The caller still applies its original impulse cap.
	return (sample + turn.limit_length(1.0)*0.67).limit_length(1.0)

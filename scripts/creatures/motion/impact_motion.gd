extends RefCounted
## A floor attack can be independent of the caster's telegraph. Read the actual
## warning and contact clocks, including longer warnings for injured players.
## Never start a new ground or keep hitting after a cancelled attack.
static func blow(a: Creature, names: Array) -> Dictionary:
	var ground = a.memory.get("ground")
	if not is_instance_valid(ground):
		return {}
	for h: Dictionary in ground.list:
		if not h.name in names or not h.phase in ["tell","live"]:
			continue
		# A volley is one casting gesture, even with delayed follow-up hits.
		if h.name in ["walking_bolts","hail_fall"] and float(h.wait) > 0.0:
			continue
		if h.phase == "live" and float(h.age) >= recovery(h):
			continue
		return h
	return {}


static func recovery(h: Dictionary) -> float:
	return minf(0.36,float(h.active))


## Positive while drawn back, negative at impact. The last part of the swing
## takes the same time at each difficulty. A lingering hazard needs no new beat.
static func stroke(h: Dictionary) -> float:
	if h.phase == "tell":
		var left := float(h.tell)-float(h.age)
		var raise := smoothstep(0.0,0.67,float(h.age)/float(h.tell))
		return lerpf(-1.0,raise,smoothstep(0.0,0.16,left))
	return smoothstep(0.035,recovery(h),float(h.age))-1.0


## Keep the readable wind-up and direction when reducing secondary movement.
static func flourish() -> float:
	var prefs: Variant = Save.get_value("settings",{})
	return 0.0 if prefs is Dictionary and prefs.get("camera_motion") in ["off","reduced"] else 1.0

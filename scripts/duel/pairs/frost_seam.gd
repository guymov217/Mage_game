extends RefCounted
## Frost runs along an edge on the skin. Only the flow added by that cut
## waits for the thaw. Older wounds and subsequent hits are independent.
const Lodged := preload("res://scripts/duel/pairs/lodged.gd")
const MARK := &"razor_frost_owner"
var on: Lodged
var part: VoxelPart
var body: Fighter
var along := Vector3.RIGHT
var span := 0.16
var locked := false
var saved := 0.0
var artery := 0.0
var life := 1.0
var t := 0.0
var done := false
var _until := 0.0
var _before := 0.0
var _spot := {}


func _init(p: VoxelPart, h: HitEvent, secs: float, lock: bool) -> void:
	part = p
	body = p.fighter
	life = secs
	on = Lodged.new(body,p,h.point,h.normal)
	var edge := SpellHits.edge_line(h,-h.normal)
	along = on.part.global_basis.inverse()*edge
	span = clampf(SpellHits.edge_of(h).length()*0.5,0.115,0.24)
	part.set_meta(MARK,get_instance_id())
	locked = lock
	if lock and not body is Creature:
		_before = p.frozen_until
		_until = maxf(_before,VoxelPart.clock()+life)
		p.frozen_until = _until
		# Fire.tick keeps a frost spot stiff for a further 0.4 seconds.
		# Never take ownership of a pre-existing spot belonging to another cast.
		if not p.spots.any(func(s): return s.kind == "frost"):
			_spot = Fire.add_spot(p,"frost",maxf(0.05,life-0.43),h.point)
	trace(h)


func trace(h: HitEvent) -> void:
	if body is Creature:
		return
	var previous: Vector2 = h.get_meta(&"seam_flow",Vector2.ZERO)
	var flow := maxf(0.0,part.bleed-previous.x)
	saved += flow
	part.bleed -= flow
	if part.artery > previous.y:
		artery = maxf(artery,part.artery)
		part.artery = previous.y
	# Frost the lips along the blade itself, even if another tooth already
	# locked a different joint or the defender has control immunity.
	for i in [-1,0,1]:
		ClothLayer.frost(body,part,h.point+SpellHits.edge_of(h)*0.35*float(i),0.52)


func valid() -> bool:
	return not done and is_instance_valid(body) and body.alive and is_instance_valid(part) and not part.severed and not part.missing and part.get_meta(MARK,0) == get_instance_id()


func finish(discard := false) -> void:
	if done:
		return
	if valid() and not discard and not body is Creature:
		part.bleed += saved
		part.artery = maxf(part.artery,artery)
	if is_instance_valid(part) and part.get_meta(MARK,0) == get_instance_id():
		part.remove_meta(MARK)
		if locked and not body is Creature:
			if is_equal_approx(part.frozen_until,_until):
				part.frozen_until = _before if _before > VoxelPart.clock() else 0.0
			if not _spot.is_empty():
				part.spots = part.spots.filter(func(s): return not is_same(s,_spot))
	done = true


## An icy cut is the first stage, never its own second blow. A passive
## hazard cannot take a limb. The torso only stiffens. For a neck a
## second large blade is also a qualifying blow.
static func breaks(h: HitEvent, trunk: bool, head: bool, cfg: Dictionary) -> bool:
	if trunk or not h.can_sever or h.caster_id < 0 or SpellHits.severed_once(h):
		return false
	if h.spell_name.to_lower() in ["rune","wall","raise","rain","debris","summon","imbue"]:
		return false
	if h.kind != "blunt" and not (head and h.kind == "cut" and h.school == "blades"):
		return false
	return h.momentum() >= float(cfg.large_J if head else cfg.medium_J)

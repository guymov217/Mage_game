extends "res://scripts/duel/pairs/rolled_size.gd"
## Two independent draws, one ordinary paid actor. A dishonest colour
## never changes its thickness or its actual class.
static func opening(pool: Array, cast: int, seed_: int, confidence: float) -> Dictionary:
	var dice := VfxSeed.rng(cast,"wild_draft",seed_)
	var school := Die.pick(pool,dice)
	var visible := school if dice.randf()<confidence else Die.pick(pool,dice,school)
	var size := VfxSeed.rng(cast,"wild_size",seed_).randi_range(0,2)
	return {"id":school,"hint":visible,"tier":size}


var first := ""


func _seed() -> void:
	if not first.is_empty():
		return
	var rolled := opening(cfg.pool,cast_id,home.room.seed_of(),float(cfg.tell))
	first=rolled.id
	tier=rolled.tier
	hint=rolled.hint


func start() -> void:
	_setup()
	_delegate(first)

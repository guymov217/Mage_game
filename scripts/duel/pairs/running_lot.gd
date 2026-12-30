extends "res://scripts/duel/pairs/soil_lot.gd"
## Body-first route. The event carries its actual starting floor so
## existing native hits can reject a target who jumped to a higher lane.


func release_look() -> Dictionary:
	_seed()
	var hue := Die.color(hint) if not hint.is_empty() else GREEN
	return {"chunks":[PINK,GREEN,hue],"sparks":[PINK,hue],"light":PINK,"n":11}


func _play(card: Dictionary,index: int,total: int) -> void:
	if card.id not in Tuning.value("combo.chaos.nature_pool") or card.order!=Cards.order(card.id,true):
		return
	super(card,index,total)
	if not plays.is_empty():
		note("floor_runner",card.id)


func _soil_accent(out: Array) -> void:
	BlossomArt.bloom(self,out,_bloom_contacts,7,Color("94cf54"),Color("ff93c1"))

extends "res://scripts/duel/pairs/loose_plate.gd"
## Only this kind of loose plate has snapped straps. Keep its real rigid
## body and surviving cells but never let an ordinary pickup restore it.

func take(_f: Fighter) -> bool:
	return false

extends "res://scripts/duel/pairs/pond_fold.gd"
## A finite actor with a swept hull. The path is locked while rolling,
## skating or tunnelling. Only an exposed animal can take a direct hit.
var mode := "waiting"
var route := {}
var wake := []
var last_trail := -1.0
var exposed := true
var direction := Vector3.FORWARD
var angle := 0.0
var timer := 0.0
var count := 0
var turned := false


func _contact(p: SolidPieces.Piece,h: Dictionary) -> void:
	if dead or not exposed or p.ward_hit or p.caster==pair.source or not h.get("first",false) or h.get("collider")!=self:
		return
	if p.school=="psychic":
		pair.repel(self)
		return
	hp -= clampf(float(p.mass_kg)*float(h.get("speed",p.vel.length()))*0.245,0.24,3.7)
	if hp<=0.0:
		retire("slain")


func emerge(up: bool) -> void:
	exposed = up
	collision_layer = VoxelPart.LAYER_WORLD if up else 0


func trace(spacing: float) -> void:
	if not wake.is_empty() and global_position.distance_to(wake.back())<spacing:
		return
	wake.append(global_position)
	if wake.size()>12:
		wake.pop_front()

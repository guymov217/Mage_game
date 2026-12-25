extends "res://tests/duel_a_kit.gd"
## How often the campaign's scripted pupil, who stands still, beats the Rector. SEED: the match's seed; one match a run.
## Used to compare two versions of the game; it proves nothing about a player who moves.
const End := preload("res://tests/campaign_input_end.gd")
const Hall := preload("res://scripts/ordan/maps/great_hall.gd")
var scene: DuelMatch
var casts := 0
var foe_spells := {}


func exam_input(ci: CasterInput, _round: int) -> void:
	ci.frame_clock = true
	ci.cam.frame_clock = true
	if not ci.caster.cast.is_connected(_mine):
		ci.caster.cast.connect(_mine)
		scene.casters[1].cast.connect(_his)


func exam_gesture(_symbol: String, _target: Vector3, _clock: float) -> void:
	pass


func _mine(_ev: CastEvent) -> void:
	casts += 1


func _his(ev: CastEvent) -> void:
	if ev.spec != null:
		var k := "%s+%s %s" % [ev.spec.subject, ev.spec.payload, ev.spec.form]
		foe_spells[k] = int(foe_spells.get(k, 0)) + 1


func _ready() -> void:
	scene = DuelMatch.start(self, {"mode":"bot","foe":"bot","arena":"library","rector":true,"rector_tier":"trials",
		"room_looks":[null,Hall.rector_look()],"seed":int(OS.get_environment("SEED"))})
	var s := AcademySession.new()
	s.scene = scene
	var times := []
	scene.round_ended.connect(func(i: Dictionary): times.append([i.winner_slot, snappedf(i.time_s, 0.1), i.voxels_lost]))
	await End.new().rector(self, s)
	var won := int(scene.score[0]) > int(scene.score[1])      # (the match alone: graduation also asks for a finished campaign)
	print("RATE ", JSON.stringify({"seed":int(OS.get_environment("SEED")),"won":won,"score":scene.score,"rounds":times,"casts":casts,"his":foe_spells}))
	s.free()
	get_tree().quit()

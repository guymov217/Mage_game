class_name DuelReplay
extends Node
## The recorder of a two-seat duel, and nothing else. It never plays anything: Guy, 30 Dec, took down the 3 s that played by
## themselves between rounds (docs/DESIGN.md "לולאות המשחק"). While a round is fought it samples, duel.replay_hz times a
## second, both bodies' part transforms, both duellists' camera poses and both casters' visible traces (the WandTrace's
## points in the world and their colour), and hands each sample to ReplayArchive: the recording a player may open himself on
## the match's end page (replay_view.gd). With no archive nobody could ever see a recording, and nothing is sampled.

var court: Courtyard
var duel: DuelMatch
var last: Dictionary = {}          ## the newest sample: {t, bodies: [[Transform3D per part] per slot], cams: [Transform3D or null], traces: [{pts, color} or {}]}
var _next_t := 0.0


static func attach(c: Courtyard, m: DuelMatch) -> DuelReplay:
	var r := DuelReplay.new()
	r.name = "DuelReplay"
	r.court = c
	r.duel = m
	c.add_child(r)
	return r


## The round's clock `t`: a sample every 1 / duel.replay_hz.
func record(t: float) -> void:
	if duel == null or duel.archive == null or t + 1e-6 < _next_t:
		return
	_next_t = t + 1.0 / maxf(1.0, Tuning.f("duel.replay_hz"))
	var bodies := []
	var cams := []
	var traces := []
	for s in 2:
		var w := _wizard(s)
		var parts := []
		if w != null and w.f != null:
			for p: VoxelPart in w.f.parts:
				parts.append(p.global_transform if is_instance_valid(p) and p.is_inside_tree() else Transform3D())
		bodies.append(parts)
		var cam: Variant = duel.cams[s]
		cams.append((cam as Camera3D).global_transform if cam is Camera3D and is_instance_valid(cam) and (cam as Camera3D).is_inside_tree() else null)
		traces.append(_trace_of(s))
	last = {"t": t, "bodies": bodies, "cams": cams, "traces": traces}
	duel.archive.capture(duel, last)


func _wizard(s: int) -> Wizard:
	if court == null or not is_instance_valid(court) or court.wizards.size() <= s:
		return null
	return court.wizards[s]


## Slot `s`'s visible trace now (the one being drawn, or the last one while it fades): its points in the world, at most
## 64, and its colour; {} when none shows.
func _trace_of(s: int) -> Dictionary:
	var ci: CasterInput = duel.inputs[s] if duel != null else null
	if ci == null or not is_instance_valid(ci):
		return {}
	var wt: WandTrace = ci.trace if ci.trace != null and is_instance_valid(ci.trace) else null
	if wt == null and ci.last_trace != null and is_instance_valid(ci.last_trace) and ci.last_trace.fade > 0.0:
		wt = ci.last_trace
	if wt == null or wt.pts.size() < 2:
		return {}
	var out := PackedVector3Array()
	var step := maxi(1, int(ceil(wt.pts.size() / 64.0)))
	for i in range(0, wt.pts.size(), step):
		out.append(wt.world_of(wt.pts[i]))
	return {"pts": out, "color": wt.color}

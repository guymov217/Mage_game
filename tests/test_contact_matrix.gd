extends Node
## Pure, quick coverage of the live lab's motion functions. This is a
## profile audit, not 784 playthroughs, hit confirmations or a win rate.
## Pass --contact-report to save the JSON locally under user://.
const Profile := preload("res://scripts/duel/contact_profile.gd")
const FloorMix := preload("res://scripts/duel/school_floor.gd")
const Ordered := preload("res://scripts/duel/ordered_ground.gd")
const Art := preload("res://scripts/duel/school_contact_art.gd")
const OUT := "user://school_contact.json"
const F := Vector3.FORWARD
const U := Vector3.UP
var t


func _vector(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]


func _traits(a: String, b: String, moving: bool) -> Array:
	var cfg: Dictionary = Tuning.value("party.lab")
	var v := Vector3(2.0, -1.5, -1.0) if moving else Vector3.ZERO
	var wet := 1.0 if moving else 0.0
	var fixed := 0.65 if moving else 0.0
	var first := Profile.response(a, F, v, wet, fixed, fixed)
	var hit := Profile.combine(first, Vector3.ZERO, float(cfg.dv_mps) * float(cfg.share))
	var second := Profile.response(b, F, v + hit, wet, fixed, fixed)
	var after := Profile.combine(second, Vector3.ZERO, float(cfg.dv_mps) * (1.0 - float(cfg.share)))
	t.check(hit.is_finite() and after.is_finite() and hit.length() + after.length() <= float(cfg.dv_mps) + 0.00001,
		"two bounded physical stages " + a + " + " + b)
	return [_vector(hit), _vector(after)]


# Include no glyph names, labels, colors or metadata in a collision key.
# Distinct means different physical requests in at least one sample.
func _collect(index: Dictionary, key: Array, id: String) -> void:
	var k := JSON.stringify(key)
	if not index.has(k):
		index[k] = []
	index[k].append(id)


func _ties(index: Dictionary) -> Array:
	return index.values().filter(func(items: Array): return items.size() > 1)


func test_all_784_pair_routes_and_physical_motion_collisions() -> void:
	var ids := []
	for g: String in GlyphShapes.all_symbols():
		ids.append(GlyphBank.school_of(g))
	var rows := {}
	var groups := {}
	var lifts := {}
	var routes := {}
	var rune_groups := {}
	var same_order := []
	for a: String in ids:
		for b: String in ids:
			var id := a + "+" + b
			var entry := {"bolt":"native", "rune":"native", "raise":"not_in_picker"}
			rows[id] = entry
			if a in Profile.NATIVE and b in Profile.NATIVE:
				continue
			if a == b:
				entry.merge({"bolt":"double", "rune":"single_subject", "raise":"stand_in"}, true)
				continue
			if not t.check(Profile.mixed(a,b), "ordered eligibility " + id):
				continue
			var body := "physical"
			if a == "illusion":
				body = "phantom"
			elif a == "chaos" or b == "chaos":
				body = "seeded_roll"
			entry.bolt = body
			var special := Ordered.pattern(a,b)
			entry.rune = "biased_subject" if special == "" else special
			entry.raise = ("rider" if a in Profile.NATIVE else "field") if special == "" else special
			entry["delay_s"] = Profile.definition(b)[2]
			entry["zones"] = [Profile.definition(a)[1], Profile.definition(b)[1]]
			if entry.raise == "field":
				entry["path"] = Profile.definition(a)[0]
			if body == "physical" or entry.raise == "field":
				var dry := _traits(a, b, false)
				var moving := _traits(a, b, true)
				entry["dry_still"] = dry
				entry["wet_moving"] = moving
				if body == "physical":
					_collect(groups, [dry, moving], id)
				if entry.raise == "field":
					_collect(lifts, [dry, moving], id)
			if entry.rune == "biased_subject":
				# At a fixed incoming elevation measure the payload alone.
				# Is it giving this same subject a different trajectory?
				var sample := []
				for speed: Vector3 in [Vector3.ZERO, Vector3(2,-1.5,-1)]:
					var tail := Profile.response(b, F, speed, 0.5, 0.5, 0.5)
					var bent := FloorMix.bend(F, tail, 1.0 - float(Tuning.value("party.lab").share))
					t.check(bent.length() <= 1.00001, "rune cannot amplify " + id)
					sample.append(_vector(bent))
				entry["rune_reference"] = sample
				if not rune_groups.has(a):
					rune_groups[a] = {}
				_collect(rune_groups[a], sample, id)
	for id: String in rows:
		var entry: Dictionary = rows[id]
		for form: String in ["bolt", "raise", "rune"]:
			var key := form + "/" + String(entry[form])
			routes[key] = int(routes.get(key, 0)) + 1
		var keys := id.split("+")
		if entry.bolt == "physical" and keys[0] < keys[1]:
			var reverse: Dictionary = rows[keys[1] + "+" + keys[0]]
			if reverse.bolt == "physical" and entry.dry_still == reverse.dry_still and entry.wet_moving == reverse.wet_moving:
				same_order.append(id)
	var rune_ties := []
	for index: Dictionary in rune_groups.values():
		rune_ties.append_array(_ties(index))
	var collisions := {"motion":_ties(groups), "raise":_ties(lifts), "rune_same_subject":rune_ties, "reverse":same_order}
	t.eq(rows.size(), 784, "28 by 28")
	t.eq([routes["bolt/native"], routes["bolt/double"], routes["bolt/phantom"], routes["bolt/seeded_roll"], routes["bolt/physical"]],
		[49,21,27,53,634], "all contact paths")
	t.eq([routes["raise/rider"], routes["raise/field"], routes["rune/biased_subject"]], [147,565,712], "all new floor paths")
	t.check(same_order.is_empty(), "two-sample trait distinguishes both orders, see local report")
	print("   contact paths ", routes, " duplicate profile groups ", _ties(groups).size(), " / ", _ties(lifts).size(), " / ", rune_ties.size())
	if "--contact-report" in OS.get_cmdline_user_args():
		var report := {"version":1, "scope":"trait samples before native material blending, target protection, body weighting or collision integration",
			"units":"m/s, rounded to 0.01. rune_reference uses a unit base vector.", "routes":routes,
			"collisions":collisions, "pairs":rows}
		var stream := FileAccess.open(OUT, FileAccess.WRITE)
		if t.check(stream != null, "open report"):
			stream.store_string(JSON.stringify(report, "  "))
			stream.flush()
			t.eq(stream.get_error(), OK, "write report")
			stream.close()
			print("   ", ProjectSettings.globalize_path(OUT))


func test_school_response_uses_prior_motion_and_environment() -> void:
	var step := F * 2.0
	var ice := Profile.response("ice", F, step, 1.0, 0.0, 0.0)
	var grounded := Profile.response("gravity", F, Vector3.ZERO, 0.0, 0.0, 0.0)
	var falling := Profile.response("gravity", F, Vector3.DOWN * 5.0, 0.0, 0.0, 0.0)
	t.check(grounded.dot(F) < -0.25 and falling.y < grounded.y, "well drags on the floor, pulls down in flight")
	var rewind := Profile.response("time", F, step, 0.0, 0.0, 0.0)
	var bend := Profile.response("space", F, step, 0.0, 0.0, 0.0)
	t.check(ice.dot(step) > 0.0 and rewind.dot(step) < 0.0 and absf(bend.x) > 0.1, "slide, brake and turn")
	for id: String in ["fire","water","lightning","ice","gravity","time","space","blood","size","alchemy"]:
		var dry := Profile.response(id, F, Vector3.ZERO, 0.0, 0.0, 0.0)
		var moving := Profile.response(id, F, Vector3(2,-1,1), 1.0, 1.0, 1.0)
		t.check(dry != moving and dry.length() <= 1.00001 and moving.length() <= 1.00001, "context matters for " + id)


func test_field_lines_have_gaps_and_one_bounded_draw_batch() -> void:
	var seen := {}
	var c := Courtyard.new()
	for key: String in GlyphShapes.all_symbols():
		var id := GlyphBank.school_of(key)
		var lines := Profile.path(id, F, 0.8)
		var reaches := 0
		for i in 16:
			if Profile.inside(lines, F.rotated(U, TAU * i / 16.0) * 1.15, 0.44):
				reaches += 1
		t.check(not lines.is_empty() and reaches > 0 and reaches < 16 and Profile.inside(lines, Vector3.ZERO, 0.44), "visible escape lane " + id)
		var cue := Art.new()
		cue.mark(c, id, "water", lines, 0.44)
		cue.field_frame(0.7, -0.1)
		t.check(cue.used > 0 and cue.used < Art.CAP and cue.multimesh.visible_instance_count == cue.used, "complete field " + id)
		cue.free()
		seen[Profile.definition(id)[0]] = true
	c.free()
	t.eq(seen.size(), 8, "eight floor patterns")

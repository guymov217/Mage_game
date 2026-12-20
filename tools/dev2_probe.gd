extends SceneTree
## DEV SET probe (builder, round 2b): draws symbols with the verifier-2 hand on the builder's own people and seeds
## (tools/dev2_run.gd: people 424242, sym16 seeds 3610000 + symbol x 1000 + j) and prints every misread with the
## recognizer's debug (cut hypotheses, structure features).
##   godot --headless --path . --script res://tools/dev2_probe.gd -- <symbol|all|sym+sym[+sym]> [n] [ending] [people_seed] [base_seed] [all] [charge_s]
const Hand := preload("res://tests/casting/verify2_hand.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var which: String = a[0] if a.size() > 0 else "all"
	var n := int(a[1]) if a.size() > 1 else 100
	var ending: String = a[2] if a.size() > 2 else "burst"
	var ps := int(a[3]) if a.size() > 3 else 424242
	var base := int(a[4]) if a.size() > 4 else 3610000
	var show_all := a.size() > 5 and a[5] == "all"
	var people := Hand.make_people(20, ps)
	var rec := Recognizer.new()
	rec.debug = true
	# speed knobs for experiments (env): Q_PER_LABEL, Q_SHORTLIST, Q_MAX_STARTS, Q_RUNNER_STARTS
	if OS.has_environment("Q_PER_LABEL"):
		rec.q.per_label = int(OS.get_environment("Q_PER_LABEL"))
	if OS.has_environment("Q_SHORTLIST"):
		rec.q.shortlist = int(OS.get_environment("Q_SHORTLIST"))
	if OS.has_environment("Q_MAX_STARTS"):
		rec.q.max_starts = int(OS.get_environment("Q_MAX_STARTS"))
	if OS.has_environment("Q_RUNNER_STARTS"):
		rec.q.runner_starts = int(OS.get_environment("Q_RUNNER_STARTS"))
	var quiet := OS.has_environment("QUIET")
	var charge := float(a[6]) if a.size() > 6 else 0.0
	var syms: Array = Hand.LAUNCH_SYMS if which == "all" else [which]
	var tot := 0
	var ok := 0
	var us := 0
	var ranks := {}
	for s: String in syms:
		var good := 0
		for j in n:
			var chain: Array = s.split("+")
			var sd := base + Hand.LAUNCH_SYMS.find(chain[0]) * 1000 + j + (chain.size() - 1) * 50000
			var spec := {"syms": chain, "ending": ending}
			if charge > 0.0:
				spec["charge"] = charge
			var d: Dictionary = Hand.draw(people[j % 20], spec, sd)
			var r := rec.recognize(d["stroke"])
			us += rec.last_us
			var wr: int = rec.last_debug.get("win_rank", 0)
			ranks[wr] = int(ranks.get(wr, 0)) + 1
			if wr >= 3:
				print("RANK%d %s seed %d right=%s" % [wr, s, sd, str(r.subject().symbol == s and r.ending == ending)])
			var g := r.subject()
			var read: Array = []
			for x in r.glyphs:
				read.append(x.symbol)
			var right := read == chain and r.ending == ending
			tot += 1
			if right:
				ok += 1
				good += 1
			if (not right or show_all) and not quiet:
				print("%s p%d seed %d -> %s %s %.3f q%d run=%s %.3f end=%s cut=%s | %s | %s | %s" % [s, j % 20, sd, str(read), g.symbol, g.confidence, r.quality, g.runner_up, g.runner_up_confidence, r.ending, rec.last_debug.get("cut", ""), rec.last_debug.get("burst", ""), rec.last_debug.get("feat", ""), str(rec.last_debug.get("hyps", []))])
		if not quiet:
			print("== %s %d/%d" % [s, good, n])
	print("winner rank among searched cuts (0 = no cut): ", ranks)
	print("TOTAL %d/%d  mean %.2f ms  per stroke: searches %.2f pruned %.2f matches %.1f greedy %.1f inner %.0f" % [ok, tot, float(us) / tot / 1000.0,
		float(rec.stats_searches) / tot, float(rec.stats_pruned) / tot, float(rec.q.stats_matches) / tot, float(rec.q.stats_cloud_calls) / tot, float(rec.q.stats_inner) / tot])
	quit()

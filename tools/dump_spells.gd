extends SceneTree
## Prints the 12 example spells of docs/DESIGN.md "דוגמאות לקסמים משולבים" as the grammar composes them (a clean,
## non-perfect cast, standing, full mana), plus the cost anchors of "עלות קסם". Headless:
##   godot --headless --path . --script res://tools/dump_spells.gd [-- --out=/abs/path.txt]
## With --out the same text is also written to that file.

const Ex := preload("res://tests/casting/spell_examples.gd")


func _init() -> void:
	var out_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.substr(6)
	var lines: PackedStringArray = []
	lines.append("ORDAN stage 4: the spell grammar on the 12 doc examples (docs/DESIGN.md \"דוגמאות לקסמים משולבים\")")
	lines.append("clean cast (accuracy 0.8, not perfect), standing (+15%), full mana, no repeats. medium size and speed unless the stroke says otherwise.")
	lines.append("power = total multiplier; radius m; speed m/s (bolt: missile, raise: rise); mass kg per copy; momentum = mass x speed; cost = mana")
	lines.append("")
	var head := "%-2s  %-32s  %-22s  %-5s  %-21s  %5s  %6s  %6s  %6s  %7s  %6s  %s" % ["#", "stroke", "name", "form", "subject / payload",
		"power", "radius", "speed", "mass", "moment", "cost", "also"]
	lines.append(head)
	lines.append("-".repeat(head.length() + 30))
	for e: Dictionary in Ex.all():
		var ctx := CastContext.new()
		var s := Grammar.compose(e["r"], ctx)
		var ex := Grammar.extras(s)
		var parts := "%s / %s" % [s.subject, s.payload if s.payload != "" else "-"]
		var also: PackedStringArray = []
		if s.copies > 1:
			also.append("x%d copies fan %.0f deg" % [s.copies, s.spread_deg])
		if s.duration_s > 0.0:
			also.append("lasts %.1f s" % s.duration_s)
		if s.combo != "":
			also.append("combo " + s.combo)
		if s.charge > 1.0:
			also.append("charge x%.2f" % s.charge)
		if absf(s.heat) > 0.0:
			also.append("heat %+.1f" % s.heat)
		if s.wet > 0.0:
			also.append("wet %.1f" % s.wet)
		if s.charge_e > 0.0:
			also.append("charge_e %.1f" % s.charge_e)
		if absf(s.push) > 0.0:
			also.append("push %+.2f" % s.push)
		also.append(s.damage_kind)
		if bool(ex.get("summon", false)):
			also.append("summon")
		if ex.has("beam_mana_per_s"):
			also.append("+%.1f mana/s held" % float(ex["beam_mana_per_s"]))
		lines.append("%-2d  %-32s  %-22s  %-5s  %-21s  %5.2f  %6.2f  %6.1f  %6.2f  %7.1f  %6.1f  %s" % [int(e["id"]), String(e["stroke"]),
			s.name, s.form, parts, s.power, s.radius_m, s.speed_mps, s.mass_kg, float(ex.get("momentum", 0.0)), s.mana_cost, ", ".join(also)])
		lines.append("    doc: %s" % String(e["expect"]))
	lines.append("")
	lines.append("cost anchors (\"עלות קסם\": a small fire Bolt ~12, a large charged fireball with a payload ~70):")
	var small := Grammar.compose(Ex.result([Ex.glyph("M", "fire")], "bolt", RecognitionResult.Size.SMALL), CastContext.new())
	var big := Grammar.compose(Ex.result([Ex.glyph("M", "fire"), Ex.glyph("spiral", "air")], "bolt", RecognitionResult.Size.LARGE,
		RecognitionResult.Speed.MEDIUM, Tuning.f("casting.full_charge_s")), CastContext.new())
	lines.append("  small fire Bolt                                  %6.2f  (%+.1f%% vs 12)" % [small.mana_cost, (small.mana_cost / 12.0 - 1.0) * 100.0])
	lines.append("  large, fully charged fireball + air payload      %6.2f  (%+.1f%% vs 70)  = 12 x 2.5 x %.2f (charge cost) x 1.4 x 1.0" % [big.mana_cost,
		(big.mana_cost / 70.0 - 1.0) * 100.0, float(Grammar.extras(big)["cost_parts"]["charge"])])
	lines.append("  (doc formula with charge x2.5 in the cost would give %.1f; see mana.charge_cost_max)" % (12.0 * 2.5 * 2.5 * 1.4))
	var text := "\n".join(lines) + "\n"
	print(text)
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f == null:
			push_error("dump_spells: cannot write %s" % out_path)
		else:
			f.store_string(text)
			f.close()
	quit()

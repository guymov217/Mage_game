extends RefCounted
## The second pass moves a single existing cloud. Its owner, heat,
## radius and remaining lifetime stay with it, including native steam.
const Mist := preload("res://scripts/duel/pairs/steam.gd")
const Door := preload("res://scripts/duel/pairs/portal_mouth.gd")
const UP := Vector3.UP


static func _nearest(c: Node, g: Dictionary, best: Dictionary, row: Dictionary, key: String, kind: String, rise := 0.0) -> void:
	if int(row.get("flank_trips", 0)) >= 2 or row.get("gone", false) or row.get("drowned", false):
		return
	var p: Vector3 = row[key]
	var test := p + UP * minf(rise * 0.43, 0.81)
	var gap := test.distance_to(c.ev.tip)
	if gap > float(best.range_m) or not c.sees(c.ev.tip, test):
		return
	var dest: Vector3 = g.at + UP * (0.06 if rise > 0.0 else 1.12)
	if not c.sees(g.exit, dest + UP * minf(rise * 0.43, 0.81)) or (rise > 0.0 and not c.sees(dest, dest + UP * rise)):
		return
	if row.has("origin") and (dest.y + row.origin.y - p.y < g.at.y or not c.sees(dest, dest + (row.origin - p))):
		return
	best.merge({"range_m":gap, "row":row, "key":key, "kind":kind, "to":dest}, true)


static func ferry(c: Node, g: Dictionary) -> bool:
	if g.passes != 1 or not g.open or c.age > float(g.due) + Tuning.f("combo.space_air.draught_s"):
		return false
	var best := {"range_m":Tuning.f("combo.space_air.draught_m")}
	if is_instance_valid(c.court.matter):
		for cloud: Dictionary in c.court.matter.clouds:
			if cloud.get("kind", "") in ["smoke","steam","fog"] and float(cloud.get("density", 0.0)) > 0.0:
				_nearest(c, g, best, cloud, "centre", "cloud")
	for other: Node in c.home._alive():
		if other == c:
			continue
		if other.spec.subject + "+" + other.spec.payload in ["fire+shadow","air+shadow"] and "banks" in other and other.has_method("height"):
			for bank: Dictionary in other.banks:
				if other.age >= float(bank.get("release", 0.0)) and other.age < float(bank.get("ends", bank.get("end", INF))):
					_nearest(c, g, best, bank, "at", "bank", float(other.height(bank)))
		for child in other.get_children():
			if child is Mist:
				for parcel: Dictionary in child.parcels:
					_nearest(c, g, best, parcel, "at", "parcel")
	# A visible plume fills a draught only if no real obscurant can.
	if not best.has("row"):
		for plume: Dictionary in c.home.scar.plumes:
			if c.home.scar.age < float(plume.t0) + float(plume.life):
				_nearest(c, g, best, plume, "at", "plume")
	if not best.has("row") or not Door.pass_once(c, g):
		return false
	var row: Dictionary = best.row
	var before: Vector3 = row[best.key]
	row[best.key] = best.to
	row["flank_trips"] = int(row.get("flank_trips", 0)) + 1
	if row.has("origin"):
		row.origin += best.to - before
	if best.kind == "parcel":
		var v: Vector3 = row.vel
		row.vel = g.dir * minf(2.14, v.slide(UP).length()) + UP * maxf(0.0, v.y)
	if best.kind == "bank" and row.has("track"):
		row.dir = g.dir
		row.lofted = false
	c.air_marks.append({"a":before, "b":best.to, "d":g.dir, "born":c.age, "last":float(c.age) + 0.53, "smoke":true, "out":g.exit})
	c.note("cloud", {"from":before, "to":best.to, "kind":best.kind})
	c.cue("bubble_out", g.exit)
	return true

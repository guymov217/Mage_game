extends OrdanTest
## The destruction system's data (docs/tech/destruction.md test 3): every new tuning key exists with a doc section;
## data/masonry.json's families are whole; the academy ward's colour stands at least ward.min_school_dE (CIEDE2000)
## from every launch school's colour. (What needs Breakable.KINDS or ChunkSound, which need the game's autoloads, is in
## the physics gate: tests/test_ds_room.gd test_kinds.)

const KEYS := ["masonry.hp_ref_m3", "masonry.hp_scale_min", "masonry.hp_scale_max", "masonry.carry_frac",
	"masonry.rest_min_frac", "masonry.land_break_J", "masonry.land_min_drop_m", "masonry.land_keep", "masonry.fall_hit_kg",
	"masonry.fall_hit_J_max", "masonry.pool_r_m", "masonry.pool_spread_s", "masonry.drum_hp_mul", "masonry.chip_below_frac",
	"masonry.creak_shift_m", "masonry.creak_tilt_deg", "masonry.fall_push_mps",
	"structure.creak_s", "structure.creak_arch_s", "structure.wake_per_tick", "structure.burst_per_tick",
	"structure.hits_per_tick", "structure.area_max", "structure.max_nodes", "floor.tile_t_m", "floor.crater_depth_m",
	"debris.live_max", "debris.gameplay_litres", "debris.air_fix_max_m", "debris.live_burst", "debris.fix_mps", "debris.stood_s", "debris.sink_s", "debris.merge_after_s",
	"debris.merge_every_s", "debris.merge_cell_m", "debris.merge_per_tick", "debris.merge_min", "debris.lod_far_m",
	"debris.dust_head_alpha", "ward.behind_m", "ward.lid_m", "ward.lid_room_m", "ward.thick_m", "ward.show_m",
	"ward.near_alpha", "ward.warn_m", "ward.touch_min_mps", "ward.ripple_mps", "ward.ripple_s", "ward.ripple_alpha",
	"ward.min_school_dE", "ward.color_rgb", "ward.post_step_m", "ward.friction", "ward.bounce", "ward.full_power_Ns", "ward.style", "ward.deep_rgb", "ward.flare_rgb",
	"ward.depth_m", "ward.drift_mps", "ward.weave_m", "ward.pane_m", "ward.glyph_m",
	"room.moon_energy", "room.ambient_energy", "room.torch_energy", "room.torch_range_m", "room.fill_energy",
	"room.lantern_energy", "room.light_fade_s"]


func test_tuning_keys() -> void:
	for k: String in KEYS:
		var e := Tuning.entry(k)
		check(not e.is_empty(), "%s missing" % k)
		check(String(e.get("doc", "")) != "", "%s has no doc section" % k)


func test_families() -> void:
	var fam: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/masonry.json")).families
	at_least(fam.size(), 30, "families")
	for name in fam:
		var f: Dictionary = fam[name]
		for key in ["kinds", "len", "h", "depth", "k", "need", "gameplay", "sound", "voxel"]:
			check(f.has(key), "%s has %s" % [name, key])
		var lb: Dictionary = Tuning.value("masonry.land_break_J")
		for kd in f.kinds:
			check(lb.has(kd), "%s's kind %s has a landing strength" % [name, kd])
		var nd = f.need
		check((nd is String and nd in ["ends", "all"]) or (not nd is String and int(nd) >= 1), "%s's need" % name)


## CIEDE2000 between two sRGB colours.
static func _lab(c: Color) -> Vector3:
	var lin := func(u: float) -> float: return u / 12.92 if u <= 0.04045 else pow((u + 0.055) / 1.055, 2.4)
	var r: float = lin.call(c.r)
	var g: float = lin.call(c.g)
	var b: float = lin.call(c.b)
	var x := (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
	var y := 0.2126 * r + 0.7152 * g + 0.0722 * b
	var z := (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
	var f := func(t: float) -> float: return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0
	var fx: float = f.call(x)
	var fy: float = f.call(y)
	var fz: float = f.call(z)
	return Vector3(116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))


static func de2000(c1: Color, c2: Color) -> float:
	var l1 := _lab(c1)
	var l2 := _lab(c2)
	var C1 := sqrt(l1.y * l1.y + l1.z * l1.z)
	var C2 := sqrt(l2.y * l2.y + l2.z * l2.z)
	var Cm := (C1 + C2) * 0.5
	var G := 0.5 * (1.0 - sqrt(pow(Cm, 7) / (pow(Cm, 7) + pow(25.0, 7))))
	var a1 := l1.y * (1.0 + G)
	var a2 := l2.y * (1.0 + G)
	var c1p := sqrt(a1 * a1 + l1.z * l1.z)
	var c2p := sqrt(a2 * a2 + l2.z * l2.z)
	var h1 := fposmod(rad_to_deg(atan2(l1.z, a1)), 360.0)
	var h2 := fposmod(rad_to_deg(atan2(l2.z, a2)), 360.0)
	var dL := l2.x - l1.x
	var dC := c2p - c1p
	var dh := h2 - h1
	if c1p * c2p == 0.0:
		dh = 0.0
	elif dh > 180.0:
		dh -= 360.0
	elif dh < -180.0:
		dh += 360.0
	var dH := 2.0 * sqrt(c1p * c2p) * sin(deg_to_rad(dh * 0.5))
	var Lm := (l1.x + l2.x) * 0.5
	var Cpm := (c1p + c2p) * 0.5
	var hm := h1 + h2
	if c1p * c2p != 0.0:
		if absf(h1 - h2) > 180.0:
			hm = (h1 + h2 + 360.0) * 0.5 if h1 + h2 < 360.0 else (h1 + h2 - 360.0) * 0.5
		else:
			hm = (h1 + h2) * 0.5
	var T := 1.0 - 0.17 * cos(deg_to_rad(hm - 30.0)) + 0.24 * cos(deg_to_rad(2.0 * hm)) + 0.32 * cos(deg_to_rad(3.0 * hm + 6.0)) - 0.2 * cos(deg_to_rad(4.0 * hm - 63.0))
	var dTh := 30.0 * exp(-pow((hm - 275.0) / 25.0, 2))
	var Rc := 2.0 * sqrt(pow(Cpm, 7) / (pow(Cpm, 7) + pow(25.0, 7)))
	var Sl := 1.0 + 0.015 * pow(Lm - 50.0, 2) / sqrt(20.0 + pow(Lm - 50.0, 2))
	var Sc := 1.0 + 0.045 * Cpm
	var Sh := 1.0 + 0.015 * Cpm * T
	var Rt := -sin(deg_to_rad(2.0 * dTh)) * Rc
	return sqrt(pow(dL / Sl, 2) + pow(dC / Sc, 2) + pow(dH / Sh, 2) + Rt * (dC / Sc) * (dH / Sh))


func test_ward_colour() -> void:
	near(de2000(Color(1, 1, 1), Color(1, 1, 1)), 0.0, 1e-6, "dE of a colour with itself")
	var wc: Array = Tuning.arr("ward.color_rgb")      # AcademyWard.ward_color()
	var w := Color(float(wc[0]), float(wc[1]), float(wc[2]))
	var lab := _lab(w)
	at_most(sqrt(lab.y * lab.y + lab.z * lab.z), 25.0, "the ward's chroma C*")
	var schools: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json"))
	var n := 0
	var worst := 999.0
	var worst_s := ""
	var col := {}
	for e: Dictionary in schools.get("schools", []):
		col[String(e.get("id", ""))] = Color.html(String(e.get("color", "#ffffff")))   # as Wizard.school_color
	for sname in _launch(schools):
		var c: Color = col.get(sname, Color.WHITE)
		var d := de2000(w, c)
		n += 1
		if d < worst:
			worst = d
			worst_s = sname
	at_least(n, 1, "launch schools compared")
	at_least(worst, Tuning.f("ward.min_school_dE"), "the ward's colour against %s" % worst_s)
	report("academy ward colour: nearest launch school %s at dE2000 %.1f" % [worst_s, worst])
	# What lies deep in its veil keeps to the same rules (the impact core's ivory is the core: it may reach white).
	var dc: Array = Tuning.arr("ward.deep_rgb")
	var dw := Color(float(dc[0]), float(dc[1]), float(dc[2]))
	var dl := _lab(dw)
	at_most(sqrt(dl.y * dl.y + dl.z * dl.z), 25.0, "the ward's deep colour C*")
	var dworst := 999.0
	for sname in _launch(schools):
		dworst = minf(dworst, de2000(dw, col.get(sname, Color.WHITE)))
	at_least(dworst, Tuning.f("ward.min_school_dE"), "the ward's deep colour against the launch schools")
	at_least(Tuning.i("ward.style"), 0, "the ward's look")
	at_most(Tuning.i("ward.style"), 2, "the ward's look")


## The launch schools: every school but the academy's eleven (data/schools.json "family").
func _launch(schools: Dictionary) -> Array:
	var out := []
	for e: Dictionary in schools.get("schools", []):
		if String(e.get("family", "")) != "academy":
			out.append(String(e.id))
	out.sort()
	return out

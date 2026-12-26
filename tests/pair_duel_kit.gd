extends "res://tests/pair_kit.gd"
## A real offline duel, without the School Lab, whose books hold the unique pairs.
const BOOK := {"thaw_runoff": ["triangle", "M"],
	"thaw_splash": ["M", "triangle"],
	"glass_cut": ["triangle", "barb"],
	"shear": ["spiral", "barb"],
	"flint": ["square", "barb"],
	"jetcut": ["wave", "barb"],
	"cinder": ["M", "barb"],
	"hook": ["barb", "C"],
	"rivet": ["triangle", "C"],
	"whiplash": ["spiral", "C"],
	"ricochet_volley": ["square", "C"],
	"undertow": ["wave", "C"],
	"fire_grasp": ["M", "C"],
	"frostbite": ["barb", "triangle"],
	"scythe": ["barb", "spiral"],
	"cleaver": ["barb", "square"],
	"searing": ["barb", "M"], "wildfire": ["Y", "M"], "firewild": ["M", "Y"], "lifeline": ["heart", "C"], "bonesetter": ["C", "heart"],
	"prism": ["plus", "triangle"], "snowblind": ["triangle", "plus"], "brand": ["horseshoe", "M"], "splinter": ["three_arcs", "triangle"],
	"steam_cloud": ["M", "wave"], "steam_vents": ["wave", "M"], "magma_pool": ["M", "square"], "magma_rock": ["square", "M"],
	"mud_pool": ["wave", "square"], "mud_cast": ["square", "wave"],
	"black_ice": ["wave", "triangle"], "wet_line": ["barb", "wave"], "ice_star": ["triangle", "wave"], "hailstone": ["triangle", "square"], "permafrost": ["square", "triangle"],
	"snow_drive": ["spiral", "triangle"], "snow_whirl": ["triangle", "spiral"],
	"firestorm": ["spiral", "M"], "blastfire": ["M", "spiral"], "spindrift": ["spiral", "wave"], "bubble": ["wave", "spiral"],
	"sandblast": ["spiral", "square"], "shrapnel": ["square", "spiral"],
	"talons": ["C", "barb"], "torch": ["C", "M"], "lift_water": ["C", "wave"], "quarry": ["C", "square"], "throughshot": ["C", "spiral"], "cold_twist": ["C", "triangle"]}
const EXTRA := ["Y", "heart", "C", "plus", "horseshoe", "three_arcs"]


static func wide() -> Array:
	var out := GlyphBank.mvp_symbols()
	for sym: String in EXTRA:
		if sym not in out:
			out.append(sym)
	return out


func duel(o := {}) -> DuelMatch:
	var opts := {"school_lab": false, "party": false, "foe": "still", "book": wide()}
	opts.merge(o, true)
	return await lab_match([], opts)


func _voxels(f: Fighter) -> int:
	var n := 0
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed:
			n += p.alive_count
	return n

extends "res://tests/pair_kit.gd"
## A real offline duel, without the School Lab, whose books hold the unique pairs.
const BOOK := {"spall": ["plus", "square"],
	"sunstone": ["square", "plus"],
	"scrapwind": ["spiral", "horseshoe"],
	"heat_mirage": ["plus", "wave"],
	"rainbow": ["wave", "plus"],
	"flare": ["M", "plus"],
	"dead_cut": ["barb", "star"],
	"bone_carrier": ["star", "barb"],
	"wall_wrestler": ["star", "C"],
	"slingbone": ["C", "star"],
	"caltrops": ["star", "triangle"],
	"frozen_dead": ["triangle", "star"],
	"bellows": ["star", "spiral"],
	"backstop": ["spiral", "star"],
	"keelbone": ["star", "wave"],
	"undertide": ["wave", "star"],
	"emberhold": ["star", "M"],
	"pyre": ["M", "star"],
	"dark_slit": ["barb", "crescent"],
	"blind_hem": ["crescent", "barb"],
	"shadow_stake": ["C", "crescent"],
	"hood_down": ["crescent", "C"],
	"snuffer": ["crescent", "spiral"],
	"rolling_smoke": ["spiral", "crescent"],
	"murk": ["triangle", "crescent"],
	"dusk_stone": ["crescent", "square"],
	"soot_wand": ["square", "crescent"],
	"ink": ["wave", "crescent"],
	"lightless": ["crescent", "M"],
	"smolder": ["M", "crescent"],
	"sight_edge": ["eye", "barb"],
	"phantom_pain": ["barb", "eye"],
	"gaze_lock": ["eye", "C"],
	"coin_turn": ["C", "eye"],
	"stiff_neck": ["eye", "triangle"],
	"mirror_rink": ["triangle", "eye"],
	"winded": ["eye", "spiral"],
	"vertigo": ["spiral", "eye"],
	"concussion": ["eye", "square"],
	"starfall": ["square", "eye"],
	"tear_blur": ["eye", "wave"],
	"looking_glass": ["wave", "eye"],
	"hat_wick": ["eye", "M"],
	"panic": ["M", "eye"],
	"disc_saw": ["horseshoe", "barb"],
	"iron_edge": ["barb", "horseshoe"],
	"hammer_throw": ["horseshoe", "C"],
	"iron_leash": ["C", "horseshoe"],
	"shackle": ["horseshoe", "triangle"],
	"cold_short": ["triangle", "horseshoe"],
	"weld": ["M", "horseshoe"],
	"ore": ["horseshoe", "square"],
	"dent": ["square", "horseshoe"],
	"drip_trail": ["horseshoe", "wave"],
	"iron_slip": ["wave", "horseshoe"],
	"spinning_top": ["barb", "omega"],
	"pendulum": ["omega", "barb"],
	"catcher": ["omega", "C"],
	"ceiling_press": ["C", "omega"],
	"ice_step": ["omega", "triangle"],
	"frost_weld": ["triangle", "omega"],
	"clean_air": ["omega", "spiral"],
	"tumble": ["spiral", "omega"],
	"deadweight": ["omega", "square"],
	"raft": ["square", "omega"],
	"water_globe": ["omega", "wave"],
	"floating_screen": ["wave", "omega"],
	"lantern": ["omega", "M"],
	"sky_lantern": ["M", "omega"],
	"fernmark": ["Z", "barb"],
	"arc_gap": ["barb", "Z"],
	"sling": ["Z", "C"],
	"sting": ["C", "Z"],
	"shiver": ["Z", "triangle"],
	"insulator": ["triangle", "Z"],
	"scatter": ["Z", "spiral"],
	"tempest": ["spiral", "Z"],
	"charged": ["wave", "Z"],
	"fulgurite": ["Z", "square"],
	"ground_stake": ["square", "Z"],
	"shock_fire": ["Z", "M"],
	"fire_shock": ["M", "Z"],
	"reprise": ["three_loops", "hourglass"],
	"keystone": ["T", "square"],
	"firewood": ["T", "M"],
	"shell_game": ["question", "two_bars"],
	"snatch": ["two_bars", "C"],
	"freefall": ["X", "two_bars"],
	"open_grave": ["star", "two_bars"],
	"ossuary": ["star", "square"],
	"blind_spot": ["eye", "crescent"],
	"sunmote": ["plus", "omega"],
	"clot": ["drop", "square"],
	"drizzle": ["crescent", "wave"],
	"redwater": ["drop", "wave"],
	"leech": ["heart", "drop"],
	"icicle": ["less_than", "triangle"],
	"nightglass": ["crescent", "triangle"],
	"burning_glass": ["plus", "M"],
	"hoarfrost": ["Y", "triangle"],
	"grove": ["Y", "wave"],
	"pulse": ["Z", "wave"],
	"thaw_runoff": ["triangle", "M"],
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
	# Keep the familiar ordering, then include every new pair's glyphs.
	for symbols: Array in BOOK.values():
		for glyph: String in symbols:
			if glyph not in out:
				out.append(glyph)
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

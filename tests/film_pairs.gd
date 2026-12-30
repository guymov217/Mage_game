extends "res://tests/pair_kit.gd"
## Films of the unique pairs (main.gd -- --probe film_pairs; PAIR=wildfire). Not in the gate. The offline School Lab, the
## player's own camera, every spell drawn, paid and fired, and a foe who keeps walking.
## THE STANDARD TAKE: PAIR=water+fire (any row of data/pairs.json) needs no entry here. Every pair is filmed alike, in an ordinary duel:
## same yard, same distance, a Bolt at a walking man, then its Wall, at which he fires a stone. The game's own caption is hidden, and
## the frames of each take are printed for tools/pair_reel.py, which cuts and joins them, with names or without.
## PAIR_SCENE=remains: one clean shot per order, as in the summon tests.
## Only the loose bone is staged. The live cast must spend it and reach the rival.
const REMAINS := {
	"fire+necromancy": {"gap": 5.3, "form": "raise", "time": 3.65, "payoff": "scattered"},
	"necromancy+fire": {"gap": 6.1, "form": "raise", "time": 3.85, "payoff": "hug"},
	"water+necromancy": {"gap": 4.7, "form": "bolt", "time": 2.9, "payoff": "gasp"},
	"necromancy+water": {"gap": 7.2, "form": "raise", "time": 3.85, "payoff": "dunk"},
	"air+necromancy": {"gap": 6.0, "form": "bolt", "time": 2.65, "payoff": "caught"},
	"necromancy+air": {"gap": 8.0, "form": "raise", "time": 3.25, "payoff": "kickback"},
}
## PAIR_SCENE=remains PAIR_DETAIL=shards follows the material after contact.
const SHARD_TAKES := {
	"sound+ice": {"gap":3.0, "form":"burst", "time":2.85, "payoff":"splintered", "loose":false},
}
## Additional explicit remains selections. An empty PAIR still runs the original six.
const REMAINS_V := {
	"ice+necromancy": {"gap": 5.4, "form": "bolt", "time": 2.85, "payoff": "pin", "loose": false},
	"necromancy+ice": {"gap": 5.8, "form": "raise", "time": 3.35, "payoff": "swing"},
	"telekinesis+necromancy": {"gap": 6.5, "form": "bolt", "time": 3.0, "payoff": "pin"},
	"necromancy+telekinesis": {"gap": 5.2, "form": "bolt", "time": 2.65, "payoff": "crash", "loose": false},
	"necromancy+blades": {"gap": 7.0, "form": "raise", "time": 5.1, "payoff": "crawler"},
	"blades+necromancy": {"gap": 4.0, "form": "rune", "time": 3.45, "payoff": "numb", "loose": false},
}
const LANE_Z := 0.0                 # open floor beside whatever stands in the middle of an arena
var GAP := (5.4 if "+" in OS.get_environment("PAIR") else 7.6) if OS.get_environment("GAP") == "" else float(OS.get_environment("GAP"))     # near enough to see a face
var _side := 1.0
var _stands := false               # he waits for it: the lens is beside him, and a quick shot must not pass him by
var _drawing := false              # the rival stands and draws
var _wide := false                  # the shot takes in what stands before him
var close: Camera3D                 # the shot on the victim
const SHOTS := {
	"wildfire": {"arena": "library", "casts": [
		[["Y", "M"], "bolt", "foe", 3.0], [["M", "Y"], "bolt", "wood", 2.7], [["Y", "M"], "wall", "ahead", 0.3], [["wave"], "bolt", "hedge", 5.0]]},
	"rootline": {"arena": "greenhouse", "casts": [
		[["Y"], "tether", "lead", 2.6],
		[["Y"], "tether", "lead", 2.0, "close"], [["Y"], "tether", "lead", 0.8],
		[["M", "Y"], "bolt", "cord", 2.8]]},
	"lifeline": {"arena": "greenhouse", "ally": true, "wood": [Vector3(3.0, 0.0, -3.4)], "casts": [
		[["heart", "C"], "bolt", "now", 3.0, "threat"],
		[["heart", "C"], "imbue", "post", 2.4, "still"],
		[["heart", "C"], "bolt", "now", 3.0, "threat", "close"]]},
	"bonesetter": {"arena": "bell_market", "hurt": true, "casts": [
		[["C", "heart"], "imbue", "ahead", 2.8, "self", "injury"],
		[["C", "heart"], "bolt", "arm", 2.4, "close"],
		[["C", "heart"], "bolt", "arm", 2.6]]},
	"prism": {"arena": "bell_market", "casts": [
		[["plus", "triangle"], "bolt", "now", 2.0],
		[["plus", "triangle"], "bolt", "now", 2.2, "close"],
		[["plus", "triangle"], "wall", "ahead", 1.6],
		[["plus", "triangle"], "bolt", "gem", 1.8],
		[["plus", "triangle"], "raise", "ahead", 3.0]]},
	"snowblind": {"arena": "bell_market", "casts": [
		[["triangle", "plus"], "wall", "ahead", 1.0],
		[["triangle", "plus"], "bolt", "head", 2.6, "close", "wide"],
		[["triangle", "plus"], "bolt", "head", 2.8]]},
	"on_you": {"arena": "bell_market", "both": true, "casts": [     # (what a person sees on his own screen when the rival's pair hits him)
		[["Y", "M"], "rival", "", 2.6], [["M", "Y"], "rival", "", 2.6], [["heart", "C"], "rival", "", 2.6], [["C", "heart"], "rival", "", 2.6],
		[["plus", "triangle"], "rival", "", 2.6], [["triangle", "plus"], "rival", "", 2.6], [["horseshoe", "M"], "rival", "", 2.6],
		[["three_arcs", "triangle"], "rival", "", 2.6]]},
	"brand": {"arena": "bell_market", "casts": [
		[["horseshoe", "M"], "bolt", "lead", 3.0, "close"],     # (first: the slug may set the flower bed alight, and the camera stands beside it)
		[["horseshoe", "M"], "bolt", "lead", 2.8],
		[["horseshoe", "M"], "wall", "ahead", 2.2],
		[["horseshoe", "M"], "raise", "near", 3.6]]},
	"splinter": {"arena": "bell_market", "casts": [
		[["three_arcs", "triangle"], "bolt", "now", 2.4],
		[["three_arcs", "triangle"], "bolt", "now", 2.2, "close"],
		[["three_arcs", "triangle"], "wall", "ahead", 1.2],
		[["three_arcs", "triangle"], "bolt", "now", 2.0],
		[["three_arcs", "triangle"], "raise", "near", 3.6]]},
	"steam_cloud": {"arena": "bell_market", "casts": [
		[["M", "wave"], "bolt", "lead", 3.2],
		[["M", "wave"], "bolt", "lead", 2.6, "close"],
		[["M", "wave"], "wall", "ahead", 2.8],
		[["M", "wave"], "beam", "lead", 2.8]]},
	"steam_vents": {"arena": "bell_market", "casts": [
		[["wave", "M"], "bolt", "lead", 3.0],
		[["wave", "M"], "bolt", "lead", 2.6, "close"],
		[["wave", "M"], "wall", "ahead", 3.0, "shot"],
		[["wave", "M"], "raise", "near", 3.4]]},
	"magma_pool": {"arena": "bell_market", "casts": [
		[["M", "square"], "bolt", "lead", 3.4],
		[["M", "square"], "bolt", "lead", 2.8, "close"],
		[["M", "square"], "wall", "ahead", 3.0, "shot"],
		[["M", "square"], "raise", "near", 4.4]]},
	"magma_rock": {"arena": "bell_market", "casts": [
		[["square", "M"], "bolt", "lead", 3.4],
		[["square", "M"], "bolt", "lead", 2.8, "close"],
		[["square", "M"], "wall", "ahead", 3.2, "shot"],
		[["square", "M"], "raise", "near", 3.8]]},
	"mud_pool": {"arena": "bell_market", "casts": [
		[["wave", "square"], "bolt", "lead", 3.4],
		[["wave", "square"], "bolt", "lead", 2.8, "close"],
		[["wave", "square"], "wall", "ahead", 3.0, "shot"],
		[["wave", "square"], "raise", "near", 2.8]]},
	"mud_cast": {"arena": "bell_market", "casts": [
		[["square", "wave"], "bolt", "lead", 3.2],
		[["square", "wave"], "bolt", "lead", 2.8, "close"],
		[["square", "wave"], "wall", "ahead", 3.0, "shot"],
		[["square", "wave"], "raise", "near", 4.2]]},
	"wildfire_forms": {"arena": "library", "casts": [
		[["Y", "M"], "rune", "near", 2.6], [["Y", "M"], "burst", "foe", 2.4], [["Y", "M"], "nova", "ahead", 2.4], [["Y", "M"], "beam", "foe", 2.8],
		[["M", "Y"], "nova", "ahead", 2.2], [["M", "Y"], "wall", "ahead", 2.8], [["M", "Y"], "raise", "near", 3.0], [["Y", "M"], "raise", "near", 3.6]]},
}
const Wide := preload("res://tests/pair_duel_kit.gd")
# Optional close examples for the wound-dependent spells. Unlabelled
# comparisons continue to use an untouched yard with no preceding cut.
const MATERIAL_SHOTS := ["animation+fire", "animation+earth"]
const WOUND_SHOTS := {
	"telekinesis+blood": "drawn_from", "blood+telekinesis": "wrung",
	"blades+blood": "ragged", "blood+blades": "crimson",
	"water+blood": "scent", "earth+blood": "swelling", "fire+blood": "boiled",
}
# Pressure close-ups run on a fresh field. Only a hit credited to the
# filmed cast and the correct body may certify the shot.
const PRESSURE := {
	"fire+arcane": "sealed", "arcane+fire": "branded", "water+arcane": "front",
	"arcane+water": "swept", "ice+arcane": "pinned", "arcane+ice": "sealed",
}
# Each cover shot owns a fresh room, a stroke and one paid release.
# cover_gap is an optional standalone control. Never append it to the reel.
const COVER := ["earth+arcane","arcane+earth","air+arcane","arcane+air","telekinesis+arcane","arcane+telekinesis"]
var _cover_profile := false
const KILN := ["fire+alchemy","alchemy+fire","water+alchemy","alchemy+water","earth+alchemy","alchemy+earth"]
const QUILL := ["air+alchemy","alchemy+air","ice+alchemy","alchemy+ice","telekinesis+alchemy","alchemy+telekinesis"]
const TEMPER := ["blades+alchemy","alchemy+blades","fire+size","size+fire","water+size","size+water"]
const AV_FILM := ["size+alchemy", "nature+size", "size+nature", "animation+size", "size+animation", "levitation+shadow"]
const AW_FILM := ["shadow+levitation", "shadow+psychic", "shadow+lightning", "lightning+shadow", "metal+shadow", "shadow+metal"]
const AX_FILM := ["shadow+necromancy", "necromancy+shadow", "shadow+life", "life+shadow", "shadow+blood", "blood+shadow"]
const AY_FILM := ["shadow+arcane", "arcane+shadow", "shadow+time", "time+shadow", "gravity+shadow", "shadow+gravity"]
const XY_FILM := AX_FILM + AY_FILM
const BB_FILM := ["shadow+nature", "nature+shadow", "shadow+animation", "animation+shadow", "shadow+beasts", "beasts+shadow"]
const BC_FILM := ["lightning+necromancy", "necromancy+lightning", "levitation+necromancy", "necromancy+levitation", "metal+necromancy", "necromancy+metal"]
const BD_FILM := ["necromancy+psychic", "psychic+necromancy", "necromancy+life", "life+necromancy", "necromancy+blood", "blood+necromancy"]
const BE_FILM := ["necromancy+arcane", "arcane+necromancy", "necromancy+time", "time+necromancy", "necromancy+gravity", "gravity+necromancy"]
const BF_FILM := ["necromancy+alchemy", "alchemy+necromancy", "necromancy+illusion", "illusion+necromancy", "necromancy+sound", "sound+necromancy"]
const BG_FILM := ["necromancy+nature", "nature+necromancy", "necromancy+light", "light+necromancy", "necromancy+animation", "animation+necromancy"]
const BH_FILM := ["necromancy+beasts", "beasts+necromancy", "necromancy+chaos", "chaos+necromancy", "water+beasts", "beasts+water"]
const BI_FILM := ["space+necromancy", "telekinesis+space", "size+beasts", "beasts+size", "air+beasts", "beasts+air"]
const BH_DRAW := ["necromancy+chaos","chaos+necromancy"]
const BJ_FILM := ["earth+beasts", "beasts+earth", "ice+beasts", "beasts+ice", "telekinesis+beasts", "beasts+telekinesis"]
const BK_FILM := ["blades+beasts", "beasts+blades", "lightning+beasts", "beasts+lightning", "metal+beasts", "beasts+metal"]
const JK_FILM := BJ_FILM + BK_FILM
const BL_FILM := ["arcane+beasts", "beasts+arcane", "time+beasts", "beasts+time", "gravity+beasts", "beasts+gravity"]
const BM_FILM := ["levitation+beasts", "beasts+levitation", "psychic+beasts", "beasts+psychic", "alchemy+beasts", "beasts+alchemy"]
const LM_FILM := BL_FILM + BM_FILM
const BN_FILM := ["life+beasts", "beasts+life", "blood+beasts", "beasts+blood", "sound+beasts", "beasts+sound"]
const BO_FILM := ["illusion+beasts", "beasts+illusion", "nature+beasts", "beasts+nature", "light+beasts", "beasts+light"]
const NO_FILM := BN_FILM + BO_FILM
const BP_FILM := ["animation+beasts", "beasts+animation", "chaos+beasts", "beasts+chaos", "time+chaos", "space+gravity"]
const BQ_FILM := ["fire+illusion", "illusion+fire", "water+illusion", "illusion+water", "ice+illusion", "illusion+ice"]
const PQ_FILM := BP_FILM + BQ_FILM
const BP_DRAW := ["chaos+beasts","beasts+chaos","time+chaos"]
const BR_FILM := ["earth+illusion", "illusion+earth", "air+illusion", "illusion+air", "blades+illusion", "illusion+blades"]
const BS_FILM := ["telekinesis+illusion", "illusion+telekinesis", "lightning+illusion", "illusion+lightning", "metal+illusion", "illusion+metal"]
const RS_FILM := BR_FILM + BS_FILM
const BT_FILM := ["fire+sound", "sound+fire", "water+sound", "sound+water", "earth+sound", "sound+earth"]
const BU_FILM := ["air+sound", "sound+air", "telekinesis+sound", "sound+telekinesis", "blades+sound", "sound+blades"]
const TU_FILM := BT_FILM + BU_FILM
const BV_FILM := ["fire+chaos", "chaos+fire", "ice+chaos", "chaos+ice", "water+chaos", "chaos+water"]
const BW_FILM := ["earth+chaos", "chaos+earth", "telekinesis+chaos", "chaos+telekinesis", "air+chaos", "chaos+air"]
const DEALS_FILM := BV_FILM + BW_FILM
const BX_FILM := ["earth+nature", "nature+earth", "telekinesis+nature", "nature+telekinesis", "air+nature", "nature+air"]
const BY_FILM := ["blades+chaos", "chaos+blades", "blades+nature", "nature+blades", "ice+animation", "animation+ice"]
const GROW_FILM := BX_FILM + BY_FILM
const BZ_FILM := ["blades+animation", "animation+blades", "telekinesis+animation", "animation+telekinesis", "water+animation", "animation+water"]
const CA_FILM := ["water+nature", "ice+nature", "fire+animation", "earth+animation", "ice+sound", "levitation+light"]
const CARGO_FILM := BZ_FILM + CA_FILM
const CB_FILM := ["blood+life", "space+illusion", "arcane+illusion", "illusion+arcane", "gravity+illusion", "illusion+gravity"]
const CC_FILM := ["levitation+illusion", "illusion+levitation", "time+illusion", "illusion+time", "life+illusion", "illusion+life"]
const MASKED_FILM := CB_FILM + CC_FILM
const CD_FILM := ["blood+illusion", "illusion+blood", "psychic+illusion", "illusion+psychic", "light+illusion", "illusion+light"]
const CE_FILM := ["sound+illusion", "illusion+sound", "nature+illusion", "illusion+nature", "alchemy+illusion", "illusion+alchemy"]
const VEILED_FILM := CD_FILM + CE_FILM
const CF_FILM := ["chaos+illusion", "illusion+chaos", "animation+illusion", "illusion+animation", "air+animation", "animation+air"]
const CG_FILM := ["lightning+metal", "metal+lightning", "nature+lightning", "lightning+nature", "sound+lightning", "lightning+sound"]
const CF_ROLL := ["chaos+illusion","illusion+chaos"]
const TROUPE_FILM := CF_FILM + CG_FILM
const CH_FILM := ["metal+nature", "nature+metal", "metal+sound", "sound+metal", "nature+sound", "sound+nature"]
const CI_FILM := ["space+time", "time+space", "gravity+time", "time+gravity", "life+time", "time+life"]
const AMBER_FILM := CH_FILM + CI_FILM
const CJ_FILM := ["levitation+time", "time+levitation", "blood+time", "time+blood", "psychic+time", "time+psychic"]
const CK_FILM := ["arcane+time", "time+arcane", "light+time", "time+light", "lightning+time", "time+lightning"]
const HOURS_FILM := CJ_FILM + CK_FILM
const CL_FILM := ["time+nature", "nature+time", "time+metal", "metal+time", "alchemy+time", "time+alchemy"]
const CM_FILM := ["time+animation", "animation+time", "time+sound", "sound+time", "light+space", "space+light"]
const CLCM_FILM := CL_FILM + CM_FILM
const CN_FILM := ["levitation+space", "space+levitation", "psychic+space", "space+psychic", "blood+space", "space+blood"]
const CO_FILM := ["alchemy+space", "space+alchemy", "animation+space", "space+animation", "arcane+space", "space+arcane"]
const CNCO_FILM := CN_FILM + CO_FILM
const CP_FILM := ["lightning+space", "space+lightning", "metal+space", "space+metal", "nature+space", "space+nature"]
const CQ_FILM := ["life+space", "space+life", "sound+space", "space+sound", "chaos+space", "space+chaos"]
const CPCQ_FILM := CP_FILM + CQ_FILM
const CR_FILM := ["beasts+space", "space+beasts", "arcane+levitation", "levitation+arcane", "life+levitation", "levitation+life"]
const CS_FILM := ["levitation+lightning", "lightning+levitation", "levitation+metal", "metal+levitation", "nature+levitation", "levitation+nature"]
const CRCS_FILM := CR_FILM + CS_FILM
const CT_FILM := ["lightning+psychic", "psychic+lightning", "metal+psychic", "psychic+metal", "nature+psychic", "psychic+nature"]
const CU_FILM := ["psychic+sound", "sound+psychic", "levitation+psychic", "psychic+levitation", "levitation+sound", "sound+levitation"]
const CTCU_FILM := CT_FILM + CU_FILM
const CV_FILM := ["arcane+lightning", "lightning+arcane", "arcane+metal", "metal+arcane", "arcane+sound", "sound+arcane"]
const CW_FILM := ["arcane+light", "light+arcane", "arcane+psychic", "psychic+arcane", "arcane+nature", "nature+arcane"]
const CVCW_FILM := CV_FILM + CW_FILM
const CX_FILM := ["life+lightning", "lightning+life", "life+metal", "metal+life", "life+nature", "nature+life"]
const CY_FILM := ["life+light", "light+life", "life+psychic", "psychic+life", "life+sound", "sound+life"]
const CXCY_FILM := CX_FILM + CY_FILM
const CZ_FILM := ["blood+lightning", "lightning+blood", "blood+metal", "metal+blood", "blood+nature", "nature+blood"]
const DA_FILM := ["blood+light", "light+blood", "blood+psychic", "psychic+blood", "blood+sound", "sound+blood"]
const CZDA_FILM := CZ_FILM + DA_FILM
const DB_FILM := ["light+lightning", "lightning+light", "light+metal", "metal+light", "light+nature", "nature+light"]
const DC_FILM := ["light+psychic", "psychic+light", "light+sound", "sound+light", "blood+levitation", "levitation+blood"]
const DBDC_FILM := DB_FILM + DC_FILM
const DD_FILM := ["arcane+blood", "blood+arcane", "arcane+life", "life+arcane", "arcane+gravity", "gravity+arcane"]
const DE_FILM := ["arcane+alchemy", "alchemy+arcane", "arcane+animation", "animation+arcane", "arcane+chaos", "chaos+arcane"]
const DDDE_FILM := DD_FILM + DE_FILM
const DF_FILM := ["blood+gravity", "gravity+blood", "blood+alchemy", "alchemy+blood", "blood+animation", "animation+blood"]
const DG_FILM := ["blood+chaos", "chaos+blood", "life+gravity", "gravity+life", "life+alchemy", "alchemy+life"]
const DFDG_FILM := DF_FILM + DG_FILM
const DH_FILM := ["life+animation", "animation+life", "life+chaos", "chaos+life", "gravity+alchemy", "alchemy+gravity"]
const DI_FILM := ["gravity+animation", "animation+gravity", "gravity+chaos", "chaos+gravity", "alchemy+animation", "animation+alchemy"]
const DHDI_FILM := DH_FILM + DI_FILM
const DJ_FILM := ["alchemy+chaos", "chaos+alchemy", "animation+chaos", "chaos+animation", "levitation+gravity", "gravity+levitation"]
const DK_FILM := ["levitation+alchemy", "alchemy+levitation", "levitation+animation", "animation+levitation", "levitation+chaos", "chaos+levitation"]
const DJDK_FILM := DJ_FILM + DK_FILM
const DL_FILM := ["lightning+gravity", "gravity+lightning", "lightning+alchemy", "alchemy+lightning", "lightning+animation", "animation+lightning"]
const DM_FILM := ["lightning+chaos", "chaos+lightning", "metal+gravity", "gravity+metal", "metal+alchemy", "alchemy+metal"]
const DLDM_FILM := DL_FILM + DM_FILM
const DN_FILM := ["metal+animation", "animation+metal", "metal+chaos", "chaos+metal", "light+gravity", "gravity+light"]
const DO_FILM := ["light+alchemy", "alchemy+light", "light+animation", "animation+light", "light+chaos", "chaos+light"]
const DNDO_FILM := DN_FILM + DO_FILM
const DP_FILM := ["nature+gravity", "gravity+nature", "nature+alchemy", "alchemy+nature", "nature+animation", "animation+nature"]
const DQ_FILM := ["nature+chaos", "chaos+nature", "psychic+gravity", "gravity+psychic", "psychic+alchemy", "alchemy+psychic"]
const DPDQ_FILM := DP_FILM + DQ_FILM
const DR_FILM := ["psychic+animation", "animation+psychic", "psychic+chaos", "chaos+psychic", "sound+gravity", "gravity+sound"]
const DS_FILM := ["sound+alchemy", "alchemy+sound", "sound+animation", "animation+sound", "sound+chaos", "chaos+sound"]
const DT_FILM := ["beasts+fire", "fire+beasts", "fire+nature"]
const DRALL_FILM := DR_FILM + DS_FILM + DT_FILM
const FW_EFFECTS := {
	"psychic+animation": "evil_eye",
	"animation+psychic": "unwatched",
	"psychic+chaos": "mind_lot",
	"chaos+psychic": "view_lot",
	"sound+gravity": "double_beat",
	"gravity+sound": "fault_bell",
	"sound+alchemy": "chime_lane",
	"alchemy+sound": "bell_shirt",
	"sound+animation": "dance",
	"animation+sound": "prop_blast",
	"sound+chaos": "tone_lot",
	"chaos+sound": "last_crash",
	"beasts+fire": "ash_newt",
	"fire+beasts": "hearth_hound",
	"fire+nature": "firewild"
}
const BOTH_FILM := BB_FILM + BC_FILM + BD_FILM + BE_FILM + BF_FILM + BG_FILM + BH_FILM + BI_FILM + JK_FILM + LM_FILM + NO_FILM + PQ_FILM + RS_FILM + TU_FILM + DEALS_FILM + GROW_FILM + CARGO_FILM + MASKED_FILM + VEILED_FILM + TROUPE_FILM + AMBER_FILM + HOURS_FILM + CLCM_FILM + CNCO_FILM + CPCQ_FILM + CRCS_FILM + CTCU_FILM + CVCW_FILM + CXCY_FILM + CZDA_FILM + DBDC_FILM + DDDE_FILM + DFDG_FILM + DHDI_FILM + DJDK_FILM + DLDM_FILM + DNDO_FILM + DPDQ_FILM + DRALL_FILM
const BB_FRONTS := ["animation+psychic","sound+gravity","sound+alchemy","sound+animation","sound+chaos","chaos+sound","beasts+fire","fire+nature","nature+gravity","nature+alchemy","nature+animation","nature+chaos","chaos+nature","light+gravity","light+alchemy","light+animation","light+chaos","lightning+gravity","lightning+alchemy","lightning+animation","lightning+chaos","levitation+gravity","levitation+alchemy","levitation+animation","levitation+chaos","animation+gravity","chaos+arcane","light+lightning","lightning+light","light+metal","light+nature","nature+light","light+psychic","light+sound","sound+light","levitation+blood","lightning+blood","nature+blood","sound+blood","light+blood","lightning+life","nature+life","sound+life","light+life","lightning+arcane","nature+arcane","sound+arcane","light+arcane","lightning+psychic","nature+psychic","sound+psychic","levitation+psychic","levitation+sound","sound+levitation","beasts+space","levitation+arcane","levitation+life","levitation+lightning","lightning+levitation","levitation+metal","nature+levitation","levitation+nature","lightning+space","nature+space","sound+space","levitation+space","nature+time","sound+time","light+space","levitation+time","light+time","lightning+time","nature+metal","nature+sound","sound+metal","sound+nature","lightning+metal","lightning+nature","lightning+sound","sound+lightning","nature+lightning","air+animation","light+illusion","sound+illusion","nature+illusion","levitation+illusion","levitation+light","telekinesis+animation","animation+telekinesis","nature+blades","nature+earth","nature+telekinesis","air+nature","nature+air","air+chaos","chaos+air","chaos+ice","chaos+water","air+sound","sound+air","telekinesis+sound","sound+telekinesis","sound+blades","sound+fire","sound+water","sound+earth","lightning+illusion","illusion+lightning","air+illusion","illusion+air","beasts+animation","chaos+beasts","beasts+chaos","space+gravity","beasts+illusion","nature+beasts","beasts+nature","light+beasts","beasts+light","beasts+blood","sound+beasts","beasts+sound","beasts+life","levitation+beasts","beasts+arcane","beasts+time","beasts+gravity","beasts+levitation","beasts+psychic","beasts+alchemy","beasts+earth","beasts+ice","telekinesis+beasts","beasts+telekinesis","beasts+blades","lightning+beasts","beasts+lightning","beasts+metal","space+necromancy","telekinesis+space","size+beasts","beasts+size","air+beasts","beasts+air","beasts+necromancy","beasts+water","light+necromancy","nature+necromancy","sound+necromancy","nature+shadow","animation+shadow","beasts+shadow","lightning+necromancy","levitation+necromancy"]
const VW_BENCH := ["animation+size","size+animation","animation+necromancy"]
const VW_WISP := ["shadow+levitation","shadow+psychic","shadow+lightning"]
var _ct_turn_back := false
var _vw_turn := false
var _falcon_wide := false
var _fur_backstep := false
const AU_FILM := ["size+illusion", "chaos+size", "size+chaos", "light+size", "size+light", "alchemy+size"]
const AT_FILM := ["size+gravity", "sound+size", "size+sound", "space+size", "size+space", "illusion+size"]
const AS_FILM := ["earth+size", "size+earth", "size+arcane", "time+size", "size+time", "gravity+size"]
const AR_FILM := ["size+shadow","life+size","size+life","blood+size","size+blood","arcane+size"]
const AQ_FILM := ["size+levitation","metal+size","size+metal","psychic+size","size+psychic","shadow+size"]
const AP_FILM := ["necromancy+size","size+necromancy","size+blades","lightning+size","size+lightning","levitation+size"]
const CALIPER := ["air+size","size+air","ice+size","telekinesis+size","size+telekinesis","blades+size"]
const ECHO := ["blades+arcane","arcane+blades","fire+time","time+fire","water+time","time+water"]
const HOUR := ["earth+time","time+earth","air+time","time+air","ice+time","time+ice","telekinesis+time","time+telekinesis"]
const PORTALS := ["air+space","space+air","ice+space","space+ice","blades+space","space+blades"]
const GATES := ["fire+space","space+fire","water+space","space+water","earth+space","space+earth"]
const FALL := ["ice+gravity","gravity+ice","telekinesis+gravity","gravity+telekinesis","blades+gravity","gravity+blades"]
const WEATHER := ["water+gravity","gravity+water","earth+gravity","gravity+earth","air+gravity","gravity+air"]
const FORGE := ["blades+time","time+blades","earth+necromancy","metal+air","fire+gravity","gravity+fire"]
var _step_in_until := -1
var _fw_pace := 1.0
const TAKE_S := 2.6
const WIDE_S := 1.7
const REST := 300          ## steps between two takes, picture off
var casts_std: Array = []
var m: DuelMatch
var film_endings := OS.get_environment("FILM_ENDINGS") == "1"
var clock := 0
var pace := 1.0
var stills := OS.get_environment("STILLS")     # a folder: only these moments are drawn (seconds after the release), as PNG
var _due: Array = []
var _since := -1.0
var _frame := 0
var _shot := 0
var _pair_id := ""
var _failed := false


func _ready() -> void:
	t = self
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().scaling_3d_scale = float(OS.get_environment("SCALE3D")) if OS.get_environment("SCALE3D") != "" else 0.6
	get_viewport().disable_3d = true     # (the court is built and the bow made unseen: a film starts at the cast)
	_run.call_deferred()


func check(ok: bool, what: String) -> bool:
	_failed = _failed or not ok
	print("FILM ", "ok " if ok else "BAD ", what)
	return ok


## The opponent's pen in rival_casts uses frames(). Keep both seats
## on the same physics clock regardless of recording frame rate.
func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## The kit draws one sample row a rendered frame. A film renders 30 of them a second, so this one keeps the physics clock.
func draw(c: Courtyard, st: Stroke, h := R) -> void:
	var ci := c.caster
	ci.press(h)
	var end_t := maxf(st.released_at, st.times[st.size() - 1])
	var i := 1
	var fr := 0
	while fr / 120.0 < end_t or i < st.size():
		fr += 1
		while i < st.size() and st.times[i] <= fr / 120.0:
			ci.look(st.points[i] - st.points[i - 1])
			i += 1
		await get_tree().physics_frame
	if film_endings:
		print("FILM ending ", _frame, " ", RuneCrosshair.release_form(ci.hold_k), " ", ci.hold_k)
	ci.unpress(h)
	await get_tree().physics_frame


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(m) or m.phase != "fight" or m.court.wizards.size() < 2:
		return
	clock += 1
	var foe := m.wizard(1)
	if is_instance_valid(foe) and is_instance_valid(foe.f) and foe.f.alive:
		# He paces across the lane and looks at whoever casts at him.
		if _drawing or _stands:
			# Rush the attacker after the first hit along the
			# same lane. No target transform or velocity is substituted.
			if _vw_turn:
				# Actual opponent looks away and backs into the wall.
				var delta_vw := m.wizard(0).f.torso.global_position-foe.f.torso.global_position
				var yaw_vw := atan2(delta_vw.x,delta_vw.z)+PI
				m.inputs[1].cam.yaw = yaw_vw
				foe.face_yaw = yaw_vw
				m.inputs[1].move_axis = Vector2(0.0,-1.0) if clock<_step_in_until else Vector2.ZERO
				return
			m.inputs[1].move_axis = Vector2(0.0,-1.0 if _fur_backstep else 1.0) if clock<_step_in_until else Vector2.ZERO
			if _pair_id=="fire+nature" and clock<_step_in_until:
				m.inputs[1].move_axis = Vector2(0.0,_fw_pace)
			if _stands and not _cover_profile and not _drawing and not (pairs_of(m) != null and pairs_of(m).blinded(foe.f)):
				if _pair_id=="gravity+light" and OS.get_environment("PAIR_SCENE") in ["dn_standard","dn_ray"]:
					aim_at(m,foe.f.torso.global_position.slide(UP)+Vector3.LEFT*0.59,1)
					m.inputs[1].cam.pitch = -1.21
					return
				if _pair_id in FW_CHAIR and _fw_face.is_finite():
					aim_at(m,_fw_face,1)
					return
				if _pair_id=="gravity+psychic" and OS.get_environment("PAIR_SCENE") in ["dq_standard","dq_ray"]:
					aim_at(m,foe.f.torso.global_position+Vector3.LEFT*0.58+UP*3.42,1)
					m.inputs[1].cam.pitch = 1.21
					return
				if _pair_id=="psychic+nature" and not _ct_turn_back:
					aim_at(m,foe.f.head.global_position+Vector3.LEFT*3.55+Vector3.FORWARD*2.0,1)
				elif _pair_id=="nature+psychic":
					aim_at(m,m.wizard(0).f.head.global_position,1)
				elif _pair_id=="telekinesis+beasts" and (_falcon_wide or OS.get_environment("PAIR_SCENE")=="bj_ray"):
					# Guard the floor lane. The tip can still swat the arriving falcon.
					var line := (m.wizard(0).f.torso.global_position-foe.f.torso.global_position).slide(UP)
					aim_at(m,foe.f.torso.global_position.slide(UP)+line.normalized()*1.76,1)
				else:
					aim_at(m, m.wizard(0).f.torso.global_position, 1)
			return
		var z := foe.f.torso.global_position.z
		if absf(z - LANE_Z) > 1.5:
			pace = -signf(z - LANE_Z)
		if pairs_of(m) != null and pairs_of(m).blinded(foe.f):
			m.inputs[1].move_axis = Vector2(0.0, -0.4)     # he sees nobody, as a blinded bot does: he gropes ahead and no longer turns to him
			return
		m.inputs[1].move_axis = Vector2(-pace * 0.85, 0.0)
		aim_at(m, m.wizard(0).f.torso.global_position, 1)


func _process(dt: float) -> void:
	_frame += 1
	if _frame % 20 == 0:
		print("FILM f ", _frame, " ms ", Time.get_ticks_msec(), " drawn ", Engine.get_frames_drawn())
	if get_tree().paused:
		var desk := get_tree().root.find_child("SchoolPicker", true, false)
		if desk != null:
			desk.close()
	if _since < 0.0 or stills == "":
		return
	_since += dt
	if not _due.is_empty() and _since >= float(_due[0]):
		var at := float(_due.pop_front())
		get_viewport().disable_3d = false
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%02d_%03d.png" % [stills, _pair_id + OS.get_environment("CAST"), _shot, roundi(at * 100.0)])
		get_viewport().disable_3d = true


## PAIR may be a comma-separated reel. Keep one renderer and start a
## fresh match for each pair, so debris and damage stay in their own take.
func _run() -> void:
	var reel := OS.get_environment("PAIR").split(",", false)
	if OS.get_environment("PAIR_SCENE") == "remains":
		if reel.is_empty():
			reel = PackedStringArray(REMAINS.keys())
		var selected := {}
		for item in reel:
			var key := item.strip_edges()
			if not check((key in REMAINS or key in REMAINS_V or key in SHARD_TAKES) and not selected.has(key) and not film_endings
					and OS.get_environment("CAST") in ["", "0"], "single remains take " + key):
				get_tree().quit(2)
				return
			selected[key] = true
	var cover := OS.get_environment("PAIR_SCENE") in ["cover","cover_gap"]
	if cover:
		var selection := OS.get_environment("CAST")
		if not check(not film_endings and OS.get_environment("SECOND") in ["","wall"] and selection in ["","0","1","2"],"cover standard takes"):
			get_tree().quit(2)
			return
		if OS.get_environment("PAIR_SCENE")=="cover_gap" and not check(selection=="1" and reel.size()==1 and reel[0]=="earth+arcane","isolated gap control"):
			get_tree().quit(2)
			return
		if reel.is_empty():
			reel = PackedStringArray(COVER)
	var hour_set := PORTALS if OS.get_environment("PAIR_SCENE")=="portals" else GATES if OS.get_environment("PAIR_SCENE")=="gates" else FALL if OS.get_environment("PAIR_SCENE")=="fall" else WEATHER if OS.get_environment("PAIR_SCENE")=="weather" else FORGE if OS.get_environment("PAIR_SCENE")=="forge" else HOUR
	var hour_demo := OS.get_environment("PAIR_SCENE") in ["hour","forge","weather","fall","gates","portals"]
	if OS.get_environment("PAIR_SCENE")=="kiln":
		hour_set = KILN
		hour_demo = true
	if OS.get_environment("PAIR_SCENE") in ["quill","quill_standard","quill_ray"]:
		hour_set = QUILL
		hour_demo = true
	if OS.get_environment("PAIR_SCENE") in ["temper","temper_standard"]:
		hour_set = TEMPER
		hour_demo = true
	if OS.get_environment("PAIR_SCENE") in ["caliper","caliper_standard"]:
		hour_set = CALIPER
		hour_demo = true
	if OS.get_environment("PAIR_SCENE") in ["av_standard","av_ray"]:
		hour_set = AV_FILM
		hour_demo = true
	if OS.get_environment("PAIR_SCENE") in ["aw_standard","aw_ray"]:
		hour_set = AW_FILM
		hour_demo = true
	for group: String in ["dn","do"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = DN_FILM if group=="dn" else DO_FILM
			hour_demo = true

	for group: String in ["dr","ds","dt"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = DR_FILM if group=="dr" else (DS_FILM if group=="ds" else DT_FILM)
			hour_demo = true

	for group: String in ["dp","dq"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = DP_FILM if group=="dp" else DQ_FILM
			hour_demo = true

	for group: String in ["dl","dm"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = DL_FILM if group=="dl" else DM_FILM
			hour_demo = true

	for group: String in ["dj","dk"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = DJ_FILM if group=="dj" else DK_FILM
			hour_demo = true

	for group: String in ["dh","di"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = DH_FILM if group=="dh" else DI_FILM
			hour_demo = true

	for group: String in ["df","dg"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = DF_FILM if group=="df" else DG_FILM
			hour_demo = true

	for group: String in ["dd","de"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = DD_FILM if group=="dd" else DE_FILM
			hour_demo = true

	for group: String in ["db","dc"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = DB_FILM if group=="db" else DC_FILM
			hour_demo = true

	for group: String in ["cz","da"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = CZ_FILM if group=="cz" else DA_FILM
			hour_demo = true

	for group: String in ["cx","cy"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = CX_FILM if group=="cx" else CY_FILM
			hour_demo = true

	for group: String in ["cv","cw"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = CV_FILM if group=="cv" else CW_FILM
			hour_demo = true

	for group: String in ["ct","cu"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = CT_FILM if group=="ct" else CU_FILM
			hour_demo = true

	for group: String in ["cr","cs"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = CR_FILM if group=="cr" else CS_FILM
			hour_demo = true

	for group: String in ["cp","cq"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = CP_FILM if group=="cp" else CQ_FILM
			hour_demo = true

	for group: String in ["cn","co"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = CN_FILM if group=="cn" else CO_FILM
			hour_demo = true

	for group: String in ["cl","cm"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = CL_FILM if group=="cl" else CM_FILM
			hour_demo = true

	for group: String in ["cj","ck"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = CJ_FILM if group=="cj" else CK_FILM
			hour_demo = true

	for group: String in ["ch","ci"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = CH_FILM if group=="ch" else CI_FILM
			hour_demo = true

	for group: String in ["cf","cg"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = CF_FILM if group=="cf" else CG_FILM
			hour_demo = true

	for group: String in ["cd","ce"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = CD_FILM if group=="cd" else CE_FILM
			hour_demo = true

	for group: String in ["cb","cc"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = CB_FILM if group=="cb" else CC_FILM
			hour_demo = true

	for group: String in ["bz","ca"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = BZ_FILM if group=="bz" else CA_FILM
			hour_demo = true

	for group: String in ["bx","by"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = BX_FILM if group=="bx" else BY_FILM
			hour_demo = true

	for group: String in ["bv","bw"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = BV_FILM if group=="bv" else BW_FILM
			hour_demo = true

	for group: String in ["bt","bu"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = BT_FILM if group=="bt" else BU_FILM
			hour_demo = true

	for group: String in ["br","bs"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = BR_FILM if group=="br" else BS_FILM
			hour_demo = true

	for group: String in ["bp","bq"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = BP_FILM if group=="bp" else BQ_FILM
			hour_demo = true

	for group: String in ["bn","bo"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = BN_FILM if group=="bn" else BO_FILM
			hour_demo = true

	for group: String in ["bl","bm"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = BL_FILM if group=="bl" else BM_FILM
			hour_demo = true

	for group: String in ["bj","bk"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = BJ_FILM if group=="bj" else BK_FILM
			hour_demo = true
	for group: String in ["bh","bi"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = BH_FILM if group=="bh" else BI_FILM
			hour_demo = true
	for group: String in ["bf","bg"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = BF_FILM if group=="bf" else BG_FILM
			hour_demo = true
	for group: String in ["bd","be"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard",group+"_ray"]:
			hour_set = BD_FILM if group=="bd" else BE_FILM
			hour_demo = true
	for group: String in ["bb","bc"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard", group+"_ray"]:
			hour_set = BB_FILM if group=="bb" else BC_FILM
			hour_demo = true
	for group: String in ["ax","ay"]:
		if OS.get_environment("PAIR_SCENE") in [group+"_standard", group+"_ray"]:
			hour_set = AX_FILM if group=="ax" else AY_FILM
			hour_demo = true
	if OS.get_environment("PAIR_SCENE") in ["au_standard","au_ray"]:
		hour_set = AU_FILM
		hour_demo = true
	if OS.get_environment("PAIR_SCENE") in ["at_standard","at_ray"]:
		hour_set = AT_FILM
		hour_demo = true
	if OS.get_environment("PAIR_SCENE") in ["as_standard","as_ray"]:
		hour_set = AS_FILM
		hour_demo = true
	if OS.get_environment("PAIR_SCENE") in ["ar_standard","ar_ray"]:
		hour_set = AR_FILM
		hour_demo = true
	if OS.get_environment("PAIR_SCENE") in ["aq_standard","aq_ray"]:
		hour_set = AQ_FILM
		hour_demo = true
	if OS.get_environment("PAIR_SCENE") in ["ap_standard","ap_ray"]:
		hour_set = AP_FILM
		hour_demo = true
	if hour_demo:
		if not check(not film_endings and OS.get_environment("SECOND") in ["","wall"] and OS.get_environment("CAST") in ["","0","1","2"],"hour standard takes"):
			get_tree().quit(2)
			return
		if reel.is_empty():
			reel = PackedStringArray(hour_set)
	var echo_demo := OS.get_environment("PAIR_SCENE")=="echo"
	if echo_demo:
		if not check(not film_endings and OS.get_environment("SECOND") in ["","wall"] and OS.get_environment("CAST") in ["","0","1","2"],"echo standard takes"):
			get_tree().quit(2)
			return
		if reel.is_empty():
			reel = PackedStringArray(ECHO)
	# A comma-separated digit set per selected order, e.g. 2,01.
	# Keep one fresh yard per angle even on disjoint retakes.
	var subsets := {}
	if OS.get_environment("PAIR_TAKES")!="":
		var choices := OS.get_environment("PAIR_TAKES").split(",")
		var paired: bool = OS.get_environment("PAIR_SCENE") in ["bb_standard","bc_standard","bd_standard","be_standard","bf_standard","bg_standard","bh_standard","bi_standard","bj_standard","bk_standard","bl_standard","bm_standard","bn_standard","bo_standard","bp_standard","bq_standard","br_standard","bs_standard","bt_standard","bu_standard","bv_standard","bw_standard","bx_standard","by_standard","bz_standard","ca_standard","cb_standard","cc_standard","cd_standard","ce_standard","cf_standard","cg_standard","ch_standard","ci_standard","cj_standard","ck_standard","cl_standard","cm_standard","cn_standard","co_standard","cp_standard","cq_standard","cr_standard","cs_standard","ct_standard","cu_standard","cv_standard","cw_standard","cx_standard","cy_standard","cz_standard","da_standard","db_standard","dc_standard","dd_standard","de_standard","df_standard","dg_standard","dh_standard","di_standard","dj_standard","dk_standard","dl_standard","dm_standard","dn_standard","do_standard","dp_standard","dq_standard","dr_standard","ds_standard","dt_standard"] and OS.get_environment("CAST")=="" and choices.size()==reel.size()
		if paired:
			for j: int in reel.size():
				var label := reel[j].strip_edges()
				paired = paired and label in hour_set and not subsets.has(label) and choices[j] in ["0","1","2","01","02","12","012"]
				subsets[label] = choices[j]
		if not check(paired,"DN/DO per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["dn_standard","do_standard"] else "DR/DS/DT per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["dr_standard","ds_standard","dt_standard"] else "DP/DQ per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["dp_standard","dq_standard"] else "DL/DM per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["dl_standard","dm_standard"] else "DJ/DK per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["dj_standard","dk_standard"] else "DH/DI per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["dh_standard","di_standard"] else "DF/DG per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["df_standard","dg_standard"] else "DD/DE per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["dd_standard","de_standard"] else "DB/DC per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["db_standard","dc_standard"] else "CZ/DA per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["cz_standard","da_standard"] else "CX/CY per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["cx_standard","cy_standard"] else "CV/CW per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["cv_standard","cw_standard"] else "CT/CU per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["ct_standard","cu_standard"] else "CR/CS per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["cr_standard","cs_standard"] else "CP/CQ per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["cp_standard","cq_standard"] else "CN/CO per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["cn_standard","co_standard"] else "CL/CM per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["cl_standard","cm_standard"] else "CJ/CK per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["cj_standard","ck_standard"] else "CH/CI per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["ch_standard","ci_standard"] else "CF/CG per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["cf_standard","cg_standard"] else "CD/CE per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["cd_standard","ce_standard"] else "CB/CC per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["cb_standard","cc_standard"] else "BZ/CA per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["bz_standard","ca_standard"] else "BX/BY per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["bx_standard","by_standard"] else "BV/BW per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["bv_standard","bw_standard"] else "BT/BU per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["bt_standard","bu_standard"] else "BR/BS per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["br_standard","bs_standard"] else "BP/BQ per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["bp_standard","bq_standard"] else "BN/BO per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["bn_standard","bo_standard"] else "BL/BM per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["bl_standard","bm_standard"] else "BJ/BK per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["bj_standard","bk_standard"] else "BH/BI per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["bh_standard","bi_standard"] else "BF/BG per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["bf_standard","bg_standard"] else "BD/BE per-order angle selection" if OS.get_environment("PAIR_SCENE") in ["bd_standard","be_standard"] else "BB/BC per-order angle selection"):
			get_tree().quit(2)
			return
	for item in reel:
		_pair_id = item.strip_edges()
		if hour_demo and not check(_pair_id in hour_set,"hour order "+_pair_id):
			continue
		if echo_demo and not check(_pair_id in ECHO,"echo order "+_pair_id):
			continue
		if cover and not check(_pair_id in COVER,"cover order "+_pair_id):
			continue
		if not check(_pair_id in SHOTS or ("+" in _pair_id and _pair_id in Pairs.table()), "film pair " + _pair_id):
			continue
		print("FILM session ", _pair_id)
		_shot = 0
		# Each angle uses the same intact yard. Once torn out, a real
		# support or a wooden prop cannot be used in the next take.
		var stock := _pair_id in MATERIAL_SHOTS and not film_endings and OS.get_environment("CAST") == ""
		# A second blade through the very same cut is a follow-up.
		# Give each angle fresh skin so each hit earns its own wound.
		var blade := OS.get_environment("PAIR_SCENE") == "wounds" and _pair_id in ["blades+blood", "blood+blades"] and not film_endings and OS.get_environment("CAST") == ""
		var pressure := OS.get_environment("PAIR_SCENE") == "pressure" and PRESSURE.has(_pair_id) and not film_endings and OS.get_environment("CAST") == ""
		var fresh := stock or blade or pressure or ((cover or echo_demo or hour_demo) and OS.get_environment("CAST")=="")
		if OS.get_environment("PAIR_SCENE") in ["quill_ray","ap_ray","aq_ray","ar_ray","as_ray","at_ray","au_ray","av_ray","aw_ray","ax_ray","ay_ray","bb_ray","bc_ray","bd_ray","be_ray","bf_ray","bg_ray","bh_ray","bi_ray","bj_ray","bk_ray","bl_ray","bm_ray","bn_ray","bo_ray","bp_ray","bq_ray","br_ray","bs_ray","bt_ray","bu_ray","bv_ray","bw_ray","bx_ray","by_ray","bz_ray","ca_ray","cb_ray","cc_ray","cd_ray","ce_ray","cf_ray","cg_ray","ch_ray","ci_ray","cj_ray","ck_ray","cl_ray","cm_ray","cn_ray","co_ray","cp_ray","cq_ray","cr_ray","cs_ray","ct_ray","cu_ray","cv_ray","cw_ray","cx_ray","cy_ray","cz_ray","da_ray","db_ray","dc_ray","dd_ray","de_ray","df_ray","dg_ray","dh_ray","di_ray","dj_ray","dk_ray","dl_ray","dm_ray","dn_ray","do_ray","dp_ray","dq_ray","dr_ray","ds_ray","dt_ray"]:
			if not check(OS.get_environment("CAST") in ["","0"], "one held Ray per order"):
				continue
			fresh = false
		for index in (3 if fresh else 1):
			if subsets.has(_pair_id) and str(index) not in String(subsets[_pair_id]):
				continue
			_stands = false
			_drawing = false
			pace = 1.0
			clock = 0
			_step_in_until = -1
			_vw_turn = false
			_fur_backstep = false
			_falcon_wide = OS.get_environment("PAIR_SCENE")=="bj_standard" and index==0
			_since = -1.0
			_due.clear()
			casts_std = []
			get_viewport().disable_3d = true
			await _session(_pair_id, index if fresh else -1)
			close.queue_free()
			await Kit.close(self, m)
			m = null
	get_tree().quit(1 if _failed or _pair_id.is_empty() else 0)


func _session(id: String, single := -1) -> void:
	if OS.get_environment("HAND") != "":
		first_hand = int(OS.get_environment("HAND"))
	var std := "+" in id
	var remains := OS.get_environment("PAIR_SCENE") == "remains"
	var kiln_demo := OS.get_environment("PAIR_SCENE")=="kiln" and id in KILN
	var ray := OS.get_environment("PAIR_SCENE")=="quill_ray" and id in QUILL
	var quill_standard := ray or (OS.get_environment("PAIR_SCENE")=="quill_standard" and id in QUILL)
	var quill_demo := quill_standard or (OS.get_environment("PAIR_SCENE")=="quill" and id in QUILL)
	var temper_demo := OS.get_environment("PAIR_SCENE")=="temper" and id in TEMPER
	var temper_standard := OS.get_environment("PAIR_SCENE")=="temper_standard" and id in TEMPER
	temper_demo = temper_demo or temper_standard
	var aq_demo := (OS.get_environment("PAIR_SCENE") in ["aq_standard","aq_ray"] and id in AQ_FILM) or (OS.get_environment("PAIR_SCENE") in ["ar_standard","ar_ray"] and id in AR_FILM) or (OS.get_environment("PAIR_SCENE") in ["as_standard","as_ray"] and id in AS_FILM) or (OS.get_environment("PAIR_SCENE") in ["at_standard","at_ray"] and id in AT_FILM) or (OS.get_environment("PAIR_SCENE") in ["au_standard","au_ray"] and id in AU_FILM) or (OS.get_environment("PAIR_SCENE") in ["av_standard","av_ray"] and id in AV_FILM) or (OS.get_environment("PAIR_SCENE") in ["aw_standard","aw_ray"] and id in AW_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["ax_standard","ax_ray"] and id in AX_FILM) or (OS.get_environment("PAIR_SCENE") in ["ay_standard","ay_ray"] and id in AY_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["bb_standard","bb_ray"] and id in BB_FILM) or (OS.get_environment("PAIR_SCENE") in ["bc_standard","bc_ray"] and id in BC_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["bd_standard","bd_ray"] and id in BD_FILM) or (OS.get_environment("PAIR_SCENE") in ["be_standard","be_ray"] and id in BE_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["bf_standard","bf_ray"] and id in BF_FILM) or (OS.get_environment("PAIR_SCENE") in ["bg_standard","bg_ray"] and id in BG_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["dn_standard","dn_ray"] and id in DN_FILM) or (OS.get_environment("PAIR_SCENE") in ["do_standard","do_ray"] and id in DO_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["dr_standard","dr_ray"] and id in DR_FILM) or (OS.get_environment("PAIR_SCENE") in ["ds_standard","ds_ray"] and id in DS_FILM) or (OS.get_environment("PAIR_SCENE") in ["dt_standard","dt_ray"] and id in DT_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["dp_standard","dp_ray"] and id in DP_FILM) or (OS.get_environment("PAIR_SCENE") in ["dq_standard","dq_ray"] and id in DQ_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["dl_standard","dl_ray"] and id in DL_FILM) or (OS.get_environment("PAIR_SCENE") in ["dm_standard","dm_ray"] and id in DM_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["dj_standard","dj_ray"] and id in DJ_FILM) or (OS.get_environment("PAIR_SCENE") in ["dk_standard","dk_ray"] and id in DK_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["dh_standard","dh_ray"] and id in DH_FILM) or (OS.get_environment("PAIR_SCENE") in ["di_standard","di_ray"] and id in DI_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["df_standard","df_ray"] and id in DF_FILM) or (OS.get_environment("PAIR_SCENE") in ["dg_standard","dg_ray"] and id in DG_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["dd_standard","dd_ray"] and id in DD_FILM) or (OS.get_environment("PAIR_SCENE") in ["de_standard","de_ray"] and id in DE_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["db_standard","db_ray"] and id in DB_FILM) or (OS.get_environment("PAIR_SCENE") in ["dc_standard","dc_ray"] and id in DC_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["cz_standard","cz_ray"] and id in CZ_FILM) or (OS.get_environment("PAIR_SCENE") in ["da_standard","da_ray"] and id in DA_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["cx_standard","cx_ray"] and id in CX_FILM) or (OS.get_environment("PAIR_SCENE") in ["cy_standard","cy_ray"] and id in CY_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["cv_standard","cv_ray"] and id in CV_FILM) or (OS.get_environment("PAIR_SCENE") in ["cw_standard","cw_ray"] and id in CW_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["ct_standard","ct_ray"] and id in CT_FILM) or (OS.get_environment("PAIR_SCENE") in ["cu_standard","cu_ray"] and id in CU_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["cr_standard","cr_ray"] and id in CR_FILM) or (OS.get_environment("PAIR_SCENE") in ["cs_standard","cs_ray"] and id in CS_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["cp_standard","cp_ray"] and id in CP_FILM) or (OS.get_environment("PAIR_SCENE") in ["cq_standard","cq_ray"] and id in CQ_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["cn_standard","cn_ray"] and id in CN_FILM) or (OS.get_environment("PAIR_SCENE") in ["co_standard","co_ray"] and id in CO_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["cl_standard","cl_ray"] and id in CL_FILM) or (OS.get_environment("PAIR_SCENE") in ["cm_standard","cm_ray"] and id in CM_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["cj_standard","cj_ray"] and id in CJ_FILM) or (OS.get_environment("PAIR_SCENE") in ["ck_standard","ck_ray"] and id in CK_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["ch_standard","ch_ray"] and id in CH_FILM) or (OS.get_environment("PAIR_SCENE") in ["ci_standard","ci_ray"] and id in CI_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["cf_standard","cf_ray"] and id in CF_FILM) or (OS.get_environment("PAIR_SCENE") in ["cg_standard","cg_ray"] and id in CG_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["cd_standard","cd_ray"] and id in CD_FILM) or (OS.get_environment("PAIR_SCENE") in ["ce_standard","ce_ray"] and id in CE_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["cb_standard","cb_ray"] and id in CB_FILM) or (OS.get_environment("PAIR_SCENE") in ["cc_standard","cc_ray"] and id in CC_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["bz_standard","bz_ray"] and id in BZ_FILM) or (OS.get_environment("PAIR_SCENE") in ["ca_standard","ca_ray"] and id in CA_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["bx_standard","bx_ray"] and id in BX_FILM) or (OS.get_environment("PAIR_SCENE") in ["by_standard","by_ray"] and id in BY_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["bv_standard","bv_ray"] and id in BV_FILM) or (OS.get_environment("PAIR_SCENE") in ["bw_standard","bw_ray"] and id in BW_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["bt_standard","bt_ray"] and id in BT_FILM) or (OS.get_environment("PAIR_SCENE") in ["bu_standard","bu_ray"] and id in BU_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["br_standard","br_ray"] and id in BR_FILM) or (OS.get_environment("PAIR_SCENE") in ["bs_standard","bs_ray"] and id in BS_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["bp_standard","bp_ray"] and id in BP_FILM) or (OS.get_environment("PAIR_SCENE") in ["bq_standard","bq_ray"] and id in BQ_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["bn_standard","bn_ray"] and id in BN_FILM) or (OS.get_environment("PAIR_SCENE") in ["bo_standard","bo_ray"] and id in BO_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["bl_standard","bl_ray"] and id in BL_FILM) or (OS.get_environment("PAIR_SCENE") in ["bm_standard","bm_ray"] and id in BM_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["bj_standard","bj_ray"] and id in BJ_FILM) or (OS.get_environment("PAIR_SCENE") in ["bk_standard","bk_ray"] and id in BK_FILM)
	aq_demo = aq_demo or (OS.get_environment("PAIR_SCENE") in ["bh_standard","bh_ray"] and id in BH_FILM) or (OS.get_environment("PAIR_SCENE") in ["bi_standard","bi_ray"] and id in BI_FILM)
	var ap_ray := (OS.get_environment("PAIR_SCENE")=="ap_ray" and id in AP_FILM) or (aq_demo and OS.get_environment("PAIR_SCENE") in ["aq_ray","ar_ray","as_ray","at_ray","au_ray","av_ray","aw_ray","ax_ray","ay_ray","bb_ray","bc_ray","bd_ray","be_ray","bf_ray","bg_ray","bh_ray","bi_ray","bj_ray","bk_ray","bl_ray","bm_ray","bn_ray","bo_ray","bp_ray","bq_ray","br_ray","bs_ray","bt_ray","bu_ray","bv_ray","bw_ray","bx_ray","by_ray","bz_ray","ca_ray","cb_ray","cc_ray","cd_ray","ce_ray","cf_ray","cg_ray","ch_ray","ci_ray","cj_ray","ck_ray","cl_ray","cm_ray","cn_ray","co_ray","cp_ray","cq_ray","cr_ray","cs_ray","ct_ray","cu_ray","cv_ray","cw_ray","cx_ray","cy_ray","cz_ray","da_ray","db_ray","dc_ray","dd_ray","de_ray","df_ray","dg_ray","dh_ray","di_ray","dj_ray","dk_ray","dl_ray","dm_ray","dn_ray","do_ray","dp_ray","dq_ray","dr_ray","ds_ray","dt_ray"])
	var ap_demo := aq_demo or ap_ray or (OS.get_environment("PAIR_SCENE")=="ap_standard" and id in AP_FILM)
	var caliper_demo := OS.get_environment("PAIR_SCENE") in ["caliper","caliper_standard"] and id in CALIPER or ap_demo
	var plan: Dictionary = REMAINS.get(id, REMAINS_V.get(id, SHARD_TAKES.get(id, {})))
	var setup := OS.get_environment("PAIR_SCENE") == "examples" and id in ["size+ice", "life+blood", "lightning+water"]
	if std:
		var syms := Array(id.split("+")).map(func(s): return Grammar.school(s).symbol)
		var form := OS.get_environment("SECOND") if OS.get_environment("SECOND") != "" else "wall"
		var spot := "ahead" if form in ["wall", "nova"] else "near" if form in ["rune", "raise"] else "lead"
		# (the lane from his own eyes, then the same blow with the lens beside the man, then the second form)
		casts_std = [[syms, "bolt", "lead", WIDE_S], [syms, "bolt", "lead", TAKE_S, "close"], [syms, form, spot, TAKE_S, "shot"]]
		if film_endings:
			casts_std = [[syms, "bolt", "lead", WIDE_S], [syms, "beam", "lead", TAKE_S]]
		if kiln_demo:
			casts_std = [[syms,"bolt","now",2.65], [syms,"bolt","now",2.85,"close","still"], [syms,"wall","ahead",3.26,"still"]]
		if ray:
			casts_std = [[syms, "beam", "now", 3.36, "ray", "still"]]
		elif quill_standard:
			# One paid pair per cut. Keep the specialist Nova and Rune film separate.
			casts_std = [[syms,"bolt","now",2.72], [syms,"bolt","now",3.05,"close","still"], [syms,"wall","ahead",3.18,"cross","still"]]
		elif quill_demo:
			var greave := id in ["air+alchemy","ice+alchemy","alchemy+ice"]
			var crossing := "rune" if id.contains("telekinesis") else ("nova" if id=="alchemy+ice" else "wall")
			casts_std = [[syms,"bolt","now",2.72], [syms,"nova" if greave else "bolt","now",3.05,"close","still"], [syms,crossing,"ahead",3.18,"cross","still"]]
		if temper_demo:
			var compare := [syms,"bolt","now",3.23,"reverse","still"] if id.contains("size") and not temper_standard else [syms,"wall","ahead",3.26,"cross","still"]
			casts_std = [[syms,"bolt","now",2.94], [syms,"bolt","now",3.13,"close","still"], compare]
		if ap_ray:
			casts_std = [[syms,"beam","now",5.42,"ray","still"]]
		elif ap_demo:
			casts_std = [[syms,"bolt","now",3.72], [syms,"bolt","now",4.10,"close","still"], [syms,"wall","ahead",5.42,"cross","still"]]
		elif caliper_demo:
			var third := [syms,"wall","ahead",4.89,"cross","still"] if OS.get_environment("PAIR_SCENE")=="caliper_standard" else [syms,"bolt","now",3.62,"reverse","still"]
			casts_std = [[syms,"bolt","now",3.41], [syms,"bolt","now",3.56,"close","still"], third]
		if aq_demo and id in BOTH_FILM:
			# Allow the swimmer enough time to arrive, climb and dive.
			var swim := id=="levitation+necromancy"
			var track := id=="necromancy+time" # 2.0 s recorded path delay
			if ap_ray:
				casts_std = [[syms,"beam","now",2.80 if swim or track or id=="arcane+gravity" else 2.25,"ray","still"]]
			else:
				casts_std = [[syms,"bolt","now",3.30 if swim or track else 2.00],[syms,"bolt","now",2.90 if swim or track else 2.00,"close","still"],[syms,"rune" if id in ["water+nature","chaos+space"] else "wall","ahead",4.10 if track or id=="fire+nature" else 3.35 if swim else 2.65,"cross","still"]]
			# Firewild also uses the standard two Bolts and charged Wall.
		if setup:
			# Separate examples. Never substitute these for the identical
			# unlabelled takes used in a recognition comparison.
			GAP = 8.7 if id == "size+ice" else (1.6 if id == "lightning+water" else 5.4)
			casts_std = [[syms, "nova", "ahead", 3.1, "shot", "still"]] if id == "lightning+water" else [[syms, "bolt", "now", 3.0, "close", "still"]]
		if remains:
			casts_std = [[syms, plan.form, "now", plan.time, "close", "still"]]
	var shot: Dictionary = {"arena": "courtyard" if remains else "bell_market", "casts": casts_std} if std else SHOTS[id]
	if aq_demo and id=="size+psychic":
		shot.both = true
	var casts: Array = shot.casts if single < 0 else [shot.casts[single]]
	if OS.get_environment("CAST") != "":
		casts = Array(OS.get_environment("CAST").split(",")).map(func(i): return shot.casts[int(i)])
	var cover_demo := OS.get_environment("PAIR_SCENE") in ["cover","cover_gap"] and id in COVER
	var echo_demo := OS.get_environment("PAIR_SCENE")=="echo" and id in ECHO
	var echo_close: bool = echo_demo and "close" in casts[0]
	var portal_demo := OS.get_environment("PAIR_SCENE")=="portals" and id in PORTALS
	var portal_close: bool = portal_demo and "close" in casts[0]
	var hour_demo := portal_demo or (OS.get_environment("PAIR_SCENE")=="hour" and id in HOUR) or (OS.get_environment("PAIR_SCENE")=="forge" and id in FORGE) or (OS.get_environment("PAIR_SCENE")=="weather" and id in WEATHER) or (OS.get_environment("PAIR_SCENE")=="fall" and id in FALL) or (OS.get_environment("PAIR_SCENE")=="gates" and id in GATES)
	var hour_close: bool = hour_demo and "close" in casts[0]
	hour_demo = hour_demo or kiln_demo or quill_demo or temper_demo or caliper_demo
	if echo_close or hour_close or kiln_demo or quill_demo or temper_demo or caliper_demo:
		shot.arena = "courtyard"
		_stands = true
	_cover_profile = cover_demo and id=="earth+arcane" and "close" in casts[0]
	if _cover_profile:
		shot.arena = "courtyard"
		_stands = true
	# Raise needs the School Lab. Both Bolts use the normal wide duel book.
	var use_duel: bool = std and not (remains and (plan.form == "raise" or id in SHARD_TAKES))
	var au_options := {}
	if aq_demo and id in ["illusion+metal","blood+metal"]:
		au_options["wands"] = [0,2]
	if aq_demo and id in DH_CARDS:
		au_options["seed"] = _dh_seed(id,casts[0][1])
		check(au_options.seed>0,"native petal or sky draw "+id)
	if aq_demo and id in DF_CARDS:
		au_options["seed"] = _df_seed(id,casts[0][1])
		check(au_options.seed>0,"native vein draw "+id)
	if aq_demo and id in DD_CARDS:
		au_options["seed"] = _dd_seed(id,casts[0][1])
		check(au_options.seed>0,"native force draw "+id)
	if aq_demo and id in CP_DEAL:
		au_options["seed"] = _cp_seed(id,casts[0][1])
		check(au_options.seed>0,"cq native mouth seed "+id)
	if aq_demo and id in CF_ROLL:
		au_options["seed"] = _cf_seed(id,casts[0][1])
		check(au_options.seed>0,"mirror native deal "+id)
	if aq_demo and id in BY_ROLL:
		au_options["seed"] = _by_seed(id)
		check(au_options.seed>0,"by initial room seed "+id)
	if aq_demo and id in DEALS_FILM:
		au_options["seed"] = _deals_seed(id)
		check(au_options.seed>0,"deck initial room seed "+id)
	if aq_demo and id in BP_DRAW:
		au_options["seed"] = _bp_seed(id)
		check(au_options.seed>0,"bp initial room seed "+id)
	if aq_demo and id in BH_DRAW:
		au_options["seed"] = _bh_seed(id)
		check(au_options.seed>0,"bh initial room seed "+id)
	if aq_demo and id in ["chaos+size","size+chaos"]:
		au_options["seed"] = _au_room_seed(id)
		check(au_options.seed>0,"au initial room seed "+id)
	m = await lab_match(casts[0][0], {"headless": false, "arena": String(shot.get("arena", "courtyard")) if OS.get_environment("ARENA") == "" else OS.get_environment("ARENA"), "pairs_both_seats": shot.get("both", false), "round_s": 300.0, "final_test_at_s": 290.0}.merged(au_options).merged({"school_lab": false, "party": false, "foe": "still", "book": Wide.wide(), "clear_lane": true} if use_duel else ({"foe": "still"} if remains else {}), true))
	if setup and OS.get_environment("PAIR_NOTES") == "1":
		m.inputs[0].capture_mouse = false
		m.inputs[0].set_process_input(false)
		m.inputs[0].human = true
	m.inputs[0].frame_clock = true
	m.inputs[1].frame_clock = true
	if aq_demo and id in DDDE_FILM:
		check(_dd_unarmored(),"unarmored at spawn "+id)
	if aq_demo and id in DFDG_FILM+DHDI_FILM+DJDK_FILM+DLDM_FILM+DNDO_FILM+DPDQ_FILM+DRALL_FILM:
		check(_dd_unarmored(),"unarmored at spawn "+id)
	var observed := {}
	# Opt in for the iron examples only. Standard comparison takes stay unarmoured.
	var pressure_demo := OS.get_environment("PAIR_SCENE") == "pressure" and PRESSURE.has(id)
	var wound_demo := OS.get_environment("PAIR_SCENE") == "wounds" and WOUND_SHOTS.has(id)
	var iron_demo := OS.get_environment("PAIR_SCENE") == "iron" and std
	if iron_demo and id in ["ice+metal", "metal+blades"]:
		m.wizard(1).f.set_armor_pieces(["lorica", "manica"])
	var live := {}
	if cover_demo:
		_cover_watch(id,live)
	if echo_close or hour_close or kiln_demo or quill_demo or temper_demo or caliper_demo:
		_echo_watch(id,live)
	if aq_demo and id in ["metal+shadow","shadow+metal"]:
		m.wizard(1).f.set_armor_pieces(["lorica","manica","greaves"])
	if aq_demo and id=="size+metal" and "close" in casts[0]:
		m.wizard(1).f.set_armor_pieces(["lorica","manica"])
	if kiln_demo and "close" in casts[0]:
		m.wizard(1).f.set_armor_pieces(["lorica","manica","greaves"])
	if quill_demo:
		live.standard = quill_standard
		if quill_standard:
			if id in ["air+alchemy","ice+alchemy"] or (id=="alchemy+ice" and (ray or "close" in casts[0])):
				m.wizard(1).f.set_armor_pieces(["lorica","manica","greaves"])
			elif "cross" in casts[0] and id!="alchemy+air":
				m.wizard(1).f.set_armor_pieces(["lorica"])
		elif ("close" in casts[0] and casts[0][1]=="nova") or casts[0][1]=="rune":
			m.wizard(1).f.set_armor_pieces(["greaves"])
		elif casts[0][1]=="wall" and id in ["air+alchemy","ice+alchemy"]:
			m.wizard(1).f.set_armor_pieces(["lorica"])
	if temper_demo and id=="alchemy+blades" and casts[0][1]=="bolt":
		m.wizard(1).f.set_armor_pieces(["lorica","manica"])
	if caliper_demo and id=="size+telekinesis" and "reverse" in casts[0]:
		m.wizard(1).f.set_armor_pieces(["lorica","greaves"])
	if remains and id == "telekinesis+necromancy":
		live.airborne = true
	if remains and id == "necromancy+telekinesis":
		m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
			if who == m.wizard(1).f and h.get_meta(&"pair", "") == id and h.caster_id == m.wizard(0).f.slot:
				live.blows.append(h.school))
	if setup or remains:
		_stands = true
	if setup or single >= 0 or iron_demo or remains or wound_demo or pressure_demo:
		pairs_of(m).said.connect(func(c: Node, what: String) -> void:
			if c.spec.subject + "+" + c.spec.payload == id:
				observed[what] = c.told[what] if remains else true
				if pressure_demo and c.ev == live.get("pressure_cast"):
					var body_value: Variant = c.told[what]
					if what == PRESSURE[id]:
						var target := m.wizard(1).f
						live.contact = (body_value is int and body_value == target.get_instance_id()) or (body_value is VoxelPart and body_value.fighter == target)
					if what == "second":
						live.second = body_value == live.get("rear")
				if wound_demo and c.ev == live.get("wound_receipt") and what == WOUND_SHOTS[id]:
					var foe_body := m.wizard(1).f
					if what == "drawn_from":
						live.wound_seen = c.told[what] == foe_body and c.stored > 0.0
					else:
						var wound_part: Variant = c.told[what]
						live.wound_seen = wound_part is VoxelPart and wound_part.fighter == foe_body
				if remains and id in REMAINS_V and c.ev == live.get("paid"):
					_film_v_event(c, what, live)
				if remains and id in SHARD_TAKES and what == "splintered" and c.ev == live.get("paid"):
					live.receipt = c.ev
					live.summon_cast = c.cast_id
				if remains and what in ["raised", "rose", "gathered", "frozen"]:
					var actor: Node3D
					if id == "ice+necromancy":
						actor = c.statues[0].body
					elif id == "telekinesis+necromancy":
						actor = c.frames[0].w
					else:
						actor = c.get("body" if "water" in id else "walker") as Node3D
					if is_instance_valid(actor) and actor.get_parent() == m.court and actor.get_meta(&"raised_by", -1) == m.wizard(0).f.get_instance_id():
						live.summon_cast = c.cast_id
						live.actor = actor
						live.receipt = c.ev
						print("FILM actor ", id, " ", _frame, " ", actor.global_position))
	for at: Vector3 in shot.get("wood", []):
		m.court.add_wood_screen(at, 0.5)
	if shot.get("hurt", false):
		var arm: VoxelPart = m.wizard(0).f.by_name["forearmL"]
		arm.fracture = 1
		m.wizard(0).f._fracture(arm, Vector3.ZERO, 40.0, {}, 2, Vector3(0, 0, 1))     # (the game's own broken bone, with its kink)
		print("FILM arm ", arm.fracture, " ", arm.fractured)
	if shot.get("ally", false):
		# The lab seats two. The referee's own mark of a side makes the second one a friend.
		m.wizard(1).f.set_meta(&"duel_side", 0)
		m.wizard(1).f.set_meta(&"duel_players", 4)
	for i in 2:
		if caliper_demo:
			var gap := _caliper_gap(id,"close" in casts[0])
			var lane_z := 5.0
			if id in ["water+animation","animation+telekinesis"] and "cross" in casts[0]:
				# Give the rolling wall and advancing furniture their travel time.
				gap = 12.72
				lane_z = 5.0
			if id in ["animation+telekinesis","water+animation","animation+water"] and (casts[0][1]=="beam" or (id=="animation+telekinesis" and "close" not in casts[0])):
				lane_z = 5.93
			if id=="water+animation" and "cross" in casts[0]:
				lane_z = 6.12
			if id in ["fire+animation","earth+animation"] and casts[0][1]=="bolt" and "close" not in casts[0]:
				# The direct flash ends at age 0.30. Keep it on the wide camera
				# across several frames while both fighters remain in view.
				gap = 5.61
			if id=="illusion+air" and casts[0][1]=="bolt" and "close" not in casts[0]:
				# Keep the full range, including lateral room for the chosen
				# turn beside the pillar at the defending end of the court.
				lane_z = 5.93
			if id in ["beasts+earth","beasts+blades","beasts+metal","beasts+lightning"] and "cross" in casts[0]:
				gap = 11.86
				lane_z = 6.12
			if id in ["beasts+arcane","beasts+time","beasts+gravity","beasts+levitation","beasts+psychic","beasts+alchemy"] and "cross" in casts[0]:
				gap = 11.86
				lane_z = 6.12
			if id in ["beasts+life","beasts+blood","beasts+sound","illusion+beasts","beasts+illusion","beasts+nature","beasts+light"] and "cross" in casts[0]:
				gap = 11.86
				lane_z = 6.12
			if id in ["beasts+chaos","beasts+animation"] and "cross" in casts[0]:
				gap = 11.86
				lane_z = 6.12
			if id in ["beasts+ice","chaos+ice"] and "cross" in casts[0]:
				# Leave space across the entire skating lane, inside the columns.
				gap = 6.20
			if id=="beasts+size" and "cross" in casts[0]:
				# A Size Thief sprints over twelve metres per second from arming.
				gap = 12.0
				# Keep the sightline to the first patrol point clear of the column.
				lane_z = 6.12
			if id in ["space+alchemy","animation+space","levitation+space","blood+space"]:
				gap = 6.23
				lane_z = 5.93
			if id=="space+alchemy" and casts[0][1]!="beam":
				# The +Z portal needs room beyond the complete landing footprint.
				lane_z = 5.0
			if id=="space+blood":
				gap = 6.43
				lane_z = 5.0
			if id in CPCQ_FILM:
				gap = _cp_gap(id)
				# The x=3, z=3.5 marble column stands between the short lane and
				# both real side conductors. Crossings are already nearer the centre.
				if id in ["space+lightning","metal+space"] and "cross" not in casts[0]:
					gap = 9.40
			if id=="space+chaos" and casts[0][1]=="beam":
				gap = 10.72
			if id in CRCS_FILM:
				gap = 6.10
				lane_z = 5.48
				if id in CR_PETS and "cross" in casts[0]:
					# Fit the patrol beside the post before the rival starts walking.
					gap = 11.86
					lane_z = 6.12
				elif id=="space+beasts":
					# Use the same open side lane as the successive gate study.
					gap = 5.63
					lane_z = 5.0
				elif id=="levitation+life" or id=="levitation+nature":
					gap = 5.78
			if id=="levitation+lightning" and casts[0][1] in ["bolt","wall"]:
				# Leave the iron at the parapet outside the dry Sprite's seek radius.
				# The full run to the guarded Wall is still paid for by live movement.
				gap = 8.18 if casts[0][1]=="wall" else 5.0
				lane_z = 2.6
			if id=="levitation+metal" and casts[0][1] in ["bolt","wall"]:
				gap = 5.76
				lane_z = 5.0
			if id in CTCU_FILM:
				gap = 6.11
				lane_z = 5.0
				if id=="lightning+psychic":
					# No conductor under the dry bolt.
					lane_z = 2.6
					gap = 8.18 if casts[0][1]=="wall" else 5.0
				elif id=="sound+psychic" and casts[0][1]=="beam":
					gap = 6.23
				elif id=="sound+levitation":
					gap = 5.72
				elif id in CT_ORBS:
					gap = 5.78
				elif id=="psychic+nature" and casts[0][1]!="wall":
					gap = 6.27
				elif id=="psychic+metal":
					gap = 5.01
			if id in CVCW_FILM:
				lane_z = 5.0
				gap = 6.21
				if id=="lightning+arcane":
					# Keep conductive furniture out of the dry circuit.
					lane_z = 2.6
					gap = 8.18 if casts[0][1]=="wall" else 5.0
				elif id=="arcane+metal":
					gap = 5.74 if casts[0][1]=="wall" else 4.55
				elif id=="metal+arcane":
					gap = 6.52
				elif id=="arcane+sound":
					gap = 5.93
				elif id=="sound+arcane":
					gap = 5.94
				elif id=="arcane+psychic":
					gap = 5.7
				elif id=="arcane+light":
					gap = 6.52
				elif id=="light+arcane":
					gap = 6.71
				elif id=="arcane+nature" and casts[0][1]=="bolt":
					lane_z = 5.93
					gap = 6.21
				elif id=="nature+arcane":
					gap = 6.13
			if id in CXCY_FILM:
				lane_z = 5.93
				gap = 6.21
				if id=="lightning+life":
					lane_z = 2.6
					gap = 8.18 if casts[0][1]=="wall" else 5.0
				elif id=="metal+life":
					gap = 6.52
				elif id=="nature+life":
					gap = 6.13
				elif id=="light+life":
					gap = 6.71
				elif id=="sound+life":
					gap = 5.94
			if id in CZDA_FILM:
				lane_z = 5.93
				gap = 6.21
				if id=="lightning+blood":
					lane_z = 2.6
					gap = 8.18 if casts[0][1]=="wall" else 5.0
				elif id in ["metal+blood","blood+metal"]:
					lane_z = 5.0
					gap = 6.52
				elif id=="nature+blood":
					gap = 6.13
				elif id=="light+blood":
					gap = 6.71
				elif id=="sound+blood":
					gap = 5.94
			if id in DBDC_FILM:
				lane_z = 5.93
				gap = 6.21
				if id.begins_with("light+"):
					lane_z = 2.6 if id in ["light+lightning","light+metal"] else 5.93
					gap = 6.71
				elif id=="lightning+light":
					lane_z = 2.6
					gap = 8.18 if casts[0][1]=="wall" else 5.0
				elif id=="metal+light":
					lane_z = 2.6
					gap = 6.52
				elif id=="nature+light":
					gap = 6.13
				elif id=="sound+light":
					gap = 5.05
				elif id=="levitation+blood":
					gap = 5.78
			if id in DDDE_FILM:
				lane_z = 5.93
				gap = 6.21
				if id=="chaos+arcane":
					lane_z = 2.6
					gap = 8.18 if casts[0][1]=="wall" else 5.0
				elif id=="animation+arcane" and "close" in casts[0]:
					lane_z = 5.0
					gap = 5.77
				elif id in ["arcane+animation","animation+arcane"]:
					gap = 6.17
				elif id=="blood+arcane":
					gap = 5.4
			if id in DFDG_FILM:
				lane_z = 5.93
				gap = 6.21
				if id in ["blood+chaos","blood+gravity","blood+alchemy","blood+animation"]:
					gap = 5.4
				elif id=="animation+blood":
					gap = 6.17
			if id in DHDI_FILM:
				lane_z = 5.93
				gap = 5.86
				if id=="animation+gravity":
					gap = 6.23 if casts[0][1]=="wall" else 5.12
			if id in DJDK_FILM:
				lane_z = 5.93
				gap = (4.9 if id=="chaos+alchemy" else 5.86) if casts[0][1]!="wall" else 6.42
				if id=="alchemy+chaos" and casts[0][1]=="beam":
					gap = 8.54
			if id in DLDM_FILM+DNDO_FILM+DPDQ_FILM+DRALL_FILM:
				lane_z = 5.93
				gap = 5.86 if casts[0][1]!="wall" else 6.42
			if id=="chaos+sound" and casts[0][1]=="wall":
				gap = 8.28
			if id=="fire+nature" and id in DRALL_FILM:
				gap = 8.28 if casts[0][1]=="wall" else (4.06 if casts[0][1]!="beam" else 5.26)
			var lane_x := (i-0.5)*gap
			if id in DPDQ_FILM and casts[0][1]=="beam" and id=="animation+nature":
				# Give the defender room to absorb the first shove clear of the parapet.
				lane_x += Tuning.f("court.size_x_m")*0.5-3.35-gap*0.5
			if id=="light+metal" and casts[0][1]=="bolt":
				# Use the same open edge as the held Compass. The central iron
				# grate wins the nearest-pole search in the middle of this lane.
				lane_x += Tuning.f("court.size_x_m")*0.5-1.04-gap*0.5
			if (id in ["light+illusion","light+time","light+arcane","light+life","light+blood","light+animation"] or id in DB_OPTICS) and casts[0][1]=="beam":
				# Leave a metre behind the defender for the first push. The real
				# courtyard wall takes the recoil before the later pulses arrive.
				lane_x += Tuning.f("court.size_x_m")*0.5-1.04-gap*0.5
			if id=="arcane+animation" and i==0 and casts[0][1]=="beam":
				# A caster standing on the parapet can sight over a live guard.
				var step_up := Vector3(lane_x,0.0,lane_z)
				_dd_stone(step_up,1.32,1,0.90,2.31)
				m.wizard(i).f.teleport(step_up+UP*0.901,true)
			else:
				m.wizard(i).f.teleport(Vector3(lane_x,0.0,lane_z),true)
		elif temper_demo:
			var gap := 8.87 if id.contains("size") else (4.77 if id=="alchemy+blades" and casts[0][1]=="bolt" else 6.37)
			m.wizard(i).f.teleport(Vector3((i-0.5)*gap,0.0,5.0),true)
		elif quill_demo:
			var gap := 5.25 if id=="alchemy+air" else (6.92 if id=="telekinesis+alchemy" else (7.38 if id=="alchemy+telekinesis" else 6.2))
			if casts[0][1]=="nova":
				gap = 1.71 if "close" in casts[0] else 5.28
			m.wizard(i).f.teleport(Vector3((i-0.5)*gap,0.0,5.0),true)
		elif kiln_demo:
			m.wizard(i).f.teleport(Vector3((i-0.5)*6.2,0.0,5.0),true)
		elif _cover_profile:
			m.wizard(i).f.teleport(Vector3((i-0.5)*7.5,0.0,5.0),true)
		elif portal_close:
			# Match the tested clear lane, offset the side jet away from the column.
			var gap := 8.2 if id=="blades+space" else (5.72 if id=="air+space" else 6.0)
			var x: float = (i-0.5)*gap - (1.6 if id=="space+air" else 0.0)
			m.wizard(i).f.teleport(Vector3(x,0.0,5.0),true)
		elif hour_close:
			m.wizard(i).f.teleport(Vector3((i-0.5)*5.5,0.0,5.0),true)
		elif echo_close:
			m.wizard(i).f.teleport(Vector3((i-0.5)*5.2,0.0,5.0),true)
		elif remains:
			# Keep the staged screen nearer than either pillar, in sight of the camera.
			var offset := -2.1 if id == "necromancy+telekinesis" else 0.0
			m.wizard(i).f.teleport(Vector3((i - 0.5) * float(plan.gap) + offset, 0.0, 4.8), true)
		else:
			m.wizard(i).f.teleport(Vector3((i - 0.5) * GAP, 0.0, LANE_Z + (0.0 if i == 0 else 0.9)), true)
	close = Camera3D.new()
	close.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	close.fov = 42.0
	add_child(close)
	await Kit.steps(self, 40)
	if _cover_profile:
		var target := m.wizard(1).f
		aim_at(m,target.torso.global_position)
		aim_at(m,m.wizard(0).f.torso.global_position,1)
		await Kit.steps(self,4)
		aim_at(m,target.torso.global_position+Vector3.FORWARD*6.0,1)
		await Kit.steps(self,HZ)
	print("FILM from frame ", _frame)
	if std and not film_endings:
		for hud: Node in m.court.find_children("*", "OrdanHud", true, false) + get_tree().root.find_children("*", "OrdanHud", true, false):
			hud.cast_name.modulate.a = 0.0
			hud.cast_note.modulate.a = 0.0
	if stills == "":
		get_viewport().disable_3d = false
	for row: Array in casts:
		if close.current:
			# Behind the cut he is back at his distance.
			if m.wizard(1).f.alive and m.wizard(1).f.torso.global_position.distance_to(m.wizard(0).f.torso.global_position) < GAP - 1.5:
				m.wizard(1).f.teleport(Vector3(m.wizard(0).f.torso.global_position.x + GAP, 0.0, LANE_Z + 0.9), true)
			close.current = false
			m.court.caster.cam.current = true
		m.casters[0].pool.mana = Tuning.f("mana.max")
		var foe := m.wizard(1).f
		if iron_demo:
			observed.clear()
		if std and _shot > 0 and not (single >= 0 and (wound_demo or pressure_demo or cover_demo or echo_demo or hour_demo)):
			get_viewport().disable_3d = not film_endings
			await Kit.steps(self, REST)              # (a man held a moment ago cannot be held again: defense.cc_immunity_s)
			for i in 2:
				m.wizard(i).f.teleport(Vector3((i - 0.5) * GAP, 0.0, LANE_Z + 0.9 * i), true)
			await Kit.steps(self, 40)
		if remains and id in REMAINS_V:
			await _film_v_stage(id, foe, live)
		var began := _frame
		var mark := Vector3.ZERO
		var bone: SolidPieces.Piece
		if remains:
			var foot := foe.torso.global_position.slide(UP)
			mark = m.wizard(0).f.torso.global_position.slide(UP) + Vector3.RIGHT * 2.72
			match id:
				"necromancy+water": mark = foot - Vector3.RIGHT * 4.12
				"air+necromancy": mark = foot - Vector3.RIGHT * 1.1
				"necromancy+air": mark = foot - Vector3.RIGHT * 2.45
				"necromancy+ice": mark = m.wizard(0).f.torso.global_position.slide(UP) + Vector3.RIGHT * 2.64
				"telekinesis+necromancy": mark = m.wizard(0).f.torso.global_position.slide(UP) + Vector3.BACK * 1.63
				"necromancy+blades": mark = foot - Vector3.RIGHT * 2.65
				"blades+necromancy": mark = foot
			if id != "water+necromancy" and plan.get("loose", true):
				var stock := mark + (Vector3.BACK * 0.67 if id == "necromancy+air" else Vector3.ZERO)
				if id == "necromancy+blades":
					stock += Vector3.BACK * 0.53
				bone = m.court.solid.spawn({"mat": "bone_chunk", "school": "necromancy", "cls": "bone",
					"form": "bolt", "heat": 0.0, "size_m": 0.19, "mass_kg": 0.45, "pos": stock + UP * 0.11,
					"vel": Vector3.ZERO, "clash": false})
				if not check(bone != null, "stock " + id):
					continue
				bone.state = SolidPieces.REST
				bone.ground = true
		var pressure_close: bool = pressure_demo and "close" in row and row[1] == "bolt"
		if pressure_close or (cover_demo and "close" in row and not _cover_profile):
			_stands = true
			await Kit.steps(self, 40)
		var wound_close: bool = wound_demo and "close" in row and row[1] == "bolt"
		var open_first: bool = wound_close and id in ["telekinesis+blood", "water+blood", "fire+blood"]
		if open_first:
			_stands = true
			await Kit.steps(self, 28)
		if aq_demo and id in ["arcane+blood","animation+blood","chaos+blood"]:
			if not await _dd_wound(foe):
				continue
		if aq_demo and id=="animation+blood" and row[1]=="bolt":
			# Leave room for a real flight from the wound's settled blood.
			var old_foot := foe.torso.global_position
			_stands = true
			aim_at(m,m.wizard(0).f.torso.global_position,1)
			_fur_backstep = true
			_step_in_until = clock+roundi(HZ*2.40)
			while clock<_step_in_until and (foe.torso.global_position-old_foot).dot(Vector3.RIGHT)<1.64:
				await Kit.steps(self,1)
			_step_in_until = clock
			await Kit.steps(self,roundi(HZ*0.32))
			_fur_backstep = false
			check((foe.torso.global_position-old_foot).dot(Vector3.RIGHT)>0.96,"room for rising bolt "+id)
		if aq_demo and id=="sound+light":
			if not await _db_soak(foe):
				continue
		if aq_demo and id in ["psychic+blood","light+blood"]:
			foe.set_armor_pieces([])
			await _choose(["barb"])
		if open_first or (setup and id == "life+blood") or (aq_demo and id in ["psychic+blood","light+blood"]):
			# Open a wound with a real blade. A fresh cut from Leech itself
			# must never be the source of its own healing.
			var ci := m.court.caster
			aim_at(m, foe.torso.global_position)
			await draw(m.court, pair_stroke(m, ["barb"], "bolt"), ci.wand_hand())
			if not check(ci.charged() and m.casters[0].charge.ev.spec.subject == "blades", "draw the cutting blade"):
				continue
			aim_at(m, foe.torso.global_position)
			await tap(m.court, ci.wand_hand())
			await Kit.steps(self, HZ)
			var vein := preload("res://scripts/duel/pairs/leech_vine.gd").nearest(foe, foe.torso.global_position)
			if not check(vein != null and foe.alive, "real blade wound before " + id):
				continue
		# Film the prerequisite as input too. There is no pool on dry stone.
		if id == "telekinesis+water":
			var foot := m.wizard(0).f.torso.global_position.slide(UP)
			var water := foot + Vector3(2.35,0.0,0.35)
			aim_at(m,water)
			await draw(m.court,pair_stroke(m,["wave"],"bolt"),m.court.caster.wand_hand())
			if not check(m.court.caster.charged(),"draw Water before lifting it"):
				continue
			aim_at(m,water)
			await tap(m.court,m.court.caster.wand_hand())
			await Kit.steps(self,HZ/2)
			if not check(pairs_of(m).soaked(water),"Water reaches the lane"):
				continue
		_stands = std and ("close" in row or kiln_demo or quill_demo or temper_demo or caliper_demo)
		if row[1] == "rival":
			# He stands still to draw, and the player only looks at him: the picture is the player's own.
			aim_at(m, foe.torso.global_position)
			_drawing = true
			var his: Variant = await rival_casts(m, row[0])
			_drawing = false
			check(his != null, "%s by the rival" % [row[0]])
			_since = 0.0
			_shot += 1
			_due = Array(OS.get_environment("AT").split_floats(",")) if stills != "" else []
			await Kit.steps(self, roundi(float(row[3]) * HZ))
			continue
		await _choose(row[0])
		if quill_demo:
			_quill_stage(id,row,foe,live)
		if temper_demo:
			_temper_stage(row,foe,live)
			# Fuelwood strikes during formation and then becomes physical cover.
			if temper_standard and live.take=="cross" and id=="fire+size":
				live.mid = live.before.slide(UP)+Vector3.LEFT*1.66
		if caliper_demo:
			_temper_stage(row,foe,live)
			if ap_ray:
				live.take = "ray"
			_caliper_stage(id,foe,live)
		if aq_demo and id=="levitation+metal" and live.take!="ray":
			# Clear the wand hand and present the actual backplate to the incoming orb.
			# Back into a Wall only after it has armed, using the ordinary movement axis.
			_vw_turn = true
			aim_at(m,foe.torso.global_position+Vector3.RIGHT*3.0,1)
			await Kit.steps(self,HZ)
		if aq_demo and id=="blood+space":
			await _cn_blood(foe,live)
		if aq_demo and id in ["psychic+time","time+psychic"]:
			await _cj_ink(id,live)
		if aq_demo and id=="space+time" and live.take!="cross":
			# Give the one-second tape a real standing history before the draw.
			await Kit.steps(self,HZ)
		if aq_demo and (id in VW_BENCH or id in ["animation+shadow","animation+beasts","beasts+animation"]):
			await _vw_stock(id,live)
		var before: Variant = pairs_of(m).last if pairs_of(m) != null else null
		aim_at(m, _spot(String(row[2]), foe) if row[2] == "post" else foe.torso.global_position)
		if "injury" in row:
			# The broken arm first, alone in the picture.
			_close_up(m.wizard(0).f, true)
			await Kit.steps(self, roundi(0.7 * HZ))
			close.current = false
			m.court.caster.cam.current = true
		var reversing: bool = (temper_demo or caliper_demo) and live.take=="reverse"
		# A torso crossing has to cut through the robe before a nick can
		# darken. Draw a larger Wall with the same hand and clean release.
		var pen_size := 0.39 if aq_demo and (id in ["shadow+blood","blood+levitation","blood+arcane","blood+gravity","blood+alchemy","blood+animation","blood+chaos"] or (id in CZDA_FILM and (id.begins_with("blood+") or id in ["nature+blood","lightning+blood"]))) and row[1]=="wall" else 0.23
		if aq_demo and id=="space+metal" and row[1]=="wall":
			pen_size = 0.39
		if aq_demo and id=="necromancy+blood" and row[1] in ["wall","beam"]:
			# Draw and pay for a larger edge against the clothed shin or sleeve.
			pen_size = 0.39
		var dp_soil_hand: bool = id=="nature+chaos" and row[1]=="beam" and OS.get_environment("PAIR_SCENE")=="dq_ray"
		var gesture: Stroke = _temper_reverse(row[0]) if reversing else pair_stroke(m, row[0], "bolt" if film_endings else row[1], pen_size)
		if reversing and not check(gesture!=null,"temper clean reverse stroke "+id):
			continue
		if film_endings:
			# Same flick on both takes. Only the release changes.
			gesture.released_at = gesture.times[-1] + (Tuning.f("casting.beam_hold_s") + 0.35 if row[1] == "beam" else 0.33)
		if id=="fire+nature" and row[1]=="burst" and aq_demo:
			var fw_cursor: int = m.casters[0].events.size()
			await draw_wall_grid([m.court.caster],[gesture])
			check(_grid_receipt(m.court.caster,gesture,row[0],0,fw_cursor,"burst"),"fw original burst input "+id)
		elif dp_soil_hand:
			# Send the original sheet once, on its actual physics ticks.
			# Sample the event cursor before payment. Never recast a miss.
			var prior_draws: int = m.casters[0].events.size()
			await draw_wall_grid([m.court.caster],[gesture])
			check(_grid_receipt(m.court.caster,gesture,row[0],0,prior_draws,"beam"),"dpdq original ray input "+id)
		elif row[1]=="wall" and ((id in DRALL_FILM and OS.get_environment("PAIR_SCENE") in ["dr_standard","ds_standard","dt_standard"]) or (id in DPDQ_FILM and OS.get_environment("PAIR_SCENE") in ["dp_standard","dq_standard"]) or (id in DNDO_FILM and OS.get_environment("PAIR_SCENE") in ["dn_standard","do_standard"]) or (id in DLDM_FILM and OS.get_environment("PAIR_SCENE") in ["dl_standard","dm_standard"]) or (id in DJDK_FILM and OS.get_environment("PAIR_SCENE") in ["dj_standard","dk_standard"]) or (id in DHDI_FILM and OS.get_environment("PAIR_SCENE") in ["dh_standard","di_standard"]) or (id in DFDG_FILM and OS.get_environment("PAIR_SCENE") in ["df_standard","dg_standard"]) or (id in DDDE_FILM and OS.get_environment("PAIR_SCENE") in ["dd_standard","de_standard"]) or (id in DBDC_FILM and OS.get_environment("PAIR_SCENE") in ["db_standard","dc_standard"]) or (id in CZDA_FILM and OS.get_environment("PAIR_SCENE") in ["cz_standard","da_standard"]) or (id in CXCY_FILM and OS.get_environment("PAIR_SCENE") in ["cx_standard","cy_standard"]) or (id in CVCW_FILM and OS.get_environment("PAIR_SCENE") in ["cv_standard","cw_standard"]) or (id in CTCU_FILM and OS.get_environment("PAIR_SCENE") in ["ct_standard","cu_standard"]) or (id in CRCS_FILM and OS.get_environment("PAIR_SCENE") in ["cr_standard","cs_standard"]) or (OS.get_environment("PAIR_SCENE")=="au_standard" and id in ["size+chaos","chaos+size"]) or (OS.get_environment("PAIR_SCENE")=="cq_standard" and id=="space+chaos")):
			await draw_wall_grid([m.court.caster],[gesture])
			check(wall_grid_receipt(m.court.caster,gesture,row[0],0),"au original wall input "+id)
		else:
			await draw(m.court, gesture, m.court.caster.wand_hand())
		# Mantles, Bursts and self-centred Novas can leave on release.
		var out: bool = row[1] in ["imbue", "nova", "burst"] and pairs_of(m) != null and is_instance_valid(pairs_of(m).last) and pairs_of(m).last != before and pairs_of(m).last.spec.form == row[1]
		if not check(out or m.court.caster.charged(), "%s %s drawn" % [row[0], row[1]]):
			var r: RecognitionResult = m.casters[0].ctx.last_result
			print("FILM read ", r.ending if r != null else "", " ", r.quality if r != null else -1)
			continue
		if not out:
			if id=="fire+nature" and live.get("fw_rush",false):
				live.entry = true
				live.clear = live.hits.is_empty() and m.court.caster.charged()
				_step_in_until = clock+roundi(HZ*0.30)
			await Kit.steps(self, 24)
			await _clear_shot(String(row[2]), foe)
			if aq_demo and id=="necromancy+metal":
				await _bc_drop_iron(live)
			aim_at(m, mark if remains and row[1] in ["raise", "rune"] else _spot(String(row[2]), foe))
			if std and stills == "":
				get_viewport().disable_3d = false
		if std:
			var receipt: CastEvent = pairs_of(m).last.ev if out else m.casters[0].charge.ev
			var spell: SpellSpec = receipt.spec
			if cover_demo or echo_demo or hour_demo:
				live.receipt = receipt
				if not quill_demo and not temper_demo and not caliper_demo:
					live.wanted = int(pairs_of(m).serial)+1
			if pressure_demo:
				live.pressure_cast = receipt
			if wound_close:
				live.wound_receipt = receipt
				live.wound_seen = false
			if remains:
				live.paid = receipt
				if not check(receipt.stroke != null and (bone == null or bone.state == SolidPieces.REST), "drawn before any stock is spent " + id):
					continue
			if not check(spell.subject+"+"+spell.payload==id and spell.form==row[1] \
					and (receipt.blood_debt > 0.0 or receipt.mana_before > receipt.mana_after) \
					and spell.quality==RecognitionResult.Quality.CLEAN,"clean "+id+" "+String(row[1])):
				m.court.caster.cancel("held")
				continue
		if _cover_profile:
			var target_at := _cover_stage(foe,live,OS.get_environment("PAIR_SCENE")=="cover_gap")
			if not check(target_at.is_finite(),"a physical stone screen and an attached limb"):
				m.court.caster.cancel("held")
				continue
			await Kit.steps(self,3)
			aim_at(m,target_at)
		elif quill_demo or temper_demo or caliper_demo:
			if stills=="":
				get_viewport().disable_3d = false
			if not out:
				var lift := 0.13 if quill_standard and id in ["ice+alchemy","alchemy+ice"] and "close" in row else 0.0
				if temper_demo and id=="alchemy+blades" and "close" in row:
					# Aim over the wand at the cuirass. The actual first surface decides.
					lift = 0.13
				if aq_demo and id=="arcane+psychic" and live.take!="cross":
					await _cv_charge_reply()
					if not (m.inputs[1].charged() and m.casters[0].charge!=null):
						check(false,"both pens must independently hold a drawn spell")
						continue
				if aq_demo and id=="sound+psychic" and live.take=="ray":
					# Run at the caster before the first acoustic front reaches the chest.
					_step_in_until = clock+roundi(1.58*HZ)
					await Kit.steps(self,roundi(0.51*HZ))
				if aq_demo and id=="levitation+arcane" and live.take!="cross":
					# The mine borrows existing speed. Approach with the rival's ordinary input.
					_step_in_until = clock+roundi(HZ*1.09)
					await Kit.steps(self,16)
				if aq_demo and id=="fire+nature" and live.take=="cross":
					var spread := float(live.receipt.spec.radius_m)*1.25+0.78
					var flight: Vector3 = (live.mid-m.wizard(0).tip()).slide(UP)
					var toward := flight.normalized().rotated(UP,asin(clampf(spread/flight.length(),0.0,1.0)))
					aim_at(m,live.mid-toward.cross(UP)*spread)
				elif aq_demo and id=="shadow+necromancy" and live.take=="cross":
					# The first post finds the one cold limb. Aim the near end
					# of the row across the runner's path and keep the camera
					# on that crossing. Only the hunter can claim the ankle.
					var half := maxf(1.91,float(live.receipt.spec.radius_m))
					var lane: Vector3 = (live.mid-m.wizard(0).tip()).slide(UP)
					var along := lane.normalized().rotated(UP,-asin(clampf(half/lane.length(),0.0,1.0)))
					aim_at(m,live.mid+along.cross(UP)*half)
				elif aq_demo and id=="metal+arcane" and live.take in ["wide","close"]:
					aim_at(m,foe.head.global_position + UP*0.125*foe.S)
				elif (ray or aq_demo) and live.has("aim_arm") and is_instance_valid(live.aim_arm):
					aim_at(m,live.aim_arm.global_position)
				else:
					aim_at(m,live.mid if row[1] in ["rune","wall"] else foe.torso.global_position + UP * lift)
		elif kiln_demo:
			_kiln_stage(id,row,foe,live)
			await Kit.steps(self,5)
			aim_at(m,live.mid if live.take=="wall" else foe.torso.global_position+UP*0.13)
		elif echo_close and id == "blades+arcane":
			# Sight the upper breastplate over the wand wrist before release.
			aim_at(m,foe.torso.global_position + UP * 0.16)
		elif hour_close:
			_hour_stage(id,foe,live)
			if portal_close and not _portal_stage(id,foe,live):
				m.court.caster.cancel("held")
				continue
			await Kit.steps(self,5 if portal_close or id in WEATHER or id in FALL or id in GATES else 3)
			if portal_close and id=="blades+space":
				aim_at(m,_portal_sight(foe,live))
			elif id=="earth+space":
				aim_at(m,foe.torso.global_position.slide(UP)+Vector3.LEFT*1.08)
			else:
				aim_at(m,live.foot+UP*1.16 if id=="earth+time" else foe.torso.global_position)
		elif echo_close or (cover_demo and "close" in row):
			aim_at(m,foe.torso.global_position)
		if setup and id == "size+ice":
			var back := foe.torso.global_position.slide(UP) + Vector3.RIGHT * 0.68
			m.court.add_wood_screen(back, PI * 0.5)
			await Kit.steps(self, 5)
			aim_at(m, foe.torso.global_position)
		if pressure_close:
			var lane := (foe.torso.global_position - m.wizard(0).f.torso.global_position).slide(UP).normalized()
			var feet := foe.torso.global_position.slide(UP)
			if id == "ice+arcane":
				m.court.add_wood_screen(feet + lane * 0.72, PI * 0.5)
				await Kit.steps(self, 5)
			if id == "water+arcane":
				# Stage a real second target in the path, without editing either hit.
				CreatureDirector.encounters()
				var director := CreatureDirector.new()
				director.name = "OpenCreatures"
				director.yard = m.court
				director.wizard = m.wizard(0)
				director.caster = m.court.casting
				m.court.add_child(director)
				var rear := director.spawn("alchemy_toad", feet + lane * 1.68 + UP * 0.71)
				if not check(is_instance_valid(rear), "a second target in the lane"):
					continue
				live.rear = rear.get_instance_id()
				await Kit.steps(self, 4)
			aim_at(m, feet + UP * 0.84 if id == "water+arcane" else foe.torso.global_position)
		var fired := _frame
		if "threat" in row:
			_threat(foe)
			await Kit.steps(self, 40)
			aim_at(m, _spot(String(row[2]), foe))
		if out:
			pass
		elif row[1] == "beam":
			# Porter can spend the bone on the very first physics step.
			if ap_ray and id.contains("necromancy"):
				live.stock_ready = live.has("bone") and live.bone.state==SolidPieces.REST
			m.court.caster.press(m.court.caster.wand_hand())
			await get_tree().physics_frame
		else:
			await tap(m.court, m.court.caster.wand_hand())
		_since = 0.0
		_shot += 1
		var star: Fighter = m.wizard(0).f if "self" in row else foe
		_wide = "wide" in row
		if _cover_profile:
			_cover_view(foe,live,true)
		elif kiln_demo and live.take!="wide":
			_kiln_view(foe,live,true)
		elif quill_demo and live.take!="wide":
			_quill_view(id,foe,live,true)
		elif temper_demo and live.take!="wide":
			_temper_view(id,foe,live,true)
		elif caliper_demo and live.take!="wide":
			_caliper_view(id,foe,live,true)
		elif remains:
			_remains_view(star, live, true)
		elif portal_close:
			_portal_view(id,foe,live,true)
		elif hour_close and (id in GATES or id in FALL or id in WEATHER or id in FORGE or id in ["earth+time","time+earth","time+telekinesis","telekinesis+time"]):
			_hour_view(id,foe,true)
		elif "close" in row or "self" in row:
			_close_up(star, true)
		_due = Array(OS.get_environment("AT").split_floats(",")) if stills != "" else []
		var n := roundi(float(row[3]) * HZ)
		var lens_cb := _caliper_monitor(live,foe) if caliper_demo else Callable()
		# The close Waxing edge can reach the target before the ordinary sample.
		# Observe this flight early. Keep the exact same paid release checks.
		var receipt_tick := 1 if (aq_demo or (ap_demo and id=="size+blades")) and live.take=="close" else 6
		# The first crack can emerge on physics tick three. Capture
		# the row before this first stride is traversed.
		if aq_demo and id in ["earth+nature","nature+earth"] and live.take=="cross":
			receipt_tick = 1
		if aq_demo and id in VW_BENCH and row[1]=="bolt":
			receipt_tick = 1
		# A Wisp can settle its paid hit on tick two. Observe the real
		# lift or charge immediately, without lengthening the hold sample.
		var quick_wisp: bool = aq_demo and row[1]=="beam" and (id in ["shadow+levitation","shadow+lightning"] or id in XY_FILM or id in BOTH_FILM)
		if quick_wisp:
			receipt_tick = 2
		var answer := id == "telekinesis+ice" and "close" in row
		var replied := false
		for i in n:
			if hour_close and id=="time+air" and live.notes.has("pressure") and not live.has("challenge"):
				_hour_challenge(foe,live)
			if (cover_demo or echo_demo or hour_demo) and i == receipt_tick:
				var release: Variant = pairs_of(m).last
				var receipt: CastEvent = live.receipt
				var valid: bool = is_instance_valid(release) and release != before and release.is_inside_tree() and release.ev == receipt and release.spec == receipt.spec and release.source == m.wizard(0).f and receipt.stroke != null and receipt.slot == 0 and release.home.room.paid(receipt) and release.cast_id == live.wanted and receipt.get_meta(&"unique_pair",-1) == live.wanted
				check(valid, ("hour release " if hour_demo else ("echo release " if echo_demo else "cover release "))+id+" "+row[1])
				if valid and kiln_demo:
					_kiln_release(id,release,live)
				if valid and quill_demo:
					_quill_release(id,release,live)
				if valid and temper_demo:
					_temper_release(id,release,live)
				if valid and caliper_demo:
					_caliper_release(id,release,live)
				if valid and hour_close and id=="earth+necromancy":
					if check(release.thrown.size()==1 and release.heart==release.thrown[0],"forge one stone in flight"):
						live.rock = release.thrown[0]
				if valid and _cover_profile:
					if check(release.thrown.size()==1,"one paid stone left the hand"):
						live.rock = release.thrown[0]
			if portal_close:
				_portal_frame(id,live,foe)
			if hour_close and id in GATES and i>=6:
				_gates_frame(id,live,foe)
			if hour_close and id in FALL and i>=6:
				_fall_frame(id,live,foe)
			if hour_close and id in WEATHER and i>=6:
				_weather_frame(id,live,foe)
			if hour_close and id in FORGE and i>=6:
				_forge_frame(id,live,foe)
			if kiln_demo and live.take=="wall" and i==roundi(0.67*HZ) and not live.notes.has("pressure"):
				_step_in_until = clock+roundi(0.88*HZ)
			if quill_demo:
				_quill_frame(id,foe,live,i)
				if id=="alchemy+air" and live.take=="close" and i==roundi(HZ*0.82):
					await _quill_wind(foe,live)
			if temper_demo:
				_temper_frame(id,foe,live,i)
			if caliper_demo:
				if quick_wisp:
					live.observe_hold = i>=6
				_caliper_frame(id,foe,live)
			if pressure_demo and i == 6:
				# A new field for each angle means no earlier cast can satisfy this.
				var active: Variant = pairs_of(m).last
				check(is_instance_valid(active) and active != before and active.ev == live.pressure_cast and active.is_inside_tree(),
					"live cast " + id + " " + row[1])
			if answer and not replied and not m.casters[1]._twist_direction().is_zero_approx():
				replied = true
				_cast_back()
			if "shot" in row and i == 96 and not setup:
				_shoot(foe)
			if "bolt_away" in row and i in range(130, 150):
				# He bolts for the wall.
				for p: VoxelPart in foe.parts:
					if is_instance_valid(p) and not p.freeze:
						p.linear_velocity.x = maxf(p.linear_velocity.x, 6.0)
			if row[1] == "beam" and i < 200:
				# The bench has already hit. Follow the exposed head above its new
				# barricade with the original held wand. Collision still decides.
				if aq_demo and id=="animation+nature" and live.take=="ray" and live.notes.has("hedge") and is_instance_valid(foe.head):
					# Follow above the newly solid gate. If blocked, jump with the
					# ordinary controller. A blocked sample stays a miss.
					var hedge_body: Node = live.get("actor")
					if is_instance_valid(hedge_body) and not live.has("hedge_jump") and is_instance_valid(hedge_body.gate):
						var intercept: Dictionary = _film_stream(hedge_body).get("hit",{})
						if intercept.get("collider")==hedge_body.gate:
							live.hedge_jump = i
							m.inputs[0].jump()
					aim_at(m,foe.head.global_position+UP*foe.head.half_ext.y*0.52)
				elif aq_demo and id=="illusion+earth" and live.take=="ray" and live.notes.has("solid") and is_instance_valid(foe.head):
					# Follow the exposed face above the real cover.
					aim_at(m,foe.head.global_position+UP*foe.head.half_ext.y*0.38)
				elif aq_demo and id=="arcane+animation" and live.take=="ray" and live.notes.has("protect") and is_instance_valid(live.get("actor")):
					var keeper: Node = live.actor
					var screen: Object = _film_stream(keeper).get("hit",{}).get("collider")
					if is_instance_valid(screen) and screen==keeper.port and i>=int(live.get("next_leap",0)):
						# The summoned shield is solid. Follow the exposed head over it with the held wand.
						m.inputs[0].jump()
						live.next_leap = i+100
					aim_at(m,foe.head.global_position+UP*foe.head.half_ext.y*0.52)
				elif aq_demo and id=="ice+animation" and live.take=="ray" and live.notes.has("latched") and live.notes.get("pierced")==foe.torso and is_instance_valid(foe.head):
					# The cuff is solid. Keep the original wand held and sight the
					# exposed head above it. Never grant contact through the latch.
					aim_at(m,foe.head.global_position+UP*foe.head.half_ext.y*0.38)
				elif aq_demo and id=="metal+beasts" and live.take=="ray" and live.notes.has("mite") and is_instance_valid(foe.head):
					# Leave the lodged mite in place and sweep above its solid shell.
					aim_at(m,foe.head.global_position+UP*foe.head.half_ext.y*0.52)
				elif aq_demo and id in ["animation+size","animation+beasts"] and live.take=="ray" and live.notes.has("barricade") and is_instance_valid(foe.head):
					if not live.has("bench_screen") and is_instance_valid(live.get("actor")):
						var bench: Node = live.actor
						var bench_hit: Dictionary = _film_stream(bench).get("hit", {})
						if is_instance_valid(bench.gate) and bench_hit.get("collider")==bench.gate:
							live["bench_screen"] = true
							# Jump with the ordinary controller when our own new
							# cover intercepts the beam. Keep aiming by hand.
							m.inputs[0].jump()
							print("VW_BENCH_SCREEN frame=", _frame, " hit=", bench_hit.at, " head=", foe.head.global_position)
					aim_at(m,foe.head.global_position+UP*foe.head.half_ext.y*0.82)
				elif aq_demo and id in ["necromancy+levitation","necromancy+metal","blood+necromancy","arcane+necromancy","necromancy+time","time+necromancy","time+chaos","necromancy+gravity","gravity+necromancy","necromancy+illusion","necromancy+animation","animation+necromancy"] and live.take=="ray" and live.notes.has("risen") and is_instance_valid(live.get("actor")):
					var target_bc := _bc_guard_sight(foe,live)
					if id in ["arcane+necromancy","necromancy+animation"]:
						# If the rising guard catches the Ray, jump and sight
						# over the occupied lane with the same held wand.
						var holder: Node = live.actor
						var obstacle: Object = _film_stream(holder).get("hit",{}).get("collider")
						if not live.has("ivory_jump") and is_instance_valid(obstacle) and obstacle in holder.guards:
							live.ivory_jump = true
							m.inputs[0].jump()
						if live.has("ivory_jump") and is_instance_valid(foe.head) and holder.sees(m.wizard(0).tip(),foe.head.global_position+UP*foe.head.half_ext.y*0.68):
							target_bc = foe.head.global_position+UP*foe.head.half_ext.y*0.68
					aim_at(m,target_bc)
				else:
					aim_at(m, live.aim_arm.global_position if (ray or aq_demo) and live.has("aim_arm") and is_instance_valid(live.aim_arm) else foe.torso.global_position)
			elif row[1] == "beam" and i == 200:
				var holding: bool = ap_ray and is_instance_valid(live.get("actor")) and _ap_jet(live.actor,live)
				m.court.caster.unpress(m.court.caster.wand_hand())
				if ap_ray:
					live.hold.released = holding and live.receipt.held_fn.is_valid() and not live.receipt.held_fn.call()
			elif row[1] != "beam" and i >= 8 and i < 44 and not ("still" in row):
				# He looks a little past his man, so that his own hat does not hide what he has done.
				m.court.caster.cam.yaw += deg_to_rad(10.0 if std else 7.0) / 36.0
			if _cover_profile:
				_cover_view(foe,live,false)
			elif kiln_demo and live.take!="wide":
				_kiln_view(foe,live,false)
			elif quill_demo and live.take!="wide":
				_quill_view(id,foe,live,false)
			elif temper_demo and live.take!="wide":
				_temper_view(id,foe,live,false)
			elif caliper_demo and live.take!="wide":
				_caliper_view(id,foe,live,false)
			elif remains:
				if (id == "fire+necromancy" or id in SHARD_TAKES) and not live.has("embedded"):
					var material := "bone_splinter" if id == "fire+necromancy" else "ice_shard"
					for piece: SolidPieces.Piece in m.court.solid.lodged_on(foe):
						if piece.mat == material and piece.cast == live.get("summon_cast", -1):
							if not live.has("embedded") or piece.size_m > live.embedded.size_m:
								live.embedded = piece
					if live.has("embedded"):
						var pin: SolidPieces.Piece = live.embedded
						live.detail = OS.get_environment("PAIR_DETAIL") == "shards"
						print("FILM embedded ", _frame, " ", pin.part.part_name, " ", pin.pos, " ", close.unproject_position(pin.pos))
				_remains_view(star, live, false)
			elif portal_close:
				_portal_view(id,foe,live,false)
			elif hour_close and (id in GATES or id in FALL or id in WEATHER or id in FORGE or id in ["earth+time","time+earth","time+telekinesis","telekinesis+time"]):
				_hour_view(id,foe,false)
			elif close.current:
				_close_up(star, false)
			await get_tree().physics_frame
		if cover_demo and "close" in row:
			_cover_validate(id,live,foe)
		if kiln_demo:
			_kiln_validate(id,live,foe)
		if quill_demo:
			_quill_validate(id,foe,live)
		if temper_demo:
			_temper_validate(id,foe,live)
		if aq_demo:
			_aq_report(id,foe,live,lens_cb)
		elif ap_demo:
			_ap_report(id,foe,live,lens_cb)
		elif caliper_demo:
			_caliper_report(id,live,lens_cb)
			_caliper_validate(id,foe,live)
		if echo_close:
			_echo_validate(id,live,foe)
		if portal_close:
			_portal_validate(id,live,foe)
		elif hour_close:
			_hour_validate(id,live,foe)
		if pressure_close:
			print("FILM pressure ", id, " ", _frame, " ", observed.keys())
			check(live.get("contact", false), "rival contact " + id + " " + PRESSURE[id])
			if id == "water+arcane":
				check(live.get("second", false), "the same jet hits the toad behind the rival")
			live.erase("pressure_cast")
		if wound_close:
			print("FILM wound ", id, " ", observed.keys())
			check(live.get("wound_seen", false), "rival wound " + id + " " + WOUND_SHOTS[id])
			live.erase("wound_receipt")
		if remains:
			print("FILM remains ", id, " ", observed.keys())
			# A direct bone spear and a ground seam operate on the rival himself.
			var direct := id in SHARD_TAKES or id in ["necromancy+telekinesis", "blades+necromancy"]
			check(live.has("receipt") and live.receipt == live.paid and (bone == null or bone.state == SolidPieces.GONE),
				("direct contact from this drawing " if direct else "registered summon from this drawing ") + id)
			var hit: String = plan.payoff
			var contact := false
			if id in REMAINS_V:
				contact = _film_v_seen(id, observed, live, foe)
			elif hit == "scattered":
				contact = int(observed.get(hit, 0)) > 0 and observed.get("splinter") == foe and live.has("embedded")
			elif id in SHARD_TAKES:
				contact = observed.get(hit) == foe and live.has("embedded")
			elif hit == "kickback":
				contact = observed.has(hit) and observed.get("punch") == foe and (observed[hit].axis as Vector3).dot(observed[hit].v) < 0.0
			else:
				contact = observed.get(hit) == foe
			check(contact, "rival sees " + hit)
		if iron_demo:
			print("FILM impact ", id, " ", row[1], " ", observed.keys())
		if answer:
			check(replied and not _drawing, "the rival had time to answer the twist")
		if setup:
			var wanted: String = {"life+blood": "drank", "size+ice": "pinned", "lightning+water": "wet_step"}[id]
			print("FILM observed ", id, " ", observed.keys())
			check(observed.has(wanted), "example shows " + wanted)
		if setup and OS.get_environment("PAIR_NOTES") == "1":
			var book := preload("res://scripts/ordan/book/book_view.gd").new()
			add_child(book)
			await frames(3)
			var notes := preload("res://scripts/ordan/book/grimoire.gd").observations(book.rows[book.active])
			print("FILM notes ", id, " ", notes, " page ", book.rows[book.active].get("key"))
			check(notes == [{"life+blood": "leech_flow", "size+ice": "icicle_pin", "lightning+water": "pulse_step"}[id]], "page earned " + id)
			print("FILM spread ", _frame)
			await frames(290)
			book.queue_free()
			await frames(3)
		if single >= 0 and id in MATERIAL_SHOTS:
			print("FILM material ", id, " ", observed.keys())
			check(observed.has("lifted") and (row[1] != "wall" or observed.has("barricade")), "real material " + id + " " + row[1])
		print("FILM take ", _shot, " ", began, " ", fired, " ", _frame)
		var c: Variant = null
		for x: Variant in pairs_of(m).casts if pairs_of(m) != null else []:
			if is_instance_valid(x):
				c = x
				var g: Variant = x.get("roots")
				if g is Array:
					print("FILM told ", x.name, " ", x.spec.form, " ", x.told.keys(), " roots ", g.size())
					continue
				print("FILM told ", x.name, " ", x.spec.form, " ", x.told.keys(), " ", x.told.get("gripped", x.told.get("lodged", "")), " nodes ", g.pos.size() if g != null else 0, " char ", Array(g.state).filter(func(q): return q >= 2).size() if g != null else 0)


## Stage the room before the pen moves. Nothing here calls a spell or creates the outcome.
func _film_v_stage(id: String, foe: Fighter, live: Dictionary) -> void:
	var foot := foe.torso.global_position.slide(UP)
	match id:
		"ice+necromancy":
			# The same bloodless, detached stock as test_pairs_frozen_dead. Loose bone does not qualify.
			var part: VoxelPart = foe.by_name.forearmL
			var keep := PackedInt32Array()
			for i in part.fx.size():
				if part.alive[i] and part.fy[i] <= 3:
					keep.append(i)
			foe.sever(part, {"removed": [], "severed": []}, keep, true)
			part.freeze = true
			part.global_position = foot + Vector3.LEFT * 2.27 + UP * 0.24
			live.stock = part
			check(part.severed and not part.has_meta(&"ossuary_spent"), "frozen relic has real unspent material")
		"necromancy+telekinesis":
			# Visible physical cover instead of the test's invisible wall.
			live.screen = m.court.add_wood_screen(foot + Vector3.RIGHT * 1.84, PI * 0.5)
			live.blows = []
			await Kit.steps(self, 4)
		"necromancy+blades":
			# Prior fracture as in test_pairs_bone_carrier. The actor must land its own aimed blow.
			live.leg = foe.by_name.shinR
			foe._fracture(live.leg, Vector3.ZERO, 13.0, {}, 1)
			await Kit.steps(self, HZ / 3)
			check(live.leg.fracture == 1 and not live.leg.severed, "carrier starts with a cracked attached shin")
		"blades+necromancy":
			live.legs = RuneTrap.shins_of(foe)
			live.numb = {}


## Read transient effects when they are applied. The seams will be gone by the end.
func _film_v_event(c: Node, what: String, live: Dictionary) -> void:
	var foe := m.wizard(1).f
	match what:
		"frozen":
			live.printed = live.stock.has_meta(&"ossuary_spent") and not c.statues[0].print.is_empty()
		"slick":
			live.slick = c.ice != null
		"pin":
			live.pins = int(live.get("pins", 0)) + 1
			live.pinned = c.told.pin == foe and foe.state == "down"
		"crash":
			live.receipt = c.ev
			live.wall = c.catch_.wall_body == live.screen
		"crawler":
			live.crawling = c.told.crawler == live.leg and live.leg.has_meta(&"ossuary_spent")
			live.actor = live.leg
		"numb":
			var p: VoxelPart = c.told.numb
			if p in live.legs and p.fighter == foe and p.get_meta(&"dead_cut_owner", -1) == c.cast_id:
				live.receipt = c.ev
				live.numb[p] = p.function() <= Tuning.f("combo.necrotic.strength_mult") + 0.001 and p.bleed <= 0.001
	if what in ["pin", "slick", "stood", "crash", "taken", "crawler", "numb"]:
		print("FILM contact ", _pair_id, " ", _frame, " ", what)


func _film_v_seen(id: String, seen: Dictionary, live: Dictionary, foe: Fighter) -> bool:
	match id:
		"ice+necromancy":
			return live.get("printed", false) and seen.has("glide") and seen.has("tipping") and seen.get("weight") == foe \
				and live.get("pinned", false) and live.pins == 1 and seen.has("freed")
		"necromancy+ice":
			return seen.get("swing") == foe and seen.has("slick") and live.get("slick", false)
		"telekinesis+necromancy":
			return live.get("pinned", false) and live.pins == 1 and seen.has("released") and seen.has("stood") and foe.state != "down"
		"necromancy+telekinesis":
			return seen.get("hug") == foe and seen.has("thrown") and live.get("wall", false) and seen.has("bone") \
				and seen.bone.cls == "bone" and live.blows == ["necromancy", "telekinesis"]
		"necromancy+blades":
			return seen.get("aimed") == live.leg and seen.get("qualified") == live.leg and seen.get("edge") == live.leg \
				and seen.get("taken") == live.leg and live.leg.severed and live.get("crawling", false)
		"blades+necromancy":
			if live.legs.size() != 2 or live.numb.size() != 2:
				return false
			for p: VoxelPart in live.legs:
				if not live.numb.get(p, false) or p.has_meta(&"dead_cut_k"):
					return false
			return true
	return false


## Follow the actual walker and the victim, leaving the heading fixed during a fall.
## The south wall is at z=8. The columns at z=3.5 stay behind both subjects.
func _remains_view(foe: Fighter, live: Dictionary, cut: bool) -> void:
	var at := foe.torso.global_position
	# Slingbone can lift a full wizard above the walker. Keep room for the
	# arc and recovery even when the walker changes to a standing pose.
	at.y = clampf(at.y, 1.37, 2.55) if live.has("airborne") else clampf(at.y, 0.76, 1.03)
	var other := at
	if is_instance_valid(live.get("actor")):
		other = live.actor.global_position + UP * 0.94
	if live.has("screen"):
		other = live.screen.global_position + UP
	elif live.has("legs"):
		at.y = 0.54
		other = at
	elif live.has("crawling"):
		other.y -= 0.68
	var centre := at.lerp(other, 0.5)
	var from := centre + Vector3(-0.46, 1.04, 2.63)
	from.z = minf(7.54, from.z)
	var view := Transform3D(Basis.IDENTITY, from).looking_at(centre, UP)
	var lens := clampf(51.0 + (at.distance_to(other) - 1.8) * 7.1, 51.0, 78.0)
	if live.has("legs"):
		lens = 34.0
	elif live.has("airborne"):
		lens = 78.0
	if live.get("detail", false):
		var p: SolidPieces.Piece = live.embedded
		if p.state == SolidPieces.LODGED:
			var place := m.court.solid.world_xform(p)
			if not live.has("angle"):
				var out := place.basis.z
				var side := out.cross(UP)
				if side.dot(Vector3.BACK) < 0.0:
					side = -side
				live.angle = (out * 0.71 + side * 0.84 + UP * 0.15).normalized()
			if p.mat == "ice_shard":
				var axis := place.basis.z
				var rot := axis.cross(UP)
				if rot.dot(live.angle) < 0.0:
					rot = -rot
				var target := (axis * 0.81 + rot * 0.85 + UP * 0.34).normalized()
				live.angle = (live.angle as Vector3).lerp(target, 0.1).normalized()
			var eye: Vector3 = place.origin + live.angle * 1.37
			eye.y = maxf(eye.y, 0.21)
			view = Transform3D(Basis.IDENTITY, eye).looking_at(place.origin, UP)
			lens = 28.0
			if p.mat == "ice_shard":
				close.global_transform = close.global_transform.interpolate_with(view, 0.12)
				close.fov = lerpf(close.fov, 44.0 if p.lodge_age < 0.7 else 31.0, 0.1)
				return
		elif not live.has("free"):
			live.free = true
			print("FILM detached ", _frame, " ", p.state_name())
	close.global_transform = view if cut else close.global_transform.interpolate_with(view, 0.06)
	close.fov = lens if cut else lerpf(close.fov, lens, 0.06)
	close.current = true


## Keep the camera running while the opponent draws his own Fire Bolt.
func _cast_back() -> void:
	_drawing = true
	var before: CastEvent = m.casters[1].last_event
	await rival_casts(m, ["M"])
	_drawing = false
	var ev: CastEvent = m.casters[1].last_event
	var w := m.wizard(1)
	var front := Vector3(sin(w.face_yaw), 0, cos(w.face_yaw))
	check(ev != null and ev != before and ev.spec.subject == "fire" and ev.spec.form == "bolt"
		and ev.mana_before > ev.mana_after and ev.aim_dir.dot(front) < -0.9
		and (ev.tip - w.f.torso.global_position).dot(front) < 0.0, "rival fires over his own shoulder")


## The rival's plain stone at the player's chest: what does the wall between them do with it?
func _shoot(foe: Fighter) -> void:
	# (past his shoulder: what gets through the wall shall not cover the picture, nor take his hat)
	var to := m.wizard(0).f.torso.global_position + (Vector3(0, 0.1, 1.1) if casts_std else Vector3.ZERO)
	var from := foe.torso.global_position + (to - foe.torso.global_position).slide(UP).normalized() * 0.7 + UP * 0.2
	SpellPhysics.bolt({"school": "earth", "from": from, "to": to, "size": 1, "charge": 1.0, "cast": 9500 + _shot, "speed": 13.0, "J": 24.0, "caster": foe})


## A great ball of fire comes down on the spot where the ally stands.
func _threat(ally: Fighter) -> void:
	var at := Vector3(ally.torso.global_position.x, 0.1, ally.torso.global_position.z)
	SpellPhysics.bolt({"school": "fire", "from": at + Vector3(1.6, 6.4, -2.6), "to": at, "size": 2, "charge": 1.0, "cast": 9300 + _shot, "speed": 5.2})


## The lab reads the two chosen symbols. The film changes books between spells the way the desk does.
func _close_up(foe: Fighter, cut: bool) -> void:
	if not is_instance_valid(foe.torso):
		return
	var at := foe.torso.global_position
	var other: Fighter = m.wizard(0).f if foe != m.wizard(0).f else m.wizard(1).f
	var to := (other.torso.global_position - at).slide(UP).normalized()
	var own := foe == m.wizard(0).f
	# In the east lane the north pillar can hide the torso even when
	# the centre ray clears its edge. Stay on the open south walkway.
	if OS.get_environment("PAIR_SCENE") in ["echo", "hour", "forge", "weather", "fall", "gates"] and not own:
		var eye := Vector3(at.x - 2.32, at.y + 0.94, minf(7.55, at.z + 2.48))
		var view := Transform3D(Basis.IDENTITY, eye).looking_at(at + UP * 0.08, UP)
		close.global_transform = view if cut else close.global_transform.interpolate_with(view, 0.055)
		close.fov = 46.0
		close.current = true
		return
	if cut and own:
		_side = -1.0     # (his hurt arm is the left)
	elif cut:
		_side = 1.0
		for x: float in [1.0, -1.0]:
			var q := PhysicsRayQueryParameters3D.create(at, at + to * 1.3 + to.cross(UP) * 3.3 * x + UP * 0.3, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
			if m.court.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				_side = x
				break
	var from := at + to * (1.9 if own else (0.7 if _wide else 1.3)) + to.cross(UP) * (1.6 if own else (4.4 if _wide else 3.3)) * _side + UP * 0.55     # (beside the flight, not in it)
	close.global_position = from if cut else close.global_position.lerp(from, 0.02)
	close.look_at(at + UP * 0.02 + to * (1.0 if _wide else 0.0))
	close.current = true


func _choose(symbols: Array) -> void:
	var desk: Variant = m.court.get_node_or_null("SchoolPicker")
	if desk == null or desk._choices == symbols:
		return
	desk._choices = symbols.duplicate()
	desk._apply()
	await Kit.steps(self, 4)


## A player does not shoot into a table. He waits a moment for the man to walk out from behind it.
func _clear_shot(where: String, foe: Fighter) -> void:
	if where not in ["head", "now", "lead", "arm"]:
		return
	for i in 110:
		var from: Vector3 = m.wizard(0).tip()
		var q := PhysicsRayQueryParameters3D.create(from, _spot(where, foe), VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
		q.hit_from_inside = true
		var side := from.direction_to(_spot(where, foe)).cross(UP) * (0.3 if not SpellHits.teammate(0, foe) else 0.65)     # (a friend must fit through, not only the shot)
		var open := true
		for k in [-1.0, 1.0]:
			for y in [-0.25, 0.1]:
				q.from = from + side * k
				q.to = _spot(where, foe) + side * k + UP * y
				open = open and m.court.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
		if open:
			return
		aim_at(m, _spot(where, foe))
		await Kit.steps(self, 1)


func _spot(where: String, foe: Fighter) -> Vector3:
	var a := m.wizard(0).f.torso.global_position
	var at := foe.torso.global_position
	match where:
		"foe":
			# A player leads a walking man.
			return at + (foe.torso.linear_velocity.slide(UP) * 1.1).limit_length(2.0)
		"gem": return Vector3(lerpf(a.x, at.x, 0.72), 1.05, at.z)
		"head": return at + UP * 0.25 + (foe.torso.linear_velocity.slide(UP) * 0.38).limit_length(0.8)
		"lead": return at + UP * 0.12 + (foe.torso.linear_velocity.slide(UP) * 0.42).limit_length(0.9)
		"arm":   # (the arm without the wand)
			return (foe.by_name["forearmL"] as VoxelPart).global_position + (foe.torso.linear_velocity.slide(UP) * 0.42).limit_length(0.9)
		"now": return at    # (light needs no lead)
		"wood": return Vector3(3.3, 0.7, -1.7)   # (the reading table)
		"table": return Vector3(-2.2, 0.0, -2.6)
		"hedge":
			for x: Variant in pairs_of(m).casts:
				if is_instance_valid(x) and x.spec.form == "wall":
					return x.posts[x.posts.size() / 2].foot + UP * 1.5
			return at
		"cord":
			var c: Variant = null
			for x in pairs_of(m).casts:
				if is_instance_valid(x) and x.spec.form == "tether" and x.base != null:
					c = x
			return c.base.at() if c != null else at
		"post": return Vector3(3.0, 1.0, -3.4)
		"near": return Vector3(at.x - 1.0, 0.0, at.z)
		"ahead": return Vector3(lerpf(a.x, at.x, 0.72), 0.0, at.z)
	return at


# Observe the actual cast and the queued event before physics drains it.
# All close angles have a new court. A departure alone is insufficient.
func _cover_watch(id: String,live: Dictionary) -> void:
	live.hits = []
	live.notes = {}
	var rival := m.wizard(1).f
	pairs_of(m).said.connect(func(c: Node,what: String) -> void:
		if c.ev!=live.get("receipt") or c.cast_id!=live.get("wanted",-1) or c.source!=m.wizard(0).f or c.spec.subject+"+"+c.spec.payload!=id:
			return
		live.notes[what] = c.told[what]
		if what!="paid_off" or c.told[what]!=rival or not c.struck.has(rival.get_instance_id()):
			return
		for row: Dictionary in m.court.hits._q:
			if row.f==rival and row.get("cast",-1)==c.cast_id and row.ev.get_meta(&"pair","")==id and row.ev.caster_id==c.source.slot:
				live.queued = row.ev
				live.part = row.part)
	m.court.hits.landed.connect(func(h: HitEvent,who: Fighter,limb: VoxelPart,_res: Dictionary) -> void:
		if who==rival and h.get_meta(&"pair","")==id and h.caster_id==m.wizard(0).f.slot:
			live.hits.append({"event":h,"limb":limb}))
	m.court.solid.contacted.connect(func(p: SolidPieces.Piece,hit: Dictionary) -> void:
		if live.has("screen") and p==live.get("rock") and p.caster==m.wizard(0).f and p.cast==live.wanted and hit.get("first",false) and SolidPieces.breakable_of(hit.get("collider"))==live.screen:
			live.masonry = p.get_instance_id())


func _cover_edge(f: Fighter) -> Vector3:
	var near := Vector3.INF
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or p.alive_count <= 0:
			continue
		if p.global_position.y <= 0.33:
			continue
		# The extreme X and the centre Y/Z of a rotated limb need not
		# lie on the same face. Use a point that belongs to the limb.
		var local_box := AABB(-p.half_ext, p.half_ext * 2.0)
		for i in 8:
			var corner := p.to_global(local_box.get_endpoint(i))
			if corner.x < near.x:
				near = corner
	return near


func _cover_stage(foe: Fighter,live: Dictionary,gap: bool,base := Vector3.INF) -> Vector3:
	var edge := base+UP*1.16 if base.is_finite() else _cover_edge(foe)
	if not edge.is_finite():
		return Vector3.INF
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.42,2.46,2.68)
	var foot := base if base.is_finite() else Vector3(edge.x-(0.93 if gap else 0.084)-0.21,0.0,edge.z)
	var slab := Breakable.make(m.court,"ac_low_wall","stone",foot,0.0,shape,UP*1.23,[],{},false,2.0)
	slab.has_chunk_model = false
	# Cladding is local to the real body. It occupies the same footprint.
	# No visual proxy for a blow, spell, flash, dust or target.
	var skin := VoxelShape.new()
	slab.add_child(skin)
	var cells := []
	var shale := [Color("595769"),Color("767083"),Color("847e8a"),Color("686475")]
	for j in 12:
		for i in 2:
			for k in 13:
				var band := j in [0,11] or k in [0,12]
				var tone: Color = shale[(int((k+j%2)/2)+j*3+i)%4]
				if band:
					tone = Color("afa190") if j in [0,11] else Color("958579")
				elif j in [2,9] and k in [2,10]:
					tone = Color("b78b54")
				var cell := Vector3((i-0.5)*0.21,(j+0.5)*0.205,(k-6)*2.68/13.0)
				cells.append(VoxelShape.cube(cell,0.205,tone,0.0,0.81))
	skin.set_cubes(cells)
	live.skin = skin
	live.screen = slab
	live.foot = foot
	live.gap = gap
	print("FILM stone ",foot," edge ",edge," gap control ",gap)
	return foot+UP*clampf(edge.y,0.58,1.69)


func _cover_view(foe: Fighter,live: Dictionary,cut: bool) -> void:
	var target := foe.torso.global_position
	var base: Vector3 = live.foot
	var centre := Vector3(lerpf(base.x,target.x,0.46),1.19,lerpf(base.z,target.z,0.48))
	# Look down the edge from the rear so the torso and the thickness
	# share the picture. Stay inside the courtyard's southern boundary.
	var eye := Vector3(base.x+0.91,1.83,minf(7.53,centre.z+3.36))
	var view := Transform3D(Basis.IDENTITY,eye).looking_at(centre,UP)
	close.global_transform = view if cut else close.global_transform.interpolate_with(view,0.05)
	close.fov = 48.0
	close.current = true


func _cover_validate(id: String,live: Dictionary,foe: Fighter) -> void:
	var notes: Dictionary = live.notes
	var hits: Array = live.hits
	print("FILM cover ",id," serial ",live.wanted," hits ",hits.size()," events ",notes.keys())
	if _cover_profile:
		var slab: Breakable = live.screen
		var skin: VoxelShape = live.skin
		var real: bool = is_instance_valid(slab) and not slab.broken and slab.hp>0.0 and slab.hp<slab.hp_max and slab.collision_layer!=0 and is_instance_valid(skin) and skin.get_parent()==slab and skin.is_visible_in_tree() and skin.matter_count>0
		check(real and notes.has("rang") and live.has("masonry"),"the paid stone rang the visible standing screen")
		if live.gap:
			check(hits.is_empty() and not live.has("queued") and not notes.has("through") and not notes.has("paid_off"),"a real step back stops the transfer")
			return
	if not check(hits.size()==1 and live.has("queued") and live.has("part") and notes.get("paid_off")==foe,"cover body "+id):
		return
	var event: HitEvent = hits[0].event
	var p: VoxelPart = hits[0].limb
	check(event==live.queued and event.momentum()>0.0 and is_instance_valid(p) and p==live.part and p.fighter==foe,"the paid hit landed on its original body part "+id)
	match id:
		"earth+arcane":
			check(notes.get("through")==p and notes.get("hammer")==p and not event.can_sever,"the back face passed one blunt blow to the leaning limb")
		"arcane+earth":
			check(notes.get("thud")==p,"the bound stone hit the rival")
		"air+arcane","arcane+air":
			check(notes.get("pressure")==foe.get_instance_id(),"the travelling front reached the rival "+id)
		"telekinesis+arcane","arcane+telekinesis":
			check(notes.get("hit")==p,"the physical force hit the rival "+id)
	# A receipt or a generic push alone cannot tell the two orders apart.
	var target := foe.get_instance_id()
	match id:
		"arcane+earth":
			check(notes.has("whole"), "a real boulder outlives the impact")
		"air+arcane":
			check(notes.get("arrived") == target, "the same rival completed the measured stride")
		"arcane+air":
			check(notes.get("fall") == target, "the stream knocked the same rival down")
		"telekinesis+arcane":
			check(notes.has("parked"), "a solid cube found space at contact")
		"arcane+telekinesis":
			check(notes.get("dropped") == m.wizard(1)._wand and notes.has("recovered"), "the rival lost and recovered the same wand")


# Bind the paid cast to its queued hit objects before resolution. The same
# receipt can legitimately produce a second blow on the next clock tick.
func _echo_watch(id: String,live: Dictionary) -> void:
	var rival := m.wizard(1).f
	live.hits = []
	live.notes = {}
	live.at = {}
	live.queue = {}
	live.cells = {}
	if id in ["blades+arcane","arcane+blades"]:
		rival.set_armor_pieces(["lorica","manica","greaves"])
		for part: VoxelPart in rival.parts:
			live.cells[part.part_name] = int(rival.armor_cells([part.part_name]).on)
		check(live.cells.get("torso",0)>0 and live.cells.get("shinR",0)>0 and live.cells.get("forearmR",0)>0,"echo equipped "+id)
	pairs_of(m).said.connect(func(c: Node,what: String) -> void:
		if c.cast_id!=live.get("wanted",-1) or c.source!=m.wizard(0).f:
			return
		var exit_child := (id in CP_DEAL or id in DD_CARDS or id in DF_CARDS) and _cp_child(id,c,live.get("receipt"))
		if id in DH_CARDS:
			exit_child = _dh_child(id,c,live.get("receipt"))
		if id in DJ_CARDS or id in DN_CARDS or id in DP_CARDS or id in FW_CARDS:
			exit_child = _cp_child(id,c,live.get("receipt"))
		if id=="chaos+lightning":
			exit_child = _dl_child(c,live.get("receipt"))
		if c.ev!=live.get("receipt") and not exit_child:
			return
		if c.spec.subject+"+"+c.spec.payload!=id and not exit_child and not _au_delegate_note(c,id):
			return
		var value: Variant = c.told[what]
		live.notes[what] = value
		live.at[what] = c.age
		if id=="fire+nature" and c.spec.form=="bolt" and c.ev==live.receipt and c.cast_id==live.wanted and what=="gripped" and value==rival and not c.grips.is_empty():
			live.fw_seed_grip = true
		if id in FW_CHAIR and live.has("fw_chair_events") and c.ev==live.receipt and c.cast_id==live.wanted and c.source==m.wizard(0).f:
			if what in ["woke","caught","crept","board"] and value==live.fw_stock:
				live.fw_chair_events[what] = value
		if id=="gravity+nature" and live.has("dp_windows") and OS.get_environment("PAIR_SCENE") in ["dp_standard","dp_ray"]:
			_fp3_observe(c,rival,live,what)
		if id=="levitation+alchemy" and what=="body_bank" and c.ev==live.receipt:
			# A body bank updates the gate itself. The separate ping note belongs to a projectile intercept.
			live.dj_ring = c.gates.any(func(g: Dictionary) -> bool: return g.has("ping") and g.at.is_finite() and is_equal_approx(float(g.ping),float(c.age)))
		if exit_child and (id in DH_CARDS or id in DJ_CARDS or id in DN_CARDS or id in DP_CARDS or id in FW_CARDS or id=="chaos+lightning"):
			live.at[what] = c.get_parent().age
		# A charging bench can shatter on the very step that lands its attack.
		if id=="animation+gravity" and what=="ram" and live.take in ["wide","close"] and c.ev==live.receipt and c.cast_id==live.wanted and c.source==m.wizard(0).f and c.committed and value==live.dh_bench and is_instance_valid(c.walker):
			var striker: Node = c.walker
			if not striker.dead and striker.pair==c and striker.pilot==c.source and striker.origin_id==value and striker.prints>0 and striker.kg>striker.initial:
				live.dh_ram = {"sent":float(c.age),"origin":int(value),"kg":float(striker.kg),"base":float(striker.initial),"prints":int(striker.prints)}
		if (id=="life+animation" and what=="root_attack") or (id=="alchemy+animation" and what=="hammer"):
			if not live.has("dh_swings"):
				live.dh_swings = []
			if c.ev==live.receipt and c.cast_id==live.wanted and c.source==m.wizard(0).f and value==live.dh_bench:
				for walker: Variant in c.walkers:
					if is_instance_valid(walker) and not walker.dead and walker.origin_id==value and walker.pair==c and walker.pilot==c.source:
						live.dh_swings.append({"sent":float(c.age),"body":walker.get_instance_id(),"pulse":int(walker.pulses)+1})
		if id in DBDC_FILM:
			_db_note(id,c,what,value,live,rival)
		if id in CZDA_FILM:
			_cz_note(id,c,what,value,live,rival)
		if id in CXCY_FILM:
			_cx_note(id,c,what,value,live,rival)
		if id in CVCW_FILM:
			_cv_note(id,c,what,value,live,rival)
		if id in CTCU_FILM:
			_ct_note(id,c,what,value,live,rival)
		if id in CRCS_FILM:
			_cr_note(id,c,what,value,live,rival)
		if id in CPCQ_FILM:
			if exit_child:
				live.at[what] = c.get_parent().age
			_cp_note(id,c,what,value,live,rival)
		if id=="space+animation" and what=="parcel" and not c.walkers.is_empty() and not c.fields.is_empty():
			var courier: Variant = c.walkers.back()
			var parcel_gate: Dictionary = c.fields.back().gate
			if is_instance_valid(courier) and courier.pilot==c.source and courier.pair==c and not courier.dead and courier.origin_id==value and courier.kg>0.0 and courier.items.size()>0 and courier.items[0].id==value and parcel_gate.passes==1:
				if not live.has("cn_shipments"):
					live.cn_shipments = {}
				live.cn_shipments[value] = {"body":courier,"mass":courier.kg,"items":courier.items.size(),"gate":parcel_gate,"where":courier.global_position}
		if id=="levitation+space" and what=="kept_motion" and value==true:
			_cn_frame(id,c,rival,live)
		if id=="shadow+animation" and what=="woken" and value=="hanging" and live.has("hanging"):
			var curtain: Variant = live.hanging
			live.spent_hanging = is_instance_valid(curtain) and curtain.get_instance_id()==live.hanging_id and curtain.get_meta(&"ord_woken_prop",0)==c.get_instance_id() and not c.sheets.is_empty() and c.sheets.back().stock.owner==curtain
		for row: Dictionary in m.court.hits._q:
			if row.f==rival and row.get("cast",-1)==c.cast_id and row.ev.get_meta(&"pair","")==id and row.ev.caster_id==c.source.slot:
				if id in DNDO_FILM and live.has("dn_windows") and not live.dn_windows.has(row.ev) and is_instance_valid(row.part) and row.part.fighter==rival:
					live.dn_windows[row.ev] = {"queued":_dn_vitals(rival,row.part),"limb":row.part}
				if (id in DPDQ_FILM or id in DRALL_FILM) and live.has("dp_windows") and not live.dp_windows.has(row.ev) and is_instance_valid(row.part) and row.part.fighter==rival:
					live.dp_windows[row.ev] = {"queued":_dp_vitals(rival,row.part),"limb":row.part}
				live.queue[row.ev] = row.part
				# A row opens all its warnings in one tick. A later empty
				# tile must not overwrite the earlier receiver's peak.
				if id=="gravity+lightning" and what=="pressure" and value==rival.get_instance_id() and c.ev==live.receipt and row.ev.school=="lightning" and row.ev.kind=="burn" and row.ev.charge_e>0.0 and not row.ev.get_meta(&"current_link",true) and row.ev.velocity.normalized().dot(Vector3.DOWN)>0.99 and not c.fields.is_empty():
					var strike: Dictionary = c.fields.back()
					if c.told.get("peak") in ["hat","wand","body"] and c.told.get("landed")==strike.at and strike.at.is_finite() and strike.strokes.size()==2 and strike.strokes[0][1].is_finite() and is_instance_valid(row.part) and row.part.fighter==rival:
						live.dl_peak = {"event":row.ev,"limb":row.part,"at":strike.at,"peak":c.told.peak}
				if id=="alchemy+chaos" and what=="released_contact" and value=="alchemy+water" and c.ev==live.receipt and row.ev.school=="chaos" and row.get("merged",false):
					# HitQueue combines same-cast vectors on the same limb. The native
					# deposit is not a second landed hit and cannot establish soaking.
					for vessel: Variant in c.plays:
						if not is_instance_valid(vessel) or vessel.cast_id!=c.cast_id or vessel.source!=c.source or vessel.spec.subject+"+"+vessel.spec.payload!=value:
							continue
						for wet: Dictionary in vessel.deposits:
							var other: HitEvent = wet.h
							if wet.f==rival and wet.p==row.part and other.school=="water" and other.get_meta(&"rolled_actor",0)==vessel.get_instance_id() and other.get_meta(&"pair","")==id:
								var combined: Vector3 = row.ev.velocity*row.ev.mass_kg+other.velocity*other.mass_kg
								if combined.distance_to(row.jv)<0.002 and other.momentum()>0.05:
									live.dj_combined = {"blast":row.ev,"part":row.part,"owner":vessel.get_instance_id(),"impulse":combined.length(),"vector":combined,"row":row}
				if id=="chaos+animation" and row.ev.has_meta(&"spinning_source"):
					var player: Variant = pairs_of(m).last
					if not is_instance_valid(player) or player.ev!=live.receipt or player.cast_id!=live.wanted or not is_instance_valid(player.hand) or player.hand.parent_order!=player:
						continue
					var token: int = row.ev.get_meta(&"spinning_source")
					var step: Dictionary = player.hand.clocks.get(token,{})
					if not step.is_empty() and step.school==row.ev.school and step.spent and is_instance_valid(step.b) and player.hand._ours(step.b) and step.b.get_instance_id()==token and step.b.origin_id==live.dj_bench:
						if not live.has("dj_turns"):
							live.dj_turns = {}
						live.dj_turns[row.ev] = Vector2i(int(step.slot),int(step.beat))
		if id in PORTALS:
			_portal_note(id,c,what,value,rival,live)
		elif id in HOUR or id in FORGE or id in WEATHER or id in FALL or id in GATES:
			_hour_note(id,c,what,value,rival,live)
		if id in KILN:
			_kiln_note(id,c,what,value,rival,live)
		if id in QUILL and live.has("take"):
			_quill_note(id,c,what,value,rival,live)
		if id in TEMPER and live.has("take"):
			_temper_note(id,c,what,value,rival,live)
		if live.has("hold") and what=="sustain" and value==rival.get_instance_id():
			live.hold.pulses += 1
		var pressure: bool = what=="pressure" and value==rival.get_instance_id()
		if live.has("xy_timing") and what=="waiting" and value==rival.get_instance_id():
			_step_in_until = -1
		if live.has("xy_timing") and what=="ankle" and typeof(value)==TYPE_INT and value==rival.get_instance_id():
			pressure = true
		var settled: bool = id in ["chaos+levitation","water+animation","animation+water","arcane+size","blood+size","earth+nature","nature+earth","blades+chaos","chaos+blades"] and what=="paid_off" and value==rival
		if (live.has("ap") or live.has("aq")) and (pressure or settled) and not live.has("first_pressure"):
			live.first_pressure = c.get_parent().age if exit_child else c.age
			_step_in_until = -1
		if id in CALIPER and live.has("take"):
			_caliper_note(id,c,what,value,rival,live)
		if what=="dropped" and id=="arcane+blades":
			for node: Node in get_tree().get_nodes_in_group(&"unlaced_plates"):
				if node is RigidBody3D and node.wearer==rival and node.socket==rival.by_name.get(value):
					live.drop = {"part":node.socket,"saved":node.indices.size(),"left":int(rival.armor_cells([value]).on),"shins":int(rival.armor_cells(["shinR","shinL"]).on)}
		if what=="relit" and id=="fire+time":
			live.relit = Fire.is_burning(rival) or ClothLayer.burning(rival)
		if what=="roasted" and id=="time+fire" and value.fighter==rival:
			live.hot = live.get("hot",false) or (c.clockwork.speed(rival)<1.0 and (Fire.is_burning(rival) or ClothLayer.burning(rival)))
		if what=="hit" and id=="water+time":
			live.water_clock = c.clockwork.speed(rival)==1.0 and c.clockwork.rate(live.notes.crown,true)<1.0
		if what=="hit" and id=="time+water":
			live.slow = c.clockwork.speed(rival)<1.0 and c.clockwork.rate(live.notes.bubble,true)<1.0
		if what=="dry" and id=="time+water" and value==rival:
			live.dry = not c.flats.cells.is_empty() and is_instance_valid(Matter.current) and float(Matter.current.read(rival.torso).wet)<=0.01)
	m.court.hits.landed.connect(func(h: HitEvent,who: Fighter,p: VoxelPart,res: Dictionary) -> void:
		if who==rival and h.get_meta(&"pair","")==id and h.caster_id==m.wizard(0).f.slot:
			if live.has("ap") or live.has("aq"):
				# Capture the first approach before a giant can land another blow.
				_kiln_receipt(h,rival,p,live)
				if live.hits.is_empty() and live.queue.get(h)==p:
					live.first_approach = live.get("approach",0.0)
					if live.has("xy_timing"):
						var cast: Node = pairs_of(m).last
						if is_instance_valid(cast) and cast.ev==live.receipt and cast.cast_id==live.wanted and cast.source==m.wizard(0).f:
							live.xy_timing.impact = cast.age
					if id in DRALL_FILM and live.has("xy_timing") and not live.has("first_pressure"):
						live.first_pressure = live.xy_timing.impact
						_step_in_until = -1
					live.original = Knockback.body_mass(rival)
					live.torso_mass = rival.torso.mass
			if id in KILN or ((id in QUILL or id in TEMPER or id in CALIPER) and live.has("take")):
				_kiln_receipt(h,rival,p,live)
				if (id in TEMPER or (id in CALIPER and live.hits.is_empty())) and id.contains("size") and live.queue.get(h)==p:
					live.torso_mass = rival.torso.mass
					live.original = Knockback.body_mass(rival)
					live.weighed = true
			if id=="light+animation" and h.school=="animation" and live.queue.get(h)==p:
				# HitQueue has just called its struck-limb listener. Measure the
				# visible residue at that instant, before the receiver moves.
				var body_contact: Vector3 = res.get("contact_point",Vector3.INF)
				var anchors := 0
				if body_contact.is_finite():
					for residue: Node in pairs_of(m).get_children():
						if residue is DNPhysicalMark and residue.f==rival and residue.origin_part==p and residue.impact_at().distance_to(body_contact)<0.001:
							anchors += 1
				if anchors==1:
					live.dn_kick_mark = {"ev":h,"part":p,"point":[body_contact.x,body_contact.y,body_contact.z]}
			if id in DNDO_FILM and live.has("dn_windows") and live.dn_windows.has(h) and live.dn_windows[h].limb==p:
				live.dn_windows[h].landed = _dn_vitals(rival,p)
			if (id in DPDQ_FILM or id in DRALL_FILM) and live.has("dp_windows") and live.dp_windows.has(h) and live.dp_windows[h].limb==p:
				live.dp_windows[h].landed = _dp_vitals(rival,p)
			live.hits.append({"event":h,"limb":p,"result":res,"queued":live.queue.get(h)==p}))


# Frustum tests at physics frequency describe the simulation only. Sample
# the active lens once per completed render, separately from hit checks.
func _caliper_monitor(live: Dictionary, foe: Fighter) -> Callable:
	live.render = {"lens":0, "victim":0, "carrier":0, "load":0, "last":-1, "first":-1}
	if live.get("aq","") in AU_FILM or live.get("aq","") in BOTH_FILM:
		live.render.merge({"front":0})
	if live.get("aq","")=="space+beasts" or live.get("aq","") in AT_FILM or live.get("aq","") in ["space+illusion","space+time","space+light","space+levitation", "space+psychic", "space+blood", "space+alchemy", "space+animation", "space+arcane","space+lightning", "space+metal", "space+nature", "space+life", "space+sound", "space+chaos", "chaos+space"]:
		live.render.merge({"front":0,"mouth":0})
	if live.take=="ray":
		live.render.merge({"spans":0,"contacts":0,"both":0})
	if DisplayServer.get_name()=="headless" or (stills!="" and not live.has("ap") and not live.has("aq")):
		return Callable()
	var cb := _caliper_drawn.bind(live,foe)
	RenderingServer.frame_post_draw.connect(cb)
	return cb


func _caliper_drawn(live: Dictionary, foe: Fighter) -> void:
	var host := get_viewport()
	var cam := host.get_camera_3d()
	var stats: Dictionary = live.render
	if host.disable_3d or not is_instance_valid(cam) or not is_instance_valid(foe) or stats.last==_frame:
		return
	if cam!=(m.court.caster.cam if live.take=="wide" else close):
		return
	if stats.first<0:
		stats.first = _frame
	stats.last = _frame
	stats.lens += 1
	if (live.get("aq","") in ["gravity+size","gravity+shadow","gravity+necromancy","gravity+illusion","gravity+time","gravity+arcane","gravity+blood","gravity+life","gravity+alchemy","gravity+animation","gravity+chaos","chaos+gravity","gravity+levitation","gravity+lightning","gravity+metal","gravity+light","gravity+nature","gravity+psychic","gravity+sound"] or (live.get("aq","")=="gravity+beasts" and live.take=="close")) and is_instance_valid(live.get("actor")):
		var fall: Node = live.actor
		var exact_fall: bool = fall.cast_id==live.wanted and fall.ev==live.receipt
		if live.aq in DH_CARDS:
			fall = _dh_channel(live.aq,fall)
		if exact_fall and is_instance_valid(fall) and fall.cast_id==live.wanted and fall.sky:
			for mark: Dictionary in fall.marks:
				if mark.due>fall.age and cam.is_position_in_frustum(mark.at+UP*0.10) and cam.is_position_in_frustum(mark.at+UP*float(fall.cfg.drop_m)):
					live.drop_frames += 1
					break
	if live.get("aq","")=="space+beasts" and live.take=="close" and is_instance_valid(live.get("actor")):
		var hunter: Node = live.actor
		if hunter.ev==live.receipt and hunter.cast_id==live.wanted and not hunter.gates.is_empty():
			var gate: Dictionary = hunter.gates.front()
			if gate.f==foe and gate.due>hunter.age and is_instance_valid(gate.pet) and gate.pet in hunter.pets and cam.is_position_in_frustum(gate.exit) and cam.is_position_in_frustum(gate.at+UP*0.22):
				stats.mouth += 1
	if live.get("aq","") in ["space+illusion","space+time","space+light","space+levitation", "space+psychic", "space+blood", "space+alchemy", "space+animation", "space+arcane","space+lightning", "space+metal", "space+nature", "space+life", "space+sound", "space+chaos", "chaos+space"] and live.take=="close" and is_instance_valid(live.get("actor")):
		var portal: Node = live.actor
		var carrier := portal
		if live.aq in CP_DEAL:
			portal = _cp_channel(live.aq,carrier)
		if is_instance_valid(portal) and carrier.cast_id==live.wanted and carrier.ev==live.receipt:
			for q: Dictionary in portal.marks:
				if not q.gate.is_empty() and q.due>portal.age and cam.is_position_in_frustum(q.exit) and cam.is_position_in_frustum(q.at+UP*0.22):
					live.render.mouth += 1
					break
	if live.has("vw"):
		_vw_front(cam,live)
	if live.get("aq","") in ["light+size","chaos+size"]:
		_au_front(cam,foe,live)
	if live.get("aq","") in ["space+size","sound+size"]:
		_at_surface_drawn(cam,live)
	if live.has("aq"):
		_ap_drawn(cam,foe,live)
	elif live.has("ap"):
		_ap_drawn(cam,foe,live)
		if stills!="":
			print("AP_STILL ",JSON.stringify({"id":live.ap,"frame":_frame,"angle":live.take,
				"hits":live.hits.size(),"effect":live.get("effect_end",-1)==_frame,
				"torso":cam.is_position_in_frustum(foe.torso.global_position)}))
	var limb: VoxelPart = live.get("limb")
	if is_instance_valid(limb) and limb.fighter==foe and cam.is_position_in_frustum(foe.torso.global_position) and cam.is_position_in_frustum(limb.global_position):
		stats.victim += 1
	var p: SolidPieces.Piece = live.get("projectile")
	if is_instance_valid(p) and p.in_flight() and p.cast==live.wanted and cam.is_position_in_frustum(p.pos):
		stats.carrier += 1
	if live.has("load_path") and not live.has("fall") and cam.is_position_in_frustum(live.load_path.pos):
		stats.load += 1


func _caliper_report(id: String, live: Dictionary, cb: Callable) -> void:
	var rendered := cb.is_valid()
	if rendered:
		RenderingServer.frame_post_draw.disconnect(cb)
	var stats: Dictionary = live.render
	var receipt: CastEvent = live.receipt
	var label := id+" "+String(live.take)
	var profile := "render" if rendered else ("headless" if DisplayServer.get_name()=="headless" else "stills")
	if rendered:
		check(stats.lens>=6 and stats.victim>=6,"caliper drawn target "+label)
		if live.take in ["close","reverse"] and id not in ["air+size","size+air"]:
			check(stats.carrier>=1,"caliper drawn carrier "+label)
		if live.take in ["close","cross"] and id=="size+telekinesis":
			check(stats.load>=6,"caliper drawn load "+label)
	print("AO_LENS ",JSON.stringify({"id":id,"angle":live.take,"form":receipt.spec.form,"serial":live.wanted,
		"scene":OS.get_environment("PAIR_SCENE"),"profile":profile,"samples":stats,"physics_hz":Engine.physics_ticks_per_second,
		"drive":live.notes.get("drive",0.0),"width":live.notes.get("scale_hit",0.0),"fall":live.get("drop_kind","none")}))


# Ordinary Wall. The torso starts outside the row. Move the second
# player with the controller only once the warning has held.
func _caliper_row(id: String, c: Node, live: Dictionary) -> void:
	live.alarm = float(c.cfg.arm_s)
	if c.spec.form!="wall" or not c.thrown.is_empty() or not c.struck.is_empty() or c.age>=live.alarm:
		return
	if id=="blades+size":
		live.launched = c.posts.size()>=3 and c.posts.all(func(pos): return pos.is_finite())
	else:
		live.launched = c.fields.is_empty() and c.marks.size()>=3 and c.marks.all(func(q): return q.at.is_finite() and q.due>c.age and q.born<=c.age)


func _caliper_cross(id: String, c: Node, live: Dictionary) -> void:
	if not live.has("alarm"):
		return
	if not live.has("clear") and c.age>=0.79:
		live.clear = live.hits.is_empty() and not live.notes.has("pressure")
		_step_in_until = clock+roundi(HZ*1.05)
	if id=="blades+size":
		if c.age>=live.alarm and not c.posts.is_empty():
			live.opened = true
		return
	for q: Dictionary in c.fields:
		if q.t>=live.alarm and q.end>c.age:
			live.opened = true
	if id in ["ice+size","telekinesis+size"] and not c.slabs.is_empty():
		for slab: Dictionary in c.slabs:
			if is_instance_valid(slab.b) and slab.b.collision_layer!=0 and slab.cold==(id=="ice+size") and slab.b.get_parent()==c:
				live.cover = true


func _caliper_wall_check(id: String, live: Dictionary, h: HitEvent, p: VoxelPart) -> void:
	var tag := id+" cross"
	var n: Dictionary = live.notes
	check(live.get("clear",false) and live.get("approach",0.0)>0.32 and live.get("opened",false) and live.at.pressure>live.alarm,
		"caliper crossed armed row "+tag)
	if id!="blades+size":
		check(n.has("landed") and live.at.landed>=live.alarm,"caliper row activated "+tag)
	if id in ["ice+size","telekinesis+size"]:
		check(live.get("cover",false) and n.has("barrier"),"caliper physical cover "+tag)
	if id in ["ice+size","telekinesis+size","air+size","size+air"]:
		check(p in RuneTrap.shins_of(p.fighter) and h.get_meta(&"measured_cast",-1)==live.owner,"caliper row caught running leg "+tag)
	if id=="telekinesis+size":
		check(h.kind=="blunt" and h.school=="telekinesis" and h.get_meta(&"mark_motion","")=="time" and float(h.get_meta(&"depth_k",-1.0))>0.48 \
			and n.get("pellet")==p.fighter.get_instance_id() and not n.has("gripped") and not n.has("measured"),"caliper pressing wall "+tag)
	if id=="size+telekinesis":
		check(h.kind=="blunt" and h.school=="telekinesis" and h.get_meta(&"mark_motion","")=="size" and p==p.fighter.torso \
			and not n.has("measured") and not Knockback.current.gripped(p.fighter),"caliper palm wall "+tag)


# Each Caliper shot starts a fresh duel with a real drawing. The prop is
# physical scenery. Only the paid pair may resize, move or claim it.
func _caliper_gap(id: String, near_shot: bool) -> float:
	if id in AQ_FILM or id in AR_FILM or id in AS_FILM or id in AT_FILM or id in AU_FILM or id in AV_FILM or id in AW_FILM or id in XY_FILM or id in BOTH_FILM:
		return _aq_gap(id,near_shot)
	if id in AP_FILM:
		return (3.0 if id=="size+blades" else 4.18) if near_shot else 9.83
	match id:
		"air+size": return 6.52
		"size+air": return 2.85 if near_shot else 9.30
		"ice+size": return 6.42
		"telekinesis+size": return 7.31
		"size+telekinesis": return 8.61
	return 6.37


func _caliper_stage(id: String, foe: Fighter, live: Dictionary) -> void:
	if id in AQ_FILM or id in AR_FILM or id in AS_FILM or id in AT_FILM or id in AU_FILM or id in AV_FILM or id in AW_FILM or id in XY_FILM or id in BOTH_FILM:
		_aq_stage(id,foe,live)
		return
	if id in AP_FILM:
		_ap_stage(id,live)
		return
	live.speed = float(foe.mods.speed)
	live.chest = int(foe.armor_cells(["torso"]).on)
	live.shins = int(foe.armor_cells(["shinL","shinR"]).on)
	var at := Vector3.INF
	var kg := 0.81
	match id:
		"air+size": at = Vector3(0.0,0.22,5.22)
		"telekinesis+size": at = Vector3(-1.57,0.42,5.19)
		"size+telekinesis":
			if live.take!="reverse":
				at = foe.torso.global_position.slide(UP)+Vector3(0.0,0.15,1.56)
				kg = 8.21
	if live.take=="cross":
		# Both wall fixtures sit off the runner's path, near an outer post.
		if id=="air+size":
			at = live.mid+Vector3(-0.37,0.22,-1.66)
		elif id=="size+telekinesis":
			at = live.mid+Vector3(-0.40,0.15,-1.73)
		else:
			return
	if not at.is_finite():
		return
	var chip := Breakable.Piece.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.23,0.22,0.25)
	var hull := CollisionShape3D.new()
	hull.shape = box
	chip.add_child(hull)
	var stone := BoxMesh.new()
	stone.size = box.size
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color("daa15e")
	stone.material = clay
	var face := MeshInstance3D.new()
	face.mesh = stone
	chip.add_child(face)
	chip.mass = kg
	chip.collision_layer = Breakable.LAYER_RUBBLE
	chip.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY
	chip.freeze = true
	chip.position = m.court.to_local(at)
	m.court.add_child(chip)
	chip.add_to_group(&"ammo")
	Breakable.pieces.append(chip)
	live.stock = {"body":chip,"id":chip.get_instance_id(),"at":at,"hull":hull,"face":face,"kg":chip.mass}


func _caliper_release(id: String, c: Node, live: Dictionary) -> void:
	live.owner = c.get_instance_id()
	live.actor = c
	live.cap = c.budget
	if live.has("aq"):
		_aq_release(id,c,live)
		return
	var reading: RecognitionResult = c.ev.result
	var pos := 0 if id.begins_with("size+") else 1
	var back: bool = live.take=="reverse"
	if reading==null or reading.glyphs.size()!=2 or reading.glyphs[pos].symbol!="less_than" or \
			(reading.glyphs[pos].polarity==RecognitionResult.Polarity.REVERSED)!=back or c.reverse!=back:
		return
	if live.has("ap"):
		_ap_release(id,c,live)
		return
	if live.take=="cross":
		_caliper_row(id,c,live)
		return
	if id in ["air+size","size+air"]:
		if c.thrown.is_empty() and c.airwave.gusts.size()==1 and bool(c.distance_body)==(pos==0):
			var gust: Dictionary = c.airwave.gusts[0]
			live.first_head = c.airwave.head(gust)
			live.launched = live.notes.get("launched",0.0)==c.cfg.range_m and not live.notes.has("pressure") and live.first_head>0.0
		return
	if c.thrown.size()!=1:
		return
	var p: SolidPieces.Piece = c.thrown[0]
	if not p.in_flight() or p.caster!=c.source or p.cast!=c.cast_id or p.get_meta(&"unique_pair",null)!=c:
		return
	live.projectile = p
	live.r0 = p.radius
	live.m0 = p.mass_kg
	if id=="blades+size":
		live.launched = p.kind=="cut" and p.has_meta(&"range_from")
		return
	if live.notes.get("launched")!=p.id:
		return
	match id:
		"ice+size":
			live.launched = p.kind=="stab" and p.heat==-1.0 and is_equal_approx(p.mass_kg,0.4) and p.g==0.0
		"telekinesis+size":
			var stock: Dictionary = live.stock
			var chip: Breakable.Piece = stock.body
			live.launched = p.kind=="blunt" and live.notes.get("gripped")==stock.id and c.grips.has(p.id) and c.grips[p.id].item.get("body")==chip \
				and chip.has_meta(&"hour_debris") and not chip.is_in_group(&"ammo") and is_equal_approx(chip.mass,stock.kg)
		"size+telekinesis":
			live.launched = p.kind=="blunt" and p.g==0.0 and p.has_meta(&"measure_visual") and c.distance_body


func _caliper_note(id: String, c: Node, what: String, v: Variant, foe: Fighter, live: Dictionary) -> void:
	var who := foe.get_instance_id()
	var owner := c.get_instance_id()
	var back: bool = live.take=="reverse"
	if what=="loose" and live.has("stock") and v==live.stock.id:
		var chip: Breakable.Piece = live.stock.body
		var k: float = live.stock.hull.scale.x
		var grow: bool = back if id=="telekinesis+size" else not back
		live.stock_k = k
		live.stock_mass = chip.mass
		live.solid = chip.get_meta(&"ord_loose_measure",0)==owner and not chip.is_in_group(&"ammo") and is_equal_approx(k,live.stock.face.scale.x) \
			and (k>1.0 and chip.mass>live.stock.kg if grow else k<1.0 and chip.mass<live.stock.kg)
		live.ahead = live.hits.is_empty() and not live.notes.has("pressure")
	if what=="drive" and id=="size+air" and live.notes.get("pressure")==who:
		var k := float(live.notes.scale_hit)
		var u := clampf(inverse_lerp(Tuning.f("size.min_scale"),Tuning.f("size.max_scale"),k),0.0,1.0)
		var initial := minf(Tuning.f("combo.max_push"),float(c.cfg.push_mps))*clampf(sqrt(c.spec.power),0.44,1.0)
		var give := minf(initial,float(c.cfg.push_mps)*lerpf(1.0,float(c.cfg.air_share),u))
		var budgeted := give*0.09 if live.notes.get("braced")==who else give
		live.radius = k*float(c.cfg.jet_m)*0.5
		live.shared = is_equal_approx(c.impulse_left,initial-give) and is_equal_approx(v,budgeted) and not foe.has_meta(&"measure_owner")
	if (what=="drive" and id in ["air+size","ice+size"]) or (what=="fitted" and id=="blades+size"):
		var q: Dictionary = c.stitches.get(who,{}) if id=="blades+size" else c.changes.get(who,{})
		if q.is_empty() or q.f!=foe or not is_instance_valid(q.p) or q.p.fighter!=foe:
			return
		var k := float(q.k)
		live.step = k
		live.heft = Knockback.body_mass(foe)
		live.adjusted = q.p
		live.bulk = foe.get_meta(&"measure_owner",0)==owner and foe.torso.get_meta(&"measure_limb_owner",0)==owner \
			and is_equal_approx(float(foe.torso.get_meta(&"measure_bulk",0.0)),k) \
			and (live.heft>live.original if k>1.0 else live.heft<live.original)
		if id=="ice+size":
			live.start_slide = foe.torso.global_position
			live.frost = foe.get_meta(&"ord_puck_skin",null)==c and q.puck==back and RuneTrap.has_status(foe,"paralysed")==back \
				and (float(foe.mods.speed)<live.speed)!=back and foe.has_meta(&"frost_turn_rps")!=back
		elif id=="blades+size":
			var seam: Dictionary = q.p.get_meta(&"tailor_fit",{})
			live.stitch = foe.get_meta(&"tailor_coat",0)==owner and seam.get("owner")==owner and is_equal_approx(float(seam.get("k",0.0)),k)
	if what=="flattened" and id=="telekinesis+size" and v==who:
		live.prone = foe.state=="down"
	if what=="unbuckled" and id=="size+telekinesis":
		live.cuirass = v is RigidBody3D and v.wearer==foe and live.chest>0 and live.shins>0 and v.indices.size()==live.chest \
			and int(foe.armor_cells(["torso"]).on)==0 and int(foe.armor_cells(["shinL","shinR"]).on)==live.shins
	if what=="hoisted" and id=="size+telekinesis" and c.bundles.size()==1 and live.has("stock"):
		var lift: Dictionary = c.bundles[0]
		live.load_path = lift
		live.spot = lift.spot
		live.apex = lift.peak
		live.radius = float(c.cfg.impact_m)
		live.hoist = is_equal_approx(v,live.stock.kg) and lift.obj.get("id")==live.stock.id and lift.start.is_equal_approx(live.stock.at) and c.used.is_empty()
		if live.take=="close":
			# Wait for the visible lift, then sidestep through Shift.
			live.step_at = clock + roundi(0.16 * HZ)
	if what=="dropped" and id=="size+telekinesis" and live.has("spot"):
		if live.take=="close":
			var lateral := absf(foe.torso.global_position.z-live.before.z)
			live.escaped = bool(live.get("spent_step", false)) and lateral>0.90 and not DuelDodge.passing(foe)
			print("AO_ESCAPE ",JSON.stringify({"serial":live.wanted,"spent":live.get("spent_step",false),"dz":lateral,"passing":DuelDodge.passing(foe)}))
		for item: SolidPieces.Piece in m.court.solid.live():
			if item.id==v and item.get_meta(&"resin_drop",-1)==live.wanted:
				# Giant Palm lets go on contact, before the stone reaches the floor.
				# Require its actual locked path, mass and queued downward blow.
				var foot: Vector3 = live.spot+UP*0.13
				var path: Dictionary = live.load_path
				var path_ok: bool = item.pos.is_equal_approx(path.pos) and path.obj.get("id")==live.stock.id
				live.drop_kind = "ground" if item.pos.distance_to(foot)<0.04 else "unconfirmed"
				for ticket: Dictionary in m.court.hits._q:
					var hit: HitEvent = ticket.ev
					if ticket.f==foe and ticket.part==foe.torso and ticket.get("cast",-1)==live.wanted \
							and hit.caster_id==c.source.slot and hit.get_meta(&"pair","")==id and hit.velocity.y<0.0 \
							and hit.school=="telekinesis" and hit.get_meta(&"mark_motion","")=="size":
						live.drop_kind = "impact"
						live.drop_hit = hit
				live.fall = path_ok and is_equal_approx(item.mass_kg,live.stock.kg) and item.pos.slide(UP).distance_to(foot.slide(UP))<0.04 \
					and item.pos.y>=foot.y-0.04 and item.pos.y<live.apex.y-0.21 and live.drop_kind!="unconfirmed"
				live.gap = foe.torso.global_position.slide(UP).distance_to((live.spot as Vector3).slide(UP))


func _caliper_frame(id: String, foe: Fighter, live: Dictionary) -> void:
	if live.has("aq"):
		_aq_frame(id,foe,live)
		return
	if live.has("ap"):
		_ap_frame(id,foe,live)
		return
	var c: Node = live.get("actor") if is_instance_valid(live.get("actor")) else null
	if c!=null and c.cast_id==live.wanted and c.ev==live.receipt:
		if live.take=="cross":
			_caliper_cross(id,c,live)
		if id in ["air+size","size+air"] and not c.airwave.gusts.is_empty() and not live.notes.has("pressure"):
			var head: float = c.airwave.head(c.airwave.gusts[0])
			if head>live.get("first_head",INF):
				live.advanced = head
		if id=="size+telekinesis" and live.has("spot") and c.bundles.size()==1:
			var q: Dictionary = c.bundles[0]
			if live.take=="close" and live.has("step_at") and clock>=live.step_at and not live.has("spent_step") and c.age<q.tip:
				var dodge: DuelDodge = DuelDodge.by_fighter.get(foe.get_instance_id())
				if is_instance_valid(dodge) and dodge.can_dash():
					var charges := dodge.charges
					m.inputs[1].move_axis = Vector2.RIGHT
					m.inputs[1].dodge()
					live.spent_step = dodge.charges==charges-1 and dodge.dashing()
			if not q.spot.is_equal_approx(live.spot) or not q.peak.is_equal_approx(live.apex):
				live.tracked = true
			if q.pos.distance_to(live.apex)<0.035 and q.pos.y>foe.torso.global_position.y+0.3:
				live.hung = true
			if live.get("hung",false) and q.pos.y<live.apex.y-0.21:
				live.descending = true
			if live.take=="close" and close.is_position_in_frustum(q.pos):
				live.cargo_view = int(live.get("cargo_view",0))+1
	if live.has("start_slide") and RuneTrap.has_status(foe,"paralysed"):
		var travel: Vector3 = foe.torso.global_position-live.start_slide
		live.skate = maxf(float(live.get("skate",0.0)),travel.slide(UP).length())
	if live.has("stock"):
		var node: Variant = live.stock.body
		if is_instance_valid(node):
			if id=="air+size" and live.notes.has("loose") and not node.has_meta(&"ord_loose_measure") and node.is_in_group(&"ammo"):
				live.returned_stock = is_equal_approx(node.mass,live.stock.kg) and is_equal_approx(live.stock.hull.scale.x,1.0) and is_equal_approx(live.stock.face.scale.x,1.0)
			if id=="telekinesis+size" and node.has_meta(&"ord_pressed_once") and not node.has_meta(&"hour_debris") and node.is_in_group(&"ammo"):
				live.freed = is_equal_approx(node.mass,float(live.get("stock_mass",0.0)))
		elif id=="size+telekinesis":
			live.spent = true
	var p: SolidPieces.Piece = live.get("projectile")
	if is_instance_valid(p) and p.in_flight() and p.cast==live.wanted and p.caster==m.wizard(0).f:
		if live.take!="wide" and close.is_position_in_frustum(p.pos):
			live.body_view += 1
		if id=="size+telekinesis" and p.age>0.16 and p.has_meta(&"measure_visual"):
			var changed: bool = (p.radius<live.r0 and p.mass_kg<live.m0) if live.take=="reverse" else (p.radius>live.r0 and p.mass_kg>live.m0)
			if changed and is_equal_approx(p.get_meta(&"measure_visual").r,p.radius):
				live.r1 = p.radius
				live.m1 = p.mass_kg
	if id=="blades+size" and not live.has("own_edge") and live.get("stitch",false) and not live.hits.is_empty() and foe.has_meta(&"tailor_coat"):
		var first: HitEvent = live.hits[0].event
		var limb: VoxelPart = live.hits[0].limb
		if limb.has_meta(&"tailor_fit"):
			live.own_edge = not SpellHits.hit_dict(first,limb).has("tailor_depth")


func _caliper_view(id: String, foe: Fighter, live: Dictionary, cut: bool) -> void:
	if live.has("ap") or live.has("aq"):
		_ap_view(id,foe,live,cut)
		return
	var torso := foe.torso.global_position
	var focus := torso
	var eye := focus+Vector3(-1.6,0.43,2.68)
	var lens := 50.0
	if live.take=="cross":
		_temper_view(id,foe,live,cut)
		return
	if id=="size+telekinesis" and live.take=="close":
		focus = (live.before as Vector3).lerp(torso,0.49)+UP*0.42
		eye = focus+Vector3(-2.72,0.77,1.76)
		lens = 65.0
	elif id=="air+size":
		focus = torso.lerp(live.stock.at,0.32)
		# The outer colonnade can hide the whole hit even with both
		# centres in the frustum. Track inside the posts along the lane.
		eye = focus+Vector3(-0.68,0.71,1.92)
		lens = 68.0
	elif id=="size+air":
		eye = focus+Vector3(-1.27,0.55,1.83)
		lens = 60.0
	elif id in ["telekinesis+size","ice+size"]:
		focus -= UP*0.20
		eye = focus+Vector3(-1.49,0.52,1.99)
		lens = 58.0
		var p: SolidPieces.Piece = live.get("projectile")
		if is_instance_valid(p) and p.in_flight():
			focus = focus.lerp(p.pos,0.39)
			eye = focus+Vector3(-0.52,0.53,2.03)
			lens = 64.0
	else:
		_temper_view(id,foe,live,cut)
		return
	var pose := Transform3D(Basis.IDENTITY,eye).looking_at(focus,UP)
	close.global_transform = pose if cut else close.global_transform.interpolate_with(pose,0.086)
	close.fov = lens
	close.current = true
	var limb: VoxelPart = live.get("limb")
	if is_instance_valid(limb) and close.is_position_in_frustum(torso) and close.is_position_in_frustum(limb.global_position):
		live.in_view += 1


func _caliper_validate(id: String, foe: Fighter, live: Dictionary) -> void:
	var tag := id+" "+String(live.take)
	var n: Dictionary = live.notes
	var who := foe.get_instance_id()
	var back: bool = live.take=="reverse"
	var hits: Array = live.hits
	var cargo: bool = id=="size+telekinesis" and not back
	var second: bool = cargo and n.get("ballast")==who
	print("FILM caliper ",tag," ",live.receipt.spec.form," serial ",live.wanted," hits ",hits.size(),
		" frames ",[live.in_view,live.body_view,live.get("cargo_view")]," mass ",[live.original,live.get("heft"),live.get("stock_mass")],
		" evidence ",[n.get("drive"),n.get("scale_hit"),live.get("radius"),live.get("skate"),live.get("gap"),second,live.get("step")]," notes ",live.at)
	if not check(live.get("launched",false) and live.has("owner"),"caliper original launch and polarity "+tag):
		return
	if not check(hits.size()==(2 if second else 1) and n.get("paid_off")==foe and n.get("pressure")==who,"caliper pressure and only earned cargo "+tag):
		return
	var h: HitEvent = hits[0].event
	var p: VoxelPart = hits[0].limb
	var result: Dictionary = hits[0].result
	var plate: bool = id=="size+telekinesis" and back and result.get("armor",false)
	if not check(hits[0].queued and p.fighter==foe and h.momentum()>0.0 and h.momentum()<=live.cap+0.001 \
			and not result.is_empty() and not result.get("blocked",false) and not result.get("clot",false) and not result.get("stone",false) \
			and not result.get("cocoon",false) and (not result.get("stopped",false) or plate),"caliper queued contact from this release "+tag):
		return
	check(live.take=="wide" or live.in_view>=6,"caliper target and struck limb visible "+tag)
	if live.take=="cross":
		_caliper_wall_check(id,live,h,p)
	elif id not in ["air+size","size+air"]:
		check(live.take=="wide" or live.body_view>=2,"caliper missile in frame "+tag)
	else:
		check(live.has("advanced") and live.advanced>live.first_head,"wind front travelled before contact "+tag)
	if id not in ["size+telekinesis","blades+size"]:
		check(h.get_meta(&"measured_cast",-1)==live.owner and float(n.get("drive",0.0))>0.0 and float(n.drive)<=Tuning.f("combo.max_push")+0.001,"caliper paid impulse "+tag)
	if id in ["air+size","ice+size","blades+size"]:
		var grow: bool = back if id=="blades+size" else not back
		var expected := Tuning.f("size.payload_step_up" if grow else "size.payload_step_down")
		check(live.get("weighed",false) and live.get("bulk",false) and live.get("adjusted")==p and is_equal_approx(float(live.step),expected),"correct mass and exact limb "+tag)
		check(n.get("restored")==who and not foe.has_meta(&"measure_owner") and not foe.torso.has_meta(&"measure_bulk"),"lease cleared "+tag)
	match id:
		"air+size":
			check(live.get("solid",false) and live.get("ahead",false) and live.get("returned_stock",false) \
				and (n.get("scattered")==live.stock.id)==back and live.at.loose<live.at.pressure,"real fragment then wizard and restoration "+tag)
		"size+air":
			var large: bool = live.take in ["wide","cross"]
			check(live.get("shared",false) and (float(n.scale_hit)>1.5 if large else float(n.scale_hit)<1.2) \
				and n.has("cloud_lane") and not n.has("measured") and not n.has("loose"),"actual width spends only its share "+tag)
		"ice+size":
			check(h.kind=="stab" and h.heat==-1.0 and live.get("frost",false) and n.get("puck" if back else "creak")==who \
				and (float(live.get("skate",0.0))>0.13 if back else not n.has("puck")),"ice skate or heavy slow "+tag)
			check(not RuneTrap.has_status(foe,"paralysed") and not foe.has_meta(&"ord_puck_skin") and not foe.has_meta(&"frost_turn_rps") \
				and is_equal_approx(float(foe.mods.speed),live.speed),"mobility returns "+tag)
		"telekinesis+size":
			if live.take=="cross":
				return
			var depth := float(h.get_meta(&"depth_k",-1.0))
			check(h.kind=="blunt" and h.school=="telekinesis" and h.get_meta(&"mark_motion","")=="time" and live.get("solid",false) and n.get("stamped")==live.stock.id \
				and live.get("freed",false) and n.get("slab" if back else "pellet")==who and not n.has("measured") \
				and (depth>0.0 and depth<0.25 and live.get("prone",false) if back else depth>0.48 and not n.has("flattened")),"same stone becomes pellet or slab "+tag)
		"size+telekinesis":
			check(h.kind=="blunt" and h.school=="telekinesis" and h.get_meta(&"mark_motion","")=="size" and (live.take=="cross" or (live.has("r1") and live.has("m1"))) \
				and not n.has("measured") and is_instance_valid(Knockback.current) and not Knockback.current.gripped(foe),"caliper palm never lifts player "+tag)
			if back:
				check(live.get("cuirass",false) and float(n.get("scale_hit",INF))<=1.0 and not n.has("hoisted"),"only chest fastening came loose "+tag)
			else:
				check(live.get("hoist",false) and live.get("spent",false) and live.get("hung",false) and live.get("descending",false) \
					and live.get("fall",false) and live.drop_kind==("impact" if second else "ground") and not live.get("tracked",false) and float(n.get("scale_hit",0.0))>1.5,"one real stone up and down at fixed spot "+tag)
				if live.take=="close":
					check(live.get("escaped",false),"one paid dash clear before impact "+tag)
					check(int(live.get("cargo_view",0))>=6 and absf(foe.torso.global_position.z-live.before.z)>0.90 \
						and live.get("gap",0.0)>live.get("radius",INF) and not second,"real sidestep escapes the falling load "+tag)
				if second:
					var next: Dictionary = hits[1]
					check(next.queued and next.limb.fighter==foe and next.event!=h and next.event==live.get("drop_hit") and next.event.school=="telekinesis" and next.event.get_meta(&"mark_motion","")=="size" \
						and next.event.momentum()>0.0 and next.event.momentum()+h.momentum()<=live.cap+0.001 \
						and not next.result.is_empty() and not next.result.get("blocked",false) and not next.result.get("stopped",false) \
						and not next.result.get("clot",false) and not next.result.get("stone",false) and not next.result.get("cocoon",false),"paid descending impact "+tag)
		"blades+size":
			check(h.kind=="cut" and h.get_meta(&"tailor_owner",-1)==live.owner and h.get_meta(&"razor",-1)==live.wanted \
				and live.get("stitch",false) and live.get("own_edge",false) and n.get("cut")==p.part_name and not foe.has_meta(&"tailor_coat") \
				and not p.has_meta(&"tailor_fit"),"first blade sets but cannot exploit its own seam "+tag)


# TEMPER uses one ordinary input per duel. The reverse take changes
# only the direction of the Size glyph, not the ruler or the shot.
class TemperPen extends StrokeSynth:
	var direction := Vector2.ZERO

	func glyph_path(symbol: String, size_frac: float, noise: float, polarity: String, h: float) -> Dictionary:
		return super(symbol, size_frac, noise, "reversed" if symbol=="less_than" else polarity, h)

	func _tail(_end: String, _glyph: PackedVector2Array, pen: Vector2, box: Rect2, _st: Stroke,
			_hand: int, _noise: float) -> PackedVector2Array:
		var out := PackedVector2Array([pen])
		_line_to(out,pen+direction.normalized()*box.size.length()*0.65,10)
		return out


func _temper_reverse(symbols: Array) -> Stroke:
	var ci: Caster = m.casters[0]
	for index in 12:
		var pen := TemperPen.new(12+index)
		pen.direction = Picker.flick(symbols[-1])
		var st: Stroke = pen.draw({"symbols":symbols,"ending":"bolt","noise":0.0,"size":0.23,"speed":1.2,
			"comma_s":0.55,"events":true,"hz":HZ,"screen":get_viewport().get_visible_rect().size})
		var read: RecognitionResult = ci.recognizer.recognize(st,ci.read_opts())
		if read.quality==RecognitionResult.Quality.CLEAN and read.ending=="bolt" and read.glyphs.map(func(g): return g.symbol)==symbols \
				and read.glyphs[symbols.find("less_than")].polarity==RecognitionResult.Polarity.REVERSED:
			return st
	return null


func _temper_stage(row: Array, foe: Fighter, live: Dictionary) -> void:
	live.take = "reverse" if "reverse" in row else ("cross" if "cross" in row else ("close" if "close" in row else "wide"))
	live.before = foe.torso.global_position
	live.mid = live.before.slide(UP)+Vector3.LEFT*2.36
	live.in_view = 0
	live.body_view = 0
	live.original = Knockback.body_mass(foe)
	live.torso_mass = foe.torso.mass
	live.wanted = int(pairs_of(m).serial)+1
	_step_in_until = -1


func _temper_release(id: String, c: Node, live: Dictionary) -> void:
	live.owner = c.get_instance_id()
	live.cap = c.budget
	if live.take=="cross":
		live.alarm = c.cfg.arm_s
		if id.contains("size"):
			var read_wall: RecognitionResult = c.ev.result
			var sign_at := 0 if id.begins_with("size+") else 1
			live.changing = sign_at==0
			live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.fields.is_empty() and c.struck.is_empty() \
				and c.marks.size()>=3 and c.marks.all(func(q): return q.due>c.age and q.born<=c.age) \
				and read_wall!=null and read_wall.glyphs.size()==2 and read_wall.glyphs[sign_at].symbol=="less_than" \
				and read_wall.glyphs[sign_at].polarity!=RecognitionResult.Polarity.REVERSED and not c.reverse and c.distance_body==(sign_at==0)
		elif id=="blades+alchemy":
			live.launched = c.posts.size()>=3 and c.age<c.cfg.arm_s and c.struck.is_empty()
		else:
			live.launched = c.marks.size()>=3 and c.marks.all(func(q): return q.due>c.age) and c.rails.is_empty()
		return
	if c.thrown.size()!=1:
		return
	var p: SolidPieces.Piece = c.thrown[0]
	var own: bool = p.in_flight() and p.caster==c.source and p.cast==c.cast_id and p.get_meta(&"unique_pair",null)==c
	if id=="blades+alchemy":
		live.launched = own and p.kind=="cut" and p.has_meta(&"range_from")
	elif id=="alchemy+blades":
		live.launched = own and p.get_meta(&"alchemy_bead",0)==live.owner and p.g>0.0 and live.notes.get("bead")==p.id
	else:
		var reading: RecognitionResult = c.ev.result
		var pos := 0 if id.begins_with("size+") else 1
		var back: bool = live.take=="reverse"
		live.launched = own and live.notes.get("launched")==p.id and reading!=null and reading.glyphs.size()==2 \
			and reading.glyphs[pos].symbol=="less_than" and (reading.glyphs[pos].polarity==RecognitionResult.Polarity.REVERSED)==back \
			and c.reverse==back and c.distance_body==(pos==0) and p.has_meta(&"measure_visual")
		live.projectile = p
		live.r0 = p.radius
		live.m0 = p.mass_kg
		live.narrow = back
		live.changing = pos==0


func _temper_note(id: String, c: Node, what: String, v: Variant, foe: Fighter, live: Dictionary) -> void:
	var who := foe.get_instance_id()
	var owner := c.get_instance_id()
	if what=="pressure" and v==who:
		_step_in_until = -1
	if what=="sewn" and is_instance_valid(v) and v.fighter==foe:
		var sites := []
		c.iron_sites(sites,null)
		for q: Dictionary in c.stitches:
			if q.f==foe and q.p==v and not q.guard and live.has("impact_mass"):
				live.steel = v.get_meta(&"ord_steel_stitch",null)==c and q.kg>0.0 \
					and is_equal_approx(float(v.mass)-float(live.impact_mass),float(q.kg)) and c.iron_wet(foe) \
					and sites.size()==1 and sites[0].f==foe and sites[0].at.is_equal_approx(v.to_global(q.a))
				live.added = q.kg
				live.fitting = q
	if what=="spurred" and is_instance_valid(v) and v.fighter==foe:
		for q: Dictionary in c.spurs:
			if q.f==foe and q.p==v and v.get_meta(&"ord_barbed_gear",null)==c:
				live.spur = c.iron_wet(foe) and not v.has_meta(&"ord_steel_stitch")
				live.on_plate = not q.cell.is_empty() and q.cell.p==v and q.cell.f==foe and q.cell.ad.get("forge_owner")==owner
				live.fitting = q
	if what=="edged":
		for q: Dictionary in c.rails:
			if q.own and q.a==v and q.n.dot(Vector3.RIGHT)>0.88 and is_instance_valid(q.host) and not q.host.broken \
					and is_instance_valid(q.host.whole_shape) and not q.host.whole_shape.disabled:
				live.rail = true
	if what=="contact" and id=="alchemy+blades":
		for q: Dictionary in c.stamps:
			if q.f==foe and q.p==v and q.ready and q.paid and not q.denied:
				live.ticket = q.ticket
				live.slam = q.has("tooth") and c.told.get("ridge_speed",0.0)>=c.cfg.slam_mps
	if what=="palisade" and id=="fire+size" and live.take=="cross":
		for wood: Dictionary in c.timbers:
			if wood.b==v and wood.free and is_instance_valid(v) and not v.broken and v.has_meta(&"measured_palisade") \
					and is_instance_valid(v.whole_shape) and not v.whole_shape.disabled and wood.end>c.age \
					and is_equal_approx(float(wood.h),1.26*float(c.step_k())):
				live.timber = true
	if what=="scale_hit":
		live.scale = float(v)
		if c.distance_body:
			live.plain = not foe.has_meta(&"measure_owner") and not foe.torso.has_meta(&"measure_bulk") and c.changes.is_empty()
		elif c.changes.has(who):
			var lease: Dictionary = c.changes[who]
			var expected := Tuning.f("size.payload_step_down" if c.reverse else "size.payload_step_up")
			for row: Array in lease.parts:
				if row[0]==foe.torso:
					live.heft = float(row[1])
					live.bulk = lease.f==foe and lease.p==live.get("limb") and foe.get_meta(&"measure_owner",0)==owner \
						and foe.torso.get_meta(&"measure_limb_owner",0)==owner and is_equal_approx(float(foe.torso.get_meta(&"measure_bulk",0)),expected) \
						and is_equal_approx(expected,live.scale) and is_equal_approx(foe.torso.mass-float(live.torso_mass),float(row[1])) \
						and (Knockback.body_mass(foe)<live.original if c.reverse else Knockback.body_mass(foe)>live.original)
	if what=="fuel" and c.embers.has(who):
		var flame: Dictionary = c.embers[who]
		var heat: float = float(c.cfg.heat)*(Tuning.f("combo.payload_share")*float(c.load_k(live.scale)) if c.distance_body else float(live.scale)*float(live.scale))
		live.burn = flame.f==foe and flame.p==live.get("limb") and is_equal_approx(float(v),minf(0.78,heat)) \
			and is_equal_approx(float(flame.end)-float(c.age),Tuning.f("matter.burn_spot_s")*float(v))
	if what=="soaked" and v==live.get("limb") and is_instance_valid(Matter.current):
		live.drip = float(Matter.current.read(v).wet)>0.0
	if what=="pool":
		live.water = c.home.water_floor.wet_at(v)
	if what=="wade" and v==foe and c.changes.has(who):
		live.wade = c.changes[who].foam and foe.slow_timer>0.0 and foe.slow_factor<1.0
	if what=="engulfed" and v==foe and c.shells.has(who):
		var shell: Dictionary = c.shells[who]
		live.sphere = shell.f==foe and shell.p==foe.torso and not shell.foot and shell.end>c.age and foe.get_meta(&"measure_globe",0)==owner
	if what=="popped" and v==who:
		live.popped = not foe.has_meta(&"measure_globe") and not c.shells.has(who)


func _temper_frame(id: String, foe: Fighter, live: Dictionary, i: int) -> void:
	# Begin moving only after a visible warning. Fuelwood has one short sweep
	# before the growing timber blocks the lane. The other rows stay armed.
	var onset := 0.21 if id=="fire+size" else 0.89
	if live.take=="cross" and i==roundi(HZ*onset):
		# No impulses, teleporting across the teeth or substituted hits.
		live.clear = live.hits.is_empty() and not live.notes.has("pressure")
		_step_in_until = clock+roundi(HZ*1.13)
	if live.take=="cross" and id.contains("size") and live.has("owner"):
		var c: Variant = pairs_of(m).last
		if is_instance_valid(c) and c.get_instance_id()==live.owner and c.cast_id==live.wanted:
			for site: Dictionary in c.fields:
				if site.t>=live.alarm and site.end>c.age:
					live.opened = true
					if id=="size+fire" and site.get("lit",false) and float(site.measure)>=1.53:
						live.lit = true
					if id=="size+water" and float(site.measure)>Tuning.f("combo.engulf.min_scale"):
						live.deep = true
			if id=="water+size" and c.changes.has(foe.get_instance_id()):
				var lease: Dictionary = c.changes[foe.get_instance_id()]
				if lease.f==foe and lease.k>1.0 and lease.get("foam",false) and c.home.water_floor.wet_at(foe.torso.global_position.slide(UP)):
					live.footing = true
	if live.has("projectile"):
		var p: SolidPieces.Piece = live.projectile
		if p.in_flight() and p.cast==live.wanted and p.caster==m.wizard(0).f and p.age>0.16 and p.has_meta(&"measure_visual"):
			var changed: bool = (p.radius<live.r0 and p.mass_kg<live.m0) if live.narrow else (p.radius>live.r0 and p.mass_kg>live.m0)
			var steady := is_equal_approx(p.radius,live.r0) and is_equal_approx(p.mass_kg,live.m0)
			live.physics = is_equal_approx(p.get_meta(&"measure_visual").r,p.radius) and (changed if live.changing else steady)
			live.r1 = p.radius
			live.m1 = p.mass_kg
			if live.take!="wide" and close.is_position_in_frustum(p.pos):
				live.body_view += 1
	if live.get("burn",false) and (Fire.is_burning(foe) or ClothLayer.burning(foe)):
		live.flame = true
	if id=="fire+size" and live.get("bulk",false) and foe.slow_timer>0.0 and foe.slow_factor<1.0:
		live.drag = true


func _temper_view(id: String, foe: Fighter, live: Dictionary, cut: bool) -> void:
	var torso := foe.torso.global_position
	var p: VoxelPart = live.get("limb")
	var focus := torso
	var lens := 46.0
	var eye := focus+Vector3(-2.35,0.39,1.44)
	if live.take=="cross":
		focus = live.mid+Vector3(0.73,0.97,0.0)
		eye = focus+Vector3(2.84,1.17,3.08)
		lens = 53.0
	elif id.contains("size"):
		var body: SolidPieces.Piece = live.get("projectile")
		if is_instance_valid(body) and body.in_flight():
			focus = focus.lerp(body.pos,0.42)
		elif id=="water+size":
			focus -= UP*0.29
		eye = focus+Vector3(-1.38,0.41,2.92)
		lens = 50.0
	else:
		# Keep a constant scale from launch through recoil. Read the flat
		# stitches nearly head-on and the raised teeth from the side.
		if is_instance_valid(p):
			focus = focus.lerp(p.global_position,0.65)
		eye = focus+(Vector3(-2.19,0.48,0.54) if id=="blades+alchemy" else Vector3(-1.73,0.57,1.39))
		lens = 24.0
	var pose := Transform3D(Basis.IDENTITY,eye).looking_at(focus,UP)
	close.global_transform = pose if cut else close.global_transform.interpolate_with(pose,0.086)
	close.fov = lens
	close.current = true
	if is_instance_valid(p) and close.is_position_in_frustum(torso) and close.is_position_in_frustum(p.global_position):
		live.in_view += 1
	if live.take=="close" and live.has("fitting"):
		var clear := _temper_metal(id,foe,p,live)
		live.run_ticks = int(live.get("run_ticks",0))+1 if clear else 0
		live.best_ticks = maxi(int(live.get("best_ticks",0)),int(live.run_ticks))


func _temper_metal(id: String, foe: Fighter, p: VoxelPart, live: Dictionary) -> bool:
	# The torso can stay visible while the wand or another limb hides the
	# actual fitting. Track the same attachment after the initial flash.
	if not is_instance_valid(p) or p.fighter!=foe or p.severed or p.missing:
		return false
	var c: Variant = pairs_of(m).last
	var q: Dictionary = live.fitting
	var seam := id=="blades+alchemy"
	var key := &"ord_steel_stitch" if seam else &"ord_barbed_gear"
	if not is_instance_valid(c) or c.get_instance_id()!=live.owner or c.ev!=live.receipt or c.cast_id!=live.wanted \
			or q.p!=p or q.f!=foe or p.get_meta(key,null)!=c or c.age>=q.end:
		return false
	if float(c.age)-float(live.at["sewn" if seam else "spurred"])<0.34:
		return false
	var outward: Vector3 = (p.global_basis * q.out).normalized()
	var root: Vector3 = p.to_global(q.a if seam else q.lp)
	if outward.dot(root.direction_to(close.global_position))<0.22:
		return false
	if seam:
		return _temper_clear(p,root+outward*0.032)
	if not live.get("on_plate",false) or not q.cell.ad.on[q.cell.ci] or q.cell.ad.get("forge_owner")!=live.owner:
		return false
	# Bristle has two teeth. Sample the upper tooth cubes, not the gap.
	var x := outward.cross(UP).normalized() if absf(outward.y)<0.91 else Vector3.RIGHT
	var t := 0.0 if c.quiet else float(c.age)*4.3
	for i in 2:
		var span := float(c.cfg.tooth_m)*0.75*(1.0+0.072*sin(i*0.66+t))
		var tip := root+x*((i-0.5)*0.195+16.0*0.013*span)+outward*(4.0*0.242*span)
		if _temper_clear(p,tip):
			return true
	return false


func _temper_clear(p: VoxelPart, point: Vector3) -> bool:
	if not close.is_position_in_frustum(point):
		return false
	var mask := VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | Breakable.LAYER_RUBBLE
	var ray := PhysicsRayQueryParameters3D.create(close.global_position,point,mask)
	var hit: Dictionary = m.court.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit.collider==p


func _temper_validate(id: String, foe: Fighter, live: Dictionary) -> void:
	var tag := id+" "+String(live.take)
	var n: Dictionary = live.notes
	var who := foe.get_instance_id()
	var cross: bool = live.take=="cross"
	var back: bool = live.take=="reverse"
	var hits: Array = live.hits
	print("FILM temper ",tag," ",live.receipt.spec.form," serial ",live.wanted," hits ",hits.size(),
		" frames ",[live.in_view,live.body_view]," radius ",[live.get("r0"),live.get("r1")]," mass ",[live.get("m0"),live.get("m1")],
		" evidence ",[live.get("added"),live.get("on_plate"),n.get("ridge_speed"),live.get("heft"),live.get("scale"),n.get("fuel"),live.get("wade"),live.get("sphere")]," notes ",live.at)
	if not check(live.get("launched",false) and live.has("owner"),"temper original launch "+tag):
		return
	if not check(hits.size()==1 and n.get("paid_off")==foe and n.get("pressure")==who,"temper single target pressure "+tag):
		return
	var h: HitEvent = hits[0].event
	var p: VoxelPart = hits[0].limb
	var result: Dictionary = hits[0].result
	if not check(hits[0].queued and p==live.get("limb") and p.fighter==foe and h.momentum()>0.0 and h.momentum()<=live.cap+0.001 \
			and not result.is_empty() and not result.get("blocked",false) and not result.get("clot",false) and not result.get("stone",false) \
			and not result.get("cocoon",false) and (not result.get("stopped",false) or (id=="alchemy+blades" and result.get("armor",false))),"temper exact paid contact "+tag):
		return
	check(live.take=="wide" or live.in_view>=6,"temper visible target "+tag)
	if live.take=="close" and not id.contains("size"):
		print("FILM metal ",tag," limb ",p.part_name," plate ",live.get("on_plate",false)," clear_ticks ",live.get("best_ticks",0))
		check(int(live.get("best_ticks",0))>=36,"camera exposed metal "+tag)
	if cross:
		check(live.get("clear",false) and live.get("approach",0.0)>0.32 and live.at.pressure>live.alarm,"temper run after the warning "+tag)
	if id=="blades+alchemy":
		check(h.kind=="cut" and h.get_meta(&"sew_owner",-1)==live.owner and h.get_meta(&"razor",-1)==live.wanted \
			and n.get("sewn")==p and live.get("steel",false) and not n.has("spurred"),"temper mass and conduction at the cut "+tag)
		return
	if id=="alchemy+blades":
		check(live.get("ticket")==h and n.get("contact")==p,"temper same accepted bristle ticket "+tag)
		if cross:
			check(live.get("rail",false) and live.get("slam",false) and h.kind=="cut" and h.has_meta(&"bristled") and h.has_meta(&"bone_safe") and not h.can_sever \
				and n.get("pricked")==who and n.has("edged") and live.at.edged<live.at.ridge_speed and not n.has("spurred"),"temper moved into an actual rail "+tag)
		else:
			check(h.get_meta(&"transmute_owner",-1)==live.owner and n.get("spurred")==p and live.get("spur",false) \
				and not n.has("pricked") and not n.has("sewn"),"temper conductive ridge on the contacted surface "+tag)
		return
	if cross:
		if not check(h.get_meta(&"measured_cast",-1)==live.owner and live.has("scale") and live.get("opened",false) \
				and p in RuneTrap.shins_of(foe) and n.has("landed") and live.at.landed>=live.alarm,"temper armed wall reached this runner "+tag):
			return
	elif not check(h.get_meta(&"measured_cast",-1)==live.owner and live.get("physics",false) and live.has("scale") \
			and (live.take=="wide" or live.body_view>=2),"temper moving shot and visual radius "+tag):
		return
	if live.changing:
		check(live.get("plain",false) and not n.has("measured") and (live.scale<1.0 if back else live.scale>1.54),"temper projectile changes alone "+tag)
	else:
		check(live.get("weighed",false) and live.get("bulk",false) and n.has("measured") and n.get("restored")==who and not foe.has_meta(&"measure_owner") \
			and not foe.torso.has_meta(&"measure_bulk"),"temper worn volume and expiry "+tag)
	match id:
		"fire+size":
			if cross:
				check(live.get("timber",false) and live.at.palisade>=live.alarm,"temper real grown timber "+tag)
			check(live.get("burn",false) and live.get("flame",false) and (back or live.get("drag",false)),"temper fuel and heavy step "+tag)
		"size+fire":
			if cross:
				check(live.get("lit",false) and live.get("flame",false) and live.get("burn",false) and n.has("field_flame") \
					and live.at.field_flame>=live.alarm and not n.has("spark"),"temper advancing flame field "+tag)
			elif back:
				check(n.has("spark") and not n.has("fuel") and not n.has("bonfire"),"temper dwindling spark "+tag)
			else:
				check(live.get("burn",false) and live.get("flame",false) and n.has("bonfire") and n.has("field_flame"),"temper full travelling fire and splash "+tag)
		"water+size":
			if cross:
				check(live.get("footing",false),"temper real pool under the enlarged runner "+tag)
			check(n.get("soaked")==p and live.get("drip",false) and live.get("water",false) and live.get("wade",false)==back,"temper real pool and small wading penalty "+tag)
		"size+water":
			if cross:
				check(live.get("deep",false) and not n.has("splash"),"temper deep water wall "+tag)
			check(n.get("soaked")==p and live.get("drip",false),"temper actual moisture on the struck part "+tag)
			if back:
				check(n.has("splash") and not n.has("engulfed") and not foe.has_meta(&"measure_globe"),"temper a splash below enclosing scale "+tag)
			else:
				check(live.get("sphere",false) and live.get("popped",false) and live.get("water",false) and live.at.popped-live.at.engulfed>=Tuning.f("combo.engulf.hold_s")-0.001 \
					and not foe.has_meta(&"measure_globe"),"temper one upper-body globe releases into real water "+tag)


# Each shot has a new duel and a real drawing. The two spare stones are
# stationary scenery. Only the actors may lift, launch or attach them.
func _quill_stage(id: String, row: Array, foe: Fighter, live: Dictionary) -> void:
	live.take = "cross" if "cross" in row else ("close" if "close" in row else "wide")
	if row[1]=="beam":
		live.take = "ray"
		live.ray_frames = 0
		live.ray_hits = 0
		live.ray_taps = 0
		live.ray_last = -1
		live.ray_stop = false
	live.before = foe.torso.global_position
	live.mid = live.before.slide(UP) + Vector3.LEFT * (2.28 if row[1]=="rune" else 1.91)
	live.in_view = 0
	live.wanted = int(pairs_of(m).serial)+1
	# A Nova fires on mouse-up, not on the second click.
	m.casters[0].cast.connect(func(ev: CastEvent) -> void: live.receipt = ev, CONNECT_ONE_SHOT)
	if row[1] not in ["bolt","beam"] or not id.contains("telekinesis"):
		return
	var far := m.wizard(0).f.torso.global_position.slide(UP) + Vector3.BACK * 0.71
	var near: Vector3 = live.before.slide(UP) + Vector3(-1.08,0.0,0.35)
	# For Resin the stone's route from the front crosses the original
	# bead's fragments. Show the separate clear approach validated in
	# test_the_same_inbound_stone_can_be_screened_after_launch.
	if id == "alchemy+telekinesis":
		var base_: Vector3 = live.before.slide(UP)
		var line := base_.direction_to(m.wizard(0).f.torso.global_position.slide(UP))
		near = base_ + line * 1.08 + Vector3.FORWARD * 0.35 + UP * 0.04
	if row[1]=="beam" and id=="alchemy+telekinesis":
		# Aim at the exposed forearm. It can physically screen a feed to the torso.
		near = live.before.slide(UP) + Vector3(-1.02,0.04,-0.72)
		for arm: VoxelPart in foe.parts:
			if arm.part_name=="forearmR":
				live.aim_arm = arm
				break
	for at: Vector3 in [far,near]:
		var bit: SolidPieces.Piece = m.court.solid.spawn({"mat":"stone_pebble","school":"earth","cls":"stone","form":"bolt",
			"size_m":0.18,"mass_kg":2.19 if at==far else 1.37,"pos":at+UP*0.14,"clash":false})
		if not check(bit!=null,"quill loose visible stone"):
			return
		bit.state = SolidPieces.REST
		bit.ground = true
		live["hand" if at==far else "foot"] = bit


func _quill_release(id: String, c: Node, live: Dictionary) -> void:
	live.owner = c.get_instance_id()
	live.cap = c.budget
	if c.spec.form=="beam":
		live.ray_actor = c
		return
	if c.spec.form=="rune":
		live.tell = not c.trap.is_empty() and c.trap.arm>c.age and c.trap.at.distance_to(live.mid)<0.48
		return
	if c.spec.form in ["wall","nova"]:
		live.tell = c.marks.size()>=(3 if c.spec.form=="wall" else 1) and c.marks.all(func(q): return q.due>c.age and q.born<=c.age)
		return
	if id=="air+alchemy":
		live.flight = c.thrown.is_empty() and not c.wind.gusts.is_empty() and c.wind.head(c.wind.gusts[0])>0.0
		return
	if c.thrown.size()!=1:
		return
	var p: SolidPieces.Piece = c.thrown[0]
	var own: bool = p.caster==c.source and p.cast==c.cast_id and p.get_meta(&"unique_pair",null)==c
	if id=="ice+alchemy":
		live.flight = own and p.get_meta(&"ord_clear_needle",false) and is_zero_approx(p.g) and live.notes.get("needle")==p.id
	elif id=="telekinesis+alchemy":
		var item: Dictionary = p.get_meta(&"lime_block",{})
		live.flight = own and is_zero_approx(p.g) and live.notes.get("hurled")==p.id and live.has("hand") \
			and live.hand.state==SolidPieces.GONE and live.foot.state==SolidPieces.REST and item.get("at")==live.hand.pos
	else:
		live.flight = own and p.get_meta(&"alchemy_bead",0)==live.owner and p.g>0.0 and live.notes.get("bead")==p.id
		if id=="alchemy+telekinesis":
			live.flight = live.flight and live.has("hand") and live.hand.state==SolidPieces.REST and live.foot.state==SolidPieces.REST


func _quill_note(id: String, c: Node, what: String, v: Variant, foe: Fighter, live: Dictionary) -> void:
	var who := foe.get_instance_id()
	var owner := c.get_instance_id()
	if what=="pressure" and v==who:
		_step_in_until = -1
	if what=="tap" and live.take=="ray":
		live.ray_taps += 1
	if what=="marked_plate" and is_instance_valid(v) and v.fighter==foe:
		for mark: Dictionary in c.patches:
			var cell: Dictionary = mark.get("plate",{})
			if not cell.is_empty() and cell.p==v and cell.f==foe and cell.ad.get("forge_owner")==owner and cell.ad.on[cell.ci]:
				live.plate = cell
				live.intact = int(cell.ad.alive)
	if what=="plucked" and live.has("plate") and live.plate.p==v:
		live.plucked = not live.plate.ad.on[live.plate.ci] and int(live.plate.ad.alive)==live.intact-1
	if what=="glazed" and is_instance_valid(v) and v.fighter==foe:
		for shell: Dictionary in c.shells:
			if shell.p==v and shell.f==foe and not shell.guard and v.get_meta(&"ord_glass_plate",null)==c:
				live.glazed = shell.cell.ad.get("forge_owner")==owner and shell.cell.ad.on[shell.cell.ci] and shell.cell.whole==id.begins_with("alchemy+")
	if what=="clear":
		for pane: Dictionary in c.panes:
			if pane.at==v and pane.own and is_instance_valid(pane.b) and is_instance_valid(pane.b.whole_shape) and not pane.b.whole_shape.disabled:
				live.panel = true
	if what=="sailed" and v==who and c.mantles.has(who):
		live.sail = c.mantles[who].f==foe and not c.mantles[who].glide and foe.get_meta(&"ord_feather_hem",null)==c
	if what=="gust_mps" and live.has("breeze") and c.mantles.has(who):
		live.boost = c.told.get("billowed")==who and c.mantles[who].fill>0.0 and float(v)>0.0 and float(v)<=Tuning.f("combo.max_push")
	if what=="skid" and v==who and c._skates.has(who):
		var skate: Dictionary = c._skates[who]
		if skate.f==foe and skate.tile in c.fields and skate.tile.get("inlay",false) and skate.to.length()>0.1:
			live.skid = foe.torso.global_position
			live.dir = skate.to.normalized()
			live.until = skate.end
			_step_in_until = -1
	if what in ["glued","primed","attached","fed","boot"] and c.bonds.has(who):
		var bond: Dictionary = c.bonds[who]
		if bond.f!=foe or bond.p!=live.get("limb") or not c.valid_bond(bond):
			return
		if what=="glued":
			live.mass = bond.p.mass
			live.bond = bond
			if live.standard and live.take=="cross":
				var plate: Dictionary = bond.cell
				live.fitted = not bond.floor and bond.p==foe.torso and not plate.is_empty() and plate.p==bond.p and plate.f==foe and plate.ad.get("forge_owner")==owner and plate.ad.on[plate.ci] and plate.whole==id.begins_with("alchemy+")
		elif what=="primed":
			live.light = bond.stock.is_empty() and is_zero_approx(bond.load)
		elif what=="boot":
			live.boot = bond.floor and bond.p in RuneTrap.shins_of(foe) and not bond.cell.is_empty() and bond.cell.whole==id.begins_with("alchemy+")
		elif bond.stock.size()==1 and live.has("mass"):
			var item: Dictionary = bond.stock[0]
			live.load = float(bond.load)>0.0 and is_equal_approx(float(bond.p.mass)-float(live.mass),float(bond.load))
			if live.has("hand"):
				var rock: SolidPieces.Piece = live.hand if id=="telekinesis+alchemy" else live.foot
				var spare: SolidPieces.Piece = live.foot if id=="telekinesis+alchemy" else live.hand
				live.cargo = rock.state==SolidPieces.GONE and spare.state==SolidPieces.REST and item.at==rock.pos and is_equal_approx(item.kg,rock.mass_kg)


## Draw and pay for an ordinary second gust. Do not push the victim here.
func _quill_wind(foe: Fighter, live: Dictionary) -> void:
	var ci: CasterInput = m.court.caster
	aim_at(m,foe.torso.global_position)
	await draw(m.court,pair_stroke(m,[Grammar.school("air").symbol],"bolt"),ci.wand_hand())
	if not check(ci.charged(),"quill second Air charged"):
		return
	var ev: CastEvent = m.casters[0].charge.ev
	if not check(ev!=live.receipt and ev.slot==0 and ev.stroke!=null and ev.spec.subject=="air" and ev.spec.payload=="" and ev.spec.form=="bolt" and ev.spec.quality==RecognitionResult.Quality.CLEAN and ev.mana_before>ev.mana_after,"quill paid Air"):
		return
	await Kit.steps(self,14)
	aim_at(m,foe.torso.global_position)
	live.breeze = ev
	await tap(m.court,ci.wand_hand())
	check(m.casters[0].last_event==ev and pairs_of(m).room.paid(ev),"quill distinct Air release")


func _quill_frame(id: String, foe: Fighter, live: Dictionary, i: int) -> void:
	var glass_wall: bool = id=="ice+alchemy" or (live.standard and id=="alchemy+ice")
	if live.take=="cross" and i==roundi(HZ*(0.32 if glass_wall else 0.73)):
		_step_in_until = clock+roundi(HZ*0.91)
	if live.has("skid") and is_instance_valid(pairs_of(m).last):
		var c: Variant = pairs_of(m).last
		if c.cast_id==live.wanted and c.age<=live.until and c._skates.has(foe.get_instance_id()):
			live.slide = maxf(float(live.get("slide",0.0)),(foe.torso.global_position-live.skid).dot(live.dir))
	if live.has("bond") and (live.bond.floor or (live.standard and live.take=="cross" and live.get("fitted",false))) and foe.slow_timer>0.0 and foe.slow_factor<0.95:
		live.drag = true


func _quill_view(id: String, foe: Fighter, live: Dictionary, cut: bool) -> void:
	var p: VoxelPart = live.get("limb")
	var at := foe.torso.global_position
	var focus := at
	if is_instance_valid(p):
		focus = focus.lerp(p.global_position,0.56)
	var lens := 43.0
	var eye := focus+Vector3(-2.42,0.37,1.46)
	if live.take=="ray":
		# Keep the camera inside the courtyard and leave space for recoil.
		close.keep_aspect = Camera3D.KEEP_WIDTH
		if cut:
			live.ray_center = live.before.lerp(m.wizard(0).f.torso.global_position,0.43)
		focus = live.ray_center
		eye = focus + Vector3(-0.08, 0.72, 3.24)
		lens = 120.0 if id.contains("telekinesis") else 114.0
	elif live.take=="cross":
		focus = live.mid + Vector3(0.67,0.81,0.0)
		if id=="alchemy+ice":
			focus = at.slide(UP)+Vector3(-0.66,0.62,0.0)
		eye = focus+Vector3(3.31,1.49,2.23)
		lens = 55.0
	elif live.receipt.spec.form=="nova":
		focus = at.slide(UP)+UP*0.64
		eye = focus+Vector3(-0.89,0.31,1.95)
		lens = 49.0
	elif id=="air+alchemy" and live.take=="close" and live.get("standard",false) and live.receipt.spec.form=="bolt":
		# Face the cuirass past the wand. Keep the same lens before and after the gust.
		eye = focus + Vector3(-2.46,0.53,0.57)
		lens = 16.0
	elif live.standard and id=="alchemy+ice":
		# Use the paving as a fixed reference for the skid. Keeping the
		# lens attached to the hit limb previously hid the slide.
		focus = live.before.slide(UP)+Vector3(-0.32,0.98,0.0)
		eye = focus+Vector3(-1.10,0.57,2.87)
		lens = 47.0
	elif live.standard and id=="alchemy+air":
		# Leave room on the right for the paid follow-up gust.
		focus = live.before.slide(UP)+Vector3(0.63,1.03,0.0)
		eye = focus+Vector3(-1.21,0.54,3.13)
		lens = 47.0
	elif id=="alchemy+telekinesis":
		focus = focus.lerp(live.before.slide(UP)+Vector3(-0.56,0.57,0.0),0.44)
		eye = focus+Vector3(-1.46,0.71,2.31)
		lens = 48.0
	var pose := Transform3D(Basis.IDENTITY,eye).looking_at(focus,UP)
	close.global_transform = pose if cut else close.global_transform.interpolate_with(pose,0.083)
	close.fov = lens
	close.current = true
	if live.take=="ray" and live.has("ray_actor"):
		_quill_ray_frame(id,foe,live)
	if close.is_position_in_frustum(at) and ((is_instance_valid(p) and close.is_position_in_frustum(p.global_position)) or live.has("skid")):
		live.in_view += 1


func _quill_ray_frame(id: String, foe: Fighter, live: Dictionary) -> void:
	if not is_instance_valid(live.ray_actor):
		live.ray_stop = true
		return
	var c: Node = live.ray_actor
	if c.retired:
		live.ray_stop = true
		return
	if c.jet.is_empty() and c.held < 0.0:
		live.ray_stop = true
		return
	if live.ray_last == _frame or c.jet.is_empty() or c.held < 0.0:
		return
	if c.ev != live.receipt or c.get_instance_id() != live.owner or c.cast_id != live.wanted or not c.ev.held_fn.is_valid() or not c.ev.held_fn.call():
		return
	var src: Vector3 = c.jet.from
	var end: Vector3 = c.jet.to
	if not close.is_position_in_frustum(src) or not close.is_position_in_frustum(end):
		return
	var a := close.unproject_position(src)
	var b := close.unproject_position(end)
	if a.distance_to(b) < 240.0:
		return
	live.ray_last = _frame
	live.ray_frames += 1
	if c.jet.hit.get("fighter")==foe and is_instance_valid(c.jet.hit.get("part")) and c.jet.hit.part.fighter==foe:
		live.ray_hits += 1
	print("FILM ray_px ",id," ",_frame," ",a.x," ",a.y," ",b.x," ",b.y)


func _quill_validate(id: String, foe: Fighter, live: Dictionary) -> void:
	var tag := id+" "+String(live.take)
	var n: Dictionary = live.notes
	var who := foe.get_instance_id()
	var cross: bool = live.take=="cross"
	var close_shot: bool = live.take=="close"
	var form: String = live.receipt.spec.form
	var hits: Array = live.hits
	print("FILM quill ",tag," ",form," serial ",live.wanted," hits ",hits.size()," in_view ",live.in_view,
		" proof ",[live.get("plucked"),live.get("sail"),live.get("boost"),live.get("glazed"),live.get("panel"),live.get("slide"),live.get("cargo"),live.get("drag")]," notes ",live.at)
	if live.take=="ray":
		print("FILM held ",id," ",live.ray_frames," ",live.ray_hits," ",live.ray_stop," taps ",live.ray_taps)
		live.tell = form=="beam" and live.ray_frames>=30 and live.ray_hits>=24 and live.ray_stop
	if not check(live.has("owner") and live.get("flight" if form=="bolt" else "tell",false),"quill owned launch or warning "+tag):
		return
	check(live.take=="wide" or live.in_view>=6,"quill visible victim "+tag)
	# A late crossing of an already formed sheet has no first-wave hit.
	if cross and id=="alchemy+ice" and not live.standard:
		check(hits.is_empty() and not n.has("pressure") and n.has("slick") and n.get("skid")==who and live.get("slide",0.0)>0.09,"quill actual slide after releasing movement")
		return
	var fed: bool = id=="alchemy+telekinesis" and not cross
	var expected := 2 if fed else 1
	if live.take=="ray":
		expected = 1 + int(live.ray_taps)
	if not check(hits.size()==expected and n.get("paid_off")==foe and n.get("pressure")==who and n.get("contact")==hits[0].limb,"quill exact rival "+tag):
		return
	var impulse := 0.0
	var p: VoxelPart = hits[0].limb
	var mark := &"gluing_cast" if id.contains("telekinesis") else &"transmute_owner"
	for hit: Dictionary in hits:
		var h: HitEvent = hit.event
		var result: Dictionary = hit.result
		impulse += h.momentum()
		check(hit.queued and hit.limb==p and p.fighter==foe and h.get_meta(mark,0)==live.owner and h.momentum()>0.0 \
			and not result.is_empty() and not result.get("blocked",false) and not result.get("clot",false) and not result.get("stone",false) and not result.get("cocoon",false) \
			and (not result.get("stopped",false) or result.get("armor",false)),"quill accepted same event, limb and owner "+tag)
	check(impulse<=live.cap+0.001 and (not cross or live.get("approach",0.0)>0.09),"quill budget and crossing "+tag)
	match id:
		"air+alchemy":
			if live.take=="wide" and not live.standard:
				check(n.get("bare")==p,"quill pressure reaches a bare robe")
			else:
				check(n.get("plucked")==p and live.get("plucked",false),"quill one surviving cell blows free "+tag)
		"alchemy+air":
			check(live.get("sail",false) and (not close_shot or live.get("boost",false)),"quill owned sail or second paid gust "+tag)
		"ice+alchemy":
			if close_shot or cross or live.standard:
				check(n.get("glazed")==p and live.get("glazed",false) and (not cross or live.get("panel",false)),"quill local glass and solid screen "+tag)
		"alchemy+ice":
			if cross:
				# Both glass walls create solid panes. The slick belongs to the Bolt and the standalone Nova.
				check(live.get("panel",false) and n.get("glazed")==p and live.get("glazed",false),"quill whole fitting and solid panel "+tag)
			else:
				check(n.has("slick") and ((not close_shot and live.take!="ray") or (n.get("glazed")==p and live.get("glazed",false))),"quill real floor or whole plate "+tag)
				if live.standard:
					check(n.get("skid")==who and live.get("slide",0.0)>0.09,"quill actual slide with released controls "+tag)
		"telekinesis+alchemy","alchemy+telekinesis":
			check(n.get("glued")==p,"quill adhesive on the struck limb "+tag)
			if cross and live.standard:
				# A Wall touches the upper body. A Rune alone makes the grounded boot claim.
				check(live.get("fitted",false) and live.get("drag",false) and p==foe.torso,"quill slowed the actual fitted runner "+tag)
				if id=="telekinesis+alchemy":
					check(n.get("patch")==p and live.get("load",false) and (n.has("slab") or n.has("borrowed")),"quill local attachment and physical mass")
				else:
					check(n.get("whole")==p and live.get("light",false) and not n.has("tap"),"quill whole receiver first and no phantom collision")
			elif cross:
				check(n.get("sprung")==foe and live.get("boot",false) and live.get("drag",false),"quill one grounded foot slowed "+tag)
			else:
				check(live.get("load",false) and live.get("cargo",false) and n.has("borrowed"),"quill real load and spare untouched "+tag)
			if fed:
				check(live.get("light",false) and n.has("tap") and n.has("feeding") and n.get("fed")==n.feeding and live.at.primed<live.at.feeding,"quill late delivery on the original budget "+tag)
			elif id=="telekinesis+alchemy":
				check(not n.has("feeding") and live.get("load",false),"quill single physical burden "+tag)


# KILN uses three fresh rooms per order. The opening Bolt meets a bare
# robe. The close Bolt meets real armour. The rival runs into the Wall
# under ordinary input. No helper blow, direct damage or scripted wake.
func _kiln_stage(id: String, row: Array, foe: Fighter, live: Dictionary) -> void:
	live.take = "wall" if row[1]=="wall" else ("close" if "close" in row else "wide")
	live.before = foe.torso.global_position
	live.mid = live.before.slide(UP) + Vector3.LEFT*1.87
	live.in_view = 0
	live.stock = []
	if live.take=="close":
		check(foe.armor_cells(["torso"]).on>1 and foe.armor_cells(["forearmR"]).on>1,"kiln intact breastplate and arm "+id)
	if live.take!="wall":
		return
	# The centre of the lane stays open. The off-side sector can bind
	# real loose matter or reach the side of an actual wooden barrier.
	if id=="alchemy+water":
		_hour_rock(live.mid+Vector3(-0.22,0.0,-2.13),live)
	elif id in ["water+alchemy","alchemy+earth"]:
		live.wood = m.court.add_wood_screen(live.mid+Vector3(0.68,0.0,-2.19),PI*0.5)
		live.wood_hp = live.wood.hp_max


func _kiln_release(id: String, c: Node, live: Dictionary) -> void:
	live.owner = c.get_instance_id()
	live.cap = c.budget
	if live.take=="wall":
		var bronze := id in ["fire+alchemy","alchemy+fire"]
		var row: Array = c.gates if bronze else c.marks
		live.tell = row.size()>=3 and row.all(func(q): return q.due>c.age and q.born<=c.age)
		return
	if c.thrown.size()!=1:
		return
	var piece: SolidPieces.Piece = c.thrown[0]
	var owner: bool = piece.caster==c.source and piece.get_meta(&"unique_pair",null)==c and piece.cast==c.cast_id
	if id.begins_with("alchemy+"):
		live.flight = owner and piece.get_meta(&"alchemy_bead",0)==live.owner and piece.g>0.0 and live.notes.get("bead")==piece.id
	else:
		live.flight = owner and piece.school==c.spec.subject and is_zero_approx(piece.g)


func _kiln_receipt(h: HitEvent, foe: Fighter, p: VoxelPart, live: Dictionary) -> void:
	# A material effect may be deferred until *after* ordinary armour
	# wear. The exact event is still in the queue during its landed signal.
	for ticket: Dictionary in m.court.hits._q:
		if ticket.ev==h and ticket.f==foe and ticket.part==p and ticket.get("cast",-1)==live.get("wanted",-2):
			live.queue[h] = p
			live.impact_mass = p.mass
			live.approach = float(live.before.x)-foe.torso.global_position.x
			live.limb = p
			return


func _kiln_note(id: String, c: Node, what: String, v: Variant, foe: Fighter, live: Dictionary) -> void:
	var who := foe.get_instance_id()
	var owner := c.get_instance_id()
	if what=="pressure" and v==who:
		_step_in_until = -1
	if what=="weighted" and c.hot.size()==1:
		var q: Dictionary = c.hot[0]
		if q.f==foe and q.p==v:
			live.bearer = v
			live.kg = q.kg
			live.after_mass = v.mass
			if not q.cell.is_empty():
				live.plate = q.cell.ad
				live.intact = int(q.cell.ad.alive)
				live.lease = q.cell.f==foe and q.cell.p==v and q.cell.ad.get("forge_owner",0)==owner and q.cell.whole==c.strip
	if what=="seam" and v is VoxelPart and v.fighter==foe:
		live.burn = live.get("burn",false) or Fire.is_burning(foe) or ClothLayer.burning(foe)
	if what=="slug" and v is Breakable.Piece:
		live.slug = v.is_in_group(&"ammo") and v.collision_layer==Breakable.LAYER_RUBBLE and v.get_meta(&"bronze_cast",0)==owner and v.get_meta(&"kind","")=="bronze"
	if what=="gutter" and v is Breakable and v.get_meta(&"bronze_cast",0)==owner:
		live.post = is_instance_valid(v.whole_shape) and not v.whole_shape.disabled and v.kind=="bronze"
	if what=="stained" and c.stains.has(who):
		var mark: Dictionary = c.stains[who]
		if mark.f==foe and mark.p==v and v.get_meta(&"kiln_skin",null)==c and not v.stone:
			live.bearer = v
			live.kg = mark.mass
			live.after_mass = v.mass
			if not mark.a.is_empty():
				var plate: Dictionary = mark.a.ad
				live.plate = plate
				live.intact = int(plate.alive)
				live.extent = plate.kiln_cells.size()
				live.lease = mark.a.f==foe and mark.a.p==v and plate.get("forge_owner",0)==owner and plate.kiln_cells.has(mark.a.ci)
	if what=="fused" and c.stains.has(who):
		var mark: Dictionary = c.stains[who]
		live.welded = mark.p in RuneTrap.shins_of(foe) and mark.bond.has("b") and mark.bond.at==v and is_instance_valid(mark.bond.b) and mark.end>c.age
	if what=="grip" and v==who:
		live.soles = foe.get_meta(&"stone_soles",0)==owner
	if what=="softened" and live.has("wood"):
		live.soft = live.wood.get_meta(&"soft_course",0)==owner
	if what=="reinforced" and live.has("wood"):
		live.strong = live.wood.get_meta(&"stone_span",0)==owner and live.wood.kind=="stone" and live.wood.hp_max>live.wood_hp
	if what=="packed" and v is Breakable:
		for slab: Dictionary in c.slabs:
			if slab.b==v and slab.get("packed",false) and is_instance_valid(slab.piece.body):
				var rock: Breakable.Piece = slab.piece.body
				live.berm = rock.get_instance_id() in live.stock and rock.get_meta(&"hour_debris",0)==owner and not rock.is_in_group(&"ammo") and not rock.visible \
					and v.kind=="clay" and is_instance_valid(v.whole_shape) and not v.whole_shape.disabled


func _kiln_view(foe: Fighter, live: Dictionary, cut: bool) -> void:
	var focus := foe.torso.global_position + UP*0.08
	var point: VoxelPart = live.get("limb")
	if is_instance_valid(point):
		focus = focus.lerp(point.global_position,0.51)
	var eye := focus + Vector3(-2.16,0.29,1.42)
	var lens := 41.0
	if live.take=="wall":
		focus = live.mid + Vector3(0.59,0.90,-0.18)
		# Across the row from the defender's side. His boots stay
		# visible as he crosses, even after the posts become solid.
		eye = focus + Vector3(3.18,1.39,2.38)
		lens = 54.0
	var pose := Transform3D(Basis.IDENTITY,eye).looking_at(focus,UP)
	close.global_transform = pose if cut else close.global_transform.interpolate_with(pose,0.065)
	close.fov = lens
	close.current = true
	if is_instance_valid(point) and close.is_position_in_frustum(point.global_position) and close.is_position_in_frustum(foe.torso.global_position):
		live.in_view += 1


func _kiln_validate(id: String, live: Dictionary, foe: Fighter) -> void:
	var n: Dictionary = live.notes
	var hits: Array = live.hits
	var who := foe.get_instance_id()
	var tag := id+" "+String(live.take)
	var bronze := id in ["fire+alchemy","alchemy+fire"]
	var wet := id in ["water+alchemy","alchemy+water"]
	var whole := id.begins_with("alchemy+")
	print("FILM kiln ",tag," serial ",live.wanted," hits ",hits.size()," mass ",live.get("kg")," plate ",[live.get("extent"), live.get("intact")]," step ",live.get("approach")," in_view ",live.in_view," notes ",live.at)
	if not check(live.has("owner") and live.has("impact_mass") and hits.size()==1 and hits[0].queued and n.get("paid_off")==foe and n.get("pressure")==who,"kiln same paid target "+tag):
		return
	var p: VoxelPart = hits[0].limb
	var h: HitEvent = hits[0].event
	var result: Dictionary = hits[0].result
	if not check(is_instance_valid(p) and p.fighter==foe and not result.is_empty() and not result.get("blocked",false) and not result.get("stopped",false) \
			and not result.get("clot",false) and not result.get("cocoon",false) and h.momentum()>0.0 and h.momentum()<=live.cap+0.001,"kiln accepted and bounded "+tag):
		return
	if not check(live.get("bearer")==p and live.get("kg",0.0)>0.0 and live.after_mass>live.impact_mass and (live.take=="wide" or live.in_view>=6),"kiln real load on visible struck part "+tag):
		return
	if live.take=="wall":
		check(live.get("tell",false) and live.approach>0.09,"kiln crosses an armed row "+tag)
		if bronze:
			check(live.get("post",false) and n.has("stream") and n.has("poured"),"kiln solid gutter and molten stream "+tag)
		match id:
			"water+alchemy":
				check(live.get("soft",false),"kiln neighbouring wood softens")
			"alchemy+water":
				check(live.get("berm",false),"kiln wall borrows the same physical piece")
			"earth+alchemy":
				check(live.get("welded",false) and n.get("loose")==who and live.at.fused<live.at.loose,"kiln boot joins real stone then comes free")
			"alchemy+earth":
				check(live.get("strong",false),"kiln wood becomes a stronger stone screen")
	else:
		check(live.get("flight",false),"kiln real projectile "+tag)
	if bronze:
		check(n.get("contact")==p and n.get("weighted")==p and live.get("burn",false),"kiln heated seam "+tag)
		if live.take=="wide" and whole:
			check(live.get("slug",false) and not n.has("melted"),"kiln bare robe yields a loose bronze slug without inventing armour")
	else:
		check(n.get("stained")==p and not p.stone,"kiln material local to the struck part "+tag)
		if wet:
			check(n.get("soaked")==p,"kiln wet clay meets the real target "+tag)
		if id=="alchemy+earth":
			check(n.has("paving") and live.get("soles",false),"kiln rough floor grips the rival "+tag)
	if live.take!="close":
		return
	if not check(live.get("lease",false) and live.get("intact",0)>1,"kiln leased original surviving armour "+id):
		return
	var plate: Dictionary = live.plate
	if bronze:
		if whole:
			check(n.has("melted") and n.melted.p==p and n.melted.cells==live.intact and plate.alive==0,"kiln entire struck plate melts")
		else:
			check(not n.has("melted") and int(plate.alive)>0 and not plate.has("forge_owner"),"kiln local bronze cools with the piece still on")
	else:
		check(live.extent==(live.intact if whole else 1) and n.has("whole" if whole else "patch"),"kiln one cell or entire piece "+id)
		if id=="alchemy+water":
			check(n.get("sagged")==p and n.get("lost_plate")==who and int(plate.alive)==0,"kiln complete clay plate sags off")


func _echo_validate(id: String,live: Dictionary,foe: Fighter) -> void:
	var hits: Array = live.hits
	var notes: Dictionary = live.notes
	var at: Dictionary = live.at
	print("FILM echo ",id," serial ",live.wanted," contacts ",hits.size()," notes ",at)
	if not check(notes.get("paid_off")==foe and not hits.is_empty() and hits.all(func(q): return q.queued and is_instance_valid(q.limb) and q.limb.fighter==foe),"echo paid contact "+id):
		return
	var h: HitEvent = hits[0].event
	var p: VoxelPart = hits[0].limb
	var res: Dictionary = hits[0].result
	var socket: String = p.part_name
	var before_cells := int(live.cells.get(socket,0))
	match id:
		"blades+arcane":
			check(h.kind=="cut" and h.school=="blades" and h.has_meta(&"pure_edge") and res.get("armor",false) and res.get("pure_through",false) and not res.get("stopped",false),"echo actual plate bypass")
			check(notes.get("through_plate")==socket and before_cells>int(foe.armor_cells([socket]).on) and absf(SpellHits.edge_of(h).normalized().y)<0.01,"echo horizontal score on "+socket)
		"arcane+blades":
			var drop: Dictionary = live.get("drop",{})
			check(h.has_meta(&"unlace") and h.has_meta(&"bone_safe") and not h.can_sever and notes.get("seam",{}).get("part")==socket,"echo shallow seam")
			check(notes.get("dropped")==socket and drop.get("part")==p and drop.saved>0 and drop.saved<=before_cells and drop.left==0 and drop.shins==live.cells.shinR+live.cells.shinL,"echo detached rigid plate from "+socket)
		"fire+time":
			check(notes.get("struck_ash")==p and notes.get("charred")==p and live.get("relit",false) and at.relit>at.charred and hits.size()==2 and hits[1].limb==p and hits[1].event.school=="fire","echo delayed second burn on "+socket)
			check(notes.has("rose") and at.rose>at.struck_ash,"echo ash returned on original floor")
		"time+fire":
			check(notes.get("baked")==p and notes.has("oven") and notes.has("time_slow") and notes.get("roasted")==p and live.get("hot",false),"echo hot contact inside slowing oven")
		"water+time":
			check(notes.get("hit")==p and live.get("water_clock",false) and h.wet>0.0 and notes.has("collapse") and notes.collapse==notes.crown and at.collapse>at.crown,"echo fixed splash slows shots only")
			check(hits.size()==2 and notes.get("replay")==hits[1].limb and hits[1].event.has_meta(&"time_echo") and hits[1].event.wet>0.0 and not h.has_meta(&"time_echo"),"echo wet return on a second real hit")
		"time+water":
			check(notes.get("hit")==p and live.get("slow",false) and notes.get("brine")==foe and hits.size()==1,"echo slowing brine without a second hit")
			check(notes.has("salt") and at.salt>at.bubble and live.get("dry",false),"echo dry fighter and ground salt")


# Ordinary physical debris with a matching visible mesh. Always on
# the floor before release. The spell alone owns subsequent motion.
func _hour_rock(at: Vector3,live: Dictionary) -> void:
	var rock := Breakable.Piece.new()
	rock.collision_layer = Breakable.LAYER_RUBBLE
	rock.mass = 0.77
	rock.freeze = true
	rock.set_meta(&"kind","stone")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE*0.16
	shape.shape = box
	rock.add_child(shape)
	var skin := VoxelShape.new()
	rock.add_child(skin)
	var cells := []
	for j in 2:
		for i in 2:
			for k in 2:
				var colour := Color("a69c90") if (i+j+k)%3 else Color("665e62")
				cells.append(VoxelShape.cube(Vector3(i-0.5,j-0.5,k-0.5)*0.08,0.08,colour,0.0,0.86))
	skin.set_cubes(cells)
	rock.position = m.court.to_local(at.slide(UP)+UP*0.081)
	m.court.add_child(rock)
	rock.add_to_group(&"ammo")
	Debris.count(rock)
	live.stock.append(rock.get_instance_id())


func _hour_stage(id: String,foe: Fighter,live: Dictionary) -> void:
	live.stock = []
	live.pitch = []
	var mid := foe.torso.global_position
	live.foot_start = mid
	if id=="earth+space":
		_hour_rock(mid+Vector3.LEFT*1.14+Vector3.BACK*0.77,live)
	if id in ["blades+gravity","telekinesis+gravity"]:
		live.stones = {}
		var dx := 1.33 if id=="blades+gravity" else 0.46
		for side in [-1.0,1.0]:
			_hour_rock(mid+Vector3.LEFT*dx+Vector3.BACK*float(side)*0.66,live)
	if id in WEATHER:
		live.stones = {}
		live.before = []
		for piece: Variant in Breakable.pieces:
			if is_instance_valid(piece):
				live.before.append(piece.get_instance_id())
		if id=="earth+gravity":
			_hour_rock(mid+Vector3.BACK*0.94,live)
			_hour_rock(mid+Vector3.FORWARD*1.33,live)
		if id=="air+gravity":
			_cover_stage(foe,live,false,mid.slide(UP)+Vector3.RIGHT*1.29)
	if id=="blades+time":
		# Fight beside real masonry. The defender can recover earlier
		# and walk back onto the line, or avoid it with a sidestep.
		_cover_stage(foe,live,false,mid.slide(UP)+Vector3.RIGHT*0.52)
		check(is_instance_valid(live.get("screen")) and not live.screen.whole_shape.disabled,"forge solid masonry behind the defender")
	if id=="earth+necromancy":
		for j in 2:
			var bone := m.court.solid.spawn({"cls":"bone","school":"necromancy","mat":"bone_chunk",
				"size_m":0.18,"mass_kg":0.6,"pos":mid.slide(UP)+UP*0.12+Vector3.BACK*(0.36+j*0.44),"vel":Vector3.ZERO})
			bone.state = SolidPieces.REST
			bone.rest_t = -10.0
			live.stock.append(bone)
	match id:
		"earth+time":
			# The actual stone travels outward and back through the
			# space just behind the screen. Nobody warps into its path.
			var base := mid.slide(UP)-Vector3.RIGHT*0.79
			_cover_stage(foe,live,false,base)
			check(is_instance_valid(live.get("screen")) and not live.screen.whole_shape.disabled,"hour visible stone in front of rival")
		"air+time":
			# The same minor and major bleed preconditions as the paid
			# Weathering test. No event, knockback or cast is fabricated.
			var left: VoxelPart = foe.arm.L.fore
			var right: VoxelPart = foe.arm.R.fore
			left.bleed = 0.43
			right.bleed = 1.45
			live.scratch = left
			live.deep = right
		"time+air":
			_hour_rock(mid+Vector3.BACK*0.68,live)
			pairs_of(m).scar.smoke(mid+Vector3.FORWARD*0.66,0.43,3.9)
		"time+ice":
			live.floor_at = mid.slide(UP)
			var pool: Dictionary = pairs_of(m).water_floor.lay(live.floor_at,1.48,3.84)
			Matter.current.wet_part(foe.torso,0.98)
			var cloth := ClothLayer.surface(foe.torso)
			if cloth!=null:
				for i in cloth.n:
					if cloth.is_cloth(i) and not cloth.opened(i):
						cloth.set_wet(i,1.0)
			check(cloth!=null and cloth.damp and not pool.is_empty(),"hour actual wet robe and water")
		"telekinesis+time":
			_hour_rock(m.wizard(0).f.torso.global_position+Vector3(1.28,0.0,0.56),live)
		"time+telekinesis":
			_hour_rock(mid+Vector3.BACK*0.71,live)
			_hour_rock(mid+Vector3.FORWARD*0.71,live)


func _hour_challenge(foe: Fighter,live: Dictionary) -> void:
	# Ordinary incoming projectile, as in the Held Breath cargo probe.
	# It has a separate source and ID and cannot certify the paid blow.
	var to := m.wizard(0).f.torso.global_position
	var from := foe.torso.global_position+(to-foe.torso.global_position).slide(UP).normalized()*0.7
	var p := SpellPhysics.bolt({"cast":991,"school":"earth","from":from,"to":to,"size":"medium","charge":1.0,"caster":foe,"speed":14.0,"J":24.0})
	live.challenge = p
	check(p!=null and p.caster==foe,"hour incoming physical missile")


func _hour_note(id: String,c: Node,what: String,value: Variant,foe: Fighter,live: Dictionary) -> void:
	if id in GATES:
		_gates_note(id,c,what,value,foe,live)
		return
	if id in FALL:
		_fall_note(id,c,what,value,foe,live)
		return
	if id in WEATHER:
		_weather_note(id,c,what,value,foe,live)
		return
	if id in FORGE:
		_forge_note(id,c,what,value,foe,live)
		return
	if id=="earth+time" and what=="breach":
		live.gap_open = value==live.screen and live.screen.whole_shape.disabled
	if id=="time+earth" and what=="hung":
		live.held = not c.blocks.is_empty() and is_instance_valid(c.blocks.back().body) and c.blocks.back().body.is_inside_tree()
	if id=="time+earth" and what=="released":
		live.falling = c.blocks.is_empty() and c.thrown.any(func(p):return p.cast==c.cast_id and p.caster==c.source and p.mat=="stone_chunk" and p.vel.y<0.0)
	if id=="air+time" and what=="aged":
		live.triage = live.scratch.bleed<=0.0 and live.deep.bleed>0.0
	if id in ["time+earth","time+ice","time+air","time+telekinesis"] and what in ["hit","pressure"]:
		live.slow = c.clockwork.speed(foe)<1.0
	if id=="time+air" and what=="released":
		live.push = float(c.turned.get(foe.get_instance_id(),0.0))
	if id=="time+air" and what=="sent_back":
		var p: SolidPieces.Piece = live.get("challenge")
		live.sent = p!=null and value==p.id and p.caster==c.source and p.cast==c.cast_id and p.has_meta(&"catcher_return") and not p.has_meta(&"catcher_hold")
	if id=="ice+time" and what=="seed":
		var q: Dictionary = c.marks.get(foe.get_instance_id(),{})
		live.stud = not q.is_empty() and q.stud.holds()
	if id=="time+ice" and what=="snap":
		live.ice = c.ice!=null and c.ice.has(live.floor_at)
		var shirt := ClothLayer.surface(foe.torso)
		# Freezing consumes the water. Only accept cells claimed by
		# this spell on the staged robe, after their state changed.
		if shirt != null:
			for row: Dictionary in c.shirts:
				if row.cloth != shirt:
					continue
				for i: int in row.cells:
					if shirt.has(i, ClothSurface.FROZEN) and not shirt.opened(i) and shirt.wet_of(i) == 0.0:
						live.frost = true
						break
		print("FILM supercool floor ",live.ice," robe ",live.get("frost",false)," slow ",live.get("slow",false))
	if id=="time+telekinesis" and what=="pitched" and value in live.stock:
		live.pitch.append(value)


func _hour_validate(id: String,live: Dictionary,foe: Fighter) -> void:
	var hits: Array = live.hits
	var n: Dictionary = live.notes
	var at: Dictionary = live.at
	var who := foe.get_instance_id()
	if id in GATES:
		_gates_validate(id,live,foe)
		return
	if id in FALL:
		_fall_validate(id,live,foe)
		return
	if id in WEATHER:
		_weather_validate(id,live,foe)
		return
	if id in FORGE:
		_forge_validate(id,live,foe)
		return
	print("FILM hour ",id," serial ",live.wanted," contacts ",hits.size()," staged ",live.stock," notes ",at)
	if not check(n.get("paid_off")==foe and not hits.is_empty() and hits.all(func(q):return q.queued and is_instance_valid(q.limb) and q.limb.fighter==foe),"hour paid contact "+id):
		return
	var p: VoxelPart = hits[0].limb
	match id:
		"earth+time":
			check(live.get("gap_open",false) and n.get("ejected")==foe and at.ejected>at.breach and hits.size()==1,"hour the borrowed stone struck on its return")
			check(n.has("set_back") and is_instance_valid(live.screen) and not live.screen.whole_shape.disabled,"hour real cover restored")
		"time+earth":
			check(n.get("hit")==p and live.get("slow",false) and live.get("held",false) and live.get("falling",false) and at.released>at.hung,"hour solid suspended stones released by gravity")
			if n.has("landed"):
				check(hits.size()>1 and hits.any(func(q):return q.limb==n.landed),"hour falling stone reached a real limb")
		"air+time":
			check(n.get("aged")==who and n.has("pressure") and n.has("clotted") and live.get("triage",false),"hour wind ages a scratch without curing a deep wound")
		"time+air":
			check(n.get("pressure")==who and live.get("slow",false) and n.get("released")==who and live.get("push",0.0)>0.0 and n.has("blast") and at.blast>at.pressure,"hour paid gust after the slow")
			check(n.get("wound_debris") in live.stock and n.has("wound_mist") and n.has("carried") and live.get("sent",false) and n.get("wound_shot")==n.get("sent_back"),"hour captured projectile and mist genuinely return")
		"ice+time":
			check(n.get("seed")==p and live.get("stud",false) and n.get("grown")==p and at.grown>at.seed and hits.size()==2 and hits[1].limb==p and hits[1].event.has_meta(&"seed_exit") and not hits[1].event.can_sever,"hour one ice exit from the struck limb")
		"time+ice":
			check(n.get("hit")==p and live.get("slow",false) and n.has("snap") and at.snap>at.hit and live.get("ice",false) and live.get("frost",false),"hour delayed freezing on a real floor and robe")
		"telekinesis+time":
			check(n.get("gripped") in live.stock and n.get("pressure")==who and n.has("rest") and n.has("reversing") and at.reversing>at.rest and n.has("rewound") and n.get("rearmed")==n.gripped,"hour original debris struck and returned to hand")
		"time+telekinesis":
			check(n.get("pressure")==who and live.get("slow",false) and n.get("pelted") in live.pitch and n.get("payload_contact")==who and hits.size()>1,"hour a real pitched stone struck the slowed rival")


func _hour_view(id: String,foe: Fighter,cut: bool) -> void:
	var at := foe.torso.global_position
	var focus := Vector3(at.x-0.36,1.26,at.z)
	# The walkway north of this lane has a pillar directly in front
	# of the rival. Look across the open side to keep the stones and
	# the struck limb in view. Stay inside the southern boundary.
	var eye := Vector3(focus.x+1.38,2.28,minf(7.52,focus.z+2.94))
	if id in GATES:
		var high := id in ["fire+space","water+space","space+water","earth+space"]
		focus.y = 1.91 if high else 1.05
		eye = Vector3(focus.x-3.18 if high else focus.x-1.88,2.43,minf(7.54,focus.z+2.88))
	elif id in FORGE or id in WEATHER or id in FALL:
		var sky := id.begins_with("gravity+")
		focus.y = 1.45 if sky else 1.01
		eye = Vector3(focus.x-2.1,2.19 if not sky else 2.68,minf(7.54,focus.z+2.88))
		if id=="earth+necromancy":
			eye.x = focus.x+2.22
		if id=="blades+time":
			eye.x = focus.x-0.76
	elif id=="telekinesis+time":
		focus = focus.lerp(m.wizard(0).f.torso.global_position,0.43)
		eye = Vector3(focus.x+0.52,3.09,minf(7.54,focus.z+3.30))
	elif id=="time+earth":
		focus.y = 1.51
		eye = Vector3(focus.x-1.64,2.13,minf(7.51,focus.z+2.98))
	elif id=="time+telekinesis":
		eye = Vector3(focus.x-2.25,2.57,minf(7.55,focus.z+2.65))
	var pose := Transform3D(Basis.IDENTITY,eye).looking_at(focus,UP)
	close.global_transform = pose if cut else close.global_transform.interpolate_with(pose,0.07)
	close.fov = 64.0 if id in GATES else 65.0 if id=="telekinesis+time" else (62.0 if id.begins_with("gravity+") else 53.0)
	close.current = true


func _forge_note(id: String,c: Node,what: String,value: Variant,foe: Fighter,live: Dictionary) -> void:
	live.cast = c
	if id=="blades+time" and what=="pressure":
		_step_in_until = clock+int(HZ*1.1)
	if id=="earth+necromancy" and what=="arms" and is_instance_valid(c.keeper):
		live.risen_from = live.has("rock") and c.heart==live.rock and c.keeper.get_meta(&"cairn_heart",null)==c.heart and c.keeper.get_meta(&"raised_by",0)==m.wizard(0).f.get_instance_id()
		live.spent = live.stock.size()==2 and live.stock.all(func(p):return p.state==SolidPieces.GONE)
	if id=="gravity+fire" and what=="lump":
		live.hot = is_instance_valid(value) and value in Breakable.pieces and value.freeze and value.get_meta(&"hot_slag",-1)==c.cast_id and not value.is_in_group(&"ammo")
	if id=="gravity+fire" and what=="ammo":
		live.cooled = is_instance_valid(value) and value==live.notes.lump and value.is_in_group(&"ammo") and not value.has_meta(&"hot_slag")
	if id=="fire+gravity" and what=="singed" and value.fighter==foe:
		live.burn = live.get("burn",false) or Fire.is_burning(foe)


func _forge_frame(id: String,live: Dictionary,foe: Fighter) -> void:
	var c: Variant = live.get("cast")
	var pos := foe.torso.global_position
	var n: Dictionary = live.notes
	if id=="metal+air" and n.has("skid"):
		live.skate = maxf(live.get("skate",0.0),(pos-(live.foot_start as Vector3)).slide(UP).length())
	if not is_instance_valid(c):
		return
	if id=="time+blades" and not c.pockets.is_empty() and c.clockwork.speed(foe)<1.0:
		var q: Dictionary = c.pockets[0]
		if not q.knives.is_empty():
			var pt: Vector3 = q.knives[0].pos
			if pt.is_finite():
				if not live.has("first_tooth"):
					live.first_tooth = pt
				live.blade = maxf(live.get("blade",0.0),pt.distance_to(live.first_tooth))
	if id=="fire+gravity" and n.has("well") and c.pulls.has(foe.get_instance_id()):
		var gap := (pos-(n.well as Vector3)).slide(UP).length()
		live.peak = maxf(live.get("peak",0.0),gap)
		live.inward = maxf(live.get("inward",0.0),float(live.peak)-gap)


func _forge_validate(id: String,live: Dictionary,foe: Fighter) -> void:
	var n: Dictionary = live.notes
	var at: Dictionary = live.at
	var hits: Array = live.hits
	var who := foe.get_instance_id()
	print("FILM forge ",id," serial ",live.wanted," hits ",hits.size()," queued ",live.queue.size()," notes ",at," travel ",[live.get("blade"),live.get("inward"),live.get("skate"),live.get("hot"),live.get("cooled"),live.get("burn")])
	if not check(n.get("paid_off")==foe and not hits.is_empty() and hits.all(func(q):return q.queued and is_instance_valid(q.limb) and q.limb.fighter==foe),"forge paid contact "+id):
		return
	match id:
		"blades+time":
			check(hits.size()==2 and hits[1].event.has_meta(&"gilt_replay") and not hits[1].event.can_sever and at.has("replayed") and at.replayed>at.inscribed and (n.get("deeper")==who or n.get("crossing")==who),"forge delayed cut on the same path")
		"time+blades":
			check(float(live.get("blade",0.0))>0.03 and n.get("crescent")==who and hits.any(func(q):return q.event.has_meta(&"time_tooth") and not q.event.can_sever),"forge moving tooth in a slow pocket")
		"earth+necromancy":
			check(live.get("risen_from",false) and live.get("spent",false) and int(n.get("arms",0))==2,"forge same stone rose with two real bones")
		"metal+air":
			var scraped := hits.filter(func(q):return q.event.get_meta(&"ram_scrape","")=="scrape")
			check(n.has("lodged") and n.has("track") and float(live.get("skate",0.0))>0.12 and not scraped.is_empty() and scraped.size()<=int(Tuning.value("lab.low_ram").scrape_n),"forge pinned weight slid and scraped")
		"fire+gravity":
			check(live.get("burn",false) and n.has("well") and n.well.distance_to(n.collapsed)<0.02 and float(live.get("inward",0.0))>0.03,"forge inward movement into the burning core")
		"gravity+fire":
			check(at.has("marker") and at.has("landed") and at.landed>at.marker and live.get("hot",false) and live.get("cooled",false),"forge warning before impact and the same cold ammunition")


func _weather_note(id: String,c: Node,what: String,v: Variant,foe: Fighter,live: Dictionary) -> void:
	live.actor = c
	if what=="turned" and id=="water+gravity" and v==foe:
		var a: Dictionary = c.pulls.get(foe.get_instance_id(),{})
		live.spun = a.has("well") and a.well.pool==live.notes.pool and c.home.water_floor.pools.has(a.well.pool) and foe.reel_turn_t>0.0 and absf(foe.reel_turn)>0.0
	if what=="wet" and id=="gravity+water" and v.fighter==foe:
		live.soaked = is_instance_valid(Matter.current) and float(Matter.current.read(v).wet)>0.0
	if what=="gathered" and id=="earth+gravity" and v.get_instance_id() in live.stock and not v.is_in_group(&"ammo"):
		live.stones[v] = v.global_position
	if what=="rubble" and id=="gravity+earth" and v.get_instance_id() not in live.before and v in c.rocks and v in Breakable.pieces and v.is_in_group(&"ammo") and v.collision_layer & Breakable.LAYER_RUBBLE:
		if v.get_children().any(func(k):return k is CollisionShape3D and not k.disabled and k.shape!=null):
			live.fresh = live.get("fresh",false) or v.linear_velocity.y>0.0
	if what=="marker" and id=="gravity+air" and c.gates.size()==1:
		var q: Dictionary = c.gates[0]
		live.warning = is_equal_approx(q.due-q.born,Tuning.f("combo.gravity_drop_delay_s")) and live.hits.is_empty()
	if what=="crash" and id=="air+gravity":
		live.collision = v.wall==live.screen and v.speed>=c.cfg.safe_mps


func _weather_frame(id: String,live: Dictionary,foe: Fighter) -> void:
	var c: Variant = live.get("actor")
	if not is_instance_valid(c):
		return
	var n: Dictionary = live.notes
	var pos := foe.torso.global_position
	var speed := foe.torso.linear_velocity
	if id=="water+gravity" and c.pulls.has(foe.get_instance_id()):
		var q: Dictionary = c.pulls[foe.get_instance_id()].well
		var delta := (pos-(q.at as Vector3)).slide(UP)
		var tangent := UP.cross(delta.normalized() if delta.length()>0.07 else c.flat_aim())
		live.turn = maxf(live.get("turn",0.0),speed.dot(tangent))
	if id=="gravity+water" and n.has("wave"):
		for q: Dictionary in c.fields:
			if q.has("rim") and q.pools.any(func(p):return c.home.water_floor.pools.has(p)):
				live.rim = maxf(live.get("rim",0.0),q.rim)
	if id=="earth+gravity" and n.has("heap"):
		for b: Variant in live.stones:
			if is_instance_valid(b) and not b.is_in_group(&"ammo"):
				var moved: float = (live.stones[b] as Vector3).distance_to(n.heap)-b.global_position.distance_to(n.heap)
				live.gather = maxf(live.get("gather",0.0),moved)
	if id=="air+gravity" and n.has("tipped"):
		live.tip = maxf(live.get("tip",0.0),speed.x)
	if id=="gravity+air" and n.has("pressed") and foe.state!="stand":
		live.fall = maxf(live.get("fall",0.0),-speed.y)


func _weather_validate(id: String,live: Dictionary,foe: Fighter) -> void:
	var n: Dictionary = live.notes
	var at: Dictionary = live.at
	var hits: Array = live.hits
	print("FILM weather ",id," serial ",live.wanted," hits ",hits.size()," notes ",at," proof ",[live.get("spun"),live.get("turn"),live.get("soaked"),live.get("rim"),live.get("gather"),live.get("fresh"),live.get("collision"),live.get("tip"),live.get("warning"),live.get("fall")])
	if not check(n.get("paid_off")==foe and not hits.is_empty() and hits.all(func(q):return q.queued and is_instance_valid(q.limb) and q.limb.fighter==foe and not q.result.is_empty() and not q.result.get("blocked",false) and not q.result.get("stone",false) and not q.result.get("clot",false) and not q.result.get("cocoon",false)),"weather paid contact "+id):
		return
	match id:
		"water+gravity":
			check(n.get("caught")==foe and live.get("spun",false) and live.get("turn",0.0)>0.1,"weather real swirl on wet feet")
		"gravity+water":
			check(at.has("marker") and n.get("slam")==foe and at.slam>at.marker and live.get("soaked",false) and live.get("rim",0.0)>0.25,"weather soaked by the slam and a growing wave")
		"earth+gravity":
			check(n.get("caught")==foe and live.get("gather",0.0)>0.18,"weather gathered the same stones")
		"gravity+earth":
			check(at.has("marker") and at.has("meteor") and at.meteor>at.marker and live.get("fresh",false),"weather impact threw fresh physical rubble")
		"air+gravity":
			check(n.get("tipped")==foe and n.front.fighter==foe and live.get("tip",0.0)>0.2 and live.get("collision",false) and hits.size()==2 and hits[1].limb==n.crash.part,"weather second hit belongs to the wall")
		"gravity+air":
			check(n.get("clap")==foe and n.get("pressed")==foe and n.get("control")==foe and n.front.fighter==foe and live.get("warning",false) and live.get("fall",0.0)>0.03,"weather delayed front pressed its target down")


func _fall_note(id: String,c: Node,what: String,v: Variant,foe: Fighter,live: Dictionary) -> void:
	live.actor = c
	var key := foe.get_instance_id()
	if what=="caught" and id=="ice+gravity" and v==foe:
		var a: Dictionary = c.swings[key]
		live.axis = a.axis
		live.mid = a.well.mid
	if what=="shoulder" and id=="gravity+ice" and v.fighter==foe:
		live.lock = c.locks[key].p==v and v.frozen_until>VoxelPart.clock()
	if what=="pinned" and id=="gravity+telekinesis" and v.fighter==foe:
		var pen: CasterInput = c.pins[key].pen
		live.hand = is_instance_valid(pen) and pen.held_from("draw") and not pen.held_from("move") and not pen.drawing
	if (what=="stone" and id=="blades+gravity") or (what=="gathered" and id=="telekinesis+gravity"):
		if v.get_instance_id() in live.stock and not v.is_in_group(&"ammo"):
			live.stones[v] = v.global_position
	if what=="weighted" and id=="gravity+blades" and v==key:
		live.drop_id = c.get_instance_id()
		live.weight = foe.state!="stand" and live.at.has("marker") and c.age>live.at.marker


func _fall_frame(id: String,live: Dictionary,foe: Fighter) -> void:
	var c: Variant = live.get("actor")
	if not is_instance_valid(c):
		return
	var pos := foe.torso.global_position
	if id=="ice+gravity" and live.has("axis") and not c.ice.under(foe).is_empty():
		live.across = maxf(live.get("across",0.0),-(pos-(live.mid as Vector3)).dot(live.axis))
	if id=="gravity+blades" and live.get("weight",false):
		live.down = maxf(live.get("down",0.0),(live.foot_start as Vector3).y-pos.y)
	if id in ["telekinesis+gravity","blades+gravity"]:
		for b: Variant in live.stones:
			if not is_instance_valid(b) or b.is_in_group(&"ammo"):
				continue
			var start: Vector3 = live.stones[b]
			if id=="telekinesis+gravity":
				live.lift = maxf(live.get("lift",0.0),b.global_position.y-start.y)
			elif not c.lines.is_empty():
				var q: Dictionary = c.lines[0]
				var axis: Vector3 = q.side
				var delta := absf((start-(q.a as Vector3)).dot(axis))-absf((b.global_position-(q.a as Vector3)).dot(axis))
				live.inward = maxf(live.get("inward",0.0),delta)


func _fall_validate(id: String,live: Dictionary,foe: Fighter) -> void:
	var n: Dictionary = live.notes
	var at: Dictionary = live.at
	var hits: Array = live.hits
	print("FILM fall ",id," serial ",live.wanted," hits ",hits.size()," proof ",[live.get("across"),live.get("lock"),live.get("lift"),live.get("hand"),live.get("inward"),live.get("weight"),live.get("down")]," notes ",at)
	if not check(n.get("paid_off")==foe and not hits.is_empty() and hits.all(func(q):return q.queued and is_instance_valid(q.limb) and q.limb.fighter==foe and not q.result.is_empty() and not q.result.get("blocked",false) and not q.result.get("stone",false) and not q.result.get("clot",false) and not q.result.get("cocoon",false)),"fall paid contact "+id):
		return
	match id:
		"ice+gravity":
			check(n.get("caught")==foe and n.get("crossed",0)>0 and live.get("across",0.0)>0.06,"fall target crossed the ice hollow")
		"gravity+ice":
			check(live.get("lock",false) and hits[0].limb==n.get("top") and at.top>at.marker,"fall shoulder froze after overhead strike")
		"telekinesis+gravity":
			check(n.get("caught")==foe and at.has("rolling") and live.get("lift",0.0)>0.16,"fall lift took the same floor debris and caught a rival")
		"gravity+telekinesis":
			check(live.get("hand",false) and n.pinned==hits[0].limb and at.pinned>at.marker,"fall drawing held while movement stayed available")
		"blades+gravity":
			check(n.get("caught")==foe.get_instance_id() and n.has("cut") and n.has("ridge") and live.get("inward",0.0)>0.12,"fall cut an opponent and pulled real stone across the seam")
		"gravity+blades":
			check(n.get("edge")==hits[0].limb and hits[0].event.get_meta(&"drop_cast",-1)==live.drop_id and live.get("weight",false) and live.get("down",0.0)>0.1,"fall overhead edge took the rival down")


func _gates_note(id: String,c: Node,what: String,v: Variant,foe: Fighter,live: Dictionary) -> void:
	live.actor = c
	if what=="passed" and v==foe and id in ["fire+space","water+space"]:
		live.transit = foe.has_meta(&"freefall_first")
	if what=="boot" and id=="fire+space" and v in RuneTrap.shins_of(foe):
		live.singe = Fire.is_burning(foe) or ClothLayer.burning(foe)
	if what=="seam" and id=="space+fire" and v.behind and v.part==foe.torso:
		live.back = Fire.is_burning(foe) or ClothLayer.burning(foe)
	if what=="puddle" and id=="space+water":
		live.pool = c.home.water_floor.pools.has(v) and v.r<=Tuning.f("combo.cascade.puddle_radius")
	if what=="hopper" and id=="earth+space":
		_step_in_until = clock+int(HZ*0.71)
	if what=="adopted" and id=="earth+space" and v.get_instance_id() in live.stock:
		live.adopted = v.get_instance_id()
	if what=="pressure" and id=="space+earth":
		live.cap = c.budget
	if what=="slab" and id=="space+earth":
		live.slab = v.is_in_group(&"ammo") and v.collision_layer==Breakable.LAYER_RUBBLE


func _gates_frame(id: String,live: Dictionary,foe: Fighter) -> void:
	var pos := foe.torso.global_position
	var start: Vector3 = live.foot_start
	if id in ["fire+space","water+space"] and live.get("transit",false):
		live.rise = maxf(live.get("rise",0.0),pos.y-start.y)
	if id=="space+earth" and live.notes.has("tumbled") and foe.state!="stand":
		live.side = maxf(live.get("side",0.0),start.y-pos.y)


func _gates_validate(id: String,live: Dictionary,foe: Fighter) -> void:
	var n: Dictionary = live.notes
	var at: Dictionary = live.at
	var hits: Array = live.hits
	var key := foe.get_instance_id()
	print("FILM gates ",id," serial ",live.wanted," hits ",hits.size()," proof ",[live.get("rise"),live.get("singe"),live.get("back"),live.get("pool"),live.get("adopted"),live.get("slab"),live.get("side")]," notes ",at)
	if not check(n.get("paid_off")==foe and not hits.is_empty() and hits.all(func(q):return q.queued and is_instance_valid(q.limb) and q.limb.fighter==foe and not q.result.is_empty() and not q.result.get("blocked",false) and not q.result.get("stone",false) and not q.result.get("clot",false) and not q.result.get("cocoon",false)),"gates paid contact "+id):
		return
	match id:
		"fire+space":
			check(live.get("rise",0.0)>1.85 and live.get("singe",false) and at.boot>at.passed,"gates airborne rival lands on real fire")
		"space+fire":
			check(live.get("back",false) and at.has("outlet") and hits[0].limb==foe.torso,"gates a rear exit ignites the back")
		"water+space":
			check(n.get("soaked")==key and live.get("rise",0.0)>1.85 and at.has("landing") and at.landing>at.passed,"gates wet rival drops through the floor")
		"space+water":
			check(n.get("pinned")==key and n.get("soaked")==key and live.get("pool",false) and hits[0].event.velocity.y<-1.0,"gates falling water pins and leaves a real pool")
		"earth+space":
			check(live.has("adopted") and hits.any(func(q):return q.event.get_meta(&"falling_piece",0)==live.adopted and q.event.velocity.y<0.0),"gates same loose rock fell onto a rival")
		"space+earth":
			check(n.get("crush")==key and live.get("slab",false) and live.get("side",0.0)>0.08 and hits.size()==2 and hits[1].event.get_meta(&"crush_wall",false) and hits[1].event.get_meta(&"crush_origin",0)==hits[0].event.get_instance_id() and hits[1].event.velocity.dot(hits[0].event.velocity)<0.0 and hits[0].event.momentum()+hits[1].event.momentum()<=live.cap+0.001,"gates opposed side strike and a reusable slab")


# PORTALS is an opt-in close reel. The only staged objects are two
# collidable masonry screens. All travel, signs and wounds belong to
# the very same Bolt drawn by the filmed player.
func _portal_stage(id: String, foe: Fighter, live: Dictionary) -> bool:
	var here := foe.torso.global_position.slide(UP)
	live.in_view = 0
	if id in ["air+space","blades+space"]:
		var x := 1.67 if id == "air+space" else -2.73
		var surface := _cover_stage(foe,live,false,here+Vector3.RIGHT*x)
		return check(surface.is_finite() and _portal_solid(live),"portals real masonry "+id)
	return true


func _portal_solid(live: Dictionary) -> bool:
	var screen := live.get("screen") as Breakable
	return is_instance_valid(screen) and is_instance_valid(screen.whole_shape) and not screen.whole_shape.disabled and screen.whole_shape.shape is BoxShape3D


func _portal_sight(foe: Fighter, live: Dictionary) -> Vector3:
	# Aim at the near face of the intact screen. No substitution of the
	# game's ray, projectile or target on the other side.
	var tip := m.wizard(0).tip()
	var centre := foe.torso.global_position
	var box := live.screen.whole_shape.shape as BoxShape3D
	var face_x := float(live.screen.whole_shape.global_position.x)-0.5*box.size.x
	return tip.lerp(centre,clampf((face_x-tip.x)/(centre.x-tip.x),0.0,1.0))


func _portal_view(id: String, foe: Fighter, live: Dictionary, cut: bool) -> void:
	var start: Vector3 = live.foot_start
	var focus := Vector3(start.x,1.12,start.z)
	var eye := focus
	var lens := 53.0
	match id:
		"air+space":
			# Keep both sides in frame through the single jump. Following
			# the body across the stone would hide the discontinuity.
			focus += Vector3(1.70,1.21,0.0)
			eye = Vector3(focus.x,2.36,7.55)
			lens = 94.0
		"space+air":
			# See the crosswind broadside rather than down its axis.
			if live.has("cue_at"):
				focus.z += clampf((live.cue_at.z-start.z)*0.27,-0.72,0.72)
			eye = focus + Vector3(-4.25,1.46,0.18)
			lens = 61.0
		"ice+space":
			focus.y = 2.28
			eye = Vector3(focus.x-3.45,2.42,7.53)
			lens = 66.0
		"space+ice":
			focus += Vector3(1.10,-0.14,0.0)
			eye = Vector3(focus.x+0.84,1.57,7.54)
			lens = 68.0
		"blades+space":
			focus.x -= 1.39
			eye = Vector3(live.foot.x+0.32,1.76,7.54)
			lens = 56.0
		"space+blades":
			focus.x += 0.89
			eye = Vector3(focus.x+1.54,1.97,7.54)
			lens = 53.0
	var pose := Transform3D(Basis.IDENTITY,eye).looking_at(focus,UP)
	close.global_transform = pose if cut else close.global_transform.interpolate_with(pose,0.08)
	close.fov = lens
	close.current = true
	# The live cue and recipient must actually share the close frame.
	if not cut and live.has("cue_at") and not live.get("cue_over",false):
		if close.is_position_in_frustum(live.cue_at) and close.is_position_in_frustum(foe.torso.global_position):
			live.in_view += 1


func _portal_note(id: String, c: Node, what: String, v: Variant, foe: Fighter, live: Dictionary) -> void:
	# _echo_watch has already checked receipt, serial, source and order.
	live.cap = c.budget
	live.forward = c.flat_aim()
	var who := foe.get_instance_id()
	if what == "exit" and id.begins_with("space+"):
		live.cue_at = v
	if what == "passed" and v == foe:
		live.transit = foe.get_meta(&"floor_door_cast",0)==c.get_instance_id() and foe.has_meta(&"freefall_first")
		live.cue_over = true
	match id:
		"air+space":
			if what == "goal" and c.gates.size() == 1:
				var g: Dictionary = c.gates[0]
				live.cue_at = g.exit
				live.before_wall = g.f == foe and g.passes == 0 and g.at.x < live.foot.x and g.to.x > live.foot.x
			if what == "passed" and v == foe:
				live.crossed = foe.torso.global_position.x > live.foot.x
		"space+air":
			if what == "flank" and c.gates.size() == 1:
				var g: Dictionary = c.gates[0]
				live.side = g.dir
				live.side_start = foe.torso.global_position
				live.outlet = g.open and g.passes == 1 and g.exit == v and absf((g.dir as Vector3).dot(c.flat_aim())) < 0.24
				live.cue_over = true
			if what == "control" and v == foe:
				live.staggered = foe.stagger > 0.0
		"ice+space":
			if what == "cuffed" and v == who and c.cuffs.has(who):
				var lock: Dictionary = c.cuffs[who]
				live.cue_at = lock.exit
				live.held = lock.f == foe and foe.get_meta(&"hip_gate_owner",0) == c.get_instance_id() and not lock.spent \
					and lock.legs.size() == 2 and lock.legs[0] != lock.legs[1] and lock.legs.all(func(p): return p in RuneTrap.shins_of(foe)) \
					and lock.beads.size() == 6 and lock.beads.all(func(b): return b.p in lock.legs and b.at.y > lock.at.y + 1.0)
		"space+ice":
			if what == "shard" and c.fields.size() == 1:
				var q: Dictionary = c.fields[0]
				live.low = q.gate.passes == 1 and v == q.exit and q.exit.y-q.at.y < 0.54 and (q.exit-q.at).dot(c.flat_aim()) > 1.99
			if what == "bent" and v in RuneTrap.shins_of(foe):
				# The spell sets frozen_until immediately after this note.
				live.actor = c
				live.knee = v
				live.cue_over = true
		"blades+space":
			if what == "slit" and c.seams_out.size() == 1:
				var seam: Dictionary = c.seams_out[0]
				live.cue_at = seam.exit
				live.thin = seam.body == live.screen and not seam.spent and seam.at.x < live.foot.x and seam.exit.x > live.foot.x \
					and seam.m > 0.034 and seam.m <= Tuning.f("combo.cover_pass.max_m")
			if what == "smaller":
				live.cue_over = true
				live.smaller = c.thrown.any(func(p): return p.id == v and p.has_meta(&"passed_stone") and not p.can_sever and p.get_meta(&"unique_pair",null) == c)
				live.depth = float(c.cfg.depth[maxi(0,int(c.spec.size_class)-1)])
		"space+blades":
			if what == "whistle" and c.fields.size() == 1:
				var q: Dictionary = c.fields[0]
				live.behind = q.gate.passes == 1 and q.exit == v and (q.exit-q.at).dot(c.flat_aim()) > 1.99 and live.hits.is_empty()
			if what == "back_cut":
				live.cue_over = true


func _portal_frame(id: String, live: Dictionary, foe: Fighter) -> void:
	var pos := foe.torso.global_position
	if live.get("transit",false):
		live.rise = maxf(live.get("rise",0.0),pos.y-live.foot_start.y)
	if id == "space+air" and live.has("side"):
		live.travel = maxf(live.get("travel",0.0),(pos-live.side_start).dot(live.side))
		live.warped = live.get("warped",false) or foe.has_meta(&"floor_door_cast")
	if id == "space+ice" and live.has("knee") and is_instance_valid(live.actor) and is_instance_valid(live.knee):
		var p: VoxelPart = live.knee
		if p.frozen_until > VoxelPart.clock() and "kneel" in RuneTrap.reaction(foe) and live.actor.ice != null and not live.actor.ice.cells.is_empty():
			live.locked = true


func _portal_validate(id: String, live: Dictionary, foe: Fighter) -> void:
	var n: Dictionary = live.notes
	var at: Dictionary = live.at
	var hits: Array = live.hits
	var key := foe.get_instance_id()
	var falling := id in ["air+space","ice+space"]
	print("FILM portals ",id," serial ",live.wanted," hits ",hits.size()," in_view ",live.in_view," proof ",[live.get("crossed"),live.get("rise"),live.get("travel"),live.get("held"),live.get("locked"),live.get("smaller"),live.get("behind")]," notes ",at)
	if not check(live.in_view >= 3 and n.get("paid_off") == foe and n.get("pressure") == key and hits.size() == (2 if falling else 1),"portals visible and paid "+id):
		return
	var require: Array = {
		"air+space":["goal","passed","carried","skid","landed"],
		"space+air":["exit","flank","control"],
		"ice+space":["cuffed","passed","opened","landing","punctured"],
		"space+ice":["exit","shard","bent","released"],
		"blades+space":["slit","smaller","through"],
		"space+blades":["exit","whistle","back_cut"],
	}[id]
	if not check(at.has_all(require),"portals gameplay markers "+id):
		return
	var spent := 0.0
	for q: Dictionary in hits:
		if not check(q.queued and is_instance_valid(q.limb) and q.limb.fighter == foe and not q.result.is_empty() \
				and not q.result.get("blocked",false) and not q.result.get("stopped",false) and not q.result.get("stone",false) \
				and not q.result.get("clot",false) and not q.result.get("cocoon",false),"portals queued rival contact "+id):
			return
		spent += q.event.momentum()
	if not check(spent > 0.0 and spent <= float(live.cap)+0.001,"portals original impulse budget "+id):
		return
	var h: HitEvent = hits[0].event
	var axis: Vector3 = live.forward
	if falling:
		if not check(live.get("rise",0.0)>1.85 and n.get("passed")==foe and hits[1].limb in RuneTrap.shins_of(foe) and hits[1].event.velocity.y < -1.0 \
				and not foe.has_meta(&"freefall_first") and not foe.has_meta(&"floor_door_cast"),"portals real fall and shin landing "+id):
			return
	match id:
		"air+space":
			check(live.get("before_wall",false) and live.get("crossed",false) and n.get("carried",0.0)>0.0 and n.carried<=Tuning.f("combo.max_push") \
				and h.point.x<live.foot.x and n.has("skid") and n.skid.x>live.foot.x and n.get("landed")==hits[1].limb \
				and at.goal<at.passed and at.passed<at.landed and _portal_solid(live),"portals gust clears intact masonry and lands past it")
		"space+air":
			check(live.get("outlet",false) and n.get("control")==foe and live.get("staggered",false) and live.get("travel",0.0)>0.016 \
				and not live.get("warped",false) and h.velocity.normalized().dot(live.side)>0.98 and h.velocity.normalized().dot(axis)>-0.01 \
				and at.exit<at.flank and at.flank<=at.pressure,"portals air knocks the rival sideways without moving them through a gate")
		"ice+space":
			check(live.get("held",false) and n.get("opened")==key and n.get("landing")==hits[1].limb and n.get("punctured")==hits[0].limb \
				and at.cuffed<at.passed and at.passed<at.landing and not foe.has_meta(&"hip_gate_owner"),"portals two exposed shins before the cuff opens and drops the rival")
		"space+ice":
			check(live.get("low",false) and live.get("locked",false) and n.get("bent")==hits[0].limb and n.get("released")==key \
				and at.exit<at.shard and at.shard<at.bent and at.bent<at.released and live.knee.frozen_until<=VoxelPart.clock() and not "kneel" in RuneTrap.reaction(foe),"portals low rear shard freezes then releases one bent knee")
		"blades+space":
			check(live.get("thin",false) and live.get("smaller",false) and n.get("through")==hits[0].limb and h.has_meta(&"cover_exit") and not h.can_sever \
				and at.slit<at.smaller and at.smaller<at.through and h.point.x>live.foot.x and h.velocity.dot(axis)>0.0 and spent<live.cap \
				and is_equal_approx(float(h.get_meta(&"depth_k",-1.0)),live.depth) and _portal_solid(live),"portals smaller edge cuts beyond intact cover")
		"space+blades":
			check(live.get("behind",false) and n.get("back_cut")==foe.torso and hits[0].limb==foe.torso and at.exit<at.whistle and at.whistle<at.back_cut \
				and h.velocity.normalized().dot(axis)<-0.79 and spent<=live.cap*Tuning.f("combo.payload_share")+0.001 \
				and h.kind=="cut" and h.has_meta(&"drop_limit") and h.has_meta(&"bone_safe") and not h.can_sever,"portals warning precedes a guarded cut back toward the caster")


# AP standard means three clean releases from three fresh rooms. A cold bone
# and an iron post are physical scenery. Neither counts as a paid attack.
func _ap_stage(id: String, live: Dictionary) -> void:
	live.ap = id
	if live.take=="ray":
		live.hold = {"ticks":0,"contacts":0,"seconds":0.0,"released":false,"stopped":false,"pulses":0}
	live.focus_ap = Vector3.INF
	live.effect_frames = 0
	live.relay_at = -1
	live.peak = 0.0
	live.range_ap = 0.0
	live.solid_ap = false
	live.effect_ap = false
	live.bearing = false
	live.entry = false
	live.growth_ap = false
	var at: Vector3 = live.mid if live.take=="cross" else live.before.slide(UP)
	if id.contains("necromancy"):
		var bone := m.court.solid.spawn({"mat":"bone_chunk","school":"necromancy","cls":"bone","form":"bolt",
			"heat":0.0,"size_m":0.19,"mass_kg":0.45,"pos":at+Vector3(0.0,0.11,1.12),"vel":Vector3.ZERO,"clash":false})
		if not check(bone!=null,"ap cool stock "+id):
			return
		bone.state = SolidPieces.REST
		bone.ground = true
		live.bone = bone
	elif id=="size+lightning":
		var hull := BoxShape3D.new()
		hull.size = Vector3(0.26,1.91,0.26)
		var post := Breakable.make(m.court,"","iron",at+Vector3(-0.25,0.0,-2.22),0.0,hull,UP*0.955,[],{},false)
		var mesh := BoxMesh.new()
		mesh.size = hull.size
		var metal := StandardMaterial3D.new()
		metal.albedo_color = Color("71859e")
		metal.metallic = 0.72
		mesh.material = metal
		var face := MeshInstance3D.new()
		face.mesh = mesh
		face.position = UP*0.955
		post.add_child(face)
		live.iron = post


func _ap_release(id: String, c: Node, live: Dictionary) -> void:
	if live.take=="ray":
		live.launched = c.spec.form=="beam" and c.thrown.is_empty() and _ap_jet(c,live) and (not id.contains("necromancy") or live.get("stock_ready",false))
		# Some actors leave the tree on the same tick that clears the jet.
		c.tree_exiting.connect(func() -> void:
			if live.hold.released and c.held<0.0 and c.jet.is_empty():
				live.hold.stopped = true)
		return
	if id.contains("necromancy") and (not live.has("bone") or live.bone.state!=SolidPieces.REST):
		return
	if live.take=="cross":
		live.alarm = float(c.cfg.arm_s)
		if c.age>=live.alarm or c.spec.form!="wall" or not c.struck.is_empty() or not c.thrown.is_empty():
			return
		if id.contains("necromancy"):
			live.launched = c.posts.size()>=3 and c.posts.all(func(pos): return pos.is_finite())
		else:
			live.launched = c.marks.size()>=3 and c.marks.all(func(q): return q.at.is_finite() and q.due>c.age)
		return
	if c.spec.form!="bolt":
		return
	if id=="lightning+size":
		# This arc is an instantaneous discharge rather than a swept piece.
		live.launched = c.thrown.is_empty() and c.arcs.any(func(q): return not q.link and q.a.is_equal_approx(c.ev.tip) and q.a.distance_to(q.b)>1.0)
		return
	if id=="levitation+size":
		live.launched = c.thrown.is_empty() and c.gates.size()==1 and c.gates[0].mode=="sail"
		return
	if c.thrown.size()!=1:
		return
	var p: SolidPieces.Piece = c.thrown[0]
	if p.in_flight() and p.caster==c.source and p.cast==c.cast_id and p.get_meta(&"unique_pair",null)==c:
		live.projectile = p
		live.r0 = p.radius
		live.m0 = p.mass_kg
		live.launched = id=="necromancy+size" or (p.has_meta(&"marrow_size") if id=="size+necromancy" else p.has_meta(&"waxing_lens"))


func _ap_enter(id: String, c: Node, live: Dictionary) -> void:
	if not live.has("alarm") or live.has("clear") or c.age<maxf(0.79,live.alarm):
		return
	if id.contains("necromancy"):
		live.entry = c.posts.size()>=3 and (id!="size+necromancy" or c.frames.size()==1)
	elif id=="levitation+size":
		live.entry = c.gates.size()>=3 and c.gates.all(func(g): return g.mode=="park" and g.end>c.age)
	else:
		live.entry = c.fields.size()>=3 and c.fields.all(func(q): return q.t>=live.alarm and q.end>c.age)
	live.clear = live.hits.is_empty() and not live.notes.has("pressure") and c.struck.is_empty()
	_step_in_until = clock+roundi(HZ*1.05)


# Sample the live controller at physics rate. Count projected spans only
# from the active lens after drawing, independent of the physics counts.
func _ap_jet(c: Node, live: Dictionary) -> bool:
	if live.get("aq","") in DRALL_FILM:
		return _fw_held(c,live) and not _film_stream(c).is_empty()
	if live.get("aq","")=="chaos+lightning":
		return _dl_held(c,live) and not _dl_stream(c).is_empty()
	if live.get("aq","") in AU_FILM or live.get("aq","") in BH_DRAW or live.get("aq","") in BP_DRAW or live.get("aq","") in DEALS_FILM or live.get("aq","") in BY_ROLL or live.get("aq","") in CF_ROLL or live.get("aq","") in CP_DEAL or live.get("aq","") in DD_CARDS or live.get("aq","") in DF_CARDS or live.get("aq","") in DH_CARDS or live.get("aq","") in DJ_CARDS or live.get("aq","") in DN_CARDS or live.get("aq","") in DP_CARDS:
		return _au_held(c,live) and not _au_stream(c).is_empty()
	return is_instance_valid(c) and c.get_instance_id()==live.owner and c.cast_id==live.wanted and c.ev==live.receipt \
		and c.source==m.wizard(0).f and not c.retired and c.held>0.0 and not _film_stream(c).is_empty() \
		and c.ev.held_fn.is_valid() and c.ev.held_fn.call()


func _ap_contact(c: Node, foe: Fighter) -> bool:
	var hit: Dictionary = _film_stream(c).hit
	return hit.get("fighter")==foe and is_instance_valid(hit.get("part")) and hit.part.fighter==foe


func _ap_ray_drawn(cam: Camera3D, foe: Fighter, live: Dictionary) -> void:
	var c: Node = live.actor if is_instance_valid(live.get("actor")) else null
	if not _ap_jet(c,live):
		return
	var a: Vector3 = _film_stream(c).from
	var b: Vector3 = _film_stream(c).to
	if not cam.is_position_in_frustum(a) or not cam.is_position_in_frustum(b):
		return
	var start := cam.unproject_position(a)
	var end := cam.unproject_position(b)
	if start.distance_to(end)<240.0:
		return
	live.render.spans += 1
	var contact := _ap_contact(c,foe)
	if contact:
		live.render.contacts += 1
		# A visible wand tip alone can leave the caster outside the shot.
		if cam.is_position_in_frustum(c.source.head.global_position) and cam.is_position_in_frustum(c.source.torso.global_position) \
				and cam.is_position_in_frustum(foe.head.global_position) and cam.is_position_in_frustum(foe.torso.global_position):
			live.render.both += 1
	print("DN_RAY_PX " if live.get("aq","") in DN_FILM else "DO_RAY_PX " if live.get("aq","") in DO_FILM else "DR_RAY_PX " if live.get("aq","") in DR_FILM else "DS_RAY_PX " if live.get("aq","") in DS_FILM else "DT_RAY_PX " if live.get("aq","") in DT_FILM else "DP_RAY_PX " if live.get("aq","") in DP_FILM else "DQ_RAY_PX " if live.get("aq","") in DQ_FILM else "DL_RAY_PX " if live.get("aq","") in DL_FILM else "DM_RAY_PX " if live.get("aq","") in DM_FILM else "DJ_RAY_PX " if live.get("aq","") in DJ_FILM else "DK_RAY_PX " if live.get("aq","") in DK_FILM else "DH_RAY_PX " if live.get("aq","") in DH_FILM else "DI_RAY_PX " if live.get("aq","") in DI_FILM else "DF_RAY_PX " if live.get("aq","") in DF_FILM else "DG_RAY_PX " if live.get("aq","") in DG_FILM else "DD_RAY_PX " if live.get("aq","") in DD_FILM else "DE_RAY_PX " if live.get("aq","") in DE_FILM else "DB_RAY_PX " if live.get("aq","") in DB_FILM else "DC_RAY_PX " if live.get("aq","") in DC_FILM else "CZ_RAY_PX " if live.get("aq","") in CZ_FILM else "DA_RAY_PX " if live.get("aq","") in DA_FILM else "CX_RAY_PX " if live.get("aq","") in CX_FILM else "CY_RAY_PX " if live.get("aq","") in CY_FILM else "CV_RAY_PX " if live.get("aq","") in CV_FILM else "CW_RAY_PX " if live.get("aq","") in CW_FILM else "CT_RAY_PX " if live.get("aq","") in CT_FILM else "CU_RAY_PX " if live.get("aq","") in CU_FILM else "CR_RAY_PX " if live.get("aq","") in CR_FILM else "CS_RAY_PX " if live.get("aq","") in CS_FILM else "CP_RAY_PX " if live.get("aq","") in CP_FILM else "CQ_RAY_PX " if live.get("aq","") in CQ_FILM else "CN_RAY_PX " if live.get("aq","") in CN_FILM else "CO_RAY_PX " if live.get("aq","") in CO_FILM else "CL_RAY_PX " if live.get("aq","") in CL_FILM else "CM_RAY_PX " if live.get("aq","") in CM_FILM else "CJ_RAY_PX " if live.get("aq","") in CJ_FILM else "CK_RAY_PX " if live.get("aq","") in CK_FILM else "CH_RAY_PX " if live.get("aq","") in CH_FILM else "CI_RAY_PX " if live.get("aq","") in CI_FILM else "CF_RAY_PX " if live.get("aq","") in CF_FILM else "CG_RAY_PX " if live.get("aq","") in CG_FILM else "CD_RAY_PX " if live.get("aq","") in CD_FILM else "CE_RAY_PX " if live.get("aq","") in CE_FILM else "CB_RAY_PX " if live.get("aq","") in CB_FILM else "CC_RAY_PX " if live.get("aq","") in CC_FILM else "BZ_RAY_PX " if live.get("aq","") in BZ_FILM else "CA_RAY_PX " if live.get("aq","") in CA_FILM else "BX_RAY_PX " if live.get("aq","") in BX_FILM else "BY_RAY_PX " if live.get("aq","") in BY_FILM else "BV_RAY_PX " if live.get("aq","") in BV_FILM else "BW_RAY_PX " if live.get("aq","") in BW_FILM else "BT_RAY_PX " if live.get("aq","") in BT_FILM else "BU_RAY_PX " if live.get("aq","") in BU_FILM else "BR_RAY_PX " if live.get("aq","") in BR_FILM else "BS_RAY_PX " if live.get("aq","") in BS_FILM else "BP_RAY_PX " if live.get("aq","") in BP_FILM else "BQ_RAY_PX " if live.get("aq","") in BQ_FILM else "BN_RAY_PX " if live.get("aq","") in BN_FILM else "BO_RAY_PX " if live.get("aq","") in BO_FILM else "BL_RAY_PX " if live.get("aq","") in BL_FILM else "BM_RAY_PX " if live.get("aq","") in BM_FILM else "BJ_RAY_PX " if live.get("aq","") in BJ_FILM else "BK_RAY_PX " if live.get("aq","") in BK_FILM else "BH_RAY_PX " if live.get("aq","") in BH_FILM else "BI_RAY_PX " if live.get("aq","") in BI_FILM else "BF_RAY_PX " if live.get("aq","") in BF_FILM else "BG_RAY_PX " if live.get("aq","") in BG_FILM else "BD_RAY_PX " if live.get("aq","") in BD_FILM else "BE_RAY_PX " if live.get("aq","") in BE_FILM else "BB_RAY_PX " if live.get("aq","") in BB_FILM else "BC_RAY_PX " if live.get("aq","") in BC_FILM else "AX_RAY_PX " if live.get("aq","") in AX_FILM else "AY_RAY_PX " if live.get("aq","") in AY_FILM else "AV_RAY_PX " if live.get("aq","") in AV_FILM else "AW_RAY_PX " if live.get("aq","") in AW_FILM else "AU_RAY_PX " if live.get("aq","") in AU_FILM else "AT_RAY_PX " if live.get("aq","") in AT_FILM else "AS_RAY_PX " if live.get("aq","") in AS_FILM else "AR_RAY_PX " if live.get("aq","") in AR_FILM else ("AQ_RAY_PX " if live.has("aq") else "AP_RAY_PX "),live.get("aq",live.get("ap"))," ",_frame," ",start," ",end," ",contact)


func _ap_frame(id: String, foe: Fighter, live: Dictionary) -> void:
	live.focus_ap = Vector3.INF
	live.link_now = false
	var c: Node = live.get("actor") if is_instance_valid(live.get("actor")) else null
	if c==null or c.cast_id!=live.wanted or c.ev!=live.receipt or c.source!=m.wizard(0).f:
		return
	if live.take=="ray":
		if _ap_jet(c,live):
			live.hold.ticks += 1
			live.hold.seconds = c.held
			if _ap_contact(c,foe):
				live.hold.contacts += 1
		elif live.hold.released and c.held<0.0 and c.jet.is_empty():
			live.hold.stopped = true
	if live.take=="cross":
		_ap_enter(id,c,live)
	var p: SolidPieces.Piece = live.get("projectile")
	if is_instance_valid(p) and p.in_flight() and p.cast==live.wanted and p.caster==c.source:
		if p.mass_kg>live.m0 and p.radius>live.r0:
			live.growth_ap = true
	if live.hits.is_empty():
		return
	var first: Dictionary = live.hits[0]
	var h: HitEvent = first.event
	var limb: VoxelPart = first.limb
	var n: Dictionary = live.notes
	var who := foe.get_instance_id()
	if not first.queued or n.get("pressure")!=who or not is_instance_valid(limb) or limb.fighter!=foe:
		return
	var size_on_body: bool = foe.get_meta(&"measure_owner",0)==live.owner and foe.torso.get_meta(&"measure_limb_owner",0)==live.owner \
		and float(foe.torso.get_meta(&"measure_bulk",0.0))>1.0 and foe.torso.mass>live.torso_mass and Knockback.body_mass(foe)>live.original
	if size_on_body:
		live.peak = maxf(live.peak,Knockback.body_mass(foe)-float(live.original))
	match id:
		"necromancy+size","size+necromancy":
			if not live.has("bone") or live.bone.state!=SolidPieces.GONE or c.frames.size()!=1:
				return
			var row: Dictionary = c.frames[0]
			var w: Variant = row.w
			if not is_instance_valid(w) or w.pair!=c or w.dead or w.growth<0.95 or not w.from_bone.is_equal_approx(live.bone.pos):
				return
			var height: float = w.shape.size.y
			live.solid_ap = w.collision_layer!=0 and height>1.45
			if id=="necromancy+size":
				var brace: Dictionary = c.sizes.get(who,{})
				if size_on_body and row.victim==foe and brace.get("w")==w and row.mode=="bear" and foe.slow_timer>0.0 and foe.slow_factor<0.5:
					live.bearing = true
					live.focus_ap = w.global_position+UP*0.97
			else:
				live.range_ap = float(row.k)
				if not is_equal_approx(height,1.71*float(row.k)*float(w.growth)):
					return
				if n.get("toppled")==who and foe.state=="down" and c.flattened.has(who) and live.hits.size()>=2:
					live.stomp = true
				if live.get("stomp",false) or (n.get("swat")==who and live.hits.size()>=2):
					live.bearing = true
					live.focus_ap = w.global_position+UP*height*0.65
		"size+blades":
			var cut := float(h.get_meta(&"depth_k",0.0))
			if h.kind=="cut" and h.get_meta(&"wax_cast",-1)==live.owner and h.get_meta(&"wax_receipt",false) and not h.has_meta(&"prior_stage") \
					and not limb.severed and float(first.result.get("dmg",0.0))>0.0 and cut>0.0 and is_equal_approx(cut,float(n.get("depth",0.0))):
				live.range_ap = float(n.scale_hit)
				live.peak = cut
				if not c.pops.is_empty():
					live.focus_ap = limb.global_position
		"lightning+size":
			var fall: Dictionary = c.changes.get(who,{})
			if size_on_body and n.get("giant")==who and foe.state=="down" and h.charge_e>0.0 and not fall.is_empty() and not fall.done:
				live.lane_ap = float(fall.span)
				live.focus_ap = fall.floor_at+fall.axis*fall.span*0.45+UP*0.1
		"size+lightning":
			if n.get("limp")==who and foe.state=="down" and h.charge_e>0.0 and not h.get_meta(&"current_link",true) and not size_on_body:
				live.range_ap = float(n.get("reach_at_contact",0.0))
				live.peak = h.charge_e
				live.focus_ap = limb.global_position
				for arc: Dictionary in c.arcs:
					if not arc.link or not is_instance_valid(live.iron):
						continue
					var local: Vector3 = live.iron.whole_shape.to_local(arc.b).abs()
					if local.x<=0.135 and local.z<=0.135 and local.y<=0.96:
						live.link_ap = true
						live.link_now = true
						live.focus_ap = arc.b
		"levitation+size":
			if live.take=="ray":
				# The towed lens stays between tip and target until release.
				for gate: Dictionary in c.gates:
					if gate.mode=="tow" and size_on_body and _ap_jet(c,live) and _ap_contact(c,foe):
						var centre: Vector3 = c.jet.from.move_toward(c.jet.to,minf(c.cfg.tow_m,c.jet.from.distance_to(c.jet.to)*0.64))
						if gate.at.is_equal_approx(centre):
							live.towed = gate.id
							live.focus_ap = gate.at
					elif gate.mode=="park" and live.hold.released and gate.id==live.get("towed",-1) and n.get("parked")==gate.at:
						live.bearing = true
			elif size_on_body and (live.take=="cross" or n.has("parked")):
				for gate: Dictionary in c.gates:
					if gate.mode=="park" and gate.end>c.age and gate.at.distance_to(h.point)<float(gate.r)+0.11:
						live.bearing = true
						live.focus_ap = gate.at
	if live.focus_ap.is_finite():
		live.effect_ap = true


func _ap_view(id: String, foe: Fighter, live: Dictionary, cut: bool) -> void:
	var focus := foe.torso.global_position
	if live.take=="cross":
		focus = focus.lerp(live.mid+UP,0.49)
	if id=="size+illusion":
		focus += UP*0.42
	if id=="size+necromancy":
		focus += UP*0.55
	if id=="size+shadow":
		focus += UP*0.47
	elif id in ["arcane+size","size+life"] and live.take!="cross":
		focus -= UP*0.36
	elif id=="blood+size" and live.take!="cross":
		focus += UP*0.21
	# This lane is at z=5. Keep the camera inside the outer arcade.
	# Watch crossings from the defender's side so the row cannot mask entry.
	var side := 1.0 if live.take=="cross" else -1.0
	var eye := focus+Vector3(-2.52,1.13,1.86)
	var lens := 56.0
	if live.take=="cross":
		eye = focus+Vector3(2.95,1.15,1.88)
		lens = 62.0
	if id.contains("necromancy"):
		eye = focus+Vector3(side*3.4,1.2,1.8)
		lens = 66.0
	elif id=="lightning+size":
		eye = focus+Vector3(side*4.4,2.41,1.49)
		lens = 57.0
	if (id in ["gravity+size","gravity+shadow","gravity+necromancy","gravity+illusion","gravity+time","gravity+arcane","gravity+blood","gravity+life","gravity+alchemy","gravity+animation","gravity+chaos","chaos+gravity","gravity+levitation","gravity+lightning","gravity+metal","gravity+light","gravity+nature","gravity+psychic","gravity+sound"] and live.take!="ray") or (id=="gravity+beasts" and live.take=="close"):
		focus += UP*0.66
		eye = focus+Vector3(side*3.82,1.03,1.87)
		lens = 66.0
	if id=="size+space" and live.take=="cross":
		focus += UP*0.80
		eye = focus+Vector3(side*3.92,1.48,1.87)
		lens = 70.0
	if live.take=="ray":
		# Preserve the true endpoints and both fighters for every AS Ray.
		# Keep the caster's hat in frame and stay inside the pillars.
		focus = focus.lerp(m.wizard(0).f.torso.global_position,0.50)
		eye = focus+Vector3(-0.5,5.35,1.8)
		lens = 73.0
	eye.z = minf(eye.z,Tuning.f("court.size_z_m")*0.5-1.10)
	if live.has("vw"):
		if live.take=="ray":
			# High three-quarter view. Look across the smoke, never through it.
			eye = focus+Vector3(-0.32,4.95,1.8)
			lens = 69.0
			if id=="alchemy+illusion":
				# The same gold vein marks the ray and the floor. Keep the
				# real tiles in shot, below the held path rather than behind it.
				# Leave both heads in frame throughout the initial recoil.
				focus -= UP*0.11
				eye = focus+Vector3(0.0,0.41,2.72)
				lens = 103.0
			elif id=="space+chaos":
				eye = focus+Vector3(0.0,6.64,1.78)
				lens = 70.0
			elif id=="space+light":
				# Show both fighters and separate the held wand stream
				# from the lower row of moving exits and returning light.
				eye = focus+Vector3(0.0,3.60,1.88)
				lens = 71.0
			elif id=="size+beasts":
				# Separate the low moving ribbon from the paid jet above it.
				eye = focus+Vector3(-0.32,3.06,1.88)
				lens = 84.0
			elif id=="life+psychic":
				# A side view keeps the real pods near face height above the wand line.
				eye = focus+Vector3(0.0,0.24,-2.58)
				lens = 93.0
			elif id in ["nature+arcane","nature+life","nature+blood","nature+light"] or id in DP_RACES:
				# Look across the jet, with the live furrow clearly below it.
				eye = focus+Vector3(0.0,0.87,-2.58)
				lens = 92.0
			elif id=="nature+earth":
				# Look from the fountain side, across the actual hold.
				# The rising slab faces stay below the hand-to-rival line.
				eye = focus+Vector3(0.0,2.46,-2.40)
				lens = 83.0
			elif id in ["ice+nature","water+nature"]:
				# Look horizontally across the actual channel, clear of the ice bed and foliage.
				eye = focus+Vector3(0.0,-0.10,-2.50)
				lens = 93.0
			elif id in ["illusion+fire","ice+illusion"]:
				# From the fountain side the longest duplicate flame is
				# behind the real hit. Leave space for the refracted fighter.
				eye = focus+Vector3(0.0,-0.10,-2.50)
				lens = 93.0
			elif id=="chaos+water":
				# Keep both the bright liquid reflection on the floor and
				# the airborne line visible from the side of this lane.
				eye = focus+Vector3(-0.22,0.87,1.88)
				lens = 108.0
			elif id in ["beasts+ice","chaos+ice"]:
				# Look across the skater's sheet to separate it from the overhead beam.
				eye = focus+Vector3(-0.32,0.98,1.88)
				lens = 108.0
		elif live.take=="cross" and id in ["water+animation","animation+telekinesis"]:
			eye = focus+Vector3(0.0,5.62,1.82)
			lens = 76.0
		elif live.take=="cross" and (id in LM_FILM or id in NO_FILM or id in PQ_FILM) and id.begins_with("beasts+"):
			eye = focus+Vector3(0.61,4.91,1.8)
			lens = 69.0
		elif live.take=="cross" and id in ["size+beasts","beasts+size","beasts+earth","beasts+blades","beasts+metal","beasts+lightning"]:
			eye = focus+Vector3(0.61,4.91,1.8)
			lens = 69.0
		elif id in ["psychic+illusion","light+illusion"]:
			# Keep the viewer and the distant copy on opposite sides of the same frame.
			focus = foe.torso.global_position.lerp(m.wizard(0).f.torso.global_position,0.48)
			eye = focus+Vector3(0.0,3.7,2.12)
			lens = 76.0
		elif id=="space+beasts" and live.take=="close":
			var hunter: Node = live.get("actor")
			if is_instance_valid(hunter) and not hunter.gates.is_empty():
				var gate: Dictionary = hunter.gates.front()
				focus = gate.exit.lerp(gate.at+UP*0.22,0.5)
			eye = focus+Vector3(-4.72,3.31,0.42)
			lens = 72.0
		elif id in ["space+illusion","space+time","space+light","space+levitation", "space+psychic", "space+blood", "space+alchemy", "space+animation", "space+arcane","space+lightning", "space+metal", "space+nature", "space+life", "space+sound", "space+chaos", "chaos+space"] and live.take=="close":
			eye = focus+Vector3(0.68,2.27,4.41)
			lens = 72.0
			if id in CP_DEAL:
				var dealer: Node = live.get("actor")
				if is_instance_valid(dealer):
					var channel := _cp_channel(id,dealer)
					if is_instance_valid(channel) and not channel.marks.is_empty():
						var lead: Dictionary = channel.marks[0]
						focus = lead.exit.lerp(lead.at+UP*0.22,0.5)
				eye = focus+Vector3(-4.43,3.21,0.32)
				lens = 72.0
			if id in ["space+animation","space+alchemy"]:
				# Keep the sideways mouth and its ground marker in the frame.
				var freight: Node = live.get("actor")
				if is_instance_valid(freight) and not freight.marks.is_empty():
					var pending: Dictionary = freight.marks[0]
					focus = pending.exit.lerp(pending.at+UP*0.22,0.5)
				eye = focus+Vector3(-3.9,3.16,0.51)
				lens = 69.0
		elif id=="gravity+beasts" and live.take=="close":
			# Hold the near lens on the entire vertical fall before following the rider.
			focus = foe.torso.global_position+UP*0.91
			var dropping: Node = live.get("actor")
			if is_instance_valid(dropping) and dropping.sky and not dropping.marks.is_empty():
				focus = dropping.marks[0].at+UP*float(dropping.cfg.drop_m)*0.5
			eye = focus+Vector3(-4.42,0.51,1.7)
			lens = 69.0
		elif id in VW_BENCH or id in VW_WISP or id=="levitation+shadow" or (id in XY_FILM and id!="gravity+shadow") or (id in BOTH_FILM and id not in ["gravity+necromancy","gravity+illusion","gravity+arcane","gravity+blood","gravity+life","gravity+alchemy","gravity+animation","gravity+chaos","chaos+gravity","gravity+levitation","gravity+lightning","gravity+metal","gravity+light","gravity+nature","gravity+psychic","gravity+sound"]):
			eye = focus+Vector3(3.17 if live.take=="cross" else -2.7,1.93,2.01)
			lens = 66.0
		eye.z = minf(eye.z,Tuning.f("court.size_z_m")*0.5-1.10)
	if live.take=="ray":
		if id=="levitation+chaos" and live.notes.has("carried"):
			# Follow the opponent back to the gate. Preserve both physical endpoints.
			focus = m.wizard(0).f.torso.global_position.lerp(foe.torso.global_position,0.50)
			eye = focus+Vector3(-0.05,2.18,1.21)
			lens = 57.0
		elif id=="alchemy+levitation":
			# Look across the beam at chest height. Keep the rising coils
			# on the actual floor, visibly separate from the held stream.
			eye = focus+Vector3(0.0,0.58,-3.52)
			lens = 79.0
		elif id=="alchemy+chaos":
			eye = focus+Vector3(-0.12,6.77,1.53)
			lens = 69.0
	if id=="arcane+animation" and live.take=="close":
		# The projectile hits the rival while the guard returns to its owner.
		focus = live.before.lerp(m.wizard(0).f.torso.global_position,0.38)
		eye = focus+Vector3(0.14,4.08,-3.97)
		lens = 65.0
	if id=="animation+arcane" and live.take=="close":
		# Show both sides of the impact and the actual plane of the stone.
		focus = live.before+Vector3.RIGHT*0.39
		eye = focus+Vector3(-1.87,0.87,2.81)
		eye.z = minf(eye.z,Tuning.f("court.size_z_m")*0.5-1.10)
		lens = 62.0
	if id=="light+animation" and live.take=="close":
		# Frame the optical line hitting the bench, its run and the body it hits.
		focus = foe.torso.global_position.lerp(m.wizard(0).f.torso.global_position,0.26)
		eye = focus+Vector3(-0.26,1.80,2.64)
		lens = 67.0
		eye.z = minf(eye.z,Tuning.f("court.size_z_m")*0.5-1.10)
	if id=="gravity+light" and live.take=="close":
		# Track the midpoint of the real warning, from floor to star.
		focus = foe.torso.global_position+UP*0.95
		var pending_star: Node = live.get("actor")
		if is_instance_valid(pending_star) and pending_star.sky and not pending_star.marks.is_empty():
			focus = pending_star.marks[0].at+UP*float(pending_star.cfg.drop_m)*0.5
		eye = focus+Vector3(-4.46,0.44,1.76)
		lens = 69.0
		eye.z = minf(eye.z,Tuning.f("court.size_z_m")*0.5-1.10)
	if (id in FW_CHAIR or id=="sound+alchemy") and live.take=="ray":
		focus = foe.torso.global_position.lerp(m.wizard(0).f.torso.global_position,0.5)-UP*0.08
		eye = focus+Vector3(-0.16,1.08,-3.71)
		lens = 71.0
	if id in FW_CHAIR+["sound+animation","beasts+fire","fire+beasts"] and live.take=="close":
		var seat_focus: Vector3 = foe.torso.global_position.lerp(m.wizard(0).f.torso.global_position,0.22)-UP*0.29
		focus = seat_focus
		eye = focus+Vector3(-1.37,0.79,3.18)
		lens = 66.0
		eye.z = minf(eye.z,Tuning.f("court.size_z_m")*0.5-1.03)
	if (id in DP_SKY or id=="gravity+sound") and live.take=="close":
		focus = foe.torso.global_position+UP*0.95
		var pending_drop: Node = live.get("actor")
		if is_instance_valid(pending_drop) and pending_drop.sky and not pending_drop.marks.is_empty():
			focus = pending_drop.marks[0].at+UP*float(pending_drop.cfg.drop_m)*0.5
		eye = focus+Vector3(-4.46,0.44,1.76)
		lens = 69.0
		eye.z = minf(eye.z,Tuning.f("court.size_z_m")*0.5-1.10)
	if id in DP_RACES and live.take=="close":
		focus = foe.torso.global_position.lerp(m.wizard(0).f.torso.global_position,0.20)-UP*0.29
		eye = focus+Vector3(-0.47,1.54,2.57)
		lens = 68.0
		eye.z = minf(eye.z,Tuning.f("court.size_z_m")*0.5-1.10)
	if id=="gravity+time" and live.take=="close":
		# Fit the full 3.91 m drop and its floor marker in the same shot.
		focus = foe.torso.global_position+UP*0.86
		eye = focus+Vector3(-4.31,0.41,1.82)
		lens = 64.0
		eye.z = minf(eye.z,Tuning.f("court.size_z_m")*0.5-1.10)
	var pose := Transform3D(Basis.IDENTITY,eye).looking_at(focus,UP)
	close.global_transform = pose if cut else close.global_transform.interpolate_with(pose,0.061)
	close.fov = lens
	close.current = true


func _ap_drawn(cam: Camera3D, foe: Fighter, live: Dictionary) -> void:
	if live.take=="ray":
		_ap_ray_drawn(cam,foe,live)
	if not live.focus_ap.is_finite() or not cam.is_position_in_frustum(live.focus_ap) or not cam.is_position_in_frustum(foe.torso.global_position):
		return
	if not live.has("effect_start"):
		live.effect_start = _frame
	if live.get("link_now",false) and live.relay_at<0:
		live.relay_at = _frame
	live.effect_end = _frame
	live.effect_frames += 1


func _ap_report(id: String, foe: Fighter, live: Dictionary, cb: Callable) -> void:
	var tag := id+" "+String(live.take)
	if cb.is_valid():
		RenderingServer.frame_post_draw.disconnect(cb)
	var stats: Dictionary = live.render
	var profile := "headless" if DisplayServer.get_name()=="headless" else ("stills" if stills!="" else "render")
	var n: Dictionary = live.notes
	var order_ok: bool = live.get("launched",false) and live.has("owner") and n.get("pressure")==foe.get_instance_id() and n.get("paid_off")==foe
	var ok := check(order_ok and not live.hits.is_empty(),"ap paid and attributed "+tag)
	var spent := 0.0
	for hit: Dictionary in live.hits:
		var h: HitEvent = hit.event
		var r: Dictionary = hit.result
		spent += h.momentum()
		ok = check(hit.queued and hit.limb.fighter==foe and h.momentum()>0.0 and not r.is_empty() and not r.get("blocked",false) \
			and not r.get("stopped",false) and not r.get("stone",false) and not r.get("clot",false) and not r.get("cocoon",false),"ap queued receiver "+tag) and ok
	var expected := 1
	if live.take=="ray":
		var hold: Dictionary = live.hold
		if id.contains("lightning"):
			expected += int(hold.pulses)
			ok = check(hold.pulses>0 and live.hits.all(func(q): return q.event.charge_e>0.0),"ap sustained charge "+tag) and ok
		ok = check(hold.ticks==195 and hold.contacts>=96 and hold.seconds>=1.6 and hold.released and hold.stopped,"ap controller hold "+tag) and ok
		# Size-first beams scale by contact distance, with no flying hull.
		if id.begins_with("size+"):
			ok = check(is_equal_approx(float(n.get("bone_size" if id=="size+necromancy" else "scale_hit",0.0)),Tuning.f("size.max_scale")),"ap full range Ray "+tag) and ok
		if id=="size+necromancy":
			ok = check(live.get("stomp",false) and n.has("stamping"),"ap Ray stomp "+tag) and ok
		if id=="size+lightning":
			ok = check(live.get("link_ap",false) and n.has("links"),"ap Ray relay "+tag) and ok
		if profile=="render":
			ok = check(stats.spans>=30 and stats.contacts>=24 and stats.both>=24,"ap drawn Ray "+tag) and ok
	ok = check(spent>0.0 and spent<=float(live.get("cap",0.0))+0.001 and (id=="size+necromancy" or live.hits.size()==expected),"ap paid budget "+tag) and ok
	if live.take=="cross":
		ok = check(live.entry and live.get("clear",false) and live.get("first_approach",0.0)>0.32 and live.get("first_pressure",0.0)>live.get("alarm",INF),"ap crossed armed row "+tag) and ok
	elif live.take!="ray" and id.begins_with("size+"):
		ok = check(live.growth_ap,"ap growing hull and mass "+tag) and ok
	var effect: bool = live.effect_ap
	match id:
		"necromancy+size":
			effect = effect and live.solid_ap and live.bearing and n.has("free") and not foe.has_meta(&"measure_owner")
		"size+necromancy":
			effect = effect and live.solid_ap and live.bearing and (live.take!="wide" or (live.get("stomp",false) and n.has("stamping")))
		"size+blades":
			effect = effect and not n.has("finished") and live.peak>0.0
		"lightning+size":
			effect = effect and live.get("lane_ap",0.0)>0.25 and n.get("landed_mass")==foe.get_instance_id()
		"size+lightning":
			effect = effect and live.range_ap>0.0 and (live.take!="wide" or (live.get("link_ap",false) and n.has("links")))
		"levitation+size":
			effect = effect and live.bearing and live.peak>0.0
	ok = check(effect,"ap physical response "+tag) and ok
	if profile=="render":
		ok = check(stats.lens>=6 and stats.victim>=6 and live.effect_frames>=2,"ap drawn response "+tag) and ok
		if live.take=="close" and live.has("projectile"):
			ok = check(stats.carrier>0,"ap drawn carrier "+tag) and ok
		if id=="size+lightning" and live.take in ["wide","ray"]:
			ok = check(live.relay_at>=0,"ap drawn relay "+tag) and ok
	print("AP_LENS ",JSON.stringify({"id":id,"angle":live.take,"form":live.receipt.spec.form,"serial":live.wanted,"scene":OS.get_environment("PAIR_SCENE"),
		"profile":profile,"samples":stats,"physics_hz":Engine.physics_ticks_per_second,"verified":ok,"hits":live.hits.size(),"effect":live.effect_frames,
		"first":live.get("effect_start",-1),"last":live.get("effect_end",-1),"range":live.range_ap,"peak":live.peak,"entry":live.entry,
		"hold":live.get("hold",{}),"approach":live.get("first_approach",0.0),"prone":live.get("stomp",false),"relay":live.get("link_ap",false),"relay_at":live.relay_at,"notes":live.at}))


# AQ uses the same real pen, paid controller releases, HitQueue observer,
# camera and beam projection as AP. Only light and worn equipment are staged.
func _aq_gap(id: String, near_shot: bool) -> float:
	if id=="alchemy+chaos" and OS.get_environment("PAIR_SCENE")=="dj_ray":
		# Keep the caster beyond the final link of the four-bead chain.
		return 8.54
	if id in AV_FILM or id in AW_FILM or id in XY_FILM or id in BOTH_FILM:
		if OS.get_environment("PAIR_SCENE") in ["av_ray","aw_ray","ax_ray","ay_ray","bb_ray","bc_ray","bd_ray","be_ray","bf_ray","bg_ray","bh_ray","bi_ray","bj_ray","bk_ray","bl_ray","bm_ray","bn_ray","bo_ray","bp_ray","bq_ray","br_ray","bs_ray","bt_ray","bu_ray","bv_ray","bw_ray","bx_ray","by_ray","bz_ray","ca_ray","cb_ray","cc_ray","cd_ray","ce_ray","cf_ray","cg_ray","ch_ray","ci_ray","cj_ray","ck_ray","cl_ray","cm_ray","cn_ray","co_ray","cp_ray","cq_ray","cr_ray","cs_ray","ct_ray","cu_ray","cv_ray","cw_ray","cx_ray","cy_ray","cz_ray","da_ray","db_ray","dc_ray","dd_ray","de_ray","df_ray","dg_ray","dh_ray","di_ray","dj_ray","dk_ray","dl_ray","dm_ray","dn_ray","do_ray","dp_ray","dq_ray","dr_ray","ds_ray","dt_ray"]:
			return 6.52
		return 4.39 if near_shot else 7.48
	if id in AU_FILM:
		if id=="size+chaos":
			return 3.87 if near_shot else 8.58
		return 4.43 if near_shot else 7.61
	if id in AT_FILM:
		if id=="size+space":
			if OS.get_environment("PAIR_SCENE")=="at_ray":
				return 4.65
			return 3.19 if near_shot else 8.61
		if id=="space+size":
			return 5.3 if near_shot else 6.2
		return 4.18 if near_shot else 7.65
	if id=="gravity+size":
		return 4.8 if near_shot else 6.0
	if id=="arcane+size":
		return 3.8 if near_shot else 5.2
	if near_shot:
		return 3.1 if id=="size+metal" else 4.18
	if id=="size+psychic":
		return 6.0 # same sight line as the paid opposing Rune test
	if id=="metal+size":
		return 6.2 # avoid firing a heavy spool at the floor
	if id=="shadow+size":
		return 7.0
	return 9.83


func _aq_stage(id: String, foe: Fighter, live: Dictionary) -> void:
	live.aq = id
	if id in AV_FILM or id in AW_FILM or id in XY_FILM or id in BOTH_FILM:
		if id in XY_FILM:
			_xy_stage(id,foe,live)
		elif id in BOTH_FILM:
			_bb_stage(id,foe,live)
		# Turn with the normal look input and expose the cloak. The blade's
		# first swept contact still has to open the fabric before it can lash.
		_vw_turn = (id=="blades+animation" and live.take in ["wide","close"]) or id=="shadow+psychic" or ((id in ["psychic+necromancy","psychic+beasts","psychic+illusion","psychic+time","psychic+space","nature+psychic"] or id in CT_EYES or id in ["psychic+arcane","nature+arcane","psychic+life","psychic+blood","psychic+light","psychic+gravity","psychic+alchemy","psychic+animation","psychic+chaos","chaos+psychic"]) and live.take=="cross")
		live["vw"] = true
		if id in VW_BENCH and live.take=="cross":
			live.mid = live.before.slide(UP)+Vector3.LEFT*2.68
		if id in ["metal+shadow","shadow+metal"]:
			check(int(foe.armor_cells(["torso"]).on)>0,"vw actual iron "+id+" "+String(live.take))
	if id=="size+gravity" and live.take=="cross":
		# Begin outside the growing field. The opponent crosses using movement input.
		live.mid = live.before.slide(UP)+Vector3.LEFT*2.46
	if id=="gravity+size":
		live.drop_frames = 0
		if live.take=="cross":
			live.mid = live.before.slide(UP)+Vector3.LEFT*1.95
	if id=="arcane+size":
		live.limb_mass = {}
		for p: VoxelPart in foe.parts:
			live.limb_mass[p] = p.mass
		if live.take!="cross":
			live.aim_arm = foe.by_name.shinL
	if id=="blood+size" and live.take!="cross":
		live.aim_arm = foe.head
	if id=="size+arcane" and live.take=="cross":
		# A short step into the growing edge. A sustained rush can run
		# through this slow field before the pressure reverses the runner.
		live.mid = live.before.slide(UP)+Vector3.LEFT*1.68
	if id=="life+size" and live.take=="cross":
		# Inflation can touch a crossing wizard only during the opening window.
		live.mid = live.before.slide(UP)+Vector3.LEFT*1.65
	live.focus_ap = Vector3.INF
	live.relay_at = -1
	live.effect_frames = 0
	live.range_aq = 0.0
	live.peak = 0.0
	live.entry = false
	live.proof = {}
	live.growth = false
	live.response = false
	live.launched = false
	live.effect_name = ""
	if live.take=="ray":
		live.hold = {"ticks":0,"contacts":0,"seconds":0.0,"released":false,"stopped":false,"pulses":0}
	if id=="psychic+size":
		live.rod = m.wizard(1).held_wand()
		check(is_instance_valid(live.rod) and live.rod.holder==foe,"aq defender has a wand")
	if id=="size+metal" and live.take=="close":
		check(int(foe.armor_cells(["torso"]).on)>0,"aq real worn plate")
	if id=="shadow+size":
		# An ordinary courtyard lamp. The actor must discover it and project
		# onto valid ground. No alteration of the actor's shadow selection.
		var lamp := OmniLight3D.new()
		lamp.name = "SundialLamp"
		m.court.add_child(lamp)
		lamp.global_position = live.before + (Vector3(2.7,0.92,0.0) if live.take in ["wide","ray"] else Vector3(0.18,3.8,0.0))
		lamp.light_energy = 14.0
		lamp.omni_range = 15.0
		live.lamp = lamp.get_instance_id()


func _aq_release(id: String, c: Node, live: Dictionary) -> void:
	if live.has("vw"):
		_vw_release(id,c,live)
		return
	var read: RecognitionResult = c.ev.result
	var slot := 0 if id.begins_with("size+") else 1
	if read==null or read.glyphs.size()!=2 or read.glyphs[slot].symbol!="less_than" or read.glyphs[slot].polarity==RecognitionResult.Polarity.REVERSED:
		return
	if id in AU_FILM:
		_au_release(id,c,live)
		return
	if (id in ["psychic+size","arcane+size"] and c.small) or (id not in ["shadow+size","psychic+size","arcane+size"] and c.reverse):
		return
	if live.take=="ray":
		# Pinweight feeds a row of real projectiles down its held stream.
		var feed: bool = c.thrown.is_empty()
		if id=="metal+size":
			feed = c.sent>0 and c.thrown.any(func(p): return p.cast==c.cast_id and p.caster==c.source and p.has_meta(&"pin_j"))
		live.launched = c.spec.form=="beam" and feed and _ap_jet(c,live)
		c.tree_exiting.connect(func() -> void:
			if live.hold.released and c.held<0.0 and _film_stream(c).is_empty():
				live.hold.stopped = true)
		return
	if live.take=="cross":
		if c.spec.form!="wall" or not c.thrown.is_empty():
			return
		if id=="gravity+size":
			live.alarm = Tuning.f("combo.gravity_drop_delay_s")
			live.launched = c.sky and c.marks.size()>=3 and c.marks.all(func(q): return q.at.is_finite() and q.due>c.age)
			return
		# The gaze wall catches a sight line rather than waiting for a footfall.
		if id=="psychic+size":
			live.launched = not c.pane.is_empty() and c.pane.r>0.0 and c.pane.at.is_finite()
			live.entry = live.launched
			return
		live.alarm = float(c.cfg.arm_s)
		if c.age>=live.alarm or not c.struck.is_empty():
			return
		match id:
			"metal+size": live.launched = c.rack.size()>=3 and c.sent==0
			"shadow+size": live.launched = c.teeth.size()>=3
			"arcane+size": live.launched = c.sites.size()>=3 and c.sites.all(func(q): return q.at.is_finite() and q.ready>c.age)
			"blood+size": live.launched = c.line.size()>=3 and c.cross_at>c.age and c.line.all(func(q): return q.at.is_finite() and q.r>0.0)
			_: live.launched = c.marks.size()>=3 and c.marks.all(func(q): return q.at.is_finite() and q.due>c.age)
		return
	if id=="sound+size":
		live.launched = c.spec.form=="bolt" and c.thrown.is_empty() and not c.wave.is_empty() and c.wave.reach>0.0 and c.wave.b.is_finite()
		return
	if id=="space+size":
		live.launched = c.spec.form=="bolt" and c.thrown.is_empty() and c.marks.size()==1 and c.marks[0].due>c.age and c.marks[0].gate.passes==0 and c.marks[0].exit.is_finite()
		return
	if id=="gravity+size":
		live.launched = c.sky and c.spec.form=="bolt" and c.thrown.is_empty() and c.marks.size()==1 and c.marks[0].due>c.age and c.marks[0].at.is_finite()
		return
	if c.spec.form!="bolt" or c.thrown.size()!=1:
		return
	var p: SolidPieces.Piece = c.thrown[0]
	if not p.in_flight() or p.cast!=c.cast_id or p.caster!=c.source or p.get_meta(&"unique_pair",null)!=c:
		return
	live.projectile = p
	live.r0 = p.radius
	live.m0 = p.mass_kg
	live.launched = not id.begins_with("size+") or p.has_meta(&"waxing_lens")


func _aq_enter(id: String, c: Node, live: Dictionary) -> void:
	# An overhead wall falls once. Cross the warning before it hits.
	if id=="gravity+size":
		if not live.has("clear") and c.age>=live.alarm*0.33 and c.age<live.alarm:
			live.clear = c.struck.is_empty() and live.hits.is_empty() and not live.notes.has("pressure")
			live.entry = c.marks.size()>=3 and c.marks.all(func(q): return q.due>c.age)
			_step_in_until = clock+roundi(HZ*0.65)
		return
	var step_at := 0.30 if id=="life+size" else 0.79
	if id=="size+arcane":
		step_at = 0.61
	if not live.has("alarm") or live.has("clear") or c.age<maxf(step_at,live.alarm):
		return
	match id:
		"size+arcane": live.entry = c.skins.size()>=3 and c.skins.all(func(q): return q.born>=live.alarm and q.end>c.age and q.reach>0.0)
		"metal+size": live.entry = c.rack.size()>=3 and c.sent==0
		"shadow+size": live.entry = c.teeth.size()>=3
		"arcane+size": live.entry = c.sites.size()>=3 and c.sites.all(func(q): return q.ready<=c.age) and c._touched.is_empty()
		"blood+size":
			# HotBlood moves cross_at to the next scheduled scan. Require a completed
			# scan after arming and an intact line before driving the rival into it.
			var scanned: float = c.cross_at-float(c.cfg.scan_s)
			live.entry = c.line.size()>=3 and scanned+0.00001>=live.alarm and scanned<=c.age+0.00001 and c.cross_at>=c.age and c.line.all(func(q): return q.at.is_finite() and q.r>0.0)
		_: live.entry = c.fields.size()>=3 and c.fields.all(func(q): return q.t>=live.alarm and q.end>c.age)
	live.clear = live.hits.is_empty() and not live.notes.has("pressure") and c.struck.is_empty()
	_step_in_until = clock+roundi(HZ*1.05)


func _aq_answer(foe: Fighter, live: Dictionary) -> void:
	# Use the real rival pen while the original camera and receipts keep ticking.
	_drawing = true
	var rune: Node = await rival_casts(m,["less_than","eye"],"rune")
	_drawing = false
	if not is_instance_valid(rune) or rune.spec.subject!="size" or rune.spec.payload!="psychic" or rune.spec.form!="rune" or rune.source!=foe or rune.cast_id==live.wanted:
		return
	if rune.ev.slot!=1 or rune.ev.stroke==null or not rune.home.room.paid(rune.ev) or rune.trap.is_empty() or not rune.ev.has_meta(&"scale_vertigo"):
		return
	var intended: Vector3 = (rune.ev.get_meta(&"scale_vertigo")-foe.torso.global_position).slide(UP)
	var actual: Vector3 = (rune.trap.at-foe.torso.global_position).slide(UP)
	var expected: Vector3 = intended*Tuning.f("combo.vertigo.range_mult")
	if live.notes.has("placement") and intended.length()>3.0 and actual.distance_to(expected)<0.08 and actual.length()<intended.length():
		live.proof["intended_m"] = intended.length()
		live.proof["actual_m"] = actual.length()
		live.proof["rival_cast"] = rune.cast_id
		live.proof["rune_frame"] = _frame
		live.reply_at = rune.trap.at


func _aq_frame(id: String, foe: Fighter, live: Dictionary) -> void:
	live.focus_ap = Vector3.INF
	var c: Node = live.get("actor") if is_instance_valid(live.get("actor")) else null
	if c==null or c.cast_id!=live.wanted or c.ev!=live.receipt or c.source!=m.wizard(0).f:
		return
	if live.has("vw"):
		_vw_frame(id,c,foe,live)
		return
	if live.take=="ray" and id in AU_FILM:
		_au_tick(c,foe,live)
	elif live.take=="ray":
		if _ap_jet(c,live):
			live.hold.ticks += 1
			live.hold.seconds = c.held
			if _ap_contact(c,foe):
				live.hold.contacts += 1
		elif live.hold.released and c.held<0.0 and _film_stream(c).is_empty():
			live.hold.stopped = true
	elif live.take=="cross":
		if id in AU_FILM:
			_au_cross(id,c,live)
		else:
			_aq_enter(id,c,live)
		if id=="size+arcane" and live.get("clear",false) and not live.has("step_end") and live.hits.is_empty():
			var advance := float(live.before.x)-foe.torso.global_position.x
			if advance>=0.38:
				# Release only movement input. Never change velocity or pose.
				_step_in_until = -1
				live.step_end = c.age
				live.proof["step_m"] = advance
	var p: SolidPieces.Piece = live.get("projectile")
	if is_instance_valid(p) and p.in_flight() and p.cast==live.wanted and p.caster==c.source and p.mass_kg>live.m0 and p.radius>live.r0:
		live.growth = true
	if live.hits.is_empty():
		return
	var hit: Dictionary = live.hits[0]
	var limb: VoxelPart = hit.limb
	if not hit.queued or not is_instance_valid(limb) or limb.fighter!=foe:
		return
	var n: Dictionary = live.notes
	var who := foe.get_instance_id()
	if id in AU_FILM:
		_au_response(id,c,foe,live,hit,limb)
		return
	if id in AT_FILM:
		_at_response(id,c,foe,live,hit,limb)
		return
	if id in AS_FILM:
		_as_response(id,c,foe,live,hit,limb)
		return
	if id in AR_FILM:
		_ar_frame(id,c,foe,live,hit,limb)
		return
	# A brow gaze reports the part and recipient via the grip; Pinweight
	# attaches directly in the queue callback without a second push.
	if id!="psychic+size" and n.get("pressure")!=who:
		return
	if id!="metal+size" and n.get("paid_off")!=foe:
		return
	var bulk := float(foe.torso.get_meta(&"measure_bulk",1.0))
	var measured: bool = foe.get_meta(&"measure_owner",0)==live.owner and foe.torso.get_meta(&"measure_limb_owner",0)==live.owner
	live.range_aq = float(n.get("scale_hit",0.0))
	match id:
		"size+levitation":
			var lift: Dictionary = c.changes.get(who,{})
			if not measured or bulk<=1.0 or foe.torso.mass<=live.torso_mass or lift.is_empty() or n.get("inflated")!=who:
				return
			var rise: float = foe.torso.global_position.y-lift.start.y
			if rise>0.10:
				live.proof["rise_m"] = maxf(live.proof.get("rise_m",0.0),rise)
				live.proof["bulk"] = bulk
				live.effect_name = "inflated_lift"
				live.focus_ap = foe.torso.global_position
		"metal+size":
			var pin: Dictionary = c.pins.get(who,{})
			if not measured or bulk>=1.0 or not pin.has("slug") or n.get("pinned")!=who:
				return
			var slug: SolidPieces.Piece = pin.slug
			if is_instance_valid(slug) and slug.state==SolidPieces.LODGED and slug.part==limb and slug.cast==live.wanted and slug.caster==c.source and slug in m.court.solid.pieces and foe.slow_timer>0.0 and foe.slow_factor<0.5:
				live.proof["slug_id"] = slug.id
				live.proof["bulk"] = bulk
				live.proof["brake"] = foe.slow_factor
				live.proof["fed"] = c.sent
				live.effect_name = "lodged_spool"
				live.focus_ap = slug.pos
		"size+metal":
			if live.take=="close":
				for tug: Dictionary in c.tugs:
					if tug.part==limb and n.get("plate")==limb.get_instance_id() and tug.tile.ad.get("forge_owner")==live.owner and tug.spent>0.0:
						live.proof["pull_mps"] = tug.spent
						live.effect_name = "worn_iron_pull"
						live.focus_ap = limb.to_global(tug.tile.lp)
			elif n.get("bare")==who and float(n.get("drive",0.0))>0.0 and live.range_aq>0.0 and not n.has("plate"):
				var travel: float = foe.torso.linear_velocity.x
				if travel>0.18:
					live.proof["speed_mps"] = maxf(live.proof.get("speed_mps",0.0),travel)
					live.effect_name = "bare_momentum"
					live.focus_ap = limb.global_position
		"psychic+size":
			var g: Variant = c.grips.get(who)
			if not is_instance_valid(g) or g.rod!=live.rod or n.get("staff")!=who or n.get("brow")!=limb or not is_instance_valid(live.rod):
				return
			if live.rod.holder==foe and live.rod.has_meta(&"aq_grip") and live.rod.mass>g.original.mass and live.rod.reach>g.original.reach and g.k>1.0 and not g.boxes.is_empty():
				var shape: Array = g.boxes[0]
				if is_instance_valid(shape[0]) and shape[0].shape.size.y>shape[2].y:
					live.proof["reach_k"] = maxf(live.proof.get("reach_k",1.0),g.k)
					live.proof["mass_kg"] = maxf(live.proof.get("mass_kg",0.0),live.rod.mass)
					live.effect_name = "weighted_staff"
					live.focus_ap = g.tip()
		"size+psychic":
			if c.viewer==foe and c.wound==hit.event and foe.get_meta(&"scale_vertigo",null)==c and c.age<c.until_s and n.has("distorted") and not n.has("averted"):
				live.proof["control_s"] = n.distorted
				live.effect_name = "distance_distortion"
				live.focus_ap = foe.head.global_position
				if live.take=="wide" and not live.has("answer_started"):
					live.answer_started = true
					_aq_answer.call_deferred(foe,live)
		"shadow+size":
			if not measured or n.has("dark") or not n.has("projected") or not c.changes.has(who):
				return
			for dial: Dictionary in c.dials:
				if dial.f!=foe or dial.pending or dial.sh.key!=live.lamp or not is_equal_approx(bulk,float(dial.k)):
					continue
				var grow: bool = live.take in ["wide","ray"]
				if dial.sh.grow==grow and (foe.torso.mass>live.torso_mass if grow else foe.torso.mass<live.torso_mass):
					live.proof["shadow_m"] = dial.sh.length
					live.proof["bulk"] = bulk
					live.effect_name = "long_shadow" if grow else "short_shadow"
					live.focus_ap = dial.sh.foot.lerp(dial.sh.tip,0.22)+UP*0.06
	if live.focus_ap.is_finite():
		live.response = true


func _aq_report(id: String, foe: Fighter, live: Dictionary, cb: Callable) -> void:
	if cb.is_valid():
		RenderingServer.frame_post_draw.disconnect(cb)
	var family := "dn " if id in DN_FILM else "do " if id in DO_FILM else "dr " if id in DR_FILM else "ds " if id in DS_FILM else "dt " if id in DT_FILM else "dp " if id in DP_FILM else "dq " if id in DQ_FILM else "dl " if id in DL_FILM else "dm " if id in DM_FILM else "dj " if id in DJ_FILM else "dk " if id in DK_FILM else "dh " if id in DH_FILM else "di " if id in DI_FILM else "df " if id in DF_FILM else "dg " if id in DG_FILM else "dd " if id in DD_FILM else "de " if id in DE_FILM else "db " if id in DB_FILM else "dc " if id in DC_FILM else "cz " if id in CZ_FILM else "da " if id in DA_FILM else "cx " if id in CX_FILM else "cy " if id in CY_FILM else "cv " if id in CV_FILM else "cw " if id in CW_FILM else "ct " if id in CT_FILM else "cu " if id in CU_FILM else "cr " if id in CR_FILM else "cs " if id in CS_FILM else "cp " if id in CP_FILM else "cq " if id in CQ_FILM else "cn " if id in CN_FILM else "co " if id in CO_FILM else "cl " if id in CL_FILM else "cm " if id in CM_FILM else "cj " if id in CJ_FILM else "ck " if id in CK_FILM else "ch " if id in CH_FILM else "ci " if id in CI_FILM else "cf " if id in CF_FILM else "cg " if id in CG_FILM else "cd " if id in CD_FILM else "ce " if id in CE_FILM else "cb " if id in CB_FILM else "cc " if id in CC_FILM else "bz " if id in BZ_FILM else "ca " if id in CA_FILM else "bx " if id in BX_FILM else "by " if id in BY_FILM else "bv " if id in BV_FILM else "bw " if id in BW_FILM else "bt " if id in BT_FILM else "bu " if id in BU_FILM else "br " if id in BR_FILM else "bs " if id in BS_FILM else "bp " if id in BP_FILM else "bq " if id in BQ_FILM else "bn " if id in BN_FILM else "bo " if id in BO_FILM else "bl " if id in BL_FILM else "bm " if id in BM_FILM else "bj " if id in BJ_FILM else "bk " if id in BK_FILM else "bh " if id in BH_FILM else "bi " if id in BI_FILM else "bf " if id in BF_FILM else "bg " if id in BG_FILM else "bd " if id in BD_FILM else "be " if id in BE_FILM else "bb " if id in BB_FILM else "bc " if id in BC_FILM else "ax " if id in AX_FILM else "ay " if id in AY_FILM else "av " if id in AV_FILM else "aw " if id in AW_FILM else "au " if id in AU_FILM else "at " if id in AT_FILM else "as " if id in AS_FILM else "ar " if id in AR_FILM else "aq "
	var tag := id+" "+String(live.take)
	var profile := "headless" if DisplayServer.get_name()=="headless" else ("stills" if stills!="" else "render")
	var stats: Dictionary = live.render
	var notes: Dictionary = live.notes
	var receipt: CastEvent = live.receipt
	var contacts := []
	var ok := check(live.launched and live.has("owner") and not live.hits.is_empty() and not notes.has("ward") and Engine.physics_ticks_per_second==120,family+"paid and attributed "+tag)
	var spent := 0.0
	var seen := {}
	for item: Dictionary in live.hits:
		var h: HitEvent = item.event
		var r: Dictionary = item.result
		var measured := h.momentum()
		# HitQueue keeps the leading event intact and passes the vector sum
		# to SpellHits.apply. The runner-up never receives its own landing.
		if id=="alchemy+chaos" and live.has("dj_combined") and h==live.dj_combined.blast:
			var paid_row: Dictionary = live.dj_combined.row
			ok = check(paid_row.ev==h and paid_row.get("merged",false) and paid_row.part==item.limb and paid_row.f==foe and paid_row.cast==live.wanted and paid_row.jv.distance_to(live.dj_combined.vector)<0.002 and absf(float(paid_row.J)-paid_row.jv.length())<0.002,"dj discharge vector "+tag) and ok
			measured = paid_row.J
		spent += measured
		ok = check(item.queued and not seen.has(h) and item.limb.fighter==foe and h.momentum()>0.0 and not r.is_empty() \
			and not r.get("blocked",false) and not r.get("stopped",false) and not r.get("stone",false) and not r.get("clot",false) \
			and not r.get("cocoon",false) and not r.get("deflected",false),family+"queued receiver "+tag) and ok
		seen[h] = true
		var actual: Vector3 = r.get("contact_point",h.point) if id in AU_FILM or live.has("vw") else h.point
		contacts.append({"part":String(item.limb.part_name),"point":[actual.x,actual.y,actual.z],"momentum":measured})
	var expected := 2 if id=="size+time" else 1
	if id in BOTH_FILM:
		if id=="necromancy+metal":
			live.proof["plate_m"] = live.get("plate_m",0.0)
			ok = check(live.proof.plate_m>0.1 and notes.has("claimed") and notes.has("plated"),family+"iron on rack "+tag) and ok
		expected = _bb_contacts(id,foe,live,contacts)
		ok = check(expected>0 and expected==live.hits.size(),family+"order contacts "+tag) and ok
	if id=="size+space":
		if live.effect_name=="announced_drop":
			expected = 2
			ok = check(notes.get("passed")==foe and notes.has("landed") and live.at.landed>live.at.passed and live.at.passed>live.at.announced and live.hits.size()==2 and live.hits[1].event.point.y<=float(notes.landed.y)+0.43,family+"landed on support "+tag) and ok
		elif live.take=="wide":
			ok = check(false,family+"long distance body transit "+tag) and ok
	if live.take=="ray":
		var hold: Dictionary = live.hold
		ok = check(hold.ticks==195 and hold.contacts>=96 and hold.seconds>=1.6 and hold.released and hold.stopped,family+"controller hold "+tag) and ok
		if id in ["blood+shadow","arcane+shadow"]:
			for item: Dictionary in live.hits.slice(1):
				var repeat: HitEvent = item.event
				if item.queued and ((id=="arcane+shadow" and repeat.get_meta(&"night_repeat",false)) or
						(id=="blood+shadow" and repeat.school=="blood" and repeat.kind=="cut" and repeat.wet>0.0 and not repeat.has_meta(&"red_eye"))):
					hold.pulses += 1
			expected += int(hold.pulses)
			ok = check(hold.pulses>0,family+"paid pulses "+tag) and ok
		if id=="lightning+shadow":
			expected += int(hold.pulses)
			ok = check(hold.pulses>0 and notes.has("sustain"),family+"charged pulses "+tag) and ok
		if id=="size+blood":
			expected += int(hold.pulses)
			ok = check(hold.pulses>0 and notes.has("sustain"),family+"confirmed blood pulses "+tag) and ok
		if id=="arcane+size":
			ok = check(notes.has("sustained"),family+"sustained joint "+tag) and ok
		if id=="size+metal":
			hold.pulses = int(notes.get("pulses",0))
			expected += int(hold.pulses)
			ok = check(hold.pulses>0,family+"confirmed iron pulses "+tag) and ok
		if id=="metal+size":
			ok = check(int(live.proof.get("fed",0))>=2,family+"live spool train "+tag) and ok
		if id=="psychic+size":
			ok = check(notes.has("second"),family+"sustained staff load "+tag) and ok
		if profile=="render":
			ok = check(stats.spans>=30 and stats.contacts>=24 and stats.both>=24,family+"drawn Ray "+tag) and ok
	elif live.take=="cross":
		if id in ["gravity+size","gravity+shadow","gravity+necromancy","necromancy+gravity","gravity+illusion","illusion+gravity","gravity+time","gravity+life","gravity+alchemy","gravity+animation","gravity+chaos","chaos+gravity","gravity+levitation","gravity+lightning","gravity+metal","gravity+light","gravity+nature","gravity+psychic","gravity+sound"]:
			ok = check(live.entry and live.get("clear",false) and live.get("first_approach",0.0)>0.32 and live.get("first_pressure",0.0)+0.00001>=live.get("alarm",INF),family+"crossed falling row "+tag) and ok
		elif id=="fire+nature" and live.get("fw_rush",false):
			var hot: bool = live.get("first_pressure",-1.0)==live.xy_timing.impact and live.xy_timing.impact>=0.0 and live.alarm==0.0
			ok = check(live.entry and live.get("clear",false) and live.get("first_approach",0.0)>0.32 and hot and notes.has("crown") and notes.has("pressure") and live.get("fw_paid",false),family+"crossed armed row "+tag) and ok
		elif id=="psychic+size":
			ok = check(live.entry and notes.has("brow") and notes.has("staff"),family+"pane gaze "+tag) and ok
		else:
			ok = check(live.entry and live.get("clear",false) and live.get("first_approach",0.0)>0.32 and live.get("first_pressure",0.0)>live.get("alarm",INF),family+"crossed armed row "+tag) and ok
	elif id.begins_with("size+"):
		ok = check(live.growth,family+"growing hull and mass "+tag) and ok
	if id=="size+psychic" and live.take=="wide":
		ok = check(live.has("reply_at") and live.proof.has("rival_cast") and live.proof.actual_m<live.proof.intended_m,family+"opposing drawn Rune landed short "+tag) and ok
	if live.has("xy_timing"):
		# TideClock evaluates its first beam segment during beam() itself.
		var launch_hit: bool = live.xy_timing.impact==0.0 and ((id in DRALL_FILM and (live.take=="ray" or id=="fire+nature" and live.take in ["close","cross"])) or (id in DPDQ_FILM and live.take=="ray") or (id in DNDO_FILM and (live.take=="ray" or (id in DN_LIGHT and live.take in ["wide","close"]))) or (id in DLDM_FILM and live.take=="ray") or (id in DJDK_FILM and live.take=="ray") or (id in DHDI_FILM and live.take=="ray") or (id in DFDG_FILM and live.take=="ray") or (id in DDDE_FILM and live.take=="ray") or (id=="chaos+arcane" and live.take in ["wide","close"]) or ((id in DB_OPTICS or id=="lightning+light") and live.take in ["wide","close","ray"]) or (id in DBDC_FILM and live.take=="ray") or (id in ["lightning+blood","light+blood"] and live.take in ["wide","close","ray"]) or (id in CZDA_FILM and live.take=="ray") or (id in ["lightning+life","light+life"] and live.take in ["wide","close","ray"]) or (id in CXCY_FILM and live.take=="ray") or (id in ["lightning+arcane","light+arcane"] and live.take in ["wide","close","ray"]) or (id in CV_HANDS and live.take=="ray") or (id=="lightning+psychic" and live.take in ["wide","close","ray"]) or (id=="arcane+levitation" and live.take=="ray") or (id in ["telekinesis+space","air+sound"] and live.take in ["wide","close"]) or (id in ["arcane+illusion","illusion+arcane","illusion+levitation","time+illusion","illusion+time","illusion+life"] and live.take=="ray") or (id in ["illusion+blood", "illusion+psychic", "illusion+light", "illusion+sound", "illusion+nature", "illusion+alchemy"] and live.take=="ray") or (id in ["chaos+illusion","illusion+chaos","illusion+animation","time+space","time+gravity","time+life","time+nature", "time+metal", "time+alchemy", "time+animation", "time+sound","time+levitation", "time+blood", "time+psychic", "time+arcane", "time+light", "time+lightning", "arcane+time"] and live.take=="ray") or (id in ["lightning+metal","lightning+nature","lightning+sound","lightning+time"] and live.take in ["wide","close","ray"]) or (id in ["time+shadow","earth+sound","earth+illusion","illusion+earth","telekinesis+illusion","illusion+telekinesis"] and live.take=="ray") or (id in ["light+necromancy","light+beasts","light+illusion","light+time","light+space"] and live.take in ["wide","close"]))
		ok = check((live.xy_timing.impact>0.0 or launch_hit) and live.xy_timing.impact+0.00001>=live.xy_timing.alarm,family+"impact timing "+tag) and ok
	ok = check(spent>0.0 and spent<=float(live.get("cap",0.0))+0.001 and live.hits.size()==expected,family+"paid budget "+tag) and ok
	ok = check(live.response and live.effect_name!="" and not live.proof.is_empty(),family+"physical response "+tag) and ok
	if profile=="render":
		ok = check(stats.lens>=6 and stats.victim>=6 and live.effect_frames>=2,family+"drawn response "+tag) and ok
		if (id in ["nature+size","levitation+shadow","lightning+shadow"] or id in BB_FRONTS) and live.take=="close":
			ok = check(stats.get("front",0)>0,family+"drawn moving front "+tag) and ok
		elif id in ["chaos+size","light+size"] and live.take=="close":
			ok = check(stats.front>=1,family+"drawn optical or acoustic front "+tag) and ok
		elif id=="sound+size" and live.take=="close":
			ok = check(stats.front>=1,family+"drawn pressure front "+tag) and ok
		elif id in ["space+beasts","space+size","space+illusion","space+time","space+light","space+levitation", "space+psychic", "space+blood", "space+alchemy", "space+animation", "space+arcane","space+lightning", "space+metal", "space+nature", "space+life", "space+sound", "space+chaos", "chaos+space"] and live.take=="close":
			ok = check(stats.mouth>=6,family+"drawn exit warning "+tag) and ok
		elif (id in ["gravity+size","gravity+shadow","gravity+necromancy","gravity+illusion","gravity+time","gravity+arcane","gravity+blood","gravity+life","gravity+alchemy","gravity+animation","gravity+chaos","chaos+gravity","gravity+levitation","gravity+lightning","gravity+metal","gravity+light","gravity+nature","gravity+psychic","gravity+sound"] and live.take in ["close","cross"]) or (id=="gravity+beasts" and live.take=="close"):
			ok = check(live.drop_frames>=6,family+"drawn overhead warning "+tag) and ok
		elif live.take=="close":
			ok = check(stats.carrier>0,family+"drawn carrier "+tag) and ok
	print("DN_LENS " if id in DN_FILM else "DO_LENS " if id in DO_FILM else "DR_LENS " if id in DR_FILM else "DS_LENS " if id in DS_FILM else "DT_LENS " if id in DT_FILM else "DP_LENS " if id in DP_FILM else "DQ_LENS " if id in DQ_FILM else "DL_LENS " if id in DL_FILM else "DM_LENS " if id in DM_FILM else "DJ_LENS " if id in DJ_FILM else "DK_LENS " if id in DK_FILM else "DH_LENS " if id in DH_FILM else "DI_LENS " if id in DI_FILM else "DF_LENS " if id in DF_FILM else "DG_LENS " if id in DG_FILM else "DD_LENS " if id in DD_FILM else "DE_LENS " if id in DE_FILM else "DB_LENS " if id in DB_FILM else "DC_LENS " if id in DC_FILM else "CZ_LENS " if id in CZ_FILM else "DA_LENS " if id in DA_FILM else "CX_LENS " if id in CX_FILM else "CY_LENS " if id in CY_FILM else "CV_LENS " if id in CV_FILM else "CW_LENS " if id in CW_FILM else "CT_LENS " if id in CT_FILM else "CU_LENS " if id in CU_FILM else "CR_LENS " if id in CR_FILM else "CS_LENS " if id in CS_FILM else "CP_LENS " if id in CP_FILM else "CQ_LENS " if id in CQ_FILM else "CN_LENS " if id in CN_FILM else "CO_LENS " if id in CO_FILM else "CL_LENS " if id in CL_FILM else "CM_LENS " if id in CM_FILM else "CJ_LENS " if id in CJ_FILM else "CK_LENS " if id in CK_FILM else "CH_LENS " if id in CH_FILM else "CI_LENS " if id in CI_FILM else "CF_LENS " if id in CF_FILM else "CG_LENS " if id in CG_FILM else "CD_LENS " if id in CD_FILM else "CE_LENS " if id in CE_FILM else "CB_LENS " if id in CB_FILM else "CC_LENS " if id in CC_FILM else "BZ_LENS " if id in BZ_FILM else "CA_LENS " if id in CA_FILM else "BX_LENS " if id in BX_FILM else "BY_LENS " if id in BY_FILM else "BV_LENS " if id in BV_FILM else "BW_LENS " if id in BW_FILM else "BT_LENS " if id in BT_FILM else "BU_LENS " if id in BU_FILM else "BR_LENS " if id in BR_FILM else "BS_LENS " if id in BS_FILM else "BP_LENS " if id in BP_FILM else "BQ_LENS " if id in BQ_FILM else "BN_LENS " if id in BN_FILM else "BO_LENS " if id in BO_FILM else "BL_LENS " if id in BL_FILM else "BM_LENS " if id in BM_FILM else "BJ_LENS " if id in BJ_FILM else "BK_LENS " if id in BK_FILM else "BH_LENS " if id in BH_FILM else "BI_LENS " if id in BI_FILM else "BF_LENS " if id in BF_FILM else "BG_LENS " if id in BG_FILM else "BD_LENS " if id in BD_FILM else "BE_LENS " if id in BE_FILM else "BB_LENS " if id in BB_FILM else "BC_LENS " if id in BC_FILM else "AX_LENS " if id in AX_FILM else "AY_LENS " if id in AY_FILM else "AV_LENS " if id in AV_FILM else "AW_LENS " if id in AW_FILM else "AU_LENS " if id in AU_FILM else "AT_LENS " if id in AT_FILM else "AS_LENS " if id in AS_FILM else "AR_LENS " if id in AR_FILM else "AQ_LENS ",JSON.stringify({"id":id,"warnings":live.get("drop_frames",0),"contacts":contacts,"angle":live.take,"form":receipt.spec.form,"serial":live.wanted,"scene":OS.get_environment("PAIR_SCENE"),
		"profile":profile,"samples":stats,"physics_hz":Engine.physics_ticks_per_second,"verified":ok,"hits":live.hits.size(),"effect":live.effect_frames,
		"first":live.get("effect_start",-1),"last":live.get("effect_end",-1),"range":live.range_aq,"entry":live.entry,"growth":live.growth,
		"hold":live.get("hold",{}),"approach":live.get("first_approach",0.0),"response":live.effect_name,"proof":live.proof,
		"spent":spent,"budget":live.get("cap",0.0),"notes":live.at}.merged(live.get("xy_timing",{}))))


# Bigfoot inherits ForceOrder, whose stream is stored in ray. Observe the
# actual live segment in both the physics and post-draw callbacks.
func _film_stream(c: Node) -> Dictionary:
	var order: String = c.spec.subject+"+"+c.spec.payload
	# The native Falling Lot clock borrows the gravity spec, but owns its stream.
	if order=="gravity+chaos" and "host_roll" in c:
		return c.jet
	if order=="chaos+lightning":
		return _dl_stream(c)
	if order=="animation+lightning":
		return c.strand
	if order in DN_CARDS or order in DN_LIGHT:
		return _au_stream(c)
	if order in DN_GUARDS:
		return c.strand
	if order in FW_CARDS:
		return _au_stream(c)
	if order=="animation+sound":
		return c.strand
	if order=="animation+psychic":
		if c.chair_ray.is_empty():
			return {}
		return {"from":c.chair_ray.a,"to":c.chair_ray.b,"hit":c.chair_ray.hit}
	if order=="fire+nature":
		return c.lash_trace
	if order in DP_CARDS:
		return _au_stream(c)
	if order=="animation+nature":
		return c.strand
	if order in DJ_CARDS:
		return _au_stream(c)
	if order=="animation+levitation":
		return c.strand
	if order=="telekinesis+levitation":
		return c.ray
	if order in DH_CARDS:
		return _au_stream(c)
	if order in ["animation+life","animation+alchemy"]:
		return c.strand
	if order in DF_CARDS:
		return _au_stream(c)
	if order=="animation+blood":
		return c.strand
	if order in DD_CARDS:
		return _au_stream(c)
	if order in DD_FORCE:
		return c.ray
	if order=="animation+arcane":
		return c.strand
	if order in CV_HANDS:
		return c.ray
	if order in ["light+arcane","light+life","light+blood"] or order in DB_OPTICS:
		return _au_stream(c)
	match order:
		"earth+metal": return c.ray
		"metal+earth": return c.rail
		"telekinesis+ice": return c._ray
	if order in ["earth+illusion","illusion+earth","telekinesis+illusion","illusion+telekinesis"]:
		return c.lash
	if order in ["blades+illusion","illusion+blades"]:
		return c.saw
	if order in ["air+illusion","illusion+air","air+nature"]:
		return _rs_wind_span(c,order)
	if order=="blades+sound":
		return c.saw
	if order=="earth+sound":
		return c.lash
	if order in ["arcane+beasts","arcane+levitation"]:
		return c.ray
	if order in ["blades+fire","blades+blades","blades+nature"]:
		return c.saw
	if order in ["arcane+illusion","illusion+arcane","illusion+levitation","time+illusion","illusion+time","illusion+life"]:
		return c.ray
	if order in ["illusion+blood", "illusion+psychic", "illusion+light", "illusion+sound", "illusion+nature", "illusion+alchemy"]:
		return c.ray
	if order in ["time+space","time+gravity","time+life","time+nature", "time+metal", "time+alchemy", "time+animation", "time+sound","time+levitation", "time+blood", "time+psychic", "time+arcane", "time+light", "time+lightning", "arcane+time"]:
		return c.ray
	if order in CF_ROLL or order in CP_DEAL:
		return _au_stream(c)
	if order=="illusion+animation":
		return c.ray
	if order=="air+animation":
		return _rs_wind_span(c,order)
	if order in ["animation+illusion","animation+air","animation+time","animation+space"]:
		return c.strand
	if order=="blades+animation":
		return c.saw
	if order in ["water+animation","animation+water"]:
		return c.strand
	if order=="animation+ice":
		return c.strand
	if order=="blades+beasts":
		return c.saw
	if order in VW_BENCH or order=="animation+beasts":
		return c.strand
	if order in BB_FILM or order in ["necromancy+lightning","necromancy+psychic","necromancy+life"] or order in VW_WISP or (order in XY_FILM and order not in ["life+shadow","blood+shadow","gravity+shadow"]):
		return c.ray
	if order in AU_FILM or order in BH_DRAW or order in BP_DRAW or order in DEALS_FILM or order in BY_ROLL or order in ["light+necromancy","light+beasts","light+illusion","light+time","light+space"]:
		return _au_stream(c)
	return c.ray if c.spec.subject=="arcane" and c.spec.payload=="size" else c.jet


func _ar_frame(id: String, c: Node, foe: Fighter, live: Dictionary, hit: Dictionary, limb: VoxelPart) -> void:
	var n: Dictionary = live.notes
	var who := foe.get_instance_id()
	var h: HitEvent = hit.event
	if n.get("paid_off")!=foe or not h.point.is_finite():
		return
	# These two actors settle on the actual receipt, not on a pressure field.
	if id not in ["blood+size","arcane+size"] and n.get("pressure")!=who:
		return
	live.range_aq = float(n.get("scale_hit",0.0))
	match id:
		"size+shadow":
			if not n.has("bloom") or live.range_aq<=0.0:
				return
			for q: Dictionary in c.plumes:
				var height: float = c.height(q)
				if height<=0.60 or q.end<=c.age or (q.at as Vector3).distance_to(h.point)>2.6:
					continue
				var at: Vector3 = q.at+UP*minf(height*0.5,1.2)
				var edge := Vector3.RIGHT*1.1
				if not c.obscures(at-edge,at+edge) or c.obscures(at-edge+UP*10.0,at+edge+UP*10.0):
					continue
				live.focus_ap = at
				live.proof["height_m"] = maxf(live.proof.get("height_m",0.0),height)
				live.proof["obstructed"] = true
				live.proof["clear_above"] = true
				live.effect_name = "sight_blocking_plume"
				break
		"life+size":
			if not n.has("inflated"):
				return
			live.peak = maxf(live.peak,foe.torso.linear_velocity.length())
			for q: Dictionary in c.fields:
				if q.end<=c.age or q.ext.y<=0.1 or q.radius<=0.1 or live.peak<=0.10:
					continue
				if not c._inside(q,q.mid,0.0) or (q.mid as Vector3).distance_to(h.point)>2.0:
					continue
				if c.capacity<=0 and not c.caught.has(who):
					continue
				if live.take=="ray" and c.ray_growth<=0.0:
					continue
				live.focus_ap = q.mid
				live.proof["radius_m"] = maxf(live.proof.get("radius_m",0.0),q.radius)
				live.proof["speed_mps"] = live.peak
				live.proof["growth"] = c.ray_growth
				live.proof["capacity"] = c.capacity
				live.proof["caught"] = c.caught.has(who)
				live.effect_name = "pod_and_recoil"
				break
		"size+life":
			var vine: Variant = c.knots.get(who)
			if not is_instance_valid(vine) or vine.f!=foe or vine.cast!=c or not vine.valid():
				return
			var mark := "coil" if vine.full else "trip"
			if float(n.get(mark,0.0))<=0.0 or vine.limbs.size()!=(2 if vine.full else 1):
				return
			if vine.full and (foe.get_meta(&"ball_chain_owner",0)!=live.owner or foe.get_meta(&"shackle_boot",0)!=live.owner):
				return
			live.focus_ap = vine.centre()
			live.proof["legs"] = vine.limbs.size()
			live.proof["control_s"] = n[mark]
			live.proof["adapter"] = mark
			live.effect_name = "bound_step"
		"blood+size":
			if n.get("opened")!=limb or h.get_meta(&"edge_stamp",0)!=live.owner or not limb.has_meta(&"blood_finger") or limb.get_meta(&"blood_finger")!=c:
				return
			var wound: Dictionary = c.lips.get(limb.get_instance_id(),{})
			if wound.is_empty() or wound.p!=limb or wound.cells<=0 or wound.gain<=0.0:
				return
			var flow: float = c.vein_flow(limb,limb.bleed,limb.artery,0.0)
			if flow<=0.0:
				return
			live.focus_ap = limb.to_global(wound.lp)
			live.proof["cells"] = wound.cells
			live.proof["extra_flow"] = maxf(live.proof.get("extra_flow",0.0),flow)
			live.effect_name = "opened_seam"
		"size+blood":
			if n.get("shallow")!=limb or not h.get_meta(&"closed_contact",false) or limb.bleed+limb.artery<=0.0:
				return
			var cut: Dictionary = limb.get_meta(&"wind_cut",{})
			if cut.is_empty() or cut.rank!=limb.get_meta(&"life_cut_order",0):
				return
			live.focus_ap = limb.to_global(cut.lp)
			live.proof["bleed"] = maxf(live.proof.get("bleed",0.0),limb.bleed+limb.artery)
			live.proof["cut_rank"] = cut.rank
			live.effect_name = "shallow_cut"
		"arcane+size":
			if n.get("hit")!=limb or n.get("scaled")!=limb or foe.get_meta(&"measure_owner",0)!=live.owner or limb.get_meta(&"measure_limb_owner",0)!=live.owner:
				return
			for q: Dictionary in c.loads:
				if q.f!=foe or q.part!=limb or q.factor<=1.0 or c.age>=q.end or q.parts.size()!=1 or q.parts[0][0]!=limb:
					continue
				var original: float = live.limb_mass.get(limb,0.0)
				if original<=0.0 or limb.mass<=original or not is_equal_approx(limb.mass,original+float(q.parts[0][1])):
					continue
				var stride: float = limb.get_meta(&"ar_bigfoot_stride",1.0)
				var arm: Dictionary = foe.get_meta(&"ar_bigfoot_arm",{})
				var coupled: bool = arm.has("side") and arm.side==String(limb.part_name).right(1) and arm.motor.is_valid()
				if live.take!="cross" and stride>=1.0:
					continue
				if live.take=="ray":
					live.aim_arm = limb
				live.focus_ap = limb.to_global(q.local)
				live.proof["before_kg"] = original
				live.proof["after_kg"] = limb.mass
				live.proof["bulk"] = q.factor
				live.proof["stride"] = stride
				live.proof["arm"] = coupled
				live.effect_name = "joint_load"
				break
	if live.focus_ap.is_finite():
		live.response = true


# AS uses the actual stamped receiver. No artificial riders or spawned hits.
func _as_response(id: String, c: Node, foe: Fighter, live: Dictionary, hit: Dictionary, limb: VoxelPart) -> void:
	var n: Dictionary = live.notes
	var who := foe.get_instance_id()
	if n.get("pressure")!=who or n.get("paid_off")!=foe or not hit.event.point.is_finite():
		return
	live.range_aq = float(n.get("scale_hit",0.0))
	live.proof["receiver"] = String(limb.part_name)
	match id:
		"earth+size","time+size","gravity+size":
			var change: Dictionary = c.changes.get(who,{})
			if change.is_empty() or change.f!=foe or c.age>=change.end or change.k<=1.0:
				return
			if foe.get_meta(&"measure_owner",0)!=live.owner or limb.get_meta(&"measure_limb_owner",0)!=live.owner:
				return
			if foe.torso.mass<=live.torso_mass or not is_equal_approx(foe.torso.get_meta(&"measure_bulk",1.0),float(change.k)):
				return
			live.proof["bulk"] = change.k
			live.proof["before_kg"] = live.torso_mass
			live.proof["after_kg"] = foe.torso.mass
			if id=="earth+size":
				if not is_equal_approx(float(n.get("wearer",0.0)),float(change.k)):
					return
				live.effect_name = "stone_resize"
			elif id=="time+size":
				if n.get("time_slow")!=foe or not foe.has_meta(&"hour_grip") or foe.get_meta(&"hour_grip")!=c.hour or c.shells.is_empty() or not n.has("snap"):
					return
				var rate := 1.0
				# A different body inside a shared field is not proof for this receiver.
				for section: VoxelPart in foe.parts:
					if is_instance_valid(section) and not section.severed and not section.missing:
						rate = minf(rate,float(c.hour.rates.get(section.get_instance_id(),1.0)))
				if rate<=0.0 or rate>=1.0:
					return
				live.proof["limb_rate"] = rate
				live.proof["zones"] = c.shells.size()
				live.effect_name = "local_slow_and_size"
			else:
				if not foe.has_meta(&"ord_drop_mass") or foe.get_meta(&"ord_drop_mass")!=c or not foe.get_meta(&"ord_heavy_drop",false) or not n.has("ballast"):
					return
				if not n.has("marker") or not n.has("landed") or live.at.landed<=live.at.marker or change.exponent<=1.0:
					return
				live.proof["landing_k"] = change.exponent
				live.proof["delay_s"] = live.at.landed-live.at.marker
				live.effect_name = "landing_ballast"
			live.focus_ap = limb.global_position
		"size+earth":
			for q: Dictionary in c.rolling:
				if q.owner!=live.owner or not is_instance_valid(q.p) or q.p not in Breakable.pieces or q.p.mass<=0.0 or not q.p.is_inside_tree():
					continue
				if live.take=="ray":
					if n.get("placed")!=q.p or not n.has("packed") or float(n.packed)>q.p.mass+0.001:
						continue
					live.effect_name = "packed_stone"
				elif live.take=="cross":
					if not n.has("placed") or q.speed!=0.0 or not q.p.freeze:
						continue
					live.effect_name = "stone_barricade"
				else:
					if n.get("rolling")!=q.p or q.distance<=0.05 or q.speed<=0.0:
						continue
					live.effect_name = "rolling_stone"
				live.proof["stone_kg"] = q.p.mass
				live.proof["travel_m"] = q.distance
				live.proof["radius_m"] = q.r
				live.focus_ap = q.p.global_position
				break
		"size+arcane":
			if live.take=="cross":
				if not live.has("step_end") or live.step_end>=live.get("first_pressure",-1.0):
					return
				live.proof["step_end_s"] = live.step_end
			var carried := float(c.displaced.get(who,0.0))
			if not c.pressed.get(who,false) or carried<=0.0 or carried>float(c.cfg.shove_max_m)+0.001 or n.get("eased")!=who:
				return
			if not is_equal_approx(foe.torso.mass,live.torso_mass) or foe.has_meta(&"measure_owner"):
				return
			var travel: float = foe.torso.global_position.x-live.get("push_origin",foe.torso.global_position.x)
			if not live.has("push_origin"):
				live.push_origin = foe.torso.global_position.x
			if travel<=0.02:
				return
			live.proof["carry_m"] = carried
			live.proof["travel_m"] = maxf(live.proof.get("travel_m",0.0),travel)
			live.proof["before_kg"] = live.torso_mass
			live.proof["after_kg"] = foe.torso.mass
			live.effect_name = "pressure_sweep"
			live.focus_ap = foe.torso.global_position
		"size+time":
			if n.get("replay")!=who or not c.answered.has(who) or live.hits.size()!=2 or not n.has("rang") or not n.has("recorded"):
				return
			var replay: Dictionary = live.hits[1]
			if not replay.queued or replay.event==hit.event or hit.event.get_meta(&"time_echo",false) or not replay.event.get_meta(&"time_echo",false):
				return
			for echo: Dictionary in c.flashes:
				var at: Vector3 = echo.a if echo.a==echo.b else Geometry3D.get_closest_point_to_segment(replay.event.point,echo.a,echo.b)
				if at.distance_to(replay.event.point)>float(echo.r)+0.001 or c.age<echo.due:
					continue
				live.proof["echo_kg_mps"] = replay.event.momentum()
				live.proof["delay_s"] = live.at.replay-live.at.recorded
				live.proof["radius_m"] = echo.r
				live.proof["gap_m"] = at.distance_to(replay.event.point)
				live.effect_name = "fixed_echo"
				live.focus_ap = at
				break
	if live.focus_ap.is_finite():
		live.response = true


# AT measures the paid receiver. Neither a visual effect nor an earlier actor can supply contact.
func _at_response(id: String, c: Node, foe: Fighter, live: Dictionary, hit: Dictionary, limb: VoxelPart) -> void:
	var who := foe.get_instance_id()
	var n: Dictionary = live.notes
	if n.get("pressure")!=who or n.get("paid_off")!=foe or not hit.event.point.is_finite():
		return
	var proof: Dictionary = live.proof
	proof["receiver"] = String(limb.part_name)
	live.range_aq = float(n.get("scale_hit",0.0))
	match id:
		"size+gravity":
			if not c.accepted_sinks.get(who,false) or n.get("pull")!=who or not c.lease.has(who):
				return
			var lease: Dictionary = c.lease[who]
			if lease.f!=foe or c.age>=float(lease.end):
				return
			var sink: Dictionary = c._centre(foe.torso.global_position,who,false)
			if sink.is_empty() or sink.q not in c.fields or sink.q.r<=0.0:
				return
			var delta: Vector3 = (sink.at-foe.torso.global_position).slide(UP)
			var velocity := foe.torso.linear_velocity.slide(UP).dot(delta.normalized())
			proof["inward_mps"] = maxf(float(proof.get("inward_mps",0.0)),velocity)
			proof["well_m"] = float(sink.q.r)
			if proof.inward_mps<=0.01:
				return
			live.focus_ap = sink.at + UP*0.1
			live.effect_name = "moving_sink"
		"sound+size","illusion+size":
			var resized: Dictionary = c.changes.get(who,{})
			if resized.is_empty() or resized.f!=foe or c.age>=resized.end:
				return
			if foe.get_meta(&"measure_owner",0)!=live.owner or limb.get_meta(&"measure_limb_owner",0)!=live.owner:
				return
			if not is_equal_approx(float(foe.torso.get_meta(&"measure_bulk",1.0)),float(resized.k)):
				return
			proof["bulk"] = resized.k
			proof["before_kg"] = live.torso_mass
			proof["after_kg"] = foe.torso.mass
			if id=="sound+size":
				if not n.has("pitch") or resized.k>=1.0 or foe.torso.mass>=live.torso_mass:
					return
				proof["pitch"] = float(n.pitch)
				live.effect_name = "resonant_shrink"
			else:
				if c.exposed or c.scales.size()!=4 or c.masks.size()!=3 or c.real_index in c.masks or resized.k<=1.0 or foe.torso.mass<=live.torso_mass:
					return
				for i in 4:
					if c.masks.count(i)!=(0 if i==c.real_index else 1):
						return
				proof["real_index"] = c.real_index
				proof["decoys"] = c.masks.duplicate()
				proof["scales"] = c.scales.duplicate()
				live.effect_name = "one_real_lens"
			live.focus_ap = limb.global_position
		"size+sound":
			if n.get("staggered")!=who or not n.has("pitch") or not hit.event.has_meta(&"off_pitch"):
				return
			if live.range_aq<=0.0 or hit.event.get_meta(&"off_pitch")==c.fits(0.66,float(live.range_aq)):
				return
			proof["stagger_s"] = maxf(float(proof.get("stagger_s",0.0)),foe.stagger)
			if proof.stagger_s<=0.0:
				return
			proof["off_pitch"] = hit.event.get_meta(&"off_pitch")
			proof["pitch"] = float(n.pitch)
			live.focus_ap = limb.global_position
			live.effect_name = "tuned_stagger"
		"space+size":
			if n.get("scaled_lane")!=who or not c.claims.has(who) or not foe.has_meta(&"ord_warp_weft") or foe.get_meta(&"ord_warp_weft")!=c:
				return
			var claim: Dictionary = c.claims[who]
			var q: Dictionary = claim.q
			if claim.f!=foe or q not in c.fields or q.gate.passes!=1 or q.t<q.due or c.age>=claim.end:
				return
			var axis := (foe.torso.global_position-(q.exit as Vector3)).slide(UP).normalized()
			var side := axis.cross(UP)
			if axis.is_zero_approx():
				return
			# Read the actual active stride mapping without writing to the fighter's velocity.
			var away: Vector3 = c.stride(foe,axis)
			var toward: Vector3 = c.stride(foe,-axis)
			var unchanged: Vector3 = c.stride(foe,side+UP)
			if away.length()>=1.0 or toward.length()<=1.0 or not unchanged.is_equal_approx(side+UP):
				return
			proof["toward"] = toward.length()
			proof["away"] = away.length()
			proof["side_error"] = unchanged.distance_to(side+UP)
			proof["warning_s"] = float(q.due)-float(q.born)
			proof["passes"] = q.gate.passes
			live.focus_ap = foe.torso.global_position
			live.effect_name = "directional_stride"
		"size+space":
			if live.range_aq<Tuning.f("combo.ring_size.body_scale"):
				var cuff: Dictionary = c.cuffs.get(who,{})
				if cuff.is_empty() or cuff.f!=foe or not is_instance_valid(cuff.rod) or cuff.wiz.held_wand()!=cuff.rod or n.get("threaded")!=who:
					return
				if not foe.has_meta(&"ord_sleeve") or foe.get_meta(&"ord_sleeve")!=c or not cuff.exit.is_finite():
					return
				proof["mouth_m"] = (cuff.exit as Vector3).y-foe.torso.global_position.y
				if proof.mouth_m<=0.0:
					return
				live.focus_ap = foe.torso.global_position
				live.effect_name = "threaded_wand"
			else:
				var fall: Dictionary = c.falling.get(who,{})
				if fall.is_empty() or fall.f!=foe or fall.cast!=live.owner or n.get("passed")!=foe or not n.has("announced"):
					return
				proof["rise_m"] = maxf(float(proof.get("rise_m",0.0)),foe.torso.global_position.y-float(fall.y))
				proof["warning_s"] = live.at.passed-live.at.announced
				if proof.rise_m<=0.5 or proof.warning_s+0.00001<float(c.cfg.warning_s):
					return
				live.focus_ap = foe.torso.global_position
				live.effect_name = "announced_drop"
	if live.focus_ap.is_finite():
		live.response = true


func _at_surface_drawn(cam: Camera3D,live: Dictionary) -> void:
	if live.take!="close" or not is_instance_valid(live.get("actor")):
		return
	var c: Node = live.actor
	if c.cast_id!=live.wanted or c.ev!=live.receipt or c.retired or not live.hits.is_empty():
		return
	if live.aq=="sound+size" and not c.wave.is_empty():
		if c.wave.a.distance_to(c.wave.b)>0.0 and cam.is_position_in_frustum(c.wave.b):
			live.render.front += 1
	if live.aq=="space+size":
		for q: Dictionary in c.marks:
			if q.due>c.age and q.gate.passes==0 and cam.is_position_in_frustum(q.exit):
				live.render.mouth += 1
				break


# AU records only a real paid cast, its own queued wound and its living receiver.
# Choose the initial room seed, never the outcome after a stroke. Use the same
# Wager ticket in both rooms so the paid carrier's actual distance selects a band.
func _au_room_seed(id: String) -> int:
	const Draft := preload("res://scripts/duel/pairs/wild_draft.gd")
	const Wager := preload("res://scripts/duel/pairs/prismatic_wager.gd")
	var probe := Pairs.new()
	var serial: int = probe.serial + 1
	probe.free()
	var draft: Dictionary = Tuning.value("lab.wild_draft")
	var wager: Dictionary = Tuning.value("lab.prismatic_wager")
	var pools: Dictionary = Tuning.value("combo.chaos.range_pools")
	for seed_id in range(1,1025):
		if id=="chaos+size":
			var deal := Draft.opening(draft.pool,serial,seed_id,float(draft.tell))
			if deal.id=="sound" and deal.tier==1:
				return seed_id
		else:
			var hand := Wager.issue(pools,serial,seed_id,float(wager.tell))
			if hand.near.id=="metal" and hand.far.id=="water" and hand.threshold>0.36 and hand.threshold<0.58:
				return seed_id
	return -1


func _au_delegate_note(c: Node,id: String) -> bool:
	if (id not in ["chaos+size","size+chaos"] and id not in BH_DRAW and id not in BP_DRAW and id not in DEALS_FILM and id not in BY_ROLL and id not in CF_ROLL) or c.get_meta(&"rolled_receipt","")!=id:
		return false
	var paid := c.get_parent()
	return is_instance_valid(paid) and paid.actor==c and paid.ev==c.ev and paid.cast_id==c.cast_id \
		and paid.spec.subject+"+"+paid.spec.payload==id and paid.source==c.source and is_same(paid.told,c.told)


func _au_body(c: Node) -> Node:
	if not is_instance_valid(c):
		return null
	var id: String = c.spec.subject+"+"+c.spec.payload
	if id in DJ_CARDS or id in DN_CARDS or id in DP_CARDS or id in FW_CARDS:
		return _dd_channel(id,c)
	if id in DH_CARDS:
		return _dh_channel(id,c)
	if id in DD_CARDS or id in DF_CARDS:
		return _dd_channel(id,c)
	if id in CP_DEAL:
		return _cp_channel(id,c)
	if id=="chaos+telekinesis":
		return c
	if id not in ["chaos+size","size+chaos"] and id not in BH_DRAW and id not in BP_DRAW and id not in DEALS_FILM and id not in BY_ROLL and id not in CF_ROLL:
		return c
	return c.actor if is_instance_valid(c.actor) and _au_delegate_note(c.actor,id) else null


func _au_held(c: Node,live: Dictionary) -> bool:
	var inner := _au_body(c)
	return is_instance_valid(inner) and not inner.retired and inner.held>0.0 and c.get_instance_id()==live.owner \
		and c.cast_id==live.wanted and c.ev==live.receipt and c.source==m.wizard(0).f and not c.retired \
		and c.ev.held_fn.is_valid() and c.ev.held_fn.call()


func _au_stream(c: Node) -> Dictionary:
	var inner := _au_body(c)
	if not is_instance_valid(inner):
		return {}
	if c.spec.subject+"+"+c.spec.payload in DD_CARDS+DF_CARDS or c.spec.subject+"+"+c.spec.payload in DH_CARDS or c.spec.subject+"+"+c.spec.payload in DJ_CARDS or c.spec.subject+"+"+c.spec.payload in DN_CARDS or c.spec.subject+"+"+c.spec.payload in DP_CARDS or c.spec.subject+"+"+c.spec.payload in FW_CARDS:
		return _film_stream(inner)
	if inner.spec.subject+"+"+inner.spec.payload in ["earth+metal","metal+earth","telekinesis+ice","blades+fire","blades+blades"]:
		return _film_stream(inner)
	if inner.spec.subject+"+"+inner.spec.payload in ["arcane+illusion","illusion+arcane"]:
		return inner.ray
	if inner.spec.subject!="light":
		return inner.jet
	# Needle stores live optical pulses, never a continuous jet. Require the
	# drawn endpoint to touch a surviving part of the actual rival.
	if inner.held<0.0 or inner.streaks.is_empty():
		return {}
	var line: Dictionary = inner.streaks.back()
	if inner.age-float(line.born)>=float(inner.cfg.get("streak_s",0.16)):
		return {}
	var foe := m.wizard(1).f
	var part: VoxelPart = inner.brushes(foe,line.b,0.015)
	var hit := {}
	if is_instance_valid(part) and part.fighter==foe and not part.missing and not part.severed:
		hit = {"fighter":foe,"part":part}
	return {"from":line.a,"to":line.b,"hit":hit}


func _au_tick(c: Node,foe: Fighter,live: Dictionary) -> void:
	var inner := _au_body(c)
	if not is_instance_valid(inner):
		return
	if _au_held(c,live):
		live.hold.ticks += 1
		live.hold.seconds = inner.held
		if not _au_stream(c).is_empty() and _ap_contact(c,foe):
			live.hold.contacts += 1
	elif live.hold.released and inner.held<0.0 and _au_stream(c).is_empty():
		live.hold.stopped = true


func _au_release(id: String,c: Node,live: Dictionary) -> void:
	var inner := _au_body(c)
	if id=="size+chaos":
		live.ticket = c.ticket.duplicate(true)
	if live.take=="ray":
		live.launched = c.spec.form=="beam" and is_instance_valid(inner) and inner.thrown.is_empty() and _ap_jet(c,live)
		if is_instance_valid(inner):
			inner.tree_exiting.connect(func() -> void:
				if live.hold.released and inner.held<0.0 and _au_stream(inner).is_empty():
					live.hold.stopped = true)
		return
	if live.take=="cross":
		if not is_instance_valid(inner) or not inner.thrown.is_empty() or c.spec.form!="wall" or not c.struck.is_empty():
			return
		if id=="light+size":
			live.alarm = 0.0
			live.launched = inner.posts.size()>=3 and inner.posts.all(func(v): return v.is_finite())
		else:
			live.alarm = float(inner.cfg.arm_s)
			live.launched = inner.age<live.alarm and inner.marks.size()>=3 and inner.marks.all(func(q): return q.at.is_finite() and q.due>inner.age)
		return
	if c.spec.form!="bolt":
		return
	if id=="chaos+size":
		live.launched = is_instance_valid(inner) and inner.thrown.is_empty() and not inner.wave.is_empty() and inner.wave.reach>0.0 and inner.wave.b.is_finite()
		return
	if id=="light+size":
		live.launched = c.thrown.is_empty() and not c.streaks.is_empty() and c.streaks[0].b.is_finite()
		return
	var p: SolidPieces.Piece
	if id=="size+chaos":
		if c.awake or is_instance_valid(c.actor):
			return
		p = c.active
	elif c.thrown.size()==1:
		p = c.thrown[0]
	if not is_instance_valid(p) or not p.in_flight() or p.cast!=c.cast_id or p.caster!=c.source or p.get_meta(&"unique_pair",null)!=c:
		return
	live.projectile = p
	live.r0 = p.radius
	live.m0 = p.mass_kg
	live.launched = not id.begins_with("size+") or p.has_meta(&"waxing_lens")


func _au_cross(id: String,c: Node,live: Dictionary) -> void:
	var inner := _au_body(c)
	if not is_instance_valid(inner):
		return
	if id!="light+size":
		_aq_enter(id,inner,live)
		return
	if not live.has("alarm") or live.has("clear") or inner.age<0.79:
		return
	live.entry = inner.posts.size()>=3 and inner.posts.all(func(v): return v.is_finite())
	live.clear = live.hits.is_empty() and not live.notes.has("pressure") and c.struck.is_empty()
	_step_in_until = clock+roundi(HZ*1.05)


func _au_front(cam: Camera3D,foe: Fighter,live: Dictionary) -> void:
	if live.take!="close" or not is_instance_valid(live.get("actor")):
		return
	var c: Node = live.actor
	var inner := _au_body(c)
	if not is_instance_valid(inner) or c.cast_id!=live.wanted or c.ev!=live.receipt or c.retired:
		return
	if live.aq=="chaos+size":
		if live.hits.is_empty() and not inner.wave.is_empty() and inner.wave.a.distance_to(inner.wave.b)>0.0 and cam.is_position_in_frustum(inner.wave.b):
			live.render.front += 1
	elif live.aq=="light+size" and c.spec.form=="bolt" and not inner.streaks.is_empty() and live.hits.size()==1:
		# Needle leaves the flash at its world-space impact. The victim can
		# recoil between that physics tick and frame_post_draw. Match the
		# paid, landed event instead of querying a later pose at the old tip.
		var row: Dictionary = live.hits[0]
		var h: HitEvent = row.event
		var p: VoxelPart = row.limb
		if not row.queued or live.queue.get(h)!=p or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed or c.told.get("pit")!=p:
			return
		var ray: Dictionary = inner.streaks.back()
		var a: Vector3 = ray.a
		var tip: Vector3 = ray.b
		if not tip.is_equal_approx(h.point) or a.is_equal_approx(tip) or not cam.is_position_in_frustum(tip) or not cam.is_position_in_frustum(p.global_position):
			return
		# paint_light stops one sample before b. Check that exact final
		# cube after clear_eye. Needle uses the default bevel, so even
		# these emissive cubes are in the main mesh (VoxelShape.is_energy).
		var vox: VoxelShape = inner.vox
		if not is_instance_valid(vox) or not vox.is_visible_in_tree():
			return
		var n := clampi(ceili(a.distance_to(tip)/0.061),1,240)
		var last := a.lerp(tip,float(n-1)/n)
		var mm: MultiMesh = vox.multimesh
		if mm==null or not cam.is_position_in_frustum(last):
			return
		var count := mm.instance_count if mm.visible_instance_count<0 else mm.visible_instance_count
		for i: int in range(count):
			var cube := mm.get_instance_transform(i)
			if cube.origin.is_equal_approx(last) and cube.basis.x.length_squared()>0.0 and cam.is_position_in_frustum(vox.to_global(cube.origin)):
				live.render.front += 1
				break


func _au_response(id: String,c: Node,foe: Fighter,live: Dictionary,hit: Dictionary,limb: VoxelPart) -> void:
	const Pad := preload("res://scripts/duel/pairs/rubber_plate.gd")
	var who := foe.get_instance_id()
	var n: Dictionary = live.notes
	var inner := _au_body(c)
	var spot: Vector3 = hit.result.get("contact_point",hit.event.point)
	if not is_instance_valid(inner) or n.get("pressure")!=who or n.get("paid_off")!=foe or not spot.is_finite():
		return
	if not c.struck.has(who) or inner.ev!=live.receipt or inner.cast_id!=live.wanted or limb.fighter!=foe:
		return
	var proof: Dictionary = live.proof
	proof["receiver"] = String(limb.part_name)
	live.range_aq = float(n.get("scale_hit",0.0))
	if id in ["chaos+size","size+chaos"]:
		if n.get("rolled")!=c.settled or c.settled!=inner.spec.subject+"+"+inner.spec.payload or inner.spec.size_class!=c.tier:
			return
		if inner.budget>float(c.home.room.limits().max_J)+0.001 or not is_equal_approx(inner.budget,c.budget):
			return
		# The rolled child and the payer share one budget, never a sum.
		live.cap = c.budget
		proof["order"] = c.settled
		proof["tier"] = c.tier
		proof["seed"] = c.home.room.seed_of()
		proof["tell"] = c.hint
		proof["serial"] = inner.cast_id
		proof["room_cap"] = c.home.room.limits().max_J
	match id:
		"size+illusion":
			var giant: Dictionary = c.giants.get(who,{})
			if n.get("giant")!=who or giant.is_empty() or giant.f!=foe or giant.owned or giant.end<=c.age:
				return
			var image: Node3D = giant.copy
			if not is_instance_valid(image) or image._caster!=foe or not image.is_visible_in_tree():
				return
			if giant.k<=1.07 or not image.scale.is_equal_approx(Vector3.ONE*float(giant.k)):
				return
			proof["giant_k"] = giant.k
			proof["height_m"] = image.global_position.y-float(giant.base.y)
			live.focus_ap = image.global_position
			live.effect_name = "giant_decoy"
		"chaos+size":
			var change: Dictionary = inner.changes.get(who,{})
			if c.settled!="sound+size" or change.is_empty() or change.f!=foe or inner.age>=float(change.end):
				return
			if foe.get_meta(&"measure_owner",0)!=inner.get_instance_id() or limb.get_meta(&"measure_limb_owner",0)!=inner.get_instance_id():
				return
			if not n.has("pitch") or change.k>=1.0 or foe.torso.mass>=live.torso_mass or not is_equal_approx(float(foe.torso.get_meta(&"measure_bulk",1.0)),float(change.k)):
				return
			proof["pitch"] = float(n.pitch)
			proof["bulk"] = change.k
			proof["before_kg"] = live.torso_mass
			proof["after_kg"] = foe.torso.mass
			live.focus_ap = limb.global_position
			live.effect_name = "rolled_shrink"
		"size+chaos":
			if not live.has("ticket") or c.ticket!=live.ticket or not c.awake:
				return
			var far: bool = c.tape.far
			var chosen: Dictionary = c.ticket.far if far else c.ticket.near
			if chosen.id!=c.tape.id or c.settled!="size+"+chosen.id:
				return
			var distance: float = float(n.get("settled_m",c.ev.tip.distance_to(c.ev.lock_point)))
			var chance := smoothstep(1.85,Tuning.f("size.grow_range_m"),distance)
			if far!=(float(c.ticket.threshold)<chance):
				return
			if c.spec.form=="bolt" and (not n.has("settled_m") or not inner.has_meta(&"rolled_arrival") or not is_same(c.active,live.get("projectile"))):
				return
			proof["distance_m"] = distance
			proof["threshold"] = c.ticket.threshold
			proof["chance"] = chance
			proof["far"] = far
			if far:
				if n.get("soaked")!=limb or not is_instance_valid(Matter.current):
					return
				var wet := float(Matter.current.read(limb).wet)
				if wet<=0.0:
					return
				proof["wet"] = wet
				live.effect_name = "far_soak"
			else:
				if n.get("bare")!=who or not n.has("drive") or n.has("plate"):
					return
				var travel := foe.torso.linear_velocity.x
				if travel<=0.18:
					return
				proof["drive"] = float(n.drive)
				proof["speed_mps"] = maxf(float(proof.get("speed_mps",0.0)),travel)
				live.effect_name = "near_shove"
			live.focus_ap = limb.global_position
		"light+size":
			var half: Dictionary = c.halves.get(who,{})
			if half.is_empty() or half.f!=foe or half.own or half.end<=c.age or half.k<=1.0 or n.get("pit")!=limb:
				return
			if foe.get_meta(&"ord_lit_half",null)!=c or foe.get_meta(&"measure_owner",0)!=live.owner:
				return
			var delta := 0.0
			for row: Array in half.parts:
				var part: VoxelPart = row[0]
				if not is_instance_valid(part) or part.fighter!=foe or not is_equal_approx(float(part.get_meta(&"measure_bulk",1.0)),float(half.k)):
					return
				delta += float(row[1])
			var input := Vector3.RIGHT.rotated(UP,foe.yaw)+UP
			var curve: Vector3 = c.walk_curve(foe,input)
			if delta<=0.0 or curve.distance_to(input)<=0.015 or not is_equal_approx(input.y,curve.y):
				return
			proof["side"] = half.side
			proof["parts"] = half.parts.size()
			proof["added_kg"] = delta
			proof["curve"] = curve.distance_to(input)
			proof["jump_error"] = absf(input.y-curve.y)
			live.focus_ap = limb.global_position
			live.effect_name = "weighted_half"
		"size+light":
			var eyes: Dictionary = foe.get_meta(&"paired_light_reveal",{})
			if not eyes.has(live.owner) or eyes[live.owner].get_ref()!=c or c.shown.get(who)!=foe or n.get("exposed")!=who:
				return
			for q: Dictionary in c._sources():
				var skin: Vector3 = c.skin_at(foe,q.at)
				var lit: float = q.at.distance_to(skin)
				if lit>float(q.r) or not c.sees(q.at,skin):
					continue
				proof["distance_m"] = lit
				proof["radius_m"] = q.r
				live.focus_ap = skin
				live.effect_name = "revealed_skin"
				break
		"alchemy+size":
			var pad: Dictionary = limb.get_meta(&"ord_rubber_carom",{})
			if not Pad.live(c,pad) or pad.owner!=live.owner or pad.p!=limb or pad.f!=foe or pad not in c.pads or not pad.hook.is_valid():
				return
			if n.get("rubber_on")!=limb or n.get("contact")!=limb:
				return
			if live.take=="cross" and n.get("rebound")!=who:
				return
			proof["pad_s"] = float(pad.end)-float(pad.started)
			proof["rebound"] = n.get("rebound")==who
			live.focus_ap = limb.global_position
			live.effect_name = "rubber_guard"
	if live.focus_ap.is_finite():
		live.response = true


# AV and AW observe actual controllers, actor state and accepted HitQueue rows.
# Setup uses an ordinary reachable prop. Never grant stock to the paid actor.
func _vw_stock(id: String,live: Dictionary) -> void:
	const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var f := m.wizard(0).f
	var spot := f.torso.global_position
	if Stock.nearest(m.court,spot,false).is_empty():
		var slab := BoxShape3D.new()
		slab.size = Vector3(0.89,0.73,0.43)
		var floor_at := spot.slide(UP)+spot.direction_to(live.before).cross(UP).normalized()*1.87
		Breakable.make(m.court,"env_bench","wood",floor_at,0.0,slab,UP*0.37,[],{},false)
		await Kit.steps(self,3)
	live.stock = not Stock.nearest(m.court,f.torso.global_position,false).is_empty()
	check(live.stock,"vw real reachable prop "+id+" "+String(live.take))


func _vw_piece(c: Node,live: Dictionary) -> bool:
	if c.thrown.size()!=1:
		return false
	var p: SolidPieces.Piece = c.thrown[0]
	if not is_instance_valid(p) or not p.in_flight() or p.cast!=c.cast_id or p.caster!=c.source or p.get_meta(&"unique_pair",null)!=c:
		return false
	if c.spec.subject=="size" and not p.has_meta(&"waxing_lens") and not p.has_meta(&"ord_stool"):
		return false
	if not live.has("projectile"):
		live.projectile = p
		live.r0 = p.radius
		live.m0 = p.mass_kg
	if is_same(p,live.projectile) and p.radius>float(live.r0) and p.mass_kg>float(live.m0):
		live.growth = true
	return is_same(p,live.projectile)


func _vw_release(id: String,c: Node,live: Dictionary) -> void:
	var reading: RecognitionResult = c.ev.result
	if reading==null or reading.echo or reading.quality!=RecognitionResult.Quality.CLEAN or reading.glyphs.size()!=2:
		return
	var a := GlyphBank.school_of(reading.glyphs[0].symbol)
	var b := GlyphBank.school_of(reading.glyphs[1].symbol)
	if a+"+"+b!=id or c.spec.subject+"+"+c.spec.payload!=id or c.spec.backfire:
		return
	if id.contains("size") and reading.glyphs[0 if a=="size" else 1].polarity==RecognitionResult.Polarity.REVERSED:
		return
	if (id in VW_BENCH or id=="animation+shadow") and (not live.stock or c.prop.is_empty() or not c.told.has("lifted") or c.told.has("no_prop")):
		return
	check(true,("dndo exact glyphs " if id in DNDO_FILM else "drdsdt exact glyphs " if id in DRALL_FILM else "dpdq exact glyphs " if id in DPDQ_FILM else "dldm exact glyphs " if id in DLDM_FILM else "djdk exact glyphs " if id in DJDK_FILM else "dhdi exact glyphs " if id in DHDI_FILM else "dfdg exact glyphs " if id in DFDG_FILM else "ddde exact glyphs " if id in DDDE_FILM else "dbdc exact glyphs " if id in DBDC_FILM else "czda exact glyphs " if id in CZDA_FILM else "cxcy exact glyphs " if id in CXCY_FILM else "cvcw exact glyphs " if id in CVCW_FILM else "ctcu exact glyphs " if id in CTCU_FILM else "crcs exact glyphs " if id in CRCS_FILM else "cpcq exact glyphs " if id in CPCQ_FILM else "cnco exact glyphs " if id in CNCO_FILM else "clcm exact glyphs " if id in CLCM_FILM else "cjck exact glyphs " if id in HOURS_FILM else "chci exact glyphs " if id in AMBER_FILM else "cfcg exact glyphs " if id in TROUPE_FILM else "cdce exact glyphs " if id in VEILED_FILM else "cbcc exact glyphs " if id in MASKED_FILM else "bzca exact glyphs " if id in CARGO_FILM else "bxby exact glyphs " if id in GROW_FILM else "bvbw exact glyphs " if id in DEALS_FILM else "btbu exact glyphs " if id in TU_FILM else "brbs exact glyphs " if id in RS_FILM else "bpbq exact glyphs " if id in PQ_FILM else "bnbo exact glyphs " if id in NO_FILM else "blbm exact glyphs " if id in LM_FILM else "bjbk exact glyphs " if id in JK_FILM else "bhbi exact glyphs " if id in BH_FILM or id in BI_FILM else "bfbg exact glyphs " if id in BF_FILM or id in BG_FILM else "bdbe exact glyphs " if id in BD_FILM or id in BE_FILM else "bbbc exact glyphs " if id in BOTH_FILM else "xy exact glyphs " if id in XY_FILM else "vw exact glyphs ")+id+" "+String(live.take))
	if id in DNDO_FILM:
		_dn_roll(id,c,live)
		return
	if id in DRALL_FILM:
		_fw_roll(id,c,live)
		return
	if id in DPDQ_FILM:
		_dp_roll(id,c,live)
		return
	if id in DLDM_FILM:
		_dl_roll(id,c,live)
		return
	if id in DJDK_FILM:
		_dj_roll(id,c,live)
		return
	if id in DH_CARDS:
		_dh_roll(id,c,live)
		return
	if id in DF_CARDS:
		_df_roll(id,c,live)
		return
	if id in DD_CARDS:
		_dd_roll(id,c,live)
		return
	if id in CP_DEAL:
		_cp_roll(id,c,live)
		return
	if id in CF_ROLL:
		_cf_roll(id,c,live)
		return
	if id in BY_ROLL:
		_by_roll(id,c,live)
		return
	if id in DEALS_FILM:
		_deals_roll(id,c,live)
		return
	if id in BP_DRAW:
		_bp_roll(id,c,live)
		return
	if id in BH_DRAW:
		_bh_roll(id,c,live)
		return
	if live.take=="ray":
		live.launched = c.spec.form=="beam" and _ap_jet(c,live)
		c.tree_exiting.connect(func() -> void:
			if live.hold.released and c.held<0.0 and _film_stream(c).is_empty():
				live.hold.stopped = true)
		return
	if id in BOTH_FILM:
		_bb_launch(id,c,live)
		return
	if id in XY_FILM:
		_xy_launch(id,c,live)
		return
	if live.take=="cross":
		if c.spec.form!="wall" or not c.thrown.is_empty() or not c.struck.is_empty():
			return
		if id in VW_BENCH:
			if id=="size+animation":
				live.alarm = float(c.wall_go)
				live.launched = c.wall_go>c.age and c.walk_start.is_finite() and c.walk_end.is_finite()
			else:
				live.alarm = 0.0
				live.launched = is_instance_valid(c.gate) and not c.gate.broken
		elif id in VW_WISP:
			live.alarm = float(c.cfg.arm_s)
			live.launched = c.mounts.size()>=3 and c.mounts.all(func(q): return q.alive and q.kind=="wall" and q.armed>c.age and q.at.is_finite())
		else:
			live.alarm = float(c.cfg.arm_s)
			live.launched = c.marks.size()>=3 and c.marks.all(func(q): return q.due>c.age and q.at.is_finite())
		return
	if c.spec.form!="bolt":
		return
	match id:
		"nature+size":
			live.launched = c.thrown.is_empty() and c.trail.size()>1 and c.reach>0.0
		"levitation+shadow":
			live.launched = c.thrown.is_empty() and c.gates.size()==1 and c.gates[0].mode=="sail" and c.gates[0].at.is_finite()
		"lightning+shadow":
			live.launched = not c.legacy and c.thrown.is_empty() and not c.threads.is_empty() and c.told.has("live_wire")
		"animation+size","size+animation":
			live.launched = not c.wake.is_empty() and c.wake.go>c.age and c.wake.from.is_finite() and not c.wake.dir.is_zero_approx()
		_:
			live.launched = _vw_piece(c,live)


func _vw_cross(id: String,c: Node,live: Dictionary) -> void:
	if not live.has("alarm") or live.has("clear") or c.age<maxf(0.79,float(live.alarm)):
		return
	if id in VW_BENCH:
		live.entry = is_instance_valid(c.gate) and not c.gate.broken and c.gate.get_meta(&"awake_wall",false) and c.cover_until>c.age
	elif id in VW_WISP:
		live.entry = c.mounts.size()>=3 and c.mounts.all(func(q): return q.kind=="wall" and q.alive and q.armed<=c.age and q.end>c.age)
	elif id=="levitation+shadow":
		live.entry = c.gates.size()>=3 and c.gates.all(func(q): return q.mode=="park" and q.end>c.age)
	else:
		live.entry = c.fields.size()>=3 and c.fields.all(func(q): return q.t>=live.alarm and q.end>c.age)
	live.clear = live.hits.is_empty() and c.struck.is_empty() and not live.notes.has("pressure")
	if live.clear and live.entry:
		_step_in_until = clock+roundi(HZ*1.05)


func _vw_front(cam: Camera3D,live: Dictionary) -> void:
	if live.take!="close" or not is_instance_valid(live.get("actor")):
		return
	var c: Node = live.actor
	if c.cast_id!=live.wanted or c.ev!=live.receipt or c.retired:
		return
	var at := Vector3.INF
	if live.aq in BOTH_FILM:
		at = _bb_front(live.aq,c)
	match live.aq:
		"nature+size":
			if c.trail.size()>1:
				at = c.trail.back()+UP*0.09
		"levitation+shadow":
			if not c.gates.is_empty() and c.gates[0].mode=="sail":
				at = c.gates[0].at
		"lightning+shadow":
			if not c.threads.is_empty() and c.threads[0].points.size()>=2:
				at = c.threads[0].points[-1]
	if at.is_finite() and cam.is_position_in_frustum(at):
		live.render.front = int(live.render.get("front",0))+1


func _vw_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	if id=="chaos+lightning":
		if live.take=="ray" and live.get("observe_hold",true):
			_dl_tick(c,foe,live)
		_dl_frame(id,c,foe,live)
		return
	if id in DN_CARDS:
		if live.take=="ray" and live.get("observe_hold",true):
			_au_tick(c,foe,live)
		_dn_frame(id,c,foe,live)
		return
	if id in DRALL_FILM:
		_fw_frame(id,c,foe,live)
		return
	if id in DP_CARDS:
		if live.take=="ray" and live.get("observe_hold",true):
			_au_tick(c,foe,live)
		_dp_frame(id,c,foe,live)
		return
	if id in DJ_CARDS:
		if live.take=="ray" and live.get("observe_hold",true):
			_au_tick(c,foe,live)
		_dj_frame(id,c,foe,live)
		return
	if id in DH_CARDS:
		if live.take=="ray" and live.get("observe_hold",true):
			_au_tick(c,foe,live)
		_dh_frame(id,c,foe,live)
		return
	if id in DF_CARDS:
		if live.take=="ray" and live.get("observe_hold",true):
			_au_tick(c,foe,live)
		_df_frame(id,c,foe,live)
		return
	if id in DD_CARDS:
		if live.take=="ray" and live.get("observe_hold",true):
			_au_tick(c,foe,live)
		_dd_frame(id,c,foe,live)
		return
	if id in CP_DEAL:
		if live.take=="ray" and live.get("observe_hold",true):
			_au_tick(c,foe,live)
		_cp_frame(id,c,foe,live)
		return
	if id in CF_ROLL:
		_cf_card_frame(id,c,foe,live)
		return
	if id in BY_ROLL:
		if live.take=="ray" and live.get("observe_hold",true):
			_au_tick(c,foe,live)
		var blade := _au_body(c)
		if is_instance_valid(blade) and live.has("rolled") and blade.get_instance_id()==live.roll_owner:
			_by_frame(id,blade,foe,live)
		return
	if id in DEALS_FILM:
		_deals_frame(id,c,foe,live)
		return
	if id in BP_DRAW:
		if live.take=="ray" and live.get("observe_hold",true):
			_au_tick(c,foe,live)
		var draw := _au_body(c)
		if is_instance_valid(draw) and live.has("rolled") and draw.get_instance_id()==live.roll_owner:
			_bb_frame(live.rolled,draw,foe,live)
			if live.response:
				live.proof.merge(live.roll_paid)
		return
	if id in BH_DRAW:
		if live.take=="ray" and live.get("observe_hold",true):
			_au_tick(c,foe,live)
		var inner := _au_body(c)
		if is_instance_valid(inner) and live.has("rolled") and inner.get_instance_id()==live.roll_owner:
			_bb_frame(id,inner,foe,live)
		return
	if live.take=="ray" and live.get("observe_hold",true):
		if _ap_jet(c,live):
			live.hold.ticks += 1
			live.hold.seconds = c.held
			if _ap_contact(c,foe):
				live.hold.contacts += 1
		elif live.hold.released and c.held<0.0 and _film_stream(c).is_empty():
			live.hold.stopped = true
	if id in BOTH_FILM:
		_bb_frame(id,c,foe,live)
		return
	if id in XY_FILM:
		_xy_frame(id,c,foe,live)
		return
	elif live.take=="cross":
		_vw_cross(id,c,live)
		if id=="shadow+levitation" and live.hits.is_empty() and not live.notes.has("hop"):
			# A running torso bobs. Measure the lift from the last step
			# before entering the armed row, not the pose at cast time.
			live.entry_y = foe.torso.global_position.y
	if live.take!="cross" and (id in VW_BENCH or live.has("projectile")):
		_vw_piece(c,live)
	if live.hits.is_empty():
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.severed or p.missing or not foe.alive:
		return
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var proof := {}
	var effect := ""
	var focus := p.global_position
	match id:
		"size+alchemy":
			const Cuff := preload("res://scripts/duel/pairs/rubber_plate.gd")
			for q: Dictionary in c.cuffs:
				if q.f==foe and q.p==p and q.end>c.age and Cuff.live(c,q):
					if live.take=="cross" and (n.get("bounce")!=uid or not c.rebounded.has(uid)):
						return
					effect = "spring_cuff"
					proof = {"pad_s":q.end-c.age,"bounce":n.get("bounce")==uid}
					break
		"nature+size":
			if n.has("snapped") and c.changes.has(uid) and float(c.changes[uid].k)>1.0 and Knockback.body_mass(foe)>float(live.original):
				effect = "heavy_root_snap"
				proof = {"scale":c.changes[uid].k,"extra_kg":Knockback.body_mass(foe)-float(live.original)}
		"size+nature":
			if c.leaves.has(uid) and n.get("leaf")==uid:
				var q: Dictionary = c.leaves[uid]
				if q.f==foe and q.end>c.age and is_instance_valid(q.rod) and m.wizard(1).held_wand()==q.rod and q.rod.get_meta(&"heartwood_twigs",-1)==c.get_instance_id():
					effect = "wand_twigs"
					proof = {"twig_s":q.end-c.age,"wood":q.rod.material_count(["wood"])}
		"animation+size":
			if n.get("pinned")==uid and n.get("grown")==uid and c.holds.any(func(g): return is_instance_valid(g) and g.pair==c and g.f==foe and not g.done and g.left>0.0):
				effect = "bench_pin"
				proof = {"grips":c.holds.size(),"stock":live.stock}
		"size+animation":
			if live.take=="cross":
				if c.tread>=0.0 and c.wall_go<0.0 and is_instance_valid(c.gate) and not c.gate.broken and c._touched.has(uid):
					effect = "walking_cover"
					proof = {"travel_m":c.walk_start.distance_to(c.walk_end),"stock":live.stock}
			elif n.get("arrival_scale",0.0)>n.get("first_scale",INF) and n.get("arrival_pace",0.0)>0 and live.growth:
				effect = "growing_stool"
				proof = {"scale":n.arrival_scale,"initial":n.first_scale,"pace":n.arrival_pace,"stock":live.stock}
		"levitation+shadow":
			if n.get("blindfold")==uid and c.masks.has(uid) and c.masks[uid].end>c.age and c.home.blinded(foe):
				effect = "moon_blindfold"
				proof = {"veil_s":c.masks[uid].end-c.age}
		"shadow+levitation":
			var base_y := float(live.get("entry_y",live.before.y))
			if live.take=="cross" and not live.has("entry_height"):
				live.entry_height = base_y
				print("VW_ENTRY baseline=",base_y," cast=",live.before.y)
			if n.get("hop",0.0)>0.16 and foe.torso.linear_velocity.y>0.16 and foe.torso.global_position.y>base_y+0.045:
				effect = "smoke_lift"
				proof = {"kick":n.hop,"rise":foe.torso.global_position.y-base_y,"up":foe.torso.linear_velocity.y}
		"shadow+psychic":
			if n.get("whisper")==uid and foe in c.ears and foe.has_meta(&"psychic_step") and not n.has("watched"):
				var controller: Variant = foe.get_meta(&"psychic_step")
				if is_instance_valid(controller):
					var inverted: Vector3 = controller.drive(Vector3.RIGHT)
					if inverted.x<0.0:
						effect = "averted_confusion"
						proof = {"drive":inverted.x}
		"shadow+lightning":
			if n.get("limp")==uid and foe.stagger>0.0 and is_instance_valid(c.court.matter):
				var voltage := float(c.court.matter.read(p).charge)
				if voltage>0.0:
					effect = "charged_stagger"
					proof = {"stagger":foe.stagger,"charge":voltage}
		"lightning+shadow":
			if c.trip_due.has(uid) and c.trip_due[uid]>c.age and h.event.charge_e>0.0 and n.has("live_wire") and not c.threads.is_empty():
				var wire: Dictionary = c.threads.back()
				if wire.end>c.age and wire.points.size()>=2:
					effect = "live_tripwire"
					proof = {"points":wire.points.size(),"charge":h.event.charge_e,"trip_s":c.trip_due[uid]-c.age}
		"metal+shadow","shadow+metal":
			const Plate := preload("res://scripts/duel/pairs/iron_shadow.gd")
			var reg: Dictionary = c.shrouds if id=="metal+shadow" else c.weights
			if reg.has(uid):
				var q: Dictionary = reg[uid]
				if q.get("f")==foe and q.end>c.age and Plate.live(q):
					focus = q.p.global_position
					if id=="metal+shadow" and n.get("shroud")==uid and n.get("soot_blind")==uid and c.home.blinded(foe):
						effect = "soot_on_iron"
					elif id=="shadow+metal" and n.get("magnetised")==uid and not q.own:
						effect = "magnetised_plate"
					proof = {"plate":String(q.p.part_name),"seconds":q.end-c.age}
	if effect.is_empty() or not focus.is_finite():
		return
	if not live.response:
		live.proof = proof
		live.effect_name = effect
		live.response = true
	live.focus_ap = focus


# AX and AY use the ordinary duel pen, controller and confirmed HitQueue events.
# Only light fixtures and the unspent cold limb are staged before drawing.
func _xy_stage(id: String, foe: Fighter, live: Dictionary) -> void:
	const Lamps := preload("res://scripts/duel/pairs/snuffer_lamps.gd")
	live.xy_timing = {"alarm":0.0,"impact":-1.0}
	var feet: Vector3 = live.before.slide(UP)
	if id in ["shadow+necromancy","necromancy+shadow","shadow+life","shadow+blood"]:
		for lamp: Light3D in Lamps.fixtures(m.court):
			lamp.visible = false
	if id=="shadow+necromancy":
		# Same cold stock as dark_floor_kit. Only the summon can spend it.
		var arm: VoxelPart = foe.by_name.forearmL
		var keep := PackedInt32Array()
		for i: int in arm.fx.size():
			if arm.alive[i] and arm.fy[i]<=3:
				keep.append(i)
		foe.sever(arm,{"removed":[],"severed":[]},keep,true)
		arm.freeze = true
		arm.global_position = feet+Vector3.LEFT*1.75+UP*0.26
		live.stock = arm
		check(arm.severed and not arm.has_meta(&"ossuary_spent"),"xy real remains "+id+" "+String(live.take))
	elif id=="necromancy+shadow":
		var light := OmniLight3D.new()
		light.name = "NorthStudyLantern"
		m.court.add_child(light)
		light.global_position = feet+Vector3(0.0,2.1,1.87)
		light.omni_range = 6.2
		light.light_energy = 3.1
	if id=="gravity+shadow":
		live.drop_frames = 0
		if live.take=="cross":
			live.mid = feet+Vector3.LEFT*1.95
	if live.take!="cross" and id in ["blood+shadow","shadow+blood","shadow+arcane","arcane+shadow"]:
		live.aim_arm = foe.head


func _xy_launch(id: String, c: Node, live: Dictionary) -> void:
	if live.take!="cross":
		if c.spec.form!="bolt":
			return
		if id=="gravity+shadow":
			live.launched = c.sky and c.thrown.is_empty() and c.marks.size()==1 and c.marks[0].due>c.age and c.marks[0].at.is_finite()
		else:
			live.launched = _vw_piece(c,live)
		return
	if c.spec.form!="wall" or not c.thrown.is_empty() or not c.struck.is_empty():
		return
	live.alarm = float(c.cfg.arm_s)
	match id:
		"gravity+shadow","life+shadow":
			if c.marks.size()>=3:
				live.alarm = float(c.marks[0].due)
				live.launched = c.marks.all(func(q): return q.at.is_finite() and q.due>c.age and q.r>0.0)
		"blood+shadow":
			live.launched = c.cross_at>c.age and c.line.size()>=3 and c.line.all(func(q): return q.at.is_finite() and q.r>0.0)
		"time+shadow":
			live.launched = c.sites.size()>=3 and c.sites.all(func(q): return q.at.is_finite() and q.ready>c.age and not q.open)
		_:
			live.launched = c.mounts.size()>=3 and c.mounts.all(func(q): return q.alive and q.kind=="wall" and q.armed>c.age and q.at.is_finite())
	live.xy_timing.alarm = live.alarm


func _xy_enter(id: String, c: Node, live: Dictionary) -> void:
	if not live.launched or live.has("clear"):
		return
	if id=="gravity+shadow":
		# The overhead shape hits exactly once, while the row falls.
		if c.age<live.alarm*0.33 or c.age>=live.alarm:
			return
		live.entry = c.sky and c.marks.size()>=3 and c.marks.all(func(q): return q.due>c.age and not q.lifted)
	elif c.age<maxf(0.79,float(live.alarm)):
		return
	elif id=="life+shadow":
		live.entry = c.fields.size()>=3 and c.fields.all(func(q): return q.t>=live.alarm and q.end>c.age)
	elif id=="blood+shadow":
		var scan := float(c.cross_at)-float(c.cfg.scan_s)
		live.entry = c.line.size()>=3 and scan+0.00001>=live.alarm and scan<=c.age+0.00001 and c.cross_at>=c.age
	elif id=="time+shadow":
		live.entry = c.sites.size()>=3 and c.sites.all(func(q): return q.open and q.ready<=c.age) and c._touched.is_empty()
	else:
		live.entry = c.mounts.size()>=3 and c.mounts.all(func(q): return q.alive and q.kind=="wall" and q.armed<=c.age and q.end>c.age)
	live.clear = live.hits.is_empty() and c.struck.is_empty() and not live.notes.has("pressure") and not live.notes.has("waiting")
	if live.entry and live.clear:
		_step_in_until = clock+roundi(HZ*(0.65 if id=="gravity+shadow" else 1.05))


func _xy_frame(id: String, c: Node, foe: Fighter, live: Dictionary) -> void:
	const Tissue := preload("res://scripts/duel/pairs/edge_flow.gd")
	if live.take=="cross":
		_xy_enter(id,c,live)
	var uid := foe.get_instance_id()
	if id=="shadow+time" and c.sleeves.has(uid):
		var sleeve: Dictionary = c.sleeves[uid]
		if sleeve.f==foe and sleeve.due>c.age and not sleeve.pulled and foe.get_meta(&"dark_time_sleeve",-1)==live.owner:
			live.sleeve = sleeve.p
	if live.hits.is_empty() or not foe.alive or c.retired:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.severed or p.missing:
		return
	var n: Dictionary = live.notes
	var tether: bool = id in ["shadow+necromancy","shadow+life"] and live.take=="cross" and n.get("ankle")==uid
	if n.get("paid_off")!=foe or (n.get("pressure")!=uid and not tether):
		return
	var proof := {}
	var effect := ""
	var focus := p.global_position
	match id:
		"shadow+necromancy","necromancy+shadow","shadow+life":
			if n.get("ankle")!=uid:
				return
			for bind: Dictionary in c.bound:
				if bind.f!=foe or not is_instance_valid(bind.p) or bind.p.fighter!=foe or bind.p.severed or bind.p.missing:
					continue
				if not is_instance_valid(bind.hold) or bind.hold.done or bind.hold.left<=0.0 or bind.hold.f!=foe or bind.hold.pair!=c:
					continue
				focus = bind.p.global_position
				proof = {"grip_s":bind.hold.left}
				if id=="shadow+life" and n.has("sprout"):
					effect = "vine_ankle"
				elif id=="shadow+necromancy" and is_instance_valid(bind.slot) and c.raised==1 and n.has("wraith") and is_instance_valid(live.stock) and live.stock.has_meta(&"ossuary_spent"):
					effect = "wraith_ankle"
					proof.stock = true
				elif id=="necromancy+shadow" and n.has("reaching") and is_instance_valid(bind.slot) and bind.has("shadow") and bind.shadow.owner==foe:
					var gap: float = bind.shadow.a.distance_to(bind.shadow.b)
					if gap>=float(c.cfg.min_length):
						effect = "shadow_hands"
						proof.shadow_m = gap
				break
		"life+shadow":
			var hood: Dictionary = c.hoods.get(uid,{})
			if n.get("brim")==uid and n.get("sown")==uid and hood.get("f")==foe and hood.grown and not hood.ally and hood.end>c.age and c.home.blinded(foe):
				focus = foe.head.global_position
				effect = "moss_blind"
				proof = {"veil_s":hood.end-c.age}
		"shadow+blood":
			var mark: Dictionary = c.soaked_marks.get(uid,{})
			if n.get("nick")==uid and mark.get("f")==foe and mark.end>c.age and foe.get_meta(&"ord_dark_bleed",null)==c and c.in_shade(p) and Tissue.tissue(h.result,p):
				effect = "shaded_nick"
				proof = {"mark_s":mark.end-c.age,"dark":true}
		"blood+shadow":
			var lid: Dictionary = c.shutters.get(uid,{})
			if n.get("shutter")==uid and lid.get("f")==foe and lid.p==p and c._alive(lid) and Tissue.tissue(h.result,p):
				var right := Vector3.LEFT.rotated(UP,m.wizard(1).face_yaw)
				focus = foe.head.global_position
				var side: Vector3 = right*float(lid.side)
				if c.blocks_eye(foe,focus,right,focus+side) and not c.blocks_eye(foe,focus,right,focus-side):
					effect = "shutter"
					proof = {"shutter_s":lid.end-c.age,"side":lid.side}
		"shadow+arcane","arcane+shadow":
			var knot: Dictionary = c.knots.get(uid,{})
			if knot.get("f")==foe and knot.end>c.age and c.keep(knot) and is_instance_valid(knot.p):
				focus = knot.p.global_position
				if id=="shadow+arcane" and n.get("darkened")==uid and knot.w==m.wizard(1) and knot.held==m.wizard(1).held_wand():
					effect = "dark_wand"
					proof = {"wand_s":knot.end-c.age}
				elif id=="arcane+shadow" and n.get("band")==uid and c.home.blinded(foe) and (live.take!="cross" or n.get("pane")==uid):
					effect = "blind_ribbon"
					proof = {"veil_s":knot.end-c.age}
		"shadow+time":
			if live.get("sleeve")==p and n.get("waiting")==uid and n.get("timeout")==uid and not n.has("written") and not c.snaps.is_empty():
				var delay := float(live.at.timeout)-float(live.at.waiting)
				if delay>=Tuning.f("combo.held_strike.max_s")-0.00001:
					focus = c.snaps.back().at
					effect = "waited_strike"
					proof = {"delay_s":delay}
		"time+shadow":
			if n.get("hit")!=p or not n.has("bank"):
				return
			for bank: Dictionary in c.pockets:
				if bank.end<=c.age or bank.loose:
					continue
				var at := Geometry3D.get_closest_point_to_segment(p.global_position,bank.a,bank.b)
				if at.distance_to(p.global_position)>float(bank.r)+p.half_ext.length():
					continue
				var factor: float = c.clockwork.rate(at)
				if factor>0.0 and factor<1.0 and c.obscures(at+Vector3.RIGHT,at+Vector3.LEFT):
					focus = at
					effect = "still_smoke"
					proof = {"factor":factor,"bank_s":bank.end-c.age,"obstructed":true}
					break
		"gravity+shadow":
			if not n.has("landed") or not n.has("poured"):
				return
			for fog: Dictionary in c.banks:
				var high: float = c._height(fog)
				if high<=0.0 or fog.end<=c.age or (fog.at as Vector3).distance_to(foe.torso.global_position.slide(UP))>1.65:
					continue
				var mid: Vector3 = fog.at+UP*high*0.5
				var offset := Vector3.RIGHT*1.1
				if c.obscures(mid-offset,mid+offset) and not c.obscures(mid-offset+UP*2.0,mid+offset+UP*2.0):
					focus = mid
					effect = "low_smoke"
					proof = {"height_m":high,"obstructed":true,"clear_above":true}
					break
		"shadow+gravity":
			var grip: Dictionary = c.tugs.get(uid,{})
			if n.get("drawn")==uid and grip.get("f")==foe and grip.end>c.age and c._active(grip.q) and (grip.q.at as Vector3).distance_to(foe.torso.global_position)<=float(grip.q.reach):
				focus = grip.q.at
				effect = "dark_well"
				proof = {"tug_s":grip.end-c.age,"reach_m":grip.q.reach}
	if effect.is_empty() or not focus.is_finite():
		return
	if not live.response:
		live.proof = proof
		live.effect_name = effect
		live.response = true
	live.focus_ap = focus


# BB and BC. Only stage physical stock and ordinary lighting before release.
# The scene code must reserve and spend it, and own every secondary strike.
# Loose rubble naturally freezes after a second at rest. Drop the actual
# plate after drawing, before the paid launch, so it is still loose at impact.
func _bc_drop_iron(live: Dictionary) -> void:
	var base: Vector3 = live.before.slide(UP)+Vector3.LEFT*(1.23 if live.take=="cross" else 0.0)
	var plate := Breakable.Piece.new()
	plate.collision_layer = Breakable.LAYER_RUBBLE
	plate.collision_mask = VoxelPart.LAYER_WORLD
	plate.mass = 0.86
	var shell := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.16,0.17,0.08)
	shell.shape = box
	plate.add_child(shell)
	var face := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box.size
	face.mesh = mesh
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("9fb3c8")
	steel.metallic = 0.58
	face.material_override = steel
	plate.add_child(face)
	plate.set_meta(&"kind","iron")
	m.court.add_child(plate)
	plate.global_position = base+Vector3.BACK*1.03+UP*0.18
	plate.add_to_group(&"ammo")
	live.plate = plate
	# Let the loose body enter physics before inspecting the charged spell.
	await Kit.steps(self,2)
	check(is_instance_valid(plate) and plate.is_inside_tree() and not plate.freeze and plate.is_in_group(&"ammo") \
			and not plate.has_meta(&"ord_scavenged"),"bc loose iron necromancy+metal "+String(live.take))


# A rising guard can completely cover the struck torso. Follow an exposed
# limb through the normal reticle, with the same wand and held command.
func _bc_guard_sight(foe: Fighter, live: Dictionary) -> Vector3:
	var c: Node = live.actor
	var hand := m.wizard(0).tip()
	var eye: Vector3 = m.inputs[0].cam.global_position
	for part: VoxelPart in [foe.torso,foe.by_name.forearmL,foe.by_name.forearmR,foe.head,foe.by_name.shinL,foe.by_name.shinR]:
		if not is_instance_valid(part) or part.severed or part.missing:
			continue
		var pt := part.global_position
		if part==foe.head:
			pt += UP*part.half_ext.y*0.69
		if c.sees(hand,pt) and c.sees(eye,pt):
			return pt
	return foe.torso.global_position


func _bb_stage(id: String, foe: Fighter, live: Dictionary) -> void:
	const Lamps := preload("res://scripts/duel/pairs/snuffer_lamps.gd")
	live.xy_timing = {"alarm":0.0,"impact":-1.0}
	var feet: Vector3 = live.before.slide(UP)
	var cross: bool = live.take=="cross"
	if id in BB_FILM:
		for lamp: Light3D in Lamps.fixtures(m.court):
			lamp.visible = false
	if id=="shadow+animation":
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.62,1.14,0.071)
		var hanging := Breakable.make(m.court,"curtain","wood",live.before+Vector3.FORWARD*1.46+Vector3.LEFT*(1.05 if cross else 0.0),0.0,shape,Vector3.ZERO,[],{},false)
		hanging.has_chunk_model = false
		live.hanging = hanging
		live.hanging_id = hanging.get_instance_id()
		check(not hanging.broken,"bb hanging "+id+" "+String(live.take))
	if live.take=="ray" and id in ["necromancy+blood","arcane+necromancy"]:
		# Take the exposed forearm, off the centre of the opponent's body.
		live.aim_arm = foe.by_name.forearmR
	if id in DNDO_FILM:
		_dn_stage(id,foe,live,feet)
		return
	if id in DRALL_FILM:
		_fw_stage(id,foe,live,feet)
		return
	if id in DPDQ_FILM:
		_dp_stage(id,foe,live,feet)
		return
	if id in DLDM_FILM:
		_dl_stage(id,foe,live,feet)
		return
	if id in DJDK_FILM:
		_dj_stage(id,foe,live,feet)
		return
	if id in DHDI_FILM:
		_dh_stage(id,foe,live,feet)
		return
	if id in DFDG_FILM:
		_df_stage(id,foe,live,feet)
		return
	if id in DDDE_FILM:
		_dd_stage(id,foe,live,feet)
		return
	if id in DBDC_FILM:
		_db_stage(id,foe,live,feet)
		return
	if id in CZDA_FILM:
		_cz_stage(id,foe,live,feet)
		return
	if id in CXCY_FILM:
		_cx_stage(id,foe,live,feet)
		return
	if id in CVCW_FILM:
		_cv_stage(id,foe,live,feet)
		return
	if id in CTCU_FILM:
		_ct_stage(id,foe,live,feet)
		return
	if id in CRCS_FILM:
		_cr_stage(id,foe,live,feet)
		return
	if id in CPCQ_FILM:
		_cp_stage(id,foe,live,feet)
		return
	if id in CNCO_FILM:
		_cn_stage(id,foe,live,feet)
		return
	if id in CLCM_FILM:
		_cl_stage(id,foe,live,feet)
		return
	if id in HOURS_FILM:
		_cj_stage(id,foe,live,feet)
		return
	if id in CI_FILM:
		_ci_stage(id,foe,live,feet)
		return
	if id in CH_FILM:
		_ch_stage(id,foe,live,feet)
		return
	if id in CG_FILM:
		_cg_stage(id,foe,live,feet)
		return
	if id in CF_FILM:
		_cf_stage(id,foe,live,feet)
		return
	if id in VEILED_FILM:
		_cd_stage(id,foe,live,feet)
		return
	if id in MASKED_FILM:
		_cb_stage(id,foe,live,feet)
		return
	if id in CA_FILM:
		_ca_stage(id,foe,live,feet)
		return
	if id in BZ_FILM:
		_bz_stage(id,foe,live,feet)
		return
	if id in BY_FILM:
		_by_stage(id,foe,live,feet)
		return
	if id in BX_FILM:
		_bx_stage(id,foe,live,feet)
		return
	if id in DEALS_FILM:
		_deals_stage(id,foe,live,feet)
		return
	if id in TU_FILM:
		_tu_stage(id,foe,live,feet)
		return
	if id in RS_FILM:
		_rs_stage(id,foe,live,feet)
		return
	if id in PQ_FILM:
		_pq_stage(id,foe,live,feet)
		return
	if id in NO_FILM:
		_no_stage(id,foe,live,feet)
		return
	if id in LM_FILM:
		_lm_stage(id,foe,live,feet)
		return
	if id in JK_FILM:
		_jk_stage(id,foe,live,feet)
		return
	if id in BI_FILM:
		_bi_stage(id,foe,live,feet)
		return
	if id in BH_FILM:
		_bh_stage(id,foe,live,feet)
		return
	if id in BG_FILM:
		_bg_stage(id,foe,live,feet)
		return
	if id in BF_FILM:
		_bf_stage(id,foe,live,feet)
		return
	if id in BE_FILM:
		_be_stock(id,foe,live,feet)
		return
	if id in BD_FILM:
		_bd_stock(id,foe,live,feet+Vector3.LEFT*(1.23 if cross else 0.0))
		return
	if id not in BC_FILM:
		return
	foe.set_armor_pieces([])
	var base := feet+Vector3.LEFT*(1.23 if cross else 0.0)
	if id in ["lightning+necromancy","necromancy+lightning"]:
		# Use a loose cut, off the sight line. The projected caller cannot
		# buy evidence by shooting the limb instead of striking the enemy.
		var arm: VoxelPart = foe.by_name.forearmL
		var keep := PackedInt32Array()
		for i: int in arm.fx.size():
			if arm.alive[i] and arm.fy[i]<=3:
				keep.append(i)
		foe.sever(arm,{"removed":[],"severed":[]},keep,true)
		arm.freeze = false
		arm.global_position = base+Vector3.FORWARD*(1.51 if id=="lightning+necromancy" else 1.18)+UP*0.26
		arm.linear_velocity = Vector3.ZERO
		arm.angular_velocity = Vector3.ZERO
		live.stock = arm
		if id=="necromancy+lightning":
			Matter.current.wet_part(foe.torso,1.0)
		check(arm.severed and not arm.has_meta(&"ossuary_spent"),"bc cold arm "+id+" "+String(live.take))
	elif id!="necromancy+metal" or not cross:
		# The stone column crowds the swimmer's launch above the front chip.
		var side := Vector3.BACK if id=="levitation+necromancy" and (cross or live.take=="ray") else Vector3.FORWARD
		var chip := m.court.solid.spawn({"cls":"bone","school":"necromancy","mat":"bone_chunk","heat":0.0,
			"size_m":0.18,"mass_kg":0.51,"pos":base+side*1.19+UP*0.11,"vel":Vector3.ZERO})
		chip.state = SolidPieces.REST
		chip.rest_t = -10.0
		live.stock = chip
		check(chip.cls=="bone" and chip.state==SolidPieces.REST,"bc cold bone "+id+" "+String(live.take))


func _bb_launch(id: String, c: Node, live: Dictionary) -> void:
	if id in DNDO_FILM:
		_dn_launch(id,c,live)
		return
	if id in DRALL_FILM:
		_fw_launch(id,c,live)
		return
	if id in DPDQ_FILM:
		_dp_launch(id,c,live)
		return
	if id in DLDM_FILM:
		_dl_launch(id,c,live)
		return
	if id in DJDK_FILM:
		_dj_launch(id,c,live)
		return
	if id in DHDI_FILM:
		_dh_launch(id,c,live)
		return
	if id in DFDG_FILM:
		_df_launch(id,c,live)
		return
	if id in DDDE_FILM:
		_dd_launch(id,c,live)
		return
	if id in DBDC_FILM:
		_db_launch(id,c,live)
		return
	if id in CZDA_FILM:
		_cz_launch(id,c,live)
		return
	if id in CXCY_FILM:
		_cx_launch(id,c,live)
		return
	if id in CVCW_FILM:
		_cv_launch(id,c,live)
		return
	if id in CTCU_FILM:
		_ct_launch(id,c,live)
		return
	if id in CRCS_FILM:
		_cr_launch(id,c,live)
		return
	if id in CPCQ_FILM:
		_cp_launch(id,c,live)
		return
	if id in CNCO_FILM:
		_cn_launch(id,c,live)
		return
	if id in CLCM_FILM:
		_cl_launch(id,c,live)
		return
	if id in HOURS_FILM:
		_cj_launch(id,c,live)
		return
	if id in CI_FILM:
		_ci_launch(id,c,live)
		return
	if id in CH_FILM:
		_ch_launch(id,c,live)
		return
	if id in CG_FILM:
		_cg_launch(id,c,live)
		return
	if id in CF_FILM:
		_cf_launch(id,c,live)
		return
	if id in VEILED_FILM:
		_cd_launch(id,c,live)
		return
	if id in MASKED_FILM:
		_cb_launch(id,c,live)
		return
	if id in CA_FILM:
		_ca_launch(id,c,live)
		return
	if id in BZ_FILM:
		_bz_launch(id,c,live)
		return
	if id in BY_FILM:
		_by_launch(id,c,live)
		return
	if id in BX_FILM:
		_bx_launch(id,c,live)
		return
	if id in TU_FILM:
		var crossing: bool = live.take=="cross"
		if crossing:
			live.alarm = float(c.cfg.windup_s) if id=="earth+sound" else float(c.cfg.arm_s)
			live.xy_timing.alarm = live.alarm
			if c.spec.form!="wall" or not c.thrown.is_empty() or not c.struck.is_empty() or c.age>=live.alarm:
				return
		live.launched = (crossing or c.spec.form=="bolt") and _tu_start(id,c,live,crossing)
		return
	if id in RS_FILM:
		var crossing: bool = live.take=="cross"
		if crossing:
			live.alarm = float(c.cfg.windup_s) if id in ["earth+illusion","illusion+earth","telekinesis+illusion","illusion+telekinesis"] else float(c.cfg.arm_s)
			live.xy_timing.alarm = live.alarm
			if c.spec.form!="wall" or not c.thrown.is_empty() or not c.struck.is_empty() or c.age>=live.alarm:
				return
		live.launched = (crossing or c.spec.form=="bolt") and _rs_start(id,c,live,crossing)
		return
	if id in PQ_FILM:
		var crossing: bool = live.take=="cross"
		if crossing:
			live.alarm = float(c.marks[0].due) if id=="space+gravity" and not c.marks.is_empty() else float(c.cfg.arm_s)
			live.xy_timing.alarm = live.alarm
			if c.spec.form!="wall" or not c.thrown.is_empty() or not c.struck.is_empty() or c.age>=live.alarm:
				return
		live.launched = (crossing or c.spec.form=="bolt") and _pq_start(id,c,live,crossing)
		return
	if id in NO_FILM:
		var crossing: bool = live.take=="cross"
		if crossing:
			live.alarm = float(c.cfg.wall_s if id in ["sound+beasts","beasts+light"] else c.cfg.arm_s)
			live.xy_timing.alarm = live.alarm
			if c.spec.form!="wall" or not c.thrown.is_empty() or not c.struck.is_empty() or c.age>=live.alarm:
				return
		live.launched = (crossing or c.spec.form=="bolt") and _no_start(id,c,live,crossing)
		return
	if id in LM_FILM:
		var crossing: bool = live.take=="cross"
		if crossing:
			if id=="psychic+beasts":
				# This pane is live on release. Only an actual turn can get a pupil hit.
				live.alarm = 0.0
				live.xy_timing.alarm = 0.0
				live.launched = c.spec.form=="wall" and c.struck.is_empty() and _lm_start(id,c,live,true)
				return
			live.alarm = float(c.cfg.arm_s)
			live.xy_timing.alarm = live.alarm
			if c.spec.form!="wall" or not c.thrown.is_empty() or not c.struck.is_empty() or c.age>=live.alarm:
				return
		live.launched = (crossing or c.spec.form=="bolt") and _lm_start(id,c,live,crossing)
		return
	if id in JK_FILM:
		if live.take=="cross":
			live.alarm = float(c.cfg.arm_s)
			live.xy_timing.alarm = live.alarm
			live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and c.age<live.alarm and _jk_start(id,c,live,true)
		else:
			live.launched = c.spec.form=="bolt" and _jk_start(id,c,live,false)
		return
	if live.take!="cross":
		if c.spec.form!="bolt":
			return
		if id=="gravity+necromancy":
			live.launched = c.sky and c.thrown.is_empty() and c.marks.size()==1 and c.marks[0].at.is_finite() and c.marks[0].due>c.age and is_equal_approx(c.marks[0].due-c.marks[0].born,Tuning.f("combo.gravity_drop_delay_s"))
			return
		if id in BI_FILM:
			live.launched = c.thrown.is_empty() and _bi_start(id,c,live,false)
			return
		if id in ["beasts+necromancy","beasts+water"]:
			live.launched = c.thrown.is_empty() and c.pets.size()==1 and c.pets[0].pair==c and not c.pets[0].dead and c.pets[0].hp>0.0
			return
		if id=="light+necromancy":
			live.launched = c.thrown.is_empty() and not c.streaks.is_empty() and c.streaks[0].a.is_equal_approx(c.ev.tip) and c.streaks[0].b.is_finite()
			return
		if id=="nature+necromancy":
			live.launched = c.thrown.is_empty() and c.tendrils.size()==1 and c.tendrils[0].at.is_finite() and c.tendrils[0].tip.is_finite() and not c.torn
			return
		if id=="animation+necromancy":
			live.launched = not c.wake.is_empty() and c.wake.go>c.age and c.wake.from.is_finite() and not c.wake.dir.is_zero_approx()
			return
		if id=="alchemy+necromancy":
			live.launched = _vw_piece(c,live) and live.projectile.get_meta(&"alchemy_bead",0)==live.owner and live.projectile.g>0.0
			return
		if id=="sound+necromancy":
			live.launched = c.thrown.is_empty() and live.notes.has("launched") and not c.wave.is_empty() and c.wave.b.is_finite() and c.wave.reach>0.0
			return
		if id not in BB_FRONTS:
			live.launched = _vw_piece(c,live)
			return
		if not c.thrown.is_empty():
			return
		match id:
			"nature+shadow":
				live.launched = c.roots.size()==1 and c.roots[0].kind=="bolt" and c.roots[0].at.is_finite() and c.roots[0].goal.is_finite()
			"animation+shadow":
				live.launched = c.tracks.size()==1 and c.tracks[0].at.is_finite() and not c.consumed and c._ready_prop()
			"beasts+shadow":
				live.launched = c.born and c.pets.size()==1 and c.pets[0].pair==c and c.pets[0].bites==0
			"lightning+necromancy":
				live.launched = c.discharge or _bb_front(id,c).is_finite()
			"levitation+necromancy":
				live.launched = c.gates.size()==1 and c.gates[0].mode=="sail" and c.gates[0].at.is_finite()
		return
	if c.spec.form!="wall" or not c.thrown.is_empty() or not c.struck.is_empty():
		return
	live.alarm = float(c.cfg.arm_s)
	match id:
		"space+necromancy","telekinesis+space","size+beasts","beasts+size","air+beasts","beasts+air":
			live.launched = _bi_start(id,c,live,true)
		"beasts+necromancy","water+beasts":
			live.launched = c.posts.size()>=3 and c.posts.all(func(v):return v.is_finite()) and c.age<live.alarm
		"beasts+water":
			live.launched = c.pets.size()==2 and c.pets.all(func(p):return p.pair==c and not p.dead and p.ready_at>c.age)
		"light+necromancy":
			live.alarm = 0.0
			live.launched = c.posts.size()>=3 and c.posts.all(func(v):return v.is_finite())
		"animation+necromancy":
			live.alarm = 0.0
			live.launched = is_instance_valid(c.gate) and not c.gate.broken and c.gate.get_meta(&"awake_wall",false)
		"illusion+necromancy":
			# A single armed site and separate decoy silhouettes.
			live.launched = c.marks.size()==1 and c.marks[0].at.is_finite() and c.marks[0].due>c.age and c.marks[0].r>0.0 and c.silhouettes.size()>=1
		"psychic+necromancy":
			# The pane forms at release. Keep the opponent looking away.
			live.alarm = 0.0
			live.launched = _vw_turn and not c.pane.is_empty() and c.pane.at.is_finite() and c.pane.r>0.0
		"nature+shadow":
			live.launched = c.roots.size()>=3 and c.roots.all(func(q):return q.kind=="wall" and q.goal.is_finite())
		"animation+shadow","beasts+shadow":
			live.launched = c.posts.size()>=3 and c.posts.all(func(at):return at.is_finite()) and c.age<live.alarm
		"shadow+nature","shadow+animation","shadow+beasts","necromancy+lightning","necromancy+psychic","necromancy+life":
			live.launched = c.mounts.size()>=3 and c.mounts.all(func(q):return q.alive and q.kind=="wall" and q.armed>c.age and q.at.is_finite())
		_:
			if c.marks.size()>=3:
				live.alarm = float(c.marks[0].due)
				live.launched = c.marks.all(func(q):return q.at.is_finite() and q.due>c.age and q.r>0.0)
	live.xy_timing.alarm = live.alarm


func _bb_enter(id: String, c: Node, live: Dictionary) -> void:
	if id in TU_FILM:
		if not live.launched or live.has("clear") or c.age<maxf(0.79,float(live.alarm)):
			return
		if not _tu_ready(id,c,live):
			return
		live.entry = true
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not live.notes.has("pressure")
		if live.clear:
			_step_in_until = clock+roundi(HZ*1.05)
		return
	if id in RS_FILM:
		if not live.launched or live.has("clear") or c.age<maxf(0.79,float(live.alarm)):
			return
		if not _rs_ready(id,c,live):
			return
		live.entry = true
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not live.notes.has("pressure")
		if live.clear:
			_step_in_until = clock+roundi(HZ*1.05)
		return
	if id in PQ_FILM:
		if not live.launched or live.has("clear") or c.age<maxf(0.79,float(live.alarm)):
			return
		if not _pq_ready(id,c,live):
			return
		live.entry = true
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not live.notes.has("pressure")
		if live.clear:
			_step_in_until = clock+roundi(HZ*1.05)
		return
	if id in NO_FILM:
		if not live.launched or live.has("clear") or c.age<maxf(0.79,float(live.alarm)):
			return
		if not _no_ready(id,c,live):
			return
		live.entry = true
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not live.notes.has("pressure")
		if live.clear:
			# Root Lurker targets a patch of ground. Take one step
			# across the guard and plant both feet, without dodging.
			_step_in_until = clock+roundi(HZ*(0.32 if id=="beasts+nature" else 1.05))
		return
	if id in LM_FILM:
		if id=="psychic+beasts" and _vw_turn and live.entry and float(live.before.x)-m.wizard(1).f.torso.global_position.x>0.45:
			_vw_turn = false
		if not live.launched or live.has("clear") or c.age<maxf(0.79,float(live.alarm)):
			return
		if not _lm_ready(id,c,live):
			return
		live.entry = true
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not live.notes.has("pressure")
		if live.clear:
			_step_in_until = clock+roundi(HZ*1.05)
		return
	if id in JK_FILM:
		# These rollers travel for only two steps. Approach during the
		# warning, then observe the actual armed roll before contact.
		if id=="beasts+earth":
			if not live.launched or c.age<0.19 or live.entry:
				return
			if not live.has("clear"):
				live.clear = c.age<live.alarm and live.hits.is_empty() and c.struck.is_empty() and c.pets.size()==2 and c.pets.all(func(p):return p.pair==c and not p.dead and p.ready_at>c.age)
				if live.clear:
					_step_in_until = clock+roundi(HZ*0.65)
			if live.clear and c.age>live.alarm and live.hits.is_empty() and c.struck.is_empty() and live.notes.has("roll"):
				live.entry = _jk_ready(id,c,live)
			return
		# The stone lip rises once at arm_s. Walk into the visible warning.
		var lip := id=="earth+beasts"
		if not live.launched or live.has("clear") or c.age<(0.19 if lip else maxf(0.79,float(live.alarm))):
			return
		live.entry = _jk_ready(id,c,live)
		# After each dash the animal perches for one recovery beat.
		if id=="beasts+lightning" and not live.entry:
			return
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not live.notes.has("pressure")
		if live.entry and live.clear:
			_step_in_until = clock+roundi(HZ*(0.65 if lip else 1.05))
		return
	if id in ["gravity+necromancy","necromancy+gravity"]:
		# The well and the drop check the footprint precisely on opening.
		# Enter in response to the actual row warning, before the one impact.
		if not live.launched or live.has("clear") or c.age<live.alarm*0.33 or c.age>=live.alarm:
			return
		live.entry = c.marks.size()>=3 and c.marks.all(func(q):return q.due>c.age and not q.lifted and q.at.is_finite())
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not live.notes.has("pressure")
		if live.entry and live.clear:
			_step_in_until = clock+roundi(HZ*0.65)
		return
	if id=="psychic+necromancy" and _vw_turn and live.entry and float(live.before.x)-m.wizard(1).f.torso.global_position.x>0.45:
		# Turn back only after walking into the lane with averted eyes.
		_vw_turn = false
	# A Wall frog only lives for one 233 ms hop after arming. Start walking
	# at lift-off, while both frogs are still clear of the approaching rival.
	var step_at := float(live.alarm) if id=="beasts+water" else maxf(0.79,float(live.alarm))
	if not live.launched or live.has("clear") or c.age<step_at:
		return
	if id=="beasts+water" and not live.notes.has("hop"):
		return
	match id:
		"space+necromancy":
			live.entry = c.guards.any(func(g):return is_instance_valid(g) and g.pair==c and not g.dead and not g.lead.waiting and g.get_instance_id()==live.notes.get("stepped"))
		"telekinesis+space":
			live.entry = c.posts.size()>=3 and c.pulls.is_empty() and c.age<c.spec.duration_s
		"size+beasts","beasts+size":
			live.entry = c.center.is_finite() and c.pets.any(func(p):return p.pair==c and not p.dead and p.ready_at<=c.age and p.strikes==0)
		"air+beasts":
			live.entry = c.wall_due<=c.age and c.wind.gusts.any(func(g):return g.belt and not g.repelled)
		"beasts+air":
			live.entry = c.row_at.is_finite() and c.birds.any(func(p):return p.pair==c and not p.dead and p.ready_at<=c.age)
		"beasts+necromancy":
			live.entry = not c.born and c.posts.size()>=3 and c.age<c.spec.duration_s
		"water+beasts":
			live.entry = c.posts.size()>=3 and c.veil_end>c.age and c.pets.any(func(p):return p.pair==c and not p.dead and p.strikes==0)
		"beasts+water":
			live.entry = c.pets.size()==2 and c.pets.all(func(p):return p.pair==c and not p.dead and p.strikes==0 and p.ready_at<=c.age and not p.hop.is_empty())
		"light+necromancy":
			live.entry = c.posts.size()>=3 and c.posts.all(func(v):return v.is_finite()) and c.age<c.spec.duration_s
		"animation+necromancy":
			live.entry = is_instance_valid(c.gate) and not c.gate.broken and c.gate.get_meta(&"awake_wall",false) and c.cover_until>c.age
		"illusion+necromancy":
			live.entry = c.fields.size()==1 and c.fields[0].t>=live.alarm and c.fields[0].end>c.age and not c.shades.is_empty()
		"psychic+necromancy":
			live.entry = _vw_turn and not c.pane.is_empty() and not c.facing(m.wizard(1).f) and c._looks_through(m.wizard(1).f)
		"nature+shadow":
			if not c.roots.is_empty() or c.crowns.size()<3 or not c.crowns.all(func(q):return q.kind=="wall" and q.armed<=c.age and not q.lit and q.end>c.age):
				return
			live.entry = true
			for q: Dictionary in c.crowns:
				live.alarm = maxf(live.alarm,q.armed)
			live.xy_timing.alarm = live.alarm
		"animation+shadow","beasts+shadow":
			live.entry = c.posts.size()>=3 and c.posts.all(func(at):return at.is_finite()) and c.age<c.spec.duration_s
		"shadow+nature","shadow+animation","shadow+beasts","necromancy+lightning","necromancy+psychic","necromancy+life":
			live.entry = c.mounts.size()>=3 and c.mounts.all(func(q):return q.kind=="wall" and q.alive and q.armed<=c.age and q.end>c.age)
		"levitation+necromancy":
			live.entry = c.gates.size()>=3 and c.gates.all(func(q):return q.mode=="park" and q.end>c.age)
		_:
			live.entry = c.fields.size()>=3 and c.fields.all(func(q):return q.t>=live.alarm and q.end>c.age)
	live.clear = live.hits.is_empty() and c.struck.is_empty() and not live.notes.has("pressure")
	if live.entry and live.clear:
		_step_in_until = clock+roundi(HZ*1.05)


func _bb_front(id: String,c: Node) -> Vector3:
	if id in DNDO_FILM:
		return _dn_front(id,c)
	if id in DRALL_FILM:
		return _fw_front(id,c)
	if id in DPDQ_FILM:
		return _dp_front(id,c)
	if id in DLDM_FILM:
		return _dl_front(id,c)
	if id in DJDK_FILM:
		return _dj_front(id,c)
	if id in DHDI_FILM:
		return _dh_front(id,c)
	if id in DFDG_FILM:
		return _df_front(id,c)
	if id in DDDE_FILM:
		return _dd_front(id,c)
	if id in DBDC_FILM:
		return _db_front(id,c)
	if id in CZDA_FILM:
		return _cz_front(id,c)
	if id in CXCY_FILM:
		return _cx_front(id,c)
	if id in CVCW_FILM:
		return _cv_front(id,c)
	if id in CTCU_FILM:
		return _ct_front(id,c)
	if id in CRCS_FILM:
		return _cr_front(id,c)
	if id in CPCQ_FILM:
		return _cp_front(id,c)
	if id in CNCO_FILM:
		return _cn_front(id,c)
	if id in CLCM_FILM:
		return _cl_front(id,c)
	if id in HOURS_FILM:
		return _cj_front(id,c)
	if id in CH_FILM:
		return _ch_front(id,c)
	if id in CG_FILM:
		return _cg_front(id,c)
	if id in CF_FILM:
		return _cf_front(id,c)
	if id in VEILED_FILM:
		return _cd_front(id,c)
	if id in MASKED_FILM:
		return _cb_front(id,c)
	if id in CA_FILM:
		return _ca_front(id,c)
	if id in BZ_FILM:
		return _bz_front(id,c)
	if id=="nature+blades":
		return _by_front(c)
	if id in BX_FILM:
		return _bx_front(id,c)
	if id in DEALS_FILM:
		return _deals_front(id,c)
	if id in JK_FILM:
		return _jk_front(id,c)
	if id in TU_FILM:
		return _tu_front(id,c)
	if id in RS_FILM:
		return _rs_front(id,c)
	if id in PQ_FILM:
		return _pq_front(id,c)
	if id in NO_FILM:
		return _no_front(id,c)
	if id in LM_FILM:
		return _lm_front(id,c)
	if id in BI_FILM:
		return _bi_front(id,c)
	match id:
		"beasts+necromancy","beasts+water":
			for animal: Node3D in c.pets:
				if is_instance_valid(animal) and animal.pair==c and not animal.dead and animal.global_position.distance_to(c.ev.tip)>0.39:
					return animal.global_position+UP*0.29
		"nature+necromancy":
			if not c.tendrils.is_empty() and c.tendrils[0].path.size()>1:
				return c.tendrils[0].at+UP*0.14
		"light+necromancy":
			if not c.streaks.is_empty() and c.told.has("pit") and is_instance_valid(c.told.pit):
				var line: Dictionary = c.streaks.back()
				var limb: VoxelPart = c.told.pit
				var tip: Vector3 = line.b
				if limb.fighter==m.wizard(1).f and not limb.missing and not limb.severed and line.a.distance_to(tip)>0.25 and limb.global_position.distance_to(tip)<limb.half_ext.length()+0.28:
					return tip
		"sound+necromancy":
			if not c.wave.is_empty() and c.wave.b.distance_to(c.ev.tip)>0.20:
				return c.wave.b
		"nature+shadow":
			if c.roots.size()==1 and c.roots[0].trail.size()>1:
				return c.roots[0].at+UP*0.11
		"animation+shadow":
			if c.tracks.size()==1 and c.age>c.tracks[0].go:
				return c.tracks[0].at+UP*0.074
		"beasts+shadow":
			for pet: Node3D in c.pets:
				if pet.pair==c and pet.bites==0 and pet.global_position.distance_to(pet.origin)>0.1:
					return pet.global_position
		"lightning+necromancy":
			for arc: Dictionary in c.arcs:
				if not arc.link and arc.a.is_equal_approx(c.ev.tip) and arc.a.distance_to(arc.b)>0.24:
					return arc.b
		"levitation+necromancy":
			if c.gates.size()==1 and c.gates[0].mode=="sail":
				return c.gates[0].at
	return Vector3.INF


# Verify exact strike order, including any real delayed attack. The shared
# report independently requires distinct, queued receipts and the impulse cap.
func _bb_contacts(id: String, foe: Fighter, live: Dictionary, contacts: Array) -> int:
	if id in DNDO_FILM:
		return _dn_contacts(id,foe,live,contacts)
	if id in DRALL_FILM:
		return _fw_contacts(id,foe,live,contacts)
	if id in DPDQ_FILM:
		return _dp_contacts(id,foe,live,contacts)
	if id in DLDM_FILM:
		return _dl_contacts(id,foe,live,contacts)
	if id in DJDK_FILM:
		return _dj_contacts(id,foe,live,contacts)
	if id in DHDI_FILM:
		return _dh_contacts(id,foe,live,contacts)
	if id in DFDG_FILM:
		return _df_contacts(id,foe,live,contacts)
	if id in DDDE_FILM:
		return _dd_contacts(id,foe,live,contacts)
	if id in DBDC_FILM:
		return _db_contacts(id,foe,live,contacts)
	if id in CZDA_FILM:
		return _cz_contacts(id,foe,live,contacts)
	if id in CXCY_FILM:
		return _cx_contacts(id,foe,live,contacts)
	if id in CVCW_FILM:
		return _cv_contacts(id,foe,live,contacts)
	if id in CTCU_FILM:
		return _ct_contacts(id,foe,live,contacts)
	if id in CRCS_FILM:
		return _cr_contacts(id,foe,live,contacts)
	if id in CPCQ_FILM:
		return _cp_contacts(id,foe,live,contacts)
	if id in CNCO_FILM:
		return _cn_contacts(id,foe,live,contacts)
	if id in CLCM_FILM:
		return _cl_contacts(id,foe,live,contacts)
	if id in HOURS_FILM:
		return _cj_contacts(id,foe,live,contacts)
	if id in CI_FILM:
		return _ci_contacts(id,foe,live,contacts)
	if id in CH_FILM:
		return _ch_contacts(id,foe,live,contacts)
	if id in CG_FILM:
		return _cg_contacts(id,foe,live,contacts)
	if id in CF_FILM:
		return _cf_contacts(id,foe,live,contacts)
	if id in VEILED_FILM:
		return _cd_contacts(id,foe,live,contacts)
	if id in MASKED_FILM:
		return _cb_contacts(id,foe,live,contacts)
	if id in CA_FILM:
		return _ca_contacts(id,foe,live,contacts)
	if id in BZ_FILM:
		return _bz_contacts(id,foe,live,contacts)
	if id in BY_FILM:
		return _by_contacts(id,foe,live,contacts)
	if id in BX_FILM:
		return _bx_contacts(id,foe,live,contacts)
	if id in DEALS_FILM:
		return _deals_contacts(id,foe,live,contacts)
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	if id in JK_FILM:
		return _jk_contacts(id,foe,live,contacts)
	if id in TU_FILM:
		return _tu_contacts(id,foe,live,contacts)
	if id in RS_FILM:
		return _rs_contacts(id,foe,live,contacts)
	if id in PQ_FILM:
		return _pq_contacts(id,foe,live,contacts)
	if id in NO_FILM:
		return _no_contacts(id,foe,live,contacts)
	if id in LM_FILM:
		return _lm_contacts(id,foe,live,contacts)
	if id in BI_FILM:
		return _bi_contacts(id,foe,live,contacts)
	if id in BH_FILM:
		return _bh_contacts(id,foe,live,contacts)
	var schools := [id.get_slice("+",0)]
	match id:
		"necromancy+nature":
			if n.has("poisoned"):
				if n.poisoned!=uid or int(n.get("ticks",0))<1 or int(n.ticks)>4:
					return -1
				for i in int(n.ticks):
					schools.append("nature")
		"nature+necromancy":
			if n.has("raked") and is_instance_valid(n.raked) and n.raked.fighter==foe:
				schools.append("necromancy")
		"necromancy+animation":
			if n.get("swing")==uid or n.get("charged")==uid:
				schools.append("animation")
		"animation+necromancy":
			# BenchDrive pays its payload school, and the guard follows
			# with its own animation receipt if the claw reaches its mark.
			schools[0] = "necromancy"
			if n.get("clawed")==uid:
				schools.append("animation")
		"necromancy+illusion","illusion+necromancy":
			if id=="necromancy+illusion" and live.take=="cross" and not n.has("bone_receipt"):
				# A wall can raise its walker before anyone enters. Only
				# its paid claw, not another imaginary bolt, landed here.
				if not is_instance_valid(n.get("raked")) or n.raked.fighter!=foe or n.get("grappled")!=uid or live.hits.size()!=1 or live.hits[0].limb!=n.raked:
					return -1
			elif n.has("raked") and is_instance_valid(n.raked) and n.raked.fighter==foe:
				schools.append("necromancy")
		"necromancy+sound":
			if n.get("answered")==uid:
				schools.append("sound")
		"sound+necromancy":
			if live.take=="ray":
				live.hold.pulses = int(n.get("beat",0))
				if live.hold.pulses<1:
					return -1
				for i in int(live.hold.pulses):
					schools.append("sound")
		"arcane+necromancy","necromancy+arcane","necromancy+time","time+necromancy":
			if n.has("raked") and is_instance_valid(n.raked) and n.raked.fighter==foe:
				schools.append("necromancy")
		"gravity+necromancy","necromancy+gravity":
			if id=="gravity+necromancy":
				if int(n.get("knocks",0))<1 or int(n.knocks)>Tuning.i("combo.bone_hail.count"):
					return -1
				for i: int in range(1,int(n.knocks)):
					schools.append("gravity")
			if n.get("clawed")==uid:
				schools.append("necromancy")
		"necromancy+psychic","psychic+necromancy":
			if n.has("puppet_hit"):
				if n.puppet_hit!=uid:
					return -1
				schools.append("necromancy")
		"necromancy+life":
			if n.has("swing"):
				if n.swing!=uid:
					return -1
				schools.append("necromancy")
		"blood+necromancy","necromancy+blood":
			if n.has("raked") and is_instance_valid(n.raked) and n.raked.fighter==foe:
				schools.append("necromancy")
		"shadow+beasts":
			if n.get("bite")!=uid:
				return -1
			schools.append("beasts")
		"beasts+shadow":
			if n.get("ambush")!=uid or int(n.get("bites",0))<1 or n.bites>(3 if live.take=="cross" else 1):
				return -1
			for i: int in range(1,int(n.bites)):
				schools.append("beasts")
		"lightning+necromancy","necromancy+lightning":
			if n.get("discharge")==uid:
				schools.append("lightning")
			if live.take=="ray" and id=="lightning+necromancy":
				if live.hold.pulses<=0 or n.get("sustain")!=uid:
					return -1
				for i: int in int(live.hold.pulses):
					schools.append("lightning")
		"levitation+necromancy":
			if n.get("claw")==foe.head:
				schools.append("necromancy")
		"necromancy+levitation","metal+necromancy","necromancy+metal":
			if n.has("raked") and is_instance_valid(n.raked) and n.raked.fighter==foe:
				schools.append("necromancy")
	if schools.size()!=live.hits.size():
		return -1
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if h.school!=schools[i]:
			return -1
		if id in BG_FILM and h.kind!=("burn" if id=="light+necromancy" else "blunt"):
			return -1
		if id in BF_FILM and h.kind!="blunt":
			return -1
		if id in BE_FILM and h.kind!="blunt":
			return -1
		if id in BD_FILM and h.kind!=("cut" if id in ["blood+necromancy","necromancy+blood"] else "blunt"):
			return -1
		if h.school=="beasts" and h.kind!="cut":
			return -1
		if h.school=="lightning" and h.kind!="burn":
			return -1
		if i==1 and id=="levitation+necromancy" and live.hits[i].limb!=foe.head:
			return -1
		if i==1 and n.has("raked") and live.hits[i].limb!=n.raked:
			return -1
	return schools.size()


func _bb_frame(id: String, c: Node, foe: Fighter, live: Dictionary) -> void:
	if id in DNDO_FILM:
		_dn_frame(id,c,foe,live)
		return
	if id in DRALL_FILM:
		_fw_frame(id,c,foe,live)
		return
	if id in DPDQ_FILM:
		_dp_frame(id,c,foe,live)
		return
	if id in DLDM_FILM:
		_dl_frame(id,c,foe,live)
		return
	if id in DJDK_FILM:
		_dj_frame(id,c,foe,live)
		return
	if id in DHDI_FILM:
		_dh_frame(id,c,foe,live)
		return
	if id in DFDG_FILM:
		_df_frame(id,c,foe,live)
		return
	if id in DDDE_FILM:
		_dd_frame(id,c,foe,live)
		return
	if id in DBDC_FILM:
		_db_frame(id,c,foe,live)
		return
	if id in CZDA_FILM:
		_cz_frame(id,c,foe,live)
		return
	if id in CXCY_FILM:
		_cx_frame(id,c,foe,live)
		return
	if id in CVCW_FILM:
		_cv_frame(id,c,foe,live)
		return
	if id in CTCU_FILM:
		_ct_frame(id,c,foe,live)
		return
	if id in CRCS_FILM:
		_cr_frame(id,c,foe,live)
		return
	if id in CPCQ_FILM:
		_cp_frame(id,c,foe,live)
		return
	if id in CNCO_FILM:
		_cn_frame(id,c,foe,live)
		return
	if id in CLCM_FILM:
		_cl_frame(id,c,foe,live)
		return
	if id in HOURS_FILM:
		_cj_frame(id,c,foe,live)
		return
	if id in CI_FILM:
		_ci_frame(id,c,foe,live)
		return
	if id in CH_FILM:
		_ch_frame(id,c,foe,live)
		return
	if id in CG_FILM:
		_cg_frame(id,c,foe,live)
		return
	if id in CF_FILM:
		_cf_frame(id,c,foe,live)
		return
	if id in VEILED_FILM:
		_cd_frame(id,c,foe,live)
		return
	if id in MASKED_FILM:
		_cb_frame(id,c,foe,live)
		return
	if id in CA_FILM:
		_ca_frame(id,c,foe,live)
		return
	if id in BZ_FILM:
		_bz_frame(id,c,foe,live)
		return
	if id in BY_FILM:
		_by_frame(id,c,foe,live)
		return
	if id in BX_FILM:
		_bx_frame(id,c,foe,live)
		return
	if id=="illusion+telekinesis" and c.ghosts.size()==3 and c.ghosts.all(func(q):return q.end>c.age and q.a.is_finite() and q.b.is_finite()):
		live.volley_seen = true
	if id=="illusion+lightning" and not live.has("first_feint"):
		for q: Dictionary in c.feints:
			if q.born<=c.age and q.end>c.age and q.a.is_finite() and q.b.is_finite():
				live.feint_seen = true
				live.first_feint = q.born
				break
	if id in BQ_FILM:
		_bq_observe(id,c,live)
	if id=="size+beasts" and live.has("hatch_mass"):
		for pet: Node3D in c.pets:
			if is_instance_valid(pet) and pet.pair==c and not pet.dead and pet.get_instance_id()==live.hatch and pet.amount>live.hatch_k and pet.mass_kg>live.hatch_mass and pet.hull.shape.size.x>live.hatch_width:
				live.growth = true
	if id in ["animation+necromancy","animation+beasts"] and live.take!="cross":
		_vw_piece(c,live)
	const Ring := preload("res://scripts/duel/pairs/nightshade_view.gd")
	if live.take=="cross":
		_bb_enter(id,c,live)
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if id=="necromancy+metal" and is_instance_valid(live.plate):
		var plate: RigidBody3D = live.plate
		if plate.freeze and plate.get_meta(&"ord_scavenged",0)==live.owner and not plate.is_in_group(&"ammo"):
			for rack: Dictionary in c.racks:
				for e: Dictionary in rack.items:
					if e.b==plate and e.ready and e.origin.distance_to(plate.global_position)>0.1:
						live.plate_m = e.origin.distance_to(plate.global_position)
	# A ram spends the chair immediately. PairForms continues drawing
	# its debris until the last chip falls. Follow only living fragments
	# of this ram, beside the same receiver whose strike is already paid.
	if id=="beasts+animation" and live.take!="ray" and live.response and not live.hits.is_empty() and foe.alive and is_instance_valid(c.vox) and c.vox.is_visible_in_tree() and n.get("rammed")==uid and n.get("charged")==uid:
		const Chair := preload("res://scripts/duel/pairs/woken_club.gd")
		var chips := 0
		var fragment := Vector3.INF
		var mark: Vector3 = live.hits[0].event.point
		for bit: Dictionary in c.bits:
			if bit.c not in [Chair.OAK,Chair.COPPER,Chair.JAM] or bit.t>=bit.life or bit.size<=0.0 or bit.at.distance_to(mark)>1.34:
				continue
			chips += 1
			fragment = bit.at
		if chips>=3 and fragment.is_finite():
			live.focus_ap = fragment
			live.proof["shards"] = maxi(chips,int(live.proof.get("shards",0)))
		return
	if live.hits.is_empty() or c.retired or not foe.alive:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	if n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	if id in JK_FILM:
		# Back away from the paid bolt. The newborn must close the gap
		# under its own power before it can spend the stored charge.
		if id=="lightning+beasts" and c.spec.form=="bolt" and n.get("primary")==uid and not _fur_backstep:
			_fur_backstep = true
			_step_in_until = clock+roundi(HZ*1.19)
		if _fur_backstep and not live.has("fur_jump") and c.age>=0.35:
			# Retreat with the ordinary input while the hatchling is winding up.
			m.inputs[1].jump()
			live.fur_jump = true
		_jk_response(id,c,foe,live,p)
		return
	if id in TU_FILM:
		_tu_response(id,c,foe,live,p)
		return
	if id in RS_FILM:
		_rs_response(id,c,foe,live,p)
		return
	if id in PQ_FILM:
		_pq_response(id,c,foe,live,p)
		return
	if id in NO_FILM:
		_no_response(id,c,foe,live,p)
		return
	if id in LM_FILM:
		_lm_response(id,c,foe,live,p)
		return
	if id in BI_FILM:
		_bi_response(id,c,foe,live,p)
		return
	if id in BH_FILM:
		_bh_response(id,c,foe,live,p)
		return
	if id in BG_FILM:
		_bg_response(id,c,foe,live,p)
		return
	if id in BF_FILM:
		_bf_response(id,c,foe,live,p)
		return
	if id in BE_FILM:
		_be_response(id,c,foe,live,p)
		return
	if id in BD_FILM:
		_bd_response(id,c,foe,live,p)
		return
	var focus := p.global_position
	var proof := {}
	var effect := ""
	match id:
		"shadow+nature":
			var q: Dictionary = c.bitten.get(uid,{})
			if n.get("prick")==uid and q.get("f")==foe and q.end>c.age and q.view.owner==live.owner and is_same(foe.get_meta(Ring.KEY,null),q.view) and q.view.radius<1.0:
				effect = "nightshade"
				focus = q.at
				proof = {"radius":q.view.radius,"delay_s":live.at.prick-live.at.shoot}
		"nature+shadow":
			var shade: Dictionary = c.shaded.get(uid,{})
			if shade.get("f")==foe and shade.end>c.age and n.get("bough")==uid and foe.get_meta(&"pair_blind",-1.0)==shade.stamp and c._hidden(foe.torso.global_position):
				effect = "bramble_hide"
				focus = foe.torso.global_position
				proof = {"crowns":c.crowns.size(),"shade_s":shade.end-c.age}
		"shadow+animation":
			for q: Dictionary in c.sheets:
				if q.f!=foe or q.phase!="sleeve" or q.stolen or n.get("sleeve")!=uid or n.get("woken")!="hanging" or not live.get("spent_hanging",false):
					continue
				if q.w==m.wizard(1) and q.w.hauled.get(q.side)==q.last and q.p==foe.arm[q.side].fore and q.end>c.age:
					effect = "cloth_wake"
					focus = q.p.global_position
					proof = {"hand":q.side,"held_s":q.end-c.age,"spent":true}
		"animation+shadow":
			for q: Dictionary in c.blooms:
				if q.p==p and c.consumed and n.get("risen")==uid and n.has("crumbled") and n.get("dust")==uid and c.home.blinded(foe):
					focus = p.to_global(q.lp)
					effect = "prop_shadow"
					proof = {"kg":n.weight,"spent":true,"rise_m":focus.y-q.at.y}
		"shadow+beasts":
			for pet: Node3D in c.pets:
				if pet.pair!=c or pet.bites!=1 or live.hits.size()!=2 or pet.mouth!=live.hits[1].limb or n.get("clamped")!=uid:
					continue
				if is_instance_valid(pet.tether) and not pet.tether.done and pet.get_meta(&"raised_by",-1)==c.source.get_instance_id():
					focus = pet.mouth.to_global(pet.bite_at)
					effect = "dusk_hound"
					proof = {"bite":String(pet.mouth.part_name),"clamped":true}
		"beasts+shadow":
			var veil: Dictionary = c.veils.get(uid,{})
			if c.born and n.get("dim")==uid and veil.get("f")==foe and veil.end>c.age and foe.get_meta(&"mist_owner",-1)==live.owner and c.home.blinded(foe) and not c.clouds.is_empty():
				effect = "smoke_foldling"
				focus = c.clouds.back().at
				proof = {"clouds":c.clouds.size(),"blind_s":veil.end-c.age}
		"lightning+necromancy","necromancy+lightning":
			var arm: VoxelPart = live.stock
			if not is_instance_valid(arm) or not arm.severed or n.get("galvanised")!=arm.get_instance_id() or not arm.has_meta(&"ossuary_spent"):
				return
			for body: Node in c.limbs:
				if body.part!=arm or body.done or body.owner_cast!=c or arm.get_meta(&"ord_charged_remnant",0)!=body.get_instance_id():
					continue
				if id=="lightning+necromancy":
					if n.get("dead_link")!=arm.get_instance_id() or not c.visited.has(arm.get_instance_id()) or h.event.charge_e<=0.0:
						continue
					effect = "grave_current"
				else:
					if not n.has("leap") or n.has("spark_tip"):
						continue
					effect = "galvanism"
				focus = arm.global_position
				proof = {"spent":true,"raised":c.raised_n,"speed_mps":arm.linear_velocity.length(),"charge":h.event.charge_e}
		"levitation+necromancy":
			for swimmer: Node3D in c.swimmers:
				if swimmer.pair!=c or swimmer.dead or swimmer.get_instance_id()!=n.get("swimmer") or live.stock.state!=SolidPieces.GONE or not is_zero_approx(swimmer.gravity_scale):
					continue
				if swimmer.get_meta(&"raised_by",-1)==c.source.get_instance_id() and swimmer.aiming==uid and n.get("dive")==uid and swimmer.ready_at>swimmer.age:
					focus = swimmer.global_position
					effect = "air_skeleton"
					proof = {"spent":true,"raised":c.born_n,"height_m":focus.y-swimmer.from_bone.y,"windup_s":swimmer.ready_at-swimmer.age}
		"necromancy+levitation","metal+necromancy":
			for guard: Node3D in c.guards:
				if guard.pair!=c or guard.dead or guard.quarry!=foe or guard.get_instance_id()!=n.get("risen") or live.stock.state!=SolidPieces.GONE or guard.get_meta(&"raised_by",-1)!=c.source.get_instance_id():
					continue
				if id=="necromancy+levitation":
					if guard.air and guard.grip_part==foe.torso and n.get("hoisted")==uid and n.has("aloft"):
						var rise: float = foe.torso.global_position.y-guard.lead.base.y
						if rise>0.26:
							focus = foe.torso.global_position
							effect = "hoist"
							proof = {"spent":true,"lift_m":rise,"guard_m":n.aloft}
				else:
					var pin: Dictionary = c.weights.get(uid,{})
					if pin.get("p")==p and pin.assigned and not pin.lost and pin.piece!=null and pin.piece.state==SolidPieces.LODGED and pin.piece.cast==live.wanted and pin.piece.part==p and is_same(guard.lead,pin) and n.get("compass")==uid:
						focus = pin.here
						effect = "iron_hunter"
						proof = {"spent":true,"weight_kg":pin.weight,"lodge":String(p.part_name),"assigned":true}
		"necromancy+metal":
			for q: Dictionary in c.grits:
				if q.f!=foe or not q.claimed or not q.link.holds() or q.end<=c.age or n.get("tug")!=q.link.part or n.get("magnetised")!=uid or not q.goal.is_finite():
					continue
				var rack: bool = live.take=="cross"
				if not rack and (not is_instance_valid(q.guard) or q.guard.pair!=c or q.guard.quarry!=foe or q.guard.get_instance_id()!=n.get("risen") or live.stock.state!=SolidPieces.GONE):
					continue
				if rack and (q.guard!=null or c.racks.is_empty()):
					continue
				focus = q.link.at()
				effect = "scavenger"
				proof = {"rack":rack,"spent":not rack,"pull_s":q.end-c.age,"part":String(q.link.part.part_name)}
	if effect.is_empty() or not focus.is_finite():
		return
	if not live.response:
		live.proof = proof
		live.effect_name = effect
		live.response = true
	live.focus_ap = focus


# Every camera uses original paid casts. Set up loose material before
# recognition. The two gaze orders keep the crossing lane clear of limbs.
func _bd_stock(id: String, foe: Fighter, live: Dictionary, base: Vector3) -> void:
	foe.set_armor_pieces([])
	var tag := id+" "+String(live.take)
	if id in ["necromancy+psychic","psychic+necromancy"]:
		if live.take=="cross":
			return
		var p: VoxelPart = foe.by_name.forearmL
		var keep := PackedInt32Array()
		for i: int in p.fx.size():
			if p.alive[i] and p.fy[i]<=3:
				keep.append(i)
		foe.sever(p,{"removed":[],"severed":[]},keep,true)
		p.freeze = false
		p.global_position = base+Vector3.BACK*1.27+UP*0.26
		p.linear_velocity = Vector3.ZERO
		p.angular_velocity = Vector3.ZERO
		live.stock = p
		check(p.severed and not p.has_meta(&"ossuary_spent"),"bd cold arm "+tag)
	elif id=="life+necromancy" or id=="blood+necromancy" or (id=="necromancy+life" and live.take!="cross"):
		var chip := m.court.solid.spawn({"cls":"bone","school":"necromancy","mat":"bone_chunk","heat":0.0,
			"size_m":0.18,"mass_kg":0.51,"pos":base+Vector3.BACK*(0.77 if id=="life+necromancy" else 1.19)+UP*0.11,"vel":Vector3.ZERO})
		chip.state = SolidPieces.REST
		chip.rest_t = -10.0
		live.stock = chip
		live.anchor_bd = chip.pos
		check(chip.cls=="bone" and chip.state==SolidPieces.REST,"bd cold bone "+tag)


func _bd_response(id: String, c: Node, foe: Fighter, live: Dictionary, limb: VoxelPart) -> void:
	const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	var at := limb.global_position
	var proof := {}
	var effect := ""
	match id:
		"necromancy+psychic","psychic+necromancy":
			var gaze := id=="psychic+necromancy"
			if gaze and (n.get("brow")!=limb or limb!=foe.head):
				return
			var turn := Mind.current(foe)
			if not is_instance_valid(turn) or turn.cast!=c or turn.f!=foe or not turn.invert or turn.left<=0.0 or n.get("confused")!=uid:
				return
			effect = "gaze_puppet" if gaze else "hand_puppet"
			proof = {"invert_s":turn.left,"part":String(limb.part_name)}
			if live.take!="cross":
				var p: VoxelPart = live.stock
				if not is_instance_valid(p) or not p.severed or n.get("puppet")!=p.get_instance_id() or n.get("driven")!=p.get_instance_id():
					return
				for q: Node in c.dolls:
					if q.owner_cast==c and q.active and q.target==foe and q.part==p and q.eye==gaze and q.origin.is_finite() and q.alive() and p.linear_velocity.length()>0.12:
						at = p.global_position
						proof.string_m = q.origin.distance_to(at)
						proof.speed_mps = p.linear_velocity.length()
				if not proof.has("string_m"):
					return
		"necromancy+life":
			if live.take=="cross":
				for q: Dictionary in c.knots:
					if n.get("rooted")==uid and q.body==foe and q.p.fighter==foe and not q.linked and is_instance_valid(q.g) and not q.g.done:
						effect = "overgrowth"
						at = q.p.global_position
						proof = {"shin":String(q.p.part_name),"rooted":true}
			elif is_instance_valid(c.walker) and c.walker.pair==c and not c.walker.dead and c.walker.growth>0.5 and c.walker.get_instance_id()==n.get("overgrown") and c.gathered and c.leaves and c.end_at>c.age and live.stock.state==SolidPieces.GONE:
				effect = "overgrowth"
				at = c.walker.global_position+UP*0.84
				proof = {"spent":true,"growth":c.walker.growth,"life_s":c.end_at-c.age}
		"life+necromancy":
			if n.get("pod_hit")!=uid or not n.has("buried") or live.stock.state!=SolidPieces.GONE or not c.is_buried(live.anchor_bd):
				return
			for bed: Dictionary in c.beds:
				if bed.at.distance_to(live.anchor_bd)<=bed.r and bed.end>c.age:
					effect = "burial"
					at = bed.at+UP*0.12
					proof = {"spent":true,"radius_m":bed.r,"denied_s":bed.end-c.age}
					break
		"necromancy+blood":
			for q: Dictionary in c.chips:
				if n.get("cut")!=uid or n.get("splinter")!=q.p or q.p.fighter!=foe or not is_instance_valid(q.piece):
					continue
				var splint: SolidPieces.Piece = q.piece
				if splint.state==SolidPieces.LODGED and splint.part==q.p and splint.cast==c.cast_id and splint.owner_id==live.owner and q.p.bleed+q.p.artery>0.0:
					effect = "bone_splinter"
					at = q.p.global_position
					proof = {"part":String(q.p.part_name),"bleed":q.p.bleed+q.p.artery,"lodged":true}
		"blood+necromancy":
			if n.get("cut")!=uid or live.stock.state!=SolidPieces.GONE:
				return
			for body: Node3D in c.guards:
				if body.pair!=c or body.quarry!=foe or body.dead or body.get_instance_id()!=n.get("risen") or body.growth<0.9 or body.hp<=0.0:
					continue
				var full := Tuning.f("necromancy.skeleton_J")*Tuning.f("combo.payload_share")
				if body.hp>=full:
					continue
				effect = "ghoul"
				at = body.global_position+UP*0.84
				proof = {"spent":true,"remaining_J":body.hp,"bled_J":full-body.hp}
	if effect!="" and at.is_finite():
		if not live.response:
			live.effect_name = effect
			live.response = true
			live.proof = proof
		live.focus_ap = at


func _be_stock(id: String, foe: Fighter, live: Dictionary, feet: Vector3) -> void:
	foe.set_armor_pieces([])
	var cross: bool = live.take=="cross"
	if id=="gravity+necromancy":
		live.drop_frames = 0
	if cross and id=="time+necromancy":
		# Approach from outside the 1.37 m field and enter before the
		# local clock runs out. The slower ground hazard lasts longer.
		live.mid = feet+Vector3.LEFT*1.92
	if cross and id in ["necromancy+gravity","gravity+necromancy"]:
		live.mid = feet+Vector3.LEFT*1.95
	# No spare guard for a direct shin pin, a projected spring, an hour
	# wall, or the well's fixed ribs. Keep the approach lane unoccupied.
	if id=="necromancy+arcane" or (cross and id in ["arcane+necromancy","time+necromancy","necromancy+gravity"]):
		return
	var base := feet+Vector3.LEFT*(1.23 if cross else 0.0)
	if id=="time+necromancy":
		# Within the real narrow Ray volume as well as the wider Bolt.
		base += Vector3.LEFT*0.71+Vector3.BACK*0.47
	else:
		base += Vector3.BACK*1.19
	var chip := m.court.solid.spawn({"cls":"bone","school":"necromancy","mat":"bone_chunk","heat":0.0,
		"size_m":0.18,"mass_kg":0.51,"pos":base+UP*0.11,"vel":Vector3.ZERO})
	chip.state = SolidPieces.REST
	chip.rest_t = -10.0
	live.stock = chip
	check(chip.cls=="bone" and chip.state==SolidPieces.REST,"be cold bone "+id+" "+String(live.take))


func _be_response(id: String, c: Node, foe: Fighter, live: Dictionary, limb: VoxelPart) -> void:
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	var at := limb.global_position
	var proof := {}
	var effect := ""
	var cross: bool = live.take=="cross"
	match id:
		"necromancy+arcane":
			if n.get("bone_receipt")!=uid or n.get("anchored")!=uid or not c.pinned.has(uid):
				return
			var pin: Dictionary = c.pinned[uid]
			if pin.f!=foe or not is_instance_valid(pin.g) or pin.g.done or pin.p.fighter!=foe or not pin.at.is_finite() or pin.p.missing or pin.p.severed:
				return
			at = pin.p.global_position
			effect = "gravepost"
			proof = {"anchored":true,"shin":String(pin.p.part_name),"height_m":at.distance_to(pin.at)}
		"arcane+necromancy":
			if n.get("bone_receipt")!=uid:
				return
			if cross:
				for spring: Dictionary in c.springs:
					if spring.f==foe and spring.p==limb and spring.end>c.age and not spring.club and n.get("splint")==limb and spring.side.is_normalized():
						effect = "ivory_frame"
						at = limb.to_global(spring.local)
						proof = {"part":String(limb.part_name),"spring_s":spring.end-c.age}
			elif live.stock.state==SolidPieces.GONE:
				for body: Node3D in c.guards:
					if body.pair!=c or body.quarry!=foe or body.dead or body.growth<0.55 or body.get_instance_id()!=n.get("risen") or body.get_instance_id()!=n.get("built"):
						continue
					if body.lead.health.size()!=4 or body.lead.sockets.size()!=4 or not body.lead.health.all(func(h):return h>0.0) or not body.lead.sockets.all(func(s):return is_instance_valid(s) and s.get_parent()==body):
						continue
					at = body.global_position+UP*0.91
					effect = "ivory_frame"
					proof = {"built":true,"spent":true,"joints":body.lead.sockets.size(),"growth":body.growth}
		"necromancy+time":
			if n.get("tagged")!=uid or n.get("tracking")!=uid or not n.has("following") or not c.followed.has(uid) or not c.watch.has(uid) or live.stock.state!=SolidPieces.GONE:
				return
			for body: Node3D in c.guards:
				if body.pair!=c or body.quarry!=foe or body.dead or body.get_instance_id()!=n.get("risen") or body.lead.id!=uid or not body.lead.lock or not body.lead.last.is_finite():
					continue
				var elapsed: float = c.echoes.clock-float(body.lead.at)
				if elapsed>=c.lag:
					at = body.global_position+UP*0.91
					effect = "tracker"
					proof = {"spent":true,"tracked":true,"delay_s":elapsed,"lag_s":c.lag}
		"time+necromancy":
			if not n.has("hour"):
				return
			if cross:
				var speed: float = c.slow.speed(foe)
				for bubble: Dictionary in c.bubbles:
					var nearest := Geometry3D.get_closest_point_to_segment(foe.torso.global_position,bubble.a,bubble.b)
					if speed>0.0 and speed<1.0 and bubble.until>c.age and nearest.distance_to(foe.torso.global_position)<=bubble.r:
						at = nearest
						effect = "rewind"
						proof = {"rate":speed,"bubble_s":bubble.until-c.age}
						break
			elif n.get("identified")==live.stock.get_instance_id() and n.get("rebuilt")==n.identified and live.stock.state==SolidPieces.GONE and int(n.get("samples",0))>=1:
				for body: Node3D in c.guards:
					if body.pair==c and not body.dead and body.growth>=0.55 and body.get_instance_id()==n.get("risen"):
						at = body.global_position+UP*0.91
						effect = "rewind"
						proof = {"spent":true,"samples":n.samples,"growth":body.growth}
		"necromancy+gravity","gravity+necromancy":
			var sky := id=="gravity+necromancy"
			if sky:
				if n.get("lifted_bone")!=live.stock.id or live.stock.state!=SolidPieces.GONE or n.get("knocks",0)<1 or not c.hits_by_body.has(uid):
					return
			elif not n.has("opened"):
				return
			if cross:
				for rail: StaticBody3D in c.rails:
					var q: Dictionary = c.rails[rail]
					if is_instance_valid(rail) and rail.is_inside_tree() and q.rail==rail and q.hp>0.0 and q.end>c.age and rail.collision_layer & VoxelPart.LAYER_WORLD:
						if proof.is_empty() or rail.global_position.distance_to(limb.global_position)<at.distance_to(limb.global_position):
							at = rail.global_position
							proof = {"fence_J":q.hp,"span_s":q.end-c.age}
			elif is_instance_valid(c.runner) and c.runner.pair==c and not c.runner.dead and c.runner.get_instance_id()==n.get("risen") and c.runner.growth>=0.55 and c.runner.hp>0.0 and live.stock.state==SolidPieces.GONE:
				at = c.runner.global_position+UP*0.94
				proof = {"growth":c.runner.growth,"remaining_J":c.runner.hp}
				if not sky:
					if c.heart.is_empty() or c.heart.end<=c.age or not n.has("walking") or not c.fields.has(c.heart):
						return
					at = c._centre(c.heart)
					proof.well_s = c.heart.end-c.age
			if not proof.is_empty():
				effect = "bone_hail" if sky else "walking_well"
				if sky or not cross:
					proof.spent = true
	if effect!="" and at.is_finite():
		if not live.response:
			live.effect_name = effect
			live.response = true
			live.proof = proof
		live.focus_ap = at


func _bf_stage(id: String, foe: Fighter, live: Dictionary, feet: Vector3) -> void:
	foe.set_armor_pieces([])
	if id=="necromancy+illusion":
		var base := feet+Vector3.BACK*1.42+Vector3.LEFT*(1.73 if live.take=="cross" else 0.0)
		var chip := m.court.solid.spawn({"cls":"bone","school":"necromancy","mat":"bone_chunk","heat":0.0,
			"size_m":0.18,"mass_kg":0.51,"pos":base+UP*0.11,"vel":Vector3.ZERO})
		chip.state = SolidPieces.REST
		chip.rest_t = -10.0
		live.stock = chip
		check(chip.cls=="bone" and chip.state==SolidPieces.REST,"bf cold bone "+id+" "+String(live.take))
	if id=="sound+necromancy":
		live.palette = {}
		for part: VoxelPart in foe.parts:
			if is_instance_valid(part) and not part.missing and not part.severed:
				live.palette[part] = part.colors.duplicate()


func _bf_response(id: String, c: Node, foe: Fighter, live: Dictionary, limb: VoxelPart) -> void:
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	var at := limb.global_position
	var proof := {}
	var effect := ""
	match id:
		"necromancy+alchemy","alchemy+necromancy":
			var whole := id=="alchemy+necromancy"
			for coat: Dictionary in c.chalk.coats:
				if coat.whole!=whole or coat.f!=foe or coat.p!=limb or not c.chalk._live(coat) or coat.until<=c.age or n.get("ossified")!=limb or n.get("whole" if whole else "patch")!=uid:
					continue
				if is_zero_approx(coat.delta) or limb.get_meta(&"ord_calcified",0)!=live.owner:
					continue
				at = limb.to_global(coat.lp)
				proof = {"part":String(limb.part_name),"mass_kg":absf(coat.delta),"wear_s":coat.until-c.age}
			if not whole:
				for rod: Dictionary in c.chalk.rods:
					if rod.f==foe and is_instance_valid(rod.w) and n.get("ivory_wand")==rod.w and rod.w.get_meta(&"calcified_rod",{}).get("owner",0)==live.owner and rod.until>c.age:
						at = rod.w.global_position
						proof = {"wand":true,"wear_s":rod.until-c.age}
				if not proof.is_empty():
					effect = "calcify"
			elif not proof.is_empty() and n.get("contact")==limb and n.get("ankle")==uid and n.has("bleached"):
				for clasp: Dictionary in c.clasps:
					if clasp.f==foe and clasp.p.fighter==foe and is_instance_valid(clasp.g) and not clasp.g.done and clasp.q.bone_floor and clasp.q.end>c.age and c.fields.has(clasp.q):
						effect = "boneyard"
						at = clasp.p.global_position
						proof.shin = String(clasp.p.part_name)
						proof.tile_s = clasp.q.end-c.age
		"necromancy+illusion":
			if n.get("dressed")!=c.source.get_instance_id() or c.spent!=1:
				return
			var grip_only: bool = live.take=="cross" and not n.has("bone_receipt")
			if grip_only:
				if n.get("raked")!=limb or n.get("grappled")!=uid:
					return
			elif n.get("bone_receipt")!=uid:
				return
			for body: Node3D in c.guards:
				if body.pair!=c or body.dead or body.hp<=0.0 or n.get("risen")!=body.get_instance_id() or not c._masked(body) or not c.mask.is_inside_tree():
					continue
				if c.mask.global_position.distance_to(c._center(body))>0.23 or body.collision_layer & VoxelPart.LAYER_WORLD==0:
					continue
				# A paid spear may itself fall cold at the point of contact.
				# Match the walker's actual origin to the bone it consumed.
				var bone: SolidPieces.Piece = live.stock
				if bone.state!=SolidPieces.GONE and live.take in ["wide","close"]:
					bone = live.get("projectile")
					if not is_instance_valid(bone) or bone.id!=n.get("launched") or bone.cast!=c.cast_id or bone.caster!=c.source or bone.get_meta(&"pageant_piece",0)!=live.owner:
						continue
				if bone.cls!="bone" or bone.state!=SolidPieces.GONE or not body.from_bone.is_equal_approx(bone.pos):
					continue
				if grip_only and (body.grip_part!=limb or not is_instance_valid(body.chain) or body.chain.done):
					continue
				effect = "borrowed_robe"
				at = c.mask.global_position
				proof = {"spent":true,"visible":true,"growth":body.growth,"remaining_J":body.hp,"origin":("floor" if bone==live.stock else "spear")}
		"illusion+necromancy":
			if n.get("bone_receipt")!=uid or n.get("fronts")!=4 or not n.has("false_launch") or int(n.get("phantoms",0))<1:
				return
			for ghost: Node3D in c.shades:
				if ghost.get_parent()==c and ghost.slot>=0 and ghost.end>c.age and ghost.growth>=0.61 and ghost.from_bone.is_finite():
					effect = "false_muster"
					at = ghost.global_position+UP*1.043
					proof = {"phantoms":n.phantoms,"growth":ghost.growth,"echo_s":ghost.end-c.age}
					break
		"necromancy+sound":
			if n.get("bone_receipt")!=uid or n.get("reeled")!=uid or not n.has("ring") or foe.stagger<=0.0:
				return
			for ring: Dictionary in c.rings:
				if ring.target==foe and ring.paid and ring.direct and ring.r>0.0 and ring.a.is_finite():
					effect = "clatter"
					at = ring.a
					proof = {"radius_m":ring.r,"reel_s":foe.stagger}
		"sound+necromancy":
			if n.get("rattled")!=uid or n.get("ached")!=limb or not c.tremors.has(uid) or not live.palette.has(limb):
				return
			var tremor: Dictionary = c.tremors[uid]
			if tremor.hit!=limb or tremor.f!=foe or not tremor.resolved or tremor.end<=c.age:
				return
			var changed := 0
			for i: int in limb.voxels_within(tremor.seat,float(c.cfg.bruise_m)):
				if limb.alive[i] and i<live.palette[limb].size() and limb.colors[i]!=live.palette[limb][i]:
					changed += 1
			if changed>0:
				effect = "rattle"
				at = limb.to_global(tremor.seat)
				proof = {"part":String(limb.part_name),"changed":changed,"tremor_s":tremor.end-c.age}
	if effect!="" and at.is_finite():
		if not live.response:
			live.effect_name = effect
			live.response = true
			live.proof = proof
		live.focus_ap = at


func _bg_stage(id: String, foe: Fighter, live: Dictionary, feet: Vector3) -> void:
	foe.set_armor_pieces([])
	var cross: bool = live.take=="cross"
	var tag := id+" "+String(live.take)
	if id=="light+necromancy":
		# Keep the extra camera on the casting player's own private layer.
		close.cull_mask = MagisterCam.view_mask(0)
	if id in ["necromancy+nature","nature+necromancy"] and not (cross and id=="necromancy+nature"):
		# CorpseGarden needs a remnant in this yard, not anonymous debris.
		var arm: VoxelPart = foe.by_name.forearmL
		var keep := PackedInt32Array()
		for i: int in arm.fx.size():
			if arm.alive[i] and arm.fy[i]<=3:
				keep.append(i)
		foe.sever(arm,{"removed":[],"severed":[]},keep,true)
		arm.freeze = false
		arm.global_position = feet+Vector3.LEFT*(2.34 if cross else 0.52)+Vector3.BACK*0.92+UP*0.26
		arm.linear_velocity = Vector3.ZERO
		arm.angular_velocity = Vector3.ZERO
		live.remnant = arm
		check(arm.severed and not arm.has_meta(&"ossuary_spent"),"bg cold arm "+tag)
	if id in ["necromancy+animation","animation+necromancy"]:
		var base := feet+Vector3.LEFT*(1.58 if cross else 0.32)
		var chip := m.court.solid.spawn({"cls":"bone","school":"necromancy","mat":"bone_chunk","heat":0.0,
			"size_m":0.18,"mass_kg":0.51,"pos":base+Vector3.BACK*0.96+UP*0.11,"vel":Vector3.ZERO})
		chip.state = SolidPieces.REST
		chip.rest_t = -10.0
		live.spare = chip
		check(chip.cls=="bone" and chip.state==SolidPieces.REST,"bg cold bone "+tag)
		if id=="necromancy+animation":
			var box := BoxShape3D.new()
			box.size = Vector3(0.57,0.62,0.40)
			var at := base+Vector3.FORWARD*1.27+Vector3.LEFT*0.37
			if live.take in ["ray","wide"]:
				# Place the low bench at the side of the approach. The real
				# guard can rise alongside its quarry and still take the club.
				at = feet+Vector3.LEFT*1.22+Vector3.BACK*(0.25 if live.take=="ray" else 0.43)
			var block := Breakable.make(m.court,"env_bench","wood",at,0.0,box,UP*0.31,[],{},false)
			block.has_chunk_model = false
			live.prop_id = block.get_instance_id()
			check(not block.broken and block.collision_layer!=0,"bg loose bench "+tag)


func _bg_response(id: String, c: Node, foe: Fighter, live: Dictionary, limb: VoxelPart) -> void:
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	var at := limb.global_position
	var proof := {}
	var effect := ""
	match id:
		"necromancy+nature":
			if n.get("seed")!=uid:
				return
			if live.take=="cross":
				for snare: Dictionary in c.snares:
					if snare.f==foe and snare.p.fighter==foe and is_instance_valid(snare.g) and not snare.g.done and n.get("rooted")==uid and n.get("caught")==uid:
						at = snare.p.global_position
						effect = "grave_pollen"
						proof = {"rooted":true,"shin":String(snare.p.part_name)}
			else:
				if n.get("blossom")!=live.remnant or not live.remnant.has_meta(&"ossuary_spent") or n.get("poisoned")!=uid or not c.poisoned.has(uid):
					return
				for bed: Dictionary in c.flowers:
					if bed.part==live.remnant and bed.fog in c.clouds and not bed.fog.clear and bed.end>c.age and c.poisoned[uid].count>0:
						at = bed.fog.at
						effect = "grave_pollen"
						proof = {"spent":true,"radius_m":bed.fog.r,"cloud_s":bed.end-c.age}
		"nature+necromancy":
			if n.get("root_contact")!=uid or n.get("fed")!=live.remnant or not live.remnant.has_meta(&"ossuary_spent") or not c.fed or c.torn:
				return
			for body: Node3D in c.guards:
				if body.pair==c and body.get_instance_id()==n.get("maw") and not body.dead and body.growth>=0.55 and body.hp>0.0 and body.from_bone.is_finite():
					at = body.global_position+UP*0.53
					effect = "grave_jaw"
					proof = {"spent":true,"growth":body.growth,"remaining_J":body.hp}
		"necromancy+light":
			if n.get("bone_receipt")!=uid or n.get("flash")!=uid or c.flashes.is_empty():
				return
			var flash: Dictionary = c.flashes.back()
			var paths := 0
			for beam: Dictionary in c.beams:
				if is_equal_approx(beam.born,flash.born) and beam.a.distance_to(flash.at)<0.1 and beam.a.distance_to(beam.b)>0.1:
					paths += 1
			if paths==2 and ((n.get("dazzled")==uid and c.home.blinded(foe)) or n.get("averted")==uid):
				effect = "stare"
				at = foe.head.global_position
				proof = {"rays":paths,"eye_m":flash.at.distance_to(at)}
		"light+necromancy":
			if not c.scans.has(uid) or n.get("outline")!=uid or n.get("pit")!=limb:
				return
			var scan: Dictionary = c.scans[uid]
			if scan.f!=foe or scan.survey or scan.end<=c.age or not is_instance_valid(scan.view) or scan.view.target!=foe or scan.view.owner_f!=c.source or scan.view.count<=0 or scan.view.stage.is_empty() or scan.view.layers!=MagisterCam.caster_layer(c.source.slot):
				return
			if DisplayServer.get_name()!="headless":
				var lens := get_viewport().get_camera_3d()
				if not is_instance_valid(lens) or (lens.cull_mask & scan.view.layers)==0 or not scan.view.is_visible_in_tree() or scan.view.multimesh==null or scan.view.multimesh.visible_instance_count!=scan.view.count:
					return
			effect = "xray"
			proof = {"part":String(limb.part_name),"cells":scan.view.count,"parts":scan.view.stage.size(),"scan_s":scan.end-c.age}
		"necromancy+animation":
			var tool: Node3D = c.weapon
			if not is_instance_valid(tool) or tool.pair!=c or tool.dead or not tool.lifted or tool.loose or live.spare.state!=SolidPieces.GONE or tool.origin_id!=live.prop_id or n.get("woke")!=live.prop_id or n.get("armed")!=live.prop_id or not is_equal_approx(tool.kg,float(n.get("original_mass",0.0))):
				return
			var guard: Node3D = tool.keeper
			if is_instance_valid(guard) and guard in c.guards and not guard.dead and guard.pair==c and n.get("risen")==guard.get_instance_id() and guard.get_meta(&"armed_club",0)==tool.get_instance_id() and n.get("bone_receipt")==uid:
				at = tool.global_position
				effect = "wielded"
				proof = {"spent":true,"bound":true,"mass_kg":tool.kg,"remaining_J":guard.hp}
		"animation+necromancy":
			if not live.stock or c.prop.is_empty() or not n.has("lifted") or n.get("receipt")!=uid or c.seized or c.births!=1 or live.spare.state!=SolidPieces.GONE:
				return
			if live.take=="cross":
				if not n.has("barricade") or not is_instance_valid(c.gate) or c.gate.broken:
					return
			elif not is_instance_valid(live.get("projectile")) or live.projectile.cast!=c.cast_id or n.get("charges")!=1:
				return
			for guard: Node3D in c.guards:
				if guard.pair==c and guard.get_instance_id()==n.get("risen") and not guard.dead and guard.growth>=0.55 and guard.hp>0.0:
					at = guard.global_position+UP*0.88
					effect = "usurp"
					proof = {"spent":true,"mass_kg":c.prop.kg,"growth":guard.growth,"remaining_J":guard.hp}
	if effect!="" and at.is_finite():
		if not live.response:
			live.effect_name = effect
			live.response = true
			live.proof = proof
		live.focus_ap = at


# The room seed selects a repeatable example through the actual lottery.
# Both directions pay the quoted order. The player still draws Chaos.
func _bh_seed(id: String) -> int:
	const Lots := preload("res://scripts/duel/pairs/grave_lots.gd")
	var first := id=="chaos+necromancy"
	var probe := Pairs.new()
	var serial: int = probe.serial+1
	probe.free()
	var cfg: Dictionary = Tuning.value("lab.grave_draw" if first else "lab.lottery_bones")
	var choices := []
	for form: String in ["bolt","beam","wall"]:
		for prop: bool in [true,false]:
			var pool := Lots.pool(cfg,Pairs.table(),form,first,first,prop)
			if "alchemy" not in pool:
				return -1
			if not choices.has(pool):
				choices.append(pool)
	for seed_id in range(1,16385):
		var ok := true
		for pool: Array in choices:
			if Lots.draw(pool,serial,seed_id,first,0,float(cfg.tell)).id!="alchemy":
				ok = false
				break
		if ok:
			return seed_id
	return -1


func _bh_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	var cross: bool = live.take=="cross"
	# Give the eel room to patrol and the frogs room for their single bound.
	if cross and id in ["water+beasts","beasts+water"]:
		live.mid = feet+Vector3.LEFT*(3.43 if id=="water+beasts" else 3.02)
	if id=="chaos+necromancy":
		var chip := m.court.solid.spawn({"cls":"bone","school":"necromancy","mat":"bone_chunk","heat":0.0,"size_m":0.18,
			"mass_kg":0.51,"pos":feet+Vector3.LEFT*(1.95 if cross else 0.41)+Vector3.BACK*0.98+UP*0.11,"vel":Vector3.ZERO})
		chip.state = SolidPieces.REST
		chip.rest_t = -10.0
		live.deck_chip = chip
		check(chip.cls=="bone" and chip.state==SolidPieces.REST,"bh cold bone "+id+" "+String(live.take))
	elif id=="necromancy+beasts":
		var arm: VoxelPart = foe.by_name.forearmL
		var keep := PackedInt32Array()
		for i: int in arm.fx.size():
			if arm.alive[i] and arm.fy[i]<=3:
				keep.append(i)
		foe.sever(arm,{"removed":[],"severed":[]},keep,true)
		arm.freeze = false
		arm.global_position = feet+Vector3.LEFT*(2.41 if cross else 0.48)+Vector3.BACK*1.17+UP*0.26
		arm.linear_velocity = Vector3.ZERO
		arm.angular_velocity = Vector3.ZERO
		live.remnant = arm
		check(arm.severed and not arm.has_meta(&"ossuary_spent"),"bh cold arm "+id+" "+String(live.take))


func _bh_roll(id: String,c: Node,live: Dictionary) -> void:
	const Lots := preload("res://scripts/duel/pairs/grave_lots.gd")
	var inner := _au_body(c)
	if not is_instance_valid(inner) or c.plays.size()!=1 or c.ticket.tickets.size()!=1 or c.plays[0]!=inner:
		return
	var key := "alchemy+necromancy" if id=="chaos+necromancy" else "necromancy+alchemy"
	var paid: Dictionary = c.spec.get_meta(Lots.TICKET,{})
	if paid.is_empty() or paid!=c.ticket or paid.serial!=c.cast_id or c.settled!=key or paid.tickets[0].order!=key or c.roll_ids!=[key]:
		return
	if inner.spec.subject+"+"+inner.spec.payload!=key or inner.spec.form!=c.spec.form or inner.trial_id!=c.trial_id or inner.budget!=c.budget:
		return
	if id=="chaos+necromancy" and (not paid.rich or paid.stock<=0):
		return
	if paid.price!=Lots.tariff(key) or c.spec.mana_cost<=0.0:
		return
	live.roll_owner = inner.get_instance_id()
	live.rolled = key
	live.roll_paid = {"roll":key,"tickets":1,"pool":paid.count,"stock":paid.stock,"mana":c.spec.mana_cost,"price":paid.price.total}
	if live.take=="ray":
		live.launched = c.spec.form=="beam" and inner.thrown.is_empty() and _ap_jet(c,live)
		inner.tree_exiting.connect(func() -> void:
			if live.hold.released and inner.held<0.0 and inner.jet.is_empty():
				live.hold.stopped = true)
	else:
		var owner: int = live.owner
		live.owner = live.roll_owner
		_bb_launch(key,inner,live)
		live.owner = owner


func _bh_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	var n: Dictionary = live.notes
	var schools := []
	var kinds := []
	if id in BH_DRAW:
		if not live.has("rolled") or n.get("rolled")!=live.rolled or n.get("orders")!=[live.rolled] or n.get("paid_orders")!=1:
			return -1
		schools.append(live.rolled.get_slice("+",0))
		kinds.append("blunt")
	elif id=="necromancy+beasts":
		if n.get("bone_receipt")==foe.get_instance_id():
			schools.append("necromancy")
			kinds.append("blunt")
		if not is_instance_valid(n.get("peck")) or n.peck.fighter!=foe or live.hits.size()<=schools.size():
			return -1
		while schools.size()<live.hits.size():
			schools.append("beasts")
			kinds.append("cut")
	elif id=="water+beasts":
		var cuts := int(n.get("cuts",0))
		if cuts<=0 or cuts>int(Tuning.value("lab.eel").cuts_n):
			return -1
		for i in cuts:
			schools.append("water")
			kinds.append("cut")
	else:
		schools.append("beasts")
		kinds.append("cut" if id=="beasts+necromancy" else "blunt")
	if schools.size()!=live.hits.size():
		return -1
	for i in schools.size():
		var h: HitEvent = live.hits[i].event
		if h.school!=schools[i] or h.kind!=kinds[i]:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
	return schools.size()


func _bh_response(id: String,c: Node,foe: Fighter,live: Dictionary,limb: VoxelPart) -> void:
	var n: Dictionary = live.notes
	if id in BH_DRAW:
		var owner: int = live.owner
		live.owner = live.roll_owner
		_bf_response(live.rolled,c,foe,live,limb)
		live.owner = owner
		if live.response:
			live.proof.merge(live.roll_paid)
		return
	var at := limb.global_position
	var proof := {}
	var effect := ""
	var h: HitEvent = live.hits[0].event
	match id:
		"necromancy+beasts":
			if n.get("nest")!=live.remnant or live.remnant.has_meta(&"ossuary_spent") or not is_instance_valid(n.get("peck")) or n.peck.fighter!=foe:
				return
			for bird: Node3D in c.birds:
				if not is_instance_valid(bird) or bird.pair!=c or bird.retired or not bird.bound or bird.nest!=live.remnant or bird.dives<=0 or bird.health<=0.0:
					continue
				if live.remnant.get_meta(&"ord_carrion_nest",null)!=bird or n.get("bird")!=bird.get_instance_id():
					continue
				effect = "carrion"
				at = bird.global_position
				proof = {"bound":true,"dives":bird.dives,"hp":bird.health,"part":String(n.peck.part_name)}
		"beasts+necromancy":
			for q: Dictionary in c.marks:
				if c._valid(q) and q.p==limb and q.f==foe and q.paid and q.h==h and n.get("marked")==limb and n.get("bite")==limb:
					effect = "deathmark"
					at = limb.to_global(q.local)
					proof = {"part":String(limb.part_name),"mark_s":q.end-c.age,"axis":q.axis.length()}
		"water+beasts":
			if n.get("drag")!=limb or h.wet<=0.0 or not n.has("toward") or c.dart.is_empty() or c.dart.until<=c.age:
				return
			for eel: Node3D in c.pets:
				if is_instance_valid(eel) and eel.pair==c and eel.strikes>0 and not eel.dead and c.home.soaked(n.toward):
					effect = "eel"
					at = eel.global_position+UP*0.24
					proof = {"part":String(limb.part_name),"strikes":eel.strikes,"wet":h.wet,"dart_m":c.dart.a.distance_to(c.dart.b)}
		"beasts+water":
			if n.get("bite")!=limb or not c.spent.has(foe.get_instance_id()) or not n.has("popped") or not n.has("shove") or h.wet<=0.0:
				return
			for bloom: Dictionary in c.blooms:
				if not bloom.cold and bloom.until>c.age and c.home.soaked(bloom.at) and bloom.at.distance_to(h.point)<2.6:
					effect = "leapfrog"
					at = bloom.at
					proof = {"part":String(limb.part_name),"radius_m":bloom.r,"wet":h.wet,"speed":n.shove}
	if effect!="" and at.is_finite():
		if not live.response:
			live.effect_name = effect
			live.response = true
			live.proof = proof
		live.focus_ap = at


func _bi_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	if live.take=="cross" and id in ["size+beasts","beasts+size"]:
		# Start outside the Wyrm's guarded radius. The Thief pursues immediately,
		# so give its rush enough ground for the rival to advance after the tell.
		live.mid = feet+Vector3.LEFT*(5.58 if id=="size+beasts" else 7.94)
	if id=="space+necromancy":
		var pt := m.wizard(0).f.torso.global_position.slide(UP)+Vector3.BACK*1.68+Vector3.RIGHT*0.74
		var chip := m.court.solid.spawn({"cls":"bone","school":"necromancy","mat":"bone_chunk","heat":0.0,
			"size_m":0.18,"mass_kg":0.51,"pos":pt+UP*0.11,"vel":Vector3.ZERO})
		chip.state = SolidPieces.REST
		chip.rest_t = -10.0
		live.spare = chip
		live.origin_bi = chip.pos
		check(chip.cls=="bone" and chip.pos.distance_to(feet)>2.0 and chip.state==SolidPieces.REST,"bi remote bone "+id+" "+String(live.take))
	if id=="telekinesis+space":
		var w := m.wizard(1).held_wand()
		live.rival_wand = w
		if is_instance_valid(w):
			live.before_wand = w.global_position
		check(is_instance_valid(w) and w.holder==foe and not w.freeze,"bi held rival wand "+id+" "+String(live.take))


func _bi_start(id: String,c: Node,live: Dictionary,cross: bool) -> bool:
	match id:
		"space+necromancy":
			if c.marks.is_empty() or c.guards.size()!=1:
				return false
			var g: Node3D = c.guards[0]
			return g.pair==c and not g.dead and g.lead.waiting and g.lead.stock.stock==live.spare and c.marks.any(func(q):return q.guard==g and q.due>c.age and q.exit.is_finite() and q.at.is_finite())
		"telekinesis+space":
			if cross:
				return c.posts.size()>=3 and c.posts.all(func(p):return p.is_finite())
			var f := m.wizard(1).f
			return c.pulls.has(f.get_instance_id()) and c.pulls[f.get_instance_id()].w==live.rival_wand and not c.trails.is_empty()
		"size+beasts","beasts+size":
			if c.pets.size()!=1 or c.reverse:
				return false
			var pet: Node3D = c.pets[0]
			if pet.pair!=c or pet.dead or pet.hp<=0.0 or not is_instance_valid(pet.hull) or pet.mass_kg<=0.0:
				return false
			live.hatch = pet.get_instance_id()
			live.hatch_k = pet.amount
			live.hatch_mass = pet.mass_kg
			live.hatch_width = pet.hull.shape.size.x
			return not cross or (c.center.is_finite() and pet.ready_at>c.age)
		"air+beasts":
			if cross:
				return c.posts.size()==2 and c.wall_due>c.age and c.posts.all(func(p):return p.at.is_finite())
			return c.wind.gusts.size()==1 and c.wind.gusts[0].from.is_equal_approx(c.ev.tip) and c.wind.gusts[0].far>0.0
		"beasts+air":
			return c.birds.size()==(2 if cross else 1) and c.birds.all(func(p):return p.pair==c and not p.dead and p.health>0.0 and (not cross or p.ready_at>c.age))
	return false


func _bi_front(id: String,c: Node) -> Vector3:
	match id:
		"space+necromancy":
			for q: Dictionary in c.marks:
				if is_instance_valid(q.guard) and q.guard.pair==c and q.guard.lead.waiting and q.due>c.age:
					return q.exit
		"telekinesis+space":
			for q: Dictionary in c.pulls.values():
				if is_instance_valid(q.w) and is_instance_valid(q.p) and q.p.fighter==m.wizard(1).f:
					return q.p.global_position
		"size+beasts","beasts+size":
			for animal: Node3D in c.pets:
				if is_instance_valid(animal) and animal.pair==c and not animal.dead and animal.path>0.15:
					return animal.global_position+animal.hull.position
		"air+beasts":
			for g: Dictionary in c.wind.gusts:
				if c.wind.head(g)>0.15 and not g.repelled:
					return g.from+g.dir*c.wind.head(g)
		"beasts+air":
			for bird: Node3D in c.birds:
				if is_instance_valid(bird) and bird.pair==c and not bird.dead and bird.global_position.distance_to(bird.origin)>0.13:
					return bird.global_position
	return Vector3.INF


func _bi_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	if id=="space+necromancy":
		if not n.has("stepped") or not (n.has("arrival") or n.has("claw")):
			return -1
	elif id=="air+beasts":
		if n.get("front")!=uid or live.hits.size()!=1+int(n.get("pecks",0)):
			return -1
	elif id in ["beasts+air","telekinesis+space"]:
		if live.hits.size()!=1:
			return -1
	elif not is_instance_valid(n.get("bite")) or n.bite.fighter!=foe or n.get("receipt")!=uid:
		return -1
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var school := id.get_slice("+",0)
		var kind := "blunt"
		match id:
			"space+necromancy":
				if i>0 or not n.has("arrival"):
					if not n.has("claw"):
						return -1
					school = "necromancy"
			"size+beasts":
				if not ((h.kind=="blunt" and n.has("squeeze")) or (h.kind=="cut" and n.has("cut"))):
					return -1
				kind = h.kind
			"beasts+size","beasts+air":
				kind = "cut"
			"air+beasts":
				kind = "blunt" if i==0 else "cut"
		if h.school!=school or h.kind!=kind:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
	return live.hits.size()


func _bi_response(id: String,c: Node,foe: Fighter,live: Dictionary,limb: VoxelPart) -> void:
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	var at := limb.global_position
	var proof := {}
	var effect := ""
	var h: HitEvent = live.hits[0].event
	match id:
		"space+necromancy":
			if live.spare.state!=SolidPieces.GONE or not n.has("entry") or not live.origin_bi.is_equal_approx(n.entry):
				return
			for guard: Node3D in c.guards:
				if not is_instance_valid(guard) or guard.pair!=c or guard.dead or guard.hp<=0.0 or guard.lead.waiting or guard.get_instance_id()!=n.get("stepped"):
					continue
				var gap: float = guard.from_bone.distance_to(n.entry)
				if gap>1.0 and guard.growth>=0.46:
					at = guard.global_position+UP*0.98
					effect = "remote_raise"
					proof = {"spent":true,"transfer_m":gap,"growth":guard.growth,"remaining_J":guard.hp}
		"telekinesis+space":
			var w: Weapon = live.rival_wand
			if not is_instance_valid(w) or n.get("ring")!=w or n.get("deposited")!=w or n.get("plucked")!=uid or is_instance_valid(w.holder) or not c.moved.has(w.get_instance_id()):
				return
			for trail: Dictionary in c.trails:
				if trail.b==n.deposit and trail.a.distance_to(trail.b)>0.51 and w.global_position.distance_to(trail.b)<0.57 and c.age<float(trail.born)+float(c.cfg.flash_s):
					effect = "pickpocket"
					at = trail.a
					proof = {"wand":true,"part":String(limb.part_name),"transfer_m":trail.a.distance_to(trail.b),"reach_m":live.before_wand.distance_to(w.global_position)}
		"size+beasts","beasts+size":
			if n.get("receipt")!=uid or n.get("bite")!=limb or c.reverse:
				return
			for pet: Node3D in c.pets:
				if not is_instance_valid(pet) or pet.pair!=c or pet.dead or pet.hp<=0.0 or pet.strikes<1 or n.get("appeared")!=pet.get_instance_id():
					continue
				at = pet.global_position+pet.hull.position
				if id=="size+beasts":
					if pet.amount<=c.initial(pet) or pet.path<=0.0 or pet.mass_kg<=0.0 or pet.track.size()<2 or not n.has("length"):
						continue
					effect = "wyrm"
					proof = {"scale":pet.amount,"mass_kg":pet.mass_kg,"length_m":n.length,"path_m":pet.path,"width_m":pet.hull.shape.size.x}
				elif c.leases.has(uid) and c.gains.has(uid) and c.gains[uid].has(pet.get_instance_id()):
					var lease: Dictionary = c.leases[uid]
					if lease.f==foe and lease.p==limb and lease.end>c.age and lease.k<1.0 and pet.amount>c.initial(pet):
						effect = "size_thief"
						proof = {"part":String(limb.part_name),"victim_k":lease.k,"gain":c.gains[uid][pet.get_instance_id()],"lease_s":lease.end-c.age}
		"air+beasts":
			if n.get("front")!=uid or not c.front_paid.has(uid) or not n.has("lane"):
				return
			for gull: Node3D in c.birds:
				if is_instance_valid(gull) and not gull.dead and gull.pair==c and gull.route in c.lanes and gull.route.stop>c.age and gull.health>0.0:
					at = gull.global_position
					effect = "gull"
					proof = {"lane_m":gull.route.start.distance_to(gull.route.end),"hp":gull.health,"lane_s":gull.route.stop-c.age}
		"beasts+air":
			if not c.hits.has(uid) or n.get("beak")!=limb or not n.has("committed") or not n.has("downwind") or n.downwind.y>=0.0:
				return
			for cloud: Dictionary in c.clouds:
				if cloud.until>c.age and cloud.at.distance_to(h.point)<0.49 and cloud.at==n.gust:
					at = cloud.at
					effect = "stoop"
					proof = {"part":String(limb.part_name),"down_mps":-n.downwind.y,"gust_m":cloud.r,"dives":n.dives}
	if effect!="" and at.is_finite():
		if not live.response:
			live.effect_name = effect
			live.response = true
			live.proof = proof
		live.focus_ap = at


func _jk_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	if id in BK_FILM:
		_bk_stage(id,foe,live,feet)
		return
	foe.set_armor_pieces([])
	if live.take=="cross":
		if id=="earth+beasts":
			live.mid = feet+Vector3.LEFT*1.79
		if id=="beasts+earth":
			# Two steps reach 1.08 m beyond the mark before these become cover.
			live.mid = feet+Vector3.LEFT*2.79
		if id=="beasts+ice":
			# Cross the skater's return lane before the blades brake.
			live.mid = feet+Vector3.LEFT*1.36
	if id=="beasts+telekinesis":
		var w := m.wizard(1).held_wand()
		live.rival_wand = w
		check(is_instance_valid(w) and w.holder==foe and not w.freeze,"bj held rival wand "+id+" "+String(live.take))


func _jk_start(id: String,c: Node,live: Dictionary,cross: bool) -> bool:
	if id in BK_FILM:
		return _bk_start(id,c,live,cross)
	if not cross and id in ["earth+beasts","ice+beasts"]:
		return _vw_piece(c,live) and live.projectile.school==id.get_slice("+",0)
	if not c.thrown.is_empty():
		return false
	match id:
		"earth+beasts": return c.line.size()>=3 and c.cross_at>c.age and c.line.all(func(q):return q.at.is_finite() and q.r>0.0)
		"ice+beasts": return c.nests.size()>=3 and c.nests.all(func(q):return q.wall and not q.open and q.due>c.age and q.at.is_finite())
		"telekinesis+beasts":
			if live.take=="wide" and not cross:
				# The wide lens may open after the brief tell. Require the
				# original bird, exact paid tip and axis, and live outbound flight.
				if c.birds.size()!=1 or not c.struck.is_empty():
					return false
				var hawk: Node3D = c.birds[0]
				var origin: Vector3 = c.ev.tip+c.ev.aim_dir*0.22
				var end: Vector3 = origin+c.ev.aim_dir.normalized()*float(c.cfg.range_m)
				return hawk.pair==c and not hawk.dead and hawk.mode=="dart" and hawk.until>c.age and hawk.ready_at>0.0 and hawk.axis.is_equal_approx(c.ev.aim_dir.normalized()) and hawk.destination.distance_to(end)<0.005 and Geometry3D.get_closest_point_to_segment(hawk.global_position,origin,end).distance_to(hawk.global_position)<0.005
			return c.birds.size()==(2 if cross else 1) and c.birds.all(func(p):return p.pair==c and not p.dead and p.mode==("perch" if cross else "dart") and p.ready_at>c.age)
		"beasts+ice":
			if cross and (c.stops.size()!=2 or c.stops[0].distance_to(c.stops[1])<1.0):
				return false
	return c.pets.size()==(2 if cross and id=="beasts+earth" else 1) and c.pets.all(func(p):return p.pair==c and p.hp>0.0 and not p.dead and (not cross or p.ready_at>c.age))


func _jk_ready(id: String,c: Node,live: Dictionary) -> bool:
	if id in BK_FILM:
		return _bk_ready(id,c,live)
	match id:
		"earth+beasts": return c.line.size()>=3 and c.age<c.cross_at and not c.born
		"ice+beasts": return c.cover.active() and c.nests.any(func(q):return q.built and q.due<=c.age and not q.open and q.until>c.age)
		"telekinesis+beasts": return c.birds.any(func(p):return p.pair==c and not p.dead and p.mode=="perch" and p.ready_at<=c.age)
		"beasts+ice": return c.stops.size()==2 and c.pets.any(func(p):return p.pair==c and not p.dead and p.steps>0 and p.strikes==0)
		"beasts+earth": return c.pets.any(func(p):return p.pair==c and not p.dead and p.steps>0 and p.strikes==0)
		"beasts+telekinesis": return c.tug.is_empty() and c.pets.any(func(p):return p.pair==c and not p.dead and p.ready_at<=c.age and p.strikes==0)
	return false


func _jk_front(id: String,c: Node) -> Vector3:
	if id in BK_FILM:
		return _bk_front(id,c)
	if id=="telekinesis+beasts":
		for hawk: Node3D in c.birds:
			if is_instance_valid(hawk) and hawk.pair==c and not hawk.dead and hawk.mode=="dart" and hawk.global_position.distance_to(c.ev.tip)>0.38:
				return hawk.global_position
	elif id in ["beasts+earth","beasts+ice","beasts+telekinesis"]:
		for pet: Node3D in c.pets:
			if is_instance_valid(pet) and pet.pair==c and not pet.dead and pet.global_position.distance_to(pet.origin)>0.16:
				return pet.global_position+UP*0.29
	return Vector3.INF


func _jk_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	if id in BK_FILM:
		return _bk_contacts(id,foe,live,contacts)
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	if n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return -1
	var limb: VoxelPart = live.hits[0].limb
	var school := id.get_slice("+",0)
	var kind := "cut"
	match id:
		"earth+beasts":
			kind = "blunt"
			if n.get("hammer")!=limb or not n.has("tunnel"):
				return -1
		"beasts+earth":
			kind = "blunt"
			if n.get("bite")!=limb or not n.has("ram") or not n.has("placed"):
				return -1
		"ice+beasts":
			if live.take!="cross":
				kind = "stab"
				if n.get("hit")!=limb or n.get("egg")!=limb:
					return -1
			elif n.get("bite")!=limb or not n.has("hatched"):
				return -1
		"beasts+ice":
			kind = "stab"
			if n.get("bite")!=limb or not n.has("swept") or not n.has("axis"):
				return -1
		"telekinesis+beasts":
			school = "beasts"
			if n.get("bite")!=limb or n.get("mounted")!=uid:
				return -1
		"beasts+telekinesis":
			if n.get("receipt")!=uid or n.get("bite")!=limb or n.get("tug")!=live.rival_wand:
				return -1
	if id in ["beasts+telekinesis","beasts+ice"] and live.hits.size()!=1:
		return -1
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		if i>0:
			if id=="earth+beasts" and n.has("cuts"):
				kind = "cut"
			elif id=="ice+beasts" and n.has("bite"):
				kind = "cut"
			elif id=="telekinesis+beasts" and not n.has("pecks"):
				return -1
		if h.school!=school or h.kind!=kind:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
	return live.hits.size()


func _jk_response(id: String,c: Node,foe: Fighter,live: Dictionary,limb: VoxelPart) -> void:
	if id in BK_FILM:
		_bk_response(id,c,foe,live,limb)
		return
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	var at := limb.global_position
	var effect := ""
	var proof := {}
	match id:
		"earth+beasts":
			if n.get("hammer")!=limb or not c.born or not n.has("tunnel"):
				return
			for mole: Node3D in c.pets:
				if is_instance_valid(mole) and mole.pair==c and not mole.dead and mole.hp>0.0 and mole.mode in ["burrow","tell","surface"] and mole.get_instance_id()==n.get("summon") and c.centre.is_equal_approx(n.tunnel):
					at = mole.global_position+UP*0.11
					effect = "mole"
					proof = {"part":String(limb.part_name),"hp":mole.hp,"mass_kg":live.hits[0].event.mass_kg,"ridge":mole.mode}
		"beasts+earth":
			if n.get("bite")!=limb or not n.has("ram") or not c.cover.active():
				return
			for q: Dictionary in c.cover.blocks:
				if is_instance_valid(q.b) and not q.b.broken and q.b.pid==q.pid and q.at==n.get("placed") and q.until>c.age:
					at = q.at+UP*q.size.y*0.5
					effect = "stone_box"
					proof = {"part":String(limb.part_name),"height_m":q.size.y,"ram":n.ram,"blocks":c.cover.blocks.size()}
		"ice+beasts":
			if live.take=="cross":
				for chick: Node3D in c.pets:
					if is_instance_valid(chick) and chick.pair==c and not chick.dead and chick.mode=="spent" and chick.get_instance_id()==n.get("hatched") and n.get("bite")==limb:
						at = chick.global_position+UP*0.27
						effect = "ice_egg"
						proof = {"part":String(limb.part_name),"hp":chick.hp,"hatch":true}
			else:
				for q: Dictionary in c.eggs:
					if q.f==foe and q.p==limb and c._fixed(q) and q.due>c.age and n.get("egg")==limb:
						at = c._point(q)
						effect = "ice_egg"
						proof = {"part":String(limb.part_name),"incubation_s":q.due-q.born,"lodged":true}
		"beasts+ice":
			if n.get("bite")==limb and n.has("swept") and c.ice!=null and not c.ice.cells.is_empty() and c.spent.has(uid):
				at = n.swept
				effect = "skater"
				proof = {"part":String(limb.part_name),"cells":c.ice.cells.size(),"passes":n.starts}
		"telekinesis+beasts":
			for bird: Node3D in c.birds:
				if is_instance_valid(bird) and bird.pair==c and not bird.dead and bird.mode=="ride" and bird.route.f==foe and bird.route.p.fighter==foe and foe.get_meta(&"ord_falcon_rider",0)==bird.get_instance_id():
					at = bird.global_position
					effect = "falcon"
					proof = {"part":String(limb.part_name),"mounted":true,"remain_s":bird.until-c.age}
		"beasts+telekinesis":
			var q: Dictionary = c.tug
			if not q.is_empty() and q.f==foe and q.p==limb and q.w==live.rival_wand and q.w.holder==foe and q.pet.pair==c and not q.pet.dead and q.end>c.age and n.get("receipt")==uid:
				at = q.pet.global_position+q.pet.hull.position
				effect = "retriever"
				proof = {"part":String(limb.part_name),"wand":true,"tug_s":q.end-c.age}
	if effect!="" and at.is_finite():
		if not live.response:
			live.effect_name = effect
			live.response = true
			live.proof = proof
		live.focus_ap = at


func _bk_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	if id=="metal+beasts":
		foe.set_armor_pieces(["lorica","manica","greaves"])
		var chest := int(foe.armor_cells(["torso"]).on)
		var legs := int(foe.armor_cells(["shinL","shinR"]).on)
		check(chest>0 and legs>0,"bk worn iron "+id+" "+String(live.take))
	else:
		foe.set_armor_pieces([])
	if live.take=="ray" and id=="blades+beasts":
		# Sight the exposed face below the hat.
		live.aim_arm = foe.head
	if live.take=="cross" and id=="beasts+lightning":
		# The spark animal can sprint from its first iron stud.
		live.mid = feet+Vector3.LEFT*5.03
	if id=="beasts+metal":
		live.clamp_wand = m.wizard(1).held_wand()
		check(is_instance_valid(live.clamp_wand) and live.clamp_wand.holder==foe,"bk rival grip "+id+" "+String(live.take))


func _bk_start(id: String,c: Node,live: Dictionary,cross: bool) -> bool:
	if not cross:
		if id in ["blades+beasts","metal+beasts"]:
			return _vw_piece(c,live) and live.projectile.school==id.get_slice("+",0)
		if id=="lightning+beasts":
			return c.thrown.is_empty() and (c.discharge or _bk_front(id,c).is_finite())
		if not c.thrown.is_empty():
			return false
	else:
		if id=="blades+beasts":
			return c.posts.size()>=3 and c.posts.all(func(p):return p.is_finite()) and c.brood.is_empty()
		if id in ["lightning+beasts","metal+beasts"]:
			return c.marks.size()>=3 and c.marks.all(func(q):return q.due>c.age and q.at.is_finite() and q.r>0.0)
		if id=="beasts+lightning" and c.studs.blocks.size()<2:
			return false
	return c.pets.size()==1 and c.pets[0].pair==c and not c.pets[0].dead and c.pets[0].hp>0.0 and (not cross or c.pets[0].ready_at>c.age)


func _bk_ready(id: String,c: Node,live: Dictionary) -> bool:
	match id:
		"blades+beasts": return c.posts.size()>=3 and c.brood.is_empty() and c.age<c.spec.duration_s
		"lightning+beasts","metal+beasts": return c.fields.size()>=3 and c.fields.all(func(q):return q.t>=live.alarm and q.end>c.age)
		"beasts+lightning": return c.studs.active() and c.pets.any(func(p):return p.pair==c and not p.dead and p.strikes==0 and p.ready_at<=c.age)
		_: return c.center.is_finite() and c.pets.any(func(p):return p.pair==c and not p.dead and p.strikes==0 and p.ready_at<=c.age)


func _bk_front(id: String,c: Node) -> Vector3:
	if id=="lightning+beasts":
		for arc: Dictionary in c.arcs:
			if not arc.link and arc.a.is_equal_approx(c.ev.tip) and arc.a.distance_to(arc.b)>0.24:
				return arc.b
	elif id.begins_with("beasts+"):
		for animal: Node3D in c.pets:
			if is_instance_valid(animal) and animal.pair==c and not animal.dead and animal.path>0.15:
				return animal.global_position+UP*0.29
	return Vector3.INF


func _bk_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	if n.get("paid_off")!=foe or n.get("pressure")!=uid:
		return -1
	var limb: VoxelPart = live.hits[0].limb
	var school := id.get_slice("+",0)
	var kind := "cut"
	match id:
		"blades+beasts":
			if n.get("latched")!=limb or not n.has("summon"):
				return -1
		"beasts+blades":
			if n.get("receipt")!=uid or int(n.get("slash",0))!=live.hits.size():
				return -1
		"lightning+beasts":
			kind = "burn"
			if not n.has("born") or (n.get("primary")!=uid and not n.has("bite")):
				return -1
		"beasts+lightning":
			school = "lightning"
			kind = "burn"
			if n.get("bite")!=limb or not n.has("released"):
				return -1
		"metal+beasts":
			kind = "blunt"
			if not n.has("mite") or not n.has("weight"):
				return -1
		"beasts+metal":
			kind = "blunt"
			if n.get("receipt")!=uid or n.get("clamped")!=limb or n.get("bite")!=limb:
				return -1
	if id in ["beasts+metal","beasts+lightning"] and live.hits.size()!=1:
		return -1
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		if i>0 and id=="metal+beasts":
			if not n.has("nipped"):
				return -1
			kind = "cut"
		if h.school!=school or h.kind!=kind:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
	return live.hits.size()


func _bk_response(id: String,c: Node,foe: Fighter,live: Dictionary,limb: VoxelPart) -> void:
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	var at := limb.global_position
	var proof := {}
	var effect := ""
	var part := String(limb.part_name)
	match id:
		"blades+beasts":
			for moth: Node3D in c.brood:
				if is_instance_valid(moth) and not moth.gone and moth.cast==c and moth.seam.p==limb and moth.seam.f==foe and c._live(moth.seam) and not moth.seam.free:
					at = moth.global_position
					effect = "cloth_beast"
					proof = {"part":part,"latched":true,"wound":moth.seam.amount,"bleed":limb.bleed}
		"beasts+blades":
			if n.get("receipt")!=uid or not c.flurry.has(uid):
				return
			for pet: Node3D in c.pets:
				if is_instance_valid(pet) and pet.pair==c and not pet.dead and pet.strikes>0 and pet.hp>0.0 and pet.path>0.0:
					at = pet.global_position+pet.hull.position
					effect = "mantis"
					proof = {"part":part,"slashes":c.flurry[uid],"path_m":pet.path}
		"lightning+beasts":
			if not n.has("born"):
				return
			if n.get("primary")==uid and c.hatched:
				for animal: Node3D in c.pets:
					if is_instance_valid(animal) and animal.pair==c and not animal.dead and animal.path>0.0 and animal.route.store>0.0:
						at = animal.global_position+UP*0.28
						effect = "static_fur"
						proof = {"part":part,"path_m":animal.path,"charge":animal.route.store}
			if c.targets.has(uid) and n.get("bite")==limb and n.has("distance") and n.distance>0.0:
				var burn: HitEvent = live.hits[0].event
				if burn.charge_e>0.0:
					effect = "static_fur"
					proof = {"part":part,"path_m":n.distance,"charge":burn.charge_e}
		"beasts+lightning":
			var h: HitEvent = live.hits[0].event
			if c.spent.has(uid) and n.get("bite")==limb and n.get("released",0.0)>0.0 and h.charge_e>0.0:
				at = h.point
				effect = "feral_shock"
				proof = {"part":part,"charge":h.charge_e,"released":n.released}
		"metal+beasts":
			for q: Dictionary in c.changes.values():
				if q.f==foe and q.p==limb and c._attached(q) and is_instance_valid(q.bug) and not q.bug.dead and q.weight>0 and q.end>c.age:
					at = q.bug.global_position
					effect = "iron_mite"
					proof = {"part":part,"weight_kg":q.weight,"lodged":true,"remain_s":q.end-c.age}
		"beasts+metal":
			for q: Dictionary in c.loads:
				if q.f==foe and q.p==limb and q.side!="" and q.pet.pair==c and not q.pet.dead and q.end>c.age and q.kg>0 and q.piece in m.court.solid.lodged_on(foe) and live.clamp_wand.holder==foe:
					at = q.pet.global_position+q.pet.hull.position
					effect = "iron_beetle"
					proof = {"part":part,"weight_kg":q.kg,"clamped":true,"remain_s":q.end-c.age}
	if effect!="" and at.is_finite():
		if not live.response:
			live.effect_name = effect
			live.response = true
			live.proof = proof
		live.focus_ap = at


func _lm_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	if id in BM_FILM:
		_bm_stage(id,foe,live,feet)
		return
	foe.set_armor_pieces([])
	if live.take=="close" and id=="gravity+beasts":
		live.drop_frames = 0
	if live.take=="cross" and id=="arcane+beasts":
		# The two white leashes reach 2.97 m from their stakes.
		live.mid = feet+Vector3.LEFT*3.62
	if live.take=="cross" and id.begins_with("beasts+"):
		# Keep the early summons out of reach until the rival enters.
		live.mid = feet+Vector3.LEFT*(4.73 if id=="beasts+time" else 4.14)
		if id=="beasts+gravity":
			# Cross the 1.33 m patrol lane before the orbit reaches the pillar.
			live.mid = feet+Vector3.LEFT*2.43


func _lm_start(id: String,c: Node,live: Dictionary,cross: bool) -> bool:
	if id in BM_FILM:
		return _bm_start(id,c,live,cross)
	if not cross and id in ["arcane+beasts","time+beasts"]:
		return _vw_piece(c,live) and live.projectile.school==id.get_slice("+",0)
	if not c.thrown.is_empty():
		return false
	match id:
		"arcane+beasts": return c.sites.size()>=3 and c.sites.all(func(q):return q.ready>c.age and q.at.is_finite())
		"time+beasts": return c.marks.size()>=3 and c.marks.all(func(q):return q.due>c.age and q.at.is_finite())
		"gravity+beasts":
			if cross:
				return c.ledges.size()>=3 and c.ledges.all(func(q):return q.ready>c.age and q.end>q.ready)
			return c.sky and c.marks.size()==1 and c.marks[0].due>c.age and c.marks[0].at.is_finite()
		"beasts+arcane": return c.pets.size()==1 and c.pets[0].pair==c and not c.pets[0].dead and not c.pets[0].cut_back and (not cross or c.pets[0].ready_at>c.age)
		"beasts+time","beasts+gravity":
			return c.birds.size()==1 and c.birds[0].pair==c and not c.birds[0].dead and c.birds[0].origin.is_finite() and (not cross or c.birds[0].ready_at>c.age)
	return false


func _lm_ready(id: String,c: Node,live: Dictionary) -> bool:
	if id in BM_FILM:
		return _bm_ready(id,c,live)
	match id:
		"arcane+beasts": return c.fixed and c.tied and not c.pets.is_empty()
		"time+beasts": return not c.bubbles.is_empty() and c.hatched and not c.pets.is_empty()
		"gravity+beasts": return c.ledges.any(func(q):return q.ready<=c.age and q.end>c.age)
		"beasts+arcane": return c.pets.any(func(p):return p.pair==c and not p.dead and p.strikes==0 and not p.cut_back and p.ready_at<=c.age)
		"beasts+time","beasts+gravity": return c.birds.any(func(p):return p.pair==c and not p.dead and p.ready_at<=c.age and p.until>c.age)
	return false


func _lm_front(id: String,c: Node) -> Vector3:
	if id in BM_FILM:
		return _bm_front(id,c)
	if id=="beasts+arcane":
		for ram: Node3D in c.pets:
			if is_instance_valid(ram) and ram.pair==c and not ram.dead and ram.path>0.12:
				return ram.global_position+ram.hull.position
	if id in ["beasts+time","beasts+gravity"]:
		for bird: Node3D in c.birds:
			if is_instance_valid(bird) and bird.pair==c and not bird.dead and bird.global_position.distance_to(bird.origin)>0.16:
				return bird.global_position
	return Vector3.INF


func _lm_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	if id in BM_FILM:
		return _bm_contacts(id,foe,live,contacts)
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	if n.get("paid_off")!=foe or n.get("pressure")!=uid:
		return -1
	var limb: VoxelPart = live.hits[0].limb
	match id:
		"arcane+beasts":
			if not n.has("anchor") or (not n.has("hit") and not n.has("bite")):
				return -1
		"beasts+arcane":
			if not n.has("ram") or n.get("receipt")!=uid or not n.has("appeared"):
				return -1
		"time+beasts":
			if not n.has("egg") or not n.has("hatch"):
				return -1
		"beasts+time":
			if n.get("beak")!=limb or not n.has("listening") or not n.has("pecked") or live.hits.size()!=1:
				return -1
		"gravity+beasts":
			if n.get("riding")!=foe.torso or not n.has("landed"):
				return -1
		"beasts+gravity":
			if n.get("orbit")!=uid or n.get("bite")!=limb or n.get("beak")!=limb:
				return -1
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var ok := false
		match id:
			"arcane+beasts": ok = h.school=="arcane" and ((h.kind=="blunt" and n.has("hit")) or (h.kind=="cut" and n.has("bite") and n.has("radius")))
			"beasts+arcane": ok = h.school=="beasts" and h.kind=="blunt"
			"time+beasts": ok = (h.school=="time" and h.kind=="blunt") or (h.school=="beasts" and h.kind=="cut" and n.has("share"))
			"beasts+time": ok = h.school=="beasts" and h.kind=="cut"
			"gravity+beasts": ok = h.school=="gravity" and (h.kind=="blunt" if i==0 else h.kind=="cut" and (n.has("raked") or n.has("foot_cut")))
			"beasts+gravity": ok = h.school=="beasts" and h.kind==("cut" if i==0 else "blunt")
		if not ok:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
	return live.hits.size()


func _lm_response(id: String,c: Node,foe: Fighter,live: Dictionary,limb: VoxelPart) -> void:
	if id in BM_FILM:
		_bm_response(id,c,foe,live,limb)
		return
	var n: Dictionary = live.notes
	var part := String(limb.part_name)
	var at := limb.global_position
	var effect := ""
	var proof := {}
	match id:
		"arcane+beasts":
			for pet: Node3D in c.pets:
				if is_instance_valid(pet) and pet.pair==c and not pet.dead and c.tied and pet.hp>0 and pet.until>c.age and pet.origin.is_finite() and pet.global_position.distance_to(pet.origin)<=c.leash and n.has("anchor") and (n.get("hit")==limb or n.get("bite")==limb):
					effect = "white_leash"
					at = pet.global_position+pet.hull.position
					proof = {"part":part,"mass_kg":pet.mass_kg,"leash_m":c.leash,"alive":true}
		"beasts+arcane":
			for ram: Node3D in c.pets:
				if is_instance_valid(ram) and ram.pair==c and not ram.dead and not ram.cut_back and ram.strikes>0 and ram.mass_kg>0 and n.get("receipt")==foe.get_instance_id() and n.get("ram")==limb:
					effect = "locked_fold"
					at = ram.global_position+ram.hull.position
					proof = {"part":part,"mass_kg":ram.mass_kg,"strikes":ram.strikes,"locked":true}
		"time+beasts":
			for cub: Node3D in c.pets:
				if is_instance_valid(cub) and cub.pair==c and not cub.dead and cub.mode=="hunt" and cub.hp>0.0 and cub.route.fraction>0.0 and n.has("hatch") and c.hatched:
					effect = "quickling"
					at = cub.global_position+UP*0.22
					proof = {"part":part,"fraction":cub.route.fraction,"hp":cub.hp,"hatched":true}
		"beasts+time":
			if n.has("listening") and n.get("pecked",0)>0 and n.get("beak")==limb and n.birds==1 and c.age-live.xy_timing.impact<=0.29:
				var h: HitEvent = live.hits[0].event
				effect = "mockingbird"
				at = h.point
				proof = {"part":part,"bird":n.pecked,"pecked":true,"momentum":h.momentum()}
		"gravity+beasts":
			for q: Dictionary in c.riders:
				if q.f==foe and q.p==foe.torso and q.end>c.age and q.kg>0.0 and is_instance_valid(q.pet) and q.pet.mode=="cling" and q.pet.pair==c and not q.pet.dead and is_same(foe.get_meta(&"ord_back_rider",{}),q):
					effect = "rider"
					at = q.pet.global_position+UP*0.34
					proof = {"part":part,"load_kg":q.kg,"remain_s":q.end-c.age,"clinging":true}
		"beasts+gravity":
			for bird: Node3D in c.birds:
				if is_instance_valid(bird) and not bird.dead and bird.pair==c and bird.mode=="orbit" and bird.route.host==foe and bird.route.p==limb and bird.route.paid and bird.until>c.age and foe.get_meta(&"ord_stargrains",0)==bird.get_instance_id():
					effect = "stargrains"
					at = bird.global_position
					proof = {"part":part,"remain_s":bird.until-c.age,"paid":true,"orbit":true}
	if effect!="" and at.is_finite():
		if not live.response:
			live.response = true
			live.effect_name = effect
			live.proof = proof
		live.focus_ap = at


func _bm_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	if id=="beasts+alchemy":
		# Here the jaw needs an open wound. Raise and Imbue test the plate path.
		check(int(foe.armor_cells(["torso","forearmL","forearmR","shinL","shinR"]).on)==0,"bm exposed skin "+id+" "+String(live.take))
	if live.take=="cross" and id.begins_with("beasts+"):
		live.mid = feet+Vector3.LEFT*(2.74 if id=="beasts+levitation" else 5.42)
		if id=="beasts+alchemy":
			# The fold starts chasing at 0.46 s and runs at 10.61 m/s.
			live.mid = feet+Vector3.LEFT*7.32
	if live.take=="cross" and id=="alchemy+beasts":
		# Allow for the volume of the walking wall and its first stride.
		live.mid = feet+Vector3.LEFT*6.31


func _bm_start(id: String,c: Node,live: Dictionary,cross: bool) -> bool:
	if not cross and id=="psychic+beasts":
		return _vw_piece(c,live) and live.projectile.school=="psychic"
	if not cross and id=="alchemy+beasts":
		return _vw_piece(c,live) and live.projectile.get_meta(&"alchemy_bead",0)==live.owner and live.projectile.g>0.0
	if not c.thrown.is_empty():
		return false
	match id:
		"levitation+beasts":
			if not cross:
				return c.gates.size()==1 and c.gates[0].mode=="sail" and c.gates[0].at.is_finite() and c.gates[0].goal.is_finite()
			return c.marks.size()>=3 and c.marks.all(func(q):return q.at.is_finite() and q.due>c.age)
		"alchemy+beasts": return c.marks.size()>=3 and c.marks.all(func(q):return q.at.is_finite() and q.due>c.age)
		"psychic+beasts": return _vw_turn and not c.pane.is_empty() and c.pane.at.is_finite() and c.pane.r>0.0
		"beasts+levitation","beasts+alchemy","beasts+psychic":
			var count := 2 if cross and id=="beasts+psychic" else 1
			return c.pets.size()==count and c.pets.all(func(p):return p.pair==c and not p.dead and p.strikes==0 and (not cross or p.ready_at>c.age))
	return false


func _bm_ready(id: String,c: Node,_live: Dictionary) -> bool:
	match id:
		"levitation+beasts": return c.gates.size()>=3 and c.gates.all(func(q):return q.mode=="park" and q.end>c.age)
		"psychic+beasts": return _vw_turn and not c.pane.is_empty() and not c.facing(m.wizard(1).f) and c._looks_through(m.wizard(1).f)
		"alchemy+beasts": return c.spawned>0 and c.pets.any(func(p):return p.pair==c and not p.dead and p.strikes==0 and p.ready_at<=c.age and p.has_meta(&"ord_scale_bulk"))
		"beasts+levitation","beasts+alchemy","beasts+psychic":
			return not c.pets.is_empty() and c.pets.all(func(p):return p.pair==c and not p.dead and p.strikes==0 and p.ready_at<=c.age)
	return false


func _bm_front(id: String,c: Node) -> Vector3:
	if id=="levitation+beasts":
		for q: Dictionary in c.gates:
			if q.mode=="sail" and q.at.distance_to(c.ev.tip)>0.16:
				return q.at
	if id.begins_with("beasts+"):
		for pet: Node3D in c.pets:
			if not is_instance_valid(pet) or pet.pair!=c or pet.dead or pet.path<0.12:
				continue
			return pet.global_position+UP*0.27 if id=="beasts+psychic" else pet.global_position+pet.hull.position
	return Vector3.INF


func _bm_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	if n.get("paid_off")!=foe or n.get("pressure")!=uid:
		return -1
	var limb: VoxelPart = live.hits[0].limb
	match id:
		"levitation+beasts":
			if not n.has("bell") or not n.has("sting") or n.get("floated")!=n.sting or live.hits.size()!=2 or live.hits[1].limb!=n.sting:
				return -1
		"beasts+levitation":
			if n.get("floating")!=uid or n.get("receipt")!=uid or not n.has("bite"):
				return -1
		"psychic+beasts":
			if n.get("brow")!=limb or not n.has("tame") or n.get("attacker")!=n.tame or live.hits.size()!=2 or n.get("bite")!=live.hits[1].limb:
				return -1
		"beasts+psychic":
			if n.get("bite")!=limb or n.get("confused")!=uid or not n.has("flight") or live.hits.size()!=1:
				return -1
		"alchemy+beasts":
			if not n.has("awake") or not n.has("bulk") or not n.has("bite"):
				return -1
		"beasts+alchemy":
			if n.get("fish")!=limb or n.get("receipt")!=uid or not n.has("bite"):
				return -1
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var ok := false
		match id:
			"levitation+beasts": ok = h.school=="levitation" and h.kind==("blunt" if i==0 else "cut")
			"beasts+levitation": ok = h.school=="beasts" and h.kind=="blunt"
			"psychic+beasts": ok = (h.school=="psychic" and h.kind=="blunt") if i==0 else (h.school=="beasts" and h.kind=="cut")
			"beasts+psychic","beasts+alchemy": ok = h.school=="beasts" and h.kind=="cut"
			"alchemy+beasts": ok = (h.school=="alchemy" and h.kind=="blunt" and n.get("contact")==live.hits[i].limb) or (h.school=="beasts" and h.kind=="cut")
		if not ok:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
	return live.hits.size()


func _bm_response(id: String,c: Node,foe: Fighter,live: Dictionary,limb: VoxelPart) -> void:
	var n: Dictionary = live.notes
	var part := String(limb.part_name)
	var at := limb.global_position
	var uid := foe.get_instance_id()
	var effect := ""
	var proof := {}
	match id:
		"levitation+beasts":
			for q: Dictionary in c.stings:
				if q.f==foe and q.paid and c._valid(q) and q.bell.hit and q.bell.joint==q.p and n.get("sting")==q.p and n.get("floated")==q.p and n.get("bell")==q.bell.get_instance_id():
					effect = "paper_jelly"
					at = q.bell.global_position
					proof = {"part":part,"float_part":String(q.p.part_name),"remain_s":q.end-c.age,"hp":q.bell.hp}
		"beasts+levitation":
			var q: Dictionary = c.rides.get(uid,{})
			if not q.is_empty() and q.f==foe and q.end>c.age and q.hits>0 and n.get("floating")==uid and n.get("receipt")==uid:
				var rise: float = foe.torso.global_position.y-q.start.y
				if rise>0.03:
					effect = "juggler"
					at = foe.torso.global_position
					proof = {"part":part,"rise_m":rise,"remain_s":q.end-c.age,"bats":q.hits}
		"psychic+beasts":
			for q: Dictionary in c.pack:
				if q.foe==foe and q.spent and q.end>c.age and is_instance_valid(q.actor) and n.get("attacker")==q.actor.get_instance_id() and n.get("brow")==limb and c.claimed.has(uid):
					effect = "tamer"
					at = q.actor.global_position+UP*0.27
					proof = {"part":part,"attacker":q.actor.get_instance_id(),"remain_s":q.end-c.age}
		"beasts+psychic":
			for body: Node3D in c.pets:
				if is_instance_valid(body) and not body.dead and body.pair==c and body.mode=="flee" and body.strikes>0 and c.frightened and n.get("confused")==uid and n.get("bite")==limb and body.until>c.age:
					effect = "panic_bite"
					at = body.global_position+UP*0.27
					proof = {"part":part,"remain_s":body.until-c.age,"strikes":body.strikes,"fleeing":true}
		"alchemy+beasts":
			for pet: Node3D in c.pets:
				if is_instance_valid(pet) and pet.pair==c and not pet.dead and pet.strikes>0 and pet.hp>0 and pet.has_meta(&"ord_scale_bulk") and n.has("bite") and n.has("awake"):
					effect = "scaled_awake"
					at = pet.global_position+pet.hull.position
					proof = {"part":part,"bulk":pet.get_meta(&"ord_scale_bulk"),"mass_kg":pet.mass_kg,"strikes":pet.strikes}
		"beasts+alchemy":
			for q: Dictionary in c.hides:
				if q.f!=foe or q.p!=limb or q.own or q.end<=c.age or not c.slaked or n.get("fish")!=limb:
					continue
				if not q.item.is_empty() or not q.cells.is_empty() or q.mat!="" or not q.lp.is_finite():
					continue
				if limb.get_meta(&"ord_fish_skin",0)!=c.get_instance_id() or limb.missing or limb.severed:
					continue
				if int(foe.armor_cells([part]).on)!=0 or n.get("receipt")!=uid:
					continue
				effect = "fish"
				at = limb.to_global(q.lp)+limb.global_basis.z*0.041
				proof = {"part":part,"remain_s":q.end-c.age,"skin":true,"owner":c.get_instance_id(),"facet_m":float(c.cfg.facet_m)}
	if effect!="" and at.is_finite():
		if not live.response:
			live.response = true
			live.effect_name = effect
			live.proof = proof
		live.focus_ap = at


func _no_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	if id in BO_FILM:
		_bo_stage(id,foe,live,feet)
		return
	foe.set_armor_pieces([])
	if live.take=="cross":
		if id=="blood+beasts":
			live.mid = feet+Vector3.LEFT*2.12
		if id=="beasts+blood":
			live.mid = feet+Vector3.LEFT*4.36
		if id=="sound+beasts":
			live.mid = feet+Vector3.LEFT*3.48
		if id=="beasts+sound":
			live.mid = feet+Vector3.LEFT*4.07
		if id=="life+beasts":
			# Enter the living wall from beyond the newborn's guard radius.
			live.mid = feet+Vector3.LEFT*5.44
		if id=="beasts+life":
			live.mid = feet+Vector3.LEFT*3.29


func _no_start(id: String,c: Node,live: Dictionary,cross: bool) -> bool:
	if id in BO_FILM:
		return _bo_start(id,c,live,cross)
	match id:
		"blood+beasts":
			if not cross:
				return _vw_piece(c,live) and live.projectile.school=="blood" and live.projectile.wet>0.0
			return c.line.size()>=3 and c.cross_at>c.age and c.line.all(func(q):return q.r>0.0 and q.at.is_finite())
		"beasts+blood":
			return c.thrown.is_empty() and c.birds.size()==1 and c.birds[0].pair==c and not c.birds[0].dead and (not cross or c.birds[0].ready_at>c.age)
		"sound+beasts":
			if not cross:
				return c.thrown.is_empty() and not c.front.is_empty() and c.front.at.is_finite() and c.front.left>0.0
			return c.birds.size()==2 and c.birds.all(func(p):return p.pair==c and not p.dead and p.ready_at>c.age)
		"beasts+sound":
			return c.thrown.is_empty() and c.pets.size()==(2 if cross else 1) and c.pets.all(func(p):return p.pair==c and not p.dead and (not cross or p.ready_at>c.age))
		"life+beasts":
			if not cross:
				return _vw_piece(c,live) and live.projectile.school=="life"
			return c.marks.size()>=3 and c.marks.all(func(q):return q.at.is_finite() and q.due>c.age)
		"beasts+life":
			return c.thrown.is_empty() and c.pets.size()==1 and c.pets[0].pair==c and not c.pets[0].dead and c.pets[0].strikes==0 and (not cross or c.pets[0].ready_at>c.age)
	return false


func _no_ready(id: String,c: Node,_live: Dictionary) -> bool:
	if id in BO_FILM:
		return _bo_ready(id,c)
	match id:
		"blood+beasts": return not c.line.is_empty() and c.age>=c.cfg.arm_s and not c.born
		"beasts+blood","sound+beasts": return c.birds.any(func(p):return p.pair==c and not p.dead and p.ready_at<=c.age)
		"beasts+sound": return c.pets.any(func(p):return p.pair==c and not p.dead and p.ready_at<=c.age)
		"life+beasts":
			return c.grown and c.pets.any(func(p):return p.pair==c and not p.dead and p.strikes==0 and p.ready_at<=c.age) and c.fields.any(func(q):return q.t>=_live.alarm and q.end>c.age)
		"beasts+life":
			return c.pets.any(func(p):return p.pair==c and not p.dead and p.strikes==0 and p.ready_at<=c.age)
	return false


func _no_front(id: String,c: Node) -> Vector3:
	if id in BO_FILM:
		return _bo_front(id,c)
	if id=="beasts+blood":
		for bug: Node3D in c.birds:
			if is_instance_valid(bug) and bug.pair==c and not bug.dead and bug.global_position.distance_to(bug.origin)>0.13:
				return bug.global_position
	if id=="sound+beasts" and not c.front.is_empty() and c.front.at.distance_to(c.ev.tip)>0.13:
		return c.front.at
	if id=="beasts+sound":
		# Howler advances by swept motion and records each step in its wake.
		for body: Node3D in c.pets:
			if is_instance_valid(body) and body.pair==c and not body.dead and not body.wake.is_empty() and body.global_position.distance_to(body.origin)>0.12:
				return body.global_position+UP*0.28
	if id=="beasts+life":
		for pet: Node3D in c.pets:
			if is_instance_valid(pet) and pet.pair==c and not pet.dead and pet.path>0.12:
				return pet.global_position+pet.hull.position
	return Vector3.INF


func _no_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	if id in BO_FILM:
		return _bo_contacts(id,foe,live,contacts)
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	if n.get("paid_off")!=foe or n.get("pressure")!=uid:
		return -1
	var limb: VoxelPart = live.hits[0].limb
	match id:
		"blood+beasts":
			if not n.has("hound") or not n.has("cut") or n.cut.fighter!=foe or n.get("scent")!=uid:
				return -1
		"beasts+blood":
			if n.get("bite")!=limb or n.get("feeding")!=limb or not n.has("drank") or live.hits.size()!=1:
				return -1
		"sound+beasts":
			if not n.has("roost") or not n.has("birds") or (live.hits.size()>1 and n.get("bat_bite")!=uid):
				return -1
		"beasts+sound":
			if not n.has("warning") or not n.has("howl") or not n.has("calls"):
				return -1
		"life+beasts":
			if not n.has("hatched") or not n.has("bite"):
				return -1
		"beasts+life":
			if not n.has("appeared") or not n.has("bite") or n.get("rooted")!=limb or n.get("receipt")!=uid or limb not in RuneTrap.shins_of(foe):
				return -1
	var bitten := false
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var ok := false
		match id:
			"blood+beasts": ok = (h.school=="blood" and h.kind=="cut" and h.wet>0.0 and h.get_meta(&"hound_cut",0)==live.owner) or (h.school=="beasts" and h.kind=="cut" and n.has("bite"))
			"beasts+blood": ok = h.school=="beasts" and h.kind=="cut" and h.has_meta(&"drinker")
			"sound+beasts": ok = h.school=="sound" and h.kind==("blunt" if i==0 else "cut")
			"beasts+sound": ok = h.kind=="blunt" and (h.school=="sound" or (h.school=="beasts" and n.get("chomp")==uid))
			"life+beasts": ok = h.school=="life" and (h.kind=="cut" or (h.kind=="blunt" and i==0 and n.has("scale_hit")))
			"beasts+life": ok = h.school=="beasts" and h.kind=="cut"
		if not ok:
			return -1
		bitten = bitten or (h.kind=="cut" and n.get("bite")==live.hits[i].limb)
		contacts[i].school = h.school
		contacts[i].kind = h.kind
	return live.hits.size() if bitten or id in ["blood+beasts","sound+beasts","beasts+sound"] else -1


func _no_response(id: String,c: Node,foe: Fighter,live: Dictionary,limb: VoxelPart) -> void:
	if id in BO_FILM:
		_bo_response(id,c,foe,live,limb)
		return
	var n: Dictionary = live.notes
	var part := String(limb.part_name)
	var at := limb.global_position
	var effect := ""
	var proof := {}
	match id:
		"blood+beasts":
			for dog: Node3D in c.pets:
				if is_instance_valid(dog) and dog.pair==c and not dog.dead and dog.route.scent==foe.get_instance_id() and n.get("hound")==dog.get_instance_id() and c._bleeds(foe) and dog.hp>0.0:
					effect = "blood_hound"
					at = dog.global_position+UP*0.32
					proof = {"part":part,"scent":true,"hp":dog.hp,"hound":dog.get_instance_id()}
		"beasts+blood":
			for bug: Node3D in c.birds:
				if is_instance_valid(bug) and bug.pair==c and not bug.dead and bug.feeding() and bug.victim==foe and bug.vein==limb and bug.stored>0.0 and n.has("drank"):
					effect = "mosquito"
					at = bug.global_position
					proof = {"part":part,"stored":bug.stored,"feeding":true,"wing":bug.get_instance_id()}
		"sound+beasts":
			for bat: Node3D in c.birds:
				if is_instance_valid(bat) and not bat.dead and bat.pair==c and bat.until>c.age and n.has("roost") and (live.take!="cross" or bat.route.pulse):
					effect = "bat"
					at = bat.global_position
					proof = {"part":part,"roost":true,"remain_s":bat.until-c.age,"bat":bat.get_instance_id()}
		"beasts+sound":
			for q: Dictionary in c.rings:
				if q.t>=live.xy_timing.impact-0.01 and c.age-q.t<=0.29 and q.r>0.0 and c.spent.has(foe.get_instance_id()) and n.has("howl"):
					effect = "howler"
					at = q.at
					proof = {"part":part,"radius_m":q.r,"calls":n.calls,"warned":true}
		"life+beasts":
			for pet: Node3D in c.pets:
				if is_instance_valid(pet) and pet.pair==c and not pet.dead and pet.strikes>0 and pet.hp>0 and pet.until>c.age and c.paid.has(foe.get_instance_id()) and n.get("hatched")==pet.get_instance_id() and n.has("bite"):
					effect = "vine_tail"
					at = pet.global_position+pet.hull.position
					proof = {"part":part,"hp":pet.hp,"mass_kg":pet.mass_kg,"strikes":pet.strikes,"hatched":true}
		"beasts+life":
			for q: Dictionary in c.pins:
				if q.f==foe and q.p==limb and n.get("rooted")==limb and is_instance_valid(q.pet) and q.pet.pair==c and not q.pet.dead and is_instance_valid(q.grip) and not q.grip.done and q.grip.left>0.0 and q.grip.f==foe and limb in q.grip.limbs and q.grip.anchor.is_finite():
					effect = "mender"
					at = q.grip.anchor+UP*0.17
					proof = {"part":part,"remain_s":q.grip.left,"rooted":true,"mass_kg":q.pet.mass_kg}
	if effect!="" and at.is_finite():
		if not live.response:
			live.response = true
			live.effect_name = effect
			live.proof = proof
		live.focus_ap = at


func _bo_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	if live.take=="cross":
		match id:
			"illusion+beasts","beasts+illusion": live.mid = feet+Vector3.LEFT*2.86
			"nature+beasts": live.mid = feet+Vector3.LEFT*4.68
			# Approach the near root. Both hunters are solid, so
			# avoid putting the rival on the line between them.
			"beasts+nature": live.mid = feet+Vector3.LEFT*3.19+Vector3.BACK*1.33
			"light+beasts": live.mid = feet+Vector3.LEFT*2.37
			"beasts+light": live.mid = feet+Vector3.LEFT*3.61


func _bo_start(id: String,c: Node,live: Dictionary,cross: bool) -> bool:
	match id:
		"illusion+beasts":
			if not cross:
				return _vw_piece(c,live) and live.projectile.school=="illusion" and c.traces.size()==3
			return c.pets.size()==1 and c.pets[0].pair==c and not c.pets[0].dead and c.pets[0].ready_at>c.age
		"beasts+illusion":
			return c.thrown.is_empty() and c.pets.size()==1 and c.pets[0].pair==c and not c.pets[0].dead and (not cross or c.pets[0].ready_at>c.age)
		"nature+beasts":
			return c.thrown.is_empty() and c.roots.size()==(2 if cross else 1) and c.roots.all(func(q):return q.a.is_finite() and q.b.is_finite() and q.until>c.age)
		"beasts+nature":
			return c.pets.size()==(2 if cross else 1) and c.pets.all(func(p):return p.pair==c and not p.dead and (not cross or p.ready_at>c.age))
		"light+beasts":
			if cross:
				return c.posts.size()>=3 and c.posts.all(func(p):return p.is_finite()) and c._out()
			return c.thrown.is_empty() and not c.streaks.is_empty() and c.streaks[0].a.is_equal_approx(c.ev.tip) and c.streaks[0].b.is_finite()
		"beasts+light":
			return c.birds.size()==(2 if cross else 1) and c.birds.all(func(p):return p.pair==c and not p.dead and (not cross or p.ready_at>c.age))
	return false


func _bo_ready(id: String,c: Node) -> bool:
	match id:
		"illusion+beasts","beasts+illusion":
			return c.pets.any(func(p):return p.pair==c and not p.dead and p.strikes==0 and p.ready_at<=c.age)
		"nature+beasts":
			return c.roots.is_empty() and c.pets.any(func(p):return p.pair==c and not p.dead and p.ready_at<=c.age)
		"beasts+nature":
			return c.pets.any(func(p):return p.pair==c and not p.dead and p.route.fixed and p.ready_at<=c.age)
		"light+beasts": return c.posts.size()>=3 and c._out() and c.ends>c.age
		"beasts+light": return c.birds.any(func(p):return p.pair==c and not p.dead and p.mode=="gate" and p.ready_at<=c.age)
	return false


func _bo_front(id: String,c: Node) -> Vector3:
	match id:
		"beasts+illusion","beasts+nature":
			for pet: Node3D in c.pets:
				if is_instance_valid(pet) and pet.pair==c and not pet.dead and pet.path>0.12:
					return pet.global_position+UP*0.26 if id=="beasts+nature" else pet.global_position+pet.hull.position
		"nature+beasts":
			for q: Dictionary in c.roots:
				if q.trail.size()>=2 and q.a.distance_to(q.trail.front())>0.16:
					return q.a+UP*0.10
		"light+beasts":
			if not c.streaks.is_empty() and c.told.has("pit"):
				var line: Dictionary = c.streaks.back()
				var limb: VoxelPart = c.told.pit
				if limb.fighter==m.wizard(1).f and not limb.missing and not limb.severed and line.a.distance_to(line.b)>0.25 and limb.global_position.distance_to(line.b)<limb.half_ext.length()+0.28:
					return line.b
		"beasts+light":
			for body: Node3D in c.birds:
				if is_instance_valid(body) and not body.dead and body.pair==c and body.global_position.distance_to(body.origin)>0.15:
					return body.global_position
	return Vector3.INF


func _bo_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	if live.hits.is_empty():
		if id=="beasts+nature" and live.take=="cross" and is_instance_valid(live.get("actor")):
			var trap: Node = live.actor
			for tip: Node3D in trap.pets:
				if is_instance_valid(tip):
					print("FILM root approach ",live.before," to ",foe.torso.global_position," tip ",tip.origin," to ",tip.global_position," mark ",tip.route.mark," trigger ",tip.route.flag)
		return -1
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	var limb: VoxelPart = live.hits[0].limb
	if n.get("paid_off")!=foe or n.get("pressure")!=uid:
		return -1
	match id:
		"illusion+beasts":
			if n.get("fronts")!=4 or not n.has("appeared") or not n.has("bite") or n.get("receipt")!=uid:
				return -1
		"beasts+illusion":
			if n.get("first_wound")!=limb or n.get("receipt")!=uid or not n.has("picture") or not n.has("bite"):
				return -1
		"nature+beasts":
			if not n.has("root") or not n.has("hatch") or not n.has("bite"):
				return -1
		"beasts+nature":
			if n.get("leash")!=limb or not n.has("wood") or not n.has("bite"):
				return -1
		"light+beasts":
			if not n.has("swarm") or not n.has("nip") or n.nip.fighter!=foe:
				return -1
		"beasts+light":
			if n.get("revealed")!=uid or n.get("orbit")!=uid or live.hits.size()!=1:
				return -1
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var ok := false
		match id:
			"illusion+beasts": ok = h.school=="illusion" and ((h.kind=="blunt" and n.get("entry")==live.hits[i].limb) or h.kind=="cut")
			"beasts+illusion","beasts+nature": ok = h.school=="beasts" and h.kind=="cut"
			"nature+beasts": ok = (h.school=="nature" and h.kind=="blunt" and h.velocity.y>0 and n.get("sprout")==live.hits[i].limb) or (h.school=="beasts" and h.kind=="cut")
			"light+beasts": ok = (h.school=="light" and h.kind=="burn" and n.get("pit")==live.hits[i].limb) or (h.school=="beasts" and h.kind=="cut" and n.nip==live.hits[i].limb)
			"beasts+light": ok = h.school=="beasts" and h.kind=="burn"
		if not ok:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
	return live.hits.size()


func _bo_response(id: String,c: Node,foe: Fighter,live: Dictionary,limb: VoxelPart) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	var part := String(limb.part_name)
	var at := limb.global_position
	var effect := ""
	var proof := {}
	match id:
		"illusion+beasts":
			for pet: Node3D in c.pets:
				if is_instance_valid(pet) and not pet.dead and pet.pair==c and n.get("appeared")==pet.get_instance_id() and pet.hp>0.0 and pet.strikes>0 and n.get("receipt")==uid and n.get("fronts")==4:
					effect = "shuffle_pack"
					at = pet.global_position+pet.hull.position
					proof = {"part":part,"hp":pet.hp,"strikes":pet.strikes,"fronts":n.fronts}
		"beasts+illusion":
			for q: Dictionary in c.clings:
				if q.f==foe and q.p==limb and q.end>c.age and n.get("first_wound")==limb and n.get("picture")==limb:
					effect = "flanker"
					at = limb.to_global(q.local)
					proof = {"part":part,"remain_s":q.end-c.age,"picture":true}
		"nature+beasts":
			for hit: Dictionary in live.hits:
				var h: HitEvent = hit.event
				if hit.limb.fighter==foe and h.school=="beasts" and h.kind=="cut" and n.get("bite")==hit.limb and c.spent.has(uid) and n.has("hatch"):
					effect = "thorn_ball"
					at = h.point
					proof = {"part":part,"bite_part":String(hit.limb.part_name),"mass_kg":h.mass_kg,"hunter":n.hatch}
		"beasts+nature":
			for body: Node3D in c.pets:
				if not is_instance_valid(body) or body.dead or body.pair!=c or body.route.lash.is_empty():
					continue
				var q: Dictionary = body.route.lash
				if q.f==foe and q.p==limb and q.until>c.age and q.owner==body and is_instance_valid(q.stem) and not q.stem.broken and c.stalks.get(q.id)==body and n.get("wood")==q.stem:
					effect = "root_lurker"
					at = q.stem.global_position+UP*0.24
					proof = {"part":part,"remain_s":q.until-c.age,"stem":q.id}
		"light+beasts":
			if c._out() and c.ends>c.age and c.nipped.has(uid) and n.get("swarm")==c.cloud.get_instance_id() and n.has("nip") and n.nip.fighter==foe:
				effect = "moths"
				at = c.cloud.global_position
				proof = {"part":part,"remain_s":c.ends-c.age,"swarm":n.swarm}
		"beasts+light":
			for bug: Node3D in c.birds:
				if is_instance_valid(bug) and not bug.dead and bug.pair==c and bug.mode=="orbit" and bug.route.orbit==uid and c.lit.get(uid)==foe and c.scored.has(uid) and bug.until>c.age:
					effect = "firefly"
					at = bug.global_position
					proof = {"part":part,"remain_s":bug.until-c.age,"revealed":true}
	if effect!="" and at.is_finite():
		if not live.response:
			live.response = true
			live.effect_name = effect
			live.proof = proof
		live.focus_ap = at


# Reproduce one native deal in all four views. Never write a card or a ticket.
func _bp_seed(id: String) -> int:
	const Deck := preload("res://scripts/duel/pairs/menagerie_lots.gd")
	const Fate := preload("res://scripts/duel/pairs/fate_lots.gd")
	var probe := Pairs.new()
	var serial: int = probe.serial+1
	probe.free()
	if id=="time+chaos":
		var hand := Fate.choices(Pairs.table())
		for seed_id: int in range(1,8193):
			if Fate.draw(hand,serial,seed_id).tickets[0].order=="time+necromancy":
				return seed_id
		return -1
	var first := id=="chaos+beasts"
	var cfg: Dictionary = Tuning.value("lab.wild_deck" if first else "lab.paper_menagerie")
	var room := Tuning.i("duel.max_summons")
	var desired := "nature+beasts" if first else "beasts+illusion"
	var pools := []
	for form: String in ["bolt","beam","wall"]:
		var choices := Deck.pool(cfg,Pairs.table(),form,first,room)
		if not pools.has(choices):
			pools.append(choices)
	for seed_id: int in range(1,8193):
		var match_all := true
		for pool: Array in pools:
			if Deck.draw(pool,cfg,serial,seed_id,first,room,0).order!=desired:
				match_all = false
				break
		if match_all:
			return seed_id
	return -1


func _bp_roll(id: String,c: Node,live: Dictionary) -> void:
	const Deck := preload("res://scripts/duel/pairs/menagerie_lots.gd")
	const Fate := preload("res://scripts/duel/pairs/fate_lots.gd")
	const Tariff := preload("res://scripts/duel/pairs/grave_lots.gd")
	var inner := _au_body(c)
	if not is_instance_valid(inner) or c.plays.size()!=1 or c.ticket.tickets.size()!=1 or c.plays[0]!=inner:
		return
	var key := "time+necromancy" if id=="time+chaos" else ("nature+beasts" if id=="chaos+beasts" else "beasts+illusion")
	var paid: Dictionary = c.spec.get_meta(Fate.TICKET if id=="time+chaos" else Deck.TICKET,{})
	if paid.is_empty() or paid!=c.ticket or paid.serial!=c.cast_id or c.settled!=key or paid.tickets[0].order!=key:
		return
	if inner.spec.subject+"+"+inner.spec.payload!=key or inner.spec.form!=c.spec.form or inner.trial_id!=c.trial_id:
		return
	var seed_id: int = c.home.room.seed_of()
	if id=="time+chaos":
		if paid!=Fate.draw(Fate.choices(Pairs.table()),c.cast_id,seed_id):
			return
	elif paid.stock<=0 or paid.price!=Tariff.tariff(key):
		return
	if c.spec.mana_cost<=0.0 or paid.price.total<=0.0:
		return
	live.roll_owner = inner.get_instance_id()
	live.rolled = key
	live.roll_paid = {"roll":key,"tickets":1,"pool":paid.count,"stock":paid.stock,"mana":c.spec.mana_cost,"price":paid.price.total,"seed":seed_id}
	if live.take=="ray":
		live.launched = c.spec.form=="beam" and inner.thrown.is_empty() and _ap_jet(c,live)
		inner.tree_exiting.connect(func() -> void:
			if live.hold.released and inner.held<0.0 and _film_stream(inner).is_empty():
				live.hold.stopped = true)
	else:
		var owner: int = live.owner
		live.owner = live.roll_owner
		_bb_launch(key,inner,live)
		live.owner = owner


func _pq_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	if id in BQ_FILM:
		_bq_stage(id,foe,live,feet)
		return
	match id:
		"chaos+beasts": _bo_stage("nature+beasts",foe,live,feet)
		"beasts+chaos": _bo_stage("beasts+illusion",foe,live,feet)
		"time+chaos": _be_stock("time+necromancy",foe,live,feet)
		_:
			foe.set_armor_pieces([])
			if live.take=="cross":
				match id:
					"animation+beasts": live.mid = feet+Vector3.LEFT*2.36
					"beasts+animation": live.mid = feet+Vector3.LEFT*2.96
					"space+gravity": live.mid = feet+Vector3.LEFT*2.07


func _pq_start(id: String,c: Node,live: Dictionary,cross: bool) -> bool:
	if id in BQ_FILM:
		return _bq_start(id,c,live,cross)
	match id:
		"animation+beasts":
			if not live.stock or c.prop.is_empty() or not c.told.has("lifted"):
				return false
			if cross:
				return is_instance_valid(c.gate) and not c.gate.broken and c.gate.get_meta(&"awake_wall",false) and c.leaves>0
			return not c.wake.is_empty() and c.wake.go>c.age and c.wake.from.is_equal_approx(c.ev.tip) and not c.wake.dir.is_zero_approx()
		"beasts+animation":
			return live.stock and c._active() and c.chair.kg>0.0 and c.pets.size()==1 and c.pets[0].pair==c and not c.pets[0].dead and (not cross or c.pets[0].ready_at>c.age)
		"space+gravity":
			return c.marks.size()==(3 if cross else 1) and c.marks.all(func(q):return q.at.is_finite() and not q.gate.is_empty() and q.exit.is_finite() and q.due>c.age)
	return false


func _pq_ready(id: String,c: Node,live: Dictionary) -> bool:
	if id in BQ_FILM:
		return _bq_ready(id,c)
	match id:
		"animation+beasts": return is_instance_valid(c.gate) and not c.gate.broken and c.gate.get_meta(&"awake_wall",false) and c.cover_until>c.age and c.leaves>0
		"beasts+animation": return c._active() and not c.nipped and c.pets.any(func(p):return p.pair==c and not p.dead and p.ready_at<=c.age)
		"space+gravity": return c.fields.size()==3 and c.fields.all(func(q):return q.end>c.age and q.t<=c.age and q.tows.is_empty()) and c.pulls.is_empty() and live.hits.is_empty()
	return false


func _pq_front(id: String,c: Node) -> Vector3:
	if id in BP_DRAW:
		var draw := _au_body(c)
		if is_instance_valid(draw):
			return _bb_front(c.settled,draw)
	elif id=="beasts+animation" and c._active() and c.nipped and c.chair.global_position.distance_to(c.ev.tip)>0.91:
		return c.chair.global_position
	elif id=="space+gravity":
		for q: Dictionary in c.marks:
			if not q.gate.is_empty() and q.due>c.age and q.at.distance_to(q.exit)>0.5:
				return q.at+UP*0.3
	return Vector3.INF


func _pq_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	if id in BQ_FILM:
		return _bq_contacts(id,foe,live,contacts)
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	if live.hits.is_empty() or n.get("paid_off")!=foe or n.get("pressure")!=uid:
		return -1
	if id in BP_DRAW:
		if not live.has("rolled") or n.get("rolled")!=live.rolled or n.get("orders")!=[live.rolled] or not n.has("reveal") or n.get("paid_orders")!=1:
			return -1
		if not n.has("fixed" if id=="time+chaos" else "slots"):
			return -1
		return _bb_contacts(live.rolled,foe,live,contacts)
	var bite := false
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var limb: VoxelPart = live.hits[i].limb
		match id:
			"animation+beasts":
				if h.school!="beasts" or h.kind not in ["blunt","cut"] or not n.has("printed"):
					return -1
				bite = bite or (h.kind=="cut" and n.get("bite")==limb)
			"beasts+animation":
				if h.school!="animation" or h.kind!="blunt" or n.get("charged")!=uid or n.get("rammed")!=uid or not n.has("nipped") or live.hits.size()!=1:
					return -1
			"space+gravity":
				if h.school!="space" or h.kind!="blunt" or n.get("opening_hit")!=limb or n.get("caught")!=uid or live.hits.size()!=1:
					return -1
			_: return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
	return -1 if id=="animation+beasts" and not bite else live.hits.size()


func _pq_response(id: String,c: Node,foe: Fighter,live: Dictionary,limb: VoxelPart) -> void:
	if id in BQ_FILM:
		_bq_response(id,c,foe,live,limb)
		return
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	var at := limb.global_position
	var effect := ""
	var proof := {}
	match id:
		"animation+beasts":
			if live.stock and n.has("printed") and n.has("bite") and n.bite.fighter==foe and c.printed>0:
				for hit: Dictionary in live.hits:
					if hit.limb==n.bite and hit.event.school=="beasts" and hit.event.kind=="cut" and hit.event.mass_kg>0:
						at = hit.event.point
						effect = "pop_up"
						proof = {"printed":c.printed,"bite_part":String(hit.limb.part_name),"mass_kg":hit.event.mass_kg,"stock":true}
		"beasts+animation":
			if live.stock and n.get("rammed")==uid and n.get("charged")==uid and n.has("nipped") and n.get("mass",0.0)>0.0 and c.struck.has(uid):
				effect = "herder"
				at = live.hits[0].event.point
				proof = {"part":String(limb.part_name),"mass_kg":n.mass,"origin":n.nipped,"stock":true}
		"space+gravity":
			if n.get("opening_hit")==limb and n.get("caught")==uid and c.pulls.has(uid) and c.pulls[uid].f==foe and c.pulls[uid].end>c.age:
				for q: Dictionary in c.fields:
					if uid in q.tows and q.end>c.age and q.exit.distance_to(q.at)>0.5:
						at = q.exit
						effect = "undertow_gate"
						proof = {"part":String(limb.part_name),"remain_s":c.pulls[uid].end-c.age,"span_m":q.at.distance_to(q.exit)}
	if effect!="" and at.is_finite():
		if not live.response:
			live.response = true
			live.effect_name = effect
			live.proof = proof
		live.focus_ap = at


func _bq_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	if live.take=="cross":
		match id:
			"fire+illusion","illusion+fire": live.mid = feet+Vector3.LEFT*2.35
			"water+illusion","illusion+water": live.mid = feet+Vector3.LEFT*2.04
			"ice+illusion","illusion+ice": live.mid = feet+Vector3.LEFT*1.84


func _bq_start(id: String,c: Node,live: Dictionary,cross: bool) -> bool:
	if not cross:
		if not _vw_piece(c,live):
			return false
		match id:
			"fire+illusion","illusion+fire":
				return live.projectile.school=="fire" and (c.pure or c.silhouettes.size()==3)
			"water+illusion","illusion+water":
				return live.projectile.school==c.spec.subject and (id=="water+illusion" or not c.mirrors.is_empty())
			"ice+illusion","illusion+ice":
				return live.projectile.school==c.spec.subject and live.projectile.has_meta(&"bound_share") and live.projectile.kind=="stab"
		return false
	match id:
		"fire+illusion","illusion+fire":
			return c.beds.size()>=3 and c.beds.all(func(q): return q.at.is_finite() and q.tall and q.end>c.age)
		"water+illusion","illusion+water":
			return c.posts.size()>=3 and c.posts.all(func(a):return a.is_finite()) and not c.ponds.is_empty()
		"ice+illusion","illusion+ice":
			return c.posts.size()>=3 and c.posts.all(func(q):return q.at.is_finite() and not q.shut)
	return false


func _bq_ready(id: String,c: Node) -> bool:
	if c.age<c.cfg.arm_s:
		return false
	match id:
		"fire+illusion","illusion+fire":
			return c.beds.size()>=3 and c.beds.all(func(q):return q.tall and q.end>c.age and q.born<=c.age) and not c.exposed
		"water+illusion","illusion+water":
			return c.posts.size()>=3 and c.ponds.any(func(q):return q.left>0.0 and c.home.water_floor.wet_at(q.at))
		"ice+illusion","illusion+ice":
			return c.posts.size()>=3 and c.posts.any(func(q):return q.shut and is_instance_valid(q.body) and q.body.collision_layer & VoxelPart.LAYER_WORLD)
	return false


func _bq_observe(id: String,c: Node,live: Dictionary) -> void:
	if id!="illusion+water" or c.cleared:
		return
	for q: Dictionary in c.mirrors:
		var dist: float = q.at.distance_to(q.a)
		if dist>0.13 and c.age>=q.born and q.at.is_finite() and q.b.distance_to(q.a)>0.25:
			live.mirror_travel = maxf(float(live.get("mirror_travel",0.0)),dist)


func _bq_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	if live.hits.is_empty() or n.get("paid_off")!=foe or n.get("pressure")!=uid:
		return -1
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var limb: VoxelPart = live.hits[i].limb
		match id:
			"fire+illusion","illusion+fire":
				if h.school!="fire" or h.kind!="blunt" or n.get("contact")!=limb or live.hits.size()!=1:
					return -1
			"water+illusion","illusion+water":
				if h.school!=id.get_slice("+",0) or h.kind!="blunt" or n.get("drenched")!=uid or not n.has("washed") or n.washed.fighter!=foe:
					return -1
				if live.take!="ray" and (live.hits.size()!=1 or n.washed!=limb):
					return -1
			"ice+illusion","illusion+ice":
				if h.school!=id.get_slice("+",0) or h.kind!="stab" or n.get("hit")!=limb or live.hits.size()!=1:
					return -1
			_: return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
	return live.hits.size()


func _bq_response(id: String,c: Node,foe: Fighter,live: Dictionary,limb: VoxelPart) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	var at := limb.global_position
	var effect := ""
	var proof := {}
	var part := String(limb.part_name)
	match id:
		"fire+illusion":
			if c.echoes.has(uid):
				var q: Dictionary = c.echoes[uid]
				if q.f==foe and is_instance_valid(q.image) and q.image.is_inside_tree() and q.end>c.age and q.has("ember") and c.embers.has(q.ember) and c._burning(q.ember) and q.offset.length()>0.1:
					at = q.image.global_position
					effect = "heat_double"
					proof = {"part":part,"remain_s":q.end-c.age,"offset_m":q.offset.length()}
		"illusion+fire":
			if n.get("contact")==limb and c.embers.any(func(e):return e.f==foe and c._burning(e)) and not c.exposed:
				for cell: Dictionary in c.beds:
					if cell.end>c.age and c.decoys.any(func(q):return q.end>c.age and q.at.distance_to(cell.at)>0.1):
						at = cell.at+UP*0.36
						effect = "false_fire"
						proof = {"part":part,"decoys":c.decoys.size(),"remain_s":cell.end-c.age}
						break
		"water+illusion":
			for image: Dictionary in c.images:
				if image.until>c.age and c.ponds.has(image.owner) and image.owner.left>0.0 and c.home.water_floor.wet_at(image.owner.at) and not c.home.water_floor.wet_at(image.at):
					at = image.at+UP*0.079
					effect = "false_floor"
					proof = {"part":part,"remain_s":image.until-c.age,"span_m":image.at.distance_to(image.owner.at)}
					break
		"illusion+water":
			if int(n.get("orbs",0))>=2 and float(live.get("mirror_travel",0.0))>0.13 and not c.cleared:
				for q: Dictionary in c.ponds:
					if q.left>0.0 and c.home.water_floor.wet_at(q.at):
						at = q.at+UP*0.09
						effect = "mirror_spring"
						proof = {"part":part,"orbs":n.orbs,"travel_m":live.mirror_travel,"remain_s":q.left}
						break
		"ice+illusion":
			if c.enrolled.has(uid) and c.enrolled[uid].f==foe:
				for patch: Dictionary in c.patches:
					if patch.end>c.age and not patch["clear"] and not patch.get("stream",{}).is_empty():
						at = patch.at+UP*0.09
						effect = "frost_mirage"
						proof = {"part":part,"remain_s":patch.end-c.age,"offset_m":c.shift}
						break
		"illusion+ice":
			if c.cuffs.has(uid):
				var q: Dictionary = c.cuffs[uid]
				if q.f==foe and is_instance_valid(q.p) and q.p.fighter==foe and n.get("lock")==q.p and q.p.get_meta(&"false_frost_lock",0)==c.get_instance_id() and q.end>c.age and q.p.frozen_until>VoxelPart.clock() and q.shells.has(q.p):
					at = q.p.global_position
					effect = "false_frost"
					proof = {"part":part,"locked":String(q.p.part_name),"shells":q.shells.size(),"remain_s":q.end-c.age}
	if effect!="" and at.is_finite():
		if not live.response:
			live.response = true
			live.effect_name = effect
			live.proof = proof
		live.focus_ap = at


# Wind lanes are volumes. Use the live volume and the same visibility and
# fighter samples as WindLane._meet, even between its debounced impacts.
func _rs_wind_span(c: Node,id: String) -> Dictionary:
	if c.held<0.0 or c.steady.is_empty() or c.retired:
		return {}
	var q: Dictionary = c.steady
	var a: Vector3 = q.from
	var b: Vector3 = a+q.dir*q.head
	var foe := m.wizard(1).f
	var hit := {}
	if is_instance_valid(foe) and c.valid_foe(foe) and is_instance_valid(foe.torso) and not foe.torso.missing:
		for point: Vector3 in c.meets_at(foe,q.from,q.dir,float(q.far)):
			if c.contains(q,point) and c.sees(q.from,point):
				hit = {"fighter":foe,"part":foe.torso}
				b = a+q.dir*(point-a).dot(q.dir)
				break
	if id=="illusion+air":
		if c.paths.size()!=4:
			return {}
		var paid: Dictionary = c.paths[c.chosen]
		if not paid.real or not paid.bend.is_equal_approx(a) or not c.sees(paid.a,a):
			return {}
		# The draw spans the approach to the real turn. Only the actual
		# outgoing leg, above, decides whether it contacts a fighter.
		b = a
		a = paid.a
	return {"from":a,"to":b,"hit":hit}


func _rs_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	if id in BS_FILM:
		_bs_stage(id,live)
	if live.take=="cross":
		live.mid = feet+Vector3.LEFT*(2.32 if id in ["earth+illusion","illusion+earth"] else 2.14)
		if id in ["telekinesis+illusion","illusion+telekinesis"]:
			# The hand can catch a forearm before the torso reaches it.
			# Start the entire stance outside the armed sweep.
			live.mid = feet+Vector3.LEFT*3.14


func _rs_slab(c: Node) -> bool:
	return c.awake and is_instance_valid(c.slab) and not c.slab.broken and c.slab.collision_layer!=0 and c.face_at.is_finite() and c.age<c.cap_at and is_instance_valid(c.claim) and not c.claim.done


func _rs_start(id: String,c: Node,live: Dictionary,cross: bool) -> bool:
	if id in BS_FILM:
		return _bs_start(id,c,live,cross)
	if cross:
		if id in ["earth+illusion","illusion+earth"]:
			return _rs_slab(c)
		return c.posts.size()>=3 and c.posts.all(func(x):return x.is_finite())
	match id:
		"air+illusion":
			return c.thrown.is_empty() and c.fronts.size()==1 and c.fronts[0].far>0.0 and not c.fronts[0].ring
		"illusion+air":
			return c.thrown.is_empty() and c.paths.size()==4 and c.paths[c.chosen].real and c.delay>0.0
		"earth+illusion","illusion+earth":
			return _vw_piece(c,live) and live.projectile.school=="earth" and live.projectile.mass_kg>0.0 and (c.heavy or c.flights.size()==3)
		"blades+illusion","illusion+blades":
			return _vw_piece(c,live) and live.projectile.school=="blades"
	return false


func _rs_ready(id: String,c: Node,live: Dictionary) -> bool:
	if id in BS_FILM:
		return _bs_ready(id,c,live)
	if id in ["earth+illusion","illusion+earth"]:
		return _rs_slab(c) and c.age>=float(c.cfg.windup_s)
	return c.age>=float(c.cfg.arm_s) and c.posts.size()>=3 and c.posts.all(func(x):return x.is_finite())


func _rs_front(id: String,c: Node) -> Vector3:
	if id in ["lightning+illusion","illusion+lightning"]:
		return _bs_front(c)
	if id=="air+illusion" and not c.fronts.is_empty():
		var wind: Dictionary = c.fronts[0]
		if wind.head>0.0:
			return wind.from+wind.dir*wind.head
	if id=="illusion+air" and c.paths.size()==4 and c.paths[c.chosen].real:
		var path: Dictionary = c.paths[c.chosen]
		if path.at.distance_to(path.a)>0.01:
			return path.at
	return Vector3.INF


func _rs_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	if id in BS_FILM:
		return _bs_contacts(id,foe,live,contacts)
	var uid := foe.get_instance_id()
	if live.hits.is_empty() or live.notes.get("paid_off")!=foe or live.notes.get("pressure")!=uid:
		return -1
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		match id:
			"earth+illusion","illusion+earth":
				if h.school!="earth" or h.kind!="blunt" or not h.has_meta(&"school_trial") or h.mass_kg<=0.0 or live.hits.size()!=1:
					return -1
				if live.take=="cross" and live.notes.get("gate")!=uid:
					return -1
			"air+illusion","illusion+air":
				if h.school!=id.get_slice("+",0) or h.kind!="blunt" or not live.notes.has("driven"):
					return -1
			"blades+illusion","illusion+blades":
				if h.school!="blades" or h.kind!="cut" or h.get_meta(&"illusion_edge",0)!=live.owner:
					return -1
			_:return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
	return live.hits.size()


func _rs_response(id: String,c: Node,foe: Fighter,live: Dictionary,limb: VoxelPart) -> void:
	if id in BS_FILM:
		_bs_response(id,c,foe,live,limb)
		return
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	var h: HitEvent = live.hits[0].event
	var at := limb.global_position
	var effect := ""
	var proof := {}
	var part := String(limb.part_name)
	match id:
		"earth+illusion":
			if c.echoes.has(uid) and n.has("abandoned"):
				var echo: Dictionary = c.echoes[uid]
				if echo.f==foe and is_instance_valid(echo.image) and echo.image.is_inside_tree() and echo.end>c.age:
					at = echo.image.global_position
					effect = "left_behind"
					proof = {"part":part,"mass_kg":h.mass_kg,"remain_s":echo.end-c.age}
		"illusion+earth":
			if _rs_slab(c) and n.get("solid")==c.slab.pid and not c.exposed and not c.origins.is_empty() and c.origins.any(func(p):return p.distance_to(c.face_at)>0.15):
				at = c.face_at+UP*c.dims.y*0.5
				effect = "false_cover"
				proof = {"part":part,"mass_kg":h.mass_kg,"images":c.origins.size(),"remain_s":c.cap_at-c.age}
		"air+illusion":
			if n.has("driven") and not c.revealed and not c.streamers.is_empty():
				for ribbon: Dictionary in c.streamers:
					if ribbon.end>c.age and ribbon.at.is_finite() and ribbon.at.distance_to(ribbon.a)>0.02:
						at = ribbon.at
						effect = "wind_chaff"
						proof = {"part":part,"images":c.streamers.size(),"drive":n.driven.length()}
						break
		"illusion+air":
			if n.has("driven") and n.has("moving_air") and not c.revealed and c.paths.size()==4 and c.paths[c.chosen].real:
				var path: Dictionary = c.paths[c.chosen]
				if path.width>0.0 and path.bend.is_finite() and (live.take not in ["wide","close"] or n.has("turned")):
					at = path.bend
					effect = "cross_gust"
					proof = {"part":part,"lanes":c.paths.size(),"drive":n.driven.length(),"width_m":path.width}
		"blades+illusion":
			for runner: Dictionary in c.runners:
				if runner.f==foe and runner.limb==limb and runner.travel>0.015 and runner.end>c.age and is_instance_valid(runner.image):
					at = runner.image.global_position
					effect = "fleeing_cut"
					proof = {"part":part,"travel_m":runner.travel,"remain_s":runner.end-c.age}
					break
		"illusion+blades":
			if n.has("cut") and h.get_meta(&"illusion_edge",0)==live.owner:
				if live.take in ["wide","close"] and n.has("fakes") and not c.phantoms.is_empty():
					effect = "feint"
					proof = {"part":part,"images":c.phantoms.size()}
				elif n.has("tone") and c.last_whistle>=0.0 and ((live.take=="ray" and not c.saw.is_empty()) or (live.take=="cross" and not c.posts.is_empty())):
					effect = "feint"
					proof = {"part":part,"whistle_s":c.last_whistle}
	if effect!="" and at.is_finite():
		if not live.response:
			live.response = true
			live.effect_name = effect
			live.proof = proof
		live.focus_ap = at


func _bs_chip(at: Vector3,kg: float) -> Breakable.Piece:
	var b := Breakable.Piece.new()
	var hull := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.23,0.22,0.25)
	hull.shape = box
	b.add_child(hull)
	var face := MeshInstance3D.new()
	var cut := BoxMesh.new()
	cut.size = box.size
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("98755a") if kg>2.0 else Color("e3c997")
	cut.material = stone
	face.mesh = cut
	b.add_child(face)
	b.mass = kg
	b.collision_layer = Breakable.LAYER_RUBBLE
	b.collision_mask = VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE|VoxelPart.LAYER_BODY
	b.freeze = true
	b.position = m.court.to_local(at)
	m.court.add_child(b)
	b.add_to_group(&"ammo")
	Breakable.pieces.append(b)
	return b


func _bs_stage(id: String,live: Dictionary) -> void:
	if id in ["telekinesis+illusion","illusion+telekinesis"]:
		var start: Vector3 = m.wizard(0).f.torso.global_position.slide(UP)
		live.boulder = _bs_chip(start+Vector3(2.02,0.42,0.19),4.1)
		live.pebble = _bs_chip(start+Vector3(2.29,0.36,0.82),0.81)
		live.boulder_id = live.boulder.get_instance_id()
		live.pebble_id = live.pebble.get_instance_id()
	elif id=="illusion+metal":
		live.iron_rod = m.wizard(1).held_wand()


func _bs_start(id: String,c: Node,live: Dictionary,cross: bool) -> bool:
	if cross:
		match id:
			"telekinesis+illusion","illusion+telekinesis":
				return c.stand.is_finite() and not c.done and c.held_item.get("uid")==live.boulder_id and is_instance_valid(c.barrier) and c.barrier.collision_layer!=0
			"lightning+illusion","illusion+lightning":
				return c.posts.size()>=3 and c.posts.all(func(p):return p.is_finite())
			"metal+illusion","illusion+metal":
				return c.marks.size()>=3 and c.marks.all(func(p):return p.at.is_finite() and p.due>c.age)
		return false
	match id:
		"telekinesis+illusion","illusion+telekinesis":
			return _vw_piece(c,live) and c.load_id==live.boulder_id and c.grips.has(live.projectile.id) and live.projectile.school=="telekinesis" and is_equal_approx(live.projectile.mass_kg,live.boulder.mass)
		"lightning+illusion":
			# The ordinary bolt has already spent its queue in tick one.
			# Observe the actual route back to the original wand tip and
			# require the same receiver again in the paid hit callback.
			if not c.thrown.is_empty() or not c.due.is_empty() or c.ev!=live.receipt or c.cast_id!=live.wanted or c.arcs.is_empty():
				return false
			var lead: Dictionary = c.arcs[0]
			var target: VoxelPart = c.told.get("entry")
			if not is_instance_valid(target) or target.fighter!=m.wizard(1).f or not lead.a.is_equal_approx(c.ev.tip) or lead.born>c.age or c.age-lead.born>=c.cfg.arc_s:
				return false
			live.arc_m = lead.a.distance_to(lead.b)
			live.arc_at = float(lead.born)
			return live.arc_m>0.53
		"illusion+lightning":
			return c.thrown.is_empty() and c.due.size()==1 and c.due[0].a.distance_to(c.due[0].b)>0.53
		"metal+illusion","illusion+metal":
			return _vw_piece(c,live) and live.projectile.school=="metal" and live.projectile.mass_kg>0.0
	return false


func _bs_ready(id: String,c: Node,live: Dictionary) -> bool:
	if id in ["telekinesis+illusion","illusion+telekinesis"]:
		return c.age>=float(c.cfg.windup_s) and _bs_start(id,c,live,true)
	if id in ["metal+illusion","illusion+metal"]:
		return c.age>=float(c.cfg.arm_s) and c.fields.any(func(p):return p.at.is_finite() and p.end>c.age)
	return c.age>=float(c.cfg.arm_s) and _bs_start(id,c,live,true)


func _bs_front(c: Node) -> Vector3:
	for arc: Dictionary in c.arcs:
		if arc.a.is_finite() and arc.b.is_finite() and arc.a.distance_to(arc.b)>0.53:
			return arc.a.lerp(arc.b,0.73)
	return Vector3.INF


func _bs_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if live.hits.is_empty() or n.get("paid_off")!=foe or n.get("pressure")!=uid:
		return -1
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		match id:
			"telekinesis+illusion","illusion+telekinesis":
				if h.school!="telekinesis" or h.kind!="blunt" or n.get("hand")!=live.hits[i].limb or n.get("gripped")!=live.boulder_id or not is_equal_approx(h.mass_kg,4.1) or live.hits.size()!=1:
					return -1
			"lightning+illusion","illusion+lightning":
				if h.school!="lightning" or h.kind!="burn" or h.charge_e<=0.0 or h.get_meta(&"current_link",true) or n.get("entry")!=live.hits[0].limb:
					return -1
				if live.take=="cross" and not n.has("post"):
					return -1
			"metal+illusion","illusion+metal":
				if h.school!=id.get_slice("+",0) or h.kind!="blunt" or not h.has_meta(&"school_trial"):
					return -1
			_:return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
	return live.hits.size()


func _bs_response(id: String,c: Node,foe: Fighter,live: Dictionary,limb: VoxelPart) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	var h: HitEvent = live.hits[0].event
	var at := limb.global_position
	var effect := ""
	var proof := {}
	var part := String(limb.part_name)
	match id:
		"telekinesis+illusion","illusion+telekinesis":
			if c.load_id!=live.boulder_id or n.get("hand")!=limb or c.marks.is_empty() or not is_equal_approx(4.1,h.mass_kg) or not is_instance_valid(live.pebble) or not live.pebble.is_in_group(&"ammo"):
				return
			at = c.marks[0].at
			if id=="telekinesis+illusion" and n.get("borrowed")==live.pebble_id:
				effect = "false_weight"
				proof = {"part":part,"mass_kg":h.mass_kg,"borrowed_kg":live.pebble.mass}
			elif id=="illusion+telekinesis" and n.get("silent")==3 and live.get("volley_seen",false):
				effect = "phantom_volley"
				proof = {"part":part,"mass_kg":h.mass_kg,"images":3}
		"lightning+illusion":
			for link: Dictionary in c.lattice:
				if link.until>c.age and not c.exposed and link.a.distance_to(link.b)>0.03:
					at = link.a.lerp(link.b,0.83)
					effect = "false_current"
					proof = {"part":part,"charge":h.charge_e,"span_m":link.a.distance_to(link.b)}
					if live.take in ["wide","close"] and live.has("arc_m"):
						proof["arc_m"] = live.arc_m
						proof["arc_at"] = live.arc_at
					break
		"illusion+lightning":
			if n.get("feints")==3 and live.get("feint_seen",false) and c.limped.has(uid) and not c.exposed and (n.has("direct") or n.has("detour")):
				for arc: Dictionary in c.arcs:
					if arc.a.is_finite() and arc.b.is_finite() and c.age-arc.born<c.cfg.arc_s:
						at = arc.b
						effect = "late_arc"
						proof = {"part":part,"charge":h.charge_e,"delay_s":float(live.at.pressure)-float(live.first_feint)}
						break
		"metal+illusion":
			for pin: Dictionary in c.changes.values():
				if pin.f==foe and pin.p==limb and not pin.shown and pin.weight>0.0 and pin.piece!=null and pin.piece.cast==c.cast_id and pin.piece.owner_id==live.owner and pin.piece in m.court.solid.lodged_on(foe) and not pin.false_pins.is_empty():
					at = m.court.solid.world_xform(pin.piece).origin
					effect = "listing_shot"
					proof = {"part":part,"loaded_kg":pin.weight,"images":pin.false_pins.size()}
					break
		"illusion+metal":
			var q: Dictionary = c.hands.get(uid,{})
			if not q.is_empty() and q.f==foe and q.h==h and q.paid and q.lost and q.w==live.iron_rod and n.get("lost")==q.w and q.w.holder==null and is_instance_valid(q.image) and q.image.multimesh==q.w.mm and q.image.is_visible_in_tree() and q.end>c.age:
				at = q.image.global_position
				effect = "hollow_wand"
				proof = {"part":part,"wand":q.w.get_instance_id(),"remain_s":q.end-c.age}
	if effect!="" and at.is_finite():
		if not live.response:
			live.response = true
			live.effect_name = effect
			live.proof = proof
		live.focus_ap = at


func _tu_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	if live.take=="cross":
		live.mid = feet+Vector3.LEFT*(3.12 if id=="sound+water" else 2.39)


func _tu_wall(id: String,c: Node) -> bool:
	match id:
		"telekinesis+sound","sound+telekinesis","blades+sound":
			return c.posts.size()>=3 and c.posts.all(func(x):return x.is_finite())
		"earth+sound":
			return _rs_slab(c)
		"fire+sound","sound+fire","sound+earth","air+sound","sound+air","sound+blades":
			return c.sites.size()>=3 and c.sites.all(func(q):return q.at.is_finite() and q.r>0.0 and q.end>c.age)
		"sound+water":
			return c.waves.size()==1 and c.waves[0].origin.is_finite() and not c.waves[0].ring and c.waves[0].speed>0.0 and c.waves[0].travel<c.waves[0].length
		"water+sound":
			return c.posts.size()>=3 and c.posts.all(func(x):return x.is_finite()) and not c.ponds.is_empty()
	return false


func _tu_start(id: String,c: Node,live: Dictionary,cross: bool) -> bool:
	if cross:
		return _tu_wall(id,c)
	if id in BU_FILM:
		return _bu_start(id,c,live)
	match id:
		"sound+fire","sound+earth":
			return c.thrown.is_empty() and c.fronts.size()==1 and c.fronts[0].reach>0.0 and not c.fronts[0].ring
		"sound+water":
			return c.thrown.is_empty() and c.waves.size()==1 and c.waves[0].length>0.0 and not c.waves[0].ring
		"earth+sound","water+sound","fire+sound":
			return _vw_piece(c,live) and live.projectile.school==id.get_slice("+",0)
	return false


func _tu_ready(id: String,c: Node,live: Dictionary) -> bool:
	return c.age>=float(live.alarm) and _tu_wall(id,c)


func _tu_front(id: String,c: Node) -> Vector3:
	if id in BU_FILM:
		return _bu_front(id,c)
	if id=="sound+water" and not c.waves.is_empty() and c.waves[0].travel>0.0:
		return c.waves[0].at
	if id in ["sound+fire","sound+earth"] and not c.fronts.is_empty() and c.fronts[0].radius>0.0:
		return c.fronts[0].at
	return Vector3.INF


func _tu_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	if id in BU_FILM:
		return _bu_contacts(id,foe,live,contacts)
	var uid := foe.get_instance_id()
	if live.hits.is_empty() or live.notes.get("paid_off")!=foe or live.notes.get("pressure")!=uid:
		return -1
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		if h.kind!="blunt" or (h.school!="water" and not h.has_meta(&"school_trial")):
			return -1
		if h.school!=id.get_slice("+",0):
			if id=="water+sound" and h.school=="sound":
				if live.notes.get("soles")!=live.hits[i].limb:
					return -1
			elif id=="sound+earth" and h.school=="earth":
				if live.notes.get("jolt")!=uid:
					return -1
			else:
				return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
	return live.hits.size()


func _tu_response(id: String,c: Node,foe: Fighter,live: Dictionary,limb: VoxelPart) -> void:
	if id in BU_FILM:
		_bu_response(id,c,foe,live,limb)
		return
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	var h: HitEvent = live.hits[0].event
	var at := limb.global_position
	var effect := ""
	var proof := {}
	var part := String(limb.part_name)
	match id:
		"fire+sound","sound+fire":
			if n.get("lit")==uid and n.get("staggered")==uid and c.controlled.has(uid) and foe.stagger>0.0 and n.has("facing"):
				if (id=="fire+sound" and c.protected.has(limb.get_instance_id())) or (id=="sound+fire" and n.has("rolling")):
					effect = "thunderclap" if id=="fire+sound" else "fire_front"
					proof = {"part":part,"stagger_s":foe.stagger}
		"water+sound":
			if c.sounded and n.has("clap") and n.get("drenched")==uid and n.has("washed") and not c.rings.is_empty():
				var ring: Dictionary = c.rings[0]
				at = ring.a
				effect = "water_hammer"
				proof = {"part":part,"ring_m":ring.r,"rings":c.rings.size(),"clap_s":ring.birth}
		"sound+water":
			if n.get("soaked")==limb and c.damp.get(uid)==limb and not c.clouds.is_empty():
				effect = "fogbank"
				proof = {"part":part,"clouds":c.clouds.size(),"fronts":c.heard}
		"earth+sound":
			if c.passed.has(uid) and n.has("quake") and h.mass_kg>0.0 and not c.waves.is_empty():
				var wave: Dictionary = c.waves[0]
				at = wave.a+UP*0.11
				effect = "tremor"
				proof = {"part":part,"mass_kg":h.mass_kg,"radius_m":wave.r}
		"sound+earth":
			if n.has("stone") and n.has("rolling") and n.get("staggered")==uid and foe.stagger>0.0 and not c.tracks.is_empty():
				var track: Dictionary = c.tracks[0]
				effect = "ground_wave"
				proof = {"part":part,"stagger_s":foe.stagger,"travel_m":track.now}
	if effect!="" and at.is_finite():
		if not live.response:
			live.response = true
			live.effect_name = effect
			live.proof = proof
		live.focus_ap = at


func _bu_start(id: String,c: Node,live: Dictionary) -> bool:
	match id:
		"air+sound":
			return c.thrown.is_empty() and c.strokes.size()==1 and c.strokes[0].a.is_equal_approx(c.ev.tip) and c.strokes[0].reach>0.0
		"sound+air","sound+blades":
			return c.thrown.is_empty() and c.fronts.size()==1 and c.fronts[0].reach>0.0 and not c.fronts[0].ring
		"telekinesis+sound":
			if not c.thrown.is_empty():
				return false
			if c.pending.size()==1:
				return c.pending[0].reach>0.0 and c.pending[0].tick<=c.age
			return c.claps.size()==1 and c.claps[0].sides.size()==2 and c.claps[0].arrive>c.age
		"sound+telekinesis":
			return c.thrown.is_empty() and c.fronts.size()==1 and c.fronts[0]["max"]>0.0 and not c.fronts[0].fan
		"blades+sound":
			return _vw_piece(c,live) and live.projectile.school=="blades" and live.projectile.has_meta(&"last_sung")
	return false


func _bu_front(id: String,c: Node) -> Vector3:
	if id=="air+sound" and not c.strokes.is_empty():
		var q: Dictionary = c.strokes[0]
		var u := (float(c.age)-float(q.born))/float(c.cfg.release_s)
		if u>0.0 and u<1.0:
			return q.a+q.d*float(q.reach)*u
	if id=="telekinesis+sound" and not c.claps.is_empty():
		var side: Dictionary = c.claps[0].sides[0]
		if side.at.distance_to(side.a)>0.01:
			return side.at+side.d*0.18
	if id=="sound+telekinesis" and not c.fronts.is_empty() and c.fronts[0].head>0.0:
		return c.fronts[0].at
	if id in ["sound+air","sound+blades"] and not c.fronts.is_empty() and c.fronts[0].radius>0.0:
		return c.fronts[0].at
	return Vector3.INF


func _bu_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	var uid := foe.get_instance_id()
	if live.hits.is_empty() or live.notes.get("paid_off")!=foe or live.notes.get("pressure")!=uid:
		return -1
	if id=="telekinesis+sound" and live.hits.size()%2!=0:
		return -1
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var cut := id in ["blades+sound","sound+blades"]
		if h.kind!=("cut" if cut else "blunt") or h.school!=id.get_slice("+",0):
			return -1
		if id!="blades+sound" and not h.has_meta(&"school_trial"):
			return -1
		if id=="telekinesis+sound":
			if h.get_meta(&"clap_side",-1)!=i%2:
				return -1
			contacts[i].face = i%2
			if i%2==1:
				var left: HitEvent = live.hits[i-1].event
				if live.hits[i-1].limb!=live.hits[i].limb or not is_equal_approx(left.momentum(),h.momentum()) or h.point.distance_to(left.point)<=0.05:
					return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
	return live.hits.size()


func _bu_response(id: String,c: Node,foe: Fighter,live: Dictionary,limb: VoxelPart) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	var h: HitEvent = live.hits[0].event
	var at := limb.global_position
	var effect := ""
	var proof := {}
	var part := String(limb.part_name)
	match id:
		"air+sound":
			if live.take=="cross" and n.has("clap") and not c.arcs.is_empty():
				var arc: Dictionary = c.arcs[0]
				at = arc.at
				effect = "thin_boom"
				proof = {"part":part,"pulse_m":arc.r}
			elif live.take!="cross" and not c.strokes.is_empty():
				var q: Dictionary = c.strokes[0]
				if c._inside_fan(q.a,q.d,h.point,float(q.reach),float(q.angle)) and c._open(q.a,h.point):
					effect = "thin_boom"
					proof = {"part":part,"reach_m":q.reach,"distance_m":q.a.distance_to(h.point)}
		"sound+air":
			if n.get("released_brace")==uid and n.has("first") and n.has("second") and n.has("gust_speed") and not c.sails.is_empty():
				var sail: Dictionary = c.sails[0]
				if is_equal_approx(float(sail.born),float(n.second)) and n.second>n.first:
					at = sail.at
					effect = "brace_break"
					proof = {"part":part,"delay_s":n.second-n.first,"gust_mps":n.gust_speed}
		"telekinesis+sound":
			if live.hits.size()>=2 and n.get("clapped")==limb and n.has("daze_s") and not c.echoes.is_empty():
				var echo: Dictionary = c.echoes[0]
				at = echo.at
				effect = "clapstones"
				proof = {"part":part,"daze_s":n.daze_s,"clap_s":echo.born}
		"sound+telekinesis":
			if n.get("grip")==limb and c.grips.has(uid):
				var grip: Dictionary = c.grips[uid]
				if grip.f==foe and grip.p==limb and grip.until>c.age and foe.get_meta(grip.tag,null)==c:
					effect = "tremor_hand"
					proof = {"part":part,"remain_s":grip.until-c.age}
		"blades+sound":
			if n.get("flinch")==uid and n.get("concussion")==uid and c.heard.has(uid) and c.knocked.has(uid) and foe.stagger>0.0 and n.has("cut"):
				if live.take=="cross" and not live.has("siren_post"):
					# The held note starts before the edge. Link the paid cut
					# to a real post while its receiver is still staggering.
					for foot: Vector3 in c.posts:
						if c.flat_gap(foe,foot)<=float(c.cfg.wall_half_m) and (h.point-foot).slide(UP).length()<=float(c.cfg.wall_half_m)+0.02 and c.sees(foot+UP*1.54,limb.global_position):
							live.siren_post = foot
							live.siren_stagger = foe.stagger
							break
				if live.take!="cross":
					effect = "siren"
					proof = {"part":part,"stagger_s":foe.stagger}
			if live.has("siren_post") and not c.damped and c.posts.has(live.siren_post):
				# Observe only the still-rendered sound rings on the very
				# post struck, never the old flinch flag after it expires.
				var peak: Vector3 = live.siren_post+UP*1.54
				for wake: Dictionary in c.wakes:
					if not peak.is_equal_approx(wake.a) or c.age-float(wake.born)>=0.213 or float(wake.born)<float(live.at.flinch):
						continue
					var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(limb.global_position,live.siren_post+UP*0.31,peak)
					var skin: Vector3 = limb.to_global(limb.to_local(nearest).clamp(-limb.half_ext,limb.half_ext))
					var gap: float = nearest.distance_to(skin)
					if gap>Tuning.f("combo.siren.path_m") or not c.sees(nearest,skin):
						continue
					at = peak
					effect = "siren"
					proof = {"part":part,"stagger_s":live.siren_stagger,"ring_m":gap,"ring_s":0.213-(c.age-float(wake.born))}
					break
		"sound+blades":
			if n.get("scratch")==limb and n.get("staggered")==uid and foe.stagger>0.0 and h.has_meta(&"depth_k") and not h.can_sever:
				effect = "sawtooth"
				proof = {"part":part,"depth_k":h.get_meta(&"depth_k"),"stagger_s":foe.stagger}
	if effect!="" and at.is_finite():
		if not live.response:
			live.response = true
			live.effect_name = effect
			live.proof = proof
		live.focus_ap = at


# Seed the room before dealing. No card or spec is rewritten by the camera.
const BV_PLAYS := {
	"fire+chaos":"fire+sound","chaos+fire":"necromancy+fire",
	"ice+chaos":"ice+telekinesis","chaos+ice":"beasts+ice",
	"water+chaos":"water+sound","chaos+water":"beasts+water",
	"earth+chaos":"earth+metal","chaos+earth":"metal+earth",
	"telekinesis+chaos":"telekinesis+ice","chaos+telekinesis":"metal+telekinesis",
	"air+chaos":"air+sound","chaos+air":"sound+air"
}
const BVFlame := preload("res://scripts/duel/pairs/fire_lots.gd")
const BVFrost := preload("res://scripts/duel/pairs/frost_lots.gd")
const BVTide := preload("res://scripts/duel/pairs/tide_lots.gd")


func _deals_seed(id: String) -> int:
	if id in BW_FILM:
		return _bw_seed(id)
	var probe := Pairs.new()
	var serial: int = probe.serial+1
	probe.free()
	var first := id.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[id].tuning)
	var desired: String = BV_PLAYS[id]
	var pools := []
	for form: String in ["bolt","beam","wall"]:
		if id.contains("fire"):
			for wood: bool in [false,true]:
				var choices := BVFlame.pool(Pairs.table(),form,first,wood)
				if not pools.has(choices):
					pools.append(choices)
		elif id.contains("ice"):
			var options := BVFrost.pool(Pairs.table(),form,first)
			if not pools.has(options):
				pools.append(options)
		else:
			pools.append({"weights":BVTide.choices(Pairs.table(),form,first),"form":form})
	for seed_id: int in range(1,8193):
		var matched := true
		for pool: Variant in pools:
			var card: Dictionary
			if id.contains("fire"):
				card = BVFlame.draw(pool,cfg,serial,seed_id,first)
			elif id.contains("ice"):
				card = BVFrost.draw(pool,serial,seed_id,first,float(cfg.tell))
			else:
				card = BVTide.draw(pool.weights,serial,seed_id,first,pool.form).tickets[0]
			if card.get("order","")!=desired:
				matched = false
				break
		if matched:
			return seed_id
	return -1


func _deals_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	var key: String = BV_PLAYS[id]
	if key in BOTH_FILM:
		_bb_stage(key,foe,live)
		return
	foe.set_armor_pieces([])
	if live.take=="cross":
		# A full stride before the forward sleeve enters the grab radius.
		if key=="metal+telekinesis":
			live.mid = feet+Vector3.LEFT*2.54
			return
		live.mid = feet+Vector3.LEFT*(1.84 if key=="ice+telekinesis" else 2.01)


func _deals_wall(key: String,inner: Node) -> bool:
	if key=="necromancy+fire":
		return inner.ribs.size()>=3 and inner.ribs.all(func(q):return q.at.is_finite() and q.hot and q.end>inner.age)
	if key=="ice+telekinesis":
		return inner.panels.size()>=3 and inner.panels.all(func(q):return is_instance_valid(q.body) and q.body.is_inside_tree() and q.body.collision_layer!=0)
	return _bw_wall(key,inner)


func _deals_roll(id: String,c: Node,live: Dictionary) -> void:
	if id in BW_FILM:
		_bw_roll(id,c,live)
		return
	var key: String = BV_PLAYS[id]
	var inner := _au_body(c)
	if not is_instance_valid(inner) or c.plays.size()!=1 or c.plays[0]!=inner or c.roll_ids!=[key] or c.settled!=key:
		return
	if inner.spec.subject+"+"+inner.spec.payload!=key or inner.spec.form!=c.spec.form or inner.trial_id!=c.trial_id:
		return
	var tag: StringName = BVFlame.TICKET if id.contains("fire") else (BVFrost.TICKET if id.contains("ice") else BVTide.TICKET)
	var paid: Dictionary = c.spec.get_meta(tag,{})
	if paid.is_empty() or paid!=c.ticket or paid.origin!=id or paid.form!=c.spec.form or paid.serial!=c.cast_id or paid.tickets.size()!=1 or paid.tickets[0].order!=key:
		return
	var seed_id: int = c.home.room.seed_of()
	var first := id.begins_with("chaos+")
	var expected: Dictionary
	if id.contains("fire"):
		var pool := BVFlame.pool(Pairs.table(),c.spec.form,first,int(paid.stock)>0)
		if BVFlame.draw(pool,c.cfg,c.cast_id,seed_id,first)!=paid.tickets[0] or paid.count!=pool.size() or paid.price!=BVFlame.tariff(key,first):
			return
	elif id.contains("ice"):
		expected = BVFrost.deal(c.home,c.spec,c.cast_id)
		if expected!=paid:
			return
	elif BVTide.deal(c.home,c.spec,c.cast_id)!=paid:
		return
	if c.spec.mana_cost<=0.0 or paid.price.total<=0.0:
		return
	live.roll_owner = inner.get_instance_id()
	live.rolled = key
	live.roll_paid = {"roll":key,"tickets":1,"pool":paid.count,"stock":paid.stock,"mana":c.spec.mana_cost,"price":paid.price.total,"seed":seed_id}
	if live.take=="ray":
		live.launched = c.spec.form=="beam" and inner.thrown.is_empty() and _ap_jet(c,live)
		inner.tree_exiting.connect(func() -> void:
			if live.hold.released and inner.held<0.0 and _film_stream(inner).is_empty():
				live.hold.stopped = true)
	elif key in BOTH_FILM:
		var owner: int = live.owner
		live.owner = live.roll_owner
		_bb_launch(key,inner,live)
		live.owner = owner
	elif live.take=="cross":
		live.alarm = float(inner.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = inner.spec.form=="wall" and inner.thrown.is_empty() and inner.struck.is_empty() and inner.age<live.alarm and _deals_wall(key,inner)
	elif c.spec.form=="bolt" and _vw_piece(inner,live):
		var p: SolidPieces.Piece = live.projectile
		live.launched = (key=="necromancy+fire" and p.school=="chaos" and p.get_meta(&"grave_body","")=="necromancy") or (key=="ice+telekinesis" and p.school=="ice" and p.kind=="stab")


func _deals_front(id: String,c: Node) -> Vector3:
	var inner := _au_body(c)
	var key: String = BV_PLAYS[id]
	if is_instance_valid(inner) and key in BB_FRONTS and c.settled==key:
		return _bb_front(key,inner)
	return Vector3.INF


func _deals_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	if not live.has("rolled") and live.take in ["wide","close"]:
		if id=="telekinesis+chaos" and live.notes.has("painted") and not c.lifting and c.age>=c.cfg.lift_s:
			_bw_roll(id,c,live)
		if id=="air+chaos" and live.notes.has("leading_edge") and not c.showing and c.age>=c.cfg.show_s:
			_bw_roll(id,c,live)
	if not live.has("rolled") and id=="chaos+ice" and live.take in ["wide","close"] and live.notes.has("windup") and not c.waiting and c.age>=c.cfg.lag_s:
		_deals_roll(id,c,live)
	var inner := _au_body(c)
	if not is_instance_valid(inner) or not live.has("rolled") or inner.get_instance_id()!=live.roll_owner or c.settled!=live.rolled:
		return
	if live.take=="ray" and live.get("observe_hold",true):
		_au_tick(c,foe,live)
	var key: String = live.rolled
	var owner: int = live.owner
	live.owner = live.roll_owner
	if key in BOTH_FILM:
		_bb_frame(key,inner,foe,live)
	else:
		_deals_effect(key,c,inner,foe,live)
	live.owner = owner
	if live.response:
		live.proof.merge(live.roll_paid)


func _deals_effect(key: String,c: Node,inner: Node,foe: Fighter,live: Dictionary) -> void:
	var n: Dictionary = live.notes
	if live.take=="cross" and live.launched and not live.has("clear") and inner.age>=maxf(float(live.alarm),0.79) and _deals_wall(key,inner):
		live.entry = true
		live.clear = live.hits.is_empty() and inner.struck.is_empty() and not n.has("pressure")
		if live.clear:
			_step_in_until = clock+roundi(HZ*1.05)
	if live.hits.is_empty() or inner.retired or not foe.alive or n.get("pressure")!=foe.get_instance_id() or n.get("paid_off")!=foe:
		return
	var hit: Dictionary = live.hits[0]
	var p: VoxelPart = hit.limb
	if not hit.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	if live.aq in BW_FILM:
		_bw_response(key,c,inner,foe,live,p)
		return
	var part := String(p.part_name)
	if key=="necromancy+fire":
		var mark: Dictionary = c.victims.get(foe.get_instance_id(),{})
		if n.get("ember")==p and mark.get("f")==foe and mark.until>c.age and (Fire.is_burning(foe) or ClothLayer.burning(foe)):
			live.focus_ap = p.global_position
			if not live.response:
				live.response = true
				live.effect_name = "emberhold"
				live.proof = {"part":part,"brand_s":mark.until-c.age}
	if key=="ice+telekinesis" and n.get("lodged")==part:
		for seal: RefCounted in inner.seals:
			if seal.f==foe and seal.part==p and not seal.done and p.get_meta(&"ice_rivet_owner",0)==seal.get_instance_id():
				live.focus_ap = p.to_global(seal.local)
				if not live.response:
					live.response = true
					live.effect_name = "rivet"
					live.proof = {"part":part,"pins":seal.pins}
				break


func _deals_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	if id in BW_FILM:
		return _bw_contacts(id,foe,live,contacts)
	var n: Dictionary = live.notes
	var key: String = BV_PLAYS[id]
	if live.get("rolled","")!=key or n.get("rolled")!=key or n.get("orders")!=[key] or n.get("paid_orders",0)!=1:
		return -1
	if live.hits.is_empty() or n.get("paid_off")!=foe or n.get("pressure")!=foe.get_instance_id():
		return -1
	if key in BOTH_FILM:
		return _bb_contacts(key,foe,live,contacts)
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		if h.school!=key.get_slice("+",0):
			return -1
		if key=="necromancy+fire" and (h.kind!="blunt" or not h.has_meta(&"school_trial")):
			return -1
		if key=="ice+telekinesis" and (h.kind!="stab" or h.get_meta(&"rivet",0)!=live.wanted):
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
	return live.hits.size()


const BWRock := preload("res://scripts/duel/pairs/earth_lots.gd")
const BWHand := preload("res://scripts/duel/pairs/grip_lots.gd")
const BWGust := preload("res://scripts/duel/pairs/gust_lots.gd")


func _bw_seed(id: String) -> int:
	var probe := Pairs.new()
	var serial: int = probe.serial+1
	probe.free()
	var first := id.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[id].tuning)
	var desired: String = BV_PLAYS[id]
	var pools := []
	for form: String in ["bolt","beam","wall"]:
		if id.contains("earth"):
			for stock: bool in [false,true]:
				var choices := BWRock.pool(Pairs.table(),form,first,stock)
				if not pools.has(choices):
					pools.append(choices)
		elif id.contains("telekinesis"):
			var options := BWHand.pool(Pairs.table(),form,first)
			if not pools.has(options):
				pools.append(options)
		else:
			for backstop: bool in [false,true]:
				var weights := BWGust.choices(Pairs.table(),form,first,backstop)
				pools.append({"weights":weights,"form":form})
	for seed_id: int in range(1,8193):
		var matched := true
		for pool: Variant in pools:
			var card: Dictionary
			if id.contains("earth"):
				card = BWRock.draw(pool,cfg,serial,seed_id,first)
			elif id.contains("telekinesis"):
				card = BWHand.draw(pool,serial,seed_id,first,float(cfg.tell))
			else:
				card = BWGust.draw(pool.weights,serial,seed_id,first,pool.form).tickets[0]
			if card.get("order","")!=desired:
				matched = false
				break
		if matched:
			return seed_id
	return -1


func _bw_wall(key: String,inner: Node) -> bool:
	match key:
		"earth+metal":
			return inner.anvils.size()>=3 and inner.anvils.all(func(q):return q.at.is_finite() and q.popped<0.0 and q.h>0.0)
		"metal+earth":
			return inner.rack.size()>=3 and inner.rack.all(func(q):return q.at.is_finite() and q.foot.is_finite() and q.whole)
		"telekinesis+ice":
			return inner.palms.size()>=3 and inner.palms.all(func(q):return q.at.is_finite() and q.r>0.0)
		"metal+telekinesis":
			return inner.posts.size()>=3 and inner.posts.all(func(q):return q.is_finite())
	return false


func _bw_roll(id: String,c: Node,live: Dictionary) -> void:
	var key: String = BV_PLAYS[id]
	var inner := _au_body(c)
	if not is_instance_valid(inner) or c.settled!=key or c.cast_id!=live.wanted or inner.cast_id!=c.cast_id:
		return
	if id=="chaos+telekinesis":
		if inner!=c or c.body_id!="metal":
			return
	else:
		if c.plays.size()!=1 or c.plays[0]!=inner or c.roll_ids!=[key]:
			return
		if inner.spec.subject+"+"+inner.spec.payload!=key or inner.spec.form!=c.spec.form or inner.trial_id!=c.trial_id:
			return
	var tag: StringName = BWRock.TICKET if id.contains("earth") else (BWHand.TICKET if id.contains("telekinesis") else BWGust.TICKET)
	var paid: Dictionary = c.spec.get_meta(tag,{})
	if paid.is_empty() or paid!=c.ticket or paid.origin!=id or paid.form!=c.spec.form or paid.serial!=c.cast_id or paid.tickets.size()!=1 or paid.tickets[0].order!=key:
		return
	var seed_id: int = c.home.room.seed_of()
	var first := id.begins_with("chaos+")
	if id.contains("earth"):
		var choices := BWRock.pool(Pairs.table(),c.spec.form,first,int(paid.stock)>0)
		if BWRock.draw(choices,c.cfg,c.cast_id,seed_id,first)!=paid.tickets[0] or paid.count!=choices.size() or paid.price!=BWRock.tariff(key,first):
			return
	elif id.contains("telekinesis"):
		if BWHand.deal(c.home,c.spec,c.cast_id)!=paid:
			return
	else:
		var shot: Dictionary = paid.tickets[0]
		var weights := BWGust.choices(Pairs.table(),c.spec.form,first,shot.wall)
		var picked := BWGust.draw(weights,c.cast_id,seed_id,first,c.spec.form)
		if paid.roll_seed!=seed_id or paid.price!=picked.price or paid.count!=weights.size() or picked.tickets[0].order!=key or picked.tickets[0].id!=shot.id or picked.tickets[0].hint!=shot.hint:
			return
	if c.spec.mana_cost<=0.0 or paid.price.total<=0.0:
		return
	live.roll_owner = inner.get_instance_id()
	live.rolled = key
	live.roll_paid = {"roll":key,"tickets":1,"pool":paid.count,"stock":paid.stock,"mana":c.spec.mana_cost,"price":paid.price.total,"seed":seed_id}
	if live.take=="ray":
		live.launched = c.spec.form=="beam" and inner.thrown.is_empty() and _ap_jet(c,live)
		inner.tree_exiting.connect(func() -> void:
			if live.hold.released and inner.held<0.0 and _film_stream(inner).is_empty():
				live.hold.stopped = true)
	elif key in BOTH_FILM:
		var owner: int = live.owner
		live.owner = live.roll_owner
		_bb_launch(key,inner,live)
		live.owner = owner
	elif live.take=="cross":
		live.alarm = float(inner.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = inner.spec.form=="wall" and inner.thrown.is_empty() and inner.struck.is_empty() and inner.age<live.alarm and _bw_wall(key,inner)
	elif c.spec.form=="bolt" and _vw_piece(inner,live):
		var p: SolidPieces.Piece = live.projectile
		match key:
			"earth+metal":
				live.launched = p.school=="earth"
			"metal+earth":
				live.launched = p.school=="chaos" and p.get_meta(&"grave_body","")=="metal"
			"telekinesis+ice":
				live.launched = p.school=="telekinesis"
			"metal+telekinesis":
				live.launched = p.school=="chaos" and p.get_meta(&"grip_body","")=="metal" and p.kind=="blunt"


func _bw_response(key: String,c: Node,inner: Node,foe: Fighter,live: Dictionary,p: VoxelPart) -> void:
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	var proof := {"part":String(p.part_name)}
	var effect := ""
	if key in ["earth+metal","metal+earth"]:
		var material := "metal" if key=="earth+metal" else "earth"
		if c.residue!=material or n.get("residue")!=material or n.get("stones",0)<1:
			return
		var rubble := 0
		for q: Dictionary in c.fallen:
			var stone: SolidPieces.Piece = q.piece
			if is_instance_valid(stone) and stone.cast==c.cast_id and stone.get_meta(&"rubble_die",0)==c.cast_id and stone.school==material and stone.state==SolidPieces.LOOSE:
				rubble += 1
		if rubble<=0:
			return
		proof.stones = rubble
		if key=="earth+metal" and n.get("plain")==p:
			effect = "dent"
		if key=="metal+earth" and n.get("intact")==p:
			for core: Dictionary in inner.cores:
				if core.f==foe and core.whole and core.seated and core.on.holds() and core.until_s>inner.age and core.p.fighter==foe and n.get("lodged")==core.p:
					proof.load_kg = core.kg
					effect = "ore"
					break
	elif key=="telekinesis+ice" and n.get("turning")==p:
		for pose: Dictionary in inner.poses:
			if pose.f==foe and pose.limbs[0]==p and pose.turn>0.0 and pose.secs>0.0 and pose.reverse==(live.take!="cross"):
				proof.turn = pose.turn
				proof.lock_s = pose.secs
				effect = "cold_twist"
				break
	elif key=="metal+telekinesis" and n.get("body")=="metal" and n.get("caught_hem")==uid and n.get("towed")==uid:
		for grip: Dictionary in c.grips:
			if grip.f==foe and grip.id=="metal" and grip.end>c.age:
				proof.pull_s = grip.end-c.age
				effect = "hem_draw"
				break
	if not effect.is_empty():
		live.focus_ap = p.global_position
		if not live.response:
			live.effect_name = effect
			live.proof = proof
			live.response = true


func _bw_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	var n: Dictionary = live.notes
	var key: String = BV_PLAYS[id]
	if live.get("rolled","")!=key or n.get("rolled")!=key or live.hits.is_empty() or n.get("paid_off")!=foe or n.get("pressure")!=foe.get_instance_id():
		return -1
	if id=="chaos+telekinesis":
		if n.get("body")!="metal" or n.get("caught_hem")!=foe.get_instance_id() or n.get("towed")!=foe.get_instance_id():
			return -1
	elif n.get("orders")!=[key] or n.get("paid_orders",0)!=1:
		return -1
	if key in BOTH_FILM:
		return _bb_contacts(key,foe,live,contacts)
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		if h.school!=key.get_slice("+",0) or h.kind!="blunt":
			return -1
		if key in ["earth+metal","metal+earth"] and (not h.has_meta(&"school_trial") or not h.has_meta(&"bone_safe")):
			return -1
		if key=="metal+telekinesis" and h.get_meta(&"grip_body","")!="metal":
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
	return live.hits.size()


func _bx_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	if live.take=="cross":
		var gap := 2.54
		if id=="earth+nature":
			gap = 4.49
		if id=="nature+earth":
			gap = 4.67
		live.mid = feet+Vector3.LEFT*gap


func _bx_wall(id: String,c: Node,active: bool) -> bool:
	if id in ["earth+nature","nature+earth"]:
		for q: Dictionary in c.tracks:
			if not q.lost and q.pts.size()>1 and q.until>c.age and (not active or q.at>0):
				return true
		return false
	return not c.posts.is_empty() and c.posts.all(func(at: Vector3) -> bool: return at.is_finite())


func _bx_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		# Crack roots are live at the first stride. The other rows arm on their own timers.
		live.alarm = float(c.cfg.stride_m)/float(c.cfg.speed_mps) if id in ["earth+nature","nature+earth"] else float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and c.age<live.alarm and _bx_wall(id,c,false)
		return
	if c.spec.form!="bolt":
		return
	if id in ["earth+nature","telekinesis+nature"]:
		live.launched = _vw_piece(c,live) and live.projectile.school==c.spec.subject
		return
	live.launched = c.thrown.is_empty() and _bx_front(id,c).is_finite()


func _bx_front(id: String,c: Node) -> Vector3:
	match id:
		"nature+earth":
			for q: Dictionary in c.tracks:
				if not q.lost and q.pts.size()>1 and q.until>c.age:
					return q.pts[q.at]+UP*0.082
		"nature+telekinesis","nature+air":
			for q: Dictionary in c.races:
				if not q.road.is_empty() and q.aim.is_finite():
					return q.road[-1]+UP*0.119
		"air+nature":
			for q: Dictionary in c.fronts:
				if not q.ring and q.far>0.0:
					return q.from+q.dir*q.head
	return Vector3.INF


func _bx_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if live.take=="cross" and live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)) and _bx_wall(id,c,true):
		live.entry = true
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
		if live.clear:
			_step_in_until = clock+roundi(HZ*1.05)
	if live.hits.is_empty() or c.retired or not foe.alive:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed or n.get("paid_off")!=foe:
		return
	if id not in ["earth+nature","nature+earth"] and n.get("pressure")!=uid:
		return
	var proof := {}
	var name_ := ""
	match id:
		"earth+nature":
			if c.caught.has(uid) and n.get("rock_hit")==p and n.has("ankles") and c.bindings.has(n.ankles) and not c.tracks.is_empty():
				name_ = "seam_roots"
				proof = {"binds":c.bindings.size(),"roots":c.tracks.size()}
		"nature+earth":
			if c.caught.has(uid) and n.get("levered")==p and n.get("knot")==foe and n.get("tripped")==foe and c.knot:
				for q: Dictionary in c.stamps:
					if is_instance_valid(q.limb) and q.limb.fighter==foe and q.until>c.age:
						name_ = "root_jack"
						proof = {"knot":c.stamps.size(),"shin":String(q.limb.part_name)}
						break
		"telekinesis+nature":
			for q: Dictionary in c.shoots:
				if q.f==foe and q.p==p and n.get("shoulder")==p and is_instance_valid(q.body) and not q.body.broken and q.body.pid==n.get("grafted") and not q.bond.is_empty() and q.mass>0.0 and q.u>0.0:
					name_ = "graft"
					proof = {"cell":q.bond.i,"mass":q.mass,"growth":q.u}
					break
		"nature+telekinesis":
			# At a standing post the moving branch can catch the shin
			# with its lateral sweep before a straight thorn reaches it.
			var swept: bool = live.take=="cross" and n.get("scratched")==p and n.get("tripped")==uid and n.has("sideways") and c.controlled.has(uid)
			if (swept or n.get("thorn")==p) and n.has("ripped"):
				for q: Dictionary in c.swings:
					if (q.touched.has(uid) if swept else q.at==n.ripped) and q.end.is_finite() and q.len>0.0:
						name_ = "root_gate"
						proof = {"reach":q.len,"sweep":rad_to_deg(q.extent)}
						break
		"air+nature":
			if c.stand!=null and c.stand.planted>0 and not c.stand.trees.is_empty():
				name_ = "thistledown"
				proof = {"planted":c.stand.planted,"trees":c.stand.trees.size()}
		"nature+air":
			if n.get("thorn")==p and n.get("launched")==uid and n.get("speed",0.0)>0.0 and n.has("spring_dir") and c.stand!=null and not c.stand.trees.is_empty():
				for q: Dictionary in c.landings:
					if q.f==foe and q.until>c.age:
						name_ = "springpost"
						proof = {"speed":n.speed,"rise":n.spring_dir.y,"trees":c.stand.trees.size()}
						break
	if not name_.is_empty():
		live.effect_name = name_
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = p.global_position
		live.response = true


func _bx_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		var school := id.get_slice("+",0)
		var kind := "blunt"
		if id=="nature+earth" and i>0:
			school = "earth"
		if id=="air+nature" and h.school=="nature":
			school = "nature"
			kind = "stab"
		if id=="nature+telekinesis" and i>0 and h.kind=="cut":
			kind = "cut"
		if h.school!=school or h.kind!=kind:
			return -1
	return live.hits.size()


# Deal once from the room seed. Every view must use the same native child.
const BY_EDGE := preload("res://scripts/duel/pairs/blades_lots.gd")
const BY_ROLL := {"blades+chaos":"blades+fire","chaos+blades":"blades+blades"}


func _by_seed(id: String) -> int:
	var probe := Pairs.new()
	var serial: int = probe.serial+1
	probe.free()
	var first := id=="chaos+blades"
	var cfg: Dictionary = Tuning.value(Pairs.table()[id].tuning)
	var pools := []
	for form: String in ["beam","bolt","wall"]:
		for stock: bool in [false,true]:
			var pool := BY_EDGE.pool(Pairs.table(),form,first,stock)
			if not pools.has(pool):
				pools.append(pool)
	for seed_id: int in range(1,8193):
		var ok := true
		for pool: Array in pools:
			var card := BY_EDGE.draw(pool,cfg,serial,seed_id,first)
			if card.get("order","")!=BY_ROLL[id]:
				ok = false
				break
		if ok:
			return seed_id
	return -1


func _by_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	if live.take=="cross":
		live.mid = feet+Vector3.LEFT*(2.78 if id=="animation+ice" else 2.39)
	elif id=="blades+chaos":
		live.aim_arm = foe.head
	if id=="ice+animation":
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.76,0.64,0.47)
		var at := feet+Vector3.FORWARD*1.67
		var bench := Breakable.make(m.court,"env_bench","wood",at,0.0,shape,UP*0.32,[],{},false)
		check(not bench.broken,"by latch timber "+id+" "+String(live.take))
	if id=="animation+ice":
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.51,0.93,0.54)
		var at: Vector3 = m.wizard(0).f.torso.global_position.slide(UP)+Vector3.FORWARD*1.71
		var block := Breakable.make(m.court,"ac_low_wall","ice",at,0.0,shape,UP*0.53,[],{},false,0.39)
		block.has_chunk_model = false
		live.by_block = block.get_instance_id()
		check(not block.broken,"by reachable rime "+id+" "+String(live.take))


func _by_roll(id: String,c: Node,live: Dictionary) -> void:
	var key: String = BY_ROLL[id]
	var inner := _au_body(c)
	if not is_instance_valid(inner) or c.plays.size()!=1 or c.plays[0]!=inner or c.roll_ids!=[key] or c.settled!=key:
		return
	if inner.spec.subject+"+"+inner.spec.payload!=key or inner.spec.form!=c.spec.form or inner.trial_id!=c.trial_id:
		return
	var paid: Dictionary = c.spec.get_meta(BY_EDGE.TICKET,{})
	if paid.is_empty() or paid!=c.ticket or paid.origin!=id or paid.form!=c.spec.form or paid.serial!=c.cast_id or paid.tickets.size()!=1 or paid.tickets[0].order!=key:
		return
	var seed_id: int = c.home.room.seed_of()
	var first := id=="chaos+blades"
	var pool := BY_EDGE.pool(Pairs.table(),c.spec.form,first,int(paid.stock)>0)
	if BY_EDGE.draw(pool,c.cfg,c.cast_id,seed_id,first)!=paid.tickets[0] or paid.count!=pool.size() or paid.price!=BY_EDGE.tariff(key,first):
		return
	live.roll_owner = inner.get_instance_id()
	live.rolled = key
	live.roll_paid = {"roll":key,"tickets":1,"pool":paid.count,"stock":paid.stock,"mana":c.spec.mana_cost,"price":paid.price.total,"seed":seed_id}
	if live.take=="ray":
		live.launched = c.spec.form=="beam" and inner.thrown.is_empty() and _ap_jet(c,live)
		inner.tree_exiting.connect(func() -> void:
			if live.hold.released and inner.held<0.0 and _film_stream(inner).is_empty():
				live.hold.stopped = true)
	else:
		_by_launch(id,inner,live)


func _by_wall(id: String,c: Node,active: bool) -> bool:
	if id=="animation+ice":
		return is_instance_valid(c.gate) and not c.gate.broken and c.gate.is_inside_tree() and c.told.has("barricade")
	if id=="nature+blades":
		if not active:
			return _by_front(c).is_finite() or not c.hedge.is_empty()
		for q: Dictionary in c.hedge:
			if q.u>0.19 and is_instance_valid(q.shape) and not q.shape.disabled and q.shape.is_inside_tree():
				return true
		return false
	return not c.posts.is_empty() and c.posts.all(func(at: Vector3) -> bool: return at.is_finite())


func _by_front(c: Node) -> Vector3:
	for q: Dictionary in c.races:
		if not q.road.is_empty() and q.aim.is_finite():
			return q.road[-1]+UP*0.06
	return Vector3.INF


func _by_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		# Only Cold Shackle has a timed post delay. Wait for a solid
		# fence, barricade, or standing curtain before starting the run.
		live.alarm = float(c.cfg.arm_s) if id=="ice+animation" else 0.0
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _by_wall(id,c,false)
		return
	if c.spec.form!="bolt":
		return
	if id=="animation+ice":
		live.launched = c.prop.get("id")==live.by_block and c.told.has("stolen") and not c.wake.is_empty() and c.wake.go>c.age
	elif id=="nature+blades":
		live.launched = c.thrown.is_empty() and _by_front(c).is_finite()
	elif _vw_piece(c,live):
		var p: SolidPieces.Piece = live.projectile
		live.launched = (p.school=="blades" and p.kind=="cut" and id in ["blades+nature","blades+chaos"]) or (id=="chaos+blades" and p.school=="chaos" and p.get_meta(&"grave_body","")=="blades" and p.kind=="cut") or (id=="ice+animation" and p.school=="ice" and p.kind=="stab")


func _by_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if live.take=="cross" and live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)) and _by_wall(id,c,true):
		live.entry = true
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
		if live.clear:
			_step_in_until = clock+roundi(HZ*1.05)
	if id=="animation+ice" and live.take!="cross" and not c.thrown.is_empty():
		_vw_piece(c,live)
	if live.hits.is_empty() or c.retired or not foe.alive:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed or n.get("paid_off")!=foe:
		return
	if id not in BY_ROLL and n.get("pressure")!=uid:
		return
	var proof := {}
	var name_ := ""
	match id:
		"blades+chaos","chaos+blades":
			var deck := c.get_parent()
			if not n.has("reveal") or n.get("edge_colour")!=deck.card_id or not deck.fixed or n.get("cut")!=p.part_name:
				return
			if id=="blades+chaos" and n.get("seared")==p and not c.seams.is_empty():
				name_ = "edge_lottery"
				proof = {"seams":c.seams.size(),"colour":deck.card_id}
			if id=="chaos+blades" and n.get("orbit")==p and c.orbits.has(uid) and c.orbits[uid].on.holds() and deck.tones.size()==1 and n.has("roll_J") and n.get("roll_pitch")==deck.tones[0]:
				name_ = "whistling_draw"
				proof = {"pitch":n.roll_pitch,"momentum":n.roll_J,"voices":deck.tones.size()}
			proof.merge(live.roll_paid)
		"blades+nature":
			for q: Dictionary in c.cuffs:
				if q.f==foe and q.p==p and n.get("cuffed")==p and q.end>c.age and q.local.is_finite():
					name_ = "thorn_cuff"
					proof = {"duration":q.end-q.born,"cuffs":c.cuffs.size()}
					break
		"nature+blades":
			if live.take=="ray" and n.has("thorn") and n.has("edge") and not c.whip.is_empty() and c.whip.path.size()>=2:
				name_ = "sawgrass"
				proof = {"points":c.whip.path.size(),"cuts":n.nicks}
			if live.take!="ray" and n.has("hedge") and not c.hedge.is_empty() and is_instance_valid(c.cover) and not c.cover.done and (n.has("edge") or n.get("thorn")==p):
				name_ = "sawgrass"
				proof = {"leaves":c.hedge.size(),"span":c.expiry-c.age}
		"ice+animation":
			for q: Dictionary in c.clamps:
				if q.f==foe and q.p==p and n.get("pierced")==p and n.get("latched")==q.prop.id and q.mass>0.0 and is_instance_valid(q.slot) and q.slot.parent_cast==c and is_instance_valid(q.body) and not q.body.broken and q.body.has_meta(&"ice_latch"):
					name_ = "cold_shackle"
					proof = {"mass":q.mass,"stock":q.prop.kg,"remain":q.end-c.age}
					break
		"animation+ice":
			if c.prop.get("id")!=live.by_block or n.get("stolen")!=live.by_block or not n.has("locked") or not is_instance_valid(n.locked) or n.locked.fighter!=foe:
				return
			var freeze_: Variant = c.frozen(foe)
			if freeze_!=null and freeze_.parts.has(n.locked) and n.has("slick") and c.lanes.has(n.slick) and c.ice!=null:
				name_ = "glacier_heist"
				proof = {"joint":String(n.locked.part_name),"mass":c.prop.kg,"patches":c.split}
	if not name_.is_empty():
		live.effect_name = name_
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = p.global_position
		live.response = true


func _by_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if id in BY_ROLL and (h.get_meta(&"blade_draw",-1)!=live.wanted or h.get_meta(&"native_edge","")!=BY_ROLL[id] or h.get_meta(&"rolled_actor",-1)!=live.roll_owner):
			return -1
		if id=="nature+blades" and i==0 and h.school=="nature" and h.kind=="blunt":
			continue
		var school := "ice" if id.contains("ice") else "blades"
		var kind := ("stab" if id=="ice+animation" else "blunt") if school=="ice" else "cut"
		if h.school!=school or h.kind!=kind:
			return -1
	return live.hits.size()


func _bz_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	var source_at: Vector3 = m.wizard(0).f.torso.global_position.slide(UP)
	var crossing: bool = live.take=="cross"
	if crossing:
		var gap := 2.63
		if id=="water+animation":
			gap = 9.73
		elif id=="animation+telekinesis":
			gap = feet.distance_to(source_at)*0.48
		live.mid = feet+Vector3.LEFT*gap
	if id=="blades+animation":
		return
	if id=="animation+blades":
		# A real loose weapon, visible to Lost Blade's native search.
		var sword := Weapon.new()
		sword.setup(Data.preset("longsword").duplicate(true))
		m.court.add_child(sword)
		sword.global_position = source_at+Vector3.FORWARD*1.09+UP*0.22
		sword.global_basis = Basis(Vector3.RIGHT,PI*0.5)
		Combat.current.loose_weapons.append(sword)
		live.bz_edge = sword
		return
	var items := []
	var count := 3 if id=="telekinesis+animation" else 1
	var single_lane: bool = count==1 and (live.take=="ray" or (id=="animation+telekinesis" and live.take!="close") or (id=="water+animation" and live.take=="cross"))
	if single_lane:
		# Keep a single reachable specimen for Stock.nearest, as in the live carrier controls.
		const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
		for probe: int in 120:
			var option := Stock.nearest(m.court,m.wizard(0).f.torso.global_position,false)
			if option.is_empty() or float(option.d)>6.0 or not Stock.take(option):
				break
	for i: int in count:
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.47,0.72,0.48)
		var where := source_at+Vector3.FORWARD*(1.26 if i!=1 else -1.26)+Vector3.RIGHT*(0.28 if i!=2 else 1.29)
		if single_lane:
			where = source_at+Vector3.RIGHT*0.85+Vector3.BACK*0.64
			shape.size = Vector3(0.43,0.62,0.46)
		var item := Breakable.make(m.court,"ac_low_wall","wood",where,0.0,shape,UP*0.37,[],{},false,0.31)
		item.has_chunk_model = false
		items.append(item.get_instance_id())
	live.bz_stock = items
	if id=="animation+water":
		# Put water in front of the moving charge or on the outer face of
		# the stationary wall. The actor must consume it and return a new pool.
		var at: Vector3 = live.mid+Vector3.RIGHT*0.27 if crossing else source_at.lerp(feet,0.61)
		var pool: Dictionary = pairs_of(m).water_floor.lay(at,0.84,7.0)
		check(not pool.is_empty(),"bz real water "+id+" "+String(live.take))
		live.bz_pool = pool


func _bz_front(id: String,c: Node) -> Vector3:
	if id in ["telekinesis+animation","animation+telekinesis"]:
		for body: Variant in c.walkers:
			if is_instance_valid(body) and body.pair==c and body.pilot==c.source and not body.dead and body.kg>0.0:
				return body.global_position
	return Vector3.INF


func _bz_cargo(id: String,c: Node,live: Dictionary) -> bool:
	if id=="blades+animation":
		return true
	if id=="animation+blades":
		var sword: Weapon = live.bz_edge
		return is_instance_valid(sword) and sword==c.borrowed and c.keen and not c.dull and c.prop.get("id")==sword.get_instance_id() and c.told.get("sword",false) and sword.freeze and sword.collision_layer==0 and sword not in Combat.current.loose_weapons
	if id in ["telekinesis+animation","animation+telekinesis"]:
		for body: Variant in c.walkers:
			if not is_instance_valid(body) or body.pair!=c or body.pilot!=c.source or body.dead or body.kg<=0.0 or body.items.is_empty() or body.origin_id not in live.bz_stock:
				continue
			if id=="telekinesis+animation" and body.items.size()<2:
				continue
			return true
		return false
	return c.prop.get("id") in live.bz_stock and c.prop.kg>0.0 and c.told.has("lifted")


func _bz_wall(id: String,c: Node,live: Dictionary,active: bool) -> bool:
	if not _bz_cargo(id,c,live):
		return false
	if id=="blades+animation":
		return not c.posts.is_empty() and c.posts.all(func(b: Vector3) -> bool: return b.is_finite())
	if id in ["telekinesis+animation","animation+telekinesis"]:
		return _bz_front(id,c).is_finite() and (not active or c.age>=float(c.cfg.launch_s))
	if id=="water+animation" and active:
		if not c.told.has("sliding_wall") or not c.told.has("skate") or not _vw_piece(c,live):
			return false
		return live.projectile.id==c.told.skate and c.charges.has(c.told.skate)
	return is_instance_valid(c.gate) and not c.gate.broken and c.gate.is_inside_tree() and c.told.has("barricade")


func _bz_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = 0.0
		if id in ["telekinesis+animation","animation+telekinesis"]:
			live.alarm = float(c.cfg.launch_s)
		elif id=="water+animation":
			live.alarm = float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _bz_wall(id,c,live,false)
		return
	if c.spec.form!="bolt" or not _bz_cargo(id,c,live):
		return
	match id:
		"blades+animation":
			live.launched = _vw_piece(c,live) and live.projectile.school=="blades" and live.projectile.kind=="cut"
		"telekinesis+animation","animation+telekinesis":
			live.launched = c.thrown.is_empty() and _bz_front(id,c).is_finite()
		_:
			live.launched = not c.wake.is_empty() and c.wake.go>c.age and c.wake.from.is_finite() and not c.wake.dir.is_zero_approx()


func _bz_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if live.take=="cross" and live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)) and _bz_wall(id,c,live,true):
		live.entry = true
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
		if live.clear:
			_step_in_until = clock+roundi(HZ*1.18)
	if id in ["animation+blades","water+animation","animation+water"] and live.take!="cross" and not c.thrown.is_empty():
		_vw_piece(c,live)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("paid_off")!=foe:
		return
	if id in ["water+animation","animation+water"]:
		if not c.contacts.has(uid) or not c._touched.get(uid,false) or not n.has("drive"):
			return
	elif n.get("pressure")!=uid:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var proof := {}
	var tag := ""
	var focus := p.global_position
	match id:
		"blades+animation":
			if c.lashed.has(uid) and n.get("cut_strip")==p.part_name:
				for q: Dictionary in c.ribbons:
					if q.f==foe and q.at.is_finite() and q.from.is_finite() and c.age>=q.born:
						tag = "twin_halves"
						proof = {"strips":c.ribbons.size(),"thread":q.from.distance_to(q.at)}
						focus = q.at
						break
		"animation+blades":
			if n.get("cut")==p.part_name and c.prop.get("id")==live.bz_edge.get_instance_id() and n.get("sword",false) and h.event.get_meta(&"lost_edge",-1)==live.owner and not c.arcs.is_empty():
				tag = "lost_blade"
				proof = {"mass":c.prop.kg,"arcs":c.arcs.size()}
				focus = c.arcs[-1].at
		"telekinesis+animation","animation+telekinesis":
			if not n.has("ram") or n.has("empty_palm") or h.event.get_meta(&"origin_piece",-1)!=n.ram or n.ram not in live.bz_stock:
				return
			for body: Variant in c.walkers:
				if not is_instance_valid(body) or body.pair!=c or body.pilot!=c.source or body.dead or body.origin_id!=n.ram or body.pulses<=0:
					continue
				if id=="telekinesis+animation" and body.items.size()>=2:
					tag = "junk_heap"
				elif id=="animation+telekinesis" and body.pressed==foe and body.pressed_at>c.age and n.get("pin")==uid and n.get("brace")==n.ram:
					tag = "steered_prop"
				if not tag.is_empty():
					proof = {"mass":body.kg,"count":body.items.size(),"pulses":body.pulses}
					focus = body.global_position
					break
		"water+animation","animation+water":
			if not _bz_cargo(id,c,live) or n.get("soaked")!=p or h.event.wet<=0.0 or c.iced or n.get("drive",0.0)<=0.0:
				return
			if id=="water+animation" and n.has("skate") and n.has("trail") and c.charges.has(n.skate) and not c.wake_points.is_empty() and n.get("wet_mass",0.0)>c.prop.kg:
				tag = "barrel_skid"
				proof = {"mass":c.prop.kg,"loaded":n.wet_mass,"wet":h.event.wet,"drops":c.wake_points.size()}
			if id=="animation+water" and c.released and c.volume>0.0 and not c.swallowed.is_empty() and n.has("released") and c.home.water_floor.pools.has(n.released):
				for sip: Dictionary in c.swallowed:
					if sip.at==live.bz_pool.at and not c.home.water_floor.pools.has(live.bz_pool):
						tag = "puddle_drinker"
						proof = {"mass":c.prop.kg,"drank":c.volume,"wet":h.event.wet,"radius":n.released.r}
						break
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _bz_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		var school := "animation"
		var kind := "blunt"
		if id=="animation+blades" or (id=="blades+animation" and h.school=="blades"):
			school = "blades"
			kind = "cut"
		if id=="water+animation":
			school = "water"
		if id in ["telekinesis+animation","animation+telekinesis"] and h.get_meta(&"origin_piece",-1) not in live.bz_stock:
			return -1
		if h.school!=school or h.kind!=kind:
			return -1
	return live.hits.size()


func _ca_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	if live.take!="cross":
		return
	var gap := 2.51
	if id=="water+nature":
		gap = 2.93
	if id=="fire+animation":
		gap = 5.85
	if id=="earth+animation":
		gap = 4.15
	live.mid = feet+Vector3.LEFT*gap
	if id in ["fire+animation","earth+animation"]:
		# A real wooden bench or independent urn reaches the actor's search.
		var stone := id=="earth+animation"
		var box := BoxShape3D.new()
		box.size = Vector3(0.89,1.73,0.74)
		var figure := Breakable.make(m.court,"env_urn" if stone else "env_bench","clay" if stone else "wood",live.mid,0.0,box,UP*0.865,[],{},false,1.0)
		figure.has_chunk_model = false
		live.figure_id = figure.get_instance_id()
	if id=="levitation+light":
		# A low passage arrests the lamp's ascent above normal head height.
		# The light must still rise, illuminate and touch the approaching fighter.
		var beam := BoxShape3D.new()
		beam.size = Vector3(0.92,0.26,5.38)
		var top := Breakable.make(m.court,"ac_low_wall","wood",live.mid+UP*2.28,0.0,beam,Vector3.ZERO,[],{},false,0.43)
		top.has_chunk_model = false
		live.lintel = top
		for side: float in [-1.0,1.0]:
			var post := BoxShape3D.new()
			post.size = Vector3(0.53,2.15,0.39)
			var support := Breakable.make(m.court,"ac_low_wall","wood",live.mid+Vector3.FORWARD*side*2.48,0.0,post,UP*1.075,[],{},false,0.43)
			support.has_chunk_model = false


func _ca_front(id: String,c: Node) -> Vector3:
	if id=="levitation+light":
		for gate: Dictionary in c.gates:
			if gate.mode=="sail" and gate.end>c.age:
				return gate.at
	return Vector3.INF


func _ca_site(id: String,c: Node,live: Dictionary,active: bool) -> bool:
	match id:
		"water+nature":
			return c.spec.form=="rune" and c.trap.has("arm") and c.trap.r>0.0 and c.trap.at.is_finite() and not c.trap.has("step") and not c.told.has("sprung") and c.stand.planted==0 and (c.age>=c.trap.arm)==active
		"ice+nature":
			return c.posts.size()>=3 and c.ice!=null and not c.kernels.is_empty() and c.told.has("dormant") and not c.spent
		"fire+animation","earth+animation":
			for b: Variant in c.walkers:
				if is_instance_valid(b) and not b.dead and b.pair==c and b.pilot==c.source and b.origin_id==live.figure_id and b.kg>0.0 and (c.age>=b.ready_at)==active:
					return (b.fuel and not b.soaked) if c.fiery else (not b.settle and not b.lock.is_finite())
		"ice+sound":
			return c.posts.size()>=3 and c.rings.is_empty() and c.tones.is_empty()
		"levitation+light":
			if not active:
				return c.marks.size()>=3 and c.gates.is_empty() and c.marks.all(func(q): return q.due>c.age)
			return is_instance_valid(live.lintel) and not live.lintel.broken and c.gates.size()>=3 and c.gates.all(func(q):return q.mode=="park" and q.end>c.age and q.has("sky"))
	return false


func _ca_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = float(c.cfg.arm_s)
		if id=="water+nature" and c.trap.has("arm"):
			live.alarm = float(c.trap.arm)
		live.xy_timing.alarm = live.alarm
		var form := "rune" if id=="water+nature" else "wall"
		live.launched = c.spec.form==form and c.age<live.alarm and c.thrown.is_empty() and c.struck.is_empty() and _ca_site(id,c,live,false)
		return
	if c.spec.form!="bolt":
		return
	if id=="levitation+light":
		live.launched = c.thrown.is_empty() and c.gates.size()==1 and _ca_front(id,c).is_finite() and c.gates[0].goal!=c.gates[0].at
	else:
		live.launched = _vw_piece(c,live) and live.projectile.school==c.spec.subject and live.projectile.g==0.0


func _ca_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if live.take=="cross" and live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)) and _ca_site(id,c,live,true):
		live.entry = true
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off") and not n.has("pressure")
		if live.clear:
			_step_in_until = clock+roundi(HZ*1.18)
	if id=="earth+animation" and live.take=="cross" and n.has("crouch"):
		# A pouncing figure commits to its target's location at takeoff.
		_step_in_until = -1
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var proof := {}
	var tag := ""
	var focus := p.global_position
	match id:
		"water+nature":
			if n.get("drenched")!=uid or not n.has("washed") or n.washed.fighter!=foe or c.stand.planted<=0 or c.ponds.is_empty() or not n.has("wood"):
				return
			if live.take=="cross" and (n.get("sprung")!=foe or not c.trap.is_empty()):
				return
			for tree: Dictionary in c.stand.trees:
				if is_instance_valid(tree.body) and not tree.body.broken and tree.wet>0.0 and tree.rise>0.12:
					tag = "rain_hedge"
					proof = {"trees":c.stand.planted,"wet":tree.wet,"ponds":c.ponds.size()}
					focus = tree.at+UP*float(tree.tall)*float(tree.rise)*0.5
		"ice+nature":
			if n.get("hit")==p and h.event.get_meta(&"bound_ice",0)==c.get_instance_id() and c.ice!=null and n.has("dormant") and not c.kernels.is_empty() and not c.spent:
				tag = "seed_ice"
				proof = {"buds":c.kernels.size(),"radius":float(c.cfg.stream_m)}
				focus = c.kernels[0]+UP*0.14
		"fire+animation","earth+animation":
			if live.take=="cross":
				if n.get("figure")!=live.figure_id or n.get("ram")!=live.figure_id or h.event.get_meta(&"origin_piece",-1)!=live.figure_id:
					return
				for b: Variant in c.walkers:
					if not is_instance_valid(b) or b.dead or b.pair!=c or b.pilot!=c.source or b.origin_id!=live.figure_id or b.kg<=0.0:
						continue
					if c.fiery and b.fuel and not b.soaked and b.kg<b.start_mass and b.pace>1.0 and n.get("lit")==p:
						tag = "cinder_chair"
						proof = {"mass":b.kg,"start":b.start_mass,"pace":b.pace}
					elif not c.fiery and b.settle and b.lock.is_finite() and n.get("pounced")==uid and n.has("stood"):
						tag = "gargoyle"
						proof = {"mass":b.kg,"leap":b.watch.distance_to(b.lock)}
					focus = b.global_position
			elif n.has("direct") and n.direct.fighter==foe and h.event.get_meta(&"bone_safe",false):
				if c.fiery and n.get("lit")==n.direct:
					tag = "cinder_chair"
				elif not c.fiery:
					tag = "gargoyle"
				proof = {"mass":h.event.mass_kg,"speed":h.event.velocity.length()}
		"ice+sound":
			if not n.has("hummed") or not n.has("rang"):
				return
			for ring: Dictionary in c.rings:
				if ring.at.distance_to(h.event.point)<0.91 and c.age>=ring.born:
					tag = "singing_shard"
					proof = {"rings":c.rings.size(),"delay":float(c.cfg.delay_s)}
					focus = ring.at
					break
		"levitation+light":
			if not n.has("contact_flash") or not n.contact_flash.is_finite() or not h.event.get_meta(&"school_trial",false):
				return
			for lamp: Dictionary in c.gates:
				if lamp.end>c.age and lamp.mode==("tow" if live.take=="ray" else "park") and lamp.at.is_finite() and lamp.at.y>1.26:
					tag = "beacon"
					proof = {"height":lamp.at.y,"radius":lamp.r}
					focus = lamp.at
					break
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _ca_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	var subject := id.get_slice("+",0)
	var kind := "stab" if subject=="ice" else "blunt"
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if live.take=="cross" and subject in ["fire","earth"] and h.school=="animation":
			if h.get_meta(&"origin_piece",-1)!=live.figure_id or h.kind!="blunt":
				return -1
		elif h.school!=subject or h.kind!=kind:
			return -1
	return live.hits.size()


func _cb_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	if id=="gravity+illusion":
		live.drop_frames = 0
	if live.take=="cross":
		var gap := 2.47
		if id in ["gravity+illusion","illusion+gravity"]:
			gap = 1.95
		elif id=="time+illusion":
			gap = 2.02
		live.mid = feet+Vector3.LEFT*gap


func _cb_front(id: String,c: Node) -> Vector3:
	if id=="levitation+illusion":
		for q: Dictionary in c.gates:
			if q.mode=="sail" and q.end>c.age and q.at.is_finite():
				return q.at
	return Vector3.INF


func _cb_wall(id: String,c: Node,armed: bool) -> bool:
	match id:
		"blood+life":
			return not c.line.is_empty() and c.line[0].at.is_finite()
		"gravity+illusion","illusion+gravity":
			return c.marks.size()==1 and c.marks[0].due>c.age and c.marks[0].at.is_finite()
		"space+illusion","levitation+illusion","life+illusion":
			if not armed:
				return not c.marks.is_empty() and c.marks[0].due>c.age and c.marks[0].at.is_finite()
			if id=="levitation+illusion":
				return c.gates.any(func(q: Dictionary) -> bool: return q.mode=="park" and q.end>c.age)
			return c.fields.any(func(q: Dictionary) -> bool: return q.end>c.age)
	return not c.sites.is_empty() and c.sites[0].at.is_finite() and (not armed or c.sites[0].ready<=c.age)


func _cb_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = float(c.cfg.arm_s)
		if id in ["gravity+illusion","illusion+gravity"] and not c.marks.is_empty():
			live.alarm = float(c.marks[0].due)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _cb_wall(id,c,false)
		return
	if c.spec.form!="bolt":
		return
	match id:
		"space+illusion","gravity+illusion":
			if c.marks.size()==1 and c.thrown.is_empty():
				var q: Dictionary = c.marks[0]
				live.launched = q.at.is_finite() and q.due>c.age and (c.sky and q.echoes.size()==2 if id=="gravity+illusion" else not q.gate.is_empty() and q.exit.is_finite())
		"levitation+illusion":
			live.launched = c.thrown.is_empty() and _cb_front(id,c).is_finite()
		_:
			if not _vw_piece(c,live):
				return
			var school: String = id.get_slice("+",0)
			if id=="illusion+arcane":
				school = "arcane"
			elif id=="illusion+life":
				school = "life"
			live.launched = live.projectile.school==school


func _cb_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if live.take=="cross" and live.launched and not live.has("clear"):
		# A single falling mark must be entered during its visible countdown.
		var falling := id in ["gravity+illusion","illusion+gravity"]
		var enter_at := float(live.alarm)*0.33 if falling else maxf(0.79,float(live.alarm))
		if c.age>=enter_at and _cb_wall(id,c,true):
			live.entry = true
			live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
			if live.clear:
				_step_in_until = clock+roundi(HZ*1.18)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var proof := {}
	var tag := ""
	var focus := p.global_position
	match id:
		"blood+life":
			if n.get("sealed_cut")==p.part_name and h.event.get_meta(&"gift_close",false) and h.event.get_meta(&"depth_k",0.0)>0.0:
				for q: Dictionary in c.stitches:
					if q.p==p and not q.ally:
						tag = "blood_gift"
						proof = {"depth":h.event.get_meta(&"depth_k"),"seams":c.stitches.size()}
						break
		"space+illusion":
			for q: Dictionary in c.fields:
				if q.seen.has(uid) and q.exit==h.event.get_meta(&"exit_point",Vector3.INF) and is_instance_valid(q.ghost) and q.ghost.visible and q.step.is_finite():
					tag = "false_gate"
					proof = {"distance":q.exit.distance_to(q.at),"phantoms":n.get("phantom",0)}
					focus = q.step
					break
		"arcane+illusion","levitation+illusion","time+illusion","life+illusion":
			if not c.echoes.has(uid):
				return
			var q: Dictionary = c.echoes[uid]
			if q.f!=foe or not is_instance_valid(q.image) or not q.image.visible or q.end<=c.age:
				return
			focus = q.image.global_position
			match id:
				"arcane+illusion":
					if n.has("shell") and not c.exposed and c.shell_hp>0.0:
						tag = "glass_double"
						proof = {"hp":c.shell_hp}
				"levitation+illusion":
					if n.get("rising")==uid and q.cap.y>q.base.y:
						tag = "rising_double"
						proof = {"climb":q.cap.y-q.base.y}
				"time+illusion":
					if n.get("samples")==q.path.size() and q.path.size()>=2:
						tag = "late_double"
						proof = {"samples":q.path.size(),"period":q.repeat}
				"life+illusion":
					if n.get("swapped")==uid and q.offset.length()>0.0:
						tag = "borrowed_scars"
						proof = {"offset":q.offset.length(),"cells":q.mask.size()}
		"illusion+arcane":
			if n.get("silent_count")==3 and c.offsets.size()==3 and c._touched.has(uid) and not c.prints.is_empty():
				tag = "perfect_quartet"
				proof = {"lanes":c.offsets.size()+1,"prints":c.prints.size()}
		"gravity+illusion","illusion+gravity":
			for q: Dictionary in c.fields:
				if q.t>c.age or q.end<=c.age or not n.has("landed"):
					continue
				if id=="gravity+illusion" and c.sky and q.echoes.size()==2 and n.get("phantoms")==2:
					tag = "dust_drop"
					proof = {"copies":q.echoes.size(),"delay":q.due-q.born}
				elif id=="illusion+gravity" and n.has("well") and q.has("merge") and q.merge>c.age and c._copies(q).size()==3:
					tag = "false_wells"
					proof = {"copies":3,"merge":q.merge-q.t}
				if not tag.is_empty():
					focus = q.at+UP*0.19
					break
		"illusion+levitation":
			if n.get("floated")==uid and c.last_real.has(uid) and c.last_real[uid].h==h.event:
				for q: Dictionary in c.riders:
					if q.f==foe and q.end>c.age and not q.ledges.is_empty():
						tag = "hollow_steps"
						proof = {"ledges":q.ledges.size()}
						focus = q.ledges[0].at
						break
		"illusion+time":
			if c.last_real.has(uid) and c.last_real[uid].h==h.event:
				for q: Dictionary in c.records:
					if q.places.size()==4 and q.pick==n.get("shuffled") and q.pick>0 and q.due>c.age:
						tag = "shuffled_return"
						proof = {"places":q.places.size(),"pick":q.pick}
						focus = q.places[q.pick]
						break
		"illusion+life":
			if c.planted.has(uid) and n.get("sprout")==uid:
				var q: Dictionary = c.planted[uid]
				if q.f==foe and not q.ally and not q.buds.is_empty():
					tag = "living_tell"
					proof = {"buds":q.buds.size()}
					focus = q.at+UP*0.17
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _cb_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		var school: String = id.get_slice("+",0)
		var kind := "cut" if id=="blood+life" else "blunt"
		if id=="illusion+arcane":
			school = "arcane"
		elif id=="illusion+life":
			school = "life"
		elif id=="illusion+time" and i>0 and h.has_meta(&"replay_at"):
			school = "time"
		if h.school!=school or h.kind!=kind:
			return -1
		if school in ["arcane","illusion"] and id!="illusion+gravity" and h.get_meta(&"force_order",-1)!=live.owner:
			return -1
	return live.hits.size()


func _cd_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	if live.take=="cross":
		live.mid = feet+Vector3.LEFT*(2.96 if id in ["sound+illusion","alchemy+illusion"] else 2.47)
	elif id=="blood+illusion":
		# Exposed tissue is essential for the blood spell's marionette.
		live.aim_arm = foe.head
	if id=="psychic+illusion":
		# Only the intended viewer can see this private apparition.
		close.cull_mask = MagisterCam.view_mask(foe.slot)


func _cd_front(id: String,c: Node) -> Vector3:
	match id:
		"light+illusion":
			return _bo_front("light+beasts",c)
		"sound+illusion":
			if not c.fronts.is_empty() and c.fronts[0].radius>0.0:
				return c.fronts[0].at
		"nature+illusion":
			for q: Dictionary in c.races:
				if not q.road.is_empty() and q.aim.is_finite():
					return q.road[-1]+UP*0.119
	return Vector3.INF


func _cd_wall(id: String,c: Node,armed: bool) -> bool:
	match id:
		"blood+illusion":
			return not c.line.is_empty() and c.line[0].at.is_finite()
		"psychic+illusion":
			return _vw_turn and not c.pane.is_empty() and c.pane.at.is_finite() and c.pane.r>0.0 and (not armed or not c.facing(m.wizard(1).f) and c._looks_through(m.wizard(1).f))
		"light+illusion":
			# This wall belongs to RelayLight. Verify live posts and the
			# visible decoy, not the cloud fields of the moth spell.
			return not c.retired and c.posts.size()>=3 and c.age<c.spec.duration_s and c.age<c.deadline and c.copies.any(func(q: Dictionary) -> bool: return is_instance_valid(q.image) and q.image.visible)
		"sound+illusion":
			return c.sites.size()>=3 and c.sites.all(func(q: Dictionary) -> bool: return q.at.is_finite() and q.r>0.0 and q.end>c.age)
		"nature+illusion":
			return not c.posts.is_empty() and c.posts.all(func(a: Vector3) -> bool: return a.is_finite())
		"alchemy+illusion":
			if not armed:
				return not c.marks.is_empty() and c.marks[0].due>c.age and c.marks[0].at.is_finite()
			return c.fields.any(func(q: Dictionary) -> bool: return q.end>c.age)
	return not c.sites.is_empty() and c.sites[0].at.is_finite() and (not armed or c.sites[0].ready<=c.age)


func _cd_school(id: String) -> String:
	if id in ["illusion+psychic","illusion+light","illusion+alchemy"]:
		return id.get_slice("+",1)
	return id.get_slice("+",0)


func _cd_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = 0.0 if id=="psychic+illusion" else float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _cd_wall(id,c,false)
		return
	if c.spec.form!="bolt":
		return
	match id:
		"light+illusion":
			live.launched = c.thrown.is_empty() and not c.streaks.is_empty() and c.streaks[0].a.is_equal_approx(c.ev.tip) and c.streaks[0].b.is_finite()
		"sound+illusion":
			live.launched = c.thrown.is_empty() and c.fronts.size()==1 and c.fronts[0].reach>0.0 and not c.fronts[0].ring
		"nature+illusion":
			live.launched = c.thrown.is_empty() and _cd_front(id,c).is_finite()
		"alchemy+illusion":
			live.launched = _vw_piece(c,live) and live.projectile.get_meta(&"alchemy_bead",0)==live.owner and live.projectile.g>0.0
		_:
			live.launched = _vw_piece(c,live) and live.projectile.school==_cd_school(id)


func _cd_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if id=="psychic+illusion" and _vw_turn and live.entry and float(live.before.x)-foe.torso.global_position.x>0.45:
		_vw_turn = false
	if live.take=="cross" and live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)) and _cd_wall(id,c,true):
		live.entry = true
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
		if live.clear:
			_step_in_until = clock+roundi(HZ*1.18)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var proof := {}
	var tag := ""
	var focus := p.global_position
	match id:
		"blood+illusion":
			if c.echoes.has(uid) and c.checked.has(uid) and h.event.get_meta(&"red_eye",-1)==live.owner and c.left_for(foe)>0.05:
				var q: Dictionary = c.echoes[uid]
				if q.f==foe and q.end>c.age and is_instance_valid(q.image) and q.image.visible and not q.pieces.is_empty():
					tag = "poppet"
					proof = {"pieces":q.pieces.size(),"reserve":c.left_for(foe)}
					focus = q.at
		"illusion+blood":
			if c.portraits.has(uid) and c.last_real.has(uid) and c.last_real[uid].h==h.event:
				var q: Dictionary = c.portraits[uid]
				if q.f==foe and q.until>c.age and not q.marks.is_empty() and n.has("painted"):
					tag = "false_wounds"
					proof = {"marks":q.marks.size()}
					focus = q.marks[0].p.to_global(q.marks[0].local)
		"psychic+illusion":
			if c.viewers.has(uid) and n.get("private_view")==uid and n.get("brow")==p:
				var q: Dictionary = c.viewers[uid]
				if q.f==foe and q.end>c.age and q.layer==MagisterCam.caster_layer(foe.slot) and is_instance_valid(q.image) and q.image.visible and q.image.mask==q.layer:
					tag = "delusion"
					proof = {"layer":q.layer,"offset":q.offset.length()}
					focus = q.at
		"illusion+psychic":
			if c.watched.get(uid,false) and c.turns.get(uid)==foe and n.get("confused")==uid:
				tag = "four_eyes"
				proof = {"copies":c.offsets.size()}
		"light+illusion":
			if n.get("pit")==p and h.event.heat>0.0 and n.has("decoy") and c.deadline>c.age:
				for q: Dictionary in c.copies:
					if is_instance_valid(q.image) and q.image.visible and q.at.is_finite():
						tag = "afterglow_decoy"
						proof = {"copies":c.copies.size(),"heat":h.event.heat}
						focus = q.at
						break
		"illusion+light":
			if n.get("flared")==uid and not c.flares.is_empty() and not n.has("darkened") and not n.has("averted"):
				tag = "last_flash"
				proof = {"flares":c.flares.size()}
				focus = c.flares[0].at
		"sound+illusion":
			if c.listeners.has(uid) and n.get("listening")==uid and c._real(c.listeners[uid]):
				tag = "own_replay"
				proof = {"listen_s":c.listeners[uid].end-c.age}
		"illusion+sound":
			if c.impaired.has(uid) and n.get("staggered")==uid and foe.stagger>0.0:
				tag = "silent_clap"
				proof = {"stagger":foe.stagger}
		"nature+illusion":
			if c.planted and not c.garden.is_empty() and n.has("bloom") and c.garden.points.size()>1 and c.garden.root in c.garden.points:
				tag = "may_floor"
				proof = {"flowers":c.garden.points.size(),"radius":c.garden.r}
				focus = c.garden.root+UP*0.14
		"illusion+nature":
			if c.cracks.has(uid) and c.cracks[uid].f==foe and n.has("crack") and not c.shoots.is_empty():
				tag = "late_briar"
				proof = {"shoots":c.shoots.size()}
				focus = c.cracks[uid].at+UP*0.11
		"alchemy+illusion","illusion+alchemy":
			if n.get("pyrite")!=p:
				return
			for q: Dictionary in c.patina.claims:
				if q.f!=foe or q.p!=p or not c.patina._live(q):
					continue
				if id=="alchemy+illusion" and q.whole and n.has("mirages"):
					for field: Dictionary in c.fields:
						if not field.images.is_empty():
							tag = "pyrite_floor"
							proof = {"radius":q.r,"tiles":field.images.size()}
							break
				elif id=="illusion+alchemy" and not q.whole and not q.decoys.is_empty():
					tag = "fool_plate"
					proof = {"radius":q.r,"copies":q.decoys.size()}
				focus = p.to_global(q.lp)
				break
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _cd_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		var kind := "cut" if id=="blood+illusion" else ("burn" if id=="light+illusion" else "blunt")
		if h.school!=_cd_school(id) or h.kind!=kind:
			return -1
		if id.begins_with("illusion+") and h.get_meta(&"force_order",-1)!=live.owner:
			return -1
		if id=="alchemy+illusion" and h.get_meta(&"transmute_owner",-1)!=live.owner:
			return -1
	return live.hits.size()


const CFMirror := preload("res://scripts/duel/pairs/mirror_lots.gd")


func _cf_seed(id: String,form: String) -> int:
	# The room seed picks an actual deal, including the natural tariff.
	var first := id.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[id].tuning)
	var plain := CFMirror.pool(Pairs.table(),form,first,false)
	var wood := CFMirror.pool(Pairs.table(),form,first,true)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	for value in range(1,16001):
		var a := CFMirror.draw(plain,cfg,serial,value,first)
		if a.id!="arcane" or a.hint==a.id:
			continue
		var b := CFMirror.draw(wood,cfg,serial,value,first)
		if b.id=="arcane" and b.hint!=b.id:
			return value
	return -1


func _cf_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	var cross: bool = live.take=="cross"
	if cross:
		live.mid = feet+Vector3.LEFT*2.74
	if id in CF_ROLL:
		return
	if id in ["animation+illusion","animation+air"]:
		_bz_stage("animation+ice",foe,live,feet)
		return
	if id=="illusion+animation":
		# The hidden chair and distractors stay in the world on separate colliders.
		var seat: Vector3 = feet-Vector3.RIGHT*(1.51 if cross else 0.0)
		for j in 3:
			var box := BoxShape3D.new()
			box.size = Vector3(0.43,0.62,0.46)
			var pos := seat+Vector3.FORWARD*(1.37+0.07*j)+Vector3.RIGHT*(j-1)*1.08
			var item := Breakable.make(m.court,"ac_low_wall","wood",pos,0.0,box,UP*0.36,[],{},false,0.31)
			item.has_chunk_model = false
	if id=="air+animation":
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.43,0.62,0.46)
		var at: Vector3 = (live.mid+UP*0.89 if cross else live.before-Vector3.RIGHT*1.92-UP*0.34)+Vector3.BACK*0.83
		var book := Breakable.make(m.court,"ac_low_wall","wood",at,0.0,shape,UP*0.36,[],{},false,0.31)
		book.has_chunk_model = false
		book.model = "book"
		live.page_id = book.get_instance_id()


func _cf_roll(id: String,c: Node,live: Dictionary) -> void:
	var inner := _au_body(c)
	var key := "arcane+illusion" if id=="chaos+illusion" else "illusion+arcane"
	if not is_instance_valid(inner) or c.plays.size()!=1 or c.plays[0]!=inner or c.roll_ids!=[key] or c.settled!=key:
		return
	if inner.spec.subject+"+"+inner.spec.payload!=key or inner.spec.form!=c.spec.form or inner.trial_id!=c.trial_id:
		return
	var paid: Dictionary = c.spec.get_meta(CFMirror.TICKET,{})
	if paid.is_empty() or paid!=c.ticket or paid.origin!=id or paid.form!=c.spec.form or paid.serial!=c.cast_id or paid.tickets.size()!=1:
		return
	var first := id=="chaos+illusion"
	var seed_id: int = c.home.room.seed_of()
	var pool := CFMirror.pool(Pairs.table(),c.spec.form,first,int(paid.stock)>0)
	var card: Dictionary = paid.tickets[0]
	if CFMirror.draw(pool,c.cfg,c.cast_id,seed_id,first)!=card or card.order!=key or card.id!="arcane" or card.hint==card.id or card.inks.size()!=4:
		return
	if paid.count!=pool.size() or paid.price!=CFMirror.tariff(key,first) or c.spec.mana_cost<=0.0 or paid.price.total<=0.0:
		return
	live.roll_owner = inner.get_instance_id()
	live.rolled = key
	live.roll_paid = {"roll":key,"pool":paid.count,"mana":c.spec.mana_cost,"price":paid.price.total,"seed":seed_id,"hint":card.hint}
	if live.take=="ray":
		_au_release(id,c,live)
	elif live.take=="cross":
		_cb_launch(key,inner,live)
	else:
		live.launched = _vw_piece(inner,live) and live.projectile.school in ["arcane","chaos"]


func _cf_card_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	if live.take=="ray" and live.get("observe_hold",true):
		_au_tick(c,foe,live)
	var inner := _au_body(c)
	if not is_instance_valid(inner) or not live.has("rolled") or inner.get_instance_id()!=live.roll_owner or c.settled!=live.rolled:
		return
	_cb_frame(live.rolled,inner,foe,live)
	if live.response:
		if not c.revealed or c.told.get("true_color")!="arcane" or (id=="illusion+chaos" and not c.ringing):
			live.response = false
			return
		live.effect_name = "crooked_tell" if id=="chaos+illusion" else "painted_draw"
		live.proof.merge(live.roll_paid)


func _cf_wall(id: String,c: Node,live: Dictionary) -> bool:
	match id:
		"animation+illusion","animation+air":
			return _bz_cargo(id,c,live) and is_instance_valid(c.gate) and not c.gate.broken and c.gate.get_meta(&"awake_wall",false) and c.age<c.spec.duration_s
		"air+animation":
			return c.posts.size()>=3 and c.posts.all(func(a: Vector3) -> bool: return a.is_finite())
	return _cd_wall(id,c,false)


func _cf_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = 0.0 if id in ["animation+illusion","animation+air"] else float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _cf_wall(id,c,live)
		return
	if c.spec.form!="bolt":
		return
	match id:
		"animation+illusion","animation+air":
			live.launched = _bz_cargo(id,c,live) and not c.wake.is_empty() and c.wake.go>c.age and c.wake.from.is_finite() and not c.wake.dir.is_zero_approx()
		"illusion+animation":
			live.launched = _vw_piece(c,live) and live.projectile.school=="illusion"
		"air+animation":
			live.launched = c.thrown.is_empty() and c.fronts.size()==1 and c.fronts[0].from.is_finite()


func _cf_front(id: String,c: Node) -> Vector3:
	if id=="air+animation":
		return _rs_front("air+illusion",c)
	return Vector3.INF


func _cf_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if live.take=="cross" and live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)) and _cf_wall(id,c,live):
		live.entry = true
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
		if live.clear:
			_step_in_until = clock+roundi(HZ*1.18)
	if id in ["animation+illusion","animation+air"]:
		if live.take!="cross" and not c.thrown.is_empty():
			_vw_piece(c,live)
		if id=="animation+illusion" and not live.has("dressed"):
			for q: Dictionary in c.figures:
				if is_instance_valid(q.image) and q.image.visible and q.at.is_finite():
					live.dressed = c.figures.size()
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var proof := {}
	var tag := ""
	var focus := p.global_position
	match id:
		"animation+illusion":
			if _bz_cargo(id,c,live) and live.has("dressed") and c._touched.get(uid,false) and n.has("popped"):
				tag = "borrowed_coat"
				proof = {"figures":live.dressed,"kg":c.prop.kg}
		"illusion+animation":
			if c._real() and is_instance_valid(c.perch) and c.perch.get_meta(&"raised_by",0)==c.source.get_instance_id() and c.chair.body.collision_layer!=0 and not c.fooled.is_empty():
				tag = "still_life"
				proof = {"copies":c.fooled.size(),"stock":c.chair.body.get_instance_id()}
				focus = c.chair.at
		"air+animation":
			if c.spent and not c.kite.is_empty() and c.kite.f==foe and c.kite.phase=="wrapped" and c.home.blinded(foe) and n.get("wrapped")==uid:
				tag = "paper_kite"
				proof = {"flight":c.kite.flight,"remaining":c.kite.end-c.age}
				focus = c.kite.at
		"animation+air":
			if _bz_cargo(id,c,live) and c.swept.has(uid) and n.get("swept")==uid and n.has("sideways") and h.event.get_meta(&"gauge_body",false):
				tag = "lane_spinner"
				proof = {"lateral":n.sideways.length(),"kg":c.prop.kg}
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _cf_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	if id in CF_ROLL:
		if not live.has("roll_owner"):
			return -1
		var owner: int = live.owner
		live.owner = live.roll_owner
		var count := _cb_contacts(live.rolled,foe,live,contacts)
		live.owner = owner
		return count
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe or h.kind!="blunt":
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		var school := "air" if id in ["air+animation","animation+air"] else ("illusion" if id=="illusion+animation" and i==0 else "animation")
		if h.school!=school or (school=="illusion" and h.get_meta(&"force_order",-1)!=live.owner):
			return -1
	return live.hits.size()


func _cg_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	if id=="lightning+metal":
		foe.set_armor_pieces(["lorica"])
		live.plate_count = int(foe.armor_cells(["torso"]).on)
	else:
		foe.set_armor_pieces([])
	if live.take=="cross":
		live.mid = feet+Vector3.LEFT*(3.02 if id=="sound+lightning" else 2.61)


func _cg_start(id: String,c: Node,live: Dictionary) -> bool:
	var cross: bool = live.take=="cross"
	match id:
		"lightning+metal","lightning+nature","lightning+sound":
			return _bs_start("lightning+illusion",c,live,cross)
		"metal+lightning":
			return _bs_start("metal+illusion",c,live,cross)
		"nature+lightning":
			if cross:
				return _cd_wall("nature+illusion",c,false)
			return c.thrown.is_empty() and _cd_front("nature+illusion",c).is_finite()
		"sound+lightning":
			return _tu_wall("sound+fire",c) if cross else _tu_start("sound+fire",c,live,false)
	return false


func _cg_front(id: String,c: Node) -> Vector3:
	match id:
		"lightning+metal","lightning+nature","lightning+sound":
			return _bs_front(c)
		"nature+lightning":
			return _cd_front("nature+illusion",c)
		"sound+lightning":
			return _tu_front("sound+fire",c)
	return Vector3.INF


func _cg_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _cg_start(id,c,live)
		return
	live.launched = c.spec.form=="bolt" and _cg_start(id,c,live)


func _cg_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if live.take=="cross" and live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)):
		var ready := _bs_ready("metal+illusion",c,live) if id=="metal+lightning" else _cg_start(id,c,live)
		if ready:
			live.entry = true
			live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
			if live.clear:
				_step_in_until = clock+roundi(HZ*1.18)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var proof := {}
	var tag := ""
	var focus := p.global_position
	match id:
		"lightning+metal":
			for glow: Dictionary in c.glints:
				if is_instance_valid(glow.p) and glow.p.fighter==foe and glow.p==c.plate(foe) and n.get("conducted")==glow.p.part_name and glow.end>c.age and int(live.plate_count)>0:
					tag = "gilt_arc"
					proof = {"plate":live.plate_count,"charge":h.event.charge_e}
					focus = glow.p.to_global(glow.local)
					break
		"metal+lightning":
			for pin: Dictionary in c.changes.values():
				if pin.f==foe and pin.p==p and pin.charged and pin.weight>0.0 and pin.piece!=null and pin.piece.cast==c.cast_id and pin.piece.owner_id==live.owner and pin.piece in m.court.solid.lodged_on(foe) and c._attached(pin) and n.get("rod")==p.part_name:
					tag = "iron_rod"
					proof = {"kg":pin.weight,"charge":h.event.charge_e}
					focus = m.court.solid.world_xform(pin.piece).origin
					break
		"nature+lightning":
			if c.discharged and n.get("thorn")==p and not c.bursts.is_empty() and int(n.get("splinters",0))>0:
				for chip: SolidPieces.Piece in c.thrown:
					if chip.in_flight() and chip.caster==c.source and chip.cast==c.cast_id and chip.mat=="thorn" and chip.kind=="point":
						tag = "sap_burst"
						proof = {"splinters":n.splinters,"speed":chip.vel.length()}
						focus = chip.pos
						break
		"lightning+nature":
			for root: Node in c.knots:
				if is_instance_valid(root) and root.f==foe and not root.done and n.get("rooted")==uid and c.claimed.has(uid):
					tag = "copper_roots"
					proof = {"knots":c.knots.size(),"charge":h.event.charge_e}
					focus = root.anchor+UP*0.13
					break
		"sound+lightning":
			if c.cuffs.has(uid) and c.cuffs[uid].f==foe and c.cuffs[uid].end>c.age and n.get("primed")==uid:
				tag = "charged_sleeves"
				proof = {"charge":c.cuffs[uid].k,"remaining":c.cuffs[uid].end-c.age}
		"lightning+sound":
			# A later channel pulse clears first. Follow the live wave from this strike.
			var strike: Vector3 = c.first
			if live.take=="ray":
				strike = Vector3.INF
				for wave: Dictionary in c.waves:
					if wave.f==foe and wave.live and wave.r>0.0 and wave.at==n.get("warning",Vector3.INF) and wave.at==n.get("boom",Vector3.INF):
						strike = wave.at
						break
			if strike.is_finite() and c.answered.has(uid) and n.get("boom_hit")==uid and n.has("warning") and n.has("boom"):
				tag = "rolling_boom"
				proof = {"charge":h.event.charge_e,"delay":float(live.at.boom)-float(live.at.warning)}
				focus = strike
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _cg_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	if id.begins_with("lightning+"):
		return _bs_contacts("lightning+illusion",foe,live,contacts)
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if h.school!=id.get_slice("+",0):
			return -1
		if id=="metal+lightning" and (h.get_meta(&"measured_cast",-1)!=live.owner or h.charge_e<=0.0):
			return -1
		if id=="nature+lightning" and i>0:
			if h.kind!="point" or not h.get_meta(&"sap_chip",false):
				return -1
		elif h.kind!="blunt":
			return -1
	return live.hits.size()


func _ch_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	var cross: bool = live.take=="cross"
	match id:
		"metal+nature","nature+sound","sound+nature":
			foe.set_armor_pieces([])
		"nature+metal":
			foe.set_armor_pieces(["greaves"])
		_:
			foe.set_armor_pieces(["lorica","manica","greaves"])
	if cross:
		live.mid = feet+Vector3.LEFT*(3.02 if id.begins_with("sound+") else 2.61)
	if id=="metal+nature":
		var post := BoxShape3D.new()
		post.size = Vector3(1.31,2.49,0.26)
		var mark: Vector3 = live.mid if cross else feet
		var wood := Breakable.make(m.court,"ac_low_wall","wood",mark+Vector3.FORWARD*1.42,0.0,post,UP*1.24,[],{},false,0.62)
		wood.has_chunk_model = false
	if id=="sound+nature":
		var box := BoxShape3D.new()
		box.size = Vector3(0.51,1.07,0.39)
		var stock: Vector3 = (live.mid+Vector3.RIGHT*0.44 if cross else feet+Vector3.LEFT*0.56)+Vector3.BACK*0.83
		var bench := Breakable.make(m.court,"ac_low_wall","wood",stock,0.0,box,UP*0.54,[],{},false,0.39)
		bench.has_chunk_model = false
		live.ch_wood = bench


func _ch_family(id: String) -> String:
	return {"metal":"metal+lightning","nature":"nature+lightning","sound":"sound+lightning"}[id.get_slice("+",0)]


func _ch_launch(id: String,c: Node,live: Dictionary) -> void:
	_cg_launch(_ch_family(id),c,live)


func _ch_front(id: String,c: Node) -> Vector3:
	return _cg_front(_ch_family(id),c)


func _ch_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if live.take=="cross" and live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)):
		var ready := _bs_ready("metal+illusion",c,live) if id.begins_with("metal+") else _cg_start(_ch_family(id),c,live)
		if ready:
			live.entry = true
			live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
			if live.clear:
				_step_in_until = clock+roundi(HZ*1.18)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var proof := {}
	var tag := ""
	var focus := p.global_position
	match id:
		"metal+nature":
			for pin: Dictionary in c.changes.values():
				if pin.f==foe and pin.p==p and pin.weight>0.0 and pin.piece!=null and pin.piece.cast==c.cast_id and pin.piece.owner_id==live.owner and pin.piece in m.court.solid.lodged_on(foe) and c.tied.get(uid)==pin.id and c._attached(pin) and pin.has("support") and not pin.slack and n.has("leashed"):
					tag = "vine_leash"
					proof = {"kg":pin.weight,"span":pin.length}
					focus = pin.at
					break
		"nature+metal":
			for strap: Dictionary in c.straps:
				if strap.gear.f==foe and n.get("laced")==strap.gear.p and strap.gear.ad.on[strap.gear.ci] and c.seized.get(uid,0)>0 and strap.due>c.age:
					tag = "iron_briar"
					proof = {"plates":c.seized[uid],"distance":strap.at.distance_to(strap.knot)}
					focus = strap.at
					break
		"metal+sound":
			for wave: Dictionary in c.waves:
				if wave.f==foe and is_instance_valid(wave.piece) and wave.piece.is_inside_tree() and n.get("gong")==uid and n.get("plate_drop")==wave.piece.get_instance_id() and wave.r>0.0:
					tag = "bronze_gong"
					proof = {"plate":wave.piece.get_instance_id(),"radius":wave.r}
					focus = wave.at
					break
		"sound+metal":
			for bell: Dictionary in c.ringing:
				if not bell.gear.is_empty() and bell.gear.f==foe and n.get("ringing")==bell.id and c._live_bell(bell) and bell.end>c.age:
					tag = "ringing_iron"
					proof = {"plate":bell.id,"remaining":bell.end-c.age}
					focus = bell.at
					break
		"nature+sound":
			if c.planted and c.stage.has("stems") and c.stage.end>c.age and n.get("thorn")==p and n.has("hollow"):
				for stem: Dictionary in c.stage.stems:
					if is_instance_valid(stem.wood) and not stem.wood.broken and stem.wood.is_inside_tree():
						tag = "reed_drum"
						proof = {"stems":c.stage.stems.size(),"height":stem.h}
						focus = stem.at+UP*stem.h
						break
		"sound+nature":
			for bed: Dictionary in c.beds:
				if bed.wood==live.ch_wood and c._intact(bed) and c.charred.has(bed.wood.get_instance_id()) and n.has("sprouted"):
					tag = "waking_wood"
					proof = {"wood":bed.wood.get_instance_id(),"remaining":bed.end-c.age}
					focus = bed.at
					break
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _ch_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if id=="nature+sound" and i>0:
			if h.school!="sound" or not h.get_meta(&"reed_boom",false):
				return -1
		elif h.school!=id.get_slice("+",0):
			return -1
		if h.kind!="blunt" or (id.begins_with("metal+") and not h.get_meta(&"school_trial",false)):
			return -1
	return live.hits.size()


func _ci_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	if id=="gravity+time":
		live.drop_frames = 0
	if live.take=="cross":
		# Let the runner travel for longer than Recall's backstep, so both
		# sides of the rewind remain measurable against the start position.
		var gap := 4.13 if id=="space+time" else 2.56
		if id.begins_with("time+"):
			gap = 1.69 if id in ["time+gravity","time+life"] else 2.02
		if id=="gravity+time":
			gap = 1.95
		live.mid = feet+Vector3.LEFT*gap


func _ci_wall(id: String,c: Node,active: bool) -> bool:
	match id:
		"space+time":
			return _cb_wall("space+illusion",c,active)
		"gravity+time":
			return c.sky and not c.marks.is_empty() and c.marks.all(func(q: Dictionary) -> bool: return q.at.is_finite() and q.due>c.age)
		"life+time":
			return _bs_ready("metal+illusion",c,{}) if active else _bs_start("metal+illusion",c,{},true)
	return _cb_wall("time+illusion",c,active)


func _ci_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = float(c.cfg.arm_s)
		if id=="gravity+time" and not c.marks.is_empty():
			live.alarm = float(c.marks[0].due)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _ci_wall(id,c,false)
		return
	if id=="gravity+time":
		live.launched = c.spec.form=="bolt" and c.thrown.is_empty() and c.marks.size()==1 and _ci_wall(id,c,false)
	elif id=="space+time":
		_cb_launch("space+illusion",c,live)
	else:
		live.launched = c.spec.form=="bolt" and _vw_piece(c,live) and live.projectile.school==id.get_slice("+",0)


func _ci_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	if id=="space+time" and live.take!="cross" and not live.has("ci_step") and not c.marks.is_empty():
		# The movement belongs inside the 0.4 s warning, after the actual cast.
		live.ci_step = true
		# Let a walking step clear the spell's stillness threshold before it opens.
		_step_in_until = clock+roundi(HZ*0.30)
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if live.take=="cross" and live.launched and not live.has("clear"):
		var enter_at := float(live.alarm)*0.33 if id=="gravity+time" else maxf(0.79,float(live.alarm))
		if id=="space+time":
			enter_at = float(live.alarm)+0.058
		if c.age>=enter_at and _ci_wall(id,c,true):
			live.entry = true
			live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
			if live.clear:
				_step_in_until = clock+roundi(HZ*(1.49 if id=="space+time" else 1.18))
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var proof := {}
	var tag := ""
	var focus := p.global_position
	match id:
		"space+time":
			for trace: Dictionary in c.echoes:
				if n.get("recalled",Vector3.INF)==trace.to and n.has("opened") and trace.from.distance_to(trace.to)>=float(c.cfg.still_m) and h.event.has_meta(&"exit_point"):
					tag = "recall"
					proof = {"distance":trace.from.distance_to(trace.to),"lag":Tuning.f("combo.recall.lag_s")}
					focus = trace.to+UP*0.51
					break
		"time+space":
			if c.mouths.has(uid):
				var mouth: Dictionary = c.mouths[uid]
				if mouth.f==foe and not mouth.spent and mouth.due>c.age and c.clockwork.speed(foe)<1.0 and n.get("sinking",Vector3.INF)==mouth.at:
					tag = "slow_chute"
					proof = {"depth":1.0-c.clockwork.speed(foe),"delay":mouth.due-mouth.born}
					focus = mouth.at+UP*0.27
		"gravity+time":
			for field: Dictionary in c.fields:
				if c.sky and field.end>c.age and field.has("core") and c.clockwork.speed(foe)<1.0 and n.has("lens") and n.has("landed") and field.core.distance_to(foe.torso.global_position)<float(field.radius):
					tag = "dilation"
					proof = {"depth":1.0-c.clockwork.speed(foe),"delay":field.due-field.born}
					focus = field.core
					break
		"time+gravity":
			if c.banks.has(uid):
				var bank: Dictionary = c.banks[uid]
				if bank.f==foe and bank.speed>0.0 and c.clockwork.speed(foe)<1.0 and bank.q.end>c.age and n.get("winding")==uid:
					tag = "late_crush"
					proof = {"depth":1.0-c.clockwork.speed(foe),"speed":bank.speed}
					focus = bank.q.a
		"life+time":
			for stump: Dictionary in c.stumps:
				if stump.f==foe and not stump.kind and not stump.cut and not stump.spent and n.get("planted",Vector3.INF)==stump.a and stump.replay>c.age:
					tag = "second_spring"
					proof = {"delay":stump.replay-stump.born,"remaining":stump.replay-c.age}
					focus = stump.a+UP*0.28
					break
		"time+life":
			if c.tendrils.has(uid):
				var leaf: Dictionary = c.tendrils[uid]
				if leaf.f==foe and leaf.p==p and leaf.end>c.age and n.get("coated")==uid and c.clockwork.speed(foe)<1.0:
					tag = "green_hour"
					proof = {"depth":1.0-c.clockwork.speed(foe),"remaining":leaf.end-c.age}
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _ci_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe or h.kind!="blunt":
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		var school := id.get_slice("+",0)
		if i>0 and id in ["time+space","time+gravity"]:
			school = id.get_slice("+",1)
		if h.school!=school or not h.get_meta(&"school_trial",false):
			return -1
		if id=="life+time" and i==0 and h.get_meta(&"living_scale",-1)!=live.owner:
			return -1
	return live.hits.size()


func _cj_ink(id: String,live: Dictionary) -> void:
	# Complete the older stroke. For the other order keep the pen down.
	var rival: CasterInput = m.inputs[1]
	rival.press(rival.wand_hand())
	for move: Vector2 in [Vector2(45,-19),Vector2(-26,31),Vector2(47,39),Vector2(11,-40)]:
		rival.look(move)
		await Kit.steps(self,1)
	live.rival_line = rival.stroke
	if id=="psychic+time":
		rival.unpress(rival.wand_hand())


func _cj_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces(["lorica","manica"] if id=="time+lightning" else [])
	if live.take=="cross":
		var gap := 1.72 if id.begins_with("time+") else 2.56
		if id=="levitation+time":
			gap = 2.93
		if id=="time+lightning":
			# Start outside the 1.79 m conducting field. A real step may
			# meet its rim before the direct clock blow at the inner row.
			gap = 2.17
		live.mid = feet+Vector3.LEFT*gap
	elif id=="blood+time":
		live.aim_arm = foe.head
	if id=="time+blood":
		# Existing wound only. The strike and the newly trapped drops are observed separately.
		foe.by_name.shinL.bleed = 3.31
		foe.by_name.shinR.bleed = 2.21
	if id in ["psychic+time","time+psychic"]:
		close.cull_mask = MagisterCam.view_mask(m.wizard(0).f.slot)


func _cj_wall(id: String,c: Node,active: bool) -> bool:
	match id:
		"levitation+time":
			return _cb_wall("levitation+illusion",c,active)
		"blood+time":
			return _cd_wall("blood+illusion",c,active)
		"psychic+time":
			return _cd_wall("psychic+illusion",c,active)
		"light+time":
			return c.posts.size()>=3 and c.age<c.spec.duration_s and c.posts.all(func(p: Vector3) -> bool: return p.is_finite())
		"lightning+time":
			return _bs_start("lightning+illusion",c,{},true)
	return _cb_wall("time+illusion",c,active)


func _cj_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = 0.0 if id=="psychic+time" else float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _cj_wall(id,c,false)
		return
	if c.spec.form!="bolt":
		return
	match id:
		"levitation+time":
			_cb_launch("levitation+illusion",c,live)
		"light+time":
			_cd_launch("light+illusion",c,live)
		"lightning+time":
			live.launched = _bs_start("lightning+illusion",c,live,false)
		_:
			live.launched = _vw_piece(c,live) and live.projectile.school==id.get_slice("+",0)


func _cj_front(id: String,c: Node) -> Vector3:
	match id:
		"levitation+time":
			return _cb_front("levitation+illusion",c)
		"light+time":
			return _cd_front("light+illusion",c)
		"lightning+time":
			return _bs_front(c)
	return Vector3.INF


func _cj_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if id=="psychic+time" and _vw_turn and live.entry and float(live.before.x)-foe.torso.global_position.x>0.45:
		_vw_turn = false
	if live.take=="cross" and live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)) and _cj_wall(id,c,true):
		live.entry = true
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
		if live.clear:
			_step_in_until = clock+roundi(HZ*1.18)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var proof := {}
	var tag := ""
	var focus := p.global_position
	match id:
		"levitation+time":
			for q: Dictionary in c.pending:
				if q.material=="levitation" and q.due>c.age and q.k>0.0 and q.at==n.get("recorded",Vector3.INF):
					tag = "hanging_beat"
					proof = {"delay":q.due-c.age,"share":q.k}
					focus = q.at
					break
		"time+levitation":
			if c.light.has(uid) and c.light[uid].f==foe and n.get("feather")==uid and c.light[uid].end>c.age and c.clockwork.speed(foe)<1.0:
				tag = "feather_clock"
				proof = {"depth":1.0-c.clockwork.speed(foe),"remaining":c.light[uid].end-c.age}
		"blood+time":
			if n.get("opened")==uid and float(n.get("promised",0.0))>0.0 and h.event.get_meta(&"red_eye",-1)==live.owner and c.receipts.has(uid):
				for q: Dictionary in c.remits:
					if q.p==p and q.due>c.age and q.flow>0.0 and p.bleed>0.0:
						tag = "red_rebate"
						proof = {"flow":q.flow,"bleed":p.bleed,"delay":q.due-q.born}
						break
		"time+blood":
			if c.trails.has(uid) and c.trails[uid].f==foe and int(n.get("opened",0))>0 and n.has("beads") and c.clockwork.speed(foe)<1.0:
				for q: Dictionary in c.beads:
					if q.fall<0.0 and q.w>0.0:
						tag = "hanging_drops"
						proof = {"depth":1.0-c.clockwork.speed(foe),"beads":c.beads.size(),"cuts":c.trails[uid].parts.size()}
						focus = q.at
						break
		"psychic+time","time+psychic":
			var prior := id=="psychic+time"
			var rival: CasterInput = m.inputs[1]
			var line: Stroke = live.get("rival_line")
			if line!=null and c.readings.has(uid) and line==(rival.last_completed_line if prior else rival.stroke):
				var q: Dictionary = c.readings[uid]
				if q.f==foe and q.line==line.get_instance_id() and q.count==line.size() and q.count>=2 and q.layer==MagisterCam.caster_layer(c.source.slot) and q.mesh.layers==q.layer and n.get("replay" if prior else "reading")==uid:
					if (prior and n.get("brow")==p) or (not prior and rival.drawing and n.get("listening")==uid and c.clockwork.speed(foe)<1.0):
						tag = "hindsight" if prior else "foresight"
						proof = {"points":q.count,"layer":q.layer,"prior":prior}
		"arcane+time":
			if c.seals.has(uid):
				var q: Dictionary = c.seals[uid]
				if q.f==foe and q.bound and q.due>c.age and q.at==n.get("anchor",Vector3.INF) and h.event.get_meta(&"force_order",-1)==live.owner:
					tag = "backpull"
					proof = {"delay":q.due-c.age,"axis":q.axis.length()}
					focus = q.at
		"time+arcane":
			for q: Dictionary in c.pockets:
				if q.seal>c.age and q.end>q.seal and n.has("skin") and c.clockwork.speed(foe)<1.0 and is_instance_valid(c.watch) and c in c.watch.blade_walls:
					tag = "second_seal"
					proof = {"seal":q.seal-c.age,"depth":1.0-c.clockwork.speed(foe)}
					break
		"light+time":
			if n.get("delayed")==uid and n.get("pit")==p and c.viewers.has(uid) and c.viewers[uid].f==foe and c.viewers[uid].end>c.age and h.event.heat>0.0:
				tag = "stale_light"
				proof = {"lag":c.viewers[uid].end-c.age,"heat":h.event.heat}
		"time+light":
			for q: Dictionary in c.faces:
				if q.f==uid and n.has("printed") and n.has("flash") and q.end>c.age and not q.parts.is_empty() and c.clockwork.speed(foe)<1.0:
					tag = "amber_print"
					proof = {"depth":1.0-c.clockwork.speed(foe),"bones":q.parts.size()}
					focus = q.at
					break
		"lightning+time":
			for q: Dictionary in c.marks:
				if q.due>c.age and q.at==n.get("warning",Vector3.INF) and h.event.charge_e>0.0:
					tag = "double_strike"
					proof = {"delay":q.due-q.born,"charge":h.event.charge_e}
					focus = q.point
					break
		"time+lightning":
			if int(c.tapped.get(uid,0))>0 and n.has("shock") and not c.sparks.is_empty() and c.clockwork.speed(foe)<1.0:
				for hit: Dictionary in live.hits:
					if hit.queued and hit.event.get_meta(&"amber_charge",false) and hit.event.charge_e>0.0:
						tag = "arc_cage"
						proof = {"depth":1.0-c.clockwork.speed(foe),"charge":hit.event.charge_e,"taps":c.tapped[uid]}
						focus = hit.limb.global_position
						break
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _cj_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe or not h.get_meta(&"school_trial",false):
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		var school := id.get_slice("+",0)
		var kind := "cut" if school=="blood" else ("burn" if school in ["light","lightning"] else "blunt")
		if id=="time+lightning" and h.get_meta(&"amber_charge",false):
			school = "lightning"
			kind = "burn"
		if h.school!=school or h.kind!=kind:
			return -1
	return live.hits.size()


func _cl_spare_iron(at: Vector3) -> Breakable.Piece:
	var chip := Breakable.Piece.new()
	chip.collision_layer = Breakable.LAYER_RUBBLE
	chip.collision_mask = VoxelPart.LAYER_WORLD
	chip.mass = 0.72
	chip.set_meta(&"kind","iron")
	var body := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE*0.126
	body.shape = box
	chip.add_child(body)
	var model := VoxelShape.new()
	chip.add_child(model)
	model.set_cubes([VoxelShape.cube(Vector3.ZERO,0.126,Color("99bedc"),0.47)])
	m.court.add_child(chip)
	chip.add_to_group(&"ammo")
	chip.global_position = at
	Breakable.pieces.append(chip)
	return chip


func _cl_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	var cross: bool = live.take=="cross"
	var plated := id in ["alchemy+time","time+alchemy"]
	foe.set_armor_pieces(["lorica","manica","greaves"] if plated else [])
	if cross:
		var gap := 1.74 if id.begins_with("time+") else 2.55
		match id:
			"time+nature":
				# Enter the actual thorn perimeter before reaching the inner clock row.
				gap = 2.76
			"time+sound":
				# Walk the last step into the teeth of the clock before
				# the widening bass ring can push the walker clear.
				gap = 1.37
			"metal+time":
				# Leave room on camera for the pin's full one-second wait and recoil.
				gap = 2.03
			"alchemy+time","sound+time":
				gap = 2.93
			"space+light":
				gap = 2.42
		live.mid = feet+Vector3.LEFT*gap
	match id:
		"animation+time":
			_bz_stage("animation+ice",foe,live,feet)
		"time+animation":
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.74,0.63,0.49)
			var at := feet+Vector3.FORWARD*1.08
			var seat := Breakable.make(m.court,"ac_low_wall","wood",at,0.0,shape,UP*0.34,[],{},false,0.31)
			seat.has_chunk_model = false
			live.seat_id = seat.get_instance_id()
		"sound+time":
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.26,2.84,2.11)
			var wall := Breakable.make(m.court,"ac_low_wall","stone",feet+Vector3.RIGHT*2.12,0.0,shape,UP*1.42,[],{},false)
			wall.has_chunk_model = false
			live.reflector = wall
		"light+space","space+light":
			var lamp := OmniLight3D.new()
			lamp.name = "ReadingLantern"
			lamp.light_energy = 12.0 if id=="light+space" else 9.0
			m.court.add_child(lamp)
			lamp.global_position = feet+Vector3.LEFT*3.12+UP*1.66 if id=="light+space" else m.wizard(0).f.torso.global_position+Vector3.RIGHT*1.16
			if live.take=="ray":
				# Match the courtyard's actual torch, including its mounting
				# height and falloff. Its pool must leave the cast legible.
				lamp.light_color = Color(1.0,0.62,0.3)
				lamp.light_energy = Tuning.f("court.torch_energy")
				lamp.omni_range = Tuning.f("court.torch_range_m")
				lamp.omni_attenuation = 1.4
				lamp.global_position.y = Tuning.f("court.torch_y_m")+0.5
			live.lantern = lamp


func _cl_wall(id: String,c: Node,live: Dictionary,active: bool) -> bool:
	match id:
		"nature+time":
			return _cd_wall("nature+illusion",c,active)
		"metal+time":
			return _bs_ready("metal+illusion",c,live) if active else _bs_start("metal+illusion",c,live,true)
		"alchemy+time":
			return _cd_wall("alchemy+illusion",c,active)
		"animation+time":
			return _cf_wall("animation+illusion",c,live)
		"sound+time":
			return _tu_wall("sound+fire",c)
		"light+space":
			return c.posts.size()>=3 and c.age<c.spec.duration_s and c.posts.all(func(p: Vector3) -> bool: return p.is_finite())
		"space+light":
			return _cb_wall("space+illusion",c,active)
	return _cb_wall("time+illusion",c,active)


func _cl_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = 0.0 if id=="animation+time" else float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _cl_wall(id,c,live,false)
		return
	if c.spec.form!="bolt":
		return
	match id:
		"nature+time","metal+time":
			_ch_launch(id,c,live)
		"alchemy+time":
			_cd_launch("alchemy+illusion",c,live)
		"animation+time":
			_cf_launch("animation+illusion",c,live)
		"sound+time":
			live.launched = _tu_start("sound+fire",c,live,false)
		"light+space":
			_cd_launch("light+illusion",c,live)
		"space+light":
			_cb_launch("space+illusion",c,live)
		_:
			live.launched = _vw_piece(c,live) and live.projectile.school=="time"


func _cl_front(id: String,c: Node) -> Vector3:
	match id:
		"nature+time":
			return _cd_front("nature+illusion",c)
		"sound+time":
			return _tu_front("sound+fire",c)
		"light+space":
			return _cd_front("light+illusion",c)
	return Vector3.INF


func _cl_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	# Rubble freezes after resting for a second. Drop one loose chip
	# as the shot starts or the walker starts crossing the armed row.
	# It must travel and be claimed by the magnet through normal physics.
	if id=="time+metal" and not live.has("iron_id") and (live.take!="cross" or live.entry):
		var iron_at := foe.torso.global_position+Vector3.BACK*1.09
		if live.take=="cross":
			# Leave loose metal in the row itself. The spare behind
			# the runner stands outside the first magnet's reach.
			iron_at = live.mid+UP*1.01+Vector3.BACK*0.72
		var loose := _cl_spare_iron(iron_at)
		live.iron_id = loose.get_instance_id()
	if id=="animation+time" and live.take!="cross" and not c.thrown.is_empty():
		_vw_piece(c,live)
	if live.take=="cross" and live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)) and _cl_wall(id,c,live,true):
		live.entry = true
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
		if live.clear:
			_step_in_until = clock+roundi(HZ*1.18)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var proof := {}
	var tag := ""
	var focus := p.global_position
	match id:
		"time+nature":
			if n.has("hedge") and c.clockwork.speed(foe)<1.0:
				for q: Dictionary in c.roots:
					if q.end>c.age and q.grow>0.0 and c.age>q.born and c.court.solid.blade_walls.has(c):
						tag = "thorn_year"
						proof = {"depth":1.0-c.clockwork.speed(foe),"stems":c.roots.size(),"growth":minf(1.0,(c.age-q.born)/q.grow)}
						break
		"nature+time":
			if c.coils.has(uid) and n.get("loose")==uid:
				var q: Dictionary = c.coils[uid]
				if q.f==foe and q.end>c.age and is_instance_valid(q.knot) and not q.knot.done and q.knot.look.slow<1.0:
					tag = "growth_rings"
					proof = {"remaining":q.end-c.age,"turns":q.knot.look.turns,"drag":1.0-q.knot.look.slow}
					focus = q.at+UP*0.29
		"time+metal":
			if c.magnets.has(uid) and c.magnets[uid].f==foe and n.get("magnet")==uid and c.clockwork.speed(foe)<1.0:
				for q: Dictionary in c.cargo.values():
					if q.target.f==foe and is_instance_valid(q.b) and q.b.mass>0.0 and c.used.has(q.id) \
							and q.id==live.get("iron_id",-1) and q.b.get_meta(&"hour_debris",null)==c and not q.b.freeze \
							and q.b.linear_velocity.z<0.0:
						tag = "lodestone_hour"
						proof = {"depth":1.0-c.clockwork.speed(foe),"mass":q.b.mass,"gathered":q.target.count}
						focus = q.b.global_position
						break
		"metal+time":
			if n.get("stored")==uid and n.has("whump") and c.paid.has(uid) and not c.pending.has(uid) and h.event.get_meta(&"stored_shove",false) and float(n.get("speed",0.0))>0.0:
				tag = "stored_shove"
				proof = {"speed":n.speed,"delay":float(live.at.whump)-float(live.at.stored)}
		"alchemy+time","time+alchemy":
			if c.wear.claims.has(uid):
				var q: Dictionary = c.wear.claims[uid]
				var cell: Dictionary = q.lease
				if q.end>c.age and cell.f==foe and cell.p==n.get("rust_plate") and cell.ad.get("rust_owner",-1)==live.owner and cell.ad.get("forge_owner",-1)==live.owner and cell.ad.on[cell.ci]:
					if id=="alchemy+time" and h.event.get_meta(&"transmute_owner",-1)==live.owner:
						tag = "rust_chain"
						proof = {"iron":int(cell.ad.alive),"duration":q.end-c.age}
					elif id=="time+alchemy" and c.clockwork.speed(foe)<1.0:
						tag = "rust_hour"
						proof = {"iron":int(cell.ad.alive),"depth":1.0-c.clockwork.speed(foe)}
					focus = cell.p.to_global(cell.lp)
		"time+animation":
			if n.has("wound") and n.has("ticks") and c.clockwork.speed(foe)<1.0:
				for q: Dictionary in c.seats:
					if is_instance_valid(q.b) and q.b.get_meta(&"ord_woken_prop",null)==c and q.tick>=0 and q.zone in c.pockets and q.b.mass>0.0:
						tag = "clockwork_swing"
						proof = {"depth":1.0-c.clockwork.speed(foe),"mass":q.b.mass,"ticks":n.ticks}
						focus = q.b.global_position
						break
		"animation+time":
			if _bz_cargo(id,c,live) and n.has("scattered") and not c.pile.is_empty() and c.pile.end>c.age and c.pile.parts.size()==6 and c.pile.parts.all(func(b: Variant) -> bool: return is_instance_valid(b) and b.get_meta(&"ord_woken_prop",null)==c):
				tag = "second_charge"
				proof = {"parts":c.pile.parts.size(),"mass":c.prop.kg,"delay":c.pile.end-c.age}
				focus = c.pile.at
		"time+sound":
			if n.has("low_ring") and c.clockwork.speed(foe)<1.0:
				for q: Dictionary in c.waves:
					if q.r>0.0 and q.zone in c.pockets and q.r<q.end:
						tag = "amber_wave"
						proof = {"depth":1.0-c.clockwork.speed(foe),"radius":q.r}
						break
		"sound+time":
			if n.has("listening") and is_instance_valid(live.reflector):
				for q: Dictionary in c.echoes:
					if q.ready>c.age and q.wall==live.reflector.get_rid() and q.axis.dot(c.flat_aim())<0.0 and c._present(q):
						tag = "wall_return"
						proof = {"delay":q.ready-c.age,"distance":q.from.distance_to(p.global_position)}
						focus = q.from.lerp(p.global_position,0.44)
						break
		"light+space":
			for q: Dictionary in c.waiting:
				if q.f==foe and q.due>c.age and q.lamp.body==live.lantern and q.to==n.get("chosen",Vector3.INF) and n.get("pit")==p and h.event.heat>0.0:
					tag = "spotlight_exit"
					proof = {"heat":h.event.heat,"distance":q.at.distance_to(q.to),"lux":q.lamp.lux}
					focus = q.at.lerp(q.to,0.41)+UP*0.71
					break
		"space+light":
			if c.fuel.get("body")==live.lantern and n.has("fed") and n.get("lit")==uid:
				for q: Dictionary in c.fields:
					if q.fed and q.end>c.age and foe in q.lit and not q.rays.is_empty() and q.exit==h.event.get_meta(&"exit_point",Vector3.INF):
						tag = "light_pipe"
						proof = {"flux":c.fuel.lux,"distance":q.exit.distance_to(p.global_position),"rays":q.rays.size()}
						focus = q.exit.lerp(p.global_position,0.48)
						break
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _cl_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe or not live.hits[i].queued:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if id!="nature+time" and not h.get_meta(&"school_trial",false):
			return -1
		if id=="metal+time" and not h.get_meta(&"stored_shove",false):
			return -1
		if id=="alchemy+time" and h.get_meta(&"transmute_owner",-1)!=live.owner:
			return -1
		if id=="animation+time":
			if h.school!=("time" if i==0 else "animation") or h.kind!="blunt":
				return -1
		elif id=="light+space" and i>0:
			if h.school!="space" or h.kind!="blunt" or not live.notes.has("landing"):
				return -1
		elif h.school==id.get_slice("+",0):
			if h.kind!=("burn" if id in ["space+light","light+space"] else "blunt") and not (id=="nature+time" and h.kind=="cut" and live.notes.has("scratched")):
				return -1
		elif not (id in ["time+nature","time+metal","time+animation","time+sound"] and h.school==id.get_slice("+",1) and h.kind==("cut" if id=="time+nature" else "blunt")):
			return -1
	return live.hits.size()


func _cn_blood(foe: Fighter,live: Dictionary) -> void:
	# Let an actual bleed deposit a donor-specific mark well before the cast.
	var start: Vector3 = live.cn_start
	foe.teleport(start+Vector3.LEFT*3.16,true)
	await Kit.steps(self,11)
	var before := foe.blood
	foe.torso.bleed = 0.74
	await Kit.steps(self,HZ/3)
	foe.torso.bleed = 0.0
	await Kit.steps(self,HZ/5)
	check(foe.blood<before,"cn paid return mark "+String(live.take))
	foe.teleport(start,true)
	await Kit.steps(self,12)


func _cn_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var cross: bool = live.take=="cross"
	var source_at: Vector3 = m.wizard(0).f.torso.global_position.slide(UP)
	foe.set_armor_pieces(["lorica","manica"] if id in ["alchemy+space","space+alchemy"] else [])
	if id=="space+animation":
		_bz_stage("animation+ice",foe,live,feet)
	if cross:
		var gap := 2.5
		match id:
			"levitation+space","alchemy+space":
				gap = 2.93
			"space+animation":
				gap = 3.2
		live.mid = feet+Vector3.LEFT*gap
	elif id in ["blood+space","psychic+space"]:
		live.aim_arm = foe.head
	match id:
		"blood+space":
			live.cn_start = feet
		"space+blood":
			# Provide an actual pre-existing wound as in the native drain test.
			foe.torso.bleed = 1.13
		"space+alchemy":
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.76,1.46,0.54)
			var backing := Vector3.BACK*1.14 if live.take=="ray" else Vector3.LEFT*0.76
			var slab := Breakable.make(m.court,"ac_low_wall","wood",source_at+backing,0.0,shape,UP*0.73,[],{},false)
			slab.has_chunk_model = false
			live.wood = slab
		"animation+space":
			# Keep the two real crates as the only two available containers in this lane.
			for b: Breakable in Breakable.all.duplicate():
				if not is_instance_valid(b) or not b.is_inside_tree() or not m.court.is_ancestor_of(b) or not Stock._accept(b,false):
					continue
				for word: String in ["cupboard","chest","barrel","coffer","trunk","cabinet","crate","drawer","shelf","box"]:
					if b.model.contains(word) and b.global_position.distance_to(feet)<16.3:
						Stock.take({"body":b})
						break
			live.bz_stock = []
			# Keep the exit beyond the rival in the open lane. The column
			# by the former side exit hid the ejected body from the wand.
			var far := feet+Vector3.RIGHT*3.82 if live.take=="ray" else feet+Vector3.FORWARD*3.82
			for where: Vector3 in [source_at+Vector3.FORWARD*1.1,far]:
				var shape := BoxShape3D.new()
				shape.size = Vector3(0.47,0.72,0.48)
				var item := Breakable.make(m.court,"ac_low_wall","wood",where,0.0,shape,UP*0.37,[],{},false,0.31)
				item.has_chunk_model = false
				item.model = "hub_crate"
				live.bz_stock.append(item.get_instance_id())


func _cn_wall(id: String,c: Node,live: Dictionary,active: bool) -> bool:
	match id:
		"levitation+space":
			return _cb_wall("levitation+illusion",c,active)
		"psychic+space":
			return _cd_wall("psychic+illusion",c,active)
		"blood+space":
			return _cd_wall("blood+illusion",c,active)
		"alchemy+space":
			return _cd_wall("alchemy+illusion",c,active)
		"animation+space":
			return _cf_wall("animation+illusion",c,live)
		"space+animation":
			if active:
				return live.has("cn_shipments") and c.walkers.any(func(b: Variant) -> bool: return is_instance_valid(b) and not b.dead and b.pilot==c.source and b.pair==c and live.cn_shipments.has(b.origin_id))
	return _cb_wall("space+illusion",c,active)


func _cn_launch(id: String,c: Node,live: Dictionary) -> void:
	if id=="space+animation" and live.take=="cross":
		# Three separate gates may each claim real stock. Identify all
		# available matter before the chime, including secondary pieces.
		const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
		const Growth := preload("res://scripts/duel/pairs/growth.gd")
		live.cn_offer = {}
		for b: Breakable in Breakable.all:
			if not is_instance_valid(b) or not b.is_inside_tree() or b.family=="tile" or not m.court.is_ancestor_of(b) or not Stock._accept(b,false):
				continue
			var box := Growth.box_of(b)
			if box.size.length()<0.09 or box.get_center().distance_to(c.ev.tip)>float(Tuning.value("combo.animation").prop_reach):
				continue
			var litres := b.litres_total if b.litres_total>0.0 else box.get_volume()*127.0
			live.cn_offer[b.get_instance_id()] = litres*float(Breakable.KINDS[b.kind].density)
		for chip: Variant in Breakable.pieces:
			if is_instance_valid(chip) and chip is Breakable.Piece and chip.is_inside_tree() and not chip.is_queued_for_deletion() and m.court.is_ancestor_of(chip) and chip.collision_layer!=0 and not Stock._busy_piece(chip) and chip.get_meta(&"kind","") in Stock.FUEL:
				live.cn_offer[chip.get_instance_id()] = chip.mass
	if live.take=="cross":
		live.alarm = 0.0 if id in ["animation+space","psychic+space"] else float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _cn_wall(id,c,live,false)
		return
	if c.spec.form!="bolt":
		return
	match id:
		"levitation+space":
			_cb_launch("levitation+illusion",c,live)
		"alchemy+space":
			_cd_launch("alchemy+illusion",c,live)
		"animation+space":
			_cf_launch("animation+illusion",c,live)
		_:
			if id.begins_with("space+"):
				_cb_launch("space+illusion",c,live)
			else:
				live.launched = _vw_piece(c,live) and live.projectile.school==id.get_slice("+",0)


func _cn_front(id: String,c: Node) -> Vector3:
	return _cb_front("levitation+illusion",c) if id=="levitation+space" else Vector3.INF


func _cn_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if id=="psychic+space" and _vw_turn and live.entry and float(live.before.x)-foe.torso.global_position.x>0.45:
		_vw_turn = false
	if id=="alchemy+space" and live.take=="cross" and c.spent:
		# On a Wall the floor disc opens at arming. Keep the actual hatch
		# and falling stone receipts, then require a separate physical
		# hollowing of worn gear on the rival entering after the chime.
		if not c.hatch.is_empty() and c.hatch.from==n.get("disc") and c.hatch.at==n.get("hatch") and c.hatch.kg>0.0 and c.hatch.due>c.age:
			live.cn_hatch = c.hatch.kg
		if live.has("cn_hatch") and int(n.get("dropped",0))>0 and not c.rubble.is_empty():
			live.cn_stones = c.rubble.size()
	if id=="space+animation" and not live.has("cn_parcel") and not c.marks.is_empty():
		# Observe the actual reservation before dispatch, while the prop
		# is still a target. The yard can offer closer stock than the bench.
		var stock: Dictionary = c.entry
		var from_body: Variant = stock.get("body")
		if is_instance_valid(from_body) and from_body.is_inside_tree() and from_body.collision_layer!=0 and c.court.is_ancestor_of(from_body) and stock.kg>0.0:
			live.cn_parcel = from_body.get_instance_id()
			live.cn_mass = stock.kg
			live.cn_gates = []
			for mark: Dictionary in c.marks:
				if not mark.gate.is_empty() and mark.due>c.age and mark.gate.passes==0:
					live.cn_gates.append(mark.gate)
	if id=="levitation+space" and live.take=="ray":
		# Back out of the real exit on foot while maintaining the paid hold.
		var gap: float = c.source.torso.global_position.distance_to(foe.torso.global_position)
		m.inputs[0].move_axis = Vector2(0.0,-1.0) if c.held>=0.0 and c.spent and gap<4.8 and c.age<1.43 else Vector2.ZERO
	if id=="animation+space" and live.take!="cross" and not c.thrown.is_empty():
		_vw_piece(c,live)
	if live.take=="cross" and live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)) and _cn_wall(id,c,live,true):
		live.entry = true
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
		if live.clear:
			_step_in_until = clock+roundi(HZ*1.18)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var proof := {}
	var tag := ""
	var focus := p.global_position
	match id:
		"levitation+space":
			if c.spent and n.get("carried")==uid and n.get("kept_motion",false) and n.exit.is_finite() and live.hits.size()==1:
				tag = "sender_mine"
				proof = {"distance":live.before.slide(UP).distance_to(n.exit)}
		"space+levitation":
			if n.get("lifted")==uid and n.get("carried")==uid and float(n.get("rise",0.0))>0.0:
				for q: Dictionary in c.fields:
					if q.seat.get("f")==foe and q.seat.passed and q.gate.passes>0:
						tag = "lift_carry"
						proof = {"rise":n.rise,"distance":q.to.distance_to(q.seat.base)}
						break
		"psychic+space":
			if n.get("swapped")==uid and c.behind_view(foe,c.source) and h.event.get_meta(&"mind_cast",-1)==c.cast_id and c.viewers[uid].end>c.age:
				tag = "swapped_eyes"
				proof = {"remaining":c.viewers[uid].end-c.age}
		"space+psychic":
			if n.get("connected")==uid and c.joins(foe,c.source) and c.joins(c.source,foe):
				var q: Dictionary = c.links[uid]
				tag = "gaze_tunnel"
				proof = {"remaining":q.end-c.age,"distance":q.a.distance_to(q.b)}
				focus = q.a.lerp(q.b,0.61)
		"blood+space":
			if h.event.get_meta(&"red_eye",-1)==live.owner and n.has("returning"):
				for q: Dictionary in c.routes:
					if q.f==foe and q.stain.get("donor")==uid and q.due>c.age and q.stain.v>0.0 and q.base.distance_to(q.to)>0.0:
						tag = "blood_return"
						proof = {"distance":q.base.distance_to(q.to),"blood":q.stain.v,"delay":q.due-c.age}
						focus = q.base.lerp(q.to,0.39)+UP*0.62
						break
		"space+blood":
			if c.sent>0.0 and c.poured>0 and n.has("poured") and c.outlet.is_finite() and h.event.get_meta(&"siphon_id",-1)==live.owner:
				for q: Dictionary in c.links.values():
					if q.p==p and q.f==foe and q.end>c.age:
						tag = "wound_siphon"
						proof = {"blood":c.sent,"drops":c.poured,"distance":p.global_position.distance_to(c.outlet)}
						break
		"alchemy+space":
			for q: Dictionary in c.shells:
				if q.has("gear") and q.gear.f==foe and q.gear.p==p and q.kg>0.0 and q.gear.ad.has("hollow_cells") and q.end>c.age:
					if live.take=="cross":
						if not live.has("cn_stones") or n.get("hollow")!=p.get_instance_id():
							continue
					elif c.hatch.is_empty():
						continue
					tag = "hollow_cover"
					proof = {"mass":q.kg,"cells":q.gear.ad.hollow_cells.size(),"remaining":q.end-c.age}
					if live.take=="cross":
						proof.stones = live.cn_stones
						proof.disc = live.cn_hatch
					break
		"space+alchemy":
			if c.entry.get("body")==live.wood and n.get("donor")=="wood" and n.has("exchanged"):
				for q: Dictionary in c.swaps:
					if q.f==foe and q.p==p and q.end>c.age and q.kg!=0.0 and not q.patch.is_empty():
						tag = "material_swap"
						proof = {"mass":absf(q.kg),"cells":q.patch.size(),"remaining":q.end-c.age}
						break
		"animation+space":
			if _bz_cargo(id,c,live):
				for q: Dictionary in c.trips:
					if q.f==foe and q.ready>c.age and is_instance_valid(q.body) and q.body.get_instance_id()==n.get("door") and n.door==live.bz_stock[1]:
						tag = "furniture_door"
						proof = {"delay":q.ready-c.age,"distance":q.at.distance_to(q.lip),"mass":c.prop.kg}
						focus = q.at.lerp(q.lip,0.45)
						break
		"space+animation":
			var origin: int = h.event.get_meta(&"origin_piece",-1)
			if live.take=="cross" and live.get("cn_shipments",{}).has(origin) and live.cn_offer.has(origin) and live.has("cn_gates"):
				var cargo: Dictionary = live.cn_shipments[origin]
				if cargo.gate.passes==1 and cargo.gate in live.cn_gates and is_equal_approx(cargo.mass,live.cn_offer[origin]) and n.has("ram"):
					tag = "freight_gate"
					proof = {"mass":cargo.mass,"items":cargo.items}
					focus = p.global_position
			elif live.take!="cross" and live.get("cn_shipments",{}).has(origin) and live.has("cn_parcel") and (origin==live.cn_parcel or origin in live.bz_stock):
				var parcel: Dictionary = live.cn_shipments[origin]
				var reserved: bool = origin==live.cn_parcel and c.entry.get("id",-1)==origin and is_equal_approx(parcel.mass,live.cn_mass)
				if parcel.gate.passes==1 and parcel.gate in live.cn_gates and (reserved or origin in live.bz_stock):
					tag = "freight_gate"
					proof = {"mass":parcel.mass,"items":parcel.items}
					focus = p.global_position
		"arcane+space":
			if p==foe.head and n.has("opened") and not n.has("ward") and n.has("down") and n.down.y<0.0:
				var exit: Vector3 = h.event.get_meta(&"exit_point",Vector3.INF)
				if exit.is_finite() and exit.y>p.global_position.y:
					tag = "overhead_slam"
					proof = {"fall":-n.down.y,"height":exit.y-p.global_position.y}
					focus = p.global_position.lerp(exit,0.33)
		"space+arcane":
			if n.has("pull") and n.has("push") and n.pull.dot(n.push)<0.0:
				for q: Dictionary in c.fields:
					if q.away and foe in q.links and q.exit==h.event.get_meta(&"exit_point",Vector3.INF):
						tag = "implosion"
						proof = {"pull":n.pull.length(),"push":n.push.length()}
						focus = q.exit.lerp(p.global_position,0.49)
						break
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _cn_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe or not live.hits[i].queued:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if not h.get_meta(&"school_trial",false):
			return -1
		if id=="space+animation" and live.take=="cross":
			var origin: int = h.get_meta(&"origin_piece",-1)
			if not live.get("cn_offer",{}).has(origin) or not live.get("cn_shipments",{}).has(origin) or not live.has("cn_gates"):
				return -1
			var cargo: Dictionary = live.cn_shipments[origin]
			if cargo.gate.passes!=1 or cargo.gate not in live.cn_gates or not is_equal_approx(cargo.mass,live.cn_offer[origin]) or not is_equal_approx(cargo.mass,h.mass_kg):
				return -1
		if id=="levitation+space" and live.hits.size()!=1:
			return -1
		var school := id.get_slice("+",1 if id in ["space+arcane","animation+space","space+animation"] else 0)
		var kind := "cut" if id in ["blood+space","space+blood"] else "blunt"
		if i>0 and id in ["blood+space","alchemy+space"] and h.school=="space":
			if id=="blood+space" and not live.notes.has("landing"):
				return -1
			if id=="alchemy+space" and h.get_meta(&"hollow_fall",-1)!=live.owner:
				return -1
			school = "space"
			kind = "blunt"
		if h.school!=school or h.kind!=kind:
			return -1
	return live.hits.size()


const CP_DEAL := ["chaos+space","space+chaos"]
const CPDraw := preload("res://scripts/duel/pairs/mouth_lots.gd")


func _cp_seed(id: String,form: String) -> int:
	var first := id=="chaos+space"
	var cfg: Dictionary = Tuning.value(Pairs.table()[id].tuning)
	var bare := CPDraw.pool(Pairs.table(),form,first,false)
	var stock := CPDraw.pool(Pairs.table(),form,first,true)
	var probe := Pairs.new()
	var serial: int = probe.serial+1
	probe.free()
	for value in range(1,20001):
		var a := CPDraw.draw(bare,cfg,serial,value,first)
		if a.id=="water" and a.side=="beside":
			var b := CPDraw.draw(stock,cfg,serial,value,first)
			if b.id=="water" and b.side=="beside":
				return value
	return -1


func _cp_gap(id: String) -> float:
	match id:
		"lightning+space","metal+space","space+metal": return 6.26
		"space+lightning","space+life": return 6.31
		"nature+space": return 5.79
		"space+nature": return 5.74
		"life+space": return 6.41
		"sound+space": return 6.16
		"space+sound": return 6.28
	return 5.84


func _cp_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces(["lorica"] if id in ["metal+space","space+metal"] else [])
	var cross: bool = live.take=="cross"
	if cross:
		live.mid = feet+Vector3.LEFT*(2.69 if id=="chaos+space" else 2.43)
	var site: Vector3 = live.mid if cross else feet
	if id=="space+lightning":
		var wet: Node = pairs_of(m).water_floor
		live.cp_pool = wet.lay(site+Vector3.FORWARD*2.32,0.67,8.1)
		check(not live.cp_pool.is_empty(),"cp floor conductor "+String(live.take))
	elif id=="metal+space":
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.98,2.39,0.38)
		live.cp_post = Breakable.make(m.court,"ac_column","iron",site+Vector3.FORWARD*3.52,0.0,shape,UP*1.195,[],{},false,2.0)
	elif id=="space+nature" and not cross:
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.19,1.69,0.21)
		live.cp_crate = Breakable.make(m.court,"hub_crate","wood",feet+Vector3.BACK*0.913,0.0,shape,UP*0.847,[],{},false,0.32)
		live.cp_crate.has_chunk_model = false
	if id in CP_DEAL:
		live.cp_gates = []


func _cp_child(id: String,child: Node,receipt: CastEvent) -> bool:
	if receipt==null or child==null or child.ev==null:
		return false
	var root := child.get_parent()
	if not is_instance_valid(root) or not ("spec" in root) or root.ev!=receipt or root.spec!=receipt.spec or root.spec.subject+"+"+root.spec.payload!=id:
		return false
	if child.cast_id!=root.cast_id or child.source!=root.source or child.trial_id!=root.trial_id or child.home!=root.home or not is_same(root.told,child.told):
		return false
	if id=="chaos+space" and root.outlet==child:
		return child.sender==root and child.ev==receipt and child.spec.subject=="space" and child.spec.payload=="chaos"
	return child in root.plays and child.get_meta(&"rolled_receipt","")==id and child.ev.spec==child.spec and child.ev.stroke==receipt.stroke and child.budget<=root.budget+0.001


func _cp_channel(id: String,c: Node) -> Node:
	if not is_instance_valid(c):
		return null
	var channel: Variant = c.outlet if id=="chaos+space" else c.actor
	return channel if is_instance_valid(channel) and _cp_child(id,channel,c.ev) else null


func _cp_gates(id: String,c: Node,live: Dictionary) -> void:
	var ch := _cp_channel(id,c)
	if not is_instance_valid(ch):
		return
	for q: Dictionary in ch.marks:
		if not q.gate.is_empty() and q.gate.passes==0 and not live.cp_gates.any(func(seen: Dictionary) -> bool: return is_same(seen,q)):
			live.cp_gates.append(q)


func _cp_roll(id: String,c: Node,live: Dictionary) -> void:
	var ch := _cp_channel(id,c)
	if not is_instance_valid(ch) or c.ticket.is_empty() or c.ticket.tickets.size()!=1 or c.ticket.serial!=live.wanted or c.ticket.origin!=id or c.ticket.form!=c.spec.form:
		return
	var card: Dictionary = c.ticket.tickets[0]
	var seed_id: int = c.home.room.seed_of()
	var first := id=="chaos+space"
	var pool := CPDraw.pool(c.home.table(),c.spec.form,first,bool(c.ticket.stock),bool(c.ticket.slots))
	if c.ticket!=c.spec.get_meta(CPDraw.TICKET,{}) or c.spec.mana_cost<=0.0 or c.ticket.price.total<=0.0 or seed_id!=_cp_seed(id,c.spec.form) or card.id!="water" or card.side!="beside" or pool.size()!=c.ticket.count or card!=CPDraw.draw(pool,c.cfg,c.cast_id,seed_id,first):
		return
	live.cp_seed = seed_id
	_cp_gates(id,c,live)
	if live.take=="ray":
		live.launched = c.spec.form=="beam" and _ap_jet(c,live)
		ch.tree_exiting.connect(func() -> void:
			if live.hold.released and ch.held<0.0 and ch.jet.is_empty():
				live.hold.stopped = true)
	else:
		_cp_launch(id,ch,live)


func _cp_wall(id: String,c: Node,armed: bool) -> bool:
	match id:
		"lightning+space","nature+space":
			return c.posts.size()>=3 and c.posts.all(func(at: Vector3) -> bool: return at.is_finite()) and (not armed or c.age<c.spec.duration_s)
		"sound+space":
			return c.sites.any(func(q: Dictionary) -> bool: return q.at.is_finite() and q.end>c.age)
		"chaos+space":
			return not c.trap.is_empty() and c.trap.at.is_finite() and c.trap.r>0.0 and (float(c.trap.arm)<=c.age if armed else float(c.trap.arm)>c.age)
	return _cb_wall("space+illusion",c,armed)


func _cp_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form==("rune" if id=="chaos+space" else "wall") and c.thrown.is_empty() and c.struck.is_empty() and _cp_wall(id,c,false)
		return
	if c.spec.form!="bolt":
		return
	match id:
		"lightning+space":
			live.launched = c.thrown.is_empty() and (live.has("cp_leader") or (c.due.size()==1 and c.due[0].a.is_equal_approx(c.ev.tip) and c.due[0].b.is_finite()))
		"nature+space":
			live.launched = c.thrown.is_empty() and c.races.size()==1 and c.races[0].aim.is_finite()
		"sound+space":
			live.launched = c.thrown.is_empty() and c.fronts.size()==1 and c.fronts[0].reach>0.0
		"metal+space","life+space":
			live.launched = _vw_piece(c,live) and live.projectile.school==id.get_slice("+",0)
		_:
			_cb_launch("space+illusion",c,live)


func _cp_front(id: String,c: Node) -> Vector3:
	if id=="lightning+space" and not c.arcs.is_empty():
		return c.arcs[0].a.lerp(c.arcs[0].b,0.69)
	if id=="nature+space" and not c.races.is_empty() and c.races[0].road.size()>1:
		return c.races[0].road[-1]+UP*0.119
	if id=="sound+space" and not c.fronts.is_empty() and c.fronts[0].at!=c.fronts[0].from:
		return c.fronts[0].at
	return Vector3.INF


func _cp_note(id: String,c: Node,what: String,value: Variant,live: Dictionary,foe: Fighter) -> void:
	var uid := foe.get_instance_id()
	if id=="lightning+space" and what=="entry" and c.spec.form=="bolt" and not c.arcs.is_empty():
		var path: Dictionary = c.arcs.front()
		if path.a.is_equal_approx(c.ev.tip) and path.b.is_finite() and not path.a.is_equal_approx(path.b) and is_equal_approx(float(path.born),float(c.age)):
			for pending: Dictionary in m.court.hits._q:
				if pending.f==foe and pending.part==value and pending.get("cast",-1)==c.cast_id and pending.ev.caster_id==c.source.slot and pending.ev.get_meta(&"pair","")==id and pending.ev.charge_e>0.0 and not pending.ev.get_meta(&"current_link",true):
					live.cp_leader = pending.ev
	if id=="metal+space" and what=="pass" and value==uid and c.transfers.has(uid):
		var q: Dictionary = c.transfers[uid]
		if q.passed and q.f==foe and q.prop==live.cp_post and q.speed>0.0:
			live.cp_transfer = q
	if id=="space+metal" and what=="stripped":
		for q: Dictionary in c.travelling:
			var plate: Variant = q.plate
			if is_instance_valid(plate) and plate.get_instance_id()==value and plate.wearer==foe and plate.indices.size()>0 and q.gate.gate.passes==1:
				live.cp_plate = plate
	if id=="space+lightning" and what=="fed" and value==uid:
		for q: Dictionary in c.fields:
			if not c.traces.is_empty() and c.traces.back().a==q.exit and not q.supply.is_empty() and q.supply.key.kind=="pool" and c._live_wire(q) and q.gate.passes==1:
				live.cp_wire = q.exit
	if id=="chaos+space" and what=="sprung" and value==foe:
		_step_in_until = -1
	if id in CP_DEAL and what=="soaked" and value==uid and _cp_child(id,c,live.receipt):
		live.cp_native = c.get_instance_id()
		if id=="space+chaos":
			for q: Dictionary in c.fields:
				if q.gate.passes==1 and c.flat_gap(foe,q.at)<=float(q.r):
					live.cp_gate = q
					break


func _cp_receipt(id: String,c: Node,live: Dictionary) -> Dictionary:
	if not live.has("cp_seed") or not live.has("cp_native") or c.plays.size()!=1 or not is_instance_valid(c.actor) or c.actor!=c.plays[0] or c.actor.get_instance_id()!=live.cp_native:
		return {}
	var first := id=="chaos+space"
	var order := "water+space" if first else "space+water"
	var form: String = "bolt" if first else c.spec.form
	var child: Node = c.actor
	if not _cp_child(id,child,c.ev) or c.settled!=order or c.roll_ids!=[order] or child.spec.form!=form or child.spec.subject+"+"+child.spec.payload!=order:
		return {}
	if live.notes.get("paid_orders")!=1 or live.notes.get("pool_size")!=c.ticket.count or live.notes.get("rolled")!=order or live.notes.get("orders")!=[order]:
		return {}
	for q: Dictionary in live.cp_gates:
		if q.gate.passes!=1 or q.due-q.born+0.00001<Tuning.f("combo.space_exit_telegraph_s"):
			continue
		if first:
			if not q.revealed or live.notes.get("reveal")!="water" or live.notes.get("from_ring")!=q.exit or not child.ev.tip.is_equal_approx(q.exit):
				continue
			if live.take=="cross" and live.notes.get("sprung")!=m.wizard(1).f:
				continue
		elif live.notes.get("side")!="beside" or not is_same(live.get("cp_gate",{}),q):
			continue
		return {"order":order,"form":form,"side":c.ticket.tickets[0].side,"seed":live.cp_seed,"passes":q.gate.passes,"pool":c.ticket.count,"warning":q.due-q.born}
	return {}


func _cp_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	var ch := c
	if id in CP_DEAL:
		_cp_gates(id,c,live)
		ch = _cp_channel(id,c)
	if live.take=="cross" and live.launched and not live.has("clear") and is_instance_valid(ch) and ch.age>=maxf(0.79,float(live.alarm)) and _cp_wall(id,ch,true):
		live.entry = true
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
		if live.clear:
			_step_in_until = clock+roundi(HZ*1.18)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var proof := {}
	var tag := ""
	var focus := p.global_position
	var exit_at: Vector3 = h.event.get_meta(&"exit_point",Vector3.INF)
	match id:
		"lightning+space":
			for q: Dictionary in c.falls:
				if q.f==foe and q.passes==1 and q.cast==live.owner and n.get("entry")==p and n.get("limp")==uid and n.get("passed")==foe and h.event.charge_e>0:
					tag = "limp_fall"
					proof = {"charge":h.event.charge_e,"height":q.exit.y-q.at.y}
					break
		"space+lightning":
			if exit_at.is_finite() and live.get("cp_wire")==exit_at and n.get("fed")==uid and n.get("limp")==uid and h.event.charge_e>0.0 and not h.event.get_meta(&"current_link",true):
				tag = "ring_arc"
				proof = {"charge":h.event.charge_e,"distance":exit_at.distance_to(h.event.point)}
				focus = exit_at.lerp(h.event.point,0.71)
		"metal+space":
			var q: Dictionary = live.get("cp_transfer",{})
			if n.get("pass")==uid and not q.is_empty() and n.get("anchor")==q.prop and n.get("mouth")==q.to and c.age<=q.end:
				tag = "iron_exit"
				proof = {"distance":q.base.distance_to(q.to),"speed":q.speed}
				focus = foe.torso.global_position
		"space+metal":
			var plate: Variant = live.get("cp_plate")
			if is_instance_valid(plate) and plate.indices.size()>0 and n.get("stripped")==plate.get_instance_id() and exit_at.is_finite() and n.get("taut")==plate.socket and n.get("tension",0.0)>=Tuning.f("combo.strip.strap_n"):
				tag = "plate_pass"
				proof = {"cells":plate.indices.size(),"tension":n.tension}
				focus = plate.global_position
		"nature+space":
			var q: Dictionary = c.cradles.get(uid,{})
			if n.get("caught")==uid and n.get("passed")==foe and n.get("thorn")==p and q.has("knot") and is_instance_valid(q.knot) and not q.knot.done and q.f==foe and not q.burnt:
				tag = "briar_cradle"
				proof = {"floor":n.floor_load,"landing":n.landing}
				focus = q.at+UP*0.34
		"space+nature":
			var q: Dictionary = c.tethers.get(uid,{})
			if n.get("pinned")==uid and n.get("limb")==p and not q.is_empty() and q.part==p and q.f==foe and is_instance_valid(q.knot) and not q.knot.done:
				var bound: bool = q.socket.has("stem") if live.take=="cross" else q.socket.get("body")==live.cp_crate
				if bound and c._attached(q.socket):
					tag = "pantry_thorns"
					proof = {"distance":q.socket.tip.distance_to(p.global_position)}
					focus = q.socket.tip.lerp(p.global_position,0.61)
		"life+space":
			var q: Dictionary = c.passage
			if not q.is_empty() and n.get("home")==q.exit and n.has("garden") and q.end>c.age and c._valid_route(q.at,q.exit):
				tag = "vine_pass"
				proof = {"distance":q.at.distance_to(q.exit),"remaining":q.end-c.age}
				focus = q.at+UP*0.35
		"space+life":
			for k: Dictionary in c.knots:
				if k.f==foe and k.p==p and k.knot==n.get("laced") and is_instance_valid(k.knot) and not k.knot.done and k.q.end>c.age and k.q.gate.passes==1 and k.q.exit==exit_at:
					tag = "rim_vine"
					proof = {"distance":k.q.exit.distance_to(k.anchor),"remaining":k.q.end-c.age}
					break
		"sound+space":
			if n.get("folded")==uid and not c.ripples.is_empty():
				var q: Dictionary = c.ripples.back()
				if q.to==n.step_to and q.at.distance_to(q.to)>0.0:
					tag = "stride_fold"
					proof = {"distance":q.at.distance_to(q.to),"delay":live.at.folded-live.at.step_at}
					focus = q.at.lerp(q.to,0.63)+UP*0.42
		"space+sound":
			if c.hearing_side(foe)!=0 and p==foe.head and c.listeners[uid].p==p and n.get("ear")==c.hearing_side(foe) and n.get("staggered")==uid and exit_at.is_finite():
				tag = "ear_boom"
				proof = {"distance":exit_at.distance_to(h.event.point),"span":n.span}
		"chaos+space","space+chaos":
			proof = _cp_receipt(id,c,live)
			if not proof.is_empty():
				tag = "through_the_hat" if id=="chaos+space" else "lucky_exit"
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _cp_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	var school := id.get_slice("+",1 if id.begins_with("space+") else 0)
	if id in CP_DEAL:
		school = "water"
	var n: Dictionary = live.notes
	var falls := 0
	for i: int in live.hits.size():
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe or not live.hits[i].queued:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if not h.get_meta(&"school_trial",false):
			# RootGate's opening thrust records a named thorn on the actual limb.
			if i>0 or id!="nature+space" or n.get("thorn")!=p or not h.get_meta(&"bone_safe",false):
				return -1
		if i==0 and id=="lightning+space" and live.take in ["wide","close"] and live.get("cp_leader")!=h:
			return -1
		if i>0 and id=="lightning+space" and h.school=="space" and h.kind=="blunt" and h.velocity.y<0.0:
			falls += 1
			continue
		if h.school!=school or h.kind!=("burn" if school=="lightning" else "blunt"):
			return -1
	var count: int = live.hits.size()
	match id:
		"lightning+space":
			if falls!=1 or n.get("landing")!=foe.get_instance_id() or count!=2+int(live.get("hold",{}).get("pulses",0)):
				return -1
		"metal+space":
			if count<1+int(n.has("crash")) or count>1+int(n.has("crash"))+2*int(live.take=="ray"):
				return -1
		"space+metal":
			if count!=1 or not n.has("stripped") or n.get("crossed")!=n.stripped:
				return -1
		"nature+space":
			if count!=2 or not n.has("floor_load") or not n.has("landing") or not is_equal_approx(float(n.landing),float(n.floor_load)*Tuning.f("combo.nature_space.cushion")):
				return -1
		"chaos+space":
			if count!=1+int(n.has("landing")):
				return -1
		_:
			if count!=1:
				return -1
	return count


# CR / CS: real charged casts, named receiver and physical state in the running duel.
const CR_ORBS := ["levitation+arcane","levitation+life","levitation+lightning","levitation+metal","levitation+nature"]
const CR_PETS := ["beasts+space","space+beasts"]


func _cr_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces(["lorica","manica"] if id=="levitation+metal" else [])
	if live.take=="cross":
		# Start beyond both the animal's patrol and the radius of any parked orb.
		var run := 3.21 if id in CR_PETS else 2.59
		live.mid = feet+Vector3.LEFT*run
	if id=="levitation+metal":
		check(int(foe.armor_cells(["torso"]).on)>0,"cs equipped iron "+String(live.take))


func _cr_wall(id: String,c: Node,open: bool) -> bool:
	if id in CR_PETS:
		if not c.sent or c.pets.size()!=1 or not c.center.is_finite():
			return false
		var pet: Node = c.pets[0]
		return is_instance_valid(pet) and not pet.dead and pet.strikes==0 and pet.get_instance_id()==c.told.get("appeared") and (not open or c.age>=pet.ready_at)
	if id in CR_ORBS or id in ["life+levitation","metal+levitation"]:
		if not open:
			return c.marks.size()>=2 and c.marks.all(func(q: Dictionary) -> bool: return q.at.is_finite() and q.due>c.age)
		if id in CR_ORBS:
			return c.gates.any(func(q: Dictionary) -> bool: return q.mode=="park" and q.end>c.age and q.at.is_finite())
		return c.fields.any(func(q: Dictionary) -> bool: return q.end>c.age and q.at.is_finite())
	if id=="arcane+levitation":
		return c.sites.any(func(q: Dictionary) -> bool: return q.at.is_finite() and (q.ready<=c.age if open else q.ready>c.age))
	return c.posts.size()>=2 and c.posts.all(func(v: Vector3) -> bool: return v.is_finite())


func _cr_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _cr_wall(id,c,false)
		return
	if c.spec.form!="bolt":
		return
	if id in CR_PETS:
		live.launched = c.sent and c.pets.size()==1 and is_instance_valid(c.pets[0]) and c.told.get("appeared")==c.pets[0].get_instance_id()
	elif id in CR_ORBS:
		live.launched = c.gates.size()==1 and c.gates.front().mode in ["sail","train","seek"] and c.gates.front().at.is_finite() and c.gates.front().goal.is_finite()
	elif id=="lightning+levitation":
		live.launched = c.thrown.is_empty() and (live.has("cr_leader") or (c.due.size()==1 and c.due[0].a.is_equal_approx(c.ev.tip) and c.due[0].b.is_finite()))
	elif id=="nature+levitation":
		live.launched = c.races.size()==1 and c.races[0].aim.is_finite()
	else:
		live.launched = _vw_piece(c,live) and live.projectile.school==c.spec.subject


func _cr_front(id: String,c: Node) -> Vector3:
	if id in CR_PETS and not c.pets.is_empty() and is_instance_valid(c.pets[0]) and not c.pets[0].dead:
		return c.pets[0].global_position+c.pets[0].hull.position
	if id in CR_ORBS and not c.gates.is_empty() and c.gates.front().mode in ["sail","train","seek"]:
		return c.gates.front().at
	if id=="lightning+levitation" and not c.arcs.is_empty():
		return c.arcs[0].a.lerp(c.arcs[0].b,0.69)
	if id=="nature+levitation" and not c.races.is_empty() and c.races[0].road.size()>1:
		return c.races[0].road[-1]+UP*0.119
	return Vector3.INF


func _cr_note(id: String,c: Node,what: String,value: Variant,live: Dictionary,foe: Fighter) -> void:
	if id=="lightning+levitation" and what=="entry" and c.spec.form=="bolt" and not c.arcs.is_empty():
		var path: Dictionary = c.arcs.front()
		if path.a.is_equal_approx(c.ev.tip) and path.b.is_finite() and not path.a.is_equal_approx(path.b) and is_equal_approx(float(path.born),float(c.age)):
			for pending: Dictionary in m.court.hits._q:
				if pending.f==foe and pending.part==value and pending.get("cast",-1)==c.cast_id and pending.ev.caster_id==c.source.slot and pending.ev.get_meta(&"pair","")==id and pending.ev.charge_e>0.0 and not pending.ev.get_meta(&"current_link",true):
					live.cr_leader = pending.ev
	if id=="space+beasts" and what=="exit" and not c.gates.is_empty():
		var gate: Dictionary = c.gates.back()
		if gate.f==foe and gate.exit==value and is_instance_valid(gate.pet) and gate.pet.get_instance_id()==c.told.get("appeared"):
			live.cr_gate = gate
			live.cr_tell = c.age
			# The runner brakes after entering the patrol and seeing the real warning.
			if live.take=="cross" and live.get("clear",false):
				_step_in_until = -1
	if id in CR_PETS and what=="bite" and is_instance_valid(value) and value.fighter==foe:
		for pet: Node in c.pets:
			if is_instance_valid(pet) and not pet.dead and pet.get_instance_id()==c.told.get("appeared") and pet.strikes>0 and is_equal_approx(float(pet.snap),float(c.age)):
				live.cr_bite = {"part":value,"kg":pet.mass_kg,"age":c.age,"pet":pet.get_instance_id()}
	if id=="levitation+metal" and what=="lift" and c.toes.has(foe.get_instance_id()):
		var toe: Dictionary = c.toes[foe.get_instance_id()]
		if toe.f==foe and is_instance_valid(toe.p) and toe.p.fighter==foe and toe.gate in c.gates and toe.kg>0.0 and c._under(toe.gate,foe,toe.p):
			live.cr_iron = {"kg":toe.kg,"lift":value,"plate":toe.p}
	if id=="levitation+arcane" and what=="boosted" and value==foe.get_instance_id() and not c.trails.is_empty() and c.trails.back().f==foe:
		live.cr_stride = c.trails.back()


func _cr_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if live.take=="cross" and live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)) and _cr_wall(id,c,true):
		live.entry = true
		live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
		if live.clear:
			_step_in_until = clock+roundi(HZ*1.27)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var proof := {}
	var tag := ""
	var focus := p.global_position
	match id:
		"beasts+space","space+beasts":
			var bite: Dictionary = live.get("cr_bite",{})
			if bite.is_empty() or bite.part!=p or n.get("receipt")!=uid or bite.pet!=n.get("appeared") or not is_equal_approx(float(bite.kg),float(n.get("mass",0.0))):
				return
			if id=="beasts+space":
				if not c.fall.is_empty() and c.fall.f==foe and n.has("mouth") and n.get("passed")==foe and c.gulps==0:
					tag = "gullet"
					proof = {"kg":bite.kg,"drop":c.fall.exit.y-c.fall.at.y}
					focus = foe.torso.global_position
			else:
				var gate: Dictionary = live.get("cr_gate",{})
				if not gate.is_empty() and gate.f==foe and gate.exit==n.get("angle") and c.passes==n.get("blink") and gate.due<=bite.age:
					tag = "blink_beast"
					proof = {"kg":bite.kg,"warning":gate.due-live.cr_tell,"passes":c.passes}
		"arcane+levitation":
			var ride: Dictionary = c.rides.get(uid,{})
			if not ride.is_empty() and ride.f==foe and ride.p==p and n.get("drift")==uid and h.event.get_meta(&"force_order",-1)==live.owner and ride.m>0.035 and ride.peak>0.0:
				tag = "adrift"
				proof = {"distance":ride.m,"speed":ride.peak}
				focus = foe.torso.global_position
		"levitation+arcane":
			if n.get("boosted")==uid and live.has("cr_stride") and live.cr_stride.f==foe and live.cr_stride.d.dot(n.impulse)>0.0 and n.borrowed.dot(n.impulse)>0.0:
				tag = "momentum_mine"
				proof = {"speed":n.borrowed.length(),"impulse":n.impulse.length(),"aligned":n.borrowed.normalized().dot(n.impulse.normalized())}
		"life+levitation":
			var line: Dictionary = c.lines.get(uid,{})
			if n.get("tethered")==uid and not line.is_empty() and line.f==foe and not line.help and line.tied and line.end>c.age:
				tag = "mooring"
				proof = {"radius":line.r,"remaining":line.end-c.age}
				focus = line.at.lerp(foe.torso.global_position,0.61)
		"levitation+life":
			var pod: Dictionary = c.knots.get(uid,{})
			if n.get("intercepted")==uid and not pod.is_empty() and pod.f==foe and is_instance_valid(pod.knot) and not pod.knot.done:
				tag = "seeking_pod"
				proof = {"height":foe.torso.global_position.y-pod.at.y}
				focus = pod.at+UP*0.31
		"levitation+lightning":
			if c.spent.has(uid) and n.get("brush")==uid and n.has("reserve") and not c.jolts.is_empty():
				tag = "sprite"
				proof = {"spent":int(c.spent[uid]),"sparks":c.jolts.size()}
		"lightning+levitation":
			for q: Dictionary in c.drifters:
				if q.f==foe and n.get("entry")==p and n.get("floating")==uid and h.event.charge_e>0.0 and q.end>c.age and not h.event.get_meta(&"current_link",true):
					tag = "static_drift"
					proof = {"charge":h.event.charge_e,"remaining":q.end-c.age}
					break
		"levitation+metal":
			if live.has("cr_iron") and n.get("on_toes")==uid and live.cr_iron.lift>0.0 and is_instance_valid(live.cr_iron.plate) and live.cr_iron.plate.fighter==foe:
				tag = "iron_lift"
				proof = {"kg":live.cr_iron.kg,"lift":live.cr_iron.lift}
				focus = live.cr_iron.plate.global_position
		"metal+levitation":
			var keel: Dictionary = c.changes.get(p.get_instance_id(),{})
			if n.get("keel")==p.part_name and n.get("pivot")==p.part_name and not keel.is_empty() and keel.f==foe and keel.p==p and keel.pivot and c._attached(keel) and keel.weight>0.0:
				tag = "keel"
				proof = {"kg":keel.weight,"remaining":keel.off-c.age}
				focus = keel.at
		"nature+levitation":
			var rider: Dictionary = c.riders.get(uid,{})
			if n.get("thorn")==p and n.get("lifted")==uid and not rider.is_empty() and rider.f==foe and rider.stem in c.roots and rider.peak>rider.base.y+0.026:
				tag = "treetop"
				proof = {"rise":rider.peak-rider.base.y}
				focus = foe.torso.global_position
		"levitation+nature":
			var hook: Dictionary = c.hooks.get(uid,{})
			if n.get("caught")==p and not hook.is_empty() and hook.f==foe and hook.part==p and is_instance_valid(hook.knot) and not hook.knot.done and hook.ball in c.gates:
				tag = "wind_burr"
				proof = {"radius":hook.ball.r}
				focus = hook.ball.at
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _cr_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	var n: Dictionary = live.notes
	var count: int = live.hits.size()
	var pulses: int = live.get("hold",{}).get("pulses",0)
	for i: int in count:
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe or not live.hits[i].queued:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if not h.get_meta(&"school_trial",false) and (i>0 or id!="nature+levitation" or n.get("thorn")!=p or not h.get_meta(&"bone_safe",false)):
			return -1
		var school := id.get_slice("+",0)
		var kind := "blunt"
		if id in CR_PETS or id=="levitation+nature":
			kind = "cut"
		if i>0 and id=="beasts+space":
			school = "space"
			kind = "blunt"
			if h.velocity.y>=0.0 or n.get("landed")!=foe.get_instance_id():
				return -1
		if id=="lightning+levitation":
			kind = "burn"
			if h.charge_e<=0.0 or (i==0 and live.take in ["wide","close"] and live.get("cr_leader")!=h):
				return -1
		if h.school!=school or h.kind!=kind:
			return -1
	match id:
		"beasts+space":
			if count!=2:
				return -1
		"space+beasts":
			if count<1 or count>int(n.get("blink",0)) or count>2:
				return -1
		"arcane+levitation":
			if count!=1+int(n.has("slam")):
				return -1
		"lightning+levitation":
			if count!=1+pulses+int(n.has("jolt")):
				return -1
		"metal+levitation":
			if count!=1+int(n.has("landed_steel")):
				return -1
		"nature+levitation":
			if count!=1+int(n.has("landing")):
				return -1
		_:
			if count!=1:
				return -1
	return count


# CT and CU. Record the fired event, affected limb, and the real actor state together.
const CT_EYES := ["psychic+lightning","psychic+metal","psychic+nature","psychic+sound","psychic+levitation"]
const CT_ORBS := ["levitation+psychic","levitation+sound"]


func _ct_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	if live.take=="cross":
		var run := 3.04 if id.begins_with("sound+") else 2.61
		live.mid = feet+Vector3.LEFT*run
	elif id in CT_EYES:
		live.aim_arm = foe.head
	if id=="psychic+nature":
		_ct_turn_back = live.take in ["wide","close"]
	if id=="psychic+metal":
		# An actual worn conductor in front of the affected wand.
		m.wizard(0).f.set_armor_pieces(["lorica"])
	if id=="sound+levitation":
		# Same stone reflector and separation as the physical reflection study.
		var slab := BoxShape3D.new()
		slab.size = Vector3(0.26,2.84,2.11)
		var wall := Breakable.make(m.court,"ac_low_wall","stone",feet+Vector3.RIGHT*2.64,0.0,slab,UP*1.42,[],{},false)
		wall.has_chunk_model = false
		live.ct_wall = wall


func _ct_wall(id: String,c: Node,live: Dictionary,open: bool) -> bool:
	if id in CT_EYES:
		return _cd_wall("psychic+illusion",c,open)
	if id in CT_ORBS:
		if open:
			return c.gates.any(func(q: Dictionary) -> bool: return q.mode=="park" and q.end>c.age and q.at.is_finite())
		return c.marks.size()>=2 and c.marks.all(func(q: Dictionary) -> bool: return q.at.is_finite() and q.due>c.age)
	if id=="metal+psychic":
		return _bs_ready("metal+illusion",c,live) if open else _bs_start("metal+illusion",c,live,true)
	if id=="lightning+psychic":
		return _bs_start("lightning+illusion",c,live,true)
	if id=="nature+psychic":
		return _cd_wall("nature+illusion",c,open) and not c.stand.trees.is_empty()
	return _tu_wall("sound+fire",c)


func _ct_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		# Psychic panes are active immediately. The opponent initially faces away.
		live.alarm = 0.0 if id in CT_EYES else float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _ct_wall(id,c,live,false)
		return
	if c.spec.form!="bolt":
		return
	if id in CT_EYES:
		live.launched = _vw_piece(c,live) and live.projectile.school=="psychic"
	elif id in CT_ORBS:
		live.launched = c.gates.size()==1 and c.gates.front().mode=="sail" and c.gates.front().at.is_finite() and c.gates.front().goal.is_finite()
	elif id=="lightning+psychic":
		live.launched = _bs_start("lightning+illusion",c,live,false) or (c.thrown.is_empty() and c.due.size()==1 and c.due[0].a.is_equal_approx(c.ev.tip) and c.due[0].b.is_finite())
	elif id=="metal+psychic":
		live.launched = _bs_start("metal+illusion",c,live,false)
	elif id=="nature+psychic":
		live.launched = c.thrown.is_empty() and _cd_front("nature+illusion",c).is_finite()
	else:
		live.launched = _tu_start("sound+fire",c,live,false)


func _ct_front(id: String,c: Node) -> Vector3:
	if id in CT_ORBS and not c.gates.is_empty() and c.gates.front().mode=="sail":
		return c.gates.front().at
	if id=="lightning+psychic":
		return _bs_front(c)
	if id=="nature+psychic":
		return _cd_front("nature+illusion",c)
	if id.begins_with("sound+"):
		return _tu_front("sound+fire",c)
	return Vector3.INF


func _ct_note(id: String,c: Node,what: String,value: Variant,live: Dictionary,foe: Fighter) -> void:
	if what=="pressure" and value==foe.get_instance_id():
		if live.take=="cross" and id!="sound+psychic":
			_step_in_until = -1
		if id=="sound+psychic":
			# Initiate an actual stride for the answering beat, without changing velocity.
			_step_in_until = clock+roundi(0.71*HZ)
	if id=="sound+levitation" and what=="buffeted" and value==foe.get_instance_id() and live.take=="ray":
		for pending: Dictionary in m.court.hits._q:
			if pending.f==foe and pending.part==foe.torso and pending.get("cast",-1)==c.cast_id and pending.ev.caster_id==c.source.slot and pending.ev.get_meta(&"pair","")==id and pending.ev.school=="sound" and pending.ev.kind=="blunt":
				if not live.has("ct_beats"):
					live.ct_beats = []
				if not live.ct_beats.has(pending.ev):
					live.ct_beats.append(pending.ev)
					live.hold.pulses += 1
	if id=="nature+psychic" and what=="sidestep" and value==foe.get_instance_id():
		live.ct_side_at = foe.torso.global_position
	if id=="psychic+sound" and what=="ring" and foe.stagger>=float(value):
		live.ct_ring = float(value)
	if id=="levitation+sound" and what=="span" and c.spent.has(foe.get_instance_id()) and foe.stagger>=float(value):
		live.ct_span = float(value)


func _ct_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	if id=="psychic+nature" and live.take=="ray" and c.age>=0.71:
		_ct_turn_back = true
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if live.take=="cross":
		if _vw_turn and live.entry and float(live.before.x)-foe.torso.global_position.x>0.45:
			_vw_turn = false
		if live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)) and _ct_wall(id,c,live,true):
			live.entry = true
			live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
			if live.clear:
				_step_in_until = clock+roundi(HZ*1.21)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	if id in CT_EYES and (n.get("brow")!=p or p!=foe.head or h.event.get_meta(&"mind_cast",-1)!=c.cast_id):
		return
	var tag := ""
	var proof := {}
	var focus := p.global_position
	match id:
		"lightning+psychic":
			var tic: Dictionary = c.rhythms.get(uid,{})
			if not tic.is_empty() and tic.f==foe and c._ready_hand(tic) and n.get("rhythm")==uid and n.get("beat")==tic.beats and tic.beats>0 and tic.until>c.age:
				tag = "nerve_tic"
				proof = {"charge":h.event.charge_e,"beats":tic.beats,"window":float(tic.until)-c.age}
				focus = tic.p.global_position
		"psychic+lightning":
			if n.get("armed")==uid and c.resolved.has(uid) and n.has("limp") and not n.has("misfired") and foe.stagger>0.0 and not c.pops.is_empty():
				tag = "startled_release"
				proof = {"span":float(n.limp),"stagger":foe.stagger}
		"metal+psychic":
			var witness: Dictionary = c.witnesses.get(uid,{})
			var pin: Dictionary = c.changes.get(p.get_instance_id(),{})
			if not witness.is_empty() and witness.f==foe and witness.end>c.age and n.get("witness")==uid and n.get("rod")==p.part_name and not pin.is_empty() and pin.f==foe and pin.p==p and not pin.charged and pin.weight>0.0 and c._attached(pin):
				tag = "shell_shock"
				proof = {"kg":pin.weight,"remaining":float(witness.end)-c.age}
				focus = pin.at
		"psychic+metal":
			const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
			var magnet: Dictionary = c.minds.get(uid,{})
			var plate := Iron.armour(c.source)
			if is_instance_valid(plate) and plate.fighter==c.source and not magnet.is_empty() and magnet.f==foe and n.get("magnetic")==uid and magnet.end>c.age and foe.get_meta(&"ord_iron_mind",null)==c:
				var anchors: Array = c._anchors(magnet)
				if anchors.any(func(a: Dictionary) -> bool: return a.at.is_equal_approx(plate.global_position)):
					tag = "iron_mind"
					proof = {"anchors":anchors.size(),"remaining":float(magnet.end)-c.age}
					focus = m.wizard(1).tip()
		"nature+psychic":
			if n.get("thorn")==p and n.get("sidestep")==uid and n.has("side") and live.has("ct_side_at") and c.controlled.has(uid):
				var side: Vector3 = n.side
				var shift := (foe.torso.global_position-(live.ct_side_at as Vector3)).dot(side)
				if shift>0.029:
					tag = "lotus"
					proof = {"shift":shift,"blooms":c.stand.planted}
					focus = foe.torso.global_position
		"psychic+nature":
			for sprout: Dictionary in c.stand.trees:
				if n.get("rooted_gaze")==uid and sprout.at==n.get("rooted") and sprout.rise>0.8 and is_instance_valid(sprout.body) and not sprout.body.broken and sprout.body.is_inside_tree() and sprout.body.collision_layer!=0:
					tag = "gaze_vine"
					proof = {"height":float(sprout.tall)*float(sprout.rise),"count":c.stand.planted}
					focus = sprout.at+UP*float(sprout.tall)*0.68
					break
		"psychic+sound":
			if n.get("listening")==uid and live.get("ct_ring",0.0)>0.0 and n.has("stare") and not c.echoes.is_empty() and foe.stagger>0.0:
				tag = "ringing_gaze"
				proof = {"span":live.ct_ring,"stare":float(n.stare)}
		"sound+psychic":
			var ear: Dictionary = c.listeners.get(uid,{})
			if not ear.is_empty() and ear.f==foe and n.has("velocity") and n.has("answer") and not c.kicks.is_empty():
				var velocity: Vector3 = n.velocity
				var kick: Vector3 = n.answer
				if kick.dot(velocity)<0.0:
					tag = "wrong_foot"
					proof = {"speed":velocity.length(),"kick":kick.length(),"against":-kick.normalized().dot(velocity.normalized())}
					focus = foe.torso.global_position
		"levitation+psychic":
			var mark: Dictionary = c.mirrors.get(uid,{})
			if not mark.is_empty() and mark.f==foe and n.get("horizon")==uid and mark.end>c.age and foe.get_meta(&"ord_sky_mirror",null)==c:
				tag = "sky_mirror"
				proof = {"remaining":float(mark.end)-c.age}
				focus = foe.head.global_position
		"psychic+levitation":
			var rope: Dictionary = c.ropes.get(uid,{})
			if not rope.is_empty() and rope.f==foe and n.get("lifted")==uid and rope.high>0.031 and c.facing(foe) and (live.take!="ray" or rope.beam>c.age):
				tag = "gaze_lift"
				proof = {"rise":rope.high,"remaining":float(rope.end)-c.age}
				focus = foe.torso.global_position
		"levitation+sound":
			if n.get("staggered")==uid and c.spent.has(uid) and live.get("ct_span",0.0)>0.0:
				for drum: Dictionary in c.gates:
					if drum.mode!="fall" and not drum.get("quiet",false) and drum.at.is_finite() and drum.at.distance_to(p.global_position)<2.0:
						tag = "hanging_drum"
						proof = {"span":live.ct_span,"radius":float(drum.r)}
						focus = drum.at
						break
		"sound+levitation":
			var node: Dictionary = c.nodes.get(uid,{})
			if not node.is_empty() and node.f==foe and n.get("node")==uid and not node.wall.is_empty() and is_instance_valid(live.ct_wall) and live.ct_wall.get_rid()==node.wall.rid and c._present(node) and c._free(foe):
				var rise := foe.torso.global_position.y-float(node.at.y)
				if rise>0.031:
					tag = "standing_wave"
					proof = {"rise":rise,"echo_m":node.at.distance_to(node.wall.at)}
					focus = foe.torso.global_position
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _ct_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	var n: Dictionary = live.notes
	var count: int = live.hits.size()
	var pulses: int = live.get("hold",{}).get("pulses",0)
	if id=="sound+levitation" and live.take=="ray":
		if n.get("buffeted")!=foe.get_instance_id() or pulses<1 or count!=1+pulses or live.ct_beats.size()!=pulses:
			return -1
		for i: int in pulses:
			if live.hits[i+1].event!=live.ct_beats[i] or live.hits[i+1].limb!=foe.torso:
				return -1
	elif count!=1+pulses or (pulses>0 and (id!="lightning+psychic" or n.get("sustain")!=foe.get_instance_id())):
		return -1
	if id=="lightning+psychic":
		return _bs_contacts("lightning+illusion",foe,live,contacts)
	for i: int in count:
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe or not live.hits[i].queued:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if h.school!=id.get_slice("+",0) or h.kind!="blunt":
			return -1
		if id=="nature+psychic":
			if n.get("thorn")!=p or not h.get_meta(&"bone_safe",false):
				return -1
		elif not h.get_meta(&"school_trial",false):
			return -1
		if id=="metal+psychic" and h.get_meta(&"measured_cast",-1)!=live.owner:
			return -1
	return count


# CV/CW. The same launched actor, paid hit and affected body must agree.
const CV_HANDS := ["arcane+lightning","arcane+metal","arcane+sound","arcane+light","arcane+psychic","arcane+nature"]


func _cv_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	match id:
		"arcane+metal":
			m.wizard(0).f.set_armor_pieces(["lorica"])
			foe.set_armor_pieces(["lorica","manica"])
		"metal+arcane":
			if live.take in ["wide","close"]:
				foe.set_armor_pieces(["murmilloHelm","goldLorica"])
			else:
				foe.set_armor_pieces(["lorica","manica","greaves"])
			live.cv_cells = int(foe.armor_cells(foe.by_name.keys()).on)
		"arcane+sound":
			foe.set_armor_pieces(["helmet"])
		"sound+arcane":
			foe.set_armor_pieces(["lorica"])
	if live.take=="cross":
		var run := 3.04 if id=="sound+arcane" else (1.91 if id=="arcane+psychic" else 2.61)
		live.mid = feet+Vector3.LEFT*run
	elif id=="psychic+arcane":
		live.aim_arm = foe.head


func _cv_wall(id: String,c: Node,live: Dictionary,opened: bool) -> bool:
	if id in CV_HANDS:
		return c.sites.size()>=2 and c.sites.all(func(site: Dictionary) -> bool: return site.at.is_finite() and (site.ready<=c.age if opened else site.ready>c.age))
	match id:
		"lightning+arcane":
			return _bs_start("lightning+illusion",c,live,true)
		"metal+arcane":
			return _bs_ready("metal+illusion",c,live) if opened else _bs_start("metal+illusion",c,live,true)
		"sound+arcane":
			return _tu_wall("sound+fire",c)
		"light+arcane":
			return not c.swallowed and c.posts.size()>=3 and c.posts.all(func(p: Vector3) -> bool: return p.is_finite())
		"psychic+arcane":
			return _cd_wall("psychic+illusion",c,opened)
		"nature+arcane":
			if opened:
				return c.posts.size()>=2 and c.posts.all(func(p: Vector3) -> bool: return p.is_finite())
			return c.races.size()>=2 and _cd_front("nature+illusion",c).is_finite()
	return false


func _cv_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = 0.0 if id=="psychic+arcane" else float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _cv_wall(id,c,live,false)
		return
	if c.spec.form!="bolt":
		return
	if id in CV_HANDS:
		live.launched = _vw_piece(c,live) and live.projectile.school=="arcane" and live.projectile.has_meta(&"violet_share")
	elif id=="psychic+arcane":
		live.launched = _vw_piece(c,live) and live.projectile.school=="psychic"
	elif id=="lightning+arcane":
		live.launched = _bs_start("lightning+illusion",c,live,false) or (c.thrown.is_empty() and c.due.size()==1 and c.due[0].a.is_equal_approx(c.ev.tip) and c.due[0].b.is_finite())
	elif id=="metal+arcane":
		live.launched = _bs_start("metal+illusion",c,live,false)
	elif id=="nature+arcane":
		live.launched = c.thrown.is_empty() and _cd_front("nature+illusion",c).is_finite()
	elif id=="light+arcane":
		live.launched = c.thrown.is_empty() and not c.streaks.is_empty() and c.streaks[0].a.is_equal_approx(c.ev.tip) and c.streaks[0].b.is_finite()
	else:
		live.launched = _tu_start("sound+fire",c,live,false)


func _cv_front(id: String,c: Node) -> Vector3:
	match id:
		"lightning+arcane": return _bs_front(c)
		"light+arcane": return _bo_front("light+beasts",c)
		"nature+arcane": return _cd_front("nature+illusion",c)
		"sound+arcane": return _tu_front("sound+fire",c)
	return Vector3.INF


func _cv_note(id: String,c: Node,what: String,value: Variant,live: Dictionary,foe: Fighter) -> void:
	if what=="pressure" and value==foe.get_instance_id() and live.take=="cross":
		_step_in_until = -1
	if id=="arcane+sound" and what=="sustained" and value==foe.get_instance_id() and live.take=="ray":
		live.hold.pulses += 1
	if id=="sound+arcane" and what=="plate" and not c.lock_on.is_empty():
		var gear: Dictionary = c.lock_on.gear
		if not gear.is_empty() and gear.f==foe and gear.p.fighter==foe and gear.ad.node.get_instance_id()==value:
			live.cv_plate = gear.ad
			live.cv_gear = int(gear.ad.alive)
	if id=="nature+arcane" and live.take=="cross" and what=="post" and c.spec.form=="wall":
		var foot: Vector3 = value
		var at: Vector3 = foot+UP*1.06
		var reach := float(c.cfg.post_m)
		var limb: VoxelPart = live.notes.get("thorn")
		if not c.posts.has(foot) or not foot.is_finite() or not is_instance_valid(limb) or limb.fighter!=foe or not c.requested.has(foe.get_instance_id()):
			return
		if limb!=c.brushes(foe,at,reach) or not c.sees(at,limb.global_position):
			return
		var surface: Array = c._last_surface.get(foe.get_instance_id(),[])
		if surface.size()!=3 or surface[0]!=limb or surface[2]!=Engine.get_physics_frames():
			return
		var gap := (limb.to_local(at).abs()-limb.half_ext).max(Vector3.ZERO).length()
		if gap<=reach:
			live.cv_post = {"foot":foot,"limb":limb,"gap":gap,"radius":reach,"half":limb.half_ext.length(),"point":surface[1],"limb_at":limb.global_position,"age":c.age}
	if id=="nature+arcane" and what=="heave" and value.y>0.48:
		live.cv_at = foe.torso.global_position


func _cv_charge_reply() -> void:
	# A twitch can only shift the rival's own release. Draw it on hand 1.
	_drawing = true
	var ci: CasterInput = m.inputs[1]
	m.casters[1].symbols = ["M"]
	aim_at(m,m.wizard(0).f.torso.global_position,1)
	var s := stroke("M","bolt",0.23,0.0)
	ci.press(ci.wand_hand())
	var i := 1
	var fr := 0
	while true:
		fr += 1
		while i<s.size() and s.times[i]<=float(fr)/HZ:
			ci.look(s.points[i]-s.points[i-1])
			i += 1
		await frames(1)
		if float(fr)/HZ>=maxf(s.released_at,s.times[-1]) and i>=s.size():
			break
	ci.unpress(ci.wand_hand())
	await frames(1)
	_drawing = false


func _cv_reply(live: Dictionary) -> void:
	if live.has("cv_attempt") or m.casters[1].charge==null:
		return
	live.cv_attempt = true
	var reply: CastEvent = m.casters[1].charge.ev
	# Clear the first caster's head so the Fire Bolt does not end the hold.
	var point: Vector3 = m.wizard(0).f.torso.global_position + UP*1.95
	var want: Vector3 = m.wizard(1).tip().direction_to(point)
	if not m.casters[1].fire({"point":point}):
		return
	if reply.slot!=1 or reply.stroke==null or reply.spec.subject!="fire" or reply.spec.form!="bolt" or not reply.has_meta(&"ord_tic"):
		return
	var deviation := rad_to_deg(want.angle_to(reply.aim_dir))
	if reply.mana_before>reply.mana_after and deviation>0.34 and deviation<=Tuning.f("combo.arcane_psychic.aim_kick_deg")+0.08:
		live.cv_shift = deviation
		live.cv_cost = reply.mana_before-reply.mana_after


func _cv_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if live.take=="cross":
		if id=="arcane+psychic" and live.launched and c.age>=0.20 and not live.has("cv_reply_started"):
			live.cv_reply_started = c.age
			_cv_charge_reply.call_deferred()
		if _vw_turn and live.entry and float(live.before.x)-foe.torso.global_position.x>0.45 and (id!="nature+arcane" or not live.hits.is_empty()):
			_vw_turn = false
		if live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)) and _cv_wall(id,c,live,true):
			live.entry = true
			live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
			if live.clear:
				_step_in_until = clock+roundi(HZ*1.21)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	if id=="psychic+arcane" and (n.get("brow")!=p or p!=foe.head or h.event.get_meta(&"mind_cast",-1)!=c.cast_id):
		return
	var tag := ""
	var proof := {}
	var focus := p.global_position
	match id:
		"arcane+lightning":
			if c.spent and n.get("hit")==p and n.get("shock",0.0)>0.0 and foe.stagger>0.0:
				for flash: Dictionary in c.flashes:
					if flash.p==p and flash.end>c.age:
						tag = "dry_arc"
						proof = {"span":float(n.shock),"stagger":foe.stagger}
						break
		"lightning+arcane":
			for tip: Dictionary in c.tips:
				if c.levelled and tip.p==p and not tip.link and is_equal_approx(float(tip.k),float(n.get("first",0.0))) and n.get("entry")==p and h.event.charge_e>0.0:
					tag = "even_current"
					proof = {"share":float(tip.k),"charge":h.event.charge_e}
					break
		"arcane+metal":
			var pole: Dictionary = c.poles.get(uid,{})
			if not pole.is_empty() and pole.f==foe and not pole.ally and c._active_pole(pole) and n.get("aligned")==uid and n.has("repelled"):
				var repelled: Vector3 = n.repelled
				var axis: Vector3 = pole.p.global_position-pole.point
				if repelled.dot(axis)>0.0 and pole.drive<c.cfg.total_mps:
					tag = "repelling_palm"
					proof = {"distance":axis.length(),"push":repelled.length()}
					focus = pole.p.global_position
		"metal+arcane":
			var loss := int(live.cv_cells)-int(foe.armor_cells(foe.by_name.keys()).on)
			var opened := int(n.get("opening",0))
			if n.get("pierced")==p.part_name and opened>0 and opened<=int(c.cfg.limit_n) and loss>=opened:
				for seam: Dictionary in c.seams:
					if seam.part==p and seam.count>=opened:
						tag = "plate_borer"
						proof = {"opened":opened,"lost":loss}
						focus = p.to_global(seam.local)
						break
		"arcane+sound":
			if n.get("hit")==p and n.get("metal")==uid and n.get("dazed")==uid and n.has("span") and foe.stagger>0.0:
				for ring: Dictionary in c.rings:
					if ring.metal and ring.p==foe.head:
						tag = "helm_knock"
						proof = {"span":float(n.span),"stagger":foe.stagger}
						focus = foe.head.global_position
						break
		"sound+arcane":
			if live.has("cv_plate") and int(live.cv_gear)>0 and n.has("plate") and n.has("marked"):
				if live.take=="cross":
					return
				if int(live.cv_plate.alive)==0 and n.get("stripped")==uid:
					tag = "tuned_wave"
					proof = {"cells":int(live.cv_gear)}
					focus = foe.torso.global_position
			elif live.take=="cross" and n.has("installed") and n.has("rolling") and h.event.momentum()>0.0:
				tag = "tuned_wave"
				proof = {"pressure":h.event.momentum()}
		"arcane+light":
			var spot: Dictionary = c.spots.get(uid,{})
			if not spot.is_empty() and spot.f==foe and spot.end>c.age and n.get("afterspot")==uid and foe.get_meta(&"ord_afterspot",null)==c:
				tag = "afterspot"
				proof = {"remaining":float(spot.end)-c.age}
				focus = foe.head.global_position
		"light+arcane":
			if n.get("pit")==p and h.event.heat>0.0 and not c.streaks.is_empty():
				var strand: Dictionary = c.streaks[0]
				if strand.a.distance_to(strand.b)>0.11 and strand.b.distance_to(p.global_position)<=p.half_ext.length()+0.29:
					tag = "pinhole"
					proof = {"range":strand.a.distance_to(strand.b),"heat":h.event.heat}
		"arcane+psychic":
			var arm: Dictionary = c.kicks.get(uid,{})
			if not arm.is_empty() and arm.f==foe and c._ready_arm(arm) and n.get("jolt")==uid:
				_cv_reply(live)
			if live.has("cv_shift") and not arm.is_empty() and arm.f==foe and c._ready_arm(arm) and n.get("jolt")==uid and absf(float(n.get("shift",0.0)))>0.0:
				tag = "thought_jolt"
				proof = {"angle":absf(float(n.shift)),"remaining":float(arm.end)-c.age,"reply_deg":float(live.cv_shift),"reply_cost":float(live.cv_cost)}
				focus = arm.p.global_position
		"psychic+arcane":
			if not c.crowns.has(uid) and not n.has("crown") and h.event.momentum()>0.0:
				tag = "clear_mind"
				proof = {"recoil":h.event.momentum()}
		"arcane+nature":
			var proper: bool = live.take in ["ray","cross"] or (n.has("centre") and n.get("bars")==Tuning.i("combo.arcane_nature.bars"))
			if proper and n.has("bar") and is_instance_valid(c.stand.cover) and not c.stand.cover.done:
				for wood: Dictionary in c.stand.trees:
					if wood.rise>0.8 and is_instance_valid(wood.body) and not wood.body.broken and wood.body.is_inside_tree() and wood.body.collision_layer!=0:
						tag = "root_cage"
						proof = {"bars":c.stand.trees.size(),"height":float(wood.rise)*float(wood.tall)}
						focus = wood.at+UP*0.91
						break
		"nature+arcane":
			if n.get("thorn")==p and live.has("cv_at") and not c.vents.is_empty():
				var moved := foe.torso.global_position.distance_to(live.cv_at)
				if live.take=="cross":
					var post: Dictionary = live.get("cv_post",{})
					if post.is_empty() or post.limb!=p or not c.posts.has(post.foot) or not h.event.point.is_equal_approx(post.point):
						return
					var vent: Dictionary = c.vents.back()
					if not is_equal_approx(float(vent.born),float(post.age)) or float(vent.high)<=0.0 or vent.at.distance_to(post.foot)>float(post.radius)+foe.S:
						return
					var centre: Vector3 = post.foot+UP*1.06
					var struck_at: Vector3 = post.limb_at
					proof = {"post":[centre.x,centre.y,centre.z],"limb":[struck_at.x,struck_at.y,struck_at.z],"gap":float(post.gap),"radius":float(post.radius),"half":float(post.half),"vent":float(vent.high)}
				elif p not in RuneTrap.shins_of(foe):
					return
				if moved>0.023:
					tag = "burrow"
					proof.rise = n.heave.y
					proof.distance = moved
					focus = c.vents.back().at+UP*0.19
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true



func _cv_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	var n: Dictionary = live.notes
	var count: int = live.hits.size()
	var pulses: int = live.get("hold",{}).get("pulses",0)
	if count!=1+pulses or n.get("paid_off")!=foe or n.get("pressure")!=foe.get_instance_id():
		return -1
	if live.take=="ray" and id in ["lightning+arcane","arcane+sound"]:
		if pulses<1 or n.get("sustain" if id=="lightning+arcane" else "sustained")!=foe.get_instance_id():
			return -1
	elif pulses>0:
		return -1
	if id=="lightning+arcane":
		return _bs_contacts("lightning+illusion",foe,live,contacts)
	for i: int in count:
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe or not live.hits[i].queued:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if h.school!=id.get_slice("+",0) or h.kind!=("burn" if id=="light+arcane" else "blunt"):
			return -1
		if id=="nature+arcane":
			if n.get("thorn")!=p or not h.get_meta(&"bone_safe",false):
				return -1
		elif not h.get_meta(&"school_trial",false):
			return -1
		if i==0 and id in CV_HANDS and (h.get_meta(&"force_order",-1)!=live.owner or n.get("hit")!=p):
			return -1
		if id=="metal+arcane" and h.get_meta(&"measured_cast",-1)!=live.owner:
			return -1
	return count


# CX/CY. Require the paid contact on the body carrying the observed effect.
func _cx_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces(["lorica","manica"] if id=="life+metal" else [])
	if live.take=="cross":
		var run := 2.47 if id=="sound+life" else 2.61
		if id in ["life+psychic","light+life"]:
			run = 3.05
		elif id=="life+light":
			run = 1.84
		live.mid = feet+Vector3.LEFT*run
	elif id=="psychic+life":
		live.aim_arm = foe.head
	elif id=="nature+life" and live.take!="ray":
		live.aim_arm = foe.by_name.shinR


func _cx_wall(id: String,c: Node,live: Dictionary,opened: bool) -> bool:
	match id:
		"lightning+life":
			return _bs_start("lightning+illusion",c,live,true)
		"light+life":
			return c.lasting and not c.retired and c.posts.size()>=3 and c.fields.size()==c.posts.size() \
				and c.posts.all(func(p: Vector3) -> bool: return p.is_finite()) \
				and c.fields.all(func(site: Dictionary) -> bool: return site.at.is_finite() and site.r>0.0 and site.end>c.age)
		"psychic+life":
			return _cd_wall("psychic+illusion",c,opened)
		"nature+life":
			if opened:
				return c.stand.trees.any(func(q: Dictionary) -> bool: return q.rise>0.24 and is_instance_valid(q.body) and q.body.is_inside_tree() and not q.body.broken and q.body.collision_layer!=0)
			return c.posts.size()>=3 and c.posts.all(func(p: Vector3) -> bool: return p.is_finite())
		"sound+life":
			return _tu_wall("sound+fire",c)
	if not opened:
		return c.marks.size()>=3 and c.marks.all(func(q: Dictionary) -> bool: return q.at.is_finite() and q.due>c.age)
	return c.fields.any(func(q: Dictionary) -> bool: return q.at.is_finite() and q.end>c.age and q.r>0.0)


func _cx_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = 0.0 if id=="psychic+life" else float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _cx_wall(id,c,live,false)
		return
	if c.spec.form!="bolt":
		return
	match id:
		"psychic+life":
			live.launched = _vw_piece(c,live) and live.projectile.school=="psychic"
		"lightning+life":
			live.launched = _bs_start("lightning+illusion",c,live,false) or (c.thrown.is_empty() and c.due.size()==1 and c.due[0].a.is_equal_approx(c.ev.tip) and c.due[0].b.is_finite())
		"metal+life":
			live.launched = _bs_start("metal+illusion",c,live,false)
		"nature+life":
			live.launched = c.thrown.is_empty() and _cd_front("nature+illusion",c).is_finite()
		"light+life":
			live.launched = c.thrown.is_empty() and not c.streaks.is_empty() and c.streaks[0].a.is_equal_approx(c.ev.tip) and c.streaks[0].b.is_finite()
		"sound+life":
			live.launched = _tu_start("sound+fire",c,live,false)
		_:
			live.launched = _vw_piece(c,live) and live.projectile.school=="life" and live.projectile.mass_kg>0.0


func _cx_front(id: String,c: Node) -> Vector3:
	match id:
		"lightning+life": return _bs_front(c)
		"light+life": return _bo_front("light+beasts",c)
		"nature+life": return _cd_front("nature+illusion",c)
		"sound+life": return _tu_front("sound+fire",c)
	return Vector3.INF


func _cx_note(id: String,c: Node,what: String,value: Variant,live: Dictionary,foe: Fighter) -> void:
	if id=="sound+life" and what in ["warning","listening"] and value==foe.get_instance_id():
		var beat: Dictionary = c.beats.get(value,{})
		if not beat.is_empty() and beat.f==foe:
			if what=="warning":
				var pause := maxf(float(c.cfg.warn_s),minf(foe.reel_t,Tuning.f("knockback.reel_max_s")))
				if is_equal_approx(float(beat.due),c.age+pause):
					live.beat_due = beat.due
			elif live.has("beat_due") and beat.due==live.beat_due and c.age>=float(beat.due) and c.age<float(beat.end):
				live.open_after_step = foe.reel_t<=0.0 and (beat.start as Vector3).is_finite()
	if what=="pressure" and value==foe.get_instance_id() and live.take=="cross":
		_step_in_until = -1


func _cx_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if live.take=="cross":
		if _vw_turn and live.entry and float(live.before.x)-foe.torso.global_position.x>0.45:
			_vw_turn = false
		if live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)) and _cx_wall(id,c,live,true):
			live.entry = true
			live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
			if live.clear:
				_step_in_until = clock+roundi(HZ*1.34)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	if id=="metal+life" and live.take=="ray":
		live.hold.pulses = int(c.repeats.get(uid,0))
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var tag := ""
	var proof := {}
	var focus := p.global_position
	match id:
		"life+lightning":
			if n.get("limp")==uid and foe.stagger>0.0:
				for burst: Dictionary in c.bursts:
					if burst.f==foe and burst.p==p and not burst.aid:
						tag = "wake_vine"
						proof = {"stagger":foe.stagger}
						break
		"lightning+life":
			if n.get("entry")==p and n.get("stitched")==uid and h.event.charge_e>0.0:
				for tie: Node in c.tied:
					if is_instance_valid(tie) and not tie.done and tie.f==foe:
						tag = "triage_arc"
						proof = {"charge":h.event.charge_e}
						break
		"life+metal":
			var pull: Dictionary = c.pulls.get(uid,{})
			if not pull.is_empty() and pull.f==foe and pull.a==n.get("root") and n.has("tow") and float(pull.left)<float(c.cfg.max_dv):
				var delta: Vector3 = (pull.a-foe.torso.global_position).slide(UP)
				if delta.dot(n.tow)>0.0 and not pull.gear.is_empty():
					tag = "magnet_root"
					proof = {"spent_mps":float(c.cfg.max_dv)-float(pull.left),"tow_m":delta.length()}
		"metal+life":
			var rod: Dictionary = c.changes.get(p.get_instance_id(),{})
			if not rod.is_empty() and rod.f==foe and rod.p==p and c._attached(rod) and is_instance_valid(rod.piece) and float(rod.weight)>0.0 and c.bound.has(uid) and n.get("iron_target")==p:
				tag = "bone_pin"
				proof = {"mass":float(rod.weight),"pin":int(rod.id)}
		"life+nature":
			var shoe: Dictionary = c.knots.get(uid,{})
			if not shoe.is_empty() and not shoe.help and shoe.f==foe and c._alive(shoe) and n.get("drag")==uid:
				tag = "drag_root"
				proof = {"remaining":float(shoe.end)-c.age}
				focus = shoe.p.global_position
		"nature+life":
			var joint: Dictionary = c.splints.get(uid,{})
			if not joint.is_empty() and joint.f==foe and c._active(joint) and n.get("thorn")==p and n.get("elbow" if joint.arm else "knee")==joint.p and p in RuneTrap.shins_of(foe):
				tag = "bark_splint"
				proof = {"joint":String(joint.p.part_name),"remaining":float(joint.end)-c.age}
				focus = joint.p.global_position
		"life+light":
			if n.get("watching")==uid and n.get("revealed")==uid and n.has("pulsed") and not c.flares.is_empty():
				var flare: Dictionary = c.flares.back()
				var dist: float = flare.a.distance_to(foe.head.global_position)
				if dist>0.01 and dist<=float(c.cfg.read_m)+0.15:
					tag = "sunflower"
					proof = {"distance":dist}
					focus = foe.head.global_position
		"light+life":
			var tendril: Dictionary = c.vines.get(uid,{})
			if n.get("pit")==p and h.event.heat>0.0 and n.get("taut")==uid and foe.get_meta(&"ord_sunfed_owner",0)==live.owner and not tendril.is_empty() and tendril.f==foe and tendril.once and tendril.light>=Tuning.f("combo.sunfed.min_light"):
				tag = "sunfed"
				proof = {"light":float(tendril.light),"heat":h.event.heat}
				focus = tendril.p.global_position
		"life+psychic":
			var dose: Dictionary = c.doses.get(uid,{})
			if n.get("drowsy")==uid and not dose.is_empty() and dose.f==foe and dose.end>c.age and foe.get_meta(&"ord_poppy",0)==live.owner and not c.flowers.is_empty():
				tag = "poppy"
				proof = {"remaining":float(dose.end)-c.age}
				focus = foe.head.global_position
		"psychic+life":
			var grip: Node = c.knots.get(uid)
			if n.get("brow")==p and p==foe.head and is_instance_valid(grip) and not grip.done and grip.f==foe and n.get("ankle") in grip.limbs and grip.limbs[0].fighter==foe:
				tag = "calm"
				proof = {"ankle":String(grip.limbs[0].part_name),"recoil":h.event.momentum()}
				focus = grip.limbs[0].global_position
		"life+sound":
			if n.has("pop") and n.pop.is_equal_approx(h.event.point) and n.get("stagger")==uid and foe.stagger>0.0 and not c.ears.is_empty():
				for ear: Dictionary in c.ears:
					if ear.a.is_finite() and ear.end>c.age:
						tag = "listening_vine"
						proof = {"stagger":foe.stagger,"reach":float(ear.reach)}
						break
		"sound+life":
			if n.get("staggered")==uid and foe.stagger>0.0 and c.controlled.has(uid) and h.event.momentum()>0.0:
				tag = "steady_hum"
				proof = {"stagger":foe.stagger,"pressure":h.event.momentum()}
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _cx_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	var n: Dictionary = live.notes
	var count: int = live.hits.size()
	var pulses: int = live.get("hold",{}).get("pulses",0)
	if count!=1+pulses or n.get("paid_off")!=foe or n.get("pressure")!=foe.get_instance_id():
		return -1
	if id=="sound+life":
		if not live.has("proof") or not live.get("open_after_step",false) or n.get("warning")!=foe.get_instance_id() or n.get("listening")!=foe.get_instance_id():
			return -1
		live.proof.warning_s = float(live.beat_due)-float(live.at.warning)
		live.proof.listen_s = float(live.at.listening)-float(live.at.warning)
	if live.take=="ray" and id in ["lightning+life","metal+life"]:
		if pulses<1 or (id=="lightning+life" and n.get("sustain")!=foe.get_instance_id()) or (id=="metal+life" and pulses>2):
			return -1
	elif pulses>0:
		return -1
	if id=="lightning+life":
		return _bs_contacts("lightning+illusion",foe,live,contacts)
	for i: int in count:
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe or not live.hits[i].queued:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if h.school!=id.get_slice("+",0) or h.kind!=("burn" if id=="light+life" else "blunt"):
			return -1
		if id=="nature+life":
			if n.get("thorn")!=p or not h.get_meta(&"bone_safe",false):
				return -1
		elif not h.get_meta(&"school_trial",false):
			return -1
		if h.school=="life" and (h.get_meta(&"living_scale",-1)!=live.owner or not n.has("scale_hit")):
			return -1
		if id=="metal+life" and i==0 and h.get_meta(&"measured_cast",-1)!=live.owner:
			return -1
		if id=="psychic+life" and (n.get("brow")!=p or h.get_meta(&"mind_cast",-1)!=live.wanted):
			return -1
	return count


# CZ/DA. Require the paid contact on the body carrying the observed effect.
func _cz_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces([])
	if id in ["blood+metal","metal+blood"]:
		# Keep the real loose iron beside the runner's path.
		var beside: Vector3 = feet + (Vector3.LEFT*1.42 if id=="blood+metal" and live.take=="cross" else Vector3.ZERO)
		var stock: SolidPieces.Piece = m.court.solid.spawn({"mat":"metal_ingot","school":"metal","size_m":0.23,"mass_kg":1.22,"kind":"blunt","caster":foe,"pos":beside+Vector3.BACK*1.13+UP*0.151,"vel":Vector3.ZERO,"can_sever":false})
		if is_instance_valid(stock):
			stock.state = SolidPieces.REST
			stock.ground = true
		live.wand_before = m.wizard(1).held_wand()
	if live.take=="cross":
		var run := 2.97 if id=="sound+blood" else 2.61
		if id in ["blood+light","blood+psychic","light+blood"]:
			run = 3.05
		live.mid = feet+Vector3.LEFT*run
	elif id=="psychic+blood" or id.begins_with("blood+"):
		live.aim_arm = foe.head
	elif id=="nature+blood" and live.take!="ray":
		live.aim_arm = foe.by_name.shinR


func _cz_wall(id: String,c: Node,live: Dictionary,opened: bool) -> bool:
	if id.begins_with("blood+"):
		if c.line.size()<3 or not c.line.all(func(q: Dictionary) -> bool: return q.at.is_finite() and not q.post and q.r>0.0):
			return false
		if not opened:
			return c.cross_at>c.age
		var scan := float(c.cross_at)-float(c.cfg.scan_s)
		return scan+0.00001>=live.alarm and scan<=c.age+0.00001 and c.cross_at>=c.age
	match id:
		"lightning+blood":
			return _bs_start("lightning+illusion",c,live,true)
		"light+blood":
			return c.posts.size()>=3 and c.age<float(c.spec.duration_s) and c.posts.all(func(p: Vector3) -> bool: return p.is_finite())
		"psychic+blood":
			return _cd_wall("psychic+illusion",c,opened)
		"nature+blood":
			if opened:
				return c.stand.trees.any(func(q: Dictionary) -> bool: return q.rise>0.24 and is_instance_valid(q.body) and q.body.is_inside_tree() and not q.body.broken and q.body.collision_layer!=0)
			return c.posts.size()>=3 and c.posts.all(func(p: Vector3) -> bool: return p.is_finite())
		"sound+blood":
			return _tu_wall("sound+fire",c)
	if not opened:
		return c.marks.size()>=3 and c.marks.all(func(q: Dictionary) -> bool: return q.at.is_finite() and q.due>c.age)
	return c.fields.any(func(q: Dictionary) -> bool: return q.at.is_finite() and q.end>c.age and q.r>0.0)


func _cz_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = 0.0 if id=="psychic+blood" else float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _cz_wall(id,c,live,false)
		return
	if c.spec.form!="bolt":
		return
	match id:
		"psychic+blood":
			live.launched = _vw_piece(c,live) and live.projectile.school=="psychic"
		"lightning+blood":
			live.launched = _bs_start("lightning+illusion",c,live,false) or (c.thrown.is_empty() and c.due.size()==1 and c.due[0].a.is_equal_approx(c.ev.tip) and c.due[0].b.is_finite())
		"metal+blood":
			live.launched = _bs_start("metal+illusion",c,live,false)
		"nature+blood":
			live.launched = c.thrown.is_empty() and _cd_front("nature+illusion",c).is_finite()
		"light+blood":
			live.launched = c.thrown.is_empty() and not c.streaks.is_empty() and c.streaks[0].a.is_equal_approx(c.ev.tip) and c.streaks[0].b.is_finite()
		"sound+blood":
			live.launched = _tu_start("sound+fire",c,live,false)
		_:
			live.launched = _vw_piece(c,live) and live.projectile.school=="blood" and live.projectile.mass_kg>0.0


func _cz_front(id: String,c: Node) -> Vector3:
	match id:
		"lightning+blood": return _bs_front(c)
		"light+blood": return _bo_front("light+beasts",c)
		"nature+blood": return _cd_front("nature+illusion",c)
		"sound+blood": return _tu_front("sound+fire",c)
	return Vector3.INF


func _cz_note(_id: String,_c: Node,what: String,value: Variant,live: Dictionary,foe: Fighter) -> void:
	if what=="pressure" and value==foe.get_instance_id() and live.take=="cross":
		_step_in_until = -1


func _cz_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	const Tissue := preload("res://scripts/duel/pairs/edge_flow.gd")
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if live.take=="cross":
		if _vw_turn and live.entry and float(live.before.x)-foe.torso.global_position.x>0.45:
			_vw_turn = false
		if live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)) and _cz_wall(id,c,live,true):
			live.entry = true
			live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
			if live.clear:
				_step_in_until = clock+roundi(HZ*1.34)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	if id=="blood+nature" and live.take=="ray" and n.has("sprout"):
		# Follow the same body. The first stem is solid, so sweep down off
		# the brow and onto the chest, then away from the second growth.
		if c.age>=0.91:
			live.aim_arm = foe.by_name.shinR
		elif c.age>=0.32:
			live.aim_arm = foe.torso
	if id=="metal+blood" and live.take=="ray":
		live.hold.pulses = int(c.repeats.get(uid,0))
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var tag := ""
	var proof := {}
	var focus := p.global_position
	match id:
		"blood+lightning":
			var circuit: Dictionary = c.circuits.get(uid,{})
			if circuit.get("p")==p and circuit.f==foe and n.has("energised") and float(n.get("charge",0))>0.0 and float(n.get("gain",0))>=1.0 and p in circuit.forks:
				tag = "wound_spark"
				proof = {"charge":float(n.charge),"gain":float(n.gain)}
		"lightning+blood":
			var cut: Dictionary = c.live_cuts.get(uid,{})
			if n.get("entry")==p and cut.get("p")==p and cut.f==foe and cut.hit==h.event and n.get("cut")==uid and n.get("wet_part")==p and float(cut.wet_added)>0.0 and h.event.charge_e>0.0:
				tag = "crimson_chain"
				proof = {"charge":h.event.charge_e,"wet":float(cut.wet_added)}
		"blood+metal":
			var crown: Dictionary = c.crowns.get(uid,{})
			if crown.get("f")==foe and is_instance_valid(crown.w) and crown.w==live.wand_before and crown.w.freeze and not is_instance_valid(crown.w.holder) and crown.w.has_meta(&"ord_thorn_crown") and crown.w.get_meta(&"ord_thorn_crown")==c and n.get("disarmed")==uid and float(n.get("distance",0))>0.0:
				tag = "thorn_crown"
				proof = {"offset":float(n.distance),"wand":int(crown.w.get_instance_id())}
				focus = crown.w.global_position
		"metal+blood":
			var rod: Dictionary = c.changes.get(p.get_instance_id(),{})
			if rod.get("p")==p and rod.f==foe and c._attached(rod) and is_instance_valid(rod.piece) and float(rod.weight)>0.0 and n.get("iron_target")==p and n.get("stitched")==rod.id and n.get("pin")==rod.id and float(rod.strand)>0.0 and p.bleed>0.0:
				tag = "blood_thread"
				proof = {"mass":float(rod.weight),"pin":int(rod.id),"strand":float(rod.strand),"bleed":p.bleed}
		"blood+nature":
			var shoot: Dictionary = c.shoots.get(p.get_instance_id(),{})
			if shoot.get("p")==p and shoot.f==foe and n.get("sprout")==p and is_instance_valid(shoot.wood) and shoot.wood.is_inside_tree() and not shoot.wood.broken and shoot.b.distance_to(shoot.a)>0.0:
				tag = "wound_briar"
				proof = {"length":shoot.b.distance_to(shoot.a),"pid":int(shoot.pid)}
				focus = shoot.b
		"nature+blood":
			if n.get("thorn")==p and n.get("scratched")==p and p.bleed>0.0 and Tissue.tissue(h.result,p):
				tag = "red_hedge"
				proof = {"bleed":p.bleed,"recoil":h.event.momentum()}
		"blood+light":
			var veil: Dictionary = c.veils.get(uid,{})
			if veil.get("f")==foe and veil.end>c.age and n.get("red")==uid and n.has("glint") and n.glint.is_finite():
				tag = "red_veil"
				proof = {"remaining":float(veil.end)-c.age}
				focus = foe.head.global_position
		"light+blood":
			var ember: Node = foe.get_meta(&"ord_luminous_blood") as Node if foe.has_meta(&"ord_luminous_blood") else null
			if is_instance_valid(ember) and ember.owner_body==foe and ember.paid_by==c.source and is_instance_valid(ember.nearest) and ember.nearest.fighter==foe and ember.boosts(ember.nearest) and n.get("lit_cut")==uid and n.get("pit")==p and h.event.heat>0.0:
				tag = "luminous_blood"
				proof = {"heat":h.event.heat,"bleed":ember.nearest.bleed+ember.nearest.artery}
				focus = ember.nearest.global_position
		"blood+psychic":
			var chase: Dictionary = c.chases.get(uid,{})
			if chase.get("f")==foe and chase.end>c.age and n.get("frenzy")==uid:
				tag = "frenzy"
				proof = {"remaining":float(chase.end)-c.age}
				focus = foe.head.global_position
		"psychic+blood":
			var faint: Dictionary = c.faints.get(uid,{})
			if n.get("brow")==p and p==foe.head and faint.get("f")==foe and faint.end>c.age and n.get("faint")==uid and int(n.get("seen",0))>0 and float(n.get("span",0))>0.0:
				tag = "swoon"
				proof = {"cuts":int(n.seen),"span":float(n.span)}
		"blood+sound":
			var drum: Dictionary = c.drums.get(uid,{})
			if drum.get("f")==foe and drum.count>0 and n.get("drum")==uid and n.has("heard") and n.heard.is_finite():
				tag = "heart_drum"
				proof = {"beats":int(drum.count),"remaining":float(drum.end)-c.age}
		"sound+blood":
			if n.get("staggered")==uid and foe.stagger>0.0 and h.event.momentum()>0.0 and ((c.mist_used and n.get("mist")==p.part_name) or (c.stains.has(uid) and c.stains[uid].p==p and n.get("washed")==p.part_name)):
				tag = "red_tide"
				proof = {"stagger":foe.stagger,"pressure":h.event.momentum()}
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _cz_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	var n: Dictionary = live.notes
	var count: int = live.hits.size()
	var pulses: int = live.get("hold",{}).get("pulses",0)
	if live.take=="ray" and id.begins_with("blood+"):
		for item: Dictionary in live.hits.slice(1):
			var extra: HitEvent = item.event
			var mark: bool = extra.get_meta(&"red_eye",0)==live.owner if id=="blood+nature" else not extra.has_meta(&"red_eye")
			if item.queued and mark and extra.school=="blood" and extra.kind=="cut" and extra.wet>0.0 and extra.get_meta(&"bone_safe",false):
				pulses += 1
		live.hold.pulses = pulses
	if count!=1+pulses or n.get("paid_off")!=foe or n.get("pressure")!=foe.get_instance_id():
		return -1
	if live.take=="ray" and id in ["lightning+blood","metal+blood"]:
		if pulses<1 or (id=="lightning+blood" and n.get("sustain")!=foe.get_instance_id()) or (id=="metal+blood" and pulses>2):
			return -1
	elif live.take=="ray" and id.begins_with("blood+"):
		# Briar refuses to seed the same stem twice. The Ray must still remain on target.
		if pulses==0 and id!="blood+nature":
			return -1
	elif pulses>0:
		return -1
	if id=="lightning+blood":
		return _bs_contacts("lightning+illusion",foe,live,contacts)
	for i: int in count:
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe or not live.hits[i].queued:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		var kind := "cut" if h.school=="blood" else ("burn" if id=="light+blood" else "blunt")
		if h.school!=id.get_slice("+",0) or h.kind!=kind:
			return -1
		if id=="nature+blood":
			if n.get("thorn")!=p or not h.get_meta(&"bone_safe",false):
				return -1
		elif not h.get_meta(&"school_trial",false):
			return -1
		if h.school=="blood" and (h.wet<=0.0 or (i==0 and h.get_meta(&"red_eye",-1)!=live.owner)):
			return -1
		if id=="metal+blood" and i==0 and h.get_meta(&"measured_cast",-1)!=live.owner:
			return -1
		if id=="psychic+blood" and (n.get("brow")!=p or h.get_meta(&"mind_cast",-1)!=live.wanted):
			return -1
	return count


# DB/DC. Keep each effect on the original caster, paid event and receiver.
const DB_OPTICS := ["light+lightning","light+metal","light+nature","light+psychic","light+sound"]


func _db_soak(foe: Fighter) -> bool:
	const Fork := preload("res://scripts/duel/pairs/arc_path.gd")
	await _choose(["wave"])
	var ci := m.court.caster
	var last: CastEvent = m.casters[0].last_event
	aim_at(m,foe.torso.global_position)
	await draw(m.court,pair_stroke(m,["wave"],"bolt"),ci.wand_hand())
	if not check(ci.charged() and m.casters[0].charge.ev.spec.subject=="water","draw Water before Water Flash"):
		return false
	aim_at(m,foe.torso.global_position)
	await tap(m.court,ci.wand_hand())
	await Kit.steps(self,HZ)
	var ev: CastEvent = m.casters[0].last_event
	return check(ev!=null and ev!=last and ev.slot==0 and ev.spec!=null and ev.spec.subject=="water" and ev.spec.payload=="" and ev.spec.form=="bolt" and ev.mana_before>ev.mana_after and foe.alive and Fork.wet(pairs_of(m),foe),"paid Water soaked the target")


func _db_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	foe.set_armor_pieces(["lorica","manica"] if id=="light+metal" else [])
	if id=="light+metal":
		var beside := feet+Vector3.FORWARD*1.44+UP*0.151
		if live.take=="cross":
			beside += Vector3.LEFT*1.62
		var stock: SolidPieces.Piece = m.court.solid.spawn({"mat":"metal_ingot","school":"metal","size_m":0.23,"mass_kg":2.41,"kind":"blunt","caster":foe,"pos":beside,"vel":Vector3.ZERO,"can_sever":false})
		if is_instance_valid(stock):
			stock.state = SolidPieces.REST
			stock.ground = true
		live.db_pole = stock
	if live.take=="cross":
		var run := 3.05 if id in DB_OPTICS else 2.61
		if id=="sound+light":
			run = 2.97
		live.mid = feet+Vector3.LEFT*run
	elif id in ["psychic+light","blood+levitation"]:
		live.aim_arm = foe.head
	elif id=="nature+light" and live.take!="ray":
		live.aim_arm = foe.by_name.shinR


func _db_wall(id: String,c: Node,live: Dictionary,opened: bool) -> bool:
	match id:
		"blood+levitation":
			if c.line.size()<3 or not c.line.all(func(q: Dictionary) -> bool: return q.at.is_finite() and not q.post and q.r>0.0):
				return false
			if not opened:
				return c.cross_at>c.age
			var scan := float(c.cross_at)-float(c.cfg.scan_s)
			return scan+0.00001>=live.alarm and scan<=c.age+0.00001 and c.cross_at>=c.age
		"levitation+blood":
			return _ct_wall("levitation+psychic",c,live,opened)
		"lightning+light":
			return _bs_start("lightning+illusion",c,live,true)
		"psychic+light":
			return _cd_wall("psychic+illusion",c,opened)
		"nature+light":
			return c.posts.size()>=3 and c.lanes.size()>=3 and c.lanes.all(func(q: Dictionary) -> bool: return q.at.is_finite() and q.end>c.age and q.r>0.0)
		"sound+light":
			return _tu_wall("sound+fire",c)
	if id in DB_OPTICS:
		return c.posts.size()>=3 and c.age<float(c.spec.duration_s) and c.posts.all(func(p: Vector3) -> bool: return p.is_finite())
	if not opened:
		return c.marks.size()>=3 and c.marks.all(func(q: Dictionary) -> bool: return q.at.is_finite() and q.due>c.age)
	return c.fields.any(func(q: Dictionary) -> bool: return q.at.is_finite() and q.end>c.age and q.r>0.0)


func _db_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = 0.0 if id=="psychic+light" else float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _db_wall(id,c,live,false)
		return
	if c.spec.form!="bolt":
		return
	match id:
		"psychic+light":
			live.launched = _vw_piece(c,live) and live.projectile.school=="psychic"
		"lightning+light":
			live.launched = _bs_start("lightning+illusion",c,live,false) or (c.thrown.is_empty() and c.due.size()==1 and c.due[0].a.is_equal_approx(c.ev.tip) and c.due[0].b.is_finite())
		"metal+light":
			live.launched = _bs_start("metal+illusion",c,live,false)
		"nature+light":
			live.launched = c.thrown.is_empty() and _cd_front("nature+illusion",c).is_finite()
		"sound+light":
			live.launched = _tu_start("sound+fire",c,live,false)
		"blood+levitation":
			live.launched = _vw_piece(c,live) and live.projectile.school=="blood" and live.projectile.mass_kg>0.0
		"levitation+blood":
			live.launched = c.gates.size()==1 and c.gates.front().mode=="sail" and c.gates.front().at.is_finite() and c.gates.front().goal.is_finite()
		_:
			live.launched = id in DB_OPTICS and c.thrown.is_empty() and not c.streaks.is_empty() and c.streaks[0].a.is_equal_approx(c.ev.tip) and c.streaks[0].b.is_finite()


func _db_front(id: String,c: Node) -> Vector3:
	if id=="light+lightning":
		# The arc continues past the struck limb. Only the paid beam segment
		# ending on the original contact star shows its arrival on this body.
		if c.streaks.is_empty() or c.stars.is_empty() or not c.told.has("pit"):
			return Vector3.INF
		var segment: Dictionary = c.streaks.front()
		var struck_part: VoxelPart = c.told.pit
		if not is_instance_valid(struck_part) or struck_part.missing or struck_part.severed or struck_part.fighter!=m.wizard(1).f:
			return Vector3.INF
		if segment.a.is_equal_approx(c.ev.tip) and segment.a.distance_to(segment.b)>0.25 and segment.b.is_equal_approx(c.stars.front().at) and struck_part.global_position.distance_to(segment.b)<struck_part.half_ext.length()+0.28:
			return segment.b
		return Vector3.INF
	if id in DB_OPTICS:
		return _bo_front("light+beasts",c)
	match id:
		"lightning+light": return _bs_front(c)
		"nature+light": return _cd_front("nature+illusion",c)
		"sound+light": return _tu_front("sound+fire",c)
		"levitation+blood": return _ct_front("levitation+psychic",c)
	return Vector3.INF


func _db_note(_id: String,_c: Node,what: String,value: Variant,live: Dictionary,foe: Fighter) -> void:
	if what=="pressure" and value==foe.get_instance_id() and live.take=="cross":
		_step_in_until = -1


func _db_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if live.take=="cross":
		if _vw_turn and live.entry and float(live.before.x)-foe.torso.global_position.x>0.45:
			_vw_turn = false
		if live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)) and _db_wall(id,c,live,true):
			live.entry = true
			live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
			if live.clear:
				_step_in_until = clock+roundi(HZ*1.34)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	if id=="metal+light" and live.take=="ray":
		live.hold.pulses = int(c.repeats.get(uid,0))
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var tag := ""
	var proof := {}
	var focus := p.global_position
	match id:
		"light+lightning":
			if n.get("charged")==foe and n.get("pit")==p and h.event.heat>0.0 and is_instance_valid(Matter.current):
				var charge := float(Matter.current.read(p).charge)
				if charge>0.0:
					tag = "ion_channel"
					proof = {"charge":charge,"heat":h.event.heat}
		"lightning+light":
			var lit: Dictionary = c.lit.get(uid,{})
			if n.get("entry")==p and n.get("revealed")==uid and lit.get("f")==foe and lit.end>c.age and h.event.charge_e>0.0:
				tag = "arc_eye"
				proof = {"charge":h.event.charge_e,"remaining":float(lit.end)-c.age}
		"light+metal":
			var pivot: Dictionary = c.pivots.get(uid,{})
			if n.get("pit")==p and pivot.get("f")==foe and pivot.pole==live.db_pole and is_instance_valid(pivot.pole) and pivot.kg>0.0 and pivot.spent>0.0 and n.has("needle") and n.has("rotated") and foe.has_meta(&"ord_compass") and foe.get_meta(&"ord_compass")==c:
				tag = "compass"
				proof = {"metal":float(pivot.kg),"spent":float(pivot.spent),"heat":h.event.heat}
				focus = foe.torso.global_position
		"metal+light":
			var rod: Dictionary = c.changes.get(p.get_instance_id(),{})
			if rod.get("p")==p and rod.f==foe and c._attached(rod) and is_instance_valid(rod.piece) and float(rod.weight)>0.0 and n.get("iron_target")==p and n.get("silver")==rod.id and n.get("pin")==rod.id and rod.get("polished",false) and foe.has_meta(&"ord_mirror_slug") and foe.get_meta(&"ord_mirror_slug")==c:
				tag = "mirror_slug"
				proof = {"mass":float(rod.weight),"pin":int(rod.id)}
		"light+nature":
			var knot: Dictionary = c.knots.get(uid,{})
			if n.get("pit")==p and knot.get("f")==foe and n.get("sprout")==knot.p and knot.p.fighter==foe and is_instance_valid(knot.g) and not knot.g.done and knot.p in knot.g.limbs:
				tag = "phototropism"
				proof = {"ankle":String(knot.p.part_name),"heat":h.event.heat}
				focus = knot.p.global_position
		"nature+light":
			var strip: Dictionary = c.lit.get(uid,{})
			if strip.get("f")==foe and strip.end>c.age and n.has("bloom") and n.get("revealed")==uid and n.get("thorn")==p and c.lanes.size()>0:
				tag = "sunstrip"
				proof = {"remaining":float(strip.end)-c.age,"blooms":c.lanes.size()}
		"light+psychic":
			var pin: Dictionary = c.pins.get(uid,{})
			if n.get("pit")==p and pin.get("f")==foe and pin.p==p and pin.cam==m.inputs[1].cam and pin.end>c.age and n.get("pin")==uid and foe.has_meta(&"ord_fixation") and foe.get_meta(&"ord_fixation")==c:
				tag = "fixation"
				proof = {"remaining":float(pin.end)-c.age,"heat":h.event.heat}
		"psychic+light":
			if n.get("brow")==p and p==foe.head and n.get("cleansed")==uid and c.warmed.has(uid) and c.stars.any(func(q: Dictionary) -> bool: return q.f==foe and not q.ally):
				tag = "open_eye"
				proof = {"recoil":h.event.momentum()}
		"light+sound":
			if n.get("pit")==p and n.get("staggered")==uid and foe.stagger>0.0 and not n.has("silenced") and not n.has("snapped"):
				tag = "sniper_shatter"
				proof = {"stagger":foe.stagger,"heat":h.event.heat}
		"sound+light":
			if n.get("blink")==uid and c.home.blinded(foe) and c.controlled.has(uid) and n.has("bubble") and not n.has("dry") and c.bubbles.any(func(q: Dictionary) -> bool: return q.at.is_equal_approx(h.event.point)):
				tag = "water_flash"
				proof = {"pressure":h.event.momentum()}
		"blood+levitation":
			var rise: Dictionary = c.rising.get(uid,{})
			if rise.get("f")==foe and n.get("float")==uid and foe.has_meta(&"ord_head_rush") and foe.get_meta(&"ord_head_rush")==c and foe.in_air():
				var lifted := float(foe.torso.global_position.y-rise.from.y)
				if lifted>0.06:
					tag = "head_rush"
					proof = {"height":lifted}
					focus = foe.torso.global_position
		"levitation+blood":
			var cup: Dictionary = c.bubbles.get(p.get_instance_id(),{})
			if cup.get("p")==p and cup.f==foe and c._safe(cup) and n.get("cupped")==cup.id and float(cup.volume)>0.0 and n.has("stored") and h.event.get_meta(&"bubble_impact",0)==live.owner:
				tag = "blood_bubble"
				proof = {"volume":float(cup.volume),"radius":float(c._radius(cup))}
				focus = c._centre(cup)
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _db_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	var n: Dictionary = live.notes
	var count: int = live.hits.size()
	var pulses: int = live.get("hold",{}).get("pulses",0)
	if live.take=="ray" and id=="blood+levitation":
		for item: Dictionary in live.hits.slice(1):
			var extra: HitEvent = item.event
			if item.queued and not extra.has_meta(&"red_eye") and extra.school=="blood" and extra.kind=="cut" and extra.wet>0.0 and extra.get_meta(&"bone_safe",false):
				pulses += 1
		live.hold.pulses = pulses
	if count!=1+pulses or n.get("paid_off")!=foe or n.get("pressure")!=foe.get_instance_id():
		return -1
	if live.take=="ray" and id in ["lightning+light","metal+light","blood+levitation"]:
		if pulses<1 or (id=="lightning+light" and n.get("sustain")!=foe.get_instance_id()) or (id=="metal+light" and pulses>2):
			return -1
	elif pulses>0:
		return -1
	if id=="lightning+light":
		return _bs_contacts("lightning+illusion",foe,live,contacts)
	for i: int in count:
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe or not live.hits[i].queued:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		var kind := "cut" if h.school=="blood" else ("burn" if id in DB_OPTICS else "blunt")
		if h.school!=id.get_slice("+",0) or h.kind!=kind or not h.get_meta(&"bone_safe",false):
			return -1
		if id=="nature+light":
			if n.get("thorn")!=p:
				return -1
		elif not h.get_meta(&"school_trial",false):
			return -1
		if id in DB_OPTICS and (n.get("pit")!=p or h.heat<=0.0):
			return -1
		if h.school=="blood" and (h.wet<=0.0 or (i==0 and h.get_meta(&"red_eye",-1)!=live.owner)):
			return -1
		if id=="metal+light" and i==0 and h.get_meta(&"measured_cast",-1)!=live.owner:
			return -1
		if id=="psychic+light" and (n.get("brow")!=p or h.get_meta(&"mind_cast",-1)!=live.wanted):
			return -1
		if id=="levitation+blood" and h.get_meta(&"bubble_impact",-1)!=live.owner:
			return -1
	return count


# DD/DE. The lottery must pay for and dispatch the same real card.
const DD_FORCE := ["arcane+blood","arcane+life","arcane+gravity","arcane+alchemy","arcane+animation"]
const DD_CARDS := ["arcane+chaos","chaos+arcane"]
const DDLots := preload("res://scripts/duel/pairs/force_lots.gd")


# Match the visible stack to the same solid box, using the courtyard stone mesh.
func _dd_stone(foot: Vector3,width: float,rows: int,height: float,depth: float) -> Breakable:
	var slab := BoxShape3D.new()
	slab.size = Vector3(width,height,depth)
	var wall := Breakable.make(m.court,"ac_low_wall","stone",foot,0.0,slab,UP*(height*0.5),[],{},false)
	wall.has_chunk_model = false
	wall.visual = Node3D.new()
	wall.add_child(wall.visual)
	var rise := height/rows
	for i: int in rows:
		var block := VoxelArt.make("ac_low_wall")
		wall.visual.add_child(block)
		block.rotation.y = PI*0.5
		block.scale = Vector3(depth/3.1,rise/0.9,width/0.6)
		block.position = UP*rise*i-block.basis*Vector3(0.02,0.0,0.02)
	return wall


func _dd_unarmored() -> bool:
	for index: int in [0,1]:
		var f: Fighter = m.wizard(index).f
		var cells := f.armor_cells(f.by_name.keys())
		if int(cells.all)!=0 or int(cells.on)!=0:
			return false
	return true


func _dd_seed(id: String,form: String) -> int:
	var first: bool = id=="chaos+arcane"
	var cfg: Dictionary = Tuning.value(Pairs.table()[id].tuning)
	var bare := DDLots.pool(Pairs.table(),form,first,false)
	var stock := DDLots.pool(Pairs.table(),form,first,true)
	var probe := Pairs.new()
	var serial: int = probe.serial+1
	probe.free()
	for value in range(1,40001):
		var a := DDLots.draw(bare,cfg,serial,value,first)
		if a.id=="lightning":
			var b := DDLots.draw(stock,cfg,serial,value,first)
			if b.id=="lightning":
				return value
	return -1


func _dd_channel(id: String,c: Node) -> Node:
	if not is_instance_valid(c) or c.plays.size()!=1 or not is_instance_valid(c.actor) or c.actor!=c.plays[0]:
		return null
	return c.actor if _cp_child(id,c.actor,c.ev) else null


func _dd_roll(id: String,c: Node,live: Dictionary) -> void:
	var ch := _dd_channel(id,c)
	if not is_instance_valid(ch) or c.ticket.is_empty() or c.ticket.tickets.size()!=1 or c.ticket.serial!=live.wanted or c.ticket.origin!=id or c.ticket.form!=c.spec.form:
		return
	var card: Dictionary = c.ticket.tickets[0]
	var seed_id: int = c.home.room.seed_of()
	var first: bool = id=="chaos+arcane"
	var order := "lightning+arcane" if first else "arcane+lightning"
	var pool := DDLots.pool(c.home.table(),c.spec.form,first,bool(c.ticket.stock),bool(c.ticket.slots))
	if c.ticket!=c.spec.get_meta(DDLots.TICKET,{}) or c.spec.mana_cost<=0.0 or c.ticket.price.total<=0.0 or seed_id!=_dd_seed(id,c.spec.form) or card.id!="lightning" or card.order!=order or pool.size()!=c.ticket.count or card!=DDLots.draw(pool,c.cfg,c.cast_id,seed_id,first):
		return
	if ch.spec.subject+"+"+ch.spec.payload!=order or ch.spec.form!=c.spec.form or c.settled!=order or c.roll_ids!=[order] or c.told.get("paid_orders")!=1 or c.told.get("rolled")!=order:
		return
	live.dd_seed = seed_id
	live.dd_native = ch.get_instance_id()
	if live.take=="ray":
		live.launched = c.spec.form=="beam" and _ap_jet(c,live)
		ch.tree_exiting.connect(func() -> void:
			if live.hold.released and ch.held<0.0 and _film_stream(ch).is_empty():
				live.hold.stopped = true)
	elif live.take=="cross":
		_cv_launch(order,ch,live)
	elif first:
		if ch.spec.form=="bolt" and ch.thrown.is_empty():
			if ch.due.size()==1:
				live.launched = ch.due[0].a.is_equal_approx(ch.ev.tip) and ch.due[0].b.is_finite()
			elif ch.due.is_empty() and not ch.arcs.is_empty():
				var lead: Dictionary = ch.arcs[0]
				var target: VoxelPart = ch.told.get("entry")
				live.launched = is_instance_valid(target) and target.fighter==m.wizard(1).f and lead.a.is_equal_approx(ch.ev.tip) and lead.born<=ch.age and ch.age-lead.born<ch.cfg.arc_s and lead.a.distance_to(lead.b)>0.53
	else:
		_cv_launch(order,ch,live)


func _dd_wound(foe: Fighter) -> bool:
	const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
	var ci := m.court.caster
	var before: CastEvent = m.casters[0].last_event
	await _choose(["barb"])
	aim_at(m,foe.torso.global_position)
	await draw(m.court,pair_stroke(m,["barb"],"bolt"),ci.wand_hand())
	if not check(ci.charged() and m.casters[0].charge.ev.spec.subject=="blades","draw blade before Force Press"):
		return false
	aim_at(m,foe.torso.global_position)
	await tap(m.court,ci.wand_hand())
	await Kit.steps(self,HZ)
	var blade: CastEvent = m.casters[0].last_event
	return check(blade!=null and blade!=before and blade.slot==0 and blade.spec!=null and blade.spec.subject=="blades" and blade.spec.payload=="" and blade.spec.form=="bolt" and blade.mana_before>blade.mana_after and foe.alive and Suture.has_wound(foe),"paid blade opened the target")


func _dd_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
	check(_dd_unarmored(),"unarmored before draw "+id+" "+String(live.take))
	if id=="gravity+arcane":
		live.drop_frames = 0
	if id=="arcane+blood":
		live.dd_cuts = Suture.wounds(foe)
	if id in ["arcane+animation","animation+arcane"]:
		var slab := BoxShape3D.new()
		slab.size = Vector3(0.89,0.73,0.43)
		var seat := m.wizard(0).f.torso.global_position.slide(UP)+Vector3.RIGHT*0.64+Vector3.FORWARD*1.12
		if id=="arcane+animation" and live.take=="ray":
			seat = m.wizard(0).f.torso.global_position.slide(UP)+Vector3.RIGHT*1.75+Vector3.FORWARD*1.12
		var bench := Breakable.make(m.court,"env_bench","wood",seat,0.0,slab,UP*0.37,[],{},false)
		live.dd_bench = bench.get_instance_id()
		if (id=="arcane+animation" and live.take=="ray") or (id=="animation+arcane" and live.take=="close"):
			bench.visual = VoxelArt.make("env_bench")
			bench.add_child(bench.visual)
			bench.visual.scale = Vector3(0.89/1.60,0.73/0.60,0.43/0.425)
			bench.visual.position = UP*0.005-bench.visual.basis*Vector3(0.005,0.0,0.0075)
		if id=="animation+arcane" and live.take=="close":
			# Real stone behind the rival, exactly as in the actor's slam test.
			live.dd_stop = _dd_stone(feet+Vector3.RIGHT*1.47,0.47,3,2.57,3.28)
	if live.take=="cross":
		var run := 2.43 if id in DD_FORCE else 2.61
		if id=="animation+arcane":
			run = 3.14
		if id=="gravity+arcane":
			run = 2.13
			# Tile would collapse at the warning and remove the late hazard.
			# Give this run a solid, visible floor under the marked row.
			live.dd_ground = FloorLayer.build(m.court,Rect2(feet.x-4.17,feet.z-2.25,4.97,4.50),0.032,true)
		live.mid = feet+Vector3.LEFT*run
	elif id=="blood+arcane":
		live.aim_arm = foe.head


func _dd_wall(id: String,c: Node,live: Dictionary,opened: bool) -> bool:
	if id in DD_FORCE:
		return c.sites.size()>=3 and c.sites.all(func(site: Dictionary) -> bool: return site.at.is_finite() and (site.ready<=c.age if opened else site.ready>c.age))
	if id=="blood+arcane":
		return _cz_wall(id,c,live,opened)
	if id=="animation+arcane":
		return c.prop.get("id")==live.dd_bench and is_instance_valid(c.gate) and c.gate.is_inside_tree() and c.gate.collision_layer!=0 and not c.gate.broken and c.gate.get_meta(&"awake_wall",false) and c.cover_until>c.age
	if not opened:
		return c.marks.size()>=3 and c.marks.all(func(q: Dictionary) -> bool: return q.at.is_finite() and q.due>c.age and q.r>0.0)
	return c.fields.any(func(q: Dictionary) -> bool: return q.at.is_finite() and q.end>c.age and q.r>0.0)


func _dd_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = Tuning.f("combo.gravity_drop_delay_s") if id=="gravity+arcane" else float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _dd_wall(id,c,live,false)
		return
	if c.spec.form!="bolt":
		return
	if id=="gravity+arcane":
		live.launched = c.sky and c.thrown.is_empty() and c.marks.size()==1 and c.marks[0].at.is_finite() and c.marks[0].due>c.age and is_equal_approx(c.marks[0].due-c.marks[0].born,Tuning.f("combo.gravity_drop_delay_s"))
	elif id=="animation+arcane":
		live.launched = c.prop.get("id")==live.dd_bench and c.thrown.is_empty() and not c.wake.is_empty() and c.wake.from.is_equal_approx(c.ev.tip) and c.wake.go>c.age
	else:
		live.launched = _vw_piece(c,live) and live.projectile.school==id.get_slice("+",0) and (id not in DD_FORCE or live.projectile.has_meta(&"violet_share"))


func _dd_front(id: String,c: Node) -> Vector3:
	if id=="chaos+arcane":
		var ch := _dd_channel(id,c)
		if is_instance_valid(ch):
			return _bs_front(ch)
	return Vector3.INF


func _dd_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if id in DD_CARDS:
		var ch := _dd_channel(id,c)
		if not live.has("dd_seed") or not is_instance_valid(ch) or ch.get_instance_id()!=live.dd_native:
			return
		_cv_frame(c.settled,ch,foe,live)
		if live.response:
			live.proof.card = c.settled
			live.proof.draw_seed = live.dd_seed
			live.effect_name = "sure_hand" if id=="arcane+chaos" else "high_draw"
		return
	if id=="animation+arcane" and live.take in ["wide","close"] and not live.has("projectile") and not c.thrown.is_empty():
		live.dd_launched = _vw_piece(c,live) and c._owns_prop(live.projectile) and live.projectile.school=="animation"
	if live.take=="cross":
		if live.launched and not live.has("clear") and c.age>=maxf(0.79,float(live.alarm)) and _dd_wall(id,c,live,true):
			live.entry = true
			live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
			if live.clear:
				_step_in_until = clock+roundi(HZ*1.36)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var tag := ""
	var proof := {}
	var focus := p.global_position
	match id:
		"arcane+blood":
			var cut: VoxelPart = n.get("pressed")
			if is_instance_valid(cut) and cut.fighter==foe and cut in live.dd_cuts and cut.bleed+cut.artery==0.0 and c.spent.has(cut.get_instance_id()) and n.get("loss",0.0)>0.0:
				tag = "force_press"
				proof = {"wound":String(cut.part_name),"blood":float(n.loss)}
				focus = cut.global_position
		"blood+arcane":
			var sign_: Dictionary = c.signs.get(uid,{})
			if preload("res://scripts/duel/pairs/edge_flow.gd").tissue(h.result,p) and n.get("stamped")==p and n.get("marked")==uid and sign_.get("p")==p and sign_.f==foe and c._valid_sign(sign_) and c.source.has_meta(&"ord_sigil") and c.source.get_meta(&"ord_sigil")==c:
				tag = "blood_sigil"
				proof = {"remaining":float(sign_.until)-c.age,"wet":h.event.wet}
				focus = c._point_on(sign_)
		"arcane+life":
			var rest: Dictionary = c.rests.get(uid,{})
			if not rest.is_empty() and c._valid_rest(rest) and rest.f==foe and not rest.aid and n.get("elbow" if rest.arm else "knee")==rest.p and rest.p.has_meta(&"ord_straight") and rest.p.get_meta(&"ord_straight")==c:
				tag = "force_brace"
				proof = {"joint":String(rest.p.part_name),"remaining":float(rest.end)-c.age}
				focus = rest.p.global_position
		"life+arcane":
			var seal: Dictionary = c.seals.get(uid,{})
			if n.get("parasite")==uid and seal.get("f")==foe and seal.p==p and not seal.ally and c._valid_seal(seal):
				tag = "life_seal"
				proof = {"remaining":float(seal.end)-c.age}
		"arcane+gravity":
			var well: Dictionary = c.wells.get(uid,{})
			if well.get("f")==foe and well.paid and well.pull and c.age>=well.ready and n.get("well")==well.at and n.has("snap") and foe.has_meta(&"ord_snap_well") and foe.get_meta(&"ord_snap_well")==c:
				var toward: Vector3 = (well.at-foe.torso.global_position).slide(UP)
				var pulled: Vector3 = n.snap
				if pulled.dot(toward)>0.0:
					tag = "snap_well"
					proof = {"gap":toward.length(),"delay":float(live.at.snap)-float(live.at.well)}
					focus = well.at
		"gravity+arcane":
			for field: Dictionary in c.fields:
				if live.take=="cross" and (not is_instance_valid(live.get("dd_ground")) or not n.has("bedrock") or field.get("hole",false)):
					continue
				if field.seen.has(uid) and n.has("landed") and field.at.is_finite() and field.end>c.age and field.t>=field.due and h.event.velocity.y<0.0:
					tag = "drive_down"
					proof = {"drop":float(field.t)-float(field.born),"down":-h.event.velocity.y}
					focus = field.at+UP*0.9
		"arcane+alchemy":
			var lens: Dictionary = c.lenses.get(uid,{})
			if n.get("lens")==p and lens.get("p")==p and lens.f==foe and c._valid_lens(lens) and not lens.spent:
				tag = "emerald_lens"
				proof = {"radius":float(lens.r),"remaining":float(lens.end)-c.age}
				focus = p.to_global(lens.lp)
		"alchemy+arcane":
			var gem: Dictionary = c.gems.get(p.get_instance_id(),{})
			if gem.get("p")==p and gem.f==foe and c._live_gem(gem) and n.get("contact")==p and n.get("sealed")==p and gem.cell.is_empty() and n.get("whole")==false and c.age>gem.born:
				tag = "gem_seal"
				# This spell locks until the seal breaks. Measure observed time on real skin.
				proof = {"held":float(c.age)-float(gem.born),"surface":true}
				focus = p.to_global(gem.lp)
		"arcane+animation":
			if is_instance_valid(c.port) and c.port.pair==c and c.port.origin_id==live.dd_bench and not c.port.dead and c.port.hp>0.0 and c.port.ward==c.source and n.get("protect")==c.source.get_instance_id() and c.port.is_inside_tree():
				tag = "force_guard"
				proof = {"reserve":float(n.reserve),"mass":float(c.port.kg)}
				focus = c.port.global_position
		"animation+arcane":
			if c.prop.get("id")==live.dd_bench and n.get("nose")==live.dd_bench and n.get("carried")==uid and c.nose.get("f")==foe and c.nose.p==p and c.nose.path>0.05 and c.nose.path<=c.nose.limit+0.12 and foe.has_meta(&"ord_ram_nose") and foe.get_meta(&"ord_ram_nose")==c:
				if live.take=="close":
					live.dd_cap = float(c.nose.limit)
				else:
					tag = "force_ram"
					proof = {"path":float(c.nose.path),"limit":float(c.nose.limit)}
					focus = foe.torso.global_position
			if live.take=="close" and live.has("dd_cap") and c.nose.is_empty() and not foe.has_meta(&"ord_ram_nose") and c.fragments.size()==1 and live.hits.size()==2:
				var rock: Breakable = live.dd_stop
				var impact: Dictionary = c.fragments[0]
				var mark: Vector3 = impact.at
				var normal: Vector3 = impact.normal
				var slam: Dictionary = live.hits[1]
				if not is_instance_valid(rock) or rock.broken or rock.kind!="stone" or not rock.is_inside_tree() or rock.collision_layer==0:
					return
				var rock_point := rock.to_local(mark)
				if absf(rock_point.x+0.235)>0.04 or absf(rock_point.y-1.285)>1.32 or absf(rock_point.z)>1.66 or normal.dot(Vector3.LEFT)<0.98 or n.get("stone")!=mark:
					return
				if not slam.queued or slam.limb!=foe.torso or slam.event.get_meta(&"force_ram_wall",-1)!=live.dd_bench or slam.event.velocity.dot(h.event.velocity)>=0.0:
					return
				if n.get("travel",0.0)>0.2 and n.travel<=live.dd_cap+0.12 and n.get("slam_budget",0.0)>0.0 and n.has("stopped") and live.at.stone>=live.at.carried and c.age>=impact.born and c.age-impact.born<0.39:
					tag = "force_ram"
					proof = {"path":float(n.travel),"limit":float(live.dd_cap),"slam":float(slam.event.momentum()),"cap":float(n.slam_budget)}
					focus = mark+normal*0.12
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _dd_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	var n: Dictionary = live.notes
	if not check(_dd_unarmored(),"unarmored after contact "+id+" "+String(live.take)):
		return -1
	var count: int = live.hits.size()
	var pulses: int = live.get("hold",{}).get("pulses",0)
	if live.take=="ray" and id=="blood+arcane":
		for item: Dictionary in live.hits.slice(1):
			var extra: HitEvent = item.event
			if item.queued and not extra.has_meta(&"red_eye") and extra.school=="blood" and extra.kind=="cut" and extra.wet>0.0 and extra.get_meta(&"bone_safe",false):
				pulses += 1
		live.hold.pulses = pulses
	var crash: bool = id=="animation+arcane" and live.take=="close"
	if count!=(2 if crash else 1+pulses) or n.get("paid_off")!=foe or n.get("pressure")!=foe.get_instance_id():
		return -1
	if crash:
		if (DisplayServer.get_name()!="headless" and stills=="" and live.effect_frames<4) or not live.proof.has("slam") or live.proof.slam>live.proof.cap+0.001:
			return -1
	if live.take=="ray" and id in ["blood+arcane","chaos+arcane"]:
		if pulses<1 or (id=="chaos+arcane" and n.get("sustain")!=foe.get_instance_id()):
			return -1
	elif pulses>0:
		return -1
	if id in DD_CARDS:
		if not live.has("dd_native") or live.hits.is_empty() or live.hits[0].event.get_meta(&"rolled_actor",-1)!=live.dd_native:
			return -1
		if id=="chaos+arcane":
			return _bs_contacts("lightning+illusion",foe,live,contacts)
	if id=="animation+arcane" and live.take in ["wide","close"] and not live.get("dd_launched",false):
		return -1
	for i: int in count:
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe or not live.hits[i].queued or not h.get_meta(&"school_trial",false) or not h.get_meta(&"bone_safe",false):
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		var school := "arcane" if id=="animation+arcane" else id.get_slice("+",0)
		if h.school!=school or h.kind!=("cut" if school=="blood" else "blunt"):
			return -1
		if id in DD_FORCE or id=="arcane+chaos":
			if h.get_meta(&"force_order",-1)!=live.get("dd_native",live.owner) or n.get("hit")!=p:
				return -1
		if school=="blood" and (h.wet<=0.0 or (i==0 and h.get_meta(&"red_eye",-1)!=live.owner)):
			return -1
		if id=="life+arcane" and h.get_meta(&"living_scale",-1)!=live.owner:
			return -1
		if id=="alchemy+arcane" and h.get_meta(&"transmute_owner",-1)!=live.owner:
			return -1
		if id=="animation+arcane":
			if i==0:
				if not h.get_meta(&"gauge_body",false) or h.get_meta(&"ord_ram_entry",-1)!=live.owner:
					return -1
			elif not crash or p!=foe.torso or h.get_meta(&"force_ram_wall",-1)!=live.dd_bench:
				return -1
	return count


# DF/DG. Verify the native card, contact and effect on the real target.
const DF_CARDS := ["blood+chaos","chaos+blood"]
const DFLots := preload("res://scripts/duel/pairs/vein_lots.gd")
const DFHide := preload("res://scripts/duel/pairs/hide_patch.gd")
const DFEdge := preload("res://scripts/duel/pairs/edge_flow.gd")


func _df_seed(id: String,form: String) -> int:
	var first: bool = id=="chaos+blood"
	var cfg: Dictionary = Tuning.value(Pairs.table()[id].tuning)
	var bare := DFLots.pool(Pairs.table(),form,first,false)
	var stock := DFLots.pool(Pairs.table(),form,first,true)
	var probe := Pairs.new()
	var serial: int = probe.serial+1
	probe.free()
	for value in range(1,40001):
		var a := DFLots.draw(bare,cfg,serial,value,first)
		if a.id=="arcane":
			var b := DFLots.draw(stock,cfg,serial,value,first)
			if b.id=="arcane":
				return value
	return -1


func _df_roll(id: String,c: Node,live: Dictionary) -> void:
	var ch := _dd_channel(id,c)
	if not is_instance_valid(ch) or c.ticket.is_empty() or c.ticket.tickets.size()!=1 or c.ticket.serial!=live.wanted or c.ticket.origin!=id or c.ticket.form!=c.spec.form:
		return
	var card: Dictionary = c.ticket.tickets[0]
	var seed_id: int = c.home.room.seed_of()
	var first: bool = id=="chaos+blood"
	var order := "arcane+blood" if first else "blood+arcane"
	var pool := DFLots.pool(c.home.table(),c.spec.form,first,bool(c.ticket.stock),bool(c.ticket.slots))
	if c.ticket!=c.spec.get_meta(DFLots.TICKET,{}) or c.ev.blood_debt<=0.0 or c.ev.wound_bleed<=0.0 or c.ticket.payer!=c.source.get_instance_id() or not c.ticket.marks.parts.is_empty() or c.ticket.price.total<=0.0 or seed_id!=_df_seed(id,c.spec.form) or card.id!="arcane" or card.order!=order or pool.size()!=c.ticket.count or card!=DFLots.draw(pool,c.cfg,c.cast_id,seed_id,first):
		return
	if ch.spec.subject+"+"+ch.spec.payload!=order or ch.spec.form!=c.spec.form or c.settled!=order or c.roll_ids!=[order] or c.told.get("paid_orders")!=1 or c.told.get("rolled")!=order:
		return
	live.df_seed = seed_id
	live.df_native = ch.get_instance_id()
	if live.take=="ray":
		live.launched = c.spec.form=="beam" and _ap_jet(c,live)
		ch.tree_exiting.connect(func() -> void:
			if live.hold.released and ch.held<0.0 and _film_stream(ch).is_empty():
				live.hold.stopped = true)
	elif live.take=="cross":
		_dd_launch(order,ch,live)
	elif ch.spec.form=="bolt" and _vw_piece(ch,live):
		var shot: SolidPieces.Piece = live.projectile
		live.launched = (shot.school=="chaos" and shot.get_meta(&"grave_body","")=="arcane" and shot.has_meta(&"violet_share")) if first else (shot.school=="blood" and shot.kind=="cut" and shot.mass_kg>0.0 and not shot.can_sever and shot.wet==0.0 and shot.get_meta(&"school_trial",false))


func _df_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
	check(_dd_unarmored(),"unarmored before draw "+id+" "+String(live.take))
	if id in ["gravity+blood","gravity+life"]:
		live.drop_frames = 0
	if id in ["animation+blood","chaos+blood"]:
		live.dd_cuts = Suture.wounds(foe)
	if id=="life+alchemy":
		live.df_wand = m.wizard(1).held_wand()
	if id in ["blood+animation","animation+blood"]:
		var slab := BoxShape3D.new()
		slab.size = Vector3(0.89,0.73,0.43)
		var seat := m.wizard(0).f.torso.global_position.slide(UP)+Vector3.RIGHT*0.64+Vector3.FORWARD*1.12
		if id=="blood+animation":
			seat = feet+Vector3.RIGHT*0.45+Vector3.FORWARD*1.08
		var bench := Breakable.make(m.court,"env_bench","wood",seat,0.0,slab,UP*0.37,[],{},false)
		live.df_bench = bench.get_instance_id()
		bench.visual = VoxelArt.make("env_bench")
		bench.add_child(bench.visual)
		bench.visual.scale = Vector3(0.89/1.60,0.73/0.60,0.43/0.425)
		bench.visual.position = UP*0.005-bench.visual.basis*Vector3(0.005,0.0,0.0075)
	if live.take=="cross":
		var run := 2.61
		if id=="animation+blood":
			run = 3.14
		elif id=="gravity+blood":
			run = 2.10
		elif id=="gravity+life":
			run = 1.62
		elif id=="chaos+blood":
			run = 2.43
		live.mid = feet+Vector3.LEFT*run
	elif id.begins_with("blood+"):
		live.aim_arm = foe.head


func _df_spill(c: Node,live: Dictionary) -> bool:
	# The opening paid blade can leave supported blood on the floor.
	# Risen Pool always spends a live deposit before a loose prop.
	if c.raised.size()!=1 or c.told.get("pool",0)!=1 or c.prop.get("id")!=live.wanted or c.prop.get("kind")!="blood" or not is_same(c.raised[0],c.prop):
		return false
	var pool: Dictionary = c.prop.get("ord_red_pool",{})
	var bank: Node = c.home.get_node_or_null("PairedBlood")
	if not is_instance_valid(bank) or pool.get("donor",0)!=m.wizard(1).f.get_instance_id() or float(pool.get("v",0.0))<=0.00001:
		return false
	if pool.at!=c.prop.at or c.prop.at!=c.told.get("lifted") or not is_equal_approx(float(pool.v),float(c.prop.kg)):
		return false
	for mark: Dictionary in bank.pool_marks:
		if is_same(mark,pool):
			return false
	return true


func _df_wall(id: String,c: Node,live: Dictionary,opened: bool) -> bool:
	if id.begins_with("blood+"):
		return _cz_wall(id,c,live,opened)
	if id=="animation+blood":
		return _df_spill(c,live) and is_instance_valid(c.gate) and c.gate.is_inside_tree() and c.gate.collision_layer!=0 and not c.gate.broken and c.gate.get_meta(&"awake_wall",false) and c.cover_until>c.age
	if not opened:
		return c.marks.size()>=3 and c.marks.all(func(q: Dictionary) -> bool: return q.at.is_finite() and q.due>c.age and q.r>0.0)
	return c.fields.any(func(q: Dictionary) -> bool: return q.at.is_finite() and q.end>c.age and q.r>0.0)


func _df_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = Tuning.f("combo.gravity_drop_delay_s") if c.spec.subject=="gravity" else float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _df_wall(id,c,live,false)
		return
	if c.spec.form!="bolt":
		return
	if c.spec.subject=="gravity":
		live.launched = c.sky and c.thrown.is_empty() and c.marks.size()==1 and c.marks[0].at.is_finite() and c.marks[0].due>c.age and is_equal_approx(c.marks[0].due-c.marks[0].born,Tuning.f("combo.gravity_drop_delay_s"))
	elif id=="animation+blood":
		live.launched = _df_spill(c,live) and c.thrown.is_empty() and not c.wake.is_empty() and c.wake.from.is_equal_approx(c.prop.at+UP*0.29) and c.wake.go>c.age
	else:
		live.launched = _vw_piece(c,live) and live.projectile.school==id.get_slice("+",0) and live.projectile.mass_kg>0.0


func _df_front(_id: String,_c: Node) -> Vector3:
	return Vector3.INF


func _df_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	if id in DF_CARDS:
		var ch := _dd_channel(id,c)
		if not live.has("df_seed") or not is_instance_valid(ch) or ch.get_instance_id()!=live.df_native:
			return
		_dd_frame(c.settled,ch,foe,live)
		if live.response:
			live.proof.card = c.settled
			live.proof.draw_seed = live.df_seed
			live.proof.paid = float(c.ev.blood_debt)
			live.proof.bleed = float(c.ev.wound_bleed)
			live.effect_name = "wound_draw" if id=="blood+chaos" else "blood_bid"
		return
	if id=="animation+blood" and live.take in ["wide","close"] and not live.has("projectile") and not c.thrown.is_empty():
		live.df_launched = _vw_piece(c,live) and c._owns_prop(live.projectile) and live.projectile.school=="animation" and live.projectile.wet>0.0
	if live.take=="cross" and live.launched and not live.has("clear"):
		var falling := id=="gravity+life"
		# Vine Curtain only hits on landing. A later crossing is a snare
		# without a second blow. Run into the still-visible warning.
		var go := 0.057 if falling else maxf(0.79,float(live.alarm))
		if c.age>=go and _df_wall(id,c,live,not falling):
			live.entry = true
			live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
			if live.clear:
				_step_in_until = clock+roundi(HZ*1.36)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var h: Dictionary = live.hits[0]
	var p: VoxelPart = h.limb
	if not h.queued or not is_instance_valid(p) or p.fighter!=foe or p.missing or p.severed:
		return
	var tag := ""
	var proof := {}
	var focus := p.global_position
	match id:
		"blood+gravity":
			for well: Dictionary in c.dimples:
				if well.own and n.get("splash_well")==well.at and well.end>c.age and DFEdge.tissue(h.result,p):
					tag = "blood_wells"
					proof = {"remaining":float(well.end)-c.age,"wet":h.event.wet}
					focus = well.at+UP*0.21
		"gravity+blood":
			var pool: Dictionary = c.pools.get(uid,{})
			if pool.get("f")==foe and c._valid_pool(pool) and n.get("pooled")==uid and n.has("landed") and h.event.velocity.y<0.0:
				tag = "pooling"
				proof = {"remaining":minf(float(pool.end),float(pool.leave))-c.age,"down":-h.event.velocity.y}
				focus = pool.at+UP*0.22
		"blood+alchemy","alchemy+blood":
			var socket: Dictionary = c.gem.mount
			if c.gem.live(c) and n.get("ruby")==socket.get("kind") and (id=="alchemy+blood" or DFEdge.tissue(h.result,p)):
				var wall_slot: bool = socket.kind=="wall" and live.take=="cross" and ((id=="blood+alchemy" and c.line.size()>=3) or (id=="alchemy+blood" and is_instance_valid(c.screen) and not c.screen.broken))
				if wall_slot or (socket.kind=="skin" and socket.get("p")==p and socket.f==foe and socket.cell.is_empty()):
					tag = "ruby" if id=="blood+alchemy" else "bloodstone"
					proof = {"mount":String(socket.kind),"remaining":float(socket.end)-c.age}
					focus = c.gem.point()
		"blood+animation":
			for walker: Node in c.walkers:
				if is_instance_valid(walker) and walker.pilot==c.source and walker.pair==c and walker.origin_id==live.df_bench and not walker.dead and walker.hp>0.0 and walker.dries>c.age and n.get("wet_body")==live.df_bench and c.used_stock.has(live.df_bench) and DFEdge.tissue(h.result,p):
					tag = "red_springs"
					proof = {"reserve":float(n.start_hp),"wet":h.event.wet,"remaining":float(walker.dries)-c.age}
					focus = walker.global_position
		"animation+blood":
			if _df_spill(c,live) and n.get("torn",0)>0:
				for spout: Dictionary in c.spouts:
					var cut: VoxelPart = spout.p
					if spout.f==foe and is_instance_valid(cut) and cut.fighter==foe and cut in live.dd_cuts and cut.bleed+cut.artery>0.0:
						tag = "risen_pool"
						proof = {"wound":String(cut.part_name),"blood":cut.bleed+cut.artery,"pool":float(c.prop.kg)}
						focus = cut.global_position
		"life+gravity":
			var pod: Dictionary = c.fruit.get(uid,{})
			if n.get("gourd")==uid and pod.get("p")==p and pod.f==foe and c._attached(pod) and pod.extra>0.0 and pod.extra<=pod.cap+0.0001 and absf(p.mass-float(pod.base)-float(pod.extra))<0.001:
				tag = "heavy_gourd"
				proof = {"base":float(pod.base),"load":float(pod.extra),"cap":float(pod.cap),"mass":p.mass}
				focus = c._stem(pod)
		"gravity+life":
			var fold: Dictionary = c.folds.get(uid,{})
			if fold.get("f")==foe and n.get("wrapped")==uid and n.has("screen") and n.has("landed") and is_instance_valid(fold.grip) and not fold.grip.done and c._present(fold.q,fold.stem) and h.event.velocity.y<0.0:
				tag = "vine_curtain"
				proof = {"down":-h.event.velocity.y,"remaining":float(fold.q.end)-c.age}
				focus = fold.stem.at+UP*0.98
		"life+alchemy":
			var wrap: Dictionary = c.wraps.get(p.get_instance_id(),{})
			if n.get("tanned")==p and wrap.get("p")==p and wrap.f==foe and DFHide.live(c,wrap) and wrap.cell.is_empty() and wrap.get("wand")==live.df_wand and is_instance_valid(live.df_wand) and n.get("soft_wand")==live.df_wand:
				var changed := 0
				for slot: int in wrap.saved:
					if wrap.saved[slot][0]!="leather" and live.df_wand.vox[slot][3]=="leather":
						changed += 1
				if changed>0:
					tag = "light_hide"
					proof = {"wand":changed,"remaining":float(wrap.end)-c.age}
					focus = live.df_wand.global_position
		"alchemy+life":
			var band: Dictionary = c.bands.get(uid,{})
			if band.get("p")==p and band.f==foe and not band.ally and band.cell.is_empty() and DFHide.live(c,band) and n.get("wrapped")==p and c.stride_factor(foe)<0.999:
				tag = "rawhide"
				proof = {"stride":float(c.stride_factor(foe)),"remaining":float(band.end)-c.age}
	if not tag.is_empty():
		live.effect_name = tag
		proof.part = String(p.part_name)
		live.proof = proof
		live.focus_ap = focus
		live.response = true


func _df_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	if not check(_dd_unarmored(),"unarmored after contact "+id+" "+String(live.take)):
		return -1
	var n: Dictionary = live.notes
	var count: int = live.hits.size()
	if count<1 or n.get("paid_off")!=foe or n.get("pressure")!=foe.get_instance_id():
		return -1
	var native: int = live.owner
	var body := id
	if id in DF_CARDS:
		if not live.has("df_native") or not is_instance_valid(n.get("arm_paid")) or n.arm_paid.fighter!=m.wizard(0).f:
			return -1
		native = live.df_native
		body = "arcane+blood" if id=="chaos+blood" else "blood+arcane"
	if id=="animation+blood" and live.take in ["wide","close"] and not live.get("df_launched",false):
		return -1
	var pulses := 0
	var rams := 0
	for i: int in count:
		var h: HitEvent = live.hits[i].event
		var p: VoxelPart = live.hits[i].limb
		if not is_instance_valid(p) or p.fighter!=foe or not live.hits[i].queued or not h.get_meta(&"school_trial",false):
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if id in DF_CARDS and (h.get_meta(&"rolled_actor",-1)!=native or (id=="chaos+blood" and h.get_meta(&"ord_bid_cast",-1)!=live.wanted)):
			return -1
		if id=="blood+animation" and i>0 and h.school=="animation" and h.kind=="blunt" and h.get_meta(&"origin_piece",-1)==live.df_bench and n.get("ram")==live.df_bench and n.get("soaked")==foe.get_instance_id() and h.wet>0.0:
			rams += 1
			continue
		var blood := body.begins_with("blood+")
		var school := "blood" if id=="animation+blood" else body.get_slice("+",0)
		if h.school!=school or h.kind!=("cut" if blood else "blunt"):
			return -1
		if blood:
			if h.wet<=0.0 or not h.get_meta(&"bone_safe",false) or (i==0 and h.get_meta(&"red_eye",-1)!=native):
				return -1
			if i>0:
				if live.take!="ray" or h.has_meta(&"red_eye"):
					return -1
				pulses += 1
		if body=="arcane+blood" and (n.get("hit")!=p or h.get_meta(&"force_order",-1)!=native):
			return -1
		if school=="life" and h.get_meta(&"living_scale",-1)!=native:
			return -1
		if school=="alchemy" and h.get_meta(&"transmute_owner",-1)!=native:
			return -1
		if id=="animation+blood" and not h.get_meta(&"gauge_body",false):
			return -1
	if live.take=="ray":
		live.hold.pulses = pulses
		if body.begins_with("blood+") and pulses<1:
			return -1
	return count if count==1+pulses+rams else -1


# DH/DI. Observe actual bodies, held controllers, and the native children selected by this room.
const DH_CARDS := {"life+chaos":"arcane","chaos+life":"water","gravity+chaos":"water","chaos+gravity":"earth"}
const DH_FALL := ["gravity+alchemy","gravity+animation","gravity+chaos","chaos+gravity"]
const DH_STOCK := ["life+animation","animation+life","gravity+animation","animation+gravity","alchemy+animation","animation+alchemy"]
const DHBloom := preload("res://scripts/duel/pairs/bloom_lots.gd")
const DHSky := preload("res://scripts/duel/pairs/drop_lots.gd")


func _dh_seed(id: String,form: String) -> int:
	var first := id.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[id].tuning)
	var floral := id.contains("life")
	var probe := Pairs.new()
	var serial: int = probe.serial+1
	probe.free()
	var dry := DHBloom.pool(Pairs.table(),form,first,false) if floral else DHSky.pool(Pairs.table(),form,first,false)
	var full := DHBloom.pool(Pairs.table(),form,first,true) if floral else DHSky.pool(Pairs.table(),form,first,true)
	for value in range(1,55001):
		var a := DHBloom.draw(dry,cfg,serial,value,first) if floral else DHSky.draw(dry,cfg,serial,value,first)
		if a.get("id")==DH_CARDS[id]:
			var b := DHBloom.draw(full,cfg,serial,value,first) if floral else DHSky.draw(full,cfg,serial,value,first)
			if b.get("id")==DH_CARDS[id]:
				return value
	return -1


func _dh_child(id: String,ch: Node,ev: CastEvent) -> bool:
	if id!="chaos+gravity":
		return _cp_child(id,ch,ev)
	if ev==null or not is_instance_valid(ch) or ch.ev==null or not is_instance_valid(ch.get_parent()):
		return false
	var root := ch.get_parent()
	if not ("spec" in root) or root.ev!=ev or root.spec!=ev.spec or root.spec.subject+"+"+root.spec.payload!=id or ch.cast_id!=root.cast_id or ch.source!=root.source or ch.trial_id!=root.trial_id or ch.home!=root.home:
		return false
	if ch==root.watch:
		return ch.host_roll==root and is_same(root.told,ch.told) and ch.ev.stroke==ev.stroke
	return ch in root.plays and ch.get_meta(&"rolled_receipt","")==id and ch.ev.spec==ch.spec and ch.ev.stroke==ev.stroke and ch.budget<=root.budget+0.001 and ch.ev.has_meta(&"ord_drop_anchor") and ch.ev.aim_dir.dot(-UP)>0.99 and ch.ev.tip.y-ch.ev.get_meta(&"ord_drop_anchor").y>2.2


func _dh_channel(id: String,c: Node) -> Node:
	if id!="chaos+gravity":
		return _dd_channel(id,c)
	return c.watch if is_instance_valid(c) and is_instance_valid(c.watch) and _dh_child(id,c.watch,c.ev) else null


func _dh_roll(id: String,c: Node,live: Dictionary) -> void:
	var ch := _dh_channel(id,c)
	if not is_instance_valid(ch) or c.ticket.is_empty() or c.ticket.tickets.size()!=1 or c.ticket.serial!=live.wanted or c.ticket.origin!=id or c.ticket.form!=c.spec.form:
		return
	var card: Dictionary = c.ticket.tickets[0]
	var seed_id: int = c.home.room.seed_of()
	var first := id.begins_with("chaos+")
	var floral := id.contains("life")
	var prize: String = DH_CARDS[id]
	var order := DHBloom.order(prize,first) if floral else DHSky.order(prize,first)
	var pool := DHBloom.pool(c.home.table(),c.spec.form,first,bool(c.ticket.stock),bool(c.ticket.slots),bool(c.ticket.ally),bool(c.ticket.arm)) if floral else DHSky.pool(c.home.table(),c.spec.form,first,bool(c.ticket.stock),bool(c.ticket.slots),bool(c.ticket.arm))
	var chosen := DHBloom.draw(pool,c.cfg,c.cast_id,seed_id,first) if floral else DHSky.draw(pool,c.cfg,c.cast_id,seed_id,first)
	if c.ticket!=c.spec.get_meta(DHBloom.TICKET if floral else DHSky.TICKET,{}) or c.ticket.payer!=c.source.get_instance_id() or c.ticket.price.total<=0.0 or c.ev.mana_before<=c.ev.mana_after or seed_id!=_dh_seed(id,c.spec.form) or card.id!=prize or card.order!=order or pool.size()!=c.ticket.count or card!=chosen:
		return
	if c.settled!=order or c.told.get("paid_orders")!=1 or c.told.get("rolled")!=order or ch.spec.form!=c.spec.form:
		return
	if id=="chaos+gravity":
		if not c.plays.is_empty() or not c.roll_ids.is_empty() or ch.host_roll!=c:
			return
	elif ch.spec.subject+"+"+ch.spec.payload!=order or c.roll_ids!=[order]:
		return
	live.dh_seed = seed_id
	live.dh_rolled = order
	live.dh_native = ch.get_instance_id()
	if live.take=="ray":
		live.launched = c.spec.form=="beam" and _ap_jet(c,live)
		ch.tree_exiting.connect(func() -> void:
			if live.hold.released and ch.held<0.0 and _film_stream(ch).is_empty():
				live.hold.stopped = true)
	else:
		_dh_launch(id,ch,live)


func _dh_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	check(_dd_unarmored(),"unarmored before draw "+id+" "+String(live.take))
	if id in DH_FALL:
		live.drop_frames = 0
	if live.take=="cross":
		var run := 2.61
		if id in DH_FALL:
			run = 1.62
			if id=="chaos+gravity":
				run = 1.35
		elif id in ["animation+life","animation+alchemy"]:
			run = 3.14
		elif id in ["life+animation","alchemy+animation"]:
			run = 2.16
		elif id=="animation+gravity":
			run = 4.62
		live.mid = feet+Vector3.LEFT*run
	if id in DH_STOCK:
		var slab := BoxShape3D.new()
		slab.size = Vector3(0.89,0.73,0.43)
		var seat := m.wizard(0).f.torso.global_position.slide(UP)+Vector3.RIGHT*0.64+Vector3.FORWARD*1.12
		if id in ["life+animation","alchemy+animation","gravity+animation"]:
			seat = (live.mid if live.take=="cross" else feet)+Vector3.RIGHT*0.26+Vector3.FORWARD*0.93
		if id in ["life+animation","alchemy+animation"] and live.take=="cross":
			# Let the challenger enter the armed row before the summoned furniture reaches them.
			seat = live.mid+Vector3.LEFT*3.04+Vector3.BACK*1.12
		var bench := Breakable.make(m.court,"env_bench","wood",seat,0.0,slab,UP*0.37,[],{},false)
		live.dh_bench = bench.get_instance_id()
		bench.visual = VoxelArt.make("env_bench")
		bench.add_child(bench.visual)
		bench.visual.scale = Vector3(0.89/1.60,0.73/0.60,0.43/0.425)
		bench.visual.position = UP*0.005-bench.visual.basis*Vector3(0.005,0.0,0.0075)
	if id=="chaos+gravity" and live.take!="cross":
		live.aim_arm = foe.head


func _dh_wall(id: String,c: Node,live: Dictionary,opened: bool) -> bool:
	if id in ["animation+life","animation+alchemy"]:
		return c.prop.get("id")==live.dh_bench and c.prop.get("kind")=="wood" and is_instance_valid(c.gate) and c.gate.is_inside_tree() and c.gate.collision_layer!=0 and not c.gate.broken and c.gate.get_meta(&"awake_wall",false) and c.cover_until>c.age
	if id=="chaos+life":
		return c.banks.size()>=3 and c.banks.all(func(at: Vector3) -> bool: return at.is_finite()) and c._armed==opened
	if id=="animation+gravity" and opened:
		return c.committed and c.stamp==live.dh_bench and is_instance_valid(c.walker) and not c.walker.dead
	if not opened:
		var count := 1 if id in ["animation+gravity","gravity+animation"] else 3
		return c.marks.size()>=count and c.marks.all(func(q: Dictionary) -> bool: return q.at.is_finite() and q.due>c.age and q.r>0.0)
	return c.fields.any(func(q: Dictionary) -> bool: return q.at.is_finite() and q.end>c.age and q.r>0.0)


func _dh_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = Tuning.f("combo.gravity_drop_delay_s") if id in DH_FALL else float(c.cfg.launch_s if id=="animation+gravity" else c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _dh_wall(id,c,live,false)
		return
	if c.spec.form!="bolt":
		return
	if id in DH_FALL or id=="animation+gravity":
		var wait := Tuning.f("combo.gravity_drop_delay_s") if id in DH_FALL else float(c.cfg.launch_s)
		live.launched = c.sky==(id in DH_FALL) and c.thrown.is_empty() and c.marks.size()==1 and c.marks[0].at.is_finite() and c.marks[0].due>c.age and is_equal_approx(c.marks[0].due-c.marks[0].born,wait)
	elif id in ["animation+life","animation+alchemy"]:
		live.launched = c.prop.get("id")==live.dh_bench and c.prop.get("kind")=="wood" and c.thrown.is_empty() and not c.wake.is_empty() and c.wake.from.is_equal_approx(c.ev.tip) and c.wake.go>c.age
	elif _vw_piece(c,live):
		live.launched = (live.projectile.school=="chaos" and live.projectile.get_meta(&"grave_body","")=="water") if id=="chaos+life" else live.projectile.school==c.spec.subject


func _dh_front(id: String,c: Node) -> Vector3:
	if id=="animation+gravity" and is_instance_valid(c.walker) and not c.walker.dead and c.walker.pilot==c.source and c.walker.prints>0 and c.walker.stride>0.1:
		return c.walker.global_position
	return Vector3.INF

func _dh_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	var child := _dh_channel(id,c) if id in DH_CARDS else c
	if id in DH_CARDS and (not live.has("dh_native") or (is_instance_valid(child) and child.get_instance_id()!=live.dh_native)):
		return
	if id in ["animation+life","animation+alchemy"] and live.take in ["wide","close"] and not live.has("projectile") and not c.thrown.is_empty():
		live.dh_launched = _vw_piece(c,live) and c._owns_prop(live.projectile) and live.projectile.school=="animation"
		if id=="animation+life" and live.dh_launched:
			live.dh_launched = live.projectile.get_meta(&"ord_live_wood",{}).get("id")==live.dh_bench
	if live.take=="cross" and live.launched and not live.has("clear") and is_instance_valid(child):
		var falling := id in DH_FALL
		var go := 0.057 if falling else maxf(0.79,float(live.alarm))
		if id=="animation+gravity":
			go = 0.49
		if child.age>=go and _dh_wall(id,child,live,not falling):
			live.entry = true
			live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
			if live.clear:
				_step_in_until = clock+roundi(HZ*1.53)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("pressure")!=uid or n.get("paid_off")!=foe:
		return
	var h: Dictionary = live.hits.front()
	if not is_instance_valid(h.limb) or not is_instance_valid(h.event):
		return
	var p: VoxelPart = h.limb
	if not h.queued or p.fighter!=foe or p.missing or p.severed:
		return
	var proof := {}
	var focus := p.global_position
	var tag := ""
	match id:
		"life+animation","alchemy+animation":
			var iron := id=="alchemy+animation"
			if n.get("march" if iron else "woven")!=live.dh_bench or (n.get("contact")!=p if iron else not n.has("scale_hit")):
				return
			for tool: Variant in c.walkers:
				if is_instance_valid(tool) and not tool.dead and tool.pair==c and tool.pilot==c.source and tool.origin_id==live.dh_bench and tool.hp>0.0:
					if iron and tool.material!="iron":
						continue
					if not iron and not c.used_stock.has(live.dh_bench):
						continue
					tag = "iron_march" if iron else "wicker"
					proof = {"kg":float(tool.kg),"hp":float(tool.hp),"material":str(tool.material)}
					focus = tool.global_position
		"animation+life":
			if n.get("gripped")==foe and c.prop.get("id")==live.dh_bench and c.prop.kind=="wood":
				for grip: Variant in c.bonds.live:
					if is_instance_valid(grip) and not grip.done and grip.f==foe and grip.span>0.0:
						tag = "green_wood"
						proof = {"grip":float(grip.span),"wood":float(c.prop.kg)}
		"animation+alchemy":
			var panel: Dictionary = c.panels.get(uid,{})
			if n.get("mail")==uid and c.prop.get("id")==live.dh_bench and c.prop.kind=="wood" and panel.get("p")==p and panel.f==foe and not panel.own and panel.cell.is_empty() and c._valid(panel) and not panel.live.is_empty() and panel.kg>0.0 and is_equal_approx(float(panel.kg),float(n.added)):
				tag = "iron_coat"
				proof = {"cloth":panel.live.size(),"load":float(panel.kg),"remaining":float(panel.end)-c.age}
				focus = p.to_global(panel.lp)
		"gravity+alchemy","alchemy+gravity":
			var bead: Dictionary = c.lead.worn.get(uid,{})
			if bead.get("p")==p and bead.f==foe and c.lead.live(c,bead) and bead.cell.is_empty() and n.get("lead_bead")==p and n.get("leaden")==uid and not bead.own and bead.mass>0.0:
				if id=="gravity+alchemy" and (not n.has("soft_lead") or h.event.velocity.y>=0.0):
					return
				tag = "plumb_drop" if id=="gravity+alchemy" else "plumb_well"
				focus = c.lead.centre(bead)
				proof = {"kg":float(bead.mass),"remaining":float(bead.end)-c.age,"surface":true}
		"gravity+animation","animation+gravity":
			var body: Variant = c.walker
			if id=="animation+gravity" and live.take in ["wide","close"] and live.has("dh_ram"):
				var ram: Dictionary = live.dh_ram
				if n.get("ram")==ram.origin and n.get("awake")==ram.origin and n.get("offered")==ram.origin and h.event.get_meta(&"origin_piece",0)==ram.origin and is_equal_approx(float(h.event.mass_kg),float(ram.kg)) and absf(float(live.xy_timing.impact)-float(ram.sent))<=2.0/HZ:
					tag = "heavy_walk"
					proof = {"kg":ram.kg,"base":ram.base,"prints":ram.prints}
					focus = h.event.point
			elif c.committed and c.stamp==live.dh_bench and n.get("awake")==c.stamp and n.get("offered")==c.stamp and is_instance_valid(body) and body.pilot==c.source and body.pair==c and not body.dead and body.origin_id==c.stamp and body.kg>0.0:
				if id=="gravity+animation" and n.has("landed") and h.event.velocity.y<0.0:
					tag = "prop_drop"
					proof = {"kg":float(body.kg),"down":-h.event.velocity.y}
				elif id=="animation+gravity" and n.get("ram")==c.stamp and body.prints>0 and body.kg>body.initial:
					tag = "heavy_walk"
					proof = {"kg":float(body.kg),"base":float(body.initial),"prints":int(body.prints)}
				focus = body.global_position
		"life+chaos":
			if is_instance_valid(child):
				var seal: Dictionary = child.seals.get(uid,{})
				if n.get("parasite")==uid and n.get("bloom")=="arcane" and seal.get("f")==foe and seal.p==p and not seal.ally and child._valid_seal(seal):
					tag = "late_bloom"
					proof = {"remaining":float(seal.end)-child.age}
		"chaos+life":
			if n.get("soaked")==foe and is_instance_valid(child) and h.event.wet>0.0 and is_instance_valid(Matter.current):
				var wet := float(Matter.current.read(p).wet)
				if wet>0.0:
					tag = "growing_lot"
					proof = {"wet":wet}
		"gravity+chaos":
			if n.get("true_colour")=="water" and n.get("wet")==p and is_instance_valid(child) and h.event.velocity.y<0.0 and c.shown:
				for field: Dictionary in child.fields:
					if field.has("rim") and field.rim>0.0 and not field.pools.is_empty() and child.age<field.end:
						tag = "last_colour"
						proof = {"rim":float(field.rim),"warning":float(n.warning_left),"down":-h.event.velocity.y}
						focus = field.at+UP*0.22
		"chaos+gravity":
			if n.get("true_colour")=="earth" and c.shown and h.event.velocity.y<0.0:
				for tool: Variant in c.plays:
					if is_instance_valid(tool) and tool.get_instance_id()==h.event.get_meta(&"rolled_actor",0) and _dh_child(id,tool,c.ev) and tool.spec.form=="bolt" and tool.spec.subject+"+"+tool.spec.payload==c.settled and tool.told.has("heap") and tool.told.get("paid_off")==foe:
						tag = "falling_lot"
						proof = {"release":float(tool.ev.tip.y-tool.ev.get_meta(&"ord_drop_anchor").y),"down":-h.event.velocity.y,"warning":float(n.warning_left)}
						live.dh_paid_child = tool.get_instance_id()
	if tag.is_empty() or not focus.is_finite():
		return
	if id in DH_CARDS:
		proof.card = live.dh_rolled
		proof.draw_seed = live.dh_seed
	live.effect_name = tag
	proof.part = String(p.part_name)
	live.proof = proof
	live.focus_ap = focus
	live.response = true


func _dh_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	if not check(_dd_unarmored(),"unarmored after contact "+id+" "+String(live.take)):
		return -1
	var n: Dictionary = live.notes
	var count: int = live.hits.size()
	if count<1 or n.get("paid_off")!=foe or n.get("pressure")!=foe.get_instance_id():
		return -1
	if id in ["animation+life","animation+alchemy"] and live.take in ["wide","close"] and not live.get("dh_launched",false):
		return -1
	var owned := 0
	var companion := 0
	for i: int in count:
		var hit: Dictionary = live.hits[i]
		if not is_instance_valid(hit.limb) or not is_instance_valid(hit.event):
			return -1
		var h: HitEvent = hit.event
		var p: VoxelPart = hit.limb
		if not is_instance_valid(p) or p.fighter!=foe or not hit.queued or not h.get_meta(&"school_trial",false) or hit.result.is_empty() or hit.result.get("blocked",false) or hit.result.get("armor",false):
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if h.kind!="blunt" or h.get_meta(&"pair","")!=id or h.caster_id!=m.wizard(0).f.slot:
			return -1
		if id in ["life+animation","alchemy+animation","gravity+animation"] and h.school=="animation":
			var strike_note := "root_attack" if id=="life+animation" else ("hammer" if id=="alchemy+animation" else "ram")
			if n.get(strike_note)!=live.dh_bench or h.get_meta(&"origin_piece",0)!=live.dh_bench:
				return -1
			if id in ["life+animation","alchemy+animation"]:
				if not live.has("dh_swings") or companion>=live.dh_swings.size() or i!=companion+1:
					return -1
				var swing: Dictionary = live.dh_swings[companion]
				if swing.pulse!=companion+1 or swing.sent<=0.0 or swing.body<=0 or swing.body!=live.dh_swings[0].body:
					return -1
				if companion>0 and ((id!="life+animation" and live.take not in ["ray","cross"]) or swing.sent-live.dh_swings[companion-1].sent+0.00001<float(Tuning.value("combo.animation").charge_interval)):
					return -1
				contacts[i].swing = swing
			companion += 1
			continue
		var expected := id.get_slice("+",0)
		var native: int = live.owner
		if id in DH_CARDS:
			native = live.get("dh_paid_child",0) if id=="chaos+gravity" else live.get("dh_native",0)
			if not live.has("dh_rolled") or h.get_meta(&"rolled_actor",0)!=native or n.get("paid_orders")!=1 or n.get("rolled")!=live.dh_rolled:
				return -1
			expected = live.dh_rolled.get_slice("+",0)
		if id in ["animation+life","animation+alchemy"]:
			expected = id.get_slice("+",1)
			if not h.get_meta(&"gauge_body",false) or (id=="animation+life" and h.get_meta(&"ord_wicker_entry",0)!=native):
				return -1
		elif expected=="life" and h.get_meta(&"living_scale",0)!=native:
			return -1
		elif expected=="alchemy" and h.get_meta(&"transmute_owner",0)!=native:
			return -1
		if id in ["animation+gravity","gravity+animation"] and h.get_meta(&"origin_piece",0)!=live.dh_bench:
			return -1
		if h.school!=expected:
			return -1
		owned += 1
	if id in ["life+animation","alchemy+animation"]:
		return count if owned==1 and companion==live.get("dh_swings",[]).size() else -1
	return count if owned==1 and companion<=1 else -1


const DJBrass := preload("res://scripts/duel/pairs/brass_lots.gd")
const DJDraw := preload("res://scripts/duel/pairs/prop_draw_lots.gd")
const DJWheel := preload("res://scripts/duel/pairs/wheel_lots.gd")
const DJ_CARDS := ["chaos+alchemy","animation+chaos","chaos+animation","chaos+levitation"]
const DJ_DEAL := {"alchemy+chaos":"water","chaos+alchemy":"water","animation+chaos":"arcane","chaos+animation":"fire","levitation+chaos":"space","chaos+levitation":"telekinesis"}
const DJ_STOCK := ["animation+chaos","chaos+animation","levitation+animation","animation+levitation"]
const DJ_GATES := ["levitation+gravity","levitation+alchemy","levitation+animation","levitation+chaos"]


func _dj_deck(id: String,form: String,stock: int,seats: bool,arm: bool) -> Array:
	var first := id.begins_with("chaos+")
	if id.contains("animation"):
		return DJDraw.pool(Pairs.table(),form,first,stock,seats,false,arm)
	if id.contains("alchemy"):
		return DJBrass.pool(Pairs.table(),form,first,stock!=0,seats,false,arm)
	return DJWheel.pool(Pairs.table(),form,first)


func _dj_card(id: String,pool: Array,cfg: Dictionary,serial: int,room_seed: int) -> Dictionary:
	var first := id.begins_with("chaos+")
	if id.contains("animation"):
		return DJDraw.draw(pool,cfg,serial,room_seed,first)
	if id.contains("alchemy"):
		return DJBrass.draw(pool,cfg,serial,room_seed,first)
	if first:
		return DJWheel.draw(pool,cfg,serial,room_seed,true)
	var die := VfxSeed.rng(serial,"wheel.1",room_seed)
	return {"id":DJWheel.Die.pick(pool,die)}


func _dj_seed(id: String,form: String) -> int:
	var home: Node = pairs_of(m)
	var f: Fighter = m.wizard(0).f
	var cfg: Dictionary = Tuning.value(Pairs.table()[id].tuning)
	var stock := 0
	var arm := true
	var seats := true
	if id.contains("animation"):
		stock = DJDraw.availability(home,f)
		arm = DJDraw.can_pay(f)
		seats = DJDraw.RoomSeats.summon_space(home,f)
	elif id.contains("alchemy"):
		stock = int(not DJBrass.Stock.nearest(home.court,f.torso.global_position,false).is_empty()) if id.begins_with("chaos+") else int(not preload("res://scripts/duel/pairs/iron_stock.gd").wood(home.court,f.torso.global_position).is_empty())
		arm = DJBrass.can_pay(f)
		seats = DJBrass.RoomSeats.summon_space(home,f)
	var deck := _dj_deck(id,form,stock,seats,arm)
	if not DJ_DEAL[id] in deck:
		return -1
	for room_seed: int in range(1,55001):
		if _dj_card(id,deck,cfg,home.serial+1,room_seed).get("id")==DJ_DEAL[id]:
			if id=="alchemy+chaos":
				# Choose an ordinary visible fuse within the duration of the shot.
				var spans := Tuning.arr("combo.volatile.fuse_s")
				var timer := VfxSeed.rng(home.serial+1,"volatile.timer",room_seed)
				var span := timer.randf_range(float(spans[0]),float(spans[1]))
				if form=="wall":
					span = lerpf(float(spans[0]),float(spans[1]),timer.randf()*0.59)
				if span<0.78 or span>1.05:
					continue
			return room_seed
	return -1


func _dj_stage(id: String,_foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	check(_dd_unarmored(),"unarmored before draw "+id+" "+String(live.take))
	if id=="gravity+levitation":
		live.drop_frames = 0
	if live.take=="cross":
		var distance := 2.61
		if id=="gravity+levitation":
			distance = 1.62
		elif id in ["animation+chaos","animation+levitation"]:
			distance = 3.14
		elif id=="chaos+animation":
			distance = 2.23
		elif id=="alchemy+chaos":
			distance = 2.14
		live.mid = feet+Vector3.LEFT*distance
	if id in DJ_STOCK:
		var slab := BoxShape3D.new()
		slab.size = Vector3(0.89,0.73,0.43)
		var seat: Vector3 = m.wizard(0).f.torso.global_position.slide(UP)+Vector3.RIGHT*0.64+Vector3.FORWARD*1.12
		if id=="chaos+animation" and live.take=="cross":
			seat = live.mid+Vector3.LEFT*2.93+Vector3.BACK*1.06
		var bench := Breakable.make(m.court,"env_bench","wood",seat,0.0,slab,UP*0.37,[],{},false)
		live.dj_bench = bench.get_instance_id()
		bench.visual = VoxelArt.make("env_bench")
		bench.add_child(bench.visual)
		bench.visual.scale = Vector3(0.89/1.60,0.73/0.60,0.43/0.425)
		bench.visual.position = UP*0.005-bench.visual.basis*Vector3(0.005,0.0,0.0075)
	if id in DJ_DEAL:
		var form := "beam" if live.take=="ray" else ("wall" if live.take=="cross" else "bolt")
		live.dj_seed = _dj_seed(id,form)
		check(live.dj_seed>0,"native paid draw "+id)
		m.opts["seed"] = live.dj_seed


func _dj_roll(id: String,c: Node,live: Dictionary) -> void:
	var body := c
	if c.cast_id!=live.wanted or c.ev!=live.receipt or c.source!=m.wizard(0).f or c.ev.mana_after>=c.ev.mana_before:
		return
	if id in DJ_DEAL:
		var key: StringName = DJDraw.TICKET if id.contains("animation") else (DJBrass.TICKET if id.contains("alchemy") else DJWheel.TICKET)
		var ticket: Dictionary = c.spec.get_meta(key,{})
		if ticket.is_empty() and c.ev.stroke!=null:
			ticket = c.ev.stroke.get_meta(key,{})
		if ticket.is_empty() or ticket.serial!=c.cast_id or ticket.origin!=id or ticket.form!=c.spec.form or ticket.payer!=c.source.get_instance_id() or ticket.price.total<=0.0 or c.home.room.seed_of()!=live.dj_seed:
			return
		var deck := _dj_deck(id,c.spec.form,int(ticket.stock),bool(ticket.get("slots",true)),bool(ticket.get("arm",true)))
		if deck.size()!=int(ticket.count) or deck.is_empty():
			return
		var card := _dj_card(id,deck,c.cfg,c.cast_id,live.dj_seed)
		if card.id!=DJ_DEAL[id]:
			return
		if id=="levitation+chaos":
			if not ticket.tickets.is_empty() or deck!=c.options:
				return
		elif ticket.tickets!=[card] or c.ticket!=ticket or c.told.get("paid_orders")!=1:
			return
		else:
			live.dj_order = card.order
		if id in DJ_CARDS:
			body = _dd_channel(id,c)
			if not is_instance_valid(body) or not _cp_child(id,body,c.ev) or c.settled!=card.order or c.roll_ids!=[card.order] or body.spec.subject+"+"+body.spec.payload!=card.order or body.spec.form!=c.spec.form:
				return
			live.dj_native = body.get_instance_id()
	if live.take=="ray":
		live.launched = c.spec.form=="beam" and _ap_jet(c,live)
		body.tree_exiting.connect(func() -> void:
			if live.hold.released and body.held<0.0 and _film_stream(body).is_empty():
				live.hold.stopped = true)
	else:
		_dj_launch(id,body,live)


func _dj_wall(id: String,c: Node,live: Dictionary,opened: bool) -> bool:
	if id in ["animation+chaos","animation+levitation"]:
		return c.prop.get("id")==live.dj_bench and c.prop.get("kind")=="wood" and is_instance_valid(c.gate) and c.gate.is_inside_tree() and c.gate.collision_layer!=0 and not c.gate.broken and c.gate.get_meta(&"awake_wall",false) and c.cover_until>c.age
	if id in ["chaos+animation","chaos+levitation"]:
		return c.posts.size()>=3 and c.posts.all(func(at: Vector3) -> bool: return at.is_finite())
	if not opened:
		return c.marks.size()>=3 and c.marks.all(func(q: Dictionary) -> bool: return q.at.is_finite() and q.due>c.age and q.r>0.0)
	if id in DJ_GATES:
		return c.gates.any(func(q: Dictionary) -> bool: return q.mode=="park" and q.at.is_finite() and q.end>c.age and q.r>0.0)
	if id=="alchemy+chaos":
		return c.charges.any(func(q: Dictionary) -> bool: return not q.attached and q.at.is_finite() and q.fuse>0.0)
	return c.fields.any(func(q: Dictionary) -> bool: return q.at.is_finite() and q.end>c.age and q.r>0.0)


func _dj_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = Tuning.f("combo.gravity_drop_delay_s") if id=="gravity+levitation" else float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _dj_wall(id,c,live,false)
		return
	if c.spec.form!="bolt":
		return
	if id=="gravity+levitation":
		live.launched = c.sky and c.thrown.is_empty() and c.marks.size()==1 and c.marks[0].at.is_finite() and c.marks[0].due>c.age and is_equal_approx(c.marks[0].due-c.marks[0].born,Tuning.f("combo.gravity_drop_delay_s"))
	elif id in DJ_GATES:
		live.launched = c.thrown.is_empty() and c.gates.size()==1 and c.gates[0].mode=="sail" and c.gates[0].at.is_finite() and c.gates[0].goal.is_equal_approx(c.ev.tip+c.ev.aim_dir*float(c.cfg.range_m))
		if live.launched:
			var launch_gate: Dictionary = c.gates[0]
			var elapsed: float = c.age-float(launch_gate.born)
			var moved: float = elapsed*float(c.cfg.orb_mps)
			live.launched = elapsed>=0.0 and elapsed<=8.0/HZ and launch_gate.n.is_equal_approx(c.ev.aim_dir.normalized()) and launch_gate.at.distance_to(c.ev.tip.move_toward(launch_gate.goal,moved))<0.002
			print("DJ_GATE ",id," origin=",c.ev.tip," travel=",launch_gate.at," calculated=",c.ev.tip.move_toward(launch_gate.goal,moved)," t=",elapsed)
	elif id in ["animation+chaos","animation+levitation"]:
		live.launched = c.prop.get("id")==live.dj_bench and c.prop.get("kind")=="wood" and c.thrown.is_empty() and not c.wake.is_empty() and c.wake.from.is_equal_approx(c.ev.tip) and c.wake.go>c.age
	elif id in ["chaos+alchemy","chaos+animation","chaos+levitation"]:
		# GraveDeck keeps the moving shell unidentified until impact.
		# Its real school and owning child stay on the same physical piece.
		live.launched = _vw_piece(c,live) and live.projectile.cast==live.wanted and c.get_instance_id()==live.dj_native and live.projectile.school=="chaos" and live.projectile.get_meta(&"grave_body","")==c.spec.subject
		if id=="chaos+levitation":
			live.launched = live.launched and live.projectile.get_meta(&"mark_motion","")=="levitation"
	elif _vw_piece(c,live):
		live.launched = live.projectile.school==c.spec.subject
	print("DJ_BOLT ",id," age=",c.age," accepted=",live.launched," shots=",c.thrown.size()," actor=",c.get_instance_id()," form=",c.spec.form)


func _dj_front(id: String,c: Node) -> Vector3:
	if id in DJ_GATES and not c.gates.is_empty() and c.gates[0].mode=="sail":
		return c.gates[0].at
	return Vector3.INF

func _dj_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	var body := _dd_channel(id,c) if id in DJ_CARDS else c
	if not is_instance_valid(body) or (id in DJ_CARDS and body.get_instance_id()!=live.get("dj_native",0)):
		return
	if id in ["animation+chaos","animation+levitation"] and live.take in ["wide","close"] and not live.has("projectile") and not body.thrown.is_empty():
		live.dj_launched = _vw_piece(body,live) and body._owns_prop(live.projectile) and live.projectile.school=="animation"
	if live.take=="cross" and live.launched and not live.has("clear"):
		var falling := id=="gravity+levitation"
		var go := 0.057 if falling else maxf(0.79,float(live.alarm))
		if body.age>=go and _dj_wall(id,body,live,not falling):
			live.entry = true
			live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
			if live.clear:
				_step_in_until = clock+roundi(HZ*1.53)
	if id=="chaos+animation" and is_instance_valid(c.hand) and c.hand.parent_order==c and c.hand.source==c.source and c.hand.cast_id==c.cast_id:
		if not live.has("dj_clocks"):
			live.dj_clocks = {}
		for token: int in c.hand.clocks:
			var tick: Dictionary = c.hand.clocks[token]
			if is_instance_valid(tick.b) and tick.b.get_instance_id()==token and c.hand._ours(tick.b) and "origin_id" in tick.b and tick.b.origin_id==live.dj_bench:
				if not live.dj_clocks.has(token):
					live.dj_clocks[token] = []
				if tick.school not in live.dj_clocks[token]:
					live.dj_clocks[token].append(tick.school)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("paid_off")!=foe or (id!="chaos+levitation" and n.get("pressure")!=uid):
		return
	var h: Dictionary = live.hits.front()
	if not h.queued or not is_instance_valid(h.limb) or not is_instance_valid(h.event):
		return
	var p: VoxelPart = h.limb
	if p.fighter!=foe or p.missing or p.severed:
		return
	var proof := {}
	var focus := p.global_position
	var tag := ""
	match id:
		"alchemy+chaos":
			if c.detonated.has(uid) and n.get("released_contact")==live.dj_order and n.get("rolled")==live.dj_order and n.has("blast") and n.blast.is_finite() and float(n.get("timer",0))>0.0:
				for tool: Variant in c.plays:
					if is_instance_valid(tool) and tool.source==c.source and tool.cast_id==c.cast_id and tool.trial_id==c.trial_id and tool.get_meta(&"rolled_arrival",false) and tool.get_meta(&"rolled_receipt","")==id and tool.spec.subject+"+"+tool.spec.payload==live.dj_order and tool.struck.has(uid):
						live.dj_arrival = tool.get_instance_id()
						tag = "volatile"
						proof = {"fuse":n.timer,"charges":c.armed_n,"release":n.released_contact}
		"chaos+alchemy":
			var quilt: Dictionary = c.quilts.get(uid,{})
			if n.get("stitched")==uid and quilt.get("p")==p and quilt.f==foe and quilt.cell.is_empty() and c._valid(quilt) and quilt.live.size()>0 and quilt.blocks.size()==int(n.get("squares",0)):
				tag = "patchwork"
				proof = {"squares":quilt.blocks.size(),"cloth":quilt.live.size()}
		"animation+chaos":
			if n.get("carried")==uid and n.get("nose")==live.dj_bench and body.prop.get("id")==live.dj_bench and body.nose.get("f")==foe and body.nose.path>0.01 and n.axis.is_finite():
				tag = "lucky_prop"
				proof = {"stock":live.dj_bench,"travel":body.nose.path,"axis":n.axis.length()}
		"chaos+animation":
			if body.fiery and n.get("direct")==p and (n.get("lit")==p or h.event.heat>0.0):
				tag = "spinning_prop"
				proof = {"hot":true,"direct":true,"heat":h.event.heat}
			elif body.fiery and n.get("ram")==live.dj_bench and h.event.get_meta(&"origin_piece",0)==live.dj_bench:
				tag = "spinning_prop"
				proof = {"hot":true,"direct":false,"stock":live.dj_bench,"weight":n.weight}
		"levitation+gravity":
			var ride: Dictionary = c.riders.get(uid,{})
			if n.get("orbit")==uid and ride.get("f")==foe and ride.until>c.age and ride.gate.at.is_finite() and ride.given>0.0:
				tag = "carousel"
				proof = {"taken":ride.given,"hang":ride.until-ride.start}
		"gravity+levitation":
			var roll: Dictionary = c.rolls.get(uid,{})
			if n.get("flip")==uid and n.get("pressed")==uid and roll.get("f")==foe and roll.spin>0.0 and h.event.velocity.y<0.0:
				tag = "flip_drop"
				proof = {"spin":roll.spin,"down":-h.event.velocity.y}
		"levitation+alchemy":
			if n.has("body_bank") and n.body_bank.is_finite() and n.body_bank.length()>=0.08 and n.body_bank.length()<=Tuning.f("combo.max_push")+0.001 and live.get("dj_ring",false):
				tag = "steel_disc"
				proof = {"recoil":n.body_bank.length()}
		"alchemy+levitation":
			var jump: Dictionary = c.flights.get(uid,{})
			var edge: bool = live.take=="cross"
			var speed := float(n.get("wall_bank" if edge else "pad_up",0.0))
			if speed>=0.04 and n.has("pad") and n.pad.is_finite() and (edge or (jump.get("f")==foe and not jump.willing and jump.end>c.age)):
				tag = "springboard"
				proof = {"speed":speed,"edge":edge}
		"levitation+animation":
			if n.get("watching")==uid and c.claimed.get(uid)==live.dj_bench:
				for item: Variant in c.chairs:
					if is_instance_valid(item) and not item.dead and item.origin_id==live.dj_bench and item.foe==foe and item.weight>0.0:
						tag = "ceiling_drop"
						proof = {"stock":live.dj_bench,"weight":item.weight,"height":item.global_position.y}
		"animation+levitation":
			if n.get("together")==live.dj_bench and c.prop.get("id")==live.dj_bench and c.ride.get("f")==foe and is_instance_valid(c.bench) and c.bench.origin_id==live.dj_bench and c.bench.reserved>0.0 and c.ride.given>0.0 and n.column.is_finite():
				tag = "twin_fall"
				proof = {"stock":live.dj_bench,"lift":c.ride.given,"reserve":c.bench.reserved}
		"levitation+chaos":
			if not c.locked in c.options or n.get("rolled")!="levitation+"+c.locked or not n.has("settled_gate"):
				return
			if c.locked=="space" and n.get("carried")==uid and n.get("kept_motion",false) and n.exit.is_finite():
				tag = "orb_wheel"
				proof = {"moved":true,"gate":n.settled_gate}
			elif c.locked=="arcane" and n.get("boosted")==uid and n.borrowed.length()>0.0 and n.impulse.length()>0.04 and n.impulse.dot(n.borrowed)>0.0:
				tag = "orb_wheel"
				proof = {"added":n.impulse.length(),"gate":n.settled_gate}
			live.dj_order = n.rolled
		"chaos+levitation":
			if n.get("seized")==p.part_name and h.event.get_meta(&"mark_motion","")=="levitation" and body.grips.any(func(g: Dictionary) -> bool: return g.f==foe):
				tag = "light_lot"
				proof = {"gripped":true}
	if tag.is_empty() or not focus.is_finite():
		return
	if id in DJ_DEAL:
		proof.card = live.dj_order
		proof.draw_seed = live.dj_seed
	live.effect_name = tag
	proof.part = String(p.part_name)
	live.proof = proof
	live.focus_ap = focus
	live.response = true


func _dj_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	if not check(_dd_unarmored(),"unarmored after contact "+id+" "+String(live.take)):
		return -1
	var n: Dictionary = live.notes
	var count: int = live.hits.size()
	if count<1 or contacts.size()!=count or n.get("paid_off")!=foe or (id!="chaos+levitation" and n.get("pressure")!=foe.get_instance_id()):
		return -1
	if id in ["animation+chaos","animation+levitation"] and live.take in ["wide","close"] and not live.get("dj_launched",false):
		return -1
	if id in DJ_CARDS and (n.get("rolled")!=live.get("dj_order","") or n.get("paid_orders")!=1 or not live.has("dj_native")):
		return -1
	var owned := 0
	var extra := 0
	var blast := 0
	var turned := {}
	for i: int in count:
		var hit: Dictionary = live.hits[i]
		if not is_instance_valid(hit.limb) or not is_instance_valid(hit.event):
			return -1
		var h: HitEvent = hit.event
		var p: VoxelPart = hit.limb
		if p.fighter!=foe or not hit.queued or hit.result.is_empty() or hit.result.get("blocked",false) or hit.result.get("armor",false):
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if h.kind!="blunt" or h.get_meta(&"pair","")!=id or h.caster_id!=m.wizard(0).f.slot or not h.point.is_finite() or h.momentum()<=0.0:
			return -1
		if id=="chaos+animation" and h.has_meta(&"spinning_source"):
			var token: int = h.get_meta(&"spinning_source")
			if token==0 or not live.get("dj_turns",{}).has(h):
				return -1
			var phase: Vector2i = live.dj_turns[h]
			if turned.has(phase):
				return -1
			turned[phase] = true
			extra += 1
			continue
		if id=="chaos+animation" and h.school=="animation":
			if n.get("ram")!=live.dj_bench or h.get_meta(&"origin_piece",0)!=live.dj_bench or not h.get_meta(&"school_trial",false):
				return -1
			owned += 1
			continue
		if id in DJ_CARDS and h.get_meta(&"rolled_actor",0)!=live.dj_native:
			return -1
		if id=="alchemy+chaos" and h.school=="chaos":
			if live.has("dj_combined"):
				var joined: Dictionary = live.dj_combined
				if joined.blast!=h or joined.part!=p or joined.owner!=live.get("dj_arrival",-1) or absf(float(joined.impulse)-float(contacts[i].momentum))>0.002 or h.wet<=0.0 or not h.get_meta(&"school_trial",false):
					return -1
				live.proof.combined = true
				live.proof.native_water = h.wet
				print("DJ_MERGED ",id," ",live.take," limb=",p.part_name," vector=",joined.vector," wet=",h.wet)
				extra += 1
			blast += 1
			continue
		if id=="chaos+animation" and h.school=="fire":
			if h.heat<=0.0 or not h.get_meta(&"bone_safe",false):
				return -1
			owned += 1
			continue
		if not h.get_meta(&"school_trial",false):
			return -1
		if id=="alchemy+chaos" and h.school=="water":
			if h.get_meta(&"rolled_actor",0)!=live.get("dj_arrival",-1):
				return -1
			extra += 1
			continue
		if id in ["animation+levitation","levitation+animation"] and h.school=="animation":
			if h.velocity.y>=0.0 or (id=="levitation+animation" and n.get("crash")!=live.dj_bench) or (id=="animation+levitation" and n.get("landed_on")!=foe.get_instance_id()):
				return -1
			extra += 1
			continue
		if id=="animation+chaos" and h.has_meta(&"force_ram_wall"):
			if h.get_meta(&"force_ram_wall")!=live.dj_bench or h.school!="arcane" or not n.has("stone"):
				return -1
			extra += 1
			continue
		var expected := id.get_slice("+",0)
		if id in DJ_CARDS:
			expected = live.dj_order.get_slice("+",0)
		if id in ["animation+chaos","animation+levitation"]:
			expected = "arcane" if id=="animation+chaos" else "levitation"
			if not h.get_meta(&"gauge_body",false) or (id=="animation+chaos" and h.get_meta(&"ord_ram_entry",0)!=live.dj_native):
				return -1
		if id=="chaos+levitation" and h.get_meta(&"mark_motion","")!="levitation":
			return -1
		if h.school!=expected:
			return -1
		owned += 1
	if id=="alchemy+chaos":
		return count if blast==1 and extra==1 and n.get("paid_orders")==1 and (owned>0 or live.take=="cross") else -1
	if id=="chaos+animation":
		return count if owned>=1 and extra==turned.size() else -1
	return count if owned==1 and extra<=1 else -1


const DLCards := preload("res://scripts/duel/pairs/volta_lots.gd")
const DL_SKY := ["gravity+lightning","gravity+metal"]
const DL_ARCS := ["lightning+gravity","lightning+alchemy","lightning+animation","lightning+chaos"]
const DL_DRAWS := ["lightning+chaos","chaos+lightning"]


func _dl_seed(id: String,form: String) -> int:
	var home: Node = pairs_of(m)
	var payer: Fighter = m.wizard(0).f
	var first := id=="chaos+lightning"
	var origin := payer.torso.global_position
	var stocked := not DLCards.Stock.nearest(home.court,origin,false).is_empty() if first else not DLCards.Supply.row(home.court,origin,Vector3.RIGHT,false).is_empty()
	var deck := DLCards.pool(Pairs.table(),form,first,stocked,DLCards.RoomSeats.summon_space(home,payer),false,DLCards.can_pay(payer))
	if "alchemy" not in deck:
		return -1
	var cfg: Dictionary = Tuning.value(Pairs.table()[id].tuning)
	var live := first and DLCards.loaded(home,m.wizard(1).f)
	var price := DLCards.Price.tariff("alchemy+lightning")
	var later := []
	for school: String in deck:
		if school!="blood" and float(DLCards.Price.tariff(school+"+lightning").total)<=float(price.total)+0.001:
			later.append(school)
	for room_seed: int in range(1,55001):
		if DLCards.draw(deck,cfg,home.serial+1,room_seed,first,0,live).id!="alchemy":
			continue
		if first and form=="beam":
			var readable := true
			for beat in range(1,int(cfg.beat_n)):
				for wet: bool in [true,false]:
					if DLCards.draw(later,cfg,home.serial+1,room_seed,true,beat,wet).id not in ["alchemy","metal","gravity","illusion"]:
						readable = false
			if not readable:
				continue
		return room_seed
	return -1


func _dl_stock(point: Vector3,extent: Vector3) -> int:
	var slab := BoxShape3D.new()
	slab.size = extent
	var fitting := Breakable.make(m.court,"ac_low_wall","iron",point,0.0,slab,Vector3.ZERO,[],{},false,0.81)
	fitting.has_chunk_model = false
	var blocks := []
	for i in 4:
		var bottom := point-UP*extent.y*0.5
		var at := bottom+UP*extent.y*(float(i)+0.5)*0.25
		blocks.append(VoxelShape.cube(at-point,minf(extent.x,extent.y*0.25),Color("8d9dbb") if i%2 else Color("697396"),0.14))
	var post := VoxelShape.new()
	post.set_cubes(blocks)
	fitting.visual = post
	fitting.add_child(fitting.visual)
	return fitting.get_instance_id()


func _dl_stage(id: String,_foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	check(_dd_unarmored(),"unarmored before draw "+id+" "+String(live.take))
	if id in DL_SKY:
		live.drop_frames = 0
	if live.take=="cross":
		live.mid = feet+Vector3.LEFT*(1.62 if id in DL_SKY else (3.14 if id=="animation+lightning" else 2.61))
		if id=="metal+gravity":
			# Start outside the contact row but near enough for a well
			# to pull before a sprint outruns its velocity cap.
			live.mid = feet+Vector3.LEFT*1.98
	if id=="lightning+animation":
		var from: Vector3 = m.wizard(0).f.torso.global_position
		live.dl_stock = _dl_stock(from.slide(UP)+Vector3(1.34,0.49,0.19),Vector3(0.22,0.98,0.22))
	if id=="metal+alchemy":
		var target: Vector3 = live.mid+Vector3.RIGHT*0.86 if live.take=="cross" else feet
		live.dl_stock = _dl_stock(target+Vector3(-0.22,0.63,0.77),Vector3(0.31,1.26,0.31))
	if id=="animation+lightning":
		var slab := BoxShape3D.new()
		slab.size = Vector3(0.89,0.73,0.43)
		var seat: Vector3 = m.wizard(0).f.torso.global_position.slide(UP)+Vector3.RIGHT*0.64+Vector3.FORWARD*1.12
		var bench := Breakable.make(m.court,"env_bench","wood",seat,0.0,slab,UP*0.37,[],{},false)
		live.dl_stock = bench.get_instance_id()
		bench.visual = VoxelArt.make("env_bench")
		bench.add_child(bench.visual)
		bench.visual.scale = Vector3(0.89/1.60,0.73/0.60,0.43/0.425)
		bench.visual.position = UP*0.005-bench.visual.basis*Vector3(0.005,0.0,0.0075)
	if id in DL_DRAWS:
		var form := "beam" if live.take=="ray" else ("wall" if live.take=="cross" else "bolt")
		live.dl_seed = _dl_seed(id,form)
		check(live.dl_seed>0,"native paid draw "+id)
		m.opts["seed"] = live.dl_seed


func _dl_child(c: Node,receipt: CastEvent) -> bool:
	if not is_instance_valid(c) or receipt==null or c.get_meta(&"rolled_receipt","")!="chaos+lightning":
		return false
	var parent := c.get_parent()
	if not is_instance_valid(parent) or not ("spec" in parent) or parent.ev!=receipt or parent.spec!=receipt.spec or parent.spec.subject+"+"+parent.spec.payload!="chaos+lightning":
		return false
	var i: int = c.get_meta(&"grave_index",-1)
	return i>=0 and i<parent.plays.size() and parent.plays[i]==c and c.ev.spec==c.spec and c.source==parent.source and c.cast_id==parent.cast_id and c.trial_id==parent.trial_id and c.home==parent.home and parent.roll_ids[i]==c.spec.subject+"+"+c.spec.payload and c.spec.form==parent.spec.form


func _dl_stream(c: Node) -> Dictionary:
	if not is_instance_valid(c) or c.retired or not c.open_channel:
		return {}
	for body: Node in c._live_plays():
		if _dl_child(body,c.ev) and "held" in body and body.held>=0.0:
			var stream := _film_stream(body)
			if not stream.is_empty():
				return stream
	return {}


func _dl_held(c: Node,live: Dictionary) -> bool:
	return is_instance_valid(c) and c.get_instance_id()==live.owner and c.cast_id==live.wanted and c.ev==live.receipt and c.source==m.wizard(0).f and not c.retired and c.open_channel and c.ev.held_fn.is_valid() and c.ev.held_fn.call()


func _dl_tick(c: Node,foe: Fighter,live: Dictionary) -> void:
	if _dl_held(c,live):
		live.hold.ticks += 1
		live.hold.seconds = c.age
		if not _dl_stream(c).is_empty() and _ap_contact(c,foe):
			live.hold.contacts += 1
	elif live.hold.released and _dl_stream(c).is_empty() and not c.open_channel:
		live.hold.stopped = true


func _dl_roll(id: String,c: Node,live: Dictionary) -> void:
	if c.cast_id!=live.wanted or c.ev!=live.receipt or c.source!=m.wizard(0).f or c.ev.mana_after>=c.ev.mana_before:
		return
	var body := c
	if id in DL_DRAWS:
		var ticket: Dictionary = c.spec.get_meta(DLCards.TICKET,{})
		if ticket.is_empty() and c.ev.stroke!=null:
			ticket = c.ev.stroke.get_meta(DLCards.TICKET,{})
		if ticket.is_empty() or ticket!=c.ticket or ticket.serial!=live.wanted or ticket.origin!=id or ticket.form!=c.spec.form or ticket.payer!=c.source.get_instance_id() or ticket.price.total<=0.0 or c.home.room.seed_of()!=live.dl_seed or ticket.seed!=live.dl_seed:
			return
		var first := id=="chaos+lightning"
		var deck := DLCards.pool(Pairs.table(),c.spec.form,first,bool(ticket.stock),bool(ticket.slots),false,bool(ticket.arm))
		if deck.is_empty() or deck!=ticket.deck or deck.size()!=ticket.count or ticket.tickets.size()!=1:
			return
		var card := DLCards.draw(deck,c.cfg,c.cast_id,live.dl_seed,first,0,bool(ticket.tickets[0].charged))
		if card.id!="alchemy" or ticket.tickets!=[card] or c.told.get("paid_orders")!=1:
			return
		live.dl_card = card.order
		if first:
			body = c.actor
			if not _dl_child(body,c.ev) or c.roll_ids!=[card.order] or c.settled!=card.order:
				return
			live.dl_first = body.get_instance_id()
	if live.take=="ray":
		live.launched = c.spec.form=="beam" and _ap_jet(c,live)
		c.tree_exiting.connect(func() -> void:
			if live.hold.released and _film_stream(c).is_empty() and (not c.open_channel if id=="chaos+lightning" else c.held<0.0):
				live.hold.stopped = true)
	else:
		_dl_launch(id,body,live)


func _dl_wall(id: String,c: Node,live: Dictionary,opened: bool) -> bool:
	if id=="animation+lightning":
		return c.prop.get("id")==live.dl_stock and c.prop.get("kind")=="wood" and is_instance_valid(c.gate) and c.gate.is_inside_tree() and c.gate.collision_layer!=0 and not c.gate.broken and c.gate.get_meta(&"awake_wall",false) and c.cover_until>c.age
	if id in DL_ARCS:
		return c.posts.size()>=3 and c.posts.all(func(at: Vector3) -> bool: return at.is_finite())
	if not opened:
		return c.marks.size()>=3 and c.marks.all(func(q: Dictionary) -> bool: return q.at.is_finite() and q.due>c.age and q.r>0.0)
	return c.fields.any(func(q: Dictionary) -> bool: return q.at.is_finite() and q.end>c.age and q.r>0.0)


func _dl_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = Tuning.f("combo.gravity_drop_delay_s") if id in DL_SKY else float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _dl_wall(id,c,live,false)
	elif c.spec.form=="bolt":
		if id in DL_SKY:
			live.launched = c.sky and c.thrown.is_empty() and c.marks.size()==1 and c.marks[0].at.is_finite() and c.marks[0].due>c.age and is_equal_approx(c.marks[0].due-c.marks[0].born,Tuning.f("combo.gravity_drop_delay_s"))
		elif id in DL_ARCS:
			var routes: Array = c.flashes if id=="lightning+chaos" else c.arcs
			live.launched = c.thrown.is_empty() and c.due.is_empty() and routes.any(func(q: Dictionary) -> bool: return q.a.is_equal_approx(c.ev.tip) and q.b.is_finite() and q.a.distance_to(q.b)>0.53 and q.born<=c.age)
		elif id=="animation+lightning":
			live.launched = c.prop.get("id")==live.dl_stock and c.prop.get("kind")=="wood" and c.thrown.is_empty() and not c.wake.is_empty() and c.wake.from.is_equal_approx(c.ev.tip) and c.wake.go>c.age
		elif _vw_piece(c,live):
			live.launched = live.projectile.school==c.spec.subject or (id=="chaos+lightning" and live.projectile.school=="chaos" and live.projectile.get_meta(&"grave_body","")=="alchemy")
	print("DL_LAUNCH ",id," ",live.take," accepted=",live.launched," age=",c.age)


func _dl_front(id: String,c: Node) -> Vector3:
	if id=="lightning+animation" and c.spec.form=="bolt":
		# The first leg energizes the piece near the caster. Follow the
		# actual wand-to-receiver segment in this impact close-up.
		var part: VoxelPart = c.told.get("entry")
		if is_instance_valid(part) and part.fighter==m.wizard(1).f:
			for segment: Dictionary in c.arcs:
				if segment.a.is_equal_approx(c.ev.tip) and segment.b.is_finite() and segment.a.distance_to(segment.b)>0.53 and segment.b.distance_to(part.global_position)<0.78:
					return segment.a.lerp(segment.b,0.73)
		return Vector3.INF
	if id=="lightning+chaos" and not c.flashes.is_empty():
		return c.flashes[0].a.lerp(c.flashes[0].b,0.69)
	if id in DL_ARCS:
		return _bs_front(c)
	return Vector3.INF


func _dl_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	var ch := id=="chaos+lightning"
	var body: Node = c.actor if ch else c
	if id=="lightning+chaos":
		# Keep each native child's identity before it retires. A Space
		# roll can cause a second physical impact after the first burn.
		if not live.has("dl_rolls"):
			live.dl_rolls = {}
		for rolled: Variant in c.plays:
			if is_instance_valid(rolled) and rolled.cast_id==c.cast_id and rolled.source==c.source and rolled.trial_id==c.trial_id and rolled.get_meta(&"rolled_arrival",false) and rolled.get_meta(&"rolled_receipt","")==id and rolled.spec.subject=="lightning" and rolled.spec.payload in c.draws and rolled.struck.has(uid):
				live.dl_rolls[rolled.get_instance_id()] = rolled.spec.payload
	if id=="animation+lightning" and live.take in ["wide","close"] and not live.has("projectile") and not c.thrown.is_empty():
		live.dl_thrown = _vw_piece(c,live) and c._owns_prop(live.projectile) and live.projectile.school=="animation" and c.beats.has(live.projectile.id)
	if live.take=="cross" and live.launched and not live.has("clear") and is_instance_valid(body):
		var falling := id in DL_SKY
		var go := 0.057 if falling else maxf(0.79,float(live.alarm))
		if body.age>=go and _dl_wall(id,body,live,not falling):
			live.entry = true
			live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
			if live.clear:
				_step_in_until = clock+roundi(HZ*1.53)
	if id=="gravity+metal" and live.take!="cross" and not live.has("dl_stepped") and not c.marks.is_empty():
		var delay: float = c.marks.front().due-c.age
		if delay>0.0 and delay<0.166:
			live.dl_stepped = true
			_step_in_until = clock+roundi(HZ*0.28)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("paid_off")!=foe or n.get("pressure")!=uid:
		return
	var h: Dictionary = live.hits.front()
	if not h.queued or not is_instance_valid(h.limb) or not is_instance_valid(h.event):
		return
	var p: VoxelPart = h.limb
	if p.fighter!=foe or p.missing or p.severed:
		return
	var proof := {}
	var focus := p.global_position
	var tag := ""
	match id:
		"lightning+gravity":
			if n.has("gather") and n.gather.is_finite() and c.wells.any(func(q: Dictionary) -> bool: return q.mid.is_equal_approx(n.gather) and q.end>c.age and q.root.f==foe):
				tag = "pull_chain"
				proof = {"field":c.wells.size(),"charge":h.event.charge_e}
		"gravity+lightning":
			var strike: Dictionary = live.get("dl_peak",{})
			if strike.get("event")==h.event and strike.get("limb")==p and strike.at.is_finite() and h.event.charge_e>0.0:
				tag = "tall_strike"
				proof = {"peak":strike.peak,"charge":h.event.charge_e}
		"lightning+alchemy":
			if n.has("leaf") and n.leaf.is_finite() and c.leaves.any(func(q: Dictionary) -> bool: return q.get("p")==p and q.get("f")==foe):
				tag = "gold_trail"
				proof = {"leaves":c.leaves.size(),"charge":h.event.charge_e}
		"alchemy+lightning":
			if n.get("limp")==uid and ((n.get("fitting")==p and n.get("pinch")==p) or n.get("bare")==p) and foe.stagger>0.0:
				tag = "gold_press"
				proof = {"stagger":foe.stagger,"press":n.get("pinch")==p}
		"lightning+animation":
			if n.get("offered")==live.dl_stock and n.get("charged_prop")==live.dl_stock:
				for item: Variant in c.walkers:
					if is_instance_valid(item) and item.origin_id==live.dl_stock and not item.dead:
						tag = "live_conductor"
						proof = {"stock":item.origin_id,"charge":h.event.charge_e}
		"animation+lightning":
			if c.prop.get("id")==live.dl_stock and n.get("limp")==uid and c.jolted.has(uid) and foe.slow_timer>0.0:
				tag = "spark_skip"
				proof = {"stock":live.dl_stock,"charge":h.event.charge_e,"slow":foe.slow_timer}
		"lightning+chaos":
			if not c.draws.is_empty() and c.draws[0]=="alchemy" and not c.flashes.is_empty():
				for child: Variant in c.plays:
					if is_instance_valid(child) and child.cast_id==c.cast_id and child.source==c.source and child.trial_id==c.trial_id and child.get_meta(&"rolled_arrival",false) and child.get_meta(&"rolled_receipt","")==id and child.spec.subject+"+"+child.spec.payload==live.dl_card and child.struck.has(uid):
						tag = "prismatic_chain"
						proof = {"flashes":c.flashes.size(),"charge":h.event.charge_e}
		"chaos+lightning":
			if n.get("rolled")==live.dl_card and not c.chosen.is_empty() and c.chosen[0]=="alchemy" and c.chosen.size()==c.reading.size() and n.get("native")==c.chosen and n.get("charge_history")==c.reading and h.event.get_meta(&"rolled_actor",0)==live.dl_first:
				tag = "charged_lots"
				proof = {"orders":c.chosen.duplicate(),"charged":c.reading.duplicate()}
		"metal+gravity":
			if n.has("well") and n.well.is_finite() and n.get("drag")==uid and c.draws.has(uid) and c.draws[uid].f==foe and c.draws[uid].gave>0.0:
				tag = "sinker"
				proof = {"drag":c.draws[uid].gave}
		"gravity+metal":
			if n.get("stride_brake")==uid and n.has("landed") and not c.fields.is_empty():
				tag = "iron_press"
				proof = {"step":true,"fields":c.fields.size()}
		"metal+alchemy":
			if n.get("slug_tug")==live.dl_stock and n.get("slug_catch")==live.dl_stock and c.tugged.has(uid):
				tag = "gate_latch"
				proof = {"stock":live.dl_stock,"tug":true}
		"alchemy+metal":
			if n.get("clasp_snap")==uid and n.get("pin_pair")==uid and c.paired.has(uid):
				tag = "twin_clasp"
				proof = {"snap":true}
	if tag.is_empty() or not focus.is_finite():
		return
	if id in DL_DRAWS:
		proof.card = live.dl_card
		proof.draw_seed = live.dl_seed
	live.effect_name = tag
	proof.part = String(p.part_name)
	live.proof = proof
	live.focus_ap = focus
	live.response = true


func _dl_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	if not check(_dd_unarmored(),"unarmored after contact "+id+" "+String(live.take)):
		return -1
	var n: Dictionary = live.notes
	var count: int = live.hits.size()
	if count<1 or contacts.size()!=count or n.get("paid_off")!=foe or n.get("pressure")!=foe.get_instance_id():
		return -1
	if id=="animation+lightning" and live.take in ["wide","close"] and not live.get("dl_thrown",false):
		return -1
	if id in DL_DRAWS and (not live.has("dl_card") or n.get("paid_orders")!=1):
		return -1
	for i: int in count:
		var hit: Dictionary = live.hits[i]
		if not is_instance_valid(hit.limb) or not is_instance_valid(hit.event):
			return -1
		var h: HitEvent = hit.event
		var p: VoxelPart = hit.limb
		if p.fighter!=foe or not hit.queued or hit.result.is_empty() or hit.result.get("blocked",false) or hit.result.get("armor",false):
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if h.get_meta(&"pair","")!=id or h.caster_id!=m.wizard(0).f.slot or not h.point.is_finite() or h.momentum()<=0.0:
			return -1
		if id=="chaos+lightning":
			if h.get_meta(&"rolled_actor",0)==0 or (i==0 and (h.get_meta(&"rolled_actor",0)!=live.get("dl_first",0) or h.school!="alchemy")):
				return -1
		elif id=="lightning+chaos" and i>0 and h.school=="space" and h.kind=="blunt":
			var actor: int = h.get_meta(&"rolled_actor",0)
			if actor==0 or live.get("dl_rolls",{}).get(actor)!="space" or "space" not in n.get("orders",[]) or h.velocity.normalized().dot(Vector3.DOWN)<0.99 or not h.get_meta(&"school_trial",false):
				return -1
			contacts[i].rolled = actor
			contacts[i].origin = "lightning+space"
			contacts[i].downward = h.velocity.normalized().dot(Vector3.DOWN)
		elif id=="lightning+animation" and i>0 and h.school=="lightning" and h.kind=="blunt":
			if not n.has("discharge") or n.discharge<=0.0:
				return -1
		elif id in DL_ARCS or id=="gravity+lightning":
			if h.school!="lightning" or h.kind!="burn" or h.charge_e<=0.0:
				return -1
		elif id=="animation+lightning":
			if h.school!="lightning" or h.kind!="blunt" or not h.get_meta(&"gauge_body",false) or h.charge_e<=0.0:
				return -1
		elif h.kind!="blunt" or h.school!=id.get_slice("+",0):
			return -1
	return count


const DNFerrous := preload("res://scripts/duel/pairs/iron_lottery.gd")
const DNOptic := preload("res://scripts/duel/pairs/spectrum_lots.gd")
const DN_GUARDS := ["animation+metal","animation+light"]
const DN_LIGHT := ["light+gravity","light+alchemy","light+animation","light+chaos"]
const DN_CARDS := {"metal+chaos":"animation","chaos+metal":"alchemy","light+chaos":"alchemy","chaos+light":"alchemy"}


# Observations only. A queue-to-landing change includes anything else that
# occurred in that window. Momentum is kept independently in the hit record.
func _dn_vitals(who: Fighter,part: VoxelPart) -> Dictionary:
	return {"vitality":who.vitality(),"blood":who.blood,"limb_hp":part.hp,"integrity":part.integrity,"tick":Engine.get_physics_frames()}


func _dn_deck(id: String,form: String,stock: bool,slots: bool,arm: bool) -> Array:
	var first := id.begins_with("chaos+")
	if id.contains("metal"):
		return DNFerrous.pool(Pairs.table(),form,first,stock,slots)
	return DNOptic.pool(Pairs.table(),form,first,stock,slots,false,arm)


func _dn_card(id: String,deck: Array,cfg: Dictionary,serial: int,room_seed: int) -> Dictionary:
	var first := id.begins_with("chaos+")
	if id.contains("metal"):
		return DNFerrous.draw(deck,cfg,serial,room_seed,first)
	return DNOptic.draw(deck,cfg,serial,room_seed,first)


func _dn_seed(id: String,form: String) -> int:
	var home: Node = pairs_of(m)
	var f: Fighter = m.wizard(0).f
	var origin := f.torso.global_position
	var cfg: Dictionary = Tuning.value(Pairs.table()[id].tuning)
	var stocked := false
	if id=="chaos+metal":
		stocked = not DNFerrous.Guard.stock(home.court,origin).is_empty()
	elif id=="chaos+light":
		stocked = DNOptic.stock_in(home,origin)
	var deck := _dn_deck(id,form,stocked,DNOptic.RoomSeats.summon_space(home,f),DNOptic.can_pay(f))
	if DN_CARDS[id] not in deck:
		return -1
	for room_seed: int in range(1,55001):
		if _dn_card(id,deck,cfg,home.serial+1,room_seed).get("id")==DN_CARDS[id]:
			return room_seed
	return -1


func _dn_fixture(a: Vector3,lamp: bool) -> int:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.26,0.79,0.26) if lamp else Vector3(0.61,0.77,0.66)
	var model := "ac_torch" if lamp else "env_bench"
	var prop := Breakable.make(m.court,model,"wood",a,0.0,shape,Vector3.ZERO,[],{},false,0.71)
	prop.has_chunk_model = false
	prop.visual = VoxelArt.make(model)
	prop.add_child(prop.visual)
	if not lamp:
		prop.visual.scale = Vector3(0.61/1.60,0.77/0.60,0.66/0.425)
		prop.visual.position = Vector3.DOWN*0.385-prop.visual.basis*Vector3(0.005,0.0,0.0075)
	return prop.get_instance_id()


func _dn_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	check(_dd_unarmored(),"unarmored before draw "+id+" "+String(live.take))
	live.dn_windows = {}
	if id=="gravity+light":
		live.drop_frames = 0
	if live.take=="cross":
		live.mid = feet+Vector3.LEFT*(1.62 if id=="gravity+light" else (3.14 if id in DN_GUARDS else 2.61))
	var a: Vector3 = m.wizard(0).f.torso.global_position
	if id=="animation+metal":
		live.dn_stock = _dl_stock(a.slide(UP)+Vector3(1.34,0.49,0.19),Vector3(0.22,0.98,0.22))
	if id=="animation+light":
		live.dn_stock = _dn_fixture(a.slide(UP)+Vector3(0.64,0.4,-1.12),true)
	if id=="light+animation" and live.take in ["wide","close"]:
		# The bolt terminates on the object. Only its moving body can
		# subsequently strike the opponent.
		live.dn_stock = _dn_fixture(a.lerp(foe.torso.global_position,0.58),false)
	if id in DN_CARDS:
		var form := "beam" if live.take=="ray" else ("wall" if live.take=="cross" else "bolt")
		live.dn_seed = _dn_seed(id,form)
		check(live.dn_seed>0,"native paid draw "+id)
		m.opts["seed"] = live.dn_seed


func _dn_roll(id: String,c: Node,live: Dictionary) -> void:
	var body := c
	if c.cast_id!=live.wanted or c.ev!=live.receipt or c.source!=m.wizard(0).f or c.ev.mana_after>=c.ev.mana_before:
		return
	if id in DN_CARDS:
		var key: StringName = DNFerrous.TICKET if id.contains("metal") else DNOptic.TICKET
		var ticket: Dictionary = c.spec.get_meta(key,{})
		if ticket.is_empty() and c.ev.stroke!=null:
			ticket = c.ev.stroke.get_meta(key,{})
		if ticket.is_empty() or ticket.serial!=c.cast_id or ticket.origin!=id or ticket.form!=c.spec.form or ticket.payer!=c.source.get_instance_id() or ticket.price.total<=0.0 or c.home.room.seed_of()!=live.dn_seed or ticket.seed!=live.dn_seed:
			return
		var deck := _dn_deck(id,c.spec.form,int(ticket.stock)!=0,bool(ticket.slots),bool(ticket.get("arm",true)))
		if deck.size()!=int(ticket.count) or deck.is_empty() or deck!=ticket.deck:
			return
		var card := _dn_card(id,deck,c.cfg,c.cast_id,live.dn_seed)
		if card.get("id")!=DN_CARDS[id] or ticket.tickets!=[card] or c.ticket!=ticket or c.told.get("paid_orders")!=1:
			return
		body = _dd_channel(id,c)
		if not is_instance_valid(body) or not _cp_child(id,body,c.ev) or c.settled!=card.order or c.roll_ids!=[card.order] or body.spec.subject+"+"+body.spec.payload!=card.order or body.spec.form!=c.spec.form:
			return
		live.dn_native = body.get_instance_id()
		live.dn_order = card.order
	if live.take=="ray":
		live.launched = c.spec.form=="beam" and _ap_jet(c,live)
		body.tree_exiting.connect(func() -> void:
			if live.hold.released and body.held<0.0 and _film_stream(body).is_empty():
				live.hold.stopped = true)
	else:
		_dn_launch(id,body,live)


func _dn_wall(id: String,c: Node,live: Dictionary,opened: bool) -> bool:
	if id in DN_GUARDS:
		return c.prop.get("id")==live.dn_stock and is_instance_valid(c.gate) and c.gate.is_inside_tree() and c.gate.collision_layer!=0 and not c.gate.broken and c.gate.get_meta(&"awake_wall",false) and c.cover_until>c.age
	if id in DN_LIGHT:
		return c.posts.size()>=3 and c.posts.all(func(at: Vector3) -> bool: return at.is_finite())
	if not opened:
		return c.marks.size()>=3 and c.marks.all(func(q: Dictionary) -> bool: return q.at.is_finite() and q.due>c.age and q.r>0.0)
	return c.fields.any(func(q: Dictionary) -> bool: return q.at.is_finite() and q.end>c.age and q.r>0.0)


func _dn_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = Tuning.f("combo.gravity_drop_delay_s") if id=="gravity+light" else float(c.cfg.arm_s)
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _dn_wall(id,c,live,false)
	elif c.spec.form=="bolt":
		if id=="gravity+light":
			live.launched = c.thrown.is_empty() and c.marks.size()==1 and c.marks[0].at.is_finite() and c.marks[0].due>c.age and is_equal_approx(c.marks[0].due-c.marks[0].born,Tuning.f("combo.gravity_drop_delay_s"))
		elif id in DN_LIGHT:
			live.launched = c.thrown.is_empty() and c.streaks.any(func(q: Dictionary) -> bool: return q.a.is_equal_approx(c.ev.tip) and q.b.is_finite() and q.a.distance_to(q.b)>0.53 and q.born<=c.age)
		elif id in DN_GUARDS:
			live.launched = c.prop.get("id")==live.dn_stock and c.thrown.is_empty() and not c.wake.is_empty() and c.wake.from.is_equal_approx(c.ev.tip) and c.wake.go>c.age
		elif _vw_piece(c,live):
			live.launched = (live.projectile.school=="chaos" and live.projectile.get_meta(&"grave_body","")=="alchemy") if id.begins_with("chaos+") else live.projectile.school==c.spec.subject
	print("DN_LAUNCH ",id," ",live.take," accepted=",live.launched," age=",c.age)


func _dn_front(id: String,c: Node) -> Vector3:
	if id not in DN_LIGHT:
		return Vector3.INF
	var body := _dd_channel(id,c) if id in DN_CARDS else c
	if is_instance_valid(body) and not body.retired:
		for s: Dictionary in body.streaks:
			if s.a.is_equal_approx(body.ev.tip) and s.b.is_finite() and s.a.distance_to(s.b)>0.53:
				return s.a.lerp(s.b,0.77)
	return Vector3.INF


func _dn_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	var body := _dd_channel(id,c) if id in DN_CARDS else c
	if not is_instance_valid(body) or (id in DN_CARDS and body.get_instance_id()!=live.get("dn_native",0)):
		return
	if id in DN_GUARDS and live.take in ["wide","close"] and not live.has("projectile") and not body.thrown.is_empty():
		live.dn_launched = _vw_piece(body,live) and body._owns_prop(live.projectile) and live.projectile.school=="animation"
	if live.take=="cross" and live.launched and not live.has("clear"):
		var falling := id=="gravity+light"
		var go := 0.057 if falling else maxf(0.79,float(live.alarm))
		if body.age>=go and _dn_wall(id,body,live,not falling):
			live.entry = true
			live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
			if live.clear:
				_step_in_until = clock+roundi(HZ*1.53)
	if live.hits.is_empty() or c.retired or not foe.alive or n.get("paid_off")!=foe or n.get("pressure")!=uid:
		return
	var h: Dictionary = live.hits.front()
	if not h.queued or not is_instance_valid(h.limb) or not is_instance_valid(h.event) or h.result.is_empty() or h.result.get("blocked",false):
		return
	var p: VoxelPart = h.limb
	if p.fighter!=foe or p.missing or p.severed:
		return
	var proof := {}
	var tag := ""
	var focus := p.global_position
	match id:
		"metal+animation":
			if n.has("pin") and n.has("rap_point") and n.rap_point.is_finite() and n.get("tap",0)>0 and body.changes.has(p.get_instance_id()):
				var pin: Dictionary = body.changes[p.get_instance_id()]
				if pin.p==p and pin.f==foe and is_instance_valid(pin.piece) and pin.piece.part==p and pin.beats>=1 and live.hits.any(func(q: Dictionary) -> bool: return q.queued and q.limb==p and q.event.school=="animation" and q.event.kind=="blunt"):
					tag = "rebel_plate"
					proof = {"pin":pin.id,"beats":pin.beats}
		"animation+metal":
			if n.get("suit")==live.dn_stock and body.prop.get("id")==live.dn_stock and body.prop.get("kind")=="iron":
				var redirect: Array = n.get("redirect",[])
				if n.get("shoulder")==p.get_instance_id() and redirect.size()==3 and redirect[2].is_finite() and not redirect[0].is_equal_approx(redirect[1]) and not n.has("magnet"):
					tag = "iron_guard"
					proof = {"stock":live.dn_stock,"angle":redirect[0].angle_to(redirect[1]),"mode":"shoulder"}
				elif n.has("magnet") and not n.has("shoulder") and is_instance_valid(n.magnet) and n.magnet.fighter==foe and body.gloves.has(uid):
					var glove: Dictionary = body.gloves[uid]
					if glove.part==n.magnet and is_instance_valid(glove.fitting) and glove.fitting is Weapon and glove.fitting.holder==foe:
						tag = "iron_guard"
						proof = {"stock":live.dn_stock,"grip":String(n.magnet.part_name),"mode":"wand"}
		"metal+chaos":
			if c.shown and n.has("revealed") and n.revealed.is_finite() and n.get("rolled")==live.dn_order and n.has("pin") and body.changes.has(p.get_instance_id()):
				var link: Dictionary = body.changes[p.get_instance_id()]
				if link.p==p and link.f==foe and is_instance_valid(link.piece) and link.piece.part==p:
					tag = "scrap_lots"
					proof = {"pin":link.id,"revealed":true}
		"chaos+metal":
			if n.get("rolled")==live.dn_order and n.get("clasp_snap")==uid and n.get("pin_pair")==uid and body.paired.has(uid):
				tag = "pilgrim_iron"
				proof = {"snap":true}
		"light+gravity":
			if n.get("pit")==p and n.get("joint_hit")==uid and n.get("kind") in ["arm","leg"] and is_instance_valid(n.get("joint")) and n.joint.fighter==foe and live.hits.any(func(q: Dictionary) -> bool: return q.queued and q.limb==n.joint and q.event.school=="gravity" and q.event.kind=="blunt"):
				tag = "tidal_joint"
				proof = {"joint":String(n.joint.part_name),"kind":n.kind}
		"gravity+light":
			if n.has("shine") and n.shine.is_finite() and n.get("flash")==foe and pairs_of(m).blinded(foe) and n.has("landed") and n.landed.is_finite():
				tag = "falling_star"
				proof = {"lit":true,"flash":true}
		"light+alchemy","light+chaos":
			if n.get("pit")==p and n.has("polished") and n.has("bank") and n.bank.is_finite() and (id=="light+alchemy" or (n.get("rolled")==live.dn_order and n.get("spectrum")==["alchemy"])):
				for plate: Dictionary in body.skin.plates:
					if plate.get("anchor")==p and plate.get("f")==foe and plate.mode=="thin" and plate.follows and plate.get("spent",false) and plate.n.is_finite():
						tag = "glance" if id=="light+alchemy" else "spectrum_lot"
						proof = {"bank":true,"radius":plate.r}
		"alchemy+light","chaos+light":
			if n.get("piece")==p and n.has("gleam") and n.gleam.is_finite() and (id=="alchemy+light" or (n.get("rolled")==live.dn_order and n.get("blink")=="alchemy" and n.get("beats",0)>0)):
				for plate: Dictionary in body.skin.plates:
					if plate.get("anchor")==p and plate.get("f")==foe and plate.mode=="silver" and plate.follows and plate.n.is_finite():
						tag = "silvering" if id=="alchemy+light" else "white_blink"
						proof = {"gleam":true,"radius":plate.r}
						if id=="chaos+light":
							proof.beats = n.beats
		"light+animation":
			if live.take in ["wide","close"]:
				if n.get("puppet")==live.dn_stock and n.get("kicked")==live.dn_stock and body.summoned==1 and h.event.school=="animation" and h.event.mass_kg>0.1:
					tag = "light_puppet"
					proof = {"stock":live.dn_stock,"kg":h.event.mass_kg,"mode":"kick"}
			elif n.get("pit")==p and h.event.school=="light" and h.event.heat>0.0:
				tag = "light_puppet"
				proof = {"heat":h.event.heat,"mode":"burn"}
		"animation+light":
			if n.get("lantern")==live.dn_stock and n.get("fixture")==live.dn_stock and body.prop.get("id")==live.dn_stock and body.prop.get("lamp",false) and n.get("shone")==uid and not body.flares.is_empty():
				tag = "lamp_guard"
				proof = {"stock":live.dn_stock,"shone":true,"dazzled":n.get("dazzled")==uid}
	if tag.is_empty() or not focus.is_finite():
		return
	if id in DN_CARDS:
		proof.card = live.dn_order
		proof.draw_seed = live.dn_seed
		proof.rolled_actor = live.dn_native
	proof.part = String(p.part_name)
	live.effect_name = tag
	live.proof = proof
	live.focus_ap = focus
	live.response = true


const DNPhysicalMark := preload("res://scripts/duel/pairs/payoff.gd")


func _dn_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	if not check(_dd_unarmored(),"unarmored after contact "+id+" "+String(live.take)):
		return -1
	var n: Dictionary = live.notes
	var count: int = live.hits.size()
	if count<1 or contacts.size()!=count or n.get("paid_off")!=foe or n.get("pressure")!=foe.get_instance_id():
		return -1
	if id in DN_GUARDS and live.take in ["wide","close"] and not live.get("dn_launched",false):
		return -1
	if id in DN_CARDS and (not live.has("dn_native") or n.get("rolled")!=live.get("dn_order","") or n.get("paid_orders")!=1):
		return -1
	for i: int in count:
		var hit: Dictionary = live.hits[i]
		if not is_instance_valid(hit.limb) or not is_instance_valid(hit.event):
			return -1
		var h: HitEvent = hit.event
		var p: VoxelPart = hit.limb
		if p.fighter!=foe or not hit.queued or hit.result.is_empty() or hit.result.get("blocked",false) or hit.result.get("armor",false):
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if live.dn_windows.has(h):
			var w: Dictionary = live.dn_windows[h]
			if w.limb==p and w.has("landed"):
				contacts[i].samples = {"queued":w.queued,"landed":w.landed,"end":_dn_vitals(foe,p)}
		if h.get_meta(&"pair","")!=id or h.caster_id!=m.wizard(0).f.slot or not h.point.is_finite() or h.momentum()<=0.0:
			return -1
		if id in DN_CARDS and h.get_meta(&"rolled_actor",0)!=live.dn_native:
			return -1
		match id:
			"metal+animation","metal+chaos":
				if h.kind!="blunt" or h.school not in ["metal","animation"] or (i==0 and h.school!="metal"):
					return -1
				if h.school=="animation" and (not n.has("tap") or not live.hits.any(func(q: Dictionary) -> bool: return q.queued and q.limb==p and q.event.school=="metal")):
					return -1
			"animation+metal","animation+light":
				if h.school!=id.get_slice("+",1) or h.kind!="blunt":
					return -1
			"chaos+metal","chaos+light","alchemy+light":
				if h.school!="alchemy" or h.kind!="blunt":
					return -1
			"light+gravity":
				if count!=2 or (i==0 and (h.school!="light" or h.kind!="burn")) or (i==1 and (h.school!="gravity" or h.kind!="blunt" or p!=n.get("joint"))):
					return -1
			"gravity+light":
				if h.school!="gravity" or h.kind!="burn" or h.heat<=0.0:
					return -1
			"light+alchemy","light+chaos":
				if h.school!="light" or h.kind!="burn":
					return -1
			"light+animation":
				if live.take in ["wide","close"]:
					var marked: Dictionary = live.get("dn_kick_mark",{})
					if marked.get("ev")==h and marked.get("part")==p:
						contacts[i].limb_mark = marked.point
					if count!=1 or h.school!="animation" or h.kind!="blunt" or h.mass_kg<=0.1 or n.get("kicked")!=live.dn_stock:
						return -1
				elif h.school!="light" or h.kind!="burn":
					return -1
			_:
				return -1
	return count


# DP and DQ film fixtures. Only ordinary draw, look, movement and visible physical props.
const DP_SKY := ["gravity+nature","gravity+psychic"]
const DP_EYES := ["psychic+gravity","psychic+alchemy"]
const DP_RACES := ["nature+gravity","nature+alchemy","nature+animation","nature+chaos","chaos+nature"]
const DP_CARDS := {"nature+chaos":"gravity","chaos+nature":"nature"}
const DPSoil := preload("res://scripts/duel/pairs/soil_lots.gd")
const DPCapacity := preload("res://scripts/duel/pairs/mouth_lots.gd")
const DPRelic := preload("res://scripts/ordan/maps/relic_models.gd")


class DPHedgeAudit extends Node:
	var observe: Callable
	func _physics_process(_dt: float) -> void:
		if observe.is_valid():
			observe.call()


func _dp_watch_gate(foe: Fighter,live: Dictionary,order: String = "animation+nature") -> void:
	# A planted Wall first reports its stock at placement. Its next note can
	# arrive AFTER landed. Sample the actual waiting ticket just before drain.
	var lane: HitQueue = m.court.hits
	var owner_slot: int = m.wizard(0).f.slot
	var meter := DPHedgeAudit.new()
	meter.process_physics_priority = lane.process_physics_priority-1
	meter.observe = func() -> void:
		if not is_instance_valid(foe) or not is_instance_valid(lane) or not live.has("wanted"):
			return
		for ticket: Dictionary in lane._q:
			if ticket.f!=foe or ticket.get("cast",-1)!=live.wanted or ticket.ev.caster_id!=owner_slot or ticket.ev.get_meta(&"pair","")!=order:
				continue
			var part: VoxelPart = ticket.part
			if is_instance_valid(part) and part.fighter==foe and not live.dp_windows.has(ticket.ev):
				live.dp_windows[ticket.ev] = {"queued":_dp_vitals(foe,part),"limb":part}
				live.queue[ticket.ev] = part
	lane.add_child(meter)


func _dp_vitals(f: Fighter,p: VoxelPart) -> Dictionary:
	return {"vitality":f.vitality(),"blood":f.blood,"limb_hp":p.hp,"integrity":p.integrity,"tick":Engine.get_physics_frames()}


func _dp_stock(where: Vector3,hedge: bool) -> int:
	# A full-weight hedge knocks the target down. Use a real lighter
	# shrub to show the alternative snag. The same scale controls its
	# model, solid shape and mass from IronStock.sample.
	var scale_ := 0.32 if hedge else 0.54
	var shape := BoxShape3D.new()
	shape.size = (Vector3(2.6,2.4,0.85) if hedge else Vector3(1.60,0.60,0.425))*scale_
	var space := m.court.get_world_3d().direct_space_state
	var floor_q := PhysicsRayQueryParameters3D.create(where+UP*0.46,where-UP*0.37,VoxelPart.LAYER_WORLD)
	var floor_hit := space.intersect_ray(floor_q)
	if floor_hit.is_empty() or floor_hit.normal.y<0.9:
		return 0
	var base: Vector3 = floor_hit.position
	var centre := UP*(shape.size.y*0.5+0.012)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY,base+centre)
	query.collision_mask = VoxelPart.LAYER_WORLD|VoxelPart.LAYER_BODY|Breakable.LAYER_RUBBLE
	if not space.intersect_shape(query,1).is_empty():
		return 0
	var b := Breakable.make(m.court,"hedge" if hedge else "env_bench","wood",base,0.0,shape,centre,[],{},false,0.71)
	b.has_chunk_model = false
	if hedge:
		b.visual = DPRelic.dress(b,"hedge")
	else:
		b.visual = VoxelArt.make("env_bench")
		b.add_child(b.visual)
	b.visual.scale = Vector3.ONE*scale_
	b.visual.position = UP*0.012
	b.local_box = AABB(centre-shape.size*0.5,shape.size)
	return b.get_instance_id()


func _dp_seed(id: String,form: String,goal: Vector3) -> int:
	var room: Node = pairs_of(m)
	var f: Fighter = m.wizard(0).f
	var cfg: Dictionary = Tuning.value(Pairs.table()[id].tuning)
	var first := id=="chaos+nature"
	var deck := DPSoil.pool(room.table(),form,first,not DPSoil.Timber.wood(room.court,f.torso.global_position).is_empty(),DPCapacity.summon_space(room,f))
	if DP_CARDS[id] not in deck:
		return -1
	var tile: String = DPSoil.terrain(room,goal).tile
	for seed_: int in range(1,55001):
		var pick := DPSoil.draw(deck,cfg,room.serial+1,seed_,first,tile)
		if pick.get("id")==DP_CARDS[id]:
			return seed_
	return -1


func _dp_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	check(_dd_unarmored(),"unarmored before draw "+id+" "+String(live.take))
	live.dp_windows = {}
	if id=="animation+nature" and live.take=="cross":
		_dp_watch_gate(foe,live)
	if id in DP_SKY:
		live.drop_frames = 0
	if live.take=="cross":
		live.mid = feet+Vector3.LEFT*(1.62 if id in DP_SKY else (3.14 if id=="animation+nature" else 2.61))
	elif id in DP_EYES:
		live.aim_arm = foe.head
	elif id in DP_RACES and live.take!="ray":
		live.aim_arm = foe.by_name.shinR
	var goal: Vector3 = live.mid if live.take=="cross" else feet
	if id=="nature+animation":
		live.dp_stock = _dp_stock(goal+Vector3(-0.24,0.0,-0.97),false)
		check(live.dp_stock>0,"real supported bench")
	elif id=="animation+nature":
		var from: Vector3 = m.wizard(0).f.torso.global_position.slide(UP)
		live.dp_stock = _dp_stock(from+Vector3(0.77,0.0,-1.32),true)
		check(live.dp_stock>0,"real supported hedge")
	if id in DP_CARDS:
		var form := "beam" if live.take=="ray" else ("wall" if live.take=="cross" else "bolt")
		live.dp_seed = _dp_seed(id,form,goal)
		check(live.dp_seed>0,"eligible native floor draw "+id)
		if live.dp_seed>0:
			m.opts["seed"] = live.dp_seed


func _dp_native(id: String,c: Node,live: Dictionary) -> Node:
	if id not in DP_CARDS:
		return c
	var child := _dd_channel(id,c)
	if not is_instance_valid(child) or not _cp_child(id,child,c.ev):
		return null
	var t: Dictionary = c.ticket
	var first := id=="chaos+nature"
	var receipt: Dictionary = c.spec.get_meta(DPSoil.TICKET,{})
	if receipt.is_empty() and c.ev.stroke!=null:
		receipt = c.ev.stroke.get_meta(DPSoil.TICKET,{})
	if receipt.is_empty() or receipt!=t or not DPSoil.valid(c,t,first):
		return null
	if t.seed!=live.dp_seed or c.home.room.seed_of()!=live.dp_seed or t.serial!=c.cast_id or t.payer!=c.source.get_instance_id() or t.price.total<=0.0 or t.count!=t.deck.size():
		return null
	if not t.at.is_finite() or t.tile not in ["water","bone","wood","stone"] or c.told.get("ground")!=t.tile or c.told.get("soil")!=DP_CARDS[id]:
		return null
	var order := DPSoil.order(DP_CARDS[id],first)
	if c.settled!=order or c.roll_ids!=[order] or c.told.get("paid_orders")!=1 or t.tickets[0].order!=order or c.told.get("orders")!=[order]:
		return null
	if child.spec.subject+"+"+child.spec.payload!=order or child.spec.form!=c.spec.form or child.get_instance_id()!=live.get("dp_actor",child.get_instance_id()):
		return null
	live.dp_actor = child.get_instance_id()
	live.dp_order = order
	return child


func _dp_roll(id: String,c: Node,live: Dictionary) -> void:
	if c.cast_id!=live.wanted or c.source!=m.wizard(0).f or c.ev!=live.receipt or c.ev.mana_after>=c.ev.mana_before:
		return
	if id=="animation+nature" and c.prop.get("id")==live.dp_stock:
		print("DP_SHRUB ",JSON.stringify({"weight_kg":c.prop.kg,"share":c.prop.k,"living":c.living,"take":live.take}))
	# Bolts roll after the visible ground warning. Preserve the still-unsettled actor.
	if id in DP_CARDS and live.take in ["wide","close"]:
		live.dp_warning = c.goal.is_finite() and not c.road.is_empty() and c.told.has("warned") and c.told.get("soil")==DP_CARDS[id]
		live.launched = live.dp_warning
		return
	var body := _dp_native(id,c,live)
	if not is_instance_valid(body):
		return
	if live.take=="ray":
		live.launched = c.spec.form=="beam" and _ap_jet(c,live)
		body.tree_exiting.connect(func() -> void:
			if live.hold.released and body.held<0.0 and _film_stream(body).is_empty():
				live.hold.stopped = true)
	else:
		_dp_launch(id,body,live)


func _dp_wall(id: String,c: Node,live: Dictionary,opened: bool) -> bool:
	if id in DP_EYES:
		return _cd_wall("psychic+illusion",c,opened)
	if id in DP_RACES:
		return c.posts.size()>=3 and _cd_wall("nature+illusion",c,opened)
	if id=="animation+nature":
		return c.prop.get("id")==live.dp_stock and c.prop.get("kind")=="wood" and is_instance_valid(c.gate) and c.gate.is_inside_tree() and c.gate.collision_layer!=0 and c.gate.get_meta(&"awake_wall",false) and not c.gate.broken and c.cover_until>c.age
	if id in DP_SKY:
		return not c.marks.is_empty() and c.marks.all(func(site: Dictionary) -> bool: return site.at.is_finite() and site.due>c.age)
	return _cd_wall("alchemy+illusion",c,opened)


func _dp_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="cross":
		live.alarm = Tuning.f("combo.gravity_drop_delay_s") if id in DP_SKY else (0.0 if id in DP_EYES else float(c.cfg.arm_s))
		live.xy_timing.alarm = live.alarm
		live.launched = c.spec.form=="wall" and c.thrown.is_empty() and c.struck.is_empty() and _dp_wall(id,c,live,false)
	elif c.spec.form=="bolt":
		if id in DP_SKY:
			live.launched = c.thrown.is_empty() and c.marks.size()==1 and c.marks[0].at.is_finite() and c.marks[0].due>c.age and is_equal_approx(c.marks[0].due-c.marks[0].born,Tuning.f("combo.gravity_drop_delay_s"))
		elif id in DP_RACES:
			live.launched = c.thrown.is_empty() and _cd_front("nature+illusion",c).is_finite()
		elif id=="animation+nature":
			live.launched = c.prop.get("id")==live.dp_stock and c.thrown.is_empty() and not c.wake.is_empty() and c.wake.from.is_equal_approx(c.ev.tip) and c.wake.go>c.age
		elif _vw_piece(c,live):
			live.launched = live.projectile.school==c.spec.subject


func _dp_front(id: String,c: Node) -> Vector3:
	if id not in DP_RACES:
		return Vector3.INF
	if id in DP_CARDS:
		if c.waking and c.road.size()>1:
			return c.road[-1]+UP*0.11
		var child := _dd_channel(id,c)
		if not is_instance_valid(child):
			return Vector3.INF
		return _cd_front("nature+illusion",child)
	return _cd_front("nature+illusion",c)


# Only an owned, live cloth layer counts. A bare head hit is still a hit,
# but it does not prove marble spread or mercury weight on a garment.
const DPWeave := preload("res://scripts/duel/pairs/tincture_layer.gd")
const DPMind := preload("res://scripts/duel/pairs/mind_motion.gd")


func _dp_cloth(body: Node,foe: Fighter,layers: Array) -> Dictionary:
	var names := []
	var mass := 0.0
	for a: Dictionary in layers:
		if a.f!=foe or not a.cell.is_empty() or not DPWeave.live(body,a) or a.seed<0 or a.kg<=0.0:
			return {}
		var name_ := String(a.p.part_name)
		if name_ in names:
			return {}
		names.append(name_)
		mass += float(a.kg)
	return {"layers":names,"mass":mass} if not names.is_empty() else {}


func _dp_response(id: String,c: Node,foe: Fighter,p: VoxelPart,body: Node,live: Dictionary) -> Dictionary:
	var uid := foe.get_instance_id()
	var n: Dictionary = live.notes
	match id:
		"nature+gravity","nature+chaos":
			if n.get("thorn")!=p or not String(p.part_name).begins_with("shin"):
				return {}
			var knee: Dictionary = body.knees.get(uid,{})
			if not knee.is_empty() and knee.f==foe and knee.p==p and n.get("knelt")==uid and RuneTrap.has_status(foe,"rooted"):
				return {"reaction":"kneel","root_time":float(knee.end)-float(knee.born)}
			if n.get("stumbled")==uid and foe.slow_timer>0.0:
				return {"reaction":"stumble","slow":foe.slow_factor}
		"gravity+nature":
			if not n.has("landed") or not n.has("timber") or not n.landed.is_finite():
				return {}
			for log_: Dictionary in body.stand.blocks:
				if not is_instance_valid(log_.b) or log_.b.broken or log_.b.collision_layer==0 or not log_.b.is_inside_tree() or log_.b.kind!="wood" or log_.pid!=log_.b.pid:
					continue
				var pin: Dictionary = body.pins.get(uid,{})
				if not pin.is_empty() and pin.f==foe and pin.log.pid==log_.pid and pin.p.fighter==foe and n.get("pinned")==log_.pid and RuneTrap.has_status(foe,"rooted"):
					return {"reaction":"pin","leg":String(pin.p.part_name),"log":log_.pid}
				if live.take=="cross" and n.get("timber")==log_.pid:
					return {"reaction":"fence","log":log_.pid}
		"nature+alchemy":
			if n.get("thorn")!=p or n.has("wooden") or not n.has("boards"):
				return {}
			for plank: Dictionary in body.stand.blocks:
				if is_instance_valid(plank.b) and not plank.b.broken and plank.b.collision_layer!=0 and plank.b.kind=="wood" and plank.b.pid==plank.pid and plank.at.is_equal_approx(n.boards):
					return {"reaction":"plank","board":plank.pid,"height":plank.size.y}
		"alchemy+nature":
			if n.get("gripped")==uid and RuneTrap.has_status(foe,"rooted"):
				for grip: Dictionary in body.grips:
					if grip.f==foe and grip.p==p and grip.at.is_finite() and grip.end>body.age:
						return {"reaction":"grip","root":String(p.part_name)}
		"nature+animation":
			if n.get("rooted")!=live.dp_stock or not body.taken.has(live.dp_stock):
				return {}
			for tool: Node in body.walkers:
				if not is_instance_valid(tool) or tool.dead or tool.origin_id!=live.dp_stock or tool.pilot!=c.source or not tool.global_position.is_equal_approx(tool.base):
					continue
				if n.get("swat")==uid and n.get("board")==tool.origin_id and n.has("windup"):
					for tap: Dictionary in live.hits:
						if tap.queued and is_instance_valid(tap.limb) and tap.limb.fighter==foe and tap.event.school=="animation" and tap.event.get_meta(&"origin_piece",0)==tool.origin_id and tap.event.mass_kg>0.0:
							return {"reaction":"swat","stock":tool.origin_id,"kg":tap.event.mass_kg,"struck":String(tap.limb.part_name)}
		"animation+nature":
			if n.get("timber")!=live.dp_stock or body.prop.get("id")!=live.dp_stock or not body.living or not n.get("plant",false):
				return {}
			if not is_instance_valid(body.gate) or body.gate.broken or body.gate.collision_layer==0 or body.gate.kind!="wood" or not body.gate.is_inside_tree():
				return {}
			if live.take=="cross":
				if not n.has("barricade"):
					return {}
			elif not body.planted or not n.has("hedge") or not n.hedge.is_equal_approx(body.rooted_at):
				return {}
			if n.get("scratch")==foe and n.get("snag")==foe and body.grip.has(uid) and body.grip[uid].p==p:
				for thorn: Dictionary in live.hits:
					if thorn.queued and thorn.limb==p and thorn.event.school=="nature" and thorn.event.kind=="cut":
						return {"reaction":"snag","stock":live.dp_stock,"gate":body.gate.pid,"scratch":thorn.event.momentum()}
		"chaos+nature":
			if n.get("floor_runner")!="nature" or not n.has("bed") or body.mats.is_empty():
				return {}
			for bed: Dictionary in body.mats:
				if bed.at.is_finite() and bed.end>body.age and bed.r>0.0:
					if n.has("step") and n.has("hooked") and n.step==n.hooked and body.soles.get(uid,{}).get("held",false):
						for hit: Dictionary in live.hits:
							if hit.limb==n.step and hit.queued and hit.event.kind=="cut" and hit.event.school=="nature":
								return {"reaction":"tread","step":String(hit.limb.part_name),"beds":body.mats.size()}
					if n.get("thorn")==p and not n.has("step"):
						return {"reaction":"bed","beds":body.mats.size()}
		"psychic+gravity":
			var head: Dictionary = body.heads.get(uid,{})
			if p==foe.head and n.get("brow")==p and n.get("bowed")==p and head.get("p")==p and head.f==foe and head.kg>0.0 and head.cam==m.inputs[1].cam and foe.get_meta(&"ord_heavy_brow",null)==body:
				return {"reaction":"bow","kg":head.kg}
		"gravity+psychic":
			if n.get("watched")==foe and n.get("turned")==foe and n.has("landed") and foe in body.confused and DPMind.owns(body,foe):
				return {"reaction":"invert","watched":true}
		"psychic+alchemy":
			if p!=foe.head or n.get("brow")!=p or n.get("collar")!=foe or not body.statues.has(uid):
				return {}
			var statue: Dictionary = body.statues[uid]
			if statue.f==foe and statue.look and statue.layers.size()>=2 and int(n.get("layer",0))>=2:
				var layer := _dp_cloth(body,foe,statue.layers)
				if not layer.is_empty():
					layer.reaction = "spread"
					return layer
		"alchemy+psychic":
			if not body.coats.has(uid):
				return {}
			var coat: Dictionary = body.coats[uid]
			if coat.f==foe and coat.end>body.age and n.get("sloshing" if coat.awake else "weight")==uid:
				var weight := _dp_cloth(body,foe,coat.layers)
				if not weight.is_empty():
					weight.reaction = "sloshing" if coat.awake else "weight"
					return weight
	return {}


const DP_EFFECTS := {
	"nature+gravity":"knee_root","gravity+nature":"timber_fall","nature+alchemy":"bark_boots",
	"alchemy+nature":"living_pier","nature+animation":"rooted_guard","animation+nature":"hedge_charge",
	"nature+chaos":"soil_lot","chaos+nature":"running_lot","psychic+gravity":"heavy_head",
	"gravity+psychic":"pink_ripple","psychic+alchemy":"marble_gaze","alchemy+psychic":"mercury_cuff",
}


# Read the warning and the pending hit in the same court, before the
# first wound removes any voxels. Never call an actor's targeting helper.
func _fp3_observe(c: Node,foe: Fighter,live: Dictionary,what: String) -> void:
	if what=="marker" and c.marks.size()==1:
		# The actor finishes orienting this dictionary after the marker cue.
		# Hold that reference when the actor removes it from the pending list.
		live.fp3_mark = c.marks[0]
		return
	if what!="pressure" or c.told.get("pressure")!=foe.get_instance_id() or not live.has("fp3_mark"):
		return
	var mark: Dictionary = live.fp3_mark
	var sites: Dictionary = c.get("_last_surface")
	var site: Array = sites.get(foe.get_instance_id(),[])
	if not mark.has("axis") or site.size()!=3 or site[2]!=Engine.get_physics_frames() or mark.lifted:
		return
	var limb: VoxelPart = site[0]
	var at: Vector3 = site[1]
	if not is_instance_valid(limb) or not at.is_finite() or limb.fighter!=foe:
		return
	var event: HitEvent
	for ticket: Dictionary in m.court.hits._q:
		if ticket.f!=foe or ticket.part!=limb or ticket.get("cast",-1)!=c.cast_id:
			continue
		var candidate: HitEvent = ticket.ev
		if candidate.caster_id!=c.source.slot or candidate.get_meta(&"pair","")!="gravity+nature" or not candidate.point.is_equal_approx(at):
			continue
		if event!=null:
			return
		event = candidate
	if event==null or event.part!=String(limb.part_name) or event.velocity.normalized().dot(Vector3.DOWN)<0.9999:
		return
	var origin_at: Vector3 = mark.at
	var axis: Vector3 = mark.axis
	var flank := axis.cross(UP)
	var drop: float = c.cfg.drop_m
	var delta := at-origin_at
	var top_y := -INF
	var voxel := -1
	var cell_center := Vector3.INF
	var count := 0
	# Independent exhaustive sweep. Invert the world-down path into each
	# part and find the upper voxel face on each occupied centre column.
	for body: VoxelPart in foe.parts:
		if not is_instance_valid(body) or body.missing or body.severed or body.fighter!=foe or not body.is_inside_tree():
			continue
		var pose: Transform3D = body.global_transform
		var travel := (pose.basis.inverse()*Vector3.DOWN).abs()
		var cell: float = body.vf*body.part_scale
		var rise: float = 0.5*cell/travel[travel.max_axis_index()]
		var positions: PackedVector3Array = body.local_positions()
		for j in positions.size():
			if not body.alive[j]:
				continue
			var spot: Vector3 = pose*positions[j]
			var relative := spot-origin_at
			if absf(relative.dot(axis))>float(mark.half) or absf(relative.dot(flank))>float(mark.width):
				continue
			var level: float = spot.y+rise
			if level<=origin_at.y or level>origin_at.y+drop:
				continue
			top_y = maxf(top_y,level)
			count+=1
			if body==limb and (spot+UP*rise).distance_to(at)<0.0005:
				voxel = j
				cell_center = spot
	if voxel<0 or count<1 or absf(at.y-top_y)>0.0005:
		return
	var overhead := Vector3(at.x,origin_at.y+drop,at.z)
	var query := PhysicsRayQueryParameters3D.create(overhead,at,VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE)
	if not m.court.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return
	live.fp3_receipt = {"event":event,"part":limb,"audit":{
		"take":live.take,"serial":c.cast_id,"part":String(limb.part_name),"point":[at.x,at.y,at.z],
		"cell":voxel,"center":[cell_center.x,cell_center.y,cell_center.z],"highest":top_y,"live_cells":count,
		"post":[origin_at.x,origin_at.y,origin_at.z],"axis":[axis.x,axis.y,axis.z],"half":mark.half,"width":mark.width,
		"along":delta.dot(axis),"across":delta.dot(flank),"drop":drop,"clear_above":true,"tick":site[2],
		"direction":event.velocity.normalized().dot(Vector3.DOWN),"due":mark.due,"age":c.age}}


func _fp3_contact(live: Dictionary,foe: Fighter) -> bool:
	var seen: Dictionary = live.get("fp3_receipt",{})
	if seen.is_empty() or live.hits.size()!=1 or not live.has("dp_windows"):
		return false
	var strike: Dictionary = live.hits[0]
	var h: HitEvent = strike.event
	if seen.event!=h or strike.limb!=seen.part or not _dp_clean(strike,foe) or not live.dp_windows.has(h):
		return false
	var history: Dictionary = live.dp_windows[h]
	if history.limb!=seen.part or not history.has("landed") or history.queued.tick!=seen.audit.tick or history.landed.tick<seen.audit.tick:
		return false
	if seen.audit.part!=String(strike.limb.part_name) or seen.audit.serial!=live.wanted:
		return false
	var pt: Array = seen.audit.point
	if not h.point.is_equal_approx(Vector3(pt[0],pt[1],pt[2])):
		return false
	print("FP3_CANOPY ",JSON.stringify(seen.audit))
	return true


func _dp_clean(hit: Dictionary,foe: Fighter) -> bool:
	if not hit.queued or not is_instance_valid(hit.limb) or hit.limb.fighter!=foe or not is_instance_valid(hit.event):
		return false
	if hit.result.is_empty() or not hit.result.has("dmg"):
		return false
	for refused: String in ["blocked","armor","deflected","stopped","clot","stone","cocoon"]:
		if hit.result.get(refused,false):
			return false
	return true


func _dp_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	if not is_instance_valid(c) or c.retired or not foe.alive:
		return
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	var body := _dp_native(id,c,live)
	if not is_instance_valid(body):
		return
	if id=="animation+nature" and live.take in ["wide","close"] and not live.has("projectile") and not body.thrown.is_empty():
		live.dp_launched = _vw_piece(body,live) and body._owns_prop(live.projectile) and live.projectile.school=="animation"
	if id in DP_EYES and _vw_turn and live.entry and float(live.before.x)-foe.torso.global_position.x>0.45:
		_vw_turn = false
	if live.take=="cross" and live.launched and not live.has("clear"):
		var falling := id in DP_SKY
		var go := 0.057 if falling else maxf(0.79,float(live.alarm))
		if body.age>=go and _dp_wall(id,body,live,not falling):
			live.entry = true
			live.clear = live.hits.is_empty() and c.struck.is_empty() and not n.has("paid_off")
			if live.clear:
				_step_in_until = clock+roundi(HZ*1.53)
	if live.hits.is_empty() or n.get("paid_off")!=foe or n.get("pressure")!=uid:
		return
	var h: Dictionary = live.hits.front()
	if not _dp_clean(h,foe):
		return
	var p: VoxelPart = h.limb
	if p.missing or p.severed or not p.global_position.is_finite():
		return
	# Tread requires an actual step after the mat has armed and tracked the opponent.
	if id=="chaos+nature" and not live.has("dp_step") and body.soles.has(uid) and not n.has("step"):
		live.dp_step = clock
		_step_in_until = clock+roundi(HZ*0.32)
	var proof := _dp_response(id,c,foe,p,body,live)
	if proof.is_empty():
		return
	if id in DP_CARDS:
		proof.card = live.dp_order
		proof.draw_seed = live.dp_seed
		proof.rolled_actor = live.dp_actor
		proof.tile = c.ticket.tile
	proof.part = String(p.part_name)
	live.effect_name = DP_EFFECTS[id]
	live.proof = proof
	live.focus_ap = p.global_position
	live.response = true


func _dp_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	if id=="gravity+nature" and OS.get_environment("PAIR_SCENE") in ["dp_standard","dp_ray"]:
		if not check(_fp3_contact(live,foe),"fp3 live overhead contact "+String(live.take)):
			return -1
	if not check(_dd_unarmored(),"unarmored after contact "+id+" "+String(live.take)):
		return -1
	var n: Dictionary = live.notes
	var count: int = live.hits.size()
	if count<1 or contacts.size()!=count or n.get("paid_off")!=foe or n.get("pressure")!=foe.get_instance_id():
		return -1
	if id=="animation+nature" and live.take in ["wide","close"] and not live.get("dp_launched",false):
		return -1
	if id in DP_CARDS and (not live.has("dp_actor") or n.get("rolled")!=live.get("dp_order","") or n.get("paid_orders")!=1):
		return -1
	for i: int in count:
		var hit: Dictionary = live.hits[i]
		if not _dp_clean(hit,foe):
			return -1
		var h: HitEvent = hit.event
		var p: VoxelPart = hit.limb
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if live.dp_windows.has(h):
			var w: Dictionary = live.dp_windows[h]
			if w.limb==p and w.has("landed"):
				contacts[i].samples = {"queued":w.queued,"landed":w.landed,"end":_dp_vitals(foe,p)}
		if h.get_meta(&"pair","")!=id or h.caster_id!=m.wizard(0).f.slot or not h.point.is_finite() or h.momentum()<=0.0:
			return -1
		if id in DP_CARDS and h.get_meta(&"rolled_actor",0)!=live.dp_actor:
			return -1
		match id:
			"nature+gravity","nature+alchemy","nature+chaos":
				if h.school!="nature" or h.kind!="blunt" or not String(p.part_name).begins_with("shin"):
					return -1
			"gravity+nature","gravity+psychic":
				if h.school!="gravity" or h.kind!="blunt":
					return -1
			"alchemy+nature","alchemy+psychic":
				if h.school!="alchemy" or h.kind!="blunt" or h.get_meta(&"transmute_owner",-1)!=live.owner:
					return -1
			"psychic+gravity","psychic+alchemy":
				if h.school!="psychic" or h.kind!="blunt" or p!=foe.head or h.get_meta(&"mind_cast",-1)!=live.wanted:
					return -1
			"nature+animation":
				if h.kind!="blunt" or h.school not in ["nature","animation"]:
					return -1
				if h.school=="animation" and (h.get_meta(&"origin_piece",0)!=live.dp_stock or n.get("board")!=live.dp_stock or not n.has("windup") or n.get("swat")!=foe.get_instance_id()):
					return -1
			"animation+nature":
				if count!=2 or h.school!="nature" or h.kind!=("blunt" if i==0 else "cut") or p!=live.hits[0].limb or not contacts[i].has("samples"):
					return -1
				if i==1 and contacts[0].samples.landed.tick>=contacts[1].samples.landed.tick:
					return -1
			"chaos+nature":
				if h.school!="nature" or h.kind not in ["blunt","cut"] or (h.kind=="cut" and not n.has("step")):
					return -1
			_:
				return -1
	return count


# Fixtures use ordinary props, opponent look input, walking, and live paid casts only.
const FW_CHAIR := ["psychic+animation","animation+psychic"]
const FW_EYES := ["psychic+animation","psychic+chaos","chaos+psychic"]
const FW_CARDS := {"psychic+chaos":"gravity","chaos+psychic":"psychic","sound+chaos":"gravity","chaos+sound":"sound"}
const FW_PRESS := ["sound+gravity","sound+alchemy","sound+animation","sound+chaos","chaos+sound"]
const FW_PETS := ["beasts+fire","fire+beasts"]
const FWMind := preload("res://scripts/duel/pairs/mind_lots.gd")
const FWTone := preload("res://scripts/duel/pairs/tone_lots.gd")
var _fw_face := Vector3.INF


func _fw_seed(id: String,foe: Fighter,form: String) -> int:
	var room: Node = pairs_of(m)
	var payer: Fighter = m.wizard(0).f
	var cfg: Dictionary = Tuning.value(Pairs.table()[id].tuning)
	var space_left := DPCapacity.summon_space(room,payer)
	var first := id.begins_with("chaos+")
	var mind := id in FW_EYES
	var pool_: Array
	if mind:
		var stock := not FWMind.Stock.nearest(room.court,payer.torso.global_position,false).is_empty()
		var legal := FWMind.pool(room.table(),form,first,stock,space_left,FWMind.can_pay(payer))
		var known: Array = FWMind.viewed(room,foe,cfg.reach_m).keys() if first else FWMind.history(room,foe)
		pool_ = FWMind.narrow(legal,known,first)
	else:
		pool_ = FWTone.pool(room.table(),form,first,true,space_left)
	if FW_CARDS[id] not in pool_:
		return -1
	for seed_: int in range(1,55001):
		var pick := FWMind.draw(pool_,cfg,room.serial+1,seed_,first) if mind else FWTone.draw(pool_,cfg,room.serial+1,seed_,first)
		if pick.get("id")==FW_CARDS[id] and (id!="sound+chaos" or pick.hint!=pick.id):
			return seed_
	return -1


func _fw_stage(id: String,foe: Fighter,live: Dictionary,feet: Vector3) -> void:
	check(_dd_unarmored(),"unarmored before draw "+id+" "+String(live.take))
	live.dp_windows = {}
	_fw_face = Vector3.INF
	live.fw_track = {}
	live.fw_chair_events = {}
	if id=="animation+sound":
		_dp_watch_gate(foe,live,id)
	if id=="gravity+sound":
		live.drop_frames = 0
	if live.take=="cross":
		live.mid = feet+Vector3.LEFT*(1.62 if id=="gravity+sound" else (3.19 if id=="animation+sound" else 2.61))
		if id=="fire+nature":
			live.mid = feet+Vector3.LEFT*1.78
			_fw_pace = 1.0
	elif id in FW_EYES:
		live.aim_arm = foe.head
	var goal: Vector3 = live.mid if live.take=="cross" else feet
	var where := Vector3.INF
	if id in FW_CHAIR:
		where = feet+Vector3(-3.38,0,-1.02)
		if id=="animation+psychic" or id=="psychic+animation" and live.take=="close":
			where = m.wizard(0).f.torso.global_position.slide(UP)+Vector3(1.16,0,-0.79)
		if live.take=="cross" and id=="psychic+animation":
			where = feet+Vector3(-4.21,0,-0.87)
		_fw_face = where+UP*0.36
	elif id=="sound+animation":
		where = goal+Vector3(-0.38,0,-0.70)
	elif id=="animation+sound":
		where = m.wizard(0).f.torso.global_position.slide(UP)+Vector3(0.73,0,-1.06)
	if where.is_finite():
		live.fw_stock = _dp_stock(where,false)
		live.fw_place = where
		check(live.fw_stock>0,"fw real supported bench "+id)
	if id in FW_CARDS:
		var form := "beam" if live.take=="ray" else ("wall" if live.take=="cross" else "bolt")
		live.fw_seed = _fw_seed(id,foe,form)
		check(live.fw_seed>0,"fw native roll "+id)
		if live.fw_seed>0:
			m.opts["seed"] = live.fw_seed


func _fw_native(id: String,c: Node,live: Dictionary) -> Node:
	if id not in FW_CARDS:
		return c
	var child := _dd_channel(id,c)
	if not is_instance_valid(child):
		return null
	var t: Dictionary = c.ticket
	var mind := id in FW_EYES
	var first := id.begins_with("chaos+")
	var key := FWMind.TICKET if mind else FWTone.TICKET
	var rec: Dictionary = c.spec.get_meta(key,{})
	if rec.is_empty() and c.ev.stroke!=null:
		rec = c.ev.stroke.get_meta(key,{})
	if rec.is_empty() or rec!=t or t.tickets.size()!=1 or t.price.total<=0.0 or t.count!=t.deck.size():
		return null
	if t.payer!=c.source.get_instance_id() or t.seed!=live.fw_seed or t.seed!=c.home.room.seed_of() or t.serial!=live.wanted or t.origin!=id:
		return null
	var order: String = t.tickets[0].order
	if t.tickets[0].id!=FW_CARDS[id] or c.roll_ids!=[order] or c.told.get("paid_orders")!=1 or c.told.get("orders")!=[order] or c.told.get("rolled")!=order:
		return null
	if not live.has("fw_actor") and not (FWMind.valid(c,t,first) if mind else FWTone.valid(c,t,first)):
		return null
	if order!=child.spec.subject+"+"+child.spec.payload or child.spec.form!=c.spec.form or child.get_instance_id()!=live.get("fw_actor",child.get_instance_id()):
		return null
	live.fw_actor = child.get_instance_id()
	live.fw_card = order
	return child


func _fw_held(c: Node,live: Dictionary) -> bool:
	if not is_instance_valid(c) or c.retired or c.get_instance_id()!=live.owner or c.cast_id!=live.wanted or c.source!=m.wizard(0).f or c.ev!=live.receipt:
		return false
	if c.spec.form!="beam" or not c.ev.held_fn.is_valid() or not c.ev.held_fn.call():
		return false
	if live.aq=="fire+nature":
		return not c.whip.is_empty() and not c.lash_trace.is_empty()
	if live.aq in FW_CARDS:
		return _au_held(c,live)
	return c.held>0.0


func _fw_tick(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	# Last Crash has a real silent flight before a real held child stream.
	# Never count the flight as visible or as a fighter contact.
	var hidden: bool = id=="chaos+sound" and c.approaching and not c.retired and c.front.is_finite() and c.ev.held_fn.is_valid() and c.ev.held_fn.call()
	if id=="chaos+sound" and not c.approaching and not c.retired and c.get_instance_id()==live.owner and c.cast_id==live.wanted and c.source==m.wizard(0).f:
		if c.ev==live.receipt and c.ev.held_fn.is_valid() and c.ev.held_fn.call() and c.told.get("late",Vector3.INF)==c.front and c.front.is_finite():
			var channel := _dd_channel(id,c)
			if not live.has("fw_transfer") and is_instance_valid(channel) and not channel.retired and channel.spec.form=="beam" and channel.held==0.0 and channel.ev.held_fn.is_valid() and channel.ev.held_fn.call():
				live.fw_transfer = Engine.get_physics_frames()
				hidden = true
	if hidden or _fw_held(c,live):
		live.hold.ticks += 1
		live.hold.seconds = c.age
		if not hidden and not _film_stream(c).is_empty() and _ap_contact(c,foe):
			live.hold.contacts += 1
	elif live.hold.released and _film_stream(c).is_empty():
		var body := _dd_channel(id,c) if id in FW_CARDS else c
		if is_instance_valid(body) and (body.whip.is_empty() if id=="fire+nature" else body.held<0.0):
			live.hold.stopped = true


func _fw_roll(id: String,c: Node,live: Dictionary) -> void:
	if c.cast_id!=live.wanted or c.source!=m.wizard(0).f or c.ev!=live.receipt or c.ev.mana_after>=c.ev.mana_before:
		return
	live.fw_paid = true
	if id=="chaos+sound" and c.approaching:
		live.fw_trace = c.front.is_finite() and c.stop.is_finite() and c.told.has("veil") and not c.heard
		return
	var body := _fw_native(id,c,live)
	if is_instance_valid(body):
		_fw_launch(id,body,live)


func _fw_launch(id: String,c: Node,live: Dictionary) -> void:
	if live.take=="ray":
		var top: Node = live.actor
		if _ap_jet(top,live):
			live.launched = true
			if not live.has("fw_connected"):
				live.fw_connected = true
				c.tree_exiting.connect(func() -> void:
					if live.hold.released and (c.whip.is_empty() if id=="fire+nature" else c.held<0.0) and _film_stream(c).is_empty():
						live.hold.stopped = true)
	elif live.take=="cross":
		var wait := 0.0
		if id=="gravity+sound":
			wait = Tuning.f("combo.gravity_drop_delay_s")
		elif id not in FW_EYES and id not in ["animation+psychic","fire+nature"]:
			wait = float(c.cfg.get("arm_s",0.0))
		live.alarm = wait
		live.xy_timing.alarm = wait
		if id in FW_EYES:
			live.launched = not c.pane.is_empty() and c.pane.at.is_finite() and c.pane.r>0.0
		elif id in FW_PRESS:
			live.launched = not c.sites.is_empty() and c.sites[0].at.is_finite()
		elif id in FW_PETS:
			live.launched = c.center.is_finite() and not c.pets.is_empty()
		elif id=="animation+psychic":
			live.launched = c.awake and not c.walkers.is_empty()
		elif id=="animation+sound":
			live.launched = is_instance_valid(c.gate) and c.gate.is_inside_tree() and c.told.has("barricade")
		elif id=="fire+nature":
			live.launched = c.spec.form=="wall" and not c.posts.is_empty() and not c.fuse.is_empty() and c.roots.pos.size()>0
		else:
			live.launched = not c.marks.is_empty() and c.marks[0].at.is_finite()
	elif id=="gravity+sound":
		live.launched = not c.marks.is_empty() and c.marks[0].at.is_finite() and c.marks[0].due>c.age
	elif id=="animation+psychic":
		live.launched = c.awake and not c.walkers.is_empty()
	elif id=="animation+sound":
		live.launched = c.prop.get("id")==live.fw_stock and not c.wake.is_empty() and c.wake.from.is_equal_approx(c.ev.tip)
	elif id in FW_PRESS:
		live.launched = not c.fronts.is_empty() and c.fronts[0].at.is_finite()
	elif id=="beasts+fire":
		live.launched = not c.pets.is_empty() and c.told.has("appeared")
	elif id=="fire+nature":
		var fire_seed := _fw_fire_seed(c)
		if is_instance_valid(fire_seed):
			live.projectile = fire_seed
			live.launched = true
	else:
		live.launched = _vw_piece(c,live)


# Legacy Wildfire uses PairCast.throw_body directly. The active
# seed lives in the court's real solid-piece collection.
func _fw_fire_seed(c: Node) -> SolidPieces.Piece:
	for item: SolidPieces.Piece in m.court.solid.live():
		if item.in_flight() and item.cast==c.cast_id and item.caster==c.source and item.school=="fire" and item.get_meta(&"unique_pair",null)==c:
			return item
	return null


func _fw_front(id: String,c: Node) -> Vector3:
	if id=="chaos+sound" and c.approaching:
		return c.front
	var body := _dd_channel(id,c) if id in FW_CARDS else c
	if not is_instance_valid(body):
		return Vector3.INF
	if id in FW_PRESS and not body.fronts.is_empty():
		return body.fronts[0].at
	if id=="animation+psychic":
		for runner: Variant in body.walkers:
			if is_instance_valid(runner) and not runner.dead:
				return runner.global_position
	if id=="beasts+fire":
		for pet: Variant in body.pets:
			if is_instance_valid(pet) and not pet.dead:
				return pet.global_position
	if id=="fire+nature":
		var seed_body := _fw_fire_seed(c)
		if is_instance_valid(seed_body):
			return seed_body.pos
	return Vector3.INF


func _fw_furniture(id: String,body: Node,foe: Fighter,live: Dictionary) -> void:
	var track: Dictionary = live.fw_track
	if live.take=="cross" and id=="psychic+animation" and _vw_turn:
		return
	if id=="animation+psychic" and not track.has("turned") and body.age>=0.51 and track.has("still"):
		# A single genuine look away. No direct calls to the mover or fighter.
		track.turned = _frame
		_fw_face = foe.head.global_position+Vector3.RIGHT*3.5
		if live.take=="cross":
			_fur_backstep = true
	for tool: Variant in body.walkers:
		if not is_instance_valid(tool) or tool.dead or tool.origin_id!=live.fw_stock or tool.pilot!=body.source:
			continue
		if not track.has("woke"):
			track.woke = _frame
		if tool.frozen:
			if not live.has("fw_frozen"):
				live.fw_frozen = tool.global_position
			if not tool.global_position.is_equal_approx(live.fw_frozen):
				live.fw_drift = true
			if not track.has("still"):
				track.still = _frame
			track.last_still = _frame
		if not tool.frozen and not tool.launched and live.has("fw_frozen") and tool.global_position.distance_to(live.fw_frozen)>0.245 and not track.has("creep"):
			track.creep = _frame
		if tool.launched and not track.has("rush"):
			track.rush = _frame
		if tool.launched:
			live.fw_last_run = tool.global_position


func _fw_frame(id: String,c: Node,foe: Fighter,live: Dictionary) -> void:
	if not is_instance_valid(c):
		return
	if live.take=="ray" and live.get("observe_hold",true):
		_fw_tick(id,c,foe,live)
	if c.retired or not foe.alive:
		return
	var body := _fw_native(id,c,live)
	if not is_instance_valid(body):
		return
	if not live.launched and live.get("fw_paid",false):
		_fw_launch(id,body,live)
	if live.take=="cross" and live.launched and not live.has("clear") and not live.get("fw_rush",false):
		var go := 0.057 if id=="gravity+sound" else (0.42 if id=="animation+psychic" else (maxf(0.02,float(live.alarm)-0.22) if id in FW_PETS else maxf(0.79,float(live.alarm))))
		if id=="fire+nature":
			go = 1.49
		if body.age>=go:
			live.entry = true
			live.clear = live.hits.is_empty() and not live.has("first_pressure")
			if live.clear:
				_step_in_until = clock+roundi(HZ*(2.36 if id=="fire+nature" else 1.53))
	if id=="fire+nature" and live.take=="cross" and live.entry and clock<_step_in_until:
		# Approach the actual overhanging root, then brake. No override
		# of position, velocity, collision, ignition, limb or accepted hit.
		var target: Vector3 = live.mid
		var best := 0.85
		for point: Vector3 in body.roots.pos:
			var away := absf(point.z-foe.torso.global_position.z)
			if away<best and absf(point.x-live.mid.x)<0.85 and point.y<0.18:
				best = away
				target = point
		_fw_pace = clampf((foe.torso.global_position.x-target.x)*1.44,-0.35,1.0)
		if not live.hits.is_empty():
			_step_in_until = clock
	if id in FW_EYES and _vw_turn and live.entry and float(live.before.x)-foe.torso.global_position.x>0.45:
		_vw_turn = false
	if id in FW_CHAIR:
		_fw_furniture(id,body,foe,live)
	if id=="animation+sound" and live.take in ["wide","close"] and not live.has("projectile") and not body.thrown.is_empty():
		live.fw_prop_shot = _vw_piece(body,live) and body._owns_prop(live.projectile)
	if id=="alchemy+sound" and not live.hits.is_empty() and not live.has("fw_jog") and live.notes.has("fitted"):
		live.fw_jog = clock
		_step_in_until = clock+roundi(HZ*0.26)
	if live.hits.is_empty() or not live.launched:
		return
	var touch: Dictionary = live.hits.front()
	if not _dp_clean(touch,foe):
		return
	var limb: VoxelPart = touch.limb
	if limb.missing or limb.severed or not limb.global_position.is_finite():
		return
	var proof := _fw_response(id,c,body,foe,limb,live)
	if proof.is_empty():
		return
	if id in FW_CARDS:
		proof.card = live.fw_card
		proof.draw_seed = live.fw_seed
		proof.rolled_actor = live.fw_actor
	proof.part = String(limb.part_name)
	live.effect_name = FW_EFFECTS[id]
	live.proof = proof
	live.focus_ap = limb.global_position
	if id in FW_CHAIR:
		live.focus_ap = live.notes.chair_landed.at
	live.response = true


func _fw_contacts(id: String,foe: Fighter,live: Dictionary,contacts: Array) -> int:
	if not check(_dd_unarmored(),"unarmored after contact "+id+" "+String(live.take)):
		return -1
	var n: Dictionary = live.notes
	var count: int = live.hits.size()
	if count<1 or contacts.size()!=count or not live.get("fw_paid",false):
		return -1
	if id=="animation+sound" and live.take in ["wide","close"] and not live.get("fw_prop_shot",false):
		return -1
	if id in FW_CARDS and (not live.has("fw_actor") or n.get("rolled")!=live.get("fw_card","") or n.get("paid_orders")!=1):
		return -1
	for i: int in count:
		var hit: Dictionary = live.hits[i]
		if not _dp_clean(hit,foe):
			return -1
		var h: HitEvent = hit.event
		var part: VoxelPart = hit.limb
		if h.get_meta(&"pair","")!=id or h.caster_id!=m.wizard(0).f.slot or not h.point.is_finite() or h.momentum()<=0.0:
			return -1
		contacts[i].school = h.school
		contacts[i].kind = h.kind
		if not live.dp_windows.has(h):
			return -1
		var win: Dictionary = live.dp_windows[h]
		if win.limb!=part or not win.has("landed") or win.queued.tick>win.landed.tick:
			return -1
		contacts[i].samples = {"queued":win.queued,"landed":win.landed,"end":_dp_vitals(foe,part)}
		if id in FW_CARDS and h.get_meta(&"rolled_actor",0)!=live.fw_actor:
			return -1
		if h.has_meta(&"origin_piece"):
			contacts[i].piece = h.get_meta(&"origin_piece")
		if h.has_meta(&"instrument"):
			contacts[i].material = h.get_meta(&"instrument")
	return count


func _fw_stool(id: String,actor: Node,live: Dictionary,foe: Fighter) -> Dictionary:
	var n: Dictionary = live.notes
	var q: Dictionary = n.get("chair_landed",{})
	var track: Dictionary = live.fw_track
	var events: Dictionary = live.fw_chair_events
	if q.is_empty() or q.piece!=live.fw_stock or q.piece!=events.get("woke") or q.piece!=events.get("board") or q.pilot!=actor.source.slot:
		return {}
	if not track.has("woke") or not track.has("rush") or not live.has("fw_last_run") or not n.has("rush"):
		return {}
	var stalk := id=="animation+psychic"
	var dir: Vector3 = q.shove
	var run: Vector3 = q.axis
	var sideways := absf(dir.dot(run.cross(UP)))
	if stalk!=q.stalk or not dir.is_normalized() or not run.is_normalized() or dir.dot(run)<=0.0:
		return {}
	if stalk:
		if n.get("quarry")!=foe.get_instance_id() or events.get("caught")!=q.piece or events.get("crept")!=q.piece or live.get("fw_drift",false):
			return {}
		if not track.has("creep") or not track.has("still") or not track.has("turned") or track.last_still-track.still<3:
			return {}
		if track.creep<=track.last_still or track.rush<track.creep or sideways<0.50 or absf(dir.y)>0.01:
			return {}
	else:
		if n.get("caught_eye")!=foe.get_instance_id() or n.get("brow")!=foe.head or dir.y<=0.45 or sideways>0.01:
			return {}
	for sample: Dictionary in live.hits:
		var h: HitEvent = sample.event
		if not _dp_clean(sample,foe) or h.school!="animation" or h.get_meta(&"origin_piece",0)!=q.piece or h.part!=q.limb or h.part!=String(sample.limb.part_name):
			continue
		if not q.at.is_equal_approx(h.point):
			return {}
		if not track.has("impact"):
			track.impact = _frame
		return {"reaction":"sidestep" if stalk else "scoop","piece":q.piece,"lift":dir.y,"side":sideways,"limb":h.part,"at":[h.point.x,h.point.y,h.point.z],"frames":track.duplicate(),"events":events.duplicate()}
	return {}


func _fw_response(id: String,c: Node,body: Node,foe: Fighter,p: VoxelPart,live: Dictionary) -> Dictionary:
	var n: Dictionary = live.notes
	var uid := foe.get_instance_id()
	if id in FW_CHAIR:
		return _fw_stool(id,c,live,foe)
	if id in ["sound+chaos","chaos+sound"]:
		if not c.heard or c.sounded<1 or n.get("voice")!=FW_CARDS[id] or not n.has("true_cue") or n.get("tone",0.0)<=0.0:
			return {}
		if id=="chaos+sound" and (not n.has("late") or not n.has("veil") or c.approaching or c.walked<=0.0 or not live.get("fw_trace",false)):
			return {}
		if id=="sound+chaos" and c.ticket.tickets[0].hint==n.voice:
			return {}
	match id:
		"psychic+chaos":
			var head: Dictionary = body.heads.get(uid,{})
			if p==foe.head and n.get("bowed")==p and head.get("p")==p and head.f==foe and head.kg>0.0 and head.cam==m.inputs[1].cam and foe.get_meta(&"ord_heavy_brow",null)==body:
				return {"reaction":"bow","kg":head.kg}
		"chaos+psychic":
			if n.get("reversed")==foe and body.held_eyes.get(uid)==foe and DPMind.owns(body,foe):
				return {"reaction":"reverse","known":c.ticket.tickets[0].known.size()}
		"sound+gravity","sound+chaos":
			var balance: Dictionary = body.balances.get(uid,{})
			if balance.is_empty() or balance.f!=foe or balance.weight.is_empty() or foe.get_meta(&"ord_double_beat",null)!=body:
				return {}
			for cell: Dictionary in balance.weight:
				if not is_instance_valid(cell.p) or cell.p.fighter!=foe or not is_equal_approx(cell.p.gravity_scale,cell.last):
					continue
				var k := float(cell.last)/float(cell.base)
				if not balance.up and n.get("deep")==uid and k>1.0:
					live.fw_deep = k
				if balance.up and live.has("fw_deep") and k<1.0 and n.get("light",0.0)>0.0:
					var beat := {"reaction":"pop","heavy":live.fw_deep,"light":k,"lift":n.light}
					if id=="sound+chaos":
						beat.pitch = n.tone
						beat.hint = c.ticket.tickets[0].hint
					return beat
		"gravity+sound":
			if n.get("rung")==uid and n.has("landed") and body.struck.has(uid):
				return {"reaction":"ring","bedrock":n.has("bedrock")}
		"sound+alchemy":
			var listener: Dictionary = body.listeners.get(uid,{})
			if listener.get("f")==foe and listener.until>body.age and n.has("rang") and listener.at.is_equal_approx(n.rang):
				return {"reaction":"reveal","life":listener.until-body.age}
		"alchemy+sound":
			for bell: Dictionary in body.bells:
				if bell.a.p==p and bell.a.f==foe and bell.a.cell.is_empty() and bell.revealed and bell.dim>body.age and n.get("fitted")==p and n.has("chime") and body._whole(bell):
					return {"reaction":"chime","sleeve":String(p.part_name),"life":bell.dim-body.age}
		"sound+animation":
			if n.get("hopping")!=live.fw_stock or n.get("hop")!=live.fw_stock or not body.spent.has(live.fw_stock):
				return {}
			var toe: Dictionary = n.get("dance_contact",{})
			if not toe.is_empty() and toe.piece==live.fw_stock:
				for sample: Dictionary in live.hits:
					if _dp_clean(sample,foe) and sample.event.get_meta(&"origin_piece",0)==toe.piece and sample.event.point.is_equal_approx(toe.at) and String(sample.limb.part_name)==toe.limb:
						return {"reaction":"trip","piece":toe.piece,"toe":toe.limb}
			if n.get("pressure")==uid and not n.has("dance_contact"):
				for dancer: Variant in body.dancers:
					if is_instance_valid(dancer) and not dancer.dead and dancer.piece.id==live.fw_stock and dancer.global_position.y-dancer.anchor.y>0.061:
						return {"reaction":"hop","piece":live.fw_stock,"height":dancer.global_position.y-dancer.anchor.y}
		"animation+sound":
			if n.get("material")!="boom" or n.get("source_kind")!="wood" or not n.has("boom") or not n.boom.is_finite() or body.prop.get("id")!=live.fw_stock:
				return {}
			for sample: Dictionary in live.hits:
				if _dp_clean(sample,foe) and sample.event.get_meta(&"origin_piece",0)==live.fw_stock and sample.event.get_meta(&"instrument","")=="boom" and not body.marks.is_empty():
					return {"reaction":"boom","piece":live.fw_stock,"radius":body.marks.back().r}
		"chaos+sound":
			if n.get("silenced")==uid and RuneTrap.has_status(foe,"silenced"):
				return {"reaction":"silence","travel":c.walked,"pitch":n.tone}
		"beasts+fire","fire+beasts":
			if n.get("appeared",0)<=0 or n.get("landed_on")==null or not n.has("bite") or n.bite!=n.landed_on or n.get("mass",0.0)<=0.0:
				return {}
			for sample: Dictionary in live.hits:
				if _dp_clean(sample,foe) and sample.limb==n.landed_on and sample.event.kind=="cut":
					return {"reaction":"newt" if id=="beasts+fire" else "hound","pet":n.appeared,"jaw":String(n.landed_on.part_name),"kg":n.mass,"burn":n.get("burned")==n.landed_on and body.singed.has(uid),"trail":n.has("trail")}
		"fire+nature":
			if live.take in ["wide","close"] and n.has("opened") and n.get("gripped")==foe and live.get("fw_seed_grip",false) and n.has("fire_arrived"):
				return {"reaction":"seed","grip":true}
			if live.take=="cross" and n.has("licked") and n.get("hot_foot")==p.part_name and n.get("pressure")==uid and body.singed.has(uid) and body.roots.burning>0:
				var foot_burn: HitEvent = live.hits.front().event
				if foot_burn.school=="fire" and foot_burn.kind=="burn" and foot_burn.get_meta(&"bone_safe",false):
					return {"reaction":"hot_foot","embers":body.roots.burning,"foot":String(p.part_name)}
			if n.get("contact")!=p or n.get("pressure")!=uid or body.roots.burning<=0:
				return {}
			if live.take=="ray" and body.latched==foe and n.get("gripped")==foe and not body.whip.is_empty() and body.whip.grip:
				return {"reaction":"lash","embers":body.roots.burning}
			if live.take in ["close","cross"] and n.has("crown") and n.crown.is_finite():
				return {"reaction":"crown","embers":body.roots.burning}
	return {}

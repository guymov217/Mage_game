class_name Body
extends RefCounted
## The gladiator's body between fights in the campaign (physician.js, extended): the limbs he
## has lost, what replaced them, every wound the fights left in him (open for the physician to close,
## then healed over into a scar: a mark on the skin at the heart of the blow and, if it was a hard
## one, a tiny dent: VoxelPart.scar_core), and his eyes. It is read off his fighter after every round, the physician
## sees to it for a price, and a new campaign (or a fall back to the checkpoint) starts him whole.
## Plain data, so it is saved as it is and sent over the network to the host in co-op.

## What each prosthetic replaces, and what it costs.
const PROSTHETICS := {
	"peg": {"name": "Peg leg", "parts": ["shinL", "shinR"], "price": 40,
		"desc": "A wooden shin, strapped on below the knee. Does not bleed. You walk again, slower, and a peg is never a foot."},
	"hook": {"name": "Hook hand", "parts": ["forearmL", "forearmR"], "price": 40,
		"desc": "An iron hook in place of the hand. It cannot hold a weapon, but it rips."},
	"blade": {"name": "Blade arm", "parts": ["forearmL", "forearmR"], "price": 75,
		"desc": "A blade riveted to the stump. It can never be dropped or knocked away, and it is clumsy: the arm swings it slower and less surely than a hand would."},
	"glassEye": {"name": "Glass eye", "parts": ["eyeL", "eyeR"], "price": 50,
		"desc": "A fine Egyptian glass eye. Nobody can say how, but the world on that side comes back, most of it."},
}
## How well a replaced part works (1 for a whole one): walking on a peg, swinging a fixed blade.
const PROSTHETIC_FN := {"peg": 0.6, "hook": 0.75, "blade": 0.7}
## What the smith does to a prosthetic, as he hones a blade (user: upgrade the prosthesis at the
## smith like a weapon): each step a closer fit and better iron, the limb working a tenth nearer
## to a whole one (a blade arm's blade keener too), and it shows: bronze fittings, then polished
## iron. `pro_up` in the body: part -> steps taken.
const PRO_STEPS := [
	{"label": "Refit and rivet", "desc": "Vulcanus refits it to the stump and rivets it in bronze: it works a tenth better than the physician's. A blade arm's blade is honed keener."},
	{"label": "A master's work", "desc": "Remade in hammered, polished iron by Vulcanus's own hand: it works a fifth better than the physician's, nearly as a limb of your own. A blade arm's blade keener still."},
]
const PRO_STEP_FN := 0.1
## What each step costs, against the price of the prosthetic itself.
const PRO_STEP_PRICE := [0.7, 1.4]
## The rare medicine (the worst hurt part of him made whole): half the elixir's price, so both
## follow the pay.
const MEDICINE_BOUTS := 0.75
const MEDICINE_MIN := 20
## The physician's dearest bottle: it gives back all a campaign took (limbs, eyes, a brain hurt, old wounds).
## It costs what a bout and a half at this point of the campaign pays (ELIXIR_BOUTS): within
## reach of a man who saves a little, early on as late (user: a full heal cost a fortune).
const ELIXIR_BOUTS := 1.5
const ELIXIR_MIN := 35

## What winning the bout at `stage` pays one man (its stage pay and its round, as Match pays them).
static func bout_pay(stage: int, crowd := false) -> int:
	var st := Data.stage(maxi(1, stage), 1, 0, crowd)
	return Match.paid(float(st.get("stagePay", 30))) + Match.paid(float(st.get("roundPay", 10)))

## What it paid before the raise (Match.PAY_RAISE): the pay the physician's prices are counted in,
## kept as they were.
static func price_unit(stage: int) -> int:
	var st := Data.stage(maxi(1, stage), 1, 0, false)
	return int(round(float(st.get("stagePay", 30)) * Match.PAY_SCALE)) + int(round(float(st.get("roundPay", 10)) * Match.PAY_SCALE))

static func elixir_price(stage: int) -> int:
	return maxi(ELIXIR_MIN, roundi(ELIXIR_BOUTS * price_unit(stage)))

static func medicine_price(stage: int) -> int:
	return maxi(MEDICINE_MIN, roundi(MEDICINE_BOUTS * price_unit(stage)))
## Broken bones carried out of a fight (`fractures`): a limb's by its part name, 1 cracked, 2
## broken through under the skin, 3 broken out through it; "skull" the same; "ribs" how many;
## "pelvis" 1. They stay as they are, a broken limb no use, until the physician sets them (no
## elixir needed: a bone knits, a hand does not grow back). What setting costs, in bouts' pay.
const SET_BOUTS := {1: 0.2, 2: 0.4, 3: 0.6}
const SET_MIN := {1: 6, 2: 12, 3: 20}
## Everything his own hands can do (every bone set, every fresh wound stitched) in one go, for
## less than the lot one at a time (user: badly hurt, there were piles of things to buy).
const ALL_DISCOUNT := 0.7

static func treat_all_price(body: Dictionary, stage: int) -> int:
	var b := sanitize(body)
	var sum := 0
	for k in b.fractures:
		sum += set_price(k, int(b.fractures[k]), stage)
	if not b.fresh.is_empty():
		sum += stitch_price(b)
	sum += stone_price(stage) * b.stone.size()
	return roundi(sum * ALL_DISCOUNT)

## How many things "Treat everything" takes care of.
static func treat_all_count(body: Dictionary) -> int:
	var b := sanitize(body)
	return b.fractures.size() + b.stone.size() + (1 if not b.fresh.is_empty() else 0)

## A limb turned to stone (Stone: the Basilisk's gaze) stays so, a limb no use, until the physician wakes it: a bath of brine and rue and a
## week of patient tapping, no elixir needed. A limb costs about what a bone broken through out of the skin does, a little more.
const STONE_BOUTS := 0.8
const STONE_MIN := 24
static func stone_price(stage: int) -> int:
	return maxi(STONE_MIN, roundi(STONE_BOUTS * price_unit(stage)))

## What a limb of stone is called ("Left arm" a part's own label; a leg has no label of its own, a thigh and a shin).
static func stone_label(group: String) -> String:
	match group:
		"armL": return Loc.lower(Loc.t("Left arm"))
		"armR": return Loc.lower(Loc.t("Right arm"))
		"legL": return Loc.lower(Loc.t("Left leg"))
		"legR": return Loc.lower(Loc.t("Right leg"))
	return group
const RIB_BOUTS := 0.12
const BONES := {"skull": "skull", "ribs": "ribs", "pelvis": "pelvis"}

static func set_price(key: String, lv: int, stage: int) -> int:
	if key == "ribs":
		return maxi(6 * lv, roundi(RIB_BOUTS * lv * price_unit(stage)))
	if key == "pelvis":
		lv = 2
	lv = clampi(lv, 1, 3)
	var k := 1.5 if key == "skull" else 1.0
	return maxi(roundi(SET_MIN[lv] * k), roundi(SET_BOUTS[lv] * k * price_unit(stage)))

static func bone_label(key: String) -> String:
	return Loc.lower(String(BONES[key])) if BONES.has(key) else label(key)

## What is wrong with a bone, in a few words.
static func break_words(key: String, lv: int) -> String:
	if key == "ribs":
		return Loc.t("%d broken ribs" if lv > 1 else "%d broken rib") % lv
	if key == "pelvis":
		return Loc.t("a cracked pelvis")
	return Loc.t(["", "a cracked %s", "a broken %s", "an open break of the %s"][clampi(lv, 1, 3)]) % bone_label(key)

## Fewer voxels than this taken from him in a fight, all told, are a scratch: it heals over by itself,
## nothing is left open and there is nothing to stitch (a wound of a dozen is the first to leave even
## a tiny dent: VoxelPart.DENT_FROM).
const STITCH_MIN := 12

## The most of a part's voxels an old wound may leave missing for good.
const SCAR_CAP := {"head": 0.18, "torso": 0.25}
const SCAR_CAP_LIMB := 0.3

## A brain hurt in a fight (`brain`: how much of it, torn and bruised together, 0 to 0.9: Fighter.organ_health) is carried into the next, a ringing that does not clear, till the Elixir gives it back
## (no needle or splint mends a brain). Less than this much of it heals by itself, as a scratch does.
const BRAIN_KEEP := 0.2

static func empty() -> Dictionary:
	return {"missing": [], "prosthetics": {}, "scars": {}, "eyes": {}, "fights": 0, "fresh": {}, "fractures": {}, "pro_up": {}, "brain": 0.0, "stone": {}}

## How much of his brain a body has lost to the fights (0: none, or too little to keep).
static func brain_hurt(body: Dictionary) -> float:
	var v = body.get("brain", 0.0)
	var f := float(v) if (v is int or v is float) and is_finite(float(v)) else 0.0
	return f if f >= BRAIN_KEEP else 0.0

## The steps the smith has taken on the prosthetic of `part` (0: as the physician fitted it).
static func pro_level(body: Dictionary, part: String) -> int:
	var up = body.get("pro_up", {})
	return clampi(int(up.get(part, 0)), 0, PRO_STEPS.size()) if up is Dictionary else 0

## How well a prosthetic of `kind` works after `level` of the smith's steps (1: a whole limb).
static func pro_fn(kind: String, level: int) -> float:
	return minf(0.95, float(PROSTHETIC_FN.get(kind, 0.7)) + PRO_STEP_FN * clampi(level, 0, PRO_STEPS.size()))

## What the smith's next step on a prosthetic of `kind` costs, at `level` now.
static func pro_step_price(kind: String, level: int) -> int:
	if level < 0 or level >= PRO_STEPS.size() or not PROSTHETICS.has(kind):
		return 0
	return int(round(float(PROSTHETICS[kind].price) * float(PRO_STEP_PRICE[level])))

## The prosthetics the smith can work on: part -> kind (not a glass eye).
static func smith_prosthetics(body: Dictionary) -> Dictionary:
	var out := {}
	var pro = body.get("prosthetics", {})
	if pro is Dictionary:
		for k in pro:
			if not String(k).begins_with("eye"):
				out[String(k)] = String(pro[k])
	return out

## The smith's next step on the prosthetic of `part`: {body, cost}, or {error}.
static func upgrade_prosthetic(body: Dictionary, part: String) -> Dictionary:
	var b := sanitize(body)
	var kind: String = smith_prosthetics(b).get(part, "")
	if kind == "":
		return {"error": "There is no prosthetic there"}
	var lv := pro_level(b, part)
	if lv >= PRO_STEPS.size():
		return {"error": "Nothing finer can be made"}
	var cost := pro_step_price(kind, lv)
	b.pro_up[part] = lv + 1
	return {"body": sanitize(b), "cost": cost}

static func part_names() -> Array:
	return Data.body_parts.map(func(d): return String(d.name))

static func voxel_count(name: String) -> int:
	for d in Data.body_parts:
		if d.name == name:
			return d.voxels.size()
	return 0

## A body from a save or from the wire: only real parts, sane indices, nothing contradictory.
static func sanitize(raw) -> Dictionary:
	var b := empty()
	if not (raw is Dictionary):
		return b
	var names := part_names()
	for n in raw.get("missing", []) if raw.get("missing") is Array else []:
		if names.has(str(n)) and str(n) != "torso" and str(n) != "head" and not b.missing.has(str(n)):
			b.missing.append(str(n))
	var pro = raw.get("prosthetics", {})
	if pro is Dictionary:
		for k in pro:
			var kind := str(pro[k])
			if PROSTHETICS.has(kind) and PROSTHETICS[kind].parts.has(str(k)):
				b.prosthetics[str(k)] = kind
	var sc = raw.get("scars", {})
	if sc is Dictionary:
		for k in sc:
			var n := str(k)
			if not names.has(n) or not (sc[k] is Array):
				continue
			var total := voxel_count(n)
			var cap := int(total * float(SCAR_CAP.get(n, SCAR_CAP_LIMB)))
			var seen := {}
			var list := []
			for i in sc[k]:
				var ii := int(i) if (i is int or i is float) and is_finite(float(i)) else -1
				if ii >= 0 and ii < total and not seen.has(ii) and list.size() < cap:
					seen[ii] = true
					list.append(ii)
			if not list.is_empty():
				b.scars[n] = list
	var ey = raw.get("eyes", {})
	if ey is Dictionary:
		for s in ["L", "R"]:
			var v := str(ey.get(s, ""))
			if v == "lost" or v == "glass":
				b.eyes[s] = v
	var nf = raw.get("fights", 0)
	b.fights = maxi(0, int(nf) if (nf is int or nf is float) and is_finite(float(nf)) else 0)
	# The smith's steps on a prosthetic, only on one he has, never past the last.
	var pu = raw.get("pro_up", {})
	if pu is Dictionary:
		for k in pu:
			var key := str(k)
			var v = pu[k]
			if b.prosthetics.has(key) and not key.begins_with("eye") and (v is int or v is float) and is_finite(float(v)):
				var lv := clampi(int(v), 0, PRO_STEPS.size())
				if lv > 0:
					b.pro_up[key] = lv
	var fx = raw.get("fractures", {})
	if fx is Dictionary:
		for k in fx:
			var key := str(k)
			var lv := int(fx[k]) if (fx[k] is int or fx[k] is float) else 0
			if key == "ribs":
				lv = clampi(lv, 0, 12)
			elif key == "pelvis":
				lv = clampi(lv, 0, 1)
			elif key == "skull" or (names.has(key) and key != "torso" and key != "head"):
				lv = clampi(lv, 0, 3)
			else:
				lv = 0
			if lv > 0:
				b.fractures[key] = lv
	var br = raw.get("brain", 0.0)
	if (br is int or br is float) and is_finite(float(br)) and float(br) >= BRAIN_KEEP:
		b.brain = snappedf(minf(0.9, float(br)), 0.01)
	# Limbs left stone (Stone.LIMBS: never the trunk or the head: a man all stone is a statue, and no statue is carried out of a bout).
	var stn = raw.get("stone", {})
	if stn is Dictionary:
		for k in stn:
			if Stone.LIMBS.has(str(k)):
				b.stone[str(k)] = 1
	# A part replaced is not missing; a part missing has no scar, and nor does what hangs off it.
	for k in b.prosthetics.keys():
		if k.begins_with("eye"):
			continue
		b.missing.erase(k)
	for n in b.missing:
		b.scars.erase(n)
		for c in children_of(n):
			b.scars.erase(c)
	for k in b.prosthetics:
		b.scars.erase(k)
		b.fractures.erase(k)
	for n in b.missing:
		b.fractures.erase(n)
		for c in children_of(n):
			b.fractures.erase(c)
	# A limb that is gone, or that a prosthetic took the place of, is no limb of stone.
	for g in b.stone.keys():
		var flesh := false
		for n in Stone.GROUPS[g]:
			if not b.missing.has(n) and not b.prosthetics.has(n):
				flesh = true
		if not flesh:
			b.stone.erase(g)
	# The wounds of the last fight, still open: a part of its scars the physician can still close.
	var fr = raw.get("fresh", {})
	if fr is Dictionary:
		for k in fr:
			var n := str(k)
			if b.scars.has(n) and fr[k] is Array:
				var have := {}
				for i in b.scars[n]:
					have[int(i)] = true
				var keep := []
				for i in fr[k]:
					if (i is int or i is float) and have.has(int(i)) and not keep.has(int(i)):
						keep.append(int(i))
				if not keep.is_empty():
					b.fresh[n] = keep
	return b

## Every part hanging off `name` (a lost thigh takes the shin with it).
static func children_of(name: String) -> Array:
	var out := []
	var stack := [name]
	while not stack.is_empty():
		var n: String = stack.pop_back()
		for d in Data.body_parts:
			if d.parent == n:
				out.append(String(d.name))
				stack.append(String(d.name))
	return out

## The eye cells on the face of a human head (character.js: coarse cells (1,3) and (3,3) on the
## front): the fine voxels of each. R is the low-x one, the right side of the body.
static func eye_voxels(head: VoxelPart, side: String) -> Array:
	var res := int(Data.body_res)
	var out := []
	if side == "C":
		# The Cyclops' one great eye, in the middle of his brow (MonsterLook.paint_face: fine voxels x 3..6, y 5..8 of the front): his two man's eyes are closed over with skin.
		for i in head.fx.size():
			if head.fx[i] >= 3 and head.fx[i] <= 6 and head.fy[i] >= 5 and head.fy[i] <= 8 and int(head.fz[i] / res) == head.dims.z - 1:
				out.append(i)
		return out
	var ix := 1 if side == "R" else 3
	for i in head.fx.size():
		if int(head.fx[i] / res) == ix and int(head.fy[i] / res) == 3 and int(head.fz[i] / res) == head.dims.z - 1:
			out.append(i)
	return out

## What a fight left on him, read off his fighter.
static func snapshot(f) -> Dictionary:
	var snap := {"lost": [], "holes": {}, "eyes_lost": []}
	for p in f.parts:
		var n := String(p.part_name)
		if n == "torso" or n == "head":
			continue
		if p.severed and not p.missing:
			snap.lost.append(n)
	for p in f.parts:
		if p.severed or p.missing or p.prosthetic != "" or p.stone:
			continue   # (what a limb of stone lost is grit, not a wound: it is whole when it is woken)
		var dead := []
		for i in p.fx.size():
			if p.alive[i] == 0:
				dead.append(i)
		if not dead.is_empty():
			snap.holes[String(p.part_name)] = dead
	var fr := {}
	for p in f.parts:
		var n := String(p.part_name)
		if n != "torso" and n != "head" and not p.severed and not p.missing and p.prosthetic == "" and p.fracture > 0:
			if p.fracture == 1 and f.has_method("sturdy_arm") and f.sturdy_arm(p):
				continue   # (a hairline crack in a player's arm mends of itself: only a break needs the physician)
			fr[n] = int(p.fracture)
	if int(f.get("skull_fracture")) > 0 and not f.head.severed:
		fr["skull"] = int(f.skull_fracture)
	if int(f.ribs_broken) > 0:
		fr["ribs"] = int(f.ribs_broken)
	if float(f.pelvis_f) < 1.0:
		fr["pelvis"] = 1
	snap["fractures"] = fr
	if not f.head.severed:
		for s in ["L", "R"]:
			var ev := eye_voxels(f.head, s)
			var gone := ev.filter(func(i): return f.head.alive[i] == 0).size()
			if not ev.is_empty() and gone * 2 > ev.size():
				snap.eyes_lost.append(s)
	# The brain, torn and bruised: as much of it as is hurt (what he carried into the fight is in it).
	if f.has_method("organ_health") and not f.head.severed:
		snap["brain"] = snappedf(1.0 - float(f.organ_health(Anatomy.BRAIN)), 0.01)
	# The limbs still stone on him (what the Basilisk's gaze left; no statue is carried out of a bout).
	var stn := []
	for g in Stone.state_of(f):
		if Stone.LIMBS.has(g):
			stn.append(g)
	snap["stone"] = stn
	return snap

## Fold a snapshot into the body. Returns {body, news: [...], doctor: bool}: `doctor` when he
## lost a hand, a foot, a whole limb or an eye this time, and should be taken to the physician.
static func merge(body: Dictionary, snap: Dictionary) -> Dictionary:
	var b := sanitize(body)
	var news := []
	var doctor := false
	for n in snap.get("lost", []):
		if b.missing.has(n):
			continue
		var had: String = b.prosthetics.get(n, "")
		b.prosthetics.erase(n)
		# Only the top of what came off counts: the shin went with the thigh.
		var parent := ""
		for d in Data.body_parts:
			if d.name == n:
				parent = str(d.parent) if d.parent != null else ""
		if not snap.lost.has(parent):
			news.append((Loc.t("lost the %s") % label(n)) if had == "" else (Loc.t("the %s was knocked off") % Loc.lower(String(PROSTHETICS[had].name))))
			doctor = doctor or n.begins_with("forearm") or n.begins_with("upperArm") or n.begins_with("shin") or n.begins_with("thigh")
		b.missing.append(n)
	# Last fight's wounds left unstitched have healed over into scars for good; this fight's
	# are fresh, for the physician to close.
	b.fresh = {}
	for n in snap.get("holes", {}):
		if b.missing.has(n):
			continue
		var old: Array = b.scars.get(n, [])
		var had := old.size()
		var seen := {}
		for i in old:
			seen[i] = true
		var new_ones := []
		for i in snap.holes[n]:
			if not seen.has(i):
				old.append(i)
				new_ones.append(i)
				seen[i] = true
		b.scars[n] = old
		if not new_ones.is_empty():
			b.fresh[n] = new_ones
		if old.size() > had:
			news.append(Loc.t("a new scar on the %s") % label(n))
	var fresh_total := 0
	for n in b.fresh:
		fresh_total += (b.fresh[n] as Array).size()
	if fresh_total < STITCH_MIN:
		b.fresh = {}   # (a scratch heals by itself)
	for s in snap.get("eyes_lost", []):
		if not b.eyes.has(s):
			b.eyes[s] = "lost"
			news.append(Loc.t("lost the right eye" if s == "R" else "lost the left eye"))
			doctor = true
	var fr: Dictionary = snap.get("fractures", {})
	for k in fr:
		var lv := int(fr[k])
		var had := int(b.fractures.get(k, 0))
		if lv > had and not b.missing.has(k):
			b.fractures[k] = lv
			news.append(break_words(k, lv))
			# Broken through (a limb, the skull driven in, ribs in the lung's way): to the physician.
			doctor = doctor or (k != "ribs" and lv >= 2) or (k == "ribs" and lv >= 3)
	# A limb turned to stone and left so (the Basilisk's gaze): carried into the next bout, a limb no use, till the physician wakes it.
	for g in snap.get("stone", []):
		if Stone.LIMBS.has(str(g)) and not b.stone.has(str(g)):
			b.stone[str(g)] = 1
			news.append(Loc.t("the %s turned to stone") % stone_label(str(g)))
			doctor = true
	# A brain hurt in the fight (torn or bruised): carried into the next as a ringing that does not clear, till the Elixir; no needle or splint mends it.
	var hurt := float(snap.get("brain", 0.0))
	if hurt >= BRAIN_KEEP:
		if hurt > brain_hurt(b) + 0.05:
			news.append(Loc.t("a damaged brain"))
			doctor = true
		b.brain = maxf(float(b.get("brain", 0.0)), hurt)
	b.fights = int(b.fights) + 1
	return {"body": sanitize(b), "news": news, "doctor": doctor}

static func label(n: String) -> String:
	for d in Data.body_parts:
		if d.name == n:
			return Loc.lower(String(d.label))
	return n

## One line about the state of him.
static func summary(body: Dictionary) -> String:
	var b := sanitize(body)
	var bits := []
	for n in b.missing:
		var parent := ""
		for d in Data.body_parts:
			if d.name == n:
				parent = str(d.parent) if d.parent != null else ""
		if not b.missing.has(parent):
			bits.append(Loc.t("no %s") % label(n))
	for k in b.prosthetics:
		bits.append(Loc.lower(String(PROSTHETICS[b.prosthetics[k]].name)))
	for s in b.eyes:
		bits.append(Loc.t(("glass right eye" if s == "R" else "glass left eye") if b.eyes[s] == "glass" else ("blind in the right eye" if s == "R" else "blind in the left eye")))
	for k in b.fractures:
		bits.append(break_words(k, int(b.fractures[k])))
	for g in b.stone:
		bits.append(Loc.t("a stone %s") % stone_label(g))
	if brain_hurt(b) > 0.0:
		bits.append(Loc.t("a damaged brain"))
	if not b.scars.is_empty():
		bits.append(Loc.t("%d scarred parts" if b.scars.size() > 1 else "%d scarred part") % b.scars.size())
	return " · ".join(bits) if not bits.is_empty() else Loc.t("whole")

## The rare medicine is in stock on some stages only (the same for everyone on that stage).
static func medicine_in_stock(stage: int) -> bool:
	return (stage * 7 + 3) % 4 == 0

## The broken bones that are a part's own (the keys of `fractures`): the skull in the head, the
## ribs and the pelvis in the torso, a limb's own.
static func bones_of(part: String) -> Array:
	if part == "head":
		return ["skull"]
	return ["ribs", "pelvis"] if part == "torso" else [part]

## The scarred part of him worst hurt, which the rare medicine is for: the one with the largest
## share of itself gone (by the count alone it was always the torso, the largest of him, with a
## forearm half gone beside it), a broken bone in it counted. Only a part hurt in truth, a bone
## broken in it under its scar, is one: an old wound alone is a mark on his skin and a tiny dent, no
## hurt, and the physician does not offer a cure for it (user: he offered to heal what the man did
## not need). "" when there is no such part.
static func worst_wound(body: Dictionary) -> String:
	var b := sanitize(body)
	var worst := ""
	var most := -1.0
	for n in b.scars:
		var broken := 0.0
		for k in bones_of(n):
			broken += 0.2 * minf(3.0, float(b.fractures.get(k, 0)))
		if broken <= 0.0:
			continue
		var hurt := float((b.scars[n] as Array).size()) / maxf(1.0, voxel_count(n)) + broken
		if hurt > most:
			most = hurt
			worst = n
	return worst

## True when an old wound of `was` (a scar, not one of the last fight's wounds still fresh) is
## closed in `now`: the rare medicine or the Elixir, not the physician's needle.
static func old_wound_closed(was: Dictionary, now: Dictionary) -> bool:
	var a := sanitize(was)
	var b := sanitize(now)
	for n in a.scars:
		var fresh := {}
		for i in a.fresh.get(n, []):
			fresh[int(i)] = true
		var kept := {}
		for i in b.scars.get(n, []):
			kept[int(i)] = true
		for i in a.scars[n]:
			if not kept.has(int(i)) and not fresh.has(int(i)):
				return true
	return false

## What the physician can do for this body: [{id, name, desc, price, part}].
static func offers(body: Dictionary, stage: int) -> Array:
	var b := sanitize(body)
	var out := []
	if treat_all_count(b) >= 2:
		out.append({"id": "heal:all", "name": "Treat everything", "desc": "Every broken bone set and splinted, every fresh wound cleaned and stitched, all at once: whole by the next bout, and cheaper than one at a time.", "price": treat_all_price(b, stage)})
	for kind in ["peg", "hook", "blade"]:
		for n in PROSTHETICS[kind].parts:
			var parent := ""
			for d in Data.body_parts:
				if d.name == n:
					parent = str(d.parent)
			if b.missing.has(n) and not b.missing.has(parent):
				out.append({"id": "%s:%s" % [kind, n], "name": "%s (%s)" % [Loc.t(String(PROSTHETICS[kind].name)), label(n)], "desc": PROSTHETICS[kind].desc, "price": PROSTHETICS[kind].price})
	for s in ["R", "L"]:
		if b.eyes.get(s, "") == "lost":
			out.append({"id": "glassEye:%s" % s, "name": Loc.t("Glass eye (right)" if s == "R" else "Glass eye (left)"), "desc": PROSTHETICS.glassEye.desc, "price": PROSTHETICS.glassEye.price})
	# Broken bones set and splinted (an open break cleaned and sewn over it too): they knit by the
	# next bout. No elixir needed.
	for k in b.fractures:
		var lv := int(b.fractures[k])
		var what := Loc.t("Set the %s") % bone_label(k)
		var desc := "The bone pulled straight, set and splinted: it knits by the next bout. Left alone it stays broken, and the limb no use."
		if k == "ribs":
			what = "Bind the ribs"
			desc = "The broken ribs bound tight: you breathe freely again by the next bout. Left alone, every breath is short."
		elif k == "skull":
			what = "Mend the skull"
			desc = "The cracked bone lifted and bound, the head kept still: the ringing and the blurring stop. Left alone, every knock to the head goes straight to the brain."
		elif k == "pelvis":
			what = "Bind the pelvis"
			desc = "The hips bound tight in linen: the legs bear you again. Left alone, they buckle."
		elif lv == 1:
			what = Loc.t("Splint the cracked %s") % bone_label(k)
			desc = "The crack splinted until it holds: whole again by the next bout. Left alone it stays weak, and a lesser blow breaks it through."
		elif lv == 3:
			desc = "The bone that came out through the skin cleaned, pushed back, set and the wound sewn over it: it knits by the next bout. Left alone it stays broken, and the limb no use."
		out.append({"id": "set:%s" % k, "name": what, "desc": desc, "price": set_price(k, lv, stage)})
	# A limb turned to stone: woken at the physician's (no elixir needed), or left stone, and no use.
	for g in b.stone:
		out.append({"id": "unstone:%s" % g, "name": Loc.t("Wake the %s") % stone_label(g), "desc": "The grey flesh bathed in brine and rue and tapped free of its stone with a small hammer, a stroke at a time: the limb is a limb again by the next bout. Left alone it stays stone, and the limb no use.", "price": stone_price(stage)})
	var fresh_n := 0
	for n in b.fresh:
		fresh_n += b.fresh[n].size()
	if fresh_n > 0:
		out.append({"id": "stitch:all", "name": "Stitch and dress your wounds", "desc": "The cuts and the crushed flesh of your last fight, cleaned, stitched and bound: they heal without a mark. Left alone, they scar over for good.", "price": stitch_price(b)})
	var worst := worst_wound(b)
	if worst != "" and medicine_in_stock(stage):
		# The part it is for is in its name (user: bought for a broken arm, and nothing happened:
		# it was for another part of him, and said so only when pointed at).
		out.append({"id": "medicine:%s" % worst, "name": "%s (%s)" % [Loc.t("Rare medicine"), label(worst)], "desc": Loc.t("A jar of something black from the East. The physician has one today. It makes the worst hurt part of you (the %s) whole again, flesh and bone, as if it had never been hurt.") % label(worst), "price": medicine_price(stage)})
	# The magic one: everything the campaign took, given back at once. For what the needle and the
	# splints cannot give back (a limb, an eye, a part of him replaced, a brain hurt), not for old scars: they are a
	# mark on his skin, and no reason to pay a fortune.
	if not b.missing.is_empty() or not b.prosthetics.is_empty() or not b.eyes.is_empty() or brain_hurt(b) > 0.0 or not b.stone.is_empty():
		out.append({"id": "elixir:all", "name": "Elixir of Asclepius", "desc": "A small blue bottle, sealed with the god's serpent. One swallow and the body grows back as it was before the arena: lost hands and legs, a blind eye, every old wound. It costs a fortune, and it is worth it.", "price": elixir_price(stage)})
	return out

## Apply a treatment by its offer id. Returns the new body (unchanged if it does not apply).
static func apply(body: Dictionary, id: String) -> Dictionary:
	var b := sanitize(body)
	var bits := id.split(":")
	if bits.size() != 2:
		return b
	var kind := bits[0]
	var n := bits[1]
	match kind:
		"peg", "hook", "blade":
			if PROSTHETICS[kind].parts.has(n) and b.missing.has(n):
				b.missing.erase(n)
				b.prosthetics[n] = kind
		"glassEye":
			if b.eyes.get(n, "") == "lost":
				b.eyes[n] = "glass"
		"medicine":
			# The part whole again, flesh and bone (it closed the scar and left the arm broken).
			b.scars.erase(n)
			for k in bones_of(n):
				b.fractures.erase(k)
		"set":
			b.fractures.erase(n)
		"unstone":
			b.stone.erase(n)
		"heal":
			b.fractures = {}
			b.stone = {}
			b = apply(b, "stitch:all")
		"elixir":
			var fights: int = int(b.get("fights", 0))
			b = empty()
			b.fights = fights
		"stitch":
			# (The wounds close and heal over into scars: a mark on the skin, no dent. They are no longer
			# fresh: nothing of the man is open.)
			b.fresh = {}
	return sanitize(b)

## What stitching the fresh wounds costs: a little for a scratch, more for a man cut to ribbons.
static func stitch_price(b: Dictionary) -> int:
	var n := 0
	for p in b.get("fresh", {}):
		n += (b.fresh[p] as Array).size()
	return clampi(10 + n / 10, 10, 90)

static func price_of(id: String, body := {}, stage := 1) -> int:
	var kind := id.split(":")[0]
	if kind == "heal":
		return treat_all_price(body, stage)
	if kind == "stitch":
		return stitch_price(sanitize(body))
	if kind == "medicine":
		return medicine_price(stage)
	if kind == "elixir":
		return elixir_price(stage)
	if kind == "unstone":
		return stone_price(stage)
	if kind == "set":
		var key := id.split(":")[1] if id.split(":").size() > 1 else ""
		return set_price(key, int(sanitize(body).fractures.get(key, 1)), stage)
	return int(PROSTHETICS.get(kind, {}).get("price", 0))

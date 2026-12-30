extends RefCounted
## Unpublished bulk materials get local values. Never rewrite project
## materials or a wardrobe resource when rolling a few cells.
const SPECIAL := {
	"glass":[0.016,0.52,Color("aff2e9")],"mirror":[0.018,0.64,Color("eef3ff")],
	"charcoal":[0.004,0.13,Color("352e42")],"hollow":[0.001,0.043,Color("8c95b8")],
	"rust":[0.009,0.17,Color("b95127")],"pyrite":[0.033,0.38,Color("f1b235")],
	"quicksilver":[0.065,0.22,Color("b2c0ef")]}
const GLASS := ["glass","mirror","sapphire","rust","hollow","pyrite"]
const FLAMMABLE := ["wood","leather","feather","charcoal","explosive"]
const METAL := ["gold","iron","bronze","steel","magnet","quicksilver","lead"]


static func material(id: String) -> Dictionary:
	var local: Array = SPECIAL.get(id,[])
	var data := Data.material(id)
	var rgb := int(data.get("color",0x99ceaf))
	var tint := Color8((rgb>>16)&255,(rgb>>8)&255,rgb&255) if local.is_empty() else Color(local[2])
	return {"name":id,"mass":float(data.get("mass",0.012)) if local.is_empty() else float(local[0]),
		"hard":float(data.get("hardness",0.25)) if local.is_empty() else float(local[1]),"tint":tint,
		"breaks":id in GLASS,"burns":id in FLAMMABLE,"metal":id in METAL}


static func swatch(local: Vector3,stride: float) -> Vector3i:
	var size := maxf(0.012,stride*Tuning.i("combo.patchwork.cell_vox"))
	return Vector3i((local/size).floor())


static func draw(key: Vector3i,cast: int,seed_value: int) -> Dictionary:
	var pool: Dictionary = Tuning.value("combo.chaos.alchemy_blocks")
	var schools := pool.keys()
	schools.sort()
	var die := VfxSeed.rng(cast,"quilt.%d.%d.%d"%[key.x,key.y,key.z],seed_value)
	var id: String = schools[die.randi_range(0,schools.size()-1)]
	return material(pool[id])

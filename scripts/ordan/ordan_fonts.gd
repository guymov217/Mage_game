class_name OrdanFonts
extends RefCounted
## The faces Ordan writes with in the world (docs/DESIGN.md "שפות ותרגום": "גופן שתומך בכל השפות, כולל סינית, יפנית,
## קוריאנית ותאית"). As in Wrecksmith, the reading face is Alegreya Sans (art/fonts, OFL: Latin, Cyrillic, Turkish); what
## it lacks comes from fallbacks named here, the player's own language's face first (so Japanese reads in a Japanese face,
## not a Chinese one, where the Han characters are shared): the system's CJK and Thai faces on Windows, macOS and Linux,
## and then the engine's own system fallback. Shipping should bundle Noto Sans CJK and Noto Sans Thai here (OFL).

const BODY_BOLD := "res://art/fonts/AlegreyaSans-Bold.ttf"
const SC := ["Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "Source Han Sans SC", "WenQuanYi Zen Hei", "Droid Sans Fallback"]
const TC := ["Microsoft JhengHei", "PingFang TC", "Noto Sans CJK TC", "Source Han Sans TC", "WenQuanYi Zen Hei", "Droid Sans Fallback"]
const JP := ["Yu Gothic", "Meiryo", "Hiragino Sans", "Hiragino Kaku Gothic ProN", "Noto Sans CJK JP", "Source Han Sans JP",
	"IPAGothic", "TakaoGothic", "VL Gothic", "WenQuanYi Zen Hei"]
const KR := ["Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", "Source Han Sans KR", "NanumGothic", "UnDotum",
	"WenQuanYi Zen Hei"]
const TH := ["Leelawadee UI", "Leelawadee", "Tahoma", "Thonburi", "Noto Sans Thai", "Loma", "Garuda", "Tlwg Typo", "FreeSerif"]

static var _cache: Dictionary = {}


## The face for a spell's name in language `code` (default: the player's): bold Alegreya Sans, then the CJK face of the
## language (or of Simplified Chinese), the other CJK faces, and a Thai face.
static func name_font(code: String = "") -> Font:
	var c := code if code != "" else SpellNames.current_code()
	if _cache.has(c):
		return _cache[c]
	var v := FontVariation.new()
	var base: Font = load(BODY_BOLD) as Font if ResourceLoader.exists(BODY_BOLD) else null
	if base == null:
		var ff := FontFile.new()
		if ff.load_dynamic_font(BODY_BOLD) == OK:
			base = ff
	v.base_font = base if base != null else ThemeDB.fallback_font
	var order: Array = [SC, TC, JP, KR]
	match c:
		"zh_TW":
			order = [TC, SC, JP, KR]
		"ja":
			order = [JP, SC, TC, KR]
		"ko":
			order = [KR, SC, TC, JP]
	var fb: Array[Font] = []
	for names: Array in order:
		fb.append(_system(names))
	fb.append(_system(TH))
	v.fallbacks = fb
	_cache[c] = v
	return v


static func _system(names: Array) -> SystemFont:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(names)
	sf.font_weight = 700
	sf.allow_system_fallback = true
	return sf


## Whether `font` (with its fallbacks) has a glyph for every character of `text` (spaces and punctuation included).
static func covers(font: Font, text: String) -> bool:
	for i in text.length():
		var ch := text.unicode_at(i)
		if ch == 0x20:
			continue
		if not _has(font, ch):
			return false
	return true


static func _has(font: Font, ch: int) -> bool:
	var f := font
	if f is FontVariation and (f as FontVariation).base_font != null and (f as FontVariation).base_font.has_char(ch):
		return true
	if f.has_char(ch):
		return true
	for sub: Font in f.fallbacks:
		if _has(sub, ch):
			return true
	return false

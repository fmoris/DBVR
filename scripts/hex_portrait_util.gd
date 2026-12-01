class_name HexPortraitUtil
extends Object
## Fuente única de rutas de retrato hexagonal Zenkai (Squad 1A + Squad 2 HUD).

const ZENKAI_UI_DIR: String = "res://assets/ui_zenkai/"


static func resolve_path(char_name: String, form_name: String = "") -> String:
	var cn: String = char_name.to_lower()
	var fn: String = form_name.to_lower()
	if "vegeta" in cn:
		if "ego" in fn or "ue" in fn:
			return ZENKAI_UI_DIR + "hex_vegeta_ue.png"
		if "ssb" in fn or "blue" in fn:
			return ZENKAI_UI_DIR + "hex_vegeta_ssb.png"
		if "super" in fn or "ssj2" in fn or "majin" in fn:
			return ZENKAI_UI_DIR + "hex_vegeta_super.png"
		if "ssj" in fn:
			return ZENKAI_UI_DIR + "hex_vegeta_ssj.png"
		return ZENKAI_UI_DIR + "hex_vegeta_base.png"
	if "ssb" in fn or "blue" in fn or "ui" in fn or "instinct" in fn:
		return ZENKAI_UI_DIR + "hex_goku_ssb.png"
	if "ssj3" in fn:
		return ZENKAI_UI_DIR + "hex_goku_ssj3.png"
	if "ssg" in fn or "god" in fn:
		return ZENKAI_UI_DIR + "hex_goku_ssg.png"
	if "ssj" in fn:
		return ZENKAI_UI_DIR + "hex_goku_ssj.png"
	return ZENKAI_UI_DIR + "hex_goku_base.png"

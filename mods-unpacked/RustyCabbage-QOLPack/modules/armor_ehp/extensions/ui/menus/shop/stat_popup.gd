extends "res://ui/menus/shop/stat_popup.gd"

# armor_ehp: the Armor and Dodge stat popup texts end with "(N EHP)", effective
# HP, the damage Max HP soaks up on average with the Armor and Dodge (rules in
# ehp_math.gd). Both popups show the same figure.

const EHP_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const EHP_MATH := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/armor_ehp/ehp_math.gd")


func display_stat(button: Node, title: String, value: int, player_index: int) -> void:
	.display_stat(button, title, value, player_index)
	if not EHP_SWITCHES.qsw_on("armor_ehp"):
		return
	var hsh: int = Keys.generate_hash(title.to_lower())
	var line := ""
	if hsh == Keys.stat_armor_hash:
		line = ehp_text(value, player_index)
	elif hsh == Keys.stat_dodge_hash:
		line = ehp_dodge_text(value, player_index)
	if line != "":
		_description.text += " " + line


# "" when the player is unknown or Max HP is not the health pool.
static func ehp_text(armor: int, player_index: int) -> String:
	return ehp_format(EHP_MATH.ehp(armor, player_index))


# The same figure from the Dodge popup's value, at the current Armor.
static func ehp_dodge_text(dodge: int, player_index: int) -> String:
	if player_index < 0 or player_index >= RunData.players_data.size():
		return ""
	var armor: int = int(Utils.get_stat(Keys.stat_armor_hash, player_index))
	# The popup gets the stat as an int: use the exact current Dodge when it is
	# that stat, so the Armor popup's figure matches.
	var exact: float = Utils.get_stat(Keys.stat_dodge_hash, player_index)
	var value: float = exact if int(exact) == dodge else float(dodge)
	return ehp_format(EHP_MATH.ehp(armor, player_index, value))


static func ehp_format(value: float) -> String:
	var figure: String = EHP_MATH.figure_text(value)
	return "(" + figure + ")" if figure != "" else ""

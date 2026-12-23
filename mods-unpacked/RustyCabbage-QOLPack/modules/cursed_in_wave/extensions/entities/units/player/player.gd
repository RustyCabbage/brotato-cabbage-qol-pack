extends "res://entities/units/player/player.gd"

# cursed_in_wave: during a wave a cursed weapon held by a player is drawn with
# the game's purple curse outline (Utils.CURSE_COLOR). With the game's own
# weapon highlighting on, the tier ring stays innermost and the curse ring goes
# outside it. Cursed turrets, landmines and dart traps already get the curse
# outline from the game, so structures are left alone.
# The extension is on player.gd, which builds each weapon (add_weapon) and
# re-applies weapon highlighting when the setting changes, rather than on
# weapon.gd, whose class the WeaponService autoload references at boot.
# Follows the switch at once: the player listens for switch changes
# (shared/switches.gd) and runs the game's weapon highlighting again, which
# draws the outlines afresh and, with the switch on, adds the curse ring.

const CIW_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")


func add_weapon(weapon: WeaponData, pos: int) -> void:
	.add_weapon(weapon, pos)
	CIW_SWITCHES.qsw_listen(self)
	if not CIW_SWITCHES.qsw_on("cursed_in_wave"):
		return
	if not current_weapons.empty():
		ciw_outline(current_weapons[current_weapons.size() - 1])


func update_weapon_highlighting() -> void:
	.update_weapon_highlighting()
	if not CIW_SWITCHES.qsw_on("cursed_in_wave"):
		return
	for weapon in current_weapons:
		ciw_outline(weapon)


func ciw_qsw_changed() -> void:
	if dead or not is_inside_tree():
		return
	update_weapon_highlighting()


func ciw_outline(weapon) -> void:
	if not is_instance_valid(weapon) or not weapon.is_cursed:
		return
	var base = weapon.outline_shader_mat
	var sprite = weapon.sprite
	if base == null or not is_instance_valid(sprite) or sprite.texture == null:
		return
	var colours := []
	if weapon.tier > 0 and ProgressData.settings.get("weapon_highlighting", false):
		colours.append(ItemService.get_color_from_tier(weapon.tier))
	colours.append(Utils.CURSE_COLOR)
	# A copy, so the shared material of the weapon scene keeps its own colours.
	var mat: ShaderMaterial = base.duplicate()
	for i in range(4):
		mat.set_shader_param("outline_color_%d" % i, colours[i] if i < colours.size() else Color.transparent)
	mat.set_shader_param("texture_size", sprite.texture.get_size())
	mat.set_shader_param("alpha", 1.0)
	mat.set_shader_param("desaturation", 0.0)
	sprite.material = mat

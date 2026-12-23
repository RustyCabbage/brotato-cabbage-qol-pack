extends HBoxContainer

# wave_damage_bonus's box beside a player's life bar (extensions/main.gd
# builds it): fades while a player stands in or near that HUD corner, with the
# corner's counter panels (shared/counter_fade.gd).

const WDB_FADE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/counter_fade.gd")

# The corner's container (LifeContainerP1 to P4), whose area counts as near.
var wdb_corner: Control = null


func _process(delta: float) -> void:
	if not is_instance_valid(wdb_corner):
		return
	modulate.a = WDB_FADE.wcf_alpha(self, modulate.a, delta, wdb_corner)

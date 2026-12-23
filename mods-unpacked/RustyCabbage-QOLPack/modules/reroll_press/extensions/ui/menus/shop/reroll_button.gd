extends "res://ui/menus/shop/reroll_button.gd"

# reroll_press ("Reroll on press"): a reroll key press (F, or the gamepad's
# info button, in the solo shop and on the end-of-wave cards; the pack's
# reroll keys on every screen, shared/reroll_hold.gd) rerolls at once,
# without the half-second hold the game's hold option asks for. The game's other held
# buttons (Recycle, Ban) keep its hold option. The game starts a held reroll
# with _load_button only when its hold option is on, so this is the one
# place to cut the hold.

const RRP_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")


func _load_button():
	if not rrp_cuts_hold():
		return ._load_button()
	# As the game's: a button with no fill bar is never pressed from here.
	var progressbar = get_node_or_null("progress_reroll")
	if progressbar == null:
		return null
	_is_loading = false
	progressbar.value = 0
	# As the game's _load_button ends a full hold.
	emit_signal("pressed")
	emit_signal("focus_exited")
	return null


func rrp_cuts_hold() -> bool:
	return RRP_SWITCHES.qsw_on("reroll_press")

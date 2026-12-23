extends Reference

# profile_lock_fix: the game marks a locked item by setting is_locked on the
# shared item itself (the Codex does, menu_codex.gd), and nothing clears it
# when another profile is loaded. An item unlocked there then keeps a padlock
# in the co-op owned items and weapons grids (end of wave, end of run; the
# other grids draw none), and a run saved with the mark keeps it. Owned and
# offered items are never locked, so the mark is cleared as a wave opens.


static func plf_clear() -> void:
	for list in [ItemService.items, ItemService.weapons]:
		for element in list:
			element.is_locked = false
	for player_data in RunData.players_data:
		for list in [player_data.items, player_data.weapons]:
			for element in list:
				element.is_locked = false

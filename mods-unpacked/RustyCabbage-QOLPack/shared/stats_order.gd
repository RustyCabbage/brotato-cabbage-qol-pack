extends Reference

# "Stats first" order of an inventory's item slots, shared by inventory_sort
# (co-op "stats" choice, shop and end of run), sort_stats_first (solo
# dropdown entry, shop, pause menu and end of run) and run_history (item
# slots of a saved run).
# Items whose tooltip tracks a figure during the run (the game's
# tracking_text: Damage dealt, Materials gained, HP healed...) come first,
# then the rest; inside each group highest tier first, then translated name.
# reverse inverts that whole order. As the game places them, characters, then
# tumours, stay pinned first and, with locked_last, locked items go last.
# Slots queued for deletion or with no item go after all of them.


static func qso_ordered(slots: Array, reverse: bool, locked_last: bool) -> Array:
	var characters := []
	var tumors := []
	var others := []
	var locked := []
	var rest := []
	for slot in slots:
		if not is_instance_valid(slot):
			continue
		var item = slot.get("item")
		if slot.is_queued_for_deletion() or item == null:
			rest.append(slot)
		elif item is CharacterData:
			characters.append(slot)
		elif item.my_id == "item_tumor":
			tumors.append(slot)
		elif locked_last and item.is_locked:
			locked.append(slot)
		else:
			others.append(slot)
	others.sort_custom(QsoSorter.new(), "qso_before")
	if reverse:
		others.invert()
	return characters + tumors + others + locked + rest


# entries: [[item data or null, payload], ...] (run_history's saved items).
# Same order as qso_ordered without a locked group: characters, tumours, the
# sorted rest (inverted with reverse), then entries whose data is unknown.
static func qso_ordered_data(entries: Array, reverse: bool) -> Array:
	var characters := []
	var tumors := []
	var others := []
	var rest := []
	for entry in entries:
		var item = entry[0]
		if not item is ItemParentData:
			rest.append(entry)
		elif item is CharacterData:
			characters.append(entry)
		elif item.my_id == "item_tumor":
			tumors.append(entry)
		else:
			others.append(entry)
	others.sort_custom(QsoSorter.new(), "qso_entry_before")
	if reverse:
		others.invert()
	return characters + tumors + others + rest


class QsoSorter:
	func qso_before(a, b) -> bool:
		return qso_items_before(a.get("item"), b.get("item"))

	func qso_entry_before(a, b) -> bool:
		return qso_items_before(a[0], b[0])

	func qso_items_before(item_a, item_b) -> bool:
		var tracked_a: bool = qso_tracks_item(item_a)
		var tracked_b: bool = qso_tracks_item(item_b)
		if tracked_a != tracked_b:
			return tracked_a
		if item_a.tier != item_b.tier:
			return item_a.tier > item_b.tier
		return TranslationServer.translate(item_a.name) < TranslationServer.translate(item_b.name)

	# ItemParentData.tracking_text is "[EMPTY]" when an item tracks nothing.
	func qso_tracks_item(item) -> bool:
		var text = item.get("tracking_text")
		return text != null and not str(text) in ["", "[EMPTY]"]

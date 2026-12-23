extends Reference

# income_payback: estimates for items that earn materials each wave, shown
# as one extra line in the item's description.
# - Harvesting (stat_harvesting) and Harvesting growth (harvesting_growth,
#   Crown): the end-of-wave payout is simulated wave by wave with and without
#   the item, from the player's current Harvesting, its gain modifier and
#   growth, as main.gd does (pay the stat, then grow it by ceil(stat x
#   growth %)). The difference is the item's share.
# - Piggy Bank (gain_pct_gold_start_wave): its percent of the materials the
#   player would have left after paying for it, at the start of each wave,
#   assuming that amount stays banked.
# - Fossils (Primal Dread): Harvesting "for every fossil item equipped" is a
#   linked stat, int(value x fossils / n), paid like the rest but not grown
#   into the stored stat. An offered fossil adds its own linked Harvesting at
#   the fossil count with it, plus what it adds to the player's other fossils'
#   linked Harvesting (fossil_math.gd), so Fossil Tooth earns too when the
#   player holds a Harvesting fossil.
# - Free rerolls (Dangerous Bunny, free_rerolls): one more free reroll in
#   every shop from this one to the last, each worth the reroll it replaces.
#   base_shop.gd hands the new rerolls out at once when the item is bought, so
#   this shop counts. Free rerolls never raise the price, so each one the
#   item adds replaces a paid reroll from the first price up (item_service.gd
#   get_reroll_price with n = 0, 1, ..., with the player's reroll price
#   effects), whatever free rerolls the player already holds. Every paid
#   reroll after it in a shop is one price step cheaper too, so this is the
#   least it saves. Only for an item that earns no income (Bunny earns none).
# Otherwise only plain effects (res://items/global/effect.gd) count.
# Payouts count from the next wave to the last wave whose materials reach a
# shop: the one before the last normal wave (nb_of_waves), since the run ends
# after it, or the last normal wave itself once the run is endless (Endless
# switch in the shop before it). In the shop before the last wave the line
# says no income is left; past the last normal wave there is no line.

# What the item is paid back against: its shop price, or the materials an
# item box would give for recycling it instead.
enum Cost { PRICE, RECYCLE, NONE }

const IPB_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const FOSSIL_MATH := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/fossil_synergy/fossil_math.gd")
const LINE_META := "ipb_line"
const EFFECT_SCRIPT := "res://items/global/effect.gd"
const PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
# The icon item descriptions put beside a materials price (CODEX_PRICE in
# item_parent_data.gd); material_ui.png is white and only tinted by its node.
const MATERIAL_ICON := "res://items/materials/harvesting_icon.png"


# Materials the item adds at each coming wave, one entry per wave from the
# next one to the last normal wave; empty when it earns nothing. `spent` is
# the materials paid for it, which a Piggy Bank no longer earns interest on.
static func get_gains(item, player_index: int, spent: int) -> Array:
	var gains := []
	if not earns(item, player_index):
		return gains
	var waves: int = last_paid_wave() - RunData.current_wave
	if waves <= 0:
		return gains
	var add_raw := 0.0
	var add_growth := 0.0
	var add_pct := 0.0
	for effect in item.effects:
		if not _is_plain(effect):
			continue
		if effect.key_hash == Keys.stat_harvesting_hash:
			add_raw += effect.value
		elif effect.key_hash == Keys.harvesting_growth_hash:
			add_growth += effect.value
		elif effect.key_hash == Keys.gain_pct_gold_start_wave_hash:
			add_pct += effect.value
	var add_linked: float = fossil_harvesting(item, player_index)
	var harvest := []
	if add_raw != 0.0 or add_growth != 0.0 or add_linked != 0.0:
		harvest = harvest_gains(player_index, add_raw, add_growth, waves, add_linked)
	var banked: int = get_banked(player_index, spent)
	var interest: int = int(banked * add_pct / 100.0) if add_pct > 0.0 else 0
	for i in waves:
		gains.append((harvest[i] if i < harvest.size() else 0) + interest)
	return gains


# The last wave whose income can still be spent in a shop.
static func last_paid_wave() -> int:
	return RunData.nb_of_waves if RunData.is_endless_run else RunData.nb_of_waves - 1


# True for an item with a plain income effect (Harvesting, Harvesting growth
# or Piggy Bank's interest), or a fossil that adds linked Harvesting for the
# player (pass player_index -1 to skip fossils).
static func earns(item, player_index: int = -1) -> bool:
	if item == null or not (item is ItemData) or item is WeaponData:
		return false
	if fossil_harvesting(item, player_index) != 0.0:
		return true
	for effect in item.effects:
		if (
			_is_plain(effect)
			and effect.value != 0
			and (
				effect.key_hash == Keys.stat_harvesting_hash
				or effect.key_hash == Keys.harvesting_growth_hash
				or effect.key_hash == Keys.gain_pct_gold_start_wave_hash
			)
		):
			return true
	return false


# Materials the player keeps after paying `price` (pass 0 when nothing is paid
# in materials).
static func get_banked(player_index: int, spent: int) -> int:
	return int(max(0, RunData.get_player_gold(player_index) - spent))


# Raw linked Harvesting the player gains once the offered item is bought:
# the item's own "for every fossil" Harvesting at the count with it, plus the
# rise in the other fossils' Harvesting from the extra fossil(s). 0 for an
# item the player already holds or that is no fossil.
static func fossil_harvesting(item, player_index: int) -> float:
	if not FOSSIL_MATH.is_player_valid(player_index) or item == null or not "effects" in item:
		return 0.0
	if FOSSIL_MATH.is_owned(item, player_index):
		return 0.0
	var total := 0.0
	for e in FOSSIL_MATH.own_links(item):
		if Keys.generate_hash(e.key) == Keys.stat_harvesting_hash:
			total += FOSSIL_MATH.own_bonus_after(e, item, player_index)
	for gain in FOSSIL_MATH.synergy(item, player_index):
		if gain[0] == "stat_harvesting":
			total += gain[1]
	return total


# add_linked is raw linked Harvesting: paid times the gain modifier, never
# grown into the stored stat (LinkedStats rebuilds it from the fossil count).
static func harvest_gains(player_index: int, add_raw: float, add_growth: float, waves: int, add_linked := 0.0) -> Array:
	var raw: float = RunData.get_player_effect(Keys.stat_harvesting_hash, player_index)
	var mult: float = RunData.get_stat_gain(Keys.stat_harvesting_hash, player_index)
	var extra: float = Utils.get_stat(Keys.stat_harvesting_hash, player_index) - raw * mult
	var growth: float = RunData.get_player_effect(Keys.harvesting_growth_hash, player_index)
	var without: Array = simulate(raw, mult, extra, growth, waves)
	var with_item: Array = simulate(raw + add_raw, mult, extra + add_linked * mult, growth + add_growth, waves)
	var out := []
	for i in waves:
		out.append(with_item[i] - without[i])
	return out


# Payout at the end of each of `waves` waves: main.gd manage_harvesting pays
# the stat (as an int), then _on_HarvestingTimer_timeout adds
# ceil(stat x growth %) to the stored value while the stat is positive.
static func simulate(raw: float, mult: float, extra: float, growth: float, waves: int) -> Array:
	var out := []
	for _i in waves:
		var stat: float = raw * mult + extra
		out.append(int(stat))
		if stat > 0.0:
			var grow: float = ceil(stat * (growth / 100.0))
			if grow > 0.0:
				raw += grow
	return out


# The line's text, or "" for an item that earns nothing. `price` is the cost
# in materials (ignored for Cost.NONE, such as a shop paid in HP). The amount
# is the income to the last wave minus that cost; break-even counts the
# income alone. An item that lowers income (negative Harvesting) shows only
# the materials lost, since its price buys its other effects.
static func get_text(item, player_index: int, price: int, cost: int = Cost.PRICE) -> String:
	var priced: bool = cost != Cost.NONE
	var spent: int = price if cost == Cost.PRICE else 0
	if not earns(item, player_index):
		var reroll: String = get_reroll_text(item, player_index, price, cost)
		return reroll if reroll != "" else get_discount_text(item, player_index, price, cost)
	var gains: Array = get_gains(item, player_index, spent)
	var lowers: bool = _lowers_income(item)
	var paid: int = price if priced and not lowers else 0
	if gains.empty():
		# Endless waves have no last wave to count to.
		if RunData.is_endless_run:
			return ""
		# Shop before the last wave: that wave's income reaches no shop.
		var none: String = (
			_signed(-paid)
			+ " "
			+ _icon()
			+ IPB_TXT.t("income_payback.no_shop_after_wave") % RunData.nb_of_waves
		)
		return PALETTE.qpl_wrap(PALETTE.QPL_INFO, none)
	var last: int = last_paid_wave()
	var total := 0
	var payback := -1
	for i in gains.size():
		total += gains[i]
		if payback < 0 and priced and price > 0 and total >= price:
			payback = RunData.current_wave + 1 + i
	# Net of the price paid (or the recycle value given up in an item box),
	# only for an item that earns: a loss is shown alone.
	var amount: String = _signed(total - paid) + " " + _icon() + IPB_TXT.t("income_payback.by_wave") % last
	var parts := [amount]
	if not lowers and total >= 0 and priced and price > 0:
		if cost == Cost.RECYCLE:
			parts.append(
				(
					IPB_TXT.t("income_payback.beats_recycling_wave") % payback
					if payback > 0
					else IPB_TXT.t("income_payback.never_beats_recycling")
				)
			)
		else:
			parts.append(
				(
					IPB_TXT.t("income_payback.payback_wave") % payback
					if payback > 0
					else IPB_TXT.t("income_payback.no_payback")
				)
			)
	var text: String = PoolStringArray(parts).join(", ")
	if _has_pct(item):
		text += IPB_TXT.t("income_payback.kept") % FIGURES.qfg_int(get_banked(player_index, spent))
	return PALETTE.qpl_wrap(PALETTE.QPL_INFO, text)


# Free rerolls the item adds in each shop (sum of its plain free_rerolls).
static func free_rerolls(item) -> int:
	if item == null or not (item is ItemData) or item is WeaponData:
		return 0
	var total := 0
	for effect in item.effects:
		if _is_plain(effect) and effect.key_hash == Keys.free_rerolls_hash:
			total += int(effect.value)
	return int(max(0, total))


# Materials the item's free rerolls save in each shop, one entry per shop
# from this wave's to the last one whose materials can still be spent
# (last_paid_wave); empty when it adds no free reroll or no shop is left.
static func get_reroll_savings(item, player_index: int) -> Array:
	var out := []
	var added: int = free_rerolls(item)
	if added <= 0:
		return out
	for wave in range(RunData.current_wave, last_paid_wave() + 1):
		var saved := 0
		for i in added:
			saved += int(ItemService.get_reroll_price(wave, i, player_index)[0])
		out.append(saved)
	return out


# The free-reroll line: `+N [icon] saved by Wave 19, payback: Wave 12 (1 free
# reroll/shop)`, net of the price like the income line; "" when the item adds
# no free reroll or no shop is left.
static func get_reroll_text(item, player_index: int, price: int, cost: int = Cost.PRICE) -> String:
	var savings: Array = get_reroll_savings(item, player_index)
	if savings.empty():
		return ""
	var priced: bool = cost != Cost.NONE and price > 0
	var paid: int = price if priced else 0
	var total := 0
	var payback := -1
	for i in savings.size():
		total += savings[i]
		if payback < 0 and priced and total >= price:
			payback = RunData.current_wave + i
	var parts := [_signed(total - paid) + " " + _icon() + IPB_TXT.t("income_payback.saved_by_wave") % last_paid_wave()]
	if priced:
		if cost == Cost.RECYCLE:
			parts.append(
				(
					IPB_TXT.t("income_payback.beats_recycling_wave") % payback
					if payback > 0
					else IPB_TXT.t("income_payback.never_beats_recycling")
				)
			)
		else:
			parts.append(
				(
					IPB_TXT.t("income_payback.payback_wave") % payback
					if payback > 0
					else IPB_TXT.t("income_payback.no_payback")
				)
			)
	var text: String = PoolStringArray(parts).join(", ")
	text += (
		(
			IPB_TXT.t("income_payback.free_reroll_shop_one")
			if free_rerolls(item) == 1
			else IPB_TXT.t("income_payback.free_reroll_shop")
		)
		% free_rerolls(item)
	)
	return PALETTE.qpl_wrap(PALETTE.QPL_INFO, text)


# The item's price discount in percent (Coupon: 5), 0 for none.
static func discount_pct(item) -> int:
	if item == null or not (item is ItemData) or item is WeaponData:
		return 0
	var total := 0
	for effect in item.effects:
		if _is_plain(effect) and effect.key_hash == Keys.items_price_hash:
			total += int(effect.value)
	return int(max(0, -total))


# Materials to spend in shops before the discount saves the price paid (or
# the recycle value given up in an item box), at the prices the player pays
# once holding the item; -1 when nothing is paid. The game credits each
# purchase with base value x discount (base_shop.gd on_shop_item_bought),
# and the player pays base value x (100 + items_price) / 100.
static func discount_spend(item, player_index: int, price: int) -> int:
	var pct: int = discount_pct(item)
	if pct <= 0 or price <= 0:
		return -1
	var after: int = int(RunData.get_player_effect(Keys.items_price_hash, player_index)) - pct
	var paid_pct: int = int(max(1, 100 + after))
	return int(ceil(float(price) * paid_pct / pct))


# The discount line: `Payback: 570 [icon] spent` (item box: `Beats
# recycling: ...`); "" for no discount or when nothing is paid.
static func get_discount_text(item, player_index: int, price: int, cost: int = Cost.PRICE) -> String:
	if cost == Cost.NONE:
		return ""
	var spend: int = discount_spend(item, player_index, price)
	if spend < 0:
		return ""
	var key: String = "income_payback.beats_recycling_spent" if cost == Cost.RECYCLE else "income_payback.payback_spent"
	var text: String = IPB_TXT.t(key) % (FIGURES.qfg_int(spend) + " " + _icon())
	return PALETTE.qpl_wrap(PALETTE.QPL_INFO, text)


# A signed amount in the player's positive or negative description colour.
static func _signed(value: int) -> String:
	var color: String = ProgressData.settings.color_positive if value >= 0 else ProgressData.settings.color_negative
	return PALETTE.qpl_wrap("#" + color, FIGURES.qfg_signed(FIGURES.qfg_int(value)))


# The materials icon, inline at the size item descriptions use for theirs.
static func _icon() -> String:
	return FIGURES.qfg_icon(MATERIAL_ICON)


# Adds, updates or removes the line at the end of the description's effects.
static func apply(description, player_index: int, price: int, cost: int = Cost.PRICE) -> void:
	if description == null or not is_instance_valid(description) or not description.has_method("get_effects"):
		return
	var effects = description.get_effects()
	if effects == null:
		return
	var line = get_line(description)
	var text := ""
	if description.item != null:
		text = get_text(description.item, player_index, price, cost)
	if text == "":
		if line != null:
			effects.remove_child(line)  # qol-own-node
			line.queue_free()
		return
	if line == null:
		line = description.effect_line.instance()
		line.set_meta(LINE_META, true)
		effects.add_child(line)
		line._display_special_text(text, null)
	elif line.text_descr.bbcode_text != text:
		line._display_special_text(text, null)
	effects.move_child(line, effects.get_child_count() - 1)
	effects.visible = true


static func get_line(description):
	if description == null or not is_instance_valid(description):
		return null
	var effects = description.get_effects()
	if effects == null:
		return null
	for child in effects.get_children():
		if child.has_meta(LINE_META) and not child.is_queued_for_deletion():
			return child
	return null


static func _has_pct(item) -> bool:
	for effect in item.effects:
		if _is_plain(effect) and effect.key_hash == Keys.gain_pct_gold_start_wave_hash and effect.value > 0:
			return true
	return false


# True for an item whose income effects add up to a loss (Blood Leech, Bat,
# Charcoal): its price buys its other effects, so the line leaves it out.
static func _lowers_income(item) -> bool:
	var sum := 0.0
	for effect in item.effects:
		if (
			_is_plain(effect)
			and (
				effect.key_hash == Keys.stat_harvesting_hash
				or effect.key_hash == Keys.harvesting_growth_hash
				or effect.key_hash == Keys.gain_pct_gold_start_wave_hash
			)
		):
			sum += effect.value
	return sum < 0.0


static func _is_plain(effect) -> bool:
	if effect == null or effect.get_script() == null or effect.get_script().resource_path != EFFECT_SCRIPT:
		return false
	return effect.storage_method == Effect.StorageMethod.SUM

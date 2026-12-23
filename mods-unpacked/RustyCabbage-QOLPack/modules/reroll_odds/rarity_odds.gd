extends Reference

# Chance of each rarity (0 Common, 1 Uncommon, 2 Rare, 3 Legendary) for one
# roll of ItemService.get_tier_from_wave, which picks the tier of every shop
# item and every level-up upgrade. The game draws one number r in [0, 1] and
# walks the tiers from Legendary down, taking the first whose chance is at
# least r. Tier i's chance is
#   min(base + max(0, (wave - 1 - min_wave) x bonus) x luck factor, max)
# with luck factor (1 + luck) for luck >= 0 and 1 / (1 + |luck|) below, luck
# in hundredths. So the roll lands on tier k or higher with the largest chance
# among tiers k and up, and on k exactly with that minus the same for k + 1.
# The tier table is passed in (ItemService._tiers_data in game) so checks can
# feed their own.

const RRO_TIER_COUNT := 4
const RRO_LEGENDARY := 3


func tier_chance(tier_data: Array, wave: int, luck: float) -> float:
	var min_wave: float = tier_data[ItemService.TierData.MIN_WAVE]
	var bonus: float = tier_data[ItemService.TierData.WAVE_BONUS_CHANCE]
	var wave_base: float = max(0.0, ((wave - 1) - min_wave) * bonus)
	var wave_chance := 0.0
	if luck >= 0:
		wave_chance = wave_base * (1 + luck)
	else:
		wave_chance = wave_base / (1 + abs(luck))
	var chance: float = tier_data[ItemService.TierData.BASE_CHANCE] + wave_chance
	return min(chance, tier_data[ItemService.TierData.MAX_CHANCE])


# Chances by tier after the game's "+N tier" shift (clamped to Legendary).
func roll_chances(tiers_data: Array, wave: int, luck: float, increase_tier: int = 0) -> Array:
	var count: int = tiers_data.size()
	var at_least := []
	at_least.resize(count + 1)
	at_least[count] = 0.0
	for i in range(count - 1, -1, -1):
		var p: float = clamp(tier_chance(tiers_data[i], wave, luck), 0.0, 1.0)
		at_least[i] = max(p, at_least[i + 1])
	# No tier hit means Common, the game's starting value.
	at_least[0] = 1.0
	var out := _zeros()
	for k in count:
		var tier: int = int(clamp(k + increase_tier, 0, RRO_LEGENDARY))
		out[tier] += at_least[k] - at_least[k + 1]
	return out


# Weapons in the shop are clamped to the player's min and max weapon tier.
func clamp_chances(chances: Array, lowest: int, highest: int) -> Array:
	var lo: int = int(clamp(lowest, 0, RRO_LEGENDARY))
	var hi: int = int(clamp(highest, lo, RRO_LEGENDARY))
	var out := _zeros()
	for k in chances.size():
		out[int(clamp(k, lo, hi))] += chances[k]
	return out


# Level-up upgrades roll with the level in place of the wave, except levels
# 5 (Uncommon), 10, 15 and 20 (Rare) and other multiples of 5 (Legendary),
# as ItemService.get_upgrade_data sets them.
func level_chances(tiers_data: Array, level: int, luck: float) -> Array:
	var fixed := fixed_level_tier(level)
	if fixed < 0:
		return roll_chances(tiers_data, level, luck)
	var out := _zeros()
	out[fixed] = 1.0
	return out


func fixed_level_tier(level: int) -> int:
	if level == 5:
		return 1
	if level == 10 or level == 15 or level == 20:
		return 2
	if level % 5 == 0:
		return RRO_LEGENDARY
	return -1


func _zeros() -> Array:
	var out := []
	for _i in RRO_TIER_COUNT:
		out.append(0.0)
	return out

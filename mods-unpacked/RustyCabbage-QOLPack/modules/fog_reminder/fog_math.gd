extends Reference

# fog_reminder: light radius under fog (Caveman, Danger 6 fog waves), as
# visual_effects/fog_viewport.gd sizes the player's light in game 1.2.0.6.
# The light is player_light_in_shadow.png (512 px) at scale 1.5 (it pulses to
# 1.55), times 1 + Fog visibility / 100 (clamped to -100..9999), drawn in a fog
# viewport scaled by the wave factor 2.75 - 1.75 * min(wave, 20) / 20. Camera
# zoom cancels out. The light fades towards its edge, so the clear area looks
# a little smaller than this radius. All sizes are world units, the units of
# aoe_size's explosion diameters ("Ø295" for a standard explosion), so the
# figure holds at any co-op camera zoom.

const FGL_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const LIGHT_RADIUS := 384.0
# Caveman's loss at the start of every wave (fog_viewport.gd _initialize),
# skipped for a wave after a weapon was burned (RunData.burned_weapon).
const LOSS_BASE := 15.0
const LOSS_PER_WAVE := 1.5
const LOSS_MAX := 45.0
# RunData.recycle_weapon: burning a weapon adds 30 x (tier + 1).
const BURN_PER_TIER := 30.0


static func wave_scale(wave: int) -> float:
	return 2.75 - 1.75 * (min(wave, 20) / 20.0)


static func radius(fog_visibility: float, wave: int) -> float:
	return LIGHT_RADIUS * (1.0 + clamp(fog_visibility, -100.0, 9999.0) / 100.0) * wave_scale(wave)


static func caveman_loss(wave: int) -> float:
	return clamp(LOSS_BASE + wave * LOSS_PER_WAVE, 0.0, LOSS_MAX)


# The drawn light's full width (the radius twice), the number the reminder shows.
static func diameter(fog_visibility: float, wave: int) -> int:
	return int(round(2.0 * radius(fog_visibility, wave)))


# "Ø615", the diameter as aoe_size writes explosion sizes.
static func size_text(fog_visibility: float, wave: int) -> String:
	return "Ø%d" % diameter(fog_visibility, wave)


static func percent(fog_visibility: float) -> int:
	return int(round(100.0 + clamp(fog_visibility, -100.0, 9999.0)))


# Wave `wave` has fog, as main.gd decides when the wave starts: any player
# has Caveman's fog (it covers every player), or player 1 has the Danger 6
# fog event and the wave is one of RunData.events_fog_of_war (rolled ahead:
# waves 5 to 7 and two of 11 to 19 at the start, the next block at each wave
# 10, 20 and so on, so the next wave is always known in the shop).
static func fog_wave(wave: int) -> bool:
	for i in RunData.get_player_count():
		if permanent(i):
			return true
	if RunData.get_player_count() == 0:
		return false
	var event = RunData.get_player_effects(0).get(Keys.generate_hash("fog_of_war_event"), 0)
	if not (event is int and event != 0):
		return false
	var waves = RunData.get("events_fog_of_war")
	return waves is Array and wave in waves


# The player has Caveman's fog (loses Fog visibility each wave).
static func permanent(player_index: int) -> bool:
	if player_index < 0 or player_index >= RunData.players_data.size():
		return false
	var flag = RunData.get_player_effects(player_index).get(Keys.fog_of_war_permanent_hash, 0)
	return flag is int and flag != 0


# The player's Fog visibility, read from the effect itself: Caveman's losses
# leave halves.
static func fog_value(player_index: int) -> float:
	if player_index < 0 or player_index >= RunData.players_data.size():
		return 0.0
	var value = RunData.get_player_effects(player_index).get(Keys.stat_fog_visibility_hash, 0)
	return float(value) if (value is int or value is float) else 0.0


# The wave the shop leads to: the game's next wave (base_shop.gd sets
# current_wave to RunData.get_next_wave() on Go), one less per Hourglass held
# (the wave just played is replayed).
static func next_wave() -> int:
	return int(max(1, RunData.get_next_wave()))


# Fog visibility at the start of wave `next`, in the shop before it.
static func next_value(player_index: int, next: int) -> float:
	var fog: float = fog_value(player_index)
	if permanent(player_index) and not RunData.burned_weapon:
		fog -= caveman_loss(next)
	return fog


# Lines for the shop's fog reminder (and Caveman's card in the shop), before
# wave `next`, shown only before a fog wave. permanent: the player has
# Caveman's fog. burned: a weapon was burned in this shop (the game keeps one
# flag for all players).
static func tooltip(fog_visibility: float, next: int, permanent: bool, burned: bool) -> String:
	if not permanent:
		return FGL_TXT.t("fog_reminder.wave_has_fog_light") % [next, size_text(fog_visibility, next)]
	var loss: float = 0.0 if burned else caveman_loss(next)
	var after: float = fog_visibility - loss
	var burn_size: String = size_text(fog_visibility + BURN_PER_TIER, next)
	var lines := PoolStringArray()
	lines.append(FGL_TXT.t("fog_reminder.next_wave_light") % size_text(after, next))
	if burned:
		lines.append(FGL_TXT.t("fog_reminder.weapon_burned_no_loss"))
		lines.append(FGL_TXT.t("fog_reminder.burn_another") % burn_size)
	else:
		lines.append(FGL_TXT.t("fog_reminder.next_wave_fog_visibility") % -int(round(loss)))
		lines.append(FGL_TXT.t("fog_reminder.burn_a_weapon_to") % burn_size)
	return lines.join("\n")


# Caveman's character card, outside a run (character select, codex, run
# history): wave 1 light size, how the loss grows and when the light runs out
# with no burns. Fog visibility starts at 0.
static func card_text() -> String:
	var after: float = -caveman_loss(1)
	var lines := PoolStringArray()
	lines.append(FGL_TXT.t("fog_reminder.wave_1_light_pct") % [size_text(after, 1), percent(after)])
	lines.append(FGL_TXT.t("fog_reminder.fog_visibility_per_wave") % [str(caveman_loss(1)), int(LOSS_MAX)])
	lines.append(FGL_TXT.t("fog_reminder.no_burns_no_light") % dark_wave())
	return lines.join("\n")


# Caveman's card during wave `wave`, the loss for it already taken.
static func wave_text(fog_visibility: float, wave: int) -> String:
	var lines := PoolStringArray()
	lines.append(
		FGL_TXT.t("fog_reminder.light_pct_of_normal") % [size_text(fog_visibility, wave), percent(fog_visibility)]
	)
	lines.append(FGL_TXT.t("fog_reminder.next_wave_fog_visibility_2") % -int(round(caveman_loss(wave + 1))))
	return lines.join("\n")


# First wave with no light at all when no weapon is ever burned.
static func dark_wave() -> int:
	var fog := 0.0
	for wave in range(1, 21):
		fog -= caveman_loss(wave)
		if fog <= -100.0:
			return wave
	return 21

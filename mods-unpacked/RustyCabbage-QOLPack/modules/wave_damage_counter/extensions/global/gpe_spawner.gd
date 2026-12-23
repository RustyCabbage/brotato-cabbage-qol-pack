extends "res://global/gpe_spawner.gd"

# wave_damage_counter: marks each fire puddle spawned without a source (the
# Arsonist's explosions and burning deaths, Magma Boots' trail; Molotov's
# carry the weapon) with a stand-in source for the item or character whose
# effect made it (fire_puddle_source.gd), read by the fire_puddle.gd
# extension. A trail puddle spawns where its player stands
# (fire_trail_effect_behavior.gd); any other is an explosion's or a burning
# death's.

const WDC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WDC_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd")
const WDC_SOURCE := preload(
	"res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/fire_puddle_source.gd"
)
# Tooltip texts of a damage line, as the damage panel reads them.
const WDC_DAMAGE_TEXTS := ["DAMAGE_DEALT", "EXPLOSION_DAMAGE_DEALT"]

# "<player index>:<key>" -> stand-in source node.
var _wdc_sources := {}


func get_new_fire_puddle_at_pos(
	pos: Vector2,
	burning_data: BurningData,
	size: Vector2 = FIRE_PUDDLE_SCALE,
	puddle_lifetime: float = FIRE_PUDDLE_LIFETIME,
	player_index := -1
) -> Node2D:
	var puddle = .get_new_fire_puddle_at_pos(pos, burning_data, size, puddle_lifetime, player_index)
	if puddle == null:
		return puddle
	if puddle.has_meta(WDC_STATS.FIRE_PUDDLE_META):
		puddle.remove_meta(WDC_STATS.FIRE_PUDDLE_META)
	if not WDC_SWITCHES.qsw_on("wave_damage_counter") or burning_data == null or is_instance_valid(burning_data.from):
		return puddle
	if player_index < 0 or player_index >= RunData.get_player_count():
		return puddle
	var source = _wdc_source(pos, player_index)
	if source != null:
		puddle.set_meta(WDC_STATS.FIRE_PUDDLE_META, source)
	return puddle


func _wdc_source(pos: Vector2, player_index: int):
	var keys: Array = WDC_STATS.FIRE_OTHER_KEYS
	if _wdc_at_player(pos, player_index):
		keys = [WDC_STATS.FIRE_TRAIL_KEY]
	var item = _wdc_item_with(keys, player_index)
	if item == null:
		return null
	var key: int = WDC_STATS.fire_puddle_key(item.my_id)
	if str(item.tracking_text).to_upper() in WDC_DAMAGE_TEXTS:
		key = Keys.generate_hash(item.my_id)
	var id := "%d:%d" % [player_index, key]
	var node = _wdc_sources.get(id)
	if not is_instance_valid(node):
		node = WDC_SOURCE.new()
		node.name = "WdcFirePuddleSource"
		node.player_index = player_index
		node.wdc_key = key
		add_child(node)
		_wdc_sources[id] = node
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	var stored = tracked.get(key)
	if typeof(stored) != TYPE_INT and typeof(stored) != TYPE_REAL:
		tracked[key] = 0
	return node


func _wdc_at_player(pos: Vector2, player_index: int) -> bool:
	if _main == null or not "_players" in _main or player_index >= _main._players.size():
		return false
	var player = _main._players[player_index]
	return is_instance_valid(player) and player.global_position.distance_squared_to(pos) < 1.0


# The first held item (the character included) with an effect of these keys.
func _wdc_item_with(keys: Array, player_index: int):
	for item in RunData.get_player_items_ref(player_index):
		for effect in item.effects:
			if effect.key in keys:
				return item
	return null

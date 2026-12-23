extends Node

# A key relay: hears input for one screen or panel of the pack and hands it to
# a method of that screen. The co-op focus emulators come after the player
# panels in their scenes, get each key first and consume every key of the
# mouse-and-keyboard player, so a pack screen adds this node after them
# (usually as its scene's last child), where Godot gives it each event
# before them. One relay for every pack key (shop, level-up, page keys,
# character select): the same rules everywhere.
# - Presses typed into the game's bug report box (open over any screen) are
#   not the pack's; releases always pass, so a held key's hold still ends.
# - qrl_switch, when set: presses pass only while that switch is on
#   (releases always pass).
# - A press the target takes (returns true or marks handled) takes its release
#   too: the release still goes to the target, then is marked handled, so the
#   game's release shortcuts (the shop bans on a ui_ban release) do not act on
#   a pack key. Other releases pass on.
# - qrl_tick, when set: called every frame.
# The target is held weakly: the relay frees itself once the target is gone.
# Build one with qrl_make, take one away with qrl_free.

const QRL_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const QRL_SCRIPT := "res://mods-unpacked/RustyCabbage-QOLPack/shared/key_relay.gd"

var qrl_target: WeakRef = null
# The target's method that takes each event.
var qrl_input := ""
# The target's method run every frame, or "".
var qrl_tick := ""
# A switch that must be on for presses to pass, or "".
var qrl_switch := ""
# Key events only (mouse and pad events are not passed).
var qrl_keys_only := true
# Keys whose press the target took: {physical code: scancode}.
var _qrl_taken := {}


func _ready() -> void:
	set_process(qrl_tick != "")


func _input(event: InputEvent) -> void:
	if qrl_keys_only and not event is InputEventKey:
		return
	var code := 0
	if event is InputEventKey:
		code = event.physical_scancode if event.physical_scancode != 0 else event.scancode
		# A new press: the last one's release was lost.
		if event.pressed and not event.echo:
			_qrl_taken.erase(code)
	if event.is_pressed() and BugReporter.visible:
		return
	if event.is_pressed() and qrl_switch != "" and not QRL_SWITCHES.qsw_on(qrl_switch):
		return
	var target = qrl_get()
	if target == null:
		queue_free()
		return
	var taken = target.call(qrl_input, event)
	if not event is InputEventKey or not is_inside_tree():
		return
	if event.pressed:
		if not event.echo and ((typeof(taken) == TYPE_BOOL and taken) or get_tree().is_input_handled()):
			_qrl_taken[code] = event.scancode
			set_process(true)
	elif _qrl_taken.erase(code):
		get_tree().set_input_as_handled()


func _process(_delta: float) -> void:
	# A release that never arrives (the window lost focus) must not keep the
	# next one from the game.
	for code in _qrl_taken.keys():
		if _qrl_taken[code] != 0 and not Input.is_key_pressed(_qrl_taken[code]):
			_qrl_taken.erase(code)
	if qrl_tick == "":
		set_process(not _qrl_taken.empty())
		return
	var target = qrl_get()
	if target == null:
		queue_free()
		return
	target.call(qrl_tick)


func qrl_get():
	var target = qrl_target.get_ref() if qrl_target != null else null
	if target == null or not is_instance_valid(target):
		return null
	return target


# A relay named relay_name for target's input_method (and tick_method each
# frame), added as host's last child. Returns it, or null when host is gone.
static func qrl_make(
	host: Node, relay_name: String, target: Object, input_method: String, tick_method := "", switch_key := ""
) -> Node:
	if host == null or not is_instance_valid(host):
		return null
	var relay: Node = load(QRL_SCRIPT).new()
	relay.name = relay_name
	relay.qrl_target = weakref(target)
	relay.qrl_input = input_method
	relay.qrl_tick = tick_method
	relay.qrl_switch = switch_key
	host.add_child(relay, true)
	return relay


# True when relay is a live relay in the tree (an add that failed counts as
# none).
static func qrl_live(relay) -> bool:
	return relay != null and is_instance_valid(relay) and relay.is_inside_tree()


# Takes a relay out of the tree at once and frees it (a switch turned off).
# From _exit_tree use qrl_drop: the parent may be busy removing children.
static func qrl_free(relay) -> void:
	if relay == null or not is_instance_valid(relay):
		return
	var parent = relay.get_parent()
	if parent != null:
		parent.remove_child(relay)  # qol-own-node
	relay.queue_free()


static func qrl_drop(relay) -> void:
	if relay != null and is_instance_valid(relay):
		relay.queue_free()

extends "res://ui/menus/pages/main_menu.gd"

# run_history: a "Run History" button in the title menu, below Codex, that
# opens the run history screen (run_history_screen.gd) over the menu. The
# button is a copy of the Codex button with its script (the game's menu
# sounds and hover focus) but none of its signals; Up and Down go Codex, Run
# History, then the button that followed Codex. It follows its switch while
# the title is open: added when run_history goes on, removed (and an open
# screen closed) when it goes off. The screen is added beside the main menu,
# which hides while it is open, and the button takes focus again when it
# closes.

const RH_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const RH_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const RH_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_screen.gd")
const RH_MENU_BUTTON := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/menu_button.gd")
const RH_BUTTON_NAME := "QolRunHistoryButton"
const RH_BUTTON_TEXT := "run_history.run_history"

var rh_button: Button = null
var rh_screen = null
# Focus links changed to fit the button in: [[node, property, old value]].
var _rh_focus_undo := []


func _ready() -> void:
	RH_SWITCHES.qsw_listen(self)
	if not RH_SWITCHES.qsw_on("run_history"):
		return
	rh_add_button()


# The switch changed while the title is open.
func rh_qsw_changed() -> void:
	if RH_SWITCHES.qsw_on("run_history"):
		rh_add_button()
	else:
		rh_remove_button()


func rh_add_button() -> void:
	if rh_button != null and is_instance_valid(rh_button):
		return
	if codex_button == null or not is_instance_valid(codex_button):
		push_warning("run_history: Codex button not found; no Run History button")
		return
	rh_button = RH_MENU_BUTTON.qmb_button(codex_button, RH_TXT.t(RH_BUTTON_TEXT))
	rh_button.name = RH_BUTTON_NAME
	rh_button.size_flags_horizontal = codex_button.size_flags_horizontal
	rh_button.size_flags_vertical = codex_button.size_flags_vertical
	rh_button.rect_min_size = codex_button.rect_min_size
	codex_button.get_parent().add_child_below_node(codex_button, rh_button)
	rh_button.show()
	rh_button.connect("pressed", self, "rh_open")
	_rh_link_focus()


# Codex's Down (and the next button's Up back to Codex) lead through the new
# button. Codex's explicit Down link names the button below; without one,
# the next shown button after the new one in the menu is it.
func _rh_link_focus() -> void:
	_rh_focus_undo = []
	var below_path: NodePath = codex_button.focus_neighbour_bottom
	var below: Node = codex_button.get_node_or_null(below_path) if not below_path.is_empty() else null
	if below == null:
		below = _rh_next_button()
	rh_button.focus_neighbour_top = rh_button.get_path_to(codex_button)
	if below is Control:
		rh_button.focus_neighbour_bottom = rh_button.get_path_to(below)
		_rh_relink(codex_button, "focus_neighbour_bottom", codex_button.get_path_to(rh_button))
		var above: NodePath = below.focus_neighbour_top
		if not above.is_empty() and below.get_node_or_null(above) == codex_button:
			_rh_relink(below, "focus_neighbour_top", below.get_path_to(rh_button))


# The first shown button after the new one among its siblings, or null.
func _rh_next_button() -> Node:
	var parent: Node = rh_button.get_parent()
	if parent == null:
		return null
	for i in range(rh_button.get_index() + 1, parent.get_child_count()):
		var node: Node = parent.get_child(i)
		if node is BaseButton and node.visible:
			return node
	return null


func _rh_relink(node: Control, property: String, path: NodePath) -> void:
	_rh_focus_undo.append([node, property, node.get(property)])
	node.set(property, path)


func rh_remove_button() -> void:
	if rh_screen != null and is_instance_valid(rh_screen):
		rh_close()
	for change in _rh_focus_undo:
		if is_instance_valid(change[0]):
			change[0].set(change[1], change[2])
	_rh_focus_undo = []
	if rh_button != null and is_instance_valid(rh_button):
		var had_focus: bool = rh_button.has_focus()
		rh_button.get_parent().remove_child(rh_button)  # qol-own-node
		rh_button.queue_free()
		if had_focus and codex_button != null and is_instance_valid(codex_button):
			codex_button.grab_focus()
	rh_button = null


func rh_open() -> void:
	if rh_screen != null and is_instance_valid(rh_screen):
		return
	var parent = get_parent()
	if parent == null:
		return
	rh_screen = RH_SCREEN.new()
	rh_screen.rh_button_template = codex_button
	parent.add_child(rh_screen)
	rh_screen.rh_build()
	rh_screen.connect("closed", self, "rh_close")
	hide()


func rh_close() -> void:
	if rh_screen != null and is_instance_valid(rh_screen):
		rh_screen.queue_free()
	rh_screen = null
	show()
	if rh_button != null and is_instance_valid(rh_button):
		rh_button.grab_focus()

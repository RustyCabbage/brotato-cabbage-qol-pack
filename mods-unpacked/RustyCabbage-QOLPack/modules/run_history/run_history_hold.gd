extends ProgressBar

# run_history: the red bar over the history screen's Delete button. While
# the game's hold option is on (ProgressData.settings.holding_button, as for
# its Recycle and Ban), the button must be held, by mouse or ui_accept, until
# the bar fills; then "rh_filled" is emitted once. Letting go, moving focus,
# dragging the mouse off the button or hiding it empties the bar and nothing
# is emitted. The screen also stops it (rh_stop) when another run or All runs
# is picked. The bar counts in _physics_process, so a hold cut short by the
# screen closing leaves nothing waiting.

signal rh_filled

# The hold takes 1 s (60 physics frames), longer than the shop's 0.67 s
# holds, as a deleted run cannot come back.
const RH_HOLD_STEP := 1.0 / 60.0

var rh_holding := false
# Set when a hold starts, cleared by the next button_down, so a press that
# ends a hold never deletes or asks, even if the option went off mid-hold.
var rh_swallow := false
var _rh_by_mouse := false
# A hold by ui_accept: the key's own state ends it, as the game's menu
# button disables itself for 0.05 s after a press and a release in that time
# never reaches the button (no button_up).
var _rh_by_key := false


func _init() -> void:
	name = "QolRunHistoryDeleteBar"
	min_value = 0.0
	max_value = 1.0
	step = 0.0
	value = 0.0
	percent_visible = false
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE
	set_anchors_and_margins_preset(PRESET_WIDE)
	var fill := StyleBoxFlat.new()
	var color := Color(ProgressData.settings.color_negative)
	color.a = 0.6
	fill.bg_color = color
	add_stylebox_override("fg", fill)
	add_stylebox_override("bg", StyleBoxEmpty.new())
	set_physics_process(false)


# Adds the bar to the button and follows its down and up signals.
func rh_attach(button: BaseButton) -> void:
	button.add_child(self)
	button.connect("button_down", self, "rh_on_down")
	button.connect("button_up", self, "rh_stop")
	button.connect("focus_exited", self, "rh_stop")


static func rh_applies() -> bool:
	return ProgressData.settings.holding_button


func rh_on_down() -> void:
	rh_swallow = false
	if rh_applies():
		rh_start()


func rh_start() -> void:
	rh_holding = true
	rh_swallow = true
	_rh_by_mouse = Input.is_mouse_button_pressed(BUTTON_LEFT)
	_rh_by_key = not _rh_by_mouse and Input.is_action_pressed("ui_accept")
	value = 0.0
	set_physics_process(true)


func rh_stop() -> void:
	rh_holding = false
	value = 0.0
	set_physics_process(false)


func _physics_process(_delta: float) -> void:
	var button = get_parent()
	if not rh_holding or not button is Control or not button.is_visible_in_tree():
		rh_stop()
		return
	# A mouse hold stops when the pointer leaves the button, as a click
	# released outside it does nothing.
	if _rh_by_mouse and not button.get_global_rect().has_point(button.get_global_mouse_position()):
		rh_stop()
		return
	if _rh_by_key and not Input.is_action_pressed("ui_accept"):
		rh_stop()
		return
	value += RH_HOLD_STEP
	if value >= 1.0:
		rh_stop()
		emit_signal("rh_filled")


# True when a press must do nothing (a hold applies, or one just ended).
func rh_take_press() -> bool:
	if rh_applies() or rh_swallow:
		rh_swallow = false
		return true
	return false

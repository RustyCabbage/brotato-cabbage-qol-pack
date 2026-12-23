extends Reference

# Buttons the pack adds to the game's menus behave like the game's own: the
# same press and focus sounds and the pointer taking focus on hover. The game
# gives its menu buttons that behaviour in their script (MyMenuButton); a copy
# of one of its buttons with its script (Node.DUPLICATE_SCRIPTS, as the
# settings tab's button is made) has it too. qmb_button makes such a copy of
# template with the copied state cleared; without a template (a screen built
# alone, as smoke checks do) it makes a plain Button that at least takes
# focus on hover. The game's script (MyMenuButton, MyMenuButtonParent)
# connects its own focus, press and mouse signals in _ready, plays its sounds
# through SoundManager and never sets the text, so a copy needs no copied
# signals and keeps the text given here.


# A button like template (a game menu button in the tree), with text.
static func qmb_button(template, text := "") -> Button:
	var button: Button = null
	if template is Button and is_instance_valid(template) and template.get_script() != null:
		button = template.duplicate(Node.DUPLICATE_SCRIPTS)
		qmb_clear(button)
	else:
		button = Button.new()
		qmb_hover_focus(button)
	button.text = text
	return button


# What a copy brings from its template that a new button must not keep.
static func qmb_clear(button: Button) -> void:
	button.set("unique_name_in_owner", false)
	button.icon = null
	button.toggle_mode = false
	button.pressed = false
	button.disabled = false
	button.flat = false
	button.clip_text = false
	button.hint_tooltip = ""
	button.align = Button.ALIGN_CENTER
	button.rect_min_size = Vector2.ZERO
	button.size_flags_horizontal = Control.SIZE_FILL
	button.size_flags_vertical = Control.SIZE_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.visible = true
	for margin in [MARGIN_LEFT, MARGIN_TOP, MARGIN_RIGHT, MARGIN_BOTTOM]:
		button.set_focus_neighbour(margin, NodePath())
	button.focus_next = NodePath()
	button.focus_previous = NodePath()


# The pointer moving onto the control gives it focus, as on the game's menu
# buttons.
static func qmb_hover_focus(control: Control) -> void:
	if not control.is_connected("mouse_entered", control, "grab_focus"):
		control.connect("mouse_entered", control, "grab_focus")

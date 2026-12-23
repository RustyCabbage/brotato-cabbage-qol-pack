extends "res://ui/menus/pages/menu_options.gd"

# settings_tab: a "QOL Pack" tab after the game's own Options tabs (title
# menu and pause menu), with a switch for each fix and a picker for each
# option, built from the pack's config schema (settings_page.gd).
#
# The tab is added once, in _ready, after the vanilla _ready and after the
# tab bar (Buttons, ui_better_tab_container.gd) has set up its own buttons.
# The new button copies the last tab button without its signals (a copy with
# signals would also switch to that tab) or groups (hide_in_run and the
# like), and keeps its ButtonGroup. It
# switches the page itself, so another mod that adds tabs in another order
# cannot send it to the wrong page; it joins the shoulder-button cycle only
# when the bar's lists line up with the pages.

const QST_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const QST_PAGE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/settings_tab/settings_page.gd")
const QST_BUTTON_NAME := "QOLPack_but"
const QST_PAGE_NAME := "QOLPack_Container"
const QST_TAB_TEXT := "settings_tab.qol_pack"

var qst_page = null
var qst_button: Button = null


func _ready() -> void:
	qst_add_tab()


func init() -> void:
	.init()
	if qst_page != null and is_instance_valid(qst_page):
		qst_page.qst_refresh()


func qst_add_tab() -> void:
	# Once per menu, even if another mod's _ready calls this level's again.
	if qst_page != null and is_instance_valid(qst_page):
		return
	var bar = get_node_or_null("Buttons")
	if bar == null or not "buttons_tab" in bar or bar.buttons_tab.empty():
		push_warning("settings_tab: Options tab bar not found; no QOL Pack tab")
		return
	var tabs = bar.get("tab_container")
	if not tabs is TabContainer:
		push_warning("settings_tab: Options pages not found; no QOL Pack tab")
		return
	var template: Button = bar.buttons_tab.back()

	qst_page = QST_PAGE.new()
	qst_page.name = QST_PAGE_NAME
	tabs.add_child(qst_page)
	var index: int = qst_page.get_index()
	qst_page.qst_build(normal_font, small_font)

	qst_button = template.duplicate(DUPLICATE_SCRIPTS)
	qst_button.name = QST_BUTTON_NAME
	qst_button.text = QST_TXT.t(QST_TAB_TEXT)
	qst_button.icon = null
	qst_button.pressed = false
	template.get_parent().add_child_below_node(template, qst_button)
	qst_button.group = template.group
	if qst_button.connect("pressed", self, "_qst_on_tab_pressed") != OK:
		push_warning("settings_tab: connect failed")

	if bar.buttons_tab.size() == index and bar.buttons_tab_np.size() == index:
		bar.buttons_tab.append(qst_button)
		# The exported list may be the scene's own Array, shared by every
		# Options menu instanced later: append to a copy.
		var paths: Array = bar.buttons_tab_np.duplicate()
		paths.append(bar.get_path_to(qst_button))
		bar.buttons_tab_np = paths


func _qst_on_tab_pressed() -> void:
	if qst_page == null or not is_instance_valid(qst_page):
		return
	var tabs = qst_page.get_parent()
	if tabs is TabContainer:
		tabs.current_tab = qst_page.get_index()
	if not qst_button.pressed:
		qst_button.pressed = true

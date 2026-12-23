extends Reference

# Names one module reads from another module's nodes: node names, member
# names and meta keys. Each lives here once, beside the module that makes it,
# so a rename shows every reader. A module that makes a name sets it from
# here; a module that reads it reads the constant, never its own copy. A
# member or method name stays declared in its owner's script, with a comment
# pointing here. scripts/check.py fails a value here that no script in the
# pack defines any more.

# item_reminders (reminder_strip.gd): its strip beside the materials count.
# fog_reminder and projectile_reminder place their strips after it.
const QCT_ITEM_REMINDERS_STRIP := "QolItemReminders"
# fog_reminder: its strip; projectile_reminder places its strip after it.
const QCT_FOG_REMINDER_STRIP := "QolFogReminder"
# projectile_reminder: its strip.
const QCT_PROJECTILE_REMINDER_STRIP := "QolProjectileReminder"
# The strips in their order after the materials count.
const QCT_REMINDER_STRIPS := [QCT_ITEM_REMINDERS_STRIP, QCT_FOG_REMINDER_STRIP, QCT_PROJECTILE_REMINDER_STRIP]

# base_price (item_description.gd): its line under the type line.
# solo_shop_layout hides it in the rows it builds from shop cards.
const QCT_BASE_PRICE_NODE := "QolBasePrice"
# solo_shop_layout (shop_layout.gd ROW_META): meta on a shop card shown as a
# compact row. base_price leaves the Base line out of such a row, as out of a
# co-op shop row; the full description (Details) shows it.
const QCT_COMPACT_ROW_META := "ssl_row"

# combine_preview (item_popup.gd): the pop-up's member holding its Upgrades
# button. Read by solo_shop_layout (buttons shown only for a held item) and
# tooltip_fit (card_peek.gd, the pop-up's buttons).
const QCT_COMBINE_PREVIEW_BUTTON := "_cpv_button"

# character_select_fit (item_description.gd): the description's method that
# returns its text fit node (text_fit.gd), or null. Read by tooltip_fit
# (card_peek.gd: keeps its answer while the font is still being fitted).
const QCT_TEXT_FIT_GETTER := "csf_get_text_fit"

# character_select_fit (text_fit.gd): meta on its smaller font copies naming
# the full-size font they were made from. solo_shop_layout (item_popup.gd)
# sets it on its filtered copies too, so text_fit sizes from the game's font.
const QCT_TEXT_FIT_BASE_META := "qol_text_fit_base"

# wave_breakdown_tab (coop_page.gd WBT_MAX_META): carousel meta, the last page
# index with the pack's pages.
const QCT_WBT_MAX_META := "wbt_max_index"

# solo_wave_layout (upgrades_ui_player_container.gd): the member holding the
# stacked level-up cards (an Array, empty unless its layout is built). Read by
# solo_wave_layout's upgrades_ui.gd, coop_shop_hotkeys (keys 1 and 2 stay with
# its side panel) and wave_damage_counter (end_breakdown.gd).
const QCT_SWL_CARDS := "swl_cards"

# wave_breakdown_tab (stats_container.gd): the method listing the stats
# panel's tab buttons, the member holding its own tab button and the method
# returning the last tab index. Read by coop_shop_hotkeys (stats_container.gd).
const QCT_WBT_BUTTONS := "wbt_buttons"
const QCT_WBT_TAB_BUTTON := "wbt_tab_button"
const QCT_WBT_LAST_TAB := "wbt_last_tab"

# dps_gain (synergy_panel.gd): the method that adds its rows to a set bonus
# panel. Called by set_bonus_stats after it rebuilds the panel's text.
const QCT_DPG_ADD_ROWS := "dpg_add_rows"
# dps_gain (item_description.gd): meta on its DPS line. armor_ehp puts its
# line right after it.
const QCT_DPG_LINE_META := "dpg_line"

# income_payback (upgrades_ui_player_container.gd): the method that adds its
# payback line to a level-up choice. Called by coop_description_scroll after
# it rebuilds the description.
const QCT_IPB_REFRESH := "ipb_refresh"

# dismantle_hold (shop_item.gd): the method that tells whether hold to
# dismantle applies to a shop item. Read by hold_hints.
const QCT_DSH_ACTIVE := "dsh_active"

# tooltip_fit: the methods returning its fit watcher, of a level-up box
# (upgrades_ui_player_container.gd) and of a description
# (item_description.gd). Read by character_select_fit (text_fit.gd).
const QCT_TTF_BOX_WATCHER := "ttf_get_box_watcher"
const QCT_TTF_WATCHER := "ttf_get_watcher"

# solo_shop_layout (item_popup.gd): meta on the item pop-up held over the
# solo Details panel, the tallest the pop-up may be before its scale (the
# panel's height less the top pad, divided by the scale). Read by
# tooltip_fit (fit_watcher.gd): the description's scroll view stops growing
# there, so a longer text scrolls inside the panel instead of running over
# the items strip.
const QCT_SSL_MAX_HEIGHT_META := "ssl_max_height"

# wave_breakdown_tab (stats_container.gd): the method returning the list a
# stats tab shows. Called by solo_shop_layout (wheel).
const QCT_WAVE_TAB_LIST := "wbt_tab_list"

# The gray label gray_useless_stats adds beside a stats panel value; the co-op
# level-up stats column (coop_levelup_stats) reads it.
const QCT_GUS_CAP_LABEL := "GusCapLabel"

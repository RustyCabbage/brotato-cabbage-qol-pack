extends Reference

# hold_hints: the game's own word for Hold, taken from its "Hold [key]
# or [key] to join" text, in the languages where that text starts with the
# word and the co-op shop hints start with Press. Elsewhere (German,
# Japanese, Korean, Turkish) it returns "" and the game's hint stays.

const LOCALES := ["en", "fr", "zh", "ru", "pl", "es", "pt", "it"]


static func hold_word() -> String:
	var lang: String = TranslationServer.get_locale().split("_")[0]
	if not LOCALES.has(lang):
		return ""
	var parts: PoolStringArray = TranslationServer.translate("COOP_HOLD_TO_JOIN").split("{0}")
	if parts.size() < 2:
		return ""
	return parts[0].strip_edges()


# Puts the word in place of the hint's text before the key icon.
static func apply(label) -> void:
	if label == null or not is_instance_valid(label) or label.text == "":
		return
	var hold := hold_word()
	if hold != "":
		label.text = hold

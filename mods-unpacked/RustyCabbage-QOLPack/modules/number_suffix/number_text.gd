extends Reference

# number_suffix: shortens a whole number of 10,000 or more to three
# significant digits and a suffix (12345 -> 12.3K, 1234567 -> 1.23M,
# 2500000000 -> 2.5B). Digits are cut, never rounded up, so the figure never
# shows more than the real amount. Smaller numbers are left as they are.

const UNITS := [1000, 1000000, 1000000000, 1000000000000, 1000000000000000]
const SUFFIXES := ["K", "M", "B", "T", "Q"]
const MIN_VALUE := 10000
# A run of 5 to 18 digits that is not part of a word, a decimal, a colour
# code (#123456) or a bbcode value (=12345).
const PATTERN := "(?<![\\w#.=])\\d{5,18}(?![\\w.])"


static func short(value: int) -> String:
	var neg := ""
	if value < 0:
		neg = "-"
		value = -value
	if value < MIN_VALUE:
		return neg + str(value)
	var i := 0
	while i < UNITS.size() - 1 and value >= int(UNITS[i + 1]):
		i += 1
	var unit: int = UNITS[i]
	var n_dec := int(max(0, 3 - str(value / unit).length()))
	var scale := int(pow(10, n_dec))
	var kept := value / (unit / scale)
	var text := str(kept / scale)
	if n_dec > 0:
		var frac := str(kept % scale).pad_zeros(n_dec)
		while frac.ends_with("0"):
			frac = frac.left(frac.length() - 1)
		if frac != "":
			text += "." + frac
	return neg + text + str(SUFFIXES[i])


# The text with every standalone number of 10,000 or more shortened; colours,
# icons and other markup stay as they are.
static func shorten_text(text: String) -> String:
	if text.length() < 5:
		return text
	var regex := RegEx.new()
	if regex.compile(PATTERN) != OK:
		return text
	var matches := regex.search_all(text)
	if matches.empty():
		return text
	var out := ""
	var last := 0
	for m in matches:
		out += text.substr(last, m.get_start() - last)
		out += short(int(m.get_string()))
		last = m.get_end()
	return out + text.substr(last)

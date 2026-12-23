extends Reference

# Live on/off state of every module, so a switch flipped in the Options tab
# applies without a restart. Every module in the build is installed at load;
# each extension asks qsw_on("<key>") before it changes anything and runs only
# the vanilla code while it answers false. The state is one dictionary on
# Engine, {module key: bool}, true when the module's own switch and every
# switch above it (x-parent) are on. mod_main.gd publishes it at load and the
# settings tab after every save, so a check is one meta lookup and one
# dictionary read.
#
# A fix that adds nodes, timers or signal connections makes them only while
# its switch is on. The game node it extends joins QSW_GROUP (qsw_listen) and
# defines "<prefix>_qsw_changed()"; every publish calls each such method of
# every node in the group, deferred to the next idle point, so the fix builds
# or frees its parts by the next frame when a switch changes mid-wave or
# mid-shop. Deferred because the Options page publishes from inside a
# menu's _ready (the pause menu builds it while its parent is still adding
# its children, and add_child on such a node fails): listener code never runs
# while the tree is setting up children. Group membership is all that stays
# while off. The suffix rule lets the many fixes on one game script (main.gd)
# each have their own method without a name clash. qsw_settled() is true once
# the calls of the last publish have run.

const QSW_META := "qol_switches"
const QSW_GROUP := "qol_switch_listeners"
const QSW_SUFFIX := "_qsw_changed"
# Per listener node: the names of its QSW_SUFFIX methods, found once.
const QSW_METHODS_META := "qsw_methods"
# On Engine: the number of the last publish, and of the last one whose
# listener calls have run.
const QSW_SENT_META := "qsw_sent"
const QSW_DONE_META := "qsw_done"


static func qsw_on(key: String) -> bool:
	if not Engine.has_meta(QSW_META):
		return false
	return Engine.get_meta(QSW_META).get(key, false) == true


static func qsw_publish(state: Dictionary) -> void:
	Engine.set_meta(QSW_META, state)
	qsw_announce()


# True once every listener call queued by the last publish has run.
static func qsw_settled() -> bool:
	if not Engine.has_meta(QSW_SENT_META):
		return true
	return Engine.has_meta(QSW_DONE_META) and Engine.get_meta(QSW_DONE_META) == Engine.get_meta(QSW_SENT_META)


# Adds a game node to the listeners; call from the fix's entry point.
static func qsw_listen(node: Node) -> void:
	if not node.is_in_group(QSW_GROUP):
		node.add_to_group(QSW_GROUP)


# Queues every "*_qsw_changed" method of every listener (call_deferred: they
# run at the next idle point, in order, after any _ready pass under way; a
# listener freed before then is skipped by the engine). Runs only when the
# switches are published (an Options change), never per frame.
static func qsw_announce() -> void:
	var tree = Engine.get_main_loop()
	if not tree is SceneTree:
		return
	var sent: int = int(Engine.get_meta(QSW_SENT_META)) + 1 if Engine.has_meta(QSW_SENT_META) else 1
	Engine.set_meta(QSW_SENT_META, sent)
	for node in tree.get_nodes_in_group(QSW_GROUP):
		if not is_instance_valid(node):
			continue
		for method in qsw_methods_of(node):
			node.call_deferred(method)
	# Queued last, so it runs after the calls above.
	Engine.call_deferred("set_meta", QSW_DONE_META, sent)


static func qsw_methods_of(node: Object) -> Array:
	if node.has_meta(QSW_METHODS_META):
		return node.get_meta(QSW_METHODS_META)
	var names := []
	for info in node.get_method_list():
		var method_name := str(info.get("name", ""))
		if method_name.ends_with(QSW_SUFFIX) and not method_name in names:
			names.append(method_name)
	node.set_meta(QSW_METHODS_META, names)
	return names

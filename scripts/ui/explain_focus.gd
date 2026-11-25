extends RefCounted
## Makes every explanation reachable without a mouse. Charts, chips and
## values explain themselves in a tooltip; this gives each such control
## keyboard and pad focus, a ring while focused, and a bubble with the same
## explanation under it. Buttons and sliders keep their own focus and
## tooltips. main.gd wires each screen as it is shown, including controls a
## screen adds later.
const Style = preload("res://scripts/ui/style.gd")

const BUBBLE_WIDTH: float = 380.0
const WIRED: StringName = &"_explain_wired"


## Wires `root` and everything under it now, and anything added under it
## while it is in the tree.
static func watch(root: Control) -> void:
	wire(root, root)
	var tree: SceneTree = root.get_tree()
	var on_added := func(node: Node) -> void:
		if node is Control and is_instance_valid(root) and root.is_ancestor_of(node):
			(func() -> void:
				if is_instance_valid(node) and is_instance_valid(root):
					wire(node, root)).call_deferred()
	tree.node_added.connect(on_added)
	root.tree_exiting.connect(func() -> void:
		if tree.node_added.is_connected(on_added):
			tree.node_added.disconnect(on_added))


## Wires `node` and its descendants; bubbles are shown over `root`.
static func wire(node: Node, root: Control) -> void:
	if node is Control:
		_wire_one(node as Control, root)
	for child in node.get_children():
		wire(child, root)


static func explains(control: Control) -> bool:
	return not control.tooltip_text.is_empty() and not (control is BaseButton or control is Range or control is LineEdit) and control.focus_mode == Control.FOCUS_NONE


static func _wire_one(control: Control, root: Control) -> void:
	if control.has_meta(WIRED) or not explains(control):
		return
	control.set_meta(WIRED, true)
	control.focus_mode = Control.FOCUS_ALL
	var ring := ReferenceRect.new()
	ring.editor_only = false
	ring.border_color = Style.ACCENT
	ring.border_width = 2.0
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.hide()
	# A container would lay the ring out as content; keep it free of that.
	ring.top_level = control is Container
	control.add_child(ring, false, Node.INTERNAL_MODE_BACK)
	var bubble: Array = [null]
	control.focus_entered.connect(func() -> void:
		ring.show()
		if ring.top_level:
			ring.global_position = control.global_position
			ring.size = control.size
		bubble[0] = _bubble(control, root))
	control.focus_exited.connect(func() -> void:
		ring.hide()
		if is_instance_valid(bubble[0]):
			bubble[0].queue_free())


## The explanation under `control` (above it when there is no room), kept
## inside the screen.
static func _bubble(control: Control, root: Control) -> PanelContainer:
	var panel: PanelContainer = Style.ui.panel(0.98, 10)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = 40
	var text: Label = Style.ui.wrapped(control.tooltip_text, 14, Style.PAPER)
	text.custom_minimum_size.x = BUBBLE_WIDTH
	panel.add_child(text)
	root.add_child(panel)
	panel.reset_size()
	var screen: Vector2 = root.size
	var spot: Rect2 = control.get_global_rect()
	var at := Vector2(spot.position.x, spot.end.y + 6.0) - root.global_position
	var needed: Vector2 = panel.get_combined_minimum_size()
	if at.y + needed.y > screen.y:
		at.y = spot.position.y - root.global_position.y - needed.y - 6.0
	at.x = clampf(at.x, 8.0, maxf(8.0, screen.x - needed.x - 8.0))
	at.y = clampf(at.y, 8.0, maxf(8.0, screen.y - needed.y - 8.0))
	panel.position = at
	return panel

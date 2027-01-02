class_name PopgunNassauSocialUi
extends RefCounted

## Phase 4 & 5 UI helper for PopGun — New Nassau:
## - Plain-Label chat overlay (no RichTextLabel BBCode injection)
## - Event notice toast queue (collapse, bed, furnace, durability, starvation, grave)
## - Saved / recent server browser inside the connect menu

const UI_NAVY_BG := Color(0.043, 0.086, 0.125, 0.88)
const UI_BRASS := Color(0.788, 0.643, 0.361, 0.90)
const UI_GOLD_TEXT := Color(0.95, 0.82, 0.46)
const UI_TEAL_SUB := Color(0.56, 0.84, 0.86)

const MAX_CHAT_LINES := 40
const CHAT_FADE_DELAY := 9.0
const MAX_TOASTS := 4

var _chat_box: VBoxContainer
var _chat_scroll: ScrollContainer
var _chat_list: VBoxContainer
var _chat_input_row: HBoxContainer
var _chat_input: LineEdit
var _chat_open := false
var _chat_fade_timer := 0.0
var _on_send_chat: Callable
var _on_close_chat: Callable

var _toast_box: VBoxContainer
var _toasts: Array[Dictionary] = []

var _server_list_box: VBoxContainer
var _on_pick_server: Callable
var _on_delete_server: Callable


static func _panel_style(bg: Color, border: Color, border_w: int = 1) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.border_width_left = border_w
	st.border_width_right = border_w
	st.border_width_top = border_w
	st.border_width_bottom = border_w
	st.corner_radius_top_left = 4
	st.corner_radius_top_right = 4
	st.corner_radius_bottom_left = 4
	st.corner_radius_bottom_right = 4
	return st


func build_chat_ui(hud_layer: CanvasLayer, on_send_cb: Callable, on_close_cb: Callable) -> void:
	_on_send_chat = on_send_cb
	_on_close_chat = on_close_cb

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left = 14
	panel.offset_right = 410
	panel.offset_top = -310
	panel.offset_bottom = -112
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.03, 0.06, 0.09, 0.62), Color(0.788, 0.643, 0.361, 0.32), 1))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(margin)

	_chat_box = VBoxContainer.new()
	_chat_box.add_theme_constant_override("separation", 4)
	_chat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_chat_box)

	_chat_scroll = ScrollContainer.new()
	_chat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_chat_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chat_box.add_child(_chat_scroll)

	_chat_list = VBoxContainer.new()
	_chat_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_list.add_theme_constant_override("separation", 2)
	_chat_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chat_scroll.add_child(_chat_list)

	_chat_input_row = HBoxContainer.new()
	_chat_input_row.add_theme_constant_override("separation", 6)
	_chat_input_row.visible = false
	_chat_box.add_child(_chat_input_row)

	_chat_input = LineEdit.new()
	_chat_input.placeholder_text = "Say to crew… (Enter to send, Esc to close)"
	_chat_input.max_length = 64
	_chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_input.text_submitted.connect(_handle_chat_submit)
	_chat_input_row.add_child(_chat_input)

	var send_btn := Button.new()
	send_btn.text = "Send"
	send_btn.pressed.connect(func() -> void: _handle_chat_submit(_chat_input.text))
	_chat_input_row.add_child(send_btn)

	panel.modulate.a = 0.0
	_chat_box.set_meta("root_panel", panel)


func is_chat_open() -> bool:
	return _chat_open


func open_chat() -> void:
	if _chat_input_row == null:
		return
	_chat_open = true
	_chat_fade_timer = CHAT_FADE_DELAY
	_chat_input_row.visible = true
	var panel: Control = _chat_box.get_meta("root_panel")
	panel.modulate.a = 1.0
	_chat_input.text = ""
	_chat_input.grab_focus()


func close_chat() -> void:
	if not _chat_open:
		return
	_chat_open = false
	if _chat_input_row != null:
		_chat_input_row.visible = false
	if _chat_input != null:
		_chat_input.release_focus()
	if _on_close_chat.is_valid():
		_on_close_chat.call()


func _handle_chat_submit(raw: String) -> void:
	var msg := raw.strip_edges()
	if not msg.is_empty() and _on_send_chat.is_valid():
		_on_send_chat.call(msg)
	close_chat()


func add_chat_line(sender_name: String, text: String) -> void:
	if _chat_list == null:
		return
	var lbl := Label.new()
	# Plain Label text only (never BBCode).
	lbl.text = "%s: %s" % [sender_name, text]
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.90))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chat_list.add_child(lbl)
	while _chat_list.get_child_count() > MAX_CHAT_LINES:
		var oldest := _chat_list.get_child(0)
		_chat_list.remove_child(oldest)
		oldest.queue_free()
	_chat_fade_timer = CHAT_FADE_DELAY
	var panel: Control = _chat_box.get_meta("root_panel")
	panel.modulate.a = 1.0
	_chat_scroll.call_deferred("set_v_scroll", 999999)


func build_toast_ui(hud_layer: CanvasLayer) -> void:
	_toast_box = VBoxContainer.new()
	_toast_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast_box.offset_top = 56
	_toast_box.offset_left = 180
	_toast_box.offset_right = -180
	_toast_box.add_theme_constant_override("separation", 4)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(_toast_box)


func push_notice(kind: int, text: String) -> void:
	if _toast_box == null or text.strip_edges().is_empty():
		return
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var accent := UI_GOLD_TEXT
	# Kinds: 1=collapse, 2=bed, 3=smelt, 4=tool broken, 5=grave, 6=starving
	if kind == 1 or kind == 4 or kind == 6:
		accent = Color(1.0, 0.42, 0.34)
	elif kind == 2 or kind == 3:
		accent = Color(0.54, 0.94, 0.68)
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.04, 0.08, 0.12, 0.86), accent, 1))
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", accent)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_right", 12)
	m.add_theme_constant_override("margin_top", 4)
	m.add_theme_constant_override("margin_bottom", 4)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(lbl)
	panel.add_child(m)
	_toast_box.add_child(panel)
	_toasts.append({"node": panel, "ttl": 4.2})
	while _toasts.size() > MAX_TOASTS:
		var old: Dictionary = _toasts.pop_front()
		var n: Node = old.get("node")
		if is_instance_valid(n):
			n.queue_free()


func tick(delta: float) -> void:
	if _chat_box != null and not _chat_open:
		if _chat_fade_timer > 0.0:
			_chat_fade_timer = maxf(0.0, _chat_fade_timer - delta)
			var panel: Control = _chat_box.get_meta("root_panel")
			panel.modulate.a = clampf(_chat_fade_timer / 1.5, 0.0, 1.0)
	var i := _toasts.size() - 1
	while i >= 0:
		var t: Dictionary = _toasts[i]
		var ttl: float = float(t["ttl"]) - delta
		var node: Control = t["node"]
		if ttl <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_toasts.remove_at(i)
		else:
			t["ttl"] = ttl
			node.modulate.a = clampf(ttl / 0.8, 0.0, 1.0)
		i -= 1


func clear_session_messages() -> void:
	if _chat_list != null:
		for c in _chat_list.get_children():
			_chat_list.remove_child(c)
			c.queue_free()
	close_chat()
	for t in _toasts:
		var n: Node = t.get("node")
		if is_instance_valid(n):
			n.queue_free()
	_toasts.clear()


func build_server_browser(
	parent_vbox: VBoxContainer,
	on_pick_cb: Callable,
	on_save_cb: Callable,
	on_delete_cb: Callable,
) -> void:
	_on_pick_server = on_pick_cb
	_on_delete_server = on_delete_cb

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	parent_vbox.add_child(hdr)

	var lbl := Label.new()
	lbl.text = "Saved & Recent Servers"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", UI_TEAL_SUB)
	hdr.add_child(lbl)

	var save_btn := Button.new()
	save_btn.text = "+ Save Current"
	save_btn.add_theme_font_size_override("font_size", 11)
	save_btn.pressed.connect(on_save_cb)
	hdr.add_child(save_btn)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 86)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent_vbox.add_child(scroll)

	_server_list_box = VBoxContainer.new()
	_server_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_server_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_server_list_box)


func refresh_server_browser(entries: Array) -> void:
	if _server_list_box == null:
		return
	for c in _server_list_box.get_children():
		_server_list_box.remove_child(c)
		c.queue_free()
	if entries.is_empty():
		var empty := Label.new()
		empty.text = "No saved servers yet — connect or click '+ Save Current'."
		empty.add_theme_font_size_override("font_size", 11)
		empty.add_theme_color_override("font_color", Color(0.7, 0.76, 0.80))
		_server_list_box.add_child(empty)
		return
	for entry_var in entries:
		var entry: Dictionary = entry_var
		var addr: String = String(entry.get("addr", ""))
		var label: String = String(entry.get("label", addr))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_server_list_box.add_child(row)

		var pick_btn := Button.new()
		pick_btn.text = "%s  (%s)" % [label, addr] if label != addr else addr
		pick_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick_btn.add_theme_font_size_override("font_size", 12)
		var captured_addr := addr
		pick_btn.pressed.connect(func() -> void:
			if _on_pick_server.is_valid():
				_on_pick_server.call(captured_addr)
		)
		row.add_child(pick_btn)

		var del_btn := Button.new()
		del_btn.text = "×"
		del_btn.custom_minimum_size = Vector2(26, 0)
		del_btn.pressed.connect(func() -> void:
			if _on_delete_server.is_valid():
				_on_delete_server.call(captured_addr)
		)
		row.add_child(del_btn)

extends Control

const BuilderCanvasScript = preload("res://scripts/ui/builder_canvas.gd")
const FlightViewScript = preload("res://scripts/ui/flight_view.gd")

var builder_panel: Control
var flight_panel: Control
var builder_canvas
var flight_view
var catalog_container: VBoxContainer
var builder_metrics_label: RichTextLabel
var stage_summary_label: RichTextLabel
var selected_part_label: RichTextLabel
var drag_status_label: Label
var toggle_enabled_button: Button
var stage_down_button: Button
var stage_up_button: Button
var remove_part_button: Button
var flight_status_label: RichTextLabel
var flight_controls_label: RichTextLabel
var engine_button_container: VBoxContainer
var engine_toggle_button: Button
var next_stage_button: Button
var decouple_button: Button

var selected_part_index := -1
var drag_part_id := ""


func _ready() -> void:
    _ensure_input_map()
    _build_ui()
    _apply_ui_styles()
    _populate_catalog()
    _refresh_builder_panel()
    _switch_to_builder()


func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel") and builder_panel.visible and drag_part_id != "":
        _set_drag_part("")
        get_viewport().set_input_as_handled()

    if flight_panel.visible and flight_view != null:
        if event.is_action_pressed("toggle_engines"):
            flight_view.toggle_engines()
            get_viewport().set_input_as_handled()
        elif event.is_action_pressed("toggle_rcs"):
            flight_view.toggle_rcs()
            get_viewport().set_input_as_handled()
        elif event.is_action_pressed("stage_next"):
            flight_view.advance_stage()
            get_viewport().set_input_as_handled()
        elif event.is_action_pressed("decouple_stage"):
            flight_view.decouple_previous_stage()
            get_viewport().set_input_as_handled()
        elif event.is_action_pressed("toggle_view_mode"):
            flight_view.toggle_camera_mode()
            get_viewport().set_input_as_handled()
        elif event.is_action_pressed("warp_up"):
            flight_view.adjust_time_warp(1)
            get_viewport().set_input_as_handled()
        elif event.is_action_pressed("warp_down"):
            flight_view.adjust_time_warp(-1)
            get_viewport().set_input_as_handled()
        elif event.is_action_pressed("throttle_up") or event.is_action_pressed("throttle_down") or event.is_action_pressed("rotate_left") or event.is_action_pressed("rotate_right") or event.is_action_pressed("rcs_up") or event.is_action_pressed("rcs_down") or event.is_action_pressed("rcs_left") or event.is_action_pressed("rcs_right"):
            get_viewport().set_input_as_handled()


func _build_ui() -> void:
    var root := VBoxContainer.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    root.size_flags_vertical = Control.SIZE_EXPAND_FILL
    add_child(root)

    var top_bar := HBoxContainer.new()
    top_bar.custom_minimum_size = Vector2(0.0, 48.0)
    root.add_child(top_bar)

    var title := Label.new()
    title.text = "SpaceEvolution"
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    top_bar.add_child(title)

    top_bar.add_child(_make_button("Builder", _switch_to_builder))
    top_bar.add_child(_make_button("Launch", _switch_to_flight))
    top_bar.add_child(_make_button("Reset Craft", _reset_default_design))
    top_bar.add_child(_make_button("Clear", _clear_design))

    builder_panel = _build_builder_panel()
    builder_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(builder_panel)

    flight_panel = _build_flight_panel()
    flight_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(flight_panel)


func _build_builder_panel() -> Control:
    var panel := HBoxContainer.new()
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.size_flags_vertical = Control.SIZE_EXPAND_FILL

    var catalog_wrap := VBoxContainer.new()
    catalog_wrap.custom_minimum_size = Vector2(112.0, 0.0)
    panel.add_child(catalog_wrap)

    var catalog_title := Label.new()
    catalog_title.text = "Part Catalog"
    catalog_wrap.add_child(catalog_title)

    drag_status_label = Label.new()
    drag_status_label.text = "Pick a part to place. Right-click or Esc cancels placement."
    drag_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    catalog_wrap.add_child(drag_status_label)

    var catalog_scroll := ScrollContainer.new()
    catalog_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    catalog_wrap.add_child(catalog_scroll)

    catalog_container = VBoxContainer.new()
    catalog_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    catalog_scroll.add_child(catalog_container)

    var center_wrap := VBoxContainer.new()
    center_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    center_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
    panel.add_child(center_wrap)

    var builder_title := Label.new()
    builder_title.text = "Builder"
    center_wrap.add_child(builder_title)

    builder_canvas = BuilderCanvasScript.new()
    builder_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    builder_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
    builder_canvas.part_selected.connect(_on_builder_part_selected)
    builder_canvas.part_dropped.connect(_on_builder_part_dropped)
    builder_canvas.placement_cancelled.connect(_on_builder_cancelled)
    center_wrap.add_child(builder_canvas)

    var info_wrap := VBoxContainer.new()
    info_wrap.custom_minimum_size = Vector2(240.0, 0.0)
    panel.add_child(info_wrap)

    var metrics_title := Label.new()
    metrics_title.text = "Vehicle Metrics"
    info_wrap.add_child(metrics_title)

    builder_metrics_label = RichTextLabel.new()
    builder_metrics_label.fit_content = true
    builder_metrics_label.scroll_active = false
    builder_metrics_label.bbcode_enabled = false
    info_wrap.add_child(builder_metrics_label)

    var selected_title := Label.new()
    selected_title.text = "Selected Part"
    info_wrap.add_child(selected_title)

    selected_part_label = RichTextLabel.new()
    selected_part_label.fit_content = true
    selected_part_label.scroll_active = false
    info_wrap.add_child(selected_part_label)

    toggle_enabled_button = _make_button("Toggle Enabled", _toggle_selected_part_enabled)
    info_wrap.add_child(toggle_enabled_button)

    var stage_buttons := HBoxContainer.new()
    info_wrap.add_child(stage_buttons)
    stage_down_button = _make_button("Stage -", _decrease_stage)
    stage_up_button = _make_button("Stage +", _increase_stage)
    stage_buttons.add_child(stage_down_button)
    stage_buttons.add_child(stage_up_button)

    remove_part_button = _make_button("Remove Part", _remove_selected_part)
    info_wrap.add_child(remove_part_button)

    var stage_title := Label.new()
    stage_title.text = "Stage Summary"
    info_wrap.add_child(stage_title)

    stage_summary_label = RichTextLabel.new()
    stage_summary_label.fit_content = true
    stage_summary_label.scroll_active = false
    info_wrap.add_child(stage_summary_label)

    return panel


func _build_flight_panel() -> Control:
    var panel := VBoxContainer.new()
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.size_flags_vertical = Control.SIZE_EXPAND_FILL

    var toolbar := HBoxContainer.new()
    panel.add_child(toolbar)
    toolbar.add_child(_make_button("Back To Builder", _switch_to_builder))
    toolbar.add_child(_make_button("Toggle Camera", _toggle_camera_mode))
    engine_toggle_button = _make_button("Engine ON", _toggle_engine_power)
    toolbar.add_child(engine_toggle_button)
    next_stage_button = _make_button("Next Stage", _advance_stage)
    toolbar.add_child(next_stage_button)
    decouple_button = _make_button("Decouple", _decouple_stage)
    toolbar.add_child(decouple_button)
    toolbar.add_child(_make_button("Warp -", _warp_down))
    toolbar.add_child(_make_button("Warp +", _warp_up))
    toolbar.add_child(_make_button("Reset Flight", _reset_flight))

    var body := HBoxContainer.new()
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    panel.add_child(body)

    flight_view = FlightViewScript.new()
    flight_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    flight_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
    flight_view.telemetry_changed.connect(_update_flight_status)
    body.add_child(flight_view)

    var side_panel := VBoxContainer.new()
    side_panel.custom_minimum_size = Vector2(210.0, 0.0)
    side_panel.visible = true
    body.add_child(side_panel)

    var telemetry_title := Label.new()
    telemetry_title.text = "Telemetry"
    side_panel.add_child(telemetry_title)

    flight_status_label = RichTextLabel.new()
    flight_status_label.fit_content = true
    flight_status_label.scroll_active = false
    side_panel.add_child(flight_status_label)

    var controls_title := Label.new()
    controls_title.text = "Controls"
    side_panel.add_child(controls_title)

    flight_controls_label = RichTextLabel.new()
    flight_controls_label.fit_content = true
    flight_controls_label.scroll_active = false
    flight_controls_label.text = "W/S throttle\nA/D rotate\nE engine on/off\nCtrl RCS toggle\nX decouple stage\nN next stage\nTab camera mode\nPageUp/PageDown warp\nMouse wheel zoom\nMiddle mouse pan"
    side_panel.add_child(flight_controls_label)

    var engine_title := Label.new()
    engine_title.text = "Engine Management"
    side_panel.add_child(engine_title)

    var engine_scroll := ScrollContainer.new()
    engine_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    side_panel.add_child(engine_scroll)

    engine_button_container = VBoxContainer.new()
    engine_button_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    engine_scroll.add_child(engine_button_container)

    return panel


func _populate_catalog() -> void:
    for child in catalog_container.get_children():
        child.queue_free()

    for definition in GameState.get_sorted_parts():
        var button := Button.new()
        button.text = str(definition["name"])
        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        button.tooltip_text = "Mass %.2ft, Fuel %.2ft, Thrust %.0fkN" % [
            float(definition["dry_mass"]),
            float(definition["fuel_capacity"]),
            float(definition["thrust"])
        ]
        button.pressed.connect(_start_part_drag.bind(str(definition["id"])))
        _style_button(button, true)
        catalog_container.add_child(button)


func _refresh_builder_panel() -> void:
    builder_canvas.set_design(GameState.duplicate_design(), GameState.parts_by_id)
    builder_canvas.set_selected_part(selected_part_index)
    builder_canvas.set_drag_part(drag_part_id)

    var metrics := GameState.get_design_metrics()
    builder_metrics_label.text = "Wet Mass: %.2f t\nDry Mass: %.2f t\nFuel: %.2f t\nTotal Thrust: %.1f kN\nAvg ISP: %.0f s\nTWR/TMR: %.2f\nDelta-v: %.0f m/s\nLaunch Margin: %s" % [
        float(metrics["wet_mass"]),
        float(metrics["dry_mass"]),
        float(metrics["fuel_mass"]),
        float(metrics["thrust"]),
        float(metrics["average_isp"]),
        float(metrics["twr"]),
        float(metrics["delta_v"]),
        "OK" if bool(metrics["liftoff_ready"]) else "Need > 1.2 TWR"
    ]

    var stage_lines: Array = []
    for summary in GameState.get_stage_summary():
        stage_lines.append("Stage %s: %s parts, %.1f kN, %.2f t fuel" % [
            int(summary["stage"]),
            int(summary["parts"]),
            float(summary["thrust"]),
            float(summary["fuel"])
        ])
    stage_summary_label.text = "No stages defined." if stage_lines.is_empty() else "\n".join(stage_lines)

    if selected_part_index < 0 or selected_part_index >= GameState.current_design.size():
        selected_part_label.text = "Click a part in the builder to inspect or edit it."
        toggle_enabled_button.disabled = true
        stage_down_button.disabled = true
        stage_up_button.disabled = true
        remove_part_button.disabled = true
        return

    var part: Dictionary = GameState.current_design[selected_part_index]
    var definition: Dictionary = GameState.get_part_def(str(part["id"]))
    selected_part_label.text = "Name: %s\nCategory: %s\nStage: %s\nEnabled: %s\nDamaged: %s\nDry Mass: %.2f t\nFuel Capacity: %.2f t\nMax Temp: %.0f C" % [
        definition["name"],
        definition["category"],
        int(part["stage"]),
        str(bool(part["enabled"])),
        str(bool(part["damaged"])),
        float(definition["dry_mass"]),
        float(definition["fuel_capacity"]),
        float(definition["max_temp"])
    ]
    toggle_enabled_button.disabled = false
    stage_down_button.disabled = false
    stage_up_button.disabled = false
    remove_part_button.disabled = false


func _switch_to_builder() -> void:
    builder_panel.visible = true
    flight_panel.visible = false
    _refresh_builder_panel()


func _switch_to_flight() -> void:
    builder_panel.visible = false
    flight_panel.visible = true
    flight_view.load_design(GameState.duplicate_design(), GameState.parts_by_id)
    flight_view.grab_focus()
    _refresh_engine_buttons()
    _refresh_flight_controls()


func _start_part_drag(part_id: String) -> void:
    _set_drag_part(part_id)


func _set_drag_part(part_id: String) -> void:
    drag_part_id = part_id
    builder_canvas.set_drag_part(drag_part_id)
    if part_id == "":
        drag_status_label.text = "Pick a part to place. Right-click or Esc cancels placement."
        return

    var definition := GameState.get_part_def(part_id)
    drag_status_label.text = "Placing: %s. Move over the stack and left-click to snap." % definition["name"]


func _on_builder_part_selected(index: int) -> void:
    selected_part_index = index
    _refresh_builder_panel()


func _on_builder_part_dropped(part_id: String, insert_index: int) -> void:
    GameState.add_part(part_id, insert_index)
    selected_part_index = insert_index
    _set_drag_part("")
    _refresh_builder_panel()


func _on_builder_cancelled() -> void:
    _set_drag_part("")


func _toggle_selected_part_enabled() -> void:
    if selected_part_index < 0:
        return
    GameState.toggle_part_enabled(selected_part_index)
    _refresh_builder_panel()


func _increase_stage() -> void:
    if selected_part_index < 0:
        return
    GameState.set_part_stage(selected_part_index, 1)
    _refresh_builder_panel()


func _decrease_stage() -> void:
    if selected_part_index < 0:
        return
    GameState.set_part_stage(selected_part_index, -1)
    _refresh_builder_panel()


func _remove_selected_part() -> void:
    if selected_part_index < 0:
        return
    GameState.remove_part(selected_part_index)
    selected_part_index = clampi(selected_part_index - 1, -1, GameState.current_design.size() - 1)
    _refresh_builder_panel()


func _reset_default_design() -> void:
    GameState.reset_design_to_default()
    selected_part_index = -1
    _set_drag_part("")
    _refresh_builder_panel()


func _clear_design() -> void:
    GameState.clear_design()
    selected_part_index = -1
    _set_drag_part("")
    _refresh_builder_panel()


func _toggle_camera_mode() -> void:
    flight_view.toggle_camera_mode()


func _advance_stage() -> void:
    flight_view.advance_stage()
    _refresh_engine_buttons()
    _refresh_flight_controls()


func _decouple_stage() -> void:
    flight_view.decouple_previous_stage()
    _refresh_engine_buttons()
    _refresh_flight_controls()


func _toggle_engine_power() -> void:
    flight_view.toggle_engines()
    _refresh_engine_buttons()
    _refresh_flight_controls()


func _warp_up() -> void:
    flight_view.adjust_time_warp(1)


func _warp_down() -> void:
    flight_view.adjust_time_warp(-1)


func _reset_flight() -> void:
    flight_view.reset_flight()
    _refresh_engine_buttons()
    _refresh_flight_controls()


func _update_flight_status(data: Dictionary) -> void:
    flight_status_label.text = "View: %s\nAlt: %.1f m\nSpeed: %.1f m/s\nVertical Speed: %.1f m/s\nDownrange: %.1f m/s\nThrottle: %.0f%%\nMass: %.2f t\nFuel: %.2f t\nActive Thrust: %.1f kN\nTWR: %.2f\nStage: %s\nWarp: %sx\nRCS: %s\nEngines: %s\nAtmosphere: %.2f\nPressure: %.2f\nGravity: %.2f m/s^2\nPeak Temp: %.1f C\nDamaged Parts: %s\nMission Time: %.1f s\nStatus: %s" % [
        data["mode"],
        float(data["altitude"]),
        float(data["speed"]),
        float(data["vertical_speed"]),
        float(data["downrange_speed"]),
        float(data["throttle"]) * 100.0,
        float(data["mass"]),
        float(data["fuel"]),
        float(data["active_thrust"]),
        float(data["twr"]),
        int(data["stage"]),
        int(data["warp"]),
        "ON" if bool(data["rcs"]) else "OFF",
        "ON" if bool(data["engines_on"]) else "OFF",
        float(data["atmosphere"]),
        float(data["pressure"]),
        float(data["gravity"]),
        float(data["temperature"]),
        int(data["damaged_parts"]),
        float(data["elapsed"]),
        "CRASHED" if bool(data["crashed"]) else ("LANDED" if bool(data["landed"]) else "FLYING")
    ]
    _refresh_engine_buttons()
    _refresh_flight_controls()


func _refresh_engine_buttons() -> void:
    for child in engine_button_container.get_children():
        child.queue_free()

    for row in flight_view.get_engine_rows():
        var button := Button.new()
        var status := "Gray" if bool(row["damaged"]) else ("Green" if bool(row["enabled"]) else "Red")
        button.text = "%s | Stage %s | %s%s" % [
            row["name"],
            int(row["stage"]),
            status,
            " | Armed" if bool(row["active_stage"]) else ""
        ]
        button.disabled = not bool(row["toggle_allowed"])
        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        _style_button(button, true)
        button.pressed.connect(_on_engine_button_pressed.bind(int(row["craft_index"])))
        engine_button_container.add_child(button)


func _on_engine_button_pressed(craft_index: int) -> void:
    flight_view.toggle_engine_state(craft_index)
    _refresh_engine_buttons()
    _refresh_flight_controls()


func _refresh_flight_controls() -> void:
    if engine_toggle_button == null or flight_view == null:
        return

    var engines_on: bool = bool(flight_view.telemetry.get("engines_on", false))
    engine_toggle_button.text = "Engine ON" if not engines_on else "Engine OFF"
    engine_toggle_button.disabled = not flight_view.has_active_stage_engines()
    next_stage_button.disabled = flight_view.stage_sequence.size() <= int(flight_view.sim["current_stage_index"]) + 1
    decouple_button.disabled = not flight_view.can_decouple()


func _make_button(text: String, callback: Callable) -> Button:
    var button := Button.new()
    button.text = text
    button.pressed.connect(callback)
    _style_button(button, false)
    return button


func _apply_ui_styles() -> void:
    add_theme_color_override("font_color", Color(0.96, 0.97, 1.0, 1.0))
    _style_labels_recursive(self)


func _style_labels_recursive(node: Node) -> void:
    if node is Label:
        var label := node as Label
        label.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0, 1.0))
    elif node is RichTextLabel:
        var rich := node as RichTextLabel
        rich.add_theme_color_override("default_color", Color(0.90, 0.93, 0.99, 1.0))
    elif node is PanelContainer:
        var panel := node as PanelContainer
        panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.10, 0.16, 0.27, 0.94)))

    for child in node.get_children():
        _style_labels_recursive(child)


func _style_button(button: Button, compact: bool) -> void:
    button.custom_minimum_size = Vector2(0.0, 34.0 if compact else 38.0)
    button.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0, 1.0))
    button.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0, 1.0))
    button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
    button.add_theme_stylebox_override("normal", _make_button_style(Color(0.16, 0.24, 0.38, 0.96), compact))
    button.add_theme_stylebox_override("hover", _make_button_style(Color(0.22, 0.32, 0.49, 0.98), compact))
    button.add_theme_stylebox_override("pressed", _make_button_style(Color(0.12, 0.18, 0.31, 1.0), compact))
    button.add_theme_stylebox_override("disabled", _make_button_style(Color(0.18, 0.20, 0.24, 0.8), compact))


func _make_button_style(color: Color, compact: bool) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.corner_radius_top_left = 6 if compact else 8
    style.corner_radius_top_right = 6 if compact else 8
    style.corner_radius_bottom_left = 6 if compact else 8
    style.corner_radius_bottom_right = 6 if compact else 8
    style.border_width_left = 1
    style.border_width_top = 1
    style.border_width_right = 1
    style.border_width_bottom = 1
    style.border_color = Color(1.0, 1.0, 1.0, 0.10)
    style.content_margin_left = 10 if compact else 14
    style.content_margin_right = 10 if compact else 14
    style.content_margin_top = 6
    style.content_margin_bottom = 6
    return style


func _make_panel_style(color: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.corner_radius_top_left = 10
    style.corner_radius_top_right = 10
    style.corner_radius_bottom_left = 10
    style.corner_radius_bottom_right = 10
    style.border_width_left = 1
    style.border_width_top = 1
    style.border_width_right = 1
    style.border_width_bottom = 1
    style.border_color = Color(1.0, 1.0, 1.0, 0.08)
    style.content_margin_left = 10
    style.content_margin_right = 10
    style.content_margin_top = 10
    style.content_margin_bottom = 10
    return style


func _ensure_input_map() -> void:
    _ensure_key_action("throttle_up", KEY_W)
    _ensure_key_action("throttle_down", KEY_S)
    _ensure_key_action("rotate_left", KEY_A)
    _ensure_key_action("rotate_right", KEY_D)
    _ensure_key_action("toggle_engines", KEY_E)
    _ensure_key_action("toggle_rcs", KEY_CTRL)
    _ensure_key_action("toggle_view_mode", KEY_TAB)
    _ensure_key_action("warp_up", KEY_PAGEUP)
    _ensure_key_action("warp_down", KEY_PAGEDOWN)
    _ensure_key_action("stage_next", KEY_N)
    _ensure_key_action("decouple_stage", KEY_X)
    _ensure_key_action("rcs_left", KEY_LEFT)
    _ensure_key_action("rcs_right", KEY_RIGHT)
    _ensure_key_action("rcs_up", KEY_UP)
    _ensure_key_action("rcs_down", KEY_DOWN)


func _ensure_key_action(action_name: String, key_code: Key) -> void:
    if not InputMap.has_action(action_name):
        InputMap.add_action(action_name)

    for event in InputMap.action_get_events(action_name):
        if event is InputEventKey and event.physical_keycode == key_code:
            return

    var input_event := InputEventKey.new()
    input_event.physical_keycode = key_code
    InputMap.action_add_event(action_name, input_event)

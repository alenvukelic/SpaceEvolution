extends Control

signal part_selected(index: int)
signal part_dropped(part_id: String, insert_index: int)
signal placement_cancelled

const PART_SPACING := 14.0
const PADDING := 42.0

var parts_by_id: Dictionary = {}
var design: Array = []
var selected_index := -1
var drag_part_id := ""
var hover_insert_index := -1
var mouse_position: Vector2 = Vector2.ZERO


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    custom_minimum_size = Vector2(540.0, 620.0)


func set_design(new_design: Array, new_parts_by_id: Dictionary) -> void:
    design.clear()
    for part in new_design:
        design.append(part.duplicate(true))
    parts_by_id = new_parts_by_id
    _update_hover(mouse_position)
    queue_redraw()


func set_selected_part(index: int) -> void:
    selected_index = index
    queue_redraw()


func set_drag_part(part_id: String) -> void:
    drag_part_id = part_id
    _update_hover(mouse_position)
    queue_redraw()


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion:
        mouse_position = event.position
        _update_hover(event.position)
        queue_redraw()
        return

    if event is InputEventMouseButton and event.pressed:
        mouse_position = event.position
        if event.button_index == MOUSE_BUTTON_LEFT:
            if drag_part_id != "" and hover_insert_index >= 0:
                part_dropped.emit(drag_part_id, hover_insert_index)
            else:
                part_selected.emit(_part_index_at_position(event.position))
            return

        if event.button_index == MOUSE_BUTTON_RIGHT and drag_part_id != "":
            placement_cancelled.emit()


func _draw() -> void:
    var canvas_rect := Rect2(Vector2.ZERO, size)
    draw_rect(canvas_rect, Color(0.23, 0.39, 0.66, 1.0), true)
    _draw_grid(canvas_rect)

    var insert_lines := _get_insert_lines()
    if drag_part_id != "" and hover_insert_index >= 0 and hover_insert_index < insert_lines.size():
        _draw_drop_preview(insert_lines[hover_insert_index])

    var font := get_theme_default_font()
    if font != null and design.is_empty():
        draw_string(font, Vector2(44.0, 54.0), "Select a part on the left and click to snap it into the stack.", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18)

    for item in _get_rects():
        var part: Dictionary = design[item["index"]]
        var definition: Dictionary = parts_by_id.get(str(part["id"]), {})
        var rect: Rect2 = item["rect"]
        _draw_part_visual(rect, definition, part)

        if item["index"] == selected_index:
            draw_rect(rect.grow(4.0), Color(0.98, 0.83, 0.33, 1.0), false, 3.0)

        if font != null:
            var label: String = "S%s" % [str(part["stage"])]
            draw_string(font, rect.position + Vector2(2.0, -4.0), label, HORIZONTAL_ALIGNMENT_LEFT, 30.0, 13)


func _draw_grid(canvas_rect: Rect2) -> void:
    var grid_color := Color(1.0, 1.0, 1.0, 0.09)
    var step := 28.0
    var x := 0.0
    while x <= canvas_rect.size.x:
        draw_line(Vector2(x, 0.0), Vector2(x, canvas_rect.size.y), grid_color, 1.0)
        x += step

    var y := 0.0
    while y <= canvas_rect.size.y:
        draw_line(Vector2(0.0, y), Vector2(canvas_rect.size.x, y), grid_color, 1.0)
        y += step

    var stack_x: float = size.x * 0.58
    draw_line(Vector2(stack_x, PADDING), Vector2(stack_x, size.y - PADDING), Color(0.78, 0.88, 1.0, 0.18), 2.0)


func _draw_drop_preview(line_y: float) -> void:
    draw_line(Vector2(size.x * 0.35, line_y), Vector2(size.x * 0.8, line_y), Color(0.45, 0.93, 0.73, 0.95), 3.0)

    var definition: Dictionary = parts_by_id.get(drag_part_id, {})
    if definition.is_empty():
        return

    var part_size: Array = definition.get("size", [48, 48])
    var rect := Rect2(
        Vector2(size.x * 0.58 - float(part_size[0]) * 0.5, line_y - float(part_size[1]) - PART_SPACING * 0.5),
        Vector2(float(part_size[0]), float(part_size[1]))
    )
    draw_rect(rect, Color(1.0, 1.0, 1.0, 0.18), true)
    draw_rect(rect, Color(1, 1, 1, 0.35), false, 2.0)


func _get_rects() -> Array:
    var rects: Array = []
    var total_height := 0.0
    for part in design:
        var definition: Dictionary = parts_by_id.get(str(part["id"]), {})
        var part_size: Array = definition.get("size", [48, 48])
        total_height += float(part_size[1])
    if not design.is_empty():
        total_height += PART_SPACING * float(design.size() - 1)

    var center_x: float = size.x * 0.58
    var current_y: float = size.y * 0.5 + total_height * 0.5
    for index in range(design.size()):
        var definition: Dictionary = parts_by_id.get(str(design[index]["id"]), {})
        var part_size: Array = definition.get("size", [48, 48])
        current_y -= float(part_size[1])
        var rect := Rect2(
            Vector2(center_x - float(part_size[0]) * 0.5, current_y),
            Vector2(float(part_size[0]), float(part_size[1]))
        )
        rects.append({"index": index, "rect": rect})
        current_y -= PART_SPACING
    return rects


func _get_insert_lines() -> Array:
    var lines: Array = []
    var rects := _get_rects()
    if rects.is_empty():
        lines.append(size.y * 0.5 + 24.0)
        return lines

    lines.append((rects[0]["rect"] as Rect2).end.y + PART_SPACING * 0.5)
    for item in rects:
        var rect: Rect2 = item["rect"]
        lines.append(rect.position.y - PART_SPACING * 0.5)
    return lines


func _part_index_at_position(pos: Vector2) -> int:
    for item in _get_rects():
        var rect: Rect2 = item["rect"]
        if rect.has_point(pos):
            return int(item["index"])
    return -1


func _update_hover(pos: Vector2) -> void:
    if drag_part_id == "":
        hover_insert_index = -1
        return

    var insert_lines := _get_insert_lines()
    if insert_lines.is_empty():
        hover_insert_index = -1
        return

    var closest_index := 0
    var closest_distance := INF
    for index in range(insert_lines.size()):
        var distance: float = abs(insert_lines[index] - pos.y)
        if distance < closest_distance:
            closest_distance = distance
            closest_index = index
    hover_insert_index = closest_index


func _part_color(category: String) -> Color:
    match category:
        "engine":
            return Color(0.95, 0.42, 0.30, 1.0)
        "fuel_tank":
            return Color(0.33, 0.59, 0.95, 1.0)
        "command":
            return Color(0.72, 0.63, 0.95, 1.0)
        "decoupler":
            return Color(0.94, 0.78, 0.37, 1.0)
        "heat_shield":
            return Color(0.94, 0.49, 0.36, 1.0)
        "nose_cone", "fairing":
            return Color(0.78, 0.83, 0.91, 1.0)
        "solar_panel":
            return Color(0.34, 0.82, 0.57, 1.0)
        "landing_leg":
            return Color(0.80, 0.58, 0.38, 1.0)
        "rcs":
            return Color(0.40, 0.86, 0.90, 1.0)
        "docking_port":
            return Color(0.83, 0.84, 0.90, 1.0)
        _:
            return Color(0.52, 0.57, 0.66, 1.0)


func _draw_part_visual(rect: Rect2, definition: Dictionary, part: Dictionary) -> void:
    var category: String = str(definition.get("category", "structural"))
    var is_enabled: bool = bool(part.get("enabled", true))
    var is_damaged: bool = bool(part.get("damaged", false))
    var shell: Color = Color(0.93, 0.94, 0.96, 1.0)
    var trim: Color = Color(0.72, 0.75, 0.80, 1.0)
    var dark: Color = Color(0.24, 0.25, 0.28, 1.0)

    if not is_enabled:
        shell = shell.darkened(0.22)
        trim = trim.darkened(0.22)
    if is_damaged:
        shell = Color(0.48, 0.49, 0.52, 1.0)
        trim = Color(0.33, 0.34, 0.36, 1.0)
        dark = Color(0.24, 0.24, 0.25, 1.0)

    match category:
        "fuel_tank", "structural", "solar_panel", "rcs", "docking_port":
            _draw_cylindrical_module(rect, shell, trim)
        "engine":
            _draw_engine_module(rect, shell, trim, dark)
        "command":
            _draw_command_module(rect, shell, trim, dark)
        "nose_cone", "fairing":
            _draw_nose_module(rect, shell, trim)
        "heat_shield":
            _draw_heat_shield(rect, trim, dark)
        "decoupler":
            _draw_decoupler(rect, trim)
        "landing_leg":
            _draw_engine_module(rect, shell, trim, dark)
        _:
            _draw_cylindrical_module(rect, shell, trim)


func _draw_cylindrical_module(rect: Rect2, shell: Color, trim: Color) -> void:
    var outer := rect.grow(-1.0)
    draw_rect(outer, Color(0.83, 0.85, 0.89, 1.0), true)
    draw_rect(Rect2(outer.position + Vector2(outer.size.x * 0.18, 0.0), Vector2(outer.size.x * 0.64, outer.size.y)), shell, true)
    draw_rect(Rect2(outer.position + Vector2(outer.size.x * 0.08, 0.0), Vector2(outer.size.x * 0.10, outer.size.y)), trim, true)
    draw_rect(Rect2(outer.position + Vector2(outer.size.x * 0.82, 0.0), Vector2(outer.size.x * 0.10, outer.size.y)), trim, true)
    draw_line(outer.position + Vector2(0.0, 3.0), outer.position + Vector2(outer.size.x, 3.0), Color(1.0, 1.0, 1.0, 0.45), 2.0)
    draw_line(outer.position + Vector2(0.0, outer.size.y - 3.0), outer.position + Vector2(outer.size.x, outer.size.y - 3.0), Color(0.55, 0.58, 0.64, 0.8), 2.0)


func _draw_nose_module(rect: Rect2, shell: Color, trim: Color) -> void:
    var base_y := rect.position.y + rect.size.y
    var nose := PackedVector2Array([
        Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y),
        Vector2(rect.position.x + rect.size.x * 0.86, base_y),
        Vector2(rect.position.x + rect.size.x * 0.14, base_y)
    ])
    draw_colored_polygon(nose, shell)
    draw_line(Vector2(rect.position.x + rect.size.x * 0.2, base_y - 2.0), Vector2(rect.position.x + rect.size.x * 0.8, base_y - 2.0), trim, 2.0)


func _draw_command_module(rect: Rect2, shell: Color, trim: Color, dark: Color) -> void:
    var body_height := rect.size.y * 0.72
    var body_rect := Rect2(rect.position + Vector2(rect.size.x * 0.18, rect.size.y - body_height), Vector2(rect.size.x * 0.64, body_height))
    _draw_cylindrical_module(body_rect, shell, trim)
    var cap := PackedVector2Array([
        Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y),
        Vector2(rect.position.x + rect.size.x * 0.82, body_rect.position.y + 4.0),
        Vector2(rect.position.x + rect.size.x * 0.18, body_rect.position.y + 4.0)
    ])
    draw_colored_polygon(cap, dark)
    draw_line(Vector2(rect.position.x + rect.size.x * 0.25, body_rect.position.y + 5.0), Vector2(rect.position.x + rect.size.x * 0.75, body_rect.position.y + 5.0), Color(1, 1, 1, 0.18), 2.0)


func _draw_engine_module(rect: Rect2, shell: Color, trim: Color, dark: Color) -> void:
    var top_height := rect.size.y * 0.34
    var neck_rect := Rect2(rect.position + Vector2(rect.size.x * 0.26, 0.0), Vector2(rect.size.x * 0.48, top_height))
    _draw_cylindrical_module(neck_rect, shell, trim)
    var bell := PackedVector2Array([
        Vector2(rect.position.x + rect.size.x * 0.32, rect.position.y + top_height),
        Vector2(rect.position.x + rect.size.x * 0.68, rect.position.y + top_height),
        Vector2(rect.position.x + rect.size.x * 0.82, rect.position.y + rect.size.y),
        Vector2(rect.position.x + rect.size.x * 0.18, rect.position.y + rect.size.y)
    ])
    draw_colored_polygon(bell, dark)
    draw_line(Vector2(rect.position.x + rect.size.x * 0.22, rect.position.y + rect.size.y - 1.0), Vector2(rect.position.x + rect.size.x * 0.78, rect.position.y + rect.size.y - 1.0), Color(0.02, 0.02, 0.03, 0.65), 2.0)


func _draw_heat_shield(rect: Rect2, trim: Color, dark: Color) -> void:
    var poly := PackedVector2Array([
        Vector2(rect.position.x, rect.position.y + rect.size.y * 0.65),
        Vector2(rect.position.x + rect.size.x * 0.08, rect.position.y + rect.size.y),
        Vector2(rect.position.x + rect.size.x * 0.92, rect.position.y + rect.size.y),
        Vector2(rect.position.x + rect.size.x, rect.position.y + rect.size.y * 0.65),
        Vector2(rect.position.x + rect.size.x * 0.82, rect.position.y),
        Vector2(rect.position.x + rect.size.x * 0.18, rect.position.y)
    ])
    draw_colored_polygon(poly, dark)
    draw_line(Vector2(rect.position.x + rect.size.x * 0.12, rect.position.y + rect.size.y * 0.2), Vector2(rect.position.x + rect.size.x * 0.88, rect.position.y + rect.size.y * 0.2), trim, 2.0)


func _draw_decoupler(rect: Rect2, trim: Color) -> void:
    var band := rect.grow(-1.0)
    draw_rect(band, trim.darkened(0.15), true)
    draw_line(band.position + Vector2(0.0, band.size.y * 0.35), band.position + Vector2(band.size.x, band.size.y * 0.35), Color(1.0, 1.0, 1.0, 0.35), 2.0)
    draw_line(band.position + Vector2(0.0, band.size.y * 0.7), band.position + Vector2(band.size.x, band.size.y * 0.7), Color(0.25, 0.27, 0.31, 0.6), 2.0)

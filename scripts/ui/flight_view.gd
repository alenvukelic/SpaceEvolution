extends Control

signal telemetry_changed(data: Dictionary)

const EARTH_RADIUS := 6000.0
const ATMOSPHERE_HEIGHT := 1800.0
const G0 := 9.81
const TIME_WARP_VALUES := [1.0, 2.0, 4.0, 8.0, 16.0]
const SPACECRAFT_ZOOM_MIN := 0.45
const SPACECRAFT_ZOOM_MAX := 2.4
const ORBITAL_ZOOM_MIN := 0.00035
const ORBITAL_ZOOM_MAX := 0.0022

var parts_by_id: Dictionary = {}
var craft_parts: Array = []
var stage_sequence: Array = []
var telemetry: Dictionary = {}
var sim := {
    "position": Vector2.ZERO,
    "velocity": Vector2.ZERO,
    "angle": 0.0,
    "angular_velocity": 0.0,
    "throttle": 0.0,
    "engines_on": false,
    "rcs_on": false,
    "warp_index": 0,
    "current_stage_index": 0,
    "current_stage": 0,
    "map_mode": false,
    "elapsed": 0.0,
    "fuel_mass": 0.0,
    "dry_mass": 0.0,
    "landed": true,
    "crashed": false
}

var spacecraft_zoom := 1.0
var orbital_zoom := 0.00055
var orbital_pan: Vector2 = Vector2.ZERO
var is_panning := false
var last_mouse_position: Vector2 = Vector2.ZERO
var predicted_path: PackedVector2Array = []
var prediction_accumulator := 0.0


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    focus_mode = Control.FOCUS_ALL
    custom_minimum_size = Vector2(900.0, 680.0)
    _emit_telemetry()


func load_design(new_design: Array, new_parts_by_id: Dictionary) -> void:
    parts_by_id = new_parts_by_id
    craft_parts.clear()

    for part in new_design:
        var instance: Dictionary = part.duplicate(true)
        instance["temperature"] = 20.0
        instance["damaged"] = false
        craft_parts.append(instance)

    _rebuild_stage_sequence()
    reset_flight()


func reset_flight() -> void:
    var dry_mass := 0.0
    var fuel_mass := 0.0
    for part in craft_parts:
        var definition: Dictionary = parts_by_id.get(str(part["id"]), {})
        dry_mass += float(definition.get("dry_mass", 0.0))
        fuel_mass += float(definition.get("fuel_capacity", 0.0))
        part["temperature"] = 20.0
        part["damaged"] = false

    sim["position"] = Vector2(0.0, -EARTH_RADIUS)
    sim["velocity"] = Vector2.ZERO
    sim["angle"] = 0.0
    sim["angular_velocity"] = 0.0
    sim["throttle"] = 0.0
    sim["engines_on"] = false
    sim["rcs_on"] = false
    sim["warp_index"] = 0
    sim["current_stage_index"] = 0
    sim["current_stage"] = stage_sequence[0] if not stage_sequence.is_empty() else 0
    sim["map_mode"] = false
    sim["elapsed"] = 0.0
    sim["fuel_mass"] = fuel_mass
    sim["dry_mass"] = dry_mass
    sim["landed"] = true
    sim["crashed"] = false

    spacecraft_zoom = 1.0
    orbital_zoom = 0.00055
    orbital_pan = Vector2.ZERO
    prediction_accumulator = 0.0
    _update_prediction()
    _emit_telemetry()
    queue_redraw()


func toggle_camera_mode() -> void:
    sim["map_mode"] = not bool(sim["map_mode"])
    queue_redraw()


func advance_stage() -> void:
    if sim["current_stage_index"] >= stage_sequence.size() - 1:
        return

    sim["current_stage_index"] += 1
    sim["current_stage"] = stage_sequence[sim["current_stage_index"]]
    sim["engines_on"] = false
    _emit_telemetry()


func decouple_previous_stage() -> void:
    if not can_decouple():
        return

    var current_stage: int = int(sim["current_stage"])
    var retained_parts: Array = []
    for part in craft_parts:
        if int(part["stage"]) >= current_stage:
            retained_parts.append(part)

    craft_parts = retained_parts
    _rebuild_stage_sequence()
    sim["current_stage_index"] = max(stage_sequence.find(current_stage), 0)
    sim["current_stage"] = current_stage
    _recalculate_vehicle_mass()
    _update_prediction()
    _emit_telemetry()
    queue_redraw()


func toggle_engines() -> void:
    if not has_active_stage_engines():
        sim["engines_on"] = false
        _emit_telemetry()
        return

    sim["engines_on"] = not bool(sim["engines_on"])
    _emit_telemetry()


func has_active_stage_engines() -> bool:
    for part in craft_parts:
        var definition: Dictionary = parts_by_id.get(str(part["id"]), {})
        if definition.get("category", "") != "engine":
            continue
        if int(part["stage"]) != int(sim["current_stage"]):
            continue
        if bool(part["enabled"]) and not bool(part["damaged"]):
            return true
    return false


func can_decouple() -> bool:
    if int(sim["current_stage_index"]) <= 0:
        return false

    var current_stage: int = int(sim["current_stage"])
    for part in craft_parts:
        if int(part["stage"]) < current_stage:
            return true
    return false


func adjust_time_warp(delta_index: int) -> void:
    sim["warp_index"] = clampi(int(sim["warp_index"]) + delta_index, 0, TIME_WARP_VALUES.size() - 1)
    _emit_telemetry()


func toggle_engine_state(craft_index: int) -> void:
    if craft_index < 0 or craft_index >= craft_parts.size():
        return

    var definition: Dictionary = parts_by_id.get(str(craft_parts[craft_index]["id"]), {})
    if definition.get("category", "") != "engine":
        return
    if bool(craft_parts[craft_index]["damaged"]):
        return
    if int(craft_parts[craft_index]["stage"]) != int(sim["current_stage"]):
        return

    craft_parts[craft_index]["enabled"] = not bool(craft_parts[craft_index]["enabled"])
    if not has_active_stage_engines():
        sim["engines_on"] = false
    _emit_telemetry()


func get_engine_rows() -> Array:
    var rows: Array = []
    for index in range(craft_parts.size()):
        var part: Dictionary = craft_parts[index]
        var definition: Dictionary = parts_by_id.get(str(part["id"]), {})
        if definition.get("category", "") != "engine":
            continue
        rows.append({
            "craft_index": index,
            "name": definition.get("name", part["id"]),
            "stage": int(part["stage"]),
            "enabled": bool(part["enabled"]),
            "damaged": bool(part["damaged"]),
            "active_stage": int(part["stage"]) == int(sim["current_stage"]),
            "toggle_allowed": int(part["stage"]) == int(sim["current_stage"]) and not bool(part["damaged"])
        })
    return rows


func _process(delta: float) -> void:
    if craft_parts.is_empty():
        return

    var warp: float = float(TIME_WARP_VALUES[int(sim["warp_index"])])
    var step_count := int(max(1.0, warp))
    var step_delta: float = delta * warp / float(step_count)

    for _step in range(step_count):
        _simulation_step(step_delta)

    prediction_accumulator += delta
    if prediction_accumulator >= 0.2:
        prediction_accumulator = 0.0
        _update_prediction()

    _emit_telemetry()
    queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("toggle_engines"):
        toggle_engines()
        get_viewport().set_input_as_handled()
        return

    if event.is_action_pressed("toggle_rcs"):
        sim["rcs_on"] = not bool(sim["rcs_on"])
        get_viewport().set_input_as_handled()
        return

    if event.is_action_pressed("toggle_view_mode"):
        toggle_camera_mode()
        get_viewport().set_input_as_handled()
        return

    if event.is_action_pressed("stage_next"):
        advance_stage()
        get_viewport().set_input_as_handled()
        return

    if event.is_action_pressed("decouple_stage"):
        decouple_previous_stage()
        get_viewport().set_input_as_handled()
        return

    if event.is_action_pressed("warp_up"):
        adjust_time_warp(1)
        get_viewport().set_input_as_handled()
        return

    if event.is_action_pressed("warp_down"):
        adjust_time_warp(-1)
        get_viewport().set_input_as_handled()
        return

    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
            _adjust_zoom(1.12, event.position)
        elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
            _adjust_zoom(1.0 / 1.12, event.position)
        elif event.button_index == MOUSE_BUTTON_MIDDLE:
            is_panning = event.pressed
            last_mouse_position = event.position

    if event is InputEventMouseMotion and is_panning:
        var delta_pos: Vector2 = event.position - last_mouse_position
        last_mouse_position = event.position
        if bool(sim["map_mode"]):
            orbital_pan -= delta_pos / orbital_zoom
        elif spacecraft_zoom > 1.0:
            var view_center: Vector2 = size * 0.5
            var offset: Vector2 = (event.position - view_center) / spacecraft_zoom
            var current_pos: Vector2 = sim["position"]
            current_pos += offset
            sim["position"] = current_pos


func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.08, 1.0), true)

    if bool(sim["map_mode"]):
        _draw_orbital_view()
    else:
        _draw_spacecraft_view()

    _draw_hud_overlay()


func _simulation_step(delta: float) -> void:
    if bool(sim["crashed"]):
        return

    var throttle_delta: float = Input.get_action_strength("throttle_up") - Input.get_action_strength("throttle_down")
    sim["throttle"] = clamp(float(sim["throttle"]) + throttle_delta * delta * 0.55, 0.0, 1.0)

    var pitch_input: float = Input.get_action_strength("rotate_right") - Input.get_action_strength("rotate_left")
    var translation_input: Vector2 = Vector2(
        Input.get_action_strength("rcs_right") - Input.get_action_strength("rcs_left"),
        Input.get_action_strength("rcs_down") - Input.get_action_strength("rcs_up")
    )

    var mass: float = _current_mass()
    var forward: Vector2 = Vector2.UP.rotated(float(sim["angle"]))
    var right: Vector2 = forward.orthogonal()
    var radius: float = max(1.0, (sim["position"] as Vector2).length())
    var altitude: float = radius - EARTH_RADIUS
    var density: float = _air_density(altitude)

    var engine_data: Dictionary = _active_engine_data()
    var thrust_total: float = float(engine_data["thrust"]) if bool(sim["engines_on"]) else 0.0
    var average_isp: float = float(engine_data["isp"])

    # Fuel consumption disabled for testing
    # if thrust_total > 0.0 and float(sim["fuel_mass"]) > 0.0:
    #     var fuel_rate: float = thrust_total / max(average_isp * G0, 0.001)
    #     var requested_fuel: float = fuel_rate * delta * float(sim["throttle"])
    #     var available_ratio: float = min(1.0, float(sim["fuel_mass"]) / max(requested_fuel, 0.0001))
    #     sim["fuel_mass"] = max(0.0, float(sim["fuel_mass"]) - requested_fuel)
    #     thrust_total *= available_ratio
    # else:
    #     thrust_total = 0.0

    if thrust_total > 0.0 and float(sim["fuel_mass"]) <= 0.0:
        thrust_total = 0.0

    var engine_torque: float = pitch_input * thrust_total * float(sim["throttle"]) * 0.012
    var rcs_torque: float = pitch_input * (6.0 if bool(sim["rcs_on"]) else 0.0)
    sim["angular_velocity"] = float(sim["angular_velocity"]) + (engine_torque + rcs_torque) / max(mass, 0.1) * delta
    sim["angular_velocity"] *= clamp(1.0 - delta * 0.35, 0.0, 1.0)
    sim["angle"] = float(sim["angle"]) + float(sim["angular_velocity"]) * delta

    var gravity_accel: Vector2 = Vector2.DOWN * G0
    var thrust_accel: Vector2 = forward * (thrust_total * float(sim["throttle"]) / max(mass, 0.1))
    var rcs_accel: Vector2 = Vector2.ZERO
    if bool(sim["rcs_on"]):
        rcs_accel = (right * translation_input.x + forward * -translation_input.y).limit_length(1.0) * 2.6 / max(mass * 0.35, 0.2)

    var velocity: Vector2 = sim["velocity"]
    var speed: float = velocity.length()
    var drag_accel: Vector2 = Vector2.ZERO
    if speed > 0.01 and density > 0.0:
        var heading_alignment: float = abs(velocity.normalized().dot(forward))
        var cross_section: float = lerp(1.45, 0.58, heading_alignment)
        var drag_coeff: float = _average_drag_modifier() * cross_section
        drag_accel = -velocity.normalized() * density * speed * speed * drag_coeff * 0.0000014 / max(mass, 0.1)

    var was_landed: bool = bool(sim["landed"])
    var moving_up: bool = velocity.y < 0  # negative Y = up on screen

    if was_landed:
        # On ground: NO gravity, only thrust accelerates the rocket
        velocity += (thrust_accel + rcs_accel) * delta
    else:
        # In air: gravity always pulls down (positive Y)
        if moving_up:
            # Going up - can still add thrust but gravity reduces it
            velocity += (thrust_accel - gravity_accel + rcs_accel + drag_accel) * delta
        else:
            # Falling down - gravity accelerates the fall
            velocity += (-gravity_accel + thrust_accel + rcs_accel + drag_accel) * delta

    var position: Vector2 = sim["position"]
    position += velocity * delta

    radius = max(1.0, position.length())
    altitude = radius - EARTH_RADIUS

    if altitude <= 0.0:
        position = Vector2(0.0, -EARTH_RADIUS)
        # Ground collision
        if velocity.y < -2.0:
            # Moving up fast enough - take off!
            sim["landed"] = false
        elif velocity.y > 2.0:
            # Falling fast - crash or land
            if velocity.length() > 28.0:
                sim["crashed"] = true
            sim["landed"] = true
            velocity = Vector2.ZERO
        elif moving_up:
            # Slow upward - keep going
            sim["landed"] = false
        else:
            # Stationary on ground
            sim["landed"] = true
            velocity = Vector2.ZERO
    else:
        sim["landed"] = false

    sim["position"] = position
    sim["velocity"] = velocity
    sim["elapsed"] = float(sim["elapsed"]) + delta

    _update_thermal_state(delta)


func _update_thermal_state(delta: float) -> void:
    var velocity: Vector2 = sim["velocity"]
    var speed: float = velocity.length()
    var altitude: float = (sim["position"] as Vector2).length() - EARTH_RADIUS
    var density: float = _air_density(altitude)
    var forward: Vector2 = Vector2.UP.rotated(float(sim["angle"]))
    var heading: Vector2 = Vector2.ZERO if speed < 0.01 else velocity.normalized()
    var nose_alignment: float = (heading.dot(forward) + 1.0) * 0.5
    var top_index := craft_parts.size() - 1
    var top_part: Dictionary = craft_parts[top_index] if top_index >= 0 else {}
    var top_definition: Dictionary = parts_by_id.get(str(top_part.get("id", "")), {})
    var top_is_heat_shield: bool = top_definition.get("category", "") == "heat_shield"

    var base_heat: float = density * speed * speed * 0.00023
    for index in range(craft_parts.size()):
        var part: Dictionary = craft_parts[index]
        var definition: Dictionary = parts_by_id.get(str(part["id"]), {})
        var exposure_top: float = float(index) / max(1.0, float(craft_parts.size() - 1))
        var exposure_bottom: float = 1.0 - exposure_top
        var exposure: float = lerp(exposure_bottom, exposure_top, nose_alignment)
        var shield_factor: float = 1.0
        if top_is_heat_shield and nose_alignment > 0.55 and index < top_index:
            shield_factor = 0.35

        var engine_heat: float = 0.0
        if definition.get("category", "") == "engine" and bool(sim["engines_on"]):
            engine_heat = 70.0 * float(sim["throttle"])

        var cooling: float = 8.0 + (1.0 - density) * 2.0
        part["temperature"] = max(20.0, float(part["temperature"]) + (base_heat * (0.4 + exposure) * shield_factor + engine_heat - cooling) * delta)
        if float(part["temperature"]) >= float(definition.get("max_temp", 200.0)):
            part["damaged"] = true
            part["enabled"] = false


func _emit_telemetry() -> void:
    var position: Vector2 = sim["position"]
    var velocity: Vector2 = sim["velocity"]
    var altitude: float = max(position.length() - EARTH_RADIUS, 0.0)
    var mass: float = _current_mass()
    var thrust_data: Dictionary = _active_engine_data()
    var active_thrust: float = float(thrust_data["thrust"]) if bool(sim["engines_on"]) else 0.0
    var highest_temp := 20.0
    var damaged_parts := 0
    for part in craft_parts:
        highest_temp = max(highest_temp, float(part["temperature"]))
        if bool(part["damaged"]):
            damaged_parts += 1

    telemetry = {
        "mode": "Orbital View" if bool(sim["map_mode"]) else "Spacecraft View",
        "altitude": altitude,
        "speed": velocity.length(),
        "vertical_speed": velocity.dot(position.normalized()),
        "downrange_speed": (velocity - position.normalized() * velocity.dot(position.normalized())).length(),
        "throttle": float(sim["throttle"]),
        "mass": mass,
        "fuel": float(sim["fuel_mass"]),
        "active_thrust": active_thrust * float(sim["throttle"]),
        "twr": active_thrust / max(mass * G0, 0.001),
        "stage": int(sim["current_stage"]),
        "warp": TIME_WARP_VALUES[int(sim["warp_index"])],
        "rcs": bool(sim["rcs_on"]),
        "engines_on": bool(sim["engines_on"]),
        "temperature": highest_temp,
        "damaged_parts": damaged_parts,
        "atmosphere": _air_density(altitude),
        "pressure": _air_density(altitude),
        "gravity": G0 * pow(EARTH_RADIUS / max(position.length(), 1.0), 2.0),
        "elapsed": float(sim["elapsed"]),
        "crashed": bool(sim["crashed"]),
        "landed": bool(sim["landed"])
    }
    telemetry_changed.emit(telemetry)


func _update_prediction() -> void:
    predicted_path.clear()

    var position: Vector2 = sim["position"]
    var velocity: Vector2 = sim["velocity"]
    var path := PackedVector2Array()
    for _step in range(220):
        var radius: float = max(1.0, position.length())
        var gravity_accel: Vector2 = -position.normalized() * G0 * pow(EARTH_RADIUS / radius, 2.0)
        velocity += gravity_accel * 3.0
        position += velocity * 3.0
        if position.length() <= EARTH_RADIUS:
            break
        path.append(position)
    predicted_path = path


func _draw_spacecraft_view() -> void:
    var view_rect := Rect2(Vector2.ZERO, size)
    var altitude: float = max((sim["position"] as Vector2).length() - EARTH_RADIUS, 0.0)
    var density: float = _air_density(altitude)
    var altitude_factor: float = clamp(altitude / 1500.0, 0.0, 1.0)
    var sky_top := Color(0.01, 0.02, 0.05, 1.0).lerp(Color(0.0, 0.0, 0.08, 1.0), altitude_factor)
    var sky_bottom := Color(0.36, 0.66, 0.98, 1.0).lerp(Color(0.12, 0.22, 0.42, 1.0), altitude_factor * 0.8)
    _draw_vertical_gradient(view_rect, sky_top, sky_bottom, 16)

    var craft_scale: float = 2.1 * spacecraft_zoom
    var craft_dimensions: Dictionary = _get_craft_draw_dimensions(craft_scale)

    var ground_y: float = size.y * 0.88
    if altitude > 5.0:
        ground_y = clamp(size.y * 0.88 - altitude * 0.15 * spacecraft_zoom, size.y * 0.25, size.y * 0.92)

    var craft_center: Vector2 = size * Vector2(0.50, 0.42)

    # Always position rocket on ground when landed (not floating in air)
    if bool(sim["landed"]):
        var rocket_bottom_y: float = ground_y - 4.0
        var total_visual_height: float = float(craft_dimensions["total_height"])
        craft_center.y = rocket_bottom_y - total_visual_height * 0.5

    var stars_alpha: float = clamp(1.0 - density * 1.2, 0.0, 1.0)
    for star_index in range(22):
        var star := Vector2(
            fmod(57.0 + float(star_index) * 83.0 + float(sim["elapsed"]) * 0.3, size.x),
            fmod(43.0 + float(star_index) * 61.0, size.y * 0.72)
        )
        var twinkle := 0.7 + 0.3 * sin(float(star_index) + float(sim["elapsed"]) * 2.0)
        draw_circle(star, 1.0 + float(star_index % 3) * 0.5, Color(1.0, 1.0, 1.0, (0.4 + 0.15 * float(star_index % 3)) * stars_alpha * twinkle))

    var show_ground: bool = density > 0.001 or altitude < 100.0
    if show_ground:
        _draw_vertical_gradient(Rect2(Vector2(0.0, ground_y), Vector2(size.x, size.y - ground_y)), Color(0.22, 0.20, 0.18, 1.0).lerp(Color(0.42, 0.38, 0.32, 1.0), clamp(density * 2.0, 0.0, 1.0)), Color(0.50, 0.45, 0.38, 1.0), 10)
        draw_line(Vector2(0.0, ground_y), Vector2(size.x, ground_y), Color(0.78, 0.72, 0.62, 0.5), 2.5)
        if altitude < 80.0:
            _draw_launch_pad(craft_center.x, ground_y, float(craft_dimensions["max_width"]))
        else:
            for i in range(5):
                var marker_x := (float(i) / 5.0) * size.x + 50.0
                draw_circle(Vector2(marker_x, ground_y + 4.0), 2.0, Color(0.5, 0.48, 0.42, 0.6))

    _draw_craft_shape(craft_center, craft_scale)

    var velocity_tip := craft_center + (sim["velocity"] as Vector2) * 0.15 * spacecraft_zoom
    draw_line(craft_center, velocity_tip, Color(0.40, 0.90, 0.95, 0.9), 2.0)


func _draw_orbital_view() -> void:
    var center := size * 0.5
    var body_radius := EARTH_RADIUS * orbital_zoom
    var atmosphere_radius := (EARTH_RADIUS + ATMOSPHERE_HEIGHT) * orbital_zoom
    var orbit_center := center - orbital_pan * orbital_zoom

    draw_circle(orbit_center, atmosphere_radius, Color(0.17, 0.32, 0.56, 0.16))
    draw_circle(orbit_center, body_radius, Color(0.15, 0.25, 0.52, 1.0))
    draw_arc(orbit_center, body_radius, 0.0, TAU, 72, Color(0.55, 0.74, 0.95, 0.6), 2.0)

    if predicted_path.size() > 1:
        var screen_points := PackedVector2Array()
        for point in predicted_path:
            screen_points.append(orbit_center + point * orbital_zoom)
        draw_polyline(screen_points, Color(0.46, 0.95, 0.74, 0.9), 2.0)

    var craft_pos := orbit_center + (sim["position"] as Vector2) * orbital_zoom
    draw_circle(craft_pos, 5.0, Color(1.0, 0.86, 0.38, 1.0))
    draw_line(orbit_center, craft_pos, Color(1.0, 1.0, 1.0, 0.08), 1.0)

    var apoapsis := _find_extreme_prediction(true)
    var periapsis := _find_extreme_prediction(false)
    var font: Font = get_theme_default_font()
    if font != null:
        if apoapsis != Vector2.ZERO:
            draw_string(font, orbit_center + apoapsis * orbital_zoom + Vector2(8.0, -8.0), "Ap", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16)
        if periapsis != Vector2.ZERO:
            draw_string(font, orbit_center + periapsis * orbital_zoom + Vector2(8.0, 18.0), "Pe", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16)


func _draw_craft_shape(center: Vector2, scale: float) -> void:
    var total_height := 0.0
    for part in craft_parts:
        var definition: Dictionary = parts_by_id.get(str(part["id"]), {})
        var part_size: Array = definition.get("size", [48, 48])
        total_height += float(part_size[1])
    total_height += float(max(0, craft_parts.size() - 1)) * 8.0

    var angle := float(sim["angle"])
    var up := Vector2.UP.rotated(angle)
    var right := up.orthogonal()
    var cursor := center + up * total_height * 0.5 * scale

    for index in range(craft_parts.size() - 1, -1, -1):
        var part: Dictionary = craft_parts[index]
        var definition: Dictionary = parts_by_id.get(str(part["id"]), {})
        var part_size: Array = definition.get("size", [48, 48])
        var width := float(part_size[0]) * 0.32 * scale
        var height := float(part_size[1]) * 0.32 * scale
        var part_center := cursor - up * height * 0.5
        _draw_part_module(part_center, up, right, width, height, str(definition.get("category", "structural")), bool(part["enabled"]), bool(part["damaged"]))

        if str(definition.get("category", "")) == "engine" and bool(sim["engines_on"]) and bool(part["enabled"]) and not bool(part["damaged"]):
            _draw_engine_plume(part_center - up * height * 0.5, up, right, width, scale)

        cursor -= up * (height + 8.0)


func _current_mass() -> float:
    return float(sim["dry_mass"]) + float(sim["fuel_mass"])


func _active_engine_data() -> Dictionary:
    var thrust := 0.0
    var weighted_isp := 0.0
    for part in craft_parts:
        var definition: Dictionary = parts_by_id.get(str(part["id"]), {})
        if definition.get("category", "") != "engine":
            continue
        if not bool(part["enabled"]) or bool(part["damaged"]):
            continue
        if int(part["stage"]) != int(sim["current_stage"]):
            continue
        thrust += float(definition.get("thrust", 0.0))
        weighted_isp += float(definition.get("thrust", 0.0)) * float(definition.get("isp", 0.0))

    return {
        "thrust": thrust,
        "isp": 0.0 if thrust <= 0.0 else weighted_isp / thrust
    }


func _average_drag_modifier() -> float:
    if craft_parts.is_empty():
        return 1.0
    var total := 0.0
    for part in craft_parts:
        var definition: Dictionary = parts_by_id.get(str(part["id"]), {})
        total += float(definition.get("drag_modifier", 1.0))
    return total / float(craft_parts.size())


func _air_density(altitude: float) -> float:
    return clamp(1.0 - altitude / ATMOSPHERE_HEIGHT, 0.0, 1.0)


func _adjust_zoom(multiplier: float, mouse_pos: Vector2 = Vector2.ZERO) -> void:
    if bool(sim["map_mode"]):
        var old_zoom := orbital_zoom
        orbital_zoom = clamp(orbital_zoom * multiplier, ORBITAL_ZOOM_MIN, ORBITAL_ZOOM_MAX)
        var new_zoom := orbital_zoom
        if multiplier != 1.0 and old_zoom != new_zoom:
            var center := size * 0.5
            var world_mouse := (mouse_pos - center) / old_zoom + orbital_pan
            orbital_pan = world_mouse - (mouse_pos - center) / new_zoom
    else:
        spacecraft_zoom = clamp(spacecraft_zoom * multiplier, SPACECRAFT_ZOOM_MIN, SPACECRAFT_ZOOM_MAX)


func _rebuild_stage_sequence() -> void:
    stage_sequence.clear()
    for part in craft_parts:
        var stage_id := int(part["stage"])
        if not stage_sequence.has(stage_id):
            stage_sequence.append(stage_id)
    stage_sequence.sort()


func _recalculate_vehicle_mass() -> void:
    var dry_mass: float = 0.0
    var max_fuel_capacity: float = 0.0
    for part in craft_parts:
        var definition: Dictionary = parts_by_id.get(str(part["id"]), {})
        dry_mass += float(definition.get("dry_mass", 0.0))
        max_fuel_capacity += float(definition.get("fuel_capacity", 0.0))

    sim["dry_mass"] = dry_mass
    sim["fuel_mass"] = min(float(sim["fuel_mass"]), max_fuel_capacity)


func _find_extreme_prediction(find_maximum: bool) -> Vector2:
    if predicted_path.is_empty():
        return Vector2.ZERO

    var best := predicted_path[0]
    for point in predicted_path:
        if find_maximum and point.length() > best.length():
            best = point
        elif not find_maximum and point.length() < best.length():
            best = point
    return best


func _damage_all_parts() -> void:
    for part in craft_parts:
        part["damaged"] = true
        part["enabled"] = false


func _damage_hottest_part() -> void:
    if craft_parts.is_empty():
        return
    var hottest_index := 0
    var hottest_temp := float(craft_parts[0]["temperature"])
    for index in range(1, craft_parts.size()):
        if float(craft_parts[index]["temperature"]) > hottest_temp:
            hottest_temp = float(craft_parts[index]["temperature"])
            hottest_index = index
    craft_parts[hottest_index]["damaged"] = true
    craft_parts[hottest_index]["enabled"] = false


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


func _draw_hud_overlay() -> void:
    if bool(sim["map_mode"]):
        return

    var font := get_theme_default_font()
    if font == null:
        return

    _draw_hud_button(Rect2(Vector2(10.0, 10.0), Vector2(58.0, 34.0)), "Map")
    _draw_hud_button(Rect2(Vector2(size.x - 112.0, 10.0), Vector2(44.0, 34.0)), "<<")
    _draw_hud_button(Rect2(Vector2(size.x - 58.0, 10.0), Vector2(44.0, 34.0)), ">>")

    var telemetry_lines: Array[String] = [
        "Height:",
        "%.1fm" % float(telemetry.get("altitude", 0.0)),
        "Velocity:",
        "%.1fm/s" % float(telemetry.get("speed", 0.0))
    ]
    var telemetry_y: float = 22.0
    for line in telemetry_lines:
        draw_string(font, Vector2(size.x - 124.0, telemetry_y), line, HORIZONTAL_ALIGNMENT_LEFT, 110.0, 16, Color(1.0, 1.0, 1.0, 0.96))
        telemetry_y += 18.0

    if float(sim["fuel_mass"]) <= 0.05:
        draw_string(font, Vector2(size.x * 0.5 - 74.0, size.y * 0.28), "Out of Liquid fuel", HORIZONTAL_ALIGNMENT_LEFT, 160.0, 24, Color(1.0, 1.0, 1.0, 0.95))

    _draw_throttle_gauge(Rect2(Vector2(size.x - 42.0, size.y * 0.48), Vector2(16.0, size.y * 0.38)))
    _draw_fuel_bars(Rect2(Vector2(8.0, size.y - 60.0), Vector2(74.0, 48.0)))
    _draw_hud_button(Rect2(Vector2(size.x * 0.5 - 62.0, size.y - 56.0), Vector2(44.0, 34.0)), "<")
    _draw_hud_button(Rect2(Vector2(size.x * 0.5 + 18.0, size.y - 56.0), Vector2(44.0, 34.0)), ">")
    _draw_hud_button(Rect2(Vector2(size.x - 44.0, size.y - 46.0), Vector2(24.0, 18.0)), "On" if bool(sim["engines_on"]) else "Off", true)


func _draw_hud_button(rect: Rect2, label: String, compact: bool = false) -> void:
    draw_rect(rect, Color(0.16, 0.20, 0.26, 0.88), true)
    draw_rect(rect, Color(1.0, 1.0, 1.0, 0.08), false, 1.0)
    var font: Font = get_theme_default_font()
    if font != null:
        draw_string(font, rect.position + Vector2(rect.size.x * 0.22, rect.size.y * 0.68), label, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x * 0.7, 15 if compact else 18, Color(1.0, 1.0, 1.0, 0.96))


func _draw_throttle_gauge(rect: Rect2) -> void:
    draw_rect(rect, Color(0.92, 0.94, 0.98, 0.88), true)
    var fill_height: float = rect.size.y * float(sim["throttle"])
    var fill_rect: Rect2 = Rect2(Vector2(rect.position.x, rect.end.y - fill_height), Vector2(rect.size.x, fill_height))
    draw_rect(fill_rect, Color(0.71, 0.78, 0.92, 0.95), true)
    var font: Font = get_theme_default_font()
    if font != null:
        draw_string(font, rect.position + Vector2(-4.0, -8.0), "On" if bool(sim["engines_on"]) else "Off", HORIZONTAL_ALIGNMENT_RIGHT, 38.0, 15, Color(1, 1, 1, 0.96))
        draw_string(font, rect.position + Vector2(-8.0, 14.0), "%d%%" % int(float(sim["throttle"]) * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, 42.0, 15, Color(1, 1, 1, 0.96))


func _draw_fuel_bars(rect: Rect2) -> void:
    var font: Font = get_theme_default_font()
    var fuel_ratio: float = clamp(float(sim["fuel_mass"]) / max(float(sim["dry_mass"]) + float(sim["fuel_mass"]), 0.001), 0.0, 1.0)

    var bar_width := 48.0
    var bar_height := 10.0
    var bar_x := rect.position.x + 8.0

    draw_rect(Rect2(Vector2(bar_x, rect.position.y), Vector2(bar_width, bar_height)), Color(0.15, 0.18, 0.25, 0.92), true)
    var fill_width: float = bar_width * fuel_ratio
    var fill_color := Color(0.30, 0.75, 0.45, 0.95) if fuel_ratio > 0.25 else Color(0.92, 0.35, 0.28, 0.95)
    draw_rect(Rect2(Vector2(bar_x, rect.position.y), Vector2(fill_width, bar_height)), fill_color, true)

    if font != null:
        draw_string(font, rect.position + Vector2(bar_x + bar_width + 6.0, bar_height - 1.0), "%.0f%%" % (fuel_ratio * 100.0), HORIZONTAL_ALIGNMENT_LEFT, 48.0, 14, Color(1.0, 1.0, 1.0, 0.92))


func _draw_vertical_gradient(rect: Rect2, top_color: Color, bottom_color: Color, steps: int) -> void:
    var step_height: float = rect.size.y / float(steps)
    for index in range(steps):
        var t: float = float(index) / float(max(steps - 1, 1))
        var band_rect := Rect2(rect.position + Vector2(0.0, step_height * index), Vector2(rect.size.x, step_height + 1.0))
        draw_rect(band_rect, top_color.lerp(bottom_color, t), true)


func _draw_launch_pad(center_x: float, ground_y: float, craft_width: float) -> void:
    var pad_width: float = max(120.0, craft_width * 2.2)
    var pad_rect: Rect2 = Rect2(Vector2(center_x - pad_width * 0.5, ground_y - 10.0), Vector2(pad_width, 10.0))
    draw_rect(pad_rect, Color(0.30, 0.31, 0.34, 1.0), true)
    draw_rect(Rect2(Vector2(center_x - 16.0, ground_y - 28.0), Vector2(32.0, 18.0)), Color(0.38, 0.39, 0.42, 1.0), true)
    draw_line(Vector2(center_x - pad_width * 0.22, ground_y - 10.0), Vector2(center_x - pad_width * 0.32, ground_y + 6.0), Color(0.22, 0.23, 0.25, 1.0), 3.0)
    draw_line(Vector2(center_x + pad_width * 0.22, ground_y - 10.0), Vector2(center_x + pad_width * 0.32, ground_y + 6.0), Color(0.22, 0.23, 0.25, 1.0), 3.0)


func _get_craft_draw_dimensions(scale: float) -> Dictionary:
    var total_height: float = 0.0
    var max_width: float = 0.0
    for part in craft_parts:
        var definition: Dictionary = parts_by_id.get(str(part["id"]), {})
        var part_size: Array = definition.get("size", [48, 48])
        total_height += float(part_size[1]) * 0.32 * scale
        max_width = max(max_width, float(part_size[0]) * 0.32 * scale)

    total_height += float(max(0, craft_parts.size() - 1)) * 8.0
    return {
        "total_height": total_height,
        "max_width": max_width
    }


func _draw_part_module(center: Vector2, up: Vector2, right: Vector2, width: float, height: float, category: String, enabled: bool, damaged: bool) -> void:
    var shell := Color(0.95, 0.95, 0.96, 1.0)
    var trim := Color(0.72, 0.73, 0.78, 1.0)
    var dark := Color(0.18, 0.18, 0.20, 1.0)

    if not enabled:
        shell = shell.darkened(0.28)
        trim = trim.darkened(0.24)
    if damaged:
        shell = Color(0.42, 0.43, 0.46, 1.0)
        trim = Color(0.30, 0.31, 0.34, 1.0)
        dark = Color(0.22, 0.22, 0.24, 1.0)

    match category:
        "engine":
            _draw_engine_3d(center, up, right, width, height, shell, trim, dark)
        "command":
            _draw_command_3d(center, up, right, width, height, shell, trim, dark)
        "nose_cone", "fairing":
            _draw_nose_3d(center, up, right, width, height, shell, trim)
        "heat_shield":
            _draw_heat_shield_3d(center, up, right, width, height, trim, dark)
        "decoupler":
            _draw_band_3d(center, up, right, width, height, trim.darkened(0.15), trim)
        _:
            _draw_tank_3d(center, up, right, width, height, shell, trim)


func _draw_tank_3d(center: Vector2, up: Vector2, right: Vector2, width: float, height: float, shell: Color, trim: Color) -> void:
    var outer := PackedVector2Array([
        center + right * width * 0.5 + up * height * 0.5,
        center - right * width * 0.5 + up * height * 0.5,
        center - right * width * 0.5 - up * height * 0.5,
        center + right * width * 0.5 - up * height * 0.5
    ])
    var inner := PackedVector2Array([
        center + right * width * 0.28 + up * height * 0.5,
        center - right * width * 0.28 + up * height * 0.5,
        center - right * width * 0.28 - up * height * 0.5,
        center + right * width * 0.28 - up * height * 0.5
    ])
    draw_colored_polygon(outer, trim)
    draw_colored_polygon(inner, shell)
    draw_line(center - up * (height * 0.44) - right * width * 0.46, center - up * (height * 0.44) + right * width * 0.46, Color(0.52, 0.54, 0.60, 0.85), 2.0)
    draw_line(center + up * (height * 0.44) - right * width * 0.46, center + up * (height * 0.44) + right * width * 0.46, Color(1.0, 1.0, 1.0, 0.35), 2.0)


func _draw_nose_3d(center: Vector2, up: Vector2, right: Vector2, width: float, height: float, shell: Color, trim: Color) -> void:
    var nose := PackedVector2Array([
        center + up * height * 0.5,
        center - right * width * 0.46 - up * height * 0.5,
        center + right * width * 0.46 - up * height * 0.5
    ])
    draw_colored_polygon(nose, shell)
    draw_line(center - right * width * 0.35 - up * height * 0.42, center + right * width * 0.35 - up * height * 0.42, trim, 2.0)


func _draw_command_3d(center: Vector2, up: Vector2, right: Vector2, width: float, height: float, shell: Color, trim: Color, dark: Color) -> void:
    _draw_tank_3d(center - up * height * 0.12, up, right, width * 0.88, height * 0.74, shell, trim)
    var cap := PackedVector2Array([
        center + up * height * 0.5,
        center - right * width * 0.36 + up * height * 0.08,
        center + right * width * 0.36 + up * height * 0.08
    ])
    draw_colored_polygon(cap, dark)


func _draw_engine_3d(center: Vector2, up: Vector2, right: Vector2, width: float, height: float, shell: Color, trim: Color, dark: Color) -> void:
    _draw_tank_3d(center + up * height * 0.18, up, right, width * 0.65, height * 0.36, shell, trim)
    var bell := PackedVector2Array([
        center - right * width * 0.22 + up * height * 0.02,
        center + right * width * 0.22 + up * height * 0.02,
        center + right * width * 0.44 - up * height * 0.5,
        center - right * width * 0.44 - up * height * 0.5
    ])
    draw_colored_polygon(bell, dark)


func _draw_heat_shield_3d(center: Vector2, up: Vector2, right: Vector2, width: float, height: float, trim: Color, dark: Color) -> void:
    var shield := PackedVector2Array([
        center - right * width * 0.46 + up * height * 0.18,
        center + right * width * 0.46 + up * height * 0.18,
        center + right * width * 0.32 - up * height * 0.5,
        center - right * width * 0.32 - up * height * 0.5
    ])
    draw_colored_polygon(shield, dark)
    draw_line(center - right * width * 0.26 - up * height * 0.32, center + right * width * 0.26 - up * height * 0.32, trim, 2.0)


func _draw_band_3d(center: Vector2, up: Vector2, right: Vector2, width: float, height: float, body: Color, line_color: Color) -> void:
    var band := PackedVector2Array([
        center + right * width * 0.5 + up * height * 0.5,
        center - right * width * 0.5 + up * height * 0.5,
        center - right * width * 0.5 - up * height * 0.5,
        center + right * width * 0.5 - up * height * 0.5
    ])
    draw_colored_polygon(band, body)
    draw_line(center - right * width * 0.45 + up * height * 0.15, center + right * width * 0.45 + up * height * 0.15, Color(1.0, 1.0, 1.0, 0.3), 2.0)
    draw_line(center - right * width * 0.45 - up * height * 0.15, center + right * width * 0.45 - up * height * 0.15, line_color.darkened(0.25), 2.0)


func _draw_engine_plume(origin: Vector2, up: Vector2, right: Vector2, width: float, scale: float) -> void:
    var plume_length: float = (32.0 + 42.0 * float(sim["throttle"])) * scale
    for layer in range(3):
        var spread: float = width * (0.24 + 0.12 * layer)
        var alpha: float = 0.30 + 0.18 * float(2 - layer)
        var plume := PackedVector2Array([
            origin - right * spread,
            origin + right * spread,
            origin + right * spread * (1.6 + layer * 0.3) - up * plume_length,
            origin - right * spread * (1.6 + layer * 0.3) - up * plume_length
        ])
        draw_colored_polygon(plume, Color(1.0, 0.62 + 0.1 * layer, 0.25 + 0.15 * layer, alpha))
    draw_circle(origin - up * plume_length * 0.14, width * 0.28, Color(1.0, 0.96, 0.82, 0.85))

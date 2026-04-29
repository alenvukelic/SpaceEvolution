extends Node

const PARTS_PATH := "res://data/parts/parts.json"
const DEFAULT_STAGE := 0
const EARTH_GRAVITY := 9.81

var parts: Array = []
var parts_by_id: Dictionary = {}
var current_design: Array = []


func _ready() -> void:
    load_parts()
    reset_design_to_default()


func load_parts() -> void:
    parts.clear()
    parts_by_id.clear()

    var raw := FileAccess.get_file_as_string(PARTS_PATH)
    var parsed = JSON.parse_string(raw)
    if parsed == null:
        push_error("Failed to parse %s" % PARTS_PATH)
        return

    for item in parsed:
        var part: Dictionary = item
        parts.append(part)
        parts_by_id[str(part["id"])] = part


func get_sorted_parts() -> Array:
    var sorted_parts := parts.duplicate(true)
    sorted_parts.sort_custom(_sort_part_defs)
    return sorted_parts


func reset_design_to_default() -> void:
    current_design = [
        _make_part_instance("engine_basic", 0),
        _make_part_instance("tank_medium", 0),
        _make_part_instance("decoupler_small", 0),
        _make_part_instance("engine_vacuum", 1),
        _make_part_instance("tank_small", 1),
        _make_part_instance("capsule_basic", 1),
        _make_part_instance("nose_cone_small", 1)
    ]


func clear_design() -> void:
    current_design.clear()


func add_part(part_id: String, insert_index: int = -1) -> void:
    if not parts_by_id.has(part_id):
        return

    var stage := DEFAULT_STAGE
    if insert_index > 0 and insert_index <= current_design.size():
        stage = int(current_design[insert_index - 1]["stage"])
    elif not current_design.is_empty():
        stage = int(current_design[-1]["stage"])

    var part_instance := _make_part_instance(part_id, stage)
    if insert_index < 0 or insert_index >= current_design.size():
        current_design.append(part_instance)
    else:
        current_design.insert(insert_index, part_instance)


func remove_part(index: int) -> void:
    if index < 0 or index >= current_design.size():
        return
    current_design.remove_at(index)


func set_part_stage(index: int, delta: int) -> void:
    if index < 0 or index >= current_design.size():
        return

    var next_stage: int = int(current_design[index]["stage"]) + delta
    if next_stage < 0:
        next_stage = 0
    current_design[index]["stage"] = next_stage


func toggle_part_enabled(index: int) -> void:
    if index < 0 or index >= current_design.size():
        return
    current_design[index]["enabled"] = not bool(current_design[index]["enabled"])


func get_design_metrics() -> Dictionary:
    var wet_mass := 0.0
    var dry_mass := 0.0
    var total_thrust := 0.0
    var weighted_isp := 0.0
    var engine_count := 0
    var max_temp := 0.0

    for part in current_design:
        var definition: Dictionary = get_part_def(str(part["id"]))
        if definition.is_empty():
            continue

        wet_mass += get_part_wet_mass(definition)
        dry_mass += float(definition["dry_mass"])
        max_temp = max(max_temp, float(definition["max_temp"]))

        if definition["category"] == "engine" and bool(part["enabled"]):
            engine_count += 1
            total_thrust += float(definition["thrust"])
            weighted_isp += float(definition["thrust"]) * float(definition["isp"])

    var average_isp := 0.0
    if total_thrust > 0.0:
        average_isp = weighted_isp / total_thrust

    var twr := 0.0
    if wet_mass > 0.0:
        twr = total_thrust / (wet_mass * EARTH_GRAVITY)

    var delta_v := 0.0
    if average_isp > 0.0 and wet_mass > dry_mass and dry_mass > 0.0:
        delta_v = average_isp * EARTH_GRAVITY * log(wet_mass / dry_mass)

    return {
        "wet_mass": wet_mass,
        "dry_mass": dry_mass,
        "fuel_mass": max(wet_mass - dry_mass, 0.0),
        "thrust": total_thrust,
        "average_isp": average_isp,
        "twr": twr,
        "tmr": twr,
        "delta_v": delta_v,
        "engine_count": engine_count,
        "max_temp": max_temp,
        "liftoff_ready": twr >= 1.2
    }


func get_stage_summary() -> Array:
    var stages: Dictionary = {}
    for part in current_design:
        var stage_id := int(part["stage"])
        if not stages.has(stage_id):
            stages[stage_id] = {
                "stage": stage_id,
                "parts": 0,
                "thrust": 0.0,
                "fuel": 0.0
            }

        var definition: Dictionary = get_part_def(str(part["id"]))
        stages[stage_id]["parts"] += 1
        stages[stage_id]["fuel"] += float(definition["fuel_capacity"])
        if definition["category"] == "engine" and bool(part["enabled"]):
            stages[stage_id]["thrust"] += float(definition["thrust"])

    var summary := stages.values()
    summary.sort_custom(_sort_stage_summary)
    return summary


func get_part_def(part_id: String) -> Dictionary:
    if not parts_by_id.has(part_id):
        return {}
    return parts_by_id[part_id]


func duplicate_design() -> Array:
    var duplicate: Array = []
    for part in current_design:
        duplicate.append(part.duplicate(true))
    return duplicate


func _make_part_instance(part_id: String, stage: int) -> Dictionary:
    return {
        "id": part_id,
        "stage": stage,
        "enabled": true,
        "damaged": false
    }


func get_part_wet_mass(definition: Dictionary) -> float:
    return float(definition["dry_mass"]) + float(definition["fuel_capacity"])


func _sort_part_defs(a: Dictionary, b: Dictionary) -> bool:
    var left := "%s:%s" % [str(a["category"]), str(a["name"])]
    var right := "%s:%s" % [str(b["category"]), str(b["name"])]
    return left.naturalnocasecmp_to(right) < 0


func _sort_stage_summary(a: Dictionary, b: Dictionary) -> bool:
    return int(a["stage"]) < int(b["stage"])

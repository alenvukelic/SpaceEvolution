# Rocket mechanics for telemetry in rocket_console.py

## Complete physics module with:
- Rocket mass
- Fuel mass (placeholder, no consumption)
- Gravity decreasing with altitude
- Thrust based on throttle
- Heading‑based thrust vector
- Drag placeholder
- Ground collision + crash detection
- Total acceleration
- Net force
- Apogee prediction
- Fully modular vector math

## Input parameters
### Rocket & Engine
Dry mass (kg)
Fuel mass (kg) — placeholder, does not decrease yet
Throttle (0–100%)
Engine ON/OFF (boolean)
Heading (0–360°, where 0° = up)
Angular velocity — placeholder for future use
### Environment
Planet radius (m)
Surface gravity model (gravity decreases with altitude)
Atmospheric drag — included in formulas but currently 0
Max safe landing speed (m/s), e.g. 5 m/s
### Simulation
Delta time (dt)
Initial position (x, y)
Initial velocity (vx, vy)

## Output calculations
### PRIMARY OUTPUTS (critical for the pilot)
These must be visually emphasized on the UI — large, clear, always visible.

1. Vertical speed (m/s)
Upwards (+), downwards (–).
Critical for landing, hovering, ascent control.

2. Horizontal speed (m/s)
Important for trajectory control and landing stability.

3. Altitude / Height above surface (m)
Essential for landing burn timing and gravity turn.

4. Total acceleration (m/s²)
What the pilot feels — includes thrust + gravity.
Useful for detecting dangerous G‑loads.

5. Thrust level (G and m/s²)
Shows how much acceleration engines are producing.

6. Gravity (m/s²)
Changes with altitude — affects burn timing and apogee.

7. Apogee prediction (m)
Shows the highest point the rocket will reach if engines cut off now.
Critical for ascent planning.

8. Engine status (ON/OFF) & Throttle (%)
Direct control feedback.

9. Heading (0–360°)
Orientation of the rocket — essential for thrust vectoring.

### SECONDARY OUTPUTS (useful but not critical)
These are helpful for diagnostics, telemetry logs, and debugging.

10. Horizontal position (x)
11. Vertical position (y)
(Though altitude is primary, raw coordinates are secondary.)

12. Net force magnitude (N)
Total force acting on the rocket.

13. Resultant force heading (0–360°)
Direction of the combined forces (gravity + thrust + drag).

14. Drag force (N)
Currently always 0, but useful once atmosphere is added.

15. Fuel mass (kg)
Currently static, but will matter once fuel consumption is implemented.

16. Angular velocity (°/s)
Placeholder for future rotation physics.

17. Crash / Landed flags
State indicators for simulation logic.

## Summary for UI Design - PILOT‑STYLE TELEMETRY LAYOUT (SpaceX‑inspired)
Designed for rapid decision‑making, minimal eye movement, and maximum clarity
### PRIMARY FLIGHT DISPLAY (center, largest elements)
These values must be big, bold, always visible, because the pilot relies on them every second.

```
+-----------------------------------------------------------+
|                    PRIMARY FLIGHT DATA                    |
+-----------------------------------------------------------+
| ALTITUDE:        █  12,450 m                              |
| VERTICAL SPEED:  █  +152.3 m/s                            |
| HORIZONTAL SPD:  █  1,245.7 m/s                           |
| TOTAL ACCEL:     █  1.42 G (13.9 m/s²)                    |
| THRUST:          █  1.50 G (14.7 m/s²)                    |
| GRAVITY:         █  9.12 m/s²                             |
| APOGEE:          █  78,320 m                              |
+-----------------------------------------------------------+
```
Color logic (SpaceX‑style):
Green → safe
Yellow → caution
Red → dangerous
Blue → informational

Examples:
Vertical speed < –5 m/s near ground → RED
Throttle > 90% → YELLOW
Total acceleration > 3G → RED

### ENGINE & CONTROL STATUS (left panel)
This is where the pilot checks engine health and control inputs.

```
+---------------- ENGINE STATUS ----------------+
| ENGINE:          ON                           |
| THROTTLE:        67 %                         |
| THRUST VECTOR:   Heading  12°                 |
| FUEL MASS:       500 kg                       |
| DRY MASS:        1000 kg                      |
| TOTAL MASS:      1500 kg                      |
+------------------------------------------------
```

### NAVIGATION & ATTITUDE (right panel)
Orientation and force direction — crucial for burns and landing.

```
+---------------- NAVIGATION -------------------+
| HEADING:              12°                     |
| RESULTANT FORCE DIR:  355°                    |
| ANGULAR VELOCITY:     0.0 °/s (placeholder)   |
| DRAG FORCE:           0 N                     |
+------------------------------------------------
```

### SECONDARY TELEMETRY (bottom panel)
Useful for diagnostics, logging, and debugging — not critical for piloting.

```
+---------------- SECONDARY DATA ---------------+
| NET FORCE:        14,820 N                    |
| POSITION X:       12,450 m                    |
| POSITION Y:       12,450 m                    |
| CRASH FLAG:       False                       |
| LANDED FLAG:      False                       |
+------------------------------------------------
```

### LANDING AID (bottom‑center, auto‑highlight)
This is a dynamic warning system that activates only when needed.

```
+---------------- LANDING AID ------------------+
| DESCENT RATE:     -4.2 m/s                    |
| SAFE LIMIT:       -5.0 m/s                    |
| STATUS:           SAFE                        |
+------------------------------------------------
```
If descent rate < –5 m/s → panel turns RED and shows:

```
!!! WARNING: UNSAFE DESCENT RATE — IGNITE ENGINES !!!
```

### FULL COCKPIT LAYOUT (ASCII mockup)
This shows how all panels fit together on screen.

```
+---------------------------------------------------------------+
| [ENGINE STATUS]        |      [PRIMARY FLIGHT DATA]          |
|                        |                                      |
| ENGINE: ON             | ALTITUDE:        12,450 m            |
| THROTTLE: 67%          | VERTICAL SPEED:  +152.3 m/s          |
| THRUST VECTOR: 12°     | HORIZONTAL SPD:  1,245.7 m/s         |
| FUEL MASS: 500 kg      | TOTAL ACCEL:     1.42 G              |
| DRY MASS: 1000 kg      | THRUST:          1.50 G              |
| TOTAL MASS: 1500 kg    | GRAVITY:         9.12 m/s²           |
|                        | APOGEE:          78,320 m            |
+---------------------------------------------------------------+
| [NAVIGATION]           | [SECONDARY DATA]                     |
| HEADING: 12°           | NET FORCE:       14,820 N            |
| FORCE DIR: 355°        | POS X:           12,450 m            |
| ANGULAR VEL: 0°/s      | POS Y:           12,450 m            |
| DRAG: 0 N              | CRASH:           False               |
+---------------------------------------------------------------+
|                     [LANDING AID]                             |
| DESCENT RATE: -4.2 m/s | STATUS: SAFE                         |
+---------------------------------------------------------------+
```


## Examples for caluclations

### rocket_physics.py
```
import math

# ---------------------------------------------------------
# Helper functions
# ---------------------------------------------------------

def deg_to_rad(deg):
    return deg * math.pi / 180.0

def rad_to_deg(rad):
    return (rad * 180.0 / math.pi) % 360

def vector_from_angle(angle_deg):
    """
    Returns a unit vector from a heading angle.
    Heading 0° = up.
    """
    a = deg_to_rad(angle_deg - 90)  # rotate so 0° = up
    return math.cos(a), math.sin(a)

def vector_magnitude(v):
    return math.sqrt(v[0]**2 + v[1]**2)

def vector_add(a, b):
    return (a[0] + b[0], a[1] + b[1])

def vector_scale(v, s):
    return (v[0] * s, v[1] * s)

# ---------------------------------------------------------
# Gravity model
# ---------------------------------------------------------

def compute_gravity(planet_radius, height):
    """
    Returns gravitational acceleration magnitude (m/s^2)
    using inverse-square law.
    """
    G_surface = 9.81
    r = planet_radius + height
    return G_surface * (planet_radius**2 / r**2)

# ---------------------------------------------------------
# Fuel consumption placeholder
# ---------------------------------------------------------

def compute_fuel_mass(fuel_mass, throttle, dt):
    """
    Placeholder: fuel mass does NOT change.
    """
    return fuel_mass

# ---------------------------------------------------------
# Apogee prediction
# ---------------------------------------------------------

def predict_apogee(height, vertical_speed, gravity):
    """
    Predicts max altitude assuming:
    - no thrust
    - constant gravity
    """
    if vertical_speed <= 0:
        return height
    return height + (vertical_speed**2) / (2 * gravity)

# ---------------------------------------------------------
# Main physics update
# ---------------------------------------------------------

def update_rocket_state(state, dt):
    """
    Updates rocket physics state.

    Required state fields:
        x, y               - position (m)
        vx, vy             - velocity (m/s)
        heading            - rocket orientation (0–360°, 0 = up)
        mass_dry           - rocket dry mass (kg)
        mass_fuel          - fuel mass (kg)
        planet_radius      - radius of planet (m)
        throttle           - 0–100%
        engine_on          - True/False
        max_safe_landing_speed - m/s
    """

    # Extract state
    x = state['x']
    y = state['y']
    vx = state['vx']
    vy = state['vy']
    heading = state['heading']
    mass_dry = state['mass_dry']
    mass_fuel = state['mass_fuel']
    throttle = state['throttle']
    engine_on = state['engine_on']
    planet_radius = state['planet_radius']
    max_safe = state['max_safe_landing_speed']

    # Total mass
    mass = mass_dry + mass_fuel

    # Height above surface
    height = y

    # Gravity magnitude
    g = compute_gravity(planet_radius, height)

    # Gravity vector (downwards)
    gravity_force = (0, mass * -g)

    # Thrust
    thrust_force = (0, 0)
    thrust_acc = 0
    thrust_g = 0

    if engine_on and throttle > 0:
        # 1.5G at 100% throttle
        thrust_acc = 1.5 * 9.81 * (throttle / 100.0)
        thrust_g = thrust_acc / 9.81

        thrust_force_mag = thrust_acc * mass

        # Direction from heading
        ux, uy = vector_from_angle(heading)
        thrust_force = (ux * thrust_force_mag, uy * thrust_force_mag)

    # Drag (ignored)
    drag_force = (0, 0)

    # Net force
    net_force = vector_add(gravity_force, thrust_force)
    net_force = vector_add(net_force, drag_force)

    # Acceleration
    ax = net_force[0] / mass
    ay = net_force[1] / mass

    # Update velocity
    vx += ax * dt
    vy += ay * dt

    # Update position
    x += vx * dt
    y += vy * dt

    # Ground collision
    if y <= 0:
        if vy < -max_safe:
            state['crashed'] = True
        else:
            state['landed'] = True
        y = 0
        vy = 0

    # Fuel mass update (placeholder)
    mass_fuel = compute_fuel_mass(mass_fuel, throttle, dt)

    # Resultant force heading
    force_heading = rad_to_deg(math.atan2(net_force[1], net_force[0]))

    # Total acceleration magnitude
    total_acc = vector_magnitude((ax, ay))

    # Apogee prediction
    apogee = predict_apogee(y, vy, g)

    # Save updated state
    state.update({
        'x': x,
        'y': y,
        'vx': vx,
        'vy': vy,
        'mass_fuel': mass_fuel,
        'gravity': g,
        'thrust_acc': thrust_acc,
        'thrust_g': thrust_g,
        'drag': 0,
        'height': y,
        'force_heading': force_heading,
        'total_acc': total_acc,
        'net_force': vector_magnitude(net_force),
        'apogee': apogee
    })

    return state
```

### Example main loop (keyboard‑driven):
```
import time
from rocket_physics import update_rocket_state

state = {
    'x': 0,
    'y': 0,
    'vx': 0,
    'vy': 0,
    'heading': 0,
    'mass_dry': 1000,
    'mass_fuel': 500,
    'planet_radius': 6_371_000,
    'throttle': 0,
    'engine_on': False,
    'max_safe_landing_speed': 5,
    'crashed': False,
    'landed': False
}

last_time = time.time()

while True:
    now = time.time()
    dt = now - last_time
    last_time = now

    # --- manual controls ---
    # Example:
    # state['throttle'] = 50
    # state['engine_on'] = True
    # state['heading'] += 1  # rotate right

    state = update_rocket_state(state, dt)

    print(f"Height: {state['height']:.2f} m | "
          f"Vspeed: {state['vy']:.2f} m/s | "
          f"Hspeed: {state['vx']:.2f} m/s | "
          f"Apogee: {state['apogee']:.2f} m")

    if state.get('crashed'):
        print("CRASH!")
        break

    if state.get('landed'):
        print("LANDED SAFELY")
        break
```

### Example addon Dynamic distance units (for ALTITUDE and APOGEE)
```
def format_distance(meters: float) -> str:
    """
    Formats distance using aerospace conventions:
    - 0–999 m → meters
    - 1–999 km → km with 1 decimal
    - 1000–999,999 km → km without decimals
    - 1,000,000+ km → scientific notation (x × 10^n km)
    - 1 AU = 149,597,870 km
    - 1 ly = 9.46e15 m
    """

    AU = 149_597_870_000  # meters
    LY = 9.46e15          # meters

    # Interstellar distances → light years
    if meters >= LY:
        return f"{meters / LY:.3f} ly"

    # Interplanetary distances → AU
    if meters >= AU:
        return f"{meters / AU:.3f} AU"

    # Convert to km for easier handling
    km = meters / 1000.0

    # Below 1 km → meters
    if meters < 1000:
        return f"{meters:.0f} m"

    # 1–999 km → 1 decimal
    if km < 1000:
        return f"{km:.1f} km"

    # 1,000–999,999 km → no decimals
    if km < 1_000_000:
        return f"{km:.0f} km"

    # 1,000,000+ km → scientific notation in km
    exponent = int(math.log10(km))
    base = km / (10 ** exponent)
    return f"{base:.2f} × 10^{exponent} km"
```




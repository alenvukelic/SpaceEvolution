# AGENTS-console-fixes.md

Documentation of rocket physics fixes from rocket_console.py development.

## Key Physics Fixes

### 1. Coordinate System
- **0° = UP** (not right as in standard math)
- **180° = DOWN**
- **90° = RIGHT**
- **270° = LEFT**

Implementation:
```python
def vector_from_heading(heading_deg: float):
    """Returns unit vector from heading. 0° = up."""
    angle = deg_to_rad(heading_deg)
    return math.sin(angle), math.cos(angle)

def rad_to_deg(rad: float) -> float:
    """Convert radians to degrees where 0=UP, 180=DOWN."""
    deg = (rad * 180.0 / math.pi) % 360
    deg = (deg - 90) % 360
    return deg
```

### 2. Gravity Model
- Gravity decreases with altitude (inverse-square law)
- At surface: 9.81 m/s²
- Formula: `g = G_surface * (R² / (R + h)²)`

```python
def compute_gravity(height: float) -> float:
    r = PLANET_RADIUS + height
    return SURFACE_GRAVITY * (PLANET_RADIUS ** 2) / (r ** 2)
```

### 3. Ground Physics (Critical!)
- **No gravity applied when on ground** - ground provides equal opposite force
- **Only thrust accelerates on ground** - velocity builds up from thrust
- **Takeoff threshold**: velocity > 2 m/s upward

```python
if not state['landed']:
    # Apply thrust - gravity
    velocity += (thrust_accel - gravity_accel) * dt
else:
    # On ground: only thrust, no gravity
    velocity += thrust_accel * dt
```

### 4. Collision Detection
- Crash when impact velocity > 28 m/s
- Safe landing when impact velocity < 5 m/s
- Position set to exactly 0 on ground

### 5. Thrust Direction
- Thrust vector is based on rocket heading
- Heading 0° = thrust straight UP
- Heading 90° = thrust to RIGHT

## Helper Functions

### format_distance(meters: float) -> str
Formats distance using aerospace conventions:

```python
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

    if meters >= LY:
        return f"{meters / LY:.3f} ly"
    if meters >= AU:
        return f"{meters / AU:.3f} AU"
    
    km = meters / 1000.0
    
    if meters < 1000:
        return f"{meters:.0f} m"
    if km < 1000:
        return f"{km:.1f} km"
    if km < 1_000_000:
        return f"{km:.0f} km"
    
    exponent = int(math.log10(km))
    base = km / (10 ** exponent)
    return f"{base:.2f} × 10^{exponent} km"
```

## Important State Variables

### Primary Outputs (for UI)
1. `height` - altitude above surface (m)
2. `vy` - vertical speed (m/s, positive=up)
3. `vx` - horizontal speed (m/s)
4. `total_acc` - total acceleration magnitude (m/s²)
5. `total_acc_dir` - total acceleration direction (deg, 0=up)
6. `thrust_acc` - thrust acceleration (m/s²)
7. `thrust_g` - thrust in G-units
8. `thrust_dir` - thrust direction (deg, 0=up)
9. `gravity` - current gravity (m/s²)
10. `gravity_dir` - gravity direction (always 180=down)
11. `apogee` - predicted max altitude if engines cut off (m)

### Secondary Outputs
1. `net_force` - total force magnitude (N)
2. `force_heading` - direction of net force (deg)
3. `heading` - rocket orientation (deg)

### Flags
1. `crashed` - True if crash detected
2. `landed` - True if safely on ground

## Constants for Game Balance

```
PLANET_RADIUS = 6000.0  # meters (small for gameplay feel)
SURFACE_GRAVITY = 9.81  # m/s²
ENGINE_THRUST_G = 3.0  # 3G at full throttle
MAX_SAFE_LANDING_SPEED = 5.0  # m/s
CRASH_SPEED = 28.0  # m/s
TAKEOFF_SPEED = 2.0  # m/s minimum to take off
```

## Display Format Example

```
+-------------------- PRIMARY FLIGHT DATA -------------------+
| ALTITUDE:              12450.0 m                          |
| VERTICAL SPEED:       +152.3 m/s                          |
| HORIZONTAL SPEED:      1245.7 m/s                         |
| TOTAL ACCEL:       1.42 G (  13.9 m/s²)   |  180 deg     |
| THRUST:           1.50 G (  14.7 m/s²)   |    0 deg     |
| GRAVITY:              9.12 m/s²         |  180 deg     |
| APOGEE:              78320 m                              |
+-----------------------------------------------------------+
```

## Colors (for UI)
- Green: safe / normal
- Yellow: caution / warning
- Red: dangerous / critical
- Blue: informational

Examples:
- Altitude < 1000m → yellow, < 500m → red
- Vertical speed < -5 m/s near ground → red
- Total acceleration > 3G → red
- Throttle > 90% → yellow
#!/usr/bin/env python3
"""
Rocket Console Telemetry - Refactored per AGENTS-console.md
Clean telemetry display without flickering
"""

import math
import os
import time
import sys

# Import external modules
from planets import get_body_by_name, PLANETS
from detect_orbit_state import detect_orbit_state
from orbit_parameters import compute_orbital_parameters, compute_apoapsis, compute_periapsis
from pilot_guidance import get_pilot_guidance
from hud_mode import determine_hud_mode

# ============================================================
# PHYSICS CONFIG
# ============================================================

# Default planet: Earth
CURRENT_PLANET = get_body_by_name("Earth")
PLANET_RADIUS = CURRENT_PLANET["radius_m"]
PLANET_MU = CURRENT_PLANET["mu"]
SURFACE_GRAVITY = CURRENT_PLANET["surface_gravity"]

ENGINE_THRUST_G = 3.0  # 3G at full throttle
MAX_SAFE_LANDING_SPEED = 5.0  # m/s - safe landing
CRASH_SPEED = 10.0  # m/s - explosion

# Rocket properties
DRY_MASS = 20000  # kg
FUEL_MASS = 80000  # kg

# ============================================================
# HELPER FUNCTIONS
# ============================================================
def deg_to_rad(deg: float) -> float:
    return deg * math.pi / 180.0

def rad_to_deg(rad: float) -> float:
    """Convert radians to degrees where 0=UP, 180=DOWN."""
    deg = (rad * 180.0 / math.pi) % 360
    # Standard: 0=right, 90=up, 180=left, 270=down
    # Ours: 0=up, 90=right, 180=down, 270=left
    # Shift by -90 to convert
    deg = (deg - 90) % 360
    return deg

def vector_magnitude(x: float, y: float) -> float:
    return math.sqrt(x*x + y*y)

def vector_from_heading(heading_deg: float):
    """Returns unit vector from heading. 0° = up."""
    # 0° = up (0,1), 90° = right (1,0), 180° = down (0,-1), 270° = left (-1,0)
    angle = deg_to_rad(heading_deg)
    return math.sin(angle), math.cos(angle)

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

def predict_apogee(height: float, vertical_speed: float, gravity: float) -> float:
    """Predict max altitude if engines cut off now."""
    if vertical_speed <= 0:
        return height
    return height + (vertical_speed ** 2) / (2 * gravity)

# ============================================================
# PHYSICS UPDATE
# ============================================================
def update_physics(state: dict, dt: float) -> dict:
    x = state['x']
    y = state['y']
    vx = state['vx']
    vy = state['vy']
    heading = state['heading']
    throttle = state['throttle']
    engine_on = state['engine_on']
    
    # If already crashed, stop all calculations and keep last values
    if state.get('crashed', False):
        height = max(y - PLANET_RADIUS, 0)
        return {
            'x': x,
            'y': y,
            'vx': vx,
            'vy': vy,
            'heading': heading,
            'throttle': throttle,
            'engine_on': engine_on,
            'height': height,
            'gravity': state.get('gravity', 9.81),
            'gravity_dir': 180,
            'thrust_acc': 0,
            'thrust_g': 0,
            'thrust_dir': 0,
            'total_acc': 0,
            'total_acc_dir': 0,
            'ax': 0,
            'ay': 0,
            'net_force': 0,
            'force_heading': 0,
            'apogee': height,
            'crashed': True,
            'landed': False,
            'landed_damaged': state.get('landed_damaged', False),
            'orbit_state': state.get('orbit_state', 'ballistic_return'),
            'orbit_apoapsis': state.get('orbit_apoapsis'),
            'orbit_periapsis': state.get('orbit_periapsis'),
            'hud_mode': state.get('hud_mode', 'suborbital')
        }
    
    total_mass = DRY_MASS + FUEL_MASS
    height = max(y - PLANET_RADIUS, 0)  # current altitude
    
    # Gravity using planet's mu (inverse-square law)
    r = y  # y is distance from planet center
    g = PLANET_MU / (r * r)
    gravity_force_y = -g * total_mass
    
    # Centrifugal force from horizontal speed (acts outward, counteracts gravity)
    v_horizontal_sq = vx * vx
    centrifugal_acc = v_horizontal_sq / r if r > 0 else 0
    centrifugal_force = centrifugal_acc * total_mass
    
    # Thrust
    thrust_force_x = 0
    thrust_force_y = 0
    thrust_acc = 0
    thrust_g = 0
    thrust_force_mag = 0
    
    if engine_on and throttle > 0:
        thrust_acc = ENGINE_THRUST_G * 9.81 * (throttle / 100.0)
        thrust_g = thrust_acc / 9.81
        thrust_force_mag = thrust_acc * total_mass
        
        ux, uy = vector_from_heading(heading)
        thrust_force_x = ux * thrust_force_mag
        thrust_force_y = uy * thrust_force_mag
    
    # Net force (includes centrifugal)
    net_force_x = thrust_force_x
    net_force_y = gravity_force_y + thrust_force_y + centrifugal_force
    
    # Acceleration
    ax = net_force_x / total_mass
    ay = net_force_y / total_mass
    
    # Update velocity
    vx += ax * dt
    vy += ay * dt
    
    # Update position
    x += vx * dt
    y += vy * dt
    
    # Recalculate height after position update (before collision check!)
    height = max(y - PLANET_RADIUS, 0)
    
    # Keep crashed state from previous frame
    was_crashed = state.get('crashed', False)
    
    # Ground collision - only trigger when falling (vy < 0), not when already on ground
    crashed = was_crashed  # preserve previous crash state
    landed = False
    
    landed_damaged = state.get('landed_damaged', False)
    
    if not was_crashed:
        if height <= 0 and vy < 0:
            impact_speed = vector_magnitude(vx, vy)
            if impact_speed > CRASH_SPEED:
                crashed = True  # exploded - keep impact values visible
                y = PLANET_RADIUS  # place on surface
            elif impact_speed > MAX_SAFE_LANDING_SPEED:
                landed = True
                landed_damaged = True
                y = PLANET_RADIUS
                vy = 0
                vx = 0
            else:
                landed = True
                y = PLANET_RADIUS
                vy = 0
                vx = 0
        elif height <= 0:
            # Already on ground - just ensure y stays at surface
            y = PLANET_RADIUS
    
    # Recalculate height after position update and collision
    height = max(y - PLANET_RADIUS, 0)
    
    # Resultant force heading
    if abs(net_force_x) > 0.001 or abs(net_force_y) > 0.001:
        force_heading = rad_to_deg(math.atan2(net_force_y, net_force_x))
    else:
        force_heading = 0
    
    # Total acceleration
    total_acc = vector_magnitude(ax, ay)
    total_acc_dir = rad_to_deg(math.atan2(ay, ax)) if abs(ax) > 0.001 or abs(ay) > 0.001 else 180
    
    # Thrust direction
    thrust_dir = rad_to_deg(math.atan2(thrust_force_y, thrust_force_x)) if thrust_force_mag > 0 else 0
    
    # Gravity direction (always down = 180)
    gravity_dir = 180
    
    # Apogee prediction
    apogee = predict_apogee(height, vy, g)
    
    # Orbit state detection - convert to planet-centered coordinates
    if height > 0:
        # x = horizontal distance from launch point
        # height = altitude above ground
        # Planet center is at (0, -PLANET_RADIUS) relative to launch
        # So rocket position from center: (x, PLANET_RADIUS + height)
        center_x = x
        center_y = PLANET_RADIUS + height
        orbit_state = detect_orbit_state({
            "x": center_x,
            "y": center_y,
            "vx": vx,
            "vy": vy,
            "planet_radius": PLANET_RADIUS,
            "mu": PLANET_MU
        })
    else:
        orbit_state = "ballistic_return"
    
    # Orbital parameters (apoapsis/periapsis)
    if height > 0:
        center_x = x
        center_y = PLANET_RADIUS + height
        orbit_params = compute_orbital_parameters({
            "x": center_x,
            "y": center_y,
            "vx": vx,
            "vy": vy,
            "mu": PLANET_MU
        })
    else:
        orbit_params = {"apoapsis": None, "periapsis": None}
    
    # HUD mode
    hud = determine_hud_mode({
        "x": x,
        "y": y,
        "vx": vx,
        "vy": vy,
        "planet_radius": PLANET_RADIUS,
        "mu": PLANET_MU
    })
    
    # Return updated state
    return {
        'x': x,
        'y': y,
        'vx': vx,
        'vy': vy,
        'heading': heading,
        'throttle': throttle,
        'engine_on': engine_on,
        'height': height,
        'gravity': g,
        'gravity_dir': gravity_dir,
        'thrust_acc': thrust_acc,
        'thrust_g': thrust_g,
        'thrust_dir': thrust_dir,
        'total_acc': total_acc,
        'total_acc_dir': total_acc_dir,
        'ax': ax,
        'ay': ay,
        'centrifugal_acc': centrifugal_acc,
        'net_force': vector_magnitude(net_force_x, net_force_y),
        'force_heading': force_heading,
        'apogee': apogee,
        'crashed': crashed,
        'landed': landed,
        'landed_damaged': state.get('landed_damaged', False),
        'orbit_state': orbit_state,
        'orbit_apoapsis': orbit_params.get("apoapsis"),
        'orbit_periapsis': orbit_params.get("periapsis"),
        'hud_mode': hud["mode"]
    }

# ============================================================
# INPUT HANDLING
# ============================================================
def get_key():
    if os.name == 'nt':
        import msvcrt
        if msvcrt.kbhit():
            return msvcrt.getch().decode('utf-8').lower()
    else:
        import termios, tty, select, sys
        old = termios.tcgetattr(sys.stdin)
        try:
            tty.setcbreak(sys.stdin.fileno())
            if select.select([sys.stdin], [], [], 0)[0]:
                return sys.stdin.read(1).lower()
        finally:
            termios.tcsetattr(sys.stdin, termios.TCSADRAIN, old)
    return None

def handle_input(state: dict):
    key = get_key()
    if key is None:
        return state
    
    if key == 'q':
        print("\nGoodbye!")
        sys.exit(0)
    elif key == 'r':
        return reset_state()
    elif key == 'e':
        state['engine_on'] = not state['engine_on']
        if state['engine_on'] and state['throttle'] == 0:
            state['throttle'] = 100
    elif key == 'w':
        state['throttle'] = min(100, state['throttle'] + 10)
        if state['throttle'] > 0:
            state['engine_on'] = True
    elif key == 's':
        state['throttle'] = max(0, state['throttle'] - 10)
        if state['throttle'] == 0:
            state['engine_on'] = False
    elif key == 'a':
        state['heading'] = (state['heading'] - 1) % 360
    elif key == 'd':
        state['heading'] = (state['heading'] + 1) % 360
    
    return state

def reset_state() -> dict:
    return {
        'x': 0,
        'y': PLANET_RADIUS,  # distance from planet center (surface)
        'vx': 0,
        'vy': 0,
        'heading': 0,
        'throttle': 0,
        'engine_on': False,
        'landed_damaged': False,
        'crashed': False
    }

# ============================================================
# UI - TELEMETRY DISPLAY
# ============================================================
def format_number(val: float, decimals: int = 1) -> str:
    return f"{val:.{decimals}f}"

def get_color_code(value: float, thresholds: list) -> str:
    """Returns color code: red/yellow/green/blue based on thresholds."""
    if value < thresholds[0]:
        return "\033[92m"  # green
    elif value < thresholds[1]:
        return "\033[93m"  # yellow
    elif value < thresholds[2]:
        return "\033[91m"  # red
    return "\033[94m"  # blue

def render_telemetry(state: dict):
    """Render telemetry display - no flicker version."""
    
    # Clear screen and move cursor to top
    os.system('cls' if os.name == 'nt' else 'clear')
    
    h = state['height']
    vs = state['vy']
    hs = state['vx']
    ax = state.get('ax', 0)
    ay = state.get('ay', 0)
    g = state['gravity']
    ta = state['total_acc']
    thr_g = state['thrust_g']
    apo = state['apogee']
    throt = state['throttle']
    eng = state['engine_on']
    head = state['heading']
    force_dir = state['force_heading']
    nf = state['net_force']
    crashed = state['crashed']
    landed = state['landed']
    
    # Color helpers
    def color(val, low, high):
        if val < low:
            return "\033[92m"  # green
        elif val < high:
            return "\033[93m"  # yellow
        return "\033[91m"  # red
    
    RESET = "\033[0m"
    
    # Build output
    lines = []
    planet_name = CURRENT_PLANET["name"]
    lines.append("=" * 60)
    lines.append(f"ROCKET TELEMETRY - {planet_name}")
    lines.append("=" * 60)
    lines.append(f"Controls: W/S=throttle | A/D=rotate | E=engine | R=reset | Q=quit")
    lines.append(f"Planet: {planet_name} | Radius: {format_distance(PLANET_RADIUS)} | G: {SURFACE_GRAVITY} m/s²")
    lines.append("-" * 60)
    
    # PRIMARY FLIGHT DATA (center, large)
    lines.append("+-------------------- PRIMARY FLIGHT DATA -------------------+")
    
    alt_color = color(h, 1000, 5000)
    alt_str = format_distance(h)
    lines.append(f"| ALTITUDE:         {alt_color}{alt_str:>24}{RESET} |")
    lines.append(f"| DEBUG: y={state.get('y', 0):.0f} vy={vs:.1f} ax={state.get('ax', 0):.1f} ay={state.get('ay', 0):.1f} |")
    
    vs_str = format_number(vs, 1)
    if vs >= 0:
        vs_str = f"+{vs_str}"
    vs_color = color(vs, -5, -10)
    vaccel_color = "\033[92m" if ay > 0 else "\033[91m" if ay < 0 else "\033[0m"
    vaccel_str = f"{'+' if ay > 0 else ''}{format_number(ay, 1)}"
    lines.append(f"| VERTICAL SPEED | ACC: {vs_color}{vs_str:>10} m/s{RESET}  | {vaccel_color}{vaccel_str:>9} m/s²{RESET}     |")
    
    hs_str = format_number(abs(hs), 1)
    haccel_color = "\033[92m" if ax > 0 else "\033[91m" if ax < 0 else "\033[0m"
    haccel_str = f"{'+' if ax > 0 else ''}{format_number(ax, 1)}"
    lines.append(f"| HORIZONTAL SPEED | ACC: {hs_str:>10} m/s    | {haccel_color}{haccel_str:>9} m/s²{RESET}     |")
    
    accel_g = ta / 9.81
    accel_color = color(accel_g, 2, 4)
    accel_dir = int(state['total_acc_dir']) % 360
    lines.append(f"| TOTAL ACCEL:      {accel_color}{accel_g:>7.2f} G ({ta:>6.1f} m/s²){RESET}   |  {accel_dir:>3} deg |")
    
    thrust_color = color(thr_g, 1.5, 3)
    thrust_dir = int(state['thrust_dir']) % 360
    lines.append(f"| THRUST:            {thrust_color}{thr_g:>7.2f} G ({state['thrust_acc']:>6.1f} m/s²){RESET}   |  {thrust_dir:>3} deg |")
    
    lines.append(f"| GRAVITY:           {format_number(g, 2):>10} m/s²         |  {state['gravity_dir']:>3} deg |")
    
    # Centrifugal acceleration
    cf = state.get('centrifugal_acc', 0)
    cf_color = "\033[92m" if cf > 0 else "\033[0m"
    lines.append(f"| CENTRIFUGAL:       {cf_color}{format_number(cf, 2):>10} m/s²{RESET}                       |")
    
    # Show APOGEE only for suborbital (ascending/ballistic)
    hud_mode = state.get('hud_mode', 'suborbital')
    orbit_state = state.get('orbit_state', 'ascending')
    
    if hud_mode == "suborbital":
        apo_color = color(apo, 5000, 10000)
        apo_str = format_distance(apo)
        lines.append(f"| APOGEE:            {apo_color}{apo_str:>24}{RESET} |")
    elif hud_mode == "orbital":
        # Show orbital parameters
        orbit_apo = state.get('orbit_apoapsis')
        orbit_peri = state.get('orbit_periapsis')
        if orbit_apo:
            lines.append(f"| APOAPSIS:         {format_distance(orbit_apo - PLANET_RADIUS):>24} |")
        if orbit_peri:
            lines.append(f"| PERIAPSIS:        {format_distance(orbit_peri - PLANET_RADIUS):>24} |")
    else:  # escape
        lines.append(f"| ESCAPE TRAJECTORY                                    |")
    
    lines.append("+-----------------------------------------------------------+")
    
    # ENGINE STATUS (left)
    lines.append("+-------------------- ENGINE STATUS -----------------------+")
    eng_str = f"{'\033[92m' if eng else '\033[91m'}{'ON' if eng else 'OFF'}{RESET}"
    lines.append(f"| ENGINE:          {eng_str:<33} |")
    lines.append(f"| THROTTLE:        {throt:>6.0f} %                            |")
    lines.append(f"| HEADING:         {head:>6.0f}°                             |")
    lines.append(f"| MASS:            {DRY_MASS + FUEL_MASS:>6} kg (dry {DRY_MASS}, fuel {FUEL_MASS})     |")
    lines.append("+-----------------------------------------------------------+")
    
    # NAVIGATION (right)
    lines.append("+-------------------- NAVIGATION -------------------------+")
    lines.append(f"| FORCE DIR:       {force_dir:>6.1f}°                            |")
    lines.append(f"| NET FORCE:       {nf:>10.0f} N                       |")
    lines.append("+-----------------------------------------------------------+")
    
    # STATUS
    lines.append("+-------------------- STATUS -----------------------------+")
    
    # Orbit state display
    state_colors = {
        "ascending": "\033[92m",
        "ballistic_return": "\033[93m",
        "orbit": "\033[94m",
        "escape": "\033[91m"
    }
    state_color = state_colors.get(orbit_state, "\033[92m")
    lines.append(f"| FLIGHT MODE:      {state_color}{orbit_state.upper():<20}{RESET}          |")
    
    if crashed:
        lines.append(f"| \033[91m!!! CRASH - ROCKET DESTROYED !!!{RESET}                       |")
    elif landed:
        if state.get('landed_damaged', False):
            lines.append(f"| \033[93mLANDED WITH DAMAGE{RESET}                                   |")
        else:
            lines.append(f"| \033[92mLANDED SAFELY{RESET}                                       |")
    elif h < 100 and vs < -MAX_SAFE_LANDING_SPEED:
        lines.append(f"| \033[91m!!! WARNING: HIGH DESCENT RATE !!!{RESET}                   |")
    else:
        lines.append(f"| Status: {'FLYING' if h > 0 else 'GROUND'}")
    lines.append("+-----------------------------------------------------------+")
    
    # Pilot guidance
    guidance = get_pilot_guidance(state)
    lines.append(f"| PILOT GUIDANCE: {guidance}")
    lines.append("=" * 60)
    
    print("\n".join(lines))

# ============================================================
# MAIN LOOP
# ============================================================
def main():
    state = reset_state()
    dt = 0.05  # 50ms timestep
    
    while True:
        state = handle_input(state)
        state = update_physics(state, dt)
        render_telemetry(state)
        time.sleep(0.02)  # ~50 FPS

if __name__ == "__main__":
    main()
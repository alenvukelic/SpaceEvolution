# detect_orbit_state.py
# Universal orbital-state classifier for any celestial body

import math
from planets import PLANETS, MOONS, SUN


def detect_orbit_state(state):
    """
    Determines whether the rocket is in one of the following states:

    - 'ascending'         → vertical_speed > 0, not in orbit, not escaping
    - 'ballistic_return'  → falling back toward the planet
    - 'orbit'             → bound trajectory with perigee above planet surface
    - 'escape'            → hyperbolic trajectory (positive orbital energy)

    Usage:
        state_type = detect_orbit_state(state)

        if state_type in ("ascending", "ballistic_return"):
            show_apogee = True
        else:
            show_apogee = False
    """

    # Required state fields:
    # state['x'], state['y']          → position (meters)
    # state['vx'], state['vy']        → velocity (m/s)
    # state['planet_radius']          → radius of the body (meters)
    # state['mu']                     → gravitational parameter GM (m^3/s^2)

    x = state["x"]
    y = state["y"]
    vx = state["vx"]
    vy = state["vy"]

    planet_radius = state["planet_radius"]
    mu = state["mu"]  # GM of the planet/moon

    # Distance from center of the body
    r = math.sqrt(x*x + y*y)

    # Speed magnitude
    v = math.sqrt(vx*vx + vy*vy)

    # ---------------------------------------------------------
    # 1) Specific orbital energy
    # ---------------------------------------------------------
    # ε = v^2/2 - μ/r
    epsilon = (v*v)/2 - mu/r

    # Escape trajectory (hyperbolic)
    if epsilon > 0:
        return "escape"

    # ---------------------------------------------------------
    # 2) Bound trajectory → compute orbital parameters
    # ---------------------------------------------------------

    # Semi-major axis
    a = -mu / (2 * epsilon)

    # Specific angular momentum (2D cross product magnitude)
    h = abs(x*vy - y*vx)

    # Eccentricity
    e = math.sqrt(1 + (2 * epsilon * h*h) / (mu*mu))

    # Perigee distance
    rp = a * (1 - e)

    # ---------------------------------------------------------
    # 3) Orbit check
    # ---------------------------------------------------------
    if rp > planet_radius:
        return "orbit"

    # ---------------------------------------------------------
    # 4) Not in orbit → ballistic or ascending
    # ---------------------------------------------------------
    if vy > 0:
        return "ascending"

    return "ballistic_return"

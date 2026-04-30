# orbit_parameters.py
# Universal apoapsis & periapsis calculation for any celestial body
# Usage Example (Earth):
"""
from orbit_parameters import compute_apoapsis, compute_periapsis
from planets import get_body_by_name

earth = get_body_by_name("Earth")

state = {
    "x": 0,
    "y": earth["radius_m"] + 100_000,  # 100 km altitude
    "vx": 7800,  # m/s (LEO-ish)
    "vy": 0,
    "mu": earth["mu"]
}

apo = compute_apoapsis(state)
peri = compute_periapsis(state)

print("Apoapsis:", apo)
print("Periapsis:", peri)

"""
import math

def compute_orbital_parameters(state):
    """
    Computes apoapsis and periapsis distances (meters) for the current trajectory.
    Works for any celestial body (planet or moon).

    Returns:
        {
            "semi_major_axis": a,
            "eccentricity": e,
            "apoapsis": ra,
            "periapsis": rp
        }

    Required state fields:
        state["x"], state["y"]       → position (meters)
        state["vx"], state["vy"]     → velocity (m/s)
        state["mu"]                  → gravitational parameter GM (m^3/s^2)
    """

    x = state["x"]
    y = state["y"]
    vx = state["vx"]
    vy = state["vy"]
    mu = state["mu"]

    # Distance from center
    r = math.sqrt(x*x + y*y)

    # Speed magnitude
    v = math.sqrt(vx*vx + vy*vy)

    # Specific orbital energy
    epsilon = (v*v)/2 - mu/r

    # If epsilon >= 0 → no apoapsis/periapsis (escape trajectory)
    if epsilon >= 0:
        return {
            "semi_major_axis": None,
            "eccentricity": None,
            "apoapsis": None,
            "periapsis": None
        }

    # Semi-major axis
    a = -mu / (2 * epsilon)

    # Specific angular momentum (2D)
    h = abs(x*vy - y*vx)

    # Eccentricity
    e = math.sqrt(1 + (2 * epsilon * h*h) / (mu*mu))

    # Apoapsis & periapsis distances
    ra = a * (1 + e)
    rp = a * (1 - e)

    return {
        "semi_major_axis": a,
        "eccentricity": e,
        "apoapsis": ra,
        "periapsis": rp
    }


def compute_apoapsis(state):
    """
    Returns apoapsis distance (meters) or None if not in a bound orbit.
    """
    params = compute_orbital_parameters(state)
    return params["apoapsis"]


def compute_periapsis(state):
    """
    Returns periapsis distance (meters) or None if not in a bound orbit.
    """
    params = compute_orbital_parameters(state)
    return params["periapsis"]

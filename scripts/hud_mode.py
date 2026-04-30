# hud_mode.py

from detect_orbit_state import detect_orbit_state

def determine_hud_mode(state):
    """
    Returns a dictionary describing which HUD elements should be visible,
    based on the current orbital state.

    HUD modes:
        - SUBORBITAL: ascending or ballistic return
        - ORBITAL: stable orbit (apoapsis/periapsis)
        - ESCAPE: hyperbolic trajectory (leaving the system)

    Returns:
        {
            "mode": "suborbital" | "orbital" | "escape",
            "show_apogee": bool,
            "show_orbital_params": bool,
            "show_escape_params": bool
        }
    """

    state_type = detect_orbit_state(state)

    # ---------------------------------------------------------
    # SUBORBITAL FLIGHT (ascending or falling back)
    # ---------------------------------------------------------
    """
    SUBORBITAL HUD
        Show:
        - Apogee
        - Vertical speed
        - Landing predictions
        - Gravity
        - Thrust
        - Total acceleration
        Hide:
        - Apoapsis
        - Periapsis
        - Orbital period
        
        This is the SpaceX‑style ascent/landing HUD.
    """
    if state_type in ("ascending", "ballistic_return"):
        return {
            "mode": "suborbital",
            "show_apogee": True,
            "show_orbital_params": False,
            "show_escape_params": False
        }

    # ---------------------------------------------------------
    # ORBITAL FLIGHT (apoapsis/periapsis exist)
    # ---------------------------------------------------------
    """
    ORBITAL HUD
        Show:
        - Apoapsis
        - Periapsis
        - Semi‑major axis
        - Eccentricity
        - Orbital period
        - True anomaly (optional)
        Hide:
        - Apogee (no longer meaningful)
        
        This is the Starship/Dragon orbital telemetry mode.
    """
    if state_type == "orbit":
        return {
            "mode": "orbital",
            "show_apogee": False,
            "show_orbital_params": True,
            "show_escape_params": False
        }

    # ---------------------------------------------------------
    # ESCAPE TRAJECTORY (hyperbolic)
    # ---------------------------------------------------------
    """
    ESCAPE HUD
    Show:
    - Distance from Sun
    - Heliocentric velocity
    - Escape velocity margin
    - Trajectory angle
    Hide:
    - Apogee
    - Apoapsis/periapsis

    This is used for interplanetary or hyperbolic trajectories.    
    """
    if state_type == "escape":
        return {
            "mode": "escape",
            "show_apogee": False,
            "show_orbital_params": False,
            "show_escape_params": True
        }

    # Fallback (should never happen)
    return {
        "mode": "unknown",
        "show_apogee": False,
        "show_orbital_params": False,
        "show_escape_params": False
    }

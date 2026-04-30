# planets.py
# Simplified Solar System data for a game-style simulation (not for precise science)

import math

G = 6.67430e-11  # gravitational constant (m^3 / kg / s^2)

# -------------------------------------------------------------------
# STAR
# -------------------------------------------------------------------

SUN = {
    "name": "Sun",
    "radius_m": 696_340e3,
    "mass_kg": 1.9885e30,
    "surface_gravity": 274.0,
    "color": (255, 220, 120),
    "rotation_period": 25.0 * 24 * 3600,  # ~25 days (equator)
    "atmosphere_height": 0.0,
    "has_rings": False,
}

SUN["mu"] = G * SUN["mass_kg"]

# -------------------------------------------------------------------
# PLANETS
# -------------------------------------------------------------------

PLANETS = [
    {
        "order": 1,
        "name": "Mercury",
        "radius_m": 2_439.4e3,
        "mass_kg": 0.330103e24,
        "surface_gravity": 3.70,
        "orbital_speed_kms": 47.36,
        "orbital_radius_m": 57.9e9,
        "color": (169, 169, 169),
        "atmosphere_height": 0.0,
        "rotation_period": 58.646 * 24 * 3600,  # days
        "has_rings": False,
    },
    {
        "order": 2,
        "name": "Venus",
        "radius_m": 6_051.8e3,
        "mass_kg": 4.86731e24,
        "surface_gravity": 8.87,
        "orbital_speed_kms": 35.02,
        "orbital_radius_m": 108.2e9,
        "color": (218, 165, 32),
        "atmosphere_height": 250_000.0,
        "rotation_period": -243.0 * 24 * 3600,  # retrograde
        "has_rings": False,
    },
    {
        "order": 3,
        "name": "Earth",
        "radius_m": 6_371.0e3,
        "mass_kg": 5.97217e24,
        "surface_gravity": 9.81,
        "orbital_speed_kms": 29.78,
        "orbital_radius_m": 149.6e9,
        "color": (80, 120, 255),
        "atmosphere_height": 100_000.0,
        "rotation_period": 23.934 * 3600,
        "has_rings": False,
    },
    {
        "order": 4,
        "name": "Mars",
        "radius_m": 3_389.5e3,
        "mass_kg": 0.641691e24,
        "surface_gravity": 3.71,
        "orbital_speed_kms": 24.07,
        "orbital_radius_m": 227.9e9,
        "color": (188, 39, 50),
        "atmosphere_height": 40_000.0,
        "rotation_period": 24.6229 * 3600,
        "has_rings": False,
    },
    {
        "order": 5,
        "name": "Jupiter",
        "radius_m": 69_911e3,
        "mass_kg": 1_898.125e24,
        "surface_gravity": 24.79,
        "orbital_speed_kms": 13.07,
        "orbital_radius_m": 778.5e9,
        "color": (210, 180, 140),
        "atmosphere_height": 300_000.0,
        "rotation_period": 9.925 * 3600,
        "has_rings": True,
    },
    {
        "order": 6,
        "name": "Saturn",
        "radius_m": 58_232e3,
        "mass_kg": 568.317e24,
        "surface_gravity": 10.44,
        "orbital_speed_kms": 9.69,
        "orbital_radius_m": 1.433e12,
        "color": (222, 184, 135),
        "atmosphere_height": 300_000.0,
        "rotation_period": 10.7 * 3600,
        "has_rings": True,
    },
    {
        "order": 7,
        "name": "Uranus",
        "radius_m": 25_362e3,
        "mass_kg": 86.8099e24,
        "surface_gravity": 8.87,
        "orbital_speed_kms": 6.81,
        "orbital_radius_m": 2.877e12,
        "color": (173, 216, 230),
        "atmosphere_height": 200_000.0,
        "rotation_period": -17.24 * 3600,  # retrograde-ish
        "has_rings": True,
    },
    {
        "order": 8,
        "name": "Neptune",
        "radius_m": 24_622e3,
        "mass_kg": 102.4092e24,
        "surface_gravity": 11.15,
        "orbital_speed_kms": 5.43,
        "orbital_radius_m": 4.503e12,
        "color": (70, 130, 180),
        "atmosphere_height": 200_000.0,
        "rotation_period": 16.11 * 3600,
        "has_rings": True,
    },
]

# compute mu for each planet
for p in PLANETS:
    p["mu"] = G * p["mass_kg"]

# -------------------------------------------------------------------
# MOONS (simplified, only a few key ones)
# -------------------------------------------------------------------

MOONS = [
    # Earth
    {
        "name": "Moon",
        "parent": "Earth",
        "radius_m": 1_737.4e3,
        "mass_kg": 7.3477e22,
        "surface_gravity": 1.62,
        "orbital_radius_m": 384_400e3,
        "orbital_speed_kms": 1.022,
        "color": (200, 200, 200),
        "atmosphere_height": 0.0,
        "rotation_period": 27.32 * 24 * 3600,
        "has_rings": False,
    },
    # Mars
    {
        "name": "Phobos",
        "parent": "Mars",
        "radius_m": 11_266.7,  # ~11 km
        "mass_kg": 1.0659e16,
        "surface_gravity": 0.0057,
        "orbital_radius_m": 9_376e3 + 3_389.5e3,  # altitude + Mars radius
        "orbital_speed_kms": 2.138,
        "color": (150, 120, 120),
        "atmosphere_height": 0.0,
        "rotation_period": 7.66 * 3600,
        "has_rings": False,
    },
    {
        "name": "Deimos",
        "parent": "Mars",
        "radius_m": 6_200.0,
        "mass_kg": 1.4762e15,
        "surface_gravity": 0.003,
        "orbital_radius_m": 23_463e3 + 3_389.5e3,
        "orbital_speed_kms": 1.351,
        "color": (160, 130, 130),
        "atmosphere_height": 0.0,
        "rotation_period": 30.3 * 3600,
        "has_rings": False,
    },
    # Jupiter (Galilean moons)
    {
        "name": "Io",
        "parent": "Jupiter",
        "radius_m": 1_821.6e3,
        "mass_kg": 8.9319e22,
        "surface_gravity": 1.80,
        "orbital_radius_m": 421_700e3,
        "orbital_speed_kms": 17.334,
        "color": (230, 200, 120),
        "atmosphere_height": 0.0,
        "rotation_period": 1.769 * 24 * 3600,
        "has_rings": False,
    },
    {
        "name": "Europa",
        "parent": "Jupiter",
        "radius_m": 1_560.8e3,
        "mass_kg": 4.7998e22,
        "surface_gravity": 1.31,
        "orbital_radius_m": 671_100e3,
        "orbital_speed_kms": 13.74,
        "color": (210, 210, 230),
        "atmosphere_height": 0.0,
        "rotation_period": 3.551 * 24 * 3600,
        "has_rings": False,
    },
    {
        "name": "Ganymede",
        "parent": "Jupiter",
        "radius_m": 2_634.1e3,
        "mass_kg": 1.4819e23,
        "surface_gravity": 1.43,
        "orbital_radius_m": 1_070_400e3,
        "orbital_speed_kms": 10.88,
        "color": (190, 190, 200),
        "atmosphere_height": 0.0,
        "rotation_period": 7.155 * 24 * 3600,
        "has_rings": False,
    },
    {
        "name": "Callisto",
        "parent": "Jupiter",
        "radius_m": 2_410.3e3,
        "mass_kg": 1.0759e23,
        "surface_gravity": 1.24,
        "orbital_radius_m": 1_882_700e3,
        "orbital_speed_kms": 8.20,
        "color": (160, 150, 150),
        "atmosphere_height": 0.0,
        "rotation_period": 16.69 * 24 * 3600,
        "has_rings": False,
    },
    # Saturn
    {
        "name": "Titan",
        "parent": "Saturn",
        "radius_m": 2_574.7e3,
        "mass_kg": 1.3452e23,
        "surface_gravity": 1.35,
        "orbital_radius_m": 1_221_870e3,
        "orbital_speed_kms": 5.57,
        "color": (210, 180, 120),
        "atmosphere_height": 600_000.0,
        "rotation_period": 15.95 * 24 * 3600,
        "has_rings": False,
    },
    {
        "name": "Enceladus",
        "parent": "Saturn",
        "radius_m": 252.1e3,
        "mass_kg": 1.0802e20,
        "surface_gravity": 0.113,
        "orbital_radius_m": 237_948e3,
        "orbital_speed_kms": 12.64,
        "color": (220, 220, 255),
        "atmosphere_height": 0.0,
        "rotation_period": 1.37 * 24 * 3600,
        "has_rings": False,
    },
]

for m in MOONS:
    m["mu"] = G * m["mass_kg"]

# -------------------------------------------------------------------
# ORBIT HELPERS
# -------------------------------------------------------------------

def get_body_by_name(name: str):
    if name == "Sun":
        return SUN
    for p in PLANETS:
        if p["name"] == name:
            return p
    for m in MOONS:
        if m["name"] == name:
            return m
    return None


def get_planet_position(planet: dict, time_seconds: float):
    """
    Simple circular orbit around the Sun.
    Returns (x, y) in meters.
    """
    r = planet["orbital_radius_m"]
    v = planet["orbital_speed_kms"] * 1000.0
    omega = v / r
    angle = omega * time_seconds
    return (
        r * math.cos(angle),
        r * math.sin(angle),
    )


def get_moon_position(moon: dict, time_seconds: float):
    """
    Simple circular orbit around parent planet.
    Returns (x, y) in meters in heliocentric frame.
    """
    parent = get_body_by_name(moon["parent"])
    if parent is None:
        raise ValueError(f"Parent body '{moon['parent']}' not found")

    # parent position around Sun
    px, py = get_planet_position(parent, time_seconds)

    r = moon["orbital_radius_m"]
    v = moon["orbital_speed_kms"] * 1000.0
    omega = v / r
    angle = omega * time_seconds

    mx = px + r * math.cos(angle)
    my = py + r * math.sin(angle)
    return mx, my

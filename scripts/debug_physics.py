#!/usr/bin/env python3
"""
Simple physics debug - test rocket physics without Godot
"""

# Constants (matching flight_view.gd)
EARTH_RADIUS = 6000.0
G0 = 9.81
ALTITUDE_THRESHOLD = 0.0  # altitude <= 0 means on ground
CRASH_SPEED = 28.0

# Initial state
position = EARTH_RADIUS + 10.0  # 10m above ground (altitude = 10)
velocity_y = 0.0
throttle = 0.0
engines_on = False
landed = True

# Rocket properties
mass = 10.0  # approximate mass in tonnes
thrust = 200.0  # kN (200,000 N)
thrust_accel = thrust * 1000 / (mass * 1000)  # m/s^2

print("=== ROCKET PHYSICS DEBUG ===")
print(f"Initial: altitude={position - EARTH_RADIUS:.1f}m, velocity={velocity_y:.2f} m/s, landed={landed}")
print(f"Thrust: {thrust} kN, thrust_accel: {thrust_accel:.1f} m/s^2")
print(f"Gravity: {G0} m/s^2 (Vector2.DOWN)")
print()

# Test 1: With engines OFF, no throttle
print("--- TEST 1: Engines OFF, Throttle 0% ---")
for i in range(5):
    print(f"Step {i}: altitude={position - EARTH_RADIUS:.2f}m, v_y={velocity_y:.4f}, landed={landed}")

print()

# Test 2: With engines OFF but throttle changes (to simulate input leak)
print("--- TEST 2: Check throttle value ---")
throttle = 0.0
print(f"throttle = {throttle}")

# Simulate one physics step with engines OFF
delta = 0.016  # ~60 FPS

# Apply gravity (Vector2.DOWN)
gravity_accel = G0

# Apply thrust (only if engines_on AND throttle > 0)
if engines_on:
    thrust_accel_current = thrust_accel * throttle
else:
    thrust_accel_current = 0.0

total_accel = gravity_accel - thrust_accel_current

velocity_y += total_accel * delta

print(f"After 1 step (engines_off, throttle=0):")
print(f"  gravity_accel = {gravity_accel}")
print(f"  thrust_accel = {thrust_accel_current}")
print(f"  total_accel = {total_accel}")
print(f"  velocity_y = {velocity_y}")

# Check ground collision
altitude = position - EARTH_RADIUS
print(f"  altitude = {altitude}")

if altitude <= 0:
    print("  -> ON GROUND, setting velocity = 0")
    velocity_y = 0
    landed = True

print()

# Test 3: What if engines_on is accidentally True?
print("--- TEST 3: Debug engines_on state ---")
# Check default state
print(f"Default engines_on: {engines_on}")
print(f"Default throttle: {throttle}")

# Try simulating with engines ON but throttle 0
velocity_y = 0.0
engines_on = True
throttle = 0.0
thrust_accel_current = thrust_accel * throttle  # 0 * anything = 0

total_accel = G0 - thrust_accel_current
velocity_y += total_accel * delta

print(f"With engines_on=True but throttle=0:")
print(f"  thrust_accel = {thrust_accel_current}")
print(f"  velocity_y = {velocity_y}")

print()

# Test 4: What happens without was_landed check
print("--- TEST 4: Without was_landed check (broken physics) ---")
# This is what happens if we DON'T check was_landed
position = EARTH_RADIUS + 10.0
velocity_y = 0.0
landed = False  # This is what the code might set

# Simulate one step WITHOUT landed check
for step in range(3):
    gravity_accel = G0
    if engines_on and throttle > 0:
        thrust_accel_current = thrust_accel * throttle
    else:
        thrust_accel_current = 0.0

    # PROBLEM: This always applies gravity, even when landed!
    velocity_y += (G0 - thrust_accel_current) * delta

    altitude = position - EARTH_RADIUS
    if altitude <= 0:
        landed = True

    print(f"Step {step}: alt={altitude:.2f}, v_y={velocity_y:.4f}, landed={landed}")

print()

# Test 5: With was_landed check (correct physics)
print("--- TEST 5: With was_landed check (correct physics) ---")
position = EARTH_RADIUS + 10.0
velocity_y = 0.0
landed = True  # Start landed

for step in range(3):
    # If was_landed, velocity stays at 0!
    was_landed = landed

    gravity_accel = G0
    if engines_on and throttle > 0:
        thrust_accel_current = thrust_accel * throttle
    else:
        thrust_accel_current = 0.0

    if was_landed:
        velocity_y = 0  # THIS IS THE KEY!
    else:
        velocity_y += (G0 - thrust_accel_current) * delta

    altitude = position - EARTH_RADIUS - velocity_y * delta  # approximate

    print(f"Step {step}: was_landed={was_landed}, velocity_y={velocity_y:.4f}")

print()

print("=== CONCLUSION ===")
print("If velocity keeps increasing without engines:")
print("1. Check if engines_on is accidentally True")
print("2. Check if was_landed check is missing")
print("3. Check if landed flag is being set to False incorrectly")
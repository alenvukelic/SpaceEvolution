#!/usr/bin/env python3
"""
Simple 1D Rocket Simulator - Test takeoff and landing physics
Positive velocity = going UP (away from ground)
Negative velocity = falling DOWN (toward ground)
"""

# Constants
G = 9.81  # m/s² (1G)
ENGINE_THRUST = 3 * G  # 3G thrust = 29.43 m/s²
DT = 0.1  # time step (seconds)
TAKEOFF_SPEED = 2.0  # m/s upward to take off
CRASH_SPEED = 28.0  # m/s

class Rocket:
    def __init__(self):
        self.altitude = 0.0  # meters above ground
        self.velocity = 0.0  # m/s (positive = up, negative = down)
        self.engine_on = False
        self.flying = False
        self.crashed = False
    
    def update(self, dt):
        if self.crashed:
            return
        
        # Calculate acceleration
        if not self.flying:
            # On ground - no gravity, only thrust can accelerate
            if self.engine_on:
                self.velocity += ENGINE_THRUST * dt
            else:
                self.velocity = 0.0  # stationary on ground
        else:
            # In flight
            if self.engine_on:
                # Thrust > Gravity = going up
                accel = ENGINE_THRUST - G
            else:
                # Engine off = falling
                accel = -G
            
            self.velocity += accel * dt
        
        # Update altitude
        self.altitude += self.velocity * dt
        
        # Ground collision
        if self.altitude <= 0.0:
            self.altitude = 0.0
            if self.velocity < -CRASH_SPEED:
                self.crashed = True
                return "CRASH!"
            elif self.velocity < 0:
                # Touchdown with some downward speed
                if abs(self.velocity) > 1.0:
                    return f"LANDED (speed: {self.velocity:.1f})"
                else:
                    self.flying = False
                    self.velocity = 0.0
                    return "ON GROUND"
            else:
                self.flying = False
                self.velocity = 0.0
                return "ON GROUND"
        else:
            # In the air
            if not self.flying and self.velocity > TAKEOFF_SPEED:
                self.flying = True
                return "LIFTOFF!"
        
        return None

def run_test(name, steps, rocket, engine_states):
    print(f"\n{'='*60}")
    print(f"TEST: {name}")
    print(f"{'='*60}")
    print(f"{'Step':<6} {'Alt':>8} {'Vel':>8} {'Engine':>8} {'Status':>20}")
    print("-" * 60)
    
    for i in range(steps):
        if i < len(engine_states):
            rocket.engine_on = engine_states[i]
        
        status = rocket.update(DT)
        
        status_str = status if status else ""
        alt_str = f"{rocket.altitude:7.1f}m"
        vel_str = f"{rocket.velocity:7.1f}m/s"
        eng_str = "ON" if rocket.engine_on else "OFF"
        
        print(f"{i:<6} {alt_str:>8} {vel_str:>8} {eng_str:>8} {status_str:>20}")
        
        if status and ("LIFTOFF" in status or "CRASH" in status):
            break
    
    print(f"\nFinal: Alt={rocket.altitude:.1f}m, Vel={rocket.velocity:.1f}m/s, Flying={rocket.flying}, Crashed={rocket.crashed}")

print("\n" + "="*60)
print("ROCKET PHYSICS SIMULATOR (1D)")
print("="*60)
print(f"Gravity: {G:.1f} m/s² (1G)")
print(f"Engine: {ENGINE_THRUST:.1f} m/s² (3G)")
print(f"Net accel (engine ON): {ENGINE_THRUST - G:.1f} m/s² (positive = going up)")
print(f"Net accel (engine OFF): {-G:.1f} m/s² (negative = falling)")
print(f"Takeoff speed threshold: {TAKEOFF_SPEED} m/s")

# Test 1: Takeoff with engine on
r1 = Rocket()
run_test("Takeoff - full throttle", 40, r1, [True] * 40)

# Test 2: Takeoff then engine off (coast)
r2 = Rocket()
run_test("Takeoff then coast (engine off at step 20)", 50, r2, [True]*20 + [False]*30)

# Test 3: Slow throttle - engine on then off immediately
r3 = Rocket()
run_test("Engine pulse - on then off", 20, r3, [True]*3 + [False]*17)

# Test 4: Landing from height
r4 = Rocket()
r4.altitude = 50.0
r4.velocity = -5.0
r4.flying = True
run_test("Landing - falling from 50m", 30, r4, [False] * 30)

# Test 5: Engine on during descent - should decelerate but still fall
r5 = Rocket()
r5.altitude = 50.0
r5.velocity = -10.0
r5.flying = True
run_test("Glide with engine - try to slow descent", 20, r5, [True] * 20)

print("\n" + "="*60)
print("EXPECTED BEHAVIOR")
print("="*60)
print("""
TAKEOFF (engine ON):
- Acceleration = 3G - 1G = +2G
- Velocity increases from 0 → +2 → +4 → +6 ... (going up)
- When velocity > 2 m/s → LIFTOFF!

COAST (engine OFF):
- Acceleration = -1G (gravity only)
- Velocity decreases: +6 → +4 → +2 → 0 → -2 → -4 ... (falls)
- When crosses 0, starts falling down

LANDING (engine OFF, falling):
- When altitude <= 0:
  - speed > 28 m/s → CRASH!
  - speed < 28 m/s → LANDED (stop)

GLIDE (engine ON while falling):
- Acceleration = 3G - 1G = +2G (upward)
- But starting from negative velocity
- Still falls but slower: -10 → -8 → -6 → -4 → ...
""")
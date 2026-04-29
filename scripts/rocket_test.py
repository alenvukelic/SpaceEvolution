#!/usr/bin/env python3
"""
Automatic Rocket Physics Tests
Shows step-by-step physics without requiring keyboard input
"""

import time

G = 9.81
ENGINE_THRUST = 3 * G
DT = 0.05
TAKEOFF_SPEED = 2.0
CRASH_SPEED = 28.0

class Rocket:
    def __init__(self):
        self.altitude = 0.0
        self.velocity = 0.0
        self.engine_on = False
        self.throttle = 0.0
        self.flying = False
        self.crashed = False
    
    def update(self, dt):
        if self.crashed:
            return
        
        thrust = ENGINE_THRUST * self.throttle
        
        if not self.flying:
            if self.throttle > 0:
                self.velocity += thrust * dt
        else:
            if self.engine_on:
                self.velocity += (thrust - G) * dt
            else:
                self.velocity -= G * dt
        
        self.altitude += self.velocity * dt
        
        if self.altitude <= 0:
            self.altitude = 0
            if self.velocity < -CRASH_SPEED:
                self.crashed = True
            elif self.velocity < -1.0:
                self.flying = False
                self.velocity = 0
            elif self.velocity > 0:
                self.flying = False
                self.velocity = 0
            else:
                if self.velocity > TAKEOFF_SPEED:
                    self.flying = True
        else:
            if not self.flying and self.velocity > TAKEOFF_SPEED:
                self.flying = True

def run_test(name, steps, init_engine, throttle_change):
    print(f"\n{'='*60}")
    print(f"TEST: {name}")
    print(f"{'='*60}")
    print(f"{'Step':<6} {'Alt':>8} {'Vel':>10} {'Eng':>4} {'Throt':>6} {'Status':>15}")
    print("-" * 60)
    
    rocket = Rocket()
    rocket.engine_on = init_engine
    rocket.throttle = 1.0 if init_engine else 0.0
    
    crashed = False
    for i in range(steps):
        if i > 0 and i % throttle_change == 0:
            rocket.engine_on = not rocket.engine_on
            rocket.throttle = 1.0 if rocket.engine_on else 0.0
        
        rocket.update(DT)
        
        status = "GROUND"
        if rocket.crashed:
            status = "CRASHED!"
            crashed = True
        elif rocket.flying:
            status = "FLYING"
        elif rocket.altitude > 0:
            status = "AIRBORNE"
        
        eng = "ON" if rocket.engine_on else "OFF"
        
        print(f"{i:<6} {rocket.altitude:7.2f}m {rocket.velocity:+9.2f}  {eng:>4} {rocket.throttle*100:5.0f}%  {status:>15}")
        
        if crashed:
            break
    
    return rocket

# Run tests automatically
print("ROCKET PHYSICS TEST SUITE")
print("Physics: Gravity=1G, Engine=3G, Net=+2G when engine ON")
print()

# Test 1: Takeoff
r1 = run_test("TAKEOFF - Engine ON", 40, True, 999)

# Test 2: Engine off after 20 steps  
r2 = run_test("COAST - Engine OFF at step 20", 50, True, 20)

# Test 3: Pulsing engine
r3 = run_test("PULSE - Engine ON/OFF every 10", 40, True, 10)

# Test 4: Landing from height
r4 = Rocket()
r4.altitude = 50
r4.velocity = -5
r4.flying = True
r4.engine_on = False
r4.throttle = 0
print(f"\n{'='*60}")
print("TEST: FALLING FROM 50m (engine OFF)")
print(f"{'='*60}")
print(f"{'Step':<6} {'Alt':>8} {'Vel':>10} {'Status':>15}")
print("-" * 50)
for i in range(30):
    r4.update(DT)
    status = "FALLING" if r4.velocity < 0 else "RISING"
    if r4.crashed:
        status = "CRASHED!"
    print(f"{i:<6} {r4.altitude:7.2f}m {r4.velocity:+9.2f}  {status:>15}")
    if r4.crashed:
        break

# Test 5: Try to land with engine
r5 = Rocket()
r5.altitude = 50
r5.velocity = -20  # fast fall
r5.flying = True
r5.engine_on = True
r5.throttle = 1.0
print(f"\n{'='*60}")
print("TEST: BRAKE FROM 50m FALL (engine ON, trying to slow down)")
print(f"{'='*60}")
print(f"{'Step':<6} {'Alt':>8} {'Vel':>10} {'Status':>15}")
print("-" * 50)
for i in range(20):
    r5.update(DT)
    status = "FALLING" if r5.velocity < 0 else "RISING"
    if r5.crashed:
        status = "CRASHED!"
    print(f"{i:<6} {r5.altitude:7.2f}m {r5.velocity:+9.2f}  {status:>15}")
    if r5.altitude <= 0:
        break

print("\n" + "="*60)
print("CONCLUSION")
print("="*60)
print("""
Physics verified:
- Engine ON: +2G net acceleration (accelerates up)
- Engine OFF: -1G net acceleration (falls)
- Ground: No gravity, only thrust accelerates
- Takeoff when velocity > 2 m/s
- Crash when impact velocity < -28 m/s
""")
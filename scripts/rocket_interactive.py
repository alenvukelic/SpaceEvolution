#!/usr/bin/env python3
"""
Interactive 1D Rocket Simulator
Controls: E = engine ON/OFF, W = throttle up, S = throttle down, Q = quit
"""

import os
import sys
import time

# Constants
G = 9.81  # m/s² (1G)
ENGINE_THRUST = 3 * G  # 3G thrust = 29.43 m/s²
DT = 0.05  # time step (seconds)
TAKEOFF_SPEED = 2.0  # m/s upward to take off
CRASH_SPEED = 28.0  # m/s

class Rocket:
    def __init__(self):
        self.altitude = 0.0
        self.velocity = 0.0  # positive = up, negative = down
        self.engine_on = False
        self.throttle = 0.0  # 0.0 to 1.0
        self.flying = False
        self.crashed = False
    
    def update(self, dt):
        if self.crashed:
            return
        
        thrust = ENGINE_THRUST * self.throttle
        
        if not self.flying:
            # On ground - only thrust can accelerate (no gravity)
            if self.throttle > 0:
                self.velocity += thrust * dt
        else:
            # In flight
            if self.engine_on:
                # Thrust - Gravity
                self.velocity += (thrust - G) * dt
            else:
                # Falling - only gravity
                self.velocity -= G * dt
        
        self.altitude += self.velocity * dt
        
        # Ground collision
        if self.altitude <= 0:
            self.altitude = 0
            if self.velocity < -CRASH_SPEED:
                self.crashed = True
            elif self.velocity < -1.0:
                if self.throttle > 0 and self.velocity > -CRASH_SPEED:
                    pass  # Landing with thrust
                else:
                    # Landed
                    self.flying = False
                    self.velocity = 0
            elif self.velocity > 0:
                self.flying = False
                self.velocity = 0
            else:
                # Moving up but not flying
                if self.velocity > TAKEOFF_SPEED:
                    self.flying = True
        else:
            if not self.flying and self.velocity > TAKEOFF_SPEED:
                self.flying = True
    
    def get_status(self):
        status = "GROUND"
        if self.crashed:
            status = "CRASHED"
        elif self.flying:
            if self.velocity > 0:
                status = "ASCENDING"
            else:
                status = "DESCENDING"
        return status

def draw_screen(rocket):
    # Clear screen
    os.system('cls' if os.name == 'nt' else 'clear')
    
    h = 20  # display height
    w = 60  # display width
    
    # Calculate display position
    alt = rocket.altitude
    if alt > 100:
        alt = 100
    pos = int(alt / 100 * (h - 3))
    
    # Build display
    lines = []
    lines.append("=" * w)
    lines.append(f"ROCKET SIMULATOR (dt={DT}s)")
    lines.append("=" * w)
    lines.append(f"Controls: E=engine ON/OFF | W/S=throttle | Q=quit")
    lines.append("-" * w)
    
    # Draw rocket
    for y in range(h - 1, -1, -1):
        line = ""
        if y == h - 1:
            line = " " * 15 + "    FIRE!    " if rocket.engine_on and rocket.throttle > 0 else " " * 25
        elif y == h - 2:
            line = " " * 14 + "   /| |\\   " if rocket.engine_on and rocket.throttle > 0 else " " * 17 + "/|"
        elif y == h - 3:
            line = " " * 14 + "  /==|==\\  "
        elif y == h - 4:
            line = " " * 15 + "  /__|__\\  "
        elif y == pos:
            line = " " * 15 + "   [===]   "
        elif y == pos + 1:
            line = " " * 15 + "   |___|   "
        else:
            line = " " * 25
        
        if y == h // 2:
            line += f" ALT: {rocket.altitude:6.1f}m"
        elif y == h // 2 + 1:
            line += f" VEL: {rocket.velocity:+7.2f} m/s"
        elif y == h // 2 + 2:
            status = rocket.get_status()
            line += f" STATE: {status:12s}"
        elif y == h // 2 + 3:
            line += f" THROTTLE: {rocket.throttle*100:5.1f}%"
        
        lines.append(line)
    
    # Ground
    lines.append("-" * w)
    ground_info = f"GRAVITY: {G} m/s² | ENGINE: {ENGINE_THRUST:.1f} m/s² (3G) | TAKEOFF: >{TAKEOFF_SPEED} m/s | CRASH: <{-CRASH_SPEED} m/s"
    lines.append(ground_info)
    
    print("\n".join(lines))

def get_input():
    if os.name == 'nt':
        import msvcrt
        if msvcrt.kbhit():
            key = msvcrt.getch().decode('utf-8').lower()
            return key
        return None
    else:
        import termios
        import tty
        import select
        
        old_settings = termios.tcgetattr(sys.stdin)
        try:
            tty.setcbreak(sys.stdin.fileno())
            i, o, e = select.select([sys.stdin], [], [], 0.001)
            if i:
                key = sys.stdin.read(1).lower()
                return key
        finally:
            termios.tcsetattr(sys.stdin, termios.TCSADRAIN, old_settings)
        return None

def main():
    rocket = Rocket()
    
    print("ROCKET SIMULATOR")
    print("Press any key to start...")
    input()
    
    running = True
    while running:
        key = get_input()
        
        if key == 'q':
            running = False
        elif key == 'e':
            rocket.engine_on = not rocket.engine_on
            if rocket.engine_on:
                rocket.throttle = 1.0
            else:
                rocket.throttle = 0.0
        elif key == 'w':
            rocket.throttle = min(1.0, rocket.throttle + 0.1)
            rocket.engine_on = True
        elif key == 's':
            rocket.throttle = max(0.0, rocket.throttle - 0.1)
            if rocket.throttle == 0:
                rocket.engine_on = False
        
        rocket.update(DT)
        draw_screen(rocket)
        
        if rocket.crashed:
            print("\n*** CRASHED! ***")
            print("Press R to restart or Q to quit")
            while True:
                key = get_input()
                if key == 'r':
                    rocket = Rocket()
                    break
                elif key == 'q':
                    running = False
                    break
                time.sleep(0.01)
    
    print("\nGoodbye!")

if __name__ == "__main__":
    main()
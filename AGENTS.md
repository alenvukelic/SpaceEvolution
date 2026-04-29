# Agents.md  
Extended specification document for the OpenAI agent ecosystem powering the 2D Godot-based spaceflight game with modular rocketry, realistic physics, advanced control/telemetry systems, and full in‑flight simulation.

---

# 1. Project Overview
This project defines a scalable 2D spaceflight simulation game built in **Godot Engine**, featuring:
- Modular spacecraft construction  
- Realistic 2D physics (gravity, aerodynamics, thermal simulation)  
- Orbital mechanics  
- Two primary camera modes (spacecraft view + trajectory/orbital view)  
- Advanced control system (throttle, rotation, RCS, engine toggling)  
- Telemetry dashboard  
- Time‑warp simulation  
- Future expansion into missions, space stations, lunar bases, and alien defense  

**Release 1 focuses exclusively on core systems and builder functionality.**  
**Release 2 introduces missions and progression.**

---

# 2. Release Structure

## Release 1 — Core Systems Only (No Missions)
The goal of Release 1 is to establish the foundation of the entire game.

### 2.1 Camera & View Modes
- **Spacecraft View**  
  Close-up view for fine maneuvers, docking, landing, staging.

- **Trajectory / Orbital View**  
  Large-scale orbital map showing:  
  - current orbit  
  - predicted trajectory  
  - apoapsis/periapsis  
  - encounters  
  - interplanetary transfer paths  

### 2.2 Zoom System
- Free zoom using mouse wheel, and hold click to move
- TAB key switches between major modes  
- Player can zoom anywhere (e.g., zoom into Mars while approaching from Earth)

---

# 3. Spacecraft Builder (Release 1 Core Feature)

The builder must allow players to assemble spacecraft from modular components, similar to Spaceflight Simulator (https://teamcuriosity.com/sfs1/)

## 3.1 Supported Module Types
- **Fuel Tanks**  
- **Rocket Engines** (atmospheric, vacuum, boosters, high-efficiency)  
- **Couplers / Decouplers** (stage separators, radial decouplers)  
- **Nose Cones**  
- **Fairings / Capsule Protection** (deployable in space)  
- **Landing Legs**  
- **Heat Shields**  
- **Solar Panels** (retractable or fixed)  
- **Structural Elements** (beams, trusses, adapters, large-frame construction)  
- **RCS Thrusters**  
- **Command Modules / Capsules**  
- **Docking Ports**

## 3.2 Builder Requirements
- Drag-and-drop assembly  
- Snap points for correct alignment  
- Automatic detection of valid/invalid connections  
- Real-time mass, TWR, delta-v calculation  
- Stage editor  
- Visual indicators for engine state and structural integrity
- Calculation of thrust‑to‑mass ratio (TMR), For a successful liftoff from Earth greater than 1.2, ensuring that total engine thrust exceeds gravitational force with enough margin for atmospheric drag and ascent stability

## 3.3 Functional Integration
The builder must produce a **fully functional spacecraft**:
- Engines respond to throttle  
- RCS responds to control inputs  
- Stages activate in correct order  
- Solar panels generate power  
- Heat shields protect during reentry  
- Fairings deploy  
- Docking ports allow future docking mechanics  

---

# 4. Control System (Release 1)

## 4.1 Primary Controls
- **Arrow Up / Down** → Increase / decrease throttle  
- **Arrow Left / Right** → Rotate spacecraft (engine gimbal torque)  
- **Spacebar** → Toggle all enabled engines ON/OFF  

## 4.2 Engine Management
- Each engine can be clicked to toggle enable/disable  
- States:  
  - **Green** = enabled  
  - **Red** = disabled  
  - **Gray** = damaged  

## 4.3 RCS System
- **CTRL** toggles RCS  
- Provides rotation + translation  
- Effectiveness depends on thruster count, power, and spacecraft mass  

---

# 5. Telemetry & Dashboard (Release 1)

## 5.1 Navigation & Guidance
- Inertial acceleration (3-axis)  
- Angular velocity (pitch/roll/yaw)  
- Velocity & position  
- Real-time trajectory prediction  

## 5.2 Vehicle Performance & Health
- Altitude  
- Attitude  
- Atmospheric density  
- External pressure & temperature  

## 5.3 Propulsion Data
- Engine thrust output  
- Fuel quantity  
- Fuel pressure  
- Engine health  

---

# 6. In‑Flight Simulation (Release 1)

## 6.1 Time‑Warp System
The simulation supports time acceleration:
- **1×, 2×, 4×, 8×, 16×**

Time‑warp affects:
- orbital motion  
- gravity  
- aerodynamics  
- thermal simulation  
- fuel consumption  
- RCS usage  

Physics must remain stable at all warp levels.

---

## 6.2 Gravity Simulation
- Each celestial body defines gravitational strength  
- Gravity decreases with altitude  
- Orbital mechanics use simplified patched conics  

---

## 6.3 Aerodynamics Simulation
- Drag force depends on:  
  - atmospheric density  
  - velocity  
  - cross-sectional area  
  - orientation  
- Fairings reduce drag  
- Nose cones reduce drag  
- Structural parts increase drag  

---

## 6.4 Thermal Simulation

### Heat Sources
- Atmospheric reentry  
- High-speed flight in dense atmosphere  
- Engine exhaust proximity  
- Solar radiation (future update)

### Temperature States
- **Green** → Safe  
- **Yellow** → Warning (approaching structural limits)  
- **Red** → Damage imminent  

### Heat Shield Behavior
Heat shields glow red during reentry but allow extremely high temperatures.

### Temperature Limits
- **With heat shield:**  
  - withstand **3,000°F (1,650°C)** up to **7,000°F (3,870°C)**  
  - suitable for plasma reentry conditions  

- **Without heat shield:**  
  - aluminum structures fail at **~175°C (347°F)**  
  - rapid structural damage occurs  

### Damage System
- Components accumulate heat  
- If temperature exceeds limit → component becomes **gray (damaged)**  
- Damaged components:  
  - engines stop working  
  - RCS thrusters fail  
  - structural parts weaken  
  - fairings may fail to deploy  

---

# 7. Release 2 — Mission System (Planned)

### Mission 1 — Earth Orbit Crew Delivery  
### Mission 2 — Reusable Return Rocket Development  
### Mission 3 — Lunar Mission (Artemis-style)  
### Mission 4 — Orbital Space Station Construction  
### Mission 5 — Lunar Base & Orbital Dock  

---

# 8. AI Agent Roles

## Mission Planner Agent (Release 2)
Generates mission parameters.

## Design Assistant Agent (Release 1 & 2)
Suggests spacecraft configurations.

## Simulation Runner Agent (Release 1 & 2)
Runs automated test flights.

## Economy Balancer Agent (Release 2)
Adjusts part costs and mission rewards.

---

# 9. Data Structures

## Part Definition
```json
{
  "id": "heat_shield_medium",
  "mass": 1.2,
  "max_temp": 3800,
  "drag_modifier": 0.9
}
```

## Save Data
```json
{
  "funds": 0,
  "unlocked_parts": ["tank_small", "engine_basic"],
  "completed_missions": [],
  "station_modules": []
}
```

---

# 10. Summary
Release 1 now includes:
- full control system  
- builder  
- physics  
- aerodynamics  
- gravity  
- thermal simulation  
- time‑warp  
- camera/orbital view  

Release 2 introduces missions and progression.


def get_pilot_guidance(state: dict) -> str:
    """
    ORBIT-FOCUSED GUIDANCE WITH TRAJECTORY PREDICTION
    0° = up, 90° = east (prograde)
    """

    alt = state.get('height', 0)
    vy = state.get('vy', 0)
    vx = state.get('vx', 0)
    apo = state.get('apoapsis', None)
    prev_apo = state.get('prev_apo', apo)
    prev_vy = state.get('prev_vy', vy)
    orbit_state = state.get('orbit_state', 'ascending')
    throttle = state.get('throttle', 0)
    heading = state.get('heading', 0)
    dt = state.get('dt', 0.1)

    # Derivatives (trend detection)
    dVy = (vy - prev_vy) / dt
    dApo = (apo - prev_apo) / dt if apo is not None else 0

    # Time to apoapsis (rough)
    if vy > 0:
        tta = (apo - alt) / vy if apo is not None else 999
    else:
        tta = 0

    # ---------------------------------------------------------
    # SAFETY
    # ---------------------------------------------------------
    if vy < -200:
        return "WARNING: Losing altitude! Pitch to 0° and throttle up — hold until climb resumes."

    # ---------------------------------------------------------
    # ASCENT → ORBIT INSERTION
    # ---------------------------------------------------------
    if orbit_state == 'ascending':

        # 0–5 km: vertical climb
        if alt < 5000:
            return "Maintain 0° vertical ascent. Hold until 5 km. Next: gravity turn."

        # 5–10 km: start gravity turn
        if 5000 <= alt < 10000:
            return "Begin gravity turn: pitch to 10–20°. Hold 10 s. Next: aim for 30° at 10 km."

        # 10–25 km: build tilt to 45°
        if 10000 <= alt < 25000:
            return "Pitch toward 30–45°. Hold 10–15 s. Next: transition to 60° above 25 km."

        # 25–50 km: transition to near-horizontal
        if 25000 <= alt < 50000:
            return "Pitch toward 60–75°. Hold 15 s. Next: prograde alignment above 50 km."

        # 50–80 km: prograde alignment
        if 50000 <= alt < 80000:
            return "Pitch to 85–90°. Hold 20 s. Next: build horizontal speed."

        # >80 km: orbital insertion
        if alt >= 80000:

            # If vertical speed is dropping too fast
            if dVy < -20:
                return "Vertical speed decreasing — pitch up 5° for 5 s. Next: stabilize at 90°."

            # If apogee is rising too fast (wasting delta-v)
            if dApo > 200:
                return "Apogee rising too fast — pitch down 5° for 5 s. Next: hold 90°."

            # If apogee is falling (danger!)
            if dApo < -50:
                return "Apogee dropping — pitch up 5° immediately. Hold 5 s."

            # If close to apoapsis
            if tta < 30:
                return "Approaching apoapsis — prepare circularization burn in <30 s."

            # If horizontal speed too low
            if vx < 5000:
                return "Hold 90° prograde. Build horizontal speed to >5000 m/s."

            return "Hold 90° prograde. Next: circularization burn at apoapsis."

    # ---------------------------------------------------------
    # ORBIT ACHIEVED
    # ---------------------------------------------------------
    if orbit_state == 'orbit':
        if throttle > 10:
            return "Cut engine — stable orbit achieved. Hold 90°."
        return "Stable orbit. Hold prograde."

    return "Monitor ascent profile."

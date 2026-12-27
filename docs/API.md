# Controller reference

[Back to the training range](../README.md) · [Motor](../addons/hanami_movement/motor.gd) · [Steering core](../addons/hanami_movement/strafe.gd)

Create one `Motor.new()` per pawn. The motor stores only simulation state. It does not query the keyboard, mouse or scene tree during velocity integration.

## CharacterBody3D

`step(body, dt, move, yaw, low, jump, sprint = false, tap_packet = 0)`

| Argument | Meaning |
| --- | --- |
| body | CharacterBody3D using world +Y up. The host supplies the collision shape and sets floor snap and slope settings. |
| dt | Positive physics delta in seconds. Call the motor once per physics tick. |
| move | Vector2 in local space. Forward is (0, −1), right is (1, 0). The motor limits the vector to unit length. |
| yaw | Heading in radians around world +Y. Zero faces world −Z. |
| low, jump, sprint | Held states. Pass the full jump state each tick so rising edges and auto-hop work. |
| tap_packet | Optional integer for transmitting a sampled direction press. Leave at zero for local input. |

## Custom collision loop

For a controller that already calls `move_and_slide()`, use this sequence in its physics callback.

```gdscript
var on_floor_before := is_on_floor()
velocity = motor.integrate(delta, velocity, on_floor_before, move, yaw, low, jump)
var falling := velocity.y < 0.0
move_and_slide()
var landed := falling and not on_floor_before and is_on_floor()
motor.resolve_contacts(landed, is_on_wall(), velocity)
```

Pass the resolved velocity after collision. A wall contact cancels the chain even on a landing tick. On teleport or respawn call `motor.reset()` and assign a new body velocity. Settings are preserved. Retrieve `motor.flow` again after reset because the old state object is replaced.

## Tuning

Public fields belong to each motor. Distances are in Godot units, treated as metres by the example.

| Field | Default | Meaning |
| --- | ---: | --- |
| run_speed | 4.85 | Ground movement target in m/s |
| sprint_speed | 7.55 | Sprint target while moving forward |
| acceleration | 32.0 | Ground acceleration in m/s² |
| air_acceleration | 9.0 | Regular jump acceleration in m/s² |
| gravity | 16.8 | Downward acceleration in m/s² |
| jump_speed | 5.57 | Regular jump vertical speed in m/s |
| coyote_time | 0.125 | Seconds after leaving a ledge when jump is accepted |
| auto_hop | true | Repeat low hops while holding crouch, direction and jump |

The steering core defines shared constants in `strafe.gd`. Low hops launch at **9.6 m/s** or higher with **2.85 m/s** vertical speed. A qualifying turn adds **1.65 m/s** on the next linked landing. A fresh, timed jump adds **1.15 m/s**. Rewards are applied once per landing and low-hop launch speed is capped at **16.8 m/s**. Simply steering in the air preserves horizontal speed.

| Window | Seconds | Purpose |
| --- | ---: | --- |
| BUFFER | 0.18 | Queue a jump shortly before landing |
| LINK | 0.18 | Keep carried speed after touchdown |
| AIR | 0.52 | Accept a new air redirect |
| Reverse arc | 0.083 | Smooth rapid opposite taps |
| Wall lockout | 0.14 | Prevent immediate re-entry after hitting a wall |

## Telemetry and input sampling

Read `motor.flow.hops`, `low`, `ts_count`, `rs_count`, `lurch_count`, `timed_count` and `launch_speed` after the step. `banner` describes the most recent air redirect while `banner_time > 0`. See [the HUD](../demo/telemetry.gd) for an example.

Local sampling detects direction changes from the movement vector. To preserve a press shorter than one tick, pass `(serial << 15) | (direction << 12)` using a positive serial and direction 1 forward, 2 left, 3 back or 4 right. Hold the same packet until a new tap. Consecutive duplicate serials are ignored. The caller must discard stale or out-of-order samples before integration. This helper does not implement transport or authority checks.

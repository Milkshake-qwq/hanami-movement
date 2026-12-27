# Hanami Movement

**A momentum controller for Godot 4.5.1.** Chain low hops, redirect in mid-air and carry speed around tight corners. The controller fits in two GDScript files. A six-gate time trial demonstrates the inputs and shows live movement telemetry.

[Install](#install) · [Controls](#training-range) · [API and tuning](docs/API.md) · [中文说明](docs/zh-CN.md) · [Hanami Duel](https://github.com/Milkshake-qwq/hanami-duel) · [MIT](LICENSE)

![A low hop approaching the first mint gate. The HUD shows speed, elapsed time and strafe counts.](docs/range.png)

## Training range

Open `project.godot` in the standard Godot 4.5.1 editor and press **F5**. Clear the gates in order. The timer starts on movement and stops at gate six. Press **R** to restart. **Esc** releases the mouse and a click recaptures it.

| Move | How to try it |
| --- | --- |
| Run and slide | Use WASD and mouse. Hold Shift to sprint forward and press Ctrl once moving. |
| Low hop | Hold a direction, Ctrl and Space. Release and re-press jump just before landing for a timing bonus. |
| Tap strafe (TS) | Keep W held in the air and turn the camera sharply. Your horizontal speed follows the new heading. |
| Lurch | Tap a new direction while airborne to change heading immediately. |
| Reverse strafe (RS) | Tap A then D or D then A in quick succession. The turn follows a short arc without turning the camera. |

## Install

Copy [addons/hanami_movement](addons/hanami_movement) into your Godot project. No editor plugin, autoload, native extension or external asset is needed. Attach this example to a **CharacterBody3D** with a collision shape. Define the six input actions used below in Project Settings → Input Map. Body yaw should follow your look controls.

```gdscript
extends CharacterBody3D

const Motor = preload("res://addons/hanami_movement/motor.gd")
var motor := Motor.new()

func _physics_process(delta: float) -> void:
    var move := Input.get_vector("left", "right", "forward", "back")
    motor.step(self, delta, move, global_rotation.y,
        Input.is_action_pressed("crouch"), Input.is_action_pressed("jump"))
```

`step()` updates velocity and calls `move_and_slide()` once. If your project owns collision resolution, use [the split API](docs/API.md#custom-collision-loop). Each pawn needs its own motor. The demo handles input, camera height, timing and drawing separately.

## Tests

From the repository root with Godot on PATH, run the following commands. The suite exits with a nonzero status on failure.

```sh
godot --headless --import
godot --headless --fixed-fps 60 --script tests/run.gd
```

The suite exercises the velocity integrator at 30, 60 and 120 Hz, tap sequence handling, then a real CharacterBody3D landing and wall collision at the project's physics rate. To regenerate the preview, run this command with a graphical display.

```sh
godot --fixed-fps 60 -- preview
```

The image is saved to `user://range.png`. The demo uses the compatibility renderer and contains only procedural geometry.

## Scope

Extracted from [Hanami Duel](https://github.com/Milkshake-qwq/hanami-duel). The two projects share the hop and steering logic. This adapter leaves collision resizing, animations, equipment, input replication and reconciliation to the host. The game uses its own character integration for combat and networking.

Contributions are welcome. For a movement change, include an input sequence, physics rate, expected speed and a regression test in [tests/run.gd](tests/run.gd). See [LICENSE](LICENSE) for MIT terms.

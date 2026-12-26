# Camera System Design — BottleFlip3D

## Overview

A reusable, level-design-driven camera system for traversal platforming. The camera is driven by **CameraZone** volumes in the level. The bottle reports desired intent (aim drag, thrust direction, velocity) and the active zone decides how to frame it. Boundaries clamp per-zone; crossing zone borders smoothly retunes framing. Look-ahead is one parameter of many, not the whole system.

---

## Core Components

| Component | Responsibility | Reusable? |
|---|---|---|
| `CameraRig` | Single Camera3D + interpolation state. Owned by LevelManager. | Yes |
| `CameraZone` (Area3D) | Defines a framing volume: dead zone, look-ahead amount, camera offset, bounds clamp, transition tween | Yes — place per room/section |
| `CameraBounds` | Rectangular clamp volume reused by zones (optional static bounds outside zones) | Yes |
| `CameraIntent` (on Bottle) | Exposes aim direction, thrust vector, speed, grounded state | Yes — bottle script extension |
| `CameraManager` | Crosses zones, picks active zone, blends tween settings | Yes |

---

## How Framing Works Per Room

Each `CameraZone` exposes exports the level designer sets in-editor:

```
dead_zone        : Rect2  (screen-space; camera only moves when bottle exits)
look_ahead       : float  (meters ahead of velocity/aim direction)
offset           : Vector3 (base camera offset from bottle)
lerp_speed       : float  (follow snappiness)
min_dist / max_dist
bounds_clamp     : Rect2 or Box (world-space clamp for this zone)
tween_on_enter   : float  (seconds to retune when entering zone)
```

### Framing per phase

- **Slingshot aim:** look-ahead follows the **aim drag direction** (screen → world XZ).
- **Flight / thrust:** look-ahead follows **velocity direction**.
- **Idle / grounded:** look-ahead decays to zero.

Dead zone means the camera only moves when the bottle exits the rect; while inside, framing stays put. This prevents jitter when the bottle wiggles in-place.

---

## Zone Transitions

When bottle enters a new `CameraZone`:

1. New zone becomes active (highest priority / nearest).
2. Camera settings (offset, look-ahead, lerp speed, bounds) tween over `tween_on_enter` seconds.
3. Camera doesn't snap — settings interpolate.
4. If zones overlap, blend weights by distance to zone center.

---

## Camera Bounds

Static world-space `CameraBounds` volumes clamp the final camera position regardless of zone. Use for:

- Keeping camera inside level geometry
- Preventing camera from seeing into unfinished areas
- Hard walls during scripted moments

Zones can override bounds locally; global bounds apply last.

---

## Implementation Plan (5 Steps)

### Step 1 — Bottle intent script

Add to `BottleController`: expose `aim_direction`, `thrust_direction`, `velocity`, `is_aiming`, `is_grounded`. Pure data — no behavior change.

### Step 2 — CameraRig

Replace `CameraController` logic on `Camera3D` with a `CameraRig` node (Node3D parent + Camera3D child). Handles:

- Smooth lerp to target position
- Look-ahead offset application
- Bounds clamping
- Zone setting interpolation (offset, speed, etc.)

### Step 3 — CameraZone resource + node

`CameraZone.gd` (Area3D) with exports listed above. `get_framing_settings()` returns a `CameraSettings` resource. Designer places one per room/area.

### Step 4 — CameraManager

Autoload or LevelManager-owned. Tracks which zone bottle is in, handles enter/exit, blends settings, drives `CameraRig._physics_process`.

### Step 5 — Level wiring

- Replace existing `Camera3D` script setup with CameraRig + CameraManager
- Place CameraZones around existing platforms (Attic start, roof, graveyard, garden, street sections)
- Add CameraBounds where level edges need clamping
- Tune per-zone exports in-editor (no code changes per room)

---

## What changes vs. current

- **Before:** `CameraController` hardcodes follow_offset + aim lookahead directly on Camera3D, snappy, no zones, no bounds.
- **After:** `CameraRig` follows bottle but framing parameters come from the active `CameraZone`. Look-ahead is smooth (damped), aim-based during drag, velocity-based during flight. Crossing rooms retunes camera smoothly.

---

## Next Steps

Review this design. If it matches what you want, I'll implement Steps 1–5 in order. Any section to adjust (e.g., dead zones, transition style, orthographic size tweening per zone)? Once approved, I'll start with Step 1: the Bottle intent script.

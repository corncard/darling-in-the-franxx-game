# AGENTS.md — Plantation 13 (Godot 4.8 2D)

## Project Snapshot
- **Engine:** Godot 4.8 (2D, GL Compatibility, `640x360` Nearest-filtered viewport).
- **Environment:** No `godot` CLI binary is available for headless testing; rely on careful static inspection and cross-file audits.
- **Aesthetic:** Crisp integer-snapped procedural pixel geometry (`_draw()`) and lightweight sprites. No unrequested menus, audio, HP bars, combo trees, or autoloads.

## Scene Architecture & Boundaries
- **`scenes/mistilteinn.tscn` + `scripts/mistilteinn.gd`** — Warm, single-screen slice-of-life courtyard (Boarding House, pond/fishing, Squad 13 NPCs, flowing day cycle). Uses its own lightweight `PilotPlayer`; **never** instance combat `player.tscn` here.
- **`scenes/training_camp.tscn` + `scripts/training_camp.gd`** — Dark industrial Hangar Bay 13 (`#1E242D`, `#2A3441`, `#12161C`) housing `player.tscn` (Strelizia), `training_dummy.tscn`, and the North Sortie Gate.
- **`project.godot`** — Do not modify unless the prompt explicitly asks to change InputMap, autoloads, or project settings.

## Mandatory Workflow
1. **Read First:** Open and read the full contents of every target `.gd` and `.tscn` file before planning or editing. Never guess node paths, line numbers, or signals from memory.
2. **Minimal Diffs Only:** Touch only the files required by the current vertical slice. Do not refactor or alter unrelated working mechanics (`y_sort_enabled`, hitstop, `SlamZone`, `T` toggle, `DODGE`, elevator transitions).
3. **Cross-File Audit Before Finishing:**
   - Verify every `$NodePath` / `%Node` exists in its `.tscn`.
   - Verify every `ext_resource` / `sub_resource` ID and `parent="..."` path is valid.
   - Verify every emitted `signal` matches its connected callback's exact parameter count and types.
   - Verify all variable, method, and InputMap action names match across files.

## Godot 4.8 & GDScript Guardrails
- **Godot 4 syntax only:** Never use Godot 3 syntax (`yield`, `instance()`, `export var`, `connect("sig", self, "fn")`, `move_and_slide(vel)`).
- **Static typing:** Use explicit types everywhere. Avoid unsafe `:=` inference on `Variant` values (dictionary lookups, `get_overlapping_areas()`, dynamic expressions).
- **Typed array constants:** Never declare typed arrays (`Array[String]`, `PackedStringArray`) as `const` — always use `var` to avoid `isn't a constant expression` parser errors.
- **No integer-division warnings:** Use float division (`/ 2.0`) or `floori(...)` instead of raw `int / int`.
- **Scene transitions:** Always reset `Engine.time_scale = 1.0` before calling `change_scene_to_file()` (combat uses hitstop).
- **`.tscn` hygiene:** Omit hand-written `uid=` attributes in `.tscn` files (Godot generates them on save).

## Visual & Layout Conventions
- Snap procedural `_draw()` coordinates to whole integer pixels (`floor`/`round`).
- Draw static floors and walls once; put animated details (ripples, pulsing LEDs, fireflies, reflections) in dedicated low-rate child nodes (`FloorFX`, `WaterFX`, `AtmosphereFX`).
- Place standing characters and props under `Entities` (`y_sort_enabled = true`) with origin at their feet `(0, 0)` and feet-aligned `StaticBody2D` colliders.
- Keep title overlays, fade rects, and speech bubbles inside a `CanvasLayer` so `CanvasModulate` does not dim or tint UI text.

## Response Format
After each task, report concisely:
1. Exact files created/modified and key changes.
2. Confirmation that out-of-scope files were untouched.
3. A short `F5` / `F6` manual test checklist and any known risks.

## Additional Godot 4.8 Guardrails
- **GDScript formatting:** Use tabs for indentation; do not use spaces for indentation.
- **Scene integrity:** Do not introduce corrupted `uid=` or `load_steps=` metadata in `.tscn` files. Preserve valid Godot-generated metadata, and never invent `.tscn` nodes or node paths.
- **Dynamic property checks:** Never wrap `obj.get(...)` in `bool(...)`. Guard object validity and compare the expected value explicitly, for example: `is_instance_valid(obj) and obj.get("prop") == true`.
- **Tween sequencing:** Pair Tween `.set_parallel(true)` with `.chain().set_parallel(false)` before adding sequential steps.
- **Protected gameplay files and save schema:** Do not modify `project.godot`, `scenes/player.tscn`, `scripts/player.gd`, or the `user://save_data.cfg` save/load schema and keys unless the task explicitly requires those changes and the user asks for those exact changes.

## Commit Trailer Policy
Every commit must include these exact co-author trailers:

```text
Co-authored-by: Copilot <198982749+Copilot@users.noreply.github.com>
Co-authored-by: Gemini <200291788+gemini-code-assist@users.noreply.github.com>
Co-authored-by: Google AI <176961590+gemini-code-assist[bot]@users.noreply.github.com>
```

Use only verified GitHub noreply identities; never guess `@google.com` addresses. Gemini and Google Antigravity use the supplied `gemini-code-assist` identity; do not invent a separate Antigravity bot email.

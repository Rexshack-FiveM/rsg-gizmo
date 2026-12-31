# rsg-gizmo
The object gizmo of the RSG FiveM framework (GTA V Enhanced), made after rsg-gizmo for RedM. Another resource asks for a place, the player puts the prop there, and the resource gets the position and rotation back. rsg-gizmo saves nothing itself.

## What it does
- **Free mode:** the prop follows the middle of the screen and sits on whatever you look at.
- **Fine mode:** move it with the arrow keys and the wheel, with the X, Y and Z axes drawn.
- Turning only, or tilting and rolling as well. Put on the ground, small steps, grid and angle snapping, undo and redo.
- Places a new prop (`Place`), a whole group (`PlaceMany`), or moves something that is already there (`Edit`; cancel puts it back).
- Refuses places that are too far away, in water, indoors or too steep, and asks your own `validate` function.
- Remembers the last turn, mode and snapping for each model.
- Server exports that check a place before you save it.

## Install
1. Put `rsg-gizmo` in `resources` and add `ensure rsg-gizmo` after `rsg-core` and before the resources that use it. It has no tables and no items.
2. Add `'rsg-gizmo'` to the `dependencies` of a resource that calls it.
3. Use rsg-inventory 2.26.1 or newer. With an older one X also raises your hands, Z also shows the hotbar and R also reloads while you place.

Settings: `shared/config.lua`. All exports: [DOCS.md](DOCS.md).

## Keys
| Key | Free | Fine |
|---|---|---|
| Left click or Enter | place | place |
| Right click or Backspace | cancel | cancel |
| R | to fine mode | to free mode |
| Wheel | turn | height |
| Arrow keys | left and right turn | move, seen from the camera |
| Shift (hold) | arrows and wheel turn, up and down tilt* | the same |
| C (hold) | arrows and wheel roll* | the same |
| Ctrl (hold) | small steps | small steps |
| G | tilt to the ground* | put on the ground, and tilt to it* |
| Q | undo tilting* | the same |
| X | snapping on or off | the same |
| Z / V | undo / redo | the same |

\* only when the call allows tilting (`rotation = 'all'`).

## Example
```lua
-- client
CreateThread(function()
    local res = exports['rsg-gizmo']:Place('prop_chair_01a', { maxDistance = 5.0 })
    if not res then return end -- cancelled
    TriggerServerEvent('my-script:server:place', res.coords, res.heading)
end)

-- server
RegisterNetEvent('my-script:server:place', function(coords, heading)
    local src = source
    if not exports['rsg-gizmo']:IsPlacementValid(src, coords, 5.0) then return end
    heading = exports['rsg-gizmo']:SanitiseRotation({ z = heading }).z
    -- check and take the item, save it, create the prop
end)
```

## Commands (staff, `rsg.admin`)
- `/gizmotest [model]`: place a test prop. The position is printed to F8, handy for config files.
- `/gizmotestgroup`: the same with a group of three chairs.

## Discord log
Nothing is logged: rsg-gizmo changes nothing on the server. Log the placement in the resource that saves it.

Not tested in game yet; see "To check in game" in DOCS.md.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).

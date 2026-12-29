# rsg-gizmo documentation

> **For FiveM for GTA V Enhanced only.** Nothing here has been tested in game.

## Overview
A call loads the model, creates a see-through copy that only this player sees, and lets the player move it. The call waits until the player confirms or cancels. Then the copy is deleted and the caller gets the result. One session at a time for each player.

| File | What it does |
|---|---|
| `shared/config.lua` | settings, keys, colours |
| `shared/maths.lua` | group places, tilting to a surface, lifting onto it |
| `client/draw.lua` | box, axes, range ring |
| `client/main.lua` | the session and the client exports |
| `server/main.lua` | the server checks and the test commands |

Needs rsg-core. rsg-target is switched off during a session when it is running.

## Result
```lua
{
    coords   = vector3,
    rotation = vector3(pitch, roll, yaw),
    heading  = number,
    items    = { { model, coords, heading }, ... }, -- only PlaceMany with two or more items
}
```
`nil` means: cancelled, unknown model, the player died or got into a vehicle, another session is running, `Cancel()` was called, or your resource stopped.

To create the prop at a result:
```lua
SetEntityCoordsNoOffset(obj, res.coords.x, res.coords.y, res.coords.z, false, false, false)
SetEntityRotation(obj, res.rotation.x, res.rotation.y, res.rotation.z, 2, true)
```

## Client exports
| Export | |
|---|---|
| `Place(model, options)` | a new prop; `model` is a name or hash. Vehicles and peds are refused |
| `PlaceMany(items, options)` | `items = { { model, offset = vector3, heading = number }, ... }`. Item 1 is the anchor, its own offset and heading do not count. A group only turns |
| `Edit(entity, options)` | moves something that exists, and starts in fine mode. Cancel puts it back. Transparency, collision and frozen state are restored either way. For a networked entity it asks for control for one second and returns `nil` without it. Saving the new place is up to you |
| `IsActive()` | is a session running? |
| `Cancel()` | ends it |
| `GroupTransform(items, coords, heading)` | the places of a group, also on the server |

`Place`, `PlaceMany` and `Edit` wait for the player: call them inside a thread. Without waiting:
```lua
TriggerEvent('rsg-gizmo:client:place', 'prop_chair_01a', { maxDistance = 5.0 }, function(res) end)
TriggerEvent('rsg-gizmo:client:placeMany', items, options, function(res) end)
```

## Options
All are optional; the defaults are in `Config.Defaults`.

| Option | Default | Meaning |
|---|---|---|
| `title` | "Place object" | title of the panel |
| `maxDistance` | 10.0 | metres from the player, capped by `Config.Limits.maxDistance` (30) |
| `rayDistance` | 12.0 | how far free mode reaches |
| `rotation` | `'z'` | `'z'` only turns, `'all'` also tilts and rolls |
| `snapToGround` | true | free mode: the bottom sits on the surface |
| `allowInterior`, `allowWater` | true, false | |
| `maxSlope` | nil | degrees; steeper surfaces are refused |
| `validate` | none | `function(coords, rotation) return ok, reason end`. Runs when the prop moved, or else four times a second. An error counts as no |
| `startMode` | `'free'` (`Edit`: `'fine'`) | |
| `startCoords`, `startRotation` | in front of the player (`Edit`: where it is) | vector3 |
| `snap`, `showRange`, `remember` | false, true, true | snapping, ring on the ground, start with the last turn, mode and snapping |
| `alpha` | 170 | how solid the prop looks |
| `moveSpeed`, `rotateSpeed` | 1.5, 90.0 | metres and degrees per second |
| `scrollHeight`, `scrollRotate` | 0.05, 7.5 | metres and degrees per wheel step |
| `precision` | 0.2 | speed while Ctrl is held |

## Server exports
| Export | |
|---|---|
| `IsPlacementValid(src, coords, maxDistance)` | returns `ok, reason`: `bad_coords`, `out_of_bounds`, `no_player`, `too_far`. Two metres extra are allowed |
| `IsGroupPlacementValid(src, items, coords, heading, maxDistance)` | returns `ok, reason, placed`, with every place worked out on the server. Also `bad_items` |
| `SanitiseRotation(rot)` | a vector3 with every number from 0 to 360 |

## Security
Everything that comes back from a client can be faked, and `validate` runs on the client. So on the server: always call one of the checks, take `items` of a group from your own config, and check the item, money, job, zone and number of props yourself. The server cannot see water, buildings or slopes.

## During a session
- `LocalPlayer.state.gizmoActive` is `true` (only on this client). A resource that uses X, Z, R, G, Q, C or V through a key mapping should do nothing then, because the game cannot block key mappings. rsg-inventory 2.26.1 does this.
- While the chat, the phone, another page or the pause menu is open, the prop stays where it is and the keys do nothing.
- Walking and push-to-talk keep working.

## Other settings
`Config.Snap`, `Config.Remember`, `Config.History`, `Config.HistoryDelay`, `Config.InputGrace`, `Config.Limits`, `Config.Colours`, `Config.Controls` (one control or a list), `Config.KeyLabels`, `Config.BlockControls`, `Config.TestCommand`, `Config.TestGroupCommand`, `Config.Ace`. Each is explained in the file.

## Different from the RedM version
- Same exports, events, options and keys. Options and results are compatible.
- Not from a vehicle (the RedM one works on a horse).
- G tilts the prop with its own calculation instead of a game function, so it also works on tables and other props.
- Undo and redo also remember the mode, `Edit` also restores collision that was off, and the session ends when the calling resource stops.

## Commands, database, Discord log
`/gizmotest [model]` and `/gizmotestgroup` for `rsg.admin`. No tables. Nothing is logged.

## Languages
de, el, en, es, fr, ja, nl, pl, pt-br, ro (`setr rsg_locale`).

## To check in game
- The dot in the middle of the screen is where the prop goes, in every camera distance and in first person.
- The wheel, and X, Z, V, C, Q and G, with a weapon in the hand.
- The see-through look of the prop and the lines of the box, axes and ring.
- Water: the sea, a pool and a pier.
- G with tilting on a slope: the prop leans with the ground, not against it.
- `Edit` on a networked prop.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

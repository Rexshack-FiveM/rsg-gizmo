-- Checks for places that a client sent, and the staff tests. A resource that saves a place must call one of the checks.
local function number(n) return type(n) == 'number' and n == n and n ~= math.huge and n ~= -math.huge end

local function readable(v)
    local kind = type(v)
    return kind == 'vector3' or kind == 'vector4' or kind == 'table'
end

local function inside(z) return not Config.Limits.enabled or (z >= Config.Limits.minZ and z <= Config.Limits.maxZ) end

---Is this place near the player and inside the world? Returns ok, reason.
---Items, money, permission and limits are up to the resource that calls it.
local function placementValid(src, coords, maxDistance)
    if not readable(coords) or not (number(coords.x) and number(coords.y) and number(coords.z)) then return false, 'bad_coords' end
    if not inside(coords.z) then return false, 'out_of_bounds' end
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false, 'no_player' end
    if not number(maxDistance) then maxDistance = Config.Defaults.maxDistance end
    if Config.Limits.enabled then maxDistance = math.min(maxDistance, Config.Limits.maxDistance) end
    -- Two metres extra: the player may have walked on since.
    if #(GetEntityCoords(ped) - vector3(coords.x, coords.y, coords.z)) > maxDistance + 2.0 then return false, 'too_far' end
    return true
end

---A rotation from a client as a vector3 with every number from 0 to 360.
local function sanitiseRotation(rot)
    if not readable(rot) then return vector3(0.0, 0.0, 0.0) end
    local function clean(n) return number(n) and n % 360.0 or 0.0 end
    return vector3(clean(rot.x), clean(rot.y), clean(rot.z))
end

---The same for a group. items must come from your own server config, never from the client.
---Returns ok, reason, and the places of all items worked out here: { { model, coords, heading }, ... }
local function groupPlacementValid(src, items, coords, heading, maxDistance)
    if type(items) ~= 'table' or #items == 0 then return false, 'bad_items' end
    local ok, reason = placementValid(src, coords, maxDistance)
    if not ok then return false, reason end
    -- The offset and heading of the anchor do not count, as on the client.
    local list = { { model = items[1].model } }
    for i = 2, #items do list[i] = items[i] end
    local placed = Gizmo.GroupTransform(list, coords, number(heading) and heading % 360.0 or 0.0)
    for _, it in ipairs(placed) do
        if not inside(it.coords.z) then return false, 'out_of_bounds' end
    end
    return true, nil, placed
end

exports('IsPlacementValid', placementValid)
exports('SanitiseRotation', sanitiseRotation)
exports('IsGroupPlacementValid', groupPlacementValid)

local function staff(name, event)
    if not name then return end
    RegisterCommand(name, function(src, args)
        if src == 0 then return end
        if not IsPlayerAceAllowed(src, Config.Ace) then return TriggerClientEvent('rsg-core:client:notify', src, L('err_access')) end
        TriggerClientEvent(event, src, args[1])
    end, false)
end
staff(Config.TestCommand, 'rsg-gizmo:client:test')
staff(Config.TestGroupCommand, 'rsg-gizmo:client:testGroup')

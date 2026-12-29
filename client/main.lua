-- Placing and moving props. Other resources call the exports at the end; each call waits until the player confirms or cancels.
local C = Config.Controls
local ZERO = vector3(0.0, 0.0, 0.0)
local HIT = 1 | 2 | 16           -- what the view and the ground search see: map, vehicles, objects
local busy, cancelled = false, false
local owner                      -- the resource that asked for the running session
local session                    -- { ghosts = { ... } } or { edit = entity, ... }: what has to be put back
local memory = {}                -- last placement for each resource and model

local function dbg(...) if Config.Debug then print('[rsg-gizmo]', ...) end end
local function notify(text) exports['rsg-core']:Notify({ title = L('title'), description = text, type = 'error', icon = 'info' }) end

---------------------------------------------------------------- controls
local blocked = {}
for _, c in pairs(C) do
    for _, id in ipairs(type(c) == 'table' and c or { c }) do blocked[#blocked + 1] = id end
end
for _, id in ipairs(Config.BlockControls) do blocked[#blocked + 1] = id end

local function any(test, control)
    if type(control) ~= 'table' then return test(0, control) end
    for _, id in ipairs(control) do if test(0, id) then return true end end
    return false
end
local function held(name) return any(IsDisabledControlPressed, C[name]) end
local function tapped(name) return any(IsDisabledControlJustPressed, C[name]) end
local function axis(test, plus, minus) return (test(plus) and 1 or 0) - (test(minus) and 1 or 0) end

---------------------------------------------------------------- looking around
local function probe(from, to, ignore)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, HIT, ignore, 4)
    local _, hit, at, normal, ent = GetShapeTestResult(ray)
    if hit == 1 or hit == true then return at, normal, ent end
end

-- What the middle of the screen points at. It looks through the player, also when the camera is behind them.
local function aim(dist, ped)
    local r = GetGameplayCamRot(2)
    local rx, rz = math.rad(r.x), math.rad(r.z)
    local dir = vector3(-math.sin(rz) * math.cos(rx), math.cos(rz) * math.cos(rx), math.sin(rx))
    local from = GetGameplayCamCoord()
    return probe(from, from + dir * dist, ped)
end

-- The surface below a place: its height and which way it faces.
local function ground(pos, ignore)
    local at, normal = probe(vector3(pos.x, pos.y, pos.z + 0.5), vector3(pos.x, pos.y, pos.z - 50.0), ignore)
    if at then return at.z, normal end
    for _, up in ipairs({ 0.5, 2.0, 5.0 }) do
        local found, z = GetGroundZFor_3dCoord(pos.x, pos.y, pos.z + up, false)
        if found then return z end
    end
end

-- The prop has no collision while it is moved, so the height of the water is checked as well.
local function wet(ent, low, outside)
    if IsEntityInWater(ent) then return true end
    if not outside then return false end
    local at = GetEntityCoords(ent)
    local found, height = GetWaterHeight(at.x, at.y, at.z + 1.0)
    return (found == true or found == 1) and at.z - low < height - 0.02
end

---------------------------------------------------------------- the session
local function r2(n) return math.floor(n * 100 + 0.5) / 100 end

local function moveAll(items, pos, pitch, roll, yaw)
    local places = #items > 1 and Gizmo.GroupTransform(items, pos, yaw)
    for i, it in ipairs(items) do
        local at = places and places[i].coords or pos
        SetEntityCoordsNoOffset(it.ent, at.x, at.y, at.z, false, false, false)
        SetEntityRotation(it.ent, pitch, roll, places and places[i].heading or yaw, 2, true)
    end
end

-- items: { { ent, offset, heading }, ... }, item 1 is the anchor. Returns the result (nil: cancelled), the mode and the snapping at the end.
local function run(items, o)
    local anchor = items[1].ent
    for _, it in ipairs(items) do it.mn, it.mx = GetModelDimensions(GetEntityModel(it.ent)) end
    local mn, mx = items[1].mn, items[1].mx
    local axisLen = math.max(0.5, math.max(mx.x - mn.x, mx.y - mn.y, mx.z - mn.z) * 0.75)
    local tilting = o.rotation == 'all'

    local pos = o.startCoords
    local pitch, roll, yaw = o.startRotation.x, o.startRotation.y, o.startRotation.z
    local mode = o.startMode == 'fine' and 'fine' or 'free'
    local snapOn = o.snap == true
    local inputFrom = GetGameTimer() + Config.InputGrace
    local normal                     -- of the surface under the prop
    local ringZ, ringAt = 0.0, 0
    local shown, hidden, lastDeny = nil, false, 0
    local checked = {}               -- the last answer of the validate function

    -- Undo and redo: a change becomes one step when the keys have been still for a moment.
    local undo, redo, activeUntil = {}, {}, 0
    local function now() return { pos = pos, pitch = pitch, roll = roll, yaw = yaw, mode = mode } end
    local kept = now()
    local function changed()
        return kept.pitch ~= pitch or kept.roll ~= roll or kept.yaw ~= yaw or (mode == 'fine' and #(kept.pos - pos) > 0.0001)
    end
    local function keep()
        if changed() then
            undo[#undo + 1] = kept
            if #undo > Config.History then table.remove(undo, 1) end
            redo = {}
        end
        kept = now()
    end
    local function step(from, to)
        keep()
        local s = table.remove(from == 'undo' and undo or redo)
        if not s then return end
        local other = to == 'undo' and undo or redo
        other[#other + 1] = now()
        pos, pitch, roll, yaw, mode = s.pos, s.pitch, s.roll, s.yaw, s.mode
        kept = now()
    end

    SendNUIMessage({ action = 'show', labels = LocaleTable(), title = o.title, keys = Config.KeyLabels, tilting = tilting })

    while not cancelled do
        Wait(0)
        local ped, time, dt = PlayerPedId(), GetGameTimer(), math.min(GetFrameTime(), 0.1)
        if IsEntityDead(ped) or IsPedInAnyVehicle(ped, true) or not DoesEntityExist(anchor) then break end
        for i = 1, #blocked do DisableControlAction(0, blocked[i], true) end

        local paused = IsPauseMenuActive()
        if paused ~= hidden then
            hidden = paused
            SendNUIMessage({ action = 'hidden', on = hidden })
        end
        -- Chat, the phone or another page is open: the prop stays where it is.
        local typing = paused or IsNuiFocused()
        if typing then inputFrom = time + Config.InputGrace end

        if not typing then
            local fast = held('precise') and o.precision or 1.0
            local rolling = tilting and held('roll')
            local turning = held('rotate')
            local wheel = axis(tapped, 'scrollUp', 'scrollDown')
            local ax, ay = axis(held, 'right', 'left'), axis(held, 'up', 'down')
            if ax ~= 0 or ay ~= 0 or wheel ~= 0 then activeUntil = time + Config.HistoryDelay end

            if tapped('mode') then
                keep()
                mode = mode == 'free' and 'fine' or 'free'
                kept = now()
            end
            if tapped('snap') then snapOn = not snapOn end
            if tilting and tapped('reset') then
                pitch, roll = 0.0, 0.0
                activeUntil = time + Config.HistoryDelay
            end
            if tapped('undo') then step('undo', 'redo') elseif tapped('redo') then step('redo', 'undo') end

            local turn = o.rotateSpeed * dt * fast
            if rolling then
                roll = (roll + ax * turn + wheel * o.scrollRotate * fast) % 360.0
            elseif turning or mode == 'free' then
                yaw = (yaw - ax * turn + wheel * o.scrollRotate * fast) % 360.0
                if turning and tilting then pitch = (pitch + ay * turn) % 360.0 end
            end

            if mode == 'free' then
                local at, facing = aim(o.rayDistance, ped)
                if at then
                    normal = facing
                    pos = o.snapToGround and vector3(at.x, at.y, at.z + Gizmo.Lift(mn, mx, pitch, roll)) or at
                end
            elseif not turning and not rolling then
                local cam = math.rad(GetGameplayCamRot(2).z)
                local move = vector3(-math.sin(cam), math.cos(cam), 0.0) * ay + vector3(math.cos(cam), math.sin(cam), 0.0) * ax
                pos = pos + move * (o.moveSpeed * dt * fast) + vector3(0.0, 0.0, wheel * o.scrollHeight * fast)
            end

            if tapped('ground') then
                activeUntil = time + Config.HistoryDelay
                local z, facing = ground(pos, anchor)
                if z then
                    if tilting and facing then
                        pitch, roll = Gizmo.AlignTo(facing, yaw)
                        pos = vector3(pos.x, pos.y, z) + facing * -mn.z
                        pitch, roll = pitch % 360.0, roll % 360.0
                    else
                        pos = vector3(pos.x, pos.y, z + Gizmo.Lift(mn, mx, pitch, roll))
                    end
                end
            end
            if time >= activeUntil and changed() then keep() end
        end

        -- Snapping changes what is placed, not the numbers behind it, so slow moves still add up.
        local at, p, r, y = pos, pitch, roll, yaw
        if snapOn then
            local grid, angle = Config.Snap.grid, Config.Snap.angle
            at = vector3(Gizmo.Snap(pos.x, grid), Gizmo.Snap(pos.y, grid), mode == 'fine' and Gizmo.Snap(pos.z, grid) or pos.z)
            y = Gizmo.Snap(yaw, angle) % 360.0
            if tilting then p, r = Gizmo.Snap(pitch, angle) % 360.0, Gizmo.Snap(roll, angle) % 360.0 end
        end
        moveAll(items, at, p, r, y)

        -- May it stand here?
        local me = GetEntityCoords(ped)
        local outside = GetInteriorFromEntity(ped) == 0
        local reason
        if #(me - at) > o.maxDistance then
            reason = L('err_distance')
        elseif not o.allowInterior and (not outside or GetInteriorFromEntity(anchor) ~= 0) then
            reason = L('err_interior')
        end
        if not reason and not o.allowWater then
            for _, it in ipairs(items) do
                if wet(it.ent, Gizmo.Lift(it.mn, it.mx, p, r), outside) then reason = L('err_water') break end
            end
        end
        if not reason and o.maxSlope then
            local facing = normal
            if mode == 'fine' then _, facing = ground(at, anchor) end
            if facing and Gizmo.Slope(facing) > o.maxSlope then reason = L('err_slope') end
        end
        if not reason and o.validate then
            -- It runs in the other resource: only again when the prop moved, or four times a second.
            if not checked.at or time >= checked.till or #(checked.at - at) > 0.0001 or checked.p ~= p or checked.r ~= r or checked.y ~= y then
                local ran, ok, why = pcall(o.validate, at, vector3(p, r, y))
                if not ran then dbg('validate:', ok) end
                checked = { at = at, p = p, r = r, y = y, till = time + 250, reason = not (ran and ok) and (ran and type(why) == 'string' and why or L('err_place')) or nil }
            end
            reason = checked.reason
        end

        if not hidden then
            for _, it in ipairs(items) do Draw.box(it.ent, it.mn, it.mx, not reason) end
            if mode == 'fine' then Draw.axes(anchor, axisLen) end
            if o.showRange then
                if time >= ringAt then
                    ringAt = time + 500
                    ringZ = (ground(me, ped) or me.z - 1.0) + 0.05
                end
                Draw.ring(me, o.maxDistance, ringZ)
            end
        end

        local state = { action = 'update', mode = mode, snap = snapOn, reason = reason, x = r2(at.x), y = r2(at.y), z = r2(at.z), pitch = r2(p), roll = r2(r), yaw = r2(y) }
        local id = table.concat({ mode, tostring(snapOn), reason or '', state.x, state.y, state.z, state.pitch, state.roll, state.yaw }, '|')
        if id ~= shown then
            shown = id
            SendNUIMessage(state)
        end

        if time >= inputFrom then
            if tapped('cancel') then break end
            if tapped('confirm') then
                if not reason then return { coords = at, rotation = vector3(p, r, y), heading = y }, mode, snapOn end
                if time >= lastDeny then
                    lastDeny = time + 1500
                    notify(reason)
                end
            end
        end
    end
end

---------------------------------------------------------------- before and after
local function targeting(off)
    if GetResourceState('rsg-target') == 'started' then exports['rsg-target']:disableTargeting(off) end
end

local function number(v) return type(v) == 'number' and v == v end

local function merge(opts)
    local o = {}
    for k, v in pairs(Config.Defaults) do o[k] = v end
    for k, v in pairs(type(opts) == 'table' and opts or {}) do o[k] = v end
    if not number(o.maxDistance) then o.maxDistance = Config.Defaults.maxDistance end
    if Config.Limits.enabled then o.maxDistance = math.min(o.maxDistance, Config.Limits.maxDistance) end
    return o
end

local function loadModel(model)
    local hash = type(model) == 'number' and model or joaat(tostring(model))
    if not IsModelInCdimage(hash) or IsModelAPed(hash) or IsModelAVehicle(hash) then return end
    RequestModel(hash)
    local till = GetGameTimer() + 5000
    while not HasModelLoaded(hash) and GetGameTimer() < till do Wait(10) end
    if HasModelLoaded(hash) then return hash end
    SetModelAsNoLongerNeeded(hash)
end

-- Puts back whatever the session changed. kept: the edited entity stays at its new place.
local function cleanup(s, kept)
    for _, ghost in ipairs(s.ghosts or {}) do
        if DoesEntityExist(ghost) then DeleteEntity(ghost) end
    end
    if not s.edit or not DoesEntityExist(s.edit) then return end
    if not kept then
        SetEntityCoordsNoOffset(s.edit, s.pos.x, s.pos.y, s.pos.z, false, false, false)
        SetEntityRotation(s.edit, s.rot.x, s.rot.y, s.rot.z, 2, true)
    end
    if s.alpha >= 255 then ResetEntityAlpha(s.edit) else SetEntityAlpha(s.edit, s.alpha, false) end
    SetEntityCollision(s.edit, s.collision, s.collision)
    FreezeEntityPosition(s.edit, s.frozen)
end

-- The button that ended the session is often still down: no shot or punch until it is let go.
local function letGo()
    CreateThread(function()
        local till = GetGameTimer() + 1500
        while not busy and GetGameTimer() < till do
            for i = 1, #blocked do DisableControlAction(0, blocked[i], true) end
            if not held('confirm') and not held('cancel') then break end
            Wait(0)
        end
    end)
end

-- One session at a time. work prepares it and runs it; whatever goes wrong in there, everything is put back.
local function start(from, work)
    if busy then return end
    local ped = PlayerPedId()
    if IsEntityDead(ped) then return end
    if IsPedInAnyVehicle(ped, true) then return notify(L('err_vehicle')) end
    busy, cancelled, owner = true, false, from
    LocalPlayer.state:set('gizmoActive', true, false) -- other resources ignore their keys meanwhile
    targeting(true)
    local ok, result = pcall(work, ped)
    if session then cleanup(session, ok and result ~= nil) end
    session, busy, owner = nil, false, nil
    LocalPlayer.state:set('gizmoActive', false, false)
    targeting(false)
    SendNUIMessage({ action = 'hide' })
    letGo()
    if ok then return result end
    dbg('error:', result)
end

-- The last turn, mode and snapping for this model become the start, unless the call says otherwise.
local function recall(o, opts, key, ped)
    local m = Config.Remember and o.remember and memory[key]
    if not m then return end
    opts = type(opts) == 'table' and opts or {}
    if not o.startRotation then o.startRotation = o.rotation == 'all' and m.rotation or vector3(0.0, 0.0, m.rotation.z) end
    if opts.startMode == nil then o.startMode = m.mode end
    if opts.snap == nil then o.snap = m.snap end
    if m.mode == 'fine' and not o.startCoords and #(GetEntityCoords(ped) - m.coords) <= o.maxDistance then o.startCoords = m.coords end
end

local function place(defs, opts, from)
    if type(defs) ~= 'table' or #defs == 0 then return end
    return start(from, function(ped)
        local o = merge(opts)
        if #defs > 1 then o.rotation = 'z' end -- a group only turns, so the server can work out the same places
        local ghosts, items = {}, {}
        session = { ghosts = ghosts }

        local key = ('%s:%s:%d'):format(from or '', tostring(defs[1].model), #defs)
        recall(o, opts, key, ped)
        o.startRotation = o.startRotation or vector3(0.0, 0.0, GetEntityHeading(ped))
        o.startCoords = o.startCoords or GetOffsetFromEntityInWorldCoords(ped, 0.0, 1.5, 0.0)

        for i, d in ipairs(defs) do
            local hash = loadModel(d.model)
            if cancelled then return end
            local at = o.startCoords
            local ghost = hash and CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false) or 0
            if hash then SetModelAsNoLongerNeeded(hash) end
            if ghost == 0 then return notify(L('err_model')) end
            ghosts[i] = ghost
            SetEntityAlpha(ghost, o.alpha, false)
            SetEntityCollision(ghost, false, false)
            FreezeEntityPosition(ghost, true)
            items[i] = { model = d.model, ent = ghost, offset = i > 1 and d.offset or ZERO, heading = i > 1 and d.heading or 0.0 }
        end

        local result, mode, snap = run(items, o)
        if not result then return end
        if Config.Remember and o.remember then memory[key] = { rotation = result.rotation, mode = mode, snap = snap, coords = result.coords } end
        if #items > 1 then result.items = Gizmo.GroupTransform(items, result.coords, result.heading) end
        return result
    end)
end

local function control(entity)
    if not NetworkGetEntityIsNetworked(entity) then return true end
    local till = GetGameTimer() + 1000
    while not NetworkHasControlOfEntity(entity) and GetGameTimer() < till do
        NetworkRequestControlOfEntity(entity)
        Wait(10)
    end
    return NetworkHasControlOfEntity(entity)
end

local function edit(entity, opts, from)
    if type(entity) ~= 'number' or not DoesEntityExist(entity) then return end
    return start(from, function()
        local o = merge(opts)
        if not control(entity) or cancelled then return dbg('no control of entity', entity) end
        local pos, rot = GetEntityCoords(entity), GetEntityRotation(entity, 2)
        session = { edit = entity, pos = pos, rot = rot, alpha = GetEntityAlpha(entity), frozen = IsEntityPositionFrozen(entity) and true or false,
            collision = not GetEntityCollisionDisabled(entity) }
        o.startCoords, o.startRotation = o.startCoords or pos, o.startRotation or rot
        o.startMode = type(opts) == 'table' and opts.startMode or 'fine'
        SetEntityAlpha(entity, o.alpha, false)
        SetEntityCollision(entity, false, false)
        FreezeEntityPosition(entity, true)
        return (run({ { ent = entity, offset = ZERO, heading = 0.0 } }, o))
    end)
end

---------------------------------------------------------------- for other resources
exports('Place', function(model, opts) return place({ { model = model } }, opts, GetInvokingResource()) end)
exports('PlaceMany', function(defs, opts) return place(defs, opts, GetInvokingResource()) end)
exports('Edit', function(entity, opts) return edit(entity, opts, GetInvokingResource()) end)
exports('IsActive', function() return busy end)
exports('Cancel', function() cancelled = true end)

-- The same as events, for scripts that do not want to wait: cb(result or nil).
AddEventHandler('rsg-gizmo:client:place', function(model, opts, cb)
    local from = GetInvokingResource()
    CreateThread(function()
        local result = place({ { model = model } }, opts, from)
        if cb then cb(result) end
    end)
end)
AddEventHandler('rsg-gizmo:client:placeMany', function(defs, opts, cb)
    local from = GetInvokingResource()
    CreateThread(function()
        local result = place(defs, opts, from)
        if cb then cb(result) end
    end)
end)

---------------------------------------------------------------- staff tests (the server checks the permission)
local function printed() exports['rsg-core']:Notify({ title = L('title'), description = L('printed'), type = 'success', icon = 'info' }) end

RegisterNetEvent('rsg-gizmo:client:test', function(model)
    local res = place({ { model = model or Config.TestModel } }, { rotation = 'all' }, GetCurrentResourceName())
    if not res then return end
    local c, r = res.coords, res.rotation
    print(('[rsg-gizmo] coords = vector4(%.2f, %.2f, %.2f, %.2f), rotation = vector3(%.2f, %.2f, %.2f)'):format(c.x, c.y, c.z, res.heading, r.x, r.y, r.z))
    printed()
end)

RegisterNetEvent('rsg-gizmo:client:testGroup', function()
    local res = place(Config.TestGroup, nil, GetCurrentResourceName())
    if not res then return end
    for i, it in ipairs(res.items or {}) do
        print(('[rsg-gizmo] item %d %s: vector4(%.2f, %.2f, %.2f, %.2f)'):format(i, it.model, it.coords.x, it.coords.y, it.coords.z, it.heading))
    end
    printed()
end)

AddEventHandler('onResourceStop', function(name)
    if name == GetCurrentResourceName() then
        cancelled = true
        if session then cleanup(session, false) end
        if busy then targeting(false) end
        session = nil
        LocalPlayer.state:set('gizmoActive', false, false)
    elseif busy and name == owner then
        cancelled = true -- nobody is left to take the answer
    end
end)

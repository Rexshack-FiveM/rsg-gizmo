-- Everything the gizmo draws in the world: box, axes and the range ring.
Draw = {}
local COLOURS = Config.Colours

local function line(a, b, c) DrawLine(a.x, a.y, a.z, b.x, b.y, b.z, c[1], c[2], c[3], c[4]) end

-- corner number = x * 4 + y * 2 + z + 1, where 0 is the low side and 1 the high side
local EDGES = { { 1, 2 }, { 3, 4 }, { 5, 6 }, { 7, 8 }, { 1, 3 }, { 2, 4 }, { 5, 7 }, { 6, 8 }, { 1, 5 }, { 2, 6 }, { 3, 7 }, { 4, 8 } }
local corners = {}

function Draw.box(ent, mn, mx, valid)
    for i = 0, 7 do
        corners[i + 1] = GetOffsetFromEntityInWorldCoords(ent, i >= 4 and mx.x or mn.x, i % 4 >= 2 and mx.y or mn.y, i % 2 == 1 and mx.z or mn.z)
    end
    local colour = valid and COLOURS.valid or COLOURS.invalid
    for _, e in ipairs(EDGES) do line(corners[e[1]], corners[e[2]], colour) end
    if not valid then -- a cross on top, so it does not depend on the colour
        line(corners[2], corners[8], colour)
        line(corners[4], corners[6], colour)
    end
end

local function letter(text, at, c)
    SetDrawOrigin(at.x, at.y, at.z, 0)
    SetTextFont(4)
    SetTextScale(0.0, 0.4)
    SetTextColour(c[1], c[2], c[3], 255)
    SetTextOutline()
    SetTextCentre(true)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(0.0, -0.015)
    ClearDrawOrigin()
end

function Draw.axes(ent, len)
    local from = GetEntityCoords(ent)
    local function axis(name, x, y, z, colour)
        local to = GetOffsetFromEntityInWorldCoords(ent, x, y, z)
        line(from, to, colour)
        letter(name, to, colour)
    end
    axis('X', len, 0.0, 0.0, COLOURS.axisX)
    axis('Y', 0.0, len, 0.0, COLOURS.axisY)
    axis('Z', 0.0, 0.0, len, COLOURS.axisZ)
end

local STEPS = 48
local circle = {}
for i = 0, STEPS do
    local a = i / STEPS * math.pi * 2
    circle[i] = { math.cos(a), math.sin(a) }
end

function Draw.ring(centre, radius, z)
    local before
    for i = 0, STEPS do
        local at = vector3(centre.x + circle[i][1] * radius, centre.y + circle[i][2] * radius, z)
        if before then line(before, at, COLOURS.range) end
        before = at
    end
end

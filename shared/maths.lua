-- Positions and rotations, the same on client and server. Rotations are pitch, roll, yaw in degrees (rotation order 2).
Gizmo = {}

---Where every item of a group stands. Groups only turn, so both sides get exactly the same places.
---items: { { model, offset = vector3?, heading = number? }, ... }, item 1 is the anchor.
function Gizmo.GroupTransform(items, coords, heading)
    heading = type(heading) == 'number' and heading or 0.0
    local rad = math.rad(heading)
    local c, s = math.cos(rad), math.sin(rad)
    local out = {}
    for i, it in ipairs(items) do
        local off = it.offset or vector3(0.0, 0.0, 0.0)
        out[i] = {
            model = it.model,
            coords = vector3(coords.x + off.x * c - off.y * s, coords.y + off.x * s + off.y * c, coords.z + off.z),
            heading = (heading + (it.heading or 0.0)) % 360.0,
        }
    end
    return out
end
exports('GroupTransform', Gizmo.GroupTransform)

---The height of the three axes of a rotated model: the z part of its right, forward and up.
function Gizmo.AxesZ(pitch, roll)
    local p, r = math.rad(pitch), math.rad(roll)
    return -math.cos(p) * math.sin(r), math.sin(p), math.cos(p) * math.cos(r)
end

---How far the origin of a model must be above a surface so that its lowest corner touches it.
function Gizmo.Lift(mn, mx, pitch, roll)
    local x, y, z = Gizmo.AxesZ(pitch, roll)
    return -(math.min(x * mn.x, x * mx.x) + math.min(y * mn.y, y * mx.y) + math.min(z * mn.z, z * mx.z))
end

---Pitch and roll that make a model with this yaw stand upright on a surface.
function Gizmo.AlignTo(normal, yaw)
    local rad = math.rad(yaw)
    local c, s = math.cos(rad), math.sin(rad)
    local x, y = normal.x * c + normal.y * s, normal.y * c - normal.x * s
    return math.deg(math.atan(-y, normal.z)), math.deg(math.asin(math.max(-1.0, math.min(1.0, x))))
end

function Gizmo.Slope(normal) return math.deg(math.acos(math.max(-1.0, math.min(1.0, normal.z)))) end
function Gizmo.Snap(value, step) return math.floor(value / step + 0.5) * step end

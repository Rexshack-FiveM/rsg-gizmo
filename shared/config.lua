Config = {}
Config.Debug = false             -- prints errors of a session and of validate functions to F8

-- What a call uses when its options table does not say otherwise.
Config.Defaults = {
    rayDistance   = 12.0,        -- metres the view reaches in free mode
    maxDistance   = 10.0,        -- metres between the player and the prop
    alpha         = 170,         -- how solid the prop looks while it is being placed (0-255; the game knows five steps)
    rotation      = 'z',         -- 'z': only turning, 'all': tilting and rolling as well
    snapToGround  = true,        -- free mode: the bottom of the model sits on the surface
    allowInterior = true,
    allowWater    = false,
    moveSpeed     = 1.5,         -- metres per second in fine mode
    rotateSpeed   = 90.0,        -- degrees per second
    scrollRotate  = 7.5,         -- degrees per step of the mouse wheel
    scrollHeight  = 0.05,        -- metres per step of the mouse wheel in fine mode
    precision     = 0.2,         -- speed while Ctrl is held
    startMode     = 'free',      -- 'free' or 'fine'
    snap          = false,       -- start with grid and angle snapping on
    showRange     = true,        -- ring on the ground that shows maxDistance
    maxSlope      = nil,         -- degrees; steeper surfaces are refused. nil: no check
    remember      = true,        -- start with the last turn, mode and snapping used for this model by the same resource
}

Config.Snap = { grid = 0.25, angle = 15.0 } -- metres and degrees
Config.Remember = true           -- false: nothing is remembered, whatever a call says
Config.History = 30              -- undo steps of one session
Config.HistoryDelay = 350        -- ms without input after which a change becomes one undo step
Config.InputGrace = 250          -- ms at the start in which confirm and cancel do nothing, so the key that opened the gizmo does not use it

-- Hard limits: they cap the maxDistance of every call, on the client and on the server, and the server refuses heights outside the range.
Config.Limits = { enabled = true, maxDistance = 30.0, minZ = -300.0, maxZ = 3000.0 }

-- Red, green, blue, alpha. No red against green: the axes also carry a letter, and a refused box also gets a cross on top.
Config.Colours = {
    valid   = { 45, 212, 191, 230 },
    invalid = { 251, 146, 60, 230 },
    axisX   = { 244, 114, 182, 255 },
    axisY   = { 250, 204, 21, 255 },
    axisZ   = { 96, 165, 250, 255 },
    range   = { 255, 255, 255, 70 },
}

-- One control or a list: https://docs.fivem.net/docs/game-references/controls/
-- When you change one, change its name in Config.KeyLabels too.
Config.Controls = {
    confirm = { 24, 201 },       -- left mouse button, Enter
    cancel  = { 25, 194 },       -- right mouse button, Backspace
    mode    = 45,                -- R
    ground  = 47,                -- G
    reset   = 44,                -- Q
    left = 174, right = 175, up = 172, down = 173, -- arrow keys
    scrollUp = { 241, 15 }, scrollDown = { 242, 14 },
    rotate  = 21,                -- Left Shift, hold
    precise = 36,                -- Left Ctrl, hold
    roll    = 26,                -- C, hold
    snap    = 73,                -- X
    undo    = 20,                -- Z
    redo    = 0,                 -- V
}

-- Names of the keys on the screen. An empty one uses the text from the locales (mouse buttons, wheel).
Config.KeyLabels = { mode = 'R', ground = 'G', reset = 'Q', move = '← ↑ → ↓', rotate = 'Shift', precise = 'Ctrl', roll = 'C', snap = 'X', undo = 'Z', redo = 'V' }

-- Also off while placing: attacks, weapon wheel and switching, cover, phone, getting into a vehicle.
Config.BlockControls = { 16, 17, 23, 27, 37, 140, 141, 142, 143, 257, 261, 262, 263, 264 }

-- Staff tests: /gizmotest [model] and /gizmotestgroup. The place is printed to F8, handy for config files. false turns them off.
Config.TestCommand = 'gizmotest'
Config.TestGroupCommand = 'gizmotestgroup'
Config.Ace = 'rsg.admin'
Config.TestModel = 'prop_chair_01a'
Config.TestGroup = {
    { model = 'prop_chair_01a' },
    { model = 'prop_chair_01a', offset = vector3(1.0, 0.0, 0.0) },
    { model = 'prop_chair_01a', offset = vector3(-1.0, 0.0, 0.0), heading = 180.0 },
}

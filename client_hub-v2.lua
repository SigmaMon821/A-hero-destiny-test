--=========================================================
--  OLLIE'S BENCH v3.2  •  AIMBOT + ESP
--  Always-on aimbot  •  Sticky target  •  Range lock
--  FOV offset fix  •  Mobile-first
--=========================================================

local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local Workspace    = game:GetService("Workspace")
local CoreGui      = game:GetService("CoreGui")
local UIS          = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService  = game:GetService("HttpService")
local Camera       = Workspace.CurrentCamera
local LP           = Players.LocalPlayer

local VERSION     = "v3.2"
local CONFIG_FILE = "ollie_bench_v32.json"

--=========================================================
--  THEME
--=========================================================
local Theme = {
    bg      = Color3.fromRGB(13, 13, 20),
    panel   = Color3.fromRGB(20, 20, 30),
    panel2  = Color3.fromRGB(28, 28, 42),
    accent  = Color3.fromRGB(124, 106, 255),
    accent2 = Color3.fromRGB(182, 107, 255),
    text    = Color3.fromRGB(232, 232, 245),
    sub     = Color3.fromRGB(136, 136, 160),
    success = Color3.fromRGB(74, 222, 128),
    danger  = Color3.fromRGB(248, 113, 113),
    border  = Color3.fromRGB(42, 42, 64),
}

--=========================================================
--  CONFIG
--=========================================================
local Config = {
    Aimbot = {
        Enabled     = false,
        FOV         = 150,
        Smoothness  = 0.12,
        LockHead    = true,
        TeamCheck   = true,
        VisibleOnly = false,
        Prediction  = 0.18,
        ShowFOV     = true,
        ShowTarget  = true,
        MinRange    = 1,      -- studs (ต่ำสุด)
        MaxRange    = 100,    -- studs (~28m)
    },
    ESP = {
        Enabled   = true,
        Box       = true,
        BoxFilled = false,
        Name      = true,
        Distance  = true,
        Health    = true,
        Tracer    = false,
        Skeleton  = false,
        HeadDot   = false,
        Weapon    = false,
    },
    Misc = {
        AntiAFK    = true,
        FPS        = true,
        FOVOffsetX = 0,
        FOVOffsetY = 0,
    },
}

local State = {
    currentTarget = nil,
    stickyTarget  = nil,
    fps           = 0,
    frameCount    = 0,
    lastFPSUpdate = 0,
    hasFileIO     = false,
}

--=========================================================
--  UTILS
--=========================================================
local function tween(obj, props, t, easing)
    local info = TweenInfo.new(t or 0.18, easing or Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local tw = TweenService:Create(obj, info, props)
    tw:Play()
    return tw
end

local function safeParent(obj)
    local ok = pcall(function() obj.Parent = CoreGui end)
    if not ok then
        pcall(function() obj.Parent = LP:WaitForChild("PlayerGui") end)
    end
end

local function getCenter()
    return Vector2.new(
        Camera.ViewportSize.X / 2 + Config.Misc.FOVOffsetX,
        Camera.ViewportSize.Y / 2 + Config.Misc.FOVOffsetY
    )
end

--=========================================================
--  FOV CIRCLE
--=========================================================
local FOVCircle = Drawing.new("Circle")
FOVCircle.Thickness = 1.5
FOVCircle.NumSides  = 72
FOVCircle.Color     = Theme.accent
FOVCircle.Filled    = false
FOVCircle.Visible   = false

local TargetRing = Drawing.new("Circle")
TargetRing.Thickness = 2
TargetRing.NumSides  = 48
TargetRing.Color     = Theme.success
TargetRing.Filled    = false
TargetRing.Visible   = false

--=========================================================
--  ESP SYSTEM
--=========================================================
local ESP = {}

local SKELETON_R15 = {
    {"Head","UpperTorso"},
    {"UpperTorso","LowerTorso"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
}
local SKELETON_R6 = {
    {"Head","Torso"},
    {"Torso","Left Arm"},{"Torso","Right Arm"},
    {"Torso","Left Leg"},{"Torso","Right Leg"},
}

local function newESP()
    local t = {
        box        = Drawing.new("Square"),
        boxFill    = Drawing.new("Square"),
        name       = Drawing.new("Text"),
        dist       = Drawing.new("Text"),
        weapon     = Drawing.new("Text"),
        healthBar  = Drawing.new("Square"),
        healthFill = Drawing.new("Square"),
        healthText = Drawing.new("Text"),
        tracer     = Drawing.new("Line"),
        headDot    = Drawing.new("Circle"),
        skeleton   = {},
    }
    for i = 1, 14 do
        local l = Drawing.new("Line")
        l.Thickness = 1
        l.Color     = Color3.fromRGB(255, 255, 255)
        l.Visible   = false
        t.skeleton[i] = l
    end
    t.box.Thickness = 1.5
    t.box.Color     = Color3.fromRGB(255, 255, 255)
    t.box.Filled    = false

    t.boxFill.Color  = Color3.fromRGB(124, 106, 255)
    t.boxFill.Filled = true

    t.name.Size    = 14
    t.name.Center  = true
    t.name.Outline = true
    t.name.Color   = Color3.fromRGB(255, 255, 255)
    t.name.Font    = 2

    t.dist.Size    = 12
    t.dist.Center  = true
    t.dist.Outline = true
    t.dist.Color   = Color3.fromRGB(200, 200, 220)
    t.dist.Font    = 2

    t.weapon.Size    = 11
    t.weapon.Center  = true
    t.weapon.Outline = true
    t.weapon.Color   = Color3.fromRGB(255, 200, 100)
    t.weapon.Font    = 2

    t.healthBar.Thickness = 1
    t.healthBar.Color     = Color3.fromRGB(0, 0, 0)
    t.healthBar.Filled    = true

    t.healthFill.Thickness = 1
    t.healthFill.Color     = Color3.fromRGB(0, 255, 0)
    t.healthFill.Filled    = true

    t.healthText.Size    = 11
    t.healthText.Center  = true
    t.healthText.Outline = true
    t.healthText.Color   = Color3.fromRGB(255, 255, 255)
    t.healthText.Font    = 2

    t.tracer.Thickness = 1
    t.tracer.Color     = Color3.fromRGB(124, 106, 255)

    t.headDot.Radius    = 3
    t.headDot.NumSides  = 16
    t.headDot.Filled    = true
    t.headDot.Color     = Color3.fromRGB(255, 80, 80)
    t.headDot.Thickness = 1

    return t
end

local function hideESP(e)
    e.box.Visible = false
    e.boxFill.Visible = false
    e.name.Visible = false
    e.dist.Visible = false
    e.weapon.Visible = false
    e.healthBar.Visible = false
    e.healthFill.Visible = false
    e.healthText.Visible = false
    e.tracer.Visible = false
    e.headDot.Visible = false
    for i = 1, #e.skeleton do e.skeleton[i].Visible = false end
end

local function updateESP()
    for _, p in ipairs(Players:GetPlayers()) do
        if p == LP then continue end

        local e = ESP[p]
        if not e then e = newESP(); ESP[p] = e end

        if not Config.ESP.Enabled then hideESP(e); continue end

        local char = p.Character
        local hrp  = char and char:FindFirstChild("HumanoidRootPart")
        local head = char and char:FindFirstChild("Head")
        local hum  = char and char:FindFirstChildOfClass("Humanoid")
        if not char or not hrp or not head or not hum or hum.Health <= 0 then
            hideESP(e); continue
        end

        local topV, onTop = Camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.5, 0))
        local botV, onBot = Camera:WorldToViewportPoint(hrp.Position  - Vector3.new(0, 3,   0))
        if not onTop or not onBot or topV.Z <= 0 or botV.Z <= 0 then
            hideESP(e); continue
        end

        local top = Vector2.new(topV.X, topV.Y)
        local bot = Vector2.new(botV.X, botV.Y)
        local h   = bot.Y - top.Y
        local w   = h * 0.55

        if Config.ESP.Box then
            e.box.Visible  = true
            e.box.Size     = Vector2.new(w, h)
            e.box.Position = Vector2.new(top.X - w/2, top.Y)
        else
            e.box.Visible = false
        end

        if Config.ESP.BoxFilled then
            e.boxFill.Visible      = true
            e.boxFill.Size         = Vector2.new(w, h)
            e.boxFill.Position     = Vector2.new(top.X - w/2, top.Y)
            e.boxFill.Transparency = 0.85
        else
            e.boxFill.Visible = false
        end

        if Config.ESP.Name then
            e.name.Visible  = true
            e.name.Text     = p.DisplayName
            e.name.Position = Vector2.new(top.X, top.Y - 17)
        else
            e.name.Visible = false
        end

        if Config.ESP.Distance then
            local d = (Camera.CFrame.Position - hrp.Position).Magnitude
            e.dist.Visible  = true
            e.dist.Text     = string.format("[%d]", math.floor(d))
            e.dist.Position = Vector2.new(top.X, bot.Y + 2)
        else
            e.dist.Visible = false
        end

        if Config.ESP.Health then
            local pct = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
            e.healthBar.Visible  = true
            e.healthBar.Size     = Vector2.new(3, h)
            e.healthBar.Position = Vector2.new(top.X - w/2 - 6, top.Y)

            e.healthFill.Visible  = true
            e.healthFill.Size     = Vector2.new(3, h * pct)
            e.healthFill.Position = Vector2.new(top.X - w/2 - 6, top.Y + h * (1 - pct))
            e.healthFill.Color    = Color3.fromRGB(
                math.floor(255 * (1 - pct)),
                math.floor(255 * pct),
                40
            )

            e.healthText.Visible  = true
            e.healthText.Text     = tostring(math.floor(hum.Health))
            e.healthText.Position = Vector2.new(top.X - w/2 - 18, top.Y + h/2 - 6)
        else
            e.healthBar.Visible = false
            e.healthFill.Visible = false
            e.healthText.Visible = false
        end

        if Config.ESP.Tracer then
            local vp = Camera.ViewportSize
            e.tracer.Visible = true
            e.tracer.From    = Vector2.new(vp.X/2, vp.Y)
            e.tracer.To      = Vector2.new(top.X, top.Y)
        else
            e.tracer.Visible = false
        end

        if Config.ESP.HeadDot then
            e.headDot.Visible = true
            e.headDot.Center  = Vector2.new(topV.X, topV.Y)
        else
            e.headDot.Visible = false
        end

        if Config.ESP.Weapon then
            local tool = char:FindFirstChildOfClass("Tool")
            if tool then
                e.weapon.Visible  = true
                e.weapon.Text     = tool.Name
                e.weapon.Position = Vector2.new(top.X, bot.Y + 16)
            else
                e.weapon.Visible = false
            end
        else
            e.weapon.Visible = false
        end

        if Config.ESP.Skeleton then
            local rig = hum.RigType == Enum.HumanoidRigType.R15 and SKELETON_R15 or SKELETON_R6
            for i = 1, #e.skeleton do e.skeleton[i].Visible = false end
            for i, pair in ipairs(rig) do
                local a = char:FindFirstChild(pair[1])
                local b = char:FindFirstChild(pair[2])
                if a and b and e.skeleton[i] then
                    local aS, aV = Camera:WorldToViewportPoint(a.Position)
                    local bS, bV = Camera:WorldToViewportPoint(b.Position)
                    if aV and bV and aS.Z > 0 and bS.Z > 0 then
                        e.skeleton[i].Visible = true
                        e.skeleton[i].From    = Vector2.new(aS.X, aS.Y)
                        e.skeleton[i].To      = Vector2.new(bS.X, bS.Y)
                    else
                        e.skeleton[i].Visible = false
                    end
                end
            end
        else
            for i = 1, #e.skeleton do e.skeleton[i].Visible = false end
        end
    end
end

--=========================================================
--  AIMBOT
--=========================================================
local function isVisible(targetPart, targetChar)
    local origin = Camera.CFrame.Position
    local dir    = targetPart.Position - origin
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {LP.Character, targetChar}
    return Workspace:Raycast(origin, dir, params) == nil
end

local function getLPHrp()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function validateTarget(t)
    if not t or not t.player or not t.player.Character then return false end

    local char = t.player.Character
    local head = char:FindFirstChild("Head")
    local hrp  = char:FindFirstChild("HumanoidRootPart")
    local hum  = char:FindFirstChildOfClass("Humanoid")
    if not head or not hrp or not hum or hum.Health <= 0 then return false end

    if Config.Aimbot.TeamCheck and t.player.Team == LP.Team then return false end

    -- Range check
    local lp = getLPHrp()
    if lp then
        local dist = (lp.Position - hrp.Position).Magnitude
        if dist < Config.Aimbot.MinRange or dist > Config.Aimbot.MaxRange then
            return false
        end
    end

    -- FOV check
    local part = Config.Aimbot.LockHead and head or hrp
    local sp, onScreen = Camera:WorldToViewportPoint(part.Position)
    if not onScreen or sp.Z <= 0 then return false end

    local center = getCenter()
    if (Vector2.new(sp.X, sp.Y) - center).Magnitude > Config.Aimbot.FOV then
        return false
    end

    -- Visibility
    if Config.Aimbot.VisibleOnly and not isVisible(part, char) then return false end

    return true
end

local function getTarget()
    -- Sticky target first
    if State.stickyTarget and validateTarget(State.stickyTarget) then
        return State.stickyTarget
    end
    State.stickyTarget = nil

    -- Find new target
    local center = getCenter()
    local best, bestD = nil, math.huge
    local lp = getLPHrp()

    for _, p in ipairs(Players:GetPlayers()) do
        if p == LP then continue end
        if Config.Aimbot.TeamCheck and p.Team == LP.Team then continue end

        local char = p.Character
        if not char then continue end

        local head = char:FindFirstChild("Head")
        local hrp  = char:FindFirstChild("HumanoidRootPart")
        local hum  = char:FindFirstChildOfClass("Humanoid")
        if not head or not hrp or not hum or hum.Health <= 0 then continue end

        -- Range check
        if lp then
            local dist = (lp.Position - hrp.Position).Magnitude
            if dist < Config.Aimbot.MinRange or dist > Config.Aimbot.MaxRange then
                continue
            end
        end

        local part = Config.Aimbot.LockHead and head or hrp
        local sp, onScreen = Camera:WorldToViewportPoint(part.Position)
        if not onScreen or sp.Z <= 0 then continue end

        local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
        if d > Config.Aimbot.FOV then continue end

        if Config.Aimbot.VisibleOnly and not isVisible(part, char) then continue end

        if d < bestD then
            bestD = d
            best  = { player = p, char = char, hum = hum }
        end
    end

    if best then
        State.stickyTarget = best
    end
    return best
end

local function aimAt(target)
    if not target or not target.player or not target.player.Character then return end
    local char = target.player.Character
    local part = Config.Aimbot.LockHead
        and char:FindFirstChild("Head")
        or  char:FindFirstChild("HumanoidRootPart")
    if not part then return end

    local pos = part.Position
    if Config.Aimbot.Prediction > 0 then
        local vel = part.AssemblyLinearVelocity
        pos = pos + vel * Config.Aimbot.Prediction
    end

    local camPos = Camera.CFrame.Position
    local lookAt = CFrame.lookAt(camPos, pos)
    Camera.CFrame = Camera.CFrame:Lerp(lookAt, Config.Aimbot.Smoothness)
end

--=========================================================
--  ANTI-AFK
--=========================================================
local function setupAntiAFK()
    pcall(function()
        local vu = game:GetService("VirtualUser")
        LP.Idled:Connect(function()
            if not Config.Misc.AntiAFK then return end
            vu:Button2Down(Vector2.new(0,0), Camera.CFrame)
            task.wait(1)
            vu:Button2Up(Vector2.new(0,0), Camera.CFrame)
        end)
    end)
end

--=========================================================
--  CONFIG SAVE / LOAD
--=========================================================
local function checkFileIO()
    local ok = pcall(function()
        if not (writefile and readfile and isfile) then error("no io") end
        local _ = isfile(CONFIG_FILE)
    end)
    State.hasFileIO = ok
end

local function saveConfig()
    if not State.hasFileIO then return end
    pcall(function()
        writefile(CONFIG_FILE, HttpService:JSONEncode(Config))
    end)
end

local function loadConfig()
    if not State.hasFileIO then return end
    pcall(function()
        if isfile(CONFIG_FILE) then
            local data = readfile(CONFIG_FILE)
            if data and data ~= "" then
                local loaded = HttpService:JSONDecode(data)
                for sec, tbl in pairs(loaded) do
                    if Config[sec] and type(tbl) == "table" then
                        for k, v in pairs(tbl) do
                            if Config[sec][k] ~= nil then
                                Config[sec][k] = v
                            end
                        end
                    end
                end
            end
        end
    end)
end

--=========================================================
--  UI HELPERS
--=========================================================
local function makeToggle(parent, label, initial, cb)
    local row = Instance.new("Frame")
    row.Size                   = UDim2.new(1, -20, 0, 34)
    row.BackgroundTransparency = 1
    row.Parent                 = parent

    local lbl = Instance.new("TextLabel")
    lbl.Size                   = UDim2.new(1, -60, 1, 0)
    lbl.Position               = UDim2.new(0, 10, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text                   = label
    lbl.TextColor3             = Theme.text
    lbl.Font                   = Enum.Font.Gotham
    lbl.TextSize               = 13
    lbl.TextXAlignment         = Enum.TextXAlignment.Left
    lbl.Parent                 = row

    local sw = Instance.new("Frame")
    sw.Size             = UDim2.new(0, 42, 0, 22)
    sw.Position         = UDim2.new(1, -52, 0.5, -11)
    sw.BackgroundColor3 = initial and Theme.accent or Theme.panel2
    sw.BorderSizePixel  = 0
    sw.Parent           = row
    Instance.new("UICorner", sw).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame")
    knob.Size             = UDim2.new(0, 18, 0, 18)
    knob.Position         = initial and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9)
    knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    knob.BorderSizePixel  = 0
    knob.Parent           = sw
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local btn = Instance.new("TextButton")
    btn.Size                   = UDim2.new(1, 0, 1, 0)
    btn.BackgroundTransparency = 1
    btn.Text                   = ""
    btn.Active                 = true
    btn.Parent                 = row

    local cur = initial
    btn.MouseButton1Click:Connect(function()
        cur = not cur
        tween(sw, {BackgroundColor3 = cur and Theme.accent or Theme.panel2}, 0.18)
        tween(knob, {Position = cur and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9)}, 0.18)
        cb(cur)
    end)
end

local function makeSlider(parent, label, min, max, initial, cb)
    local row = Instance.new("Frame")
    row.Size                   = UDim2.new(1, -20, 0, 46)
    row.BackgroundTransparency = 1
    row.Parent                 = parent

    local lbl = Instance.new("TextLabel")
    lbl.Size                   = UDim2.new(1, -70, 0, 18)
    lbl.Position               = UDim2.new(0, 10, 0, 4)
    lbl.BackgroundTransparency = 1
    lbl.Text                   = label
    lbl.TextColor3             = Theme.text
    lbl.Font                   = Enum.Font.Gotham
    lbl.TextSize               = 13
    lbl.TextXAlignment         = Enum.TextXAlignment.Left
    lbl.Parent                 = row

    local val = Instance.new("TextLabel")
    val.Size                   = UDim2.new(0, 60, 0, 18)
    val.Position               = UDim2.new(1, -70, 0, 4)
    val.BackgroundTransparency = 1
    val.Text                   = tostring(initial)
    val.TextColor3             = Theme.accent
    val.Font                   = Enum.Font.GothamBold
    val.TextSize               = 12
    val.TextXAlignment         = Enum.TextXAlignment.Right
    val.Parent                 = row

    local barBg = Instance.new("Frame")
    barBg.Size             = UDim2.new(1, -20, 0, 8)
    barBg.Position         = UDim2.new(0, 10, 0, 28)
    barBg.BackgroundColor3 = Theme.panel2
    barBg.BorderSizePixel  = 0
    barBg.Active           = true
    barBg.Parent           = row
    Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)

    local ratio = (initial - min) / (max - min)

    local fill = Instance.new("Frame")
    fill.Size             = UDim2.new(ratio, 0, 1, 0)
    fill.BackgroundColor3 = Theme.accent
    fill.BorderSizePixel  = 0
    fill.Parent           = barBg
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame")
    knob.Size             = UDim2.new(0, 14, 0, 14)
    knob.Position         = UDim2.new(ratio, -7, 0.5, -7)
    knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    knob.BorderSizePixel  = 0
    knob.Parent           = barBg
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local hit = Instance.new("TextButton")
    hit.Size                   = UDim2.new(1, 0, 1, 0)
    hit.BackgroundTransparency = 1
    hit.Text                   = ""
    hit.Active                 = true
    hit.Parent                 = row

    local dragging = false
    local function setVal(x)
        local rel = math.clamp((x - barBg.AbsolutePosition.X

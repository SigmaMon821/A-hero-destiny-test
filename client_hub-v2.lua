--=========================================================
--  OLLIE'S BENCH v3.4  •  AIMBOT + ESP
--  Always-on aimbot • Sticky target • Range 1-30m
--  FOV offset fix • Mobile + PC
--=========================================================

local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local Workspace    = game:GetService("Workspace")
local CoreGui      = game:GetService("CoreGui")
local UIS          = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Camera       = Workspace.CurrentCamera
local LP           = Players.LocalPlayer

local VERSION = "v3.4"

--=========================  THEME  =========================
local T = {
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

--=========================  CONFIG  =========================
local C = {
    Aim = {
        Enabled     = false,
        FOV         = 150,
        Smooth      = 0.12,
        LockHead    = true,
        TeamCheck   = true,
        VisibleOnly = false,
        Predict     = 0.18,
        ShowFOV     = true,
        ShowRing    = true,
        MinRange    = 3,
        MaxRange    = 100,
    },
    ESP = {
        Enabled  = true,
        Box      = true,
        BoxFill  = false,
        Name     = true,
        Distance = true,
        Health   = true,
        Tracer   = false,
        Skeleton = false,
        HeadDot  = false,
        Weapon   = false,
    },
    Misc = {
        AntiAFK = true,
        FPS     = true,
        OffX    = 0,
        OffY    = 0,
    },
}

local S = {
    sticky  = nil,
    fps     = 0,
    frames  = 0,
    lastFPS = 0,
}

--=========================  UTILS  =========================
local function tween(o, p, t, e)
    TweenService:Create(o, TweenInfo.new(t or 0.18, e or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), p):Play()
end

local function safeParent(o)
    if not pcall(function() o.Parent = CoreGui end) then
        pcall(function() o.Parent = LP:WaitForChild("PlayerGui") end)
    end
end

local function getCenter()
    return Vector2.new(
        Camera.ViewportSize.X / 2 + C.Misc.OffX,
        Camera.ViewportSize.Y / 2 + C.Misc.OffY
    )
end

--=========================  DRAWING  =========================
local FOVC = Drawing.new("Circle")
FOVC.Thickness = 1.5
FOVC.NumSides  = 72
FOVC.Color     = T.accent
FOVC.Filled    = false
FOVC.Visible   = false

local Ring = Drawing.new("Circle")
Ring.Thickness = 2
Ring.NumSides  = 48
Ring.Color     = T.success
Ring.Filled    = false
Ring.Visible   = false

--=========================  ESP  =========================
local ESP = {}

local SKEL_R15 = {
    {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
}
local SKEL_R6 = {
    {"Head","Torso"},
    {"Torso","Left Arm"},{"Torso","Right Arm"},
    {"Torso","Left Leg"},{"Torso","Right Leg"},
}

local function newESP()
    local e = {
        box     = Drawing.new("Square"),
        boxFill = Drawing.new("Square"),
        name    = Drawing.new("Text"),
        dist    = Drawing.new("Text"),
        weapon  = Drawing.new("Text"),
        hpBar   = Drawing.new("Square"),
        hpFill  = Drawing.new("Square"),
        hpText  = Drawing.new("Text"),
        tracer  = Drawing.new("Line"),
        headDot = Drawing.new("Circle"),
        skel    = {},
    }
    for i = 1, 14 do
        local l = Drawing.new("Line")
        l.Thickness = 1
        l.Color     = Color3.fromRGB(255,255,255)
        l.Visible   = false
        e.skel[i] = l
    end
    e.box.Thickness = 1.5
    e.box.Color     = Color3.fromRGB(255,255,255)
    e.box.Filled    = false

    e.boxFill.Color  = T.accent
    e.boxFill.Filled = true

    e.name.Size    = 14
    e.name.Center  = true
    e.name.Outline = true
    e.name.Color   = Color3.fromRGB(255,255,255)
    e.name.Font    = 2

    e.dist.Size    = 12
    e.dist.Center  = true
    e.dist.Outline = true
    e.dist.Color   = Color3.fromRGB(200,200,220)
    e.dist.Font    = 2

    e.weapon.Size    = 11
    e.weapon.Center  = true
    e.weapon.Outline = true
    e.weapon.Color   = Color3.fromRGB(255,200,100)
    e.weapon.Font    = 2

    e.hpBar.Thickness = 1
    e.hpBar.Color     = Color3.fromRGB(0,0,0)
    e.hpBar.Filled    = true

    e.hpFill.Thickness = 1
    e.hpFill.Color     = Color3.fromRGB(0,255,0)
    e.hpFill.Filled    = true

    e.hpText.Size    = 11
    e.hpText.Center  = true
    e.hpText.Outline = true
    e.hpText.Color   = Color3.fromRGB(255,255,255)
    e.hpText.Font    = 2

    e.tracer.Thickness = 1
    e.tracer.Color     = T.accent

    e.headDot.Radius    = 3
    e.headDot.NumSides  = 16
    e.headDot.Filled    = true
    e.headDot.Color     = Color3.fromRGB(255,80,80)
    e.headDot.Thickness = 1

    return e
end

local function hideESP(e)
    e.box.Visible     = false
    e.boxFill.Visible = false
    e.name.Visible    = false
    e.dist.Visible    = false
    e.weapon.Visible  = false
    e.hpBar.Visible   = false
    e.hpFill.Visible  = false
    e.hpText.Visible  = false
    e.tracer.Visible  = false
    e.headDot.Visible = false
    for i = 1, 14 do e.skel[i].Visible = false end
end

local function updateESP()
    for _, p in ipairs(Players:GetPlayers()) do
        if p == LP then continue end

        local e = ESP[p]
        if not e then
            e = newESP()
            ESP[p] = e
        end

        if not C.ESP.Enabled then hideESP(e); continue end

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

        -- Box
        if C.ESP.Box then
            e.box.Visible  = true
            e.box.Size     = Vector2.new(w, h)
            e.box.Position = Vector2.new(top.X - w/2, top.Y)
        else
            e.box.Visible = false
        end

        if C.ESP.BoxFill then
            e.boxFill.Visible      = true
            e.boxFill.Size         = Vector2.new(w, h)
            e.boxFill.Position     = Vector2.new(top.X - w/2, top.Y)
            e.boxFill.Transparency = 0.85
        else
            e.boxFill.Visible = false
        end

        -- Name
        if C.ESP.Name then
            e.name.Visible  = true
            e.name.Text     = p.DisplayName
            e.name.Position = Vector2.new(top.X, top.Y - 17)
        else
            e.name.Visible = false
        end

        -- Distance
        if C.ESP.Distance then
            local d = (Camera.CFrame.Position - hrp.Position).Magnitude
            e.dist.Visible  = true
            e.dist.Text     = string.format("[%d]", math.floor(d))
            e.dist.Position = Vector2.new(top.X, bot.Y + 2)
        else
            e.dist.Visible = false
        end

        -- Health
        if C.ESP.Health then
            local pct = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
            e.hpBar.Visible  = true
            e.hpBar.Size     = Vector2.new(3, h)
            e.hpBar.Position = Vector2.new(top.X - w/2 - 6, top.Y)

            e.hpFill.Visible  = true
            e.hpFill.Size     = Vector2.new(3, h * pct)
            e.hpFill.Position = Vector2.new(top.X - w/2 - 6, top.Y + h * (1 - pct))
            e.hpFill.Color    = Color3.fromRGB(
                math.floor(255 * (1 - pct)),
                math.floor(255 * pct),
                40
            )

            e.hpText.Visible  = true
            e.hpText.Text     = tostring(math.floor(hum.Health))
            e.hpText.Position = Vector2.new(top.X - w/2 - 18, top.Y + h/2 - 6)
        else
            e.hpBar.Visible  = false
            e.hpFill.Visible = false
            e.hpText.Visible = false
        end

        -- Tracer
        if C.ESP.Tracer then
            local vp = Camera.ViewportSize
            e.tracer.Visible = true
            e.tracer.From    = Vector2.new(vp.X/2, vp.Y)
            e.tracer.To      = Vector2.new(top.X, top.Y)
        else
            e.tracer.Visible = false
        end

        -- Head dot
        if C.ESP.HeadDot then
            e.headDot.Visible = true
            e.headDot.Center  = Vector2.new(topV.X, topV.Y)
        else
            e.headDot.Visible = false
        end

        -- Weapon
        if C.ESP.Weapon then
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

        -- Skeleton
        if C.ESP.Skeleton then
            local rig = hum.RigType == Enum.HumanoidRigType.R15 and SKEL_R15 or SKEL_R6
            for i = 1, 14 do e.skel[i].Visible = false end
            for i, pair in ipairs(rig) do
                local a = char:FindFirstChild(pair[1])
                local b = char:FindFirstChild(pair[2])
                if a and b and e.skel[i] then
                    local aS, aV = Camera:WorldToViewportPoint(a.Position)
                    local bS, bV = Camera:WorldToViewportPoint(b.Position)
                    if aV and bV and aS.Z > 0 and bS.Z > 0 then
                        e.skel[i].Visible = true
                        e.skel[i].From    = Vector2.new(aS.X, aS.Y)
                        e.skel[i].To      = Vector2.new(bS.X, bS.Y)
                    end
                end
            end
        else
            for i = 1, 14 do e.skel[i].Visible = false end
        end
    end
end

--=========================  AIMBOT  =========================
local function isVisible(part, char)
    local o = Camera.CFrame.Position
    local d = part.Position - o
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {LP.Character, char}
    return Workspace:Raycast(o, d, params) == nil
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

    if C.Aim.TeamCheck and t.player.Team == LP.Team then return false end

    local lp = getLPHrp()
    if lp then
        local dist = (lp.Position - hrp.Position).Magnitude
        if dist < C.Aim.MinRange or dist > C.Aim.MaxRange then return false end
    end

    local part = C.Aim.LockHead and head or hrp
    local sp, onScreen = Camera:WorldToViewportPoint(part.Position)
    if not onScreen or sp.Z <= 0 then return false end

    local c = getCenter()
    if (Vector2.new(sp.X, sp.Y) - c).Magnitude > C.Aim.FOV then return false end

    if C.Aim.VisibleOnly and not isVisible(part, char) then return false end

    return true
end

local function getTarget()
    if S.sticky and validateTarget(S.sticky) then
        return S.sticky
    end
    S.sticky = nil

    local c = getCenter()
    local best, bestD = nil, math.huge
    local lp = getLPHrp()

    for _, p in ipairs(Players:GetPlayers()) do
        if p == LP then continue end
        if C.Aim.TeamCheck and p.Team == LP.Team then continue end

        local char = p.Character
        if not char then continue end

        local head = char:FindFirstChild("Head")
        local hrp  = char:FindFirstChild("HumanoidRootPart")
        local hum  = char:FindFirstChildOfClass("Humanoid")
        if not head or not hrp or not hum or hum.Health <= 0 then continue end

        if lp then
            local dist = (lp.Position - hrp.Position).Magnitude
            if dist < C.Aim.MinRange or dist > C.Aim.MaxRange then continue end
        end

        local part = C.Aim.LockHead and head or hrp
        local sp, onScreen = Camera:WorldToViewportPoint(part.Position)
        if not onScreen or sp.Z <= 0 then continue end

        local d = (Vector2.new(sp.X, sp.Y) - c).Magnitude
        if d > C.Aim.FOV then continue end

        if C.Aim.VisibleOnly and not isVisible(part, char) then continue end

        if d < bestD then
            bestD = d
            best  = { player = p, char = char, hum = hum }
        end
    end

    if best then S.sticky = best end
    return best
end

local function aimAt(t)
    if not t or not t.player or not t.player.Character then return end
    local char = t.player.Character
    local part = C.Aim.LockHead
        and char:FindFirstChild("Head")
        or  char:FindFirstChild("HumanoidRootPart")
    if not part then return end

    local pos = part.Position
    if C.Aim.Predict > 0 then
        local vel = part.AssemblyLinearVelocity
        pos = pos + vel * C.Aim.Predict
    end

    local camPos = Camera.CFrame.Position
    local lookAt = CFrame.lookAt(camPos, pos)
    Camera.CFrame = Camera.CFrame:Lerp(lookAt, C.Aim.Smooth)
end

--=========================  ANTI-AFK  =========================
pcall(function()
    local vu = game:GetService("VirtualUser")
    LP.Idled:Connect(function()
        if not C.Misc.AntiAFK then return end
        vu:Button2Down(Vector2.new(0,0), Camera.CFrame)
        task.wait(1)
        vu:Button2Up(Vector2.new(0,0), Camera.CFrame)
    end)
end)

--=========================  UI HELPERS  =========================
local function makeToggle(parent, label, initial, cb)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -20, 0, 34)
    row.BackgroundTransparency = 1
    row.Parent = parent

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 1, 0)
    lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = label
    lbl.TextColor3 = T.text
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 13
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    local sw = Instance.new("Frame")
    sw.Size = UDim2.new(0, 42, 0, 22)
    sw.Position = UDim2.new(1, -52, 0.5, -11)
    sw.BackgroundColor3 = initial and T.accent or T.panel2
    sw.BorderSizePixel = 0
    sw.Parent = row
    Instance.new("UICorner", sw).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 18, 0, 18)
    knob.Position = initial and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9)
    knob.BackgroundColor3 = Color3.fromRGB(255,255,255)
    knob.BorderSizePixel = 0
    knob.Parent = sw
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 1, 0)
    btn.BackgroundTransparency = 1
    btn.Text = ""
    btn.Active = true
    btn.Parent = row

    local cur = initial
    btn.MouseButton1Click:Connect(function()
        cur = not cur
        tween(sw, {BackgroundColor3 = cur and T.accent or T.panel2}, 0.18)
        tween(knob, {Position = cur and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9)}, 0.18)
        cb(cur)
    end)
end

local function makeSlider(parent, label, min, max, initial, cb)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -20, 0, 46)
    row.BackgroundTransparency = 1
    row.Parent = parent

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -70, 0, 18)
    lbl.Position = UDim2.new(0, 10, 0, 4)
    lbl.BackgroundTransparency = 1
    lbl.Text = label
    lbl.TextColor3 = T.text
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 13
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    local val = Instance.new("TextLabel")
    val.Size = UDim2.new(0, 60, 0, 18)
    val.Position = UDim2.new(1, -70, 0, 4)
    val.BackgroundTransparency = 1
    val.Text = tostring(initial)
    val.TextColor3 = T.accent
    val.Font = Enum.Font.GothamBold
    val.TextSize = 12
    val.TextXAlignment = Enum.TextXAlignment.Right
    val.Parent = row

    local barBg = Instance.new("Frame")
    barBg.Size = UDim2.new(1, -20, 0, 8)
    barBg.Position = UDim2.new(0, 10, 0, 28)
    barBg.BackgroundColor3 = T.panel2
    barBg.BorderSizePixel = 0
    barBg.Active = true
    barBg.Parent = row
    Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)

    local ratio = (initial - min) / (max - min)

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(ratio, 0, 1, 0)
    fill.BackgroundColor3 = T.accent
    fill.BorderSizePixel = 0
    fill.Parent = barBg
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 14, 0, 14)
    knob.Position = UDim2.new(ratio, -7, 0.5, -7)
    knob.BackgroundColor3 = Color3.fromRGB(255,255,255)
    knob.BorderSizePixel = 0
    knob.Parent = barBg
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local hit = Instance.new("TextButton")
    hit.Size = UDim2.new(1, 0, 1, 0)
    hit.BackgroundTransparency = 1
    hit.Text = ""
    hit.Active = true
    hit.Parent = row

    local dragging = false
    local function setVal(x)
        local rel = math.clamp((x - barBg.AbsolutePosition.X) / barBg.AbsoluteSize.X, 0, 1)
        local v = min + (max - min) * rel
        if (max - min) > 10 then
            v = math.floor(v + 0.5)
        else
            v = math.floor(v * 100 + 0.5) / 100
        end
        fill.Size = UDim2.new(rel, 0, 1, 0)
        knob.Position = UDim2.new(rel, -7, 0.5, -7)
        val.Text = tostring(v)
        cb(v)
    end

    hit.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            setVal(i.Position.X)
        end
    end)
    UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
        or i.UserInputType == Enum.UserInputType.Touch) then
            setVal(i.Position.X)
        end
    end)
    UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
end

local function makeSection(parent, label)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -20, 0, 22)
    row.BackgroundTransparency = 1
    row.Parent = parent

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -20, 1, 0)
    lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = string.upper(label)
    lbl.TextColor3 = T.sub
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 11
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    local line = Instance.new("Frame")
    line.Size = UDim2.new(1, -20, 0, 1)
    line.Position = UDim2.new(0, 10, 1, -2)
    line.BackgroundColor3 = T.border
    line.BorderSizePixel = 0
    line.Parent = row
end

local function makeSpacer(parent, height)
    local s = Instance.new("Frame")
    s.Size = UDim2.new(1, 0, 0, height or 6)
    s.BackgroundTransparency = 1
    s.Parent = parent
end

--=========================  BUILD UI  =========================
local function buildUI()
    local sg = Instance.new("ScreenGui")
    sg.Name = "OllieBench"
    sg.ResetOnSpawn = false
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    sg.IgnoreGuiInset = true
    safeParent(sg)

    local main = Instance.new("Frame")
    main.Size = UDim2.new(0, 340, 0, 460)
    main.Position = UDim2.new(0.5, -170, 0.5, -230)
    main.BackgroundColor3 = T.bg
    main.BorderSizePixel = 0
    main.Active = true
    main.Parent = sg
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 12)

    local stroke = Instance.new("UIStroke")
    stroke.Color = T.border
    stroke.Thickness = 1
    stroke.Parent = main

    -- Header
    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 40)
    header.BackgroundColor3 = T.panel
    header.BorderSizePixel = 0
    header.Active = true
    header.Parent = main
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 12)

    local hFix = Instance.new("Frame")
    hFix.Size = UDim2.new(1, 0, 0, 12)
    hFix.Position = UDim2.new(0, 0, 1, -12)
    hFix.BackgroundColor3 = T.panel
    hFix.BorderSizePixel = 0
    hFix.Parent = header

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -120, 1, 0)
    title.Position = UDim2.new(0, 14, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = "OLLIE'S BENCH " .. VERSION
    title.TextColor3 = T.text
    title.Font = Enum.Font.GothamBold
    title.TextSize = 13
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header

    local fpsLbl = Instance.new("TextLabel")
    fpsLbl.Size = UDim2.new(0, 80, 1, 0)
    fpsLbl.Position = UDim2.new(1, -110, 0, 0)
    fpsLbl.BackgroundTransparency = 1
    fpsLbl.Text = "60 FPS"
    fpsLbl.TextColor3 = T.sub
    fpsLbl.Font = Enum.Font.Gotham
    fpsLbl.TextSize = 11
    fpsLbl.TextXAlignment = Enum.TextXAlignment.Right
    fpsLbl.Parent = header

    local close = Instance.new("TextButton")
    close.Size = UDim2.new(0, 28, 0, 28)
    close.Position = UDim2.new(1, -34, 0.5, -14)
    close.BackgroundColor3 = T.danger
    close.BorderSizePixel = 0
    close.Text = "x"
    close.TextColor3 = Color3.fromRGB(255,255,255)
    close.Font = Enum.Font.GothamBold
    close.TextSize = 14
    close.Active = true
    close.Parent = header
    Instance.new("UICorner", close).CornerRadius = UDim.new(0, 6)
    close.MouseButton1Click:Connect(function() sg.Enabled = false end)

    -- Drag
    local drag, dragStart, startPos = false, nil, nil
    header.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
        or i.UserInputType == Enum.UserInputType.Touch then
            drag = true
            dragStart = i.Position
            startPos  = main.Position
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then drag = false end
            end)
        end
    end)
    UIS.InputChanged:Connect(function(i)
        if drag and (i.UserInputType == Enum.UserInputType.MouseMovement
        or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - dragStart
            main.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + d.X,
                startPos.Y.Scale, startPos.Y.Offset + d.Y
            )
        end
    end)

    -- Tab bar
    local tabBar = Instance.new("Frame")
    tabBar.Size = UDim2.new(1, 0, 0, 36)
    tabBar.Position = UDim2.new(0, 0, 0, 40)
    tabBar.BackgroundColor3 = T.panel
    tabBar.BorderSizePixel = 0
    tabBar.Parent = main

    local tabs = {"aimbot","esp","misc"}
    local pages = {}

    local tabLayout = Instance.new("UIListLayout")
    tabLayout.FillDirection = Enum.FillDirection.Horizontal
    tabLayout.Padding = UDim.new(0, 2)
    tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
    tabLayout.Parent = tabBar

    local indicator = Instance.new("Frame")
    indicator.Size = UDim2.new(0, 90, 0, 2)
    indicator.BackgroundColor3 = T.accent
    indicator.BorderSizePixel = 0
    indicator.Position = UDim2.new(0, 10, 1, -2)
    indicator.Parent = tabBar
    Instance.new("UICorner", indicator).CornerRadius = UDim.new(1, 0)

    local tabButtons = {}
    for i, name in ipairs(tabs) do
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1/#tabs, -4, 1, 0)
        btn.BackgroundTransparency = 1
        btn.Text = string.upper(name)
        btn.TextColor3 = name == "aimbot" and T.accent or T.sub
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 11
        btn.Active = true
        btn.LayoutOrder = i
        btn.Parent = tabBar
        tabButtons[name] = btn

        btn.MouseButton1Click:Connect(function()
            for tName, tb in pairs(tabButtons) do
                tb.TextColor3 = tName == name and T.accent or T.sub
                if pages[tName] then pages[tName].Visible = false end
            end
            if pages[name] then pages[name].Visible = true end
            local newX = btn.AbsolutePosition.X - tabBar.AbsolutePosition.X
            tween(indicator, {Position = UDim2.new(0, newX + btn.AbsoluteSize.X/2 - 45, 1, -2)}, 0.22)
        end)
    end

    -- Content area
    local content = Instance.new("Frame")
    content.Size = UDim2.new(1, 0, 1, -76)
    content.Position = UDim2.new(0, 0, 0, 76)
    content.BackgroundColor3 = T.bg
    content.BorderSizePixel = 0
    content.Parent = main
    Instance.new("UICorner", content).CornerRadius = UDim.new(0, 12)

    local function newPage(name)
        local page = Instance.new("ScrollingFrame")
        page.Size = UDim2.new(1, 0, 1, 0)
        page.BackgroundTransparency = 1
        page.BorderSizePixel = 0
        page.ScrollBarThickness = 3
        page.ScrollBarImageColor3 = T.accent
        page.CanvasSize = UDim2.new(0, 0, 0, 0)
        page.AutomaticCanvasSize = Enum.AutomaticSize.Y
        page.Visible = (name == "aimbot")
        page.Parent = content

        local layout = Instance.new("UIListLayout")
        layout.Padding = UDim.new(0, 4)
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.Parent = page

        local pad = Instance.new("UIPadding")
        pad.PaddingTop = UDim.new(0, 8)
        pad.PaddingBottom = UDim.new(0, 8)
        pad.PaddingLeft = UDim.new(0, 6)
        pad.PaddingRight = UDim.new(0, 6)
        pad.Parent = page

        pages[name] = page
        return page
    end

    -- AIMBOT PAGE
    local aimPage = newPage("aimbot")
    makeSection(aimPage, "Aimbot")
    makeToggle(aimPage, "Enable Aimbot (Always On)", C.Aim.Enabled, function(v) C.Aim.Enabled = v end)
    makeSlider(aimPage, "FOV", 50, 500, C.Aim.FOV, function(v) C.Aim.FOV = v end)
    makeSlider(aimPage, "Smoothness", 0.02, 0.5, C.Aim.Smooth, function(v) C.Aim.Smooth = v end)
    makeSlider(aimPage, "Prediction", 0, 0.4, C.Aim.Predict, function(v) C.Aim.Predict = v end)
    makeSpacer(aimPage, 4)
    makeSection(aimPage, "Range (studs)")
    makeSlider(aimPage, "Min Range", 0, 50, C.Aim.MinRange, function(v) C.Aim.MinRange = v end)
    makeSlider(aimPage, "Max Range", 10, 300, C.Aim.MaxRange, function(v) C.Aim.MaxRange = v end)
    makeSpacer(aimPage, 4)
    makeSection(aimPage, "Target")
    makeToggle(aimPage, "Lock Head", C.Aim.LockHead, function(v) C.Aim.LockHead = v end)
    makeToggle(aimPage, "Team Check", C.Aim.TeamCheck, function(v) C.Aim.TeamCheck = v end)
    makeToggle(aimPage, "Visible Only", C.Aim.VisibleOnly, function(v) C.Aim.VisibleOnly = v end)
    makeToggle(aimPage, "Show FOV Circle", C.Aim.ShowFOV, function(v) C.Aim.ShowFOV = v end)
    makeToggle(aimPage, "Show Target Ring", C.Aim.ShowRing, function(v) C.Aim.ShowRing = v end)
    makeSpacer(aimPage, 4)
    makeSection(aimPage, "FOV Offset (fix circle center)")
    makeSlider(aimPage, "Offset X", -100, 100, C.Misc.OffX, function(v) C.Misc.OffX = v end)
    makeSlider(aimPage, "Offset Y", -100, 100, C.Misc.OffY, function(v) C.Misc.OffY = v end)

    -- ESP PAGE
    local espPage = newPage("esp")
    makeSection(espPage, "ESP")
    makeToggle(espPage, "Enable ESP", C.ESP.Enabled, function(v) C.ESP.Enabled = v end)
    makeToggle(espPage, "Box", C.ESP.Box, function(v) C.ESP.Box = v end)
    makeToggle(espPage, "Box Filled", C.ESP.BoxFill, function(v) C.ESP.BoxFill = v end)
    makeToggle(espPage, "Name", C.ESP.Name, function(v) C.ESP.Name = v end)
    makeToggle(espPage, "Distance", C.ESP.Distance, function(v) C.ESP.Distance = v end)
    makeToggle(espPage, "Health Bar", C.ESP.Health, function(v) C.ESP.Health = v end)
    makeToggle(espPage, "Tracer", C.ESP.Tracer, function(v) C.ESP.Tracer = v end)
    makeToggle(espPage, "Skeleton", C.ESP.Skeleton, function(v) C.ESP.Skeleton = v end)
    makeToggle(espPage, "Head Dot", C.ESP.HeadDot, function(v) C.ESP.HeadDot = v end)
    makeToggle(espPage, "Weapon", C.ESP.Weapon, function(v) C.ESP.Weapon = v end)

    -- MISC PAGE
    local miscPage = newPage("misc")
    makeSection(miscPage, "Misc")
    makeToggle(miscPage, "Anti-AFK", C.Misc.AntiAFK, function(v) C.Misc.AntiAFK = v end)
    makeToggle(miscPage, "FPS Counter", C.Misc.FPS, function(v) C.Misc.FPS = v end)
    makeSpacer(miscPage, 8)
    makeSection(miscPage, "About")
    local about = Instance.new("TextLabel")
    about.Size = UDim2.new(1, -20, 0, 70)
    about.BackgroundTransparency = 1
    about.Text = "Ollie's Bench " .. VERSION .. "\nAimbot + ESP\nAlways-on aimbot / Range lock / Sticky target\nMobile + PC"
    about.TextColor3 = T.sub
    about.Font = Enum.Font.Gotham
    about.TextSize = 11
    about.TextWrapped = true
    about.TextXAlignment = Enum.TextXAlignment.Left
    about.TextYAlignment = Enum.TextYAlignment.Top
    about.Parent = miscPage

    return sg, fpsLbl
end

--=========================  BOOT  =========================
local sg, fpsLbl = buildUI()

--=========================  MAIN LOOP  =========================
RunService.RenderStepped:Connect(function(dt)
    -- FPS
    S.frames = S.frames + 1
    S.lastFPS = S.lastFPS + dt
    if S.lastFPS >= 1 then
        S.fps = math.floor(S.frames / S.lastFPS + 0.5)
        S.frames = 0
        S.lastFPS = 0
        if fpsLbl then
            if C.Misc.FPS then
                fpsLbl.Text = S.fps .. " FPS"
            else
                fpsLbl.Text = ""
            end
        end
    end

    -- FOV circle
    FOVC.Visible  = C.Aim.Enabled and C.Aim.ShowFOV
    FOVC.Position = getCenter()
    FOVC.Radius   = C.Aim.FOV
    local pulse = 1 + math.sin(tick() * 3) * 0.03
    FOVC.Thickness = 1.5 * pulse

    -- ESP
    updateESP()

    -- Aimbot (always-on when enabled)
    local target = nil
    if C.Aim.Enabled then
        target = getTarget()
        if target then
            aimAt(target)
        else
            S.sticky = nil
        end
    end

    -- Target ring
    if target and C.Aim.ShowRing then
        local char = target.player.Character
        local head = char and char:FindFirstChild("Head")
        if head then
            local sp, onScreen = Camera:WorldToViewportPoint(head.Position)
            if onScreen and sp.Z > 0 then
                Ring.Visible = true
                Ring.Center  = Vector2.new(sp.X, sp.Y)
                Ring.Radius  = 18 + math.sin(tick() * 6) * 3
            else
                Ring.Visible = false
            end
        else
            Ring.Visible = false
        end
    else
        Ring.Visible = false
    end
end)

-- Cleanup
Players.PlayerRemoving:Connect(function(p)
    local e = ESP[p]
    if e then
        for _, d in pairs(e) do
            if typeof(d) == "table" then
                for _, d2 in ipairs(d) do pcall(function() d2:Remove() end) end
            else
                pcall(function() d:Remove() end)
            end
        end
        ESP[p] = nil
    end
end)

print("[Ollie's Bench " .. VERSION .. "] loaded OK")

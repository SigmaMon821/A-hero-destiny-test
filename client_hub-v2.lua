if getgenv().OllieBenchUnload then
    pcall(getgenv().OllieBenchUnload)
end

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local Workspace        = game:GetService("Workspace")
local CoreGui          = game:GetService("CoreGui")
local UIS              = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local VirtualUser      = game:GetService("VirtualUser")

local LP               = Players.LocalPlayer
local VERSION          = "v4.0-pro"
local CONNECTIONS      = {}
local DRAWINGS         = {}
local HOOK_RESTORES    = {}
local UNLOADED         = false

local function trackConn(conn)
    table.insert(CONNECTIONS, conn)
    return conn
end

local function trackDrawing(kind)
    local obj = Drawing.new(kind)
    table.insert(DRAWINGS, obj)
    return obj
end

local function getCamera()
    return Workspace.CurrentCamera
end

local T = {
    bg      = Color3.fromRGB(11, 12, 18),
    panel   = Color3.fromRGB(17, 19, 28),
    panel2  = Color3.fromRGB(25, 28, 40),
    accent  = Color3.fromRGB(99, 179, 255),
    accent2 = Color3.fromRGB(154, 117, 255),
    text    = Color3.fromRGB(238, 241, 250),
    sub     = Color3.fromRGB(134, 142, 166),
    success = Color3.fromRGB(52, 211, 153),
    danger  = Color3.fromRGB(248, 113, 113),
    border  = Color3.fromRGB(38, 43, 62),
}

getgenv().OllieConfig = getgenv().OllieConfig or {
    Aim = {
        Enabled       = false,
        ShiftLockOnly = true,
        FOV           = 140,
        Smooth        = 0.16,
        LockHead      = true,
        TeamCheck     = true,
        VisibleOnly   = false,
        Predict       = 0.14,
        ShowFOV       = true,
        ShowRing      = true,
        MinRange      = 0,
        MaxRange      = 250,
        DistanceBias  = 0.35, -- 0 = fov only, higher = strongly favor closer 3d targets
        StickyGrace   = 0.18, -- seconds before allowing switch if a much closer target appears
    },
    Silent = {
        Enabled     = false,
        FOV         = 140,
        HitChance   = 100,
        LockHead    = true,
        TeamCheck   = true,
        VisibleOnly = false,
        Predict     = 0.12,
        ShowFOV     = true,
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

local C = getgenv().OllieConfig

local S = {
    sticky      = nil,
    stickyAt    = 0,
    currentAim  = nil,
    currentSil  = nil,
    fps         = 60,
    frames      = 0,
    lastFPS     = 0,
    shiftLocked = false,
}

local function tween(o, p, t, e)
    local tw = TweenService:Create(o, TweenInfo.new(t or 0.16, e or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), p)
    tw:Play()
    return tw
end

local function safeParent(o)
    if not pcall(function() o.Parent = CoreGui end) then
        pcall(function() o.Parent = LP:WaitForChild("PlayerGui") end)
    end
end

local function isShiftLockActive()
    local cam = getCamera()
    if not cam then return false end
    local lockedMouse = (UIS.MouseBehavior == Enum.MouseBehavior.LockCenter)
    local thirdPerson = (cam.CameraType == Enum.CameraType.Custom)
    local distOk = (cam.CFrame.Position - cam.Focus.Position).Magnitude > 1.25
    return lockedMouse and thirdPerson and distOk
end

local function getCenter()
    local cam = getCamera()
    if not cam then return Vector2.new(0, 0) end
    if isShiftLockActive() then
        local vp = cam.ViewportSize
        return Vector2.new(vp.X * 0.5 + C.Misc.OffX, vp.Y * 0.56 + C.Misc.OffY)
    end
    local mousePos = UIS:GetMouseLocation()
    return Vector2.new(mousePos.X + C.Misc.OffX, mousePos.Y + C.Misc.OffY)
end

local function getAimCenter()
    local cam = getCamera()
    if not cam then return Vector2.new(0, 0) end
    local vp = cam.ViewportSize
    return Vector2.new(vp.X * 0.5 + C.Misc.OffX, vp.Y * 0.5 + C.Misc.OffY)
end

--=========================  DRAWING  =========================
local AimFOV = trackDrawing("Circle")
AimFOV.Thickness = 1.5
AimFOV.NumSides  = 72
AimFOV.Color     = T.accent
AimFOV.Filled    = false
AimFOV.Visible   = false

local SilFOV = trackDrawing("Circle")
SilFOV.Thickness = 1.2
SilFOV.NumSides  = 72
SilFOV.Color     = T.accent2
SilFOV.Filled    = false
SilFOV.Visible   = false

local Ring = trackDrawing("Circle")
Ring.Thickness = 2
Ring.NumSides  = 48
Ring.Color     = T.success
Ring.Filled    = false
Ring.Visible   = false

--=========================  ESP (3D CORNER PROJECTED)  =========================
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
        box     = trackDrawing("Square"),
        boxFill = trackDrawing("Square"),
        name    = trackDrawing("Text"),
        dist    = trackDrawing("Text"),
        weapon  = trackDrawing("Text"),
        hpBar   = trackDrawing("Square"),
        hpFill  = trackDrawing("Square"),
        hpText  = trackDrawing("Text"),
        tracer  = trackDrawing("Line"),
        headDot = trackDrawing("Circle"),
        skel    = {},
    }
    for i = 1, 14 do
        local l = trackDrawing("Line")
        l.Thickness = 1.2
        l.Color     = Color3.fromRGB(238, 241, 250)
        l.Visible   = false
        e.skel[i] = l
    end
    e.box.Thickness = 1.5
    e.box.Color     = Color3.fromRGB(255, 255, 255)
    e.box.Filled    = false

    e.boxFill.Color  = T.accent
    e.boxFill.Filled = true

    e.name.Size    = 13
    e.name.Center  = true
    e.name.Outline = true
    e.name.Color   = Color3.fromRGB(255, 255, 255)
    e.name.Font    = 2

    e.dist.Size    = 11
    e.dist.Center  = true
    e.dist.Outline = true
    e.dist.Color   = Color3.fromRGB(190, 200, 225)
    e.dist.Font    = 2

    e.weapon.Size    = 11
    e.weapon.Center  = true
    e.weapon.Outline = true
    e.weapon.Color   = Color3.fromRGB(251, 191, 36)
    e.weapon.Font    = 2

    e.hpBar.Thickness = 1
    e.hpBar.Color     = Color3.fromRGB(0, 0, 0)
    e.hpBar.Filled    = true

    e.hpFill.Thickness = 1
    e.hpFill.Color     = Color3.fromRGB(52, 211, 153)
    e.hpFill.Filled    = true

    e.hpText.Size    = 10
    e.hpText.Center  = true
    e.hpText.Outline = true
    e.hpText.Color   = Color3.fromRGB(255, 255, 255)
    e.hpText.Font    = 2

    e.tracer.Thickness = 1
    e.tracer.Color     = T.accent

    e.headDot.Radius    = 3.5
    e.headDot.NumSides  = 16
    e.headDot.Filled    = true
    e.headDot.Color     = Color3.fromRGB(248, 113, 113)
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

local function getCharacterBounds(char, hrp, head, hum, cam)
    local cf, size = char:GetBoundingBox()
    if size.Magnitude < 0.5 or size.Magnitude > 30 then
        local height = (hum.RigType == Enum.HumanoidRigType.R6) and 5.2 or 5.8
        cf = hrp.CFrame
        size = Vector3.new(3.4, height, 2.0)
    end

    local hx, hy, hz = size.X * 0.5, size.Y * 0.5, size.Z * 0.5
    local corners = {
        cf * Vector3.new(-hx, -hy, -hz), cf * Vector3.new(hx, -hy, -hz),
        cf * Vector3.new(-hx,  hy, -hz), cf * Vector3.new(hx,  hy, -hz),
        cf * Vector3.new(-hx, -hy,  hz), cf * Vector3.new(hx, -hy,  hz),
        cf * Vector3.new(-hx,  hy,  hz), cf * Vector3.new(hx,  hy,  hz),
    }

    local minX, minY = math.huge, math.huge
    local maxX, maxY = -math.huge, -math.huge
    local anyBehind = false

    for i = 1, 8 do
        local sp, onScreen = cam:WorldToViewportPoint(corners[i])
        if sp.Z <= 0 then
            anyBehind = true
            break
        end
        if onScreen or (sp.X > -500 and sp.X < cam.ViewportSize.X + 500) then
            if sp.X < minX then minX = sp.X end
            if sp.Y < minY then minY = sp.Y end
            if sp.X > maxX then maxX = sp.X end
            if sp.Y > maxY then maxY = sp.Y end
        end
    end

    if anyBehind or minX == math.huge then
        local headTop, ok1 = cam:WorldToViewportPoint(head.Position + Vector3.new(0, head.Size.Y * 0.65, 0))
        local footBot, ok2 = cam:WorldToViewportPoint(hrp.Position - Vector3.new(0, 3.0, 0))
        if not ok1 or not ok2 or headTop.Z <= 0 or footBot.Z <= 0 then
            return nil
        end
        local h = math.max(12, footBot.Y - headTop.Y)
        local w = h * 0.55
        return headTop.X - w * 0.5, headTop.Y, headTop.X + w * 0.5, footBot.Y
    end

    local vp = cam.ViewportSize
    minX = math.clamp(minX, -200, vp.X + 200)
    maxX = math.clamp(maxX, -200, vp.X + 200)
    minY = math.clamp(minY, -200, vp.Y + 200)
    maxY = math.clamp(maxY, -200, vp.Y + 200)
    if (maxY - minY) < 8 or (maxX - minX) < 4 then return nil end
    return minX, minY, maxX, maxY
end

local function updateESP()
    local cam = getCamera()
    if not cam then return end

    for _, p in ipairs(Players:GetPlayers()) do
        if p == LP then continue end
        local e = ESP[p]
        if not e then e = newESP(); ESP[p] = e end

        if not C.ESP.Enabled then hideESP(e); continue end

        local char = p.Character
        local hrp  = char and char:FindFirstChild("HumanoidRootPart")
        local head = char and char:FindFirstChild("Head")
        local hum  = char and char:FindFirstChildOfClass("Humanoid")
        if not char or not hrp or not head or not hum or hum.Health <= 0 then
            hideESP(e); continue
        end

        local left, top, right, bottom = getCharacterBounds(char, hrp, head, hum, cam)
        if not left then hideESP(e); continue end

        local w = right - left
        local h = bottom - top
        local cx = (left + right) * 0.5
        local friendly = (LP.Team ~= nil and p.Team == LP.Team)
        local boxColor = friendly and T.success or Color3.fromRGB(255, 255, 255)

        if C.ESP.Box then
            e.box.Visible  = true
            e.box.Color    = boxColor
            e.box.Size     = Vector2.new(w, h)
            e.box.Position = Vector2.new(left, top)
        else
            e.box.Visible = false
        end

        if C.ESP.BoxFill then
            e.boxFill.Visible      = true
            e.boxFill.Color        = friendly and T.success or T.accent
            e.boxFill.Size         = Vector2.new(w, h)
            e.boxFill.Position     = Vector2.new(left, top)
            e.boxFill.Transparency = 0.86
        else
            e.boxFill.Visible = false
        end

        if C.ESP.Name then
            e.name.Visible  = true
            e.name.Text     = p.DisplayName
            e.name.Position = Vector2.new(cx, top - 16)
        else
            e.name.Visible = false
        end

        if C.ESP.Distance then
            local d = (cam.CFrame.Position - hrp.Position).Magnitude
            e.dist.Visible  = true
            e.dist.Text     = string.format("[%d]", math.floor(d))
            e.dist.Position = Vector2.new(cx, bottom + 2)
        else
            e.dist.Visible = false
        end

        if C.ESP.Health then
            local pct = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
            e.hpBar.Visible  = true
            e.hpBar.Size     = Vector2.new(3, h)
            e.hpBar.Position = Vector2.new(left - 6, top)

            e.hpFill.Visible  = true
            e.hpFill.Size     = Vector2.new(3, h * pct)
            e.hpFill.Position = Vector2.new(left - 6, top + h * (1 - pct))
            e.hpFill.Color    = Color3.fromRGB(math.floor(255 * (1 - pct)), math.floor(255 * pct), 60)

            e.hpText.Visible  = true
            e.hpText.Text     = tostring(math.floor(hum.Health))
            e.hpText.Position = Vector2.new(left - 19, top + h * 0.5 - 6)
        else
            e.hpBar.Visible  = false
            e.hpFill.Visible = false
            e.hpText.Visible = false
        end

        if C.ESP.Tracer then
            local vp = cam.ViewportSize
            e.tracer.Visible = true
            e.tracer.Color   = boxColor
            e.tracer.From    = Vector2.new(vp.X * 0.5, vp.Y)
            e.tracer.To      = Vector2.new(cx, bottom)
        else
            e.tracer.Visible = false
        end

        if C.ESP.HeadDot then
            local hs, hOk = cam:WorldToViewportPoint(head.Position)
            if hOk and hs.Z > 0 then
                e.headDot.Visible = true
                e.headDot.Center  = Vector2.new(hs.X, hs.Y)
            else
                e.headDot.Visible = false
            end
        else
            e.headDot.Visible = false
        end

        if C.ESP.Weapon then
            local tool = char:FindFirstChildOfClass("Tool")
            if tool then
                e.weapon.Visible  = true
                e.weapon.Text     = tool.Name
                e.weapon.Position = Vector2.new(cx, bottom + 15)
            else
                e.weapon.Visible = false
            end
        else
            e.weapon.Visible = false
        end

        if C.ESP.Skeleton then
            local rig = (hum.RigType == Enum.HumanoidRigType.R15) and SKEL_R15 or SKEL_R6
            for i = 1, 14 do e.skel[i].Visible = false end
            for i, pair in ipairs(rig) do
                local a = char:FindFirstChild(pair[1])
                local b = char:FindFirstChild(pair[2])
                if a and b and e.skel[i] then
                    local aS, aV = cam:WorldToViewportPoint(a.Position)
                    local bS, bV = cam:WorldToViewportPoint(b.Position)
                    if aV and bV and aS.Z > 0 and bS.Z > 0 then
                        e.skel[i].Visible = true
                        e.skel[i].Color   = boxColor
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

--=========================  TARGETING (WEIGHTED CLOSEST)  =========================
local function isVisible(part, char, cam)
    local o = cam.CFrame.Position
    local d = part.Position - o
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {LP.Character, char, cam}
    local hit = Workspace:Raycast(o, d, params)
    return hit == nil or hit.Instance:IsDescendantOf(char)
end

local function getLPHrp()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function scoreCandidate(p, cfg, center, cam, lpHrp)
    if p == LP then return nil end
    if cfg.TeamCheck and LP.Team ~= nil and p.Team == LP.Team then return nil end

    local char = p.Character
    local head = char and char:FindFirstChild("Head")
    local hrp  = char and char:FindFirstChild("HumanoidRootPart")
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    if not char or not head or not hrp or not hum or hum.Health <= 0 then return nil end

    local dist3D = (cam.CFrame.Position - hrp.Position).Magnitude
    if lpHrp then
        local bodyDist = (lpHrp.Position - hrp.Position).Magnitude
        if bodyDist < (cfg.MinRange or 0) or bodyDist > (cfg.MaxRange or 9999) then
            return nil
        end
    end

    local part = cfg.LockHead and head or hrp
    local sp, onScreen = cam:WorldToViewportPoint(part.Position)
    if not onScreen or sp.Z <= 0 then return nil end

    local screenDist = (Vector2.new(sp.X, sp.Y) - center).Magnitude
    if screenDist > cfg.FOV then return nil end

    if cfg.VisibleOnly and not isVisible(part, char, cam) then return nil end

    local normFov = screenDist / math.max(1, cfg.FOV)
    local norm3D  = math.clamp(dist3D / math.max(1, cfg.MaxRange or 200), 0, 1)
    local bias    = cfg.DistanceBias or 0
    local score   = normFov * (1 - bias * 0.45) + norm3D * bias

    return {
        player     = p,
        char       = char,
        part       = part,
        screenDist = screenDist,
        dist3D     = dist3D,
        score      = score,
    }
end

local function pickBestTarget(cfg, center, useSticky)
    local cam = getCamera()
    if not cam then return nil end
    local lpHrp = getLPHrp()

    local best = nil
    for _, p in ipairs(Players:GetPlayers()) do
        local cand = scoreCandidate(p, cfg, center, cam, lpHrp)
        if cand and (not best or cand.score < best.score) then
            best = cand
        end
    end

    if not useSticky then return best end

    local now = os.clock()
    if S.sticky and S.sticky.player then
        local stickyCand = scoreCandidate(S.sticky.player, cfg, center, cam, lpHrp)
        if stickyCand then
            local muchCloserNow = best and (best.player ~= stickyCand.player) and (best.score < stickyCand.score * 0.62)
            if not muchCloserNow or (now - S.stickyAt) < (cfg.StickyGrace or 0.18) then
                return stickyCand
            end
        end
    end

    if best then
        S.sticky = best
        S.stickyAt = now
    else
        S.sticky = nil
    end
    return best
end

local function getPredictedPos(part, predictSec)
    local pos = part.Position
    if predictSec and predictSec > 0 then
        local vel = part.AssemblyLinearVelocity
        pos = pos + vel * predictSec
    end
    return pos
end

local function aimCameraAt(target, dt)
    local cam = getCamera()
    if not cam or not target or not target.part then return end
    local pos = getPredictedPos(target.part, C.Aim.Predict)
    local lookAt = CFrame.lookAt(cam.CFrame.Position, pos)
    local alpha = 1 - math.pow(1 - math.clamp(C.Aim.Smooth, 0.01, 0.95), math.clamp(dt * 60, 0.25, 2.5))
    cam.CFrame = cam.CFrame:Lerp(lookAt, alpha)
end

--=========================  SILENT AIM (EXECUTOR HOOK)  =========================
local function installSilentHook()
    if type(hookmetamethod) ~= "function" or type(getnamecallmethod) ~= "function" then
        return false
    end

    local ok, oldNamecall = pcall(function()
        return hookmetamethod(game, "__namecall", function(self, ...)
            local method = getnamecallmethod()
            local cfg = C.Silent
            local target = S.currentSil

            if not UNLOADED and cfg.Enabled and target and target.part and not checkcaller() then
                if math.random(1, 100) <= cfg.HitChance then
                    local aimPos = getPredictedPos(target.part, cfg.Predict)
                    if self == Workspace and (method == "Raycast" or method == "raycast") then
                        local args = {...}
                        local origin = args[1]
                        if typeof(origin) == "Vector3" then
                            args[2] = (aimPos - origin).Unit * math.max(1, args[2].Magnitude)
                            return oldNamecall(self, table.unpack(args))
                        end
                    elseif self == Workspace and (method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRay" or method == "FindPartOnRayWithWhitelist") then
                        local args = {...}
                        local ray = args[1]
                        if typeof(ray) == "Ray" then
                            local dir = (aimPos - ray.Origin).Unit * math.max(1, ray.Direction.Magnitude)
                            args[1] = Ray.new(ray.Origin, dir)
                            return oldNamecall(self, table.unpack(args))
                        end
                    end
                end
            end

            return oldNamecall(self, ...)
        end)
    end)

    if ok and oldNamecall then
        table.insert(HOOK_RESTORES, function()
            pcall(function()
                if type(restorefunction) == "function" then
                    restorefunction(oldNamecall)
                end
            end)
        end)
        return true
    end
    return false
end

local SILENT_HOOK_READY = installSilentHook()

--=========================  ANTI-AFK  =========================
trackConn(LP.Idled:Connect(function()
    if UNLOADED or not C.Misc.AntiAFK then return end
    local cam = getCamera()
    pcall(function()
        VirtualUser:Button2Down(Vector2.new(0, 0), cam and cam.CFrame or CFrame.new())
        task.wait(0.5)
        VirtualUser:Button2Up(Vector2.new(0, 0), cam and cam.CFrame or CFrame.new())
    end)
end))

--=========================  UI BUILDER  =========================
local function makeToggle(parent, label, initial, cb)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -12, 0, 36)
    row.BackgroundColor3 = T.panel
    row.BorderSizePixel = 0
    row.Parent = parent
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)

    local stroke = Instance.new("UIStroke")
    stroke.Color = T.border
    stroke.Thickness = 1
    stroke.Parent = row

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -64, 1, 0)
    lbl.Position = UDim2.new(0, 12, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = label
    lbl.TextColor3 = T.text
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    local sw = Instance.new("Frame")
    sw.Size = UDim2.new(0, 42, 0, 22)
    sw.Position = UDim2.new(1, -54, 0.5, -11)
    sw.BackgroundColor3 = initial and T.accent or T.panel2
    sw.BorderSizePixel = 0
    sw.Parent = row
    Instance.new("UICorner", sw).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 18, 0, 18)
    knob.Position = initial and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9)
    knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    knob.BorderSizePixel = 0
    knob.Parent = sw
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 1, 0)
    btn.BackgroundTransparency = 1
    btn.Text = ""
    btn.Parent = row

    local cur = initial
    btn.MouseButton1Click:Connect(function()
        cur = not cur
        tween(sw, {BackgroundColor3 = cur and T.accent or T.panel2}, 0.14)
        tween(knob, {Position = cur and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9)}, 0.14)
        cb(cur)
    end)
end

local function makeSlider(parent, label, min, max, initial, cb)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -12, 0, 48)
    row.BackgroundColor3 = T.panel
    row.BorderSizePixel = 0
    row.Parent = parent
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)

    local stroke = Instance.new("UIStroke")
    stroke.Color = T.border
    stroke.Thickness = 1
    stroke.Parent = row

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -76, 0, 18)
    lbl.Position = UDim2.new(0, 12, 0, 5)
    lbl.BackgroundTransparency = 1
    lbl.Text = label
    lbl.TextColor3 = T.text
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    local val = Instance.new("TextLabel")
    val.Size = UDim2.new(0, 60, 0, 18)
    val.Position = UDim2.new(1, -72, 0, 5)
    val.BackgroundTransparency = 1
    val.Text = tostring(initial)
    val.TextColor3 = T.accent
    val.Font = Enum.Font.GothamBold
    val.TextSize = 12
    val.TextXAlignment = Enum.TextXAlignment.Right
    val.Parent = row

    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(1, -24, 0, 6)
    bar.Position = UDim2.new(0, 12, 0, 31)
    bar.BackgroundColor3 = T.panel2
    bar.BorderSizePixel = 0
    bar.Parent = row
    Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)

    local ratio = math.clamp((initial - min) / math.max(0.0001, max - min), 0, 1)
    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(ratio, 0, 1, 0)
    fill.BackgroundColor3 = T.accent
    fill.BorderSizePixel = 0
    fill.Parent = bar
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

    local hit = Instance.new("TextButton")
    hit.Size = UDim2.new(1, 0, 1, 0)
    hit.BackgroundTransparency = 1
    hit.Text = ""
    hit.Parent = row

    local dragging = false
    local function setX(x)
        local rel = math.clamp((x - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1)
        local v = min + (max - min) * rel
        v = ((max - min) > 10) and math.floor(v + 0.5) or (math.floor(v * 100 + 0.5) / 100)
        fill.Size = UDim2.new(rel, 0, 1, 0)
        val.Text = tostring(v)
        cb(v)
    end

    hit.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            setX(i.Position.X)
        end
    end)
    trackConn(UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            setX(i.Position.X)
        end
    end))
    trackConn(UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
end

local function makeSection(parent, text)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -12, 0, 20)
    lbl.BackgroundTransparency = 1
    lbl.Text = string.upper(text)
    lbl.TextColor3 = T.sub
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 10
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = parent
end

local function buildUI()
    local sg = Instance.new("ScreenGui")
    sg.Name = "OllieBenchV4"
    sg.ResetOnSpawn = false
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    sg.IgnoreGuiInset = true
    safeParent(sg)

    local toggleBtn = Instance.new("TextButton")
    toggleBtn.Size = UDim2.new(0, 44, 0, 44)
    toggleBtn.Position = UDim2.new(0, 18, 0.5, -22)
    toggleBtn.BackgroundColor3 = T.panel
    toggleBtn.Text = "🧩"
    toggleBtn.TextSize = 20
    toggleBtn.Font = Enum.Font.GothamBold
    toggleBtn.Active = true
    toggleBtn.Parent = sg
    Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(1, 0)
    local tStroke = Instance.new("UIStroke")
    tStroke.Color = T.accent
    tStroke.Thickness = 1.5
    tStroke.Parent = toggleBtn

    local main = Instance.new("Frame")
    main.Size = UDim2.new(0, 366, 0, 510)
    main.Position = UDim2.new(0.5, -183, 0.5, -255)
    main.BackgroundColor3 = T.bg
    main.BorderSizePixel = 0
    main.Active = true
    main.Parent = sg
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 14)
    local mStroke = Instance.new("UIStroke")
    mStroke.Color = T.border
    mStroke.Thickness = 1
    mStroke.Parent = main

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 52)
    header.BackgroundColor3 = T.panel
    header.BorderSizePixel = 0
    header.Active = true
    header.Parent = main
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 14)

    local accentBar = Instance.new("Frame")
    accentBar.Size = UDim2.new(1, -24, 0, 2)
    accentBar.Position = UDim2.new(0, 12, 1, -2)
    accentBar.BackgroundColor3 = T.accent
    accentBar.BorderSizePixel = 0
    accentBar.Parent = header
    local grad = Instance.new("UIGradient")
    grad.Color = ColorSequence.new{
        ColorSequenceKeypoint.new(0, T.accent),
        ColorSequenceKeypoint.new(1, T.accent2),
    }
    grad.Parent = accentBar

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -150, 1, 0)
    title.Position = UDim2.new(0, 16, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = "OLLIE BENCH  " .. VERSION
    title.TextColor3 = T.text
    title.Font = Enum.Font.GothamBold
    title.TextSize = 13
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header

    local statusPill = Instance.new("TextLabel")
    statusPill.Size = UDim2.new(0, 82, 0, 22)
    statusPill.Position = UDim2.new(1, -124, 0.5, -11)
    statusPill.BackgroundColor3 = T.panel2
    statusPill.Text = "UNLOCKED"
    statusPill.TextColor3 = T.sub
    statusPill.Font = Enum.Font.GothamBold
    statusPill.TextSize = 10
    statusPill.Parent = header
    Instance.new("UICorner", statusPill).CornerRadius = UDim.new(1, 0)

    local unloadBtn = Instance.new("TextButton")
    unloadBtn.Size = UDim2.new(0, 28, 0, 28)
    unloadBtn.Position = UDim2.new(1, -38, 0.5, -14)
    unloadBtn.BackgroundColor3 = T.danger
    unloadBtn.Text = "×"
    unloadBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    unloadBtn.Font = Enum.Font.GothamBold
    unloadBtn.TextSize = 16
    unloadBtn.Parent = header
    Instance.new("UICorner", unloadBtn).CornerRadius = UDim.new(0, 8)
    unloadBtn.MouseButton1Click:Connect(function()
        if getgenv().OllieBenchUnload then getgenv().OllieBenchUnload() end
    end)

    -- Drag UI
    local dragging, dragStart, startPos = false, nil, nil
    header.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true; dragStart = i.Position; startPos = main.Position
        end
    end)
    trackConn(UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - dragStart
            main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end))
    trackConn(UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))

    toggleBtn.MouseButton1Click:Connect(function()
        main.Visible = not main.Visible
    end)

    -- Tabs
    local tabBar = Instance.new("Frame")
    tabBar.Size = UDim2.new(1, -24, 0, 34)
    tabBar.Position = UDim2.new(0, 12, 0, 60)
    tabBar.BackgroundColor3 = T.panel
    tabBar.BorderSizePixel = 0
    tabBar.Parent = main
    Instance.new("UICorner", tabBar).CornerRadius = UDim.new(0, 9)

    local tabNames = {"aim", "silent", "esp", "misc"}
    local tabBtns, pages = {}, {}
    local content = Instance.new("Frame")
    content.Size = UDim2.new(1, -24, 1, -110)
    content.Position = UDim2.new(0, 12, 0, 102)
    content.BackgroundTransparency = 1
    content.Parent = main

    for i, name in ipairs(tabNames) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1 / #tabNames, -6, 1, -6)
        b.Position = UDim2.new((i - 1) / #tabNames, 3, 0, 3)
        b.BackgroundColor3 = (i == 1) and T.panel2 or T.panel
        b.Text = string.upper(name)
        b.TextColor3 = (i == 1) and T.accent or T.sub
        b.Font = Enum.Font.GothamBold
        b.TextSize = 11
        b.Parent = tabBar
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
        tabBtns[name] = b

        local page = Instance.new("ScrollingFrame")
        page.Size = UDim2.new(1, 0, 1, 0)
        page.BackgroundTransparency = 1
        page.BorderSizePixel = 0
        page.ScrollBarThickness = 3
        page.ScrollBarImageColor3 = T.accent
        page.AutomaticCanvasSize = Enum.AutomaticSize.Y
        page.CanvasSize = UDim2.new(0, 0, 0, 0)
        page.Visible = (i == 1)
        page.Parent = content

        local layout = Instance.new("UIListLayout")
        layout.Padding = UDim.new(0, 6)
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.Parent = page
        pages[name] = page

        b.MouseButton1Click:Connect(function()
            for k, btn in pairs(tabBtns) do
                local active = (k == name)
                btn.BackgroundColor3 = active and T.panel2 or T.panel
                btn.TextColor3 = active and T.accent or T.sub
                pages[k].Visible = active
            end
        end)
    end

    -- AIM TAB
    local aimP = pages.aim
    makeSection(aimP, "Camera Aimbot (Shift Lock Gate)")
    makeToggle(aimP, "Enable Aimbot", C.Aim.Enabled, function(v) C.Aim.Enabled = v end)
    makeToggle(aimP, "Shift Lock Only", C.Aim.ShiftLockOnly, function(v) C.Aim.ShiftLockOnly = v end)
    makeSlider(aimP, "FOV", 30, 450, C.Aim.FOV, function(v) C.Aim.FOV = v end)
    makeSlider(aimP, "Smoothness", 0.03, 0.75, C.Aim.Smooth, function(v) C.Aim.Smooth = v end)
    makeSlider(aimP, "Prediction (s)", 0, 0.35, C.Aim.Predict, function(v) C.Aim.Predict = v end)
    makeSlider(aimP, "Distance Bias (Closest 3D)", 0, 1, C.Aim.DistanceBias, function(v) C.Aim.DistanceBias = v end)
    makeSection(aimP, "Filters & Visuals")
    makeToggle(aimP, "Lock Head", C.Aim.LockHead, function(v) C.Aim.LockHead = v end)
    makeToggle(aimP, "Team Check", C.Aim.TeamCheck, function(v) C.Aim.TeamCheck = v end)
    makeToggle(aimP, "Visible Only", C.Aim.VisibleOnly, function(v) C.Aim.VisibleOnly = v end)
    makeToggle(aimP, "Show Aim FOV", C.Aim.ShowFOV, function(v) C.Aim.ShowFOV = v end)
    makeToggle(aimP, "Show Target Ring", C.Aim.ShowRing, function(v) C.Aim.ShowRing = v end)
    makeSlider(aimP, "Max Range", 20, 600, C.Aim.MaxRange, function(v) C.Aim.MaxRange = v end)

    -- SILENT TAB
    local silP = pages.silent
    makeSection(silP, "Silent Aim (No Camera Snap)")
    makeToggle(silP, "Enable Silent Aim", C.Silent.Enabled, function(v) C.Silent.Enabled = v end)
    makeSlider(silP, "Silent FOV", 30, 450, C.Silent.FOV, function(v) C.Silent.FOV = v end)
    makeSlider(silP, "Hit Chance %", 1, 100, C.Silent.HitChance, function(v) C.Silent.HitChance = v end)
    makeSlider(silP, "Prediction (s)", 0, 0.35, C.Silent.Predict, function(v) C.Silent.Predict = v end)
    makeToggle(silP, "Lock Head", C.Silent.LockHead, function(v) C.Silent.LockHead = v end)
    makeToggle(silP, "Team Check", C.Silent.TeamCheck, function(v) C.Silent.TeamCheck = v end)
    makeToggle(silP, "Visible Only", C.Silent.VisibleOnly, function(v) C.Silent.VisibleOnly = v end)
    makeToggle(silP, "Show Silent FOV", C.Silent.ShowFOV, function(v) C.Silent.ShowFOV = v end)

    local hookInfo = Instance.new("TextLabel")
    hookInfo.Size = UDim2.new(1, -12, 0, 52)
    hookInfo.BackgroundColor3 = T.panel
    hookInfo.TextColor3 = SILENT_HOOK_READY and T.success or T.danger
    hookInfo.Font = Enum.Font.GothamMedium
    hookInfo.TextSize = 11
    hookInfo.TextWrapped = true
    hookInfo.Text = SILENT_HOOK_READY
        and "Hook ready: __namecall (Raycast / FindPartOnRay)"
        or "Hook unavailable on this executor (camera aimbot still active)"
    hookInfo.Parent = silP
    Instance.new("UICorner", hookInfo).CornerRadius = UDim.new(0, 8)

    -- ESP TAB
    local espP = pages.esp
    makeSection(espP, "3D Bounding Box ESP")
    makeToggle(espP, "Enable ESP", C.ESP.Enabled, function(v) C.ESP.Enabled = v end)
    makeToggle(espP, "Box", C.ESP.Box, function(v) C.ESP.Box = v end)
    makeToggle(espP, "Box Fill", C.ESP.BoxFill, function(v) C.ESP.BoxFill = v end)
    makeToggle(espP, "Name", C.ESP.Name, function(v) C.ESP.Name = v end)
    makeToggle(espP, "Distance", C.ESP.Distance, function(v) C.ESP.Distance = v end)
    makeToggle(espP, "Health Bar", C.ESP.Health, function(v) C.ESP.Health = v end)
    makeToggle(espP, "Tracer", C.ESP.Tracer, function(v) C.ESP.Tracer = v end)
    makeToggle(espP, "Head Dot", C.ESP.HeadDot, function(v) C.ESP.HeadDot = v end)
    makeToggle(espP, "Weapon", C.ESP.Weapon, function(v) C.ESP.Weapon = v end)
    makeToggle(espP, "Skeleton", C.ESP.Skeleton, function(v) C.ESP.Skeleton = v end)

    -- MISC TAB
    local miscP = pages.misc
    makeSection(miscP, "Utility & Offsets")
    makeToggle(miscP, "Anti-AFK", C.Misc.AntiAFK, function(v) C.Misc.AntiAFK = v end)
    makeToggle(miscP, "FPS Counter", C.Misc.FPS, function(v) C.Misc.FPS = v end)
    makeSlider(miscP, "Offset X", -120, 120, C.Misc.OffX, function(v) C.Misc.OffX = v end)
    makeSlider(miscP, "Offset Y", -120, 120, C.Misc.OffY, function(v) C.Misc.OffY = v end)

    return sg, statusPill
end

local sg, statusPill = buildUI()

--=========================  MAIN LOOP  =========================
trackConn(RunService.RenderStepped:Connect(function(dt)
    if UNLOADED then return end
    local cam = getCamera()
    if not cam then return end

    S.frames += 1
    S.lastFPS += dt
    if S.lastFPS >= 1 then
        S.fps = math.floor(S.frames / S.lastFPS + 0.5)
        S.frames = 0
        S.lastFPS = 0
    end

    S.shiftLocked = isShiftLockActive()
    if statusPill then
        if C.Misc.FPS then
            statusPill.Text = (S.shiftLocked and "SHIFT " or "FREE ") .. S.fps
            statusPill.TextColor3 = S.shiftLocked and T.success or T.sub
        else
            statusPill.Text = S.shiftLocked and "SHIFT LOCK" or "UNLOCKED"
            statusPill.TextColor3 = S.shiftLocked and T.success or T.sub
        end
    end

    updateESP()

    local aimCenter = getAimCenter()
    local canAim = C.Aim.Enabled and (not C.Aim.ShiftLockOnly or S.shiftLocked)

    AimFOV.Visible  = C.Aim.Enabled and C.Aim.ShowFOV
    AimFOV.Position = aimCenter
    AimFOV.Radius   = C.Aim.FOV
    AimFOV.Color    = canAim and T.success or T.accent

    SilFOV.Visible  = C.Silent.Enabled and C.Silent.ShowFOV
    SilFOV.Position = getCenter()
    SilFOV.Radius   = C.Silent.FOV

    S.currentSil = C.Silent.Enabled and pickBestTarget(C.Silent, getCenter(), false) or nil

    if canAim then
        S.currentAim = pickBestTarget(C.Aim, aimCenter, true)
        if S.currentAim then
            aimCameraAt(S.currentAim, dt)
        end
    else
        S.currentAim = nil
        S.sticky = nil
    end

    local ringTarget = S.currentAim or (C.Silent.Enabled and S.currentSil or nil)
    if ringTarget and ringTarget.part and C.Aim.ShowRing then
        local sp, onScreen = cam:WorldToViewportPoint(ringTarget.part.Position)
        if onScreen and sp.Z > 0 then
            Ring.Visible = true
            Ring.Center  = Vector2.new(sp.X, sp.Y)
            Ring.Radius  = 16 + math.sin(os.clock() * 6) * 2.5
            Ring.Color   = S.currentAim and T.success or T.accent2
        else
            Ring.Visible = false
        end
    else
        Ring.Visible = false
    end
end))

trackConn(Players.PlayerRemoving:Connect(function(p)
    local e = ESP[p]
    if e then
        for _, v in pairs(e) do
            if type(v) == "table" then
                for _, d in ipairs(v) do pcall(function() d:Remove() end) end
            else
                pcall(function() v:Remove() end)
            end
        end
        ESP[p] = nil
    end
end))

getgenv().OllieBenchUnload = function()
    if UNLOADED then return end
    UNLOADED = true
    for _, c in ipairs(CONNECTIONS) do pcall(function() c:Disconnect() end) end
    table.clear(CONNECTIONS)
    for _, d in ipairs(DRAWINGS) do pcall(function() d:Remove() end) end
    table.clear(DRAWINGS)
    for _, fn in ipairs(HOOK_RESTORES) do pcall(fn) end
    table.clear(HOOK_RESTORES)
    if sg then pcall(function() sg:Destroy() end) end
end

print("[Ollie Bench " .. VERSION .. "] loaded")

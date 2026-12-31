-- Client Hub v2 (Fluent UI + Mobile Toggle + Paced Auto Gift + Config Controls)
local Fluent = loadstring(game:HttpGet("https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"))()
local SaveManager = loadstring(game:HttpGet("https://raw.githubusercontent.com/dawid-scripts/Fluent/master/Addons/SaveManager.lua"))()
local InterfaceManager = loadstring(game:HttpGet("https://raw.githubusercontent.com/dawid-scripts/Fluent/master/Addons/InterfaceManager.lua"))()

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local Window = Fluent:CreateWindow({
    Title = "Client Hub v2",
    SubTitle = "Fluent UI • Paced Client Edition",
    TabWidth = 165,
    Size = UDim2.fromOffset(600, 480),
    Acrylic = true,
    Theme = "Dark",
    MinimizeKey = Enum.KeyCode.LeftControl
})

local Tabs = {
    Main = Window:AddTab({ Title = "Main", Icon = "home" }),
    Teleport = Window:AddTab({ Title = "Teleport", Icon = "map-pin" }),
    Auto = Window:AddTab({ Title = "Auto", Icon = "repeat" }),
    Settings = Window:AddTab({ Title = "Settings", Icon = "settings" })
}

-- ================== MOBILE TOGGLE (DRAG-SAFE, NO ACCIDENTAL MINIMIZE) ==================
local mobileVisible = true
local mobileButtonRef = nil

local function setMobileToggleState(isOpen)
    mobileVisible = isOpen
    if mobileButtonRef then
        mobileButtonRef.BackgroundColor3 = isOpen and Color3.fromRGB(32, 36, 46) or Color3.fromRGB(58, 120, 220)
        mobileButtonRef.Text = isOpen and "HUB" or "OPEN"
    end
end

local function CreateMobileToggle()
    local playerGui = LocalPlayer:WaitForChild("PlayerGui")
    local existing = playerGui:FindFirstChild("HubMobileToggle")
    if existing then existing:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "HubMobileToggle"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.DisplayOrder = 50
    gui.Parent = playerGui

    local button = Instance.new("TextButton")
    button.Name = "ToggleBtn"
    button.Size = UDim2.fromOffset(58, 58)
    button.Position = UDim2.new(0, 14, 0.5, -29)
    button.BackgroundColor3 = Color3.fromRGB(32, 36, 46)
    button.TextColor3 = Color3.fromRGB(245, 247, 250)
    button.Font = Enum.Font.GothamBold
    button.TextSize = 13
    button.Text = "HUB"
    button.AutoButtonColor = true
    button.Active = true
    button.Parent = gui
    mobileButtonRef = button

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(1, 0)
    corner.Parent = button

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(95, 115, 150)
    stroke.Thickness = 1.5
    stroke.Parent = button

    -- ลากแบบแยก Tap vs Drag ชัดเจนบนมือถือ
    local dragging = false
    local moved = false
    local dragStart = Vector2.zero
    local startPos = UDim2.new()

    button.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            moved = false
            dragStart = Vector2.new(input.Position.X, input.Position.Y)
            startPos = button.Position
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStart
            if delta.Magnitude > 8 then
                moved = true
            end
            button.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)

    button.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if dragging and not moved then
                mobileVisible = not mobileVisible
                setMobileToggleState(mobileVisible)
                pcall(function()
                    Window:Minimize()
                end)
            end
            dragging = false
        end
    end)
end

CreateMobileToggle()

-- ================== SHARED CONFIG & STATE ==================
local GIFT_CONFIG = {
    FolderName = "Gifts",
    PostTpDelay = 0.15,      -- หน่วงหลังวาร์ปก่อนเริ่มเก็บ
    MinHoldTime = 0.45,      -- ขั้นต่ำเวลากดค้าง
    NextItemDelay = 0.20,    -- หน่วงหลังเก็บก่อนไปชิ้นถัดไป
    PollStep = 0.05,         -- ความถี่เช็กสถานะ
    MaxWaitDespawn = 0.35,   -- รอสูงสุดดูว่าของหาย/ปิด Prompt หรือยัง
    MaxRetryPerGift = 2,     -- ลองซ้ำสูงสุดต่อชิ้น
    HeightOffset = 3.0,      -- ระยะเยื้องแนวตั้งตอนวาร์ป
    ReturnOnFinish = true    -- กลับจุดเดิมเมื่อจบ/ปิด
}

local autoGiftRunning = false
local autoGiftSessionId = 0
local savedOriginCFrame = nil
local lastErrorText = "None"
local collectedTotal = 0
local skippedTotal = 0

-- ================== MAIN TAB ==================
Tabs.Main:AddSection("Auto Gift")

local GiftStatusParagraph = Tabs.Main:AddParagraph({
    Title = "Auto Gift Status",
    Content = "Idle • Ready"
})

local GiftMetricsParagraph = Tabs.Main:AddParagraph({
    Title = "Session Metrics",
    Content = "Collected: 0 | Skipped: 0 | Last Error: None"
})

local function refreshMetrics(currentItem)
    local itemLabel = currentItem and (" | Item: " .. currentItem) or ""
    GiftMetricsParagraph:SetDesc(string.format(
        "Collected: %d | Skipped: %d%s | Last Error: %s",
        collectedTotal,
        skippedTotal,
        itemLabel,
        lastErrorText
    ))
end

local function getRootPart()
    local character = LocalPlayer.Character
    if not character then return nil end
    return character:FindFirstChild("HumanoidRootPart")
end

local function findPrompt(gift)
    if not gift or not gift.Parent then return nil end
    if gift:IsA("ProximityPrompt") then
        return gift
    end
    return gift:FindFirstChildWhichIsA("ProximityPrompt", true)
end

local function getPromptWorldCFrame(prompt)
    local parent = prompt and prompt.Parent
    if not parent then return nil end

    if parent:IsA("Attachment") then
        return parent.WorldCFrame * CFrame.new(0, math.max(1.2, GIFT_CONFIG.HeightOffset * 0.5), 0)
    elseif parent:IsA("BasePart") then
        return parent.CFrame * CFrame.new(0, GIFT_CONFIG.HeightOffset, 0)
    end
    return nil
end

local function getGiftTargetCFrame(gift, prompt)
    local promptCF = getPromptWorldCFrame(prompt)
    if promptCF then
        return promptCF
    end

    if gift:IsA("BasePart") then
        return gift.CFrame * CFrame.new(0, GIFT_CONFIG.HeightOffset, 0)
    elseif gift:IsA("Model") then
        return gift:GetPivot() * CFrame.new(0, GIFT_CONFIG.HeightOffset, 0)
    end
    return nil
end

local function snapCharacter(root, targetCF)
    if not root or not targetCF then return end
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
    root.CFrame = CFrame.lookAt(targetCF.Position, targetCF.Position + targetCF.LookVector)
end

local function returnToOrigin()
    if not GIFT_CONFIG.ReturnOnFinish then return end
    local root = getRootPart()
    if savedOriginCFrame and root then
        pcall(function()
            snapCharacter(root, savedOriginCFrame)
        end)
    end
end

local function triggerGiftPrompt(prompt, sessionId)
    if not prompt or not prompt.Parent or not prompt.Enabled then
        return false
    end

    local rawHold = prompt.HoldDuration or 0
    local holdDuration = math.max(rawHold, GIFT_CONFIG.MinHoldTime)

    if typeof(fireproximityprompt) == "function" then
        local ok, err = pcall(function()
            fireproximityprompt(prompt)
        end)
        if not ok then
            lastErrorText = "fireproximityprompt"
        end
    end

    pcall(function()
        prompt:InputHoldBegin()
    end)

    local elapsed = 0
    local targetWait = math.min(holdDuration, 0.65)
    while elapsed < targetWait and autoGiftRunning and sessionId == autoGiftSessionId do
        if not prompt.Parent or not prompt.Enabled then
            break
        end
        task.wait(GIFT_CONFIG.PollStep)
        elapsed += GIFT_CONFIG.PollStep
    end

    pcall(function()
        prompt:InputHoldEnd()
    end)

    return true
end

local function waitUntilCollected(gift, prompt, sessionId)
    local elapsed = 0
    while elapsed < GIFT_CONFIG.MaxWaitDespawn and autoGiftRunning and sessionId == autoGiftSessionId do
        if not gift.Parent then
            return true
        end
        if prompt and (not prompt.Parent or not prompt.Enabled) then
            return true
        end
        task.wait(GIFT_CONFIG.PollStep)
        elapsed += GIFT_CONFIG.PollStep
    end
    return false
end

local function runAutoGift(sessionId)
    local root = getRootPart()
    if not root then
        lastErrorText = "NoRootPart"
        GiftStatusParagraph:SetDesc("ไม่พบ HumanoidRootPart")
        refreshMetrics(nil)
        autoGiftRunning = false
        return
    end

    local giftsFolder = workspace:FindFirstChild(GIFT_CONFIG.FolderName)
    if not giftsFolder then
        lastErrorText = "MissingGiftsFolder"
        GiftStatusParagraph:SetDesc("ไม่พบโฟลเดอร์ workspace." .. GIFT_CONFIG.FolderName)
        refreshMetrics(nil)
        autoGiftRunning = false
        return
    end

    savedOriginCFrame = root.CFrame
    collectedTotal = 0
    skippedTotal = 0
    lastErrorText = "None"

    while autoGiftRunning and sessionId == autoGiftSessionId do
        local gifts = giftsFolder:GetChildren()
        if #gifts == 0 then
            GiftStatusParagraph:SetDesc("เก็บครบทุกชิ้นแล้ว — กำลังกลับจุดเดิม")
            refreshMetrics(nil)
            break
        end

        local collectedAny = false

        for _, gift in ipairs(gifts) do
            if not autoGiftRunning or sessionId ~= autoGiftSessionId then break end
            if not gift.Parent then continue end

            root = getRootPart()
            if not root then
                lastErrorText = "CharacterLost"
                break
            end

            local prompt = findPrompt(gift)
            local targetCF = getGiftTargetCFrame(gift, prompt)
            if targetCF then
                snapCharacter(root, targetCF)
                GiftStatusParagraph:SetDesc("กำลังเก็บ: " .. gift.Name)
                refreshMetrics(gift.Name)
                task.wait(GIFT_CONFIG.PostTpDelay)
            end

            if prompt and prompt.Enabled then
                triggerGiftPrompt(prompt, sessionId)
                local done = waitUntilCollected(gift, prompt, sessionId)

                local retries = 0
                while not done and retries < GIFT_CONFIG.MaxRetryPerGift and autoGiftRunning and sessionId == autoGiftSessionId do
                    retries += 1
                    root = getRootPart()
                    prompt = findPrompt(gift)
                    targetCF = getGiftTargetCFrame(gift, prompt)
                    if root and targetCF then
                        snapCharacter(root, targetCF)
                    end
                    if prompt and prompt.Enabled then
                        triggerGiftPrompt(prompt, sessionId)
                        done = waitUntilCollected(gift, prompt, sessionId)
                    else
                        done = true
                    end
                end

                if done then
                    collectedTotal += 1
                    collectedAny = true
                else
                    skippedTotal += 1
                    lastErrorText = "RetryExceeded:" .. gift.Name
                end
                refreshMetrics(gift.Name)
            else
                task.wait(0.15)
            end

            if not autoGiftRunning or sessionId ~= autoGiftSessionId then break end
            task.wait(GIFT_CONFIG.NextItemDelay)
        end

        local remaining = giftsFolder:GetChildren()
        if #remaining == 0 then
            GiftStatusParagraph:SetDesc("เก็บครบทุกชิ้นแล้ว — วาร์ปกลับจุดเดิม")
            refreshMetrics(nil)
            break
        elseif not collectedAny then
            task.wait(0.4)
        end
    end

    if sessionId == autoGiftSessionId then
        autoGiftRunning = false
        returnToOrigin()
        GiftStatusParagraph:SetDesc("หยุดทำงานแล้ว")
        refreshMetrics(nil)
    end
end

local AutoGiftToggle = Tabs.Main:AddToggle("AutoGiftToggle", {
    Title = "Auto Gift (Paced + Retry)",
    Default = false
})

AutoGiftToggle:OnChanged(function(state)
    if state then
        autoGiftSessionId += 1
        local currentSession = autoGiftSessionId
        autoGiftRunning = true
        GiftStatusParagraph:SetDesc("กำลังเริ่ม...")
        task.spawn(function()
            runAutoGift(currentSession)
        end)
    else
        autoGiftSessionId += 1
        autoGiftRunning = false
        GiftStatusParagraph:SetDesc("กำลังหยุดและวาร์ปกลับ...")
        returnToOrigin()
        refreshMetrics(nil)
    end
end)

Tabs.Main:AddButton({
    Title = "Save Current Origin",
    Description = "บันทึกตำแหน่งปัจจุบันเป็นจุดกลับหลัก",
    Callback = function()
        local root = getRootPart()
        if root then
            savedOriginCFrame = root.CFrame
            GiftStatusParagraph:SetDesc("บันทึกจุดกลับหลักเรียบร้อย")
        else
            lastErrorText = "NoRootPart"
            refreshMetrics(nil)
        end
    end
})

Tabs.Main:AddButton({
    Title = "Return To Origin Now",
    Description = "วาร์ปกลับจุดเริ่มต้นที่บันทึกไว้ทันที",
    Callback = function()
        returnToOrigin()
        GiftStatusParagraph:SetDesc("วาร์ปกลับจุดเดิมแล้ว")
    end
})

-- ================== TELEPORT TAB (READY FOR WORKSPACE TARGETS) ==================
Tabs.Teleport:AddSection("Quick Actions")

local TpStatusParagraph = Tabs.Teleport:AddParagraph({
    Title = "Scan Summary",
    Content = "ยังไม่ได้สแกนโฟลเดอร์เป้าหมาย"
})

Tabs.Teleport:AddButton({
    Title = "Scan Gifts Folder Count",
    Description = "นับจำนวน Instance ใน workspace.Gifts",
    Callback = function()
        local folder = workspace:FindFirstChild(GIFT_CONFIG.FolderName)
        if not folder then
            TpStatusParagraph:SetDesc("ไม่พบ workspace." .. GIFT_CONFIG.FolderName)
            return
        end
        local children = folder:GetChildren()
        TpStatusParagraph:SetDesc(string.format("พบ %d รายการใน workspace.%s", #children, GIFT_CONFIG.FolderName))
    end
})

-- ================== AUTO TAB (PACING & RETRY TUNING) ==================
Tabs.Auto:AddSection("Gift Pacing Controls")

Tabs.Auto:AddSlider("PostTpDelaySlider", {
    Title = "Post-TP Delay (s)",
    Default = GIFT_CONFIG.PostTpDelay,
    Min = 0.05,
    Max = 0.60,
    Rounding = 2,
    Callback = function(value)
        GIFT_CONFIG.PostTpDelay = value
    end
})

Tabs.Auto:AddSlider("MinHoldTimeSlider", {
    Title = "Min Hold Time (s)",
    Default = GIFT_CONFIG.MinHoldTime,
    Min = 0.15,
    Max = 1.20,
    Rounding = 2,
    Callback = function(value)
        GIFT_CONFIG.MinHoldTime = value
    end
})

Tabs.Auto:AddSlider("NextItemDelaySlider", {
    Title = "Next Item Delay (s)",
    Default = GIFT_CONFIG.NextItemDelay,
    Min = 0.05,
    Max = 0.80,
    Rounding = 2,
    Callback = function(value)
        GIFT_CONFIG.NextItemDelay = value
    end
})

Tabs.Auto:AddSlider("MaxRetrySlider", {
    Title = "Max Retry Per Item",
    Default = GIFT_CONFIG.MaxRetryPerGift,
    Min = 0,
    Max = 5,
    Rounding = 0,
    Callback = function(value)
        GIFT_CONFIG.MaxRetryPerGift = value
    end
})

Tabs.Auto:AddToggle("ReturnOnFinishToggle", {
    Title = "Return To Origin On Finish/Stop",
    Default = GIFT_CONFIG.ReturnOnFinish
}):OnChanged(function(state)
    GIFT_CONFIG.ReturnOnFinish = state
end)

-- ================== SETTINGS TAB ==================
Tabs.Settings:AddSection("Hub Controls")

Tabs.Settings:AddInput("GiftsFolderInput", {
    Title = "Gifts Folder Name",
    Default = GIFT_CONFIG.FolderName,
    Placeholder = "Gifts",
    Finished = true,
    Callback = function(text)
        if text and text ~= "" then
            GIFT_CONFIG.FolderName = text
        end
    end
})

SaveManager:SetLibrary(Fluent)
InterfaceManager:SetLibrary(Fluent)
SaveManager:IgnoreThemeSettings()
SaveManager:SetIgnoreIndexes({})
InterfaceManager:SetFolder("ClientHubV2")
SaveManager:SetFolder("ClientHubV2/Config")
InterfaceManager:BuildInterfaceSection(Tabs.Settings)
SaveManager:BuildConfigSection(Tabs.Settings)

Window:SelectTab(1)
SaveManager:LoadAutoloadConfig()

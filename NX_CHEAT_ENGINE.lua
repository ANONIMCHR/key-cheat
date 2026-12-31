--[[
    NX CHEAT ENGINE — Operation Z-Day
    Single-file executor script.
    Key database: GitHub raw link (KEY_URL below).
]]

local CONFIG = {
    -- FULL raw URL to your keys.json — paste directly
    KEY_URL    = "https://raw.githubusercontent.com/YOUR_GITHUB_USERNAME/NX_CHEAT_ENGINE/main/keys.json",
    -- FULL raw URL to this script (optional, for reference)
    SCRIPT_URL = "https://raw.githubusercontent.com/YOUR_GITHUB_USERNAME/NX_CHEAT_ENGINE/main/NX_CHEAT_ENGINE.lua",
    TITLE      = "NX CHEAT ENGINE",
    VERSION    = "1.1.0",
}

local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local UserInput    = game:GetService("UserInputService")
local HttpService  = game:GetService("HttpService")
local Lighting     = game:GetService("Lighting")
local Workspace    = game:GetService("Workspace")
local LocalPlayer  = Players.LocalPlayer

-- ============================================================
-- HARDWARE ID
-- ============================================================
local function getHWID()
    if gethwid then
        local ok, id = pcall(gethwid)
        if ok and id then return id end
    end
    local ok, id = pcall(function()
        return game:GetService("RbxAnalyticsService"):GetClientId()
    end)
    return ok and id or "UNKNOWN-HWID"
end

local HWID = getHWID()

-- ============================================================
-- AUDIT LOG
-- ============================================================
local AuditLogs = {}
local AuditRebuild -- forward

local function log(msg)
    local line = string.format("[%s] %s", os.date("%H:%M:%S"), tostring(msg))
    table.insert(AuditLogs, line)
    if #AuditLogs > 120 then table.remove(AuditLogs, 1) end
    if AuditRebuild then AuditRebuild() end
end

-- ============================================================
-- LICENSE DB — RAW LINK
-- ============================================================
local function fetchKeyDB()
    local ok, body = pcall(function() return game:HttpGet(CONFIG.KEY_URL) end)
    if not ok or not body or #body < 2 then
        return nil, "github_fetch_failed"
    end
    local ok2, data = pcall(function() return HttpService:JSONDecode(body) end)
    if not ok2 or type(data) ~= "table" then
        return nil, "json_parse_failed"
    end
    return data
end

local function validateKey(input, db)
    if type(db) ~= "table" or type(db.keys) ~= "table" then
        return false, nil, "db_malformed"
    end
    for _, entry in ipairs(db.keys) do
        if entry.key == input then
            if entry.expires and entry.expires ~= "never" then
                local exp = tonumber(entry.expires)
                if exp and os.time() > exp then
                    return false, entry, "expired"
                end
            end
            return true, entry, "ok"
        end
    end
    return false, nil, "not_found"
end

-- ============================================================
-- STATE
-- ============================================================
local State = {
    ESP            = false,
    ESPLines       = false,
    InstantKill    = false,
    AutoDetect     = false,
    UnlockAll      = false,
    Transparent    = false,
    Flight         = false,
    Speed          = false,
    SpeedValue     = 60,
    Teleport       = false,
    Money          = false,
    AntiAFK        = false,
    KillAura       = false,
    KillAuraRange  = 60,
}

local Session = {
    key    = nil,
    entry  = nil,
    db     = nil,
}

-- ============================================================
-- REMOTE SPY
-- ============================================================
local lastCombatRemote, lastCombatArgs
local lastCombatTime = 0

local function isCombatName(name)
    local n = name:lower()
    for _, pat in ipairs({"damage","hit","attack","kill","shoot","fire","strike","melee"}) do
        if n:find(pat, 1, true) then return true end
    end
    return false
end

local function isUnlockName(name)
    local n = name:lower()
    for _, pat in ipairs({"unlock","purchase","equip","skin","weapon","claim","reward","buy"}) do
        if n:find(pat, 1, true) then return true end
    end
    return false
end

local function isMoneyName(name)
    local n = name:lower()
    for _, pat in ipairs({"money","credit","cash","coin","currency","wallet","balance"}) do
        if n:find(pat, 1, true) then return true end
    end
    return false
end

local function installSpy()
    if not hookfunction then return false end
    local proto = Instance.new("RemoteEvent")
    local ok = pcall(function()
        local old
        old = hookfunction(proto.FireServer, function(self, ...)
            local args = {...}
            if isCombatName(self.Name) then
                lastCombatRemote = self
                lastCombatArgs = args
                lastCombatTime = tick()
            end
            return old(self, ...)
        end)
    end)
    proto:Destroy()
    return ok
end

local SpyInstalled = installSpy()

-- ============================================================
-- REMOTE HELPERS
-- ============================================================
local function allRemotes()
    local out = {}
    for _, obj in ipairs(game:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            table.insert(out, obj)
        end
    end
    return out
end

local function fireSafe(remote, ...)
    local ok, err = pcall(function()
        if remote:IsA("RemoteEvent") then
            remote:FireServer(...)
        else
            remote:InvokeServer(...)
        end
    end)
    if not ok then log("remote error: " .. tostring(err)) end
    return ok
end

-- ============================================================
-- ENTITY SCAN
-- ============================================================
local function getZombies()
    local out = {}
    for _, m in ipairs(Workspace:GetChildren()) do
        if m:IsA("Model") then
            local hum = m:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 and m ~= LocalPlayer.Character then
                if not Players:GetPlayerFromCharacter(m) then
                    table.insert(out, m)
                end
            end
        end
    end
    return out
end

local function getPlayers()
    local out = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character then
            local hrp = p.Character:FindFirstChild("HumanoidRootPart")
            if hrp then table.insert(out, {player = p, part = hrp}) end
        end
    end
    return out
end

-- ============================================================
-- ESP
-- ============================================================
local ESPObjects = {}

local function clearESP()
    for _, obj in pairs(ESPObjects) do
        if obj.highlight then pcall(function() obj.highlight:Destroy() end) end
        if obj.line then pcall(function() obj.line:Remove() end) end
    end
    ESPObjects = {}
end

local function ensureHighlight(model, color)
    local h = model:FindFirstChild("NX_ESP_Highlight")
    if not h then
        h = Instance.new("Highlight")
        h.Name = "NX_ESP_Highlight"
        h.Parent = model
    end
    h.Adornee             = model
    h.DepthMode           = Enum.HighlightDepthMode.AlwaysOnTop
    h.FillTransparency    = 1
    h.OutlineTransparency = 0
    h.OutlineColor        = color
    return h
end

local function updateESP()
    if not State.ESP then clearESP(); return end

    local seen = {}
    local cam = Workspace.CurrentCamera
    local vp  = cam and cam.ViewportSize or Vector2.new(1920, 1080)
    local origin = Vector2.new(vp.X / 2, vp.Y)

    for _, m in ipairs(getZombies()) do
        local key = m
        seen[key] = true
        local rec = ESPObjects[key] or {}
        ESPObjects[key] = rec
        rec.highlight = ensureHighlight(m, Color3.fromRGB(255, 60, 60))
        if State.ESPLines and Drawing then
            if not rec.line then
                rec.line = Drawing.new("Line")
                rec.line.Thickness = 1.5
                rec.line.Color = Color3.fromRGB(255, 80, 80)
                rec.line.Transparency = 1
            end
            local hrp = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Head")
            if hrp then
                local pos, on = cam:WorldToViewportPoint(hrp.Position)
                if on then
                    rec.line.From = origin
                    rec.line.To   = Vector2.new(pos.X, pos.Y)
                    rec.line.Visible = true
                else
                    rec.line.Visible = false
                end
            end
        end
    end

    for _, info in ipairs(getPlayers()) do
        local key = info.player
        seen[key] = true
        local rec = ESPObjects[key] or {}
        ESPObjects[key] = rec
        if info.player.Character then
            rec.highlight = ensureHighlight(info.player.Character, Color3.fromRGB(80, 180, 255))
        end
        if State.ESPLines and Drawing and info.part then
            if not rec.line then
                rec.line = Drawing.new("Line")
                rec.line.Thickness = 1.5
                rec.line.Color = Color3.fromRGB(80, 180, 255)
                rec.line.Transparency = 1
            end
            local pos, on = cam:WorldToViewportPoint(info.part.Position)
            if on then
                rec.line.From = origin
                rec.line.To   = Vector2.new(pos.X, pos.Y)
                rec.line.Visible = true
            else
                rec.line.Visible = false
            end
        end
    end

    for key, rec in pairs(ESPObjects) do
        if not seen[key] then
            if rec.highlight then pcall(function() rec.highlight:Destroy() end) end
            if rec.line then pcall(function() rec.line:Remove() end) end
            ESPObjects[key] = nil
        end
    end
end

-- ============================================================
-- TRANSPARENT MODE
-- ============================================================
local TransparencyStore = {}

local function setTransparent(on)
    if on then
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("BasePart") then
                if TransparencyStore[obj] == nil then
                    TransparencyStore[obj] = obj.LocalTransparencyModifier
                end
                obj.LocalTransparencyModifier = 0.65
            end
        end
    else
        for obj, val in pairs(TransparencyStore) do
            if obj and obj.Parent then
                pcall(function() obj.LocalTransparencyModifier = val end)
            end
        end
        TransparencyStore = {}
    end
end

-- ============================================================
-- INSTANT KILL / KILL AURA
-- ============================================================
local function fireKillAt(targetModel)
    local remote = lastCombatRemote
    local args   = lastCombatArgs
    if not remote or not args then
        for _, r in ipairs(allRemotes()) do
            if isCombatName(r.Name) then
                remote = r
                args = {targetModel, 999999}
                break
            end
        end
    end
    if not remote then
        log("kill: no combat remote found. fire once in-game first.")
        return false
    end

    local newArgs = {}
    local replacedTarget = false
    for i = 1, #args do
        local a = args[i]
        if type(a) == "number" then
            newArgs[i] = 999999
        elseif typeof(a) == "Instance" and targetModel and not replacedTarget then
            newArgs[i] = targetModel
            replacedTarget = true
        else
            newArgs[i] = a
        end
    end
    if targetModel and not replacedTarget then
        table.insert(newArgs, targetModel)
        table.insert(newArgs, 999999)
    end

    return fireSafe(remote, table.unpack(newArgs))
end

local function runKillAura()
    if not State.KillAura then return end
    local char = LocalPlayer.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    for _, m in ipairs(getZombies()) do
        local zhrp = m:FindFirstChild("HumanoidRootPart")
        if zhrp and (zhrp.Position - hrp.Position).Magnitude <= State.KillAuraRange then
            pcall(function() fireKillAt(m) end)
        end
    end
end

-- ============================================================
-- UNLOCK / MONEY FUZZER
-- ============================================================
local function fuzzUnlock()
    local remotes = allRemotes()
    local count = 0
    for _, r in ipairs(remotes) do
        if isUnlockName(r.Name) then
            for id = 1, 300 do
                pcall(function()
                    if r:IsA("RemoteEvent") then
                        r:FireServer(id)
                    else
                        r:InvokeServer(id)
                    end
                end)
            end
            count = count + 1
        end
    end
    log("unlock fuzzer fired on " .. count .. " remotes")
end

local function fuzzMoney()
    local remotes = allRemotes()
    local count = 0
    for _, r in ipairs(remotes) do
        if isMoneyName(r.Name) then
            for _, amount in ipairs({999999, 1000000, 2147483647}) do
                pcall(function()
                    if r:IsA("RemoteEvent") then
                        r:FireServer(amount)
                    else
                        r:InvokeServer(amount)
                    end
                end)
            end
            count = count + 1
        end
    end
    log("money fuzzer fired on " .. count .. " remotes")
end

-- ============================================================
-- MOVEMENT
-- ============================================================
local flyBV, flyGyro

local function setFlight(on)
    local char = LocalPlayer.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum then return end

    if on then
        hum.PlatformStand = true
        flyBV = Instance.new("BodyVelocity")
        flyBV.Name = "NX_FlyBV"
        flyBV.MaxForce = Vector3.new(1e5, 1e5, 1e5)
        flyBV.Velocity = Vector3.new(0, 50, 0)
        flyBV.Parent = hrp

        flyGyro = Instance.new("BodyGyro")
        flyGyro.Name = "NX_FlyGyro"
        flyGyro.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
        flyGyro.P = 10000
        flyGyro.Parent = hrp

        log("flight enabled")
    else
        hum.PlatformStand = false
        if flyBV then flyBV:Destroy(); flyBV = nil end
        if flyGyro then flyGyro:Destroy(); flyGyro = nil end
        log("flight disabled")
    end
end

local function updateFlight()
    if not State.Flight or not flyBV then return end
    local cam = Workspace.CurrentCamera
    if not cam then return end
    local move = Vector3.new()
    if UserInput:IsKeyDown(Enum.KeyCode.W) then move = move + cam.CFrame.LookVector end
    if UserInput:IsKeyDown(Enum.KeyCode.S) then move = move - cam.CFrame.LookVector end
    if UserInput:IsKeyDown(Enum.KeyCode.A) then move = move - cam.CFrame.RightVector end
    if UserInput:IsKeyDown(Enum.KeyCode.D) then move = move + cam.CFrame.RightVector end
    if UserInput:IsKeyDown(Enum.KeyCode.Space) then move = move + Vector3.new(0, 1, 0) end
    if UserInput:IsKeyDown(Enum.KeyCode.LeftShift) then move = move - Vector3.new(0, 1, 0) end
    flyBV.Velocity = move * 80 + Vector3.new(0, 8, 0)
    flyGyro.CFrame = cam.CFrame
end

local function setSpeed(on)
    local char = LocalPlayer.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    hum.WalkSpeed = on and State.SpeedValue or 16
end

local function teleportTo(pos)
    local char = LocalPlayer.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if hrp then hrp.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0)) end
end

local function teleportToMouse()
    local mouse = LocalPlayer:GetMouse()
    if mouse and mouse.Hit then
        teleportTo(mouse.Hit.Position)
        log("teleported to cursor")
    end
end

-- ============================================================
-- ANTI-AFK
-- ============================================================
local AntiAFKConn

local function setAntiAFK(on)
    if on then
        if AntiAFKConn then return end
        AntiAFKConn = LocalPlayer.Idled:Connect(function()
            pcall(function()
                game:GetService("VirtualUser"):CaptureController()
                game:GetService("VirtualUser"):ClickButton2(Vector2.new())
            end)
        end)
        log("anti-afk on")
    else
        if AntiAFKConn then AntiAFKConn:Disconnect(); AntiAFKConn = nil end
        log("anti-afk off")
    end
end

-- ============================================================
-- AUTO-DETECT
-- ============================================================
local AutoDetectConn

local function setAutoDetect(on)
    if on then
        if AutoDetectConn then return end
        AutoDetectConn = RunService.Heartbeat:Connect(function()
            if not State.AutoDetect then return end
            local char = LocalPlayer.Character
            if not char then return end
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if not hrp then return end
            local best, bestDist = nil, math.huge
            for _, m in ipairs(getZombies()) do
                local zhrp = m:FindFirstChild("HumanoidRootPart")
                if zhrp then
                    local d = (zhrp.Position - hrp.Position).Magnitude
                    if d < bestDist then best, bestDist = m, d end
                end
            end
            if best and bestDist <= State.KillAuraRange then
                pcall(function() fireKillAt(best) end)
            end
        end)
    else
        if AutoDetectConn then AutoDetectConn:Disconnect(); AutoDetectConn = nil end
    end
end

-- ============================================================
-- GLASS UI
-- ============================================================
local function parentGui()
    local ok, gui = pcall(function()
        if gethui then return gethui() end
        return game:GetService("CoreGui")
    end)
    if ok and gui then return gui end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local GlassBG   = Color3.fromRGB(16, 16, 26)
local GlassLine = Color3.fromRGB(255, 255, 255)
local Accent    = Color3.fromRGB(140, 100, 255)
local TextMain  = Color3.fromRGB(238, 238, 248)
local TextDim   = Color3.fromRGB(150, 150, 170)

local UI = {}
local CurrentTab = "esp"
local ContentFrame

local function makeStroke(parent, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color
    s.Thickness = thickness or 1
    s.Transparency = transparency or 0.6
    s.Parent = parent
    return s
end

local function makeLabel(parent, text, size, color)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Text = text
    l.TextColor3 = color or TextMain
    l.Font = Enum.Font.Gotham
    l.TextSize = size or 14
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.TextWrapped = true
    l.Size = UDim2.new(1, 0, 0, size or 14)
    l.Parent = parent
    return l
end

local function makeButton(parent, text, callback, height)
    local b = Instance.new("TextButton")
    b.BackgroundColor3 = Color3.fromRGB(30, 30, 46)
    b.BackgroundTransparency = 0.25
    b.BorderSizePixel = 0
    b.Text = text
    b.TextColor3 = TextMain
    b.Font = Enum.Font.GothamMedium
    b.TextSize = 14
    b.Size = UDim2.new(1, 0, 0, height or 34)
    b.AutoButtonColor = false
    b.Parent = parent
    makeStroke(b, Accent, 1, 0.7)
    b.MouseEnter:Connect(function()
        b.BackgroundColor3 = Color3.fromRGB(45, 40, 70)
    end)
    b.MouseLeave:Connect(function()
        b.BackgroundColor3 = Color3.fromRGB(30, 30, 46)
    end)
    b.MouseButton1Click:Connect(function()
        local ok, err = pcall(callback)
        if not ok then log("UI error: " .. tostring(err)) end
    end)
    return b
end

local function makeToggle(parent, label, key, callback)
    local row = Instance.new("Frame")
    row.BackgroundTransparency = 1
    row.Size = UDim2.new(1, 0, 0, 34)
    row.Parent = parent

    local lbl = makeLabel(row, label, 14)
    lbl.Size = UDim2.new(0.7, 0, 0, 34)
    lbl.Position = UDim2.new(0, 0, 0, 0)

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 64, 0, 26)
    btn.Position = UDim2.new(1, -64, 0, 4)
    btn.BackgroundColor3 = State[key] and Accent or Color3.fromRGB(50, 50, 70)
    btn.BackgroundTransparency = 0.2
    btn.BorderSizePixel = 0
    btn.Text = State[key] and "ON" or "OFF"
    btn.TextColor3 = TextMain
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 13
    btn.Parent = row
    makeStroke(btn, Accent, 1, 0.6)

    btn.MouseButton1Click:Connect(function()
        State[key] = not State[key]
        btn.Text = State[key] and "ON" or "OFF"
        btn.BackgroundColor3 = State[key] and Accent or Color3.fromRGB(50, 50, 70)
        if callback then
            local ok, err = pcall(callback, State[key])
            if not ok then log("toggle error: " .. tostring(err)) end
        end
        log(label .. " -> " .. tostring(State[key]))
    end)
    return row
end

local function makeSlider(parent, label, key, min, max, callback)
    local row = Instance.new("Frame")
    row.BackgroundTransparency = 1
    row.Size = UDim2.new(1, 0, 0, 48)
    row.Parent = parent

    local lbl = makeLabel(row, label .. ": " .. tostring(State[key]), 14)
    lbl.Size = UDim2.new(1, 0, 0, 18)

    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(1, 0, 0, 12)
    bar.Position = UDim2.new(0, 0, 0, 22)
    bar.BackgroundColor3 = Color3.fromRGB(40, 40, 58)
    bar.BorderSizePixel = 0
    bar.Parent = row

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new((State[key] - min) / (max - min), 0, 1, 0)
    fill.BackgroundColor3 = Accent
    fill.BorderSizePixel = 0
    fill.Parent = bar

    bar.InputBegan:Connect(function(io)
        if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
            local conn
            conn = UserInput.InputChanged:Connect(function(ic)
                if ic.UserInputType == Enum.UserInputType.MouseMovement or ic.UserInputType == Enum.UserInputType.Touch then
                    local rel = math.clamp((ic.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
                    local val = math.floor(min + (max - min) * rel)
                    State[key] = val
                    fill.Size = UDim2.new(rel, 0, 1, 0)
                    lbl.Text = label .. ": " .. tostring(val)
                    if callback then pcall(callback, val) end
                end
            end)
            UserInput.InputEnded:Connect(function(ie)
                if ie.UserInputType == Enum.UserInputType.MouseButton1 or ie.UserInputType == Enum.UserInputType.Touch then
                    if conn then conn:Disconnect() end
                end
            end)
        end
    end)
end

-- ------------------------------------------------------------
-- TAB RENDERERS
-- ------------------------------------------------------------
local TabBuilders = {}

TabBuilders.esp = function(parent)
    makeToggle(parent, "ESP Highlights", "ESP", function(on)
        if on then updateESP() else clearESP() end
    end)
    makeToggle(parent, "ESP Snaplines", "ESPLines", function() end)
    makeButton(parent, "Refresh ESP targets", function()
        updateESP()
        log("ESP refreshed")
    end)
end

TabBuilders.combat = function(parent)
    makeToggle(parent, "Kill Aura", "KillAura", function() end)
    makeSlider(parent, "Kill Aura Range", "KillAuraRange", 10, 200)
    makeButton(parent, "Instant Kill Nearest Zombie", function()
        local zombies = getZombies()
        if #zombies == 0 then log("no zombies"); return end
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local best, bestD = nil, math.huge
        for _, z in ipairs(zombies) do
            local zhrp = z:FindFirstChild("HumanoidRootPart")
            if zhrp then
                local d = (zhrp.Position - hrp.Position).Magnitude
                if d < bestD then best, bestD = z, d end
            end
        end
        if best then fireKillAt(best) end
    end)
    makeButton(parent, "Kill All Zombies (fire remote)", function()
        for _, z in ipairs(getZombies()) do
            pcall(function() fireKillAt(z) end)
        end
        log("kill-all fired")
    end)
    makeLabel(parent, SpyInstalled and "Remote spy: ACTIVE" or "Remote spy: NOT AVAILABLE", 12, SpyInstalled and Accent or Color3.fromRGB(255, 120, 120))
end

TabBuilders.detect = function(parent)
    makeToggle(parent, "Auto-Detect (auto-target nearest)", "AutoDetect", setAutoDetect)
    makeLabel(parent, "Scans zombies every heartbeat and fires the combat remote when in range.", 12, TextDim)
    makeButton(parent, "Scan Remotes (log names)", function()
        local remotes = allRemotes()
        local combat, unlock, money = 0, 0, 0
        for _, r in ipairs(remotes) do
            if isCombatName(r.Name) then combat = combat + 1 end
            if isUnlockName(r.Name) then unlock = unlock + 1 end
            if isMoneyName(r.Name) then money = money + 1 end
        end
        log(string.format("remotes: %d total | combat=%d unlock=%d money=%d", #remotes, combat, unlock, money))
    end)
end

TabBuilders.unlocks = function(parent)
    makeButton(parent, "Unlock All Skins / Weapons (fuzz)", function()
        fuzzUnlock()
    end)
    makeButton(parent, "Unlock All (aggressive, 1-500 IDs)", function()
        for _, r in ipairs(allRemotes()) do
            if isUnlockName(r.Name) then
                for id = 1, 500 do
                    pcall(function()
                        if r:IsA("RemoteEvent") then r:FireServer(id)
                        else r:InvokeServer(id) end
                    end)
                end
            end
        end
        log("aggressive unlock fuzz complete")
    end)
    makeLabel(parent, "Fires any remote with unlock/purchase/equip/skin/weapon/buy in its name. Server validation may limit results.", 12, TextDim)
end

TabBuilders.movement = function(parent)
    makeToggle(parent, "Flight", "Flight", setFlight)
    makeToggle(parent, "Speed Boost", "Speed", setSpeed)
    makeSlider(parent, "WalkSpeed", "SpeedValue", 16, 300, function(v)
        if State.Speed then setSpeed(true) end
    end)
    makeButton(parent, "Teleport to Mouse Cursor", teleportToMouse)
    makeButton(parent, "Teleport to Random Zombie", function()
        local zs = getZombies()
        if #zs == 0 then log("no zombies"); return end
        local z = zs[math.random(1, #zs)]
        local hrp = z:FindFirstChild("HumanoidRootPart")
        if hrp then teleportTo(hrp.Position); log("teleported to zombie") end
    end)
end

TabBuilders.economy = function(parent)
    makeButton(parent, "Fuzz Money Remotes (999999)", function()
        fuzzMoney()
    end)
    makeButton(parent, "Fuzz All Numeric Args on Money Remotes", function()
        for _, r in ipairs(allRemotes()) do
            if isMoneyName(r.Name) then
                for _, v in ipairs({999999, 1000000, 999999999, -1}) do
                    pcall(function()
                        if r:IsA("RemoteEvent") then r:FireServer(v)
                        else r:InvokeServer(v) end
                    end)
                end
            end
        end
        log("money arg fuzz complete")
    end)
    makeLabel(parent, "Targets remotes named money/credit/cash/coin/currency/wallet/balance.", 12, TextDim)
end

TabBuilders.misc = function(parent)
    makeToggle(parent, "Transparent World (see-through)", "Transparent", function(on)
        setTransparent(on)
    end)
    makeToggle(parent, "Anti-AFK", "AntiAFK", setAntiAFK)
    makeButton(parent, "Fullbright", function()
        Lighting.Brightness = 2
        Lighting.Ambient = Color3.fromRGB(200, 200, 200)
        log("fullbright applied")
    end)
    makeButton(parent, "Clear ESP Objects", function()
        clearESP()
        log("ESP objects cleared")
    end)
end

TabBuilders.audit = function(parent)
    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, 0, 1, 0)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 4
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.Parent = parent

    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 4)
    layout.Parent = scroll

    AuditRebuild = function()
        if not scroll.Parent then return end
        for _, c in ipairs(scroll:GetChildren()) do
            if c:IsA("TextLabel") then c:Destroy() end
        end
        for _, line in ipairs(AuditLogs) do
            local l = Instance.new("TextLabel")
            l.BackgroundTransparency = 1
            l.Text = line
            l.TextColor3 = TextDim
            l.Font = Enum.Font.Code
            l.TextSize = 12
            l.TextWrapped = true
            l.Size = UDim2.new(1, -8, 0, 16)
            l.TextXAlignment = Enum.TextXAlignment.Left
            l.Parent = scroll
        end
        scroll.CanvasPosition = Vector2.new(0, math.max(0, scroll.AbsoluteCanvasSize.Y - scroll.AbsoluteWindowSize.Y))
    end
    AuditRebuild()
end

TabBuilders.account = function(parent)
    makeLabel(parent, "License Key: " .. (Session.key or "N/A"), 14, Accent)
    makeLabel(parent, "Tier: " .. (Session.entry and Session.entry.tier or "N/A"), 13, TextMain)
    makeLabel(parent, "Expires: " .. (Session.entry and Session.entry.expires or "N/A"), 13, TextMain)
    makeLabel(parent, "HWID: " .. HWID, 11, TextDim)
    makeLabel(parent, "Key URL: " .. CONFIG.KEY_URL, 10, TextDim)
    makeButton(parent, "Copy Key to Clipboard", function()
        if setclipboard and Session.key then
            setclipboard(Session.key)
            log("key copied")
        else
            log("clipboard not available")
        end
    end)
    makeButton(parent, "Reload Key Database", function()
        local db, err = fetchKeyDB()
        if db then
            Session.db = db
            local ok, entry, reason = validateKey(Session.key, db)
            if ok then
                Session.entry = entry
                log("key DB reloaded, key valid")
            else
                log("key DB reloaded, key invalid: " .. tostring(reason))
            end
        else
            log("key DB reload failed: " .. tostring(err))
        end
    end)
end

-- ------------------------------------------------------------
-- BUILD UI
-- ------------------------------------------------------------
local function buildUI()
    local gui = Instance.new("ScreenGui")
    gui.Name = "NX_CHEAT_ENGINE"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = parentGui()

    local main = Instance.new("Frame")
    main.Name = "Main"
    main.Size = UDim2.new(0, 720, 0, 500)
    main.Position = UDim2.new(0.5, -360, 0.5, -250)
    main.BackgroundColor3 = GlassBG
    main.BackgroundTransparency = 0.22
    main.BorderSizePixel = 0
    main.Active = true
    main.Draggable = true
    main.Parent = gui
    makeStroke(main, GlassLine, 1, 0.75)

    if UIBlur then
        pcall(function() UIBlur(main) end)
    end

    local title = Instance.new("TextLabel")
    title.BackgroundTransparency = 1
    title.Text = CONFIG.TITLE
    title.TextColor3 = Accent
    title.Font = Enum.Font.GothamBlack
    title.TextSize = 18
    title.Size = UDim2.new(0, 300, 0, 40)
    title.Position = UDim2.new(0, 18, 0, 8)
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = main

    local ver = Instance.new("TextLabel")
    ver.BackgroundTransparency = 1
    ver.Text = "v" .. CONFIG.VERSION
    ver.TextColor3 = TextDim
    ver.Font = Enum.Font.Gotham
    ver.TextSize = 12
    ver.Size = UDim2.new(0, 60, 0, 20)
    ver.Position = UDim2.new(1, -78, 0, 16)
    ver.Parent = main

    local side = Instance.new("Frame")
    side.Size = UDim2.new(0, 150, 1, -52)
    side.Position = UDim2.new(0, 0, 0, 44)
    side.BackgroundTransparency = 1
    side.Parent = main

    local sideLayout = Instance.new("UIListLayout")
    sideLayout.SortOrder = Enum.SortOrder.LayoutOrder
    sideLayout.Padding = UDim.new(0, 4)
    sideLayout.Parent = side

    ContentFrame = Instance.new("Frame")
    ContentFrame.Size = UDim2.new(1, -166, 1, -52)
    ContentFrame.Position = UDim2.new(0, 158, 0, 44)
    ContentFrame.BackgroundTransparency = 1
    ContentFrame.Parent = main

    local contentLayout = Instance.new("UIListLayout")
    contentLayout.SortOrder = Enum.SortOrder.LayoutOrder
    contentLayout.Padding = UDim.new(0, 6)
    contentLayout.Parent = ContentFrame

    local tabs = {
        {"esp", "ESP"},
        {"combat", "Combat"},
        {"detect", "Auto-Detect"},
        {"unlocks", "Unlocks"},
        {"movement", "Movement"},
        {"economy", "Economy"},
        {"misc", "Misc"},
        {"audit", "Audit Log"},
        {"account", "Account"},
    }

    local tabButtons = {}
    local function selectTab(id)
        CurrentTab = id
        for _, c in ipairs(ContentFrame:GetChildren()) do
            if c ~= contentLayout then c:Destroy() end
        end
        local builder = TabBuilders[id]
        if builder then
            local holder = Instance.new("Frame")
            holder.Size = UDim2.new(1, 0, 1, 0)
            holder.BackgroundTransparency = 1
            holder.Parent = ContentFrame

            local holderLayout = Instance.new("UIListLayout")
            holderLayout.SortOrder = Enum.SortOrder.LayoutOrder
            holderLayout.Padding = UDim.new(0, 6)
            holderLayout.Parent = holder

            builder(holder)
        end
        for id2, btn in pairs(tabButtons) do
            btn.BackgroundColor3 = (id2 == id) and Accent or Color3.fromRGB(26, 26, 40)
            btn.BackgroundTransparency = (id2 == id) and 0.35 or 0.5
        end
    end

    local order = 0
    for _, t in ipairs(tabs) do
        local id, label = t[1], t[2]
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -8, 0, 34)
        btn.Position = UDim2.new(0, 4, 0, 0)
        btn.BackgroundColor3 = Color3.fromRGB(26, 26, 40)
        btn.BackgroundTransparency = 0.5
        btn.BorderSizePixel = 0
        btn.Text = label
        btn.TextColor3 = TextMain
        btn.Font = Enum.Font.GothamMedium
        btn.TextSize = 14
        btn.AutoButtonColor = false
        btn.LayoutOrder = order
        order = order + 1
        btn.Parent = side
        makeStroke(btn, Accent, 1, 0.8)
        btn.MouseButton1Click:Connect(function() selectTab(id) end)
        tabButtons[id] = btn
    end

    selectTab("esp")
    log("NX CHEAT ENGINE loaded")
end

-- ============================================================
-- LICENSE GATE UI
-- ============================================================
local function showKeyGate(reason)
    local gui = Instance.new("ScreenGui")
    gui.Name = "NX_KEY_GATE"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = parentGui()

    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 360, 0, 220)
    frame.Position = UDim2.new(0.5, -180, 0.5, -110)
    frame.BackgroundColor3 = GlassBG
    frame.BackgroundTransparency = 0.18
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.Draggable = true
    frame.Parent = gui
    makeStroke(frame, GlassLine, 1, 0.7)

    if UIBlur then pcall(function() UIBlur(frame) end) end

    local title = Instance.new("TextLabel")
    title.BackgroundTransparency = 1
    title.Text = CONFIG.TITLE
    title.TextColor3 = Accent
    title.Font = Enum.Font.GothamBlack
    title.TextSize = 20
    title.Size = UDim2.new(1, 0, 0, 36)
    title.Position = UDim2.new(0, 0, 0, 14)
    title.Parent = frame

    local sub = Instance.new("TextLabel")
    sub.BackgroundTransparency = 1
    sub.Text = "Enter license key" .. (reason and (" (" .. reason .. ")") or "")
    sub.TextColor3 = TextDim
    sub.Font = Enum.Font.Gotham
    sub.TextSize = 13
    sub.Size = UDim2.new(1, 0, 0, 22)
    sub.Position = UDim2.new(0, 0, 0, 48)
    sub.Parent = frame

    local box = Instance.new("TextBox")
    box.Size = UDim2.new(1, -40, 0, 36)
    box.Position = UDim2.new(0, 20, 0, 84)
    box.BackgroundColor3 = Color3.fromRGB(30, 30, 46)
    box.BackgroundTransparency = 0.3
    box.BorderSizePixel = 0
    box.Text = ""
    box.PlaceholderText = "NX-XXXX-XXXX"
    box.TextColor3 = TextMain
    box.Font = Enum.Font.Code
    box.TextSize = 15
    box.Parent = frame
    makeStroke(box, Accent, 1, 0.6)

    local status = Instance.new("TextLabel")
    status.BackgroundTransparency = 1
    status.Text = ""
    status.TextColor3 = Color3.fromRGB(255, 100, 100)
    status.Font = Enum.Font.Gotham
    status.TextSize = 12
    status.Size = UDim2.new(1, 0, 0, 18)
    status.Position = UDim2.new(0, 0, 0, 126)
    status.Parent = frame

    local submit = Instance.new("TextButton")
    submit.Size = UDim2.new(1, -40, 0, 38)
    submit.Position = UDim2.new(0, 20, 0, 158)
    submit.BackgroundColor3 = Accent
    submit.BackgroundTransparency = 0.25
    submit.BorderSizePixel = 0
    submit.Text = "AUTHENTICATE"
    submit.TextColor3 = Color3.fromRGB(255, 255, 255)
    submit.Font = Enum.Font.GothamBold
    submit.TextSize = 14
    submit.Parent = frame
    makeStroke(submit, Accent, 1, 0.5)

    submit.MouseButton1Click:Connect(function()
        local key = box.Text:gsub("%s+", "")
        if #key < 4 then
            status.TextColor3 = Color3.fromRGB(255, 100, 100)
            status.Text = "key too short"
            return
        end
        status.TextColor3 = TextDim
        status.Text = "checking..."
        local db, err = fetchKeyDB()
        if not db then
            status.TextColor3 = Color3.fromRGB(255, 100, 100)
            status.Text = "db fetch failed: " .. tostring(err)
            return
        end
        local ok, entry, reason2 = validateKey(key, db)
        if ok then
            Session.key = key
            Session.entry = entry
            Session.db = db
            status.TextColor3 = Accent
            status.Text = "accepted — loading"
            task.wait(0.4)
            gui:Destroy()
            buildUI()
        else
            status.TextColor3 = Color3.fromRGB(255, 100, 100)
            status.Text = "rejected: " .. tostring(reason2)
        end
    end)
end

-- ============================================================
-- MAIN LOOPS
-- ============================================================
RunService.RenderStepped:Connect(function()
    if not Session.key then return end
    pcall(updateESP)
    pcall(updateFlight)
end)

RunService.Heartbeat:Connect(function()
    if not Session.key then return end
    pcall(runKillAura)
    pcall(function()
        if State.InstantKill then
            local char = LocalPlayer.Character
            if char then
                local hrp = char:FindFirstChild("HumanoidRootPart")
                if hrp then
                    for _, z in ipairs(getZombies()) do
                        local zhrp = z:FindFirstChild("HumanoidRootPart")
                        if zhrp and (zhrp.Position - hrp.Position).Magnitude < 50 then
                            pcall(function() fireKillAt(z) end)
                        end
                    end
                end
            end
        end
    end)
end)

-- ============================================================
-- BOOT
-- ============================================================
showKeyGate()

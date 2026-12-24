
--==================================================
-- PFixLag Panel v2.0
-- Local Graphics Optimizer
--==================================================

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")
local Terrain = Workspace:FindFirstChildOfClass("Terrain")

-- Remove previous UI
local OldUI = PlayerGui:FindFirstChild("PFixLagUI")
if OldUI then OldUI:Destroy() end

local Enabled = false
local Busy = false
local Connection

-- Backup properties
local Backup = {}

local function saveSet(obj, property, value)
    if not obj or not obj.Parent then return end

    Backup[obj] = Backup[obj] or {}

    if Backup[obj][property] == nil then
        local success, original = pcall(function()
            return obj[property]
        end)

        if not success then return end
        Backup[obj][property] = original
    end

    pcall(function()
        obj[property] = value
    end)
end

local function restoreAll()
    for obj, properties in pairs(Backup) do
        if obj and obj.Parent then
            for property, original in pairs(properties) do
                pcall(function()
                    obj[property] = original
                end)
            end
        end
    end

    table.clear(Backup)
end

-- Detect weather-related objects
local function isWeather(obj)
    local current = obj

    for _ = 1, 6 do
        if not current then break end

        local name = string.lower(current.Name)

        if name:find("rain")
        or name:find("mua")
        or name:find("weather")
        or name:find("storm")
        or name:find("snow") then
            return true
        end

        current = current.Parent
    end

    return false
end

-- Optimize individual objects
local function optimizeObject(obj)
    if not Enabled then return end

    if obj:IsA("BasePart") then
        saveSet(obj, "CastShadow", false)

    elseif obj:IsA("Decal") or obj:IsA("Texture") then
        saveSet(obj, "Transparency", 1)

    elseif obj:IsA("ParticleEmitter")
        or obj:IsA("Trail")
        or obj:IsA("Beam")
        or obj:IsA("Fire")
        or obj:IsA("Smoke")
        or obj:IsA("Sparkles") then

        if isWeather(obj) then
            saveSet(obj, "Enabled", false)
        end
    end
end

-- Main optimizer
local function enableOptimizer()
    if Enabled or Busy then return end
    Busy = true
    Enabled = true

    -- Lighting
    saveSet(Lighting, "GlobalShadows", false)
    saveSet(Lighting, "FogStart", 0)
    saveSet(Lighting, "FogEnd", 1000000)

    -- Post processing
    for _, obj in ipairs(Lighting:GetChildren()) do
        if obj:IsA("PostEffect") then
            saveSet(obj, "Enabled", false)

        elseif obj:IsA("Atmosphere") then
            saveSet(obj, "Density", 0)
            saveSet(obj, "Haze", 0)
            saveSet(obj, "Glare", 0)
        end
    end

    -- Terrain
    if Terrain then
        saveSet(Terrain, "WaterWaveSize", 0)
        saveSet(Terrain, "WaterWaveSpeed", 0)
        saveSet(Terrain, "WaterReflectance", 0)

        for _, obj in ipairs(Terrain:GetChildren()) do
            if obj:IsA("Clouds") then
                saveSet(obj, "Enabled", false)
            end
        end
    end

    -- Workspace scan (batched)
    local objects = Workspace:GetDescendants()

    for i, obj in ipairs(objects) do
        optimizeObject(obj)

        if i % 250 == 0 then
            task.wait()
        end
    end

    -- Handle newly spawned objects
    Connection = Workspace.DescendantAdded:Connect(function(obj)
        if Enabled then
            task.defer(optimizeObject, obj)
        end
    end)

    Busy = false
end

local function disableOptimizer()
    if not Enabled or Busy then return end
    Busy = true
    Enabled = false

    if Connection then
        Connection:Disconnect()
        Connection = nil
    end

    restoreAll()
    Busy = false
end

--==================================================
-- UI
--==================================================

local Gui = Instance.new("ScreenGui")
Gui.Name = "PFixLagUI"
Gui.ResetOnSpawn = false
Gui.IgnoreGuiInset = true
Gui.DisplayOrder = 999
Gui.Parent = PlayerGui

local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"
Panel.Size = UDim2.fromOffset(280, 58)
Panel.Position = UDim2.new(0.5, 0, 1, -24)
Panel.AnchorPoint = Vector2.new(0.5, 1)
Panel.BackgroundColor3 = Color3.fromRGB(20, 21, 25)
Panel.BorderSizePixel = 0
Panel.Parent = Gui

local Corner = Instance.new("UICorner")
Corner.CornerRadius = UDim.new(0, 12)
Corner.Parent = Panel

local Stroke = Instance.new("UIStroke")
Stroke.Color = Color3.fromRGB(65, 68, 77)
Stroke.Thickness = 1.2
Stroke.Parent = Panel

-- Logo
local Logo = Instance.new("TextLabel")
Logo.Size = UDim2.fromOffset(72, 30)
Logo.Position = UDim2.fromOffset(12, 7)
Logo.BackgroundTransparency = 1
Logo.Text = "PFixLg"
Logo.TextColor3 = Color3.fromRGB(90, 220, 155)
Logo.Font = Enum.Font.GothamBlack
Logo.TextSize = 19
Logo.Parent = Panel

-- Name
local Title = Instance.new("TextLabel")
Title.Size = UDim2.fromOffset(110, 20)
Title.Position = UDim2.fromOffset(12, 32)
Title.BackgroundTransparency = 1
Title.Text = "PFixLag Panel"
Title.TextColor3 = Color3.fromRGB(220, 220, 225)
Title.Font = Enum.Font.GothamMedium
Title.TextSize = 11
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Panel

-- Toggle
local Button = Instance.new("TextButton")
Button.Size = UDim2.fromOffset(70, 34)
Button.Position = UDim2.new(1, -82, 0.5, -17)
Button.BackgroundColor3 = Color3.fromRGB(42, 44, 50)
Button.Text = "OFF"
Button.TextColor3 = Color3.fromRGB(230, 230, 230)
Button.Font = Enum.Font.GothamBold
Button.TextSize = 13
Button.AutoButtonColor = true
Button.Parent = Panel

local ButtonCorner = Instance.new("UICorner")
ButtonCorner.CornerRadius = UDim.new(0, 8)
ButtonCorner.Parent = Button

-- Toggle behavior
local function updateUI()
    if Enabled then
        Button.Text = "ON"
        Button.BackgroundColor3 = Color3.fromRGB(20, 130, 82)
        Stroke.Color = Color3.fromRGB(55, 200, 135)
    else
        Button.Text = "OFF"
        Button.BackgroundColor3 = Color3.fromRGB(42, 44, 50)
        Stroke.Color = Color3.fromRGB(65, 68, 77)
    end
end

Button.MouseButton1Click:Connect(function()
    if Busy then return end

    if Enabled then
        disableOptimizer()
    else
        enableOptimizer()
    end

    updateUI()
end)

print("[PFixLag] Panel v2.0 loaded
  Made by @puntech.user")

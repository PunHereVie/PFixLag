
--========================================================
-- PFixLag v3.0 ULTIMATE
-- Local Graphics Optimization
-- Designed for Roblox Studio experiences
--========================================================

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")

--========================================================
-- CONFIG
--========================================================

local CONFIG = {
    Name = "PFixLag Panel",
    Logo = "PFixLg",
    Version = "3.0",

    Background = Color3.fromRGB(18, 19, 23),
    Surface = Color3.fromRGB(29, 31, 37),
    Accent = Color3.fromRGB(65, 210, 150),
    Text = Color3.fromRGB(240, 240, 245),
}

local Profiles = {
    Balanced = {
        Shadows = false,
        PostEffects = false,
        Particles = true,
        Terrain = true,
    },

    Performance = {
        Shadows = false,
        PostEffects = false,
        Particles = false,
        Terrain = true,
    },

    Extreme = {
        Shadows = false,
        PostEffects = false,
        Particles = false,
        Terrain = false,
    },
}

--========================================================
-- CLEAN OLD UI
--========================================================

local OldUI = PlayerGui:FindFirstChild("PFixLagUI")

if OldUI then
    OldUI:Destroy()
end

--========================================================
-- STATE
--========================================================

local Enabled = false
local Busy = false
local ProfileIndex = 1

local ProfileNames = {
    "Balanced",
    "Performance",
    "Extreme",
}

local Backup = {}
local Connections = {}

local function saveProperty(object, property, value)
    if not object then return end

    Backup[object] = Backup[object] or {}

    if Backup[object][property] == nil then
        local success, original = pcall(function()
            return object[property]
        end)

        if not success then return end

        Backup[object][property] = original
    end

    pcall(function()
        object[property] = value
    end)
end

local function restoreAll()
    for object, properties in pairs(Backup) do
        for property, original in pairs(properties) do
            pcall(function()
                if object then
                    object[property] = original
                end
            end)
        end
    end

    table.clear(Backup)
end

--========================================================
-- OPTIMIZER
--========================================================

local function optimizeLighting(profile)
    local settings = Profiles[profile]

    if not settings then return end

    saveProperty(
        Lighting,
        "GlobalShadows",
        settings.Shadows
    )

    for _, object in ipairs(Lighting:GetChildren()) do

        if object:IsA("PostEffect")
            and not settings.PostEffects then

            saveProperty(object, "Enabled", false)

        elseif object:IsA("Atmosphere")
            and profile == "Extreme" then

            saveProperty(object, "Density", 0)
            saveProperty(object, "Haze", 0)
            saveProperty(object, "Glare", 0)
        end
    end
end

local function optimizeTerrain(profile)
    local settings = Profiles[profile]

    if not settings or not settings.Terrain then
        return
    end

    local terrain = Workspace:FindFirstChildOfClass("Terrain")

    if not terrain then return end

    saveProperty(terrain, "WaterWaveSize", 0)
    saveProperty(terrain, "WaterWaveSpeed", 0)
    saveProperty(terrain, "WaterReflectance", 0)

    for _, object in ipairs(terrain:GetChildren()) do
        if object:IsA("Clouds") then
            saveProperty(object, "Enabled", false)
        end
    end
end

local function optimizeObject(object, profile)
    if not Enabled then return end

    local settings = Profiles[profile]

    if not settings then return end

    if object:IsA("BasePart") then

        if not settings.Shadows then
            saveProperty(object, "CastShadow", false)
        end

    elseif not settings.Particles then

        if object:IsA("ParticleEmitter")
            or object:IsA("Trail")
            or object:IsA("Beam")
            or object:IsA("Fire")
            or object:IsA("Smoke")
            or object:IsA("Sparkles") then

            saveProperty(object, "Enabled", false)
        end
    end
end

--========================================================
-- CONNECTION MANAGEMENT
--========================================================

local function disconnectAll()
    for _, connection in ipairs(Connections) do
        connection:Disconnect()
    end

    table.clear(Connections)
end

local function applyOptimization()
    if Busy then return end

    Busy = true
    Enabled = true

    local profile = ProfileNames[ProfileIndex]

    optimizeLighting(profile)
    optimizeTerrain(profile)

    local objects = Workspace:GetDescendants()

    for index, object in ipairs(objects) do
        optimizeObject(object, profile)

        if index % 300 == 0 then
            task.wait()
        end
    end

    table.insert(
        Connections,
        Workspace.DescendantAdded:Connect(function(object)
            if Enabled then
                task.defer(function()
                    if Enabled then
                        optimizeObject(
                            object,
                            ProfileNames[ProfileIndex]
                        )
                    end
                end)
            end
        end)
    )

    table.insert(
        Connections,
        Lighting.ChildAdded:Connect(function(object)
            if Enabled then
                task.defer(function()
                    if Enabled then
                        optimizeLighting(
                            ProfileNames[ProfileIndex]
                        )
                    end
                end)
            end
        end)
    )

    Busy = false
end

local function disableOptimization()
    if Busy or not Enabled then return end

    Busy = true
    Enabled = false

    disconnectAll()
    restoreAll()

    Busy = false
end

local function toggleOptimization()
    if Busy then return end

    if Enabled then
        disableOptimization()
    else
        applyOptimization()
    end
end

local function changeProfile()
    if Busy then return end

    ProfileIndex += 1

    if ProfileIndex > #ProfileNames then
        ProfileIndex = 1
    end

    if Enabled then
        disableOptimization()
        applyOptimization()
    end
end

--========================================================
-- UI
--========================================================

local Gui = Instance.new("ScreenGui")
Gui.Name = "PFixLagUI"
Gui.ResetOnSpawn = false
Gui.DisplayOrder = 100
Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
Gui.Parent = PlayerGui

local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"
Panel.Size = UDim2.fromOffset(300, 120)
Panel.Position = UDim2.new(0.5, -150, 0.8, 0)
Panel.BackgroundColor3 = CONFIG.Background
Panel.BorderSizePixel = 0
Panel.Parent = Gui

local Corner = Instance.new("UICorner")
Corner.CornerRadius = UDim.new(0, 14)
Corner.Parent = Panel

local Stroke = Instance.new("UIStroke")
Stroke.Color = CONFIG.Surface
Stroke.Thickness = 1.5
Stroke.Parent = Panel

-- Header

local Logo = Instance.new("TextLabel")
Logo.Size = UDim2.new(1, -20, 0, 28)
Logo.Position = UDim2.fromOffset(12, 7)
Logo.BackgroundTransparency = 1
Logo.Text = CONFIG.Logo
Logo.TextColor3 = CONFIG.Accent
Logo.Font = Enum.Font.GothamBlack
Logo.TextSize = 20
Logo.TextXAlignment = Enum.TextXAlignment.Left
Logo.Parent = Panel

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -20, 0, 18)
Title.Position = UDim2.fromOffset(12, 34)
Title.BackgroundTransparency = 1
Title.Text = CONFIG.Name .. "  v" .. CONFIG.Version
Title.TextColor3 = CONFIG.Text
Title.Font = Enum.Font.Gotham
Title.TextSize = 11
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Panel

-- Profile Button

local ProfileButton = Instance.new("TextButton")
ProfileButton.Size = UDim2.fromOffset(130, 34)
ProfileButton.Position = UDim2.fromOffset(12, 72)
ProfileButton.BackgroundColor3 = CONFIG.Surface
ProfileButton.TextColor3 = CONFIG.Text
ProfileButton.Font = Enum.Font.GothamBold
ProfileButton.TextSize = 11
ProfileButton.Text = "MODE: BALANCED"
ProfileButton.Parent = Panel

local ProfileCorner = Instance.new("UICorner")
ProfileCorner.CornerRadius = UDim.new(0, 8)
ProfileCorner.Parent = ProfileButton

-- Toggle Button

local ToggleButton = Instance.new("TextButton")
ToggleButton.Size = UDim2.fromOffset(130, 34)
ToggleButton.Position = UDim2.fromOffset(158, 72)
ToggleButton.BackgroundColor3 = CONFIG.Surface
ToggleButton.TextColor3 = CONFIG.Text
ToggleButton.Font = Enum.Font.GothamBold
ToggleButton.TextSize = 13
ToggleButton.Text = "OFF"
ToggleButton.Parent = Panel

local ToggleCorner = Instance.new("UICorner")
ToggleCorner.CornerRadius = UDim.new(0, 8)
ToggleCorner.Parent = ToggleButton

-- Status

local Status = Instance.new("TextLabel")
Status.Size = UDim2.new(1, -24, 0, 15)
Status.Position = UDim2.fromOffset(12, 108)
Status.BackgroundTransparency = 1
Status.Text = "System ready"
Status.TextColor3 = Color3.fromRGB(150, 155, 165)
Status.Font = Enum.Font.Gotham
Status.TextSize = 9
Status.TextXAlignment = Enum.TextXAlignment.Left
Status.Parent = Panel

--========================================================
-- UI UPDATE
--========================================================

local function updateUI()
    local profile = ProfileNames[ProfileIndex]

    ProfileButton.Text = "MODE: " .. string.upper(profile)

    if Enabled then
        ToggleButton.Text = "ON"
        ToggleButton.BackgroundColor3 =
            Color3.fromRGB(25, 115, 80)

        Status.Text = "Optimization active"
        Status.TextColor3 = CONFIG.Accent
        Stroke.Color = CONFIG.Accent
    else
        ToggleButton.Text = "OFF"
        ToggleButton.BackgroundColor3 = CONFIG.Surface

        Status.Text = "System ready"
        Status.TextColor3 = Color3.fromRGB(150, 155, 165)
        Stroke.Color = CONFIG.Surface
    end
end

ToggleButton.MouseButton1Click:Connect(function()
    toggleOptimization()
    updateUI()
end)

ProfileButton.MouseButton1Click:Connect(function()
    changeProfile()
    updateUI()
end)

--========================================================
-- DRAG SUPPORT (MOUSE + TOUCH)
--========================================================

local UserInputService =
    game:GetService("UserInputService")

local dragging = false
local dragStart
local startPosition
local dragInput

local function updateDrag(input)
    local delta = input.Position - dragStart

    Panel.Position = UDim2.new(
        startPosition.X.Scale,
        startPosition.X.Offset + delta.X,
        startPosition.Y.Scale,
        startPosition.Y.Offset + delta.Y
    )
end

Panel.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then

        dragging = true
        dragStart = input.Position
        startPosition = Panel.Position

        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end
end)

Panel.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch then

        dragInput = input
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if dragging and input == dragInput then
        updateDrag(input)
    end
end)

--========================================================
-- CLEANUP
--========================================================

Gui.Destroying:Connect(function()
    if Enabled then
        disableOptimization()
    end

    disconnectAll()
    restoreAll()
end)

updateUI()

print("[PFixLag] Ultimate v3.0 initialized")

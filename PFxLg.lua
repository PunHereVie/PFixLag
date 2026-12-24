--========================================================
-- PFixLag Ultimate v5.1
-- Local Graphics Optimizer (Executor + Studio)
--========================================================

if not game:IsLoaded() then
	pcall(function()
		game.Loaded:Wait()
	end)
end

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local CoreGui = game:GetService("CoreGui")

local Player = Players.LocalPlayer or Players.PlayerAdded:Wait()
local PlayerGui = Player:WaitForChild("PlayerGui")

local function clearTable(t)
	if table.clear then
		table.clear(t)
	else
		for k in pairs(t) do
			t[k] = nil
		end
	end
end

local function getGuiParent()
	local okHui, hui = pcall(function()
		return gethui and gethui()
	end)
	if okHui and typeof(hui) == "Instance" then
		return hui
	end

	local okCore, core = pcall(function()
		return CoreGui
	end)
	if okCore and typeof(core) == "Instance" then
		return core
	end

	return PlayerGui
end

local function protectGui(gui)
	pcall(function()
		if syn and syn.protect_gui then
			syn.protect_gui(gui)
		elseif protectgui then
			protectgui(gui)
		end
	end)
end

--========================================================
-- CONFIGURATION
--========================================================

local CONFIG = {
	Name = "PFixLag Panel",
	Logo = "PFixLg",
	Version = "5.1",

	Background = Color3.fromRGB(15, 17, 21),
	Surface = Color3.fromRGB(25, 28, 34),
	Surface2 = Color3.fromRGB(34, 38, 45),

	Accent = Color3.fromRGB(77, 215, 153),
	Warn = Color3.fromRGB(235, 190, 90),
	Text = Color3.fromRGB(240, 242, 245),
	Muted = Color3.fromRGB(145, 151, 162),
	Danger = Color3.fromRGB(235, 85, 85),

	SquareParticleTexture = "",
	ParticleRateMultiplier = 0.25,
	ParticleLifetimeMultiplier = 0.5,
	DistantDetailDistance = 180,
	ScanBatch = 300,
	MaxFPSMode = false,
}

--========================================================
-- STATE
--========================================================

local Enabled = false
local Busy = false
local Minimized = false
local Destroying = false
local OptimizedCount = 0

local Backup = {}
local Connections = {}
local updateUI

local function connect(signal, callback)
	local ok, connection = pcall(function()
		return signal:Connect(callback)
	end)
	if ok and connection then
		table.insert(Connections, connection)
		return connection
	end
	return nil
end

local function disconnectConnections()
	for _, connection in ipairs(Connections) do
		if connection and connection.Connected then
			pcall(function()
				connection:Disconnect()
			end)
		end
	end
	clearTable(Connections)
end

--========================================================
-- PROPERTY BACKUP / RESTORE
--========================================================

local function setProperty(object, property, value)
	if not object or typeof(object) ~= "Instance" or not object.Parent then
		return
	end

	Backup[object] = Backup[object] or {}

	if Backup[object][property] == nil then
		local ok, original = pcall(function()
			return object[property]
		end)
		if not ok then
			return
		end
		Backup[object][property] = original
	end

	pcall(function()
		object[property] = value
	end)
end

local function restoreAll()
	for object, properties in pairs(Backup) do
		if typeof(object) == "Instance" and object.Parent then
			for property, original in pairs(properties) do
				pcall(function()
					object[property] = original
				end)
			end
		end
	end
	clearTable(Backup)
	OptimizedCount = 0
end

--========================================================
-- OPTIMIZERS
--========================================================

local function optimizeTerrain()
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if not terrain then
		return
	end

	setProperty(terrain, "Decoration", false)
	setProperty(terrain, "WaterWaveSize", 0)
	setProperty(terrain, "WaterWaveSpeed", 0)
	setProperty(terrain, "WaterReflectance", 0)
	if CONFIG.MaxFPSMode then
		setProperty(terrain, "WaterTransparency", 1)
	end
end

local function optimizeLighting(object)
	if not object then
		return
	end

	if object:IsA("PostEffect") then
		setProperty(object, "Enabled", false)
	elseif object:IsA("Atmosphere") then
		setProperty(object, "Density", 0)
		setProperty(object, "Haze", 0)
		setProperty(object, "Glare", 0)
	elseif object:IsA("Clouds") then
		setProperty(object, "Cover", 0)
		setProperty(object, "Density", 0)
	elseif object:IsA("Light") then
		setProperty(object, "Shadows", false)
	end
end

local function optimizeLightingAll()
	setProperty(Lighting, "GlobalShadows", false)
	if CONFIG.MaxFPSMode then
		setProperty(Lighting, "EnvironmentSpecularScale", 0)
		setProperty(Lighting, "EnvironmentDiffuseScale", 0)
	end

	for _, object in ipairs(Lighting:GetDescendants()) do
		optimizeLighting(object)
	end

	local camera = Workspace.CurrentCamera
	if camera then
		for _, object in ipairs(camera:GetDescendants()) do
			optimizeLighting(object)
		end
	end
end

local function optimizeTexture(object)
	if object:IsA("Decal") or object:IsA("Texture") then
		setProperty(object, "Transparency", 1)
	elseif object:IsA("MeshPart") then
		setProperty(object, "TextureID", "")
	elseif object:IsA("SpecialMesh") then
		setProperty(object, "TextureId", "")
	end
end

local function optimizeParticle(object)
	local rateMult = CONFIG.MaxFPSMode and 0.05 or CONFIG.ParticleRateMultiplier
	local lifeMult = CONFIG.MaxFPSMode and 0.2 or CONFIG.ParticleLifetimeMultiplier

	if object:IsA("ParticleEmitter") then
		local okRate, rate = pcall(function() return object.Rate end)
		local okLife, lifetime = pcall(function() return object.Lifetime end)

		if okRate and typeof(rate) == "number" then
			setProperty(object, "Rate", rate * rateMult)
		end
		if okLife and typeof(lifetime) == "NumberRange" then
			setProperty(
				object,
				"Lifetime",
				NumberRange.new(lifetime.Min * lifeMult, lifetime.Max * lifeMult)
			)
		end
		if CONFIG.SquareParticleTexture ~= "" then
			setProperty(object, "Texture", CONFIG.SquareParticleTexture)
		end
		setProperty(object, "LightEmission", 0)
		if CONFIG.MaxFPSMode then
			setProperty(object, "Enabled", false)
		end
	elseif object:IsA("Trail") or object:IsA("Beam") or object:IsA("Fire") or object:IsA("Smoke") or object:IsA("Sparkles") then
		setProperty(object, "Enabled", false)
	end
end

local function optimizeObject(object)
	if not object then
		return
	end

	if object:IsA("BasePart") then
		setProperty(object, "CastShadow", false)
		if CONFIG.MaxFPSMode and object:IsA("Part") then
			setProperty(object, "Material", Enum.Material.SmoothPlastic)
		end
	end

	optimizeTexture(object)
	optimizeParticle(object)
	optimizeLighting(object)
	OptimizedCount += 1
end

local function hideTaggedParts(instance)
	if instance:IsA("BasePart") then
		setProperty(instance, "LocalTransparencyModifier", 1)
	end
	for _, object in ipairs(instance:GetDescendants()) do
		if object:IsA("BasePart") then
			setProperty(object, "LocalTransparencyModifier", 1)
		end
	end
end

local function optimizeFoliage()
	for _, instance in ipairs(CollectionService:GetTagged("PFixLagFoliage")) do
		hideTaggedParts(instance)
	end
end

local function updateDistantDetails()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end

	local cameraPosition = camera.CFrame.Position
	for _, instance in ipairs(CollectionService:GetTagged("PFixLagDistantDetail")) do
		local parts = {}
		if instance:IsA("BasePart") then
			table.insert(parts, instance)
		end
		for _, object in ipairs(instance:GetDescendants()) do
			if object:IsA("BasePart") then
				table.insert(parts, object)
			end
		end
		for _, part in ipairs(parts) do
			local distance = (part.Position - cameraPosition).Magnitude
			setProperty(part, "LocalTransparencyModifier", distance > CONFIG.DistantDetailDistance and 1 or 0)
		end
	end
end

--========================================================
-- OPTIMIZATION ENGINE
--========================================================

local function optimizeEverything()
	if Busy or Enabled then
		return
	end

	Busy = true
	Enabled = true
	OptimizedCount = 0
	if updateUI then updateUI() end

	connect(Workspace.DescendantAdded, function(object)
		if Enabled then
			task.defer(function()
				if Enabled and object.Parent then
					optimizeObject(object)
				end
			end)
		end
	end)

	connect(Lighting.DescendantAdded, function(object)
		if Enabled then
			task.defer(function()
				if Enabled and object.Parent then
					optimizeLighting(object)
				end
			end)
		end
	end)

	connect(CollectionService:GetInstanceAddedSignal("PFixLagFoliage"), function(instance)
		if Enabled then
			hideTaggedParts(instance)
		end
	end)

	pcall(optimizeTerrain)
	pcall(optimizeLightingAll)
	pcall(optimizeFoliage)

	local objects = Workspace:GetDescendants()
	for index, object in ipairs(objects) do
		if not Enabled or Destroying then
			break
		end
		optimizeObject(object)
		if index % CONFIG.ScanBatch == 0 then
			task.wait()
		end
	end

	if Enabled and not Destroying then
		task.spawn(function()
			while Enabled and not Destroying do
				pcall(updateDistantDetails)
				task.wait(1)
			end
		end)
	end

	Busy = false
	if updateUI then updateUI() end
end

local function disableOptimization()
	if Busy or not Enabled then
		return
	end

	Busy = true
	Enabled = false
	if updateUI then updateUI() end

	disconnectConnections()
	restoreAll()

	Busy = false
	if updateUI then updateUI() end
end

--========================================================
-- UI SETUP
--========================================================

local guiParent = getGuiParent()
local oldUI = guiParent:FindFirstChild("PFixLagUI")
if oldUI then
	pcall(function() oldUI:Destroy() end)
end

local Gui = Instance.new("ScreenGui")
Gui.Name = "PFixLagUI"
Gui.ResetOnSpawn = false
Gui.IgnoreGuiInset = true
Gui.DisplayOrder = 999999
Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
protectGui(Gui)
Gui.Parent = guiParent

local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"
Panel.Size = UDim2.fromOffset(360, 248)
Panel.Position = UDim2.new(0.5, -180, 0.5, -124)
Panel.BackgroundColor3 = CONFIG.Background
Panel.BorderSizePixel = 0
Panel.ClipsDescendants = true
Panel.Parent = Gui

Instance.new("UICorner", Panel).CornerRadius = UDim.new(0, 15)

local panelStroke = Instance.new("UIStroke")
panelStroke.Color = CONFIG.Surface2
panelStroke.Thickness = 1.4
panelStroke.Parent = Panel

local function createLabel(parent, name, text, size, position)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	label.Position = position
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = CONFIG.Text
	label.Font = Enum.Font.Gotham
	label.TextSize = 12
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

local function createButton(parent, name, text, size, position)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = size
	button.Position = position
	button.BackgroundColor3 = CONFIG.Surface
	button.BorderSizePixel = 0
	button.Text = text
	button.TextColor3 = CONFIG.Text
	button.Font = Enum.Font.GothamBold
	button.TextSize = 12
	button.AutoButtonColor = false
	button.Parent = parent
	Instance.new("UICorner", button).CornerRadius = UDim.new(0, 8)
	return button
end

local function tween(object, properties, duration)
	local ok, animation = pcall(function()
		local anim = TweenService:Create(
			object,
			TweenInfo.new(duration or 0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
			properties
		)
		anim:Play()
		return anim
	end)
	return ok and animation or nil
end

-- Header
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 54)
Header.BackgroundTransparency = 1
Header.Parent = Panel

local Logo = createLabel(Header, "Logo", CONFIG.Logo, UDim2.fromOffset(100, 27), UDim2.fromOffset(15, 5))
Logo.Font = Enum.Font.GothamBlack
Logo.TextSize = 20
Logo.TextColor3 = CONFIG.Accent

local Title = createLabel(Header, "Title", CONFIG.Name .. "  v" .. CONFIG.Version, UDim2.fromOffset(220, 16), UDim2.fromOffset(16, 31))
Title.TextSize = 10
Title.TextColor3 = CONFIG.Muted

local MinButton = createButton(Header, "Minimize", "—", UDim2.fromOffset(30, 29), UDim2.new(1, -76, 0, 12))
local CloseButton = createButton(Header, "Close", "×", UDim2.fromOffset(30, 29), UDim2.new(1, -39, 0, 12))
CloseButton.TextColor3 = CONFIG.Danger
CloseButton.TextSize = 18

-- Body
local Body = Instance.new("Frame")
Body.Name = "Body"
Body.Size = UDim2.new(1, 0, 1, -54)
Body.Position = UDim2.fromOffset(0, 54)
Body.BackgroundTransparency = 1
Body.Parent = Panel

local Divider = Instance.new("Frame")
Divider.Size = UDim2.new(1, -30, 0, 1)
Divider.Position = UDim2.fromOffset(15, 0)
Divider.BackgroundColor3 = CONFIG.Surface2
Divider.BorderSizePixel = 0
Divider.Parent = Body

local Status = createLabel(Body, "Status", "SYSTEM READY", UDim2.fromOffset(210, 20), UDim2.fromOffset(17, 12))
Status.Font = Enum.Font.GothamBold
Status.TextColor3 = CONFIG.Muted
Status.TextSize = 11

local ModeButton = createButton(Body, "Mode", "MODE: BALANCED", UDim2.fromOffset(124, 24), UDim2.new(1, -139, 0, 10))
ModeButton.TextSize = 10

local Toggle = createButton(Body, "Toggle", "ENABLE OPTIMIZATION", UDim2.new(1, -30, 0, 42), UDim2.fromOffset(15, 43))
Toggle.BackgroundColor3 = CONFIG.Accent
Toggle.TextColor3 = Color3.fromRGB(12, 24, 19)
Toggle.TextSize = 12

local Monitor = Instance.new("Frame")
Monitor.Size = UDim2.new(1, -30, 0, 58)
Monitor.Position = UDim2.fromOffset(15, 96)
Monitor.BackgroundColor3 = CONFIG.Surface
Monitor.BorderSizePixel = 0
Monitor.Parent = Body
Instance.new("UICorner", Monitor).CornerRadius = UDim.new(0, 9)

local FPSLabel = createLabel(Monitor, "FPS", "FPS: --", UDim2.fromOffset(150, 22), UDim2.fromOffset(12, 7))
FPSLabel.Font = Enum.Font.GothamBold
FPSLabel.TextSize = 13

local FrameTimeLabel = createLabel(Monitor, "FrameTime", "FRAME TIME: -- ms  |  OBJ: 0", UDim2.fromOffset(300, 18), UDim2.fromOffset(12, 32))
FrameTimeLabel.TextSize = 10
FrameTimeLabel.TextColor3 = CONFIG.Muted

local Footer = createLabel(Body, "Footer", "PFixLg  •  RightShift: Toggle UI", UDim2.new(1, -30, 0, 18), UDim2.fromOffset(15, 168))
Footer.TextSize = 9
Footer.TextColor3 = CONFIG.Muted

-- Confirmation Dialog
local Overlay = Instance.new("Frame")
Overlay.Name = "Confirmation"
Overlay.Size = UDim2.fromScale(1, 1)
Overlay.BackgroundColor3 = Color3.new(0, 0, 0)
Overlay.BackgroundTransparency = 0.35
Overlay.Visible = false
Overlay.ZIndex = 20
Overlay.Parent = Panel

local Dialog = Instance.new("Frame")
Dialog.Size = UDim2.fromOffset(280, 125)
Dialog.Position = UDim2.new(0.5, -140, 0.5, -62)
Dialog.BackgroundColor3 = CONFIG.Surface
Dialog.BorderSizePixel = 0
Dialog.ZIndex = 21
Dialog.Parent = Overlay
Instance.new("UICorner", Dialog).CornerRadius = UDim.new(0, 12)

local DialogTitle = createLabel(Dialog, "DialogTitle", "CLOSE PFixLag?", UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 10))
DialogTitle.Font = Enum.Font.GothamBold
DialogTitle.ZIndex = 22

local DialogText = createLabel(Dialog, "DialogText", "Optimization will be disabled and settings restored.", UDim2.new(1, -24, 0, 32), UDim2.fromOffset(12, 36))
DialogText.TextWrapped = true
DialogText.TextSize = 10
DialogText.TextColor3 = CONFIG.Muted
DialogText.ZIndex = 22

local CancelButton = createButton(Dialog, "Cancel", "CANCEL", UDim2.fromOffset(120, 31), UDim2.fromOffset(12, 82))
CancelButton.ZIndex = 22

local ConfirmButton = createButton(Dialog, "Confirm", "CLOSE", UDim2.fromOffset(120, 31), UDim2.fromOffset(148, 82))
ConfirmButton.BackgroundColor3 = CONFIG.Danger
ConfirmButton.ZIndex = 22

updateUI = function()
	ModeButton.Text = CONFIG.MaxFPSMode and "MODE: MAX FPS" or "MODE: BALANCED"
	ModeButton.TextColor3 = CONFIG.MaxFPSMode and CONFIG.Warn or CONFIG.Text

	if Busy then
		Status.Text = Enabled and "OPTIMIZING..." or "RESTORING..."
		Status.TextColor3 = CONFIG.Warn
		return
	end

	if Enabled then
		Status.Text = "OPTIMIZATION ACTIVE"
		Status.TextColor3 = CONFIG.Accent
		Toggle.Text = "DISABLE OPTIMIZATION"
		Toggle.BackgroundColor3 = Color3.fromRGB(180, 75, 75)
		Toggle.TextColor3 = CONFIG.Text
		panelStroke.Color = CONFIG.Accent
	else
		Status.Text = "SYSTEM READY"
		Status.TextColor3 = CONFIG.Muted
		Toggle.Text = "ENABLE OPTIMIZATION"
		Toggle.BackgroundColor3 = CONFIG.Accent
		Toggle.TextColor3 = Color3.fromRGB(12, 24, 19)
		panelStroke.Color = CONFIG.Surface2
	end
end

ModeButton.Activated:Connect(function()
	CONFIG.MaxFPSMode = not CONFIG.MaxFPSMode
	updateUI()
	if Enabled and not Busy then
		disableOptimization()
		task.spawn(optimizeEverything)
	end
end)

Toggle.Activated:Connect(function()
	if Busy then
		return
	end
	if Enabled then
		disableOptimization()
	else
		task.spawn(optimizeEverything)
	end
end)

MinButton.Activated:Connect(function()
	if Minimized then
		Minimized = false
		Body.Visible = true
		MinButton.Text = "—"
		tween(Panel, {Size = UDim2.fromOffset(360, 248)}, 0.25)
	else
		Minimized = true
		MinButton.Text = "□"
		tween(Panel, {Size = UDim2.fromOffset(360, 54)}, 0.25)
		task.delay(0.25, function()
			if Minimized then
				Body.Visible = false
			end
		end)
	end
end)

CloseButton.Activated:Connect(function()
	if Destroying then
		return
	end
	Overlay.Visible = true
	Overlay.BackgroundTransparency = 1
	tween(Overlay, {BackgroundTransparency = 0.35}, 0.2)
end)

CancelButton.Activated:Connect(function()
	tween(Overlay, {BackgroundTransparency = 1}, 0.15)
	task.delay(0.15, function()
		Overlay.Visible = false
	end)
end)

ConfirmButton.Activated:Connect(function()
	if Destroying then
		return
	end
	Destroying = true
	Enabled = false
	disconnectConnections()
	restoreAll()
	tween(Panel, {Size = UDim2.fromOffset(0, 0)}, 0.2)
	task.delay(0.22, function()
		if Gui then
			pcall(function() Gui:Destroy() end)
		end
	end)
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp or Destroying then
		return
	end
	if input.KeyCode == Enum.KeyCode.RightShift then
		Gui.Enabled = not Gui.Enabled
	end
end)

-- FPS Monitor
local elapsed = 0
local frames = 0
connect(RunService.RenderStepped, function(deltaTime)
	elapsed += deltaTime
	frames += 1
	if elapsed >= 0.5 then
		local fps = math.floor(frames / elapsed)
		local frameTime = 1000 / math.max(fps, 1)
		FPSLabel.Text = "FPS: " .. fps
		FrameTimeLabel.Text = string.format("FRAME TIME: %.2f ms  |  OBJ: %d", frameTime, OptimizedCount)
		if fps < 30 then
			FPSLabel.TextColor3 = CONFIG.Danger
		elseif fps < 50 then
			FPSLabel.TextColor3 = CONFIG.Warn
		else
			FPSLabel.TextColor3 = CONFIG.Accent
		end
		elapsed = 0
		frames = 0
	end
end)

-- Drag
local dragging = false
local dragStart, startPosition, dragInput

Header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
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

Header.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		dragInput = input
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if dragging and input == dragInput then
		local delta = input.Position - dragStart
		Panel.Position = UDim2.new(
			startPosition.X.Scale,
			startPosition.X.Offset + delta.X,
			startPosition.Y.Scale,
			startPosition.Y.Offset + delta.Y
		)
	end
end)

updateUI()
print("[PFixLag] Ultimate v5.1 Ready (Parent:", guiParent.Name .. ")")
um.Font.Gotham
	label.TextSize = 12
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

local function createButton(parent, name, text, size, position)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = size
	button.Position = position
	button.BackgroundColor3 = CONFIG.Surface
	button.BorderSizePixel = 0
	button.Text = text
	button.TextColor3 = CONFIG.Text
	button.Font = Enum.Font.GothamBold
	button.TextSize = 12
	button.AutoButtonColor = false
	button.Parent = parent
	Instance.new("UICorner", button).CornerRadius = UDim.new(0, 8)
	return button
end

local function tween(object, properties, duration)
	local animation = TweenService:Create(
		object,
		TweenInfo.new(duration or 0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
		properties
	)
	animation:Play()
	return animation
end

-- Header
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 54)
Header.BackgroundTransparency = 1
Header.Parent = Panel

local Logo = createLabel(Header, "Logo", CONFIG.Logo, UDim2.fromOffset(100, 27), UDim2.fromOffset(15, 5))
Logo.Font = Enum.Font.GothamBlack
Logo.TextSize = 20
Logo.TextColor3 = CONFIG.Accent

local Title = createLabel(Header, "Title", CONFIG.Name .. "  v" .. CONFIG.Version, UDim2.fromOffset(200, 16), UDim2.fromOffset(16, 31))
Title.TextSize = 10
Title.TextColor3 = CONFIG.Muted

local MinButton = createButton(Header, "Minimize", "—", UDim2.fromOffset(30, 29), UDim2.new(1, -76, 0, 12))
local CloseButton = createButton(Header, "Close", "×", UDim2.fromOffset(30, 29), UDim2.new(1, -39, 0, 12))
CloseButton.TextColor3 = CONFIG.Danger
CloseButton.TextSize = 18

-- Body
local Body = Instance.new("Frame")
Body.Name = "Body"
Body.Size = UDim2.new(1, 0, 1, -54)
Body.Position = UDim2.fromOffset(0, 54)
Body.BackgroundTransparency = 1
Body.Parent = Panel

local Divider = Instance.new("Frame")
Divider.Size = UDim2.new(1, -30, 0, 1)
Divider.Position = UDim2.fromOffset(15, 0)
Divider.BackgroundColor3 = CONFIG.Surface2
Divider.BorderSizePixel = 0
Divider.Parent = Body

local Status = createLabel(Body, "Status", "SYSTEM READY", UDim2.fromOffset(180, 20), UDim2.fromOffset(17, 14))
Status.Font = Enum.Font.GothamBold
Status.TextColor3 = CONFIG.Muted
Status.TextSize = 11

local Toggle = createButton(Body, "Toggle", "ENABLE OPTIMIZATION", UDim2.new(1, -30, 0, 42), UDim2.fromOffset(15, 43))
Toggle.BackgroundColor3 = CONFIG.Accent
Toggle.TextColor3 = Color3.fromRGB(12, 24, 19)
Toggle.TextSize = 12

local Monitor = Instance.new("Frame")
Monitor.Size = UDim2.new(1, -30, 0, 56)
Monitor.Position = UDim2.fromOffset(15, 96)
Monitor.BackgroundColor3 = CONFIG.Surface
Monitor.BorderSizePixel = 0
Monitor.Parent = Body
Instance.new("UICorner", Monitor).CornerRadius = UDim.new(0, 9)

local FPSLabel = createLabel(Monitor, "FPS", "FPS: --", UDim2.fromOffset(140, 22), UDim2.fromOffset(12, 7))
FPSLabel.Font = Enum.Font.GothamBold
FPSLabel.TextSize = 13

local FrameTimeLabel = createLabel(Monitor, "FrameTime", "FRAME TIME: -- ms", UDim2.fromOffset(170, 18), UDim2.fromOffset(12, 31))
FrameTimeLabel.TextSize = 10
FrameTimeLabel.TextColor3 = CONFIG.Muted

local Footer = createLabel(Body, "Footer", "PFixLg  •  Visual Optimization", UDim2.new(1, -30, 0, 18), UDim2.fromOffset(15, 166))
Footer.TextSize = 9
Footer.TextColor3 = CONFIG.Muted

-- Confirmation Dialog
local Overlay = Instance.new("Frame")
Overlay.Name = "Confirmation"
Overlay.Size = UDim2.fromScale(1, 1)
Overlay.BackgroundColor3 = Color3.new(0, 0, 0)
Overlay.BackgroundTransparency = 0.35
Overlay.Visible = false
Overlay.ZIndex = 20
Overlay.Parent = Panel

local Dialog = Instance.new("Frame")
Dialog.Size = UDim2.fromOffset(280, 125)
Dialog.Position = UDim2.new(0.5, -140, 0.5, -62)
Dialog.BackgroundColor3 = CONFIG.Surface
Dialog.BorderSizePixel = 0
Dialog.ZIndex = 21
Dialog.Parent = Overlay
Instance.new("UICorner", Dialog).CornerRadius = UDim.new(0, 12)

local DialogTitle = createLabel(Dialog, "DialogTitle", "CLOSE PFixLag?", UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 10))
DialogTitle.Font = Enum.Font.GothamBold
DialogTitle.ZIndex = 22

local DialogText = createLabel(Dialog, "DialogText", "Optimization will be disabled and settings restored.", UDim2.new(1, -24, 0, 32), UDim2.fromOffset(12, 36))
DialogText.TextWrapped = true
DialogText.TextSize = 10
DialogText.TextColor3 = CONFIG.Muted
DialogText.ZIndex = 22

local CancelButton = createButton(Dialog, "Cancel", "CANCEL", UDim2.fromOffset(120, 31), UDim2.fromOffset(12, 82))
CancelButton.ZIndex = 22

local ConfirmButton = createButton(Dialog, "Confirm", "CLOSE", UDim2.fromOffset(120, 31), UDim2.fromOffset(148, 82))
ConfirmButton.BackgroundColor3 = CONFIG.Danger
ConfirmButton.ZIndex = 22

updateUI = function()
	if Busy then
		Status.Text = Enabled and "OPTIMIZING..." or "RESTORING..."
		Status.TextColor3 = Color3.fromRGB(235, 190, 90)
		return
	end

	if Enabled then
		Status.Text = "OPTIMIZATION ACTIVE"
		Status.TextColor3 = CONFIG.Accent
		Toggle.Text = "DISABLE OPTIMIZATION"
		Toggle.BackgroundColor3 = Color3.fromRGB(180, 75, 75)
		panelStroke.Color = CONFIG.Accent
	else
		Status.Text = "SYSTEM READY"
		Status.TextColor3 = CONFIG.Muted
		Toggle.Text = "ENABLE OPTIMIZATION"
		Toggle.BackgroundColor3 = CONFIG.Accent
		panelStroke.Color = CONFIG.Surface2
	end
end

Toggle.Activated:Connect(function()
	if Busy then
		return
	end
	if Enabled then
		disableOptimization()
	else
		task.spawn(optimizeEverything)
	end
end)

MinButton.Activated:Connect(function()
	if Minimized then
		Minimized = false
		Body.Visible = true
		MinButton.Text = "—"
		tween(Panel, {Size = UDim2.fromOffset(360, 224)}, 0.25)
	else
		Minimized = true
		MinButton.Text = "□"
		tween(Panel, {Size = UDim2.fromOffset(360, 54)}, 0.25)
		task.delay(0.25, function()
			if Minimized then
				Body.Visible = false
			end
		end)
	end
end)

CloseButton.Activated:Connect(function()
	if Destroying then
		return
	end
	Overlay.Visible = true
	Overlay.BackgroundTransparency = 1
	tween(Overlay, {BackgroundTransparency = 0.35}, 0.2)
end)

CancelButton.Activated:Connect(function()
	tween(Overlay, {BackgroundTransparency = 1}, 0.15)
	task.delay(0.15, function()
		Overlay.Visible = false
	end)
end)

ConfirmButton.Activated:Connect(function()
	if Destroying then
		return
	end
	Destroying = true
	Enabled = false
	disconnectConnections()
	restoreAll()
	tween(Panel, {Size = UDim2.fromOffset(0, 0)}, 0.2)
	task.delay(0.22, function()
		if Gui then
			Gui:Destroy()
		end
	end)
end)

-- FPS Monitor
local elapsed = 0
local frames = 0
connect(RunService.RenderStepped, function(deltaTime)
	elapsed += deltaTime
	frames += 1
	if elapsed >= 0.5 then
		local fps = math.floor(frames / elapsed)
		local frameTime = 1000 / math.max(fps, 1)
		FPSLabel.Text = "FPS: " .. fps
		FrameTimeLabel.Text = "FRAME TIME: " .. string.format("%.2f", frameTime) .. " ms"
		if fps < 30 then
			FPSLabel.TextColor3 = CONFIG.Danger
		elseif fps < 50 then
			FPSLabel.TextColor3 = Color3.fromRGB(235, 190, 90)
		else
			FPSLabel.TextColor3 = CONFIG.Accent
		end
		elapsed = 0
		frames = 0
	end
end)

-- Drag
local dragging = false
local dragStart, startPosition, dragInput

Header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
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

Header.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		dragInput = input
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if dragging and input == dragInput then
		local delta = input.Position - dragStart
		Panel.Position = UDim2.new(
			startPosition.X.Scale,
			startPosition.X.Offset + delta.X,
			startPosition.Y.Scale,
			startPosition.Y.Offset + delta.Y
		)
	end
end)

updateUI()
print("[PFixLag] Ultimate v5.0 Ready")
instance)
            end
        end
    )

    optimizeTerrain()
    optimizeLightingAll()
    optimizeFoliage()

    local objects = Workspace:GetDescendants()

    for index, object in ipairs(objects) do

        if not Enabled then
            break
        end

        optimizeObject(object)

        if index % CONFIG.ScanBatch == 0 then
            task.wait()
        end
    end

    -- Periodic distant detail update.
    if Enabled then
        connect(RunService.Heartbeat, function()

            if not Enabled then
                return
            end

            -- The actual update loop is throttled below.
        end)

        task.spawn(function()

            while Enabled do
                updateDistantDetails()
                task.wait(1)
            end

        end)
    end

    Busy = false
end

local function disableOptimization()

    if Busy or not Enabled then
        return
    end

    Busy = true
    Enabled = false

    disconnectConnections()
    restoreAll()

    Busy = false
end

--========================================================
-- UI SETUP
--========================================================

local oldUI = PlayerGui:FindFirstChild("PFixLagUI")

if oldUI then
    oldUI:Destroy()
end

local Gui = Instance.new("ScreenGui")
Gui.Name = "PFixLagUI"
Gui.ResetOnSpawn = false
Gui.IgnoreGuiInset = true
Gui.DisplayOrder = 100
Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
Gui.Parent = PlayerGui

local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"
Panel.Size = UDim2.fromOffset(360, 224)
Panel.Position = UDim2.new(0.5, -180, 0.5, -112)
Panel.BackgroundColor3 = CONFIG.Background
Panel.BorderSizePixel = 0
Panel.ClipsDescendants = true
Panel.Parent = Gui

local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 15)
panelCorner.Parent = Panel

local panelStroke = Instance.new("UIStroke")
panelStroke.Color = CONFIG.Surface2
panelStroke.Thickness = 1.4
panelStroke.Parent = Panel

--========================================================
-- UI HELPERS
--========================================================

local function createLabel(parent, name, text, size, position)

    local label = Instance.new("TextLabel")
    label.Name = name
    label.Size = size
    label.Position = position
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = CONFIG.Text
    label.Font = Enum.Font.Gotham
    label.TextSize = 12
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = parent

    return label
end

local function createButton(parent, name, text, size, position)

    local button = Instance.new("TextButton")
    button.Name = name
    button.Size = size
    button.Position = position
    button.BackgroundColor3 = CONFIG.Surface
    button.BorderSizePixel = 0
    button.Text = text
    button.TextColor3 = CONFIG.Text
    button.Font = Enum.Font.GothamBold
    button.TextSize = 12
    button.AutoButtonColor = false
    button.Parent = parent

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = button

    return button
end

local function tween(object, properties, duration)

    local animation = TweenService:Create(
        object,
        TweenInfo.new(
            duration or 0.22,
            Enum.EasingStyle.Quart,
            Enum.EasingDirection.Out
        ),
        properties
    )

    animation:Play()

    return animation
end

--========================================================
-- HEADER
--========================================================

local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 54)
Header.BackgroundTransparency = 1
Header.Parent = Panel

local Logo = createLabel(
    Header,
    "Logo",
    CONFIG.Logo,
    UDim2.fromOffset(100, 27),
    UDim2.fromOffset(15, 5)
)

Logo.Font = Enum.Font.GothamBlack
Logo.TextSize = 20
Logo.TextColor3 = CONFIG.Accent

local Title = createLabel(
    Header,
    "Title",
    CONFIG.Name .. "  v" .. CONFIG.Version,
    UDim2.fromOffset(200, 16),
    UDim2.fromOffset(16, 31)
)

Title.TextSize = 10
Title.TextColor3 = CONFIG.Muted

local MinButton = createButton(
    Header,
    "Minimize",
    "—",
    UDim2.fromOffset(30, 29),
    UDim2.new(1, -76, 0, 12)
)

local CloseButton = createButton(
    Header,
    "Close",
    "×",
    UDim2.fromOffset(30, 29),
    UDim2.new(1, -39, 0, 12)
)

CloseButton.TextColor3 = CONFIG.Danger
CloseButton.TextSize = 18

--========================================================
-- BODY
--========================================================

local Body = Instance.new("Frame")
Body.Name = "Body"
Body.Size = UDim2.new(1, 0, 1, -54)
Body.Position = UDim2.fromOffset(0, 54)
Body.BackgroundTransparency = 1
Body.Parent = Panel

local Divider = Instance.new("Frame")
Divider.Size = UDim2.new(1, -30, 0, 1)
Divider.Position = UDim2.fromOffset(15, 0)
Divider.BackgroundColor3 = CONFIG.Surface2
Divider.BorderSizePixel = 0
Divider.Parent = Body

local Status = createLabel(
    Body,
    "Status",
    "SYSTEM READY",
    UDim2.fromOffset(180, 20),
    UDim2.fromOffset(17, 14)
)

Status.Font = Enum.Font.GothamBold
Status.TextColor3 = CONFIG.Muted
Status.TextSize = 11

local Toggle = createButton(
    Body,
    "Toggle",
    "ENABLE OPTIMIZATION",
    UDim2.new(1, -30, 0, 42),
    UDim2.fromOffset(15, 43)
)

Toggle.BackgroundColor3 = CONFIG.Accent
Toggle.TextColor3 = Color3.fromRGB(12, 24, 19)
Toggle.TextSize = 12

local Monitor = Instance.new("Frame")
Monitor.Size = UDim2.new(1, -30, 0, 56)
Monitor.Position = UDim2.fromOffset(15, 96)
Monitor.BackgroundColor3 = CONFIG.Surface
Monitor.BorderSizePixel = 0
Monitor.Parent = Body

local monitorCorner = Instance.new("UICorner")
monitorCorner.CornerRadius = UDim.new(0, 9)
monitorCorner.Parent = Monitor

local FPSLabel = createLabel(
    Monitor,
    "FPS",
    "FPS: --",
    UDim2.fromOffset(140, 22),
    UDim2.fromOffset(12, 7)
)

FPSLabel.Font = Enum.Font.GothamBold
FPSLabel.TextSize = 13

local FrameTimeLabel = createLabel(
    Monitor,
    "FrameTime",
    "FRAME TIME: -- ms",
    UDim2.fromOffset(170, 18),
    UDim2.fromOffset(12, 31)
)

FrameTimeLabel.TextSize = 10
FrameTimeLabel.TextColor3 = CONFIG.Muted

local Footer = createLabel(
    Body,
    "Footer",
    "PFixLg  •  Visual Optimization",
    UDim2.new(1, -30, 0, 18),
    UDim2.fromOffset(15, 166)
)

Footer.TextSize = 9
Footer.TextColor3 = CONFIG.Muted

--========================================================
-- CONFIRMATION DIALOG
--========================================================

local Overlay = Instance.new("Frame")
Overlay.Name = "Confirmation"
Overlay.Size = UDim2.fromScale(1, 1)
Overlay.BackgroundColor3 = Color3.new(0, 0, 0)
Overlay.BackgroundTransparency = 0.35
Overlay.Visible = false
Overlay.ZIndex = 20
Overlay.Parent = Panel

local Dialog = Instance.new("Frame")
Dialog.Size = UDim2.fromOffset(280, 125)
Dialog.Position = UDim2.new(0.5, -140, 0.5, -62)
Dialog.BackgroundColor3 = CONFIG.Surface
Dialog.BorderSizePixel = 0
Dialog.ZIndex = 21
Dialog.Parent = Overlay

local dialogCorner = Instance.new("UICorner")
dialogCorner.CornerRadius = UDim.new(0, 12)
dialogCorner.Parent = Dialog

local DialogTitle = createLabel(
    Dialog,
    "DialogTitle",
    "CLOSE PFixLag?",
    UDim2.new(1, -24, 0, 24),
    UDim2.fromOffset(12, 10)
)

DialogTitle.Font = Enum.Font.GothamBold
DialogTitle.ZIndex = 22

local DialogText = createLabel(
    Dialog,
    "DialogText",
    "Optimization will be disabled and settings restored.",
    UDim2.new(1, -24, 0, 32),
    UDim2.fromOffset(12, 36)
)

DialogText.TextWrapped = true
DialogText.TextSize = 10
DialogText.TextColor3 = CONFIG.Muted
DialogText.ZIndex = 22

local CancelButton = createButton(
    Dialog,
    "Cancel",
    "CANCEL",
    UDim2.fromOffset(120, 31),
    UDim2.fromOffset(12, 82)
)

CancelButton.ZIndex = 22

local ConfirmButton = createButton(
    Dialog,
    "Confirm",
    "CLOSE",
    UDim2.fromOffset(120, 31),
    UDim2.fromOffset(148, 82)
)

ConfirmButton.BackgroundColor3 = CONFIG.Danger
ConfirmButton.ZIndex = 22

--========================================================
-- UI UPDATE
--========================================================

local function updateUI()

    if Enabled then

        Status.Text = "OPTIMIZATION ACTIVE"
        Status.TextColor3 = CONFIG.Accent

        Toggle.Text = "DISABLE OPTIMIZATION"
        Toggle.BackgroundColor3 = Color3.fromRGB(180, 75, 75)

        panelStroke.Color = CONFIG.Accent

    else

        Status.Text = "SYSTEM READY"
        Status.TextColor3 = CONFIG.Muted

        Toggle.Text = "ENABLE OPTIMIZATION"
        Toggle.BackgroundColor3 = CONFIG.Accent

        panelStroke.Color = CONFIG.Surface2
    end
end

--========================================================
-- TOGGLE
--========================================================

Toggle.Activated:Connect(function()

    if Busy then
        return
    end

    if Enabled then
        disableOptimization()
    else
        task.spawn(optimizeEverything)
    end

    updateUI()
end)

--========================================================
-- MINIMIZE
--========================================================

MinButton.Activated:Connect(function()

    if Minimized then

        Minimized = false
        Body.Visible = true
        MinButton.Text = "—"

        tween(
            Panel,
            {Size = UDim2.fromOffset(360, 224)},
            0.25
        )

    else

        Minimized = true
        MinButton.Text = "□"

        tween(
            Panel,
            {Size = UDim2.fromOffset(360, 54)},
            0.25
        )

        task.delay(0.25, function()
            if Minimized then
                Body.Visible = false
            end
        end)
    end
end)

--========================================================
-- CLOSE CONFIRMATION
--========================================================

CloseButton.Activated:Connect(function()

    if Destroying then
        return
    end

    Overlay.Visible = true
    Overlay.BackgroundTransparency = 1

    tween(
        Overlay,
        {BackgroundTransparency = 0.35},
        0.2
    )
end)

CancelButton.Activated:Connect(function()

    tween(
        Overlay,
        {BackgroundTransparency = 1},
        0.15
    )

    task.delay(0.15, function()
        Overlay.Visible = false
    end)
end)

ConfirmButton.Activated:Connect(function()

    if Destroying then
        return
    end

    Destroying = true

    if Enabled then
        disableOptimization()
    end

    disconnectConnections()
    restoreAll()

    tween(
        Panel,
        {
            Size = UDim2.fromOffset(0, 0),
        },
        0.2
    )

    task.delay(0.22, function()
        Gui:Destroy()
    end)
end)

--========================================================
-- FPS / FRAME TIME MONITOR
--========================================================

local elapsed = 0
local frames = 0

connect(RunService.RenderStepped, function(deltaTime)

    elapsed += deltaTime
    frames += 1

    if elapsed >= 0.5 then

        local fps = math.floor(frames / elapsed)
        local frameTime = 1000 / math.max(fps, 1)

        FPSLabel.Text = "FPS: " .. fps

        FrameTimeLabel.Text =
            "FRAME TIME: " ..
            string.format("%.2f", frameTime) ..
            " ms"

        if fps < 30 then
            FPSLabel.TextColor3 = CONFIG.Danger
        elseif fps < 50 then
            FPSLabel.TextColor3 =
                Color3.fromRGB(235, 190, 90)
        else
            FPSLabel.TextColor3 = CONFIG.Accent
        end

        elapsed = 0
        frames = 0
    end
end)

--========================================================
-- DRAG SUPPORT
--========================================================

local dragging = false
local dragStart
local startPosition
local dragInput

Header.InputBegan:Connect(function(input)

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

Header.InputChanged:Connect(function(input)

    if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch then

        dragInput = input
    end
end)

UserInputService.InputChanged:Connect(function(input)

    if dragging and input == dragInput then

        local delta = input.Position - dragStart

        Panel.Position = UDim2.new(
            startPosition.X.Scale,
            startPosition.X.Offset + delta.X,
            startPosition.Y.Scale,
            startPosition.Y.Offset + delta.Y
        )
    end
end)

--========================================================
-- INITIALIZATION
--========================================================

updateUI()

tween(
    Panel,
    {Position = UDim2.new(0.5, -180, 0.5, -112)},
    0.3
)

print("================================")
print("[PFixLag] Ultimate v5.0")
print("[PFixLag] Initialized")
print("[PFixLag] Ready")
print("================================")
= CONFIG.Accent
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

--========================================================
-- PFixLag v5.3 ULTIMATE (No Mode / Single-Toggle Base)
--========================================================

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")

--========================================================
-- CONFIG
--========================================================

local CONFIG = {
	Name = "PFixLag Panel",
	Logo = "PFixLg",
	Version = "5.3",

	Background = Color3.fromRGB(15, 17, 21),
	Surface = Color3.fromRGB(25, 28, 34),
	Surface2 = Color3.fromRGB(34, 38, 45),

	Accent = Color3.fromRGB(77, 215, 153),
	Warn = Color3.fromRGB(235, 190, 90),
	Text = Color3.fromRGB(240, 242, 245),
	Muted = Color3.fromRGB(145, 151, 162),
	Danger = Color3.fromRGB(235, 85, 85),

	ParticleRateMultiplier = 0.25,
	ParticleLifetimeMultiplier = 0.5,
	DistantDetailDistance = 180,
	ScanBatch = 300,
}

--========================================================
-- CLEAN OLD UI
--========================================================

local OldUI = PlayerGui:FindFirstChild("PFixLagUI")
if OldUI then
	pcall(function() OldUI:Destroy() end)
end

--========================================================
-- STATE & BACKUP
--========================================================

local Enabled = false
local Busy = false
local Minimized = false
local Destroying = false
local OptimizedCount = 0

local Backup = {}
local Connections = {}
local updateUI

local function clearMap(tbl)
	for k in pairs(tbl) do
		tbl[k] = nil
	end
end

local function connect(signal, callback)
	local ok, conn = pcall(function()
		return signal:Connect(callback)
	end)
	if ok and conn then
		table.insert(Connections, conn)
		return conn
	end
	return nil
end

local function disconnectAll()
	for _, conn in ipairs(Connections) do
		pcall(function()
			if conn and conn.Connected then
				conn:Disconnect()
			end
		end)
	end
	clearMap(Connections)
end

local function saveProperty(object, property, value)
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
	for object, props in pairs(Backup) do
		if typeof(object) == "Instance" and object.Parent then
			for prop, original in pairs(props) do
				pcall(function()
					object[prop] = original
				end)
			end
		end
	end
	clearMap(Backup)
	OptimizedCount = 0
end

--========================================================
-- OPTIMIZERS
--========================================================

local function optimizeLighting()
	saveProperty(Lighting, "GlobalShadows", false)

	for _, obj in ipairs(Lighting:GetDescendants()) do
		if obj:IsA("PostEffect") then
			saveProperty(obj, "Enabled", false)
		elseif obj:IsA("Atmosphere") then
			saveProperty(obj, "Density", 0)
			saveProperty(obj, "Haze", 0)
			saveProperty(obj, "Glare", 0)
		elseif obj:IsA("Clouds") then
			saveProperty(obj, "Cover", 0)
			saveProperty(obj, "Density", 0)
		elseif obj:IsA("Light") then
			saveProperty(obj, "Shadows", false)
		end
	end
end

local function optimizeTerrain()
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if not terrain then return end

	saveProperty(terrain, "Decoration", false)
	saveProperty(terrain, "WaterWaveSize", 0)
	saveProperty(terrain, "WaterWaveSpeed", 0)
	saveProperty(terrain, "WaterReflectance", 0)
end

local function hideTaggedParts(instance)
	if instance:IsA("BasePart") then
		saveProperty(instance, "LocalTransparencyModifier", 1)
	end
	for _, obj in ipairs(instance:GetDescendants()) do
		if obj:IsA("BasePart") then
			saveProperty(obj, "LocalTransparencyModifier", 1)
		end
	end
end

local function optimizeObject(object)
	if not Enabled or not object then return end

	if object:IsA("BasePart") then
		saveProperty(object, "CastShadow", false)
		if object:IsA("MeshPart") then
			saveProperty(object, "TextureID", "")
		end
	elseif object:IsA("Decal") or object:IsA("Texture") then
		saveProperty(object, "Transparency", 1)
	elseif object:IsA("SpecialMesh") then
		saveProperty(object, "TextureId", "")
	elseif object:IsA("ParticleEmitter") then
		local okRate, rate = pcall(function() return object.Rate end)
		local okLife, lifetime = pcall(function() return object.Lifetime end)
		if okRate and type(rate) == "number" then
			saveProperty(object, "Rate", rate * CONFIG.ParticleRateMultiplier)
		end
		if okLife and typeof(lifetime) == "NumberRange" then
			saveProperty(
				object,
				"Lifetime",
				NumberRange.new(
					lifetime.Min * CONFIG.ParticleLifetimeMultiplier,
					lifetime.Max * CONFIG.ParticleLifetimeMultiplier
				)
			)
		end
		saveProperty(object, "LightEmission", 0)
	elseif object:IsA("Trail") or object:IsA("Beam") or object:IsA("Fire") or object:IsA("Smoke") or object:IsA("Sparkles") then
		saveProperty(object, "Enabled", false)
	end

	OptimizedCount += 1
end

local function updateDistantDetails()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local camPos = cam.CFrame.Position

	for _, inst in ipairs(CollectionService:GetTagged("PFixLagDistantDetail")) do
		if inst:IsA("BasePart") then
			local d = (inst.Position - camPos).Magnitude
			saveProperty(inst, "LocalTransparencyModifier", d > CONFIG.DistantDetailDistance and 1 or 0)
		end
	end
end

--========================================================
-- ENGINE CONTROL
--========================================================

local function applyOptimization()
	if Busy or Enabled then return end
	Busy = true
	Enabled = true
	OptimizedCount = 0
	if updateUI then updateUI() end

	connect(Workspace.DescendantAdded, function(obj)
		if Enabled then
			task.defer(function()
				if Enabled and obj.Parent then
					optimizeObject(obj)
				end
			end)
		end
	end)

	connect(Lighting.DescendantAdded, function(obj)
		if Enabled then
			task.defer(function()
				if Enabled and obj.Parent then
					optimizeLighting()
				end
			end)
		end
	end)

	connect(CollectionService:GetInstanceAddedSignal("PFixLagFoliage"), function(inst)
		if Enabled then
			hideTaggedParts(inst)
		end
	end)

	pcall(optimizeLighting)
	pcall(optimizeTerrain)

	for _, inst in ipairs(CollectionService:GetTagged("PFixLagFoliage")) do
		hideTaggedParts(inst)
	end

	local objects = Workspace:GetDescendants()
	for i, obj in ipairs(objects) do
		if not Enabled or Destroying then break end
		optimizeObject(obj)
		if i % CONFIG.ScanBatch == 0 then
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
	if Busy or not Enabled then return end
	Busy = true
	Enabled = false
	if updateUI then updateUI() end

	disconnectAll()
	restoreAll()

	Busy = false
	if updateUI then updateUI() end
end

local function toggleOptimization()
	if Busy then return end
	if Enabled then
		disableOptimization()
	else
		task.spawn(applyOptimization)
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
Panel.Size = UDim2.fromOffset(330, 212)
Panel.Position = UDim2.new(0.5, -165, 0.72, 0)
Panel.BackgroundColor3 = CONFIG.Background
Panel.BorderSizePixel = 0
Panel.ClipsDescendants = true
Panel.Parent = Gui

Instance.new("UICorner", Panel).CornerRadius = UDim.new(0, 14)

local Stroke = Instance.new("UIStroke")
Stroke.Color = CONFIG.Surface2
Stroke.Thickness = 1.5
Stroke.Parent = Panel

local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 50)
Header.BackgroundTransparency = 1
Header.Parent = Panel

local Logo = Instance.new("TextLabel")
Logo.Size = UDim2.new(1, -100, 0, 24)
Logo.Position = UDim2.fromOffset(12, 5)
Logo.BackgroundTransparency = 1
Logo.Text = CONFIG.Logo
Logo.TextColor3 = CONFIG.Accent
Logo.Font = Enum.Font.GothamBlack
Logo.TextSize = 19
Logo.TextXAlignment = Enum.TextXAlignment.Left
Logo.Parent = Header

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -100, 0, 16)
Title.Position = UDim2.fromOffset(12, 29)
Title.BackgroundTransparency = 1
Title.Text = CONFIG.Name .. "  v" .. CONFIG.Version
Title.TextColor3 = CONFIG.Muted
Title.Font = Enum.Font.Gotham
Title.TextSize = 10
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Header

local MinButton = Instance.new("TextButton")
MinButton.Size = UDim2.fromOffset(28, 26)
MinButton.Position = UDim2.new(1, -68, 0, 11)
MinButton.BackgroundColor3 = CONFIG.Surface
MinButton.TextColor3 = CONFIG.Text
MinButton.Font = Enum.Font.GothamBold
MinButton.TextSize = 14
MinButton.Text = "-"
MinButton.Parent = Header
Instance.new("UICorner", MinButton).CornerRadius = UDim.new(0, 7)

local CloseButton = Instance.new("TextButton")
CloseButton.Size = UDim2.fromOffset(28, 26)
CloseButton.Position = UDim2.new(1, -36, 0, 11)
CloseButton.BackgroundColor3 = CONFIG.Surface
CloseButton.TextColor3 = CONFIG.Danger
CloseButton.Font = Enum.Font.GothamBold
CloseButton.TextSize = 15
CloseButton.Text = "X"
CloseButton.Parent = Header
Instance.new("UICorner", CloseButton).CornerRadius = UDim.new(0, 7)

local Body = Instance.new("Frame")
Body.Size = UDim2.new(1, 0, 1, -50)
Body.Position = UDim2.fromOffset(0, 50)
Body.BackgroundTransparency = 1
Body.Parent = Panel

local ToggleButton = Instance.new("TextButton")
ToggleButton.Size = UDim2.new(1, -24, 0, 38)
ToggleButton.Position = UDim2.fromOffset(12, 8)
ToggleButton.BackgroundColor3 = CONFIG.Surface
ToggleButton.TextColor3 = CONFIG.Text
ToggleButton.Font = Enum.Font.GothamBold
ToggleButton.TextSize = 13
ToggleButton.Text = "OFF"
ToggleButton.Parent = Body
Instance.new("UICorner", ToggleButton).CornerRadius = UDim.new(0, 8)

local Monitor = Instance.new("Frame")
Monitor.Size = UDim2.new(1, -24, 0, 54)
Monitor.Position = UDim2.fromOffset(12, 56)
Monitor.BackgroundColor3 = CONFIG.Surface
Monitor.BorderSizePixel = 0
Monitor.Parent = Body
Instance.new("UICorner", Monitor).CornerRadius = UDim.new(0, 8)

local FPSLabel = Instance.new("TextLabel")
FPSLabel.Size = UDim2.new(1, -16, 0, 22)
FPSLabel.Position = UDim2.fromOffset(10, 5)
FPSLabel.BackgroundTransparency = 1
FPSLabel.Text = "FPS: --"
FPSLabel.TextColor3 = CONFIG.Accent
FPSLabel.Font = Enum.Font.GothamBold
FPSLabel.TextSize = 13
FPSLabel.TextXAlignment = Enum.TextXAlignment.Left
FPSLabel.Parent = Monitor

local MetaLabel = Instance.new("TextLabel")
MetaLabel.Size = UDim2.new(1, -16, 0, 18)
MetaLabel.Position = UDim2.fromOffset(10, 29)
MetaLabel.BackgroundTransparency = 1
MetaLabel.Text = "FRAME: -- ms  |  OBJ: 0"
MetaLabel.TextColor3 = CONFIG.Muted
MetaLabel.Font = Enum.Font.Gotham
MetaLabel.TextSize = 10
MetaLabel.TextXAlignment = Enum.TextXAlignment.Left
MetaLabel.Parent = Monitor

local Status = Instance.new("TextLabel")
Status.Size = UDim2.new(1, -24, 0, 20)
Status.Position = UDim2.fromOffset(12, 124)
Status.BackgroundTransparency = 1
Status.Text = "System ready"
Status.TextColor3 = CONFIG.Muted
Status.Font = Enum.Font.GothamBold
Status.TextSize = 10
Status.TextXAlignment = Enum.TextXAlignment.Left
Status.Parent = Body

-- Confirm overlay
local Overlay = Instance.new("Frame")
Overlay.Size = UDim2.fromScale(1, 1)
Overlay.BackgroundColor3 = Color3.new(0, 0, 0)
Overlay.BackgroundTransparency = 0.4
Overlay.Visible = false
Overlay.ZIndex = 20
Overlay.Parent = Panel

local Dialog = Instance.new("Frame")
Dialog.Size = UDim2.fromOffset(260, 112)
Dialog.Position = UDim2.new(0.5, -130, 0.5, -56)
Dialog.BackgroundColor3 = CONFIG.Surface
Dialog.ZIndex = 21
Dialog.Parent = Overlay
Instance.new("UICorner", Dialog).CornerRadius = UDim.new(0, 10)

local DialogMsg = Instance.new("TextLabel")
DialogMsg.Size = UDim2.new(1, -20, 0, 44)
DialogMsg.Position = UDim2.fromOffset(10, 10)
DialogMsg.BackgroundTransparency = 1
DialogMsg.Text = "Close PFixLag and restore settings?"
DialogMsg.TextColor3 = CONFIG.Text
DialogMsg.Font = Enum.Font.GothamBold
DialogMsg.TextSize = 12
DialogMsg.TextWrapped = true
DialogMsg.ZIndex = 22
DialogMsg.Parent = Dialog

local CancelBtn = Instance.new("TextButton")
CancelBtn.Size = UDim2.fromOffset(112, 30)
CancelBtn.Position = UDim2.fromOffset(12, 68)
CancelBtn.BackgroundColor3 = CONFIG.Surface2
CancelBtn.TextColor3 = CONFIG.Text
CancelBtn.Font = Enum.Font.GothamBold
CancelBtn.TextSize = 11
CancelBtn.Text = "CANCEL"
CancelBtn.ZIndex = 22
CancelBtn.Parent = Dialog
Instance.new("UICorner", CancelBtn).CornerRadius = UDim.new(0, 7)

local ConfirmBtn = Instance.new("TextButton")
ConfirmBtn.Size = UDim2.fromOffset(112, 30)
ConfirmBtn.Position = UDim2.fromOffset(136, 68)
ConfirmBtn.BackgroundColor3 = CONFIG.Danger
ConfirmBtn.TextColor3 = CONFIG.Text
ConfirmBtn.Font = Enum.Font.GothamBold
ConfirmBtn.TextSize = 11
ConfirmBtn.Text = "CLOSE"
ConfirmBtn.ZIndex = 22
ConfirmBtn.Parent = Dialog
Instance.new("UICorner", ConfirmBtn).CornerRadius = UDim.new(0, 7)

updateUI = function()
	if Busy then
		Status.Text = Enabled and "Optimizing..." or "Restoring..."
		Status.TextColor3 = CONFIG.Warn
		return
	end

	if Enabled then
		ToggleButton.Text = "ON"
		ToggleButton.BackgroundColor3 = Color3.fromRGB(25, 115, 80)
		Status.Text = "Optimization active"
		Status.TextColor3 = CONFIG.Accent
		Stroke.Color = CONFIG.Accent
	else
		ToggleButton.Text = "OFF"
		ToggleButton.BackgroundColor3 = CONFIG.Surface
		Status.Text = "System ready"
		Status.TextColor3 = CONFIG.Muted
		Stroke.Color = CONFIG.Surface2
	end
end

ToggleButton.MouseButton1Click:Connect(function()
	toggleOptimization()
	updateUI()
end)

MinButton.MouseButton1Click:Connect(function()
	Minimized = not Minimized
	if Minimized then
		Body.Visible = false
		MinButton.Text = "+"
		TweenService:Create(Panel, TweenInfo.new(0.2), {Size = UDim2.fromOffset(330, 50)}):Play()
	else
		MinButton.Text = "-"
		TweenService:Create(Panel, TweenInfo.new(0.2), {Size = UDim2.fromOffset(330, 212)}):Play()
		task.delay(0.15, function()
			if not Minimized then Body.Visible = true end
		end)
	end
end)

CloseButton.MouseButton1Click:Connect(function()
	if not Destroying then
		Overlay.Visible = true
	end
end)

CancelBtn.MouseButton1Click:Connect(function()
	Overlay.Visible = false
end)

ConfirmBtn.MouseButton1Click:Connect(function()
	if Destroying then return end
	Destroying = true
	Enabled = false
	disconnectAll()
	restoreAll()
	Gui:Destroy()
end)

-- FPS Monitor
local acc, frames = 0, 0
connect(RunService.RenderStepped, function(dt)
	acc += dt
	frames += 1
	if acc >= 0.5 then
		local fps = math.floor(frames / acc)
		local ms = 1000 / math.max(fps, 1)
		FPSLabel.Text = "FPS: " .. fps
		MetaLabel.Text = string.format("FRAME: %.2f ms  |  OBJ: %d", ms, OptimizedCount)
		if fps < 30 then
			FPSLabel.TextColor3 = CONFIG.Danger
		elseif fps < 50 then
			FPSLabel.TextColor3 = CONFIG.Warn
		else
			FPSLabel.TextColor3 = CONFIG.Accent
		end
		acc, frames = 0, 0
	end
end)

-- Drag
local dragging, dragStart, startPos, dragInput

Header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = Panel.Position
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
		Panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
	end
end)

Gui.Destroying:Connect(function()
	if Enabled then disableOptimization() end
	disconnectAll()
	restoreAll()
end)

updateUI()
print("[PFixLag] Ultimate v5.3 initialized")
ent, name, text, size, position)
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

local Divider = --========================================================
-- PFixLag v5.3 ULTIMATE (No Mode / Single-Toggle Base)
--========================================================

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")

--========================================================
-- CONFIG
--========================================================

local CONFIG = {
	Name = "PFixLag Panel",
	Logo = "PFixLg",
	Version = "5.3",

	Background = Color3.fromRGB(15, 17, 21),
	Surface = Color3.fromRGB(25, 28, 34),
	Surface2 = Color3.fromRGB(34, 38, 45),

	Accent = Color3.fromRGB(77, 215, 153),
	Warn = Color3.fromRGB(235, 190, 90),
	Text = Color3.fromRGB(240, 242, 245),
	Muted = Color3.fromRGB(145, 151, 162),
	Danger = Color3.fromRGB(235, 85, 85),

	ParticleRateMultiplier = 0.25,
	ParticleLifetimeMultiplier = 0.5,
	DistantDetailDistance = 180,
	ScanBatch = 300,
}

--========================================================
-- CLEAN OLD UI
--========================================================

local OldUI = PlayerGui:FindFirstChild("PFixLagUI")
if OldUI then
	pcall(function() OldUI:Destroy() end)
end

--========================================================
-- STATE & BACKUP
--========================================================

local Enabled = false
local Busy = false
local Minimized = false
local Destroying = false
local OptimizedCount = 0

local Backup = {}
local Connections = {}
local updateUI

local function clearMap(tbl)
	for k in pairs(tbl) do
		tbl[k] = nil
	end
end

local function connect(signal, callback)
	local ok, conn = pcall(function()
		return signal:Connect(callback)
	end)
	if ok and conn then
		table.insert(Connections, conn)
		return conn
	end
	return nil
end

local function disconnectAll()
	for _, conn in ipairs(Connections) do
		pcall(function()
			if conn and conn.Connected then
				conn:Disconnect()
			end
		end)
	end
	clearMap(Connections)
end

local function saveProperty(object, property, value)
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
	for object, props in pairs(Backup) do
		if typeof(object) == "Instance" and object.Parent then
			for prop, original in pairs(props) do
				pcall(function()
					object[prop] = original
				end)
			end
		end
	end
	clearMap(Backup)
	OptimizedCount = 0
end

--========================================================
-- OPTIMIZERS
--========================================================

local function optimizeLighting()
	saveProperty(Lighting, "GlobalShadows", false)

	for _, obj in ipairs(Lighting:GetDescendants()) do
		if obj:IsA("PostEffect") then
			saveProperty(obj, "Enabled", false)
		elseif obj:IsA("Atmosphere") then
			saveProperty(obj, "Density", 0)
			saveProperty(obj, "Haze", 0)
			saveProperty(obj, "Glare", 0)
		elseif obj:IsA("Clouds") then
			saveProperty(obj, "Cover", 0)
			saveProperty(obj, "Density", 0)
		elseif obj:IsA("Light") then
			saveProperty(obj, "Shadows", false)
		end
	end
end

local function optimizeTerrain()
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if not terrain then return end

	saveProperty(terrain, "Decoration", false)
	saveProperty(terrain, "WaterWaveSize", 0)
	saveProperty(terrain, "WaterWaveSpeed", 0)
	saveProperty(terrain, "WaterReflectance", 0)
end

local function hideTaggedParts(instance)
	if instance:IsA("BasePart") then
		saveProperty(instance, "LocalTransparencyModifier", 1)
	end
	for _, obj in ipairs(instance:GetDescendants()) do
		if obj:IsA("BasePart") then
			saveProperty(obj, "LocalTransparencyModifier", 1)
		end
	end
end

local function optimizeObject(object)
	if not Enabled or not object then return end

	if object:IsA("BasePart") then
		saveProperty(object, "CastShadow", false)
		if object:IsA("MeshPart") then
			saveProperty(object, "TextureID", "")
		end
	elseif object:IsA("Decal") or object:IsA("Texture") then
		saveProperty(object, "Transparency", 1)
	elseif object:IsA("SpecialMesh") then
		saveProperty(object, "TextureId", "")
	elseif object:IsA("ParticleEmitter") then
		local okRate, rate = pcall(function() return object.Rate end)
		local okLife, lifetime = pcall(function() return object.Lifetime end)
		if okRate and type(rate) == "number" then
			saveProperty(object, "Rate", rate * CONFIG.ParticleRateMultiplier)
		end
		if okLife and typeof(lifetime) == "NumberRange" then
			saveProperty(
				object,
				"Lifetime",
				NumberRange.new(
					lifetime.Min * CONFIG.ParticleLifetimeMultiplier,
					lifetime.Max * CONFIG.ParticleLifetimeMultiplier
				)
			)
		end
		saveProperty(object, "LightEmission", 0)
	elseif object:IsA("Trail") or object:IsA("Beam") or object:IsA("Fire") or object:IsA("Smoke") or object:IsA("Sparkles") then
		saveProperty(object, "Enabled", false)
	end

	OptimizedCount += 1
end

local function updateDistantDetails()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local camPos = cam.CFrame.Position

	for _, inst in ipairs(CollectionService:GetTagged("PFixLagDistantDetail")) do
		if inst:IsA("BasePart") then
			local d = (inst.Position - camPos).Magnitude
			saveProperty(inst, "LocalTransparencyModifier", d > CONFIG.DistantDetailDistance and 1 or 0)
		end
	end
end

--========================================================
-- ENGINE CONTROL
--========================================================

local function applyOptimization()
	if Busy or Enabled then return end
	Busy = true
	Enabled = true
	OptimizedCount = 0
	if updateUI then updateUI() end

	connect(Workspace.DescendantAdded, function(obj)
		if Enabled then
			task.defer(function()
				if Enabled and obj.Parent then
					optimizeObject(obj)
				end
			end)
		end
	end)

	connect(Lighting.DescendantAdded, function(obj)
		if Enabled then
			task.defer(function()
				if Enabled and obj.Parent then
					optimizeLighting()
				end
			end)
		end
	end)

	connect(CollectionService:GetInstanceAddedSignal("PFixLagFoliage"), function(inst)
		if Enabled then
			hideTaggedParts(inst)
		end
	end)

	pcall(optimizeLighting)
	pcall(optimizeTerrain)

	for _, inst in ipairs(CollectionService:GetTagged("PFixLagFoliage")) do
		hideTaggedParts(inst)
	end

	local objects = Workspace:GetDescendants()
	for i, obj in ipairs(objects) do
		if not Enabled or Destroying then break end
		optimizeObject(obj)
		if i % CONFIG.ScanBatch == 0 then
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
	if Busy or not Enabled then return end
	Busy = true
	Enabled = false
	if updateUI then updateUI() end

	disconnectAll()
	restoreAll()

	Busy = false
	if updateUI then updateUI() end
end

local function toggleOptimization()
	if Busy then return end
	if Enabled then
		disableOptimization()
	else
		task.spawn(applyOptimization)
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
Panel.Size = UDim2.fromOffset(330, 212)
Panel.Position = UDim2.new(0.5, -165, 0.72, 0)
Panel.BackgroundColor3 = CONFIG.Background
Panel.BorderSizePixel = 0
Panel.ClipsDescendants = true
Panel.Parent = Gui

Instance.new("UICorner", Panel).CornerRadius = UDim.new(0, 14)

local Stroke = Instance.new("UIStroke")
Stroke.Color = CONFIG.Surface2
Stroke.Thickness = 1.5
Stroke.Parent = Panel

local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 50)
Header.BackgroundTransparency = 1
Header.Parent = Panel

local Logo = Instance.new("TextLabel")
Logo.Size = UDim2.new(1, -100, 0, 24)
Logo.Position = UDim2.fromOffset(12, 5)
Logo.BackgroundTransparency = 1
Logo.Text = CONFIG.Logo
Logo.TextColor3 = CONFIG.Accent
Logo.Font = Enum.Font.GothamBlack
Logo.TextSize = 19
Logo.TextXAlignment = Enum.TextXAlignment.Left
Logo.Parent = Header

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -100, 0, 16)
Title.Position = UDim2.fromOffset(12, 29)
Title.BackgroundTransparency = 1
Title.Text = CONFIG.Name .. "  v" .. CONFIG.Version
Title.TextColor3 = CONFIG.Muted
Title.Font = Enum.Font.Gotham
Title.TextSize = 10
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Header

local MinButton = Instance.new("TextButton")
MinButton.Size = UDim2.fromOffset(28, 26)
MinButton.Position = UDim2.new(1, -68, 0, 11)
MinButton.BackgroundColor3 = CONFIG.Surface
MinButton.TextColor3 = CONFIG.Text
MinButton.Font = Enum.Font.GothamBold
MinButton.TextSize = 14
MinButton.Text = "-"
MinButton.Parent = Header
Instance.new("UICorner", MinButton).CornerRadius = UDim.new(0, 7)

local CloseButton = Instance.new("TextButton")
CloseButton.Size = UDim2.fromOffset(28, 26)
CloseButton.Position = UDim2.new(1, -36, 0, 11)
CloseButton.BackgroundColor3 = CONFIG.Surface
CloseButton.TextColor3 = CONFIG.Danger
CloseButton.Font = Enum.Font.GothamBold
CloseButton.TextSize = 15
CloseButton.Text = "X"
CloseButton.Parent = Header
Instance.new("UICorner", CloseButton).CornerRadius = UDim.new(0, 7)

local Body = Instance.new("Frame")
Body.Size = UDim2.new(1, 0, 1, -50)
Body.Position = UDim2.fromOffset(0, 50)
Body.BackgroundTransparency = 1
Body.Parent = Panel

local ToggleButton = Instance.new("TextButton")
ToggleButton.Size = UDim2.new(1, -24, 0, 38)
ToggleButton.Position = UDim2.fromOffset(12, 8)
ToggleButton.BackgroundColor3 = CONFIG.Surface
ToggleButton.TextColor3 = CONFIG.Text
ToggleButton.Font = Enum.Font.GothamBold
ToggleButton.TextSize = 13
ToggleButton.Text = "OFF"
ToggleButton.Parent = Body
Instance.new("UICorner", ToggleButton).CornerRadius = UDim.new(0, 8)

local Monitor = Instance.new("Frame")
Monitor.Size = UDim2.new(1, -24, 0, 54)
Monitor.Position = UDim2.fromOffset(12, 56)
Monitor.BackgroundColor3 = CONFIG.Surface
Monitor.BorderSizePixel = 0
Monitor.Parent = Body
Instance.new("UICorner", Monitor).CornerRadius = UDim.new(0, 8)

local FPSLabel = Instance.new("TextLabel")
FPSLabel.Size = UDim2.new(1, -16, 0, 22)
FPSLabel.Position = UDim2.fromOffset(10, 5)
FPSLabel.BackgroundTransparency = 1
FPSLabel.Text = "FPS: --"
FPSLabel.TextColor3 = CONFIG.Accent
FPSLabel.Font = Enum.Font.GothamBold
FPSLabel.TextSize = 13
FPSLabel.TextXAlignment = Enum.TextXAlignment.Left
FPSLabel.Parent = Monitor

local MetaLabel = Instance.new("TextLabel")
MetaLabel.Size = UDim2.new(1, -16, 0, 18)
MetaLabel.Position = UDim2.fromOffset(10, 29)
MetaLabel.BackgroundTransparency = 1
MetaLabel.Text = "FRAME: -- ms  |  OBJ: 0"
MetaLabel.TextColor3 = CONFIG.Muted
MetaLabel.Font = Enum.Font.Gotham
MetaLabel.TextSize = 10
MetaLabel.TextXAlignment = Enum.TextXAlignment.Left
MetaLabel.Parent = Monitor

local Status = Instance.new("TextLabel")
Status.Size = UDim2.new(1, -24, 0, 20)
Status.Position = UDim2.fromOffset(12, 124)
Status.BackgroundTransparency = 1
Status.Text = "System ready"
Status.TextColor3 = CONFIG.Muted
Status.Font = Enum.Font.GothamBold
Status.TextSize = 10
Status.TextXAlignment = Enum.TextXAlignment.Left
Status.Parent = Body

-- Confirm overlay
local Overlay = Instance.new("Frame")
Overlay.Size = UDim2.fromScale(1, 1)
Overlay.BackgroundColor3 = Color3.new(0, 0, 0)
Overlay.BackgroundTransparency = 0.4
Overlay.Visible = false
Overlay.ZIndex = 20
Overlay.Parent = Panel

local Dialog = Instance.new("Frame")
Dialog.Size = UDim2.fromOffset(260, 112)
Dialog.Position = UDim2.new(0.5, -130, 0.5, -56)
Dialog.BackgroundColor3 = CONFIG.Surface
Dialog.ZIndex = 21
Dialog.Parent = Overlay
Instance.new("UICorner", Dialog).CornerRadius = UDim.new(0, 10)

local DialogMsg = Instance.new("TextLabel")
DialogMsg.Size = UDim2.new(1, -20, 0, 44)
DialogMsg.Position = UDim2.fromOffset(10, 10)
DialogMsg.BackgroundTransparency = 1
DialogMsg.Text = "Close PFixLag and restore settings?"
DialogMsg.TextColor3 = CONFIG.Text
DialogMsg.Font = Enum.Font.GothamBold
DialogMsg.TextSize = 12
DialogMsg.TextWrapped = true
DialogMsg.ZIndex = 22
DialogMsg.Parent = Dialog

local CancelBtn = Instance.new("TextButton")
CancelBtn.Size = UDim2.fromOffset(112, 30)
CancelBtn.Position = UDim2.fromOffset(12, 68)
CancelBtn.BackgroundColor3 = CONFIG.Surface2
CancelBtn.TextColor3 = CONFIG.Text
CancelBtn.Font = Enum.Font.GothamBold
CancelBtn.TextSize = 11
CancelBtn.Text = "CANCEL"
CancelBtn.ZIndex = 22
CancelBtn.Parent = Dialog
Instance.new("UICorner", CancelBtn).CornerRadius = UDim.new(0, 7)

local ConfirmBtn = Instance.new("TextButton")
ConfirmBtn.Size = UDim2.fromOffset(112, 30)
ConfirmBtn.Position = UDim2.fromOffset(136, 68)
ConfirmBtn.BackgroundColor3 = CONFIG.Danger
ConfirmBtn.TextColor3 = CONFIG.Text
ConfirmBtn.Font = Enum.Font.GothamBold
ConfirmBtn.TextSize = 11
ConfirmBtn.Text = "CLOSE"
ConfirmBtn.ZIndex = 22
ConfirmBtn.Parent = Dialog
Instance.new("UICorner", ConfirmBtn).CornerRadius = UDim.new(0, 7)

updateUI = function()
	if Busy then
		Status.Text = Enabled and "Optimizing..." or "Restoring..."
		Status.TextColor3 = CONFIG.Warn
		return
	end

	if Enabled then
		ToggleButton.Text = "ON"
		ToggleButton.BackgroundColor3 = Color3.fromRGB(25, 115, 80)
		Status.Text = "Optimization active"
		Status.TextColor3 = CONFIG.Accent
		Stroke.Color = CONFIG.Accent
	else
		ToggleButton.Text = "OFF"
		ToggleButton.BackgroundColor3 = CONFIG.Surface
		Status.Text = "System ready"
		Status.TextColor3 = CONFIG.Muted
		Stroke.Color = CONFIG.Surface2
	end
end

ToggleButton.MouseButton1Click:Connect(function()
	toggleOptimization()
	updateUI()
end)

MinButton.MouseButton1Click:Connect(function()
	Minimized = not Minimized
	if Minimized then
		Body.Visible = false
		MinButton.Text = "+"
		TweenService:Create(Panel, TweenInfo.new(0.2), {Size = UDim2.fromOffset(330, 50)}):Play()
	else
		MinButton.Text = "-"
		TweenService:Create(Panel, TweenInfo.new(0.2), {Size = UDim2.fromOffset(330, 212)}):Play()
		task.delay(0.15, function()
			if not Minimized then Body.Visible = true end
		end)
	end
end)

CloseButton.MouseButton1Click:Connect(function()
	if not Destroying then
		Overlay.Visible = true
	end
end)

CancelBtn.MouseButton1Click:Connect(function()
	Overlay.Visible = false
end)

ConfirmBtn.MouseButton1Click:Connect(function()
	if Destroying then return end
	Destroying = true
	Enabled = false
	disconnectAll()
	restoreAll()
	Gui:Destroy()
end)

-- FPS Monitor
local acc, frames = 0, 0
connect(RunService.RenderStepped, function(dt)
	acc += dt
	frames += 1
	if acc >= 0.5 then
		local fps = math.floor(frames / acc)
		local ms = 1000 / math.max(fps, 1)
		FPSLabel.Text = "FPS: " .. fps
		MetaLabel.Text = string.format("FRAME: %.2f ms  |  OBJ: %d", ms, OptimizedCount)
		if fps < 30 then
			FPSLabel.TextColor3 = CONFIG.Danger
		elseif fps < 50 then
			FPSLabel.TextColor3 = CONFIG.Warn
		else
			FPSLabel.TextColor3 = CONFIG.Accent
		end
		acc, frames = 0, 0
	end
end)

-- Drag
local dragging, dragStart, startPos, dragInput

Header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = Panel.Position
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
		Panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
	end
end)

Gui.Destroying:Connect(function()
	if Enabled then disableOptimization() end
	disconnectAll()
	restoreAll()
end)

updateUI()
print("[PFixLag] Ultimate v5.3 initialized")

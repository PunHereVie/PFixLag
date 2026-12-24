--========================================================
-- PFixLag v5.6 ULTIMATE (RGB Border + Mini Square 54x54 + Full Optimizers)
-- Compact UI, Keep Color, Clean Drag, Full Restore
--========================================================

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")

local CONFIG = {
	Name = "PFixLag",
	Logo = "PFixLg",
	Version = "5.6",

	Background = Color3.fromRGB(15, 17, 21),
	Surface = Color3.fromRGB(25, 28, 34),
	Surface2 = Color3.fromRGB(34, 38, 45),

	Accent = Color3.fromRGB(77, 215, 153),
	Warn = Color3.fromRGB(235, 190, 90),
	Text = Color3.fromRGB(240, 242, 245),
	Muted = Color3.fromRGB(145, 151, 162),
	Danger = Color3.fromRGB(235, 85, 85),

	KeepColorOnly = true,
	StripClothing = false, -- Đổi true nếu muốn xóa luôn áo/quần người chơi
	RainbowBorder = true,
	RainbowSpeed = 145, -- Độ/giây
	ParticleRateMultiplier = 0.2,
	ParticleLifetimeMultiplier = 0.4,
	DistantDetailDistance = 180,
	ScanBatch = 350,

	-- Shadow Extreme
	ShadowExtreme = true,
	DisableWorkspaceLights = false, -- Đổi true nếu muốn tắt hẳn đèn phụ trong Workspace

	-- Effect Cleaner
	EffectCleaner = true,
	EffectRateMultiplier = 0.1,
	EffectLifetimeMultiplier = 0.25,

	-- Trail Optimizer
	TrailOptimizer = true,
	TrailDisableCompletely = true,
	TrailWidthScale = 0.15,

	-- Sound Optimizer
	SoundOptimizer = true,
	SoundVolumeScale = 0.25,
	MuteLoopingAmbientSounds = false,
}

local CONFIG_HITBOX = {
	Enabled = false, -- Bật/tắt qua nút HBX trên UI
	PreviewDuration = 1.6,
	MaxBoxes = 40,
	Color = Color3.fromRGB(255, 70, 70),
	Keywords = { "hitbox", "skill", "aoe", "slash", "dmg", "damage", "blast", "wave", "attack" },
}

local FULL_SIZE = UDim2.fromOffset(268, 196)
local MINI_SIZE = UDim2.fromOffset(54, 54)

local OldUI = PlayerGui:FindFirstChild("PFixLagUI")
if OldUI then
	pcall(function() OldUI:Destroy() end)
end

local Enabled = false
local Busy = false
local Minimized = false
local Destroying = false
local OptimizedCount = 0

local Backup = {}
local TextureBackup = {}
local Connections = {}
local ActiveBoxes = {}
local HitboxConnections = {}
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

local function restoreTextures()
	for obj, parent in pairs(TextureBackup) do
		if typeof(obj) == "Instance" and parent and parent.Parent then
			pcall(function()
				obj.Parent = parent
			end)
		end
	end
	clearMap(TextureBackup)
end

local function restoreAll()
	restoreTextures()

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
-- Shadow Extreme
--========================================================

local function optimizeLighting()
	saveProperty(Lighting, "GlobalShadows", false)

	if CONFIG.ShadowExtreme then
		saveProperty(Lighting, "EnvironmentSpecularScale", 0)
		saveProperty(Lighting, "EnvironmentDiffuseScale", 0)
	end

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
			if CONFIG.ShadowExtreme and CONFIG.DisableWorkspaceLights then
				saveProperty(obj, "Enabled", false)
			end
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

--========================================================
-- Effect Cleaner / Trail Optimizer / Sound Optimizer
--========================================================

local function cleanEffect(obj)
	if not CONFIG.EffectCleaner or not obj then return end

	if obj:IsA("ParticleEmitter") then
		local okRate, rate = pcall(function() return obj.Rate end)
		local okLife, life = pcall(function() return obj.Lifetime end)
		local multRate = CONFIG.ShadowExtreme and CONFIG.EffectRateMultiplier or CONFIG.ParticleRateMultiplier
		local multLife = CONFIG.ShadowExtreme and CONFIG.EffectLifetimeMultiplier or CONFIG.ParticleLifetimeMultiplier

		if okRate and type(rate) == "number" then
			saveProperty(obj, "Rate", rate * multRate)
		end
		if okLife and typeof(life) == "NumberRange" then
			saveProperty(
				obj,
				"Lifetime",
				NumberRange.new(life.Min * multLife, life.Max * multLife)
			)
		end
		saveProperty(obj, "LightEmission", 0)
		saveProperty(obj, "LightInfluence", 1)
	elseif obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("Sparkles") then
		saveProperty(obj, "Enabled", false)
	elseif obj:IsA("Explosion") then
		saveProperty(obj, "BlastRadius", 0)
	end
end

local function optimizeTrail(obj)
	if not CONFIG.TrailOptimizer or not obj then return end

	if obj:IsA("Trail") or obj:IsA("Beam") then
		if CONFIG.TrailDisableCompletely then
			saveProperty(obj, "Enabled", false)
		else
			local okWidth, width = pcall(function() return obj.WidthScale end)
			if okWidth and typeof(width) == "NumberSequence" then
				saveProperty(obj, "WidthScale", NumberSequence.new(0.02))
			end
		end
	end
end

local function optimizeSound(obj)
	if not CONFIG.SoundOptimizer or not obj or not obj:IsA("Sound") then return end

	if CONFIG.MuteLoopingAmbientSounds and obj.Looped then
		saveProperty(obj, "Volume", 0)
		return
	end

	local okVol, vol = pcall(function() return obj.Volume end)
	if okVol and type(vol) == "number" and vol > 0 then
		saveProperty(obj, "Volume", math.clamp(vol * CONFIG.SoundVolumeScale, 0, 10))
	end
end

local function stripTextureKeepColor(obj)
	if not CONFIG.KeepColorOnly or not obj or typeof(obj) ~= "Instance" then
		return
	end

	if obj:IsA("Decal") or obj:IsA("Texture") then
		saveProperty(obj, "Transparency", 1)

	elseif obj:IsA("MeshPart") then
		saveProperty(obj, "TextureID", "")
		saveProperty(obj, "Material", Enum.Material.SmoothPlastic)

	elseif obj:IsA("Part") or obj:IsA("UnionOperation") or obj:IsA("CornerWedgePart") or obj:IsA("WedgePart") then
		saveProperty(obj, "Material", Enum.Material.SmoothPlastic)

	elseif obj:IsA("SpecialMesh") then
		saveProperty(obj, "TextureId", "")

	elseif obj:IsA("SurfaceAppearance") then
		if TextureBackup[obj] == nil then
			TextureBackup[obj] = obj.Parent
		end
		pcall(function()
			obj.Parent = nil
		end)

	elseif CONFIG.StripClothing then
		if obj:IsA("Shirt") then
			saveProperty(obj, "ShirtTemplate", "")
		elseif obj:IsA("Pants") then
			saveProperty(obj, "PantsTemplate", "")
		elseif obj:IsA("ShirtGraphic") then
			saveProperty(obj, "Graphic", "")
		end
	end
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
	elseif object:IsA("Light") then
		saveProperty(object, "Shadows", false)
		if CONFIG.ShadowExtreme and CONFIG.DisableWorkspaceLights then
			saveProperty(object, "Enabled", false)
		end
	elseif object:IsA("Sound") then
		optimizeSound(object)
	end

	cleanEffect(object)
	optimizeTrail(object)
	stripTextureKeepColor(object)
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
-- Skill VFX Removal + Hitbox Preview (Heuristic)
--========================================================

local function isPlayerRigPart(obj)
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char and obj:IsDescendantOf(char) then
			return true
		end
	end
	return false
end

local function looksLikeSkillPart(part)
	if not part:IsA("BasePart") then return false end
	if isPlayerRigPart(part) then return false end
	if part.Anchored == false and part.Size.Magnitude > 60 then return false end

	local name = string.lower(part.Name)
	for _, kw in ipairs(CONFIG_HITBOX.Keywords) do
		if string.find(name, kw, 1, true) then
			return true
		end
	end

	for _, child in ipairs(part:GetChildren()) do
		if child:IsA("ParticleEmitter") or child:IsA("Trail") or child:IsA("Beam") then
			return true
		end
	end
	return false
end

local function stripSkillVFX(container)
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") then
			saveProperty(d, "Enabled", false)
		elseif d:IsA("Decal") or d:IsA("Texture") then
			saveProperty(d, "Transparency", 1)
		end
	end
end

local function attachHitboxPreview(part)
	if not CONFIG_HITBOX.Enabled or #ActiveBoxes >= CONFIG_HITBOX.MaxBoxes then
		return
	end
	if part:FindFirstChild("PFixLagHitboxBox") then
		return
	end

	local ok, box = pcall(function()
		local sel = Instance.new("SelectionBox")
		sel.Name = "PFixLagHitboxBox"
		sel.Adornee = part
		sel.Color3 = CONFIG_HITBOX.Color
		sel.LineThickness = 0.05
		sel.SurfaceTransparency = 0.78
		sel.SurfaceColor3 = CONFIG_HITBOX.Color
		sel.Parent = part
		return sel
	end)

	if not ok or not box then return end
	table.insert(ActiveBoxes, box)

	task.delay(CONFIG_HITBOX.PreviewDuration, function()
		if box and box.Parent then
			pcall(function() box:Destroy() end)
		end
		for i = #ActiveBoxes, 1, -1 do
			if ActiveBoxes[i] == box then
				table.remove(ActiveBoxes, i)
				break
			end
		end
	end)
end

local function clearSkillHitboxMode()
	for _, conn in ipairs(HitboxConnections) do
		pcall(function()
			if conn and conn.Connected then
				conn:Disconnect()
			end
		end)
	end
	table.clear(HitboxConnections)

	for _, box in ipairs(ActiveBoxes) do
		pcall(function()
			if box and box.Parent then
				box:Destroy()
			end
		end)
	end
	table.clear(ActiveBoxes)
end

local function enableSkillHitboxMode()
	clearSkillHitboxMode()
	if not CONFIG_HITBOX.Enabled or not Enabled then return end

	local conn = connect(Workspace.DescendantAdded, function(obj)
		if not Enabled or not CONFIG_HITBOX.Enabled or Destroying then return end
		task.defer(function()
			if not obj or not obj.Parent then return end
			if obj:IsA("BasePart") and looksLikeSkillPart(obj) then
				pcall(stripSkillVFX, obj)
				attachHitboxPreview(obj)
			end
		end)
	end)
	if conn then
		table.insert(HitboxConnections, conn)
	end
end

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

	connect(SoundService.DescendantAdded, function(obj)
		if Enabled and obj:IsA("Sound") then
			task.defer(function()
				if Enabled and obj.Parent then
					optimizeSound(obj)
				end
			end)
		end
	end)

	connect(Lighting.DescendantAdded, function()
		if Enabled then
			task.defer(function()
				if Enabled then optimizeLighting() end
			end)
		end
	end)

	connect(CollectionService:GetInstanceAddedSignal("PFixLagFoliage"), function(inst)
		if Enabled then hideTaggedParts(inst) end
	end)

	pcall(optimizeLighting)
	pcall(optimizeTerrain)
	enableSkillHitboxMode()

	if CONFIG.SoundOptimizer then
		for _, s in ipairs(SoundService:GetDescendants()) do
			if s:IsA("Sound") then
				optimizeSound(s)
			end
		end
	end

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

	clearSkillHitboxMode()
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

-- UI gọn (268x196) + Mini Square Logo (54x54 khít border)
local Gui = Instance.new("ScreenGui")
Gui.Name = "PFixLagUI"
Gui.ResetOnSpawn = false
Gui.DisplayOrder = 100
Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
Gui.Parent = PlayerGui

local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"
Panel.Size = FULL_SIZE
Panel.Position = UDim2.new(0.5, -134, 0.76, 0)
Panel.BackgroundColor3 = CONFIG.Background
Panel.BorderSizePixel = 0
Panel.ClipsDescendants = true
Panel.Parent = Gui

local PanelCorner = Instance.new("UICorner")
PanelCorner.CornerRadius = UDim.new(0, 12)
PanelCorner.Parent = Panel

local Stroke = Instance.new("UIStroke")
Stroke.Color = CONFIG.RainbowBorder and Color3.fromRGB(255, 255, 255) or CONFIG.Surface2
Stroke.Thickness = CONFIG.RainbowBorder and 2 or 1.3
Stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
Stroke.Parent = Panel

local RainbowGrad = Instance.new("UIGradient")
RainbowGrad.Enabled = CONFIG.RainbowBorder
RainbowGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 50, 50)),
	ColorSequenceKeypoint.new(0.16, Color3.fromRGB(255, 160, 0)),
	ColorSequenceKeypoint.new(0.32, Color3.fromRGB(255, 240, 50)),
	ColorSequenceKeypoint.new(0.48, Color3.fromRGB(60, 235, 120)),
	ColorSequenceKeypoint.new(0.64, Color3.fromRGB(40, 190, 255)),
	ColorSequenceKeypoint.new(0.80, Color3.fromRGB(160, 80, 255)),
	ColorSequenceKeypoint.new(0.92, Color3.fromRGB(255, 50, 180)),
	ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 50, 50)),
})
RainbowGrad.Parent = Stroke

local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 38)
Header.BackgroundColor3 = CONFIG.Surface
Header.BorderSizePixel = 0
Header.Active = true
Header.Parent = Panel

local Logo = Instance.new("TextLabel")
Logo.Size = UDim2.new(1, -80, 1, 0)
Logo.Position = UDim2.fromOffset(10, 0)
Logo.BackgroundTransparency = 1
Logo.Text = CONFIG.Logo .. " v" .. CONFIG.Version
Logo.TextColor3 = CONFIG.Accent
Logo.Font = Enum.Font.GothamBlack
Logo.TextSize = 14
Logo.TextXAlignment = Enum.TextXAlignment.Left
Logo.Parent = Header

local MinButton = Instance.new("TextButton")
MinButton.Size = UDim2.fromOffset(24, 24)
MinButton.Position = UDim2.new(1, -58, 0.5, -12)
MinButton.BackgroundColor3 = CONFIG.Surface2
MinButton.TextColor3 = CONFIG.Text
MinButton.Font = Enum.Font.GothamBold
MinButton.TextSize = 13
MinButton.Text = "-"
MinButton.Parent = Header
Instance.new("UICorner", MinButton).CornerRadius = UDim.new(0, 6)

local CloseButton = Instance.new("TextButton")
CloseButton.Size = UDim2.fromOffset(24, 24)
CloseButton.Position = UDim2.new(1, -30, 0.5, -12)
CloseButton.BackgroundColor3 = CONFIG.Surface2
CloseButton.TextColor3 = CONFIG.Danger
CloseButton.Font = Enum.Font.GothamBold
CloseButton.TextSize = 13
CloseButton.Text = "X"
CloseButton.Parent = Header
Instance.new("UICorner", CloseButton).CornerRadius = UDim.new(0, 6)

local MiniSquare = Instance.new("TextButton")
MiniSquare.Name = "MiniLogoSquare"
MiniSquare.Size = UDim2.fromScale(1, 1)
MiniSquare.BackgroundColor3 = CONFIG.Background
MiniSquare.BackgroundTransparency = 0
MiniSquare.Text = CONFIG.Logo
MiniSquare.TextColor3 = CONFIG.Accent
MiniSquare.Font = Enum.Font.GothamBlack
MiniSquare.TextSize = 11
MiniSquare.Visible = false
MiniSquare.AutoButtonColor = false
MiniSquare.Active = true
MiniSquare.Parent = Panel

local Body = Instance.new("Frame")
Body.Size = UDim2.new(1, 0, 1, -38)
Body.Position = UDim2.fromOffset(0, 38)
Body.BackgroundTransparency = 1
Body.Parent = Panel

local ToggleButton = Instance.new("TextButton")
ToggleButton.Size = UDim2.new(0.62, -14, 0, 34)
ToggleButton.Position = UDim2.fromOffset(10, 10)
ToggleButton.BackgroundColor3 = CONFIG.Surface
ToggleButton.TextColor3 = CONFIG.Text
ToggleButton.Font = Enum.Font.GothamBold
ToggleButton.TextSize = 12
ToggleButton.Text = "OFF"
ToggleButton.Parent = Body
Instance.new("UICorner", ToggleButton).CornerRadius = UDim.new(0, 8)

local HitboxButton = Instance.new("TextButton")
HitboxButton.Size = UDim2.new(0.38, -10, 0, 34)
HitboxButton.Position = UDim2.new(0.62, 0, 0, 10)
HitboxButton.BackgroundColor3 = CONFIG.Surface
HitboxButton.TextColor3 = CONFIG.Muted
HitboxButton.Font = Enum.Font.GothamBold
HitboxButton.TextSize = 11
HitboxButton.Text = "HBX: OFF"
HitboxButton.Parent = Body
Instance.new("UICorner", HitboxButton).CornerRadius = UDim.new(0, 8)

local Stats = Instance.new("TextLabel")
Stats.Size = UDim2.new(1, -20, 0, 34)
Stats.Position = UDim2.fromOffset(10, 52)
Stats.BackgroundColor3 = CONFIG.Surface
Stats.TextColor3 = CONFIG.Accent
Stats.Font = Enum.Font.GothamBold
Stats.TextSize = 11
Stats.Text = "FPS: --  |  OBJ: 0"
Stats.Parent = Body
Instance.new("UICorner", Stats).CornerRadius = UDim.new(0, 8)

local Status = Instance.new("TextLabel")
Status.Size = UDim2.new(1, -20, 0, 20)
Status.Position = UDim2.fromOffset(10, 94)
Status.BackgroundTransparency = 1
Status.Text = "Ready (Shadow EX + FX)"
Status.TextColor3 = CONFIG.Muted
Status.Font = Enum.Font.Gotham
Status.TextSize = 10
Status.TextXAlignment = Enum.TextXAlignment.Left
Status.Parent = Body

local Overlay = Instance.new("Frame")
Overlay.Size = UDim2.fromScale(1, 1)
Overlay.BackgroundColor3 = Color3.new(0, 0, 0)
Overlay.BackgroundTransparency = 0.45
Overlay.Visible = false
Overlay.ZIndex = 20
Overlay.Parent = Panel

local Dialog = Instance.new("Frame")
Dialog.Size = UDim2.fromOffset(220, 94)
Dialog.Position = UDim2.new(0.5, -110, 0.5, -47)
Dialog.BackgroundColor3 = CONFIG.Surface
Dialog.ZIndex = 21
Dialog.Parent = Overlay
Instance.new("UICorner", Dialog).CornerRadius = UDim.new(0, 9)

local DialogMsg = Instance.new("TextLabel")
DialogMsg.Size = UDim2.new(1, -16, 0, 38)
DialogMsg.Position = UDim2.fromOffset(8, 8)
DialogMsg.BackgroundTransparency = 1
DialogMsg.Text = "Close & restore?"
DialogMsg.TextColor3 = CONFIG.Text
DialogMsg.Font = Enum.Font.GothamBold
DialogMsg.TextSize = 12
DialogMsg.ZIndex = 22
DialogMsg.Parent = Dialog

local CancelBtn = Instance.new("TextButton")
CancelBtn.Size = UDim2.fromOffset(96, 28)
CancelBtn.Position = UDim2.fromOffset(10, 56)
CancelBtn.BackgroundColor3 = CONFIG.Surface2
CancelBtn.TextColor3 = CONFIG.Text
CancelBtn.Font = Enum.Font.GothamBold
CancelBtn.TextSize = 11
CancelBtn.Text = "CANCEL"
CancelBtn.ZIndex = 22
CancelBtn.Parent = Dialog
Instance.new("UICorner", CancelBtn).CornerRadius = UDim.new(0, 6)

local ConfirmBtn = Instance.new("TextButton")
ConfirmBtn.Size = UDim2.fromOffset(96, 28)
ConfirmBtn.Position = UDim2.fromOffset(114, 56)
ConfirmBtn.BackgroundColor3 = CONFIG.Danger
ConfirmBtn.TextColor3 = CONFIG.Text
ConfirmBtn.Font = Enum.Font.GothamBold
ConfirmBtn.TextSize = 11
ConfirmBtn.Text = "CLOSE"
ConfirmBtn.ZIndex = 22
ConfirmBtn.Parent = Dialog
Instance.new("UICorner", ConfirmBtn).CornerRadius = UDim.new(0, 6)

updateUI = function()
	if Busy then
		Status.Text = Enabled and "Optimizing..." or "Restoring..."
		Status.TextColor3 = CONFIG.Warn
		return
	end
	if Enabled then
		ToggleButton.Text = "ON"
		ToggleButton.BackgroundColor3 = Color3.fromRGB(25, 115, 80)
		Status.Text = CONFIG_HITBOX.Enabled and "Active + Hitbox VFX" or "Active (Shadow EX + FX)"
		Status.TextColor3 = CONFIG.Accent
		if not CONFIG.RainbowBorder then Stroke.Color = CONFIG.Accent end
	else
		ToggleButton.Text = "OFF"
		ToggleButton.BackgroundColor3 = CONFIG.Surface
		Status.Text = "Ready (Shadow EX + FX)"
		Status.TextColor3 = CONFIG.Muted
		if not CONFIG.RainbowBorder then Stroke.Color = CONFIG.Surface2 end
	end

	if CONFIG_HITBOX.Enabled then
		HitboxButton.Text = "HBX: ON"
		HitboxButton.BackgroundColor3 = Color3.fromRGB(115, 38, 42)
		HitboxButton.TextColor3 = CONFIG.Text
	else
		HitboxButton.Text = "HBX: OFF"
		HitboxButton.BackgroundColor3 = CONFIG.Surface
		HitboxButton.TextColor3 = CONFIG.Muted
	end
end

local function setMinimized(state)
	Minimized = state
	Overlay.Visible = false
	if Minimized then
		Header.Visible = false
		Body.Visible = false
		MiniSquare.Visible = true
		PanelCorner.CornerRadius = UDim.new(0, 8)
		Stroke.Thickness = CONFIG.RainbowBorder and 2.4 or 1.4
		TweenService:Create(Panel, TweenInfo.new(0.16), { Size = MINI_SIZE }):Play()
	else
		MiniSquare.Visible = false
		PanelCorner.CornerRadius = UDim.new(0, 12)
		Stroke.Thickness = CONFIG.RainbowBorder and 2 or 1.3
		TweenService:Create(Panel, TweenInfo.new(0.16), { Size = FULL_SIZE }):Play()
		task.delay(0.1, function()
			if not Minimized and not Destroying then
				Header.Visible = true
				Body.Visible = true
			end
		end)
	end
end

ToggleButton.MouseButton1Click:Connect(function()
	toggleOptimization()
	updateUI()
end)

HitboxButton.MouseButton1Click:Connect(function()
	CONFIG_HITBOX.Enabled = not CONFIG_HITBOX.Enabled
	if Enabled and CONFIG_HITBOX.Enabled then
		enableSkillHitboxMode()
	else
		clearSkillHitboxMode()
	end
	updateUI()
end)

MinButton.MouseButton1Click:Connect(function()
	if not Destroying then
		setMinimized(true)
	end
end)

CloseButton.MouseButton1Click:Connect(function()
	if not Destroying then Overlay.Visible = true end
end)

CancelBtn.MouseButton1Click:Connect(function()
	Overlay.Visible = false
end)

ConfirmBtn.MouseButton1Click:Connect(function()
	if Destroying then return end
	Destroying = true
	Enabled = false
	clearSkillHitboxMode()
	disconnectAll()
	restoreAll()
	Gui:Destroy()
end)

-- FPS monitor + Rainbow border chase
local acc, frames = 0, 0
connect(RunService.RenderStepped, function(dt)
	if Destroying or not Gui.Parent then return end

	if CONFIG.RainbowBorder then
		RainbowGrad.Rotation = (RainbowGrad.Rotation + dt * CONFIG.RainbowSpeed) % 360
	end

	acc += dt
	frames += 1
	if acc >= 0.5 then
		local fps = math.floor(frames / acc)
		Stats.Text = string.format("FPS: %d  |  OBJ: %d", fps, OptimizedCount)
		Stats.TextColor3 = fps < 30 and CONFIG.Danger or (fps < 50 and CONFIG.Warn or CONFIG.Accent)
		acc, frames = 0, 0
	end
end)

-- Drag CHỈ trên Header (hoặc MiniSquare khi thu nhỏ)
local dragging = false
local movedWhileDrag = false
local dragStart, startPos, activeInput

local function beginDrag(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		movedWhileDrag = false
		activeInput = input
		dragStart = input.Position
		startPos = Panel.Position
	end
end

Header.InputBegan:Connect(function(input)
	beginDrag(input)
end)

MiniSquare.InputBegan:Connect(function(input)
	beginDrag(input)
end)

MiniSquare.MouseButton1Click:Connect(function()
	if not movedWhileDrag and not Destroying then
		setMinimized(false)
	end
end)

connect(UserInputService.InputEnded, function(input)
	if input == activeInput then
		dragging = false
		activeInput = nil
	end
end)

connect(UserInputService.InputChanged, function(input)
	if dragging and input == activeInput and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position - dragStart
		if delta.Magnitude > 5 then
			movedWhileDrag = true
		end
		Panel.Position = UDim2.new(
			startPos.X.Scale,
			startPos.X.Offset + delta.X,
			startPos.Y.Scale,
			startPos.Y.Offset + delta.Y
		)
	end
end)

Gui.Destroying:Connect(function()
	if Enabled then disableOptimization() end
	clearSkillHitboxMode()
	disconnectAll()
	restoreAll()
end)

updateUI()
print("[PFixLag] v5.6 initialized")

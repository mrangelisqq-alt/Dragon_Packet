--[[
  AUTO STEAL
  LocalScript → StarterPlayerScripts  OR  run as executor script

  • Black UI + silver accents / outlines
  • Auto Steal only (packet lag / CFrame walk removed)
  • Steal bar + small menu, config save / load
  • Smaller menu + steal bar on phones (UI_SCALE / BAR_SCALE)
]]

local Players           = game:GetService("Players")
local UIS               = game:GetService("UserInputService")
local RunService        = game:GetService("RunService")
local TweenService      = game:GetService("TweenService")
local HttpService       = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService      = game:GetService("SoundService")
local CoreGui           = game:GetService("CoreGui")

local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui", 10)

----------------------------------------------------------------
-- Generation guard + cleanup
-- (same global as the old script, so an old copy still running gets stopped)
----------------------------------------------------------------
_G.VYNXPacketGen = (_G.VYNXPacketGen or 0) + 1
local GEN = _G.VYNXPacketGen

local function getProtectParent()
	local ok, hui = pcall(function()
		if type(gethui) == "function" then return gethui() end
		return nil
	end)
	if ok and hui then return hui end
	local ok2, cg = pcall(function() return CoreGui end)
	if ok2 and cg then return cg end
	return PlayerGui
end

local function wipeOld()
	local names = { "VYNXHubGui", "FadedPacketLagger", "VYNXPacketLagger", "scarletcc", "ScarletStealBar" }
	local function wipe(container)
		if not container then return end
		for _, n in ipairs(names) do
			local old = container:FindFirstChild(n)
			if old then pcall(function() old:Destroy() end) end
		end
		for _, c in ipairs(container:GetChildren()) do
			if c:IsA("ScreenGui") then
				local ln = string.lower(c.Name or "")
				if string.find(ln, "vynx", 1, true)
					or string.find(ln, "fadedpacket", 1, true)
					or string.find(ln, "scarlet", 1, true) then
					pcall(function() c:Destroy() end)
				end
			end
		end
	end
	pcall(function() wipe(CoreGui) end)
	pcall(function() wipe(PlayerGui) end)
	pcall(function() if type(gethui) == "function" then wipe(gethui()) end end)
end

wipeOld()

----------------------------------------------------------------
-- Theme (silver / black)
----------------------------------------------------------------
local C = {
	white      = Color3.fromRGB(245, 248, 255),
	purple     = Color3.fromRGB(192, 200, 210),   -- silver (main accent / ON)
	purpleLite = Color3.fromRGB(220, 225, 235),
	purpleDeep = Color3.fromRGB(140, 150, 165),
	text       = Color3.fromRGB(240, 244, 250),
	textDim    = Color3.fromRGB(170, 180, 195),
	textMuted  = Color3.fromRGB(120, 130, 145),
	green      = Color3.fromRGB(80, 220, 150),
	red        = Color3.fromRGB(255, 91, 130),
	card       = Color3.fromRGB(18, 18, 22),
	chip       = Color3.fromRGB(30, 30, 36),
	bgDark     = Color3.fromRGB(0, 0, 0),
	stroke     = Color3.fromRGB(192, 200, 210),
}

----------------------------------------------------------------
-- Helpers
----------------------------------------------------------------
local function guiCorner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 8)
	c.Parent = parent
	return c
end

local function guiStroke(parent, color, thickness, transparency)
	local s = Instance.new("UIStroke")
	s.Color = color or C.stroke
	s.Thickness = thickness or 0.8
	s.Transparency = transparency or 0.6
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function tween(obj, props, time, style, dir)
	local t = TweenService:Create(
		obj,
		TweenInfo.new(time or 0.16, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		props
	)
	t:Play()
	return t
end

----------------------------------------------------------------
-- Config
----------------------------------------------------------------
local CONFIG_FILE = "scarletcc.json"
local IS_MOBILE = UIS.TouchEnabled and not UIS.KeyboardEnabled

-- Phone sizes: 1 = full size, smaller number = smaller menu
local UI_SCALE  = IS_MOBILE and 0.8  or 1   -- main menu
local BAR_SCALE = IS_MOBILE and 0.65 or 1   -- steal bar

local DEFAULTS = {
	PosX        = nil,
	PosY        = nil,
	AutoStealOn = false,
	BarPosX     = nil,
	BarPosY     = nil,
}

local canSave = (typeof(writefile) == "function") and (typeof(readfile) == "function")
local canRead = canSave and (typeof(isfile) == "function")

local Config = {}
for k, v in pairs(DEFAULTS) do Config[k] = v end

local function loadConfig()
	if not canRead then return end
	local ok, data = pcall(function()
		if not isfile(CONFIG_FILE) then return nil end
		return HttpService:JSONDecode(readfile(CONFIG_FILE))
	end)
	if ok and type(data) == "table" then
		for k, _ in pairs(DEFAULTS) do
			if data[k] ~= nil then Config[k] = data[k] end
		end
	end
end

local savePending = false
local function saveConfig()
	if not canSave or savePending then return end
	savePending = true
	task.delay(0.4, function()
		savePending = false
		pcall(function()
			writefile(CONFIG_FILE, HttpService:JSONEncode(Config))
		end)
	end)
end

loadConfig()

Config.AutoStealOn = Config.AutoStealOn == true
if type(Config.PosX) ~= "number" or type(Config.PosY) ~= "number" then
	Config.PosX, Config.PosY = nil, nil
end
if type(Config.BarPosX) ~= "number" or type(Config.BarPosY) ~= "number" then
	Config.BarPosX, Config.BarPosY = nil, nil
end

----------------------------------------------------------------
-- Click sound
----------------------------------------------------------------
local clickSfx = Instance.new("Sound")
clickSfx.Name = "ScarletClick"
clickSfx.SoundId = "rbxassetid://9114282417"
clickSfx.Volume = 0.3
clickSfx.Parent = SoundService

local function playClick()
	clickSfx:Stop()
	clickSfx:Play()
end

----------------------------------------------------------------
-- Auto Steal
----------------------------------------------------------------
local Steal = {
	AutoStealEnabled = false,
	Radius           = 61,
	TriggerRadius    = 14,
	Duration         = 1.3,
	Data             = {},
}

local isStealing          = false
local normalStealProgress = 0
local normalStealPaused   = false
local stealBarForce       = nil
local stealBarStatus      = nil

local STOP_TIME   = 0.96
local STOP_RADIUS = 9
local STOP_AT     = 0.90

local Conns = {}

local function setStealProgress(p)
	normalStealProgress = math.clamp(p or 0, 0, 1)
	pcall(function() getgenv()._AS_StealProgress = normalStealProgress end)
end

local function isMyPlot(name)
	local plot = workspace:FindFirstChild("Plots") and workspace.Plots:FindFirstChild(name)
	if not plot then return false end
	local sign = plot:FindFirstChild("PlotSign")
	local yb = sign and sign:FindFirstChild("YourBase")
	return yb and yb:IsA("BillboardGui") and yb.Enabled == true
end

local function findNearest()
	local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	if not root then return nil, nil end
	local plots = workspace:FindFirstChild("Plots")
	if not plots then return nil, nil end

	local best, bestDist, bestName = nil, math.huge, nil
	for _, plot in ipairs(plots:GetChildren()) do
		if isMyPlot(plot.Name) then continue end
		local pods = plot:FindFirstChild("AnimalPodiums")
		if not pods then continue end
		for _, pod in ipairs(pods:GetChildren()) do
			pcall(function()
				local spawn = pod.Base and pod.Base:FindFirstChild("Spawn")
				if spawn then
					local dist = (spawn.Position - root.Position).Magnitude
					if dist < bestDist and dist <= Steal.TriggerRadius then
						local att = spawn:FindFirstChild("PromptAttachment")
						if att then
							for _, c in ipairs(att:GetChildren()) do
								if c:IsA("ProximityPrompt") and c.ActionText and c.ActionText:find("Steal") then
									best, bestDist, bestName = c, dist, pod.Name
									break
								end
							end
						end
					end
				end
			end)
		end
	end
	return best, bestName
end

local function doSteal(prompt, name)
	if isStealing then return end
	if not prompt then return end

	if not Steal.Data[prompt] then
		Steal.Data[prompt] = { hold = {}, trigger = {}, ready = true }
		pcall(function()
			if getconnections then
				for _, c in ipairs(getconnections(prompt.PromptButtonHoldBegan)) do
					if c.Function then table.insert(Steal.Data[prompt].hold, c.Function) end
				end
				for _, c in ipairs(getconnections(prompt.Triggered)) do
					if c.Function then table.insert(Steal.Data[prompt].trigger, c.Function) end
				end
			end
		end)
	end

	local data = Steal.Data[prompt]
	if not data.ready then return end
	data.ready = false
	isStealing = true
	stealBarForce = nil
	stealBarStatus = nil
	setStealProgress(0)

	task.spawn(function()
		for _, f in ipairs(data.hold) do task.spawn(f) end
		local start = tick()
		local fired = false

		while isStealing and Steal.AutoStealEnabled and _G.VYNXPacketGen == GEN do
			local t = tick() - start
			if t >= STOP_TIME then break end
			local p = math.clamp(t / Steal.Duration, 0, 1)
			setStealProgress(p)
			if not prompt.Parent then break end
			local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
			if hrp then
				local pos = prompt.Parent and prompt.Parent.Parent and prompt.Parent.Parent.Position
				if pos and (hrp.Position - pos).Magnitude > Steal.Radius then break end
			end
			task.wait()
		end

		setStealProgress(STOP_AT)
		normalStealPaused = true

		local t2 = tick()
		while isStealing and Steal.AutoStealEnabled and _G.VYNXPacketGen == GEN do
			if tick() - t2 > 2.2 then
				data.ready = true
				isStealing = false
				normalStealPaused = false
				setStealProgress(0)
				local np, nn = findNearest()
				if np then doSteal(np, nn) end
				return
			end
			if not prompt.Parent then break end
			local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
			if hrp then
				local pos = prompt.Parent and prompt.Parent.Parent and prompt.Parent.Parent.Position
				if pos then
					local d = (hrp.Position - pos).Magnitude
					if d <= STOP_RADIUS then break end
					if d > Steal.Radius then
						data.ready = true
						isStealing = false
						normalStealPaused = false
						setStealProgress(0)
						return
					end
				end
			end
			task.wait()
		end

		if isStealing and Steal.AutoStealEnabled then
			normalStealPaused = false
			local fs = tick()
			local fd = math.max(Steal.Duration - STOP_TIME, 0.05)
			while true do
				local fp = math.clamp((tick() - fs) / fd, 0, 1)
				setStealProgress(STOP_AT + fp * (1 - STOP_AT))
				if fp >= 1 and not fired then
					fired = true
					pcall(function()
						for _, f in ipairs(data.trigger) do task.spawn(f) end
						local r = ReplicatedStorage:FindFirstChild("StealAnimal")
						if r and name then r:FireServer(name) end
						if fireproximityprompt then
							fireproximityprompt(prompt)
						elseif prompt.Fire then
							prompt:Fire()
						end
						if prompt.InputHoldEnd then prompt:InputHoldEnd() end
					end)
					stealBarForce = 1
					stealBarStatus = "STOLE"
					setStealProgress(1)
					break
				end
				task.wait()
			end
		end

		task.wait(0.08)
		setStealProgress(0)
		data.ready = true
		isStealing = false
		normalStealPaused = false
		stealBarForce = nil
		stealBarStatus = nil
	end)
end

local function startAutoSteal()
	Steal.AutoStealEnabled = true
	if Conns.autoSteal then
		pcall(function() Conns.autoSteal:Disconnect() end)
		Conns.autoSteal = nil
	end
	Conns.autoSteal = RunService.Heartbeat:Connect(function()
		if not Steal.AutoStealEnabled or isStealing or _G.VYNXPacketGen ~= GEN then return end
		local p, n = findNearest()
		if p then doSteal(p, n) end
	end)
end

local function stopAutoSteal()
	Steal.AutoStealEnabled = false
	if Conns.autoSteal then
		pcall(function() Conns.autoSteal:Disconnect() end)
		Conns.autoSteal = nil
	end
	isStealing = false
	setStealProgress(0)
	normalStealPaused = false
	stealBarForce = nil
	stealBarStatus = nil
end

local function enableGrab()
	Steal.AutoStealEnabled = true
	Config.AutoStealOn = true
	startAutoSteal()
	saveConfig()
end

local function disableGrab()
	stopAutoSteal()
	Steal.AutoStealEnabled = false
	Config.AutoStealOn = false
	setStealProgress(0)
	saveConfig()
end

----------------------------------------------------------------
-- Steal Bar
----------------------------------------------------------------
local parentGui = getProtectParent()

local StealBarGui = Instance.new("ScreenGui")
StealBarGui.Name = "ScarletStealBar"
StealBarGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
StealBarGui.ResetOnSpawn = false
StealBarGui.IgnoreGuiInset = true
StealBarGui.DisplayOrder = 200
StealBarGui.Parent = parentGui

local BAR_W = 360
local BAR_H = 62

local barStartPos
if Config.BarPosX and Config.BarPosY then
	barStartPos = UDim2.fromOffset(Config.BarPosX, Config.BarPosY)
else
	barStartPos = UDim2.new(0.5, -(BAR_W * BAR_SCALE) / 2, 0, 10)
end

local StealBar = Instance.new("Frame")
StealBar.Name = "StealBar"
StealBar.Size = UDim2.fromOffset(BAR_W, BAR_H)
StealBar.Position = barStartPos
StealBar.BackgroundColor3 = C.bgDark
StealBar.BorderSizePixel = 0
StealBar.Visible = false
StealBar.ClipsDescendants = false
StealBar.Parent = StealBarGui
guiCorner(StealBar, 14)
guiStroke(StealBar, Color3.fromRGB(192, 200, 210), 1.6, 0.15)

local barScale = Instance.new("UIScale")
barScale.Scale = BAR_SCALE
barScale.Parent = StealBar

local avatarImg = Instance.new("ImageLabel")
avatarImg.Name = "Avatar"
avatarImg.Size = UDim2.fromOffset(15, 15)
avatarImg.Position = UDim2.fromOffset(14, 8)
avatarImg.BackgroundColor3 = C.card
avatarImg.BorderSizePixel = 0
avatarImg.Image = ""
avatarImg.ScaleType = Enum.ScaleType.Crop
avatarImg.Parent = StealBar
guiCorner(avatarImg, 17)

task.spawn(function()
	local ok, content = pcall(function()
		return Players:GetUserThumbnailAsync(LP.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
	end)
	if ok and content then
		avatarImg.Image = content
	else
		avatarImg.Image = "rbxasset://textures/ui/GuiImagePlaceholder.png"
	end
end)

local infoLabel = Instance.new("TextLabel")
infoLabel.Name = "Info"
infoLabel.Size = UDim2.new(1, -150, 0, 28)
infoLabel.Position = UDim2.fromOffset(52, 7)
infoLabel.BackgroundTransparency = 1
infoLabel.Text = "Auto Steal"
infoLabel.Font = Enum.Font.GothamBold
infoLabel.TextSize = 14
infoLabel.TextColor3 = C.white
infoLabel.TextXAlignment = Enum.TextXAlignment.Left
infoLabel.TextYAlignment = Enum.TextYAlignment.Center
infoLabel.Parent = StealBar

local barDot = Instance.new("Frame")
barDot.Name = "Dot"
barDot.Size = UDim2.fromOffset(10, 10)
barDot.Position = UDim2.new(1, -88, 0, 13)
barDot.BackgroundColor3 = C.green
barDot.BorderSizePixel = 0
barDot.Parent = StealBar
guiCorner(barDot, 6)

local pctBadge = Instance.new("Frame")
pctBadge.Name = "PctBadge"
pctBadge.Size = UDim2.fromOffset(56, 28)
pctBadge.Position = UDim2.new(1, -72, 0, 8)
pctBadge.BackgroundColor3 = C.card
pctBadge.BorderSizePixel = 0
pctBadge.Parent = StealBar
guiCorner(pctBadge, 16)

local pctText = Instance.new("TextLabel")
pctText.Name = "PctText"
pctText.Size = UDim2.fromScale(1, 1)
pctText.BackgroundTransparency = 1
pctText.Text = "0%"
pctText.Font = Enum.Font.GothamBlack
pctText.TextSize = 13
pctText.TextColor3 = C.white
pctText.Parent = pctBadge

local TRACK_H = 16
local track = Instance.new("Frame")
track.Name = "Track"
track.Size = UDim2.new(1, -28, 0, TRACK_H)
track.Position = UDim2.fromOffset(14, 38)
track.BackgroundColor3 = C.card
track.BorderSizePixel = 0
track.Parent = StealBar
guiCorner(track, 10)

local fill = Instance.new("Frame")
fill.Name = "Fill"
fill.Size = UDim2.new(0, 0, 1, 0)
fill.BackgroundColor3 = C.purple
fill.BorderSizePixel = 0
fill.Parent = track
guiCorner(fill, 10)

local smoothFill = 0

RunService.RenderStepped:Connect(function(dt)
	if StealBar.Visible and _G.VYNXPacketGen == GEN then
		local target = math.clamp(normalStealProgress, 0, 1)
		if stealBarForce then target = stealBarForce end

		if normalStealPaused then
			local pulse = 0.75 + 0.25 * math.sin(tick() * 6)
			fill.BackgroundColor3 = Color3.fromRGB(
				math.floor(192 * pulse),
				math.floor(200 * pulse),
				math.floor(210 * pulse)
			)
		else
			fill.BackgroundColor3 = C.purple
		end

		smoothFill = smoothFill + (target - smoothFill) * math.min(dt * 16, 1)
		fill.Size = UDim2.new(smoothFill, 0, 1, 0)
		pctText.Text = math.floor(smoothFill * 100 + 0.5) .. "%"

		if smoothFill >= 0.99 then
			barDot.BackgroundColor3 = C.green
		elseif isStealing then
			barDot.BackgroundColor3 = C.green
		else
			barDot.BackgroundColor3 = Color3.fromRGB(60, 180, 90)
		end
	end
end)

do
	local dragging, dragStart, startPos
	StealBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging  = true
			dragStart = input.Position
			startPos  = StealBar.Position
		end
	end)
	UIS.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - dragStart
			StealBar.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + d.X,
				startPos.Y.Scale, startPos.Y.Offset + d.Y
			)
		end
	end)
	UIS.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			if dragging then
				dragging = false
				Config.BarPosX = math.floor(StealBar.AbsolutePosition.X)
				Config.BarPosY = math.floor(StealBar.AbsolutePosition.Y)
				saveConfig()
			end
		end
	end)
end

local function showStealBar(on)
	StealBar.Visible = on == true
end

----------------------------------------------------------------
-- Menu sizes
----------------------------------------------------------------
local FULL_W, FULL_H, MINI_W, MINI_H
if IS_MOBILE then
	FULL_W, FULL_H = 168, 84
	MINI_W, MINI_H = 168, 42
else
	FULL_W, FULL_H = 190, 94
	MINI_W, MINI_H = 190, 48
end

----------------------------------------------------------------
-- Build GUI
----------------------------------------------------------------
local function createGUI()
	if _G.VYNXPacketGen ~= GEN then return end

	local collapsed = false
	local protectParent = getProtectParent()

	local bg = Instance.new("ScreenGui")
	bg.Name = "VYNXHubGui"
	bg.ResetOnSpawn = false
	bg.Enabled = true
	bg.IgnoreGuiInset = true
	bg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	bg.DisplayOrder = 100
	pcall(function() bg.Parent = protectParent end)
	if not bg.Parent then
		bg.Parent = PlayerGui
	end

	-- Main window
	local main = Instance.new("Frame")
	main.Name = "MainWindow"
	main.Size = UDim2.fromOffset(FULL_W, FULL_H)
	if Config.PosX and Config.PosY then
		main.Position = UDim2.fromOffset(Config.PosX, Config.PosY)
	else
		main.Position = UDim2.new(1, -(FULL_W * UI_SCALE + 12), 0.5, -(FULL_H * UI_SCALE) / 2)
	end
	main.BackgroundColor3 = C.bgDark
	main.BorderSizePixel = 0
	main.ClipsDescendants = true
	main.ZIndex = 1
	main.Parent = bg
	guiCorner(main, IS_MOBILE and 12 or 14)
	guiStroke(main, C.stroke, 1.2, 0.25)

	local mainScale = Instance.new("UIScale")
	mainScale.Scale = UI_SCALE
	mainScale.Parent = main

	-- Header
	local header = Instance.new("TextButton")
	header.Name = "HeaderBar"
	header.Size = UDim2.new(1, 0, 0, IS_MOBILE and 34 or 38)
	header.BackgroundTransparency = 1
	header.Text = ""
	header.AutoButtonColor = false
	header.Active = true
	header.ZIndex = 5
	header.Parent = main

	local title = Instance.new("TextLabel")
	title.Name = "TitleLabel"
	title.Size = UDim2.new(1, -78, 1, 0)
	title.Position = UDim2.new(0, 12, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = "Auto Steal"
	title.TextColor3 = C.white
	title.Font = Enum.Font.GothamBlack
	title.TextSize = IS_MOBILE and 11 or 12
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 6
	title.Parent = header

	local statusPill = Instance.new("Frame")
	statusPill.Name = "StatusPill"
	statusPill.Size = UDim2.fromOffset(IS_MOBILE and 42 or 46, IS_MOBILE and 14 or 15)
	statusPill.Position = UDim2.new(1, IS_MOBILE and -68 or -76, 0, IS_MOBILE and 10 or 11)
	statusPill.BackgroundColor3 = C.card
	statusPill.BorderSizePixel = 0
	statusPill.ZIndex = 6
	statusPill.Parent = header
	guiCorner(statusPill, 8)
	guiStroke(statusPill, C.stroke, 0.7, 0.6)

	local statusDot = Instance.new("Frame")
	statusDot.Name = "StatusDot"
	statusDot.Size = UDim2.fromOffset(5, 5)
	statusDot.Position = UDim2.new(0, 5, 0.5, -2.5)
	statusDot.BackgroundColor3 = C.textMuted
	statusDot.BorderSizePixel = 0
	statusDot.ZIndex = 7
	statusDot.Parent = statusPill
	guiCorner(statusDot, 3)

	local statusText = Instance.new("TextLabel")
	statusText.Name = "StatusLabel"
	statusText.Size = UDim2.new(1, -13, 1, 0)
	statusText.Position = UDim2.new(0, 12, 0, 0)
	statusText.BackgroundTransparency = 1
	statusText.Text = "IDLE"
	statusText.TextColor3 = C.textDim
	statusText.Font = Enum.Font.GothamBold
	statusText.TextSize = IS_MOBILE and 7 or 8
	statusText.TextXAlignment = Enum.TextXAlignment.Left
	statusText.ZIndex = 7
	statusText.Parent = statusPill

	local minBtn = Instance.new("TextButton")
	minBtn.Name = "CollapseButton"
	minBtn.Size = UDim2.fromOffset(IS_MOBILE and 18 or 22, IS_MOBILE and 18 or 22)
	minBtn.Position = UDim2.new(1, IS_MOBILE and -24 or -28, 0, 8)
	minBtn.BackgroundColor3 = C.card
	minBtn.BorderSizePixel = 0
	minBtn.Text = "−"
	minBtn.TextColor3 = C.text
	minBtn.Font = Enum.Font.GothamBold
	minBtn.TextSize = IS_MOBILE and 12 or 14
	minBtn.AutoButtonColor = false
	minBtn.ZIndex = 7
	minBtn.Parent = header
	guiCorner(minBtn, 6)
	guiStroke(minBtn, C.stroke, 0.7, 0.6)

	minBtn.MouseEnter:Connect(function()
		tween(minBtn, { BackgroundColor3 = C.purpleDeep }, 0.1)
	end)
	minBtn.MouseLeave:Connect(function()
		tween(minBtn, { BackgroundColor3 = C.card }, 0.1)
	end)

	local headerAccent = Instance.new("Frame")
	headerAccent.Name = "HeaderAccentDivider"
	headerAccent.Size = UDim2.new(1, -16, 0, 1)
	headerAccent.Position = UDim2.new(0, 8, 0, IS_MOBILE and 35 or 39)
	headerAccent.BackgroundColor3 = C.purple
	headerAccent.BackgroundTransparency = 0.35
	headerAccent.BorderSizePixel = 0
	headerAccent.ZIndex = 5
	headerAccent.Parent = main

	-- Auto Steal card
	local stealCard = Instance.new("Frame")
	stealCard.Name = "AutoStealCard"
	stealCard.Size = UDim2.new(1, -16, 0, IS_MOBILE and 32 or 36)
	stealCard.Position = UDim2.new(0, 8, 0, IS_MOBILE and 42 or 48)
	stealCard.BackgroundColor3 = C.card
	stealCard.BackgroundTransparency = 0.28
	stealCard.BorderSizePixel = 0
	stealCard.ZIndex = 4
	stealCard.Parent = main
	guiCorner(stealCard, IS_MOBILE and 7 or 8)
	guiStroke(stealCard, C.stroke, 0.8, 0.6)

	local stealLbl = Instance.new("TextLabel")
	stealLbl.Size = UDim2.new(1, -70, 1, 0)
	stealLbl.Position = UDim2.new(0, 10, 0, 0)
	stealLbl.BackgroundTransparency = 1
	stealLbl.Text = "AUTO STEAL"
	stealLbl.TextColor3 = C.text
	stealLbl.Font = Enum.Font.GothamBold
	stealLbl.TextSize = IS_MOBILE and 9 or 10
	stealLbl.TextXAlignment = Enum.TextXAlignment.Left
	stealLbl.ZIndex = 5
	stealLbl.Parent = stealCard

	local stealToggle = Instance.new("TextButton")
	stealToggle.Size = UDim2.fromOffset(IS_MOBILE and 44 or 50, IS_MOBILE and 18 or 20)
	stealToggle.Position = UDim2.new(1, IS_MOBILE and -52 or -58, 0.5, IS_MOBILE and -9 or -10)
	stealToggle.BackgroundColor3 = C.chip
	stealToggle.BorderSizePixel = 0
	stealToggle.Text = "OFF"
	stealToggle.TextColor3 = C.textDim
	stealToggle.Font = Enum.Font.GothamBold
	stealToggle.TextSize = IS_MOBILE and 9 or 10
	stealToggle.AutoButtonColor = false
	stealToggle.ZIndex = 5
	stealToggle.Parent = stealCard
	guiCorner(stealToggle, 6)
	guiStroke(stealToggle, C.stroke, 0.7, 0.6)

	local function refreshToggle()
		local on = Steal.AutoStealEnabled
		stealToggle.Text = on and "ON" or "OFF"
		stealToggle.TextColor3 = on and Color3.fromRGB(20, 22, 28) or C.textDim
		tween(stealToggle, { BackgroundColor3 = on and C.purple or C.chip }, 0.12)
		statusText.Text = on and "ACTIVE" or "IDLE"
		tween(statusText, { TextColor3 = on and C.green or C.textDim }, 0.18)
		tween(statusDot, { BackgroundColor3 = on and C.green or C.textMuted }, 0.18)
	end

	stealToggle.MouseButton1Click:Connect(function()
		playClick()
		if Steal.AutoStealEnabled then
			disableGrab()
			showStealBar(false)
		else
			enableGrab()
			showStealBar(true)
		end
		refreshToggle()
	end)

	-- Drag + collapse
	do
		local dragging = false
		local dragStartPos, startGuiPos, dragInput
		local moved = false

		header.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				moved = false
				dragStartPos = input.Position
				startGuiPos = main.Position
				input.Changed:Connect(function()
					if input.UserInputState == Enum.UserInputState.End then
						dragging = false
						if moved then
							Config.PosX = math.floor(main.AbsolutePosition.X)
							Config.PosY = math.floor(main.AbsolutePosition.Y)
							saveConfig()
						end
					end
				end)
			end
		end)
		header.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch then
				dragInput = input
			end
		end)
		UIS.InputChanged:Connect(function(input)
			if input == dragInput and dragging then
				local delta = input.Position - dragStartPos
				if delta.Magnitude > 4 then moved = true end
				main.Position = UDim2.new(
					startGuiPos.X.Scale, startGuiPos.X.Offset + delta.X,
					startGuiPos.Y.Scale, startGuiPos.Y.Offset + delta.Y
				)
			end
		end)

		local function toggleCollapse()
			collapsed = not collapsed
			local targetSize = collapsed
				and UDim2.fromOffset(MINI_W, MINI_H)
				or UDim2.fromOffset(FULL_W, FULL_H)
			tween(main, { Size = targetSize }, 0.25, Enum.EasingStyle.Quint)
			stealCard.Visible = not collapsed
			minBtn.Text = collapsed and "+" or "−"
		end

		header.MouseButton1Click:Connect(function()
			if moved then return end
			toggleCollapse()
		end)
		minBtn.MouseButton1Click:Connect(toggleCollapse)
	end

	-- Cleanup when the GUI is removed
	bg.AncestryChanged:Connect(function()
		if not bg.Parent then
			stopAutoSteal()
		end
	end)

	-- Gen kill if the script is run again
	task.spawn(function()
		while task.wait(1) do
			if _G.VYNXPacketGen ~= GEN then
				stopAutoSteal()
				pcall(function() bg:Destroy() end)
				pcall(function() StealBarGui:Destroy() end)
				break
			end
		end
	end)

	-- Init from config
	if Config.AutoStealOn then
		enableGrab()
		showStealBar(true)
	end
	refreshToggle()
end

createGUI()

--[[
  DRAGON PACKET LAGGER
  LocalScript → StarterPlayerScripts  OR  run as executor script

  • Black UI + silver accents / outlines
  • Packet-lag engine + CFrame Walk + Auto Steal
  • Config save / load
  • Ported-style UI protection (gethui / CoreGui wipe / gen guard)
  • Smaller menu + steal bar on phones (UI_SCALE / BAR_SCALE)
]]

local Services = {
	Players           = game:GetService("Players"),
	UIS               = game:GetService("UserInputService"),
	RunService        = game:GetService("RunService"),
	TweenService      = game:GetService("TweenService"),
	HttpService       = game:GetService("HttpService"),
	ReplicatedStorage = game:GetService("ReplicatedStorage"),
	SoundService      = game:GetService("SoundService"),
	Stats             = game:GetService("Stats"),
	CoreGui           = game:GetService("CoreGui"),
}

local Players           = Services.Players
local UIS               = Services.UIS
local RunService        = Services.RunService
local TweenService      = Services.TweenService
local HttpService       = Services.HttpService
local ReplicatedStorage = Services.ReplicatedStorage
local SoundService      = Services.SoundService
local Stats             = Services.Stats
local CoreGui           = Services.CoreGui

local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui", 10)

----------------------------------------------------------------
-- Generation guard + cleanup (Ported style)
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
	purpleLite = Color3.fromRGB(220, 225, 235),  -- light silver
	purpleDeep = Color3.fromRGB(140, 150, 165),  -- deep silver
	text       = Color3.fromRGB(240, 244, 250),
	textDim    = Color3.fromRGB(170, 180, 195),
	textMuted  = Color3.fromRGB(120, 130, 145),
	green      = Color3.fromRGB(80, 220, 150),
	red        = Color3.fromRGB(255, 91, 130),
	card       = Color3.fromRGB(18, 18, 22),
	chip       = Color3.fromRGB(30, 30, 36),
	bgDark     = Color3.fromRGB(0, 0, 0),         -- solid black
	stroke     = Color3.fromRGB(192, 200, 210),  -- silver outline
	offBg      = Color3.fromRGB(40, 40, 48),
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

local KEY_DISPLAY_ALIASES = {
	ButtonA = "A", ButtonB = "B", ButtonX = "X", ButtonY = "Y",
	ButtonR1 = "RB", ButtonR2 = "RT", ButtonL1 = "LB", ButtonL2 = "LT",
	DPadUp = "D↑", DPadDown = "D↓", DPadLeft = "D←", DPadRight = "D→",
	ButtonStart = "▶", ButtonSelect = "◀", ButtonR3 = "RS", ButtonL3 = "LS",
	CapsLock = "CapsLock",
	LeftControl = "Ctrl", RightControl = "Ctrl",
	LeftAlt = "Alt", RightAlt = "Alt",
	LeftShift = "L-Shift", RightShift = "R-Shift",
	Return = "Enter", Backspace = "Bksp", Space = "Space",
}

local function prettyKeyName(keyCode)
	if typeof(keyCode) == "EnumItem" then
		return KEY_DISPLAY_ALIASES[keyCode.Name] or keyCode.Name
	end
	return KEY_DISPLAY_ALIASES[tostring(keyCode)] or tostring(keyCode)
end

----------------------------------------------------------------
-- Config (Scarlet style)
----------------------------------------------------------------
local CONFIG_FILE = "scarletcc.json"
local IS_MOBILE = UIS.TouchEnabled and not UIS.KeyboardEnabled

-- Phone sizes: 1 = old size, smaller number = smaller menu
local UI_SCALE  = IS_MOBILE and 0.8  or 1   -- main menu
local BAR_SCALE = IS_MOBILE and 0.65 or 1   -- steal bar

local DEFAULTS = {
	Enabled       = false,
	Power         = 10000,
	PosX          = nil,
	PosY          = nil,
	Keybind       = "G",
	CFrameOn      = false,
	CFrameStuds   = 8,
	CFrameDelay   = 0.1,
	AutoStealOn   = false,
	BarPosX       = nil,
	BarPosY       = nil,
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

-- sanitize
Config.Power = math.clamp(math.floor(tonumber(Config.Power) or DEFAULTS.Power), 1, 100000)
Config.Enabled = Config.Enabled == true
Config.CFrameOn = Config.CFrameOn == true
Config.AutoStealOn = Config.AutoStealOn == true
if type(Config.Keybind) ~= "string" or Config.Keybind == "" then Config.Keybind = DEFAULTS.Keybind end
if type(Config.CFrameStuds) ~= "number" then Config.CFrameStuds = DEFAULTS.CFrameStuds end
if type(Config.CFrameDelay) ~= "number" then Config.CFrameDelay = DEFAULTS.CFrameDelay end
if type(Config.PosX) ~= "number" or type(Config.PosY) ~= "number" then
	Config.PosX, Config.PosY = nil, nil
end
if type(Config.BarPosX) ~= "number" or type(Config.BarPosY) ~= "number" then
	Config.BarPosX, Config.BarPosY = nil, nil
end

----------------------------------------------------------------
-- Keybind capture
----------------------------------------------------------------
local KeyListen = { cb = nil, label = nil, active = false }

local function cancelKeyListen()
	if KeyListen.label then
		KeyListen.label.BackgroundColor3 = C.chip
	end
	KeyListen.cb = nil
	KeyListen.label = nil
	KeyListen.active = false
end

local function startKeyListen(labelBtn, onKeySet)
	cancelKeyListen()
	KeyListen.cb = onKeySet
	KeyListen.label = labelBtn
	KeyListen.active = true
	labelBtn.Text = "..."
	labelBtn.BackgroundColor3 = C.purpleDeep
	local captureId = labelBtn
	task.delay(8, function()
		if KeyListen.label == captureId and KeyListen.active then
			cancelKeyListen()
			if labelBtn and labelBtn.Parent then
				labelBtn.BackgroundColor3 = C.chip
			end
		end
	end)
end

UIS.InputBegan:Connect(function(input, gameProcessed)
	if not KeyListen.active or gameProcessed then return end
	local ut = input.UserInputType
	if ut ~= Enum.UserInputType.Keyboard
		and ut ~= Enum.UserInputType.Gamepad1
		and ut ~= Enum.UserInputType.Gamepad2 then return end
	local key = input.KeyCode
	local ignored = {
		[Enum.KeyCode.Unknown] = true,
		[Enum.KeyCode.LeftShift] = true,
		[Enum.KeyCode.RightShift] = true,
		[Enum.KeyCode.LeftMeta] = true,
		[Enum.KeyCode.RightMeta] = true,
		[Enum.KeyCode.Tab] = true,
	}
	if ignored[key] and key ~= Enum.KeyCode.CapsLock then return end
	if key == Enum.KeyCode.Escape then
		cancelKeyListen()
		return
	end
	local cb = KeyListen.cb
	local lbl = KeyListen.label
	cancelKeyListen()
	if lbl and lbl.Parent then
		lbl.Text = prettyKeyName(key)
		lbl.BackgroundColor3 = C.chip
	end
	if cb then task.spawn(cb, key) end
end)

----------------------------------------------------------------
-- SFX (Scarlet)
----------------------------------------------------------------
local sfxFolder = Instance.new("Folder")
sfxFolder.Name = "ScarletSFX"
sfxFolder.Parent = SoundService

local function makeSfx(name, id, vol, pitch)
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = "rbxassetid://" .. tostring(id)
	s.Volume = vol or 0.4
	s.PlaybackSpeed = pitch or 1
	s.Parent = sfxFolder
	return s
end

local SFX = {
	Click   = makeSfx("Click",   9114282417, 0.3, 1.0),
	Start   = makeSfx("Start",   9114300981, 0.5, 0.9),
	Stop    = makeSfx("Stop",    9114303932, 0.4, 0.75),
	Toggle  = makeSfx("Toggle",  9114307441, 0.35, 1.2),
	Keybind = makeSfx("Keybind", 9114310303, 0.35, 1.6),
}

local function playSfx(name)
	local s = SFX[name]
	if not s then return end
	s:Stop()
	s:Play()
end

----------------------------------------------------------------
-- Packet Lag Engine (Scarlet)
----------------------------------------------------------------
local Event = nil
local lagging = false
local lagThread = nil

local function resolveEvent()
	local ok, net = pcall(function()
		local pkgs = ReplicatedStorage:WaitForChild("Packages", 5)
		return pkgs and pkgs:WaitForChild("Net", 5)
	end)
	if ok and net then
		local kids = net:GetChildren()
		Event = kids[6]
	end
end

resolveEvent()

local function clampPower(v)
	v = tonumber(v)
	if not v then return Config.Power end
	return math.clamp(math.floor(v), 1, 100000)
end

local function intensityFromPower(power)
	return clampPower(power or Config.Power)
end

local function startLagging(intensity)
	if lagging then return end
	intensity = intensity or intensityFromPower(Config.Power)
	if not Event then resolveEvent() end
	if not Event then
		warn("[VYNX/Scarlet] No Net event found – packet lag unavailable in this game.")
		return
	end

	lagging = true
	playSfx("Start")

	local payload = table.create(intensity, function() end)

	lagThread = task.spawn(function()
		while lagging and _G.VYNXPacketGen == GEN do
			for _ = 1, 3 do
				pcall(function()
					Event:FireServer(payload)
				end)
			end
			task.wait(0.01)
		end
	end)
end

local function stopLagging()
	if not lagging then return end
	lagging = false
	if lagThread then
		pcall(task.cancel, lagThread)
		lagThread = nil
	end
	playSfx("Stop")
end

----------------------------------------------------------------
-- CFrame Walk (Scarlet)
----------------------------------------------------------------
local cframeEnabled = Config.CFrameOn
local cframeStuds   = math.clamp(tonumber(Config.CFrameStuds) or 8, 0.1, 100)
local cframeDelay   = math.clamp(tonumber(Config.CFrameDelay) or 0.1, 0.01, 2)
local cframeThread  = nil

local function stopCFrame()
	if cframeThread then
		pcall(task.cancel, cframeThread)
		cframeThread = nil
	end
end

local function startCFrame()
	stopCFrame()
	cframeThread = task.spawn(function()
		while cframeEnabled and lagging and _G.VYNXPacketGen == GEN do
			local char = LP.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if hum and root and hum.Health > 0 then
				local dir = hum.MoveDirection
				if dir.Magnitude >= 0.05 then
					pcall(function()
						root.CFrame = root.CFrame + dir.Unit * cframeStuds
					end)
				end
			end
			task.wait(cframeDelay)
		end
	end)
end

local function refreshCFrameState()
	if cframeEnabled and lagging then
		startCFrame()
	else
		stopCFrame()
	end
end

----------------------------------------------------------------
-- Auto Steal (Scarlet MVP)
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
-- Steal Bar (restyled to VYNX purple)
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
infoLabel.Text = "Пакет АТБ"
infoLabel.Font = Enum.Font.GothamBold
infoLabel.TextSize = 14
infoLabel.TextColor3 = C.white
infoLabel.TextXAlignment = Enum.TextXAlignment.Left
infoLabel.TextYAlignment = Enum.TextYAlignment.Center
infoLabel.Parent = StealBar

local statusDot = Instance.new("Frame")
statusDot.Name = "Dot"
statusDot.Size = UDim2.fromOffset(10, 10)
statusDot.Position = UDim2.new(1, -88, 0, 13)
statusDot.BackgroundColor3 = C.green
statusDot.BorderSizePixel = 0
statusDot.Parent = StealBar
guiCorner(statusDot, 6)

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
		infoLabel.Text = "Пакет АТБ"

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
			statusDot.BackgroundColor3 = C.green
		elseif isStealing then
			statusDot.BackgroundColor3 = C.green
		else
			statusDot.BackgroundColor3 = Color3.fromRGB(60, 180, 90)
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
-- UI Sizes
----------------------------------------------------------------
local FULL_W, FULL_H, MINI_W, MINI_H
if IS_MOBILE then
	FULL_W, FULL_H = 168, 300
	MINI_W, MINI_H = 168, 52
else
	FULL_W, FULL_H = 210, 330
	MINI_W, MINI_H = 210, 68
end

----------------------------------------------------------------
-- Build GUI
----------------------------------------------------------------
local function createPacketLagGUI()
	if _G.VYNXPacketGen ~= GEN then return end

	local PLState = {
		running   = false,
		collapsed = false,
	}
	local PLUI = {}

	local function setEnabled(on)
		PLState.running = on
		Config.Enabled = on

		if on then
			startLagging(intensityFromPower(Config.Power))
			refreshCFrameState()
		else
			stopLagging()
			stopCFrame()
		end

		if PLUI.statusDot then
			tween(PLUI.statusDot, { BackgroundColor3 = on and C.green or C.textMuted }, 0.18)
		end
		if PLUI.statusText then
			PLUI.statusText.Text = on and "ACTIVE" or "IDLE"
			tween(PLUI.statusText, { TextColor3 = on and C.green or C.textDim }, 0.18)
		end
		if PLUI.activateBtn then
			PLUI.activateBtn.Text = on and "DEACTIVATE" or "ACTIVATE"
			tween(PLUI.activateBtn, { BackgroundColor3 = on and C.red or C.purple }, 0.18)
		end

		saveConfig()
	end

	local function togglePacketLag()
		setEnabled(not PLState.running)
	end

	local function updateUI()
		if PLUI.powerValue then
			PLUI.powerValue.Text = tostring(Config.Power)
		end
		if PLUI.hotkeyBtn then
			local kc = Enum.KeyCode[Config.Keybind] or Enum.KeyCode.G
			PLUI.hotkeyBtn.Text = prettyKeyName(kc)
		end
		if PLUI.cfStudsBox then
			PLUI.cfStudsBox.Text = tostring(cframeStuds)
		end
		if PLUI.cfDelayBox then
			PLUI.cfDelayBox.Text = tostring(cframeDelay)
		end
		if PLUI.cfToggle then
			local on = cframeEnabled
			tween(PLUI.cfToggle, { BackgroundColor3 = on and C.purple or C.chip }, 0.12)
			if PLUI.cfToggleText then
				PLUI.cfToggleText.Text = on and "ON" or "OFF"
				PLUI.cfToggleText.TextColor3 = on and Color3.fromRGB(20, 22, 28) or C.textDim
			end
		end
		if PLUI.stealToggle then
			local on = Steal.AutoStealEnabled
			tween(PLUI.stealToggle, { BackgroundColor3 = on and C.purple or C.chip }, 0.12)
			if PLUI.stealToggleText then
				PLUI.stealToggleText.Text = on and "ON" or "OFF"
				PLUI.stealToggleText.TextColor3 = on and Color3.fromRGB(20, 22, 28) or C.textDim
			end
		end
	end

	----------------------------------------------------------------
	-- Root ScreenGui
	----------------------------------------------------------------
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

	----------------------------------------------------------------
	-- Main Window
	----------------------------------------------------------------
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

	----------------------------------------------------------------
	-- Header
	----------------------------------------------------------------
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
	title.Size = UDim2.new(1, -78, 0, IS_MOBILE and 14 or 16)
	title.Position = UDim2.new(0, 12, 0, IS_MOBILE and 5 or 6)
	title.BackgroundTransparency = 1
	title.Text = "Пакет АТБ"
	title.TextColor3 = C.white
	title.Font = Enum.Font.GothamBlack
	title.TextSize = IS_MOBILE and 10 or 11
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 6
	title.Parent = header

	local sub = Instance.new("TextLabel")
	sub.Name = "SubtitleLabel"
	sub.Size = UDim2.new(1, -78, 0, 11)
	sub.Position = UDim2.new(0, 12, 0, IS_MOBILE and 19 or 22)
	sub.BackgroundTransparency = 1
	sub.Text = ""
	sub.TextColor3 = C.textMuted
	sub.Font = Enum.Font.GothamBold
	sub.TextSize = IS_MOBILE and 7 or 8
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.ZIndex = 6
	sub.Parent = header

	-- Status pill (smaller so Discord text stays visible)
	local statusPill = Instance.new("Frame")
	statusPill.Name = "StatusPill"
	statusPill.Size = UDim2.fromOffset(IS_MOBILE and 42 or 46, IS_MOBILE and 14 or 15)
	statusPill.Position = UDim2.new(1, IS_MOBILE and -68 or -76, 0, IS_MOBILE and 9 or 11)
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
	PLUI.statusDot = statusDot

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
	PLUI.statusText = statusText

	local minBtn = Instance.new("TextButton")
	minBtn.Name = "CollapseButton"
	minBtn.Size = UDim2.fromOffset(IS_MOBILE and 18 or 22, IS_MOBILE and 18 or 22)
	minBtn.Position = UDim2.new(1, IS_MOBILE and -24 or -28, 0, IS_MOBILE and 8 or 8)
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
	PLUI.minBtn = minBtn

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

	----------------------------------------------------------------
	-- Scrolling content
	----------------------------------------------------------------
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "TabContentContainer"
	scroll.Size = UDim2.new(1, -16, 1, IS_MOBILE and -108 or -120)
	scroll.Position = UDim2.new(0, 8, 0, IS_MOBILE and 42 or 48)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 2
	scroll.ScrollBarImageColor3 = C.purple
	scroll.ScrollBarImageTransparency = 0.4
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ZIndex = 3
	scroll.Parent = main
	PLUI.tabContainer = scroll

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, IS_MOBILE and 5 or 7)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = scroll

	local listPad = Instance.new("UIPadding")
	listPad.PaddingTop = UDim.new(0, 4)
	listPad.PaddingBottom = UDim.new(0, 10)
	listPad.PaddingRight = UDim.new(0, 2)
	listPad.Parent = scroll

	local function makeCard(name, height, order)
		local card = Instance.new("Frame")
		card.Name = name
		card.Size = UDim2.new(1, 0, 0, height or (IS_MOBILE and 32 or 36))
		card.BackgroundColor3 = C.card
		card.BackgroundTransparency = 0.28
		card.BorderSizePixel = 0
		card.LayoutOrder = order or 0
		card.ZIndex = 4
		card.Parent = scroll
		guiCorner(card, IS_MOBILE and 7 or 8)
		guiStroke(card, C.stroke, 0.8, 0.6)
		return card
	end

	----------------------------------------------------------------
	-- 1. Power
	----------------------------------------------------------------
	local powerCard = makeCard("PowerCard", IS_MOBILE and 32 or 36, 1)

	local powerLbl = Instance.new("TextLabel")
	powerLbl.Size = UDim2.new(0, 48, 1, 0)
	powerLbl.Position = UDim2.new(0, 10, 0, 0)
	powerLbl.BackgroundTransparency = 1
	powerLbl.Text = "POWER"
	powerLbl.TextColor3 = C.text
	powerLbl.Font = Enum.Font.GothamBold
	powerLbl.TextSize = IS_MOBILE and 9 or 10
	powerLbl.TextXAlignment = Enum.TextXAlignment.Left
	powerLbl.ZIndex = 5
	powerLbl.Parent = powerCard

	local powerBox = Instance.new("Frame")
	powerBox.Size = UDim2.fromOffset(IS_MOBILE and 90 or 100, IS_MOBILE and 18 or 20)
	powerBox.Position = UDim2.new(1, IS_MOBILE and -98 or -108, 0.5, IS_MOBILE and -9 or -10)
	powerBox.BackgroundColor3 = C.chip
	powerBox.BorderSizePixel = 0
	powerBox.ZIndex = 5
	powerBox.Parent = powerCard
	guiCorner(powerBox, 6)
	guiStroke(powerBox, C.stroke, 0.7, 0.65)

	local minusBtn = Instance.new("TextButton")
	minusBtn.Size = UDim2.fromOffset(22, IS_MOBILE and 18 or 20)
	minusBtn.BackgroundTransparency = 1
	minusBtn.Text = "−"
	minusBtn.TextColor3 = C.textDim
	minusBtn.Font = Enum.Font.GothamBold
	minusBtn.TextSize = 14
	minusBtn.AutoButtonColor = false
	minusBtn.ZIndex = 6
	minusBtn.Parent = powerBox
	minusBtn.MouseButton1Click:Connect(function()
		playSfx("Click")
		Config.Power = math.max(1, Config.Power - 1000)
		if PLUI.powerValue then PLUI.powerValue.Text = tostring(Config.Power) end
		if PLState.running then
			stopLagging()
			startLagging(intensityFromPower(Config.Power))
			refreshCFrameState()
		end
		saveConfig()
	end)

	local powerVal = Instance.new("TextBox")
	powerVal.Size = UDim2.new(1, -44, 1, 0)
	powerVal.Position = UDim2.fromOffset(22, 0)
	powerVal.BackgroundTransparency = 1
	powerVal.Text = tostring(Config.Power)
	powerVal.TextColor3 = C.white
	powerVal.Font = Enum.Font.GothamBlack
	powerVal.TextSize = IS_MOBILE and 10 or 11
	powerVal.TextXAlignment = Enum.TextXAlignment.Center
	powerVal.ClearTextOnFocus = false
	powerVal.ZIndex = 6
	powerVal.Parent = powerBox
	PLUI.powerValue = powerVal

	powerVal.FocusLost:Connect(function()
		local num = tonumber(powerVal.Text)
		if num then
			num = math.clamp(math.floor(num), 1, 100000)
			Config.Power = num
			powerVal.Text = tostring(num)
			if PLState.running then
				stopLagging()
				startLagging(intensityFromPower(Config.Power))
				refreshCFrameState()
			end
			saveConfig()
		else
			powerVal.Text = tostring(Config.Power)
		end
	end)

	local plusBtn = Instance.new("TextButton")
	plusBtn.Size = UDim2.fromOffset(22, IS_MOBILE and 18 or 20)
	plusBtn.Position = UDim2.new(1, -22, 0, 0)
	plusBtn.BackgroundTransparency = 1
	plusBtn.Text = "+"
	plusBtn.TextColor3 = C.textDim
	plusBtn.Font = Enum.Font.GothamBold
	plusBtn.TextSize = 14
	plusBtn.AutoButtonColor = false
	plusBtn.ZIndex = 6
	plusBtn.Parent = powerBox
	plusBtn.MouseButton1Click:Connect(function()
		playSfx("Click")
		Config.Power = math.min(100000, Config.Power + 1000)
		if PLUI.powerValue then PLUI.powerValue.Text = tostring(Config.Power) end
		if PLState.running then
			stopLagging()
			startLagging(intensityFromPower(Config.Power))
			refreshCFrameState()
		end
		saveConfig()
	end)

	----------------------------------------------------------------
	-- 2. Keybind
	----------------------------------------------------------------
	local hotkeyRow = makeCard("HotkeyRow", IS_MOBILE and 32 or 36, 2)

	local hotkeyLbl = Instance.new("TextLabel")
	hotkeyLbl.Size = UDim2.new(0, 54, 1, 0)
	hotkeyLbl.Position = UDim2.new(0, 10, 0, 0)
	hotkeyLbl.BackgroundTransparency = 1
	hotkeyLbl.Text = "KEYBIND"
	hotkeyLbl.TextColor3 = C.text
	hotkeyLbl.Font = Enum.Font.GothamBold
	hotkeyLbl.TextSize = IS_MOBILE and 9 or 10
	hotkeyLbl.TextXAlignment = Enum.TextXAlignment.Left
	hotkeyLbl.ZIndex = 5
	hotkeyLbl.Parent = hotkeyRow

	local hotkeyBtn = Instance.new("TextButton")
	hotkeyBtn.Size = UDim2.fromOffset(IS_MOBILE and 50 or 56, IS_MOBILE and 18 or 20)
	hotkeyBtn.Position = UDim2.new(1, IS_MOBILE and -58 or -66, 0.5, IS_MOBILE and -9 or -10)
	hotkeyBtn.BackgroundColor3 = C.chip
	hotkeyBtn.BorderSizePixel = 0
	hotkeyBtn.Text = prettyKeyName(Enum.KeyCode[Config.Keybind] or Enum.KeyCode.G)
	hotkeyBtn.TextColor3 = C.text
	hotkeyBtn.Font = Enum.Font.GothamBold
	hotkeyBtn.TextSize = IS_MOBILE and 10 or 11
	hotkeyBtn.AutoButtonColor = false
	hotkeyBtn.ZIndex = 5
	hotkeyBtn.Parent = hotkeyRow
	guiCorner(hotkeyBtn, 6)
	guiStroke(hotkeyBtn, C.stroke, 0.8, 0.55)
	PLUI.hotkeyBtn = hotkeyBtn

	hotkeyBtn.MouseButton1Click:Connect(function()
		playSfx("Keybind")
		startKeyListen(hotkeyBtn, function(nk)
			Config.Keybind = nk.Name
			hotkeyBtn.Text = prettyKeyName(nk)
			saveConfig()
		end)
	end)

	----------------------------------------------------------------
	-- 3. CFrame Walk toggle
	----------------------------------------------------------------
	local cfCard = makeCard("CFrameCard", IS_MOBILE and 32 or 36, 3)

	local cfLbl = Instance.new("TextLabel")
	cfLbl.Size = UDim2.new(1, -70, 1, 0)
	cfLbl.Position = UDim2.new(0, 10, 0, 0)
	cfLbl.BackgroundTransparency = 1
	cfLbl.Text = "CFRAME WALK"
	cfLbl.TextColor3 = C.text
	cfLbl.Font = Enum.Font.GothamBold
	cfLbl.TextSize = IS_MOBILE and 9 or 10
	cfLbl.TextXAlignment = Enum.TextXAlignment.Left
	cfLbl.ZIndex = 5
	cfLbl.Parent = cfCard

	local cfToggle = Instance.new("TextButton")
	cfToggle.Size = UDim2.fromOffset(IS_MOBILE and 44 or 50, IS_MOBILE and 18 or 20)
	cfToggle.Position = UDim2.new(1, IS_MOBILE and -52 or -58, 0.5, IS_MOBILE and -9 or -10)
	cfToggle.BackgroundColor3 = cframeEnabled and C.purple or C.chip
	cfToggle.BorderSizePixel = 0
	cfToggle.Text = cframeEnabled and "ON" or "OFF"
	cfToggle.TextColor3 = cframeEnabled and Color3.fromRGB(20, 22, 28) or C.textDim
	cfToggle.Font = Enum.Font.GothamBold
	cfToggle.TextSize = IS_MOBILE and 9 or 10
	cfToggle.AutoButtonColor = false
	cfToggle.ZIndex = 5
	cfToggle.Parent = cfCard
	guiCorner(cfToggle, 6)
	guiStroke(cfToggle, C.stroke, 0.7, 0.6)
	PLUI.cfToggle = cfToggle
	PLUI.cfToggleText = cfToggle

	cfToggle.MouseButton1Click:Connect(function()
		playSfx("Click")
		cframeEnabled = not cframeEnabled
		Config.CFrameOn = cframeEnabled
		cfToggle.Text = cframeEnabled and "ON" or "OFF"
		cfToggle.TextColor3 = cframeEnabled and Color3.fromRGB(20, 22, 28) or C.textDim
		tween(cfToggle, { BackgroundColor3 = cframeEnabled and C.purple or C.chip }, 0.12)
		refreshCFrameState()
		saveConfig()
	end)

	----------------------------------------------------------------
	-- 4. CFrame Studs / Delay
	----------------------------------------------------------------
	local cfValsCard = makeCard("CFrameValsCard", IS_MOBILE and 32 or 36, 4)

	local studsLbl = Instance.new("TextLabel")
	studsLbl.Size = UDim2.fromOffset(32, IS_MOBILE and 32 or 36)
	studsLbl.Position = UDim2.fromOffset(8, 0)
	studsLbl.BackgroundTransparency = 1
	studsLbl.Text = "Studs"
	studsLbl.TextColor3 = C.textDim
	studsLbl.Font = Enum.Font.GothamBold
	studsLbl.TextSize = IS_MOBILE and 8 or 9
	studsLbl.TextXAlignment = Enum.TextXAlignment.Left
	studsLbl.TextYAlignment = Enum.TextYAlignment.Center
	studsLbl.ZIndex = 5
	studsLbl.Parent = cfValsCard

	local studsBox = Instance.new("TextBox")
	studsBox.Size = UDim2.fromOffset(36, IS_MOBILE and 18 or 20)
	studsBox.Position = UDim2.fromOffset(40, IS_MOBILE and 7 or 8)
	studsBox.BackgroundColor3 = C.chip
	studsBox.BorderSizePixel = 0
	studsBox.Text = tostring(cframeStuds)
	studsBox.TextColor3 = C.white
	studsBox.Font = Enum.Font.GothamBold
	studsBox.TextSize = IS_MOBILE and 10 or 11
	studsBox.TextXAlignment = Enum.TextXAlignment.Center
	studsBox.ClearTextOnFocus = false
	studsBox.ZIndex = 5
	studsBox.Parent = cfValsCard
	guiCorner(studsBox, 5)
	PLUI.cfStudsBox = studsBox

	studsBox.FocusLost:Connect(function()
		local v = tonumber(studsBox.Text)
		if v then
			cframeStuds = math.clamp(tonumber(string.format("%.2f", v)), 0.1, 100)
			studsBox.Text = tostring(cframeStuds)
			Config.CFrameStuds = cframeStuds
			saveConfig()
		else
			studsBox.Text = tostring(cframeStuds)
		end
	end)

	local delayLbl = Instance.new("TextLabel")
	delayLbl.Size = UDim2.fromOffset(32, IS_MOBILE and 32 or 36)
	delayLbl.Position = UDim2.fromOffset(82, 0)
	delayLbl.BackgroundTransparency = 1
	delayLbl.Text = "Delay"
	delayLbl.TextColor3 = C.textDim
	delayLbl.Font = Enum.Font.GothamBold
	delayLbl.TextSize = IS_MOBILE and 8 or 9
	delayLbl.TextXAlignment = Enum.TextXAlignment.Left
	delayLbl.TextYAlignment = Enum.TextYAlignment.Center
	delayLbl.ZIndex = 5
	delayLbl.Parent = cfValsCard

	local delayBox = Instance.new("TextBox")
	delayBox.Size = UDim2.fromOffset(36, IS_MOBILE and 18 or 20)
	delayBox.Position = UDim2.fromOffset(114, IS_MOBILE and 7 or 8)
	delayBox.BackgroundColor3 = C.chip
	delayBox.BorderSizePixel = 0
	delayBox.Text = tostring(cframeDelay)
	delayBox.TextColor3 = C.white
	delayBox.Font = Enum.Font.GothamBold
	delayBox.TextSize = IS_MOBILE and 10 or 11
	delayBox.TextXAlignment = Enum.TextXAlignment.Center
	delayBox.ClearTextOnFocus = false
	delayBox.ZIndex = 5
	delayBox.Parent = cfValsCard
	guiCorner(delayBox, 5)
	PLUI.cfDelayBox = delayBox

	delayBox.FocusLost:Connect(function()
		local v = tonumber(delayBox.Text)
		if v then
			cframeDelay = math.clamp(tonumber(string.format("%.3f", v)), 0.01, 2)
			delayBox.Text = tostring(cframeDelay)
			Config.CFrameDelay = cframeDelay
			saveConfig()
		else
			delayBox.Text = tostring(cframeDelay)
		end
	end)

	----------------------------------------------------------------
	-- 5. Auto Steal
	----------------------------------------------------------------
	local stealCard = makeCard("AutoStealCard", IS_MOBILE and 32 or 36, 5)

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
	stealToggle.BackgroundColor3 = Steal.AutoStealEnabled and C.purple or C.chip
	stealToggle.BorderSizePixel = 0
	stealToggle.Text = Steal.AutoStealEnabled and "ON" or "OFF"
	stealToggle.TextColor3 = Steal.AutoStealEnabled and Color3.fromRGB(20, 22, 28) or C.textDim
	stealToggle.Font = Enum.Font.GothamBold
	stealToggle.TextSize = IS_MOBILE and 9 or 10
	stealToggle.AutoButtonColor = false
	stealToggle.ZIndex = 5
	stealToggle.Parent = stealCard
	guiCorner(stealToggle, 6)
	guiStroke(stealToggle, C.stroke, 0.7, 0.6)
	PLUI.stealToggle = stealToggle
	PLUI.stealToggleText = stealToggle

	stealToggle.MouseButton1Click:Connect(function()
		playSfx("Click")
		if Steal.AutoStealEnabled then
			disableGrab()
			showStealBar(false)
		else
			enableGrab()
			showStealBar(true)
		end
		stealToggle.Text = Steal.AutoStealEnabled and "ON" or "OFF"
		stealToggle.TextColor3 = Steal.AutoStealEnabled and Color3.fromRGB(20, 22, 28) or C.textDim
		tween(stealToggle, { BackgroundColor3 = Steal.AutoStealEnabled and C.purple or C.chip }, 0.12)
	end)

	----------------------------------------------------------------
	-- Activate button
	----------------------------------------------------------------
	local activateBtn = Instance.new("TextButton")
	activateBtn.Name = "ActivateButton"
	activateBtn.Size = UDim2.new(1, -16, 0, IS_MOBILE and 28 or 30)
	activateBtn.Position = UDim2.new(0, 8, 1, IS_MOBILE and -36 or -40)
	activateBtn.BackgroundColor3 = C.purple
	activateBtn.BorderSizePixel = 0
	activateBtn.Text = "ACTIVATE"
	activateBtn.TextColor3 = Color3.fromRGB(20, 22, 28)
	activateBtn.Font = Enum.Font.GothamBlack
	activateBtn.TextSize = IS_MOBILE and 11 or 12
	activateBtn.AutoButtonColor = false
	activateBtn.ZIndex = 8
	activateBtn.Parent = main
	guiCorner(activateBtn, 8)
	guiStroke(activateBtn, C.purpleLite, 0.9, 0.45)

	local activateGradient = Instance.new("UIGradient")
	activateGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C.purpleLite),
		ColorSequenceKeypoint.new(1, C.purpleDeep),
	})
	activateGradient.Parent = activateBtn
	PLUI.activateBtn = activateBtn

	activateBtn.MouseEnter:Connect(function()
		if not PLState.running then
			tween(activateBtn, { BackgroundColor3 = C.purpleLite }, 0.1)
		else
			tween(activateBtn, { BackgroundColor3 = Color3.fromRGB(255, 110, 130) }, 0.1)
		end
	end)
	activateBtn.MouseLeave:Connect(function()
		tween(activateBtn, { BackgroundColor3 = PLState.running and C.red or C.purple }, 0.1)
	end)
	activateBtn.MouseButton1Click:Connect(function()
		playSfx("Click")
		togglePacketLag()
	end)

	----------------------------------------------------------------
	-- Drag + Collapse
	----------------------------------------------------------------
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
			PLState.collapsed = not PLState.collapsed
			local targetSize = PLState.collapsed
				and UDim2.fromOffset(MINI_W, MINI_H)
				or UDim2.fromOffset(FULL_W, FULL_H)
			tween(main, { Size = targetSize }, 0.25, Enum.EasingStyle.Quint)
			scroll.Visible = not PLState.collapsed
			activateBtn.Visible = not PLState.collapsed
			if minBtn then
				minBtn.Text = PLState.collapsed and "+" or "−"
			end
		end

		header.MouseButton1Click:Connect(function()
			if moved then return end
			toggleCollapse()
		end)
		minBtn.MouseButton1Click:Connect(toggleCollapse)
	end

	----------------------------------------------------------------
	-- Hotkey toggle
	----------------------------------------------------------------
	local packetLagKeyConn = UIS.InputBegan:Connect(function(input, gp)
		if gp or KeyListen.active then return end
		if _G.VYNXPacketGen ~= GEN then return end
		if input.KeyCode.Name == Config.Keybind then
			playSfx("Toggle")
			togglePacketLag()
		end
	end)

	bg.AncestryChanged:Connect(function()
		if not bg.Parent then
			stopLagging()
			stopCFrame()
			stopAutoSteal()
			pcall(function() packetLagKeyConn:Disconnect() end)
		end
	end)

	-- Gen kill if reloaded
	task.spawn(function()
		while task.wait(1) do
			if _G.VYNXPacketGen ~= GEN then
				stopLagging()
				stopCFrame()
				stopAutoSteal()
				pcall(function() bg:Destroy() end)
				pcall(function() StealBarGui:Destroy() end)
				break
			end
		end
	end)

	-- Character respawn
	LP.CharacterAdded:Connect(function()
		task.wait(1)
		if PLState.running then
			stopLagging()
			task.wait(0.2)
			startLagging(intensityFromPower(Config.Power))
		end
		task.wait(0.3)
		refreshCFrameState()
	end)

	-- Init from config
	if Config.Enabled then
		setEnabled(true)
	end
	if Config.AutoStealOn then
		enableGrab()
		showStealBar(true)
	end

	updateUI()
	print("[АТБ Nigga] Packet Lagger loaded  |  gen=" .. tostring(GEN) .. "  parent=" .. tostring(bg.Parent and bg.Parent.Name))
end

createPacketLagGUI()

if _G.RainbowFling_Cleanup then
	pcall(function() _G.RainbowFling_Cleanup() end)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

-- ============================================================================
-- STATE & CONFIG
-- ============================================================================
local Config = {
	Armed = true,
	AnimId = "133566007754001",
	Speed = 16,
	Active = false,
	Resolving = false,
	UseCustomId = false,
	CustomId = "",
	ToggleKey = Enum.KeyCode.X,
	QuickFireKey = Enum.KeyCode.T,
	NotificationsEnabled = true,
	HideFloatingButton = false, -- OFF = tombol di layar muncul, ON = sembunyi
	FloatingButtonScale = 1.0,
	FloatingButtonLocked = false,
	AntiFallEnabled = true,
	GodEnabled = true,
	AntiFlingEnabled = true,
	NoClipEnabled = true,

	-- Player Menu
	PlayerSpeedValue = 28,
	PlayerSpeedEnabled = false,
	InfiniteJumpEnabled = false,
	JumpPowerValue = 65,
	JumpPowerEnabled = false,
}

local PresetAnimations = {
	["Dropkick"] = "133566007754001",
	["Dropkicking [TRENDY]"] = "90717656419568",
	["Tenna Kick"] = "118139885865308",
	["MMA Kick"] = "88347541858075",
	["Slap"] = "108225134235478",
	["Slap2"] = "78221709455150",
	["Push"] = "135890160317037",
	["Push2"] = "82070755455634",
}

local PresetNames = {
	"Dropkick", "Dropkicking [TRENDY]", "Tenna Kick", "MMA Kick",
	"Slap", "Slap2", "Push", "Push2"
}

local CONFIG_FILE = "rainbow_fling_bsc_config.json"
local EmoteFlingTrack = nil
local lastFireTime = 0
local FIRE_COOLDOWN = 1
local Connections = {}
local RainbowElements = {}
local PresetButtonsUI = {}

local function TrackConn(name, conn)
	if Connections[name] then
		pcall(function() Connections[name]:Disconnect() end)
	end
	Connections[name] = conn
end

local function UntrackConn(name)
	if Connections[name] then
		pcall(function() Connections[name]:Disconnect() end)
		Connections[name] = nil
	end
end

local function SaveConfig()
	if type(writefile) ~= "function" then return end
	local data = {
		Armed = Config.Armed,
		AnimId = Config.AnimId,
		Speed = Config.Speed,
		UseCustomId = Config.UseCustomId,
		CustomId = Config.CustomId,
		NotificationsEnabled = Config.NotificationsEnabled,
		HideFloatingButton = Config.HideFloatingButton,
		FloatingButtonScale = Config.FloatingButtonScale,
		FloatingButtonLocked = Config.FloatingButtonLocked,
		AntiFallEnabled = Config.AntiFallEnabled,
		GodEnabled = Config.GodEnabled,
		AntiFlingEnabled = Config.AntiFlingEnabled,
		NoClipEnabled = Config.NoClipEnabled,
		PlayerSpeedValue = Config.PlayerSpeedValue,
		PlayerSpeedEnabled = Config.PlayerSpeedEnabled,
		InfiniteJumpEnabled = Config.InfiniteJumpEnabled,
		JumpPowerValue = Config.JumpPowerValue,
		JumpPowerEnabled = Config.JumpPowerEnabled,
		ToggleKey = Config.ToggleKey and Config.ToggleKey.Name or "X",
		QuickFireKey = Config.QuickFireKey and Config.QuickFireKey.Name or "T",
	}
	pcall(function()
		writefile(CONFIG_FILE, HttpService:JSONEncode(data))
	end)
end

local function LoadConfig()
	if type(readfile) ~= "function" then return end
	local exists = false
	if type(isfile) == "function" then
		pcall(function() exists = isfile(CONFIG_FILE) end)
	else
		local ok, _ = pcall(function() return readfile(CONFIG_FILE) end)
		exists = ok
	end
	if not exists then return end

	local ok, raw = pcall(function() return readfile(CONFIG_FILE) end)
	if ok and raw and raw ~= "" then
		local decOk, saved = pcall(function() return HttpService:JSONDecode(raw) end)
		if decOk and type(saved) == "table" then
			for k, v in pairs(saved) do
				if k == "ToggleKey" or k == "QuickFireKey" then
					if type(v) == "string" and Enum.KeyCode[v] then
						Config[k] = Enum.KeyCode[v]
					end
				elseif Config[k] ~= nil then
					Config[k] = v
				end
			end
		end
	end
end

LoadConfig()

local function GetActiveLabel()
	local base = "Dropkick"
	if Config.UseCustomId and Config.CustomId ~= "" then
		base = "Custom (" .. tostring(Config.CustomId) .. ")"
	else
		for _, name in ipairs(PresetNames) do
			if PresetAnimations[name] == Config.AnimId then
				base = name
				break
			end
		end
	end
	if Config.FloatingButtonLocked then
		return "(lock)" .. base
	end
	return base
end

-- ============================================================================
-- PARENT GUI & NOTIFICATION SYSTEM
-- ============================================================================
local function GetGuiParent()
	local ok, res = pcall(function() return CoreGui end)
	if ok and res then
		local testOk = pcall(function()
			local f = Instance.new("Folder")
			f.Parent = res
			f:Destroy()
		end)
		if testOk then return res end
	end
	return LocalPlayer:WaitForChild("PlayerGui")
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "RainbowFlingUI_BSC"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = GetGuiParent()

local NotifHolder = Instance.new("Frame")
NotifHolder.Name = "Notifications"
NotifHolder.AnchorPoint = Vector2.new(1, 1)
NotifHolder.Position = UDim2.new(1, -16, 1, -16)
NotifHolder.Size = UDim2.new(0, 270, 0, 220)
NotifHolder.BackgroundTransparency = 1
NotifHolder.Parent = ScreenGui

local NotifLayout = Instance.new("UIListLayout")
NotifLayout.Padding = UDim.new(0, 6)
NotifLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
NotifLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
NotifLayout.Parent = NotifHolder

local function Notify(title, text, duration)
	if not Config.NotificationsEnabled then return end
	duration = duration or 2.5

	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 52)
	card.BackgroundColor3 = Color3.fromRGB(14, 12, 24)
	card.BorderSizePixel = 0
	card.Parent = NotifHolder

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.5
	stroke.Color = Color3.fromRGB(255, 80, 160)
	stroke.Parent = card
	table.insert(RainbowElements, { prop = "Color", obj = stroke, offset = 0.1 })

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.new(0, 10, 0, 5)
	titleLbl.Size = UDim2.new(1, -20, 0, 18)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = tostring(title)
	titleLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	titleLbl.TextSize = 13
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Parent = card

	local bodyLbl = Instance.new("TextLabel")
	bodyLbl.Position = UDim2.new(0, 10, 0, 24)
	bodyLbl.Size = UDim2.new(1, -20, 0, 22)
	bodyLbl.BackgroundTransparency = 1
	bodyLbl.Text = tostring(text)
	bodyLbl.TextColor3 = Color3.fromRGB(205, 200, 225)
	bodyLbl.TextSize = 12
	bodyLbl.Font = Enum.Font.Gotham
	bodyLbl.TextXAlignment = Enum.TextXAlignment.Left
	bodyLbl.TextTruncate = Enum.TextTruncate.AtEnd
	bodyLbl.Parent = card

	task.delay(duration, function()
		if card and card.Parent then
			card:Destroy()
		end
	end)
end

-- ============================================================================
-- ANIMATION RESOLVER & EMOTE FLING LOGIC
-- ============================================================================
local function ResolveAnimationId(rawId)
	if not rawId or type(rawId) ~= "string" or rawId == "" or rawId:match("^%s*$") then
		return nil
	end
	local numStr = rawId:match("%d+")
	if not numStr then return nil end
	local numId = tonumber(numStr)

	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfo(numId)
	end)
	if ok and info then
		if info.AssetTypeId ~= 24 and info.AssetTypeId ~= 61 then
			return nil
		end
	end

	local getOk, objects = pcall(function()
		return game:GetObjects("rbxassetid://" .. numStr)
	end)
	if getOk and type(objects) == "table" then
		for _, obj in ipairs(objects) do
			if typeof(obj) == "Instance" then
				if obj:IsA("Animation") then
					return obj.AnimationId
				end
				local childAnim = obj:FindFirstChildWhichIsA("Animation", true)
				if childAnim then
					return childAnim.AnimationId
				end
			end
		end
	end

	return "rbxassetid://" .. numStr
end

local function EmoteFlingCleanup()
	Config.Active = false
	if EmoteFlingTrack then
		pcall(function() EmoteFlingTrack:Stop() end)
		EmoteFlingTrack = nil
	end
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp then
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		hrp.Velocity = Vector3.zero
		hrp.RotVelocity = Vector3.zero
	end
end

local function FireEmoteFling(overrideId)
	local now = tick()
	if now - lastFireTime < FIRE_COOLDOWN then return end
	lastFireTime = now

	if Config.Resolving then
		Notify("Rainbow Fling", "Resolving animation, please wait...", 2)
		return
	end
	if Config.Active then
		Config.Active = false
		return
	end
	if not Config.Armed then
		Notify("Rainbow Fling", "Enable Emote Fling first!", 2)
		return
	end

	local targetId = overrideId or (Config.UseCustomId and Config.CustomId or Config.AnimId)
	if type(targetId) ~= "string" or targetId == "" or targetId:match("^%s*$") then
		Notify("Rainbow Fling", "No valid Animation ID set.", 2)
		return
	end

	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildWhichIsA("Humanoid")
	if not (hrp and hum) then
		Notify("Rainbow Fling", "Character not found.", 2)
		return
	end

	Config.Resolving = true
	Notify("Rainbow Fling", "Resolving animation...", 1.5)

	task.spawn(function()
		local resolvedId = ResolveAnimationId(targetId)
		Config.Resolving = false
		if not resolvedId then
			Notify("Rainbow Fling", "Invalid Animation / Emote ID!", 3)
			return
		end

		char = LocalPlayer.Character
		hrp = char and char:FindFirstChild("HumanoidRootPart")
		hum = char and char:FindFirstChildWhichIsA("Humanoid")
		if not (hrp and hum) then return end

		local anim = Instance.new("Animation")
		anim.AnimationId = resolvedId
		local ok, track = pcall(function()
			return hum:LoadAnimation(anim)
		end)
		if not ok or not track then
			Notify("Rainbow Fling", "Failed to load animation.", 2)
			return
		end

		Config.Active = true
		EmoteFlingTrack = track

		local stopped = false
		local stopConn
		stopConn = track.Stopped:Once(function()
			stopped = true
			if stopConn then pcall(function() stopConn:Disconnect() end) end
		end)

		track.Priority = Enum.AnimationPriority.Action
		track.Looped = false
		track:Play()
		Notify("Rainbow Fling", "Active! (" .. GetActiveLabel() .. ")", 2)

		local flip = 1
		local deadline = tick() + 300
		while Config.Active and not stopped do
			if tick() > deadline then break end
			RunService.Heartbeat:Wait()

			local c = LocalPlayer.Character
			local r = c and c:FindFirstChild("HumanoidRootPart")
			local h = c and c:FindFirstChildWhichIsA("Humanoid")
			if r and h then
				local dir = h.MoveDirection
				flip = flip * -1
				r.AssemblyLinearVelocity = Vector3.new(100000 * flip, 0, 100000 * flip)
				r.AssemblyAngularVelocity = Vector3.new(100000 * flip, 100000 * flip, 100000 * flip)

				RunService.RenderStepped:Wait()
				if not Config.Active then break end

				if dir.Magnitude > 0 then
					local spd = Config.Speed
					r.AssemblyLinearVelocity = Vector3.new(dir.X * spd, -2, dir.Z * spd)
					r.Velocity = Vector3.new(dir.X * spd, -2, dir.Z * spd)
				else
					r.AssemblyLinearVelocity = Vector3.new(0, -2, 0)
					r.Velocity = Vector3.new(0, -2, 0)
				end
				r.AssemblyAngularVelocity = Vector3.zero
				r.RotVelocity = Vector3.zero
			else
				break
			end
		end

		EmoteFlingCleanup()
		Notify("Rainbow Fling", "Physics restored.", 2)
	end)
end

-- ============================================================================
-- PROTECTION MODULES (ANTI-FALL, GODMODE, ANTI-FLING, NOCLIP)
-- ============================================================================
local function HookAntiFall(char)
	task.spawn(function()
		local hrp = char:WaitForChild("HumanoidRootPart", 10)
		if hrp and Config.AntiFallEnabled then
			UntrackConn("antiFallLoop")
			local conn = RunService.Heartbeat:Connect(function()
				if not Config.AntiFallEnabled or not hrp.Parent then
					UntrackConn("antiFallLoop")
					return
				end
				local vel = hrp.AssemblyLinearVelocity
				hrp.AssemblyLinearVelocity = Vector3.zero
				RunService.RenderStepped:Wait()
				hrp.AssemblyLinearVelocity = vel
			end)
			TrackConn("antiFallLoop", conn)
		end
	end)
end

local function SetAntiFall(state, silent)
	Config.AntiFallEnabled = state
	if state then
		if game.PlaceId ~= 189707 then
			if not silent then
				Notify("Anti-Fall", "Only available in Natural Disaster Survival!", 4)
			end
			Config.AntiFallEnabled = false
			SaveConfig()
			return false
		end
		if LocalPlayer.Character then HookAntiFall(LocalPlayer.Character) end
		TrackConn("antiFallChar", LocalPlayer.CharacterAdded:Connect(function(c)
			if Config.AntiFallEnabled then HookAntiFall(c) end
		end))
		if not silent then Notify("Anti-Fall", "Enabled (NDS)", 2) end
	else
		UntrackConn("antiFallLoop")
		UntrackConn("antiFallChar")
		if not silent then Notify("Anti-Fall", "Disabled", 2) end
	end
	SaveConfig()
	return Config.AntiFallEnabled
end

local function RestoreGod(char)
	local hum = char and char:FindFirstChildWhichIsA("Humanoid")
	if hum then
		pcall(function()
			hum:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
			hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
			hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
			hum:SetStateEnabled(Enum.HumanoidStateType.Physics, true)
		end)
	end
end

local function ApplyGod(char)
	task.spawn(function()
		local hum = char:WaitForChild("Humanoid", 10)
		if hum and Config.GodEnabled then
			pcall(function()
				hum.MaxHealth = 100
				hum.Health = 100
				hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
				hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
				hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
			end)
		end
	end)
end

local function SetGodmode(state, silent)
	Config.GodEnabled = state
	if state then
		TrackConn("godLoop", RunService.Heartbeat:Connect(function()
			local char = LocalPlayer.Character
			local hum = char and char:FindFirstChildWhichIsA("Humanoid")
			if Config.GodEnabled and hum then
				hum.Health = 100
			end
		end))
		if LocalPlayer.Character then ApplyGod(LocalPlayer.Character) end
		TrackConn("godChar", LocalPlayer.CharacterAdded:Connect(function(c)
			if Config.GodEnabled then ApplyGod(c) end
		end))
		if not silent then Notify("Godmode", "Enabled", 2) end
	else
		UntrackConn("godLoop")
		UntrackConn("godChar")
		if LocalPlayer.Character then RestoreGod(LocalPlayer.Character) end
		if not silent then Notify("Godmode", "Disabled", 2) end
	end
	SaveConfig()
end

local safeCFrame = nil
local lastAntiFlingNotify = 0
local recoveringFling = false

local function SetAntiFling(state, silent)
	Config.AntiFlingEnabled = state
	if state then
		local c = LocalPlayer.Character
		if c and c:FindFirstChild("HumanoidRootPart") then
			safeCFrame = c.HumanoidRootPart.CFrame
		end
		TrackConn("antiFlingLoop", RunService.Stepped:Connect(function()
			if not Config.AntiFlingEnabled then return end
			local char = LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildWhichIsA("Humanoid")
			if hrp and hum and hum.Health > 0 then
				local vel = hrp.AssemblyLinearVelocity
				local rvel = hrp.AssemblyAngularVelocity
				local mag = vel.Magnitude
				local rmag = rvel.Magnitude
				if not safeCFrame then safeCFrame = hrp.CFrame end

				local controlled = rmag < 60
				local humState = hum:GetState()
				local falling = vel.Y < -50 and (humState == Enum.HumanoidStateType.Freefall or humState == Enum.HumanoidStateType.FallingDown)
				local maxLinear = Config.Active and 250 or 150
				local maxUp = 250
				local maxDown = -350
				if controlled then
					maxLinear = 1000
					maxUp = 800
					maxDown = falling and -5000 or -800
				end

				local flinged = rmag > 120 or vel.Y > maxUp or vel.Y < maxDown or mag > maxLinear
				if flinged then
					recoveringFling = true
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.AssemblyAngularVelocity = Vector3.zero
					if safeCFrame then hrp.CFrame = safeCFrame end
					if humState == Enum.HumanoidStateType.Physics or humState == Enum.HumanoidStateType.Ragdoll or humState == Enum.HumanoidStateType.FallingDown then
						hum:ChangeState(Enum.HumanoidStateType.Running)
						hum.PlatformStand = false
						hum.Sit = false
					end
					if tick() - lastAntiFlingNotify > 2 then
						Notify("Anti-Fling", "Fling anomaly blocked.", 1.5)
						lastAntiFlingNotify = tick()
					end
				else
					if (hrp.Position - safeCFrame.Position).Magnitude > 50 and mag < 100 and not recoveringFling then
						safeCFrame = hrp.CFrame
					end
					if controlled and mag < 900 then
						safeCFrame = hrp.CFrame
						recoveringFling = false
					end
				end
			end
		end))
		if not silent then Notify("Anti-Fling", "Enabled", 2) end
	else
		UntrackConn("antiFlingLoop")
		safeCFrame = nil
		recoveringFling = false
		if not silent then Notify("Anti-Fling", "Disabled", 2) end
	end
	SaveConfig()
end

local noclipOriginals = setmetatable({}, { __mode = "k" })

local function RestoreNoClip(char)
	if not char then return end
	for part, state in pairs(noclipOriginals) do
		if part and part.Parent then
			part.CanCollide = state
		end
	end
	table.clear(noclipOriginals)
end

local function HookNoClip(char)
	UntrackConn("noclipLoop")
	UntrackConn("noclipAdded")
	if not Config.NoClipEnabled then return end

	local parts = {}
	table.clear(noclipOriginals)

	local function addPart(part)
		if part:IsA("BasePart") then
			table.insert(parts, part)
			if noclipOriginals[part] == nil then
				noclipOriginals[part] = part.CanCollide
			end
		end
	end

	for _, desc in ipairs(char:GetDescendants()) do
		addPart(desc)
	end
	TrackConn("noclipAdded", char.DescendantAdded:Connect(addPart))

	TrackConn("noclipLoop", RunService.Stepped:Connect(function()
		if not Config.NoClipEnabled or not char.Parent then
			UntrackConn("noclipLoop")
			UntrackConn("noclipAdded")
			return
		end
		for i = 1, #parts do
			local p = parts[i]
			if p.Parent and p.CanCollide then
				p.CanCollide = false
			end
		end
	end))
end

local function SetNoClip(state, silent)
	Config.NoClipEnabled = state
	if state then
		if LocalPlayer.Character then HookNoClip(LocalPlayer.Character) end
		TrackConn("noclipChar", LocalPlayer.CharacterAdded:Connect(function(c)
			if Config.NoClipEnabled then HookNoClip(c) end
		end))
		if not silent then Notify("NoClip", "Enabled", 2) end
	else
		UntrackConn("noclipLoop")
		UntrackConn("noclipAdded")
		UntrackConn("noclipChar")
		if LocalPlayer.Character then RestoreNoClip(LocalPlayer.Character) end
		if not silent then Notify("NoClip", "Disabled", 2) end
	end
	SaveConfig()
end

-- ============================================================================
-- PLAYER MOVEMENT MODULES (SPEED, INFINITE JUMP, JUMP POWER)
-- ============================================================================
local function ApplyPlayerSpeed()
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildWhichIsA("Humanoid")
	if hum then
		hum.WalkSpeed = Config.PlayerSpeedEnabled and Config.PlayerSpeedValue or 16
	end
end

local function SetPlayerSpeedEnabled(state, silent)
	Config.PlayerSpeedEnabled = state
	if state then
		ApplyPlayerSpeed()
		TrackConn("playerSpeedLoop", RunService.Heartbeat:Connect(function()
			if Config.PlayerSpeedEnabled then
				ApplyPlayerSpeed()
			end
		end))
		TrackConn("playerSpeedChar", LocalPlayer.CharacterAdded:Connect(function()
			task.wait(0.2)
			if Config.PlayerSpeedEnabled then ApplyPlayerSpeed() end
		end))
		if not silent then Notify("Speed Player", "ON (" .. tostring(Config.PlayerSpeedValue) .. ")", 2) end
	else
		UntrackConn("playerSpeedLoop")
		UntrackConn("playerSpeedChar")
		local char = LocalPlayer.Character
		local hum = char and char:FindFirstChildWhichIsA("Humanoid")
		if hum then hum.WalkSpeed = 16 end
		if not silent then Notify("Speed Player", "OFF", 2) end
	end
	SaveConfig()
end

local function ApplyJumpPower()
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildWhichIsA("Humanoid")
	if hum then
		hum.UseJumpPower = true
		hum.JumpPower = Config.JumpPowerEnabled and Config.JumpPowerValue or 50
	end
end

local function SetJumpPowerEnabled(state, silent)
	Config.JumpPowerEnabled = state
	if state then
		ApplyJumpPower()
		TrackConn("jumpPowerLoop", RunService.Heartbeat:Connect(function()
			if Config.JumpPowerEnabled then
				ApplyJumpPower()
			end
		end))
		TrackConn("jumpPowerChar", LocalPlayer.CharacterAdded:Connect(function()
			task.wait(0.2)
			if Config.JumpPowerEnabled then ApplyJumpPower() end
		end))
		if not silent then Notify("Jump Power", "ON (" .. tostring(Config.JumpPowerValue) .. ")", 2) end
	else
		UntrackConn("jumpPowerLoop")
		UntrackConn("jumpPowerChar")
		local char = LocalPlayer.Character
		local hum = char and char:FindFirstChildWhichIsA("Humanoid")
		if hum then
			hum.UseJumpPower = true
			hum.JumpPower = 50
		end
		if not silent then Notify("Jump Power", "OFF", 2) end
	end
	SaveConfig()
end

local function SetInfiniteJump(state, silent)
	Config.InfiniteJumpEnabled = state
	if state then
		TrackConn("infJumpConn", UserInputService.JumpRequest:Connect(function()
			if not Config.InfiniteJumpEnabled then return end
			local char = LocalPlayer.Character
			local hum = char and char:FindFirstChildWhichIsA("Humanoid")
			if hum and hum.Health > 0 then
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
			end
		end))
		if not silent then Notify("Infinite Jump", "ON", 2) end
	else
		UntrackConn("infJumpConn")
		if not silent then Notify("Infinite Jump", "OFF", 2) end
	end
	SaveConfig()
end

-- ============================================================================
-- RAINBOW WINDOW UI
-- ============================================================================
local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainWindow"
MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
MainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
MainFrame.Size = UDim2.new(0, 405, 0, 485)
MainFrame.BackgroundColor3 = Color3.fromRGB(11, 10, 20)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 12)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Thickness = 2
MainStroke.Color = Color3.fromRGB(255, 80, 160)
MainStroke.Parent = MainFrame
table.insert(RainbowElements, { prop = "Color", obj = MainStroke, offset = 0 })

-- Dragging Main Window
do
	local dragging = false
	local dragStart, startPos
	MainFrame.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = MainFrame.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			MainFrame.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end
	end)
end

-- Top Header
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 48)
Header.BackgroundColor3 = Color3.fromRGB(18, 15, 32)
Header.BorderSizePixel = 0
Header.Parent = MainFrame

Instance.new("UICorner", Header).CornerRadius = UDim.new(0, 12)

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Position = UDim2.new(0, 14, 0, 6)
TitleLabel.Size = UDim2.new(1, -90, 0, 20)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "DROPKICK AND MORE"
TitleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
TitleLabel.TextSize = 15
TitleLabel.Font = Enum.Font.GothamBlack
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = Header
table.insert(RainbowElements, { prop = "TextColor3", obj = TitleLabel, offset = 0.05 })

local SubLabel = Instance.new("TextLabel")
SubLabel.Position = UDim2.new(0, 14, 0, 25)
SubLabel.Size = UDim2.new(1, -90, 0, 16)
SubLabel.BackgroundTransparency = 1
SubLabel.Text = "BSC PROJECT"
SubLabel.TextColor3 = Color3.fromRGB(185, 180, 210)
SubLabel.TextSize = 11
SubLabel.Font = Enum.Font.GothamMedium
SubLabel.TextXAlignment = Enum.TextXAlignment.Left
SubLabel.Parent = Header

local MinBtn = Instance.new("TextButton")
MinBtn.Position = UDim2.new(1, -66, 0, 10)
MinBtn.Size = UDim2.new(0, 26, 0, 26)
MinBtn.BackgroundColor3 = Color3.fromRGB(32, 28, 52)
MinBtn.Text = "-"
MinBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
MinBtn.TextSize = 16
MinBtn.Font = Enum.Font.GothamBold
MinBtn.Parent = Header
Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(0, 6)

local CloseBtn = Instance.new("TextButton")
CloseBtn.Position = UDim2.new(1, -34, 0, 10)
CloseBtn.Size = UDim2.new(0, 26, 0, 26)
CloseBtn.BackgroundColor3 = Color3.fromRGB(58, 22, 36)
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Color3.fromRGB(255, 110, 140)
CloseBtn.TextSize = 13
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.Parent = Header
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 6)

-- Tab Bar (4 Tabs: Fling, Player, Protection, Info)
local TabBar = Instance.new("Frame")
TabBar.Position = UDim2.new(0, 12, 0, 56)
TabBar.Size = UDim2.new(1, -24, 0, 32)
TabBar.BackgroundColor3 = Color3.fromRGB(18, 16, 30)
TabBar.BorderSizePixel = 0
TabBar.Parent = MainFrame
Instance.new("UICorner", TabBar).CornerRadius = UDim.new(0, 8)

local TabList = Instance.new("UIListLayout")
TabList.FillDirection = Enum.FillDirection.Horizontal
TabList.HorizontalAlignment = Enum.HorizontalAlignment.Center
TabList.Padding = UDim.new(0, 5)
TabList.Parent = TabBar

local ContentHolder = Instance.new("Frame")
ContentHolder.Position = UDim2.new(0, 12, 0, 96)
ContentHolder.Size = UDim2.new(1, -24, 1, -108)
ContentHolder.BackgroundTransparency = 1
ContentHolder.Parent = MainFrame

local Tabs = {}
local TabButtons = {}

local function CreateTab(name)
	local page = Instance.new("ScrollingFrame")
	page.Name = name .. "Page"
	page.Size = UDim2.new(1, 0, 1, 0)
	page.BackgroundTransparency = 1
	page.ScrollBarThickness = 4
	page.CanvasSize = UDim2.new(0, 0, 0, 0)
	page.AutomaticCanvasSize = Enum.AutomaticSize.Y
	page.Visible = false
	page.Parent = ContentHolder

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.Parent = page

	local pad = Instance.new("UIPadding")
	pad.PaddingBottom = UDim.new(0, 10)
	pad.Parent = page

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, 89, 1, -6)
	btn.Position = UDim2.new(0, 0, 0, 3)
	btn.BackgroundColor3 = Color3.fromRGB(28, 24, 46)
	btn.Text = name
	btn.TextColor3 = Color3.fromRGB(200, 195, 225)
	btn.TextSize = 11
	btn.Font = Enum.Font.GothamBold
	btn.Parent = TabBar
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

	btn.MouseButton1Click:Connect(function()
		for tName, tPage in pairs(Tabs) do
			tPage.Visible = (tName == name)
		end
		for tName, tBtn in pairs(TabButtons) do
			tBtn.BackgroundColor3 = (tName == name) and Color3.fromRGB(52, 34, 82) or Color3.fromRGB(28, 24, 46)
			tBtn.TextColor3 = (tName == name) and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(185, 180, 210)
		end
	end)

	Tabs[name] = page
	TabButtons[name] = btn
	return page
end

-- UI Component Builders
local function AddSection(parent, text)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 0, 20)
	lbl.BackgroundTransparency = 1
	lbl.Text = string.upper(text)
	lbl.TextColor3 = Color3.fromRGB(255, 140, 190)
	lbl.TextSize = 11
	lbl.Font = Enum.Font.GothamBold
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = parent
	table.insert(RainbowElements, { prop = "TextColor3", obj = lbl, offset = 0.25 })
end

local function AddButton(parent, text, callback)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 36)
	btn.BackgroundColor3 = Color3.fromRGB(26, 22, 42)
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.TextSize = 12
	btn.Font = Enum.Font.GothamBold
	btn.Parent = parent
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)

	local st = Instance.new("UIStroke")
	st.Thickness = 1
	st.Color = Color3.fromRGB(90, 70, 140)
	st.Parent = btn

	btn.MouseButton1Click:Connect(callback)
	return btn
end

local function AddToggle(parent, text, initial, callback)
	local state = initial and true or false
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, 0, 0, 36)
	frame.BackgroundColor3 = Color3.fromRGB(22, 19, 36)
	frame.Parent = parent
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.new(0, 12, 0, 0)
	lbl.Size = UDim2.new(1, -72, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = Color3.fromRGB(235, 235, 245)
	lbl.TextSize = 12
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = frame

	local pill = Instance.new("TextButton")
	pill.AnchorPoint = Vector2.new(1, 0.5)
	pill.Position = UDim2.new(1, -10, 0.5, 0)
	pill.Size = UDim2.new(0, 44, 0, 22)
	pill.Text = state and "ON" or "OFF"
	pill.TextColor3 = Color3.fromRGB(255, 255, 255)
	pill.TextSize = 10
	pill.Font = Enum.Font.GothamBold
	pill.BackgroundColor3 = state and Color3.fromRGB(65, 195, 120) or Color3.fromRGB(55, 50, 72)
	pill.Parent = frame
	Instance.new("UICorner", pill).CornerRadius = UDim.new(1, 0)

	local function setVisual(v)
		state = v
		pill.Text = state and "ON" or "OFF"
		pill.BackgroundColor3 = state and Color3.fromRGB(65, 195, 120) or Color3.fromRGB(55, 50, 72)
	end

	pill.MouseButton1Click:Connect(function()
		setVisual(not state)
		callback(state)
	end)

	return {
		Set = setVisual
	}
end

local function AddInput(parent, labelText, placeholder, initial, callback)
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, 0, 0, 56)
	frame.BackgroundColor3 = Color3.fromRGB(22, 19, 36)
	frame.Parent = parent
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.new(0, 12, 0, 4)
	lbl.Size = UDim2.new(1, -24, 0, 16)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText
	lbl.TextColor3 = Color3.fromRGB(210, 205, 230)
	lbl.TextSize = 11
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = frame

	local box = Instance.new("TextBox")
	box.Position = UDim2.new(0, 12, 0, 22)
	box.Size = UDim2.new(1, -24, 0, 26)
	box.BackgroundColor3 = Color3.fromRGB(13, 11, 22)
	box.Text = initial or ""
	box.PlaceholderText = placeholder or ""
	box.TextColor3 = Color3.fromRGB(255, 255, 255)
	box.PlaceholderColor3 = Color3.fromRGB(120, 115, 145)
	box.TextSize = 12
	box.Font = Enum.Font.Gotham
	box.ClearTextOnFocus = false
	box.Parent = frame
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)

	box.FocusLost:Connect(function()
		callback(box.Text)
	end)

	return box
end

local function AddSlider(parent, labelText, minVal, maxVal, initial, callback)
	local val = math.clamp(tonumber(initial) or minVal, minVal, maxVal)
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, 0, 0, 48)
	frame.BackgroundColor3 = Color3.fromRGB(22, 19, 36)
	frame.Parent = parent
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.new(0, 12, 0, 5)
	lbl.Size = UDim2.new(1, -24, 0, 16)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText .. ": " .. tostring(val)
	lbl.TextColor3 = Color3.fromRGB(235, 235, 245)
	lbl.TextSize = 12
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = frame

	local track = Instance.new("Frame")
	track.Position = UDim2.new(0, 12, 0, 28)
	track.Size = UDim2.new(1, -24, 0, 8)
	track.BackgroundColor3 = Color3.fromRGB(42, 36, 66)
	track.Parent = frame
	Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

	local fill = Instance.new("Frame")
	local ratio = (val - minVal) / math.max(1, (maxVal - minVal))
	fill.Size = UDim2.new(ratio, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(255, 95, 170)
	fill.Parent = track
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
	table.insert(RainbowElements, { prop = "BackgroundColor3", obj = fill, offset = 0.4 })

	local sliding = false
	local function updateFromX(x)
		local r = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
		local newVal = math.floor(minVal + r * (maxVal - minVal) + 0.5)
		val = newVal
		fill.Size = UDim2.new((val - minVal) / math.max(1, (maxVal - minVal)), 0, 1, 0)
		lbl.Text = labelText .. ": " .. tostring(val)
		callback(val)
	end

	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliding = true
			updateFromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliding = false
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			updateFromX(input.Position.X)
		end
	end)
end

-- ============================================================================
-- FLOATING FLING BUTTON ON SCREEN (Double-Click Lock / Unlock + Drag)
-- ============================================================================
local FloatingBtn = Instance.new("TextButton")
FloatingBtn.Name = "FloatingPresetFlingButton"
FloatingBtn.AnchorPoint = Vector2.new(1, 0.5)
FloatingBtn.Position = UDim2.new(1, -18, 0.55, 0)
FloatingBtn.Size = UDim2.new(0, 126, 0, 44)
FloatingBtn.BackgroundColor3 = Color3.fromRGB(16, 13, 28)
FloatingBtn.Text = GetActiveLabel()
FloatingBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
FloatingBtn.TextSize = 12
FloatingBtn.Font = Enum.Font.GothamBold
FloatingBtn.TextTruncate = Enum.TextTruncate.AtEnd
FloatingBtn.Active = true
FloatingBtn.Visible = not Config.HideFloatingButton
FloatingBtn.Parent = ScreenGui
Instance.new("UICorner", FloatingBtn).CornerRadius = UDim.new(0, 10)

local FloatStroke = Instance.new("UIStroke")
FloatStroke.Thickness = 2
FloatStroke.Color = Color3.fromRGB(255, 90, 175)
FloatStroke.Parent = FloatingBtn
table.insert(RainbowElements, { prop = "Color", obj = FloatStroke, offset = 0.2 })

local FloatScale = Instance.new("UIScale")
FloatScale.Scale = Config.FloatingButtonScale or 1.0
FloatScale.Parent = FloatingBtn

local function RefreshPresetCheckmarks()
	for name, btn in pairs(PresetButtonsUI) do
		local isSelected = (not Config.UseCustomId) and (PresetAnimations[name] == Config.AnimId)
		if isSelected then
			btn.Text = "✓  " .. name
			btn.BackgroundColor3 = Color3.fromRGB(46, 30, 74)
		else
			btn.Text = name
			btn.BackgroundColor3 = Color3.fromRGB(26, 22, 42)
		end
	end
	if FloatingBtn and FloatingBtn.Parent then
		FloatingBtn.Text = GetActiveLabel()
	end
end

-- Drag + Single Click Fire + Double Click Lock/Unlock
do
	local dragging = false
	local moved = false
	local dragStart, startPos
	local lastTapTime = 0
	local DOUBLE_CLICK_WINDOW = 0.35
	local pendingSingleClick = nil

	FloatingBtn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			moved = false
			if not Config.FloatingButtonLocked then
				dragging = true
				dragStart = input.Position
				startPos = FloatingBtn.Position
			end
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if dragging and not Config.FloatingButtonLocked and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			if delta.Magnitude > 5 then
				moved = true
			end
			FloatingBtn.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end
	end)

	FloatingBtn.MouseButton1Click:Connect(function()
		if moved then
			moved = false
			return
		end

		local now = os.clock()
		if now - lastTapTime <= DOUBLE_CLICK_WINDOW then
			lastTapTime = 0
			if pendingSingleClick then
				task.cancel(pendingSingleClick)
				pendingSingleClick = nil
			end
			Config.FloatingButtonLocked = not Config.FloatingButtonLocked
			SaveConfig()
			RefreshPresetCheckmarks()
			if Config.FloatingButtonLocked then
				Notify("Button Lock", "Locked in place (double-click to unlock).", 2)
			else
				Notify("Button Lock", "Unlocked (can be dragged).", 2)
			end
		else
			lastTapTime = now
			pendingSingleClick = task.delay(DOUBLE_CLICK_WINDOW, function()
				pendingSingleClick = nil
				FireEmoteFling()
			end)
		end
	end)
end

-- ============================================================================
-- BUILD TABS: FLING, PLAYER, PROTECTION, INFO
-- ============================================================================
local flingPage = CreateTab("Fling")
local playerPage = CreateTab("Player")
local protectPage = CreateTab("Protection")
local infoPage = CreateTab("Info")

-- Show Fling tab by default
flingPage.Visible = true
TabButtons["Fling"].BackgroundColor3 = Color3.fromRGB(52, 34, 82)
TabButtons["Fling"].TextColor3 = Color3.fromRGB(255, 255, 255)

-- FLING TAB
AddSection(flingPage, "Execution & Screen Button")
AddButton(flingPage, "Execute / Stop Emote Fling", function()
	FireEmoteFling()
end)

AddToggle(flingPage, "Hide Screen Button (OFF = Show)", Config.HideFloatingButton, function(state)
	Config.HideFloatingButton = state
	FloatingBtn.Visible = not state
	SaveConfig()
	Notify("Screen Button", state and "Hidden (ON)" or "Shown on screen (OFF)", 2)
end)

AddSlider(flingPage, "Screen Button Scale", 0.6, 2.0, Config.FloatingButtonScale, function(v)
	Config.FloatingButtonScale = v
	FloatScale.Scale = v
	SaveConfig()
end)

AddSection(flingPage, "Preset Animations")
for _, presetName in ipairs(PresetNames) do
	local btn = AddButton(flingPage, presetName, function()
		Config.UseCustomId = false
		Config.AnimId = PresetAnimations[presetName]
		SaveConfig()
		RefreshPresetCheckmarks()
		Notify("Preset Selected", "✓ " .. presetName, 1.8)
	end)
	PresetButtonsUI[presetName] = btn
end

AddSection(flingPage, "Custom ID & Movement")
AddToggle(flingPage, "Use Custom Animation ID", Config.UseCustomId, function(state)
	Config.UseCustomId = state
	if state and Config.CustomId ~= "" then
		Config.AnimId = Config.CustomId
	elseif not state then
		Config.AnimId = PresetAnimations["Dropkick"]
	end
	SaveConfig()
	RefreshPresetCheckmarks()
end)

AddInput(flingPage, "Custom Animation ID", "Enter Roblox Asset ID...", Config.CustomId, function(txt)
	Config.CustomId = txt
	if Config.UseCustomId then
		Config.AnimId = txt
	end
	SaveConfig()
	RefreshPresetCheckmarks()
end)

AddSlider(flingPage, "Fling Walk Speed", 16, 200, Config.Speed, function(v)
	Config.Speed = v
	SaveConfig()
end)

AddToggle(flingPage, "Enable Emote Fling", Config.Armed, function(state)
	Config.Armed = state
	if not state then Config.Active = false end
	SaveConfig()
end)

AddToggle(flingPage, "Enable Notifications", Config.NotificationsEnabled, function(state)
	Config.NotificationsEnabled = state
	SaveConfig()
end)

-- PLAYER TAB (Speed Player, Infinite Jump, Jump Power)
AddSection(playerPage, "Speed Player")
AddSlider(playerPage, "Speed Value", 16, 250, Config.PlayerSpeedValue, function(v)
	Config.PlayerSpeedValue = v
	if Config.PlayerSpeedEnabled then
		ApplyPlayerSpeed()
	end
	SaveConfig()
end)
AddToggle(playerPage, "Speed Player", Config.PlayerSpeedEnabled, function(state)
	SetPlayerSpeedEnabled(state, false)
end)

AddSection(playerPage, "Infinite Jump")
AddToggle(playerPage, "Infinite Jump", Config.InfiniteJumpEnabled, function(state)
	SetInfiniteJump(state, false)
end)

AddSection(playerPage, "Jump Power")
AddSlider(playerPage, "Jump Power Value", 50, 300, Config.JumpPowerValue, function(v)
	Config.JumpPowerValue = v
	if Config.JumpPowerEnabled then
		ApplyJumpPower()
	end
	SaveConfig()
end)
AddToggle(playerPage, "Jump Power", Config.JumpPowerEnabled, function(state)
	SetJumpPowerEnabled(state, false)
end)

-- PROTECTION TAB
AddSection(protectPage, "Shield & Movement")
local antiFallUI
antiFallUI = AddToggle(protectPage, "Anti-Fall Damage", Config.AntiFallEnabled, function(state)
	local actual = SetAntiFall(state, false)
	if antiFallUI then antiFallUI.Set(actual) end
end)

AddToggle(protectPage, "Godmode (Anti-Instakill)", Config.GodEnabled, function(state)
	SetGodmode(state, false)
end)

AddToggle(protectPage, "Anti-Fling Protection", Config.AntiFlingEnabled, function(state)
	SetAntiFling(state, false)
end)

AddToggle(protectPage, "NoClip", Config.NoClipEnabled, function(state)
	SetNoClip(state, false)
end)

-- INFO TAB (Developer @aza_zahara + Avatar + Made By BSC PROJECT)
AddSection(infoPage, "Developer Info")

local infoCard = Instance.new("Frame")
infoCard.Size = UDim2.new(1, 0, 0, 235)
infoCard.BackgroundColor3 = Color3.fromRGB(20, 17, 34)
infoCard.Parent = infoPage
Instance.new("UICorner", infoCard).CornerRadius = UDim.new(0, 10)

local infoStroke = Instance.new("UIStroke")
infoStroke.Thickness = 1.5
infoStroke.Color = Color3.fromRGB(255, 110, 180)
infoStroke.Parent = infoCard
table.insert(RainbowElements, { prop = "Color", obj = infoStroke, offset = 0.6 })

local devText = Instance.new("TextLabel")
devText.Position = UDim2.new(0, 12, 0, 12)
devText.Size = UDim2.new(1, -24, 0, 24)
devText.BackgroundTransparency = 1
devText.Text = "Developer : @aza_zahara"
devText.TextColor3 = Color3.fromRGB(255, 255, 255)
devText.TextSize = 14
devText.Font = Enum.Font.GothamBold
devText.Parent = infoCard
table.insert(RainbowElements, { prop = "TextColor3", obj = devText, offset = 0.3 })

local avatarFrame = Instance.new("ImageLabel")
avatarFrame.Name = "AzaZaharaAvatar"
avatarFrame.AnchorPoint = Vector2.new(0.5, 0)
avatarFrame.Position = UDim2.new(0.5, 0, 0, 44)
avatarFrame.Size = UDim2.new(0, 118, 0, 118)
avatarFrame.BackgroundColor3 = Color3.fromRGB(32, 26, 54)
avatarFrame.Image = "rbxassetid://0"
avatarFrame.Parent = infoCard
Instance.new("UICorner", avatarFrame).CornerRadius = UDim.new(1, 0)

local avatarStroke = Instance.new("UIStroke")
avatarStroke.Thickness = 2
avatarStroke.Color = Color3.fromRGB(120, 220, 255)
avatarStroke.Parent = avatarFrame
table.insert(RainbowElements, { prop = "Color", obj = avatarStroke, offset = 0.75 })

local creditText = Instance.new("TextLabel")
creditText.Position = UDim2.new(0, 12, 0, 174)
creditText.Size = UDim2.new(1, -24, 0, 26)
creditText.BackgroundTransparency = 1
creditText.Text = "Made By BSC PROJECT"
creditText.TextColor3 = Color3.fromRGB(255, 255, 255)
creditText.TextSize = 15
creditText.Font = Enum.Font.GothamBlack
creditText.Parent = infoCard
table.insert(RainbowElements, { prop = "TextColor3", obj = creditText, offset = 0.5 })

local statusSub = Instance.new("TextLabel")
statusSub.Position = UDim2.new(0, 12, 0, 200)
statusSub.Size = UDim2.new(1, -24, 0, 20)
statusSub.BackgroundTransparency = 1
statusSub.Text = "DROPKICK AND MORE • BSC PROJECT"
statusSub.TextColor3 = Color3.fromRGB(175, 170, 205)
statusSub.TextSize = 11
statusSub.Font = Enum.Font.Gotham
statusSub.Parent = infoCard

-- Load avatar @aza_zahara asynchronously
task.spawn(function()
	local ok, uid = pcall(function()
		return Players:GetUserIdFromNameAsync("aza_zahara")
	end)
	if ok and uid and avatarFrame and avatarFrame.Parent then
		local thumbOk, url = pcall(function()
			return Players:GetUserThumbnailAsync(uid, Enum.ThumbnailType.AvatarBust, Enum.ThumbnailSize.Size180x180)
		end)
		if thumbOk and url and url ~= "" and avatarFrame and avatarFrame.Parent then
			avatarFrame.Image = url
		end
	end
end)

-- ============================================================================
-- RAINBOW ANIMATION LOOP, KEYBINDS & CLEANUP
-- ============================================================================
local minimized = false
MinBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	TabBar.Visible = not minimized
	ContentHolder.Visible = not minimized
	MainFrame.Size = minimized and UDim2.new(0, 405, 0, 48) or UDim2.new(0, 405, 0, 485)
	MinBtn.Text = minimized and "+" or "-"
end)

local function CleanupAll()
	for name in pairs(Connections) do
		UntrackConn(name)
	end
	EmoteFlingCleanup()
	if LocalPlayer.Character then
		RestoreNoClip(LocalPlayer.Character)
		RestoreGod(LocalPlayer.Character)
	end
	if ScreenGui and ScreenGui.Parent then
		ScreenGui:Destroy()
	end
end

_G.RainbowFling_Cleanup = CleanupAll
CloseBtn.MouseButton1Click:Connect(CleanupAll)

TrackConn("inputKeybind", UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == Config.ToggleKey then
		MainFrame.Visible = not MainFrame.Visible
	elseif Config.QuickFireKey and input.KeyCode == Config.QuickFireKey then
		FireEmoteFling()
	end
end))

TrackConn("charRespawn", LocalPlayer.CharacterAdded:Connect(function()
	if Config.Active then
		Config.Active = false
		Notify("Rainbow Fling", "Stopped on respawn.", 2)
	end
end))

TrackConn("rainbowLoop", RunService.RenderStepped:Connect(function()
	local t = os.clock() * 0.22
	for _, item in ipairs(RainbowElements) do
		if item.obj and item.obj.Parent then
			local col = Color3.fromHSV((t + (item.offset or 0)) % 1, 0.85, 1)
			item.obj[item.prop] = col
		end
	end
end))

-- Initial state sync
RefreshPresetCheckmarks()
if Config.AntiFallEnabled then SetAntiFall(true, true) end
if Config.GodEnabled then SetGodmode(true, true) end
if Config.AntiFlingEnabled then SetAntiFling(true, true) end
if Config.NoClipEnabled then SetNoClip(true, true) end
if Config.PlayerSpeedEnabled then SetPlayerSpeedEnabled(true, true) end
if Config.InfiniteJumpEnabled then SetInfiniteJump(true, true) end
if Config.JumpPowerEnabled then SetJumpPowerEnabled(true, true) end

Notify("DROPKICK AND MORE", "Loaded! Developer: @aza_zahara • BSC PROJECT", 3)

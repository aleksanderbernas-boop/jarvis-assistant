-- Squish Stack: server (Script)
-- Place in: ServerScriptService > GameServer
-- Server is authoritative: it owns coins, upgrades, cooldowns and the stack parts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

-- Remotes ---------------------------------------------------------------------
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

local function makeRemote(name)
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end

local ClientReady = makeRemote("ClientReady")
local DropRequest = makeRemote("DropRequest")
local SquishRequest = makeRemote("SquishRequest")
local BuyUpgrade = makeRemote("BuyUpgrade")
local BuySquishy = makeRemote("BuySquishy")
local RebirthRequest = makeRemote("RebirthRequest")
local StateChanged = makeRemote("StateChanged")
local Dropped = makeRemote("Dropped")
local Squished = makeRemote("Squished")

-- Data ------------------------------------------------------------------------
local store
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("SquishStack_v1")
	end)
	if ok then
		store = result
	else
		warn("[SquishStack] DataStore unavailable, progress will not save:", result)
	end
end

local function defaultData()
	return {
		coins = 0,
		best = 0,
		rebirths = 0,
		totalSquished = 0,
		upgrades = { Capacity = 0, Speed = 0, Value = 0, Auto = 0, AutoSquish = 0 },
		owned = { Butter = true },
		equipped = "Butter",
	}
end

local function reconcile(data, template)
	for k, v in pairs(template) do
		if data[k] == nil then
			data[k] = if type(v) == "table" then table.clone(v) else v
		elseif type(v) == "table" and type(data[k]) == "table" then
			reconcile(data[k], v)
		end
	end
	return data
end

local function dataKey(player)
	return "u_" .. player.UserId
end

local function loadData(player)
	if not store then
		return defaultData(), false
	end
	for _ = 1, 3 do
		local ok, result = pcall(store.GetAsync, store, dataKey(player))
		if ok then
			local data = if type(result) == "table" then result else {}
			return reconcile(data, defaultData()), true
		end
		warn("[SquishStack] load failed for", player.Name, result)
		task.wait(1)
	end
	-- Don't save over real data we failed to read.
	return defaultData(), false
end

local function saveData(player, session)
	if not store or not session.loadOk then
		return
	end
	for _ = 1, 3 do
		local ok, err = pcall(store.SetAsync, store, dataKey(player), session.data)
		if ok then
			return
		end
		warn("[SquishStack] save failed for", player.Name, err)
		task.wait(1)
	end
end

-- Plots -----------------------------------------------------------------------
local plotsFolder = Instance.new("Folder")
plotsFolder.Name = "Plots"
plotsFolder.Parent = workspace

local plotSlots = {} -- slot index -> player
local sessions = {} -- player -> session

local function makePart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do
		p[k] = v
	end
	return p
end

local function createPlot(player)
	local slot = 1
	while plotSlots[slot] do
		slot += 1
	end
	plotSlots[slot] = player

	local center = Config.Plot.Origin + Vector3.new((slot - 1) * Config.Plot.Spacing, 0, 0)
	local model = Instance.new("Model")
	model.Name = player.Name .. "_Plot"

	local ground = makePart({
		Name = "Ground",
		Size = Config.Plot.GroundSize,
		Position = center + Vector3.new(0, Config.Plot.GroundSize.Y / 2, 0),
		Color = Color3.fromRGB(255, 240, 246),
		Parent = model,
	})

	local pedestal = makePart({
		Name = "Pedestal",
		Size = Config.Plot.PedestalSize,
		Position = ground.Position + Vector3.new(0, (ground.Size.Y + Config.Plot.PedestalSize.Y) / 2, 0),
		Color = Color3.fromRGB(255, 196, 214),
		Parent = model,
	})

	local post = makePart({
		Name = "SignPost",
		Size = Vector3.new(1, 8, 1),
		Position = center + Vector3.new(-11, 5, -11),
		Color = Color3.fromRGB(200, 160, 255),
		Parent = model,
	})

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(220, 70)
	billboard.StudsOffset = Vector3.new(0, 6, 0)
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 150
	billboard.Parent = post

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = player.DisplayName
	label.Parent = billboard

	local stackFolder = Instance.new("Folder")
	stackFolder.Name = "Stack"
	stackFolder.Parent = model

	model.Parent = plotsFolder

	return {
		slot = slot,
		model = model,
		center = center,
		pedestal = pedestal,
		baseTop = pedestal.Position.Y + pedestal.Size.Y / 2,
		sign = label,
		stackFolder = stackFolder,
	}
end

local function teleportToPlot(player, session)
	local character = player.Character
	if not character then
		return
	end
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if not root then
		return
	end
	local c = session.plot.center
	local pos = c + Vector3.new(0, 4, 9)
	character:PivotTo(CFrame.lookAt(pos, Vector3.new(c.X, pos.Y, c.Z)))
end

-- Effective stats (upgrades x rebirths x gamepasses) -----------------------------
local function totalMult(s)
	return Config.ValueMult(s.data.upgrades.Value, s.data.rebirths) * Config.PassMult(s.passes)
end

local function dropCooldown(s)
	local cd = Config.Cooldown(s.data.upgrades.Speed)
	if s.passes.SpeedyHands then
		cd /= 2
	end
	return cd
end

local function hasAutoSquish(s)
	return s.data.upgrades.AutoSquish > 0 or s.passes.AutoSquish == true
end

-- State -----------------------------------------------------------------------
local function buildState(s)
	local d = s.data
	local mult = totalMult(s)
	return {
		coins = d.coins,
		best = d.best,
		rebirths = d.rebirths,
		upgrades = table.clone(d.upgrades),
		owned = table.clone(d.owned),
		equipped = d.equipped,
		stackCount = #s.stack,
		capacity = Config.Capacity(d.upgrades.Capacity),
		payout = Config.Payout(s.stackValue, #s.stack, mult),
		cooldown = dropCooldown(s),
		passes = table.clone(s.passes),
		multiplier = mult,
		rebirthCost = Config.RebirthCost(d.rebirths),
	}
end

local function refresh(player, s)
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		ls.Coins.Value = s.data.coins
		ls["Best Stack"].Value = s.data.best
		ls.Rebirths.Value = s.data.rebirths
	end
	s.plot.sign.TextColor3 = if s.passes.VIP then Color3.fromRGB(255, 205, 60) else Color3.new(1, 1, 1)
	s.plot.sign.Text = string.format("%s\nStack %d  |  Best %d", player.DisplayName, #s.stack, s.data.best)
	StateChanged:FireClient(player, buildState(s))
end

-- Stack logic -----------------------------------------------------------------
local function dropSquishy(player, s)
	if s.squishing then
		return false
	end
	local d = s.data
	if #s.stack >= Config.Capacity(d.upgrades.Capacity) then
		return false
	end
	local def = Config.GetSquishy(d.equipped) or Config.Squishies[1]

	local part = makePart({
		Name = def.id,
		Size = def.size,
		Color = def.color,
		Material = if def.material then Enum.Material[def.material] else Enum.Material.SmoothPlastic,
		Transparency = def.transparency or 0,
	})
	if def.shape == "Sphere" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end

	local p = s.plot.pedestal.Position
	local jitter = Vector3.new((math.random() - 0.5) * 0.5, 0, (math.random() - 0.5) * 0.5)
	local center = Vector3.new(p.X, s.stackTop + def.size.Y / 2, p.Z) + jitter
	part.CFrame = CFrame.new(center) * CFrame.Angles(0, math.rad(math.random(-15, 15)), 0)
	part:SetAttribute("OwnerId", player.UserId)
	part.Parent = s.plot.stackFolder

	s.stackTop += def.size.Y
	s.stackValue += def.value
	table.insert(s.stack, part)

	Dropped:FireAllClients(part, part.CFrame, def.size, player.UserId)
	refresh(player, s)
	return true
end

local function clearStack(s)
	for _, part in ipairs(s.stack) do
		part:Destroy()
	end
	s.stack = {}
	s.stackValue = 0
	s.stackTop = s.plot.baseTop
end

local function squishStack(player, s)
	if s.squishing or #s.stack == 0 then
		return
	end
	s.squishing = true
	s.fullSince = nil

	local d = s.data
	local height = #s.stack
	local payout = Config.Payout(s.stackValue, height, totalMult(s))
	d.coins += payout
	d.totalSquished += height
	if height > d.best then
		d.best = height
	end

	local parts = s.stack
	s.stack = {}
	s.stackValue = 0
	s.stackTop = s.plot.baseTop

	Squished:FireAllClients(parts, payout, player.UserId, s.plot.baseTop)
	refresh(player, s)

	task.delay(0.6, function()
		for _, part in ipairs(parts) do
			part:Destroy()
		end
		s.squishing = false
	end)
end

-- Remote handlers -------------------------------------------------------------
ClientReady.OnServerEvent:Connect(function(player)
	local s = sessions[player]
	if s then
		refresh(player, s)
	end
end)

DropRequest.OnServerEvent:Connect(function(player)
	local s = sessions[player]
	if not s then
		return
	end
	local now = os.clock()
	-- small tolerance for network jitter
	if now - s.lastDrop < dropCooldown(s) * 0.85 then
		return
	end
	s.lastDrop = now
	dropSquishy(player, s)
end)

SquishRequest.OnServerEvent:Connect(function(player)
	local s = sessions[player]
	if s then
		squishStack(player, s)
	end
end)

BuyUpgrade.OnServerEvent:Connect(function(player, id)
	local s = sessions[player]
	if not s or type(id) ~= "string" then
		return
	end
	local def = Config.Upgrades[id]
	if not def then
		return
	end
	local level = s.data.upgrades[id] or 0
	if level >= def.maxLevel then
		return
	end
	local cost = Config.UpgradeCost(id, level)
	if s.data.coins < cost then
		return
	end
	s.data.coins -= cost
	s.data.upgrades[id] = level + 1
	refresh(player, s)
end)

BuySquishy.OnServerEvent:Connect(function(player, id)
	local s = sessions[player]
	if not s or type(id) ~= "string" then
		return
	end
	local def = Config.GetSquishy(id)
	if not def then
		return
	end
	if not s.data.owned[id] then
		if s.data.coins < def.cost then
			return
		end
		s.data.coins -= def.cost
		s.data.owned[id] = true
	end
	s.data.equipped = id
	refresh(player, s)
end)

RebirthRequest.OnServerEvent:Connect(function(player)
	local s = sessions[player]
	if not s or s.squishing then
		return
	end
	local d = s.data
	if d.coins < Config.RebirthCost(d.rebirths) then
		return
	end
	local fresh = defaultData()
	d.rebirths += 1
	d.coins = 0
	d.upgrades = fresh.upgrades
	d.owned = fresh.owned
	d.equipped = fresh.equipped
	clearStack(s)
	refresh(player, s)
end)

-- Auto dropper / auto squish -------------------------------------------------
RunService.Heartbeat:Connect(function(dt)
	for player, s in pairs(sessions) do
		local up = s.data.upgrades
		local rate = Config.AutoRate(up.Auto)
		if rate > 0 and not s.squishing then
			s.autoAccum = math.min(s.autoAccum + dt * rate, 3)
			while s.autoAccum >= 1 do
				s.autoAccum -= 1
				if not dropSquishy(player, s) then
					s.autoAccum = 0
					break
				end
			end
		end
		if hasAutoSquish(s) and not s.squishing and #s.stack >= Config.Capacity(up.Capacity) then
			-- let the full tower sit for a moment before it squishes
			if not s.fullSince then
				s.fullSince = os.clock()
			elseif os.clock() - s.fullSince > 0.6 then
				squishStack(player, s)
			end
		end
	end
end)

-- Player lifecycle ------------------------------------------------------------
local function onPlayerAdded(player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local coins = Instance.new("NumberValue")
	coins.Name = "Coins"
	coins.Parent = leaderstats
	local best = Instance.new("IntValue")
	best.Name = "Best Stack"
	best.Parent = leaderstats
	local rebirths = Instance.new("IntValue")
	rebirths.Name = "Rebirths"
	rebirths.Parent = leaderstats
	leaderstats.Parent = player

	local data, loadOk = loadData(player)
	if not player.Parent then
		return -- left while loading
	end

	local plot = createPlot(player)
	local s = {
		data = data,
		loadOk = loadOk,
		plot = plot,
		stack = {},
		stackValue = 0,
		stackTop = plot.baseTop,
		lastDrop = 0,
		autoAccum = 0,
		squishing = false,
		fullSince = nil,
		passes = {}, -- gamepass key -> true
	}
	sessions[player] = s

	-- Check gamepass ownership in the background (it's a web call).
	task.spawn(function()
		for key, pass in pairs(Config.GamePasses) do
			if pass.id > 0 then
				local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.id)
				if ok and owns then
					s.passes[key] = true
				end
			end
		end
		if sessions[player] == s then
			refresh(player, s)
		end
	end)

	player.CharacterAdded:Connect(function()
		task.wait() -- let the default spawn finish first
		teleportToPlot(player, s)
	end)
	if player.Character then
		task.spawn(teleportToPlot, player, s)
	end
	refresh(player, s)
end

local function onPlayerRemoving(player)
	local s = sessions[player]
	if not s then
		return
	end
	sessions[player] = nil
	saveData(player, s)
	plotSlots[s.plot.slot] = nil
	s.plot.model:Destroy()
end

-- Unlock a pass right after it's bought in-game.
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	local s = sessions[player]
	if not s or not purchased then
		return
	end
	for key, pass in pairs(Config.GamePasses) do
		if pass.id == passId then
			s.passes[key] = true
			refresh(player, s)
		end
	end
end)

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

-- Autosave every minute, and on shutdown.
task.spawn(function()
	while true do
		task.wait(60)
		for player, s in pairs(sessions) do
			task.spawn(saveData, player, s)
		end
	end
end)

game:BindToClose(function()
	local pending = 0
	for player, s in pairs(sessions) do
		pending += 1
		task.spawn(function()
			saveData(player, s)
			pending -= 1
		end)
	end
	local start = os.clock()
	while pending > 0 and os.clock() - start < 25 do
		task.wait(0.1)
	end
end)

-- Squish Stack: client (LocalScript)
-- Place in: StarterPlayer > StarterPlayerScripts > SquishClient
-- Builds the HUD, handles input, and plays the squash/bounce animations.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local MarketplaceService = game:GetService("MarketplaceService")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local ClientReady = remotes:WaitForChild("ClientReady")
local DropRequest = remotes:WaitForChild("DropRequest")
local SquishRequest = remotes:WaitForChild("SquishRequest")
local BuyUpgrade = remotes:WaitForChild("BuyUpgrade")
local BuySquishy = remotes:WaitForChild("BuySquishy")
local RebirthRequest = remotes:WaitForChild("RebirthRequest")
local StateChanged = remotes:WaitForChild("StateChanged")
local Dropped = remotes:WaitForChild("Dropped")
local Squished = remotes:WaitForChild("Squished")

local fmt = Config.Format
local state = nil

-- Palette
local PINK = Color3.fromRGB(255, 150, 190)
local YELLOW = Color3.fromRGB(255, 214, 102)
local MINT = Color3.fromRGB(140, 225, 180)
local LAVENDER = Color3.fromRGB(190, 160, 255)
local GREY = Color3.fromRGB(170, 170, 180)
local DARK = Color3.fromRGB(70, 50, 80)
local PANEL = Color3.fromRGB(255, 248, 252)

-- Sound -----------------------------------------------------------------------
local function playSound(id, parent)
	if not id or id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = 0.6
	s.PlaybackSpeed = 0.9 + math.random() * 0.25 -- small pitch variation keeps it satisfying
	s.RollOffMaxDistance = 90
	s.Parent = parent or SoundService
	s:Play()
	Debris:AddItem(s, 4)
end

-- UI helpers ------------------------------------------------------------------
local function make(className, props, children)
	local inst = Instance.new(className)
	for k, v in pairs(props) do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function corner(r)
	return make("UICorner", { CornerRadius = UDim.new(0, r or 14) })
end

local function stroke(color, thickness)
	return make("UIStroke", {
		Color = color or DARK,
		Thickness = thickness or 3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function label(props)
	props.BackgroundTransparency = 1
	props.Font = props.Font or Enum.Font.FredokaOne
	props.TextColor3 = props.TextColor3 or DARK
	props.TextScaled = true
	return make("TextLabel", props)
end

local function button(props)
	props.Font = Enum.Font.FredokaOne
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	props.TextScaled = true
	props.AutoButtonColor = false
	local b = make("TextButton", props, {
		corner(14),
		stroke(DARK, 3),
		make("UIScale", { Name = "Scale" }),
		make("UIPadding", {
			PaddingTop = UDim.new(0, 6),
			PaddingBottom = UDim.new(0, 6),
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
		}),
	})
	return b
end

local function bounce(guiObject)
	local scale = guiObject:FindFirstChild("Scale")
	if not scale then
		return
	end
	scale.Scale = 0.88
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- Build HUD -------------------------------------------------------------------
local gui = make("ScreenGui", {
	Name = "SquishHUD",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

-- Top: coins
local topFrame = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 10),
	Size = UDim2.fromOffset(300, 74),
	BackgroundColor3 = PANEL,
	Parent = gui,
}, { corner(18), stroke(DARK, 3), make("UIScale", { Name = "Scale" }) })

local coinsLabel = label({
	Position = UDim2.fromScale(0.05, 0.05),
	Size = UDim2.fromScale(0.9, 0.6),
	Text = "0 coins",
	Parent = topFrame,
})
local multLabel = label({
	Position = UDim2.fromScale(0.05, 0.62),
	Size = UDim2.fromScale(0.9, 0.32),
	Text = "",
	TextColor3 = Color3.fromRGB(150, 110, 170),
	Parent = topFrame,
})

-- Bottom: stack info + main buttons
local bottom = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -20),
	Size = UDim2.fromOffset(440, 150),
	BackgroundTransparency = 1,
	Parent = gui,
})

local stackLabel = label({
	Size = UDim2.new(1, 0, 0, 28),
	Text = "Stack 0 / 8",
	TextColor3 = Color3.new(1, 1, 1),
	TextStrokeTransparency = 0.2,
	Parent = bottom,
})

local barBack = make("Frame", {
	Position = UDim2.fromOffset(0, 34),
	Size = UDim2.new(1, 0, 0, 18),
	BackgroundColor3 = PANEL,
	Parent = bottom,
}, { corner(9), stroke(DARK, 2) })
local barFill = make("Frame", {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = PINK,
	Parent = barBack,
}, { corner(9) })

local dropBtn = button({
	Position = UDim2.fromOffset(0, 62),
	Size = UDim2.new(0.5, -6, 0, 84),
	BackgroundColor3 = YELLOW,
	Text = "DROP [E]",
	Parent = bottom,
})
local squishBtn = button({
	Position = UDim2.new(0.5, 6, 0, 62),
	Size = UDim2.new(0.5, -6, 0, 84),
	BackgroundColor3 = PINK,
	Text = "SQUISH! [Q]",
	Parent = bottom,
})

-- Shop toggle + panel
local shopToggle = button({
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -16, 0.5, -240),
	Size = UDim2.fromOffset(120, 50),
	BackgroundColor3 = LAVENDER,
	Text = "SHOP",
	Parent = gui,
})

local shop = make("Frame", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -16, 0.5, 20),
	Size = UDim2.fromOffset(330, 440),
	BackgroundColor3 = PANEL,
	Visible = false,
	Parent = gui,
}, { corner(18), stroke(DARK, 3) })

local list = make("ScrollingFrame", {
	Position = UDim2.fromOffset(10, 10),
	Size = UDim2.new(1, -20, 1, -20),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	Parent = shop,
}, {
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
})

local order = 0
local function nextOrder()
	order += 1
	return order
end

local function header(text)
	label({ Size = UDim2.new(1, -8, 0, 30), Text = text, LayoutOrder = nextOrder(), Parent = list })
end

local function row(color)
	return make("Frame", {
		Size = UDim2.new(1, -8, 0, 66),
		BackgroundColor3 = Color3.new(1, 1, 1),
		LayoutOrder = nextOrder(),
		Parent = list,
	}, { corner(12), stroke(color, 2) })
end

local passRows = {}
header("Gamepasses")
for _, key in ipairs(Config.GamePassOrder) do
	local pass = Config.GamePasses[key]
	local r = row(pass.color)
	label({
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.new(0.6, -10, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = pass.name,
		Parent = r,
	})
	label({
		Position = UDim2.fromOffset(10, 36),
		Size = UDim2.new(0.6, -10, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Enum.Font.Gotham,
		Text = pass.desc,
		Parent = r,
	})
	local buy = button({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.new(0.36, 0, 0, 46),
		BackgroundColor3 = pass.color,
		Text = if pass.id > 0 then "R$ BUY" else "SOON",
		Parent = r,
	})
	buy.Activated:Connect(function()
		bounce(buy)
		if pass.id > 0 and not (state and state.passes and state.passes[key]) then
			MarketplaceService:PromptGamePassPurchase(player, pass.id)
		end
	end)
	passRows[key] = buy
end

local upgradeRows = {}
header("Upgrades")
for _, id in ipairs(Config.UpgradeOrder) do
	local def = Config.Upgrades[id]
	local r = row(LAVENDER)
	local title = label({
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.new(0.6, -10, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = def.name,
		Parent = r,
	})
	local desc = label({
		Position = UDim2.fromOffset(10, 36),
		Size = UDim2.new(0.6, -10, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Enum.Font.Gotham,
		Text = "",
		Parent = r,
	})
	local buy = button({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.new(0.38, 0, 0, 46),
		BackgroundColor3 = MINT,
		Text = "",
		Parent = r,
	})
	buy.Activated:Connect(function()
		bounce(buy)
		playSound(Config.Sounds.Buy)
		BuyUpgrade:FireServer(id)
	end)
	upgradeRows[id] = { title = title, desc = desc, buy = buy }
end

local squishyRows = {}
header("Squishies")
for _, def in ipairs(Config.Squishies) do
	local r = row(def.color)
	make("Frame", {
		Position = UDim2.fromOffset(10, 13),
		Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = def.color,
		Parent = r,
	}, { corner(if def.shape == "Sphere" then 20 else 8), stroke(DARK, 2) })
	label({
		Position = UDim2.fromOffset(58, 6),
		Size = UDim2.new(0.62, -58, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = def.name,
		Parent = r,
	})
	label({
		Position = UDim2.fromOffset(58, 36),
		Size = UDim2.new(0.62, -58, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Enum.Font.Gotham,
		Text = "Worth " .. fmt(def.value) .. " each",
		Parent = r,
	})
	local buy = button({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.new(0.36, 0, 0, 46),
		BackgroundColor3 = MINT,
		Text = "",
		Parent = r,
	})
	buy.Activated:Connect(function()
		bounce(buy)
		playSound(Config.Sounds.Buy)
		BuySquishy:FireServer(def.id)
	end)
	squishyRows[def.id] = { buy = buy, def = def }
end

header("Rebirth")
local rebirthRow = row(YELLOW)
local rebirthDesc = label({
	Position = UDim2.fromOffset(10, 6),
	Size = UDim2.new(0.6, -10, 1, -12),
	TextXAlignment = Enum.TextXAlignment.Left,
	Font = Enum.Font.Gotham,
	Text = "Reset coins, upgrades & squishies for +50% value forever",
	TextWrapped = true,
	Parent = rebirthRow,
})
local rebirthBtn = button({
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -8, 0.5, 0),
	Size = UDim2.new(0.38, 0, 0, 46),
	BackgroundColor3 = YELLOW,
	Text = "",
	Parent = rebirthRow,
})
rebirthBtn.Activated:Connect(function()
	bounce(rebirthBtn)
	RebirthRequest:FireServer()
end)

shopToggle.Activated:Connect(function()
	bounce(shopToggle)
	playSound(Config.Sounds.Click)
	shop.Visible = not shop.Visible
end)

-- Update HUD from server state -----------------------------------------------
local function setBuyable(btn, text, affordable, enabled)
	btn.Text = text
	btn.Active = enabled
	btn.BackgroundColor3 = if not enabled then GREY elseif affordable then MINT else Color3.fromRGB(255, 170, 160)
end

local lastCoins = 0
local function render()
	if not state then
		return
	end
	coinsLabel.Text = fmt(state.coins) .. " coins"
	if state.coins > lastCoins then
		bounce(topFrame)
	end
	lastCoins = state.coins
	multLabel.Text = string.format("x%.2f value  |  %d rebirths  |  best %d", state.multiplier, state.rebirths, state.best)

	stackLabel.Text = string.format("Stack %d / %d   |   Squish for %s", state.stackCount, state.capacity, fmt(state.payout))
	local fill = if state.capacity > 0 then state.stackCount / state.capacity else 0
	TweenService:Create(barFill, TweenInfo.new(0.15), { Size = UDim2.fromScale(math.clamp(fill, 0, 1), 1) }):Play()

	local full = state.stackCount >= state.capacity
	dropBtn.Text = if full then "FULL! [E]" else "DROP [E]"
	dropBtn.BackgroundColor3 = if full then GREY else YELLOW
	squishBtn.BackgroundColor3 = if state.stackCount > 0 then PINK else GREY

	for id, r in pairs(upgradeRows) do
		local def = Config.Upgrades[id]
		local level = state.upgrades[id] or 0
		r.title.Text = string.format("%s  (Lv %d/%d)", def.name, level, def.maxLevel)
		if level >= def.maxLevel then
			r.desc.Text = "Maxed!"
			setBuyable(r.buy, "MAX", false, false)
		else
			r.desc.Text = def.describe(level)
			local cost = Config.UpgradeCost(id, level)
			setBuyable(r.buy, fmt(cost), state.coins >= cost, true)
		end
	end

	for id, r in pairs(squishyRows) do
		if state.equipped == id then
			setBuyable(r.buy, "EQUIPPED", false, false)
		elseif state.owned[id] then
			setBuyable(r.buy, "EQUIP", true, true)
		else
			setBuyable(r.buy, fmt(r.def.cost), state.coins >= r.def.cost, true)
		end
	end

	for key, btn in pairs(passRows) do
		local pass = Config.GamePasses[key]
		if state.passes and state.passes[key] then
			btn.Text = "OWNED"
			btn.BackgroundColor3 = MINT
		elseif pass.id > 0 then
			btn.Text = "R$ BUY"
			btn.BackgroundColor3 = pass.color
		else
			btn.Text = "SOON"
			btn.BackgroundColor3 = GREY
		end
	end

	setBuyable(rebirthBtn, fmt(state.rebirthCost), state.coins >= state.rebirthCost, true)
	rebirthDesc.Text = string.format("Reset progress for x%.1f value forever", 1 + 0.5 * (state.rebirths + 1))
end

StateChanged.OnClientEvent:Connect(function(newState)
	state = newState
	render()
end)

-- Input -----------------------------------------------------------------------
local holdingDrop = false
local lastDropAt = 0

local function tryDrop()
	if not state or state.stackCount >= state.capacity then
		return
	end
	local now = os.clock()
	if now - lastDropAt < state.cooldown then
		return
	end
	lastDropAt = now
	DropRequest:FireServer()
	bounce(dropBtn)
end

local function trySquish()
	if not state or state.stackCount == 0 then
		return
	end
	bounce(squishBtn)
	SquishRequest:FireServer()
end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

dropBtn.InputBegan:Connect(function(input)
	if isPress(input) then
		holdingDrop = true
		tryDrop()
	end
end)
dropBtn.InputEnded:Connect(function(input)
	if isPress(input) then
		holdingDrop = false
	end
end)
squishBtn.Activated:Connect(trySquish)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonR2 then
		holdingDrop = true
		tryDrop()
	elseif input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonX then
		trySquish()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonR2 then
		holdingDrop = false
	end
end)

-- Hold to keep dropping
RunService.Heartbeat:Connect(function()
	if holdingDrop then
		tryDrop()
	end
end)

-- Animations ------------------------------------------------------------------
local function floatText(text)
	local t = label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(320, 70),
		Text = text,
		TextColor3 = YELLOW,
		TextStrokeTransparency = 0,
		Parent = gui,
	})
	TweenService:Create(t, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.fromScale(0.5, 0.3),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	Debris:AddItem(t, 1.2)
end

-- Fall, squash flat, then wobble back to shape.
Dropped.OnClientEvent:Connect(function(part, finalCF, size, _ownerId)
	if not part or not part.Parent then
		return
	end
	part.CFrame = finalCF + Vector3.new(0, Config.Drop.FallHeight, 0)
	local fall = TweenService:Create(part, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = finalCF })
	fall.Completed:Connect(function()
		if not part.Parent then
			return
		end
		playSound(Config.Sounds.Drop, part)
		local squashSize = Vector3.new(size.X * 1.3, size.Y * 0.55, size.Z * 1.3)
		local squashCF = finalCF - Vector3.new(0, size.Y * 0.225, 0) -- keep the bottom on the stack
		local squash = TweenService:Create(part, TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = squashSize,
			CFrame = squashCF,
		})
		squash.Completed:Connect(function()
			if part.Parent then
				TweenService:Create(part, TweenInfo.new(0.5, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {
					Size = size,
					CFrame = finalCF,
				}):Play()
			end
		end)
		squash:Play()
	end)
	fall:Play()
end)

-- Whole tower pancakes down onto the pedestal.
Squished.OnClientEvent:Connect(function(parts, payout, ownerId, baseTop)
	for i, part in ipairs(parts) do
		if part and part.Parent then
			local s = part.Size
			local pos = part.Position
			TweenService:Create(part, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
				Size = Vector3.new(s.X * 1.5, 0.2, s.Z * 1.5),
				CFrame = CFrame.new(pos.X, baseTop + 0.1 + i * 0.02, pos.Z),
				Transparency = 0.4,
			}):Play()
		end
	end
	if ownerId == player.UserId then
		playSound(Config.Sounds.Squish) -- non-positional: the parts are about to be destroyed
		floatText("+" .. fmt(payout))
	end
end)

ClientReady:FireServer()

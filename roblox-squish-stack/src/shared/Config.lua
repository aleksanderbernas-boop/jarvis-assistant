-- Squish Stack: shared configuration (ModuleScript)
-- Place in: ReplicatedStorage > Shared > Config
-- Tweak numbers here to balance the game; both server and client read this file.

local Config = {}

Config.GameName = "Squish Stack"

Config.Plot = {
	Origin = Vector3.new(0, 0, 60), -- first plot center (keeps plots clear of the default spawn)
	Spacing = 40, -- distance between plots along X
	GroundSize = Vector3.new(26, 1, 26),
	PedestalSize = Vector3.new(7, 1, 7),
}

Config.Drop = {
	FallHeight = 10, -- studs a squishy falls (client animation only)
}

-- Squishy types. `value` = coins each one adds to the stack; `cost` = coins to unlock.
-- shape: "Block" or "Sphere" (spheres use a SpecialMesh so they can squash non-uniformly).
Config.Squishies = {
	{ id = "Butter", name = "Butter Block", color = Color3.fromRGB(255, 225, 120), size = Vector3.new(4, 1.4, 3), shape = "Block", value = 1, cost = 0 },
	{ id = "Mochi", name = "Strawberry Mochi", color = Color3.fromRGB(255, 182, 200), size = Vector3.new(3.6, 2, 3.6), shape = "Sphere", value = 3, cost = 100 },
	{ id = "Jelly", name = "Lime Jelly", color = Color3.fromRGB(150, 235, 140), size = Vector3.new(3.8, 1.8, 3.8), shape = "Block", value = 8, cost = 600, material = "Glass", transparency = 0.2 },
	{ id = "Marshmallow", name = "Toasty Marshmallow", color = Color3.fromRGB(255, 240, 225), size = Vector3.new(3.4, 2.4, 3.4), shape = "Block", value = 20, cost = 3500 },
	{ id = "Cloud", name = "Cotton Cloud", color = Color3.fromRGB(190, 220, 255), size = Vector3.new(4.4, 2, 4.4), shape = "Sphere", value = 60, cost = 20000 },
	{ id = "Galaxy", name = "Galaxy Goo", color = Color3.fromRGB(150, 110, 255), size = Vector3.new(4, 2, 4), shape = "Sphere", value = 200, cost = 150000, material = "Neon" },
}

function Config.GetSquishy(id)
	for _, def in ipairs(Config.Squishies) do
		if def.id == id then
			return def
		end
	end
	return nil
end

-- Upgrade formulas -----------------------------------------------------------

function Config.Capacity(level)
	return 8 + level * 4
end

function Config.Cooldown(level) -- seconds between manual drops
	return math.max(0.08, 0.5 * 0.88 ^ level)
end

function Config.AutoRate(level) -- automatic drops per second
	return level * 0.5
end

function Config.ValueMult(level, rebirths)
	return (1 + 0.25 * level) * (1 + 0.5 * rebirths)
end

function Config.Payout(stackValue, height, mult)
	-- taller stacks are worth more: +10% per squishy in the stack
	return math.floor(stackValue * (1 + 0.1 * height) * mult)
end

function Config.RebirthCost(rebirths)
	return 50000 * 4 ^ rebirths
end

Config.UpgradeOrder = { "Capacity", "Speed", "Value", "Auto", "AutoSquish" }

Config.Upgrades = {
	Capacity = {
		name = "Taller Stack",
		baseCost = 15,
		growth = 1.5,
		maxLevel = 40,
		describe = function(l)
			return string.format("Max stack %d -> %d", Config.Capacity(l), Config.Capacity(l + 1))
		end,
	},
	Speed = {
		name = "Quick Hands",
		baseCost = 25,
		growth = 1.6,
		maxLevel = 20,
		describe = function(l)
			return string.format("Drop delay %.2fs -> %.2fs", Config.Cooldown(l), Config.Cooldown(l + 1))
		end,
	},
	Value = {
		name = "Extra Squishy",
		baseCost = 50,
		growth = 1.7,
		maxLevel = 50,
		describe = function(l)
			return string.format("Value x%.2f -> x%.2f", 1 + 0.25 * l, 1 + 0.25 * (l + 1))
		end,
	},
	Auto = {
		name = "Auto Dropper",
		baseCost = 200,
		growth = 1.8,
		maxLevel = 20,
		describe = function(l)
			return string.format("Auto %.1f/s -> %.1f/s", Config.AutoRate(l), Config.AutoRate(l + 1))
		end,
	},
	AutoSquish = {
		name = "Auto Squish",
		baseCost = 2500,
		growth = 1,
		maxLevel = 1,
		describe = function(_)
			return "Squishes your stack automatically when full"
		end,
	},
}

function Config.UpgradeCost(id, level)
	local def = Config.Upgrades[id]
	return math.floor(def.baseCost * def.growth ^ level)
end

-- Gamepasses -----------------------------------------------------------------
-- Create each pass on create.roblox.com (your experience > Monetization > Passes),
-- set its Robux price there, then paste its ID number here. id = 0 means "not set up yet".
Config.GamePassOrder = { "DoubleCoins", "VIP", "SpeedyHands", "AutoSquish" }
Config.GamePasses = {
	DoubleCoins = { name = "2x Coins", desc = "Double every squish payout", id = 0, color = Color3.fromRGB(255, 214, 102) },
	VIP = { name = "VIP", desc = "+50% coins and a golden name sign", id = 0, color = Color3.fromRGB(255, 190, 80) },
	SpeedyHands = { name = "Speedy Hands", desc = "Drop squishies twice as fast", id = 0, color = Color3.fromRGB(140, 200, 255) },
	AutoSquish = { name = "Auto Squish", desc = "Squish automatically when your stack is full", id = 0, color = Color3.fromRGB(255, 150, 190) },
}

function Config.PassMult(passes)
	local m = 1
	if passes.DoubleCoins then
		m *= 2
	end
	if passes.VIP then
		m *= 1.5
	end
	return m
end

-- Sounds ---------------------------------------------------------------------
-- Paste asset ids from the Creator Store (Toolbox > Audio, search "squish", "slime",
-- "pop", "bubble"). Format: "rbxassetid://123456789". Empty = silent.
Config.Sounds = {
	Drop = "", -- plays when a squishy lands
	Squish = "", -- plays when a stack is squished/sold
	Buy = "", -- plays on purchases
	Click = "", -- UI button press
}

-- Number formatting: 1234 -> "1.2K"
local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx" }
function Config.Format(n)
	n = math.floor(n)
	if n < 1000 then
		return tostring(n)
	end
	local i = 1
	local v = n
	while v >= 1000 and i < #SUFFIXES do
		v = v / 1000
		i += 1
	end
	return string.format("%.1f%s", v, SUFFIXES[i])
end

return Config

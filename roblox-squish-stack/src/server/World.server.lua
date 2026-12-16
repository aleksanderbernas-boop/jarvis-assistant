-- Squish Stack: world decoration (Script)
-- Place in: ServerScriptService > World
-- Builds the pastel "Dessert Meadow": sky and lighting, lollipop trees, gumdrop bushes,
-- floating clouds and a giant mascot squishy at spawn. Everything is generated from
-- primitive parts, so it needs no uploaded assets. Change THEME colors to restyle.

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local rng = Random.new(2026) -- fixed seed: same layout every server

local THEME = {
	candy = {
		Color3.fromRGB(255, 160, 200), -- pink
		Color3.fromRGB(170, 220, 255), -- sky blue
		Color3.fromRGB(255, 220, 130), -- butter
		Color3.fromRGB(190, 160, 255), -- lavender
		Color3.fromRGB(150, 235, 190), -- mint
		Color3.fromRGB(255, 190, 150), -- peach
	},
	stick = Color3.fromRGB(255, 250, 245),
	cloud = Color3.fromRGB(255, 250, 255),
	path = Color3.fromRGB(255, 232, 214),
}

local function pick()
	return THEME.candy[rng:NextInteger(1, #THEME.candy)]
end

local decor = Instance.new("Folder")
decor.Name = "Decor"
decor.Parent = workspace

local function part(props)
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

-- Sky & lighting ----------------------------------------------------------------
Lighting.ClockTime = 15
Lighting.Brightness = 2.5
Lighting.Ambient = Color3.fromRGB(150, 130, 160)
Lighting.OutdoorAmbient = Color3.fromRGB(190, 170, 200)
Lighting.EnvironmentDiffuseScale = 0.6
Lighting.EnvironmentSpecularScale = 0.4

local atmosphere = Instance.new("Atmosphere")
atmosphere.Density = 0.32
atmosphere.Offset = 0.15
atmosphere.Color = Color3.fromRGB(255, 205, 230) -- pink horizon haze
atmosphere.Decay = Color3.fromRGB(170, 150, 255) -- lavender distance
atmosphere.Glare = 0.4
atmosphere.Haze = 1.6
atmosphere.Parent = Lighting

local sky = Instance.new("Sky")
sky.SunAngularSize = 18
sky.MoonAngularSize = 9
sky.StarCount = 3000
sky.Parent = Lighting

local bloom = Instance.new("BloomEffect")
bloom.Intensity = 0.35
bloom.Size = 28
bloom.Threshold = 1.6
bloom.Parent = Lighting

local grade = Instance.new("ColorCorrectionEffect")
grade.Saturation = 0.15
grade.Contrast = 0.05
grade.TintColor = Color3.fromRGB(255, 246, 250)
grade.Parent = Lighting

local clouds = Instance.new("Clouds")
clouds.Cover = 0.55
clouds.Density = 0.6
clouds.Color = Color3.fromRGB(255, 235, 245)
clouds.Parent = workspace.Terrain

-- Keep decor away from the spawn pad and the strip of player plots (z 40..80).
local function isFree(x, z)
	if math.abs(x) < 26 and math.abs(z) < 26 then
		return false
	end
	if z > 30 and z < 92 and x > -30 then
		return false
	end
	return true
end

local function randomSpot(minR, maxR)
	for _ = 1, 50 do
		local x = rng:NextNumber(-maxR, maxR)
		local z = rng:NextNumber(-maxR, maxR)
		if math.abs(x) > minR or math.abs(z) > minR then
			if isFree(x, z) then
				return x, z
			end
		end
	end
	return nil
end

-- Lollipop trees -----------------------------------------------------------------
local function lollipop(x, z)
	local height = rng:NextNumber(10, 18)
	local model = Instance.new("Model")
	model.Name = "Lollipop"
	part({
		Name = "Stick",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, 1, 1),
		CFrame = CFrame.new(x, height / 2, z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = THEME.stick,
		Parent = model,
	})
	local d = rng:NextNumber(6, 9)
	local color = pick()
	part({
		Name = "Candy",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(d, d, d),
		Position = Vector3.new(x, height + d / 2 - 0.5, z),
		Color = color,
		Parent = model,
	})
	-- a lighter swirl band around the middle
	part({
		Name = "Swirl",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(d * 0.25, d * 1.02, d * 1.02),
		CFrame = CFrame.new(x, height + d / 2 - 0.5, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi), math.rad(90)),
		Color = color:Lerp(Color3.new(1, 1, 1), 0.6),
		CanCollide = false,
		Parent = model,
	})
	model.Parent = decor
end

-- Gumdrop bushes -------------------------------------------------------------------
local function gumdrops(x, z)
	for _ = 1, rng:NextInteger(2, 4) do
		local d = rng:NextNumber(3, 6)
		part({
			Name = "Gumdrop",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(d, d, d),
			Position = Vector3.new(x + rng:NextNumber(-3, 3), d * 0.25, z + rng:NextNumber(-3, 3)),
			Color = pick(),
			Material = Enum.Material.Glass,
			Transparency = 0.15,
			Parent = decor,
		})
	end
end

-- Floating clouds (gently bob up and down) -----------------------------------------
local function cloud(x, y, z)
	local model = Instance.new("Model")
	model.Name = "Cloud"
	local puffs = {}
	for i = 1, rng:NextInteger(4, 7) do
		local d = rng:NextNumber(8, 15)
		local p = part({
			Name = "Puff" .. i,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(d, d, d),
			Position = Vector3.new(x + rng:NextNumber(-12, 12), y + rng:NextNumber(-2, 3), z + rng:NextNumber(-6, 6)),
			Color = THEME.cloud,
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		table.insert(puffs, p)
	end
	model.Parent = decor
	local rise = rng:NextNumber(2, 4)
	local info = TweenInfo.new(rng:NextNumber(4, 7), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	for _, p in ipairs(puffs) do
		TweenService:Create(p, info, { Position = p.Position + Vector3.new(0, rise, 0) }):Play()
	end
end

-- Giant mascot squishy at spawn ------------------------------------------------------
local function mascot()
	local base = Vector3.new(0, 0, -22)
	local body = part({
		Name = "MascotSquishy",
		Size = Vector3.new(16, 10, 12),
		Position = base + Vector3.new(0, 5, 0),
		Color = Color3.fromRGB(255, 225, 120),
		Parent = decor,
	})
	local face = Instance.new("SurfaceGui")
	face.Face = Enum.NormalId.Back -- faces the spawn pad (toward +Z)
	face.PixelsPerStud = 40
	face.Parent = body
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(80, 50, 60)
	text.Text = "^ w ^"
	text.Parent = face
	-- slow breathing squash so the mascot feels alive
	local info = TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	TweenService:Create(body, info, {
		Size = Vector3.new(17.2, 9, 12.8),
		Position = base + Vector3.new(0, 4.5, 0),
	}):Play()

	-- welcome sign
	local sign = part({
		Name = "TitleSign",
		Size = Vector3.new(30, 7, 1),
		Position = base + Vector3.new(0, 17, 0),
		Color = Color3.fromRGB(255, 160, 200),
		Parent = decor,
	})
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.PixelsPerStud = 30
	gui.Parent = sign
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 1)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextStrokeTransparency = 0.4
	title.Text = "SQUISH STACK"
	title.Parent = gui
end

-- Path from spawn to the plots ------------------------------------------------------
local function path()
	part({
		Name = "Path",
		Size = Vector3.new(8, 0.2, 40),
		Position = Vector3.new(0, 0.1, 28),
		Color = THEME.path,
		CanCollide = false,
		Parent = decor,
	})
	part({
		Name = "PlotWalk",
		Size = Vector3.new(400, 0.2, 6),
		Position = Vector3.new(180, 0.1, 44),
		Color = THEME.path,
		CanCollide = false,
		Parent = decor,
	})
end

-- Build ------------------------------------------------------------------------------
mascot()
path()
for _ = 1, 45 do
	local x, z = randomSpot(30, 240)
	if x then
		lollipop(x, z)
	end
end
for _ = 1, 60 do
	local x, z = randomSpot(20, 240)
	if x then
		gumdrops(x, z)
	end
end
for _ = 1, 14 do
	cloud(rng:NextNumber(-220, 220), rng:NextNumber(70, 110), rng:NextNumber(-220, 220))
end

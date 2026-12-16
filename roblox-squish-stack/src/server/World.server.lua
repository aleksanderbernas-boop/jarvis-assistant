-- Squish Stack: world animation (Script)
-- Place in: ServerScriptService > World
-- The Dessert Meadow decorations and sky are saved in the place itself (Workspace > Decor,
-- Lighting), so you can see and edit them in Studio. This script only adds the things that
-- have to happen while the game runs: drifting sky clouds, bobbing cloud puffs and the
-- mascot's breathing squash.

local TweenService = game:GetService("TweenService")

local clouds = Instance.new("Clouds")
clouds.Cover = 0.55
clouds.Density = 0.6
clouds.Color = Color3.fromRGB(255, 235, 245)
clouds.Parent = workspace.Terrain

local decor = workspace:WaitForChild("Decor")
local rng = Random.new()

-- Floating clouds bob gently up and down.
local cloudFolder = decor:FindFirstChild("Clouds")
if cloudFolder then
	for _, cloud in ipairs(cloudFolder:GetChildren()) do
		local rise = rng:NextNumber(2, 4)
		local info = TweenInfo.new(rng:NextNumber(4, 7), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		for _, puff in ipairs(cloud:GetChildren()) do
			if puff:IsA("BasePart") then
				TweenService:Create(puff, info, { Position = puff.Position + Vector3.new(0, rise, 0) }):Play()
			end
		end
	end
end

-- The mascot slowly squashes and stretches, like it's breathing.
local mascot = decor:FindFirstChild("MascotSquishy")
if mascot then
	local size = mascot.Size
	local pos = mascot.Position
	local squash = Vector3.new(size.X * 1.07, size.Y * 0.9, size.Z * 1.07)
	TweenService:Create(mascot, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		Size = squash,
		Position = pos - Vector3.new(0, (size.Y - squash.Y) / 2, 0),
	}):Play()
end

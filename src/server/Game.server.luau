-- Goal: find the fish hidden in the maze and put them in the food bowl in the middle.
-- Fish and bowl are placeholders: put your own models named "Fish" and "FoodBowl" in ServerStorage to replace them.
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local GRID_N, PITCH = 16, 12 -- maze cells per side, studs per cell
local ORIGIN = -GRID_N * PITCH / 2
local FISH_NEEDED = 4
local MIN_CELLS_APART = 4 -- fish are spread out
local CENTER = GRID_N // 2 -- the bowl sits in cell (CENTER, CENTER)

local function cellPos(c: number, r: number, y: number): Vector3
	return Vector3.new(ORIGIN + PITCH * (c + 0.5), y, ORIGIN + PITCH * (r + 0.5))
end

local function anchorAll(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
		end
	end
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = a, b
	w.Parent = a
end

local function placeholderFish(): Model
	local m = Instance.new("Model")
	m.Name = "Fish"
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(0.7, 1, 2)
	body.Color = Color3.fromRGB(90, 200, 255)
	body.Material = Enum.Material.Neon
	body.Parent = m
	local tail = Instance.new("WedgePart")
	tail.Name = "Tail"
	tail.Size = Vector3.new(0.2, 1.1, 0.9)
	tail.Color = body.Color
	tail.Material = Enum.Material.Neon
	tail.CFrame = body.CFrame * CFrame.new(0, 0, 1.4) * CFrame.Angles(0, math.pi / 2, 0)
	tail.Parent = m
	weld(body, tail)
	local light = Instance.new("PointLight") -- so it can be spotted in the dark
	light.Color = body.Color
	light.Range = 12
	light.Brightness = 1.5
	light.Parent = body
	m.PrimaryPart = body
	return m
end

local function placeholderBowl(): Model
	local m = Instance.new("Model")
	m.Name = "FoodBowl"
	local base = Instance.new("Part")
	base.Name = "Bowl"
	base.Shape = Enum.PartType.Cylinder
	base.Size = Vector3.new(1, 4, 4) -- cylinder axis is X; rotated upright below
	base.Color = Color3.fromRGB(200, 60, 60)
	base.Material = Enum.Material.SmoothPlastic
	base.CFrame = CFrame.Angles(0, 0, math.pi / 2)
	base.Parent = m
	local food = Instance.new("Part")
	food.Name = "Food"
	food.Shape = Enum.PartType.Cylinder
	food.Size = Vector3.new(0.2, 3.2, 3.2)
	food.Color = Color3.fromRGB(255, 220, 120)
	food.Material = Enum.Material.Neon
	food.CFrame = base.CFrame * CFrame.new(0.55, 0, 0)
	food.Parent = m
	weld(base, food)
	local light = Instance.new("PointLight")
	light.Color = food.Color
	light.Range = 20
	light.Brightness = 1.5
	light.Parent = base
	m.PrimaryPart = base
	return m
end

local function build(templateName: string, fallback: () -> Model, pos: Vector3): Model
	local tpl = ServerStorage:FindFirstChild(templateName)
	local m = tpl and tpl:Clone() or fallback()
	anchorAll(m)
	m.Parent = workspace
	m:PivotTo(CFrame.new(pos))
	return m
end

local function promptFor(model: Model, action: string, object: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	return prompt
end

-- state shared by all players (co-op)
local delivered = 0
local carried: { [Player]: { Vector3 } } = {} -- fish a player holds, remembered by where they were found

workspace:SetAttribute("FishNeeded", FISH_NEEDED)
workspace:SetAttribute("FishDelivered", 0)
workspace:SetAttribute("CatGood", false)
workspace:SetAttribute("Status", "물고기를 찾아 가운데 그릇에 놓으세요")

local spawnFish

function spawnFish(home: Vector3)
	local fish = build("Fish", placeholderFish, home)
	promptFor(fish, "줍기", "물고기").Triggered:Connect(function(player)
		if workspace:GetAttribute("CatGood") then
			return
		end
		local list = carried[player]
		if not list then
			list = {}
			carried[player] = list
		end
		table.insert(list, home)
		player:SetAttribute("Fish", #list)
		fish:Destroy()
	end)
end

-- a player who dies or leaves drops what they carry back where it was found
local function dropFish(player: Player)
	local list = carried[player]
	carried[player] = nil
	player:SetAttribute("Fish", 0)
	if list then
		for _, home in list do
			spawnFish(home)
		end
	end
end

local function watch(player: Player)
	player:SetAttribute("Fish", 0)
	player.CharacterAdded:Connect(function(char)
		local hum = char:WaitForChild("Humanoid") :: Humanoid
		hum.Died:Connect(function()
			dropFish(player)
		end)
	end)
end
Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	watch(p)
end
Players.PlayerRemoving:Connect(dropFish)

-- the food bowl in the middle
local bowlPos = cellPos(CENTER, CENTER, 0.5)
local bowl = build("FoodBowl", placeholderBowl, bowlPos)
workspace:SetAttribute("BowlPosition", bowlPos)
promptFor(bowl, "물고기 놓기", "먹이 그릇").Triggered:Connect(function(player)
	local list = carried[player]
	if workspace:GetAttribute("CatGood") or not list or #list == 0 then
		return
	end
	delivered += #list
	carried[player] = nil
	player:SetAttribute("Fish", 0)
	workspace:SetAttribute("FishDelivered", delivered)
	if delivered >= FISH_NEEDED then
		workspace:SetAttribute("CatGood", true)
		workspace:SetAttribute("Status", "고양이가 착해졌어요! 탈출 성공!")
	end
end)

-- hide the fish in random cells, away from the middle and from each other
local cells = {}
for _ = 1, FISH_NEEDED do
	for _ = 1, 200 do
		local c, r = math.random(0, GRID_N - 1), math.random(0, GRID_N - 1)
		local ok = math.max(math.abs(c - CENTER), math.abs(r - CENTER)) >= 3
		for _, o in cells do
			if math.max(math.abs(c - o[1]), math.abs(r - o[2])) < MIN_CELLS_APART then
				ok = false
			end
		end
		if ok then
			table.insert(cells, { c, r })
			break
		end
	end
end
for _, cell in cells do
	spawnFish(cellPos(cell[1], cell[2], 1.5))
end

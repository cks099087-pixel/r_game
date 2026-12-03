local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local S, W, H = Config.S, Config.W, Config.H
local NX, NY = 2 * W + 1, 2 * H + 1

local Maze = {}

local function part(parent, name, size, pos, color)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.Position = pos
	p.Color = color
	p.Material = Enum.Material.Concrete
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- cell (cx, cy) is 1-based; returns world position at ~floor level
local function cellCenter(cx, cy)
	return Vector3.new((2 * cx - 1) * S + S / 2, 3, (2 * cy - 1) * S + S / 2)
end

-- recursive backtracker; grid[i][j] == true means wall block
local function carve()
	local grid = {}
	for i = 1, NX do
		grid[i] = {}
		for j = 1, NY do
			grid[i][j] = true
		end
	end
	local visited = { ["1,1"] = true }
	grid[2][2] = false
	local stack = { { 1, 1 } }
	local dirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
	while #stack > 0 do
		local c = stack[#stack]
		local opts = {}
		for _, d in dirs do
			local nx, ny = c[1] + d[1], c[2] + d[2]
			if nx >= 1 and nx <= W and ny >= 1 and ny <= H and not visited[nx .. "," .. ny] then
				table.insert(opts, { nx, ny, d })
			end
		end
		if #opts == 0 then
			table.remove(stack)
		else
			local o = opts[math.random(#opts)]
			visited[o[1] .. "," .. o[2]] = true
			grid[2 * o[1]][2 * o[2]] = false
			grid[2 * c[1] + o[3][1]][2 * c[2] + o[3][2]] = false
			table.insert(stack, { o[1], o[2] })
		end
	end
	return grid
end

function Maze.build()
	local folder = Instance.new("Folder")
	folder.Name = "Maze"
	local grid = carve()

	local dark = Color3.fromRGB(40, 40, 44)
	local totalX, totalZ = NX * S, NY * S
	part(folder, "Floor", Vector3.new(totalX, 1, totalZ), Vector3.new(totalX / 2, -0.5, totalZ / 2), dark)
	part(
		folder,
		"Ceiling",
		Vector3.new(totalX, 1, totalZ),
		Vector3.new(totalX / 2, Config.WALL_H + 0.5, totalZ / 2),
		dark
	)
	for i = 1, NX do
		for j = 1, NY do
			if grid[i][j] then
				part(
					folder,
					"Wall",
					Vector3.new(S, Config.WALL_H, S),
					Vector3.new((i - 1) * S + S / 2, Config.WALL_H / 2, (j - 1) * S + S / 2),
					Color3.fromRGB(70, 65, 60)
				)
			end
		end
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.Position = cellCenter(1, 1) - Vector3.new(0, 2.5, 0)
	spawn.Color = Color3.fromRGB(60, 90, 60)
	spawn.Parent = folder

	local exit = part(
		folder,
		"Exit",
		Vector3.new(S - 2, 1, S - 2),
		cellCenter(W, H) - Vector3.new(0, 2.5, 0),
		Color3.fromRGB(180, 30, 30)
	)
	exit.Material = Enum.Material.Neon

	-- keys in random cells, never start or exit cell
	local cells = {}
	for cx = 1, W do
		for cy = 1, H do
			if not (cx == 1 and cy == 1) and not (cx == W and cy == H) then
				table.insert(cells, { cx, cy })
			end
		end
	end
	local keys = {}
	for n = 1, Config.KEYS do
		local c = table.remove(cells, math.random(#cells))
		local k = part(folder, "Key" .. n, Vector3.new(1, 2, 0.4), cellCenter(c[1], c[2]), Color3.fromRGB(255, 210, 0))
		k.Material = Enum.Material.Neon
		k.CanCollide = false
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "열쇠 줍기"
		prompt.HoldDuration = 0.5
		prompt.Parent = k
		table.insert(keys, k)
	end

	folder.Parent = workspace
	return { folder = folder, spawn = spawn, exit = exit, keys = keys, W = W, H = H, cellCenter = cellCenter }
end

return Maze

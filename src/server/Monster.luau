local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Monster = {}
local current: Model? = nil
local token = 0

-- To swap the model: put a Model named "MonsterModel" in ServerStorage.
-- It needs a Humanoid and a HumanoidRootPart (or PrimaryPart). Nothing else changes.
local function makeModel(): Model
	local template = ServerStorage:FindFirstChild("MonsterModel")
	if template then
		return template:Clone()
	end
	local m = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(1, 7, 1)
	root.Color = Color3.fromRGB(160, 0, 0)
	root.Material = Enum.Material.Neon
	root.Parent = m
	local hum = Instance.new("Humanoid")
	hum.HipHeight = 0
	hum.Parent = m
	m.PrimaryPart = root
	return m
end

local function canSee(from: Vector3, to: Vector3, char: Model, monster: Model): boolean
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { monster }
	local hit = workspace:Raycast(from, to - from, params)
	return hit == nil or hit.Instance:IsDescendantOf(char)
end

function Monster.spawn(maze)
	token += 1
	local my = token
	if current then
		current:Destroy()
	end

	local m = makeModel()
	m.Name = "Monster"
	local hum = m:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = (m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")) :: BasePart
	m:PivotTo(CFrame.new(maze.cellCenter(math.ceil(maze.W / 2), math.ceil(maze.H / 2)) + Vector3.new(0, 4, 0)))
	m.Parent = workspace
	root:SetNetworkOwner(nil)
	current = m

	task.spawn(function()
		local patrol: Vector3? = nil
		while my == token and m.Parent do
			local pos = root.Position
			local goal: Vector3? = nil
			local chasing = false
			local best = Config.SIGHT

			for _, p in Players:GetPlayers() do
				local c = p.Character
				local h = c and c:FindFirstChildOfClass("Humanoid")
				local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
				if c and h and r and h.Health > 0 then
					local d = (r.Position - pos).Magnitude
					if d <= Config.KILL_DIST then
						h.Health = 0
					elseif d < best and canSee(pos, r.Position, c, m) then
						best = d
						goal = r.Position
						chasing = true
					end
				end
			end

			if chasing then
				hum.WalkSpeed = Config.CHASE_SPEED
				patrol = nil
			else
				hum.WalkSpeed = Config.PATROL_SPEED
				if not patrol or (Vector3.new(patrol.X, pos.Y, patrol.Z) - pos).Magnitude < 5 then
					patrol = maze.cellCenter(math.random(maze.W), math.random(maze.H))
				end
				goal = patrol
			end

			local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 7, AgentCanJump = false })
			local ok = pcall(function()
				path:ComputeAsync(pos, goal :: Vector3)
			end)
			if ok and path.Status == Enum.PathStatus.Success then
				local wps = path:GetWaypoints()
				local wp = wps[2] or wps[1]
				hum:MoveTo(wp.Position)
			else
				patrol = nil
			end
			task.wait(0.25)
		end
	end)
end

return Monster

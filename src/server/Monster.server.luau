local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local RunService = game:GetService("RunService")

local CatRig = require(script.Parent.CatRig)

local GRID_N, PITCH = 16, 12 -- maze cells per side, studs per cell
local ORIGIN = -GRID_N * PITCH / 2
local PATROL_SPEED, CHASE_SPEED = 8, 15 -- players walk at 16
local SIGHT, KILL_DIST = 70, 5
local SPAWN = Vector3.new(-6, 0.05, -90)
local TRANSFORM_TIME, SHRINK_TIME = 1.7, 1.2 -- seconds, cat -> monster and back
local FREEZE_WHILE_TRANSFORM = true -- stand still until the transformation ends

-- The cat is built at runtime; it replaces any "Monster" model left in Workspace.
local old = workspace:FindFirstChild("Monster")
if old then
	old:Destroy()
end
local rig = CatRig.build(CFrame.new(SPAWN))
local monster = rig.model
monster.Parent = workspace
local hum = monster:FindFirstChildOfClass("Humanoid") :: Humanoid
local root = rig.root :: BasePart
root:SetNetworkOwner(nil)

-- transform progress: 0 = cat, 1 = monster; and the walk cycle (diagonal leg pairs, tail wag)
local progress = 0
local chasing = false
local phase = 0
RunService.Heartbeat:Connect(function(dt)
	local step = chasing and dt / TRANSFORM_TIME or -dt / SHRINK_TIME
	progress = math.clamp(progress + step, 0, 1)

	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	phase += dt * speed * 2.2 -- fast, short steps
	local amp = math.clamp(speed / 6, 0, 1) -- full swing while walking, none when standing
	local swing = math.sin(phase) * 0.7 * amp
	local wag1 = math.sin(phase * 0.5) * 0.3 * amp
	local wag2 = math.sin(phase * 0.5 - 0.8) * 0.3 * amp
	CatRig.apply(rig, progress, {
		FrontLeftLeg = swing,
		BackRightLeg = swing,
		FrontRightLeg = -swing,
		BackLeftLeg = -swing,
	}, { Tail1 = wag1, Tail2 = wag2 })
end)

local rayParams = RaycastParams.new()
rayParams.FilterDescendantsInstances = { monster }

local function canSee(target: BasePart, char: Model): boolean
	local hit = workspace:Raycast(root.Position, target.Position - root.Position, rayParams)
	return hit == nil or hit.Instance:IsDescendantOf(char)
end

local function randomCell(): Vector3
	local c, r = math.random(0, GRID_N - 1), math.random(0, GRID_N - 1)
	return Vector3.new(ORIGIN + PITCH * (c + 0.5), root.Position.Y, ORIGIN + PITCH * (r + 0.5))
end

local function flatDist(a: Vector3, b: Vector3): number
	return (Vector3.new(a.X, 0, a.Z) - Vector3.new(b.X, 0, b.Z)).Magnitude
end

local lastSeen: Vector3? = nil
local patrol: Vector3? = nil

while monster.Parent and hum.Health > 0 do
	local pos = root.Position
	local target: Vector3? = nil
	local best = SIGHT

	for _, p in Players:GetPlayers() do
		local c = p.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if c and h and r and h.Health > 0 then
			local d = (r.Position - pos).Magnitude
			if d <= KILL_DIST then
				h.Health = 0
			elseif d < best and canSee(r, c) then
				best = d
				target = r.Position
			end
		end
	end

	local goal: Vector3
	if target then
		lastSeen = target
		goal = target
		hum.WalkSpeed = CHASE_SPEED
	elseif lastSeen then
		goal = lastSeen
		hum.WalkSpeed = CHASE_SPEED
		if flatDist(lastSeen, pos) < 4 then
			lastSeen = nil
		end
	else
		hum.WalkSpeed = PATROL_SPEED
		if not patrol or flatDist(patrol, pos) < 4 then
			patrol = randomCell()
		end
		goal = patrol
	end
	chasing = target ~= nil or lastSeen ~= nil
	if FREEZE_WHILE_TRANSFORM and chasing and progress < 1 then
		hum.WalkSpeed = 0
	end

	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 3, AgentCanJump = false })
	local ok = pcall(function()
		path:ComputeAsync(pos, goal)
	end)
	if ok and path.Status == Enum.PathStatus.Success then
		local wps = path:GetWaypoints()
		hum:MoveTo((wps[2] or wps[1]).Position)
	else
		patrol = nil
		if target then
			hum:MoveTo(goal) -- no path found: walk straight at the player
		end
	end

	task.wait(0.25)
end

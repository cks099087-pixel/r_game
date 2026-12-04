local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local RunService = game:GetService("RunService")

local CatRig = require(script.Parent.CatRig)

local GRID_N, PITCH = 16, 12 -- maze cells per side, studs per cell
local ORIGIN = -GRID_N * PITCH / 2
local PATROL_SPEED, CHASE_SPEED = 8, 30 -- players walk at 16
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
-- Run cycle: four whole-body poses (radians per joint), shown one after another.
-- swing = leg rotation, wag = tail sideways rotation. Edit the numbers to change a pose.
local POSES = {
	{ -- 1: front-left and back-right legs forward
		swing = { FrontLeftLeg = 0.7, BackRightLeg = 0.7, FrontRightLeg = -0.7, BackLeftLeg = -0.7 },
		wag = { Tail1 = 0.3, Tail2 = 0.2 },
	},
	{ -- 2: legs passing under the body
		swing = {},
		wag = {},
	},
	{ -- 3: front-right and back-left legs forward
		swing = { FrontLeftLeg = -0.7, BackRightLeg = -0.7, FrontRightLeg = 0.7, BackLeftLeg = 0.7 },
		wag = { Tail1 = -0.3, Tail2 = -0.2 },
	},
	{ -- 4: legs passing under the body
		swing = {},
		wag = {},
	},
}
local POSES_PER_STUD = 0.35 -- pose changes per second = walking speed * this
local phase = 0
local currentPose = 0 -- 0 = standing still
RunService.Heartbeat:Connect(function(dt)
	local before = progress
	local step = chasing and dt / TRANSFORM_TIME or -dt / SHRINK_TIME
	progress = math.clamp(progress + step, 0, 1)

	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local pose = 0
	if speed > 2 then
		phase += dt * speed * POSES_PER_STUD
		pose = math.floor(phase) % #POSES + 1
	end
	-- joints are only sent to clients when the pose (or the transformation) changes
	if pose == currentPose and progress == before then
		return
	end
	currentPose = pose
	local p = POSES[pose]
	CatRig.apply(rig, progress, p and p.swing, p and p.wag)
end)

local rayParams = RaycastParams.new()
rayParams.FilterDescendantsInstances = { monster }

local function canSee(target: BasePart, char: Model): boolean
	-- aim at the player's body at height 4 (their middle, not their feet)
	local aim = Vector3.new(target.Position.X, 4, target.Position.Z)
	local hit = workspace:Raycast(root.Position, aim - root.Position, rayParams)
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
local waypoints: { PathWaypoint }? = nil
local wpIndex = 2
local pathTime, pathGoal = 0, nil :: Vector3?

while monster.Parent and hum.Health > 0 do
	local pos = root.Position
	local target: Vector3? = nil
	local best = SIGHT
	-- all fish delivered: the cat is friendly, harmless, and goes to sit by the bowl
	local good = workspace:GetAttribute("CatGood") == true

	for _, p in Players:GetPlayers() do
		local c = p.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not good and c and h and r and h.Health > 0 then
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
	if good then
		lastSeen = nil
		hum.WalkSpeed = PATROL_SPEED
		goal = workspace:GetAttribute("BowlPosition") or pos
	elseif target then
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

	if good and flatDist(goal, pos) < 5 then
		hum:MoveTo(pos) -- arrived at the bowl
		task.wait(0.1)
		continue
	end

	-- Plan the route only twice a second (or when the goal moved), but steer along it every tick,
	-- so the cat never stops at a waypoint waiting for the next plan.
	if os.clock() - pathTime > 0.5 or not pathGoal or flatDist(goal, pathGoal) > 6 then
		pathTime = os.clock()
		pathGoal = goal
		local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 3, AgentCanJump = false })
		local ok = pcall(function()
			path:ComputeAsync(pos, goal)
		end)
		if ok and path.Status == Enum.PathStatus.Success then
			waypoints = path:GetWaypoints()
			wpIndex = 2
		else
			waypoints = nil
			patrol = nil
		end
	end
	if waypoints then
		while waypoints[wpIndex] and flatDist(waypoints[wpIndex].Position, pos) < 3 do
			wpIndex += 1
		end
		local nextWp = waypoints[wpIndex] or waypoints[#waypoints]
		hum:MoveTo(nextWp.Position)
	elseif target then
		hum:MoveTo(goal) -- no path found: walk straight at the player
	end

	task.wait(0.1)
end

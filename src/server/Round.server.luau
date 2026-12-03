local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Maze = require(script.Parent.Maze)
local Monster = require(script.Parent.Monster)

Players.RespawnTime = 3
Lighting.Brightness = 0
Lighting.ClockTime = 0
Lighting.Ambient = Color3.fromRGB(8, 8, 10)
Lighting.OutdoorAmbient = Color3.fromRGB(8, 8, 10)
Lighting.FogColor = Color3.new(0, 0, 0)
Lighting.FogStart = 10
Lighting.FogEnd = 90

-- safe room for players who escaped, far above the maze
local safeRoom = Instance.new("Part")
safeRoom.Name = "EscapeRoom"
safeRoom.Anchored = true
safeRoom.Size = Vector3.new(40, 2, 40)
safeRoom.Position = Vector3.new(-100, 200, 0)
safeRoom.Parent = workspace
local roomLight = Instance.new("PointLight")
roomLight.Range = 40
roomLight.Parent = safeRoom

local maze
local keysFound = 0
local escaped: { [Player]: boolean } = {}
local resetting = false

local function setStatus(text: string)
	workspace:SetAttribute("Status", text)
end

local startRound

local function checkAllEscaped()
	local all = Players:GetPlayers()
	if resetting or #all == 0 then
		return
	end
	for _, p in all do
		if not escaped[p] then
			return
		end
	end
	resetting = true
	setStatus("전원 탈출 성공!")
	task.delay(Config.RESET_DELAY, function()
		startRound()
		resetting = false
	end)
end

function startRound()
	if maze then
		maze.folder:Destroy()
	end
	local this = Maze.build()
	maze = this
	keysFound = 0
	table.clear(escaped)
	workspace:SetAttribute("KeysNeeded", Config.KEYS)
	workspace:SetAttribute("KeysFound", 0)
	setStatus("열쇠를 찾아라")

	for _, key in this.keys do
		(key :: BasePart):FindFirstChildOfClass("ProximityPrompt").Triggered:Connect(function()
			if maze ~= this or not key.Parent then
				return
			end
			key:Destroy()
			keysFound += 1
			workspace:SetAttribute("KeysFound", keysFound)
			if keysFound >= Config.KEYS then
				this.exit.Color = Color3.fromRGB(30, 200, 60)
				setStatus("출구가 열렸다!")
			end
		end)
	end

	this.exit.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if maze ~= this or not player or escaped[player] or keysFound < Config.KEYS then
			return
		end
		escaped[player] = true
		player.Character:PivotTo(CFrame.new(safeRoom.Position + Vector3.new(0, 4, 0)))
		checkAllEscaped()
	end)

	for _, p in Players:GetPlayers() do
		if p.Character then
			p.Character:PivotTo(this.spawn.CFrame + Vector3.new(0, 4, 0))
		end
	end
	Monster.spawn(this)
end

-- headlamp so the dark maze is playable
Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(char)
		local light = Instance.new("PointLight")
		light.Range = 28
		light.Brightness = 1.5
		light.Parent = char:WaitForChild("Head")
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	escaped[player] = nil
	task.defer(checkAllEscaped)
end)

startRound()

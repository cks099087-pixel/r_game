local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")

Players.RespawnTime = 3
Lighting.Brightness = 0
Lighting.ClockTime = 0
Lighting.Ambient = Color3.fromRGB(8, 8, 10)
Lighting.OutdoorAmbient = Color3.fromRGB(8, 8, 10)
Lighting.FogColor = Color3.new(0, 0, 0)
Lighting.FogStart = 10
Lighting.FogEnd = 90

-- headlamp so the dark world is playable
Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(char)
		local light = Instance.new("PointLight")
		light.Range = 28
		light.Brightness = 1.5
		light.Parent = char:WaitForChild("Head")
	end)
end)

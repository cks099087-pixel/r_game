local Players = game:GetService("Players")

local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.Size = UDim2.new(0, 420, 0, 50)
label.Position = UDim2.new(0.5, -210, 0, 10)
label.BackgroundTransparency = 1
label.TextColor3 = Color3.new(1, 1, 1)
label.TextStrokeTransparency = 0.3
label.TextScaled = true
label.Parent = gui

local function update()
	label.Text = string.format(
		"%s  |  열쇠 %d/%d",
		workspace:GetAttribute("Status") or "",
		workspace:GetAttribute("KeysFound") or 0,
		workspace:GetAttribute("KeysNeeded") or 0
	)
end

for _, name in { "Status", "KeysFound", "KeysNeeded" } do
	workspace:GetAttributeChangedSignal(name):Connect(update)
end
update()

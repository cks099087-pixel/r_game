local Players = game:GetService("Players")

local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.Size = UDim2.new(0, 520, 0, 50)
label.Position = UDim2.new(0.5, -260, 0, 10)
label.BackgroundTransparency = 1
label.TextColor3 = Color3.new(1, 1, 1)
label.TextStrokeTransparency = 0.3
label.TextScaled = true
label.Parent = gui

local function update()
	label.Text = string.format(
		"%s  |  물고기 %d/%d  |  들고 있음 %d",
		workspace:GetAttribute("Status") or "",
		workspace:GetAttribute("FishDelivered") or 0,
		workspace:GetAttribute("FishNeeded") or 0,
		player:GetAttribute("Fish") or 0
	)
end

for _, name in { "Status", "FishDelivered", "FishNeeded" } do
	workspace:GetAttributeChangedSignal(name):Connect(update)
end
player:GetAttributeChangedSignal("Fish"):Connect(update)
update()

-- Blocky cat that can morph into a tall monster.
-- Cat shape: "Mackerel Tabby Cat" by megaworld (CC BY 4.0), see CREDITS.md.
-- Morph poses and timing: taken from the "Why Creepers Fear Cats" mod (HorrorCatModel), used with its author's permission.
local CatRig = {}

local K = 0.6 * 0.361 -- studs per model pixel
local TEX = "rbxassetid://89878397218572"
local FUR = Color3.fromRGB(150, 120, 90)
local ROOT_SIZE = Vector3.new(1.1, 1.8, 2.9)
local ROOT_CENTER = Vector3.new(0, ROOT_SIZE.Y / 2 + 0.05, K)

local FACE = {
	N = Enum.NormalId.Front,
	S = Enum.NormalId.Back,
	E = Enum.NormalId.Right,
	W = Enum.NormalId.Left,
	U = Enum.NormalId.Top,
	D = Enum.NormalId.Bottom,
}

-- Poses are { x, y, z, rotX } in model pixels (y points down, like Minecraft models).
-- Boxes are { offsetX, offsetY, offsetZ, sizeX, sizeY, sizeZ } relative to the part pivot.
local UNITS = {
	{
		name = "Head",
		delay = 0,
		cat = { 0, 15, -9, 0 },
		mon = { 0, -6.4, -3, 0.2618 },
		cubes = {
			{ name = "Head", uv = { 0, 0 }, cat = { -2.5, -2, -3, 5, 4, 5 }, mon = { -2.5, -2, -3, 5, 4, 5 } },
			{ name = "Muzzle", uv = { 0, 24 }, cat = { -1.5, -0.01, -4, 3, 2, 2 }, mon = { -1.5, -0.01, -4, 3, 2, 2 } },
			{ name = "EarA", uv = { 0, 10 }, cat = { -2, -3, 0, 1, 1, 2 }, mon = { -2, -3, 0, 1, 1, 2 } },
			{ name = "EarB", uv = { 6, 10 }, cat = { 1, -3, 0, 1, 1, 2 }, mon = { 1, -3, 0, 1, 1, 2 } },
		},
	},
	{
		name = "Body",
		delay = 0.05,
		cat = { 0, 12, -10, 1.5708 },
		mon = { 0, -15, -2, 0.48 },
		cubes = {
			{ name = "Body", uv = { 20, 0 }, cat = { -2, 3, -8, 4, 16, 6 }, mon = { -2, 9.1691, -7.2225, 4, 17, 6 } },
		},
	},
	{
		name = "FrontRightLeg",
		delay = 0.15,
		cat = { -1.2, 14.1, -5, 0 },
		mon = { -2.6, -3.47, -1.135, -0.2618 },
		cubes = {
			{ name = "FrontRightLeg", uv = { 40, 0 }, cat = { -1, 0, 0, 2, 10, 2 }, mon = { -1, 0, 0, 2, 15, 2 } },
		},
	},
	{
		name = "FrontLeftLeg",
		delay = 0.15,
		cat = { 1.2, 14.1, -5, 0 },
		mon = { 2.6, -3.47, -1.135, -0.2618 },
		cubes = {
			{ name = "FrontLeftLeg", uv = { 40, 0 }, cat = { -1, 0, 0, 2, 10, 2 }, mon = { -1, 0, 0, 2, 15, 2 } },
		},
	},
	{
		name = "BackRightLeg",
		delay = 0.22,
		cat = { -1.1, 18, 5, 0 },
		mon = { -3.1, 9, 6, 0 },
		cubes = {
			{ name = "BackRightLeg", uv = { 8, 13 }, cat = { -1, 0, 1, 2, 6, 2 }, mon = { -1, 0, -1, 2, 15, 2 } },
		},
	},
	{
		name = "BackLeftLeg",
		delay = 0.22,
		cat = { 1.1, 18, 5, 0 },
		mon = { 3.1, 9, 6, 0 },
		cubes = { { name = "BackLeftLeg", uv = { 8, 13 }, cat = { -1, 0, 1, 2, 6, 2 }, mon = { -1, 0, -1, 2, 15, 2 } } },
	},
	{
		name = "Tail1",
		delay = 0.3,
		cat = { 0, 15, 8, 0.9 },
		mon = { 0, 6.5, 8, 2.0944 },
		cubes = {
			{ name = "Tail1", uv = { 0, 15 }, cat = { -0.5, 0, 0, 1, 8, 1 }, mon = { -0.5, -0.5, -0.866, 1, 8, 1 } },
		},
	},
	{
		name = "Tail2",
		parent = "Tail1", -- pose is relative to the parent
		delay = 0.3,
		cat = { 0, 7.81, -0.19, 0.8279 },
		mon = { 0, 7.3, -0.37, -0.3054 },
		cubes = { { name = "Tail2", uv = { 4, 15 }, cat = { -0.5, 0, 0, 1, 8, 1 }, mon = { -0.5, 0, -0.5, 1, 8, 1 } } },
	},
}

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function lerpList(a, b, f: number)
	local out = table.create(#a)
	for i = 1, #a do
		out[i] = a[i] + (b[i] - a[i]) * f
	end
	return out
end

-- Minecraft box-UV layout (u, v, width, height, depth) -> { x1, y1, x2, y2 } per face
local function boxUV(u: number, v: number, w: number, h: number, d: number)
	return {
		N = { u + d, v + d, u + d + w, v + d + h },
		E = { u, v + d, u + d, v + d + h },
		S = { u + 2 * d + w, v + d, u + 2 * d + 2 * w, v + d + h },
		W = { u + d + w, v + d, u + 2 * d + w, v + d + h },
		U = { u + d + w, v + d, u + d, v },
		D = { u + d + 2 * w, v, u + d + w, v + d },
	}
end

local function addFaces(part: Part, cube)
	local b = cube.cat
	for key, uv in boxUV(cube.uv[1], cube.uv[2], b[4], b[5], b[6]) do
		local gui = Instance.new("SurfaceGui")
		gui.Face = FACE[key]
		gui.LightInfluence = 1
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 50
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = TEX
		img.ResampleMode = Enum.ResamplerMode.Pixelated
		img.ImageRectOffset = Vector2.new(math.min(uv[1], uv[3]), math.min(uv[2], uv[4]))
		img.ImageRectSize = Vector2.new(math.abs(uv[3] - uv[1]), math.abs(uv[4] - uv[2]))
		if key == "U" then
			img.Rotation = 180
		end
		img.Parent = gui
		gui.Parent = part
	end
end

-- Builds the cat (morph 0) at `origin` (feet level). Returns a rig for CatRig.apply.
function CatRig.build(origin: CFrame)
	local model = Instance.new("Model")
	model.Name = "Monster"

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = ROOT_SIZE
	root.CFrame = origin * CFrame.new(ROOT_CENTER)
	root.Transparency = 1
	root.CanCollide = true
	root.Parent = model

	local rig = { model = model, root = root, units = {} }
	for _, unit in UNITS do
		local u = { def = unit, cubes = {} }
		for _, cube in unit.cubes do
			local part = Instance.new("Part")
			part.Name = cube.name
			part.Color = FUR
			part.Material = Enum.Material.SmoothPlastic
			part.CanCollide = false
			part.Massless = true
			part.TopSurface = Enum.SurfaceType.Smooth
			part.BottomSurface = Enum.SurfaceType.Smooth
			addFaces(part, cube)
			part.Parent = model

			local joint = Instance.new("Motor6D")
			joint.Name = cube.name
			joint.Part1 = part
			table.insert(u.cubes, { def = cube, part = part, joint = joint })
		end
		rig.units[unit.name] = u
	end
	for _, unit in UNITS do
		local u = rig.units[unit.name]
		local parent = unit.parent and rig.units[unit.parent].cubes[1].part or root
		for _, c in u.cubes do
			c.joint.Part0 = parent
			c.joint.Parent = parent
		end
	end

	local hum = Instance.new("Humanoid")
	hum.HipHeight = 0
	hum.Parent = model
	model.PrimaryPart = root

	CatRig.apply(rig, 0)
	return rig
end

-- progress: 0 = cat, 1 = monster. Parts morph one after another (see `delay`).
-- swingX / swingY: optional extra rotation (radians) per unit name, for walking.
function CatRig.apply(rig, progress: number, swingX: { [string]: number }?, swingY: { [string]: number }?)
	local centers = {} -- unit name -> first cube center in pixels (parent for children)
	for _, unit in UNITS do
		local u = rig.units[unit.name]
		local f = smooth((progress - unit.delay) / 0.7)
		local p = lerpList(unit.cat, unit.mon, f)
		-- Minecraft model space (y down, x mirrored) -> Roblox (y up)
		local rel = CFrame.new(-p[1], unit.parent and -p[2] or 24 - p[2], p[3])
			* CFrame.Angles(-p[4] + (swingX and swingX[unit.name] or 0), swingY and swingY[unit.name] or 0, 0)

		local c0
		if unit.parent then
			local cp = centers[unit.parent]
			c0 = CFrame.new(-cp * K) * CFrame.new(rel.Position * K) * rel.Rotation
		else
			c0 = CFrame.new(-ROOT_CENTER) * CFrame.new(rel.Position * K) * rel.Rotation
		end

		for i, c in u.cubes do
			local b = lerpList(c.def.cat, c.def.mon, f)
			local center = Vector3.new(-(b[1] + b[4] / 2), -(b[2] + b[5] / 2), b[3] + b[6] / 2)
			if i == 1 then
				centers[unit.name] = center
			end
			c.part.Size = Vector3.new(b[4], b[5], b[6]) * K
			c.joint.C0 = c0
			c.joint.C1 = CFrame.new(-center * K)
		end
	end
end

return CatRig

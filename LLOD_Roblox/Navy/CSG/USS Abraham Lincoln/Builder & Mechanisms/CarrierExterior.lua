-- CarrierExterior (ModuleScript, ServerScriptService)
-- Exterior and gun upgrade for the USS Abraham Lincoln built by CarrierBuilder.
--
--   local CarrierBuilder = require(game.ServerScriptService.CarrierBuilder)
--   local CarrierExterior = require(game.ServerScriptService.CarrierExterior)
--   local ship = CarrierBuilder.build(workspace)
--   CarrierExterior.build(ship, CarrierBuilder)
--
-- Run it right after CarrierBuilder.build(). It works wherever the ship is
-- standing (it reads the keel's position), and running it twice is safe: it
-- removes its own folder and the old parts it replaces every time.
--
-- What it does:
--   * GUNS: replaces the 3 Phalanx CIWS, 2 RAM and 2 Sea Sparrow mounts with
--     detailed versions. Same model names, places, tags and turret interface
--     (Base / Turntable / Cradle, Motor6D "Yaw" and "Pitch", BaseC0, Muzzle
--     attachments, every attribute), so a turret script works on both.
--     The Mk 95 illuminators and all radars are not touched.
--   * GUN PLATFORMS: open bracket gussets instead of the solid wedges, toe
--     boards, ready service lockers, a cable box and a phone box per platform.
--   * SAFETY NETS: framed deck-edge nets (pipe frame, hinge pipe, arms and a
--     rope mesh) in place of the flat net panels.
--   * BOW: hull number 72 on both bows (white with a black shadow), real
--     stockless anchors in recessed hawse pockets, with hawse pipe lips.
--   * BOAT BOOMS: one folded boom per side with its Jacob's ladder.
--
-- Not here: radars, flight deck markings and lines.
--
-- Graphics: small pieces get the same CarrierDetail / CarrierDetailFine tags
-- as the rest of the ship, so the HIGH / MEDIUM / LOW setting hides them.
-- With CarrierBuilder's "Mobile" preset the mesh and the small gun detail are
-- skipped at build time.
--
-- Axes (same as CarrierBuilder): bow = -Z, starboard = +X, waterline = Y 0.

local CollectionService = game:GetService("CollectionService")

local CarrierExterior = {}

local CONFIG = {
	guns = true,
	gunPlatforms = true,
	safetyNets = true,
	netMesh = true, -- the rope mesh inside the nets (about 1,500 thin parts)
	bowNumbers = true,
	anchors = true,
	boatBooms = true,
	detail = true, -- small gun / fitting detail (off with the Mobile preset)
}
CarrierExterior.CONFIG = CONFIG

-- the keel's CFrame when CarrierBuilder builds the ship at the origin
local KEEL_REST = CFrame.new(0, -32, 60)

local UP = Vector3.new(0, 1, 0)
local SIDES = { -1, 1 }

local COLOR = {
	haze = Color3.fromRGB(128, 134, 139),
	hazeDark = Color3.fromRGB(94, 99, 104),
	hazeLight = Color3.fromRGB(146, 152, 156),
	dark = Color3.fromRGB(36, 37, 40),
	gunmetal = Color3.fromRGB(58, 60, 64),
	black = Color3.fromRGB(16, 16, 18),
	white = Color3.fromRGB(238, 238, 234),
	radome = Color3.fromRGB(232, 232, 226),
	radomeShade = Color3.fromRGB(212, 213, 208),
	red = Color3.fromRGB(180, 30, 30),
	yellow = Color3.fromRGB(236, 190, 32),
	net = Color3.fromRGB(58, 62, 58),
	rope = Color3.fromRGB(150, 138, 104),
	chain = Color3.fromRGB(44, 44, 46),
	glass = Color3.fromRGB(40, 60, 70),
	brass = Color3.fromRGB(150, 112, 52),
}

local MAT = {
	paint = Enum.Material.Plaster,
	smooth = Enum.Material.Plaster,
	metal = Enum.Material.Metal,
	plate = Enum.Material.Concrete,
	fabric = Enum.Material.Fabric,
	glass = Enum.Material.Glass,
}

-- =============================================================
-- PART HELPERS (everything is built in ship coordinates, then moved
-- with the keel at the end)
-- =============================================================

local OUT -- { root, parts = {}, detail = bool }

local function make(parent, class, props)
	local part = Instance.new(class)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = MAT.paint
	part.Color = COLOR.haze
	for k, v in pairs(props) do
		part[k] = v
	end
	part.Parent = parent
	table.insert(OUT.parts, part)
	return part
end

-- solid: players stand on it / bump into it
local function solid(part)
	part.CanCollide = true
	part.CanQuery = true
	return part
end

local function box(parent, name, cf, size, color, mat)
	return make(parent, "Part", { Name = name, CFrame = cf, Size = size, Color = color or COLOR.haze, Material = mat or MAT.paint })
end

-- axis-aligned box from extents
local function block(parent, name, x0, x1, y0, y1, z0, z1, color, mat)
	if x1 < x0 then x0, x1 = x1, x0 end
	if y1 < y0 then y0, y1 = y1, y0 end
	if z1 < z0 then z0, z1 = z1, z0 end
	return box(parent, name, CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), Vector3.new(x1 - x0, y1 - y0, z1 - z0), color, mat)
end

local function frameAlongZ(mid, dir)
	local z = dir.Unit
	local ref = (math.abs(z.Y) > 0.99) and Vector3.new(1, 0, 0) or UP
	local x = ref:Cross(z).Unit
	return CFrame.fromMatrix(mid, x, z:Cross(x), z)
end

local function frameAlongX(mid, dir)
	local x = dir.Unit
	local ref = (math.abs(x.Y) > 0.99) and Vector3.new(0, 0, 1) or UP
	local z = x:Cross(ref).Unit
	return CFrame.fromMatrix(mid, x, z:Cross(x), z)
end

-- box from a to b
local function beam(parent, name, a, b, w, h, color, mat)
	local d = b - a
	if d.Magnitude < 0.02 then return nil end
	return box(parent, name, frameAlongZ((a + b) / 2, d), Vector3.new(w, h, d.Magnitude), color, mat)
end

-- cylinder from a to b
local function cyl(parent, name, a, b, dia, color, mat)
	local d = b - a
	if d.Magnitude < 0.02 then return nil end
	local p = box(parent, name, frameAlongX((a + b) / 2, d), Vector3.new(d.Magnitude, dia, dia), color, mat)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function wedge(parent, name, cf, size, color, mat)
	return make(parent, "WedgePart", { Name = name, CFrame = cf, Size = size, Color = color or COLOR.haze, Material = mat or MAT.paint })
end

-- flat text plate (SurfaceGui on the front face)
local function textPlate(parent, name, cf, w, h, text, textColor, bg, opts)
	opts = opts or {}
	local plate = box(parent, name, cf, Vector3.new(w, h, 0.1), bg or COLOR.white, MAT.smooth)
	plate.Transparency = bg and 0 or 1
	plate.CastShadow = false
	local ppsMax = 1000 / math.max(w, h)
	local pps = math.min(opts.pps or 40, ppsMax)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(math.floor(w * pps), math.floor(h * pps))
	gui.LightInfluence = 1
	gui.MaxDistance = opts.range or 250
	gui.Parent = plate
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = opts.font or Enum.Font.SourceSansBold
	label.TextColor3 = textColor or COLOR.black
	label.Parent = gui
	return plate
end

-- =============================================================
-- GUN MOUNTS (same interface as CarrierBuilder's weaponMount)
-- =============================================================
--   Base       fixed to the ship                    Attachment "YawPivot"
--   Turntable  turns on Motor6D "Yaw"   (in Base)   Attachment "PitchPivot"
--   Cradle     tilts on Motor6D "Pitch" (in Turntable), Attachments "Muzzle..."
-- Yaw.C0 = BaseC0 * CFrame.Angles(0, yaw, 0); Pitch.C0 = BaseC0 * CFrame.Angles(pitch, 0, 0)

local AXIS_Y = CFrame.Angles(0, 0, math.rad(90)) -- cylinder axis -> local Y
local AXIS_Z = CFrame.Angles(0, math.rad(90), 0) -- cylinder axis -> local Z

local function facingFrame(pos, facing)
	local z = -facing.Unit
	local x = UP:Cross(z).Unit
	return CFrame.fromMatrix(pos, x, UP, z)
end

local function weldTo(base, part)
	part.Anchored = false
	part:SetAttribute("Moving", true)
	local weld = Instance.new("Weld")
	weld.Name = "RideWeld"
	weld.Part0 = base
	weld.Part1 = part
	weld.C0 = base.CFrame:ToObjectSpace(part.CFrame)
	weld.Parent = part
end

local function weaponMount(parent, spec)
	local model = Instance.new("Model")
	model.Name = spec.name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local mount = facingFrame(spec.pos, spec.facing)
	local yawFrame = mount * CFrame.new(0, spec.yawHeight, 0)
	local pitchFrame = mount * CFrame.new(0, spec.pitchHeight, 0)
	local restPitch = math.rad(spec.restPitch or 0)
	local cradleFrame = pitchFrame * CFrame.Angles(restPitch, 0, 0)

	local W = { model = model }
	local base, turntable, cradle
	local muzzles = 0

	local function shape(frame, name, size, offset, color, kind, mat)
		local part = box(model, name, frame * offset, size, color or COLOR.haze, mat or MAT.paint)
		if kind == "cyl" then
			part.Shape = Enum.PartType.Cylinder
		elseif kind == "ball" then
			part.Shape = Enum.PartType.Ball
		elseif kind == "wedge" then
			part:Destroy()
			table.remove(OUT.parts)
			part = wedge(model, name, frame * offset, size, color or COLOR.haze, mat or MAT.paint)
		end
		return part
	end

	local function moving(part)
		part.Anchored = false
		part.CanCollide = false
		part.Massless = true
		part:SetAttribute("Moving", true)
		return part
	end

	-- detail = only on the full build (skipped on Mobile)
	function W.fixed(name, size, offset, color, kind, mat, detail)
		if detail and not OUT.detail then return nil end
		local part = shape(mount, base and name or "Base", size, offset, color, kind, mat)
		if not base then
			base = part
			solid(base)
		end
		return part
	end

	function W.yaw(name, size, offset, color, kind, mat, detail)
		if detail and not OUT.detail then return nil end
		local part = moving(shape(mount, turntable and name or "Turntable", size, offset, color, kind, mat))
		if turntable then
			weldTo(turntable, part)
		else
			turntable = part
		end
		return part
	end

	function W.pitch(name, size, offset, color, kind, mat, detail)
		if detail and not OUT.detail then return nil end
		local part = moving(shape(cradleFrame, cradle and name or "Cradle", size, offset, color, kind, mat))
		if cradle then
			weldTo(cradle, part)
		else
			cradle = part
		end
		return part
	end

	function W.muzzle(offset)
		muzzles = muzzles + 1
		local a = Instance.new("Attachment")
		a.Name = (muzzles == 1) and "Muzzle" or ("Muzzle" .. muzzles)
		a.CFrame = cradle.CFrame:ToObjectSpace(cradleFrame * CFrame.new(offset))
		a.Parent = cradle
		return a
	end

	-- red danger circle painted round the mount
	function W.dangerCircle(dia)
		W.fixed("DangerCircle", Vector3.new(0.04, dia, dia), CFrame.new(0, 0.02, 0) * AXIS_Y, COLOR.red, "cyl")
		W.fixed("DangerCircleInner", Vector3.new(0.05, dia - 0.8, dia - 0.8), CFrame.new(0, 0.03, 0) * AXIS_Y, COLOR.hazeDark, "cyl", MAT.plate)
	end

	function W.finish()
		local yaw = Instance.new("Motor6D")
		yaw.Name = "Yaw"
		yaw.Part0 = base
		yaw.Part1 = turntable
		local yawBase = base.CFrame:ToObjectSpace(yawFrame)
		yaw.C0 = yawBase
		yaw.C1 = turntable.CFrame:ToObjectSpace(yawFrame)
		yaw:SetAttribute("BaseC0", yawBase)
		yaw.Parent = base

		local pitch = Instance.new("Motor6D")
		pitch.Name = "Pitch"
		pitch.Part0 = turntable
		pitch.Part1 = cradle
		local pitchBase = turntable.CFrame:ToObjectSpace(pitchFrame)
		pitch.C0 = pitchBase * CFrame.Angles(restPitch, 0, 0)
		pitch.C1 = cradle.CFrame:ToObjectSpace(cradleFrame)
		pitch:SetAttribute("BaseC0", pitchBase)
		pitch.Parent = turntable

		local yawPivot = Instance.new("Attachment")
		yawPivot.Name = "YawPivot"
		yawPivot.CFrame = yawBase
		yawPivot.Parent = base

		local pitchPivot = Instance.new("Attachment")
		pitchPivot.Name = "PitchPivot"
		pitchPivot.CFrame = pitchBase
		pitchPivot.Parent = turntable

		model.PrimaryPart = base
		model:SetAttribute("WeaponType", spec.weaponType)
		model:SetAttribute("DisplayName", spec.displayName)
		model:SetAttribute("Facing", spec.facing)
		model:SetAttribute("MountPosition", spec.pos)
		model:SetAttribute("TrunnionHeight", spec.pitchHeight - spec.yawHeight)
		model:SetAttribute("YawMin", spec.yawMin or -110)
		model:SetAttribute("YawMax", spec.yawMax or 110)
		model:SetAttribute("PitchMin", spec.pitchMin or -10)
		model:SetAttribute("PitchMax", spec.pitchMax or 80)
		model:SetAttribute("YawSpeed", spec.yawSpeed or 60)
		model:SetAttribute("PitchSpeed", spec.pitchSpeed or 60)
		model:SetAttribute("RestYaw", 0)
		model:SetAttribute("RestPitch", spec.restPitch or 0)
		model:SetAttribute("Yaw", 0)
		model:SetAttribute("Pitch", spec.restPitch or 0)
		model:SetAttribute("OnTarget", false)
		model:SetAttribute("State", "Stowed")
		model:SetAttribute("Range", spec.range or 0)
		model:SetAttribute("FireRate", spec.fireRate or 0)
		model:SetAttribute("MuzzleVelocity", spec.muzzleVelocity or 0)
		model:SetAttribute("AmmoCapacity", spec.ammo or 0)
		model:SetAttribute("Ammo", spec.ammo or 0)
		model:SetAttribute("MuzzleCount", muzzles)
		model:SetAttribute("Upgraded", "CarrierExterior")
		model.Parent = parent
		CollectionService:AddTag(model, "CarrierWeapon")
		return model
	end

	return W
end

-- Shared lower half of the Phalanx-family mounts (CIWS and RAM use the same
-- base and training gear): square deck plinth with bolts, round base
-- pedestal, turntable with bearing ring, yoke arms with trunnion bearings.
local function phalanxLower(W, yawH, pitchH, armX)
	W.fixed("Base", Vector3.new(yawH - 0.15, 4.6, 4.6), CFrame.new(0, (yawH - 0.15) / 2, 0) * AXIS_Y, COLOR.hazeDark, "cyl")
	W.fixed("Plinth", Vector3.new(5.6, 0.45, 5.6), CFrame.new(0, 0.225, 0), COLOR.hazeDark, nil, MAT.plate)
	for k = 0, 11 do
		local a = math.rad(k * 30)
		W.fixed("PlinthBolt", Vector3.new(0.18, 0.22, 0.22), CFrame.new(math.cos(a) * 2.55, 0.5, math.sin(a) * 2.55) * AXIS_Y, COLOR.dark, "cyl", nil, true)
	end
	W.fixed("BaseRing", Vector3.new(0.25, 4.9, 4.9), CFrame.new(0, yawH - 0.3, 0) * AXIS_Y, COLOR.haze, "cyl", nil, true)
	-- access hatches on the pedestal, front and back, with handles
	for _, z in ipairs({ -2.32, 2.32 }) do
		W.fixed("BaseHatch", Vector3.new(1.7, 1.1, 0.08), CFrame.new(0, yawH * 0.45, z), COLOR.haze, nil, nil, true)
		W.fixed("BaseHatchHandle", Vector3.new(0.6, 0.1, 0.1), CFrame.new(0, yawH * 0.45 + 0.3, z * 1.025), COLOR.dark, nil, nil, true)
	end

	W.yaw("Turntable", Vector3.new(0.55, 4.4, 4.4), CFrame.new(0, yawH + 0.27, 0) * AXIS_Y, COLOR.haze, "cyl")
	W.yaw("BearingSeal", Vector3.new(0.12, 4.5, 4.5), CFrame.new(0, yawH + 0.02, 0) * AXIS_Y, COLOR.dark, "cyl", nil, true)
	W.yaw("Saddle", Vector3.new(2 * armX + 0.9, 0.5, 2.4), CFrame.new(0, yawH + 0.8, 0), COLOR.haze)
	local armH = pitchH - yawH - 0.55
	for _, s in ipairs(SIDES) do
		W.yaw("YokeArm", Vector3.new(0.55, armH, 2), CFrame.new(s * armX, yawH + 0.55 + armH / 2, 0), COLOR.haze)
		W.yaw("YokeArmRib", Vector3.new(0.2, armH * 0.8, 0.3), CFrame.new(s * (armX + 0.35), yawH + 0.55 + armH * 0.45, 0), COLOR.hazeDark, nil, nil, true)
		W.yaw("TrunnionBearing", Vector3.new(0.4, 1.3, 1.3), CFrame.new(s * (armX + 0.42), pitchH, 0), COLOR.hazeDark, "cyl")
		W.yaw("TrunnionCap", Vector3.new(0.12, 0.8, 0.8), CFrame.new(s * (armX + 0.68), pitchH, 0), COLOR.dark, "cyl", nil, true)
	end
end

-- ---------------------------------------------------------------- Phalanx
-- Mk 15 Phalanx Block 1B: base pedestal, training gear, and on the
-- elevating mass the "R2-D2" radome (search antenna in the top, tracking
-- antenna below), the 20 mm M61A1 gatling in its barrel shroud, the ammo
-- drum under the radome, the FLIR on the left and the electronics enclosure.
local function buildCIWS(parent, name, pos, facing)
	local yawH, pitchH = 1.6, 4.6
	local W = weaponMount(parent, {
		name = name, weaponType = "CIWS", displayName = "Mk 15 Phalanx CIWS",
		pos = pos, facing = facing, yawHeight = yawH, pitchHeight = pitchH, restPitch = 0,
		pitchMin = -20, pitchMax = 80, yawSpeed = 115, pitchSpeed = 115,
		range = 1500, fireRate = 4500, muzzleVelocity = 1800, ammo = 1550,
	})
	phalanxLower(W, yawH, pitchH, 1.75)
	-- electronics enclosure at the back of the turntable, with louvres
	W.yaw("ElectronicsEnclosure", Vector3.new(2.6, 1.9, 1.3), CFrame.new(0, yawH + 1.95, 1.75), COLOR.haze)
	W.yaw("EnclosureLid", Vector3.new(2.7, 0.15, 1.4), CFrame.new(0, yawH + 2.95, 1.75), COLOR.hazeDark)
	for k = -2, 2 do
		W.yaw("Louvre", Vector3.new(0.3, 1.2, 0.06), CFrame.new(k * 0.45, yawH + 1.95, 2.42), COLOR.dark, nil, nil, true)
	end
	W.yaw("CableLoop", Vector3.new(0.35, 1.4, 0.35), CFrame.new(-1.2, yawH + 1.4, 1.1), COLOR.black, nil, nil, true)

	-- elevating mass. Cradle = the gun body between the yoke arms.
	W.pitch("Cradle", Vector3.new(2.9, 1.5, 3.2), CFrame.new(0, 0, -0.1), COLOR.gunmetal)
	-- radome: lower drum, upper drum and the domed "hat" with the search antenna
	W.pitch("Radome", Vector3.new(2.5, 3.0, 3.0), CFrame.new(0, 2.0, 0.25) * AXIS_Y, COLOR.radome, "cyl", MAT.smooth)
	W.pitch("RadomeUpper", Vector3.new(1.0, 2.7, 2.7), CFrame.new(0, 3.7, 0.25) * AXIS_Y, COLOR.radome, "cyl", MAT.smooth)
	W.pitch("RadomeDome", Vector3.new(2.7, 2.7, 2.7), CFrame.new(0, 4.2, 0.25), COLOR.radome, "ball", MAT.smooth)
	W.pitch("SearchHat", Vector3.new(1.9, 0.75, 1.5), CFrame.new(0, 5.35, 0.05), COLOR.radome, nil, MAT.smooth)
	W.pitch("SearchHatFront", Vector3.new(1.9, 0.75, 0.6), CFrame.new(0, 5.35, -0.95) * CFrame.Angles(math.rad(-25), 0, 0), COLOR.radome, nil, MAT.smooth)
	W.pitch("RadomeSeam", Vector3.new(0.1, 3.08, 3.08), CFrame.new(0, 1.1, 0.25) * AXIS_Y, COLOR.radomeShade, "cyl", MAT.smooth, true)
	W.pitch("RadomeSeam", Vector3.new(0.1, 3.08, 3.08), CFrame.new(0, 3.2, 0.25) * AXIS_Y, COLOR.radomeShade, "cyl", MAT.smooth, true)
	W.pitch("RadomeBand", Vector3.new(0.35, 3.12, 3.12), CFrame.new(0, 0.62, 0.25) * AXIS_Y, COLOR.hazeDark, "cyl")
	-- gun: receiver, barrel shroud, six barrels, muzzle restrainer
	W.pitch("Receiver", Vector3.new(1.3, 1.25, 2.2), CFrame.new(0, -0.45, -1.5), COLOR.gunmetal)
	W.pitch("BarrelShroud", Vector3.new(2.6, 1.05, 1.05), CFrame.new(0, -0.45, -3.6) * AXIS_Z, COLOR.gunmetal, "cyl")
	W.pitch("ShroudBand", Vector3.new(0.2, 1.18, 1.18), CFrame.new(0, -0.45, -2.5) * AXIS_Z, COLOR.dark, "cyl", nil, true)
	for k = 0, 5 do
		local a = math.rad(k * 60 + 30)
		W.pitch("GatlingBarrel", Vector3.new(2.4, 0.16, 0.16), CFrame.new(math.cos(a) * 0.3, -0.45 + math.sin(a) * 0.3, -5.9) * AXIS_Z, COLOR.dark, "cyl")
	end
	W.pitch("BarrelSpindle", Vector3.new(2.4, 0.22, 0.22), CFrame.new(0, -0.45, -5.9) * AXIS_Z, COLOR.black, "cyl", nil, true)
	W.pitch("MuzzleRestrainer", Vector3.new(0.35, 1.0, 1.0), CFrame.new(0, -0.45, -6.85) * AXIS_Z, COLOR.dark, "cyl")
	W.pitch("MidClamp", Vector3.new(0.2, 0.85, 0.85), CFrame.new(0, -0.45, -5.3) * AXIS_Z, COLOR.dark, "cyl", nil, true)
	-- ammo drum and its feed / return chutes
	W.pitch("AmmoDrum", Vector3.new(2.1, 1.9, 1.9), CFrame.new(0, -1.35, 0.5), COLOR.gunmetal, "cyl")
	W.pitch("DrumEnd", Vector3.new(0.12, 1.6, 1.6), CFrame.new(1.08, -1.35, 0.5), COLOR.haze, "cyl", nil, true)
	W.pitch("DrumEnd", Vector3.new(0.12, 1.6, 1.6), CFrame.new(-1.08, -1.35, 0.5), COLOR.haze, "cyl", nil, true)
	W.pitch("FeedChute", Vector3.new(0.45, 0.8, 2.0), CFrame.new(-0.95, -0.95, -0.8), COLOR.dark, nil, nil, true)
	W.pitch("ReturnChute", Vector3.new(0.45, 0.8, 2.0), CFrame.new(0.95, -0.95, -0.8), COLOR.dark, nil, nil, true)
	-- FLIR on the left side, in its own box with a window
	W.pitch("FlirArm", Vector3.new(0.9, 0.3, 0.5), CFrame.new(-1.85, 1.2, -0.2), COLOR.hazeDark)
	W.pitch("FlirBox", Vector3.new(0.8, 0.9, 1.1), CFrame.new(-2.55, 1.2, -0.35), COLOR.haze)
	W.pitch("FlirWindow", Vector3.new(0.55, 0.55, 0.06), CFrame.new(-2.55, 1.2, -0.93), COLOR.glass, nil, MAT.glass)
	-- access panels on the radome drum
	W.pitch("RadomePanel", Vector3.new(0.05, 1.2, 0.9), CFrame.new(1.5, 2.0, 0.25), COLOR.radomeShade, nil, MAT.smooth, true)
	W.pitch("RadomePanel", Vector3.new(0.05, 1.2, 0.9), CFrame.new(-1.5, 2.0, 0.25), COLOR.radomeShade, nil, MAT.smooth, true)

	W.dangerCircle(10)
	W.muzzle(Vector3.new(0, -0.45, -7.1))
	return W.finish()
end

-- ---------------------------------------------------------------- RAM
-- Mk 49 Guided Missile Launching System: the Phalanx base and training gear
-- carrying a 21-cell launcher box. The cells (three staggered rows of 7)
-- stand proud of the front plate with white frangible covers; the guidance
-- electronics ride on top and the exhaust ports are at the back.
local function buildRAM(parent, name, pos, facing)
	local yawH, pitchH = 1.6, 5.4
	local W = weaponMount(parent, {
		name = name, weaponType = "RAM", displayName = "Mk 49 RAM Launcher",
		pos = pos, facing = facing, yawHeight = yawH, pitchHeight = pitchH, restPitch = 20,
		pitchMin = -10, pitchMax = 80, yawSpeed = 60, pitchSpeed = 60,
		range = 5000, fireRate = 20, muzzleVelocity = 1400, ammo = 21,
	})
	phalanxLower(W, yawH, pitchH, 2.75)
	W.yaw("ElectronicsEnclosure", Vector3.new(2.6, 1.7, 1.2), CFrame.new(0, yawH + 1.85, 1.9), COLOR.haze)
	W.yaw("EnclosureLid", Vector3.new(2.7, 0.15, 1.3), CFrame.new(0, yawH + 2.78, 1.9), COLOR.hazeDark)
	W.yaw("CableBoom", Vector3.new(0.45, 2.4, 0.45), CFrame.new(-1.6, yawH + 2.1, 1.3), COLOR.dark, nil, nil, true)

	-- launcher box (Cradle), chamfered top edges, front and back plates
	W.pitch("Cradle", Vector3.new(4.3, 3.6, 5.8), CFrame.new(0, 0.1, -0.2), COLOR.haze)
	for _, s in ipairs(SIDES) do
		W.pitch("BoxChamfer", Vector3.new(0.5, 0.5, 5.8), CFrame.new(s * 2.05, 1.9, -0.2) * CFrame.Angles(0, 0, math.rad(45)), COLOR.haze)
		-- stiffening ribs on the box sides
		for k = -1, 1 do
			W.pitch("SideRib", Vector3.new(0.14, 3.2, 0.22), CFrame.new(s * 2.22, 0.1, -0.2 + k * 1.8), COLOR.hazeDark, nil, nil, true)
		end
		W.pitch("TrunnionBoss", Vector3.new(0.3, 1.1, 1.1), CFrame.new(s * 2.3, 0, 0), COLOR.hazeDark, "cyl")
	end
	W.pitch("FrontPlate", Vector3.new(4.1, 3.4, 0.14), CFrame.new(0, 0.1, -3.14), COLOR.hazeDark)
	W.pitch("BackPlate", Vector3.new(4.1, 3.4, 0.14), CFrame.new(0, 0.1, 2.74), COLOR.hazeDark)
	-- guidance / ESM housing on top, with its window
	W.pitch("GuidanceHousing", Vector3.new(2.4, 0.75, 2.2), CFrame.new(0, 2.3, -1.6), COLOR.haze)
	W.pitch("GuidanceWindow", Vector3.new(1.8, 0.4, 0.08), CFrame.new(0, 2.3, -2.72), COLOR.glass, nil, MAT.glass)
	W.pitch("PassiveAntenna", Vector3.new(0.5, 0.5, 0.9), CFrame.new(-1.55, 2.2, -2.4), COLOR.radome, nil, MAT.smooth, true)
	W.pitch("PassiveAntenna", Vector3.new(0.5, 0.5, 0.9), CFrame.new(1.55, 2.2, -2.4), COLOR.radome, nil, MAT.smooth, true)

	-- 21 cells: three rows of 7, the middle row offset half a cell
	for row = 0, 2 do
		local y = 0.1 + (row - 1) * 1.05
		local x0 = (row == 1) and -1.485 or -1.755
		for k = 0, 6 do
			local cx = x0 + k * 0.54
			W.pitch("CellTube", Vector3.new(0.4, 0.5, 0.5), CFrame.new(cx, y, -3.35) * AXIS_Z, COLOR.gunmetal, "cyl")
			W.pitch("CellCover", Vector3.new(0.06, 0.4, 0.4), CFrame.new(cx, y, -3.57) * AXIS_Z, COLOR.radome, "cyl", MAT.smooth)
			W.pitch("ExhaustPort", Vector3.new(0.06, 0.36, 0.36), CFrame.new(cx, y, 2.83) * AXIS_Z, COLOR.black, "cyl", nil, true)
			W.muzzle(Vector3.new(cx, y, -3.62))
		end
	end
	W.dangerCircle(11)
	return W.finish()
end

-- ---------------------------------------------------------------- Sea Sparrow
-- Mk 29 Guided Missile Launcher: 8 cells in two 2 x 2 groups either side of
-- the trunnion beam, on a trainable pedestal with its blast shield. Every
-- cell is its own box with a frangible front cover and a back cap.
local function buildSeaSparrow(parent, name, pos, facing)
	local yawH, pitchH = 2.4, 5.4
	local W = weaponMount(parent, {
		name = name, weaponType = "SeaSparrow", displayName = "Mk 29 Sea Sparrow Launcher",
		pos = pos, facing = facing, yawHeight = yawH, pitchHeight = pitchH, restPitch = 25,
		pitchMin = -5, pitchMax = 85, yawSpeed = 40, pitchSpeed = 40,
		range = 6000, fireRate = 30, muzzleVelocity = 900, ammo = 8,
	})
	W.fixed("Base", Vector3.new(yawH - 0.1, 3.6, 3.6), CFrame.new(0, (yawH - 0.1) / 2, 0) * AXIS_Y, COLOR.hazeDark, "cyl")
	W.fixed("Plinth", Vector3.new(4.6, 0.4, 4.6), CFrame.new(0, 0.2, 0), COLOR.hazeDark, nil, MAT.plate)
	W.fixed("BlastShield", Vector3.new(0.25, 4.4, 4.4), CFrame.new(0, yawH - 0.6, 0) * AXIS_Y, COLOR.haze, "cyl")
	W.fixed("TrainingGearBox", Vector3.new(1.4, 1.1, 1.0), CFrame.new(0, 0.95, 2.1), COLOR.haze, nil, nil, true)

	W.yaw("Turntable", Vector3.new(0.6, 3.2, 3.2), CFrame.new(0, yawH + 0.3, 0) * AXIS_Y, COLOR.haze, "cyl")
	W.yaw("Carriage", Vector3.new(3.2, 0.6, 2.2), CFrame.new(0, yawH + 0.9, 0), COLOR.haze)
	for _, s in ipairs(SIDES) do
		W.yaw("YokeArm", Vector3.new(0.5, 2.2, 1.5), CFrame.new(s * 1.15, yawH + 2.0, 0), COLOR.hazeDark)
		W.yaw("ElevationRam", Vector3.new(2.2, 0.32, 0.32), CFrame.new(s * 1.15, yawH + 1.8, 1.1) * CFrame.Angles(math.rad(55), 0, 0) * AXIS_Z, COLOR.dark, "cyl", nil, true)
	end

	-- trunnion beam across the middle; cells hang off both ends
	W.pitch("Cradle", Vector3.new(6.8, 0.9, 0.9), CFrame.new(0, 0, 0), COLOR.hazeDark, "cyl")
	W.pitch("CenterHousing", Vector3.new(1.6, 1.4, 1.8), CFrame.new(0, 0, 0.1), COLOR.haze)
	for _, s in ipairs(SIDES) do
		local gx = s * 3.0
		W.pitch("CellFrame", Vector3.new(3.0, 3.0, 6.0), CFrame.new(gx, 0.15, -0.5), COLOR.haze)
		W.pitch("CellFrameTop", Vector3.new(3.15, 0.15, 6.1), CFrame.new(gx, 1.72, -0.5), COLOR.hazeDark)
		for _, dx in ipairs({ -0.72, 0.72 }) do
			for _, dy in ipairs({ 0.87, -0.57 }) do
				local cx, cy = gx + dx, dy
				W.pitch("CellMouth", Vector3.new(1.3, 1.3, 0.12), CFrame.new(cx, cy, -3.55), COLOR.hazeDark)
				W.pitch("CellCover", Vector3.new(1.08, 1.08, 0.06), CFrame.new(cx, cy, -3.62), COLOR.radome, nil, MAT.smooth)
				W.pitch("CoverMark", Vector3.new(0.05, 0.5, 0.5), CFrame.new(cx, cy, -3.66) * AXIS_Z, COLOR.dark, "cyl", nil, true)
				W.pitch("CellCap", Vector3.new(1.2, 1.2, 0.15), CFrame.new(cx, cy, 2.55), COLOR.hazeDark, nil, nil, true)
				W.muzzle(Vector3.new(cx, cy, -3.7))
			end
		end
		-- side stiffeners and the blast deflector over the group
		for k = -1, 1 do
			W.pitch("FrameRib", Vector3.new(0.12, 2.8, 0.2), CFrame.new(gx + s * 1.53, 0.15, -0.5 + k * 1.9), COLOR.hazeDark, nil, nil, true)
		end
		W.pitch("BlastDeflector", Vector3.new(2.9, 0.12, 1.6), CFrame.new(gx, 1.9, 2.0) * CFrame.Angles(math.rad(20), 0, 0), COLOR.hazeDark, nil, nil, true)
	end
	W.dangerCircle(11)
	return W.finish()
end

local GUN_BUILDERS = { CIWS = buildCIWS, RAM = buildRAM, SeaSparrow = buildSeaSparrow }

-- Where the guns go if CarrierBuilder no longer builds them (after its gun
-- code is deleted). When it does build them, their own places are used.
local STBD, PORT = Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0)
local DEFAULT_GUNS = {
	{ name = "SeaSparrow1", kind = "SeaSparrow", pos = Vector3.new(73, 36, -278), facing = STBD },
	{ name = "RAM1", kind = "RAM", pos = Vector3.new(-72, 36, -277), facing = PORT },
	{ name = "CIWS1", kind = "CIWS", pos = Vector3.new(-79, 36, -291), facing = PORT },
	{ name = "RAM2", kind = "RAM", pos = Vector3.new(74, 36, 407), facing = STBD },
	{ name = "CIWS2", kind = "CIWS", pos = Vector3.new(80, 36, 430), facing = STBD },
	{ name = "SeaSparrow2", kind = "SeaSparrow", pos = Vector3.new(-73, 36, 408), facing = PORT },
	{ name = "CIWS3", kind = "CIWS", pos = Vector3.new(-80, 36, 432), facing = PORT },
}

local function upgradeGuns(ship)
	local weapons = ship:FindFirstChild("Weapons")
	if not weapons then
		weapons = Instance.new("Folder")
		weapons.Name = "Weapons"
		weapons.Parent = ship
	end
	local list = {}
	for _, m in ipairs(weapons:GetChildren()) do
		local kind = m:IsA("Model") and m:GetAttribute("WeaponType")
		if kind and GUN_BUILDERS[kind] then
			local pos = m:GetAttribute("MountPosition")
			local facing = m:GetAttribute("Facing")
			-- MountPosition is written in build coordinates; if a previous run
			-- of this script made the model, it is too
			if pos and facing then
				table.insert(list, { name = m.Name, kind = kind, pos = pos, facing = facing })
			end
			m:Destroy()
		end
	end
	if #list == 0 then
		list = DEFAULT_GUNS
	end
	for _, g in ipairs(list) do
		GUN_BUILDERS[g.kind](weapons, g.name, g.pos, g.facing)
	end
	return #list
end

-- =============================================================
-- GUN PLATFORMS
-- =============================================================
-- The four platforms that hang off the hull under the deck edge. CarrierBuilder
-- fills the space under each with one solid wedge; real ones are open plate
-- brackets. Also: toe boards, ready service lockers, a cable box, a phone box.

local PLATFORMS = {
	{ name = "WeaponPlatformForwardStarboard", side = 1, z0 = -298, z1 = -266, xOut = 86 },
	{ name = "WeaponPlatformForwardPort", side = -1, z0 = -298, z1 = -268, xOut = 86 },
	{ name = "WeaponPlatformAftStarboard", side = 1, z0 = 396, z1 = 440, xOut = 90 },
	{ name = "WeaponPlatformAftPort", side = -1, z0 = 396, z1 = 440, xOut = 90 },
}
local HULL_OUT = 58.5
local PLATFORM_Y = 36

-- where things go on the hull wall of each platform (z): clear of the mounts,
-- the door, its landing and the ladder down from it
local FITTINGS = {
	WeaponPlatformForwardStarboard = { lockers = { -270.5 }, junction = -292, phone = -295 },
	WeaponPlatformForwardPort = { lockers = { -272.5 }, junction = -292, phone = -295 },
	WeaponPlatformAftStarboard = { lockers = { 418.5 }, junction = 428, phone = 437 },
	WeaponPlatformAftPort = { lockers = { 414, 434.5 }, junction = 425, phone = 438.4 },
}

local function upgradePlatforms(ship, fold)
	local weapons = ship:FindFirstChild("Weapons")
	local y = PLATFORM_Y
	local n = 0
	for _, P in ipairs(PLATFORMS) do
		local s = P.side
		-- remove the solid wedge under the platform
		if weapons then
			for _, child in ipairs(weapons:GetChildren()) do
				if child.Name == P.name .. "Support" then
					child:Destroy()
				end
			end
		end
		local f = Instance.new("Folder")
		f.Name = P.name
		f.Parent = fold
		local depth = P.xOut - HULL_OUT
		local zs = {}
		local count = math.max(3, math.floor((P.z1 - P.z0) / 9) + 1)
		for k = 0, count - 1 do
			table.insert(zs, P.z0 + 1.2 + (P.z1 - P.z0 - 2.4) * k / (count - 1))
		end
		for _, z in ipairs(zs) do
			-- triangular bracket plate: full-height edge on the hull, full-width
			-- edge under the platform, point down at the hull. A WedgePart has
			-- its full faces at -Y and +Z, so -Y points up and +Z at the hull.
			local drop = 11
			local zl = Vector3.new(-s, 0, 0)
			local yl = -UP
			local w = wedge(f, "PlatformBracket", CFrame.fromMatrix(
				Vector3.new(s * (HULL_OUT + (depth - 1.5) / 2), y - 1.5 - drop / 2, z), yl:Cross(zl), yl, zl
			), Vector3.new(0.35, drop, depth - 1.5), COLOR.hazeDark)
			solid(w)
			-- face plate (flange) along the sloped edge
			local a = Vector3.new(s * (HULL_OUT + 0.2), y - 1.5 - drop, z)
			local b = Vector3.new(s * (P.xOut - 1.6), y - 1.5, z)
			beam(f, "BracketFlange", a, b, 0.9, 0.18, COLOR.hazeDark)
			n = n + 1
		end
		-- stiffener beam along the outboard edge under the deck plate
		block(f, "PlatformEdgeGirder", s * (P.xOut - 1.4), s * (P.xOut - 0.4), y - 2.6, y - 1.5, P.z0 + 0.5, P.z1 - 0.5, COLOR.hazeDark)
		block(f, "PlatformWallGirder", s * (HULL_OUT + 0.0), s * (HULL_OUT + 0.9), y - 2.6, y - 1.5, P.z0 + 0.5, P.z1 - 0.5, COLOR.hazeDark)
		-- toe boards round the three open sides
		block(f, "ToeBoard", s * (P.xOut - 0.45), s * (P.xOut - 0.25), y, y + 0.35, P.z0 + 0.2, P.z1 - 0.2, COLOR.hazeDark)
		block(f, "ToeBoard", s * (HULL_OUT + 0.0), s * (P.xOut - 0.25), y, y + 0.35, P.z0 + 0.2, P.z0 + 0.4, COLOR.hazeDark)
		block(f, "ToeBoard", s * (HULL_OUT + 0.0), s * (P.xOut - 0.25), y, y + 0.35, P.z1 - 0.4, P.z1 - 0.2, COLOR.hazeDark)
		-- deck drains
		for _, z in ipairs({ P.z0 + 1.2, P.z1 - 1.2 }) do
			block(f, "DeckDrain", s * (P.xOut - 1.2), s * (P.xOut - 0.6), y + 0.0, y + 0.04, z - 0.3, z + 0.3, COLOR.black)
		end
		-- ready service lockers against the hull, with stencil
		local fit = FITTINGS[P.name] or { lockers = {} }
		for _, z in ipairs(fit.lockers) do
			local x0, x1 = s * (HULL_OUT + 0.05), s * (HULL_OUT + 2.0)
			solid(block(f, "ReadyServiceLocker", x0, x1, y, y + 3.2, z - 1.4, z + 1.4, COLOR.haze))
			block(f, "LockerDoorSeam", s * (HULL_OUT + 2.0), s * (HULL_OUT + 2.06), y + 0.3, y + 2.9, z - 0.03, z + 0.03, COLOR.dark)
			for _, dz in ipairs({ -0.5, 0.5 }) do
				block(f, "LockerHandle", s * (HULL_OUT + 2.05), s * (HULL_OUT + 2.2), y + 1.5, y + 1.9, z + dz - 0.06, z + dz + 0.06, COLOR.dark)
			end
			block(f, "LockerHinge", s * (HULL_OUT + 2.0), s * (HULL_OUT + 2.12), y + 0.6, y + 2.6, z - 1.42, z - 1.3, COLOR.dark)
			block(f, "LockerHinge", s * (HULL_OUT + 2.0), s * (HULL_OUT + 2.12), y + 0.6, y + 2.6, z + 1.3, z + 1.42, COLOR.dark)
			local face = Vector3.new(s, 0, 0)
			textPlate(f, "LockerStencil", CFrame.fromMatrix(Vector3.new(s * (HULL_OUT + 2.07), y + 2.6, z), Vector3.new(0, 0, s), UP, Vector3.new(-s, 0, 0)), 2.2, 0.4, "READY SERVICE AMMO", COLOR.white, nil, { range = 120 })
		end
		-- cable junction box and a sound-powered phone box on the hull wall
		local zj = fit.junction or (P.z0 + P.z1) / 2
		local zp = fit.phone or (P.z1 - 2.8)
		block(f, "JunctionBox", s * (HULL_OUT + 0.05), s * (HULL_OUT + 0.6), y + 2.2, y + 3.2, zj - 0.7, zj + 0.7, COLOR.hazeDark)
		block(f, "CableRun", s * (HULL_OUT + 0.05), s * (HULL_OUT + 0.25), y + 3.2, y + 9, zj - 0.2, zj + 0.2, COLOR.dark)
		block(f, "PhoneBox", s * (HULL_OUT + 0.05), s * (HULL_OUT + 0.55), y + 2.0, y + 3.0, zp - 0.4, zp + 0.4, COLOR.yellow)
	end
	return n
end

-- =============================================================
-- SAFETY NETS
-- =============================================================
-- Takes the place of CarrierBuilder's flat net panels: reads each panel,
-- removes it (and its rail / arms) and builds a framed net in the same spot.

-- The deck-edge net panels CarrierBuilder lays out (centre CFrame + size),
-- used when its own nets are no longer built (after that code is deleted).
local DEFAULT_NETS = {
	{ 45.362, 50.377, -466.520, -0.11355, 0.30702, 0.94491, -0.00000, 0.95106, -0.30902, -0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ 47.362, 50.377, -449.020, -0.11355, 0.30702, 0.94491, -0.00000, 0.95106, -0.30902, -0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ 49.362, 50.377, -431.520, -0.11355, 0.30702, 0.94491, -0.00000, 0.95106, -0.30902, -0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ 51.362, 50.377, -414.020, -0.11355, 0.30702, 0.94491, -0.00000, 0.95106, -0.30902, -0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ 53.362, 50.377, -396.520, -0.11355, 0.30702, 0.94491, -0.00000, 0.95106, -0.30902, -0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ 55.362, 50.377, -379.020, -0.11355, 0.30702, 0.94491, -0.00000, 0.95106, -0.30902, -0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ 57.362, 50.377, -361.520, -0.11355, 0.30702, 0.94491, -0.00000, 0.95106, -0.30902, -0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ 59.362, 50.377, -344.020, -0.11355, 0.30702, 0.94491, -0.00000, 0.95106, -0.30902, -0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ 61.362, 50.377, -326.520, -0.11355, 0.30702, 0.94491, -0.00000, 0.95106, -0.30902, -0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ 63.362, 50.377, -309.020, -0.11355, 0.30702, 0.94491, -0.00000, 0.95106, -0.30902, -0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ 64.378, 50.377, -293.667, -0.00000, 0.30902, 0.95106, -0.00000, 0.95106, -0.30902, -1.00000, -0.00000, 0.00000, 11.667, 0.080, 5.000 },
	{ 64.378, 50.377, -281.000, -0.00000, 0.30902, 0.95106, -0.00000, 0.95106, -0.30902, -1.00000, -0.00000, 0.00000, 11.667, 0.080, 5.000 },
	{ 64.378, 50.377, -268.333, -0.00000, 0.30902, 0.95106, -0.00000, 0.95106, -0.30902, -1.00000, -0.00000, 0.00000, 11.667, 0.080, 5.000 },
	{ 68.902, 50.377, -256.760, -0.60000, 0.24721, 0.76085, -0.00000, 0.95106, -0.30902, -0.80000, -0.18541, -0.57063, 15.667, 0.080, 5.000 },
	{ 78.902, 50.377, -243.427, -0.60000, 0.24721, 0.76085, -0.00000, 0.95106, -0.30902, -0.80000, -0.18541, -0.57063, 15.667, 0.080, 5.000 },
	{ 88.902, 50.377, -230.093, -0.60000, 0.24721, 0.76085, -0.00000, 0.95106, -0.30902, -0.80000, -0.18541, -0.57063, 15.667, 0.080, 5.000 },
	{ 88.988, 50.377, 354.679, 0.21550, 0.30176, 0.92871, -0.00000, 0.95106, -0.30902, -0.97650, 0.06659, 0.20496, 15.499, 0.080, 5.000 },
	{ 85.433, 50.377, 370.790, 0.21550, 0.30176, 0.92871, -0.00000, 0.95106, -0.30902, -0.97650, 0.06659, 0.20496, 15.499, 0.080, 5.000 },
	{ 81.877, 50.377, 386.901, 0.21550, 0.30176, 0.92871, -0.00000, 0.95106, -0.30902, -0.97650, 0.06659, 0.20496, 15.499, 0.080, 5.000 },
	{ 78.322, 50.377, 403.012, 0.21550, 0.30176, 0.92871, -0.00000, 0.95106, -0.30902, -0.97650, 0.06659, 0.20496, 15.499, 0.080, 5.000 },
	{ 74.766, 50.377, 419.124, 0.21550, 0.30176, 0.92871, -0.00000, 0.95106, -0.30902, -0.97650, 0.06659, 0.20496, 15.499, 0.080, 5.000 },
	{ 71.211, 50.377, 435.235, 0.21550, 0.30176, 0.92871, -0.00000, 0.95106, -0.30902, -0.97650, 0.06659, 0.20496, 15.499, 0.080, 5.000 },
	{ 67.655, 50.377, 451.346, 0.21550, 0.30176, 0.92871, -0.00000, 0.95106, -0.30902, -0.97650, 0.06659, 0.20496, 15.499, 0.080, 5.000 },
	{ 64.100, 50.377, 467.457, 0.21550, 0.30176, 0.92871, -0.00000, 0.95106, -0.30902, -0.97650, 0.06659, 0.20496, 15.499, 0.080, 5.000 },
	{ -45.362, 50.377, -466.520, -0.11355, -0.30702, -0.94491, 0.00000, 0.95106, -0.30902, 0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ -47.362, 50.377, -449.020, -0.11355, -0.30702, -0.94491, 0.00000, 0.95106, -0.30902, 0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ -49.362, 50.377, -431.520, -0.11355, -0.30702, -0.94491, 0.00000, 0.95106, -0.30902, 0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ -51.362, 50.377, -414.020, -0.11355, -0.30702, -0.94491, 0.00000, 0.95106, -0.30902, 0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ -53.362, 50.377, -396.520, -0.11355, -0.30702, -0.94491, 0.00000, 0.95106, -0.30902, 0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ -55.362, 50.377, -379.020, -0.11355, -0.30702, -0.94491, 0.00000, 0.95106, -0.30902, 0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ -57.362, 50.377, -361.520, -0.11355, -0.30702, -0.94491, 0.00000, 0.95106, -0.30902, 0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ -59.362, 50.377, -344.020, -0.11355, -0.30702, -0.94491, 0.00000, 0.95106, -0.30902, 0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ -61.362, 50.377, -326.520, -0.11355, -0.30702, -0.94491, 0.00000, 0.95106, -0.30902, 0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ -63.362, 50.377, -309.020, -0.11355, -0.30702, -0.94491, 0.00000, 0.95106, -0.30902, 0.99353, -0.03509, -0.10799, 16.614, 0.080, 5.000 },
	{ -64.378, 50.377, -291.250, 0.00000, -0.30902, -0.95106, 0.00000, 0.95106, -0.30902, 1.00000, 0.00000, 0.00000, 16.500, 0.080, 5.000 },
	{ -64.378, 50.377, -273.750, 0.00000, -0.30902, -0.95106, 0.00000, 0.95106, -0.30902, 1.00000, 0.00000, 0.00000, 16.500, 0.080, 5.000 },
	{ -69.832, 50.377, -263.033, -0.85520, -0.16016, -0.49293, 0.00000, 0.95106, -0.30902, 0.51830, -0.26427, -0.81334, 14.435, 0.080, 5.000 },
	{ -83.032, 50.377, -255.033, -0.85520, -0.16016, -0.49293, 0.00000, 0.95106, -0.30902, 0.51830, -0.26427, -0.81334, 14.435, 0.080, 5.000 },
	{ -96.232, 50.377, -247.033, -0.85520, -0.16016, -0.49293, 0.00000, 0.95106, -0.30902, 0.51830, -0.26427, -0.81334, 14.435, 0.080, 5.000 },
	{ -109.432, 50.377, -239.033, -0.85520, -0.16016, -0.49293, 0.00000, 0.95106, -0.30902, 0.51830, -0.26427, -0.81334, 14.435, 0.080, 5.000 },
	{ -122.632, 50.377, -231.033, -0.85520, -0.16016, -0.49293, 0.00000, 0.95106, -0.30902, 0.51830, -0.26427, -0.81334, 14.435, 0.080, 5.000 },
	{ -130.378, 50.377, 42.375, 0.00000, -0.30902, -0.95106, 0.00000, 0.95106, -0.30902, 1.00000, 0.00000, 0.00000, 16.250, 0.080, 5.000 },
	{ -125.357, 50.377, 127.110, 0.62470, -0.24130, -0.74265, 0.00000, 0.95106, -0.30902, 0.78087, 0.19304, 0.59412, 13.407, 0.080, 5.000 },
	{ -116.357, 50.377, 138.360, 0.62470, -0.24130, -0.74265, 0.00000, 0.95106, -0.30902, 0.78087, 0.19304, 0.59412, 13.407, 0.080, 5.000 },
	{ -107.357, 50.377, 149.610, 0.62470, -0.24130, -0.74265, 0.00000, 0.95106, -0.30902, 0.78087, 0.19304, 0.59412, 13.407, 0.080, 5.000 },
	{ -98.357, 50.377, 160.860, 0.62470, -0.24130, -0.74265, 0.00000, 0.95106, -0.30902, 0.78087, 0.19304, 0.59412, 13.407, 0.080, 5.000 },
	{ -88.988, 50.377, 354.679, 0.21550, -0.30176, -0.92871, 0.00000, 0.95106, -0.30902, 0.97650, 0.06659, 0.20496, 15.499, 0.080, 5.000 },
	{ -85.433, 50.377, 370.790, 0.21550, -0.30176, -0.92871, 0.00000, 0.95106, -0.30902, 0.97650, 0.06659, 0.20496, 15.499, 0.080, 5.000 },
	{ -81.877, 50.377, 386.901, 0.21550, -0.30176, -0.92871, 0.00000, 0.95106, -0.30902, 0.97650, 0.06659, 0.20496, 15.499, 0.080, 5.000 },
	{ -78.322, 50.377, 403.012, 0.21550, -0.30176, -0.92871, 0.00000, 0.95106, -0.30902, 0.97650, 0.06659, 0.20496, 15.499, 0.080, 5.000 },
	{ -74.766, 50.377, 419.124, 0.21550, -0.30176, -0.92871, 0.00000, 0.95106, -0.30902, 0.97650, 0.06659, 0.20496, 15.499, 0.080, 5.000 },
	{ -71.211, 50.377, 435.235, 0.21550, -0.30176, -0.92871, 0.00000, 0.95106, -0.30902, 0.97650, 0.06659, 0.20496, 15.499, 0.080, 5.000 },
	{ -67.655, 50.377, 451.346, 0.21550, -0.30176, -0.92871, 0.00000, 0.95106, -0.30902, 0.97650, 0.06659, 0.20496, 15.499, 0.080, 5.000 },
	{ -64.100, 50.377, 467.457, 0.21550, -0.30176, -0.92871, 0.00000, 0.95106, -0.30902, 0.97650, 0.06659, 0.20496, 15.499, 0.080, 5.000 },
}

local function upgradeNets(ship, fold, previous)
	local outfit = ship:FindFirstChild("Outfit")
	local ext = outfit and outfit:FindFirstChild("Exterior")
	local panels = previous or {}
	if ext then
		for _, p in ipairs(ext:GetChildren()) do
			if p.Name == "SafetyNet" and p:IsA("BasePart") then
				table.insert(panels, { cf = p.CFrame, size = p.Size })
			end
		end
		for _, p in ipairs(ext:GetChildren()) do
			if p.Name == "SafetyNet" or p.Name == "NetRail" or p.Name == "NetArm" then
				p:Destroy()
			end
		end
	end
	if #panels == 0 then
		for _, d in ipairs(DEFAULT_NETS) do
			table.insert(panels, {
				cf = CFrame.new(d[1], d[2], d[3], d[4], d[5], d[6], d[7], d[8], d[9], d[10], d[11], d[12]),
				size = Vector3.new(d[13], d[14], d[15]),
			})
		end
	end
	local f = Instance.new("Folder")
	f.Name = "SafetyNets"
	f.Parent = fold
	for _, n in ipairs(panels) do
		-- panel local axes: X along the deck edge, Z across (from the deck edge
		-- out), Y the net's normal. Find which Z end is the deck edge (higher).
		local cf, size = n.cf, n.size
		local half = size.Z / 2
		local zDir = cf.ZVector
		local inner = cf.Position - zDir * half
		local outer = cf.Position + zDir * half
		if outer.Y > inner.Y then
			zDir = -zDir
			inner, outer = outer, inner
		end
		local along = cf.XVector
		local L = size.X
		local i0, i1 = inner - along * (L / 2), inner + along * (L / 2)
		local o0, o1 = outer - along * (L / 2), outer + along * (L / 2)
		-- hinge pipe at the deck edge, outer rail, end arms + middle arms
		cyl(f, "NetHingePipe", i0, i1, 0.3, COLOR.hazeDark)
		cyl(f, "NetOuterRail", o0 + zDir * 0.05, o1 + zDir * 0.05, 0.25, COLOR.hazeDark)
		local arms = math.max(2, math.floor(L / 6) + 1)
		for k = 0, arms - 1 do
			local t = k / (arms - 1)
			local a, b = i0:Lerp(i1, t), o0:Lerp(o1, t)
			cyl(f, "NetArm", a, b, 0.2, COLOR.hazeDark)
			if k == 0 or k == arms - 1 then
				-- hinge bracket on the deck edge
				box(f, "NetHingeBracket", CFrame.fromMatrix(a - UP * 0.35, along, UP, along:Cross(UP)), Vector3.new(0.3, 0.7, 0.6), COLOR.hazeDark)
			end
		end
		-- fabric (see-through) + rope mesh
		local net = box(f, "SafetyNet", cf * CFrame.new(0, -0.05, 0), Vector3.new(L - 0.2, 0.05, size.Z - 0.3), COLOR.net, MAT.fabric)
		net.Transparency = 0.55
		net.CastShadow = false
		-- the original panel, so running this script again finds it
		net:SetAttribute("PanelCFrame", cf)
		net:SetAttribute("PanelSize", size)
		if CONFIG.netMesh and OUT.detail then
			for k = 1, 3 do
				local t = k / 4
				cyl(f, "NetRope", i0:Lerp(o0, t), i1:Lerp(o1, t), 0.08, COLOR.rope)
			end
			local cross = math.floor(L / 1.5)
			for k = 1, cross - 1 do
				local t = k / cross
				cyl(f, "NetRope", i0:Lerp(i1, t), o0:Lerp(o1, t), 0.08, COLOR.rope)
			end
		end
	end
	return #panels
end

-- =============================================================
-- BOW: hull number and anchors
-- =============================================================

local function bowNumbers(fold, CB)
	local f = Instance.new("Folder")
	f.Name = "BowNumbers"
	f.Parent = fold
	local hullHalf = CB and CB.hullHalf
	local z, yc, h, w = -392, 37, 13, 18
	for _, s in ipairs(SIDES) do
		local xb = hullHalf and hullHalf(yc - h / 2, z) or 48.5
		local xt = hullHalf and hullHalf(yc + h / 2, z) or 50
		local up = Vector3.new(s * (xt - xb), h, 0).Unit
		local normal = Vector3.new(s * up.Y, -s * up.X, 0) -- points out of the hull
		local centre = Vector3.new(s * (xb + xt) / 2, yc, z) + normal * 0.55
		local right = up:Cross(-normal)
		local frame = CFrame.fromMatrix(centre, right, up, -normal)
		-- black drop shadow slightly behind and offset, then the white number
		textPlate(f, "BowNumberShadow", frame * CFrame.new(-0.5, -0.5, 0.05), w, h, "72", COLOR.black, nil, { range = 1500, pps = 30, font = Enum.Font.GothamBlack })
		textPlate(f, "BowNumber", frame, w, h, "72", COLOR.white, nil, { range = 1500, pps = 30, font = Enum.Font.GothamBlack })
	end
end

-- Navy stockless anchor: shank, crown, two flukes with tripping palms,
-- shackle and the first links of chain into a recessed hawse pocket.
local function buildAnchors(ship, fold, CB)
	local hullF = ship:FindFirstChild("Hull")
	local old = {}
	if hullF then
		for _, p in ipairs(hullF:GetChildren()) do
			if p.Name == "AnchorShank" or p.Name == "AnchorFluke" or p.Name == "HawsePipe" then
				table.insert(old, p)
			end
		end
	end
	for _, p in ipairs(old) do
		p:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "Anchors"
	f.Parent = fold
	local hullHalf = CB and CB.hullHalf
	for _, s in ipairs(SIDES) do
		local z, y = -424, 25
		local hx = hullHalf and hullHalf(y, z) or 40
		local hxLow = hullHalf and hullHalf(y - 9, z) or 36
		-- hull normal and the line "down the hull" at this spot
		-- the hull here: "down" runs down the plating, "across" runs fore and
		-- aft along it, outN points out of it
		local down = Vector3.new(s * (hxLow - hx), -9, 0).Unit
		local zA, zB = z - 2, z + 2
		local across = Vector3.new(s * ((hullHalf and hullHalf(y, zB) or hx) - (hullHalf and hullHalf(y, zA) or hx)), 0, zB - zA).Unit
		local outN = across:Cross(down).Unit
		if outN.X * s < 0 then
			outN = -outN
		end
		down = outN:Cross(across).Unit
		if down.Y > 0 then
			down = -down
		end
		local top = Vector3.new(s * hx, y, z)
		-- recessed pocket (dark) and its rounded lip
		local pocketCF = CFrame.fromMatrix(top + outN * 0.12 + down * 4.6, across, -down, across:Cross(-down))
		box(f, "HawsePocket", pocketCF, Vector3.new(8, 12.5, 0.2), COLOR.hazeDark)
		local lipCenter = top + outN * 0.6 + UP * 1.2
		cyl(f, "HawsePipeLip", lipCenter - outN * 0.4, lipCenter + outN * 0.4, 3.8, COLOR.hazeDark)
		cyl(f, "HawsePipeMouth", lipCenter + outN * 0.35, lipCenter + outN * 0.45, 2.8, COLOR.black)
		-- shank hangs down the hull from the hawse pipe
		local shankTop = lipCenter + outN * 0.3
		local crown = shankTop + down * 10 + outN * 0.9
		beam(f, "AnchorShank", shankTop, crown, 1.4, 1.7, COLOR.dark)
		cyl(f, "AnchorShackle", shankTop - Vector3.new(0, 0, 0.5), shankTop + Vector3.new(0, 0, 0.6), 1.8, COLOR.dark)
		cyl(f, "AnchorChainLink", shankTop + UP * 0.4 - outN * 0.3, shankTop + UP * 1.4 - outN * 0.6, 0.7, COLOR.chain)
		-- crown: a block across the shank foot, flukes turned up either side
		local crownCF = CFrame.fromMatrix(crown, across, -down, across:Cross(-down))
		box(f, "AnchorCrown", crownCF, Vector3.new(5.6, 1.8, 2.0), COLOR.dark)
		for _, d in ipairs({ -1, 1 }) do
			-- fluke: tapered plate angled up at about 40 degrees
			local flukeBase = crown + across * (d * 2.2)
			local flukeTip = flukeBase - down * 6 + outN * 0.3 + across * (d * 0.8)
			beam(f, "AnchorFluke", flukeBase, flukeTip, 2.1, 0.9, COLOR.dark)
			-- tripping palm at the crown
			box(f, "AnchorTrippingPalm", CFrame.fromMatrix(crown + across * (d * 2.6) + down * 0.5, across, -down, across:Cross(-down)), Vector3.new(0.8, 1.3, 2.5), COLOR.dark)
			-- fluke tip
			beam(f, "AnchorFlukeTip", flukeTip, flukeTip - down * 0.9 + outN * 0.2, 1.3, 0.6, COLOR.dark)
		end
	end
end

-- =============================================================
-- BOAT BOOMS
-- =============================================================
-- One per side, stowed folded flat along the hull above the boot topping:
-- the boom, its gooseneck fitting, a topping lift wire up to a padeye and a
-- Jacob's ladder rolled up at the outboard end.

local BOOMS = {
	{ side = 1, zHinge = -158, zEnd = -140 },
	{ side = -1, zHinge = -218, zEnd = -198 },
}

local function boatBooms(fold)
	local f = Instance.new("Folder")
	f.Name = "BoatBooms"
	f.Parent = fold
	local y = 8
	for _, b in ipairs(BOOMS) do
		local s = b.side
		local x = s * (HULL_OUT + 0.9)
		local a = Vector3.new(x, y, b.zHinge)
		local e = Vector3.new(x, y, b.zEnd)
		block(f, "BoomGooseneck", s * HULL_OUT, s * (HULL_OUT + 1.2), y - 0.6, y + 0.6, b.zHinge - 0.7, b.zHinge + 0.3, COLOR.hazeDark)
		cyl(f, "BoomHingePin", a - UP * 0.9, a + UP * 0.9, 0.5, COLOR.dark)
		cyl(f, "BoatBoom", a, e, 0.75, COLOR.haze)
		cyl(f, "BoomEndCap", e, e + (e - a).Unit * 0.3, 0.9, COLOR.hazeDark)
		-- stowage cradle near the end
		block(f, "BoomStowCradle", s * HULL_OUT, s * (HULL_OUT + 1.4), y - 0.9, y - 0.35, b.zEnd + 1.0, b.zEnd + 2.2, COLOR.hazeDark)
		-- topping lift: from the boom end up to a padeye on the hull
		local pad = Vector3.new(s * (HULL_OUT + 0.15), y + 6, (b.zHinge + b.zEnd) / 2)
		block(f, "ToppingLiftPadeye", s * HULL_OUT, s * (HULL_OUT + 0.4), pad.Y - 0.3, pad.Y + 0.3, pad.Z - 0.3, pad.Z + 0.3, COLOR.hazeDark)
		cyl(f, "ToppingLift", e + UP * 0.3, pad, 0.08, COLOR.dark)
		-- guy lines forward and aft (slack, stowed along the boom)
		cyl(f, "BoomGuy", e - UP * 0.2, a - UP * 0.2 + (e - a) * 0.3, 0.07, COLOR.rope)
		-- rolled Jacob's ladder lashed at the end
		cyl(f, "JacobsLadderRoll", e - (e - a).Unit * 1.6 - UP * 0.55 - Vector3.new(s * 0.1, 0, 0), e - (e - a).Unit * 0.4 - UP * 0.55 - Vector3.new(s * 0.1, 0, 0), 0.7, COLOR.rope)
		textPlate(f, "BoomStencil", CFrame.fromMatrix(Vector3.new(s * (HULL_OUT + 0.06), y + 2.2, (b.zHinge + b.zEnd) / 2), Vector3.new(0, 0, -s), UP, Vector3.new(-s, 0, 0)), 5, 0.7, "BOAT BOOM", COLOR.white, nil, { range = 200 })
	end
end

-- =============================================================
-- FINISH: graphics tags, move with the keel, weld
-- =============================================================

local function finish(ship, shipCF)
	local hull = ship.PrimaryPart
	local weld = false
	local ref = ship:FindFirstChild("HangarDeck")
	if ref then
		local p = ref:FindFirstChildWhichIsA("BasePart")
		weld = p ~= nil and not p.Anchored and hull ~= nil
	end
	local moved = shipCF ~= nil
	local fine, detail = 0, 0
	for _, part in ipairs(OUT.parts) do
		if part.Parent then
			if moved then
				part.CFrame = shipCF * part.CFrame
			end
			if not part.CanCollide and (part.Transparency or 0) < 1 and not part:FindFirstChildOfClass("SurfaceGui") then
				local s = part.Size
				local m = math.max(s.X, s.Y, s.Z)
				if m <= 1.2 then
					CollectionService:AddTag(part, "CarrierDetailFine")
					fine = fine + 1
				elseif m <= 6 then
					CollectionService:AddTag(part, "CarrierDetail")
					detail = detail + 1
				end
			end
			if not part:GetAttribute("Moving") then
				if weld then
					part.Anchored = false
					local w = Instance.new("WeldConstraint")
					w.Part0 = hull
					w.Part1 = part
					w.Parent = part
				end
			end
		end
	end
	return fine, detail
end

-- =============================================================
-- BUILD
-- =============================================================

function CarrierExterior.build(ship, CarrierBuilder)
	assert(ship and ship:IsA("Model"), "CarrierExterior.build(ship): pass the ship model CarrierBuilder.build returned")
	local t0 = os.clock()
	local hull = ship.PrimaryPart
	local shipCF = nil
	if hull then
		local off = hull.CFrame * KEEL_REST:Inverse()
		if (off.Position).Magnitude > 0.01 or off.LookVector:Dot(Vector3.new(0, 0, -1)) < 0.9999 then
			shipCF = off
		end
	end
	-- the ship is moved: put it back at the origin while we work, then return it
	if shipCF then
		ship:PivotTo(KEEL_REST)
	end

	-- a previous run: remember its net panels (the originals are gone), then
	-- start over
	local previousNets = {}
	local old = ship:FindFirstChild("Exterior")
	if old then
		local nets = old:FindFirstChild("SafetyNets")
		if nets then
			for _, p in ipairs(nets:GetChildren()) do
				if p.Name == "SafetyNet" and p:GetAttribute("PanelCFrame") then
					table.insert(previousNets, { cf = p:GetAttribute("PanelCFrame"), size = p:GetAttribute("PanelSize") })
				end
			end
		end
		old:Destroy()
	end
	local fold = Instance.new("Folder")
	fold.Name = "Exterior"
	fold.Parent = ship

	local cfgBuild = CarrierBuilder and CarrierBuilder.CONFIG and CarrierBuilder.CONFIG.build
	OUT = { root = fold, parts = {}, detail = CONFIG.detail and not (cfgBuild and cfgBuild.weaponDetail == false) }

	local report = {}
	if CONFIG.guns then
		report.guns = upgradeGuns(ship)
	end
	if CONFIG.gunPlatforms then
		report.platformBrackets = upgradePlatforms(ship, fold)
	end
	if CONFIG.safetyNets then
		report.nets = upgradeNets(ship, fold, previousNets)
	end
	if CONFIG.bowNumbers then
		bowNumbers(fold, CarrierBuilder)
	end
	if CONFIG.anchors then
		buildAnchors(ship, fold, CarrierBuilder)
	end
	if CONFIG.boatBooms then
		boatBooms(fold)
	end

	local fine, detail = finish(ship, nil)
	if shipCF then
		ship:PivotTo(shipCF * KEEL_REST)
	end
	report.parts = #OUT.parts
	report.detailFine = fine
	report.detail = detail
	report.seconds = os.clock() - t0
	print(string.format("[CarrierExterior] %d parts: %d guns, %d platform brackets, %d safety nets (%.1fs)",
		report.parts, report.guns or 0, report.platformBrackets or 0, report.nets or 0, report.seconds))
	return report
end

return CarrierExterior

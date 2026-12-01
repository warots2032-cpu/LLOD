-- CarrierScreens (Script, ServerScriptService)
-- Draws live pages on every screen built by CarrierBuilder / BunkerBuilder.
--
-- Every screen is a part tagged "CarrierScreen" with a SurfaceGui named
-- "ScreenGui". The builder leaves it on a dark STANDBY page with an empty
-- "Content" frame; this script fills that frame according to the part's
-- "ScreenKind" attribute (helm, radar, chart, engine, flight, comms, wind,
-- arresting, lens, board, tv, status, repeater). Unknown kinds stay blank.
--
-- INPUT from other scripts (all optional):
--   screen:SetAttribute("ScreenText", "LINE 1\nLINE 2")  -- custom text page
--   screen:SetAttribute("ScreenKind", "radar")          -- switch page
--   screen:SetAttribute("ScreenOff", true)               -- back to STANDBY
--   model:SetAttribute("Alert", "GENERAL QUARTERS")      -- banner on every screen
--   model:SetAttribute("AlertColor", Color3.new(1,0,0))
--   model:SetAttribute("Heading" / "Speed" / "WindDir" / "WindSpeed", n)
--       -- used when the ship model is not actually moving
--   model:SetAttribute("Condition", "ZEBRA" / "YOKE" / "X-RAY")
--   model:SetAttribute("Board", "SIDE 100  F/A-18F  SPOT 1\nSIDE 201 ...")
--
-- ENGINE ROOM FEEDS (kinds reactor, steam, propulsion, electrical, aux):
--   fixed layout, every value comes from an input; until a value is set the
--   field shows "--" and the page says AWAITING INPUT. Keys use the screen's
--   Plant (1 / 2) and Shaft (1-4) attributes, e.g. on the ship model:
--   ship:SetAttribute("Reactor1Power", 85)      -- percent
--   ship:SetAttribute("Shaft3RPM", 120)
--   ship:SetAttribute("Reactor2Scram", "NORMAL")
--   or control:Fire("feed", "Reactor1Power", 85) (every ship), or set the
--   same key on one screen to override it there. Full key list: FEEDS below.
--
-- Or fire the BindableEvent ServerStorage.CarrierScreensControl:
--   control:Fire("text", target, "LINES")   -- target = screen part, its Station
--   control:Fire("kind", target, "radar")   --          attribute, or its kind
--   control:Fire("off", target)
--   control:Fire("alert", "GENERAL QUARTERS", Color3.new(1, 0, 0), 30)
--   control:Fire("clearAlert")
--   control:Fire("feed", "Shaft1RPM", 95)    -- engine room feed value (nil clears)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local TAG = "CarrierScreen"
local TICK = 0.5 -- seconds between refreshes
local STUD_TO_KNOT = 1.15 * 0.592 -- studs/s -> knots (1 stud = 1.15 ft)

local GREEN = Color3.fromRGB(80, 255, 140)
local AMBER = Color3.fromRGB(255, 190, 70)
local BLUE = Color3.fromRGB(110, 190, 255)
local RED = Color3.fromRGB(255, 70, 60)
local DARK = Color3.fromRGB(30, 33, 38)
local WHITE = Color3.fromRGB(235, 235, 230)

-- ------------------------------------------------------------ gui helpers

local function text(parent, str, x, y, w, h, color, name)
	local label = Instance.new("TextLabel")
	label.Name = name or "Text"
	label.Position = UDim2.new(x, 0, y, 0)
	label.Size = UDim2.new(w, 0, h, 0)
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.ZIndex = 4
	label.Text = str
	label.TextScaled = true
	label.Font = Enum.Font.Code
	label.TextColor3 = color or GREEN
	label.Parent = parent
	return label
end

local function box(parent, x, y, w, h, color, opts)
	opts = opts or {}
	local f = Instance.new("Frame")
	f.Name = opts.name or "Box"
	if opts.centered then
		f.AnchorPoint = Vector2.new(0.5, 0.5)
	end
	if opts.square then
		f.SizeConstraint = Enum.SizeConstraint.RelativeYY
	end
	f.Position = UDim2.new(x, 0, y, 0)
	f.Size = UDim2.new(w, 0, h, 0)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = opts.hollow and 1 or 0
	f.BorderSizePixel = 0
	f.ZIndex = opts.z or 3
	f.Rotation = opts.rotation or 0
	if opts.round then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
	end
	if opts.outline then
		local s = Instance.new("UIStroke")
		s.Color = opts.outline
		s.Thickness = opts.outlineWidth or 2
		s.Parent = f
	end
	f.Parent = parent
	return f
end

-- ------------------------------------------------------------ ship data

local function findShip(part)
	local node = part
	while node and node.Parent and node.Parent ~= workspace do
		node = node.Parent
	end
	return (node and node:IsA("Model")) and node or nil
end

local function shipData(ship)
	local d = { heading = 270, speed = 0, windDir = 350, windSpeed = 12, condition = "YOKE" }
	if not ship then
		return d
	end
	local root = ship.PrimaryPart
	if root then
		local look = root.CFrame.LookVector
		-- bow is -Z of the ship, so the ship's heading is along LookVector
		local deg = math.deg(math.atan2(look.X, -look.Z)) % 360
		d.heading = deg
		local v = root.AssemblyLinearVelocity
		d.speed = Vector3.new(v.X, 0, v.Z).Magnitude * STUD_TO_KNOT
	end
	if d.speed < 0.2 then
		d.heading = ship:GetAttribute("Heading") or d.heading
		d.speed = ship:GetAttribute("Speed") or d.speed
	end
	d.windDir = ship:GetAttribute("WindDir") or d.windDir
	d.windSpeed = ship:GetAttribute("WindSpeed") or d.windSpeed
	d.condition = ship:GetAttribute("Condition") or d.condition
	return d
end

-- ------------------------------------------------------------ pages
-- page.build(content) -> refs ; page.update(refs, data, screen, ship)

local PAGES = {}

PAGES.helm = {
	build = function(c)
		local r = {}
		box(c, 0.03, 0.02, 0.94, 0.22, DARK)
		r.ticks = {}
		for k = 0, 8 do
			local tick = box(c, 0.07 + k * 0.107, 0.03, 0.006, (k % 2 == 0) and 0.08 or 0.05, BLUE, { z = 4 })
			local num = (k % 2 == 0) and text(c, "", 0.03 + k * 0.107, 0.12, 0.08, 0.1, BLUE) or nil
			table.insert(r.ticks, { tick = tick, num = num })
		end
		box(c, 0.5, 0.02, 0.012, 0.22, AMBER, { z = 5 })
		text(c, "GYRO HDG", 0.04, 0.27, 0.42, 0.08, BLUE)
		r.hdg = text(c, "", 0.04, 0.35, 0.42, 0.28, GREEN)
		r.crs = text(c, "", 0.5, 0.27, 0.46, 0.085, GREEN)
		r.spd = text(c, "", 0.5, 0.37, 0.46, 0.085, GREEN)
		r.eng = text(c, "", 0.5, 0.47, 0.46, 0.085, AMBER)
		r.rpm = text(c, "", 0.5, 0.57, 0.46, 0.085, BLUE)
		text(c, "RUDDER", 0.04, 0.69, 0.2, 0.08, BLUE)
		box(c, 0.1, 0.8, 0.4, 0.07, Color3.fromRGB(150, 30, 30))
		box(c, 0.5, 0.8, 0.4, 0.07, Color3.fromRGB(30, 130, 60))
		text(c, "35P", 0.03, 0.89, 0.12, 0.09, BLUE)
		text(c, "0", 0.46, 0.89, 0.08, 0.09, BLUE)
		text(c, "35S", 0.85, 0.89, 0.12, 0.09, BLUE)
		r.rudder = box(c, 0.5, 0.835, 0.025, 0.15, AMBER, { centered = true, z = 5 })
		r.rudderText = text(c, "", 0.72, 0.69, 0.24, 0.08, GREEN)
		return r
	end,
	update = function(r, d, screen, ship)
		local h = d.heading
		local base = math.floor(h / 5) * 5 - 20
		local frac = (h - (base + 20)) / 5 * 0.107
		for k, t in ipairs(r.ticks) do
			t.tick.Position = UDim2.new(0.07 + (k - 1) * 0.107 - frac, 0, 0.03, 0)
			if t.num then
				t.num.Text = string.format("%03d", (base + (k - 1) * 5) % 360)
				t.num.Position = UDim2.new(0.03 + (k - 1) * 0.107 - frac, 0, 0.12, 0)
			end
		end
		r.hdg.Text = string.format("%05.1f", h)
		r.crs.Text = string.format("ORD CRS   %03d", math.floor((ship and ship:GetAttribute("OrderedCourse")) or h + 0.5) % 360)
		r.spd.Text = string.format("SPEED  %4.1f KT", d.speed)
		local order = (ship and ship:GetAttribute("EngineOrder")) or (d.speed > 25 and "AHEAD FLANK" or d.speed > 15 and "AHEAD STD" or d.speed > 2 and "AHEAD 1/3" or "ALL STOP")
		r.eng.Text = "ENG  " .. order
		r.rpm.Text = string.format("RPM %3d", math.floor(d.speed * 6.2))
		local rudder = (ship and ship:GetAttribute("Rudder")) or 0
		r.rudder.Position = UDim2.new(0.5 + rudder / 35 * 0.4, 0, 0.835, 0)
		r.rudderText.Text = (rudder == 0) and "AMIDSHIPS" or string.format("%d %s", math.abs(rudder), rudder > 0 and "S" or "P")
	end,
}

PAGES.radar = {
	build = function(c)
		local r = { blips = {} }
		for _, size in ipairs({ 0.9, 0.6, 0.3 }) do
			box(c, 0.5, 0.52, size, size, GREEN, { round = true, square = true, centered = true, hollow = true, outline = GREEN, outlineWidth = 1 })
		end
		r.sweep = box(c, 0.5, 0.52, 0.01, 0.45, GREEN, { centered = true, z = 4 })
		r.sweep.AnchorPoint = Vector2.new(0.5, 1)
		r.sweep.Position = UDim2.new(0.5, 0, 0.52, 0)
		r.range = text(c, "", 0.02, 0.9, 0.5, 0.08, BLUE)
		r.count = text(c, "", 0.6, 0.9, 0.38, 0.08, AMBER)
		r.angle = 0
		return r
	end,
	update = function(r, d, screen, ship)
		r.angle = (r.angle + 30) % 360
		r.sweep.Rotation = r.angle
		for _, b in ipairs(r.blips) do
			b:Destroy()
		end
		r.blips = {}
		local range = (ship and ship:GetAttribute("RadarRange")) or 2000 -- studs
		local center = screen.Position
		local root = ship and ship.PrimaryPart
		local count = 0
		for _, player in ipairs(Players:GetPlayers()) do
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp then
				local rel = hrp.Position - (root and root.Position or center)
				local dist = Vector3.new(rel.X, 0, rel.Z).Magnitude
				-- only contacts off the ship (aircraft, boats) and in range
				if dist > 600 and dist < range then
					local x = 0.5 + rel.X / range * 0.45 * 0.6
					local y = 0.52 + rel.Z / range * 0.45
					table.insert(r.blips, box(r.sweep.Parent, x, y, 0.035, 0.035, AMBER, { round = true, square = true, centered = true, z = 5 }))
					count = count + 1
				end
			end
		end
		r.range.Text = string.format("RNG %.1f NM", range * 1.15 / 6076)
		r.count.Text = string.format("TRACKS %d", count)
	end,
}

PAGES.chart = {
	build = function(c)
		local r = {}
		box(c, 0.03, 0.03, 0.94, 0.76, Color3.fromRGB(14, 34, 60))
		for k = 1, 4 do
			box(c, 0.03 + 0.188 * k, 0.03, 0.006, 0.76, BLUE, { z = 4 })
			box(c, 0.03, 0.03 + 0.152 * k, 0.94, 0.01, BLUE, { z = 4 })
		end
		r.track = box(c, 0.5, 0.41, 0.012, 0.5, AMBER, { centered = true, z = 5 })
		box(c, 0.5, 0.41, 0.05, 0.05, GREEN, { round = true, square = true, centered = true, z = 6 })
		r.info = text(c, "", 0.03, 0.85, 0.94, 0.12, GREEN)
		return r
	end,
	update = function(r, d)
		r.track.Rotation = d.heading
		r.info.Text = string.format("HDG %03d   SPD %.1f KT   %s", math.floor(d.heading + 0.5) % 360, d.speed, os.date("!%H:%MZ"))
	end,
}

local function rowsPage(rowsFn)
	return {
		build = function(c)
			local r = { rows = {} }
			for k = 1, 6 do
				local y = 0.04 + (k - 1) * 0.155
				r.rows[k] = { text(c, "", 0.04, y, 0.52, 0.12, BLUE), text(c, "", 0.58, y, 0.38, 0.12, GREEN) }
			end
			return r
		end,
		update = function(r, d, screen, ship)
			local rows = rowsFn(d, screen, ship)
			for k, row in ipairs(r.rows) do
				local item = rows[k]
				row[1].Text = item and item[1] or ""
				row[2].Text = item and item[2] or ""
				row[2].TextColor3 = (item and item[3]) or GREEN
			end
		end,
	}
end

local function attr(ship, name, default)
	local v = ship and ship:GetAttribute(name)
	if v == nil then
		return default
	end
	return v
end

PAGES.engine = rowsPage(function(d, _, ship)
	local load = math.clamp(d.speed / 30, 0, 1)
	local rows = {}
	for k = 1, 4 do
		table.insert(rows, { "SHAFT " .. k, string.format("%3d RPM", math.floor(d.speed * 6.2)) })
	end
	local r1, r2 = attr(ship, "Reactor1Power", nil), attr(ship, "Reactor2Power", nil)
	table.insert(rows, { "REACTORS 1 / 2", string.format("%s / %s", r1 and (tostring(r1) .. "%") or "--", r2 and (tostring(r2) .. "%") or "--"), (r1 or r2) and GREEN or Color3.fromRGB(90, 100, 96) })
	table.insert(rows, { "ENGINE ORDER", attr(ship, "EngineOrder", d.speed > 2 and "AHEAD" or "ALL STOP"), AMBER })
	return rows
end)

PAGES.flight = rowsPage(function(_, _, ship)
	return {
		{ "CAT 1", attr(ship, "Cat1", "READY") },
		{ "CAT 2", attr(ship, "Cat2", "READY") },
		{ "CAT 3", attr(ship, "Cat3", "STANDBY"), AMBER },
		{ "CAT 4", attr(ship, "Cat4", "STANDBY"), AMBER },
		{ "ARRESTING WIRES", attr(ship, "Wires", "4 SET") },
		{ "DECK", attr(ship, "DeckStatus", "GREEN") },
	}
end)

PAGES.comms = rowsPage(function(_, _, ship)
	return {
		{ "BRIDGE-TO-BRIDGE", "CH 16" },
		{ "TACTICAL", "SECURE" },
		{ "AIR CONTROL", "ACTIVE" },
		{ "SATCOM", "LINKED" },
		{ "1MC", attr(ship, "Alert", nil) and "ALERT" or "STANDBY", AMBER },
		{ "PLAYERS ONLINE", tostring(#Players:GetPlayers()) },
	}
end)

PAGES.wind = rowsPage(function(d)
	local rel = (d.windDir - d.heading) % 360
	local side = rel <= 180 and "S" or "P"
	local relDeg = rel <= 180 and rel or 360 - rel
	-- wind over deck = true wind + ship's own speed from ahead (rough)
	local wod = d.windSpeed + d.speed * math.cos(math.rad(relDeg))
	return {
		{ "WIND OVER DECK", string.format("%03d%s %d KT", math.floor(relDeg + 0.5), side, math.floor(wod + 0.5)) },
		{ "TRUE WIND", string.format("%03d / %d KT", math.floor(d.windDir) % 360, math.floor(d.windSpeed)) },
		{ "SHIP HEADING", string.format("%03d", math.floor(d.heading + 0.5) % 360) },
		{ "SHIP SPEED", string.format("%.1f KT", d.speed) },
		{ "RECOVERY", (relDeg < 15 and wod >= 25) and "IN LIMITS" or "OUT OF LIMITS", (relDeg < 15 and wod >= 25) and GREEN or AMBER },
	}
end)

PAGES.arresting = rowsPage(function(_, _, ship)
	return {
		{ "WIRE 1", attr(ship, "Wire1", "SET") },
		{ "WIRE 2", attr(ship, "Wire2", "SET") },
		{ "WIRE 3", attr(ship, "Wire3", "SET") },
		{ "WIRE 4", attr(ship, "Wire4", "SET") },
		{ "BARRICADE", attr(ship, "Barricade", "STOWED"), AMBER },
		{ "RETRACT", "READY" },
	}
end)

PAGES.status = rowsPage(function(d, _, ship)
	return {
		{ "REACTOR 1", attr(ship, "Reactor1", "--") },
		{ "REACTOR 2", attr(ship, "Reactor2", "--") },
		{ "MATERIAL CONDITION", d.condition, AMBER },
		{ "ELEVATORS", attr(ship, "Elevators", "4 UP") },
		{ "FLIGHT QUARTERS", attr(ship, "FlightQuarters", "SET") },
		{ "DAMAGE CONTROL", attr(ship, "DamageControl", "NO ALARMS") },
	}
end)

PAGES.lens = {
	build = function(c)
		local r = { cells = {} }
		box(c, 0.45, 0.06, 0.1, 0.62, DARK)
		for k = 0, 4 do
			r.cells[k] = box(c, 0.46, 0.08 + k * 0.12, 0.08, 0.1, Color3.fromRGB(70, 50, 20), { z = 4 })
		end
		box(c, 0.15, 0.34, 0.28, 0.06, GREEN, { z = 4 })
		box(c, 0.57, 0.34, 0.28, 0.06, GREEN, { z = 4 })
		r.info = text(c, "", 0.03, 0.8, 0.94, 0.14, BLUE)
		return r
	end,
	update = function(r, _, _, ship)
		local ball = math.clamp(attr(ship, "Meatball", 2), 0, 4)
		for k = 0, 4 do
			r.cells[k].BackgroundColor3 = (k == ball) and AMBER or Color3.fromRGB(70, 50, 20)
		end
		r.info.Text = "IFLOLS  GLIDESLOPE " .. tostring(attr(ship, "Glideslope", 3.5)) .. " DEG"
	end,
}

PAGES.board = {
	build = function(c)
		local r = { lines = {} }
		for k = 1, 6 do
			r.lines[k] = text(c, "", 0.03, 0.03 + (k - 1) * 0.16, 0.94, 0.13, GREEN)
		end
		return r
	end,
	update = function(r, _, _, ship)
		local lines = string.split(attr(ship, "Board", "NO AIRCRAFT SPOTTED"), "\n")
		for k, label in ipairs(r.lines) do
			label.Text = lines[k] or ""
		end
	end,
}

PAGES.tv = {
	build = function(c)
		local r = {}
		box(c, 0.03, 0.03, 0.94, 0.76, Color3.fromRGB(40, 46, 52))
		box(c, 0.48, 0.06, 0.008, 0.7, GREEN, { z = 4 })
		box(c, 0.2, 0.4, 0.6, 0.012, GREEN, { z = 4 })
		r.info = text(c, "", 0.03, 0.85, 0.94, 0.12, RED)
		return r
	end,
	update = function(r, _, screen)
		local title = screen and screen:GetAttribute("ScreenTitle") or ""
		if title == "" or title == "CCTV" then
			title = "PLAT CAM 1"
		end
		r.info.Text = title .. "   " .. os.date("!%H:%M:%SZ") .. "   REC"
	end,
}

-- notice board / plan of the day: the ship's "Notice" attribute, one line per \n
PAGES.notice = {
	build = function(c)
		local r = { lines = {} }
		for k = 1, 7 do
			r.lines[k] = text(c, "", 0.04, 0.02 + (k - 1) * 0.135, 0.92, 0.12, (k == 1) and AMBER or GREEN)
		end
		return r
	end,
	update = function(r, _, screen, ship)
		local notice = screen:GetAttribute("ScreenText") or attr(ship, "Notice", "PLAN OF THE DAY\n0600 REVEILLE\n0630 BREAKFAST\n0800 QUARTERS\n1130 LUNCH\n1300 FLIGHT OPS\n" .. os.date("!%H:%MZ"))
		local lines = string.split(notice, "\n")
		for k, label in ipairs(r.lines) do
			label.Text = lines[k] or ""
		end
	end,
}

-- spawn terminal idle page: location + free pads; the full spawn screen is the
-- player GUI (AircraftSpawnClient), this is what everyone else sees
PAGES.spawn = {
	build = function(c)
		local r = {}
		r.title = text(c, "SELECT AIRCRAFT", 0.04, 0.05, 0.92, 0.2, AMBER)
		r.loc = text(c, "", 0.04, 0.3, 0.92, 0.16, GREEN)
		r.pads = text(c, "", 0.04, 0.5, 0.92, 0.16, GREEN)
		r.hint = text(c, "PRESS TO OPEN", 0.04, 0.75, 0.92, 0.16, GREEN)
		return r
	end,
	update = function(r, _, screen)
		local node, loc = screen, nil
		while node and not loc do
			loc = node:GetAttribute("SpawnLocation")
			node = node.Parent
		end
		loc = loc or "-"
		local names = { FlightDeck = "FLIGHT DECK", Hangar = "HANGAR BAY", BunkerHangar = "BUNKER HANGAR", BunkerHelipad = "SUMMIT HELIPAD", BunkerGarage = "BUNKER GARAGE" }
		r.loc.Text = "AT  " .. (names[loc] or string.upper(loc))
		local free, total = 0, 0
		for _, pad in ipairs(CollectionService:GetTagged("AircraftSpawnPad")) do
			if pad:GetAttribute("SpawnLocation") == loc then
				total = total + 1
				if not pad:GetAttribute("Occupied") then
					free = free + 1
				end
			end
		end
		local garage = (loc == "BunkerGarage")
		r.title.Text = garage and "SELECT VEHICLE" or "SELECT AIRCRAFT"
		r.pads.Text = string.format(garage and "BAYS FREE %d / %d" or "PADS FREE %d / %d", free, total)
		r.hint.Visible = (os.clock() % 2) < 1.4
	end,
}

-- lift floor indicator: the lift model's "At" attribute (BunkerLifts)
PAGES.lift = {
	build = function(c)
		local r = {}
		r.at = text(c, "", 0.04, 0.08, 0.92, 0.5, AMBER)
		r.arrow = text(c, "", 0.04, 0.6, 0.92, 0.36, GREEN)
		return r
	end,
	update = function(r, _, screen)
		local node, at = screen, nil
		while node and at == nil do
			at = node:GetAttribute("At")
			node = node.Parent
		end
		at = at or ""
		local moving = string.find(at, "moving", 1, true) ~= nil
		r.at.Text = string.upper((string.gsub(at, "^moving to ", "")))
		r.arrow.Text = moving and ((os.clock() % 1 < 0.5) and ">>" or " >") or ""
	end,
}

-- custom text page (ScreenText attribute or control:Fire("text", ...))
PAGES.text = {
	build = function(c)
		local r = { lines = {} }
		for k = 1, 7 do
			r.lines[k] = text(c, "", 0.04, 0.02 + (k - 1) * 0.135, 0.92, 0.12, GREEN)
		end
		return r
	end,
	update = function(r, _, screen)
		local lines = string.split(screen:GetAttribute("ScreenText") or "", "\n")
		for k, label in ipairs(r.lines) do
			label.Text = lines[k] or ""
		end
	end,
}

-- ------------------------------------------------------------ engine room feeds
-- Structured pages: labels, units and gauge bars are fixed; values only come
-- from inputs (screen attribute first, then the ship model).
-- { label, key, unit, min, max }: min / max draw a bar. {P} = the screen's
-- Plant attribute, {S} = its Shaft attribute.

local DIM = Color3.fromRGB(90, 100, 96)

local FEEDS = {
	reactor = {
		fields = {
			{ "REACTOR POWER", "Reactor{P}Power", "%", 0, 100 },
			{ "PRIMARY TEMP", "Reactor{P}Temp", "F", 400, 600 },
			{ "PRIMARY PRESS", "Reactor{P}Pressure", "PSI", 1500, 2500 },
			{ "PRESSURIZER LVL", "Reactor{P}PzrLevel", "%", 0, 100 },
			{ "ROD HEIGHT", "Reactor{P}Rods", "IN", 0, 100 },
			{ "COOLANT PUMPS", "Reactor{P}Pumps", "" },
			{ "SCRAM", "Reactor{P}Scram", "" },
		},
	},
	steam = {
		fields = {
			{ "S/G A LEVEL", "Plant{P}SGALevel", "%", 0, 100 },
			{ "S/G B LEVEL", "Plant{P}SGBLevel", "%", 0, 100 },
			{ "S/G C LEVEL", "Plant{P}SGCLevel", "%", 0, 100 },
			{ "S/G D LEVEL", "Plant{P}SGDLevel", "%", 0, 100 },
			{ "STEAM PRESS", "Plant{P}SteamPress", "PSI", 0, 1200 },
			{ "FEED FLOW", "Plant{P}FeedFlow", "%", 0, 100 },
		},
	},
	propulsion = {
		fields = {
			{ "SHAFT RPM", "Shaft{S}RPM", "RPM", 0, 250 },
			{ "THROTTLE", "Shaft{S}Throttle", "%", -100, 100 },
			{ "HP STEAM", "Plant{P}SteamPress", "PSI", 0, 1200 },
			{ "CONDENSER VAC", "Plant{P}Vacuum", "INHG", 0, 30 },
			{ "LUBE OIL PRESS", "Shaft{S}LubePress", "PSI", 0, 60 },
			{ "GEAR TEMP", "Shaft{S}GearTemp", "F", 0, 250 },
			{ "SHAFT ORDER", "Shaft{S}Order", "" },
		},
	},
	electrical = {
		fields = {
			{ "SSTG {P}A LOAD", "Plant{P}SSTGALoad", "KW", 0, 8000 },
			{ "SSTG {P}B LOAD", "Plant{P}SSTGBLoad", "KW", 0, 8000 },
			{ "BUS VOLTAGE", "Plant{P}BusVolts", "V", 0, 500 },
			{ "FREQUENCY", "Plant{P}Freq", "HZ", 55, 65 },
			{ "EMERG DIESEL", "EmergDiesel", "" },
			{ "SHORE POWER", "ShorePower", "" },
		},
	},
	aux = {
		fields = {
			{ "FIRE MAIN", "FireMainPress", "PSI", 0, 200 },
			{ "DISTILLER OUT", "Plant{P}Distiller", "GPD", 0, 100000 },
			{ "FEED TANK", "Plant{P}FeedTank", "%", 0, 100 },
			{ "LP AIR", "Plant{P}LPAir", "PSI", 0, 150 },
			{ "HP AIR", "Plant{P}HPAir", "PSI", 0, 3000 },
			{ "CHILLED WATER", "Plant{P}ChW", "F", 30, 60 },
		},
	},
}

local function feedKey(key, screen)
	local plant = tostring(screen:GetAttribute("Plant") or 1)
	local shaft = tostring(screen:GetAttribute("Shaft") or 1)
	local out = key:gsub("{P}", plant):gsub("{S}", shaft)
	return out
end

local function feedValue(key, screen, ship)
	local v = screen:GetAttribute(key)
	if v == nil and ship then
		v = ship:GetAttribute(key)
	end
	return v
end

local function feedPage(spec)
	return {
		build = function(c)
			local r = { rows = {} }
			r.state = text(c, "", 0.58, 0.005, 0.4, 0.075, AMBER)
			local n = #spec.fields
			local rowH = 0.9 / n
			for k = 1, n do
				local y = 0.09 + (k - 1) * rowH
				local row = {}
				row.label = text(c, "", 0.03, y, 0.4, rowH * 0.62, BLUE)
				row.value = text(c, "", 0.44, y, 0.3, rowH * 0.62, GREEN)
				row.unit = text(c, "", 0.76, y, 0.21, rowH * 0.62, BLUE)
				if spec.fields[k][4] then
					row.h = rowH * 0.18
					box(c, 0.44, y + rowH * 0.68, 0.53, row.h, DARK, { hollow = true, outline = DIM, outlineWidth = 1 })
					row.fill = box(c, 0.44, y + rowH * 0.68, 0, row.h, GREEN, { z = 4 })
				end
				r.rows[k] = row
			end
			return r
		end,
		update = function(r, _, screen, ship)
			local got = 0
			for k, f in ipairs(spec.fields) do
				local row = r.rows[k]
				local v = feedValue(feedKey(f[2], screen), screen, ship)
				row.label.Text = feedKey(f[1], screen)
				row.unit.Text = f[3]
				if v == nil then
					-- no input yet: structure only
					row.value.Text = "--"
					row.value.TextColor3 = DIM
					if row.fill then
						row.fill.Size = UDim2.new(0, 0, row.h, 0)
					end
				else
					got = got + 1
					local num = tonumber(v)
					local lo, hi = f[4], f[5]
					local inRange = (num == nil or lo == nil) or (num >= lo and num <= hi)
					row.value.Text = (num and math.floor(num) ~= num) and string.format("%.1f", num) or tostring(v)
					row.value.TextColor3 = inRange and GREEN or AMBER
					if row.fill then
						local frac = (num and lo) and math.clamp((num - lo) / (hi - lo), 0, 1) or 0
						row.fill.Size = UDim2.new(0.53 * frac, 0, row.h, 0)
						row.fill.BackgroundColor3 = inRange and GREEN or AMBER
					end
				end
			end
			r.state.Text = (got == 0) and "AWAITING INPUT" or ((got < #spec.fields) and "PARTIAL FEED" or "LIVE")
			r.state.TextColor3 = (got == 0) and AMBER or GREEN
		end,
	}
end

for kind, spec in pairs(FEEDS) do
	PAGES[kind] = feedPage(spec)
end

-- overhead repeaters: cells named in the "Cells" attribute
local REPEATER = {
	HDG = function(d) return string.format("%03d", math.floor(d.heading + 0.5) % 360) end,
	["SHIP HDG"] = function(d) return string.format("%03d", math.floor(d.heading + 0.5) % 360) end,
	SPD = function(d) return string.format("%.1f", d.speed) end,
	SPEED = function(d) return string.format("%.1f KT", d.speed) end,
	["SHIP SPEED"] = function(d) return string.format("%.1f KT", d.speed) end,
	WIND = function(d) return string.format("%03d/%d", math.floor(d.windDir) % 360, math.floor(d.windSpeed)) end,
	["REL WIND"] = function(d) return string.format("%03d", math.floor((d.windDir - d.heading) % 360)) end,
	TIME = function() return os.date("!%H%MZ") end,
	ZULU = function() return os.date("!%H%MZ") end,
	COND = function(d) return d.condition end,
	RUDDER = function(_, ship) local r = attr(ship, "Rudder", 0); return r == 0 and "0" or string.format("%d%s", math.abs(r), r > 0 and "S" or "P") end,
	DEPTH = function(_, ship) return tostring(attr(ship, "Depth", "2400 FM")) end,
	DECK = function(_, ship) return tostring(attr(ship, "DeckStatus", "GREEN")) end,
	STATUS = function(_, ship) return tostring(attr(ship, "FlightStatus", "OPEN")) end,
	["NEXT EVENT"] = function(_, ship) return tostring(attr(ship, "NextEvent", "--")) end,
	BINGO = function(_, ship) return tostring(attr(ship, "Bingo", "--")) end,
	FLT = function(_, ship) return tostring(attr(ship, "FlightQuarters", "SET")) end,
	["GYRO HDG"] = function(d) return string.format("%05.1f", d.heading) end,
}

local function updateRepeater(screen, d)
	local gui = screen:FindFirstChild("ScreenGui")
	if not gui then
		return
	end
	local cells = string.split(screen:GetAttribute("Cells") or "", "|")
	for k, label in ipairs(cells) do
		local value = gui:FindFirstChild("Value" .. k)
		if value then
			local key = string.upper(label)
			local fn = REPEATER[key]
			if not fn then
				local best = 0
				for name, f in pairs(REPEATER) do
					if #name > best and string.find(key, name, 1, true) then
						fn, best = f, #name
					end
				end
			end
			local custom = screen:GetAttribute("Value" .. k)
			value.Text = custom and tostring(custom) or (fn and fn(d, findShip(screen))) or "--"
		end
	end
end

-- ------------------------------------------------------------ screen state

local screens = {} -- part -> { kind, refs, content, standby, banner }
local alert = nil -- { text, color, untilTime }

local function clearContent(state)
	if state.content then
		state.content:ClearAllChildren()
	end
	state.refs = nil
	state.kind = nil
end

local function setup(part)
	if screens[part] then
		return
	end
	local gui = part:FindFirstChild("ScreenGui")
	if not gui then
		return
	end
	local state = {
		gui = gui,
		content = gui:FindFirstChild("Content"),
		standby = gui:FindFirstChild("Standby"),
	}
	screens[part] = state
	part.Destroying:Connect(function()
		screens[part] = nil
	end)
end

local function wantedKind(part)
	if part:GetAttribute("ScreenOff") then
		return nil
	end
	local kind = part:GetAttribute("ScreenKind")
	if part:GetAttribute("ScreenText") then
		return (kind == "notice") and "notice" or "text"
	end
	if kind == "text" then
		return nil -- free text screens stay on STANDBY until something is sent
	end
	if kind == "repeater" then
		return "repeater"
	end
	return PAGES[kind] and kind or nil
end

local function showBanner(state, on)
	local gui = state.gui
	local banner = gui:FindFirstChild("AlertBanner")
	if on and not banner then
		banner = Instance.new("TextLabel")
		banner.Name = "AlertBanner"
		banner.Position = UDim2.new(0, 0, 0.14, 0)
		banner.Size = UDim2.new(1, 0, 0.18, 0)
		banner.BorderSizePixel = 0
		banner.BackgroundTransparency = 0
		banner.ZIndex = 9
		banner.TextScaled = true
		banner.Font = Enum.Font.GothamBold
		banner.TextColor3 = WHITE
		banner.Parent = gui
	end
	if banner then
		banner.Visible = on and true or false
		if on then
			banner.Text = alert.text
			banner.BackgroundColor3 = alert.color
		end
	end
end

local function refresh()
	local now = os.clock()
	if alert and alert.untilTime and now > alert.untilTime then
		alert = nil
	end
	local dataCache = {}
	for part, state in pairs(screens) do
		if part.Parent then
			local ship = findShip(part)
			local d = dataCache[ship or 0]
			if not d then
				d = shipData(ship)
				dataCache[ship or 0] = d
			end
			-- the ship model's own Alert attribute counts too
			local shipAlert = ship and ship:GetAttribute("Alert")
			local activeAlert = alert or (shipAlert and { text = shipAlert, color = ship:GetAttribute("AlertColor") or RED })
			local kind = wantedKind(part)
			if kind == "repeater" then
				updateRepeater(part, d)
			elseif state.content then
				if kind ~= state.kind then
					clearContent(state)
					if kind then
						state.refs = PAGES[kind].build(state.content)
						state.kind = kind
					end
				end
				if state.standby then
					state.standby.Visible = (kind == nil)
				end
				if kind then
					local ok, err = pcall(PAGES[kind].update, state.refs, d, part, ship)
					if not ok then
						warn("CarrierScreens:", part:GetFullName(), err)
					end
				end
			end
			local saved = alert
			alert = activeAlert
			showBanner(state, activeAlert ~= nil and state.content ~= nil)
			alert = saved
		end
	end
end

-- ------------------------------------------------------------ control

local function matches(part, target)
	if typeof(target) == "Instance" then
		return part == target
	end
	return part:GetAttribute("Station") == target or part:GetAttribute("ScreenKind") == target or part.Name == target
end

local control = ServerStorage:FindFirstChild("CarrierScreensControl")
if not control then
	control = Instance.new("BindableEvent")
	control.Name = "CarrierScreensControl"
	control.Parent = ServerStorage
end

control.Event:Connect(function(command, a, b, c)
	if command == "alert" then
		alert = { text = tostring(a), color = b or RED, untilTime = c and (os.clock() + c) or nil }
	elseif command == "clearAlert" then
		alert = nil
	elseif command == "feed" then
		-- engine room feed value on every ship that has screens
		local done = {}
		for part in pairs(screens) do
			local ship = findShip(part)
			if ship and not done[ship] then
				done[ship] = true
				ship:SetAttribute(tostring(a), b)
			end
		end
	else
		for part in pairs(screens) do
			if matches(part, a) then
				if command == "text" then
					part:SetAttribute("ScreenOff", nil)
					part:SetAttribute("ScreenText", tostring(b))
				elseif command == "kind" then
					part:SetAttribute("ScreenOff", nil)
					part:SetAttribute("ScreenText", nil)
					part:SetAttribute("ScreenKind", b)
				elseif command == "off" then
					part:SetAttribute("ScreenOff", true)
				end
			end
		end
	end
	refresh()
end)

for _, part in ipairs(CollectionService:GetTagged(TAG)) do
	setup(part)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(setup)

-- the builder can run after this script starts: pick up late screens
task.spawn(function()
	while true do
		refresh()
		task.wait(TICK)
	end
end)

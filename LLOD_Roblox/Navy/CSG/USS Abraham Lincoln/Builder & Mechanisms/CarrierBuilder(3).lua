-- CarrierBuilder (ModuleScript, ServerScriptService)
-- Builds a detailed USS Abraham Lincoln (CVN-72, Nimitz class).
--
--   local CarrierBuilder = require(game.ServerScriptService.CarrierBuilder)
--   CarrierBuilder.build(workspace)
--
-- What it builds:
--   * Lofted hull from 28 stations: fine waterline entry, flared bow, round
--     bilge, rising stern, transom, bulbous bow, bilge keels, propellers,
--     shaft struts, rudders, anchors. Red antifouling below Y -3, black boot
--     topping -3..1, haze gray above.
--   * Asymmetric flight deck with angled landing area, 4 deck-edge elevators,
--     sponsons, weapon platforms
--   * Interior: hold, 4th / 3rd / 2nd deck, hangar deck, gallery (03) deck and
--     a 5-level island. Every 80-stud bay has inboard and outboard
--     compartments, a cross-passageway, and (2nd deck and gallery) port and
--     starboard wing passageways. 170+ named, numbered compartments.
--   * Watertight doors (quick-acting and dogged), sliding hangar doors, ladders
--   * Navy signs: bullseyes (deck-frame-position-use), frame stencils,
--     wayfinding stencils, damage control X / Y / Z tags
--   * Bridge, flag bridge, Pri-Fly and flight deck control consoles
--   * Radars, and deck mounts on Yaw / Pitch Motor6D pivots
--   * Engine rooms in the hold: 2 reactor plants, 4 shaft lines with turbines
--     and reduction gears, generators, compressors, distillers, switchboards
--   * Hangar bay outfit: 3 CONFLAG stations, tool crib, parts cage and
--     maintenance control rooms, support equipment, AFFF piping, padeyes
--
-- Still NOT built: furniture, aircraft, any control logic for the mounts.
--
-- Companion scripts (both are Scripts in ServerScriptService):
--   * CarrierElevator - drives everything tagged "CarrierElevator"
--   * CarrierDoors    - drives everything tagged "CarrierDoor"
--
-- Axes: bow = -Z, stern = +Z, port = -X, starboard = +X, waterline = Y 0.

local CollectionService = game:GetService("CollectionService")

local CarrierBuilder = {}

local DOOR_SILL = 0.15
local DETAIL_FINE_SIZE = 1.2 -- detail parts this small are hidden on Medium and Low
local DETAIL_SIZE = 6 -- detail parts up to this size are hidden on Low -- watertight door lip, about 2 inches (players walk over it)

local CONFIG = {
	shipName = "ABRAHAM LINCOLN",
	hullNumber = "72",

	lengthOverall = 950,
	waterlineLength = 905,
	flightDeckWidth = 220, -- 128 to port + 92 to starboard
	hullBeam = 117,
	draft = 34,
	keelToMast = 180,
	flightDeckHeight = 50,

	hangar = Vector3.new(94, 23, 596),
	elevator = Vector3.new(44.6, 3, 74),

	hangarDeckY = 18,
	hangarCeilingY = 41,
	flightDeckY = 50,

	angledDeckDegrees = 9,
	catapultCount = 4,
	arrestingWireCount = 4,

	elevatorSpeed = 7, -- studs per second

	-- true: every fixed part is welded to the keel (ship can sail later).
	-- false: fixed parts stay anchored (lightest for a ship that never moves).
	weldToHull = true,

	-- Turn sections off to save parts on weak devices.
	build = {
		lowerDecks = true, -- hold, 4th, 3rd, 2nd deck compartments
		galleryDeck = true, -- compartments between hangar roof and flight deck
		island = true,
		radars = true,
		weapons = true,
		markings = true,
		deckLights = true,
		interiorLights = true, -- PointLights in the ceiling fixtures
		doorDetail = true, -- frames, handwheels, dogs, hinges on watertight doors
		signs = true, -- bullseyes, frame stencils, wayfinding, DC tags
		consoles = true, -- bridge / Pri-Fly / flight deck control computers
		hullDetail = true, -- bilge keels, shaft struts, anchors, draft marks
		doorDetailHigh = true, -- rounded doors, gaskets, X/Y/Z markings, hazard-striped lips
		consoleDetail = true, -- bezels, buttons, trackballs, handsets on every console
		islandDetail = true, -- window frames + wipers, console mats, overhead trays, command chair extras
		liveScreens = true, -- extra blank screens in offices, messes, lounges, passageways (fed by CarrierScreens)
		lightDetail = true, -- wire guards and end caps on light fixtures, alarm beacons
		exteriorDetail = true, -- deck-edge safety nets, LSO platform, catwalk fuel stations, stern name, flag bags
		weaponDetail = true, -- gatling barrels, RAM cells, missile noses, danger circles
		radarDetail = true, -- radar array faces, feed horns, pedestals, mast cable runs
		detailTags = true, -- tag small detail for the CarrierGraphics client script (High / Medium / Low)
		groundEquipment = true, -- tugs, tool cabinets, fire carts, ground power in the hangar + junkyard
		spawnSystem = true, -- aircraft spawn terminals + spawn pads (AircraftSpawn scripts)
		playerSpawns = false, -- SpawnLocations in the hangar bay (turn on if the place has none of its own)
		furniture = true,
		roomSplit = true, -- long halls cut into 2-3 smaller rooms with joiner partitions
		furnitureDetail = true, -- curtains, reading lights, gauges, pots, headrest covers... in busy spaces -- bunks, tables, galley ranges, machinery... in every compartment
		piping = true, -- pipes and cable trays along passageways and rooms
		overhead = true, -- deck beams under every deck (frame spacing)
		safety = true, -- fire stations, extinguishers, phones, EEBDs, warning signs
		engineRooms = true, -- hold: reactors + steam generators, turbines + reduction gears + shafts, SSTGs, switchboards
		specialRooms = true, -- jet engine / airframes shops, steering gear, windlass, lockers, stores, magazines, battle dressing
		hangarOutfit = true, -- hangar bay: CONFLAG stations, tool crib / parts cage / maintenance office, support equipment, AFFF mains, wall frames, padeyes
	},
}

CarrierBuilder.CONFIG = CONFIG

-- =============================================================
-- PALETTE
-- =============================================================

local COLOR = {
	haze = Color3.fromRGB(128, 134, 139), -- haze gray topsides
	hazeDark = Color3.fromRGB(94, 99, 104),
	deck = Color3.fromRGB(56, 58, 61), -- flight deck non-skid
	hangarDeck = Color3.fromRGB(76, 79, 82),
	antifoul = Color3.fromRGB(104, 36, 32), -- below the waterline
	boot = Color3.fromRGB(24, 24, 27), -- boot topping at the waterline

	-- Interior paint. Matte, toned-down Navy colors; one tint per deck so the
	-- deck you are on is recognisable at a glance.
	-- (real Navy interiors: white almost everywhere, pastel green in the
	-- older living spaces, light gray in working spaces)
	paintHold = Color3.fromRGB(222, 224, 218), -- machinery spaces: white
	paintDeck4 = Color3.fromRGB(206, 210, 208), -- light gray
	paintDeck3 = Color3.fromRGB(188, 208, 190), -- pastel green
	paintDeck2 = Color3.fromRGB(228, 226, 214), -- soft white
	paintGallery = Color3.fromRGB(214, 220, 224), -- white with a cool tint
	paintIsland = Color3.fromRGB(216, 219, 217),
	bulkhead = Color3.fromRGB(218, 221, 216),

	interiorDeck = Color3.fromRGB(52, 70, 80), -- blue-gray deck tile
	livingDeck = Color3.fromRGB(58, 78, 62), -- green deck tile
	machineryDeck = Color3.fromRGB(96, 52, 44), -- red deck in machinery spaces
	door = Color3.fromRGB(126, 132, 134),
	doorFrame = Color3.fromRGB(92, 97, 100),
	dark = Color3.fromRGB(36, 37, 40),
	white = Color3.fromRGB(238, 238, 234),
	black = Color3.fromRGB(16, 16, 18),
	yellow = Color3.fromRGB(236, 190, 32),
	red = Color3.fromRGB(196, 34, 34),
	green = Color3.fromRGB(40, 200, 90),
	blue = Color3.fromRGB(60, 120, 255),
	amber = Color3.fromRGB(255, 170, 30),
	amberOff = Color3.fromRGB(110, 80, 30),
	glass = Color3.fromRGB(150, 200, 210),
	radome = Color3.fromRGB(232, 232, 226),
	bronze = Color3.fromRGB(150, 112, 52),
	signBlue = Color3.fromRGB(22, 40, 78),
	stencil = Color3.fromRGB(226, 224, 210), -- wayfinding plate
	console = Color3.fromRGB(66, 74, 82),
	consoleDark = Color3.fromRGB(30, 33, 38),
	consoleDoor = Color3.fromRGB(84, 92, 100),
	screen = Color3.fromRGB(8, 14, 12),
	screenGreen = Color3.fromRGB(70, 255, 130),
	screenAmber = Color3.fromRGB(255, 190, 70),
	screenBlue = Color3.fromRGB(110, 190, 255),
	lightWarm = Color3.fromRGB(255, 244, 214),
	lightCool = Color3.fromRGB(226, 238, 255),
}

local MAT = {
	steel = Enum.Material.Plaster, -- exterior plating: painted steel, matte (no shine)
	paint = Enum.Material.Plaster, -- interior bulkheads and doors (matte)
	deck = Enum.Material.Asphalt,
	plate = Enum.Material.Concrete, -- non-skid walking surfaces
	smooth = Enum.Material.Plaster, -- radomes, signs, small fittings
	lens = Enum.Material.SmoothPlastic, -- light fixture lenses
	glass = Enum.Material.Glass,
	neon = Enum.Material.Neon,
}

-- Damage control material condition tags.
local DC_COLOR = {
	X = COLOR.black,
	Y = COLOR.yellow,
	Z = COLOR.red,
}

-- Which condition a door gets, from the use letter of its compartment.
local DC_CLASS = {
	A = "X", -- stowage: closed unless in use
	M = "X", -- ammunition
	T = "X", -- trunks
	E = "Y", -- engineering
	Q = "Y", -- shops, offices, galleys
	C = "Y", -- control
	L = "Z", -- living spaces and passageways
}

-- =============================================================
-- SHARED GEOMETRY
-- =============================================================

local UP = Vector3.new(0, 1, 0)

-- Top surface of each deck.
local Y = {
	keel = -34,
	hold = -30, -- inner bottom (reactor / machinery rooms)
	d4 = -12, -- 4th deck
	d3 = -2, -- 3rd deck
	d2 = 8, -- 2nd deck
	main = 19, -- hangar deck
	gallery = 41.5, -- gallery deck (03 level)
	flight = 51.5, -- flight deck
}

local HULL_OUT = 58.5 -- outer face of the hull side (midships)
local HULL_IN = 54.5 -- inner face of the hull side (midships)
local HANGAR_X = 47 -- outer face of the hangar side wall
local HANGAR_Z = 298 -- hangar runs Z -298 .. 298
local ELEV_GAP = 76 -- length of each elevator opening

-- Deck-edge elevators. Starboard: 1 and 2 forward of the island, 3 aft.
-- Port: 4, aft. hangarPanelZ / doorPanelZ are where the control boxes sit
-- on the hangar wall (clear of the sliding door panels).
local ELEVATORS = {
	{ id = 1, side = 1, z = -150, doorMode = "split", hangarPanelZ = -230, doorPanelZ = -234 },
	{ id = 2, side = 1, z = 15, doorMode = "split", hangarPanelZ = 93.5, doorPanelZ = 96.5 },
	{ id = 3, side = 1, z = 250, doorMode = "forward", hangarPanelZ = 290.5, doorPanelZ = 293 },
	{ id = 4, side = -1, z = 208, doorMode = "split", hangarPanelZ = 128, doorPanelZ = 124 },
}

-- Main transverse bulkheads (watertight boundaries), bow to stern.
local STATIONS = { -300, -220, -140, -60, 20, 100, 180, 260, 340, 420 }

-- Ladder trunks beside the hangar: 2nd deck <-> hangar <-> gallery deck.
local TRUNKS = {
	{ side = 1, z = -260 },
	{ side = 1, z = 118 },
	{ side = -1, z = -200 },
	{ side = -1, z = 0 },
}

-- Ladder stations in the centerline passageway of the lower decks.
local LADDER_STATIONS = { -180, 60, 300 }

local SIDES = { -1, 1 }

-- Compartment layout inside every bay (X is distance from the centerline).
local PASS_X = 4.5 -- centerline passageway bulkhead (1 thick)
local LONG_X = 28.5 -- longitudinal bulkhead between inboard and outboard rooms
local WING_X = 46 -- wing passageway bulkhead (2nd deck and gallery)
local WING_DOOR_X = 50.5 -- watertight door of the wing passageway
local CROSS_FWD = 0.75 -- the cross-passageway starts this far aft of the frame...
local CROSS_AFT = 6.75 -- ...and ends here
local ROOM_FWD = 7.75 -- rooms start this far aft of the frame
local MIN_OUTBOARD_BEAM = 34 -- narrower than this: no outboard compartment
local MIN_WING_BEAM = 51 -- narrower than this: no wing passageway
local BOW_BULKHEAD = -380 -- collision bulkhead in the bow

local function inElevatorGap(side, z, halfWidth)
	for _, e in ipairs(ELEVATORS) do
		if e.side == side and math.abs(z - e.z) < halfWidth then
			return true
		end
	end
	return false
end

-- Z positions where the elevator pits start and end on one side.
local function elevatorCuts(side)
	local cuts = {}
	for _, e in ipairs(ELEVATORS) do
		if e.side == side then
			table.insert(cuts, e.z - 40)
			table.insert(cuts, e.z + 40)
		end
	end
	return cuts
end

-- US Navy frame number at a Z position (frame 0 at the forward perpendicular).
local function frameAt(z)
	return math.max(0, math.floor((z + 452.5) / 3.5 + 0.5))
end

-- US Navy compartment number: deck - frame - position - use.
-- Position: 0 centerline, odd starboard (1 inboard, 3 outboard), even port.
local function compartment(deckLabel, zForward, position, use)
	return string.format("%s-%d-%d-%s", deckLabel, frameAt(zForward), position, use)
end

-- =============================================================
-- HULL LINES
-- =============================================================
-- The hull is lofted through these stations (bow to stern). Each station is
-- half a cross-section, starboard side:
--
--   z       station position
--   keelY   height of the keel (or of the stem / stern bottom)
--   flat    half-width of the flat bottom
--   bilgeY  height where the turn of the bilge ends
--   bilgeX  half-breadth at bilgeY
--   then the half-breadth at fixed heights: -3, 1 (waterline), 15, 32, 48.5
--
-- A height that is below the keel at a station does not exist there (forward
-- of the raked stem) and collapses onto the keel point.

local HULL_LEVELS = { -3, 1, 15, 32, 48.5 }

local HULL_STATIONS = {
	-- prow: the stem rakes forward and the top closes in a round bow
	{ -472, 48.5, 0, 48.5, 0, 0, 0, 0, 0, 0 },
	{ -470, 43.6, 0, 43.6, 0, 0, 0, 0, 0, 18 },
	{ -467, 36.3, 0, 36.3, 0, 0, 0, 0, 0, 27.5 },
	{ -463, 26.6, 0, 26.6, 0, 0, 0, 0, 5, 34 },
	{ -458, 14.4, 0, 14.4, 0, 0, 0, 1.2, 13.5, 38.5 },
	-- stem at the waterline, forefoot, fine entry with heavy flare above
	{ -452.5, -27, 0, -22, 0, 0, 0, 7.5, 23, 41.5 },
	{ -447, -32, 0.8, -25, 3.5, 6.2, 7, 13.5, 30, 43.5 },
	{ -435, -34, 3, -26, 8, 13, 14, 24, 39, 45.8 },
	{ -410, -34, 8, -26, 15, 22, 23.5, 37, 46.5, 48.8 },
	{ -380, -34, 15, -26, 23.5, 30.5, 32, 46.5, 52, 52.4 },
	{ -340, -34, 25, -26, 34.5, 41, 42.5, 54, 57, 57 },
	{ -300, -34, 36, -26, 46, 51, 52, 58.5, 58.5, 58.5 },
	{ -260, -34, 45, -26, 54.5, 56.5, 57, 58.5, 58.5, 58.5 },
	-- parallel midbody
	{ -220, -34, 50.5, -26, 58.5, 58.5, 58.5, 58.5, 58.5, 58.5 },
	{ -140, -34, 50.5, -26, 58.5, 58.5, 58.5, 58.5, 58.5, 58.5 },
	{ -60, -34, 50.5, -26, 58.5, 58.5, 58.5, 58.5, 58.5, 58.5 },
	{ 20, -34, 50.5, -26, 58.5, 58.5, 58.5, 58.5, 58.5, 58.5 },
	{ 100, -34, 50.5, -26, 58.5, 58.5, 58.5, 58.5, 58.5, 58.5 },
	{ 180, -34, 50.5, -26, 58.5, 58.5, 58.5, 58.5, 58.5, 58.5 },
	{ 260, -34, 50.5, -26, 58.5, 58.5, 58.5, 58.5, 58.5, 58.5 },
	{ 300, -34, 50.5, -26, 58.5, 58.5, 58.5, 58.5, 58.5, 58.5 },
	{ 340, -34, 50.5, -26, 58.5, 58.5, 58.5, 58.5, 58.5, 58.5 },
	-- run: the bottom rises to the transom and the waterline narrows
	{ 380, -29, 47, -22.5, 55.5, 57.5, 58, 58.5, 58.5, 58.5 },
	{ 400, -26, 45, -20, 53.5, 56.5, 57.2, 58.5, 58.5, 58.5 },
	{ 420, -22.5, 43, -17, 51, 55.5, 56.3, 58.5, 58.5, 58.5 },
	{ 440, -18.5, 40.5, -13.5, 48, 54, 55, 58.5, 58.5, 58.5 },
	{ 452.5, -15, 39, -10.5, 46, 53, 54, 58.5, 58.5, 58.5 },
}

local HULL_BOW_Z = HULL_STATIONS[1][1]
local HULL_STERN_Z = HULL_STATIONS[#HULL_STATIONS][1]
local FLAT_HALF = 50.5 -- half-width of the flat bottom midships
local KEEL_Z0, KEEL_Z1 = -220, 340 -- the keel block (PrimaryPart) spans this
local PLATE_FLAT = 4 -- thickness of flat plating (midbody)
local PLATE_LOFT = 2 -- thickness of the lofted (triangulated) plating

-- Paint for each strake, keel upward:
-- bottom, bilge, bilge, underwater side, boot topping, lower side, 2 x upper.
local HULL_BAND_COLOR = {
	COLOR.antifoul,
	COLOR.antifoul,
	COLOR.antifoul,
	COLOR.antifoul,
	COLOR.boot,
	COLOR.haze,
	COLOR.haze,
	COLOR.haze,
}

-- The 9 points of one station, keel to sheer (starboard side).
local function sectionPoints(station)
	local z, keelY, flat = station[1], station[2], station[3]
	local keel = Vector3.new(0, keelY, z)
	local chine = Vector3.new(flat, keelY, z)

	local bilge = chine
	if station[4] > keelY + 0.01 then
		bilge = Vector3.new(station[5], station[4], z)
	end

	-- midpoint of a quarter-round between the flat bottom and the bilge point
	local round = Vector3.new(
		flat + 0.707 * (bilge.X - flat),
		keelY + 0.293 * (bilge.Y - keelY),
		z
	)

	local points = { keel, chine, round, bilge }
	for i, levelY in ipairs(HULL_LEVELS) do
		if levelY > keelY + 0.01 then
			points[4 + i] = Vector3.new(station[5 + i], levelY, z)
		else
			points[4 + i] = chine
		end
	end
	return points
end

-- Splits the quad between two stations into (up to) two triangles.
local function quadTriangles(a0, a1, b0, b1)
	local triangles = {}

	local function add(p, q, r)
		if (q - p):Cross(r - p).Magnitude > 0.02 then
			table.insert(triangles, { p, q, r })
		end
	end

	if (a0 - b1).Magnitude <= (a1 - b0).Magnitude then
		add(a0, a1, b1)
		add(a0, b1, b0)
	else
		add(a0, a1, b0)
		add(a1, b1, b0)
	end

	return triangles
end

local HULL_SECTIONS = {}
for i, station in ipairs(HULL_STATIONS) do
	HULL_SECTIONS[i] = sectionPoints(station)
end

-- HULL_TRIS[interval][band] = triangles of the starboard hull surface.
local HULL_TRIS = {}
for i = 1, #HULL_SECTIONS - 1 do
	local a, b = HULL_SECTIONS[i], HULL_SECTIONS[i + 1]
	HULL_TRIS[i] = {}
	for band = 1, 8 do
		HULL_TRIS[i][band] = quadTriangles(a[band], a[band + 1], b[band], b[band + 1])
	end
end

-- Half-breadth of the outer hull surface at height y, position z.
-- Measured on the real (triangulated) plating, so decks and bulkheads that
-- are sized with it can never poke through the hull.
local function hullHalf(y, z)
	local count = #HULL_STATIONS
	if z <= HULL_BOW_Z or z > HULL_STERN_Z + 0.001 then
		return 0
	end
	y = math.min(y, 48.5)

	local interval = count - 1
	for k = 1, count - 1 do
		if z <= HULL_STATIONS[k + 1][1] then
			interval = k
			break
		end
	end

	local best = 0
	for _, band in ipairs(HULL_TRIS[interval]) do
		for _, t in ipairs(band) do
			local p, q, r = t[1], t[2], t[3]
			local d = (q.Y - p.Y) * (r.Z - p.Z) - (r.Y - p.Y) * (q.Z - p.Z)
			if math.abs(d) > 0.000001 then
				local u = ((y - p.Y) * (r.Z - p.Z) - (r.Y - p.Y) * (z - p.Z)) / d
				local v = ((q.Y - p.Y) * (z - p.Z) - (y - p.Y) * (q.Z - p.Z)) / d
				if u >= -0.0001 and v >= -0.0001 and u + v <= 1.0001 then
					local x = p.X + u * (q.X - p.X) + v * (r.X - p.X)
					if x > best then
						best = x
					end
				end
			end
		end
	end
	return best
end

-- Height of the keel line (stem at the bow, bottom at the stern) at z.
local function keelAt(z)
	local count = #HULL_STATIONS
	if z <= HULL_BOW_Z then
		return HULL_STATIONS[1][2]
	end
	for k = 1, count - 1 do
		local a, b = HULL_STATIONS[k], HULL_STATIONS[k + 1]
		if z <= b[1] then
			return a[2] + (b[2] - a[2]) * (z - a[1]) / (b[1] - a[1])
		end
	end
	return HULL_STATIONS[count][2]
end

-- Z positions of the hull stations strictly inside zA .. zB, plus both ends.
local function hullBreaks(zA, zB)
	local list = { zA }
	for _, station in ipairs(HULL_STATIONS) do
		if station[1] > zA + 0.01 and station[1] < zB - 0.01 then
			table.insert(list, station[1])
		end
	end
	table.insert(list, zB)
	return list
end

-- Break points along zA .. zB such that fn(z) is (nearly) a straight line
-- between neighbours. cuts = extra break points that must be included.
local function hullProfile(zA, zB, fn, cuts)
	local stops = hullBreaks(zA, zB)
	for _, c in ipairs(cuts or {}) do
		if c > zA + 0.01 and c < zB - 0.01 then
			table.insert(stops, c)
		end
	end
	table.sort(stops)

	local out = { stops[1] }

	local function refine(z0, z1, depth)
		local zm = (z0 + z1) / 2
		local straight = (fn(z0) + fn(z1)) / 2
		if depth < 6 and z1 - z0 > 1.2 and math.abs(fn(zm) - straight) > 0.2 then
			refine(z0, zm, depth + 1)
			refine(zm, z1, depth + 1)
		else
			table.insert(out, z1)
		end
	end

	for i = 1, #stops - 1 do
		if stops[i + 1] - stops[i] > 0.01 then
			refine(stops[i], stops[i + 1], 0)
		end
	end
	return out
end

CarrierBuilder.HULL_STATIONS = HULL_STATIONS
CarrierBuilder.hullHalf = hullHalf
CarrierBuilder.keelAt = keelAt

-- =============================================================
-- SPONSONS, SIDE PASSAGES AND DOORS THROUGH THE HULL
-- =============================================================

-- Cross-section of a sponson: (distance from the centreline, height) from the
-- hull side down under the belly and out to the deck edge.
local SPONSON_PROFILE = { { 58.5, 11 }, { 78, 14 }, { 88, 17.5 }, { 92, 19.5 } }
local SPONSON_X = 92 -- outer face of a sponson (the flight deck edge)

-- Hollow sponsons. Each one is a main-deck-level space that is entered from
-- the hangar side passage (or an aft shop) through a door in the hull side.
--   top     ceiling of the space
--   doors   Z of the watertight doors in the hull side
--   ports   { z, width } of the openings in the outer face
--   rooms   { name, use, division, zForward, zAft } (bulkheads in between)
local SPONSONS = {
	{
		key = "Stbd1", side = 1, z0 = -222, z1 = -190, top = 48.5,
		doors = { -206 },
		ports = { { -206, 14 } },
		rooms = { { "FWD STBD SPONSON - LOOKOUT STATION", "Q", "1ST", -222, -190 } },
	},
	{
		key = "Stbd2", side = 1, z0 = -110, z1 = -25, top = 48.5,
		doors = { -92, -43 },
		ports = { { -90, 16 }, { -67.5, 9 }, { -45, 16 } },
		rooms = { { "STBD REPLENISHMENT STATION 1", "Q", "1ST", -110, -25 } },
	},
	{
		key = "Island", side = 1, z0 = 55, z1 = 210, top = 40.5, deckAbove = true,
		doors = { 78, 150, 195 },
		ports = { { 70, 16 }, { 88, 9 }, { 118, 16 }, { 140, 9 }, { 162, 16 }, { 195, 16 } },
		rooms = {
			{ "BOAT & AIRCRAFT CRANE MACHINERY ROOM", "E", "A", 55, 100 },
			{ "STBD REPLENISHMENT STATION 2", "Q", "1ST", 100, 180 },
			{ "QUARTERDECK - ACCOMMODATION LADDER", "L", "1ST", 180, 210 },
		},
	},
	{
		key = "Stbd4", side = 1, z0 = 290, z1 = 330, top = 48.5,
		doors = { 315 },
		ports = { { 310, 16 } },
		rooms = { { "STBD AFT LINE HANDLING STATION", "Q", "1ST", 290, 330 } },
	},
	{
		key = "Port2", side = -1, z0 = 120, z1 = 168, top = 48.5,
		doors = { 144 },
		ports = { { 144, 18 } },
		rooms = { { "PORT REFUELING STATION", "Q", "1ST", 120, 168 } },
	},
	{
		key = "Port3", side = -1, z0 = 248, z1 = 330, top = 48.5,
		doors = { 272, 315 },
		ports = { { 268, 18 }, { 290, 9 }, { 312, 18 } },
		rooms = { { "PORT BOAT BAY", "Q", "1ST", 248, 330 } },
	},
}

-- Doors from the hangar into the passages that run between the hangar wall
-- and the hull side (main deck).
-- { z, clear width } (default width 4). They are placed clear of the
-- elevator doors, which slide along the hangar wall when they open.
local HANGAR_PASSAGE_DOORS = {
	[1] = { { -243 }, { -71.3, 3 }, { 131 } },
	[-1] = { { -270 }, { -120 }, { 85 }, { 290 } },
}

-- Doors in the hull side from the gallery deck wing passage out to the
-- weapon platforms.
local PLATFORM_DOORS = {
	{ name = "FwdStbd", side = 1, z = -284 },
	{ name = "FwdPort", side = -1, z = -284 },
	{ name = "AftStbd", side = 1, z = 400 },
	{ name = "AftPort", side = -1, z = 400 },
}
local WEAPON_DECK_Y = 36

-- The opening in the transom (fantail).
local FANTAIL_HALF = 36
local FANTAIL_TOP = 37.5

-- Centre of the hangar side passages and of the doors at their ends.
local SIDE_PASSAGE_X = 50.75
local TRUNK_AFT_DOOR_X = 52.2 -- narrow door beside the ladder hatch

-- A second way up to the flight deck: gallery deck wing passage -> door in
-- the hull side -> bridge across a sponson -> door in the sponson face ->
-- landing -> ladder up to the catwalk -> steps to the flight deck.
local CATWALK_ACCESS = {
	{ name = "Stbd", side = 1, z = -77, sponson = "Stbd2" },
	{ name = "Port", side = -1, z = 299, sponson = "Port3" },
}

-- Every door in the hull side at gallery deck level.
local GALLERY_HULL_DOORS = {}
for _, d in ipairs(PLATFORM_DOORS) do
	table.insert(GALLERY_HULL_DOORS, { side = d.side, z = d.z })
end
for _, d in ipairs(CATWALK_ACCESS) do
	table.insert(GALLERY_HULL_DOORS, { side = d.side, z = d.z })
end

-- Openings to cut in the upper hull side for the doors above.
local function hullSideDoorOpenings(side)
	local list = {}
	for _, sp in ipairs(SPONSONS) do
		if sp.side == side then
			for _, z in ipairs(sp.doors) do
				table.insert(list, { a = z, w = 4, y0 = Y.main + 0.8, y1 = Y.main + 0.8 + 6.5 })
			end
		end
	end
	if CONFIG.build.galleryDeck then
		for _, d in ipairs(GALLERY_HULL_DOORS) do
			if d.side == side then
				table.insert(list, { a = d.z, w = 4, y0 = Y.gallery + 0.4, y1 = Y.gallery + 0.4 + 6 })
			end
		end
	end
	return list
end

-- =============================================================
-- PART HELPERS
-- =============================================================

local function make(parent, class, props)
	local part = Instance.new(class)
	part.Anchored = true
	part.CanCollide = true
	part.CanQuery = true
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = MAT.steel
	part.Color = COLOR.haze

	for key, value in pairs(props) do
		part[key] = value
	end

	part.Parent = parent
	return part
end

-- Visual-only part: no collision, no raycasts, no shadow.
-- Doors, consoles, turrets and other moving / scripted models stream in whole
-- (StreamingEnabled), so a script never sees half a door.
local function atomic(model)
	if CONFIG.streamingAtomic ~= false then
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end
	return model
end

local function decor(part)
	part.CanCollide = false
	part.CanQuery = false
	part.CastShadow = false
	part.Massless = true
	return part
end

-- Axis-aligned box from its extents.
local function block(parent, name, x0, x1, y0, y1, z0, z1, color, material)
	if x1 < x0 then
		x0, x1 = x1, x0
	end
	if y1 < y0 then
		y0, y1 = y1, y0
	end
	if z1 < z0 then
		z0, z1 = z1, z0
	end
	if x1 - x0 < 0.01 or y1 - y0 < 0.01 or z1 - z0 < 0.01 then
		return nil
	end

	return make(parent, "Part", {
		Name = name,
		Size = Vector3.new(x1 - x0, y1 - y0, z1 - z0),
		CFrame = CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
		Color = color or COLOR.haze,
		Material = material or MAT.steel,
	})
end

-- CFrame whose Z axis runs along dir (Y stays as upright as possible).
local function frameAlongZ(mid, dir)
	local z = dir.Unit
	local ref = UP
	if math.abs(z.Y) > 0.99 then
		ref = Vector3.new(1, 0, 0)
	end
	local x = ref:Cross(z).Unit
	local y = z:Cross(x)
	return CFrame.fromMatrix(mid, x, y, z)
end

-- CFrame whose X axis runs along dir (cylinders lie along X).
local function frameAlongX(mid, dir)
	local x = dir.Unit
	local ref = UP
	if math.abs(x.Y) > 0.99 then
		ref = Vector3.new(1, 0, 0)
	end
	local z = x:Cross(ref).Unit
	local y = z:Cross(x)
	return CFrame.fromMatrix(mid, x, y, z)
end

-- CFrame at pos that looks along facing (LookVector = facing), Y up.
-- Local axes: -Z forward, +X right of the facing direction, +Y up.
local function facingFrame(pos, facing)
	local z = -facing.Unit
	local x = UP:Cross(z).Unit
	return CFrame.fromMatrix(pos, x, UP, z)
end

-- Box running from point a to point b.
local function beam(parent, name, a, b, width, height, color, material)
	local d = b - a
	return make(parent, "Part", {
		Name = name,
		Size = Vector3.new(width, height, d.Magnitude),
		CFrame = frameAlongZ((a + b) / 2, d),
		Color = color or COLOR.haze,
		Material = material or MAT.steel,
	})
end

-- Cylinder running from point a to point b.
local function cyl(parent, name, a, b, diameter, color, material)
	local d = b - a
	return make(parent, "Part", {
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(d.Magnitude, diameter, diameter),
		CFrame = frameAlongX((a + b) / 2, d),
		Color = color or COLOR.haze,
		Material = material or MAT.steel,
	})
end

local function ball(parent, name, center, diameter, color, material)
	return make(parent, "Part", {
		Name = name,
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(diameter, diameter, diameter),
		CFrame = CFrame.new(center),
		Color = color or COLOR.haze,
		Material = material or MAT.steel,
	})
end

-- Right-triangle prism (WedgePart) described by geometry instead of angles:
-- the triangle is (corner, corner + legA, corner + legB), with the right
-- angle at corner, extruded by thickness (centered on the triangle).
local function prism(parent, name, corner, legA, legB, thickness, color, material)
	local yAxis = legB.Unit
	local zAxis = -legA.Unit
	local xAxis = yAxis:Cross(zAxis)
	local center = corner + legA / 2 + legB / 2

	return make(parent, "WedgePart", {
		Name = name,
		Size = Vector3.new(thickness, legB.Magnitude, legA.Magnitude),
		CFrame = CFrame.fromMatrix(center, xAxis, yAxis, zAxis),
		Color = color or COLOR.haze,
		Material = material or MAT.steel,
	})
end

-- Any triangle p-q-r as a plate (one or two WedgeParts). The outer face lies
-- exactly on the triangle; the thickness goes to the side away from outward.
local function triangle(parent, name, p, q, r, thickness, outward, color, material)
	local normal = (q - p):Cross(r - p)
	if normal.Magnitude < 0.02 then
		return
	end
	normal = normal.Unit
	if normal:Dot(outward) < 0 then
		normal = -normal
	end

	-- longest edge becomes the base a-b, c is the apex
	local a, b, c = p, q, r
	local ab, bc, ca = (b - a).Magnitude, (c - b).Magnitude, (a - c).Magnitude
	if bc >= ab and bc >= ca then
		a, b, c = b, c, a
	elseif ca >= ab and ca >= bc then
		a, b, c = c, a, b
	end

	local base = b - a
	local foot = a + base * ((c - a):Dot(base) / base:Dot(base))
	local height = c - foot
	if height.Magnitude < 0.02 then
		return
	end

	local shift = normal * (-thickness / 2)
	if (a - foot).Magnitude > 0.02 then
		prism(parent, name, foot + shift, a - foot, height, thickness, color, material)
	end
	if (b - foot).Magnitude > 0.02 then
		prism(parent, name, foot + shift, b - foot, height, thickness, color, material)
	end
end

-- Horizontal slab with rectangular holes cut out of it.
-- holes = { { x0 =, x1 =, z0 =, z1 = }, ... }
local function slab(parent, name, x0, x1, z0, z1, yTop, thickness, holes, color, material)
	local xs = { x0, x1 }
	local zs = { z0, z1 }
	local cuts = {}

	for _, h in ipairs(holes or {}) do
		local hx0, hx1 = math.max(math.min(h.x0, h.x1), x0), math.min(math.max(h.x0, h.x1), x1)
		local hz0, hz1 = math.max(math.min(h.z0, h.z1), z0), math.min(math.max(h.z0, h.z1), z1)
		if hx1 - hx0 > 0.01 and hz1 - hz0 > 0.01 then
			table.insert(cuts, { x0 = hx0, x1 = hx1, z0 = hz0, z1 = hz1 })
			table.insert(xs, hx0)
			table.insert(xs, hx1)
			table.insert(zs, hz0)
			table.insert(zs, hz1)
		end
	end

	table.sort(xs)
	table.sort(zs)

	local function isSolid(x, z)
		for _, c in ipairs(cuts) do
			if x > c.x0 and x < c.x1 and z > c.z0 and z < c.z1 then
				return false
			end
		end
		return true
	end

	local active = {}

	local function emit(rect)
		block(parent, name, rect.x0, rect.x1, yTop - thickness, yTop, rect.z0, rect.z1, color, material)
	end

	for j = 1, #zs - 1 do
		local za, zb = zs[j], zs[j + 1]
		local nextActive = {}

		if zb - za > 0.001 then
			local runStart = nil
			local runs = {}

			for i = 1, #xs - 1 do
				local xa, xb = xs[i], xs[i + 1]
				if xb - xa > 0.001 then
					if isSolid((xa + xb) / 2, (za + zb) / 2) then
						if runStart == nil then
							runStart = xa
						end
					elseif runStart ~= nil then
						table.insert(runs, { runStart, xa })
						runStart = nil
					end
				end
			end
			if runStart ~= nil then
				table.insert(runs, { runStart, x1 })
			end

			for _, run in ipairs(runs) do
				local key = run[1] .. "|" .. run[2]
				local rect = active[key]
				if rect then
					rect.z1 = zb
					active[key] = nil
				else
					rect = { x0 = run[1], x1 = run[2], z0 = za, z1 = zb }
				end
				nextActive[key] = rect
			end

			for _, rect in pairs(active) do
				emit(rect)
			end
			active = nextActive
		end
	end

	for _, rect in pairs(active) do
		emit(rect)
	end
end

-- Straight wall with openings.
-- axis "X": the wall runs along X and sits at Z = fixed.
-- axis "Z": the wall runs along Z and sits at X = fixed.
-- openings = { { a = center along the wall, w = width, y0 =, y1 = }, ... }
-- An opening without y0 / y1 is a full-height gap.
local function wall(parent, name, axis, fixed, a0, a1, y0, y1, thickness, openings, color, material)
	if a1 < a0 then
		a0, a1 = a1, a0
	end

	local function piece(p0, p1, q0, q1)
		if p1 - p0 < 0.01 or q1 - q0 < 0.01 then
			return
		end
		if axis == "X" then
			block(parent, name, p0, p1, q0, q1, fixed - thickness / 2, fixed + thickness / 2, color, material)
		else
			block(parent, name, fixed - thickness / 2, fixed + thickness / 2, q0, q1, p0, p1, color, material)
		end
	end

	local list = {}
	for _, o in ipairs(openings or {}) do
		local lo = math.max(o.a - o.w / 2, a0)
		local hi = math.min(o.a + o.w / 2, a1)
		if hi - lo > 0.01 then
			table.insert(list, { lo = lo, hi = hi, y0 = o.y0 or y0, y1 = math.min(o.y1 or y1, y1) })
		end
	end
	table.sort(list, function(p, q)
		return p.lo < q.lo
	end)

	local cursor = a0
	for _, o in ipairs(list) do
		piece(cursor, o.lo, y0, y1)
		piece(o.lo, o.hi, y0, o.y0) -- sill
		piece(o.lo, o.hi, o.y1, y1) -- header
		cursor = math.max(cursor, o.hi)
	end
	piece(cursor, a1, y0, y1)
end

-- Glass pane with mullions, set inside a wall opening.
local function glassPane(parent, name, axis, fixed, a0, a1, y0, y1, wallThickness)
	local pane
	if axis == "X" then
		pane = block(parent, name .. "Glass", a0, a1, y0, y1, fixed - 0.2, fixed + 0.2, COLOR.glass, MAT.glass)
	else
		pane = block(parent, name .. "Glass", fixed - 0.2, fixed + 0.2, y0, y1, a0, a1, COLOR.glass, MAT.glass)
	end
	if pane then
		pane.Transparency = 0.55
		pane.CastShadow = false
	end

	local count = math.max(1, math.floor((a1 - a0) / 7 + 0.5))
	for i = 1, count - 1 do
		local a = a0 + (a1 - a0) * i / count
		if axis == "X" then
			block(parent, name .. "Mullion", a - 0.3, a + 0.3, y0, y1, fixed - wallThickness / 2, fixed + wallThickness / 2)
		else
			block(parent, name .. "Mullion", fixed - wallThickness / 2, fixed + wallThickness / 2, y0, y1, a - 0.3, a + 0.3)
		end
	end
end

-- Wall with a continuous window band. doors = list of positions along the
-- wall where a watertight door (4 wide, 6.5 high, 0.8 sill) cuts through.
local function windowWall(parent, name, axis, fixed, a0, a1, y0, y1, thickness, sillHeight, glassHeight, doors)
	local g0, g1 = y0 + sillHeight, y0 + sillHeight + glassHeight
	doors = doors or {}

	local lower, upper = {}, {}
	for _, d in ipairs(doors) do
		table.insert(lower, { a = d, w = 4, y0 = y0 + DOOR_SILL, y1 = y0 + DOOR_SILL + 6.5 })
		table.insert(upper, { a = d, w = 4, y0 = g1, y1 = y0 + DOOR_SILL + 6.5 })
	end
	wall(parent, name, axis, fixed, a0, a1, y0, g0, thickness, lower)
	wall(parent, name, axis, fixed, a0, a1, g1, y1, thickness, upper)

	-- glass between the corners and the door jambs
	local cuts = { { a0 - 1, a0 } }
	for _, d in ipairs(doors) do
		table.insert(cuts, { d - 2, d + 2 })
	end
	table.insert(cuts, { a1, a1 + 1 })
	table.sort(cuts, function(p, q)
		return p[1] < q[1]
	end)
	for i = 1, #cuts - 1 do
		local p, q = cuts[i][2], cuts[i + 1][1]
		if q - p > thickness * 2 + 0.5 then
			wall(parent, name, axis, fixed, p, p + thickness, g0, g1, thickness)
			wall(parent, name, axis, fixed, q - thickness, q, g0, g1, thickness)
			glassPane(parent, name, axis, fixed, p + thickness, q - thickness, g0, g1, thickness)
		elseif q - p > 0.01 then
			wall(parent, name, axis, fixed, p, q, g0, g1, thickness)
		end
	end
end

-- Welds a part to a moving base (door leaf, elevator platform, turret).
-- An explicit Weld with its own C0, so the part sits where it was built
-- whatever pose the base ends up in.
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

-- =============================================================
-- SIGNS
-- =============================================================

local SIGN_RANGE = 110 -- studs; small signs are not drawn from further away

-- Thin plate with a SurfaceGui on the face that points along normal.
-- textUp = direction of the top of the text.
local function panel(parent, name, pos, normal, textUp, width, height, opts)
	opts = opts or {}

	local z = -normal.Unit
	local y = textUp.Unit
	local x = y:Cross(z)

	local plate = make(parent, "Part", {
		Name = name,
		Size = Vector3.new(width, height, 0.1),
		CFrame = CFrame.fromMatrix(pos, x, y, z),
		Color = opts.background or COLOR.signBlue,
		Material = MAT.smooth,
		Transparency = opts.transparent and 1 or 0,
	})
	decor(plate)

	local pixelsPerStud = math.min(opts.pixelsPerStud or 40, 1000 / math.max(width, height))

	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(math.floor(width * pixelsPerStud), math.floor(height * pixelsPerStud))
	gui.LightInfluence = opts.lit and 0 or 1
	if opts.range ~= false then
		gui.MaxDistance = opts.range or SIGN_RANGE
	end
	gui.Parent = plate

	return plate, gui
end

-- Text inside a sign. x, y, w, h are fractions of the parent.
local function guiText(parent, text, x, y, w, h, color, font)
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Position = UDim2.new(x, 0, y, 0)
	label.Size = UDim2.new(w, 0, h, 0)
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.ZIndex = 3
	label.Text = text
	label.TextScaled = true
	label.Font = font or Enum.Font.SourceSansBold
	label.TextColor3 = color or COLOR.white
	label.Parent = parent
	return label
end

-- Filled box inside a sign. x, y, w, h are fractions of the parent.
-- opts: round (circle / pill), square (height sets both sides), centered,
-- outline (Color3), hollow, rotation, z.
local function guiBox(parent, x, y, w, h, color, opts)
	opts = opts or {}

	local frame = Instance.new("Frame")
	frame.Name = "Box"
	if opts.centered then
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
	end
	if opts.square then
		frame.SizeConstraint = Enum.SizeConstraint.RelativeYY
	end
	frame.Position = UDim2.new(x, 0, y, 0)
	frame.Size = UDim2.new(w, 0, h, 0)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = opts.hollow and 1 or 0
	frame.BorderSizePixel = 0
	frame.ZIndex = opts.z or 1
	if opts.rotation then
		frame.Rotation = opts.rotation
	end

	if opts.round then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame
	end
	if opts.outline then
		local stroke = Instance.new("UIStroke")
		stroke.Color = opts.outline
		stroke.Thickness = opts.outlineWidth or 2
		stroke.Parent = frame
	end

	frame.Parent = parent
	return frame
end

-- One line of text on a thin plate.
local function sign(parent, name, pos, normal, textUp, width, height, text, opts)
	opts = opts or {}
	local plate, gui = panel(parent, name, pos, normal, textUp, width, height, opts)
	guiText(gui, text, 0, 0, 1, 1, opts.textColor or COLOR.white)
	return plate
end

-- Navy "bullseye" for a compartment, with its name plate and its damage
-- control material condition tag.
-- info = { number =, name =, frames =, div =, class = "X" | "Y" | "Z" }
local function placard(parent, pos, normal, info)
	if not CONFIG.build.signs then
		return nil
	end

	local plate, gui = panel(parent, "Bullseye", pos, normal, UP, 3.6, 3, { transparent = true })

	-- name plate
	guiBox(gui, 0, 0, 1, 0.3, COLOR.signBlue)
	guiText(gui, info.name, 0.03, 0.03, 0.94, 0.24, COLOR.white)

	-- bullseye: compartment number, frame span, responsible division
	guiBox(gui, 0, 0.34, 0.7, 0.66, COLOR.yellow)
	guiText(gui, info.number, 0.02, 0.36, 0.66, 0.27, COLOR.black)
	guiText(gui, info.frames or "", 0.02, 0.64, 0.66, 0.16, COLOR.black)
	guiText(gui, info.div or "", 0.02, 0.81, 0.66, 0.16, COLOR.black)

	-- material condition tag
	local class = info.class or "Z"
	local tag = guiBox(gui, 0.85, 0.67, 0.36, 0.36, DC_COLOR[class], { round = true, square = true, centered = true, z = 2 })
	guiText(tag, class, 0.15, 0.1, 0.7, 0.8, (class == "Y") and COLOR.black or COLOR.white)

	plate:SetAttribute("Compartment", info.number)
	plate:SetAttribute("Classification", class)
	return plate
end

-- Stenciled plate with several lines of text.
-- lines = { "text", { "text", Color3 }, ... }
local function stencil(parent, name, pos, normal, width, height, lines, opts)
	if not CONFIG.build.signs then
		return nil
	end
	opts = opts or {}

	local plate, gui = panel(parent, name, pos, normal, UP, width, height, {
		background = opts.background or COLOR.stencil,
		transparent = opts.transparent,
		range = opts.range,
	})

	local top = 0.04
	if opts.band then
		guiBox(gui, 0, 0, 1, 0.07, opts.band)
		top = 0.1
	end

	local rowHeight = (1 - top - 0.04) / #lines
	for i, line in ipairs(lines) do
		local text, color = line, opts.textColor or COLOR.black
		if type(line) == "table" then
			text, color = line[1], line[2] or color
		end
		guiText(gui, text, 0.03, top + (i - 1) * rowHeight, 0.94, rowHeight * 0.92, color)
	end

	return plate
end

-- Which way is "to the right" for somebody reading a sign on this wall.
local function signRight(normal)
	return (-normal.Unit):Cross(UP)
end

-- "<-- FWD      AFT -->" the right way round for a sign facing normal.
local function foreAftLine(normal)
	local right = signRight(normal)
	if math.abs(right.Z) > math.abs(right.X) then
		if right.Z < 0 then
			return "<-- AFT        FWD -->"
		end
		return "<-- FWD        AFT -->"
	end
	if right.X > 0 then
		return "<-- PORT       STBD -->"
	end
	return "<-- STBD       PORT -->"
end

-- Text with an arrow that points toward a world direction.
local function arrowLine(normal, toward, text)
	if signRight(normal):Dot(toward) >= 0 then
		return text .. "  -->"
	end
	return "<--  " .. text
end

-- =============================================================
-- LIGHTS, RAILINGS, LADDERS
-- =============================================================

-- Ceiling light fixture: a steel housing with a frosted lens under it, and a
-- real light that shines down from the lens. along = "X" or "Z".
local function lamp(parent, name, pos, range, brightness, color, along)
	local long = (along == "X") and Vector3.new(1, 0, 0) or Vector3.new(0, 0, 1)
	local across = (along == "X") and Vector3.new(0, 0, 1) or Vector3.new(1, 0, 0)
	local function sized(length, height, width)
		return long * length + UP * height + across * width
	end

	decor(make(parent, "Part", {
		Name = name .. "Housing",
		Size = sized(3.6, 0.3, 1.2),
		CFrame = CFrame.new(pos + UP * 0.05),
		Color = COLOR.hazeDark,
		Material = MAT.paint,
	}))

	local lit = CONFIG.build.interiorLights and range > 0
	local lens = make(parent, "Part", {
		Name = name,
		Size = sized(3.2, 0.14, 0.8),
		CFrame = CFrame.new(pos - UP * 0.17),
		Color = lit and Color3.fromRGB(244, 242, 232) or Color3.fromRGB(150, 150, 146),
		Material = MAT.lens,
	})
	decor(lens)
	lens.CastShadow = false
	CollectionService:AddTag(lens, "CarrierLamp")

	if CONFIG.build.lightDetail ~= false then
		-- wire guard: two rails under the lens, and end caps on the housing
		for _, s in ipairs(SIDES) do
			decor(make(parent, "Part", {
				Name = name .. "Guard",
				Size = sized(3.3, 0.08, 0.08),
				CFrame = CFrame.new(pos - UP * 0.3 + across * (s * 0.32)),
				Color = COLOR.dark,
				Material = MAT.paint,
			}))
			decor(make(parent, "Part", {
				Name = name .. "EndCap",
				Size = sized(0.2, 0.36, 1.3),
				CFrame = CFrame.new(pos + UP * 0.02 + long * (s * 1.85)),
				Color = COLOR.dark,
				Material = MAT.paint,
			}))
		end
	end

	if lit then
		-- shines down and out from the lens
		local light = Instance.new("SurfaceLight")
		light.Face = Enum.NormalId.Bottom
		light.Angle = 170
		light.Range = range
		light.Brightness = brightness * 1.6
		light.Color = color or COLOR.lightWarm
		light.Shadows = false
		light.Parent = lens

		-- soft fill so the overhead is not black
		local fill = Instance.new("PointLight")
		fill.Range = math.min(range, 14)
		fill.Brightness = brightness * 0.5
		fill.Color = color or COLOR.lightWarm
		fill.Shadows = false
		fill.Parent = lens
	end

	return lens
end

-- Small glowing marker light (no real light source, so it is cheap).
local function glow(parent, name, pos, size, color)
	local part = make(parent, "Part", {
		Name = name,
		Size = size,
		CFrame = CFrame.new(pos),
		Color = color,
		Material = MAT.neon,
	})
	return decor(part)
end

-- Railing along a list of points (posts, two rails and an invisible collider).
local function railing(parent, name, points, height, color)
	color = color or COLOR.hazeDark
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local length = (b - a).Magnitude

		decor(beam(parent, name .. "Rail", a + UP * height, b + UP * height, 0.3, 0.3, color))
		decor(beam(parent, name .. "Rail", a + UP * (height * 0.5), b + UP * (height * 0.5), 0.2, 0.2, color))

		local posts = math.max(1, math.ceil(length / 8))
		local firstPost = (i == 1) and 0 or 1
		for k = firstPost, posts do
			local p = a + (b - a) * (k / posts)
			decor(beam(parent, name .. "Post", p, p + UP * height, 0.3, 0.3, color))
		end

		local collider = beam(parent, name .. "Collider", a + UP * (height * 0.5), b + UP * (height * 0.5), 0.4, height, color)
		collider.Transparency = 1
		collider.CastShadow = false
	end
end

-- =============================================================
-- LADDERS
-- =============================================================
-- Two kinds, as on the real ship:
--   * Inclined ladders (steep stairs, 65 degrees) between decks and island
--     levels. Players walk up them: an invisible ramp carries the character,
--     the steel treads, stringers and handrails are what you see.
--   * Vertical caged ladders into the hold and up the mast and radar tower.
--     Players climb them: an invisible TrussPart does the climbing, the
--     rails, rungs and safety cage are what you see.

local LADDER_ANGLE = 65 -- degrees from horizontal
local LADDER_TAN = math.tan(math.rad(LADDER_ANGLE))

-- Horizontal run of an inclined ladder that rises by `rise` studs.
local function ladderRun(rise)
	return rise / LADDER_TAN
end

-- Inclined ladder along Z. spec:
--   name, x (centre), zFoot, yFoot (lower deck top), yTop (upper deck top),
--   dir (+1 = rises toward +Z / aft, -1 = rises toward -Z / forward),
--   width (default 3)
-- Returns the Z of the top end.
local function inclinedLadder(ctx, spec)
	local parent = ctx.folders.Ladders
	local w = spec.width or 3
	local rise = spec.yTop - spec.yFoot
	local dir = spec.dir
	local zTop = spec.zFoot + dir * ladderRun(rise)

	local foot = Vector3.new(spec.x, spec.yFoot, spec.zFoot)
	local top = Vector3.new(spec.x, spec.yTop, zTop)
	local along = (top - foot).Unit
	local normal = Vector3.new(0, math.abs(along.Z), -along.Y * dir) -- up, square to the slope
	local across = Vector3.new(1, 0, 0)

	-- walking surface (invisible)
	local thickness = 0.5
	local ramp = beam(parent, spec.name .. "Ramp", foot - normal * (thickness / 2), top - normal * (thickness / 2), w, thickness, COLOR.hazeDark)
	ramp.Transparency = 1
	ramp.CanQuery = false
	ramp.CastShadow = false
	ramp:SetAttribute("Ladder", spec.name)

	-- treads (the walking line runs through the middle of every tread)
	local steps = math.max(2, math.floor(rise / 0.95 + 0.5))
	for i = 1, steps - 1 do
		local y = spec.yFoot + rise * i / steps
		local z = spec.zFoot + dir * (y - spec.yFoot) / LADDER_TAN
		decor(block(parent, spec.name .. "Tread", spec.x - w / 2 + 0.25, spec.x + w / 2 - 0.25, y - 0.18, y, z - 0.38, z + 0.38, COLOR.hazeDark, MAT.plate))
	end

	-- stringers, handrails and their stanchions
	for _, s in ipairs(SIDES) do
		local side = across * (s * (w / 2 - 0.1))
		decor(beam(parent, spec.name .. "Stringer", foot + side - normal * 0.25, top + side - normal * 0.25, 0.25, 1.1, COLOR.hazeDark))

		local railSide = across * (s * (w / 2 + 0.05))
		local railFoot = foot + railSide + UP * 3.1
		local railTop = top + railSide + UP * 3.1
		decor(cyl(parent, spec.name .. "Handrail", railFoot, railTop, 0.22, COLOR.dark))
		decor(cyl(parent, spec.name .. "Handrail", railTop, railTop + Vector3.new(0, 0, dir * 1.2), 0.22, COLOR.dark))
		decor(cyl(parent, spec.name .. "Stanchion", foot + railSide, railFoot, 0.22, COLOR.dark))
		decor(cyl(parent, spec.name .. "Stanchion", top + railSide + Vector3.new(0, 0, dir * 1.2), railTop + Vector3.new(0, 0, dir * 1.2), 0.22, COLOR.dark))
	end

	-- yellow safety nosing on the first and last tread
	if CONFIG.build.signs then
		for _, i in ipairs({ 1, steps - 1 }) do
			local y = spec.yFoot + rise * i / steps
			local z = spec.zFoot + dir * (y - spec.yFoot) / LADDER_TAN - dir * 0.34
			decor(block(parent, spec.name .. "Nosing", spec.x - w / 2 + 0.25, spec.x + w / 2 - 0.25, y - 0.17, y + 0.01, z - 0.06, z + 0.06, COLOR.yellow, MAT.smooth))
		end
	end

	return zTop
end

-- Vertical ladder with a safety cage. The invisible truss is centred at
-- (x, z); `face` (unit, along X or Z) points from the ladder to the climber.
-- yTop is rounded up so the truss is a whole number of 2-stud segments.
-- The cage runs from cageFrom to cageTo (omit to have no cage).
local function cagedLadder(ctx, spec)
	local parent = ctx.folders.Ladders
	local height = math.ceil((spec.yTop - spec.yBottom) / 2) * 2
	local yTop = spec.yBottom + height
	local face = spec.face
	local across = UP:Cross(face)

	local truss = make(parent, "TrussPart", {
		Name = spec.name .. "Truss",
		Size = Vector3.new(2, height, 2),
		CFrame = CFrame.new(spec.x, spec.yBottom + height / 2, spec.z),
		Color = COLOR.hazeDark,
		Transparency = 1,
		CastShadow = false,
	})
	truss:SetAttribute("Ladder", spec.name)

	local base = Vector3.new(spec.x, 0, spec.z) + face * 1.05

	-- stiles and rungs
	for _, s in ipairs(SIDES) do
		local p = base + across * (s * 0.95)
		decor(cyl(parent, spec.name .. "Stile", p + UP * spec.yBottom, p + UP * yTop, 0.24, COLOR.hazeDark))
	end
	for y = spec.yBottom + 0.9, yTop - 0.3, 1 do
		decor(cyl(parent, spec.name .. "Rung", base - across * 0.95 + UP * y, base + across * 0.95 + UP * y, 0.18, COLOR.dark))
	end

	-- safety cage: hoops every 2.5 studs plus three vertical bars
	if spec.cageFrom and spec.cageTo and spec.cageTo > spec.cageFrom + 1 then
		local back = base + face * 2.5
		for y = spec.cageFrom, spec.cageTo + 0.01, 2.5 do
			decor(cyl(parent, spec.name .. "CageHoop", back - across * 1.35 + UP * y, back + across * 1.35 + UP * y, 0.16, COLOR.hazeDark))
			for _, s in ipairs(SIDES) do
				decor(cyl(parent, spec.name .. "CageHoop", base + across * (s * 1.35) + UP * y, back + across * (s * 1.35) + UP * y, 0.16, COLOR.hazeDark))
			end
		end
		for _, p in ipairs({ back, base + face * 1.3 + across * 1.35, base + face * 1.3 - across * 1.35 }) do
			decor(cyl(parent, spec.name .. "CageBar", p + UP * spec.cageFrom, p + UP * spec.cageTo, 0.14, COLOR.hazeDark))
		end
	end

	return truss
end

-- Yellow coaming painted around a ladder opening in a deck.
local function hatchCoaming(parent, x0, x1, z0, z1, yTop)
	if not CONFIG.build.signs then
		return
	end
	local w = 0.4
	local function strip(xa, xb, za, zb)
		local part = block(parent, "HatchCoaming", xa, xb, yTop, yTop + 0.05, za, zb, COLOR.yellow, MAT.smooth)
		if part then
			decor(part)
		end
	end
	strip(x0 - w, x1 + w, z0 - w, z0)
	strip(x0 - w, x1 + w, z1, z1 + w)
	strip(x0 - w, x0, z0, z1)
	strip(x1, x1 + w, z0, z1)
end

-- Guard rails around a deck opening. sides is a list of "x0", "x1", "z0",
-- "z1": the edges that get a rail (leave the entry side and wall sides out).
local function hatchRail(parent, name, x0, x1, z0, z1, y, sides)
	if x1 < x0 then
		x0, x1 = x1, x0
	end
	local g = 0.25
	for _, side in ipairs(sides) do
		local a, b
		if side == "x0" then
			a, b = Vector3.new(x0 - g, y, z0 - g), Vector3.new(x0 - g, y, z1 + g)
		elseif side == "x1" then
			a, b = Vector3.new(x1 + g, y, z0 - g), Vector3.new(x1 + g, y, z1 + g)
		elseif side == "z0" then
			a, b = Vector3.new(x0 - g, y, z0 - g), Vector3.new(x1 + g, y, z0 - g)
		else
			a, b = Vector3.new(x0 - g, y, z1 + g), Vector3.new(x1 + g, y, z1 + g)
		end
		railing(parent, name, { a, b }, 3.2, COLOR.yellow)
	end
end

-- =============================================================
-- COMPARTMENT REGISTER
-- =============================================================
-- Every named compartment gets an Attachment on the keel (tag
-- "CarrierCompartment") at the middle of its deck, so later scripts can list
-- compartments, teleport to them or draw a map. It moves with the ship.

local function register(ctx, info, center)
	info.class = info.class or DC_CLASS[info.use] or "Z"
	table.insert(ctx.compartments, info)

	local marker = Instance.new("Attachment")
	marker.Name = info.number
	marker.CFrame = ctx.hull.CFrame:ToObjectSpace(CFrame.new(center))
	marker:SetAttribute("CompartmentName", info.name)
	marker:SetAttribute("Use", info.use)
	marker:SetAttribute("Deck", info.deck)
	marker:SetAttribute("Division", info.div or "")
	marker:SetAttribute("Classification", info.class)
	marker.Parent = ctx.hull
	CollectionService:AddTag(marker, "CarrierCompartment")

	return info
end

-- Builds the record for one compartment.
-- room = { name, use letter, division }
local function roomInfo(deckLabel, deckName, room, zForward, zAft, position)
	return {
		name = room[1],
		use = room[2],
		div = room[3] or "",
		deck = deckName,
		number = compartment(deckLabel, zForward, position, room[2]),
		frames = string.format("FR %d-%d", frameAt(zForward), frameAt(zAft)),
		class = DC_CLASS[room[2]] or "Z",
	}
end

-- =============================================================
-- DOORS
-- =============================================================
-- Every door is a Model tagged "CarrierDoor" with an "Open" attribute.
-- The CarrierDoors script watches that attribute and tweens the welds.
--
-- A door is BUILT in the pose it starts in (open or closed). Every detail
-- part rides the leaf on its own Weld, so nothing depends on the engine
-- moving parts into place when the ship is parented.

-- Watertight door. spec.pos is the middle of the opening at deck level (on
-- the centre of the wall), spec.normal is the side the door swings toward.
--   style "quick"  : quick-acting door, central handwheel driving 6 dogs
--   style "dogged" : individually dogged door with a lever each side
-- compartment-style door number: deck - frame - side (1 stbd, 2 port, 0 centre)
local DECK_LEVELS = { { 51.5, "FD" }, { 41.5, "03" }, { 19, "1" }, { 8, "2" }, { -2, "3" }, { -12, "4" }, { -40, "5" } }
local function doorNumber(pos)
	local deck = "5"
	for _, lv in ipairs(DECK_LEVELS) do
		if pos.Y >= lv[1] - 0.5 then
			deck = lv[2]
			break
		end
	end
	local side = (pos.X > 1) and "1" or ((pos.X < -1) and "2" or "0")
	return string.format("%s-%d-%s", deck, frameAt(pos.Z), side)
end

local function hingedDoor(ctx, spec)
	local n = spec.normal
	spec.doorId = spec.doorId or doorNumber(spec.pos)
	local a = UP:Cross(n)

	local clearWidth = spec.width or 4
	local clearHeight = spec.height or 6.5
	local sill = spec.sill or DOOR_SILL
	local wallThickness = spec.wallThickness or 1
	local hingeSide = spec.hingeSide or 1
	local isOpen = spec.open == true
	local style = spec.style or "quick"
	local detail = CONFIG.build.doorDetail

	local frameDepth = 0.28 -- how far the coaming stands proud of the wall
	local r = 0.6 -- corner radius of the leaf (and chamfer of the opening)
	local t = 0.45
	local w = clearWidth + 0.8
	-- the leaf laps the coaming by 0.4 at the sides and top; at the bottom it
	-- stops just above the deck (the lip is only DOOR_SILL high)
	local below = math.min(0.4, sill - (spec.leafClear or 0.05))
	local h = clearHeight + 0.4 + below
	local yOff = (0.4 - below) / 2

	local hull = ctx.hull
	local opening = spec.pos + UP * (sill + clearHeight / 2)
	local wallCFrame = CFrame.fromMatrix(opening, a, UP, n)
	local closedCFrame = wallCFrame * CFrame.new(0, yOff, wallThickness / 2 + frameDepth + t / 2 + 0.02)

	-- The hinge line is the wall-side edge of the leaf.
	local hingeLocal = CFrame.new(hingeSide * w / 2, 0, -t / 2)
	local closedC0 = hull.CFrame:ToObjectSpace(closedCFrame * hingeLocal)
	local openC0 = closedC0 * CFrame.Angles(0, hingeSide * math.rad(spec.openAngle or 100), 0)
	local startC0 = isOpen and openC0 or closedC0
	local leafCFrame = hull.CFrame * startC0 * hingeLocal:Inverse()

	local model = atomic(Instance.new("Model"))
	model.Name = spec.name

	-- Coaming: fixed steel frame through the bulkhead (stays with the ship).
	if detail and spec.frame ~= false then
		local depth = wallThickness + frameDepth * 2
		local function bar(name, size, offset)
			decor(make(model, "Part", {
				Name = name,
				Size = size,
				CFrame = wallCFrame * offset,
				Color = COLOR.doorFrame,
				Material = MAT.paint,
			}))
		end
		-- thick flat coaming all round, a low lip (DOOR_SILL) at the bottom
		bar("FrameJamb", Vector3.new(0.5, clearHeight + sill + 0.5, depth), CFrame.new(-(clearWidth / 2 + 0.15), 0.25 - sill / 2, 0))
		bar("FrameJamb", Vector3.new(0.5, clearHeight + sill + 0.5, depth), CFrame.new(clearWidth / 2 + 0.15, 0.25 - sill / 2, 0))
		bar("FrameHead", Vector3.new(clearWidth + 0.8, 0.5, depth), CFrame.new(0, clearHeight / 2 + 0.15, 0))
		if sill > 0.02 then
			bar("FrameSill", Vector3.new(clearWidth + 0.76, sill + 0.02, depth + 0.04), CFrame.new(0, -clearHeight / 2 - sill / 2 + 0.01, 0))
			model:FindFirstChild("FrameSill").Color = COLOR.yellow
			-- the lip is painted hazard yellow with black bands across its top
			for k = 0, 1 do
				local band = make(model, "Part", {
					Name = "SillStripe",
					Size = Vector3.new(clearWidth / 5, 0.02, depth),
					CFrame = wallCFrame * CFrame.new(-clearWidth / 4 + k * clearWidth / 2, -clearHeight / 2 + 0.03, 0),
					Color = COLOR.dark,
					Material = MAT.paint,
				})
				decor(band)
			end
		end
		-- radiused opening: a wedge fillet in each corner
		if CONFIG.build.doorDetailHigh ~= false then
			for _, cx in ipairs(SIDES) do
				for _, cy in ipairs(SIDES) do
					local yAxis = -cy * UP
					local zAxis = cx * a
					local fr = (cy < 0) and 0.3 or r -- small radius at the lip so feet don't catch
					local fillet = make(model, "WedgePart", {
						Name = "FrameFillet",
						Size = Vector3.new(depth, fr, fr),
						CFrame = CFrame.fromMatrix(
							(wallCFrame * CFrame.new(cx * (clearWidth / 2 - fr / 2), cy * (clearHeight / 2 - fr / 2), 0)).Position,
							yAxis:Cross(zAxis), yAxis, zAxis
						),
						Color = COLOR.doorFrame,
						Material = MAT.paint,
					})
					decor(fillet)
				end
			end
		end
	end

	local high = detail and CONFIG.build.doorDetailHigh ~= false
	local leaf = make(model, "Part", {
		Name = "Leaf",
		Size = Vector3.new(w, high and (h - 2 * r) or h, t),
		CFrame = leafCFrame,
		Color = spec.color or COLOR.door,
		Material = MAT.paint,
	})
	leaf.Anchored = false
	leaf:SetAttribute("Moving", true)

	if detail then
		local function sub(name, size, offset, color, shape)
			local part = make(model, "Part", {
				Name = name,
				Size = size,
				CFrame = leafCFrame * offset,
				Color = color or COLOR.door,
				Material = MAT.paint,
			})
			if shape then
				part.Shape = shape
			end
			decor(part)
			weldTo(leaf, part)
			return part
		end

		local alongZ = CFrame.Angles(0, math.rad(90), 0) -- cylinder axis -> door normal

		if high then
			-- rounded leaf: top and bottom strips plus a disc in each corner
			local leafColor = spec.color or COLOR.door
			for _, cy in ipairs(SIDES) do
				local strip = sub("LeafEdge", Vector3.new(w - 2 * r, r, t), CFrame.new(0, cy * (h / 2 - r / 2), 0), leafColor)
				strip.CanCollide = true
				for _, cx in ipairs(SIDES) do
					local disc = sub("LeafCorner", Vector3.new(t, 2 * r, 2 * r), CFrame.new(cx * (w / 2 - r), cy * (h / 2 - r), 0) * alongZ, leafColor, Enum.PartType.Cylinder)
					disc.CanCollide = true
				end
			end
			-- black rubber gasket on the wall side, just proud of the leaf outline
			sub("Gasket", Vector3.new(w - 0.04, h - 2 * r, 0.05), CFrame.new(0, 0, -t / 2 - 0.025), COLOR.dark)
			sub("Gasket", Vector3.new(w - 2 * r, h - 0.04, 0.05), CFrame.new(0, 0, -t / 2 - 0.025), COLOR.dark)
			-- condition marking (circled X / Y / Z) and the door number, both faces
			local class = spec.class or "Z"
			for _, sd in ipairs(SIDES) do
				local plateCF = leafCFrame * CFrame.new(0, 2.35, sd * (t / 2 + 0.18))
				local normal = plateCF.LookVector * -1
				if sd < 0 then
					normal = -normal
				end
				local plate, gui = panel(model, "ConditionMark", plateCF.Position, normal, UP, 1.05, 1.45, {
					background = spec.color or COLOR.door,
					range = 45,
					pixelsPerStud = 60,
				})
				local ring = (class == "Z") and COLOR.red or COLOR.dark
				guiBox(gui, 0.5, 0.36, 0.62, 0.62, ring, { round = true, square = true, centered = true, hollow = true, outline = ring, outlineWidth = 4 })
				guiText(gui, class, 0.25, 0.14, 0.5, 0.44, ring, Enum.Font.GothamBold)
				guiText(gui, spec.doorId or "", 0.02, 0.74, 0.96, 0.2, COLOR.dark, Enum.Font.Code)
				decor(plate)
				weldTo(leaf, plate)
			end
		end
		local alongY = CFrame.Angles(0, 0, math.rad(90)) -- cylinder axis -> vertical
		local front = t / 2 -- swing side face

		for _, s in ipairs(SIDES) do
			-- pressed stiffener panel
			sub("Panel", Vector3.new(w - 1.3, h - 1.3, 0.12), CFrame.new(0, 0, s * (t / 2 + 0.06)))

			if style == "quick" then
				sub("Handwheel", Vector3.new(0.14, 1.5, 1.5), CFrame.new(0, 0.2, s * (t / 2 + 0.5)) * alongZ, COLOR.dark, Enum.PartType.Cylinder)
				sub("HandwheelHub", Vector3.new(0.5, 0.4, 0.4), CFrame.new(0, 0.2, s * (t / 2 + 0.25)) * alongZ, COLOR.doorFrame, Enum.PartType.Cylinder)
			else
				sub("Lever", Vector3.new(0.24, 1.3, 0.16), CFrame.new(-hingeSide * (w / 2 - 0.95), 0, s * (t / 2 + 0.2)), COLOR.dark)
			end
		end

		if style == "quick" then
			-- six dogs driven by the handwheel through a linkage
			local dx, dy = w / 2 - 0.3, h / 2 - 0.9
			local dogs = { { -dx, dy }, { -dx, 0 }, { -dx, -dy }, { dx, dy }, { dx, 0 }, { dx, -dy } }
			if high then
				table.insert(dogs, { 0, h / 2 - 0.3 })
				table.insert(dogs, { 0, -(h / 2 - 0.3) })
			end
			for _, d in ipairs(dogs) do
				sub("Dog", Vector3.new(0.55, 0.26, 0.2), CFrame.new(d[1], d[2], front + 0.16), COLOR.dark)
			end
			sub("Linkage", Vector3.new(0.1, h - 1.8, 0.08), CFrame.new(-(w / 2 - 0.75), 0, front + 0.14), COLOR.doorFrame)
			sub("Linkage", Vector3.new(0.1, h - 1.8, 0.08), CFrame.new(w / 2 - 0.75, 0, front + 0.14), COLOR.doorFrame)
			sub("Linkage", Vector3.new(w - 1.5, 0.1, 0.08), CFrame.new(0, 0.2, front + 0.14), COLOR.doorFrame)
		else
			-- four individual dogs
			local dx, dy = w / 2 - 0.3, h / 2 - 1
			for _, d in ipairs({ { -dx, dy }, { -dx, -dy }, { dx, dy }, { dx, -dy } }) do
				sub("Dog", Vector3.new(0.6, 0.26, 0.2), CFrame.new(d[1], d[2], front + 0.16), COLOR.dark)
			end
		end

		-- hinges: the pins sit on the hinge line, so they turn in place
		for _, dy in ipairs({ h / 2 - 1.2, -(h / 2 - 1.2) }) do
			sub("HingePin", Vector3.new(0.9, 0.36, 0.36), CFrame.new(hingeSide * w / 2, dy, -t / 2 + 0.18) * alongY, COLOR.doorFrame, Enum.PartType.Cylinder)
			sub("HingeStrap", Vector3.new(0.9, 0.3, 0.08), CFrame.new(hingeSide * (w / 2 - 0.45), dy, front + 0.04), COLOR.doorFrame)
		end
	end

	local weld = Instance.new("Weld")
	weld.Name = "DoorWeld"
	weld.Part0 = hull
	weld.Part1 = leaf
	weld.C0 = startC0
	weld.C1 = hingeLocal
	weld.Parent = leaf

	leaf:SetAttribute("ClosedC0", closedC0)
	leaf:SetAttribute("OpenC0", openC0)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DoorPrompt"
	prompt.ObjectText = spec.label or "Watertight Door"
	prompt.ActionText = isOpen and "Close" or "Open"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = leaf

	model:SetAttribute("DoorType", "Hinged")
	model:SetAttribute("Style", style)
	model:SetAttribute("Label", spec.label or "")
	model:SetAttribute("Classification", spec.class or "Z")
	model:SetAttribute("Open", isOpen)
	model:SetAttribute("OpenTime", 1)
	model.Parent = ctx.folders.Doors
	CollectionService:AddTag(model, "CarrierDoor")

	return model
end

-- Sliding door made of one or more panels.
-- spec.panels = { { x0, x1, y0, y1, z0, z1, slide = Vector3 }, ... }
-- spec.controls = { { pos = Vector3, normal = Vector3 }, ... }
local function slidingDoor(ctx, spec)
	local isOpen = spec.open == true
	local hull = ctx.hull

	local model = atomic(Instance.new("Model"))
	model.Name = spec.name

	for i, p in ipairs(spec.panels) do
		-- build the panel where it starts
		local start = isOpen and p.slide or Vector3.new(0, 0, 0)
		local x0, x1 = p.x0 + start.X, p.x1 + start.X
		local y0, y1 = p.y0 + start.Y, p.y1 + start.Y
		local z0, z1 = p.z0 + start.Z, p.z1 + start.Z

		local panelPart = block(model, "Panel" .. i, x0, x1, y0, y1, z0, z1, COLOR.hazeDark, MAT.paint)
		panelPart.Anchored = false
		panelPart:SetAttribute("Moving", true)

		local alongZ = math.abs(x1 - x0) < math.abs(z1 - z0)
		local function rider(name, ya, yb, grow, color, material)
			local part
			if alongZ then
				-- 0.02 short of the panel ends so the end faces are not flush (flicker)
				part = block(model, name, x0 - grow, x1 + grow, ya, yb, z0 + 0.02, z1 - 0.02, color, material)
			else
				part = block(model, name, x0 + 0.02, x1 - 0.02, ya, yb, z0 - grow, z1 + grow, color, material)
			end
			decor(part)
			weldTo(panelPart, part)
		end

		-- yellow hazard band along the bottom, stiffening ribs above it
		rider("HazardBand", y0, y0 + 1.2, 0.05, COLOR.yellow, MAT.smooth)
		if CONFIG.build.doorDetail then
			for k = 1, 3 do
				local ry = y0 + (y1 - y0) * k / 4
				rider("Rib", ry - 0.25, ry + 0.25, 0.12, COLOR.doorFrame, MAT.paint)
			end
		end

		local closedCFrame = panelPart.CFrame - start
		local closedC0 = hull.CFrame:ToObjectSpace(closedCFrame)
		local openC0 = hull.CFrame:ToObjectSpace(closedCFrame + p.slide)

		local weld = Instance.new("Weld")
		weld.Name = "DoorWeld"
		weld.Part0 = hull
		weld.Part1 = panelPart
		weld.C0 = isOpen and openC0 or closedC0
		weld.Parent = panelPart

		panelPart:SetAttribute("ClosedC0", closedC0)
		panelPart:SetAttribute("OpenC0", openC0)
	end

	for _, c in ipairs(spec.controls or {}) do
		local box = make(model, "Part", {
			Name = "DoorControl",
			Size = Vector3.new(1.4, 1.8, 0.5),
			CFrame = CFrame.fromMatrix(c.pos, UP:Cross(c.normal), UP, c.normal),
			Color = COLOR.yellow,
			Material = MAT.smooth,
		})

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "DoorPrompt"
		prompt.ObjectText = spec.label or "Sliding Door"
		prompt.ActionText = isOpen and "Close" or "Open"
		prompt.HoldDuration = 0.3
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = box
	end

	model:SetAttribute("DoorType", "Sliding")
	model:SetAttribute("Label", spec.label or "")
	model:SetAttribute("Open", isOpen)
	model:SetAttribute("OpenTime", spec.openTime or 4)
	model.Parent = ctx.folders.Doors
	CollectionService:AddTag(model, "CarrierDoor")

	return model
end

-- Opening spec for a watertight door, for wall().
local function doorOpening(a, floorTop, clearHeight, sill)
	sill = sill or DOOR_SILL
	return { a = a, w = 4, y0 = floorTop + sill, y1 = floorTop + sill + clearHeight }
end

-- =============================================================
-- HULL
-- =============================================================

-- Rounds one corner of a rectangular opening in a wall. The wall stands
-- square to `axis` ("X": the wall faces fore/aft, a = X; "Z": a = Z) at
-- `fixed`. (cornerA, cornerY) is the sharp corner; dirA / dirY (+1 / -1) point
-- from the corner into the opening. r = radius.
local function cornerFillet(parent, name, axis, fixed, thickness, cornerA, cornerY, dirA, dirY, r, color, material)
	local function point(a, y)
		if axis == "X" then
			return Vector3.new(a, y, fixed + thickness / 2)
		end
		return Vector3.new(fixed + thickness / 2, y, a)
	end
	local outward = (axis == "X") and Vector3.new(0, 0, 1) or Vector3.new(1, 0, 0)
	local steps = 3
	local corner = point(cornerA, cornerY)
	local previous = point(cornerA, cornerY + dirY * r)
	for i = 1, steps do
		local t = math.rad(90 * i / steps)
		local current = point(cornerA + dirA * r * (1 - math.cos(t)), cornerY + dirY * r * (1 - math.sin(t)))
		local before = #parent:GetChildren()
		triangle(parent, name, corner, previous, current, thickness, outward, color, material)
		for k = before + 1, #parent:GetChildren() do
			decor(parent:GetChildren()[k])
		end
		previous = current
	end
end

-- Rounds all four corners of an opening (a0..a1, y0..y1) in a wall.
local function roundOpening(parent, name, axis, fixed, thickness, a0, a1, y0, y1, rTop, rBottom, color, material)
	cornerFillet(parent, name, axis, fixed, thickness, a0, y1, 1, -1, rTop, color, material)
	cornerFillet(parent, name, axis, fixed, thickness, a1, y1, -1, -1, rTop, color, material)
	if rBottom and rBottom > 0 then
		cornerFillet(parent, name, axis, fixed, thickness, a0, y0, 1, 1, rBottom, color, material)
		cornerFillet(parent, name, axis, fixed, thickness, a1, y0, -1, 1, rBottom, color, material)
	end
end

-- One strake of plating between two stations. a0 / a1 are the lower and upper
-- point at one station, b0 / b1 at the next.
local function loftBand(parent, name, a0, a1, b0, b1, color)
	if math.abs(a0.X) < 0.01 and math.abs(a1.X) < 0.01 and math.abs(b0.X) < 0.01 and math.abs(b1.X) < 0.01 then
		return -- lies in the centre plane (forward of the stem)
	end

	-- "Outward" is away from an axis that runs high inside the ship.
	local centroid = (a0 + a1 + b0 + b1) / 4
	local axisZ = math.max(-300, math.min(300, centroid.Z))
	local outward = centroid - Vector3.new(0, 60, axisZ)

	local e, e2, l = a1 - a0, b1 - b0, b0 - a0
	if e.Magnitude > 0.02 and (e - e2).Magnitude < 0.001 and math.abs(e.Unit:Dot(l.Unit)) < 0.0005 then
		-- flat rectangular strake (parallel midbody): one part
		local yAxis, zAxis = e.Unit, l.Unit
		local xAxis = yAxis:Cross(zAxis)
		if xAxis:Dot(outward) < 0 then
			zAxis = -zAxis
			xAxis = -xAxis
		end
		make(parent, "Part", {
			Name = name,
			Size = Vector3.new(PLATE_FLAT, e.Magnitude, l.Magnitude),
			CFrame = CFrame.fromMatrix(centroid - xAxis * (PLATE_FLAT / 2), xAxis, yAxis, zAxis),
			Color = color,
		})
		return
	end

	for _, t in ipairs(quadTriangles(a0, a1, b0, b1)) do
		triangle(parent, name, t[1], t[2], t[3], PLATE_LOFT, outward, color)
	end
end

-- Deck plating that follows the hull: from zA to zB the deck reaches the
-- plating on both sides (never further out than the midship inner face).
local function hullDeck(parent, name, zA, zB, yTop, thickness, holes, color, material)
	local yBottom = yTop - thickness
	local yc = yTop - thickness / 2

	local function halfAt(z)
		return math.min(HULL_IN, hullHalf(yBottom, z) - 1)
	end

	local stops = hullProfile(zA, zB, halfAt)
	local runStart = nil

	local function flush(zEnd)
		if runStart ~= nil then
			slab(parent, name, -HULL_IN, HULL_IN, runStart, zEnd, yTop, thickness, holes, color, material)
			runStart = nil
		end
	end

	for i = 1, #stops - 1 do
		local z0, z1 = stops[i], stops[i + 1]
		local w0, w1 = halfAt(z0), halfAt(z1)

		if w0 >= HULL_IN - 0.001 and w1 >= HULL_IN - 0.001 then
			if runStart == nil then
				runStart = z0
			end
		else
			flush(z0)

			-- start (or stop) exactly where the deck has no width left
			if (w0 <= 0) ~= (w1 <= 0) then
				local inside, outside = z1, z0
				if w0 > 0 then
					inside, outside = z0, z1
				end
				for _ = 1, 24 do
					local mid = (inside + outside) / 2
					if halfAt(mid) > 0 then
						inside = mid
					else
						outside = mid
					end
				end
				if w0 <= 0 then
					z0, w0 = inside, 0
				else
					z1, w1 = inside, 0
				end
			end

			if (w0 > 0 or w1 > 0) and z1 - z0 > 0.05 then
				local wMin = math.min(w0, w1)
				if wMin > 0.05 then
					slab(parent, name, -wMin, wMin, z0, z1, yTop, thickness, holes, color, material)
				end
				if math.abs(w1 - w0) > 0.05 then
					for _, s in ipairs(SIDES) do
						if w1 > w0 then
							prism(parent, name, Vector3.new(s * w0, yc, z1), Vector3.new(s * (w1 - w0), 0, 0), Vector3.new(0, 0, z0 - z1), thickness, color, material)
						else
							prism(parent, name, Vector3.new(s * w1, yc, z0), Vector3.new(s * (w0 - w1), 0, 0), Vector3.new(0, 0, z1 - z0), thickness, color, material)
						end
					end
				end
			end
		end
	end
	flush(zB)
end

-- Inner face of the hull at a deck: where the painted liner stands.
local function hullInner(y, z)
	return math.min(HULL_IN, hullHalf(y, z) - 4)
end

-- Painted liner along the inside of the hull, from zA to zB on one side.
-- It stands at the half-breadth the hull has at height yRef (the narrowest
-- height of the space), so it is always inside the plating.
-- topAt(z) returns the top of the liner there (nil = no liner there).
local function sideLiner(parent, name, side, zA, zB, yRef, y0, topAt, color, cuts)
	local function innerAt(z)
		return hullInner(yRef, z)
	end

	local stops = hullProfile(zA, zB, innerAt, cuts)
	for i = 1, #stops - 1 do
		local z0, z1 = stops[i], stops[i + 1]
		local x0, x1 = innerAt(z0), innerAt(z1)
		local top = topAt((z0 + z1) / 2)

		-- stop where the two sides meet in the bow
		local minHalf = 0.75
		if x0 < minHalf and x1 > minHalf then
			z0 = z0 + (z1 - z0) * (minHalf - x0) / (x1 - x0)
			x0 = minHalf
		elseif x1 < minHalf and x0 > minHalf then
			z1 = z0 + (z1 - z0) * (minHalf - x0) / (x1 - x0)
			x1 = minHalf
		end

		if top and top - y0 > 0.05 and x0 >= minHalf and x1 >= minHalf and z1 - z0 > 0.05 then
			local yc = (y0 + top) / 2
			beam(
				parent,
				name,
				Vector3.new(side * (x0 - 0.15), yc, z0),
				Vector3.new(side * (x1 - 0.15), yc, z1),
				0.3,
				top - y0,
				color,
				MAT.paint
			)
		end
	end
end

-- Where (going forward from zFrom) the liners of both sides meet.
local function bowTipZ(yRef, zFrom)
	local lo, hi = HULL_BOW_Z, zFrom
	for _ = 1, 30 do
		local mid = (lo + hi) / 2
		if hullInner(yRef, mid) > 0.75 then
			hi = mid
		else
			lo = mid
		end
	end
	return hi
end

local function buildHull(ctx)
	local f = ctx.folders.Hull

	-- Keel plate: the flat of bottom under the parallel midbody, and the floor
	-- of the hold. This is the PrimaryPart: everything else is welded to it.
	local keel = block(f, "HullKeel", -FLAT_HALF, FLAT_HALF, Y.keel, Y.hold, KEEL_Z0, KEEL_Z1, COLOR.antifoul)
	ctx.model.PrimaryPart = keel
	ctx.hull = keel

	-- Shell plating, station by station.
	for i = 1, #HULL_SECTIONS - 1 do
		local a, b = HULL_SECTIONS[i], HULL_SECTIONS[i + 1]
		local sa, sb = HULL_STATIONS[i], HULL_STATIONS[i + 1]

		for band = 1, 8 do
			local wanted = true

			-- From the bow shoulder aft, the hull above Y 15 is built as walls
			-- (they have the elevator openings).
			if band >= 7 and sa[1] >= STATIONS[1] - 0.01 then
				wanted = false
			end

			-- The keel block already is the flat bottom here.
			if band == 1 and sa[1] >= KEEL_Z0 - 0.01 and sb[1] <= KEEL_Z1 + 0.01 then
				wanted = false
			end

			if wanted then
				for _, s in ipairs(SIDES) do
					local m = Vector3.new(s, 1, 1)
					loftBand(f, "HullPlate", a[band] * m, a[band + 1] * m, b[band] * m, b[band + 1] * m, HULL_BAND_COLOR[band])
				end
			end
		end
	end

	-- Transom: the last section, filled in.
	local stern = HULL_SECTIONS[#HULL_SECTIONS]
	local zT0, zT1 = HULL_STERN_Z - 4, HULL_STERN_Z
	for band = 2, 6 do
		local p, q = stern[band], stern[band + 1]
		if q.Y - p.Y > 0.02 then
			local xMin = math.min(p.X, q.X)
			block(f, "Transom", -xMin, xMin, p.Y, q.Y, zT0, zT1, HULL_BAND_COLOR[band])
			if q.X - p.X > 0.02 then
				for _, s in ipairs(SIDES) do
					prism(
						f,
						"Transom",
						Vector3.new(s * xMin, q.Y, (zT0 + zT1) / 2),
						Vector3.new(0, p.Y - q.Y, 0),
						Vector3.new(s * (q.X - p.X), 0, 0),
						zT1 - zT0,
						HULL_BAND_COLOR[band]
					)
				end
			end
		end
	end
	block(f, "Transom", -HULL_OUT, HULL_OUT, 15, 17, zT0, zT1)
	block(f, "TransomUpper", -HULL_OUT, HULL_OUT, 40.5, 48.5, zT0, zT1)
	-- The fantail opens to the sea through one big rounded opening.
	wall(f, "TransomFantail", "X", (zT0 + zT1) / 2, -HULL_IN, HULL_IN, 17, 40.5, zT1 - zT0, {
		{ a = 0, w = 2 * FANTAIL_HALF, y0 = Y.main, y1 = FANTAIL_TOP },
	})
	roundOpening(f, "TransomFantailCorner", "X", (zT0 + zT1) / 2, zT1 - zT0, -FANTAIL_HALF, FANTAIL_HALF, Y.main, FANTAIL_TOP, 6, 0)

	-- Upper hull sides (hangar deck to flight deck), open at the elevators.
	local function gapsFor(side)
		local list = hullSideDoorOpenings(side)
		for _, e in ipairs(ELEVATORS) do
			if e.side == side then
				table.insert(list, { a = e.z, w = ELEV_GAP + 4 })
			end
		end
		return list
	end

	wall(f, "HullSideUpperPort", "Z", -56.5, STATIONS[1], HULL_STERN_Z, 15, 48.5, 4, gapsFor(-1))
	wall(f, "HullSideUpperStarboard", "Z", 56.5, STATIONS[1], HULL_STERN_Z, 15, Y.gallery, 4, gapsFor(1))
	-- Above the gallery deck the starboard side opens into the island sponson.
	local upperGaps = {
		{ a = -150, w = ELEV_GAP + 4 },
		{ a = 132.5, w = 315 }, -- Z -25 .. 290
	}
	for _, o in ipairs(hullSideDoorOpenings(1)) do
		if o.y0 > Y.gallery then
			table.insert(upperGaps, o)
		end
	end
	wall(f, "HullSideUpperStarboard", "Z", 56.5, STATIONS[1], HULL_STERN_Z, Y.gallery, 48.5, 4, upperGaps)

	-- Bulbous bow.
	ball(f, "BulbousBow", Vector3.new(0, -24, -447), 18, COLOR.antifoul)
	cyl(f, "BulbousBowFairing", Vector3.new(0, -24, -447), Vector3.new(0, -24, -412), 16, COLOR.antifoul)

	-- Propellers (five blades each), shafts, V struts, rudders.
	for _, x in ipairs({ -38, -14, 14, 38 }) do
		local hub = Vector3.new(x, -29, 424)
		cyl(f, "PropellerShaft", Vector3.new(x, -27, 384), hub, 2, COLOR.hazeDark)
		decor(cyl(f, "PropellerHub", Vector3.new(x, -29, 422.6), Vector3.new(x, -29, 426), 2.8, COLOR.bronze))
		decor(ball(f, "PropellerCone", Vector3.new(x, -29, 426), 2.8, COLOR.bronze))
		local hand = (x > 0) and 1 or -1 -- inboard and outboard pairs turn opposite ways
		for k = 0, 4 do
			local cf = CFrame.new(x, -29, 424.3)
				* CFrame.Angles(0, 0, math.rad(72 * k))
				* CFrame.new(0, 4.1, 0)
				* CFrame.Angles(0, hand * math.rad(32), 0)
			decor(make(f, "Part", { Name = "PropellerBlade", Size = Vector3.new(3.4, 5.6, 0.35), CFrame = cf, Color = COLOR.bronze }))
			decor(make(f, "Part", {
				Name = "PropellerBladeTip",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.35, 3.4, 3.4),
				CFrame = cf * CFrame.new(0, 2.8, 0) * CFrame.Angles(0, math.rad(90), 0),
				Color = COLOR.bronze,
			}))
		end

		if CONFIG.build.hullDetail then
			-- two V struts hold each shaft below the hull
			for _, zs in ipairs({ 402, 419 }) do
				local t = (zs - 384) / 40
				local shaftY = -27 - 2 * t
				local top = keelAt(zs) + 0.6
				decor(cyl(f, "ShaftStrutBarrel", Vector3.new(x, shaftY, zs - 1.6), Vector3.new(x, shaftY - 0.16, zs + 1.6), 2.8, COLOR.antifoul))
				for _, d in ipairs(SIDES) do
					decor(beam(f, "ShaftStrut", Vector3.new(x, shaftY, zs), Vector3.new(x + d * 4.2, top, zs), 0.5, 2, COLOR.antifoul))
				end
			end
			-- bossing where the shaft leaves the hull
			decor(cyl(f, "ShaftBossing", Vector3.new(x, -26.6, 380), Vector3.new(x, -27.3, 390), 3.4, COLOR.antifoul))
		end
	end
	for _, x in ipairs({ -26, 26 }) do
		local top = keelAt(441) + 0.8
		block(f, "Rudder", x - 1, x + 1, -35.5, top, 433, 449, COLOR.antifoul)
		prism(f, "RudderHeel", Vector3.new(x, -35.5, 433), Vector3.new(0, 0, -3.5), Vector3.new(0, top + 35.5, 0), 2, COLOR.antifoul)
		decor(cyl(f, "RudderStock", Vector3.new(x, top - 1, 439), Vector3.new(x, top + 2.5, 439), 2.4, COLOR.antifoul))
	end

	-- Ship's name across the stern.
	sign(f, "SternName", Vector3.new(0, 44.5, HULL_STERN_Z + 0.06), Vector3.new(0, 0, 1), UP, 56, 4, CONFIG.shipName, {
		transparent = true,
		textColor = COLOR.dark,
		range = false,
	})

	if not CONFIG.build.hullDetail then
		return
	end

	-- Bilge keels: long fins along the turn of the bilge.
	for _, s in ipairs(SIDES) do
		local mid = Vector3.new(s * 57.6, -32.9, 40)
		make(f, "Part", {
			Name = "BilgeKeel",
			Size = Vector3.new(0.5, 3, 380),
			CFrame = CFrame.new(mid) * CFrame.Angles(0, 0, s * math.rad(45)),
			Color = COLOR.antifoul,
		})
	end

	-- Anchors in their hawse pipes, port and starboard bow.
	for _, s in ipairs(SIDES) do
		local y = 25
		local zf, za = -428, -420
		local pf = Vector3.new(s * (hullHalf(y, zf) + 0.5), y, zf)
		local pa = Vector3.new(s * (hullHalf(y, za) + 0.5), y, za)
		decor(beam(f, "AnchorShank", pf, pa, 1.4, 7, COLOR.dark))
		decor(beam(f, "AnchorFluke", pf - UP * 3.6, pa - UP * 3.6, 2.6, 2, COLOR.dark))
		decor(cyl(f, "HawsePipe", (pf + pa) / 2 + UP * 3, (pf + pa) / 2 + UP * 3 - Vector3.new(s * 4, -1.5, 0), 3, COLOR.hazeDark))
	end

	-- Draft marks at the bow and the stern (studs above the keel). The plate
	-- leans with the flare of the hull so it lies on the plating.
	local marks = "38\n36\n34\n32\n30"
	for _, z in ipairs({ -430, 432 }) do
		for _, s in ipairs(SIDES) do
			local xBottom, xTop = hullHalf(-5, z), hullHalf(5, z)
			local up = Vector3.new(s * (xTop - xBottom), 10, 0).Unit
			local normal = Vector3.new(s * up.Y, -s * up.X, 0)
			local pos = Vector3.new(s * (xBottom + xTop) / 2, 0, z) + normal * 0.6
			sign(f, "DraftMarks", pos, normal, up, 2, 10, marks, {
				transparent = true,
				range = 400,
			})
		end
	end
end

-- =============================================================
-- FLIGHT DECK + SPONSONS
-- =============================================================

local function buildFlightDeck(ctx)
	local f = ctx.folders.FlightDeck
	local top, th = Y.flight, 3
	local yc = top - th / 2
	local col, mat = COLOR.deck, MAT.deck

	-- Centerline strip, bow to stern.
	block(f, "FlightDeckCenter", -42, 42, top - th, top, -475, 475, col, mat)

	for _, s in ipairs(SIDES) do
		-- bow taper and stern taper
		prism(f, "FlightDeckBowTaper", Vector3.new(s * 42, yc, -300), Vector3.new(s * 20, 0, 0), Vector3.new(0, 0, -175), th, col, mat)
		block(f, "FlightDeckStern", s * 42, s * 60, top - th, top, 330, 475, col, mat)
		prism(f, "FlightDeckSternTaper", Vector3.new(s * 60, yc, 330), Vector3.new(s * 32, 0, 0), Vector3.new(0, 0, 145), th, col, mat)
	end

	-- Starboard side: sponson with elevators 1-3 and the island.
	block(f, "FlightDeckShoulderStarboard", 42, 62, top - th, top, -300, -222, col, mat)
	prism(f, "FlightDeckFlareStarboard", Vector3.new(62, yc, -222), Vector3.new(30, 0, 0), Vector3.new(0, 0, -40), th, col, mat)

	local starboardHoles = {
		{ x0 = 84.5, x1 = 88.5, z0 = 160 - ladderRun(10), z1 = 160 }, -- island ladder trunk (gallery -> 04 level)
	}
	local portHoles = {}
	for _, e in ipairs(ELEVATORS) do
		local hole = { x0 = e.side * HANGAR_X, x1 = e.side * 92, z0 = e.z - ELEV_GAP / 2, z1 = e.z + ELEV_GAP / 2 }
		if e.side == 1 then
			table.insert(starboardHoles, hole)
		else
			table.insert(portHoles, hole)
		end
	end
	slab(f, "FlightDeckStarboard", 42, 92, -222, 330, top, th, starboardHoles, col, mat)

	-- Port side: angled deck, then elevator 4.
	block(f, "FlightDeckShoulderPort", -62, -42, top - th, top, -300, -225, col, mat)
	prism(f, "FlightDeckAngleTip", Vector3.new(-62, yc, -225), Vector3.new(-66, 0, 0), Vector3.new(0, 0, -40), th, col, mat)
	block(f, "FlightDeckAngle", -128, -42, top - th, top, -225, 120, col, mat)
	prism(f, "FlightDeckAngleAft", Vector3.new(-92, yc, 120), Vector3.new(-36, 0, 0), Vector3.new(0, 0, 45), th, col, mat)
	slab(f, "FlightDeckPort", -92, -42, 120, 330, top, th, portHoles, col, mat)
end

-- =============================================================
-- DOOR + BULLSEYE
-- =============================================================

-- Watertight door together with the bullseye of the compartment it leads to.
-- opts.side:  -1 = bullseye on the side you push the door from (default),
--              1 = on the side the door swings to.
-- opts.pos / opts.normal: put the bullseye somewhere else entirely.
local function roomDoor(ctx, parent, spec, info, opts)
	opts = opts or {}
	spec.label = spec.label or info.name
	spec.class = info.class

	local door = hingedDoor(ctx, spec)

	if opts.pos then
		placard(parent, opts.pos, opts.normal, info)
	else
		local n = spec.normal
		local side = opts.side or -1
		local hingeDir = UP:Cross(n) * (spec.hingeSide or 1)
		local along = opts.along or -hingeDir -- away from the hinge
		local face = (spec.wallThickness or 1) / 2 + 0.06
		placard(parent, spec.pos + along * 4.7 + UP * 4.5 + n * (side * face), n * side, info)
	end

	return door
end

-- =============================================================
-- HANGAR DECK (MAIN DECK)
-- =============================================================

local function buildMainDeck(ctx)
	local f = ctx.folders.HangarDeck
	local floorTop, ceil = Y.main, 40.5
	local clear = 6.5
	local deckName = "MAIN DECK"

	local function info(room, zForward, zAft, position)
		return roomInfo("1", deckName, room, zForward, zAft, position)
	end

	-- Deck with elevator notches and ladder holes. Forward of the hangar it
	-- follows the flare of the bow (forecastle).
	-- ladder openings (see ladder layout below)
	local aftDownTop = 382.5
	local aftDownFoot = aftDownTop + ladderRun(floorTop - Y.d2)
	local holes = {
		{ x0 = -4, x1 = 0, z0 = aftDownTop, z1 = aftDownFoot - 1.6 + 0.7 }, -- aft passage, down to 2nd deck
	}
	for _, e in ipairs(ELEVATORS) do
		table.insert(holes, { x0 = e.side * HANGAR_X, x1 = e.side * 60, z0 = e.z - 40, z1 = e.z + 40 })
	end
	for _, t in ipairs(TRUNKS) do
		table.insert(holes, { x0 = t.side * HANGAR_X, x1 = t.side * 51, z0 = t.z + 2, z1 = t.z + 6.2 })
	end
	hullDeck(f, "HangarDeck", HULL_BOW_Z, HULL_STERN_Z, floorTop, 2, holes, COLOR.hangarDeck, MAT.deck)

	-- Hangar side walls.
	for _, s in ipairs(SIDES) do
		local openings = {}
		for _, e in ipairs(ELEVATORS) do
			if e.side == s then
				table.insert(openings, { a = e.z, w = ELEV_GAP, y0 = floorTop, y1 = 38 })
			end
		end
		for _, t in ipairs(TRUNKS) do
			if t.side == s then
				table.insert(openings, doorOpening(t.z, floorTop, clear))
			end
		end
		for _, pd in ipairs(HANGAR_PASSAGE_DOORS[s]) do
			table.insert(openings, { a = pd[1], w = pd[2] or 4, y0 = floorTop + DOOR_SILL, y1 = floorTop + DOOR_SILL + clear })
		end
		wall(f, "HangarSideWall", "Z", s * 45.5, -HANGAR_Z, HANGAR_Z, floorTop, ceil, 3, openings)
	end

	-- Hangar end walls.
	wall(f, "HangarForwardWall", "X", -296.5, -HULL_IN, HULL_IN, floorTop, ceil, 3, {
		doorOpening(0, floorTop, clear),
		doorOpening(-SIDE_PASSAGE_X, floorTop, clear), -- side passages -> forecastle
		doorOpening(SIDE_PASSAGE_X, floorTop, clear),
	})
	wall(f, "HangarAftWall", "X", 296.5, -HULL_IN, HULL_IN, floorTop, ceil, 3, {
		doorOpening(0, floorTop, clear),
		doorOpening(-SIDE_PASSAGE_X, floorTop, clear), -- port side passage -> jet engine shop
	})

	-- Hangar bays.
	local bays = {
		{ "HANGAR BAY 1", -HANGAR_Z, -68 },
		{ "HANGAR BAY 2", -68, 100 },
		{ "HANGAR BAY 3", 100, HANGAR_Z },
	}
	for _, b in ipairs(bays) do
		register(ctx, info({ b[1], "Q", "V-3" }, b[2], b[3], 0), Vector3.new(0, floorTop, (b[2] + b[3]) / 2))
	end
	sign(f, "HangarBaySign", Vector3.new(0, 34, -294.94), Vector3.new(0, 0, 1), UP, 34, 4, "HANGAR BAY 1", { range = 400 })
	sign(f, "HangarBaySign", Vector3.new(-43.94, 34, 40), Vector3.new(1, 0, 0), UP, 34, 4, "HANGAR BAY 2", { range = 400 })
	sign(f, "HangarBaySign", Vector3.new(0, 34, 294.94), Vector3.new(0, 0, -1), UP, 34, 4, "HANGAR BAY 3", { range = 400 })

	-- Forecastle (anchor handling space in the bow).
	local forecastle = register(ctx, info({ "FORECASTLE", "Q", "1ST" }, HULL_BOW_Z, -HANGAR_Z, 0), Vector3.new(0, floorTop, -360))
	roomDoor(ctx, f, {
		name = "Door_Forecastle",
		pos = Vector3.new(0, floorTop, -296.5),
		normal = Vector3.new(0, 0, -1),
		wallThickness = 3,
	}, forecastle)
	sign(f, "ForecastleSign", Vector3.new(0, 30, -298.06), Vector3.new(0, 0, -1), UP, 30, 3, forecastle.number .. "  FORECASTLE", { range = 300 })
	lamp(f, "ForecastleLight", Vector3.new(0, ceil - 0.2, -340), 54, 1)
	lamp(f, "ForecastleLight", Vector3.new(0, ceil - 0.2, -410), 50, 1)

	if CONFIG.build.hullDetail then
		-- anchor windlasses and chains
		for _, s in ipairs(SIDES) do
			local capstan = Vector3.new(s * 13, floorTop, -396)
			cyl(f, "AnchorWindlass", capstan, capstan + UP * 3.2, 5.5, COLOR.hazeDark)
			decor(cyl(f, "WindlassCap", capstan + UP * 3.2, capstan + UP * 3.7, 6.4, COLOR.dark))
			local hawse = Vector3.new(s * (hullHalf(floorTop, -424) - 4.5), floorTop + 0.4, -424)
			decor(beam(f, "AnchorChain", capstan + UP * 0.4, hawse, 1.1, 0.7, COLOR.dark))
			decor(beam(f, "AnchorChain", capstan + UP * 0.4, Vector3.new(s * 6, floorTop + 0.4, -330), 1.1, 0.7, COLOR.dark))
			cyl(f, "ChainPipe", Vector3.new(s * 6, floorTop, -330), Vector3.new(s * 6, floorTop + 1.6, -330), 2.6, COLOR.hazeDark)
		end
	end

	-- Aft passage door.
	local aftPassage = info({ "AFT PASSAGEWAY", "L", "" }, HANGAR_Z, 420, 0)
	roomDoor(ctx, f, {
		name = "Door_HangarAft",
		pos = Vector3.new(0, floorTop, 296.5),
		normal = Vector3.new(0, 0, 1),
		wallThickness = 3,
		openAngle = 90,
	}, aftPassage)

	-- Hangar bay division doors (fire doors that split the hangar in 3 bays).
	for i, zd in ipairs({ -68, 100 }) do
		for _, s in ipairs(SIDES) do
			block(f, "HangarDivisionBulkhead", s * 20, s * 44, floorTop, ceil, zd - 1, zd + 1)
		end
		block(f, "HangarDivisionHeader", -20, 20, 38, ceil, zd - 1, zd + 1)

		slidingDoor(ctx, {
			name = "HangarBayDoor" .. i,
			label = "Hangar Bay Door " .. i,
			open = true,
			openTime = 5,
			panels = {
				{ x0 = -20, x1 = 0, y0 = floorTop + 0.1, y1 = 38, z0 = zd + 1.1, z1 = zd + 2.1, slide = Vector3.new(-20, 0, 0) },
				{ x0 = 0, x1 = 20, y0 = floorTop + 0.1, y1 = 38, z0 = zd + 1.1, z1 = zd + 2.1, slide = Vector3.new(20, 0, 0) },
			},
			controls = {
				{ pos = Vector3.new(30, floorTop + 4, zd - 1.25), normal = Vector3.new(0, 0, -1) },
				{ pos = Vector3.new(42.4, floorTop + 4, zd + 1.25), normal = Vector3.new(0, 0, 1) },
			},
		})
		stencil(f, "FrameStencil", Vector3.new(0, 39.2, zd - 1.06), Vector3.new(0, 0, -1), 14, 1.6, { "FR " .. frameAt(zd) }, { transparent = true, textColor = COLOR.white, range = 300 })
	end

	-- Sliding hangar doors at each elevator opening.
	ctx.elevatorDoors = {}
	for _, e in ipairs(ELEVATORS) do
		local s = e.side
		local xa, xb = s * 42.8, s * 43.8
		local half = ELEV_GAP / 2 + 0.25
		local slideA, slideB
		if e.doorMode == "forward" then
			slideA = Vector3.new(0, 0, -2 * half)
			slideB = Vector3.new(0, 0, -2 * half)
		else
			slideA = Vector3.new(0, 0, -half)
			slideB = Vector3.new(0, 0, half)
		end

		ctx.elevatorDoors[e.id] = slidingDoor(ctx, {
			name = "ElevatorDoor" .. e.id,
			label = "Elevator " .. e.id .. " Hangar Door",
			open = false,
			openTime = 5,
			panels = {
				{ x0 = xa, x1 = xb, y0 = floorTop + 0.1, y1 = 38, z0 = e.z - half, z1 = e.z, slide = slideA },
				{ x0 = xa, x1 = xb, y0 = floorTop + 0.1, y1 = 38, z0 = e.z, z1 = e.z + half, slide = slideB },
			},
			controls = {
				{ pos = Vector3.new(s * 43.75, floorTop + 4, e.doorPanelZ), normal = Vector3.new(-s, 0, 0) },
			},
		})
		stencil(f, "ElevatorStencil", Vector3.new(s * 43.94, 39.2, e.z), Vector3.new(-s, 0, 0), 22, 1.8, { "AIRCRAFT ELEVATOR " .. e.id }, { transparent = true, textColor = COLOR.yellow, range = 300 })
	end

	-- Ladder trunks between the hangar wall and the hull side.
	for i, t in ipairs(TRUNKS) do
		local s = t.side
		local position = (s == 1) and 5 or 6
		-- The trunk is part of the hangar side passage: a door at each end.
		wall(f, "TrunkBulkhead", "X", t.z - 8, s * HANGAR_X, s * HULL_IN, floorTop, ceil, 1, { doorOpening(s * SIDE_PASSAGE_X, floorTop, clear) })
		wall(f, "TrunkBulkhead", "X", t.z + 8, s * HANGAR_X, s * HULL_IN, floorTop, ceil, 1, {
			{ a = s * TRUNK_AFT_DOOR_X, w = 3, y0 = floorTop + DOOR_SILL, y1 = floorTop + DOOR_SILL + clear },
		})

		local trunk = register(ctx, info({ "LADDER TRUNK " .. i, "T", "R" }, t.z - 7.5, t.z + 7.5, position), Vector3.new(s * 50.5, floorTop, t.z))
		roomDoor(ctx, f, {
			name = "Door_LadderTrunk" .. i,
			pos = Vector3.new(s * 45.5, floorTop, t.z),
			normal = Vector3.new(-s, 0, 0), -- swings into the hangar, clear of the ladders
			wallThickness = 3,
		}, trunk, { side = 1 })

		stencil(f, "TrunkStencil", Vector3.new(s * 43.94, floorTop + 9.3, t.z), Vector3.new(-s, 0, 0), 10, 2.4, {
			"LADDER TRUNK " .. i,
			"UP: 03 LEVEL     DOWN: 2ND DECK",
		}, { band = COLOR.yellow })

		-- inside the trunk, on the hull side, below the up ladder
		local inward = Vector3.new(-s, 0, 0)
		stencil(f, "TrunkStencil", Vector3.new(s * (HULL_IN - 0.06), floorTop + 3.4, t.z + 0.8), inward, 5.2, 2.6, {
			deckName .. "  FR " .. frameAt(t.z),
			arrowLine(inward, Vector3.new(0, 0, -1), "UP: 03 LEVEL"),
			arrowLine(inward, Vector3.new(0, 0, 1), "DOWN: 2ND DECK"),
		}, { band = COLOR.yellow })

		-- Up: hangar deck -> 03 gallery deck, along the hull side, rising aft.
		inclinedLadder(ctx, {
			name = "TrunkLadderUp" .. i,
			x = s * 52.5,
			zFoot = t.z - 5,
			yFoot = floorTop,
			yTop = Y.gallery,
			dir = 1,
		})

		-- Down: 2nd deck -> hangar deck, along the hangar wall, rising forward.
		inclinedLadder(ctx, {
			name = "TrunkLadderDown" .. i,
			x = s * 49,
			zFoot = t.z + 2 + ladderRun(floorTop - Y.d2),
			yFoot = Y.d2,
			yTop = floorTop,
			dir = -1,
		})
		hatchRail(f, "TrunkHatchRail", s * HANGAR_X, s * 51, t.z + 2, t.z + 6.2, floorTop, { (s == 1) and "x1" or "x0", "z1" })
		hatchCoaming(f, math.min(s * HANGAR_X, s * 51), math.max(s * HANGAR_X, s * 51), t.z + 2, t.z + 6.2, floorTop)

		lamp(f, "TrunkLight", Vector3.new(s * 48.6, ceil - 0.2, t.z), 24, 0.8)
	end

	-- Aft shops, between the hangar and the fantail.
	local shops = {
		[1] = { "AIRFRAMES SHOP", "Q", "IM-2" },
		[-1] = { "JET ENGINE SHOP", "Q", "IM-2" },
	}
	for _, s in ipairs(SIDES) do
		wall(f, "AftPassageBulkhead", "Z", s * PASS_X, HANGAR_Z, 420, floorTop, ceil, 1, { doorOpening(359, floorTop, clear) }, COLOR.bulkhead, MAT.paint)

		local shop = register(ctx, info(shops[s], HANGAR_Z, 420, (s == 1) and 1 or 2), Vector3.new(s * 29.5, floorTop, 359))
		roomDoor(ctx, f, {
			name = "Door_Main_" .. ((s == 1) and "Airframes" or "JetShop"),
			pos = Vector3.new(s * PASS_X, floorTop, 359),
			normal = Vector3.new(s, 0, 0),
			hingeSide = s,
			style = "dogged",
		}, shop)
		lamp(f, "RoomLight", Vector3.new(s * 29.5, ceil - 0.2, 335), 50, 1.1)
		lamp(f, "RoomLight", Vector3.new(s * 29.5, ceil - 0.2, 390), 50, 1.1)
	end
	lamp(f, "PassageLight", Vector3.new(0, ceil - 0.2, 316), 26, 0.8)
	lamp(f, "PassageLight", Vector3.new(0, ceil - 0.2, 404), 26, 0.8)

	-- Aft passage ladders: up to the 03 level (rising forward), and down to
	-- the 2nd deck (rising forward, so it is entered from the hangar side).
	local aftUpFoot = 340
	local aftUpTop = inclinedLadder(ctx, {
		name = "AftLadderToGallery",
		x = 2,
		zFoot = aftUpFoot,
		yFoot = floorTop,
		yTop = Y.gallery,
		dir = -1,
	})
	inclinedLadder(ctx, {
		name = "AftLadderToSecondDeck",
		x = -2,
		zFoot = aftDownFoot,
		yFoot = Y.d2,
		yTop = floorTop,
		dir = -1,
	})
	hatchRail(f, "AftHatchRail", -4, 0, aftDownTop, aftDownFoot - 0.9, floorTop, { "x1", "z1" })
	hatchCoaming(f, -4, 0, aftDownTop, aftDownFoot - 0.9, floorTop)

	-- wayfinding in the aft passage
	for _, s in ipairs(SIDES) do
		local inward = Vector3.new(-s, 0, 0)
		stencil(f, "Wayfinding", Vector3.new(s * (PASS_X - 0.56), floorTop + 5.2, 345), inward, 6.4, 2.8, {
			deckName .. "  FR " .. frameAt(345),
			foreAftLine(inward),
			arrowLine(inward, Vector3.new(0, 0, -1), "UP: 03 LEVEL  FR " .. frameAt(aftUpTop)),
			arrowLine(inward, Vector3.new(0, 0, 1), "DOWN: 2ND DECK  FR " .. frameAt(aftDownTop)),
		}, { band = COLOR.hangarDeck })
	end

	-- Fantail (open to the stern).
	wall(f, "FantailBulkhead", "X", 420, -HULL_IN, HULL_IN, floorTop, ceil, 1.5, {
		doorOpening(0, floorTop, clear),
		doorOpening(-30, floorTop, clear), -- from the jet engine shop
		doorOpening(30, floorTop, clear), -- from the airframes shop
	})
	local fantail = register(ctx, info({ "FANTAIL", "Q", "1ST" }, 420, HULL_STERN_Z, 0), Vector3.new(0, floorTop, 436))
	roomDoor(ctx, f, {
		name = "Door_Fantail",
		pos = Vector3.new(0, floorTop, 420),
		normal = Vector3.new(0, 0, 1),
		wallThickness = 1.5,
		hingeSide = -1,
	}, fantail, { pos = Vector3.new(PASS_X - 0.56, floorTop + 4.5, 415.6), normal = Vector3.new(-1, 0, 0) })
	lamp(f, "FantailLight", Vector3.new(-28, ceil - 0.2, 436), 40, 0.9)
	lamp(f, "FantailLight", Vector3.new(28, ceil - 0.2, 436), 40, 0.9)

	-- Hangar overhead lights.
	for _, x in ipairs({ -22, 22 }) do
		for z = -270, 270, 60 do
			local fixture = make(f, "Part", {
				Name = "HangarLight",
				Size = Vector3.new(6, 0.4, 3),
				CFrame = CFrame.new(x, ceil - 0.25, z),
				Color = COLOR.lightCool,
				Material = MAT.neon,
			})
			decor(fixture)

			if CONFIG.build.interiorLights then
				local light = Instance.new("SurfaceLight")
				light.Face = Enum.NormalId.Bottom
				light.Angle = 150
				light.Range = 48
				light.Brightness = 1.6
				light.Color = COLOR.lightCool
				light.Shadows = false
				light.Parent = fixture
			end
		end
	end
end

-- =============================================================
-- SPONSONS (hollow, with openings to the sea) + ELEVATOR WELLS
-- =============================================================

-- A plate along Z between two points of a cross-section. p and q are
-- { distance from the centreline, height }; the outer face lies on p-q.
local function profilePlate(parent, name, side, p, q, z0, z1, thickness, color, material)
	local a = Vector3.new(side * p[1], p[2], 0)
	local b = Vector3.new(side * q[1], q[2], 0)
	local xAxis = (b - a).Unit
	local zAxis = Vector3.new(0, 0, side)
	local yAxis = zAxis:Cross(xAxis) -- up and inboard
	local mid = (a + b) / 2 + yAxis * (thickness / 2) + Vector3.new(0, 0, (z0 + z1) / 2)
	return make(parent, "Part", {
		Name = name,
		Size = Vector3.new((b - a).Magnitude, thickness, z1 - z0),
		CFrame = CFrame.fromMatrix(mid, xAxis, yAxis, zAxis),
		Color = color or COLOR.haze,
		Material = material or MAT.steel,
	})
end

-- End wall of a sponson (its whole cross-section), from zMin to zMax.
local function sponsonEndWall(parent, side, zMin, zMax, top)
	local P = SPONSON_PROFILE
	local last = P[#P]
	block(parent, "SponsonEndWall", side * HULL_OUT, side * SPONSON_X, last[2], top, zMin, zMax)
	local corner = Vector3.new(side * HULL_OUT, last[2], zMax)
	for i = 1, #P - 1 do
		triangle(
			parent,
			"SponsonEndWall",
			corner,
			Vector3.new(side * P[i][1], P[i][2], zMax),
			Vector3.new(side * P[i + 1][1], P[i + 1][2], zMax),
			zMax - zMin,
			Vector3.new(0, 0, 1)
		)
	end
end

-- Static pintle mount at a sponson opening (no controls: just the fitting).
local function pintleMount(parent, pos, side)
	decor(cyl(parent, "PintlePedestal", pos, pos + UP * 3.2, 0.7, COLOR.hazeDark))
	decor(block(parent, "PintleCradle", pos.X - 0.5, pos.X + 0.5, pos.Y + 3.2, pos.Y + 3.9, pos.Z - 0.4, pos.Z + 0.4, COLOR.dark))
	decor(cyl(parent, "PintleBarrel", pos + UP * 3.6, pos + UP * 3.6 + Vector3.new(side * 3.4, 0, 0), 0.3, COLOR.dark))
	decor(block(parent, "PintleAmmoBox", pos.X - 0.5, pos.X + 0.5, pos.Y + 2.9, pos.Y + 3.7, pos.Z + 0.4, pos.Z + 1.4, COLOR.hazeDark))
end

-- Double bitt (mooring fitting).
local function bitts(parent, pos, along)
	for _, d in ipairs(SIDES) do
		local p = pos + along * (d * 1.1)
		cyl(parent, "Bitt", p, p + UP * 1.7, 1, COLOR.dark)
		decor(cyl(parent, "BittCap", p + UP * 1.7, p + UP * 1.95, 1.3, COLOR.dark))
	end
	decor(beam(parent, "BittBase", pos - along * 1.9 + UP * 0.1, pos + along * 1.9 + UP * 0.1, 1.5, 0.2, COLOR.hazeDark))
end

local function buildSponsons(ctx)
	local f = ctx.folders.Sponsons
	local P = SPONSON_PROFILE
	local floorTop = Y.main
	local sillY = P[#P][2] -- where the outer face starts

	local function info(room, position)
		return roomInfo("1", "MAIN DECK", room, room[4], room[5], position)
	end

	for _, sp in ipairs(SPONSONS) do
		local s = sp.side
		local z0, z1 = sp.z0, sp.z1
		local top = sp.top
		local position = (s == 1) and 7 or 8
		sp.records = {}

		-- end walls: where a sponson meets an elevator well the wall stands in
		-- the well (it is the side of the well too)
		local a0 = inElevatorGap(s, z0 - 3, 42) and (z0 - 2) or z0
		local a1 = inElevatorGap(s, z1 + 3, 42) and (z1 + 2) or z1
		sponsonEndWall(f, s, a0, a0 + 2, 48.5)
		sponsonEndWall(f, s, a1 - 2, a1, 48.5)
		local i0, i1 = a0 + 2, a1 - 2 -- inside faces

		-- belly
		for i = 1, #P - 1 do
			profilePlate(f, "SponsonBelly", s, P[i], P[i + 1], i0, i1, 1.1)
		end

		-- outer face with its openings
		local openings = {}
		for _, port in ipairs(sp.ports) do
			local big = port[2] >= 12
			table.insert(openings, {
				a = port[1],
				w = port[2],
				y0 = big and sillY or (floorTop + 5),
				y1 = big and (floorTop + 11) or (floorTop + 10),
			})
		end
		local access = nil
		if CONFIG.build.galleryDeck then
			for _, ca in ipairs(CATWALK_ACCESS) do
				if ca.sponson == sp.key then
					access = ca
				end
			end
		end
		local faceOpenings = {}
		for _, o in ipairs(openings) do
			table.insert(faceOpenings, o)
		end
		if access then
			table.insert(faceOpenings, { a = access.z, w = 4, y0 = Y.gallery + 0.4, y1 = Y.gallery + 6.4 })
		end
		wall(f, "SponsonFace", "Z", s * (SPONSON_X - 1), i0, i1, sillY, top, 2, faceOpenings)

		if access then
			-- bridge across the sponson at gallery deck level, hull door to face door
			local g = Y.gallery
			local z = access.z
			block(f, "FlightDeckAccessBridge", s * HULL_OUT, s * (SPONSON_X - 2), g - 0.6, g, z - 5.2, z + 5.2, COLOR.hazeDark, MAT.plate)
			for _, d in ipairs(SIDES) do
				railing(f, "FlightDeckAccessRail", { Vector3.new(s * (HULL_OUT + 0.2), g, z + d * 5), Vector3.new(s * (SPONSON_X - 2.2), g, z + d * 5) }, 3.5)
				decor(beam(f, "FlightDeckAccessBrace", Vector3.new(s * HULL_OUT, g - 9, z + d * 4.8), Vector3.new(s * 76, g - 0.6, z + d * 4.8), 0.6, 0.6, COLOR.hazeDark))
			end
			lamp(f, "AccessLight", Vector3.new(s * 74, 48.3, z), 26, 0.9, nil, "X")
			hingedDoor(ctx, {
				name = "Door_FlightDeckAccess" .. access.name .. "_Hull",
				label = "Flight Deck Access",
				class = "Z",
				pos = Vector3.new(s * (HULL_OUT + HULL_IN) / 2, g, z),
				normal = Vector3.new(s, 0, 0),
				wallThickness = HULL_OUT - HULL_IN,
				openAngle = 95,
				height = 6,
				sill = DOOR_SILL,
				style = "quick",
			})
			hingedDoor(ctx, {
				name = "Door_FlightDeckAccess" .. access.name .. "_Catwalk",
				label = "Catwalk / Flight Deck",
				class = "Z",
				pos = Vector3.new(s * (SPONSON_X - 1), g, z),
				normal = Vector3.new(-s, 0, 0),
				wallThickness = 2,
				openAngle = 95,
				height = 6,
				sill = DOOR_SILL,
				style = "quick",
			})
			stencil(f, "AccessStencil", Vector3.new(s * (HULL_IN - 0.36), g + 4.6, z + 4.6), Vector3.new(-s, 0, 0), 4.6, 1.3, { "FLIGHT DECK ACCESS", "VIA CATWALK" }, { band = COLOR.green })
			stencil(f, "AccessStencil", Vector3.new(s * (SPONSON_X - 2.06), g + 4.6, z - 4.5), Vector3.new(-s, 0, 0), 3.6, 1.2, { "CATWALK", "UP: FLIGHT DECK" }, { band = COLOR.green })
			stencil(f, "AccessStencil", Vector3.new(s * (HULL_OUT + 0.06), g + 4.6, z - 4.5), Vector3.new(s, 0, 0), 3.6, 1.2, { "03 GALLERY DECK", "WING PASSAGEWAY" }, { band = COLOR.green })
		end

		for _, o in ipairs(openings) do
			local big = o.w >= 12
			roundOpening(f, "SponsonPortCorner", "Z", s * (SPONSON_X - 1), 2, o.a - o.w / 2, o.a + o.w / 2, o.y0, o.y1, 2.6, big and 0 or 1.4)
			if big then
				-- thick coaming around the opening, and a guard rail across it
				decor(block(f, "SponsonPortSill", s * (SPONSON_X - 2.2), s * (SPONSON_X + 0.25), sillY - 0.2, sillY + 0.3, o.a - o.w / 2, o.a + o.w / 2, COLOR.hazeDark))
				railing(f, "SponsonPortRail", {
					Vector3.new(s * (SPONSON_X - 0.5), sillY + 0.3, o.a - o.w / 2 + 0.2),
					Vector3.new(s * (SPONSON_X - 0.5), sillY + 0.3, o.a + o.w / 2 - 0.2),
				}, 3.4)
			end
			decor(block(f, "SponsonPortEyebrow", s * (SPONSON_X - 0.2), s * (SPONSON_X + 0.5), o.y1 + 0.2, o.y1 + 0.6, o.a - o.w / 2 - 0.6, o.a + o.w / 2 + 0.6, COLOR.hazeDark))
		end

		-- deck inside
		block(f, "SponsonDeck", s * HULL_OUT, s * 88.8, floorTop - 1, floorTop, i0, i1, COLOR.hangarDeck, MAT.deck)
		if sp.deckAbove then
			block(f, "SponsonOverhead", s * HULL_OUT, s * SPONSON_X, top, top + 1, i0, i1)
		end

		-- compartments
		for k, room in ipairs(sp.rooms) do
			local zf, za = math.max(room[4], i0), math.min(room[5], i1)
			local zc = (zf + za) / 2
			local record = register(ctx, info(room, position), Vector3.new(s * 62, floorTop, zc))
			sp.records[k] = record

			if k > 1 then
				-- bulkhead to the compartment forward of this one, with a door
				wall(f, "SponsonBulkhead", "X", room[4], s * HULL_OUT, s * (SPONSON_X - 2), floorTop, top, 1, { doorOpening(s * 70, floorTop, 6.5) }, COLOR.bulkhead, MAT.paint)
				block(f, "SponsonBulkheadFoot", s * 86, s * (SPONSON_X - 2), sillY - 1, floorTop, room[4] - 0.5, room[4] + 0.5, COLOR.bulkhead, MAT.paint)
				roomDoor(ctx, f, {
					name = "Door_Sponson" .. sp.key .. "_" .. k,
					pos = Vector3.new(s * 70, floorTop, room[4]),
					normal = Vector3.new(0, 0, 1),
					style = "dogged",
				}, record)
			end

			for z = zf + 10, za - 6, 26 do
				lamp(f, "RoomLight", Vector3.new(s * 72, top - 0.2, z), 46, 1)
			end
			sign(f, "SponsonSign", Vector3.new(s * (HULL_OUT + 0.06), floorTop + 10.5, zc), Vector3.new(s, 0, 0), UP, math.min(30, za - zf - 6), 2, record.number .. "  " .. room[1], { range = 160 })
		end

		-- doors in the hull side
		for k, z in ipairs(sp.doors) do
			local record = sp.records[1]
			for i, room in ipairs(sp.rooms) do
				if z >= room[4] and z <= room[5] then
					record = sp.records[i]
				end
			end
			roomDoor(ctx, f, {
				name = "Door_Sponson" .. sp.key .. "_Hull" .. k,
				pos = Vector3.new(s * (HULL_OUT + HULL_IN) / 2, floorTop, z),
				normal = Vector3.new(s, 0, 0),
				wallThickness = HULL_OUT - HULL_IN,
				openAngle = 95,
				style = "quick",
			}, record)
		end

		-- fittings
		if CONFIG.build.hullDetail then
			for _, port in ipairs(sp.ports) do
				if port[2] >= 12 then
					bitts(f, Vector3.new(s * 84, floorTop, port[1] - port[2] / 2 - 2.4), Vector3.new(0, 0, 1))
					decor(block(f, "FairleadChock", s * 87.6, s * 89.4, floorTop, floorTop + 0.9, port[1] + port[2] / 2 - 2.6, port[1] + port[2] / 2 - 0.6, COLOR.dark))
				end
			end
			local first = sp.ports[1]
			pintleMount(f, Vector3.new(s * 88.6, floorTop, first[1]), s)

			-- frames on the overhead and up the outer face
			for z = i0 + 8, i1 - 4, 12 do
				decor(block(f, "SponsonFrame", s * HULL_OUT, s * (SPONSON_X - 2), top - 1, top, z - 0.25, z + 0.25, COLOR.hazeDark))
			end
		end
	end

	-- What the sponson spaces are used for.
	if CONFIG.build.hullDetail then
		-- replenishment stations: hose saddles and a kingpost
		for _, st in ipairs({ { 1, -67.5 }, { 1, 140 }, { -1, 144 } }) do
			local s, z = st[1], st[2]
			cyl(f, "ReplenishmentKingpost", Vector3.new(s * 80, Y.main, z + 12), Vector3.new(s * 80, Y.main + 16, z + 12), 1.4, COLOR.hazeDark)
			decor(beam(f, "ReplenishmentBoom", Vector3.new(s * 80, Y.main + 15, z + 12), Vector3.new(s * 88, Y.main + 12, z + 12), 0.5, 0.5, COLOR.hazeDark))
			for k = 0, 2 do
				decor(cyl(f, "FuelHoseReel", Vector3.new(s * 64, Y.main + 2.2, z - 14 + k * 5), Vector3.new(s * 66.4, Y.main + 2.2, z - 14 + k * 5), 3.6, COLOR.dark))
				decor(block(f, "FuelHoseReelStand", s * 63.8, s * 66.6, Y.main, Y.main + 0.6, z - 15.5 + k * 5, z - 12.5 + k * 5, COLOR.hazeDark))
			end
			decor(block(f, "FuelRiser", s * 60, s * 61.4, Y.main, Y.main + 5, z - 10, z - 7, COLOR.red))
			stencil(f, "StationStencil", Vector3.new(s * (HULL_OUT + 0.06), Y.main + 6.6, z - 8.5), Vector3.new(s, 0, 0), 5, 1.4, { "FUELING STATION", "NO SMOKING" }, { band = COLOR.red })
		end

		-- port boat bay: a rigid inflatable boat on its cradle
		do
			local z = 300
			block(f, "BoatCradle", -76, -66, Y.main, Y.main + 1, z - 9, z + 9, COLOR.hazeDark)
			block(f, "BoatHull", -75, -67, Y.main + 1, Y.main + 2.6, z - 10, z + 9, COLOR.dark)
			decor(prism(f, "BoatBow", Vector3.new(-71, Y.main + 1, z - 10), Vector3.new(0, 0, -4), Vector3.new(0, 1.6, 0), 8, COLOR.dark))
			for _, d in ipairs(SIDES) do
				decor(cyl(f, "BoatSponsonTube", Vector3.new(-71 + d * 4, Y.main + 2.8, z - 11), Vector3.new(-71 + d * 4, Y.main + 2.8, z + 9), 1.5, COLOR.hazeDark))
			end
			decor(block(f, "BoatConsole", -72, -70, Y.main + 2.6, Y.main + 4.4, z + 1, z + 3, COLOR.haze))
			decor(beam(f, "BoatDavit", Vector3.new(-62, Y.main, z), Vector3.new(-62, Y.main + 14, z), 1, 1, COLOR.hazeDark))
			decor(beam(f, "BoatDavit", Vector3.new(-62, Y.main + 14, z), Vector3.new(-82, Y.main + 12.5, z), 0.8, 0.8, COLOR.hazeDark))
		end

		-- quarterdeck: stowed accommodation ladder, watch podium and the bell
		do
			decor(beam(f, "AccommodationLadder", Vector3.new(68, Y.main + 1.2, 184), Vector3.new(68, Y.main + 1.2, 206), 3.4, 0.8, COLOR.hazeDark))
			decor(beam(f, "AccommodationLadderRail", Vector3.new(66.4, Y.main + 2.6, 184), Vector3.new(66.4, Y.main + 2.6, 206), 0.2, 0.2, COLOR.dark))
			block(f, "QuarterdeckPodium", 76, 78.4, Y.main, Y.main + 3.6, 199, 201, COLOR.signBlue, MAT.paint)
			decor(cyl(f, "ShipsBellPost", Vector3.new(80, Y.main, 204), Vector3.new(80, Y.main + 5, 204), 0.4, COLOR.dark))
			decor(ball(f, "ShipsBell", Vector3.new(80, Y.main + 4.4, 203.2), 1.4, COLOR.bronze))
			stencil(f, "QuarterdeckStencil", Vector3.new(77.2, Y.main + 2.2, 198.94), Vector3.new(0, 0, -1), 2.2, 2, { "USS", CONFIG.shipName, "CVN " .. CONFIG.hullNumber }, { band = COLOR.yellow })
		end

		-- crane machinery
		block(f, "CraneWinch", 62, 70, Y.main, Y.main + 4, 59, 67, COLOR.hazeDark)
		decor(cyl(f, "CraneWinchDrum", Vector3.new(63, Y.main + 5.4, 63), Vector3.new(69, Y.main + 5.4, 63), 3, COLOR.dark))
		block(f, "CraneHydraulicUnit", 62, 67, Y.main, Y.main + 5, 86, 96, COLOR.haze)
	end

	-- Angled deck sponson (port): one long wedge under the overhang.
	prism(f, "SponsonAngledDeck", Vector3.new(-HULL_OUT, 48.5, (-225 + 120) / 2), Vector3.new(-(126 - HULL_OUT), 0, 0), Vector3.new(0, 16 - 48.5, 0), 345)
	block(f, "SponsonAngledDeckFascia", -128, -126, 44.5, 48.5, -225, 120)
	if CONFIG.build.hullDetail then
		-- deep frames under the angled deck
		for z = -210, 110, 20 do
			decor(prism(f, "SponsonAngledDeckFrame", Vector3.new(-HULL_OUT, 47.5, z), Vector3.new(-(127 - HULL_OUT), 0, 0), Vector3.new(0, 13.5 - 47.5, 0), 0.8, COLOR.hazeDark))
		end
	end

	-- Outer wall of the gallery deck spaces in the island sponson.
	block(f, "SponsonIslandWall", 90, 92, Y.gallery, 48.5, 55, 210)

	-- Elevator wells.
	for _, e in ipairs(ELEVATORS) do
		local s = e.side
		for _, d in ipairs(SIDES) do
			local zw = e.z + d * (ELEV_GAP / 2 + 1)
			block(f, "ElevatorWellEndWall", s * HANGAR_X, s * HULL_OUT, 15, 48.5, zw - 1, zw + 1)
		end
		block(f, "ElevatorWellInboardWall", s * 45, s * HANGAR_X, 40.5, 48.5, e.z - 40, e.z + 40)
		block(f, "ElevatorPitSill", s * HANGAR_X, s * HULL_OUT, 15, 15.6, e.z - 38, e.z + 38)
		block(f, "ElevatorPitRiser", s * 46, s * HANGAR_X, 15, 17, e.z - 38, e.z + 38)

		-- The hangar opening behind the elevator: rounded corners and a
		-- heavy frame, as on the real ship.
		local half = ELEV_GAP / 2
		roundOpening(f, "HangarOpeningCorner", "Z", s * 45.5, 3, e.z - half, e.z + half, Y.main, 38, 6.5, 0)
		if CONFIG.build.hullDetail then
			local xf = s * 47.06
			local out = Vector3.new(s, 0, 0)
			for _, d in ipairs(SIDES) do
				decor(block(f, "HangarOpeningFrame", xf - 0.06, xf + 0.06, Y.main, 32, e.z + d * (half + 0.9) - 0.5, e.z + d * (half + 0.9) + 0.5, COLOR.hazeDark))
			end
			decor(block(f, "HangarOpeningFrame", xf - 0.06, xf + 0.06, 38.6, 39.6, e.z - half + 5, e.z + half - 5, COLOR.hazeDark))
			stencil(f, "HangarOpeningStencil", Vector3.new(s * 47.08, 44.5, e.z), out, 30, 2.6, { "ELEVATOR " .. e.id }, { transparent = true, textColor = COLOR.white, range = 500 })
		end
	end
end

-- =============================================================
-- MAIN DECK: PASSAGES BESIDE THE HANGAR, AND THE EXTRA DOORS
-- =============================================================

local function buildSidePassages(ctx)
	local f = ctx.folders.HangarDeck
	local floorTop, ceil = Y.main, 40.5

	for _, s in ipairs(SIDES) do
		local sideName = (s == 1) and "STBD" or "PORT"
		local position = (s == 1) and 5 or 6

		-- the stretches of passage between the elevator wells
		local segments = {}
		local start = -HANGAR_Z
		for _, e in ipairs(ELEVATORS) do
			if e.side == s then
				table.insert(segments, { start, e.z - 41 })
				start = e.z + 41
			end
		end
		table.insert(segments, { start, HANGAR_Z })
		table.sort(segments, function(p, q)
			return p[1] < q[1]
		end)

		local records = {}
		local count = 0
		for _, seg in ipairs(segments) do
			if seg[2] - seg[1] > 12 then
				count = count + 1
				local room = { sideName .. " HANGAR SIDE PASSAGE " .. count, "L", "" }
				local record = register(ctx, roomInfo("1", "MAIN DECK", room, seg[1] + 1, seg[2], position), Vector3.new(s * SIDE_PASSAGE_X, floorTop, (seg[1] + seg[2]) / 2 + 3))
				table.insert(records, { seg[1], seg[2], record })

				for z = seg[1] + 12, seg[2] - 6, 30 do
					local free = true
					for _, t in ipairs(TRUNKS) do
						if t.side == s and math.abs(z - t.z) < 10 then
							free = false
						end
					end
					if free then
						lamp(f, "PassageLight", Vector3.new(s * SIDE_PASSAGE_X, ceil - 0.2, z), 36, 0.9)
					end
				end

				-- pipes and cable trays high along the hull side
				if CONFIG.build.hullDetail then
					decor(cyl(f, "PassagePipe", Vector3.new(s * 53.6, floorTop + 9.2, seg[1] + 1), Vector3.new(s * 53.6, floorTop + 9.2, seg[2] - 1), 0.7, COLOR.red))
					decor(cyl(f, "PassagePipe", Vector3.new(s * 53.7, floorTop + 10.4, seg[1] + 1), Vector3.new(s * 53.7, floorTop + 10.4, seg[2] - 1), 0.5, COLOR.hazeDark))
					decor(block(f, "PassageCableTray", s * 47.1, s * 48.3, floorTop + 10, floorTop + 10.3, seg[1] + 1, seg[2] - 1, COLOR.hazeDark))
				end
			end
		end

		local function recordAt(z)
			for _, r in ipairs(records) do
				if z >= r[1] and z <= r[2] then
					return r[3]
				end
			end
			return records[1][3]
		end

		-- doors from the hangar
		for k, pd in ipairs(HANGAR_PASSAGE_DOORS[s]) do
			local z = pd[1]
			local narrow = pd[2] ~= nil
			-- a narrow door swings into the passage (it stands beside a hangar
			-- division door); the others swing into the hangar
			local n = Vector3.new(narrow and s or -s, 0, 0)
			roomDoor(ctx, f, {
				name = "Door_SidePassage" .. sideName .. k,
				pos = Vector3.new(s * 45.5, floorTop, z),
				normal = n,
				wallThickness = 3,
				width = pd[2],
				hingeSide = narrow and -s or 1,
				style = narrow and "dogged" or "quick",
			}, recordAt(z), { side = narrow and -1 or 1 })
			stencil(f, "PassageStencil", Vector3.new(s * 43.94, floorTop + 8.6, z), Vector3.new(-s, 0, 0), 6, 1, { sideName .. " SIDE PASSAGE" }, { band = COLOR.yellow })
		end

		-- doors at both ends of every ladder trunk
		for i, t in ipairs(TRUNKS) do
			if t.side == s then
				hingedDoor(ctx, {
					name = "Door_Trunk" .. i .. "_Forward",
					label = sideName .. " Side Passage",
					class = "Z",
					pos = Vector3.new(s * SIDE_PASSAGE_X, floorTop, t.z - 8),
					normal = Vector3.new(0, 0, -1),
					hingeSide = -s,
					openAngle = 90,
					style = "quick",
				})
				hingedDoor(ctx, {
					name = "Door_Trunk" .. i .. "_Aft",
					label = sideName .. " Side Passage",
					class = "Z",
					pos = Vector3.new(s * TRUNK_AFT_DOOR_X, floorTop, t.z + 8),
					normal = Vector3.new(0, 0, 1),
					hingeSide = -s, -- hinged inboard: the open leaf stands clear of the hull side
					openAngle = 90,
					width = 3,
					style = "dogged",
				})
			end
		end

		-- forward end: into the forecastle
		hingedDoor(ctx, {
			name = "Door_SidePassage" .. sideName .. "_Forecastle",
			label = "Forecastle",
			class = "Z",
			pos = Vector3.new(s * SIDE_PASSAGE_X, floorTop, -296.5),
			normal = Vector3.new(0, 0, -1),
			wallThickness = 3,
			hingeSide = -s,
			openAngle = 90,
			style = "quick",
		})

		-- fantail doors from the aft shops
		hingedDoor(ctx, {
			name = "Door_Fantail" .. sideName,
			label = "Fantail",
			class = "Z",
			pos = Vector3.new(s * 30, floorTop, 420),
			normal = Vector3.new(0, 0, 1),
			wallThickness = 1.5,
			hingeSide = s,
			style = "quick",
		})
	end

	-- port side passage aft end: into the jet engine shop
	hingedDoor(ctx, {
		name = "Door_SidePassagePORT_JetShop",
		label = "Jet Engine Shop",
		class = "Y",
		pos = Vector3.new(-SIDE_PASSAGE_X, floorTop, 296.5),
		normal = Vector3.new(0, 0, 1),
		wallThickness = 3,
		hingeSide = -1,
		openAngle = 90,
		style = "quick",
	})
end

-- =============================================================
-- STERN: FANTAIL, STERN DOCK
-- =============================================================

local function buildStern(ctx)
	local f = ctx.folders.Hull
	local h = ctx.folders.HangarDeck
	local zT = HULL_STERN_Z
	local deck = Y.main
	local lowY = 6

	-- balcony across the stern at fantail level
	local bz = zT + 6.5
	block(f, "SternBalcony", -40, 40, deck - 1, deck, zT, bz, COLOR.hazeDark, MAT.plate)
	local ladderX = { -18, 18 }
	railing(f, "SternBalconyRail", { Vector3.new(-39.7, deck, zT + 0.2), Vector3.new(-39.7, deck, bz - 0.3), Vector3.new(-19.8, deck, bz - 0.3) }, 3.5)
	railing(f, "SternBalconyRail", { Vector3.new(-16.2, deck, bz - 0.3), Vector3.new(16.2, deck, bz - 0.3) }, 3.5)
	railing(f, "SternBalconyRail", { Vector3.new(19.8, deck, bz - 0.3), Vector3.new(39.7, deck, bz - 0.3), Vector3.new(39.7, deck, zT + 0.2) }, 3.5)

	-- stern dock below it
	local dz = zT + 14
	block(f, "SternDock", -40, 40, lowY - 1, lowY, zT, dz, COLOR.hazeDark, MAT.plate)
	railing(f, "SternDockRail", {
		Vector3.new(-39.7, lowY, zT + 0.2),
		Vector3.new(-39.7, lowY, dz - 0.3),
		Vector3.new(39.7, lowY, dz - 0.3),
		Vector3.new(39.7, lowY, zT + 0.2),
	}, 3.5)
	for _, x in ipairs({ -36, -12, 12, 36 }) do
		prism(f, "SternDockBracket", Vector3.new(x, lowY - 1, zT), Vector3.new(0, 0, 12), Vector3.new(0, -8, 0), 1, COLOR.hazeDark)
	end
	for _, x in ipairs(ladderX) do
		cagedLadder(ctx, {
			name = "SternDockLadder" .. ((x < 0) and "Port" or "Starboard"),
			x = x,
			z = bz + 1.2,
			face = Vector3.new(0, 0, 1),
			yBottom = lowY,
			yTop = deck + 1,
		})
		bitts(f, Vector3.new(x * 1.7, lowY, dz - 3), Vector3.new(1, 0, 0))
	end

	-- the framework between the dock and the balcony
	local gz = bz - 0.4
	for x = -40, 40, 8 do
		decor(beam(f, "SternFrame", Vector3.new(x, lowY, gz), Vector3.new(x, deck - 1, gz), 0.5, 0.5, COLOR.haze))
		decor(beam(f, "SternFrame", Vector3.new(x, deck - 1, gz), Vector3.new(x, deck - 5, zT), 0.4, 0.4, COLOR.haze))
	end
	for _, y in ipairs({ lowY + 3, lowY + 6, lowY + 9 }) do
		decor(beam(f, "SternFrame", Vector3.new(-40, y, gz), Vector3.new(40, y, gz), 0.4, 0.4, COLOR.haze))
	end

	-- brackets under the round-down of the flight deck
	for _, x in ipairs({ -50, -30, -10, 10, 30, 50 }) do
		decor(prism(f, "RoundDownBracket", Vector3.new(x, 48.5, zT), Vector3.new(0, 0, 20), Vector3.new(0, -7.5, 0), 0.8, COLOR.hazeDark))
	end

	-- ensign staff, stern light, portholes, life rings
	decor(cyl(f, "EnsignStaff", Vector3.new(24, deck, bz - 0.6), Vector3.new(24, 50, bz - 0.6), 0.5, COLOR.yellow))
	if CONFIG.build.deckLights then
		glow(f, "SternLight", Vector3.new(0, 39, zT + 0.3), Vector3.new(1.2, 0.8, 0.5), COLOR.white)
	end
	for _, s in ipairs(SIDES) do
		for _, x in ipairs({ 41, 45.5, 50 }) do
			decor(block(f, "SternPort", s * x - 1, s * x + 1, 24, 26.6, zT, zT + 0.12, COLOR.black, MAT.smooth))
		end
		decor(cyl(f, "LifeRing", Vector3.new(s * 38.5, deck + 4, zT - 4.1), Vector3.new(s * 38.5, deck + 4, zT - 4.5), 2.4, COLOR.red))
	end

	-- ----- inside the fantail -----
	local ceil = 40.5
	lamp(h, "FantailLight", Vector3.new(0, ceil - 0.2, 440), 46, 1)

	-- jet engine test stand (engines are run up here, exhaust over the stern)
	block(h, "EngineTestStand", -20, -8, deck, deck + 1.2, 428, 445, COLOR.hazeDark, MAT.plate)
	for _, x in ipairs({ -18.6, -9.4 }) do
		for _, z in ipairs({ 430, 443 }) do
			decor(block(h, "EngineTestStandPost", x - 0.3, x + 0.3, deck + 1.2, deck + 5.6, z - 0.3, z + 0.3, COLOR.yellow))
		end
		decor(block(h, "EngineTestStandRail", x - 0.3, x + 0.3, deck + 5.6, deck + 6.2, 430, 443, COLOR.yellow))
	end
	decor(cyl(h, "TestEngine", Vector3.new(-14, deck + 3.8, 431), Vector3.new(-14, deck + 3.8, 442), 3.4, COLOR.haze))
	decor(cyl(h, "TestEngineNozzle", Vector3.new(-14, deck + 3.8, 442), Vector3.new(-14, deck + 3.8, 444), 2.8, COLOR.dark))
	decor(cyl(h, "TestEngineIntake", Vector3.new(-14, deck + 3.8, 430.4), Vector3.new(-14, deck + 3.8, 431), 3.7, COLOR.dark))
	stencil(h, "FantailStencil", Vector3.new(-14, deck + 9, 420.81), Vector3.new(0, 0, 1), 9, 1.6, { "JET ENGINE TEST AREA", "HEARING PROTECTION REQUIRED" }, { band = COLOR.red })

	-- mooring gear at the opening
	for _, s in ipairs(SIDES) do
		bitts(h, Vector3.new(s * 28, deck, 445), Vector3.new(1, 0, 0))
		cyl(h, "FantailCapstan", Vector3.new(s * 40, deck, 443), Vector3.new(s * 40, deck + 3, 443), 3.2, COLOR.hazeDark)
		decor(cyl(h, "FantailCapstanCap", Vector3.new(s * 40, deck + 3, 443), Vector3.new(s * 40, deck + 3.4, 443), 3.8, COLOR.dark))
		decor(cyl(h, "MooringLineReel", Vector3.new(s * 49.5, deck + 2.2, 446.6), Vector3.new(s * 54, deck + 2.2, 446.6), 3, COLOR.stencil))
		decor(block(h, "MooringLineReelStand", s * 49.3, s * 54.2, deck, deck + 0.5, 445.3, 447.9, COLOR.hazeDark))
	end

	-- equipment platform on the starboard side, with its ladder
	local py = deck + 11
	block(h, "FantailPlatform", 38, HULL_IN, py - 0.6, py, 421, 437, COLOR.hazeDark, MAT.plate)
	railing(h, "FantailPlatformRail", { Vector3.new(38.3, py, 421.2), Vector3.new(38.3, py, 436.7), Vector3.new(44.8, py, 436.7) }, 3.4)
	railing(h, "FantailPlatformRail", { Vector3.new(48.2, py, 436.7), Vector3.new(54.2, py, 436.7) }, 3.4)
	inclinedLadder(ctx, { name = "FantailPlatformLadder", x = 46.5, zFoot = 437 + ladderRun(11), yFoot = deck, yTop = py, dir = -1 })
	for _, x in ipairs({ 40, 46, 52 }) do
		decor(beam(h, "FantailPlatformPost", Vector3.new(x, deck, 436.7), Vector3.new(x, py - 0.6, 436.7), 0.5, 0.5, COLOR.hazeDark))
	end
	block(h, "FantailLocker", 49, 54, py, py + 5, 421.6, 424, COLOR.haze, MAT.paint)
	block(h, "FantailLocker", 40, 46, py, py + 4, 421.6, 424, COLOR.haze, MAT.paint)
	stencil(h, "FantailStencil", Vector3.new(43, py + 2.4, 424.06), Vector3.new(0, 0, 1), 4, 1, { "MOORING LINES" }, {})
end

-- =============================================================
-- CATWALKS AND LIFE RAFTS
-- =============================================================

local CATWALKS = {
	{ side = 1, x = 92, z0 = -220, z1 = -192 },
	{ side = 1, x = 92, z0 = -108, z1 = CATWALK_ACCESS[1].z - 3, sign = "CATWALK / 03 GALLERY" }, -- access landing between these two
	{ side = 1, x = 92, z0 = CATWALK_ACCESS[1].z + 3 + 5.5 / math.tan(math.rad(65)), z1 = -27, open0 = true },
	{ side = 1, x = 92, z0 = 57, z1 = 208 },
	{ side = 1, x = 92, z0 = 292, z1 = 330 },
	{ side = -1, x = 128, z0 = -223, z1 = 27 }, -- the landing lens platform stands between these two
	{ side = -1, x = 128, z0 = 55, z1 = 118 },
	{ side = -1, x = 92, z0 = 250, z1 = CATWALK_ACCESS[2].z - 3, sign = "CATWALK / 03 GALLERY" },
	{ side = -1, x = 92, z0 = CATWALK_ACCESS[2].z + 3 + 5.5 / math.tan(math.rad(65)), z1 = 330, open0 = true },
}

local function buildCatwalks(ctx)
	local f = ctx.folders.FlightDeck
	local width = 4.4
	local y = Y.flight - 4.5

	for i, c in ipairs(CATWALKS) do
		local s = c.side
		local xi, xo = c.x, c.x + width
		local name = "Catwalk" .. i

		block(f, name, s * xi, s * xo, y - 0.4, y, c.z0, c.z1, COLOR.hazeDark, MAT.plate)
		if not c.open0 then
			block(f, name .. "End", s * xi, s * xo, y - 0.4, y + 3.4, c.z0 - 0.3, c.z0, COLOR.hazeDark)
		end
		block(f, name .. "End", s * xi, s * xo, y - 0.4, y + 3.4, c.z1, c.z1 + 0.3, COLOR.hazeDark)

		-- steps up to the flight deck: aft end always, forward end on long ones
		local run = ladderRun(4.5)
		local xr = s * (xo - 0.2)
		local function steps(tag, zEnd, dir)
			-- dir = +1: the steps rise aft and land at zEnd (the aft end)
			local zTop = zEnd - dir * 3.2
			local zFoot = zTop - dir * run
			inclinedLadder(ctx, { name = name .. "Steps" .. tag, x = s * (xi + 1.7), zFoot = zFoot, yFoot = y, yTop = Y.flight, dir = dir, width = 3 })
			block(f, name .. "Landing", s * xi, s * xo, Y.flight - 0.4, Y.flight, math.min(zTop, zEnd), math.max(zTop, zEnd), COLOR.hazeDark, MAT.plate)
			railing(f, name .. "LandingRail", { Vector3.new(xr, Y.flight, zTop), Vector3.new(xr, Y.flight, zEnd - dir * 0.1) }, 3.4)
			-- sloping guard rail beside the steps, with an invisible screen
			decor(beam(f, name .. "StepRail", Vector3.new(xr, y + 3.6, zFoot), Vector3.new(xr, Y.flight + 3.4, zTop), 0.3, 0.3, COLOR.hazeDark))
			decor(beam(f, name .. "StepRail", Vector3.new(xr, y + 1.8, zFoot), Vector3.new(xr, Y.flight + 1.7, zTop), 0.2, 0.2, COLOR.hazeDark))
			local screen = block(f, name .. "StepGuard", xr - 0.2, xr + 0.2, y, Y.flight + 3.4, math.min(zFoot, zTop), math.max(zFoot, zTop), COLOR.hazeDark)
			screen.Transparency = 1
			screen.CastShadow = false
			-- painted on the flight deck beside the landing
			if CONFIG.build.signs then
				sign(f, "CatwalkDeckSign", Vector3.new(s * (xi - 4), Y.flight + 0.06, (zTop + zEnd) / 2), UP, Vector3.new(-s, 0, 0), 7, 1.6, (dir == 1 and c.sign) or "CATWALK", {
					transparent = true,
					textColor = COLOR.yellow,
					range = 120,
				})
			end
			return zFoot
		end

		local zB = steps("Aft", c.z1, 1)
		local zA = c.z0
		if c.z1 - c.z0 > 30 and not c.open0 then
			zA = steps("Forward", c.z0, -1)
		end
		railing(f, name .. "Rail", { Vector3.new(xr, y, zA), Vector3.new(xr, y, zB) }, 3.6)

		if CONFIG.build.hullDetail then
			-- brackets under the catwalk
			for z = c.z0 + 2, c.z1 - 2, 10 do
				decor(prism(f, name .. "Bracket", Vector3.new(s * xi, y - 0.4, z), Vector3.new(s * width, 0, 0), Vector3.new(0, -3.4, 0), 0.4, COLOR.hazeDark))
			end

			-- life raft canisters in racks outboard of the rail, three pairs per rack
			for z = c.z0 + 14, c.z1 - 14, 26 do
				decor(block(f, "LifeRaftRack", s * (xo - 0.1), s * (xo + 2.6), y - 3.3, y - 3, z - 8, z + 8, COLOR.hazeDark))
				for k = -1, 1 do
					local zc = z + k * 5.2
					decor(beam(f, "LifeRaftRack", Vector3.new(s * xo, y - 0.4, zc), Vector3.new(s * (xo + 2.6), y - 3.1, zc), 0.25, 0.25, COLOR.hazeDark))
					for _, dy in ipairs({ -1.9, 0.4 }) do
						decor(cyl(f, "LifeRaft", Vector3.new(s * (xo + 1.4), y + dy, zc - 2.2), Vector3.new(s * (xo + 1.4), y + dy, zc + 2.2), 2.1, COLOR.white, MAT.smooth))
					end
				end
			end
		end
	end
end

-- Landing and ladder between a sponson face door (gallery deck level) and
-- the catwalk above it.
local function buildCatwalkAccess(ctx)
	local f = ctx.folders.FlightDeck
	local g = Y.gallery
	local cat = Y.flight - 4.5
	local run = ladderRun(cat - g)

	for _, ca in ipairs(CATWALK_ACCESS) do
		local s = ca.side
		local xi, xo = SPONSON_X, SPONSON_X + 4.4
		local z0, zFoot = ca.z - 3, ca.z + 3
		local zTop = zFoot + run
		local xr = s * (xo - 0.2)

		block(f, "CatwalkAccessLanding", s * xi, s * xo, g - 0.4, g, z0, zTop, COLOR.hazeDark, MAT.plate)
		block(f, "CatwalkAccessEnd", s * xi, s * xo, g - 0.4, g + 3.6, z0 - 0.3, z0, COLOR.hazeDark)
		inclinedLadder(ctx, { name = "CatwalkAccessLadder" .. ca.name, x = s * (xi + 1.7), zFoot = zFoot, yFoot = g, yTop = cat, dir = 1, width = 3 })
		railing(f, "CatwalkAccessRail", { Vector3.new(xr, g, z0), Vector3.new(xr, g, zFoot) }, 3.6)
		decor(beam(f, "CatwalkAccessRail", Vector3.new(xr, g + 3.6, zFoot), Vector3.new(xr, cat + 3.6, zTop), 0.3, 0.3, COLOR.hazeDark))
		local screen = block(f, "CatwalkAccessGuard", xr - 0.2, xr + 0.2, g, cat + 3.6, z0, zTop, COLOR.hazeDark)
		screen.Transparency = 1
		screen.CastShadow = false
		for _, z in ipairs({ z0 + 1, zTop - 1 }) do
			decor(prism(f, "CatwalkAccessBracket", Vector3.new(s * xi, g - 0.4, z), Vector3.new(s * 4.4, 0, 0), Vector3.new(0, -3.4, 0), 0.4, COLOR.hazeDark))
		end
		stencil(f, "AccessStencil", Vector3.new(s * (SPONSON_X + 0.06), g + 4.6, ca.z - 4.4 + 8.6), Vector3.new(s, 0, 0), 3.4, 1.3, { "03 GALLERY DECK" }, { band = COLOR.green })
	end
end

-- =============================================================
-- HULL DETAIL: deck edge brackets, ports, seams
-- =============================================================

local function buildHullDetail(ctx)
	if not CONFIG.build.hullDetail then
		return
	end
	local f = ctx.folders.Hull

	-- brackets under the flight deck where it overhangs the bare hull
	local function bracket(s, xEdge, z)
		if xEdge - HULL_OUT < 2 then
			return
		end
		local reach = xEdge - HULL_OUT - 0.4
		decor(prism(f, "DeckEdgeBracket", Vector3.new(s * HULL_OUT, 48.5, z), Vector3.new(s * reach, 0, 0), Vector3.new(0, -math.min(11, reach * 0.55), 0), 0.6, COLOR.hazeDark))
	end
	for z = -258, -226, 8 do
		bracket(1, 62 + 30 * (z + 262) / 40, z) -- starboard bow flare
		bracket(-1, 62 + 66 * (z + 265) / 40, z) -- angled deck tip
	end
	for z = 338, 448, 10 do
		if z < 392 or z > 444 then
			for _, s in ipairs(SIDES) do
				bracket(s, 92 - 32 * (z - 330) / 145, z)
			end
		end
	end

	-- plating seams along the midbody
	for _, s in ipairs(SIDES) do
		for _, y in ipairs({ 8, 15 }) do
			decor(block(f, "HullSeam", s * HULL_OUT, s * (HULL_OUT + 0.12), y - 0.12, y + 0.12, -220, 340, COLOR.hazeDark))
		end
		-- overboard discharges just above the boot topping
		for z = -180, 320, 62 do
			decor(cyl(f, "OverboardDischarge", Vector3.new(s * (HULL_OUT - 0.2), 4.5, z), Vector3.new(s * (HULL_OUT + 0.5), 4.5, z), 1.3, COLOR.dark))
		end
		-- small ports in the bare hull sides near the stern
		for _, z in ipairs({ 338, 346, 362, 370, 378, 446 }) do
			decor(block(f, "HullPort", s * HULL_OUT, s * (HULL_OUT + 0.12), 23.6, 26, z - 1.1, z + 1.1, COLOR.black, MAT.smooth))
		end
	end
end

-- =============================================================
-- WEAPON PLATFORM ACCESS (from the gallery deck wing passages)
-- =============================================================

local function buildPlatformAccess(ctx)
	local f = ctx.folders.Weapons
	local top = Y.gallery
	local deckY = WEAPON_DECK_Y

	for _, d in ipairs(PLATFORM_DOORS) do
		local s = d.side
		local z0, z1 = d.z - 4.4, d.z + 2.5
		local xo = HULL_OUT + 6

		hingedDoor(ctx, {
			name = "Door_WeaponPlatform" .. d.name,
			label = "Weapon Platform",
			class = "Z",
			pos = Vector3.new(s * (HULL_OUT + HULL_IN) / 2, top, d.z),
			normal = Vector3.new(s, 0, 0),
			wallThickness = HULL_OUT - HULL_IN,
			hingeSide = s,
			openAngle = 90,
			height = 6,
			sill = DOOR_SILL,
			style = "quick",
		})
		stencil(f, "PlatformStencil", Vector3.new(s * (HULL_IN - 0.36), top + 4.6, d.z + 4.6), Vector3.new(-s, 0, 0), 4.4, 0.9, { "WEAPON PLATFORM", "AUTHORIZED PERSONNEL ONLY" }, { band = COLOR.red })

		-- landing outside the door
		block(f, "PlatformLanding", s * HULL_OUT, s * xo, top - 0.5, top, z0, z1, COLOR.hazeDark, MAT.plate)
		railing(f, "PlatformLandingRail", {
			Vector3.new(s * (HULL_OUT + 0.2), top, z0 + 0.2),
			Vector3.new(s * (xo - 0.2), top, z0 + 0.2),
			Vector3.new(s * (xo - 0.2), top, z1 - 0.2),
			Vector3.new(s * (HULL_OUT + 4.6), top, z1 - 0.2),
		}, 3.4)
		decor(prism(f, "PlatformLandingBracket", Vector3.new(s * HULL_OUT, top - 0.5, d.z - 0.5), Vector3.new(s * 6, 0, 0), Vector3.new(0, -4, 0), 0.5, COLOR.hazeDark))

		-- ladder down to the platform
		inclinedLadder(ctx, {
			name = "WeaponPlatformLadder" .. d.name,
			x = s * (HULL_OUT + 2.2),
			zFoot = z1 + ladderRun(top - deckY),
			yFoot = deckY,
			yTop = top,
			dir = -1,
		})
	end
end

-- =============================================================
-- COMPARTMENT DECKS (2nd, 3rd, 4th, gallery)
-- =============================================================
-- Layout of one deck, looking down (starboard half; port is mirrored):
--
--     frame bulkhead (watertight)        next frame bulkhead
--        |                                   |
--        |  cross      +---------------------+   hull
--        |  passage    |  outboard room      |
--        |  (athwart-  +---------------------+   X 28.5  longitudinal bulkhead
--        |  ships)     |  inboard room       |
--   -----+      +------+----------[door]-----+   X 4.5
--            centerline passageway
--
-- On the 2nd deck and the gallery deck a wing passageway also runs along the
-- hull (X 46.5 .. 54), joined to every cross passage, and the ladder trunks
-- land in it.

-- Frame number stenciled above a watertight door, on both faces.
local function frameStencils(parent, x, zs, wallThickness, floorTop, sill, clearHeight, top)
	local base = floorTop + sill + clearHeight + 0.45
	local height = math.min(0.7, top - base - 0.1)
	if height < 0.3 then
		return
	end
	for _, d in ipairs(SIDES) do
		stencil(
			parent,
			"FrameStencil",
			Vector3.new(x, base + height / 2, zs + d * (wallThickness / 2 + 0.06)),
			Vector3.new(0, 0, d),
			2.6,
			height,
			{ "FR " .. frameAt(zs) },
			{ transparent = true }
		)
	end
end

local function buildRoomDeck(ctx, d)
	local f = d.folder
	local key = d.key
	local floorTop, ceil = d.floorTop, d.ceil
	local clear = d.doorClear or 6.5
	local sill = d.sill or DOOR_SILL
	local wallColor = d.wallColor
	local first, last = STATIONS[1], STATIONS[#STATIONS]
	local sternEnd = HULL_STERN_Z - 4
	local wingDeck = d.wing == true
	local bayCount = #STATIONS - 1

	local function hullAt(z)
		return hullInner(floorTop, z)
	end

	local outerAt = d.outerAt or function(_, z)
		return hullAt(z)
	end
	local bulkheadOuterAt = d.bulkheadOuterAt or outerAt
	local topAt = d.topAt or function()
		return ceil
	end
	local linerAt = d.linerAt or function()
		return true
	end
	local wingAt = d.wingAt or function(_, z)
		return wingDeck and hullAt(z) >= MIN_WING_BEAM
	end

	-- what the outfit pass (pipes, overhead beams) needs to know about this deck
	ctx.deckInfo = ctx.deckInfo or {}
	local deckInfo = {
		key = key,
		label = d.label,
		folder = f,
		floorTop = floorTop,
		ceil = ceil,
		thickness = d.floorThickness or 1,
		holes = d.holes or {},
		outerAt = outerAt,
		topAt = topAt,
		wingAt = wingAt,
		bays = {},
	}
	ctx.deckInfo[key] = deckInfo

	local function info(room, zForward, zAft, position)
		return roomInfo(d.label, d.deckName, room, zForward, zAft, position)
	end

	-- doors through the hull side (d.hullDoors = { { side =, z = }, ... }):
	-- the liner is left out around them
	local function hullDoorAt(side, z)
		for _, hd in ipairs(d.hullDoors or {}) do
			if hd.side == side and math.abs(z - hd.z) < 2.4 then
				return true
			end
		end
		return false
	end
	local function linerCutsFor(side)
		local cuts = {}
		for _, c in ipairs(d.linerCuts and d.linerCuts[side] or {}) do
			table.insert(cuts, c)
		end
		for _, hd in ipairs(d.hullDoors or {}) do
			if hd.side == side then
				table.insert(cuts, hd.z - 2.4)
				table.insert(cuts, hd.z + 2.4)
			end
		end
		return cuts
	end

	-- ----- deck plating, bow to transom -----
	hullDeck(f, key .. "Deck", HULL_BOW_Z, sternEnd, floorTop, d.floorThickness, d.holes, d.floorColor, d.floorMaterial)

	-- ----- where the inboard doors go (clear of the ladders) -----
	local function clearOf(z)
		for _, k in ipairs(d.keepClear or {}) do
			if z + 3.2 > k[1] and z - 3.2 < k[2] then
				return false
			end
		end
		return true
	end

	local doorZ = {}
	for i = 1, bayCount do
		doorZ[i] = STATIONS[i] + 43.5
		for _, offset in ipairs({ 43.5, 60, 28, 52, 34, 68 }) do
			if clearOf(STATIONS[i] + offset) then
				doorZ[i] = STATIONS[i] + offset
				break
			end
		end
	end

	-- ----- centerline passageway bulkheads -----
	local crossMid = (CROSS_FWD + CROSS_AFT) / 2
	local crossWidth = CROSS_AFT - CROSS_FWD
	local archTop = math.min(ceil, floorTop + 7.6)

	for _, s in ipairs(SIDES) do
		local openings = {}
		for i = 1, bayCount do
			table.insert(openings, { a = STATIONS[i] + crossMid, w = crossWidth, y0 = floorTop, y1 = archTop })
			table.insert(openings, doorOpening(doorZ[i], floorTop, clear, sill))
		end
		wall(f, key .. "PassageBulkhead", "Z", s * PASS_X, first, last, floorTop, ceil, 1, openings, wallColor, MAT.paint)
	end

	-- ----- bays -----
	for i = 1, bayCount do
		local zs, zn = STATIONS[i], STATIONS[i + 1]
		local zCross = zs + crossMid
		local zWall = zs + ROOM_FWD - 0.5 -- aft bulkhead of the cross passage
		local zRoom0, zRoom1 = zs + ROOM_FWD, zn - 0.75
		local zMid = (zRoom0 + zRoom1) / 2
		local bay = d.rooms[i]

		for _, s in ipairs(SIDES) do
			local port = s == -1
			local tag = port and "P" or "S"
			local hullMin = math.min(hullAt(zWall), hullAt(zRoom1))
			local hasOutboard = hullMin >= MIN_OUTBOARD_BEAM
			local wingWall = wingDeck and hullMin >= MIN_WING_BEAM
			local roomOuter = wingWall and (WING_X - 0.5) or hullMin

			-- aft bulkhead of the cross passage, with the outboard room's door
			local xEnd = wingWall and (WING_X - 0.5) or hullAt(zWall)
			local xDoor = wingWall and 37.25 or (LONG_X + 0.5 + hullMin) / 2
			deckInfo.bays[i] = deckInfo.bays[i] or { zs = zs, zn = zn, sides = {} }
			deckInfo.bays[i].sides[s] = { wing = wingWall, xEnd = xEnd, xDoor = hasOutboard and xDoor or nil }
			local openings = nil
			if hasOutboard then
				openings = { doorOpening(s * xDoor, floorTop, clear, sill) }
			end
			wall(f, key .. "CrossBulkhead", "X", zWall, s * (PASS_X + 0.5), s * xEnd, floorTop, ceil, 1, openings, wallColor, MAT.paint)

			if hasOutboard then
				wall(f, key .. "LongitudinalBulkhead", "Z", s * LONG_X, zRoom0, zRoom1, floorTop, ceil, 1, nil, wallColor, MAT.paint)
			end
			-- the outboard room also opens on the wing passageway (second way out)
			local zWingDoor = zn - 7
			local wingDoor = wingWall
				and hasOutboard
				and wingAt(s, zWingDoor - 3)
				and wingAt(s, zWingDoor + 3)
				and topAt(s, zWingDoor) >= floorTop + sill + clear + 0.5
			if wingWall then
				local wingOpenings = nil
				if wingDoor then
					wingOpenings = { doorOpening(zWingDoor, floorTop, clear, sill) }
				end
				wall(f, key .. "WingBulkhead", "Z", s * WING_X, zs + CROSS_AFT, zn - 0.75, floorTop, ceil, 1, wingOpenings, wallColor, MAT.paint)
			end

			-- painted liner on the hull side
			sideLiner(f, key .. "Liner", s, zs + 0.75, zn - 0.75, floorTop, floorTop, function(z)
				if linerAt(s, z) and not hullDoorAt(s, z) then
					return topAt(s, z)
				end
				return nil
			end, wallColor, linerCutsFor(s))

			-- inboard compartment: door on the centerline passageway
			local inboardOuter = hasOutboard and (LONG_X - 0.5) or roomOuter
			local inboardX = s * (PASS_X + 0.5 + inboardOuter) / 2
			local inboard = register(ctx, info(bay[port and "p2" or "s1"], zRoom0, zn, port and 2 or 1), Vector3.new(inboardX, floorTop, zMid))
			ctx.rooms[inboard.name] = {
				use = inboard.use,
				deckKey = key,
				zWall = zWall,
				side = s,
				inner = PASS_X + 0.5,
				outer = inboardOuter,
				z0 = zRoom0,
				z1 = zRoom1,
				floor = floorTop,
				ceil = ceil,
				door = "passage",
				doorZ = doorZ[i],
			}
			roomDoor(ctx, f, {
				name = "Door_" .. key .. "_" .. i .. tag .. "_Inboard",
				pos = Vector3.new(s * PASS_X, floorTop, doorZ[i]),
				normal = Vector3.new(s, 0, 0),
				hingeSide = s,
				height = clear,
				sill = sill,
				style = "dogged",
			}, inboard)
			lamp(f, "RoomLight", Vector3.new(inboardX, ceil - 0.2, zMid), 44, 1)

			-- outboard compartment: door on the cross passage
			if hasOutboard then
				local outboardX = s * (LONG_X + 0.5 + roomOuter) / 2
				local outboard = register(ctx, info(bay[port and "p4" or "s3"], zRoom0, zn, port and 4 or 3), Vector3.new(outboardX, floorTop, zMid))
				ctx.rooms[outboard.name] = {
					use = outboard.use,
					deckKey = key,
					zWall = zWall,
					side = s,
					inner = LONG_X + 0.5,
					outer = roomOuter,
					z0 = zRoom0,
					z1 = zRoom1,
					floor = floorTop,
					ceil = ceil,
					door = "cross",
					doorX = xDoor,
				}
				roomDoor(ctx, f, {
					name = "Door_" .. key .. "_" .. i .. tag .. "_Outboard",
					pos = Vector3.new(s * xDoor, floorTop, zWall),
					normal = Vector3.new(0, 0, 1),
					hingeSide = s,
					height = clear,
					sill = sill,
					style = "dogged",
				}, outboard)
				lamp(f, "RoomLight", Vector3.new(outboardX, ceil - 0.2, zMid), 40, 1)

				if wingDoor then
					ctx.rooms[outboard.name].wingDoorZ = zWingDoor
					roomDoor(ctx, f, {
						name = "Door_" .. key .. "_" .. i .. tag .. "_Wing",
						pos = Vector3.new(s * WING_X, floorTop, zWingDoor),
						normal = Vector3.new(-s, 0, 0), -- swings into the room, clear of the passageway
						hingeSide = -s,
						openAngle = 90,
						height = clear,
						sill = sill,
						style = "dogged",
					}, outboard, { side = -1, along = Vector3.new(0, 0, -1) }) -- placard clear of the frame door's
				end
			else
				ctx.skippedRooms = ctx.skippedRooms + 1
			end

			-- cross passage and wing passage lights
			lamp(f, "PassageLight", Vector3.new(s * 25, ceil - 0.2, zCross), 24, 0.8, nil, "X")
			if wingWall then
				for _, offset in ipairs({ 0, -16, 16, -30, 30 }) do
					local zl = zMid + offset
					local free = wingAt(s, zl)
					for _, t in ipairs(TRUNKS) do
						if t.side == s and math.abs(zl - t.z) < 12 then
							free = false
						end
					end
					if free then
						lamp(f, "PassageLight", Vector3.new(s * 50.3, topAt(s, zl) - 0.2, zl), 22, 0.8)
						break
					end
				end
			end
		end
	end

	-- ----- frame (transverse watertight) bulkheads -----
	for i, zs in ipairs(STATIONS) do
		local interior = i > 1 and i < #STATIONS
		local ext = {}
		for _, s in ipairs(SIDES) do
			local outer = bulkheadOuterAt(s, zs)
			local top = topAt(s, zs)
			local wingDoor = interior and outer >= WING_DOOR_X + 3 and wingAt(s, zs - 4) and wingAt(s, zs + 4)
			ext[s] = {
				outer = outer,
				top = top,
				wingDoor = wingDoor,
				split = outer > WING_X + 0.05 and (wingDoor or top < ceil - 0.01),
			}
		end

		local halfP = ext[-1].split and WING_X or ext[-1].outer
		local halfS = ext[1].split and WING_X or ext[1].outer
		wall(f, key .. "FrameBulkhead", "X", zs, -halfP, halfS, floorTop, ceil, 1.5, { doorOpening(0, floorTop, clear, sill) }, wallColor, MAT.paint)

		for _, s in ipairs(SIDES) do
			local e = ext[s]
			if e.split then
				local wingClear = math.min(clear, e.top - floorTop - sill - 0.5)
				local openings = nil
				if e.wingDoor then
					openings = { doorOpening(s * WING_DOOR_X, floorTop, wingClear, sill) }
				end
				wall(f, key .. "FrameBulkhead", "X", zs, s * WING_X, s * e.outer, floorTop, e.top, 1.5, openings, wallColor, MAT.paint)

				if e.wingDoor then
					local wingName = (s == 1) and "STBD WING PASSAGEWAY" or "PORT WING PASSAGEWAY"
					local passage = info({ wingName, "L", "" }, zs, STATIONS[i + 1], (s == 1) and 5 or 6)

					-- bullseye on the wing bulkhead just forward of the door; where
					-- the bay forward has no wing passageway, beside the door
					local zPrev = STATIONS[i - 1]
					local prevWing = math.min(hullAt(zPrev + ROOM_FWD - 0.5), hullAt(zs - 0.75)) >= MIN_WING_BEAM
					local bullseye = {
						pos = Vector3.new(s * (WING_X + 0.56), floorTop + 4.3, zs - 3.4),
						normal = Vector3.new(s, 0, 0),
					}
					if not prevWing then
						bullseye = {
							pos = Vector3.new(s * (WING_DOOR_X - 4.4), floorTop + 4.3, zs - 0.81),
							normal = Vector3.new(0, 0, -1),
						}
					end
					roomDoor(ctx, f, {
						name = "Door_" .. key .. "_Wing" .. i .. ((s == 1) and "S" or "P"),
						label = wingName,
						pos = Vector3.new(s * WING_DOOR_X, floorTop, zs),
						normal = Vector3.new(0, 0, -1),
						wallThickness = 1.5,
						hingeSide = -s, -- hinged on the hull side
						openAngle = 90,
						height = wingClear,
						sill = sill,
						style = "quick",
					}, passage, bullseye)
					frameStencils(f, s * WING_DOOR_X, zs, 1.5, floorTop, sill, wingClear, e.top)
				end
			end
		end

		-- centerline watertight door (interior ones stand open, as at sea)
		local zAft = STATIONS[i + 1] or sternEnd
		local passage = info({ "PASSAGEWAY", "L", "" }, zs, zAft, 0)
		local spec = {
			name = "Door_" .. key .. "_Frame" .. i,
			label = "Frame " .. frameAt(zs),
			pos = Vector3.new(0, floorTop, zs),
			normal = Vector3.new(0, 0, -1),
			wallThickness = 1.5,
			hingeSide = 1,
			openAngle = 90,
			height = clear,
			sill = sill,
			open = interior,
			style = "quick",
		}
		if i < #STATIONS then
			-- bullseye on the forward wall of the cross passage
			roomDoor(ctx, f, spec, passage, {
				pos = Vector3.new(6.6, floorTop + 4.5, zs + 0.81),
				normal = Vector3.new(0, 0, 1),
			})
		else
			spec.class = "Z"
			hingedDoor(ctx, spec)
		end
		frameStencils(f, 0, zs, 1.5, floorTop, sill, clear, ceil)
	end

	-- ----- bow: two compartments forward of the first frame bulkhead -----
	local zTip = bowTipZ(floorTop, first)
	local halfBow = hullAt(BOW_BULKHEAD)

	for _, s in ipairs(SIDES) do
		sideLiner(f, key .. "Liner", s, zTip, first - 0.75, floorTop, floorTop, function()
			return ceil
		end, wallColor)
	end
	block(f, key .. "BowCap", -0.9, 0.9, floorTop, ceil, zTip - 0.4, zTip + 0.3, wallColor, MAT.paint)

	local splitBow = halfBow >= 7
	local bowAftFwd = splitBow and BOW_BULKHEAD or zTip
	local bowAft = register(ctx, info(d.bow.aft, bowAftFwd, first, 0), Vector3.new(0, floorTop, (bowAftFwd + first) / 2))
	placard(f, Vector3.new(-6.6, floorTop + 4.5, first + 0.81), Vector3.new(0, 0, 1), bowAft)
	lamp(f, "RoomLight", Vector3.new(0, ceil - 0.2, -340), 46, 1, nil, "X")

	if splitBow then
		wall(f, key .. "CollisionBulkhead", "X", BOW_BULKHEAD, -halfBow, halfBow, floorTop, ceil, 1.5, { doorOpening(0, floorTop, clear, sill) }, wallColor, MAT.paint)
		local bowFwd = register(ctx, info(d.bow.fwd, zTip, BOW_BULKHEAD, 0), Vector3.new(0, floorTop, (zTip + BOW_BULKHEAD) / 2))
		roomDoor(ctx, f, {
			name = "Door_" .. key .. "_Collision",
			pos = Vector3.new(0, floorTop, BOW_BULKHEAD),
			normal = Vector3.new(0, 0, -1),
			wallThickness = 1.5,
			height = clear,
			sill = sill,
			style = "quick",
		}, bowFwd)
		frameStencils(f, 0, BOW_BULKHEAD, 1.5, floorTop, sill, clear, ceil)
		lamp(f, "RoomLight", Vector3.new(0, ceil - 0.2, (zTip + BOW_BULKHEAD) / 2 + 8), 40, 1, nil, "X")
	else
		ctx.skippedRooms = ctx.skippedRooms + 1
	end

	-- ----- stern: one compartment aft of the last frame bulkhead -----
	local stern = register(ctx, info(d.stern, last, HULL_STERN_Z, 0), Vector3.new(0, floorTop, last + 14))
	placard(f, Vector3.new(PASS_X - 0.56, floorTop + 4.5, last - 3.4), Vector3.new(-1, 0, 0), stern)
	for _, s in ipairs(SIDES) do
		sideLiner(f, key .. "Liner", s, last + 0.75, sternEnd, floorTop, floorTop, function()
			return ceil
		end, wallColor)
		lamp(f, "RoomLight", Vector3.new(s * 24, ceil - 0.2, last + 14), 40, 1, nil, "X")
	end

	-- ----- centerline passageway lights -----
	for i = 1, bayCount do
		for _, offset in ipairs({ 24, 58 }) do
			lamp(f, "PassageLight", Vector3.new(0, ceil - 0.2, STATIONS[i] + offset), 22, 0.8)
		end
	end

	-- ----- wayfinding stencils -----
	if not CONFIG.build.signs then
		return
	end

	-- nearest ladder that goes "up" or "down"; side = nil for the centerline
	local function nearest(zFrom, field, side)
		local best, bestDistance = nil, math.huge
		for _, l in ipairs(d.ladders or {}) do
			if l[field] and (side == nil or l.side == side) then
				local distance = math.abs(l.z - zFrom)
				if distance < bestDistance then
					best, bestDistance = l, distance
				end
			end
		end
		return best
	end

	local function ladderLine(normal, zFrom, l, prefix)
		local text = prefix .. "  FR " .. frameAt(l.z)
		if l.side == 1 then
			text = text .. " STBD"
		elseif l.side == -1 then
			text = text .. " PORT"
		end
		if math.abs(l.z - zFrom) < 3 then
			return text .. "  (HERE)"
		end
		return arrowLine(normal, Vector3.new(0, 0, l.z - zFrom), text)
	end

	for i = 1, bayCount do
		local zs = STATIONS[i]

		-- centerline passageway, just aft of every cross passage
		local zSign = zs + CROSS_AFT + 3.7
		for _, s in ipairs(SIDES) do
			local normal = Vector3.new(-s, 0, 0)
			local lines = {
				d.deckName .. "   FR " .. frameAt(zs),
				foreAftLine(normal),
			}
			local up = nearest(zSign, "up")
			if up then
				table.insert(lines, ladderLine(normal, zSign, up, "UP: " .. up.up))
			end
			local down = nearest(zSign, "down")
			if down then
				table.insert(lines, ladderLine(normal, zSign, down, "DOWN: " .. down.down))
			end
			stencil(f, "Wayfinding", Vector3.new(s * (PASS_X - 0.56), floorTop + 5.1, zSign), normal, 6.4, 0.7 * #lines, lines, { band = d.floorColor })
		end

		-- wing passageway, facing the end of every cross passage
		local zc = zs + crossMid
		for _, s in ipairs(SIDES) do
			if wingAt(s, zc) and hullAt(zc) >= HULL_IN - 0.01 then
				local normal = Vector3.new(-s, 0, 0)
				local x = outerAt(s, zc) - (linerAt(s, zc) and 0.36 or 0.06)
				local lines = {
					d.deckName .. "   FR " .. frameAt(zs),
					foreAftLine(normal),
				}
				local trunk = nearest(zc, "trunk", s)
				if trunk then
					table.insert(lines, ladderLine(normal, zc, trunk, "LADDER TRUNK " .. trunk.trunk))
				end
				local height = 0.7 * #lines
				stencil(f, "Wayfinding", Vector3.new(s * x, floorTop + 3.4 + height / 2, zc), normal, 5.4, height, lines, { band = d.floorColor })
			end
		end
	end
end

-- =============================================================
-- LOWER DECKS: 2nd, 3rd, 4th deck and the hold
-- =============================================================
-- Room entries are { name, use letter, division }.
-- s1 = starboard inboard, s3 = starboard outboard,
-- p2 = port inboard,      p4 = port outboard.

local function buildLowerDecks(ctx)
	local holes2, holes3, holes4 = {}, {}, {}
	local clear2, clear3, clear4 = { { 381, 391 } }, {}, {}
	local ladders2, ladders3, ladders4 = {}, {}, {}
	local run = ladderRun(10) -- these decks are 10 studs apart

	-- Inclined ladders in the centerline passageway, both rising forward:
	--   2nd <-> 3rd deck on the starboard half of the passage,
	--   3rd <-> 4th deck on the port half, a little further aft.
	for _, z in ipairs(LADDER_STATIONS) do
		local top23 = inclinedLadder(ctx, {
			name = "LadderDeck2To3",
			x = 2,
			zFoot = z + run / 2,
			yFoot = Y.d3,
			yTop = Y.d2,
			dir = -1,
		})
		local hole23 = { x0 = 0, x1 = 4, z0 = top23, z1 = z + run / 2 - 0.93 }
		table.insert(holes2, hole23)
		hatchCoaming(ctx.folders.SecondDeck, hole23.x0, hole23.x1, hole23.z0, hole23.z1, Y.d2)
		hatchRail(ctx.folders.SecondDeck, "LadderHatchRail", hole23.x0, hole23.x1, hole23.z0, hole23.z1, Y.d2, { "x0", "z1" })

		local foot34 = z + 10 + run
		local top34 = inclinedLadder(ctx, {
			name = "LadderDeck3To4",
			x = -2,
			zFoot = foot34,
			yFoot = Y.d4,
			yTop = Y.d3,
			dir = -1,
		})
		local hole34 = { x0 = -4, x1 = 0, z0 = top34, z1 = foot34 - 0.93 }
		table.insert(holes3, hole34)
		hatchCoaming(ctx.folders.ThirdDeck, hole34.x0, hole34.x1, hole34.z0, hole34.z1, Y.d3)
		hatchRail(ctx.folders.ThirdDeck, "LadderHatchRail", hole34.x0, hole34.x1, hole34.z0, hole34.z1, Y.d3, { "x1", "z1" })

		table.insert(clear2, { top23 - 2.7, hole23.z1 + 0.6 })
		table.insert(clear3, { z + run / 2 - 0.8, hole34.z1 + 0.8 })
		table.insert(clear4, { foot34 - 1.2, foot34 + 2.8 })

		table.insert(ladders2, { z = top23, down = "3RD DECK" })
		table.insert(ladders3, { z = z + run / 2, up = "2ND DECK" })
		table.insert(ladders3, { z = top34, down = "4TH DECK" })
		table.insert(ladders4, { z = foot34, up = "3RD DECK" })
	end

	local aftFoot = 382.5 + ladderRun(Y.main - Y.d2)
	table.insert(ladders2, { z = aftFoot, up = "MAIN DECK AFT" })
	for i, t in ipairs(TRUNKS) do
		table.insert(ladders2, { z = t.z + 2 + ladderRun(Y.main - Y.d2), side = t.side, up = "HANGAR BAY", trunk = i })
	end

	-- Vertical caged ladders from the 4th deck down into each hold space.
	local holdBays = #STATIONS - 2 -- the hold stops at Z 340
	for i = 1, holdBays do
		local zs = STATIONS[i]
		table.insert(holes4, { x0 = 0, x1 = 4, z0 = zs + 17.5, z1 = zs + 22.5 })
		cagedLadder(ctx, {
			name = "LadderDeck4ToHold",
			x = 2,
			z = zs + 21.5,
			face = Vector3.new(0, 0, -1),
			yBottom = Y.hold,
			yTop = Y.d4 + 3.5,
			cageFrom = Y.hold + 7,
			cageTo = Y.d4 - 1.2,
		})
		hatchCoaming(ctx.folders.FourthDeck, 0, 4, zs + 17.5, zs + 22.5, Y.d4)
		hatchRail(ctx.folders.FourthDeck, "LadderHatchRail", 0, 4, zs + 17.5, zs + 22.5, Y.d4, { "x0", "z1" })
		table.insert(clear4, { zs + 16.5, zs + 23.5 })
		table.insert(ladders4, { z = zs + 20, down = "HOLD" })
	end

	-- ----- 2nd deck: mess decks, galleys, medical, ship's services -----
	buildRoomDeck(ctx, {
		key = "Deck2",
		label = "2",
		deckName = "2ND DECK",
		folder = ctx.folders.SecondDeck,
		floorTop = Y.d2,
		ceil = 17,
		floorThickness = 1,
		floorColor = COLOR.livingDeck,
		floorMaterial = MAT.smooth,
		wallColor = COLOR.paintDeck2,
		wing = true,
		holes = holes2,
		keepClear = clear2,
		ladders = ladders2,
		-- under the elevator pits the overhead is lower
		topAt = function(side, z)
			if inElevatorGap(side, z, 40) then
				return 15
			end
			return 17
		end,
		linerCuts = { [-1] = elevatorCuts(-1), [1] = elevatorCuts(1) },
		bow = {
			aft = { "ANCHOR WINDLASS ROOM", "E", "A" },
			fwd = { "BOATSWAIN'S LOCKER", "A", "1ST" },
		},
		stern = { "TORPEDO DECOY (NIXIE) ROOM", "Q", "OT" },
		rooms = {
			{
				s1 = { "CPO MESS", "L", "S-2" },
				s3 = { "CPO GALLEY", "Q", "S-2" },
				p2 = { "WARDROOM 3", "L", "S-5" },
				p4 = { "WARDROOM PANTRY", "Q", "S-5" },
			},
			{
				s1 = { "FWD MESS DECK", "L", "S-2" },
				s3 = { "FWD SCULLERY", "Q", "S-2" },
				p2 = { "FWD GALLEY", "Q", "S-2" },
				p4 = { "BAKE SHOP", "Q", "S-2" },
			},
			{
				s1 = { "SICK BAY WARD", "L", "H" },
				s3 = { "MEDICAL OPERATING ROOM", "L", "H" },
				p2 = { "MEDICAL TREATMENT ROOM", "L", "H" },
				p4 = { "X-RAY ROOM", "L", "H" },
			},
			{
				s1 = { "DENTAL CLINIC", "L", "D" },
				s3 = { "PHARMACY & MEDICAL LAB", "L", "H" },
				p2 = { "DAMAGE CONTROL CENTRAL", "C", "DC" },
				p4 = { "REPAIR LOCKER 2", "A", "R" },
			},
			{
				s1 = { "SHIP'S STORE", "Q", "S-3" },
				s3 = { "POST OFFICE", "Q", "S-11" },
				p2 = { "PERSONNEL OFFICE", "Q", "X-1" },
				p4 = { "DISBURSING OFFICE", "Q", "S-4" },
			},
			{
				s1 = { "CHAPEL", "L", "CRMD" },
				s3 = { "CREW LIBRARY", "L", "CRMD" },
				p2 = { "MASTER-AT-ARMS OFFICE", "Q", "MAA" },
				p4 = { "BRIG", "L", "MAA" },
			},
			{
				s1 = { "AFT MESS DECK", "L", "S-2" },
				s3 = { "AFT SCULLERY", "Q", "S-2" },
				p2 = { "AFT GALLEY", "Q", "S-2" },
				p4 = { "VEGETABLE PREP ROOM", "Q", "S-2" },
			},
			{
				s1 = { "FIRST CLASS MESS", "L", "S-2" },
				s3 = { "BARBER SHOP", "Q", "S-3" },
				p2 = { "SHIP'S LAUNDRY", "Q", "S-3" },
				p4 = { "TAILOR & DRY CLEANING", "Q", "S-3" },
			},
			{
				s1 = { "REPAIR LOCKER 5", "A", "R" },
				s3 = { "AFT CREW BERTHING", "L", "1ST" },
				p2 = { "ARMORY", "M", "G-2" },
				p4 = { "SECURITY FORCE BERTHING", "L", "MAA" },
			},
		},
	})

	-- where the ladder trunks land in the 2nd deck wing passageways
	for i, t in ipairs(TRUNKS) do
		local s = t.side
		local zl = t.z + 6
		local inward = Vector3.new(-s, 0, 0)
		stencil(ctx.folders.SecondDeck, "TrunkStencil", Vector3.new(s * (hullInner(Y.d2, zl + 5) - 0.42), Y.d2 + 5, zl + 5), inward, 5.2, 2.1, {
			"LADDER TRUNK " .. i,
			arrowLine(inward, Vector3.new(0, 0, -1), "UP: HANGAR BAY"),
			"THEN 03 LEVEL",
		}, { band = COLOR.yellow })
	end
	stencil(ctx.folders.SecondDeck, "LadderStencil", Vector3.new(-(PASS_X - 0.56), Y.d2 + 5, aftFoot + 4.5), Vector3.new(1, 0, 0), 5.2, 1.4, {
		arrowLine(Vector3.new(1, 0, 0), Vector3.new(0, 0, -1), "UP: MAIN DECK AFT"),
		"HANGAR BAY 3 / FANTAIL",
	}, { band = COLOR.yellow })

	-- ----- 3rd deck: berthing, offices, crew services -----
	buildRoomDeck(ctx, {
		key = "Deck3",
		label = "3",
		deckName = "3RD DECK",
		folder = ctx.folders.ThirdDeck,
		floorTop = Y.d3,
		ceil = 7,
		floorThickness = 1,
		floorColor = COLOR.interiorDeck,
		floorMaterial = MAT.smooth,
		wallColor = COLOR.paintDeck3,
		wing = true,
		holes = holes3,
		keepClear = clear3,
		ladders = ladders3,
		bow = {
			aft = { "PAINT LOCKER", "A", "1ST" },
			fwd = { "FOREPEAK STORES", "A", "1ST" },
		},
		stern = { "AFT LINE LOCKER", "A", "3RD" },
		rooms = {
			{
				s1 = { "FWD CREW BERTHING 1", "L", "1ST" },
				s3 = { "FWD CREW HEAD & SHOWERS", "L", "1ST" },
				p2 = { "FWD CREW BERTHING 2", "L", "2ND" },
				p4 = { "LINEN LOCKER", "A", "S-3" },
			},
			{
				s1 = { "CPO BERTHING", "L", "CPO" },
				s3 = { "CPO HEAD & SHOWERS", "L", "CPO" },
				p2 = { "CPO LOUNGE", "L", "CPO" },
				p4 = { "REPAIR LOCKER 1", "A", "R" },
			},
			{
				s1 = { "JUNIOR OFFICER STATEROOMS", "L", "WR" },
				s3 = { "JO BUNKROOM", "L", "WR" },
				p2 = { "AIR WING BERTHING 1", "L", "CVW" },
				p4 = { "AIR WING HEAD 1", "L", "CVW" },
			},
			{
				s1 = { "REACTOR DEPARTMENT OFFICE", "Q", "RX" },
				s3 = { "RADIOLOGICAL CONTROL OFFICE", "Q", "RL" },
				p2 = { "ENGINEERING LOG ROOM", "Q", "E" },
				p4 = { "DOSIMETRY LAB", "Q", "RL" },
			},
			{
				s1 = { "CREW BERTHING 3", "L", "E" },
				s3 = { "CREW HEAD 3", "L", "E" },
				p2 = { "CREW BERTHING 4", "L", "RM" },
				p4 = { "REPAIR LOCKER 3", "A", "R" },
			},
			{
				s1 = { "SHIP'S GYM", "L", "MWR" },
				s3 = { "CREW LOUNGE", "L", "MWR" },
				p2 = { "TRAINING CLASSROOM", "Q", "TRNG" },
				p4 = { "SITE TV STUDIO", "Q", "PAO" },
			},
			{
				s1 = { "AIR WING BERTHING 2", "L", "CVW" },
				s3 = { "AIR WING HEAD 2", "L", "CVW" },
				p2 = { "AIR WING BERTHING 3", "L", "CVW" },
				p4 = { "FLIGHT GEAR LOCKER", "A", "CVW" },
			},
			{
				s1 = { "CREW BERTHING 5", "L", "V-1" },
				s3 = { "CREW HEAD 5", "L", "V-1" },
				p2 = { "CREW BERTHING 6", "L", "V-2" },
				p4 = { "REPAIR LOCKER 4", "A", "R" },
			},
			{
				s1 = { "SUPPLY OFFICE", "Q", "S-1" },
				s3 = { "HAZMAT ISSUE CENTER", "A", "S-9" },
				p2 = { "AFT CREW BERTHING 7", "L", "S-2" },
				p4 = { "AFT CREW HEAD", "L", "S-2" },
			},
		},
	})

	-- ----- 4th deck: magazines, stores, engineering control -----
	buildRoomDeck(ctx, {
		key = "Deck4",
		label = "4",
		deckName = "4TH DECK",
		folder = ctx.folders.FourthDeck,
		floorTop = Y.d4,
		ceil = -3,
		floorThickness = 1,
		floorColor = COLOR.machineryDeck,
		floorMaterial = MAT.plate,
		wallColor = COLOR.paintDeck4,
		wing = true,
		holes = holes4,
		keepClear = clear4,
		ladders = ladders4,
		bow = {
			aft = { "CHAIN LOCKER", "A", "1ST" },
			fwd = { "FOREPEAK VOID", "A", "R" },
		},
		stern = { "STEERING GEAR ROOM", "E", "A" },
		rooms = {
			{
				s1 = { "FWD BOMB MAGAZINE", "M", "G-1" },
				s3 = { "BOMB ASSEMBLY AREA", "M", "G-1" },
				p2 = { "FWD MISSILE MAGAZINE", "M", "G-1" },
				p4 = { "WEAPONS ELEVATOR MACHINERY", "E", "G-4" },
			},
			{
				s1 = { "DRY PROVISIONS STOREROOM", "A", "S-2" },
				s3 = { "FREEZER BOX", "A", "S-2" },
				p2 = { "CHILL BOX", "A", "S-2" },
				p4 = { "FWD AVIATION FUEL PUMP ROOM", "E", "V-4" },
			},
			{
				s1 = { "NO. 1 REACTOR CONTROL ROOM", "C", "RC" },
				s3 = { "NO. 1 REACTOR AUXILIARY ROOM", "E", "RM" },
				p2 = { "NUCLEONICS LAB", "Q", "RL" },
				p4 = { "NO. 1 SWITCHGEAR ROOM", "E", "RE" },
			},
			{
				s1 = { "NO. 1 MAIN ENGINE CONTROL", "C", "M" },
				s3 = { "NO. 1 TURBINE GENERATOR ROOM", "E", "E" },
				p2 = { "CENTRAL CONTROL STATION", "C", "E" },
				p4 = { "NO. 1 DISTILLING PLANT", "E", "A" },
			},
			{
				s1 = { "NO. 2 REACTOR CONTROL ROOM", "C", "RC" },
				s3 = { "NO. 2 REACTOR AUXILIARY ROOM", "E", "RM" },
				p2 = { "REACTOR CHEMISTRY LAB", "Q", "RL" },
				p4 = { "NO. 2 SWITCHGEAR ROOM", "E", "RE" },
			},
			{
				s1 = { "NO. 2 MAIN ENGINE CONTROL", "C", "M" },
				s3 = { "NO. 2 TURBINE GENERATOR ROOM", "E", "E" },
				p2 = { "LOAD CENTER SWITCHBOARD", "E", "E" },
				p4 = { "NO. 2 DISTILLING PLANT", "E", "A" },
			},
			{
				s1 = { "MACHINE SHOP", "Q", "R" },
				s3 = { "PIPE & WELDING SHOP", "Q", "R" },
				p2 = { "ELECTRICAL REPAIR SHOP", "Q", "E" },
				p4 = { "EMERGENCY DIESEL GENERATOR ROOM", "E", "A" },
			},
			{
				s1 = { "AFT BOMB MAGAZINE", "M", "G-1" },
				s3 = { "AFT AVIATION FUEL PUMP ROOM", "E", "V-4" },
				p2 = { "AFT MISSILE MAGAZINE", "M", "G-1" },
				p4 = { "20MM AMMUNITION MAGAZINE", "M", "G-2" },
			},
			{
				s1 = { "STBD SHAFT ALLEY", "E", "M" },
				s3 = { "AIR CONDITIONING MACHINERY ROOM", "E", "A" },
				p2 = { "PORT SHAFT ALLEY", "E", "M" },
				p4 = { "AFT FIRE PUMP ROOM", "E", "R" },
			},
		},
	})

	-- ----- hold: full-width machinery spaces -----
	-- No doors through these bulkheads (as on the real ship); each space has
	-- its own ladder down from the 4th deck.
	local f = ctx.folders.Hold
	local holdTop = -13
	local holdRooms = {
		{ "FWD MAGAZINE", "M", "G-1" },
		{ "AUX MACHINERY ROOM 1", "E", "A" },
		{ "NO. 1 REACTOR ROOM", "E", "RM" },
		{ "NO. 1 MAIN MACHINERY ROOM", "E", "M" },
		{ "NO. 2 REACTOR ROOM", "E", "RM" },
		{ "NO. 2 MAIN MACHINERY ROOM", "E", "M" },
		{ "AUX MACHINERY ROOM 2", "E", "A" },
		{ "AFT MAGAZINE", "M", "G-1" },
	}

	-- the walls stand where the hull is narrowest above the turn of the bilge
	local HOLD_DOOR_X = -14
	local function holdHalf(z)
		return hullInner(-26, z)
	end

	-- inner bottom forward of the keel block
	hullDeck(f, "HoldDeck", STATIONS[1], KEEL_Z0, Y.hold, 1, nil, COLOR.antifoul, MAT.steel)

	for i = 1, holdBays + 1 do
		local zs = STATIONS[i]
		local half = holdHalf(zs)
		-- watertight door between neighbouring machinery spaces (kept closed)
		local openings = nil
		if i > 1 and i <= holdBays then
			openings = { doorOpening(HOLD_DOOR_X, Y.hold, 6.5) }
		end
		wall(f, "HoldBulkhead", "X", zs, -half, half, Y.hold, holdTop, 1.5, openings, COLOR.paintHold, MAT.paint)
		if openings then
			hingedDoor(ctx, {
				name = "Door_Hold_Frame" .. i,
				label = "Frame " .. frameAt(zs),
				class = "Z",
				pos = Vector3.new(HOLD_DOOR_X, Y.hold, zs),
				normal = Vector3.new(0, 0, -1),
				wallThickness = 1.5,
				style = "quick",
			})
			for _, dz in ipairs(SIDES) do
				stencil(f, "FrameStencil", Vector3.new(HOLD_DOOR_X, Y.hold + 8.1, zs + dz * 0.81), Vector3.new(0, 0, dz), 2.6, 0.7, { "FR " .. frameAt(zs) }, { transparent = true })
			end
		end
	end

	for i, room in ipairs(holdRooms) do
		local zf, za = STATIONS[i], STATIONS[i + 1]
		local zc = (zf + za) / 2
		local record = register(ctx, roomInfo("5", "HOLD", room, zf, za, 0), Vector3.new(0, Y.hold, zc))

		for _, s in ipairs(SIDES) do
			sideLiner(f, "HoldLiner", s, zf + 0.75, za - 0.75, -26, Y.hold, function()
				return holdTop
			end, COLOR.paintHold)
			lamp(f, "RoomLight", Vector3.new(s * 27, holdTop - 0.2, zc), 54, 1.2)
		end

		-- big name on the forward bulkhead, bullseye beside the ladder
		sign(f, "RoomSign", Vector3.new(0, -19, zf + 0.81), Vector3.new(0, 0, 1), UP, 34, 2.4, record.number .. "  " .. room[1], { range = 200 })
		placard(f, Vector3.new(8, Y.hold + 4.5, zf + 0.81), Vector3.new(0, 0, 1), record)
		stencil(f, "LadderStencil", Vector3.new(-8.5, Y.hold + 4.6, zf + 0.81), Vector3.new(0, 0, 1), 5.2, 1.4, {
			"HOLD   FR " .. frameAt(zf),
			arrowLine(Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), "UP: 4TH DECK"),
		}, { band = COLOR.yellow })
	end
end

-- =============================================================
-- GALLERY DECK (03 LEVEL)
-- =============================================================

local function buildGalleryDeck(ctx)
	local f = ctx.folders.GalleryDeck
	local floorTop, ceil = Y.gallery, 48.5
	local clear, sill = 6, DOOR_SILL -- low overhead: shorter doors, lower sills

	-- aft passage ladder from the hangar deck (built with the hangar deck)
	local aftTop = 340 - ladderRun(floorTop - Y.main)
	local aftHole = { x0 = 0, x1 = 4, z0 = aftTop, z1 = 340 - (floorTop - 1 - Y.main - 5.5) / LADDER_TAN + 0.7 }
	local holes = { aftHole }
	hatchCoaming(f, aftHole.x0, aftHole.x1, aftHole.z0, aftHole.z1, floorTop)
	hatchRail(f, "LadderHatchRail", aftHole.x0, aftHole.x1, aftHole.z0, aftHole.z1, floorTop, { "x0", "z1" })

	for _, e in ipairs(ELEVATORS) do
		table.insert(holes, { x0 = e.side * HANGAR_X, x1 = e.side * 60, z0 = e.z - 40, z1 = e.z + 40 })
	end

	local ladders = {
		{ z = aftTop, down = "MAIN DECK AFT" },
		{ z = 155.3, side = 1, up = "FLIGHT DECK (ISLAND)" },
	}
	for i, t in ipairs(TRUNKS) do
		-- The up ladder from the hangar deck arrives here rising aft. The
		-- opening leaves a ledge inboard so the wing passageway stays walkable.
		local s = t.side
		local top = t.z - 5 + ladderRun(floorTop - Y.main)
		local xa, xb = math.min(s * 50.5, s * 54.5), math.max(s * 50.5, s * 54.5)
		table.insert(holes, { x0 = xa, x1 = xb, z0 = t.z + 1.5, z1 = top })
		hatchCoaming(f, xa, xb, t.z + 1.5, top, floorTop)
		hatchRail(f, "LadderHatchRail", xa, xb, t.z + 1.5, top, floorTop, { (s == 1) and "x0" or "x1", "z0" })
		table.insert(ladders, { z = top, side = s, down = "HANGAR BAY", trunk = i })
	end

	-- the island sponson: the deck carries on outboard of the hull side
	local function sponson(side, z)
		return side == 1 and z > 55 and z < 210
	end

	local starboardCuts = elevatorCuts(1)
	table.insert(starboardCuts, 55)
	table.insert(starboardCuts, 210)

	buildRoomDeck(ctx, {
		key = "Gallery",
		label = "03",
		deckName = "03 GALLERY",
		folder = f,
		floorTop = floorTop,
		ceil = ceil,
		doorClear = clear,
		sill = sill,
		floorThickness = 1,
		floorColor = COLOR.interiorDeck,
		floorMaterial = MAT.smooth,
		wallColor = COLOR.paintGallery,
		wing = true,
		hullDoors = GALLERY_HULL_DOORS,
		holes = holes,
		keepClear = { { aftTop - 2.7, aftHole.z1 + 0.6 } },
		ladders = ladders,
		outerAt = function(side, z)
			if inElevatorGap(side, z, 40) then
				return 45 -- elevator well
			end
			if sponson(side, z) then
				return 55 -- sponson bulkhead
			end
			return hullInner(floorTop, z)
		end,
		bulkheadOuterAt = function(side, z)
			if inElevatorGap(side, z, 40) then
				return 45
			end
			if sponson(side, z) then
				return 90
			end
			return hullInner(floorTop, z)
		end,
		wingAt = function(side, z)
			return hullInner(floorTop, z) >= MIN_WING_BEAM and not inElevatorGap(side, z, 40)
		end,
		linerAt = function(side, z)
			return not inElevatorGap(side, z, 40) and not sponson(side, z)
		end,
		linerCuts = { [-1] = elevatorCuts(-1), [1] = starboardCuts },
		bow = {
			aft = { "FWD OFFICER STATEROOMS", "L", "WR" },
			fwd = { "BOW LOOKOUT STATION", "C", "NAV" },
		},
		stern = { "LSO & AFT LOOKOUT STATION", "C", "V-2" },
		rooms = {
			{
				s1 = { "CATAPULT 1 MACHINERY ROOM", "Q", "V-2" },
				s3 = { "BOW CATAPULT CONTROL STATION", "C", "V-2" },
				p2 = { "CATAPULT 2 MACHINERY ROOM", "Q", "V-2" },
				p4 = { "V-2 DIVISION OFFICE", "Q", "V-2" },
			},
			{
				s1 = { "FLAG CABIN", "L", "FLAG" },
				s3 = { "FLAG MESS", "L", "FLAG" },
				p2 = { "CATAPULT 3 MACHINERY ROOM", "Q", "V-2" },
				p4 = { "CATAPULT 4 MACHINERY ROOM", "Q", "V-2" },
			},
			{
				s1 = { "READY ROOM 1", "L", "CVW" },
				s3 = { "READY ROOM 2", "L", "CVW" },
				p2 = { "WARDROOM 1", "L", "S-5" },
				p4 = { "WAIST CATAPULT CONTROL STATION", "C", "V-2" },
			},
			{
				s1 = { "COMBAT DIRECTION CENTER (CDC)", "C", "OI" },
				s3 = { "TACTICAL FLAG COMMAND CENTER (TFCC)", "C", "OI" },
				p2 = { "CARRIER INTELLIGENCE CENTER (CVIC)", "C", "OZ" },
				p4 = { "SUPPLEMENTARY PLOT (SUPPLOT)", "C", "OZ" },
			},
			{
				s1 = { "FLAG PLOT (TFCC)", "C", "FLAG" },
				s3 = { "STRIKE OPERATIONS", "C", "OPS" },
				p2 = { "AIR TRAFFIC CONTROL CENTER (CATCC)", "C", "OC" },
				p4 = { "AIR OPERATIONS", "C", "OC" },
			},
			{
				s1 = { "MAIN COMMUNICATIONS", "C", "CR" },
				s3 = { "MESSAGE CENTER", "C", "CR" },
				p2 = { "READY ROOM 3", "L", "CVW" },
				p4 = { "READY ROOM 4", "L", "CVW" },
			},
			{
				s1 = { "COMMANDING OFFICER'S CABIN", "L", "CO" },
				s3 = { "EXECUTIVE OFFICER'S CABIN", "L", "XO" },
				p2 = { "AIR WING COMMANDER'S OFFICE", "Q", "CVW" },
				p4 = { "SQUADRON MAINTENANCE CONTROL", "Q", "CVW" },
			},
			{
				s1 = { "ARRESTING GEAR MACHINERY ROOM 1", "Q", "V-2" },
				s3 = { "READY ROOM 5", "L", "CVW" },
				p2 = { "ARRESTING GEAR MACHINERY ROOM 2", "Q", "V-2" },
				p4 = { "READY ROOM 6", "L", "CVW" },
			},
			{
				s1 = { "AVIONICS SHOP", "Q", "IM-3" },
				s3 = { "PARALOFT", "Q", "IM-2" },
				p2 = { "PLAT / ILARTS CONTROL ROOM", "C", "V-2" },
				p4 = { "BARRICADE STOWAGE", "A", "V-2" },
			},
		},
	})

	-- ----- island sponson compartments (starboard, outboard of the wing passage) -----
	local zS0, zS1 = 56, 209
	local sponsonRooms = {
		{ room = { "CRASH & SALVAGE LOCKER", "A", "V-1" }, z0 = zS0, z1 = 99.25, door = 78 },
		{ room = { "ISLAND LADDER TRUNK", "T", "R" }, z0 = 100.75, z1 = 179.25, door = 140 },
		{ room = { "BATTLE DRESSING STATION", "L", "H" }, z0 = 180.75, z1 = zS1, door = 195 },
	}

	local openings = {}
	for _, r in ipairs(sponsonRooms) do
		table.insert(openings, doorOpening(r.door, floorTop, clear, sill))
	end
	wall(f, "GallerySponsonBulkhead", "Z", 55.5, zS0, zS1, floorTop, ceil, 1, openings, COLOR.paintGallery, MAT.paint)

	for i, r in ipairs(sponsonRooms) do
		local zc = (r.z0 + r.z1) / 2
		local record = register(ctx, roomInfo("03", "03 GALLERY", r.room, r.z0, r.z1, 7), Vector3.new(73, floorTop, zc))
		roomDoor(ctx, f, {
			name = "Door_Gallery_Sponson" .. i,
			pos = Vector3.new(55.5, floorTop, r.door),
			normal = Vector3.new(1, 0, 0),
			height = clear,
			sill = sill,
			style = (i == 2) and "quick" or "dogged",
		}, record)
		lamp(f, "RoomLight", Vector3.new(73, ceil - 0.2, zc), 44, 1, nil, "X")
	end

	-- the island ladder (up to the flight deck) is in the middle compartment
	local inboard = Vector3.new(-1, 0, 0)
	stencil(f, "LadderStencil", Vector3.new(89.94, floorTop + 4.4, 150), inboard, 6.4, 2.1, {
		"03 GALLERY   FR " .. frameAt(160),
		arrowLine(inboard, Vector3.new(0, 0, 1), "UP: FLIGHT DECK"),
		"ISLAND - ALL BRIDGES",
	}, { band = COLOR.yellow })

	-- where the ladder trunks arrive in the wing passageways
	for i, t in ipairs(TRUNKS) do
		local s = t.side
		local zl = t.z + 9
		local inward = Vector3.new(-s, 0, 0)
		local x = sponson(s, zl) and 54.94 or (hullInner(floorTop, zl) - 0.35)
		stencil(f, "TrunkStencil", Vector3.new(s * x, floorTop + 4.4, zl), inward, 5.2, 2.1, {
			"LADDER TRUNK " .. i,
			arrowLine(inward, Vector3.new(0, 0, -1), "DOWN: HANGAR BAY"),
			"THEN 2ND DECK",
		}, { band = COLOR.yellow })
	end
end

-- =============================================================
-- CONSOLES (bridge computers)
-- =============================================================
-- A console is a Model tagged "CarrierConsole" with "Station" and "Kind"
-- attributes. The screens are static SurfaceGuis for now.

local function screenRow(gui, y, label, value, valueColor)
	guiText(gui, label, 0.05, y, 0.55, 0.12, COLOR.screenBlue, Enum.Font.Code)
	guiText(gui, value, 0.6, y, 0.36, 0.12, valueColor or COLOR.screenGreen, Enum.Font.Code)
end

-- Live screen slot. The builder only draws a dark STANDBY page; the
-- CarrierScreens script finds every part tagged "CarrierScreen" and draws
-- live pages into the "Content" frame (kind = what page to show).
local SCREEN_TAG = "CarrierScreen"
local function screenSlot(part, gui, kind, title)
	gui.Name = "ScreenGui"
	guiBox(gui, 0, 0, 1, 1, COLOR.screen).Name = "Background"
	guiBox(gui, 0, 0, 1, 0.14, COLOR.consoleDark).Name = "Header"
	guiText(gui, title or "", 0.03, 0.02, 0.94, 0.1, COLOR.screenAmber, Enum.Font.Code).Name = "Title"
	guiText(gui, "STANDBY", 0.25, 0.5, 0.5, 0.1, COLOR.screenBlue, Enum.Font.Code).Name = "Standby"
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Position = UDim2.new(0, 0, 0.14, 0)
	content.Size = UDim2.new(1, 0, 0.86, 0)
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.ZIndex = 2
	content.Parent = gui
	part:SetAttribute("ScreenKind", kind or "status")
	part:SetAttribute("ScreenTitle", title or "")
	CollectionService:AddTag(part, SCREEN_TAG)
end

local function screenFill(gui, kind, title)
	guiBox(gui, 0, 0, 1, 1, COLOR.screen)
	guiBox(gui, 0, 0, 1, 0.14, COLOR.consoleDark)
	guiText(gui, title, 0.03, 0.02, 0.94, 0.1, COLOR.screenAmber, Enum.Font.Code)

	if kind == "radar" then
		for _, size in ipairs({ 0.78, 0.52, 0.26 }) do
			guiBox(gui, 0.5, 0.57, size, size, COLOR.screenGreen, { round = true, square = true, centered = true, hollow = true, outline = COLOR.screenGreen })
		end
		guiBox(gui, 0.5, 0.57, 0.012, 0.78, COLOR.screenGreen, { centered = true })
		guiBox(gui, 0.5, 0.57, 0.44, 0.02, COLOR.screenGreen, { centered = true })
		guiBox(gui, 0.5, 0.57, 0.012, 0.78, COLOR.screenGreen, { centered = true, rotation = 38, z = 2 })
		for _, blip in ipairs({ { 0.62, 0.4 }, { 0.38, 0.5 }, { 0.57, 0.74 }, { 0.44, 0.33 } }) do
			guiBox(gui, blip[1], blip[2], 0.04, 0.04, COLOR.screenAmber, { round = true, square = true, centered = true, z = 2 })
		end
	elseif kind == "chart" then
		guiBox(gui, 0.03, 0.17, 0.94, 0.66, Color3.fromRGB(14, 34, 60))
		for k = 1, 4 do
			guiBox(gui, 0.03 + 0.188 * k, 0.17, 0.008, 0.66, COLOR.screenBlue, { z = 2 })
			guiBox(gui, 0.03, 0.17 + 0.132 * k, 0.94, 0.015, COLOR.screenBlue, { z = 2 })
		end
		guiBox(gui, 0.5, 0.5, 0.014, 0.5, COLOR.screenAmber, { centered = true, rotation = 62, z = 2 })
		guiBox(gui, 0.5, 0.5, 0.05, 0.05, COLOR.screenGreen, { round = true, square = true, centered = true, z = 3 })
		guiText(gui, "HDG 270   SPD 18 KT   DEPTH 2400 FM", 0.03, 0.85, 0.94, 0.12, COLOR.screenGreen, Enum.Font.Code)
	elseif kind == "helm" then
		-- heading tape across the top, ticks every 5 degrees
		guiBox(gui, 0.03, 0.16, 0.94, 0.2, COLOR.consoleDark)
		for k = 0, 8 do
			local x = 0.07 + k * 0.107
			local deg = 250 + k * 5
			guiBox(gui, x, 0.17, 0.006, (k % 2 == 0) and 0.07 or 0.04, COLOR.screenBlue, { z = 2 })
			if k % 2 == 0 then
				guiText(gui, tostring(deg), x - 0.04, 0.25, 0.08, 0.09, COLOR.screenBlue, Enum.Font.Code)
			end
		end
		guiBox(gui, 0.5, 0.16, 0.012, 0.2, COLOR.screenAmber, { z = 3 })
		-- big gyro heading on the left
		guiText(gui, "GYRO HDG", 0.04, 0.39, 0.42, 0.07, COLOR.screenBlue, Enum.Font.Code)
		guiText(gui, "270.4", 0.04, 0.46, 0.42, 0.24, COLOR.screenGreen, Enum.Font.Code)
		-- readouts on the right
		guiText(gui, "ORD CRS   270", 0.5, 0.39, 0.46, 0.075, COLOR.screenGreen, Enum.Font.Code)
		guiText(gui, "SPEED  18.2 KT", 0.5, 0.475, 0.46, 0.075, COLOR.screenGreen, Enum.Font.Code)
		guiText(gui, "ENG  AHEAD STD", 0.5, 0.56, 0.46, 0.075, COLOR.screenAmber, Enum.Font.Code)
		guiText(gui, "RPM 112  DEPTH 2400FM", 0.5, 0.645, 0.46, 0.075, COLOR.screenBlue, Enum.Font.Code)
		-- rudder angle indicator: port red, starboard green
		guiText(gui, "RUDDER", 0.04, 0.74, 0.2, 0.07, COLOR.screenBlue, Enum.Font.Code)
		guiBox(gui, 0.1, 0.83, 0.4, 0.06, Color3.fromRGB(150, 30, 30))
		guiBox(gui, 0.5, 0.83, 0.4, 0.06, Color3.fromRGB(30, 130, 60))
		for k = 0, 6 do
			guiBox(gui, 0.1 + k * 0.1333, 0.81, 0.005, 0.1, COLOR.white, { z = 2 })
		end
		guiText(gui, "35P", 0.03, 0.9, 0.12, 0.08, COLOR.screenBlue, Enum.Font.Code)
		guiText(gui, "0", 0.46, 0.9, 0.08, 0.08, COLOR.screenBlue, Enum.Font.Code)
		guiText(gui, "35S", 0.85, 0.9, 0.12, 0.08, COLOR.screenBlue, Enum.Font.Code)
		guiBox(gui, 0.52, 0.86, 0.025, 0.13, COLOR.screenAmber, { centered = true, z = 3 })
		guiText(gui, "2 S", 0.75, 0.74, 0.2, 0.07, COLOR.screenGreen, Enum.Font.Code)
	elseif kind == "engine" then
		local bars = { { "SHAFT 1", 0.62 }, { "SHAFT 2", 0.62 }, { "SHAFT 3", 0.6 }, { "SHAFT 4", 0.61 } }
		for i, bar in ipairs(bars) do
			local y = 0.2 + (i - 1) * 0.15
			guiText(gui, bar[1], 0.04, y, 0.3, 0.11, COLOR.screenBlue, Enum.Font.Code)
			guiBox(gui, 0.36, y + 0.02, 0.6, 0.07, COLOR.consoleDark)
			guiBox(gui, 0.36, y + 0.02, 0.6 * bar[2], 0.07, COLOR.screenGreen, { z = 2 })
		end
		guiText(gui, "ENGINE ORDER: AHEAD STANDARD", 0.04, 0.84, 0.92, 0.12, COLOR.screenAmber, Enum.Font.Code)
	elseif kind == "flight" then
		screenRow(gui, 0.18, "CAT 1", "READY")
		screenRow(gui, 0.31, "CAT 2", "READY")
		screenRow(gui, 0.44, "CAT 3", "STANDBY", COLOR.screenAmber)
		screenRow(gui, 0.57, "CAT 4", "STANDBY", COLOR.screenAmber)
		screenRow(gui, 0.7, "ARRESTING WIRES", "4 SET")
		screenRow(gui, 0.83, "DECK", "GREEN")
	elseif kind == "comms" then
		screenRow(gui, 0.18, "BRIDGE-TO-BRIDGE", "CH 16")
		screenRow(gui, 0.31, "TACTICAL", "SECURE")
		screenRow(gui, 0.44, "AIR CONTROL", "ACTIVE")
		screenRow(gui, 0.57, "SATCOM", "LINKED")
		screenRow(gui, 0.7, "1MC", "STANDBY", COLOR.screenAmber)
		screenRow(gui, 0.83, "EMCON", "NORMAL")
	elseif kind == "wind" then
		guiText(gui, "350R", 0.05, 0.18, 0.5, 0.36, COLOR.screenGreen, Enum.Font.Code)
		guiText(gui, "24 KT", 0.5, 0.18, 0.45, 0.36, COLOR.screenGreen, Enum.Font.Code)
		guiText(gui, "WIND OVER DECK  RELATIVE", 0.05, 0.56, 0.9, 0.11, COLOR.screenBlue, Enum.Font.Code)
		screenRow(gui, 0.7, "TRUE WIND", "320 / 14 KT")
		screenRow(gui, 0.83, "SHIP SPEED", "18 KT")
	elseif kind == "arresting" then
		screenRow(gui, 0.18, "WIRE 1", "SET  F/A-18E", COLOR.screenGreen)
		screenRow(gui, 0.31, "WIRE 2", "SET  F/A-18E", COLOR.screenGreen)
		screenRow(gui, 0.44, "WIRE 3", "SET  F/A-18E", COLOR.screenGreen)
		screenRow(gui, 0.57, "WIRE 4", "SET  F/A-18E", COLOR.screenGreen)
		screenRow(gui, 0.7, "BARRICADE", "STOWED", COLOR.screenAmber)
		screenRow(gui, 0.83, "RETRACT", "READY")
	elseif kind == "lens" then
		guiBox(gui, 0.45, 0.2, 0.1, 0.52, COLOR.consoleDark)
		for k = 0, 4 do
			guiBox(gui, 0.46, 0.22 + k * 0.1, 0.08, 0.08, (k == 2) and COLOR.screenAmber or Color3.fromRGB(70, 50, 20), { z = 2 })
		end
		guiBox(gui, 0.15, 0.44, 0.28, 0.05, COLOR.screenGreen, { z = 2 })
		guiBox(gui, 0.57, 0.44, 0.28, 0.05, COLOR.screenGreen, { z = 2 })
		guiText(gui, "IFLOLS  GLIDESLOPE 3.5 DEG   ROLL ANGLE SET", 0.03, 0.8, 0.94, 0.12, COLOR.screenBlue, Enum.Font.Code)
	elseif kind == "board" then
		local rows = { "SIDE 100  F/A-18F  SPOT 1   FUEL 15.2", "SIDE 201  F/A-18E  SPOT 3   FUEL 14.8", "SIDE 600  E-2D     CAT 4    FUEL 12.0", "SIDE 302  EA-18G   ELEV 2   FUEL 9.6", "SIDE 610  MH-60R   SPOT 9   FUEL 4.1" }
		for k, r in ipairs(rows) do
			guiText(gui, r, 0.03, 0.17 + (k - 1) * 0.16, 0.94, 0.13, (k == 3) and COLOR.screenAmber or COLOR.screenGreen, Enum.Font.Code)
		end
	elseif kind == "tv" then
		guiBox(gui, 0.03, 0.17, 0.94, 0.66, Color3.fromRGB(40, 46, 52))
		guiBox(gui, 0.1, 0.5, 0.8, 0.02, COLOR.white, { rotation = -9, z = 2 })
		guiBox(gui, 0.48, 0.2, 0.012, 0.6, COLOR.screenGreen, { z = 3 })
		guiBox(gui, 0.2, 0.49, 0.6, 0.012, COLOR.screenGreen, { z = 3 })
		guiText(gui, "PLAT CAM 1   REC", 0.03, 0.85, 0.94, 0.12, COLOR.red, Enum.Font.Code)
	else -- "status"
		screenRow(gui, 0.18, "REACTOR 1", "NORMAL")
		screenRow(gui, 0.31, "REACTOR 2", "NORMAL")
		screenRow(gui, 0.44, "MATERIAL CONDITION", "YOKE", COLOR.screenAmber)
		screenRow(gui, 0.57, "ELEVATORS", "4 UP")
		screenRow(gui, 0.7, "FLIGHT QUARTERS", "SET")
		screenRow(gui, 0.83, "DAMAGE CONTROL", "NO ALARMS")
	end
end

-- Chair that a player can sit in (Seat). raised = tall pedestal chair like
-- the captain's, the admiral's and the Air Boss's chairs.
-- spec = { name, pos (floor point), facing, raised, label, color }
local function chair(parent, spec)
	local frame = facingFrame(spec.pos, spec.facing)
	local seatY = spec.raised and 3.1 or 1.9
	local color = spec.color or (spec.raised and COLOR.signBlue or COLOR.consoleDark)

	local function piece(name, size, offset, partColor, material, shape)
		local part = make(parent, "Part", {
			Name = name,
			Size = size,
			CFrame = frame * offset,
			Color = partColor or COLOR.console,
			Material = material or MAT.paint,
		})
		if shape then
			part.Shape = shape
		end
		return part
	end

	if spec.raised then
		piece("ChairPedestal", Vector3.new(seatY - 0.25, 1.1, 1.1), CFrame.new(0, (seatY - 0.25) / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), COLOR.consoleDark, MAT.paint, Enum.PartType.Cylinder)
		decor(piece("ChairBase", Vector3.new(0.3, 2, 2), CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.rad(90)), COLOR.consoleDark, MAT.paint, Enum.PartType.Cylinder))
		decor(piece("Footrest", Vector3.new(1.6, 0.2, 0.3), CFrame.new(0, 1.3, -0.95), COLOR.dark))
		decor(piece("FootrestStrut", Vector3.new(0.2, 0.2, 0.5), CFrame.new(0, 1.3, -0.6), COLOR.dark))
	else
		piece("ChairPost", Vector3.new(seatY - 0.25, 0.4, 0.4), CFrame.new(0, (seatY - 0.25) / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), COLOR.dark, MAT.paint, Enum.PartType.Cylinder)
		decor(piece("ChairBase", Vector3.new(0.2, 1.6, 1.6), CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)), COLOR.dark, MAT.paint, Enum.PartType.Cylinder))
	end

	local seat = make(parent, "Seat", {
		Name = spec.name or "Chair",
		Size = Vector3.new(1.9, 0.45, 1.9),
		CFrame = frame * CFrame.new(0, seatY - 0.22, 0),
		Color = color,
		Material = Enum.Material.Leather,
	})
	seat.CanTouch = true

	decor(piece("ChairBack", Vector3.new(1.9, 2.4, 0.35), CFrame.new(0, seatY + 1.15, 0.95) * CFrame.Angles(math.rad(8), 0, 0), color, Enum.Material.Leather))
	for _, s in ipairs(SIDES) do
		decor(piece("Armrest", Vector3.new(0.3, 0.25, 1.5), CFrame.new(s * 1.05, seatY + 0.65, 0.1), COLOR.dark))
		decor(piece("ArmrestPost", Vector3.new(0.2, 0.65, 0.2), CFrame.new(s * 1.05, seatY + 0.3, 0.5), COLOR.dark))
	end

	if spec.raised and CONFIG.build.islandDetail ~= false then
		-- command chair extras: headrest, padded arm tops with a control pad,
		-- footrest ring round the pedestal
		decor(piece("Headrest", Vector3.new(1.4, 0.7, 0.4), CFrame.new(0, seatY + 2.75, 1.12) * CFrame.Angles(math.rad(8), 0, 0), color, Enum.Material.Leather))
		for _, s in ipairs(SIDES) do
			decor(piece("ArmPad", Vector3.new(0.38, 0.14, 1.5), CFrame.new(s * 1.05, seatY + 0.84, 0.1), color, Enum.Material.Leather))
		end
		decor(piece("ArmControlPad", Vector3.new(0.34, 0.08, 0.5), CFrame.new(1.05, seatY + 0.94, -0.35), COLOR.dark, MAT.smooth))
		decor(piece("ArmControlLight", Vector3.new(0.12, 0.04, 0.12), CFrame.new(1.05, seatY + 1.0, -0.45), COLOR.screenGreen, Enum.Material.Neon))
		decor(piece("FootRing", Vector3.new(0.14, 1.8, 1.8), CFrame.new(0, 1.0, 0) * CFrame.Angles(0, 0, math.rad(90)), COLOR.dark, MAT.paint, Enum.PartType.Cylinder))
	end

	if spec.label then
		local back = frame * CFrame.new(0, seatY + 1.2, 1.2)
		sign(parent, "ChairLabel", back.Position, -spec.facing, UP, 1.6, 0.42, spec.label, {
			background = COLOR.signBlue,
			textColor = COLOR.yellow,
		})
	end

	return seat
end

-- Console with a sloped desk and one screen. The operator stands at
-- spec.pos looking along spec.facing; the screen faces the operator.
local function console(ctx, parent, spec)
	local frame = facingFrame(spec.pos, spec.facing)
	local w = spec.width or 3.4

	local model = atomic(Instance.new("Model"))
	model.Name = spec.name

	local function piece(name, size, offset, color, material)
		return make(model, "Part", {
			Name = name,
			Size = size,
			CFrame = frame * offset,
			Color = color,
			Material = material or MAT.paint,
		})
	end

	piece("Pedestal", Vector3.new(w, 2.6, 1.4), CFrame.new(0, 1.3, -0.9), COLOR.console)

	local deskFrame = CFrame.new(0, 2.72, -0.55) * CFrame.Angles(math.rad(12), 0, 0)
	decor(piece("Desk", Vector3.new(w, 0.2, 1.7), deskFrame, COLOR.console))
	decor(piece("Keyboard", Vector3.new(w - 1, 0.08, 0.7), deskFrame * CFrame.new(0, 0.14, 0.3), COLOR.consoleDark, MAT.smooth))

	local housing = piece("ScreenHousing", Vector3.new(w, 1.9, 0.5), CFrame.new(0, 3.75, -1.3) * CFrame.Angles(math.rad(-15), 0, 0), COLOR.consoleDark)
	decor(housing)

	if CONFIG.build.consoleDetail ~= false then
		local neon = Enum.Material.Neon
		local toward = housing.CFrame -- Z points at the operator
		-- pedestal: side cheeks, kick plate, access door with vents
		for _, s in ipairs(SIDES) do
			decor(piece("Cheek", Vector3.new(0.12, 2.95, 1.65), CFrame.new(s * (w / 2 + 0.06), 1.47, -0.85), COLOR.consoleDark))
		end
		decor(piece("KickPlate", Vector3.new(w - 0.1, 0.35, 0.06), CFrame.new(0, 0.18, -0.17), COLOR.dark))
		decor(piece("AccessDoor", Vector3.new(w - 0.8, 1.55, 0.04), CFrame.new(0, 1.3, -0.18), COLOR.consoleDoor))
		for k = 0, 3 do
			decor(piece("Vent", Vector3.new(w - 1.5, 0.05, 0.03), CFrame.new(0, 0.7 + k * 0.14, -0.155), COLOR.dark))
		end
		-- desk: padded arm rest, trackball, button blocks, indicator strip, handset
		decor(piece("ArmRest", Vector3.new(w + 0.1, 0.2, 0.32), deskFrame * CFrame.new(0, 0.16, 0.8), COLOR.dark, Enum.Material.Leather))
		local ball = piece("Trackball", Vector3.new(0.34, 0.34, 0.34), deskFrame * CFrame.new(-(w / 2 - 0.35), 0.17, 0.3), COLOR.dark, MAT.smooth)
		ball.Shape = Enum.PartType.Ball
		decor(ball)
		decor(piece("TrackballWell", Vector3.new(0.6, 0.06, 0.6), deskFrame * CFrame.new(-(w / 2 - 0.35), 0.12, 0.3), COLOR.consoleDark))
		local buttonColors = { COLOR.screenGreen, COLOR.screenGreen, COLOR.screenAmber, COLOR.screenGreen, COLOR.red, COLOR.screenBlue }
		for k, c in ipairs(buttonColors) do
			local col = (k - 1) % 3
			local row = math.floor((k - 1) / 3)
			decor(piece("Button", Vector3.new(0.17, 0.06, 0.17), deskFrame * CFrame.new(w / 2 - 0.7 + col * 0.22, 0.13, 0.15 + row * 0.24), c, neon))
		end
		decor(piece("ButtonBlock", Vector3.new(0.78, 0.05, 0.56), deskFrame * CFrame.new(w / 2 - 0.48, 0.11, 0.27), COLOR.consoleDark))
		for k = 0, 5 do
			local c = (k == 4) and COLOR.screenAmber or COLOR.screenGreen
			decor(piece("Indicator", Vector3.new(0.12, 0.05, 0.12), deskFrame * CFrame.new(-0.75 + k * 0.3, 0.13, -0.5), c, neon))
		end
		-- phone handset hung on the outside of the right-hand cheek
		decor(piece("HandsetCradle", Vector3.new(0.12, 0.9, 0.42), CFrame.new(w / 2 + 0.18, 2.1, -0.5), COLOR.dark))
		decor(piece("Handset", Vector3.new(0.16, 0.95, 0.26), CFrame.new(w / 2 + 0.3, 2.1, -0.5), COLOR.dark, MAT.smooth))
		-- screen: bezel, sun visor, status lights, title strip
		local function onHousing(name, size, offset, color, material)
			return decor(make(model, "Part", { Name = name, Size = size, CFrame = toward * offset, Color = color, Material = material or MAT.paint }))
		end
		onHousing("Bezel", Vector3.new(w - 0.04, 0.13, 0.08), CFrame.new(0, 0.88, 0.29), COLOR.dark)
		onHousing("Bezel", Vector3.new(w - 0.04, 0.13, 0.08), CFrame.new(0, -0.88, 0.29), COLOR.dark)
		onHousing("Bezel", Vector3.new(0.14, 1.88, 0.08), CFrame.new(-(w / 2 - 0.09), 0, 0.29), COLOR.dark)
		onHousing("Bezel", Vector3.new(0.14, 1.88, 0.08), CFrame.new(w / 2 - 0.09, 0, 0.29), COLOR.dark)
		onHousing("Visor", Vector3.new(w + 0.1, 0.08, 0.6), CFrame.new(0, 0.99, 0.15) * CFrame.Angles(math.rad(-8), 0, 0), COLOR.consoleDark)
		for k = 0, 3 do
			local c = (k == 3) and COLOR.red or COLOR.screenGreen
			onHousing("StatusLight", Vector3.new(0.1, 0.07, 0.05), CFrame.new(w / 2 - 0.35 - k * 0.2, -0.88, 0.35), c, neon)
		end
	end

	if spec.kind == "helm" then
		-- ship's wheel on the operator's side of the pedestal
		local hub = (frame * CFrame.new(0, 1.9, -0.2)).Position
		decor(cyl(model, "HelmWheel", hub, hub - spec.facing.Unit * 0.14, 1.7, COLOR.bronze))
		decor(cyl(model, "HelmHub", hub, hub - spec.facing.Unit * 0.3, 0.45, COLOR.consoleDark))
	end

	local screenCFrame = housing.CFrame
	local screenPart, gui = panel(
		model,
		"Screen",
		screenCFrame.Position + screenCFrame.ZVector * 0.31,
		screenCFrame.ZVector,
		screenCFrame.YVector,
		w - 0.4,
		1.6,
		{ background = COLOR.screen, lit = true, pixelsPerStud = 150 }
	)
	screenSlot(screenPart, gui, spec.kind, spec.title)
	screenPart:SetAttribute("Station", spec.station or spec.name)

	if spec.chair then
		chair(model, {
			name = "OperatorChair",
			pos = (frame * CFrame.new(0, 0, 1.1)).Position,
			facing = spec.facing,
			raised = spec.chair == "raised",
			label = spec.chairLabel,
		})
	end

	model:SetAttribute("Station", spec.station or spec.name)
	model:SetAttribute("Kind", spec.kind)
	model.Parent = parent
	CollectionService:AddTag(model, "CarrierConsole")
	return model
end

-- Flat plotting table with a printed top.
local function plotTable(parent, name, x0, x1, z0, z1, floorY, lines)
	block(parent, name, x0, x1, floorY + 2.5, floorY + 2.9, z0, z1, COLOR.console, MAT.paint)
	for _, x in ipairs({ x0 + 0.4, x1 - 0.4 }) do
		for _, z in ipairs({ z0 + 0.4, z1 - 0.4 }) do
			decor(block(parent, name .. "Leg", x - 0.2, x + 0.2, floorY, floorY + 2.5, z - 0.2, z + 0.2, COLOR.consoleDark, MAT.paint))
		end
	end
	if CONFIG.build.signs then
		local plate, gui = panel(
			parent,
			name .. "Top",
			Vector3.new((x0 + x1) / 2, floorY + 2.96, (z0 + z1) / 2),
			UP,
			Vector3.new(-1, 0, 0),
			(z1 - z0) - 0.4,
			(x1 - x0) - 0.4,
			{ background = COLOR.stencil }
		)
		guiBox(gui, 0.04, 0.22, 0.92, 0.42, COLOR.deck)
		guiBox(gui, 0.3, 0.52, 0.5, 0.03, COLOR.white, { rotation = -7, z = 2 })
		for _, e in ipairs({ 0.32, 0.5, 0.75 }) do
			guiBox(gui, e, 0.22, 0.07, 0.1, COLOR.red, { z = 2 })
		end
		guiBox(gui, 0.52, 0.2, 0.09, 0.07, COLOR.hazeDark, { z = 3 })
		for i, line in ipairs(lines) do
			guiText(gui, line, 0.04, 0.68 + (i - 1) * 0.14, 0.92, 0.13, COLOR.black)
		end
		guiText(gui, lines.title or name, 0.04, 0.03, 0.92, 0.15, COLOR.signBlue)
		return plate
	end
	return nil
end


-- =============================================================
-- FURNITURE AND FITTINGS
-- =============================================================

-- Lit display screen on a wall.
local function wallScreen(parent, name, pos, normal, width, height, kind, title)
	local frameColor = COLOR.consoleDark
	local back = make(parent, "Part", {
		Name = name .. "Bezel",
		Size = Vector3.new(width + 0.3, height + 0.3, 0.2),
		CFrame = CFrame.fromMatrix(pos - normal.Unit * 0.05, UP:Cross(normal.Unit) * -1, UP, -normal.Unit),
		Color = frameColor,
		Material = MAT.smooth,
	})
	decor(back)
	local screenPart, gui = panel(parent, name, pos + normal.Unit * 0.06, normal, UP, width, height, {
		background = COLOR.screen,
		lit = true,
		pixelsPerStud = 100,
	})
	screenSlot(screenPart, gui, kind, title)
end

-- Panel of repeaters hung from the overhead: cells = { { label, value }, ... }.
local function overheadRepeater(parent, name, pos, normal, width, ceilingY, cells)
	local height = 1.5
	local screenPart, gui = panel(parent, name, pos, normal, UP, width, height, { background = COLOR.screen, lit = true, pixelsPerStud = 60 })
	gui.Name = "ScreenGui"
	local n = #cells
	local labels = {}
	for k, cell in ipairs(cells) do
		local x = (k - 1) / n
		guiBox(gui, x + 0.004, 0.04, 1 / n - 0.008, 0.92, COLOR.consoleDark)
		guiText(gui, cell[1], x + 0.01, 0.06, 1 / n - 0.02, 0.3, COLOR.screenAmber, Enum.Font.Code)
		-- value is live: the CarrierScreens script fills "Value<k>"
		guiText(gui, "--", x + 0.01, 0.38, 1 / n - 0.02, 0.56, COLOR.screenGreen, Enum.Font.Code).Name = "Value" .. k
		table.insert(labels, cell[1])
	end
	screenPart:SetAttribute("ScreenKind", "repeater")
	screenPart:SetAttribute("Cells", table.concat(labels, "|"))
	CollectionService:AddTag(screenPart, SCREEN_TAG)
	local across = UP:Cross(normal.Unit)
	for _, s in ipairs(SIDES) do
		local p = pos + across * (s * (width / 2 - 0.6)) - normal.Unit * 0.15
		decor(cyl(parent, name .. "Hanger", p + UP * (height / 2), Vector3.new(p.X, ceilingY, p.Z), 0.15, COLOR.dark))
	end
	decor(make(parent, "Part", {
		Name = name .. "Housing",
		Size = Vector3.new(width + 0.3, height + 0.3, 0.5),
		CFrame = CFrame.fromMatrix(pos - normal.Unit * 0.3, -across, UP, -normal.Unit),
		Color = COLOR.consoleDark,
		Material = MAT.paint,
	}))
end

-- Stand-up desk (Officer of the Deck, conning officer).
local function lectern(parent, name, pos, facing, title, lines)
	local frame = facingFrame(pos, facing)
	make(parent, "Part", {
		Name = name .. "Post",
		Size = Vector3.new(1.2, 3.6, 0.8),
		CFrame = frame * CFrame.new(0, 1.8, -0.6),
		Color = COLOR.console,
		Material = MAT.paint,
	})
	local topFrame = frame * CFrame.new(0, 3.75, -0.5) * CFrame.Angles(math.rad(25), 0, 0)
	decor(make(parent, "Part", {
		Name = name .. "Top",
		Size = Vector3.new(2.2, 0.2, 1.5),
		CFrame = topFrame,
		Color = COLOR.console,
		Material = MAT.paint,
	}))
	if CONFIG.build.signs then
		local _, gui = panel(parent, name .. "Book", (topFrame * CFrame.new(0, 0.12, 0)).Position, topFrame.YVector, -topFrame.ZVector, 1.9, 1.25, {
			background = COLOR.stencil,
		})
		guiText(gui, title, 0.05, 0.04, 0.9, 0.22, COLOR.signBlue)
		for i, line in ipairs(lines or {}) do
			guiText(gui, line, 0.05, 0.3 + (i - 1) * 0.17, 0.9, 0.15, COLOR.black, Enum.Font.Code)
		end
	end
end

-- "Big eyes": 20x120 binoculars on a pedestal.
local function bigEyes(parent, name, pos, facing)
	local frame = facingFrame(pos, facing)
	cyl(parent, name .. "Pedestal", pos, pos + UP * 3.4, 0.8, COLOR.hazeDark)
	local head = frame * CFrame.new(0, 3.9, 0)
	for _, s in ipairs(SIDES) do
		local a = (head * CFrame.new(s * 0.45, 0, 1.0)).Position
		local b = (head * CFrame.new(s * 0.45, 0, -1.6)).Position
		decor(cyl(parent, name .. "Barrel", a, b, 0.85, COLOR.dark))
	end
	decor(make(parent, "Part", {
		Name = name .. "Bridge",
		Size = Vector3.new(1.6, 0.5, 0.8),
		CFrame = head * CFrame.new(0, -0.1, 0.3),
		Color = COLOR.hazeDark,
	}))
end

-- Pelorus (gyro compass repeater) on a stand.
local function pelorus(parent, name, pos)
	cyl(parent, name .. "Stand", pos, pos + UP * 3.2, 0.9, COLOR.hazeDark)
	decor(cyl(parent, name .. "Bowl", pos + UP * 3.2, pos + UP * 3.65, 1.9, COLOR.bronze))
	decor(cyl(parent, name .. "Card", pos + UP * 3.65, pos + UP * 3.7, 1.6, COLOR.white, MAT.smooth))
	decor(beam(parent, name .. "Vane", pos + UP * 3.9 + Vector3.new(0, 0, -0.8), pos + UP * 3.9 + Vector3.new(0, 0, 0.8), 0.08, 0.5, COLOR.dark))
end

-- Row of equipment cabinets. Runs along Z from z0 to z1 at x0..x1, the
-- front faces frontX (+1 or -1). labels are cycled over the cabinets.
local function cabinetRow(parent, name, x0, x1, z0, z1, floorY, height, frontX, labels, length)
	length = length or 5
	local count = math.max(1, math.floor((z1 - z0) / length + 0.001))
	local step = (z1 - z0) / count
	local front = Vector3.new(frontX, 0, 0)
	local faceX = (frontX > 0) and math.max(x0, x1) or math.min(x0, x1)
	for k = 1, count do
		local za, zb = z0 + (k - 1) * step + 0.05, z0 + k * step - 0.05
		block(parent, name, x0, x1, floorY, floorY + height, za, zb, Color3.fromRGB(150, 152, 146), MAT.paint)
		if CONFIG.build.signs then
			local _, gui = panel(parent, name .. "Front", Vector3.new(faceX + frontX * 0.06, floorY + height / 2, (za + zb) / 2), front, UP, zb - za - 0.3, height - 0.4, {
				background = Color3.fromRGB(138, 140, 134),
				pixelsPerStud = 20,
			})
			guiBox(gui, 0.06, 0.05, 0.88, 0.1, COLOR.signBlue)
			guiText(gui, labels[(k - 1) % #labels + 1], 0.08, 0.055, 0.84, 0.09, COLOR.white)
			for r = 0, 5 do
				local y = 0.22 + r * 0.11
				guiBox(gui, 0.06, y, 0.88, 0.006, COLOR.consoleDark)
				for c = 0, 3 do
					local lit = ((r + c + k) % 3 == 0) and COLOR.screenAmber or COLOR.screenGreen
					guiBox(gui, 0.1 + c * 0.06, y + 0.025, 0.03, 0.03, lit, { round = true, square = true })
				end
			end
			guiBox(gui, 0.5, 0.88, 0.4, 0.03, COLOR.consoleDark)
		end
	end
end

-- Steel lockers against a wall (front normal points into the room).
local function lockers(parent, name, x0, x1, z0, z1, floorY, height, front, count)
	block(parent, name, x0, x1, floorY, floorY + height, z0, z1, Color3.fromRGB(116, 124, 128), MAT.paint)
	if not CONFIG.build.signs then
		return
	end
	local along = math.abs(front.X) > 0.5 and (z1 - z0) or (x1 - x0)
	local pos
	if front.Z > 0.5 then
		pos = Vector3.new((x0 + x1) / 2, floorY + height / 2, z1 + 0.06)
	elseif front.Z < -0.5 then
		pos = Vector3.new((x0 + x1) / 2, floorY + height / 2, z0 - 0.06)
	elseif front.X > 0.5 then
		pos = Vector3.new(x1 + 0.06, floorY + height / 2, (z0 + z1) / 2)
	else
		pos = Vector3.new(x0 - 0.06, floorY + height / 2, (z0 + z1) / 2)
	end
	local _, gui = panel(parent, name .. "Doors", pos, front, UP, along - 0.1, height - 0.1, {
		background = Color3.fromRGB(116, 124, 128),
		pixelsPerStud = 20,
	})
	for k = 1, count - 1 do
		guiBox(gui, k / count, 0, 0.006, 1, COLOR.consoleDark)
	end
	for k = 0, count - 1 do
		for v = 0, 3 do
			guiBox(gui, (k + 0.3) / count, 0.08 + v * 0.035, 0.4 / count, 0.012, COLOR.consoleDark)
		end
		guiBox(gui, (k + 0.8) / count, 0.45, 0.06 / count, 0.1, COLOR.dark)
	end
end

-- Flight deck float coats on a rail (the jersey colours of the deck crew).
local function floatCoatRack(parent, name, x, z0, z1, floorY, front)
	decor(beam(parent, name .. "Rail", Vector3.new(x, floorY + 6.2, z0), Vector3.new(x, floorY + 6.2, z1), 0.2, 0.2, COLOR.dark))
	local colors = {
		COLOR.yellow, -- aircraft directors
		Color3.fromRGB(40, 150, 60), -- catapult / arresting gear
		Color3.fromRGB(40, 70, 170), -- plane handlers
		COLOR.red, -- ordnance, crash and salvage
		Color3.fromRGB(110, 60, 150), -- fuel ("grapes")
		Color3.fromRGB(120, 80, 45), -- plane captains
		COLOR.white, -- safety, medical, LSO
	}
	local count = #colors
	for k = 1, count do
		local z = z0 + (z1 - z0) * (k - 0.5) / count
		decor(block(parent, name .. "Coat", x + front * 0.08, x + front * 0.75, floorY + 3.6, floorY + 6.1, z - 0.7, z + 0.7, colors[k], Enum.Material.Fabric))
		decor(block(parent, name .. "Cranial", x + front * 0.08, x + front * 0.8, floorY + 6.3, floorY + 6.9, z - 0.35, z + 0.35, colors[k], MAT.smooth))
	end
end

-- Red-lens night lighting (bridge spaces are darkened at night).
local function nightLight(parent, pos)
	glow(parent, "NightLight", pos, Vector3.new(0.6, 0.2, 0.6), Color3.fromRGB(170, 20, 20))
end


-- =============================================================
-- ISLAND
-- =============================================================
-- Real layout (bottom to top): 04 level flight deck control and island
-- access, 06 level radar equipment, 08 level flag bridge, 09 level
-- navigation bridge with bridge wings, 010 level primary flight control
-- with vulture's row, then the roof and the main mast. The radar tower
-- stands on its own just aft of the island.
--
-- Inside, an enclosed ladder trunk runs up the starboard side with a door
-- onto every level. On the 06, 08 and 09 levels a short passageway runs
-- from the trunk door past two rooms on the port side.

local ISLAND = { x0 = 64, x1 = 90, z0 = 85, z1 = 165, wall = 1.5, level = 10 }

-- Navy level number and name of each island level.
local ISLAND_LEVELS = {
	{ label = "04", name = "ISLAND ACCESS", use = "L", div = "V-1" },
	{ label = "06", name = "RADAR EQUIPMENT ROOM", use = "Q", div = "OE" },
	{ label = "08", name = "FLAG BRIDGE", use = "C", div = "FLAG" },
	{ label = "09", name = "NAVIGATION BRIDGE", use = "C", div = "NAV" },
	{ label = "010", name = "PRIMARY FLIGHT CONTROL", use = "C", div = "V-1" },
}

-- Ladder trunk (starboard side, aft half of the island).
local TRUNK = { x0 = 81, x1 = 88.5, z0 = 136, z1 = 163.5, wallX = 80.5, fwdZ = 135.5, doorZ = 149.5 }
local ISLAND_LADDER_X = 86.5
local ISLAND_FOOT_FWD = 147 -- ladders that rise forward start here
local ISLAND_FOOT_AFT = 151 -- ladders that rise aft start here
local ISLAND_TRUNK_FOOT = 160 - 10 / math.tan(math.rad(65)) -- gallery -> 04 level

-- Window band of the bridges: a vertical sill, glass that leans outward
-- at the top (as on the real bridges), and an eyebrow over the glass.
-- out = +1 / -1: which side of the wall is outside. doors = positions of
-- watertight doors through the band; blanks = spans kept solid.
local function slopedWindowWall(parent, name, axis, fixed, out, a0, a1, y0, y1, t, doors, blanks)
	local sill, glassH, lean = 3.2, 3.8, 1.5
	local g0, g1 = y0 + sill, y0 + sill + glassH
	doors = doors or {}

	local lower, upper = {}, {}
	for _, d in ipairs(doors) do
		table.insert(lower, { a = d, w = 4, y0 = y0 + DOOR_SILL, y1 = y0 + DOOR_SILL + 6.5 })
		table.insert(upper, { a = d, w = 4, y0 = g1, y1 = y0 + DOOR_SILL + 6.5 })
	end
	wall(parent, name, axis, fixed, a0, a1, y0, g0, t, lower)
	wall(parent, name, axis, fixed, a0, a1, g1, y1, t, upper)

	local function along(a, offset, y)
		if axis == "X" then
			return Vector3.new(a, y, fixed + out * (t / 2 + offset))
		end
		return Vector3.new(fixed + out * (t / 2 + offset), y, a)
	end
	local alongDir = (axis == "X") and Vector3.new(1, 0, 0) or Vector3.new(0, 0, 1)
	local outDir = (axis == "X") and Vector3.new(0, 0, out) or Vector3.new(out, 0, 0)

	-- spans that are not glass: doors (with room for the leaf) and blanks
	local cuts = { { a0 - 1, a0, "end" } }
	for _, d in ipairs(doors) do
		table.insert(cuts, { d - 3.6, d + 3.6, "door", d }) -- room for the leaf to swing out
	end
	for _, b in ipairs(blanks or {}) do
		table.insert(cuts, { b[1], b[2], "blank" })
	end
	table.insert(cuts, { a1, a1 + 1, "end" })
	table.sort(cuts, function(p, q)
		return p[1] < q[1]
	end)

	for _, c in ipairs(cuts) do
		if c[3] == "door" then
			wall(parent, name, axis, fixed, c[1], c[4] - 2, g0, g1, t)
			wall(parent, name, axis, fixed, c[4] + 2, c[2], g0, g1, t)
		elseif c[3] == "blank" then
			wall(parent, name, axis, fixed, c[1], c[2], g0, g1, t)
		end
	end

	for i = 1, #cuts - 1 do
		local p, q = cuts[i][2], cuts[i + 1][1]
		if q - p > t * 2 + 0.5 then
			-- corner / jamb posts in the wall plane
			wall(parent, name, axis, fixed, p, p + t, g0, g1, t)
			wall(parent, name, axis, fixed, q - t, q, g0, g1, t)

			local gp, gq = p + t, q - t
			local len = gq - gp
			local slope = outDir * lean + UP * glassH
			local mid = along((gp + gq) / 2, lean / 2, (g0 + g1) / 2)
			local yAxis = slope.Unit
			local zAxis = alongDir:Cross(yAxis)
			local pane = make(parent, "Part", {
				Name = name .. "Glass",
				Size = Vector3.new(len, slope.Magnitude, 0.3),
				CFrame = CFrame.fromMatrix(mid, alongDir, yAxis, zAxis),
				Color = COLOR.glass,
				Material = MAT.glass,
				Transparency = 0.55,
				CastShadow = false,
			})
			pane:SetAttribute("Window", true)

			-- leaning mullions
			local count = math.max(1, math.floor(len / 6 + 0.5))
			for k = 1, count - 1 do
				local a = gp + len * k / count
				decor(beam(parent, name .. "Mullion", along(a, 0.1, g0), along(a, lean + 0.1, g1), 0.35, 0.35, COLOR.hazeDark))
			end

			-- eyebrow over the glass and cheeks closing the ends
			local e0, e1 = along(p, 0, g1), along(q, lean + 0.2, g1 + 0.35)
			block(parent, name .. "Eyebrow", e0.X, e1.X, g1, g1 + 0.35, e0.Z, e1.Z, COLOR.haze)
			for _, a in ipairs({ p + t / 2, q - t / 2 }) do
				prism(parent, name .. "Cheek", along(a, 0, g1), outDir * lean, UP * -glassH, t, COLOR.haze)
			end
		elseif q - p > 0.01 then
			wall(parent, name, axis, fixed, p, q, g0, g1, t)
		end
	end
end

-- The big hull number on the island: white block digits with a row of
-- lamps along every stroke, as on the real ship. One part per side.
local function islandNumber(parent, name, center, normal, width, height)
	local plate, gui = panel(parent, name, center, normal, UP, width, height, {
		transparent = true,
		lit = true,
		range = false,
		pixelsPerStud = 30,
	})

	-- strokes in studs on a 26 x 15 grid (x right, y down)
	local W, H = 26, 15
	local sx, sy = width / W, height / H
	local thick = 2.4
	local strokes = {
		-- 7
		{ 0.6, 1.3, 10.4, 1.3 },
		{ 10.4, 1.3, 3.8, 13.7 },
		-- 2
		{ 15.6, 3.6, 17.4, 1.3 },
		{ 17.4, 1.3, 23.4, 1.3 },
		{ 23.4, 1.3, 25.2, 3.6 },
		{ 25.2, 3.6, 25.2, 5.6 },
		{ 25.2, 5.6, 15.8, 13.7 },
		{ 15.8, 13.7, 25.4, 13.7 },
	}
	for _, s in ipairs(strokes) do
		local x1, y1, x2, y2 = s[1] * sx, s[2] * sy, s[3] * sx, s[4] * sy
		local dx, dy = x2 - x1, y2 - y1
		local len = math.sqrt(dx * dx + dy * dy)
		local angle = math.deg(math.atan2(dy, dx))
		guiBox(gui, (x1 + x2) / 2 / width, (y1 + y2) / 2 / height, (len + thick * sx) / width, thick * sy / height, COLOR.white, {
			centered = true,
			rotation = angle,
		})
		-- lamps along the stroke
		local count = math.max(2, math.floor(len / (1.3 * sx)))
		for k = 0, count do
			local px, py = x1 + dx * k / count, y1 + dy * k / count
			guiBox(gui, px / width, py / height, 0.45 * sx / width, 0.45 * sx / height, Color3.fromRGB(70, 70, 66), {
				centered = true,
				round = true,
				z = 3,
			})
		end
	end
	return plate
end

-- Egg-shaped radome: a cylinder with a round top on a short pedestal.
local function radome(parent, name, base, diameter, height, solid)
	local pedestal = cyl(parent, name .. "Pedestal", base, base + UP * 0.8, diameter * 0.55, COLOR.hazeDark)
	local body = cyl(parent, name, base + UP * 0.8, base + UP * (0.8 + height - diameter / 2), diameter, COLOR.radome, MAT.smooth)
	local top = ball(parent, name .. "Top", base + UP * (0.8 + height - diameter / 2), diameter, COLOR.radome, MAT.smooth)
	decor(top)
	decor(cyl(parent, name .. "Skirt", base + UP * 0.8, base + UP * 1.1, diameter + 0.3, COLOR.radome, MAT.smooth))
	if not solid then
		decor(pedestal)
		decor(body)
	end
	return body
end

local function buildIsland(ctx)
	local f = ctx.folders.Island
	local I = ISLAND
	local t = I.wall
	local base = Y.flight
	local run = ladderRun(I.level)
	local paint = COLOR.paintIsland

	local function levelY(k)
		return base + (k - 1) * I.level
	end

	-- Outer walls of one level. Sides listed in `sloped` get the leaning
	-- bridge windows (with doors / blanks); the others are plain plating.
	local function shell(k, x0, x1, z0, z1, sloped, openings)
		local y0, y1 = levelY(k), levelY(k) + I.level
		local name = "IslandLevel" .. k .. "Wall"
		local sides = {
			{ key = "port", axis = "Z", fixed = x0 + t / 2, out = -1, a0 = z0, a1 = z1 },
			{ key = "stbd", axis = "Z", fixed = x1 - t / 2, out = 1, a0 = z0, a1 = z1 },
			{ key = "fwd", axis = "X", fixed = z0 + t / 2, out = -1, a0 = x0 + t, a1 = x1 - t },
			{ key = "aft", axis = "X", fixed = z1 - t / 2, out = 1, a0 = x0 + t, a1 = x1 - t },
		}
		for _, s in ipairs(sides) do
			local spec = sloped and sloped[s.key]
			if spec then
				slopedWindowWall(f, name, s.axis, s.fixed, s.out, s.a0, s.a1, y0, y1, t, spec.doors, spec.blanks)
			else
				wall(f, name, s.axis, s.fixed, s.a0, s.a1, y0, y1, t, openings and openings[s.key], COLOR.haze, MAT.steel)
			end
		end
	end

	-- Ladder openings: forward-rising ladders arrive at [top, foot - 0.93],
	-- aft-rising ones at [foot + 0.93, top].
	local fwdTop = ISLAND_FOOT_FWD - run
	local aftTop = ISLAND_FOOT_AFT + run
	local holeFwd = { x0 = 84.5, x1 = 88.5, z0 = fwdTop, z1 = ISLAND_FOOT_FWD - 0.93 }
	local holeAft = { x0 = 84.5, x1 = 88.5, z0 = ISLAND_FOOT_AFT + 0.93, z1 = aftTop }
	local deckColor, deckMaterial = COLOR.interiorDeck, MAT.smooth
	local px0, pz0 = 60, 113 -- Pri-Fly overhangs to port, starts here
	local roofY = levelY(6)

	-- ----- outer shell, level by level -----
	shell(1, I.x0, I.x1, I.z0, I.z1, nil, {
		port = {
			{ a = 103, w = 28, y0 = base + 3.2, y1 = base + 7 }, -- Flight Deck Control windows
			doorOpening(140, base, 6.5),
		},
	})
	glassPane(f, "IslandLevel1Window", "Z", I.x0 + t / 2, 89, 117, base + 3.2, base + 7, t)

	shell(2, I.x0, I.x1, I.z0, I.z1, nil, { aft = { doorOpening(76, levelY(2), 6.5) } })
	slab(f, "IslandLevel2Deck", I.x0 + 0.05, I.x1 - 0.05, I.z0 + 0.05, I.z1 - 0.05, levelY(2), 1, { holeFwd }, deckColor, deckMaterial)

	shell(3, I.x0, I.x1, I.z0, I.z1, { fwd = {}, port = {}, stbd = {} })
	slab(f, "IslandLevel3Deck", I.x0 + 0.05, I.x1 - 0.05, I.z0 + 0.05, I.z1 - 0.05, levelY(3), 1, { holeAft }, deckColor, deckMaterial)

	shell(4, I.x0, I.x1, I.z0, I.z1, { fwd = {}, port = { doors = { 98 } }, stbd = { doors = { 98 } } })
	slab(f, "IslandLevel4Deck", I.x0 + 0.05, I.x1 - 0.05, I.z0 + 0.05, I.z1 - 0.05, levelY(4), 1, { holeFwd }, deckColor, deckMaterial)

	shell(5, px0, I.x1, pz0, I.z1, {
		fwd = { doors = { 79 }, blanks = { { 84, 88.5 } } }, -- solid behind the roof ladder
		port = {},
		aft = { doors = { 70 } },
	})
	slab(f, "IslandLevel5Deck", I.x0 + 0.05, I.x1 - 0.05, I.z0 + 0.05, I.z1 - 0.05, levelY(5), 1, { holeAft }, deckColor, deckMaterial)
	block(f, "PriFlyOverhang", px0, I.x0, levelY(5) - 1, levelY(5), pz0, I.z1)
	block(f, "IslandRoof", px0, I.x1, roofY - 1, roofY, pz0, I.z1)

	-- ----- ledges between the levels (stepped look of the real island) -----
	local function ledgeRing(y, x0, x1, z0, z1, skipSides)
		local d, h = 0.7, 0.5
		local function piece(name, xa, xb, za, zb)
			block(f, name, xa, xb, y - h / 2, y + h / 2, za, zb, COLOR.hazeDark)
		end
		local fwdSkip = skipSides and skipSides.fwd
		if fwdSkip then
			piece("IslandLedge", x0 - d, fwdSkip[1], z0 - d, z0)
			piece("IslandLedge", fwdSkip[2], x1 + d, z0 - d, z0)
		else
			piece("IslandLedge", x0 - d, x1 + d, z0 - d, z0)
		end
		piece("IslandLedge", x0 - d, x1 + d, z1, z1 + d)
		for _, side in ipairs({ { x0 - d, x0, "port" }, { x1, x1 + d, "stbd" } }) do
			local skip = skipSides and skipSides[side[3]]
			if skip then
				piece("IslandLedge", side[1], side[2], z0, skip[1])
				piece("IslandLedge", side[1], side[2], skip[2], z1)
			else
				piece("IslandLedge", side[1], side[2], z0, z1)
			end
		end
	end
	local numberSpan = { 99, 138 } -- the hull number sits here, no ledges across it
	ledgeRing(levelY(2), I.x0, I.x1, I.z0, I.z1, { port = numberSpan, stbd = numberSpan })
	ledgeRing(levelY(3), I.x0, I.x1, I.z0, I.z1, { port = numberSpan, stbd = numberSpan })
	ledgeRing(levelY(4), I.x0, I.x1, I.z0, I.z1)
	ledgeRing(levelY(5), I.x0, I.x1, I.z0, I.z1)
	ledgeRing(roofY, px0, I.x1, pz0, I.z1, { fwd = { 85, 89 } }) -- gap at the roof ladder

	-- ----- ladder trunk: enclosure, ladders, openings -----
	for k = 1, 5 do
		local y0 = levelY(k)
		wall(f, "LadderTrunkWall", "Z", TRUNK.wallX, TRUNK.z0, I.z1 - t, y0, y0 + 9, 1, { doorOpening(TRUNK.doorZ, y0, 6.5) }, paint, MAT.paint)
		wall(f, "LadderTrunkWall", "X", TRUNK.fwdZ, TRUNK.wallX - 0.5, I.x1 - t, y0, y0 + 9, 1, nil, paint, MAT.paint)
	end

	inclinedLadder(ctx, { name = "IslandLadderTrunk", x = ISLAND_LADDER_X, zFoot = ISLAND_TRUNK_FOOT, yFoot = Y.gallery, yTop = base, dir = 1 })
	inclinedLadder(ctx, { name = "IslandLadder04To06", x = ISLAND_LADDER_X, zFoot = ISLAND_FOOT_FWD, yFoot = levelY(1), yTop = levelY(2), dir = -1 })
	inclinedLadder(ctx, { name = "IslandLadder06To08", x = ISLAND_LADDER_X, zFoot = ISLAND_FOOT_AFT, yFoot = levelY(2), yTop = levelY(3), dir = 1 })
	inclinedLadder(ctx, { name = "IslandLadder08To09", x = ISLAND_LADDER_X, zFoot = ISLAND_FOOT_FWD, yFoot = levelY(3), yTop = levelY(4), dir = -1 })
	inclinedLadder(ctx, { name = "IslandLadder09To010", x = ISLAND_LADDER_X, zFoot = ISLAND_FOOT_AFT, yFoot = levelY(4), yTop = levelY(5), dir = 1 })

	local trunkHole = { x0 = 84.5, x1 = 88.5, z0 = ISLAND_TRUNK_FOOT, z1 = 160 } -- cut in buildFlightDeck
	hatchCoaming(f, trunkHole.x0, trunkHole.x1, trunkHole.z0, trunkHole.z1, base)
	hatchRail(f, "IslandHatchRail", trunkHole.x0, trunkHole.x1, trunkHole.z0, trunkHole.z1, base, { "x0", "z0" })
	for k = 2, 5 do
		local h = (k % 2 == 0) and holeFwd or holeAft
		local closed = (k % 2 == 0) and "z1" or "z0"
		hatchCoaming(f, h.x0, h.x1, h.z0, h.z1, levelY(k))
		hatchRail(f, "IslandHatchRail", h.x0, h.x1, h.z0, h.z1, levelY(k), { "x0", closed })
	end

	-- ----- compartments of each level -----
	local records = {}
	for k, level in ipairs(ISLAND_LEVELS) do
		local zFwd = (k == 5) and pz0 or ((k == 1) and 121 or I.z0)
		local zAft = (k == 2) and TRUNK.fwdZ or ((k == 3 or k == 4) and 125.5 or I.z1)
		records[k] = register(ctx, roomInfo(level.label, level.label .. " LEVEL", { level.name, level.use, level.div }, zFwd, zAft, 1), Vector3.new(73, levelY(k), (zFwd + zAft) / 2))
	end

	for k, level in ipairs(ISLAND_LEVELS) do
		local y0 = levelY(k)
		local up, down = ISLAND_LEVELS[k + 1], ISLAND_LEVELS[k - 1]

		-- trunk door, bullseye on the passage side
		local trunk = register(ctx, roomInfo(level.label, level.label .. " LEVEL", { "LADDER TRUNK", "T", "R" }, TRUNK.z0, I.z1, 3), Vector3.new(84.7, y0, 141))
		roomDoor(ctx, f, {
			name = "Door_IslandTrunk" .. level.label,
			label = "Ladder Trunk",
			pos = Vector3.new(TRUNK.wallX, y0, TRUNK.doorZ),
			normal = Vector3.new(-1, 0, 0),
			style = "quick",
		}, trunk, { side = 1 })

		local route = up and ("UP: " .. up.label .. " " .. up.name) or "UP: ROOF VIA OPEN BRIDGE"
		local below = down and (down.label .. " " .. down.name) or "03 GALLERY / FLIGHT DECK"
		stencil(f, "TrunkStencil", Vector3.new(TRUNK.wallX - 0.56, y0 + 4.9, 155.5), Vector3.new(-1, 0, 0), 5.6, 2.1, {
			level.label .. " LEVEL  -  LADDER TRUNK",
			route,
			"DOWN: " .. below,
		}, { band = COLOR.yellow })
		stencil(f, "LadderStencil", Vector3.new(I.x1 - t - 0.06, y0 + 1.9, 149.2), Vector3.new(-1, 0, 0), 3.2, 1.3, {
			"LADDER  FR " .. frameAt(150),
			up and ("UP: " .. up.label .. "    DOWN: " .. (down and down.label or "03")) or ("DOWN: " .. down.label),
		}, { band = COLOR.yellow })

		lamp(f, "TrunkLight", Vector3.new(83, y0 + 8.8, 140), 24, 0.9)
		lamp(f, "TrunkLight", Vector3.new(83, y0 + 8.8, 158), 24, 0.9)
	end

	-- port-side rooms off the passageway on the 06, 08 and 09 levels
	local function sideRooms(k, zStart, rooms)
		local y0 = levelY(k)
		local label = ISLAND_LEVELS[k].label
		local zMid = (zStart + I.z1 - t) / 2
		wall(f, "IslandRoomWall", "Z", 73.5, zStart, I.z1 - t, y0, y0 + 9, 1, {
			doorOpening(rooms[1].door, y0, 6.5),
			doorOpening(rooms[2].door, y0, 6.5),
		}, paint, MAT.paint)
		wall(f, "IslandRoomWall", "X", zMid, I.x0 + t, 73, y0, y0 + 9, 1, nil, paint, MAT.paint)

		local spans = { { zStart, zMid - 0.5 }, { zMid + 0.5, I.z1 - t } }
		local out = {}
		for i, r in ipairs(rooms) do
			local z0, z1 = spans[i][1], spans[i][2]
			local info = register(ctx, roomInfo(label, label .. " LEVEL", r.room, z0, z1, 2 * i), Vector3.new(69, y0, (z0 + z1) / 2))
			roomDoor(ctx, f, {
				name = "Door_Island" .. label .. "_" .. i,
				pos = Vector3.new(73.5, y0, r.door),
				normal = Vector3.new(-1, 0, 0),
				hingeSide = (i == 1) and 1 or -1, -- leaves fold toward the cross bulkhead side
				style = "dogged",
			}, info)
			lamp(f, "RoomLight", Vector3.new(69.5, y0 + 8.8, (z0 + z1) / 2), 26, 0.9)
			out[i] = { z0 = z0, z1 = z1 }
		end
		return out
	end

	-- 06 level: equipment room forward, passage and two rooms aft
	local y2 = levelY(2)
	wall(f, "IslandPartition", "X", TRUNK.fwdZ, I.x0 + t, TRUNK.wallX - 0.5, y2, y2 + 9, 1, { doorOpening(77, y2, 6.5) }, paint, MAT.paint)
	roomDoor(ctx, f, {
		name = "Door_Island06_Equipment",
		pos = Vector3.new(77, y2, TRUNK.fwdZ),
		normal = Vector3.new(0, 0, -1),
		style = "dogged",
	}, records[2], { side = 1, along = Vector3.new(1, 0, 0) })
	local rooms06 = sideRooms(2, 136, {
		{ door = 142, room = { "SATCOM EQUIPMENT ROOM", "Q", "CR" } },
		{ door = 156, room = { "IC / ELECTRONICS WORKSHOP", "Q", "OE" } },
	})

	-- 08 and 09 levels: bridge forward, passage and two rooms aft
	for _, k in ipairs({ 3, 4 }) do
		local y0 = levelY(k)
		wall(f, "IslandPartition", "X", 125.5, I.x0 + t, I.x1 - t, y0, y0 + 9, 1, { doorOpening(77, y0, 6.5) }, paint, MAT.paint)
		roomDoor(ctx, f, {
			name = "Door_Island" .. ISLAND_LEVELS[k].label .. "_Bridge",
			pos = Vector3.new(77, y0, 125.5),
			normal = Vector3.new(0, 0, -1),
		}, records[k], { side = 1, along = Vector3.new(1, 0, 0) })
	end
	local rooms08 = sideRooms(3, 126, {
		{ door = 135, room = { "FLAG ADMIN OFFICE", "Q", "FLAG" } },
		{ door = 154, room = { "FLAG SIGNALS & COMMS ROOM", "C", "FLAG" } },
	})
	local rooms09 = sideRooms(4, 126, {
		{ door = 135, room = { "CHART ROOM", "C", "NAV" } },
		{ door = 154, room = { "CAPTAIN'S SEA CABIN", "L", "CO" } },
	})

	-- 04 level: flight deck chief's office in the aft port corner
	wall(f, "IslandRoomWall", "X", 150.5, I.x0 + t, 74, base, base + 9, 1, { doorOpening(70, base, 6.5) }, paint, MAT.paint)
	wall(f, "IslandRoomWall", "Z", 74.5, 150, I.z1 - t, base, base + 9, 1, nil, paint, MAT.paint)
	local chief = register(ctx, roomInfo("04", "04 LEVEL", { "FLIGHT DECK CHIEF'S OFFICE", "Q", "V-1" }, 150.5, I.z1, 2), Vector3.new(70, base, 157))
	roomDoor(ctx, f, {
		name = "Door_Island04_Chief",
		pos = Vector3.new(70, base, 150.5),
		normal = Vector3.new(0, 0, 1),
		style = "dogged",
	}, chief, { pos = Vector3.new(75.06, base + 4.5, 153), normal = Vector3.new(1, 0, 0) })
	lamp(f, "RoomLight", Vector3.new(70, base + 8.8, 157), 24, 0.9)

	-- Flight Deck Control (forward part of the 04 level)
	wall(f, "IslandLevel1Partition", "X", 121, I.x0 + t, I.x1 - t, base, base + 9, 1, { doorOpening(77, base, 6.5) }, paint, MAT.paint)
	local control = register(ctx, roomInfo("04", "04 LEVEL", { "FLIGHT DECK CONTROL", "C", "V-1" }, I.z0, 121, 0), Vector3.new(77, base, 103))
	roomDoor(ctx, f, {
		name = "Door_IslandAccess",
		pos = Vector3.new(I.x0 + t / 2, base, 140),
		normal = Vector3.new(1, 0, 0),
		wallThickness = t,
	}, records[1])
	roomDoor(ctx, f, {
		name = "Door_FlightDeckControl",
		pos = Vector3.new(77, base, 121),
		normal = Vector3.new(0, 0, -1),
	}, control, { along = Vector3.new(-1, 0, 0) })

	-- level names on the aft bulkhead of each passage
	for k, level in ipairs(ISLAND_LEVELS) do
		local y0 = levelY(k)
		stencil(f, "LevelStencil", Vector3.new(77.2, y0 + 8.35, I.z1 - t - 0.06), Vector3.new(0, 0, -1), 5.4, 1.1, {
			level.label .. " LEVEL",
			"FR " .. frameAt(I.z1),
		}, { band = COLOR.yellow })
	end

	-- room lights on the bridges and open spaces
	lamp(f, "RoomLight", Vector3.new(77, base + 8.8, 95), 34, 1, nil, "X")
	lamp(f, "RoomLight", Vector3.new(77, base + 8.8, 112), 34, 1, nil, "X")
	lamp(f, "RoomLight", Vector3.new(72, base + 8.8, 132), 30, 0.9, nil, "X")
	lamp(f, "RoomLight", Vector3.new(76, levelY(2) + 8.8, 100), 34, 1, nil, "X")
	lamp(f, "RoomLight", Vector3.new(76, levelY(2) + 8.8, 120), 34, 1, nil, "X")
	lamp(f, "RoomLight", Vector3.new(77, levelY(2) + 8.8, 150), 22, 0.8)
	for _, k in ipairs({ 3, 4 }) do
		local y0 = levelY(k)
		lamp(f, "RoomLight", Vector3.new(77, y0 + 8.8, 97), 34, 1, nil, "X")
		lamp(f, "RoomLight", Vector3.new(77, y0 + 8.8, 116), 34, 1, nil, "X")
		lamp(f, "RoomLight", Vector3.new(77, y0 + 8.8, 145), 22, 0.8)
		nightLight(f, Vector3.new(70, y0 + 8.85, 104))
		nightLight(f, Vector3.new(84, y0 + 8.85, 104))
	end
	lamp(f, "RoomLight", Vector3.new(74, levelY(5) + 8.8, 124), 34, 1, nil, "X")
	lamp(f, "RoomLight", Vector3.new(72, levelY(5) + 8.8, 148), 30, 0.9, nil, "X")
	nightLight(f, Vector3.new(68, levelY(5) + 8.85, 128))
	nightLight(f, Vector3.new(68, levelY(5) + 8.85, 140))
	nightLight(f, Vector3.new(70, base + 8.85, 103))
	nightLight(f, Vector3.new(84, base + 8.85, 103))

	-- ----- exterior doors -----
	local wy = levelY(4)
	hingedDoor(ctx, { name = "Door_BridgeWingPort", leafClear = 0.45, label = "Port Bridge Wing", class = "Z", pos = Vector3.new(I.x0 + t / 2, wy, 98), normal = Vector3.new(-1, 0, 0), wallThickness = t, hingeSide = -1, openAngle = 90 })
	hingedDoor(ctx, { name = "Door_BridgeWingStarboard", leafClear = 0.45, label = "Starboard Bridge Wing", class = "Z", pos = Vector3.new(I.x1 - t / 2, wy, 98), normal = Vector3.new(1, 0, 0), wallThickness = t, openAngle = 90 })
	hingedDoor(ctx, { name = "Door_PriFlyForward", leafClear = 0.45, label = "Open Bridge", class = "Z", pos = Vector3.new(79, levelY(5), pz0 + t / 2), normal = Vector3.new(0, 0, -1), wallThickness = t, openAngle = 90 })
	hingedDoor(ctx, { name = "Door_VulturesRow", leafClear = 0.45, label = "Vulture's Row", class = "Z", pos = Vector3.new(70, levelY(5), I.z1 - t / 2), normal = Vector3.new(0, 0, 1), wallThickness = t, openAngle = 90 })
	hingedDoor(ctx, { name = "Door_ApproachRadarPlatform", leafClear = 0.45, label = "Approach Radar Platform", class = "X", pos = Vector3.new(76, levelY(2), I.z1 - t / 2), normal = Vector3.new(0, 0, 1), wallThickness = t, openAngle = 90 })

	local doorSigns = {
		{ Vector3.new(I.x0 + t + 0.06, wy + 8.3, 102.5), Vector3.new(1, 0, 0), "PORT BRIDGE WING" },
		{ Vector3.new(I.x1 - t - 0.06, wy + 8.3, 102.5), Vector3.new(-1, 0, 0), "STBD BRIDGE WING" },
		{ Vector3.new(I.x0 - 0.06, base + 8.2, 140), Vector3.new(-1, 0, 0), "ISLAND ACCESS" },
	}
	for _, d in ipairs(doorSigns) do
		stencil(f, "DoorStencil", d[1], d[2], 6, 0.9, { d[3] }, { background = COLOR.signBlue, textColor = COLOR.white })
	end

	-- ----- bridge wings (09 level) -----
	block(f, "BridgeWingPort", 58, I.x0, wy - 0.6, wy, 87, 101, COLOR.hazeDark, MAT.plate)
	railing(f, "BridgeWingPort", {
		Vector3.new(I.x0, wy, 87),
		Vector3.new(58, wy, 87),
		Vector3.new(58, wy, 101),
		Vector3.new(I.x0, wy, 101),
	}, 3.5)
	block(f, "BridgeWingStarboard", I.x1, 97, wy - 0.6, wy, 87, 101, COLOR.hazeDark, MAT.plate)
	railing(f, "BridgeWingStarboard", {
		Vector3.new(I.x1, wy, 87),
		Vector3.new(97, wy, 87),
		Vector3.new(97, wy, 101),
		Vector3.new(I.x1, wy, 101),
	}, 3.5)
	for _, s in ipairs(SIDES) do
		local x = (s == 1) and 94.6 or 60.4
		pelorus(f, "Pelorus", Vector3.new(x, wy, 89.2))
		bigEyes(f, "BigEyes", Vector3.new(x, wy, 99.6), Vector3.new(s, 0, 0))
		prism(f, "BridgeWingBracket", Vector3.new((s == 1) and I.x1 or I.x0, wy - 0.6, 94), Vector3.new(((s == 1) and 97 or 58) - ((s == 1) and I.x1 or I.x0), 0, 0) * 0.92, Vector3.new(0, -4, 0), 1)
	end

	-- ----- open bridge (roof of the navigation bridge) and the roof -----
	railing(f, "OpenBridgeRail", {
		Vector3.new(I.x0 + 0.5, levelY(5), pz0 - 2),
		Vector3.new(I.x0 + 0.5, levelY(5), I.z0 + 0.5),
		Vector3.new(I.x1 - 0.5, levelY(5), I.z0 + 0.5),
		Vector3.new(I.x1 - 0.5, levelY(5), pz0 - 2),
	}, 3.5)

	inclinedLadder(ctx, { name = "IslandRoofLadder", x = 87, zFoot = pz0 - run, yFoot = levelY(5), yTop = roofY, dir = 1 })
	stencil(f, "LadderStencil", Vector3.new(82, levelY(5) + 1.6, pz0 - 0.06), Vector3.new(0, 0, -1), 3.4, 1.2, {
		"LADDER TO ISLAND ROOF",
		"MAST - AUTHORIZED ONLY",
	}, { band = COLOR.yellow })

	railing(f, "RoofRail", {
		Vector3.new(85, roofY, pz0 + 0.3),
		Vector3.new(px0 + 0.3, roofY, pz0 + 0.3),
		Vector3.new(px0 + 0.3, roofY, I.z1 - 0.3),
		Vector3.new(I.x1 - 0.3, roofY, I.z1 - 0.3),
		Vector3.new(I.x1 - 0.3, roofY, pz0 + 0.3),
		Vector3.new(89, roofY, pz0 + 0.3),
	}, 3.5)

	-- vulture's row: open gallery aft of Pri-Fly
	block(f, "VulturesRow", px0, 82, levelY(5) - 0.6, levelY(5), I.z1, I.z1 + 6, COLOR.hazeDark, MAT.plate)
	railing(f, "VulturesRowRail", {
		Vector3.new(px0 + 0.3, levelY(5), I.z1),
		Vector3.new(px0 + 0.3, levelY(5), I.z1 + 5.7),
		Vector3.new(81.7, levelY(5), I.z1 + 5.7),
		Vector3.new(81.7, levelY(5), I.z1),
	}, 3.5)
	for _, x in ipairs({ 63, 79 }) do
		prism(f, "VulturesRowBracket", Vector3.new(x, levelY(5) - 0.6, I.z1), Vector3.new(0, 0, 5.5), Vector3.new(0, -4, 0), 0.8)
	end
	stencil(f, "DoorStencil", Vector3.new(76.5, levelY(5) + 1.6, I.z1 + 0.06), Vector3.new(0, 0, 1), 4.6, 0.9, { "VULTURE'S ROW" }, { background = COLOR.signBlue, textColor = COLOR.white })

	-- approach radar platform on the 06 level, aft, with a ladder from the flight deck
	local py = levelY(2)
	block(f, "ApproachRadarPlatform", 68, 86.5, py - 0.6, py, I.z1, I.z1 + 6, COLOR.hazeDark, MAT.plate)
	railing(f, "ApproachRadarRail", {
		Vector3.new(82.7, py, I.z1 + 5.7),
		Vector3.new(68.3, py, I.z1 + 5.7),
		Vector3.new(68.3, py, I.z1),
	}, 3.2)
	railing(f, "ApproachRadarRail", {
		Vector3.new(86.2, py, I.z1 + 5.7),
		Vector3.new(86.2, py, I.z1),
	}, 3.2)
	for _, x in ipairs({ 70, 84 }) do
		prism(f, "ApproachRadarBracket", Vector3.new(x, py - 0.6, I.z1), Vector3.new(0, 0, 5.5), Vector3.new(0, -4, 0), 0.8)
	end
	inclinedLadder(ctx, { name = "ApproachRadarLadder", x = 84.5, zFoot = I.z1 + 6 + run, yFoot = base, yTop = py, dir = -1 })

	-- ----- hull number, jet blast warning, small antennas, piping -----
	islandNumber(f, "IslandNumberPort", Vector3.new(I.x0 - 0.07, 66.8, 122), Vector3.new(-1, 0, 0), 26, 15)
	islandNumber(f, "IslandNumberStarboard", Vector3.new(I.x1 + 0.07, 66.8, 122), Vector3.new(1, 0, 0), 26, 15)
	local orange = Color3.fromRGB(236, 150, 30)
	for _, s in ipairs(SIDES) do
		local x = (s == 1) and (I.x1 + 0.07) or (I.x0 - 0.07)
		local z = (s == 1) and 104 or 104
		stencil(f, "JetBlastWarning", Vector3.new(x, 66.2, z), Vector3.new(s, 0, 0), 6.4, 9, {
			{ "BEWARE OF", orange },
			{ "JET BLAST", orange },
			{ "PROPELLERS", orange },
			{ "AND ROTORS", orange },
		}, { transparent = true, range = 300 })
	end

	if CONFIG.build.hullDetail then
		-- small antenna domes on brackets, port side aft of the number
		for _, d in ipairs({ { 143, 67.5 }, { 150.5, 64.5 } }) do
			local z, y = d[1], d[2]
			decor(block(f, "AntennaBracket", I.x0 - 1.6, I.x0, y - 1.2, y - 0.8, z - 0.8, z + 0.8, COLOR.hazeDark))
			decor(ball(f, "SmallAntennaDome", Vector3.new(I.x0 - 1.6, y, z), 2.2, COLOR.radome, MAT.smooth))
			decor(cyl(f, "SmallAntennaDome", Vector3.new(I.x0 - 1.6, y - 0.9, z), Vector3.new(I.x0 - 1.6, y, z), 2.2, COLOR.radome, MAT.smooth))
		end

		-- vertical piping and cable runs
		for _, p in ipairs({ { I.x1 + 0.35, 92 }, { I.x1 + 0.35, 94 }, { I.x1 + 0.35, 140 } }) do
			decor(cyl(f, "IslandPipe", Vector3.new(p[1], base, p[2]), Vector3.new(p[1], levelY(5), p[2]), 0.6, COLOR.hazeDark))
		end
		for _, x in ipairs({ 65.5, 88.5 }) do
			decor(cyl(f, "IslandPipe", Vector3.new(x, base, I.z1 + 0.35), Vector3.new(x, roofY, I.z1 + 0.35), 0.6, COLOR.hazeDark))
		end
		decor(block(f, "CableTray", I.x1, I.x1 + 0.4, levelY(4) - 1.6, levelY(4) - 1.1, 86, 164, COLOR.hazeDark))

		-- louvered vents and junction boxes
		for _, z in ipairs({ 124, 129.5 }) do
			decor(block(f, "VentBox", I.x0 - 0.8, I.x0, base + 3, base + 6.5, z - 2, z + 2, COLOR.hazeDark))
			for k = 0, 4 do
				decor(block(f, "VentLouver", I.x0 - 0.95, I.x0 - 0.8, base + 3.4 + k * 0.65, base + 3.6 + k * 0.65, z - 1.8, z + 1.8, COLOR.dark))
			end
		end
		for _, z in ipairs({ 150, 158 }) do
			decor(block(f, "JunctionBox", I.x1, I.x1 + 0.6, base + 2.5, base + 4.5, z - 0.8, z + 0.8, COLOR.hazeDark))
		end
	end

	-- ----- fittings, consoles and chairs -----
	if CONFIG.build.consoles then
		local fwd = Vector3.new(0, 0, -1)
		local aft = Vector3.new(0, 0, 1)
		local port = Vector3.new(-1, 0, 0)
		local stbd = Vector3.new(1, 0, 0)

		-- 04 Flight Deck Control: the Ouija board, the handler and his crew
		plotTable(f, "OuijaBoard", 73, 81, 98, 108, base, { "SPOT: 12 FWD   8 AFT   6 HANGAR", "NEXT LAUNCH 14:30", title = "FLIGHT DECK STATUS BOARD (OUIJA BOARD)" })
		chair(f, { name = "HandlerChair", pos = Vector3.new(77, base, 109.9), facing = fwd, raised = true, label = "HANDLER" })
		chair(f, { name = "FDCChair", pos = Vector3.new(71.4, base, 103), facing = stbd })
		chair(f, { name = "FDCChair", pos = Vector3.new(82.6, base, 103), facing = port })
		console(ctx, f, { name = "DeckStatusConsole", station = "FLIGHT DECK CONTROL", kind = "flight", title = "DECK STATUS", pos = Vector3.new(70, base, 90.4), facing = fwd, chair = true })
		console(ctx, f, { name = "HandlerConsole", station = "FLIGHT DECK CONTROL", kind = "board", title = "AIRCRAFT SPOT / FUEL", pos = Vector3.new(84, base, 90.4), facing = fwd, chair = true })
		wallScreen(f, "FDCStatusBoard", Vector3.new(I.x1 - t - 0.12, base + 4.6, 106), port, 10, 3.6, "board", "AIRCRAFT ON DECK")
		wallScreen(f, "FDCWindBoard", Vector3.new(I.x1 - t - 0.12, base + 4.6, 95), port, 6, 3.6, "wind", "WIND / RECOVERY")

		-- 04 island access: lockers, bench, float coats, safety signs
		lockers(f, "GearLockers", 79.6, I.x1 - t, 121.5, 122.9, base, 7, aft, 6)
		block(f, "Bench", I.x0 + t, I.x0 + t + 1.4, base, base + 1.6, 124, 133.5, COLOR.console, MAT.paint)
		floatCoatRack(f, "FloatCoats", I.x1 - t - 0.2, 124.5, 134.5, base, -1)
		stencil(f, "SafetyStencil", Vector3.new(I.x0 + t + 0.06, base + 5, 128.8), stbd, 7, 2.2, {
			{ "FLIGHT DECK", COLOR.red },
			"CRANIAL, GOGGLES AND FLOAT COAT",
			"REQUIRED BEYOND THIS POINT",
		}, { band = COLOR.red })
		decor(cyl(f, "FireExtinguisher", Vector3.new(I.x0 + t + 0.5, base, 146), Vector3.new(I.x0 + t + 0.5, base + 2.2, 146), 0.7, COLOR.red, MAT.smooth))

		-- 04 flight deck chief's office
		block(f, "Desk", I.x0 + t, I.x0 + t + 2.4, base, base + 2.6, 156, 161, COLOR.console, MAT.paint)
		chair(f, { name = "ChiefChair", pos = Vector3.new(69.4, base, 158.5), facing = port })
		wallScreen(f, "ChiefStatusBoard", Vector3.new(74 - 0.12, base + 4.6, 157), port, 6, 3, "board", "DECK SPOT")

		-- 06 equipment room: radar and air ops electronics cabinets
		local y2r = levelY(2)
		local racks = { "SPS-48E", "SPS-49", "SPN-46", "SPN-43", "TACAN", "IFF / AIMS", "CEC", "LINK 16", "SATCOM", "SPQ-9B", "ICLS", "NTDS" }
		cabinetRow(f, "EquipmentCabinet", I.x0 + t, I.x0 + t + 2, 88, 133, y2r, 7, 1, racks)
		cabinetRow(f, "EquipmentCabinet", 72, 74, 90, 129, y2r, 7, -1, racks)
		cabinetRow(f, "EquipmentCabinet", 74, 76, 90, 129, y2r, 7, 1, racks)
		cabinetRow(f, "EquipmentCabinet", 80.5, 82.5, 90, 129, y2r, 7, -1, racks)

		-- 06 satcom room and workshop
		cabinetRow(f, "SatcomCabinet", I.x0 + t, I.x0 + t + 2, rooms06[1].z0 + 0.5, rooms06[1].z1 - 0.5, y2r, 7, 1, { "WSC-6 SHF", "USC-38 EHF", "MUOS UHF", "INMARSAT", "CWSP", "GBS" }, 4.4)
		local ws = rooms06[2] -- door swings over z 153.6 .. 158.4
		block(f, "Workbench", I.x0 + t, I.x0 + t + 2.4, y2r, y2r + 3, ws.z1 - 4.6, ws.z1 - 0.3, COLOR.console, MAT.paint)
		decor(block(f, "ToolBoard", I.x0 + t, I.x0 + t + 0.2, y2r + 3.6, y2r + 6.6, ws.z1 - 4.6, ws.z1 - 0.3, Color3.fromRGB(70, 74, 70), MAT.paint))
		chair(f, { name = "WorkbenchStool", pos = Vector3.new(69.8, y2r, ws.z1 - 2.4), facing = port })
		cabinetRow(f, "WorkshopCabinet", I.x0 + t, I.x0 + t + 2, ws.z0 + 0.3, ws.z0 + 2.9, y2r, 6, 1, { "TEST EQUIPMENT" }, 2.6)

		-- 08 Flag Bridge
		local y3 = levelY(3)
		console(ctx, f, { name = "FlagPlotConsole", station = "FLAG BRIDGE", kind = "chart", title = "TACTICAL PLOT", pos = Vector3.new(70.5, y3, 91), facing = fwd })
		console(ctx, f, { name = "FlagRadarConsole", station = "FLAG BRIDGE", kind = "radar", title = "SPS-48E AIR SEARCH", pos = Vector3.new(74.5, y3, 91), facing = fwd })
		console(ctx, f, { name = "FlagStatusConsole", station = "FLAG BRIDGE", kind = "status", title = "STRIKE GROUP STATUS", pos = Vector3.new(79, y3, 91), facing = fwd })
		console(ctx, f, { name = "FlagCommsConsole", station = "FLAG BRIDGE", kind = "comms", title = "FLAG COMMUNICATIONS", pos = Vector3.new(83.5, y3, 91), facing = fwd })
		chair(f, { name = "AdmiralChair", pos = Vector3.new(67.4, y3, 94.5), facing = fwd, raised = true, label = "ADMIRAL" })
		plotTable(f, "FlagPlotTable", 72, 80, 104, 112, y3, { "CVN 72   CG 52   DDG 108   DDG 112", "PIM 270 / 18 KT", title = "STRIKE GROUP DISPOSITION" })
		wallScreen(f, "FlagWallDisplay", Vector3.new(I.x1 - t - 0.12, y3 + 4.6, 116), port, 10, 4, "chart", "COMMON TACTICAL PICTURE")
		overheadRepeater(f, "FlagRepeater", Vector3.new(77, y3 + 8.05, 88.6), aft, 17, y3 + 9, {
			{ "HDG", "270" },
			{ "SPD", "18.0" },
			{ "WIND", "350R 24" },
			{ "FLT OPS", "GREEN" },
			{ "TIME", "1420Z" },
		})

		-- 08 flag admin office and flag signals / comms room
		for _, z in ipairs({ rooms08[1].z0 + 1.5, rooms08[1].z1 - 5.5 }) do
			block(f, "Desk", I.x0 + t, I.x0 + t + 2.4, y3, y3 + 2.6, z, z + 4, COLOR.console, MAT.paint)
			chair(f, { name = "OfficeChair", pos = Vector3.new(69.4, y3, z + 2), facing = port })
		end
		lockers(f, "FileCabinets", 71, 73, rooms08[1].z0 + 0.2, rooms08[1].z0 + 4.5, y3, 4.5, port, 2)
		console(ctx, f, { name = "FlagCommsConsole", station = "FLAG SIGNALS & COMMS ROOM", kind = "comms", title = "FLAG RADIO 1", pos = Vector3.new(70.8, y3, rooms08[2].z0 + 3), facing = stbd, chair = true })
		console(ctx, f, { name = "FlagCommsConsole", station = "FLAG SIGNALS & COMMS ROOM", kind = "comms", title = "FLAG RADIO 2", pos = Vector3.new(70.8, y3, rooms08[2].z1 - 3), facing = stbd, chair = true })

		-- 09 Navigation Bridge
		local y4 = levelY(4)
		console(ctx, f, { name = "NavRadarConsole", station = "NAVIGATION BRIDGE", kind = "radar", title = "SPS-73 SURFACE SEARCH", pos = Vector3.new(69.5, y4, 91), facing = fwd })
		console(ctx, f, { name = "LeeHelmConsole", station = "NAVIGATION BRIDGE", kind = "engine", title = "LEE HELM - ENGINE ORDERS", pos = Vector3.new(73.3, y4, 91), facing = fwd })
		console(ctx, f, { name = "HelmConsole", station = "NAVIGATION BRIDGE", kind = "helm", title = "HELM", pos = Vector3.new(77, y4, 91), facing = fwd })
		console(ctx, f, { name = "NavigationConsole", station = "NAVIGATION BRIDGE", kind = "chart", title = "ECDIS-N NAVIGATION", pos = Vector3.new(80.7, y4, 91), facing = fwd })
		console(ctx, f, { name = "ShipStatusConsole", station = "NAVIGATION BRIDGE", kind = "status", title = "SHIP STATUS", pos = Vector3.new(84.5, y4, 91), facing = fwd })
		chair(f, { name = "CaptainChair", pos = Vector3.new(67.4, y4, 94.4), facing = fwd, raised = true, label = "CAPTAIN" })
		lectern(f, "OODStation", Vector3.new(79, y4, 99.5), fwd, "OFFICER OF THE DECK", { "STANDING ORDERS", "NIGHT ORDERS", "DECK LOG" })
		lectern(f, "ConningStation", Vector3.new(74, y4, 99.5), fwd, "CONNING OFFICER", { "ORDERED COURSE 270", "ORDERED SPEED 18 KT", "STANDARD RUDDER 15" })
		block(f, "QuartermasterDesk", 84.5, I.x1 - t, y4, y4 + 3, 107, 115, COLOR.console, MAT.paint)
		lectern(f, "QuartermasterLog", Vector3.new(83.3, y4, 111), stbd, "QUARTERMASTER OF THE WATCH", { "SHIP'S DECK LOG", "POSITION 1400: 32-41N 117-22W", "BAROMETER 1016" })
		overheadRepeater(f, "BridgeRepeater", Vector3.new(77, y4 + 8.05, 88.6), aft, 17, y4 + 9, {
			{ "GYRO HDG", "270.0" },
			{ "SPEED", "18.0 KT" },
			{ "RUDDER", "0" },
			{ "REL WIND", "350R 24" },
			{ "DEPTH", "2400 FM" },
			{ "TIME", "1420Z" },
		})

		-- 09 chart room and the captain's sea cabin
		local cr, sc = rooms09[1], rooms09[2]
		plotTable(f, "ChartRoomTable", 66.2, 71.6, cr.z1 - 5.4, cr.z1 - 0.5, y4, { "NAVIGATION CHARTS", "TRACK 270", title = "CHART ROOM" })
		cabinetRow(f, "ChartDrawers", I.x0 + t, I.x0 + t + 2, cr.z0 + 0.5, cr.z0 + 5, y4, 3.2, 1, { "CHARTS 1-40", "CHARTS 41-80" }, 2.2)
		console(ctx, f, { name = "ChartRoomConsole", station = "CHART ROOM", kind = "chart", title = "GPS / NAV PLOT", pos = Vector3.new(70.8, y4, cr.z0 + 2.2), facing = stbd, chair = true })
		block(f, "BunkFrame", I.x0 + t, I.x0 + t + 3, y4, y4 + 1.6, sc.z1 - 7.5, sc.z1 - 0.2, Color3.fromRGB(110, 112, 108), MAT.paint)
		decor(block(f, "Mattress", I.x0 + t + 0.1, I.x0 + t + 2.9, y4 + 1.6, y4 + 2.1, sc.z1 - 7.4, sc.z1 - 0.3, COLOR.signBlue, Enum.Material.Fabric))
		decor(block(f, "Pillow", I.x0 + t + 0.4, I.x0 + t + 2.6, y4 + 2.1, y4 + 2.5, sc.z1 - 1.8, sc.z1 - 0.5, COLOR.white, Enum.Material.Fabric))
		block(f, "Desk", I.x0 + t, I.x0 + t + 2.4, y4, y4 + 2.6, sc.z0 + 1, sc.z0 + 5, Color3.fromRGB(92, 70, 52), Enum.Material.Wood)
		chair(f, { name = "SeaCabinChair", pos = Vector3.new(69.4, y4, sc.z0 + 3), facing = port })
		lockers(f, "CabinLocker", 71, 73, sc.z1 - 3.5, sc.z1 - 0.2, y4, 7, port, 1)
		wallScreen(f, "SeaCabinRepeater", Vector3.new(73 - 0.12, y4 + 5, sc.z0 + 3), port, 3, 2, "helm", "BRIDGE REPEATER")

		-- 010 Primary Flight Control
		local y5 = levelY(5)
		local pxc = 64.4
		console(ctx, f, { name = "AirBossConsole", station = "PRIMARY FLIGHT CONTROL", kind = "flight", title = "AIR BOSS - LAUNCH", pos = Vector3.new(pxc, y5, 121), facing = port, width = 3.6, chair = "raised", chairLabel = "AIR BOSS" })
		console(ctx, f, { name = "MiniBossConsole", station = "PRIMARY FLIGHT CONTROL", kind = "flight", title = "MINI BOSS - RECOVERY", pos = Vector3.new(pxc, y5, 125.5), facing = port, width = 3.6, chair = "raised", chairLabel = "MINI BOSS" })
		console(ctx, f, { name = "PriFlyRadarConsole", station = "PRIMARY FLIGHT CONTROL", kind = "radar", title = "SPN-43 MARSHAL", pos = Vector3.new(pxc, y5, 130), facing = port, width = 3.6, chair = true })
		console(ctx, f, { name = "PriFlyCommsConsole", station = "PRIMARY FLIGHT CONTROL", kind = "comms", title = "FLIGHT DECK COMMS", pos = Vector3.new(pxc, y5, 134.5), facing = port, width = 3.6, chair = true })
		console(ctx, f, { name = "ArrestingGearConsole", station = "PRIMARY FLIGHT CONTROL", kind = "arresting", title = "ARRESTING GEAR", pos = Vector3.new(pxc, y5, 139), facing = port, width = 3.6, chair = true })
		console(ctx, f, { name = "LensConsole", station = "PRIMARY FLIGHT CONTROL", kind = "lens", title = "LENS / LANDING AIDS", pos = Vector3.new(pxc, y5, 143.5), facing = port, width = 3.6, chair = true })
		overheadRepeater(f, "PriFlyRepeater", Vector3.new(62.3, y5 + 8.05, 132), stbd, 24, y5 + 9, {
			{ "WIND", "350R 24" },
			{ "DECK", "GREEN" },
			{ "STATUS", "RECOVERY" },
			{ "NEXT EVENT", "1430" },
			{ "BINGO", "4.2" },
		})
		bigEyes(f, "PriFlyBinoculars", Vector3.new(62.4, y5, 116.5), port)
		bigEyes(f, "PriFlyBinoculars", Vector3.new(62.4, y5, 150), port)
		wallScreen(f, "PriFlyPlatMonitor", Vector3.new(I.x1 - t - 0.12, y5 + 4.6, 120), port, 6, 3.6, "tv", "PLAT CAMERA")
		wallScreen(f, "PriFlyWindDisplay", Vector3.new(I.x1 - t - 0.12, y5 + 4.6, 128), port, 6, 3.6, "wind", "WIND OVER DECK")
	end

	if CONFIG.build.deckLights then
		-- navigation side lights: red to port, green to starboard
		glow(f, "SideLightPort", Vector3.new(57.6, wy + 1.5, 94), Vector3.new(0.6, 1, 1), COLOR.red)
		glow(f, "SideLightStarboard", Vector3.new(97.4, wy + 1.5, 94), Vector3.new(0.6, 1, 1), COLOR.green)

		-- flight deck floodlights
		-- under the Pri-Fly overhang, looking down at the landing area
		for _, z in ipairs({ 118, 132, 146, 160 }) do
			local pos = Vector3.new(61.5, levelY(5) - 1.7, z)
			local flood = make(f, "Part", {
				Name = "DeckFloodlight",
				Size = Vector3.new(1.4, 1, 1),
				CFrame = CFrame.lookAt(pos, Vector3.new(-10, base, z)),
				Color = COLOR.lightWarm,
				Material = MAT.neon,
			})
			decor(flood)

			local light = Instance.new("SpotLight")
			light.Face = Enum.NormalId.Front
			light.Angle = 80
			light.Range = 60
			light.Brightness = 2.5
			light.Color = COLOR.lightWarm
			light.Shadows = false
			light.Parent = flood
		end
	end
end

-- =============================================================
-- CONTROL ROOMS ON THE 03 GALLERY DECK
-- =============================================================
-- Consoles along the outboard bulkhead, a status display wall on the aft
-- bulkhead and, in the bigger spaces, a plotting table in the middle.

local CONTROL_ROOMS = {
	["COMBAT DIRECTION CENTER (CDC)"] = { tag = "CDC", consoles = { "radar", "radar", "radar", "status", "comms", "chart" }, wall = { "radar", "chart", "status" }, table = "AIR PICTURE" },
	["TACTICAL FLAG COMMAND CENTER (TFCC)"] = { tag = "TFCC", consoles = { "radar", "radar", "chart", "status", "comms", "radar" }, wall = { "chart", "radar", "status" }, table = "SURFACE PICTURE" },
	["CARRIER INTELLIGENCE CENTER (CVIC)"] = { tag = "CVIC", consoles = { "chart", "status", "comms", "chart", "status", "comms" }, wall = { "chart", "tv", "status" }, table = "TARGET FOLDERS" },
	["SUPPLEMENTARY PLOT (SUPPLOT)"] = { tag = "SUPPLOT", consoles = { "chart", "radar", "status", "comms" }, wall = { "chart", "status" } },
	["FLAG PLOT (TFCC)"] = { tag = "TFCC", consoles = { "chart", "radar", "status", "comms", "chart", "status" }, wall = { "chart", "radar", "status" }, table = "TASK FORCE PLOT" },
	["STRIKE OPERATIONS"] = { tag = "STRIKE OPS", consoles = { "chart", "status", "board", "comms" }, wall = { "board", "chart" }, table = "AIR PLAN" },
	["AIR TRAFFIC CONTROL CENTER (CATCC)"] = { tag = "CATCC", consoles = { "radar", "radar", "radar", "lens", "radar", "comms" }, wall = { "board", "radar", "wind" } },
	["AIR OPERATIONS"] = { tag = "AIR OPS", consoles = { "board", "flight", "status", "comms" }, wall = { "board", "board", "wind" }, table = "AIR PLAN" },
	["MAIN COMMUNICATIONS"] = { tag = "RADIO", consoles = { "comms", "comms", "comms", "comms", "status", "comms" }, wall = { "comms", "status" } },
	["MESSAGE CENTER"] = { tag = "MSG CTR", consoles = { "comms", "status", "comms", "comms" }, wall = { "comms" } },
	["PLAT / ILARTS CONTROL ROOM"] = { tag = "PLAT", consoles = { "tv", "tv", "lens", "tv" }, wall = { "tv", "tv", "tv" } },
	["BOW CATAPULT CONTROL STATION"] = { tag = "CAT 1/2", consoles = { "flight", "wind", "flight", "status" }, wall = { "flight", "wind" } },
	["WAIST CATAPULT CONTROL STATION"] = { tag = "CAT 3/4", consoles = { "flight", "wind", "flight", "status" }, wall = { "flight", "wind" } },
	-- engineering control spaces on the lower decks
	["NO. 1 REACTOR CONTROL ROOM"] = { tag = "RX 1", consoles = { "engine", "status", "engine", "engine", "status", "comms" }, wall = { "engine", "status", "engine" } },
	["NO. 2 REACTOR CONTROL ROOM"] = { tag = "RX 2", consoles = { "engine", "status", "engine", "engine", "status", "comms" }, wall = { "engine", "status", "engine" } },
	["NO. 1 MAIN ENGINE CONTROL"] = { tag = "MEC 1", consoles = { "engine", "engine", "status", "comms" }, wall = { "engine", "status" } },
	["NO. 2 MAIN ENGINE CONTROL"] = { tag = "MEC 2", consoles = { "engine", "engine", "status", "comms" }, wall = { "engine", "status" } },
	["CENTRAL CONTROL STATION"] = { tag = "CCS", consoles = { "engine", "status", "comms", "engine", "status", "comms" }, wall = { "status", "engine", "status" } },
	["DAMAGE CONTROL CENTRAL"] = { tag = "DCC", consoles = { "status", "comms", "status", "comms" }, wall = { "status", "status" }, table = "DC PLOT" },
}

local KIND_TITLE = {
	radar = "RADAR",
	chart = "PLOT",
	status = "STATUS",
	comms = "COMMS",
	flight = "FLIGHT OPS",
	board = "AIR PLAN",
	wind = "WIND / ENV",
	lens = "LANDING AIDS",
	tv = "CCTV",
	arresting = "ARRESTING GEAR",
	engine = "ENGINEERING",
	helm = "HELM",
}

local function furnishControlRooms(ctx)
	local f = ctx.folders.GalleryDeck
	for name, spec in pairs(CONTROL_ROOMS) do
		local r = ctx.rooms[name]
		if r then
			local s = r.side
			local facing = Vector3.new(s, 0, 0)
			local operatorX = s * (r.outer - 2.4)
			local zc = (r.z0 + r.z1) / 2
			local count = #spec.consoles
			for k, kind in ipairs(spec.consoles) do
				local z = zc + (k - (count + 1) / 2) * 4.4
				console(ctx, f, {
					name = "Console",
					station = name,
					kind = kind,
					title = spec.tag .. " " .. k .. " - " .. KIND_TITLE[kind],
					pos = Vector3.new(operatorX, r.floor, z),
					facing = facing,
					chair = true,
				})
			end

			-- display wall on the aft bulkhead
			local width = r.outer - r.inner
			local screens = #spec.wall
			local each = math.min(5, (width - 3) / screens - 0.4)
			local xMid = s * (r.inner + r.outer) / 2
			for k, kind in ipairs(spec.wall) do
				local x = xMid + s * (k - (screens + 1) / 2) * (each + 0.4)
				wallScreen(f, "DisplayWall", Vector3.new(x, r.floor + 4.3, r.z1 - 0.12), Vector3.new(0, 0, -1), each, 3, kind, spec.tag .. " " .. KIND_TITLE[kind])
			end

			-- plotting table in the middle (clear of the door swing)
			local tableStart = r.inner + ((r.door == "passage") and 6 or 2) -- clear of the door swing
			if spec.table and r.outer - 5 > tableStart + 7 then
				local xa, xb = s * tableStart, s * (tableStart + 7)
				plotTable(f, "PlotTable", math.min(xa, xb), math.max(xa, xb), zc + 8, zc + 18, r.floor, { spec.tag, "WATCH SECTION 2", title = spec.table })
			end
		end
	end
end


-- =============================================================
-- RADARS, MAST, ANTENNAS
-- =============================================================

local function tagRadar(part, radarType)
	part:SetAttribute("RadarType", radarType)
	CollectionService:AddTag(part, "CarrierRadar")
end

-- Makes an antenna turn. `parts` ride on a rotor that is joined to `base`
-- (a fixed part) by a Motor6D named "Spin", tagged "CarrierRadarSpin".
-- The CarrierRadars script turns it:  Spin.C0 = BaseC0 * CFrame.Angles(0, a, 0)
local function spinAntenna(base, pivot, rpm, radarType, parts)
	local rotor = make(base.Parent, "Part", {
		Name = "RadarRotor",
		Size = Vector3.new(0.6, 0.6, 0.6),
		CFrame = CFrame.new(pivot),
		Transparency = 1,
	})
	local function ride(part)
		part.Anchored = false
		part.CanCollide = false
		part.Massless = true
		part:SetAttribute("Moving", true)
	end
	ride(rotor)
	for _, item in ipairs(parts) do
		local list = item:IsA("BasePart") and { item } or item:GetDescendants()
		for _, part in ipairs(list) do
			if part:IsA("BasePart") then
				ride(part)
				weldTo(rotor, part)
			end
		end
	end

	local motor = Instance.new("Motor6D")
	motor.Name = "Spin"
	motor.Part0 = base
	motor.Part1 = rotor
	local c0 = base.CFrame:ToObjectSpace(CFrame.new(pivot))
	motor.C0 = c0
	motor.C1 = CFrame.new()
	motor:SetAttribute("BaseC0", c0)
	motor:SetAttribute("RPM", rpm)
	motor:SetAttribute("RadarType", radarType)
	motor.Parent = base
	CollectionService:AddTag(motor, "CarrierRadarSpin")
	return motor
end

-- Everything added to `folder` since it had `count` children.
local function addedSince(folder, count)
	local list = {}
	local children = folder:GetChildren()
	for i = count + 1, #children do
		table.insert(list, children[i])
	end
	return list
end

-- Open-lattice reflector (AN/SPS-49 style): ribs and rails on a curve.
-- center = middle of the reflector, facing = direction the beam points.
local function latticeReflector(parent, name, center, facing, width, height)
	local model = atomic(Instance.new("Model"))
	model.Name = name
	model.Parent = parent

	local right = UP:Cross(-facing).Unit
	local radius = width * 0.95
	local halfAngle = (width / 2) / radius
	local ribs = 9
	local rows = 6
	local points = {}
	for i = 0, ribs - 1 do
		local a = -halfAngle + 2 * halfAngle * i / (ribs - 1)
		points[i + 1] = center + right * (radius * math.sin(a)) + facing * (radius * (1 - math.cos(a)))
	end

	local tilt = facing * 0.6 -- the top leans back a little
	local central
	for i, p in ipairs(points) do
		local rib = decor(beam(model, "Rib", p - UP * (height / 2) + tilt, p + UP * (height / 2) - tilt, 0.22, 0.22, COLOR.dark))
		if i == math.ceil(ribs / 2) then
			central = rib
		end
	end
	for r = 0, rows - 1 do
		local f = r / (rows - 1)
		local dy = -height / 2 + height * f
		local shift = tilt * (1 - 2 * f)
		for i = 1, #points - 1 do
			decor(beam(model, "Rail", points[i] + UP * dy + shift, points[i + 1] + UP * dy + shift, 0.16, 0.16, COLOR.dark))
		end
	end
	-- diagonal bracing on the back
	for i = 1, #points - 1, 2 do
		decor(beam(model, "Brace", points[i] - UP * (height / 2) + tilt - facing * 0.3, points[i + 1] + UP * (height / 2) - tilt - facing * 0.3, 0.12, 0.12, COLOR.dark))
	end

	-- feed horn on a boom in front of the reflector
	local feed = center + facing * 6
	decor(beam(model, "FeedBoom", center + facing * 0.4 - UP * (height / 2 - 0.4), feed - UP * 0.4, 0.3, 0.3, COLOR.hazeDark))
	decor(beam(model, "FeedBoom", center + facing * 0.4 + UP * (height / 2 - 0.4), feed + UP * 0.4, 0.3, 0.3, COLOR.hazeDark))
	decor(make(model, "Part", {
		Name = "FeedHorn",
		Size = Vector3.new(1.6, 1, 1.2),
		CFrame = facingFrame(feed, -facing),
		Color = COLOR.hazeDark,
	}))

	model:SetAttribute("RadarType", "SPS-49")
	tagRadar(central, "SPS-49")
	return model
end

-- Parabolic dish antenna (approach radars) facing `facing`.
local function dishAntenna(parent, name, base, facing, diameter, postHeight)
	cyl(parent, name .. "Post", base, base + UP * postHeight, 0.8, COLOR.hazeDark)
	local hub = base + UP * (postHeight + diameter / 2 + 0.2)
	decor(block(parent, name .. "Yoke", hub.X - 0.4, hub.X + 0.4, base.Y + postHeight, hub.Y, hub.Z - 0.4, hub.Z + 0.4, COLOR.hazeDark))
	-- dish: a shallow stack of discs, widest at the rim
	local steps = { { 0, 0.45 }, { 0.25, 0.75 }, { 0.5, 1 } }
	for _, s in ipairs(steps) do
		local c = hub + facing * s[1]
		decor(cyl(parent, name .. "Dish", c, c + facing * 0.25, diameter * s[2], COLOR.radome, MAT.smooth))
	end
	-- feed on three struts
	local feed = hub + facing * (diameter * 0.45)
	local across = UP:Cross(facing)
	for _, off in ipairs({ UP, across * 0.87 - UP * 0.5, -across * 0.87 - UP * 0.5 }) do
		decor(cyl(parent, name .. "Strut", hub + facing * 0.7 + off * (diameter * 0.45), feed, 0.12, COLOR.dark))
	end
	decor(ball(parent, name .. "Feed", feed, 0.5, COLOR.dark))
	return hub
end

local function buildRadars(ctx)
	local f = ctx.folders.Radars
	local I = ISLAND
	local roof = Y.flight + 5 * I.level -- top of Pri-Fly
	local navRoof = Y.flight + 4 * I.level -- open bridge (roof of the navigation bridge)
	local mastTop = Y.keel + CONFIG.keelToMast

	-- =========================================================
	-- MAIN MAST
	-- =========================================================
	-- Tapered, plated lower mast; a long lower yardarm platform on struts;
	-- a circular platform; an equipment platform; the upper yardarm
	-- platform; then the topmast with the navigation radar and TACAN.
	local mx, mz = 77, 139
	local lowTop = 126
	local wb, wt = 3.6, 2.2 -- half widths at the foot and the top of the lower mast

	block(f, "MastLower", mx - wt, mx + wt, roof, lowTop, mz - wt, mz + wt, COLOR.haze)
	for _, d in ipairs({ Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }) do
		prism(f, "MastTaper", Vector3.new(mx, roof, mz) + d * wt, d * (wb - wt), UP * (lowTop - roof), wt * 2, COLOR.haze)
	end
	for y = roof + 5, lowTop - 2, 5 do
		local half = wt + (wb - wt) * (lowTop - y) / (lowTop - roof) + 0.1
		decor(block(f, "MastBand", mx - half, mx + half, y - 0.2, y + 0.2, mz - half, mz + half, COLOR.hazeDark))
	end
	block(f, "MastUpper", mx - 1.6, mx + 1.6, lowTop, 135, mz - 1.6, mz + 1.6, COLOR.haze)

	-- lower yardarm platform (y 118.6), long fore and aft
	local lowY = 118.6
	slab(f, "MastLowerPlatform", mx - 4, mx + 9, mz - 14, mz + 14, lowY, 0.6, {
		{ x0 = mx - 1.5, x1 = mx + 1.5, z0 = mz + 3.6, z1 = mz + 8.6 },
	}, COLOR.hazeDark, MAT.plate)
	railing(f, "MastLowerRail", {
		Vector3.new(mx - 3.7, lowY, mz - 13.7),
		Vector3.new(mx + 8.7, lowY, mz - 13.7),
		Vector3.new(mx + 8.7, lowY, mz + 13.7),
		Vector3.new(mx - 3.7, lowY, mz + 13.7),
		Vector3.new(mx - 3.7, lowY, mz - 13.7),
	}, 3.2)
	for _, s in ipairs(SIDES) do
		decor(beam(f, "MastStrut", Vector3.new(mx, 109, mz + s * 2.8), Vector3.new(mx, lowY - 0.6, mz + s * 13.5), 0.5, 0.5, COLOR.hazeDark))
		decor(beam(f, "MastStrut", Vector3.new(mx, 112, mz + s * 2.6), Vector3.new(mx, lowY - 0.6, mz + s * 8), 0.4, 0.4, COLOR.hazeDark))
		decor(cyl(f, "WhipAntenna", Vector3.new(mx - 3.2, lowY, mz + s * 13.2), Vector3.new(mx - 3.2, lowY + 7, mz + s * 13.2), 0.2, COLOR.dark))
		decor(block(f, "EWAntennaBox", mx + 5, mx + 7, lowY, lowY + 1.6, mz + s * 10 - 1, mz + s * 10 + 1, COLOR.haze))
	end
	decor(beam(f, "MastStrut", Vector3.new(mx + 2.8, 110, mz), Vector3.new(mx + 8.5, lowY - 0.6, mz), 0.5, 0.5, COLOR.hazeDark))

	-- circular platform around the mast
	local ringY = 125.5
	cyl(f, "MastRingPlatform", Vector3.new(mx, ringY - 0.5, mz), Vector3.new(mx, ringY, mz), 10, COLOR.hazeDark, MAT.plate)
	local ring = {}
	for k = 0, 16 do
		local a = 2 * math.pi * k / 16
		table.insert(ring, Vector3.new(mx + math.cos(a) * 4.7, ringY, mz + math.sin(a) * 4.7))
	end
	railing(f, "MastRingRail", ring, 3)
	decor(cyl(f, "MastRingSupport", Vector3.new(mx, ringY - 2.5, mz), Vector3.new(mx, ringY - 0.5, mz), 6, COLOR.hazeDark))

	-- equipment platform with the AN/SPQ-9B
	local eqY = 130
	block(f, "MastEquipmentPlatform", mx - 5, mx + 5, eqY - 0.5, eqY, mz - 5, mz + 5, COLOR.hazeDark, MAT.plate)
	railing(f, "MastEquipmentRail", {
		Vector3.new(mx - 4.7, eqY, mz - 4.7),
		Vector3.new(mx + 4.7, eqY, mz - 4.7),
		Vector3.new(mx + 4.7, eqY, mz + 4.7),
		Vector3.new(mx - 4.7, eqY, mz + 4.7),
		Vector3.new(mx - 4.7, eqY, mz - 4.7),
	}, 3)
	-- on a post tall enough for the antenna to turn above the guard rail
	local spqPost = decor(cyl(f, "SPQ9B_Post", Vector3.new(mx, eqY, mz - 4.2), Vector3.new(mx, eqY + 3.3, mz - 4.2), 1, COLOR.hazeDark))
	local spq = decor(block(f, "SPQ9B_Antenna", mx - 2.3, mx + 2.3, eqY + 3.3, eqY + 4.6, mz - 4.6, mz - 3.8, COLOR.radome))
	tagRadar(spq, "SPQ-9B")
	spinAntenna(spqPost, Vector3.new(mx, eqY + 3.3, mz - 4.2), 30, "SPQ-9B", { spq })
	decor(block(f, "MastEquipmentBox", mx - 4.4, mx - 2.6, eqY, eqY + 2, mz + 1.5, mz + 4.4, COLOR.haze))

	-- upper yardarm platform (y 135.6)
	local upY = 135.6
	slab(f, "MastUpperPlatform", mx - 4, mx + 9, mz - 13, mz + 13, upY, 0.6, {
		{ x0 = mx + 3.6, x1 = mx + 8.6, z0 = mz - 1.5, z1 = mz + 1.5 },
	}, COLOR.hazeDark, MAT.plate)
	railing(f, "MastUpperRail", {
		Vector3.new(mx - 3.7, upY, mz - 12.7),
		Vector3.new(mx + 8.7, upY, mz - 12.7),
		Vector3.new(mx + 8.7, upY, mz + 12.7),
		Vector3.new(mx - 3.7, upY, mz + 12.7),
		Vector3.new(mx - 3.7, upY, mz - 12.7),
	}, 3)
	for _, s in ipairs(SIDES) do
		decor(beam(f, "MastStrut", Vector3.new(mx, 129, mz + s * 1.7), Vector3.new(mx, upY - 0.6, mz + s * 12.5), 0.4, 0.4, COLOR.hazeDark))
		-- drum antennas at the ends of the yardarm (seen face-on from the side)
		decor(cyl(f, "DrumAntenna", Vector3.new(mx - 1.6, upY + 2, mz + s * 9), Vector3.new(mx + 0.4, upY + 2, mz + s * 9), 3.4, COLOR.haze))
		decor(cyl(f, "DrumAntennaMount", Vector3.new(mx - 0.6, upY, mz + s * 9), Vector3.new(mx - 0.6, upY + 0.6, mz + s * 9), 1.2, COLOR.hazeDark))
		decor(cyl(f, "WhipAntenna", Vector3.new(mx - 3.2, upY, mz + s * 12.3), Vector3.new(mx - 3.2, upY + 8, mz + s * 12.3), 0.18, COLOR.dark))
		decor(cyl(f, "WhipAntenna", Vector3.new(mx + 8.2, upY, mz + s * 12.3), Vector3.new(mx + 8.2, upY + 6, mz + s * 12.3), 0.18, COLOR.dark))
		radome(f, "MastRadome", Vector3.new(mx + 5.5, upY, mz + s * 7), 2.4, 3.2)
	end

	-- topmast: navigation radar, TACAN, lights
	block(f, "Topmast", mx - 0.9, mx + 0.9, upY, 141, mz - 0.9, mz + 0.9, COLOR.dark)
	local navPost = decor(cyl(f, "NavRadar_Post", Vector3.new(mx, 141, mz), Vector3.new(mx, 141.8, mz), 0.8, COLOR.dark))
	local nav = decor(block(f, "NavRadar_Antenna", mx - 3, mx + 3, 141.8, 142.5, mz - 0.4, mz + 0.4, COLOR.white))
	tagRadar(nav, "SPS-73")
	-- the bar turns around the topmast pole
	decor(cyl(f, "NavRadar_Collar", Vector3.new(mx, 141.8, mz), Vector3.new(mx, 142.6, mz), 1.6, COLOR.dark))
	spinAntenna(navPost, Vector3.new(mx, 141.8, mz), 24, "SPS-73", { nav })
	decor(cyl(f, "TopmastPole", Vector3.new(mx, 142.5, mz), Vector3.new(mx, mastTop - 3, mz), 0.6, COLOR.dark))
	decor(cyl(f, "TACAN", Vector3.new(mx, mastTop - 3, mz), Vector3.new(mx, mastTop, mz), 2.6, COLOR.dark))
	if CONFIG.build.deckLights then
		glow(f, "MastWarningLight", Vector3.new(mx, mastTop + 0.5, mz), Vector3.new(1, 1, 1), COLOR.red)
		glow(f, "MastheadLight", Vector3.new(mx, 128, mz - 1.8), Vector3.new(0.8, 0.8, 0.4), COLOR.white)
	end

	-- caged ladders: roof -> lower platform (aft face), lower -> upper platform (starboard side)
	cagedLadder(ctx, { name = "MastLadder1", x = mx, z = mz + wb + 1, face = Vector3.new(0, 0, 1), yBottom = roof, yTop = lowY, cageFrom = roof + 7, cageTo = lowY - 1 })
	cagedLadder(ctx, { name = "MastLadder2", x = mx + 4.6, z = mz, face = Vector3.new(1, 0, 0), yBottom = lowY, yTop = upY, cageFrom = lowY + 6, cageTo = upY - 1 })
	stencil(f, "MastLadderStencil", Vector3.new(mx + wt + (wb - wt) * (lowTop - roof - 5) / (lowTop - roof) + 0.08, roof + 5, mz - 1.5), Vector3.new(1, 0, 0), 3.4, 1.6, {
		{ "DANGER - RADIATION HAZARD", COLOR.red },
		"SECURE RADARS BEFORE CLIMBING",
	}, { band = COLOR.red })

	-- antenna rigging from the yardarms down to the island roof
	local roofCorners = {
		Vector3.new(60.6, roof, 113.6),
		Vector3.new(89.4, roof, 113.6),
		Vector3.new(60.6, roof, 164.4),
		Vector3.new(89.4, roof, 164.4),
	}
	local lowEnds = {
		Vector3.new(mx - 3.5, lowY, mz - 13.5),
		Vector3.new(mx + 8.5, lowY, mz - 13.5),
		Vector3.new(mx - 3.5, lowY, mz + 13.5),
		Vector3.new(mx + 8.5, lowY, mz + 13.5),
	}
	for i = 1, 4 do
		decor(cyl(f, "RiggingWire", lowEnds[i], roofCorners[i], 0.12, COLOR.dark))
		decor(cyl(f, "RiggingWire", lowEnds[i] + Vector3.new(0, 0, (i <= 2) and 4 or -4), roofCorners[i] + Vector3.new(0, 0, (i <= 2) and 10 or -10), 0.12, COLOR.dark))
		local upEnd = Vector3.new(lowEnds[i].X, upY, mz + ((i <= 2) and -12.5 or 12.5))
		decor(cyl(f, "RiggingWire", upEnd, lowEnds[i], 0.12, COLOR.dark))
	end

	-- =========================================================
	-- ISLAND TOP: SPS-48E, radomes
	-- =========================================================
	-- AN/SPS-48E 3D air search radar: big planar array tilted back on a tall pedestal.
	local sx, sz = 77, 99
	local sps48Pedestal = cyl(f, "SPS48_Pedestal", Vector3.new(sx, navRoof, sz), Vector3.new(sx, navRoof + 7, sz), 4.5, COLOR.hazeDark)
	local sps48Mark = #f:GetChildren()
	block(f, "SPS48_Yoke", sx - 3.4, sx + 3.4, navRoof + 7, navRoof + 8.4, sz - 1.4, sz + 1.4, COLOR.hazeDark)
	local arrayCF = CFrame.new(sx, navRoof + 15, sz - 0.4) * CFrame.Angles(math.rad(15), 0, 0)
	local sps48 = make(f, "Part", {
		Name = "SPS48_Antenna",
		Size = Vector3.new(14, 13, 0.8),
		CFrame = arrayCF,
		Color = COLOR.hazeDark,
		Material = MAT.plate,
	})
	decor(sps48)
	tagRadar(sps48, "SPS-48E")
	local function arrayPart(name, size, offset, color)
		decor(make(f, "Part", { Name = name, Size = size, CFrame = arrayCF * offset, Color = color or COLOR.dark }))
	end
	arrayPart("SPS48_Frame", Vector3.new(14.4, 0.5, 1.2), CFrame.new(0, 6.6, 0.1))
	arrayPart("SPS48_Frame", Vector3.new(14.4, 0.5, 1.2), CFrame.new(0, -6.6, 0.1))
	arrayPart("SPS48_Frame", Vector3.new(0.5, 13.6, 1.2), CFrame.new(7.1, 0, 0.1))
	arrayPart("SPS48_FeedManifold", Vector3.new(1, 13.6, 1.6), CFrame.new(-7.4, 0, 0.3), COLOR.haze)
	arrayPart("SPS48_IFF", Vector3.new(12, 0.8, 0.8), CFrame.new(0, 7.4, -0.2), COLOR.haze)
	for _, y in ipairs({ -3, 3 }) do
		arrayPart("SPS48_Backstay", Vector3.new(12, 0.4, 0.4), CFrame.new(0, y, 1))
	end
	decor(beam(f, "SPS48_Brace", Vector3.new(sx, navRoof + 8.4, sz), (arrayCF * CFrame.new(0, -2, 0.6)).Position, 1.2, 1.2, COLOR.hazeDark))
	if CONFIG.build.radarDetail ~= false then
		-- slotted waveguide rows across the array face, frequency-scan feed
		for k = 0, 11 do
			arrayPart("SPS48_Waveguide", Vector3.new(13.4, 0.14, 0.12), CFrame.new(0, -5.9 + k * 1.07, -0.46), Color3.fromRGB(70, 74, 78))
		end
		arrayPart("SPS48_Serpentine", Vector3.new(0.8, 12.6, 0.9), CFrame.new(-6.4, 0, 0.9), COLOR.hazeDark)
		arrayPart("SPS48_RotaryJoint", Vector3.new(2.4, 1.2, 1.2), CFrame.new(0, -6.9, 0.8), COLOR.dark)
	end
	spinAntenna(sps48Pedestal, Vector3.new(sx, navRoof + 7, sz), 15, "SPS-48E", addedSince(f, sps48Mark))

	-- radomes (egg-shaped, as on the real island)
	radome(f, "SatcomRadome", Vector3.new(67.6, navRoof, 89.4), 7, 9, true)
	radome(f, "SatcomRadome", Vector3.new(86, navRoof, 90), 5, 6.5, true)
	radome(f, "SatcomRadome", Vector3.new(64.8, roof, 118), 4.5, 6, true)
	radome(f, "SatcomRadome", Vector3.new(85, roof, 160), 4.5, 6, true)
	radome(f, "SatcomRadome", Vector3.new(65, roof, 158), 3, 4)

	-- =========================================================
	-- APPROACH RADARS (06 level platform, aft end of the island)
	-- =========================================================
	local py = Y.flight + I.level -- the platform is on the 06 level
	local aft = Vector3.new(0, 0, 1)
	for _, x in ipairs({ 71, 81 }) do
		local hub = dishAntenna(f, "SPN46", Vector3.new(x, py, 167.6), aft, 4.6, 2.6)
		local marker = decor(block(f, "SPN46_Marker", x - 0.1, x + 0.1, hub.Y - 0.1, hub.Y + 0.1, 167.5, 167.7, COLOR.radome))
		tagRadar(marker, "SPN-46")
	end
	local spn43Post = cyl(f, "SPN43_Post", Vector3.new(76, py, 167.3), Vector3.new(76, py + 8.2, 167.3), 0.6, COLOR.hazeDark)
	local spn43 = decor(block(f, "SPN43_Antenna", 74, 78, py + 8.2, py + 9.7, 167, 167.6, COLOR.dark))
	tagRadar(spn43, "SPN-43")
	spinAntenna(spn43Post, Vector3.new(76, py + 8.2, 167.3), 15, "SPN-43", { spn43 })

	-- =========================================================
	-- RADAR TOWER (stands on its own on the flight deck, aft of the island)
	-- =========================================================
	-- A slender plated column with platforms cantilevered out on struts:
	-- small radome low down, two big radomes and a tracker in the middle,
	-- the AN/SPS-49 on top. Caged ladders on the aft face, one per floor.
	local tx, tz = 77, 186
	local colTop = 99
	block(f, "RadarTowerColumn", tx - 3.5, tx + 3.5, Y.flight, colTop, tz - 3.5, tz + 3.5, COLOR.haze)
	for y = Y.flight + 4, colTop - 1, 4 do
		decor(block(f, "RadarTowerBand", tx - 3.65, tx + 3.65, y - 0.2, y + 0.2, tz - 3.65, tz + 3.65, COLOR.hazeDark))
	end
	-- wide braced foot
	for _, c in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
		local top = Vector3.new(tx + c[1] * 3.5, Y.flight + 9, tz + c[2] * 3.5)
		local foot = Vector3.new(tx + c[1] * 6.5, Y.flight + 0.3, tz + c[2] * 6.5)
		decor(beam(f, "RadarTowerFootBrace", top, foot, 0.7, 0.7, COLOR.hazeDark))
		decor(block(f, "RadarTowerFootPad", foot.X - 0.8, foot.X + 0.8, Y.flight, Y.flight + 0.3, foot.Z - 0.8, foot.Z + 0.8, COLOR.hazeDark))
	end

	local floors = {
		{ top = 67.2, x0 = 70, x1 = 85, z0 = 179, z1 = 196, ladderX = tx },
		{ top = 83.2, x0 = 67, x1 = 87, z0 = 177, z1 = 197, ladderX = tx + 2.5 },
		{ top = colTop + 0.6, x0 = 70, x1 = 84, z0 = 180, z1 = 195, ladderX = tx - 2.5 },
	}
	local below = Y.flight
	for k, fl in ipairs(floors) do
		local hole = { x0 = fl.ladderX - 1.5, x1 = fl.ladderX + 1.5, z0 = tz + 3.5, z1 = tz + 8.5 }
		slab(f, "RadarTowerPlatform", fl.x0, fl.x1, fl.z0, fl.z1, fl.top, 0.6, { hole }, COLOR.hazeDark, MAT.plate)
		railing(f, "RadarTowerRail", {
			Vector3.new(fl.x0 + 0.3, fl.top, fl.z0 + 0.3),
			Vector3.new(fl.x1 - 0.3, fl.top, fl.z0 + 0.3),
			Vector3.new(fl.x1 - 0.3, fl.top, fl.z1 - 0.3),
			Vector3.new(fl.x0 + 0.3, fl.top, fl.z1 - 0.3),
			Vector3.new(fl.x0 + 0.3, fl.top, fl.z0 + 0.3),
		}, 3.2)
		-- struts from the column out to the platform corners
		for _, c in ipairs({ { fl.x0 + 0.6, fl.z0 + 0.6 }, { fl.x1 - 0.6, fl.z0 + 0.6 }, { fl.x0 + 0.6, fl.z1 - 0.6 }, { fl.x1 - 0.6, fl.z1 - 0.6 } }) do
			local x = math.max(tx - 3.5, math.min(tx + 3.5, c[1]))
			local z = math.max(tz - 3.5, math.min(tz + 3.5, c[2]))
			decor(beam(f, "RadarTowerStrut", Vector3.new(x, fl.top - 6, z), Vector3.new(c[1], fl.top - 0.6, c[2]), 0.45, 0.45, COLOR.hazeDark))
		end
		cagedLadder(ctx, {
			name = "RadarTowerLadder" .. k,
			x = fl.ladderX,
			z = tz + 4.5,
			face = Vector3.new(0, 0, 1),
			yBottom = below,
			yTop = fl.top,
			cageFrom = below + 6,
			cageTo = fl.top - 1,
		})
		below = fl.top
	end

	-- floor 1: small radome and equipment
	radome(f, "TowerRadome", Vector3.new(82.5, floors[1].top, 181.5), 3, 4)
	decor(block(f, "TowerEquipmentBox", 71, 73, floors[1].top, floors[1].top + 2.4, 180, 182.5, COLOR.haze))

	-- floor 2: two big radomes and the tracker on an outrigger
	radome(f, "TowerSatcomRadome", Vector3.new(70.8, floors[2].top, 180.6), 6.4, 8, true)
	radome(f, "TowerSatcomRadome", Vector3.new(83.2, floors[2].top, 180.6), 6.4, 8, true)
	decor(beam(f, "TrackerOutrigger", Vector3.new(86.6, floors[2].top - 0.3, 186), Vector3.new(90, floors[2].top + 1.6, 186), 0.6, 0.6, COLOR.hazeDark))
	decor(cyl(f, "TrackerPedestal", Vector3.new(90, floors[2].top + 1.2, 186), Vector3.new(90, floors[2].top + 2.6, 186), 1.2, COLOR.hazeDark))
	local tracker = decor(cyl(f, "Tracker", Vector3.new(90, floors[2].top + 4, 183.8), Vector3.new(90, floors[2].top + 4, 188.4), 3, COLOR.radome, MAT.smooth))
	tagRadar(tracker, "Tracker")

	-- floor 3 (top): Sea Sparrow illuminator and the AN/SPS-49
	local topY = floors[3].top
	local ill = Vector3.new(81.5, topY, 182)
	decor(cyl(f, "IlluminatorPedestal", ill, ill + UP * 2.4, 1.2, COLOR.hazeDark))
	for _, s in ipairs(SIDES) do
		decor(cyl(f, "IlluminatorDish", ill + UP * 3.2 + Vector3.new(s * 1.3, 0, -0.2), ill + UP * 3.2 + Vector3.new(s * 1.3, 0, -0.6), 2.2, COLOR.radome, MAT.smooth))
	end
	local sps49Pedestal = decor(cyl(f, "SPS49_Pedestal", Vector3.new(tx, topY, tz), Vector3.new(tx, topY + 3.6, tz), 2.4, COLOR.hazeDark))
	local sps49Mark = #f:GetChildren()
	decor(block(f, "SPS49_Turntable", tx - 1.8, tx + 1.8, topY + 3.6, topY + 4.4, tz - 1.8, tz + 1.8, COLOR.dark))
	decor(block(f, "SPS49_Mast", tx - 0.5, tx + 0.5, topY + 4.4, topY + 8.6, tz + 0.2, tz + 1.2, COLOR.dark))
	latticeReflector(f, "SPS49", Vector3.new(tx, topY + 8.6, tz + 0.8), Vector3.new(0, 0, -1), 16, 7.5)
	spinAntenna(sps49Pedestal, Vector3.new(tx, topY + 3.6, tz), 6, "SPS-49", addedSince(f, sps49Mark))
end

-- =============================================================
-- ANTI-AIR WEAPONS
-- =============================================================
-- Each weapon is a Model tagged "CarrierWeapon", built so a turret script can
-- aim it while the ship moves:
--
--   Base       fixed to the ship                    Attachment "YawPivot"
--   Turntable  turns on Motor6D "Yaw"   (in Base)   Attachment "PitchPivot"
--   Cradle     tilts on Motor6D "Pitch" (in Turntable), Attachments "Muzzle..."
--
-- Each motor keeps its zero pose in a "BaseC0" attribute. To aim:
--   Yaw.C0   = BaseC0 * CFrame.Angles(0, yaw, 0)      -- + = left of "Facing"
--   Pitch.C0 = BaseC0 * CFrame.Angles(pitch, 0, 0)    -- + = up
-- At yaw 0 / pitch 0 the weapon looks along its "Facing" attribute (outboard).
-- A Muzzle's WorldCFrame.LookVector is the direction of fire.
--
-- Everything on the Turntable and the Cradle rides on explicit Welds, and the
-- mount is built in its rest pose, so nothing snaps when the ship spawns.
-- These are static models: no script moves them yet.

local AXIS_Y = CFrame.Angles(0, 0, math.rad(90)) -- cylinder axis -> local Y
local AXIS_Z = CFrame.Angles(0, math.rad(90), 0) -- cylinder axis -> local Z

-- Starts a weapon. spec:
--   name, weaponType, displayName, pos (deck point), facing (unit, outboard),
--   yawHeight (turntable pivot above the deck), pitchHeight (trunnion above
--   the deck), restPitch (degrees), limits and stats (see finish()).
local function weaponMount(ctx, spec)
	local model = atomic(Instance.new("Model"))
	model.Name = spec.name

	local mount = facingFrame(spec.pos, spec.facing)
	local yawFrame = mount * CFrame.new(0, spec.yawHeight, 0)
	local pitchFrame = mount * CFrame.new(0, spec.pitchHeight, 0)
	local restPitch = math.rad(spec.restPitch or 0)
	local cradleFrame = pitchFrame * CFrame.Angles(restPitch, 0, 0)

	local W = { model = model }
	local base, turntable, cradle
	local muzzles = 0

	local function shape(frame, name, size, offset, color, kind, material)
		local part = make(model, "Part", {
			Name = name,
			Size = size,
			CFrame = frame * offset,
			Color = color or COLOR.haze,
			Material = material or MAT.steel,
		})
		if kind == "cyl" then
			part.Shape = Enum.PartType.Cylinder
		elseif kind == "ball" then
			part.Shape = Enum.PartType.Ball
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

	-- Fixed parts (offsets from the deck point). The first one is the Base.
	function W.fixed(name, size, offset, color, kind)
		local part = shape(mount, base and name or "Base", size, offset, color, kind)
		base = base or part
		return part
	end

	-- Parts that turn with the turntable (offsets from the deck point).
	function W.yaw(name, size, offset, color, kind, material)
		local part = moving(shape(mount, turntable and name or "Turntable", size, offset, color, kind, material))
		if turntable then
			weldTo(turntable, part)
		else
			turntable = part
		end
		return part
	end

	-- Parts that tilt with the cradle (offsets from the trunnion, -Z = bore).
	function W.pitch(name, size, offset, color, kind, material)
		local part = moving(shape(cradleFrame, cradle and name or "Cradle", size, offset, color, kind, material))
		if cradle then
			weldTo(cradle, part)
		else
			cradle = part
		end
		return part
	end

	-- Where a round / missile leaves (offset from the trunnion).
	function W.muzzle(offset)
		muzzles = muzzles + 1
		local attachment = Instance.new("Attachment")
		attachment.Name = (muzzles == 1) and "Muzzle" or ("Muzzle" .. muzzles)
		attachment.CFrame = cradle.CFrame:ToObjectSpace(cradleFrame * CFrame.new(offset))
		attachment.Parent = cradle
		return attachment
	end

	-- Joins the three stages and writes the attributes a turret script needs.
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

		-- limits and slew rates, degrees and degrees per second
		model:SetAttribute("YawMin", spec.yawMin or -110)
		model:SetAttribute("YawMax", spec.yawMax or 110)
		model:SetAttribute("PitchMin", spec.pitchMin or -10)
		model:SetAttribute("PitchMax", spec.pitchMax or 80)
		model:SetAttribute("YawSpeed", spec.yawSpeed or 60)
		model:SetAttribute("PitchSpeed", spec.pitchSpeed or 60)
		model:SetAttribute("RestYaw", 0)
		model:SetAttribute("RestPitch", spec.restPitch or 0)

		-- state (for a future control script to keep up to date)
		model:SetAttribute("Yaw", 0)
		model:SetAttribute("Pitch", spec.restPitch or 0)
		model:SetAttribute("OnTarget", false)
		model:SetAttribute("State", "Stowed")

		-- numbers for a firing script
		model:SetAttribute("Range", spec.range or 0)
		model:SetAttribute("FireRate", spec.fireRate or 0) -- rounds per minute
		model:SetAttribute("MuzzleVelocity", spec.muzzleVelocity or 0) -- studs per second
		model:SetAttribute("AmmoCapacity", spec.ammo or 0)
		model:SetAttribute("Ammo", spec.ammo or 0)
		model:SetAttribute("MuzzleCount", muzzles)

		model.Parent = ctx.folders.Weapons
		CollectionService:AddTag(model, "CarrierWeapon")
		return model
	end

	return W
end

-- Phalanx CIWS (Mk 15): white radome over a 20 mm rotary gun.
local function buildCIWS(ctx, name, pos, facing)
	local W = weaponMount(ctx, {
		name = name,
		weaponType = "CIWS",
		displayName = "Mk 15 Phalanx CIWS",
		pos = pos,
		facing = facing,
		yawHeight = 1.4,
		pitchHeight = 4.4,
		restPitch = 0,
		pitchMin = -20,
		pitchMax = 80,
		yawSpeed = 115,
		pitchSpeed = 115,
		range = 1500,
		fireRate = 4500,
		muzzleVelocity = 1800,
		ammo = 1550,
	})

	W.fixed("Base", Vector3.new(1.4, 5, 5), CFrame.new(0, 0.7, 0) * AXIS_Y, COLOR.hazeDark, "cyl")

	W.yaw("Turntable", Vector3.new(0.6, 4.2, 4.2), CFrame.new(0, 1.7, 0) * AXIS_Y, COLOR.haze, "cyl")
	W.yaw("YokeArm", Vector3.new(0.5, 3, 1.8), CFrame.new(-1.55, 3.5, 0), COLOR.haze)
	W.yaw("YokeArm", Vector3.new(0.5, 3, 1.8), CFrame.new(1.55, 3.5, 0), COLOR.haze)
	W.yaw("ElectronicsEnclosure", Vector3.new(2.2, 1.6, 1.2), CFrame.new(0, 2.8, 1.5), COLOR.hazeDark)

	W.pitch("Cradle", Vector3.new(2.4, 1.5, 3), CFrame.new(0, 0, -0.2), COLOR.hazeDark)
	W.pitch("Radome", Vector3.new(3.85, 2.6, 2.6), CFrame.new(0, 2.68, 0.2) * AXIS_Y, COLOR.radome, "cyl", MAT.smooth)
	W.pitch("RadomeCap", Vector3.new(2.6, 2.6, 2.6), CFrame.new(0, 4.6, 0.2), COLOR.radome, "ball", MAT.smooth)
	W.pitch("Barrels", Vector3.new(4.2, 0.7, 0.7), CFrame.new(0, -0.35, -3.6) * AXIS_Z, COLOR.dark, "cyl")
	W.pitch("MuzzleClamp", Vector3.new(0.3, 0.95, 0.95), CFrame.new(0, -0.35, -5.5) * AXIS_Z, COLOR.dark, "cyl")
	W.pitch("AmmoDrum", Vector3.new(1.9, 1.6, 1.6), CFrame.new(0, -1.2, 0.4), COLOR.dark, "cyl")
	W.pitch("Flir", Vector3.new(0.8, 0.8, 0.8), CFrame.new(1.5, 1.2, -0.6), COLOR.dark, "ball")

	if CONFIG.build.weaponDetail ~= false then
		-- six-barrel gatling cluster around the core, barrel support plate
		for k = 0, 5 do
			local a = math.rad(k * 60)
			W.pitch("GatlingBarrel", Vector3.new(4.6, 0.2, 0.2), CFrame.new(math.cos(a) * 0.3, -0.35 + math.sin(a) * 0.3, -3.8) * AXIS_Z, COLOR.dark, "cyl")
		end
		W.pitch("BarrelSupport", Vector3.new(0.2, 1.05, 1.05), CFrame.new(0, -0.35, -2.4) * AXIS_Z, COLOR.hazeDark, "cyl")
		-- ammo feed chute from the drum to the gun, recoil buffers
		W.pitch("FeedChute", Vector3.new(0.5, 0.9, 1.6), CFrame.new(-0.9, -0.8, -0.9), COLOR.dark)
		W.pitch("RecoilBuffer", Vector3.new(1.6, 0.35, 0.35), CFrame.new(0.75, -0.2, -1.5) * AXIS_Z, COLOR.hazeDark, "cyl")
		-- search antenna on the top of the radome, IFF horn
		W.pitch("SearchAntenna", Vector3.new(1.8, 0.35, 0.9), CFrame.new(0, 5.6, -0.2), COLOR.radome, nil, MAT.smooth)
		W.pitch("RadomeSeam", Vector3.new(0.12, 2.7, 2.7), CFrame.new(0, 2.68, 0.2) * AXIS_Y, COLOR.white, "cyl", MAT.smooth)
		-- base: access panels and the red danger circle painted round the mount
		W.fixed("BaseAccessPanel", Vector3.new(1.6, 1.2, 0.1), CFrame.new(0, 0.8, 2.48), COLOR.haze)
		W.fixed("BaseAccessPanel", Vector3.new(1.6, 1.2, 0.1), CFrame.new(0, 0.8, -2.48), COLOR.haze)
		W.fixed("DangerCircle", Vector3.new(0.04, 10, 10), CFrame.new(0, 0.02, 0) * AXIS_Y, Color3.fromRGB(180, 30, 30), "cyl")
		W.fixed("DangerCircleInner", Vector3.new(0.05, 9.2, 9.2), CFrame.new(0, 0.03, 0) * AXIS_Y, COLOR.hazeDark, "cyl")
	end

	W.muzzle(Vector3.new(0, -0.35, -5.75))
	return W.finish()
end

-- Mk 29 launcher for Sea Sparrow / ESSM: two 4-cell boxes on a trainable mount.
local function buildSeaSparrow(ctx, name, pos, facing)
	local W = weaponMount(ctx, {
		name = name,
		weaponType = "SeaSparrow",
		displayName = "Mk 29 Sea Sparrow Launcher",
		pos = pos,
		facing = facing,
		yawHeight = 2.6,
		pitchHeight = 5,
		restPitch = 25,
		pitchMin = -5,
		pitchMax = 85,
		yawSpeed = 40,
		pitchSpeed = 40,
		range = 6000,
		fireRate = 30,
		muzzleVelocity = 900,
		ammo = 8,
	})

	W.fixed("Base", Vector3.new(2.6, 3.4, 3.4), CFrame.new(0, 1.3, 0) * AXIS_Y, COLOR.hazeDark, "cyl")

	W.yaw("Turntable", Vector3.new(0.6, 3, 3), CFrame.new(0, 2.9, 0) * AXIS_Y, COLOR.haze, "cyl")
	W.yaw("YokeArm", Vector3.new(0.5, 2.4, 1.4), CFrame.new(-1.1, 4.2, 0), COLOR.hazeDark)
	W.yaw("YokeArm", Vector3.new(0.5, 2.4, 1.4), CFrame.new(1.1, 4.2, 0), COLOR.hazeDark)

	W.pitch("Cradle", Vector3.new(6.6, 0.9, 0.9), CFrame.new(0, 0, 0), COLOR.hazeDark)
	for _, s in ipairs(SIDES) do
		local x = s * 3
		W.pitch("CellBox", Vector3.new(3, 3, 6.4), CFrame.new(x, 0.2, -0.6), COLOR.haze)
		W.pitch("CellDoors", Vector3.new(2.7, 2.7, 0.12), CFrame.new(x, 0.2, -3.86), COLOR.dark)
		W.pitch("CellDivider", Vector3.new(2.7, 0.12, 0.16), CFrame.new(x, 0.2, -3.9), COLOR.haze)
		W.pitch("CellDivider", Vector3.new(0.12, 2.7, 0.16), CFrame.new(x, 0.2, -3.9), COLOR.haze)
		W.pitch("CellBack", Vector3.new(2.7, 2.7, 0.12), CFrame.new(x, 0.2, 2.66), COLOR.hazeDark)
		for _, dx in ipairs({ -0.7, 0.7 }) do
			for _, dy in ipairs({ 0.9, -0.5 }) do
				W.muzzle(Vector3.new(x + dx, dy, -3.95))
			end
		end
		if CONFIG.build.weaponDetail ~= false then
			-- missile noses showing through the cell doors, blast deflector
			for _, dx in ipairs({ -0.7, 0.7 }) do
				for _, dy in ipairs({ 0.9, -0.5 }) do
					W.pitch("ESSMNose", Vector3.new(0.12, 0.8, 0.8), CFrame.new(x + dx, 0.2 + dy - 0.2, -3.93) * AXIS_Z, COLOR.white, "cyl", MAT.smooth)
				end
			end
			W.pitch("BlastDeflector", Vector3.new(3.1, 0.12, 2.4), CFrame.new(x, 1.86, -0.6), COLOR.hazeDark)
		end
	end
	if CONFIG.build.weaponDetail ~= false then
		for _, sd in ipairs(SIDES) do
			W.yaw("ElevationRam", Vector3.new(2.4, 0.35, 0.35), CFrame.new(sd * 1.1, 3.5, 0.9) * CFrame.Angles(math.rad(60), 0, 0) * AXIS_Z, COLOR.dark, "cyl")
		end
		W.fixed("DangerCircle", Vector3.new(0.04, 11, 11), CFrame.new(0, 0.02, 0) * AXIS_Y, Color3.fromRGB(180, 30, 30), "cyl")
		W.fixed("DangerCircleInner", Vector3.new(0.05, 10.2, 10.2), CFrame.new(0, 0.03, 0) * AXIS_Y, COLOR.hazeDark, "cyl")
	end
	return W.finish()
end

-- Mk 49 launcher for RIM-116 Rolling Airframe Missile: 21-cell box.
local function buildRAM(ctx, name, pos, facing)
	local W = weaponMount(ctx, {
		name = name,
		weaponType = "RAM",
		displayName = "Mk 49 RAM Launcher",
		pos = pos,
		facing = facing,
		yawHeight = 1.2,
		pitchHeight = 6,
		restPitch = 20,
		pitchMin = -10,
		pitchMax = 80,
		yawSpeed = 60,
		pitchSpeed = 60,
		range = 5000,
		fireRate = 20,
		muzzleVelocity = 1400,
		ammo = 21,
	})

	W.fixed("Base", Vector3.new(4.6, 1.2, 4.6), CFrame.new(0, 0.6, 0), COLOR.hazeDark)

	W.yaw("Turntable", Vector3.new(1.6, 3.4, 3.4), CFrame.new(0, 2, 0) * AXIS_Y, COLOR.haze, "cyl")
	W.yaw("Carriage", Vector3.new(5.8, 0.5, 1.8), CFrame.new(0, 2.85, 0), COLOR.haze)
	W.yaw("TrunnionArm", Vector3.new(0.6, 4, 1.8), CFrame.new(-2.6, 4.6, 0), COLOR.haze)
	W.yaw("TrunnionArm", Vector3.new(0.6, 4, 1.8), CFrame.new(2.6, 4.6, 0), COLOR.haze)

	W.pitch("Cradle", Vector3.new(4.4, 4.2, 6), CFrame.new(0, 0, -0.3), COLOR.haze)
	W.pitch("LauncherCells", Vector3.new(4, 3.8, 0.12), CFrame.new(0, 0, -3.36), COLOR.dark)
	W.pitch("LauncherBack", Vector3.new(4, 3.8, 0.12), CFrame.new(0, 0, 2.76), COLOR.hazeDark)
	W.pitch("Trunnion", Vector3.new(5, 0.9, 0.9), CFrame.new(0, 0, 0), COLOR.hazeDark, "cyl")

	if CONFIG.build.weaponDetail ~= false then
		-- 21 cells, three staggered rows of seven, each with a frangible cover ring
		for row = 0, 2 do
			for k = 0, 6 do
				local x = -1.62 + k * 0.54 + ((row % 2 == 1) and 0.27 or 0)
				if x < 1.75 then
					W.pitch("RAMCell", Vector3.new(0.14, 0.5, 0.5), CFrame.new(x, -1.0 + row * 1.0, -3.42) * AXIS_Z, COLOR.radome, "cyl", MAT.smooth)
				end
			end
		end
		-- guidance / IR seeker housing on top, side armour, cable boom
		W.pitch("GuidanceHousing", Vector3.new(2.2, 0.8, 2.4), CFrame.new(0, 2.5, -0.6), COLOR.haze)
		W.pitch("GuidanceWindow", Vector3.new(1.6, 0.4, 0.1), CFrame.new(0, 2.5, -1.85), COLOR.dark, nil, MAT.glass)
		for _, sd in ipairs(SIDES) do
			W.pitch("SideArmor", Vector3.new(0.12, 3.6, 5.4), CFrame.new(sd * 2.25, 0, -0.3), COLOR.hazeDark)
		end
		W.yaw("CableBoom", Vector3.new(0.5, 2.2, 0.5), CFrame.new(-2.2, 3.9, 1.1), COLOR.dark)
	end

	W.muzzle(Vector3.new(0, 0, -3.45))
	return W.finish()
end

-- Mk 95 illuminator (fire control radar for Sea Sparrow): twin dishes.
local function buildIlluminator(ctx, name, pos, facing)
	local W = weaponMount(ctx, {
		name = name,
		weaponType = "Mk95Illuminator",
		displayName = "Mk 95 Illuminator",
		pos = pos,
		facing = facing,
		yawHeight = 3.6,
		pitchHeight = 6.2,
		restPitch = 10,
		pitchMin = -10,
		pitchMax = 85,
		yawSpeed = 60,
		pitchSpeed = 60,
		range = 6000,
	})

	W.fixed("Base", Vector3.new(3.6, 1.8, 1.8), CFrame.new(0, 1.8, 0) * AXIS_Y, COLOR.hazeDark, "cyl")

	W.yaw("Turntable", Vector3.new(1.4, 2.4, 1.4), CFrame.new(0, 4.8, 0), COLOR.haze)

	W.pitch("Cradle", Vector3.new(5, 0.7, 0.7), CFrame.new(0, 0, 0), COLOR.hazeDark)
	for _, s in ipairs(SIDES) do
		W.pitch("Dish", Vector3.new(0.5, 3, 3), CFrame.new(s * 1.9, 0, -0.9) * AXIS_Z, COLOR.radome, "cyl", MAT.smooth)
		W.pitch("FeedHorn", Vector3.new(0.9, 0.5, 0.5), CFrame.new(s * 1.9, 0, -1.5) * AXIS_Z, COLOR.dark, "cyl")
		if CONFIG.build.weaponDetail ~= false then
			W.pitch("DishRim", Vector3.new(0.25, 3.3, 3.3), CFrame.new(s * 1.9, 0, -0.75) * AXIS_Z, COLOR.hazeDark, "cyl")
			W.pitch("FeedStrut", Vector3.new(0.12, 0.12, 1.2), CFrame.new(s * 1.9, 0.9, -1.4), COLOR.dark)
			W.pitch("FeedStrut", Vector3.new(0.12, 0.12, 1.2), CFrame.new(s * 1.9, -0.9, -1.4), COLOR.dark)
		end
	end

	W.muzzle(Vector3.new(0, 0, -1.2))
	return W.finish()
end

local function buildWeapons(ctx)
	local f = ctx.folders.Weapons
	local deckY = 36

	-- Weapon platform hanging off the hull below the flight deck edge.
	local function platform(name, side, z0, z1, xOuter)
		block(f, name, side * HULL_OUT, side * xOuter, deckY - 1.5, deckY, z0, z1, COLOR.hazeDark, MAT.plate)
		prism(
			f,
			name .. "Support",
			Vector3.new(side * HULL_OUT, deckY - 1.5, (z0 + z1) / 2),
			Vector3.new(side * (xOuter - HULL_OUT - 2), 0, 0),
			Vector3.new(0, -13, 0),
			z1 - z0 - 4
		)
		railing(f, name .. "Rail", {
			Vector3.new(side * HULL_OUT, deckY, z0 + 0.3),
			Vector3.new(side * (xOuter - 0.3), deckY, z0 + 0.3),
			Vector3.new(side * (xOuter - 0.3), deckY, z1 - 0.3),
			Vector3.new(side * HULL_OUT, deckY, z1 - 0.3),
		}, 3.2)
	end

	platform("WeaponPlatformForwardStarboard", 1, -298, -266, 86)
	platform("WeaponPlatformForwardPort", -1, -298, -268, 86)
	platform("WeaponPlatformAftStarboard", 1, 396, 440, 90)
	platform("WeaponPlatformAftPort", -1, 396, 440, 90)

	local stbd, port = Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0)

	-- Forward starboard: Sea Sparrow + its illuminator.
	buildSeaSparrow(ctx, "SeaSparrow1", Vector3.new(73, deckY, -278), stbd)
	buildIlluminator(ctx, "Illuminator1", Vector3.new(81, deckY, -292), stbd)

	-- Forward port: RAM + CIWS.
	buildRAM(ctx, "RAM1", Vector3.new(-72, deckY, -277), port)
	buildCIWS(ctx, "CIWS1", Vector3.new(-79, deckY, -291), port)

	-- Aft starboard: RAM + CIWS.
	buildRAM(ctx, "RAM2", Vector3.new(74, deckY, 407), stbd)
	buildCIWS(ctx, "CIWS2", Vector3.new(80, deckY, 430), stbd)

	-- Aft port: Sea Sparrow + illuminator + CIWS.
	buildSeaSparrow(ctx, "SeaSparrow2", Vector3.new(-73, deckY, 408), port)
	buildIlluminator(ctx, "Illuminator2", Vector3.new(-66, deckY, 422), port)
	buildCIWS(ctx, "CIWS3", Vector3.new(-80, deckY, 432), port)
end

-- =============================================================
-- DECK ELEVATORS
-- =============================================================
-- Each elevator is a Model tagged "CarrierElevator". The platform rides a
-- PrismaticConstraint (servo). Up: flush with the flight deck. Down: flush
-- with the hangar deck. The CarrierElevator script does the driving.

local function buildElevators(ctx)
	local size = CONFIG.elevator
	local upY = Y.flight - size.Y / 2
	local downY = Y.main - size.Y / 2
	local travel = upY - downY

	ctx.elevatorRects = {}

	for _, e in ipairs(ELEVATORS) do
		local s = e.side
		local x = s * (HANGAR_X + 0.3 + size.X / 2)
		local z = e.z

		local model = atomic(Instance.new("Model"))
		model.Name = "Elevator" .. e.id
		model:SetAttribute("ElevatorID", e.id)
		model:SetAttribute("Side", (s == 1) and "Starboard" or "Port")
		model:SetAttribute("State", "Up")
		model:SetAttribute("UpPosition", 0)
		model:SetAttribute("DownPosition", -travel)
		model:SetAttribute("Speed", CONFIG.elevatorSpeed)
		model:SetAttribute("Command", "")

		local platform = Instance.new("Part")
		platform.Name = "Platform"
		platform.Size = size
		platform.CFrame = CFrame.new(x, upY, z)
		platform.Anchored = false
		platform.CanCollide = true
		platform.CanQuery = true
		platform.CanTouch = false
		platform.Material = MAT.deck
		platform.Color = COLOR.deck
		platform.TopSurface = Enum.SurfaceType.Smooth
		platform.BottomSurface = Enum.SurfaceType.Smooth
		platform.CustomPhysicalProperties = PhysicalProperties.new(1, 1, 0, 1, 1)
		platform:SetAttribute("Moving", true)
		platform.Parent = model
		model.PrimaryPart = platform

		-- Rail (on the hull) and carriage (on the platform). Both attachments
		-- have their primary axis pointing straight up.
		local railCFrame = CFrame.new(x, upY, z) * CFrame.Angles(0, 0, math.rad(90))

		local railAttachment = Instance.new("Attachment")
		railAttachment.Name = "ElevatorRail" .. e.id
		railAttachment.CFrame = ctx.hull.CFrame:ToObjectSpace(railCFrame)
		railAttachment.Parent = ctx.hull

		local platformAttachment = Instance.new("Attachment")
		platformAttachment.Name = "ElevatorCarriage"
		platformAttachment.CFrame = CFrame.Angles(0, 0, math.rad(90))
		platformAttachment.Parent = platform

		local prismatic = Instance.new("PrismaticConstraint")
		prismatic.Name = "ElevatorPrismatic"
		prismatic.Attachment0 = railAttachment
		prismatic.Attachment1 = platformAttachment
		prismatic.LimitsEnabled = true
		prismatic.LowerLimit = -travel
		prismatic.UpperLimit = 0
		prismatic.ActuatorType = Enum.ActuatorType.Servo
		prismatic.TargetPosition = 0
		prismatic.Speed = CONFIG.elevatorSpeed
		prismatic.ServoMaxForce = math.huge
		prismatic.Parent = platform

		-- Folders the control script looks for.
		local markings = Instance.new("Folder")
		markings.Name = "Markings"
		markings.Parent = model

		local rails = Instance.new("Folder")
		rails.Name = "SafetyRails"
		rails.Parent = model

		local beacons = Instance.new("Folder")
		beacons.Name = "Beacons"
		beacons.Parent = model

		local controls = Instance.new("Folder")
		controls.Name = "Controls"
		controls.Parent = model

		-- Safety stanchions: hidden while the platform is up, raised by the
		-- script whenever there is an open hole in the flight deck.
		local half = ELEV_GAP / 2
		local railRuns = {
			{ Vector3.new(s * 46.4, Y.flight, z - half - 0.6), Vector3.new(s * 46.4, Y.flight, z + half + 0.6) },
			{ Vector3.new(s * 46.4, Y.flight, z - half - 0.6), Vector3.new(s * 91.5, Y.flight, z - half - 0.6) },
			{ Vector3.new(s * 46.4, Y.flight, z + half + 0.6), Vector3.new(s * 91.5, Y.flight, z + half + 0.6) },
		}
		for runIndex, run in ipairs(railRuns) do
			local a, b = run[1], run[2]
			for _, h in ipairs({ 1.6, 3.2 }) do
				local bar = decor(beam(rails, "SafetyCable", a + UP * h, b + UP * h, 0.25, 0.25, COLOR.yellow, MAT.smooth))
				bar.Transparency = 1
				bar:SetAttribute("RaisedTransparency", 0)
				bar:SetAttribute("RaisedCollide", false)
			end
			local posts = math.ceil((b - a).Magnitude / 9)
			local firstPost = (runIndex == 1) and 0 or 1 -- corner posts are shared
			for k = firstPost, posts do
				local p = a + (b - a) * (k / posts)
				local post = decor(beam(rails, "SafetyStanchion", p, p + UP * 3.3, 0.35, 0.35, COLOR.yellow, MAT.smooth))
				post.Transparency = 1
				post:SetAttribute("RaisedTransparency", 0)
				post:SetAttribute("RaisedCollide", false)
			end
			local collider = beam(rails, "SafetyCollider", a + UP * 1.75, b + UP * 1.75, 0.5, 3.5, COLOR.yellow)
			collider.Transparency = 1
			collider.CanCollide = false
			collider.CanQuery = false
			collider.CastShadow = false
			collider:SetAttribute("RaisedTransparency", 1)
			collider:SetAttribute("RaisedCollide", true)
		end

		-- Warning beacons: two on the flight deck, one over the hangar door.
		local beaconSpots = {
			Vector3.new(s * 45, Y.flight + 0.4, z - half - 2),
			Vector3.new(s * 45, Y.flight + 0.4, z + half + 2),
			Vector3.new(s * 43.6, 39, z),
		}
		for _, p in ipairs(beaconSpots) do
			local beacon = glow(beacons, "Beacon", p, Vector3.new(0.9, 0.8, 0.9), COLOR.amberOff)
			beacon.Material = MAT.smooth
		end

		-- Control stations: flight deck edge and hangar wall.
		local function control(name, x0, x1, y0, y1, z0, z1)
			local box = block(controls, name, x0, x1, y0, y1, z0, z1, COLOR.yellow, MAT.smooth)
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "ElevatorPrompt"
			prompt.ObjectText = "Elevator " .. e.id
			prompt.ActionText = "Lower elevator"
			prompt.HoldDuration = 0.5
			prompt.MaxActivationDistance = 12
			prompt.RequiresLineOfSight = false
			prompt.Parent = box
			return box
		end
		control("DeckControl", s * 90, s * 91.4, Y.flight, Y.flight + 3.6, z - half - 3.4, z - half - 2.2)
		control("HangarControl", s * 43.5, s * 44, Y.main + 3, Y.main + 5, e.hangarPanelZ - 0.7, e.hangarPanelZ + 0.7)

		-- Control panel on the platform itself, at the outboard aft corner, so
		-- a player can ride it up or down. It is welded to the platform and
		-- moves with it.
		local top = upY + size.Y / 2
		local px, pz = s * 89, z + 33.5
		local pedestal = block(controls, "PlatformControlPedestal", px - 0.6, px + 0.6, top, top + 2.8, pz - 0.6, pz + 0.6, COLOR.hazeDark)
		pedestal.Massless = true
		weldTo(platform, pedestal)

		local head = control("PlatformControl", px - 0.8, px + 0.8, top + 2.8, top + 4, pz - 0.5, pz + 0.5)
		head.Massless = true
		weldTo(platform, head)
		head:FindFirstChild("ElevatorPrompt").MaxActivationDistance = 8

		local indicator = glow(controls, "PlatformControlLamp", Vector3.new(px, top + 4.2, pz), Vector3.new(0.5, 0.4, 0.5), COLOR.green)
		weldTo(platform, indicator)

		-- Link to the sliding hangar door so the script can open it.
		local doorRef = Instance.new("ObjectValue")
		doorRef.Name = "HangarDoor"
		doorRef.Value = ctx.elevatorDoors and ctx.elevatorDoors[e.id] or nil
		doorRef.Parent = model

		model.Parent = ctx.folders.Elevators
		CollectionService:AddTag(model, "CarrierElevator")

		table.insert(ctx.elevatorRects, {
			x0 = x - size.X / 2,
			x1 = x + size.X / 2,
			z0 = z - size.Z / 2,
			z1 = z + size.Z / 2,
			platform = platform,
			markings = markings,
		})
	end
end

-- =============================================================
-- FLIGHT DECK MARKINGS, WIRES, CATAPULTS, DECK LIGHTS
-- =============================================================

-- Returns the elevator rectangle under a deck point (or nil).
local function elevatorAt(ctx, x, z)
	for _, r in ipairs(ctx.elevatorRects or {}) do
		if x > r.x0 and x < r.x1 and z > r.z0 and z < r.z1 then
			return r
		end
	end
	return nil
end

-- Paint that lands on an elevator has to ride the platform.
local function settleOnDeck(ctx, part, x, z)
	local rect = elevatorAt(ctx, x, z)
	if rect then
		part.Parent = rect.markings
		weldTo(rect.platform, part)
	end
end

-- Painted line from a to b (Y ignored). Split wherever it crosses the edge
-- of an elevator so each piece belongs to either the deck or the platform.
local function stripe(ctx, name, a, b, width, color, layer)
	local ts = { 0, 1 }
	local dx, dz = b.X - a.X, b.Z - a.Z

	for _, r in ipairs(ctx.elevatorRects or {}) do
		if math.abs(dx) > 0.0001 then
			for _, xv in ipairs({ r.x0, r.x1 }) do
				local t = (xv - a.X) / dx
				if t > 0.001 and t < 0.999 then
					table.insert(ts, t)
				end
			end
		end
		if math.abs(dz) > 0.0001 then
			for _, zv in ipairs({ r.z0, r.z1 }) do
				local t = (zv - a.Z) / dz
				if t > 0.001 and t < 0.999 then
					table.insert(ts, t)
				end
			end
		end
	end
	table.sort(ts)

	local y = Y.flight + 0.04 + (layer or 0) * 0.02
	for i = 1, #ts - 1 do
		local t0, t1 = ts[i], ts[i + 1]
		if t1 - t0 > 0.0005 then
			local p0 = Vector3.new(a.X + dx * t0, y, a.Z + dz * t0)
			local p1 = Vector3.new(a.X + dx * t1, y, a.Z + dz * t1)
			if (p1 - p0).Magnitude > 0.05 then
				local part = decor(beam(ctx.folders.Markings, name, p0, p1, width, 0.06, color, MAT.smooth))
				settleOnDeck(ctx, part, (p0.X + p1.X) / 2, (p0.Z + p1.Z) / 2)
			end
		end
	end
end

local function dashed(ctx, name, a, b, width, colors, dashLength, gapLength, layer)
	local total = (b - a).Magnitude
	local dir = (b - a).Unit
	local pos, i = 0, 0
	while pos < total - 0.01 do
		local stop = math.min(pos + dashLength, total)
		stripe(ctx, name, a + dir * pos, a + dir * stop, width, colors[i % #colors + 1], layer)
		pos = stop + gapLength
		i = i + 1
	end
end

local function deckLight(ctx, name, x, z, color)
	local part = glow(ctx.folders.Lights, name, Vector3.new(x, Y.flight + 0.1, z), Vector3.new(0.9, 0.2, 0.9), color)
	settleOnDeck(ctx, part, x, z)
	return part
end

-- Flight deck outline, bow to stern, used for edge lines and edge lights.
local DECK_OUTLINE = {
	starboard = { { 42, -475 }, { 62, -300 }, { 62, -262 }, { 92, -222 }, { 92, 330 }, { 60, 475 } },
	port = { { -42, -475 }, { -62, -300 }, { -62, -265 }, { -128, -225 }, { -128, 120 }, { -92, 165 }, { -92, 330 }, { -60, 475 } },
}

-- Grid of flush tie-down points (pad eyes), drawn on one flat panel so a
-- whole parking area costs a single part.
local function tieDownGrid(parent, name, x0, x1, z0, z1, yTop, spacing)
	if not CONFIG.build.signs then
		return
	end
	local w, h = x1 - x0, z1 - z0
	local _, gui = panel(parent, name, Vector3.new((x0 + x1) / 2, yTop + 0.03, (z0 + z1) / 2), UP, Vector3.new(0, 0, -1), w, h, {
		transparent = true,
		pixelsPerStud = 12,
	})
	local nx, nz = math.floor(w / spacing), math.floor(h / spacing)
	for i = 0, nx do
		for j = 0, nz do
			local fx = (0.5 * spacing + i * spacing) / w
			local fz = (0.5 * spacing + j * spacing) / h
			if fx < 1 and fz < 1 then
				guiBox(gui, fx, fz, 0.7 / w, 0.7 / h, COLOR.black, { round = true, centered = true })
			end
		end
	end
end

-- Numbered helicopter landing spot: white circle with its number.
local function helicopterSpot(parent, number, center, heading)
	if not CONFIG.build.signs then
		return
	end
	local d = 16
	local _, gui = panel(parent, "HelicopterSpot" .. number, center + UP * (Y.flight + 0.05), UP, heading, d, d, { transparent = true, range = 400 })
	guiBox(gui, 0.5, 0.5, 0.94, 0.94, COLOR.white, { round = true, square = true, centered = true, hollow = true, outline = COLOR.white, outlineWidth = 10 })
	guiBox(gui, 0.4875, 0.02, 0.025, 0.25, COLOR.white, { z = 2 }) -- lineup line
	guiText(gui, tostring(number), 0.3, 0.3, 0.4, 0.4, COLOR.white)
end

local function buildMarkings(ctx)
	local f = ctx.folders.Markings
	local white, yellow, red = COLOR.white, COLOR.yellow, COLOR.red

	-- ----- Angled landing area -----
	local angle = math.rad(CONFIG.angledDeckDegrees)
	local origin = Vector3.new(8, 0, 475) -- centerline at the ramp
	local dir = Vector3.new(-math.sin(angle), 0, -math.cos(angle)) -- direction of landing
	local right = Vector3.new(math.cos(angle), 0, -math.sin(angle)) -- toward starboard

	local function LA(distance, offset)
		return origin + dir * distance + right * offset
	end
	ctx.landingArea = LA

	-- Centerline: 3 ft wide, alternating 45 ft yellow and white segments
	-- (1 stud is about 1.15 ft at this scale).
	dashed(ctx, "LandingCenterline", LA(8, 0), LA(700, 0), 2.6, { yellow, white }, 39, 0, 2)
	stripe(ctx, "LandingEdgeStarboard", LA(8, 30), LA(700, 30), 1.4, white, 1)
	stripe(ctx, "LandingEdgePort", LA(8, -30), LA(665, -30), 1.4, white, 1)
	stripe(ctx, "LandingRampEdge", LA(8, -30), LA(8, 30), 1.4, white, 1)
	-- Foul line (safe parking line): alternating red and white 6 ft segments.
	dashed(ctx, "FoulLine", LA(10, 36), LA(660, 36), 0.9, { red, white }, 5.2, 0, 1)

	-- Arresting wires across the landing area.
	for i = 1, CONFIG.arrestingWireCount do
		local distance = 110 + (i - 1) * 30
		local a, b = LA(distance, -34), LA(distance, 34)
		local wire = cyl(f, "ArrestingWire" .. i, a + UP * (Y.flight + 0.2), b + UP * (Y.flight + 0.2), 0.35, COLOR.dark)
		wire.CanCollide = false
		wire.CanTouch = true
		wire.CastShadow = false
		wire:SetAttribute("WireNumber", i)
		CollectionService:AddTag(wire, "ArrestingWire")

		for _, p in ipairs({ a, b }) do
			decor(block(f, "WireSheave", p.X - 1, p.X + 1, Y.flight, Y.flight + 0.3, p.Z - 1, p.Z + 1, COLOR.dark))
		end

		-- bow-spring supports that hold the wire up off the deck
		for k = 1, 6 do
			local p = a + (b - a) * (k / 7)
			decor(make(f, "Part", {
				Name = "WireSupport",
				Size = Vector3.new(0.4, 0.5, 2.2),
				CFrame = frameAlongZ(Vector3.new(p.X, Y.flight + 0.12, p.Z), right),
				Color = COLOR.yellow,
				Material = MAT.smooth,
			}))
		end

		-- wire number painted at the port end
		local label = LA(distance + 3, -26)
		sign(f, "WireNumber", Vector3.new(label.X, Y.flight + 0.06, label.Z), UP, -dir, 3, 3, tostring(i), { transparent = true })
	end

	-- ----- Catapults -----
	local catapults = {
		{ Vector3.new(25, 0, -190), Vector3.new(25, 0, -462) }, -- Cat 1, bow starboard
		{ Vector3.new(-25, 0, -190), Vector3.new(-25, 0, -462) }, -- Cat 2, bow port
		{ Vector3.new(-45, 0, 50), Vector3.new(-88, 0, -205) }, -- Cat 3, waist
		{ Vector3.new(-80, 0, 30), Vector3.new(-118, 0, -200) }, -- Cat 4, waist
	}
	for i = 1, math.min(CONFIG.catapultCount, #catapults) do
		local a, b = catapults[i][1], catapults[i][2]
		local along = (b - a).Unit

		stripe(ctx, "CatapultTrack" .. i, a, b, 2.2, COLOR.dark, 4)
		stripe(ctx, "CatapultTrackEdge" .. i, a, b, 3.2, COLOR.hazeDark, 3)

		local shuttleAt = a + along * 6
		local shuttle = make(f, "Part", {
			Name = "CatapultShuttle" .. i,
			Size = Vector3.new(1.6, 0.5, 3.5),
			CFrame = frameAlongZ(Vector3.new(shuttleAt.X, Y.flight + 0.35, shuttleAt.Z), along),
			Color = COLOR.haze,
		})
		decor(shuttle)
		shuttle:SetAttribute("CatapultNumber", i)
		shuttle:SetAttribute("TrackStart", Vector3.new(a.X, Y.flight, a.Z))
		shuttle:SetAttribute("TrackEnd", Vector3.new(b.X, Y.flight, b.Z))
		CollectionService:AddTag(shuttle, "CatapultShuttle")

		-- jet blast deflector panel (lying flat) behind the launch position
		stripe(ctx, "JetBlastDeflector" .. i, a - along * 10, a - along * 22, 18, COLOR.hazeDark, 3)
		stripe(ctx, "JetBlastDeflectorEdge" .. i, a - along * 9.5, a - along * 22.5, 19, yellow, 2)
		local hinge = a - along * 10
		decor(beam(f, "JetBlastDeflectorHinge" .. i, hinge + Vector3.new(0, Y.flight + 0.15, 0) - UP:Cross(along) * 9, hinge + Vector3.new(0, Y.flight + 0.15, 0) + UP:Cross(along) * 9, 0.5, 0.3, COLOR.dark))

		-- catapult number, read by the pilot taxiing up to the shuttle
		local side = UP:Cross(along)
		local numberAt = a + along * 14 + side * ((i % 2 == 1) and -6 or 6)
		sign(f, "CatapultNumber" .. i, Vector3.new(numberAt.X, Y.flight + 0.06, numberAt.Z), UP, along, 5, 5, tostring(i), {
			transparent = true,
			textColor = white,
			range = 400,
		})

		-- shot line (catapult safe parking line): red and white on the bow,
		-- yellow on the waist (the waist is part of the landing area)
		local offset = side * ((i == 1 or i == 3) and -9 or 9)
		if i <= 2 then
			dashed(ctx, "ShotLine" .. i, a + offset, b + offset + along * -8, 0.9, { red, white }, 5.2, 0, 1)
		else
			stripe(ctx, "ShotLine" .. i, a + offset, b + offset, 0.9, yellow, 1)
		end
	end

	-- ----- Elevator outlines: alternating red and yellow ("moving parts") -----
	for _, r in ipairs(ctx.elevatorRects) do
		local i = 1.4
		local c = {
			Vector3.new(r.x0 + i, 0, r.z0 + i),
			Vector3.new(r.x1 - i, 0, r.z0 + i),
			Vector3.new(r.x1 - i, 0, r.z1 - i),
			Vector3.new(r.x0 + i, 0, r.z1 - i),
		}
		for k = 1, 4 do
			-- pinwheel: each side starts half a width past its corner and runs half a
			-- width past the next, so the corners are painted once (no overlap flicker)
			local a, b = c[k], c[k % 4 + 1]
			local dir = (b - a).Unit
			dashed(ctx, "ElevatorOutline", a + dir * 0.6, b + dir * 0.6, 1.2, { red, yellow }, 4, 0, 5)
		end
	end

	-- ----- Deck edge line -----
	for _, outline in pairs(DECK_OUTLINE) do
		for k = 1, #outline - 1 do
			local p, q = outline[k], outline[k + 1]
			local sp = (p[1] > 0) and 1 or -1
			stripe(ctx, "DeckEdgeLine", Vector3.new(p[1] - sp * 2, 0, p[2]), Vector3.new(q[1] - sp * 2, 0, q[2]), 0.8, white, 0)
		end
	end
	stripe(ctx, "DeckEdgeLine", Vector3.new(-40, 0, -473), Vector3.new(40, 0, -473), 0.8, white, 0)
	dashed(ctx, "RampLine", Vector3.new(-58, 0, 473), Vector3.new(58, 0, 473), 2, { yellow, COLOR.dark }, 6, 0, 0)

	-- ----- Hull numbers on the flight deck -----
	local number = CONFIG.hullNumber
	sign(f, "DeckNumberBow", Vector3.new(0, Y.flight + 0.2, -418), UP, Vector3.new(0, 0, 1), 42, 38, number, { transparent = true, range = false })
	sign(f, "DeckNumberStern", Vector3.new(54, Y.flight + 0.2, 408), UP, Vector3.new(0, 0, -1), 24, 22, number, { transparent = true, range = false })

	-- ----- Helicopter landing spots (nine) -----
	local fwd = Vector3.new(0, 0, -1)
	local spots = {
		{ 38, -345 },
		{ 38, -270 },
		{ 75, -205 },
		{ -62, -95 },
		{ -102, -125 },
		{ -60, 5 },
		{ -102, -30 },
		{ 70, 310 },
		{ -20, 380 },
	}
	for k, p in ipairs(spots) do
		helicopterSpot(f, k, Vector3.new(p[1], 0, p[2]), fwd)
	end

	-- ----- Tie-down points in the parking areas -----
	tieDownGrid(f, "TieDowns", 4, 40, -300, -200, Y.flight, 6)
	tieDownGrid(f, "TieDowns", 50, 90, -108, -28, Y.flight, 6)
	tieDownGrid(f, "TieDowns", 50, 68, 168, 208, Y.flight, 6)
	tieDownGrid(f, "TieDowns", 40, 58, 335, 465, Y.flight, 6)
	tieDownGrid(f, "TieDowns", -40, -4, -300, -200, Y.flight, 6)
end

-- =============================================================
-- HANGAR DECK MARKINGS
-- =============================================================

local function buildHangarMarkings(ctx)
	local f = ctx.folders.HangarDeck
	local y = Y.main
	local function paint(name, x0, x1, z0, z1, color, layer)
		local part = block(f, name, x0, x1, y, y + 0.04 + (layer or 0) * 0.01, z0, z1, color, MAT.smooth)
		if part then
			decor(part)
		end
	end
	local function dashedZ(name, x, z0, z1, width, colors, dash)
		local k, z = 0, z0
		while z < z1 - 0.01 do
			local stop = math.min(z + dash, z1)
			paint(name, x - width / 2, x + width / 2, z, stop, colors[k % #colors + 1], 1)
			z, k = stop, k + 1
		end
	end
	local function dashedX(name, z, x0, x1, width, colors, dash)
		local k, x = 0, x0
		while x < x1 - 0.01 do
			local stop = math.min(x + dash, x1)
			paint(name, x, stop, z - width / 2, z + width / 2, colors[k % #colors + 1], 1)
			x, k = stop, k + 1
		end
	end

	local bays = { { -HANGAR_Z + 1.5, -69 }, { -67, 99 }, { 101, HANGAR_Z - 1.5 } }

	for b, bay in ipairs(bays) do
		local z0, z1 = bay[1] + 0.5, bay[2] - 0.5

		-- yellow safety lines 5 studs in from the hangar walls
		for _, s in ipairs(SIDES) do
			paint("HangarSafetyLine", s * 38.4, s * 39.2, z0 + 4, z1 - 4, COLOR.yellow)
		end
		paint("HangarSafetyLine", -39.2, 39.2, z0 + 4, z0 + 4.8, COLOR.yellow)
		paint("HangarSafetyLine", -39.2, 39.2, z1 - 4.8, z1 - 4, COLOR.yellow)

		-- fire lane down the middle, kept clear of parked aircraft
		for _, s in ipairs(SIDES) do
			paint("FireLane", s * 4.6, s * 5.2, z0 + 5, z1 - 5, COLOR.red)
		end
		if CONFIG.build.signs then
			for _, zl in ipairs({ z0 + 20, z1 - 20 }) do
				sign(f, "FireLaneStencil", Vector3.new(0, y + 0.06, zl), UP, Vector3.new(0, 0, -1), 8.6, 2.2, "FIRE LANE - KEEP CLEAR", {
					transparent = true,
					textColor = COLOR.red,
				})
			end
			sign(f, "BayNumber", Vector3.new(0, y + 0.06, (z0 + z1) / 2), UP, Vector3.new(0, 0, -1), 8.6, 6, tostring(b), {
				transparent = true,
				textColor = COLOR.white,
				range = 300,
			})
		end

		-- tie-down points in the parking areas either side of the fire lane
		for _, s in ipairs(SIDES) do
			tieDownGrid(f, "HangarTieDowns", math.min(s * 6, s * 38), math.max(s * 6, s * 38), z0 + 5, z1 - 5, y, 7)
		end
	end

	-- moving parts: red and yellow lines along every elevator door and the
	-- hangar division doors
	for _, e in ipairs(ELEVATORS) do
		dashedZ("ElevatorDoorLine", e.side * 41.8, e.z - ELEV_GAP / 2, e.z + ELEV_GAP / 2, 0.8, { COLOR.red, COLOR.yellow }, 3)
	end
	for _, zd in ipairs({ -68, 100 }) do
		for _, dz in ipairs({ -1.6, 3.6 }) do
			dashedX("DivisionDoorLine", zd + dz, -40, 40, 0.8, { COLOR.red, COLOR.yellow }, 3)
		end
	end

	-- keep-clear boxes in front of every ladder trunk door
	for _, t in ipairs(TRUNKS) do
		local s = t.side
		local xa, xb = s * 38.5, s * 43.9
		local lo, hi = math.min(xa, xb), math.max(xa, xb)
		paint("KeepClearBox", lo, hi, t.z - 3.4, t.z - 2.8, COLOR.yellow)
		paint("KeepClearBox", lo, hi, t.z + 2.8, t.z + 3.4, COLOR.yellow)
		paint("KeepClearBox", (s == 1) and lo or (hi - 0.6), (s == 1) and (lo + 0.6) or hi, t.z - 2.8, t.z + 2.8, COLOR.yellow)
		if CONFIG.build.signs then
			sign(f, "KeepClearStencil", Vector3.new(s * 41.4, y + 0.06, t.z), UP, Vector3.new(-s, 0, 0), 5, 1.4, "KEEP CLEAR", {
				transparent = true,
				textColor = COLOR.yellow,
			})
		end
	end

	-- fire stations on the hangar walls: hose reel, red / white deck box
	local stations = {
		{ -1, -250 },
		{ -1, -100 },
		{ -1, 130 },
		{ -1, 280 },
		{ 1, -60 },
		{ 1, 75 },
		{ 1, 170 },
	}
	for _, st in ipairs(stations) do
		local s, z = st[1], st[2]
		local wallFace = s * 44
		decor(cyl(f, "FireHoseReel", Vector3.new(wallFace - s * 0.5, y + 4.2, z), Vector3.new(wallFace - s * 1.3, y + 4.2, z), 2.6, COLOR.red, MAT.smooth))
		decor(cyl(f, "FireHoseReelHub", Vector3.new(wallFace + s * 0.1, y + 4.2, z), Vector3.new(wallFace - s * 0.55, y + 4.2, z), 0.5, COLOR.dark, MAT.smooth))
		decor(block(f, "FireStationValve", wallFace - s * 0.4, wallFace, y + 1, y + 2.6, z + 1.8, z + 2.4, COLOR.red, MAT.smooth))
		dashedZ("FireStationBox", s * 41.6, z - 3, z + 3, 0.5, { COLOR.red, COLOR.white }, 1)
		dashedX("FireStationBox", z - 3, math.min(s * 41.6, s * 44), math.max(s * 41.6, s * 44), 0.5, { COLOR.red, COLOR.white }, 1)
		dashedX("FireStationBox", z + 3, math.min(s * 41.6, s * 44), math.max(s * 41.6, s * 44), 0.5, { COLOR.red, COLOR.white }, 1)
		if CONFIG.build.signs then
			sign(f, "FireStationSign", Vector3.new(wallFace - s * 0.06, y + 7, z), Vector3.new(-s, 0, 0), UP, 4, 1.2, "FIRE STATION", {
				background = COLOR.red,
				textColor = COLOR.white,
			})
		end
	end
end

local function buildDeckLights(ctx)
	local f = ctx.folders.Lights

	-- Blue deck edge lights.
	for _, outline in pairs(DECK_OUTLINE) do
		for k = 1, #outline - 1 do
			local p, q = outline[k], outline[k + 1]
			local a, b = Vector3.new(p[1], 0, p[2]), Vector3.new(q[1], 0, q[2])
			local length = (b - a).Magnitude
			local count = math.max(1, math.floor(length / 30))
			for n = 0, count - 1 do
				local pt = a + (b - a) * ((n + 0.5) / count)
				local s = (pt.X > 0) and 1 or -1
				local onElevatorEdge = math.abs(math.abs(pt.X) - 92) < 0.5 and inElevatorGap(s, pt.Z, ELEV_GAP / 2 + 2)
				if not onElevatorEdge then
					deckLight(ctx, "DeckEdgeLight", pt.X - s * 0.8, pt.Z, COLOR.blue)
				end
			end
		end
	end

	-- White landing centerline lights.
	local LA = ctx.landingArea
	if LA then
		for distance = 20, 690, 26 do
			local p = LA(distance, 0)
			deckLight(ctx, "LandingCenterlineLight", p.X, p.Z, COLOR.white)
		end
	end

	-- Red drop lights down the stern, lined up with the landing centerline.
	glow(f, "DropLights", Vector3.new(8, 36, 452.6), Vector3.new(0.6, 14, 0.3), COLOR.red)
	glow(f, "SternLight", Vector3.new(0, 47, 452.6), Vector3.new(1, 0.8, 0.3), COLOR.white)

	-- Optical landing system ("meatball") on the port deck edge.
	local lx, lz = -133, 41
	block(f, "LandingSystemPlatform", -138, -128, 48.5, 49.5, 30, 52, COLOR.hazeDark, MAT.plate)
	prism(f, "LandingSystemSupport", Vector3.new(-128, 48.5, 41), Vector3.new(-9, 0, 0), Vector3.new(0, -6, 0), 18)
	decor(block(f, "LandingSystemPost", lx - 0.5, lx + 0.5, 49.5, 51.5, lz - 0.5, lz + 0.5, COLOR.hazeDark))
	decor(block(f, "LandingSystemLens", lx - 1.2, lx + 1.2, 51.5, 57, lz - 0.6, lz + 0.6, COLOR.dark))
	for k = 0, 4 do
		glow(f, "LensCell", Vector3.new(lx, 52.3 + k * 0.95, lz + 0.65), Vector3.new(1.4, 0.7, 0.2), COLOR.amber)
	end
	for _, s in ipairs(SIDES) do
		decor(block(f, "DatumArm", lx + s * 1.2, lx + s * 5.2, 54, 54.5, lz - 0.3, lz + 0.3, COLOR.dark))
		glow(f, "DatumLights", Vector3.new(lx + s * 3.2, 54.25, lz + 0.35), Vector3.new(3.6, 0.4, 0.2), COLOR.green)
		glow(f, "WaveOffLights", Vector3.new(lx + s * 1.9, 56.2, lz + 0.65), Vector3.new(0.5, 1.6, 0.2), COLOR.red)
	end
end

-- =============================================================
-- NAVIGATION: "you are here" directory boards
-- =============================================================

-- A board with a small plan of the ship and the way to the main places.
-- It hangs on a wall that faces `normal`; (x, z) is where the reader stands.
local function directoryBoard(parent, pos, normal, here, lines)
	local width, height = 10, 6
	local plate, gui = panel(parent, "DirectoryBoard", pos, normal, UP, width, height, { background = COLOR.signBlue, range = 90 })
	guiBox(gui, 0, 0, 1, 0.012, COLOR.yellow)
	guiText(gui, "USS " .. CONFIG.shipName .. "  -  SHIP DIRECTORY", 0.02, 0.025, 0.96, 0.09, COLOR.yellow)

	-- plan of the ship, drawn the way the reader sees it (their right is the
	-- board's right)
	local right = signRight(normal)
	local map = guiBox(gui, 0.03, 0.14, 0.94, 0.3, Color3.fromRGB(12, 24, 50), { outline = COLOR.white, outlineWidth = 1 })
	local function u(z)
		local t = (z + 475) / 950
		return (right.Z > 0) and t or (1 - t)
	end
	local function v(x)
		-- top of the plan is the side the reader is facing
		return 0.5 + (x * normal.X) / 290
	end
	local function area(x0, x1, z0, z1, color, opts)
		local ua, ub = math.min(u(z0), u(z1)), math.max(u(z0), u(z1))
		local va, vb = math.min(v(x0), v(x1)), math.max(v(x0), v(x1))
		return guiBox(map, ua, va, ub - ua, vb - va, color, opts)
	end

	area(-58.5, 58.5, -452, 452, Color3.fromRGB(96, 104, 112))
	area(-128, -58.5, -225, 120, Color3.fromRGB(70, 78, 86)) -- angled deck
	area(-45.5, 45.5, -298, 298, Color3.fromRGB(150, 158, 164)) -- hangar
	for _, e in ipairs(ELEVATORS) do
		area(e.side * 47, e.side * 92, e.z - 37, e.z + 37, Color3.fromRGB(70, 120, 200))
	end
	area(64, 90, 85, 165, COLOR.black) -- island
	for _, t in ipairs(TRUNKS) do
		area(t.side * 47, t.side * 56, t.z - 9, t.z + 9, COLOR.yellow, { z = 2 })
	end
	for _, ca in ipairs(CATWALK_ACCESS) do
		area(ca.side * 60, ca.side * 96, ca.z - 9, ca.z + 9, COLOR.green, { z = 2 })
	end
	guiBox(map, u(here.Z), v(here.X), 0.09, 0.09, COLOR.red, { centered = true, square = true, round = true, z = 4, outline = COLOR.white, outlineWidth = 1 })

	local bowLeft = u(-475) < 0.5
	guiText(gui, bowLeft and "<-- BOW" or "<-- STERN", 0.03, 0.445, 0.25, 0.045, COLOR.white)
	guiText(gui, bowLeft and "STERN -->" or "BOW -->", 0.72, 0.445, 0.25, 0.045, COLOR.white)
	guiText(gui, "RED = YOU ARE HERE   YELLOW = LADDER TRUNK   GREEN = CATWALK DOOR (03)   BLUE = ELEVATOR", 0.29, 0.445, 0.42, 0.045, COLOR.white)

	local rowHeight = 0.48 / #lines
	for i, line in ipairs(lines) do
		local label = guiText(gui, line, 0.03, 0.5 + (i - 1) * rowHeight, 0.94, rowHeight * 0.88, (i == 1) and COLOR.yellow or COLOR.white)
		label.TextXAlignment = Enum.TextXAlignment.Left
	end
	return plate
end

local function buildNavigation(ctx)
	if not CONFIG.build.signs then
		return
	end
	local f = ctx.folders.HangarDeck
	local floorTop = Y.main

	local stbdAccess, portAccess = CATWALK_ACCESS[1], CATWALK_ACCESS[2]
	local routes = {
		"FLIGHT DECK:  ISLAND LADDER FR " .. frameAt(150) .. " STBD (FROM 03)  /  CATWALK DOORS ON 03: FR " .. frameAt(stbdAccess.z) .. " STBD, FR " .. frameAt(portAccess.z) .. " PORT  /  ELEVATORS 1-4",
		"03 GALLERY (CDC, READY ROOMS, AIR OPS):  UP ANY LADDER TRUNK",
		"2ND DECK (MESS, MEDICAL, BERTHING)  -  3RD  -  4TH DECK:  DOWN ANY LADDER TRUNK",
		"BRIDGE (09)  -  PRI-FLY (010)  -  FLAG BRIDGE (08):  ISLAND, STBD SIDE FR " .. frameAt(150),
		"FORECASTLE: FORWARD  /  AIRCRAFT SHOPS AND FANTAIL: AFT",
	}

	-- beside every ladder trunk door in the hangar
	for i, t in ipairs(TRUNKS) do
		local s = t.side
		local z = t.z - 11
		local lines = { "YOU ARE HERE:  MAIN DECK - HANGAR  FR " .. frameAt(z) .. ((s == 1) and "  STBD" or "  PORT") .. "  -  LADDER TRUNK " .. i }
		for _, r in ipairs(routes) do
			table.insert(lines, r)
		end
		if math.abs(z - 8 - 100) < 12 then
			-- a hangar division door stands here: hang the board on its bulkhead
			directoryBoard(f, Vector3.new(s * 38, floorTop + 5.4, 98.94), Vector3.new(0, 0, -1), Vector3.new(s * 38, 0, 96), lines)
		else
			local zb = t.z - 20
			directoryBoard(f, Vector3.new(s * 43.94, floorTop + 5.4, zb), Vector3.new(-s, 0, 0), Vector3.new(s * 44, 0, zb), lines)
		end
	end

	-- in the fantail
	do
		local lines = { "YOU ARE HERE:  MAIN DECK - FANTAIL  FR " .. frameAt(421) }
		for _, r in ipairs(routes) do
			table.insert(lines, r)
		end
		directoryBoard(f, Vector3.new(14, floorTop + 5.4, 420.81), Vector3.new(0, 0, 1), Vector3.new(14, 0, 425), lines)
	end

	-- big direction signs high on the hangar walls
	for _, s in ipairs(SIDES) do
		local sideName = (s == 1) and "STBD" or "PORT"
		for _, t in ipairs(TRUNKS) do
			if t.side == s then
				sign(f, "HangarDirectionSign", Vector3.new(s * 43.94, floorTop + 13.4, t.z), Vector3.new(-s, 0, 0), UP, 22, 2.4, "LADDER  -  UP: 03 GALLERY / FLIGHT DECK   DOWN: 2ND DECK", {
					background = COLOR.yellow,
					textColor = COLOR.black,
					range = 300,
				})
			end
		end
		sign(f, "HangarDirectionSign", Vector3.new(s * 43.94, floorTop + 13.4, -285), Vector3.new(-s, 0, 0), UP, 14, 2.4, arrowLine(Vector3.new(-s, 0, 0), Vector3.new(0, 0, -1), "FORECASTLE"), { range = 300 })
		sign(f, "HangarDirectionSign", Vector3.new(s * 43.94, floorTop + 13.4, 288), Vector3.new(-s, 0, 0), UP, 14, 2.4, arrowLine(Vector3.new(-s, 0, 0), Vector3.new(0, 0, 1), sideName .. " SHOPS / FANTAIL"), { range = 300 })
	end
end
-- =============================================================
-- OUTFIT: furniture in every compartment, pipes and cable trays along the
-- passageways and rooms, deck beams under every overhead, and the safety
-- fittings a real ship has on its bulkheads (fire stations, extinguishers,
-- sound-powered phones, EEBD lockers, battle lanterns, warning signs).
--
-- Everything goes in the "Outfit" folder (Furniture / Piping / Overhead /
-- Safety) so a low-detail client can drop whole groups later. Nothing here
-- changes a wall, a door or a deck: the pass first indexes what is already
-- built and every new piece fits around it (lights, ladders, signs, door
-- frames, deck openings).
-- =============================================================

-- (wrapped in a function: the builder is near the 200-locals limit of a chunk)
local buildOutfit = (function()

local OC = {
	frame = Color3.fromRGB(152, 156, 158),
	mattress = Color3.fromRGB(44, 62, 108),
	pillow = Color3.fromRGB(226, 228, 222),
	locker = Color3.fromRGB(168, 174, 176),
	lockerDark = Color3.fromRGB(110, 116, 120),
	formica = Color3.fromRGB(196, 184, 160),
	wood = Color3.fromRGB(118, 82, 52),
	woodDark = Color3.fromRGB(80, 56, 36),
	stainless = Color3.fromRGB(192, 196, 198),
	cushion = Color3.fromRGB(52, 74, 116),
	leather = Color3.fromRGB(96, 60, 40),
	rug = Color3.fromRGB(104, 32, 38),
	machine = Color3.fromRGB(112, 128, 134),
	machineDark = Color3.fromRGB(70, 80, 86),
	motor = Color3.fromRGB(66, 92, 118),
	mat = Color3.fromRGB(28, 28, 30),
	ordnance = Color3.fromRGB(88, 94, 62),
	missile = Color3.fromRGB(226, 226, 220),
	pallet = Color3.fromRGB(150, 120, 80),
	red = Color3.fromRGB(176, 36, 32),
	white = Color3.fromRGB(232, 232, 228),
	medical = Color3.fromRGB(220, 226, 230),
	curtain = Color3.fromRGB(150, 186, 206),
	black = Color3.fromRGB(24, 24, 26),
	brass = Color3.fromRGB(150, 112, 52),
	blanket = Color3.fromRGB(92, 104, 88), -- Navy grey-green wool blanket
	rugBlue = Color3.fromRGB(40, 52, 86),
	goods = {
		Color3.fromRGB(176, 140, 90),
		Color3.fromRGB(150, 62, 50),
		Color3.fromRGB(70, 110, 150),
		Color3.fromRGB(200, 180, 120),
		Color3.fromRGB(90, 130, 80),
		Color3.fromRGB(210, 210, 200),
	},
}

-- pipe colours (game-readable version of the Navy marking colours)
local PIPE = {
	firemain = Color3.fromRGB(176, 36, 32),
	potable = Color3.fromRGB(44, 72, 150),
	chilled = Color3.fromRGB(120, 170, 210),
	air = Color3.fromRGB(80, 84, 88),
	service = Color3.fromRGB(214, 216, 210),
	steam = Color3.fromRGB(186, 188, 186),
	seawater = Color3.fromRGB(60, 110, 80),
	fuel = Color3.fromRGB(122, 70, 140), -- JP-5 ("grapes" purple)
	tray = Color3.fromRGB(140, 144, 146),
	cable = Color3.fromRGB(46, 48, 52),
}

local AISLE = 2 -- half width of the walkway kept down the middle of every room

-- small-room detail (pillows, handles, keyboards, drawer pulls...): on unless
-- the Mobile preset turned furnitureDetail off
local function FD(B)
	return B.detail or CONFIG.build.furnitureDetail ~= false
end

-- ---------------------------------------------------------------- obstacle index
-- Axis-aligned boxes of everything already built, in an 8-stud grid.

local OBST_CELL = 8
local OUT = nil -- state of the running outfit pass

local function obstAdd(ob, b)
	b.mark = 0
	for ix = math.floor(b[1] / OBST_CELL), math.floor(b[4] / OBST_CELL) do
		local column = ob.cells[ix]
		if not column then
			column = {}
			ob.cells[ix] = column
		end
		for iz = math.floor(b[3] / OBST_CELL), math.floor(b[6] / OBST_CELL) do
			local list = column[iz]
			if not list then
				list = {}
				column[iz] = list
			end
			list[#list + 1] = b
		end
	end
end

local function obstQuery(ob, x0, y0, z0, x1, y1, z1, eps)
	eps = eps or 0.02
	ob.stamp = ob.stamp + 1
	local stamp = ob.stamp
	local hits = {}
	for ix = math.floor(x0 / OBST_CELL), math.floor(x1 / OBST_CELL) do
		local column = ob.cells[ix]
		if column then
			for iz = math.floor(z0 / OBST_CELL), math.floor(z1 / OBST_CELL) do
				local list = column[iz]
				if list then
					for _, b in ipairs(list) do
						if b.mark ~= stamp then
							b.mark = stamp
							if b[1] < x1 - eps and b[4] > x0 + eps and b[2] < y1 - eps and b[5] > y0 + eps and b[3] < z1 - eps and b[6] > z0 + eps then
								hits[#hits + 1] = b
							end
						end
					end
				end
			end
		end
	end
	return hits
end

local function partBox(part)
	local cf, size = part.CFrame, part.Size
	local p = cf.Position
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local ex = (math.abs(r.X) * size.X + math.abs(u.X) * size.Y + math.abs(l.X) * size.Z) / 2
	local ey = (math.abs(r.Y) * size.X + math.abs(u.Y) * size.Y + math.abs(l.Y) * size.Z) / 2
	local ez = (math.abs(r.Z) * size.X + math.abs(u.Z) * size.Y + math.abs(l.Z) * size.Z) / 2
	return { p.X - ex, p.Y - ey, p.Z - ez, p.X + ex, p.Y + ey, p.Z + ez }
end

-- walls, deck plates and liners are what the outfit is fitted against,
-- not obstacles (pipes and beams run through bulkheads like real ones)
local function isStructure(part)
	local n = part.Name
	if n:find("Bulkhead") or n:find("Liner") or n:find("BowCap") or n:sub(-4) == "Deck" then
		return true
	end
	local s = part.Size
	return math.max(s.X, s.Y, s.Z) > 30
end

local function track(part)
	if part then
		local b = partBox(part)
		b.name = part.Name
		obstAdd(OUT.ob, b)
		OUT.count = OUT.count + 1
	end
	return part
end

local function isFree(x0, y0, z0, x1, y1, z1)
	if x1 < x0 then
		x0, x1 = x1, x0
	end
	if z1 < z0 then
		z0, z1 = z1, z0
	end
	return #obstQuery(OUT.ob, x0, y0, z0, x1, y1, z1) == 0
end

-- intervals minus [a, b]
local function subtract(pieces, a, b)
	local out = {}
	for _, p in ipairs(pieces) do
		if b <= p[1] or a >= p[2] then
			out[#out + 1] = p
		else
			if a > p[1] then
				out[#out + 1] = { p[1], a }
			end
			if b < p[2] then
				out[#out + 1] = { b, p[2] }
			end
		end
	end
	return out
end

-- Free stretches along one axis of a box run: axis "x" or "z"; the box is
-- [x0,x1] x [y0,y1] x [z0,z1] and the run goes over its full length.
local function freeAlong(axis, x0, y0, z0, x1, y1, z1, pad, minLen)
	if x1 < x0 then
		x0, x1 = x1, x0
	end
	if z1 < z0 then
		z0, z1 = z1, z0
	end
	local a, b = x0, x1
	if axis == "z" then
		a, b = z0, z1
	end
	local pieces = { { a, b } }
	for _, h in ipairs(obstQuery(OUT.ob, x0, y0, z0, x1, y1, z1)) do
		if axis == "z" then
			pieces = subtract(pieces, h[3] - pad, h[6] + pad)
		else
			pieces = subtract(pieces, h[1] - pad, h[4] + pad)
		end
	end
	local out = {}
	for _, p in ipairs(pieces) do
		if p[2] - p[1] >= minLen then
			out[#out + 1] = p
		end
	end
	table.sort(out, function(p, q)
		return p[1] < q[1]
	end)
	return out
end

-- ---------------------------------------------------------------- wall frames
-- A spot on a bulkhead: P = point on the wall face at floor height,
-- n = unit normal into the space, t = along the wall. a = along t,
-- y = above the floor, o = out from the wall.

local function wallFrame(P, n)
	return { P = P, n = n, t = Vector3.new(-n.Z, 0, n.X) }
end

local function wPoint(F, a, y, o)
	return F.P + F.t * a + UP * y + F.n * o
end

local function wbox(fold, F, name, a0, a1, y0, y1, o0, o1, color, mat, solid)
	local p0, p1 = wPoint(F, a0, y0, o0), wPoint(F, a1, y1, o1)
	local part = block(fold, name, p0.X, p1.X, p0.Y, p1.Y, p0.Z, p1.Z, color, mat or MAT.paint)
	if part and not solid then
		decor(part)
	end
	return track(part)
end

local function wcyl(fold, name, pa, pb, dia, color, mat)
	local part = decor(cyl(fold, name, pa, pb, dia, color, mat or MAT.paint))
	return track(part)
end

local function wFree(F, a0, a1, y0, y1, o0, o1)
	local p0, p1 = wPoint(F, a0, y0, o0), wPoint(F, a1, y1, o1)
	return isFree(math.min(p0.X, p1.X), p0.Y, math.min(p0.Z, p1.Z), math.max(p0.X, p1.X), p1.Y, math.max(p0.Z, p1.Z))
end

local function wSign(fold, F, name, a, y, w, h, lines, opts, out)
	if not CONFIG.build.signs then
		return nil
	end
	local plate = stencil(fold, name, wPoint(F, a, y, (out or 0) + 0.06), F.n, w, h, lines, opts)
	return track(plate)
end

-- first spot along the wall (trying offsets in order) where a box fits
local function wFind(F, offsets, half, y0, y1, depth)
	for _, a in ipairs(offsets) do
		if wFree(F, a - half, a + half, y0, y1, 0.01, depth) then
			return a
		end
	end
	return nil
end

-- ---------------------------------------------------------------- safety fittings

local function extinguisher(fold, F, a, h)
	wbox(fold, F, "ExtinguisherBracket", a - 0.35, a + 0.35, 2.0, 2.3, 0, 0.12, COLOR.black)
	wcyl(fold, "FireExtinguisher", wPoint(F, a, 1.6, 0.42), wPoint(F, a, 3.4, 0.42), 0.6, OC.red)
	wbox(fold, F, "ExtinguisherValve", a - 0.12, a + 0.12, 3.4, 3.75, 0.3, 0.55, COLOR.black)
	wSign(fold, F, "ExtinguisherSign", a, math.min(4.3, h - 2.4), 1.7, 0.5, { "FIRE EXTINGUISHER" }, { background = OC.red, textColor = COLOR.white })
end

local function battleLantern(fold, F, a, h)
	local y = math.min(6.2, h - 1.5)
	wbox(fold, F, "BattleLantern", a - 0.45, a + 0.45, y, y + 0.6, 0, 0.55, COLOR.yellow)
	wbox(fold, F, "BattleLanternLens", a - 0.3, a + 0.3, y + 0.1, y + 0.5, 0.55, 0.6, COLOR.amberOff, MAT.lens)
end

local function phoneStation(fold, F, a, circuit)
	wbox(fold, F, "SoundPoweredPhone", a - 0.45, a + 0.45, 3.9, 5.0, 0, 0.35, COLOR.hazeDark)
	wbox(fold, F, "PhoneHandset", a - 0.12, a + 0.12, 4.05, 4.85, 0.35, 0.5, COLOR.black)
	wSign(fold, F, "PhoneSign", a, 5.4, 1.5, 0.5, { "S/P PHONE " .. circuit }, { background = COLOR.black, textColor = COLOR.yellow })
end

local function eebdLocker(fold, F, a)
	wbox(fold, F, "EEBDLocker", a - 0.65, a + 0.65, 4.3, 5.5, 0, 0.6, COLOR.yellow)
	wSign(fold, F, "EEBDSign", a, 4.9, 1.0, 0.45, { "EEBD" }, { background = COLOR.yellow, textColor = COLOR.black, range = 40 }, 0.6)
end

-- Fire station (Navy fire plug): red backing panel, riser off the firemain,
-- gate valve with handwheel and outlet elbow, flaked hose on a rack, vari-nozzle,
-- spanner wrench and the station plate.
local function fireStation(fold, F, a, h, id)
	local red = PIPE.firemain
	local hose = Color3.fromRGB(206, 194, 160)
	local brass = OC.brass
	local top = h - 1.0 -- up into the firemain
	local ra = a - 0.9 -- riser line
	-- backing panel painted red so the station reads from down the passage
	wbox(fold, F, "FireStationPanel", a - 1.6, a + 1.7, 1.0, 5.9, 0, 0.04, red)
	-- riser with flanges, valve body, bonnet and handwheel
	wcyl(fold, "FireRiser", wPoint(F, ra, 0, 0.32), wPoint(F, ra, top, 0.32), 0.42, red)
	for _, y in ipairs({ 2.9, 4.5 }) do
		wcyl(fold, "RiserFlange", wPoint(F, ra, y, 0.32), wPoint(F, ra, y + 0.1, 0.32), 0.7, red)
	end
	wcyl(fold, "PlugValveBody", wPoint(F, ra, 3.3, 0.32), wPoint(F, ra, 4.1, 0.32), 0.75, red)
	wcyl(fold, "PlugValveBonnet", wPoint(F, ra, 3.7, 0.32), wPoint(F, ra, 3.7, 0.95), 0.32, red)
	wcyl(fold, "PlugHandwheel", wPoint(F, ra, 3.7, 0.95), wPoint(F, ra, 3.7, 1.05), 1.0, red)
	wcyl(fold, "HandwheelHub", wPoint(F, ra, 3.7, 0.9), wPoint(F, ra, 3.7, 1.12), 0.25, OC.black)
	wbox(fold, F, "HandwheelSpoke", ra - 0.45, ra + 0.45, 3.67, 3.73, 1.0, 1.04, OC.black)
	-- outlet elbow pointing down with the hose coupling (brass)
	wcyl(fold, "PlugOutlet", wPoint(F, ra, 3.4, 0.32), wPoint(F, ra + 0.55, 3.4, 0.32), 0.4, red)
	wcyl(fold, "HoseCoupling", wPoint(F, ra + 0.55, 3.4, 0.32), wPoint(F, ra + 0.55, 3.0, 0.32), 0.42, brass)
	-- hose rack: bracket arms with the hose flaked in folds on top
	wbox(fold, F, "HoseRackBack", a - 0.1, a + 1.5, 3.0, 4.6, 0.04, 0.12, OC.frame)
	for _, ax in ipairs({ a, a + 1.4 }) do
		wbox(fold, F, "HoseRackArm", ax - 0.05, ax + 0.05, 3.2, 3.3, 0.12, 0.85, OC.frame)
	end
	for k = 0, 3 do
		local y = 3.3 + k * 0.24
		wbox(fold, F, "FlakedHose", a - 0.25 + (k % 2) * 0.1, a + 1.65 - ((k + 1) % 2) * 0.1, y, y + 0.22, 0.14, 0.8, hose)
	end
	-- hose drop from the coupling to the rack
	wcyl(fold, "HoseDrop", wPoint(F, ra + 0.55, 3.0, 0.32), wPoint(F, a - 0.2, 3.35, 0.45), 0.24, hose)
	-- vari-nozzle hanging on a hook, spanner wrench beside it
	wcyl(fold, "Nozzle", wPoint(F, a + 0.7, 2.1, 0.35), wPoint(F, a + 0.7, 2.95, 0.35), 0.32, brass)
	wcyl(fold, "NozzleTip", wPoint(F, a + 0.7, 1.85, 0.35), wPoint(F, a + 0.7, 2.1, 0.35), 0.42, OC.black)
	wbox(fold, F, "NozzleBail", a + 0.85, a + 0.95, 2.4, 2.75, 0.3, 0.5, OC.black)
	wbox(fold, F, "SpannerWrench", a + 1.25, a + 1.35, 1.9, 2.9, 0.06, 0.12, OC.machineDark)
	wSign(fold, F, "FireStationSign", a, math.min(5.25, h - 2.6), 2.6, 0.8, { "FIRE STATION", id }, { background = red, textColor = COLOR.white }, 0.04)
end

-- warning sign by keyword in the room name / use
local ROOM_WARNINGS = {
	{ "MAGAZINE", { "DANGER - EXPLOSIVES", "NO SMOKING - NO OPEN FLAME" }, "red" },
	{ "ARMORY", { "ARMORY - AUTHORIZED", "PERSONNEL ONLY" }, "red" },
	{ "BOMB ASSEMBLY", { "DANGER - EXPLOSIVES", "NO SMOKING - NO OPEN FLAME" }, "red" },
	{ "REACTOR", { "CAUTION", "RADIATION AREA" }, "rad" },
	{ "RADIOLOGICAL", { "CAUTION", "RADIOACTIVE MATERIAL" }, "rad" },
	{ "DOSIMETRY", { "CAUTION", "RADIOACTIVE MATERIAL" }, "rad" },
	{ "NUCLEONICS", { "CAUTION", "RADIOACTIVE MATERIAL" }, "rad" },
	{ "SWITCH", { "DANGER", "HIGH VOLTAGE 4160 V" }, "red" },
	{ "LOAD CENTER", { "DANGER", "HIGH VOLTAGE 450 V" }, "red" },
	{ "GENERATOR", { "HEARING PROTECTION", "REQUIRED" }, "blue" },
	{ "FUEL PUMP", { "JP-5 PUMP ROOM", "NO SMOKING - NO OPEN FLAME" }, "red" },
	{ "HAZMAT", { "FLAMMABLE", "KEEP FIRE AWAY" }, "red" },
	{ "PUMP", { "HEARING PROTECTION", "REQUIRED" }, "blue" },
	{ "DISTILLING", { "HEARING PROTECTION", "REQUIRED" }, "blue" },
	{ "AIR CONDITIONING", { "HEARING PROTECTION", "REQUIRED" }, "blue" },
	{ "SHAFT ALLEY", { "DANGER", "ROTATING MACHINERY" }, "red" },
	{ "CATAPULT", { "DANGER", "HIGH PRESSURE STEAM" }, "red" },
	{ "ARRESTING", { "DANGER", "KEEP CLEAR OF SHEAVES" }, "red" },
	{ "GALLEY", { "WASH HANDS", "BEFORE HANDLING FOOD" }, "blue" },
	{ "SCULLERY", { "WASH HANDS", "BEFORE HANDLING FOOD" }, "blue" },
	{ "BAKE", { "WASH HANDS", "BEFORE HANDLING FOOD" }, "blue" },
	{ "BERTHING", { "QUIET PLEASE", "DAY SLEEPERS" }, "blue" },
	{ "BUNKROOM", { "QUIET PLEASE", "DAY SLEEPERS" }, "blue" },
	{ "HEAD", { "CONSERVE WATER", "NAVY SHOWERS" }, "blue" },
	{ "SICK BAY", { "SICK BAY", "QUIET PLEASE" }, "med" },
	{ "MEDICAL", { "MEDICAL", "AUTHORIZED PERSONNEL" }, "med" },
	{ "FREEZER", { "FREEZER", "DO NOT LOCK INSIDE" }, "blue" },
	{ "CHILL", { "CHILL BOX", "DO NOT LOCK INSIDE" }, "blue" },
}

local SIGN_STYLE = {
	red = { background = Color3.fromRGB(180, 30, 30), textColor = COLOR.white },
	rad = { background = COLOR.yellow, textColor = Color3.fromRGB(150, 20, 120) },
	blue = { background = Color3.fromRGB(30, 70, 150), textColor = COLOR.white },
	med = { background = COLOR.white, textColor = Color3.fromRGB(190, 30, 30) },
}

local function warningFor(name)
	for _, w in ipairs(ROOM_WARNINGS) do
		if name:find(w[1], 1, true) then
			return w
		end
	end
	return nil
end

-- ---------------------------------------------------------------- bands
-- A room is split into two bands either side of a walkway down its middle.
-- Band coordinates: u = distance from the band's wall towards the walkway,
-- z = world z, y = above the floor.

local Band = {}
Band.__index = Band

function Band:X(u)
	return self.s * (self.w + self.d * u)
end

function Band:box(name, u0, u1, y0, y1, z0, z1, color, mat, solid)
	local part = block(self.fold, name, self:X(u0), self:X(u1), self.floor + y0, self.floor + y1, z0, z1, color, mat or MAT.paint)
	if not part then
		return nil
	end
	if not solid then
		decor(part)
	end
	return track(part)
end

function Band:cyl(name, u0, y0, z0, u1, y1, z1, dia, color, solid, mat)
	local part = cyl(self.fold, name, Vector3.new(self:X(u0), self.floor + y0, z0), Vector3.new(self:X(u1), self.floor + y1, z1), dia, color, mat or MAT.paint)
	if not solid then
		decor(part)
	end
	return track(part)
end

-- direction in world space for "+u", "-u", "+z", "-z"
function Band:dir(facing)
	if facing == "+u" then
		return Vector3.new(self.s * self.d, 0, 0)
	elseif facing == "-u" then
		return Vector3.new(-self.s * self.d, 0, 0)
	elseif facing == "+z" then
		return Vector3.new(0, 0, 1)
	end
	return Vector3.new(0, 0, -1)
end

-- a Seat players can sit on; width across the facing direction, depth along it
function Band:seat(name, uc, zc, width, depth, y0, y1, facing, color)
	local pos = Vector3.new(self:X(uc), self.floor + (y0 + y1) / 2, zc)
	local part = make(self.fold, "Seat", {
		Name = name,
		Size = Vector3.new(width, y1 - y0, depth),
		CFrame = CFrame.lookAt(pos, pos + self:dir(facing)),
		Color = color,
		Material = MAT.paint,
	})
	part.CanTouch = true
	return track(part)
end

-- live screen facing +u (towards the walkway): blank until CarrierScreens fills it
function Band:screen(name, u, y0, y1, za, zb, kind, title)
	if CONFIG.build.liveScreens == false then
		return nil
	end
	local pos = Vector3.new(self:X(u), self.floor + (y0 + y1) / 2, (za + zb) / 2)
	local plate, gui = panel(self.fold, name, pos, self:dir("+u"), UP, zb - za, y1 - y0, { background = COLOR.screen, lit = true, pixelsPerStud = 80 })
	screenSlot(plate, gui, kind, title)
	return track(plate)
end

-- free z stretches of a strip [u0,u1] of the band, heights [y0,y1]
function Band:runs(u0, u1, y0, y1, minLen)
	local xa, xb = self:X(u0), self:X(u1)
	if xa > xb then
		xa, xb = xb, xa
	end
	local out = {}
	for _, iv in ipairs(self.zfree) do
		for _, p in ipairs(freeAlong("z", xa, self.floor + y0, iv[1], xb, self.floor + y1, iv[2], 0.12, minLen)) do
			out[#out + 1] = p
		end
	end
	table.sort(out, function(p, q)
		return p[1] < q[1]
	end)
	return out
end

-- Units of length len along z with gap between them, centred in each free
-- stretch (or packed against the far end with fromEnd). fn(z0, z1, k).
function Band:units(u0, u1, y1, len, gap, maxN, fn, fromEnd)
	if u0 < -0.001 or u1 > self.width + 0.001 then
		return 0
	end
	local runs = self:runs(u0, u1, 0.02, y1, len)
	local placed = 0
	for i = 1, #runs do
		local r = runs[fromEnd and (#runs - i + 1) or i]
		local n = math.floor((r[2] - r[1] + gap) / (len + gap))
		if maxN then
			n = math.min(n, maxN - placed)
		end
		if n > 0 then
			local total = n * len + (n - 1) * gap
			local start = r[1] + (r[2] - r[1] - total) / 2
			for k = 1, n do
				local z0
				if fromEnd then
					z0 = r[2] - k * len - (k - 1) * gap
				else
					z0 = start + (k - 1) * (len + gap)
				end
				fn(z0, z0 + len, placed + k)
			end
			placed = placed + n
		end
		if maxN and placed >= maxN then
			break
		end
	end
	return placed
end

-- Rows up to segMax long, gap between rows, in every free stretch.
function Band:segments(u0, u1, y1, segMax, gap, minLen, fn, maxN)
	if u0 < -0.001 or u1 > self.width + 0.001 then
		return 0
	end
	local count = 0
	for _, r in ipairs(self:runs(u0, u1, 0.02, y1, minLen)) do
		local L = r[2] - r[1]
		local n = math.max(1, math.ceil((L + gap) / (segMax + gap)))
		local seg = (L - (n - 1) * gap) / n
		while n > 1 and seg < minLen do
			n = n - 1
			seg = (L - (n - 1) * gap) / n
		end
		seg = math.min(seg, segMax)
		for k = 1, n do
			if maxN and count >= maxN then
				return count
			end
			local za = r[1] + (k - 1) * (seg + gap)
			count = count + 1
			fn(za, za + seg, count)
		end
	end
	return count
end

-- ---------------------------------------------------------------- furniture pieces

-- Row of navy racks (bunks) against the wall: n bunks of 5.7 along z.
local function rack(B, u0, za, zb, tiers)
	local n = math.floor((zb - za - 0.12) / 5.7)
	if n < 1 then
		return
	end
	local len = n * 5.7 + 0.12
	za = za + ((zb - za) - len) / 2
	zb = za + len
	local u1 = u0 + 2.5
	local levels = (tiers == 3) and { 1.25, 3.1, 4.95 } or { 1.25, 3.5 }
	local top = math.min(B.h - 1.7, levels[#levels] + 1.35)
	for k = 0, n do
		local z = za + k * 5.7
		B:box("RackEnd", u0, u1, 0, top, z, z + 0.12, OC.frame, nil, true)
	end
	for _, y in ipairs(levels) do
		B:box("RackPan", u0, u1, y - 0.14, y, za, zb, OC.frame, nil, true)
		-- one mattress strip per tier: the rack ends split it into bunks
		B:box("Mattress", u0 + 0.1, u1 - 0.12, y, y + 0.36, za + 0.1, zb - 0.1, OC.mattress)
	end
	B:box("RackTop", u0, u1, top - 0.1, top, za, zb, OC.frame, nil, true)
	B:box("RackLockerFront", u1 - 0.04, u1 + 0.02, 0.15, levels[1] - 0.22, za + 0.12, zb - 0.12, OC.lockerDark)
	if FD(B) then
		for k = 0, n - 1 do
			local z = za + 0.12 + k * 5.7
			for _, y in ipairs(levels) do
				-- pillow at the head, folded blanket at the foot
				B:box("BunkPillow", u0 + 0.25, u1 - 0.35, y + 0.36, y + 0.62, z + 0.25, z + 1.35, OC.pillow)
				B:box("BunkBlanket", u0 + 0.2, u1 - 0.25, y + 0.36, y + 0.52, z + 4.2, z + 5.45, OC.blanket)
			end
			-- under-bunk stowage pan: two drawer pulls, bunk number card on the end frame
			for _, dz in ipairs({ 1.6, 4.0 }) do
				B:box("PanPull", u1 + 0.02, u1 + 0.08, 0.62, 0.72, z + dz - 0.35, z + dz + 0.35, OC.stainless)
			end
			B:box("BunkCard", u1 - 0.3, u1 - 0.05, levels[1] + 0.6, levels[1] + 0.95, z - 0.02, z, OC.white)
		end
	end
	if B.detail then
		for t, y in ipairs(levels) do
			local yTop = (levels[t + 1] or top) - 0.16
			-- reading-light strip under the bunk above
			B:box("RackLight", u0 + 0.3, u0 + 0.5, yTop - 0.08, yTop, za + 0.2, zb - 0.2, COLOR.lightWarm, MAT.neon)
			for k = 0, n - 1 do
				local z = za + 0.12 + k * 5.7
				-- privacy curtain, drawn to a different spot on every bunk
				local open = ((k * 3 + t * 5) % 4) / 4
				local c0 = z + 0.05
				local c1 = z + 0.05 + 5.4 * (1 - open * 0.75)
				B:box("RackCurtain", u1 - 0.08, u1 - 0.02, y + 0.05, yTop, c0, c1, Color3.fromRGB(40, 54, 92))
			end
		end
	end
end

local function lockerBank(B, u0, depth, za, zb, h, color, pitch)
	pitch = pitch or 2.0 -- double lockers
	local n = math.floor((zb - za) / pitch)
	if n < 1 then
		return
	end
	local start = za + ((zb - za) - n * pitch) / 2
	for k = 0, n - 1 do
		local z = start + k * pitch
		B:box("Locker", u0, u0 + depth, 0.25, h, z + 0.03, z + pitch - 0.03, color or OC.locker, nil, true)
		if FD(B) then
			-- door split, one louvre band, a handle per door (kept light: lockers are everywhere)
			local f = u0 + depth
			local zm = z + pitch / 2
			if pitch > 1.6 then
				B:box("LockerDoorLine", f, f + 0.02, 0.35, h - 0.1, zm - 0.02, zm + 0.02, OC.lockerDark)
				B:box("LockerHandle", f, f + 0.1, h * 0.5 - 0.5, h * 0.5 + 0.3, zm - 0.3, zm + 0.3, OC.stainless)
			else
				B:box("LockerHandle", f, f + 0.1, h * 0.5 - 0.5, h * 0.5 + 0.3, z + pitch - 0.35, z + pitch - 0.2, OC.stainless)
			end
			B:box("LockerVent", f, f + 0.03, h - 0.9, h - 0.45, z + 0.2, z + pitch - 0.2, OC.lockerDark)
		end
	end
	B:box("LockerPlinth", u0 + 0.05, u0 + depth - 0.05, 0, 0.25, start, start + n * pitch, OC.lockerDark, nil, true)
end

local function counter(B, u0, u1, za, zb, h, body, top)
	B:box("CounterBody", u0, u1 - 0.1, 0, h - 0.15, za, zb, body or OC.stainless, nil, true)
	B:box("CounterTop", u0, u1, h - 0.15, h, za, zb, top or OC.stainless, nil, true)
end

-- shelving unit: end frames, shelves, goods on each shelf
local function shelving(B, u0, depth, za, zb, h, levels, goodsColor)
	levels = math.min(levels, 3)
	local u1 = u0 + depth
	B:box("ShelfUpright", u0, u1, 0, h, za, za + 0.12, OC.frame, nil, true)
	B:box("ShelfUpright", u0, u1, 0, h, zb - 0.12, zb, OC.frame, nil, true)
	for k = 1, levels do
		local y = 0.3 + (k - 1) * (h - 0.5) / levels
		B:box("Shelf", u0, u1, y, y + 0.08, za + 0.12, zb - 0.12, OC.frame, nil, true)
		local c = goodsColor or OC.goods[(k + math.floor(za)) % #OC.goods + 1]
		local fill = (zb - za - 0.4) * (0.55 + 0.4 * ((k * 7 + math.floor(za * 3)) % 5) / 5)
		local gh = math.min(0.9, (h - 0.5) / levels - 0.25)
		B:box("Stores", u0 + 0.1, u1 - 0.1, y + 0.08, y + 0.08 + gh, za + 0.2, za + 0.2 + fill, c)
	end
end

-- bed with the head at the wall (sick bay, cabins)
local function bed(B, za, zb, color, len)
	len = len or 5.4
	local zc = (za + zb) / 2
	B:box("BedFrame", 0.25, 0.25 + len, 0.6, 1.6, zc - 1.3, zc + 1.3, OC.frame, nil, true)
	B:box("BedMattress", 0.3, 0.2 + len, 1.6, 2.0, zc - 1.22, zc + 1.22, color or OC.white)
	B:box("BedPillow", 0.45, 1.35, 2.0, 2.3, zc - 0.9, zc + 0.9, OC.pillow)
	B:box("BedHead", 0.03, 0.25, 0, 3.0, zc - 1.35, zc + 1.35, OC.frame, nil, true)
	if FD(B) then
		B:box("BedBlanket", 1.6, 0.25 + len, 2.0, 2.12, zc - 1.26, zc + 1.26, OC.blanket)
		B:box("BedSheetFold", 1.45, 1.75, 2.0, 2.16, zc - 1.24, zc + 1.24, OC.pillow)
		B:box("BedFoot", 0.25 + len - 0.15, 0.25 + len, 1.6, 2.6, zc - 1.35, zc + 1.35, OC.frame)
		B:box("BedDrawer", 1.0, 0.25 + len - 0.6, 0.75, 1.45, zc + 1.3, zc + 1.33, OC.lockerDark)
		B:box("BedDrawerPull", 2.4, 3.4, 1.05, 1.15, zc + 1.33, zc + 1.38, OC.stainless)
	end
end

-- hospital extras round a bed placed by bed(): side rails, IV pole, call
-- button, oxygen / suction panel and a blank vitals screen above the head
local function medBed(B, za, zb, len, h)
	if not FD(B) then
		return
	end
	len = len or 5.4
	local zc = (za + zb) / 2
	for _, s in ipairs({ -1, 1 }) do
		local z = zc + s * 1.38
		B:box("BedRail", 1.4, 3.8, 2.15, 2.25, z - 0.04, z + 0.04, OC.stainless)
		B:box("BedRail", 1.4, 3.8, 2.55, 2.65, z - 0.04, z + 0.04, OC.stainless)
		for _, u in ipairs({ 1.45, 3.75 }) do
			B:box("BedRailPost", u - 0.04, u + 0.04, 1.6, 2.65, z - 0.04, z + 0.04, OC.stainless)
		end
	end
	B:box("BedCaster", 0.4, 0.8, 0, 0.6, zc - 1.25, zc - 0.85, OC.black)
	B:box("BedCaster", 0.4, 0.8, 0, 0.6, zc + 0.85, zc + 1.25, OC.black)
	B:box("BedCaster", len - 0.3, len + 0.1, 0, 0.6, zc - 1.25, zc - 0.85, OC.black)
	B:box("BedCaster", len - 0.3, len + 0.1, 0, 0.6, zc + 0.85, zc + 1.25, OC.black)
	-- IV pole at the head corner
	B:cyl("IVPole", 0.55, 0, zb + 0.35, 0.55, 6.0, zb + 0.35, 0.12, OC.stainless)
	B:cyl("IVBase", 0.55, 0, zb + 0.35, 0.55, 0.12, zb + 0.35, 0.9, OC.frame)
	B:box("IVBag", 0.45, 0.75, 4.9, 5.7, zb + 0.15, zb + 0.55, Color3.fromRGB(210, 230, 240), MAT.glass)
	-- gas outlets and call button on the bulkhead at the head
	B:box("GasPanel", -0.42, 0.1, 2.6, 3.2, zb - 0.2, zb + 0.6, OC.white)
	B:cyl("OxygenOutlet", 0.1, 2.9, zb - 0.05, 0.2, 2.9, zb - 0.05, 0.22, Color3.fromRGB(40, 150, 70))
	B:cyl("SuctionOutlet", 0.1, 2.9, zb + 0.35, 0.2, 2.9, zb + 0.35, 0.22, OC.black)
	B:box("CallButton", 0.1, 0.18, 3.6, 3.8, za + 0.3, za + 0.5, OC.red, MAT.neon)
	local top = math.min(6.2, h - 1.3)
	if top - 1.1 > 4.7 then
		B:box("VitalsBezel", 0.03, 0.15, top - 1.2, top, za + 0.3, za + 1.9, OC.black)
		B:screen("VitalsScreen", 0.2, top - 1.1, top - 0.1, za + 0.4, za + 1.8, "vitals", "PATIENT MONITOR")
	end
end

-- chair facing "+u", "-u", "+z" or "-z" (back on the far side)
local function chair(B, uc, zc, facing, color)
	color = color or OC.cushion
	B:seat("ChairSeat", uc, zc, 1.5, 1.5, 1.5, 1.75, facing, color)
	B:box("ChairPost", uc - 0.15, uc + 0.15, 0, 1.5, zc - 0.15, zc + 0.15, OC.frame, nil, true)
	if FD(B) then
		-- five-star base (two crossed feet) and arm rests
		B:box("ChairFoot", uc - 0.7, uc + 0.7, 0, 0.14, zc - 0.1, zc + 0.1, OC.black)
		B:box("ChairFoot", uc - 0.1, uc + 0.1, 0, 0.14, zc - 0.7, zc + 0.7, OC.black)
		local alongU = (facing == "+z" or facing == "-z")
		for _, s in ipairs({ -1, 1 }) do
			if alongU then
				B:box("ChairArm", uc + s * 0.72 - 0.06, uc + s * 0.72 + 0.06, 1.75, 2.45, zc - 0.5, zc + 0.5, OC.black)
			else
				B:box("ChairArm", uc - 0.5, uc + 0.5, 1.75, 2.45, zc + s * 0.72 - 0.06, zc + s * 0.72 + 0.06, OC.black)
			end
		end
	end
	if facing == "+u" then
		B:box("ChairBack", uc - 0.75, uc - 0.55, 1.75, 3.5, zc - 0.7, zc + 0.7, color)
	elseif facing == "-u" then
		B:box("ChairBack", uc + 0.55, uc + 0.75, 1.75, 3.5, zc - 0.7, zc + 0.7, color)
	elseif facing == "+z" then
		B:box("ChairBack", uc - 0.7, uc + 0.7, 1.75, 3.5, zc - 0.75, zc - 0.55, color)
	else
		B:box("ChairBack", uc - 0.7, uc + 0.7, 1.75, 3.5, zc + 0.55, zc + 0.75, color)
	end
end

-- desk against the wall with a monitor and a chair facing it
local function desk(B, za, zb, wood, monitor)
	local zc = (za + zb) / 2
	local top = wood and OC.wood or OC.formica
	B:box("DeskTop", 0.2, 2.8, 2.5, 2.65, za + 0.1, zb - 0.1, top, nil, true)
	B:box("DeskPedestal", 0.2, 2.7, 0, 2.5, zb - 1.6, zb - 0.15, wood and OC.woodDark or OC.locker, nil, true)
	B:box("DeskModesty", 0.2, 0.35, 0.6, 2.5, za + 0.15, zb - 1.6, wood and OC.woodDark or OC.locker, nil, true)
	if monitor ~= false then
		B:box("Monitor", 0.55, 0.7, 2.85, 4.1, zc - 1.1, zc + 0.7, OC.black)
		B:box("MonitorStand", 0.7, 1.1, 2.65, 2.9, zc - 0.5, zc + 0.1, OC.black)
		B:screen("MonitorScreen", 0.76, 2.95, 4.0, zc - 1.0, zc + 0.6, "text", "WORKSTATION")
		if FD(B) then
			B:box("Keyboard", 1.3, 1.85, 2.65, 2.72, zc - 0.95, zc + 0.55, OC.black)
			B:box("Mouse", 1.5, 1.75, 2.65, 2.75, zc + 0.75, zc + 0.95, OC.black)
		end
	end
	if FD(B) then
		for k = 0, 2 do
			local y = 0.25 + k * 0.78
			B:box("DrawerFront", 2.7, 2.74, y, y + 0.7, zb - 1.55, zb - 0.2, wood and OC.wood or OC.lockerDark)
			B:box("DrawerPull", 2.74, 2.8, y + 0.45, y + 0.53, zb - 1.15, zb - 0.6, OC.stainless)
		end
		B:box("DeskPhone", 0.4, 1.0, 2.65, 2.9, zb - 0.9, zb - 0.3, OC.black)
		B:box("Handset", 0.45, 0.65, 2.9, 3.0, zb - 0.88, zb - 0.32, OC.black)
		B:cyl("CoffeeMug", 2.2, 2.65, za + 0.55, 2.2, 3.05, za + 0.55, 0.35, (math.floor(za) % 2 == 0) and OC.white or OC.red)
		B:box("Papers", 1.9, 2.6, 2.65, 2.7, za + 0.9, za + 1.8, OC.white)
		if wood then
			B:box("DeskBlotter", 1.0, 2.5, 2.65, 2.67, zc - 1.2, zc + 0.9, Color3.fromRGB(40, 70, 50))
		end
	end
	chair(B, 3.6, zc - 0.3, "-u", wood and OC.leather or OC.cushion)
end

-- table with a centre pedestal
local function pedestalTable(B, u0, u1, za, zb, h, color)
	B:box("TableTop", u0, u1, h - 0.15, h, za, zb, color, nil, true)
	B:box("TablePedestal", (u0 + u1) / 2 - 0.25, (u0 + u1) / 2 + 0.25, 0, h - 0.15, (za + zb) / 2 - 0.25, (za + zb) / 2 + 0.25, OC.frame, nil, true)
	if FD(B) then
		B:box("TableFoot", (u0 + u1) / 2 - 0.9, (u0 + u1) / 2 + 0.9, 0, 0.12, (za + zb) / 2 - 0.9, (za + zb) / 2 + 0.9, OC.frame)
		B:box("TableEdge", u0 - 0.03, u1 + 0.03, h - 0.2, h - 0.12, za - 0.03, zb + 0.03, OC.black)
	end
end

-- mess table perpendicular to the wall with a bench either side
local function messTable(B, za, zb, u0, u1, wood)
	local zc = (za + zb) / 2
	B:box("MessTableTop", u0, u1, 2.35, 2.5, zc - 1.2, zc + 1.2, wood and OC.wood or OC.formica, nil, true)
	B:box("MessTablePedestal", u0 + 0.6, u1 - 0.6, 0, 2.35, zc - 0.2, zc + 0.2, OC.frame, nil, true)
	if B.detail then
		B:box("CondimentCaddy", u0 + 0.3, u0 + 1.1, 2.5, 2.95, zc - 0.35, zc + 0.35, OC.stainless)
		B:box("Sauces", u0 + 0.4, u0 + 1.0, 2.95, 3.25, zc - 0.25, zc + 0.25, OC.red)
	end
	for _, side in ipairs({ -1, 1 }) do
		local zbn = zc + side * 1.9
		B:seat("Bench", (u0 + u1) / 2, zbn, u1 - u0 - 0.4, 0.9, 1.45, 1.7, side < 0 and "+z" or "-z", wood and OC.leather or OC.cushion)
		B:box("BenchPedestal", u0 + 0.8, u1 - 0.8, 0, 1.45, zbn - 0.12, zbn + 0.12, OC.frame, nil, true)
	end
end

-- sofa against the wall, seat facing the walkway
local function sofa(B, za, zb, color)
	B:seat("Sofa", 1.2, (za + zb) / 2, zb - za - 1.0, 2.0, 0.2, 1.45, "+u", color)
	B:box("SofaBack", 0.1, 0.75, 0, 3.2, za + 0.5, zb - 0.5, color, nil, true)
	B:box("SofaArm", 0.1, 2.3, 0, 2.2, za, za + 0.5, color, nil, true)
	B:box("SofaArm", 0.1, 2.3, 0, 2.2, zb - 0.5, zb, color, nil, true)
	B:box("SofaBase", 0.2, 2.2, 0, 0.2, za + 0.5, zb - 0.5, OC.black, nil, true)
	if FD(B) then
		-- seat cushion seams and back cushions
		local n = math.max(2, math.floor((zb - za - 1.0) / 2.2))
		local w = (zb - za - 1.0) / n
		for k = 1, n - 1 do
			local z = za + 0.5 + k * w
			B:box("CushionSeam", 0.8, 2.25, 1.44, 1.48, z - 0.03, z + 0.03, OC.black)
		end
		for k = 0, n - 1 do
			local z = za + 0.5 + k * w
			B:box("BackCushion", 0.75, 1.0, 1.5, 2.9, z + 0.1, z + w - 0.1, color)
		end
		B:box("ThrowPillow", 0.9, 1.4, 1.45, 2.3, za + 0.6, za + 1.3, OC.pillow)
	end
end

-- wall-mounted flat screen above whatever stands below
local function wallTV(B, za, zb, y0, y1, kind, title)
	B:box("WallTV", 0.03, 0.18, y0, y1, za, zb, OC.black)
	B:screen("WallTVScreen", 0.24, y0 + 0.1, y1 - 0.1, za + 0.1, zb - 0.1, kind or "tv", title or "SITE TV")
end

-- yellow keep-clear outline painted round a machine (a plate under it)
local function outline(B, u0, u1, za, zb)
	B:box("KeepClearLine", u0 - 0.25, u1 + 0.25, 0, 0.03, za - 0.25, zb + 0.25, COLOR.yellow, MAT.smooth)
	B:box("KeepClearInfill", u0 - 0.1, u1 + 0.1, 0.01, 0.04, za - 0.1, zb + 0.1, Color3.fromRGB(96, 52, 44), MAT.smooth)
end

-- pump: skid, motor along z, casing, pipe to the overhead
local function pump(B, za, zb, pipeColor, u0)
	u0 = u0 or 0.6
	local zc = (za + zb) / 2
	outline(B, u0, u0 + 2.6, za, zb)
	B:box("PumpSkid", u0, u0 + 2.6, 0.04, 0.5, za, zb, OC.machineDark, nil, true)
	B:cyl("PumpMotor", u0 + 1.3, 1.45, za + 0.2, u0 + 1.3, 1.45, zc, 1.7, OC.motor, true)
	B:cyl("PumpCasing", u0 + 1.3, 0.5, zc + 0.9, u0 + 1.3, 2.4, zc + 0.9, 1.7, OC.machine, true)
	B:cyl("PumpPipe", u0 + 1.3, 2.4, zc + 0.9, u0 + 1.3, B.h - 0.75, zc + 0.9, 0.55, pipeColor or PIPE.seawater)
	B:cyl("PumpDischarge", u0 + 1.3, 1.4, zc + 0.9, 0.3, 1.4, zc + 0.9, 0.45, pipeColor or PIPE.seawater)
	if B.detail then
		B:cyl("PumpGauge", u0 + 1.3, 3.2, zc + 1.2, u0 + 1.3, 3.2, zc + 1.4, 0.55, OC.white)
		B:cyl("ValveHandwheel", u0 + 0.5, 1.4, zc + 0.9, u0 + 0.6, 1.4, zc + 0.9, 0.9, PIPE.firemain)
		B:cyl("ValveStem", u0 + 0.6, 1.4, zc + 0.9, u0 + 1.0, 1.4, zc + 0.9, 0.15, OC.frame)
	end
end

-- row of electrical cabinets (switchboard) with meter panels and a rubber mat
local function switchboard(B, za, zb, h, depth)
	depth = depth or 1.8
	local n = math.max(1, math.floor((zb - za) / 2.1))
	local pitch = (zb - za) / n
	for k = 0, n - 1 do
		local z = za + k * pitch
		B:box("SwitchboardSection", 0, depth, 0, h, z + 0.03, z + pitch - 0.03, OC.machine, nil, true)
		B:box("SwitchboardMeters", depth, depth + 0.05, h - 2.3, h - 1.1, z + 0.3, z + pitch - 0.3, OC.black)
	end
	B:box("RubberMat", depth + 0.1, depth + 2.6, 0, 0.06, za, zb, OC.mat, nil, true)
end

-- big vertical tank
local function tank(B, uc, zc, dia, h, color)
	B:cyl("Tank", uc, 0, zc, uc, h, zc, dia, color or OC.machine, true)
	B:cyl("TankBase", uc, 0, zc, uc, 0.4, zc, dia + 0.4, OC.machineDark, true)
end

-- horizontal cylinder along z on two cradles
local function hTank(B, uc, y, za, zb, dia, color)
	B:cyl("Vessel", uc, y, za, uc, y, zb, dia, color or OC.machine, true)
	for _, z in ipairs({ za + 1, zb - 1 }) do
		B:box("Cradle", uc - dia / 2, uc + dia / 2, 0, y - dia * 0.35, z - 0.3, z + 0.3, OC.machineDark, nil, true)
	end
end

-- workbench against the wall with a vise and a tool board
local function workbench(B, za, zb, top)
	B:box("BenchCabinet", 0.1, 2.6, 0, 2.85, za, zb, OC.locker, nil, true)
	B:box("BenchTop", 0.05, 2.75, 2.85, 3.05, za, zb, top or OC.woodDark, nil, true)
	B:box("Vise", 2.2, 2.9, 3.05, 3.55, za + 0.6, za + 1.3, OC.motor)
	B:box("ToolBoard", 0.03, 0.1, 3.6, 6.0, za + 0.3, zb - 0.3, Color3.fromRGB(190, 170, 130))
	B:box("Tools", 0.1, 0.25, 4.2, 5.4, za + 0.8, zb - 0.8, OC.machineDark)
end

-- lathe along z
local function lathe(B, za, zb)
	local u = 1.8
	outline(B, 0.6, 3.0, za, zb)
	B:box("LatheLeg", 0.8, 2.8, 0.04, 2.4, za, za + 1.4, OC.machine, nil, true)
	B:box("LatheLeg", 0.8, 2.8, 0.04, 2.4, zb - 1.2, zb, OC.machine, nil, true)
	B:box("LatheBed", 1.0, 2.6, 2.4, 3.0, za, zb, OC.machineDark, nil, true)
	B:box("Headstock", 0.9, 2.7, 3.0, 4.4, za, za + 1.8, OC.machine, nil, true)
	B:cyl("Chuck", u, 3.7, za + 1.8, u, 3.7, za + 2.3, 1.1, OC.frame)
	B:box("Tailstock", 1.2, 2.4, 3.0, 3.9, zb - 1.4, zb - 0.3, OC.machine, nil, true)
end

-- drill press / milling machine
local function drillPress(B, za, zb, mill)
	local zc = (za + zb) / 2
	outline(B, 0.6, 3.0, za, zb)
	B:box("MachineBase", 0.6, 3.0, 0.04, 0.5, za, zb, OC.machineDark, nil, true)
	B:box("MachineColumn", 0.7, 1.4, 0.5, 6.0, zc - 0.5, zc + 0.5, OC.machine, nil, true)
	B:box("MachineHead", 0.9, 2.8, 4.6, 5.8, zc - 0.7, zc + 0.7, OC.machine, nil, true)
	B:box("MachineTable", 1.3, 2.9, mill and 3.0 or 2.6, mill and 3.3 or 2.85, zc - (mill and 1.4 or 0.8), zc + (mill and 1.4 or 0.8), OC.machineDark, nil, true)
end

-- the right box for the right room ------------------------------------------------

local FURNISH = {}

local function bothBands(R, fn)
	fn(R.A)
	fn(R.B)
end

local function wide(B)
	return B.width >= 8.2
end

-- locker bank at the walkway edge of a wide band (backs to the band's rows)
local function aisleLockers(B, h, color)
	if wide(B) then
		B:segments(B.width - 1.45, B.width, h + 0.05, 15, 3.2, 3, function(za, zb)
			lockerBank(B, B.width - 1.45, 1.4, za, zb, h, color)
		end)
	end
end

FURNISH.berth = function(R, tiers)
	tiers = tiers or 3
	bothBands(R, function(B)
		B:segments(0, 2.6, 6.4, 17.3, 3.2, 5.9, function(za, zb)
			rack(B, 0.05, za, zb, tiers)
		end)
		aisleLockers(B, math.min(4.4, R.h - 1.6))
	end)
end

FURNISH.jobunk = function(R)
	FURNISH.berth(R, 2)
end

FURNISH.staterooms = function(R)
	-- two-man staterooms: bunk + desk + lockers per module, light partitions
	bothBands(R, function(B)
		B:units(0, B.width, 6.6, 13, 0.2, 5, function(za, zb)
			B:box("StateroomPartition", 0, B.width - 0.6, 0, R.h - 0.9, zb - 0.1, zb, OC.white, nil, true)
			rack(B, 0.05, za + 0.1, za + 5.95, 2)
			lockerBank(B, 0.05, 1.4, za + 6.1, za + 9.1, math.min(6, R.h - 1.6), OC.wood)
			desk(B, za + 9.2, zb - 0.2, true)
			if FD(B) then
				local d0, d1 = za + 9.3, zb - 0.3
				local top = math.min(6.4, R.h - 1.3)
				-- wall shelf with books over the desk
				B:box("WallShelf", 0.03, 0.95, top - 1.9, top - 1.8, d0, d1, OC.woodDark)
				B:box("WallShelfBack", 0.03, 0.12, top - 1.8, top - 0.4, d0, d1, OC.woodDark)
				local z = d0 + 0.15
				local k = 0
				while z < d1 - 0.5 do
					k = k + 1
					local w = 0.25 + (k % 3) * 0.08
					B:box("Book", 0.15, 0.85, top - 1.8, top - 1.15 - (k % 2) * 0.15, z, z + w, OC.goods[k % #OC.goods + 1])
					z = z + w + 0.03
				end
				-- desk lamp
				B:cyl("DeskLampStem", 0.6, 2.65, d1 - 0.5, 0.6, 3.9, d1 - 0.5, 0.12, OC.frame)
				B:box("DeskLampShade", 0.35, 1.0, 3.75, 4.1, d1 - 0.85, d1 - 0.2, OC.black)
				-- mirror / medicine cabinet on the partition, over the locker end
				B:box("MirrorCabinet", 1.6, 2.6, 3.6, 5.2, zb - 0.32, zb - 0.12, OC.white)
				B:box("Mirror", 1.68, 2.52, 3.68, 5.12, zb - 0.36, zb - 0.32, Color3.fromRGB(170, 190, 200), MAT.glass)
				-- rug and waste bin
				B:box("StateroomRug", 2.8, B.width - 1.0, 0, 0.03, za + 0.4, za + 9.0, OC.rugBlue, MAT.smooth)
				B:cyl("WasteBin", 2.3, 0, d0 + 0.4, 2.3, 1.0, d0 + 0.4, 0.7, OC.lockerDark)
				-- photos and a calendar on the partition above the rack
				B:box("Calendar", 2.7, 3.5, 4.2, 5.2, zb - 0.13, zb - 0.1, OC.white)
				B:box("Photo", 3.8, 4.3, 4.4, 4.9, zb - 0.13, zb - 0.1, Color3.fromRGB(90, 110, 140))
			end
		end)
	end)
end

FURNISH.ready = function(R)
	-- rows of high-back ready room chairs facing the screens on the aft bulkhead
	bothBands(R, function(B)
		local across = math.floor((B.width - 0.4) / 2.3)
		B:units(0, B.width, 3.9, 3.2, 0.5, 10, function(za, zb)
			for c = 1, across do
				local uc = 0.4 + (c - 0.5) * 2.3
				local zc = (za + zb) / 2
				B:seat("ReadyRoomChair", uc, zc, 1.9, 1.7, 1.1, 1.55, "+z", Color3.fromRGB(60, 40, 36))
				B:box("ReadyChairBack", uc - 0.95, uc + 0.95, 1.1, 3.9, zc - 1.25, zc - 0.85, Color3.fromRGB(60, 40, 36), nil, true)
				B:box("ReadyChairBase", uc - 0.6, uc + 0.6, 0, 1.1, zc - 0.6, zc + 0.6, OC.black, nil, true)
				-- squadron headrest cover
				B:box("HeadrestCover", uc - 0.75, uc + 0.75, 3.1, 3.95, zc - 1.3, zc - 0.82, R.squadronColor)
				-- fold-down side tray
				B:box("ChairSideTray", uc + 0.95, uc + 1.1, 1.9, 2.0, zc - 0.5, zc + 0.5, OC.black)
				-- tray arm down to the seat side (the tray used to hover)
				B:box("ChairTrayArm", uc + 0.95, uc + 1.05, 1.1, 1.9, zc - 0.08, zc + 0.08, OC.black)
			end
		end, true)
		B:segments(0, 1.5, 6.1, 12, 2.5, 3, function(za, zb)
			lockerBank(B, 0.05, 1.4, za, zb, math.min(6, R.h - 1.0), Color3.fromRGB(88, 94, 70))
		end, 2)
	end)
	R:endScreens({ "board", "tv" })
	-- squadron duty officer's desk by the door end
	R.A:units(0, 4.6, 4.2, 4.4, 1.0, 1, function(za, zb)
		desk(R.A, za, zb, false)
	end)
end

FURNISH.cabin = function(R)
	R:rug(0.2)
	local A, B = R.A, R.B
	A:units(0, 5.8, 3.2, 3.2, 1.0, 1, function(za, zb)
		bed(A, za, zb, Color3.fromRGB(60, 70, 110), 5.2)
	end, true)
	A:units(0, 2.85, 4.1, 4.4, 1.5, 1, function(za, zb)
		desk(A, za, zb, true)
		local zc = (za + zb) / 2
		A:cyl("DeskLampStem", 0.5, 2.65, zb - 0.6, 0.5, 3.9, zb - 0.6, 0.12, OC.brass)
		A:box("DeskLampShade", 0.3, 0.9, 3.7, 4.1, zb - 0.95, zb - 0.25, Color3.fromRGB(40, 90, 50))
		A:box("Bookshelf", 0.03, 0.9, 4.4, 6.4, za + 0.2, zb - 0.2, OC.woodDark)
		A:box("ShelfBooks", 0.9, 0.95, 4.6, 6.2, za + 0.4, zb - 0.4, OC.goods[2])
	end)
	-- national and command flags on stands in the walkway corner
	for k, c in ipairs({ Color3.fromRGB(180, 40, 40), Color3.fromRGB(30, 50, 120) }) do
		local xl = R.cx - AISLE + 0.5 + (k - 1) * 0.9
		local z = R.z1 - 1.2
		if isFree(R.s * xl - 0.5, R.floor + 0.02, z - 0.5, R.s * xl + 0.5, R.floor + 6.5, z + 0.5) then
			R:wbox("FlagPole", xl - 0.06, xl + 0.06, 0, 6.6, z - 0.06, z + 0.06, OC.brass, nil, true)
			R:wbox("Flag", xl - 0.02, xl + 0.02, 4.3, 6.3, z + 0.06, z + 1.4, c)
			R:wbox("FlagBase", xl - 0.3, xl + 0.3, 0, 0.2, z - 0.3, z + 0.3, OC.woodDark, nil, true)
		end
	end
	A:segments(0, 1.5, 6.1, 6, 2.0, 3, function(za, zb)
		lockerBank(A, 0.05, 1.4, za, zb, math.min(6, R.h - 1.0), OC.wood)
	end, 1)
	B:units(0, 2.6, 3.3, 7, 2.0, 2, function(za, zb)
		sofa(B, za, zb, OC.leather)
		wallTV(B, za + 1.5, zb - 1.5, 3.8, 5.6)
	end)
	B:units(0, B.width, 3.6, 9, 1.0, 1, function(za, zb)
		-- conference table with chairs
		local u0, u1 = 1.6, math.min(B.width - 1.6, 5.2)
		pedestalTable(B, u0, u1, za + 1.6, zb - 1.6, 2.5, OC.wood)
		chair(B, (u0 + u1) / 2, za + 0.85, "+z", OC.leather)
		chair(B, (u0 + u1) / 2, zb - 0.85, "-z", OC.leather)
	end)
end

FURNISH.mess = function(R, wood)
	bothBands(R, function(B)
		local u1 = math.min(B.width - 0.4, 6.6)
		B:units(0.2, u1, 3.0, 4.9, 1.4, nil, function(za, zb)
			messTable(B, za, zb, 0.4, u1, wood)
		end)
	end)
	-- beverage dispenser ("bug juice") on the forward bulkhead
	R:endCounter("z0", 6, "BeverageStation")
	-- site TV screens on the aft bulkhead (news, plan of the day)
	R:endScreens({ "tv", "notice" })
end

FURNISH.wardroom = function(R)
	R:rug(0.6)
	FURNISH.mess(R, true)
end

FURNISH.galley = function(R)
	local A, B = R.A, R.B
	A:segments(0, 2.8, 7.4, 16, 2.6, 6, function(za, zb)
		counter(A, 0, 2.7, za, zb, 3.1)
		local n = math.floor((zb - za) / 3)
		for k = 0, n - 1 do
			local z = za + 0.25 + k * (zb - za) / n
			A:box("OvenDoor", 2.6, 2.65, 0.5, 2.6, z, z + (zb - za) / n - 0.5, OC.black)
		end
		A:box("Hood", 0, 3.0, math.min(6.2, R.h - 2.2), math.min(7.0, R.h - 1.4), za, zb, OC.stainless)
		if A.detail then
			for k = 0, n - 1 do
				local z = za + (k + 0.5) * (zb - za) / n
				A:cyl("StockPot", 1.4, 3.1, z, 1.4, 4.0, z, 1.1, OC.stainless)
			end
		end
	end)
	if wide(A) then
		A:units(4.2, 7.0, 3.1, 6, 2.5, nil, function(za, zb)
			A:box("PrepTableTop", 4.2, 7.0, 2.95, 3.1, za, zb, OC.stainless, nil, true)
			A:box("PrepTableShelf", 4.3, 6.9, 0.9, 1.0, za + 0.1, zb - 0.1, OC.stainless, nil, true)
			A:box("PrepTableLeg", 4.3, 4.5, 0, 2.95, za + 0.1, zb - 0.1, OC.stainless, nil, true)
			A:box("PrepTableLeg", 6.7, 6.9, 0, 2.95, za + 0.1, zb - 0.1, OC.stainless, nil, true)
		end)
	end
	B:units(0, 3.2, 3.6, 3.0, 1.2, nil, function(za, zb)
		local zc = (za + zb) / 2
		B:cyl("SteamKettle", 1.6, 1.2, zc, 1.6, 3.2, zc, 2.4, OC.stainless, true)
		B:box("KettleStand", 0.6, 2.6, 0, 1.2, zc - 0.9, zc + 0.9, OC.frame, nil, true)
		B:cyl("KettleSteam", 1.6, 3.2, zc, 1.6, R.h - 0.75, zc, 0.35, PIPE.steam)
	end)
	if wide(B) then
		B:segments(B.width - 2.4, B.width, 3.2, 14, 3, 4, function(za, zb)
			counter(B, B.width - 2.4, B.width, za, zb, 3.1)
		end)
	end
end

FURNISH.bake = function(R)
	local A, B = R.A, R.B
	A:units(0, 3.2, 6.2, 4.0, 0.6, nil, function(za, zb)
		A:box("DeckOven", 0.1, 3.1, 0, math.min(5.8, R.h - 2), za, zb, OC.stainless, nil, true)
		A:box("OvenDoor", 3.1, 3.15, 1.0, 2.2, za + 0.3, zb - 0.3, OC.black)
		A:box("OvenDoor", 3.1, 3.15, 3.0, 4.2, za + 0.3, zb - 0.3, OC.black)
	end)
	B:units(0, 2.8, 4.4, 3.0, 1.8, nil, function(za, zb)
		local zc = (za + zb) / 2
		B:box("MixerBase", 0.4, 2.4, 0, 1.4, zc - 1, zc + 1, OC.machine, nil, true)
		B:cyl("MixerBowl", 1.4, 1.4, zc, 1.4, 3.0, zc, 2.0, OC.stainless, true)
		B:box("MixerHead", 0.4, 2.2, 3.4, 4.2, zc - 0.5, zc + 0.5, OC.machine, nil, true)
		B:box("MixerColumn", 0.2, 0.8, 1.4, 4.2, zc - 0.5, zc + 0.5, OC.machine, nil, true)
	end, 4)
	B:units(0, 2.2, 6.1, 2.4, 1.0, nil, function(za, zb)
		shelving(B, 0.05, 2.0, za, zb, math.min(6, R.h - 1.4), 5, Color3.fromRGB(196, 160, 100))
	end)
end

FURNISH.scullery = function(R)
	local A, B = R.A, R.B
	A:segments(0, 3.4, 6.2, 20, 3, 8, function(za, zb)
		A:box("DishMachine", 0.1, 3.3, 0, 4.4, za, zb, OC.stainless, nil, true)
		A:box("DishMachineHood", 0.3, 3.1, 4.4, 5.6, za + 1, zb - 1, OC.stainless)
		A:box("DishWindow", 3.3, 3.35, 1.6, 3.6, za + 0.6, zb - 0.6, OC.black)
	end, 1)
	B:segments(0, 2.8, 3.2, 12, 3, 4, function(za, zb)
		counter(B, 0, 2.7, za, zb, 3.1)
		local n = math.max(1, math.floor((zb - za) / 3))
		for k = 1, n do
			local z = za + (k - 0.5) * (zb - za) / n
			B:box("Sink", 0.6, 2.3, 2.6, 3.0, z - 1.0, z + 1.0, OC.frame)
		end
	end)
	A:units(0, 2.2, 6.1, 3.2, 1.0, 6, function(za, zb)
		shelving(A, 0.05, 2.0, za, zb, math.min(6, R.h - 1.4), 4, OC.white)
	end)
end

FURNISH.pantry = function(R)
	local A, B = R.A, R.B
	A:segments(0, 2.8, 6.0, 16, 3, 4, function(za, zb)
		counter(A, 0, 2.7, za, zb, 3.1, OC.wood, OC.formica)
		A:box("WallCabinets", -0.42, 1.4, 4.4, math.min(6.2, R.h - 1.2), za, zb, OC.wood)
	end)
	B:units(0, 2.6, 6.8, 3.2, 0.6, 6, function(za, zb)
		B:box("Refrigerator", 0.1, 2.5, 0, math.min(6.4, R.h - 0.8), za, zb, OC.stainless, nil, true)
		B:box("FridgeHandle", 2.5, 2.6, 2.5, 4.5, zb - 0.5, zb - 0.35, OC.black)
	end)
end

FURNISH.vegprep = function(R)
	FURNISH.pantry(R)
	if wide(R.A) then
		R.A:units(4.2, 7.0, 3.1, 6, 2.5, nil, function(za, zb)
			R.A:box("PrepTableTop", 4.2, 7.0, 2.95, 3.1, za, zb, OC.stainless, nil, true)
			R.A:box("PrepTableLeg", 4.3, 6.9, 0, 2.95, za + 0.1, za + 0.3, OC.stainless, nil, true)
			R.A:box("PrepTableLeg", 4.3, 6.9, 0, 2.95, zb - 0.3, zb - 0.1, OC.stainless, nil, true)
		end)
	end
end

FURNISH.head = function(R)
	local A, B = R.A, R.B
	local showers = R.name:find("SHOWER") ~= nil
	-- sinks with mirrors along band A
	A:segments(0, 3.7, 6.2, 13, 3, 4.8, function(za, zb, k)
		if showers and k % 2 == 0 then
			-- shower stalls
			local n = math.floor((zb - za) / 3.2)
			for j = 0, n - 1 do
				local z = za + j * 3.2
				A:box("ShowerPartition", 0, 3.6, 0, 6.0, z, z + 0.1, OC.white, nil, true)
				A:box("ShowerCurtain", 3.5, 3.6, 0.6, 6.0, z + 0.1, z + 3.1, OC.curtain)
				A:box("ShowerTray", 0.05, 3.5, 0, 0.15, z + 0.1, z + 3.1, OC.white, nil, true)
				A:cyl("ShowerHead", -0.05, 5.6, z + 1.6, 0.6, 5.6, z + 1.6, 0.35, OC.frame)
			end
			A:box("ShowerPartition", 0, 3.6, 0, 6.0, za + n * 3.2, za + n * 3.2 + 0.1, OC.white, nil, true)
		else
			counter(A, 0, 2.2, za, zb, 3.0, OC.white, OC.formica)
			local n = math.max(1, math.floor((zb - za) / 2.4))
			for j = 1, n do
				local z = za + (j - 0.5) * (zb - za) / n
				A:cyl("Basin", 1.1, 2.75, z, 1.1, 3.02, z, 1.3, OC.white)
				A:cyl("Faucet", -0.05, 3.3, z, 0.6, 3.3, z, 0.15, OC.frame)
			end
			A:box("Mirror", -0.42, 0.08, 3.6, 5.4, za + 0.2, zb - 0.2, Color3.fromRGB(170, 190, 200), MAT.glass)
		end
	end)
	-- toilet stalls along band B
	B:segments(0, 4.4, 6.2, 15, 3, 3.2, function(za, zb)
		local n = math.floor((zb - za) / 3.0)
		local z0 = za + ((zb - za) - n * 3.0) / 2
		for j = 0, n - 1 do
			local z = z0 + j * 3.0
			-- partitions run into the bulkhead; the door hangs off the partition post
			B:box("StallPartition", -0.15, 4.2, 0.4, 6.0, z, z + 0.1, OC.locker, nil, true)
			B:box("StallDoor", 4.15, 4.25, 0.5, 6.0, z + 0.1, z + 3.0, OC.locker, nil, true)
			B:cyl("ToiletBowl", 1.1, 0, z + 1.55, 1.1, 1.4, z + 1.55, 1.2, OC.white, true)
			B:box("ToiletTank", 0.05, 0.5, 1.0, 2.4, z + 1.0, z + 2.1, OC.white, nil, true)
		end
		B:box("StallPartition", -0.15, 4.2, 0.4, 6.0, z0 + n * 3.0, z0 + n * 3.0 + 0.1, OC.locker, nil, true)
	end)
end

FURNISH.ward = function(R)
	bothBands(R, function(B)
		B:units(0, 5.8, 6.6, 3.2, 1.8, 8, function(za, zb)
			bed(B, za, zb)
			medBed(B, za, zb, 5.4, R.h)
			B:box("MedicalPanel", -0.42, 0.15, 3.4, 4.6, za + 0.4, zb - 0.4, OC.medical)
			B:box("BedCurtain", 0.3, 5.9, 1.0, math.min(6.6, R.h - 1.4), zb + 0.8, zb + 0.86, OC.curtain)
			-- curtain track on two drop rods from the deckhead (the curtain used to hover)
			B:box("CurtainTrack", -0.05, 6.0, math.min(6.6, R.h - 1.4), math.min(6.6, R.h - 1.4) + 0.1, zb + 0.8 - 0.03, zb + 0.86 + 0.03, OC.frame)
			for _, ru in ipairs({ 0.6, 5.6 }) do
				B:box("CurtainRod", ru - 0.04, ru + 0.04, math.min(6.6, R.h - 1.4) + 0.1, R.h, zb + 0.8 - 0.01, zb + 0.86 + 0.01, OC.frame)
			end
		end)
	end)
end

local function medCabinets(B, h)
	B:segments(0, 2.2, 6.4, 12, 3, 4, function(za, zb)
		counter(B, 0, 2.1, za, zb, 3.1, OC.white, OC.formica)
		B:box("WallCabinets", -0.42, 1.2, 4.2, math.min(6.2, h - 1.2), za, zb, OC.white)
		if FD(B) then
			local n = math.max(1, math.floor((zb - za) / 1.6))
			for k = 0, n - 1 do
				local d0 = za + k * (zb - za) / n
				local d1 = d0 + (zb - za) / n
				B:box("CabinetDoorLine", 1.2, 1.22, 4.25, math.min(6.2, h - 1.2) - 0.05, d1 - 0.02, d1 + 0.02, OC.frame)
				B:box("CabinetGlass", 1.2, 1.23, 4.6, math.min(6.2, h - 1.2) - 0.4, d0 + 0.2, d1 - 0.2, Color3.fromRGB(170, 200, 210), MAT.glass)
				B:box("CounterDoorLine", 2.0, 2.02, 0.3, 2.8, d1 - 0.02, d1 + 0.02, OC.frame)
				B:box("CounterPull", 2.0, 2.06, 2.3, 2.4, d0 + 0.3, d0 + 0.8, OC.stainless)
			end
			B:box("SinkBasin", 0.5, 1.6, 2.95, 3.1, za + 0.5, za + 1.7, OC.stainless)
			B:cyl("SinkTap", 0.15, 3.1, za + 1.1, 0.15, 3.7, za + 1.1, 0.14, OC.stainless)
			B:box("TowelDispenser", 0.0, 0.35, 3.4, 4.0, za + 2.0, za + 2.7, OC.white)
			B:box("SharpsBox", 0.0, 0.4, 3.3, 3.8, zb - 0.9, zb - 0.3, OC.red)
			B:box("GloveBoxes", 0.0, 0.4, 3.2, 3.5, zb - 2.0, zb - 1.1, Color3.fromRGB(70, 110, 200))
		end
	end)
end

FURNISH.operating = function(R)
	local A, B = R.A, R.B
	A:units(0, 6.5, 6.6, 7, 6, 2, function(za, zb)
		local zc = (za + zb) / 2
		A:box("OpTableBase", 2.6, 3.8, 0, 2.2, zc - 0.6, zc + 0.6, OC.frame, nil, true)
		A:box("OpTableTop", 1.0, 5.6, 2.2, 2.6, zc - 1.0, zc + 1.0, Color3.fromRGB(60, 90, 100), nil, true)
		A:cyl("SurgicalLight", 3.3, R.h - 1.9, zc, 3.3, R.h - 1.6, zc, 2.2, OC.white)
		A:cyl("SurgicalLightArm", 3.3, R.h - 1.6, zc, 3.3, R.h, zc, 0.25, OC.frame)
		A:box("AnaesthesiaCart", 0.4, 1.6, 0, 3.6, zb - 1.2, zb, OC.white, nil, true)
	end)
	medCabinets(B, R.h)
end

FURNISH.treatment = function(R)
	local A, B = R.A, R.B
	A:units(0, 5.8, 6.6, 3.2, 3.0, 6, function(za, zb)
		bed(A, za, zb, Color3.fromRGB(70, 110, 120), 5.0)
		medBed(A, za, zb, 5.0, R.h)
		A:box("BedCurtain", 0.3, 5.9, 1.0, math.min(6.6, R.h - 1.4), zb + 1.4, zb + 1.46, OC.curtain)
		-- curtain track on two drop rods from the deckhead (the curtain used to hover)
		A:box("CurtainTrack", -0.05, 6.0, math.min(6.6, R.h - 1.4), math.min(6.6, R.h - 1.4) + 0.1, zb + 1.4 - 0.03, zb + 1.46 + 0.03, OC.frame)
		for _, ru in ipairs({ 0.6, 5.6 }) do
			A:box("CurtainRod", ru - 0.04, ru + 0.04, math.min(6.6, R.h - 1.4) + 0.1, R.h, zb + 1.4 - 0.01, zb + 1.46 + 0.01, OC.frame)
		end
	end)
	medCabinets(B, R.h)
end

FURNISH.dental = function(R)
	local A, B = R.A, R.B
	A:units(0, 6.0, 6.6, 5.0, 3.0, 5, function(za, zb)
		local zc = (za + zb) / 2
		A:box("DentalChairBase", 2.2, 3.4, 0, 1.0, zc - 0.6, zc + 0.6, OC.white, nil, true)
		A:seat("DentalChair", 3.0, zc, 1.6, 2.2, 1.0, 1.7, "+u", Color3.fromRGB(60, 110, 140))
		A:box("DentalChairBack", 1.0, 2.0, 1.7, 3.6, zc - 0.8, zc + 0.8, Color3.fromRGB(60, 110, 140), nil, true)
		A:cyl("DentalLight", 3.4, R.h - 2.0, zc - 1.2, 3.4, R.h - 1.7, zc - 1.2, 1.2, OC.white)
		A:box("DentalLightArm", 3.35, 3.45, R.h - 1.72, R.h, zc - 1.25, zc - 1.15, OC.white)
		A:box("DentalUnit", 4.4, 5.2, 0, 3.0, zc + 1.2, zc + 2.0, OC.white, nil, true)
	end)
	medCabinets(B, R.h)
end

FURNISH.xray = function(R)
	local A, B = R.A, R.B
	A:units(0, 6.0, 6.6, 3.0, 4.0, 2, function(za, zb)
		local zc = (za + zb) / 2
		A:box("XRayTable", 0.6, 5.6, 0, 2.6, zc - 1.1, zc + 1.1, OC.white, nil, true)
		A:box("XRayTube", 2.5, 3.7, R.h - 3.2, R.h - 2.2, zc - 0.6, zc + 0.6, OC.white)
		A:box("XRayColumn", 2.9, 3.3, R.h - 2.2, R.h, zc - 0.2, zc + 0.2, OC.frame)
	end)
	B:units(0, 3.4, 6.6, 6.0, 2.0, 1, function(za, zb)
		B:box("ControlBooth", 0.05, 3.2, 0, 6.4, za, za + 0.15, OC.white, nil, true)
		B:box("LeadGlass", 3.0, 3.2, 3.2, 5.4, za + 0.15, zb, OC.white, MAT.glass, true)
		B:box("BoothWall", 3.0, 3.2, 0, 3.2, za + 0.15, zb, OC.white, nil, true)
	end)
	medCabinets(B, R.h)
end

FURNISH.lab = function(R)
	local A, B = R.A, R.B
	local dark = Color3.fromRGB(34, 36, 40)
	A:segments(0, 2.8, 6.6, 14, 3, 5, function(za, zb, k)
		counter(A, 0, 2.7, za, zb, 3.1, OC.white, dark)
		if k == 1 then
			A:box("FumeHood", 0.1, 2.6, 3.1, math.min(6.6, R.h - 1.2), za + 0.3, za + 4.3, OC.white)
			A:box("FumeHoodSash", 2.6, 2.65, 3.4, 5.6, za + 0.4, za + 4.2, OC.white, MAT.glass)
		end
		A:box("Instruments", 0.3, 1.9, 3.1, 4.0, zb - 3.2, zb - 1.0, OC.machine)
		A:box("InstrumentScreen", 1.9, 1.95, 3.3, 3.9, zb - 2.9, zb - 1.3, Color3.fromRGB(20, 40, 60))
	end)
	B:units(0, 2.2, 6.6, 3.4, 1.0, 8, function(za, zb)
		shelving(B, 0.05, 2.0, za, zb, math.min(6.2, R.h - 1.2), 4, OC.white)
	end)
end

FURNISH.office = function(R)
	bothBands(R, function(B)
		B:units(0, 4.6, 4.2, 4.4, 2.2, 6, function(za, zb)
			desk(B, za, zb, R.name:find("COMMANDER") ~= nil)
		end)
		if wide(B) then
			B:segments(B.width - 1.6, B.width, 4.8, 9, 3, 3.2, function(za, zb)
				local n = math.floor((zb - za) / 1.6)
				for k = 0, n - 1 do
					local fa = za + k * 1.6
					B:box("FilingCabinet", B.width - 1.55, B.width, 0, 4.4, fa + 0.03, fa + 1.57, OC.locker, nil, true)
					if FD(B) then
						for d = 0, 3 do
							local y = 0.3 + d * 1.02
							B:box("FileDrawerLine", B.width - 1.6, B.width - 1.55, y + 0.95, y + 1.0, fa + 0.1, fa + 1.5, OC.lockerDark)
							B:box("FileDrawerPull", B.width - 1.62, B.width - 1.55, y + 0.6, y + 0.7, fa + 0.55, fa + 1.05, OC.stainless)
						end
						B:box("InTray", B.width - 1.4, B.width - 0.3, 4.4, 4.6, fa + 0.2, fa + 1.4, OC.black)
					end
				end
			end, 2)
		end
	end)
	if R.name:find("MAINTENANCE CONTROL") or R.name:find("DIVISION") then
		R:endScreens({ "board", "status" })
	end
end

FURNISH.postoffice = function(R)
	local A, B = R.A, R.B
	A:segments(0, 1.6, 6.4, 12, 2.5, 4, function(za, zb)
		A:box("SortingCubbies", 0.05, 1.5, 0, math.min(6.2, R.h - 1.2), za, zb, OC.wood, nil, true)
		A:box("CubbyFaces", 1.5, 1.55, 0.4, math.min(6.0, R.h - 1.4), za + 0.1, zb - 0.1, OC.woodDark)
	end)
	B:segments(0, 2.8, 3.5, 16, 3, 6, function(za, zb)
		counter(B, 0.6, 2.8, za, zb, 3.4, OC.wood, OC.formica)
	end, 1)
	B:units(0, 2.6, 2.6, 2.6, 1.0, 6, function(za, zb)
		B:box("MailBag", 0.4, 2.2, 0, 1.8, za + 0.2, zb - 0.2, Color3.fromRGB(70, 80, 110), nil, true)
	end)
end

FURNISH.machineshop = function(R)
	local A, B = R.A, R.B
	A:segments(0, 2.9, 6.2, 12, 3, 4, function(za, zb)
		workbench(A, za, zb)
	end)
	B:units(0, 3.2, 6.2, 7.0, 2.5, 6, function(za, zb, n)
		if n % 2 == 1 then
			lathe(B, za, zb)
		else
			drillPress(B, za, za + 3.0, false)
			drillPress(B, za + 3.8, zb, true)
		end
	end)
	aisleLockers(A, math.min(6, R.h - 1.4), Color3.fromRGB(150, 40, 36))
end

FURNISH.welding = function(R)
	local A, B = R.A, R.B
	A:units(0, 4.0, 6.4, 6.0, 1.5, 4, function(za, zb)
		A:box("WeldingCurtain", 3.9, 4.0, 0.4, 6.2, za, zb, Color3.fromRGB(220, 110, 30))
		A:box("WeldingCurtainSide", 0, 4.0, 0.4, 6.2, za, za + 0.08, Color3.fromRGB(220, 110, 30))
		A:box("WeldingTable", 0.6, 3.0, 0, 2.9, za + 1.2, zb - 1.2, OC.machineDark, nil, true)
		A:box("WeldingMachine", 0.1, 1.2, 0, 2.6, zb - 1.0, zb - 0.1, Color3.fromRGB(40, 70, 130), nil, true)
		A:cyl("GasBottle", 0.5, 0, za + 0.6, 0.5, 4.6, za + 0.6, 0.8, Color3.fromRGB(60, 120, 60), true)
	end)
	B:segments(0, 2.4, 5.6, 16, 3, 8, function(za, zb)
		-- pipe stock rack
		for _, y in ipairs({ 1.5, 3.2, 4.9 }) do
			B:box("PipeRackArm", 0.05, 2.3, y - 0.15, y, za + 0.5, za + 0.8, OC.frame, nil, true)
			B:box("PipeRackArm", 0.05, 2.3, y - 0.15, y, zb - 0.8, zb - 0.5, OC.frame, nil, true)
			B:cyl("PipeStock", 0.7, y + 0.25, za + 0.1, 0.7, y + 0.25, zb - 0.1, 0.5, PIPE.service)
			B:cyl("PipeStock", 1.5, y + 0.2, za + 0.1, 1.5, y + 0.2, zb - 0.1, 0.4, PIPE.steam)
		end
		B:box("PipeRackPost", 0.03, 0.25, 0, 5.2, za + 0.5, za + 0.8, OC.frame, nil, true)
		B:box("PipeRackPost", 0.03, 0.25, 0, 5.2, zb - 0.8, zb - 0.5, OC.frame, nil, true)
	end, 2)
	B:segments(0, 2.9, 6.2, 12, 3, 4, function(za, zb)
		workbench(B, za, zb)
	end, 2)
end

FURNISH.elecshop = function(R)
	bothBands(R, function(B)
		B:segments(0, 2.9, 6.2, 10, 2.6, 4, function(za, zb)
			workbench(B, za, zb, Color3.fromRGB(70, 110, 90))
			local n = math.max(1, math.floor((zb - za) / 3.2))
			for k = 1, n do
				local z = za + (k - 0.5) * (zb - za) / n
				B:box("TestSet", 0.3, 1.6, 3.05, 4.1, z - 1.0, z + 0.8, OC.machineDark)
				B:box("TestSetScreen", 1.6, 1.65, 3.25, 3.95, z - 0.8, z + 0.2, Color3.fromRGB(30, 80, 50), MAT.lens)
			end
		end)
		if wide(B) then
			B:units(2.9, 4.4, 3.6, 2.6, 2.2, 6, function(za, zb)
				chair(B, 3.6, (za + zb) / 2, "-u")
			end)
		end
	end)
end

FURNISH.paraloft = function(R)
	local A, B = R.A, R.B
	A:segments(0, 3.4, 3.2, 20, 3, 8, function(za, zb)
		A:box("PackingTable", 0.3, 3.3, 2.6, 2.8, za, zb, OC.wood, nil, true)
		A:box("PackingTableLeg", 0.4, 3.2, 0, 2.6, za + 0.2, za + 0.5, OC.frame, nil, true)
		A:box("PackingTableLeg", 0.4, 3.2, 0, 2.6, zb - 0.5, zb - 0.2, OC.frame, nil, true)
		A:box("Parachute", 0.9, 2.6, 2.8, 3.3, za + 1, za + 4.5, Color3.fromRGB(200, 190, 150))
	end)
	B:units(0, 4.3, 4.0, 3.0, 1.8, 6, function(za, zb)
		local zc = (za + zb) / 2
		B:box("SewingTable", 0.2, 2.4, 2.5, 2.7, za, zb, OC.formica, nil, true)
		B:box("SewingTableFrame", 0.3, 2.3, 0, 2.5, za + 0.1, za + 0.3, OC.frame, nil, true)
		B:box("SewingMachine", 0.7, 1.4, 2.7, 3.6, zc - 0.7, zc + 0.7, Color3.fromRGB(40, 60, 50))
		chair(B, 3.4, zc, "-u")
	end)
end

FURNISH.laundry = function(R)
	local A, B = R.A, R.B
	A:units(0, 3.3, 4.2, 3.2, 0.3, nil, function(za, zb)
		local zc = (za + zb) / 2
		A:box("Washer", 0.1, 3.2, 0, 4.0, za, zb, OC.white, nil, true)
		A:cyl("WasherDoor", 3.2, 2.2, zc, 3.3, 2.2, zc, 2.0, Color3.fromRGB(110, 130, 140), MAT.glass)
		A:box("WasherControls", 3.2, 3.25, 3.4, 3.85, za + 0.4, zb - 0.4, OC.black)
	end)
	B:units(0, 3.3, math.min(7.0, R.h - 1.0), 3.2, 0.3, nil, function(za, zb)
		local zc = (za + zb) / 2
		local h = math.min(6.8, R.h - 1.2)
		B:box("DryerStack", 0.1, 3.2, 0, h, za, zb, OC.white, nil, true)
		B:cyl("DryerDoor", 3.2, h * 0.27, zc, 3.3, h * 0.27, zc, 1.8, OC.machineDark)
		B:cyl("DryerDoor", 3.2, h * 0.72, zc, 3.3, h * 0.72, zc, 1.8, OC.machineDark)
	end)
	if wide(A) then
		A:units(5.0, 7.4, 3.2, 6, 3, 4, function(za, zb)
			pedestalTable(A, 5.0, 7.4, za, zb, 3.0, OC.formica)
		end)
	end
end

FURNISH.tailor = function(R)
	local A, B = R.A, R.B
	A:units(0, 3.4, 4.2, 4.0, 1.5, 6, function(za, zb)
		A:box("PressingMachine", 0.4, 3.2, 0, 2.8, za + 0.3, zb - 0.3, OC.machine, nil, true)
		A:box("PressHead", 0.6, 3.0, 2.8, 3.6, za + 0.6, zb - 0.6, OC.stainless)
	end)
	B:segments(0, 2.4, 6.2, 12, 3, 4, function(za, zb)
		B:box("ClothesRail", 1.1, 1.3, 5.2, 5.35, za, zb, OC.frame)
		B:box("ClothesRailPost", 1.1, 1.3, 0, 5.2, za, za + 0.2, OC.frame, nil, true)
		B:box("ClothesRailPost", 1.1, 1.3, 0, 5.2, zb - 0.2, zb, OC.frame, nil, true)
		B:box("Uniforms", 0.4, 2.0, 2.4, 5.2, za + 0.4, zb - 0.4, Color3.fromRGB(40, 50, 80))
	end)
end

FURNISH.store = function(R)
	bothBands(R, function(B)
		B:units(0, 2.2, 6.4, 5.2, 0.4, nil, function(za, zb)
			shelving(B, 0.05, 2.0, za, zb, math.min(6, R.h - 1.4), 4)
		end)
	end)
	R.B:segments(2.6, 5.4, 3.5, 10, 3, 6, function(za, zb)
		counter(R.B, 3.0, 5.4, za, zb, 3.4, OC.wood, OC.formica)
		R.B:box("CashRegister", 3.6, 4.6, 3.4, 4.1, za + 1, za + 2.2, OC.black)
	end, 1)
end

FURNISH.barber = function(R)
	local A, B = R.A, R.B
	A:units(0, 4.6, 6.0, 4.0, 1.2, 6, function(za, zb)
		local zc = (za + zb) / 2
		A:box("BarberCounter", 0.05, 1.3, 0, 3.0, za + 0.3, zb - 0.3, OC.white, nil, true)
		A:box("BarberMirror", -0.42, 0.08, 3.4, 5.8, za + 0.3, zb - 0.3, Color3.fromRGB(170, 190, 200), MAT.glass)
		A:cyl("BarberChairBase", 3.0, 0, zc, 3.0, 1.2, zc, 1.2, OC.frame, true)
		A:seat("BarberChair", 3.0, zc, 1.6, 1.7, 1.2, 1.9, "-u", OC.red)
		A:box("BarberChairBack", 3.75, 3.95, 1.9, 4.0, zc - 0.7, zc + 0.7, OC.red, nil, true)
	end)
	B:units(0, 2.5, 3.3, 6, 3, 2, function(za, zb)
		sofa(B, za, zb, OC.cushion)
	end)
end

FURNISH.studio = function(R)
	local A, B = R.A, R.B
	A:units(0, math.min(6, A.width), 6.6, 10, 2, 1, function(za, zb)
		A:box("StudioBackdrop", 0.03, 0.2, 0, math.min(6.6, R.h - 1.0), za, zb, Color3.fromRGB(30, 50, 90))
		pedestalTable(A, 1.4, 3.4, za + 2, zb - 2, 2.6, OC.wood)
		chair(A, 4.2, za + 3.5, "-u")
		chair(A, 4.2, zb - 3.5, "-u")
	end)
	B:units(0, 2.8, 6.0, 2.4, 3.0, 3, function(za, zb)
		local zc = (za + zb) / 2
		B:cyl("CameraTripod", 2.0, 0, zc, 2.0, 4.2, zc, 0.35, OC.black, true)
		B:box("TVCamera", 1.4, 2.6, 4.2, 5.0, zc - 0.5, zc + 0.5, OC.black)
	end)
	B:segments(0, 2.8, 4.2, 12, 3, 6, function(za, zb)
		counter(B, 0, 2.6, za, zb, 2.8, OC.machineDark, OC.black)
		wallTV(B, za + 0.5, zb - 0.5, 3.6, 5.4)
	end, 1)
end

FURNISH.classroom = function(R)
	bothBands(R, function(B)
		local across = math.floor((B.width - 0.4) / 2.6)
		B:units(0, B.width, 3.6, 3.4, 0.6, 7, function(za, zb)
			for c = 1, across do
				local uc = 0.4 + (c - 0.5) * 2.6
				B:box("StudentDesk", uc - 1.15, uc + 1.15, 2.4, 2.55, zb - 1.0, zb, OC.formica, nil, true)
				B:box("StudentDeskLeg", uc - 0.1, uc + 0.1, 0, 2.4, zb - 0.6, zb - 0.4, OC.frame, nil, true)
				chair(B, uc, za + 1.0, "+z")
			end
		end, true)
	end)
	R:endScreens({ "tv" })
end

FURNISH.lounge = function(R)
	local A, B = R.A, R.B
	A:units(0, 4.7, 6.0, 7, 3.0, 4, function(za, zb)
		sofa(A, za, zb, OC.cushion)
		wallTV(A, za + 1.2, zb - 1.2, 3.8, 5.6)
		A:box("CoffeeTable", 3.0, 4.6, 0, 1.2, za + 1.8, zb - 1.8, OC.wood, nil, true)
	end)
	B:units(0, B.width, 3.6, 6.0, 2.0, 5, function(za, zb)
		local u0 = 1.0
		local u1 = math.min(B.width - 1.0, u0 + 3.0)
		local uc = (u0 + u1) / 2
		pedestalTable(B, u0 + 0.4, u1 - 0.4, za + 1.7, zb - 1.7, 2.5, OC.formica)
		chair(B, uc, za + 0.85, "+z")
		chair(B, uc, zb - 0.85, "-z")
	end)
	R:endCounter("z0", 5, "SnackBar")
end

FURNISH.library = function(R)
	local A, B = R.A, R.B
	A:segments(0, 1.6, 6.4, 10, 2.6, 4, function(za, zb)
		A:box("Bookcase", 0.05, 1.5, 0, math.min(6.2, R.h - 1.2), za, zb, OC.woodDark, nil, true)
		for k = 1, 4 do
			local y = 0.5 + (k - 1) * 1.4
			A:box("Books", 1.5, 1.55, y, y + 1.0, za + 0.15, zb - 0.15, OC.goods[k % #OC.goods + 1])
		end
	end)
	B:units(0, B.width, 3.6, 6.0, 2.2, 5, function(za, zb)
		local u0, u1 = 0.6, math.min(B.width - 0.6, 3.6)
		pedestalTable(B, u0, u1, za + 1.7, zb - 1.7, 2.5, OC.wood)
		chair(B, (u0 + u1) / 2, za + 0.85, "+z")
		chair(B, (u0 + u1) / 2, zb - 0.85, "-z")
	end)
end

FURNISH.chapel = function(R)
	bothBands(R, function(B)
		local u1 = B.width - 0.3
		B:units(0, B.width, 3.4, 2.8, 0.9, 9, function(za, zb)
			B:seat("Pew", (0.4 + u1) / 2, za + 1.2, u1 - 0.4 - 0.4, 1.2, 1.4, 1.65, "+z", OC.wood)
			B:box("PewBack", 0.4, u1 - 0.02, 1.65, 3.3, za + 0.42, za + 0.62, OC.wood, nil, true)
			B:box("PewEnd", 0.3, 0.45, 0, 3.4, za + 0.4, za + 2.0, OC.woodDark, nil, true)
			B:box("PewEnd", u1 - 0.15, u1, 0, 3.4, za + 0.4, za + 2.0, OC.woodDark, nil, true)
		end, true)
	end)
	R:altar()
end

FURNISH.gym = function(R)
	local A, B = R.A, R.B
	A:units(0, math.min(6.0, A.width), 5.5, 2.8, 0.8, nil, function(za, zb)
		local zc = (za + zb) / 2
		A:box("TreadmillDeck", 0.8, 5.8, 0, 0.8, zc - 1.1, zc + 1.1, OC.black, nil, true)
		A:box("TreadmillConsole", 0.6, 1.2, 0.8, 4.6, zc - 1.0, zc + 1.0, OC.machineDark, nil, true)
		A:box("TreadmillScreen", 1.2, 1.25, 3.6, 4.4, zc - 0.6, zc + 0.6, Color3.fromRGB(20, 40, 60))
	end, 8)
	B:units(0, 5.6, 6.0, 4.2, 1.6, 6, function(za, zb, k)
		local zc = (za + zb) / 2
		if k % 2 == 1 then
			B:box("WeightBench", 1.4, 5.2, 0.9, 1.4, zc - 0.5, zc + 0.5, OC.black, nil, true)
			B:box("WeightBenchLeg", 1.6, 5.0, 0, 0.9, zc - 0.3, zc + 0.3, OC.frame, nil, true)
			B:box("SquatRackPost", 0.5, 0.8, 0, 5.8, zc - 1.8, zc - 1.5, OC.frame, nil, true)
			B:box("SquatRackPost", 0.5, 0.8, 0, 5.8, zc + 1.5, zc + 1.8, OC.frame, nil, true)
			B:cyl("Barbell", 0.9, 4.4, zc - 2.0, 0.9, 4.4, zc + 2.0, 0.2, OC.frame)
			B:cyl("Plate", 0.9, 4.4, zc - 1.6, 0.9, 4.4, zc - 1.3, 1.5, OC.black)
			B:cyl("Plate", 0.9, 4.4, zc + 1.3, 0.9, 4.4, zc + 1.6, 1.5, OC.black)
		else
			B:box("DumbbellRack", 0.2, 2.0, 0, 2.8, za + 0.3, zb - 0.3, OC.frame, nil, true)
			B:box("Dumbbells", 0.4, 1.8, 2.8, 3.2, za + 0.5, zb - 0.5, OC.black)
			B:box("Mirror", -0.42, 0.08, 3.4, 6.0, za + 0.3, zb - 0.3, Color3.fromRGB(170, 190, 200), MAT.glass)
		end
	end)
end

FURNISH.brig = function(R)
	local A, B = R.A, R.B
	local h = R.h - 0.3
	B:units(0, B.width, h, 6.0, 0.2, 7, function(za, zb)
		local front = B.width - 0.2
		B:box("CellWall", 0, front, 0, h, zb - 0.15, zb, OC.white, nil, true)
		for k = 0, 7 do
			local z = za + 0.4 + k * (zb - za - 0.8) / 7
			B:box("CellBar", front - 0.1, front + 0.05, 0, h, z - 0.06, z + 0.06, OC.machineDark, nil, true)
		end
		B:box("CellRail", front - 0.12, front + 0.07, h - 0.4, h - 0.25, za, zb, OC.machineDark)
		B:box("CellBunk", 0.1, 2.4, 1.6, 1.8, za + 0.3, zb - 0.5, OC.frame, nil, true)
		B:box("CellBunkPad", 0.15, 2.35, 1.8, 2.0, za + 0.4, zb - 0.6, OC.mattress)
		B:cyl("CellToilet", B.width - 1.6, 0, zb - 0.9, B.width - 1.6, 1.4, zb - 0.9, 1.0, OC.stainless, true)
	end)
	A:units(0, 4.6, 4.2, 4.4, 3.0, 2, function(za, zb)
		desk(A, za, zb, false)
	end)
	aisleLockers(A, math.min(6, R.h - 1.4))
end

-- ------------------------------------------------ machinery spaces

local function machineryPipes(R, colors)
	-- extra overhead runs above the machinery
	for k, c in ipairs(colors) do
		local B = (k % 2 == 1) and R.A or R.B
		local u = 0.5 + math.floor((k - 1) / 2) * 0.9
		R:pipeAlong(B, u, R.h - 1.05 - 0.15 * ((k - 1) % 2), 0.5, c)
	end
end

FURNISH.turbogen = function(R)
	local A, B = R.A, R.B
	B:units(0, B.width, 5.6, 20, 4, 2, function(za, zb)
		local uc = B.width / 2
		outline(B, uc - 2.4, uc + 2.4, za, zb)
		B:box("TGSkid", uc - 2.4, uc + 2.4, 0.04, 0.7, za, zb, OC.machineDark, nil, true)
		B:cyl("SteamTurbine", uc, 2.9, za + 0.6, uc, 2.9, za + 9, 4.2, OC.machine, true)
		B:box("ReductionGear", uc - 2.0, uc + 2.0, 0.7, 4.4, za + 9, za + 12.5, OC.machineDark, nil, true)
		B:cyl("Generator", uc, 2.9, za + 12.5, uc, 2.9, zb - 0.6, 3.8, OC.motor, true)
		B:cyl("SteamInlet", uc, 5.0, za + 3, uc, R.h - 0.75, za + 3, 1.0, PIPE.steam)
	end)
	A:segments(0, 4.4, 6.6, 14, 3, 6, function(za, zb)
		switchboard(A, za, zb, math.min(6.2, R.h - 1.2))
	end, 2)
	if wide(A) then
		A:units(4.6, 7.4, 3.0, 5, 2, 2, function(za, zb)
			pump(A, za, zb, PIPE.seawater, 4.6)
		end)
	end
	machineryPipes(R, { PIPE.steam, PIPE.seawater, PIPE.service })
end

FURNISH.diesel = function(R)
	local A, B = R.A, R.B
	B:units(0, B.width, 5.6, 22, 4, 1, function(za, zb)
		local uc = B.width / 2
		outline(B, uc - 2.4, uc + 2.4, za, zb)
		B:box("DieselSkid", uc - 2.4, uc + 2.4, 0.04, 0.7, za, zb, OC.machineDark, nil, true)
		B:box("DieselEngine", uc - 2.0, uc + 2.0, 0.7, 4.8, za + 1, za + 12, OC.motor, nil, true)
		B:box("CylinderHeads", uc - 1.6, uc + 1.6, 4.8, 5.4, za + 1.5, za + 11.5, OC.machine, nil, true)
		B:cyl("EDGenerator", uc, 2.8, za + 12, uc, 2.8, zb - 1, 3.6, OC.machine, true)
		B:cyl("Exhaust", uc, 5.4, za + 3, uc, R.h - 0.75, za + 3, 1.2, Color3.fromRGB(150, 150, 140))
	end)
	A:segments(0, 4.4, 6.6, 12, 3, 6, function(za, zb)
		switchboard(A, za, zb, math.min(6.2, R.h - 1.2))
	end, 1)
	A:units(0, 2.4, 6.0, 3, 2, 3, function(za, zb)
		tank(A, 1.2, (za + zb) / 2, 2.2, math.min(5.6, R.h - 2), Color3.fromRGB(150, 110, 50))
	end)
	machineryPipes(R, { PIPE.fuel, PIPE.seawater, PIPE.air })
end

FURNISH.switchgear = function(R)
	bothBands(R, function(B)
		B:segments(0, 4.4, 6.8, 16, 3.2, 6, function(za, zb)
			switchboard(B, za, zb, math.min(6.4, R.h - 1.0))
		end)
	end)
	machineryPipes(R, { PIPE.chilled })
end

FURNISH.distilling = function(R)
	local A, B = R.A, R.B
	B:units(0, 4.6, 7, 4.4, 1.0, 6, function(za, zb)
		local zc = (za + zb) / 2
		outline(B, 0.4, 4.4, za + 0.2, zb - 0.2)
		tank(B, 2.4, zc, 3.6, math.min(7.2, R.h - 1.3), OC.white)
	end)
	A:units(0, 3.4, 3.0, 5, 2, 4, function(za, zb)
		pump(A, za, zb, PIPE.potable)
	end)
	machineryPipes(R, { PIPE.potable, PIPE.seawater, PIPE.steam, PIPE.service })
end

FURNISH.aircond = function(R)
	local A, B = R.A, R.B
	B:units(0, B.width, 6, 12, 3, 3, function(za, zb)
		local u1 = math.min(B.width - 0.4, 4.6)
		outline(B, 0.6, u1, za, zb)
		B:box("Chiller", 0.6, u1, 0.04, 3.6, za, zb, OC.machine, nil, true)
		B:cyl("ChillerCompressor", (0.6 + u1) / 2, 4.6, za + 1, (0.6 + u1) / 2, 4.6, zb - 3, 2.0, OC.motor, true)
		B:box("ChillerPanel", u1, u1 + 0.05, 1.6, 3.2, za + 1, za + 3, OC.black)
	end)
	A:units(0, 3.4, 3.0, 5, 2, 4, function(za, zb)
		pump(A, za, zb, PIPE.chilled)
	end)
	machineryPipes(R, { PIPE.chilled, PIPE.chilled, PIPE.seawater })
end

FURNISH.fuelpump = function(R)
	local A, B = R.A, R.B
	A:units(0, 3.4, 3.0, 5, 2, 4, function(za, zb)
		pump(A, za, zb, PIPE.fuel)
	end)
	B:units(0, 2.8, 6, 3, 1.5, 6, function(za, zb)
		tank(B, 1.4, (za + zb) / 2, 2.2, math.min(5.0, R.h - 2.5), PIPE.fuel)
	end)
	machineryPipes(R, { PIPE.fuel, PIPE.fuel, PIPE.service })
end

FURNISH.firepump = function(R)
	local A, B = R.A, R.B
	A:units(0, 3.4, 3.0, 5, 2, 4, function(za, zb)
		pump(A, za, zb, PIPE.firemain)
	end)
	B:units(0, 3.4, 3.0, 5, 2, 4, function(za, zb)
		pump(B, za, zb, PIPE.firemain)
	end)
	machineryPipes(R, { PIPE.firemain, PIPE.firemain, PIPE.seawater })
end

FURNISH.rxaux = function(R)
	local A, B = R.A, R.B
	A:units(0, 3.4, 3.0, 5, 2, 3, function(za, zb)
		pump(A, za, zb, PIPE.service)
	end)
	B:units(0, 4.0, 7, 4.0, 1.5, 4, function(za, zb)
		tank(B, 2.0, (za + zb) / 2, 3.0, math.min(7.0, R.h - 1.4), OC.white)
	end)
	B:segments(0, 4.4, 6.6, 10, 3, 5, function(za, zb)
		switchboard(B, za, zb, math.min(6.2, R.h - 1.2))
	end, 1)
	machineryPipes(R, { PIPE.service, PIPE.steam, PIPE.chilled, PIPE.seawater })
end

FURNISH.shaft = function(R)
	local B = R.B
	local uc = math.min(B.width - 1.6, 2.6)
	local runs = B:runs(uc - 1.6, uc + 1.6, 0.05, 4.4, 8)
	for _, r in ipairs(runs) do
		B:cyl("PropellerShaft", uc, 2.2, r[1] + 0.2, uc, 2.2, r[2] - 0.2, 2.0, OC.machine, true)
		local n = math.max(1, math.floor((r[2] - r[1]) / 14))
		for k = 0, n do
			local z = r[1] + 1.0 + k * (r[2] - r[1] - 2.0) / n
			B:box("LineShaftBearing", uc - 1.5, uc + 1.5, 0, 3.6, z - 0.8, z + 0.8, OC.machineDark, nil, true)
		end
		B:box("ShaftGuardRail", uc + 2.0, uc + 2.15, 3.2, 3.35, r[1] + 0.2, r[2] - 0.2, COLOR.yellow, nil, true)
	end
	R.A:units(0, 3.4, 3.0, 5, 3, 2, function(za, zb)
		pump(R.A, za, zb, PIPE.service)
	end)
	machineryPipes(R, { PIPE.service, PIPE.seawater })
end

FURNISH.hoist = function(R)
	local A, B = R.A, R.B
	B:units(0, B.width, 6, 10, 2, 2, function(za, zb)
		local uc = B.width / 2
		outline(B, uc - 2.2, uc + 2.2, za, zb)
		B:box("HoistBase", uc - 2.2, uc + 2.2, 0.04, 1.0, za, zb, OC.machineDark, nil, true)
		B:cyl("HoistDrum", uc, 2.6, za + 1, uc, 2.6, za + 6, 3.0, OC.machine, true)
		B:cyl("HoistMotor", uc, 2.4, za + 6.4, uc, 2.4, zb - 0.5, 2.2, OC.motor, true)
	end)
	A:segments(0, 4.4, 6.6, 12, 3, 6, function(za, zb)
		switchboard(A, za, zb, math.min(6.2, R.h - 1.2))
	end, 2)
	machineryPipes(R, { PIPE.service })
end

FURNISH.catmachinery = function(R)
	-- below the catapult trough: accumulators, the retraction engine, lube pumps
	local A, B = R.A, R.B
	local h = R.h
	B:units(0, B.width, h - 0.5, 14, 2, 2, function(za, zb)
		local uc = B.width / 2
		hTank(B, uc, 2.2, za, zb, math.min(3.4, h - 2.2), OC.machine)
		B:cyl("SteamLine", uc, 2.2 + 1.5, za + 2, uc, h - 0.75, za + 2, 1.0, PIPE.steam)
	end)
	A:units(0, 3.6, h - 1.0, 12, 3, 2, function(za, zb)
		outline(A, 0.4, 3.4, za, zb)
		A:box("RetractionEngine", 0.4, 3.4, 0.04, 2.8, za, zb, OC.motor, nil, true)
		A:box("RetractionEngineHead", 0.8, 3.0, 2.8, 4.0, za + 1, za + 4, OC.machine, nil, true)
	end)
	A:units(0, 3.4, 3.0, 5, 2, 2, function(za, zb)
		pump(A, za, zb, PIPE.air)
	end)
	machineryPipes(R, { PIPE.steam, PIPE.air, PIPE.steam })
end

FURNISH.arresting = function(R)
	local A, B = R.A, R.B
	local h = R.h
	B:units(0, B.width, h - 0.5, 34, 3, 1, function(za, zb)
		local uc = B.width / 2
		outline(B, uc - 2.4, uc + 2.4, za, zb)
		B:box("EngineFoundation", uc - 2.4, uc + 2.4, 0.04, 0.6, za, zb, OC.machineDark, nil, true)
		B:cyl("ArrestingEngine", uc, 2.2, za + 6, uc, 2.2, zb - 1, math.min(3.2, h - 2.6), OC.machine, true)
		B:box("Crosshead", uc - 2.2, uc + 2.2, 0.6, 4.2, za + 1.5, za + 3.5, OC.machineDark, nil, true)
		for k = 0, 2 do
			local z = za + 0.6 + k * 1.0
			B:cyl("Sheave", uc - 1.9, 2.4, z, uc + 1.9, 2.4, z, math.min(3.0, h - 2.8), Color3.fromRGB(90, 96, 100))
		end
	end)
	A:units(0, 2.8, 6, 3.2, 1.0, 4, function(za, zb)
		tank(A, 1.4, (za + zb) / 2, 2.6, math.min(6.0, h - 1.0), OC.white)
	end)
	A:units(0, 3.4, 3.0, 5, 2, 2, function(za, zb)
		pump(A, za, zb, PIPE.air)
	end)
	machineryPipes(R, { PIPE.air, PIPE.service })
end

-- ------------------------------------------------ magazines

FURNISH.bombmag = function(R)
	bothBands(R, function(B)
		local strips = { 0.3 }
		if wide(B) then
			strips = { 0.3, 4.9 }
		end
		for _, u0 in ipairs(strips) do
			B:units(u0, u0 + 4.2, 2.6, 2.6, 0.8, 9, function(za, zb)
				local zc = (za + zb) / 2
				B:box("BombPallet", u0, u0 + 4.2, 0, 0.35, za, zb, OC.pallet, nil, true)
				for _, t in ipairs({ { 0.35, -0.6 }, { 0.35, 0.6 }, { 1.45, 0 } }) do
					local y = t[1] + 0.55
					B:cyl("Bomb", u0 + 0.2, y, zc + t[2], u0 + 3.6, y, zc + t[2], 1.1, OC.ordnance)
					B:cyl("BombBand", u0 + 3.6, y, zc + t[2], u0 + 3.9, y, zc + t[2], 0.95, COLOR.yellow)
				end
			end)
		end
	end)
end

FURNISH.missilemag = function(R)
	bothBands(R, function(B)
		B:segments(0, 2.4, 6.0, 13.5, 3, 10, function(za, zb)
			local top = math.min(5.6, R.h - 1.4)
			B:box("MissileRackPost", 0.05, 2.3, 0, top, za, za + 0.25, OC.frame, nil, true)
			B:box("MissileRackPost", 0.05, 2.3, 0, top, zb - 0.25, zb, OC.frame, nil, true)
			for k = 0, 2 do
				local y = 0.7 + k * (top - 0.9) / 3
				B:box("MissileRackShelf", 0.05, 2.3, y - 0.12, y, za + 0.25, zb - 0.25, OC.frame, nil, true)
				for _, u in ipairs({ 0.65, 1.7 }) do
					B:cyl("Missile", u, y + 0.4, za + 0.4, u, y + 0.4, zb - 0.9, 0.7, OC.missile)
					B:cyl("MissileSeeker", u, y + 0.4, zb - 0.9, u, y + 0.4, zb - 0.4, 0.55, Color3.fromRGB(70, 70, 66))
				end
			end
		end)
	end)
end

FURNISH.ammomag = function(R)
	bothBands(R, function(B)
		B:units(0.3, 3.3, 4.0, 2.4, 0.5, 14, function(za, zb)
			B:box("AmmoPallet", 0.3, 3.3, 0, 0.3, za, zb, OC.pallet, nil, true)
			B:box("AmmoCans", 0.4, 3.2, 0.3, 2.4, za + 0.1, zb - 0.1, OC.ordnance, nil, true)
			B:box("AmmoCansTop", 0.45, 3.15, 2.4, 3.5, za + 0.2, zb - 0.2, OC.ordnance, nil, true)
		end)
	end)
end

FURNISH.armory = function(R)
	local A, B = R.A, R.B
	A:units(0, 1.6, 6.2, 3.0, 0.4, 10, function(za, zb)
		A:box("RifleRack", 0.05, 1.4, 0, 5.4, za, zb, OC.machineDark, nil, true)
		for k = 0, 4 do
			local z = za + 0.4 + k * 0.55
			A:box("Rifle", 1.4, 1.55, 1.2, 4.9, z, z + 0.12, OC.black)
		end
	end)
	B:segments(0, 2.9, 6.2, 12, 3, 4, function(za, zb)
		workbench(B, za, zb, Color3.fromRGB(60, 70, 60))
	end, 2)
	B:segments(0, 1.6, 6.2, 10, 3, 3, function(za, zb)
		lockerBank(B, 0.05, 1.4, za, zb, math.min(6, R.h - 1.4), OC.machineDark)
	end, 2)
end

FURNISH.bombassy = function(R)
	local A, B = R.A, R.B
	A:units(0, 4.6, 4.2, 6, 2.0, 5, function(za, zb)
		local zc = (za + zb) / 2
		A:box("BombTruckFrame", 0.6, 4.2, 0.6, 1.0, za + 0.5, zb - 0.5, Color3.fromRGB(200, 170, 40), nil, true)
		for _, u in ipairs({ 1.0, 3.8 }) do
			A:cyl("BombTruckWheel", u, 0.3, za + 0.8, u, 0.3, za + 1.2, 0.6, OC.black)
			A:cyl("BombTruckWheel", u, 0.3, zb - 1.2, u, 0.3, zb - 0.8, 0.6, OC.black)
		end
		A:cyl("Bomb", 0.8, 1.6, zc, 4.0, 1.6, zc, 1.2, OC.ordnance)
		A:cyl("BombBand", 4.0, 1.6, zc, 4.3, 1.6, zc, 1.0, COLOR.yellow)
	end)
	B:segments(0, 2.9, 6.2, 12, 3, 4, function(za, zb)
		workbench(B, za, zb, OC.machineDark)
	end, 3)
end

-- ------------------------------------------------ stowage

FURNISH.provisions = function(R)
	bothBands(R, function(B)
		B:units(0, 2.4, 6.6, 8.0, 0.4, nil, function(za, zb)
			shelving(B, 0.05, 2.3, za, zb, math.min(6.2, R.h - 1.2), 4)
		end)
		if wide(B) then
			B:units(3.8, 7.6, 4.0, 3.6, 2.0, 6, function(za, zb)
				B:box("Pallet", 3.8, 7.6, 0, 0.35, za, zb, OC.pallet, nil, true)
				B:box("Cases", 3.9, 7.5, 0.35, 3.2, za + 0.1, zb - 0.1, Color3.fromRGB(176, 140, 90), nil, true)
			end)
		end
	end)
end

FURNISH.coldstore = function(R)
	local frost = R.name:find("FREEZER") ~= nil
	bothBands(R, function(B)
		B:units(0, 2.4, 6.6, 8.0, 0.4, nil, function(za, zb)
			shelving(B, 0.05, 2.3, za, zb, math.min(6.2, R.h - 1.2), 4, frost and Color3.fromRGB(200, 214, 226) or nil)
		end)
	end)
end

FURNISH.linen = function(R)
	bothBands(R, function(B)
		B:units(0, 2.4, 6.6, 8.0, 0.4, nil, function(za, zb)
			shelving(B, 0.05, 2.3, za, zb, math.min(6.2, R.h - 1.2), 5, OC.white)
		end)
	end)
end

FURNISH.hazmat = function(R)
	bothBands(R, function(B)
		B:units(0, 2.2, 6.4, 3.4, 0.4, 10, function(za, zb, k)
			local c = (k % 3 == 0) and Color3.fromRGB(170, 40, 36) or COLOR.yellow
			B:box("FlammablesLocker", 0.05, 2.1, 0, math.min(5.6, R.h - 1.4), za, zb, c, nil, true)
			B:box("LockerSeam", 2.1, 2.15, 0.3, math.min(5.3, R.h - 1.7), (za + zb) / 2 - 0.04, (za + zb) / 2 + 0.04, OC.black)
		end)
	end)
end

FURNISH.flightgear = function(R)
	bothBands(R, function(B)
		B:segments(0, 1.6, 6.2, 12, 2.6, 3, function(za, zb)
			lockerBank(B, 0.05, 1.4, za, zb, math.min(5.0, R.h - 2.2), Color3.fromRGB(88, 94, 70))
			B:box("HelmetShelf", 0.05, 1.5, math.min(5.0, R.h - 2.2), math.min(5.1, R.h - 2.1), za, zb, OC.frame)
			local n = math.floor((zb - za) / 1.5)
			for k = 0, n - 1 do
				local z = za + 0.75 + k * 1.5
				B:cyl("FlightHelmet", 0.75, math.min(5.1, R.h - 2.1), z, 0.75, math.min(5.9, R.h - 1.3), z, 0.95, (k % 2 == 0) and COLOR.white or Color3.fromRGB(70, 70, 66))
			end
		end)
	end)
end

FURNISH.barricade = function(R)
	bothBands(R, function(B)
		B:segments(0, 2.8, 4.0, 16, 3, 8, function(za, zb)
			B:box("WebbingCradle", 0.2, 2.6, 0, 0.8, za + 0.4, za + 0.9, OC.frame, nil, true)
			B:box("WebbingCradle", 0.2, 2.6, 0, 0.8, zb - 0.9, zb - 0.4, OC.frame, nil, true)
			B:cyl("BarricadeWebbing", 1.4, 1.9, za + 0.2, 1.4, 1.9, zb - 0.2, 2.4, Color3.fromRGB(176, 150, 40), true)
		end)
	end)
end

FURNISH.repairlocker = function(R)
	local A, B = R.A, R.B
	A:segments(0, 1.6, 6.2, 12, 2.6, 3, function(za, zb)
		lockerBank(A, 0.05, 1.4, za, zb, math.min(6, R.h - 1.4), OC.red)
	end)
	B:units(0, 2.2, 6.2, 2.6, 1.0, 4, function(za, zb)
		local zc = (za + zb) / 2
		B:box("HoseRack", 0.05, 0.3, 1.0, 5.4, za, zb, OC.red)
		B:cyl("FireHoseCoil", 0.3, 3.2, zc, 1.1, 3.2, zc, 2.0, Color3.fromRGB(200, 190, 160))
	end)
	B:units(0, 2.0, 6.0, 4.0, 1.0, 3, function(za, zb)
		-- breathing apparatus (SCBA) rack
		B:box("SCBARack", 0.05, 1.6, 0, 5.2, za, zb, OC.frame, nil, true)
		local n = math.floor((zb - za) / 0.9)
		for k = 0, n - 1 do
			local z = za + 0.45 + k * 0.9
			B:cyl("SCBABottle", 1.1, 2.6, z, 1.1, 4.6, z, 0.65, COLOR.yellow)
		end
	end)
	B:segments(0, 2.4, 4.0, 14, 3, 8, function(za, zb)
		-- shoring timber rack
		for _, y in ipairs({ 1.0, 2.2, 3.4 }) do
			B:box("ShoringTimber", 0.3, 2.2, y, y + 0.55, za, zb, Color3.fromRGB(170, 130, 80))
		end
		B:box("ShoringRack", 0.05, 2.3, 0, 3.9, za + 0.5, za + 0.8, OC.frame, nil, true)
		B:box("ShoringRack", 0.05, 2.3, 0, 3.9, zb - 0.8, zb - 0.5, OC.frame, nil, true)
	end, 1)
end

FURNISH.control = function(R)
	-- consoles are fitted by furnishControlRooms; add cabinets and a chart desk
	bothBands(R, function(B)
		B:segments(0, 1.8, 6.4, 10, 3, 4, function(za, zb)
			local n = math.max(1, math.floor((zb - za) / 2.0))
			local pitch = (zb - za) / n
			for k = 0, n - 1 do
				local ca = za + k * pitch
				B:box("EquipmentCabinet", 0.05, 1.7, 0, math.min(6.0, R.h - 1.2), ca + 0.03, ca + pitch - 0.03, OC.machine, nil, true)
				B:box("CabinetPanel", 1.7, 1.75, 3.2, 4.6, ca + 0.3, ca + pitch - 0.3, OC.black)
			end
		end, 2)
	end)
end

-- ---------------------------------------------------------------- room types

local OUTFIT_TYPES = {
	{ "READY ROOM", "ready" },
	{ "BERTHING", "berth" },
	{ "BUNKROOM", "jobunk" },
	{ "STATEROOM", "staterooms" },
	{ "CABIN", "cabin" },
	{ "PANTRY", "pantry" },
	{ "HEAD", "head" },
	{ "WARDROOM", "wardroom" },
	{ "MESS", "mess" },
	{ "GALLEY", "galley" },
	{ "BAKE SHOP", "bake" },
	{ "SCULLERY", "scullery" },
	{ "VEGETABLE", "vegprep" },
	{ "SICK BAY", "ward" },
	{ "OPERATING", "operating" },
	{ "TREATMENT", "treatment" },
	{ "DENTAL", "dental" },
	{ "X-RAY", "xray" },
	{ "PHARMACY", "lab" },
	{ "LOUNGE", "lounge" },
	{ "LIBRARY", "library" },
	{ "CHAPEL", "chapel" },
	{ "GYM", "gym" },
	{ "BRIG", "brig" },
	{ "CLASSROOM", "classroom" },
	{ "TV STUDIO", "studio" },
	{ "LAB", "lab" },
	{ "MACHINE SHOP", "machineshop" },
	{ "WELDING", "welding" },
	{ "ELECTRICAL REPAIR", "elecshop" },
	{ "AVIONICS", "elecshop" },
	{ "PARALOFT", "paraloft" },
	{ "LAUNDRY", "laundry" },
	{ "TAILOR", "tailor" },
	{ "SHIP'S STORE", "store" },
	{ "BARBER", "barber" },
	{ "POST OFFICE", "postoffice" },
	{ "OFFICE", "office" },
	{ "LOG ROOM", "office" },
	{ "MAINTENANCE CONTROL", "office" },
	{ "CATAPULT", "catmachinery" },
	{ "ARRESTING GEAR", "arresting" },
	{ "TURBINE GENERATOR", "turbogen" },
	{ "DIESEL", "diesel" },
	{ "SWITCHGEAR", "switchgear" },
	{ "SWITCHBOARD", "switchgear" },
	{ "DISTILLING", "distilling" },
	{ "AIR CONDITIONING", "aircond" },
	{ "FUEL PUMP", "fuelpump" },
	{ "FIRE PUMP", "firepump" },
	{ "REACTOR AUXILIARY", "rxaux" },
	{ "SHAFT ALLEY", "shaft" },
	{ "WEAPONS ELEVATOR", "hoist" },
	{ "BOMB MAGAZINE", "bombmag" },
	{ "MISSILE MAGAZINE", "missilemag" },
	{ "20MM", "ammomag" },
	{ "ARMORY", "armory" },
	{ "BOMB ASSEMBLY", "bombassy" },
	{ "PROVISIONS", "provisions" },
	{ "CHILL", "coldstore" },
	{ "FREEZER", "coldstore" },
	{ "LINEN", "linen" },
	{ "HAZMAT", "hazmat" },
	{ "FLIGHT GEAR", "flightgear" },
	{ "BARRICADE", "barricade" },
	{ "REPAIR LOCKER", "repairlocker" },
}

local function roomType(name, use)
	if CONTROL_ROOMS[name] then
		return "control"
	end
	for _, t in ipairs(OUTFIT_TYPES) do
		if name:find(t[1], 1, true) then
			return t[2]
		end
	end
	if use == "C" then
		return "control"
	end
	return nil
end

-- ---------------------------------------------------------------- room object

local Room = {}
Room.__index = Room

local function cutAll(list, a, b)
	return subtract(list, a, b)
end

local function newRoom(name, r, fold)
	local R = setmetatable({
		name = name,
		use = r.use,
		rec = r,
		s = r.side,
		floor = r.floor,
		ceil = r.ceil,
		h = r.ceil - r.floor,
		z0 = r.z0,
		z1 = r.z1,
		inner = r.inner,
		outer = r.outer,
		cx = (r.inner + r.outer) / 2,
		fold = fold,
	}, Room)

	local freeA = { { r.z0 + 0.1, r.z1 - 0.1 } }
	local freeB = { { r.z0 + 0.1, r.z1 - 0.1 } }
	if r.door == "cross" then
		freeA = cutAll(freeA, r.z0, r.z0 + 4.0)
		freeB = cutAll(freeB, r.z0, r.z0 + 4.0)
	elseif r.door == "passage" and r.doorZ then
		freeA = cutAll(freeA, r.doorZ - 2.9, r.doorZ + 2.9)
	end
	if r.wingDoorZ then
		freeB = cutAll(freeB, r.wingDoorZ - 2.9, r.wingDoorZ + 2.9)
	end

	-- full detail where players spend time, lighter elsewhere
	local busy = { berth = true, jobunk = true, staterooms = true, mess = true, wardroom = true, ready = true, cabin = true, galley = true, control = true, lounge = true }
	local kindForDetail = roomType(name, r.use)
	local detail = CONFIG.build.furnitureDetail ~= false and (busy[kindForDetail] or r.use == "E" or r.use == "Q")
	local squad = { Color3.fromRGB(200, 40, 40), Color3.fromRGB(40, 90, 190), Color3.fromRGB(230, 190, 40), Color3.fromRGB(40, 150, 70), Color3.fromRGB(120, 60, 170), Color3.fromRGB(230, 120, 30) }
	local hash = 0
	for k = 1, #name do
		hash = hash + string.byte(name, k)
	end
	R.squadronColor = squad[hash % #squad + 1]
	local wA = r.inner + 0.03
	local wB = r.outer - 0.4
	R.A = setmetatable({
		s = R.s, w = wA, d = 1, width = (R.cx - AISLE) - wA,
		floor = R.floor, h = R.h, zfree = freeA, fold = fold, room = R, detail = detail,
	}, Band)
	R.B = setmetatable({
		s = R.s, w = wB, d = -1, width = wB - (R.cx + AISLE),
		floor = R.floor, h = R.h, zfree = freeB, fold = fold, room = R, detail = detail,
	}, Band)
	return R
end

-- world box helper for things that sit in the walkway / on the end walls
function Room:wbox(name, xl0, xl1, y0, y1, z0, z1, color, mat, solid)
	local part = block(self.fold, name, self.s * xl0, self.s * xl1, self.floor + y0, self.floor + y1, z0, z1, color, mat or MAT.paint)
	if part and not solid then
		decor(part)
	end
	return track(part)
end

-- display screens on the aft bulkhead over the walkway end
function Room:endScreens(kinds)
	local width = math.min(5, (self.outer - self.inner - 3) / #kinds - 0.4)
	for k, kind in ipairs(kinds) do
		local xl = self.cx + (k - (#kinds + 1) / 2) * (width + 0.4)
		local x = self.s * xl
		local y = math.min(4.6, self.h - 2.0)
		if isFree(x - width / 2, self.floor + y - 1.6, self.z1 - 0.4, x + width / 2, self.floor + y + 1.6, self.z1 - 0.01) then
			wallScreen(self.fold, "Screen", Vector3.new(x, self.floor + y, self.z1 - 0.12), Vector3.new(0, 0, -1), width, 2.8, kind, self.name)
			obstAdd(OUT.ob, { x - width / 2 - 0.2, self.floor + y - 1.6, self.z1 - 0.3, x + width / 2 + 0.2, self.floor + y + 1.6, self.z1 })
			OUT.count = OUT.count + 2
		end
	end
end

-- counter on an end wall (beverage station / snack bar), clear of the walkway
function Room:endCounter(which, length, name)
	local z = (which == "z0") and self.z0 or self.z1
	local dir = (which == "z0") and 1 or -1
	if which == "z0" and self.rec.door == "cross" then
		return
	end
	for _, xl0 in ipairs({ self.outer - 0.6 - length, self.inner + 0.3 }) do
		local xl1 = xl0 + length
		local x0, x1 = self.s * xl0, self.s * xl1
		local za, zb = z, z + dir * 2.4
		if isFree(math.min(x0, x1), self.floor + 0.02, math.min(za, zb), math.max(x0, x1), self.floor + 4.0, math.max(za, zb)) then
			self:wbox(name, xl0, xl1, 0, 3.0, za, za + dir * 2.3, OC.stainless, nil, true)
			self:wbox(name .. "Top", xl0, xl1, 3.0, 3.15, za, za + dir * 2.4, OC.formica, nil, true)
			self:wbox(name .. "Dispensers", xl0 + 0.4, xl1 - 0.4, 3.15, 4.6, za, za + dir * 1.0, OC.stainless)
			return
		end
	end
end

-- altar at the forward end of the walkway (chapel)
function Room:altar()
	local zb = self.z1
	local x0, x1 = self.s * (self.cx - 1.8), self.s * (self.cx + 1.8)
	if isFree(math.min(x0, x1), self.floor + 0.02, zb - 2.4, math.max(x0, x1), self.floor + 3.5, zb - 0.01) then
		self:wbox("Altar", self.cx - 1.8, self.cx + 1.8, 0, 3.0, zb - 2.0, zb - 0.4, OC.wood, nil, true)
		self:wbox("AltarCloth", self.cx - 1.9, self.cx + 1.9, 3.0, 3.1, zb - 2.1, zb - 0.3, OC.white)
		self:wbox("CrossUpright", self.cx - 0.12, self.cx + 0.12, 3.8, 6.6, zb - 0.1, zb - 0.02, OC.brass)
		self:wbox("CrossBar", self.cx - 0.8, self.cx + 0.8, 5.6, 5.84, zb - 0.1, zb - 0.02, OC.brass)
	end
end

-- rug in the walkway of officers' spaces (decor only, flat)
function Room:rug(inset)
	self:wbox("Rug", self.inner + inset + 0.5, self.outer - inset - 0.9, 0, 0.035, self.z0 + 4.5, self.z1 - 0.8, OC.rug, MAT.smooth)
end

-- thin hanger rods from the top of a pipe or duct up to the deckhead, every `step`
local function hangerRods(fold, x, yTop, yCeil, z0, z1, step)
	if yCeil - yTop < 0.05 then
		return
	end
	-- one rod per `step` (at least one), centred in each stretch
	local n = math.max(1, math.floor((z1 - z0) / step))
	for k = 0, n - 1 do
		local z = z0 + (z1 - z0) * (k + 0.5) / n
		track(decor(block(OUT.piping, "PipeHanger", x - 0.04, x + 0.04, yTop - 0.02, yCeil, z - 0.04, z + 0.04, PIPE.tray, MAT.paint)))
	end
end

-- pipe along the room at distance u from a band's wall
function Room:pipeAlong(B, u, y, dia, color)
	local x = B:X(u)
	for _, p in ipairs(freeAlong("z", x - dia / 2, B.floor + y - dia / 2, self.z0 + 0.05, x + dia / 2, B.floor + y + dia / 2, self.z1 - 0.05, 0.1, 1.5)) do
		track(decor(cyl(OUT.piping, "Pipe", Vector3.new(x, B.floor + y, p[1]), Vector3.new(x, B.floor + y, p[2]), dia, color, MAT.paint)))
		-- hung from the deckhead (the pipes used to hover)
		hangerRods(OUT.piping, x, B.floor + y + dia / 2, self.floor + self.h, p[1], p[2], 12)
	end
end

-- ---------------------------------------------------------------- per-room pass

local function roomSafety(R, fold)
	local r = R.rec
	local frames = {}
	if r.door == "passage" and r.doorZ then
		-- inside, on the inboard wall either side of the door
		local F = wallFrame(Vector3.new(R.s * r.inner, R.floor, r.doorZ), Vector3.new(R.s, 0, 0))
		table.insert(frames, { F = F, offsets = { 3.4, -3.4, 4.6, -4.6, 6, -6 } })
	elseif r.door == "cross" then
		local F = wallFrame(Vector3.new(R.s * (r.doorX or R.cx), R.floor, r.z0), Vector3.new(0, 0, 1))
		table.insert(frames, { F = F, offsets = { 3.3, -3.3, 4.6, -4.6, 6, -6 } })
	end
	local warn = warningFor(R.name)
	for _, spot in ipairs(frames) do
		local F = spot.F
		local a = wFind(F, spot.offsets, 0.45, 1.5, 4.9, 0.8)
		if a then
			extinguisher(fold, F, a, R.h)
		end
		local b = wFind(F, spot.offsets, 0.5, R.h - 1.6, R.h - 0.8, 0.7)
		if b then
			battleLantern(fold, F, b, R.h)
		end
		if warn then
			local c = wFind(F, { 4.2, -4.2, 5.6, -5.6, 7, -7, 8.4, -8.4 }, 1.4, 4.9, 6.4, 0.2)
			if c then
				wSign(fold, F, "WarningSign", c, 5.6, 2.6, 1.0, warn[2], SIGN_STYLE[warn[3]])
			end
		end
		if R.name:find("BERTHING") or R.name:find("BUNKROOM") then
			local e = wFind(F, { -3.6, 3.6, -5, 5, -6.4, 6.4 }, 0.7, 4.2, 5.6, 0.7)
			if e then
				eebdLocker(fold, F, e)
			end
		end
	end
	return warn
end

-- warning sign on the passageway side of dangerous spaces
local function doorWarning(R, fold, warn)
	local r = R.rec
	local F, offsets
	if r.door == "passage" and r.doorZ then
		F = wallFrame(Vector3.new(R.s * (PASS_X - 0.5), R.floor, r.doorZ), Vector3.new(-R.s, 0, 0))
		offsets = { 4.4, -4.4, 5.8, -5.8, 7.2, -7.2 }
	elseif r.door == "cross" then
		F = wallFrame(Vector3.new(R.s * (r.doorX or R.cx), R.floor, r.zWall - 0.5), Vector3.new(0, 0, -1))
		offsets = { 4.2, -4.2, 5.6, -5.6 }
	end
	if F then
		local c = wFind(F, offsets, 1.4, 3.6, 5.0, 0.2)
		if c then
			wSign(fold, F, "DoorWarning", c, 4.3, 2.6, 1.0, warn[2], SIGN_STYLE[warn[3]])
		end
	end
end

-- Room splitting: long 72-stud halls become 2-3 smaller rooms. Light joiner
-- partitions across the room with an open doorway in the middle walkway, so
-- every section stays reachable and the room keeps its name and door.
local SPLIT = {
	office = { 2, { "OFFICE", "RECORDS / FILES" } },
	postoffice = { 2, { "POST OFFICE", "MAIL SORTING" } },
	lab = { 2, { "LAB", "INSTRUMENT ROOM" } },
	operating = { 2, { "OPERATING ROOM", "STERILIZATION / SUPPLY" } },
	treatment = { 2, { "TREATMENT", "EXAM ROOMS" } },
	dental = { 2, { "DENTAL CLINIC", "DENTAL SUPPLY" } },
	xray = { 2, { "X-RAY", "FILM / RECORDS" } },
	cabin = { 3, { "STATEROOM", "OFFICE", "DINING / CONFERENCE" } },
	tailor = { 2, { "TAILOR SHOP", "DRY CLEANING" } },
	store = { 2, { "SHIP'S STORE", "STORE ROOM" } },
	barber = { 2, { "BARBER SHOP", "WAITING AREA" } },
	studio = { 2, { "STUDIO", "CONTROL / EDITING" } },
	classroom = { 2, { "CLASSROOM A", "CLASSROOM B" } },
	elecshop = { 2, { "REPAIR BENCHES", "TEST EQUIPMENT" } },
	paraloft = { 2, { "PACKING", "SEWING" } },
	provisions = { 3, { "STOWAGE A", "STOWAGE B", "STOWAGE C" } },
	coldstore = { 2, { "STOWAGE A", "STOWAGE B" } },
	linen = { 2, { "LINEN", "BEDDING" } },
	hazmat = { 2, { "ISSUE", "STOWAGE" } },
	flightgear = { 2, { "FLIGHT GEAR A", "FLIGHT GEAR B" } },
	repairlocker = { 2, { "DC GEAR", "SCBA / SHORING" } },
	welding = { 2, { "WELDING", "PIPE SHOP" } },
	machineshop = { 2, { "MACHINE TOOLS", "BENCH WORK" } },
	library = { 2, { "READING ROOM", "STACKS" } },
}

function Room:split(ctx, kind)
	local spec = SPLIT[kind]
	if not spec or CONFIG.build.roomSplit == false then
		return
	end
	local r, n = self.rec, spec[1]
	local L = self.z1 - self.z0
	local avoid = {}
	if r.door == "passage" and r.doorZ then
		table.insert(avoid, r.doorZ)
	end
	if r.wingDoorZ then
		table.insert(avoid, r.wingDoorZ)
	end
	local D = ctx.deckInfo and ctx.deckInfo[r.deckKey]
	local doorTop = math.min(7.0, self.h - 0.6)
	local fold = self.fold
	for k = 1, n - 1 do
		local zp = self.z0 + L * k / n
		for _, az in ipairs(avoid) do
			if math.abs(zp - az) < 4.5 then
				zp = (zp < az) and (az - 4.5) or (az + 4.5)
			end
		end
		-- keep clear of the ceiling light and the middle of the room
		local zMid = (self.z0 + self.z1) / 2
		if math.abs(zp - zMid) < 3.2 then
			zp = (zp < zMid) and (zMid - 3.2) or (zMid + 3.2)
		end
		-- and clear of the wall-mounted safety gear already placed (signs,
		-- extinguishers): a partition used to cut straight through a warning sign
		for _ = 1, 4 do
			local hit = nil
			for _, part in ipairs(OUT.safety:GetDescendants()) do
				if part:IsA("BasePart") then
					local pos, ext = part.CFrame.Position, part.Size.Magnitude / 2
					local px = self.s * pos.X
					if px > math.min(r.inner, r.outer) - 1 and px < math.max(r.inner, r.outer) + 1
						and pos.Y > self.floor - 1 and pos.Y < self.ceil + 1
						and math.abs(pos.Z - zp) < ext + 0.2 then
						hit = { z = pos.Z, ext = ext }
						break
					end
				end
			end
			if not hit then
				break
			end
			zp = (zp < hit.z) and (hit.z - hit.ext - 0.25) or (hit.z + hit.ext + 0.25)
		end
		-- partition spans wall to wall; the hull side is the liner face
		local xOut = r.outer
		if D and r.inner > LONG_X and r.outer < WING_X - 0.6 then
			xOut = math.max(r.outer, D.outerAt(r.side, zp) - 0.32)
		end
		local s = self.s
		local xa, xb = s * r.inner, s * xOut
		local cx = s * self.cx
		wall(fold, "JoinerPartition", "X", zp, math.min(xa, xb), math.max(xa, xb), self.floor, self.ceil, 0.3, {
			{ a = cx, w = 3.2, y0 = self.floor, y1 = self.floor + doorTop },
		}, COLOR.bulkhead, MAT.paint)
		-- doorway trim
		for _, e in ipairs({ -1, 1 }) do
			local x = cx + e * 1.66 -- 0.02 proud of the opening's jamb faces (flush faces flicker)
			track(decor(block(fold, "DoorwayTrim", x - 0.08, x + 0.08, self.floor, self.floor + doorTop + 0.15, zp - 0.2, zp + 0.2, COLOR.doorFrame, MAT.paint)))
		end
		track(decor(block(fold, "DoorwayTrim", cx - 1.74, cx + 1.74, self.floor + doorTop - 0.02, self.floor + doorTop + 0.15, zp - 0.2, zp + 0.2, COLOR.doorFrame, MAT.paint)))
		-- keep furniture off the partition
		self.A.zfree = subtract(self.A.zfree, zp - 0.75, zp + 0.75)
		self.B.zfree = subtract(self.B.zfree, zp - 0.75, zp + 0.75)
		-- section names over the doorway, both faces
		if CONFIG.build.signs then
			-- beside the doorway at eye level (gallery doorways reach the overhead)
			local yS = 5.2
			local sx = cx + s * 3.6
			track(stencil(fold, "SectionSign", Vector3.new(sx, self.floor + yS, zp - 0.2), Vector3.new(0, 0, -1), 3.4, 0.5, { spec[2][k] }, { background = COLOR.signBlue, textColor = COLOR.white }))
			track(stencil(fold, "SectionSign", Vector3.new(sx, self.floor + yS, zp + 0.2), Vector3.new(0, 0, 1), 3.4, 0.5, { spec[2][k + 1] }, { background = COLOR.signBlue, textColor = COLOR.white }))
		end
		-- the walls are new obstacles for everything placed after them
		obstAdd(OUT.ob, { math.min(xa, xb), self.floor, zp - 0.15, math.max(xa, xb), self.ceil, zp + 0.15, name = "JoinerPartition" })
	end
end

local function outfitRooms(ctx)
	local B = CONFIG.build
	local names = {}
	for name in pairs(ctx.rooms) do
		table.insert(names, name)
	end
	table.sort(names)

	for _, name in ipairs(names) do
		local r = ctx.rooms[name]
		local deckFolder = OUT.furniture:FindFirstChild(r.deckKey)
		if not deckFolder then
			deckFolder = Instance.new("Folder")
			deckFolder.Name = r.deckKey
			deckFolder.Parent = OUT.furniture
		end
		local fold = Instance.new("Folder")
		fold.Name = name
		fold.Parent = deckFolder
		local R = newRoom(name, r, fold)

		-- safety gear first: it claims its wall spots next to the door
		if B.safety then
			local warn = roomSafety(R, OUT.safety)
			local t = warn and warn[3]
			if warn and (t == "red" or t == "rad") then
				doorWarning(R, OUT.safety, warn)
			end
		end

		if B.furniture then
			local kind = roomType(name, r.use)
			R:split(ctx, kind)
			local fn = kind and FURNISH[kind]
			if fn then
				fn(R)
			end
		end

		-- a service pipe and a cable tray along every room
		if B.piping then
			R:pipeAlong(R.B, 0.35, R.h - 1.0, 0.32, PIPE.service)
			R:pipeAlong(R.B, 0.95, R.h - 0.95, 0.28, PIPE.chilled)
			-- ventilation duct down the middle of band A with diffusers
			if R.h >= 8.5 and R.A.width > 4 then
				local u = R.A.width * 0.55
				local x0, x1 = R.A:X(u - 0.65), R.A:X(u + 0.65)
				local y0 = R.floor + R.h - 1.75
				for _, p in ipairs(freeAlong("z", math.min(x0, x1), y0, R.z0 + 0.6, math.max(x0, x1), y0 + 0.7, R.z1 - 0.6, 0.15, 3)) do
					track(decor(block(OUT.piping, "VentDuct", x0, x1, y0, y0 + 0.7, p[1], p[2], Color3.fromRGB(206, 208, 204), MAT.paint)))
					hangerRods(OUT.piping, (x0 + x1) / 2, y0 + 0.7, R.floor + R.h, p[1], p[2], 12)
					for z = p[1] + 4, p[2] - 2, 18 do
						track(decor(block(OUT.piping, "Diffuser", R.A:X(u - 0.45), R.A:X(u + 0.45), y0 - 0.06, y0, z - 0.45, z + 0.45, OC.black, MAT.paint)))
					end
				end
			end
			local x0, x1 = R.A:X(0.05), R.A:X(0.95)
			local y0 = R.floor + R.h - 1.2
			for _, p in ipairs(freeAlong("z", math.min(x0, x1), y0, R.z0 + 0.05, math.max(x0, x1), y0 + 0.42, R.z1 - 0.05, 0.1, 1.5)) do
				track(decor(block(OUT.piping, "CableTray", x0, x1, y0, y0 + 0.08, p[1], p[2], PIPE.tray, MAT.paint)))
				track(decor(block(OUT.piping, "Cables", R.A:X(0.15), R.A:X(0.85), y0 + 0.08, y0 + 0.3, p[1], p[2], PIPE.cable, MAT.paint)))
			end
		end
	end
end

-- ---------------------------------------------------------------- passageways

local function runZ(fold, name, x, y, z0, z1, dia, color)
	for _, p in ipairs(freeAlong("z", x - dia / 2, y - dia / 2, z0, x + dia / 2, y + dia / 2, z1, 0.1, 1.2)) do
		track(decor(cyl(fold, name, Vector3.new(x, y, p[1]), Vector3.new(x, y, p[2]), dia, color, MAT.paint)))
	end
end

local function runX(fold, name, y, z, x0, x1, dia, color, ceil)
	for _, p in ipairs(freeAlong("x", x0, y - dia / 2, z - dia / 2, x1, y + dia / 2, z + dia / 2, 0.1, 1.2)) do
		track(decor(cyl(fold, name, Vector3.new(p[1], y, z), Vector3.new(p[2], y, z), dia, color, MAT.paint)))
		if ceil and ceil - (y + dia / 2) > 0.05 then
			local n = math.max(1, math.floor((p[2] - p[1]) / 12))
			for k = 0, n - 1 do
				local x = p[1] + (p[2] - p[1]) * (k + 0.5) / n
				track(decor(block(fold, "PipeHanger", x - 0.04, x + 0.04, y + dia / 2 - 0.02, ceil, z - 0.04, z + 0.04, PIPE.tray, MAT.paint)))
			end
		end
	end
end

-- cable tray (tray + bundle) along z between x0..x1 (inner part x0 side) or along x
local function trayZ(fold, xa, xb, y, z0, z1)
	local x0, x1 = math.min(xa, xb), math.max(xa, xb)
	for _, p in ipairs(freeAlong("z", x0, y, z0, x1, y + 0.32, z1, 0.1, 1.2)) do
		track(decor(block(fold, "CableTray", x0, x1, y, y + 0.08, p[1], p[2], PIPE.tray, MAT.paint)))
		track(decor(block(fold, "Cables", x0 + 0.1, x1 - 0.1, y + 0.08, y + 0.3, p[1], p[2], PIPE.cable, MAT.paint)))
	end
end

local function trayX(fold, za, zb, y, x0, x1)
	local z0, z1 = math.min(za, zb), math.max(za, zb)
	if x1 < x0 then
		x0, x1 = x1, x0
	end
	for _, p in ipairs(freeAlong("x", x0, y, z0, x1, y + 0.32, z1, 0.1, 1.2)) do
		track(decor(block(fold, "CableTray", p[1], p[2], y, y + 0.08, z0, z1, PIPE.tray, MAT.paint)))
		track(decor(block(fold, "Cables", p[1], p[2], y + 0.08, y + 0.3, z0 + 0.1, z1 - 0.1, PIPE.cable, MAT.paint)))
	end
end

local function outfitPassages(ctx)
	local B = CONFIG.build
	for _, D in pairs(ctx.deckInfo or {}) do
		local floor, ceil = D.floorTop, D.ceil
		local h = ceil - floor
		local first, last = STATIONS[1], STATIONS[#STATIONS]
		local yPipe = ceil - 1.0 -- pipe centres: below the beams, above the door heads
		local yTray = ceil - 1.2

		-- alarm beacons at every passage crossing (dark until General Quarters)
		if B.lightDetail ~= false then
			for _, bay in ipairs(D.bays) do
				local z = bay.zs + (CROSS_FWD + CROSS_AFT) / 2
				for _, x in ipairs({ PASS_X + 2.2, -(PASS_X + 2.2) }) do
					if isFree(x - 0.4, ceil - 1.0, z - 0.4, x + 0.4, ceil - 0.01, z + 0.4) then
						track(decor(block(OUT.safety, "BeaconBase", x - 0.3, x + 0.3, ceil - 0.2, ceil, z - 0.3, z + 0.3, COLOR.dark, MAT.paint)))
						local dome = cyl(OUT.safety, "AlarmBeacon", Vector3.new(x, ceil - 0.75, z), Vector3.new(x, ceil - 0.2, z), 0.5, Color3.fromRGB(120, 20, 20), MAT.lens)
						decor(dome)
						local light = Instance.new("PointLight")
						light.Range = 14
						light.Brightness = 3
						light.Color = Color3.fromRGB(255, 40, 30)
						light.Enabled = false
						light.Shadows = false
						light.Parent = dome
						CollectionService:AddTag(dome, "CarrierBeacon")
						track(dome)
					end
				end
			end
		end

		if B.piping then
			local P = OUT.piping
			-- centreline passageway: firemain and potable water to port, cables
			-- and chilled water to starboard
			local xw = PASS_X - 0.5
			runZ(P, "Firemain", -(xw - 0.32), yPipe, first + 0.8, last - 0.8, 0.42, PIPE.firemain)
			runZ(P, "PotableWater", -(xw - 0.85), yPipe + 0.05, first + 0.8, last - 0.8, 0.28, PIPE.potable)
			trayZ(P, xw - 0.05, xw - 1.0, yTray, first + 0.8, last - 0.8)
			runZ(P, "ChilledWater", xw - 1.35, yPipe + 0.05, first + 0.8, last - 0.8, 0.3, PIPE.chilled)
			-- supply air duct between the light line and the starboard girder
			if h >= 8.5 then
				local dy0 = ceil - 1.7
				for _, p in ipairs(freeAlong("z", 0.55, dy0, first + 0.8, 1.95, dy0 + 0.75, last - 0.8, 0.15, 3)) do
					track(decor(block(P, "VentDuct", 0.6, 1.9, dy0, dy0 + 0.75, p[1], p[2], Color3.fromRGB(206, 208, 204), MAT.paint)))
					for _, hx in ipairs({ 1.25 }) do
						local n = math.max(1, math.floor((p[2] - p[1]) / 12))
						for k = 0, n - 1 do
							local hz = p[1] + (p[2] - p[1]) * (k + 0.5) / n
							track(decor(block(P, "PipeHanger", hx - 0.04, hx + 0.04, dy0 + 0.73, ceil, hz - 0.04, hz + 0.04, PIPE.tray, MAT.paint)))
						end
					end
				end
			end
			-- a second cable run hung under the port girder
			trayZ(P, -2.75, -2.05, ceil - 1.35, first + 0.8, last - 0.8)

			for _, bay in ipairs(D.bays) do
				local zs, zn = bay.zs, bay.zn
				for _, s in ipairs(SIDES) do
					local side = bay.sides[s]
					if side then
						-- cross passage: tray along the aft wall, air line along the forward wall
						local xOut = D.outerAt(s, zs + CROSS_AFT) - 0.5
						local xa, xb = s * (PASS_X + 0.6), s * xOut
						trayX(P, zs + CROSS_AFT - 1.0, zs + CROSS_AFT - 0.05, yTray, math.min(xa, xb), math.max(xa, xb))
						runX(P, "AirLine", yPipe, zs + CROSS_FWD + 0.35, math.min(xa, xb), math.max(xa, xb), 0.3, PIPE.air, ceil)
						-- wing passage: firemain and tray on the wing bulkhead
						if side.wing then
							runZ(P, "Firemain", s * (WING_X + 0.5 + 0.32), yPipe, zs + CROSS_AFT + 0.1, zn - 0.8, 0.42, PIPE.firemain)
							trayZ(P, s * (WING_X + 0.55), s * (WING_X + 1.5), yTray - 0.1, zs + CROSS_AFT + 0.1, zn - 0.8)
						end
					end
				end
			end
		end
		-- safety stations along the centreline passageway, one set per bay
		if B.safety then
			for i, bay in ipairs(D.bays) do
				local zs = bay.zs
				-- fire station on the port bulkhead
				local Fp = wallFrame(Vector3.new(-(PASS_X - 0.5), floor, zs), Vector3.new(1, 0, 0))
				local offsets = {}
				for k = 0, 14 do
					table.insert(offsets, 10 + k * 1.5)
				end
				local a = wFind(Fp, offsets, 1.8, 0.02, h - 1.3, 1.15)
				if a then
					fireStation(OUT.safety, Fp, a, h, string.format("%s-%d-2", D.label, frameAt(zs + a)))
				end
				-- extinguisher, phone, EEBD and battle lantern on the starboard bulkhead
				local Fs = wallFrame(Vector3.new(PASS_X - 0.5, floor, zs), Vector3.new(-1, 0, 0))
				local function along(base)
					local list = {}
					for k = 0, 20 do
						table.insert(list, -(base + k * 1.25)) -- along t (= -z for this wall)
					end
					return list
				end
				local e = wFind(Fs, along(10), 0.45, 1.5, 4.9, 0.8)
				if e then
					extinguisher(OUT.safety, Fs, e, h)
				end
				local ph = wFind(Fs, along(24), 0.8, 3.8, 5.8, 0.6)
				if ph then
					phoneStation(OUT.safety, Fs, ph, (i % 2 == 0) and "2JZ" or "1JV")
				end
				local eb = wFind(Fs, along(40), 0.8, 4.2, 5.6, 0.7)
				if eb then
					eebdLocker(OUT.safety, Fs, eb)
				end
				-- plan-of-the-day notice screen (live, blank until fed)
				if CONFIG.build.liveScreens ~= false then
					local nb = wFind(Fs, along(52), 1.4, 3.7, 5.9, 0.4)
					if nb then
						wbox(OUT.safety, Fs, "NoticeBezel", nb - 1.35, nb + 1.35, 3.85, 5.75, 0, 0.12, COLOR.consoleDark)
						local plate, gui = panel(OUT.safety, "NoticeScreen", wPoint(Fs, nb, 4.8, 0.17), Fs.n, UP, 2.5, 1.7, { background = COLOR.screen, lit = true, pixelsPerStud = 80 })
						screenSlot(plate, gui, "notice", "PLAN OF THE DAY")
						track(plate)
					end
				end
				local bl = wFind(Fp, { 34, 36, 38, 40, 42, 46, 50 }, 0.5, h - 1.6, h - 0.8, 0.7)
				if bl then
					battleLantern(OUT.safety, Fp, bl, h)
				end
			end
		end

	end
end

-- ---------------------------------------------------------------- overhead beams
-- A T-section deck beam at every frame (3.5 studs = 4 ft), 0.7 deep (about
-- 0.8 ft), across the whole deck: through the bulkheads, broken only where
-- a light, a ladder opening or a door head is in the way.

local BEAM_DEPTH = 0.7
local GIRDER_DEPTH = 0.85
local BEAM_COLOR = Color3.fromRGB(176, 181, 178) -- a shade darker than the overhead

-- compartment edges across the deck: a light only removes the beam inside
-- its own compartment, so it hangs between two beams like a real fixture
local BEAM_BAYS = { -60, -WING_X, -LONG_X, -PASS_X, PASS_X, LONG_X, WING_X, 60 }

local function isLamp(b)
	return b.name ~= nil and b.name:find("Light") ~= nil
end

local function tBeamX(fold, x0, x1, y0, ceil, z)
	-- T-section: web up to the deck, flange along the bottom edge
	-- ends kept 0.02 short so they never sit flush with a bulkhead face (flicker)
	track(decor(block(fold, "DeckBeam", x0 + 0.02, x1 - 0.02, y0 + 0.1, ceil, z - 0.09, z + 0.09, BEAM_COLOR, MAT.paint)))
	track(decor(block(fold, "DeckBeamFlange", x0 + 0.02, x1 - 0.02, y0, y0 + 0.1, z - 0.3, z + 0.3, BEAM_COLOR, MAT.paint)))
end

local function bracket(fold, x, s, yTop, z)
	-- triangular knee where the beam lands on the side shell
	local yAxis = -UP
	local zAxis = Vector3.new(s, 0, 0)
	local part = make(fold, "WedgePart", {
		Name = "BeamBracket",
		Size = Vector3.new(0.14, 0.75, 0.75),
		CFrame = CFrame.fromMatrix(Vector3.new(x - s * 0.375, yTop - 0.375, z), yAxis:Cross(zAxis), yAxis, zAxis),
		Color = BEAM_COLOR,
		Material = MAT.paint,
	})
	track(decor(part))
end

local function outfitOverhead(ctx)
	local fold = OUT.overhead
	for _, D in pairs(ctx.deckInfo or {}) do
		local ceil = D.ceil
		local first, last = STATIONS[1], STATIONS[#STATIONS]
		local deckFolder = Instance.new("Folder")
		deckFolder.Name = D.key
		deckFolder.Parent = fold
		local y0 = ceil - BEAM_DEPTH

		-- fore-and-aft girders first: along both sides of the centreline
		-- passageway and down every room at its quarter points
		local function girder(x, z0, z1)
			for _, p in ipairs(freeAlong("z", x - 0.25, ceil - GIRDER_DEPTH, z0, x + 0.25, ceil - 0.01, z1, 0.15, 2)) do
				track(decor(block(deckFolder, "Girder", x - 0.12, x + 0.12, ceil - GIRDER_DEPTH + 0.12, ceil, p[1], p[2], BEAM_COLOR, MAT.paint)))
				track(decor(block(deckFolder, "GirderFlange", x - 0.32, x + 0.32, ceil - GIRDER_DEPTH, ceil - GIRDER_DEPTH + 0.12, p[1], p[2], BEAM_COLOR, MAT.paint)))
			end
		end
		for _, s in ipairs(SIDES) do
			girder(s * 2.4, first + 0.8, last - 0.8)
		end
		for _, r in pairs(ctx.rooms) do
			if r.deckKey == D.key then
				local w = r.outer - r.inner
				for _, f in ipairs({ 0.25, 0.75 }) do
					girder(r.side * (r.inner + w * f), r.z0 + 0.1, r.z1 - 0.1)
				end
			end
		end

		-- transverse T-beams at every frame
		local k0 = math.ceil((first + 452.5) / 3.5)
		local k1 = math.floor((last + 452.5) / 3.5)
		for k = k0, k1 do
			local z = -452.5 + k * 3.5
			local skip = false
			for _, zs in ipairs(STATIONS) do
				if math.abs(z - zs) < 1.1 or math.abs(z - (zs + ROOM_FWD - 0.5)) < 0.75 then
					skip = true
				end
			end
			if not skip then
				local xs = {}
				for _, s in ipairs(SIDES) do
					local x = D.outerAt(s, z) - 0.35
					if D.topAt(s, z) < ceil - 0.05 then
						x = math.min(x, WING_X - 0.5)
					end
					xs[s] = x
				end
				if xs[-1] > 3 and xs[1] > 3 then
					local x0, x1 = -xs[-1], xs[1]
					local pieces = { { x0, x1 } }
					for _, h in ipairs(obstQuery(OUT.ob, x0, y0, z - 0.32, x1, ceil - 0.01, z + 0.32)) do
						if isLamp(h) then
							local cx = (h[1] + h[4]) / 2
							for b = 1, #BEAM_BAYS - 1 do
								if cx >= BEAM_BAYS[b] and cx < BEAM_BAYS[b + 1] then
									pieces = subtract(pieces, BEAM_BAYS[b] + 0.5, BEAM_BAYS[b + 1] - 0.5)
								end
							end
						elseif not (h.name == "Girder" or h.name == "GirderFlange") then
							pieces = subtract(pieces, h[1] - 0.12, h[4] + 0.12)
						end
					end
					for _, p in ipairs(pieces) do
						if p[2] - p[1] >= 1.2 then
							tBeamX(deckFolder, p[1], p[2], y0, ceil, z)
							-- knee brackets where the beam meets the ship's side
							if math.abs(p[1] - x0) < 0.01 then
								bracket(deckFolder, x0, -1, y0, z)
							end
							if math.abs(p[2] - x1) < 0.01 then
								bracket(deckFolder, x1, 1, y0, z)
							end
						end
					end
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- island detail
-- Window frames and wipers on every island pane, rubber mats at the consoles,
-- cable trays over the console rows.

local function outfitIsland(ctx)
	local island = ctx.folders.Island
	if not island then
		return
	end
	local fold = Instance.new("Folder")
	fold.Name = "Island"
	fold.Parent = OUT.root

	local all = island:GetDescendants()
	-- island centre (for "which side of the glass is outside")
	local cx, cz, n = 0, 0, 0
	for _, p in ipairs(all) do
		if p:IsA("BasePart") then
			cx, cz, n = cx + p.CFrame.Position.X, cz + p.CFrame.Position.Z, n + 1
		end
	end
	local centre = Vector3.new(cx / math.max(n, 1), 0, cz / math.max(n, 1))

	local wiperColor = COLOR.dark
	for _, glass in ipairs(all) do
		if glass:IsA("BasePart") and glass.Material == Enum.Material.Glass and math.max(glass.Size.X, glass.Size.Z) > 3 then
			local cf, size = glass.CFrame, glass.Size
			local w, h, t = size.X, size.Y, size.Z
			if size.Z > size.X then
				-- pane runs along its local Z: turn the frame so X is along the pane
				cf = cf * CFrame.Angles(0, math.rad(90), 0)
				w, t = size.Z, size.X
			end
			local out = cf.LookVector * -1 -- local +Z
			local flat = Vector3.new(glass.CFrame.Position.X - centre.X, 0, glass.CFrame.Position.Z - centre.Z)
			local sgn = (out:Dot(flat) >= 0) and 1 or -1
			-- inside: a sill ledge along the bottom and a header strip along the top
			for _, e in ipairs({ { "WindowSill", -h / 2 - 0.12, 0.6 }, { "WindowHeader", h / 2 + 0.1, 0.35 } }) do
				local part = make(fold, "Part", {
					Name = e[1],
					Size = Vector3.new(w, 0.22, e[3]),
					CFrame = cf * CFrame.new(0, e[2], -sgn * (t / 2 + e[3] / 2)),
					Color = COLOR.consoleDark,
					Material = MAT.paint,
				})
				track(decor(part))
			end
			-- outside: one wiper per ~5 studs of glass, parked at a slant
			local count = math.max(1, math.floor(w / 5))
			for k = 1, count do
				local x = -w / 2 + (k - 0.5) * w / count
				local len = math.min(h * 0.55, 2.4)
				local a0 = cf * Vector3.new(x, -h / 2 + 0.25, sgn * (t / 2 + 0.06))
				local a1 = cf * Vector3.new(x - len * 0.42, -h / 2 + 0.25 + len * 0.9, sgn * (t / 2 + 0.06))
				track(decor(beam(fold, "WindowWiper", a0, a1, 0.08, 0.08, wiperColor)))
				track(decor(cyl(fold, "WiperHub", a0 - (cf.LookVector * -sgn) * 0.0, a0 + (cf.LookVector * -1) * (sgn * 0.12), 0.22, wiperColor, MAT.paint)))
			end
		end
	end

	-- console mats and overhead trays, grouped by station
	local groups = {}
	for _, model in ipairs(all) do
		if model:IsA("Model") and model:GetAttribute("Station") and model:FindFirstChild("Pedestal") then
			local ped = model:FindFirstChild("Pedestal")
			local frame = ped.CFrame * CFrame.new(0, -1.3, 0.9)
			local w = ped.Size.X
			track(decor(make(fold, "Part", {
				Name = "ConsoleMat",
				Size = Vector3.new(w + 0.4, 0.06, 2.6),
				CFrame = frame * CFrame.new(0, 0.03, 1.25),
				Color = OC.mat,
				Material = MAT.smooth,
			})))
			local key = model:GetAttribute("Station") .. "@" .. math.floor(frame.Position.Y + 0.5)
			groups[key] = groups[key] or { floor = frame.Position.Y, pts = {}, right = frame.RightVector }
			table.insert(groups[key].pts, { frame = frame, w = w })
		end
	end
	for _, g in pairs(groups) do
		-- ceiling: lowest big plate above the row
		local p0 = g.pts[1].frame.Position
		local ceil = g.floor + 20
		for _, part in ipairs(all) do
			if part:IsA("BasePart") and (part.Size.X > 6 or part.Size.Z > 6) and part.Size.Y < 3 then
				local b = partBox(part)
				if b[2] > g.floor + 6 and b[2] < ceil and b[1] < p0.X and b[4] > p0.X and b[3] < p0.Z and b[6] > p0.Z then
					ceil = b[2]
				end
			end
		end
		if ceil < g.floor + 12 then
			local alongX = math.abs(g.right.X) > 0.7
			local lo, hi = math.huge, -math.huge
			for _, pt in ipairs(g.pts) do
				local c = pt.frame * CFrame.new(0, 0, -1.2) -- over the screens
				local v = alongX and c.Position.X or c.Position.Z
				lo, hi = math.min(lo, v - pt.w / 2 - 0.5), math.max(hi, v + pt.w / 2 + 0.5)
			end
			local c = (g.pts[1].frame * CFrame.new(0, 0, -1.2)).Position
			local y = ceil - 0.75
			if alongX then
				trayX(fold, c.Z - 0.45, c.Z + 0.45, y, lo, hi)
			else
				trayZ(fold, c.X - 0.45, c.X + 0.45, y, lo, hi)
			end
		end
	end
end

-- ---------------------------------------------------------------- island spaces
-- Packs the 06 radar room, 08 flag bridge, 09 navigation bridge and Pri-Fly
-- with the gear real ones have, plus the small clutter that makes a room
-- look used. Every item is only placed where it fits (doors, ladders,
-- consoles and walkways are all in the obstacle index).

local function outfitIslandSpaces(ctx)
	local island = ctx.folders.Island
	if not island then
		return
	end
	local fold = Instance.new("Folder")
	fold.Name = "IslandSpaces"
	fold.Parent = OUT.root
	local base = Y.flight
	local function levelY(k)
		return base + (k - 1) * 10
	end
	local CEIL = 9 -- island deck heights

	local function B(name, x0, x1, y0, y1, z0, z1, color, mat, solid)
		local part = block(fold, name, x0, x1, y0, y1, z0, z1, color, mat or MAT.paint)
		if not solid then
			decor(part)
		end
		return track(part)
	end
	local function C(name, a, b, d, color, mat, solid)
		local part = cyl(fold, name, a, b, d, color, mat or MAT.paint)
		if not solid then
			decor(part)
		end
		return track(part)
	end
	local function free(x0, x1, y0, y1, z0, z1)
		return isFree(x0, y0, z0, x1, y1, z1)
	end
	-- live screen on a small housing (blank until CarrierScreens fills it)
	local function liveScreen(name, pos, normal, w, h, kind, title)
		local plate, gui = panel(fold, name, pos, normal, UP, w, h, { background = COLOR.screen, lit = true, pixelsPerStud = 100 })
		screenSlot(plate, gui, kind, title)
		track(plate)
		return plate
	end
	-- first spot in a list where the envelope is free; returns the spot
	local function firstFree(spots, hx, hz, y0, y1)
		for _, sp in ipairs(spots) do
			if free(sp[1] - hx, sp[1] + hx, y0, y1, sp[2] - hz, sp[2] + hz) then
				return sp
			end
		end
		return nil
	end

	local function chartTable(x, z, y)
		B("ChartTableDrawers", x - 2.0, x + 2.0, y, y + 2.9, z - 1.3, z + 1.3, OC.woodDark, nil, true)
		B("ChartTableTop", x - 2.1, x + 2.1, y + 2.9, y + 3.1, z - 1.4, z + 1.4, OC.wood, nil, true)
		B("Chart", x - 1.8, x + 1.8, y + 3.1, y + 3.12, z - 1.1, z + 1.1, Color3.fromRGB(226, 222, 196))
		B("ParallelRule", x - 1.0, x + 0.6, y + 3.12, y + 3.16, z - 0.3, z - 0.15, OC.black)
		B("Dividers", x + 0.8, x + 0.9, y + 3.12, y + 3.2, z + 0.2, z + 0.8, OC.brass)
		for k = 0, 2 do
			B("DrawerPull", x - 1.2, x + 1.2, y + 0.7 + k * 0.8, y + 0.8 + k * 0.8, z + 1.3, z + 1.36, OC.brass)
		end
		-- hooded chart light on an arm from the back edge
		B("ChartLightArm", x - 0.1, x + 0.1, y + 3.1, y + 5.4, z - 1.4, z - 1.2, OC.black)
		B("ChartLightHood", x - 1.0, x + 1.0, y + 5.2, y + 5.5, z - 1.3, z - 0.1, OC.black)
		B("ChartLightLens", x - 0.9, x + 0.9, y + 5.15, y + 5.2, z - 1.2, z - 0.2, Color3.fromRGB(255, 80, 60), MAT.neon)
	end

	local function radarStand(x, z, y, kind, title)
		B("RepeaterPedestal", x - 0.7, x + 0.7, y, y + 3.4, z - 0.7, z + 0.7, OC.machineDark, nil, true)
		B("RepeaterHead", x - 1.1, x + 1.1, y + 3.4, y + 5.0, z - 0.8, z + 0.6, OC.machineDark, nil, true)
		B("RepeaterHood", x - 1.2, x + 1.2, y + 4.95, y + 5.15, z + 0.2, z + 1.2, OC.black)
		liveScreen("RepeaterScreen", Vector3.new(x, y + 4.2, z + 0.62), Vector3.new(0, 0, 1), 1.8, 1.4, kind, title)
	end

	local function pelorusStand(x, z, y)
		C("PelorusStand", Vector3.new(x, y, z), Vector3.new(x, y + 3.2, z), 0.9, OC.machineDark, nil, true)
		C("PelorusBowl", Vector3.new(x, y + 3.2, z), Vector3.new(x, y + 3.65, z), 1.9, OC.brass)
		C("PelorusCard", Vector3.new(x, y + 3.65, z), Vector3.new(x, y + 3.7, z), 1.6, OC.white, MAT.smooth)
		B("PelorusVane", x - 0.04, x + 0.04, y + 3.7, y + 4.2, z - 0.8, z + 0.8, OC.black)
	end

	local function telegraph(x, z, y)
		C("TelegraphPedestal", Vector3.new(x, y, z), Vector3.new(x, y + 3.0, z), 0.8, OC.machineDark, nil, true)
		C("TelegraphDrum", Vector3.new(x - 0.35, y + 3.6, z), Vector3.new(x + 0.35, y + 3.6, z), 1.6, OC.brass)
		C("TelegraphFace", Vector3.new(x - 0.4, y + 3.6, z), Vector3.new(x - 0.36, y + 3.6, z), 1.3, OC.white, MAT.smooth)
		B("TelegraphHandle", x - 0.55, x - 0.45, y + 3.6, y + 4.6, z - 0.06, z + 0.06, OC.black)
		B("TelegraphHandle", x + 0.45, x + 0.55, y + 3.6, y + 4.6, z - 0.06, z + 0.06, OC.black)
	end

	-- phone talker station on a wall: phone box, headset hook, cord, plate
	local function talkerStation(F, a, circuit)
		wbox(fold, F, "TalkerBox", a - 0.4, a + 0.4, 4.0, 5.0, 0, 0.35, COLOR.hazeDark)
		wbox(fold, F, "TalkerHeadset", a - 0.35, a + 0.35, 3.3, 3.8, 0.1, 0.45, OC.black)
		wbox(fold, F, "TalkerHook", a - 0.05, a + 0.05, 3.7, 3.9, 0, 0.5, OC.frame)
		wbox(fold, F, "TalkerCord", a + 0.25, a + 0.32, 2.2, 4.0, 0.2, 0.27, OC.black)
		wSign(fold, F, "TalkerPlate", a, 4.75, 0.7, 0.3, { circuit }, { background = COLOR.black, textColor = COLOR.yellow }, 0.35)
	end

	-- shelf of binders on a wall
	local function binderShelf(F, a, w, y)
		wbox(fold, F, "BinderShelf", a - w / 2, a + w / 2, y, y + 0.12, 0, 1.0, OC.frame)
		local n = math.floor(w / 0.45)
		for k = 0, n - 1 do
			local c = OC.goods[(k * 7) % #OC.goods + 1]
			local x0 = a - w / 2 + 0.1 + k * 0.45
			wbox(fold, F, "Binder", x0, x0 + 0.36, y + 0.12, y + 1.1 - (k % 3) * 0.08, 0.1, 0.9, c)
		end
	end

	-- monitor hung from the overhead on a drop pole
	local function hungMonitor(x, z, y, normal, kind, title)
		local ceil = y + CEIL
		C("MonitorDrop", Vector3.new(x, ceil, z), Vector3.new(x, ceil - 1.6, z), 0.18, OC.black)
		B("HungMonitor", x - 1.4, x + 1.4, ceil - 3.4, ceil - 1.6, z - 0.15, z + 0.15, OC.black)
		liveScreen("HungMonitorScreen", Vector3.new(x, ceil - 2.5, z) + normal * 0.21, normal, 2.5, 1.55, kind, title)
	end

	-- the aft bulkhead face of a bridge level (sideRooms start at z 126)
	local function wallFace(y)
		-- find the lowest z face of a wall part spanning the middle at z 124..128
		local best = nil
		for _, p in ipairs(island:GetChildren()) do
			if p:IsA("BasePart") and p.Name:find("Wall") then
				local b = partBox(p)
				if b[2] <= y + 1 and b[5] >= y + 6 and b[1] < 76 and b[4] > 70 and b[3] > 123 and b[3] < 128 then
					best = math.min(best or b[3], b[3])
				end
			end
		end
		return best or 125.75
	end

	-- --- 09 navigation bridge ------------------------------------------------
	local y4 = levelY(4)
	local sp = firstFree({ { 70, 106 }, { 70, 110 }, { 70, 114 }, { 68.5, 118 } }, 2.3, 1.6, y4 + 0.02, y4 + 5.6)
	if sp then
		chartTable(sp[1], sp[2], y4)
	end
	sp = firstFree({ { 77, 108 }, { 77, 112 }, { 80, 110 } }, 1.3, 1.3, y4 + 0.02, y4 + 5.2)
	if sp then
		radarStand(sp[1], sp[2], y4, "radar", "SPS-67 REPEATER")
	end
	-- gyro repeaters (peloruses) stand inside the bridge clear of the wing doors
	for _, spot in ipairs({ { 66.8, 104.5 }, { 83.0, 104.5 } }) do
		local p2 = firstFree({ spot, { spot[1], spot[2] + 2.5 } }, 1.1, 1.1, y4 + 0.02, y4 + 4.3)
		if p2 then
			pelorusStand(p2[1], p2[2], y4)
		end
	end
	sp = firstFree({ { 86.8, 102.5 }, { 86.8, 104.5 } }, 1.0, 1.0, y4 + 0.02, y4 + 4.7)
	if sp then
		telegraph(sp[1], sp[2], y4)
	end
	-- phone talkers and binders on the aft bulkhead
	local zf = wallFace(y4)
	local Fa = wallFrame(Vector3.new(77, y4, zf), Vector3.new(0, 0, -1))
	for _, entry in ipairs({ { 9, "1JV MANEUVERING" }, { 6.6, "JA CAPTAIN" }, { -6.5, "1JS SONAR / NAV" } }) do
		local a = wFind(Fa, { entry[1], entry[1] + 1.5, entry[1] - 1.5 }, 0.6, 2.1, 5.8, 0.6)
		if a then
			talkerStation(Fa, a, entry[2])
		end
	end
	local a = wFind(Fa, { -9, -8, -10.5 }, 1.8, 5.8, 7.1, 1.1)
	if a then
		binderShelf(Fa, a, 3.4, 6.0)
	end
	-- QMOW desk dressing
	if not free(84.5, 88.4, y4 + 3.0, y4 + 3.1, 107, 115) then
		B("DeckLog", 85.2, 86.8, y4 + 3.0, y4 + 3.25, 109, 111.2, Color3.fromRGB(30, 50, 100))
		B("BellBook", 86.9, 88.1, y4 + 3.0, y4 + 3.2, 112, 113.6, Color3.fromRGB(110, 30, 30))
		C("DeskLampStem", Vector3.new(87.7, y4 + 3.0, 108.2), Vector3.new(87.7, y4 + 4.3, 108.2), 0.12, OC.black)
		B("DeskLampHead", 87.0, 88.0, y4 + 4.2, y4 + 4.5, 107.8, 108.6, Color3.fromRGB(200, 50, 40))
		B("Barometer", 88.3, 88.45, y4 + 4.6, y4 + 5.6, 113.6, 114.6, OC.brass)
	end
	-- overhead monitors facing the conning area
	for _, m in ipairs({ { 71.5, 101.5, "wind", "WIND / RECOVERY" }, { 82.5, 101.5, "chart", "NAV TRACK" } }) do
		if free(m[1] - 1.5, m[1] + 1.5, y4 + CEIL - 3.5, y4 + CEIL - 0.02, m[2] - 0.3, m[2] + 0.3) then
			hungMonitor(m[1], m[2], y4, Vector3.new(0, 0, 1), m[3], m[4])
		end
	end

	-- --- 08 flag bridge --------------------------------------------------------
	local y3 = levelY(3)
	-- staff workstations: a second row facing forward, behind the plot table
	local staffKinds = { "status", "comms", "radar", "board" }
	for i, x in ipairs({ 69.6, 73.8, 78, 82.2 }) do
		for _, zc in ipairs({ 118.8 }) do
			if free(x - 1.9, x + 1.9, y3 + 0.02, y3 + 5.2, zc - 2.6, zc + 1.8) then
				console(ctx, fold, { name = "FlagStaffConsole", station = "FLAG BRIDGE", kind = staffKinds[i], title = "FLAG STAFF " .. i, pos = Vector3.new(x, y3, zc), facing = Vector3.new(0, 0, -1), chair = true })
				obstAdd(OUT.ob, { x - 1.9, y3, zc - 2.6, x + 1.9, y3 + 5.2, zc + 1.8, name = "FlagStaffConsole" })
				break
			end
		end
	end
	-- admiral's desk forward to port
	sp = firstFree({ { 68.5, 100.5 }, { 68.5, 103 } }, 2.0, 1.4, y3 + 0.02, y3 + 4)
	if sp then
		local x, z = sp[1], sp[2]
		B("AdmiralDesk", x - 1.8, x + 1.8, y3, y3 + 2.6, z - 1.0, z + 1.0, OC.wood, nil, true)
		B("AdmiralDeskTop", x - 1.9, x + 1.9, y3 + 2.6, y3 + 2.75, z - 1.1, z + 1.1, OC.woodDark, nil, true)
		B("DeskBlotter", x - 0.8, x + 0.8, y3 + 2.75, y3 + 2.78, z - 0.6, z + 0.6, OC.leather)
		B("FlagNamePlate", x - 0.7, x + 0.7, y3 + 2.75, y3 + 3.0, z + 0.85, z + 1.0, OC.brass)
	end
	-- big tactical status board on the starboard bulkhead
	local xs = ISLAND.x1 - ISLAND.wall - 0.12
	if free(xs - 0.4, xs, y3 + 2.3, y3 + 7.0, 98, 110) then
		wallScreen(fold, "FlagStatusBoard", Vector3.new(xs, y3 + 4.6, 104), Vector3.new(-1, 0, 0), 10, 4, "status", "STRIKE GROUP STATUS BOARD")
		obstAdd(OUT.ob, { xs - 0.4, y3 + 2.3, 98.8, xs, y3 + 7, 109.2, name = "FlagStatusBoard" })
	end
	local zf3 = wallFace(y3)
	local F3 = wallFrame(Vector3.new(77, y3, zf3), Vector3.new(0, 0, -1))
	for _, entry in ipairs({ { 9, "FLAG NET" }, { -9, "1JV FLAG" } }) do
		local a3 = wFind(F3, { entry[1], entry[1] + 1.5, entry[1] - 1.5 }, 0.6, 2.1, 5.8, 0.6)
		if a3 then
			talkerStation(F3, a3, entry[2])
		end
	end
	for _, m in ipairs({ { 73, 99.5, "chart", "COMMON TACTICAL PICTURE" }, { 81, 99.5, "radar", "AIR PICTURE" } }) do
		if free(m[1] - 1.5, m[1] + 1.5, y3 + CEIL - 3.5, y3 + CEIL - 0.02, m[2] - 0.3, m[2] + 0.3) then
			hungMonitor(m[1], m[2], y3, Vector3.new(0, 0, 1), m[3], m[4])
		end
	end

	-- --- 06 radar equipment room ---------------------------------------------
	local y2 = levelY(2)
	for _, p in ipairs(island:GetChildren()) do
		if p:IsA("BasePart") and p.Name == "EquipmentCabinet" then
			local b = partBox(p)
			if b[2] < y2 + 1 and b[5] > y2 + 5 then
				-- which x face is open: the one with free space in front
				local zc = (b[3] + b[6]) / 2
				for _, side in ipairs({ -1, 1 }) do
					local fx = (side > 0) and b[4] or b[1]
					if free(math.min(fx, fx + side * 1.2), math.max(fx, fx + side * 1.2), y2 + 1, y2 + 5, zc - 0.5, zc + 0.5) then
						local o = fx + side * 0.13
						B("CabinetHandle", math.min(fx, o), math.max(fx, o), y2 + 2.6, y2 + 4.4, b[6] - 0.7, b[6] - 0.55, OC.frame)
						B("CabinetVent", math.min(fx, fx + side * 0.06), math.max(fx, fx + side * 0.06), y2 + 0.4, y2 + 1.2, b[3] + 0.5, b[6] - 0.5, OC.black)
						B("CabinetStatusLight", math.min(fx, fx + side * 0.08), math.max(fx, fx + side * 0.08), y2 + 6.2, y2 + 6.45, zc - 0.6, zc + 0.6, COLOR.screenGreen, MAT.neon)
						break
					end
				end
			end
		end
	end
	-- cable trays over every cabinet row, cooling ducts over the aisles
	local yt = y2 + CEIL - 0.8
	for _, row in ipairs({ { 65.6, 67.4, 88, 133 }, { 72.1, 75.9, 90, 129 }, { 80.6, 82.4, 90, 129 } }) do
		trayZ(fold, row[1], row[2], yt, row[3], row[4])
	end
	for _, x in ipairs({ 69.75, 78.25 }) do
		for _, p in ipairs(freeAlong("z", x - 0.8, y2 + CEIL - 1.5, 89, x + 0.8, y2 + CEIL - 0.6, 131, 0.1, 3)) do
			B("CoolingDuct", x - 0.8, x + 0.8, y2 + CEIL - 1.5, y2 + CEIL - 0.6, p[1], p[2], Color3.fromRGB(200, 204, 200))
			for z = p[1] + 4, p[2] - 2, 8 do
				B("DuctDiffuser", x - 0.5, x + 0.5, y2 + CEIL - 1.56, y2 + CEIL - 1.5, z - 0.5, z + 0.5, OC.black)
			end
		end
	end
	-- technician's desk with test gear in the starboard aisle
	sp = firstFree({ { 86.2, 103 }, { 86.2, 108 }, { 86.2, 114 }, { 86.2, 98 } }, 2.2, 2.2, y2 + 0.02, y2 + 5.5)
	if sp then
		local x, z = sp[1], sp[2]
		B("TechDesk", x - 1.2, x + 2.2, y2, y2 + 2.6, z - 2.0, z + 2.0, OC.locker, nil, true)
		B("TechDeskTop", x - 1.3, x + 2.2, y2 + 2.6, y2 + 2.75, z - 2.1, z + 2.1, OC.formica, nil, true)
		B("Oscilloscope", x + 0.6, x + 2.1, y2 + 2.75, y2 + 3.9, z - 1.8, z - 0.4, OC.machineDark)
		B("ScopeScreen", x + 0.55, x + 0.6, y2 + 3.0, y2 + 3.7, z - 1.6, z - 0.9, Color3.fromRGB(30, 90, 60), MAT.neon)
		B("SignalGenerator", x + 0.8, x + 2.1, y2 + 2.75, y2 + 3.4, z + 0.2, z + 1.8, OC.machine)
		B("Multimeter", x - 0.6, x - 0.1, y2 + 2.75, y2 + 2.95, z + 0.5, z + 1.2, Color3.fromRGB(230, 190, 40))
		-- technician's stool
		C("StoolPost", Vector3.new(x - 2.4, y2, z), Vector3.new(x - 2.4, y2 + 1.6, z), 0.35, OC.frame, nil, true)
		local pos = Vector3.new(x - 2.4, y2 + 1.75, z)
		local seat = make(fold, "Seat", {
			Name = "TechStool",
			Size = Vector3.new(1.4, 0.3, 1.4),
			CFrame = CFrame.lookAt(pos, pos + Vector3.new(1, 0, 0)),
			Color = OC.cushion,
			Material = MAT.paint,
		})
		seat.CanTouch = true
		track(seat)
	end

	-- --- 010 Pri-Fly -----------------------------------------------------------
	local y5 = levelY(5)
	for _, m in ipairs({ { 69, 123.5, "flight", "LAUNCH STATUS" }, { 69, 135.5, "wind", "WIND OVER DECK" } }) do
		if free(m[1] - 0.3, m[1] + 0.3, y5 + CEIL - 3.5, y5 + CEIL - 0.02, m[2] - 1.5, m[2] + 1.5) then
			local x, z = m[1], m[2]
			local ceil = y5 + CEIL
			C("MonitorDrop", Vector3.new(x, ceil, z), Vector3.new(x, ceil - 1.6, z), 0.18, OC.black)
			B("HungMonitor", x - 0.15, x + 0.15, ceil - 3.4, ceil - 1.6, z - 1.4, z + 1.4, OC.black)
			liveScreen("HungMonitorScreen", Vector3.new(x - 0.21, ceil - 2.5, z), Vector3.new(-1, 0, 0), 2.5, 1.55, m[3], m[4])
		end
	end
	local Fp = wallFrame(Vector3.new(ISLAND.x1 - ISLAND.wall, y5, 132), Vector3.new(-1, 0, 0))
	local a5 = wFind(Fp, { 6, 8, 10, -6 }, 1.8, 5.8, 7.1, 1.1)
	if a5 then
		binderShelf(Fp, a5, 3.4, 6.0)
	end
	for _, entry in ipairs({ { 2, "FLIGHT DECK NET" }, { -2.5, "CRASH / SALVAGE" } }) do
		local ap = wFind(Fp, { entry[1], entry[1] + 1.5, entry[1] - 1.5 }, 0.6, 2.1, 5.8, 0.6)
		if ap then
			talkerStation(Fp, ap, entry[2])
		end
	end

	-- --- clutter on every island console: clipboard, mug, headset --------------
	local k = 0
	for _, model in ipairs(island:GetDescendants()) do
		if model:IsA("Model") and model:FindFirstChild("Desk") and model:FindFirstChild("ScreenHousing") then
			k = k + 1
			local desk = model:FindFirstChild("Desk")
			local w = desk.Size.X
			local cf = desk.CFrame
			local function onDesk(name, size, x, zOff, color, mat)
				local part = make(fold, "Part", {
					Name = name,
					Size = size,
					CFrame = cf * CFrame.new(x, 0.1 + size.Y / 2, zOff),
					Color = color,
					Material = mat or MAT.paint,
				})
				track(decor(part))
			end
			if k % 2 == 1 then
				onDesk("Clipboard", Vector3.new(0.7, 0.04, 0.9), -w / 2 + 0.55, -0.35, Color3.fromRGB(150, 110, 60))
				onDesk("ClipboardPaper", Vector3.new(0.6, 0.02, 0.75), -w / 2 + 0.55, -0.35, OC.white)
			end
			if k % 3 == 0 then
				local mugPos = (cf * CFrame.new(w / 2 - 0.3, 0.1, -0.55)).Position
				track(decor(cyl(fold, "CoffeeMug", mugPos, mugPos + cf.UpVector * 0.38, 0.3, (k % 2 == 0) and OC.white or Color3.fromRGB(30, 50, 110), MAT.paint)))
			end
			if k % 3 ~= 0 then
				onDesk("Headset", Vector3.new(0.5, 0.12, 0.5), w / 2 - 0.45, -0.5, OC.black)
			end
		end
	end
	-- overhead cable trays across the aft half of both bridges
	for _, yy in ipairs({ levelY(3), levelY(4) }) do
		trayX(fold, 109.5, 110.4, yy + CEIL - 0.85, 66, 88)
		trayX(fold, 119.5, 120.4, yy + CEIL - 0.85, 66, 88)
	end

	-- --- cable bundles from every island console up into the overhead ----------
	for _, model in ipairs(island:GetDescendants()) do
		if model:IsA("Model") and model:FindFirstChild("ScreenHousing") then
			local h = model:FindFirstChild("ScreenHousing")
			local top = (h.CFrame * CFrame.new(0, 0.9, -0.35)).Position
			local floorY = top.Y - 4.7
			local ceil = floorY + CEIL
			if ceil > top.Y + 1 then
				local x0, x1 = top.X - 0.15, top.X + 0.15
				if free(x0, x1, top.Y + 0.1, ceil - 0.05, top.Z - 0.15, top.Z + 0.15) then
					C("ConsoleCableDrop", top, Vector3.new(top.X, ceil, top.Z), 0.26, OC.black)
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- exterior
-- Deck-edge safety nets, the LSO platform, catwalk fuelling stations, the
-- ship's name on the stern and signal flag bags on the island.

local DECK_EDGE = {
	[1] = { { 42, -475 }, { 62, -300 }, { 62, -262 }, { 92, -222 }, { 92, 330 }, { 60, 475 } },
	[-1] = { { 42, -475 }, { 62, -300 }, { 62, -265 }, { 128, -225 }, { 128, 120 }, { 92, 165 }, { 92, 330 }, { 60, 475 } },
}

local function outfitExterior(ctx)
	local fold = Instance.new("Folder")
	fold.Name = "Exterior"
	fold.Parent = OUT.root
	local yDeck = Y.flight
	local netColor = Color3.fromRGB(60, 62, 60)

	-- z ranges along each side that already have something at the edge
	-- (catwalks, deck-edge elevators, sponsons with gun mounts)
	local busy = { [1] = {}, [-1] = {} }
	for _, c in ipairs(CATWALKS) do
		table.insert(busy[c.side], { c.z0 - 2, c.z1 + 2 })
	end
	local elevators = ctx.folders.Elevators
	if elevators then
		for _, p in ipairs(elevators:GetDescendants()) do
			if p:IsA("BasePart") and p.Name == "Platform" then
				local b = partBox(p)
				local side = (b[1] + b[4] > 0) and 1 or -1
				table.insert(busy[side], { b[3] - 3, b[6] + 3 })
			end
		end
	end

	-- safety nets: a frame of rails with a see-through net, angled out and down
	local count = 0
	for side, pts in pairs(DECK_EDGE) do
		for i = 1, #pts - 1 do
			local p0 = Vector3.new(side * pts[i][1], 0, pts[i][2])
			local p1 = Vector3.new(side * pts[i + 1][1], 0, pts[i + 1][2])
			local seg = p1 - p0
			local len = seg.Magnitude
			local along = seg.Unit
			local out = Vector3.new(-along.Z, 0, along.X)
			if out.X * side < 0 then
				out = -out
			end
			-- pieces of at most 18 studs, skipping busy stretches
			local n = math.max(1, math.ceil(len / 18))
			for k = 0, n - 1 do
				local a0 = p0 + along * (len * k / n + 0.5)
				local a1 = p0 + along * (len * (k + 1) / n - 0.5)
				local zMid = (a0.Z + a1.Z) / 2
				local blocked = false
				for _, r in ipairs(busy[side]) do
					if math.max(a0.Z, a1.Z) > r[1] and math.min(a0.Z, a1.Z) < r[2] then
						blocked = true
					end
				end
				if not blocked and math.abs(zMid) < 468 then
					local tilt = math.rad(18)
					local outT = out * math.cos(tilt) - UP * math.sin(tilt)
					local depth = 5
					local e0 = Vector3.new(a0.X, yDeck - 0.35, a0.Z)
					local e1 = Vector3.new(a1.X, yDeck - 0.35, a1.Z)
					local o0, o1 = e0 + outT * depth, e1 + outT * depth
					local centre = (e0 + e1 + o0 + o1) / 4
					local yAxis = outT:Cross(along)
					local xAxis = along
					if yAxis.Y < 0 then
						yAxis = -yAxis
						xAxis = -xAxis
					end
					local net = make(fold, "Part", {
						Name = "SafetyNet",
						Size = Vector3.new((a1 - a0).Magnitude, 0.08, depth),
						CFrame = CFrame.fromMatrix(centre, xAxis, yAxis, xAxis:Cross(yAxis)),
						Color = netColor,
						Material = Enum.Material.Fabric,
						Transparency = 0.35,
					})
					track(decor(net))
					track(decor(cyl(fold, "NetRail", o0, o1, 0.22, COLOR.hazeDark, MAT.paint)))
					for _, e in ipairs({ { e0, o0 }, { e1, o1 } }) do
						track(decor(cyl(fold, "NetArm", e[1], e[2], 0.18, COLOR.hazeDark, MAT.paint)))
					end
					count = count + 1
				end
			end
		end
	end

	-- LSO platform: port side aft, just below the deck edge, with windscreen,
	-- LSO console and the escape net under it
	-- aft of the port catwalks, where the deck edge starts to taper
	local lz = 346
	local lx = -(92 - 32 * (lz - 330) / 145)
	local yL = yDeck - 1.2
	track(block(fold, "LSOPlatform", lx - 7, lx, yL - 0.4, yL, lz - 7, lz + 7, COLOR.hazeDark, MAT.plate))
	track(decor(block(fold, "LSOWindscreen", lx - 6.6, lx - 0.5, yL, yL + 4.2, lz - 7.3, lz - 7.0, COLOR.hazeDark, MAT.paint)))
	track(decor(block(fold, "LSOWindscreenGlass", lx - 6.2, lx - 0.9, yL + 2.6, yL + 4.0, lz - 7.35, lz - 7.28, Color3.fromRGB(120, 160, 170), MAT.glass)))
	local con = block(fold, "LSOConsole", lx - 5.2, lx - 3.2, yL, yL + 3.0, lz - 4.5, lz - 2.0, OC.machineDark, MAT.paint)
	track(con)
	local _, cg = panel(fold, "LSOConsoleScreen", Vector3.new(lx - 3.14, yL + 2.3, lz - 3.25), Vector3.new(1, 0, 0), UP, 2.2, 1.1, { background = COLOR.screen, lit = true, pixelsPerStud = 80 })
	screenSlot(fold:FindFirstChild("LSOConsoleScreen"), cg, "lens", "LSO - GLIDESLOPE")
	track(fold:FindFirstChild("LSOConsoleScreen"))
	for k = -1, 1 do
		local z = lz + 2 + k * 2.2
		track(block(fold, "LSOPlatformRail", lx - 7.05, lx - 6.85, yL, yL + 3.4, z - 1, z + 1, COLOR.hazeDark, MAT.paint))
	end
	track(decor(block(fold, "LSOEscapeNet", lx - 7.5, lx - 0.5, yL - 3.2, yL - 3.1, lz - 7.5, lz + 7.5, netColor, Enum.Material.Fabric)))
	if CONFIG.build.signs then
		track(sign(fold, "LSOSign", Vector3.new(lx - 3.5, yL + 3.6, lz - 6.96), Vector3.new(0, 0, 1), UP, 4, 0.8, "LSO PLATFORM", { background = COLOR.white, textColor = COLOR.black }))
	end

	-- fuelling stations on the catwalks: JP-5 hose reel, valve and a sign
	local catY = yDeck - 4.5
	for _, c in ipairs(CATWALKS) do
		local s = c.side
		if c.z1 - c.z0 > 30 then
			local z = (c.z0 + c.z1) / 2
			local xi = c.x + 0.25
			if isFree(math.min(s * xi, s * (xi + 1.6)), catY + 0.05, z - 1.4, math.max(s * xi, s * (xi + 1.6)), catY + 3.2, z + 1.4) then
				track(decor(cyl(fold, "FuelHoseReel", Vector3.new(s * (xi + 0.2), catY + 1.6, z - 0.9), Vector3.new(s * (xi + 0.2), catY + 1.6, z + 0.9), 2.4, PIPE.fuel, MAT.paint)))
				track(decor(cyl(fold, "FuelHose", Vector3.new(s * (xi + 0.2), catY + 1.6, z - 0.7), Vector3.new(s * (xi + 0.2), catY + 1.6, z + 0.7), 2.0, OC.black, MAT.paint)))
				track(decor(block(fold, "FuelStationFrame", s * c.x, s * (c.x + 0.3), catY, catY + 3.2, z - 1.3, z + 1.3, COLOR.hazeDark, MAT.paint)))
				track(decor(cyl(fold, "FuelValve", Vector3.new(s * (c.x + 0.28), catY + 2.9, z + 1.6), Vector3.new(s * (xi + 0.55), catY + 2.9, z + 1.6), 0.7, PIPE.fuel, MAT.paint)))
				if CONFIG.build.signs then
					track(sign(fold, "FuelSign", Vector3.new(s * (c.x + 0.06), catY + 3.6, z), Vector3.new(s, 0, 0), UP, 2.6, 0.6, "JP-5 FUEL STATION", { background = PIPE.fuel, textColor = COLOR.white }))
				end
			end
		end
	end

	-- the ship's name across the stern
	if CONFIG.build.signs then
		local sternZ = 0
		local hull = ctx.folders.Hull
		if hull then
			for _, p in ipairs(hull:GetDescendants()) do
				if p:IsA("BasePart") then
					local b = partBox(p)
					if b[2] < 40 and b[5] > 36 and math.abs((b[1] + b[4]) / 2) < 10 then
						sternZ = math.max(sternZ, b[6])
					end
				end
			end
		end
		if sternZ > 400 then
			track(sign(fold, "SternName", Vector3.new(0, 38, sternZ + 0.08), Vector3.new(0, 0, 1), UP, 46, 4.2, "ABRAHAM LINCOLN", { transparent = true, textColor = COLOR.white, range = 900 }))
		end
	end

	-- signal flag bags on both bridge wings
	for _, x in ipairs({ ISLAND.x0 - 2.2, ISLAND.x1 + 2.2 }) do
		local yb = Y.flight + 30
		if isFree(x - 1.2, yb + 0.05, 104, x + 1.2, yb + 3.2, 108) then
			track(block(fold, "FlagBag", x - 1.0, x + 1.0, yb, yb + 2.4, 104.2, 107.8, COLOR.hazeDark, MAT.paint))
			for k = 0, 5 do
				track(decor(block(fold, "SignalFlag", x - 0.9 + (k % 3) * 0.6, x - 0.5 + (k % 3) * 0.6, yb + 2.4, yb + 2.7, 104.5 + math.floor(k / 3) * 1.6, 105.6 + math.floor(k / 3) * 1.6, OC.goods[k % #OC.goods + 1], MAT.paint)))
			end
		end
	end
	return count
end

-- ---------------------------------------------------------------- aircraft spawn
-- Spawn terminals (press to open the aircraft spawn screen) and marked spawn
-- pads on the flight deck and in the hangar. No aircraft yet: the slots live
-- in the AircraftConfig module; the AircraftSpawn scripts do the rest.

local SPAWN_TERMINAL_TAG = "AircraftSpawnTerminal"
local SPAWN_PAD_TAG = "AircraftSpawnPad"

local function spawnTerminal(fold, name, pos, facing, location)
	local frame = facingFrame(pos, facing)
	local model = atomic(Instance.new("Model"))
	model.Name = name
	local function piece(pn, size, offset, color, mat)
		return track(make(model, "Part", { Name = pn, Size = size, CFrame = frame * offset, Color = color, Material = mat or MAT.paint }))
	end
	piece("TerminalBase", Vector3.new(2.2, 0.3, 1.6), CFrame.new(0, 0.15, 0.4), COLOR.dark)
	piece("TerminalPost", Vector3.new(1.4, 3.6, 0.9), CFrame.new(0, 2.0, 0.5), COLOR.consoleDark)
	local head = piece("TerminalHead", Vector3.new(2.4, 1.9, 0.5), CFrame.new(0, 4.4, 0.55) * CFrame.Angles(math.rad(12), 0, 0), COLOR.consoleDark)
	decor(piece("TerminalStripe", Vector3.new(2.42, 0.18, 0.52), CFrame.new(0, 5.25, 0.55 + 0.18) * CFrame.Angles(math.rad(12), 0, 0), COLOR.yellow, MAT.neon))
	local plate, gui = panel(model, "TerminalScreen", (head.CFrame * CFrame.new(0, 0, -0.26)).Position, head.CFrame.LookVector, head.CFrame.YVector, 2.1, 1.55, { background = COLOR.screen, lit = true, pixelsPerStud = 100 })
	screenSlot(plate, gui, "spawn", "AIRCRAFT SPAWN")
	track(plate)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SpawnPrompt"
	prompt.ObjectText = "Aircraft Spawn"
	prompt.ActionText = "Open"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = head
	model:SetAttribute("SpawnLocation", location)
	model.PrimaryPart = head
	model.Parent = fold
	CollectionService:AddTag(model, SPAWN_TERMINAL_TAG)
	return model
end

local function spawnPad(fold, name, centre, size, heading, location, index)
	-- painted outline + a transparent marker part the server uses as the spawn CFrame
	local half = size / 2
	local y = centre.Y
	-- keep the pad clear of anything placed later
	obstAdd(OUT.ob, { centre.X - half, y, centre.Z - half, centre.X + half, y + 12, centre.Z + half, name = name })
	for _, e in ipairs({
		{ -half, half, -half, -half + 0.4 }, { -half, half, half - 0.4, half },
		{ -half, -half + 0.4, -half, half }, { half - 0.4, half, -half, half },
	}) do
		track(decor(block(fold, "SpawnPadLine", centre.X + e[1], centre.X + e[2], y, y + 0.04, centre.Z + e[3], centre.Z + e[4], COLOR.yellow, MAT.smooth)))
	end
	local marker = make(fold, "Part", {
		Name = name,
		Size = Vector3.new(size, 0.2, size),
		CFrame = CFrame.new(centre + UP * 0.1) * CFrame.Angles(0, math.rad(heading), 0),
		Color = COLOR.yellow,
		Material = MAT.smooth,
		Transparency = 1,
	})
	decor(marker)
	marker.CastShadow = false
	marker:SetAttribute("SpawnLocation", location)
	marker:SetAttribute("PadIndex", index)
	marker:SetAttribute("Occupied", false)
	CollectionService:AddTag(marker, SPAWN_PAD_TAG)
	if CONFIG.build.signs then
		track(sign(fold, "SpawnPadLabel", centre + UP * 0.16 + Vector3.new(0, 0, half - 1.6), UP, Vector3.new(0, 0, -1), size * 0.6, 1.4, location:upper() .. " SPAWN " .. index, {
			transparent = true,
			textColor = COLOR.yellow,
			range = 200,
		}))
	end
	return marker
end

-- Player SpawnLocations in the hangar bay (off by default: turn build.playerSpawns
-- on if this place has no spawns of its own)
local function outfitPlayerSpawns(ctx)
	if not CONFIG.build.playerSpawns then
		return
	end
	local n = 0
	for _, c in ipairs({ { 0, -120 }, { 0, -90 }, { 0, 60 }, { 0, -150 }, { 0, 90 }, { 10, -120 }, { -10, -120 } }) do
		if n < 3 and isFree(c[1] - 3, Y.main + 0.1, c[2] - 3, c[1] + 3, Y.main + 6, c[2] + 3) then
			n = n + 1
			local pos = Vector3.new(c[1], Y.main + 0.1, c[2])
			local spawn = make(ctx.model, "SpawnLocation", {
				Name = "CarrierPlayerSpawn" .. n,
				Size = Vector3.new(6, 0.2, 6),
				CFrame = CFrame.lookAt(pos, pos + Vector3.new(0, 0, -1)),
				Color = Color3.fromRGB(60, 120, 200),
				Material = MAT.smooth,
				Transparency = 0.5,
				CanCollide = false,
				Neutral = true,
				Duration = 0,
			})
			obstAdd(OUT.ob, { c[1] - 3, Y.main, c[2] - 3, c[1] + 3, Y.main + 6, c[2] + 3, name = spawn.Name })
		end
	end
end

local function outfitSpawn(ctx)
	local fold = Instance.new("Folder")
	fold.Name = "AircraftSpawn"
	fold.Parent = ctx.model
	local pads = Instance.new("Folder")
	pads.Name = "SpawnPads"
	pads.Parent = fold

	-- flight deck pads on the parking areas (bow, and aft on the starboard side clear of
	-- elevator 3). The old spot at the island's aft corner sat under the radar tower's
	-- overhang and an aircraft there could not taxi out past the island.
	local n = 0
	for _, c in ipairs({ { 0, -300 }, { 0, -330 }, { 0, -360 }, { 52, 303 }, { 52, 331 }, { 49, 360 } }) do
		local centre = Vector3.new(c[1], Y.flight, c[2])
		if isFree(c[1] - 9, Y.flight + 0.1, c[2] - 9, c[1] + 9, Y.flight + 6, c[2] + 9) then
			n = n + 1
			spawnPad(pads, "FlightDeckPad" .. n, centre, 18, 0, "FlightDeck", n)
		end
	end
	-- hangar pads in each bay, either side of the fire lane
	local h = 0
	for _, z in ipairs({ -240, -160, -20, 60, 160, 240 }) do
		for _, s in ipairs(SIDES) do
			local x = s * 21
			if isFree(x - 9, Y.main + 0.1, z - 9, x + 9, Y.main + 6, z + 9) then
				h = h + 1
				spawnPad(pads, "HangarPad" .. h, Vector3.new(x, Y.main, z), 18, 0, "Hangar", h)
			end
		end
	end

	-- terminals: hangar bays (by the side walls), flight deck control, ready rooms
	local t = 0
	local function tryPlace(cands, floorY, facing, name, location)
		for _, c in ipairs(cands) do
			-- never in front of an aircraft elevator's hangar door (a terminal there
			-- blocked aircraft from rolling onto elevators 2 and 4)
			local inDoorway = false
			if location == "Hangar" then
				for _, e in ipairs(ELEVATORS) do
					if c[1] * e.side > 0 and math.abs(c[2] - e.z) < ELEV_GAP / 2 + 6 then
						inDoorway = true
					end
				end
			end
			if not inDoorway and isFree(c[1] - 1.5, floorY + 0.1, c[2] - 1.5, c[1] + 1.5, floorY + 6, c[2] + 1.5) then
				spawnTerminal(fold, name, Vector3.new(c[1], floorY, c[2]), facing, location)
				obstAdd(OUT.ob, { c[1] - 1.5, floorY, c[2] - 1.5, c[1] + 1.5, floorY + 6, c[2] + 1.5, name = name })
				return true
			end
		end
		return false
	end
	for _, z in ipairs({ -200, 20, 200 }) do
		for _, s in ipairs(SIDES) do
			local cands = {}
			for _, dx in ipairs({ 4, 6, 8, 10 }) do
				for _, dz in ipairs({ 0, 6, -6, 12, -12, 50, -50, 56, -56 }) do
					table.insert(cands, { s * (HANGAR_X - dx), z + dz })
				end
			end
			t = t + 1
			tryPlace(cands, Y.main, Vector3.new(-s, 0, 0), "HangarSpawnTerminal" .. t, "Hangar")
		end
	end
	-- scan a rectangle for the first spot with the terminal footprint free and
	-- standing room in front of it (facing = +/-Z)
	local function scan(x0, x1, zs, floorY, fz, name, location)
		for _, z in ipairs(zs) do
			for x = x0, x1, 0.5 do
				if isFree(x - 1.4, floorY + 0.1, z - 1.0, x + 1.4, floorY + 6, z + 1.0)
					and isFree(x - 1.2, floorY + 0.1, z + fz * 1.0, x + 1.2, floorY + 5, z + fz * 3.2) then
					spawnTerminal(fold, name, Vector3.new(x, floorY, z), Vector3.new(0, 0, fz), location)
					obstAdd(OUT.ob, { x - 1.4, floorY, z - 1.0, x + 1.4, floorY + 6, z + 1.0, name = name })
					return true
				end
			end
		end
		return false
	end
	-- flight deck control: aft end of the room, facing forward to the ouija board
	local zs = {}
	for z = 119.5, 108, -0.5 do
		table.insert(zs, z)
	end
	scan(68, 86, zs, Y.flight, -1, "FlightDeckControlSpawnTerminal", "FlightDeck")
	for name, r in pairs(ctx.rooms) do
		if name:find("READY ROOM", 1, true) then
			-- at either end of the room, facing into it
			local a, b2 = math.min(r.side * (r.inner + 1.6), r.side * (r.outer - 1.6)), math.max(r.side * (r.inner + 1.6), r.side * (r.outer - 1.6))
			local fwd, aft = {}, {}
			for d = 1.4, 6, 0.4 do
				table.insert(fwd, r.z0 + d)
				table.insert(aft, r.z1 - d)
			end
			if not scan(a, b2, fwd, r.floor, 1, "ReadyRoomSpawnTerminal", "FlightDeck") then
				scan(a, b2, aft, r.floor, -1, "ReadyRoomSpawnTerminal", "FlightDeck")
			end
		end
	end
end

-- ---------------------------------------------------------------- ground equipment
-- Tow tractors, tool cabinets, fire bottle carts and ground power units
-- parked along the hangar walls and in the "junkyard" abaft the island,
-- clear of spawn pads, terminals, doors and everything else in the index.

local GE = {
	tug = Color3.fromRGB(230, 182, 32),
	red = Color3.fromRGB(186, 36, 32),
	grey = Color3.fromRGB(120, 128, 122),
	dark = Color3.fromRGB(40, 42, 44),
	black = Color3.fromRGB(22, 22, 24),
}

local function geTug(f, x, y, z)
	-- long axis along Z
	track(block(f, "TowTractor", x - 1.8, x + 1.8, y + 0.8, y + 2.6, z - 3, z + 3, GE.tug, MAT.paint))
	track(block(f, "TugCab", x - 1.5, x + 1.5, y + 2.6, y + 3.4, z - 2.6, z - 0.4, GE.dark, MAT.steel))
	decor(block(f, "TugSeat", x - 0.6, x + 0.6, y + 3.4, y + 4.2, z - 2.2, z - 1.0, GE.black, MAT.paint))
	decor(block(f, "TugBeacon", x - 0.3, x + 0.3, y + 2.6, y + 3.1, z + 0.6, z + 1.2, Color3.fromRGB(255, 160, 30), Enum.Material.Neon))
	decor(block(f, "TowBar", x - 0.15, x + 0.15, y + 1.0, y + 1.3, z + 3, z + 5.4, GE.dark, MAT.steel))
	for _, dz in ipairs({ -2, 2 }) do
		for _, sx in ipairs({ -1, 1 }) do
			decor(cyl(f, "TugWheel", Vector3.new(x + sx * 1.55, y + 0.8, z + dz), Vector3.new(x + sx * 2.25, y + 0.8, z + dz), 1.6, GE.black, MAT.paint))
		end
	end
end

local function geCabinet(f, x, y, z)
	track(block(f, "ToolCabinet", x - 1, x + 1, y + 0.4, y + 3.6, z - 1.6, z + 1.6, GE.red, MAT.paint))
	decor(block(f, "ToolCabinetTop", x - 1.1, x + 1.1, y + 3.6, y + 3.75, z - 1.7, z + 1.7, GE.dark, MAT.steel))
	for k = 0, 4 do
		decor(block(f, "Drawer", x - 1.04, x + 1.04, y + 0.7 + k * 0.55, y + 1.1 + k * 0.55, z - 1.5, z + 1.5, Color3.fromRGB(150, 30, 28), MAT.paint))
	end
	for _, dz in ipairs({ -1.3, 1.3 }) do
		decor(cyl(f, "Castor", Vector3.new(x, y, z + dz), Vector3.new(x, y + 0.4, z + dz), 0.4, GE.black, MAT.paint))
	end
end

local function geFireCart(f, x, y, z)
	track(cyl(f, "FireCartBottle", Vector3.new(x, y + 0.6, z), Vector3.new(x, y + 4.2, z), 1.4, GE.red, MAT.paint))
	decor(block(f, "FireCartFrame", x - 0.9, x + 0.9, y + 0.3, y + 0.6, z - 0.9, z + 0.9, GE.dark, MAT.steel))
	decor(block(f, "FireCartHandle", x - 0.8, x + 0.8, y + 3.2, y + 3.4, z - 0.05, z + 0.05, GE.dark, MAT.steel))
	decor(block(f, "FireCartHose", x - 0.2, x + 0.2, y + 1, y + 3.6, z + 0.7, z + 0.9, GE.black, MAT.paint))
end

local function geGPU(f, x, y, z)
	track(block(f, "GroundPowerUnit", x - 1.3, x + 1.3, y + 0.5, y + 3.4, z - 2.4, z + 2.4, GE.grey, MAT.paint))
	decor(block(f, "GPUGrille", x - 1.34, x - 1.3, y + 1.2, y + 2.8, z - 2.2, z + 2.2, GE.dark, MAT.steel))
	decor(cyl(f, "GPUCableReel", Vector3.new(x + 0.4, y + 3.4, z + 1.4), Vector3.new(x + 0.4, y + 4.2, z + 1.4), 1.8, GE.black, MAT.paint))
end

local GE_ITEMS = {
	{ fn = geTug, hx = 2.4, hz = 5.6, h = 4.4 },
	{ fn = geCabinet, hx = 1.3, hz = 1.9, h = 3.9 },
	{ fn = geFireCart, hx = 1.1, hz = 1.1, h = 4.3 },
	{ fn = geGPU, hx = 1.5, hz = 2.6, h = 4.4 },
}

local function outfitGroundEquipment(ctx)
	local fold = Instance.new("Folder")
	fold.Name = "GroundEquipment"
	fold.Parent = ctx.model
	local placed = {}
	local k = 0
	local function onElevatorPath(x, z, item)
		-- never on an aircraft elevator or in front of its hangar door
		for _, e in ipairs(ELEVATORS) do
			if x * e.side > 0 and math.abs(z - e.z) < ELEV_GAP / 2 + item.hz + 8 then
				return true
			end
		end
		return false
	end
	local function try(x, y, z, minGap)
		local item = GE_ITEMS[k % #GE_ITEMS + 1]
		if onElevatorPath(x, z, item) then
			return false
		end
		-- the island and its ladders/doors: keep 6 studs clear of its footprint
		if y > Y.main + 10 and x + item.hx > 57 and z + item.hz > 78 and z - item.hz < 175 then
			return false
		end
		for _, q in ipairs(placed) do
			if (q - Vector3.new(x, y, z)).Magnitude < minGap then
				return false
			end
		end
		local m = 1.2
		if not isFree(x - item.hx - m, y + 0.1, z - item.hz - m, x + item.hx + m, y + item.h + 1, z + item.hz + m) then
			return false
		end
		item.fn(fold, x, y, z)
		obstAdd(OUT.ob, { x - item.hx, y, z - item.hz, x + item.hx, y + item.h, z + item.hz, name = "GroundEquipment" })
		table.insert(placed, Vector3.new(x, y, z))
		k = k + 1
		return true
	end
	-- hangar: along both side walls, between the wall and the safety line
	for z = -HANGAR_Z + 12, HANGAR_Z - 12, 3 do
		for _, s in ipairs(SIDES) do
			for _, d in ipairs({ 5.5, 7 }) do
				if try(s * (HANGAR_X - d), Y.main, z, 24) then
					break
				end
			end
		end
	end
	-- flight deck "junkyard" abaft the island (starboard)
	for z = -150, 300, 3 do
		for _, x in ipairs({ 72, 66, 60 }) do
			if try(x, Y.flight, z, 14) then
				break
			end
		end
	end
end

-- ---------------------------------------------------------------- the pass

local function buildOutfit(ctx)
	local B = CONFIG.build
	if not (B.furniture or B.piping or B.overhead or B.safety or B.islandDetail) then
		return
	end

	local root = Instance.new("Folder")
	root.Name = "Outfit"
	root.Parent = ctx.model
	local function sub(name)
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = root
		return f
	end
	OUT = {
		root = root,
		ob = { cells = {}, stamp = 0 },
		count = 0,
		furniture = sub("Furniture"),
		piping = sub("Piping"),
		overhead = sub("Overhead"),
		safety = sub("Safety"),
	}

	-- index everything already built inside the ship
	for _, part in ipairs(ctx.model:GetDescendants()) do
		if part:IsA("BasePart") and not isStructure(part) then
			local b = partBox(part)
			b.name = part.Name
			if b[2] < 53 and b[5] > -36 and b[1] < 80 and b[4] > -80 then
				obstAdd(OUT.ob, b)
			end
		end
	end
	-- door swings: everything a door leaf passes through between shut and open
	local hull = ctx.model.PrimaryPart
	local doors = ctx.folders.Doors
	if hull and doors then
		local function union(a, b)
			return {
				math.min(a[1], b[1]) - 0.15, math.min(a[2], b[2]), math.min(a[3], b[3]) - 0.15,
				math.max(a[4], b[4]) + 0.15, math.max(a[5], b[5]), math.max(a[6], b[6]) + 0.15,
			}
		end
		local function poseBox(cf, size)
			local probe = { CFrame = cf, Size = size }
			return partBox(probe)
		end
		for _, door in ipairs(doors:GetChildren()) do
			local list = door:GetDescendants()
			for _, leaf in ipairs(list) do
				local weld = leaf:IsA("BasePart") and leaf:FindFirstChild("DoorWeld")
				local openC0 = weld and leaf:GetAttribute("OpenC0")
				local closedC0 = weld and leaf:GetAttribute("ClosedC0")
				if openC0 and closedC0 then
					local inv = weld.C1:Inverse()
					local openCF = hull.CFrame * openC0 * inv
					local closedCF = hull.CFrame * closedC0 * inv
					obstAdd(OUT.ob, union(poseBox(openCF, leaf.Size), poseBox(closedCF, leaf.Size)))
					for _, rider in ipairs(list) do
						local ride = rider:IsA("BasePart") and rider:FindFirstChild("RideWeld")
						if ride and ride.Part0 == leaf then
							local rel = ride.C0 * ride.C1:Inverse()
							obstAdd(OUT.ob, union(poseBox(openCF * rel, rider.Size), poseBox(closedCF * rel, rider.Size)))
						end
					end
				end
			end
		end
	end
	-- deck openings (ladder hatches, trunks): keep clear above and below
	for _, D in pairs(ctx.deckInfo or {}) do
		for _, hole in ipairs(D.holes) do
			obstAdd(OUT.ob, {
				math.min(hole.x0, hole.x1), D.floorTop - D.thickness - 1.0, math.min(hole.z0, hole.z1),
				math.max(hole.x0, hole.x1), D.floorTop + 0.05, math.max(hole.z0, hole.z1),
			})
		end
	end

	outfitRooms(ctx)
	if B.piping or B.safety then
		outfitPassages(ctx)
	end
	if B.islandDetail ~= false and B.island then
		outfitIsland(ctx)
		if B.consoles then
			outfitIslandSpaces(ctx)
		end
	end
	if B.exteriorDetail ~= false then
		outfitExterior(ctx)
	end
	if B.spawnSystem ~= false then
		outfitSpawn(ctx)
	end
	outfitPlayerSpawns(ctx)
	if B.groundEquipment ~= false then
		outfitGroundEquipment(ctx)
	end
	if B.overhead then
		outfitOverhead(ctx)
	end

	ctx.outfitParts = OUT.count
	OUT = nil
end

return buildOutfit
end)()

-- =============================================================
-- BUILD
-- =============================================================

local FOLDERS = {
	"Hull",
	"FlightDeck",
	"Sponsons",
	"HangarDeck",
	"GalleryDeck",
	"SecondDeck",
	"ThirdDeck",
	"FourthDeck",
	"Hold",
	"Island",
	"Radars",
	"Weapons",
	"Markings",
	"Lights",
	"Ladders",
	"Doors",
	"Elevators",
}

-- =============================================================
-- ENGINE ROOMS (hold): reactor rooms, main machinery rooms, aux machinery
-- Two reactor plants, each feeding the main machinery room aft of it:
--   * REACTOR ROOM: reactor shield tank with control rod drives, 4 steam
--     generators, coolant pumps, pressurizer, primary loops, radiation
--     boundary (stanchions, chain, magenta stripe, signs), plant panel
--   * MAIN MACHINERY ROOM: 2 shaft lines, each HP + LP turbine, condenser,
--     main reduction gear, line shaft on bearings with guard rails, steam
--     piping; throttle station with ahead / astern wheels; lube oil pumps
--   * AUX MACHINERY ROOM: 2 ship service turbine generators, air compressors,
--     distilling unit, fire pump, main switchboard
-- A walkway is kept clear from the watertight door at one end to the door at
-- the other (x -18 .. -10) and round the ladder from the 4th deck. Every
-- machine checks the parts already built (ladder, doors, lights, hull liner)
-- and is left out if it would clash.
-- Screens (blank, structured feeds filled by CarrierScreens): "reactor",
-- "propulsion", "electrical", "aux" with Plant / Shaft attributes.
-- =============================================================

-- (the builder is at the 200-locals limit of its chunk: the extra passes live
-- in one table instead of one local each)
local EXTRA = {}

EXTRA.engineRooms = (function()

local EC = {
	casing = Color3.fromRGB(168, 176, 180), -- turbine casings (light grey)
	casingDark = Color3.fromRGB(110, 118, 124),
	gear = Color3.fromRGB(96, 110, 122),
	skid = Color3.fromRGB(58, 62, 66),
	shaft = Color3.fromRGB(176, 178, 180),
	steam = Color3.fromRGB(214, 214, 206), -- lagged steam lines (white)
	seawater = Color3.fromRGB(60, 110, 80),
	lube = Color3.fromRGB(196, 150, 40),
	fire = Color3.fromRGB(176, 36, 32),
	primary = Color3.fromRGB(190, 192, 188),
	shield = Color3.fromRGB(150, 156, 152),
	magenta = Color3.fromRGB(170, 40, 140),
	yellow = Color3.fromRGB(236, 190, 32),
	console = Color3.fromRGB(66, 74, 82),
	consoleDark = Color3.fromRGB(30, 33, 38),
	gauge = Color3.fromRGB(232, 232, 228),
	black = Color3.fromRGB(20, 20, 22),
	red = Color3.fromRGB(190, 40, 34),
	green = Color3.fromRGB(40, 200, 90),
	motor = Color3.fromRGB(66, 92, 118),
	electric = Color3.fromRGB(150, 160, 150),
	plate = Color3.fromRGB(96, 52, 44), -- red machinery deck
}

local F = Y.hold -- deck of the hold
local TOP = -13.6 -- keep machinery under the light fixtures
local WALK0, WALK1 = -18.5, -9.5 -- walkway, door to door
local OB = {} -- obstacles: AABBs of parts already built

local function aabb(part)
	local cf, s = part.CFrame, part.Size / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local ex = math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z
	local ey = math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z
	local ez = math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z
	local p = cf.Position
	return { p.X - ex, p.Y - ey, p.Z - ez, p.X + ex, p.Y + ey, p.Z + ez }
end

local function hits(b, pad, grp)
	pad = pad or 0
	for _, o in ipairs(OB) do
		if (grp == nil or o.grp ~= grp) and o[1] < b[4] + pad and o[4] > b[1] - pad and o[2] < b[5] and o[5] > b[2] and o[3] < b[6] + pad and o[6] > b[3] - pad then
			return true
		end
	end
	return false
end

-- A machine: parts are collected, then kept only if the whole thing fits.
local function newMachine(fold, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = fold
	return { model = m, parts = {} }
end

local function mbox(m, name, x0, x1, y0, y1, z0, z1, color, mat, solid)
	local p = block(m.model, name, x0, x1, y0, y1, z0, z1, color, mat or MAT.paint)
	if p then
		if not solid then
			decor(p)
		end
		table.insert(m.parts, p)
	end
	return p
end

local function mcyl(m, name, a, b, dia, color, solid, mat)
	local p = cyl(m.model, name, a, b, dia, color, mat or MAT.paint)
	if not solid then
		decor(p)
	end
	table.insert(m.parts, p)
	return p
end

-- Pipe through a list of points with smooth bends: every corner becomes an
-- elbow (short segments round a curve, ball joints), ends get flanges.
-- opts.bands = colour of lagging bands every 3 studs (steam lines)
local function mpipe(m, name, pts, dia, color, opts)
	opts = opts or {}
	local r = opts.radius or dia * 2.2
	local path = { pts[1] }
	for i = 2, #pts - 1 do
		local a, p, b = pts[i - 1], pts[i], pts[i + 1]
		local u, v = (p - a), (b - p)
		local lu, lv = u.Magnitude, v.Magnitude
		local theta = 0
		if lu > 0.01 and lv > 0.01 then
			u, v = u / lu, v / lv
			theta = math.acos(math.clamp(u:Dot(v), -1, 1))
		end
		if theta < 0.02 then
			table.insert(path, p)
		else
			-- true circular elbow: tangent to both runs, fine steps so it
			-- reads as a smooth bend (ball joints hide the seams)
			local tanHalf = math.tan(theta / 2)
			local rr = math.min(r, 0.45 * math.min(lu, lv) / tanHalf)
			local t = rr * tanHalf
			local s = p - u * t
			local n = (v - u * u:Dot(v)).Unit
			local center = s + n * rr
			local steps = math.max(4, math.ceil(theta / (math.pi / 16)))
			for k = 0, steps do
				local phi = theta * k / steps
				table.insert(path, center - n * (rr * math.cos(phi)) + u * (rr * math.sin(phi)))
			end
		end
	end
	table.insert(path, pts[#pts])
	for i = 1, #path - 1 do
		if (path[i + 1] - path[i]).Magnitude > 0.02 then
			local part = cyl(m.model, name, path[i], path[i + 1], dia, color, MAT.paint)
			decor(part)
			table.insert(m.parts, part)
		end
		if i > 1 then
			local j = ball(m.model, name .. "Elbow", path[i], dia, color, MAT.paint)
			decor(j)
			table.insert(m.parts, j)
		end
	end
	-- flanges at both ends
	for _, k in ipairs({ { 1, 2 }, { #path, #path - 1 } }) do
		local e, nxt = path[k[1]], path[k[2]]
		local d = (nxt - e)
		if d.Magnitude > 0.3 then
			d = d.Unit
			local fl = cyl(m.model, name .. "Flange", e + d * 0.05, e + d * 0.25, dia + 0.35, EC.casingDark, MAT.paint)
			decor(fl)
			table.insert(m.parts, fl)
		end
	end
	if opts.bands then
		for i = 1, #path - 1 do
			local a, b = path[i], path[i + 1]
			local L = (b - a).Magnitude
			if L > 3.5 then
				local d = (b - a) / L
				local t = 1.5
				while t < L - 1 do
					local band = cyl(m.model, name .. "Band", a + d * (t - 0.12), a + d * (t + 0.12), dia + 0.12, opts.bands, MAT.paint)
					decor(band)
					table.insert(m.parts, band)
					t = t + 3
				end
			end
		end
	end
end

local function mvalve(m, pos, axis, dia, color)
	-- inline gate valve: body, bonnet, stem and handwheel on top
	-- round valve body with a flange collar either side
	local body = ball(m.model, "ValveBody", pos, dia + 0.6, EC.casingDark, MAT.paint)
	decor(body)
	table.insert(m.parts, body)
	for _, s in ipairs({ -1, 1 }) do
		local col = cyl(m.model, "ValveFlange", pos + axis * (s * (dia / 2 + 0.2)), pos + axis * (s * (dia / 2 + 0.4)), dia + 0.35, EC.casingDark, MAT.paint)
		decor(col)
		table.insert(m.parts, col)
	end
	local up = (math.abs(axis.Y) > 0.9) and Vector3.new(1, 0, 0) or UP
	local stemTop = pos + up * (dia / 2 + 1.1)
	for _, piece in ipairs({
		cyl(m.model, "ValveBonnet", pos, pos + up * (dia / 2 + 0.5), 0.55, EC.casingDark, MAT.paint),
		cyl(m.model, "ValveStem", pos, stemTop, 0.14, EC.shaft, MAT.paint),
		cyl(m.model, "ValveHandwheel", stemTop - up * 0.06, stemTop + up * 0.06, 1.1, color or EC.red, MAT.paint),
	}) do
		decor(piece)
		table.insert(m.parts, piece)
	end
end

local function mscreen(m, name, pos, normal, w, h, kind, title, attrs)
	if CONFIG.build.liveScreens == false then
		return nil
	end
	local plate, gui = panel(m.model, name, pos, normal, UP, w, h, { background = COLOR.screen, lit = true, pixelsPerStud = 80 })
	screenSlot(plate, gui, kind, title)
	for k, v in pairs(attrs or {}) do
		plate:SetAttribute(k, v)
	end
	table.insert(m.parts, plate)
	return plate
end

local function msign(m, name, pos, normal, w, h, text, bg, fg)
	if not CONFIG.build.signs then
		return nil
	end
	local p = sign(m.model, name, pos, normal, UP, w, h, text, { background = bg, textColor = fg, range = 120 })
	table.insert(m.parts, p)
	return p
end

-- keep the machine if every part is inside the hull liner, under the light
-- fixtures and clear of everything built so far (parts of the same group,
-- e.g. one reactor plant, may touch each other)
local function commit(m, report, grp)
	if #m.parts == 0 then
		m.model:Destroy()
		return false
	end
	local boxes = {}
	local ok = true
	for _, p in ipairs(m.parts) do
		local a = aabb(p)
		local half = math.min(hullInner(-26, a[3]), hullInner(-26, a[6])) - 0.4
		if a[1] < -half or a[4] > half or a[5] > TOP + 0.01 or hits(a, 0.15, grp) then
			ok = false
			break
		end
		table.insert(boxes, a)
	end
	if ok then
		for _, a in ipairs(boxes) do
			a.grp = grp
			table.insert(OB, a)
		end
		report.machines = report.machines + 1
		report.parts = report.parts + #m.parts
	else
		m.model:Destroy()
		report.skipped = report.skipped + 1
		table.insert(report.skippedNames, m.model.Name)
	end
	return ok
end

-- ------------------------------------------------------------ common pieces

local function pipeRun(fold, name, x, y, z0, z1, dia, color, report)
	-- split round anything in the way (machinery tops, crossover loops)
	local r = dia / 2 + 0.15
	local runs, start = {}, nil
	local z = z0
	while z <= z1 do
		local blocked = hits({ x - r, y - r, z - 0.5, x + r, y + r, z + 0.5 }, 0)
		if not blocked and not start then
			start = z
		elseif blocked and start then
			table.insert(runs, { start, z - 1 })
			start = nil
		end
		z = z + 1
	end
	if start then
		table.insert(runs, { start, z1 })
	end
	for _, run in ipairs(runs) do
		local a, b = run[1], run[2]
		if b - a >= 3 then
			local m = newMachine(fold, name)
			mcyl(m, name, Vector3.new(x, y, a), Vector3.new(x, y, b), dia, color)
			local zh = a + 2
			while zh < b - 1 do
				mbox(m, "PipeHanger", x - 0.06, x + 0.06, y + dia / 2, -13.05, zh - 0.06, zh + 0.06, COLOR.dark)
				mcyl(m, "PipeClamp", Vector3.new(x, y, zh - 0.12), Vector3.new(x, y, zh + 0.12), dia + 0.15, COLOR.dark)
				zh = zh + 8
			end
			local saved = TOP
			TOP = -13.0
			commit(m, report)
			TOP = saved
		end
	end
end

local function gaugeBoard(m, x, y, zc, facing, n)
	-- facing = -1: front faces -X, +1: front faces +X
	local xf = x + facing * 0.2
	mbox(m, "GaugeBoard", math.min(x, xf), math.max(x, xf), y, y + 2.2, zc - n * 0.55, zc + n * 0.55, EC.consoleDark, nil, true)
	for k = 0, n - 1 do
		local z = zc - n * 0.55 + 0.55 + k * 1.1
		mcyl(m, "Gauge", Vector3.new(xf, y + 1.4, z), Vector3.new(xf + facing * 0.12, y + 1.4, z), 0.75, EC.gauge)
		mcyl(m, "GaugeRim", Vector3.new(xf, y + 1.4, z), Vector3.new(xf + facing * 0.06, y + 1.4, z), 0.85, EC.black)
		mbox(m, "GaugeLabel", math.min(xf, xf + facing * 0.03), math.max(xf, xf + facing * 0.03), y + 0.45, y + 0.7, z - 0.4, z + 0.4, EC.gauge)
	end
end

local function pumpSet(fold, name, x0, x1, z0, z1, pipeColor, report)
	-- skid along z, motor + pump casing, discharge riser to the overhead
	local m = newMachine(fold, name)
	local xc = (x0 + x1) / 2
	mbox(m, "KeepClearLine", x0 - 0.3, x1 + 0.3, F, F + 0.03, z0 - 0.3, z1 + 0.3, EC.yellow, MAT.smooth)
	mbox(m, "PumpSkid", x0, x1, F, F + 0.6, z0, z1, EC.skid, nil, true)
	mcyl(m, "PumpMotor", Vector3.new(xc, F + 1.8, z0 + 0.4), Vector3.new(xc, F + 1.8, z0 + (z1 - z0) * 0.55), 2.2, EC.motor, true)
	mcyl(m, "MotorFan", Vector3.new(xc, F + 1.8, z0 + 0.1), Vector3.new(xc, F + 1.8, z0 + 0.4), 1.8, EC.black)
	mcyl(m, "PumpCasing", Vector3.new(xc, F + 0.6, z1 - 1.3), Vector3.new(xc, F + 3.0, z1 - 1.3), 2.0, EC.casingDark, true)
	mpipe(m, "PumpRiser", {
		Vector3.new(xc, F + 3.0, z1 - 1.3), Vector3.new(xc, TOP - 1.1, z1 - 1.3), Vector3.new(xc, TOP - 1.1, z1 + 2.5),
	}, 0.7, pipeColor)
	mvalve(m, Vector3.new(xc, F + 4.6, z1 - 1.3), Vector3.new(0, 1, 0), 0.7, EC.red)
	mcyl(m, "PumpGauge", Vector3.new(xc - 0.35, F + 3.6, z1 - 1.3), Vector3.new(xc - 0.5, F + 3.6, z1 - 1.3), 0.6, EC.gauge)
	commit(m, report)
end

local function stanchionLine(fold, x, z0, z1, report)
	-- radiation boundary: posts, chain, magenta floor stripe
	local m = newMachine(fold, "RadiationBoundary")
	mbox(m, "MagentaStripe", x - 0.2, x + 0.2, F, F + 0.03, z0, z1, EC.magenta, MAT.smooth)
	local z = z0
	while z <= z1 do
		mbox(m, "StanchionBase", x - 0.35, x + 0.35, F, F + 0.15, z - 0.35, z + 0.35, EC.black)
		mbox(m, "Stanchion", x - 0.08, x + 0.08, F, F + 3.2, z - 0.08, z + 0.08, EC.yellow)
		z = z + 4
	end
	mbox(m, "BoundaryChain", x - 0.05, x + 0.05, F + 2.9, F + 3.0, z0, z1, EC.magenta)
	mbox(m, "BoundaryChain", x - 0.05, x + 0.05, F + 1.9, F + 2.0, z0, z1, EC.yellow)
	commit(m, report)
end

-- ------------------------------------------------------------ main machinery

local function shaftLine(fold, x, zf, za, shaft, condSide, report)
	local m = newMachine(fold, "ShaftLine" .. shaft)
	-- skid under the turbines and gear
	mbox(m, "TurbineSkid", x - 4, x + 4, F, F + 0.6, zf + 8, zf + 56, EC.skid, nil, true)
	-- HP turbine
	local yh = F + 4
	mcyl(m, "HPTurbine", Vector3.new(x, yh, zf + 10), Vector3.new(x, yh, zf + 20), 5, EC.casing, true)
	mcyl(m, "HPBearing", Vector3.new(x, yh, zf + 9), Vector3.new(x, yh, zf + 10), 3.4, EC.casingDark, true)
	mcyl(m, "HPBearing", Vector3.new(x, yh, zf + 20), Vector3.new(x, yh, zf + 21), 3.4, EC.casingDark, true)
	mbox(m, "HPSplitFlange", x - 2.7, x + 2.7, yh - 0.12, yh + 0.12, zf + 10, zf + 20, EC.casingDark)
	mbox(m, "HPPedestal", x - 2, x + 2, F + 0.6, yh - 1.5, zf + 11, zf + 19, EC.skid, nil, true)
	-- LP turbine (bigger), sitting on its exhaust trunk
	local yl = F + 5
	mcyl(m, "LPTurbine", Vector3.new(x, yl, zf + 23), Vector3.new(x, yl, zf + 37), 8, EC.casing, true)
	mbox(m, "LPSplitFlange", x - 4.2, x + 4.2, yl - 0.12, yl + 0.12, zf + 23, zf + 37, EC.casingDark)
	mbox(m, "LPExhaustTrunk", x - 3.2, x + 3.2, F + 0.6, yl - 2, zf + 24, zf + 36, EC.casingDark, nil, true)
	for _, z in ipairs({ zf + 26, zf + 30, zf + 34 }) do
		mcyl(m, "LPRib", Vector3.new(x, yl, z - 0.15), Vector3.new(x, yl, z + 0.15), 8.3, EC.casingDark)
	end
	-- HP -> LP crossover and main steam in from the reactor room forward
	mpipe(m, "Crossover", {
		Vector3.new(x, yh + 2.4, zf + 15), Vector3.new(x, F + 11, zf + 15),
		Vector3.new(x, F + 11, zf + 30), Vector3.new(x, yl + 3.9, zf + 30),
	}, 1.6, EC.steam, { bands = EC.casingDark })
	local xs = x + 2.8
	mpipe(m, "MainSteam", {
		Vector3.new(xs, F + 13, zf + 0.9), Vector3.new(xs, F + 13, zf + 12),
		Vector3.new(xs, yh + 3.2, zf + 12), Vector3.new(x + 1.2, yh + 2.3, zf + 12),
	}, 1.4, EC.steam, { bands = EC.casingDark })
	mvalve(m, Vector3.new(xs, F + 13, zf + 6), Vector3.new(0, 0, 1), 1.4, EC.red)
	mvalve(m, Vector3.new(xs, F + 9, zf + 12), Vector3.new(0, 1, 0), 1.4, EC.red)
	-- flexible coupling and the main reduction gear
	mcyl(m, "Coupling", Vector3.new(x, F + 4.5, zf + 37), Vector3.new(x, F + 4.5, zf + 40), 2.0, EC.casingDark, true)
	mbox(m, "ReductionGear", x - 5, x + 5, F + 0.6, F + 9.5, zf + 40, zf + 54, EC.gear, nil, true)
	mbox(m, "GearHood", x - 4, x + 4, F + 9.5, F + 11, zf + 41.5, zf + 52.5, EC.gear, nil, true)
	for _, z in ipairs({ zf + 43, zf + 47, zf + 51 }) do
		mbox(m, "InspectionCover", x - 1.4, x + 1.4, F + 11, F + 11.2, z - 0.9, z + 0.9, EC.casingDark)
	end
	for _, s in ipairs({ -1, 1 }) do
		mbox(m, "GearFlange", x + s * 5 - 0.1, x + s * 5 + 0.1, F + 0.6, F + 9.5, zf + 40, zf + 54, EC.casingDark)
	end
	mbox(m, "GearNameplate", x - 5.06, x - 5.0, F + 6, F + 7, zf + 45, zf + 49, Color3.fromRGB(180, 150, 70))
	mbox(m, "GearNameplate", x + 5.0, x + 5.06, F + 6, F + 7, zf + 45, zf + 49, Color3.fromRGB(180, 150, 70))
	-- lube oil lines along the gear
	mcyl(m, "LubeLine", Vector3.new(x - 5.3, F + 2, zf + 38), Vector3.new(x - 5.3, F + 2, zf + 54), 0.4, EC.lube)
	mcyl(m, "LubeLine", Vector3.new(x + 5.3, F + 2, zf + 38), Vector3.new(x + 5.3, F + 2, zf + 54), 0.4, EC.lube)
	-- line shaft aft through the bulkhead, on bearings, with guard rails
	local ys = F + 3.2
	mcyl(m, "LineShaft", Vector3.new(x, ys, zf + 54), Vector3.new(x, ys, za - 0.8), 1.8, EC.shaft, true, MAT.metal)
	local z = zf + 58
	while z < za - 3 do
		mbox(m, "LineShaftBearing", x - 1.4, x + 1.4, F, ys + 0.3, z - 0.6, z + 0.6, EC.casingDark, nil, true)
		mbox(m, "BearingCap", x - 1.2, x + 1.2, ys + 0.3, ys + 1.3, z - 0.5, z + 0.5, EC.casingDark)
		z = z + 7
	end
	for _, s in ipairs({ -1, 1 }) do
		local xr = x + s * 2.4
		mbox(m, "ShaftGuardRail", xr - 0.06, xr + 0.06, F + 3.3, F + 3.42, zf + 55, za - 1.2, EC.yellow)
		mbox(m, "ShaftGuardRail", xr - 0.06, xr + 0.06, F + 1.8, F + 1.92, zf + 55, za - 1.2, EC.yellow)
		local zp = zf + 55
		while zp <= za - 1.2 do
			mbox(m, "ShaftGuardPost", xr - 0.08, xr + 0.08, F, F + 3.42, zp - 0.08, zp + 0.08, EC.yellow, nil, true)
			zp = zp + 4.5
		end
	end
	-- inspection platform along the gear on the walkway side, ladder at the aft end
	local xp0 = x - condSide * 5.1
	local xp1 = x - condSide * 7.1
	local px0, px1 = math.min(xp0, xp1), math.max(xp0, xp1)
	local py = F + 6
	mbox(m, "GearPlatform", px0, px1, py - 0.15, py, zf + 40, zf + 54, Color3.fromRGB(120, 124, 128), MAT.paint, true)
	for zz = zf + 41, zf + 53, 4 do
		mbox(m, "PlatformBracket", px0, px1, py - 0.6, py - 0.15, zz - 0.12, zz + 0.12, EC.skid)
	end
	local xr = xp1
	mbox(m, "PlatformRail", xr - 0.06, xr + 0.06, py + 3.0, py + 3.12, zf + 40, zf + 54, EC.yellow)
	mbox(m, "PlatformMidRail", xr - 0.05, xr + 0.05, py + 1.5, py + 1.6, zf + 40, zf + 54, EC.yellow)
	for zz = zf + 40, zf + 54, 3.5 do
		mbox(m, "PlatformPost", xr - 0.07, xr + 0.07, py, py + 3.12, zz - 0.07, zz + 0.07, EC.yellow)
	end
	mbox(m, "PlatformEndRail", px0, px1, py + 3.0, py + 3.12, zf + 39.94, zf + 40.06, EC.yellow)
	-- vertical ladder at the aft end of the platform
	local lx = (px0 + px1) / 2
	for _, s in ipairs({ -0.55, 0.55 }) do
		mbox(m, "PlatformLadderStile", lx + s - 0.06, lx + s + 0.06, F, py + 3.1, zf + 54.6, zf + 54.75, EC.yellow)
	end
	for yy = F + 0.9, py - 0.1, 0.95 do
		mbox(m, "PlatformLadderRung", lx - 0.55, lx + 0.55, yy - 0.05, yy + 0.05, zf + 54.6, zf + 54.75, EC.yellow)
	end
	-- gauge board on the walkway side of the LP turbine
	local xg = x - condSide * 4.6
	gaugeBoard(m, xg, F + 3, zf + 30, -condSide, 4)
	msign(m, "ShaftLabel", Vector3.new(x - condSide * 5.07, F + 8, zf + 47), Vector3.new(-condSide, 0, 0), 4, 1, "MRG  SHAFT " .. shaft, EC.yellow, Color3.fromRGB(16, 16, 18))
	commit(m, report, "shaft" .. shaft)

	-- main condenser beside the LP turbine (outboard), own machine: it is
	-- left out where the hull is too narrow
	local c = newMachine(fold, "MainCondenser" .. shaft)
	local xc = x + condSide * 7.3
	mcyl(c, "Condenser", Vector3.new(xc, F + 3.2, zf + 24), Vector3.new(xc, F + 3.2, zf + 37), 5, EC.casing, true)
	mcyl(c, "CondenserHead", Vector3.new(xc, F + 3.2, zf + 23.4), Vector3.new(xc, F + 3.2, zf + 24), 5.4, EC.casingDark, true)
	mcyl(c, "CondenserHead", Vector3.new(xc, F + 3.2, zf + 37), Vector3.new(xc, F + 3.2, zf + 37.6), 5.4, EC.casingDark, true)
	for _, z in ipairs({ zf + 26, zf + 35 }) do
		mbox(c, "CondenserSaddle", xc - 2, xc + 2, F, F + 1.6, z - 0.4, z + 0.4, EC.skid, nil, true)
	end
	mpipe(c, "CirculatingWater", {
		Vector3.new(xc, F + 3.2, zf + 23.4), Vector3.new(xc, F + 3.2, zf + 20.5),
		Vector3.new(xc, TOP - 1.0, zf + 20.5), Vector3.new(xc, TOP - 1.0, zf + 16),
	}, 1.6, EC.seawater)
	mvalve(c, Vector3.new(xc, F + 7, zf + 20.5), Vector3.new(0, 1, 0), 1.6, EC.seawater)
	commit(c, report, "shaft" .. shaft)
end

local function throttleStation(fold, zf, plant, report)
	local m = newMachine(fold, "ThrottleStation" .. plant)
	local x0, x1 = -6.4, -3.2 -- console back to the machinery, front faces -X (walkway)
	local z0, z1 = zf + 38, zf + 50
	mbox(m, "ThrottleConsole", x0, x1, F, F + 3.4, z0, z1, EC.console, nil, true)
	mbox(m, "ConsoleDesk", x0 - 0.5, x1, F + 3.4, F + 3.6, z0, z1, EC.consoleDark, nil, true)
	mbox(m, "ScreenBridge", x0 + 0.4, x1 - 0.6, F + 3.6, F + 7.4, z0 + 0.2, z1 - 0.2, EC.consoleDark, nil, true)
	-- two shafts: ahead / astern throttle wheels for each
	for k, z in ipairs({ z0 + 3, z1 - 3 }) do
		local sh = (plant - 1) * 2 + k
		mcyl(m, "AheadThrottle", Vector3.new(x0 - 0.1, F + 2.4, z - 1.1), Vector3.new(x0 - 0.35, F + 2.4, z - 1.1), 1.7, EC.green)
		mcyl(m, "AsternThrottle", Vector3.new(x0 - 0.1, F + 2.4, z + 1.1), Vector3.new(x0 - 0.35, F + 2.4, z + 1.1), 1.7, EC.red)
		mcyl(m, "WheelHub", Vector3.new(x0 - 0.1, F + 2.4, z - 1.1), Vector3.new(x0 - 0.5, F + 2.4, z - 1.1), 0.35, EC.black)
		mcyl(m, "WheelHub", Vector3.new(x0 - 0.1, F + 2.4, z + 1.1), Vector3.new(x0 - 0.5, F + 2.4, z + 1.1), 0.35, EC.black)
		mscreen(m, "PropulsionScreen", Vector3.new(x0 + 0.33, F + 5.5, z), Vector3.new(-1, 0, 0), 4.2, 3.0, "propulsion", "SHAFT " .. sh, { Plant = plant, Shaft = sh })
	end
	-- engine order telegraph repeater on a post at the console end
	mcyl(m, "TelegraphPost", Vector3.new(x0 + 0.6, F, z1 + 1.2), Vector3.new(x0 + 0.6, F + 3.6, z1 + 1.2), 0.4, EC.console, true)
	mcyl(m, "Telegraph", Vector3.new(x0 + 0.3, F + 4.6, z1 + 1.2), Vector3.new(x0 + 0.9, F + 4.6, z1 + 1.2), 2.0, Color3.fromRGB(150, 112, 52))
	mcyl(m, "TelegraphDial", Vector3.new(x0 + 0.25, F + 4.6, z1 + 1.2), Vector3.new(x0 + 0.3, F + 4.6, z1 + 1.2), 1.7, EC.gauge)
	msign(m, "StationSign", Vector3.new(x0 + 0.35, F + 7.9, (z0 + z1) / 2), Vector3.new(-1, 0, 0), 6, 0.8, "THROTTLE STATION  -  PLANT " .. plant, EC.consoleDark, Color3.fromRGB(240, 240, 236))
	if commit(m, report) then
		decor(block(fold, "RubberMat", WALK1 - 1.6, x0 - 0.05, F, F + 0.05, z0, z1, EC.black, MAT.paint))
	end
end

local function mainMachinery(fold, zf, za, plant, report)
	shaftLine(fold, 18, zf, za, plant * 2 - 1, 1, report)
	shaftLine(fold, -30, zf, za, plant * 2, -1, report)
	throttleStation(fold, zf, plant, report)
	pumpSet(fold, "LubeOilPump", -8.6, -4.6, zf + 56, zf + 62, EC.lube, report)
	pumpSet(fold, "LubeOilPump", -8.6, -4.6, zf + 64, zf + 70, EC.lube, report)
	pumpSet(fold, "MainFeedPump", -8.6, -4.6, zf + 4, zf + 11, EC.steam, report)
end

-- ------------------------------------------------------------ reactor room

local function steamGenerator(m, x, z, label)
	mcyl(m, "SteamGenerator", Vector3.new(x, F, z), Vector3.new(x, F + 9, z), 5.5, EC.primary, true)
	mcyl(m, "SGSteamDrum", Vector3.new(x, F + 9, z), Vector3.new(x, F + 14.4, z), 6.6, EC.primary, true)
	mcyl(m, "SGCone", Vector3.new(x, F + 8.6, z), Vector3.new(x, F + 9.2, z), 6.2, EC.casingDark)
	mcyl(m, "SGSkirt", Vector3.new(x, F, z), Vector3.new(x, F + 0.8, z), 6.2, EC.skid, true)
	mpipe(m, "SGSteamOutlet", { Vector3.new(x, F + 14.4, z), Vector3.new(x, F + 15.2, z), Vector3.new(x - 3.6, F + 15.2, z) }, 1.0, EC.steam)
	for _, y in ipairs({ F + 3, F + 6, F + 11, F + 13 }) do
		mcyl(m, "SGBand", Vector3.new(x, y - 0.1, z), Vector3.new(x, y + 0.1, z), (y > F + 9) and 6.8 or 5.7, EC.casingDark)
	end
end

local function reactorRoom(fold, zf, za, plant, report)
	local zc = zf + 40
	-- reactor shield tank, head and control rod drives
	local r = newMachine(fold, "Reactor" .. plant)
	local xr = 18
	mcyl(r, "ShieldTank", Vector3.new(xr, F, zc), Vector3.new(xr, F + 12.5, zc), 14, EC.shield, true)
	mcyl(r, "ShieldTankBase", Vector3.new(xr, F, zc), Vector3.new(xr, F + 0.6, zc), 14.8, EC.skid, true)
	for _, y in ipairs({ F + 3, F + 6.5, F + 10 }) do
		mcyl(r, "ShieldBand", Vector3.new(xr, y - 0.12, zc), Vector3.new(xr, y + 0.12, zc), 14.3, EC.casingDark)
	end
	mcyl(r, "ReactorHead", Vector3.new(xr, F + 12.5, zc), Vector3.new(xr, F + 14, zc), 9, EC.casingDark, true)
	for i = -1, 1 do
		for j = -1, 1 do
			mcyl(r, "RodDrive", Vector3.new(xr + i * 1.8, F + 14, zc + j * 1.8), Vector3.new(xr + i * 1.8, F + 15.8, zc + j * 1.8), 0.55, EC.steam)
		end
	end
	mcyl(r, "HeadCable", Vector3.new(xr - 4, F + 14, zc), Vector3.new(xr - 4, F + 15.9, zc), 0.3, EC.black)
	-- radiation signs on the tank (facing the walkway, -X)
	msign(r, "RadiationSign", Vector3.new(xr - 7.06, F + 8.2, zc), Vector3.new(-1, 0, 0), 5, 1.5, "CAUTION  RADIATION AREA", EC.yellow, EC.magenta)
	msign(r, "ReactorPlate", Vector3.new(xr - 7.06, F + 5.6, zc), Vector3.new(-1, 0, 0), 4, 0.8, "REACTOR PLANT  " .. plant, EC.consoleDark, Color3.fromRGB(240, 240, 236))
	local grp = "plant" .. plant
	commit(r, report, grp)

	-- steam generators fore and aft of the reactor, with coolant pumps and loops
	for k, dz in ipairs({ -24, 24 }) do
		local m = newMachine(fold, "SteamGenerator" .. plant .. string.char(64 + k))
		local z = zc + dz
		steamGenerator(m, xr, z)
		local zl = zc + (dz > 0 and 7 or -7)
		local sgn = (dz > 0) and 1 or -1
		mpipe(m, "HotLeg", { Vector3.new(xr, F + 4.2, z - sgn * 2.8), Vector3.new(xr, F + 4.2, zl) }, 2.0, EC.primary)
		mpipe(m, "ColdLeg", {
			Vector3.new(xr + 2.0, F + 2.2, z - sgn * 2.3), Vector3.new(xr + 2.6, F + 2.2, z - sgn * 4.5),
			Vector3.new(xr + 2.6, F + 2.2, zl + sgn * 0.9),
		}, 1.4, EC.primary)
		-- reactor coolant pump on the walkway side of the generator
		local xp, zp = xr - 6, z
		mcyl(m, "CoolantPump", Vector3.new(xp, F, zp), Vector3.new(xp, F + 3.2, zp), 2.4, EC.casingDark, true)
		mcyl(m, "CoolantPumpMotor", Vector3.new(xp, F + 3.2, zp), Vector3.new(xp, F + 6.2, zp), 2.0, EC.motor, true)
		mcyl(m, "PumpSuction", Vector3.new(xp, F + 1.8, zp), Vector3.new(xr - 2.7, F + 1.8, zp), 1.2, EC.primary)
		commit(m, report, grp)
	end

	-- two more generators on the port side, loops overhead across the walkway
	for k, dz in ipairs({ -12, 12 }) do
		local m = newMachine(fold, "SteamGenerator" .. plant .. string.char(66 + k))
		local x, z = -30, zc + dz
		steamGenerator(m, x, z)
		commit(m, report, grp)
		local loop = newMachine(fold, "CrossoverLoop" .. plant .. k)
		mpipe(loop, "CrossLoop", {
			Vector3.new(x, F + 15.6, z), Vector3.new(x + 3.5, F + 15.6, z),
			Vector3.new(xr - 4.5, F + 15.6, z), Vector3.new(xr - 4.5, F + 12.8, z),
		}, 1.6, EC.primary, { radius = 2.2 })
		local saved = TOP
		TOP = -13.2
		commit(loop, report, grp)
		TOP = saved
	end

	-- pressurizer between the walkway and the ladder
	local pz = newMachine(fold, "Pressurizer" .. plant)
	mcyl(pz, "Pressurizer", Vector3.new(-5.5, F + 0.8, zc + 14), Vector3.new(-5.5, F + 12, zc + 14), 3.6, EC.primary, true)
	mcyl(pz, "PressurizerSkirt", Vector3.new(-5.5, F, zc + 14), Vector3.new(-5.5, F + 0.8, zc + 14), 3.2, EC.skid, true)
	mcyl(pz, "PressurizerHeaters", Vector3.new(-5.5, F + 0.8, zc + 14), Vector3.new(-5.5, F + 1.6, zc + 14), 3.9, EC.casingDark)
	mpipe(pz, "SurgeLine", {
		Vector3.new(-5.5, F + 12, zc + 14), Vector3.new(-5.5, F + 15, zc + 14),
		Vector3.new(xr - 4.5, F + 15, zc + 14), Vector3.new(xr - 4.5, F + 15, zc + 7.2),
	}, 0.8, EC.primary)
	local saved = TOP
	TOP = -13.2
	commit(pz, report, grp)
	TOP = saved

	-- reactor plant control panel facing the walkway
	local cp = newMachine(fold, "ReactorPanel" .. plant)
	local x0, x1 = -6.4, -3.2
	local z0, z1 = zf + 62, zf + 74
	mbox(cp, "PlantPanel", x0, x1, F, F + 3.4, z0, z1, EC.console, nil, true)
	mbox(cp, "PanelDesk", x0 - 0.5, x1, F + 3.4, F + 3.6, z0, z1, EC.consoleDark, nil, true)
	mbox(cp, "ScreenBridge", x0 + 0.4, x1 - 0.6, F + 3.6, F + 7.4, z0 + 0.2, z1 - 0.2, EC.consoleDark, nil, true)
	mscreen(cp, "ReactorScreen", Vector3.new(x0 + 0.33, F + 5.5, z0 + 3), Vector3.new(-1, 0, 0), 4.6, 3.0, "reactor", "REACTOR PLANT " .. plant, { Plant = plant })
	mscreen(cp, "SteamScreen", Vector3.new(x0 + 0.33, F + 5.5, z1 - 3), Vector3.new(-1, 0, 0), 4.6, 3.0, "steam", "STEAM GENERATORS " .. plant, { Plant = plant })
	-- scram switch under a guard, alarm lamps along the desk
	mbox(cp, "ScramGuard", x0 - 0.55, x0 - 0.1, F + 3.6, F + 4.0, z0 + 5.4, z0 + 6.6, EC.yellow)
	mbox(cp, "ScramButton", x0 - 0.45, x0 - 0.2, F + 3.6, F + 3.9, z0 + 5.7, z0 + 6.3, EC.red, MAT.neon)
	for i = 0, 7 do
		mbox(cp, "AlarmLamp", x0 - 0.06, x0 - 0.01, F + 2.6, F + 2.9, z0 + 1 + i * 1.3, z0 + 1.4 + i * 1.3, (i % 3 == 0) and EC.yellow or EC.green, MAT.neon)
	end
	msign(cp, "PanelSign", Vector3.new(x0 + 0.35, F + 7.9, (z0 + z1) / 2), Vector3.new(-1, 0, 0), 6, 0.8, "REACTOR PLANT CONTROL  -  " .. plant, EC.consoleDark, Color3.fromRGB(240, 240, 236))
	if commit(cp, report) then
		decor(block(fold, "RubberMat", WALK1 - 1.6, x0 - 0.6, F, F + 0.05, z0, z1, EC.black, MAT.paint))
	end

	-- radiation boundary along the walkway side of the plant
	stanchionLine(fold, 8.5, zf + 4, zf + 15, report)
	stanchionLine(fold, 8.5, zf + 29, za - 4, report)
end

-- ------------------------------------------------------------ aux machinery

local function sstg(fold, x, z0, name, report)
	local m = newMachine(fold, name)
	local y = F + 3.4
	mbox(m, "SSTGSkid", x - 3.5, x + 3.5, F, F + 0.6, z0, z0 + 25, EC.skid, nil, true)
	mcyl(m, "SSTGTurbine", Vector3.new(x, y, z0 + 1), Vector3.new(x, y, z0 + 9), 4.4, EC.casing, true)
	mcyl(m, "TurbineEnd", Vector3.new(x, y, z0 + 0.4), Vector3.new(x, y, z0 + 1), 3.2, EC.casingDark, true)
	mbox(m, "SSTGGear", x - 2.4, x + 2.4, F + 0.6, F + 5.6, z0 + 9, z0 + 12.5, EC.gear, nil, true)
	mbox(m, "Generator", x - 3, x + 3, F + 0.6, F + 6.6, z0 + 13, z0 + 22, EC.electric, nil, true)
	for k = 0, 4 do
		local z = z0 + 13.8 + k * 1.8
		mbox(m, "GeneratorVent", x - 3.04, x + 3.04, F + 4.8, F + 5.8, z, z + 0.9, EC.black)
	end
	mcyl(m, "Exciter", Vector3.new(x, F + 3.6, z0 + 22), Vector3.new(x, F + 3.6, z0 + 24.5), 2.6, EC.electric, true)
	mpipe(m, "SteamInlet", {
		Vector3.new(x, y + 2.2, z0 + 5), Vector3.new(x, TOP - 1.0, z0 + 5), Vector3.new(x - 4.5, TOP - 1.0, z0 + 5),
	}, 1.2, EC.steam, { bands = EC.casingDark })
	mvalve(m, Vector3.new(x, F + 8.5, z0 + 5), Vector3.new(0, 1, 0), 1.2, EC.red)
	mbox(m, "GeneratorPlate", x - 3.06, x - 3.0, F + 2.4, F + 3.6, z0 + 15, z0 + 19, Color3.fromRGB(180, 150, 70))
	msign(m, "SSTGSign", Vector3.new(x - 3.08, F + 7.4, z0 + 17.5), Vector3.new(-1, 0, 0), 5, 0.9, name:upper(), EC.yellow, Color3.fromRGB(16, 16, 18))
	commit(m, report)
end

local function airCompressor(fold, x, z, report)
	local m = newMachine(fold, "AirCompressor")
	mcyl(m, "AirReceiver", Vector3.new(x - 3, F, z), Vector3.new(x - 3, F + 7.5, z), 3.0, EC.casing, true)
	mbox(m, "CompressorSkid", x - 1.2, x + 2.6, F, F + 0.5, z - 3, z + 3, EC.skid, nil, true)
	mbox(m, "Compressor", x - 0.8, x + 2.2, F + 0.5, F + 3.6, z - 2.5, z + 0.5, EC.casingDark, nil, true)
	mcyl(m, "CompressorMotor", Vector3.new(x + 0.7, F + 2, z + 0.5), Vector3.new(x + 0.7, F + 2, z + 2.8), 2.0, EC.motor, true)
	mpipe(m, "AirLine", {
		Vector3.new(x - 3, F + 7.5, z), Vector3.new(x - 3, TOP - 1.0, z), Vector3.new(x - 3, TOP - 1.0, z + 4),
	}, 0.6, Color3.fromRGB(80, 84, 88))
	mcyl(m, "ReliefValve", Vector3.new(x - 3, F + 7.5, z + 0.8), Vector3.new(x - 3, F + 8.3, z + 0.8), 0.4, EC.red)
	commit(m, report)
end

local function distiller(fold, x, z0, report)
	local m = newMachine(fold, "DistillingUnit")
	for _, y in ipairs({ F + 2.6, F + 7.0 }) do
		mcyl(m, "Evaporator", Vector3.new(x, y, z0), Vector3.new(x, y, z0 + 16), 4.0, EC.casing, true)
	end
	for _, z in ipairs({ z0 + 1, z0 + 15 }) do
		mbox(m, "DistillerFrame", x - 2.3, x + 2.3, F, F + 9, z - 0.3, z + 0.3, EC.skid, nil, true)
	end
	mcyl(m, "BrineLine", Vector3.new(x + 2.2, F + 1.2, z0 + 2), Vector3.new(x + 2.2, F + 1.2, z0 + 14), 0.5, EC.seawater)
	mcyl(m, "FreshWater", Vector3.new(x - 2.2, F + 5, z0 + 3), Vector3.new(x - 2.2, F + 5, z0 + 13), 0.5, Color3.fromRGB(44, 72, 150))
	msign(m, "DistillerSign", Vector3.new(x + 2.4, F + 9.8, z0 + 8), Vector3.new(1, 0, 0), 5, 0.8, "DISTILLING UNIT", EC.yellow, Color3.fromRGB(16, 16, 18))
	commit(m, report)
end

local function switchboard(fold, zf, plant, report)
	local m = newMachine(fold, "MainSwitchboard" .. plant)
	local x0, x1 = -8.6, -6.2 -- fronts face the walkway (-X)
	local z0, z1 = zf + 36, zf + 62
	local n = math.floor((z1 - z0) / 2.2)
	for k = 0, n - 1 do
		local z = z0 + k * 2.2
		mbox(m, "SwitchboardSection", x0, x1, F, F + 7, z + 0.03, z + 2.17, EC.electric, nil, true)
		mbox(m, "MeterPanel", x0 - 0.04, x0, F + 4.6, F + 6.2, z + 0.3, z + 1.9, EC.black)
		mcyl(m, "Meter", Vector3.new(x0 - 0.04, F + 5.4, z + 0.75), Vector3.new(x0 - 0.1, F + 5.4, z + 0.75), 0.6, EC.gauge)
		mcyl(m, "Meter", Vector3.new(x0 - 0.04, F + 5.4, z + 1.45), Vector3.new(x0 - 0.1, F + 5.4, z + 1.45), 0.6, EC.gauge)
		mbox(m, "BreakerHandle", x0 - 0.2, x0, F + 3.2, F + 3.8, z + 0.9, z + 1.3, EC.black)
		mbox(m, "BreakerLamp", x0 - 0.06, x0, F + 4.1, F + 4.3, z + 0.95, z + 1.25, (k % 4 == 0) and EC.red or EC.green, MAT.neon)
	end
	mbox(m, "ScreenBridge", x0 + 0.2, x1, F + 7, F + 10, z0 + 4, z1 - 4, EC.consoleDark, nil, true)
	mscreen(m, "ElectricalScreen", Vector3.new(x0 + 0.13, F + 8.5, z0 + 8), Vector3.new(-1, 0, 0), 5, 2.6, "electrical", "ELECTRIC PLANT " .. plant, { Plant = plant })
	mscreen(m, "AuxScreen", Vector3.new(x0 + 0.13, F + 8.5, z1 - 8), Vector3.new(-1, 0, 0), 5, 2.6, "aux", "AUXILIARIES " .. plant, { Plant = plant })
	msign(m, "SwitchboardSign", Vector3.new(x0 - 0.05, F + 7.5, (z0 + z1) / 2), Vector3.new(-1, 0, 0), 7, 0.8, "SHIP SERVICE SWITCHBOARD " .. plant .. "SA", EC.consoleDark, Color3.fromRGB(240, 240, 236))
	if commit(m, report) then
		decor(block(fold, "RubberMat", WALK1 - 1.6, x0 - 0.05, F, F + 0.06, z0, z1, EC.black, MAT.paint))
	end
end

local function auxMachinery(fold, zf, za, plant, report)
	sstg(fold, 18, zf + 6, "SSTG " .. plant .. "A", report)
	sstg(fold, 18, zf + 44, "SSTG " .. plant .. "B", report)
	airCompressor(fold, -28, zf + 10, report)
	airCompressor(fold, -28, zf + 24, report)
	distiller(fold, -30, zf + 38, report)
	pumpSet(fold, "FirePump", -31, -27, zf + 60, zf + 67, EC.fire, report)
	switchboard(fold, zf, plant, report)
end

-- ------------------------------------------------------------ fittings
-- Things every machinery space has on its bulkheads and hull sides. Each is
-- tried at a few spots and goes where it fits.

local function tryPlace(fold, name, spots, build, report, grp)
	for _, s in ipairs(spots) do
		local m = newMachine(fold, name)
		build(m, s)
		if #m.parts > 0 then
			-- try quietly: a miss here is not a skip worth reporting
			local before = report.skipped
			if commit(m, report, grp) then
				return true
			end
			report.skipped = before
			table.remove(report.skippedNames)
		else
			m.model:Destroy()
		end
	end
	return false
end

local function trayRun(fold, x, y, z0, z1, report)
	local runs, start = {}, nil
	local z = z0
	while z <= z1 do
		local blocked = hits({ x - 0.9, y - 0.2, z - 0.5, x + 0.9, y + 0.45, z + 0.5 }, 0)
		if not blocked and not start then
			start = z
		elseif blocked and start then
			table.insert(runs, { start, z - 1 })
			start = nil
		end
		z = z + 1
	end
	if start then
		table.insert(runs, { start, z1 })
	end
	for _, run in ipairs(runs) do
		local a, b = run[1], run[2]
		if b - a >= 3 then
			local m = newMachine(fold, "CableTray")
			mbox(m, "CableTray", x - 0.8, x + 0.8, y - 0.05, y, a, b, Color3.fromRGB(140, 144, 146))
			mbox(m, "TrayCables", x - 0.6, x + 0.6, y, y + 0.25, a, b, Color3.fromRGB(46, 48, 52))
			for _, s in ipairs({ -1, 1 }) do
				mbox(m, "TrayLip", x + s * 0.8 - 0.04, x + s * 0.8 + 0.04, y - 0.05, y + 0.35, a, b, Color3.fromRGB(140, 144, 146))
			end
			local zh = a + 2
			while zh < b - 1 do
				mbox(m, "TrayHanger", x - 0.05, x + 0.05, y, -13.05, zh - 0.05, zh + 0.05, COLOR.dark)
				zh = zh + 6
			end
			local saved = TOP
			TOP = -13.0
			commit(m, report)
			TOP = saved
		end
	end
end

local function bayFittings(fold, zf, za, kind, plant, report)
	local zc = (zf + za) / 2
	local half = math.min(hullInner(-26, zf + 1), hullInner(-26, za - 1)) - 0.6
	local fwd = zf + 0.76 -- face of the forward bulkhead
	local aft = za - 0.76
	-- diamond plate over the whole deck (decor, under the walkway paint)
	decor(block(fold, "DeckPlating", -half, half, F, F + 0.015, zf + 0.8, za - 0.8, Color3.fromRGB(92, 96, 100), Enum.Material.DiamondPlate))
	-- cable trays along both hull sides
	trayRun(fold, half - 1.2, -16.2, zf + 1.2, za - 1.2, report)
	trayRun(fold, -half + 1.2, -16.2, zf + 1.2, za - 1.2, report)

	-- fire station: red backing, hose rack, valve on the firemain riser
	tryPlace(fold, "FireStation", { -22, -26, -6, 30, 6 }, function(m, x)
		mbox(m, "FireStationPanel", x - 1.4, x + 1.4, F + 1.8, F + 7.4, fwd, fwd + 0.08, EC.red)
		mcyl(m, "HoseRack", Vector3.new(x, F + 4.8, fwd + 0.1), Vector3.new(x, F + 4.8, fwd + 0.7), 2.2, EC.red)
		mcyl(m, "HoseCoil", Vector3.new(x, F + 4.8, fwd + 0.15), Vector3.new(x, F + 4.8, fwd + 0.6), 2.0, Color3.fromRGB(220, 220, 210))
		mpipe(m, "FireRiser", { Vector3.new(x + 1.0, F + 0.2, fwd + 0.4), Vector3.new(x + 1.0, F + 2.6, fwd + 0.4), Vector3.new(x + 0.3, F + 2.6, fwd + 0.4) }, 0.5, EC.fire)
		mvalve(m, Vector3.new(x + 1.0, F + 1.4, fwd + 0.4), Vector3.new(0, 1, 0), 0.5, EC.red)
		mbox(m, "Nozzle", x - 0.2, x + 0.2, F + 2.3, F + 3.1, fwd + 0.1, fwd + 0.45, Color3.fromRGB(150, 112, 52))
		msign(m, "FireStationSign", Vector3.new(x, F + 7.0, fwd + 0.1), Vector3.new(0, 0, 1), 2.6, 0.6, "FIRE STATION " .. plant .. "-" .. math.floor(-zf / 10), EC.red, Color3.fromRGB(240, 240, 236))
	end, report)

	-- repair (damage control) locker
	tryPlace(fold, "RepairLocker", { -30, 26, -34, 32, 22 }, function(m, x)
		mbox(m, "RepairLocker", x - 1.6, x + 1.6, F, F + 6.2, fwd, fwd + 1.5, EC.red, MAT.paint, true)
		mbox(m, "LockerDoorLine", x - 0.02, x + 0.02, F + 0.3, F + 6.0, fwd + 1.5, fwd + 1.53, COLOR.dark)
		for _, s in ipairs({ -0.35, 0.35 }) do
			mbox(m, "LockerHandle", x + s - 0.05, x + s + 0.05, F + 2.8, F + 3.6, fwd + 1.5, fwd + 1.6, EC.shaft)
		end
		msign(m, "RepairLockerSign", Vector3.new(x, F + 5.2, fwd + 1.53), Vector3.new(0, 0, 1), 2.6, 0.9, "DC REPAIR LOCKER", EC.yellow, EC.red)
		mbox(m, "Extinguisher", x + 2.0, x + 2.6, F + 0.2, F + 2.4, fwd + 0.1, fwd + 0.7, EC.red)
	end, report)

	-- sound-powered phone, battle lantern and eyewash beside the aft door
	tryPlace(fold, "PhoneStation", { -9.2, -19.5, -8.4 }, function(m, x)
		mbox(m, "PhoneBox", x - 0.4, x + 0.4, F + 4, F + 5.1, aft - 0.35, aft, COLOR.dark)
		mbox(m, "Handset", x - 0.12, x + 0.12, F + 4.15, F + 4.95, aft - 0.5, aft - 0.35, EC.black)
		mbox(m, "BattleLantern", x - 0.35, x + 0.35, F + 6.2, F + 6.9, aft - 0.55, aft, EC.yellow)
		mbox(m, "LanternLens", x - 0.25, x + 0.25, F + 6.3, F + 6.8, aft - 0.58, aft - 0.55, Color3.fromRGB(255, 244, 214), MAT.neon)
		msign(m, "PhoneSign", Vector3.new(x, F + 5.5, aft - 0.02), Vector3.new(0, 0, -1), 1.4, 0.35, "JV CIRCUIT", EC.consoleDark, Color3.fromRGB(240, 240, 236))
	end, report)
	tryPlace(fold, "EyewashStation", { -21, -24, -7.5, 8 }, function(m, x)
		mbox(m, "EyewashBowl", x - 0.6, x + 0.6, F + 3.2, F + 3.6, aft - 1.0, aft, Color3.fromRGB(40, 160, 70))
		mcyl(m, "EyewashPipe", Vector3.new(x, F, aft - 0.3), Vector3.new(x, F + 3.2, aft - 0.3), 0.25, Color3.fromRGB(40, 160, 70))
		msign(m, "EyewashSign", Vector3.new(x, F + 5.4, aft - 0.02), Vector3.new(0, 0, -1), 1.6, 0.9, "EMERGENCY EYEWASH", Color3.fromRGB(40, 160, 70), Color3.fromRGB(240, 240, 236))
	end, report)

	-- valve manifold on the aft bulkhead (stbd side)
	tryPlace(fold, "ValveManifold", { 22, 14, -32 }, function(m, x0)
		local y = F + 4.2
		local z = aft - 1.0
		local names = { "FIREMAIN", "SEAWATER", "LUBE OIL", "FEED", "DRAIN" }
		local colors = { EC.fire, EC.seawater, EC.lube, EC.steam, COLOR.dark }
		mpipe(m, "ManifoldHeader", { Vector3.new(x0, y, z), Vector3.new(x0 + 10, y, z) }, 0.9, EC.casingDark)
		for i = 1, 5 do
			local x = x0 + 1 + (i - 1) * 2
			mpipe(m, "ManifoldBranch", { Vector3.new(x, y, z), Vector3.new(x, y + 2.4, z), Vector3.new(x, y + 2.4, aft - 0.1) }, 0.45, colors[i])
			mvalve(m, Vector3.new(x, y + 1.2, z), Vector3.new(0, 1, 0), 0.45, colors[i])
			msign(m, "ManifoldLabel", Vector3.new(x, y - 1.0, z - 0.1), Vector3.new(0, 0, -1), 1.7, 0.35, names[i], colors[i], Color3.fromRGB(240, 240, 236))
		end
		for _, x in ipairs({ x0 + 0.5, x0 + 9.5 }) do
			mbox(m, "ManifoldSupport", x - 0.15, x + 0.15, F, y - 0.45, z - 0.15, z + 0.15, EC.skid)
		end
	end, report)

	-- workbench (aux + machinery rooms) and drums of lube oil on a spill pallet
	if kind ~= "reactor" then
		tryPlace(fold, "Workbench", { { 27, fwd }, { -36, fwd }, { 27, aft - 2.5 } }, function(m, s)
			local x, z0 = s[1], s[2]
			local z1 = z0 + 2.4
			if z0 > zc then
				z0, z1 = aft - 2.4, aft
			end
			mbox(m, "BenchTop", x - 3, x + 3, F + 2.85, F + 3.05, z0, z1, Color3.fromRGB(80, 56, 36), MAT.paint, true)
			mbox(m, "BenchCabinet", x - 2.9, x + 2.9, F, F + 2.85, z0 + 0.1, z1 - 0.1, Color3.fromRGB(168, 174, 176), MAT.paint, true)
			mbox(m, "Vise", x + 1.8, x + 2.5, F + 3.05, F + 3.55, (z0 + z1) / 2 - 0.35, (z0 + z1) / 2 + 0.35, EC.motor)
			local zw = (z0 < zc) and fwd or aft
			local zb0, zb1 = math.min(zw, zw + ((z0 < zc) and 0.08 or -0.08)), math.max(zw, zw + ((z0 < zc) and 0.08 or -0.08))
			mbox(m, "ToolBoard", x - 2.8, x + 2.8, F + 3.6, F + 6, zb0, zb1, Color3.fromRGB(190, 170, 130))
			for i = 0, 8 do
				local tx = x - 2.3 + i * 0.58
				local th = 0.5 + (i % 3) * 0.3
				local zt = (z0 < zc) and (zw + 0.1) or (zw - 0.1)
				mbox(m, "Tool", tx - 0.06, tx + 0.06, F + 5.6 - th, F + 5.6, zt - 0.04, zt + 0.04, (i % 4 == 0) and EC.red or COLOR.dark)
			end
		end, report)
		tryPlace(fold, "OilDrums", { { 30, zc + 6 }, { -36, zc - 10 }, { 28, zc - 14 }, { -34, zc + 14 } }, function(m, s)
			local x, z = s[1], s[2]
			mbox(m, "SpillPallet", x - 1.6, x + 1.6, F, F + 0.6, z - 1.6, z + 1.6, EC.yellow, MAT.paint, true)
			for _, dx in ipairs({ -0.75, 0.75 }) do
				for _, dz in ipairs({ -0.75, 0.75 }) do
					mcyl(m, "OilDrum", Vector3.new(x + dx, F + 0.6, z + dz), Vector3.new(x + dx, F + 3.4, z + dz), 1.35, (dx > 0) and EC.lube or Color3.fromRGB(44, 80, 150), true)
					mcyl(m, "DrumRib", Vector3.new(x + dx, F + 1.5, z + dz), Vector3.new(x + dx, F + 1.6, z + dz), 1.42, COLOR.dark)
				end
			end
		end, report)
	end
end

-- ------------------------------------------------------------ the pass

return function(ctx)
	local report = { machines = 0, parts = 0, skipped = 0, skippedNames = {} }
	OB = {}
	local zMin, zMax = STATIONS[2], STATIONS[8]
	for _, part in ipairs(ctx.model:GetDescendants()) do
		if part:IsA("BasePart") and (part.Transparency or 0) < 1 then
			local b = aabb(part)
			local name = part.Name
			-- the hold's own shell (bulkheads, liner, hull, keel) is handled by the
			-- hull check and the bay limits, not as an obstacle
			if b[2] < -13 and b[5] > F + 0.05 and b[6] > zMin and b[3] < zMax
				and name ~= "HoldBulkhead" and name ~= "HoldLiner" and name ~= "HullPlate" and name ~= "HullKeel" and name ~= "HoldDeck" then
				table.insert(OB, b)
			end
		end
	end
	-- keep the walkway, the ladder foot and the doors clear
	for i = 2, 7 do
		local zf, za = STATIONS[i], STATIONS[i + 1]
		table.insert(OB, { WALK0, F + 0.06, zf, WALK1, F + 8, za }) -- door to door (head room)
		table.insert(OB, { -2, F + 0.06, zf + 14, 6, F + 8, zf + 28 }) -- ladder from the 4th deck
		table.insert(OB, { WALK1, F + 0.06, zf + 17, 6, F + 7, zf + 24 }) -- ladder <-> walkway
	end

	local fold = Instance.new("Folder")
	fold.Name = "EngineRooms"
	fold.Parent = ctx.folders.Hold
	local plan = {
		[2] = { auxMachinery, 1 },
		[3] = { reactorRoom, 1 },
		[4] = { mainMachinery, 1 },
		[5] = { reactorRoom, 2 },
		[6] = { mainMachinery, 2 },
		[7] = { auxMachinery, 2 },
	}
	for i = 2, 7 do
		local zf, za = STATIONS[i], STATIONS[i + 1]
		local roomFold = Instance.new("Folder")
		roomFold.Name = "Bay" .. i
		roomFold.Parent = fold
		local p = plan[i]
		-- the walkway gets red machinery-space deck plate and yellow edges;
		-- these are decor, the walkway blocker above stays
		local deck = block(roomFold, "WalkwayDeckPlate", WALK0, WALK1, F, F + 0.04, zf + 1, za - 1, EC.plate, MAT.paint)
		decor(deck)
		for _, x in ipairs({ WALK0, WALK1 }) do
			decor(block(roomFold, "WalkwayEdge", x - 0.15, x + 0.15, F, F + 0.05, zf + 1, za - 1, EC.yellow, MAT.smooth))
		end
		p[1](roomFold, zf, za, p[2], report)
		bayFittings(roomFold, zf, za, (p[1] == reactorRoom) and "reactor" or "other", p[2], report)
		-- overhead runs: main steam, seawater, lube oil, firemain
		pipeRun(roomFold, "SteamMain", 10, -14.8, zf + 1, za - 1, 1.0, EC.steam, report)
		pipeRun(roomFold, "SeawaterMain", 24, -14.8, zf + 1, za - 1, 0.8, EC.seawater, report)
		pipeRun(roomFold, "LubeOilMain", -24, -14.8, zf + 1, za - 1, 0.6, EC.lube, report)
		pipeRun(roomFold, "Firemain", -33, -14.8, zf + 1, za - 1, 0.8, EC.fire, report)
		-- more light at the quarter points
		if CONFIG.build.interiorLights ~= false then
			for _, x in ipairs({ 10, -24 }) do
				for _, z in ipairs({ zf + 20, za - 20 }) do
					lamp(roomFold, "MachineryLight", Vector3.new(x, -13.2, z), 40, 1.0)
				end
			end
		end
	end
	ctx.engineRooms = report
	print(string.format("[CarrierBuilder] engine rooms: %d machines, %d parts%s", report.machines, report.parts,
		(#report.skippedNames > 0) and (", left out (no room): " .. table.concat(report.skippedNames, ", ")) or ""))
	return report
end

end)()

-- =============================================================
-- SPECIAL COMPARTMENTS: fit out the spaces the room pass leaves empty
-- (shops, steering gear, windlass, lockers, stores, magazines, battle
-- dressing station, electronics rooms). Each room is measured from its
-- compartment marker (walls found by probing the parts already built), then
-- equipment is set along its walls, clear of doors, ladders and each other.
-- =============================================================

EXTRA.compartments = (function()

local CC = {
	frame = Color3.fromRGB(152, 156, 158),
	locker = Color3.fromRGB(168, 174, 176),
	lockerDark = Color3.fromRGB(110, 116, 120),
	wood = Color3.fromRGB(118, 82, 52),
	woodDark = Color3.fromRGB(80, 56, 36),
	machine = Color3.fromRGB(112, 128, 134),
	machineDark = Color3.fromRGB(70, 80, 86),
	motor = Color3.fromRGB(66, 92, 118),
	yellow = Color3.fromRGB(236, 190, 32),
	red = Color3.fromRGB(190, 40, 34),
	green = Color3.fromRGB(40, 200, 90),
	olive = Color3.fromRGB(88, 94, 62),
	rope = Color3.fromRGB(196, 170, 120),
	black = Color3.fromRGB(22, 22, 24),
	steel = Color3.fromRGB(176, 178, 180),
	white = Color3.fromRGB(232, 232, 228),
	medical = Color3.fromRGB(220, 226, 230),
	navy = Color3.fromRGB(40, 52, 86),
	goods = {
		Color3.fromRGB(176, 140, 90), Color3.fromRGB(150, 62, 50), Color3.fromRGB(70, 110, 150),
		Color3.fromRGB(200, 180, 120), Color3.fromRGB(90, 130, 80), Color3.fromRGB(210, 210, 200),
	},
}

local BIN = 8
local OBX = {}
local CLR = {} -- door clearances (checked when placing, not when finding walls)

local function aabb(part)
	local cf, s = part.CFrame, part.Size / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local ex = math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z
	local ey = math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z
	local ez = math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z
	local p = cf.Position
	return { p.X - ex, p.Y - ey, p.Z - ez, p.X + ex, p.Y + ey, p.Z + ez }
end

local function add(b)
	for k = math.floor(b[3] / BIN), math.floor(b[6] / BIN) do
		OBX[k] = OBX[k] or {}
		table.insert(OBX[k], b)
	end
end

local function hitAny(x0, y0, z0, x1, y1, z1)
	for k = math.floor(z0 / BIN), math.floor(z1 / BIN) do
		local list = OBX[k]
		if list then
			for _, b in ipairs(list) do
				if b[1] < x1 and b[4] > x0 and b[2] < y1 and b[5] > y0 and b[3] < z1 and b[6] > z0 then
					return true
				end
			end
		end
	end
	return false
end

-- walls round a floor point: probe out along +-X / +-Z at three offsets
local function roomRect(c)
	local y0, y1 = c.Y + 1.5, c.Y + 4.5
	local function probe(dx, dz, off)
		local px, pz = c.X + (dz ~= 0 and off or 0), c.Z + (dx ~= 0 and off or 0)
		for d = 0.5, 140, 0.5 do
			local x, z = px + dx * d, pz + dz * d
			if hitAny(x - 0.1, y0, z - 0.1, x + 0.1, y1, z + 0.1) then
				return d - 0.1
			end
		end
		return 140
	end
	local function side(dx, dz)
		local best = math.huge
		for _, off in ipairs({ -4, -2, 0, 2, 4 }) do
			best = math.min(best, probe(dx, dz, off))
		end
		return best
	end
	local r = {
		x0 = c.X - side(-1, 0), x1 = c.X + side(1, 0),
		z0 = c.Z - side(0, -1), z1 = c.Z + side(0, 1),
		floor = c.Y,
	}
	-- ceiling: first thing over the middle of the room
	r.ceil = c.Y + 12
	for y = c.Y + 3, c.Y + 12, 0.25 do
		if hitAny(c.X - 0.2, y, c.Z - 0.2, c.X + 0.2, y + 0.25, c.Z + 0.2) then
			r.ceil = y
			break
		end
	end
	return r
end

-- an item against a wall: local a along the wall, d out from it, y up
local function newItem(fold, name, origin, along, into)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = fold
	return { model = m, parts = {}, o = origin, al = along, in_ = into }
end

local function W(it, a, y, d)
	return it.o + it.al * a + UP * y + it.in_ * d
end

local function P(it, name, a0, a1, y0, y1, d0, d1, color, solid, mat)
	local p, q = W(it, a0, y0, d0), W(it, a1, y1, d1)
	local part = block(it.model, name, p.X, q.X, p.Y, q.Y, p.Z, q.Z, color, mat or MAT.paint)
	if part then
		if not solid then
			decor(part)
		end
		table.insert(it.parts, part)
	end
	return part
end

local function C(it, name, a, b, dia, color, solid)
	local part = cyl(it.model, name, W(it, a[1], a[2], a[3]), W(it, b[1], b[2], b[3]), dia, color, MAT.paint)
	if not solid then
		decor(part)
	end
	table.insert(it.parts, part)
	return part
end

local function S(it, name, a, y, d, w, h, text, bg, fg)
	if not CONFIG.build.signs then
		return
	end
	local plate = sign(it.model, name, W(it, a, y, d), it.in_, UP, w, h, text, { background = bg, textColor = fg, range = 100 })
	table.insert(it.parts, plate)
end

-- ------------------------------------------------------------ items
-- each: len along the wall, depth out from it, height, build(it, len, depth)

local ITEM = {}

ITEM.partsShelf = { 4.2, 1.8, 6.2, function(it, L, D)
	for _, a in ipairs({ 0.06, L - 0.06 }) do
		P(it, "ShelfUpright", a - 0.06, a + 0.06, 0, 6.2, 0.05, D, CC.frame, true)
	end
	for k = 0, 3 do
		local y = 0.3 + k * 1.75
		P(it, "Shelf", 0, L, y, y + 0.08, 0.05, D, CC.frame, true)
		local a = 0.25
		local i = 0
		while a < L - 0.6 do
			i = i + 1
			local w = 0.5 + ((i + k) % 3) * 0.25
			local h = 0.5 + ((i * 3 + k) % 4) * 0.2
			P(it, "Stores", a, a + w, y + 0.08, y + 0.08 + h, 0.2, D - 0.15, CC.goods[(i + k) % #CC.goods + 1])
			a = a + w + 0.08
		end
	end
end }

ITEM.workbench = { 6, 2.4, 6.2, function(it, L, D)
	P(it, "BenchTop", 0, L, 2.85, 3.05, 0, D, CC.woodDark, true)
	P(it, "BenchCabinet", 0.1, L * 0.45, 0, 2.85, 0.1, D - 0.1, CC.locker, true)
	P(it, "BenchLeg", L - 0.3, L - 0.1, 0, 2.85, 0.2, D - 0.2, CC.frame, true)
	for k = 0, 2 do
		P(it, "DrawerPull", 0.6, L * 0.45 - 0.5, 0.6 + k * 0.8, 0.68 + k * 0.8, D - 0.1, D - 0.04, CC.steel)
	end
	P(it, "Vise", L - 1.2, L - 0.5, 3.05, 3.55, D - 0.8, D - 0.1, CC.motor)
	P(it, "ToolBoard", 0.3, L - 0.3, 3.6, 6.0, 0, 0.08, Color3.fromRGB(190, 170, 130))
	for i = 0, math.floor((L - 1) / 0.55) do
		local a = 0.6 + i * 0.55
		local h = 0.5 + (i % 3) * 0.3
		P(it, "Tool", a - 0.06, a + 0.06, 5.6 - h, 5.6, 0.08, 0.16, (i % 4 == 0) and CC.red or CC.black)
	end
	P(it, "Toolbox", 1.0, 2.0, 3.05, 3.55, 0.4, 0.9, CC.red)
	C(it, "WorkLamp", { L * 0.6, 3.05, 0.4 }, { L * 0.6, 4.3, 0.4 }, 0.12, CC.black)
	P(it, "WorkLampHead", L * 0.6 - 0.3, L * 0.6 + 0.3, 4.1, 4.4, 0.4, 1.1, CC.black)
end }

ITEM.toolChest = { 2.4, 1.6, 3.6, function(it, L, D)
	P(it, "ToolChest", 0.1, L - 0.1, 0.3, 3.4, 0.1, D, CC.red, true)
	for k = 0, 5 do
		P(it, "DrawerLine", 0.2, L - 0.2, 0.7 + k * 0.45, 0.73 + k * 0.45, D, D + 0.03, CC.black)
		P(it, "DrawerPull", L / 2 - 0.4, L / 2 + 0.4, 0.55 + k * 0.45, 0.62 + k * 0.45, D, D + 0.07, CC.steel)
	end
	for _, a in ipairs({ 0.3, L - 0.3 }) do
		C(it, "Caster", { a - 0.1, 0.15, D - 0.3 }, { a + 0.1, 0.15, D - 0.3 }, 0.3, CC.black)
	end
end }

ITEM.engineStand = { 9, 3.6, 4.4, function(it, L, D)
	local dc = D / 2
	for _, d in ipairs({ dc - 1.2, dc + 1.2 }) do
		P(it, "StandRail", 0.4, L - 0.4, 0.5, 0.85, d - 0.17, d + 0.17, CC.yellow, true)
	end
	for _, a in ipairs({ 2.2, L - 2.2 }) do
		P(it, "Cradle", a - 0.25, a + 0.25, 0.85, 2.0, dc - 1.1, dc + 1.1, CC.yellow, true)
	end
	C(it, "EngineCase", { 1.2, 3.0, dc }, { L - 1.6, 3.0, dc }, 2.2, Color3.fromRGB(150, 146, 138), true)
	C(it, "EngineFan", { 0.6, 3.0, dc }, { 1.2, 3.0, dc }, 2.4, Color3.fromRGB(84, 80, 76), true)
	C(it, "IntakeCover", { 0.5, 3.0, dc }, { 0.6, 3.0, dc }, 2.3, CC.red)
	C(it, "Nozzle", { L - 1.6, 3.0, dc }, { L - 0.6, 3.0, dc }, 1.7, Color3.fromRGB(84, 80, 76), true)
	for _, a in ipairs({ 3, 4.6, 6.2 }) do
		C(it, "CaseRing", { a - 0.1, 3.0, dc }, { a + 0.1, 3.0, dc }, 2.32, Color3.fromRGB(84, 80, 76))
	end
	for _, a in ipairs({ 0.7, L - 0.7 }) do
		for _, d in ipairs({ dc - 1.2, dc + 1.2 }) do
			C(it, "Caster", { a, 0.25, d - 0.15 }, { a, 0.25, d + 0.15 }, 0.5, CC.black)
		end
	end
end }

ITEM.drillPress = { 2.6, 2.4, 6.2, function(it, L, D)
	P(it, "MachineBase", 0.1, L - 0.1, 0, 0.5, 0.1, D, CC.machineDark, true)
	P(it, "MachineColumn", L / 2 - 0.4, L / 2 + 0.4, 0.5, 6.0, 0.2, 0.9, CC.machine, true)
	P(it, "MachineHead", L / 2 - 0.6, L / 2 + 0.6, 4.6, 5.8, 0.2, D - 0.1, CC.machine, true)
	P(it, "MachineTable", L / 2 - 0.8, L / 2 + 0.8, 2.6, 2.85, 0.9, D - 0.1, CC.machineDark, true)
	C(it, "Spindle", { L / 2, 4.6, D - 0.6 }, { L / 2, 3.8, D - 0.6 }, 0.2, CC.steel)
	P(it, "KeepClearLine", -0.25, L + 0.25, 0, 0.03, -0.05, D + 0.6, CC.yellow, false, MAT.smooth)
end }

ITEM.sheetBrake = { 6.4, 2.2, 3.8, function(it, L, D)
	for _, a in ipairs({ 0.3, L - 0.3 }) do
		P(it, "BrakeFrame", a - 0.3, a + 0.3, 0, 3.8, 0.1, D, CC.machine, true)
	end
	P(it, "BrakeBed", 0.3, L - 0.3, 2.4, 2.9, 0.4, D - 0.2, CC.machineDark, true)
	P(it, "BrakeLeaf", 0.6, L - 0.6, 2.9, 3.2, D - 0.6, D - 0.2, CC.steel)
	C(it, "BrakeHandle", { 0.3, 3.4, D }, { L - 0.3, 3.4, D }, 0.15, CC.steel)
	P(it, "SheetStock", 1, L - 1, 2.9, 2.95, 0.4, D - 0.7, CC.steel)
end }

ITEM.weldCurtain = { 6, 3.6, 6.2, function(it, L, D)
	P(it, "WeldingCurtain", 0, L, 0.4, 6.2, D - 0.1, D, Color3.fromRGB(220, 110, 30))
	P(it, "WeldingTable", 0.8, L - 1.6, 0, 2.9, 0.6, D - 0.8, CC.machineDark, true)
	P(it, "WeldingMachine", L - 1.2, L - 0.2, 0, 2.6, 0.3, 1.4, Color3.fromRGB(40, 70, 130), true)
	C(it, "GasBottle", { 0.4, 0, 0.5 }, { 0.4, 4.6, 0.5 }, 0.8, Color3.fromRGB(60, 120, 60), true)
end }

ITEM.lineCoils = { 7, 3.4, 2.2, function(it, L, D)
	P(it, "Grating", 0, L, 0, 0.3, 0, D, CC.woodDark, true)
	for k = 0, 1 do
		local a = 1.7 + k * 3.4
		for t = 0, 3 do
			C(it, "LineCoil", { a, 0.3 + t * 0.42, D / 2 }, { a, 0.7 + t * 0.42, D / 2 }, 3.0 - t * 0.12, CC.rope, t == 0)
		end
		C(it, "CoilCore", { a, 0.3, D / 2 }, { a, 2.0, D / 2 }, 1.0, CC.woodDark)
	end
end }

ITEM.paintRack = { 4.4, 1.6, 5.6, function(it, L, D)
	for _, a in ipairs({ 0.06, L - 0.06 }) do
		P(it, "RackUpright", a - 0.06, a + 0.06, 0, 5.6, 0.05, D, CC.frame, true)
	end
	for k = 0, 3 do
		local y = 0.3 + k * 1.35
		P(it, "Shelf", 0, L, y, y + 0.08, 0.05, D, CC.frame, true)
		for i = 0, math.floor((L - 0.6) / 0.62) do
			local a = 0.45 + i * 0.62
			local col = CC.goods[(i + k) % #CC.goods + 1]
			C(it, "PaintCan", { a, y + 0.08, D * 0.5 }, { a, y + 0.75, D * 0.5 }, 0.55, col)
		end
	end
	S(it, "Sign", L / 2, 5.3, 0.1, 3.2, 0.6, "FLAMMABLE - NO SMOKING", CC.yellow, CC.red)
end }

ITEM.drums = { 3.4, 3.4, 3.6, function(it, L, D)
	P(it, "SpillPallet", 0.1, L - 0.1, 0, 0.6, 0.1, D - 0.1, CC.yellow, true)
	for _, a in ipairs({ L / 2 - 0.75, L / 2 + 0.75 }) do
		for _, d in ipairs({ D / 2 - 0.75, D / 2 + 0.75 }) do
			C(it, "Drum", { a, 0.6, d }, { a, 3.4, d }, 1.35, (a < L / 2) and CC.navy or CC.red, true)
			C(it, "DrumRib", { a, 1.5, d }, { a, 1.6, d }, 1.42, CC.black)
		end
	end
end }

ITEM.crates = { 5, 3.2, 4.2, function(it, L, D)
	P(it, "Pallet", 0.1, L - 0.1, 0, 0.4, 0.1, D - 0.1, CC.wood, true)
	P(it, "Crate", 0.2, L / 2 - 0.1, 0.4, 2.6, 0.2, D - 0.2, Color3.fromRGB(150, 120, 80), true)
	P(it, "Crate", L / 2 + 0.1, L - 0.2, 0.4, 2.0, 0.2, D - 0.2, Color3.fromRGB(170, 140, 96), true)
	P(it, "Crate", L / 2 + 0.3, L - 0.4, 2.0, 3.6, 0.5, D - 0.5, Color3.fromRGB(140, 110, 72), true)
	P(it, "Stencil", 0.6, L / 2 - 0.5, 1.2, 1.8, D - 0.2, D - 0.17, CC.black)
end }

ITEM.hazmatLocker = { 3.4, 1.8, 6.2, function(it, L, D)
	P(it, "HazmatLocker", 0.1, L - 0.1, 0, 6.0, 0.1, D, CC.yellow, true)
	P(it, "DoorSplit", L / 2 - 0.03, L / 2 + 0.03, 0.2, 5.8, D, D + 0.03, CC.black)
	S(it, "Sign", L / 2, 4.3, D + 0.04, 2.6, 1.0, "FLAMMABLE", CC.yellow, CC.red)
end }

ITEM.winch = { 9, 4.4, 5, function(it, L, D)
	local dc = D / 2
	P(it, "WinchBed", 0.2, L - 0.2, 0, 0.6, 0.2, D - 0.2, CC.machineDark, true)
	C(it, "WinchDrum", { 1.2, 2.6, dc }, { 5.2, 2.6, dc }, 3.4, CC.machine, true)
	C(it, "DrumFlange", { 1.0, 2.6, dc }, { 1.2, 2.6, dc }, 4.2, CC.machineDark)
	C(it, "DrumFlange", { 5.2, 2.6, dc }, { 5.4, 2.6, dc }, 4.2, CC.machineDark)
	for t = 0, 5 do
		C(it, "WireWrap", { 1.4 + t * 0.62, 2.6, dc }, { 1.9 + t * 0.62, 2.6, dc }, 3.6, Color3.fromRGB(80, 84, 88))
	end
	P(it, "WinchGearbox", 5.6, 7.0, 0.6, 3.6, dc - 1.2, dc + 1.2, CC.machine, true)
	C(it, "WinchMotor", { 7.0, 2.2, dc }, { L - 0.3, 2.2, dc }, 2.0, CC.motor, true)
	C(it, "BrakeWheel", { 5.4, 3.0, D - 0.15 }, { 5.4, 3.0, D + 0.05 }, 1.3, CC.red)
end }

ITEM.hydraulicUnit = { 5, 2.8, 4.4, function(it, L, D)
	P(it, "HPUTank", 0.2, L - 0.2, 0, 2.2, 0.2, D - 0.2, CC.machine, true)
	C(it, "HPUMotor", { 0.8, 3.0, D / 2 }, { 2.8, 3.0, D / 2 }, 1.6, CC.motor, true)
	P(it, "HPUPump", 2.8, 3.8, 2.2, 3.6, D / 2 - 0.6, D / 2 + 0.6, CC.machineDark, true)
	C(it, "SightGlass", { L - 0.6, 0.6, D - 0.2 }, { L - 0.6, 1.8, D - 0.2 }, 0.25, Color3.fromRGB(200, 170, 60))
	C(it, "HydraulicLine", { 3.3, 3.6, D / 2 }, { 3.3, 4.3, D / 2 }, 0.35, CC.black)
	C(it, "Gauge", { 4.2, 3.0, D - 0.2 }, { 4.2, 3.0, D }, 0.6, CC.white)
end }

ITEM.electricCabinet = { 4.4, 1.8, 7, function(it, L, D)
	local n = 2
	for k = 0, n - 1 do
		local a0 = k * L / n
		P(it, "Cabinet", a0 + 0.04, a0 + L / n - 0.04, 0, 7, 0.05, D, CC.locker, true)
		P(it, "MeterPanel", a0 + 0.3, a0 + L / n - 0.3, 4.6, 6.1, D, D + 0.04, CC.black)
		C(it, "Meter", { a0 + 0.7, 5.35, D }, { a0 + 0.7, 5.35, D + 0.08 }, 0.6, CC.white)
		P(it, "BreakerHandle", a0 + L / n / 2 - 0.2, a0 + L / n / 2 + 0.2, 3.0, 3.6, D, D + 0.2, CC.black)
		P(it, "StatusLamp", a0 + L / n - 0.7, a0 + L / n - 0.45, 4.1, 4.35, D, D + 0.05, (k % 2 == 0) and CC.green or CC.red, false, MAT.neon)
	end
	P(it, "RubberMat", 0, L, 0, 0.05, D + 0.1, D + 2.4, CC.black)
end }

ITEM.windlass = { 9, 5, 4.6, function(it, L, D)
	local dc = D / 2
	P(it, "WindlassBed", 0.3, L - 0.3, 0, 0.8, 0.3, D - 0.3, CC.machineDark, true)
	C(it, "Wildcat", { 1.4, 2.5, dc }, { 3.4, 2.5, dc }, 3.6, CC.black, true)
	C(it, "WildcatWhelps", { 1.6, 2.5, dc }, { 3.2, 2.5, dc }, 3.9, Color3.fromRGB(60, 60, 62))
	C(it, "WindlassShaft", { 0.6, 2.5, dc }, { 6.6, 2.5, dc }, 0.8, CC.steel, true)
	P(it, "WindlassGearbox", 3.8, 6.0, 0.8, 4.2, dc - 1.4, dc + 1.4, CC.machine, true)
	C(it, "WindlassMotor", { 6.0, 2.2, dc }, { L - 0.4, 2.2, dc }, 2.2, CC.motor, true)
	C(it, "BandBrakeWheel", { 2.4, 4.6, D - 0.6 }, { 2.4, 4.6, D - 0.4 }, 1.4, CC.red)
	C(it, "BrakeStem", { 2.4, 2.5, D - 0.5 }, { 2.4, 4.6, D - 0.5 }, 0.18, CC.steel)
	C(it, "ChainPipe", { 2.4, 0, dc }, { 2.4, 0.8, dc }, 1.6, CC.machineDark)
	P(it, "Chain", 2.0, 2.8, 0.8, 0.95, dc - 2, dc + 2, Color3.fromRGB(60, 60, 62))
end }

ITEM.steeringUnit = { 12, 5, 5.4, function(it, L, D)
	local dc = D / 2
	P(it, "RamBed", 0.3, L - 0.3, 0, 0.6, 0.3, D - 0.3, CC.machineDark, true)
	C(it, "RamCylinder", { 0.6, 2.4, dc }, { 4.6, 2.4, dc }, 2.4, CC.machine, true)
	C(it, "RamCylinder", { L - 4.6, 2.4, dc }, { L - 0.6, 2.4, dc }, 2.4, CC.machine, true)
	C(it, "Ram", { 4.6, 2.4, dc }, { L - 4.6, 2.4, dc }, 1.2, CC.steel, true)
	P(it, "Crosshead", L / 2 - 0.8, L / 2 + 0.8, 0.6, 4.4, dc - 1.4, dc + 1.4, CC.machineDark, true)
	C(it, "RudderStock", { L / 2, 0, dc }, { L / 2, 5.4, dc }, 1.8, CC.steel, true)
	C(it, "TillerArm", { L / 2, 3.6, dc }, { L / 2, 3.6, D - 0.2 }, 0.9, CC.machineDark)
	for _, a in ipairs({ 0.4, L - 0.4 }) do
		C(it, "HydraulicHose", { a, 3.6, dc }, { a, 5.2, dc }, 0.35, CC.black)
	end
	S(it, "Sign", L / 2, 4.9, D - 0.05, 4.2, 0.6, "STEERING RAM - KEEP CLEAR", CC.yellow, CC.black)
end }

ITEM.steeringConsole = { 3.6, 2.2, 6.6, function(it, L, D)
	P(it, "LocalSteering", 0.1, L - 0.1, 0, 3.6, 0.1, D - 0.4, CC.machine, true)
	P(it, "ConsoleTop", 0.1, L - 0.1, 3.6, 3.8, 0.1, D, CC.machineDark, true)
	C(it, "TrickWheel", { L / 2, 3.0, D - 0.4 }, { L / 2, 3.0, D - 0.15 }, 1.6, CC.wood)
	P(it, "ScreenHousing", 0.3, L - 0.3, 3.8, 6.4, 0.1, 0.6, CC.black, true)
	if CONFIG.build.liveScreens ~= false then
		local plate, gui = panel(it.model, "SteeringScreen", W(it, L / 2, 5.1, 0.64), it.in_, UP, L - 0.8, 2.3, { background = COLOR.screen, lit = true, pixelsPerStud = 80 })
		screenSlot(plate, gui, "helm", "AFTER STEERING")
		table.insert(it.parts, plate)
	end
end }

ITEM.equipRack = { 2.4, 2.4, 7, function(it, L, D)
	P(it, "EquipmentRack", 0.06, L - 0.06, 0, 7, 0.05, D, CC.machineDark, true)
	for k = 0, 5 do
		local y = 0.6 + k * 1.0
		P(it, "RackUnit", 0.25, L - 0.25, y, y + 0.8, D, D + 0.04, CC.machine)
		for j = 0, 3 do
			P(it, "RackLamp", 0.45 + j * 0.3, 0.6 + j * 0.3, y + 0.5, y + 0.62, D + 0.04, D + 0.07, ((j + k) % 3 == 0) and CC.red or CC.green, false, MAT.neon)
		end
	end
	P(it, "RackVent", 0.3, L - 0.3, 6.6, 6.9, D, D + 0.03, CC.black)
end }

ITEM.decoyRack = { 6, 2.2, 4, function(it, L, D)
	P(it, "DecoyRackFrame", 0.1, L - 0.1, 0, 0.4, 0.1, D, CC.frame, true)
	for t = 0, 1 do
		for i = 0, 3 do
			local a = 0.8 + i * 1.45
			C(it, "DecoyCanister", { a, 0.4 + t * 1.6 + 0.7, 0.2 }, { a, 0.4 + t * 1.6 + 0.7, D - 0.2 }, 1.3, CC.olive, true)
		end
		P(it, "DecoyShelf", 0.1, L - 0.1, 1.95 + t * 1.6, 2.05 + t * 1.6, 0.1, D, CC.frame, true)
	end
end }

ITEM.rescueLocker = { 4, 1.8, 6.0, function(it, L, D)
	for k = 0, 1 do
		local a0 = k * L / 2
		P(it, "RescueLocker", a0 + 0.05, a0 + L / 2 - 0.05, 0, 5.9, 0.05, D, CC.red, true)
		P(it, "LockerHandle", a0 + L / 2 - 0.45, a0 + L / 2 - 0.3, 2.8, 3.6, D, D + 0.1, CC.steel)
		P(it, "LockerVent", a0 + 0.3, a0 + L / 2 - 0.3, 5.1, 5.5, D, D + 0.03, CC.black)
	end
	S(it, "Sign", L / 2, 4.3, D + 0.04, 3.4, 0.9, "CRASH & SALVAGE GEAR", CC.yellow, CC.red)
end }

ITEM.stretcherRack = { 7, 2.6, 6.0, function(it, L, D)
	for _, a in ipairs({ 0.1, L - 0.1 }) do
		P(it, "RackPost", a - 0.08, a + 0.08, 0, 6.0, 0.05, D, CC.frame, true)
	end
	for t = 0, 2 do
		local y = 0.9 + t * 1.8
		P(it, "Stretcher", 0.4, L - 0.4, y, y + 0.15, 0.2, D - 0.2, Color3.fromRGB(70, 90, 70), true)
		for _, d in ipairs({ 0.25, D - 0.25 }) do
			C(it, "StretcherPole", { 0.2, y + 0.1, d }, { L - 0.2, y + 0.1, d }, 0.14, CC.steel)
		end
		P(it, "Blanket", 1.2, L - 1.2, y + 0.15, y + 0.3, 0.4, D - 0.4, Color3.fromRGB(92, 104, 88))
	end
	S(it, "Sign", L / 2, 5.7, 0.1, 3, 0.45, "STRETCHERS", CC.white, CC.red)
end }

ITEM.medCabinet = { 4, 1.6, 6.0, function(it, L, D)
	P(it, "MedCounter", 0, L, 0, 3.1, 0, D, CC.medical, true)
	P(it, "CounterTop", 0, L, 3.1, 3.25, 0, D + 0.05, Color3.fromRGB(196, 184, 160), true)
	P(it, "WallCabinet", 0, L, 4.0, 5.9, 0, 1.1, CC.medical)
	P(it, "CabinetGlass", 0.2, L - 0.2, 4.2, 5.7, 1.1, 1.13, Color3.fromRGB(170, 200, 210), false, MAT.glass)
	P(it, "RedCross", L / 2 - 0.15, L / 2 + 0.15, 1.4, 2.4, D, D + 0.03, CC.red)
	P(it, "RedCross", L / 2 - 0.5, L / 2 + 0.5, 1.75, 2.05, D, D + 0.03, CC.red)
	P(it, "FirstAidBag", 0.4, 1.6, 3.25, 3.9, 0.3, 1.0, CC.red)
end }

ITEM.bombPallet = { 8, 3.6, 3.6, function(it, L, D)
	P(it, "OrdnancePallet", 0.2, L - 0.2, 0, 0.5, 0.2, D - 0.2, Color3.fromRGB(150, 120, 80), true)
	for t = 0, 1 do
		for i = 0, 1 do
			local d = 0.95 + i * 1.7
			local y = 1.25 + t * 1.5
			C(it, "Bomb", { 1.2, y, d }, { L - 1.6, y, d }, 1.4, CC.olive, true)
			C(it, "BombNose", { 0.6, y, d }, { 1.2, y, d }, 0.9, CC.olive)
			C(it, "BombTail", { L - 1.6, y, d }, { L - 0.6, y, d }, 1.0, Color3.fromRGB(70, 74, 50))
			C(it, "YellowBand", { 2.0, y, d }, { 2.2, y, d }, 1.45, CC.yellow)
		end
		P(it, "Dunnage", 0.4, L - 0.4, 2.0 + t * 1.5 - 0.05, 2.05 + t * 1.5, 0.3, D - 0.3, Color3.fromRGB(150, 120, 80))
	end
	P(it, "TieDownStrap", L / 2 - 0.1, L / 2 + 0.1, 0.5, 3.6, 0.2, D - 0.2, CC.yellow)
end }

ITEM.missileContainer = { 12, 3, 3.2, function(it, L, D)
	P(it, "MissileContainer", 0.2, L - 0.2, 0.4, 3.0, 0.2, D - 0.2, CC.olive, true)
	for _, a in ipairs({ 1.5, L - 1.5 }) do
		P(it, "Skid", a - 0.4, a + 0.4, 0, 0.4, 0.3, D - 0.3, CC.machineDark, true)
	end
	for _, a in ipairs({ 0.4, L / 2, L - 0.4 }) do
		P(it, "ContainerRib", a - 0.1, a + 0.1, 0.4, 3.05, 0.15, D - 0.15, Color3.fromRGB(70, 74, 50))
	end
	P(it, "ContainerStencil", 2, 6, 1.4, 2.0, D - 0.2, D - 0.17, CC.yellow)
end }

-- what goes where (cycled along the walls)
local KITS = {
	["JET ENGINE SHOP"] = { "engineStand", "workbench", "toolChest", "engineStand", "partsShelf", "drillPress", "workbench", "toolChest", "partsShelf", "engineStand" },
	["AIRFRAMES SHOP"] = { "workbench", "sheetBrake", "partsShelf", "drillPress", "weldCurtain", "toolChest", "workbench", "partsShelf" },
	["BOAT & AIRCRAFT CRANE MACHINERY ROOM"] = { "winch", "hydraulicUnit", "electricCabinet", "partsShelf" },
	["ANCHOR WINDLASS ROOM"] = { "windlass", "windlass", "electricCabinet", "lineCoils", "partsShelf" },
	["BOATSWAIN'S LOCKER"] = { "lineCoils", "partsShelf", "paintRack", "lineCoils", "drums", "partsShelf" },
	["TORPEDO DECOY (NIXIE) ROOM"] = { "equipRack", "decoyRack", "equipRack", "workbench", "equipRack" },
	["PAINT LOCKER"] = { "paintRack", "paintRack", "drums", "hazmatLocker", "paintRack" },
	["FOREPEAK STORES"] = { "partsShelf", "crates", "partsShelf", "crates", "partsShelf" },
	["AFT LINE LOCKER"] = { "lineCoils", "lineCoils", "partsShelf", "lineCoils" },
	["STEERING GEAR ROOM"] = { "steeringUnit", "steeringConsole", "hydraulicUnit", "steeringUnit", "electricCabinet", "hydraulicUnit" },
	["CRASH & SALVAGE LOCKER"] = { "rescueLocker", "toolChest", "rescueLocker", "partsShelf" },
	["BATTLE DRESSING STATION"] = { "stretcherRack", "medCabinet", "stretcherRack", "medCabinet" },
	["SATCOM EQUIPMENT ROOM"] = { "equipRack", "equipRack", "equipRack", "equipRack", "equipRack" },
	["IC / ELECTRONICS WORKSHOP"] = { "workbench", "equipRack", "partsShelf", "equipRack", "workbench" },
	["FWD MAGAZINE"] = { "bombPallet", "bombPallet", "missileContainer", "bombPallet", "bombPallet", "missileContainer" },
	["AFT MAGAZINE"] = { "bombPallet", "missileContainer", "bombPallet", "bombPallet", "missileContainer", "bombPallet" },
}

-- ------------------------------------------------------------ placement

-- below the hangar deck the rooms are inside the hull: keep clear of its curve
local function insideHull(rect, x0, y0, z0, x1, y1, z1)
	if rect.floor >= Y.main - 0.5 then
		return true
	end
	local hold = rect.floor <= Y.hold + 0.5
	for _, z in ipairs({ z0, z1 }) do
		for _, y in ipairs({ y0, y1 }) do
			-- the hold has a vertical liner over its flat inner bottom
			local half = hold and (hullInner(-26, z) - 0.4) or (hullHalf(y, z) - 1.6)
			if x0 < -half or x1 > half then
				return false
			end
		end
	end
	return true
end

local function fits(it, rect, ceil)
	for _, p in ipairs(it.parts) do
		local b = aabb(p)
		if not insideHull(rect, b[1], b[2], b[3], b[4], b[5], b[6]) then
			return false
		end
		if b[1] < rect.x0 - 0.05 or b[4] > rect.x1 + 0.05 or b[3] < rect.z0 - 0.05 or b[6] > rect.z1 + 0.05 or b[5] > ceil - 0.25 then
			return false
		end
		local y0 = math.max(b[2], rect.floor + 0.07)
		if hitAny(b[1] - 0.25, y0, b[3] - 0.25, b[4] + 0.25, b[5], b[6] + 0.25) then
			return false
		end
		for _, c in ipairs(CLR) do
			if c[1] < b[4] and c[4] > b[1] and c[2] < b[5] and c[5] > y0 and c[3] < b[6] and c[6] > b[3] then
				return false
			end
		end
	end
	return true
end

local function footprintFree(w, a, L, D, h, rect)
	local p, q = w.o + w.al * a + UP * 0.07, w.o + w.al * (a + L) + UP * h + w.into * D
	local x0, x1 = math.min(p.X, q.X), math.max(p.X, q.X)
	local z0, z1 = math.min(p.Z, q.Z), math.max(p.Z, q.Z)
	if x0 < rect.x0 - 0.05 or x1 > rect.x1 + 0.05 or z0 < rect.z0 - 0.05 or z1 > rect.z1 + 0.05 or rect.floor + h > rect.ceil - 0.25 then
		return false
	end
	-- quick floor-level test; the exact check runs on the built parts
	if not insideHull(rect, x0, rect.floor + 0.1, z0, x1, rect.floor + h, z1) then
		return false
	end
	if hitAny(x0 - 0.1, rect.floor + 0.07, z0 - 0.1, x1 + 0.1, rect.floor + 2.0, z1 + 0.1) then
		return false
	end
	for _, c in ipairs(CLR) do
		if c[1] < x1 and c[4] > x0 and c[2] < rect.floor + 2.0 and c[5] > rect.floor + 0.07 and c[3] < z1 and c[6] > z0 then
			return false
		end
	end
	return true
end

local function furnish(fold, name, center, kit, report)
	-- the marker can sit near a door or a pillar: measure from a few points
	-- round it and keep the biggest room
	local rect, best = nil, 0
	for _, off in ipairs({ { 0, 0 }, { 3, 0 }, { -3, 0 }, { 0, 3 }, { 0, -3 }, { 6, 0 }, { -6, 0 }, { 0, 6 }, { 0, -6 } }) do
		local c = center + Vector3.new(off[1], 0, off[2])
		if not hitAny(c.X - 0.3, c.Y + 1.5, c.Z - 0.3, c.X + 0.3, c.Y + 4.5, c.Z + 0.3) then
			local r = roomRect(c)
			local area = (r.x1 - r.x0) * (r.z1 - r.z0)
			if area > best and area < 12000 then
				rect, best = r, area
			end
		end
	end
	if not rect then
		return 0
	end
	local spanX, spanZ = rect.x1 - rect.x0, rect.z1 - rect.z0
	if spanX < 3 or spanZ < 3 then
		return 0
	end
	local walls = {
		{ o = Vector3.new(rect.x0, rect.floor, rect.z0), al = Vector3.new(0, 0, 1), into = Vector3.new(1, 0, 0), len = spanZ, room = spanX },
		{ o = Vector3.new(rect.x1, rect.floor, rect.z1), al = Vector3.new(0, 0, -1), into = Vector3.new(-1, 0, 0), len = spanZ, room = spanX },
		{ o = Vector3.new(rect.x1, rect.floor, rect.z0), al = Vector3.new(-1, 0, 0), into = Vector3.new(0, 0, 1), len = spanX, room = spanZ },
		{ o = Vector3.new(rect.x0, rect.floor, rect.z1), al = Vector3.new(1, 0, 0), into = Vector3.new(0, 0, -1), len = spanX, room = spanZ },
	}
	table.sort(walls, function(a, b)
		return a.len > b.len
	end)
	-- big rooms also get a back-to-back row down the middle (long axis)
	if spanX > 16 and spanZ > 16 then
		local xm, zm = (rect.x0 + rect.x1) / 2, (rect.z0 + rect.z1) / 2
		if spanZ >= spanX then
			table.insert(walls, { o = Vector3.new(xm + 0.1, rect.floor, rect.z0 + 4), al = Vector3.new(0, 0, 1), into = Vector3.new(1, 0, 0), len = spanZ - 8, room = spanX / 2 - 3 })
			table.insert(walls, { o = Vector3.new(xm - 0.1, rect.floor, rect.z1 - 4), al = Vector3.new(0, 0, -1), into = Vector3.new(-1, 0, 0), len = spanZ - 8, room = spanX / 2 - 3 })
		else
			table.insert(walls, { o = Vector3.new(rect.x1 - 4, rect.floor, zm + 0.1), al = Vector3.new(-1, 0, 0), into = Vector3.new(0, 0, 1), len = spanX - 8, room = spanZ / 2 - 3 })
			table.insert(walls, { o = Vector3.new(rect.x0 + 4, rect.floor, zm - 0.1), al = Vector3.new(1, 0, 0), into = Vector3.new(0, 0, -1), len = spanX - 8, room = spanZ / 2 - 3 })
		end
	end
	local placed, k = 0, 1
	for _, w in ipairs(walls) do
		local a = 0.4
		while a < w.len - 1 do
			local done = false
			for t = 0, #kit - 1 do
				local key = kit[(k + t - 1) % #kit + 1]
				local spec = ITEM[key]
				local L, D, h = spec[1], math.min(spec[2], w.room * 0.42), spec[3]
				if D >= spec[2] * 0.7 and a + L <= w.len - 0.2 and footprintFree(w, a, L, D, h, rect) then
					local it = newItem(fold, key, w.o + w.al * a, w.al, w.into)
					spec[4](it, L, D)
					if fits(it, rect, rect.ceil) then
						for _, p in ipairs(it.parts) do
							add(aabb(p))
						end
						placed = placed + 1
						report.parts = report.parts + #it.parts
						k = k + t + 1
						a = a + L + 1.2
						done = true
						break
					end
					it.model:Destroy()
				end
			end
			if not done then
				a = a + 1
			end
		end
	end
	return placed
end

return function(ctx)
	OBX = {}
	CLR = {}
	local report = { rooms = 0, items = 0, parts = 0 }
	for _, part in ipairs(ctx.model:GetDescendants()) do
		-- sloped hull plating has huge boxes: the hull is checked by shape instead
		if part:IsA("BasePart") and (part.Transparency or 0) < 1 and part.Name ~= "HullPlate" and part.Name ~= "HullKeel" then
			add(aabb(part))
			-- keep every doorway clear for 3.5 studs on both sides
			if part.Name == "Leaf" or part.Name == "FrameJamb" then
				local b = aabb(part)
				local thinX = (b[4] - b[1]) < (b[6] - b[3])
				if thinX then
					table.insert(CLR, { b[1] - 3.5, b[2], b[3] - 0.6, b[4] + 3.5, b[5] + 1, b[6] + 0.6 })
				else
					table.insert(CLR, { b[1] - 0.6, b[2], b[3] - 3.5, b[4] + 0.6, b[5] + 1, b[6] + 3.5 })
				end
			end
		end
	end
	local hull = ctx.model.PrimaryPart
	local fold = Instance.new("Folder")
	fold.Name = "SpecialCompartments"
	fold.Parent = ctx.model
	for _, a in ipairs(hull:GetChildren()) do
		if a:IsA("Attachment") then
			local name = a:GetAttribute("CompartmentName")
			local kit = name and KITS[name]
			if kit then
				local center = (hull.CFrame * a.CFrame).Position
				local f = Instance.new("Folder")
				f.Name = name
				f.Parent = fold
				local n = furnish(f, name, center, kit, report)
				report.items = report.items + n
				if n > 0 then
					report.rooms = report.rooms + 1
				end
			end
		end
	end
	print(string.format("[CarrierBuilder] special compartments: %d rooms, %d items, %d parts", report.rooms, report.items, report.parts))
	return report
end

end)()

-- =============================================================
-- HANGAR BAY OUTFIT
-- CONFLAG stations (glassed booths high on the wall, ladder up through a
-- hatch), small walk-in rooms (tool crib, parts cage, maintenance control),
-- aircraft support equipment along both walls, AFFF sprinkler mains, cable
-- trays, extra lights, wall frames, tie-down padeyes and safety signs.
-- Runs at the very end of build() and places everything by checking the
-- ship's own parts first: nothing lands on spawn pads, fire lanes, the safety
-- line, keep-clear boxes, door tracks, elevator openings or fire stations.
-- Turn off with CONFIG.build.hangarOutfit = false; fine-tune pieces with
-- CarrierBuilder.HANGAR_OUTFIT (conflagStations, smallRooms, equipment, ...).
-- =============================================================

-- (wrapped in a function: the builder is near the 200-locals limit of a chunk)
EXTRA.hangarOutfit = (function()

local CollectionService = game:GetService("CollectionService")


local HCONFIG = {
	conflagStations = true,
	smallRooms = true, -- tool crib, parts cage, maintenance control office

	equipment = true,
	overhead = true,
	wallFrames = true,
	padeyes = true,
	signs = true,
	seed = 72, -- same seed = same layout every build
	padeyeSpacing = 6,
	frameSpacing = 8,
}
CarrierBuilder.HANGAR_OUTFIT = HCONFIG -- tweak before build()

-- Hangar geometry (matches CarrierBuilder; axes: bow -Z, starboard +X).
local FLOOR = 19 -- hangar deck top
local CEILING = 40.5 -- underside of the gallery deck
local WALL = 44 -- inner face of the hangar side walls
local HANGAR_Z = 296.5 -- inner faces of the fore / aft hangar walls
local SAFETY_X = 39.2
local WALL_GAP = 0.7 -- items stand this far off the wall (clear of the wall frames) -- outer edge of the yellow safety line
local BAYS = { { -296.5, -68 }, { -68, 100 }, { 100, 296.5 } }
local ELEVATOR_OPENINGS = { -- side, centre z, half length (+ margin)
	{ 1, -150, 41 },
	{ 1, 15, 41 },
	{ 1, 250, 41 },
	{ -1, 208, 41 },
}

local UP = Vector3.new(0, 1, 0)

local COLOR = {
	haze = Color3.fromRGB(128, 134, 139),
	hazeDark = Color3.fromRGB(94, 99, 104),
	wall = Color3.fromRGB(150, 156, 160),
	dark = Color3.fromRGB(36, 37, 40),
	black = Color3.fromRGB(16, 16, 18),
	white = Color3.fromRGB(238, 238, 234),
	yellow = Color3.fromRGB(236, 190, 32),
	yellowDark = Color3.fromRGB(190, 150, 26),
	red = Color3.fromRGB(196, 34, 34),
	green = Color3.fromRGB(40, 200, 90),
	o2green = Color3.fromRGB(46, 110, 60),
	olive = Color3.fromRGB(92, 98, 62),
	blue = Color3.fromRGB(44, 80, 150),
	steel = Color3.fromRGB(168, 172, 176),
	engine = Color3.fromRGB(150, 146, 138),
	engineDark = Color3.fromRGB(84, 80, 76),
	rubber = Color3.fromRGB(28, 28, 30),
	wood = Color3.fromRGB(122, 92, 60),
	glass = Color3.fromRGB(150, 200, 210),
	console = Color3.fromRGB(66, 74, 82),
	consoleDark = Color3.fromRGB(30, 33, 38),
	screen = Color3.fromRGB(8, 14, 12),
	screenAmber = Color3.fromRGB(255, 190, 70),
	screenBlue = Color3.fromRGB(110, 190, 255),
	chair = Color3.fromRGB(30, 44, 80),
	pipe = Color3.fromRGB(196, 198, 196),
	afff = Color3.fromRGB(190, 40, 40),
	lens = Color3.fromRGB(244, 242, 232),
	lightWarm = Color3.fromRGB(255, 244, 214),
}

local MAT = {
	paint = Enum.Material.Plaster,
	metal = Enum.Material.Metal,
	smooth = Enum.Material.SmoothPlastic,
	rubber = Enum.Material.Rubber,
	glass = Enum.Material.Glass,
	neon = Enum.Material.Neon,
	plate = Enum.Material.DiamondPlate,
	wood = Enum.Material.Wood,
}

-- =============================================================
-- PART HELPERS
-- =============================================================

local OUT -- { folder, parts = {}, rng, obstacles }

local function make(parent, class, props)
	local part = Instance.new(class)
	part.Anchored = true
	part.CanCollide = true
	part.CanQuery = true
	part.CanTouch = false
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

local function decor(part)
	part.CanCollide = false
	part.CanQuery = false
	part.CastShadow = false
	part.Massless = true
	return part
end

-- A part placed in an item's local frame.
--   it = { model, frame }   offset = CFrame in the item frame
--   opts.shape = "Cylinder" (axis = local X), opts.decor, opts.class, opts.transparency
local function piece(it, name, size, offset, color, mat, opts)
	opts = opts or {}
	local p = make(it.model, opts.class or "Part", {
		Name = name,
		Size = size,
		CFrame = it.frame * offset,
		Color = color or COLOR.haze,
		Material = mat or MAT.paint,
		Transparency = opts.transparency or 0,
	})
	if opts.shape then
		p.Shape = Enum.PartType[opts.shape]
	end
	if opts.decor then
		decor(p)
	end
	return p
end

local function at(x, y, z)
	return CFrame.new(x, y, z)
end

local ROT_UP = CFrame.Angles(0, 0, math.rad(90)) -- cylinder axis X -> up
local ROT_IN = CFrame.Angles(0, math.rad(90), 0) -- cylinder axis X -> local Z

-- Text sign on the front (-Z) face of a thin plate.
local function signPlate(parent, name, cf, w, h, lines, bg, fg)
	local plate = make(parent, "Part", {
		Name = name,
		Size = Vector3.new(w, h, 0.08),
		CFrame = cf,
		Color = bg,
		Material = MAT.smooth,
	})
	decor(plate)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	local ppu = math.min(40, 1000 / math.max(w, h))
	gui.CanvasSize = Vector2.new(math.floor(w * ppu), math.floor(h * ppu))
	gui.LightInfluence = 1
	gui.MaxDistance = 110
	gui.Parent = plate
	local n = #lines
	for i, text in ipairs(lines) do
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.BackgroundTransparency = 1
		label.BorderSizePixel = 0
		label.Position = UDim2.new(0.05, 0, 0.08 + (i - 1) * 0.84 / n, 0)
		label.Size = UDim2.new(0.9, 0, 0.84 / n, 0)
		label.Text = text
		label.TextScaled = true
		label.Font = Enum.Font.SourceSansBold
		label.TextColor3 = fg
		label.Parent = gui
	end
	return plate
end

-- Blank screen the CarrierScreens script can feed (same layout as the ship's).
local function screen(parent, name, cf, w, h, kind, title)
	local plate = make(parent, "Part", {
		Name = name,
		Size = Vector3.new(w, h, 0.06),
		CFrame = cf,
		Color = COLOR.screen,
		Material = MAT.smooth,
	})
	decor(plate)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "ScreenGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(math.floor(w * 100), math.floor(h * 100))
	gui.LightInfluence = 0
	gui.MaxDistance = 110
	gui.Parent = plate
	local function box(nm, y, hh, color)
		local f = Instance.new("Frame")
		f.Name = nm
		f.Position = UDim2.new(0, 0, y, 0)
		f.Size = UDim2.new(1, 0, hh, 0)
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.Parent = gui
		return f
	end
	box("Background", 0, 1, COLOR.screen)
	box("Header", 0, 0.14, COLOR.consoleDark)
	local function text(nm, s, x, y, ww, hh, color)
		local t = Instance.new("TextLabel")
		t.Name = nm
		t.BackgroundTransparency = 1
		t.Position = UDim2.new(x, 0, y, 0)
		t.Size = UDim2.new(ww, 0, hh, 0)
		t.Text = s
		t.TextScaled = true
		t.Font = Enum.Font.Code
		t.TextColor3 = color
		t.ZIndex = 3
		t.Parent = gui
	end
	text("Title", title, 0.03, 0.02, 0.94, 0.1, COLOR.screenAmber)
	text("Standby", "STANDBY", 0.25, 0.5, 0.5, 0.1, COLOR.screenBlue)
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Position = UDim2.new(0, 0, 0.14, 0)
	content.Size = UDim2.new(1, 0, 0.86, 0)
	content.BackgroundTransparency = 1
	content.ZIndex = 2
	content.Parent = gui
	plate:SetAttribute("ScreenKind", kind)
	plate:SetAttribute("ScreenTitle", title)
	CollectionService:AddTag(plate, "CarrierScreen")
	return plate
end

-- Ceiling light: housing + lens (+ SurfaceLight when lit).
local function lightFixture(parent, name, pos, lit)
	decor(make(parent, "Part", {
		Name = name .. "Housing",
		Size = Vector3.new(1.4, 0.35, 4),
		CFrame = CFrame.new(pos),
		Color = COLOR.hazeDark,
	}))
	local lens = make(parent, "Part", {
		Name = name,
		Size = Vector3.new(1, 0.12, 3.6),
		CFrame = CFrame.new(pos - UP * 0.22),
		Color = COLOR.lens,
		Material = MAT.smooth,
	})
	decor(lens)
	CollectionService:AddTag(lens, "CarrierLamp")
	if lit then
		local l = Instance.new("SurfaceLight")
		l.Face = Enum.NormalId.Bottom
		l.Range = 26
		l.Brightness = 1.2
		l.Angle = 110
		l.Color = COLOR.lightWarm
		l.Shadows = false
		l.Parent = lens
	end
	for _, s in ipairs({ -1, 1 }) do
		decor(make(parent, "Part", {
			Name = name .. "Guard",
			Size = Vector3.new(0.08, 0.08, 3.7),
			CFrame = CFrame.new(pos - UP * 0.34 + Vector3.new(s * 0.38, 0, 0)),
			Color = COLOR.dark,
		}))
	end
	return lens
end

-- =============================================================
-- OBSTACLES (everything already in the hangar)
-- =============================================================

local BIN = 8

local function aabbOf(part)
	local cf, s = part.CFrame, part.Size / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local ex = math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z
	local ey = math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z
	local ez = math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z
	local p = cf.Position
	return { p.X - ex, p.Y - ey, p.Z - ez, p.X + ex, p.Y + ey, p.Z + ez, part.Name }
end

local function obstAdd(b)
	local ob = OUT.obstacles
	for k = math.floor(b[3] / BIN), math.floor(b[6] / BIN) do
		ob[k] = ob[k] or {}
		table.insert(ob[k], b)
	end
end

-- margin pads along Z (and X up to 0.2, so the safety line next to the wall
-- zone does not count as a hit)
local function isFree(x0, y0, z0, x1, y1, z1, margin)
	margin = margin or 0
	local mx = math.min(margin, 0.2)
	x0, y0, z0 = x0 - mx, y0, z0 - margin
	x1, y1, z1 = x1 + mx, y1, z1 + margin
	local ob = OUT.obstacles
	for k = math.floor(z0 / BIN), math.floor(z1 / BIN) do
		local list = ob[k]
		if list then
			for _, b in ipairs(list) do
				if b[1] < x1 and b[4] > x0 and b[2] < y1 and b[5] > y0 and b[3] < z1 and b[6] > z0 then
					return false, b
				end
			end
		end
	end
	return true
end

local IGNORE = { HangarSideWall = true, HangarForwardWall = true, HangarAftWall = true }

local function scanShip(model)
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") and (part.Transparency or 0) < 1 and not IGNORE[part.Name] then
			local b = aabbOf(part)
			local inHangar = b[4] > -WALL - 1 and b[1] < WALL + 1 and b[5] > FLOOR - 0.5 and b[2] < CEILING + 0.2
				and b[6] > -HANGAR_Z - 1 and b[3] < HANGAR_Z + 1
			local slab = b[5] <= FLOOR + 0.06 and (b[5] - b[2]) > 0.3 -- the deck itself
			local overhead = b[2] >= CEILING - 0.05 -- the gallery deck above
			if inHangar and not slab and not overhead then
				obstAdd(b)
			end
		end
	end
end

-- z ranges where the elevator doors slide along the wall, per side
-- (from the ship's own ElevatorDoorLine markings).
local function doorTracks(model)
	local tracks = { [1] = {}, [-1] = {} }
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") and part.Name == "ElevatorDoorLine" then
			local b = aabbOf(part)
			local side = (b[1] + b[4]) > 0 and 1 or -1
			table.insert(tracks[side], { b[3], b[6] })
		end
	end
	for side, list in pairs(tracks) do
		table.sort(list, function(a, b)
			return a[1] < b[1]
		end)
		local merged = {}
		for _, r in ipairs(list) do
			local last = merged[#merged]
			if last and r[1] <= last[2] + 4 then
				last[2] = math.max(last[2], r[2])
			else
				table.insert(merged, { r[1], r[2] })
			end
		end
		tracks[side] = merged
	end
	return tracks
end

local function wallBlocked(side, z0, z1, tracks)
	for _, e in ipairs(ELEVATOR_OPENINGS) do
		if e[1] == side and z1 > e[2] - e[3] and z0 < e[2] + e[3] then
			return true
		end
	end
	for _, r in ipairs(tracks[side]) do
		if z1 > r[1] - 1 and z0 < r[2] + 1 then
			return true
		end
	end
	return false
end

-- Frame for an item standing against a wall: local X along the wall,
-- origin on the floor at the footprint centre.
local function wallFrame(side, zc, depth, zInward)
	-- zInward: local +Z points into the hangar (booths). Otherwise local +Z
	-- points at the wall, so an item's front (-Z, its LookVector) faces the hangar.
	local along = zInward and Vector3.new(0, 0, side) or Vector3.new(0, 0, -side)
	local back = along:Cross(UP)
	local x = side * (WALL - WALL_GAP - depth / 2)
	return CFrame.fromMatrix(Vector3.new(x, FLOOR, zc), along, UP, back)
end

-- =============================================================
-- EQUIPMENT CATALOGUE
-- Each entry: len (along wall), depth (into hangar), h, build(it)
-- =============================================================

local function wheel(it, x, z, d, w)
	d = d or 0.9
	w = w or 0.35
	piece(it, "Wheel", Vector3.new(w, d, d), at(x, d / 2, z) * ROT_IN * ROT_IN * ROT_IN, COLOR.rubber, MAT.rubber, { shape = "Cylinder" })
end

local function caster(it, x, z)
	piece(it, "Caster", Vector3.new(0.3, 0.5, 0.5), at(x, 0.25, z) * ROT_IN, COLOR.rubber, MAT.rubber, { shape = "Cylinder", decor = true })
	piece(it, "CasterFork", Vector3.new(0.4, 0.35, 0.2), at(x, 0.6, z), COLOR.dark, MAT.metal, { decor = true })
end

local function towBar(it, x, h)
	piece(it, "TowBar", Vector3.new(2.2, 0.18, 0.18), at(x, h, 0), COLOR.yellowDark, MAT.metal, { decor = true })
	piece(it, "TowEye", Vector3.new(0.12, 0.5, 0.5), at(x + (x > 0 and 1.1 or -1.1), h, 0), COLOR.dark, MAT.metal, { shape = "Cylinder", decor = true })
end

local function label(it, text, offset, w, h, bg, fg)
	signPlate(it.model, "Label", it.frame * offset, w, h, { text }, bg or COLOR.white, fg or COLOR.black)
end

local CATALOGUE = {}

CATALOGUE.EngineStand = { len = 9, depth = 3.6, h = 4.2, build = function(it)
	local Y = COLOR.yellow
	for _, z in ipairs({ -1.3, 1.3 }) do
		piece(it, "StandRail", Vector3.new(8.4, 0.35, 0.35), at(0, 0.75, z), Y, MAT.metal)
	end
	for _, x in ipairs({ -3.9, 0, 3.9 }) do
		piece(it, "StandCross", Vector3.new(0.35, 0.35, 2.95), at(x, 0.75, 0), Y, MAT.metal, { decor = true })
	end
	for _, x in ipairs({ -3.6, 3.6 }) do
		for _, z in ipairs({ -1.3, 1.3 }) do
			caster(it, x, z)
		end
	end
	for _, x in ipairs({ -2.2, 2.2 }) do
		piece(it, "CradlePost", Vector3.new(0.4, 1.1, 2.4), at(x, 1.45, 0), Y, MAT.metal)
		piece(it, "CradleSaddle", Vector3.new(0.6, 0.3, 2.8), at(x, 2.05, 0), COLOR.rubber, MAT.rubber, { decor = true })
	end
	local cy = 3.05
	piece(it, "EngineCase", Vector3.new(6.2, 2.1, 2.1), at(0, cy, 0), COLOR.engine, MAT.metal, { shape = "Cylinder" })
	piece(it, "EngineFan", Vector3.new(1.1, 2.3, 2.3), at(-3.4, cy, 0), COLOR.engineDark, MAT.metal, { shape = "Cylinder" })
	piece(it, "IntakeCover", Vector3.new(0.15, 2.2, 2.2), at(-4.0, cy, 0), COLOR.red, MAT.smooth, { shape = "Cylinder", decor = true })
	piece(it, "Nozzle", Vector3.new(1.3, 1.7, 1.7), at(3.7, cy, 0), COLOR.engineDark, MAT.metal, { shape = "Cylinder" })
	piece(it, "NozzlePetals", Vector3.new(0.5, 1.5, 1.5), at(4.55, cy, 0), COLOR.dark, MAT.metal, { shape = "Cylinder", decor = true })
	piece(it, "ExhaustCover", Vector3.new(0.1, 1.45, 1.45), at(4.85, cy, 0), COLOR.red, MAT.smooth, { shape = "Cylinder", decor = true })
	for _, x in ipairs({ -1.8, -0.2, 1.4 }) do
		piece(it, "CaseRing", Vector3.new(0.18, 2.2, 2.2), at(x, cy, 0), COLOR.engineDark, MAT.metal, { shape = "Cylinder", decor = true })
	end
	piece(it, "Gearbox", Vector3.new(2.2, 0.7, 1.0), at(-0.8, cy - 1.25, 0.2), COLOR.engineDark, MAT.metal, { decor = true })
	piece(it, "FuelLine", Vector3.new(4.2, 0.14, 0.14), at(0.2, cy + 0.6, 1.05), COLOR.dark, MAT.metal, { decor = true })
	piece(it, "Streamer", Vector3.new(0.08, 1.2, 0.3), at(-4.05, cy - 1.4, 0.6), COLOR.red, MAT.smooth, { decor = true })
	towBar(it, -5.0, 0.75)
	label(it, "F414-GE-400  SERVICEABLE", at(0, 1.3, -1.5), 3, 0.45, COLOR.white, COLOR.black)
end }

CATALOGUE.MaintenanceStand = { len = 6.2, depth = 3.2, h = 7.4, build = function(it)
	local Y = COLOR.yellow
	local top = 5.2
	piece(it, "Platform", Vector3.new(2.8, 0.25, 3.0), at(1.6, top, 0), Y, MAT.plate)
	for _, x in ipairs({ 0.35, 2.85 }) do
		for _, z in ipairs({ -1.35, 1.35 }) do
			piece(it, "Leg", Vector3.new(0.3, top, 0.3), at(x, top / 2, z), Y, MAT.metal)
			caster(it, x, z)
		end
	end
	piece(it, "Brace", Vector3.new(2.5, 0.2, 0.2), at(1.6, 2.4, -1.35), Y, MAT.metal, { decor = true })
	piece(it, "Brace", Vector3.new(2.5, 0.2, 0.2), at(1.6, 2.4, 1.35), Y, MAT.metal, { decor = true })
	-- stairs up to the platform, running down toward -X
	local steps = 7
	for i = 1, steps do
		local h = top * i / (steps + 1)
		local x = 0.2 - (steps + 1 - i) * 0.4
		piece(it, "Tread", Vector3.new(0.45, 0.15, 2.2), at(x, h, 0), Y, MAT.plate)
	end
	local run = Vector3.new(-2.8, 0, 0)
	local len = math.sqrt(2.8 ^ 2 + top ^ 2)
	local ang = math.atan2(top, 2.8)
	for _, z in ipairs({ -1.15, 1.15 }) do
		piece(it, "Stringer", Vector3.new(len, 0.3, 0.12), at(-1.2, top / 2, z) * CFrame.Angles(0, 0, ang), Y, MAT.metal)
		piece(it, "StairRail", Vector3.new(len, 0.12, 0.12), at(-1.2, top / 2 + 2.6, z) * CFrame.Angles(0, 0, ang), Y, MAT.metal, { decor = true })
		piece(it, "RailPost", Vector3.new(0.12, 2.6, 0.12), at(-2.5, 1.3 + 0.35, z), Y, MAT.metal, { decor = true })
	end
	-- guard rails round the platform
	for _, z in ipairs({ -1.45, 1.45 }) do
		piece(it, "GuardRail", Vector3.new(2.8, 0.12, 0.12), at(1.6, top + 2.2, z), Y, MAT.metal, { decor = true })
		piece(it, "MidRail", Vector3.new(2.8, 0.1, 0.1), at(1.6, top + 1.1, z), Y, MAT.metal, { decor = true })
		for _, x in ipairs({ 0.3, 2.9 }) do
			piece(it, "RailPost", Vector3.new(0.12, 2.2, 0.12), at(x, top + 1.1, z), Y, MAT.metal, { decor = true })
		end
	end
	piece(it, "EndRail", Vector3.new(0.12, 0.12, 2.9), at(2.95, top + 2.2, 0), Y, MAT.metal, { decor = true })
	label(it, "MAINT STAND  B-4", at(1.6, 2.4, -1.47), 2.2, 0.4)
end }

local function gasCart(it, bottle, capColor, title)
	piece(it, "Frame", Vector3.new(4.4, 0.3, 2.4), at(0, 0.9, 0), COLOR.olive, MAT.metal)
	for _, x in ipairs({ -1.6, 1.6 }) do
		for _, z in ipairs({ -1.15, 1.15 }) do
			wheel(it, x, z, 1.0, 0.35)
		end
	end
	for row = 0, 1 do
		for col = 0, 1 do
			local z = -0.55 + col * 1.1
			local y = 1.6 + row * 1.0
			piece(it, "Bottle", Vector3.new(3.8, 0.95, 0.95), at(-0.1, y, z), bottle, MAT.smooth, { shape = "Cylinder" })
			piece(it, "BottleCap", Vector3.new(0.4, 0.5, 0.5), at(2.0, y, z), capColor, MAT.metal, { shape = "Cylinder", decor = true })
		end
	end
	for _, x in ipairs({ -1.9, 1.5 }) do
		piece(it, "Strap", Vector3.new(0.15, 2.1, 2.4), at(x, 2.1, 0), COLOR.dark, MAT.metal, { decor = true })
	end
	piece(it, "Regulator", Vector3.new(0.6, 0.7, 0.6), at(2.3, 2.3, 0.4), COLOR.steel, MAT.metal, { decor = true })
	piece(it, "Gauge", Vector3.new(0.1, 0.4, 0.4), at(2.3, 2.85, 0.75) * ROT_IN, COLOR.white, MAT.smooth, { shape = "Cylinder", decor = true })
	piece(it, "HoseReel", Vector3.new(0.5, 1.1, 1.1), at(2.3, 1.5, -0.4) * ROT_IN, COLOR.black, MAT.rubber, { shape = "Cylinder", decor = true })
	towBar(it, -3.2, 0.9)
	label(it, title, at(0, 1.2, -1.22), 2.4, 0.4)
end

CATALOGUE.NitrogenCart = { len = 6.4, depth = 2.6, h = 3.3, build = function(it)
	gasCart(it, COLOR.haze, COLOR.black, "NITROGEN  N2")
end }

CATALOGUE.OxygenCart = { len = 6.4, depth = 2.6, h = 3.3, build = function(it)
	gasCart(it, COLOR.o2green, COLOR.white, "OXYGEN  -  NO OIL")
end }

CATALOGUE.HydraulicMule = { len = 5.6, depth = 2.8, h = 3.6, build = function(it)
	piece(it, "Body", Vector3.new(3.8, 2.2, 2.5), at(0.2, 1.75, 0), COLOR.yellow, MAT.metal)
	piece(it, "Roof", Vector3.new(4.0, 0.15, 2.7), at(0.2, 2.92, 0), COLOR.yellowDark, MAT.metal, { decor = true })
	for _, x in ipairs({ -1.3, 1.7 }) do
		for _, z in ipairs({ -1.25, 1.25 }) do
			wheel(it, x, z, 1.0, 0.3)
		end
	end
	piece(it, "Panel", Vector3.new(1.6, 1.1, 0.08), at(-0.4, 2.1, -1.29), COLOR.consoleDark, MAT.smooth, { decor = true })
	for i = 0, 2 do
		piece(it, "Gauge", Vector3.new(0.08, 0.32, 0.32), at(-0.9 + i * 0.5, 2.35, -1.34) * ROT_IN, COLOR.white, MAT.smooth, { shape = "Cylinder", decor = true })
	end
	piece(it, "Switch", Vector3.new(0.2, 0.2, 0.1), at(-0.4, 1.8, -1.35), COLOR.red, MAT.neon, { decor = true })
	for i = 0, 5 do
		piece(it, "Louvre", Vector3.new(1.2, 0.08, 0.06), at(1.2, 1.2 + i * 0.25, -1.28), COLOR.dark, MAT.metal, { decor = true })
	end
	piece(it, "HoseCoil", Vector3.new(0.4, 1.2, 1.2), at(2.35, 2.0, 0.4) * ROT_IN, COLOR.black, MAT.rubber, { shape = "Cylinder", decor = true })
	piece(it, "HoseCoil", Vector3.new(0.4, 1.0, 1.0), at(2.35, 2.0, -0.6) * ROT_IN, COLOR.red, MAT.rubber, { shape = "Cylinder", decor = true })
	towBar(it, -2.4, 0.8)
	label(it, "HYDRAULIC TEST STAND  AHT-63", at(0.2, 0.9, -1.27), 2.8, 0.4)
end }

CATALOGUE.TireRack = { len = 6.4, depth = 2.2, h = 5.4, build = function(it)
	local S = COLOR.hazeDark
	for _, x in ipairs({ -3.0, 0, 3.0 }) do
		for _, z in ipairs({ -0.95, 0.95 }) do
			piece(it, "Upright", Vector3.new(0.2, 5.2, 0.2), at(x, 2.6, z), S, MAT.metal)
		end
	end
	for _, y in ipairs({ 0.3, 2.85 }) do
		for _, z in ipairs({ -0.95, 0.95 }) do
			piece(it, "Beam", Vector3.new(6.2, 0.2, 0.2), at(0, y, z), S, MAT.metal, { decor = true })
		end
		piece(it, "Shelf", Vector3.new(6.2, 0.08, 2.0), at(0, y + 0.08, 0), S, MAT.plate)
	end
	piece(it, "TopBeam", Vector3.new(6.2, 0.2, 0.2), at(0, 5.2, -0.95), S, MAT.metal, { decor = true })
	piece(it, "TopBeam", Vector3.new(6.2, 0.2, 0.2), at(0, 5.2, 0.95), S, MAT.metal, { decor = true })
	for _, y in ipairs({ 0.35, 2.9 }) do
		for i = 0, 4 do
			local x = -2.5 + i * 1.25
			local d = (i % 2 == 0) and 2.1 or 1.8
			piece(it, "Tire", Vector3.new(0.85, d, d), at(x, y + d / 2 + 0.05, 0), COLOR.rubber, MAT.rubber, { shape = "Cylinder" })
			piece(it, "Hub", Vector3.new(0.9, d * 0.45, d * 0.45), at(x, y + d / 2 + 0.05, 0), COLOR.steel, MAT.metal, { shape = "Cylinder", decor = true })
		end
	end
	label(it, "MAIN / NOSE GEAR TIRES", at(0, 5.45, -0.97), 3, 0.4, COLOR.yellow)
end }

CATALOGUE.ChockRack = { len = 4.6, depth = 1.4, h = 4.8, build = function(it)
	local S = COLOR.hazeDark
	for _, x in ipairs({ -2.1, 2.1 }) do
		piece(it, "Upright", Vector3.new(0.2, 4.6, 0.2), at(x, 2.3, 0.45), S, MAT.metal)
		piece(it, "Foot", Vector3.new(0.3, 0.1, 1.3), at(x, 0.05, 0), S, MAT.metal, { decor = true })
	end
	piece(it, "HookBar", Vector3.new(4.4, 0.2, 0.2), at(0, 4.3, 0.45), S, MAT.metal)
	piece(it, "Shelf", Vector3.new(4.4, 0.12, 1.2), at(0, 0.6, 0), S, MAT.plate)
	for i = 0, 6 do
		local x = -1.8 + i * 0.6
		local len = 2.6 + (i % 3) * 0.4
		piece(it, "TieDownChain", Vector3.new(0.12, len, 0.12), at(x, 4.2 - len / 2, 0.35), (i % 2 == 0) and COLOR.yellow or COLOR.dark, MAT.metal, { decor = true })
		piece(it, "ChainHook", Vector3.new(0.3, 0.25, 0.12), at(x, 4.2 - len, 0.35), COLOR.dark, MAT.metal, { decor = true })
	end
	for i = 0, 3 do
		local x = -1.6 + i * 1.05
		piece(it, "Chock", Vector3.new(0.8, 0.5, 1.0), at(x, 0.92, 0) * CFrame.Angles(0, 0, 0), COLOR.yellow, MAT.smooth, { class = "WedgePart" })
		piece(it, "ChockRope", Vector3.new(0.06, 0.06, 0.9), at(x + 0.3, 0.92, -0.1), COLOR.white, MAT.smooth, { decor = true })
	end
	label(it, "CHOCKS & CHAINS", at(0, 4.65, 0.34), 2.4, 0.4, COLOR.yellow)
end }

CATALOGUE.Workbench = { len = 6.4, depth = 2.4, h = 6.6, build = function(it)
	piece(it, "BenchTop", Vector3.new(6.2, 0.2, 2.2), at(0, 3.0, 0), COLOR.wood, MAT.wood)
	for _, x in ipairs({ -2.9, 2.9 }) do
		for _, z in ipairs({ -0.9, 0.9 }) do
			piece(it, "BenchLeg", Vector3.new(0.2, 2.9, 0.2), at(x, 1.45, z), COLOR.hazeDark, MAT.metal)
		end
	end
	piece(it, "LowerShelf", Vector3.new(6.0, 0.1, 2.0), at(0, 0.6, 0), COLOR.hazeDark, MAT.plate, { decor = true })
	piece(it, "Drawers", Vector3.new(1.8, 1.8, 2.0), at(2.0, 2.0, 0), COLOR.red, MAT.metal)
	for i = 0, 2 do
		piece(it, "DrawerPull", Vector3.new(0.8, 0.08, 0.08), at(2.0, 1.5 + i * 0.55, -1.03), COLOR.steel, MAT.metal, { decor = true })
	end
	piece(it, "Vise", Vector3.new(0.6, 0.5, 0.7), at(-2.4, 3.35, -0.6), COLOR.blue, MAT.metal, { decor = true })
	piece(it, "ViseHandle", Vector3.new(0.06, 0.06, 0.8), at(-2.4, 3.3, -1.1), COLOR.steel, MAT.metal, { decor = true })
	piece(it, "ToolBox", Vector3.new(1.0, 0.5, 0.5), at(0.6, 3.35, -0.2), COLOR.red, MAT.metal, { decor = true })
	piece(it, "Manual", Vector3.new(0.7, 0.08, 0.9), at(-0.8, 3.14, -0.2), COLOR.blue, MAT.smooth, { decor = true })
	piece(it, "LampArm", Vector3.new(0.08, 1.4, 0.08), at(-1.6, 3.8, 0.8), COLOR.dark, MAT.metal, { decor = true })
	piece(it, "LampHead", Vector3.new(0.5, 0.3, 0.5), at(-1.6, 4.45, 0.6), COLOR.dark, MAT.metal, { decor = true })
	-- tool board on the hangar wall behind the bench
	local wz = 1.1
	piece(it, "ToolBoard", Vector3.new(6.0, 2.8, 0.1), at(0, 4.9, wz), COLOR.white, MAT.smooth)
	for i = 0, 9 do
		local x = -2.6 + i * 0.58
		local h = 0.6 + (i % 3) * 0.3
		piece(it, "Tool", Vector3.new(0.12, h, 0.08), at(x, 5.2 - h / 2 + 0.3, wz - 0.08), (i % 4 == 0) and COLOR.red or COLOR.dark, MAT.metal, { decor = true })
		piece(it, "ToolShadow", Vector3.new(0.2, h + 0.1, 0.02), at(x, 5.2 - h / 2 + 0.3, wz - 0.05), COLOR.black, MAT.smooth, { decor = true })
	end
	label(it, "TOOL CONTROL - SIGN OUT ALL TOOLS", at(0, 6.5, wz - 0.06), 4.4, 0.45, COLOR.red, COLOR.white)
end }

CATALOGUE.Forklift = { len = 7.0, depth = 3.0, h = 6.0, build = function(it)
	local Y = COLOR.yellow
	piece(it, "Chassis", Vector3.new(4.2, 1.2, 2.6), at(0.2, 1.1, 0), Y, MAT.metal)
	piece(it, "Counterweight", Vector3.new(1.2, 1.6, 2.6), at(2.5, 1.3, 0), COLOR.dark, MAT.metal)
	for _, x in ipairs({ -1.2, 1.9 }) do
		for _, z in ipairs({ -1.2, 1.2 }) do
			wheel(it, x, z, 1.1, 0.5)
		end
	end
	local seat = piece(it, "Seat", Vector3.new(1.0, 0.3, 1.0), at(0.8, 1.9, 0), COLOR.black, MAT.rubber, { class = "Seat" })
	seat.CFrame = it.frame * at(0.8, 1.9, 0) * CFrame.Angles(0, math.rad(90), 0)
	piece(it, "SeatBack", Vector3.new(0.2, 1.0, 1.0), at(1.35, 2.5, 0), COLOR.black, MAT.rubber, { decor = true })
	piece(it, "Steering", Vector3.new(0.1, 0.7, 0.7), at(-0.3, 2.6, 0) * CFrame.Angles(0, 0, math.rad(60)), COLOR.black, MAT.rubber, { shape = "Cylinder", decor = true })
	for _, x in ipairs({ -0.6, 1.8 }) do
		for _, z in ipairs({ -1.15, 1.15 }) do
			piece(it, "CagePost", Vector3.new(0.15, 2.8, 0.15), at(x, 3.1, z), COLOR.dark, MAT.metal, { decor = true })
		end
	end
	piece(it, "CageRoof", Vector3.new(2.6, 0.15, 2.5), at(0.6, 4.5, 0), COLOR.dark, MAT.metal)
	piece(it, "Beacon", Vector3.new(0.35, 0.3, 0.35), at(1.4, 4.75, 0), Color3.fromRGB(255, 160, 20), MAT.neon, { decor = true })
	for _, z in ipairs({ -0.7, 0.7 }) do
		piece(it, "Mast", Vector3.new(0.25, 5.4, 0.25), at(-2.05, 2.9, z), COLOR.dark, MAT.metal)
		piece(it, "Fork", Vector3.new(2.4, 0.12, 0.35), at(-3.25, 0.25, z), COLOR.dark, MAT.metal)
	end
	piece(it, "Carriage", Vector3.new(0.2, 1.2, 1.8), at(-2.2, 0.85, 0), COLOR.dark, MAT.metal, { decor = true })
	label(it, "NO RIDERS", at(2.5, 1.6, -1.32), 1.1, 0.4, COLOR.white, COLOR.red)
end }

CATALOGUE.DropTanks = { len = 10.4, depth = 3.4, h = 3.2, build = function(it)
	piece(it, "TrailerFrame", Vector3.new(8.6, 0.3, 2.6), at(0, 0.85, 0), COLOR.yellow, MAT.metal)
	for _, x in ipairs({ -3.2, 3.2 }) do
		for _, z in ipairs({ -1.3, 1.3 }) do
			wheel(it, x, z, 1.0, 0.35)
		end
	end
	for _, z in ipairs({ -0.75, 0.75 }) do
		local y = 1.95
		piece(it, "TankBody", Vector3.new(6.4, 1.4, 1.4), at(0, y, z), COLOR.haze, MAT.smooth, { shape = "Cylinder" })
		piece(it, "TankNose", Vector3.new(1.0, 1.05, 1.05), at(-3.7, y, z), COLOR.haze, MAT.smooth, { shape = "Cylinder" })
		piece(it, "TankTip", Vector3.new(0.6, 0.6, 0.6), at(-4.45, y, z), COLOR.haze, MAT.smooth, { shape = "Cylinder", decor = true })
		piece(it, "TankTail", Vector3.new(0.9, 0.9, 0.9), at(3.65, y, z), COLOR.haze, MAT.smooth, { shape = "Cylinder" })
		piece(it, "TankFin", Vector3.new(0.9, 0.08, 0.8), at(3.8, y, z) * CFrame.Angles(math.rad(45), 0, 0), COLOR.haze, MAT.smooth, { decor = true })
		piece(it, "Band", Vector3.new(0.15, 1.45, 1.45), at(1.5, y, z), COLOR.yellow, MAT.smooth, { shape = "Cylinder", decor = true })
		for _, x in ipairs({ -2, 2 }) do
			piece(it, "Cradle", Vector3.new(0.4, 0.5, 1.4), at(x, 1.25, z), COLOR.yellowDark, MAT.metal, { decor = true })
		end
	end
	towBar(it, -5.1, 0.85)
	label(it, "330 GAL EXTERNAL TANKS - EMPTY", at(0, 0.85, -1.33), 3.2, 0.3)
end }

CATALOGUE.HazmatLocker = { len = 3.4, depth = 1.8, h = 6.2, build = function(it)
	piece(it, "Locker", Vector3.new(3.2, 6.0, 1.6), at(0, 3.0, 0), COLOR.yellow, MAT.metal)
	piece(it, "DoorSplit", Vector3.new(0.05, 5.6, 0.04), at(0, 3.0, -0.82), COLOR.dark, MAT.metal, { decor = true })
	for _, x in ipairs({ -0.25, 0.25 }) do
		piece(it, "Handle", Vector3.new(0.08, 0.7, 0.08), at(x, 3.0, -0.86), COLOR.dark, MAT.metal, { decor = true })
	end
	for _, y in ipairs({ 0.5, 5.6 }) do
		piece(it, "Vent", Vector3.new(0.8, 0.3, 0.05), at(0, y, -0.83), COLOR.dark, MAT.metal, { decor = true })
	end
	signPlate(it.model, "Label", it.frame * at(0, 4.4, -0.84), 2.6, 1.0, { "FLAMMABLE", "KEEP FIRE AWAY" }, COLOR.yellow, COLOR.red)
	signPlate(it.model, "Label", it.frame * at(0, 2.2, -0.84), 1.4, 0.5, { "HAZMAT" }, COLOR.red, COLOR.white)
end }

CATALOGUE.DrumPallet = { len = 3.4, depth = 3.2, h = 3.6, build = function(it)
	piece(it, "SpillPallet", Vector3.new(3.2, 0.6, 3.0), at(0, 0.3, 0), COLOR.yellow, MAT.smooth)
	piece(it, "Grate", Vector3.new(3.0, 0.05, 2.8), at(0, 0.62, 0), COLOR.dark, MAT.plate, { decor = true })
	local colors = { COLOR.blue, COLOR.dark, COLOR.blue, COLOR.red }
	local i = 0
	for _, x in ipairs({ -0.75, 0.75 }) do
		for _, z in ipairs({ -0.7, 0.7 }) do
			i = i + 1
			piece(it, "Drum", Vector3.new(2.8, 1.35, 1.35), at(x, 2.05, z) * ROT_UP, colors[i], MAT.metal, { shape = "Cylinder" })
			for _, y in ipairs({ 1.2, 2.9 }) do
				piece(it, "DrumRib", Vector3.new(0.08, 1.4, 1.4), at(x, y, z) * ROT_UP, colors[i], MAT.metal, { shape = "Cylinder", decor = true })
			end
			piece(it, "Bung", Vector3.new(0.1, 0.25, 0.25), at(x + 0.3, 3.46, z) * ROT_UP, COLOR.steel, MAT.metal, { shape = "Cylinder", decor = true })
		end
	end
	label(it, "USED OIL - JP-5 WASTE", at(0, 2.1, -1.39), 1.2, 0.5, COLOR.white, COLOR.red)
end }

CATALOGUE.PKPCart = { len = 1.8, depth = 1.8, h = 3.6, build = function(it)
	local body = piece(it, "ExtinguisherBottle", Vector3.new(2.8, 1.1, 1.1), at(0, 1.9, 0.1) * ROT_UP, COLOR.red, MAT.smooth, { shape = "Cylinder" })
	body.Name = "PKPExtinguisher"
	piece(it, "ExtinguisherTop", Vector3.new(0.3, 0.5, 0.5), at(0, 3.45, 0.1) * ROT_UP, COLOR.dark, MAT.metal, { shape = "Cylinder", decor = true })
	piece(it, "ExtinguisherAxle", Vector3.new(1.6, 0.12, 0.12), at(0, 0.45, 0.35), COLOR.dark, MAT.metal, { decor = true })
	for _, x in ipairs({ -0.7, 0.7 }) do
		piece(it, "ExtinguisherWheel", Vector3.new(0.25, 0.9, 0.9), at(x, 0.45, 0.35), COLOR.rubber, MAT.rubber, { shape = "Cylinder", decor = true })
	end
	piece(it, "ExtinguisherHandle", Vector3.new(1.2, 0.1, 0.1), at(0, 3.1, 0.7), COLOR.dark, MAT.metal, { decor = true })
	piece(it, "ExtinguisherHose", Vector3.new(0.12, 1.8, 0.12), at(0.45, 2.2, -0.45), COLOR.black, MAT.rubber, { decor = true })
	label(it, "PKP", at(0, 2.2, -0.47), 0.6, 0.35, COLOR.white, COLOR.red)
end }

CATALOGUE.FODCans = { len = 2.8, depth = 1.4, h = 1.6, build = function(it)
	for _, x in ipairs({ -0.7, 0.7 }) do
		piece(it, "FODCan", Vector3.new(1.4, 1.1, 1.1), at(x, 0.7, 0) * ROT_UP, COLOR.yellow, MAT.smooth, { shape = "Cylinder" })
		piece(it, "FODLid", Vector3.new(0.1, 1.15, 1.15), at(x, 1.42, 0) * ROT_UP, COLOR.dark, MAT.smooth, { shape = "Cylinder", decor = true })
		label(it, "FOD", at(x, 0.8, -0.56), 0.6, 0.35, COLOR.yellow, COLOR.black)
	end
end }

CATALOGUE.TowBarRack = { len = 8.0, depth = 1.6, h = 3.2, build = function(it)
	local S = COLOR.hazeDark
	for _, x in ipairs({ -3.6, 0, 3.6 }) do
		piece(it, "RackPost", Vector3.new(0.2, 3.0, 0.2), at(x, 1.5, 0.3), S, MAT.metal)
		piece(it, "RackFoot", Vector3.new(0.3, 0.1, 1.4), at(x, 0.05, 0), S, MAT.metal, { decor = true })
		for _, y in ipairs({ 1.2, 2.2 }) do
			piece(it, "RackArm", Vector3.new(0.12, 0.12, 0.9), at(x, y, -0.15), S, MAT.metal, { decor = true })
		end
	end
	for _, y in ipairs({ 1.35, 2.35 }) do
		piece(it, "AircraftTowBar", Vector3.new(7.6, 0.25, 0.25), at(0, y, -0.25), COLOR.yellow, MAT.metal)
		piece(it, "TowBarHead", Vector3.new(0.5, 0.45, 0.45), at(3.85, y, -0.25), COLOR.dark, MAT.metal, { decor = true })
		piece(it, "TowBarWheel", Vector3.new(0.2, 0.6, 0.6), at(-3.4, y - 0.35, -0.25) * ROT_IN, COLOR.rubber, MAT.rubber, { shape = "Cylinder", decor = true })
	end
	label(it, "UNIVERSAL TOW BARS", at(0, 3.05, 0.18), 2.6, 0.35, COLOR.yellow)
end }

-- Placement order (cycles). Heavier / bigger items first so they get room.
local ORDER = {
	"EngineStand", "ChockRack", "MaintenanceStand", "PKPCart", "NitrogenCart", "Workbench",
	"HydraulicMule", "FODCans", "TireRack", "DrumPallet", "Forklift", "TowBarRack",
	"OxygenCart", "HazmatLocker", "DropTanks", "PKPCart", "EngineStand", "FODCans",
}

-- =============================================================
-- PLACEMENT
-- =============================================================

local function newItem(name, frame)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = OUT.equipment
	return { model = model, frame = frame }
end

local function claim(x0, y0, z0, x1, y1, z1, name)
	obstAdd({ math.min(x0, x1), y0, math.min(z0, z1), math.max(x0, x1), y1, math.max(z0, z1), name })
end

local function placeEquipment(tracks)
	local count = 0
	local rng = OUT.rng
	for _, side in ipairs({ 1, -1 }) do
		local idx = (side == 1) and 1 or 8
		local z = -HANGAR_Z + 2
		while z < HANGAR_Z - 2 do
			local placed = false
			for attempt = 0, 3 do
				local name = ORDER[(idx + attempt - 1) % #ORDER + 1]
				local spec = CATALOGUE[name]
				local z0, z1 = z, z + spec.len
				local xIn = side * (WALL - WALL_GAP - spec.depth)
				local xOut = side * (WALL - WALL_GAP)
				if z1 < HANGAR_Z - 1 and math.abs(xIn) >= SAFETY_X + 0.3
					and not wallBlocked(side, z0, z1, tracks)
					and isFree(math.min(xIn, xOut), FLOOR + 0.001, z0, math.max(xIn, xOut), FLOOR + spec.h, z1, 0.8) then
					local frame = wallFrame(side, (z0 + z1) / 2, spec.depth)
					local first = #OUT.parts + 1
					local it = newItem(name, frame)
					spec.build(it)
					-- check the real extent (tow bars, handles...) before keeping it
					local b = { math.huge, math.huge, math.huge, -math.huge, -math.huge, -math.huge }
					for i = first, #OUT.parts do
						local a = aabbOf(OUT.parts[i])
						for k = 1, 3 do
							b[k] = math.min(b[k], a[k])
							b[k + 3] = math.max(b[k + 3], a[k + 3])
						end
					end
					if isFree(b[1], math.max(b[2], FLOOR + 0.001), b[3], b[4], b[5], b[6], 0.3) and math.abs(side == 1 and b[1] or b[4]) >= SAFETY_X + 0.2 then
						claim(b[1], FLOOR, b[3], b[4], b[5], b[6], name)
						count = count + 1
						idx = idx + attempt + 1
						z = b[6] + 2 + rng:NextInteger(0, 5)
						placed = true
						break
					else
						for i = #OUT.parts, first, -1 do
							table.remove(OUT.parts, i)
						end
						it.model:Destroy()
					end
				end
			end
			if not placed then
				z = z + 1
			end
		end
	end
	return count
end

-- =============================================================
-- CONFLAG STATIONS
-- =============================================================

local BOOTH = { len = 12, depth = 4.6, floorY = 29, height = 7.5 }

local function buildConflag(n, side, z0, tracks)
	local L, D = BOOTH.len, BOOTH.depth
	local fy = BOOTH.floorY
	local frame = wallFrame(side, z0 + L / 2, D, true) * CFrame.new(0, 0, -(WALL_GAP - 0.2)) -- flush with the wall -- local X along wall, Z into hangar
	local it = newItem("ConflagStation" .. n, frame)
	it.model.Parent = OUT.folder
	local W = COLOR.wall
	local hz = D / 2 -- inboard face at local z = +hz, wall at -hz
	local t = 0.3
	local hatchX0, hatchX1 = L / 2 - 2.8, L / 2 - 0.3 -- hatch at the +X end, against the wall
	local hatchZ0, hatchZ1 = -hz, -hz + 2.6
	-- floor (in pieces round the hatch)
	piece(it, "BoothFloor", Vector3.new(hatchX0 + L / 2, 0.5, D), at((-L / 2 + hatchX0) / 2, fy - FLOOR - 0.25, 0), W, MAT.plate)
	piece(it, "BoothFloor", Vector3.new(L / 2 - hatchX0, 0.5, hz - hatchZ1), at((hatchX0 + L / 2) / 2, fy - FLOOR - 0.25, (hatchZ1 + hz) / 2), W, MAT.plate)
	piece(it, "BoothFloor", Vector3.new(0.3, 0.5, hatchZ1 - hatchZ0), at(L / 2 - 0.15, fy - FLOOR - 0.25, (hatchZ0 + hatchZ1) / 2), W, MAT.plate)
	piece(it, "DeckTile", Vector3.new(hatchX0 + L / 2 - 0.6, 0.04, D - 0.8), at((-L / 2 + hatchX0) / 2 + 0.3, fy - FLOOR + 0.02, 0.2), Color3.fromRGB(52, 70, 80), MAT.paint, { decor = true })
	-- hatch coaming (yellow)
	piece(it, "HatchCoaming", Vector3.new(0.15, 0.3, hatchZ1 - hatchZ0), at(hatchX0 - 0.07, fy - FLOOR + 0.15, (hatchZ0 + hatchZ1) / 2), COLOR.yellow, MAT.paint, { decor = true })
	piece(it, "HatchCoaming", Vector3.new(hatchX1 - hatchX0 + 0.15, 0.3, 0.15), at((hatchX0 + hatchX1) / 2, fy - FLOOR + 0.15, hatchZ1 + 0.07), COLOR.yellow, MAT.paint, { decor = true })
	-- hatch rail on the room side
	piece(it, "HatchRail", Vector3.new(0.12, 0.12, 2.7), at(hatchX0 - 0.1, fy - FLOOR + 3.4, (hatchZ0 + hatchZ1) / 2 + 0.05), COLOR.yellow, MAT.metal, { decor = true })
	piece(it, "HatchRailPost", Vector3.new(0.12, 3.4, 0.12), at(hatchX0 - 0.1, fy - FLOOR + 1.7, hatchZ1), COLOR.yellow, MAT.metal, { decor = true })
	-- diagonal struts under the booth, from the wall up to the floor edge
	for _, x in ipairs({ -L / 2 + 1, 0, hatchX0 - 1 }) do
		local a = Vector3.new(x, fy - FLOOR - 3.4, -hz + 0.1)
		local b = Vector3.new(x, fy - FLOOR - 0.5, hz - 0.4)
		local mid = (a + b) / 2
		local strut = piece(it, "BoothStrut", Vector3.new(0.3, 0.3, (b - a).Magnitude), at(0, 0, 0), W, MAT.paint)
		strut.CFrame = frame * CFrame.lookAt(mid, b)
		piece(it, "StrutFoot", Vector3.new(0.6, 0.8, 0.15), at(x, fy - FLOOR - 3.4, -hz + 0.08), W, MAT.paint, { decor = true })
	end
	local y0 = fy - FLOOR
	local H = BOOTH.height
	-- end walls
	for _, s in ipairs({ -1, 1 }) do
		local x = s * (L / 2 - t / 2)
		piece(it, "BoothEndWall", Vector3.new(t, 2.2, D), at(x, y0 + 1.1, 0), W, MAT.paint)
		piece(it, "BoothEndWall", Vector3.new(t, 1.4, D), at(x, y0 + H - 0.7, 0), W, MAT.paint)
		piece(it, "BoothEndWall", Vector3.new(t, H - 3.6, 1.4), at(x, y0 + 2.2 + (H - 3.6) / 2, -hz + 0.7), W, MAT.paint)
		piece(it, "BoothEndWall", Vector3.new(t, H - 3.6, 0.8), at(x, y0 + 2.2 + (H - 3.6) / 2, hz - 0.4), W, MAT.paint)
		piece(it, "EndWindow", Vector3.new(0.1, H - 3.6, D - 2.2), at(x, y0 + 2.2 + (H - 3.6) / 2, -hz + 1.4 + (D - 2.2) / 2), COLOR.glass, MAT.glass, { transparency = 0.6 })
	end
	-- inboard wall: bulwark, sloped glass band, header
	piece(it, "Bulwark", Vector3.new(L, 2.4, t), at(0, y0 + 1.2, hz - t / 2), W, MAT.paint)
	local gh = H - 2.4 - 1.0
	local slope = math.rad(12)
	local glassZ = hz - t / 2 + math.sin(slope) * gh / 2
	piece(it, "BoothGlass", Vector3.new(L - 0.6, gh, 0.12), at(0, y0 + 2.4 + gh / 2, glassZ) * CFrame.Angles(-slope, 0, 0), COLOR.glass, MAT.glass, { transparency = 0.6 })
	for i = 0, 4 do
		local x = -L / 2 + 0.3 + i * (L - 0.6) / 4
		piece(it, "Mullion", Vector3.new(0.18, gh, 0.22), at(x, y0 + 2.4 + gh / 2, glassZ) * CFrame.Angles(-slope, 0, 0), COLOR.dark, MAT.metal, { decor = true })
	end
	piece(it, "Header", Vector3.new(L, 1.0, t + math.sin(slope) * gh), at(0, y0 + H - 0.5, hz - t / 2 + math.sin(slope) * gh / 2), W, MAT.paint)
	piece(it, "BoothRoof", Vector3.new(L + 0.4, 0.4, D + math.sin(slope) * gh + 0.4), at(0, y0 + H + 0.2, math.sin(slope) * gh / 2), COLOR.hazeDark, MAT.paint)
	piece(it, "Visor", Vector3.new(L + 0.4, 0.15, 1.0), at(0, y0 + H - 0.3, hz + math.sin(slope) * gh + 0.4), COLOR.dark, MAT.metal, { decor = true })
	-- sign under the window, facing the hangar
	signPlate(it.model, "StationSign", frame * at(0, y0 + 1.2, hz + 0.05) * CFrame.Angles(0, math.rad(180), 0),
		7, 1.2, { "CONFLAG STATION " .. n }, COLOR.red, COLOR.white)
	-- inside: console along the window
	local cz = hz - t - 0.8
	piece(it, "ConsoleDesk", Vector3.new(8, 2.6, 1.5), at(-1.6, y0 + 1.3, cz), COLOR.console, MAT.metal)
	piece(it, "ConsoleTop", Vector3.new(8, 0.5, 1.1), at(-1.6, y0 + 2.75, cz + 0.1) * CFrame.Angles(math.rad(-20), 0, 0), COLOR.consoleDark, MAT.metal)
	for g = 0, 5 do
		local x = -5.0 + g * 1.3
		piece(it, "SprinklerButton", Vector3.new(0.4, 0.12, 0.3), at(x, y0 + 3.02, cz - 0.05) * CFrame.Angles(math.rad(-20), 0, 0), COLOR.red, MAT.neon, { decor = true })
		piece(it, "SprinklerLamp", Vector3.new(0.2, 0.1, 0.15), at(x + 0.35, y0 + 3.0, cz + 0.15) * CFrame.Angles(math.rad(-20), 0, 0), COLOR.green, MAT.neon, { decor = true })
	end
	piece(it, "DivisionDoorSwitch", Vector3.new(0.6, 0.15, 0.4), at(1.6, y0 + 3.0, cz) * CFrame.Angles(math.rad(-20), 0, 0), COLOR.yellow, MAT.smooth, { decor = true })
	piece(it, "Handset", Vector3.new(0.7, 0.2, 0.25), at(2.1, y0 + 2.75, cz - 0.6), COLOR.black, MAT.smooth, { decor = true })
	signPlate(it.model, "ConsoleLabel", frame * at(-1.6, y0 + 2.0, cz - 0.77), 5, 0.45, { "AFFF SPRINKLER GROUPS 1 - 6" }, COLOR.consoleDark, COLOR.white)
	-- CCTV screens on the wall side, and one above the console
	for i = 0, 2 do
		screen(it.model, "CCTVScreen", frame * at(-4.2 + i * 2.8, y0 + 4.6, -hz + 0.08) * CFrame.Angles(0, math.rad(180), 0), 2.4, 1.5, "cctv", "HANGAR BAY " .. n .. " CCTV " .. (i + 1))
		piece(it, "ScreenBezel", Vector3.new(2.6, 1.7, 0.1), at(-4.2 + i * 2.8, y0 + 4.6, -hz + 0.03), COLOR.consoleDark, MAT.metal, { decor = true })
	end
	-- chairs facing the window
	for _, x in ipairs({ -3.6, 0.4 }) do
		local seat = piece(it, "ConflagChair", Vector3.new(1.2, 0.3, 1.2), at(x, y0 + 1.6, cz - 1.5), COLOR.chair, MAT.smooth, { class = "Seat" })
		seat.CFrame = frame * at(x, y0 + 1.6, cz - 1.5) * CFrame.Angles(0, math.rad(180), 0) -- faces the window
		piece(it, "ChairBack", Vector3.new(1.2, 1.4, 0.2), at(x, y0 + 2.4, cz - 2.1), COLOR.chair, MAT.smooth, { decor = true })
		piece(it, "ChairPost", Vector3.new(0.2, 1.4, 0.2), at(x, y0 + 0.75, cz - 1.5), COLOR.dark, MAT.metal, { decor = true })
		piece(it, "ChairBase", Vector3.new(1.0, 0.1, 1.0), at(x, y0 + 0.05, cz - 1.5), COLOR.dark, MAT.metal, { decor = true })
	end
	-- annunciator panel, binder shelf, sound-powered phone, clock (end wall)
	local ex = -L / 2 + t + 0.02
	piece(it, "AnnunciatorPanel", Vector3.new(0.08, 1.6, 2.6), at(ex, y0 + 4.6, 0.2), COLOR.consoleDark, MAT.metal, { decor = true })
	for r = 0, 2 do
		for c = 0, 4 do
			local lit = (r * 5 + c) % 4
			local col = (lit == 0) and COLOR.red or ((lit == 1) and COLOR.yellow or COLOR.green)
			piece(it, "AnnunciatorLamp", Vector3.new(0.06, 0.3, 0.38), at(ex + 0.06, y0 + 4.1 + r * 0.45, -0.75 + c * 0.48), col, MAT.neon, { decor = true })
		end
	end
	signPlate(it.model, "AnnunciatorLabel", frame * at(ex + 0.06, y0 + 5.6, 0.2) * CFrame.Angles(0, math.rad(-90), 0), 2.4, 0.35, { "AFFF / SPRINKLER STATUS" }, COLOR.consoleDark, COLOR.white)
	piece(it, "BinderShelf", Vector3.new(2.2, 0.12, 0.7), at(1.0, y0 + 5.9, -hz + 0.4), COLOR.hazeDark, MAT.metal, { decor = true })
	for b = 0, 5 do
		local bc = ({ COLOR.blue, COLOR.red, COLOR.black, COLOR.yellow })[b % 4 + 1]
		piece(it, "Binder", Vector3.new(0.28, 0.9, 0.6), at(0.1 + b * 0.32, y0 + 6.42, -hz + 0.4), bc, MAT.smooth, { decor = true })
	end
	piece(it, "SPPhoneBox", Vector3.new(0.7, 1.0, 0.35), at(2.6, y0 + 4.2, -hz + 0.2), COLOR.dark, MAT.metal, { decor = true })
	piece(it, "SPPhoneHandset", Vector3.new(0.2, 0.75, 0.25), at(2.6, y0 + 4.2, -hz + 0.45), COLOR.black, MAT.smooth, { decor = true })
	piece(it, "WallClock", Vector3.new(0.08, 0.9, 0.9), at(L / 2 - t - 0.05, y0 + 5.6, 0.6), COLOR.white, MAT.smooth, { shape = "Cylinder", decor = true })
	piece(it, "Clipboard", Vector3.new(0.6, 0.05, 0.8), at(-1.0, y0 + 2.98, cz - 0.1) * CFrame.Angles(math.rad(-20), 0, 0), COLOR.wood, MAT.wood, { decor = true })
	-- light, extinguisher, phone
	lightFixture(it.model, "BoothLight", (frame * at(-1.5, y0 + H - 0.25, -0.2)).Position, true)
	piece(it, "Extinguisher", Vector3.new(1.4, 0.5, 0.5), at(-L / 2 + 0.6, y0 + 0.9, -hz + 0.5) * ROT_UP, COLOR.red, MAT.smooth, { shape = "Cylinder", decor = true })
	-- caged ladder from the hangar deck up through the hatch
	local lx = (hatchX0 + hatchX1) / 2
	local lz = -hz + 0.9
	local top = y0 + 3.4
	for _, s in ipairs({ -0.75, 0.75 }) do
		piece(it, "LadderRail", Vector3.new(0.15, top, 0.15), at(lx + s, top / 2, lz), COLOR.yellow, MAT.metal, { decor = true })
		piece(it, "LadderStandoff", Vector3.new(0.12, 0.12, 0.9), at(lx + s, 1.5, lz - 0.5), COLOR.yellow, MAT.metal, { decor = true })
	end
	for i = 1, math.floor((y0 - 0.2) / 1) do
		piece(it, "Rung", Vector3.new(1.5, 0.12, 0.12), at(lx, i * 1.0, lz), COLOR.yellow, MAT.metal, { decor = true })
	end
	-- climbable core (invisible truss), same as Roblox ladders
	local truss = piece(it, "LadderClimb", Vector3.new(2, y0 + 0.5, 2), at(lx, (y0 + 0.5) / 2, lz - 0.05), COLOR.yellow, MAT.metal, { class = "TrussPart", transparency = 1 })
	truss.CanQuery = false
	local cageFrom = 7.5
	for i = 0, math.floor((y0 - cageFrom) / 2.2) do
		local y = cageFrom + i * 2.2
		piece(it, "CageHoop", Vector3.new(1.9, 0.12, 0.12), at(lx, y, lz + 1.3), COLOR.yellow, MAT.metal, { decor = true })
		for _, s in ipairs({ -0.95, 0.95 }) do
			piece(it, "CageHoopSide", Vector3.new(0.12, 0.12, 1.3), at(lx + s, y, lz + 0.65), COLOR.yellow, MAT.metal, { decor = true })
		end
	end
	for _, s in ipairs({ -0.95, 0, 0.95 }) do
		local zz = (s == 0) and lz + 1.3 or lz + 0.65
		piece(it, "CageBar", Vector3.new(0.1, y0 - cageFrom, 0.1), at(lx + s, (cageFrom + y0) / 2, zz), COLOR.yellow, MAT.metal, { decor = true })
	end
	signPlate(it.model, "LadderSign", frame * at(lx, 5.5, lz + 1.4) * CFrame.Angles(0, math.rad(180), 0), 1.8, 0.8, { "CONFLAG " .. n, "AUTHORIZED ONLY" }, COLOR.yellow, COLOR.black)
	-- claims
	local xa, xb = side * (WALL - 0.2 - D), side * (WALL + 0.1)
	claim(xa, fy - 3.5, z0, xb, fy + H + 0.5, z0 + L, "ConflagStation")
	local lzw = (frame * at(lx, 0, lz)).Position
	claim(lzw.X - 1.5, FLOOR, lzw.Z - 1.5, lzw.X + 1.5, fy, lzw.Z + 1.5, "ConflagLadder")
	-- keep the ladder foot clear
	claim(lzw.X - side * 3, FLOOR, lzw.Z - 1.5, lzw.X, FLOOR + 3, lzw.Z + 1.5, "ConflagLadderFoot")
end

local function placeConflags(tracks)
	local placed = 0
	for n, bay in ipairs(BAYS) do
		local mid = (bay[1] + bay[2]) / 2
		local done = false
		for off = 0, 90 do
			for _, sgn in ipairs({ 1, -1 }) do
				for _, side in ipairs({ -1, 1 }) do
					if not done then
						local z0 = mid + sgn * off - BOOTH.len / 2
						local z1 = z0 + BOOTH.len
						if z0 > bay[1] + 4 and z1 < bay[2] - 4 and not wallBlocked(side, z0 - 2, z1 + 2, tracks) then
							local xa, xb = side * (WALL - 0.2 - BOOTH.depth), side * (WALL - 0.05)
							local okBooth = isFree(math.min(xa, xb), BOOTH.floorY - 3.6, z0, math.max(xa, xb), BOOTH.floorY + BOOTH.height + 0.6, z1, 0.5)
							-- ladder column at the booth's far end (local +X)
							local lzc = (side == 1) and (z1 - 1.55) or (z0 + 1.55)
							local lx = side * (WALL - 0.2 - BOOTH.depth / 2 + BOOTH.depth / 2 - 0.9)
							local okLadder = isFree(math.min(lx, lx - side * 3.2), FLOOR + 0.001, lzc - 1.6, math.max(lx, lx - side * 3.2), BOOTH.floorY, lzc + 1.6, 0.4)
							if okBooth and okLadder then
								buildConflag(n, side, z0, tracks)
								placed = placed + 1
								done = true
							end
						end
					end
				end
			end
			if done then
				break
			end
		end
	end
	return placed
end

-- =============================================================
-- SMALL HANGAR ROOMS: tool crib, parts cage, maintenance office
-- Walk-in rooms against the hangar wall (open doorway at one end).
-- =============================================================

local ROOM = { len = 12, depth = 4.2, h = 8.5 }

local function smallRoom(kind, n, side, z0)
	local L, D, H = ROOM.len, ROOM.depth, ROOM.h
	local frame = wallFrame(side, z0 + L / 2, D, true) * CFrame.new(0, 0, -(WALL_GAP - 0.2))
	local names = { toolcrib = "ToolCrib", parts = "PartsCage", office = "MaintOffice" }
	local it = newItem(names[kind] .. n, frame)
	it.model.Parent = OUT.folder
	local hz = D / 2
	local t = 0.25
	local W = COLOR.wall
	local mesh = kind ~= "office"
	local doorX0, doorX1 = L / 2 - 3.4, L / 2 - 0.5
	local doorH = 7
	-- deck plate and kick strip
	piece(it, "RoomDeck", Vector3.new(L - 0.2, 0.06, D - 0.2), at(0, 0.03, 0), Color3.fromRGB(70, 74, 78), MAT.plate, { decor = true })
	-- end walls and roof
	for _, s in ipairs({ -1, 1 }) do
		piece(it, "RoomEndWall", Vector3.new(t, H, D), at(s * (L / 2 - t / 2), H / 2, 0), W, MAT.paint)
	end
	piece(it, "RoomRoof", Vector3.new(L, 0.3, D + 0.2), at(0, H + 0.15, 0.1), COLOR.hazeDark, MAT.paint)
	-- front wall with the doorway near the +X end
	local function front(name, x0, x1, y0, y1, color, mat, opts)
		if x1 - x0 > 0.05 and y1 - y0 > 0.05 then
			return piece(it, name, Vector3.new(x1 - x0, y1 - y0, t), at((x0 + x1) / 2, (y0 + y1) / 2, hz - t / 2), color, mat, opts)
		end
	end
	front("RoomFrontHeader", doorX0, doorX1, doorH, H, W, MAT.paint)
	front("RoomFrontEnd", doorX1, L / 2 - t, 0, H, W, MAT.paint)
	local winX0, winX1 = -L / 2 + 1.2, doorX0 - 1.0
	if mesh then
		-- wire-mesh cage front over a steel kick panel, with a service window
		front("KickPanel", -L / 2 + t, doorX0, 0, 1.2, W, MAT.paint)
		local sw0, sw1 = -1.2, 1.8 -- service window
		front("CageMesh", -L / 2 + t, sw0, 1.2, H, COLOR.dark, MAT.metal, { transparency = 0.55 })
		front("CageMesh", sw1, doorX0, 1.2, H, COLOR.dark, MAT.metal, { transparency = 0.55 })
		front("CageMesh", sw0, sw1, 5.6, H, COLOR.dark, MAT.metal, { transparency = 0.55 })
		front("CageMesh", sw0, sw1, 1.2, 3.2, COLOR.dark, MAT.metal, { transparency = 0.55 })
		piece(it, "ServiceCounter", Vector3.new(sw1 - sw0 + 0.4, 0.15, 1.6), at((sw0 + sw1) / 2, 3.25, hz - 0.3), COLOR.wood, MAT.wood)
		for x = -L / 2 + 1.0, doorX0 - 0.3, 1.4 do
			if x < sw0 - 0.2 or x > sw1 + 0.2 then
				piece(it, "MeshPost", Vector3.new(0.12, H - 1.2, 0.12), at(x, 1.2 + (H - 1.2) / 2, hz - t / 2), COLOR.hazeDark, MAT.metal, { decor = true })
			end
		end
		piece(it, "MeshRail", Vector3.new(doorX0 + L / 2, 0.12, 0.14), at((doorX0 - L / 2) / 2, 4.4, hz - t / 2), COLOR.hazeDark, MAT.metal, { decor = true })
		signPlate(it.model, "WindowSign", frame * at((sw0 + sw1) / 2, 6.1, hz + 0.02) * CFrame.Angles(0, math.rad(180), 0), 2.8, 0.6,
			{ kind == "toolcrib" and "TOOL ISSUE" or "PARTS ISSUE" }, COLOR.yellow, COLOR.black)
	else
		-- office: solid front with a long window
		front("RoomFront", -L / 2 + t, doorX0, 0, 3.0, W, MAT.paint)
		front("RoomFront", -L / 2 + t, doorX0, 6.2, H, W, MAT.paint)
		front("RoomFront", -L / 2 + t, winX0, 3.0, 6.2, W, MAT.paint)
		front("RoomFront", winX1, doorX0, 3.0, 6.2, W, MAT.paint)
		front("OfficeWindow", winX0, winX1, 3.0, 6.2, COLOR.glass, MAT.glass, { transparency = 0.6 })
		piece(it, "WindowSill", Vector3.new(winX1 - winX0, 0.12, 0.45), at((winX0 + winX1) / 2, 3.0, hz - 0.1), COLOR.hazeDark, MAT.paint, { decor = true })
	end
	-- door frame, yellow sill stripe, sign over the door
	for _, x in ipairs({ doorX0, doorX1 }) do
		piece(it, "DoorJamb", Vector3.new(0.2, doorH, 0.4), at(x, doorH / 2, hz - t / 2), COLOR.hazeDark, MAT.metal, { decor = true })
	end
	piece(it, "DoorSillStripe", Vector3.new(doorX1 - doorX0, 0.02, 0.5), at((doorX0 + doorX1) / 2, 0.07, hz - 0.1), COLOR.yellow, MAT.smooth, { decor = true })
	local title = ({ toolcrib = "TOOL CRIB", parts = "SUPPLY / PARTS CAGE", office = "MAINTENANCE CONTROL" })[kind]
	signPlate(it.model, "RoomSign", frame * at(0, H - 0.6, hz + 0.02) * CFrame.Angles(0, math.rad(180), 0), 6, 0.8, { title .. "  -  HANGAR BAY " .. n }, COLOR.white, COLOR.black)
	-- light
	lightFixture(it.model, "RoomLight", (frame * at(-1, H - 0.25, 0)).Position, true)
	-- contents (back = the hangar wall side, local z -hz)
	local back = -hz + 0.15
	if kind == "toolcrib" then
		piece(it, "Pegboard", Vector3.new(6.5, 3.2, 0.1), at(-2.2, 4.6, back), Color3.fromRGB(190, 170, 130), MAT.wood)
		for i = 0, 13 do
			local x = -5.1 + i * 0.44
			local hh = 0.5 + (i % 4) * 0.25
			piece(it, "HangingTool", Vector3.new(0.12, hh, 0.08), at(x, 5.6 - hh / 2, back + 0.1), (i % 5 == 0) and COLOR.red or COLOR.dark, MAT.metal, { decor = true })
		end
		for i = 0, 2 do
			local x = -4.6 + i * 2.2
			piece(it, "ToolChest", Vector3.new(2.0, 2.8, 1.3), at(x, 1.4, back + 0.7), COLOR.red, MAT.metal)
			for d = 0, 4 do
				piece(it, "ToolChestDrawer", Vector3.new(1.7, 0.04, 0.04), at(x, 0.5 + d * 0.5, back + 1.37), COLOR.steel, MAT.metal, { decor = true })
			end
		end
		piece(it, "IssueLog", Vector3.new(0.9, 0.06, 0.7), at(0.4, 3.36, hz - 0.5), COLOR.white, MAT.smooth, { decor = true })
		piece(it, "TorqueWrenchRack", Vector3.new(2.4, 1.2, 0.2), at(2.6, 4.2, back), COLOR.hazeDark, MAT.metal, { decor = true })
		for i = 0, 4 do
			piece(it, "TorqueWrench", Vector3.new(0.12, 1.0, 0.12), at(1.7 + i * 0.45, 4.2, back + 0.15), COLOR.steel, MAT.metal, { decor = true })
		end
	elseif kind == "parts" then
		for _, x0 in ipairs({ -5.6, -2.6 }) do
			for _, y in ipairs({ 0.3, 2.3, 4.3, 6.3 }) do
				piece(it, "PartsShelf", Vector3.new(2.8, 0.1, 1.6), at(x0 + 1.4, y, back + 0.8), COLOR.hazeDark, MAT.metal)
				for b = 0, 3 do
					local bc = ({ COLOR.blue, COLOR.yellow, COLOR.red, COLOR.o2green })[(b + math.floor(y)) % 4 + 1]
					piece(it, "PartsBin", Vector3.new(0.6, 0.6, 1.2), at(x0 + 0.4 + b * 0.68, y + 0.35, back + 0.8), bc, MAT.smooth, { decor = true })
				end
			end
			for _, x in ipairs({ x0, x0 + 2.8 }) do
				piece(it, "ShelfPost", Vector3.new(0.12, 7.2, 1.6), at(x, 3.6, back + 0.8), COLOR.hazeDark, MAT.metal)
			end
		end
		piece(it, "PartsBoxStack", Vector3.new(1.6, 1.2, 1.2), at(1.4, 0.6, back + 0.7), Color3.fromRGB(150, 120, 80), MAT.smooth)
		piece(it, "PartsBoxStack", Vector3.new(1.4, 1.0, 1.0), at(1.4, 1.7, back + 0.7), Color3.fromRGB(170, 140, 96), MAT.smooth)
		piece(it, "IssueTerminal", Vector3.new(0.8, 0.6, 0.15), at(0.6, 3.75, hz - 0.8) * CFrame.Angles(math.rad(-15), 0, 0), COLOR.black, MAT.smooth, { decor = true })
	else
		-- maintenance control: desk along the window, status board on the back wall
		piece(it, "OfficeDesk", Vector3.new(6.4, 0.2, 1.8), at(-2.0, 2.6, hz - 1.3), COLOR.wood, MAT.wood)
		piece(it, "DeskPedestal", Vector3.new(1.6, 2.5, 1.6), at(0.4, 1.25, hz - 1.3), COLOR.hazeDark, MAT.metal)
		piece(it, "DeskPanel", Vector3.new(0.15, 2.5, 1.6), at(-5.1, 1.25, hz - 1.3), COLOR.hazeDark, MAT.metal)
		for i = 0, 1 do
			local x = -4.0 + i * 2.6
			piece(it, "Monitor", Vector3.new(1.6, 1.1, 0.12), at(x, 3.4, hz - 0.65), COLOR.black, MAT.smooth, { decor = true })
			screen(it.model, "OfficeScreen", frame * at(x, 3.4, hz - 0.72) * CFrame.Angles(0, 0, 0), 1.45, 0.95, "text", "MAINT CONTROL " .. (i + 1))
			piece(it, "Keyboard", Vector3.new(1.2, 0.06, 0.45), at(x, 2.73, hz - 1.6), COLOR.black, MAT.smooth, { decor = true })
			local seat = piece(it, "OfficeChair", Vector3.new(1.3, 0.3, 1.3), at(x, 1.6, hz - 2.7), COLOR.chair, MAT.smooth, { class = "Seat" })
			seat.CFrame = frame * at(x, 1.6, hz - 2.7) * CFrame.Angles(0, math.rad(180), 0)
			piece(it, "ChairBack", Vector3.new(1.2, 1.4, 0.2), at(x, 2.4, hz - 3.3), COLOR.chair, MAT.smooth, { decor = true })
			piece(it, "ChairPost", Vector3.new(0.2, 1.4, 0.2), at(x, 0.75, hz - 2.7), COLOR.dark, MAT.metal, { decor = true })
		end
		piece(it, "BoardBezel", Vector3.new(5.6, 2.6, 0.1), at(-2.2, 5.2, back), COLOR.consoleDark, MAT.metal, { decor = true })
		screen(it.model, "StatusBoard", frame * at(-2.2, 5.2, back + 0.08) * CFrame.Angles(0, math.rad(180), 0), 5.3, 2.3, "board", "AIRCRAFT STATUS - BAY " .. n)
		piece(it, "FilingCabinet", Vector3.new(1.5, 4.2, 1.6), at(2.2, 2.1, back + 0.75), COLOR.steel, MAT.metal)
		for d = 0, 3 do
			piece(it, "FileDrawerPull", Vector3.new(0.5, 0.1, 0.06), at(2.2, 0.8 + d * 1.0, back + 1.57), COLOR.dark, MAT.metal, { decor = true })
		end
		piece(it, "DeskPhone", Vector3.new(0.6, 0.25, 0.6), at(-0.6, 2.82, hz - 1.0), COLOR.black, MAT.smooth, { decor = true })
		piece(it, "Logbook", Vector3.new(0.8, 0.08, 1.0), at(-1.6, 2.74, hz - 1.4), COLOR.blue, MAT.smooth, { decor = true })
	end
	-- extinguisher just inside the door
	piece(it, "Extinguisher", Vector3.new(1.4, 0.5, 0.5), at(L / 2 - t - 0.4, 0.9, back + 0.3) * ROT_UP, COLOR.red, MAT.smooth, { shape = "Cylinder", decor = true })
	-- claim the room plus the doorway approach
	local xa, xb = side * (WALL - 0.2 - D), side * (WALL + 0.1)
	claim(xa, FLOOR, z0, xb, FLOOR + H + 0.4, z0 + L, "SmallRoom")
	local dp = frame * at((doorX0 + doorX1) / 2, 0, hz + 1.2)
	claim(dp.X - 1.6, FLOOR, dp.Z - 1.6, dp.X + 1.6, FLOOR + 7, dp.Z + 1.6, "DoorApproach")
end

local ROOM_PLAN = { { "toolcrib", "parts" }, { "office", "toolcrib" }, { "parts", "office" } }

local function placeSmallRooms(tracks)
	local placed = 0
	for n, bay in ipairs(BAYS) do
		local mid = (bay[1] + bay[2]) / 2
		for k, kind in ipairs(ROOM_PLAN[n]) do
			local done = false
			local prefer = (k == 1) and { 1, -1 } or { -1, 1 }
			for off = 0, 110 do
				for _, sgn in ipairs({ 1, -1 }) do
					for _, side in ipairs(prefer) do
						if not done then
							local z0 = mid + sgn * off - ROOM.len / 2
							local z1 = z0 + ROOM.len
							if z0 > bay[1] + 3 and z1 < bay[2] - 3 and not wallBlocked(side, z0 - 1, z1 + 1, tracks) then
								local xa, xb = side * (WALL - 0.2 - ROOM.depth), side * (WALL - 0.05)
								if math.abs(xa) >= SAFETY_X + 0.2
									and isFree(math.min(xa, xb), FLOOR + 0.001, z0, math.max(xa, xb), FLOOR + ROOM.h + 0.5, z1, 1.0) then
									smallRoom(kind, n, side, z0)
									placed = placed + 1
									done = true
								end
							end
						end
					end
				end
				if done then
					break
				end
			end
		end
	end
	return placed
end

-- =============================================================
-- OVERHEAD: AFFF MAINS, CABLE TRAYS, LIGHTS
-- =============================================================

-- Free stretches of a run along Z at (x, y) with half sizes (hx, hy).
local function freeRuns(x, y, hx, hy, zFrom, zTo)
	local runs = {}
	local start
	local z = zFrom
	while z <= zTo do
		local ok = isFree(x - hx, y - hy, z - 0.5, x + hx, y + hy, z + 0.5, 0.15)
		if ok and not start then
			start = z
		elseif not ok and start then
			table.insert(runs, { start, z - 1 })
			start = nil
		end
		z = z + 1
	end
	if start then
		table.insert(runs, { start, zTo })
	end
	return runs
end

local function buildOverhead()
	local f = Instance.new("Folder")
	f.Name = "Overhead"
	f.Parent = OUT.folder
	local it = { model = f, frame = CFrame.new() }
	local parts = 0
	-- AFFF sprinkler mains
	local pipeY = CEILING - 0.85
	for _, x in ipairs({ -33, -13, 13, 33 }) do
		for _, r in ipairs(freeRuns(x, pipeY, 0.45, 0.45, -HANGAR_Z + 1, HANGAR_Z - 1)) do
			local z0, z1 = r[1], r[2]
			if z1 - z0 > 4 then
				piece(it, "AFFFMain", Vector3.new(z1 - z0, 0.8, 0.8), at(x, pipeY, (z0 + z1) / 2) * ROT_IN, COLOR.pipe, MAT.metal, { shape = "Cylinder", decor = true })
				for _, zz in ipairs({ z0 + 0.1, z1 - 0.1 }) do
					piece(it, "PipeCollar", Vector3.new(0.25, 1.15, 1.15), at(x, pipeY, zz) * ROT_IN, COLOR.hazeDark, MAT.metal, { shape = "Cylinder", decor = true })
				end
				local z = z0 + 4
				local k = 0
				while z < z1 - 2 do
					k = k + 1
					-- hanger strap to the deck above
					piece(it, "PipeHanger", Vector3.new(0.12, CEILING - pipeY, 0.12), at(x, (CEILING + pipeY) / 2 + 0.2, z), COLOR.dark, MAT.metal, { decor = true })
					-- sprinkler drop + head
					piece(it, "SprinklerDrop", Vector3.new(0.18, 0.7, 0.18), at(x, pipeY - 0.7, z + 2), COLOR.pipe, MAT.metal, { decor = true })
					piece(it, "SprinklerHead", Vector3.new(0.35, 0.15, 0.35), at(x, pipeY - 1.1, z + 2), COLOR.afff, MAT.metal, { decor = true })
					if k % 4 == 0 then
						piece(it, "PipeBand", Vector3.new(0.3, 0.85, 0.85), at(x, pipeY, z + 1) * ROT_IN, COLOR.afff, MAT.smooth, { shape = "Cylinder", decor = true })
					end
					z = z + 8
				end
			end
		end
	end
	-- cable trays near the walls
	local trayY = CEILING - 0.6
	for _, x in ipairs({ -40.3, 40.3 }) do
		for _, r in ipairs(freeRuns(x, trayY, 0.9, 0.25, -HANGAR_Z + 1, HANGAR_Z - 1)) do
			local z0, z1 = r[1], r[2]
			if z1 - z0 > 4 then
				local zc, len = (z0 + z1) / 2, z1 - z0
				piece(it, "CableTray", Vector3.new(1.8, 0.08, len), at(x, trayY - 0.2, zc), COLOR.hazeDark, MAT.metal, { decor = true })
				for _, s in ipairs({ -0.9, 0.9 }) do
					piece(it, "TrayLip", Vector3.new(0.06, 0.4, len), at(x + s, trayY, zc), COLOR.hazeDark, MAT.metal, { decor = true })
				end
				for i = 0, 3 do
					piece(it, "Cable", Vector3.new(0.25, 0.22, len), at(x - 0.6 + i * 0.4, trayY - 0.05, zc), (i == 2) and COLOR.afff or COLOR.black, MAT.rubber, { decor = true })
				end
				local z = z0 + 3
				while z < z1 - 1 do
					piece(it, "TrayHanger", Vector3.new(0.1, CEILING - trayY + 0.2, 0.1), at(x, (CEILING + trayY) / 2, z), COLOR.dark, MAT.metal, { decor = true })
					z = z + 6
				end
			end
		end
	end
	-- extra light rows between the existing fixtures
	local n = 0
	for _, x in ipairs({ -6, 6, -30, 30 }) do
		local z = -HANGAR_Z + 12
		while z < HANGAR_Z - 8 do
			local ly = CEILING - 0.2
			if isFree(x - 0.8, ly - 0.6, z - 2.2, x + 0.8, ly + 0.2, z + 2.2, 0.2) then
				n = n + 1
				lightFixture(f, "HangarBayLight", Vector3.new(x, ly, z), n % 2 == 0)
				claim(x - 0.7, ly - 0.5, z - 2, x + 0.7, ly + 0.2, z + 2, "HangarBayLight")
			end
			z = z + 30
		end
	end
	return n
end

-- =============================================================
-- WALL FRAMES, PADEYES, SIGNS
-- =============================================================

local function buildWallFrames(tracks)
	local f = Instance.new("Folder")
	f.Name = "WallFrames"
	f.Parent = OUT.folder
	local it = { model = f, frame = CFrame.new() }
	local n = 0
	for _, side in ipairs({ 1, -1 }) do
		local z = -HANGAR_Z + 4
		while z < HANGAR_Z - 3 do
			local xw = side * WALL
			local xf = side * (WALL - 0.55)
			if not wallBlocked(side, z - 0.5, z + 0.5, tracks)
				and isFree(math.min(xw, xf), FLOOR + 0.001, z - 0.25, math.max(xw, xf), CEILING - 0.05, z + 0.25, 0.25) then
				local h = CEILING - FLOOR
				piece(it, "WebFrame", Vector3.new(0.5, h, 0.22), at(side * (WALL - 0.25), FLOOR + h / 2, z), COLOR.wall, MAT.paint, { decor = true })
				piece(it, "FrameFlange", Vector3.new(0.12, h, 0.8), at(side * (WALL - 0.56), FLOOR + h / 2, z), COLOR.wall, MAT.paint, { decor = true })
				piece(it, "FrameKnee", Vector3.new(1.2, 1.2, 0.2), at(side * (WALL - 0.6), CEILING - 0.6, z), COLOR.wall, MAT.paint, { decor = true })
				n = n + 1
			end
			z = z + HCONFIG.frameSpacing
		end
	end
	return n
end

local function buildPadeyes()
	local f = Instance.new("Folder")
	f.Name = "Padeyes"
	f.Parent = OUT.folder
	local n = 0
	local sp = HCONFIG.padeyeSpacing
	for x = -36, 36, sp do
		local z = -HANGAR_Z + 3
		while z < HANGAR_Z - 2 do
			if isFree(x - 0.45, FLOOR - 0.05, z - 0.45, x + 0.45, FLOOR + 0.3, z + 0.45, 0.05) then
				local p = make(f, "Part", {
					Name = "TieDownPadeye",
					Size = Vector3.new(0.03, 0.55, 0.55),
					CFrame = CFrame.new(x, FLOOR + 0.012, z) * ROT_UP,
					Color = Color3.fromRGB(48, 50, 53),
					Material = MAT.metal,
				})
				p.Shape = Enum.PartType.Cylinder
				decor(p)
				n = n + 1
			end
			z = z + sp
		end
	end
	return n
end

local SIGNS = {
	{ { "NO SMOKING", "NO OPEN FLAME" }, COLOR.white, COLOR.red },
	{ { "HEARING PROTECTION", "REQUIRED" }, COLOR.yellow, COLOR.black },
	{ { "FOD WALKDOWN", "EVERY SHIFT" }, COLOR.yellow, COLOR.black },
	{ { "NO HOT WORK", "WITHOUT PERMIT" }, COLOR.white, COLOR.red },
}

local function buildSigns()
	local f = Instance.new("Folder")
	f.Name = "Signs"
	f.Parent = OUT.folder
	local n = 0
	local i = 0
	-- on both faces of each division bulkhead (x 20..44), 2 per face
	for _, zb in ipairs({ -68, 100 }) do
		for _, face in ipairs({ -1, 1 }) do
			for _, side in ipairs({ -1, 1 }) do
				local x = side * 32
				local z = zb + face * 1.06
				local y = 27
				if isFree(x - 2, y - 1, z - 0.15 + (face > 0 and 0.1 or -0.1), x + 2, y + 1, z + 0.15 + (face > 0 and 0.1 or -0.1), 0) then
					i = i + 1
					local s = SIGNS[(i - 1) % #SIGNS + 1]
					local cf = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x, y, z + face))
					signPlate(f, "SafetySign", cf, 4, 1.8, s[1], s[2], s[3])
					n = n + 1
				end
			end
		end
	end
	return n
end

-- =============================================================
-- FINISH: graphics tags + welds (same rules as CarrierBuilder)
-- =============================================================

local function finish(model)
	local hull = model.PrimaryPart
	local weld = false
	-- the ship is welded if its fixed parts are not anchored
	local ref = model:FindFirstChild("HangarDeck")
	if ref then
		local p = ref:FindFirstChildWhichIsA("BasePart")
		weld = p ~= nil and not p.Anchored and hull ~= nil
	end
	local fine, detail = 0, 0
	for _, part in ipairs(OUT.parts) do
		if part.Parent then
			if not part.CanCollide and (part.Transparency or 0) < 1 and not part:FindFirstChildOfClass("SurfaceGui")
				and not part.Name:find("Extinguisher", 1, true) and not CollectionService:HasTag(part, "CarrierLamp") then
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
			if weld then
				part.Anchored = false
				local w = Instance.new("WeldConstraint")
				w.Part0 = hull
				w.Part1 = part
				w.Parent = part
			end
		end
	end
	return fine, detail
end

-- =============================================================
-- BUILD
-- =============================================================

local function build(model)
	local old = model:FindFirstChild("HangarOutfit")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "HangarOutfit"
	OUT = { folder = folder, parts = {}, obstacles = {}, rng = Random.new(HCONFIG.seed) }
	local equipment = Instance.new("Folder")
	equipment.Name = "Equipment"
	equipment.Parent = folder
	OUT.equipment = equipment

	scanShip(model)
	local tracks = doorTracks(model)

	local report = {}
	if HCONFIG.conflagStations then
		report.conflagStations = placeConflags(tracks)
	end
	if HCONFIG.smallRooms then
		report.smallRooms = placeSmallRooms(tracks)
	end
	if HCONFIG.overhead then
		report.lights = buildOverhead()
	end
	if HCONFIG.wallFrames then
		report.wallFrames = buildWallFrames(tracks)
	end
	if HCONFIG.equipment then
		report.equipment = placeEquipment(tracks)
	end
	if HCONFIG.signs then
		report.signs = buildSigns()
	end
	if HCONFIG.padeyes and CONFIG.build.furnitureDetail ~= false then
		report.padeyes = buildPadeyes()
	end
	folder.Parent = model
	report.fineDetail, report.detail = finish(model)
	report.parts = #OUT.parts
	model:SetAttribute("HangarOutfitParts", report.parts)
	print(string.format("[HangarOutfit] %d parts: %d small rooms, %d CONFLAG stations, %d equipment items, %d lights, %d wall frames, %d padeyes, %d signs",
		report.parts, report.smallRooms or 0, report.conflagStations or 0, report.equipment or 0, report.lights or 0, report.wallFrames or 0, report.padeyes or 0, report.signs or 0))
	OUT = nil
	return report
end

return build

end)()

-- Build presets. CarrierBuilder.build(parent, "Mobile") turns the heavy detail
-- off at build time (a lighter place for phones) and builds the ship anchored
-- instead of welded: with StreamingEnabled an unanchored welded assembly always
-- streams in whole, an anchored one streams part by part around the player.
-- "Full" (default) keeps everything; players then pick HIGH / MEDIUM / LOW with
-- the GraphicsSettings client script.
CarrierBuilder.PRESETS = {
	Full = {},
	Mobile = {
		weldToHull = false,
		build = {
			doorDetailHigh = false,
			consoleDetail = false,
			furnitureDetail = false,
			lightDetail = false,
			weaponDetail = false,
			radarDetail = false,
			hullDetail = false,
			specialRooms = false, -- shops / lockers / stores fit-out (about 8,000 parts)
		},
	},
}

function CarrierBuilder.applyPreset(name)
	local preset = CarrierBuilder.PRESETS[name or "Full"]
	assert(preset, "unknown preset " .. tostring(name))
	for k, v in pairs(preset) do
		if k == "build" then
			for bk, bv in pairs(v) do
				CONFIG.build[bk] = bv
			end
		else
			CONFIG[k] = v
		end
	end
end

-- exact duplicates (same name, place, size, facing, colour) are wasted parts:
-- keep the first, drop the rest. Only plain anchored parts with no children.
local function dropDuplicates(root)
	local seen, removed = {}, 0
	for _, part in ipairs(root:GetDescendants()) do
		if part:IsA("BasePart") and part.Anchored ~= false and #part:GetChildren() == 0 then
			local p, s, l, c = part.CFrame.Position, part.Size, part.CFrame.LookVector, part.Color
			local key = string.format("%s|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.3f|%.3f|%.3f", part.Name, p.X, p.Y, p.Z, s.X, s.Y, s.Z, l.X, l.Y, l.Z, c and c.R or 0, c and c.G or 0, c and c.B or 0)
			if seen[key] then
				part.Parent = nil
				removed = removed + 1
			else
				seen[key] = true
			end
		end
	end
	return removed
end

function CarrierBuilder.build(parent, preset)
	if preset then
		CarrierBuilder.applyPreset(preset)
	end
	local model = Instance.new("Model")
	model.Name = "USSAbrahamLincoln"

	local ctx = { model = model, folders = {}, compartments = {}, rooms = {}, skippedRooms = 0 }
	for _, name in ipairs(FOLDERS) do
		local folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = model
		ctx.folders[name] = folder
	end

	local B = CONFIG.build

	buildHull(ctx)
	buildFlightDeck(ctx)
	buildMainDeck(ctx)
	buildSponsons(ctx)
	buildSidePassages(ctx)
	buildStern(ctx)
	buildCatwalks(ctx)
	if B.galleryDeck then
		buildCatwalkAccess(ctx)
	end
	buildHullDetail(ctx)
	buildElevators(ctx)

	if B.lowerDecks then
		buildLowerDecks(ctx)
	end
	if B.galleryDeck then
		buildGalleryDeck(ctx)
	end
	if B.island then
		buildIsland(ctx)
		if B.radars then
			buildRadars(ctx)
		end
	end
	if B.galleryDeck and B.consoles then
		furnishControlRooms(ctx)
	end
	if B.weapons then
		buildWeapons(ctx)
	end
	if B.galleryDeck then
		buildPlatformAccess(ctx)
	end
	if B.markings then
		buildMarkings(ctx)
		buildHangarMarkings(ctx)
	end
	if B.deckLights then
		buildDeckLights(ctx)
	end
	-- furniture, pipes, overhead beams and safety fittings (fitted round
	-- everything above, so it goes last)
	if B.lowerDecks or B.galleryDeck then
		buildOutfit(ctx)
	end
	-- reactor rooms, main machinery rooms and aux machinery rooms in the hold
	if B.lowerDecks and B.engineRooms ~= false then
		EXTRA.engineRooms(ctx)
	end
	-- shops, steering gear, windlass, lockers, stores, magazines... that the
	-- room pass leaves empty
	if B.furniture and B.specialRooms ~= false then
		EXTRA.compartments(ctx)
	end

	-- Attributes.
	local C = CONFIG
	model:SetAttribute("ShipName", C.shipName)
	model:SetAttribute("HullNumber", C.hullNumber)
	model:SetAttribute("LengthOverall", C.lengthOverall)
	model:SetAttribute("WaterlineLength", C.waterlineLength)
	model:SetAttribute("FlightDeckWidth", C.flightDeckWidth)
	model:SetAttribute("HullBeam", C.hullBeam)
	model:SetAttribute("Draft", C.draft)
	model:SetAttribute("FlightDeckY", C.flightDeckY)
	model:SetAttribute("HangarDeckY", C.hangarDeckY)
	model:SetAttribute("HangarCeilingY", C.hangarCeilingY)
	model:SetAttribute("CompartmentCount", #ctx.compartments)
	model:SetAttribute("MaxHealth", 100000)
	model:SetAttribute("Health", 100000)
	model:SetAttribute("Destroyed", false)

	-- Weld every fixed part to the keel. Door leaves, door panels, elevator
	-- platforms, turrets and anything riding them are marked "Moving" and are
	-- skipped: they hang on their own Welds / Motor6Ds / constraints.
	local hull = model.PrimaryPart
	-- graphics levels: small non-colliding detail gets a tag the client
	-- CarrierGraphics script hides on Medium / Low (LocalTransparencyModifier,
	-- so the server copy and every gameplay part stay untouched)
	local duplicatesRemoved = dropDuplicates(model)
	local keep = {}
	for _, tag in ipairs({ "CarrierLamp", "CarrierBeacon", "CarrierScreen", "AircraftSpawnPad" }) do
		for _, inst in ipairs(CollectionService:GetTagged(tag)) do
			keep[inst] = true
		end
	end
	local detailCount, fineCount = 0, 0
	for _, part in ipairs(model:GetDescendants()) do
		-- signs (anything carrying a SurfaceGui) and fire extinguishers stay on
		-- every level: players navigate by them
		if B.detailTags ~= false and part:IsA("BasePart") and not part.CanCollide and not keep[part] and (part.Transparency or 0) < 1
			and not part:FindFirstChildOfClass("SurfaceGui") and not part.Name:find("Extinguisher", 1, true) then
			local size = part.Size
			local m = math.max(size.X, size.Y, size.Z)
			if m <= DETAIL_FINE_SIZE then
				CollectionService:AddTag(part, "CarrierDetailFine")
				fineCount = fineCount + 1
			elseif m <= DETAIL_SIZE then
				CollectionService:AddTag(part, "CarrierDetail")
				detailCount = detailCount + 1
			end
		end
		if part:IsA("BasePart") and part ~= hull and not part:GetAttribute("Moving") then
			if CONFIG.weldToHull then
				part.Anchored = false

				local weld = Instance.new("WeldConstraint")
				weld.Part0 = hull
				weld.Part1 = part
				weld.Parent = part
			end
		end
	end

	if B.mainDeck ~= false then
		buildNavigation(ctx)
	end

	-- hangar bay fit-out: runs last so it fits round everything above
	if B.hangarOutfit ~= false then
		EXTRA.hangarOutfit(model)
	end

	model:SetAttribute("DetailParts", detailCount)
	model:SetAttribute("DetailFineParts", fineCount)

	CarrierBuilder.lastBuild = {
		compartments = ctx.compartments,
		rooms = ctx.rooms,
		skippedRooms = ctx.skippedRooms,
	}

	CollectionService:AddTag(model, "Carrier")
	model.Parent = parent
	return model
end

-- Checks a built carrier and prints a report in the Output window.
--   local report = CarrierBuilder.audit(model)
--   CarrierBuilder.audit(model, { paths = true })   -- also walk-tests every
--       compartment with PathfindingService (slow: about a minute)
function CarrierBuilder.audit(model, options)
	options = options or {}
	local report = { problems = {} }
	local function problem(text)
		table.insert(report.problems, text)
	end

	local parts, lights, signs, loose = 0, 0, 0, 0
	local doors, elevators, weapons, radars, spinning, compartments = {}, 0, 0, 0, 0, {}
	local hull = model.PrimaryPart
	for _, inst in ipairs(model:GetDescendants()) do
		if inst:IsA("BasePart") then
			parts = parts + 1
			if not inst.Anchored and inst ~= hull then
				local ok, joints = pcall(function()
					return inst:GetJoints()
				end)
				if ok and #joints == 0 then
					loose = loose + 1
					if loose <= 10 then
						problem("loose part (will fall): " .. inst:GetFullName())
					end
				end
			end
		elseif inst:IsA("Light") then
			lights = lights + 1
		elseif inst:IsA("SurfaceGui") then
			signs = signs + 1
		end
		if CollectionService:HasTag(inst, "CarrierDoor") then
			table.insert(doors, inst)
		elseif CollectionService:HasTag(inst, "CarrierElevator") then
			elevators = elevators + 1
		elseif CollectionService:HasTag(inst, "CarrierWeapon") then
			weapons = weapons + 1
		elseif CollectionService:HasTag(inst, "CarrierRadar") then
			radars = radars + 1
		elseif CollectionService:HasTag(inst, "CarrierRadarSpin") then
			spinning = spinning + 1
		elseif CollectionService:HasTag(inst, "CarrierCompartment") then
			table.insert(compartments, inst)
		end
	end

	-- compartments: every number used once
	local seen = {}
	for _, marker in ipairs(compartments) do
		if seen[marker.Name] then
			problem("compartment number used twice: " .. marker.Name)
		end
		seen[marker.Name] = true
	end

	-- doors: every hinged door needs its weld and both poses
	local badDoors = 0
	for _, door in ipairs(doors) do
		-- the part that carries the DoorWeld also carries both poses
		local weld = door:FindFirstChild("DoorWeld", true)
		local leaf = weld and weld.Parent
		if not leaf or leaf:GetAttribute("ClosedC0") == nil or leaf:GetAttribute("OpenC0") == nil then
			badDoors = badDoors + 1
			problem("door without open / closed pose: " .. door:GetFullName())
		end
	end

	-- optional: can a character walk to every compartment?
	local unreachable, tested = 0, 0
	if options.paths then
		local PathfindingService = game:GetService("PathfindingService")
		local opened = {}
		for _, door in ipairs(doors) do
			for _, part in ipairs(door:GetDescendants()) do
				if part:IsA("BasePart") and part.CanCollide and part:GetAttribute("Moving") then
					part.CanCollide = false
					table.insert(opened, part)
				end
			end
		end
		task.wait(1)

		local start = options.start or (hull.CFrame * CFrame.new(0, 0, 0)).Position + Vector3.new(0, Y.main - Y.keel + 3, 0)
		for _, marker in ipairs(compartments) do
			local path = PathfindingService:CreatePath({ AgentRadius = 1.5, AgentHeight = 5, AgentCanJump = true, AgentCanClimb = true })
			local ok = pcall(function()
				path:ComputeAsync(start, marker.WorldPosition + Vector3.new(0, 3, 0))
			end)
			tested = tested + 1
			if not ok or path.Status ~= Enum.PathStatus.Success then
				unreachable = unreachable + 1
				problem("no walking route to " .. marker.Name .. "  " .. tostring(marker:GetAttribute("CompartmentName")))
			end
		end

		for _, part in ipairs(opened) do
			part.CanCollide = true
		end
	end

	report.parts = parts
	report.lights = lights
	report.signs = signs
	report.doors = #doors
	report.elevators = elevators
	report.weapons = weapons
	report.radars = radars
	report.spinningRadars = spinning
	report.compartments = #compartments
	report.looseParts = loose
	report.doorsWithoutPoses = badDoors
	report.pathsTested = tested
	report.unreachable = unreachable

	print("===== CARRIER AUDIT =====")
	print(string.format("parts %d   lights %d   signs %d", parts, lights, signs))
	print(string.format("compartments %d   doors %d   elevators %d", #compartments, #doors, elevators))
	print(string.format("radars %d (%d turning)   weapon mounts %d", radars, spinning, weapons))
	print(string.format("loose parts %d   doors without poses %d", loose, badDoors))
	if options.paths then
		print(string.format("walking routes tested %d   unreachable %d", tested, unreachable))
	else
		print("walking routes: not tested (call audit(model, { paths = true }))")
	end
	for i, text in ipairs(report.problems) do
		if i > 40 then
			warn("  ... and " .. (#report.problems - 40) .. " more (see the returned report.problems)")
			break
		end
		warn("  " .. text)
	end
	print(#report.problems == 0 and "RESULT: no problems found" or ("RESULT: " .. #report.problems .. " problem(s)"))
	return report
end

return CarrierBuilder

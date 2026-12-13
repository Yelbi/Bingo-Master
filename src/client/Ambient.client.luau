-- Vida del mundo (lo marca World.luau con etiquetas y aquí se mueve en cada cliente, sin coste para el servidor):
--   Bob       globos, bolas gigantes y barcas que flotan (atributos Amp, Speed y Phase; las piezas de un objeto van a la par)
--   Tumbler   el bombo de cada lobby: gira despacio y se acelera un momento cuando sale una bola (atributo Lobby)
--   Twinkle   las bombillas, que se encienden en ola (atributo Index)
--   Spin      noria y tiovivo: el modelo gira sobre su eje (atributos Axis, en el espacio del pivote, y Speed; con
--             Clock = "server", con la hora del servidor: a la par que las cabinas, y quien va montado en un caballito
--             del tiovivo, soldado a su asiento, va con él)
--   RideCar   cabinas de noria, teleférico y barca: van donde diga Rides.luau con la hora del servidor (quien va
--             sentado, soldado al asiento, va con ellas)
--   Swing     los columpios del parque: se mecen un poco solos y más con alguien sentado
--   Orbit     gaviotas y carpas que dan vueltas (Center, Radius, Speed, Phase y, si los hay, Bob, Bank, Wiggle, Offset)
--   Fountain  los chorros de la fuente de la plaza: suben y bajan por turnos, con gotas y espuma
--   LogoSign  el cartel de la plaza: lleva el logo animado del juego
--   Confetti  de donde sale el confeti cuando la plaza celebra (al enseñar a quien cantó en el lobby principal)
--   Ambience  el sonido de cada zona (atributos Sound, Volume y Radius)
-- Y los fuegos artificiales cuando la fuente de los deseos llega a su meta (atributo Fuegos de workspace).
-- En Navidad (atributo Navidad de workspace, lo pone World) nieva por la plaza y sus zonas, menos bajo techo.
-- Además, cada mapa tiene su luz (más dorada en la feria, más clara en el paseo...): cambia al cambiar de lobby,
-- con la cortina del viaje delante.
-- Con streaming las piezas llegan y se van: se apuntan al llegar (con su posición original) y se olvidan al irse.
-- Lo que queda lejos de la cámara (otro mapa) no se mueve.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Logo = require(ReplicatedFirst:WaitForChild("Logo"))
local Rides = require(ReplicatedStorage.Shared.Rides)
local Ui = require(script.Parent.Ui)
local Audio = require(script.Parent.Audio)

local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("LobbyState")
local camera = workspace.CurrentCamera
local NEAR = 1100 -- más lejos que esto, otro mapa: no se anima (las zonas de la plaza caben todas)
local TAU = 2 * math.pi

-- MENOS EFECTOS (ajustes): sin confeti ni animaciones grandes
local function calm(): boolean
	local p = Ui.profile()
	return p ~= nil and p.settings ~= nil and p.settings.calm == true
end
-- La plaza celebra hasta `party` (os.clock): la fuente sube; con `sparkle`, además, confeti y ola dorada.
local party, sparkle, lift = 0, false, 1

local function track(tag: string, add: (Instance) -> (), remove: (Instance) -> ())
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, inst in CollectionService:GetTagged(tag) do
		add(inst)
	end
end

local bobs: { [BasePart]: { base: CFrame, amp: number, speed: number, phase: number } } = {}
track("Bob", function(p)
	if p:IsA("BasePart") then
		bobs[p] = { base = p.CFrame, amp = p:GetAttribute("Amp") or 0.4, speed = p:GetAttribute("Speed") or 1, phase = p:GetAttribute("Phase") or 0 }
	end
end, function(p)
	bobs[p :: BasePart] = nil
end)

local tumblers: { [Model]: { base: CFrame, angle: number, boost: number, conn: RBXScriptConnection? } } = {}
track("Tumbler", function(m)
	if not m:IsA("Model") then
		return
	end
	local entry = { base = m:GetPivot(), angle = 0, boost = 0, conn = nil }
	local lobby = state:FindFirstChild(m:GetAttribute("Lobby") or "")
	if lobby then
		entry.conn = lobby:GetAttributeChangedSignal("Drawn"):Connect(function()
			entry.boost = 1
		end)
	end
	tumblers[m] = entry
end, function(m)
	local entry = tumblers[m :: Model]
	if entry and entry.conn then
		entry.conn:Disconnect()
	end
	tumblers[m :: Model] = nil
end)

local bulbs: { [BasePart]: number } = {}
track("Twinkle", function(p)
	if p:IsA("BasePart") then
		bulbs[p] = p:GetAttribute("Index") or 0
	end
end, function(p)
	bulbs[p :: BasePart] = nil
end)

local spins: { [Model]: { base: CFrame, axis: Vector3, speed: number, server: boolean } } = {}
track("Spin", function(m)
	if m:IsA("Model") then
		spins[m] = {
			base = m:GetPivot(), axis = m:GetAttribute("Axis") or Vector3.yAxis, speed = m:GetAttribute("Speed") or 0.1,
			server = m:GetAttribute("Clock") == "server",
		}
	end
end, function(m)
	spins[m :: Model] = nil
end)

-- Las piezas de un Model que se mueve entero: cada una, con su sitio respecto a `origin` (donde se construyó).
local function rig(m: Model, origin: CFrame): ({ BasePart }, { CFrame })
	local parts, offsets = {}, {}
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(parts, p)
			table.insert(offsets, origin:ToObjectSpace(p.CFrame))
		end
	end
	return parts, offsets
end

type Car = { ride: any, wheel: boolean, at: Vector3, bob: number, parts: { BasePart }, offsets: { CFrame } }
local cars: { [Model]: Car } = {}
track("RideCar", function(m)
	local base = m:GetAttribute("Base")
	if m:IsA("Model") and typeof(base) == "CFrame" then
		local ride = Rides.read(m)
		local parts, offsets = rig(m, base)
		local wheel = ride.kind == "wheel"
		cars[m] = { ride = ride, wheel = wheel, at = if wheel then ride.hub else base.Position, bob = m:GetAttribute("Bob") or 0, parts = parts, offsets = offsets }
	end
end, function(m)
	cars[m :: Model] = nil
end)

type Swing = { pivot: CFrame, seat: Seat?, amp: number, phase: number, parts: { BasePart }, offsets: { CFrame } }
local swings: { [Model]: Swing } = {}
track("Swing", function(m)
	local pivot = m:GetAttribute("Pivot")
	if m:IsA("Model") and typeof(pivot) == "CFrame" then
		local parts, offsets = rig(m, pivot)
		swings[m] = { pivot = pivot, seat = m:FindFirstChildWhichIsA("Seat", true), amp = 0.05, phase = m:GetAttribute("Phase") or 0, parts = parts, offsets = offsets }
	end
end, function(m)
	swings[m :: Model] = nil
end)

type Orbit = { center: Vector3, radius: number, speed: number, phase: number, bob: number, bank: number, wiggle: number, offset: CFrame }
local orbits: { [BasePart]: Orbit } = {}
track("Orbit", function(p)
	if p:IsA("BasePart") then
		orbits[p] = {
			center = p:GetAttribute("Center"), radius = p:GetAttribute("Radius") or 10, speed = p:GetAttribute("Speed") or 0.2,
			phase = p:GetAttribute("Phase") or 0, bob = p:GetAttribute("Bob") or 0, bank = p:GetAttribute("Bank") or 0,
			wiggle = p:GetAttribute("Wiggle") or 0, offset = p:GetAttribute("Offset") or CFrame.identity,
		}
	end
end, function(p)
	orbits[p :: BasePart] = nil
end)

-- Fuente: cada chorro es un rayo (Beam) que dibuja la parábola de la salida a la caída, más las gotas que la
-- siguen (misma velocidad y gravedad) y la espuma donde cae. La altura de cada chorro sale de la coreografía.
type Jet = { index: number, start: Attachment, finish: Attachment, beam: Beam, drops: ParticleEmitter?, foam: ParticleEmitter?, range: number, gravity: number }
local fountains: { [Model]: { holder: BasePart, jets: { Jet } } } = {}
track("Fountain", function(m)
	if not m:IsA("Model") then
		return
	end
	task.spawn(function()
		local holder = m:WaitForChild("Chorros", 10) :: BasePart?
		if not holder or not m.Parent then
			return
		end
		local foams = {}
		for _, a in holder:GetChildren() do
			if a:IsA("Attachment") and a.Name == "Espuma" then
				foams[a:GetAttribute("Jet") or 0] = a:FindFirstChildOfClass("ParticleEmitter")
			end
		end
		local jets = {}
		for _, a in holder:GetChildren() do
			local beam = a:FindFirstChildOfClass("Beam")
			if a:IsA("Attachment") and a.Name == "Salida" and beam and beam.Attachment1 then
				local index = a:GetAttribute("Jet") or 0
				table.insert(jets, {
					index = index, start = a, finish = beam.Attachment1, beam = beam, drops = a:FindFirstChildOfClass("ParticleEmitter"),
					foam = foams[index], range = a:GetAttribute("Range") or 6, gravity = a:GetAttribute("Gravity") or 40,
				})
			end
		end
		fountains[m] = { holder = holder, jets = jets }
	end)
end, function(m)
	fountains[m :: Model] = nil
end)

-- Coreografía: tres figuras que se van turnando cada 12 s, con 3 s de fundido entre una y otra.
local PATTERNS = {
	function(_i: number, t: number): number -- todos a la vez, respirando
		return 4 + 1.6 * math.sin(t * 0.9)
	end,
	function(i: number, t: number): number -- una ola que da la vuelta al estanque
		return 4 + 2 * math.sin(t * 1.5 - i * math.pi / 3)
	end,
	function(i: number, t: number): number -- pares e impares, al revés
		return 4 + (if i % 2 == 0 then 2 else -2) * math.sin(t * 1.1)
	end,
}
local SEGMENT, BLEND = 12, 3
local function jetHeight(i: number, t: number): number
	local k = math.floor(t / SEGMENT)
	local h = PATTERNS[k % #PATTERNS + 1](i, t)
	local into = t - k * SEGMENT
	if into < BLEND then
		local a = into / BLEND
		a = a * a * (3 - 2 * a)
		h = PATTERNS[(k - 1) % #PATTERNS + 1](i, t) * (1 - a) + h * a
	end
	return math.max(1.2, h)
end

-- Gira el punto para que su eje X mire hacia `dir` (los rayos y las partículas salen por ahí).
local function aim(att: Attachment, dir: Vector3)
	local side = Vector3.yAxis:Cross(dir)
	side = if side.Magnitude < 1e-3 then Vector3.zAxis else side.Unit
	att.CFrame = CFrame.fromMatrix(att.Position, dir, dir:Cross(side))
end

-- Parábola de altura h sobre la salida: una curva de Bézier cúbica equivale a la parábola si sus puntos de
-- control están a un tercio del camino de la velocidad inicial (y su simétrico en la caída).
local function shapeJet(jet: Jet, h: number)
	local p0, p3 = jet.start.Position, jet.finish.Position
	local g = jet.gravity
	local vy = math.sqrt(2 * g * h)
	local time = vy / g + math.sqrt(2 * (h + p0.Y - p3.Y) / g)
	local flat = Vector3.new(p3.X - p0.X, 0, p3.Z - p0.Z)
	local v = flat / time + Vector3.new(0, vy, 0)
	local speed = v.Magnitude
	aim(jet.start, v / speed)
	jet.beam.CurveSize0 = speed * time / 3
	local c2 = p3 + ((p0 + v * time / 2) - p3) * (2 / 3)
	local back = p3 - c2
	aim(jet.finish, back.Unit)
	jet.beam.CurveSize1 = back.Magnitude
	if jet.drops then
		jet.drops.Speed = NumberRange.new(speed)
		jet.drops.Lifetime = NumberRange.new(time)
	end
	if jet.foam then
		jet.foam.Rate = 6 + h * 3
	end
end

-- El cartel de la plaza: el logo animado del juego, dibujado en cada cliente.
track("LogoSign", function(p)
	if not p:IsA("BasePart") or p:FindFirstChild("LogoGui") then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "LogoGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(p.Size.X * 20, p.Size.Y * 20)
	gui.LightInfluence = 0.15
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- como en el menú: las caras de las bolas van encima de la bola
	local logo = Logo.new(gui, p:GetAttribute("Scale") or 1.6)
	logo.AnchorPoint = Vector2.new(0.5, 0.5) -- su UIScale escala desde aquí: queda centrado
	logo.Position = UDim2.fromScale(0.5, 0.5)
	gui.Parent = p
	Logo.enter(logo)
end, function() end)

local moved: { BasePart } = {}
local targets: { CFrame } = {}
local function push(p: BasePart, cf: CFrame)
	table.insert(moved, p)
	table.insert(targets, cf)
end

RunService.Heartbeat:Connect(function(dt)
	local t = os.clock()
	local now = Rides.now()
	local focus = camera.CFrame.Position
	local function near(at: Vector3): boolean
		return (at - focus).Magnitude < NEAR
	end
	table.clear(moved)
	table.clear(targets)
	for p, b in bobs do
		if near(b.base.Position) then
			push(p, b.base + Vector3.new(0, math.sin(t * b.speed + b.phase) * b.amp, 0))
		end
	end
	for _, c in cars do
		if near(c.at) then
			local cf = if c.wheel then Rides.wheel(c.ride, now) else (Rides.shuttle(c.ride, now))
			if c.bob > 0 then
				cf += Vector3.new(0, math.sin((now * 1.1) % TAU + c.ride.phase) * c.bob, 0)
			end
			for i, p in c.parts do
				push(p, cf * c.offsets[i])
			end
		end
	end
	for _, s in swings do
		local target = if s.seat and s.seat.Occupant then 0.6 else 0.05
		s.amp += (target - s.amp) * math.min(1, dt * 0.6)
		if near(s.pivot.Position) then
			local cf = s.pivot * CFrame.Angles(math.sin((now * 1.9) % TAU + s.phase) * s.amp, 0, 0)
			for i, p in s.parts do
				push(p, cf * s.offsets[i])
			end
		end
	end
	for p, o in orbits do
		if near(o.center) then
			local a = o.phase + o.speed * t
			local at = o.center + Vector3.new(math.cos(a) * o.radius, math.sin(t * 0.8 + o.phase) * o.bob, math.sin(a) * o.radius)
			local ahead = Vector3.new(-math.sin(a), 0, math.cos(a)) * (if o.speed < 0 then -1 else 1)
			local turn = math.sin(t * 6 + o.phase) * o.wiggle
			local bank = if o.speed < 0 then o.bank else -o.bank
			push(p, CFrame.lookAt(at, at + ahead) * CFrame.Angles(0, turn, bank) * o.offset)
		end
	end
	if #moved > 0 then
		workspace:BulkMoveTo(moved, targets, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for m, e in tumblers do
		e.boost = math.max(0, e.boost - dt * 0.7)
		e.angle += dt * (0.5 + e.boost * 4.5)
		if near(e.base.Position) then
			m:PivotTo(e.base * CFrame.Angles(e.angle, 0, 0))
		end
	end
	for m, s in spins do
		if near(s.base.Position) then
			m:PivotTo(s.base * CFrame.fromAxisAngle(s.axis, if s.server then Rides.turn(s.speed, now) else s.speed * t))
		end
	end
	lift += ((if os.clock() < party then 1.7 else 1) - lift) * math.min(1, dt * 1.5)
	for _, f in fountains do
		if near(f.holder.Position) then
			for _, jet in f.jets do
				shapeJet(jet, jetHeight(jet.index, t) * lift)
			end
		end
	end
end)

-- Ola lenta de luz cálida en las bombillas: suave, para que no moleste. Cuando la plaza celebra, dorada y algo
-- más rápida.
local WARM, SOFT, PARTY = Color3.fromHex("#FFF1C9"), Color3.fromHex("#FFC46B"), Color3.fromHex("#FFB43A")
task.spawn(function()
	local step = 0
	while true do
		step += 1
		local hot = sparkle and os.clock() < party
		for p, i in bulbs do
			p.Color = if hot then (if (i + step) % 2 == 0 then PARTY else WARM) elseif (i + step) % 4 == 0 then SOFT else WARM
		end
		task.wait(if hot then 0.3 else 0.7)
	end
end)

-- Nieve: una caja invisible encima y delante de la cámara suelta copos (una mancha suave, pequeña) que caen
-- despacio con algo de brisa. Solo cerca de la plaza (en los mapas de los modos no nieva) y no bajo techo: si
-- encima de la cabeza hay terreno (la cueva) o una pieza ancha (el salón, un cenador), se quitan los copos.
local SNOW_RATE = 140
local snow = Instance.new("Part")
snow.Name = "Nieve"
snow.Anchored, snow.CanCollide, snow.CanQuery, snow.CanTouch, snow.CastShadow = true, false, false, false, false
snow.Transparency, snow.Size = 1, Vector3.new(180, 40, 180)
local flakes = Instance.new("ParticleEmitter")
flakes.Texture = "rbxasset://textures/particles/smoke_main.dds"
flakes.Color = ColorSequence.new(Color3.new(1, 1, 1))
flakes.LightEmission, flakes.LightInfluence = 0, 0.7
flakes.Size = NumberSequence.new(0.35)
flakes.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.08, 0.1), NumberSequenceKeypoint.new(0.85, 0.1), NumberSequenceKeypoint.new(1, 1),
})
flakes.EmissionDirection = Enum.NormalId.Bottom
flakes.Speed = NumberRange.new(4, 7)
flakes.SpreadAngle = Vector2.new(12, 12)
flakes.Acceleration = Vector3.new(0.5, 0, 0.25)
flakes.Lifetime = NumberRange.new(8, 10)
flakes.Rotation, flakes.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-40, 40)
flakes.Rate = 0
flakes.Parent = snow
snow.Parent = workspace

local roofParams = RaycastParams.new()
roofParams.FilterType = Enum.RaycastFilterType.Exclude
local function roofed(at: Vector3): boolean
	roofParams.FilterDescendantsInstances = if player.Character then { player.Character } else {}
	local hit = workspace:Raycast(at, Vector3.new(0, 120, 0), roofParams)
	if not hit then
		return false
	elseif hit.Instance:IsA("Terrain") then
		return true
	end
	local s = (hit.Instance :: BasePart).Size
	return math.max(s.X * s.Y, s.Y * s.Z, s.X * s.Z) >= 200 -- un techo; una sombrilla o la copa de un árbol, no
end

task.spawn(function()
	local covered = false
	while true do
		local at = camera.CFrame.Position
		local on = workspace:GetAttribute("Navidad") == true and Vector2.new(at.X, at.Z).Magnitude < NEAR
		local under = on and (camera.FieldOfView < 30 or roofed(camera.Focus.Position)) -- o mirando por un catalejo
		if under and not covered then
			flakes:Clear()
		end
		covered = under
		flakes.Rate = if on and not under then SNOW_RATE else 0
		task.wait(0.3)
	end
end)
RunService.Heartbeat:Connect(function()
	if flakes.Rate > 0 then
		local cf = camera.CFrame
		local ahead = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
		snow.CFrame = CFrame.new(cf.Position + Vector3.new(0, 25, 0) + (if ahead.Magnitude > 0.01 then ahead.Unit * 40 else Vector3.zero))
	end
end)

-- La luz de cada mapa: retoques sobre la de la plaza (la pone el servidor en World.lighting).
local LOOKS = {
	americano = { -- feria: el sol ya cae y todo se vuelve más dorado
		Lighting = { ClockTime = 17.2, OutdoorAmbient = Color3.fromRGB(142, 120, 122), ColorShift_Top = Color3.fromRGB(255, 220, 186) },
		Atmosphere = { Color = Color3.fromRGB(250, 208, 178), Decay = Color3.fromRGB(150, 108, 136), Haze = 1.6 },
		Grade = { TintColor = Color3.fromRGB(255, 240, 226), Saturation = 0.14 },
	},
	britanico = { -- paseo marítimo: más temprano, aire limpio de mar
		Lighting = { ClockTime = 14.6, OutdoorAmbient = Color3.fromRGB(132, 132, 142), ColorShift_Top = Color3.fromRGB(246, 242, 232) },
		Atmosphere = { Color = Color3.fromRGB(216, 230, 242), Decay = Color3.fromRGB(122, 150, 188), Density = 0.26, Haze = 1 },
		Grade = { TintColor = Color3.fromRGB(246, 250, 255), Saturation = 0.08 },
	},
	loteria = { -- plaza mexicana: tarde de sol fuerte y colores vivos
		Lighting = { ClockTime = 15.6, OutdoorAmbient = Color3.fromRGB(140, 124, 118), ColorShift_Top = Color3.fromRGB(255, 230, 196) },
		Atmosphere = { Color = Color3.fromRGB(248, 220, 172), Decay = Color3.fromRGB(168, 122, 96), Haze = 1.4 },
		Grade = { TintColor = Color3.fromRGB(255, 244, 228), Saturation = 0.16 },
	},
	bingo80 = { -- lago: atardecer lila y en calma
		Lighting = { ClockTime = 17.2, OutdoorAmbient = Color3.fromRGB(150, 136, 160), ColorShift_Top = Color3.fromRGB(246, 222, 240) },
		Atmosphere = { Color = Color3.fromRGB(230, 212, 242), Decay = Color3.fromRGB(116, 106, 164), Density = 0.3, Haze = 1.6 },
		Grade = { TintColor = Color3.fromRGB(248, 240, 255), Saturation = 0.08 },
	},
}
task.spawn(function()
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	local holders = {
		Lighting = Lighting, Atmosphere = Lighting:FindFirstChildOfClass("Atmosphere"), Grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect"),
	}
	-- la luz de la plaza, para volver a ella (y como base de cada mapa)
	local plaza = {}
	for _, look in LOOKS do
		for name, props in look do
			local inst = holders[name]
			if inst then
				plaza[name] = plaza[name] or {}
				for prop in props do
					plaza[name][prop] = inst[prop]
				end
			end
		end
	end
	local function apply(look)
		for name, props in look do
			local inst = holders[name]
			if inst then
				for prop, value in props do
					inst[prop] = value
				end
			end
		end
	end
	local function refresh()
		apply(plaza)
		local look = LOOKS[player:GetAttribute("Lobby") or ""]
		if look then
			apply(look)
		end
	end
	player:GetAttributeChangedSignal("Lobby"):Connect(refresh)
	refresh()
end)

-- ── La plaza celebra ──
-- Cuando se enseña a quien cantó en el lobby principal (atributo Showcase): la fuente sube y, sin MENOS EFECTOS,
-- sale confeti de la corona del logo y de las farolas (etiqueta Confetti) y las bombillas hacen la ola dorada.
local CONFETTI = { "#FFC53D", "#FF7EA8", "#5EC8F2", "#9BD86B", "#B79BFF" }
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local confetti: { [BasePart]: { ParticleEmitter } } = {}
track("Confetti", function(p)
	if not p:IsA("BasePart") then
		return
	end
	local list = {}
	for _, hex in CONFETTI do
		local e = Instance.new("ParticleEmitter")
		e.Texture = SPARK -- estrellitas de colores (sin textura no se ve nada)
		e.Color = ColorSequence.new(Color3.fromHex(hex))
		e.Size = NumberSequence.new(0.9)
		e.Squash = NumberSequence.new({ -- se aplasta y se estira: parece que gira en el aire
			NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.25, 0.9), NumberSequenceKeypoint.new(0.5, -0.6),
			NumberSequenceKeypoint.new(0.75, 0.9), NumberSequenceKeypoint.new(1, 0),
		})
		e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-180, 180)
		e.Speed = NumberRange.new(16, 26)
		e.SpreadAngle = Vector2.new(40, 40)
		e.EmissionDirection = Enum.NormalId.Top
		e.Acceleration = Vector3.new(0, -9, 0)
		e.Drag = 1.4
		e.Lifetime = NumberRange.new(4, 6)
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.85, 0), NumberSequenceKeypoint.new(1, 1) })
		e.LightInfluence = 0.8
		e.Rate = 0
		e.Parent = p
		table.insert(list, e)
	end
	confetti[p] = list
end, function(p)
	confetti[p :: BasePart] = nil
end)
task.spawn(function()
	local folder = state:WaitForChild("principal")
	folder:GetAttributeChangedSignal("Showcase"):Connect(function()
		if folder:GetAttribute("Showcase") == nil or camera.CFrame.Position.Magnitude > NEAR then
			return
		end
		party, sparkle = os.clock() + 8, not calm()
		if sparkle then
			for _, list in confetti do
				for _, e in list do
					e:Emit(16)
				end
			end
		end
	end)
end)

-- ── Fuegos artificiales ──
-- Cuando la fuente de los deseos llega a su meta (atributo Fuegos de workspace, la hora del servidor): cohetes que
-- suben desde el borde de la plaza y estallan en colores suaves. Con MENOS EFECTOS, no (el aviso sí llega).
local BURSTS = { "#FFC53D", "#FF7EA8", "#5EC8F2", "#9BD86B", "#B79BFF", "#FFE6A8" }
local function rocket(from: Vector3, to: Vector3, color: Color3)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency, p.Size, p.Position = 1, Vector3.one, from
	local trail = Instance.new("ParticleEmitter") -- la estela al subir
	trail.Texture, trail.Color = SPARK, ColorSequence.new(Color3.fromHex("#FFE6A8"))
	trail.Size, trail.Lifetime, trail.Speed = NumberSequence.new(0.6, 0), NumberRange.new(0.3, 0.5), NumberRange.new(0)
	trail.LightEmission, trail.Rate = 0.3, 60
	trail.Parent = p
	local burst = Instance.new("ParticleEmitter")
	burst.Texture, burst.Color = SPARK, ColorSequence.new(color)
	burst.Size, burst.Lifetime, burst.Speed = NumberSequence.new(2.2, 0), NumberRange.new(1.4, 2.2), NumberRange.new(24, 34)
	burst.SpreadAngle, burst.Drag, burst.Acceleration = Vector2.new(180, 180), 2.2, Vector3.new(0, -6, 0)
	burst.LightEmission, burst.Rate = 0.35, 0
	burst.Parent = p
	p.Parent = workspace
	Ui.tween(p, { Position = to }, 1.2)
	task.delay(1.2, function()
		trail.Enabled = false
		burst:Emit(100)
		Audio.play("pop")
		Debris:AddItem(p, 3)
	end)
end
workspace:GetAttributeChangedSignal("Fuegos"):Connect(function()
	local at = workspace:GetAttribute("Fuegos")
	if typeof(at) ~= "number" or workspace:GetServerTimeNow() - at > 20 or calm() then
		return
	end
	for k = 1, 7 do
		local a = math.rad(k * 360 / 7 + 10)
		local from = Vector3.new(math.cos(a) * 55, 2, math.sin(a) * 55)
		rocket(from, from * 0.5 + Vector3.new(0, 70 + (k % 3) * 9, 0), Color3.fromHex(BURSTS[k % #BURSTS + 1]))
		task.wait(0.45)
	end
end)

-- ── Sonido de cada zona ──
-- Cada pieza con la etiqueta Ambience suena en bucle (AudioPlayer → AudioEmitter) y se oye cada vez menos hasta su
-- Radius; la escucha el oyente de la cámara. Su volumen va con el de los efectos de los ajustes.
local ambiences: { [BasePart]: AudioPlayer } = {}
local function ambienceVolume(p: BasePart): number
	local profile = Ui.profile()
	local sfx = profile and profile.settings and profile.settings.sfx or 0.75
	return (p:GetAttribute("Volume") or 0.4) * sfx
end
track("Ambience", function(p)
	if not p:IsA("BasePart") or ambiences[p] then
		return
	end
	local audio = Instance.new("AudioPlayer")
	audio.Asset = "rbxassetid://" .. tostring(p:GetAttribute("Sound"))
	audio.Looping, audio.Volume = true, ambienceVolume(p)
	local emitter = Instance.new("AudioEmitter")
	local radius = p:GetAttribute("Radius") or 40
	emitter:SetDistanceAttenuation({ [0] = 1, [radius * 0.5] = 0.55, [radius] = 0 })
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = audio, emitter
	audio.Parent, emitter.Parent, wire.Parent = p, p, emitter
	audio:Play()
	ambiences[p] = audio
end, function(p)
	ambiences[p :: BasePart] = nil
end)
Ui.onProfile(function()
	for p, audio in ambiences do
		audio.Volume = ambienceVolume(p)
	end
end)

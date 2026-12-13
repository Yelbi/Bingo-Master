-- El mundo: la plaza central (el lobby principal) y, lejos de ella, un mapa propio por modo,
-- cada uno decorado a su manera:
--   PLAZA DE LA SUERTE     pantalla gigante sobre una fuente con chorros que bailan, mesas, flores y farolas;
--                          alrededor, zonas para explorar (ver «La plaza: zonas para explorar»)
-- Mientras haya pocos jugadores, los lobbies de modo están cerrados (Bingo.MODE_LOBBIES): ni sus portales ni sus
-- mapas se construyen.
--   FERIA AMERICANA       noria, tiovivo, puestos de palomitas, bombillas y banderines
--   PASEO MARÍTIMO         el mar, un paseo de tablas con muelle, casetas de playa, cabinas rojas, un autobús de
--                          dos pisos y la torre del reloj
--   PLAZA MEXICANA         kiosco, papel picado, casitas de colores y cactus
--   LAGO DE LAS GLICINIAS  pérgolas de glicinias, estanque de carpas, farolillos y un puente a la isla del cenador
-- Los mapas están a 4000 studs (más allá del radio de streaming y de las zonas de la plaza): con muchos jugadores
-- nadie se aprieta. Se viaja
-- con el menú o por los portales de la plaza, con la cortina tapando el salto. Cada mapa tiene su pantalla, su
-- bombo, 20 mesas y un portal de vuelta.
-- Sin neón: luz cálida y colores suaves. Taburetes y bancos son asientos (Seat): sentarse es opcional.
-- Se construye al arrancar el servidor, así vive en el repo. Las pantallas (partes con el atributo Screen) las
-- dibuja cada cliente en Screens.client.luau; lo que se mueve, brilla o suena (etiquetas Bob, Tumbler, Twinkle,
-- Spin, RideCar, Swing, Orbit, Fountain, LogoSign, Confetti y Ambience) lo anima Ambient.client.luau; lo que se usa
-- (RideStop, CarouselStop, VipSeat, GoldenBall, KickBall, Goal, Scoreboard, Trampoline, DailyGift, PhotoBooth, Wish, SnowPile,
-- Podium, CardTile, Telescope y MazeGoal), Attractions.server.luau y Attractions.client.luau.
-- En Navidad (Catalog.christmas) la plaza lleva adornos (ver «Navidad en la plaza») y, en cada cliente, nieve.

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Bingo = require(ReplicatedStorage.Shared.Bingo)
local Catalog = require(ReplicatedStorage.Shared.Catalog)

local World = {}
local spawns: { [string]: CFrame } = {}
local zoneSpots: { [string]: CFrame } = {} -- los sitios de la plaza a los que se viaja desde la ventana LOBBIES
local onPortal: ((Player, string) -> ())? = nil

local M = Enum.Material
local NIGHT = Color3.fromHex("#0B1026") -- fondo de las pantallas
local GOLD = Color3.fromHex("#FFC53D")
local BRASS = Color3.fromHex("#D9A441")
local STONE = Color3.fromHex("#E8DCC6")
local STONE_DARK = Color3.fromHex("#B9A68B")
local BRICK = Color3.fromHex("#C27453")
local WOOD = Color3.fromHex("#7E5236")
local WOOD_LIGHT = Color3.fromHex("#B7865A")
local WOOD_DARK = Color3.fromHex("#5A3B2C")
local METAL = Color3.fromHex("#2F3542")
local LEAF = Color3.fromHex("#5F9B3E")
local CREAM = Color3.fromHex("#FFF6E6")
local RED = Color3.fromHex("#E2504C")
local PHONE = Color3.fromHex("#C9302C")
local PLUM = Color3.fromHex("#4B3B5C")
local VERMILION = Color3.fromHex("#C8553D")
local ROCK = Color3.fromHex("#9A93A6")
local CACTUS = Color3.fromHex("#4F9A5A")
local BALLS = { Color3.fromHex("#2FB8FF"), Color3.fromHex("#FF2E88"), GOLD, Color3.fromHex("#8BD346"), Color3.fromHex("#9B6BFF") }
local FLOWERS = { Color3.fromHex("#FF7A9C"), Color3.fromHex("#FFD447"), Color3.fromHex("#FFFFFF"), Color3.fromHex("#FF9F45"), Color3.fromHex("#C792FF") }
local FLAGS = { GOLD, Color3.fromHex("#FF2E88"), Color3.fromHex("#2FB8FF"), Color3.fromHex("#8BD346"), Color3.fromHex("#FF8A3D"), Color3.fromHex("#9B6BFF") }
local PINE = Color3.fromHex("#2D6A3E")
local XMAS_FLAGS = { RED, PINE, GOLD, CREAM }
-- shortcut: se mira al arrancar el servidor; uno que siga abierto el 7 de enero conserva los adornos hasta cerrarse
local XMAS = Catalog.christmas()
local WISTERIA = { Color3.fromHex("#9F7FEA"), Color3.fromHex("#BFA4F5"), Color3.fromHex("#E3D6FF") }
local TITLE = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local NUMBER = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold)
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- los cilindros van tumbados en X; así quedan de pie
local FLOOR = 1.2 -- altura del suelo de plaza y mapas
local MAP_DISTANCE = 4000 -- cada mapa de modo, lejos de la plaza y de los demás
local MAP_AT = {
	americano = Vector3.new(MAP_DISTANCE, 0, 0),
	britanico = Vector3.new(0, 0, MAP_DISTANCE),
	loteria = Vector3.new(-MAP_DISTANCE, 0, 0),
	bingo80 = Vector3.new(0, 0, -MAP_DISTANCE),
}

local rng = Random.new(2026) -- el mismo mundo en todos los servidores
local terrain = workspace.Terrain
local folder = Instance.new("Folder")
folder.Name = "Mundo"
local bulbs = 0 -- bombillas puestas: cada una lleva su número para la ola de luz

local function part(props: { [string]: any }, class: string?): any
	local p: any = Instance.new(class or "Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = M.SmoothPlastic
	for k, v in props do
		if k ~= "Parent" then
			p[k] = v
		end
	end
	p.Parent = props.Parent or folder
	return p
end

-- Cilindro de pie con la base en `at` (su centro en x/z).
local function cyl(at: Vector3, diameter: number, height: number, color: Color3, material: Enum.Material?, props: { [string]: any }?): Part
	local p = props or {}
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(height, diameter, diameter)
	p.CFrame = CFrame.new(at + Vector3.new(0, height / 2, 0)) * UPRIGHT
	p.Color = color
	p.Material = material or M.SmoothPlastic
	return part(p)
end

local function sphere(center: Vector3, diameter: number, color: Color3, material: Enum.Material?, props: { [string]: any }?): Part
	local p = props or {}
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(diameter, diameter, diameter)
	p.Position = center
	p.Color = color
	p.Material = material or M.SmoothPlastic
	return part(p)
end

-- Bloque colocado en el marco `f`: para montar objetos girados (carritos, cabinas, casetas, el autobús...).
local function piece(f: CFrame, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?, props: { [string]: any }?, class: string?): any
	local p = props or {}
	p.Size, p.CFrame, p.Color, p.Material = size, f * offset, color, material or M.SmoothPlastic
	return part(p, class)
end

-- Pieza alargada de `a` a `b` (patas, vigas, radios, tablas, hojas); `up` orienta su grosor.
local function bar(a: Vector3, b: Vector3, width: number, thick: number, color: Color3, material: Enum.Material?, props: { [string]: any }?, up: Vector3?): any
	local p = props or {}
	local along = b - a
	local u = up or Vector3.yAxis
	if math.abs(along.Unit:Dot(u)) > 0.98 then
		u = if math.abs(along.Unit.X) < 0.7 then Vector3.xAxis else Vector3.zAxis -- casi paralela a «arriba»: vale otro
	end
	p.Size = Vector3.new(width, thick, along.Magnitude)
	p.CFrame = CFrame.lookAt((a + b) / 2, b, u)
	p.Color = color
	p.Material = material or M.SmoothPlastic
	return part(p)
end

-- Lo que flota (globos, bolas gigantes, barcas): lo mueve Ambient.client.luau; las piezas de un mismo objeto comparten fase.
local function bob(parts: { BasePart }, amp: number, speed: number)
	local phase = rng:NextNumber(0, 2 * math.pi)
	for _, p in parts do
		p:SetAttribute("Amp", amp)
		p:SetAttribute("Speed", speed)
		p:SetAttribute("Phase", phase)
		p:AddTag("Bob")
	end
end

local function light(p: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, brightness, false
	l.Parent = p
end

local function sign(p: BasePart, face: Enum.NormalId, text: string, color: Color3, outline: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.LightInfluence = 0.3
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.92, 0.78)
	label.Position = UDim2.fromScale(0.04, 0.11)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.FontFace = TITLE
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = outline, 3
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = p
end

-- Bombilla cálida (sin neón): las de un cordel o un cartel se encienden en ola (etiqueta Twinkle).
local function bulb(at: Vector3, size: number?, props: { [string]: any }?): Part
	local p = props or {}
	p.CanCollide, p.CastShadow = false, false
	local b = sphere(at, size or 0.7, Color3.fromHex("#FFF1C9"), M.SmoothPlastic, p)
	bulbs += 1
	b:SetAttribute("Index", bulbs)
	b:AddTag("Twinkle")
	return b
end

-- Asiento invisible sobre un cojín o un banco, mirando hacia `toward`: basta con acercarse para sentarse (y
-- saltar para levantarse). Nadie tiene que sentarse para jugar.
local function seat(top: Vector3, toward: Vector3)
	local at = top + Vector3.new(0, 0.1, 0)
	part({
		Name = "Asiento", Size = Vector3.new(2, 0.2, 2), CFrame = CFrame.lookAt(at, Vector3.new(toward.X, at.Y, toward.Z)),
		Transparency = 1, CanCollide = false, CastShadow = false,
	}, "Seat")
end

-- Botón de acercarse (ProximityPrompt).
local function prompt(parent: Instance, action: string, object: string, distance: number?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText, p.ObjectText = action, object
	p.HoldDuration, p.MaxActivationDistance, p.RequiresLineOfSight = 0, distance or 10, false
	p.Parent = parent
	return p
end

-- Asiento solo para VIP (mesas VIP y silla legendaria): no se sienta al tocarlo, sino con su botón; el servidor
-- mira el pase (Attractions.server.luau) y cada cliente pone el texto del botón según sea VIP o no.
local function vipSeat(top: Vector3, toward: Vector3, label: string?): Seat
	local at = top + Vector3.new(0, 0.1, 0)
	local s = part({
		Name = "AsientoVIP", Size = Vector3.new(2, 0.2, 2), CFrame = CFrame.lookAt(at, Vector3.new(toward.X, at.Y, toward.Z)),
		Transparency = 1, CanCollide = false, CanTouch = false, CastShadow = false,
	}, "Seat")
	prompt(s, "Sentarse", label or "Asiento VIP", 7)
	s:AddTag("VipSeat")
	return s
end

-- Asiento de atracción: tampoco se sienta al tocarlo (la cabina se mueve en cada cliente; en el servidor sigue
-- donde se construyó): sube el botón de la parada.
local function rideSeat(cf: CFrame, parent: Instance)
	part({ Name = "Asiento", Size = Vector3.new(2, 0.2, 2), CFrame = cf, Transparency = 1, CanCollide = false, CanTouch = false, CastShadow = false, Parent = parent }, "Seat")
end

-- Parada de una atracción: poste con el botón para subir (el servidor busca la cabina que está ahí) y, si
-- `sign`, un cartel encima que cada cliente rellena con lo que falta para que salga o llegue.
local function rideStop(f: CFrame, ride: string, stop: number, action: string, object: string, sign: boolean?)
	piece(f, Vector3.new(0.5, 4, 0.5), CFrame.new(0, 2, 0), BRASS, M.Metal)
	local box = piece(f, Vector3.new(1.8, 1.3, 1.1), CFrame.new(0, 4.6, 0), RED)
	prompt(box, action, object, 12)
	box:SetAttribute("Ride", ride)
	box:SetAttribute("Stop", stop)
	box:AddTag("RideStop")
	if sign then
		local board = piece(f, Vector3.new(6.4, 1.7, 0.3), CFrame.new(0, 6.3, 0), NIGHT)
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local gui = Instance.new("SurfaceGui")
			gui.Face, gui.LightInfluence = face, 0
			gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 40
			local label = Instance.new("TextLabel")
			label.Name = "Texto"
			label.Size, label.BackgroundTransparency, label.TextScaled = UDim2.fromScale(1, 1), 1, true
			label.FontFace, label.TextColor3, label.Text = TITLE, GOLD, ""
			label.Parent = gui
			gui.Parent = board
		end
		board:SetAttribute("Ride", ride)
		board:SetAttribute("Stop", stop)
		board:AddTag("RideSign")
	end
end

local function leafColor(): Color3
	local r = rng:NextNumber()
	if r < 0.14 then
		return Color3.fromHex("#F2A7C3") -- cerezo en flor
	elseif r < 0.28 then
		return Color3.fromHex("#E39A3B") -- otoño
	end
	return LEAF:Lerp(Color3.fromHex("#8DBE4F"), rng:NextNumber())
end

-- Árbol redondeado: tronco y cuatro copas de tonos un poco distintos.
local function tree(at: Vector3, size: number, leaves: Color3)
	local h = 5.5 * size
	cyl(at, 1.2 * size, h + 1, WOOD, M.Wood)
	local top = at + Vector3.new(0, h, 0)
	local pale, dark = Color3.fromRGB(255, 255, 190), Color3.new(0, 0, 0)
	sphere(top + Vector3.new(0, 2.6 * size, 0), 7.4 * size, leaves, M.Grass)
	sphere(top + Vector3.new(2.1 * size, 1.2 * size, 0.8 * size), 5.2 * size, leaves:Lerp(dark, 0.12), M.Grass)
	sphere(top + Vector3.new(-1.8 * size, 1.5 * size, -1.2 * size), 5.6 * size, leaves:Lerp(pale, 0.1), M.Grass)
	sphere(top + Vector3.new(0.4 * size, 4.6 * size, -0.6 * size), 4.6 * size, leaves:Lerp(pale, 0.18), M.Grass)
end

-- Farola de hierro con farol de cristal; `lit` le pone luz (solo unas pocas, por rendimiento).
local function lamp(at: Vector3, lit: boolean?)
	cyl(at, 1.5, 0.7, METAL, M.Metal)
	cyl(at, 0.42, 9.6, METAL, M.Metal)
	local lantern = part({
		Size = Vector3.new(1.3, 1.7, 1.3), Position = at + Vector3.new(0, 10.4, 0), Color = Color3.fromHex("#FFE2A0"),
		Material = M.Glass, Transparency = 0.1, CastShadow = false,
	})
	part({ Size = Vector3.new(1.8, 0.35, 1.8), Position = at + Vector3.new(0, 11.4, 0), Color = METAL, Material = M.Metal })
	sphere(at + Vector3.new(0, 11.8, 0), 0.55, METAL, M.Metal)
	if lit then
		light(lantern, Color3.fromRGB(255, 205, 140), 18, 0.8)
	end
end

local function flowerBed(at: Vector3, diameter: number, colors: { Color3 }?)
	local palette = colors or FLOWERS
	cyl(at, diameter, 1, BRICK, M.Brick)
	cyl(at, diameter - 0.9, 1.08, Color3.fromHex("#5A3B28"), M.Ground)
	for _ = 1, math.floor(diameter) do
		local a, r = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(0, diameter / 2 - 1.1)
		local p = at + Vector3.new(math.cos(a) * r, 1.4, math.sin(a) * r)
		sphere(p, rng:NextNumber(1.1, 1.5), LEAF, M.Grass)
		sphere(p + Vector3.new(0, 0.6, 0), rng:NextNumber(0.6, 0.9), palette[rng:NextInteger(1, #palette)])
	end
end

-- Tres globos atados en `at`.
local function balloons(at: Vector3, accent: Color3)
	local colors = { accent, CREAM, BALLS[rng:NextInteger(1, #BALLS)] }
	for k = 1, 3 do
		local a = k / 3 * 2 * math.pi + rng:NextNumber(0, 1)
		local top = at + Vector3.new(math.cos(a) * 1.4, 6 + k * 0.7, math.sin(a) * 1.4)
		local balloon = sphere(top, 2.3, colors[k], M.SmoothPlastic, { Reflectance = 0.12, CanCollide = false, CastShadow = false })
		local knot = top - Vector3.new(0, 1.15, 0)
		local cord = part({
			Size = Vector3.new(0.06, 0.06, (knot - at).Magnitude), CFrame = CFrame.lookAt((at + knot) / 2, knot), Color = CREAM,
			CanCollide = false, CastShadow = false,
		})
		bob({ balloon, cord }, 0.35, rng:NextNumber(0.9, 1.4))
	end
end

-- Mesa redonda con tres taburetes (cada uno con su asiento, mirando a la mesa) y, una sí y una no, sombrilla o globos.
local function tableSet(at: Vector3, angle: number, accent: Color3, parasol: boolean)
	cyl(at, 2.2, 0.3, WOOD, M.Wood)
	cyl(at, 0.9, 3.2, WOOD, M.Wood)
	cyl(at + Vector3.new(0, 3.2, 0), 7, 0.4, WOOD_LIGHT, M.WoodPlanks)
	for k = 1, 3 do
		local b = angle + k * 2.1
		local s = at + Vector3.new(math.cos(b) * 5.4, 0, math.sin(b) * 5.4)
		cyl(s, 0.5, 1.9, WOOD, M.Wood)
		cyl(s + Vector3.new(0, 1.9, 0), 2.5, 0.45, accent:Lerp(CREAM, 0.35), M.Fabric)
		seat(s + Vector3.new(0, 2.35, 0), at)
	end
	if parasol then
		cyl(at + Vector3.new(0, 3.6, 0), 0.3, 6.4, CREAM, M.Metal)
		cyl(at + Vector3.new(0, 9, 0), 11, 0.35, accent, M.Fabric)
		cyl(at + Vector3.new(0, 9.35, 0), 7.6, 0.4, CREAM, M.Fabric)
		cyl(at + Vector3.new(0, 9.75, 0), 4, 0.45, accent, M.Fabric)
		sphere(at + Vector3.new(0, 10.45, 0), 0.7, CREAM, M.Metal)
	else
		balloons(at + Vector3.new(0, 3.6, 0), accent)
	end
end

local function tables(center: Vector3, radius: number, count: number, accents: { Color3 })
	for i = 1, count do
		local a = (i - 0.5) / count * math.pi * 2
		tableSet(center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius), a, accents[(i - 1) % #accents + 1], i % 2 == 1)
	end
end

-- Bombo de bolas: la jaula (un Model con la etiqueta Tumbler y el atributo Lobby) gira sobre su eje.
local function tumbler(at: Vector3, facing: Vector3, s: number, key: string, accent: Color3)
	local axisY = 5.2 * s
	local center = CFrame.lookAt(at + Vector3.new(0, axisY, 0), at + Vector3.new(0, axisY, 0) + facing)
	part({ Size = Vector3.new(9.4 * s, 0.6 * s, 3.6 * s), CFrame = center * CFrame.new(0, -axisY + 0.3 * s, 0), Color = WOOD, Material = M.WoodPlanks })
	for _, x in { -4.2, 4.2 } do
		part({ Size = Vector3.new(0.7 * s, axisY, 0.7 * s), CFrame = center * CFrame.new(x * s, -axisY / 2, 0), Color = BRASS, Material = M.Metal })
	end
	local cage = Instance.new("Model")
	cage.Name = "Bombo"
	local axle = part({
		Shape = Enum.PartType.Cylinder, Size = Vector3.new(8.8 * s, 0.4 * s, 0.4 * s), CFrame = center, Color = BRASS, Material = M.Metal, Parent = cage,
	})
	for _, x in { -3, 3 } do
		part({
			Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3 * s, 6.6 * s, 6.6 * s), CFrame = center * CFrame.new(x * s, 0, 0),
			Color = accent, Material = M.Glass, Transparency = 0.3, Parent = cage,
		})
	end
	for k = 1, 10 do
		local a = k / 10 * 2 * math.pi
		part({
			Shape = Enum.PartType.Cylinder, Size = Vector3.new(6 * s, 0.22 * s, 0.22 * s),
			CFrame = center * CFrame.new(0, math.cos(a) * 3.1 * s, math.sin(a) * 3.1 * s), Color = BRASS, Material = M.Metal, Parent = cage,
		})
	end
	for k = 1, 10 do
		local a, r = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(0, 2.1 * s)
		local p = center * CFrame.new(rng:NextNumber(-2.2, 2.2) * s, math.cos(a) * r, math.sin(a) * r)
		sphere(p.Position, 0.95 * s, BALLS[k % #BALLS + 1], M.SmoothPlastic, { Reflectance = 0.1, Parent = cage })
	end
	cage.PrimaryPart = axle
	cage.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- llega entero al cliente, para girarlo de una pieza
	cage:SetAttribute("Lobby", key)
	cage:AddTag("Tumbler")
	cage.Parent = folder
end

-- Bola gigante con su número sobre un pedestal; flota un poco.
local function giantBall(at: Vector3, number: number, color: Color3, face: Vector3)
	cyl(at, 3.6, 2.2, STONE, M.Marble)
	local center = at + Vector3.new(0, 5.1, 0)
	local ball = sphere(center, 4.6, color, M.SmoothPlastic, { Reflectance = 0.08 })
	local disc = part({
		Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 2.6, 2.6), Color = Color3.new(1, 1, 1),
		CFrame = CFrame.lookAt(center, center + face) * CFrame.Angles(0, math.rad(90), 0) + face * 2.15,
	})
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence = Enum.NormalId.Right, 0.6
	gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 50
	local label = Instance.new("TextLabel")
	label.AnchorPoint, label.Position, label.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.66, 0.6)
	label.BackgroundTransparency, label.TextScaled = 1, true
	label.Text, label.FontFace, label.TextColor3 = tostring(number), NUMBER, NIGHT
	label.Parent = gui
	gui.Parent = disc
	bob({ ball, disc }, 0.5, 0.8)
end

-- Guirnalda de banderines entre dos puntos, con un poco de caída (también el papel picado: otros colores y tamaño).
local function bunting(a: Vector3, b: Vector3, sag: number, colors: { Color3 }?, size: Vector2?)
	local palette, flag = colors or FLAGS, size or Vector2.new(1.2, 1.4)
	local n = math.max(4, math.floor((b - a).Magnitude / (flag.X + 1.2)))
	local along = (b - a).Unit
	local facing = Vector3.new(-along.Z, 0, along.X)
	local prev = a
	for k = 1, n do
		local t = k / n
		local p = a:Lerp(b, t) - Vector3.new(0, sag * 4 * t * (1 - t), 0)
		part({ Size = Vector3.new(0.08, 0.08, (p - prev).Magnitude), CFrame = CFrame.lookAt((p + prev) / 2, p), Color = CREAM, CanCollide = false, CastShadow = false })
		if k < n then
			part({
				Size = Vector3.new(flag.X, flag.Y, 0.05), CFrame = CFrame.lookAt(p, p + facing) * CFrame.new(0, -flag.Y / 2 - 0.05, 0), Color = palette[k % #palette + 1],
				Material = M.Fabric, CanCollide = false, CastShadow = false,
			})
		end
		prev = p
	end
end

-- Cordel de bombillas entre dos puntos, con su caída.
local function lights(a: Vector3, b: Vector3, sag: number)
	local n = math.max(3, math.floor((b - a).Magnitude / 2.6))
	local prev = a
	for k = 1, n do
		local t = k / n
		local p = a:Lerp(b, t) - Vector3.new(0, sag * 4 * t * (1 - t), 0)
		part({ Size = Vector3.new(0.08, 0.08, (p - prev).Magnitude), CFrame = CFrame.lookAt((p + prev) / 2, p), Color = METAL, CanCollide = false, CastShadow = false })
		if k < n then
			bulb(p - Vector3.new(0, 0.4, 0), 0.6)
		end
		prev = p
	end
end

-- Portal: arco de piedra mirando hacia quien llega. Cruzarlo te lleva al lobby `key`.
local cooldown: { [Player]: number } = {}
local function portal(base: CFrame, color: Color3, title: string, key: string)
	for _, x in { -7.6, 7.6 } do
		part({ Size = Vector3.new(3.4, 0.8, 3.4), CFrame = base * CFrame.new(x, 0.4, 0), Color = STONE_DARK, Material = M.Concrete })
		part({ Size = Vector3.new(2.6, 14.6, 2.6), CFrame = base * CFrame.new(x, 8.1, 0), Color = STONE, Material = M.Limestone })
		part({ Size = Vector3.new(3.4, 0.8, 3.4), CFrame = base * CFrame.new(x, 15.8, 0), Color = STONE_DARK, Material = M.Concrete })
		-- macetas con flores delante de cada columna
		local pot = (base * CFrame.new(x, 0, -3.4)).Position
		cyl(pot, 2.6, 1.8, BRICK, M.Brick)
		sphere(pot + Vector3.new(0, 2.6, 0), 2.8, LEAF, M.Grass)
		for k = 1, 4 do
			local a = k / 4 * 2 * math.pi
			sphere(pot + Vector3.new(math.cos(a) * 0.9, 3.4, math.sin(a) * 0.9), 0.7, FLOWERS[(k + #title) % #FLOWERS + 1])
		end
	end
	part({ Size = Vector3.new(19.4, 1.4, 3), CFrame = base * CFrame.new(0, 16.9, 0), Color = WOOD, Material = M.Wood })
	local field = part({
		Name = "Portal", Size = Vector3.new(12.6, 15.4, 0.4), CFrame = base * CFrame.new(0, 7.9, 0), Color = color,
		Material = M.ForceField, CanCollide = false, CastShadow = false,
	})
	field:SetAttribute("Lobby", key)
	local board = part({ Size = Vector3.new(16, 3.6, 0.5), CFrame = base * CFrame.new(0, 19.6, 0), Color = color })
	part({ Size = Vector3.new(16.8, 4.4, 0.3), CFrame = base * CFrame.new(0, 19.6, 0), Color = WOOD, Material = M.Wood })
	local outline = color:Lerp(Color3.new(0, 0, 0), 0.55)
	sign(board, Enum.NormalId.Front, title, Color3.new(1, 1, 1), outline)
	sign(board, Enum.NormalId.Back, title, Color3.new(1, 1, 1), outline)
	field.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		if player and onPortal and os.clock() - (cooldown[player] or 0) > 2 then
			cooldown[player] = os.clock()
			onPortal(player, key)
		end
	end)
end

-- Pantalla para el lobby `key` (la dibuja el cliente); faces = caras con imagen, separadas por comas.
local function screen(cf: CFrame, size: Vector3, key: string, faces: string, trim: Color3): Part
	local s = part({ Name = "Pantalla", Size = size, CFrame = cf, Color = NIGHT })
	s:SetAttribute("Screen", key)
	s:SetAttribute("Faces", faces)
	if string.find(faces, ",") then
		-- de varias caras: marcos arriba y abajo para no tapar ninguna
		for _, y in { -1, 1 } do
			local at = cf * CFrame.new(0, y * (size.Y / 2 + 0.4), 0)
			part({ Size = Vector3.new(size.X + 1.2, 0.8, size.Z + 1.2), CFrame = at, Color = METAL, Material = M.Metal })
			part({ Size = Vector3.new(size.X + 1.4, 0.25, size.Z + 1.4), CFrame = at, Color = trim, Material = M.Metal })
		end
	else
		part({ Size = Vector3.new(size.X + 1.4, size.Y + 1.4, 0.6), CFrame = cf * CFrame.new(0, 0, size.Z / 2 + 0.1), Color = METAL, Material = M.Metal })
		part({ Size = Vector3.new(size.X + 1.4, 0.5, 1.6), CFrame = cf * CFrame.new(0, size.Y / 2 + 0.95, 0.2), Color = trim })
	end
	return s
end

-- Torre con la pantalla de cuatro caras: la ven todas las mesas de alrededor. `y` = altura del centro de la
-- pantalla. Devuelve la altura de la tapa, para el remate de cada sitio.
local function tower(c: Vector3, key: string, trim: Color3, column: Color3, material: Enum.Material, y: number): number
	local base = c + Vector3.new(0, FLOOR, 0)
	cyl(base, 9, 2.4, STONE, M.Marble)
	cyl(base + Vector3.new(0, 2.4, 0), 4.4, y - 12.8, column, material)
	for _, h in { 7, 13 } do
		cyl(base + Vector3.new(0, h, 0), 5.4, 0.5, BRASS, M.Metal)
	end
	cyl(c + Vector3.new(0, y - 9.2, 0), 10, 1.1, BRASS, M.Metal)
	screen(CFrame.new(c + Vector3.new(0, y, 0)), Vector3.new(26, 14.6, 26), key, "Front,Back,Left,Right", trim)
	cyl(c + Vector3.new(0, y + 8.1, 0), 10, 1.2, METAL, M.Metal)
	return y + 9.3
end

-- Banco de tablas con respaldo y patas de hierro: dos asientos mirando hacia `facing`.
local function bench(at: Vector3, facing: Vector3)
	local f = CFrame.lookAt(at, at + facing)
	piece(f, Vector3.new(6, 0.35, 1.8), CFrame.new(0, 1.9, 0), WOOD_LIGHT, M.WoodPlanks)
	piece(f, Vector3.new(6, 1.4, 0.3), CFrame.new(0, 2.9, 0.85) * CFrame.Angles(math.rad(12), 0, 0), WOOD_LIGHT, M.WoodPlanks)
	for _, x in { -2.6, 2.6 } do
		piece(f, Vector3.new(0.3, 1.75, 1.6), CFrame.new(x, 0.875, 0), METAL, M.Metal)
	end
	for _, x in { -1.5, 1.5 } do
		seat((f * CFrame.new(x, 2.075, 0)).Position, (f * CFrame.new(x, 2.075, -4)).Position)
	end
end

local function lighting()
	-- tarde dorada: sol bajo y cálido, sombras suaves y un poco de bruma en el horizonte (cada mapa la retoca en
	-- su cliente, ver Ambient.client.luau)
	Lighting.ClockTime = 16.4
	Lighting.GeographicLatitude = 35
	Lighting.Brightness = 2.2
	Lighting.Ambient = Color3.fromRGB(70, 62, 72)
	Lighting.OutdoorAmbient = Color3.fromRGB(132, 120, 128)
	Lighting.EnvironmentDiffuseScale = 0.45
	Lighting.EnvironmentSpecularScale = 0.35
	Lighting.ColorShift_Top = Color3.fromRGB(255, 232, 205)
	Lighting.ColorShift_Bottom = Color3.new(0, 0, 0)
	Lighting.ShadowSoftness = 0.3
	Lighting.GlobalShadows = true
	Lighting.ExposureCompensation = 0
	local function effect(class: string): any
		return Lighting:FindFirstChildOfClass(class) or Instance.new(class, Lighting)
	end
	local atmosphere = effect("Atmosphere")
	-- un poco más de bruma que antes: el borde del mundo (y las colinas lejanas) se funde con el cielo
	atmosphere.Density, atmosphere.Offset, atmosphere.Glare, atmosphere.Haze = 0.34, 0.25, 0.2, 1.6
	atmosphere.Color, atmosphere.Decay = Color3.fromRGB(242, 214, 190), Color3.fromRGB(128, 118, 150)
	local bloom = effect("BloomEffect")
	bloom.Intensity, bloom.Size, bloom.Threshold = 0.25, 24, 1.6 -- casi nada brilla tanto: sin deslumbrar
	local grade = effect("ColorCorrectionEffect")
	grade.Brightness, grade.Contrast, grade.Saturation, grade.TintColor = 0.02, 0.08, 0.1, Color3.fromRGB(255, 247, 236)
	local rays = effect("SunRaysEffect")
	rays.Enabled, rays.Intensity, rays.Spread = true, 0.04, 0.6
	for _, e in Lighting:GetChildren() do
		if e:IsA("DepthOfFieldEffect") or e:IsA("BlurEffect") then
			e.Enabled = false
		end
	end
	local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds", terrain)
	clouds.Cover, clouds.Density, clouds.Color = 0.55, 0.45, Color3.fromRGB(255, 242, 228)
	workspace.GlobalWind = Vector3.new(4, 0, 2) -- mece la hierba y mueve las nubes
	-- colores del terreno (valen para todos los mapas) y un agua clara, con poco oleaje
	terrain:SetMaterialColor(M.Grass, Color3.fromHex("#86B152"))
	terrain:SetMaterialColor(M.LeafyGrass, Color3.fromHex("#77A84E"))
	terrain:SetMaterialColor(M.Ground, Color3.fromHex("#8E7356"))
	terrain:SetMaterialColor(M.Sand, Color3.fromHex("#E8D5A6"))
	terrain:SetMaterialColor(M.Mud, Color3.fromHex("#6E5A47"))
	terrain:SetMaterialColor(M.Cobblestone, Color3.fromHex("#C9B79A")) -- los paseos de la plaza: piedra clara y cálida
	terrain.WaterColor = Color3.fromHex("#3A93B8")
	terrain.WaterTransparency = 0.55
	terrain.WaterReflectance = 0.45
	terrain.WaterWaveSize = 0.12
	terrain.WaterWaveSpeed = 6
end

-- Terreno. Medido: con el bloque hasta y = -2 la hierba queda en y = 0; el agua queda a la altura a la que se
-- rellena (la del lago, excavado con un cilindro, un stud más baja).
-- Bajo las losas va tierra (ReplaceMaterial, que solo acepta cajas: los círculos van por franjas), para que la
-- hierba no asome entre ellas.
local function dirt(from: Vector3, to: Vector3, material: Enum.Material?, into: Enum.Material?)
	terrain:ReplaceMaterial(Region3.new(from, to):ExpandToGrid(4), 4, material or M.Grass, into or M.Ground)
end

local function dirtCircle(c: Vector3, radius: number, material: Enum.Material?, into: Enum.Material?)
	for z = -radius, radius, 4 do
		local half = math.sqrt(math.max(0, radius * radius - z * z))
		if half > 2 then -- una caja sin anchura no vale como región
			dirt(Vector3.new(c.X - half, -8, c.Z + z), Vector3.new(c.X + half, 4, c.Z + z + 4), material, into)
		end
	end
end

-- Hierba alta que atraviesa los suelos: bajo cada suelo plano y fino (losa o disco de hasta 1,6 de grueso) y en 4
-- studs alrededor, la hierba del terreno pasa a LeafyGrass (verde y sin briznas altas: ni asoma por el suelo ni deja
-- el borde marrón de la rejilla de 4). Se hace al final de build, con todo el mundo ya puesto. Medido el 12/12:
-- 38 suelos tenían hierba debajo.
local function clearGrassUnderFloors(root: Instance)
	for _, p in root:GetDescendants() do
		if p:IsA("Part") and p.Transparency < 0.9 then
			local cf, size, c = p.CFrame, p.Size, p.Position
			if p.Shape == Enum.PartType.Cylinder and math.abs(cf.RightVector.Y) > 0.98 and size.X <= 1.6 and size.Y >= 4 then
				local r, y0, y1 = size.Y / 2 + 4, c.Y - size.X / 2 - 4, c.Y + size.X / 2 + 2
				for z = -r, r, 4 do
					-- el ancho de la franja, por su borde más cercano al centro: medido por el lado del borde lejano, la
					-- primera franja salía sin anchura y dejaba hierba en el borde sur del disco
					local near = math.max(0, z, -(z + 4))
					local half = math.sqrt(math.max(0, r * r - near * near))
					if half > 2 then -- una caja sin anchura no vale como región
						dirt(Vector3.new(c.X - half, y0, c.Z + z), Vector3.new(c.X + half, y1, c.Z + z + 4), M.Grass, M.LeafyGrass)
					end
				end
			elseif p.Shape == Enum.PartType.Block and math.abs(cf.UpVector.Y) > 0.98 and size.Y <= 1.6 and size.X >= 3 and size.Z >= 3 then
				local ext = Vector3.new( -- la caja alineada con los ejes que cubre la losa (puede estar girada), y 4 más
					math.abs(cf.RightVector.X) * size.X / 2 + math.abs(cf.LookVector.X) * size.Z / 2 + 4,
					size.Y / 2,
					math.abs(cf.RightVector.Z) * size.X / 2 + math.abs(cf.LookVector.Z) * size.Z / 2 + 4
				)
				dirt(c - ext - Vector3.new(0, 4, 0), c + ext + Vector3.new(0, 2, 0), M.Grass, M.LeafyGrass)
			end
		end
	end
end

-- Colinas entre los radios r0 y r1 alrededor de `c`; `skip` descarta sitios (p. ej. donde está el mar).
local function hills(c: Vector3, count: number, r0: number, r1: number, material: Enum.Material, skip: ((Vector3) -> boolean)?)
	for k = 1, count do
		local a = k / count * 2 * math.pi + rng:NextNumber(-0.1, 0.1)
		local r, depth, size = rng:NextNumber(r0, r1), rng:NextNumber(16, 32), rng:NextNumber(44, 78)
		local at = Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		if not (skip and skip(at)) then
			terrain:FillBall(c + at - Vector3.new(0, depth, 0), size, material)
		end
	end
end

-- Medido: con Include sobre el terreno el rayo no devolvía nada; excluyendo la carpeta (aún sin colgar del
-- workspace mientras se construye) solo encuentra terreno.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.FilterDescendantsInstances = { folder }
groundParams.IgnoreWater = false

-- Reparte `count` cosas (árboles, cactus...) sobre el terreno entre los radios r0 y r1 de `c`: nunca en el agua,
-- lejos de las zonas de `avoid` ({posición local, radio}) y, si se da `allow`, solo donde diga (material y
-- posición local). Se plantan al final de build: el terreno recién rellenado aún no responde a los rayos.
local groves: { () -> () } = {}
local function grove(c: Vector3, count: number, r0: number, r1: number, avoid: { { any } }, make: (Vector3) -> (), allow: ((Enum.Material, Vector3) -> boolean)?)
	table.insert(groves, function()
		local placed = 0
		for _ = 1, count * 4 do
			if placed >= count then
				break
			end
			local a, r = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(r0, r1)
			local at = Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			local clear = true
			for _, zone in avoid do
				if (at - zone[1]).Magnitude < zone[2] then
					clear = false
					break
				end
			end
			local hit = clear and workspace:Raycast(c + at + Vector3.new(0, 150, 0), Vector3.new(0, -300, 0), groundParams)
			if hit and hit.Material ~= M.Water and (not allow or allow(hit.Material, at)) then
				make(Vector3.new(c.X + at.X, hit.Position.Y - 0.3, c.Z + at.Z))
				placed += 1
			end
		end
	end)
end

-- Suelo de un mapa de modo: 720×720 de `land` alrededor de `c` y colinas en el borde.
--   sea = z local de la orilla: al norte, mar hasta el horizonte (playa en pendiente, fondo y agua), sin colinas.
--   lake = {centro local, radio}: un lago excavado; las colinas de la otra orilla salen del agua.
local function mapGround(c: Vector3, land: Enum.Material, opts: { sea: number?, lake: { any }?, bottom: Enum.Material? }?)
	local o = opts or {}
	if o.sea then
		local far = -760
		local mid, length = c.Z + (o.sea + far) / 2, o.sea - far
		-- primero el agua (su superficie, en y = -1,5: justo bajo la hierba); el fondo y la playa la pisan donde son sólidos
		terrain:FillBlock(CFrame.new(c.X, -4.75, mid), Vector3.new(1400, 6.5, length), M.Water)
		terrain:FillBlock(CFrame.new(c.X, -11, mid), Vector3.new(1400, 6, length), o.bottom or M.Sand)
		terrain:FillWedge(CFrame.new(c.X, -5, c.Z + o.sea - 30), Vector3.new(720, 6, 60), o.bottom or M.Sand)
		terrain:FillBlock(CFrame.new(c.X, -6, c.Z + (o.sea + 360) / 2), Vector3.new(720, 8, 360 - o.sea), land)
	else
		terrain:FillBlock(CFrame.new(c.X, -6, c.Z), Vector3.new(720, 8, 720), land)
	end
	if o.lake then
		local at, radius = c + o.lake[1], o.lake[2]
		terrain:FillCylinder(CFrame.new(at.X, -6, at.Z), 12, radius, M.Air)
		terrain:FillCylinder(CFrame.new(at.X, -3, at.Z), 6, radius, M.Water)
		terrain:FillCylinder(CFrame.new(at.X, -9, at.Z), 6, radius, o.bottom or M.Mud)
	end
	local sea = o.sea
	hills(c, 20, 250, 310, land, if sea then function(at: Vector3): boolean
		return at.Z < sea + 60
	end else nil)
end

-- Fuente del estanque: doce chorros en arco hacia la torre, gotas, espuma donde caen y una bruma fina. Va en un
-- Model que llega entero al cliente (etiqueta Fountain); Ambient apunta los chorros y los hace subir y bajar por
-- turnos. Aquí solo se colocan las piezas.
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPRAY = ColorSequence.new(Color3.fromHex("#F4FBFF"), Color3.fromHex("#C4EAF7"))
local function particles(parent: Instance, props: { [string]: any })
	local e: any = Instance.new("ParticleEmitter")
	e.Texture = SMOKE
	e.Color = SPRAY
	e.LightEmission = 0.1
	e.LightInfluence = 0.8
	for k, v in props do
		e[k] = v
	end
	e.Parent = parent
end

local function fountain(center: Vector3, water: number)
	local m = Instance.new("Model")
	m.Name = "Fuente"
	local holder = part({
		Name = "Chorros", Size = Vector3.one, CFrame = CFrame.new(center.X, water, center.Z), Transparency = 1,
		CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Parent = m,
	})
	local FROM, TO = 12.6, 6.2
	for i = 1, 12 do
		local a = (i - 0.5) / 12 * 2 * math.pi
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		cyl(holder.Position + out * FROM - Vector3.new(0, 0.4, 0), 0.8, 0.65, BRASS, M.Metal, { Parent = m }) -- boquilla
		local start = Instance.new("Attachment")
		start.Name = "Salida"
		start.Position = out * FROM + Vector3.new(0, 0.3, 0)
		start:SetAttribute("Jet", i)
		start:SetAttribute("Out", out)
		start:SetAttribute("Range", FROM - TO)
		start:SetAttribute("Height", 5)
		start:SetAttribute("Gravity", 40)
		start.Parent = holder
		local finish = Instance.new("Attachment")
		finish.Name = "Caida"
		finish.Position = out * TO
		finish.Parent = holder
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = start, finish
		beam.Width0, beam.Width1 = 0.55, 0.38
		beam.Segments = 20
		beam.FaceCamera = true
		beam.Color = SPRAY
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.75, 0.4), NumberSequenceKeypoint.new(1, 0.75) })
		beam.LightEmission, beam.LightInfluence = 0.1, 0.9
		beam.Parent = start
		particles(start, {
			Name = "Gotas", EmissionDirection = Enum.NormalId.Right, Rate = 26, Speed = NumberRange.new(21), Lifetime = NumberRange.new(1),
			Size = NumberSequence.new(0.34, 0.16), SpreadAngle = Vector2.new(2, 2), Acceleration = Vector3.new(0, -40, 0),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.85, 0.5), NumberSequenceKeypoint.new(1, 1) }),
		})
		-- la espuma, en su propio punto mirando hacia arriba (Ambient gira el de la caída con el chorro)
		local foam = Instance.new("Attachment")
		foam.Name = "Espuma"
		foam.Position = out * TO
		foam:SetAttribute("Jet", i)
		foam.Parent = holder
		particles(foam, {
			Name = "Espuma", EmissionDirection = Enum.NormalId.Top, Rate = 14, Speed = NumberRange.new(1.5, 3), Lifetime = NumberRange.new(0.5, 0.8),
			Size = NumberSequence.new(0.5, 1.4), Transparency = NumberSequence.new(0.45, 1), SpreadAngle = Vector2.new(35, 35), Acceleration = Vector3.new(0, -6, 0),
		})
	end
	local mist = part({
		Name = "Bruma", Size = Vector3.new(22, 0.4, 22), CFrame = CFrame.new(center.X, water + 0.6, center.Z), Transparency = 1,
		CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Parent = m,
	})
	particles(mist, {
		Name = "Bruma", Rate = 3, Speed = NumberRange.new(0.3, 0.9), Lifetime = NumberRange.new(3.5, 5.5), Size = NumberSequence.new(3, 6.5),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.86), NumberSequenceKeypoint.new(1, 1) }),
		SpreadAngle = Vector2.new(20, 20), LightEmission = 0, LightInfluence = 1, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-10, 10),
	})
	m.PrimaryPart = holder
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:AddTag("Fountain")
	m.Parent = folder
end

-- ───────────────────────── La plaza (lobby principal) ─────────────────────────

-- farolas fuera de las diagonales (allí están los portales), a 66,5 del centro
local PLAZA_LAMPS = { 15, 75, 105, 165, 195, 255, 285, 345 }
local function lampAt(deg: number): Vector3
	local a = math.rad(deg)
	return Vector3.new(math.cos(a) * 66.5, FLOOR, math.sin(a) * 66.5)
end
local ringTrees: { { at: Vector3, size: number } } = {} -- los del anillo de la plaza (en Navidad llevan bolas)

-- Sonido de ambiente en `at` (lo pone cada cliente, Ambient: AudioPlayer + AudioEmitter): se oye hasta `radius`.
local function ambience(at: Vector3, sound: number, volume: number, radius: number)
	local p = part({ Name = "Ambiente", Size = Vector3.one, Position = at, Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	p:SetAttribute("Sound", sound)
	p:SetAttribute("Volume", volume)
	p:SetAttribute("Radius", radius)
	p:AddTag("Ambience")
end

-- Punto del que sale confeti cuando la plaza celebra (Ambient: al cantar alguien en el lobby principal).
local function confetti(at: Vector3)
	part({ Name = "Confeti", Size = Vector3.one, Position = at, Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }):AddTag("Confetti")
end

-- Texto en la cara `face` de `p` sin TextScaled de cartel: para medallones, placas y marcadores.
local function plate(p: BasePart, face: Enum.NormalId, text: string, color: Color3, font: Font?, pps: number?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence = face, 0.6
	gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, pps or 40
	local label = Instance.new("TextLabel")
	label.Name = "Texto"
	label.AnchorPoint, label.Position, label.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.9, 0.8)
	label.BackgroundTransparency, label.TextScaled = 1, true
	label.Text, label.FontFace, label.TextColor3 = text, font or NUMBER, color
	label.Parent = gui
	gui.Parent = p
	return label
end

local function plaza()
	-- el suelo llega mucho más allá de las colinas del borde: desde la cima o la noria no se ve dónde acaba
	terrain:FillBlock(CFrame.new(0, -6, 0), Vector3.new(3200, 8, 3200), M.Grass)
	dirtCircle(Vector3.zero, 74)

	-- losas claras con borde de ladrillo y un anillo de adorno
	cyl(Vector3.zero, 146, 0.9, BRICK, M.Brick)
	cyl(Vector3.zero, 140, FLOOR, STONE, M.Pavement)
	cyl(Vector3.new(0, FLOOR, 0), 62, 0.1, Color3.fromHex("#D7B98F"), M.Pavement)
	cyl(Vector3.new(0, FLOOR, 0), 57, 0.16, STONE, M.Pavement) -- alturas distintas: sin parpadeo entre caras

	-- Estanque con nenúfares y su fuente; en medio, la torre de la pantalla gigante
	cyl(Vector3.new(0, FLOOR, 0), 31, 0.8, Color3.fromHex("#2E6F7A"), M.Slate)
	-- el agua se mete en el fondo: ninguna cara coincide con otra (se vería parpadear a través del cristal)
	cyl(Vector3.new(0, FLOOR + 0.5, 0), 31, 0.45, Color3.fromHex("#5DB8CF"), M.Glass, { Transparency = 0.25, Reflectance = 0.2 })
	for k = 1, 20 do
		local a = k / 20 * 2 * math.pi
		part({ Size = Vector3.new(5.4, 1.4, 1.6), CFrame = CFrame.new(0, FLOOR + 0.7, 0) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 16.3), Color = STONE_DARK, Material = M.Slate })
	end
	for k = 1, 7 do
		local a, r = k / 7 * 2 * math.pi + rng:NextNumber(-0.3, 0.3), rng:NextNumber(7.5, 12.5)
		local at = Vector3.new(math.cos(a) * r, FLOOR + 0.95, math.sin(a) * r)
		cyl(at, rng:NextNumber(2, 2.8), 0.08, Color3.fromHex("#4F9A3A"), M.Grass)
		if k % 2 == 0 then
			sphere(at + Vector3.new(0, 0.3, 0), 0.6, Color3.fromHex("#FF9EC0"))
		end
	end
	fountain(Vector3.zero, FLOOR + 0.95)
	ambience(Vector3.new(0, FLOOR + 2, 0), 9120557629, 0.45, 55)
	-- mosaico alrededor del estanque: anillo de latón, ocho rayos de losas de color y, entre los parterres, ocho
	-- medallones con números de bola (el número mira hacia fuera: se lee llegando a la fuente)
	cyl(Vector3.new(0, FLOOR, 0), 36.4, 0.22, BRASS, M.Metal)
	for k = 0, 7 do
		local dir = Vector3.new(math.cos(k * math.pi / 4), 0, math.sin(k * math.pi / 4))
		local color = if k % 2 == 0 then Color3.fromHex("#E0B04A") else Color3.fromHex("#C97B55")
		local y = Vector3.new(0, FLOOR + 0.1, 0)
		bar(dir * 18 + y, dir * 24 + y, 3.2, 0.2, color, M.Pavement)
		bar(dir * 24 + y, dir * 30 + y, 1.6, 0.2, color, M.Pavement)
	end
	for k, n in { 7, 13, 22, 33, 45, 51, 66, 75 } do
		local a = (k - 0.5) / 8 * 2 * math.pi
		local at = Vector3.new(math.cos(a) * 20.5, FLOOR, math.sin(a) * 20.5)
		local turn = CFrame.Angles(0, -a, 0) * UPRIGHT -- la cara de arriba (Right) con su «arriba» hacia la fuente
		part({
			Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.24, 2.8, 2.8), CFrame = CFrame.new(at + Vector3.new(0, 0.12, 0)) * turn,
			Color = BALLS[k % #BALLS + 1], Material = M.SmoothPlastic, CanCollide = false,
		})
		local center = part({
			Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.06, 1.9, 1.9), CFrame = CFrame.new(at + Vector3.new(0, 0.27, 0)) * turn,
			Color = CREAM, Material = M.SmoothPlastic, CanCollide = false,
		})
		plate(center, Enum.NormalId.Right, tostring(n), NIGHT).Size = UDim2.fromScale(0.62, 0.5)
	end
	-- la pantalla a 30 de alto: se ve entera desde donde aparecen los jugadores sin mirar hacia arriba. Encima, el
	-- logo en una corona que gira despacio (dos caras): se ve desde cualquier sitio, también desde donde se aparece
	-- (el cartel grande del norte queda detrás de la pantalla)
	local top = tower(Vector3.zero, "principal", GOLD, CREAM, M.Marble, 30)
	local crown = Instance.new("Model")
	crown.Name = "CoronaLogo"
	local pivot = part({ Name = "Eje", Size = Vector3.one, CFrame = CFrame.new(0, top, 0), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Parent = crown })
	cyl(Vector3.new(0, top, 0), 3.4, 1.2, GOLD, M.Metal, { Parent = crown })
	local mid = Vector3.new(0, top + 5.2, 0)
	for _, s in { -1, 1 } do
		local face = mid + Vector3.new(0, 0, s * 0.3)
		local logo = part({ Name = "Logo", Size = Vector3.new(24, 7.6, 0.4), CFrame = CFrame.lookAt(face, face + Vector3.new(0, 0, s)), Color = NIGHT, Parent = crown })
		logo:SetAttribute("Scale", 0.62)
		logo:AddTag("LogoSign")
	end
	for _, y in { -4.1, 4.1 } do
		part({ Size = Vector3.new(25.2, 0.6, 1.4), Position = mid + Vector3.new(0, y, 0), Color = GOLD, Material = M.Metal, Parent = crown })
	end
	for _, x in { -12.3, 12.3 } do
		part({ Size = Vector3.new(0.6, 8.8, 1.4), Position = mid + Vector3.new(x, 0, 0), Color = GOLD, Material = M.Metal, Parent = crown })
		sphere(mid + Vector3.new(x, 4.9, 0), 1.3, GOLD, M.Metal, { Parent = crown })
	end
	for x = -10.5, 10.5, 3 do
		for _, s in { -1, 1 } do
			bulb(mid + Vector3.new(x, 4.1, s * 0.85), 0.55, { Parent = crown })
		end
	end
	crown.PrimaryPart = pivot
	crown.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	crown:SetAttribute("Axis", Vector3.yAxis)
	crown:SetAttribute("Speed", 0.15)
	crown:AddTag("Spin")
	crown.Parent = folder
	confetti(mid + Vector3.new(0, 7, 0))

	-- Mesas, parterres, farolas con guirnaldas y árboles alrededor
	local modeColors = {}
	for i = 2, #Bingo.LOBBIES do
		table.insert(modeColors, Color3.fromHex(Bingo.LOBBIES[i].color))
	end
	tables(Vector3.new(0, FLOOR, 0), 42, 8, modeColors)
	for i = 1, 8 do
		local a = (i - 0.5) / 8 * math.pi * 2
		flowerBed(Vector3.new(math.cos(a) * 26, FLOOR, math.sin(a) * 26), 6)
	end
	-- las guirnaldas, en los huecos de los puntos cardinales menos al sur (90°), donde se aparece: ahí quedaría entre
	-- la cámara y el jugador. En Navidad, rojas, verdes, doradas y blancas.
	for i, deg in PLAZA_LAMPS do
		lamp(lampAt(deg), true)
		if i % 2 == 1 then
			confetti(lampAt(deg) + Vector3.new(0, 13, 0))
		end
	end
	for _, pair in { { 165, 195 }, { 255, 285 }, { 345, 375 } } do
		bunting(lampAt(pair[1]) + Vector3.new(0, 9.3, 0), lampAt(pair[2]) + Vector3.new(0, 9.3, 0), 1.6, if XMAS then XMAS_FLAGS else nil)
	end
	-- ni en los puntos cardinales (los paseos; al norte, además, el cartel con el bombo) ni en las diagonales (los
	-- rincones de la plaza: trono, podio, cartón gigante y piscina de bolas)
	for _, deg in { 20, 70, 110, 160, 200, 250, 290, 340 } do
		local a = math.rad(deg)
		local at, size = Vector3.new(math.cos(a) * 82, 0, math.sin(a) * 82), rng:NextNumber(1.1, 1.4)
		tree(at, size, leafColor())
		table.insert(ringTrees, { at = at, size = size })
	end

	-- Cartel al norte, mirando a la plaza: el logo animado lo pone cada cliente (etiqueta LogoSign); alrededor,
	-- bombillas cálidas, y delante el bombo del lobby principal
	local board = part({ Size = Vector3.new(64, 20, 1.2), CFrame = CFrame.lookAt(Vector3.new(0, 34, -86), Vector3.new(0, 34, 0)), Color = NIGHT })
	board:SetAttribute("Scale", 1.65)
	board:AddTag("LogoSign")
	part({ Size = Vector3.new(66, 22, 0.8), CFrame = board.CFrame * CFrame.new(0, 0, 0.4), Color = BRASS, Material = M.Metal })
	for _, x in { -24, 24 } do
		part({ Size = Vector3.new(2, 24, 2), CFrame = board.CFrame * CFrame.new(x, -22, 0.4), Color = WOOD, Material = M.Wood })
	end
	local function edge(x: number, y: number)
		bulb((board.CFrame * CFrame.new(x, y, -0.5)).Position, 0.9)
	end
	for x = -31.5, 31.5, 3.5 do
		edge(x, 10.4)
	end
	for y = 7, -7, -3.5 do
		edge(32.4, y)
	end
	for x = 31.5, -31.5, -3.5 do
		edge(x, -10.4)
	end
	for y = -7, 7, 3.5 do
		edge(-32.4, y)
	end
	tumbler(Vector3.new(16, 0, -76), Vector3.new(0, 0, 1), 1.4, "principal", GOLD)

	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored, spawn.CanCollide, spawn.Transparency = true, false, 1
	spawn.Size, spawn.Position = Vector3.new(12, 0.4, 12), Vector3.new(0, FLOOR + 0.2, 58)
	spawn.Neutral, spawn.Duration = true, 0
	spawn.Parent = folder
	-- detrás del anillo de mesas, con la pantalla de frente
	spawns.principal = CFrame.lookAt(Vector3.new(0, FLOOR + 3.5, 56), Vector3.new(0, FLOOR + 3.5, 0))

	-- Un portal por modo abierto en las diagonales, con dos bolas gigantes: lleva al mapa de ese modo.
	-- shortcut: delante de los rincones de las diagonales; si se abren los lobbies de modo, moverlos (p. ej. a r = 50)
	local dirs = { Vector3.new(-1, 0, -1).Unit, Vector3.new(1, 0, -1).Unit, Vector3.new(-1, 0, 1).Unit, Vector3.new(1, 0, 1).Unit }
	for i = 2, #Bingo.LOBBIES do
		local info = Bingo.LOBBIES[i]
		if not info.open then
			continue
		end
		local dir = dirs[(i - 2) % #dirs + 1]
		local side = Vector3.new(-dir.Z, 0, dir.X)
		local color = Color3.fromHex(info.color)
		local gate = dir * 60 + Vector3.new(0, FLOOR, 0)
		portal(CFrame.lookAt(gate, Vector3.new(0, FLOOR, 0)), color, Bingo.MODES[info.mode].name, info.key)
		for _, s in { -1, 1 } do
			giantBall(gate + side * s * 13, rng:NextInteger(1, Bingo.MODES[info.mode].balls), color, -dir)
		end
	end
end

-- ───────────────────────── Lo común de los mapas de modo ─────────────────────────

type Style = {
	floor: Color3, border: Color3, ring: Color3, column: Color3, columnMaterial: Enum.Material?, screenY: number?,
	accents: { Color3 }, flowers: { Color3 }?, beds: boolean?, lamps: boolean?,
}

-- Suelo de losas con su anillo, la torre con la pantalla, dos anillos de mesas (20 mesas, 60 asientos), parterres,
-- farolas a 82 y, al sur, la llegada: el portal de vuelta detrás, el bombo y la bola gigante con el número más
-- alto del modo a los lados. Devuelve la altura de la tapa de la torre, para el remate de cada mapa.
local function mapBase(info: any, c: Vector3, style: Style): number
	local color = Color3.fromHex(info.color)
	local floorAt = c + Vector3.new(0, FLOOR, 0)
	cyl(c, 182, 0.9, style.border, M.Brick)
	cyl(c, 176, FLOOR, style.floor, M.Pavement)
	cyl(floorAt, 90, 0.1, style.ring, M.Pavement) -- el anillo de adorno pasa entre los dos anillos de mesas
	cyl(floorAt, 85, 0.16, style.floor, M.Pavement)
	local top = tower(c, info.key, color, style.column, style.columnMaterial or M.Marble, style.screenY or 26)
	tables(floorAt, 32, 8, style.accents)
	tables(floorAt, 56, 12, style.accents)
	if style.beds ~= false then
		for k = 0, 3 do
			local a = math.rad(45 + k * 90)
			flowerBed(floorAt + Vector3.new(math.cos(a) * 20, 0, math.sin(a) * 20), 6, style.flowers)
		end
	end
	if style.lamps ~= false then
		for k = 0, 7 do
			local a = math.rad(22.5 + k * 45)
			lamp(floorAt + Vector3.new(math.cos(a) * 82, 0, math.sin(a) * 82), k % 2 == 0)
		end
	end
	spawns[info.key] = CFrame.lookAt(c + Vector3.new(0, FLOOR + 3.5, 70), c + Vector3.new(0, FLOOR + 3.5, 0))
	portal(CFrame.lookAt(c + Vector3.new(0, FLOOR, 84), floorAt), GOLD, "PLAZA PRINCIPAL", "principal")
	tumbler(c + Vector3.new(30, FLOOR, 68), Vector3.new(-1, 0, 0), 1, info.key, color)
	giantBall(c + Vector3.new(-30, FLOOR, 68), Bingo.MODES[info.mode].balls, color, Vector3.xAxis)
	return top
end

-- Guirnaldas de farola a farola (las de mapBase, a 82) menos la del sur: quedaría entre la cámara y el jugador al
-- aparecer. `hang(k, a, b)` cuelga la que toque.
local function garlands(c: Vector3, hang: (number, Vector3, Vector3) -> ())
	for k = 0, 7 do
		if k ~= 1 then -- de 67,5° a 112,5°: el sur
			local a, b = math.rad(22.5 + k * 45), math.rad(22.5 + (k + 1) * 45)
			local y = FLOOR + 9.3
			hang(k, c + Vector3.new(math.cos(a) * 82, y, math.sin(a) * 82), c + Vector3.new(math.cos(b) * 82, y, math.sin(b) * 82))
		end
	end
end

-- ───────────────────────── FERIA AMERICANA ─────────────────────────

-- Noria montable: patas en A, eje, la rueda (Model con la etiqueta Spin: gira con la hora del servidor) y las
-- cabinas (Models con la etiqueta RideCar: Ambient las cuelga del borde, siempre derechas, ver Rides.luau).
-- Delante de la cabina de abajo, el andén con el botón para subir; para bajar, se salta. `look` = hacia dónde
-- mira la rueda; R = radio; `cabins` cabinas de dos asientos.
local WHEEL_SPEED = 0.07 -- rad/s: una vuelta en minuto y medio
local function ferrisWheel(g: Vector3, look: Vector3, accent: Color3, R: number, cabins: number, name: string)
	local N, DECK, DROP, RIM = cabins * 2, 3.2, 6.3, 3.2 -- DROP: del cuelgue al suelo de la cabina; aros a ±RIM
	local hub = g + Vector3.new(0, R + DROP + DECK, 0)
	local normal = (Vector3.new(look.X, hub.Y, look.Z) - hub).Unit
	local f = CFrame.lookAt(hub, hub + normal) -- la rueda queda en el plano de RightVector y UpVector
	local right, up = f.RightVector, f.UpVector
	-- patas en A delante y detrás (fuera de los aros: las cabinas pasan entre ellas), travesaños y el eje fijo
	local spread = R * 0.56
	for _, s in { -1, 1 } do
		for _, x in { -1, 1 } do
			bar(g + right * (x * spread) + normal * (s * (RIM + 3.6)), hub + normal * (s * (RIM + 1.2)), 1.4, 1.4, CREAM, M.Metal)
		end
		local y = Vector3.new(0, R * 0.53, 0)
		bar(g + y - right * spread * 0.6 + normal * (s * (RIM + 2.6)), g + y + right * spread * 0.6 + normal * (s * (RIM + 2.6)), 0.8, 0.8, CREAM, M.Metal)
	end
	part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(2 * RIM + 4, 1.8, 1.8), CFrame = f * CFrame.Angles(0, math.rad(90), 0), Color = METAL, Material = M.Metal })

	local m = Instance.new("Model")
	m.Name = name
	local pivot = part({ Name = "Eje", Size = Vector3.one, CFrame = f, Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Parent = m })
	part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(2 * RIM, 5.4, 5.4), CFrame = f * CFrame.Angles(0, math.rad(90), 0), Color = accent, Material = M.Metal, CanCollide = false, Parent = m })
	local function rim(k: number, z: number): Vector3
		local a = k / N * 2 * math.pi
		return hub + (right * math.cos(a) + up * math.sin(a)) * R + normal * z
	end
	for _, z in { -RIM, RIM } do
		for k = 0, N - 1 do
			bar(rim(k, z), rim(k + 1, z), 0.9, 0.9, CREAM, M.Metal, { Parent = m, CanCollide = false }, normal)
		end
		for k = 0, N - 1, 2 do
			bar(hub + normal * z, rim(k, z), 0.45, 0.45, CREAM, M.Metal, { Parent = m, CanCollide = false }, normal)
		end
	end
	for k = 0, N - 1, 2 do
		bar(rim(k, -RIM), rim(k, RIM), 0.5, 0.5, CREAM, M.Metal, { Parent = m, CanCollide = false }, up)
	end
	for k = 0, N - 1 do
		bulb(rim(k + 0.5, RIM + 0.6), 0.6, { Parent = m })
	end
	m.PrimaryPart = pivot
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:SetAttribute("Axis", Vector3.zAxis) -- en el espacio del eje: su Z es la normal de la rueda
	m:SetAttribute("Speed", WHEEL_SPEED)
	m:SetAttribute("Clock", "server") -- gira con la hora del servidor, a la par que las cabinas
	m:AddTag("Spin")
	m.Parent = folder

	-- el andén, delante de la cabina de abajo (detrás de ella pasan las cabinas), con escalones y barandillas
	local low = hub - up * R
	local pf = CFrame.lookAt(Vector3.new(low.X, g.Y, low.Z), Vector3.new(low.X, g.Y, low.Z) + normal) -- -Z: hacia fuera
	piece(pf, Vector3.new(12, DECK, 9), CFrame.new(0, DECK / 2, -7.2), WOOD_LIGHT, M.WoodPlanks)
	for k = 1, 3 do
		piece(pf, Vector3.new(6, DECK * k / 4, 1.2), CFrame.new(0, DECK * k / 8, -(11.7 + (4 - k) * 1.2)), WOOD_LIGHT, M.WoodPlanks)
	end
	for _, x in { -5.8, 5.8 } do
		piece(pf, Vector3.new(0.3, 2.6, 9), CFrame.new(x, DECK + 1.3, -7.2), accent, M.Metal, { Transparency = 0.15 })
	end
	local exit = pf * CFrame.new(0, DECK + 3, -8) -- de pie en el andén, de espaldas a la rueda
	rideStop(pf * CFrame.new(-4.3, DECK, -10.2), name, 1, "Subir", "Noria")

	-- cabinas de dos asientos: cuelgue, techo, postes, paredes bajas, banco y suelo (el frente, -Z, mira a `look`)
	local CABINS = { RED, GOLD, accent, Color3.fromHex("#8BD346"), Color3.fromHex("#FF8A3D"), Color3.fromHex("#9B6BFF") }
	for k = 0, cabins - 1 do
		local a = k / cabins * 2 * math.pi
		local base = CFrame.fromMatrix(hub + (right * math.cos(a) + up * math.sin(a)) * R, right, up)
		local color = CABINS[k % #CABINS + 1]
		local car = Instance.new("Model")
		car.Name = "Cabina"
		local props = function(): { [string]: any }
			return { Parent = car, CanCollide = false }
		end
		piece(base, Vector3.new(0.35, 1.6, 0.35), CFrame.new(0, -0.8, 0), METAL, M.Metal, props())
		piece(base, Vector3.new(6.2, 0.5, 4.8), CFrame.new(0, -1.85, 0), color, M.SmoothPlastic, props())
		piece(base, Vector3.new(4.4, 0.35, 3.2), CFrame.new(0, -1.45, 0), CREAM, M.SmoothPlastic, props())
		for _, x in { -2.85, 2.85 } do
			for _, z in { -2.15, 2.15 } do
				piece(base, Vector3.new(0.3, 4.4, 0.3), CFrame.new(x, -4.3, z), CREAM, M.Metal, props())
			end
		end
		piece(base, Vector3.new(6, 0.4, 4.6), CFrame.new(0, -6.5, 0), CREAM, M.WoodPlanks, props())
		piece(base, Vector3.new(6, 2, 0.25), CFrame.new(0, -5.3, 2.2), color, M.SmoothPlastic, props())
		for _, x in { -2.9, 2.9 } do
			piece(base, Vector3.new(0.25, 2, 4.4), CFrame.new(x, -5.3, 0), color, M.SmoothPlastic, props())
		end
		piece(base, Vector3.new(6, 1, 0.25), CFrame.new(0, -5.8, -2.2), color, M.SmoothPlastic, props())
		piece(base, Vector3.new(5.2, 0.5, 1.5), CFrame.new(0, -5.65, 1.3), color:Lerp(CREAM, 0.45), M.Fabric, props())
		piece(base, Vector3.new(5.2, 1.6, 0.3), CFrame.new(0, -4.7, 2.0), color:Lerp(CREAM, 0.45), M.Fabric, props())
		for _, x in { -1.3, 1.3 } do
			rideSeat(base * CFrame.new(x, -5.3, 1.1), car)
		end
		car:SetAttribute("Kind", "wheel")
		car:SetAttribute("Hub", hub)
		car:SetAttribute("Right", right)
		car:SetAttribute("Up", up)
		car:SetAttribute("Radius", R)
		car:SetAttribute("Speed", WHEEL_SPEED)
		car:SetAttribute("Angle", a)
		car:SetAttribute("Base", base)
		car:SetAttribute("Exit1", exit)
		car:SetAttribute("Ride", name)
		car.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		car:AddTag("RideCar")
		car.Parent = folder
	end
end

-- Tiovivo: plataforma con caballitos en sus barras, columna central y techo de rayas con bombillas; todo gira
-- (etiqueta Spin). La base de piedra no se mueve. El del parque (`rideable`) es más grande, con dos coronas de
-- caballitos con su asiento: gira con la hora del servidor, así quien va montado va en el mismo caballito en todas
-- las pantallas, y alrededor tiene cuatro postes con el botón para montar (Attractions.server.luau).
local function carousel(g: Vector3, accent: Color3, rideable: boolean?)
	local S = if rideable then 1.45 else 1 -- tamaño de la estructura (los caballitos van a la altura de siempre)
	local HS = if rideable then 1.3 else 1 -- tamaño de los caballitos
	local R, ROOF = 14 * S, 12.8 * S -- radio de la plataforma y altura del techo sobre ella
	cyl(g, (R + 1.5) * 2, 1, STONE_DARK, M.Concrete)
	local m = Instance.new("Model")
	m.Name = "Tiovivo"
	local base = g + Vector3.new(0, 1, 0)
	local pivot = part({ Name = "Eje", Size = Vector3.one, CFrame = CFrame.new(base), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Parent = m })
	cyl(base, R * 2, 0.8, WOOD_LIGHT, M.WoodPlanks, { Parent = m })
	cyl(base + Vector3.new(0, 0.8, 0), 4 * S, ROOF - 0.8, CREAM, M.Marble, { Parent = m })
	cyl(base + Vector3.new(0, ROOF - 4.4 * S, 0), 4.6 * S, 2.2 * S, GOLD, M.Metal, { Parent = m })
	cyl(base + Vector3.new(0, ROOF, 0), (R + 1) * 2, 0.7, accent, M.Fabric, { Parent = m })
	for k = 0, 4 do
		cyl(base + Vector3.new(0, ROOF + 0.7 + k * 0.85 * S, 0), (28 - k * 5.4) * S, 0.85 * S, if k % 2 == 0 then RED else CREAM, M.Fabric, { Parent = m })
	end
	sphere(base + Vector3.new(0, ROOF + 0.7 + 4.9 * S, 0), 1.6 * S, GOLD, M.Metal, { Parent = m })
	local rimCount = math.round(12 * S) * 2
	for k = 1, rimCount do
		local a = k / rimCount * 2 * math.pi
		local rim = base + Vector3.new(math.cos(a) * (R + 0.6), ROOF - 0.5, math.sin(a) * (R + 0.6))
		if k % 2 == 0 then
			sphere(rim, 1, CREAM, M.Fabric, { Parent = m, CanCollide = false })
		else
			bulb(rim, 0.7, { Parent = m })
		end
	end
	local COATS = { CREAM, Color3.fromHex("#F6C3D5"), Color3.fromHex("#BFE3F7"), Color3.fromHex("#FFE3A3") }
	-- coronas de caballitos {radio, cuántos}: la de dentro, desplazada medio hueco
	local rings = if rideable then { { 15.5, 12 }, { 9.5, 8 } } else { { 10, 10 } }
	local n = 0
	for r, ring in rings do
		for k = 1, ring[2] do
			n += 1
			local a = (k + (r - 1) * 0.5) / ring[2] * 2 * math.pi
			local at = base + Vector3.new(math.cos(a) * ring[1], 0.8, math.sin(a) * ring[1])
			local ahead = Vector3.new(-math.sin(a), 0, math.cos(a)) -- hacia donde avanza al girar
			cyl(at + ahead * (0.9 * HS), 0.35, ROOF - 0.8, BRASS, M.Metal, { Parent = m }) -- la barra, delante de la silla
			local f = CFrame.lookAt(at, at + ahead) + Vector3.new(0, if n % 2 == 0 then 3.4 else 4.2, 0)
			local coat = COATS[n % #COATS + 1]
			piece(f, Vector3.new(1.3, 1.5, 3.4) * HS, CFrame.new(), coat, nil, { Parent = m })
			piece(f, Vector3.new(1, 2.2, 1.1) * HS, CFrame.new(0, 1.2 * HS, -1.7 * HS) * CFrame.Angles(math.rad(-25), 0, 0), coat, nil, { Parent = m })
			piece(f, Vector3.new(1.4, 0.35, 1.3) * HS, CFrame.new(0, 0.85 * HS, 0.1 * HS), RED, M.Fabric, { Parent = m })
			for _, z in { -1.2, 1.2 } do
				piece(f, Vector3.new(1, 1.7, 0.35) * HS, CFrame.new(0, -1.4 * HS, z * HS) * CFrame.Angles(math.rad(z * 12), 0, 0), coat, nil, { Parent = m })
			end
			if rideable then
				rideSeat(f * CFrame.new(0, 1.025 * HS + 0.1, 0.1 * HS), m) -- sobre la silla
			end
		end
	end
	m.PrimaryPart = pivot
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:SetAttribute("Axis", Vector3.yAxis)
	m:SetAttribute("Speed", -0.35) -- negativo: avanza hacia donde miran los caballitos
	m:AddTag("Spin")
	if rideable then
		m:SetAttribute("Clock", "server")
		m:SetAttribute("ExitRadius", R + 4) -- al bajar, al suelo de fuera de la base (Attractions.client.luau)
		m:AddTag("Carousel")
		for k = 0, 3 do
			local a = math.rad(45 + k * 90)
			local at = g + Vector3.new(math.cos(a), 0, math.sin(a)) * (R + 6)
			local f = CFrame.lookAt(at, Vector3.new(g.X, at.Y, g.Z))
			piece(f, Vector3.new(0.5, 4, 0.5), CFrame.new(0, 2, 0), BRASS, M.Metal)
			local box = piece(f, Vector3.new(1.8, 1.3, 1.1), CFrame.new(0, 4.6, 0), RED)
			prompt(box, "Montar", "Tiovivo", 12)
			box:AddTag("CarouselStop")
		end
	end
	m.Parent = folder
end

-- Puesto de palomitas: carrito rojo con rayas, vitrina llena, toldo de rayas, su letrero y unos globos.
local function popcorn(at: Vector3, look: Vector3)
	local f = CFrame.lookAt(at, Vector3.new(look.X, at.Y, look.Z))
	for _, x in { -2.75, 2.75 } do
		piece(f, Vector3.new(0.45, 1.8, 1.8), CFrame.new(x, 0.9, 0), METAL, M.Metal, { Shape = Enum.PartType.Cylinder })
	end
	piece(f, Vector3.new(5, 2.8, 3), CFrame.new(0, 2.3, 0), RED)
	for _, x in { -1.6, 0, 1.6 } do
		piece(f, Vector3.new(0.5, 2.8, 0.1), CFrame.new(x, 2.3, -1.53), CREAM)
	end
	piece(f, Vector3.new(5.4, 0.3, 3.4), CFrame.new(0, 3.85, 0), CREAM)
	piece(f, Vector3.new(3.4, 2.4, 2.4), CFrame.new(0, 5.2, 0), Color3.fromHex("#EAF6FF"), M.Glass, { Transparency = 0.55 })
	for k = 1, 14 do
		local spot = f * CFrame.new(rng:NextNumber(-1.3, 1.3), rng:NextNumber(4.35, 5.4), rng:NextNumber(-0.85, 0.85))
		sphere(spot.Position, rng:NextNumber(0.5, 0.75), if k % 3 == 0 then Color3.fromHex("#FFE08A") else Color3.fromHex("#FFF6DA"))
	end
	for _, x in { -2.5, 2.5 } do
		for _, z in { -1.5, 1.5 } do
			piece(f, Vector3.new(0.25, 4.6, 0.25), CFrame.new(x, 6.3, z), CREAM, M.Metal)
		end
	end
	for k = 0, 5 do
		piece(f, Vector3.new(1, 0.35, 4), CFrame.new(-2.5 + k, 8.75, 0), if k % 2 == 0 then RED else CREAM, M.Fabric)
	end
	local board = piece(f, Vector3.new(5.4, 1.3, 0.3), CFrame.new(0, 9.7, 0), CREAM)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		sign(board, face, "PALOMITAS", RED, Color3.fromHex("#7A1E1E"))
	end
	board.Name = "Palomitas"
	balloons((f * CFrame.new(4.8, 0, 0)).Position, GOLD) -- atados al lado del carrito, lejos del toldo
end

local function feria(info: any, c: Vector3)
	local color = Color3.fromHex(info.color)
	mapGround(c, M.Grass)
	dirtCircle(c, 92)
	local top = mapBase(info, c, {
		floor = Color3.fromHex("#EEE2CB"), border = BRICK, ring = Color3.fromHex("#F4B9B1"), column = CREAM,
		accents = { RED, color, GOLD }, flowers = { RED, GOLD, Color3.fromHex("#FFFFFF"), color },
	})
	-- remate de la torre: una carpa de rayas rojas y blancas con una estrella dorada
	for k = 0, 4 do
		cyl(c + Vector3.new(0, top + k * 0.9, 0), 11 - k * 2.1, 0.9, if k % 2 == 0 then RED else CREAM, M.Fabric)
	end
	sphere(c + Vector3.new(0, top + 5.3, 0), 2.6, GOLD, M.Metal)
	ferrisWheel(c + Vector3.new(-100, 0, -105), c, color, 34, 12, "Noria de la feria")
	dirtCircle(c + Vector3.new(108, 0, -36), 18) -- que la hierba alta no tape la base del tiovivo
	carousel(c + Vector3.new(108, 0, -36), color)
	for _, spot in { Vector3.new(-72, 0, -22), Vector3.new(72, 0, -22), Vector3.new(-50, 0, 54) } do
		popcorn(c + spot + Vector3.new(0, FLOOR, 0), c)
	end
	garlands(c, function(k, a, b)
		if k % 2 == 0 then
			lights(a, b, 1.4)
		else
			bunting(a, b, 1.6)
		end
	end)
	grove(c, 30, 105, 215, { { Vector3.new(-100, 0, -105), 34 }, { Vector3.new(108, 0, -36), 24 }, { Vector3.new(0, 0, 100), 18 } }, function(at)
		tree(at, rng:NextNumber(1.1, 1.6), leafColor())
	end)
end

-- ───────────────────────── PASEO MARÍTIMO ─────────────────────────

-- Remate del Paseo: la torre del reloj, con cuatro esferas (marcan las cuatro y veinte, como la luz de la tarde)
-- y tejado de pizarra en escalones.
local function clockTop(c: Vector3, top: number)
	local center = c + Vector3.new(0, top + 4.4, 0)
	part({ Size = Vector3.new(8.4, 8.8, 8.4), Position = center, Color = Color3.fromHex("#EFE4CF"), Material = M.Limestone })
	for i = 0, 3 do
		local a = i * math.pi / 2
		local n = Vector3.new(math.sin(a), 0, math.cos(a))
		local right = Vector3.yAxis:Cross(n)
		local dial = center + n * 4.2
		local disc = CFrame.lookAt(dial, dial + n) * CFrame.Angles(0, math.rad(90), 0)
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 6.8, 6.8), CFrame = disc, Color = METAL, Material = M.Metal })
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 6.1, 6.1), CFrame = disc + n * 0.08, Color = CREAM })
		for _, hand in { { 130, 1.9, 0.42 }, { 120, 2.7, 0.3 } } do
			local phi = math.rad(hand[1])
			local d = Vector3.yAxis * math.cos(phi) + right * math.sin(phi)
			local p = dial + n * 0.3 + d * (hand[2] / 2)
			part({ Size = Vector3.new(hand[3], hand[2], 0.12), CFrame = CFrame.lookAt(p, p + n, d), Color = NIGHT })
		end
		sphere(dial + n * 0.32, 0.55, NIGHT)
	end
	local SLATE = Color3.fromHex("#4A5470")
	part({ Size = Vector3.new(9.6, 0.8, 9.6), Position = c + Vector3.new(0, top + 9.2, 0), Color = METAL, Material = M.Slate })
	for k, s in { 7.2, 5, 2.8 } do
		part({ Size = Vector3.new(s, 1.6, s), Position = c + Vector3.new(0, top + 9.6 + (k - 0.5) * 1.6, 0), Color = SLATE, Material = M.Slate })
	end
	cyl(c + Vector3.new(0, top + 14.4, 0), 0.4, 3, BRASS, M.Metal)
	sphere(c + Vector3.new(0, top + 17.8, 0), 0.9, GOLD, M.Metal)
end

-- Cabina de teléfono roja con cristales cuadriculados, rótulo TELÉFONO y tejadillo curvo.
local function phoneBox(at: Vector3, facing: Vector3)
	local f = CFrame.lookAt(at, at + facing)
	local GLASS = Color3.fromHex("#3B4A63")
	piece(f, Vector3.new(3.4, 0.4, 3.4), CFrame.new(0, 0.2, 0), PHONE:Lerp(Color3.new(0, 0, 0), 0.3))
	piece(f, Vector3.new(2.9, 6.6, 2.9), CFrame.new(0, 3.7, 0), PHONE)
	for _, turn in { 0, 90, -90 } do
		local face = CFrame.Angles(0, math.rad(turn), 0) * CFrame.new(0, 3.9, -1.47)
		piece(f, Vector3.new(2.1, 4.4, 0.08), face, GLASS, M.Glass)
		for _, y in { -0.75, 0.75 } do
			piece(f, Vector3.new(2.1, 0.16, 0.12), face * CFrame.new(0, y, -0.05), PHONE)
		end
		piece(f, Vector3.new(0.16, 4.4, 0.12), face * CFrame.new(0, 0, -0.05), PHONE)
	end
	local band = piece(f, Vector3.new(3, 0.6, 3), CFrame.new(0, 7.3, 0), NIGHT)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
		sign(band, face, "TELÉFONO", Color3.new(1, 1, 1), NIGHT)
	end
	piece(f, Vector3.new(3.3, 0.4, 3.3), CFrame.new(0, 7.8, 0), PHONE)
	piece(f, Vector3.new(3.1, 1.6, 1.6), CFrame.new(0, 8, 0), PHONE, nil, { Shape = Enum.PartType.Cylinder })
	sphere((f * CFrame.new(0, 8.95, 0)).Position, 0.5, GOLD, M.Metal)
end

-- Autobús rojo de dos pisos, aparcado (delante = `front`).
local function bus(at: Vector3, front: Vector3)
	local f = CFrame.lookAt(at, at + front)
	local GLASS = Color3.fromHex("#2C3A52")
	piece(f, Vector3.new(5.2, 4.8, 22), CFrame.new(0, 4, 0), PHONE)
	piece(f, Vector3.new(5.3, 0.5, 22.1), CFrame.new(0, 6.6, 0), CREAM)
	piece(f, Vector3.new(5.2, 4.3, 21.6), CFrame.new(0, 9, 0.2), PHONE)
	piece(f, Vector3.new(5, 0.4, 21.2), CFrame.new(0, 11.35, 0.2), PHONE:Lerp(Color3.new(0, 0, 0), 0.18))
	piece(f, Vector3.new(5.32, 1.9, 17), CFrame.new(0, 4.9, 1.6), GLASS, M.Glass)
	piece(f, Vector3.new(5.32, 2, 19.6), CFrame.new(0, 9.2, 0.4), GLASS, M.Glass)
	for _, z in { -5.2, -1.8, 1.6, 5, 8.4 } do
		piece(f, Vector3.new(5.36, 1.9, 0.4), CFrame.new(0, 4.9, z), PHONE)
		piece(f, Vector3.new(5.36, 2, 0.4), CFrame.new(0, 9.2, z - 0.6), PHONE)
	end
	piece(f, Vector3.new(4.4, 2.2, 0.12), CFrame.new(0, 4.7, -11.02), GLASS, M.Glass)
	piece(f, Vector3.new(4.4, 1.9, 0.12), CFrame.new(0, 9, -10.62), GLASS, M.Glass)
	piece(f, Vector3.new(0.12, 3.6, 2.4), CFrame.new(2.62, 3.4, -8.4), GLASS, M.Glass) -- puerta
	piece(f, Vector3.new(5.3, 0.5, 0.3), CFrame.new(0, 1.85, -11.1), METAL, M.Metal)
	for _, x in { -1.8, 1.8 } do
		sphere((f * CFrame.new(x, 2.7, -11.02)).Position, 0.7, CREAM)
	end
	local board = piece(f, Vector3.new(3.6, 0.8, 0.1), CFrame.new(0, 10.7, -10.66), NIGHT)
	sign(board, Enum.NormalId.Front, "BINGO 90", GOLD, NIGHT)
	for _, z in { -7, 7 } do
		for _, x in { -2.3, 2.3 } do
			piece(f, Vector3.new(0.9, 2.6, 2.6), CFrame.new(x, 1.3, z), Color3.fromHex("#22252C"), nil, { Shape = Enum.PartType.Cylinder })
			piece(f, Vector3.new(0.96, 1.2, 1.2), CFrame.new(x, 1.3, z), Color3.fromHex("#A9AFBA"), M.Metal, { Shape = Enum.PartType.Cylinder })
		end
	end
end

-- Caseta de playa de color pastel con esquinas blancas, puerta y tejado a dos aguas (dos cuñas espalda con espalda).
local function hut(at: Vector3, facing: Vector3, color: Color3)
	local f = CFrame.lookAt(at, at + facing)
	piece(f, Vector3.new(5.4, 0.5, 5.4), CFrame.new(0, 0.25, 0), WOOD_LIGHT, M.WoodPlanks)
	piece(f, Vector3.new(4.6, 5, 4.6), CFrame.new(0, 3, 0), color, M.WoodPlanks)
	piece(f, Vector3.new(1.8, 3.6, 0.12), CFrame.new(0, 2.3, -2.33), CREAM, M.WoodPlanks)
	for _, x in { -2.2, 2.2 } do
		piece(f, Vector3.new(0.3, 5, 0.12), CFrame.new(x, 3, -2.33), CREAM)
	end
	piece(f, Vector3.new(5.4, 1.8, 2.9), CFrame.new(0, 6.4, -1.45), CREAM, nil, nil, "WedgePart")
	piece(f, Vector3.new(5.4, 1.8, 2.9), CFrame.new(0, 6.4, 1.45) * CFrame.Angles(0, math.pi, 0), CREAM, nil, nil, "WedgePart")
end

-- Palmera: tronco curvado en trozos, un penacho de hojas caídas y unos cocos.
local function palm(at: Vector3, height: number)
	local lean = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)).Unit * 0.22
	local prev = at
	for k = 1, 6 do
		local t = k / 6
		local p = at + Vector3.new(0, height * t, 0) + lean * (height * t * t)
		bar(prev, p, 1.15 - t * 0.35, 1.15 - t * 0.35, Color3.fromHex("#A07E58"), M.Wood)
		prev = p
	end
	for k = 1, 7 do
		local a = k / 7 * 2 * math.pi + rng:NextNumber(-0.2, 0.2)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local mid = prev + out * 3 + Vector3.new(0, 0.7, 0)
		bar(prev, mid, 1.6, 0.15, Color3.fromHex("#5E9E3F"), M.Grass, { CanCollide = false })
		bar(mid, prev + out * 6.2 - Vector3.new(0, 1.8, 0), 1.3, 0.15, Color3.fromHex("#6FAE48"), M.Grass, { CanCollide = false })
	end
	for k = 1, 3 do
		sphere(prev + Vector3.new(math.cos(k * 2.1) * 0.7, -0.6, math.sin(k * 2.1) * 0.7), 0.8, Color3.fromHex("#6B4A2B"))
	end
end

-- Velero fondeado que se mece en el agua (etiqueta Bob): casco redondeado, mástil, vela y banderín.
local function sailboat(at: Vector3, heading: Vector3, accent: Color3)
	local f = CFrame.lookAt(at, at + heading)
	local hull = piece(f, Vector3.new(3.4, 2.2, 10), CFrame.new(), Color3.new(1, 1, 1))
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = hull
	local mast = piece(f, Vector3.new(0.3, 10, 0.3), CFrame.new(0, 5.6, 0.8), WOOD_DARK, M.Wood)
	local sail = piece(f, Vector3.new(0.12, 8.4, 4.6), CFrame.new(0, 6, -1.65), CREAM, M.Fabric, nil, "WedgePart")
	local flag = piece(f, Vector3.new(0.08, 0.7, 1.2), CFrame.new(0, 10.4, 1.4), accent, M.Fabric)
	bob({ hull, mast, sail, flag }, 0.3, 0.7)
end

-- Gaviota planeando en círculos (dos alas en V; etiqueta Orbit).
local function gull(center: Vector3, radius: number, speed: number)
	local phase = rng:NextNumber(0, 2 * math.pi)
	for _, s in { -1, 1 } do
		local wing = part({ Size = Vector3.new(1.7, 0.12, 0.7), Position = center, Color = Color3.fromHex("#F7F7F2"), CanCollide = false, CanQuery = false, CastShadow = false })
		wing:SetAttribute("Center", center)
		wing:SetAttribute("Radius", radius)
		wing:SetAttribute("Speed", speed)
		wing:SetAttribute("Phase", phase)
		wing:SetAttribute("Bob", 1.2)
		wing:SetAttribute("Bank", 0.25) -- se inclina hacia el centro del círculo
		wing:SetAttribute("Offset", CFrame.new(s * 0.8, 0, 0) * CFrame.Angles(0, 0, s * 0.3))
		wing:AddTag("Orbit")
	end
end

local function paseo(info: any, c: Vector3)
	local color = Color3.fromHex(info.color)
	local SEA = Color3.fromHex("#6EC6E6")
	mapGround(c, M.Grass, { sea = -124 })
	-- la playa: arena desde la orilla hasta debajo del paseo de tablas (la hierba asomaba entre las tablas)
	terrain:ReplaceMaterial(Region3.new(c + Vector3.new(-360, -12, -124), c + Vector3.new(360, 4, -84)):ExpandToGrid(4), 4, M.Grass, M.Sand)
	dirtCircle(c, 92)
	local top = mapBase(info, c, {
		floor = Color3.fromHex("#F3EADB"), border = Color3.fromHex("#D8CDBA"), ring = Color3.fromHex("#F6C6D7"), column = BRICK, columnMaterial = M.Brick,
		accents = { color:Lerp(CREAM, 0.35), SEA, Color3.fromHex("#FFD447") }, flowers = { color, Color3.fromHex("#FFFFFF"), SEA, Color3.fromHex("#FFD447") },
	})
	clockTop(c, top)

	-- el paseo de tablas junto a la playa: barandilla blanca (con hueco para el muelle), farolas con banderines y
	-- bancos mirando al mar
	part({ Size = Vector3.new(330, FLOOR + 0.06, 14), Position = c + Vector3.new(0, (FLOOR + 0.06) / 2, -94), Color = WOOD_LIGHT, Material = M.WoodPlanks })
	local deck = FLOOR + 0.06
	for x = -162, 162, 6 do
		if math.abs(x) >= 6 then
			cyl(c + Vector3.new(x, deck, -100.4), 0.45, 3.2, CREAM, M.Metal)
		end
	end
	for _, side in { -1, 1 } do
		for _, y in { 1.9, 3.25 } do
			part({ Size = Vector3.new(159, 0.3, 0.4), Position = c + Vector3.new(side * 85.5, deck + y, -100.4), Color = CREAM, Material = M.Metal })
		end
		local prev: Vector3? = nil
		for _, x in { 15, 45, 75, 105, 135 } do
			local at = c + Vector3.new(side * x, deck, -97.5)
			lamp(at, x == 15 or x == 75)
			if prev then
				bunting(prev + Vector3.new(0, 9.3, 0), at + Vector3.new(0, 9.3, 0), 1.4)
			end
			prev = at
		end
		for _, x in { 30, 60, 90, 120 } do
			bench(c + Vector3.new(side * x, deck, -98.4), Vector3.new(0, 0, -1))
		end
		phoneBox(c + Vector3.new(side * 9.5, deck, -89.5), Vector3.new(0, 0, 1))
	end
	bunting(c + Vector3.new(-15, deck + 9.3, -97.5), c + Vector3.new(15, deck + 9.3, -97.5), 1.2) -- sobre la entrada del muelle

	-- el muelle: tablas sobre pilotes, barandillas, una farola y un banco al final
	part({ Size = Vector3.new(8, 0.6, 90), Position = c + Vector3.new(0, deck - 0.3, -146), Color = WOOD_LIGHT, Material = M.WoodPlanks })
	for _, x in { -4.3, 4.3 } do
		for z = -108, -188, -10 do
			cyl(c + Vector3.new(x, -10, z), 0.9, deck + 13.3, WOOD, M.Wood)
		end
		part({ Size = Vector3.new(0.3, 0.3, 88), Position = c + Vector3.new(x, deck + 3.2, -146), Color = CREAM, Material = M.Metal })
	end
	lamp(c + Vector3.new(2.8, deck, -178), true)
	bench(c + Vector3.new(0, deck, -188), Vector3.new(0, 0, -1))

	-- casetas de playa, palmeras, barcas, gaviotas
	local HUTS = { Color3.fromHex("#F7B8CF"), Color3.fromHex("#A8E0D0"), Color3.fromHex("#A9D3F2"), Color3.fromHex("#FBE3A0"), Color3.fromHex("#CDB8F2") }
	for i, x in { 22, 37, 52, 67, 82 } do
		for _, side in { -1, 1 } do
			hut(c + Vector3.new(side * x, 0, -112), Vector3.new(0, 0, 1), HUTS[(i + (if side > 0 then 2 else 0)) % #HUTS + 1])
		end
	end
	for _, x in { -112, -97, -14, 14, 97, 112 } do
		palm(c + Vector3.new(x, -0.2, -113), rng:NextNumber(11, 14))
	end
	sailboat(c + Vector3.new(-70, -1.9, -260), Vector3.new(1, 0, 0.3), color)
	sailboat(c + Vector3.new(90, -1.9, -330), Vector3.new(-1, 0, 0.2), SEA)
	gull(c + Vector3.new(-40, 24, -210), 30, 0.22)
	gull(c + Vector3.new(70, 30, -250), 42, -0.18)
	gull(c + Vector3.new(10, 20, -165), 24, 0.26)

	-- al oeste, el autobús en su parada, con banco y otra cabina
	dirt(c + Vector3.new(-130, -8, -20), c + Vector3.new(-110, 4, 30))
	part({ Size = Vector3.new(16, FLOOR, 46), Position = c + Vector3.new(-120, FLOOR / 2, 6), Color = Color3.fromHex("#7A7D85"), Material = M.Asphalt })
	bus(c + Vector3.new(-123, FLOOR, 6), Vector3.new(0, 0, -1))
	bench(c + Vector3.new(-114.6, FLOOR, 8), Vector3.new(-1, 0, 0))
	cyl(c + Vector3.new(-113.6, FLOOR, -4), 0.35, 7.4, METAL, M.Metal)
	local stop = part({ Size = Vector3.new(0.25, 1.6, 2.6), Position = c + Vector3.new(-113.6, FLOOR + 7.6, -4), Color = PHONE })
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		sign(stop, face, "BUS", Color3.new(1, 1, 1), PHONE:Lerp(Color3.new(0, 0, 0), 0.4))
	end
	phoneBox(c + Vector3.new(-114.4, FLOOR, 20), Vector3.new(1, 0, 0))

	grove(c, 26, 100, 230, { { Vector3.new(-120, 0, 6), 30 }, { Vector3.new(0, 0, 100), 18 } }, function(at)
		tree(at, rng:NextNumber(1.1, 1.6), leafColor())
	end, function(material, at)
		return material == M.Grass and at.Z > -80 -- ni en la playa ni bajo el paseo de tablas
	end)
end

-- ───────────────────────── PLAZA MEXICANA ─────────────────────────

-- Kiosco de la plaza: plataforma con escalones al sur, columnas finas, barandilla y cúpula verde con bombillas en el alero.
local function kiosco(c: Vector3)
	local GREEN, WHITE = Color3.fromHex("#3F8F7A"), Color3.fromHex("#F4EDE0")
	local floorAt = c + Vector3.new(0, FLOOR, 0)
	cyl(floorAt, 29.4, 0.7, Color3.fromHex("#C97B55"), M.Brick)
	cyl(floorAt, 28, 2.2, WHITE, M.Concrete)
	for k = 1, 3 do
		local h = 0.73 * k - (if k == 3 then 0.05 else 0)
		part({ Size = Vector3.new(8, h, 2.2), Position = floorAt + Vector3.new(0, h / 2, 13.5 + (3 - k) * 2.2), Color = WHITE, Material = M.Concrete })
	end
	local top = FLOOR + 2.2
	local function column(k: number): Vector3
		local a = math.rad(22.5 + k * 45)
		return c + Vector3.new(math.cos(a) * 12.6, top, math.sin(a) * 12.6)
	end
	for k = 0, 7 do
		local at = column(k)
		cyl(at, 1.4, 0.6, GREEN, M.Metal)
		cyl(at, 0.8, 11, WHITE, M.Marble)
		cyl(at + Vector3.new(0, 10.4, 0), 1.6, 0.6, GREEN, M.Metal)
		if k ~= 1 then -- entre 67,5° y 112,5° se entra (sur)
			local nextAt = column(k + 1)
			bar(at + Vector3.new(0, 1, 0), nextAt + Vector3.new(0, 1, 0), 0.4, 2, WHITE, M.Concrete)
			bar(at + Vector3.new(0, 2.1, 0), nextAt + Vector3.new(0, 2.1, 0), 0.7, 0.3, GREEN, M.Metal)
		end
	end
	local roof = c + Vector3.new(0, top + 11, 0)
	cyl(roof, 31, 0.7, GREEN, M.Metal)
	cyl(roof + Vector3.new(0, 0.7, 0), 26, 1.2, GREEN, M.Metal)
	cyl(roof + Vector3.new(0, 1.9, 0), 21, 1.3, WHITE, M.Concrete)
	cyl(roof + Vector3.new(0, 3.2, 0), 15, 1.4, GREEN, M.Metal)
	cyl(roof + Vector3.new(0, 4.6, 0), 8.5, 1.3, GREEN, M.Metal)
	for k = 1, 28 do
		local a = k / 28 * 2 * math.pi
		bulb(roof + Vector3.new(math.cos(a) * 15.3, -0.3, math.sin(a) * 15.3), 0.6)
	end
	return roof.Y + 3.2
end

-- Casita de colores mirando a la plaza: puerta, dos ventanas con jardinera de flores, cornisa y zócalo.
local function casita(at: Vector3, look: Vector3, color: Color3)
	local f = CFrame.lookAt(at, Vector3.new(look.X, at.Y, look.Z))
	piece(f, Vector3.new(18, 11, 10), CFrame.new(0, 5.5, 0), color, M.Plaster)
	piece(f, Vector3.new(18.6, 1.2, 10.6), CFrame.new(0, 11.6, 0), CREAM, M.Plaster)
	piece(f, Vector3.new(18.2, 0.8, 10.2), CFrame.new(0, 0.4, 0), color:Lerp(Color3.new(0, 0, 0), 0.25), M.Plaster)
	piece(f, Vector3.new(4.2, 6.6, 0.2), CFrame.new(0, 3.3, -5.02), CREAM, M.Plaster)
	piece(f, Vector3.new(3.4, 6, 0.3), CFrame.new(0, 3, -5.05), WOOD, M.Wood)
	for _, x in { -5.5, 5.5 } do
		piece(f, Vector3.new(3.4, 4, 0.2), CFrame.new(x, 6.2, -5.02), CREAM, M.Plaster)
		piece(f, Vector3.new(2.8, 3.4, 0.3), CFrame.new(x, 6.2, -5.05), Color3.fromHex("#2F5FB5"), M.Glass)
		piece(f, Vector3.new(3.6, 0.6, 1.2), CFrame.new(x, 4.3, -5.6), Color3.fromHex("#C97B55"), M.Brick)
		for k = -1, 1 do
			sphere((f * CFrame.new(x + k, 4.9, -5.6)).Position, 0.7, FLOWERS[(k + 2 + math.floor(x)) % #FLOWERS + 1])
		end
	end
end

-- Cactus de brazos: tronco redondeado y uno o dos brazos que suben.
local function cactus(at: Vector3, h: number)
	cyl(at, 1.6, h, CACTUS)
	sphere(at + Vector3.new(0, h, 0), 1.6, CACTUS)
	local a = rng:NextNumber(0, 2 * math.pi)
	for i, side in { 1, -1 } do
		if i == 1 or h > 8 then
			local dir = Vector3.new(math.cos(a), 0, math.sin(a)) * side
			local y = h * (if i == 1 then 0.42 else 0.58)
			local elbow = at + Vector3.new(0, y, 0) + dir * 2.2
			bar(at + Vector3.new(0, y, 0), elbow, 1.1, 1.1, CACTUS)
			sphere(elbow, 1.1, CACTUS)
			cyl(elbow, 1.1, h * 0.3, CACTUS)
			sphere(elbow + Vector3.new(0, h * 0.3, 0), 1.1, CACTUS)
		end
	end
end

-- Maceta de talavera (blanca con franja azul) con un cactus redondo en flor.
local function talaveraPot(at: Vector3)
	cyl(at, 3, 2.2, Color3.fromHex("#F4F1EA"))
	cyl(at + Vector3.new(0, 0.8, 0), 3.1, 0.5, Color3.fromHex("#2F5FB5"))
	sphere(at + Vector3.new(0, 2.9, 0), 2.4, CACTUS)
	sphere(at + Vector3.new(0, 4.15, 0), 0.6, Color3.fromHex("#FF6FA8"))
end

local function mexicana(info: any, c: Vector3)
	local color = Color3.fromHex(info.color)
	mapGround(c, M.Sand)
	local PICADO = { Color3.fromHex("#FF4F9A"), color, Color3.fromHex("#FFD447"), Color3.fromHex("#8BD346"), Color3.fromHex("#2FB8FF"), Color3.fromHex("#9B6BFF") }
	local top = mapBase(info, c, {
		floor = Color3.fromHex("#E8B08A"), border = Color3.fromHex("#B5613F"), ring = Color3.fromHex("#2F5FB5"), column = CREAM, screenY = 34,
		accents = { color, Color3.fromHex("#FF4F9A"), Color3.fromHex("#8BD346"), Color3.fromHex("#2FB8FF") },
		flowers = { Color3.fromHex("#FF8A1D"), Color3.fromHex("#FFC21D"), Color3.fromHex("#FF5A1D") }, -- cempasúchil
	})
	cyl(c + Vector3.new(0, top, 0), 3, 2, GOLD, M.Metal)
	sphere(c + Vector3.new(0, top + 3, 0), 2.4, GOLD, M.Metal)
	local dome = kiosco(c)
	-- papel picado del kiosco a postes altos en el borde, por encima de sombrillas y globos
	for k = 0, 5 do
		local a = math.rad(k * 60)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local pole = c + out * 86 + Vector3.new(0, FLOOR, 0)
		cyl(pole, 0.7, 16, WOOD, M.Wood)
		sphere(pole + Vector3.new(0, 16.3, 0), 0.9, GOLD, M.Metal)
		bunting(c + out * 11 + Vector3.new(0, dome, 0), pole + Vector3.new(0, 15.6, 0), 2.4, PICADO, Vector2.new(1.7, 2.1))
	end
	-- casitas de colores al norte, macetas junto al kiosco, cactus por el desierto y jacarandas al sur
	local FACADES = { Color3.fromHex("#F4A6B8"), Color3.fromHex("#F6D36B"), Color3.fromHex("#86B7E8"), Color3.fromHex("#9ED39A"), Color3.fromHex("#F4A26B"), Color3.fromHex("#C7A6E8") }
	local taken = { { Vector3.new(0, 0, 100), 18 } } -- la llegada, las casitas y las jacarandas: ahí no van cactus
	for k = 0, 5 do
		local a = math.rad(200 + k * 28)
		local at = Vector3.new(math.cos(a) * 120, 0, math.sin(a) * 120)
		casita(c + at, c, FACADES[k + 1])
		table.insert(taken, { at, 14 })
	end
	for _, deg in { 0, 180, 270 } do
		local a = math.rad(deg)
		talaveraPot(c + Vector3.new(math.cos(a) * 20, FLOOR, math.sin(a) * 20))
	end
	for _, deg in { 30, 60, 120, 150 } do
		local a = math.rad(deg)
		local at = Vector3.new(math.cos(a) * 104, 0, math.sin(a) * 104)
		tree(c + at, rng:NextNumber(1.2, 1.5), Color3.fromHex("#A98BE0"))
		table.insert(taken, { at, 9 })
	end
	grove(c, 26, 96, 225, taken, function(at)
		cactus(at, rng:NextNumber(6, 11))
	end)
end

-- ───────────────────────── LAGO DE LAS GLICINIAS ─────────────────────────

-- Racimo de glicinia colgando: tres bolas que se aclaran hacia abajo.
local function cluster(top: Vector3, s: number)
	for k = 1, 3 do
		sphere(top - Vector3.new(0, (k - 1) * 0.85 * s + 0.4, 0), (1.5 - k * 0.3) * s, WISTERIA[k], M.SmoothPlastic, { CanCollide = false, CastShadow = false })
	end
end

local function wisteriaTree(at: Vector3, size: number)
	tree(at, size, Color3.fromHex("#A98BE8"))
	local top = at + Vector3.new(0, 5.5 * size, 0)
	for k = 1, 6 do
		local a = k / 6 * 2 * math.pi + rng:NextNumber(-0.3, 0.3)
		cluster(top + Vector3.new(math.cos(a) * 3.2 * size, 0.4 * size, math.sin(a) * 3.2 * size), size * 0.9)
	end
end

-- Farolillo de papel colgado: globo claro con tapas oscuras; algunos dan una luz suave.
local LANTERNS = { Color3.fromHex("#FFE0B8"), Color3.fromHex("#FFC9DA"), Color3.fromHex("#E6D6FF") }
local function paperLantern(at: Vector3, lit: boolean?)
	local ball = sphere(at, 1.5, LANTERNS[rng:NextInteger(1, #LANTERNS)], M.SmoothPlastic, { CanCollide = false, CastShadow = false })
	for _, y in { -0.7, 0.7 } do
		cyl(at + Vector3.new(0, y - 0.08, 0), 0.7, 0.16, WOOD_DARK, M.Wood, { CanCollide = false, CastShadow = false })
	end
	part({ Size = Vector3.new(0.06, 0.8, 0.06), Position = at + Vector3.new(0, 1.15, 0), Color = METAL, CanCollide = false, CastShadow = false })
	if lit then
		light(ball, Color3.fromRGB(255, 196, 150), 12, 0.6)
	end
end

-- Farolillo de piedra: pie, caja de luz cálida y tejadillo.
local function stoneLantern(at: Vector3, lit: boolean)
	local GREY = Color3.fromHex("#B8B3AA")
	cyl(at, 2.4, 0.5, GREY, M.Slate)
	cyl(at + Vector3.new(0, 0.5, 0), 1, 2.6, GREY, M.Slate)
	part({ Size = Vector3.new(2.3, 0.4, 2.3), Position = at + Vector3.new(0, 3.3, 0), Color = GREY, Material = M.Slate })
	local box = part({ Size = Vector3.new(1.6, 1.4, 1.6), Position = at + Vector3.new(0, 4.2, 0), Color = Color3.fromHex("#FFE2A8") })
	part({ Size = Vector3.new(3, 0.45, 3), Position = at + Vector3.new(0, 5.12, 0), Color = GREY, Material = M.Slate })
	part({ Size = Vector3.new(1.9, 0.5, 1.9), Position = at + Vector3.new(0, 5.6, 0), Color = GREY, Material = M.Slate })
	sphere(at + Vector3.new(0, 6.15, 0), 0.7, GREY, M.Slate)
	if lit then
		light(box, Color3.fromRGB(255, 200, 140), 14, 0.7)
	end
end

-- Pérgola de glicinias: postes y vigas de madera oscura, copa lila por encima, racimos colgando, dos farolillos de
-- papel y dos bancos mirando al centro.
local function pergola(at: Vector3, along: Vector3, center: Vector3)
	local f = CFrame.lookAt(at, at + along)
	local L, W, H = 26, 8, 9
	for _, x in { -W / 2, W / 2 } do
		for _, z in { -12, -4, 4, 12 } do
			cyl((f * CFrame.new(x, 0, z)).Position, 0.8, H, WOOD_DARK, M.Wood)
		end
		piece(f, Vector3.new(0.8, 0.8, L + 1), CFrame.new(x, H + 0.4, 0), WOOD_DARK, M.Wood)
	end
	for z = -12, 12, 4 do
		piece(f, Vector3.new(W + 1.6, 0.6, 0.6), CFrame.new(0, H + 1.1, z), WOOD_DARK, M.Wood)
	end
	for z = -12, 12, 3 do
		for _, x in { -2, 2 } do
			local lilac = Color3.fromHex("#9D86D8"):Lerp(Color3.fromHex("#C7B5F2"), rng:NextNumber())
			sphere((f * CFrame.new(x + rng:NextNumber(-0.8, 0.8), H + rng:NextNumber(2, 3), z + rng:NextNumber(-0.8, 0.8))).Position, rng:NextNumber(4.6, 6), lilac, M.Grass)
		end
	end
	for _, x in { -2.3, 2.3 } do
		for z = -11, 11, 3.6 do
			cluster((f * CFrame.new(x + rng:NextNumber(-0.4, 0.4), H + 0.1, z + rng:NextNumber(-0.5, 0.5))).Position, rng:NextNumber(0.9, 1.15))
		end
	end
	paperLantern((f * CFrame.new(0, H - 0.4, -6)).Position, true)
	paperLantern((f * CFrame.new(0, H - 0.4, 6)).Position, false)
	local inward = (Vector3.new(center.X, at.Y, center.Z) - at).Unit
	for _, z in { -6.5, 6.5 } do
		bench((f * CFrame.new(0, 0, z)).Position, inward)
	end
end

-- Puente de madera en arco sobre el agua, con barandillas bermellón y pilares hasta el fondo. `from` y `to` son el
-- centro de las tablas en cada punta.
local function bridge(from: Vector3, to: Vector3, rise: number, width: number)
	local N = 16
	local side = Vector3.yAxis:Cross((to - from).Unit).Unit
	local function at(t: number): Vector3
		return from:Lerp(to, t) + Vector3.new(0, rise * 4 * t * (1 - t), 0)
	end
	for k = 0, N - 1 do
		local a, b = at(k / N), at((k + 1) / N)
		local d = (b - a).Unit * 0.15
		bar(a - d, b + d, width, 0.5, WOOD_LIGHT, M.WoodPlanks)
	end
	for _, s in { -1, 1 } do
		local prev: Vector3? = nil
		for k = 0, N do
			local p = at(k / N) + side * (s * (width / 2 - 0.25))
			cyl(p + Vector3.new(0, 0.25, 0), 0.4, 2.9, VERMILION, M.Wood)
			if prev then
				bar(prev + Vector3.new(0, 3, 0), p + Vector3.new(0, 3, 0), 0.35, 0.35, VERMILION, M.Wood)
			end
			prev = p
		end
		for _, t in { 0.3, 0.5, 0.7 } do
			local p = at(t) + side * (s * (width / 2 - 0.5))
			cyl(Vector3.new(p.X, -10, p.Z), 0.9, p.Y - 0.25 + 10, WOOD_DARK, M.Wood)
		end
	end
end

-- Isla del lago: césped con rocas en la orilla, un cenador con farolillos, un farolillo de piedra y una glicinia.
local function island(at: Vector3)
	cyl(at - Vector3.new(0, 10, 0), 33, 10 + FLOOR, Color3.fromHex("#79A84E"), M.Grass)
	for k = 1, 16 do
		local a = k / 16 * 2 * math.pi + rng:NextNumber(-0.1, 0.1)
		sphere(at + Vector3.new(math.cos(a) * 16.3, -0.9, math.sin(a) * 16.3), rng:NextNumber(2.4, 3.6), ROCK, M.Slate)
	end
	local floorAt = at + Vector3.new(0, FLOOR, 0)
	cyl(floorAt, 15, 0.5, WOOD_LIGHT, M.WoodPlanks)
	for k = 0, 5 do
		local a = math.rad(30 + k * 60)
		cyl(floorAt + Vector3.new(math.cos(a) * 6, 0.5, math.sin(a) * 6), 0.7, 7.5, VERMILION, M.Wood)
	end
	cyl(floorAt + Vector3.new(0, 8, 0), 17, 0.6, PLUM, M.Slate)
	cyl(floorAt + Vector3.new(0, 8.6, 0), 12, 1.2, PLUM, M.Slate)
	cyl(floorAt + Vector3.new(0, 9.8, 0), 7, 1.1, PLUM, M.Slate)
	sphere(floorAt + Vector3.new(0, 11.3, 0), 1, GOLD, M.Metal)
	for k = 0, 5 do
		local a = math.rad(k * 60)
		paperLantern(floorAt + Vector3.new(math.cos(a) * 7.6, 6.6, math.sin(a) * 7.6), k % 3 == 0)
	end
	stoneLantern(at + Vector3.new(-10, FLOOR, -6), true)
	wisteriaTree(at + Vector3.new(11, FLOOR, -9), 1.1)
end

-- Estanque de carpas alrededor de la torre: agua clara, nenúfares con flor de loto y carpas que nadan en círculos.
local function koiPond(c: Vector3)
	local floorAt = c + Vector3.new(0, FLOOR, 0)
	cyl(floorAt, 31, 0.8, Color3.fromHex("#3B5F6E"), M.Slate)
	cyl(floorAt + Vector3.new(0, 0.5, 0), 31, 0.45, Color3.fromHex("#7CC2D2"), M.Glass, { Transparency = 0.45, Reflectance = 0.15 })
	for k = 1, 20 do
		local a = k / 20 * 2 * math.pi
		part({ Size = Vector3.new(5.4, 1.4, 1.6), CFrame = CFrame.new(floorAt + Vector3.new(0, 0.7, 0)) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 16.3), Color = ROCK, Material = M.Slate })
	end
	for k = 1, 8 do
		local a, r = k / 8 * 2 * math.pi + rng:NextNumber(-0.3, 0.3), rng:NextNumber(7, 13)
		local at = floorAt + Vector3.new(math.cos(a) * r, 0.95, math.sin(a) * r)
		cyl(at, rng:NextNumber(2, 2.8), 0.08, Color3.fromHex("#4F9A3A"), M.Grass)
		if k % 2 == 1 then
			sphere(at + Vector3.new(0, 0.35, 0), 0.8, Color3.fromHex("#FFB3CF"))
		end
	end
	local KOI = { Color3.fromHex("#FF7A2E"), Color3.fromHex("#FFF4EA"), Color3.fromHex("#FFB52E"), Color3.fromHex("#F25C3B") }
	for k = 1, 7 do
		-- a flor de agua (la superficie está a 0,95): dentro del cristal apenas se verían
		local fish = part({ Name = "Carpa", Size = Vector3.new(0.75, 0.38, 2), Position = floorAt + Vector3.new(9, 0.88, 0), Color = KOI[k % #KOI + 1], CanCollide = false, CanQuery = false, CastShadow = false })
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = fish
		fish:SetAttribute("Center", floorAt + Vector3.new(0, 0.88, 0))
		fish:SetAttribute("Radius", rng:NextNumber(7, 12.5))
		fish:SetAttribute("Speed", rng:NextNumber(0.18, 0.4) * (if k % 3 == 0 then -1 else 1))
		fish:SetAttribute("Phase", rng:NextNumber(0, 2 * math.pi))
		fish:SetAttribute("Wiggle", 0.2)
		fish:AddTag("Orbit")
	end
end

local function lago(info: any, c: Vector3)
	local color = Color3.fromHex(info.color)
	local LAKE = Vector3.new(0, 0, -235)
	mapGround(c, M.LeafyGrass, { lake = { LAKE, 135 } })
	dirtCircle(c, 92, M.LeafyGrass)
	local top = mapBase(info, c, {
		floor = Color3.fromHex("#E2DDEA"), border = Color3.fromHex("#7D6E92"), ring = Color3.fromHex("#CDB8F2"), column = Color3.fromHex("#F3ECF8"),
		accents = { color, Color3.fromHex("#C9A6FF"), Color3.fromHex("#F2A7C3") }, beds = false, lamps = false,
	})
	-- remate: tejadillos de pagoda con farolillos en las esquinas
	part({ Size = Vector3.new(14, 0.7, 14), Position = c + Vector3.new(0, top + 0.35, 0), Color = PLUM, Material = M.Slate })
	part({ Size = Vector3.new(8, 2.2, 8), Position = c + Vector3.new(0, top + 1.8, 0), Color = Color3.fromHex("#F3ECF8"), Material = M.Marble })
	part({ Size = Vector3.new(11, 0.6, 11), Position = c + Vector3.new(0, top + 3.2, 0), Color = PLUM, Material = M.Slate })
	part({ Size = Vector3.new(5, 1.6, 5), Position = c + Vector3.new(0, top + 4.3, 0), Color = PLUM, Material = M.Slate })
	cyl(c + Vector3.new(0, top + 5.1, 0), 0.6, 3.4, GOLD, M.Metal)
	sphere(c + Vector3.new(0, top + 8.7, 0), 1, GOLD, M.Metal)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			paperLantern(c + Vector3.new(x * 6.4, top - 0.6, z * 6.4))
		end
	end
	koiPond(c)
	for _, deg in { 30, 150, 210, 330 } do
		local a = math.rad(deg)
		pergola(c + Vector3.new(math.cos(a) * 76, FLOOR, math.sin(a) * 76), Vector3.new(-math.sin(a), 0, math.cos(a)), c)
	end
	for _, deg in { 45, 135, 225, 315 } do
		local a = math.rad(deg)
		stoneLantern(c + Vector3.new(math.cos(a) * 20, FLOOR, math.sin(a) * 20), deg == 45 or deg == 225)
	end
	for _, x in { -46, -20, 20, 46 } do
		stoneLantern(c + Vector3.new(x, 0, -96), math.abs(x) == 20)
	end
	-- el puente al cenador de la isla (las tablas, a ras del suelo de losas en las dos puntas)
	bridge(c + Vector3.new(0, FLOOR - 0.19, -86), c + Vector3.new(0, FLOOR - 0.19, -171), 6.5, 6)
	island(c + LAKE + Vector3.new(0, 0, 49))
	grove(c, 14, 100, 210, { { Vector3.new(0, 0, 100), 18 } }, function(at)
		wisteriaTree(at, rng:NextNumber(1.1, 1.5))
	end)
	grove(c, 12, 110, 235, { { Vector3.new(0, 0, 100), 18 } }, function(at)
		tree(at, rng:NextNumber(1.1, 1.6), if rng:NextNumber() < 0.45 then Color3.fromHex("#F2A7C3") else leafColor())
	end)
end

-- ───────────────────────── La plaza: zonas para explorar ─────────────────────────
-- Todo a menos de ~470 studs del centro de la plaza: desde cualquier zona, las demás caben en el radio de
-- streaming. Norte: el parque (noria, tiovivo, columpios, camas elásticas, casa del árbol y café, dentro de un
-- seto). Noreste: el Pico Nevado, con el mirador VIP, catalejos y nieve en la cima (se sube en teleférico o a pie);
-- al pie, el estanque de los patos. Noroeste: la montaña de la cueva, con la sala VIP dentro, y el kiosco de
-- música. Suroeste: el lago, con la isla VIP (se cruza en barca), y el laberinto. Este: el Salón Dorado, la mesa VIP
-- de lujo. Sur: el campo de fútbol y, al sureste, el área de picnic. En las diagonales de la plaza, sus cuatro
-- rincones: el trono legendario (solo VIP), el podio de la semana, el cartón gigante y la piscina de bolas; junto a
-- donde se aparece, el regalo diario y el fotomatón. Por todo el lobby, bolas doradas escondidas. Lo que pasa al
-- usar botones, asientos VIP, balones y bolas: Attractions.server.luau (y .client.luau).

local PARK = Vector3.new(0, 0, -300)
local PEAK = Vector3.new(330, 0, -330)
local PEAK_H, PEAK_R, PEAK_TOP = 200, 230, 60 -- alto, radio de la falda y de la meseta de la cima
local CAVE = Vector3.new(-340, 0, -300)
local LAKE = Vector3.new(-340, 0, 330)
local LAKE_R, ISLAND_R = 170, 50 -- radios del lago y de su isla (la arena; la hierba, 16 menos: deja playa para las tumbonas)
local SALON = Vector3.new(190, 0, 0)
local FIELD = Vector3.new(40, 0, 250)
local CABLE_BASE = Vector3.new(118, 0, -150)
local UPHILL = Vector3.new(PEAK.X - CABLE_BASE.X, 0, PEAK.Z - CABLE_BASE.Z).Unit -- de la estación de abajo a la cima
local VELVET = Color3.fromHex("#8E1F3A")
local SNOW = Color3.fromHex("#F4F7FB")
local GLASS = Color3.fromHex("#DDEFF7")
local CRYSTALS = { Color3.fromHex("#BFA4F5"), Color3.fromHex("#A9D8F2"), Color3.fromHex("#F6C3D5") }
local SMALL_SCREEN = Vector3.new(10.4, 5.85, 0.4) -- la proporción de la gigante: se dibuja igual, en pequeño

-- Sitios donde se puede esconder una bola dorada: cada semana salen World.GOLDEN de ellos (World.placeGolden).
-- El número de sitio es el id de la bola en el perfil ("g<n>"): el orden de las llamadas es fijo, así todos los
-- servidores numeran igual. Un sitio que no se pudo medir queda en false (sin correr la cuenta de los demás).
local goldenSpots: { Vector3 | false } = {}
local function goldenBall(at: Vector3?)
	table.insert(goldenSpots, at or false)
	rng:NextNumber(0, 2 * math.pi) -- la fase que sacaba aquí bob(): así el resto del mundo sale igual que antes
end
-- Un sitio en el suelo de (x, z): se mide al final de build, cuando el terreno ya responde a los rayos.
local function goldenGround(x: number, z: number)
	table.insert(goldenSpots, false)
	local i = #goldenSpots
	table.insert(groves, function()
		local hit = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -600, 0), groundParams)
		if hit and hit.Material ~= M.Water then
			goldenSpots[i] = hit.Position - Vector3.new(0, 0.3, 0)
		end
	end)
end

-- Paseo de piedra recto de `a` a `b`, de `width` de ancho (en un eje: el terreno solo se pinta por cajas). Solo
-- cambia la hierba: donde ya hay tierra (bajo losas y suelos) la deja.
local function trail(a: Vector3, b: Vector3, width: number)
	local h = width / 2
	dirt(Vector3.new(math.min(a.X, b.X) - h, -8, math.min(a.Z, b.Z) - h), Vector3.new(math.max(a.X, b.X) + h, 4, math.max(a.Z, b.Z) + h), nil, M.Cobblestone)
end

-- Poste de madera con tablillas que señalan cada destino: boards = { {texto, dirección} }, de arriba abajo.
local function signpost(at: Vector3, boards: { { any } })
	cyl(at, 0.7, 7.8, WOOD_DARK, M.Wood)
	for i, b in boards do
		local from = at + Vector3.new(0, 7.2 - i * 1.5, 0)
		local board = piece(CFrame.lookAt(from, from + b[2]), Vector3.new(0.25, 1.2, 5.4), CFrame.new(0, 0, -2.9), CREAM, M.WoodPlanks)
		for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
			sign(board, face, b[1], WOOD_DARK, CREAM)
		end
	end
end

-- Butaca VIP mirando a `toward`: terciopelo capitoné con botones dorados, brazos acolchados con remate dorado,
-- respaldo alto con marco y bola dorados y patas doradas. Mide unos 6 de ancho: entre los brazos cabe un avatar con
-- los suyos (las sillas de antes medían 2,4 y se quedaban estrechas).
local SEAT_FRONT = 1.65 -- del centro de la butaca a su borde delantero
local function vipChair(at: Vector3, toward: Vector3)
	local f = CFrame.lookAt(at, Vector3.new(toward.X, at.Y, toward.Z)) -- -Z: hacia la mesa
	local soft = VELVET:Lerp(Color3.new(1, 1, 1), 0.12) -- el cojín y el capitoné, un poco más claros
	for _, x in { -2.3, 2.3 } do
		for _, z in { -1.3, 1.4 } do
			piece(f, Vector3.new(0.5, 0.95, 0.5), CFrame.new(x, 0.475, z), GOLD, M.Metal)
		end
	end
	piece(f, Vector3.new(5.7, 0.2, 3.5), CFrame.new(0, 1.05, 0.1), GOLD, M.Metal)
	piece(f, Vector3.new(5.6, 1, 3.4), CFrame.new(0, 1.65, 0.1), VELVET, M.Fabric)
	piece(f, Vector3.new(4.3, 0.45, 3.3), CFrame.new(0, 2.375, 0), soft, M.Fabric)
	for _, s in { -1, 1 } do
		piece(f, Vector3.new(0.75, 1.3, 3.3), CFrame.new(s * 2.5, 2.8, 0.15), VELVET, M.Fabric)
		piece(f, Vector3.new(0.9, 0.2, 3.4), CFrame.new(s * 2.5, 3.5, 0.15), GOLD, M.Metal)
		sphere((f * CFrame.new(s * 2.5, 3.55, -1.55)).Position, 0.6, GOLD, M.Metal)
		piece(f, Vector3.new(0.35, 4.6, 0.85), CFrame.new(s * 2.9, 4.45, 1.55), GOLD, M.Metal)
	end
	piece(f, Vector3.new(5.5, 4.3, 0.7), CFrame.new(0, 4.3, 1.55), VELVET, M.Fabric)
	piece(f, Vector3.new(4.1, 3.3, 0.3), CFrame.new(0, 4.4, 1.1), soft, M.Fabric)
	for _, x in { -1, 1 } do
		for _, y in { 3.7, 5.1 } do
			sphere((f * CFrame.new(x, y, 0.95)).Position, 0.28, GOLD, M.Metal)
		end
	end
	piece(f, Vector3.new(6.15, 0.5, 0.9), CFrame.new(0, 6.7, 1.55), GOLD, M.Metal)
	sphere((f * CFrame.new(0, 7.35, 1.55)).Position, 0.9, GOLD, M.Metal)
	vipSeat((f * CFrame.new(0, 2.6, 0.15)).Position, Vector3.new(toward.X, at.Y + 2.6, toward.Z))
end

-- Mesa VIP redonda: pie dorado, mantel con ribete dorado y un candelabro de tres velas, y `chairs` butacas VIP
-- alrededor.
local VIP_TABLE_R = 5.2 -- radio del mantel
local function vipTable(at: Vector3, chairs: number, cloth: Color3)
	cyl(at, 3.6, 0.35, GOLD, M.Metal)
	cyl(at, 1.2, 2.9, GOLD, M.Metal)
	cyl(at + Vector3.new(0, 1.2, 0), 1.9, 0.5, GOLD, M.Metal)
	cyl(at + Vector3.new(0, 2.9, 0), VIP_TABLE_R * 2 + 0.4, 0.15, GOLD, M.Metal)
	cyl(at + Vector3.new(0, 3, 0), VIP_TABLE_R * 2, 0.4, cloth, M.Fabric)
	local top = at + Vector3.new(0, 3.4, 0)
	cyl(top, 1.6, 0.25, GOLD, M.Metal)
	cyl(top, 0.35, 1.9, GOLD, M.Metal)
	bar(top + Vector3.new(-1.3, 1.9, 0), top + Vector3.new(1.3, 1.9, 0), 0.25, 0.25, GOLD, M.Metal)
	for _, x in { -1.3, 0, 1.3 } do
		cyl(top + Vector3.new(x, 2, 0), 0.3, 1.1, CREAM)
		local flame = sphere(top + Vector3.new(x, 3.3, 0), 0.35, Color3.fromHex("#FFE2A0"), M.SmoothPlastic, { CanCollide = false, CastShadow = false })
		if x == 0 then
			light(flame, Color3.fromRGB(255, 200, 140), 12, 0.6)
		end
	end
	for k = 1, chairs do
		local a = (k - 0.5) / chairs * 2 * math.pi
		local d = VIP_TABLE_R + SEAT_FRONT - 0.3 -- el borde de la butaca, un poco bajo el mantel: las rodillas, al borde
		vipChair(at + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d), at)
	end
end

-- Pantalla pequeña del lobby principal sobre dos patas, mirando a `toward`.
local function screenStand(at: Vector3, toward: Vector3, trim: Color3)
	local f = CFrame.lookAt(at, Vector3.new(toward.X, at.Y, toward.Z))
	for _, x in { -4.4, 4.4 } do
		piece(f, Vector3.new(0.5, 9, 0.5), CFrame.new(x, 4.5, 0.6), METAL, M.Metal)
	end
	screen(f * CFrame.new(0, 6.6, 0), SMALL_SCREEN, "principal", "Front", trim)
end

-- Cenador redondo: tarima de tablas, ocho postes y tejado en gradas con remate dorado. `c` = el suelo en el
-- centro; devuelve la altura de la tarima sobre él (la tarima baja hasta 2 studs bajo el suelo: tapa los desniveles).
local function gazebo(c: Vector3, r: number, h: number, post: Color3, roof: { Color3 }): number
	cyl(c - Vector3.new(0, 2, 0), r * 2 + 3, 2.6, WOOD_LIGHT, M.WoodPlanks)
	for k = 0, 7 do
		local a = (k + 0.5) / 8 * 2 * math.pi
		cyl(c + Vector3.new(math.cos(a) * r, 0.6, math.sin(a) * r), 0.8, h, post, M.Wood)
	end
	local y = 0.6 + h
	for i, color in roof do
		cyl(c + Vector3.new(0, y, 0), (r * 2 + 4) * (1 - (i - 1) * 0.28), 1.1, color, M.Slate)
		y += 1.1
	end
	sphere(c + Vector3.new(0, y + 0.6, 0), 1.6, GOLD, M.Metal)
	return 0.6
end

-- ── Los rincones de la plaza ──
-- En las cuatro diagonales, un rincón de losas que sale del anillo de la plaza (entre las farolas): el trono
-- (noroeste), el podio de la semana (noreste), el cartón gigante (suroeste) y la piscina de bolas (sureste).

local BAY_R, BAY_AT = 22, 88
-- Rincón en la diagonal `deg`: losas con borde de ladrillo y dos farolas. Devuelve su centro (sobre las losas) y
-- la dirección hacia fuera de la plaza.
local function bay(deg: number): (Vector3, Vector3)
	local out = Vector3.new(math.cos(math.rad(deg)), 0, math.sin(math.rad(deg)))
	local c = out * BAY_AT
	dirtCircle(c, BAY_R - 4) -- (la tierra se redondea hacia fuera: las losas y el ladrillo la tapan)
	cyl(c, BAY_R * 2 + 3, FLOOR - 0.32, BRICK, M.Brick)
	cyl(c, BAY_R * 2, FLOOR - 0.02, STONE, M.Pavement) -- un pelo más bajo que la plaza: donde se pisan, manda ella
	local side = Vector3.new(-out.Z, 0, out.X)
	for _, s in { -1, 1 } do
		lamp(c + out * 6 + side * (s * 17) + Vector3.new(0, FLOOR - 0.02, 0), s > 0)
	end
	return c + Vector3.new(0, FLOOR - 0.02, 0), out
end

-- Trono legendario: tres gradas de mármol con ribete dorado, alfombra roja desde la plaza, el trono dorado de
-- terciopelo (más grande que una silla VIP) con su corona, un dosel sobre cuatro columnas doradas con su nombre y
-- un brillo suave. Solo VIP: el servidor mira el pase y le pone una corona encima a quien se sienta.
local function throne(at: Vector3, facing: Vector3)
	local f = CFrame.lookAt(at, at + facing) -- -Z: el frente, hacia la plaza
	for i, d in { 20, 16, 12 } do
		local y = (i - 1) * 0.8
		cyl(at + Vector3.new(0, y, 0), d, 0.8, if i == 2 then STONE_DARK else STONE, M.Marble)
		cyl(at + Vector3.new(0, y + 0.6, 0), d + 0.3, 0.14, GOLD, M.Metal) -- ribete, un poco por debajo del borde
	end
	-- alfombra: por el suelo hasta las gradas y por encima de cada grada (con ribete dorado)
	local function carpet(y: number, z0: number, z1: number)
		local len = math.abs(z1 - z0)
		piece(f, Vector3.new(4, 0.06, len), CFrame.new(0, y + 0.05, (z0 + z1) / 2), VELVET, M.Fabric, { CanCollide = false })
		for _, x in { -2.1, 2.1 } do
			piece(f, Vector3.new(0.3, 0.08, len), CFrame.new(x, y + 0.05, (z0 + z1) / 2), GOLD, M.Fabric, { CanCollide = false })
		end
	end
	carpet(0, -25, -9.8)
	carpet(0.8, -9.8, -8)
	carpet(1.6, -8, -6)
	carpet(2.4, -6, -1)
	-- el trono (el de antes, a 1,4×), sobre la grada de arriba
	local S = 1.4
	local base = f * CFrame.new(0, 2.4, 0)
	local function block(size: Vector3, x: number, y: number, z: number, color: Color3, material: Enum.Material)
		piece(base, size * S, CFrame.new(x * S, y * S, z * S), color, material)
	end
	block(Vector3.new(4.4, 1.8, 3.8), 0, 0.9, 0.1, GOLD, M.Metal)
	block(Vector3.new(3.8, 0.5, 3.2), 0, 2.05, -0.1, VELVET, M.Fabric)
	block(Vector3.new(4.4, 7.4, 0.9), 0, 3.7, 2.1, GOLD, M.Metal)
	block(Vector3.new(3.4, 5, 0.2), 0, 4.7, 1.6, VELVET, M.Fabric)
	for _, x in { -2.45, 2.45 } do
		block(Vector3.new(0.7, 1.4, 3.6), x, 2.5, 0.1, GOLD, M.Metal)
		sphere((base * CFrame.new(x * S, 3.35 * S, -1.6 * S)).Position, 0.9 * S, GOLD, M.Metal)
		sphere((base * CFrame.new(x * S, 7.7 * S, 2.1 * S)).Position, S, GOLD, M.Metal)
	end
	local crown = (base * CFrame.new(0, 7.4 * S, 2.1 * S)).Position
	cyl(crown, 2.6 * S, 0.9 * S, GOLD, M.Metal)
	for k = 0, 4 do
		local a = k / 5 * 2 * math.pi
		sphere(crown + Vector3.new(math.cos(a) * 1.1 * S, 1.2 * S, math.sin(a) * 1.1 * S), 0.55 * S, GOLD, M.Metal)
	end
	sphere(crown + Vector3.new(0, 1.3 * S, 0), 0.8 * S, RED, M.Glass, { Transparency = 0.15 })
	local seatAt = base * CFrame.new(0, 2.3 * S, -0.2 * S)
	local s = vipSeat(seatAt.Position, (seatAt * CFrame.new(0, 0, -8)).Position, "Trono legendario")
	s:SetAttribute("Throne", true)
	-- dosel: cuatro columnas doradas y un techo de terciopelo con cenefa, ribetes y su nombre delante
	local TOP = 13.6
	for _, x in { -4.4, 4.4 } do
		for _, z in { -3.2, 3.6 } do
			local foot = (base * CFrame.new(x, 0, z)).Position
			cyl(foot, 1.3, 0.5, GOLD, M.Metal)
			cyl(foot, 0.75, TOP, GOLD, M.Metal)
			sphere(foot + Vector3.new(0, TOP + 0.9, 0), 1, GOLD, M.Metal)
		end
	end
	piece(base, Vector3.new(10.4, 0.6, 8.4), CFrame.new(0, TOP + 0.3, 0.2), VELVET, M.Fabric)
	piece(base, Vector3.new(10.8, 0.3, 8.8), CFrame.new(0, TOP + 0.75, 0.2), GOLD, M.Metal)
	local valance = piece(base, Vector3.new(10.4, 1.8, 0.2), CFrame.new(0, TOP - 0.9, -4), VELVET, M.Fabric)
	sign(valance, Enum.NormalId.Front, "TRONO LEGENDARIO", GOLD, VELVET:Lerp(Color3.new(0, 0, 0), 0.5))
	for _, x in { -5.1, 5.1 } do
		piece(base, Vector3.new(0.2, 1.8, 8.4), CFrame.new(x, TOP - 0.9, 0.2), VELVET, M.Fabric)
	end
	piece(base, Vector3.new(10.4, 0.25, 0.3), CFrame.new(0, TOP - 1.85, -4.05), GOLD, M.Metal)
	sphere((base * CFrame.new(0, TOP + 1.6, 0.2)).Position, 1.4, GOLD, M.Metal)
	-- brillo suave alrededor del trono (pocas chispas, despacio)
	local glow = part({ Name = "Brillo", Size = Vector3.new(6, 6, 6), CFrame = base * CFrame.new(0, 5, 0.5), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	particles(glow, {
		Name = "Chispas", Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(Color3.fromHex("#FFE9A8")),
		Rate = 2, Lifetime = NumberRange.new(1.4, 2.2), Speed = NumberRange.new(0.3, 0.8), Size = NumberSequence.new(0.45, 0),
		Transparency = NumberSequence.new(0.25, 1), SpreadAngle = Vector2.new(180, 180), LightEmission = 0.3,
	})
	light(glow, Color3.fromRGB(255, 214, 150), 16, 0.5)
end

-- Podio de la semana: tres pedestales (el del medio, el más alto) con su número en oro, plata y bronce, una placa
-- delante de cada uno (nombre y monedas de la semana) y un cartel detrás. Las estatuas (el avatar de los tres
-- primeros del ranking) y el texto de las placas los pone Attractions.server.luau (etiqueta Podium, atributo Place).
local PODIUM = { { x = 0, h = 4.2, color = GOLD }, { x = -7.4, h = 3, color = Color3.fromHex("#C9CED6") }, { x = 7.4, h = 2, color = Color3.fromHex("#D08A4E") } }
local function podium(c: Vector3, out: Vector3)
	local f = CFrame.lookAt(c, c - out) -- -Z: hacia la plaza
	for place, spec in PODIUM do
		local block = piece(f, Vector3.new(6.4, spec.h, 6.4), CFrame.new(spec.x, spec.h / 2, 3), STONE, M.Marble)
		plate(block, Enum.NormalId.Front, tostring(place), spec.color, NUMBER, 30).Size = UDim2.fromScale(0.5, 0.8)
		local top = piece(f, Vector3.new(6.8, 0.4, 6.8), CFrame.new(spec.x, spec.h + 0.2, 3), spec.color, M.Metal)
		top.Name = "Pedestal"
		top:SetAttribute("Place", place)
		top:AddTag("Podium")
		-- la placa: inclinada al pie del pedestal, con el nombre y las monedas (las escribe el servidor)
		local board = piece(f, Vector3.new(5.6, 2, 0.3), CFrame.new(spec.x, 1.05, -1.2) * CFrame.Angles(math.rad(35), 0, 0), NIGHT)
		piece(f, Vector3.new(5.9, 2.3, 0.2), CFrame.new(spec.x, 1.05, -1.1) * CFrame.Angles(math.rad(35), 0, 0), spec.color, M.Metal)
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Placa"
		gui.Face, gui.LightInfluence = Enum.NormalId.Front, 0.4
		gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 50
		for _, spec2 in { { "Nombre", 0.08, 0.5, spec.color, TITLE }, { "Monedas", 0.6, 0.3, CREAM, NUMBER } } do
			local label = Instance.new("TextLabel")
			label.Name = spec2[1]
			label.Position, label.Size = UDim2.fromScale(0.05, spec2[2]), UDim2.fromScale(0.9, spec2[3])
			label.BackgroundTransparency, label.TextScaled, label.AutoLocalize = 1, true, false
			label.FontFace, label.TextColor3, label.Text = spec2[5], spec2[4], ""
			label.Parent = gui
		end
		gui.Parent = board
		board:SetAttribute("Place", place)
		board:AddTag("PodiumPlate")
	end
	local sign2 = piece(f, Vector3.new(17, 2.8, 0.5), CFrame.new(0, 10.2, 7.4), NIGHT)
	piece(f, Vector3.new(17.8, 3.6, 0.3), CFrame.new(0, 10.2, 7.7), GOLD, M.Metal)
	sign(sign2, Enum.NormalId.Front, "PODIO DE LA SEMANA", GOLD, NIGHT)
	for _, x in { -7, 7 } do
		piece(f, Vector3.new(0.7, 9, 0.7), CFrame.new(x, 4.5, 7.8), GOLD, M.Metal)
	end
	for k = -3, 3 do
		bulb((f * CFrame.new(k * 2.3, 11.9, 7.2)).Position, 0.55)
	end
end

-- Cartón gigante en el suelo: 5×5 casillas que van saliendo (azules) y se marcan al pisarlas (Attractions.server.luau,
-- etiqueta CardTile); con una línea, ¡LÍNEA! y otro cartón. Al fondo, las letras B-I-N-G-O, y delante, un cartel que
-- lo explica.
local function floorCard(c: Vector3, out: Vector3)
	local f = CFrame.lookAt(c, c - out) * CFrame.new(0, 0, -1.5) -- -Z: hacia la plaza; el cartón, un poco hacia ella
	piece(f, Vector3.new(27, 0.2, 33), CFrame.new(0, 0.1, 2.5), NIGHT)
	piece(f, Vector3.new(27.6, 0.16, 33.6), CFrame.new(0, 0.08, 2.5), GOLD, M.Metal)
	-- las casillas miran hacia fuera de la plaza: su texto (cara de arriba) se lee llegando desde ella
	local function tile(x: number, z: number, color: Color3): BasePart
		local at = f * CFrame.new(x, 0.35, z)
		return part({ Name = "Casilla", Size = Vector3.new(4.6, 0.3, 4.6), CFrame = CFrame.lookAt(at.Position, at.Position + out), Color = color, Material = M.SmoothPlastic })
	end
	for col, letter in { "B", "I", "N", "G", "O" } do
		local head = tile((col - 3) * 5, 15.5, BALLS[col])
		plate(head, Enum.NormalId.Top, letter, CREAM, TITLE, 30).Size = UDim2.fromScale(0.7, 0.7)
		for row = 1, 5 do
			local t = tile((col - 3) * 5, 15.5 - row * 5, CREAM)
			plate(t, Enum.NormalId.Top, "", NIGHT, NUMBER, 30).Size = UDim2.fromScale(0.72, 0.6)
			t:SetAttribute("Row", row)
			t:SetAttribute("Col", col)
			t:AddTag("CardTile")
		end
	end
	local board = piece(f, Vector3.new(12, 2.4, 0.3), CFrame.new(-16.5, 3.4, -10) * CFrame.Angles(0, math.rad(-35), 0), CREAM, M.WoodPlanks)
	sign(board, Enum.NormalId.Front, "¡PISA LAS CASILLAS AZULES Y HAZ LÍNEA!", WOOD_DARK, CREAM)
	for _, x in { -5, 5 } do
		piece(board.CFrame, Vector3.new(0.4, 4.6, 0.4), CFrame.new(x, -1.1, 0.3), WOOD_DARK, M.Wood)
	end
	confetti((f * CFrame.new(0, 12, 2.5)).Position)
end

-- Piscina de bolas: muro bajo y redondo (se salta) con suelo blando, llena de bolas de bingo gigantes con su número
-- que se empujan (KickBall, con Range: si salen lejos de la piscina vuelven solas).
local function ballPit(c: Vector3, out: Vector3)
	local R, H = 13, 2.4
	local pr = Random.new(4545)
	cyl(c, R * 2, 0.3, Color3.fromHex("#BFE3F7"), M.Fabric)
	for k = 0, 35 do
		local a = (k + 0.5) / 36 * 2 * math.pi
		local p = c + Vector3.new(math.cos(a) * R, H / 2, math.sin(a) * R)
		part({
			Size = Vector3.new(2 * R * math.sin(math.pi / 36) + 0.35, H, 1.2), CFrame = CFrame.lookAt(p, Vector3.new(c.X, p.Y, c.Z)),
			Color = if k % 2 == 0 then CREAM else Color3.fromHex("#FFB3CF"), Material = M.Fabric,
		})
	end
	-- un escalón para entrar desde la plaza
	local step = c - out * (R + 1.4)
	part({ Size = Vector3.new(5, 1.2, 2.4), CFrame = CFrame.lookAt(step + Vector3.new(0, 0.6, 0), Vector3.new(c.X, step.Y + 0.6, c.Z)), Color = STONE, Material = M.Marble })
	for i = 1, 30 do
		local a, r = i * 2.39996, (R - 2.4) * math.sqrt(i / 30)
		local at = c + Vector3.new(math.cos(a) * r, 2.1 + (i % 2) * 0.6, math.sin(a) * r)
		local ball = sphere(at, 3.4, BALLS[i % #BALLS + 1], M.SmoothPlastic, {
			Name = "BolaPiscina", Anchored = false, CustomPhysicalProperties = PhysicalProperties.new(0.25, 0.4, 0.5, 1, 1),
		})
		ball.CFrame = CFrame.new(at) * CFrame.Angles(pr:NextNumber(0, 6.3), pr:NextNumber(0, 6.3), 0)
		local n = pr:NextInteger(1, 75)
		for _, s in { -1, 1 } do
			local disc = part({
				Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, 1.9, 1.9), CFrame = ball.CFrame * CFrame.new(s * 1.62, 0, 0),
				Color = CREAM, Anchored = false, Massless = true, CanCollide = false, CanQuery = false,
			})
			plate(disc, if s > 0 then Enum.NormalId.Right else Enum.NormalId.Left, tostring(n), NIGHT, NUMBER, 40).Size = UDim2.fromScale(0.62, 0.5)
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = ball, disc
			weld.Parent = disc
		end
		ball:SetAttribute("Home", at)
		ball:SetAttribute("Range", 26)
		ball:AddTag("KickBall")
	end
end

local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"

-- Regalo diario: caja grande con cinta, lazo y unas chispas, junto a donde se aparece. Su botón abre el regalo del
-- día (Attractions.server.luau, etiqueta DailyGift); cada cliente cambia el texto del botón si ya lo abrió hoy.
local function giftBox(at: Vector3)
	local f = CFrame.new(at) * CFrame.Angles(0, math.rad(25), 0)
	local box = piece(f, Vector3.new(4.4, 3.4, 4.4), CFrame.new(0, 1.7, 0), RED)
	piece(f, Vector3.new(4.9, 0.8, 4.9), CFrame.new(0, 3.75, 0), RED:Lerp(CREAM, 0.12))
	for _, size in { Vector3.new(5, 4.3, 0.7), Vector3.new(0.7, 4.3, 5) } do
		piece(f, size, CFrame.new(0, 2.05, 0), GOLD, M.Fabric, { CanCollide = false })
	end
	for _, s in { -1, 1 } do -- el lazo: dos lazadas y el nudo
		piece(f, Vector3.new(1.8, 1.2, 0.5), CFrame.new(s, 4.6, 0) * CFrame.Angles(0, 0, s * -0.45), GOLD, M.Fabric, { CanCollide = false })
	end
	sphere((f * CFrame.new(0, 4.35, 0)).Position, 0.9, GOLD, M.Fabric, { CanCollide = false })
	local tag = Instance.new("BillboardGui")
	tag.Size, tag.StudsOffset, tag.MaxDistance, tag.LightInfluence = UDim2.fromScale(9, 1.8), Vector3.new(0, 4.8, 0), 70, 0
	local label = Instance.new("TextLabel")
	label.Size, label.BackgroundTransparency, label.TextScaled = UDim2.fromScale(1, 1), 1, true
	label.FontFace, label.TextColor3, label.Text = TITLE, GOLD, "REGALO DIARIO"
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = NIGHT, 2
	stroke.Parent = label
	label.Parent = tag
	tag.Parent = box
	particles(box, {
		Name = "Chispas", Texture = SPARKLES, Color = ColorSequence.new(Color3.fromHex("#FFE9A8")), Rate = 2, Lifetime = NumberRange.new(1, 1.6),
		Speed = NumberRange.new(0.4, 1), Size = NumberSequence.new(0.4, 0), Transparency = NumberSequence.new(0.2, 1), SpreadAngle = Vector2.new(180, 180), LightEmission = 0.3,
	})
	prompt(box, "Abrir", "Regalo diario", 10)
	box:AddTag("DailyGift")
end

-- Fotomatón: tarima con un marco dorado y su cartel y, delante, la cámara en su trípode. Su botón hace la foto en
-- cada cliente (Attractions.client.luau, etiqueta PhotoBooth): la cámara se pone donde dice el atributo Camera.
local function photoBooth(at: Vector3, camAt: Vector3)
	local f = CFrame.lookAt(at, Vector3.new(camAt.X, at.Y, camAt.Z)) -- -Z: hacia la cámara
	cyl(at, 7.8, 0.3, GOLD, M.Metal)
	local stage = cyl(at, 7.2, 0.45, VELVET, M.Fabric)
	for _, x in { -3.6, 3.6 } do
		piece(f, Vector3.new(0.6, 8.4, 0.6), CFrame.new(x, 4.2, 3.2), GOLD, M.Metal)
		sphere((f * CFrame.new(x, 8.7, 3.2)).Position, 1, GOLD, M.Metal)
	end
	piece(f, Vector3.new(9, 2.2, 0.3), CFrame.new(0, 9.2, 3.45), GOLD, M.Metal)
	local board = piece(f, Vector3.new(8.6, 1.8, 0.4), CFrame.new(0, 9.2, 3.2), NIGHT)
	sign(board, Enum.NormalId.Front, "FOTOMATÓN", GOLD, NIGHT)
	for k = -3, 3 do
		bulb((f * CFrame.new(k * 1.2, 8.05, 3)).Position, 0.45)
	end
	-- el trípode y la cámara, apuntando a la tarima
	local head = camAt + Vector3.new(0, 4.8, 0)
	for k = 0, 2 do
		local a = k / 3 * 2 * math.pi
		bar(camAt + Vector3.new(math.cos(a) * 1.4, 0, math.sin(a) * 1.4), head, 0.2, 0.2, METAL, M.Metal)
	end
	local view = CFrame.lookAt(head + Vector3.new(0, 0.6, 0), at + Vector3.new(0, 4.4, 0))
	piece(view, Vector3.new(1.8, 1.2, 1.1), CFrame.new(), WOOD_DARK)
	piece(view, Vector3.new(0.7, 0.9, 0.9), CFrame.new(0, 0, -0.85) * CFrame.Angles(0, math.rad(90), 0), METAL, M.Metal, { Shape = Enum.PartType.Cylinder })
	stage:SetAttribute("Camera", view * CFrame.new(0, 0, -1.6)) -- delante del objetivo: que no se vea la cámara por dentro
	prompt(stage, "Hacer una foto", "Fotomatón", 10)
	stage:AddTag("PhotoBooth")
end

-- Fuente de los deseos: atril de latón al sur del estanque, de cara a quien llega, con la cuenta de deseos de la
-- plaza y su botón (5 monedas; Attractions.server.luau, etiqueta Wish, escribe la cuenta y echa las monedas al
-- agua, alrededor de Pond).
local function wishingSpot(at: Vector3, reader: Vector3)
	local f = CFrame.lookAt(at, Vector3.new(reader.X, at.Y, reader.Z)) -- -Z: hacia quien lo lee
	cyl(at, 1.8, 0.3, BRASS, M.Metal)
	cyl(at, 0.5, 3.2, BRASS, M.Metal)
	local tilt = CFrame.new(0, 3.6, 0) * CFrame.Angles(math.rad(35), 0, 0)
	local board = piece(f, Vector3.new(4.2, 2.4, 0.25), tilt, NIGHT)
	piece(f, Vector3.new(4.5, 2.7, 0.2), tilt * CFrame.new(0, 0, 0.15), BRASS, M.Metal)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Placa"
	gui.Face, gui.LightInfluence = Enum.NormalId.Front, 0.4
	gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 50
	for _, spec in { { "Titulo", 0.08, 0.36, GOLD, TITLE, "FUENTE DE LOS DESEOS" }, { "Cuenta", 0.5, 0.4, CREAM, NUMBER, "" } } do
		local label = Instance.new("TextLabel")
		label.Name = spec[1]
		label.Position, label.Size = UDim2.fromScale(0.06, spec[2]), UDim2.fromScale(0.88, spec[3])
		label.BackgroundTransparency, label.TextScaled = 1, true
		label.TextColor3, label.FontFace, label.Text = spec[4], spec[5], spec[6]
		label.Parent = gui
	end
	gui.Parent = board
	board:SetAttribute("Pond", Vector3.new(0, FLOOR + 0.8, 0)) -- el fondo del estanque de la fuente
	prompt(board, "Pedir un deseo", "5 monedas", 10)
	board:AddTag("Wish")
end

-- Montón de nieve con su cartel: su botón da bolas de nieve para tirar (Attractions.server.luau, etiqueta SnowPile).
local function snowPile(at: Vector3, facing: Vector3)
	local mound = sphere(at - Vector3.new(0, 1.2, 0), 6.4, SNOW, M.Snow)
	sphere(at + Vector3.new(2, -1, 1.2), 4.2, SNOW, M.Snow)
	sphere(at + Vector3.new(-2.2, -0.9, -0.8), 3.8, SNOW, M.Snow)
	for k = 1, 4 do
		local a = k / 4 * 2 * math.pi + 0.4
		sphere(at + Vector3.new(math.cos(a) * 3.8, 0.45, math.sin(a) * 3.8), 0.9, SNOW, M.Snow, { CanCollide = false })
	end
	local f = CFrame.lookAt(at, at + facing)
	piece(f, Vector3.new(0.4, 4.4, 0.4), CFrame.new(4.6, 2.2, 0), WOOD_DARK, M.Wood)
	local board = piece(f, Vector3.new(5.2, 1.4, 0.25), CFrame.new(4.6, 4.2, -0.3), CREAM, M.WoodPlanks)
	sign(board, Enum.NormalId.Front, "BOLAS DE NIEVE", Color3.fromHex("#3F6FC6"), CREAM)
	prompt(mound, "Coger bolas", "Nieve", 10)
	mound:AddTag("SnowPile")
end

-- Lo que se usa en la plaza: los cuatro rincones, el regalo diario y el fotomatón a los lados de donde se aparece, el
-- atril de la fuente de los deseos y, en Navidad, dos montones de nieve para la guerra de bolas.
local function plazaExtras()
	local c, out = bay(225)
	throne(c + out * 3, -out)
	podium(bay(315))
	floorCard(bay(135))
	ballPit(bay(45))
	giftBox(Vector3.new(-14, FLOOR, 52))
	photoBooth(Vector3.new(14, FLOOR, 52), Vector3.new(14, FLOOR, 61))
	wishingSpot(Vector3.new(0, FLOOR, 19.5), Vector3.new(0, FLOOR, 40))
	if XMAS then
		for _, s in { -1, 1 } do
			snowPile(Vector3.new(s * 50, FLOOR, -30), Vector3.new(-s, 0, 0.6).Unit)
		end
	end
end

-- ── El parque ──

-- Columpios: pórtico en A y `count` columpios (Models con la etiqueta Swing: Ambient los mece, más fuerte con
-- alguien sentado). Se sienta uno al tocarlos, mirando hacia `facing`.
local function swingSet(at: Vector3, facing: Vector3, count: number)
	local f = CFrame.lookAt(at, at + facing)
	local W, H = count * 4 + 2, 11
	for _, x in { -W / 2, W / 2 } do
		for _, z in { -3.4, 3.4 } do
			bar((f * CFrame.new(x, 0, z)).Position, (f * CFrame.new(x, H + 0.3, 0)).Position, 0.6, 0.6, RED, M.Metal)
		end
	end
	piece(f, Vector3.new(W + 1.2, 0.7, 0.7), CFrame.new(0, H, 0), RED, M.Metal)
	for i = 1, count do
		local pivot = f * CFrame.new(-W / 2 + 1 + (i - 0.5) * 4, H - 0.35, 0)
		local drop = H - 2.8
		local m = Instance.new("Model")
		m.Name = "Columpio"
		for _, x in { -0.9, 0.9 } do
			piece(pivot, Vector3.new(0.12, drop, 0.12), CFrame.new(x, -drop / 2, 0), METAL, M.Metal, { Parent = m, CanCollide = false, CastShadow = false })
		end
		piece(pivot, Vector3.new(2.2, 0.3, 1.3), CFrame.new(0, -drop, 0), FLAGS[i % #FLAGS + 1], M.SmoothPlastic, { Parent = m, CanCollide = false })
		part({ Name = "Asiento", Size = Vector3.new(1.8, 0.2, 1.2), CFrame = pivot * CFrame.new(0, -drop + 0.25, 0), Transparency = 1, CanCollide = false, CastShadow = false, Parent = m }, "Seat")
		m:SetAttribute("Pivot", pivot)
		m:SetAttribute("Phase", rng:NextNumber(0, 2 * math.pi))
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		m:AddTag("Swing")
		m.Parent = folder
	end
end

-- Cama elástica: patas, borde acolchado y la lona (etiqueta Trampoline: al caer en ella, el cliente rebota).
local function trampoline(at: Vector3, color: Color3)
	for k = 0, 5 do
		local a = k / 6 * 2 * math.pi
		cyl(at + Vector3.new(math.cos(a) * 5.8, 0, math.sin(a) * 5.8), 0.5, 2.5, METAL, M.Metal)
	end
	cyl(at + Vector3.new(0, 2.4, 0), 13, 0.5, color, M.Fabric)
	local mat = cyl(at + Vector3.new(0, 2.4, 0), 11, 0.6, Color3.fromHex("#2B2F45"), M.Fabric)
	mat.Name = "Lona"
	mat:AddTag("Trampoline")
end

-- Casa del árbol: tronco gordo con raíces, plataforma con barandilla (abierta donde llega la escalera de mano),
-- una casita y la copa por encima.
local function treehouse(at: Vector3, facing: Vector3)
	local f = CFrame.lookAt(at, at + facing) -- -Z: la escalera
	cyl(at, 5, 30, WOOD, M.Wood)
	for k = 1, 5 do
		local a = k / 5 * 2 * math.pi + 0.4
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		bar(at + out * 5.5 + Vector3.new(0, 0.2, 0), at + out * 1.5 + Vector3.new(0, 4.5, 0), 1.4, 1.4, WOOD, M.Wood)
	end
	local DECK = 16
	cyl(at + Vector3.new(0, DECK - 0.8, 0), 20, 0.8, WOOD_LIGHT, M.WoodPlanks)
	for k = 0, 15 do
		local a0, a1 = k / 16 * 2 * math.pi, (k + 1) / 16 * 2 * math.pi
		local p0 = (f * CFrame.new(math.sin(a0) * 9.6, DECK, -math.cos(a0) * 9.6)).Position
		local p1 = (f * CFrame.new(math.sin(a1) * 9.6, DECK, -math.cos(a1) * 9.6)).Position
		if k ~= 0 then
			cyl(p0, 0.4, 3, WOOD_DARK, M.Wood)
		end
		if k ~= 0 and k ~= 15 then
			bar(p0 + Vector3.new(0, 3, 0), p1 + Vector3.new(0, 3, 0), 0.35, 0.35, WOOD_DARK, M.Wood)
		end
	end
	hut((f * CFrame.new(0, DECK, 5.5)).Position, facing, Color3.fromHex("#A8E0D0"))
	part({ Size = Vector3.new(2, DECK, 2), CFrame = f * CFrame.new(0, DECK / 2, -10.6), Color = WOOD_LIGHT, Material = M.Wood }, "TrussPart")
	for _, o in { Vector3.new(0, 37, 2), Vector3.new(7, 33, -2), Vector3.new(-7, 34, 3), Vector3.new(2, 32, 9), Vector3.new(-3, 33, -8) } do
		sphere(at + o, rng:NextNumber(11, 15), leafColor(), M.Grass)
	end
	goldenBall((f * CFrame.new(-5.5, DECK, 2.5)).Position)
end

-- Mesita de café con dos sillas (asientos) mirándose.
local function bistroTable(at: Vector3, angle: number, color: Color3)
	cyl(at, 1.6, 0.25, METAL, M.Metal)
	cyl(at, 0.35, 3, METAL, M.Metal)
	cyl(at + Vector3.new(0, 3, 0), 3.6, 0.25, CREAM, M.Marble)
	for _, s in { -1, 1 } do
		local spot = at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (3.2 * s)
		local cf = CFrame.lookAt(spot, Vector3.new(at.X, spot.Y, at.Z))
		for _, x in { -0.75, 0.75 } do
			for _, z in { -0.75, 0.75 } do
				piece(cf, Vector3.new(0.2, 1.9, 0.2), CFrame.new(x, 0.95, z), METAL, M.Metal)
			end
		end
		piece(cf, Vector3.new(1.9, 0.3, 1.9), CFrame.new(0, 2.05, 0), color, M.WoodPlanks)
		piece(cf, Vector3.new(1.9, 2, 0.25), CFrame.new(0, 3.2, 0.85), color, M.WoodPlanks)
		seat(spot + Vector3.new(0, 2.2, 0), at)
	end
end

-- Café del parque: quiosco con barra, toldo de rayas y letrero, y una terraza con mesitas y bombillas.
local function cafe(at: Vector3, facing: Vector3)
	local f = CFrame.lookAt(at, at + facing) -- -Z: la terraza
	local GREEN = Color3.fromHex("#3F7A5C")
	local terrace = piece(f, Vector3.new(24, 0.5, 24), CFrame.new(0, 0.25, -4), STONE, M.Pavement)
	dirt(terrace.Position - Vector3.new(12, 8, 12), terrace.Position + Vector3.new(12, 4, 12)) -- (mira a un eje: la caja es la terraza)
	piece(f, Vector3.new(12, 9, 5), CFrame.new(0, 4.5, 7), GREEN, M.WoodPlanks)
	piece(f, Vector3.new(8, 3.6, 0.2), CFrame.new(0, 5.4, 4.45), Color3.fromHex("#2A2420"))
	piece(f, Vector3.new(11, 3.4, 1.6), CFrame.new(0, 1.7, 3.7), CREAM, M.WoodPlanks)
	piece(f, Vector3.new(11.4, 0.3, 2), CFrame.new(0, 3.55, 3.6), WOOD, M.Wood)
	for k = 0, 5 do
		piece(f, Vector3.new(2, 0.25, 4), CFrame.new(-5 + k * 2, 8.4, 3) * CFrame.Angles(math.rad(-20), 0, 0), if k % 2 == 0 then GREEN else CREAM, M.Fabric)
	end
	for k = 1, 4 do
		cyl((f * CFrame.new(-3.5 + k * 1.4, 3.7, 3.4)).Position, 0.5, 0.6, CREAM)
	end
	local board = piece(f, Vector3.new(9, 2.2, 0.4), CFrame.new(0, 10.3, 6), CREAM)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		sign(board, face, "CAFÉ", GREEN, CREAM)
	end
	for i, o in { Vector3.new(-7, 0, -6), Vector3.new(7, 0, -6), Vector3.new(-7, 0, -14), Vector3.new(7, 0, -14) } do
		bistroTable((f * CFrame.new(o.X, 0.5, o.Z)).Position, i * 0.8, FLAGS[i])
	end
	local poles = {}
	for _, x in { -12, 12 } do
		for _, z in { -15, 2 } do
			local p = (f * CFrame.new(x, 0.5, z)).Position
			cyl(p, 0.4, 8.6, METAL, M.Metal)
			poles[#poles + 1] = p + Vector3.new(0, 8.4, 0)
		end
	end
	lights(poles[1], poles[3], 1.2)
	lights(poles[2], poles[4], 1.2)
	lights(poles[1], poles[4], 1.6)
	goldenBall((f * CFrame.new(-4, 0, 11)).Position)
end

-- Seto alrededor de `c` a radio `r`, con una entrada de `gap` studs en cada ángulo de `gaps` (grados).
local HEDGE = Color3.fromHex("#4F8A3C")
local function hedgeRing(c: Vector3, r: number, gaps: { number }, gap: number)
	local half = math.deg(gap / 2 / r)
	table.sort(gaps)
	for i, g in gaps do
		local from, to = g + half, gaps[i % #gaps + 1] - half + (if i == #gaps then 360 else 0)
		local n = math.max(1, math.ceil(math.rad(to - from) * r / 7))
		for k = 0, n - 1 do
			local a0, a1 = math.rad(from + (to - from) * k / n), math.rad(from + (to - from) * (k + 1) / n)
			local p0 = c + Vector3.new(math.cos(a0) * r, 1.7, math.sin(a0) * r)
			local p1 = c + Vector3.new(math.cos(a1) * r, 1.7, math.sin(a1) * r)
			local d = (p1 - p0).Unit * 0.3 -- un poco más largos: sin rendijas por fuera
			bar(p0 - d, p1 + d, 1.8, 3.4, HEDGE, M.Grass)
		end
	end
end

-- Arco de entrada con su nombre por las dos caras: dos columnas de piedra con remate dorado, viga de madera y
-- flores al pie. `facing` = hacia donde mira el cartel (hacia quien llega).
local function gateArch(at: Vector3, facing: Vector3, title: string, width: number)
	local f = CFrame.lookAt(at, at + facing)
	for _, x in { -width / 2 - 1.2, width / 2 + 1.2 } do
		piece(f, Vector3.new(2.6, 0.8, 2.6), CFrame.new(x, 0.4, 0), STONE_DARK, M.Concrete)
		piece(f, Vector3.new(1.8, 10.4, 1.8), CFrame.new(x, 5.6, 0), STONE, M.Limestone)
		sphere((f * CFrame.new(x, 11.6, 0)).Position, 1.9, GOLD, M.Metal)
		flowerBed((f * CFrame.new(x + math.sign(x) * 3, 0, 0)).Position, 3.6)
	end
	local beam = piece(f, Vector3.new(width + 5, 2.6, 1.2), CFrame.new(0, 9.4, 0), WOOD, M.Wood)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		sign(beam, face, title, CREAM, WOOD_DARK)
	end
	for k = -2, 2 do
		bulb((f * CFrame.new(k * (width + 3) / 5, 8, -0.7)).Position, 0.55)
	end
end

local function park()
	-- el centro: losas redondas con borde de ladrillo bajo la noria (y tierra debajo, sin hierba que las atraviese)
	dirtCircle(PARK, 26)
	cyl(PARK, 63, 0.4, BRICK, M.Brick)
	cyl(PARK, 60, 0.5, STONE, M.Pavement)
	ferrisWheel(PARK, Vector3.zero, GOLD, 42, 14, "Noria")
	swingSet(PARK + Vector3.new(-58, 0, 22), Vector3.new(0, 0, 1), 3)
	for i, o in { Vector3.new(50, 0, 14), Vector3.new(66, 0, 24), Vector3.new(52, 0, 34) } do
		trampoline(PARK + o, FLAGS[i + 1])
	end
	treehouse(PARK + Vector3.new(-62, 0, -40), Vector3.new(1, 0, 0.6).Unit)
	cafe(PARK + Vector3.new(64, 0, -36), -Vector3.xAxis) -- la terraza cae justo en la rejilla de 4 del terreno
	-- detrás de la noria, el tiovivo (se puede montar); junto al camino, el puesto de palomitas
	dirtCircle(PARK + Vector3.new(0, 0, -62), 18) -- que la hierba alta no tape la base del tiovivo
	carousel(PARK + Vector3.new(0, 0, -62), Color3.fromHex("#2FB8FF"), true)
	popcorn(PARK + Vector3.new(24, 0, 48), PARK + Vector3.new(0, 0, 48))
	-- seto alrededor, con una entrada en cada punto cardinal; al sur, hacia la plaza, el arco del parque
	hedgeRing(PARK, 95, { 0, 90, 180, 270 }, 18)
	gateArch(PARK + Vector3.new(0, 0, 95), Vector3.zAxis, "PARQUE", 16)
	-- el paseo desde la plaza: farolas y bancos a los lados (el camino mide 16)
	for _, z in { -140, -175, -240 } do
		for _, s in { -1, 1 } do
			lamp(Vector3.new(s * 10, 0, z), z == -175)
			bench(Vector3.new(s * 11, 0, z + 12), Vector3.new(-s, 0, 0))
		end
	end
	-- alrededor de las losas: bancos mirando a la noria, farolas y parterres
	for i, deg in { 45, 135, 225, 315 } do
		local a = math.rad(deg)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		bench(PARK + dir * 35, -dir)
		lamp(PARK + Vector3.new(math.cos(a + 0.35), 0, math.sin(a + 0.35)) * 34, i % 2 == 0)
	end
	for _, x in { -38, 38 } do
		flowerBed(PARK + Vector3.new(x, 0, 14), 7)
	end
	ambience(PARK + Vector3.new(0, 8, 30), 9112831284, 0.35, 120)
end

-- ── El Pico Nevado y su teleférico ──

local CABLE_LOW, CABLE_HIGH, CABLE_HANG = 3.2, 10, 9.6 -- suelo de la cabina en la estación de abajo y en la de arriba (sobre el suelo), y del suelo de la cabina al cable
-- 303 studs de cable en 10 s y 5 s en cada estación para subir: con la espera, de media unos 17 s de estación a
-- estación (lo peor, 25); andando por el camino de la montaña son 25 s (medido el 12/12 con PathfindingService)
local CABLE_TRAVEL, CABLE_DWELL = 10, 5
local BOAT_TRAVEL, BOAT_DWELL = 17, 10 -- 89 studs de muelle a muelle: a unos 5 por segundo, como siempre

-- Pone a un Model los datos de una cabina de ida y vuelta (ver Rides.luau) y lo cuelga del mundo.
local function shuttle(car: Model, a: CFrame, b: CFrame, travel: number, dwell: number, phase: number, exits: { CFrame }, ride: string, bobAmp: number?)
	car:SetAttribute("Kind", "shuttle")
	car:SetAttribute("A", a)
	car:SetAttribute("B", b)
	car:SetAttribute("Travel", travel)
	car:SetAttribute("Dwell", dwell)
	car:SetAttribute("Phase", phase)
	car:SetAttribute("Base", a)
	car:SetAttribute("Exit1", exits[1])
	car:SetAttribute("Exit2", exits[2])
	car:SetAttribute("Ride", ride)
	if bobAmp then
		car:SetAttribute("Bob", bobAmp)
	end
	car.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	car:AddTag("RideCar")
	car.Parent = folder
end

-- Cabina del teleférico, construida parada en `a`: suelo, paneles, ventanas, techo, brazo y carro del cable
-- (inclinado como el cable) y dos bancos con cuatro asientos mirando cuesta arriba.
local function cableCabin(a: CFrame, b: CFrame, phase: number, exits: { CFrame }, color: Color3)
	local car = Instance.new("Model")
	car.Name = "Cabina"
	local function add(size: Vector3, offset: CFrame, c: Color3, material: Enum.Material?, glass: boolean?)
		piece(a, size, offset, c, material, { Parent = car, CanCollide = false, Transparency = if glass then 0.55 else 0, CastShadow = not glass })
	end
	add(Vector3.new(6, 0.4, 7), CFrame.new(0, -0.2, 0), WOOD_LIGHT, M.WoodPlanks)
	for _, z in { -3.35, 3.35 } do
		add(Vector3.new(6, 2.4, 0.3), CFrame.new(0, 1.2, z), color)
		add(Vector3.new(5.4, 3.2, 0.15), CFrame.new(0, 4, z), GLASS, M.Glass, true)
	end
	for _, x in { -2.85, 2.85 } do
		add(Vector3.new(0.3, 2.4, 6.4), CFrame.new(x, 1.2, 0), color)
		add(Vector3.new(0.15, 3.2, 6.4), CFrame.new(x, 4, 0), GLASS, M.Glass, true)
		for _, z in { -3.35, 3.35 } do
			add(Vector3.new(0.4, 6, 0.4), CFrame.new(x, 3, z), CREAM, M.Metal)
		end
	end
	add(Vector3.new(6.6, 0.5, 7.6), CFrame.new(0, 5.85, 0), color)
	add(Vector3.new(4.2, 0.4, 5.2), CFrame.new(0, 6.3, 0), CREAM)
	add(Vector3.new(0.4, CABLE_HANG - 6.5, 0.4), CFrame.new(0, (CABLE_HANG + 6.5) / 2, 0), METAL, M.Metal)
	local rise = b.Position - a.Position
	local pitch = math.atan2(rise.Y, Vector3.new(rise.X, 0, rise.Z).Magnitude)
	add(Vector3.new(1.1, 1.1, 3.4), CFrame.new(0, CABLE_HANG, 0) * CFrame.Angles(pitch, 0, 0), METAL, M.Metal)
	for _, z in { -0.6, 2 } do
		add(Vector3.new(5.2, 0.4, 1.4), CFrame.new(0, 1.6, z), CREAM, M.Fabric)
		for _, x in { -1.3, 1.3 } do
			rideSeat(a * CFrame.new(x, 1.9, z), car)
		end
	end
	shuttle(car, a, b, CABLE_TRAVEL, CABLE_DWELL, phase, exits, "Teleférico")
end

-- Estación del teleférico. `at` = el suelo bajo las cabinas paradas; el andén (de `deckH` de alto) queda detrás,
-- hacia `back`, con escalones o una rampa; cuatro postes, el tejado, la rueda del cable, el nombre y el botón de
-- la parada con su cartel.
local function cableStation(at: Vector3, back: Vector3, deckH: number, stop: number, title: string)
	local f = CFrame.lookAt(at, at + back) -- -Z: hacia el andén
	piece(f, Vector3.new(22, deckH + 2, 12), CFrame.new(0, deckH / 2 - 1, -10), STONE, M.Concrete)
	if deckH > 4 then
		local run = deckH * 2
		piece(f, Vector3.new(8, deckH, run), CFrame.new(0, deckH / 2, -16 - run / 2), STONE, M.Concrete, nil, "WedgePart")
	else
		for k = 1, 3 do
			local h = deckH * k / 4
			piece(f, Vector3.new(8, h, 1.2), CFrame.new(0, h / 2, -(16 + (4 - k) * 1.2) + 0.6), STONE, M.Concrete)
		end
	end
	local roofY = deckH + CABLE_HANG + 7
	for _, x in { -11, 11 } do
		for _, z in { 5, -16 } do
			cyl((f * CFrame.new(x, -10, z)).Position, 1, roofY + 10, CREAM, M.Metal) -- arriba, el poste de fuera cae ya en la ladera
		end
	end
	piece(f, Vector3.new(24, 0.8, 23), CFrame.new(0, roofY + 0.4, -5.5), RED, M.Metal)
	piece(f, Vector3.new(25, 0.4, 24), CFrame.new(0, roofY + 1, -5.5), CREAM, M.Metal)
	cyl((f * CFrame.new(0, deckH + CABLE_HANG - 0.35, -13)).Position, 9.8, 0.7, METAL, M.Metal)
	local board = piece(f, Vector3.new(14, 2.6, 0.4), CFrame.new(0, roofY + 2.6, 5.5), NIGHT)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		sign(board, face, title, GOLD, NIGHT)
	end
	rideStop(f * CFrame.new(-7, deckH, -7), "Teleférico", stop, "Subir", "Teleférico", true)
end

-- Teleférico: dos cabinas en carriles paralelos; una sube mientras la otra baja. Arriba el andén va alto: la
-- cabina tiene que librar el borde de la meseta. `summit` = el suelo de la cima (medido).
local function cableCar(summit: Vector3)
	local side = UPHILL:Cross(Vector3.yAxis)
	local bottom = CABLE_BASE
	local top = summit - UPHILL * (PEAK_TOP - 2) -- el andén, al borde de la meseta
	local up = Vector3.new(0, CABLE_HANG, 0)
	local exits = {
		CFrame.lookAt(bottom - UPHILL * 9 + Vector3.new(0, CABLE_LOW + 3, 0), bottom - UPHILL * 20 + Vector3.new(0, CABLE_LOW + 3, 0)),
		CFrame.lookAt(top + UPHILL * 9 + Vector3.new(0, CABLE_HIGH + 3, 0), top + UPHILL * 20 + Vector3.new(0, CABLE_HIGH + 3, 0)),
	}
	cableStation(bottom, -UPHILL, CABLE_LOW, 1, "TELEFÉRICO")
	cableStation(top, UPHILL, CABLE_HIGH, 2, "PICO NEVADO")
	for lane, s in { -1, 1 } do
		local aPos = bottom + side * (s * 4.6) + Vector3.new(0, CABLE_LOW, 0)
		local bPos = top + side * (s * 4.6) + Vector3.new(0, CABLE_HIGH, 0)
		local cable = { CanCollide = false, CastShadow = false }
		bar(aPos + up - UPHILL * 13, aPos + up, 0.3, 0.3, METAL, M.Metal, table.clone(cable))
		bar(aPos + up, bPos + up, 0.3, 0.3, METAL, M.Metal, table.clone(cable))
		bar(bPos + up, bPos + up + UPHILL * 13, 0.3, 0.3, METAL, M.Metal, table.clone(cable))
		local a = CFrame.lookAt(aPos, aPos + UPHILL)
		local b = CFrame.lookAt(bPos, bPos + UPHILL)
		cableCabin(a, b, if lane == 1 then 0 else CABLE_DWELL + CABLE_TRAVEL, exits, if lane == 1 then RED else Color3.fromHex("#2FB8FF"))
	end
end

-- Muñeco de nieve con bufanda, sombrero y nariz de zanahoria, mirando hacia `facing`.
local function snowman(at: Vector3, facing: Vector3)
	sphere(at + Vector3.new(0, 1.8, 0), 4.4, SNOW, M.Snow)
	sphere(at + Vector3.new(0, 5, 0), 3.2, SNOW, M.Snow)
	local head = at + Vector3.new(0, 7.3, 0)
	sphere(head, 2.3, SNOW, M.Snow)
	cyl(at + Vector3.new(0, 6.2, 0), 2.7, 0.5, RED, M.Fabric)
	cyl(head + Vector3.new(0, 0.9, 0), 2.4, 0.2, METAL)
	cyl(head + Vector3.new(0, 1, 0), 1.5, 1.4, METAL)
	local f = CFrame.lookAt(head, head + facing)
	bar((f * CFrame.new(0, 0, -1)).Position, (f * CFrame.new(0, -0.1, -2.2)).Position, 0.3, 0.3, Color3.fromHex("#F08A2C"))
	for _, x in { -0.45, 0.45 } do
		sphere((f * CFrame.new(x, 0.35, -1)).Position, 0.3, METAL)
	end
end

-- Hoguera con piedras, troncos para sentarse (dos asientos en cada uno) y su luz cálida.
local function campfire(at: Vector3)
	for k = 1, 10 do
		local a = k / 10 * 2 * math.pi
		sphere(at + Vector3.new(math.cos(a) * 2.6, 0.25, math.sin(a) * 2.6), 1.1, ROCK, M.Slate)
	end
	for k = 1, 3 do
		local a = k / 3 * math.pi
		local d = Vector3.new(math.cos(a), 0, math.sin(a)) * 1.6
		bar(at - d + Vector3.new(0, 0.35, 0), at + d + Vector3.new(0, 0.7, 0), 0.6, 0.6, WOOD_DARK, M.Wood)
	end
	local glow = part({ Name = "Hoguera", Size = Vector3.one, Position = at + Vector3.new(0, 1, 0), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local fire = Instance.new("Fire")
	fire.Size, fire.Heat = 4, 7
	fire.Color, fire.SecondaryColor = Color3.fromRGB(255, 150, 70), Color3.fromRGB(255, 214, 120)
	fire.Parent = glow
	light(glow, Color3.fromRGB(255, 170, 100), 20, 1.1)
	-- crepitar en bucle de la biblioteca de Roblox (el de antes, un audio corto subido por otro, se oía raro)
	ambience(at + Vector3.new(0, 2, 0), 9112780193, 0.35, 40)
	for k = 0, 3 do
		local a = (k + 0.5) / 4 * 2 * math.pi
		local spot = at + Vector3.new(math.cos(a) * 7, 0, math.sin(a) * 7)
		local along = Vector3.new(-math.sin(a), 0, math.cos(a))
		local center = spot + Vector3.new(0, 0.85, 0)
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(6, 1.7, 1.7), CFrame = CFrame.lookAt(center, center + along) * CFrame.Angles(0, math.rad(90), 0), Color = WOOD, Material = M.Wood })
		for _, s in { -1.4, 1.4 } do
			seat(spot + along * s + Vector3.new(0, 1.7, 0), at)
		end
	end
end

-- Catalejo sobre su pie, apuntando a `target`: su botón enseña de cerca lo que mira (Attractions.client.luau,
-- etiqueta Telescope, atributo Look).
local function telescope(at: Vector3, target: Vector3)
	cyl(at, 1.6, 0.4, METAL, M.Metal)
	cyl(at, 0.4, 3.8, BRASS, M.Metal)
	local f = CFrame.lookAt(at + Vector3.new(0, 4.3, 0), target)
	local tube = piece(f, Vector3.new(3.4, 0.7, 0.7), CFrame.new(0, 0, -0.6) * CFrame.Angles(0, math.rad(90), 0), BRASS, M.Metal, { Shape = Enum.PartType.Cylinder })
	piece(f, Vector3.new(0.5, 1, 1), CFrame.new(0, 0, -2.3) * CFrame.Angles(0, math.rad(90), 0), METAL, M.Metal, { Shape = Enum.PartType.Cylinder })
	tube:SetAttribute("Look", target)
	prompt(tube, "Mirar", "Catalejo", 8)
	tube:AddTag("Telescope")
end

local function peak()
	-- capas de terreno con la forma de PEAK_H·(1 − (d − meseta)/(falda − meseta))^1,6: falda suave, cima empinada
	for top = 4, PEAK_H, 4 do
		local r = PEAK_TOP + (PEAK_R - PEAK_TOP) * (1 - (top / PEAK_H) ^ (1 / 1.6))
		terrain:FillCylinder(CFrame.new(PEAK.X, top - 4, PEAK.Z), 4, r, if top > 150 then M.Snow elseif top > 30 then M.Rock else M.Grass)
	end
	-- la cima, cuando el terreno ya responde a los rayos (ver grove). Sitios en (cuesta arriba, a un lado) desde el
	-- centro: el andén del teleférico llega desde (−58, 0) con su rampa hasta (−22, 0); la bola dorada, en (14, −24)
	table.insert(groves, function()
		local hit = workspace:Raycast(PEAK + Vector3.new(0, PEAK_H + 100, 0), Vector3.new(0, -PEAK_H - 150, 0), groundParams)
		local summit = Vector3.new(PEAK.X, if hit then hit.Position.Y else PEAK_H, PEAK.Z)
		local side = UPHILL:Cross(Vector3.yAxis)
		local function at(u: number, s: number): Vector3
			return summit + UPHILL * u + side * s
		end
		cableCar(summit)
		zoneSpots.cima = CFrame.lookAt(at(-12, 0) + Vector3.new(0, 3.5, 0), at(0, 0) + Vector3.new(0, 3.5, 0))
		-- el mirador VIP al fondo: el cenador con la mesa, la pantalla de espaldas al precipicio, una barandilla
		-- por el borde con farolillos y dos bancos mirando a las vistas
		local hutAt = at(32, 4)
		local deck = gazebo(hutAt, 12, 9, WOOD_DARK, { SNOW, WOOD_DARK, SNOW })
		vipTable(hutAt + Vector3.new(0, deck, 0), 4, Color3.fromHex("#1F4E79"))
		screenStand(at(50, 4), hutAt, GOLD)
		local prev: Vector3? = nil
		for k = -9, 9 do
			local a = math.rad(k * 8)
			local p = at(math.cos(a) * 55, math.sin(a) * 55)
			cyl(p - Vector3.new(0, 1, 0), 0.6, 4.4, WOOD_DARK, M.Wood)
			if prev then
				for _, y in { 1.6, 3 } do
					bar(prev + Vector3.new(0, y, 0), p + Vector3.new(0, y, 0), 0.35, 0.35, WOOD, M.Wood)
				end
			end
			if k % 3 == 0 then
				local b = bulb(p + Vector3.new(0, 3.85, 0), 0.9)
				if k % 9 == 0 then
					light(b, Color3.fromRGB(255, 205, 140), 14, 0.6)
				end
			end
			prev = p
		end
		for _, s in { -1, 1 } do
			local b = at(47, s * 20)
			bench(b, (b - summit) * Vector3.new(1, 0, 1))
		end
		-- hito con bandera, muñeco de nieve, la hoguera y un montón de nieve para tirar bolas (todo el año)
		local flagAt = at(6, 30)
		for k = 1, 4 do
			sphere(flagAt + Vector3.new(0, k * 1.2 - 0.4, 0), 4.2 - k * 0.7, ROCK, M.Slate)
		end
		cyl(flagAt, 0.35, 14, METAL, M.Metal)
		local cloth = flagAt + Vector3.new(0, 12.4, 0) + side * 2.6
		local flag = part({ Size = Vector3.new(5, 3, 0.12), CFrame = CFrame.lookAt(cloth, cloth + UPHILL), Color = RED, Material = M.Fabric })
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			sign(flag, face, "CIMA", CREAM, RED:Lerp(Color3.new(0, 0, 0), 0.4))
		end
		snowman(at(0, -34), -UPHILL)
		campfire(at(-14, -22))
		snowPile(at(-14, 18), -side)
		-- catalejos por el borde, cada uno mirando a un sitio de abajo
		for _, t in { { 140, Vector3.new(0, 40, 0) }, { -140, LAKE + Vector3.new(0, 8, 0) }, { 95, FIELD + Vector3.new(0, 4, 0) }, { -95, PARK + Vector3.new(0, 30, 0) } } do
			local a = math.rad(t[1])
			telescope(at(math.cos(a) * 50, math.sin(a) * 50), t[2])
		end
		ambience(summit + Vector3.new(0, 6, 0), 9112832297, 0.3, 90)
		goldenBall(summit - side * 24 + UPHILL * 14)
		-- y otra a media ladera
		local slope = PEAK + side * 80 + UPHILL * 60
		local ground = workspace:Raycast(slope + Vector3.new(0, PEAK_H + 50, 0), Vector3.new(0, -PEAK_H - 100, 0), groundParams)
		goldenBall(if ground then ground.Position - Vector3.new(0, 0.3, 0) else nil)
	end)
end

-- ── La montaña de la cueva ──

-- Racimo de tres cristales claros (vidrio, sin neón); `lit` les da una luz suave de su color.
local function crystal(at: Vector3, color: Color3, size: number, lit: boolean)
	local tip = nil
	for k = 1, 3 do
		local h = size * (if k == 1 then 1 else rng:NextNumber(0.5, 0.8))
		local f = CFrame.new(at) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0) * CFrame.Angles(if k == 1 then 0.1 else rng:NextNumber(0.35, 0.6), 0, 0)
		tip = part({
			Size = Vector3.new(size * 0.32, h, size * 0.32), CFrame = f * CFrame.new(0, h / 2, 0), Color = color, Material = M.Glass,
			Transparency = 0.2, Reflectance = 0.1, CastShadow = false,
		})
	end
	if lit and tip then
		light(tip, color, 12, 0.7)
	end
end

-- Cúpula de roca con hierba arriba, como un casquete de esfera (empinada abajo, donde se abre la boca, al sur),
-- un túnel con farolillos y cristales y, al fondo, una sala con la mesa VIP y su pantalla. Fuera, una hoguera.
local function cave()
	local R, DROP = 200, 80 -- esfera de radio 200 con el centro 80 bajo el suelo: 120 de alto y ~183 de falda
	for top = 4, 116, 4 do
		terrain:FillCylinder(CFrame.new(CAVE.X, top - 4, CAVE.Z), 4, math.sqrt(R * R - (top + DROP) ^ 2), if top > 96 then M.Grass else M.Rock)
	end
	for _, deg in { 20, 160, 205, 250, 295, 340 } do -- bultos alrededor, nunca delante de la boca (al sur, 90°)
		local a = math.rad(deg)
		terrain:FillBall(CAVE + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(130, 160) + Vector3.new(0, rng:NextNumber(-6, 10), 0), rng:NextNumber(38, 56), M.Rock)
	end
	for _, x in { -20, 20 } do
		terrain:FillBall(CAVE + Vector3.new(x, 4, 178), 11, M.Rock)
	end
	local mouthZ, hall = CAVE.Z + 190, CAVE + Vector3.new(0, 0, 78)
	-- se excava desde y = -4: si no, la roca del terreno asoma por encima de las losas del suelo
	terrain:FillBlock(CFrame.new(CAVE.X, 6.5, (mouthZ + hall.Z) / 2), Vector3.new(13, 21, mouthZ - hall.Z), M.Air)
	terrain:FillCylinder(CFrame.new(hall.X, 10, hall.Z), 28, 26, M.Air)
	terrain:FillBall(hall + Vector3.new(0, 22, 0), 24, M.Air)
	local FLOOR_STONE = Color3.fromHex("#7E766D")
	part({ Size = Vector3.new(13, 2, mouthZ - hall.Z - 20), Position = Vector3.new(CAVE.X, 0, (mouthZ + hall.Z + 20) / 2), Color = FLOOR_STONE, Material = M.Slate })
	cyl(hall - Vector3.new(0, 1, 0), 54, 2, FLOOR_STONE, M.Slate)
	-- la boca: arco de piedra con su nombre
	local arch = CAVE.Z + 176
	for _, x in { -7.4, 7.4 } do
		part({ Size = Vector3.new(2.6, 16, 3), Position = Vector3.new(CAVE.X + x, 8, arch), Color = ROCK, Material = M.Slate })
	end
	local lintel = part({ Size = Vector3.new(17.4, 2.6, 3), Position = Vector3.new(CAVE.X, 17.3, arch), Color = ROCK, Material = M.Slate })
	sign(lintel, Enum.NormalId.Back, "CUEVA DE CRISTAL", CREAM, ROCK:Lerp(Color3.new(0, 0, 0), 0.5))
	-- el túnel: farolillos a un lado y a otro, y cristales
	local k = 0
	for z = arch - 12, hall.Z + 30, -22 do
		k += 1
		stoneLantern(Vector3.new(CAVE.X + (if k % 2 == 0 then 4.6 else -4.6), 1, z), true)
	end
	for i = 1, 5 do -- (un sexto caería dentro de la sala, contra una butaca VIP)
		crystal(Vector3.new(CAVE.X + (if i % 2 == 0 then -5.4 else 5.4), 1, arch - 20 - i * 12), CRYSTALS[i % 3 + 1], rng:NextNumber(3, 4.5), i % 2 == 0)
	end
	-- la sala: cristales alrededor (menos en la entrada), alfombra, mesa VIP, farolillos y la pantalla al fondo
	for n = 1, 9 do
		local a = n / 9 * 2 * math.pi
		if not (math.sin(a) > 0.5 and math.abs(math.cos(a)) < 0.6) then
			crystal(hall + Vector3.new(math.cos(a) * 23, 1, math.sin(a) * 23), CRYSTALS[n % 3 + 1], rng:NextNumber(5, 8), n % 3 == 0)
		end
	end
	cyl(hall + Vector3.new(0, 1, -2), 24, 0.1, VELVET:Lerp(PLUM, 0.5), M.Fabric)
	vipTable(hall + Vector3.new(0, 1.1, -2), 4, PLUM)
	for _, x in { -16, 16 } do
		stoneLantern(hall + Vector3.new(x, 1, 6), true)
	end
	screenStand(hall + Vector3.new(0, 1, -18.5), hall + Vector3.new(0, 1, 10), GOLD)
	-- la sala VIP: su cartel colgado a la entrada, cordones de terciopelo alrededor de la mesa (abiertos por delante)
	-- y una lámpara de cristales colgada del techo
	local board = part({ Size = Vector3.new(12, 2.2, 0.4), Position = Vector3.new(CAVE.X, 13, hall.Z + 25), Color = NIGHT })
	sign(board, Enum.NormalId.Back, "SALA VIP", GOLD, NIGHT)
	for _, x in { -4, 4 } do
		cyl(Vector3.new(CAVE.X + x, 14.1, hall.Z + 25), 0.15, 3, GOLD, M.Metal, { CanCollide = false })
	end
	local prev: Vector3? = nil
	for k = 0, 7 do
		local a = math.rad(112.5 + k * 45)
		local p = hall + Vector3.new(math.cos(a) * 12.5, 1, math.sin(a) * 12.5 - 2)
		cyl(p, 0.9, 0.3, BRASS, M.Metal)
		cyl(p, 0.35, 3, BRASS, M.Metal)
		sphere(p + Vector3.new(0, 3.2, 0), 0.6, BRASS, M.Metal)
		if prev then
			bar(prev + Vector3.new(0, 2.7, 0), p + Vector3.new(0, 2.7, 0), 0.25, 0.25, VELVET, M.Fabric, { CanCollide = false })
		end
		prev = p
	end
	local hang = hall + Vector3.new(0, 18, -2)
	cyl(hang, 0.25, 28, GOLD, M.Metal, { CanCollide = false })
	local ring = cyl(hang - Vector3.new(0, 0.2, 0), 7, 0.4, GOLD, M.Metal, { CanCollide = false })
	for k = 1, 10 do
		local a = k / 10 * 2 * math.pi
		part({
			Size = Vector3.new(0.6, 2.2, 0.6), CFrame = CFrame.new(hang + Vector3.new(math.cos(a) * 3.2, -1.4, math.sin(a) * 3.2)) * CFrame.Angles(0, a, 0),
			Color = CRYSTALS[k % 3 + 1], Material = M.Glass, Transparency = 0.2, CanCollide = false, CastShadow = false,
		})
	end
	sphere(hang - Vector3.new(0, 1.6, 0), 1.6, CRYSTALS[2], M.Glass, { Transparency = 0.2, CanCollide = false, CastShadow = false })
	light(ring, Color3.fromRGB(230, 214, 255), 28, 0.8)
	goldenBall(hall + Vector3.new(19, 1, -12))
	-- fuera, junto al camino: la hoguera (y una bola dorada tras un tronco)
	local fireAt = Vector3.new(CAVE.X + 16, 0, CAVE.Z + 200)
	dirtCircle(fireAt, 10) -- tierra pisada alrededor (y sin hierba que atraviese las piedras y los troncos)
	campfire(fireAt)
	goldenBall(fireAt + Vector3.new(10, 0, -3))
	-- otra arriba del todo
	table.insert(groves, function()
		local hit = workspace:Raycast(CAVE + Vector3.new(24, 300, -20), Vector3.new(0, -400, 0), groundParams)
		goldenBall(if hit then hit.Position - Vector3.new(0, 0.3, 0) else nil)
	end)
end

-- ── El lago ──

local function picnic(at: Vector3, facing: Vector3)
	local f = CFrame.lookAt(at, at + facing)
	piece(f, Vector3.new(7, 0.4, 3), CFrame.new(0, 3, 0), WOOD_LIGHT, M.WoodPlanks)
	for _, z in { -2.6, 2.6 } do
		piece(f, Vector3.new(7, 0.35, 1.2), CFrame.new(0, 1.8, z), WOOD_LIGHT, M.WoodPlanks)
		for _, x in { -1.6, 1.6 } do
			seat((f * CFrame.new(x, 1.975, z)).Position, (f * CFrame.new(x, 1.975, 0)).Position)
		end
	end
	for _, x in { -2.8, 2.8 } do
		for _, z in { -1, 1 } do
			bar((f * CFrame.new(x, 0, z * 3)).Position, (f * CFrame.new(x, 2.9, z * 0.5)).Position, 0.4, 0.4, WOOD, M.Wood)
		end
	end
end

local function lounger(at: Vector3, facing: Vector3, color: Color3)
	local f = CFrame.lookAt(at, at + facing)
	for _, x in { -1, 1 } do
		for _, z in { -2, 2 } do
			piece(f, Vector3.new(0.25, 0.9, 0.25), CFrame.new(x, 0.45, z), WOOD, M.Wood)
		end
	end
	piece(f, Vector3.new(2.4, 0.3, 4.6), CFrame.new(0, 1.05, 0), color, M.Fabric)
	piece(f, Vector3.new(2.4, 0.3, 2.6), CFrame.new(0, 1.9, 2.9) * CFrame.Angles(math.rad(-40), 0, 0), color, M.Fabric)
	seat((f * CFrame.new(0, 1.2, -0.6)).Position, (f * CFrame.new(0, 1.2, -6)).Position)
end

local function parasol(at: Vector3, color: Color3)
	cyl(at, 0.3, 7.4, CREAM, M.Metal)
	cyl(at + Vector3.new(0, 7, 0), 9, 0.35, color, M.Fabric)
	cyl(at + Vector3.new(0, 7.35, 0), 6, 0.4, CREAM, M.Fabric)
	sphere(at + Vector3.new(0, 7.9, 0), 0.6, CREAM, M.Metal)
end

-- Muelle de tablas sobre pilotes, de `from` a `to` (en el eje Z), a la altura de FLOOR.
local function pier(x: number, from: number, to: number)
	part({ Size = Vector3.new(6, 0.6, math.abs(to - from)), Position = Vector3.new(x, FLOOR - 0.3, (from + to) / 2), Color = WOOD_LIGHT, Material = M.WoodPlanks })
	local step = if to > from then 7 else -7
	for z = from + step / 2, to, step do
		for _, dx in { -2.7, 2.7 } do
			cyl(Vector3.new(x + dx, -7, z), 0.8, FLOOR + 6.8, WOOD, M.Wood)
		end
	end
end

-- Barca (RideCar «shuttle» que se mece), construida parada en `a` con la línea de flotación en `a`. Va y vuelve
-- sin girar, así que es igual por los dos lados: casco con una proa en cada punta y franja, cubierta, dos bancos
-- frente a frente con cuatro asientos y un toldo de rayas.
local function boat(a: CFrame, b: CFrame, phase: number, exits: { CFrame }, accent: Color3)
	local car = Instance.new("Model")
	car.Name = "Barca"
	local function add(size: Vector3, offset: CFrame, c: Color3, material: Enum.Material?, class: string?)
		piece(a, size, offset, c, material, { Parent = car, CanCollide = false }, class)
	end
	add(Vector3.new(4.6, 1.8, 9), CFrame.new(0, -0.3, 0), CREAM)
	for _, s in { -1, 1 } do -- la cuña es alta por +Z: la de atrás, girada
		add(Vector3.new(4.6, 1.8, 2.6), CFrame.new(0, -0.3, s * 5.8) * CFrame.Angles(0, if s > 0 then math.pi else 0, 0), CREAM, nil, "WedgePart")
	end
	add(Vector3.new(4.7, 0.4, 9.1), CFrame.new(0, 0.2, 0), accent)
	add(Vector3.new(4, 0.2, 8.4), CFrame.new(0, 0.62, 0), WOOD_LIGHT, M.WoodPlanks)
	for _, z in { -2, 2 } do
		add(Vector3.new(4, 0.35, 1.3), CFrame.new(0, 1.6, z), WOOD, M.Wood)
		for _, x in { -1, 1 } do
			rideSeat(a * CFrame.new(x, 1.88, z) * CFrame.Angles(0, if z < 0 then math.pi else 0, 0), car) -- mirando al centro
		end
	end
	for _, x in { -2, 2 } do
		for _, z in { -3.5, 3.5 } do
			add(Vector3.new(0.2, 4.4, 0.2), CFrame.new(x, 2.9, z), CREAM, M.Metal)
		end
	end
	for k = 0, 3 do
		add(Vector3.new(4.6, 0.2, 2.1), CFrame.new(0, 5.2, -3.15 + k * 2.1), if k % 2 == 0 then accent else CREAM, M.Fabric)
	end
	shuttle(car, a, b, BOAT_TRAVEL, BOAT_DWELL, phase, exits, "Barca", 0.15)
end

-- El lago: playa de arena, un muelle, la isla con su cenador VIP y dos barcas que van del muelle a la isla.
local function lake()
	terrain:FillCylinder(CFrame.new(LAKE.X, -6, LAKE.Z), 8, LAKE_R + 20, M.Sand) -- la playa (a la altura de la hierba)
	terrain:FillCylinder(CFrame.new(LAKE.X, -6, LAKE.Z), 12, LAKE_R, M.Air)
	terrain:FillCylinder(CFrame.new(LAKE.X, -3, LAKE.Z), 6, LAKE_R, M.Water)
	terrain:FillCylinder(CFrame.new(LAKE.X, -11, LAKE.Z), 10, LAKE_R, M.Sand)
	terrain:FillCylinder(CFrame.new(LAKE.X, -5, LAKE.Z), 10, ISLAND_R, M.Sand) -- la isla
	terrain:FillCylinder(CFrame.new(LAKE.X, -4.5, LAKE.Z), 10, ISLAND_R - 16, M.Grass)
	local shore, isle = LAKE.Z - LAKE_R, LAKE.Z - ISLAND_R -- las orillas del lado del muelle: la de la playa y la de la isla
	pier(LAKE.X, shore - 9, shore + 31)
	pier(LAKE.X, isle + 2, isle - 16)
	lamp(Vector3.new(LAKE.X + 2.2, FLOOR, shore + 29), true)
	-- paradas (en medio de cada muelle) y bajadas
	local stopA = Vector3.new(LAKE.X, FLOOR, shore + 13)
	rideStop(CFrame.lookAt(stopA, stopA - Vector3.zAxis), "Barca", 1, "Subir", "Barca", true)
	local stopB = Vector3.new(LAKE.X, FLOOR, isle - 1)
	rideStop(CFrame.lookAt(stopB, stopB + Vector3.zAxis), "Barca", 2, "Subir", "Barca", true)
	local exits = {
		CFrame.lookAt(Vector3.new(LAKE.X, FLOOR + 3, shore + 18), Vector3.new(LAKE.X, FLOOR + 3, shore)),
		CFrame.lookAt(Vector3.new(LAKE.X, FLOOR + 3, isle - 5), Vector3.new(LAKE.X, FLOOR + 3, LAKE.Z)),
	}
	-- la isla: cenador blanco y dorado con la mesa VIP, pantalla y farolillos, un camino de piedra desde el muelle,
	-- palmeras alrededor (con cordeles de bombillas hasta el alero) y, en la arena, tumbonas mirando al agua
	local hutAt = LAKE + Vector3.new(0, 2, 0)
	local deck = gazebo(hutAt, 12, 9, CREAM, { GOLD, CREAM, GOLD })
	vipTable(hutAt + Vector3.new(0, deck, 0), 4, Color3.fromHex("#2E8C9A"))
	screenStand(hutAt + Vector3.new(0, 0, 18), hutAt, GOLD)
	for k = 0, 3 do -- entre butaca y butaca: encima de una, tocarían su respaldo
		local a = k / 4 * 2 * math.pi
		paperLantern(hutAt + Vector3.new(math.cos(a) * 8, 8.6, math.sin(a) * 8), k % 2 == 0)
	end
	trail(Vector3.new(LAKE.X, 0, isle + 6), Vector3.new(LAKE.X, 0, LAKE.Z - 14), 6)
	for k = 0, 7 do
		local a = (k + 0.5) / 8 * 2 * math.pi + rng:NextNumber(-0.1, 0.1)
		local o = Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(31, 36) + Vector3.new(0, 1.6, 0)
		palm(LAKE + o, rng:NextNumber(11, 14))
		if k % 2 == 0 then -- un cordel de bombillas del alero del cenador a una palmera sí y otra no
			local out = Vector3.new(o.X, 0, o.Z).Unit
			lights(hutAt + out * 13.5 + Vector3.new(0, 9.4, 0), LAKE + o + Vector3.new(0, 8.6, 0) - out * 0.6, 1)
		end
	end
	stoneLantern(LAKE + Vector3.new(-5, 2, -36), true)
	stoneLantern(LAKE + Vector3.new(5, 2, -24), true)
	-- llegando del muelle: el arco de la isla y dos parterres
	gateArch(Vector3.new(LAKE.X, 1.6, isle + 5), -Vector3.zAxis, "ISLA VIP", 8)
	for _, x in { -8, 8 } do
		flowerBed(Vector3.new(LAKE.X + x, 1.8, isle + 11), 5)
	end
	for i, deg in { -6, 6, 174, 186 } do
		local dir = Vector3.new(math.cos(math.rad(deg)), 0, math.sin(math.rad(deg)))
		lounger(LAKE + dir * (ISLAND_R - 13) + Vector3.new(0, 2, 0), dir, FLAGS[i + 1]) -- la arena es llana hasta ISLAND_R - 10
		if i % 2 == 1 then
			local b = math.rad(deg + 6)
			parasol(LAKE + Vector3.new(math.cos(b), 0, math.sin(b)) * (ISLAND_R - 11) + Vector3.new(0, 2, 0), FLAGS[i + 1])
		end
	end
	ambience(Vector3.new(LAKE.X, 2, shore + 6), 9120572331, 0.4, LAKE_R - 25)
	goldenBall(LAKE + Vector3.new(-12, 2, 15))
	-- la playa del norte: mesas de picnic y tumbonas con sombrilla, mirando al lago
	for _, deg in { -62, -118 } do
		local a = math.rad(deg)
		local at = LAKE + Vector3.new(math.cos(a), 0, math.sin(a)) * (LAKE_R + 11)
		picnic(at, LAKE - at)
	end
	for i, deg in { -38, -46, -134, -142 } do
		local a = math.rad(deg)
		local at = LAKE + Vector3.new(math.cos(a), 0, math.sin(a)) * (LAKE_R + 10)
		lounger(at, (LAKE - at).Unit, FLAGS[i + 1])
		if i % 2 == 1 then
			local b = math.rad(deg - 4)
			parasol(LAKE + Vector3.new(math.cos(b), 0, math.sin(b)) * (LAKE_R + 12), FLAGS[i + 1])
		end
	end
	goldenBall(LAKE + Vector3.new(0, 0, LAKE_R + 10)) -- en la playa del otro lado
	-- las barcas, con la altura del agua medida
	table.insert(groves, function()
		local hit = workspace:Raycast(LAKE + Vector3.new((LAKE_R + ISLAND_R) / 2, 40, 0), Vector3.new(0, -80, 0), groundParams)
		local water = if hit and hit.Material == M.Water then hit.Position.Y else -1
		for lane, s in { -1, 1 } do
			local aPos = Vector3.new(LAKE.X + s * 6.8, water, shore + 24)
			local bPos = Vector3.new(LAKE.X + s * 6.8, water, isle - 7)
			boat(CFrame.lookAt(aPos, bPos), CFrame.lookAt(bPos, bPos + (bPos - aPos)), if lane == 1 then 0 else BOAT_DWELL + BOAT_TRAVEL, exits, if lane == 1 then Color3.fromHex("#2FB8FF") else RED)
		end
	end)
end

-- ── El Salón Dorado ──

-- Pabellón de mármol con columnas, cúpula y lámpara de araña, alfombra roja con cordones de terciopelo y una
-- mesa VIP larga frente a su pantalla. Mira hacia `facing` (a la plaza).
local function salon(c: Vector3, facing: Vector3)
	local f = CFrame.lookAt(c, c + facing) -- -Z: la entrada
	local floorY = 1.6
	-- delante, una explanada de mármol; debajo de todo, tierra (que no asome la hierba de adorno). Las cajas son
	-- para el salón mirando al oeste, y caen en la rejilla de 4 del terreno.
	dirt(c - Vector3.new(17.5, 8, 20), c + Vector3.new(17.5, 4, 20))
	dirt(c + Vector3.new(-32, -8, -16), c + Vector3.new(-20, 4, 16))
	piece(f, Vector3.new(32, 1, 16.5), CFrame.new(0, -0.4, -25.75), STONE_DARK, M.Marble)
	piece(f, Vector3.new(41, 0.8, 35), CFrame.new(0, 0.4, 0), STONE_DARK, M.Marble)
	piece(f, Vector3.new(40, floorY, 34), CFrame.new(0, floorY / 2, 0), STONE, M.Marble)
	for k = 1, 2 do
		local h = floorY * k / 3
		local z = -17 - (3 - k) * 1.4 + 0.7
		piece(f, Vector3.new(16, h, 1.4), CFrame.new(0, h / 2, z), STONE, M.Marble)
		piece(f, Vector3.new(5, 0.06, 1.4), CFrame.new(0, h + 0.03, z), VELVET, M.Fabric)
	end
	piece(f, Vector3.new(5, 0.06, 26), CFrame.new(0, floorY + 0.03, -4), VELVET, M.Fabric)
	piece(f, Vector3.new(5, 0.3, 11), CFrame.new(0, 0.15, -25.3), VELVET, M.Fabric)
	for _, x in { -18, 18 } do
		for _, z in { -15, -5, 5, 15 } do
			local base = (f * CFrame.new(x, floorY, z)).Position
			part({ Size = Vector3.new(2.6, 1, 2.6), CFrame = f.Rotation + base + Vector3.new(0, 0.5, 0), Color = STONE_DARK, Material = M.Marble })
			cyl(base + Vector3.new(0, 1, 0), 1.9, 12.6, CREAM, M.Marble)
			cyl(base + Vector3.new(0, 1, 0), 2.2, 0.4, GOLD, M.Metal)
			part({ Size = Vector3.new(2.8, 0.8, 2.8), CFrame = f.Rotation + base + Vector3.new(0, 14, 0), Color = GOLD, Material = M.Metal })
		end
	end
	-- cortinas de terciopelo a los lados de cada columna, recogidas con alzapaños dorados, bajo una cenefa
	for _, x in { -18, 18 } do
		piece(f, Vector3.new(0.4, 1.9, 31), CFrame.new(x, floorY + 13.45, 0), VELVET, M.Fabric)
		piece(f, Vector3.new(0.5, 0.3, 31), CFrame.new(x, floorY + 12.4, 0), GOLD, M.Metal)
		for _, z in { -15, -5, 5, 15 } do
			for _, dz in { -1.9, 1.9 } do
				if math.abs(z + dz) < 16.5 then -- ni en la entrada ni contra el muro del fondo
					piece(f, Vector3.new(0.3, 12.4, 1.6), CFrame.new(x, floorY + 6.3, z + dz), VELVET, M.Fabric)
					piece(f, Vector3.new(0.45, 0.5, 1.8), CFrame.new(x, floorY + 5, z + dz), GOLD, M.Metal)
				end
			end
		end
	end
	piece(f, Vector3.new(34, 14.4, 1), CFrame.new(0, floorY + 7.2, 16.2), CREAM, M.Marble)
	piece(f, Vector3.new(40, 1.6, 34), CFrame.new(0, floorY + 15.2, 0), CREAM, M.Marble)
	piece(f, Vector3.new(41, 0.5, 35), CFrame.new(0, floorY + 16.25, 0), GOLD, M.Metal)
	local roof = (f * CFrame.new(0, floorY + 16.5, 0)).Position
	cyl(roof, 26, 1.4, CREAM, M.Marble)
	cyl(roof + Vector3.new(0, 1.4, 0), 20, 1.8, CREAM, M.Marble)
	cyl(roof + Vector3.new(0, 3.2, 0), 13, 2, GOLD, M.Metal)
	cyl(roof + Vector3.new(0, 5.2, 0), 6, 1.6, GOLD, M.Metal)
	sphere(roof + Vector3.new(0, 7.6, 0), 2.6, GOLD, M.Metal)
	local board = piece(f, Vector3.new(16, 2.4, 0.4), CFrame.new(0, floorY + 15.2, -17.3), NIGHT)
	sign(board, Enum.NormalId.Front, "SALÓN DORADO", GOLD, NIGHT)
	-- lámpara de araña
	local hang = (f * CFrame.new(0, floorY + 11.5, 4)).Position
	cyl(hang, 0.25, 4.9, GOLD, M.Metal)
	local ring = cyl(hang - Vector3.new(0, 0.3, 0), 6.4, 0.4, GOLD, M.Metal)
	for k = 1, 8 do
		local a = k / 8 * 2 * math.pi
		local p = hang + Vector3.new(math.cos(a) * 3, 0.1, math.sin(a) * 3)
		cyl(p, 0.3, 0.8, CREAM)
		sphere(p + Vector3.new(0, 1, 0), 0.35, Color3.fromHex("#FFE2A0"), M.SmoothPlastic, { CanCollide = false, CastShadow = false })
		part({ Size = Vector3.new(0.3, 0.9, 0.3), Position = p - Vector3.new(0, 0.9, 0), Color = GLASS, Material = M.Glass, Transparency = 0.3, CanCollide = false, CastShadow = false })
	end
	light(ring, Color3.fromRGB(255, 214, 160), 30, 1.1)
	-- la mesa larga: siete butacas VIP (tres por lado y la presidencia, de cara a la pantalla), cada una con su hueco
	local tableAt = f * CFrame.new(0, floorY, 2)
	local W, L = 7, 20 -- ancho y largo de la mesa
	piece(tableAt, Vector3.new(W, 3.1, L), CFrame.new(0, 1.55, 0), Color3.fromHex("#FFFDF7"), M.Fabric)
	piece(tableAt, Vector3.new(1.6, 0.06, L), CFrame.new(0, 3.13, 0), GOLD, M.Fabric)
	for _, z in { -5, 5 } do
		local at = (tableAt * CFrame.new(0, 3.1, z)).Position
		cyl(at, 1, 0.3, GOLD, M.Metal)
		cyl(at, 0.3, 2.2, GOLD, M.Metal)
		for _, x in { -0.7, 0, 0.7 } do
			local candle = (tableAt * CFrame.new(x, 5.3, z)).Position
			cyl(candle - Vector3.new(0, 0.9, 0), 0.25, 0.9, CREAM)
			sphere(candle + Vector3.new(0, 0.15, 0), 0.3, Color3.fromHex("#FFE2A0"), M.SmoothPlastic, { CanCollide = false, CastShadow = false })
		end
	end
	local gap = SEAT_FRONT + 0.25 -- del borde de la mesa al centro de cada butaca (la mesa es maciza hasta el suelo)
	for _, z in { -6.8, 0, 6.8 } do
		for _, s in { -1, 1 } do
			vipChair((tableAt * CFrame.new(s * (W / 2 + gap), 0, z)).Position, (tableAt * CFrame.new(0, 0, z)).Position)
		end
	end
	vipChair((tableAt * CFrame.new(0, 0, -L / 2 - gap)).Position, tableAt.Position)
	screen(f * CFrame.new(0, floorY + 8.6, 15.4), Vector3.new(15.6, 8.78, 0.4), "principal", "Front", GOLD)
	-- fuera: cordones de terciopelo a los lados de la alfombra, macetas y farolas
	for _, x in { -3.6, 3.6 } do
		local prev: Vector3? = nil
		for _, z in { -21, -25.5, -30 } do
			local p = (f * CFrame.new(x, 0, z)).Position
			cyl(p, 0.9, 0.3, BRASS, M.Metal)
			cyl(p, 0.35, 3, BRASS, M.Metal)
			sphere(p + Vector3.new(0, 3.2, 0), 0.6, BRASS, M.Metal)
			if prev then
				bar(prev + Vector3.new(0, 2.7, 0), p + Vector3.new(0, 2.7, 0), 0.25, 0.25, VELVET, M.Fabric)
			end
			prev = p
		end
	end
	for _, x in { -12, 12 } do
		local pot = (f * CFrame.new(x, 0, -21)).Position
		cyl(pot, 3, 2.2, STONE, M.Marble)
		sphere(pot + Vector3.new(0, 4, 0), 3.8, LEAF, M.Grass)
		lamp((f * CFrame.new(x * 1.6, 0, -20)).Position, true)
		-- en la explanada, una fuente pequeña de mármol a cada lado de la alfombra
		local basin = (f * CFrame.new(x, 0.1, -30)).Position
		cyl(basin, 6.4, 0.8, STONE, M.Marble)
		cyl(basin + Vector3.new(0, 0.6, 0), 5.6, 0.4, Color3.fromHex("#5DB8CF"), M.Glass, { Transparency = 0.25, Reflectance = 0.2 })
		for k = 1, 12 do
			part({ Size = Vector3.new(1.6, 0.6, 0.5), CFrame = CFrame.new(basin + Vector3.new(0, 1.1, 0)) * CFrame.Angles(0, k / 12 * 2 * math.pi, 0) * CFrame.new(0, 0, 2.95), Color = STONE, Material = M.Marble })
		end
		cyl(basin, 0.9, 3.6, STONE, M.Marble)
		cyl(basin + Vector3.new(0, 3.6, 0), 2.6, 0.45, GOLD, M.Metal)
		local spout = sphere(basin + Vector3.new(0, 4.35, 0), 0.8, GOLD, M.Metal)
		particles(spout, {
			Name = "Agua", EmissionDirection = Enum.NormalId.Top, Rate = 16, Speed = NumberRange.new(5, 6), Lifetime = NumberRange.new(0.75, 0.9),
			Size = NumberSequence.new(0.28, 0.12), SpreadAngle = Vector2.new(16, 16), Acceleration = Vector3.new(0, -26, 0),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.8, 0.5), NumberSequenceKeypoint.new(1, 1) }),
		})
		-- y, a los lados del pabellón, setos recortados en forma de cono
		local topiary = (f * CFrame.new(x * 1.9, 0, -13)).Position
		cyl(topiary, 3.2, 1.8, STONE, M.Marble)
		for k, d in { 3.6, 2.8, 2 } do
			sphere(topiary + Vector3.new(0, 1.6 + k * 1.5, 0), d, LEAF:Lerp(Color3.fromHex("#2D6A3E"), 0.3), M.Grass)
		end
	end
	goldenBall((f * CFrame.new(-6, 0, 19)).Position)
end

-- ── El campo de fútbol ──

local TEAMS = { AZUL = Color3.fromHex("#2F7FD8"), ROJO = Color3.fromHex("#D8433F") }

-- Portería en `at` mirando hacia `toward`: postes, larguero del color de su equipo, red (que no deja pasar el
-- balón) y el sensor de gol (etiqueta Goal: el servidor mira si un balón está dentro y suma el gol a `scorer`).
local function goal(at: Vector3, toward: Vector3, color: Color3, scorer: string)
	local f = CFrame.lookAt(at, Vector3.new(toward.X, at.Y, toward.Z)) -- -Z: hacia el campo; la red, detrás
	local WHITE = Color3.fromHex("#F4F4EE")
	for _, x in { -7, 7 } do
		piece(f, Vector3.new(0.6, 7, 0.6), CFrame.new(x, 3.5, 0), WHITE, M.Metal)
	end
	piece(f, Vector3.new(14.6, 0.6, 0.6), CFrame.new(0, 7, 0), color, M.Metal)
	local function net(size: Vector3, offset: CFrame)
		piece(f, size, offset, WHITE, M.Fabric, { Transparency = 0.55, CastShadow = false })
	end
	net(Vector3.new(14, 7, 0.15), CFrame.new(0, 3.5, 5))
	for _, x in { -7, 7 } do
		net(Vector3.new(0.15, 7, 5), CFrame.new(x, 3.5, 2.5))
	end
	net(Vector3.new(14, 0.15, 5), CFrame.new(0, 7, 2.5))
	local sensor = piece(f, Vector3.new(13, 6.4, 4.2), CFrame.new(0, 3.2, 2.7), WHITE, nil, { Name = "Gol", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	sensor:SetAttribute("Team", scorer)
	sensor:AddTag("Goal")
end

-- Balón suelto (etiqueta KickBall): se empuja andando contra él; el servidor lo devuelve a `at` si se escapa.
local function kickBall(at: Vector3, color: Color3)
	local ball = sphere(at, 3.2, color, M.SmoothPlastic, { Name = "Balon", Anchored = false, CustomPhysicalProperties = PhysicalProperties.new(0.3, 0.4, 0.6, 1, 1) })
	ball:SetAttribute("Home", at)
	ball:AddTag("KickBall")
end

-- Gradas de cuatro filas que suben hacia atrás, con asientos mirando hacia `facing`.
local function bleachers(at: Vector3, facing: Vector3, length: number)
	local f = CFrame.lookAt(at, at + facing)
	for k = 0, 3 do
		local h, z = 1.2 + k * 1.5, k * 3
		piece(f, Vector3.new(length, h, 3), CFrame.new(0, h / 2, z), STONE_DARK, M.Concrete)
		piece(f, Vector3.new(length, 0.35, 1.5), CFrame.new(0, h + 0.175, z + 0.4), FLAGS[k % #FLAGS + 1]:Lerp(CREAM, 0.3), M.WoodPlanks)
		for x = -length / 2 + 1.5, length / 2 - 1.5, 3 do
			seat((f * CFrame.new(x, h + 0.35, z + 0.4)).Position, (f * CFrame.new(x, h + 0.35, z - 20)).Position)
		end
	end
	local board = piece(f, Vector3.new(16, 2.6, 0.4), CFrame.new(0, 9.4, 10.6), CREAM)
	sign(board, Enum.NormalId.Front, "CAMPO DE FÚTBOL", Color3.fromHex("#3F7A5C"), CREAM)
	for _, x in { -6, 6 } do
		piece(f, Vector3.new(0.5, 9.4, 0.5), CFrame.new(x, 4.7, 10.9), WOOD_DARK, M.Wood)
	end
end

local function field(c: Vector3)
	local L, W, top = 100, 60, 0.6
	-- tierra bajo el césped, que la hierba de adorno no lo atraviese (112 × 76: justo la rejilla de 4 del terreno)
	dirt(c - Vector3.new(L / 2 + 6, 8, W / 2 + 8), c + Vector3.new(L / 2 + 6, 4, W / 2 + 8))
	part({ Name = "Campo", Size = Vector3.new(L + 12, top, W + 16), Position = c + Vector3.new(0, top / 2, 0), Color = Color3.fromHex("#6DAA45"), Material = M.Grass })
	for k = 0, 9, 2 do
		part({ Size = Vector3.new(L / 10, 0.04, W), Position = c + Vector3.new(-L / 2 + (k + 0.5) * L / 10, top + 0.02, 0), Color = Color3.fromHex("#7DBA52"), Material = M.Grass, CanCollide = false })
	end
	local function line(x0: number, z0: number, x1: number, z1: number)
		bar(c + Vector3.new(x0, top + 0.06, z0), c + Vector3.new(x1, top + 0.06, z1), 0.5, 0.08, Color3.fromHex("#F4F4EE"), M.SmoothPlastic, { CanCollide = false })
	end
	line(-L / 2, -W / 2, L / 2, -W / 2)
	line(-L / 2, W / 2, L / 2, W / 2)
	line(-L / 2, -W / 2, -L / 2, W / 2)
	line(L / 2, -W / 2, L / 2, W / 2)
	line(0, -W / 2, 0, W / 2)
	for k = 0, 23 do
		local a0, a1 = k / 24 * 2 * math.pi, (k + 1) / 24 * 2 * math.pi
		line(math.cos(a0) * 9, math.sin(a0) * 9, math.cos(a1) * 9, math.sin(a1) * 9)
	end
	for _, s in { -1, 1 } do
		local x0, x1 = s * L / 2, s * (L / 2 - 16)
		line(x0, -16, x1, -16)
		line(x1, -16, x1, 16)
		line(x1, 16, x0, 16)
		-- la del oeste es la portería del equipo azul: un gol en ella suma para el rojo (y al revés)
		goal(c + Vector3.new(s * (L / 2 + 0.3), top, 0), c + Vector3.new(0, top, 0), if s < 0 then TEAMS.AZUL else TEAMS.ROJO, if s < 0 then "ROJO" else "AZUL")
	end
	kickBall(c + Vector3.new(-12, top + 1.7, 0), Color3.new(1, 1, 1))
	kickBall(c + Vector3.new(12, top + 1.7, 0), GOLD)
	bleachers(c + Vector3.new(0, 0, W / 2 + 12), Vector3.new(0, 0, -1), 30)
	-- valla blanca por el borde del césped, con entrada por el camino de la plaza (al norte) y por las gradas (al sur)
	local WHITE = Color3.fromHex("#F4F4EE")
	local function at(x: number, z: number): Vector3
		return c + Vector3.new(x, top, z)
	end
	local function fence(a: Vector3, b: Vector3)
		local n = math.max(1, math.round((b - a).Magnitude / 7))
		for k = 0, n do
			cyl(a:Lerp(b, k / n), 0.5, 3, WHITE, M.Wood)
		end
		for _, y in { 0.9, 2.3 } do
			bar(a + Vector3.new(0, y, 0), b + Vector3.new(0, y, 0), 0.25, 0.4, WHITE, M.Wood)
		end
	end
	local X, Z, gate = L / 2 + 6, W / 2 + 8, -c.X -- el camino de la plaza llega por x = 0
	fence(at(-X, -Z), at(gate - 6, -Z))
	fence(at(gate + 6, -Z), at(X, -Z))
	fence(at(-X, Z), at(-6, Z))
	fence(at(6, Z), at(X, Z))
	fence(at(-X, -Z), at(-X, Z))
	fence(at(X, -Z), at(X, Z))
	-- banderines en los córners y cuatro focos por fuera
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local corner = at(x * L / 2, z * W / 2)
			cyl(corner, 0.15, 4, WHITE, M.Metal, { CanCollide = false })
			part({ Size = Vector3.new(1.4, 1, 0.06), Position = corner + Vector3.new(-x * 0.7, 3.4, 0), Color = if z < 0 then GOLD else RED, Material = M.Fabric, CanCollide = false })
			local foot = c + Vector3.new(x * (X + 4), 0, z * (Z + 4))
			cyl(foot, 1.6, 0.6, METAL, M.Metal)
			cyl(foot, 0.9, 22, METAL, M.Metal)
			local head = CFrame.lookAt(foot + Vector3.new(0, 22.5, 0), c + Vector3.new(0, 6, 0))
			piece(head, Vector3.new(6.4, 4, 0.8), CFrame.new(), METAL, M.Metal)
			for i = -1, 1 do
				for j = -1, 0 do
					sphere((head * CFrame.new(i * 2, j * 1.8 + 0.9, -0.45)).Position, 1.3, Color3.fromHex("#FFF6DA"), M.Glass, { CanCollide = false, CastShadow = false })
				end
			end
		end
	end
	-- un banquillo por equipo al norte, mirando al campo
	for _, s in { -1, 1 } do
		local f = CFrame.lookAt(c + Vector3.new(s * 26, 0, -Z - 6), c + Vector3.new(s * 26, 0, 0))
		local color = if s < 0 then TEAMS.AZUL else TEAMS.ROJO
		piece(f, Vector3.new(11, 4.6, 0.4), CFrame.new(0, 2.3, 2.2), color)
		for _, x in { -5.3, 5.3 } do
			piece(f, Vector3.new(0.4, 4.6, 4.4), CFrame.new(x, 2.3, 0.2), color)
		end
		piece(f, Vector3.new(11.6, 0.3, 5.2), CFrame.new(0, 4.75, 0), GLASS, M.Glass, { Transparency = 0.4, CastShadow = false })
		for _, x in { -2.6, 2.6 } do
			bench((f * CFrame.new(x, 0, 0.6)).Position, f.LookVector)
		end
	end
	-- el marcador, de cara a las gradas (lo escribe el servidor: etiqueta Scoreboard)
	local sf = CFrame.lookAt(c + Vector3.new(0, 0, -Z - 14), c)
	for _, x in { -8, 8 } do
		piece(sf, Vector3.new(0.8, 10, 0.8), CFrame.new(x, 5, 0.5), METAL, M.Metal)
	end
	piece(sf, Vector3.new(21, 9, 0.6), CFrame.new(0, 13.4, 0.35), METAL, M.Metal)
	local board = piece(sf, Vector3.new(20, 8, 0.4), CFrame.new(0, 13.4, 0), NIGHT)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Marcador"
	gui.Face, gui.LightInfluence = Enum.NormalId.Front, 0
	gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 30
	for _, spec in {
		{ "EquipoAzul", 0.04, 0.06, 0.42, 0.28, "AZUL", TEAMS.AZUL, TITLE }, { "EquipoRojo", 0.54, 0.06, 0.42, 0.28, "ROJO", TEAMS.ROJO, TITLE },
		{ "Azul", 0.04, 0.36, 0.42, 0.58, "0", CREAM, NUMBER }, { "Rojo", 0.54, 0.36, 0.42, 0.58, "0", CREAM, NUMBER }, { "Raya", 0.46, 0.36, 0.08, 0.58, "-", CREAM, NUMBER },
	} do
		local label = Instance.new("TextLabel")
		label.Name = spec[1]
		label.Position, label.Size = UDim2.fromScale(spec[2], spec[3]), UDim2.fromScale(spec[4], spec[5])
		label.BackgroundTransparency, label.TextScaled = 1, true
		label.Text, label.TextColor3, label.FontFace = spec[6], spec[7], spec[8]
		label.Parent = gui
	end
	gui.Parent = board
	board:AddTag("Scoreboard")
	zoneSpots.campo = CFrame.lookAt(c + Vector3.new(gate, 3.5, -Z - 8), c + Vector3.new(0, 3.5, 0))
	goldenBall(c + Vector3.new(14, 0, W / 2 + 24))
end

-- ── Más sitios para pasear ──

local PICNIC = Vector3.new(200, 0, 160)
local MAZE = Vector3.new(-150, 0, 105)
local MAZE_N, MAZE_CELL = 13, 8 -- casillas por lado y su medida
local MAZE_HALF = MAZE_N * MAZE_CELL / 2
local POND = Vector3.new(160, 0, -75)
local BAND = Vector3.new(-150, 0, -140)

-- Mantel de cuadros en el suelo con su cesta y un par de manzanas.
local function blanket(at: Vector3, angle: number, color: Color3)
	local f = CFrame.new(at) * CFrame.Angles(0, angle, 0)
	for i = 0, 3 do
		for j = 0, 3 do
			piece(f, Vector3.new(1.3, 0.08, 1.3), CFrame.new((i - 1.5) * 1.3, 0.1, (j - 1.5) * 1.3), if (i + j) % 2 == 0 then color else CREAM, M.Fabric, { CanCollide = false })
		end
	end
	piece(f, Vector3.new(1.6, 1, 1.1), CFrame.new(1.3, 0.6, -1.2), WOOD_LIGHT, M.Wood)
	for _, x in { 0.65, 1.95 } do
		piece(f, Vector3.new(0.15, 0.8, 0.15), CFrame.new(x, 1.45, -1.2), WOOD, M.Wood, { CanCollide = false })
	end
	piece(f, Vector3.new(1.45, 0.15, 0.15), CFrame.new(1.3, 1.85, -1.2), WOOD, M.Wood, { CanCollide = false })
	sphere((f * CFrame.new(-0.8, 0.42, 0.6)).Position, 0.6, RED, M.SmoothPlastic, { CanCollide = false })
	sphere((f * CFrame.new(-0.1, 0.38, 1)).Position, 0.5, Color3.fromHex("#8BD346"), M.SmoothPlastic, { CanCollide = false })
end

-- Barbacoa de tres patas con salchichas, brasas que dan una luz cálida y un humo que sube despacio.
local function barbecue(at: Vector3)
	for k = 0, 2 do
		local a = k / 3 * 2 * math.pi
		bar(at + Vector3.new(math.cos(a) * 1.3, 0, math.sin(a) * 1.3), at + Vector3.new(0, 2.6, 0), 0.25, 0.25, METAL, M.Metal)
	end
	cyl(at + Vector3.new(0, 2.4, 0), 3.2, 1, METAL, M.Metal)
	local coals = cyl(at + Vector3.new(0, 3.3, 0), 2.8, 0.12, Color3.fromHex("#E0703A"), M.SmoothPlastic)
	light(coals, Color3.fromRGB(255, 150, 80), 9, 0.5)
	for k = -1, 1 do
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.5, 0.38, 0.38), Position = at + Vector3.new(0, 3.6, k * 0.6), Color = Color3.fromHex("#A8502C"), CanCollide = false })
	end
	local smoke = part({ Name = "Humo", Size = Vector3.one, Position = at + Vector3.new(0, 4, 0), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	particles(smoke, {
		Name = "Humo", EmissionDirection = Enum.NormalId.Top, Rate = 3, Speed = NumberRange.new(1.5, 2.5), Lifetime = NumberRange.new(3, 4.5),
		Size = NumberSequence.new(1, 3.5), Transparency = NumberSequence.new(0.65, 1), Color = ColorSequence.new(Color3.fromHex("#ECE8E2")),
		SpreadAngle = Vector2.new(12, 12), Acceleration = Vector3.new(0.6, 0.3, 0.2), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-8, 8),
	})
end

-- Área de picnic: un claro de césped corto con mesas de picnic (sombrilla una sí y una no), manteles de cuadros, una
-- barbacoa, un mástil con cordeles de bombillas hasta las farolas, su cartel y árboles alrededor.
local function picnicArea(c: Vector3)
	dirtCircle(c, 34, nil, M.LeafyGrass)
	for k = 1, 6 do
		local a = (k - 0.5) / 6 * 2 * math.pi
		local at = c + Vector3.new(math.cos(a), 0, math.sin(a)) * 21
		picnic(at, c - at)
		if k % 2 == 0 then
			parasol(at, FLAGS[k])
		end
	end
	for k, deg in { 70, 190, 310 } do
		local a = math.rad(deg)
		blanket(c + Vector3.new(math.cos(a), 0, math.sin(a)) * 11, a, FLAGS[k + 1])
	end
	barbecue(c + Vector3.new(-3.4, 0, -9.4))
	cyl(c, 1.4, 0.5, STONE_DARK, M.Concrete)
	cyl(c, 0.6, 12, WOOD, M.Wood)
	sphere(c + Vector3.new(0, 12.3, 0), 1, GOLD, M.Metal)
	for k = 0, 3 do
		local a = math.rad(45 + k * 90)
		local post = c + Vector3.new(math.cos(a), 0, math.sin(a)) * 30
		lamp(post, k % 2 == 0)
		lights(c + Vector3.new(0, 11.4, 0), post + Vector3.new(0, 9.6, 0), 1.4)
	end
	local f = CFrame.lookAt(c + Vector3.new(-36, 0, 12), c + Vector3.new(-80, 0, 12)) -- de cara a quien llega por el camino
	for _, x in { -4.6, 4.6 } do -- a los lados del cartel: delante taparían las letras
		piece(f, Vector3.new(0.6, 6.4, 0.6), CFrame.new(x, 3.2, 0), WOOD_DARK, M.Wood)
	end
	local board = piece(f, Vector3.new(8.6, 2, 0.4), CFrame.new(0, 5.2, 0), CREAM, M.WoodPlanks)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		sign(board, face, "ÁREA DE PICNIC", VERMILION, CREAM)
	end
	for k = 1, 9 do
		local a = k / 9 * 2 * math.pi + 0.2
		if math.abs(math.cos(a) + 1) > 0.15 then -- ninguno delante de la entrada (al oeste)
			tree(c + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(40, 46), rng:NextNumber(1.1, 1.5), leafColor())
		end
	end
	ambience(c + Vector3.new(0, 6, 0), 9112742473, 0.35, 70)
	zoneSpots.picnic = CFrame.lookAt(c + Vector3.new(-42, 3.5, 0), c + Vector3.new(0, 3.5, 0))
end

-- Laberinto de setos: 13×13 casillas de 8, entrada al este y, en el centro, una copa dorada. El camino sale de su
-- propia semilla (siempre el mismo): de las semillas 1 a 4000, la 617 da el más largo de la entrada a la copa, 115
-- casillas con 13 cruces (el de 7×7 de antes: 18 casillas y 3 cruces). Llegar a la copa lo celebra cada cliente y,
-- dentro, la cámara no se aleja: desde arriba se vería el camino (Attractions.client.luau, etiqueta MazeGoal). Los
-- setos miden 10 y, encima, una pared invisible hasta 24: saltando no se sube a ellos.
local function maze(c: Vector3)
	local N, CELL, H = MAZE_N, MAZE_CELL, 10
	local half, entrance = MAZE_HALF, (MAZE_N + 1) // 2
	local mr = Random.new(617)
	local seen, eastOpen, southOpen = {}, {}, {}
	local function key(i: number, j: number): number
		return i * 100 + j
	end
	-- el camino: recorrido en profundidad desde una esquina, abriendo la pared hacia cada casilla nueva
	local stack = { { 1, 1 } }
	seen[key(1, 1)] = true
	while #stack > 0 do
		local i, j = stack[#stack][1], stack[#stack][2]
		local options = {}
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local ni, nj = i + d[1], j + d[2]
			if ni >= 1 and ni <= N and nj >= 1 and nj <= N and not seen[key(ni, nj)] then
				table.insert(options, { ni, nj })
			end
		end
		if #options == 0 then
			table.remove(stack)
		else
			local ni, nj = table.unpack(options[mr:NextInteger(1, #options)])
			if ni ~= i then
				eastOpen[key(math.min(i, ni), j)] = true
			else
				southOpen[key(i, math.min(j, nj))] = true
			end
			seen[key(ni, nj)] = true
			table.insert(stack, { ni, nj })
		end
	end
	local function corner(i: number, j: number): Vector3
		return c + Vector3.new(i * CELL - half, 0, j * CELL - half)
	end
	local function hedge(a: Vector3, b: Vector3)
		local mid = (a + b) / 2 + Vector3.new(0, H / 2, 0)
		local cf, length = CFrame.lookAt(mid, b + Vector3.new(0, H / 2, 0)), (b - a).Magnitude + 1.6
		part({ Size = Vector3.new(1.6, H, length), CFrame = cf, Color = HEDGE, Material = M.Grass })
		-- encima, una pared invisible: saltando no se sube a los setos (medido: sin ella se cruzaban por arriba). La
		-- cámara no choca con ella por ser transparente; los rayos sí la ven (CanQuery no vale con CanCollide)
		part({
			Name = "TopeSeto", Size = Vector3.new(1.6, 24 - H, length), CFrame = cf * CFrame.new(0, 12, 0),
			Transparency = 1, CanTouch = false, CastShadow = false,
		})
	end
	for i = 0, N do -- paredes de norte a sur (entre las columnas i e i + 1)
		for j = 1, N do
			local open = if i == 0 then false elseif i == N then j == entrance else eastOpen[key(i, j)]
			if not open then
				hedge(corner(i, j - 1), corner(i, j))
			end
		end
	end
	for j = 0, N do -- paredes de oeste a este (entre las filas j y j + 1)
		for i = 1, N do
			if j == 0 or j == N or not southOpen[key(i, j)] then
				hedge(corner(i - 1, j), corner(i, j))
			end
		end
	end
	-- en el centro, la copa sobre su pedestal (la casilla central cae en `c`)
	cyl(c, 3.4, 2.4, STONE, M.Marble)
	cyl(c + Vector3.new(0, 2.4, 0), 1.6, 0.35, GOLD, M.Metal)
	cyl(c + Vector3.new(0, 2.75, 0), 0.45, 1, GOLD, M.Metal)
	local cup = cyl(c + Vector3.new(0, 3.75, 0), 2.2, 1.7, GOLD, M.Metal)
	for _, s in { -1, 1 } do
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 1.3, 1.3), Position = c + Vector3.new(s * 1.25, 4.6, 0), Color = GOLD, Material = M.Metal })
	end
	particles(cup, {
		Name = "Chispas", Texture = SPARKLES, Color = ColorSequence.new(Color3.fromHex("#FFE9A8")), Rate = 2, Lifetime = NumberRange.new(1, 1.6),
		Speed = NumberRange.new(0.4, 1), Size = NumberSequence.new(0.4, 0), Transparency = NumberSequence.new(0.2, 1), SpreadAngle = Vector2.new(180, 180), LightEmission = 0.3,
	})
	local goal = part({ Name = "Meta", Size = Vector3.new(6, 7, 6), Position = c + Vector3.new(0, 3.5, 0), Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false })
	goal:SetAttribute("Half", half) -- hasta dónde llega el laberinto desde la copa (para la cámara de dentro)
	goal:AddTag("MazeGoal")
	-- la entrada: su arco, dos farolas y un banco
	local door = c + Vector3.new(half + 3.5, 0, (entrance - 0.5) * CELL - half)
	gateArch(door, Vector3.xAxis, "LABERINTO", 6.4)
	for _, s in { -1, 1 } do
		lamp(door + Vector3.new(4, 0, s * 9), s > 0)
	end
	bench(door + Vector3.new(6, 0, 14), Vector3.new(-1, 0, -0.4))
	zoneSpots.laberinto = CFrame.lookAt(door + Vector3.new(10, 3.5, 0), door + Vector3.new(0, 3.5, 0))
end

-- Estanque de los patos: agua de verdad (terreno) con una fila de piedras para cruzarlo saltando, patos que nadan en
-- círculos (Orbit) por la otra mitad, nenúfares, juncos, su cartel, un banco y una farola.
local function duckPond(c: Vector3)
	local R = 20
	local pr = Random.new(77)
	terrain:FillCylinder(CFrame.new(c.X, -6, c.Z), 8, R + 5, M.Ground) -- la orilla
	terrain:FillCylinder(CFrame.new(c.X, -6, c.Z), 12, R, M.Air)
	terrain:FillCylinder(CFrame.new(c.X, -3, c.Z), 6, R, M.Water)
	terrain:FillCylinder(CFrame.new(c.X, -9, c.Z), 6, R, M.Mud)
	for k = 0, 6 do
		local stone = c + Vector3.new(-14 + k * 14 / 3, -1.6, -9 - math.sin(k / 6 * math.pi) * 2.5)
		cyl(stone, 3.2, 2, ROCK, M.Slate)
	end
	local DUCKS = { Color3.fromHex("#FFF7E8"), Color3.fromHex("#F2D35B"), Color3.fromHex("#FFF7E8"), Color3.fromHex("#C9A06B"), Color3.fromHex("#FFF7E8") }
	for k, color in DUCKS do
		local center = c + Vector3.new(0, -0.9, 6)
		local function bit(size: Vector3, offset: CFrame, tint: Color3, round: boolean)
			local p = part({ Name = "Pato", Size = size, Position = center, Color = tint, CanCollide = false, CanQuery = false, CastShadow = false })
			if round then
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Parent = p
			end
			p:SetAttribute("Center", center)
			p:SetAttribute("Radius", 2 + k * 1.4)
			p:SetAttribute("Speed", (if k % 2 == 0 then -1 else 1) * (0.1 + k * 0.025))
			p:SetAttribute("Phase", k * 1.3)
			p:SetAttribute("Bob", 0.06)
			p:SetAttribute("Offset", offset)
			p:AddTag("Orbit")
		end
		bit(Vector3.new(1.4, 1, 2), CFrame.new(0, 0.2, 0), color, true)
		bit(Vector3.new(0.9, 0.9, 0.9), CFrame.new(0, 0.95, -0.8), color, true)
		bit(Vector3.new(0.35, 0.18, 0.55), CFrame.new(0, 0.88, -1.4), Color3.fromHex("#F08A2C"), false)
	end
	for _ = 1, 8 do
		local a, r = pr:NextNumber(0, 2 * math.pi), pr:NextNumber(4, 17)
		local at = c + Vector3.new(math.cos(a) * r, -1.02, math.sin(a) * r)
		if math.abs(at.Z - c.Z + 9) > 4 then -- no sobre las piedras
			cyl(at, pr:NextNumber(1.8, 2.6), 0.06, Color3.fromHex("#4F9A3A"), M.Grass, { CanCollide = false })
			if pr:NextNumber() < 0.4 then
				sphere(at + Vector3.new(0, 0.25, 0), 0.6, Color3.fromHex("#FFB3CF"), M.SmoothPlastic, { CanCollide = false })
			end
		end
	end
	for k = 1, 7 do -- juncos en la orilla (menos donde se llega, al oeste)
		local a = k / 7 * 2 * math.pi + 0.45
		local base = c + Vector3.new(math.cos(a) * (R + 1), 0, math.sin(a) * (R + 1))
		if math.cos(a) > -0.8 then
			for _ = 1, 4 do
				local p = base + Vector3.new(pr:NextNumber(-1.2, 1.2), -0.5, pr:NextNumber(-1.2, 1.2))
				local h = pr:NextNumber(3, 5)
				local tip = p + Vector3.new(pr:NextNumber(-0.3, 0.3), h, pr:NextNumber(-0.3, 0.3))
				bar(p, tip, 0.18, 0.18, Color3.fromHex("#6E8B3D"), M.Grass, { CanCollide = false })
				cyl(tip - Vector3.new(0, 0.9, 0), 0.4, 0.9, Color3.fromHex("#6B4423"), M.Fabric, { CanCollide = false })
			end
		end
	end
	local f = CFrame.lookAt(c + Vector3.new(-R - 8, 0, -12), c + Vector3.new(-R - 40, 0, -12))
	for _, x in { -4.25, 4.25 } do -- a los lados del cartel: delante taparían las letras
		piece(f, Vector3.new(0.5, 5.6, 0.5), CFrame.new(x, 2.8, 0), WOOD_DARK, M.Wood)
	end
	local board = piece(f, Vector3.new(8, 2.4, 0.35), CFrame.new(0, 4.6, 0), CREAM, M.WoodPlanks)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		sign(board, face, "ESTANQUE DE LOS PATOS", Color3.fromHex("#2E7FA3"), CREAM)
	end
	bench(c + Vector3.new(0, 0, R + 8), -Vector3.zAxis)
	lamp(c + Vector3.new(-R - 7, 0, 10), true)
	ambience(c + Vector3.new(0, 2, 0), 9120572579, 0.35, 60)
	zoneSpots.estanque = CFrame.lookAt(c + Vector3.new(-R - 14, 3.5, 0), c + Vector3.new(0, 3.5, 0))
end

-- Kiosco de música en el jardín (el de la plaza mexicana, con la entrada al sur), con bancos alrededor, parterres
-- y farolas.
local function bandstand(c: Vector3)
	dirtCircle(c, 16)
	kiosco(c - Vector3.new(0, FLOOR, 0))
	for _, deg in { 0, 45, 135, 180, 225, 270, 315 } do
		local a = math.rad(deg)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		bench(c + dir * 23, -dir)
	end
	for _, deg in { 22, 158, 247, 293 } do
		local a = math.rad(deg)
		flowerBed(c + Vector3.new(math.cos(a), 0, math.sin(a)) * 25, 5)
	end
	for _, s in { -1, 1 } do
		lamp(c + Vector3.new(s * 8, 0, 22), true)
	end
	zoneSpots.kiosco = CFrame.lookAt(c + Vector3.new(0, 3.5, 32), c + Vector3.new(0, 3.5, 0))
end

-- ── Navidad en la plaza ──
-- Del 1 de diciembre al 6 de enero: dos abetos grandes con regalos y un muñeco de nieve a cada lado de la plaza,
-- abetos pequeños en las salidas de los caminos, coronas en las farolas, bolas en los árboles del anillo y los
-- banderines rojos y verdes (en plaza()). La nieve la pone cada cliente (Ambient, con el atributo Navidad).
-- Todo con su propio Random: el resto del mundo (rng) sale igual con adornos o sin ellos.

local CONE = "rbxassetid://1033714" -- el cono de Roblox: a escala 1 mide 2,0093 × 0,75 × 2,0093, centrado en su pieza
local PINE_LIGHT = Color3.fromHex("#3F8A4E")
local BAUBLES = { RED, GOLD, Color3.fromHex("#E6ECF4") }
local PAPER = { RED, PINE, GOLD, Color3.fromHex("#3F6FC6"), CREAM }
local FIR_TIERS = { { 0.12, 0.4, 0.58 }, { 0.32, 0.36, 0.47 }, { 0.51, 0.32, 0.36 }, { 0.68, 0.32, 0.25 } } -- base, alto y ancho de cada piso (× altura)

-- Cono de ancho `w` y largo `len` con la base en `base` y la punta hacia `dir` (unitario). Solo se ve: no choca.
local function cone(base: Vector3, dir: Vector3, w: number, len: number, color: Color3, props: { [string]: any }?): Part
	local side = if math.abs(dir.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis:Cross(dir).Unit
	local p = props or {}
	p.Size, p.CFrame, p.Color = Vector3.new(w, len, w), CFrame.fromMatrix(base + dir * (len / 2), side, dir), color
	p.CanCollide, p.CanQuery = false, false
	local c = part(p)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = CONE
	mesh.Scale = Vector3.new(w / 2.0093, len / 0.75, w / 2.0093)
	mesh.Parent = c
	return c
end

-- Estrella dorada de cinco puntas, doble (dos cruzadas): se ve igual desde cualquier lado.
local function star(c: Vector3, s: number, glow: boolean)
	for _, turn in { 0, math.pi / 2 } do
		local f = CFrame.Angles(0, turn, 0)
		for k = 0, 4 do
			local a = math.pi / 2 + k * 2 * math.pi / 5
			cone(c, f:VectorToWorldSpace(Vector3.new(math.cos(a), math.sin(a), 0)), 0.42 * s, s, GOLD, { Reflectance = 0.2, CastShadow = false })
		end
	end
	local heart = sphere(c, 0.5 * s, GOLD, M.Metal, { CanCollide = false, CastShadow = false })
	if glow then
		light(heart, Color3.fromRGB(255, 214, 150), 14, 0.7)
	end
end

-- Abeto de cuatro pisos de `h` de alto: bolas y bombillas cálidas por el borde de cada piso y la estrella arriba.
-- Choca un cilindro invisible (la caja de un cono sería un cuadrado).
local function fir(at: Vector3, h: number, xr: Random)
	cyl(at, 0.09 * h, 0.22 * h, WOOD_DARK, M.Wood)
	cyl(at, 0.42 * h, 0.8 * h, PINE, M.SmoothPlastic, { Transparency = 1 })
	for k, t in FIR_TIERS do
		local y, len, w = t[1] * h, t[2] * h, t[3] * h
		cone(at + Vector3.new(0, y, 0), Vector3.yAxis, w, len, PINE:Lerp(PINE_LIGHT, (k - 1) / 3))
		local r = 0.4 * w + 0.01 * h -- a un quinto de la altura del piso, el cono mide 0,4·w de radio
		local n = math.max(4, math.floor(2 * math.pi * r / (0.13 * h)))
		local turn = xr:NextNumber(0, 2 * math.pi)
		for i = 1, n do
			local a = turn + i / n * 2 * math.pi
			local p = at + Vector3.new(math.cos(a) * r, y + 0.2 * len + xr:NextNumber(-0.03, 0.03) * h, math.sin(a) * r)
			if i % 2 == 0 then
				bulb(p, 0.032 * h)
			else
				sphere(p, 0.05 * h, BAUBLES[xr:NextInteger(1, #BAUBLES)], M.SmoothPlastic, { Reflectance = 0.15, CanCollide = false, CastShadow = false })
			end
		end
	end
	star(at + Vector3.new(0, 1.05 * h, 0), 0.09 * h, h > 20)
end

-- Regalo: caja de un color con cinta cruzada y lazo, un poco girada.
local function present(at: Vector3, xr: Random)
	local size = Vector3.new(xr:NextNumber(1.4, 2.6), xr:NextNumber(1.1, 2.2), xr:NextNumber(1.4, 2.6))
	local f = CFrame.new(at + Vector3.new(0, size.Y / 2, 0)) * CFrame.Angles(0, xr:NextNumber(0, math.pi), 0)
	local color = PAPER[xr:NextInteger(1, #PAPER)]
	local ribbon = if color == GOLD or color == CREAM then RED else GOLD
	piece(f, size, CFrame.identity, color)
	piece(f, Vector3.new(size.X + 0.06, size.Y + 0.06, 0.32), CFrame.identity, ribbon, M.Fabric, { CanCollide = false })
	piece(f, Vector3.new(0.32, size.Y + 0.06, size.Z + 0.06), CFrame.identity, ribbon, M.Fabric, { CanCollide = false })
	sphere((f * CFrame.new(0, size.Y / 2 + 0.2, 0)).Position, 0.6, ribbon, M.Fabric, { CanCollide = false, CastShadow = false })
end

-- Corona de hojas con lazo rojo, colgada de un poste por el lado que mira a `toward`.
local function wreath(at: Vector3, toward: Vector3)
	local f = CFrame.lookAt(at + toward * 0.32, at + toward * 2)
	for k = 1, 9 do
		local a = k / 9 * 2 * math.pi
		sphere((f * CFrame.new(math.cos(a) * 0.95, math.sin(a) * 0.95, 0)).Position, 0.78, PINE:Lerp(LEAF, (k % 3) * 0.2), M.Grass, { CanCollide = false, CastShadow = false })
	end
	sphere((f * CFrame.new(0, -0.95, -0.25)).Position, 0.42, RED, M.Fabric, { CanCollide = false, CastShadow = false })
	for _, s in { -1, 1 } do
		piece(f, Vector3.new(0.22, 0.75, 0.08), CFrame.new(s * 0.25, -1.35, -0.3) * CFrame.Angles(0, 0, s * 0.35), RED, M.Fabric, { CanCollide = false, CastShadow = false })
	end
end

-- Las cuatro copas de tree() (centro respecto al pie del tronco y radio, por tamaño de árbol).
local CROWNS = { { Vector3.new(0, 8.1, 0), 3.7 }, { Vector3.new(2.1, 6.7, 0.8), 2.6 }, { Vector3.new(-1.8, 7, -1.2), 2.8 }, { Vector3.new(0.4, 10.1, -0.6), 2.3 } }

local function christmas()
	local xr = Random.new(1225)
	-- los dos grandes, al este y al oeste (entre las mesas y las farolas), con regalos y un muñeco de nieve que mira
	-- hacia donde se aparece
	for _, s in { -1, 1 } do
		local at = Vector3.new(s * 56, FLOOR, 0)
		fir(at, 26, xr)
		for k = 1, 7 do
			local a = k / 7 * 2 * math.pi + xr:NextNumber(-0.3, 0.3)
			present(at + Vector3.new(math.cos(a), 0, math.sin(a)) * xr:NextNumber(4, 6), xr)
		end
		snowman(Vector3.new(s * 44, FLOOR, 4), Vector3.new(-s * 0.6, 0, 0.8))
	end
	-- pequeños a los lados de las salidas de los paseos (al norte no: allí están el cartel y el bombo)
	for _, xz in { { 80, -14 }, { 80, 14 }, { -80, -14 }, { -80, 14 }, { -14, 80 }, { 14, 80 } } do
		fir(Vector3.new(xz[1], 0, xz[2]), 14, xr)
	end
	for _, deg in PLAZA_LAMPS do
		local post = lampAt(deg)
		wreath(post + Vector3.new(0, 6.4, 0), Vector3.new(-post.X, 0, -post.Z).Unit)
	end
	-- bolas por fuera de las copas: cada una, donde su rayo desde el centro de la copa grande sale de la última copa
	local center = CROWNS[1][1]
	for _, t in ringTrees do
		for i = 1, 10 do
			local a, y = i / 10 * 2 * math.pi + xr:NextNumber(-0.2, 0.2), xr:NextNumber(-0.4, 0.6)
			local d = Vector3.new(math.cos(a) * math.sqrt(1 - y * y), y, math.sin(a) * math.sqrt(1 - y * y))
			local reach = 0
			for _, crown in CROWNS do
				local rel = crown[1] - center
				local b = d:Dot(rel)
				local disc = b * b - rel:Dot(rel) + crown[2] * crown[2]
				if disc >= 0 then
					reach = math.max(reach, b + math.sqrt(disc))
				end
			end
			sphere(t.at + (center + d * reach) * t.size, 1, BAUBLES[i % #BAUBLES + 1], M.SmoothPlastic, { Reflectance = 0.15, CanCollide = false, CastShadow = false })
		end
	end
end

-- ── Todo junto ──

local function plazaZones()
	-- sitios sin árboles del bosque (ver el final): {centro, radio}
	local avoid = {
		{ Vector3.zero, 100 }, { PARK, 100 }, { PEAK, 205 }, { CAVE, 196 }, { CAVE + Vector3.new(16, 0, 200), 22 },
		{ LAKE, LAKE_R + 30 }, { SALON, 44 }, { FIELD, 82 }, { CABLE_BASE, 28 }, { PICNIC, 50 }, { MAZE, MAZE_HALF * 1.42 + 4 }, { POND, 32 }, { BAND, 32 },
	}
	for _, deg in { 45, 135, 225, 315 } do -- los rincones de la plaza
		table.insert(avoid, { Vector3.new(math.cos(math.rad(deg)), 0, math.sin(math.rad(deg))) * BAY_AT, BAY_R + 4 })
	end
	for k = 1, 3 do
		table.insert(avoid, { CABLE_BASE + UPHILL * (k * 30), 22 }) -- bajo el cable, que aquí va bajo
	end
	for z = -110, -260, -30 do
		table.insert(avoid, { Vector3.new(0, 0, z), 16 }) -- las farolas y los bancos del camino del parque
	end
	local function post(at: Vector3, boards: { { any } })
		signpost(at, boards)
		table.insert(avoid, { at, 6 })
	end

	-- paseos de piedra desde la plaza, con postes indicadores en los cruces
	local X, Z = Vector3.xAxis, Vector3.zAxis
	trail(Vector3.new(0, 0, -73), Vector3.new(0, 0, PARK.Z + 34), 12)
	trail(Vector3.new(73, 0, 0), Vector3.new(SALON.X - 26, 0, 0), 12)
	local stepsEnd = CABLE_BASE - UPHILL * 20
	trail(Vector3.new(CABLE_BASE.X, 0, 0), Vector3.new(CABLE_BASE.X, 0, stepsEnd.Z), 12)
	trail(Vector3.new(stepsEnd.X, 0, stepsEnd.Z), Vector3.new(CABLE_BASE.X, 0, stepsEnd.Z), 12)
	trail(Vector3.new(CABLE_BASE.X, 0, POND.Z), Vector3.new(POND.X - 20, 0, POND.Z), 12)
	trail(Vector3.new(0, 0, 73), Vector3.new(0, 0, FIELD.Z - 38), 12)
	trail(Vector3.new(0, 0, MAZE.Z), Vector3.new(MAZE.X + MAZE_HALF, 0, MAZE.Z), 12)
	trail(Vector3.new(0, 0, PICNIC.Z), Vector3.new(PICNIC.X - 34, 0, PICNIC.Z), 12)
	trail(Vector3.new(-73, 0, 0), Vector3.new(CAVE.X, 0, 0), 12)
	trail(Vector3.new(BAND.X, 0, 0), Vector3.new(BAND.X, 0, BAND.Z + 18), 12)
	trail(Vector3.new(CAVE.X, 0, 0), Vector3.new(CAVE.X, 0, CAVE.Z + 192), 12)
	trail(Vector3.new(CAVE.X, 0, 0), Vector3.new(CAVE.X, 0, LAKE.Z - LAKE_R - 20), 12)
	post(Vector3.new(11, 0, -100), { { "NORIA Y PARQUE", -Z } })
	post(Vector3.new(90, 0, 11), { { "SALÓN DORADO", X }, { "TELEFÉRICO", X }, { "ESTANQUE", X } })
	post(Vector3.new(CABLE_BASE.X + 11, 0, 11), { { "TELEFÉRICO", -Z }, { "ESTANQUE", -Z }, { "SALÓN DORADO", X }, { "PLAZA", -X } })
	post(Vector3.new(CABLE_BASE.X + 11, 0, POND.Z + 11), { { "ESTANQUE", X }, { "TELEFÉRICO", -Z } })
	post(Vector3.new(11, 0, 92), { { "CAMPO DE FÚTBOL", Z }, { "LABERINTO", Z }, { "PICNIC", Z } })
	post(Vector3.new(-11, 0, MAZE.Z - 11), { { "LABERINTO", -X }, { "CAMPO DE FÚTBOL", Z } })
	post(Vector3.new(11, 0, PICNIC.Z - 11), { { "PICNIC", X }, { "CAMPO DE FÚTBOL", Z } })
	post(Vector3.new(-90, 0, -11), { { "KIOSCO", -X }, { "LAGO", -X }, { "CUEVA", -X } })
	post(Vector3.new(BAND.X + 11, 0, -11), { { "KIOSCO", -Z }, { "LAGO", -X }, { "PLAZA", X } })
	post(Vector3.new(CAVE.X + 11, 0, 11), { { "CUEVA", -Z }, { "LAGO", Z }, { "PLAZA", X } })

	plazaExtras()
	goldenBall(Vector3.new(-30, 0, -93)) -- detrás del cartel
	-- más sitios para las bolas doradas, por el bosque entre las zonas y en el rincón más escondido del laberinto (su
	-- casilla del noroeste, a 127 pasos de la entrada); cada semana tocan otros
	for _, xz in { { 60, -140 }, { -60, -160 }, { -200, -120 }, { -198, 57 }, { -120, 260 }, { 150, 170 },
		{ 130, 80 }, { 250, 90 }, { 220, -100 }, { 100, -230 }, { -100, -420 }, { 330, 150 } } do
		goldenGround(xz[1], xz[2])
	end
	park()
	peak()
	cave()
	lake()
	salon(SALON, -Vector3.xAxis)
	field(FIELD)
	picnicArea(PICNIC)
	maze(MAZE)
	duckPond(POND)
	bandstand(BAND)
	-- a dónde lleva la ventana LOBBIES (los de la cima y las zonas nuevas, en su sitio)
	zoneSpots.parque = CFrame.lookAt(PARK + Vector3.new(0, 3.5, 44), PARK + Vector3.new(0, 3.5, 0))
	zoneSpots.salon = CFrame.lookAt(SALON + Vector3.new(-40, 3.5, 0), SALON + Vector3.new(0, 3.5, 0))
	zoneSpots.teleferico = CFrame.lookAt(CABLE_BASE - UPHILL * 26 + Vector3.new(0, 3.5, 0), CABLE_BASE + Vector3.new(0, 3.5, 0))
	zoneSpots.cueva = CFrame.lookAt(Vector3.new(CAVE.X, 3.5, CAVE.Z + 200), Vector3.new(CAVE.X, 3.5, CAVE.Z))
	zoneSpots.lago = CFrame.lookAt(Vector3.new(LAKE.X + 8, 3.5, LAKE.Z - LAKE_R - 12), LAKE + Vector3.new(0, 3.5, 0))

	-- colinas en el borde (ninguna sobre la playa del lago) y un bosque entre las zonas (solo en hierba: ni
	-- caminos, ni arena, ni roca)
	hills(Vector3.zero, 34, 640, 720, M.Grass, function(at: Vector3): boolean
		return (at - LAKE).Magnitude < LAKE_R + 110
	end)
	grove(Vector3.zero, 120, 96, 640, avoid, function(at)
		tree(at, rng:NextNumber(1, 1.7), leafColor())
	end, function(material)
		return material == M.Grass
	end)
end

-- ───────────────────────── Construcción ─────────────────────────

local MAPS: { [string]: (any, Vector3) -> () } = { americano = feria, britanico = paseo, loteria = mexicana, bingo80 = lago }

local function build()
	for _, name in { "Baseplate", "SpawnLocation" } do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	lighting()
	plaza()
	plazaZones()
	if XMAS then
		christmas()
	end
	workspace:SetAttribute("Navidad", XMAS) -- la nieve de cada cliente (Ambient)
	for i = 2, #Bingo.LOBBIES do
		local info = Bingo.LOBBIES[i]
		if info.open then -- el mapa de un lobby cerrado no se construye (nadie puede ir)
			local make, at = MAPS[info.key], MAP_AT[info.key]
			assert(make and at, "falta el mapa del lobby " .. info.key)
			make(info, at)
		end
	end
	clearGrassUnderFloors(folder)
	-- medido: al arrancar el servidor, los rayos no ven el terreno hasta que pasa un paso de física
	local started = os.clock()
	repeat
		task.wait()
	until workspace:Raycast(Vector3.new(0, 150, 300), Vector3.new(0, -300, 0), groundParams) or os.clock() - started > 5
	for _, plant in groves do
		plant()
	end
	folder.Parent = workspace
end

build()

function World.spawnFor(key: string): CFrame
	return spawns[key] or CFrame.new(0, 10, 0)
end

-- El sitio de la plaza `key` (Bingo.ZONES) al que se viaja desde la ventana LOBBIES; nil si no existe.
function World.zoneSpot(key: string): CFrame?
	return if key == "plaza" then spawns.principal else zoneSpots[key]
end

-- Lleva al jugador a `spot`. Si está sentado, primero lo levanta: movido con la soldadura del asiento, se
-- llevaría el asiento (anclado) con él. Medido: movido en el mismo instante en que se levanta, su cliente lo
-- devolvía junto al asiento; con una espera corta llega bien.
function World.place(player: Player, spot: CFrame)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.SeatPart then
		local weld = humanoid.SeatPart:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		humanoid.Sit = false
		task.wait(0.2)
	end
	if character and character.Parent then
		character:PivotTo(spot)
	end
end

-- Bolas doradas de la semana: GOLDEN sitios sorteados con la semana como semilla (todos los servidores sacan los
-- mismos). Cada vez son bolas nuevas (Attractions las escucha por la etiqueta GoldenBall). Se salta un sitio en el
-- que la bola chocaría con algo sólido; en Studio se avisa, para corregirlo.
World.GOLDEN = 12
local goldenFolder: Folder? = nil
function World.placeGolden(week: number)
	if goldenFolder then
		goldenFolder:Destroy()
	end
	local holder = Instance.new("Folder")
	holder.Name = "BolasDoradas"
	holder.Parent = folder
	goldenFolder = holder
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { holder }
	local free = {}
	for i, at in goldenSpots do
		if at then
			table.insert(free, i)
		end
	end
	local pick, placed = Random.new(week), 0
	while placed < World.GOLDEN and #free > 0 do
		local i = table.remove(free, pick:NextInteger(1, #free))
		local spot = goldenSpots[i] :: Vector3
		local ball = sphere(spot + Vector3.new(0, 1.8, 0), 2.2, GOLD, M.Metal, {
			Name = "BolaDorada" .. i, CanCollide = false, Reflectance = 0.15, CastShadow = false, Parent = holder,
		})
		local blocked = nil
		for _, other in workspace:GetPartsInPart(ball, params) do
			if other.CanCollide and other.Transparency < 1 then
				blocked = other
				break
			end
		end
		if blocked then
			if game:GetService("RunService"):IsStudio() then
				warn("Bolas doradas: el sitio " .. i .. " choca con " .. blocked:GetFullName())
			end
			ball:Destroy()
		else
			particles(ball, {
				Name = "Brillo", Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(Color3.fromHex("#FFE9A8")),
				Rate = 3, Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(0.5, 1.5), Size = NumberSequence.new(0.5, 0),
				Transparency = NumberSequence.new(0.2, 1), SpreadAngle = Vector2.new(180, 180), LightEmission = 0.3,
			})
			ball:SetAttribute("GoldenBall", i)
			ball:SetAttribute("Amp", 0.4)
			ball:SetAttribute("Speed", 1.1)
			ball:SetAttribute("Phase", pick:NextNumber(0, 2 * math.pi))
			ball:AddTag("Bob")
			ball:AddTag("GoldenBall")
			placed += 1
		end
	end
end

-- Lo que pasa al cruzar un portal (lo pone Lobbies: unirse a ese lobby).
function World.setPortalHandler(handler: (Player, string) -> ())
	onPortal = handler
end

Players.PlayerRemoving:Connect(function(player)
	cooldown[player] = nil
end)

return World

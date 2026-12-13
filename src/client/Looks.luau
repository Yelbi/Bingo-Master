-- Lo que se ve de los objetos de la tienda: el sello de las casillas marcadas, con la animación de su rango, y el
-- aspecto del cartón con sus efectos. Lo usan los cartones (Hud) y la tienda (tarjetas y vista previa).
-- Las animaciones son tranquilas y van detrás de los números; con MENOS EFECTOS se esconden las partículas
-- (destellos, chispas, nieve, pétalos, burbujas y polvo) y el resto sigue.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Ui = require(script.Parent.Ui)

local Looks = {}
Looks.SPARKLE = "rbxassetid://75389480418905" -- destello blanco de cuatro puntas (assets/dibujos.py); se tiñe

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local GOLD = Color3.fromHex("#FFC53D")
local TAU = 2 * math.pi

-- Un solo bucle para todo lo animado, a 30 fotogramas por segundo: salta lo que no se ve y olvida lo destruido.
local live: { { inst: GuiObject, step: (number) -> () } } = {}
local calm, checked, last = false, 0, 0
-- Se ve si él y todo lo que lo contiene está visible, dentro de una pantalla encendida (los cartones ocultos entre
-- partidas no gastan nada). Lo ya mirado en este fotograma se recuerda: muchos comparten los mismos padres.
local seen: { [Instance]: boolean } = {}
local function shown(node: Instance?): boolean
	if not node then
		return false
	end
	local known = seen[node]
	if known == nil then
		if node:IsA("LayerCollector") then
			known = node.Enabled
		elseif node:IsA("GuiObject") and not node.Visible then
			known = false
		else
			known = shown(node.Parent)
		end
		seen[node] = known
	end
	return known
end
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	if #live == 0 or t - last < 1 / 30 then
		return
	end
	last = t
	if t - checked > 1 then
		checked = t
		local p = Ui.profile()
		calm = p ~= nil and p.settings ~= nil and p.settings.calm == true
	end
	table.clear(seen)
	for k = #live, 1, -1 do
		local a = live[k]
		if not a.inst.Parent then
			live[k] = live[#live] -- el cartón se rehízo: fuera de la lista
			live[#live] = nil
		elseif shown(a.inst) then
			a.step(t)
		end
	end
end)
local function animate(inst: GuiObject, step: (number) -> ())
	table.insert(live, { inst = inst, step = step })
end

-- Brillo que titila: 0 apagado, 1 encendido; uno cada `period` s, desfasado con `phase` (0..1).
local function glow(t: number, period: number, phase: number): number
	local w = math.max(0, math.sin((t / period + phase) * TAU))
	return w * w * w
end

local function sparkle(parent: Instance, pos: UDim2, size: UDim2, color: Color3?): ImageLabel
	return Ui.new("ImageLabel", {
		Name = "Destello", AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size, BackgroundTransparency = 1,
		Image = Looks.SPARKLE, ImageColor3 = color or WHITE, ImageTransparency = 1, Parent = parent,
	})
end

-- Sellos: anim → { moves = el dibujo se mueve, effects = lleva efectos (destellos, brillos, chispas), build =
-- función(sello, objeto, fase) que devuelve el paso de su animación }. Lo que añaden (destellos, chispas) se crea la
-- primera vez que el sello se ve: las casillas sin marcar no cargan nada.
local STAMP = {}

-- destellos en `points` (en escala del sello), de `size` y `color`
local function sparkles(img: GuiObject, points: { { number } }, size: number, color: Color3?): { ImageLabel }
	local list = {}
	for k, p in points do
		list[k] = sparkle(img, UDim2.fromScale(p[1], p[2]), UDim2.fromScale(size, size), color)
	end
	return list
end

-- los hace titilar uno tras otro
local function blink(list: { ImageLabel }, t: number, period: number, ph: number)
	for k, s in list do
		s.ImageTransparency = if calm then 1 else 1 - glow(t, period, ph + k / #list)
	end
end

-- un brillo que cruza de (x0, y0) a (x1, y1) en la primera parte de cada `period` s y luego descansa
local function cross(spark: ImageLabel, t: number, period: number, ph: number, x0: number, y0: number, x1: number, y1: number)
	local u = (t / period + ph) % 1
	local v = math.min(u / 0.45, 1)
	spark.Position = UDim2.fromScale(x0 + (x1 - x0) * v, y0 + (y1 - y0) * v)
	spark.ImageTransparency = if calm or u > 0.45 then 1 else 1 - 0.9 * math.sin(v * math.pi)
end

-- Épicos: efectos y el dibujo quieto.
STAMP.glint = { -- Diamante: suelta un destello arriba a la derecha
	effects = true,
	build = function(img, _item, ph)
		local spark
		return function(t)
			spark = spark or sparkle(img, UDim2.fromScale(0.76, 0.24), UDim2.fromScale(0.42, 0.42))
			spark.ImageTransparency = if calm then 1 else 1 - glow(t, 2.6, ph)
			spark.Rotation = (t * 40) % 360
		end
	end,
}

STAMP.shine = { -- Arcoíris: lo cruza un brillo en diagonal
	effects = true,
	build = function(img, _item, ph)
		local spark
		return function(t)
			spark = spark or sparkle(img, UDim2.fromScale(0.2, 0.8), UDim2.fromScale(0.36, 0.36))
			cross(spark, t, 3.2, ph, 0.18, 0.82, 0.82, 0.18)
		end
	end,
}

STAMP.bubble = { -- Burbuja: sus reflejos brillan y cambian de color despacio, como el arcoíris
	effects = true,
	build = function(img, _item, ph)
		local sparks
		return function(t)
			sparks = sparks or sparkles(img, { { 0.3, 0.24 }, { 0.88, 0.46 }, { 0.52, 0.88 } }, 0.3)
			blink(sparks, t, 2.8, ph)
			for k, s in sparks do
				s.ImageColor3 = Color3.fromHSV((t * 0.08 + k / 3) % 1, 0.35, 1)
			end
		end
	end,
}

STAMP.frost = { -- Copo de Navidad: destellos helados en sus seis puntas
	effects = true,
	build = function(img, _item, ph)
		local sparks
		return function(t)
			if not sparks then
				local points = {}
				for k = 0, 5 do
					local a = math.rad(-90 + 60 * k)
					points[k + 1] = { 0.5 + 0.4 * math.cos(a), 0.5 + 0.4 * math.sin(a) }
				end
				sparks = sparkles(img, points, 0.24, Color3.fromHex("#E2F8FF"))
			end
			blink(sparks, t, 3, ph)
		end
	end,
}

STAMP.trophy = { -- Trofeo: un brillo que cruza la copa y destellos en su borde
	effects = true,
	build = function(img, _item, ph)
		local shine, sparks
		return function(t)
			if not shine then
				shine = sparkle(img, UDim2.fromScale(0.3, 0.62), UDim2.fromScale(0.34, 0.34))
				sparks = sparkles(img, { { 0.18, 0.12 }, { 0.84, 0.14 } }, 0.26, Color3.fromHex("#FFF1B0"))
			end
			cross(shine, t, 3.4, ph, 0.3, 0.62, 0.72, 0.2)
			blink(sparks, t, 2.6, ph)
		end
	end,
}

-- Míticos y legendarios: efectos y el dibujo se mueve.

STAMP.aurora = { -- se mece y titilan estrellas alrededor
	moves = true, effects = true,
	build = function(img, _item, ph)
		local sparks
		return function(t)
			if not sparks then
				sparks = {}
				for k, p in { { 0.16, 0.2 }, { 0.86, 0.34 }, { 0.28, 0.86 }, { 0.8, 0.82 } } do
					sparks[k] = sparkle(img, UDim2.fromScale(p[1], p[2]), UDim2.fromScale(0.24, 0.24), if k % 2 == 0 then Color3.fromHex("#B8FFE6") else WHITE)
				end
			end
			img.Rotation = 5 * math.sin(t * 1.1 + ph * TAU)
			for k, s in sparks do
				s.ImageTransparency = if calm then 1 else 1 - glow(t, 3, ph + k / 4)
			end
		end
	end,
}

STAMP.flame = { -- late como una llama y suben chispas
	moves = true, effects = true,
	build = function(img, _item, ph)
		local scale, sparks
		return function(t)
			if not scale then
				scale = Ui.scaleOf(img)
				sparks = {}
				for k = 1, 3 do
					sparks[k] = sparkle(img, UDim2.fromScale(0.5, 0.9), UDim2.fromScale(0.2, 0.2), if k == 2 then Color3.fromHex("#FFE27A") else Color3.fromHex("#FFAA4A"))
				end
			end
			scale.Scale = 1 + 0.035 * math.sin(t * 5.3 + ph * TAU) + 0.018 * math.sin(t * 8.7)
			for k, s in sparks do
				local u = (t / 1.8 + ph + k / 3) % 1
				s.Position = UDim2.fromScale(0.22 + 0.28 * (k - 1) + 0.05 * math.sin(u * 7), 0.92 - 0.86 * u)
				s.ImageTransparency = if calm then 1 else 1 - 0.85 * math.sin(u * math.pi)
			end
		end
	end,
}

STAMP.crystal = { -- gira despacio con destellos en las puntas (los hijos giran con el sello)
	moves = true, effects = true,
	build = function(img, _item, ph)
		local sparks
		return function(t)
			if not sparks then
				sparks = {}
				for k = 0, 4 do
					local a = math.rad(-90 + 72 * k)
					sparks[k + 1] = sparkle(img, UDim2.fromScale(0.5 + 0.45 * math.cos(a), 0.5 + 0.45 * math.sin(a)), UDim2.fromScale(0.26, 0.26))
				end
			end
			img.Rotation = (t * 14 + ph * 360) % 360
			for k, s in sparks do
				s.ImageTransparency = if calm then 1 else 1 - glow(t, 3.2, ph + k / 5)
			end
		end
	end,
}

STAMP.comet = { -- Cometa: va y viene por su camino y suelta chispas por la cola (abajo a la izquierda)
	moves = true, effects = true,
	build = function(img, _item, ph)
		local sparks
		return function(t)
			sparks = sparks or sparkles(img, { { 0.4, 0.6 }, { 0.4, 0.6 }, { 0.4, 0.6 } }, 0.22, Color3.fromHex("#E2F8FF"))
			local s = 0.035 * math.sin(t * 1.4 + ph * TAU)
			img.Position = UDim2.fromScale(0.5 + 0.71 * s, 0.5 - 0.7 * s)
			for k, spark in sparks do
				local u = (t / 1.6 + ph + k / 3) % 1
				spark.Position = UDim2.fromScale(0.44 - 0.32 * u + 0.03 * math.sin(u * 9 + k), 0.58 + 0.3 * u)
				spark.Size = UDim2.fromScale(0.22 - 0.1 * u, 0.22 - 0.1 * u)
				spark.ImageTransparency = if calm then 1 else 1 - 0.85 * math.sin(u * math.pi)
			end
		end
	end,
}

STAMP.supernova = { -- rayos que giran al revés, el sol que late y chispas que dan vueltas
	moves = true, effects = true,
	build = function(img, item, ph)
		local core, scale, sparks
		return function(t)
			if not core then
				core = Ui.image("rbxassetid://" .. item.stamp, 0.64, { Parent = img })
				scale = Ui.scaleOf(core)
				sparks = {}
				for k = 0, 2 do
					local a = k * TAU / 3
					sparks[k + 1] = sparkle(img, UDim2.fromScale(0.5 + 0.43 * math.cos(a), 0.5 + 0.43 * math.sin(a)), UDim2.fromScale(0.22, 0.22), Color3.fromHex("#FFF1B0"))
				end
			end
			img.Rotation = -(t * 14 + ph * 360) % 360
			core.Rotation = -img.Rotation -- el sol no gira: solo los rayos
			scale.Scale = 1 + 0.05 * math.sin(t * 2 + ph * TAU)
			for k, s in sparks do
				s.ImageTransparency = if calm then 1 else 1 - (0.3 + 0.7 * glow(t, 2, ph + k / 3))
			end
		end
	end,
}

STAMP.crown = { -- Corona: se mece, titilan sus puntas y la cruza un brillo
	moves = true, effects = true,
	build = function(img, _item, ph)
		local sparks, shine
		return function(t)
			if not sparks then
				sparks = sparkles(img, { { 0.12, 0.24 }, { 0.5, 0.08 }, { 0.88, 0.24 } }, 0.3, Color3.fromHex("#FFF1B0"))
				shine = sparkle(img, UDim2.fromScale(0.26, 0.78), UDim2.fromScale(0.34, 0.34))
			end
			img.Rotation = 6 * math.sin(t * 1.3 + ph * TAU)
			blink(sparks, t, 2.4, ph)
			cross(shine, t, 3.6, ph + 0.3, 0.26, 0.78, 0.74, 0.34)
		end
	end,
}

STAMP.galaxy = { -- Galaxia: gira despacio y titilan estrellas a su alrededor, que giran con ella
	moves = true, effects = true,
	build = function(img, _item, ph)
		local sparks
		return function(t)
			if not sparks then
				local points = {}
				for k = 0, 4 do
					local a = math.rad(-60 + 72 * k)
					points[k + 1] = { 0.5 + 0.42 * math.cos(a), 0.5 + 0.42 * math.sin(a) }
				end
				sparks = sparkles(img, points, 0.22, Color3.fromHex("#E6D8FF"))
			end
			img.Rotation = (t * 16 + ph * 360) % 360
			blink(sparks, t, 2.8, ph)
		end
	end,
}

STAMP.master = { -- Bola Maestra: se mece, una corona de estrellas le da vueltas y la cruza un brillo
	moves = true, effects = true,
	build = function(img, _item, ph)
		local ring, shine
		return function(t)
			if not ring then
				ring = sparkles(img, table.create(5, { 0.5, 0.5 }), 0.2, Color3.fromHex("#FFF1B0"))
				shine = sparkle(img, UDim2.fromScale(0.32, 0.66), UDim2.fromScale(0.34, 0.34))
			end
			img.Rotation = 5 * math.sin(t * 1.2 + ph * TAU)
			for k, s in ring do
				local a = t * 0.7 + k * TAU / #ring
				s.Position = UDim2.fromScale(0.5 + 0.42 * math.cos(a), 0.48 + 0.42 * math.sin(a))
				s.ImageTransparency = if calm then 1 else 1 - (0.35 + 0.65 * glow(t, 2.2, ph + k / #ring))
			end
			cross(shine, t, 3.4, ph + 0.5, 0.32, 0.66, 0.68, 0.3)
		end
	end,
}

-- Sello del marcador `item` dentro de `parent`: su dibujo, casi tan grande como la casilla, con su animación.
local STAMP_SIZE = 0.92
function Looks.stamp(item, parent: Instance, visible: boolean?): ImageLabel
	local stamp = Ui.image("rbxassetid://" .. (item.rays or item.stamp), STAMP_SIZE, { Visible = visible ~= false, Parent = parent })
	local look = item.anim and STAMP[item.anim]
	if look then
		animate(stamp, look.build(stamp, item, math.random()))
	end
	return stamp
end

-- Color del número sobre el sello: oscuro sobre los colores claros, blanco sobre los fuertes.
function Looks.markText(item, ink: Color3): Color3
	local c = Color3.fromHex(item.color)
	local light = 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
	return if light > 0.55 then ink else WHITE
end
-- El sello cae sobre la casilla (host) con una onda del color del marcador: en la partida y en la vista previa.
-- Cae cambiando su tamaño, no su UIScale: el UIScale es de los que laten (STAMP.flame).
function Looks.stampIn(stamp: ImageLabel, host: GuiObject, item)
	stamp.Size = UDim2.fromScale(STAMP_SIZE * 1.8, STAMP_SIZE * 1.8)
	Ui.tween(stamp, { Size = UDim2.fromScale(STAMP_SIZE, STAMP_SIZE) }, 0.3, Enum.EasingStyle.Back)
	local look = item.anim and STAMP[item.anim]
	if not (look and look.moves) then -- los que se mueven ya giran o se mecen solos
		stamp.Rotation = math.random(-25, 25)
		Ui.tween(stamp, { Rotation = 0 }, 0.3, Enum.EasingStyle.Back)
	end
	local ring = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.9),
		BackgroundTransparency = 1, ZIndex = 4, Parent = host,
	}, { Ui.round(), Ui.new("UIStroke", { Color = Color3.fromHex(item.color), Thickness = 3 }) })
	Ui.tween(ring, { Size = UDim2.fromScale(1.9, 1.9) }, 0.38)
	Ui.tween(ring:FindFirstChildOfClass("UIStroke") :: UIStroke, { Transparency = 1 }, 0.38)
	task.delay(0.4, ring.Destroy, ring)
end

-- Marcador y cartón equipados (con los de inicio si el perfil no ha llegado).
function Looks.dauber(profile: any?)
	local id = profile and profile.equipped and profile.equipped.dauber
	return Catalog.itemById[id or ""] or Catalog.itemById.dauber_classic
end

-- Colores y efectos de un cartón de la tienda.
function Looks.theme(item)
	local cell, panel = Color3.fromHex(item.cell), Color3.fromHex(item.panel)
	return {
		panel = panel, cell = cell, ink = Color3.fromHex(item.ink), blank = cell:Lerp(panel, 0.14),
		fx = item.fx, corner = item.corner, gem = item.gem and Color3.fromHex(item.gem), rarity = item.rarity,
	}
end

function Looks.card(profile: any?)
	local id = profile and profile.equipped and profile.equipped.card
	return Looks.theme(Catalog.itemById[id or ""] or Catalog.itemById.card_night)
end

-- Muestra de un marcador (una casilla sellada, 100×100) o de un cartón (seis casillas con su aspecto, 152×104),
-- centrada en `parent`: la de las tarjetas de la tienda y, con un UIScale, la de la ventana NIVELES.
function Looks.sample(item, parent: Instance): Frame
	local center = { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = parent }
	if item.kind == "dauber" then
		center.Size, center.BackgroundColor3 = UDim2.fromOffset(100, 100), Ui.C.cell
		local cell = Ui.new("Frame", center, { Ui.corner(14) })
		Looks.stamp(item, cell)
		Ui.label({ Text = "27", FontFace = Ui.F.number, TextSize = 40, TextColor3 = Looks.markText(item, Ui.C.ink), Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = cell })
		return cell
	end
	local theme = Looks.theme(item)
	center.Size = UDim2.fromOffset(152, 104)
	local mini = Ui.new("Frame", center, { Ui.corner(12) })
	Looks.dressCard(mini, theme, theme.cell, 12) -- igual que en la partida: borde del rango, dibujo de la esquina y animación
	local numbers = { 7, 23, 41, 12, 58, 69 }
	for k = 0, 5 do
		Ui.label({
			Text = tostring(numbers[k + 1]), FontFace = Ui.F.number, TextSize = 17, TextColor3 = theme.ink, BackgroundTransparency = 0, BackgroundColor3 = theme.cell, ZIndex = 2,
			Position = UDim2.fromOffset(9 + (k % 3) * 46, 9 + (k // 3) * 46), Size = UDim2.fromOffset(42, 42), Parent = mini,
		}, { Ui.corner(8) })
	end
	return mini
end

-- Cartones: fx → { moves, effects (como en los sellos), colores del fondo, color del borde y una función que añade sus
-- efectos }. Las partículas van en una capa por debajo de las casillas: se ven en los márgenes y entre casilla y casilla.
local function layer(frame: GuiObject): Frame
	return Ui.new("Frame", { Name = "Efectos", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 1, Parent = frame })
end

local function dot(parent: Instance, size: number, color: Color3, transparency: number?): Frame
	return Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundColor3 = color,
		BackgroundTransparency = transparency or 0, BorderSizePixel = 0, Parent = parent,
	}, { Ui.round() })
end

-- destellos quietos que titilan, repartidos por el cartón
local function twinkles(frame: GuiObject, fx: Frame, n: number, color: Color3, size: number)
	local list = {}
	for k = 1, n do
		list[k] = sparkle(fx, UDim2.fromScale(math.random(5, 95) / 100, math.random(5, 95) / 100), UDim2.fromOffset(size, size), color)
	end
	local ph = math.random()
	animate(frame, function(t)
		fx.Visible = not calm
		for k, s in list do
			s.ImageTransparency = 1 - glow(t, 3, ph + k / n)
		end
	end)
end

-- el borde de colores que gira despacio (el degradado del borde de Ui.surface)
local function turningBorder(frame: GuiObject, stroke: UIStroke, colors: { Color3 }, speed: number)
	local g = stroke:FindFirstChildOfClass("UIGradient")
	if not g then
		return
	end
	local keys = {}
	for k, c in colors do
		keys[k] = ColorSequenceKeypoint.new((k - 1) / (#colors - 1), c)
	end
	g.Color = ColorSequence.new(keys)
	g.Transparency = NumberSequence.new(0)
	stroke.Thickness = 2.5
	animate(frame, function(t)
		g.Rotation = (t * speed) % 360
	end)
end

local CARD = {}

CARD.stars = { -- Medianoche: estrellas quietas
	build = function(frame)
		local fx = layer(frame)
		for k = 1, 12 do
			local d = dot(fx, if k % 4 == 0 then 3 else 2, WHITE, 0.25 + (k % 3) * 0.2)
			d.Position = UDim2.fromScale(((k * 37) % 97) / 100 + 0.02, ((k * 53) % 89) / 100 + 0.05)
		end
	end,
}

CARD.gem = { -- Rubí y Esmeralda: la gema en la esquina y un brillo que lo cruza despacio
	effects = true,
	border = function(theme)
		return theme.gem
	end,
	build = function(frame, theme)
		Ui.shine(frame, 5.5, 0.8)
		local holder = Ui.gem(18, { Position = UDim2.new(1, -11, 0, -7), Parent = frame })
		holder.ZIndex = 4
		local stone = holder:FindFirstChildOfClass("Frame")
		if stone then
			stone.BackgroundColor3 = theme.gem
			stone.ZIndex = 4
			local edge = stone:FindFirstChildOfClass("UIStroke")
			if edge then
				edge.Color = theme.gem:Lerp(BLACK, 0.45)
			end
		end
	end,
}

CARD.gold = { -- Oro: brillo que lo cruza y destellos dorados
	effects = true,
	border = function()
		return GOLD
	end,
	build = function(frame)
		Ui.shine(frame, 4.5, 0.8)
		twinkles(frame, layer(frame), 6, Color3.fromHex("#FFE58A"), 14)
	end,
}

CARD.xmas = { -- Navidad: borde dorado, el pino (corner) y nieve que cae despacio
	effects = true,
	border = function()
		return GOLD
	end,
	build = function(frame)
		local fx = layer(frame)
		local flakes = {}
		for k = 1, 14 do
			flakes[k] = { dot(fx, 3 + k % 3, WHITE, 0.15), (k * 0.137) % 1, (k * 0.071) % 1 }
		end
		animate(frame, function(t)
			fx.Visible = not calm
			for _, f in flakes do
				local u = (t * 0.06 + f[2]) % 1
				f[1].Position = UDim2.fromScale(f[3] + 0.02 * math.sin(t * 0.8 + f[2] * TAU), u * 1.1 - 0.05)
			end
		end)
	end,
}

CARD.aurora = { -- Aurora Boreal: luces que ondulan despacio y estrellas que titilan
	moves = true, effects = true,
	colors = { Color3.fromHex("#16296A"), Color3.fromHex("#070C26") },
	border = function()
		return Color3.fromHex("#7DFFC8")
	end,
	build = function(frame)
		local fx = layer(frame)
		local bands = {}
		for k, spec in {
			{ Color3.fromHex("#7DFFC8"), Color3.fromHex("#3FE0E8"), 0.32 },
			{ Color3.fromHex("#3FE0E8"), Color3.fromHex("#B48CFF"), 0.62 },
		} do
			local band = Ui.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, spec[3]), Size = UDim2.fromScale(1.6, 0.5),
				BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = fx,
			})
			bands[k] = {
				band = band,
				y = spec[3],
				gradient = Ui.new("UIGradient", {
					Color = ColorSequence.new(spec[1], spec[2]), Rotation = 90,
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1),
					}),
					Parent = band,
				}),
			}
		end
		twinkles(frame, layer(frame), 8, WHITE, 10)
		animate(frame, function(t)
			for k, b in bands do
				b.band.Rotation = -12 + 8 * math.sin(t * 0.23 + k * 2)
				b.band.Position = UDim2.fromScale(0.5 + 0.08 * math.sin(t * 0.31 + k), b.y)
				b.gradient.Offset = Vector2.new(0, 0.12 * math.sin(t * 0.4 + k * 1.7))
			end
		end)
	end,
}

CARD.sakura = { -- Jardín de Cerezos: flores en la esquina (corner) que se mecen y pétalos que caen en diagonal
	moves = true, effects = true,
	colors = { Color3.fromHex("#D77DA0"), Color3.fromHex("#7A2C4F") },
	border = function()
		return Color3.fromHex("#FFD6E7")
	end,
	build = function(frame)
		local branch = frame:FindFirstChild("Esquina") :: ImageLabel?
		local fx = layer(frame)
		local petals = {}
		for k = 1, 10 do
			local p = Ui.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(8, 5), BackgroundColor3 = Color3.fromHex("#FFC1D9"),
				BackgroundTransparency = 0.1, BorderSizePixel = 0, Parent = fx,
			}, { Ui.new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
			petals[k] = { p, (k * 0.113) % 1, (k * 0.29) % 1 }
		end
		animate(frame, function(t)
			if branch then
				branch.Rotation = 7 * math.sin(t * 0.9)
			end
			fx.Visible = not calm
			for k, p in petals do
				local u = (t * 0.055 + p[2]) % 1
				p[1].Position = UDim2.fromScale((p[3] + u * 0.35) % 1.1 - 0.05, u * 1.1 - 0.05)
				p[1].Rotation = (t * (if k % 2 == 0 then 50 else -40) + p[2] * 360) % 360
			end
		end)
	end,
}

CARD.sea = { -- Fondo del Mar: rayos de luz que se mueven, burbujas que suben y el pez (corner)
	moves = true, effects = true,
	colors = { Color3.fromHex("#0A5A8C"), Color3.fromHex("#03182E") },
	border = function()
		return Color3.fromHex("#7FD8FF")
	end,
	build = function(frame)
		local fx = layer(frame)
		local rays, bubbles = {}, {}
		for k = 1, 3 do
			rays[k] = Ui.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.32 * k - 0.1, -0.15), Size = UDim2.fromScale(0.14, 1.5),
				BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = fx,
			}, { Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.72, 1) }) })
		end
		local foam = layer(frame) -- las burbujas, aparte: MENOS EFECTOS las esconde y deja la luz
		for k = 1, 10 do
			local b = Ui.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(4 + k % 4 * 2, 4 + k % 4 * 2), BackgroundColor3 = WHITE,
				BackgroundTransparency = 0.85, BorderSizePixel = 0, Parent = foam,
			}, { Ui.round(), Ui.new("UIStroke", { Color = WHITE, Transparency = 0.35, Thickness = 1 }) })
			bubbles[k] = { b, (k * 0.173) % 1, (k * 0.31 + 0.05) % 0.9 + 0.05 }
		end
		animate(frame, function(t)
			for k, r in rays do
				r.Rotation = 16 + 7 * math.sin(t * 0.35 + k * 1.9)
			end
			foam.Visible = not calm
			for _, b in bubbles do
				local u = (t * 0.07 + b[2]) % 1
				b[1].Position = UDim2.fromScale(b[3] + 0.015 * math.sin(t * 2 + b[2] * TAU), 1.05 - u * 1.1)
			end
		end)
	end,
}

CARD.vip = { -- Neón VIP: borde de colores que gira despacio y destellos
	moves = true, effects = true,
	build = function(frame, _theme, stroke)
		turningBorder(frame, stroke, { Color3.fromHex("#9B6BFF"), Color3.fromHex("#FF6FA8"), GOLD, Color3.fromHex("#5FE3FF"), Color3.fromHex("#9B6BFF") }, 40)
		twinkles(frame, layer(frame), 6, Color3.fromHex("#E6D8FF"), 12)
	end,
}

CARD.diamond = { -- Diamante: cristal turquesa, borde helado que gira, brillo, la gema y destellos
	moves = true, effects = true,
	colors = { Color3.fromHex("#2A8FA8"), Color3.fromHex("#06222E") },
	border = function()
		return Color3.fromHex("#B8F6FF")
	end,
	build = function(frame, _theme, stroke)
		turningBorder(frame, stroke, { Color3.fromHex("#B8F6FF"), WHITE, Color3.fromHex("#5FD3F0"), Color3.fromHex("#B8F6FF") }, 34)
		Ui.shine(frame, 4.5, 0.78)
		Ui.gem(18, { Position = UDim2.new(1, -11, 0, -7), Parent = frame }).ZIndex = 4
		twinkles(frame, layer(frame), 5, WHITE, 12)
	end,
}

CARD.royal = { -- Corona Real: granate y oro, borde dorado que gira, la corona (corner), polvo de oro y un brillo
	moves = true, effects = true,
	colors = { Color3.fromHex("#8E1E40"), Color3.fromHex("#3A0614") },
	build = function(frame, _theme, stroke)
		turningBorder(frame, stroke, { GOLD, Color3.fromHex("#FFF3C4"), Color3.fromHex("#C98A00"), GOLD }, 30)
		Ui.shine(frame, 5, 0.8)
		local fx = layer(frame)
		local dust = {}
		for k = 1, 12 do
			dust[k] = { dot(fx, 2 + k % 2, Color3.fromHex("#FFE08A")), (k * 0.157) % 1, (k * 0.083) % 1 }
		end
		animate(frame, function(t)
			fx.Visible = not calm
			for _, d in dust do
				local u = (t * 0.045 + d[2]) % 1
				d[1].Position = UDim2.fromScale(d[3] + 0.03 * math.sin(t * 0.7 + d[2] * TAU), 1.02 - u * 1.04)
				d[1].BackgroundTransparency = 0.15 + 0.85 * u
			end
		end)
	end,
}

CARD.party = { -- Fiesta: serpentinas en la esquina (corner), destellos de colores y un brillo que lo cruza
	effects = true,
	border = function()
		return Color3.fromHex("#FF9AD8")
	end,
	build = function(frame)
		Ui.shine(frame, 5, 0.8)
		local fx = layer(frame)
		for _, hex in { "#FF9AD8", "#FFE07A", "#8FE3FF", "#B8F08A" } do
			twinkles(frame, fx, 2, Color3.fromHex(hex), 13)
		end
	end,
}

-- número de 0 a 1 que sale igual para la misma vuelta `n` (dónde y de qué color estalla cada cohete o estrella fugaz)
local function chance(n: number, k: number): number
	return (math.sin(n * 12.9898 + k * 78.233) * 43758.5453) % 1
end

CARD.fireworks = { -- Fuegos Artificiales: luces que barren el cielo, y cohetes que suben y estallan en colores suaves
	moves = true, effects = true,
	colors = { Color3.fromHex("#22296A"), Color3.fromHex("#070A24") },
	border = function()
		return Color3.fromHex("#FFD27A")
	end,
	build = function(frame)
		local sky = layer(frame) -- las luces siguen con MENOS EFECTOS; los cohetes, aparte, se esconden
		local beams = {}
		for k = 1, 2 do
			local pivot = Ui.new("Frame", { -- gira sobre su centro, que es el pie del haz de luz
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.1 + 0.8 * (k - 1), 1.02), Size = UDim2.fromScale(2.4, 2.4),
				SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundTransparency = 1, Parent = sky,
			})
			Ui.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.06, 0.5),
				BackgroundColor3 = Color3.fromHex("#FFF1D6"), BorderSizePixel = 0, Parent = pivot,
			}, { Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.74) }) })
			beams[k] = pivot
		end
		local fx = layer(frame)
		local rockets = {}
		for k = 1, 3 do
			local head = dot(fx, 4, Color3.fromHex("#FFF1D6"))
			Ui.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.6), Size = UDim2.fromOffset(2, 12),
				BackgroundColor3 = Color3.fromHex("#FFF1D6"), BorderSizePixel = 0, Parent = head,
			}, { Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.3, 1) }) })
			local sparks = {}
			for j = 1, 8 do
				sparks[j] = dot(fx, 4, WHITE)
			end
			rockets[k] = { head = head, sparks = sparks }
		end
		local colors = {
			Color3.fromHex("#FF9AB8"), Color3.fromHex("#FFD27A"), Color3.fromHex("#8FD8FF"), Color3.fromHex("#B8F08A"), Color3.fromHex("#C9A8FF"),
		}
		animate(frame, function(t)
			for k, b in beams do
				b.Rotation = (if k == 1 then 22 else -22) + 18 * math.sin(t * 0.35 + k * 2.1)
			end
			fx.Visible = not calm
			local h = fx.AbsoluteSize.Y
			for k, r in rockets do
				local turn = t / 3.4 + k / 3
				local n, u = math.floor(turn), turn % 1
				local x, top = 0.12 + 0.76 * chance(n, k), 0.18 + 0.22 * chance(n, k + 5)
				local rising = u < 0.4
				r.head.Visible = rising
				if rising then
					r.head.Position = UDim2.fromScale(x, 1.05 - (1.05 - top) * (1 - (1 - u / 0.4) ^ 2))
				end
				local v = math.clamp((u - 0.4) / 0.45, 0, 1) -- el estallido: se abre, cae un poco y se apaga
				local spread = 0.2 * h * (1 - (1 - v) ^ 3)
				for j, s in r.sparks do
					local a = j * TAU / #r.sparks
					s.Visible = not rising and v < 1
					s.Position = UDim2.new(x, spread * math.cos(a), top, spread * math.sin(a) + 0.06 * h * v * v)
					s.BackgroundColor3 = colors[n % #colors + 1]
					s.BackgroundTransparency = v
				end
			end
		end)
	end,
}

CARD.cosmos = { -- Cosmos: una galaxia que gira detrás de las casillas, el planeta (corner), estrellas fugaces y un borde que gira
	moves = true, effects = true,
	colors = { Color3.fromHex("#2A1868"), Color3.fromHex("#0A0622") },
	build = function(frame, _theme, stroke)
		turningBorder(frame, stroke, { Color3.fromHex("#9B6BFF"), Color3.fromHex("#5FE3FF"), Color3.fromHex("#FF9AD8"), Color3.fromHex("#9B6BFF") }, 26)
		local galaxy = Ui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.3, 1.3),
			SizeConstraint = Enum.SizeConstraint.RelativeXX, BackgroundTransparency = 1, Parent = layer(frame),
		})
		local core = dot(galaxy, 0, Color3.fromHex("#C9B8FF"), 0.72)
		core.Position, core.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.16, 0.16)
		for arm = 0, 1 do -- dos brazos en espiral
			for k = 1, 16 do
				local r, a = 0.05 + k * 0.02, arm * math.pi + k * 0.36
				local d = dot(galaxy, if k % 5 == 0 then 4 else 2 + k % 2, if k % 3 == 0 then Color3.fromHex("#8FE3FF") elseif k % 3 == 1 then Color3.fromHex("#C9B8FF") else WHITE, 0.1 + k * 0.03)
				d.Position = UDim2.fromScale(0.5 + r * math.cos(a), 0.5 + r * math.sin(a))
			end
		end
		local fx = layer(frame)
		local stars = {}
		for k = 1, 2 do
			stars[k] = Ui.new("Frame", {
				AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(46, 2), Rotation = 30, BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = fx,
			}, { Ui.new("UIGradient", { Transparency = NumberSequence.new(1, 0) }) })
		end
		animate(frame, function(t)
			galaxy.Rotation = (t * 6) % 360
			fx.Visible = not calm
			local h = fx.AbsoluteSize.Y
			for k, s in stars do
				local turn = t / 5 + k / 2
				local n, u = math.floor(turn), turn % 1
				local v = u / 0.22 -- cruza en la primera parte de la vuelta y luego descansa
				s.Visible = v < 1
				s.Position = UDim2.new(0.08 + 0.55 * chance(n, k), 0.9 * h * v * 0.87, -0.05 + 0.3 * chance(n, k + 3), 0.9 * h * v * 0.5)
				s.BackgroundTransparency = v * v
			end
		end)
	end,
}

-- Viste el fondo de un cartón: degradado del color del tema (más claro arriba), borde de `accent` que se apaga
-- hacia abajo y un brillo fino arriba; desde RARO, un borde interior fino y el dibujo de la esquina; y los
-- efectos de su fx.
function Looks.dressCard(frame: GuiObject, theme, accent: Color3, radius: number)
	local fx = theme.fx and CARD[theme.fx]
	local colors = fx and fx.colors
	local top = if colors then colors[1] else theme.panel:Lerp(WHITE, 0.1)
	local bottom = if colors then colors[2] else theme.panel:Lerp(BLACK, 0.3)
	local stroke = Ui.surface(frame, if fx and fx.border then fx.border(theme) else accent, top, bottom, radius)
	local rank = Catalog.rarity[theme.rarity or ""]
	if rank and rank.index >= 2 then
		Ui.new("Frame", {
			Name = "Borde", Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), BackgroundTransparency = 1, ZIndex = 1, Parent = frame,
		}, { Ui.corner(math.max(2, radius - 3)), Ui.new("UIStroke", { Color = WHITE, Transparency = 0.72, Thickness = 1 }) })
	end
	if theme.corner then
		Ui.image("rbxassetid://" .. theme.corner, 1, { Name = "Esquina", Position = UDim2.new(1, -4, 0, 2), Size = UDim2.fromOffset(30, 30), ZIndex = 4, Parent = frame })
	end
	if fx then
		fx.build(frame, theme, stroke)
	end
end

-- Títulos: una placa con el texto, con el aspecto de su rango. TITLE[rango] = { moves, effects (como en los sellos),
-- text = color del texto o gradient = colores del degradado del texto, back y border = fondo y borde de la placa, crown =
-- lleva la corona, build = función(placa, texto, alto, fase) que devuelve el paso de su animación }.
local TITLE = {}

-- destellos en las esquinas de la placa (de `size` px), por encima del texto
-- Van en una capa aparte de la placa: dentro de la fila (con su UIListLayout) se pondrían en fila con el texto.
local function plateSparks(plate: GuiObject, points: { { number } }, size: number, color: Color3?): { ImageLabel }
	local layer = plate:FindFirstChild("Brillos")
		or Ui.new("Frame", { Name = "Brillos", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = plate })
	local list = {}
	for k, p in points do
		local s = sparkle(layer, UDim2.fromScale(p[1], p[2]), UDim2.fromOffset(size, size), color)
		s.ZIndex = 3
		list[k] = s
	end
	return list
end

TITLE.normal = { text = Color3.fromHex("#EEF1FF") } -- el texto limpio, con un contorno fino para leerse sobre el mundo
TITLE.raro = { text = Color3.fromHex("#CDE6FF"), back = Color3.fromHex("#0F2550"), border = Color3.fromHex("#4FA8FF") }
TITLE.epico = { -- degradado violeta y dos destellos que titilan en las esquinas
	effects = true, back = Color3.fromHex("#24124A"), border = Color3.fromHex("#A66BFF"),
	gradient = { WHITE, Color3.fromHex("#E2D0FF"), Color3.fromHex("#BD98FF") },
	build = function(plate, _text, h, ph)
		local sparks = plateSparks(plate, { { 0.03, 0.18 }, { 0.97, 0.82 } }, h * 0.8, Color3.fromHex("#EADFFF"))
		return function(t)
			blink(sparks, t, 2.8, ph)
		end
	end,
}
TITLE.mitico = { -- rosa y lila que se mecen dentro del texto, y destellos
	moves = true, effects = true, back = Color3.fromHex("#3A0F33"), border = Color3.fromHex("#FF6FA8"),
	gradient = { Color3.fromHex("#FFD9EA"), Color3.fromHex("#FF9ACB"), Color3.fromHex("#D2B0FF"), Color3.fromHex("#FFD9EA") },
	build = function(plate, text, h, ph)
		local g = text:FindFirstChildOfClass("UIGradient") :: UIGradient
		local sparks = plateSparks(plate, { { 0.03, 0.2 }, { 0.97, 0.2 }, { 0.5, 0.95 } }, h * 0.75, Color3.fromHex("#FFE3F1"))
		return function(t)
			g.Offset = Vector2.new(0.3 * math.sin(t * 0.7 + ph * TAU), 0)
			blink(sparks, t, 3, ph)
		end
	end,
}
TITLE.legendario = { -- oro con la corona, un brillo que cruza el texto, el borde que gira y destellos
	moves = true, effects = true, crown = true, back = Color3.fromHex("#2A1C04"), border = GOLD,
	gradient = { Color3.fromHex("#FFE08A"), GOLD, Color3.fromHex("#FFF8E0"), GOLD, Color3.fromHex("#FFE08A") },
	build = function(plate, text, h, ph)
		local g = text:FindFirstChildOfClass("UIGradient") :: UIGradient
		local edge = plate:FindFirstChildOfClass("UIStroke")
		local ring = edge and edge:FindFirstChildOfClass("UIGradient")
		local sparks = plateSparks(plate, { { 0.02, 0.15 }, { 0.98, 0.15 }, { 0.98, 0.9 } }, h * 0.8, Color3.fromHex("#FFF1B0"))
		return function(t)
			local u = (t / 3.6 + ph) % 1 -- el brillo cruza en la primera parte y luego descansa
			g.Offset = Vector2.new(-0.9 + 1.8 * math.min(u / 0.45, 1), 0)
			if ring then
				ring.Rotation = (t * 40 + ph * 360) % 360
			end
			blink(sparks, t, 2.4, ph)
		end
	end,
}

-- El título `item` en una placa de `height` px, centrada en `parent`: la tienda, sobre las cabezas (Titles.client), la
-- pausa de ganadores, el ranking y NIVELES.
function Looks.title(item, parent: Instance, height: number): Frame
	local look = TITLE[item.rarity] or TITLE.normal
	local pad = math.floor(height * 0.5)
	local plate = Ui.new("Frame", {
		Name = "Titulo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, height), BackgroundColor3 = look.back or BLACK, BackgroundTransparency = if look.back then 0.12 else 1,
		Parent = parent,
	}, { Ui.round() })
	local row = Ui.new("Frame", { Name = "Fila", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, height), BackgroundTransparency = 1, Parent = plate }, {
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, if look.back then pad else 2), PaddingRight = UDim.new(0, if look.back then pad else 2) }),
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, math.floor(height * 0.22)), SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	if look.border then
		local edge = Ui.new("UIStroke", { Color = look.border, Thickness = if height >= 30 then 2 else 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = plate })
		if look.crown then -- el borde de oro con un tramo claro que gira (TITLE.legendario)
			edge.Color = WHITE
			Ui.new("UIGradient", {
				Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, GOLD), ColorSequenceKeypoint.new(0.5, Color3.fromHex("#FFF3C4")), ColorSequenceKeypoint.new(1, GOLD) }),
				Parent = edge,
			})
		end
	end
	if look.crown then
		Ui.image(Ui.CROWN, 1, {
			AnchorPoint = Vector2.zero, Position = UDim2.new(), Size = UDim2.fromOffset(math.floor(height * 0.78), math.floor(height * 0.78)), LayoutOrder = 1, Parent = row,
		})
	end
	local text = Ui.label({
		Text = item.name, FontFace = Ui.F.title, TextSize = math.floor(height * 0.62), TextColor3 = if look.gradient then WHITE else look.text,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, height), LayoutOrder = 2, Parent = row,
	})
	if look.gradient then
		local keys = {}
		for k, c in look.gradient do
			keys[k] = ColorSequenceKeypoint.new((k - 1) / (#look.gradient - 1), c)
		end
		Ui.new("UIGradient", { Color = ColorSequence.new(keys), Parent = text })
	end
	if not look.back then -- sin placa: un contorno fino para que se lea sobre cualquier fondo
		Ui.new("UIStroke", { Color = Color3.fromHex("#0B1026"), Thickness = if height >= 30 then 2 else 1.5, Transparency = 0.25, Parent = text })
	end
	if look.build then
		animate(plate, look.build(plate, text, height, math.random()))
	end
	return plate
end

-- Lo que va delante del nombre en el chat (Titles.client): [VIP] en oro y [título] del color de su rango; "" sin ninguno.
function Looks.chatTags(vip: boolean, title): string
	local tags = {}
	if vip then
		table.insert(tags, `<font color="#{GOLD:ToHex():upper()}">[VIP]</font>`)
	end
	if title then
		table.insert(tags, `<font color="{Catalog.rarity[title.rarity].color}">[{title.name}]</font>`)
	end
	return table.concat(tags, " ")
end

-- Lo que falta o no cumple su rango (Catalog.RARITIES): normal y raro, nada que se mueva ni brille (un decorado quieto,
-- como las estrellas de Medianoche, sí); épico, efectos sin moverse; mítico y legendario, efectos y animación. Los
-- títulos, según su rango (TITLE). Vacío si está todo bien.
function Looks.check(items): { string }
	local bad = {}
	for _, item in items do
		local look, name = nil, nil
		if item.kind == "dauber" and item.anim then
			look, name = STAMP[item.anim], "anim " .. item.anim
		elseif item.kind == "card" and item.fx then
			look, name = CARD[item.fx], "fx " .. item.fx
		elseif item.kind == "title" then
			look, name = TITLE[item.rarity], "aspecto de título " .. item.rarity
		end
		if name and not look then
			table.insert(bad, item.id .. " (falta su " .. name .. ")")
		elseif item.kind == "dauber" or item.kind == "card" or item.kind == "title" then
			local rank = Catalog.rarity[item.rarity]
			local moves, effects = look ~= nil and look.moves == true, look ~= nil and look.effects == true
			local ok = if rank.index <= 2 then not moves and not effects elseif rank.index == 3 then effects and not moves else effects and moves
			if not ok then
				table.insert(bad, item.id .. " (" .. rank.name .. (if moves then ", se mueve" else ", quieto") .. (if effects then ", con efectos)" else ", sin efectos)"))
			end
		end
	end
	return bad
end
if RunService:IsStudio() then
	local bad = Looks.check(Catalog.ITEMS)
	assert(#bad == 0, "Looks: " .. table.concat(bad, ", "))
	-- las etiquetas del chat: VIP en oro, el título del color de su rango, y nada si no hay ninguna
	local legend, star = Catalog.itemById.title_legend, Catalog.itemById.title_star
	assert(Looks.chatTags(true, legend) == '<font color="#FFC53D">[VIP]</font> <font color="#FFC53D">[Leyenda Viviente]</font>', "Chat: VIP y título")
	assert(Looks.chatTags(false, star) == '<font color="#A66BFF">[Estrella del Bingo]</font>', "Chat: solo el título")
	assert(Looks.chatTags(false, nil) == "", "Chat: sin etiquetas")
end

return Looks

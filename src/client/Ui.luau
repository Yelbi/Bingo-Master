-- Utilidades de interfaz: colores y fuentes de la guía visual (2r), un lienzo escalado a la pantalla,
-- ventanas, iconos, avisos y el perfil del jugador.
-- Lienzo: 1280×720 en ordenador y tablet; en pantallas bajas (móvil apaisado) 520 de alto y el ancho
-- que quepa (Ui.compact), para que los textos no queden diminutos.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local GuiService = game:GetService("GuiService")

local Ui = {}
local player = Players.LocalPlayer

Ui.C = {
	night = Color3.fromHex("#0B1026"),
	panel = Color3.fromHex("#1A2560"),
	panelDark = Color3.fromHex("#0C1230"),
	text = Color3.fromHex("#F2F5FF"),
	sub = Color3.fromHex("#AAB4DE"),
	dim = Color3.fromHex("#5A6699"),
	lime = Color3.fromHex("#B6FF3B"),
	gold = Color3.fromHex("#FFC53D"),
	magenta = Color3.fromHex("#FF2E88"),
	cyan = Color3.fromHex("#2FB8FF"),
	violet = Color3.fromHex("#9B6BFF"),
	cell = Color3.fromHex("#FFFFFF"),
	blank = Color3.fromHex("#F3E6EE"),
	ink = Color3.fromHex("#0B1026"),
}

Ui.F = {
	title = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold),
	number = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold),
	body = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.Regular),
	bodyBold = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.Bold),
}

local camera = workspace.CurrentCamera
while camera.ViewportSize.Y < 2 do
	camera:GetPropertyChangedSignal("ViewportSize"):Wait()
end
local startView = camera.ViewportSize
Ui.compact = startView.Y < 560
Ui.H = if Ui.compact then 520 else 720
Ui.W = if Ui.compact then math.clamp(math.floor(startView.X * 520 / startView.Y), 900, 1280) else 1280

-- Arriba a la izquierda Roblox pone sus botones (menú, chat, voz). Devuelve hasta dónde llegan en el lienzo de
-- Ui.screen: la x a su derecha y la y por debajo (en el móvil bajan hasta ~80 del lienzo; en el ordenador no llegan a
-- los paneles). Con la pantalla de ahora; si Roblox aún no ha dado su medida (TopbarInset), la de hoy: 208 × 58.
function Ui.robloxCorner(): (number, number)
	local v = camera.ViewportSize
	local s = math.min(v.X / Ui.W, v.Y / Ui.H)
	local inset = GuiService.TopbarInset
	local right, bottom = math.max(inset.Min.X, 208), math.max(inset.Max.Y, 58)
	return (right - (v.X - Ui.W * s) / 2) / s, (bottom - (v.Y - Ui.H * s) / 2) / s
end

-- Ui.new("Frame", { Size = …, Parent = … }, { hijos })
function Ui.new(className: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(className)
	for k, v in props or {} do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

function Ui.corner(radius: number): UICorner
	return Ui.new("UICorner", { CornerRadius = UDim.new(0, radius) })
end

function Ui.round(): UICorner
	return Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) })
end

function Ui.stroke(color: Color3, thickness: number?, transparency: number?): UIStroke
	return Ui.new("UIStroke", {
		Color = color, Thickness = thickness or 1, Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

-- En el móvil ningún texto baja de 14 (unos 10 puntos en un teléfono): más pequeño no se lee.
Ui.MIN_TEXT = if Ui.compact then 14 else 0
local function minText(props: { [string]: any })
	if typeof(props.TextSize) == "number" and props.TextSize < Ui.MIN_TEXT then
		props.TextSize = Ui.MIN_TEXT
	end
end

function Ui.label(props: { [string]: any }, children: { Instance }?): TextLabel
	minText(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.TextColor3 = props.TextColor3 or Ui.C.text
	props.FontFace = props.FontFace or Ui.F.title
	return Ui.new("TextLabel", props, children)
end

-- Movimiento ------------------------------------------------------------------------------------------

function Ui.tween(inst: Instance, props: { [string]: any }, seconds: number?, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local t = TweenService:Create(inst, TweenInfo.new(seconds or 0.25, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

-- El UIScale de un objeto (lo crea si no tiene): lo usan los rebotes y la respuesta de los botones.
function Ui.scaleOf(obj: GuiObject): UIScale
	return obj:FindFirstChildOfClass("UIScale") or Ui.new("UIScale", { Parent = obj })
end

-- Aparece creciendo con un pequeño rebote (paneles, tarjetas, cartones…), tras `delay` segundos.
function Ui.pop(obj: GuiObject, delay: number?, from: number?)
	local s = Ui.scaleOf(obj)
	s.Scale = from or 0.6
	task.delay(delay or 0, function()
		Ui.tween(s, { Scale = 1 }, 0.38, Enum.EasingStyle.Back)
	end)
end

-- Volumen: el fondo se oscurece un poco hacia abajo (el UIGradient multiplica el color).
function Ui.gloss(obj: GuiObject, amount: number?): UIGradient?
	if obj:FindFirstChildOfClass("UIGradient") then
		return nil
	end
	local a = 1 - (amount or 0.16)
	return Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(a, a, a)), Parent = obj })
end

-- Panel con volumen: degradado de verdad (el UIGradient multiplica un fondo blanco), borde de color que se
-- apaga hacia abajo y un brillo fino arriba. Devuelve el borde; Ui.tint le cambia el color.
-- El brillo es un hijo más: con un UIListLayout/UIGridLayout, el layout va en un marco interior.
Ui.SURFACE = { Color3.fromHex("#26357F"), Color3.fromHex("#111845") }
local WHITE = Color3.new(1, 1, 1)
function Ui.tint(stroke: UIStroke, color: Color3)
	local g = stroke:FindFirstChildOfClass("UIGradient")
	if g then
		g.Color = ColorSequence.new(color:Lerp(WHITE, 0.3), color)
	end
end
function Ui.surface(obj: GuiObject, accent: Color3?, top: Color3?, bottom: Color3?, radius: number?): UIStroke
	local r = radius or 16
	local old = obj:FindFirstChildOfClass("UIGradient")
	if old then
		old:Destroy()
	end
	obj.BackgroundColor3 = WHITE
	obj.BorderSizePixel = 0
	Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(top or Ui.SURFACE[1], bottom or Ui.SURFACE[2]), Parent = obj })
	if not obj:FindFirstChildOfClass("UICorner") then
		Ui.corner(r).Parent = obj
	end
	local stroke = Ui.new("UIStroke", { Color = WHITE, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = obj }, {
		Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.25, 0.8) }),
	})
	Ui.tint(stroke, accent or Color3.fromHex("#8FA8FF"))
	Ui.new("Frame", {
		Name = "Brillo", Position = UDim2.new(0, r, 0, 1), Size = UDim2.new(1, -2 * r, 0, 1),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = obj,
	}, {
		Ui.new("UIGradient", {
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.5), NumberSequenceKeypoint.new(1, 1) }),
		}),
	})
	return stroke
end

-- Tarjeta dentro de una ventana (artículos, misiones, filas del ranking): una superficie algo más clara.
function Ui.tile(obj: GuiObject, accent: Color3?, radius: number?): UIStroke
	return Ui.surface(obj, accent, Color3.fromHex("#2E3F96"), Color3.fromHex("#18215C"), radius or 14)
end

-- Sombra suave debajo de un panel: capas oscuras que crecen y bajan. Son hermanas del panel (con ZIndex menor)
-- y lo siguen si se mueve. No vale dentro de un UIListLayout/UIGridLayout (serían una casilla más).
function Ui.shadow(obj: GuiObject, radius: number?, depth: number?)
	local parent = obj.Parent
	if not parent or parent:FindFirstChildWhichIsA("UIGridStyleLayout") then
		return
	end
	local r, d = radius or 16, depth or 1
	local layers = {}
	for i, spec in { { grow = 0, down = 3, alpha = 0.72 }, { grow = 10, down = 7, alpha = 0.86 }, { grow = 24, down = 12, alpha = 0.94 } } do
		layers[i] = {
			spec = spec,
			frame = Ui.new("Frame", {
				Name = "Sombra", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = spec.alpha, BorderSizePixel = 0,
				ZIndex = obj.ZIndex - 1, Parent = parent,
			}, { Ui.corner(r + spec.grow // 2) }),
		}
	end
	local function sync()
		for _, l in layers do
			local g, down = l.spec.grow, l.spec.down * d
			l.frame.AnchorPoint = obj.AnchorPoint
			l.frame.Size = obj.Size + UDim2.fromOffset(g, g)
			l.frame.Position = obj.Position + UDim2.fromOffset(g * (obj.AnchorPoint.X - 0.5), g * (obj.AnchorPoint.Y - 0.5) + down)
			l.frame.Visible = obj.Visible
		end
	end
	for _, prop in { "Position", "Size", "AnchorPoint", "Visible" } do
		obj:GetPropertyChangedSignal(prop):Connect(sync)
	end
	obj.Destroying:Connect(function()
		for _, l in layers do
			l.frame:Destroy()
		end
	end)
	sync()
end

-- Destello que cruza el objeto cada `every` segundos (una franja blanca que se desplaza), mientras exista.
-- `alpha` = transparencia en el centro de la franja (0.55 por defecto; más alto, más suave).
function Ui.shine(obj: GuiObject, every: number?, alpha: number?)
	local corner = obj:FindFirstChildOfClass("UICorner")
	local band = Ui.new("Frame", {
		Name = "Destello", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = obj,
	}, {
		Ui.new("UIGradient", {
			Rotation = 25, Offset = Vector2.new(-1, 0),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.5, alpha or 0.55),
				NumberSequenceKeypoint.new(0.58, 1), NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
	if corner then
		corner:Clone().Parent = band
	end
	local gradient = band:FindFirstChildOfClass("UIGradient")
	task.spawn(function()
		while band.Parent do
			gradient.Offset = Vector2.new(-1, 0)
			Ui.tween(gradient, { Offset = Vector2.new(1, 0) }, 0.9, Enum.EasingStyle.Sine)
			task.wait(every or 3.5)
		end
	end)
	return band
end

-- Un número que llega poco a poco a `to` (monedas, gemas, puntos…).
local counting: { [TextLabel]: Tween } = {}
function Ui.count(label: TextLabel, from: number, to: number, seconds: number?, format: ((number) -> string)?)
	local fmt = format or Ui.num
	if counting[label] then
		counting[label]:Cancel()
	end
	local value = Instance.new("NumberValue")
	value.Value = from
	value.Changed:Connect(function(v)
		label.Text = fmt(v)
	end)
	local t = Ui.tween(value, { Value = to }, seconds or 0.7, Enum.EasingStyle.Quad)
	counting[label] = t
	t.Completed:Connect(function()
		if counting[label] == t then
			counting[label] = nil
			label.Text = fmt(to)
		end
		value:Destroy()
	end)
end

-- Los botones responden: crecen un poco al pasar por encima y se hunden al pulsar.
local function feedback(button: GuiButton)
	local s = Ui.scaleOf(button)
	local hover, down = false, false
	local function update()
		local target = if down then 0.95 elseif hover then 1.035 else 1
		Ui.tween(s, { Scale = target }, if down then 0.08 else 0.22, if down then Enum.EasingStyle.Quad else Enum.EasingStyle.Back)
	end
	button.MouseEnter:Connect(function()
		hover = true
		update()
	end)
	button.MouseLeave:Connect(function()
		hover, down = false, false
		update()
	end)
	button.MouseButton1Down:Connect(function()
		down = true
		update()
	end)
	button.MouseButton1Up:Connect(function()
		down = false
		update()
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then -- en táctil no hay «salir de encima»
			hover, down = false, false
			update()
		end
	end)
end

function Ui.button(props: { [string]: any }, children: { Instance }?): TextButton
	minText(props)
	props.AutoButtonColor = props.AutoButtonColor ~= false
	props.TextColor3 = props.TextColor3 or Ui.C.ink
	props.FontFace = props.FontFace or Ui.F.title
	local button = Ui.new("TextButton", props, children)
	if props.BackgroundTransparency ~= 1 then
		Ui.gloss(button, 0.14)
	end
	-- UIScale escala desde el AnchorPoint: con el ancla en el centro, el rebote crece desde el centro.
	-- Mismo sitio en pantalla (los layouts ignoran Position y AnchorPoint).
	if button.AutomaticSize == Enum.AutomaticSize.None then
		local a, size = button.AnchorPoint, button.Size
		button.Position += UDim2.new((0.5 - a.X) * size.X.Scale, (0.5 - a.X) * size.X.Offset, (0.5 - a.Y) * size.Y.Scale, (0.5 - a.Y) * size.Y.Offset)
		button.AnchorPoint = Vector2.new(0.5, 0.5)
	end
	feedback(button)
	return button
end

function Ui.time(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- Mayúsculas con tildes: string.upper deja «ó» en minúscula («CORAZóN»).
local ACCENTS = { ["á"] = "Á", ["é"] = "É", ["í"] = "Í", ["ó"] = "Ó", ["ú"] = "Ú", ["ñ"] = "Ñ", ["ü"] = "Ü" }
function Ui.upper(s: string): string
	return (string.gsub(string.upper(s), "\195[\161\169\173\179\186\177\188]", ACCENTS))
end
assert(Ui.upper("El Corazón, la Araña y el Pingüino") == "EL CORAZÓN, LA ARAÑA Y EL PINGÜINO")

-- 12345 → "12.345"
function Ui.num(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
	return (out:gsub("^%.", ""))
end

-- Devuelve el ScreenGui y un Frame de Ui.W×Ui.H centrado y escalado (UIScale) a la pantalla.
function Ui.screen(name: string, parent: Instance, backdrop: number?): (ScreenGui, Frame)
	local gui = Ui.new("ScreenGui", {
		Name = name, ResetOnSpawn = false, IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = parent,
	})
	if backdrop then
		Ui.new("Frame", {
			Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.C.night,
			BackgroundTransparency = backdrop, BorderSizePixel = 0, Parent = gui,
		})
	end
	local root = Ui.new("Frame", {
		Size = UDim2.fromOffset(Ui.W, Ui.H), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Parent = gui,
	})
	local scale = Ui.new("UIScale", { Parent = root })
	local function fit()
		local v = camera.ViewportSize
		scale.Scale = math.min(v.X / Ui.W, v.Y / Ui.H)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	fit()
	return gui, root
end

-- Iconos dibujados (las fuentes del juego no traen emojis de moneda ni gema).
function Ui.coin(size: number, props: { [string]: any }?): Frame
	local p = props or {}
	p.Size = UDim2.fromOffset(size, size)
	p.BackgroundColor3 = Ui.C.gold
	return Ui.new("Frame", p, {
		Ui.round(),
		Ui.stroke(Color3.fromHex("#C98A00"), math.max(1, size / 9)),
		Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(235, 190, 120)) }),
		Ui.new("TextLabel", { -- un glifo del dibujo (sin el mínimo de texto del móvil)
			Text = "★", TextSize = math.floor(size * 0.6), TextColor3 = Color3.fromHex("#C98A00"), FontFace = Ui.F.number, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		}),
	})
end

function Ui.gem(size: number, props: { [string]: any }?): Frame
	local p = props or {}
	p.Size = UDim2.fromOffset(size * 0.74, size * 0.74)
	p.Rotation = 45
	p.BackgroundColor3 = Color3.fromHex("#5FE3FF")
	local holder = Ui.new("Frame", { Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Position = p.Position, LayoutOrder = p.LayoutOrder, Parent = p.Parent })
	p.Position = UDim2.fromScale(0.5, 0.5)
	p.AnchorPoint = Vector2.new(0.5, 0.5)
	p.LayoutOrder = nil
	p.Parent = holder
	Ui.new("Frame", p, {
		Ui.corner(math.max(2, size // 8)), Ui.stroke(Color3.fromHex("#1E8FB0"), math.max(1, size / 10)),
		Ui.new("UIGradient", { Rotation = 45, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 200, 235)) }),
	})
	return holder
end

-- Iconos de los botones y las ventanas, dibujados con marcos (nada de emojis): piezas en escala dentro de un
-- cuadrado, así valen para cualquier tamaño. `s` (px) solo da el grosor de los trazos.
local function piece(h: Instance, x: number, y: number, w: number, ht: number, c: Color3, round: number?, rot: number?, z: number?): Frame
	return Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, ht), Rotation = rot or 0,
		BackgroundColor3 = c, BorderSizePixel = 0, ZIndex = z or 1, Parent = h,
	}, { Ui.new("UICorner", { CornerRadius = UDim.new(round or 0, 0) }) })
end
local function outline(h: Instance, x: number, y: number, w: number, ht: number, c: Color3, t: number, round: number?, rot: number?, z: number?): Frame
	return Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, ht), Rotation = rot or 0,
		BackgroundTransparency = 1, ZIndex = z or 1, Parent = h,
	}, { Ui.new("UICorner", { CornerRadius = UDim.new(round or 0.5, 0) }), Ui.new("UIStroke", { Color = c, Thickness = t }) })
end
local ICONS = {
	cart = function(h, c) -- tienda: carrito con su asa y dos ruedas
		piece(h, 0.13, 0.2, 0.2, 0.09, c, 0.5, 15)
		piece(h, 0.27, 0.42, 0.09, 0.44, c, 0.5, -14)
		piece(h, 0.59, 0.45, 0.62, 0.36, c, 0.18)
		piece(h, 0.56, 0.69, 0.6, 0.09, c, 0.5)
		piece(h, 0.36, 0.85, 0.17, 0.17, c, 0.5)
		piece(h, 0.74, 0.85, 0.17, 0.17, c, 0.5)
	end,
	target = function(h, c, s) -- misiones
		local t = math.max(1.5, s * 0.08)
		outline(h, 0.5, 0.5, 0.74, 0.74, c, t)
		outline(h, 0.5, 0.5, 0.38, 0.38, c, t)
		piece(h, 0.5, 0.5, 0.16, 0.16, c, 0.5)
	end,
	podium = function(h, c) -- ranking
		piece(h, 0.2, 0.74, 0.26, 0.36, c, 0.15)
		piece(h, 0.5, 0.62, 0.26, 0.6, c, 0.15)
		piece(h, 0.8, 0.79, 0.26, 0.26, c, 0.15)
		piece(h, 0.5, 0.16, 0.2, 0.2, c, 0.5)
	end,
	sliders = function(h, c) -- ajustes
		for i, x in { 0.3, 0.68, 0.44 } do
			local y = 0.2 + (i - 1) * 0.3
			piece(h, 0.5, y, 0.86, 0.09, c, 0.5).BackgroundTransparency = 0.45
			piece(h, x, y, 0.24, 0.24, c, 0.5, 0, 2)
		end
	end,
	globe = function(h, c, s) -- lobbies
		local t = math.max(1.2, s * 0.07)
		outline(h, 0.5, 0.5, 0.8, 0.8, c, t)
		outline(h, 0.5, 0.5, 0.34, 0.8, c, t)
		piece(h, 0.5, 0.5, 0.8, 0.07, c, 0.5)
		piece(h, 0.5, 0.29, 0.58, 0.06, c, 0.5)
		piece(h, 0.5, 0.71, 0.58, 0.06, c, 0.5)
	end,
	potion = function(h, c) -- potenciadores: un frasco con su tapón
		piece(h, 0.5, 0.64, 0.68, 0.62, c, 0.5)
		piece(h, 0.5, 0.28, 0.26, 0.3, c, 0.25)
		piece(h, 0.5, 0.11, 0.38, 0.1, c, 0.5)
	end,
	note = function(h, c) -- música
		piece(h, 0.36, 0.74, 0.36, 0.27, c, 0.5, -20)
		piece(h, 0.51, 0.42, 0.09, 0.62, c, 0.3)
		piece(h, 0.62, 0.2, 0.28, 0.1, c, 0.4, 40)
	end,
	levels = function(h, c) -- efectos de sonido
		for i, ht in { 0.34, 0.62, 0.86, 0.5 } do
			piece(h, 0.17 + (i - 1) * 0.22, 0.93 - ht / 2, 0.15, ht, c, 0.35)
		end
	end,
	moon = function(h, c, _s, bg) -- menos efectos
		piece(h, 0.5, 0.5, 0.78, 0.78, c, 0.5)
		piece(h, 0.7, 0.36, 0.6, 0.6, bg or Ui.C.panel, 0.5, 0, 2)
	end,
	dice = function(h, c, s) -- jugar partidas
		outline(h, 0.5, 0.5, 0.76, 0.76, c, math.max(1.5, s * 0.07), 0.22)
		for _, p in { { 0.32, 0.32 }, { 0.68, 0.32 }, { 0.5, 0.5 }, { 0.32, 0.68 }, { 0.68, 0.68 } } do
			piece(h, p[1], p[2], 0.14, 0.14, c, 0.5)
		end
	end,
	trophy = function(h, c, s) -- ganar
		local t = math.max(1.5, s * 0.07)
		outline(h, 0.24, 0.32, 0.22, 0.22, c, t)
		outline(h, 0.76, 0.32, 0.22, 0.22, c, t)
		piece(h, 0.5, 0.26, 0.52, 0.24, c, 0.08, 0, 2)
		piece(h, 0.5, 0.38, 0.52, 0.5, c, 0.5, 0, 2)
		piece(h, 0.5, 0.71, 0.1, 0.16, c, 0, 0, 2)
		piece(h, 0.5, 0.83, 0.42, 0.1, c, 0.3, 0, 2)
	end,
	chevron = function(h, c) -- ocultar
		piece(h, 0.35, 0.47, 0.42, 0.12, c, 0.5, 40)
		piece(h, 0.65, 0.47, 0.42, 0.12, c, 0.5, -40)
	end,
	mic = function(h, c) -- el cantor: micrófono con su soporte
		piece(h, 0.5, 0.33, 0.3, 0.5, c, 0.5)
		piece(h, 0.26, 0.5, 0.08, 0.24, c, 0.5)
		piece(h, 0.74, 0.5, 0.08, 0.24, c, 0.5)
		piece(h, 0.5, 0.66, 0.56, 0.08, c, 0.5)
		piece(h, 0.5, 0.78, 0.08, 0.2, c)
		piece(h, 0.5, 0.89, 0.38, 0.08, c, 0.5)
	end,
	invite = function(h, c) -- invitar amigos: una persona y un más
		piece(h, 0.38, 0.3, 0.3, 0.3, c, 0.5)
		piece(h, 0.38, 0.75, 0.56, 0.38, c, 0.45)
		piece(h, 0.8, 0.36, 0.3, 0.09, c, 0.5)
		piece(h, 0.8, 0.36, 0.09, 0.3, c, 0.5)
	end,
	lock = function(h, c, s) -- cerrado: un candado
		outline(h, 0.5, 0.36, 0.44, 0.52, c, math.max(1.5, s * 0.09))
		piece(h, 0.5, 0.7, 0.64, 0.46, c, 0.18, 0, 2)
	end,
	pin = function(h, c) -- ir a un sitio: chincheta de mapa
		piece(h, 0.5, 0.38, 0.6, 0.6, c, 0.5)
		piece(h, 0.5, 0.66, 0.3, 0.3, c, 0.1, 45)
		piece(h, 0.5, 0.38, 0.24, 0.24, Ui.C.night, 0.5, 0, 2)
	end,
	grid = function(h, c) -- tablero de bolas: 3×3 bolitas
		for r = 0, 2 do
			for k = 0, 2 do
				piece(h, 0.2 + k * 0.3, 0.2 + r * 0.3, 0.22, 0.22, c, 0.5).BackgroundTransparency = if (r + k) % 2 == 0 then 0 else 0.45
			end
		end
	end,
}

-- Icono `name` de `size` px en `color` (`bg` = color de fondo, para la luna). Si no hay dibujo con ese nombre,
-- se escribe tal cual (p. ej. "x2" o "?"). `props` para colocarlo (Position, AnchorPoint, LayoutOrder, Parent…).
function Ui.icon(name: string, size: number, color: Color3, props: { [string]: any }?, bg: Color3?): Frame
	local p = props or {}
	p.Size = p.Size or UDim2.fromOffset(size, size)
	p.BackgroundTransparency = 1
	local holder = Ui.new("Frame", p)
	local draw = ICONS[name]
	if draw then
		draw(holder, color, size, bg)
	else
		Ui.new("TextLabel", { -- del tamaño del icono (sin el mínimo de texto del móvil)
			Text = name, FontFace = Ui.F.number, TextSize = math.floor(size * 0.8), TextColor3 = color, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = holder,
		})
	end
	return holder
end

-- Dibujo subido a Roblox (assets/dibujos.py), sin fondo, centrado en su padre y a `scale` de su tamaño;
-- `props` para colocarlo de otra forma o darle tamaño fijo.
function Ui.image(image: string, scale: number, props: { [string]: any }?): ImageLabel
	local p = props or {}
	p.AnchorPoint = p.AnchorPoint or Vector2.new(0.5, 0.5)
	p.Position = p.Position or UDim2.fromScale(0.5, 0.5)
	p.Size = p.Size or UDim2.fromScale(scale, scale)
	p.BackgroundTransparency = 1
	p.Image = image
	p.ScaleType = Enum.ScaleType.Fit
	return Ui.new("ImageLabel", p)
end

-- La corona: en la tarjeta VIP, sobre el primero del ranking y en la carta La Corona de la Lotería.
Ui.CROWN = "rbxassetid://137777851381501"

-- Los potenciadores (assets/dibujos.py, potenciador-*.png): en la tienda, en la ventana POTENCIADORES y en la partida.
Ui.BOOSTS = {
	hint = "rbxassetid://101752556176933", -- la pista: una lupa de aro turquesa
	x2 = "rbxassetid://111376369118249", -- Monedas x2: dos monedas y un x2
	friends = "rbxassetid://81920710041688", -- bonus de amigo: dos amigos y un corazón
	premium = "rbxassetid://76565687877378", -- bonus de Roblox Premium: una moneda y +10%
}
Ui.HINT = Color3.fromHex("#2BB8CC") -- turquesa de la pista: el aro de la casilla en la partida, como en su dibujo

-- Cambia el color de un icono ya dibujado.
function Ui.tintIcon(holder: Instance, color: Color3)
	for _, d in holder:GetDescendants() do
		if d:IsA("TextLabel") then
			d.TextColor3 = color
		elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then
			d.BackgroundColor3 = color
		elseif d:IsA("UIStroke") then
			d.Color = color
		end
	end
end

-- Perfil del jugador: el servidor se lo manda solo a él (Remotes.Profile, JSON sin los recibos) cada vez que cambia.
-- Lo que llega antes de que esto escuche, Roblox lo guarda y lo entrega al conectar.
local profileRaw: string? = nil
local profileChanged = Instance.new("BindableEvent")
ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Profile").OnClientEvent:Connect(function(raw)
	if typeof(raw) == "string" then
		profileRaw = raw
		profileChanged:Fire()
	end
end)
local cacheRaw, cache = nil, nil
function Ui.profile(): any?
	local raw = profileRaw
	if raw ~= cacheRaw then
		cacheRaw = raw
		local ok, data = pcall(HttpService.JSONDecode, HttpService, raw or "")
		cache = if ok and typeof(data) == "table" then data else nil
	end
	return cache
end

function Ui.onProfile(fn: (any) -> ()): RBXScriptConnection
	local function call()
		local p = Ui.profile()
		if p then
			fn(p)
		end
	end
	task.spawn(call)
	return profileChanged.Event:Connect(call)
end

-- Segundos de «Monedas x2» que te quedan. El servidor solo los gasta durante tus partidas (atributo Playing), de 10
-- en 10 s; aquí bajan de uno en uno mientras juegas y se reajustan con cada perfil.
local boostLeft = 0
function Ui.boostLeft(): number
	return boostLeft
end
Ui.onProfile(function(p)
	boostLeft = p.boost or 0
end)
task.spawn(function()
	while true do
		task.wait(1)
		if boostLeft > 0 and player:GetAttribute("Playing") ~= nil then
			boostLeft = math.max(0, boostLeft - 1)
		end
	end
end)

function Ui.hasPass(profile: any?, key: string): boolean
	return profile ~= nil and typeof(profile.passes) == "table" and profile.passes[key] == true
end

-- Cuántos de tus amigos están ahora en el lobby `key`. Player:IsFriendsWith espera a Roblox: cada persona se
-- consulta una sola vez por sesión, en segundo plano (hasta que contesta no cuenta).
local friendOf: { [number]: boolean } = {}
local asking: { [number]: boolean } = {}
function Ui.friendsIn(key: string): number
	local n = 0
	for _, other in Players:GetPlayers() do
		local id = other.UserId
		if other ~= player and other:GetAttribute("Lobby") == key then
			if friendOf[id] == nil and not asking[id] then
				asking[id] = true
				task.spawn(function()
					local ok, yes = pcall(player.IsFriendsWith, player, id)
					friendOf[id] = ok and yes == true -- shortcut: si Roblox falla, no cuenta como amigo en esta sesión
					asking[id] = nil
				end)
			end
			n += if friendOf[id] then 1 else 0
		end
	end
	return n
end

-- La ventana de Roblox para invitar amigos al juego (en Studio y en algunas cuentas no se puede: lo avisa).
function Ui.invite()
	local SocialService = game:GetService("SocialService")
	local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
	if ok and can then
		pcall(SocialService.PromptGameInvite, SocialService, player)
	else
		Ui.toast("Ahora mismo no se pueden mandar invitaciones", Ui.C.sub)
	end
end

-- La ventana de Roblox para comprar un servidor privado del juego (para jugar solo con amigos; Roblox decide si
-- se puede y cobra cada mes).
function Ui.privateServer()
	local ok = pcall(function()
		game:GetService("MarketplaceService"):PromptVIPServerPurchase(player)
	end)
	if not ok then
		Ui.toast("Ahora mismo no se puede comprar un servidor privado", Ui.C.sub)
	end
end

-- Avisos cortos arriba en el centro, uno debajo de otro.
local toastGui, toastList = nil, nil
function Ui.toast(text: string, color: Color3?)
	if not toastGui then
		local root
		toastGui, root = Ui.screen("Avisos", player:WaitForChild("PlayerGui"))
		toastGui.DisplayOrder = 60
		toastList = Ui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if Ui.compact then 64 else 70),
			Size = UDim2.fromOffset(620, 200), BackgroundTransparency = 1, Parent = root,
		}, { Ui.new("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }) })
	end
	local item = Ui.label({
		Text = text, TextSize = 20, TextColor3 = color or Ui.C.gold, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 0.08, BackgroundColor3 = Ui.C.night, Size = UDim2.fromOffset(600, 40), LayoutOrder = math.floor(os.clock() * 1000),
		Parent = toastList,
	}, { Ui.corner(10), Ui.stroke(color or Ui.C.gold, 1, 0.5), Ui.new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }) })
	Ui.pop(item, 0, 0.7)
	local items = toastList:GetChildren()
	if #items > 4 then -- 3 avisos a la vez como mucho (más el layout)
		for _, old in items do
			if old:IsA("TextLabel") and old ~= item then
				old:Destroy()
				break
			end
		end
	end
	task.delay(2.9, function()
		if item.Parent then
			Ui.tween(item, { TextTransparency = 1, BackgroundTransparency = 1 }, 0.3)
			Ui.tween(item:FindFirstChildOfClass("UIStroke"), { Transparency = 1 }, 0.3)
			task.wait(0.3)
			item:Destroy()
		end
	end)
end

-- Ventanas (tienda, misiones…): un ScreenGui con el atributo Window; Ui.open cierra las demás.
-- Cabecera con una insignia redonda (icono de Ui.icon), el título y el botón de cerrar; el color de acento tiñe la
-- insignia, el borde y una luz suave en la cabecera.
local closers: { [ScreenGui]: () -> () } = {}
function Ui.window(name: string, title: string, w: number, h: number, icon: string?, accent: Color3?): (ScreenGui, Frame)
	local color = accent or Ui.C.cyan
	local gui, root = Ui.screen(name, player:WaitForChild("PlayerGui"))
	gui.DisplayOrder = 30
	gui.Enabled = false
	gui:SetAttribute("Window", true)
	local shade = Ui.new("TextButton", {
		Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.C.night,
		BackgroundTransparency = 1, ZIndex = 0, Parent = gui,
	})
	root.ZIndex = 1
	w, h = math.min(w, Ui.W - 24), math.min(h, Ui.H - 24)
	-- el soporte lleva el panel y su sombra, y es lo que se anima al abrir y cerrar
	local holder = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, Parent = root,
	})
	local scale = Ui.new("UIScale", { Parent = holder })
	local panel = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = holder })
	Ui.surface(panel, color, Color3.fromHex("#22307A"), Color3.fromHex("#0D133A"), 22)
	Ui.shadow(panel, 22, 1.4)
	-- luz del color de acento en la cabecera, que se apaga hacia abajo
	Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 96), BackgroundColor3 = color, BackgroundTransparency = 0.8, BorderSizePixel = 0, Parent = panel }, {
		Ui.corner(22), Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0, 1) }),
	})
	-- en el móvil los botones de Roblox (arriba a la izquierda) caen sobre la cabecera: la insignia y el título se
	-- corren a su derecha
	local headX = 18
	local rbRight, rbBottom = Ui.robloxCorner()
	local left, top = (Ui.W - w) / 2, (Ui.H - h) / 2
	if rbBottom > top + 12 and rbRight > left + 18 then
		headX = math.ceil(rbRight - left) + 8
	end
	local badge = Ui.new("Frame", { Position = UDim2.fromOffset(headX, 12), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = color, Parent = panel }, {
		Ui.round(), Ui.stroke(WHITE, 2, 0.6),
		Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, Color3.fromRGB(170, 170, 190)) }),
	})
	Ui.icon(icon or "★", 26, Ui.C.ink, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = badge })
	Ui.label({
		Text = title, TextSize = 30, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(headX + 56, 12), Size = UDim2.fromOffset(w - headX - 132, 44), Parent = panel,
	}, { Ui.new("UIStroke", { Color = Ui.C.night, Thickness = 2, Transparency = 0.5 }) })
	-- línea bajo la cabecera, que se apaga en los extremos
	Ui.new("Frame", { Position = UDim2.fromOffset(18, 66), Size = UDim2.new(1, -36, 0, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.75, BorderSizePixel = 0, Parent = panel }, {
		Ui.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }),
	})
	local close = Ui.button({ Text = "", Position = UDim2.fromOffset(w - 60, 12), Size = UDim2.fromOffset(44, 44), Parent = panel }, { Ui.round() })
	Ui.surface(close, Ui.C.sub, Color3.fromHex("#33449A"), Color3.fromHex("#1A2360"), 22)
	-- la × va en una etiqueta hija: el degradado de la superficie tiñe de azul oscuro el texto del propio botón
	Ui.label({ Text = "×", FontFace = Ui.F.number, TextSize = 28, Size = UDim2.fromScale(1, 1), Parent = close })
	local body = Ui.new("Frame", { Position = UDim2.fromOffset(0, 76), Size = UDim2.fromOffset(w, h - 76), BackgroundTransparency = 1, Parent = panel })
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if gui.Enabled then
			scale.Scale = 0.92
			holder.Position = UDim2.new(0.5, 0, 0.5, 24)
			shade.BackgroundTransparency = 1
			Ui.tween(scale, { Scale = 1 }, 0.36, Enum.EasingStyle.Back)
			Ui.tween(holder, { Position = UDim2.fromScale(0.5, 0.5) }, 0.32, Enum.EasingStyle.Quint)
			Ui.tween(shade, { BackgroundTransparency = 0.35 }, 0.25)
			Ui.pop(badge, 0.08, 0.5)
		end
	end)
	local closing = false
	closers[gui] = function()
		if closing or not gui.Enabled then
			return
		end
		closing = true
		Ui.tween(scale, { Scale = 0.94 }, 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		Ui.tween(holder, { Position = UDim2.new(0.5, 0, 0.5, 14) }, 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		Ui.tween(shade, { BackgroundTransparency = 1 }, 0.14)
		task.delay(0.14, function()
			gui.Enabled = false
			closing = false
		end)
	end
	close.Activated:Connect(closers[gui])
	shade.Activated:Connect(closers[gui])
	return gui, body
end

-- Cierra una ventana con su animación.
function Ui.close(gui: ScreenGui)
	local close = closers[gui]
	if close then
		close()
	else
		gui.Enabled = false
	end
end

-- Abre la ventana `name` (o la cierra si ya estaba abierta) y cierra las demás.
function Ui.open(name: string)
	for _, g in player:WaitForChild("PlayerGui"):GetChildren() do
		if g:IsA("ScreenGui") and g:GetAttribute("Window") then
			if g.Name == name and not g.Enabled then
				g.Enabled = true
			elseif g.Enabled then
				Ui.close(g)
			end
		end
	end
end

-- Cortina a pantalla completa entre dos sitios (menú → lobby, lobby → lobby): entra, muestra el destino,
-- ejecuta `midway` con todo tapado (puede esperar, p. ej. al teletransporte) y se retira.
local curtain = nil
function Ui.transition(title: string, subtitle: string?, color: Color3?, midway: (() -> ())?)
	if curtain then
		if midway then
			midway()
		end
		return
	end
	local accent = color or Ui.C.gold
	local gui, root = Ui.screen("Transicion", player:WaitForChild("PlayerGui"))
	gui.DisplayOrder = 95
	root.ZIndex = 2 -- los títulos, por encima de la lámina
	curtain = gui
	local sheet = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(1.05, 0.5), Size = UDim2.fromScale(1.3, 1.2),
		BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = gui, -- blanco: el degradado multiplica este color
	}, {
		Ui.new("UIGradient", { Rotation = 115, Color = ColorSequence.new(accent:Lerp(Ui.C.night, 0.62), Ui.C.night) }),
		Ui.new("Frame", { BackgroundColor3 = accent, BorderSizePixel = 0, Position = UDim2.fromScale(0, 0), Size = UDim2.new(0, 10, 1, 0) }),
	})
	local name = Ui.label({
		Text = title, TextSize = if Ui.compact then 64 else 84, TextColor3 = Ui.C.text, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -14), Size = UDim2.fromOffset(Ui.W, 100), TextTransparency = 1, Parent = root,
	})
	local sub = Ui.label({
		Text = subtitle or "", TextSize = 24, TextColor3 = accent, FontFace = Ui.F.number, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 52), Size = UDim2.fromOffset(Ui.W, 34), TextTransparency = 1, Parent = root,
	})
	local line = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 86), Size = UDim2.fromOffset(0, 4),
		BackgroundColor3 = accent, BorderSizePixel = 0, Parent = root,
	}, { Ui.round() })
	-- el de Audio («open»), buscado por su nombre: Audio pide Ui, así que Ui no puede pedir Audio
	local whoosh = SoundService:FindFirstChild("Efectos") and SoundService.Efectos:FindFirstChild("open")
	if whoosh and whoosh:IsA("AudioPlayer") then
		whoosh.TimePosition = 0
		whoosh:Play()
	end
	Ui.tween(sheet, { Position = UDim2.fromScale(-0.15, 0.5) }, 0.42, Enum.EasingStyle.Quint)
	task.wait(0.3)
	Ui.tween(name, { TextTransparency = 0 }, 0.25)
	Ui.tween(sub, { TextTransparency = 0 }, 0.25)
	Ui.tween(line, { Size = UDim2.fromOffset(140, 4) }, 0.4, Enum.EasingStyle.Quint)
	Ui.pop(name, 0, 0.85)
	local started = os.clock()
	if midway then
		pcall(midway)
	end
	task.wait(math.max(0, 0.9 - (os.clock() - started)))
	Ui.tween(name, { TextTransparency = 1 }, 0.2)
	Ui.tween(sub, { TextTransparency = 1 }, 0.2)
	Ui.tween(line, { BackgroundTransparency = 1 }, 0.2)
	Ui.tween(sheet, { Position = UDim2.fromScale(-1.45, 0.5) }, 0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	task.wait(0.5)
	gui:Destroy()
	curtain = nil
end

return Ui

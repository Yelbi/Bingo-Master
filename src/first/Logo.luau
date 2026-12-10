-- Logo de Bingo Master: cinco bolas B-I-N-G-O en arco que se mecen en ola, la cinta dorada MASTER y unos
-- destellos suaves. Lo usan la pantalla de carga (antes de que lleguen los módulos del juego, por eso va solo,
-- sin Ui) y el menú principal.
--   Logo.new(parent, scale) → el marco del logo (600×220 por scale), ya animado.
--   Logo.enter(logo) → entrada: las bolas caen una tras otra y la cinta se despliega.

local TweenService = game:GetService("TweenService")

local Logo = {}

local W, H = 600, 220
local LETTERS = {
	{ "B", Color3.fromHex("#2FB8FF") }, { "I", Color3.fromHex("#FF2E88") }, { "N", Color3.fromHex("#DFE4FF") },
	{ "G", Color3.fromHex("#B6FF3B") }, { "O", Color3.fromHex("#FFC53D") },
}
local INK = Color3.fromHex("#0B1026")
local WHITE = Color3.new(1, 1, 1)
local TITLE = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local NUMBER = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold)

local function new(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	for k, v in props do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	inst.Parent = props.Parent
	return inst
end
local function round(): UICorner
	return new("UICorner", { CornerRadius = UDim.new(0.5, 0) })
end
local function tween(inst: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?, repeats: number?, reverses: boolean?): Tween
	local t = TweenService:Create(inst, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out, repeats or 0, reverses or false), props)
	t:Play()
	return t
end

-- Dónde va cada bola (centro) en el arco: la del medio más alta.
local D = 104
local function ballSpot(i: number): (number, number, number)
	local k = i - 3
	return W / 2 + k * (D + 6), 62 + k * k * 7, k * 7
end

local function ball(letter: string, color: Color3, parent: Instance): Frame
	local b = new("Frame", { Name = "Bola", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(D, D), BackgroundColor3 = color, ZIndex = 2, Parent = parent }, {
		round(),
		new("UIStroke", { Color = INK, Thickness = 3, Transparency = 0.35 }),
		new("UIGradient", { Rotation = 60, Color = ColorSequence.new(WHITE, Color3.fromRGB(150, 150, 175)) }),
	})
	local face = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.64, 0.64), BackgroundColor3 = WHITE, Parent = b,
	}, { round(), new("UIGradient", { Rotation = 60, Color = ColorSequence.new(WHITE, Color3.fromRGB(214, 218, 234)) }) })
	new("TextLabel", {
		Text = letter, FontFace = TITLE, TextSize = 50, TextColor3 = INK, BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, -1), Parent = face,
	})
	-- reflejo arriba a la izquierda
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.3, 0.2), Size = UDim2.fromScale(0.32, 0.13), Rotation = -35,
		BackgroundColor3 = WHITE, BackgroundTransparency = 0.4, BorderSizePixel = 0, Parent = b,
	}, { round() })
	return b
end

-- Destello de cuatro puntas: dos barritas cruzadas que se encienden y se apagan despacio.
local function sparkle(parent: Instance, x: number, y: number, size: number, delay: number)
	local s = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, ZIndex = 3, Parent = parent })
	local scale = new("UIScale", { Scale = 0, Parent = s })
	for _, rot in { 0, 90 } do
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, math.max(2, size // 6)), Rotation = rot,
			BackgroundColor3 = Color3.fromHex("#FFF3C4"), BorderSizePixel = 0, Parent = s,
		}, {
			round(),
			new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }),
		})
	end
	task.spawn(function()
		task.wait(delay)
		while s.Parent do
			tween(scale, 0.9, { Scale = 1 }, Enum.EasingStyle.Sine)
			tween(s, 1.8, { Rotation = s.Rotation + 90 }, Enum.EasingStyle.Sine)
			task.wait(0.9)
			tween(scale, 0.9, { Scale = 0 }, Enum.EasingStyle.Sine)
			task.wait(2.6 + math.random() * 1.6)
		end
	end)
end

function Logo.new(parent: Instance, scale: number?): Frame
	local logo = new("Frame", { Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1, Name = "Logo", Parent = parent })
	new("UIScale", { Scale = scale or 1, Parent = logo })
	-- sombra suave bajo el conjunto
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(W / 2, 128), Size = UDim2.fromOffset(560, 40),
		BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.72, BorderSizePixel = 0, Parent = logo,
	}, { round() })

	-- cinta MASTER: dos colas detrás y la banda delante, con un brillo fino arriba
	local ribbon = new("Frame", {
		Name = "Cinta", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(W / 2, 176), Size = UDim2.fromOffset(330, 62),
		BackgroundTransparency = 1, Parent = logo,
	})
	for _, side in { -1, 1 } do
		local tail = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, side * 178, 0.5, 9), Size = UDim2.fromOffset(78, 48),
			BackgroundColor3 = Color3.fromHex("#B87900"), BorderSizePixel = 0, Parent = ribbon,
		}, {
			new("UICorner", { CornerRadius = UDim.new(0, 6) }),
			new("UIStroke", { Color = INK, Thickness = 2.5, Transparency = 0.35 }),
		})
		-- remaches de la cola (una muesca del color del fondo no vale: el fondo cambia de un sitio a otro)
		for _, dy in { -12, 12 } do
			new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, side * 22, 0.5, dy), Size = UDim2.fromOffset(9, 9),
				BackgroundColor3 = Color3.fromHex("#8A5A00"), BorderSizePixel = 0, Parent = tail,
			}, { round() })
		end
	end
	local band = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = ribbon,
	}, {
		new("UICorner", { CornerRadius = UDim.new(0, 10) }),
		new("UIStroke", { Color = INK, Thickness = 3, Transparency = 0.25 }),
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromHex("#FFE08A"), Color3.fromHex("#F0A800")) }),
	})
	new("Frame", { Position = UDim2.new(0, 14, 0, 4), Size = UDim2.new(1, -28, 0, 2), BackgroundColor3 = WHITE, BackgroundTransparency = 0.35, BorderSizePixel = 0, Parent = band }, { round() })
	new("TextLabel", {
		Text = "MASTER", FontFace = NUMBER, TextSize = 40, TextColor3 = INK, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = band,
	})
	for _, side in { -1, 1 } do
		new("TextLabel", {
			Text = "★", FontFace = NUMBER, TextSize = 20, TextColor3 = Color3.fromHex("#8A5A00"), BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, side * 128, 0.5, 1), Size = UDim2.fromOffset(24, 24), Parent = band,
		})
	end

	-- las bolas, delante de la cinta
	local balls = {}
	for i, spec in LETTERS do
		local x, y, rot = ballSpot(i)
		local b = ball(spec[1], spec[2], logo)
		b.Position = UDim2.fromOffset(x, y)
		b.Rotation = rot
		balls[i] = b
	end

	sparkle(logo, 52, 40, 26, 0.4)
	sparkle(logo, 560, 22, 20, 1.5)
	sparkle(logo, 470, 140, 16, 2.6)
	sparkle(logo, 120, 150, 14, 3.4)

	-- ola: cada bola sube y baja un poco, un instante después de la anterior
	for i, b in balls do
		task.delay(i * 0.16, function()
			local x, y = ballSpot(i)
			tween(b, 1.3, { Position = UDim2.fromOffset(x, y - 6) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		end)
	end
	return logo
end

-- Entrada: las bolas aparecen con un botecito una tras otra y la cinta crece desde el centro.
function Logo.enter(logo: Frame)
	local index = 0
	for _, child in logo:GetChildren() do
		if child.Name == "Bola" then
			index += 1
			local s = child:FindFirstChildOfClass("UIScale") or new("UIScale", { Parent = child })
			s.Scale = 0
			task.delay(0.06 + index * 0.08, function()
				tween(s, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
			end)
		end
	end
	local ribbon = logo:FindFirstChild("Cinta")
	if ribbon then
		local s = ribbon:FindFirstChildOfClass("UIScale") or new("UIScale", { Parent = ribbon })
		s.Scale = 0.2
		task.delay(0.45, function()
			tween(s, 0.55, { Scale = 1 }, Enum.EasingStyle.Back)
		end)
	end
end

return Logo

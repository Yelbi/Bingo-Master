-- Ajustes: volumen de música y efectos, menos efectos, el cantor con voz y repetir el tutorial. Se guardan con el progreso
-- (Economy.saveSettings). Los cartones por partida se eligen en el propio juego, entre partidas.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Ui)
local Audio = require(script.Parent.Audio)
local C, F = Ui.C, Ui.F

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local gui, body = Ui.window("Settings", "AJUSTES", 660, 580, "sliders", Color3.fromHex("#C9D2F5"))
local BW, BH = body.Size.X.Offset, body.Size.Y.Offset
local compact = BH < 400
local ROW_H = if compact then 62 else 72
local STEP = ROW_H + (if compact then 8 else 10)
local LEVELS = { 0, 0.25, 0.5, 0.75, 1 }

local current = { music = 0.5, sfx = 0.75, calm = false, voice = true }
local renderers = {}

local function save()
	-- solo lo de esta ventana: los cartones por partida se eligen en el propio juego
	Remotes.SaveSettings:FireServer({ music = current.music, sfx = current.sfx, calm = current.calm, voice = current.voice })
	for _, r in renderers do
		r()
	end
end

-- Fila en su tarjeta: icono redondo, título y una línea de ayuda.
local function rowFrame(icon: string, text: string, sub: string, y: number, color: Color3): Frame
	local row = Ui.new("Frame", { Position = UDim2.fromOffset(20, y), Size = UDim2.fromOffset(BW - 40, ROW_H), Parent = body })
	Ui.tile(row, nil, 14)
	local size = ROW_H - 24
	local badge = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), Size = UDim2.fromOffset(size, size), BackgroundColor3 = color, Parent = row,
	}, { Ui.round(), Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 190)) }) })
	Ui.icon(icon, math.floor(size * 0.56), C.ink, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = badge }, color)
	local x = 14 + size + 14
	Ui.label({ Text = text, TextSize = if compact then 18 else 20, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, if compact then 8 else 12), Size = UDim2.fromOffset(300, 24), Parent = row })
	Ui.label({
		Text = sub, FontFace = F.body, TextSize = if compact then 13 else 14, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(x, if compact then 32 else 38), Size = UDim2.fromOffset(BW - 40 - x - 250, 20), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
	})
	return row
end

-- Volumen en 5 pasos: una barra de segmentos que se llenan hasta el elegido.
local function volumeRow(key: string, icon: string, text: string, sub: string, y: number, color: Color3)
	local row = rowFrame(icon, text, sub, y, color)
	local w, gap = if compact then 40 else 44, 5
	local buttons = {}
	for i, level in LEVELS do
		local b = Ui.button({
			Text = if level == 0 then "0" else tostring(level * 100), FontFace = F.number, TextSize = 13,
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14 - (#LEVELS - i) * (w + gap), 0.5, 0), Size = UDim2.fromOffset(w, ROW_H - 30),
			Parent = row,
		}, { Ui.corner(8) })
		b.Activated:Connect(function()
			current[key] = level
			save()
			Audio.play("click")
		end)
		buttons[i] = b
	end
	table.insert(renderers, function()
		local value = current[key] or 0
		for i, b in buttons do
			local filled = LEVELS[i] <= value + 0.01
			local on = math.abs(value - LEVELS[i]) < 0.01
			b.BackgroundColor3 = if filled then color else C.night
			b.BackgroundTransparency = if filled then 0 else 0.4
			b.TextColor3 = if filled then C.ink else C.dim
			b.Size = UDim2.fromOffset(w, if on then ROW_H - 24 else ROW_H - 32)
		end
	end)
end

-- Interruptor: pista redondeada con una bolita que se desliza.
local function toggleRow(key: string, icon: string, text: string, sub: string, y: number, color: Color3)
	local row = rowFrame(icon, text, sub, y, color)
	local TW, TH = 84, 42 -- que se pueda tocar bien en el móvil
	local track = Ui.button({
		Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0), Size = UDim2.fromOffset(TW, TH), Parent = row,
	}, { Ui.round(), Ui.stroke(Color3.new(1, 1, 1), 1, 0.8) })
	local knob = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, TH / 2, 0.5, 0), Size = UDim2.fromOffset(TH - 8, TH - 8), BackgroundColor3 = C.cell, Parent = track,
	}, { Ui.round(), Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 205, 220)) }) })
	local label = Ui.label({
		Text = "", TextSize = 13, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -TW - 30, 0.5, 0), Size = UDim2.fromOffset(40, 20),
		TextXAlignment = Enum.TextXAlignment.Right, Parent = row,
	})
	track.Activated:Connect(function()
		current[key] = not current[key]
		save()
		Audio.play("click")
	end)
	table.insert(renderers, function()
		local on = current[key] == true
		Ui.tween(knob, { Position = UDim2.new(0, if on then TW - TH / 2 else TH / 2, 0.5, 0) }, 0.22, Enum.EasingStyle.Back)
		track.BackgroundColor3 = if on then color else C.night
		label.Text = if on then "SÍ" else "NO"
		label.TextColor3 = if on then color else C.dim
	end)
end

volumeRow("music", "note", "MÚSICA", "La música de fondo del juego.", 0, C.cyan)
volumeRow("sfx", "levels", "EFECTOS DE SONIDO", "Bolas, sellos, botones y celebraciones.", STEP, C.lime)
toggleRow("calm", "moon", "MENOS EFECTOS", "Sin confeti ni animaciones grandes al ganar.", STEP * 2, C.violet)
toggleRow("voice", "mic", "CANTOR CON VOZ", "Dice en voz alta cada bola que sale.", STEP * 3, C.magenta)

local tutorialRow = rowFrame("?", "TUTORIAL", "Vuelve a jugar la partida guiada, paso a paso.", STEP * 4, C.gold)
local tutorial = Ui.button({
	Text = "VER OTRA VEZ", TextSize = 16, BackgroundColor3 = C.gold,
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0), Size = UDim2.fromOffset(150, ROW_H - 28), Parent = tutorialRow,
}, { Ui.round() })
tutorial.Activated:Connect(function()
	Audio.play("click")
	gui.Enabled = false
	player:SetAttribute("ShowTutorial", true)
end)
local footer = Ui.label({
	Text = "", FontFace = F.body, TextSize = 14, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(24, BH - 30), Size = UDim2.fromOffset(BW - 48, 22), Parent = body,
})

for _, r in renderers do
	r()
end
Ui.onProfile(function(p)
	for k in current do
		local v = p.settings and p.settings[k]
		if v ~= nil then
			current[k] = v
		end
	end
	footer.Text = if p.readonly then "Ahora mismo tu progreso no se guarda: los ajustes valen solo en esta sesión." else "Tus ajustes se guardan con tu progreso."
	for _, r in renderers do
		r()
	end
end)
gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if gui.Enabled then
		Audio.play("open")
	end
end)

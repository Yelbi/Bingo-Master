-- Menú de inicio: se muestra al entrar y desde el botón LOBBIES del HUD.
-- Elegir un lobby lleva al jugador allí, con una cortina que tapa el viaje. Cada lobby de modo tiene su propio
-- mapa; en todos se juega desde que llegas (sentarse en las mesas es opcional).
-- Arriba el logo; en el centro el lobby principal y los cuatro modos, cada uno con un cartoncito de muestra (con los
-- lobbies de modo cerrados, Bingo.MODE_LOBBIES, solo el principal, más ancho y centrado); abajo, tienda, misiones,
-- ranking, ajustes e invitar amigos.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")

local Bingo = require(ReplicatedStorage.Shared.Bingo)
local Logo = require(ReplicatedFirst:WaitForChild("Logo"))
local Ui = require(script.Parent.Ui)
local Audio = require(script.Parent.Audio)
local Dock = require(script.Parent.Dock)
local C, F = Ui.C, Ui.F

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local state = ReplicatedStorage:WaitForChild("LobbyState")

local gui, root = Ui.screen("Menu", player:WaitForChild("PlayerGui"), 0)
gui.DisplayOrder = 10

-- Medidas: 1280×720, o 520 de alto en móvil apaisado (Ui.compact)
local compact = Ui.compact
local W = Ui.W
local WHITE = Color3.new(1, 1, 1)
local CONTENT = if compact then math.min(W - 48, 1000) else 1000
local X0 = (W - CONTENT) // 2
local LOGO_SCALE = if compact then 0.46 else 0.8
local LOGO_Y = if compact then 0 else 12
local TAGLINE_Y = if compact then 100 else 192
local CARDS_Y = if compact then 126 else 230
local CARDS_H = if compact then 306 else 386
local GAP = if compact then 10 else 14
local BIG_W = math.floor(CONTENT * (if compact then 0.38 else 0.4))
local SMALL_W = (CONTENT - BIG_W - 2 * GAP) // 2
local SMALL_H = (CARDS_H - GAP) // 2
local DOCK_Y = CARDS_Y + CARDS_H + (if compact then 12 else 20)
local SINGLE = not Bingo.MODE_LOBBIES -- solo se juega en el principal: su tarjeta sola, sin RECOMENDADO
local SINGLE_W = if compact then math.floor(CONTENT * 0.62) else 600
local LETTERS = {
	Color3.fromHex("#2FB8FF"), Color3.fromHex("#FF2E88"), Color3.fromHex("#DFE4FF"),
	Color3.fromHex("#B6FF3B"), Color3.fromHex("#FFC53D"),
}

-- Una bola de bingo dibujada: aro de color, cara blanca y su número.
local function ball(text: string, color: Color3, props: { [string]: any }): Frame
	props.BackgroundColor3 = color
	local b = Ui.new("Frame", props, {
		Ui.round(), Ui.stroke(C.night, 2, 0.5),
		Ui.new("UIGradient", { Rotation = 55, Color = ColorSequence.new(WHITE, Color3.fromRGB(150, 150, 175)) }),
	})
	local face = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.62),
		BackgroundColor3 = C.cell, BackgroundTransparency = b.BackgroundTransparency, Parent = b,
	}, { Ui.round() })
	if string.find(text, "^rbxassetid://") then -- la de la Lotería lleva un dibujo
		Ui.image(text, 0.88, { ImageTransparency = b.BackgroundTransparency, Parent = face })
	else
		Ui.label({
			Text = text, FontFace = F.number, TextScaled = true, TextColor3 = C.ink, TextTransparency = b.BackgroundTransparency,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.72, 0.6), Parent = face,
		})
	end
	Ui.new("Frame", { -- brillo
		Position = UDim2.fromScale(0.2, 0.12), Size = UDim2.fromScale(0.26, 0.12), Rotation = -35,
		BackgroundColor3 = WHITE, BackgroundTransparency = 0.5 + b.BackgroundTransparency / 2, Parent = b,
	}, { Ui.round() })
	return b
end

-- Sube y baja suavemente, sin parar.
local function bob(obj: GuiObject, amount: number, period: number)
	local info = TweenInfo.new(period, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	TweenService:Create(obj, info, { Position = obj.Position + UDim2.fromOffset(0, -amount) }):Play()
end

-- Fondo: degradado de noche, un resplandor cálido detrás del logo y bolas muy tenues que suben despacio.
local backdrop = nil
for _, child in gui:GetChildren() do
	if child:IsA("Frame") and child ~= root then
		backdrop = child
	end
end
backdrop.ZIndex = 0
backdrop.BackgroundColor3 = WHITE
Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromHex("#283A8C"), Color3.fromHex("#070B20")), Parent = backdrop })
root.ZIndex = 2
local drift = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1, Parent = gui })
for k, alpha in { 0.955, 0.94, 0.925 } do
	local size = 0.9 - k * 0.2
	Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, if compact then 0.1 else 0.16), Size = UDim2.fromScale(size, size),
		SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundColor3 = Color3.fromHex("#FFD98A"), BackgroundTransparency = alpha, BorderSizePixel = 0, Parent = drift,
	}, { Ui.round() })
end
local DRIFT_COLORS = { C.magenta, C.cyan, C.gold, C.lime, C.violet }
for k = 1, 10 do
	local size = 0.05 + math.random() * 0.07
	local b = ball(tostring(math.random(1, 75)), DRIFT_COLORS[k % #DRIFT_COLORS + 1], {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(size, size), SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundTransparency = 0.84, Parent = drift,
	})
	task.spawn(function()
		local y = math.random() * 1.2 -- la primera vez salen ya repartidas por la pantalla
		while true do
			local x = 0.03 + math.random() * 0.94
			b.Position = UDim2.fromScale(x, y)
			local seconds = (y + 0.2) / 1.4 * (22 + math.random() * 12)
			Ui.tween(b, {
				Position = UDim2.fromScale(x + (math.random() - 0.5) * 0.1, -0.2), Rotation = b.Rotation + math.random(-50, 50),
			}, seconds, Enum.EasingStyle.Linear).Completed:Wait()
			y = 1.2
		end
	end)
end

-- Logo (el mismo de la pantalla de carga)
local logo = Logo.new(root, LOGO_SCALE)
logo.AnchorPoint = Vector2.new(0.5, 0)
logo.Position = UDim2.fromOffset(W / 2, LOGO_Y)
local tagline = Ui.label({
	Text = if SINGLE then "PULSA JUGAR PARA EMPEZAR" else "ELIGE DÓNDE QUIERES JUGAR", TextSize = if compact then 15 else 19, TextColor3 = C.sub,
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(W / 2, TAGLINE_Y), Size = UDim2.fromOffset(700, 26), Parent = root,
})
-- dos rayitas a los lados del lema
for _, side in { -1, 1 } do
	Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, side * (if compact then 150 else 190), 0.5, 0), Size = UDim2.fromOffset(if compact then 70 else 110, 2),
		BackgroundColor3 = C.sub, BackgroundTransparency = 0.5, BorderSizePixel = 0, Parent = tagline,
	}, {
		Ui.new("UIGradient", {
			Transparency = NumberSequence.new(if side < 0 then 1 else 0, if side < 0 then 0 else 1),
		}),
	})
end

local byKey = {}
for _, info in Bingo.LOBBIES do
	byKey[info.key] = info
end

-- Cartoncito de muestra de cada modo: cómo es su cartón (5×5, 3×9, tabla con dibujos o 4×4 por colores).
local function preview(key: string, width: number, parent: Instance): Frame
	local m = Bingo.MODES[key]
	local pad, gap, head = 5, 2, 6
	local cell = math.floor((width - 2 * pad - gap * (m.cols - 1)) / m.cols)
	local height = 2 * pad + head + 3 + m.rows * cell + (m.rows - 1) * gap
	local card = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(width, height), BackgroundColor3 = Color3.fromHex("#1A2560"), Parent = parent,
	}, { Ui.corner(7), Ui.stroke(Color3.fromHex(m.color), 1.5, 0.3) })
	Ui.gloss(card, 0.25)
	-- cabecera: las letras B-I-N-G-O, los cuatro colores del 80 o el color del modo
	local heads = if m.balls == 75 then 5 elseif m.balls == 80 then 4 else 1
	for c = 1, heads do
		local w = if heads == 1 then width - 2 * pad else cell
		Ui.new("Frame", {
			Position = UDim2.fromOffset(pad + (c - 1) * (cell + gap), pad), Size = UDim2.fromOffset(w, head), BorderSizePixel = 0,
			BackgroundColor3 = if m.balls == 75 then LETTERS[c] elseif m.balls == 80 then Color3.fromHex(Bingo.COLORS80[c]) else Color3.fromHex(m.color),
		}, { Ui.corner(2) }).Parent = card
	end
	local sample = m.generate()
	local marked = { [1] = true, [7] = true, [13] = true, [19] = true, [25] = true, [12] = true, [3] = true, [20] = true }
	for idx = 1, m.rows * m.cols do
		local r, c = (idx - 1) // m.cols, (idx - 1) % m.cols
		local v = sample[idx]
		local free = v == 0 and m.free
		local base = if v == 0 and not m.free then Color3.fromHex("#E9DDE8")
			elseif m.balls == 80 then WHITE:Lerp(Color3.fromHex(Bingo.COLORS80[c + 1]), 0.3)
			else WHITE
		local box = Ui.new("Frame", {
			Position = UDim2.fromOffset(pad + c * (cell + gap), pad + head + 3 + r * (cell + gap)), Size = UDim2.fromOffset(cell, cell),
			BackgroundColor3 = if free then C.gold else base, BorderSizePixel = 0, Parent = card,
		}, { Ui.corner(2) })
		local icon = v ~= 0 and Bingo.ballIcon(m, v)
		if icon then
			Ui.image(icon, 0.86, { Parent = box })
		elseif v ~= 0 and marked[idx] then
			Ui.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.7, 0.7),
				BackgroundColor3 = C.magenta, BorderSizePixel = 0, Parent = box,
			}, { Ui.round() })
		end
	end
	return card
end

-- Píldora con los jugadores que hay ahora en el lobby.
local function playersPill(folder: Instance, parent: Instance, props: { [string]: any }): TextLabel
	props.Text = ""
	props.FontFace = F.bodyBold
	props.TextSize = if compact then 13 else 14
	props.TextColor3 = C.text
	props.BackgroundTransparency = 0.35
	props.BackgroundColor3 = C.night
	props.AutomaticSize = Enum.AutomaticSize.X
	props.Parent = parent
	local pill = Ui.label(props, { Ui.round(), Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 12) }) })
	local function refresh()
		local n = folder:GetAttribute("Players") or 0
		local friends = Ui.friendsIn(folder.Name)
		pill.Text = (if n == 0 then "○  ¡sé el primero!" elseif n == 1 then "●  1 jugando" else "●  " .. n .. " jugando")
			.. (if friends == 1 then "  ·  1 amigo" elseif friends > 1 then "  ·  " .. friends .. " amigos" else "")
		pill.TextColor3 = if n > 0 then C.lime else C.sub
	end
	folder:GetAttributeChangedSignal("Players"):Connect(refresh)
	refresh()
	task.spawn(function() -- los amigos se mueven entre lobbies sin que cambie el total
		while true do
			task.wait(2)
			if gui.Enabled then
				refresh()
			end
		end
	end)
	return pill
end

local busy = false
local holders = {} -- las tarjetas, en orden, para la animación de entrada
local recTags: { [string]: TextLabel } = {} -- RECOMENDADO de cada tarjeta (solo se ve en una: refreshRecommended)
local function lobbyCard(info, x: number, y: number, w: number, h: number, big: boolean)
	local color = Color3.fromHex(info.color)
	-- el soporte lleva la tarjeta y su sombra: es lo que entra animado; la tarjeta crece un poco al pasar por encima
	local holder = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x + w / 2, y + h / 2), Size = UDim2.fromOffset(w, h),
		BackgroundTransparency = 1, Parent = root,
	})
	table.insert(holders, holder)
	local card = Ui.button({ Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 2, ClipsDescendants = false, Parent = holder })
	Ui.surface(card, color, color:Lerp(Color3.fromHex("#1B2766"), 0.72), Color3.fromHex("#0D143C"), 18)
	Ui.shadow(card, 18, 1.2)
	-- franja de color arriba y un velo del color del lobby que se apaga hacia abajo
	Ui.new("Frame", { BackgroundColor3 = color, BorderSizePixel = 0, Position = UDim2.fromOffset(20, 0), Size = UDim2.new(1, -40, 0, 4), Parent = card }, { Ui.corner(2) })
	Ui.new("Frame", { Size = UDim2.fromScale(1, 0.55), BackgroundColor3 = color, BackgroundTransparency = 0.82, BorderSizePixel = 0, Parent = card }, {
		Ui.corner(18), Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0, 1) }),
	})
	local m = info.mode and Bingo.MODES[info.mode]
	local over = if compact then 12 else 13
	local nameSize = if big then (if compact then 32 else 44) else (if compact then 24 else 30)
	local subSize = if compact then 13 else 15
	local y0 = if compact then 10 else 16
	Ui.label({ Text = "LOBBY", TextSize = over, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, y0), Size = UDim2.fromOffset(120, over + 4), Parent = card })
	local name = if m then m.name else "PRINCIPAL"
	Ui.label({
		Text = name, TextSize = nameSize, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, y0 + over + 2),
		Size = UDim2.fromOffset(w - 36, nameSize + 6), Parent = card,
	}, { Ui.new("UIStroke", { Color = C.night, Thickness = 2, Transparency = 0.5 }) })
	local subY = y0 + over + nameSize + 10
	Ui.label({
		Text = info.sub, FontFace = F.bodyBold, TextSize = subSize, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(18, subY), Size = UDim2.fromOffset(if big then w - 36 else w * 0.55, subSize + 4), Parent = card,
	})
	Ui.label({
		Text = info.place, FontFace = F.bodyBold, TextSize = subSize - 1, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(18, subY + subSize + 6), Size = UDim2.fromOffset(if big then w - 36 else w * 0.55, subSize + 4), Parent = card,
	})
	local folder = state:WaitForChild(info.key)
	if info.open then
		playersPill(folder, card, {
			AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, if compact then -10 else -14), Size = UDim2.fromOffset(0, if compact then 24 else 28),
		})
	end
	local turboW = if compact then 62 else 70
	recTags[info.key] = Ui.label({
		Text = "RECOMENDADO", TextSize = if big then (if compact then 12 else 14) else (if compact then 11 else 12), TextColor3 = C.ink,
		BackgroundTransparency = 0, BackgroundColor3 = C.lime, AnchorPoint = Vector2.new(1, 0),
		Position = if big then UDim2.new(1, -16, 0, y0 + 2) else UDim2.new(1, -12 - turboW - 8, 0, y0),
		Size = if big then UDim2.fromOffset(if compact then 104 else 122, if compact then 22 else 26) else UDim2.fromOffset(if compact then 92 else 104, if compact then 18 else 20),
		Visible = big and not SINGLE, Parent = card,
	}, { Ui.round() })
	if big then
		-- los cuatro modos en arco alrededor de una bola sorpresa
		local cy = if compact then 0.56 else 0.55
		local size = if compact then 46 else 62
		local rx, ry = if compact then 118 else 150, if compact then 44 else 60
		for k, key in Bingo.ORDER do
			local mm = Bingo.MODES[key]
			local angle = math.rad(({ -165, -125, -55, -15 })[k])
			local b = ball(if mm.deck then Bingo.ICONS[1] else tostring(mm.balls), Color3.fromHex(mm.color), {
				AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), Rotation = (k - 2.5) * 10,
				Position = UDim2.new(0.5, math.cos(angle) * rx, cy, math.sin(angle) * ry + ry * 0.55), Parent = card,
			})
			bob(b, 4, 1.4 + k * 0.27)
		end
		local surprise = ball("?", C.gold, {
			AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size * 1.35, size * 1.35),
			Position = UDim2.new(0.5, 0, cy, if compact then 12 else 18), Parent = card,
		})
		bob(surprise, 5, 2.1)
		Ui.label({
			Text = "Cada partida sale un modo distinto, siempre a velocidad normal y con tres etapas: línea, figura y cartón lleno.",
			FontFace = F.body, TextSize = if compact then 13 else 15, TextColor3 = C.sub, TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Bottom,
			AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 18, 1, if compact then -42 else -54), Size = UDim2.new(1, -36, 0, if compact then 36 else 44), Parent = card,
		})
		local play = Ui.label({
			Text = "JUGAR  ▶", TextSize = if compact then 16 else 19, TextColor3 = C.ink, BackgroundTransparency = 0, BackgroundColor3 = C.lime,
			AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, if compact then -8 else -12), Size = UDim2.fromOffset(if compact then 100 else 124, if compact then 28 else 34), Parent = card,
		}, { Ui.round() })
		Ui.gloss(play, 0.2)
		Ui.shine(card, 6)
	else
		Ui.label({
			Text = "TURBO", TextSize = if compact then 11 else 12, TextColor3 = C.ink, BackgroundTransparency = 0, BackgroundColor3 = C.gold,
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, y0), Size = UDim2.fromOffset(turboW, if compact then 18 else 20), Parent = card,
		}, { Ui.round() })
		-- cartoncito de muestra, algo girado, con una bola del modo delante
		local pw = if m.cols > 5 then (if compact then 90 else 96) else (if compact then 64 else 80)
		local p = preview(info.mode, pw, card)
		p.Position = UDim2.new(1, -pw / 2 - (if compact then 12 else 16), 0.58, 0)
		p.Rotation = 5
		bob(p, 3, 1.9 + #info.key * 0.05)
		local bs = if compact then 36 else 44
		local b = ball(if m.deck then Bingo.ICONS[1] else tostring(m.balls), color, {
			AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(bs, bs), Rotation = -10,
			Position = UDim2.new(1, -pw - (if compact then 10 else 14), 1, -bs / 2 - (if compact then 8 else 12)), Parent = card,
		})
		bob(b, 3, 1.6 + #info.key * 0.07)
	end
	if not info.open then
		-- cerrado hasta que haya más jugadores: la tarjeta se ve (lo que vendrá) bajo un velo con un candado
		local veil = Ui.new("Frame", {
			Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.night, BackgroundTransparency = 0.28, BorderSizePixel = 0, ZIndex = 5, Parent = card,
		}, { Ui.corner(18) })
		Ui.icon("lock", if compact then 22 else 28, C.text, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.5, -4), Parent = veil })
		Ui.label({
			Text = "SE ABRE CON MÁS JUGADORES", TextSize = if compact then 12 else 14, TextColor3 = C.text, TextWrapped = true,
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 4), Size = UDim2.new(1, -24, 0, 34), Parent = veil,
		})
	end
	card.Activated:Connect(function()
		if busy then
			return
		end
		if not info.open then
			Ui.toast("Los lobbies de cada modo se abrirán cuando haya más jugadores. ¡Todos al principal!", C.gold)
			return
		end
		busy = true
		Audio.play("click")
		-- la cortina tapa el viaje: el menú se cierra y el personaje cambia de mapa sin que se vea el salto
		Ui.transition(info.name, info.place, color, function()
			if Remotes.ChooseLobby:InvokeServer(info.key) then
				gui.Enabled = false
			end
		end)
		busy = false
	end)
end

-- Principal grande a la izquierda; los modos en una cuadrícula de 2×2 (o el principal solo, en el centro).
if SINGLE then
	lobbyCard(Bingo.LOBBIES[1], (W - SINGLE_W) // 2, CARDS_Y, SINGLE_W, CARDS_H, true)
else
	lobbyCard(Bingo.LOBBIES[1], X0, CARDS_Y, BIG_W, CARDS_H, true)
	for i = 2, #Bingo.LOBBIES do
		local k = i - 2
		lobbyCard(Bingo.LOBBIES[i], X0 + BIG_W + GAP + (k % 2) * (SMALL_W + GAP), CARDS_Y + (k // 2) * (SMALL_H + GAP), SMALL_W, SMALL_H, false)
	end
end

-- RECOMENDADO va al lobby con más gente: con pocos jugadores, mejor todos juntos. Sin nadie (o empate), el principal.
local function refreshRecommended()
	if SINGLE then
		return
	end
	local best, bestN = Bingo.LOBBIES[1].key, 0
	for _, info in Bingo.LOBBIES do
		local n = state:WaitForChild(info.key):GetAttribute("Players") or 0
		if info.open and n > bestN then
			best, bestN = info.key, n
		end
	end
	for key, tag in recTags do
		if tag.Visible ~= (key == best) and key == best then
			Ui.pop(tag, 0, 0.6)
		end
		tag.Visible = key == best
	end
end
refreshRecommended()
task.spawn(function()
	while true do
		task.wait(2)
		if gui.Enabled then
			refreshRecommended()
		end
	end
end)

-- Tienda, misiones, ranking, ajustes e invitar amigos
local DOCK_W, DOCK_H = if compact then 140 else 156, if compact then 42 else 48
local dock = Ui.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(W / 2, DOCK_Y),
	Size = UDim2.fromOffset(5 * DOCK_W + 40, DOCK_H), BackgroundTransparency = 1, Parent = root,
})
Dock.new(dock, 5, DOCK_W, DOCK_H, 10, if compact then 16 else 18, false, true)

-- Cerrar el menú solo tiene sentido si ya estás en un lobby.
local close = Ui.button({
	Text = "", Position = UDim2.fromOffset(W - (if compact then 60 else 84), if compact then 64 else 84), Size = UDim2.fromOffset(46, 46), Parent = root,
}, { Ui.round() })
Ui.surface(close, C.sub, Color3.fromHex("#2C3C90"), Color3.fromHex("#151D50"), 23)
-- la × va en una etiqueta hija: el degradado de la superficie tiñe de azul oscuro el texto del propio botón
Ui.label({ Text = "×", FontFace = F.number, TextSize = 30, Size = UDim2.fromScale(1, 1), Parent = close }) -- Oswald no trae "✕"
close.Activated:Connect(function()
	Audio.play("click")
	gui.Enabled = false
end)
local function refreshClose()
	close.Visible = player:GetAttribute("Lobby") ~= nil
end
player:GetAttributeChangedSignal("Lobby"):Connect(refreshClose)
refreshClose()

-- Entrada: las bolas del logo caen, las tarjetas aparecen una tras otra y al final los botones.
local function appear(obj: GuiObject, delay: number, from: number)
	obj.Visible = false
	task.delay(delay, function()
		obj.Visible = true
		Ui.pop(obj, 0, from)
	end)
end
local function enter()
	Logo.enter(logo)
	tagline.TextTransparency = 1
	task.delay(0.4, function()
		Ui.tween(tagline, { TextTransparency = 0 }, 0.5)
	end)
	for i, holder in holders do
		appear(holder, 0.2 + i * 0.08, 0.75)
	end
	appear(dock, 0.3 + #holders * 0.08, 0.8)
end
gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if gui.Enabled then
		enter()
	end
end)
-- la primera vez, cuando se retira la pantalla de carga
local function firstEnter()
	if gui.Enabled then
		enter()
	end
end
if player:GetAttribute("Loaded") then
	firstEnter()
else
	player:GetAttributeChangedSignal("Loaded"):Once(firstEnter)
end

-- Al cruzar un portal, el servidor marca Travel y espera a que la cortina tape la pantalla antes del salto.
player:GetAttributeChangedSignal("Travel"):Connect(function()
	local key = player:GetAttribute("Travel")
	local info = key and byKey[key]
	if info then
		Ui.transition(info.name, info.place, Color3.fromHex(info.color), function()
			local started = os.clock()
			while player:GetAttribute("Lobby") ~= key and os.clock() - started < 3 do
				task.wait(0.05)
			end
			-- cruzar el portal es elegir lobby: si el menú estaba abierto, se cierra como al pulsar una tarjeta
			if player:GetAttribute("Lobby") == key then
				gui.Enabled = false
			end
		end)
	end
end)

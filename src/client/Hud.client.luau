-- HUD de partida: a la izquierda, una columna con el lobby, la bola, las 3 etapas y los botones; a la derecha,
-- hasta 6 cartones, lo más grandes que quepan.
-- Siempre hay tres botones: cantar (apagado entre partidas), POTENCIADORES y OCULTAR (los menús salen al ocultar);
-- junto a OCULTAR, los cartoncitos con cuántos cartones juegas: abren una fila para cambiarlo, también a mitad de
-- partida (vale al momento: el servidor quita o devuelve cartones de tu montón).
-- Con una lupa activa (atributo Hint del jugador = la partida), el número que acaba de salir se ilumina en turquesa,
-- con una lupa en su esquina.
-- Las marcas son locales; al cantar se mandan al servidor, que es quien decide.
-- Se puede ocultar para ver el mundo (atributo Expanded del ScreenGui); se abre solo al empezar otra partida y al
-- sentarse.
-- Mientras se enseña a quien ganó una etapa (atributo Showcase del lobby) se aparta del todo: la cámara va a los
-- ganadores (Winners.client.luau).
-- Entre partidas, en el sitio de los cartones, un panel grande: los ganadores de cada etapa con su avatar, el modo
-- de la próxima partida (atributo NextMode del lobby) con su cuenta atrás, cuántos cartones jugar (gratis, de 1 a 6)
-- y, en los lobbies de un modo, el voto de NORMAL o TURBO.
-- Jugando, encima de los cartones, lo que te falta para cantar la etapa; a falta de 2 y de 1 se resaltan las casillas
-- que te acercan.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Bingo = require(ReplicatedStorage.Shared.Bingo)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Ui = require(script.Parent.Ui)
local Audio = require(script.Parent.Audio)
local Looks = require(script.Parent.Looks)
local Dock = require(script.Parent.Dock)
local C, F = Ui.C, Ui.F

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local state = ReplicatedStorage:WaitForChild("LobbyState")

local LETTERS = {
	Color3.fromHex("#2FB8FF"), Color3.fromHex("#FF2E88"), Color3.fromHex("#DFE4FF"),
	Color3.fromHex("#B6FF3B"), Color3.fromHex("#FFC53D"),
}
local COLORS80 = {}
for i, hex in Bingo.COLORS80 do
	COLORS80[i] = Color3.fromHex(hex)
end
local WHITE = Color3.new(1, 1, 1)
local function fade(): NumberSequence -- línea que se apaga en los extremos
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) })
end

-- Medidas: 1280×720 (ordenador y tablet) o 520 de alto (móvil apaisado, Ui.compact).
-- A la izquierda, una columna de tres paneles: el de la bola (el lobby, la bola con su cuenta atrás y las
-- anteriores), el de las etapas y el de los botones. Empieza por debajo de los botones de Roblox (en el móvil
-- bajan hasta ~80 del lienzo). Los cartones ocupan todo lo demás, de arriba abajo (la barra de monedas se esconde
-- mientras se ven).
local compact = Ui.compact
local RB_RIGHT, RB_BOTTOM = Ui.robloxCorner() -- hasta dónde llegan los botones de Roblox (x a su derecha, y debajo)
local M = if compact then 10 else 16
local SIDE = if compact then 200 else 224
local PAD_SIDE = if compact then 9 else 14
local INNER = SIDE - 2 * PAD_SIDE
local LEFT_TOP = math.max(if compact then 60 else 64, math.ceil(RB_BOTTOM) + 4)
local BOTTOM = Ui.H - (if compact then 10 else 14)
local CARDS_X = M + SIDE + (if compact then 8 else 12)
local CARDS_W = Ui.W - CARDS_X - M
local TOP = if compact then 10 else 14 -- los cartones suben hasta arriba (placeCards los aparta de los botones de Roblox)
local CARDS_H = BOTTOM - TOP
local SEP = if compact then 6 else 10 -- entre los paneles de la columna
-- y de cada pieza dentro del panel de la bola (ballX, ballY = centro de la bola); filas de etapas y botones.
-- En el móvil la bola va a la izquierda y las 4 anteriores a su derecha, de 2 en 2: así todo cabe más grande.
local L = if compact
	then {
		lobby = 6, lobbyH = 18, lobbySize = 15, sub = 6, subH = 18, subSize = 14,
		socket = 84, ring = 78, ringT = 5, ball = 62, ballX = PAD_SIDE + 42, ballY = 70, name = 116, nameH = 18, nameSize = 14,
		tray = 28, trayX = PAD_SIDE + 92, trayW = INNER - 92, trayH = 84, recentSize = 38, recent = 4, gameH = 140,
		stagePad = 5, stageRow = 32, stageGap = 3, dot = 20, stageName = 15, stageStatus = 13,
		actPad = 8, claimH = 50, depth = 4, claimSize = 24, boostH = 40, boostSize = 15, hideH = 38, gap = 6, text = 15,
	}
	else {
		lobby = 9, lobbyH = 20, lobbySize = 17, sub = 29, subH = 16, subSize = 13,
		socket = 146, ring = 138, ringT = 6, ball = 112, ballX = SIDE // 2, ballY = 123, name = 200, nameH = 22, nameSize = 18,
		tray = 228, trayX = PAD_SIDE, trayW = INNER, trayH = 42, recentSize = 32, recent = 5, gameH = 280,
		stagePad = 8, stageRow = 36, stageGap = 4, dot = 24, stageName = 15, stageStatus = 13,
		actPad = 10, claimH = 76, depth = 5, claimSize = 32, boostH = 44, boostSize = 16, hideH = 40, gap = 8, text = 15,
	}
local STAGES_H = 2 * L.stagePad + 3 * L.stageRow + 2 * L.stageGap
local ACT_Y = LEFT_TOP + L.gameH + SEP + STAGES_H + SEP
local ACT_H = BOTTOM - ACT_Y
do -- en una pantalla aún más baja, los tres botones se encogen a la vez
	local fixed = 2 * L.actPad + L.depth + 2 * L.gap + 2
	local want = L.claimH + L.boostH + L.hideH
	if ACT_H < fixed + want then
		local k = math.max(0.6, (ACT_H - fixed) / want)
		L.claimH, L.boostH, L.hideH = math.floor(L.claimH * k), math.floor(L.boostH * k), math.floor(L.hideH * k)
	end
end
local DEPTH = if compact then 2 else 3 -- grosor de las casillas del cartón (se hunden al marcarlas)
local RING = if compact then 2 else 3 -- aro de una casilla: dorado si te acerca a cantar, turquesa con la lupa (dos más)
local OUTLINE = if compact then 2 else 2.5 -- borde del cartón más avanzado (uno más a falta de 1)

-- Estado del lobby (copiado de los atributos del servidor)
local folder: Folder? = nil
local lobbyInfo = nil
local phase, nextAt, gameId = "idle", 0, nil
local mode, stage = nil, 1
local figures: { number } = {} -- figura sorteada en cada etapa (0 = la etapa no es de figura)
local drawnList: { number } = {}
local drawnSet: { [number]: boolean } = {}
local winners = { {}, {}, {} }
local turbo, interval = false, Bingo.INTERVAL
local votesNormal, votesTurbo = 0, 0
-- Mis cartones
local cards: { { number } } = {}
local cardsMode, cardsGame = nil, nil
local marks: { { [number]: boolean } } = {}
local cells = {}
local outlines: { UIStroke } = {} -- borde fino de cada cartón (se ve en el más cercano a completar la etapa)
local badges: { { frame: Frame, stroke: UIStroke, number: TextLabel, shown: number? } } = {} -- el «Falta: n» de cada cartón
-- Lo que falta (paintCells): left[i] = casillas que le faltan al cartón i para la etapa en juego y best = lo que
-- le falta al más avanzado (math.huge = sin pista: no hay partida o alguien ya cantó la etapa).
local left: { number } = {}
local best = math.huge
-- Del perfil: aspecto de la tienda y ajustes
local profile = nil
local theme, dauber = Looks.card(nil), Looks.dauber(nil)
local shownLook = nil
local pickedCards: number? = nil -- lo que acabas de elegir, hasta que llega en el perfil
-- Cartones que juegas: lo que acabas de elegir o lo guardado en tu perfil.
local function chosenCards(): number
	local saved = profile and profile.settings and profile.settings.cards
	return pickedCards or (if typeof(saved) == "number" then saved else Bingo.DEFAULT_CARDS)
end
local hintOn = false -- la lupa está activa en esta partida (paintCells)
local expanded = true
local summary = nil -- lo ganado en la última partida (Remotes.Summary)

local gui, root = Ui.screen("Hud", playerGui)
gui.Enabled = false
gui:SetAttribute("Expanded", true)
local main = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = root })

local function panel(x: number, y: number, w: number, h: number, accent: Color3?, radius: number?): Frame
	local p = Ui.new("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 0.04, Parent = main })
	Ui.surface(p, accent, nil, nil, radius)
	Ui.shadow(p, radius or 16)
	return p
end

local function small(text: string, x: number, y: number, w: number, parent: Instance): TextLabel
	return Ui.label({
		Text = text, TextSize = if compact then 13 else 14, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 18), Parent = parent,
	})
end

local function ballColor(n: number?): Color3
	if not mode or not n then
		return C.dim
	elseif mode.balls == 75 then
		return LETTERS[(n - 1) // 15 + 1]
	elseif mode.balls == 80 then
		return COLORS80[(n - 1) // 20 + 1]
	end
	return Color3.fromHex(mode.color)
end


-- Bola con volumen: el color de su grupo con luz arriba a la izquierda y sombra abajo, un aro más oscuro, la cara
-- blanca (en el Americano, con la letra encima del número), un reflejo y su sombra debajo. ball.set(n) la pinta
-- (nil = vacía); ball.body es lo que gira cuando entra rodando.
local BLACK = Color3.new(0, 0, 0)
local function newBall(size: number, parent: Instance, props: { [string]: any }?)
	local small = size < 60
	local root = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent })
	for k, v in props or {} do
		root[k] = v
	end
	if small then -- apoyada en la bandeja (la grande ya tiene su hueco)
		Ui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.53, 0.97), Size = UDim2.fromScale(0.72, 0.14),
			BackgroundColor3 = BLACK, BackgroundTransparency = 0.6, BorderSizePixel = 0, Parent = root,
		}, { Ui.round() })
	end
	local body = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 2, Parent = root }, { Ui.round() })
	local shade = Ui.new("UIGradient", { Rotation = 45, Parent = body })
	local rim = Ui.new("UIStroke", { Thickness = math.max(1, size / 48), Transparency = 0.2, Parent = body })
	local face = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(if small then 0.74 else 0.64, if small then 0.74 else 0.64),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = body,
	}, { Ui.round(), Ui.new("UIGradient", { Rotation = 60, Color = ColorSequence.new(WHITE, Color3.fromRGB(212, 217, 232)) }) })
	local faceRing = Ui.new("UIStroke", { Thickness = math.max(1, size / 64), Transparency = 0.35, Parent = face })
	local letter = Ui.label({
		Text = "", FontFace = F.number, TextSize = math.floor(size * 0.15), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.25), Size = UDim2.fromScale(1, 0.3), Parent = face,
	})
	local number = Ui.label({
		Text = "–", FontFace = F.number, TextColor3 = C.ink, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.2, 0.8), Parent = face,
	})
	local picture = Ui.image("", 0.9, { Visible = false, Parent = face }) -- en la Lotería, el dibujo de la carta
	Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.32, 0.2), Size = UDim2.fromScale(0.42, 0.18), Rotation = -35,
		BackgroundColor3 = WHITE, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 2, Parent = body,
	}, { Ui.round(), Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0, 0.85) }) })
	local ball = { root = root, body = body }
	function ball.set(n: number?)
		local color = ballColor(n)
		shade.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, color:Lerp(WHITE, 0.4)), ColorSequenceKeypoint.new(0.5, color),
			ColorSequenceKeypoint.new(1, color:Lerp(BLACK, 0.4)),
		})
		rim.Color = color:Lerp(BLACK, 0.55)
		faceRing.Color = color:Lerp(BLACK, 0.1)
		local deck = n ~= nil and mode ~= nil and mode.deck == true
		local column = if n and mode and mode.balls == 75 and not small then (n - 1) // 15 + 1 else nil
		letter.Visible = column ~= nil
		if column then
			local light = 0.2126 * color.R + 0.7152 * color.G + 0.0722 * color.B
			letter.Text = string.sub("BINGO", column, column)
			letter.TextColor3 = color:Lerp(BLACK, if light > 0.7 then 0.55 else 0.3)
		end
		number.Position = UDim2.fromScale(0.5, if column then 0.62 else 0.5)
		number.TextSize = math.floor(size * (if column then 0.27 elseif small then 0.38 else 0.3))
		number.Text = if deck then "" elseif n then tostring(n) else "–"
		picture.Visible = deck
		picture.Image = if deck then Bingo.ballIcon(mode, n) or "" else ""
	end
	ball.set(nil)
	return ball
end

-- Cuenta atrás hasta la siguiente bola: un aro que se llena en el sentido del reloj. Son dos mitades recortadas,
-- cada una con un degradado de corte duro que gira (de 0 a 180° la derecha, de 180 a 360° la izquierda).
local function newRing(size: number, t: number, parent: Instance, center: UDim2)
	local holder = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = center, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent })
	Ui.new("Frame", { Position = UDim2.fromOffset(t, t), Size = UDim2.new(1, -2 * t, 1, -2 * t), BackgroundTransparency = 1, Parent = holder }, {
		Ui.round(), Ui.new("UIStroke", { Color = WHITE, Thickness = t, Transparency = 0.88 }),
	})
	local cut = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.499, 0), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 1),
	})
	local halves = {}
	for i, right in { true, false } do
		local clip = Ui.new("Frame", {
			Position = UDim2.fromScale(if right then 0.5 else 0, 0), Size = UDim2.fromScale(0.5, 1), BackgroundTransparency = 1, ClipsDescendants = true, Parent = holder,
		})
		local circle = Ui.new("Frame", {
			Position = UDim2.new(if right then -1 else 0, t, 0, t), Size = UDim2.new(2, -2 * t, 1, -2 * t), BackgroundTransparency = 1, Parent = clip,
		}, { Ui.round() })
		local stroke = Ui.new("UIStroke", { Thickness = t, Parent = circle })
		halves[i] = { stroke = stroke, gradient = Ui.new("UIGradient", { Transparency = cut, Parent = stroke }) }
	end
	local ring = { root = holder }
	function ring.set(p: number, color: Color3)
		p = math.clamp(p, 0, 1)
		halves[1].gradient.Rotation = math.min(p, 0.5) * 360
		halves[2].gradient.Rotation = math.max(p, 0.5) * 360
		halves[1].stroke.Color, halves[2].stroke.Color = color, color
	end
	ring.set(0, WHITE)
	return ring
end

-- Izquierda, arriba: el panel de la bola, con el lobby y su velocidad (o el modo que salió en el principal)
local gamePanel = panel(M, LEFT_TOP, SIDE, L.gameH)
gamePanel.Name = "PanelBola" -- los nombres de este archivo los usa el tutorial (Tutorial.client.luau) para señalar
-- en el móvil, una sola línea: el modo (o el lobby) y, a la derecha, cuántas bolas van
local lobbyLabel = Ui.label({
	Text = "", TextSize = L.lobbySize, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	Position = UDim2.fromOffset(PAD_SIDE, L.lobby), Size = UDim2.fromOffset(if compact then INNER - 56 else INNER, L.lobbyH), Parent = gamePanel,
})
local lobbySub = Ui.label({
	Text = "", FontFace = F.bodyBold, TextSize = L.subSize, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	Position = UDim2.fromOffset(PAD_SIDE, L.sub), Size = UDim2.fromOffset(INNER - 50, L.subH), Visible = not compact, Parent = gamePanel,
})
local ballCount = Ui.label({
	Text = "", FontFace = F.number, TextSize = L.subSize, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right,
	Position = UDim2.fromOffset(PAD_SIDE, L.sub), Size = UDim2.fromOffset(INNER, L.subH), Parent = gamePanel,
})
local ballCenter = UDim2.fromOffset(L.ballX, L.ballY)
-- el hueco donde cae la bola: hundido (más oscuro arriba, con luz en el borde de abajo) y teñido de su color
local SOCKET = Color3.fromHex("#070B22")
local socket = Ui.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = ballCenter, Size = UDim2.fromOffset(L.socket, L.socket),
	BackgroundColor3 = SOCKET, BackgroundTransparency = 0.15, BorderSizePixel = 0, Parent = gamePanel,
}, {
	Ui.round(),
	Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(110, 110, 130), WHITE) }),
	Ui.new("UIStroke", { Color = WHITE, Thickness = 1.5 }, { Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.95, 0.5) }) }),
})
local ring = newRing(L.ring, L.ringT, gamePanel, ballCenter)
ring.root.ZIndex = 2
local ringColor = WHITE
local bigBall = newBall(L.ball, gamePanel, { Position = ballCenter, ZIndex = 3 })
-- debajo, el nombre: la carta en la Lotería, la columna en el de 80; en los demás (el número ya lo dice la bola),
-- cuántas bolas van
local ballName = Ui.label({
	Text = "", TextSize = L.nameSize, TextTruncate = Enum.TextTruncate.AtEnd, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(SIDE / 2, L.name),
	Size = UDim2.fromOffset(INNER, L.nameH), Parent = gamePanel,
})
-- las anteriores (5 en fila; en el móvil, 4 de 2 en 2), en una bandeja hundida; al salir otra se corren un hueco
local tray = Ui.new("Frame", {
	Name = "Anteriores",
	Position = UDim2.fromOffset(L.trayX, L.tray), Size = UDim2.fromOffset(L.trayW, L.trayH), BackgroundColor3 = SOCKET, BackgroundTransparency = 0.25,
	BorderSizePixel = 0, Parent = gamePanel,
}, {
	if compact then Ui.corner(16) else Ui.round(),
	Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(110, 110, 130), WHITE) }),
	Ui.new("UIStroke", { Color = WHITE, Thickness = 1 }, { Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.95, 0.6) }) }),
})
local RS = L.recentSize
local slotGap = (L.trayW - 10 - L.recent * RS) / math.max(1, L.recent - 1)
local function slotAt(k: number): UDim2
	if compact then -- la más reciente arriba a la izquierda
		return UDim2.fromScale(0.25 + 0.5 * ((k - 1) % 2), 0.25 + 0.5 * ((k - 1) // 2))
	end
	return UDim2.new(0, 5 + RS / 2 + (k - 1) * (RS + slotGap), 0.5, -1)
end
local recent = {}
for k = 1, L.recent do
	recent[k] = newBall(RS, tray, { Position = slotAt(k), Visible = false })
end
-- el tablero con todas las bolas que salieron (Board.client.luau): se abre tocando la bandeja
local trayButton = Ui.new("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = tray })
trayButton.Activated:Connect(function()
	Audio.play("click")
	Ui.open("Board")
end)

-- Izquierda, en medio: las 3 etapas, una por fila: número, nombre (con la figura dibujada si es de figura) y,
-- debajo, quién la ganó o lo que te falta
local stagePanel = panel(M, LEFT_TOP + L.gameH + SEP, SIDE, STAGES_H)
stagePanel.Name = "Etapas"
local ROW_W = SIDE - 2 * L.stagePad
local chips = {}
for s = 1, 3 do
	local chip = Ui.new("Frame", {
		Position = UDim2.fromOffset(L.stagePad, L.stagePad + (s - 1) * (L.stageRow + L.stageGap)), Size = UDim2.fromOffset(ROW_W, L.stageRow),
		BackgroundColor3 = WHITE, BackgroundTransparency = 0.95, Parent = stagePanel,
	}, { Ui.corner(if compact then 8 else 10) })
	chips[s] = {
		frame = chip,
		stroke = Ui.new("UIStroke", { Color = C.lime, Thickness = 1.5, Transparency = 1, Parent = chip }),
		dot = Ui.label({
			Text = tostring(s), FontFace = F.number, TextSize = if compact then 11 else 14, TextColor3 = C.sub, BackgroundTransparency = 0, BackgroundColor3 = C.panel,
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(L.dot, L.dot), Parent = chip,
		}, { Ui.round() }),
		fig = Ui.new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, L.dot + 12, 0.5, 0), BackgroundTransparency = 1, Parent = chip }),
		name = Ui.label({ Text = "", TextSize = L.stageName, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = chip }),
		status = Ui.label({
			Text = "", FontFace = F.bodyBold, TextSize = L.stageStatus, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = chip,
		}),
		x0 = L.dot + 12, -- donde empiezan los textos (más a la derecha si hay figura)
		figKey = nil, current = false,
	}
end

-- Izquierda, abajo: los botones, los mismos jugando y entre partidas: cantar, POTENCIADORES y OCULTAR (los menús
-- están en la barra lateral que sale al ocultar los cartones).
local actionPanel = panel(M, ACT_Y, SIDE, ACT_H)
local playGroup = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = actionPanel })
-- OCULTAR esconde los cartones para ver el mundo (se conecta con setExpanded, más abajo)
local hideButtons: { TextButton } = {}
local function hideButton(props: { [string]: any }, width: number): TextButton
	props.Text = ""
	local b = Ui.button(props)
	Ui.surface(b, C.sub, Color3.fromHex("#1E2A6A"), Color3.fromHex("#0E1438"), 10)
	local row = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = b }, {
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	if width >= 120 then
		Ui.icon("chevron", L.text + 2, C.sub, { LayoutOrder = 1, Parent = row })
	end
	Ui.label({ Text = "OCULTAR", TextSize = L.text, TextColor3 = C.sub, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = row })
	table.insert(hideButtons, b)
	return b
end
-- Cantar: un botón con grosor (su base asoma por debajo); cuando se puede, un halo suave late detrás y un destello
-- lo cruza
local claimY = L.actPad
local claimGlow = Ui.new("Frame", {
	Position = UDim2.fromOffset(PAD_SIDE - 6, claimY - 6), Size = UDim2.fromOffset(INNER + 12, L.claimH + L.depth + 12), BackgroundColor3 = C.lime,
	BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 0, Parent = playGroup,
}, { Ui.corner(22) })
local claimBase = Ui.new("Frame", {
	Position = UDim2.fromOffset(PAD_SIDE, claimY + L.depth), Size = UDim2.fromOffset(INNER, L.claimH), BackgroundColor3 = SOCKET, BorderSizePixel = 0, Parent = playGroup,
}, { Ui.corner(16) })
-- el texto se encoge si no cabe («¡DOS LÍNEAS!»)
local claimBtn = Ui.button({
	Name = "Cantar", Text = "", TextScaled = true, BackgroundColor3 = C.panel, ZIndex = 2,
	Position = UDim2.fromOffset(PAD_SIDE, claimY), Size = UDim2.fromOffset(INNER, L.claimH), Parent = playGroup,
}, {
	Ui.corner(16), Ui.stroke(WHITE, 1.5, 0.85), Ui.new("UITextSizeConstraint", { MaxTextSize = L.claimSize }),
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10) }),
})
local claimShine = Ui.shine(claimBtn, 1.6)
claimShine.Position, claimShine.Size = UDim2.fromOffset(-8, -10), UDim2.new(1, 16, 1, 20) -- el destello cruza el botón entero, sin el margen del texto
claimShine.Visible = false
local claimReady = false
-- POTENCIADORES: la lupa y el texto; abre su ventana (Boosts.client)
local boostBtn = Ui.button({
	Text = "", BackgroundColor3 = C.panel, Position = UDim2.fromOffset(PAD_SIDE, claimY + L.claimH + L.depth + L.gap + 2), Size = UDim2.fromOffset(INNER, L.boostH),
	Parent = playGroup,
}, { Ui.corner(10), Ui.stroke(Ui.HINT, 1.5, 0.45) })
local boostRow = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = boostBtn }, {
	Ui.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
Ui.image(Ui.BOOSTS.hint, 1, { Size = UDim2.fromOffset(L.boostSize + 12, L.boostSize + 12), LayoutOrder = 1, Parent = boostRow })
local boostText = Ui.label({ Text = "POTENCIADORES", TextSize = L.boostSize, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = boostRow })
-- abajo, a la izquierda de OCULTAR: dos cartoncitos y, en el de delante, cuántos juegas (abre la fila para cambiarlo)
local CARDS_BTN_W = if compact then 58 else 64
local cardsBtn = Ui.button({
	Name = "CambiarCartones", Text = "", Position = UDim2.fromOffset(PAD_SIDE, ACT_H - L.actPad - L.hideH),
	Size = UDim2.fromOffset(CARDS_BTN_W, L.hideH), Parent = playGroup,
})
Ui.surface(cardsBtn, C.sub, Color3.fromHex("#1E2A6A"), Color3.fromHex("#0E1438"), 10)
local MINI_H = L.hideH - 10
local MINI_W = math.floor(MINI_H * 0.8)
Ui.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 5, 0.5, -3), Size = UDim2.fromOffset(MINI_W, MINI_H),
	BackgroundColor3 = C.dim, BorderSizePixel = 0, Parent = cardsBtn,
}, { Ui.corner(4) })
local mini = Ui.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, -2, 0.5, 2), Size = UDim2.fromOffset(MINI_W, MINI_H),
	BackgroundColor3 = C.cell, BorderSizePixel = 0, Parent = cardsBtn,
}, { Ui.corner(4) })
local miniHead = Ui.new("Frame", {
	Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 0, 4), BackgroundColor3 = C.magenta, BorderSizePixel = 0, Parent = mini,
}, { Ui.corner(2) })
local cardsCount = Ui.label({
	Text = "", FontFace = F.number, TextSize = if compact then 15 else 16, TextColor3 = C.ink,
	Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 1, -6), Parent = mini,
})
hideButton({
	Position = UDim2.fromOffset(PAD_SIDE + CARDS_BTN_W + 6, ACT_H - L.actPad - L.hideH), Size = UDim2.fromOffset(INNER - CARDS_BTN_W - 6, L.hideH),
	Parent = playGroup,
}, INNER - CARDS_BTN_W - 6)

-- Centro: cartones
local cardsArea = Ui.new("Frame", { Name = "Cartones", Position = UDim2.fromOffset(CARDS_X, TOP), Size = UDim2.fromOffset(CARDS_W, CARDS_H), BackgroundTransparency = 1, Parent = main })

-- Panel de espera / ganadores, en el sitio de los cartones (entre partidas no se ven); en el móvil, por debajo de los
-- botones de Roblox. Las filas se apilan en stackOverlay (las ocultas no ocupan) y la de los ganadores, con el
-- avatar de cada uno, se queda con el alto que sobra: con ella el panel llena la zona de los cartones.
local OV_TOP = if RB_RIGHT > CARDS_X + 8 and RB_BOTTOM > TOP + 8 then math.ceil(RB_BOTTOM) + 4 else TOP + 8
local OV_BOTTOM = BOTTOM - 8
local OW = CARDS_W - 16
local O = if compact
	then {
		pad = 12, gap = 6, title = 32, titleSize = 26, body = 46, bodySize = 15, summary = 22, summarySize = 16, row = 48, next = 54,
		caption = 14, modeSize = 20, timerSize = 32, stageH = 26, stageSize = 15, nameH = 22, nameSize = 15, colGap = 8, text = 16, sub = 14,
	}
	else {
		pad = 18, gap = 10, title = 44, titleSize = 36, body = 60, bodySize = 18, summary = 28, summarySize = 20, row = 50, next = 64,
		caption = 15, modeSize = 26, timerSize = 40, stageH = 32, stageSize = 20, nameH = 28, nameSize = 20, colGap = 12, text = 19, sub = 14,
	}
local RW = OW - 2 * O.pad
local overlay = Ui.new("Frame", {
	Name = "PanelEspera", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CARDS_X + CARDS_W // 2, (OV_TOP + OV_BOTTOM) // 2),
	Size = UDim2.fromOffset(OW, 300),
	BackgroundTransparency = 0.02, ZIndex = 5, Visible = false, Parent = main,
})
Ui.surface(overlay, C.gold, Color3.fromHex("#28378A"), Color3.fromHex("#0F1640"), 20)
Ui.shadow(overlay, 20, 1.3)
local overlayTitle = Ui.label({ Text = "", TextSize = O.titleSize, Size = UDim2.fromOffset(RW, O.title), Parent = overlay })
local overlayBody = Ui.label({
	Text = "", FontFace = F.bodyBold, TextSize = O.bodySize, TextColor3 = C.sub, TextWrapped = true, Size = UDim2.fromOffset(RW, O.body), Parent = overlay,
})
-- Los ganadores de cada etapa, una columna por etapa: la etapa, el avatar de cuerpo entero de quien la ganó (hasta
-- 3; si son más, «+n») y sus nombres (el tuyo en lima). Las imágenes las da Roblox aunque ya no estén en el servidor.
local winnersRow = Ui.new("Frame", { Size = UDim2.fromOffset(RW, 200), BackgroundTransparency = 1, Visible = false, Parent = overlay })
local COL_W = (RW - 2 * O.colGap) / 3
local winnerCols = {}
for s = 1, 3 do
	local col = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, (s - 1) * (COL_W + O.colGap) + COL_W / 2, 0.5, 0), Size = UDim2.new(0, COL_W, 1, 0),
		BackgroundColor3 = WHITE, BackgroundTransparency = 0.93, Parent = winnersRow,
	}, { Ui.corner(14) })
	local stroke = Ui.stroke(C.gold, 1.5, 1)
	stroke.Parent = col
	local dotSize = O.stageH - 4
	local dot = Ui.label({
		Text = tostring(s), FontFace = F.number, TextSize = O.stageSize - 3, TextColor3 = C.sub, BackgroundTransparency = 0, BackgroundColor3 = C.panel,
		Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(dotSize, dotSize), Parent = col,
	}, { Ui.round() })
	local stageName = Ui.label({
		Text = "", TextSize = O.stageSize, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(dotSize + 18, 8), Size = UDim2.new(1, -(dotSize + 26), 0, O.stageH), Parent = col,
	})
	-- el hueco del avatar, con una luz suave que sube desde abajo
	local top = 8 + O.stageH + 6
	local spot = Ui.new("Frame", {
		Position = UDim2.fromOffset(8, top), Size = UDim2.new(1, -16, 1, -(top + O.nameH + 14)), BackgroundColor3 = C.gold,
		BackgroundTransparency = 0.8, ClipsDescendants = true, Parent = col,
	}, { Ui.corner(12), Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.15) }) })
	local faces = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = spot }, {
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local empty = Ui.label({ Text = "?", FontFace = F.number, TextSize = if compact then 44 else 64, TextColor3 = C.dim, Size = UDim2.fromScale(1, 1), Visible = false, Parent = spot })
	local more = Ui.label({
		Text = "", FontFace = F.number, TextSize = O.nameSize - 2, TextColor3 = C.ink, BackgroundTransparency = 0, BackgroundColor3 = C.gold,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(O.nameH + 14, O.nameH), Visible = false, Parent = spot,
	}, { Ui.round() })
	local names = Ui.label({
		Text = "", AutoLocalize = false, RichText = true, TextSize = O.nameSize, TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.new(0, 10, 1, -(O.nameH + 8)), Size = UDim2.new(1, -20, 0, O.nameH), Parent = col,
	})
	winnerCols[s] = { frame = col, stroke = stroke, dot = dot, stage = stageName, faces = faces, empty = empty, more = more, names = names, key = nil }
end
local overlaySummary = Ui.label({ Text = "", FontFace = F.number, TextSize = O.summarySize, TextColor3 = C.gold, Size = UDim2.fromOffset(RW, O.summary), Parent = overlay })
-- Si estás solo en tu lobby y en otro hay gente, un aviso con un botón para ir: con pocos jugadores, mejor juntos.
local joinRow = Ui.new("Frame", {
	Size = UDim2.fromOffset(RW, O.row), BackgroundColor3 = C.lime, BackgroundTransparency = 0.86, Visible = false, Parent = overlay,
}, { Ui.corner(12), Ui.stroke(C.lime, 1.5, 0.5) })
local JOIN_W = if compact then 104 else 112
local joinText = Ui.label({
	Text = "", FontFace = F.bodyBold, TextSize = O.text - 1, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -(JOIN_W + 28), 1, 0), Parent = joinRow,
})
local joinBtn = Ui.button({
	Text = "IR  ▶", TextSize = O.text, BackgroundColor3 = C.lime,
	Position = UDim2.fromOffset(RW - JOIN_W - 6, 5), Size = UDim2.fromOffset(JOIN_W, O.row - 10), Parent = joinRow,
}, { Ui.corner(10) })
local joinTo = nil -- el lobby al que lleva el botón (Bingo.LOBBIES)
local function separator(): Frame
	return Ui.new("Frame", { Size = UDim2.fromOffset(RW, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.7, BorderSizePixel = 0, Parent = overlay }, {
		Ui.new("UIGradient", { Transparency = fade() }),
	})
end
local sep1 = separator()
-- La próxima partida: su modo, ya sorteado (atributo NextMode del lobby), y cuánto falta para que empiece
local nextRow = Ui.new("Frame", { Size = UDim2.fromOffset(RW, O.next), BackgroundTransparency = 1, Parent = overlay })
local CAPTION_H = O.caption + 4
local nextCaption = Ui.label({
	Text = "", FontFace = F.bodyBold, TextSize = O.caption, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left,
	Size = UDim2.new(0.65, 0, 0, CAPTION_H), Parent = nextRow,
})
local modeLine = Ui.new("Frame", { Position = UDim2.fromOffset(0, CAPTION_H + 2), Size = UDim2.new(0.72, 0, 1, -(CAPTION_H + 2)), BackgroundTransparency = 1, Parent = nextRow }, {
	Ui.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
local modeName = Ui.label({
	Text = "", TextSize = O.modeSize, TextColor3 = C.ink, BackgroundTransparency = 0, BackgroundColor3 = C.gold, AutomaticSize = Enum.AutomaticSize.X,
	Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 1, Parent = modeLine,
}, { Ui.round(), Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }) })
local modeSub = Ui.label({
	Text = "", FontFace = F.bodyBold, TextSize = O.caption + 1, TextColor3 = C.sub, AutomaticSize = Enum.AutomaticSize.X,
	Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = modeLine,
})
local overlayNext = Ui.label({
	Text = "", FontFace = F.bodyBold, TextSize = O.caption, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right,
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.28, 0, 0, CAPTION_H), Parent = nextRow,
})
local overlayTimer = Ui.label({
	Text = "", FontFace = F.number, TextSize = O.timerSize, TextColor3 = C.lime, TextXAlignment = Enum.TextXAlignment.Right,
	AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.new(0.28, 0, 1, -CAPTION_H), Parent = nextRow,
})
local function optionRow(name: string, text: string, sub: string): Frame
	local r = Ui.new("Frame", { Name = name, Size = UDim2.fromOffset(RW, O.row), BackgroundTransparency = 1, Parent = overlay })
	Ui.label({ Text = text, TextSize = O.text, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromScale(0.45, 0.56), Parent = r })
	local subLabel = Ui.label({
		Text = sub, FontFace = F.body, TextSize = O.sub, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromScale(0, 0.56), Size = UDim2.fromScale(0.5, 0.44), Parent = r,
	})
	return r, subLabel
end
-- Tus cartones (gratis, de 1 a 6): tocar el cartoncito k es jugar k cartones. Están en el panel de espera y en la
-- fila que abre el botón de los cartoncitos (junto a OCULTAR), que sirve también a mitad de partida. Vale al
-- momento: jugando, el servidor quita o devuelve cartones de tu montón (Lobbies).
local PICK_W, PICK_H = if compact then 40 else 34, O.row - 6
local MENU_PAD = if compact then 10 else 12
local MENU_HEAD = if compact then 24 else 26
local catcher = Ui.new("TextButton", { -- tocar fuera de la fila la cierra
	Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 9, Visible = false, Parent = main,
})
local cardsMenu = Ui.new("Frame", {
	Name = "PanelCartones", Size = UDim2.fromOffset(2 * MENU_PAD + Bingo.MAX_CARDS * (PICK_W + 6) - 6, 2 * MENU_PAD + MENU_HEAD + PICK_H),
	BackgroundTransparency = 0.02, ZIndex = 10, Visible = false, Parent = main,
})
cardsMenu.Position = UDim2.fromOffset(M, ACT_Y + ACT_H - L.actPad - L.hideH - 8 - cardsMenu.Size.Y.Offset) -- encima del botón
Ui.surface(cardsMenu, C.gold, Color3.fromHex("#28378A"), Color3.fromHex("#0F1640"), 14)
Ui.shadow(cardsMenu, 14)
Ui.label({
	Text = "TUS CARTONES", TextSize = O.text - 2, TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(MENU_PAD, MENU_PAD - 2), Size = UDim2.fromOffset(160, MENU_HEAD - 4), Parent = cardsMenu,
})
Ui.label({
	Text = "Gratis", FontFace = F.bodyBold, TextSize = O.sub, TextColor3 = C.lime, TextXAlignment = Enum.TextXAlignment.Right,
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -MENU_PAD, 0, MENU_PAD - 2), Size = UDim2.fromOffset(90, MENU_HEAD - 4), Parent = cardsMenu,
})
local function showCardsMenu(on: boolean)
	if on and not cardsMenu.Visible then
		Ui.pop(cardsMenu, 0, 0.85)
	end
	cardsMenu.Visible, catcher.Visible = on, on
end
catcher.Activated:Connect(function()
	showCardsMenu(false)
end)
cardsBtn.Activated:Connect(function()
	Audio.play("click")
	showCardsMenu(not cardsMenu.Visible)
end)

local pickSets: { { TextButton } } = {}
-- Los cartoncitos encendidos hasta los que juegas, del color del modo que se juega (entre partidas, del que viene).
local function paintPicks()
	local n = chosenCards()
	local m = if phase == "playing" and mode then mode else Bingo.MODES[folder and folder:GetAttribute("NextMode") or (lobbyInfo and lobbyInfo.mode) or ""]
	local accent = if m then Color3.fromHex(m.color) else C.gold
	for _, set in pickSets do
		for k, pick in set do
			local on = k <= n
			pick.BackgroundColor3 = if on then C.cell else C.panel
			pick.TextColor3 = if on then C.ink else C.dim
			pick:FindFirstChildOfClass("Frame").BackgroundColor3 = if on then accent else C.dim
		end
	end
	cardsCount.Text = tostring(n)
	miniHead.BackgroundColor3 = accent
end
-- Una fila de cartoncitos 1…MAX_CARDS en parent; at(k) = dónde va el k (con anchor); picked, al tocar uno.
local function pickRow(parent: GuiObject, at: (number) -> UDim2, anchor: Vector2, picked: (() -> ())?)
	local set = {}
	for k = 1, Bingo.MAX_CARDS do
		local b = Ui.button({
			Text = tostring(k), FontFace = F.number, TextSize = 15, TextYAlignment = Enum.TextYAlignment.Bottom,
			AnchorPoint = anchor, Position = at(k), Size = UDim2.fromOffset(PICK_W, PICK_H), BackgroundColor3 = C.panel, Parent = parent,
		}, {
			Ui.corner(7), Ui.stroke(WHITE, 1, 0.8),
			Ui.new("UIPadding", { PaddingBottom = UDim.new(0, if compact then 4 else 5) }),
			-- la cabecera de color del cartoncito
			Ui.new("Frame", { Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 0, 5), BackgroundColor3 = C.magenta, BorderSizePixel = 0 }, { Ui.corner(2) }),
		})
		b.Activated:Connect(function()
			Audio.play("click")
			pickedCards = k
			Remotes.SaveSettings:FireServer({ cards = k })
			Ui.pop(b, 0, 0.8)
			paintPicks()
			if picked then
				picked()
			end
		end)
		set[k] = b
	end
	table.insert(pickSets, set)
end
local cardsRow = optionRow("ElegirCartones", "TUS CARTONES", "Gratis · de 1 a " .. Bingo.MAX_CARDS)
pickRow(cardsRow, function(k)
	return UDim2.new(1, -(Bingo.MAX_CARDS - k) * (PICK_W + 6), 0.5, 0)
end, Vector2.new(1, 0.5))
pickRow(cardsMenu, function(k)
	return UDim2.fromOffset(MENU_PAD + (k - 1) * (PICK_W + 6), MENU_PAD + MENU_HEAD)
end, Vector2.zero, function()
	task.delay(0.2, showCardsMenu, false) -- se ve la elección un momento
end)
-- Velocidad (solo en los lobbies de un modo)
local voteRow, voteSub = optionRow("Velocidad", "VELOCIDAD", "")
local VOTE_W = if compact then 112 else 128
local voteButtons = {}
for i, choice in { "normal", "turbo" } do
	local b = Ui.button({
		Text = if choice == "turbo" then "TURBO" else "NORMAL", TextSize = O.text,
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -(2 - i) * (VOTE_W + 8), 0.5, 0), Size = UDim2.fromOffset(VOTE_W, PICK_H),
		BackgroundColor3 = C.panel, Parent = voteRow,
	}, { Ui.corner(10), Ui.stroke(WHITE, 1, 0.8) })
	local count = Ui.label({
		Text = "0", FontFace = F.number, TextSize = if compact then 15 else 13, TextColor3 = C.ink, BackgroundTransparency = 0, BackgroundColor3 = C.text,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -3, 0, 3), Size = UDim2.fromOffset(if compact then 26 else 24, if compact then 26 else 24), ZIndex = 3, Parent = b,
	}, { Ui.round() })
	b.Activated:Connect(function()
		Audio.play("click")
		Remotes.Vote:FireServer(choice)
	end)
	voteButtons[choice] = { button = b, count = count }
end
local overlayRows = { overlayTitle, overlayBody, winnersRow, overlaySummary, joinRow, sep1, nextRow, cardsRow, voteRow }
local function stackOverlay()
	-- la fila de los ganadores se queda con lo que dejan las demás: así el panel llena la zona de los cartones
	if winnersRow.Visible then
		local used, shown = 0, 0
		for _, r in overlayRows do
			if r.Visible and r ~= winnersRow then
				used += r.Size.Y.Offset
				shown += 1
			end
		end
		local free = OV_BOTTOM - OV_TOP - 2 * O.pad - used - shown * O.gap
		winnersRow.Size = UDim2.fromOffset(RW, math.max(free, if compact then 110 else 150))
	end
	local y = O.pad
	for _, r in overlayRows do
		if r.Visible then
			r.Position = UDim2.fromOffset(O.pad, y)
			y += r.Size.Y.Offset + O.gap
		end
	end
	overlay.Size = UDim2.fromOffset(OW, y - O.gap + O.pad)
end

-- Cartel que cruza los cartones al empezar la partida o una etapa nueva
local banner = Ui.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CARDS_X + CARDS_W / 2, TOP + CARDS_H / 2), Size = UDim2.fromOffset(math.min(560, CARDS_W - 20), 104),
	BackgroundTransparency = 0.03, Visible = false, ZIndex = 6, Parent = main,
})
local bannerStroke = Ui.surface(banner, C.lime, Color3.fromHex("#22307A"), C.night, 18)
local bannerTop = Ui.label({ Text = "", TextSize = if compact then 36 else 44, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 54), Parent = banner })
local bannerSub = Ui.label({ Text = "", FontFace = F.number, TextSize = if compact then 17 else 20, TextColor3 = C.lime, Position = UDim2.fromOffset(0, 64), Size = UDim2.new(1, 0, 0, 28), Parent = banner })
local bannerToken = 0
local function showBanner(top: string, sub: string, color: Color3)
	bannerToken += 1
	local token = bannerToken
	bannerTop.Text, bannerSub.Text, bannerSub.TextColor3 = top, sub, color
	Ui.tint(bannerStroke, color)
	banner.Visible = true
	local s = Ui.scaleOf(banner)
	s.Scale = 0.6
	Ui.tween(s, { Scale = 1 }, 0.45, Enum.EasingStyle.Back)
	task.delay(2.3, function()
		if token == bannerToken then
			Ui.tween(s, { Scale = 0.75 }, 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.wait(0.2)
			if token == bannerToken then
				banner.Visible = false
			end
		end
	end)
end

-- Con los cartones ocultos: barra abajo con la bola y botones a la izquierda
local BAR_W = if compact then 540 else 600
local bar = Ui.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(Ui.W / 2, Ui.H - (if compact then 10 else 18)), Size = UDim2.fromOffset(BAR_W, 68),
	BackgroundTransparency = 0.04, Visible = false, Parent = root,
})
Ui.surface(bar, C.cyan, nil, nil, 18)
Ui.shadow(bar, 18)
local miniBall = newBall(48, bar, { Position = UDim2.fromOffset(34, 33) })
local barTop = Ui.label({ Text = "", TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(70, 10), Size = UDim2.fromOffset(BAR_W - 260, 24), Parent = bar })
local barSub = Ui.label({
	Text = "", FontFace = F.bodyBold, TextSize = 15, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	Position = UDim2.fromOffset(70, 36), Size = UDim2.fromOffset(BAR_W - 260, 20), Parent = bar,
})
local showBtn = Ui.button({ Text = "VER CARTONES", TextSize = 19, BackgroundColor3 = C.lime, Position = UDim2.fromOffset(BAR_W - 180, 10), Size = UDim2.fromOffset(170, 48), Parent = bar }, { Ui.corner(12) })
local SIDE_DOCK_W, SIDE_DOCK_H = if compact then 140 else 160, if compact then 40 else 46
local sideDock = Ui.new("Frame", {
	Position = UDim2.fromOffset(M, LEFT_TOP), Size = UDim2.fromOffset(SIDE_DOCK_W, 5 * SIDE_DOCK_H + 32), BackgroundTransparency = 1, Visible = false, Parent = root,
})
Dock.new(sideDock, 1, SIDE_DOCK_W, SIDE_DOCK_H, 8, if compact then 15 else 17, true)

-- Celebración al ganar una etapa (encima de todo menos los avisos)
local party, partyRoot = Ui.screen("Fiesta", playerGui)
party.DisplayOrder = 40

-- Quién ganó cada etapa: { { {id, name}, … }, … } (un nombre suelto, de un servidor anterior, queda sin id)
type Winner = { id: number, name: string }
local function decodeWinners(): { { Winner } }
	local raw = folder and folder:GetAttribute("Winners")
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw or "")
	local out = { {}, {}, {} }
	for s = 1, 3 do
		local list = if ok and typeof(data) == "table" and typeof(data[s]) == "table" then data[s] else {}
		for _, w in list do
			if typeof(w) == "table" and typeof(w.name) == "string" then
				table.insert(out[s], { id = tonumber(w.id) or 0, name = w.name })
			elseif typeof(w) == "string" then
				table.insert(out[s], { id = 0, name = w })
			end
		end
	end
	return out
end
local function namesOf(list: { Winner }): { string }
	local names = {}
	for _, w in list do
		table.insert(names, w.name)
	end
	return names
end

local function settingOn(key: string, default: boolean): boolean
	local s = profile and profile.settings
	if s == nil or s[key] == nil then
		return default
	end
	return s[key] == true
end

local function canClaim(): boolean
	if phase ~= "playing" or not cardsMode or cardsGame ~= gameId then
		return false
	end
	for i, card in cards do
		if Bingo.isComplete(cardsMode, stage, figures[stage], card, marks[i]) then
			return true
		end
	end
	return false
end

-- La marca de la lupa en cada cartón: la casilla teñida de turquesa (respira despacio, salvo con MENOS EFECTOS) y
-- una lupa en su esquina. Una por cartón basta (el último número sale como mucho una vez en cada uno): se crea la
-- primera vez y va de casilla en casilla.
local lupas: { [number]: { frame: Frame, breath: Tween? } } = {}
local function showLupa(i: number, c, on: boolean)
	local l = lupas[i]
	if not on then
		if l and l.frame.Parent == c.face then
			l.frame.Visible = false
		end
		return
	end
	if not l then
		local frame = Ui.new("Frame", {
			Name = "Lupa", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.HINT, BackgroundTransparency = 0.5, BorderSizePixel = 0,
		}, { Ui.corner(c.radius) })
		Ui.image(Ui.BOOSTS.hint, 0.46, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 1, 0, -1), Parent = frame })
		l = { frame = frame }
		lupas[i] = l
	end
	l.frame.Parent = c.face
	l.frame.Visible = true
	local calm = settingOn("calm", false)
	if calm and l.breath then
		l.breath:Cancel()
		l.breath = nil
		l.frame.BackgroundTransparency = 0.5
	elseif not calm and not l.breath then
		l.breath = TweenService:Create(l.frame, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { BackgroundTransparency = 0.7 })
		l.breath:Play()
	end
end

-- La casilla que te acerca a cantar se tiñe de dorado: muy poco a falta de 2; a falta de 1, más y respirando
-- despacio (quieta con MENOS EFECTOS). level = lo que falta (0 = nada).
local function showNear(c, level: number)
	local n = c.near
	local breathe = level == 1 and not settingOn("calm", false)
	if n and n.breath and not breathe then
		n.breath:Cancel()
		n.breath = nil
	end
	if level == 0 then
		if n then
			n.frame.Visible = false
		end
		return
	end
	if not n then
		n = {
			frame = Ui.new("Frame", {
				Name = "Falta", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.gold, BorderSizePixel = 0, Parent = c.face,
			}, { Ui.corner(c.radius) }),
		}
		c.near = n
	end
	n.frame.Visible = true
	if not n.breath then
		n.frame.BackgroundTransparency = if level == 1 then 0.55 else 0.8
		if breathe then
			n.breath = TweenService:Create(n.frame, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { BackgroundTransparency = 0.82 })
			n.breath:Play()
		end
	end
end

local function paintCell(i: number, idx: number)
	local c = cells[i][idx]
	local v = c.value
	if v == 0 then
		return -- libre o vacía: su aspecto se pone al crearla
	end
	local marked = marks[i][v] == true
	-- a falta de 2 o de 1 en tu cartón más avanzado, aro dorado y un tinte en las casillas que te acercan a cantar
	-- (marcarlas lo sigues haciendo tú): a falta de 1, el aro más grueso y el tinte más fuerte, respirando
	local near = 0
	if not marked and best >= 1 and best <= 2 and left[i] == best then
		marks[i][v] = true
		if Bingo.missing(cardsMode, stage, figures[stage], cards[i], marks[i]) < best then
			near = best
		end
		marks[i][v] = nil
	end
	-- con la lupa, el número que acaba de salir se ilumina mientras no lo marques: aro turquesa más grueso (entra con
	-- un pulso suave), la casilla teñida y una lupa en la esquina
	local hinted = hintOn and not marked and v == drawnList[#drawnList]
	c.stroke.Color = if hinted then Ui.HINT else C.gold
	c.stroke.Thickness = if hinted then RING + 2 elseif near == 1 then RING + 1 else RING
	c.stroke.Transparency = if hinted or near > 0 then 0 else 1
	showNear(c, if hinted then 0 else near)
	if hinted and not c.hinted and not settingOn("calm", false) then
		c.stroke.Thickness = RING + 7
		Ui.tween(c.stroke, { Thickness = RING + 2 }, 0.6, Enum.EasingStyle.Quad)
	end
	c.hinted = hinted
	showLupa(i, c, hinted)
	c.stamp.Visible = marked
	c.button:SetAttribute("Marked", marked)
	c.text.TextColor3 = if marked then Looks.markText(dauber, theme.ink) else theme.ink
	-- marcada, la casilla se hunde (la cara baja hasta tapar su grosor)
	c.face.Position = UDim2.fromOffset(0, if marked then DEPTH else 0)
end

-- Pinta los cartones con una pista de lo que falta para la etapa en juego (contando tus marcas): cada cartón lleva
-- su «Falta: n»; a falta de 2, el cartón más avanzado lleva un borde suave y se rodean las casillas que te acercan;
-- a falta de 1, más marcado. La figura no se resalta: se ve dibujada en la franja de etapas.
local shownBest = math.huge
local function paintCells()
	local live = phase == "playing" and #(winners[stage] or {}) == 0
	hintOn = phase == "playing" and gameId ~= nil and cardsGame == gameId and player:GetAttribute("Hint") == gameId
	table.clear(left)
	best = math.huge
	if live and cardsMode and cardsGame == gameId then
		for i, card in cards do
			left[i] = Bingo.missing(cardsMode, stage, figures[stage], card, marks[i])
			best = math.min(best, left[i])
		end
	end
	for i, row in cells do
		local on = best <= 2 and left[i] == best
		outlines[i].Transparency = if not on then 1 elseif best == 2 then 0.3 else 0.05
		outlines[i].Thickness = if on and best <= 1 then OUTLINE + 1 else OUTLINE
		outlines[i].Color = if best == 0 then C.lime else C.gold
		for idx in row do
			paintCell(i, idx)
		end
		-- su «Falta: n»: dorado a falta de 2 o de 1 y lima con la etapa completa
		local b, n = badges[i], left[i]
		b.frame.Visible = n ~= nil
		if n then
			local color = if n == 0 then C.lime elseif n <= 2 then C.gold else C.text
			b.number.Text = tostring(n)
			b.number.TextColor3 = color
			b.stroke.Color = if n <= 2 then color else C.sub
			b.stroke.Transparency = if n <= 2 then 0.1 else 0.55
			if n ~= b.shown and n <= 2 then
				Ui.pop(b.frame, 0, 0.85)
			end
		end
		b.shown = n
	end
	if live then -- la etapa en juego (las demás las escribe renderStages)
		local status = chips[stage].status
		status.Text = if best == 0 then "¡LISTO!" elseif best == 1 then "¡FALTA 1!" elseif best == 2 then "¡FALTAN 2!" else "EN JUEGO"
		status.TextColor3 = if best == 1 or best == 2 then C.gold else C.lime
		if (best == 1 or best == 2) and shownBest ~= best then
			Ui.pop(status, 0, 0.7)
		end
	end
	shownBest = best
end

local function refreshClaim()
	local label = if mode then Bingo.callText(mode, stage) else "¡BINGO!"
	local already = false
	for _, w in (if phase == "playing" then winners[stage] else nil) or {} do
		already = already or w.id == player.UserId
	end
	local ready = not already and canClaim()
	claimBtn.Text = if already then "¡CANTADO!" else label
	if ready and not claimReady then
		Audio.play("notify")
		Ui.pop(claimBtn, 0, 0.8)
	end
	claimReady = ready
	claimBtn:SetAttribute("Ready", ready)
	claimShine.Visible = ready
	claimBtn.BackgroundColor3 = if ready then C.lime else C.panel
	claimBase.BackgroundColor3 = if ready then Color3.fromHex("#5C8A17") else SOCKET
	claimBtn.TextColor3 = if ready then C.ink elseif phase == "playing" then C.text else C.dim
	showBtn.Text = if ready then label else "VER CARTONES"
	showBtn.BackgroundColor3 = if ready then C.gold else C.lime
end

-- El botón de los potenciadores dice si la lupa está activa en esta partida (paintCells lo calcula).
local function refreshBoost()
	boostText.Text = if hintOn then "LUPA ACTIVA" else "POTENCIADORES"
	boostText.TextColor3 = if hintOn then Ui.HINT else C.text
end

-- El sello cae sobre la casilla con una onda del color del marcador.
local function stampIn(c)
	Looks.stampIn(c.stamp, c.button, dauber)
end

-- Lo que mandas al cantar: los números marcados de cada cartón.
local function marksPayload(): { { number } }
	local payload = {}
	for i = 1, #cards do
		local list = {}
		for n in marks[i] do
			table.insert(list, n)
		end
		payload[i] = list
	end
	return payload
end

-- Premio de consolación (Remotes.LateClaim): completar la etapa 1 o 2 cuando ya la ganó otro también da monedas,
-- una vez cada una por partida. Se pide al completarla, al marcar o al pasar de etapa, y solo si marcas en esta
-- partida (como el premio de jugarla: quien no toca nada no cobra, aunque traiga cartones ya marcados).
local markedGame = nil -- la partida en la que ya se avisó al servidor de que marcas (Remotes.Marked)
local latePaid: { [number]: boolean } = {}
local lateGame, lateAsking = nil, false
local function wonStage(s: number): boolean
	for _, w in winners[s] or {} do
		if w.id == player.UserId then
			return true
		end
	end
	return false
end
local function checkLate()
	if lateAsking or phase ~= "playing" or not cardsMode or cardsGame ~= gameId or markedGame ~= gameId then
		return
	end
	if lateGame ~= gameId then
		lateGame, latePaid = gameId, {}
	end
	local due = false
	for s = 1, math.min(stage - 1, #Catalog.LATE_COINS) do
		if not latePaid[s] and not wonStage(s) then
			for i, card in cards do
				due = due or Bingo.isComplete(cardsMode, s, figures[s], card, marks[i])
			end
		end
	end
	if not due then
		return
	end
	lateAsking = true
	local asked, m, figs = gameId, cardsMode, table.clone(figures)
	task.spawn(function()
		local ok, coins, paid = pcall(Remotes.LateClaim.InvokeServer, Remotes.LateClaim, marksPayload())
		lateAsking = false
		if not ok or typeof(paid) ~= "table" or lateGame ~= asked then
			return
		end
		local names = {}
		for _, s in paid do
			if typeof(s) == "number" and m.stages[s] then
				latePaid[s] = true
				table.insert(names, Bingo.stageName(m, s, figs[s]))
			end
		end
		if typeof(coins) == "number" and coins > 0 and #names > 0 then
			Audio.play("notify")
			Ui.toast("+" .. Ui.num(coins) .. " monedas por completar " .. table.concat(names, " y "), C.lime)
		end
	end)
end

local function toggle(i: number, idx: number)
	local v = cells[i][idx].value
	-- solo se marca lo que ya salió, y lo marcado se queda marcado (no hay nada que desmarcar)
	if v == 0 or not drawnSet[v] or phase ~= "playing" or cardsGame ~= gameId or marks[i][v] then
		return
	end
	marks[i][v] = true
	if markedGame ~= gameId then
		markedGame = gameId
		Remotes.Marked:FireServer(gameId) -- quien marca juega: cobra la partida aunque no gane etapas
	end
	Audio.play("mark")
	paintCells()
	stampIn(cells[i][idx])
	refreshClaim()
	checkLate()
end

local claiming = false
claimBtn.Activated:Connect(function()
	if claiming or phase ~= "playing" then
		return
	end
	claiming = true
	local ok, message = Remotes.Claim:InvokeServer(marksPayload())
	claiming = false
	if not ok and message then
		Audio.play("error")
		Ui.toast(message, C.sub)
	end
end)

boostBtn.Activated:Connect(function()
	Audio.play("click")
	Ui.open("Boosts")
end)

-- Coloca los cartones con el tema y el marcador equipados, eligiendo cuántos van por fila
-- para que las casillas salgan lo más grandes posible.
local GAP, PAD, CELL_GAP = if compact then 7 else 10, if compact then 5 else 6, 3
-- «Falta: n» de cada cartón: una pastilla sobre su borde de arriba, a la izquierda (a la derecha van el dibujo de la
-- esquina y la gema de algunos temas). Asoma LIFT por encima del cartón y el resto cae en su margen de arriba.
local BADGE_H = if compact then 18 else 22
local PAD_TOP = PAD + (if compact then 5 else 6)
local LIFT = BADGE_H + 2 - PAD_TOP -- acaba 2 px por encima de la cabecera o de las casillas
local GAP_Y = math.max(GAP, LIFT + 3) -- entre filas de cartones, el sitio de lo que asoma
local LETTER_H = if compact then 20 else 24 -- fila de letras B-I-N-G-O o de tramos del 80 (con su hueco)
local MAX_CELL = if compact then 76 else 92
local heads = {} -- heads[cartón][columna] = { tile, ring }: la cabecera de cada columna (Americano y Bingo 80)

local function layoutFor(m, count: number, w: number, h: number): (number, number, number)
	local letters = if m.balls == 75 or m.balls == 80 then LETTER_H else 0
	h -= LIFT -- lo que asoman las pastillas de la primera fila
	local best, bestSize = 1, 0
	for perRow = 1, count do
		local rowsOfCards = math.ceil(count / perRow)
		local fitW = ((w - GAP * (perRow - 1)) / perRow - 2 * PAD - CELL_GAP * (m.cols - 1)) / m.cols
		local fitH = ((h - GAP_Y * (rowsOfCards - 1)) / rowsOfCards - PAD_TOP - PAD - letters - CELL_GAP * (m.rows - 1)) / m.rows
		local size = math.floor(math.min(fitW, fitH, MAX_CELL))
		if size > bestSize then
			best, bestSize = perRow, size
		end
	end
	return best, bestSize, letters
end

local function cardSize(m, size: number, letters: number): (number, number)
	return m.cols * size + CELL_GAP * (m.cols - 1) + 2 * PAD, letters + m.rows * size + CELL_GAP * (m.rows - 1) + PAD_TOP + PAD
end

-- Los cartones van de arriba abajo, pero arriba a la izquierda están los botones de Roblox (menú, chat…): si en
-- esta pantalla llegan hasta los cartones (en el móvil suele pasar), estos se apartan a la derecha o empiezan
-- debajo, lo que los deje más grandes. Devuelve la esquina de arriba a la izquierda de su zona.
-- shortcut: no sigue a esa barra cuando Roblox la despliega (sus cambios de TopbarInset); si se quedara más ancha,
-- taparía la esquina del primer cartón hasta que cambie la pantalla o haya otro reparto.
local function cardsCorner(m, count: number): (number, number)
	local scale = root.AbsoluteSize.Y / Ui.H
	local inset = GuiService.TopbarInset
	if scale <= 0 then
		return CARDS_X, TOP
	end
	-- de la pantalla al diseño (AbsolutePosition empieza debajo de la barra de Roblox: GetGuiInset)
	local right = (inset.Min.X - root.AbsolutePosition.X) / scale + 8
	local below = (inset.Max.Y - root.AbsolutePosition.Y - GuiService:GetGuiInset().Y) / scale + 6
	if right <= CARDS_X or below <= TOP then
		return CARDS_X, TOP
	end
	local _, besideSize = layoutFor(m, count, CARDS_X + CARDS_W - right, CARDS_H)
	local _, belowSize = layoutFor(m, count, CARDS_W, BOTTOM - below)
	if besideSize >= belowSize then
		return math.ceil(right), TOP
	end
	return CARDS_X, math.ceil(below)
end

local placedAt = "" -- la esquina que dio cardsCorner al colocarlos (screenChanged la compara)
local function placeCards(m, count: number): (number, number, number)
	local x, y = cardsCorner(m, count)
	placedAt = x .. "," .. y
	local w, h = CARDS_X + CARDS_W - x, BOTTOM - y
	-- la cuadrícula empieza LIFT más abajo: ahí asoman las pastillas de la primera fila
	cardsArea.Position, cardsArea.Size = UDim2.fromOffset(x, y + LIFT), UDim2.fromOffset(w, h - LIFT)
	return layoutFor(m, count, w, h)
end

-- La columna de la bola que acaba de salir se marca en la cabecera de cada cartón (borde blanco y un saltito):
-- ayuda a ir a la columna, pero el número lo buscas tú.
local shownColumn = nil
local function columnOf(n: number?): number?
	if not n or not cardsMode or phase ~= "playing" then
		return nil
	elseif cardsMode.balls == 75 then
		return (n - 1) // 15 + 1
	elseif cardsMode.balls == 80 then
		return (n - 1) // 20 + 1
	end
	return nil
end
local function emphasize(col: number?)
	if col == shownColumn then
		return
	end
	shownColumn = col
	for _, row in heads do
		for c, h in row do
			h.ring.Transparency = if c == col then 0.1 else 1
			if c == col then
				Ui.pop(h.tile, 0, 1.22)
			end
		end
	end
end

local function buildCards()
	cardsArea:ClearAllChildren()
	for _, l in lupas do
		if l.breath then
			l.breath:Cancel()
		end
	end
	table.clear(lupas) -- se fueron con sus casillas
	for _, row in cells do
		for _, c in row do
			if c.near and c.near.breath then
				c.near.breath:Cancel()
			end
		end
	end
	table.clear(cells)
	table.clear(outlines)
	table.clear(badges)
	table.clear(heads)
	shownColumn = nil
	local raw = player:GetAttribute("Cards")
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw or "")
	if not ok or typeof(data) ~= "table" or not Bingo.MODES[data.mode] then
		cards, cardsMode, cardsGame = {}, nil, nil
		return
	end
	local m = Bingo.MODES[data.mode]
	-- reparto nuevo: los cartones entran uno a uno; con más cartones a mitad de partida, solo entran los nuevos
	local fresh = data.game ~= cardsGame
	local before = if fresh then 0 else #cards
	if fresh then
		marks = {}
	end
	-- un cartón que aún no habías tenido en esta partida trae marcado lo que ya salió (si llegaste a mitad de
	-- partida o te pusiste más); los que quitas y vuelves a poner conservan tus marcas
	local midGame = folder ~= nil and folder:GetAttribute("GameId") == data.game
	for i, card in data.cards do
		if not marks[i] then
			marks[i] = {}
			for _, n in card do
				if midGame and n ~= 0 and drawnSet[n] then
					marks[i][n] = true
				end
			end
		end
	end
	cards, cardsMode, cardsGame = data.cards, m, data.game

	local perRow, size, letters = placeCards(m, #cards)
	local cardW, cardH = cardSize(m, size, letters)
	Ui.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(cardW, cardH), CellPadding = UDim2.fromOffset(GAP, GAP_Y), FillDirectionMaxCells = perRow,
		HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = cardsArea,
	})
	local accent = Color3.fromHex(m.color)
	local radius, cellRadius = if compact then 10 else 14, if compact then 5 else 8
	for i, card in cards do
		-- el hueco lo coloca la cuadrícula; dentro va lo que se anima: el cartón y su sombra
		local slot = Ui.new("Frame", { LayoutOrder = i, BackgroundTransparency = 1, Parent = cardsArea })
		local holder = Ui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = slot,
		})
		local frame = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), Parent = holder })
		Looks.dressCard(frame, theme, accent, radius)
		Ui.shadow(frame, radius, 0.8)
		-- el borde va en una capa transparente por encima de todo (Active = false: los toques llegan a las casillas)
		outlines[i] = Ui.stroke(C.gold, OUTLINE, 1)
		outlines[i].Parent = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5, Parent = frame }, { Ui.corner(radius) })
		-- «Falta: n» (paintCells la enseña mientras se juega la etapa)
		local badge = Ui.new("Frame", {
			Name = "FaltaCarton", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(radius - 2, BADGE_H / 2 - LIFT),
			Size = UDim2.fromOffset(0, BADGE_H), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.panel, Visible = false, ZIndex = 6, Parent = frame,
		}, {
			Ui.round(),
			Ui.new("UIPadding", { PaddingLeft = UDim.new(0, if compact then 7 else 9), PaddingRight = UDim.new(0, if compact then 7 else 9) }),
			Ui.new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		local badgeStroke = Ui.stroke(C.sub, 1.5, 0.55)
		badgeStroke.Parent = badge
		Ui.label({
			Text = "Falta:", FontFace = F.bodyBold, TextSize = if compact then 14 else 16, TextColor3 = C.sub,
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 1, Parent = badge,
		})
		badges[i] = {
			frame = badge, stroke = badgeStroke,
			number = Ui.label({
				Text = "", TextSize = if compact then 15 else 18, AutoLocalize = false,
				AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = badge,
			}),
		}
		if i > before then
			holder.Position = UDim2.fromScale(0.5, 0.9)
			Ui.pop(holder, (i - before - 1) * 0.08, 0.75)
			task.delay((i - before - 1) * 0.08, function()
				Ui.tween(holder, { Position = UDim2.fromScale(0.5, 0.5) }, 0.45, Enum.EasingStyle.Back)
			end)
		end
		-- cabecera: B-I-N-G-O en el de 75; los tramos de cada color en el de 80
		heads[i] = {}
		local columns = if m.balls == 75 then 5 elseif m.balls == 80 then 4 else 0
		for c = 1, columns do
			local color = if m.balls == 75 then LETTERS[c] else COLORS80[c]
			local tile = Ui.label({
				Text = if m.balls == 75 then string.sub("BINGO", c, c) else ((c - 1) * 20 + 1) .. "-" .. c * 20,
				FontFace = if m.balls == 75 then F.title else F.number, TextSize = if m.balls == 75 then (if compact then 14 else 18) else (if compact then 10 else 12),
				TextColor3 = C.ink, BackgroundTransparency = 0, BackgroundColor3 = color, ZIndex = 2,
				Position = UDim2.fromOffset(PAD + (c - 1) * (size + CELL_GAP), PAD_TOP), Size = UDim2.fromOffset(size, letters - 5), Parent = frame,
			}, {
				Ui.corner(if compact then 5 else 7),
				Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, Color3.fromRGB(196, 198, 214)) }),
			})
			heads[i][c] = { tile = tile, ring = Ui.new("UIStroke", { Color = WHITE, Thickness = 2.5, Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = tile }) }
		end
		local grid = Ui.new("Frame", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(PAD, PAD_TOP + letters), Size = UDim2.fromOffset(cardW - 2 * PAD, cardH - letters - PAD_TOP - PAD),
			ZIndex = 2, Parent = frame,
		})
		Ui.new("UIGridLayout", {
			CellSize = UDim2.fromOffset(size, size), CellPadding = UDim2.fromOffset(CELL_GAP, CELL_GAP),
			FillDirectionMaxCells = m.cols, SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid,
		})
		cells[i] = {}
		for idx, value in card do
			local free = value == 0 and m.free
			-- en el de 80, cada columna lleva un toque de su color para encontrar antes el número
			local base = if free then C.gold
				elseif value == 0 then theme.blank
				elseif m.balls == 80 then theme.cell:Lerp(COLORS80[(idx - 1) % 4 + 1], 0.16)
				else theme.cell
			-- cada casilla es una tecla: el botón es su grosor (más oscuro) y encima va la cara, con algo de luz arriba
			-- (las vacías del Británico, planas y apagadas)
			local blank = value == 0 and not free
			local button = Ui.button({
				Name = "Casilla", LayoutOrder = idx, Text = "", AutoButtonColor = false, BackgroundColor3 = base:Lerp(theme.panel, 0.45),
				BackgroundTransparency = if blank then 1 else 0, Parent = grid,
			}, { Ui.corner(cellRadius) })
			button:SetAttribute("Value", value)
			local face = Ui.new("Frame", {
				Position = UDim2.fromOffset(0, if blank then DEPTH else 0), Size = UDim2.new(1, 0, 1, -DEPTH), BackgroundColor3 = base,
				BackgroundTransparency = if blank then 0.6 else 0, BorderSizePixel = 0, Parent = button,
			}, {
				Ui.corner(cellRadius), Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, Color3.fromRGB(224, 227, 238)) }),
			})
			local stamp = Looks.stamp(dauber, face, false)
			local icon = value ~= 0 and Bingo.ballIcon(m, value)
			local text = Ui.label({
				Text = if free then "★" elseif value == 0 or icon then "" else tostring(value),
				FontFace = F.number, TextSize = math.floor(size * 0.5),
				TextColor3 = if free then C.cell else theme.ink, ZIndex = 2, Size = UDim2.fromScale(1, 1), Parent = face,
			})
			if icon then -- en la Lotería, el dibujo; marcada, el sello asoma alrededor
				Ui.image(icon, 0.7, { ZIndex = 2, Parent = face })
			end
			local stroke = Ui.stroke(C.gold, RING, 1) -- la casilla que te falta o, con la lupa, el último número
			stroke.Parent = button
			cells[i][idx] = { button = button, face = face, stamp = stamp, text = text, stroke = stroke, value = value, radius = cellRadius }
			button.Activated:Connect(function()
				toggle(i, idx)
			end)
		end
	end
	paintCells()
	refreshClaim()
	emphasize(columnOf(drawnList[#drawnList]))
end

local shownBall = nil
local function renderBall()
	local n = drawnList[#drawnList]
	if n ~= shownBall then
		shownBall = n
		if n then
			-- sale una bola: cae en su hueco rodando y las anteriores se corren un sitio en la bandeja
			local s = Ui.scaleOf(bigBall.root)
			s.Scale = 0.45
			bigBall.body.Rotation = -140
			Ui.tween(s, { Scale = 1 }, 0.5, Enum.EasingStyle.Back)
			Ui.tween(bigBall.body, { Rotation = 0 }, 0.6, Enum.EasingStyle.Back)
			Ui.pop(miniBall.root, 0, 0.4)
			Ui.pop(ballName, 0.12, 0.6)
			for k = 2, L.recent do
				local b = recent[k].root
				b.Position = slotAt(k - 1)
				Ui.tween(b, { Position = slotAt(k) }, 0.35, Enum.EasingStyle.Quad)
			end
			Ui.pop(recent[1].root, 0.08, 0.2)
		end
	end
	local deck = mode ~= nil and mode.deck == true
	bigBall.set(n)
	miniBall.set(n)
	ringColor = ballColor(n):Lerp(WHITE, 0.2)
	socket.BackgroundColor3 = ballColor(n):Lerp(SOCKET, 0.82)
	if not mode or not n then
		ballName.Text, ballCount.Text = "", ""
	elseif deck or mode.balls == 80 then
		ballName.Text, ballName.FontFace, ballName.TextSize = Ui.upper(Bingo.ballLabel(mode, n)), F.title, L.nameSize
		ballName.TextColor3 = if mode.balls == 80 then ballColor(n) else C.text
		ballCount.Text = #drawnList .. " / " .. mode.balls
	else
		ballName.Text, ballName.FontFace, ballName.TextSize = "BOLA " .. #drawnList .. " DE " .. mode.balls, F.number, math.max(14, L.nameSize - 4)
		ballName.TextColor3 = C.sub
		ballCount.Text = ""
	end
	for k = 1, L.recent do
		local m = drawnList[#drawnList - k]
		recent[k].root.Visible = m ~= nil and mode ~= nil
		if m and mode then
			recent[k].set(m)
		end
	end
	emphasize(columnOf(n))
end

-- Las etapas: número, nombre (con la figura dibujada si es de figura) y, debajo, quién la ganó.
local function renderStages()
	-- antes de la partida: las etapas del modo que viene (NextMode, o el fijo del lobby), sin la figura (aún no se ha
	-- sorteado)
	local known = mode ~= nil and (phase == "playing" or phase == "results")
	local m = if known then mode else Bingo.MODES[folder and folder:GetAttribute("NextMode") or (lobbyInfo and lobbyInfo.mode) or ""]
	for s, chip in chips do
		local st = m and m.stages[s]
		local fig = if known and st then Bingo.figureOf(m, s, figures[s]) else nil
		local figKey = if fig then m.key .. ":" .. s .. ":" .. tostring(figures[s]) else nil
		if figKey ~= chip.figKey then
			chip.figKey = figKey
			chip.fig:ClearAllChildren()
			local w = 0
			if fig then
				local cs = if m.cols >= 5 then (if compact then 3 else 5) else (if compact then 4 else 6)
				for idx = 1, m.rows * m.cols do
					local r, c = (idx - 1) // m.cols, (idx - 1) % m.cols
					Ui.new("Frame", {
						Position = UDim2.fromOffset(c * (cs + 1), r * (cs + 1)), Size = UDim2.fromOffset(cs, cs), BorderSizePixel = 0,
						BackgroundColor3 = if table.find(fig.cells, idx) then C.lime else Color3.fromHex("#3B4888"), Parent = chip.fig,
					})
				end
				w = m.cols * (cs + 1) - 1
				chip.fig.Size = UDim2.fromOffset(w, m.rows * (cs + 1) - 1)
			end
			chip.x0 = L.dot + 12 + (if w > 0 then w + 6 else 0)
		end
		-- con la figura dibujada basta su nombre («DIAMANTE»); sin ella, el tipo de etapa
		chip.name.Text = if not st then "ETAPA " .. s elseif fig then fig.name else (st.label or st.name)
		local names = namesOf(winners[s] or {})
		local current = phase == "playing" and s == stage
		local won = #names > 0
		chip.status.AutoLocalize = not won -- los nombres no se traducen
		if won then
			chip.status.Text = table.concat(names, ", ")
			chip.status.TextColor3 = C.gold
		elseif not current then
			chip.status.Text = if phase == "results" then "SIN GANADOR" else ""
			chip.status.TextColor3 = C.dim
		end -- la etapa en juego dice lo que te falta (paintCells, que va después)
		-- con algo debajo (quién ganó o lo que te falta) el nombre sube; si no, va centrado en su fila
		local half, textW = L.stageRow // 2, ROW_W - chip.x0 - 6
		local twoLines = current or chip.status.Text ~= ""
		chip.name.Position = UDim2.fromOffset(chip.x0, if twoLines then 2 else (L.stageRow - half) // 2)
		chip.name.Size = UDim2.fromOffset(textW, half - 1)
		chip.status.Position, chip.status.Size = UDim2.fromOffset(chip.x0, half), UDim2.fromOffset(textW, half - 3)
		chip.dot.BackgroundColor3 = if won then C.gold elseif current then C.lime else C.panel
		chip.dot.TextColor3 = if won or current then C.ink else C.sub
		chip.name.TextColor3 = if current then C.text else C.sub
		chip.frame.BackgroundTransparency = if current then 0.88 else 0.95
		chip.stroke.Transparency = if current then 0.3 else 1
		if current and not chip.current then
			Ui.pop(chip.frame, 0, 0.9)
		end
		chip.current = current
	end
end

local function renderTitle()
	local name = if lobbyInfo then lobbyInfo.name else ""
	local color = if lobbyInfo then Color3.fromHex(lobbyInfo.color) else C.text
	-- el modo solo se nombra en el principal, que lo sortea; en los demás ya lo dice el lobby
	local showMode = mode ~= nil and lobbyInfo ~= nil and lobbyInfo.mode == nil and (phase == "playing" or phase == "results")
	local fast = turbo and phase == "playing"
	if compact then -- una sola línea: TURBO, el modo que se juega o el lobby
		lobbyLabel.Text = if fast then "TURBO" elseif showMode then mode.name else (string.gsub(name, "^LOBBY ", ""))
		lobbyLabel.TextColor3 = if fast then C.gold elseif showMode then Color3.fromHex(mode.color) else color
	else
		lobbyLabel.Text = name
		lobbyLabel.TextColor3 = color
	end
	lobbySub.Text = if fast then "TURBO"
		elseif showMode then mode.name
		elseif phase == "playing" then (if compact then "NORMAL" else "VELOCIDAD NORMAL")
		else ""
	lobbySub.TextColor3 = if fast then C.gold elseif showMode then Color3.fromHex(mode.color) else C.sub
end

-- El aviso de juntarse: el lobby con más gente, si en el tuyo no hay nadie más. Devuelve si cambió de tamaño.
local function refreshJoin(): boolean
	local best, bestN = nil, 0
	if folder and (folder:GetAttribute("Players") or 0) <= 1 then
		for _, info in Bingo.LOBBIES do
			local f = state:FindFirstChild(info.key)
			local n = if f and f ~= folder then f:GetAttribute("Players") or 0 else 0
			if n > bestN then
				best, bestN = info, n
			end
		end
	end
	joinTo = best
	if best then
		joinText.Text = (if bestN == 1 then "Hay 1 jugador en " else "Hay " .. bestN .. " jugando en ") .. best.name
	end
	local changed = joinRow.Visible ~= (best ~= nil)
	if changed and best then
		Ui.pop(joinRow, 0, 0.85)
	end
	joinRow.Visible = best ~= nil
	return changed
end

-- Una columna del panel de ganadores: la etapa, el avatar de quien la ganó (hasta 3; si son más, «+n») y los
-- nombres, el tuyo en lima. Solo se rehace si cambia algo (y entra con un rebote).
local MAX_FACES = 3
local MINE = C.lime:ToHex()
local function renderWinnerColumn(s: number)
	local col = winnerCols[s]
	local list = winners[s] or {}
	local stageText = if mode then Bingo.stageName(mode, s, figures[s]) else "ETAPA " .. s
	local key = stageText
	for _, w in list do
		key ..= "|" .. w.id .. ":" .. w.name
	end
	if key == col.key then
		return
	end
	col.key = key
	local won = #list > 0
	col.stage.Text = stageText
	col.stage.TextColor3 = if won then C.text else C.sub
	col.dot.BackgroundColor3 = if won then C.gold else C.panel
	col.dot.TextColor3 = if won then C.ink else C.sub
	col.stroke.Transparency = if won then 0.35 else 1
	for _, child in col.faces:GetChildren() do
		if child:IsA("ImageLabel") then
			child:Destroy()
		end
	end
	local shown = math.min(#list, MAX_FACES)
	for k = 1, shown do
		local id = list[k].id
		Ui.new("ImageLabel", {
			LayoutOrder = k, Size = UDim2.fromScale(1 / shown, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit,
			Image = if id > 0 then "rbxthumb://type=Avatar&id=" .. id .. "&w=352&h=352" else "", Parent = col.faces,
		})
	end
	col.empty.Visible = not won
	col.more.Visible = #list > MAX_FACES
	col.more.Text = "+" .. (#list - MAX_FACES)
	local parts = {}
	for _, w in list do
		local name = string.gsub(w.name, "[&<>]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" })
		table.insert(parts, if w.id == player.UserId then '<font color="#' .. MINE .. '">' .. name .. "</font>" else name)
	end
	col.names.AutoLocalize = not won -- los nombres no se traducen
	col.names.Text = if won then table.concat(parts, ", ") else "SIN GANADOR"
	col.names.TextColor3 = if won then C.gold else C.dim
	Ui.pop(col.frame, (s - 1) * 0.08, 0.85)
end

local function renderOverlay()
	paintPicks() -- también jugando: la fila del botón de los cartoncitos
	local show = phase == "waiting" or phase == "results"
	if show and not overlay.Visible then
		Ui.pop(overlay, 0, 0.85)
	end
	overlay.Visible = show
	local results = show and phase == "results"
	if not results then
		for _, col in winnerCols do
			col.key = nil -- los próximos ganadores vuelven a entrar con su rebote
		end
	end
	if not show then
		return
	end
	local lobbyMode = if lobbyInfo and lobbyInfo.mode then Bingo.MODES[lobbyInfo.mode] else nil
	-- el modo de la próxima partida ya está sorteado (atributo NextMode): se dice, nada de sorpresas
	local nextMode = Bingo.MODES[folder and folder:GetAttribute("NextMode") or ""] or lobbyMode
	overlayTitle.Text = if results then "GANADORES" else "PRÓXIMA PARTIDA"
	-- no hay automarcado: quien llega nuevo tiene que saber que marca él (solo en sus primeras partidas)
	overlayBody.Text = "Marca tú los números que vayan saliendo y, cuando completes la etapa, pulsa el botón para cantar."
	overlayBody.Visible = not results and not (profile and profile.stats and profile.stats.games >= 3)
	winnersRow.Visible = results
	if results then
		for s = 1, 3 do
			renderWinnerColumn(s)
		end
	end
	nextCaption.Text = if results then "PRÓXIMA PARTIDA" else "MODO"
	overlayNext.Text = "EMPIEZA EN"
	modeName.Text = if nextMode then nextMode.name else "MODO AL AZAR"
	modeName.BackgroundColor3 = if nextMode then Color3.fromHex(nextMode.color) else C.gold
	modeSub.Text = if nextMode then nextMode.sub else ""
	overlaySummary.Visible = results and summary ~= nil and summary.game == gameId
	if overlaySummary.Visible then
		overlaySummary.Text = "Esta partida: +" .. Ui.num(summary.coins or 0) .. " monedas  ·  +" .. (summary.xp or 0) .. " XP"
	end
	voteRow.Visible = lobbyMode ~= nil
	if lobbyMode then
		voteSub.Text = "Normal " .. Bingo.intervalOf(lobbyMode) .. " s · Turbo " .. Bingo.TURBO_INTERVAL .. " s · empate = normal"
	end
	local myVote = player:GetAttribute("Vote")
	for choice, v in voteButtons do
		local on = myVote == choice
		v.button.BackgroundColor3 = if not on then C.panel elseif choice == "turbo" then C.gold else C.lime
		v.button.TextColor3 = if on then C.ink else C.text
		local count = if choice == "turbo" then votesTurbo else votesNormal
		v.count.Text = tostring(count)
		v.count.Visible = count > 0
	end
	refreshJoin()
	stackOverlay()
end

local function renderBar()
	if phase == "playing" and mode then
		barTop.Text = (if mode.deck then "CARTA " else "BOLA ") .. #drawnList .. " DE " .. mode.balls .. "  ·  ETAPA " .. stage .. (if turbo then "  ·  TURBO" else "")
		barSub.Text = Bingo.stageName(mode, stage, figures[stage])
	else
		barTop.Text = if lobbyInfo then lobbyInfo.name else ""
		barSub.Text = if phase == "idle" then "Esperando jugadores" else ""
	end
end

local function render()
	renderTitle()
	cardsArea.Visible = phase == "playing" -- entre partidas, en su sitio, el panel de espera / ganadores
	renderBall()
	renderStages()
	renderOverlay()
	renderBar()
	paintCells()
	refreshClaim()
	refreshBoost()
end

local function setExpanded(on: boolean)
	if on and not main.Visible then
		Ui.pop(main, 0, 0.94)
	elseif not on and not bar.Visible then
		Ui.pop(bar, 0, 0.7)
		Ui.pop(sideDock, 0.05, 0.7)
	end
	expanded = on
	if not on then
		showCardsMenu(false)
	end
	main.Visible = on
	bar.Visible = not on
	sideDock.Visible = not on
	gui:SetAttribute("Expanded", on)
end
for _, b in hideButtons do
	b.Activated:Connect(function()
		Audio.play("click")
		setExpanded(false)
	end)
end
showBtn.Activated:Connect(function()
	Audio.play("click")
	setExpanded(true)
end)

-- El aro de la bola se llena hasta que sale la siguiente (Interval: 6 s, 5 en el Británico, 4 en turbo).
local nextBall = 0
RunService.RenderStepped:Connect(function()
	if not gui.Enabled or not expanded then
		return
	end
	local playing = phase == "playing" and mode ~= nil and nextBall > 0
	ring.root.Visible = playing
	if playing then
		ring.set(1 - (nextBall - workspace:GetServerTimeNow()) / interval, ringColor)
	end
end)

-- Lee todos los atributos del lobby; `changed` dice cuál cambió para avisar de lo nuevo.
local function sync(changed: string?)
	if not folder then
		return
	end
	local oldCount = #drawnList
	phase = folder:GetAttribute("Phase") or "idle"
	nextAt = folder:GetAttribute("NextAt") or 0
	nextBall = folder:GetAttribute("NextBall") or 0
	gameId = folder:GetAttribute("GameId")
	mode = Bingo.MODES[folder:GetAttribute("Mode") or ""]
	turbo = folder:GetAttribute("Turbo") == true
	interval = folder:GetAttribute("Interval") or Bingo.INTERVAL
	votesNormal = folder:GetAttribute("VotesNormal") or 0
	votesTurbo = folder:GetAttribute("VotesTurbo") or 0
	figures = {}
	for _, s in string.split(folder:GetAttribute("Figures") or "", ",") do
		table.insert(figures, tonumber(s) or 0)
	end
	drawnList, drawnSet = {}, {}
	for _, s in string.split(folder:GetAttribute("Drawn") or "", ",") do
		local n = tonumber(s)
		if n then
			table.insert(drawnList, n)
			drawnSet[n] = true
		end
	end
	local newStage = folder:GetAttribute("Stage") or 1
	local newWinners = decodeWinners()
	-- quién cantó lo anuncia Winners.client.luau, con su avatar y las reacciones
	if mode and changed == "Stage" and newStage > stage and phase == "playing" then
		showBanner("ETAPA " .. newStage, Bingo.stageName(mode, newStage, figures[newStage]), C.lime)
		Audio.play("open")
	end
	stage, winners = newStage, newWinners
	if changed == "Phase" or folder:GetAttribute("Showcase") ~= nil then
		showCardsMenu(false)
	end
	if changed == "Phase" and phase == "playing" then
		-- empieza una partida: se abren los cartones
		if not expanded then
			setExpanded(true)
		end
		if mode then
			local sub = "ETAPA 1 · " .. Bingo.stageName(mode, 1, figures[1])
			showBanner(if turbo then "¡EMPIEZA EN TURBO!" else "¡EMPIEZA!", sub, if turbo then C.gold else Color3.fromHex(mode.color))
		end
	elseif changed == "Drawn" and #drawnList > oldCount and phase == "playing" then
		Audio.play("pop")
	end
	local showcase = folder:GetAttribute("Showcase") ~= nil
	if showcase == root.Visible then
		root.Visible = not showcase
		if not showcase then
			Ui.pop(if expanded then main else bar, 0, 0.94)
		end
	end
	render()
	if changed == "Stage" then
		checkLate() -- la etapa que tenías completa sin cantar ya la ganó otro
	end
end

-- Tras un teletransporte la cámara conserva su giro anterior: se pone detrás del personaje, mirando a donde mira él
-- (en los lobbies, a la pantalla gigante).
local function faceForward()
	local rootPart = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if rootPart then
		local look = rootPart.CFrame.LookVector
		workspace.CurrentCamera.CFrame = CFrame.lookAt(rootPart.Position - look * 14 + Vector3.new(0, 6, 0), rootPart.Position + look * 12 + Vector3.new(0, 3, 0))
	end
end
player.CharacterAdded:Connect(function()
	if player:GetAttribute("Lobby") then
		task.delay(0.6, faceForward)
	end
end)

-- Al sentarse en un lobby se abren los cartones (si estaban ocultos). En las atracciones no: ahí se va a mirar.
local function watchSeat(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if humanoid then
		humanoid.Seated:Connect(function(active: boolean, seat: BasePart?)
			local ride = seat and seat.Parent and (seat.Parent:HasTag("RideCar") or seat.Parent:HasTag("Swing") or seat.Parent:HasTag("Carousel"))
			if active and folder and not expanded and not ride then
				setExpanded(true)
			end
		end)
	end
end
player.CharacterAdded:Connect(watchSeat)
if player.Character then
	task.spawn(watchSeat, player.Character)
end

local LOBBY_ATTRIBUTES = {
	"Phase", "NextAt", "NextBall", "GameId", "Mode", "Figures", "Stage", "Drawn", "Winners",
	"Turbo", "Interval", "VotesNormal", "VotesTurbo", "Showcase", "NextMode",
}
local connections = {}
local function bind()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	local key = player:GetAttribute("Lobby")
	folder = if key then state:WaitForChild(key) else nil
	lobbyInfo = nil
	for _, info in Bingo.LOBBIES do
		if info.key == key then
			lobbyInfo = info
		end
	end
	gui.Enabled = folder ~= nil
	setExpanded(true)
	if folder then
		task.delay(0.4, faceForward) -- el servidor acaba de llevar al personaje al lobby
		for _, attr in LOBBY_ATTRIBUTES do
			table.insert(connections, folder:GetAttributeChangedSignal(attr):Connect(function()
				sync(attr)
			end))
		end
		sync(nil)
	end
end

-- Perfil: tema del cartón y marcador (se reconstruyen si cambian), ajustes y cartones elegidos.
Ui.onProfile(function(p)
	profile = p
	if pickedCards and p.settings and p.settings.cards == pickedCards then
		pickedCards = nil -- ya está guardado
	end
	local look = (p.equipped and p.equipped.card or "") .. "|" .. (p.equipped and p.equipped.dauber or "")
	if look ~= shownLook then
		shownLook = look
		theme, dauber = Looks.card(p), Looks.dauber(p)
		buildCards()
	end
	paintCells()
	refreshClaim()
	renderOverlay()
end)
player:GetAttributeChangedSignal("Vote"):Connect(renderOverlay)

local CONFETTI = { C.lime, C.gold, C.magenta, C.cyan, C.violet }
local function confetti()
	for k = 1, 30 do
		local piece = if k % 4 == 0
			then Ui.coin(26, { Parent = partyRoot })
			else Ui.new("Frame", { Size = UDim2.fromOffset(10, 16), BackgroundColor3 = CONFETTI[k % #CONFETTI + 1], BorderSizePixel = 0, Parent = partyRoot })
		local x = math.random(0, Ui.W)
		piece.Position = UDim2.fromOffset(x, -30 - math.random(0, 120))
		piece.Rotation = math.random(0, 360)
		local t = 1.6 + math.random() * 1.2
		Ui.tween(piece, { Position = UDim2.fromOffset(x + math.random(-140, 140), Ui.H + 40), Rotation = piece.Rotation + math.random(-400, 400) }, t, Enum.EasingStyle.Linear)
		task.delay(t, piece.Destroy, piece)
	end
end

Remotes.Celebrate.OnClientEvent:Connect(function(info)
	if typeof(info) ~= "table" then
		return
	end
	Audio.play(if info.final then "bingo" else "win")
	local calm = settingOn("calm", false)
	local group = Ui.new("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(Ui.W / 2, Ui.H * 0.42), Size = UDim2.fromOffset(780, 210),
		BackgroundTransparency = 1, Parent = partyRoot,
	})
	local scale = Ui.new("UIScale", { Scale = if calm then 1 else 0.5, Parent = group })
	if not calm then
		-- destello blanco breve y rayos que giran detrás del texto
		local flash = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.82, BorderSizePixel = 0, Parent = party })
		Ui.tween(flash, { BackgroundTransparency = 1 }, 0.45)
		task.delay(0.5, flash.Destroy, flash)
		local rays = Ui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(Ui.W / 2, Ui.H * 0.42), Size = UDim2.fromOffset(900, 900),
			BackgroundTransparency = 1, Parent = partyRoot,
		})
		for k = 1, 12 do
			Ui.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(46, 900), Rotation = k * 15,
				BackgroundColor3 = if info.final then C.gold else C.lime, BackgroundTransparency = 0.85, BorderSizePixel = 0, Parent = rays,
			}, {
				Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }),
			})
		end
		Ui.pop(rays, 0, 0.3)
		Ui.tween(rays, { Rotation = 60 }, 2.9, Enum.EasingStyle.Linear)
		task.delay(2.4, function()
			for _, ray in rays:GetChildren() do
				if ray:IsA("Frame") then
					Ui.tween(ray, { BackgroundTransparency = 1 }, 0.5)
				end
			end
			task.wait(0.55)
			rays:Destroy()
		end)
	end
	Ui.label({
		Text = info.call or "¡BINGO!", TextSize = if compact then 92 else 116, TextColor3 = C.gold, Size = UDim2.fromOffset(780, 140), Parent = group,
	}, { Ui.new("UIStroke", { Color = C.ink, Thickness = 5 }) })
	local coins, xp = info.coins or 0, info.xp or 0
	local function rewards(c: number): string
		local parts = {}
		if coins > 0 then
			table.insert(parts, "+" .. Ui.num(c) .. " monedas")
		end
		if xp > 0 then
			table.insert(parts, "+" .. xp .. " XP")
		end
		return table.concat(parts, "  ·  ")
	end
	local rewardLabel = Ui.label({
		Text = rewards(coins), FontFace = F.number, TextSize = 30, TextColor3 = C.lime,
		Position = UDim2.fromOffset(0, 146), Size = UDim2.fromOffset(780, 44), Parent = group,
	}, { Ui.new("UIStroke", { Color = C.ink, Thickness = 3 }) })
	if coins > 0 and not calm then
		Ui.count(rewardLabel, 0, coins, 1, rewards)
	end
	if not calm then
		Ui.tween(scale, { Scale = 1 }, 0.45, Enum.EasingStyle.Back)
		confetti()
	end
	task.delay(2.4, function()
		Ui.tween(group, { GroupTransparency = 1 }, 0.5)
		task.wait(0.55)
		group:Destroy()
	end)
end)

Remotes.Summary.OnClientEvent:Connect(function(info)
	if typeof(info) == "table" then
		summary = info
		renderOverlay()
	end
end)

player:GetAttributeChangedSignal("Lobby"):Connect(bind)
player:GetAttributeChangedSignal("Cards"):Connect(buildCards)
player:GetAttributeChangedSignal("Hint"):Connect(function()
	paintCells()
	refreshBoost()
end)
bind()
buildCards()

-- Si cambia la pantalla (o el HUD se acaba de encender: apagado, Roblox no actualiza dónde cae) y los cartones
-- tendrían que ir en otro sitio, se vuelven a colocar.
local relayout = 0
local function screenChanged()
	relayout += 1
	local token = relayout
	task.delay(0.3, function()
		if token == relayout and cardsMode and #cards > 0 then
			local x, y = cardsCorner(cardsMode, #cards)
			if placedAt ~= x .. "," .. y then
				buildCards()
			end
		end
	end)
end
root:GetPropertyChangedSignal("AbsolutePosition"):Connect(screenChanged)
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(screenChanged)

local travelling = false
joinBtn.Activated:Connect(function()
	local info = joinTo
	if not info or travelling then
		return
	end
	travelling = true
	Audio.play("click")
	Ui.transition(info.name, info.place, Color3.fromHex(info.color), function()
		Remotes.ChooseLobby:InvokeServer(info.key)
	end)
	travelling = false
end)

-- Cuenta atrás del panel de espera / ganadores (y de la barra con los cartones ocultos); cada segundo, el aviso
-- de juntarse (la gente de los otros lobbies cambia sin que cambie nada del tuyo)
task.spawn(function()
	local ticks = 0
	while true do
		local left = nextAt - workspace:GetServerTimeNow()
		ticks += 1
		if overlay.Visible then
			overlayTimer.Text = Ui.time(left)
			if ticks % 5 == 0 and refreshJoin() then
				stackOverlay()
			end
		end
		if bar.Visible and (phase == "waiting" or phase == "results") then
			barSub.Text = "Siguiente partida en " .. Ui.time(left)
		end
		task.wait(0.2)
	end
end)

-- Halo que late despacio detrás de CANTAR mientras se puede cantar
task.spawn(function()
	while true do
		if claimReady and gui.Enabled then
			Ui.tween(claimGlow, { BackgroundTransparency = 0.5 }, 0.7, Enum.EasingStyle.Sine)
			task.wait(0.7)
			Ui.tween(claimGlow, { BackgroundTransparency = 0.88 }, 0.7, Enum.EasingStyle.Sine)
			task.wait(0.7)
		else
			claimGlow.BackgroundTransparency = 1
			task.wait(0.2)
		end
	end
end)

-- Con una ventana o el tutorial abiertos se quita el chat: su ventana se queda con los clics de la esquina de
-- arriba a la izquierda aunque se vea transparente. En táctil, el joystick y el salto se quitan mientras
-- tapan el menú, los cartones o una ventana.
local TextChatService = game:GetService("TextChatService")
task.spawn(function()
	local shownModal, shownCovered = nil, nil
	while true do
		local modal, menu = false, false
		for _, g in playerGui:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled then
				modal = modal or g.Name == "Tutorial" or g:GetAttribute("Window") == true
				menu = menu or g.Name == "Menu"
			end
		end
		if modal ~= shownModal then
			shownModal = modal
			for _, class in { "ChatWindowConfiguration", "ChatInputBarConfiguration" } do
				local config = TextChatService:FindFirstChildOfClass(class)
				if config then
					pcall(function()
						config.Enabled = not modal
					end)
				end
			end
		end
		local covered = modal or menu or (gui.Enabled and expanded)
		if covered ~= shownCovered then
			shownCovered = covered
			pcall(function()
				GuiService.TouchControlsEnabled = not covered
			end)
		end
		task.wait(0.25)
	end
end)

-- Partida guiada: la primera vez que juegas (perfil.tutorial == false), y cuando lo pides en Ajustes (atributo
-- local ShowTutorial), un globo con un aro te va señalando en tu primera partida de verdad qué hacer:
--   1 elegir un lobby · 2 esperar a que empiece · 3 tus cartones · 4 la bola que sale y marcarla en tu cartón
--   5 las 3 etapas · 6 el botón de cantar (cuando se enciende, te lo señala) · 7 listo.
-- No tapa nada: el juego sigue y se puede SALTAR en cualquier momento. Al acabar, Remotes.TutorialDone con
-- "done" o "skip" y el paso al que llegó (para la analítica). Señala las piezas del HUD por su nombre
-- (PanelBola, Cartones, Etapas, Cantar y las Casilla con su atributo Value y Marked: ver Hud.client.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bingo = require(ReplicatedStorage.Shared.Bingo)
local Ui = require(script.Parent.Ui)
local Audio = require(script.Parent.Audio)
local C, F = Ui.C, Ui.F

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local state = ReplicatedStorage:WaitForChild("LobbyState")

local compact = Ui.compact
local BUBBLE_W = if compact then 330 else 380
local RING_PAD = 6

local gui, root = Ui.screen("Tutorial", playerGui)
gui.DisplayOrder = 50
gui.Enabled = false

-- el aro que rodea lo que se señala (no recibe toques: debajo se sigue jugando)
local ring = Ui.new("Frame", { BackgroundTransparency = 1, Visible = false, Parent = root }, { Ui.corner(14) })
local ringStroke = Ui.stroke(C.gold, 3, 0)
ringStroke.Parent = ring

-- el globo
local bubble = Ui.new("CanvasGroup", { Size = UDim2.fromOffset(BUBBLE_W, 150), BackgroundTransparency = 1, Visible = false, Parent = root })
local card = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), Parent = bubble })
Ui.surface(card, C.gold, Color3.fromHex("#24337F"), Color3.fromHex("#0D133A"), 16)
local stepLabel = Ui.label({
	Text = "", FontFace = F.number, TextSize = 12, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right,
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 12), Size = UDim2.fromOffset(80, 16), Parent = card,
})
local title = Ui.label({
	Text = "", TextSize = if compact then 19 else 22, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(16, 10), Size = UDim2.fromOffset(BUBBLE_W - 110, 28), Parent = card,
})
local text = Ui.label({
	Text = "", FontFace = F.body, TextSize = if compact then 15 else 17, TextColor3 = C.text, TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	Position = UDim2.fromOffset(16, 40), Size = UDim2.fromOffset(BUBBLE_W - 32, 60), Parent = card,
})
local skipBtn = Ui.button({
	Text = "SALTAR", TextSize = 14, TextColor3 = C.sub, BackgroundColor3 = C.panel,
	AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -12), Size = UDim2.fromOffset(96, 32), Parent = card,
}, { Ui.corner(8) })
local nextBtn = Ui.button({
	Text = "", TextSize = 16, BackgroundColor3 = C.lime,
	AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -12), Size = UDim2.fromOffset(140, 32), Parent = card,
}, { Ui.corner(8) })

local running, step = false, 0
local pressed = false -- se pulsó el botón del globo
local target: GuiObject? = nil -- lo que se señala (nil = el globo va solo)
local corner = "center" -- dónde va el globo sin nada que señalar: "center" o "top"

local function hud(): ScreenGui?
	return playerGui:FindFirstChild("Hud") :: ScreenGui?
end
local function hudPart(name: string): GuiObject?
	local h = hud()
	return h and h:FindFirstChild(name, true) :: GuiObject?
end

-- Enseña el globo (con animación si cambia de paso). button = texto del botón (nil = sin botón: se avanza jugando).
local function say(n: number, what: GuiObject?, head: string, body: string, button: string?, where: string?)
	local fresh = n ~= step or not bubble.Visible
	step, target, corner, pressed = n, what, where or "center", false
	stepLabel.Text = "PASO " .. n .. " DE 7"
	title.Text, text.Text = head, body
	nextBtn.Visible = button ~= nil
	nextBtn.Text = button or ""
	-- alto según el texto
	local bounds = game:GetService("TextService"):GetTextSize(body, text.TextSize, Enum.Font.SourceSans, Vector2.new(BUBBLE_W - 32, 1000))
	local textH = math.max(40, math.ceil(bounds.Y * 1.15) + 6) -- medido con otra fuente: algo de margen
	text.Size = UDim2.fromOffset(BUBBLE_W - 32, textH)
	bubble.Size = UDim2.fromOffset(BUBBLE_W, 40 + textH + 54)
	bubble.Visible = true
	if fresh then
		bubble.GroupTransparency = 1
		Ui.tween(bubble, { GroupTransparency = 0 }, 0.3)
		Ui.pop(card, 0, 0.9)
		Audio.play("notify")
	end
end

local function hideBubble()
	bubble.Visible, ring.Visible, target = false, false, nil
end

-- Con una ventana abierta (tienda, tablero de bolas...) el tutorial espera escondido: señalaría lo que tapa. Igual
-- mientras se enseña a quien ganó una etapa (el HUD se aparta y la cámara va a los ganadores).
local function windowOpen(): boolean
	local key = player:GetAttribute("Lobby")
	local lobby = key and state:FindFirstChild(key)
	if lobby and lobby:GetAttribute("Showcase") then
		return true
	end
	for _, g in playerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and g:GetAttribute("Window") == true then
			return true
		end
	end
	return false
end

-- Coloca el aro y el globo cada fotograma (los cartones se mueven al repartirse; el HUD se puede ocultar).
RunService.RenderStepped:Connect(function()
	if not running or not bubble.Visible then
		return
	end
	root.Visible = not windowOpen()
	local scale = root.AbsoluteSize.X / Ui.W
	local h = hud()
	local shown = target ~= nil and target.Parent ~= nil and h ~= nil and h.Enabled and h:GetAttribute("Expanded") ~= false
	local bw, bh = bubble.Size.X.Offset, bubble.Size.Y.Offset
	local x, y
	if shown and target then
		local pos = (target.AbsolutePosition - root.AbsolutePosition) / scale
		local size = target.AbsoluteSize / scale
		ring.Visible = true
		ring.Position = UDim2.fromOffset(pos.X - RING_PAD, pos.Y - RING_PAD)
		ring.Size = UDim2.fromOffset(size.X + 2 * RING_PAD, size.Y + 2 * RING_PAD)
		if pos.X + size.X < Ui.W * 0.3 then -- lo de la izquierda (la bola, cantar): el globo a su derecha
			x, y = pos.X + size.X + 18, pos.Y + size.Y / 2 - bh / 2
		elseif pos.Y + size.Y / 2 < Ui.H * 0.5 then -- arriba: el globo debajo
			x, y = pos.X + size.X / 2 - bw / 2, pos.Y + size.Y + 16
		else -- abajo: el globo encima
			x, y = pos.X + size.X / 2 - bw / 2, pos.Y - bh - 16
		end
		if size.Y > Ui.H * 0.5 then -- algo enorme (los cartones): el globo por dentro, abajo
			y = pos.Y + size.Y - bh - 12
		end
	else
		ring.Visible = false
		x = if corner == "top" then Ui.W - bw - 24 else Ui.W / 2 - bw / 2
		y = if corner == "top" then (if compact then 64 else 90) else Ui.H / 2 - bh / 2
	end
	bubble.Position = UDim2.fromOffset(math.clamp(x, 12, Ui.W - bw - 12), math.clamp(y, 12, Ui.H - bh - 12))
end)

-- El aro late despacio.
task.spawn(function()
	while true do
		if ring.Visible then
			Ui.tween(ringStroke, { Transparency = 0.55 }, 0.8, Enum.EasingStyle.Sine)
			task.wait(0.8)
			Ui.tween(ringStroke, { Transparency = 0 }, 0.8, Enum.EasingStyle.Sine)
			task.wait(0.8)
		else
			task.wait(0.2)
		end
	end
end)

-- Lo que se mira del lobby
local function folder(): Instance?
	local key = player:GetAttribute("Lobby")
	return key and state:FindFirstChild(key)
end
local function drawn(): { number }
	local f = folder()
	local list = {}
	for _, s in string.split(f and f:GetAttribute("Drawn") or "", ",") do
		local n = tonumber(s)
		if n then
			table.insert(list, n)
		end
	end
	return list
end
-- Hay partida y tienes cartones en ella.
local function playing(): boolean
	local f = folder()
	if not f or f:GetAttribute("Phase") ~= "playing" then
		return false
	end
	local ok, data = pcall(game:GetService("HttpService").JSONDecode, game:GetService("HttpService"), player:GetAttribute("Cards") or "")
	return ok and typeof(data) == "table" and data.game == f:GetAttribute("GameId")
end
local function mode()
	local f = folder()
	return f and Bingo.MODES[f:GetAttribute("Mode") or ""]
end
-- La casilla (sin marcar) de tus cartones con el número n.
local function cellWith(n: number): GuiObject?
	local area = hudPart("Cartones")
	for _, b in if area then area:GetDescendants() else {} do
		if b.Name == "Casilla" and b:GetAttribute("Value") == n and not b:GetAttribute("Marked") then
			return b :: GuiObject
		end
	end
	return nil
end

-- Espera a que se cumpla `ready` (o a que se salte el tutorial).
local function waitFor(ready: () -> boolean)
	while running and not ready() do
		task.wait(0.1)
	end
end

local celebrated = false
Remotes.Celebrate.OnClientEvent:Connect(function()
	celebrated = true
end)

local function finish(reason: string)
	if not running then
		return
	end
	running = false
	hideBubble()
	gui.Enabled = false
	player:SetAttribute("ShowTutorial", nil)
	Remotes.TutorialDone:FireServer(reason, step)
end

local function run()
	-- 1-2: a un lobby y a que empiece una partida contigo dentro
	while running and not playing() do
		if not player:GetAttribute("Lobby") then
			say(1, nil, "¡BIENVENIDO!", "Elige un lobby para jugar: el PRINCIPAL es el recomendado. Te enseño a jugar en tu primera partida.", nil, "top")
			waitFor(function()
				return player:GetAttribute("Lobby") ~= nil
			end)
		else
			say(2, hudPart("ElegirCartones"), "LA PARTIDA EMPIEZA ENSEGUIDA",
				"Mientras esperas, elige cuántos cartones quieres jugar, de 1 a 6. Son gratis: aquí nunca se apuesta nada.")
			waitFor(function()
				return playing() or not player:GetAttribute("Lobby")
			end)
		end
	end
	-- 3: los cartones
	local seen = #drawn()
	say(3, hudPart("Cartones"), "TUS CARTONES", "Cada vez que sale una bola, búscala en tus cartones. Aquí no se marca solo: lo marcas tú.", "SIGUIENTE")
	waitFor(function()
		return pressed or #drawn() > seen or not playing()
	end)
	-- 4: la bola y marcarla (hasta que marques una)
	local marked = false
	while running and not marked and playing() do
		local list = drawn()
		local n = list[#list]
		local m = mode()
		if not n or not m then
			say(4, hudPart("PanelBola"), "LA BOLA", "Aquí sale cada bola, con una cuenta atrás hasta la siguiente.")
			waitFor(function()
				return #drawn() > #list or not playing()
			end)
		else
			local name = if m.deck then Bingo.ballLabel(m, n) elseif m.balls == 75 then "el " .. Bingo.ballLabel(m, n) else "el " .. n
			local cell = cellWith(n)
			if cell then
				local tap = if m.deck then "Tócala en tu tabla para marcarla." else "Tócalo en tu cartón para marcarlo."
				say(4, cell, if m.deck then "¡LA TIENES!" else "¡LO TIENES!", "Ha salido " .. name .. ". " .. tap)
				waitFor(function()
					marked = cell:GetAttribute("Marked") == true
					return marked or #drawn() > #list or not playing()
				end)
			else
				say(4, hudPart("PanelBola"), "LA BOLA QUE SALE", "Ha salido " .. name .. ". No está en tus cartones: espera a la siguiente.")
				waitFor(function()
					return #drawn() > #list or not playing()
				end)
			end
		end
	end
	if not running then
		return
	elseif not marked then
		return run() -- acabó la partida sin marcar ninguna: se sigue en la próxima
	end
	-- 5: las etapas
	local m, f = mode(), folder()
	local stage = f and f:GetAttribute("Stage") or 1
	local figures = string.split(f and f:GetAttribute("Figures") or "", ",")
	local stageName = if m then Bingo.stageName(m, stage, tonumber(figures[stage])) else "LA ETAPA"
	say(5, hudPart("Etapas"), "3 ETAPAS POR PARTIDA",
		"Ahora toca " .. stageName .. ". Quien la complete primero la gana; luego vienen las siguientes.", "SIGUIENTE")
	waitFor(function()
		return pressed
	end)
	-- 6: cantar
	local call = if m then Bingo.callText(m, stage) else "¡BINGO!"
	say(6, hudPart("Cantar"), "CANTA PARA GANAR",
		"Cuando completes la etapa, este botón se enciende: púlsalo para cantar " .. call .. ". Si te equivocas, no pasa nada.", "ENTENDIDO")
	waitFor(function()
		return pressed
	end)
	hideBubble()
	celebrated = false
	local pointed = false
	waitFor(function()
		local claim = hudPart("Cantar")
		local now = folder()
		if claim and claim:GetAttribute("Ready") and not pointed then
			pointed = true
			say(6, claim, "¡YA LO TIENES!", "Pulsa el botón para cantar " .. Ui.upper(claim.Text) .. ".")
		end
		return celebrated or not playing() or (now ~= nil and (now:GetAttribute("Stage") or 1) > stage)
	end)
	if not running then
		return
	end
	-- 7: listo
	say(7, nil, "¡YA SABES JUGAR!", "Ganas monedas en cada etapa y gemas con las misiones diarias, y las usas en la tienda. ¡Mucha suerte!", "¡A JUGAR!")
	waitFor(function()
		return pressed
	end)
	finish("done")
end

local shownOnce = false
local function maybeStart()
	if running or not player:GetAttribute("Loaded") then
		return
	end
	local profile = Ui.profile()
	local firstTime = profile ~= nil and profile.tutorial == false and not shownOnce
	if player:GetAttribute("ShowTutorial") or firstTime then
		running, shownOnce, step = true, true, 0
		gui.Enabled = true
		task.spawn(run)
	end
end

nextBtn.Activated:Connect(function()
	Audio.play("click")
	pressed = true
end)
skipBtn.Activated:Connect(function()
	Audio.play("click")
	finish("skip")
end)

player:GetAttributeChangedSignal("Loaded"):Connect(maybeStart)
player:GetAttributeChangedSignal("ShowTutorial"):Connect(maybeStart)
Ui.onProfile(maybeStart)

-- Ventana POTENCIADORES: lo que tienes y para qué sirve cada uno.
--   Lupas (en el código, pistas): USAR durante una partida; desde ese momento hasta que acaba, el número que acaba
--     de salir se ilumina en tus cartones (lo dibuja Hud.client con el atributo Hint). No marca nada: marcas tú.
--   Monedas x2: ACTIVAR gasta una carga y suma Catalog.X2_SECONDS de juego; se ve el tiempo que queda.
--   Bonus de amigo: activo si juega en el servidor alguien que es tu amigo en Roblox (atributo Friends); INVITAR.
-- CONSEGUIR MÁS abre la pestaña de la tienda. Se abre desde el botón de la partida, el «x2» de la barra de arriba y
-- la tienda. Todo lo decide el servidor (Lobbies: UseHint; Economy: Boost y Friends).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Ui = require(script.Parent.Ui)
local Audio = require(script.Parent.Audio)
local C, F = Ui.C, Ui.F

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local state = ReplicatedStorage:WaitForChild("LobbyState")

local PINK = Color3.fromHex("#FF7AB6")
local MINUTES = Catalog.X2_SECONDS // 60
local PERCENT = math.round(Catalog.FRIEND_BONUS * 100)
local HINT_TEXT = "Una lupa dura una partida: desde que la usas, el número que acaba de salir se ilumina en tus cartones. Lo marcas tú."

local gui, body = Ui.window("Boosts", "POTENCIADORES", 820, 520, "potion", Ui.HINT)
local BW, BH = body.Size.X.Offset, body.Size.Y.Offset
local compact = BH < 440
local GAP = 10
local FOOT = if compact then 56 else 64
local ROW_H = math.floor((BH - 8 - FOOT - 2 * GAP) / 3)
local ROW_W = BW - 48
local PIC = ROW_H - 16
local TEXT_X = 16 + PIC + 16
local BTN_W = 176
local TEXT_W = ROW_W - TEXT_X - BTN_W - 28

-- Una fila: el dibujo, el nombre con una etiqueta (cuántos tienes o si está activo), lo que hace y su botón.
local function row(order: number, image: string, name: string, accent: Color3)
	local frame = Ui.new("Frame", { Position = UDim2.fromOffset(24, (order - 1) * (ROW_H + GAP)), Size = UDim2.fromOffset(ROW_W, ROW_H), Parent = body })
	Ui.tile(frame, accent, 14)
	Ui.image(image, 1, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.fromOffset(PIC, PIC), Parent = frame })
	local line = Ui.new("Frame", { Position = UDim2.fromOffset(TEXT_X, 10), Size = UDim2.fromOffset(TEXT_W, 30), BackgroundTransparency = 1, Parent = frame }, {
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	Ui.label({ Text = name, TextSize = 24, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), LayoutOrder = 1, Parent = line })
	local pill = Ui.label({
		Text = "", TextSize = 14, TextColor3 = C.ink, BackgroundTransparency = 0, BackgroundColor3 = accent, AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 24), LayoutOrder = 2, Parent = line,
	}, { Ui.round(), Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }) })
	local info = Ui.label({
		Text = "", FontFace = F.body, TextSize = 16, TextColor3 = C.sub, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(TEXT_X, 44), Size = UDim2.fromOffset(TEXT_W, ROW_H - 50), Parent = frame,
	})
	local button = Ui.button({
		Text = "", TextSize = 20, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(BTN_W, 50), Parent = frame,
	}, { Ui.corner(12) })
	return { pill = pill, info = info, button = button }
end

local hintRow = row(1, Ui.BOOSTS.hint, "LUPAS", Ui.HINT)
local x2Row = row(2, Ui.BOOSTS.x2, "MONEDAS X2", C.gold)
local friendRow = row(3, Ui.BOOSTS.friends, "BONUS DE AMIGO", PINK)
local more = Ui.button({
	Text = "CONSEGUIR MÁS", TextSize = 20, BackgroundColor3 = C.lime, AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.fromOffset(300, FOOT - 16), Parent = body,
}, { Ui.corner(12) })

local function setButton(b: TextButton, text: string, color: Color3, enabled: boolean)
	b.Text = text
	b.BackgroundColor3 = if enabled then color else C.panelDark
	b.TextColor3 = if enabled then C.ink else C.sub
	b.AutoButtonColor = enabled
end

-- La partida en juego de tu lobby, si juegas en ella (tienes sus cartones); si no, nil.
local function currentGame(): number?
	local key = player:GetAttribute("Lobby")
	local folder = key and state:FindFirstChild(key)
	if not folder or folder:GetAttribute("Phase") ~= "playing" then
		return nil
	end
	local id = folder:GetAttribute("GameId")
	local ok, cards = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("Cards") or "")
	return if ok and typeof(cards) == "table" and cards.game == id then id else nil
end

local boostEnds = 0 -- hora local a la que se acaba Monedas x2 (como en la barra de arriba)
local function refresh()
	local p = Ui.profile() or {}
	local game = currentGame()
	local hints = p.hint or 0
	local active = game ~= nil and player:GetAttribute("Hint") == game
	hintRow.pill.Text = if active then "ACTIVA · TIENES " .. hints else "TIENES " .. hints
	if active then
		hintRow.info.Text = "Activa en esta partida: hasta que acabe, el número que acaba de salir se resalta en tus cartones."
		setButton(hintRow.button, "EN USO", C.panelDark, false)
	elseif hints == 0 then
		hintRow.info.Text = HINT_TEXT
		setButton(hintRow.button, "CONSEGUIR", C.lime, true)
	else
		hintRow.info.Text = if game then HINT_TEXT else "Úsala durante una partida: hasta que acabe, el número que acaba de salir se resalta en tus cartones."
		setButton(hintRow.button, "USAR", Ui.HINT, game ~= nil)
	end
	local charges, left = p.x2 or 0, boostEnds - os.clock()
	x2Row.pill.Text = "TIENES " .. charges .. (if charges == 1 then " CARGA" else " CARGAS")
	x2Row.info.Text = if left > 0
		then "Activo: quedan " .. Ui.time(left) .. " de juego con el doble de monedas. Otra carga suma " .. MINUTES .. " minutos más."
		else "Cada carga da el doble de monedas durante " .. MINUTES .. " minutos de juego. Actívala cuando quieras."
	setButton(x2Row.button, if charges > 0 then "ACTIVAR" else "CONSEGUIR", if charges > 0 then C.gold else C.lime, true)
	local friends = player:GetAttribute("Friends") or 0
	friendRow.pill.Text = if friends > 0 then "ACTIVO" else "SIN AMIGOS AQUÍ"
	friendRow.pill.BackgroundColor3 = if friends > 0 then C.lime else C.dim
	friendRow.info.Text = if friends > 0
		then "+" .. PERCENT .. " % de monedas: " .. (if friends == 1 then "juega aquí un amigo tuyo." else "juegan aquí " .. friends .. " amigos tuyos.") .. " Se suma al VIP."
		else "+" .. PERCENT .. " % de monedas si juega en tu servidor alguien que es tu amigo en Roblox. Se suma al VIP."
	setButton(friendRow.button, "INVITAR", C.cyan, true)
end

local function openShop()
	Audio.play("click")
	local shop = playerGui:FindFirstChild("Shop")
	if shop then
		shop:SetAttribute("Tab", "boost") -- la tienda abre en su pestaña (Shop.client)
		Ui.open("Shop")
	end
end

local busy = false
hintRow.button.Activated:Connect(function()
	local p = Ui.profile() or {}
	local game = currentGame()
	if busy then
		return
	elseif (p.hint or 0) == 0 then
		openShop()
		return
	elseif not game or player:GetAttribute("Hint") == game then
		Audio.play("error")
		Ui.toast(if game then "Ya usas una lupa en esta partida" else "La lupa se usa durante una partida", C.sub)
		return
	end
	busy = true
	local ok, message = Remotes.UseHint:InvokeServer()
	busy = false
	if ok then
		Audio.play("win")
		Ui.toast("¡Lupa activada! Hasta que acabe la partida, el número que sale se ilumina en tus cartones", Ui.HINT)
		Ui.close(gui) -- de vuelta a los cartones
	else
		Audio.play("error")
		Ui.toast(message or "No se pudo usar la lupa", C.sub)
	end
	refresh()
end)

x2Row.button.Activated:Connect(function()
	local p = Ui.profile() or {}
	if busy then
		return
	elseif (p.x2 or 0) == 0 then
		openShop()
		return
	end
	busy = true
	local ok, message = Remotes.Boost:InvokeServer("activate")
	busy = false
	if ok then
		Audio.play("win")
		Ui.toast("¡Monedas x2 activo! +" .. MINUTES .. " minutos de juego", C.gold)
	else
		Audio.play("error")
		Ui.toast(message or "No se pudo activar", C.sub)
	end
end)

friendRow.button.Activated:Connect(function()
	Audio.play("click")
	Ui.invite()
end)
more.Activated:Connect(openShop)

Ui.onProfile(function(p)
	boostEnds = os.clock() + (p.boost or 0)
	refresh()
end)
player:GetAttributeChangedSignal("Hint"):Connect(refresh)
player:GetAttributeChangedSignal("Friends"):Connect(refresh)
gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if gui.Enabled then
		Audio.play("open")
		refresh()
	end
end)
-- abierta: el tiempo de x2 corre y la partida empieza o acaba
task.spawn(function()
	while true do
		task.wait(1)
		if gui.Enabled then
			refresh()
		end
	end
end)

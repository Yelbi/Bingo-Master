-- Ventana LOBBIES (botón dorado del HUD y de la barra lateral): todos los lobbies con lo que pasa en cada uno
-- ahora mismo (partida, cuenta atrás, jugadores y cuántos son amigos tuyos) y un botón para ir, con la cortina del
-- viaje delante. Arriba, INVITAR abre la ventana de Roblox para invitar amigos y SERVIDOR PRIVADO, la de comprar uno.
-- Debajo, los sitios de la plaza principal (Bingo.ZONES): un toque y la cortina te lleva (Remotes.Travel).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bingo = require(ReplicatedStorage.Shared.Bingo)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Ui = require(script.Parent.Ui)
local Audio = require(script.Parent.Audio)
local C, F = Ui.C, Ui.F

local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("LobbyState")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local compact = Ui.compact

local gui, body = Ui.window("Lobbies", "LOBBIES", 760, 560, "globe", C.gold)
local BW, BH = body.Size.X.Offset, body.Size.Y.Offset
local PAD, GAP = 18, if compact then 8 else 10
local open = {} -- solo los lobbies abiertos (Bingo.LOBBIES, open): los demás esperan a que haya más jugadores
for _, info in Bingo.LOBBIES do
	if info.open then
		table.insert(open, info)
	end
end
-- abajo, los sitios de la plaza a los que se puede ir (Bingo.ZONES) en una cuadrícula de 4 columnas
local ZONE_COLS = 4
local ZONE_ROWS = math.ceil(#Bingo.ZONES / ZONE_COLS)
local ZONE_H = if compact then 52 else 62
local NOTE_H = if #open < #Bingo.LOBBIES then (if compact then 22 else 26) else 0
local HEAD_H = if compact then 26 else 30
local GRID_H = HEAD_H + ZONE_ROWS * ZONE_H + (ZONE_ROWS - 1) * GAP
-- shortcut: con los 5 lobbies abiertos las filas quedan bajas; entonces habría que agrandar la ventana
local ROW_H = math.min(if compact then 84 else 100, math.floor((BH - 4 - PAD - NOTE_H - GAP - GRID_H - GAP * (#open - 1)) / #open))

-- INVITAR en la cabecera, a la izquierda de la ×
local inviteBtn = Ui.button({
	Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(BW - 72, -64), Size = UDim2.fromOffset(if compact then 132 else 150, 44), Parent = body,
})
Ui.surface(inviteBtn, C.magenta, Color3.fromHex("#2C3C90"), Color3.fromHex("#151D50"), 12)
local inviteRow = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = inviteBtn }, {
	Ui.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
Ui.icon("invite", 20, C.magenta, { LayoutOrder = 1, Parent = inviteRow })
Ui.label({ Text = "INVITAR", TextSize = if compact then 16 else 18, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = inviteRow })
inviteBtn.Activated:Connect(function()
	Audio.play("click")
	Ui.invite()
end)
-- y a su izquierda, el servidor privado: un lobby solo para ti y tus amigos (lo vende Roblox, cada mes)
local privateBtn = Ui.button({
	Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(BW - 72 - (if compact then 132 else 150) - 10, -64),
	Size = UDim2.fromOffset(if compact then 170 else 250, 44), Parent = body,
})
Ui.surface(privateBtn, C.cyan, Color3.fromHex("#2C3C90"), Color3.fromHex("#151D50"), 12)
-- el texto va en una etiqueta aparte: el degradado del botón también oscurecería su propio texto (igual que en INVITAR)
Ui.label({
	Text = if compact then "SERVIDOR PRIVADO" else "SERVIDOR PRIVADO · R$ " .. Catalog.PRIVATE_SERVER_ROBUX, TextSize = if compact then 14 else 16,
	TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = privateBtn,
})
privateBtn.Activated:Connect(function()
	Audio.play("click")
	Ui.privateServer()
end)

local rows: { () -> () } = {}
local busy = false
for i, info in open do
	local color = Color3.fromHex(info.color)
	local folder = state:WaitForChild(info.key)
	local stroke = Ui.stroke(color, 1.5, 0.6)
	local row = Ui.new("Frame", {
		Position = UDim2.fromOffset(PAD, 4 + (i - 1) * (ROW_H + GAP)), Size = UDim2.fromOffset(BW - 2 * PAD, ROW_H),
		BackgroundColor3 = C.panelDark, BackgroundTransparency = 0.25, Parent = body,
	}, { Ui.corner(14), stroke })
	Ui.new("Frame", { Position = UDim2.fromOffset(10, 10), Size = UDim2.new(0, 5, 1, -20), BackgroundColor3 = color, BorderSizePixel = 0, Parent = row }, { Ui.round() })
	local nameSize, small = if compact then 20 else 24, if compact then 13 else 15
	Ui.label({
		Text = info.name, TextSize = nameSize, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.new(0, 26, 0.5, -nameSize - 3), Size = UDim2.new(0.5, -30, 0, nameSize + 4), Parent = row,
	})
	Ui.label({
		Text = info.place, FontFace = F.bodyBold, TextSize = small, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.new(0, 26, 0.5, 3), Size = UDim2.new(0.5, -30, 0, small + 5), Parent = row,
	})
	local status = Ui.label({
		Text = "", FontFace = F.bodyBold, TextSize = small + 1, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.new(0.5, 0, 0.5, -small - 5), Size = UDim2.new(0.5, -150, 0, small + 5), Parent = row,
	})
	local people = Ui.label({
		Text = "", FontFace = F.bodyBold, TextSize = small - 1, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.new(0.5, 0, 0.5, 3), Size = UDim2.new(0.5, -150, 0, small + 3), Parent = row,
	})
	local go = Ui.button({
		Text = "IR  ▶", TextSize = if compact then 16 else 18, BackgroundColor3 = C.gold, AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(if compact then 104 else 120, if compact then 38 else 44), Parent = row,
	}, { Ui.corner(12) })
	go.Activated:Connect(function()
		if busy then
			return
		end
		busy = true
		Audio.play("click")
		Ui.close(gui)
		Ui.transition(info.name, info.place, color, function()
			Remotes.ChooseLobby:InvokeServer(info.key) -- el tuyo: vuelves a su entrada
		end)
		busy = false
	end)
	rows[i] = function()
		local phase = folder:GetAttribute("Phase")
		local left = (folder:GetAttribute("NextAt") or 0) - workspace:GetServerTimeNow()
		if phase == "playing" then
			status.Text, status.TextColor3 = string.format("● EN PARTIDA · ETAPA %d DE 3", folder:GetAttribute("Stage") or 1), C.lime
		elseif phase == "waiting" or phase == "results" then
			status.Text = if left <= 0 then "EMPIEZA YA" elseif phase == "waiting" then "EMPIEZA EN " .. Ui.time(left) else "SIGUIENTE EN " .. Ui.time(left)
			status.TextColor3 = if phase == "waiting" then C.gold else C.cyan
		else
			status.Text, status.TextColor3 = "ESPERANDO JUGADORES", C.sub
		end
		local n = folder:GetAttribute("Players") or 0
		local friends = Ui.friendsIn(info.key)
		people.Text = (if n == 0 then "Nadie todavía" elseif n == 1 then "1 jugador" else n .. " jugadores")
			.. (if friends == 1 then "  ·  1 amigo" elseif friends > 1 then "  ·  " .. friends .. " amigos" else "")
		people.TextColor3 = if friends > 0 then C.lime else C.sub
		local here = player:GetAttribute("Lobby") == info.key
		go.Text = if here then "VOLVER" else "IR  ▶"
		stroke.Transparency = if here then 0.1 else 0.6
	end
end

local y = 4 + #open * (ROW_H + GAP)
if NOTE_H > 0 then
	Ui.label({
		Text = "Los lobbies de cada modo se abrirán cuando haya más jugadores. ¡Mientras, todos juntos en el principal!",
		FontFace = F.body, TextSize = if compact then 13 else 15, TextColor3 = C.sub, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(PAD + 4, y - 4), Size = UDim2.fromOffset(BW - 2 * PAD - 8, NOTE_H), Parent = body,
	})
	y += NOTE_H + GAP
end

-- Ir a un sitio de la plaza: detrás de la cortina, como los viajes entre lobbies (solo en el principal)
local zonesHead = Ui.label({
	Text = "IR A UN SITIO DE LA PLAZA", TextSize = if compact then 16 else 18, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(PAD + 4, y), Size = UDim2.fromOffset(BW - 2 * PAD - 8, HEAD_H - 6), Parent = body,
})
local zoneW = math.floor((BW - 2 * PAD - GAP * (ZONE_COLS - 1)) / ZONE_COLS)
local zoneTiles = {}
for i, zone in Bingo.ZONES do
	local color = Color3.fromHex(zone.color)
	local col, row = (i - 1) % ZONE_COLS, (i - 1) // ZONE_COLS
	local tile = Ui.button({
		Text = "", Position = UDim2.fromOffset(PAD + col * (zoneW + GAP), y + HEAD_H + row * (ZONE_H + GAP)), Size = UDim2.fromOffset(zoneW, ZONE_H), Parent = body,
	})
	Ui.surface(tile, color, Color3.fromHex("#283A8C"), Color3.fromHex("#141C4E"), 12)
	Ui.icon("pin", if compact then 20 else 24, color, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Parent = tile })
	local tx = if compact then 36 else 42
	Ui.label({
		Text = zone.name, TextSize = if compact then 14 else 16, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.new(0, tx, 0.5, if compact then -17 else -20), Size = UDim2.new(1, -tx - 8, 0, if compact then 18 else 20), Parent = tile,
	})
	Ui.label({
		Text = zone.sub, FontFace = F.bodyBold, TextSize = if compact then 11 else 13, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.new(0, tx, 0.5, 1), Size = UDim2.new(1, -tx - 8, 0, if compact then 15 else 17), Parent = tile,
	})
	tile.Activated:Connect(function()
		if busy then
			return
		end
		busy = true
		Audio.play("click")
		Ui.close(gui)
		Ui.transition(zone.name, Bingo.PLACES.principal, color, function()
			local root = if Remotes.Travel:InvokeServer(zone.key) and player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") then -- la cámara, detrás del personaje: que se vea el sitio al llegar
				local look = root.CFrame.LookVector
				workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position - look * 12 + Vector3.new(0, 4, 0), root.Position + look * 8)
			end
		end)
		busy = false
	end)
	table.insert(zoneTiles, tile)
end

local function refresh()
	for _, row in rows do
		row()
	end
	-- los sitios son de la plaza principal: desde otro lobby no se ofrecen
	local inPlaza = player:GetAttribute("Lobby") == "principal"
	zonesHead.Visible = inPlaza
	for _, tile in zoneTiles do
		tile.Visible = inPlaza
	end
end
gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if gui.Enabled then
		Audio.play("open")
		refresh()
	end
end)
task.spawn(function()
	while true do
		task.wait(0.5)
		if gui.Enabled then
			refresh()
		end
	end
end)

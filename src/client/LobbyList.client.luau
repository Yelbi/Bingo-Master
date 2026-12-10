-- Ventana LOBBIES (botón dorado del HUD y de la barra lateral): todos los lobbies con lo que pasa en cada uno
-- ahora mismo (partida, cuenta atrás, jugadores) y un botón para ir, con la cortina del viaje delante.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bingo = require(ReplicatedStorage.Shared.Bingo)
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
local ROW_H = math.floor((BH - 4 - PAD - GAP * (#Bingo.LOBBIES - 1)) / #Bingo.LOBBIES)

local rows: { () -> () } = {}
local busy = false
for i, info in Bingo.LOBBIES do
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
		people.Text = if n == 0 then "Nadie todavía" elseif n == 1 then "1 jugador" else n .. " jugadores"
		local here = player:GetAttribute("Lobby") == info.key
		go.Text = if here then "VOLVER" else "IR  ▶"
		stroke.Transparency = if here then 0.1 else 0.6
	end
end

local function refresh()
	for _, row in rows do
		row()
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

-- Tablero de bolas salidas: todas las bolas de la partida de tu lobby, las que ya salieron encendidas y la última
-- con un aro. Se abre desde el panel de la bola del HUD (tocando la bandeja de las anteriores o VER TODAS) y se
-- actualiza solo mientras está abierto.
--   Americano: una fila por letra (B-I-N-G-O, 15 números). Británico: 9 filas de 10. Bingo 80: 8 filas de 10, dos
--   por color. Lotería: los 36 dibujos.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bingo = require(ReplicatedStorage.Shared.Bingo)
local Ui = require(script.Parent.Ui)
local C, F = Ui.C, Ui.F

local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("LobbyState")

local LETTERS = { "#2FB8FF", "#FF2E88", "#DFE4FF", "#B6FF3B", "#FFC53D" } -- los del HUD
local GAP = 4

local gui, body = Ui.window("Board", "BOLAS SALIDAS", 800, 560, "grid", C.cyan)
local BW, BH = body.Size.X.Offset, body.Size.Y.Offset
local info = Ui.label({
	Text = "", FontFace = F.bodyBold, TextSize = 18, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(24, 0), Size = UDim2.fromOffset(BW - 48, 26), Parent = body,
})
local grid = Ui.new("Frame", { Position = UDim2.fromOffset(24, 34), Size = UDim2.fromOffset(BW - 48, BH - 54), BackgroundTransparency = 1, Parent = body })

type Cell = { frame: Frame, ring: UIStroke, color: Color3, label: TextLabel?, image: ImageLabel? }
local cells: { [number]: Cell } = {}
local shownMode, shownLast = nil, nil

-- Filas, columnas y el color de cada bola encendida.
local function shape(mode): (number, number, (number, number) -> Color3)
	if mode.deck then
		return 4, 9, function()
			return C.cell
		end
	elseif mode.balls == 75 then
		return 5, 15, function(_, r)
			return Color3.fromHex(LETTERS[r])
		end
	elseif mode.balls == 80 then
		return 8, 10, function(n)
			return Color3.fromHex(Bingo.COLORS80[(n - 1) // 20 + 1]) -- dos filas por color
		end
	end
	return 9, 10, function()
		return Color3.fromHex(mode.color)
	end
end

local function build(mode)
	grid:ClearAllChildren()
	table.clear(cells)
	shownLast = nil
	local rows, cols, colorOf = shape(mode)
	local lead = if mode.balls == 75 and not mode.deck then 1 else 0 -- la columna de las letras
	local across = cols + lead
	local gw, gh = grid.Size.X.Offset, grid.Size.Y.Offset
	local size = math.floor(math.min((gw - (across - 1) * GAP) / across, (gh - (rows - 1) * GAP) / rows))
	local x0 = math.floor((gw - (across * size + (across - 1) * GAP)) / 2)
	local y0 = math.floor((gh - (rows * size + (rows - 1) * GAP)) / 2)
	for r = 1, rows do
		local y = y0 + (r - 1) * (size + GAP)
		if lead == 1 then
			Ui.label({
				Text = string.sub("BINGO", r, r), FontFace = F.title, TextSize = math.floor(size * 0.62), TextColor3 = C.ink,
				BackgroundTransparency = 0, BackgroundColor3 = Color3.fromHex(LETTERS[r]), Position = UDim2.fromOffset(x0, y), Size = UDim2.fromOffset(size, size), Parent = grid,
			}, { Ui.corner(8) })
		end
		for c = 1, cols do
			local n = (r - 1) * cols + c
			local frame = Ui.new("Frame", {
				Position = UDim2.fromOffset(x0 + (c - 1 + lead) * (size + GAP), y), Size = UDim2.fromOffset(size, size),
				BackgroundColor3 = C.panelDark, Parent = grid,
			}, { if mode.deck then Ui.corner(8) else Ui.round() })
			local cell: Cell = { frame = frame, ring = Ui.stroke(C.text, 2.5, 1), color = colorOf(n, r) }
			cell.ring.Parent = frame
			if mode.deck then
				cell.image = Ui.image(Bingo.ICONS[n], 0.82, { Parent = frame })
			else
				cell.label = Ui.label({
					Text = tostring(n), FontFace = F.number, TextSize = math.floor(size * 0.42), TextColor3 = C.dim, Size = UDim2.fromScale(1, 1), Parent = frame,
				})
			end
			cells[n] = cell
		end
	end
end

local function refresh()
	local key = player:GetAttribute("Lobby")
	local folder = key and state:FindFirstChild(key)
	local mode = folder and Bingo.MODES[folder:GetAttribute("Mode") or ""]
	if not mode then
		grid:ClearAllChildren()
		table.clear(cells)
		shownMode = nil
		info.Text = if folder then "Todavía no se ha jugado ninguna partida en este lobby." else "Entra en un lobby para ver sus bolas."
		return
	end
	if mode ~= shownMode then
		shownMode = mode
		build(mode)
	end
	local list, set = {}, {}
	for _, s in string.split(folder:GetAttribute("Drawn") or "", ",") do
		local n = tonumber(s)
		if n then
			table.insert(list, n)
			set[n] = true
		end
	end
	local last = list[#list]
	for n, cell in cells do
		local on = set[n] == true
		cell.frame.BackgroundColor3 = if on then cell.color else C.panelDark
		cell.ring.Transparency = if n == last then 0 else 1
		if cell.label then
			cell.label.TextColor3 = if on then C.ink else C.dim
		elseif cell.image then
			cell.image.ImageTransparency = if on then 0 else 0.8
		end
	end
	if last and last ~= shownLast and cells[last] then
		Ui.pop(cells[last].frame, 0, 0.5) -- la nueva se enciende con un salto pequeño
	end
	shownLast = last
	local name = mode.name .. "  ·  "
	if not last then
		info.Text = name .. "todavía no ha salido ninguna bola"
	else
		local label = if mode.balls == 80 and not mode.deck then last .. " (" .. Bingo.ballLabel(mode, last) .. ")" else Bingo.ballLabel(mode, last)
		info.Text = name .. #list .. " de " .. mode.balls .. "  ·  la última: " .. label
	end
end

-- Mientras está abierto sigue a tu lobby; cerrado no hace nada.
local connections = {}
local function bind()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	local key = player:GetAttribute("Lobby")
	local folder = key and state:FindFirstChild(key)
	if folder then
		for _, attr in { "Mode", "Drawn", "GameId" } do
			table.insert(connections, folder:GetAttributeChangedSignal(attr):Connect(function()
				if gui.Enabled then
					refresh()
				end
			end))
		end
	end
	if gui.Enabled then
		refresh()
	end
end
player:GetAttributeChangedSignal("Lobby"):Connect(bind)
gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if gui.Enabled then
		refresh()
	end
end)
bind()

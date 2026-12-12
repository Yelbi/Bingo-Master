-- Misiones (diseño 2p): la recompensa de cada día seguido y las misiones del día, que dan gemas.
-- El servidor decide qué se puede reclamar (Economy); aquí solo se muestra y se pide.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Ui = require(script.Parent.Ui)
local Audio = require(script.Parent.Audio)
local Looks = require(script.Parent.Looks)
local C, F = Ui.C, Ui.F

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local gui, body = Ui.window("Missions", "MISIONES", 860, 610, "target", C.lime)
local BW, BH = body.Size.X.Offset, body.Size.Y.Offset
local compact = BH < 500
local TILE_H = if compact then 96 else 120
local ROW_H = if compact then 60 else 72

local function today(): number
	return Catalog.day(math.floor(workspace:GetServerTimeNow()))
end

local function header(text: string, y: number)
	Ui.label({ Text = text, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(24, y), Size = UDim2.fromOffset(400, 24), Parent = body })
end
local function note(y: number): TextLabel
	return Ui.label({
		Text = "", FontFace = F.bodyBold, TextSize = 15, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(BW - 24, y + 2), Size = UDim2.fromOffset(420, 22), Parent = body,
	})
end

header("RECOMPENSA DIARIA", 0)
note(0).Text = "Entra cada día seguido: si fallas uno, vuelves al día 1"
local tiles = Ui.new("Frame", { Position = UDim2.fromOffset(24, 30), Size = UDim2.fromOffset(BW - 48, TILE_H), BackgroundTransparency = 1, Parent = body }, {
	Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local listY = 30 + TILE_H + 18
header("MISIONES DE HOY", listY)
local timer = note(listY)
local list = Ui.new("ScrollingFrame", {
	Position = UDim2.fromOffset(16, listY + 30), Size = UDim2.fromOffset(BW - 32, BH - listY - 42), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 6, ScrollBarImageColor3 = C.dim, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = body,
}, {
	Ui.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
})

-- icono + cantidad, centrado
local function reward(parent: Instance, kind: string, amount: number, size: number, order: number)
	local row = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, size + 4), BackgroundTransparency = 1, LayoutOrder = order, Parent = parent }, {
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6),
		}),
	})
	if kind == "coins" then
		Ui.coin(size, { Parent = row })
	else
		Ui.gem(size + 2, { Parent = row })
	end
	Ui.label({ Text = Ui.num(amount), FontFace = F.number, TextSize = math.floor(size * 0.8), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, size), Parent = row })
end

local busy = false
local function claim(remote: RemoteFunction, ...)
	if busy then
		return
	end
	busy = true
	local ok, message = remote:InvokeServer(...)
	busy = false
	if ok then
		Audio.play("win")
	else
		Audio.play("error")
		if message then
			Ui.toast(message, C.sub)
		end
	end
end

local function renderDaily(p)
	tiles:ClearAllChildren()
	Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = tiles })
	local d = p.daily or { day = 0, streak = 0 }
	local t = today()
	local claimed = d.day == t
	local current = if claimed then d.streak elseif d.day == t - 1 then d.streak % #Catalog.DAILY + 1 else 1
	local w = math.floor((BW - 48 - 10 * (#Catalog.DAILY - 1)) / #Catalog.DAILY)
	for i, prize in Catalog.DAILY do
		local ready = i == current and not claimed
		local done = i < current or (i == current and claimed)
		local tile = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(w, TILE_H), Parent = tiles })
		-- el de hoy brilla en lima; el séptimo, el gordo, en oro
		local edge = Ui.tile(tile, if ready then C.lime elseif i == #Catalog.DAILY then C.gold else nil, 12)
		if ready then
			edge.Thickness = 2.5
		end
		Ui.label({ Text = "DÍA " .. i, TextSize = 15, TextColor3 = if ready then C.lime else C.sub, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 18), Parent = tile })
		local prizes = Ui.new("Frame", {
			Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 1, if compact then -60 else -66), BackgroundTransparency = 1, Parent = tile,
		}, { Ui.new("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }) })
		local both = prize.coins and prize.gems
		local size = if both or compact then 20 else 26
		if prize.coins then
			reward(prizes, "coins", prize.coins, size, 1)
		end
		if prize.gems then
			reward(prizes, "gems", Catalog.withVip(prize.gems, Ui.hasPass(p, "vip")), size, 2) -- lo que da de verdad (VIP: +25 %)
		end
		if done then
			tile.BackgroundTransparency = 0.45
		end
		if ready then
			local button = Ui.button({
				Text = "RECLAMAR", TextSize = 15, BackgroundColor3 = C.lime, AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -12, 0, if compact then 26 else 30), Parent = tile,
			}, { Ui.corner(8) })
			button.Activated:Connect(function()
				claim(Remotes.ClaimDaily)
			end)
		else
			Ui.label({
				Text = if i == current then "✓ RECLAMADO" elseif done then "✓ HECHO" else "", FontFace = F.bodyBold, TextSize = 14,
				TextColor3 = if i == current then C.lime else C.dim, AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, 0, 0, 20), Parent = tile,
			})
		end
	end
end

-- Icono de cada tipo de misión (las de un modo concreto, "play:<modo>", van como "play").
local KIND_ICON = { play = "dice", stage = "★", win = "trophy", coins = "coin" }

local function missionRow(index: number, m, def, vip: boolean)
	local done = m.progress >= def.goal
	local row = Ui.new("Frame", { LayoutOrder = index, Size = UDim2.new(1, 0, 0, ROW_H), Parent = list })
	Ui.tile(row, if done and not m.claimed then C.lime else nil, 12)
	local w = BW - 48
	local badgeSize = ROW_H - 24
	local badge = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), Size = UDim2.fromOffset(badgeSize, badgeSize),
		BackgroundColor3 = if done then C.lime else C.cyan, Parent = row,
	}, { Ui.round(), Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 190)) }) })
	local kind = if m.claimed then "✓" else KIND_ICON[string.match(def.event, "^[^:]+") or ""] or "★"
	local center = { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = badge }
	if kind == "coin" then
		Ui.coin(math.floor(badgeSize * 0.56), center)
	else
		Ui.icon(kind, math.floor(badgeSize * 0.62), C.ink, center)
	end
	local x0 = 14 + badgeSize + 14
	Ui.label({
		Text = def.text, FontFace = F.bodyBold, TextSize = if compact then 17 else 20, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(x0, 6), Size = UDim2.fromOffset(w - 360 - x0 + 18, ROW_H - 30), Parent = row,
	})
	local barW = math.min(300, w - 430 - x0 + 18)
	local bar = Ui.new("Frame", { Position = UDim2.fromOffset(x0, ROW_H - 20), Size = UDim2.fromOffset(barW, 10), BackgroundColor3 = C.night, Parent = row }, { Ui.round() })
	Ui.new("Frame", { Size = UDim2.fromScale(math.clamp(m.progress / def.goal, 0, 1), 1), BackgroundColor3 = if done then C.lime else C.cyan, Parent = bar }, {
		Ui.round(), Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 205)) }),
	})
	Ui.label({
		Text = Ui.num(m.progress) .. " / " .. Ui.num(def.goal), FontFace = F.number, TextSize = 14, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(x0 + barW + 12, ROW_H - 26), Size = UDim2.fromOffset(100, 20), Parent = row,
	})
	local prize = Ui.new("Frame", { Position = UDim2.fromOffset(w - 290, 0), Size = UDim2.fromOffset(100, ROW_H), BackgroundTransparency = 1, Parent = row }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6) }),
	})
	Ui.gem(28, { Parent = prize })
	Ui.label({ Text = "+" .. Catalog.withVip(def.gems, vip), FontFace = F.number, TextSize = 20, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 28), Parent = prize })
	local ready = done and not m.claimed
	local button = Ui.button({
		Text = if m.claimed then "RECLAMADA" elseif done then "RECLAMAR" else "EN CURSO", TextSize = 18,
		BackgroundColor3 = if ready then C.lime else C.panelDark, TextColor3 = if ready then C.ink else C.dim, AutoButtonColor = ready,
		Position = UDim2.fromOffset(w - 176, (ROW_H - 44) // 2), Size = UDim2.fromOffset(164, 44), Parent = row,
	}, { Ui.corner(10) })
	if ready then
		button.Activated:Connect(function()
			claim(Remotes.ClaimMission, index)
		end)
	end
end

-- Al final de la lista: las misiones cumplidas de siempre y el próximo título que dan (Catalog, earn = "missions").
local function titleRow(p)
	local done = p.stats and p.stats.missions or 0
	local nextTitle = nil
	for _, item in Catalog.ITEMS do
		if item.earn == "missions" and not (p.owned and p.owned[item.id]) and (not nextTitle or item.goal < nextTitle.goal) then
			nextTitle = item
		end
	end
	local row = Ui.new("Frame", { LayoutOrder = 100, Size = UDim2.new(1, 0, 0, ROW_H), Parent = list })
	Ui.tile(row, nil, 12)
	row.BackgroundTransparency = 0.35
	Ui.label({
		Text = "TÍTULOS POR MISIONES", TextSize = 15, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(18, 6), Size = UDim2.fromOffset(300, 20), Parent = row,
	})
	Ui.label({
		Text = if nextTitle then "Llevas " .. Ui.num(done) .. " de " .. nextTitle.goal .. " misiones cumplidas" else "¡Tienes todos los títulos de misiones!",
		FontFace = F.bodyBold, TextSize = if compact then 16 else 18, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(18, ROW_H - 34), Size = UDim2.fromOffset(BW - 420, 26), Parent = row,
	})
	if nextTitle then
		local slot = Ui.new("Frame", {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0), Size = UDim2.fromOffset(10, 26), AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1, Parent = row,
		})
		local tag = Looks.title(nextTitle, slot, if compact then 22 else 26)
		tag.AnchorPoint, tag.Position = Vector2.zero, UDim2.new()
	end
end

local function render()
	if not gui.Enabled then
		return
	end
	local p = Ui.profile() or {}
	renderDaily(p)
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local missions = p.missions
	if not missions or missions.day ~= today() then
		Ui.label({ Text = "Preparando las misiones de hoy…", FontFace = F.bodyBold, TextSize = 18, TextColor3 = C.sub, Size = UDim2.new(1, 0, 0, 60), Parent = list })
		return
	end
	for i, m in missions.list do
		local def = Catalog.missionById[m.id]
		if def then
			missionRow(i, m, def, Ui.hasPass(p, "vip"))
		end
	end
	if not Ui.hasPass(p, "vip") then
		Ui.label({
			Text = "Con VIP tienes una misión más cada día y +25 % de gemas.", FontFace = F.body, TextSize = 15, TextColor3 = C.dim,
			LayoutOrder = 99, Size = UDim2.new(1, 0, 0, 24), Parent = list,
		})
	end
	titleRow(p)
end

gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if gui.Enabled then
		Audio.play("open")
		render()
	end
end)
Ui.onProfile(render)

-- Cuenta atrás hasta las misiones nuevas (medianoche UTC, igual que el servidor).
local shownDay = today()
task.spawn(function()
	while true do
		if gui.Enabled then
			local left = 86400 - math.floor(workspace:GetServerTimeNow()) % 86400
			timer.Text = string.format("Nuevas en %d:%02d:%02d", left // 3600, left // 60 % 60, left % 60)
			if today() ~= shownDay then
				shownDay = today()
				render()
			end
		end
		task.wait(1)
	end
end)

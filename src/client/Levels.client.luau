-- Ventana NIVELES: tu nivel y su barra, lo que da subir al siguiente y el camino de los premios especiales (uno cada
-- Catalog.LEVEL_EVERY niveles hasta Catalog.LEVEL_TOP, más los títulos de nivel de Catalog.titleByLevel). Se abre tocando el nivel de la barra de arriba (TopBar);
-- tocar un premio abre la tienda en su vista previa. Los premios los da el servidor (Economy): aquí solo se enseñan.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Ui = require(script.Parent.Ui)
local Audio = require(script.Parent.Audio)
local Looks = require(script.Parent.Looks)
local PetLooks = require(script.Parent.PetLooks)
local C, F = Ui.C, Ui.F

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local gui, body = Ui.window("Levels", "NIVELES", 860, 610, "levels", C.lime)
local BW, BH = body.Size.X.Offset, body.Size.Y.Offset
local compact = BH < 500
local TOP_H = if compact then 84 else 100
local ROW_H = if compact then 60 else 70
local HALF = math.floor((BW - 48 - 14) / 2)

-- Arriba a la izquierda: tu nivel y su barra de XP.
local mine = Ui.new("Frame", { Position = UDim2.fromOffset(24, 0), Size = UDim2.fromOffset(HALF, TOP_H), Parent = body })
Ui.tile(mine, C.lime, 14)
local levelLabel = Ui.label({
	TextSize = if compact then 28 else 34, TextColor3 = C.lime, TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(18, 8), Size = UDim2.fromOffset(HALF - 36, 40), Parent = mine,
})
local bar = Ui.new("Frame", { Position = UDim2.fromOffset(18, TOP_H - 28), Size = UDim2.fromOffset(HALF - 196, 12), BackgroundColor3 = C.night, Parent = mine }, { Ui.round() })
local fill = Ui.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.lime, Parent = bar }, { Ui.round() })
local xpLabel = Ui.label({
	FontFace = F.number, TextSize = 15, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(HALF - 166, TOP_H - 36), Size = UDim2.fromOffset(150, 28), Parent = mine,
})

-- Arriba a la derecha: lo que da el nivel siguiente y cuándo llega el próximo premio especial.
local nextTile = Ui.new("Frame", { Position = UDim2.fromOffset(24 + HALF + 14, 0), Size = UDim2.fromOffset(HALF, TOP_H), Parent = body })
Ui.tile(nextTile, nil, 14)
local nextTitle = Ui.label({
	FontFace = F.bodyBold, TextSize = 15, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(18, 8), Size = UDim2.fromOffset(HALF - 36, 20), Parent = nextTile,
})
local prizes = Ui.new("Frame", { Position = UDim2.fromOffset(18, 30), Size = UDim2.fromOffset(HALF - 36, 28), BackgroundTransparency = 1, Parent = nextTile }, {
	Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local nextPrize = Ui.label({
	FontFace = F.bodyBold, TextSize = 14, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	Position = UDim2.fromOffset(18, TOP_H - 26), Size = UDim2.fromOffset(HALF - 36, 18), Parent = nextTile,
})

Ui.label({ Text = "PREMIOS ESPECIALES", TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(24, TOP_H + 14), Size = UDim2.fromOffset(300, 24), Parent = body })
Ui.label({
	Text = "Uno cada " .. Catalog.LEVEL_EVERY .. " niveles · toca uno para verlo", FontFace = F.bodyBold, TextSize = 15, TextColor3 = C.sub,
	TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(BW - 24, TOP_H + 16), Size = UDim2.fromOffset(420, 22), Parent = body,
})
local list = Ui.new("ScrollingFrame", {
	Position = UDim2.fromOffset(16, TOP_H + 46), Size = UDim2.fromOffset(BW - 32, BH - TOP_H - 56), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 6, ScrollBarImageColor3 = C.dim, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = body,
}, {
	Ui.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8) }),
})
local ROW_W = BW - 48
local THUMB_H = ROW_H - 14
local THUMB_W = math.floor(THUMB_H * 1.5)
local X_TEXT = 124 + THUMB_W + 14

local function openInShop(item)
	Audio.play("click")
	local shop = playerGui:FindFirstChild("Shop")
	if shop then
		shop:SetAttribute("Preview", item.id) -- la tienda abre su pestaña y su vista previa (Shop.client)
		Ui.open("Shop")
	end
end

-- Una fila: el nivel, el dibujo (como en la tienda, en pequeño), rango, tipo, nombre y si ya es tuyo.
-- Un título sale con tu cara en lugar del dibujo y el título puesto en lugar del nombre; va justo después del premio de su nivel.
-- state = "done" (ya llegaste), "next" (el siguiente) o "later".
local function prizeRow(item, state: string)
	local rank = Catalog.rarity[item.rarity]
	local rankColor = Color3.fromHex(rank.color)
	local isTitle = item.kind == "title"
	local level = item.level or item.goal
	local row = Ui.new("TextButton", {
		Text = "", AutoButtonColor = false, LayoutOrder = level * 2 + (if isTitle then 1 else 0), Size = UDim2.new(1, 0, 0, ROW_H), Parent = list,
	})
	local edge = Ui.tile(row, if state == "next" then C.gold else rankColor, 12)
	edge.Thickness = if state == "next" then 2.5 else 1.5
	Ui.label({
		Text = "NIVEL " .. level, TextSize = 16, TextColor3 = if state == "later" then C.text else C.ink, BackgroundTransparency = 0,
		BackgroundColor3 = if state == "done" then C.lime elseif state == "next" then C.gold else C.panelDark,
		Position = UDim2.fromOffset(14, (ROW_H - 30) // 2), Size = UDim2.fromOffset(96, 30), Parent = row,
	}, { Ui.round() })
	local holder = Ui.new("Frame", { Position = UDim2.fromOffset(124, 7), Size = UDim2.fromOffset(THUMB_W, THUMB_H), BackgroundTransparency = 1, Parent = row })
	if item.kind == "pet" then
		local view = PetLooks.view(item.id)
		if view then
			view.Parent = holder
		end
	elseif isTitle then
		Ui.new("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(THUMB_H, THUMB_H), BackgroundColor3 = C.panel,
			Image = "rbxthumb://type=AvatarHeadShot&id=" .. Players.LocalPlayer.UserId .. "&w=150&h=150", Parent = holder,
		}, { Ui.round(), Ui.stroke(rankColor, 2, 0.2) })
	else
		local sample = Looks.sample(item, holder)
		Ui.new("UIScale", { Scale = THUMB_H / sample.Size.Y.Offset, Parent = sample })
	end
	local tags = Ui.new("Frame", { Position = UDim2.fromOffset(X_TEXT, 8), Size = UDim2.fromOffset(300, 20), BackgroundTransparency = 1, Parent = row }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	Ui.label({
		Text = rank.name, TextSize = 12, TextColor3 = C.ink, BackgroundTransparency = 0, BackgroundColor3 = rankColor, LayoutOrder = 1,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), Parent = tags,
	}, { Ui.round(), Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }) })
	Ui.label({
		Text = Ui.upper(Catalog.KIND_NAME[item.kind]), FontFace = F.bodyBold, TextSize = 13, TextColor3 = C.sub, LayoutOrder = 2,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), Parent = tags,
	})
	if isTitle then
		local h = if compact then 20 else 24
		local slot = Ui.new("Frame", {
			Position = UDim2.fromOffset(X_TEXT, ROW_H - 8 - h), Size = UDim2.fromOffset(10, h), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Parent = row,
		})
		local tag = Looks.title(item, slot, h)
		tag.AnchorPoint, tag.Position = Vector2.zero, UDim2.new()
	else
		Ui.label({
			Text = item.name, TextSize = if compact then 18 else 21, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(X_TEXT, ROW_H - 36), Size = UDim2.fromOffset(ROW_W - X_TEXT - 200, 28), Parent = row,
		})
	end
	local status = { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Parent = row }
	if state == "later" then
		Ui.icon("lock", 22, C.dim, status)
	else
		status.Text = if state == "done" then "✓ CONSEGUIDO" else "SIGUIENTE"
		status.TextSize, status.TextColor3 = 16, if state == "done" then C.lime else C.gold
		status.TextXAlignment, status.Size = Enum.TextXAlignment.Right, UDim2.fromOffset(170, 30)
		Ui.label(status)
	end
	row.Activated:Connect(function()
		openInShop(item)
	end)
end

-- Después del último premio: gemas extra cada LEVEL_EVERY niveles (con VIP, +25 %).
local function extraRow(vip: boolean)
	local row = Ui.new("Frame", { LayoutOrder = (Catalog.LEVEL_TOP + 1) * 2, Size = UDim2.new(1, 0, 0, ROW_H - 16), Parent = list })
	Ui.tile(row, nil, 12)
	Ui.label({
		Text = "DESDE EL NIVEL " .. (Catalog.LEVEL_TOP + Catalog.LEVEL_EVERY), TextSize = 15, TextColor3 = C.text, BackgroundTransparency = 0, BackgroundColor3 = C.panelDark,
		AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.fromOffset(14, (ROW_H - 16 - 30) // 2), Size = UDim2.fromOffset(0, 30), Parent = row,
	}, { Ui.round(), Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }) })
	local line = Ui.new("Frame", { Position = UDim2.fromOffset(X_TEXT, 0), Size = UDim2.new(1, -X_TEXT, 1, 0), BackgroundTransparency = 1, Parent = row }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	Ui.gem(24, { LayoutOrder = 1, Parent = line })
	Ui.label({
		Text = "+" .. Catalog.withVip(Catalog.LEVEL_EXTRA_GEMS, vip) .. " gemas cada " .. Catalog.LEVEL_EVERY .. " niveles", FontFace = F.bodyBold, TextSize = 18, LayoutOrder = 2,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 28), Parent = line,
	})
end

local listLevel = nil -- nivel (y VIP) con el que se hizo la lista: solo se rehace si cambia

local function clearList()
	listLevel = nil
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function render()
	if not gui.Enabled then
		return
	end
	local p = Ui.profile() or {}
	local level, xp = p.level or 1, p.xp or 0
	local vip = Ui.hasPass(p, "vip")
	local need = Catalog.xpToNext(level)
	levelLabel.Text = "NIVEL " .. level
	fill.Size = UDim2.fromScale(math.clamp(xp / need, 0, 1), 1)
	xpLabel.Text = Ui.num(xp) .. " / " .. Ui.num(need) .. " XP"
	local reward = Catalog.levelReward(level + 1)
	nextTitle.Text = "AL SUBIR AL NIVEL " .. (level + 1)
	for _, child in prizes:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	Ui.coin(24, { LayoutOrder = 1, Parent = prizes })
	Ui.label({ Text = "+" .. Ui.num(reward.coins), FontFace = F.number, TextSize = 20, LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 28), Parent = prizes })
	Ui.gem(26, { LayoutOrder = 3, Parent = prizes })
	Ui.label({ Text = "+" .. Catalog.withVip(reward.gems, vip), FontFace = F.number, TextSize = 20, LayoutOrder = 4, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 28), Parent = prizes })
	-- el próximo nivel con premio especial: un objeto, un título o los dos
	local nextAt = nil
	for l in Catalog.titleByLevel do
		if l > level and (not nextAt or l < nextAt) then
			nextAt = l
		end
	end
	for l = level + 1, math.min(nextAt or math.huge, Catalog.LEVEL_TOP) do
		if Catalog.itemByLevel[l] then
			nextAt = l
			break
		end
	end
	local special, title = nextAt and Catalog.itemByLevel[nextAt], nextAt and Catalog.titleByLevel[nextAt]
	if special then
		nextPrize.Text = "Premio especial en el nivel " .. nextAt .. ": " .. Catalog.KIND_NAME[special.kind] .. " " .. special.name .. (if title then " y un título" else "")
	elseif title then
		nextPrize.Text = "Premio especial en el nivel " .. nextAt .. ": Título " .. title.name
	else
		local extraAt = (math.max(level, Catalog.LEVEL_TOP) // Catalog.LEVEL_EVERY + 1) * Catalog.LEVEL_EVERY
		nextPrize.Text = "Gemas extra en el nivel " .. extraAt .. ": +" .. Catalog.withVip(Catalog.LEVEL_EXTRA_GEMS, vip)
	end
	local key = level .. (if vip then "vip" else "")
	if listLevel == key then
		return
	end
	clearList()
	listLevel = key
	local function state(l)
		return if l <= level then "done" elseif l == nextAt then "next" else "later"
	end
	for l = Catalog.LEVEL_EVERY, Catalog.LEVEL_TOP, Catalog.LEVEL_EVERY do
		local item = Catalog.itemByLevel[l]
		if item then
			prizeRow(item, state(l))
		end
	end
	for l, item in Catalog.titleByLevel do
		prizeRow(item, state(l))
	end
	extraRow(vip)
end

gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if gui.Enabled then
		Audio.play("open")
		list.CanvasPosition = Vector2.zero
		render()
	else
		clearList() -- cerrada no se queda nada animándose
	end
end)
Ui.onProfile(render)

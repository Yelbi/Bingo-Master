-- Ranking semanal: quién ganó más monedas jugando esta semana. Se reinicia cada lunes (UTC).
-- Los datos los publica Ranking.server.luau en el atributo "Ranking" de ReplicatedStorage.
-- Arriba tu puesto; luego un podio con los tres primeros (con su cara) y la lista del resto.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Ui = require(script.Parent.Ui)
local Audio = require(script.Parent.Audio)
local Looks = require(script.Parent.Looks)
local C, F = Ui.C, Ui.F

local player = Players.LocalPlayer
local gui, body = Ui.window("Ranking", "RANKING SEMANAL", 720, 660, "podium", C.cyan)
local BW, BH = body.Size.X.Offset, body.Size.Y.Offset
local compact = BH < 500
local MEDALS = { Color3.fromHex("#FFC53D"), Color3.fromHex("#D7DEF5"), Color3.fromHex("#E39B5B") }

Ui.label({
	Text = "Las monedas que ganas jugando esta semana.", FontFace = F.bodyBold, TextSize = 16, TextColor3 = C.sub,
	TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(24, 0), Size = UDim2.fromOffset(BW - 300, 22), Parent = body,
})
local reset = Ui.label({
	Text = "", FontFace = F.bodyBold, TextSize = 16, TextColor3 = C.lime, TextXAlignment = Enum.TextXAlignment.Right,
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(BW - 24, 0), Size = UDim2.fromOffset(280, 22), Parent = body,
})
local MINE_H = if compact then 46 else 54
local mine = Ui.new("Frame", { Position = UDim2.fromOffset(24, 30), Size = UDim2.fromOffset(BW - 48, MINE_H), Parent = body })
Ui.tile(mine, C.lime, 12)
local mineText = Ui.label({
	Text = "", TextSize = if compact then 19 else 22, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -200, 1, 0), Parent = mine,
})
local mineCoins = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 0), Size = UDim2.fromOffset(180, MINE_H), BackgroundTransparency = 1, Parent = mine }, {
	Ui.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8),
	}),
})
Ui.coin(24, { Parent = mineCoins })
local mineAmount = Ui.label({ Text = "0", FontFace = F.number, TextSize = 22, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, MINE_H), Parent = mineCoins })

-- Podio: 2.º a la izquierda, 1.º en el centro (más alto) y 3.º a la derecha.
local PODIUM_Y = 30 + MINE_H + 12
local PODIUM_H = if compact then 150 else 200
local podium = Ui.new("Frame", { Position = UDim2.fromOffset(24, PODIUM_Y), Size = UDim2.fromOffset(BW - 48, PODIUM_H), BackgroundTransparency = 1, Parent = body })
local SLOTS = { { rank = 2, x = 0.2, h = 0.36 }, { rank = 1, x = 0.5, h = 0.46 }, { rank = 3, x = 0.8, h = 0.28 } }
local spots = {}
for _, slot in SLOTS do
	local medal = MEDALS[slot.rank]
	local col = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(slot.x, 1), Size = UDim2.new(0.29, 0, 1, 0), BackgroundTransparency = 1, Parent = podium,
	})
	local block = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(1, slot.h), Parent = col })
	Ui.surface(block, medal, medal:Lerp(Color3.fromHex("#1B2766"), 0.6), Color3.fromHex("#131B4E"), 12)
	Ui.label({
		Text = tostring(slot.rank), FontFace = F.number, TextSize = if compact then 24 else 32, TextColor3 = medal,
		Position = UDim2.fromOffset(0, 2), Size = UDim2.new(1, 0, 0, if compact then 30 else 40), Parent = block,
	})
	local amount = Ui.new("Frame", { Position = UDim2.new(0, 0, 0, if compact then 30 else 40), Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, Parent = block }, {
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 5),
		}),
	})
	Ui.coin(18, { Parent = amount })
	local amountText = Ui.label({ Text = "", FontFace = F.number, TextSize = 15, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24), Parent = amount })
	local size = (if compact then 48 else 64) + (if slot.rank == 1 then 10 else 0)
	local avatar = Ui.new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1 - slot.h, if compact then -24 else -30), Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = Color3.fromHex("#2E3F96"), Image = "", ScaleType = Enum.ScaleType.Crop, Parent = col,
	}, { Ui.round(), Ui.stroke(medal, 3, 0) })
	local empty = Ui.label({ Text = "?", FontFace = F.number, TextSize = math.floor(size * 0.45), TextColor3 = C.dim, Size = UDim2.fromScale(1, 1), Parent = avatar })
	if slot.rank == 1 then
		local s = if compact then 36 else 44
		Ui.image(Ui.CROWN, 1, {
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, 16), Size = UDim2.fromOffset(s, s), Rotation = -12, ZIndex = 2, Parent = avatar,
		})
	end
	local name = Ui.label({
		Text = "", FontFace = F.bodyBold, TextSize = if compact then 14 else 16, TextTruncate = Enum.TextTruncate.AtEnd,
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1 - slot.h, -4), Size = UDim2.new(1, 0, 0, 20), Parent = col,
	})
	-- el título, como una cinta sobre el borde de abajo de la cara (sin pisar el nombre, que en el móvil va pegado a la cara)
	local ribbon = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if compact then 0 else 6), Size = UDim2.fromOffset(10, 22), AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1, ZIndex = 3, Parent = avatar,
	})
	spots[slot.rank] = { avatar = avatar, empty = empty, name = name, amount = amountText, coin = amount, ribbon = ribbon, userId = nil }
end

local LIST_Y = PODIUM_Y + PODIUM_H + 12
local list = Ui.new("ScrollingFrame", {
	Position = UDim2.fromOffset(16, LIST_Y), Size = UDim2.fromOffset(BW - 32, BH - LIST_Y - 34), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 6, ScrollBarImageColor3 = C.dim, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = body,
}, {
	Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 2) }),
})
local footer = Ui.label({
	Text = "", FontFace = F.body, TextSize = 14, TextColor3 = C.dim, Position = UDim2.fromOffset(24, BH - 28), Size = UDim2.fromOffset(BW - 48, 22), Parent = body,
})

local function data()
	local ok, d = pcall(HttpService.JSONDecode, HttpService, ReplicatedStorage:GetAttribute("Ranking") or "")
	return if ok and typeof(d) == "table" then d else nil
end

-- Caras de los jugadores (Roblox las sirve aparte; se piden una vez por jugador).
local faces: { [number]: string } = {}
local function face(userId: number, image: ImageLabel, empty: TextLabel)
	if faces[userId] then
		image.Image, empty.Visible = faces[userId], false
		return
	end
	task.spawn(function()
		local ok, content = pcall(Players.GetUserThumbnailAsync, Players, userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
		if ok and content then
			faces[userId] = content
			if image:GetAttribute("UserId") == userId then
				image.Image, empty.Visible = content, false
			end
		end
	end)
end

local function row(rank: number, entry, me: boolean, amount: number)
	local r = Ui.new("Frame", { LayoutOrder = rank, Size = UDim2.new(1, 0, 0, 44), Parent = list })
	Ui.tile(r, if me then C.lime else nil, 10)
	if not me then
		r.BackgroundTransparency = 0.25
	end
	Ui.label({
		Text = "#" .. rank, FontFace = F.number, TextSize = 17, TextColor3 = C.sub,
		Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(54, 32), Parent = r,
	})
	-- el nombre y, a su lado, el título que lleva (en la fila no cabe debajo a un tamaño que se lea en el móvil)
	local title = Catalog.itemById[entry.title or ""]
	local line = Ui.new("Frame", { Position = UDim2.fromOffset(76, 0), Size = UDim2.new(1, -260, 1, 0), BackgroundTransparency = 1, Parent = r }, {
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	Ui.label({
		Text = entry.name, AutoLocalize = false, FontFace = F.bodyBold, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 44), LayoutOrder = 1, Parent = line,
	}, { Ui.new("UISizeConstraint", { MaxSize = Vector2.new(if title then 240 else math.huge, 44) }) })
	if title then
		local slot = Ui.new("Frame", { Size = UDim2.fromOffset(10, 22), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, LayoutOrder = 2, Parent = line })
		local tag = Looks.title(title, slot, 22)
		tag.AnchorPoint, tag.Position = Vector2.zero, UDim2.new()
	end
	local coins = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.fromOffset(170, 44), BackgroundTransparency = 1, Parent = r }, {
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6),
		}),
	})
	Ui.coin(20, { Parent = coins })
	Ui.label({ Text = Ui.num(amount), FontFace = F.number, TextSize = 18, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 44), Parent = coins })
end

local function render()
	if not gui.Enabled then
		return
	end
	local week = Catalog.week(math.floor(workspace:GetServerTimeNow()))
	local p = Ui.profile()
	local myCoins = if p and p.week and p.week.id == week then p.week.coins else 0
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local d = data()
	local top = if d and d.week == week then d.top else {}
	local myRank = nil
	for i, entry in top do
		if entry.id == player.UserId then
			-- la lista llega cada minuto: tu fila y la de arriba, con el mismo valor y al momento
			myRank, myCoins = i, math.max(entry.coins, myCoins)
		end
	end
	for rank, spot in spots do
		local entry = top[rank]
		local me = entry ~= nil and entry.id == player.UserId
		spot.name.Text = if entry then entry.name else "Libre"
		spot.name.AutoLocalize = entry == nil -- los nombres no se traducen
		spot.name.TextColor3 = if me then C.lime elseif entry then C.text else C.dim
		spot.coin.Visible = entry ~= nil
		spot.amount.Text = if entry then Ui.num(if me then myCoins else entry.coins) else ""
		spot.avatar:SetAttribute("UserId", if entry then entry.id else nil)
		spot.ribbon:ClearAllChildren()
		local title = entry and Catalog.itemById[entry.title or ""]
		if title then
			local tag = Looks.title(title, spot.ribbon, if compact then 20 else 22)
			tag.AnchorPoint, tag.Position = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0)
		end
		if entry then
			face(entry.id, spot.avatar, spot.empty)
		else
			spot.avatar.Image, spot.empty.Visible = "", true
		end
	end
	for i = 4, #top do
		local entry = top[i]
		local me = entry.id == player.UserId
		row(i, entry, me, if me then myCoins else entry.coins)
	end
	if #top == 0 then
		Ui.label({
			Text = "Todavía nadie ha ganado monedas esta semana. ¡Juega una partida y sube al podio!", FontFace = F.bodyBold,
			TextSize = 17, TextColor3 = C.sub, TextWrapped = true, Size = UDim2.new(1, 0, 0, 60), Parent = list,
		})
	elseif #top <= 3 then
		Ui.label({
			Text = "Aún quedan sitios en el top 25: cada partida suma.", FontFace = F.bodyBold,
			TextSize = 16, TextColor3 = C.dim, Size = UDim2.new(1, 0, 0, 40), Parent = list,
		})
	end
	mineText.Text = if myRank then "TU PUESTO: #" .. myRank
		elseif myCoins == 0 then "TÚ: juega para entrar"
		elseif #top >= 25 then "TÚ: fuera del top 25"
		else "TÚ: apareces en la próxima actualización"
	mineAmount.Text = Ui.num(myCoins)
	footer.Text = if d and not d.live then "Ranking de este servidor: el global no está disponible ahora." else "Se actualiza cada minuto."
end

gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if gui.Enabled then
		Audio.play("open")
		render()
		for rank, spot in spots do
			Ui.pop(spot.avatar, 0.1 + (3 - rank) * 0.06, 0.4)
		end
	end
end)
ReplicatedStorage:GetAttributeChangedSignal("Ranking"):Connect(render)
Ui.onProfile(render)

-- Cuenta atrás hasta el lunes a las 00:00 UTC (las semanas de Catalog.week empiezan el lunes).
task.spawn(function()
	while true do
		if gui.Enabled then
			local now = math.floor(workspace:GetServerTimeNow())
			local left = ((Catalog.week(now) + 1) * 7 - 3) * 86400 - now
			reset.Text = string.format("Se reinicia en %d d %d:%02d", left // 86400, left // 3600 % 24, left // 60 % 60)
		end
		task.wait(1)
	end
end)

-- Quién canta cada etapa (Remotes.Winner): un aviso arriba con su avatar, su nombre y lo que cantó, y al lado
-- cinco dibujos para reaccionar (Remotes.React). Si cantan varios con la misma bola, salen juntos.
-- Las reacciones de todo el lobby suben flotando por la derecha con el nombre de quien las manda: también las
-- ve quien ganó, por encima de su celebración (que ya le dice que ganó: a él no le sale el aviso).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bingo = require(ReplicatedStorage.Shared.Bingo)
local Ui = require(script.Parent.Ui)
local Audio = require(script.Parent.Audio)
local C, F = Ui.C, Ui.F

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local compact = Ui.compact
local SHOW = 7 -- s que se queda el aviso tras el último ganador
local AV = if compact then 48 else 60 -- avatar
local RB = if compact then 40 else 46 -- botón de reacción
local BW, BH = if compact then 540 else 640, if compact then 70 else 86
local TOP = if compact then 54 else 64 -- sobre la tira de etapas, como los avisos: los cartones quedan a la vista

local gui, root = Ui.screen("Ganadores", playerGui)
gui.DisplayOrder = 45 -- encima de la celebración (40), debajo de los avisos (60)

local function headshot(userId: number): string
	return "rbxthumb://type=AvatarHeadShot&id=" .. userId .. "&w=150&h=150"
end

-- El aviso
local banner = Ui.new("CanvasGroup", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(Ui.W / 2, TOP), Size = UDim2.fromOffset(BW, BH),
	BackgroundTransparency = 1, Visible = false, Parent = root,
})
local card = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), Parent = banner })
Ui.surface(card, C.gold, Color3.fromHex("#22307A"), C.night, 18)
local faces = Ui.new("Frame", { Position = UDim2.fromOffset(12, (BH - AV) / 2), Size = UDim2.fromOffset(AV * 2, AV), BackgroundTransparency = 1, Parent = card })
local who = Ui.label({
	Text = "", TextSize = if compact then 22 else 28, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	Position = UDim2.fromOffset(0, if compact then 8 else 12), Size = UDim2.fromOffset(10, if compact then 28 else 34), Parent = card,
})
local what = Ui.label({
	Text = "", FontFace = F.bodyBold, TextSize = if compact then 15 else 18, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(0, if compact then 36 else 46), Size = UDim2.fromOffset(10, 24), Parent = card,
})
local row = Ui.new("Frame", {
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(#Bingo.REACTIONS * (RB + 6) - 6, RB),
	BackgroundTransparency = 1, Parent = card,
}, {
	Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local lastSent = 0
for k, reaction in Bingo.REACTIONS do
	local button = Ui.button({ Text = "", LayoutOrder = k, BackgroundColor3 = C.cell, Size = UDim2.fromOffset(RB, RB), Parent = row }, {
		Ui.round(), Ui.stroke(C.gold, 2, 0.3),
	})
	Ui.image(Bingo.ICONS[reaction.icon], 0.78, { Parent = button })
	button.Activated:Connect(function()
		if os.clock() - lastSent < 1 then
			return -- el servidor tampoco deja más de una por segundo
		end
		lastSent = os.clock()
		Ui.pop(button, 0, 0.7)
		Remotes.React:FireServer(k)
	end)
end

local current = nil -- { game, stage, names = {}, ids = {} }
local token = 0
local function hide()
	token += 1
	local mine = token
	Ui.tween(banner, { GroupTransparency = 1, Position = UDim2.fromOffset(Ui.W / 2, TOP - 16) }, 0.3)
	task.delay(0.32, function()
		if token == mine then
			banner.Visible = false
			current = nil
		end
	end)
end

local function render()
	faces:ClearAllChildren()
	local shown = math.min(#current.ids, 3)
	for k = 1, shown do -- hasta tres avatares, montados un poco uno sobre otro
		Ui.new("ImageLabel", {
			Image = headshot(current.ids[k]), BackgroundColor3 = C.panel, Position = UDim2.fromOffset((k - 1) * AV * 0.62, 0),
			Size = UDim2.fromOffset(AV, AV), ZIndex = 4 - k, Parent = faces,
		}, { Ui.round(), Ui.stroke(C.gold, 2.5, 0) })
	end
	local x = 12 + AV + (shown - 1) * AV * 0.62 + 12
	local textW = BW - x - row.Size.X.Offset - 24
	who.Position = UDim2.fromOffset(x, who.Position.Y.Offset)
	what.Position = UDim2.fromOffset(x, what.Position.Y.Offset)
	who.Size = UDim2.fromOffset(textW, who.Size.Y.Offset)
	what.Size = UDim2.fromOffset(textW, what.Size.Y.Offset)
	local names = current.names
	who.Text = if #names == 1 then names[1]
		elseif #names == 2 then names[1] .. " y " .. names[2]
		else names[1] .. ", " .. names[2] .. " y " .. (#names - 2) .. " más"
	what.Text = (if #names == 1 then "cantó " else "cantaron ") .. current.call .. "  ·  " .. current.stageName
end

Remotes.Winner.OnClientEvent:Connect(function(news)
	if typeof(news) ~= "table" or news.userId == player.UserId then
		return -- lo tuyo ya lo celebra Remotes.Celebrate
	end
	local same = current ~= nil and current.game == news.game and current.stage == news.stage
	if not same then
		current = { game = news.game, stage = news.stage, call = news.call or "", stageName = news.stageName or "", names = {}, ids = {} }
	end
	if table.find(current.ids, news.userId) then
		return
	end
	table.insert(current.ids, news.userId)
	table.insert(current.names, news.name or "")
	render()
	token += 1
	local mine = token
	if not banner.Visible or not same then
		banner.Visible = true
		banner.GroupTransparency = 1
		banner.Position = UDim2.fromOffset(Ui.W / 2, TOP - 16)
		Ui.tween(banner, { GroupTransparency = 0, Position = UDim2.fromOffset(Ui.W / 2, TOP) }, 0.35, Enum.EasingStyle.Back)
		Audio.play("notify")
	else
		Ui.pop(faces, 0, 0.85)
	end
	task.delay(SHOW, function()
		if token == mine then
			hide()
		end
	end)
end)

-- Reacciones flotando: suben por la derecha meciéndose y se apagan arriba.
local floating = {}
Remotes.React.OnClientEvent:Connect(function(info)
	local reaction = typeof(info) == "table" and Bingo.REACTIONS[info.kind]
	if not reaction then
		return
	end
	if #floating >= 24 then
		local old = table.remove(floating, 1)
		old:Destroy()
	end
	local size = if compact then 40 else 52
	local x = Ui.W - math.random(70, 230)
	local holder = Ui.new("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(x, Ui.H - 30), Size = UDim2.fromOffset(150, size + 22),
		BackgroundTransparency = 1, Parent = root,
	})
	table.insert(floating, holder)
	local bubble = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(size, size), BackgroundColor3 = C.cell, Parent = holder,
	}, { Ui.round(), Ui.stroke(C.gold, 2, 0.3) })
	Ui.image(Bingo.ICONS[reaction.icon], 0.8, { Parent = bubble })
	Ui.label({
		Text = if info.userId == player.UserId then "Tú" else tostring(info.name or ""), FontFace = F.bodyBold, TextSize = 14, TextColor3 = C.text,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(0, size + 2), Size = UDim2.new(1, 0, 0, 18), Parent = holder,
	}, { Ui.new("UIStroke", { Color = C.night, Thickness = 1.5, Transparency = 0.3 }) })
	Ui.pop(bubble, 0, 0.4)
	local rise = math.random(240, 320)
	local sway = math.random(18, 34) * (if math.random() < 0.5 then -1 else 1)
	Ui.tween(holder, { Position = UDim2.fromOffset(x + sway, Ui.H - 30 - rise) }, 2.6, Enum.EasingStyle.Sine)
	task.delay(1.8, function()
		Ui.tween(holder, { GroupTransparency = 1 }, 0.8)
	end)
	task.delay(2.65, function()
		local i = table.find(floating, holder)
		if i then
			table.remove(floating, i)
		end
		holder:Destroy()
	end)
end)

-- Al cambiar de lobby, el aviso del anterior ya no pinta nada.
player:GetAttributeChangedSignal("Lobby"):Connect(function()
	if banner.Visible then
		hide()
	end
end)

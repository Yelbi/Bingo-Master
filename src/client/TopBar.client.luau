-- Barra de arriba a la derecha (diseño 2d): monedas, gemas, nivel con su barra de XP (tocarlo abre NIVELES),
-- «Monedas x2» si está activo (tocarlo abre POTENCIADORES) y VIP. También muestra los avisos que manda el servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Ui = require(script.Parent.Ui)
local Audio = require(script.Parent.Audio)
local C, F = Ui.C, Ui.F

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

-- La mochila de Roblox aquí no se usa. La lista de jugadores (con «Bingos» y las pestañas de amigos y global, ver
-- Ranking.server) solo sale con esta barra y sin el menú ni ventanas abiertas: taparía los cartones o la ×.
for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack } do
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, false)
end

local gui, root = Ui.screen("TopBar", playerGui)
gui.DisplayOrder = 15

local row = Ui.new("Frame", {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(Ui.W - 16, 12), Size = UDim2.fromOffset(640, 42),
	BackgroundTransparency = 1, Parent = root,
}, {
	Ui.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

local function pill(order: number, class: string?): GuiObject
	return Ui.new(class or "Frame", {
		LayoutOrder = order, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 40),
		BackgroundColor3 = C.panel, BackgroundTransparency = 0.05, Parent = row,
	}, {
		Ui.corner(20), Ui.stroke(C.cyan, 1, 0.75),
		Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(140, 140, 165)) }),
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 14) }),
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
end

local function amount(parent: Instance): TextLabel
	return Ui.label({
		Text = "0", FontFace = F.number, TextSize = 20, AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 40), LayoutOrder = 2, Parent = parent,
	})
end

local vipPill = pill(1)
vipPill.BackgroundColor3 = C.gold
vipPill.BackgroundTransparency = 0
Ui.label({ Text = "VIP", TextSize = 20, TextColor3 = C.ink, Size = UDim2.fromOffset(34, 40), Parent = vipPill })
local boostPill = pill(2, "TextButton") :: TextButton
boostPill.Text, boostPill.AutoButtonColor = "", false
boostPill.Activated:Connect(function()
	Audio.play("click")
	Ui.open("Boosts")
end)
Ui.label({ Text = "x2", TextSize = 22, TextColor3 = C.gold, Size = UDim2.fromOffset(24, 40), LayoutOrder = 1, Parent = boostPill })
local boostTime = amount(boostPill)
boostTime.TextColor3 = C.gold
local coinPill = pill(3)
Ui.coin(26, { LayoutOrder = 1, Parent = coinPill })
local coins = amount(coinPill)
local gemPill = pill(4)
Ui.gem(26, { LayoutOrder = 1, Parent = gemPill })
local gems = amount(gemPill)
local levelPill = pill(5, "TextButton") :: TextButton
levelPill.Text, levelPill.AutoButtonColor = "", false
levelPill.Activated:Connect(function()
	Audio.play("click")
	Ui.open("Levels")
end)
local level = Ui.label({ Text = "NV 1", TextSize = 20, TextColor3 = C.lime, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 40), LayoutOrder = 1, Parent = levelPill })
local bar = Ui.new("Frame", { Size = UDim2.fromOffset(84, 8), BackgroundColor3 = C.panel, LayoutOrder = 2, Parent = levelPill }, { Ui.round() })
local fill = Ui.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.lime, Parent = bar }, { Ui.round() })
local unsaved = Ui.label({
	Text = "Progreso sin guardar", FontFace = F.bodyBold, TextSize = 13, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right,
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(Ui.W - 24, 56), Size = UDim2.fromOffset(300, 16), Visible = false, Parent = root,
})

-- «+25» que sube desde la cifra cuando ganas algo
local function float(parentPill: Frame, delta: number)
	local p = parentPill.AbsolutePosition - root.AbsolutePosition
	local scale = root:FindFirstChildOfClass("UIScale").Scale
	local label = Ui.label({
		Text = "+" .. Ui.num(delta), FontFace = F.number, TextSize = 20, TextColor3 = C.lime,
		Position = UDim2.fromOffset(p.X / scale + 10, 54), Size = UDim2.fromOffset(100, 24), Parent = root,
	})
	Ui.tween(label, { Position = label.Position + UDim2.fromOffset(0, 26), TextTransparency = 1 }, 1.2)
	task.delay(1.3, function()
		label:Destroy()
	end)
end

local last = nil
-- Una cifra que cambia: sube contando y su píldora da un saltito si ganas.
local function show(label: TextLabel, pillFrame: Frame, old: number?, new: number)
	if old and new ~= old then
		if new > old then
			float(pillFrame, new - old)
			Ui.pop(pillFrame, 0, 1.15)
		end
		Ui.count(label, old, new, 0.8)
	else
		label.Text = Ui.num(new)
	end
end

Ui.onProfile(function(p)
	show(coins, coinPill, last and last.coins, p.coins)
	show(gems, gemPill, last and last.gems, p.gems)
	if last and p.level > last.level then
		-- lo que pagó el servidor por cada nivel subido (Economy.reward → Catalog.levelReward), sumado
		local won = { coins = 0, gems = 0 }
		for l = last.level + 1, p.level do
			local r = Catalog.levelReward(l)
			won.coins += r.coins
			won.gems += Catalog.withVip(r.gems, Ui.hasPass(p, "vip"))
		end
		Ui.toast("¡Nivel " .. p.level .. "! +" .. Ui.num(won.coins) .. " monedas · +" .. won.gems .. " gemas", C.lime)
		for l = last.level + 1, p.level do
			local item = Catalog.itemByLevel[l]
			if item then
				Ui.toast("¡Premio de nivel: " .. Catalog.KIND_NAME[item.kind] .. " " .. item.name .. "! Ya está en la tienda.", C.gold)
			end
			local title = Catalog.titleByLevel[l]
			if title and p.owned and p.owned[title.id] and not (last.owned and last.owned[title.id]) then
				Ui.toast("¡Título nuevo: «" .. title.name .. "»! Póntelo en la TIENDA", C.gold)
			end
		end
		Audio.play("win")
		Ui.pop(levelPill, 0, 1.3)
	end
	local sameLevel = last and p.level == last.level
	last = p
	level.Text = "NV " .. p.level
	local xpFill = UDim2.fromScale(math.clamp(p.xp / Catalog.xpToNext(p.level), 0, 1), 1)
	if sameLevel then
		Ui.tween(fill, { Size = xpFill }, 0.6, Enum.EasingStyle.Quint)
	else
		fill.Size = xpFill
	end
	vipPill.Visible = Ui.hasPass(p, "vip")
	unsaved.Visible = p.readonly == true
end)

task.spawn(function()
	while true do
		local left = Ui.boostLeft()
		boostPill.Visible = left > 0
		boostTime.Text = Ui.time(left)
		-- fuera de las partidas el x2 se queda quieto: su tiempo, más apagado
		boostTime.TextColor3 = if player:GetAttribute("Playing") ~= nil then C.gold else C.sub
		task.wait(1)
	end
end)

-- Con los cartones abiertos la barra se esconde: los cartones llegan hasta arriba.
task.spawn(function()
	local hud = playerGui:WaitForChild("Hud")
	local function refresh()
		gui.Enabled = not (hud.Enabled and hud:GetAttribute("Expanded") == true)
		local covered = false
		for _, g in playerGui:GetChildren() do
			covered = covered or (g:IsA("ScreenGui") and g.Enabled and (g.Name == "Menu" or g:GetAttribute("Window") == true))
		end
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, gui.Enabled and not covered)
	end
	hud:GetAttributeChangedSignal("Expanded"):Connect(refresh)
	local function watch(g: Instance)
		if g:IsA("ScreenGui") and g ~= gui then -- el menú y las ventanas (atributo Window, que llega después)
			g:GetPropertyChangedSignal("Enabled"):Connect(refresh)
		end
	end
	playerGui.ChildAdded:Connect(watch)
	for _, g in playerGui:GetChildren() do
		watch(g)
	end
	refresh()
end)

Remotes.Notify.OnClientEvent:Connect(function(text: string)
	Ui.toast(text, C.lime)
	Audio.play("notify")
end)

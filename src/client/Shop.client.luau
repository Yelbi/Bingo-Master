-- Tienda (diseño 2o): marcadores y cartones con monedas o gemas; potenciadores, pases y lo más
-- exclusivo con Robux. Lo que se puede comprar lo decide el servidor (Economy).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Ui = require(script.Parent.Ui)
local Audio = require(script.Parent.Audio)
local Looks = require(script.Parent.Looks)
local C, F = Ui.C, Ui.F

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ROBUX = Color3.fromHex("#3DDC84")

local gui, body = Ui.window("Shop", "TIENDA", 940, 590, "cart", C.gold)
local BW, BH = body.Size.X.Offset, body.Size.Y.Offset

local TABS = {
	{ key = "dauber", name = "MARCADORES" }, { key = "card", name = "CARTONES" },
	{ key = "boost", name = "POTENCIADORES" }, { key = "vip", name = "VIP" },
}
local tab = "dauber"
local tabButtons = {}
local tabW = math.min(170, (BW - 48 - 30) / #TABS)
-- pestañas en una pista oscura: la elegida se ilumina
local track = Ui.new("Frame", {
	Position = UDim2.fromOffset(22, 0), Size = UDim2.fromOffset(#TABS * (tabW + 6) + 6, 46), BackgroundColor3 = C.night, BackgroundTransparency = 0.3, Parent = body,
}, { Ui.round(), Ui.stroke(Color3.new(1, 1, 1), 1, 0.88) })
for i, t in TABS do
	local b = Ui.button({ Text = t.name, TextSize = 17, Position = UDim2.fromOffset(6 + (i - 1) * (tabW + 6), 5), Size = UDim2.fromOffset(tabW, 36), Parent = track }, { Ui.round() })
	tabButtons[t.key] = b
end
local list = Ui.new("ScrollingFrame", {
	Position = UDim2.fromOffset(16, 56), Size = UDim2.fromOffset(BW - 32, BH - 66), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 6, ScrollBarImageColor3 = C.dim, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = body,
})
local grid = Ui.new("UIGridLayout", { CellPadding = UDim2.fromOffset(14, 14), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8), Parent = list })

local function buyRobux(kind: string, key: string)
	local def = if kind == "pass" then Catalog.PASSES[key] else Catalog.PRODUCTS[key]
	Audio.play("click")
	if def.id ~= 0 then
		if kind == "pass" then
			MarketplaceService:PromptGamePassPurchase(player, def.id)
		else
			MarketplaceService:PromptProductPurchase(player, def.id)
		end
	elseif RunService:IsStudio() then
		Remotes.SimulatePurchase:InvokeServer(kind, key) -- prueba sin Robux mientras no existe el producto
	else
		Ui.toast("Muy pronto en la tienda", C.sub)
	end
end

-- Botón con precio: icono (moneda/gema) + cifra, o un texto.
local function priceButton(parent: Instance, x: number, y: number, w: number, text: string, color: Color3, icon: string?, enabled: boolean?): TextButton
	local b = Ui.button({
		Text = if icon then "" else text, TextSize = 19, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 44),
		BackgroundColor3 = color, TextColor3 = if enabled == false then C.sub else C.ink, AutoButtonColor = enabled ~= false, Parent = parent,
	}, { Ui.corner(10) })
	if icon then
		local holder = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = b }, {
			Ui.new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8),
			}),
		})
		if icon == "coin" then
			Ui.coin(22, { Parent = holder })
		else
			Ui.gem(24, { Parent = holder })
		end
		Ui.label({ Text = text, FontFace = F.number, TextSize = 19, TextColor3 = if enabled == false then C.sub else C.ink, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 44), Parent = holder })
	end
	return b
end

local render

local function itemCard(item, order: number, p)
	local accent = Color3.fromHex(if item.kind == "dauber" then item.color else item.cell)
	local card = Ui.new("Frame", { LayoutOrder = order, Parent = list })
	Ui.tile(card, accent)
	-- foco suave detrás del artículo
	Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(100, 68), Size = UDim2.fromOffset(150, 150),
		BackgroundColor3 = accent, BackgroundTransparency = 0.88, BorderSizePixel = 0, Parent = card,
	}, { Ui.round() })
	local preview = Ui.new("Frame", { Position = UDim2.fromOffset(20, 12), Size = UDim2.fromOffset(160, 112), BackgroundTransparency = 1, Parent = card })
	if item.kind == "dauber" then
		local cell = Ui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(100, 100), BackgroundColor3 = C.cell, Parent = preview,
		}, { Ui.corner(14) })
		Looks.stamp(item, cell)
		Ui.label({ Text = "27", FontFace = F.number, TextSize = 40, TextColor3 = Looks.markText(item, C.ink), Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = cell })
	else
		local panel, cellColor, ink = Color3.fromHex(item.panel), Color3.fromHex(item.cell), Color3.fromHex(item.ink)
		local mini = Ui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(152, 104), Parent = preview,
		}, { Ui.corner(12) })
		Looks.dressCard(mini, { panel = panel, fx = item.fx }, cellColor, 12) -- igual que en la partida (el Diamante, con su brillo y su gema)
		local numbers = { 7, 23, 41, 12, 58, 69 }
		for k = 0, 5 do
			Ui.label({
				Text = tostring(numbers[k + 1]), FontFace = F.number, TextSize = 17, TextColor3 = ink, BackgroundTransparency = 0, BackgroundColor3 = cellColor, ZIndex = 2,
				Position = UDim2.fromOffset(9 + (k % 3) * 46, 9 + (k // 3) * 46), Size = UDim2.fromOffset(42, 42), Parent = mini,
			}, { Ui.corner(8) })
		end
	end
	local owned = (p.owned and p.owned[item.id]) or item.free or (item.vip and Ui.hasPass(p, "vip"))
	Ui.label({ Text = item.name, TextSize = 21, Position = UDim2.fromOffset(10, if item.event and not owned then 124 else 130), Size = UDim2.fromOffset(180, 28), Parent = card })
	if item.new and not owned then
		Ui.label({
			Text = "NUEVO", TextSize = 13, TextColor3 = C.ink, BackgroundTransparency = 0, BackgroundColor3 = C.magenta,
			Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(62, 22), ZIndex = 3, Parent = card,
		}, { Ui.round() })
	end
	local equipped = p.equipped and p.equipped[item.kind] == item.id
	local button
	if item.event and not owned then -- de un evento: se gana jugando (Economy.gamePlayed), aquí solo se ve cuánto falta
		local year = Catalog.christmasYear()
		local games = if p.xmas and p.xmas.year == year then p.xmas.games or 0 else 0
		Ui.label({
			Text = "Juega " .. Catalog.XMAS_GAMES .. " partidas en Navidad", FontFace = F.bodyBold, TextSize = 13, TextColor3 = C.sub,
			Position = UDim2.fromOffset(10, 150), Size = UDim2.fromOffset(180, 16), Parent = card,
		})
		button = priceButton(card, 12, 170, 176, math.min(games, Catalog.XMAS_GAMES) .. " / " .. Catalog.XMAS_GAMES, C.panelDark, nil, false)
	elseif equipped then
		button = priceButton(card, 12, 170, 176, "EN USO", C.panelDark, nil, false)
	elseif owned then
		button = priceButton(card, 12, 170, 176, "USAR", C.cyan)
	elseif item.coins then
		button = priceButton(card, 12, 170, 176, Ui.num(item.coins), if (p.coins or 0) >= item.coins then C.lime else C.panelDark, "coin", (p.coins or 0) >= item.coins)
	elseif item.gems then
		button = priceButton(card, 12, 170, 176, Ui.num(item.gems), if (p.gems or 0) >= item.gems then C.lime else C.panelDark, "gem", (p.gems or 0) >= item.gems)
	elseif item.vip then
		button = priceButton(card, 12, 170, 176, "SOLO VIP", C.gold)
	else
		button = priceButton(card, 12, 170, 176, "R$ " .. Catalog.PRODUCTS[item.robux].robux, ROBUX)
	end
	button.Activated:Connect(function()
		if equipped or (item.event and not owned) then
			return
		elseif owned then
			Audio.play("click")
			Remotes.Equip:InvokeServer(item.id)
		elseif item.coins or item.gems then
			local ok, message = Remotes.Buy:InvokeServer(item.id)
			if ok then
				Audio.play("win")
				Ui.toast("¡Comprado y puesto: " .. item.name .. "!", C.lime)
			else
				Audio.play("error")
				Ui.toast(message or "No se pudo comprar", C.sub)
			end
		elseif item.vip then
			tab = "vip"
			render()
		else
			buyRobux("product", item.robux)
		end
	end)
end

local BOOSTS = {
	{ kind = "product", key = "coins2x", icon = "x2", color = C.gold },
	{ kind = "product", key = "wild3", icon = "card", color = C.gold },
}

-- tarjetas anchas, dos por fila
local BOOST_W, BOOST_H = math.floor((BW - 32 - 16 - 14) / 2), 206

local function boostCard(b, order: number, p)
	local def = if b.kind == "pass" then Catalog.PASSES[b.key] else Catalog.PRODUCTS[b.key]
	local card = Ui.new("Frame", { LayoutOrder = order, Parent = list })
	Ui.tile(card, b.color)
	local badge = Ui.new("Frame", { Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(60, 60), BackgroundColor3 = b.color, Parent = card }, {
		Ui.round(), Ui.stroke(Color3.new(1, 1, 1), 2, 0.6),
		Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(175, 175, 195)) }),
	})
	Ui.icon(b.icon, 36, C.ink, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = badge })
	Ui.label({ Text = Ui.upper(def.name), TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(92, 8), Size = UDim2.fromOffset(BOOST_W - 110, 56), Parent = card })
	Ui.label({
		Text = def.text, FontFace = F.body, TextSize = 16, TextColor3 = C.sub, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(16, 68), Size = UDim2.fromOffset(BOOST_W - 32, 48), Parent = card,
	})
	local status = ""
	if b.key == "wild3" then
		status = "Tienes " .. (p.wild or 0) .. (if p.wild == 1 then " comodín" else " comodines")
	elseif b.key == "coins2x" and (p.boost or 0) > 0 then
		status = "Activo: quedan " .. Ui.time(p.boost)
	elseif b.kind == "pass" and b.key ~= "vip" and Ui.hasPass(p, b.key) then
		status = "¡Ya lo tienes!"
	end
	Ui.label({ Text = status, FontFace = F.bodyBold, TextSize = 15, TextColor3 = C.lime, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 120), Size = UDim2.fromOffset(BOOST_W - 32, 20), Parent = card })
	local owned = b.kind == "pass" and Ui.hasPass(p, b.key)
	local button = priceButton(card, 14, BOOST_H - 58, BOOST_W - 28, if owned then "COMPRADO" else "R$ " .. def.robux, if owned then C.panelDark else ROBUX, nil, not owned)
	button.Activated:Connect(function()
		if not owned then
			buyRobux(b.kind, b.key)
		end
	end)
end

local function vipCard(p)
	local vip = Catalog.PASSES.vip
	local card = Ui.new("Frame", { LayoutOrder = 1, Parent = list })
	Ui.surface(card, C.gold, Color3.fromHex("#4A3A6E"), Color3.fromHex("#1A1F55"), 18)
	Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -158, 0.5, 16), Size = UDim2.fromOffset(250, 250),
		BackgroundColor3 = C.gold, BackgroundTransparency = 0.88, BorderSizePixel = 0, Parent = card,
	}, { Ui.round() })
	Ui.label({ Text = "VIP", TextSize = 72, TextColor3 = C.gold, Position = UDim2.fromOffset(28, 14), Size = UDim2.fromOffset(160, 90), Parent = card })
	Ui.label({ Text = "Las mejores ventajas de Bingo Master, para siempre.", FontFace = F.bodyBold, TextSize = 19, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(200, 40), Size = UDim2.fromOffset(560, 30), Parent = card })
	Ui.image(Ui.CROWN, 1, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -62, 0.5, 6), Size = UDim2.fromOffset(190, 190), Rotation = -8, Parent = card })
	local perks = {
		"+25 % de monedas en todo lo que ganes jugando",
		"Una misión diaria más (más gemas cada día)",
		"Etiqueta VIP dorada sobre tu personaje",
		"Marcador Corona y cartón Neón VIP exclusivos",
		"Las mesas VIP y el trono legendario de la plaza",
	}
	for i, text in perks do
		Ui.label({ Text = "★  " .. text, FontFace = F.bodyBold, TextSize = 18, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(32, 104 + (i - 1) * 28), Size = UDim2.fromOffset(620, 26), Parent = card })
	end
	local owned = Ui.hasPass(p, "vip")
	local button = priceButton(card, 32, 246, 280, if owned then "¡YA ERES VIP!" else "HAZTE VIP · R$ " .. vip.robux, if owned then C.panelDark else C.gold, nil, not owned)
	button.Activated:Connect(function()
		if not owned then
			buyRobux("pass", "vip")
		end
	end)
	-- al lado, el servidor privado (no es del VIP: lo vende Roblox, cada mes)
	Ui.label({
		Text = "¿Jugar solo con tus amigos?", FontFace = F.bodyBold, TextSize = 15, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(334, 222), Size = UDim2.fromOffset(250, 20), Parent = card,
	})
	local private = Ui.button({
		Text = "SERVIDOR PRIVADO · R$ " .. Catalog.PRIVATE_SERVER_ROBUX .. "/MES", TextScaled = true, BackgroundColor3 = C.cyan,
		Position = UDim2.fromOffset(334, 246), Size = UDim2.fromOffset(250, 44), Parent = card,
	}, {
		Ui.corner(10), Ui.new("UITextSizeConstraint", { MaxTextSize = 17 }),
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 11), PaddingBottom = UDim.new(0, 11) }),
	})
	private.Activated:Connect(function()
		Audio.play("click")
		Ui.privateServer()
	end)
end

function render()
	if not gui.Enabled then
		return
	end
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local p = Ui.profile() or {}
	for key, b in tabButtons do
		b.BackgroundTransparency = if key == tab then 0 else 1
		b.BackgroundColor3 = C.lime
		b.TextColor3 = if key == tab then C.ink else C.sub
	end
	if tab == "dauber" or tab == "card" then
		grid.CellSize = UDim2.fromOffset(200, 228)
		local event = Catalog.christmas() -- lo de un evento solo sale mientras dura (o si ya es tuyo)
		for i, item in Catalog.ITEMS do
			if item.kind == tab and (not item.event or event or (p.owned and p.owned[item.id])) then
				itemCard(item, i, p)
			end
		end
	elseif tab == "boost" then
		grid.CellSize = UDim2.fromOffset(BOOST_W, BOOST_H)
		for i, b in BOOSTS do
			boostCard(b, i, p)
		end
	else
		grid.CellSize = UDim2.fromOffset(BW - 56, 310)
		vipCard(p)
	end
end

for key, b in tabButtons do
	b.Activated:Connect(function()
		tab = key
		Audio.play("click")
		render()
	end)
end
gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if gui.Enabled then
		local wanted = gui:GetAttribute("Tab") -- quien abre la tienda puede pedir una pestaña (p. ej. la silla VIP)
		if wanted then
			tab = wanted
			gui:SetAttribute("Tab", nil)
		end
		Audio.play("open")
		render()
	end
end)
Ui.onProfile(render)

-- Tienda (diseño 2o): marcadores, cartones, mascotas y títulos agrupados por rango (Catalog.RARITIES), con monedas o
-- gemas; potenciadores, pases y los legendarios con Robux. Lo que se puede comprar lo decide el servidor (Economy).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Ui = require(script.Parent.Ui)
local Audio = require(script.Parent.Audio)
local Looks = require(script.Parent.Looks)
local PetLooks = require(script.Parent.PetLooks)
local C, F = Ui.C, Ui.F

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ROBUX = Color3.fromHex("#3DDC84")

local gui, body = Ui.window("Shop", "TIENDA", 940, 590, "cart", C.gold)
local BW, BH = body.Size.X.Offset, body.Size.Y.Offset

local TABS = {
	{ key = "dauber", name = "MARCADORES" }, { key = "card", name = "CARTONES" }, { key = "pet", name = "MASCOTAS" },
	{ key = "title", name = "TÍTULOS" }, { key = "boost", name = "POTENCIADORES" }, { key = "vip", name = "VIP" },
}
local tab = "dauber"
local tabButtons = {}
local tabW = math.min(170, (BW - 48 - 30) / #TABS)
local TAB_H = if Ui.compact then 44 else 36 -- en el móvil, más altas para el dedo
-- pestañas en una pista oscura: la elegida se ilumina
local track = Ui.new("Frame", {
	Position = UDim2.fromOffset(22, 0), Size = UDim2.fromOffset(#TABS * (tabW + 6) + 6, TAB_H + 10), BackgroundColor3 = C.night, BackgroundTransparency = 0.3, Parent = body,
}, { Ui.round(), Ui.stroke(Color3.new(1, 1, 1), 1, 0.88) })
for i, t in TABS do
	local b = Ui.button({ Text = t.name, TextSize = 17, Position = UDim2.fromOffset(6 + (i - 1) * (tabW + 6), 5), Size = UDim2.fromOffset(tabW, TAB_H), Parent = track }, { Ui.round() })
	tabButtons[t.key] = b
end
local list = Ui.new("ScrollingFrame", {
	Position = UDim2.fromOffset(16, TAB_H + 20), Size = UDim2.fromOffset(BW - 32, BH - TAB_H - 30), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 6, ScrollBarImageColor3 = C.dim, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = body,
})
-- la lista lleva, una debajo de otra, cabeceras de rango y cuadrículas (section)
Ui.new("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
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

-- Precio en Robux de un pase o producto para este jugador: el que da Roblox, que con los precios administrados cambia
-- según su región (el pase VIP los tiene desde que se creó); hasta que llega, el de Catalog.
local robuxPrices: { [number]: number } = {}
local function robux(def): number
	return robuxPrices[def.id] or def.robux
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

local render, show, openPreview, titleStage

local CARD_W, CARD_H = 200, 248
local rows = 0 -- orden de lo que se va añadiendo a la lista
type Spin = { rig: PetLooks.Rig, world: WorldModel, view: ViewportFrame, phase: number }
local spinning: { Spin } = {} -- mascotas en 3D de la tienda: giran despacio (el bucle está al final)

local ORDER = {} -- puesto de cada objeto en el catálogo: desempata los precios iguales
for i, item in Catalog.ITEMS do
	ORDER[item] = i
end

-- Precio para ordenar dentro de un rango. En LEGENDARIO, lo del VIP cuenta lo que cuesta el pase; lo de un evento no
-- se compra y va al final.
local function price(item): number
	if item.free then
		return 0
	end
	return item.coins or item.gems or (item.robux and Catalog.PRODUCTS[item.robux].robux) or (item.vip and Catalog.PASSES.vip.robux) or math.huge
end

local function owns(item, p): boolean
	return (p.owned and p.owned[item.id]) or item.free or (item.vip and Ui.hasPass(p, "vip")) or false
end

-- Una cuadrícula de la lista (un rango, los potenciadores o el VIP): crece con lo que lleva.
local function section(w: number, h: number): Frame
	rows += 1
	return Ui.new("Frame", {
		LayoutOrder = rows, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = list,
	}, {
		Ui.new("UIGridLayout", { CellSize = UDim2.fromOffset(w, h), CellPadding = UDim2.fromOffset(14, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
end

-- Cabecera de un rango («ÉPICO  Con animación») sobre una franja de su color que se apaga hacia la derecha.
local function header(r)
	rows += 1
	local color = Color3.fromHex(r.color)
	local row = Ui.new("Frame", {
		LayoutOrder = rows, Size = UDim2.new(1, -6, 0, 34), BackgroundColor3 = color, BackgroundTransparency = 0.8, BorderSizePixel = 0, Parent = list,
	}, { Ui.corner(10), Ui.new("UIGradient", { Transparency = NumberSequence.new(0, 1) }) })
	Ui.new("Frame", { Position = UDim2.fromOffset(0, 5), Size = UDim2.fromOffset(4, 24), BackgroundColor3 = color, BorderSizePixel = 0, Parent = row }, { Ui.round() })
	local line = Ui.new("Frame", { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -16, 1, 0), BackgroundTransparency = 1, Parent = row }, {
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	Ui.label({ Text = r.name, TextSize = 22, TextColor3 = color, LayoutOrder = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 34), Parent = line })
	Ui.label({ Text = r.hint, FontFace = F.bodyBold, TextSize = 16, TextColor3 = C.sub, LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 34), Parent = line })
end

-- La mascota en 3D, de cara a la cámara, en un ViewportFrame (allí no se dibujan partículas ni estelas: van apagadas).
local function petView(item, parent: Instance, position: UDim2, size: UDim2)
	local view, rig, world = PetLooks.view(item.id)
	if view and rig and world then
		view.Position, view.Size, view.Parent = position, size, parent
		table.insert(spinning, { rig = rig, world = world, view = view, phase = #spinning * 0.9 })
	end
end

-- El botón de un objeto, en su tarjeta y en la vista previa: precio, USAR, EN USO (y QUITAR en la mascota o el título
-- puestos), SOLO VIP, R$ y, si se gana jugando, cuánto falta (partidas de Navidad, misiones) o en qué nivel.
local function itemButton(item, p, parent: Instance, x: number, y: number, w: number)
	local owned = owns(item, p)
	local equipped = p.equipped and p.equipped[item.kind] == item.id
	local removable = item.kind == "pet" or item.kind == "title" -- se puede ir sin nada puesto
	local earned = (item.event or item.level or item.earn) and not owned -- se gana jugando: aquí solo se ve cuánto falta
	local button
	if earned and item.event then -- Economy.gamePlayed
		local year = Catalog.christmasYear()
		local games = if p.xmas and p.xmas.year == year then p.xmas.games or 0 else 0
		button = priceButton(parent, x, y, w, math.min(games, Catalog.XMAS_GAMES) .. " / " .. Catalog.XMAS_GAMES, C.panelDark, nil, false)
	elseif earned and item.earn == "missions" then -- Economy.claimMission
		local done = p.stats and p.stats.missions or 0
		button = priceButton(parent, x, y, w, math.min(done, item.goal) .. " / " .. item.goal .. " MISIONES", C.panelDark, nil, false)
	elseif earned and item.earn == "golden" then -- las bolas doradas de la plaza
		button = priceButton(parent, x, y, w, "BOLAS DORADAS", C.panelDark, nil, false)
	elseif earned then -- premio de nivel (Economy le da a cada uno el suyo al llegar)
		button = priceButton(parent, x, y, w, "NIVEL " .. (item.level or item.goal), C.panelDark, nil, false)
	elseif equipped and removable then -- la mascota o el título puestos se pueden quitar
		priceButton(parent, x, y, w - 80, "EN USO", C.panelDark, nil, false)
		button = priceButton(parent, x + w - 74, y, 74, "QUITAR", C.sub)
	elseif equipped then
		button = priceButton(parent, x, y, w, "EN USO", C.panelDark, nil, false)
	elseif owned then
		button = priceButton(parent, x, y, w, "USAR", C.cyan)
	elseif item.coins then
		button = priceButton(parent, x, y, w, Ui.num(item.coins), if (p.coins or 0) >= item.coins then C.lime else C.panelDark, "coin", (p.coins or 0) >= item.coins)
	elseif item.gems then
		button = priceButton(parent, x, y, w, Ui.num(item.gems), if (p.gems or 0) >= item.gems then C.lime else C.panelDark, "gem", (p.gems or 0) >= item.gems)
	elseif item.vip then
		button = priceButton(parent, x, y, w, "SOLO VIP", C.gold)
	else
		button = priceButton(parent, x, y, w, "R$ " .. robux(Catalog.PRODUCTS[item.robux]), ROBUX)
	end
	button.Activated:Connect(function()
		if earned then
			return
		elseif equipped and removable then
			Audio.play("click")
			Remotes.Equip:InvokeServer("", item.kind)
		elseif equipped then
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
			show("vip")
		else
			buyRobux("product", item.robux)
		end
	end)
end

-- Un título como se ve sobre tu cabeza: tu nombre y, debajo, el título en su placa.
local function titleSample(item, parent: Instance, nameSize: number, plate: number)
	local holder = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, nameSize + plate + 6),
		AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Parent = parent,
	}, {
		Ui.new("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	Ui.label({
		Text = player.DisplayName, AutoLocalize = false, FontFace = F.bodyBold, TextSize = nameSize, AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, nameSize), LayoutOrder = 1, Parent = holder,
	})
	local row = Ui.new("Frame", { Size = UDim2.fromOffset(10, plate), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, LayoutOrder = 2, Parent = holder })
	local tag = Looks.title(item, row, plate)
	tag.AnchorPoint, tag.Position = Vector2.zero, UDim2.new()
	return holder
end

local function itemCard(item, order: number, p, parent: Instance)
	local rank = Catalog.rarity[item.rarity]
	local rankColor = Color3.fromHex(rank.color)
	local accent = if item.kind == "card" then Color3.fromHex(item.cell) elseif item.color then Color3.fromHex(item.color) else rankColor
	local card = Ui.new("Frame", { LayoutOrder = order, Parent = parent })
	Ui.tile(card, rankColor).Thickness = if rank.index >= 3 then 2 else 1.5 -- el borde lleva el color del rango
	-- foco suave detrás del artículo
	Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(100, 96), Size = UDim2.fromOffset(150, 150),
		BackgroundColor3 = accent, BackgroundTransparency = 0.88, BorderSizePixel = 0, Parent = card,
	}, { Ui.round() })
	-- el dibujo de la esquina de un cartón sobresale por arriba: la vista empieza bajo las etiquetas para no taparlo
	local preview = Ui.new("Frame", { Position = UDim2.fromOffset(20, 44), Size = UDim2.fromOffset(160, 104), BackgroundTransparency = 1, Parent = card })
	if item.kind == "pet" then
		petView(item, card, UDim2.fromOffset(8, 36), UDim2.fromOffset(184, 112))
	elseif item.kind == "title" then
		titleSample(item, preview, 15, 26)
	else
		Looks.sample(item, preview)
	end
	local owned = owns(item, p)
	local earned = (item.event or item.level or item.earn) and not owned -- se gana jugando: lleva debajo del nombre cómo
	Ui.label({ Text = item.name, TextSize = 21, Position = UDim2.fromOffset(10, if earned then 144 else 150), Size = UDim2.fromOffset(180, 26), Parent = card })
	-- etiquetas: el rango a la izquierda y NUEVO a la derecha
	Ui.label({
		Text = rank.name, TextSize = 13, TextColor3 = C.ink, BackgroundTransparency = 0, BackgroundColor3 = rankColor, AutomaticSize = Enum.AutomaticSize.X,
		Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(0, 22), ZIndex = 5, Parent = card,
	}, { Ui.round(), Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }) })
	if item.new and not owned then
		Ui.label({
			Text = "NUEVO", TextSize = 13, TextColor3 = C.ink, BackgroundTransparency = 0, BackgroundColor3 = C.magenta,
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 8), Size = UDim2.fromOffset(62, 22), ZIndex = 5, Parent = card,
		}, { Ui.round() })
	end
	if earned then
		Ui.label({
			Text = Catalog.earnText(item),
			FontFace = F.bodyBold, TextSize = 13, TextColor3 = C.sub, Position = UDim2.fromOffset(10, 170), Size = UDim2.fromOffset(180, 16), Parent = card,
		})
	end
	-- tocar el dibujo (o su aviso VER) abre la vista previa
	local see = Ui.new("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 36), Size = UDim2.fromOffset(184, 112), ZIndex = 4, Parent = card,
	})
	local tag = Ui.new("TextButton", {
		Text = "VER", FontFace = F.title, TextSize = if Ui.compact then 15 else 12, TextColor3 = C.text, AutoButtonColor = false, BackgroundColor3 = C.night,
		BackgroundTransparency = 0.2, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(if Ui.compact then 170 else 176, if Ui.compact then 134 else 144),
		Size = UDim2.fromOffset(if Ui.compact then 54 else 40, if Ui.compact then 28 else 20), ZIndex = 5, Parent = card,
	}, { Ui.round(), Ui.stroke(Color3.new(1, 1, 1), 1, 0.75) })
	for _, b in { see, tag } do
		b.Activated:Connect(function()
			Audio.play("click")
			openPreview(item)
		end)
	end
	itemButton(item, p, card, 12, 190, 176)
	if rank.index >= 3 and not (p.settings and p.settings.calm) then
		Ui.shine(card, 6.5, 0.86) -- brillo lento en épico, mítico y legendario (MENOS EFECTOS lo quita)
	end
end

-- Potenciadores: cada tarjeta con su dibujo. Lo que tienes se usa en la ventana POTENCIADORES (Boosts.client), que
-- se abre desde la fila de arriba. x2gems = una carga de x2 por gemas (Remotes.Boost "buy"); friends = el bonus de amigo
-- (no se compra: se invita); premium = el bonus de Roblox Premium (Economy.mult; HAZTE PREMIUM abre la compra de Roblox).
local BOOSTS = {
	{ key = "hint3", image = Ui.BOOSTS.hint, color = Ui.HINT },
	{ key = "coins2x", image = Ui.BOOSTS.x2, color = C.gold },
	{ key = "x2gems", image = Ui.BOOSTS.x2, color = C.gold },
	{ key = "friends", image = Ui.BOOSTS.friends, color = Color3.fromHex("#FF7AB6") },
	{ key = "premium", image = Ui.BOOSTS.premium, color = C.lime },
}
local MINUTES = Catalog.X2_SECONDS // 60

-- tarjetas anchas, dos por fila
local BOOST_W, BOOST_H = math.floor((BW - 32 - 16 - 14) / 2), 212
local PIC = 96

local function plural(n: number, one: string, many: string): string
	return n .. " " .. (if n == 1 then one else many)
end

-- Arriba: lo que ya tienes y el botón que abre POTENCIADORES.
local function inventoryRow(p)
	rows += 1
	local row = Ui.new("Frame", { LayoutOrder = rows, Size = UDim2.new(1, -6, 0, 64), Parent = list })
	Ui.tile(row, Ui.HINT, 14)
	local line = Ui.new("Frame", { Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -200, 1, 0), BackgroundTransparency = 1, Parent = row }, {
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	Ui.label({ Text = "TUS POTENCIADORES", TextSize = 22, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 64), LayoutOrder = 1, Parent = line })
	local active = if (p.boost or 0) > 0 then " · x2 activo" else ""
	Ui.label({
		Text = plural(p.hint or 0, "lupa", "lupas") .. " · " .. plural(p.x2 or 0, "carga de x2", "cargas de x2") .. active,
		FontFace = F.bodyBold, TextSize = 17, TextColor3 = C.sub, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 64), LayoutOrder = 2, Parent = line,
	})
	local open = Ui.button({
		Text = "VER Y USAR", TextSize = 19, BackgroundColor3 = Ui.HINT, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(170, 44), Parent = row,
	}, { Ui.corner(10) })
	open.Activated:Connect(function()
		Audio.play("click")
		Ui.open("Boosts")
	end)
end

local function boostCard(b, order: number, p, parent: Instance)
	local card = Ui.new("Frame", { LayoutOrder = order, Parent = parent })
	Ui.tile(card, b.color)
	Ui.image(b.image, 1, { AnchorPoint = Vector2.zero, Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(PIC, PIC), Parent = card })
	local name, text, status = "", "", ""
	local charges = plural(p.x2 or 0, "carga", "cargas")
	local premium = player.MembershipType == Enum.MembershipType.Premium
	-- sin el tiempo: la tienda no se redibuja cada segundo (el tiempo vivo está arriba y en POTENCIADORES)
	local x2Status = (if (p.boost or 0) > 0 then "x2 activo · tienes " else "Tienes ") .. charges
	if b.key == "hint3" then
		local def = Catalog.PRODUCTS.hint3
		name, text, status = Ui.upper(def.name), def.text, "Tienes " .. plural(p.hint or 0, "lupa", "lupas")
	elseif b.key == "coins2x" then
		local def = Catalog.PRODUCTS.coins2x
		name, text, status = "MONEDAS X2 · " .. Catalog.X2_CHARGES .. " CARGAS", def.text, x2Status
	elseif b.key == "x2gems" then
		name, status = "MONEDAS X2 · 1 CARGA", x2Status
		text = "Una carga de " .. MINUTES .. " minutos de juego con el doble de monedas. Actívala cuando quieras."
	elseif b.key == "premium" then
		name = "BONUS PREMIUM"
		text = "+" .. math.round(Catalog.PREMIUM_BONUS * 100) .. " % de monedas al jugar si tienes Roblox Premium. Se suma al VIP y al bonus de amigo."
		status = if premium then "Activo: tienes Roblox Premium" else ""
	else
		local friends = player:GetAttribute("Friends") or 0
		name = "BONUS DE AMIGO"
		text = "+" .. math.round(Catalog.FRIEND_BONUS * 100) .. " % de monedas si juega en tu servidor alguien que es tu amigo en Roblox. Se suma al VIP."
		status = if friends > 0 then "Activo: " .. plural(friends, "amigo tuyo juega aquí", "amigos tuyos juegan aquí") else ""
	end
	Ui.label({
		Text = name, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(PIC + 26, 10), Size = UDim2.fromOffset(BOOST_W - PIC - 40, 30), Parent = card,
	})
	Ui.label({
		Text = text, FontFace = F.body, TextSize = 16, TextColor3 = C.sub, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(PIC + 26, 42), Size = UDim2.fromOffset(BOOST_W - PIC - 40, 70), Parent = card,
	})
	Ui.label({ Text = status, FontFace = F.bodyBold, TextSize = 15, TextColor3 = C.lime, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 120), Size = UDim2.fromOffset(BOOST_W - 32, 20), Parent = card })
	local button
	if b.key == "x2gems" then
		local enough = (p.gems or 0) >= Catalog.X2_GEMS
		button = priceButton(card, 14, BOOST_H - 58, BOOST_W - 28, Ui.num(Catalog.X2_GEMS), if enough then C.lime else C.panelDark, "gem", enough)
	elseif b.key == "friends" then
		button = priceButton(card, 14, BOOST_H - 58, BOOST_W - 28, "INVITAR AMIGOS", C.cyan)
	elseif b.key == "premium" then
		button = priceButton(card, 14, BOOST_H - 58, BOOST_W - 28, if premium then "ACTIVO" else "HAZTE PREMIUM", if premium then C.panelDark else C.lime, nil, not premium)
	else
		button = priceButton(card, 14, BOOST_H - 58, BOOST_W - 28, "R$ " .. robux(Catalog.PRODUCTS[b.key]), ROBUX)
	end
	button.Activated:Connect(function()
		if b.key == "friends" then
			Audio.play("click")
			Ui.invite()
		elseif b.key == "premium" then
			if not premium then
				Audio.play("click")
				pcall(MarketplaceService.PromptPremiumPurchase, MarketplaceService, player)
			end
		elseif b.key == "x2gems" then
			local ok, message = Remotes.Boost:InvokeServer("buy")
			if ok then
				Audio.play("win")
				Ui.toast("¡Una carga de x2 más! Actívala en POTENCIADORES cuando quieras", C.lime)
			else
				Audio.play("error")
				Ui.toast(message or "No se pudo comprar", C.sub)
			end
		else
			buyRobux("product", b.key)
		end
	end)
end

local function vipCard(p, parent: Instance)
	local vip = Catalog.PASSES.vip
	local card = Ui.new("Frame", { LayoutOrder = 1, Parent = parent })
	Ui.surface(card, C.gold, Color3.fromHex("#4A3A6E"), Color3.fromHex("#1A1F55"), 18)
	Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -158, 0.5, 16), Size = UDim2.fromOffset(250, 250),
		BackgroundColor3 = C.gold, BackgroundTransparency = 0.88, BorderSizePixel = 0, Parent = card,
	}, { Ui.round() })
	Ui.label({ Text = "VIP", TextSize = 72, TextColor3 = C.gold, Position = UDim2.fromOffset(28, 14), Size = UDim2.fromOffset(160, 90), Parent = card })
	Ui.label({ Text = "Las mejores ventajas de Bingo Master, para siempre.", FontFace = F.bodyBold, TextSize = 19, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(200, 40), Size = UDim2.fromOffset(560, 30), Parent = card })
	Ui.image(Ui.CROWN, 1, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -62, 0.5, 6), Size = UDim2.fromOffset(190, 190), Rotation = -8, Parent = card })
	local perks = {
		"+25 % de monedas y de XP al jugar, y +25 % de gemas",
		"Una misión diaria más (más gemas cada día)",
		"Etiqueta VIP dorada y título Realeza VIP",
		"Legendarios: marcador Corona, cartón Neón VIP y mascota Bolita Real",
		"Las mesas VIP y el trono legendario de la plaza",
	}
	for i, text in perks do
		Ui.label({ Text = "★  " .. text, FontFace = F.bodyBold, TextSize = 18, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(32, 104 + (i - 1) * 28), Size = UDim2.fromOffset(620, 26), Parent = card })
	end
	local owned = Ui.hasPass(p, "vip")
	local button = priceButton(card, 32, 246, 280, if owned then "¡YA ERES VIP!" else "HAZTE VIP · R$ " .. robux(vip), if owned then C.panelDark else C.gold, nil, not owned)
	button.Activated:Connect(function()
		if not owned then
			buyRobux("pass", "vip")
		end
	end)
	-- al lado, el servidor privado (no es del VIP: lo vende Roblox, cada mes; su ventana dice el precio de la región)
	Ui.label({
		Text = "¿Jugar solo con tus amigos?", FontFace = F.bodyBold, TextSize = 15, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(334, 222), Size = UDim2.fromOffset(250, 20), Parent = card,
	})
	local private = Ui.button({
		Text = "SERVIDOR PRIVADO", TextScaled = true, BackgroundColor3 = C.cyan,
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

-- Vista previa ----------------------------------------------------------------------------------------------------
-- Encima de la lista: a la izquierda el objeto en grande y animado como en el juego; a la derecha su rango, su frase y
-- el mismo botón que la tarjeta. Las flechas pasan por los objetos de la pestaña; se cierra con × o tocando fuera.
local LETTERS = { "#2FB8FF", "#FF2E88", "#DFE4FF", "#B6FF3B", "#FFC53D" } -- B-I-N-G-O, como en la partida (Hud)
local PW, PH = BW - 40, BH - 20
local S = PH - 28 -- el escenario, cuadrado
local INFO_X = 14 + S + 24
local INFO_W = PW - INFO_X - 20

local veil = Ui.new("TextButton", { -- tocar fuera del panel lo cierra
	Text = "", AutoButtonColor = false, Visible = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.night,
	BackgroundTransparency = 0.25, ZIndex = 10, Parent = body,
}, { Ui.corner(22) })
local sheet = Ui.new("Frame", { Active = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(PW, PH), Parent = veil })
local sheetStroke = Ui.surface(sheet, C.gold, Color3.fromHex("#2B3B8E"), Color3.fromHex("#121A4C"), 18)
local stage = Ui.new("Frame", {
	Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(S, S), BackgroundColor3 = C.night, BackgroundTransparency = 0.45,
	ClipsDescendants = true, Parent = sheet,
}, { Ui.corner(14) })
local rankPill = Ui.label({
	TextSize = 15, TextColor3 = C.ink, BackgroundTransparency = 0, AutomaticSize = Enum.AutomaticSize.X,
	Position = UDim2.fromOffset(INFO_X, 24), Size = UDim2.fromOffset(0, 26), Parent = sheet,
}, { Ui.round(), Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }) })
local kindLabel = Ui.label({
	FontFace = F.bodyBold, TextSize = 15, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(INFO_X, 58), Size = UDim2.fromOffset(INFO_W, 20), Parent = sheet,
})
local nameLabel = Ui.label({
	TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(INFO_X, 80), Size = UDim2.fromOffset(INFO_W, 44), Parent = sheet,
}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 36 }) })
local descLabel = Ui.label({
	FontFace = F.body, TextSize = 19, TextColor3 = C.text, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(INFO_X, 132), Size = UDim2.fromOffset(INFO_W, 110), Parent = sheet,
})
local noteLabel = Ui.label({
	FontFace = F.bodyBold, TextSize = 15, TextColor3 = C.sub, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Bottom, Position = UDim2.fromOffset(INFO_X, PH - 112), Size = UDim2.fromOffset(INFO_W, 40), Parent = sheet,
})
local buttonRow = Ui.new("Frame", { Position = UDim2.fromOffset(INFO_X, PH - 64), Size = UDim2.fromOffset(INFO_W, 44), BackgroundTransparency = 1, Parent = sheet })
local shut = Ui.button({ Text = "", Position = UDim2.fromOffset(PW - 54, 12), Size = UDim2.fromOffset(42, 42), Parent = sheet }, { Ui.round() })
Ui.surface(shut, C.sub, Color3.fromHex("#33449A"), Color3.fromHex("#1A2360"), 21)
Ui.label({ Text = "×", FontFace = F.number, TextSize = 26, Size = UDim2.fromScale(1, 1), Parent = shut })

local viewing = nil -- el objeto que se ve
local shown = {} -- los objetos de la pestaña, en orden: las flechas pasan por ellos
local stageStep: ((number) -> ())? = nil -- mueve la mascota del escenario (bucle del final)
local dragX: number? = nil -- arrastrando sobre el escenario: dónde iba el dedo o el ratón
local turned = 0 -- giro a mano que aún no ha recogido el escenario

local function emptyStage()
	stageStep = nil
	for _, child in stage:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

-- Cartón de 5×5 como el de la partida, con el aspecto `theme` y sellado con `dauber`: unas casillas ya selladas y,
-- cada poco, otra con la animación de la partida (lleno, vuelve a empezar).
local function cardStage(theme, dauber, seed: number)
	local rng = Random.new(seed)
	local gap, pad = 6, 12
	local size = math.floor((S - 60 - 2 * pad - 4 * gap) / 5.6)
	local letters = math.floor(size * 0.6)
	local w = 5 * size + 4 * gap + 2 * pad
	local frame = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w, w + letters), Parent = stage })
	Looks.dressCard(frame, theme, theme.cell, 14)
	local cells = {}
	for col = 1, 5 do
		Ui.label({
			Text = string.sub("BINGO", col, col), TextSize = math.floor(size * 0.42), TextColor3 = C.ink, BackgroundTransparency = 0,
			BackgroundColor3 = Color3.fromHex(LETTERS[col]), ZIndex = 2,
			Position = UDim2.fromOffset(pad + (col - 1) * (size + gap), pad), Size = UDim2.fromOffset(size, letters - 5), Parent = frame,
		}, { Ui.corner(7), Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(196, 198, 214)) }) })
		local pool = {}
		for n = (col - 1) * 15 + 1, col * 15 do
			table.insert(pool, n)
		end
		for row = 1, 5 do
			local free = col == 3 and row == 3
			local base = if free then C.gold else theme.cell
			local key = Ui.new("Frame", {
				Position = UDim2.fromOffset(pad + (col - 1) * (size + gap), pad + letters + (row - 1) * (size + gap)), Size = UDim2.fromOffset(size, size),
				BackgroundColor3 = base:Lerp(theme.panel, 0.45), ZIndex = 2, Parent = frame,
			}, { Ui.corner(8) })
			local face = Ui.new("Frame", { Size = UDim2.new(1, 0, 1, -3), BackgroundColor3 = base, BorderSizePixel = 0, Parent = key }, {
				Ui.corner(8), Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(224, 227, 238)) }),
			})
			if free then
				Ui.label({ Text = "★", FontFace = F.number, TextSize = math.floor(size * 0.5), TextColor3 = C.cell, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = face })
			else
				local value = table.remove(pool, rng:NextInteger(1, #pool))
				table.insert(cells, {
					key = key, face = face, stamp = Looks.stamp(dauber, face, false),
					text = Ui.label({ Text = tostring(value), FontFace = F.number, TextSize = math.floor(size * 0.5), TextColor3 = theme.ink, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = face }),
				})
			end
		end
	end
	local function mark(c, on: boolean) -- como paintCell en la partida: sello, número a juego y la casilla hundida
		c.stamp.Visible = on
		c.text.TextColor3 = if on then Looks.markText(dauber, theme.ink) else theme.ink
		c.face.Position = UDim2.fromOffset(0, if on then 3 else 0)
	end
	local order = {}
	for k = 1, #cells do
		table.insert(order, rng:NextInteger(1, k), k)
	end
	local FIRST = 7
	for k = 1, FIRST do
		mark(cells[order[k]], true)
	end
	task.spawn(function()
		local k = FIRST
		while true do
			task.wait(1.6)
			if not frame.Parent then
				return
			end
			k += 1
			if k > #order then
				for j = FIRST + 1, #order do
					mark(cells[order[j]], false)
				end
				k = FIRST + 1
			end
			local c = cells[order[k]]
			mark(c, true)
			Looks.stampIn(c.stamp, c.key, dauber)
		end
	end)
end

-- La mascota en 3D al lado de tu personaje (sin personaje, en el menú, ella sola). Gira despacio y se gira
-- arrastrando. Las chispas y estelas no se dibujan en un ViewportFrame: lo dice la nota.
local SIDE = CFrame.new(2.2, 1, 0.6) -- a la derecha del personaje, como en el juego (Pets.client)
local function petStage(item)
	local rig = PetLooks.build(item.id)
	if not rig then
		return
	end
	PetLooks.effects(rig, false)
	local view = Ui.new("ViewportFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = Color3.fromRGB(170, 172, 190),
		LightColor = Color3.fromRGB(255, 246, 232), LightDirection = Vector3.new(-0.5, -1, 0.8), Parent = stage,
	})
	local world = Ui.new("WorldModel", { Parent = view })
	rig.model.Parent = world
	local avatar: Model? = nil
	local char = player.Character
	if char and char:FindFirstChild("HumanoidRootPart") then
		local archivable = char.Archivable
		char.Archivable = true
		avatar = char:Clone()
		char.Archivable = archivable
	end
	if avatar then
		for _, d in avatar:GetDescendants() do
			if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ForceField") then
				d:Destroy() -- dentro de PlayerGui un LocalScript copiado se pondría en marcha
			elseif d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		avatar.Parent = world
	end
	local center = Vector3.zero -- se gira alrededor del centro del grupo
	local function place(yaw: number, t: number)
		local turn = CFrame.new(center) * CFrame.Angles(0, yaw, 0) * CFrame.new(-center)
		if avatar then
			avatar:PivotTo(turn)
			PetLooks.pose(rig, turn * SIDE, t, world)
		else
			PetLooks.pose(rig, turn, t, world)
		end
	end
	place(0, 0)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, m in { avatar, rig.model } do
		if m then
			local box, size = m:GetBoundingBox()
			lo, hi = lo:Min(box.Position - size / 2), hi:Max(box.Position + size / 2)
		end
	end
	center = (lo + hi) / 2
	local extent = hi - lo
	local away = math.max(extent.X, extent.Y, extent.Z) * (if avatar then 2.3 else 2)
	view.CurrentCamera = Ui.new("Camera", { FieldOfView = 30, CFrame = CFrame.lookAt(center + Vector3.new(0, away * 0.18, -away), center), Parent = view })
	-- se arrastra sobre todo el escenario; mientras, no gira solo
	local grab = Ui.new("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = stage })
	grab.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragX = input.Position.X
		end
	end)
	local yaw, last = math.rad(-25), os.clock()
	turned = 0
	stageStep = function(now: number)
		yaw += turned + (if dragX then 0 else (now - last) * 0.35)
		turned, last = 0, now
		place(yaw, now)
	end
end
UserInputService.InputChanged:Connect(function(input)
	if dragX and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		turned += (input.Position.X - dragX) * 0.012
		dragX = input.Position.X
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragX = nil
	end
end)

-- El título en grande, como lo ven los demás: tu cara, tu nombre y el título debajo.
function titleStage(item)
	local face = Ui.new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.5, -24), Size = UDim2.fromOffset(math.floor(S * 0.3), math.floor(S * 0.3)),
		BackgroundColor3 = C.panel, Image = "rbxthumb://type=AvatarHeadShot&id=" .. player.UserId .. "&w=150&h=150", Parent = stage,
	}, { Ui.round(), Ui.stroke(Color3.fromHex(Catalog.rarity[item.rarity].color), 3, 0.2) })
	local sample = titleSample(item, stage, 26, 46)
	sample.AnchorPoint, sample.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0.5, -10)
	Ui.pop(face, 0, 0.85)
end

-- Con cada cambio del perfil solo se rehace esto: el botón y su nota.
local function fillButton(p)
	for _, child in buttonRow:GetChildren() do
		child:Destroy()
	end
	itemButton(viewing, p, buttonRow, 0, 0, INFO_W)
	local note = ""
	if (viewing.event or viewing.level or viewing.earn) and not owns(viewing, p) then
		note = Catalog.earnText(viewing) .. "."
	elseif viewing.kind == "title" then
		note = "Se ve bajo tu nombre: sobre tu cabeza, en la pausa de ganadores y en el ranking."
	elseif viewing.kind == "pet" and Catalog.rarity[viewing.rarity].index >= 4 then
		note = "En el juego luce también sus efectos."
	end
	noteLabel.Text = note
end

local function closePreview()
	if not viewing then
		return
	end
	viewing, dragX = nil, nil
	veil.Visible = false
	emptyStage()
	for _, child in buttonRow:GetChildren() do
		child:Destroy()
	end
end

function openPreview(item)
	local p = Ui.profile() or {}
	local rank = Catalog.rarity[item.rarity]
	local color = Color3.fromHex(rank.color)
	viewing = item
	Ui.tint(sheetStroke, color)
	rankPill.Text, rankPill.BackgroundColor3 = rank.name, color
	kindLabel.Text = Ui.upper(Catalog.KIND_NAME[item.kind]) .. "  ·  " .. rank.hint
	nameLabel.Text = item.name
	descLabel.Text = item.desc or ""
	emptyStage()
	Ui.new("Frame", { -- foco suave del color del objeto
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(S * 0.8, S * 0.8),
		BackgroundColor3 = if item.kind == "card" then Color3.fromHex(item.cell) elseif item.color then Color3.fromHex(item.color) else color,
		BackgroundTransparency = 0.88, BorderSizePixel = 0, Parent = stage,
	}, { Ui.round() })
	if item.kind == "dauber" then
		cardStage(Looks.card(p), item, ORDER[item])
	elseif item.kind == "card" then
		cardStage(Looks.theme(item), Looks.dauber(p), ORDER[item])
	elseif item.kind == "title" then
		titleStage(item)
	else
		petStage(item)
	end
	fillButton(p)
	if not veil.Visible then
		veil.Visible = true
		Ui.pop(sheet, 0, 0.9)
	end
end

local function step(by: number)
	local i = table.find(shown, viewing)
	if i then
		Audio.play("click")
		openPreview(shown[(i - 1 + by) % #shown + 1])
	end
end
-- flechas a los lados del escenario (el chevron de Ui apunta abajo: girado, a un lado o al otro)
for _, a in { { x = 22, rotation = 90, by = -1 }, { x = 14 + S - 52, rotation = -90, by = 1 } } do
	local b = Ui.button({
		Text = "", Position = UDim2.fromOffset(a.x, 14 + S / 2 - 22), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = C.panel, ZIndex = 3, Parent = sheet,
	}, { Ui.round(), Ui.stroke(Color3.new(1, 1, 1), 1.5, 0.7) })
	Ui.icon("chevron", 24, C.text, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = a.rotation, Parent = b })
	b.Activated:Connect(function()
		step(a.by)
	end)
end
veil.Activated:Connect(closePreview)
shut.Activated:Connect(closePreview)

-- Vacía la lista: las tarjetas y sus mascotas en 3D se destruyen con ella.
local function clear()
	table.clear(spinning)
	rows = 0
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

function render()
	if not gui.Enabled then
		return
	end
	clear()
	shown = {}
	local p = Ui.profile() or {}
	for key, b in tabButtons do
		b.BackgroundTransparency = if key == tab then 0 else 1
		b.BackgroundColor3 = C.lime
		b.TextColor3 = if key == tab then C.ink else C.sub
	end
	if tab == "boost" then
		inventoryRow(p)
		local grid = section(BOOST_W, BOOST_H)
		for i, b in BOOSTS do
			boostCard(b, i, p, grid)
		end
	elseif tab == "vip" then
		vipCard(p, section(BW - 56, 310))
	else -- marcadores, cartones o mascotas: un grupo por rango, de NORMAL a LEGENDARIO, y por precio dentro de cada uno
		local event = Catalog.christmas() -- lo de un evento solo sale mientras dura (o si ya es tuyo)
		for _, r in Catalog.RARITIES do
			local items = {}
			for _, item in Catalog.ITEMS do
				if item.kind == tab and item.rarity == r.key and (not item.event or event or (p.owned and p.owned[item.id])) then
					table.insert(items, item)
				end
			end
			if #items > 0 then
				table.sort(items, function(a, b)
					local pa, pb = price(a), price(b)
					return if pa ~= pb then pa < pb else ORDER[a] < ORDER[b]
				end)
				header(r)
				local grid = section(CARD_W, CARD_H)
				for k, item in items do
					itemCard(item, k, p, grid)
					table.insert(shown, item)
				end
			end
		end
	end
	if viewing then
		fillButton(p) -- la vista previa abierta sigue abierta; solo cambia su botón
	end
end

-- Cambia de pestaña y vuelve arriba de la lista.
function show(key: string)
	closePreview()
	tab = key
	list.CanvasPosition = Vector2.zero
	render()
end

for key, b in tabButtons do
	b.Activated:Connect(function()
		Audio.play("click")
		show(key)
	end)
end
gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if gui.Enabled then
		Audio.play("open")
		-- quien abre la tienda puede pedir una pestaña (la silla VIP) o la vista previa de un objeto (NIVELES)
		local item = Catalog.itemById[gui:GetAttribute("Preview") or ""]
		show(if item then item.kind else gui:GetAttribute("Tab") or tab)
		gui:SetAttribute("Tab", nil)
		gui:SetAttribute("Preview", nil)
		if item then
			openPreview(item)
		end
	else
		closePreview()
		clear() -- cerrada no se queda nada girando
	end
end)
Ui.onProfile(render)
player:GetAttributeChangedSignal("Friends"):Connect(function()
	if tab == "boost" then
		render() -- la tarjeta del bonus de amigo dice si está activo
	end
end)
Players.PlayerMembershipChanged:Connect(function(who)
	if who == player and tab == "boost" then
		render() -- la del bonus Premium, también (al hacerse Premium desde el juego)
	end
end)

-- Los precios en Robux de este jugador (robux), una vez al entrar.
task.spawn(function()
	for _, set in { { Catalog.PASSES, Enum.InfoType.GamePass }, { Catalog.PRODUCTS, Enum.InfoType.Product } } do
		for _, def in set[1] do
			if def.id ~= 0 then
				local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, def.id, set[2])
				if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
					robuxPrices[def.id] = info.PriceInRobux
				end
			end
		end
	end
	render() -- con la tienda cerrada no hace nada
end)

-- Las mascotas de la tienda giran despacio, 30 veces por segundo: la de la vista previa o, si no está abierta, las que
-- se ven en la lista.
local nextSpin = 0
RunService.RenderStepped:Connect(function()
	local now = os.clock()
	if now < nextSpin or (#spinning == 0 and not stageStep) then
		return
	end
	nextSpin = now + 1 / 30
	if stageStep then
		stageStep(now)
		return
	elseif veil.Visible then
		return
	end
	local top = list.AbsolutePosition.Y
	local bottom = top + list.AbsoluteSize.Y
	for _, s in spinning do
		local y = s.view.AbsolutePosition.Y
		if y + s.view.AbsoluteSize.Y > top and y < bottom then
			PetLooks.pose(s.rig, CFrame.Angles(0, now * 0.5 + s.phase, 0), now + s.phase, s.world)
		end
	end
end)

-- Cartel sobre la cabeza de cada jugador: VIP y su nombre, y debajo el título que se puso en la tienda (atributos «Vip»,
-- de Economy, y «Title», de Profiles). Cada cliente lo dibuja para todos y oculta el nombre de Roblox: así el título va
-- siempre bajo el nombre, a cualquier distancia (los dos miden lo mismo en píxeles, en un mismo cartel). El tuyo no lleva
-- tu nombre, como hace Roblox: solo VIP y el título, si los tienes. El aspecto de cada título, el de su rango (Looks.title).
-- En el chat, delante del nombre, las mismas dos etiquetas (Looks.chatTags).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Ui = require(script.Parent.Ui)
local Looks = require(script.Parent.Looks)
local C, F = Ui.C, Ui.F

local NAME_H, TITLE_H, GAP = 22, 20, 2 -- px: no cambian con la distancia, como el nombre de Roblox
local ABOVE = 0.5 -- studs entre lo alto de la cabeza y el pie del cartel, que crece hacia arriba
local FAR = 90

local function place(player: Player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- su nombre va en el cartel
	end
	local old = head and head:FindFirstChild("Cartel")
	if old then
		old:Destroy()
	end
	local mine = player == Players.LocalPlayer
	local vip = player:GetAttribute("Vip") == true
	local title = Catalog.itemById[player:GetAttribute("Title") or ""]
	local top = vip or not mine -- la fila de arriba: VIP y el nombre
	if not head or not (top or title) then
		return
	end
	local h = (if top then NAME_H else 0) + (if top and title then GAP else 0) + (if title then TITLE_H else 0)
	local gui = Ui.new("BillboardGui", {
		Name = "Cartel", Size = UDim2.fromOffset(320, h), SizeOffset = Vector2.new(0, 0.5), -- el pie del cartel, en el punto
		StudsOffsetWorldSpace = Vector3.new(0, head.Size.Y / 2 + ABOVE, 0), MaxDistance = FAR, LightInfluence = 0, Adornee = head,
	}, {
		Ui.new("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	if top then
		local row = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, NAME_H), BackgroundTransparency = 1, LayoutOrder = 1, Parent = gui }, {
			Ui.new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		if vip then
			Ui.label({
				Text = "VIP", TextSize = 15, TextColor3 = C.ink, BackgroundTransparency = 0, BackgroundColor3 = C.gold, Size = UDim2.fromOffset(38, 18),
				LayoutOrder = 1, Parent = row,
			}, { Ui.round() })
		end
		if not mine then
			Ui.label({
				Text = player.DisplayName, AutoLocalize = false, FontFace = F.bodyBold, TextSize = 18, AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, NAME_H), LayoutOrder = 2, Parent = row,
			}, { Ui.new("UIStroke", { Color = C.ink, Thickness = 1.5, Transparency = 0.2 }) })
		end
	end
	if title then
		local slot = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, TITLE_H), BackgroundTransparency = 1, LayoutOrder = 2, Parent = gui })
		Looks.title(title, slot, TITLE_H)
	end
	gui.Parent = head
end

local function ready(player: Player, character: Model)
	character:WaitForChild("Head", 10)
	character:WaitForChild("Humanoid", 10)
	place(player)
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("Title"):Connect(function()
		place(player)
	end)
	player:GetAttributeChangedSignal("Vip"):Connect(function()
		place(player)
	end)
	player.CharacterAdded:Connect(function(character)
		ready(player, character)
	end)
	if player.Character then
		ready(player, player.Character)
	end
end

Players.PlayerAdded:Connect(watch)
for _, player in Players:GetPlayers() do
	task.spawn(watch, player)
end

TextChatService.OnIncomingMessage = function(message: TextChatMessage)
	local props = Instance.new("TextChatMessageProperties")
	local player = message.TextSource and Players:GetPlayerByUserId(message.TextSource.UserId)
	if player then
		local tags = Looks.chatTags(player:GetAttribute("Vip") == true, Catalog.itemById[player:GetAttribute("Title") or ""])
		if tags ~= "" then
			props.PrefixText = tags .. " " .. message.PrefixText
		end
	end
	return props
end

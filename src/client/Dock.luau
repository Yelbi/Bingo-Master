-- Botones de tienda, misiones, ranking y ajustes. Salen en el menú, en el HUD y con los cartones ocultos (ahí,
-- con LOBBIES delante); MISIONES lleva un punto con lo que hay para reclamar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Ui = require(script.Parent.Ui)
local Audio = require(script.Parent.Audio)
local C, F = Ui.C, Ui.F

local Dock = {}

local BUTTONS = {
	{ window = "Shop", text = "TIENDA", icon = "cart", color = C.gold },
	{ window = "Missions", text = "MISIONES", icon = "target", color = C.lime },
	{ window = "Ranking", text = "RANKING", icon = "podium", color = C.cyan },
	{ window = "Settings", text = "AJUSTES", icon = "sliders", color = Color3.fromHex("#C9D2F5") },
}
-- LOBBIES va en dorado macizo: es el botón para viajar
local LOBBIES = { window = "Lobbies", text = "LOBBIES", icon = "globe", color = C.gold, solid = true }
-- INVITAR abre la ventana de Roblox para invitar amigos (solo en el menú de inicio)
local INVITE = { text = "INVITAR", icon = "invite", color = C.magenta, action = Ui.invite }

-- Racha diaria sin reclamar + misiones cumplidas sin reclamar.
function Dock.pending(profile: any?): number
	if not profile then
		return 0
	end
	local today = Catalog.day(math.floor(workspace:GetServerTimeNow()))
	local n = if profile.daily and profile.daily.day ~= today then 1 else 0
	if profile.missions and profile.missions.day == today then
		for _, m in profile.missions.list do
			local def = Catalog.missionById[m.id]
			if def and not m.claimed and m.progress >= def.goal then
				n += 1
			end
		end
	end
	return n
end

-- Los 4 botones (más LOBBIES el primero con `lobbies`, e INVITAR el último con `invite`) en `columns` columnas de celdas `w`×`h`, dentro de
-- `parent` (que debe medir lo justo). Con sitio, el icono (dibujado, de su color) va delante del texto; cada
-- botón lleva abajo una rayita de su color. Devuelve el marco con la cuadrícula (se le pueden añadir más).
function Dock.new(parent: GuiObject, columns: number, w: number, h: number, gap: number, textSize: number, lobbies: boolean?, invite: boolean?): Frame
	local holder = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = parent }, {
		Ui.new("UIGridLayout", {
			CellSize = UDim2.fromOffset(w, h), CellPadding = UDim2.fromOffset(gap, gap),
			FillDirectionMaxCells = columns, SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local list = table.clone(BUTTONS)
	if lobbies then
		table.insert(list, 1, LOBBIES)
	end
	if invite then
		table.insert(list, INVITE)
	end
	for i, b in list do
		local button = Ui.button({ Text = "", LayoutOrder = i, Parent = holder })
		if b.solid then
			Ui.surface(button, Color3.new(1, 1, 1), b.color:Lerp(Color3.new(1, 1, 1), 0.25), b.color:Lerp(Color3.new(0, 0, 0), 0.18), 10)
		else
			Ui.surface(button, b.color, Color3.fromHex("#2C3C90"), Color3.fromHex("#151D50"), 10)
			Ui.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.new(1, -24, 0, 2),
				BackgroundColor3 = b.color, BackgroundTransparency = 0.25, BorderSizePixel = 0, Parent = button,
			}, { Ui.round() })
		end
		local content = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = button }, {
			Ui.new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		if w >= 90 then
			Ui.icon(b.icon, textSize + 4, if b.solid then C.ink else b.color, { LayoutOrder = 1, Parent = content })
		end
		Ui.label({
			Text = b.text, TextSize = textSize, TextColor3 = if b.solid then C.ink else C.text, AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 2, Parent = content,
		})
		button.Activated:Connect(function()
			Audio.play("click")
			if b.action then
				b.action()
			else
				Ui.open(b.window)
			end
		end)
		if b.window == "Missions" then
			local dot = Ui.label({
				Text = "", FontFace = F.number, TextSize = 13, BackgroundTransparency = 0, BackgroundColor3 = C.magenta,
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(22, 22),
				Visible = false, ZIndex = 3, Parent = button,
			}, { Ui.round(), Ui.stroke(C.night, 2, 0.2) })
			Ui.onProfile(function(p)
				local n = Dock.pending(p)
				dot.Visible = n > 0
				dot.Text = tostring(n)
			end)
		end
	end
	return holder
end

return Dock

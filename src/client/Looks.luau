-- Lo que se ve de los objetos de la tienda: el sello de las casillas marcadas y el aspecto del cartón.
-- Lo usan los cartones (Hud) y las vistas previas de la tienda y del tutorial.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Bingo = require(ReplicatedStorage.Shared.Bingo)
local Ui = require(script.Parent.Ui)

local Looks = {}

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

-- Las galaxias giran despacio: un solo bucle para todos sus sellos (solo los que se ven).
local spinning: { ImageLabel } = {}
RunService.RenderStepped:Connect(function()
	if #spinning == 0 then
		return
	end
	local angle = (os.clock() * 24) % 360
	for k = #spinning, 1, -1 do
		local stamp = spinning[k]
		if not stamp.Parent then
			table.remove(spinning, k) -- el cartón se rehízo
		elseif stamp.Visible then
			stamp.Rotation = angle
		end
	end
end)

-- Sello del marcador `item` dentro de `parent`: su dibujo, casi tan grande como la casilla.
function Looks.stamp(item, parent: Instance, visible: boolean?): ImageLabel
	local stamp = Ui.image("rbxassetid://" .. item.stamp, 0.92, { Visible = visible ~= false, Parent = parent })
	if item.spin then
		table.insert(spinning, stamp)
	end
	return stamp
end

-- Color del número sobre el sello: oscuro sobre los colores claros, blanco sobre los fuertes.
function Looks.markText(item, ink: Color3): Color3
	local c = Color3.fromHex(item.color)
	local light = 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
	return if light > 0.55 then ink else WHITE
end

-- Marcador y cartón equipados (con los de inicio si el perfil no ha llegado).
function Looks.dauber(profile: any?)
	local id = profile and profile.equipped and profile.equipped.dauber
	return Catalog.itemById[id or ""] or Catalog.itemById.dauber_classic
end

function Looks.card(profile: any?)
	local id = profile and profile.equipped and profile.equipped.card
	local item = Catalog.itemById[id or ""] or Catalog.itemById.card_night
	local cell = Color3.fromHex(item.cell)
	local panel = Color3.fromHex(item.panel)
	return {
		panel = panel, cell = cell, ink = Color3.fromHex(item.ink), blank = cell:Lerp(panel, 0.14),
		fx = item.fx, -- "diamond": cristal con destellos; "xmas": borde dorado y un pino
	}
end

-- Viste el fondo de un cartón: degradado del color del tema (más claro arriba), borde de `accent` que se apaga
-- hacia abajo y un brillo fino arriba. El Diamante es de cristal: degradado turquesa, borde helado, un destello
-- que lo cruza despacio y un rombo en la esquina. El de Navidad lleva borde dorado y un pino en la esquina.
local GOLD = Color3.fromHex("#FFC53D")
function Looks.dressCard(frame: GuiObject, theme, accent: Color3, radius: number)
	local diamond, xmas = theme.fx == "diamond", theme.fx == "xmas"
	local top = if diamond then Color3.fromHex("#2A8FA8") else theme.panel:Lerp(WHITE, 0.1)
	local bottom = if diamond then Color3.fromHex("#06222E") else theme.panel:Lerp(BLACK, 0.3)
	Ui.surface(frame, if diamond then Color3.fromHex("#B8F6FF") elseif xmas then GOLD else accent, top, bottom, radius)
	if diamond then
		Ui.shine(frame, 4.5, 0.78)
		-- una gema engastada en la esquina
		Ui.gem(18, { Position = UDim2.new(1, -11, 0, -7), Parent = frame }).ZIndex = 4
	elseif xmas then
		Ui.image(Bingo.ICONS[7], 1, { Position = UDim2.new(1, -4, 0, 2), Size = UDim2.fromOffset(30, 30), ZIndex = 4, Parent = frame }) -- El Pino
	end
end

return Looks

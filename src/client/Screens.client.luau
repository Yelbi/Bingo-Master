-- Pantallas gigantes del mundo (partes con el atributo Screen, ver World.luau): cada una muestra en directo
-- su lobby: la bola, las 3 etapas con sus ganadores y lo que falta para la siguiente partida; en el pie, además, a
-- cuántos les falta 1 y quién acaba de cantar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Bingo = require(ReplicatedStorage.Shared.Bingo)
local Ui = require(script.Parent.Ui)
local C, F = Ui.C, Ui.F

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local state = ReplicatedStorage:WaitForChild("LobbyState")
local LETTERS = {
	Color3.fromHex("#2FB8FF"), Color3.fromHex("#FF2E88"), Color3.fromHex("#DFE4FF"),
	Color3.fromHex("#B6FF3B"), Color3.fromHex("#FFC53D"),
}
local W, H = 1040, 584 -- el lienzo: la gigante mide 26 × 14,6 studs; las pequeñas, lo mismo en pequeño

local infoByKey = {}
for _, info in Bingo.LOBBIES do
	infoByKey[info.key] = info
end

-- Una cara de pantalla: devuelve sus textos para rellenarlos.
local function face(part: BasePart, faceName: string, info)
	local color = Color3.fromHex(info.color)
	-- Brightness 1: por encima del umbral del Bloom (1.05) el blanco se emborrona y la bola no se lee
	local sg = Ui.new("SurfaceGui", {
		Name = "Pantalla", Adornee = part, Face = Enum.NormalId[faceName], SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(W, H), LightInfluence = 0, Brightness = 1, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = sg }, { -- blanco: el degradado multiplica este color
		Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromHex("#141C4A"), C.night) }),
	})
	Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = color, BorderSizePixel = 0, Parent = sg })
	local v = {}
	v.lobby = Ui.label({ Text = info.name, TextSize = 52, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(36, 16), Size = UDim2.fromOffset(660, 70), Parent = sg })
	v.pill = Ui.label({
		Text = "", TextSize = 30, TextColor3 = C.ink, BackgroundTransparency = 0, BackgroundColor3 = C.lime,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(W - 36, 24), Size = UDim2.fromOffset(250, 54), Parent = sg,
	}, { Ui.corner(27) })
	v.ball = Ui.new("Frame", { Position = UDim2.fromOffset(56, 116), Size = UDim2.fromOffset(300, 300), BackgroundColor3 = C.dim, Parent = sg }, { Ui.round() })
	local ballFace = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.66, 0.66), BackgroundColor3 = C.cell, Parent = v.ball,
	}, { Ui.round() })
	v.number = Ui.label({ Text = "?", FontFace = F.number, TextSize = 110, TextColor3 = C.ink, Size = UDim2.fromScale(1, 1), Parent = ballFace })
	v.picture = Ui.image("", 0.86, { Parent = ballFace })
	v.ballName = Ui.label({ Text = "", TextSize = 38, Position = UDim2.fromOffset(20, 426), Size = UDim2.fromOffset(372, 50), Parent = sg })
	-- letra grande y textos cortos: se lee desde donde se aparece, a unos 60 studs
	v.mode = Ui.label({ Text = "", TextSize = 44, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(420, 98), Size = UDim2.fromOffset(584, 56), Parent = sg })
	v.rows = {}
	for s = 1, 3 do
		local row = Ui.new("Frame", { Position = UDim2.fromOffset(420, 162 + (s - 1) * 114), Size = UDim2.fromOffset(584, 104), BackgroundColor3 = C.panel, Parent = sg }, { Ui.corner(16) })
		v.rows[s] = {
			stroke = Ui.new("UIStroke", { Color = C.lime, Thickness = 4, Transparency = 1, Parent = row }),
			title = Ui.label({ Text = "", TextSize = 40, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(20, 6), Size = UDim2.fromOffset(548, 50), Parent = row }),
			status = Ui.label({
				Text = "", FontFace = F.bodyBold, TextSize = 36, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(20, 56), Size = UDim2.fromOffset(548, 42), Parent = row,
			}),
		}
	end
	v.footer = Ui.label({
		Text = "", TextSize = 40, TextColor3 = C.lime, BackgroundTransparency = 0, BackgroundColor3 = C.panelDark,
		Position = UDim2.fromOffset(0, H - 72), Size = UDim2.fromOffset(W, 72), Parent = sg,
	})
	return sg, v
end

local screens = {} -- [BasePart] = { guis, views, folder, info, connections }

local function render(screen)
	local folder, info = screen.folder, screen.info
	local phase = folder:GetAttribute("Phase") or "idle"
	local mode = Bingo.MODES[folder:GetAttribute("Mode") or ""]
	if phase == "idle" or phase == "waiting" then
		-- antes de jugar, el modo que viene (el principal lo sortea al empezar la espera: atributo NextMode)
		mode = Bingo.MODES[folder:GetAttribute("NextMode") or info.mode or ""]
	end
	local playing = phase == "playing" or phase == "results"
	local figures = {}
	for _, s in string.split(folder:GetAttribute("Figures") or "", ",") do
		table.insert(figures, tonumber(s) or 0)
	end
	local drawn = string.split(folder:GetAttribute("Drawn") or "", ",")
	local n = if playing then tonumber(drawn[#drawn]) else nil
	local count = if n then #drawn else 0
	local stage = folder:GetAttribute("Stage") or 1
	local ok, winners = pcall(HttpService.JSONDecode, HttpService, folder:GetAttribute("Winners") or "")
	winners = if ok and typeof(winners) == "table" and playing then winners else { {}, {}, {} }
	local players = folder:GetAttribute("Players") or 0
	local fast = phase == "playing" and folder:GetAttribute("Turbo") == true

	for _, v in screen.views do
		v.pill.Text = if phase == "playing" then "EN JUEGO" elseif phase == "results" then "GANADORES" elseif phase == "waiting" then "EMPIEZA YA" else "LIBRE"
		v.pill.BackgroundColor3 = if phase == "playing" then C.lime elseif phase == "results" then C.gold elseif phase == "waiting" then C.cyan else C.panel
		v.pill.TextColor3 = if phase == "idle" then C.sub else C.ink
		v.ball.BackgroundColor3 = if n and mode and mode.balls == 75 then LETTERS[(n - 1) // 15 + 1]
			elseif n and mode and mode.balls == 80 then Color3.fromHex(Bingo.COLORS80[(n - 1) // 20 + 1])
			elseif n and mode then Color3.fromHex(mode.color)
			else C.dim
		-- en la Lotería, el dibujo de la carta (su nombre va debajo)
		local icon = n and mode and Bingo.ballIcon(mode, n)
		v.picture.Image = icon or ""
		v.number.Text = if icon then "" elseif n then tostring(n) else "?"
		local label = if n and mode then Ui.upper(Bingo.ballLabel(mode, n)) else ""
		v.ballName.Text = if label == tostring(n) then "" else label
		v.mode.Text = if not mode then "4 MODOS DE BINGO"
			elseif fast then "TURBO  ·  " .. mode.name
			else mode.name
		for s, row in v.rows do
			local st = mode and mode.stages[s]
			-- antes de empezar no se sabe qué figura saldrá: solo el tipo de etapa
			row.title.Text = if not st then "ETAPA " .. s
				elseif playing then s .. ". " .. Bingo.stageName(mode, s, figures[s])
				else s .. ". " .. (st.label or st.name)
			local names = {}
			for _, w in winners[s] or {} do
				table.insert(names, w.name)
			end
			row.status.AutoLocalize = #names == 0 -- los nombres no se traducen
			if #names > 0 then
				row.status.Text = table.concat(names, ", ")
				row.status.TextColor3 = C.gold
			elseif phase == "playing" and s == stage then
				row.status.Text = "EN JUEGO"
				row.status.TextColor3 = C.lime
			else
				row.status.Text = if phase == "results" then "Sin ganador" else "—"
				row.status.TextColor3 = C.dim
			end
			row.stroke.Transparency = if phase == "playing" and s == stage then 0 else 1
		end
	end
	-- lo que dice el pie si no hay nada más importante (lo pone tick)
	if phase == "playing" and mode then
		screen.count = (if mode.deck then "CARTA " else "BOLA ") .. count .. " DE " .. mode.balls .. "   ·   " .. players .. (if players == 1 then " JUGADOR" else " JUGADORES")
	elseif phase == "idle" then
		screen.count = "¡VEN A JUGAR! ELIGE ESTE LOBBY EN EL MENÚ"
	end
end

-- El pie: entre partidas, la cuenta atrás (cambia cada segundo); mientras se enseña a quien ganó, su canto y su
-- nombre; jugando, por qué bola va y, por turnos de 4 s, a cuántos les falta 1 (atributo Falta1).
local function tick(screen)
	local folder = screen.folder
	local phase = folder:GetAttribute("Phase")
	local near = folder:GetAttribute("Falta1") or 0
	local ok, show = pcall(HttpService.JSONDecode, HttpService, folder:GetAttribute("Showcase") or "")
	local text, color, names = screen.count or "", C.lime, false
	if phase == "waiting" or phase == "results" then
		local left = Ui.time((folder:GetAttribute("NextAt") or 0) - workspace:GetServerTimeNow())
		local nextMode = Bingo.MODES[folder:GetAttribute("NextMode") or ""]
		text = if phase == "waiting" then "LA PARTIDA EMPIEZA EN " .. left
			elseif nextMode then "SIGUIENTE: " .. nextMode.name .. "  ·  " .. left
			else "SIGUIENTE PARTIDA EN " .. left
	elseif ok and typeof(show) == "table" then
		local list = {}
		for _, w in show.winners or {} do
			table.insert(list, w.name)
		end
		text, color, names = (show.call or "") .. "  " .. table.concat(list, ", "), C.gold, true
	elseif phase == "playing" and near > 0 and os.clock() % 8 >= 4 then
		text, color = if near == 1 then "¡A 1 JUGADOR LE FALTA 1!" else "¡A " .. near .. " JUGADORES LES FALTA 1!", C.gold
	end
	for _, v in screen.views do
		v.footer.Text, v.footer.TextColor3, v.footer.AutoLocalize = text, color, not names -- los nombres no se traducen
	end
end

local function remove(part: BasePart)
	local screen = screens[part]
	if screen then
		screens[part] = nil
		for _, connection in screen.connections do
			connection:Disconnect()
		end
		for _, g in screen.guis do
			g:Destroy()
		end
	end
end

local function add(inst: Instance)
	if not inst:IsA("BasePart") or screens[inst] then
		return
	end
	local key = inst:GetAttribute("Screen")
	local info = key and infoByKey[key]
	if not info then
		return
	end
	local screen = { folder = state:WaitForChild(key), info = info, guis = {}, views = {}, connections = {} }
	for _, faceName in string.split(inst:GetAttribute("Faces") or "Front", ",") do
		local sg, v = face(inst, faceName, info)
		table.insert(screen.guis, sg)
		table.insert(screen.views, v)
	end
	screens[inst] = screen
	table.insert(screen.connections, screen.folder.AttributeChanged:Connect(function()
		render(screen)
		tick(screen)
	end))
	-- si la parte desaparece (p. ej. con streaming), su pantalla también
	table.insert(screen.connections, inst.AncestryChanged:Connect(function()
		if not inst:IsDescendantOf(workspace) then
			remove(inst)
		end
	end))
	render(screen)
	tick(screen)
end

local world = workspace:WaitForChild("Mundo")
for _, d in world:GetDescendants() do
	add(d)
end
world.DescendantAdded:Connect(add)

task.spawn(function()
	while true do
		task.wait(0.5)
		for _, screen in screens do
			tick(screen)
		end
	end
end)

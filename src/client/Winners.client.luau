-- Quién gana cada etapa.
-- 1. Al cantar alguien (Remotes.Winner) sale arriba un aviso con su avatar y lo que cantó; si cantan varios con la
--    misma bola, salen juntos. A quien canta no le sale: ya lo celebra Remotes.Celebrate.
-- 2. Unos segundos después el juego se para (atributo Showcase del lobby, ver Lobbies.server.luau): el HUD se
--    aparta, la cámara va a cada ganador y gira despacio a su alrededor, y abajo salen su avatar, su nombre y cinco
--    dibujos para reaccionar (Remotes.React). Las reacciones de todo el lobby suben flotando por la derecha, con el
--    nombre de quien las manda.
-- 3. Al acabar, la cámara vuelve a como estaba y sigue la partida.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")

local Bingo = require(ReplicatedStorage.Shared.Bingo)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Ui = require(script.Parent.Ui)
local Looks = require(script.Parent.Looks)
local Audio = require(script.Parent.Audio)
local C, F = Ui.C, Ui.F

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local state = ReplicatedStorage:WaitForChild("LobbyState")
local camera = workspace.CurrentCamera

local compact = Ui.compact
local NOTICE = 6 -- s que se queda el aviso si no llega la pausa (lo normal es que la pausa lo quite antes)
local BLEND = 1.3 -- s de cada movimiento de la cámara: ir, pasar de un ganador a otro y volver
local BACK = 0.9 -- s antes del final de la pausa en que la cámara empieza a volver

local gui, root = Ui.screen("Ganadores", playerGui)
gui.DisplayOrder = 45 -- encima de la celebración (40), debajo de los avisos (60)

local function headshot(userId: number): string
	return "rbxthumb://type=AvatarHeadShot&id=" .. userId .. "&w=150&h=150"
end

-- 1. El aviso, arriba ---------------------------------------------------------------------------------------

local AV = if compact then 48 else 60 -- avatar
local BW, BH = if compact then 460 else 560, if compact then 70 else 86
local TOP = if compact then 54 else 64 -- sobre la tira de etapas, como los avisos: los cartones quedan a la vista

local banner = Ui.new("CanvasGroup", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(Ui.W / 2, TOP), Size = UDim2.fromOffset(BW, BH),
	BackgroundTransparency = 1, Visible = false, Parent = root,
})
local card = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), Parent = banner })
Ui.surface(card, C.gold, Color3.fromHex("#22307A"), C.night, 18)
local faces = Ui.new("Frame", { Position = UDim2.fromOffset(12, (BH - AV) / 2), Size = UDim2.fromOffset(AV * 2, AV), BackgroundTransparency = 1, Parent = card })
local who = Ui.label({
	Text = "", AutoLocalize = false, TextSize = if compact then 22 else 28, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	Position = UDim2.fromOffset(0, if compact then 8 else 12), Size = UDim2.fromOffset(10, if compact then 28 else 34), Parent = card,
})
local what = Ui.label({
	Text = "", FontFace = F.bodyBold, TextSize = if compact then 15 else 18, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(0, if compact then 36 else 46), Size = UDim2.fromOffset(10, 24), Parent = card,
})

local notice = nil -- { game, stage, call, stageName, names = {}, ids = {} }
local noticeToken = 0
local function hideNotice()
	noticeToken += 1
	local mine = noticeToken
	if not banner.Visible then
		notice = nil
		return
	end
	Ui.tween(banner, { GroupTransparency = 1, Position = UDim2.fromOffset(Ui.W / 2, TOP - 16) }, 0.3)
	task.delay(0.32, function()
		if noticeToken == mine then
			banner.Visible = false
			notice = nil
		end
	end)
end

local function renderNotice()
	faces:ClearAllChildren()
	local shown = math.min(#notice.ids, 3)
	for k = 1, shown do -- hasta tres avatares, montados un poco uno sobre otro
		Ui.new("ImageLabel", {
			Image = headshot(notice.ids[k]), BackgroundColor3 = C.panel, Position = UDim2.fromOffset((k - 1) * AV * 0.62, 0),
			Size = UDim2.fromOffset(AV, AV), ZIndex = 4 - k, Parent = faces,
		}, { Ui.round(), Ui.stroke(C.gold, 2.5, 0) })
	end
	local x = 12 + AV + (shown - 1) * AV * 0.62 + 12
	who.Position = UDim2.fromOffset(x, who.Position.Y.Offset)
	what.Position = UDim2.fromOffset(x, what.Position.Y.Offset)
	who.Size = UDim2.fromOffset(BW - x - 16, who.Size.Y.Offset)
	what.Size = UDim2.fromOffset(BW - x - 16, what.Size.Y.Offset)
	local names = notice.names
	who.Text = if #names == 1 then names[1]
		elseif #names == 2 then names[1] .. " y " .. names[2]
		else names[1] .. ", " .. names[2] .. " y " .. (#names - 2) .. " más"
	what.Text = (if #names == 1 then "cantó " else "cantaron ") .. notice.call .. "  ·  ETAPA " .. tostring(notice.stage)
end

Remotes.Winner.OnClientEvent:Connect(function(news)
	if typeof(news) ~= "table" or news.userId == player.UserId then
		return -- lo tuyo ya lo celebra Remotes.Celebrate
	end
	local same = notice ~= nil and notice.game == news.game and notice.stage == news.stage
	if not same then
		notice = { game = news.game, stage = news.stage, call = news.call or "", stageName = news.stageName or "", names = {}, ids = {} }
	end
	if table.find(notice.ids, news.userId) then
		return
	end
	table.insert(notice.ids, news.userId)
	table.insert(notice.names, news.name or "")
	renderNotice()
	noticeToken += 1
	local mine = noticeToken
	if not banner.Visible or not same then
		banner.Visible = true
		banner.GroupTransparency = 1
		banner.Position = UDim2.fromOffset(Ui.W / 2, TOP - 16)
		Ui.tween(banner, { GroupTransparency = 0, Position = UDim2.fromOffset(Ui.W / 2, TOP) }, 0.35, Enum.EasingStyle.Back)
		Audio.play("notify")
	else
		Ui.pop(faces, 0, 0.85)
	end
	task.delay(NOTICE, function()
		if noticeToken == mine then
			hideNotice()
		end
	end)
end)

-- 2. La pausa: el panel de abajo con el ganador y las reacciones ----------------------------------------------

local PW, PH = if compact then 440 else 540, if compact then 88 else 108
local PAV = if compact then 64 else 82 -- avatar
local RB = if compact then 42 else 50 -- botón de reacción
local GAP = if compact then 8 else 10
local BOTTOM = Ui.H - (if compact then 12 else 22)
local TX = (PH - PAV) / 2 + PAV + 16 -- el texto, a la derecha del avatar

local panel = Ui.new("CanvasGroup", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(Ui.W / 2, BOTTOM), Size = UDim2.fromOffset(PW, PH + GAP + RB),
	BackgroundTransparency = 1, Visible = false, Parent = root,
})
local plate = Ui.new("Frame", { Size = UDim2.fromOffset(PW, PH), Parent = panel })
Ui.surface(plate, C.gold, Color3.fromHex("#22307A"), C.night, 18)
local face = Ui.new("ImageLabel", {
	BackgroundColor3 = C.panel, Position = UDim2.fromOffset((PH - PAV) / 2, (PH - PAV) / 2), Size = UDim2.fromOffset(PAV, PAV), Parent = plate,
}, { Ui.round(), Ui.stroke(C.gold, 3, 0) })
local heading = Ui.label({
	Text = "", FontFace = F.number, TextSize = if compact then 13 else 15, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(TX, if compact then 8 else 14), Size = UDim2.fromOffset(PW - TX - 76, 18), Parent = plate,
})
local counter = Ui.label({ -- «1 DE 2» cuando la etapa tiene varios ganadores
	Text = "", FontFace = F.number, TextSize = if compact then 13 else 15, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Right,
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, if compact then 8 else 14), Size = UDim2.fromOffset(56, 18), Parent = plate,
})
local winnerName = Ui.label({
	Text = "", TextSize = if compact then 26 else 32, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	Position = UDim2.fromOffset(TX, if compact then 25 else 34), Size = UDim2.fromOffset(PW - TX - 16, if compact then 30 else 38), Parent = plate,
})
-- «cantó …» y, al lado, el título que lleva (si lleva)
local saidRow = Ui.new("Frame", {
	Position = UDim2.fromOffset(TX, if compact then 54 else 72), Size = UDim2.fromOffset(PW - TX - 16, 22), BackgroundTransparency = 1, Parent = plate,
}, {
	Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local said = Ui.label({
	Text = "", FontFace = F.bodyBold, TextSize = if compact then 15 else 18, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left,
	AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22), LayoutOrder = 1, Parent = saidRow,
})
local titleSlot = Ui.new("Frame", { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), BackgroundTransparency = 1, LayoutOrder = 2, Parent = saidRow })
-- lo que queda de pausa: una línea fina que se va acortando
local FULL = UDim2.new(1, -36, 0, 3)
local timeLine = Ui.new("Frame", {
	AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 18, 1, -5), Size = FULL, BackgroundColor3 = C.gold,
	BackgroundTransparency = 0.35, BorderSizePixel = 0, Parent = plate,
}, { Ui.round() })

local row = Ui.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, PH + GAP), Size = UDim2.fromOffset(#Bingo.REACTIONS * (RB + GAP) - GAP, RB),
	BackgroundTransparency = 1, Parent = panel,
}, {
	Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local lastSent = 0
for k, reaction in Bingo.REACTIONS do
	local button = Ui.button({ Text = "", LayoutOrder = k, BackgroundColor3 = C.cell, Size = UDim2.fromOffset(RB, RB), Parent = row }, {
		Ui.round(), Ui.stroke(C.gold, 2, 0.3),
	})
	Ui.image(reaction.image, 0.78, { Parent = button })
	button.Activated:Connect(function()
		if os.clock() - lastSent < 1 then
			return -- el servidor tampoco deja más de una por segundo
		end
		lastSent = os.clock()
		Ui.pop(button, 0, 0.7)
		Remotes.React:FireServer(k)
	end)
end

local panelToken = 0
local function panelIn(seconds: number)
	panelToken += 1
	panel.Visible = true
	panel.GroupTransparency = 1
	panel.Position = UDim2.fromOffset(Ui.W / 2, BOTTOM + 20)
	Ui.tween(panel, { GroupTransparency = 0, Position = UDim2.fromOffset(Ui.W / 2, BOTTOM) }, 0.45)
	timeLine.Size = FULL
	Ui.tween(timeLine, { Size = UDim2.new(0, 0, 0, 3) }, seconds, Enum.EasingStyle.Linear)
end
local function panelOut()
	panelToken += 1
	local mine = panelToken
	Ui.tween(panel, { GroupTransparency = 1, Position = UDim2.fromOffset(Ui.W / 2, BOTTOM + 20) }, 0.35)
	task.delay(0.37, function()
		if panelToken == mine then
			panel.Visible = false
		end
	end)
end

-- 3. La cámara ---------------------------------------------------------------------------------------------
-- Va justo después de la cámara de Roblox y la sustituye. Al acabar vuelve al mismo giro de antes (siguiendo al
-- personaje si se movió) y se la devuelve: la cámara de Roblox sigue desde ahí sin saltos.

local cam = nil -- mientras la cámara es nuestra: { home, p0, from, at, target, back }
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

local function myPosition(): Vector3?
	local rootPart = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return rootPart and (rootPart :: BasePart).Position
end

local function rootOf(userId: number): BasePart?
	local p = Players:GetPlayerByUserId(userId)
	local rootPart = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	return rootPart :: BasePart?
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else Vector3.zAxis
end

-- Plano de un ganador: delante y un poco de lado, algo por encima de la cabeza, acercándose y girando despacio.
-- Mira a la cintura, así el personaje queda en la mitad de arriba y el panel de abajo no le tapa los pies.
-- Si algo sólido se mete entre la cabeza y la cámara, la cámara se pone delante.
local function shot(rootPart: BasePart, facing: Vector3, t: number): CFrame
	local head = rootPart.Position + Vector3.new(0, 1.5, 0)
	local dir = CFrame.Angles(0, math.rad(32) + t * 0.08, 0):VectorToWorldSpace(facing)
	local eye = head + dir * (12 - math.min(t, 8) * 0.3) + Vector3.new(0, 2.8, 0)
	local characters = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(characters, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = characters
	local hit = workspace:Raycast(head, eye - head, rayParams)
	if hit then
		eye = head + (eye - head).Unit * math.max(hit.Distance - 0.8, 3)
	end
	return CFrame.lookAt(eye, rootPart.Position - Vector3.new(0, 0.6, 0))
end

-- Lo que filma la cámara con un ganador (sin personaje, porque se fue o no está cargado, se queda quieta).
local function film(userId: number): () -> CFrame
	local facing, t0, last = nil, os.clock(), camera.CFrame
	return function(): CFrame
		local rootPart = rootOf(userId)
		if rootPart then
			facing = facing or flat(rootPart.CFrame.LookVector)
			last = shot(rootPart, facing, os.clock() - t0)
		end
		return last
	end
end

local function step()
	if not cam then
		return
	end
	local a = math.min((os.clock() - cam.at) / BLEND, 1)
	camera.CFrame = cam.from:Lerp(cam.target(), TweenService:GetValue(a, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut))
	if a >= 1 and cam.back then
		RunService:UnbindFromRenderStep("Ganadores")
		cam = nil
	end
end

-- La cámara va despacio de lo que se ve ahora a `target`.
local function aim(target: () -> CFrame)
	cam.from, cam.at, cam.target = camera.CFrame, os.clock(), target
end

local function takeCamera()
	if cam then
		cam.back = false -- volvía de otra pausa: sigue siendo nuestra
		return
	end
	cam = { home = camera.CFrame, p0 = myPosition(), back = false }
	aim(function()
		return cam.home
	end)
	RunService:BindToRenderStep("Ganadores", Enum.RenderPriority.Camera.Value + 1, step)
end

-- Devuelve la cámara: despacio a donde estaba, o de golpe (al cambiar de lobby, que ya mueve la cámara él).
local function giveBack(now: boolean?)
	if not cam then
		return
	elseif now then
		RunService:UnbindFromRenderStep("Ganadores")
		cam = nil
		return
	end
	local mine = cam
	aim(function()
		local p = myPosition()
		return if p and mine.p0 then mine.home + (p - mine.p0) else mine.home
	end)
	cam.back = true
end

-- 4. La pausa en marcha ------------------------------------------------------------------------------------

local current = nil -- { game, stage, ends, t0, call, stageName, winners = {{id, name}}, k }

local function showWinner(k: number)
	local w = current.winners[k]
	local n = #current.winners
	local mine = w.id == player.UserId
	face.Image = headshot(w.id)
	winnerName.Text = if mine then "Tú" else tostring(w.name)
	winnerName.AutoLocalize = mine -- los nombres no se traducen
	said.Text = (if mine then "cantaste " else "cantó ") .. current.call
	titleSlot:ClearAllChildren()
	local who = Players:GetPlayerByUserId(w.id)
	local title = who and Catalog.itemById[who:GetAttribute("Title") or ""]
	if title then
		local tag = Looks.title(title, titleSlot, if compact then 18 else 20)
		tag.AnchorPoint, tag.Position = Vector2.zero, UDim2.new()
	end
	heading.Text = "ETAPA " .. tostring(current.stage) .. "  ·  " .. Ui.upper(current.stageName)
	counter.Text = if n > 1 then k .. " DE " .. n else ""
	Ui.pop(face, 0, 0.8)
	aim(film(w.id))
end

local function stop(now: boolean?)
	if not current then
		return
	end
	current = nil
	panelOut()
	giveBack(now)
end

local function start(data)
	hideNotice()
	current = {
		game = data.game, stage = data.stage, ends = data.ends, t0 = workspace:GetServerTimeNow(),
		call = tostring(data.call or ""), stageName = tostring(data.stageName or ""), winners = data.winners, k = 0,
	}
	takeCamera()
	panelIn(data.ends - current.t0)
end

-- Cada ganador tiene su parte de la pausa; la cámara vuelve un poco antes de que siga la partida.
RunService.Heartbeat:Connect(function()
	if not current then
		return
	end
	local t = workspace:GetServerTimeNow()
	if t >= current.ends - BACK then
		stop()
		return
	end
	local n = #current.winners
	local k = math.clamp(math.floor((t - current.t0) / ((current.ends - BACK - current.t0) / n)) + 1, 1, n)
	if k ~= current.k then
		current.k = k
		showWinner(k)
	end
end)

local watching: RBXScriptConnection? = nil
local function bind()
	if watching then
		watching:Disconnect()
		watching = nil
	end
	stop(true)
	giveBack(true) -- aunque aún volviera de la pausa anterior: el viaje ya coloca la cámara
	if banner.Visible then
		hideNotice() -- el aviso del lobby anterior ya no pinta nada
	end
	local key = player:GetAttribute("Lobby")
	local folder = key and state:WaitForChild(key, 5)
	if not folder then
		return
	end
	local function check()
		local raw = folder:GetAttribute("Showcase")
		if raw == nil then
			stop()
			return
		end
		local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
		if not ok or typeof(data) ~= "table" or typeof(data.ends) ~= "number" or typeof(data.winners) ~= "table" or #data.winners == 0 then
			return
		end
		local same = current ~= nil and current.game == data.game and current.stage == data.stage
		if not same and data.ends - workspace:GetServerTimeNow() > BACK + 1 then
			start(data)
		end
	end
	watching = folder:GetAttributeChangedSignal("Showcase"):Connect(check)
	check()
end
player:GetAttributeChangedSignal("Lobby"):Connect(bind)
bind()

-- 5. Reacciones flotando: suben por la derecha meciéndose y se apagan arriba ----------------------------------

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
	Ui.image(reaction.image, 0.8, { Parent = bubble })
	Ui.label({
		Text = if info.userId == player.UserId then "Tú" else tostring(info.name or ""), AutoLocalize = info.userId == player.UserId, FontFace = F.bodyBold, TextSize = 14, TextColor3 = C.text,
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

-- Lo que se usa en la plaza, del lado de cada jugador (lo construye World.luau y lo decide
-- Attractions.server.luau): el rebote de las camas elásticas, bajar de una atracción en su andén (o del tiovivo,
-- al suelo de fuera), el botón de cada parada solo con una cabina con sitio (y el cartel con lo que falta), el
-- texto de los asientos VIP (y la tienda si no eres VIP), esconder las bolas doradas que ya encontraste, el botón
-- del regalo diario, el fotomatón, los catalejos, la meta del laberinto (y su cámara cerca) y la guerra de bolas de
-- nieve (tirar, SOLTAR y dibujar los tiros).

local CaptureService = game:GetService("CaptureService")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Rides = require(ReplicatedStorage.Shared.Rides)
local Ui = require(script.Parent.Ui)
local Audio = require(script.Parent.Audio)
local C, F = Ui.C, Ui.F

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local camera = workspace.CurrentCamera

-- MENOS EFECTOS (ajustes): sin confeti ni animaciones grandes
local function calm(): boolean
	local p = Ui.profile()
	return p ~= nil and p.settings ~= nil and p.settings.calm == true
end

-- Con streaming las piezas llegan y se van (y al volver son otras): `add` se llama con cada una que llega.
local function each(tag: string, add: (Instance) -> ())
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	for _, inst in CollectionService:GetTagged(tag) do
		task.spawn(add, inst)
	end
end

-- ── Camas elásticas ──
local lastBounce = 0
each("Trampoline", function(mat)
	if not mat:IsA("BasePart") then
		return
	end
	mat.Touched:Connect(function(hit)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and root and hit:IsDescendantOf(character) and not humanoid.SeatPart and os.clock() - lastBounce > 0.35 then
			lastBounce = os.clock()
			humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(v.X, 78, v.Z) -- unos 15 studs de alto
		end
	end)
end)

-- ── Atracciones ──

-- Al levantarse de una cabina (saltando, o porque el servidor baja a todos al llegar), al andén más cercano:
-- nadie cae del teleférico ni de la noria. Del tiovivo, al suelo de fuera de su base, por el lado en que ibas (y,
-- mientras vas montado, sus botones de montar se esconden).
local _, hintRoot = Ui.screen("Atraccion", playerGui)
local hint = Ui.label({
	Text = "Salta para bajar", FontFace = F.bodyBold, TextSize = 18, BackgroundTransparency = 0.25, BackgroundColor3 = C.night,
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -104), Size = UDim2.fromOffset(200, 34), Visible = false, Parent = hintRoot,
}, { Ui.round() })

local function watch(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	local exits: { CFrame } = {}
	local spin: Model? = nil -- el tiovivo en que vas montado
	humanoid.Seated:Connect(function(active, seat)
		local car = active and seat and seat:FindFirstAncestorWhichIsA("Model")
		local root = character:FindFirstChild("HumanoidRootPart")
		if car and car:HasTag("RideCar") then
			exits = { car:GetAttribute("Exit1"), car:GetAttribute("Exit2") } -- la noria solo tiene Exit1
		elseif car and car:HasTag("Carousel") then
			spin = car
		elseif not active and spin and root and root:IsA("BasePart") then
			local center = spin:GetPivot().Position
			local out = ((root.Position - center) * Vector3.new(1, 0, 1)).Unit
			local spot = center + out * spin:GetAttribute("ExitRadius") + Vector3.new(0, 2.5, 0)
			spin = nil
			task.defer(character.PivotTo, character, CFrame.lookAt(spot, spot + out))
		elseif not active and exits[1] then
			local best = exits[1]
			for _, e in exits do
				if root and (e.Position - root.Position).Magnitude < (best.Position - root.Position).Magnitude then
					best = e
				end
			end
			exits = {}
			task.defer(character.PivotTo, character, best)
		else
			exits, spin = {}, nil
		end
		hint.Visible = exits[1] ~= nil or spin ~= nil
		for _, box in CollectionService:GetTagged("CarouselStop") do
			local prompt = box:FindFirstChildOfClass("ProximityPrompt")
			if prompt then
				prompt.Enabled = spin == nil
			end
		end
	end)
end
player.CharacterAdded:Connect(watch)
if player.Character then
	task.spawn(watch, player.Character)
end

local function freeSeat(car: Instance): boolean
	for _, d in car:GetDescendants() do
		if d:IsA("Seat") and not d.Occupant then
			return true
		end
	end
	return false
end

-- Cada parada: su botón solo sale con una cabina con sitio en ella; su cartel dice cuándo sale o cuándo llega.
task.spawn(function()
	while true do
		task.wait(0.25)
		local t = Rides.now()
		local byRide: { [string]: { Instance } } = {}
		for _, m in CollectionService:GetTagged("RideCar") do
			local name = m:GetAttribute("Ride")
			byRide[name] = byRide[name] or {}
			table.insert(byRide[name], m)
		end
		-- ¿hay cabina con sitio?, segundos para que salga la que está y para que llegue la próxima
		local function stopState(box: Instance): (boolean, number?, number)
			local stop = box:GetAttribute("Stop")
			local ready, leaves, arrives = false, nil, math.huge
			for _, m in byRide[box:GetAttribute("Ride")] or {} do
				local c = Rides.read(m)
				local here
				if c.kind == "wheel" then
					here = math.abs(Rides.fromBottom(c, t)) * c.radius < 6
				else
					local _, at, left = Rides.shuttle(c, t)
					here = at == stop
					if here then
						leaves = left
					else
						arrives = math.min(arrives, Rides.untilStop(c, t, stop))
					end
				end
				ready = ready or (here and freeSeat(m))
			end
			return ready, leaves, arrives
		end
		for _, box in CollectionService:GetTagged("RideStop") do
			local prompt = box:FindFirstChildOfClass("ProximityPrompt")
			if prompt then
				prompt.Enabled = (stopState(box))
			end
		end
		for _, board in CollectionService:GetTagged("RideSign") do
			local _, leaves, arrives = stopState(board)
			local text = if leaves
				then string.format("SALE EN %d s", math.ceil(leaves))
				elseif arrives < math.huge then string.format("LLEGA EN %d s", math.ceil(arrives))
				else ""
			for _, gui in board:GetChildren() do
				local label = gui:FindFirstChild("Texto")
				if label and label:IsA("TextLabel") then
					label.Text = text
				end
			end
		end
	end
end)

-- ── Asientos VIP ──
local function vipLabel(seat: Instance)
	local prompt = seat:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.ActionText = if Ui.hasPass(Ui.profile(), "vip") then "Sentarse" else "Solo VIP"
	end
end
each("VipSeat", vipLabel)
Ui.onProfile(function()
	for _, seat in CollectionService:GetTagged("VipSeat") do
		vipLabel(seat)
	end
end)

-- ── Bolas doradas: las que ya encontraste no se ven ──
local function golden(ball: Instance)
	if not ball:IsA("BasePart") then
		return
	end
	local p = Ui.profile()
	local got = p ~= nil and typeof(p.found) == "table" and p.found["g" .. tostring(ball:GetAttribute("GoldenBall"))] == true
	ball.Transparency = if got then 1 else 0
	for _, e in ball:GetChildren() do
		if e:IsA("ParticleEmitter") then
			e.Enabled = not got
		end
	end
end
each("GoldenBall", golden)
Ui.onProfile(function()
	for _, ball in CollectionService:GetTagged("GoldenBall") do
		golden(ball)
	end
end)

-- ── Regalo diario: el botón dice si ya lo abriste hoy ──
local function giftLabel(box: Instance)
	local prompt = box:FindFirstChildOfClass("ProximityPrompt")
	local p = Ui.profile()
	if prompt then
		prompt.ActionText = if p and p.daily and p.daily.day == Catalog.day() then "Vuelve mañana" else "Abrir"
	end
end
each("DailyGift", giftLabel)
Ui.onProfile(function()
	for _, box in CollectionService:GetTagged("DailyGift") do
		giftLabel(box)
	end
end)

-- ── La cámara prestada (fotomatón y catalejos) ──
-- Mientras dura `run`, la cámara se queda quieta en `view`; luego vuelve a seguir al personaje como estaba.
local busy = false
local function borrowCamera(view: CFrame, fov: number, run: () -> ())
	busy = true
	local oldType, oldFov = camera.CameraType, camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame, camera.FieldOfView = view, fov
	local ok, err = pcall(run)
	camera.CameraType, camera.FieldOfView = oldType, oldFov
	busy = false
	if not ok then
		warn("Cámara prestada:", err)
	end
end

-- Fotomatón: tu personaje sube a la tarima mirando a la cámara del trípode y la tuya se pone en ella; cuenta
-- 3-2-1 con la interfaz escondida y saca la foto (CaptureService, sin interfaz). Luego se puede guardar en el
-- dispositivo (Roblox pregunta antes); mientras, la cámara sigue en el fotomatón. Sin COMPARTIR: compartir lo que se
-- captura en el juego cuenta en la clasificación de contenido.
local photoGui, photoRoot = Ui.screen("Fotomaton", playerGui)
photoGui.DisplayOrder = 70
local countLabel = Ui.label({
	Text = "", FontFace = F.number, TextSize = 120, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4),
	Size = UDim2.fromOffset(240, 160), Visible = false, Parent = photoRoot,
}, { Ui.new("UIStroke", { Color = C.night, Thickness = 4 }) }) -- contorno de la cifra (Ui.stroke haría un recuadro)
local photoPanel = Ui.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -36), Size = UDim2.fromOffset(355, 118),
	BackgroundColor3 = C.night, BackgroundTransparency = 0.08, Visible = false, Parent = photoRoot,
}, { Ui.corner(16), Ui.stroke(C.gold, 1.5, 0.4) })
Ui.label({ Text = "¡FOTO HECHA!", TextSize = 26, TextColor3 = C.gold, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 36), Parent = photoPanel })
local photo: any = nil -- la última foto (un Capture)
local photoButtons = {}
for i, spec in { { "GUARDAR", C.lime }, { "LISTO", C.panel } } do
	photoButtons[i] = Ui.button({
		Text = spec[1], TextSize = 20, BackgroundColor3 = spec[2], TextColor3 = if i == 2 then C.text else C.ink,
		Position = UDim2.fromOffset(20 + (i - 1) * 165, 54), Size = UDim2.fromOffset(150, 48), Parent = photoPanel,
	}, { Ui.corner(12) })
end
photoButtons[1].Activated:Connect(function()
	if photo then
		pcall(CaptureService.PromptSaveCapturesToGallery, CaptureService, { photo }, function() end)
	end
end)
photoButtons[2].Activated:Connect(function()
	photoPanel.Visible = false
end)

local function takePhoto(stage: BasePart)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local view = stage:GetAttribute("Camera")
	if busy or not (character and humanoid and root and root:IsA("BasePart")) or humanoid.SeatPart or typeof(view) ~= "CFrame" then
		return
	end
	-- de pie en el centro de la tarima (un cilindro de World: su altura va en X), de cara a la cámara
	local spot = stage.Position + Vector3.new(0, stage.Size.X / 2 + humanoid.HipHeight + root.Size.Y / 2, 0)
	character:PivotTo(CFrame.lookAt(spot, Vector3.new(view.Position.X, spot.Y, view.Position.Z)))
	-- un poco hacia arriba y en gran angular: de los pies al cartel
	borrowCamera(view * CFrame.Angles(math.rad(6), 0, 0), 70, function()
		local hidden = {}
		for _ = 1, 2 do -- dos pasadas: la barra de arriba vuelve sola al esconder el HUD (TopBar)
			for _, g in playerGui:GetChildren() do
				if g:IsA("ScreenGui") and g.Enabled and g ~= photoGui then
					g.Enabled = false
					table.insert(hidden, g)
				end
			end
			task.wait()
		end
		countLabel.Visible = true
		for n = 3, 1, -1 do
			countLabel.Text = tostring(n)
			Ui.pop(countLabel, 0, 0.6)
			Audio.play("mark")
			-- el saludo de /e wave: Humanoid:PlayEmote solo conoce los emotes que lleva el avatar
			local animate = character:FindFirstChild("Animate")
			local emote = if n == 1 and animate then animate:FindFirstChild("PlayEmote") else nil
			if emote and emote:IsA("BindableFunction") then
				pcall(emote.Invoke, emote, "wave")
			end
			task.wait(0.9)
		end
		countLabel.Visible = false
		photo = nil
		local done = false
		local ok = pcall(CaptureService.TakeScreenshotCaptureAsync, CaptureService, function(result, capture)
			photo = if result == Enum.ScreenshotCaptureResult.Success then capture else nil
			done = true
		end)
		local deadline = os.clock() + 5
		while ok and not done and os.clock() < deadline do
			task.wait()
		end
		if photo then -- la interfaz sigue escondida: se ve lo que salió en la foto
			Audio.play("open")
			photoPanel.Visible = true
			Ui.pop(photoPanel, 0, 0.85)
			local closeAt = os.clock() + 45
			while photoPanel.Visible and os.clock() < closeAt do
				task.wait(0.2)
			end
			photoPanel.Visible = false
		end
		for _, g in hidden do
			g.Enabled = true
		end
		if not photo then
			Ui.toast("No se ha podido hacer la foto", C.gold)
		end
	end)
end

-- Catalejo: unos segundos mirando de cerca lo que apunta (atributo Look); si queda lejos, se pide que llegue.
local function lookThrough(tube: BasePart)
	local target = tube:GetAttribute("Look")
	if busy or typeof(target) ~= "Vector3" then
		return
	end
	task.spawn(pcall, player.RequestStreamAroundAsync, player, target, 3)
	borrowCamera(CFrame.lookAt(tube.Position, target) * CFrame.new(0, 0, -3), 40, function()
		-- de lejos, la bruma lo tapa todo: por el catalejo se ve con menos (y sin nieve delante, ver Ambient)
		local air = Lighting:FindFirstChildOfClass("Atmosphere")
		local density = air and air.Density
		if air and density then
			air.Density = math.min(density, 0.1)
		end
		Ui.tween(camera, { FieldOfView = 14 }, 1.2, Enum.EasingStyle.Sine)
		task.wait(7)
		if air and density then
			air.Density = density
		end
	end)
end

-- Los botones que se resuelven aquí: un asiento VIP sin el pase (lleva a la pestaña VIP de la tienda), el
-- fotomatón y los catalejos.
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local holder = prompt.Parent
	if not holder then
		return
	elseif holder:HasTag("VipSeat") and not Ui.hasPass(Ui.profile(), "vip") then
		Ui.toast("Este asiento es solo para VIP", C.gold)
		local shop = playerGui:FindFirstChild("Shop")
		if shop and shop:IsA("ScreenGui") and not shop.Enabled then
			shop:SetAttribute("Tab", "vip")
			Ui.open("Shop")
		end
	elseif holder:IsA("BasePart") and holder:HasTag("PhotoBooth") then
		takePhoto(holder)
	elseif holder:IsA("BasePart") and holder:HasTag("Telescope") then
		lookThrough(holder)
	end
end)

-- ── Meta del laberinto: llegar a la copa lo celebra (solo para ti) ──
local lastGoal = 0
each("MazeGoal", function(goal)
	if not goal:IsA("BasePart") then
		return
	end
	goal.Touched:Connect(function(hit)
		local character = player.Character
		if not character or not hit:IsDescendantOf(character) or os.clock() - lastGoal < 30 then
			return
		end
		lastGoal = os.clock()
		Audio.play("win")
		Ui.toast("¡Has llegado al centro del laberinto!", C.lime)
		if not calm() then
			local sparks = Instance.new("ParticleEmitter")
			sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			sparks.Color = ColorSequence.new(C.gold)
			sparks.Size = NumberSequence.new(0.8, 0)
			sparks.Speed = NumberRange.new(14, 22)
			sparks.SpreadAngle = Vector2.new(50, 50)
			sparks.EmissionDirection = Enum.NormalId.Top
			sparks.Acceleration = Vector3.new(0, -20, 0)
			sparks.Lifetime = NumberRange.new(1.2, 1.8)
			sparks.LightEmission = 0.3
			sparks.Rate = 0
			sparks.Parent = goal
			sparks:Emit(45)
			Debris:AddItem(sparks, 2)
		end
	end)
end)

-- Dentro del laberinto la cámara no se aleja más de MAZE_ZOOM: desde arriba se vería el camino (con setos de 10,
-- a 8 del avatar apenas se asoma por encima). Al salir, la de siempre.
local MAZE_ZOOM = 8
task.spawn(function()
	local inside = false
	while true do
		task.wait(0.3)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local now = false
		if root and root:IsA("BasePart") then
			for _, goal in CollectionService:GetTagged("MazeGoal") do
				local half, rel = goal:GetAttribute("Half"), root.Position - (goal :: BasePart).Position
				now = now or (typeof(half) == "number" and math.abs(rel.X) < half and math.abs(rel.Z) < half and math.abs(rel.Y) < 20)
			end
		end
		if now ~= inside then
			inside = now
			player.CameraMaxZoomDistance = if inside then MAZE_ZOOM else StarterPlayer.CameraMaxZoomDistance
		end
	end
end)

-- ── Guerra de bolas de nieve ──
-- Con las bolas en la mano (las da un montón de nieve), cada clic o toque tira una hacia donde apuntas: el
-- servidor la comprueba y calcula su parábola. Abajo, cuántas quedan y SOLTAR (la mochila de Roblox está oculta).
-- Todos los tiros, también los de los demás, se dibujan aquí; a quien le da, escarcha en la pantalla.
local mouse = player:GetMouse()
local snowGui, snowRoot = Ui.screen("BolasDeNieve", playerGui)
local frost = Ui.new("Frame", {
	Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#E6F2FF"), BackgroundTransparency = 1, BorderSizePixel = 0, Parent = snowGui,
}, {
	Ui.new("UIGradient", { -- más escarcha arriba y abajo que en el centro
		Rotation = 90,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(1, 0) }),
	}),
})
local snowBar = Ui.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -150), Size = UDim2.fromOffset(330, 52),
	BackgroundColor3 = C.night, BackgroundTransparency = 0.15, Visible = false, Parent = snowRoot,
}, { Ui.corner(12), Ui.stroke(C.cyan, 1.5, 0.5) })
local snowLeft = Ui.label({
	Text = "", TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -150, 1, 0), Parent = snowBar,
})
local dropButton = Ui.button({
	Text = "SOLTAR", TextSize = 18, BackgroundColor3 = C.panel, TextColor3 = C.text,
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(120, 38), Parent = snowBar,
}, { Ui.corner(10) })
dropButton.Activated:Connect(function()
	Remotes.Snowball:FireServer("drop")
end)

local function snowTool(): Tool?
	local character = player.Character
	local tool = character and character:FindFirstChild("BolasDeNieve")
	return if tool and tool:IsA("Tool") then tool else nil
end
local throwAt = 0
local hooked: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function hookSnow(tool: Instance)
	if not tool:IsA("Tool") or tool.Name ~= "BolasDeNieve" or hooked[tool] then
		return
	end
	hooked[tool] = true
	Ui.toast("Haz clic o toca donde quieras tirar la bola", C.cyan)
	tool.Activated:Connect(function()
		if os.clock() - throwAt >= 0.35 then -- lo mismo que espera el servidor entre tiro y tiro
			throwAt = os.clock()
			Remotes.Snowball:FireServer(mouse.Hit.Position)
		end
	end)
end
local function watchTools(character: Model)
	character.ChildAdded:Connect(hookSnow)
	for _, child in character:GetChildren() do
		hookSnow(child)
	end
end
player.CharacterAdded:Connect(watchTools)
if player.Character then
	watchTools(player.Character)
end
task.spawn(function()
	while true do
		local tool = snowTool()
		snowBar.Visible = tool ~= nil
		if tool then
			local n = tool:GetAttribute("Count") or 0
			snowLeft.Text = if n == 1 then "QUEDA 1 BOLA" else "QUEDAN " .. n .. " BOLAS"
		end
		task.wait(0.2)
	end
end)

local flying = Instance.new("Folder")
flying.Name = "BolasDeNieve"
flying.Parent = workspace
Remotes.Snowball.OnClientEvent:Connect(function(thrower: Player, origin: Vector3, velocity: Vector3, hitAt: Vector3, hitTime: number, victim: Player?)
	local ball = Instance.new("Part")
	ball.Shape, ball.Size, ball.Material, ball.Color = Enum.PartType.Ball, Vector3.new(1.1, 1.1, 1.1), Enum.Material.Snow, Color3.fromHex("#F4F7FB")
	ball.Anchored, ball.CanCollide, ball.CanQuery, ball.CanTouch, ball.CastShadow = true, false, false, false, false
	ball.Position = origin
	ball.Parent = flying
	local g, start = workspace.Gravity, os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = math.min(os.clock() - start, hitTime)
		ball.Position = origin + velocity * t - Vector3.new(0, 0.5 * g * t * t, 0)
		if t < hitTime then
			return
		end
		connection:Disconnect()
		-- el golpe: un puñado de nieve que se deshace
		ball.Position, ball.Transparency = hitAt, 1
		local puff = Instance.new("ParticleEmitter")
		puff.Texture = "rbxasset://textures/particles/smoke_main.dds"
		puff.Color = ColorSequence.new(Color3.new(1, 1, 1))
		puff.Size = NumberSequence.new(0.9, 0.2)
		puff.Transparency = NumberSequence.new(0.1, 1)
		puff.Speed = NumberRange.new(5, 10)
		puff.SpreadAngle = Vector2.new(180, 180)
		puff.Lifetime = NumberRange.new(0.35, 0.6)
		puff.Acceleration = Vector3.new(0, -25, 0)
		puff.Rate = 0
		puff.Parent = ball
		puff:Emit(14)
		Debris:AddItem(ball, 1)
		if victim == player then
			Audio.play("pop")
			frost.BackgroundTransparency = if calm() then 0.7 else 0.35
			Ui.tween(frost, { BackgroundTransparency = 1 }, 1.6)
			Ui.toast("¡Bola de nieve de " .. thrower.DisplayName .. "!", C.cyan)
		elseif victim and thrower == player then
			Ui.toast("¡Le has dado a " .. victim.DisplayName .. "!", C.cyan)
		end
	end)
end)

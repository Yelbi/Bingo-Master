-- Lo que se usa en la plaza (lo construye World.luau): subir a la noria, al teleférico y a la barca con el botón
-- de la parada (y bajar al llegar), montar en el tiovivo, los asientos VIP y el trono, las bolas doradas
-- escondidas, los balones y el marcador del campo, los viajes de la ventana LOBBIES, el regalo diario, la fuente
-- de los deseos, el cartón gigante, el podio de la semana y la guerra de bolas de nieve.
-- Las cabinas solo se mueven en los clientes, con la hora del servidor (Rides.luau): aquí se hacen las mismas
-- cuentas para saber cuál está en la parada. Botones, carteles y rebotes de cada jugador: Attractions.client.luau.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Rides = require(ReplicatedStorage.Shared.Rides)
local World = require(script.Parent.World) -- además, así el mundo ya está construido
local Economy = require(script.Parent.Economy)
local Profiles = require(script.Parent.Profiles)
local Analytics = require(script.Parent.Analytics)
local Remotes = ReplicatedStorage.Remotes

local function notify(player: Player, text: string)
	Remotes.Notify:FireClient(player, text)
end

-- El humanoide y la raíz del personaje, si está vivo.
local function body(player: Player): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return humanoid, root
	end
	return nil, nil
end

-- ── Atracciones ──

type Car = { model: Model, ride: any, seats: { Seat } }
local cars: { [string]: { Car } } = {} -- por atracción (atributo Ride)
for _, m in CollectionService:GetTagged("RideCar") do
	local seats = {}
	for _, d in m:GetDescendants() do
		if d:IsA("Seat") then
			table.insert(seats, d)
		end
	end
	local name = m:GetAttribute("Ride")
	cars[name] = cars[name] or {}
	table.insert(cars[name], { model = m, ride = Rides.read(m), seats = seats })
end

-- El humanoide y la raíz de quien pulsa el botón de una parada, si puede subir: sin pulsar dos veces en un
-- segundo, de pie y cerca de la parada.
local lastBoard: { [Player]: number } = {}
local function boarding(player: Player, box: BasePart): (Humanoid?, BasePart?)
	if os.clock() - (lastBoard[player] or 0) < 1 then
		return nil, nil
	end
	lastBoard[player] = os.clock()
	local humanoid, root = body(player)
	if not humanoid or not root or humanoid.SeatPart or (root.Position - box.Position).Magnitude > 18 then
		return nil, nil
	end
	return humanoid, root
end

-- Sube al jugador a la cabina con sitio que está en la parada (en la noria, la más cercana a la de abajo).
local function board(player: Player, box: BasePart)
	local humanoid = boarding(player, box)
	if not humanoid then
		return
	end
	local stop, t = box:GetAttribute("Stop"), Rides.now()
	local pick: Seat?, closest, wait = nil, math.huge, math.huge
	for _, car in cars[box:GetAttribute("Ride")] or {} do
		local c, off = car.ride, math.huge -- off: studs de la cabina a la parada
		if c.kind == "wheel" then
			local d = math.abs(Rides.fromBottom(c, t)) * c.radius
			if d < 9 then -- el cliente enseña el botón a menos de 6: margen para la latencia
				off = d
			end
		else
			wait = math.min(wait, Rides.untilStop(c, t, stop))
			if select(2, Rides.shuttle(c, t)) == stop then
				off = 0
			end
		end
		if off < closest then
			for _, seat in car.seats do
				if not seat.Occupant then
					pick, closest = seat, off
					break
				end
			end
		end
	end
	if pick then
		pick:Sit(humanoid)
	elseif wait > 0 and wait < math.huge then
		notify(player, string.format("La cabina llega en %d s", math.ceil(wait)))
	else
		notify(player, "Va llena: espera a la siguiente cabina")
	end
end
for _, box in CollectionService:GetTagged("RideStop") do
	local prompt = box:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Triggered:Connect(function(player)
			board(player, box)
		end)
	end
end

-- El tiovivo gira en cada cliente con la hora del servidor (Ambient, etiqueta Spin); aquí no se mueve. El botón de
-- sus postes sienta al jugador en el caballito libre que, en ese momento, le queda más cerca.
local function mount(player: Player, box: BasePart)
	local humanoid, root = boarding(player, box)
	if not humanoid or not root then
		return
	end
	local pick: Seat?, closest = nil, math.huge
	for _, m in CollectionService:GetTagged("Carousel") do
		local base = m:GetPivot()
		local turn = base * CFrame.fromAxisAngle(m:GetAttribute("Axis"), Rides.turn(m:GetAttribute("Speed"), Rides.now())) * base:Inverse()
		for _, seat in m:GetDescendants() do
			if seat:IsA("Seat") and not seat.Occupant then
				local d = ((turn * seat.CFrame).Position - root.Position).Magnitude
				if d < closest then
					pick, closest = seat, d
				end
			end
		end
	end
	if pick then
		pick:Sit(humanoid)
	else
		notify(player, "Va lleno: espera a que se baje alguien")
	end
end
for _, box in CollectionService:GetTagged("CarouselStop") do
	local prompt = box:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Triggered:Connect(function(player)
			mount(player, box)
		end)
	end
end

-- Al llegar a una parada, el teleférico y la barca bajan a todos al andén (Exit1 o Exit2 de la cabina). En el
-- servidor la cabina no se mueve: quien va sentado está, para él, donde se construyó.
task.spawn(function()
	local docked: { [Model]: number? } = {}
	while true do
		task.wait(0.2)
		local t = Rides.now()
		for _, list in cars do
			for _, car in list do
				if car.ride.kind == "shuttle" then
					local _, at = Rides.shuttle(car.ride, t)
					if at and at ~= docked[car.model] then
						for _, seat in car.seats do
							local player = seat.Occupant and Players:GetPlayerFromCharacter(seat.Occupant.Parent)
							if player then
								task.spawn(World.place, player, car.model:GetAttribute("Exit" .. at))
							end
						end
					end
					docked[car.model] = at
				end
			end
		end
	end
end)

-- ── Asientos VIP ──
-- No se sientan al tocarlos: con su botón, y solo con el pase. Ocupados, el botón se esconde.
for _, seat in CollectionService:GetTagged("VipSeat") do
	local prompt = seat:FindFirstChildOfClass("ProximityPrompt")
	if not (seat:IsA("Seat") and prompt) then
		continue
	end
	local function sync()
		prompt.Enabled = seat.Occupant == nil
	end
	seat:GetPropertyChangedSignal("Occupant"):Connect(sync)
	sync()
	prompt.Triggered:Connect(function(player)
		local humanoid, root = body(player)
		if humanoid and root and not humanoid.SeatPart and not seat.Occupant and Economy.hasPass(player, "vip") and (root.Position - seat.Position).Magnitude < 14 then
			seat:Sit(humanoid)
		end
	end)
end

-- ── Bolas doradas ──
-- Cada lunes (UTC) cambian de sitio (World.placeGolden) y se pueden buscar otra vez (el perfil guarda las de la
-- semana). La primera vez que alguien toca cada una: monedas, y un premio y una insignia al encontrarlas todas.
-- No pasan por Economy.reward: no son de jugar, así que ni multiplican ni cuentan para el ranking.
local function onGolden(ball: Instance)
	if not ball:IsA("BasePart") then
		return
	end
	local id = "g" .. tostring(ball:GetAttribute("GoldenBall"))
	ball.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		local data = player and Profiles.get(player)
		if not player or not data or data.found[id] or data.goldWeek ~= Catalog.week() then
			return
		end
		local total, count, given, balance = World.GOLDEN, 0, 0, 0
		Profiles.update(player, function(d)
			d.found[id] = true
			for _ in d.found do
				count += 1
			end
			given = Catalog.GOLDEN_COINS + (if count == total then Catalog.GOLDEN_BONUS else 0)
			d.coins += given
			if count == total then
				d.stats.golden += 1 -- semanas con todas: dan el título Cazatesoros (Economy.earnTitles)
			end
			balance = d.coins
		end)
		Analytics.economy(player, true, "Monedas", given, balance, Enum.AnalyticsEconomyTransactionType.Gameplay, "BolaDorada")
		if count == total then
			Economy.badge(player, "golden")
			Economy.earnTitles(player)
		end
		notify(
			player,
			if count == total
				then string.format("¡Encontraste las %d bolas doradas de la semana! +%d monedas", total, given)
				else string.format("¡Bola dorada! %d de %d · +%d monedas", count, total, given)
		)
	end)
end
CollectionService:GetInstanceAddedSignal("GoldenBall"):Connect(onGolden)
task.spawn(function()
	local week = nil
	while true do
		if Catalog.week() ~= week then
			week = Catalog.week()
			World.placeGolden(week)
		end
		task.wait(30)
	end
end)

-- A todos los que están a menos de `radius` de `at`.
local function notifyNear(at: Vector3, radius: number, text: string)
	for _, player in Players:GetPlayers() do
		local _, root = body(player)
		if root and (root.Position - at).Magnitude < radius then
			notify(player, text)
		end
	end
end

-- ── Balones del campo y bolas de la piscina ──
-- Son del servidor (su física la lleva él): al tocarlos con el cuerpo salen disparados hacia donde vas (chut), y así
-- el chut se aplica siempre y todos lo ven igual. Si se escapan (más allá de su atributo Range) o caen, vuelven a su
-- sitio; si un balón entra en una portería (sensor con la etiqueta Goal), gol para el equipo del atributo Team: el
-- marcador lo cuenta (a 10 goles gana uno y vuelve a 0-0; tras 15 minutos sin goles, también) y el balón, al centro.
local function reset(ball: BasePart)
	ball.AssemblyLinearVelocity, ball.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	ball.CFrame = CFrame.new(ball:GetAttribute("Home"))
end

-- Chut: velocidad del balón en `ball` tocado por el cuerpo en `root` (mirando a `look`, andando hacia `move`, a `run`
-- studs/s): sale desde el cuerpo y hacia donde vas, más fuerte cuanto más corres y un poco por el aire; las bolas de
-- la piscina (pit), más suave. nil si no hay hacia dónde.
local function kickVelocity(ball: Vector3, root: Vector3, look: Vector3, move: Vector3, run: number, pit: boolean): Vector3?
	local flat = (ball - root) * Vector3.new(1, 0, 1)
	local dir = (if flat.Magnitude > 0.1 then flat.Unit else look * Vector3.new(1, 0, 1)) + move * Vector3.new(1, 0, 1)
	if dir.Magnitude < 0.1 then
		return nil
	end
	local speed = if pit then math.min(10 + run * 0.6, 22) else math.min(24 + run * 1.3, 52)
	return dir.Unit * speed + Vector3.new(0, if pit then 6 else 10, 0)
end

-- Autocomprobación en Studio del chut: corriendo (16) hacia un balón que tienes delante sale recto y fuerte; parado,
-- flojo; si lo tocas de lado mientras corres hacia delante, sale en diagonal; una bola de la piscina va más despacio.
if RunService:IsStudio() then
	local fwd = Vector3.new(0, 0, -1)
	local v = kickVelocity(Vector3.new(0, 1, -2), Vector3.zero, fwd, fwd, 16, false)
	assert(v and math.abs(v.X) < 1e-6 and math.abs(v.Z + 44.8) < 1e-6 and v.Y == 10, "Chut: recto y fuerte")
	local still = kickVelocity(Vector3.new(0, 1, -2), Vector3.zero, fwd, Vector3.zero, 0, false)
	assert(still and math.abs(still.Z + 24) < 1e-6, "Chut: parado, flojo")
	local side = kickVelocity(Vector3.new(2, 1, 0), Vector3.zero, fwd, fwd, 16, false)
	assert(side and side.X > 0 and side.Z < 0 and math.abs(side.X + side.Z) < 1e-6, "Chut: en diagonal")
	local pit = kickVelocity(Vector3.new(0, 1, -2), Vector3.zero, fwd, fwd, 16, true)
	assert(pit and (pit * Vector3.new(1, 0, 1)).Magnitude < 22.01 and pit.Y == 6, "Chut: bola de la piscina")
	assert(kickVelocity(Vector3.new(0, 1, 0), Vector3.zero, Vector3.zero, Vector3.zero, 0, false) == nil, "Chut: sin dirección")
end

local score, lastGoal = { AZUL = 0, ROJO = 0 }, os.clock()
local function showScore()
	for _, board in CollectionService:GetTagged("Scoreboard") do
		local gui = board:FindFirstChild("Marcador")
		if gui then
			gui.Azul.Text, gui.Rojo.Text = tostring(score.AZUL), tostring(score.ROJO)
		end
	end
end
showScore()

task.spawn(function()
	local balls, goals = CollectionService:GetTagged("KickBall"), CollectionService:GetTagged("Goal")
	local cooling: { [Instance]: number } = {}
	local kicked: { [Instance]: number } = {}
	for _, ball in balls do
		pcall(ball.SetNetworkOwner, ball, nil)
		ball.Touched:Connect(function(hit)
			local character = hit:FindFirstAncestorOfClass("Model")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = humanoid and humanoid.RootPart
			if not root or humanoid.Sit or humanoid.Health <= 0 or not Players:GetPlayerFromCharacter(character) then
				return
			elseif os.clock() - (kicked[ball] or 0) < 0.3 then
				return -- un toque, un chut (Touched salta muchas veces mientras se rozan)
			end
			local run = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
			local pit = (ball:GetAttribute("Range") or 150) < 150
			local v = kickVelocity(ball.Position, root.Position, root.CFrame.LookVector, humanoid.MoveDirection, run, pit)
			if v then
				kicked[ball] = os.clock()
				ball.AssemblyLinearVelocity = v
			end
		end)
	end
	local tidy = os.clock()
	while true do
		task.wait(0.15)
		-- cada minuto y medio, las bolas de la piscina que se quedaron quietas lejos de su sitio vuelven solas
		local sweep = os.clock() - tidy > 90
		if sweep then
			tidy = os.clock()
		end
		for _, ball in balls do
			local home, p = ball:GetAttribute("Home"), ball.Position
			local range = ball:GetAttribute("Range") or 150
			local away = (p - home).Magnitude
			if away > range or p.Y < home.Y - 40 or (sweep and range < 150 and away > range / 2 and ball.AssemblyLinearVelocity.Magnitude < 1) then
				reset(ball)
			elseif os.clock() > (cooling[ball] or 0) then
				for _, g in goals do
					local o, half = g.CFrame:PointToObjectSpace(p), g.Size / 2
					if math.abs(o.X) < half.X and math.abs(o.Y) < half.Y and math.abs(o.Z) < half.Z then
						cooling[ball] = os.clock() + 4
						local team = if g:GetAttribute("Team") == "ROJO" then "ROJO" else "AZUL"
						if os.clock() - lastGoal > 15 * 60 then
							score.AZUL, score.ROJO = 0, 0
						end
						lastGoal = os.clock()
						score[team] += 1
						showScore()
						if score[team] >= 10 then
							notifyNear(p, 140, string.format("¡GOOOL! El equipo %s gana %d a %d", team, score[team], if team == "AZUL" then score.ROJO else score.AZUL))
							task.delay(6, function()
								score.AZUL, score.ROJO = 0, 0
								showScore()
							end)
						else
							notifyNear(p, 140, string.format("¡GOOOL del equipo %s! AZUL %d - %d ROJO", team, score.AZUL, score.ROJO))
						end
						task.delay(2, reset, ball)
						break
					end
				end
			end
		end
	end
end)

-- ── Viajes por la plaza ──
-- La ventana LOBBIES lleva a cada sitio de Bingo.ZONES (World.zoneSpot), solo desde el lobby principal.
local lastTravel: { [Player]: number } = {}
Remotes.Travel.OnServerInvoke = function(player, key)
	if typeof(key) ~= "string" or player:GetAttribute("Lobby") ~= "principal" or os.clock() - (lastTravel[player] or 0) < 2 then
		return false
	end
	local spot, humanoid = World.zoneSpot(key), body(player)
	if not spot or not humanoid then
		return false
	end
	lastTravel[player] = os.clock()
	pcall(player.RequestStreamAroundAsync, player, spot.Position, 5) -- que el sitio llegue antes que el jugador
	World.place(player, spot)
	return true
end

-- ── Regalo diario ──
-- La caja junto a donde se aparece da el mismo regalo que la ventana de premios diarios (Economy.claimDaily).
for _, box in CollectionService:GetTagged("DailyGift") do
	local prompt = box:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Triggered:Connect(function(player)
			local ok = Economy.claimDaily(player)
			local data = Profiles.get(player)
			if ok and data then
				local gift = Catalog.DAILY[data.daily.streak]
				local parts = {}
				if gift.coins then
					table.insert(parts, "+" .. gift.coins .. " monedas")
				end
				if gift.gems then
					table.insert(parts, "+" .. gift.gems .. " gemas")
				end
				notify(player, string.format("¡Regalo del día %d de %d! %s", data.daily.streak, #Catalog.DAILY, table.concat(parts, " y ")))
			else
				notify(player, "Ya abriste el regalo de hoy: vuelve mañana")
			end
		end)
	end
end

-- ── Fuente de los deseos ──
-- Un deseo cuesta 5 monedas: la moneda vuela al estanque y suma a la cuenta de la plaza (la de este servidor). A los
-- 25 deseos, fuegos artificiales para todos (atributo Fuegos del workspace, la hora: los dibuja cada cliente). Sin
-- premios al azar: solo la fiesta.
local WISH_COST, WISH_GOAL, MAX_COINS = 5, 25, 40
local TweenService = game:GetService("TweenService")
local lastWish: { [Player]: number } = {}
workspace:SetAttribute("Deseos", 0)
for _, board in CollectionService:GetTagged("Wish") do
	local prompt = board:FindFirstChildOfClass("ProximityPrompt")
	local placa = board:FindFirstChild("Placa")
	local label = placa and placa:FindFirstChild("Cuenta")
	if not (prompt and label and label:IsA("TextLabel")) then
		continue
	end
	local function show()
		label.Text = string.format("%d / %d deseos", workspace:GetAttribute("Deseos"), WISH_GOAL)
	end
	show()
	local coins = Instance.new("Folder")
	coins.Name = "Monedas"
	coins.Parent = board.Parent
	local pond, wr = board:GetAttribute("Pond"), Random.new()
	prompt.Triggered:Connect(function(player)
		local _, root = body(player)
		if not root or os.clock() - (lastWish[player] or 0) < 1.5 then
			return
		end
		lastWish[player] = os.clock()
		local paid, balance = false, 0
		Profiles.update(player, function(d)
			if d.coins >= WISH_COST then
				d.coins -= WISH_COST
				paid, balance = true, d.coins
			end
		end)
		if not paid then
			notify(player, string.format("Pedir un deseo cuesta %d monedas", WISH_COST))
			return
		end
		Analytics.economy(player, false, "Monedas", WISH_COST, balance, Enum.AnalyticsEconomyTransactionType.Gameplay, "Deseo")
		-- la moneda: de la mano al fondo del estanque
		local a, r = wr:NextNumber(0, 2 * math.pi), wr:NextNumber(6.5, 13)
		local spot = pond + Vector3.new(math.cos(a) * r, 0.04, math.sin(a) * r)
		local coin = Instance.new("Part")
		coin.Name, coin.Shape, coin.Size = "Moneda", Enum.PartType.Cylinder, Vector3.new(0.08, 0.8, 0.8)
		coin.Color, coin.Material, coin.Anchored, coin.CanCollide, coin.CanQuery = Color3.fromHex("#FFC53D"), Enum.Material.Metal, true, false, false
		coin.CFrame = CFrame.new(root.Position + Vector3.new(0, 1.5, 0))
		coin.Parent = coins
		TweenService:Create(coin, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(spot) * CFrame.Angles(0, a, math.rad(90)) }):Play()
		local all = coins:GetChildren()
		if #all > MAX_COINS then
			all[1]:Destroy()
		end
		local n = workspace:GetAttribute("Deseos") + 1
		if n >= WISH_GOAL then
			workspace:SetAttribute("Deseos", 0)
			workspace:SetAttribute("Fuegos", workspace:GetServerTimeNow())
			for _, p in Players:GetPlayers() do
				notify(p, string.format("¡La plaza ha pedido %d deseos! Fuegos artificiales para todos", WISH_GOAL))
			end
		else
			workspace:SetAttribute("Deseos", n)
			notify(player, string.format("Deseo pedido. La plaza lleva %d de %d: ¡a los %d, fuegos artificiales!", n, WISH_GOAL, WISH_GOAL))
		end
		show()
	end)
end

-- ── Cartón gigante ──
-- 5×5 casillas en el suelo (etiqueta CardTile, con Row y Col) con números de bingo por columna (B 1-15 … O 61-75)
-- y el centro libre. Mientras hay alguien cerca, cada CALL_EVERY s sale una casilla al azar, que se pone azul, y solo
-- las que salieron se marcan al pisarlas: no es una cuadrícula para dibujar (eso haría el juego 16+ en la
-- clasificación de contenido). Con una línea (fila, columna o diagonal) se celebra y sale otro cartón; si nadie marca
-- en un minuto, también.
local TILE, CALLED, MARKED, LINE = Color3.fromHex("#FFF6E6"), Color3.fromHex("#8FD3FF"), Color3.fromHex("#FFC53D"), Color3.fromHex("#FF7A9C")
local CALL_EVERY, CALL_NEAR = 3, 45
local tiles: { [number]: BasePart } = {}
for _, t in CollectionService:GetTagged("CardTile") do
	tiles[t:GetAttribute("Row") * 10 + t:GetAttribute("Col")] = t
end
local marked: { [number]: boolean } = {}
local called: { [number]: boolean } = {}
local lastStep, celebrating, cardRng = os.clock(), false, Random.new()
local function deal()
	marked, called, lastStep = { [33] = true }, {}, os.clock()
	for col = 1, 5 do
		local pool = {}
		for n = (col - 1) * 15 + 1, col * 15 do
			table.insert(pool, n)
		end
		for row = 1, 5 do
			local t = tiles[row * 10 + col]
			local gui = t and t:FindFirstChildOfClass("SurfaceGui")
			local label = gui and gui:FindFirstChild("Texto")
			if t and label and label:IsA("TextLabel") then
				local free = row == 3 and col == 3
				label.Text = if free then "★" else tostring(table.remove(pool, cardRng:NextInteger(1, #pool)))
				t.Color = if free then MARKED else TILE
			end
		end
	end
end
-- Las doce líneas (cinco filas, cinco columnas y dos diagonales) y la primera completa, o nil.
local LINES: { { number } } = { { 11, 22, 33, 44, 55 }, { 15, 24, 33, 42, 51 } }
for i = 1, 5 do
	local row, col = {}, {}
	for j = 1, 5 do
		table.insert(row, i * 10 + j)
		table.insert(col, j * 10 + i)
	end
	table.insert(LINES, row)
	table.insert(LINES, col)
end
local function fullLine(): { number }?
	for _, l in LINES do
		local done = true
		for _, key in l do
			done = done and marked[key] == true
		end
		if done then
			return l
		end
	end
	return nil
end
if next(tiles) then
	deal()
	for key, t in tiles do
		t.Touched:Connect(function(hit)
			if celebrating or marked[key] or not called[key] then
				return
			end
			local model = hit:FindFirstAncestorOfClass("Model")
			if not (model and Players:GetPlayerFromCharacter(model)) then
				return
			end
			marked[key], lastStep = true, os.clock()
			t.Color = MARKED
			local l = fullLine()
			if l then
				celebrating = true
				for _, k in l do
					tiles[k].Color = LINE
				end
				notifyNear(t.Position, 70, "¡LÍNEA en el cartón gigante! Sale otro cartón")
				task.delay(4, function()
					deal()
					celebrating = false
				end)
			end
		end)
	end
	local center, count = Vector3.zero, 0
	for _, t in tiles do
		center, count = center + t.Position, count + 1
	end
	center /= count
	task.spawn(function()
		while true do
			task.wait(CALL_EVERY)
			local near = false
			for _, player in Players:GetPlayers() do
				local _, root = body(player)
				near = near or (root ~= nil and (root.Position - center).Magnitude < CALL_NEAR)
			end
			local pool = {}
			for key in tiles do
				if not marked[key] and not called[key] then
					table.insert(pool, key)
				end
			end
			if not celebrating and near and #pool > 0 then
				local key = pool[cardRng:NextInteger(1, #pool)]
				called[key] = true
				tiles[key].Color = CALLED
			end
			if not celebrating and next(called) and os.clock() - lastStep > 60 then
				deal()
			end
		end
	end)
end

-- ── Trono legendario ──
-- Quien se sienta (solo VIP: ver Asientos VIP) lleva una corona encima, y la plaza se entera (cada uno, como mucho
-- una vez por minuto).
local CROWN = "rbxassetid://137777851381501" -- la de Ui.CROWN
local lastThrone: { [Player]: number } = {}
for _, seat in CollectionService:GetTagged("VipSeat") do
	if not (seat:IsA("Seat") and seat:GetAttribute("Throne")) then
		continue
	end
	local crown: BillboardGui? = nil
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if crown then
			crown:Destroy()
			crown = nil
		end
		local humanoid = seat.Occupant
		local character = humanoid and humanoid.Parent
		local head = character and character:FindFirstChild("Head")
		local player = character and Players:GetPlayerFromCharacter(character)
		if not (head and player) then
			return
		end
		local gui = Instance.new("BillboardGui")
		gui.Name = "CoronaTrono"
		gui.Size, gui.StudsOffset, gui.LightInfluence, gui.MaxDistance = UDim2.fromScale(2.6, 2.6), Vector3.new(0, 4.4, 0), 0, 150
		local image = Instance.new("ImageLabel")
		image.Size, image.BackgroundTransparency, image.Image, image.ScaleType = UDim2.fromScale(1, 1), 1, CROWN, Enum.ScaleType.Fit
		image.Parent = gui
		gui.Parent = head
		crown = gui
		if os.clock() - (lastThrone[player] or 0) > 60 then
			lastThrone[player] = os.clock()
			notifyNear(seat.Position, 130, player.DisplayName .. " se ha sentado en el trono legendario")
		end
	end)
end

-- ── Podio de la semana ──
-- Los tres primeros del ranking (atributo Ranking de ReplicatedStorage) en sus pedestales: su avatar como estatua y
-- la placa con su nombre y sus monedas de la semana. Sin nadie en un puesto, «¿Serás tú?».
local HttpService = game:GetService("HttpService")
local pedestals: { [number]: BasePart } = {}
local plates: { [number]: BasePart } = {}
for _, p in CollectionService:GetTagged("Podium") do
	pedestals[p:GetAttribute("Place")] = p
end
for _, p in CollectionService:GetTagged("PodiumPlate") do
	plates[p:GetAttribute("Place")] = p
end
type Statue = { id: number?, model: Model? }
local statues: { [number]: Statue } = {}
local function statue(place: number, id: number?)
	local current = statues[place]
	if current and current.id == id then
		return
	end
	if current and current.model then
		current.model:Destroy()
	end
	local slot: Statue = { id = id, model = nil }
	statues[place] = slot
	local top = pedestals[place]
	if not id or id <= 0 or not top then
		return
	end
	local ok, model = pcall(Players.CreateHumanoidModelFromUserIdAsync, Players, id)
	if not ok or not model or statues[place] ~= slot then
		if ok and model then
			model:Destroy()
		end
		return
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide = true, false
		elseif d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	pcall(model.ScaleTo, model, 1.3)
	local box, size = model:GetBoundingBox()
	local lift = model:GetPivot().Position.Y - (box.Position.Y - size.Y / 2) -- de los pies a su pivote
	local stand = top.Position + Vector3.new(0, top.Size.Y / 2 + lift, 0)
	model:PivotTo(CFrame.lookAt(stand, stand + top.CFrame.LookVector * Vector3.new(1, 0, 1)))
	model.Name = "Estatua" .. place
	model.Parent = top.Parent
	slot.model = model
end
local function showPodium()
	local raw = ReplicatedStorage:GetAttribute("Ranking")
	local ok, ranking = pcall(HttpService.JSONDecode, HttpService, raw or "")
	local top = if ok and type(ranking) == "table" and type(ranking.top) == "table" then ranking.top else {}
	for place = 1, 3 do
		local entry = top[place]
		local board = plates[place]
		local gui = board and board:FindFirstChild("Placa")
		if gui then
			gui.Nombre.Text = if entry then tostring(entry.name) else "¿Serás tú?"
			gui.Monedas.Text = if entry then string.format("%d monedas", entry.coins or 0) else ""
		end
		task.spawn(statue, place, entry and tonumber(entry.id))
	end
end
ReplicatedStorage:GetAttributeChangedSignal("Ranking"):Connect(showPodium)
showPodium()

-- ── Guerra de bolas de nieve ──
-- Los montones de nieve (etiqueta SnowPile) dan 8 bolas: una herramienta en la mano (al sentarse o soltarla, se
-- va). Cada tiro lo pide el cliente con el punto al que apunta; el servidor lo comprueba (que lleve bolas, una cada
-- 0,35 s, a menos de 150) y calcula la parábola con rayos, así nadie atraviesa paredes. Todos los clientes dibujan
-- el tiro y a quien le da le sale escarcha (Attractions.client.luau).
local SNOWBALLS, SNOW_SPEED, SNOW_RANGE = 8, 110, 150
local function snowTool(player: Player): Tool?
	local character = player.Character
	local tool = character and character:FindFirstChild("BolasDeNieve")
	return if tool and tool:IsA("Tool") then tool else nil
end
for _, pile in CollectionService:GetTagged("SnowPile") do
	local prompt = pile:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		continue
	end
	prompt.Triggered:Connect(function(player)
		local humanoid = body(player)
		local backpack = player:FindFirstChildOfClass("Backpack")
		if not humanoid or humanoid.SeatPart or not backpack then
			return
		end
		local found = snowTool(player) or backpack:FindFirstChild("BolasDeNieve")
		local tool: Tool
		if found and found:IsA("Tool") then
			tool = found
		else
			tool = Instance.new("Tool")
			tool.Name, tool.ToolTip, tool.CanBeDropped = "BolasDeNieve", "Bolas de nieve", false
			local handle = Instance.new("Part")
			handle.Name, handle.Shape, handle.Size = "Handle", Enum.PartType.Ball, Vector3.new(1, 1, 1)
			handle.Color, handle.Material, handle.CanCollide, handle.Massless = Color3.fromHex("#F4F7FB"), Enum.Material.Snow, false, true
			handle.Parent = tool
			tool.Parent = backpack
			local made = tool
			local seated = humanoid.Seated:Connect(function(active)
				if active then
					made:Destroy()
				end
			end)
			made.Destroying:Connect(function()
				seated:Disconnect()
			end)
		end
		tool:SetAttribute("Count", SNOWBALLS)
		humanoid:EquipTool(tool)
	end)
end
local lastThrow: { [Player]: number } = {}
local snowParams = RaycastParams.new()
snowParams.FilterType = Enum.RaycastFilterType.Exclude
Remotes.Snowball.OnServerEvent:Connect(function(player, target)
	local tool = snowTool(player)
	if target == "drop" then
		if tool then
			tool:Destroy()
		end
		return
	end
	local handle = tool and tool:FindFirstChild("Handle")
	local count = if tool then tool:GetAttribute("Count") or 0 else 0
	if not (tool and handle and handle:IsA("BasePart")) or typeof(target) ~= "Vector3" or target ~= target or count <= 0 or os.clock() - (lastThrow[player] or 0) < 0.35 then
		return
	end
	lastThrow[player] = os.clock()
	tool:SetAttribute("Count", count - 1)
	local origin = handle.Position
	local offset = target - origin
	if offset.Magnitude > SNOW_RANGE then
		offset = offset.Unit * SNOW_RANGE
	elseif offset.Magnitude < 1 then
		offset = handle.CFrame.LookVector * 20
	end
	local t, g = math.clamp(offset.Magnitude / SNOW_SPEED, 0.12, 1.4), workspace.Gravity
	local velocity = offset / t + Vector3.new(0, 0.5 * g * t, 0) -- llega a `target` justo a los t segundos
	snowParams.FilterDescendantsInstances = { player.Character :: Instance }
	local prev, now, step = origin, 0, 1 / 30
	local hitAt, hitTime, victim = origin, 0, nil
	while now < t + 1 do
		local nextTime = now + step
		local p = origin + velocity * nextTime - Vector3.new(0, 0.5 * g * nextTime * nextTime, 0)
		local hit = workspace:Raycast(prev, p - prev, snowParams)
		if hit then
			hitAt, hitTime = hit.Position, now + step * (hit.Position - prev).Magnitude / (p - prev).Magnitude
			local model = hit.Instance:FindFirstAncestorOfClass("Model")
			victim = model and Players:GetPlayerFromCharacter(model)
			break
		end
		prev, now, hitAt, hitTime = p, nextTime, p, nextTime
	end
	Remotes.Snowball:FireAllClients(player, origin, velocity, hitAt, hitTime, victim)
	if count - 1 <= 0 then
		task.delay(0.3, tool.Destroy, tool)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastBoard[player] = nil
	lastTravel[player] = nil
	lastWish[player] = nil
	lastThrone[player] = nil
	lastThrow[player] = nil
end)

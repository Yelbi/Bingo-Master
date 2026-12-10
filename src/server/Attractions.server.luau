-- Lo que se usa en la plaza (lo construye World.luau): subir a la noria, al teleférico y a la barca con el botón
-- de la parada (y bajar al llegar), los asientos VIP, las bolas doradas escondidas y los balones del campo.
-- Las cabinas solo se mueven en los clientes, con la hora del servidor (Rides.luau): aquí se hacen las mismas
-- cuentas para saber cuál está en la parada. Botones, carteles y rebotes de cada jugador: Attractions.client.luau.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

-- Sube al jugador a la cabina con sitio que está en la parada (en la noria, la más cercana a la de abajo).
local lastBoard: { [Player]: number } = {}
local function board(player: Player, box: BasePart)
	if os.clock() - (lastBoard[player] or 0) < 1 then
		return
	end
	lastBoard[player] = os.clock()
	local humanoid, root = body(player)
	if not humanoid or not root or humanoid.SeatPart or (root.Position - box.Position).Magnitude > 18 then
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
			balance = d.coins
		end)
		Analytics.economy(player, true, "Monedas", given, balance, Enum.AnalyticsEconomyTransactionType.Gameplay, "BolaDorada")
		if count == total then
			Economy.badge(player, "golden")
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

-- ── Balones del campo ──
-- Los empuja la física (quien esté cerca). Si se escapan o caen, vuelven a su sitio; si entran en una portería
-- (sensor con la etiqueta Goal), ¡gol! para los que están cerca, y al centro.
local function reset(ball: BasePart)
	pcall(ball.SetNetworkOwner, ball, nil) -- que no lo deshaga el cliente que lo estaba moviendo
	ball.AssemblyLinearVelocity, ball.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	ball.CFrame = CFrame.new(ball:GetAttribute("Home"))
	task.delay(1, function()
		if ball.Parent then
			pcall(ball.SetNetworkOwnershipAuto, ball)
		end
	end)
end

task.spawn(function()
	local balls, goals = CollectionService:GetTagged("KickBall"), CollectionService:GetTagged("Goal")
	local cooling: { [Instance]: number } = {}
	while true do
		task.wait(0.15)
		for _, ball in balls do
			local home, p = ball:GetAttribute("Home"), ball.Position
			if (p - home).Magnitude > 150 or p.Y < home.Y - 40 then
				reset(ball)
			elseif os.clock() > (cooling[ball] or 0) then
				for _, g in goals do
					local o, half = g.CFrame:PointToObjectSpace(p), g.Size / 2
					if math.abs(o.X) < half.X and math.abs(o.Y) < half.Y and math.abs(o.Z) < half.Z then
						cooling[ball] = os.clock() + 4
						for _, player in Players:GetPlayers() do
							local _, root = body(player)
							if root and (root.Position - p).Magnitude < 140 then
								notify(player, "¡GOOOL!")
							end
						end
						task.delay(2, reset, ball)
						break
					end
				end
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastBoard[player] = nil
end)

-- Lo que se usa en la plaza, del lado de cada jugador (lo construye World.luau y lo decide
-- Attractions.server.luau): el rebote de las camas elásticas, bajar de una atracción en su andén, el botón de
-- cada parada solo con una cabina con sitio (y el cartel con lo que falta), el texto de los asientos VIP (y la
-- tienda si no eres VIP) y esconder las bolas doradas que ya encontraste.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rides = require(ReplicatedStorage.Shared.Rides)
local Ui = require(script.Parent.Ui)
local C, F = Ui.C, Ui.F

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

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
-- nadie cae del teleférico ni de la noria.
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
	humanoid.Seated:Connect(function(active, seat)
		local car = active and seat and seat:FindFirstAncestorWhichIsA("Model")
		if car and car:HasTag("RideCar") then
			exits = { car:GetAttribute("Exit1"), car:GetAttribute("Exit2") } -- la noria solo tiene Exit1
		elseif not active and exits[1] then
			local root = character:FindFirstChild("HumanoidRootPart")
			local best = exits[1]
			for _, e in exits do
				if root and (e.Position - root.Position).Magnitude < (best.Position - root.Position).Magnitude then
					best = e
				end
			end
			exits = {}
			task.defer(character.PivotTo, character, best)
		else
			exits = {}
		end
		hint.Visible = exits[1] ~= nil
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
-- Sin el pase, el botón lleva a la pestaña VIP de la tienda.
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local seat = prompt.Parent
	if seat and seat:HasTag("VipSeat") and not Ui.hasPass(Ui.profile(), "vip") then
		Ui.toast("Este asiento es solo para VIP", C.gold)
		local shop = playerGui:FindFirstChild("Shop")
		if shop and shop:IsA("ScreenGui") and not shop.Enabled then
			shop:SetAttribute("Tab", "vip")
			Ui.open("Shop")
		end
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

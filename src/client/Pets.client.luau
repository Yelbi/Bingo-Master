-- Las mascotas de todos: cada jugador con el atributo «Pet» (lo pone el servidor) lleva la suya flotando a la derecha
-- y algo detrás, siguiéndole con suavidad; sentado, junto al asiento. Cada cliente las dibuja con PetLooks.
-- Las que quedan a más de 150 studs de la cámara se esconden; con MENOS EFECTOS van sin estelas ni chispas.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local PetLooks = require(script.Parent.PetLooks)
local Ui = require(script.Parent.Ui)

local FAR = 150 -- studs desde la cámara: más lejos, la mascota se esconde
local JUMP = 25 -- studs: si su sitio salta más (viaje rápido, atracción, reaparecer), aparece allí de golpe
local WALK = CFrame.new(2.4, 1.1, 1.6) -- a la derecha, algo arriba y detrás
local SEATED = CFrame.new(2.1, 1.0, 0.5) -- sentado: junto al asiento

local folder = Instance.new("Folder")
folder.Name = "Mascotas"
folder.Parent = workspace

type Pet = { id: string, rig: PetLooks.Rig, cf: CFrame?, phase: number }
local pets: { [Player]: Pet } = {}
local calm = false

local function drop(player: Player)
	local p = pets[player]
	if p then
		p.rig.model:Destroy()
		pets[player] = nil
	end
end

local function refresh(player: Player)
	local id = player:GetAttribute("Pet")
	if pets[player] and pets[player].id == id then
		return
	end
	drop(player)
	local rig = if type(id) == "string" then PetLooks.build(id) else nil -- nil: sin mascota o una que ya no existe
	if rig then
		PetLooks.effects(rig, not calm)
		pets[player] = { id = id, rig = rig, cf = nil, phase = math.random() * 100 }
	end
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("Pet"):Connect(function()
		refresh(player)
	end)
	refresh(player)
end
Players.PlayerAdded:Connect(watch)
for _, player in Players:GetPlayers() do
	watch(player)
end
Players.PlayerRemoving:Connect(drop)

Ui.onProfile(function(profile)
	local now = profile.settings ~= nil and profile.settings.calm == true
	if now ~= calm then
		calm = now
		for _, p in pets do
			PetLooks.effects(p.rig, not calm)
		end
	end
end)

RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera.CFrame
	local eye, ahead = cam.Position, cam.LookVector
	local t = os.clock()
	local k = 1 - math.exp(-dt * 6)
	for player, p in pets do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local target: CFrame? = nil
		if root and root:IsA("BasePart") and hum and hum.Health > 0 then
			local look = root.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
			target = CFrame.lookAt(root.Position, root.Position + flat) * (if hum.SeatPart then SEATED else WALK)
		end
		local model = p.rig.model
		local away = if target then target.Position - eye else Vector3.zero
		if not target or away.Magnitude > FAR then
			model.Parent = nil -- lejos o sin personaje (otro mundo, cargando, sin streaming)
			p.cf = nil
			continue
		end
		p.cf = if p.cf and (p.cf.Position - target.Position).Magnitude < JUMP then p.cf:Lerp(target, k) else target
		local seen = if away:Dot(ahead) < -5 then FAR else away.Magnitude -- detrás de la cámara cuenta como lejos
		if model.Parent ~= folder or PetLooks.due(p.rig, t, seen) then
			PetLooks.pose(p.rig, p.cf, t + p.phase, workspace)
			model.Parent = folder
		end
	end
end)

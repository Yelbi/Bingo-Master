-- Perfiles guardados en DataStore, con un bloqueo de sesión para que dos servidores no se pisen el progreso.
-- Si el perfil no se puede cargar (Studio sin acceso a la API o DataStore caído) se juega sin guardar,
-- para no sobrescribir el progreso real con uno vacío.
--
-- Guardado: clave "u<UserId>" → { data = perfil, lock = { job, time } }.
-- El cliente ve su perfil en el atributo "Profile" del jugador (JSON, sin los recibos de compra).

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bingo = require(ReplicatedStorage.Shared.Bingo)

local Profiles = {}

local LOCK_TIMEOUT = 300 -- s: un bloqueo sin renovar más viejo que esto es de un servidor caído
local AUTOSAVE = 120

local store = nil
do
	-- En Studio, un almacén aparte: las pruebas no tocan el progreso real de nadie.
	local name = if RunService:IsStudio() then "Perfiles_studio" else "Perfiles_v1"
	local ok, result = pcall(DataStoreService.GetDataStore, DataStoreService, name)
	store = if ok then result else nil
end

local function template()
	return {
		coins = 0, gems = 0, xp = 0, level = 1,
		owned = { dauber_classic = true, card_night = true },
		equipped = { dauber = "dauber_classic", card = "card_night" },
		wild = 0, -- comodines que quedan
		boost = 0, -- segundos de «Monedas x2» que quedan
		daily = { day = 0, streak = 0 }, -- último día reclamado y racha
		missions = { day = 0, list = {} }, -- list = { { id, progress, claimed } }
		week = { id = 0, coins = 0 }, -- monedas ganadas jugando esta semana (ranking)
		stats = { games = 0, stages = 0, wins = 0, modes = {} }, -- modes[modo] = partidas jugadas de ese modo
		-- cards = cartones por partida; voice = el cantor dice cada bola en voz alta
		settings = { music = 0.5, sfx = 0.75, calm = false, cards = Bingo.DEFAULT_CARDS, voice = true },
		tutorial = false,
		receipts = {}, -- últimas compras con Robux ya entregadas
		found = {}, -- bolas doradas encontradas esta semana ("g1", "g2"…: el número de su sitio, ver World)
		goldWeek = 0, -- semana de esas bolas: cada lunes cambian de sitio y se pueden buscar otra vez
		badges = {}, -- insignias ya dadas (clave de Catalog.BADGES = true)
		xmas = { year = 0, games = 0 }, -- partidas jugadas en la Navidad de ese año (premio: Catalog.XMAS_GAMES)
	}
end

-- Rellena lo que falte con la plantilla (perfiles guardados por versiones anteriores del juego).
local function reconcile(data, base)
	for k, v in base do
		if data[k] == nil then
			data[k] = v
		elseif type(v) == "table" and type(data[k]) == "table" and next(v) ~= nil and v[1] == nil then
			reconcile(data[k], v)
		end
	end
	return data
end

local sessions = {} -- [Player] = { data, readonly }
local extras = {} -- [Player] = lo que otros módulos añaden a la vista del cliente (pases…)
local loaded = Instance.new("BindableEvent")
Profiles.Loaded = loaded.Event -- (player, data)

local function key(player: Player): string
	return "u" .. player.UserId
end

local function publish(player: Player)
	local s = sessions[player]
	if not s then
		return
	end
	local view = table.clone(s.data)
	view.receipts = nil
	view.readonly = s.readonly
	for k, v in extras[player] or {} do
		view[k] = v
	end
	player:SetAttribute("Profile", HttpService:JSONEncode(view))
	player:SetAttribute("Pet", s.data.equipped.pet) -- todos los clientes dibujan la mascota de cada jugador (Pets.client)
end

-- Abre la sesión en el DataStore: devuelve lo guardado (nil si es nuevo) y si se pudo abrir.
local function open(player: Player): (any?, boolean)
	if not store then
		return nil, false
	end
	for attempt = 1, 5 do
		local saved, busy = nil, false
		local ok, err = pcall(store.UpdateAsync, store, key(player), function(old)
			old = old or {}
			local lock = old.lock
			-- en el último intento se le quita el bloqueo a un servidor que no lo suelta
			if attempt < 5 and lock and lock.job ~= game.JobId and os.time() - (lock.time or 0) < LOCK_TIMEOUT then
				busy = true
				return nil
			end
			busy = false
			saved = old.data
			old.lock = { job = game.JobId, time = os.time() }
			return old
		end)
		if ok and not busy then
			return saved, true
		elseif not ok then
			warn("Perfiles: no se pudo cargar a " .. player.Name .. ": " .. tostring(err))
			if string.find(tostring(err), "403", 1, true) then
				return nil, false -- Studio sin acceso a la API: reintentar no sirve
			end
		end
		task.wait(if busy then 6 else attempt * 2)
		if player.Parent == nil then
			return nil, false
		end
	end
	return nil, false
end

-- Guarda la sesión; release = el jugador se va y se suelta el bloqueo. true si quedó guardado.
function Profiles.save(player: Player, release: boolean?): boolean
	local s = sessions[player]
	if not s or s.readonly or not store then
		return false
	end
	local stolen = false
	local ok, err = pcall(store.UpdateAsync, store, key(player), function(old)
		old = old or {}
		if old.lock and old.lock.job ~= game.JobId then
			stolen = true
			return nil
		end
		stolen = false
		old.data = s.data
		old.lock = if release then nil else { job = game.JobId, time = os.time() }
		return old
	end)
	if not ok then
		warn("Perfiles: no se pudo guardar a " .. player.Name .. ": " .. tostring(err))
	elseif stolen then
		warn("Perfiles: otro servidor abrió la sesión de " .. player.Name .. "; aquí ya no se guarda")
		s.readonly = true
	end
	return ok and not stolen
end

function Profiles.get(player: Player): any?
	local s = sessions[player]
	return s and s.data
end

-- Cambia el perfil y se lo manda al cliente. false si el perfil aún no está cargado.
function Profiles.update(player: Player, fn: (any) -> ()): boolean
	local s = sessions[player]
	if not s then
		return false
	end
	fn(s.data)
	publish(player)
	return true
end

function Profiles.canSave(player: Player): boolean
	local s = sessions[player]
	return s ~= nil and not s.readonly
end

-- Datos de la sesión que no se guardan pero el cliente necesita ver (p. ej. los pases).
function Profiles.setExtra(player: Player, name: string, value: any)
	extras[player] = extras[player] or {}
	extras[player][name] = value
	publish(player)
end

local function onJoin(player: Player)
	local saved, ok = open(player)
	local data = reconcile(saved or {}, template())
	sessions[player] = { data = data, readonly = not ok }
	if player.Parent == nil then
		if ok then
			Profiles.save(player, true) -- se fue mientras cargaba: soltar el bloqueo
		end
		sessions[player] = nil
		return
	end
	if not ok then
		warn("Perfiles: " .. player.Name .. " juega sin guardar (en Studio: Configuración del juego → Seguridad → acceso a los servicios de API)")
	end
	publish(player)
	loaded:Fire(player, data)
end

Players.PlayerAdded:Connect(onJoin)
for _, player in Players:GetPlayers() do
	task.defer(onJoin, player)
end
Players.PlayerRemoving:Connect(function(player)
	if sessions[player] then
		Profiles.save(player, true)
		sessions[player] = nil
	end
	extras[player] = nil
end)
game:BindToClose(function()
	local pending = 0
	for player in sessions do
		pending += 1
		task.spawn(function()
			Profiles.save(player, true)
			pending -= 1
		end)
	end
	local start = os.clock()
	while pending > 0 and os.clock() - start < 25 do
		task.wait(0.1)
	end
end)
task.spawn(function()
	while true do
		task.wait(AUTOSAVE)
		for player in sessions do
			task.spawn(Profiles.save, player)
		end
	end
end)

return Profiles

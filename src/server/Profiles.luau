-- Perfiles guardados en DataStore, con un bloqueo de sesión para que dos servidores no se pisen el progreso.
-- Si el perfil no se puede cargar (Studio sin acceso a la API o DataStore caído) se juega sin guardar,
-- para no sobrescribir el progreso real con uno vacío.
--
-- Guardado: clave "u<UserId>" → { data = perfil, lock = { job, time } }.
-- Solo su dueño recibe el perfil: Remotes.Profile, en JSON y sin los recibos de compra, cada vez que cambia.
-- Cada guardado lleva el UserId (derecho al olvido: Roblox borra solo la clave con la plantilla Perfiles_v1/u{UserId}).

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bingo = require(ReplicatedStorage.Shared.Bingo)
local Remotes = ReplicatedStorage.Remotes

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
		hint = 0, -- pistas que quedan (cada una dura una partida)
		x2 = 0, -- cargas de «Monedas x2» sin usar (Catalog.X2_SECONDS cada una: se activan cuando quiera)
		boost = 0, -- segundos de «Monedas x2» activa que quedan
		daily = { day = 0, streak = 0 }, -- último día reclamado y racha
		missions = { day = 0, list = {} }, -- list = { { id, progress, claimed } }
		week = { id = 0, coins = 0 }, -- monedas ganadas jugando esta semana (ranking)
		-- modes[modo] = partidas jugadas de ese modo; missions = misiones reclamadas y golden = semanas con todas las bolas
		-- doradas (las dos, de siempre: dan títulos)
		stats = { games = 0, stages = 0, wins = 0, modes = {}, missions = 0, golden = 0 },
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

-- Perfil listo para jugar a partir de lo guardado (nil = jugador nuevo): rellena lo que falte y pone al día lo de
-- versiones anteriores (los comodines pasaron a ser pistas).
local function prepare(saved: any)
	local data = reconcile(saved or {}, template())
	if typeof(data.wild) == "number" then
		data.hint += data.wild
	end
	data.wild = nil
	return data
end

-- Autocomprobación en Studio: un perfil nuevo empieza sin pistas ni cargas de x2, y los comodines de antes pasan a
-- ser pistas.
if RunService:IsStudio() then
	local new = prepare(nil)
	assert(new.hint == 0 and new.x2 == 0 and new.boost == 0 and new.wild == nil, "Perfiles: un perfil nuevo no empieza a 0")
	local old = prepare({ wild = 2, coins = 5 })
	assert(old.hint == 2 and old.wild == nil and old.coins == 5, "Perfiles: los comodines no pasan a pistas")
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
	if player.Parent then -- quien ya se fue (se está guardando su salida) no tiene a quién mandárselo
		Remotes.Profile:FireClient(player, HttpService:JSONEncode(view)) -- los demás no lo necesitan ni lo reciben
		-- la lista de jugadores de Roblox: los cartones llenos ganados (Ranking.server los guarda para amigos y global)
		local board = player:FindFirstChild("leaderstats") or Instance.new("Folder")
		local bingos = board:FindFirstChild("Bingos") or Instance.new("IntValue")
		bingos.Name, bingos.Value, bingos.Parent = "Bingos", s.data.stats.wins, board
		board.Name, board.Parent = "leaderstats", player
	end
	player:SetAttribute("Pet", s.data.equipped.pet) -- todos los clientes dibujan la mascota de cada jugador (Pets.client)
	player:SetAttribute("Title", s.data.equipped.title) -- y su título bajo el nombre (Titles.client)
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
			return old, { player.UserId }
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
		return old, { player.UserId }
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

-- Título que lleva alguien (el ranking lo enseña): si juega en este servidor, el de su sesión; si no, el de su perfil
-- guardado, leído como mucho una vez cada TITLE_CACHE s y sin tocar su bloqueo. nil si no lleva o no se pudo leer.
local TITLE_CACHE = 300
local titles: { [number]: { id: string?, at: number } } = {}
function Profiles.titleOf(userId: number): string?
	local player = Players:GetPlayerByUserId(userId)
	local s = player and sessions[player]
	if s then
		return s.data.equipped.title
	end
	local cached = titles[userId]
	if cached and os.clock() - cached.at < TITLE_CACHE then
		return cached.id
	end
	local id = nil
	if store then
		local ok, saved = pcall(store.GetAsync, store, "u" .. userId)
		local data = ok and typeof(saved) == "table" and saved.data
		local equipped = data and typeof(data) == "table" and data.equipped
		local title = equipped and typeof(equipped) == "table" and equipped.title
		id = if typeof(title) == "string" then title else nil
	end
	titles[userId] = { id = id, at = os.clock() } -- shortcut: si la lectura falla, sale sin título hasta la próxima
	return id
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
	local data = prepare(saved)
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
	local s = sessions[player]
	if s then
		-- al irse se reintenta: si fallara, se perdería lo ganado desde el último guardado (las compras ya están
		-- guardadas). Sin guardado posible (Studio sin API, o la sesión la tiene otro servidor) no se insiste.
		for attempt = 1, 3 do
			if Profiles.save(player, true) or s.readonly then
				break
			end
			task.wait(attempt * 2)
		end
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

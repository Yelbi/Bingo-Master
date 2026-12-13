-- Ranking semanal: las monedas ganadas jugando esta semana (Profiles: week.coins), de todos los servidores.
-- Cada minuto se guardan las de quien cambió y se lee el top 25. Si el servicio de datos falla (o en Studio
-- sin acceso a las APIs), se muestra el de este servidor.
-- Lo ven los clientes en ReplicatedStorage, atributo "Ranking": JSON { week, live, top = {{id, name, coins, title}} }
-- (title = el título que lleva, Profiles.titleOf).
-- También guarda los cartones llenos ganados de cada uno (stats.wins, el «Bingos» de leaderstats) en el
-- OrderedDataStore BINGOS: de ahí salen las pestañas de amigos y global de la lista de jugadores de Roblox, una vez
-- registrado en el Creator Hub (Leaderboard, activo). Se escribe al entrar (también un 0), cada minuto si cambió y
-- al salir.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local UserService = game:GetService("UserService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Profiles = require(script.Parent.Profiles)

local TOP = 25
local BINGOS = if RunService:IsStudio() then "BingosStudio" else "Bingos"
local okBingos, bingos = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, BINGOS)
local wroteWins: { [number]: number } = {} -- [UserId] = cartones llenos ya guardados
local written: { [number]: number } = {} -- [UserId] = monedas ya guardadas esta semana
local names: { [number]: string } = {}

local function store(week: number): OrderedDataStore?
	local prefix = if RunService:IsStudio() then "RankingStudio_" else "Ranking_" -- las pruebas de Studio, aparte
	local ok, result = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, prefix .. week)
	return if ok then result else nil
end

local function scoreOf(player: Player, week: number): number
	local d = Profiles.get(player)
	return if d and d.week.id == week then d.week.coins else 0
end

local function write(player: Player, week: number)
	local coins = scoreOf(player, week)
	local ranking = store(week)
	if coins <= 0 or written[player.UserId] == coins or not ranking or not Profiles.canSave(player) then
		return
	end
	if pcall(ranking.SetAsync, ranking, tostring(player.UserId), coins) then
		written[player.UserId] = coins
	end
end

local function writeWins(player: Player)
	local d = Profiles.get(player)
	local wins = d and d.stats.wins
	if typeof(wins) ~= "number" or wroteWins[player.UserId] == wins or not okBingos or not Profiles.canSave(player) then
		return
	end
	if pcall(bingos.SetAsync, bingos, tostring(player.UserId), math.floor(wins)) then
		wroteWins[player.UserId] = wins
	end
end

local function resolveNames(ids: { number })
	local missing = {}
	for _, id in ids do
		if not names[id] then
			local player = Players:GetPlayerByUserId(id)
			if player then
				names[id] = player.DisplayName
			else
				table.insert(missing, id)
			end
		end
	end
	if #missing > 0 then
		local ok, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, missing)
		for _, info in if ok then infos else {} do
			names[info.Id] = info.DisplayName
		end
	end
end

local function localTop(week: number)
	local top = {}
	for _, player in Players:GetPlayers() do
		local coins = scoreOf(player, week)
		if coins > 0 then
			table.insert(top, { id = player.UserId, name = player.DisplayName, coins = coins, title = Profiles.titleOf(player.UserId) })
		end
	end
	table.sort(top, function(a, b)
		return a.coins > b.coins
	end)
	return { table.unpack(top, 1, math.min(#top, TOP)) }
end

local function globalTop(week: number)
	local ranking = store(week)
	if not ranking then
		return nil
	end
	local ok, pages = pcall(ranking.GetSortedAsync, ranking, false, TOP)
	if not ok then
		return nil
	end
	local entries = pages:GetCurrentPage()
	local ids = {}
	for _, e in entries do
		table.insert(ids, tonumber(e.key))
	end
	resolveNames(ids)
	local top = {}
	for _, e in entries do
		local id = tonumber(e.key)
		table.insert(top, { id = id, name = names[id] or ("Jugador " .. e.key), coins = e.value, title = Profiles.titleOf(id) })
	end
	return top
end

local lastWeek = Catalog.week()
local function tick()
	local week = Catalog.week()
	if week ~= lastWeek then
		lastWeek = week
		table.clear(written)
	end
	for _, player in Players:GetPlayers() do
		write(player, week)
		writeWins(player)
	end
	local top = globalTop(week)
	local live = top ~= nil
	if not top then
		top = localTop(week)
	end
	ReplicatedStorage:SetAttribute("Ranking", HttpService:JSONEncode({ week = week, live = live, top = top }))
end

Players.PlayerRemoving:Connect(function(player)
	write(player, Catalog.week())
	writeWins(player)
	written[player.UserId] = nil
	wroteWins[player.UserId] = nil
end)
Profiles.Loaded:Connect(writeWins)

task.spawn(function()
	task.wait(5)
	while true do
		tick()
		task.wait(60)
	end
end)

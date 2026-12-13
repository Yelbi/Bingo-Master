-- Economía en el servidor: premios por jugar, niveles, misiones, racha diaria, tienda, pases y
-- productos de Robux. Todo se decide aquí; el cliente solo pide (remotes al final del archivo).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")
local BadgeService = game:GetService("BadgeService")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Bingo = require(ReplicatedStorage.Shared.Bingo)
local Profiles = require(script.Parent.Profiles)
local Analytics = require(script.Parent.Analytics)
local Remotes = ReplicatedStorage.Remotes

local Economy = {}
local passes: { [Player]: { [string]: boolean } } = {}
local passesChecked: { [Player]: boolean } = {}

local function notify(player: Player, text: string)
	Remotes.Notify:FireClient(player, text)
end

function Economy.hasPass(player: Player, key: string): boolean
	local p = passes[player]
	return p ~= nil and p[key] == true
end

-- Misiones nuevas cada día y ranking nuevo cada semana. Si te haces VIP a mitad del día, recibes ya la misión extra.
local function refresh(player: Player, d)
	local today = Catalog.day()
	if d.missions.day ~= today then
		d.missions = { day = today, list = {} }
	end
	local list = d.missions.list
	for i = #list, 1, -1 do
		if not Catalog.missionById[list[i].id] then
			table.remove(list, i) -- misión de un modo que ya no existe (Solo Figuras): sale otra en su lugar
		end
	end
	local want = Catalog.MISSIONS_PER_DAY + (if Economy.hasPass(player, "vip") then 1 else 0)
	if #list < want then
		-- tipo de misión: "play", "stage", "win" o "coins" (las de un modo concreto son "play:<modo>")
		local function kind(id: string): string
			local m = Catalog.missionById[id]
			return if m then string.match(m.event, "^[^:]+") or m.event else id
		end
		local free, used = {}, {}
		for _, have in list do
			used[kind(have.id)] = true
		end
		for _, m in Catalog.MISSIONS do
			local taken = false
			for _, have in list do
				taken = taken or have.id == m.id
			end
			if not taken then
				table.insert(free, m.id)
			end
		end
		while #list < want and #free > 0 do
			-- mejor de un tipo que aún no salió hoy (que no toquen tres «Juega una partida de…»)
			local fresh = {}
			for i, id in free do
				if not used[kind(id)] then
					table.insert(fresh, i)
				end
			end
			local id = table.remove(free, if #fresh > 0 then fresh[math.random(#fresh)] else math.random(#free))
			used[kind(id)] = true
			table.insert(list, { id = id, progress = 0, claimed = false })
		end
	end
	if d.week.id ~= Catalog.week() then
		d.week = { id = Catalog.week(), coins = 0 }
	end
	if d.goldWeek ~= Catalog.week() then -- las bolas doradas cambiaron de sitio: se pueden buscar otra vez
		d.goldWeek = Catalog.week()
		d.found = {}
	end
end

-- Autocomprobación en Studio: las misiones de un día salen completas y sin repetir tipo.
if RunService:IsStudio() then
	for _ = 1, 50 do
		local d = { missions = { day = -1, list = {} }, week = { id = -1, coins = 0 }, goldWeek = -1, found = {} }
		refresh(nil :: any, d)
		local seen = {}
		for _, m in d.missions.list do
			local kind = string.match(Catalog.missionById[m.id].event, "^[^:]+")
			assert(not seen[kind], "Misiones: tipo repetido en el mismo día: " .. kind)
			seen[kind] = true
		end
		assert(#d.missions.list == Catalog.MISSIONS_PER_DAY, "Misiones: faltan misiones del día")
	end
end

-- Avanza las misiones de ese evento: play, play:<modo>, stage, win o coins.
function Economy.event(player: Player, event: string, amount: number?)
	local finished = {}
	Profiles.update(player, function(d)
		refresh(player, d)
		for _, m in d.missions.list do
			local def = Catalog.missionById[m.id]
			if def and def.event == event and m.progress < def.goal then
				m.progress = math.min(def.goal, m.progress + (amount or 1))
				if m.progress >= def.goal then
					table.insert(finished, def.text)
				end
			end
		end
	end)
	for _, text in finished do
		notify(player, "Misión cumplida: " .. text .. ". ¡Reclama tus gemas!")
	end
end

-- Da una insignia de Catalog.BADGES una sola vez (queda apuntada en el perfil). Las que aún no tienen id no se dan.
function Economy.badge(player: Player, key: string)
	local badge = Catalog.BADGES[key]
	local d = Profiles.get(player)
	if not badge or badge.id == 0 or not d or d.badges[key] then
		return
	end
	d.badges[key] = true -- ya, para no pedirla dos veces mientras Roblox contesta
	task.spawn(function()
		local ok, err = pcall(BadgeService.AwardBadgeAsync, BadgeService, player.UserId, badge.id)
		if ok then
			Profiles.update(player, function() end) -- que el cliente vea la insignia en su perfil
		else
			warn("Insignias: no se pudo dar «" .. badge.name .. "» a " .. player.Name .. ": " .. tostring(err))
			local data = Profiles.get(player)
			if data then
				data.badges[key] = nil -- se reintenta la próxima vez que la gane
			end
		end
	end)
end

-- Paga los premios de nivel (Catalog.levelReward) que falten hasta d.level; d.levelReward = último nivel pagado.
-- Un perfil de antes (sin levelReward) recibe solo los objetos y las gemas extra de los niveles que ya tenía: sus
-- monedas ya las pagó la regla de antes (50 por nivel). Con vip, las gemas llevan el bono VIP (las monedas no).
-- Devuelve lo que dio.
local function settleLevels(d, vip: boolean): { coins: number, gems: number, items: { any } }
	local paid = { coins = 0, gems = 0, items = {} }
	local currency = d.levelReward ~= nil
	for level = (d.levelReward or 1) + 1, d.level do
		local r = Catalog.levelReward(level)
		local coins = if currency then r.coins else 0
		local gems = Catalog.withVip(if currency then r.gems else r.gems - Catalog.LEVEL_GEMS, vip)
		d.coins += coins
		d.gems += gems
		paid.coins += coins
		paid.gems += gems
		if r.item and not d.owned[r.item.id] then
			d.owned[r.item.id] = true
			table.insert(paid.items, r.item)
		end
	end
	d.levelReward = math.max(d.levelReward or 1, d.level)
	return paid
end

-- Autocomprobación en Studio: subir del 2 al 3 da las monedas del nivel 3 y sus gemas, con el bono VIP solo en las
-- gemas.
if RunService:IsStudio() then
	local d = { level = 3, levelReward = 2, coins = 0, gems = 0, owned = {} }
	local paid = settleLevels(d, true)
	assert(paid.coins == 75 and paid.gems == 4 and d.gems == 4 and d.coins == 75 and d.levelReward == 3, "Niveles: gemas con VIP")
	local plain = { level = 3, levelReward = 2, coins = 0, gems = 0, owned = {} }
	assert(settleLevels(plain, false).gems == 3, "Niveles: gemas sin VIP")
end

-- Títulos que se ganan (Catalog: earn) y que el perfil ya ha logrado: se dan una sola vez. Devuelve los nuevos.
local function earn(d): { any }
	local given = {}
	for _, item in Catalog.ITEMS do
		local have = if item.earn == "level" then d.level
			elseif item.earn == "missions" then d.stats.missions
			elseif item.earn == "golden" then d.stats.golden
			else nil
		if have and have >= item.goal and not d.owned[item.id] then
			d.owned[item.id] = true
			table.insert(given, item)
		end
	end
	return given
end

local function titleNews(player: Player, titles: { any })
	for _, item in titles do
		notify(player, "¡Título nuevo: «" .. item.name .. "»! Póntelo en la TIENDA")
	end
end

-- Da los títulos ganados que falten (las misiones y las bolas doradas los piden aquí) y avisa de cada uno.
function Economy.earnTitles(player: Player): { any }
	local given = {}
	Profiles.update(player, function(d)
		given = earn(d)
	end)
	titleNews(player, given)
	return given
end

-- Autocomprobación en Studio: un perfil de nivel 30, con 12 misiones cumplidas y una semana de bolas doradas, gana
-- justo los títulos de los niveles 10 y 25, el de 10 misiones y el de las bolas doradas; y una sola vez.
if RunService:IsStudio() then
	local d = { level = 30, owned = {}, stats = { missions = 12, golden = 1 } }
	local got = {}
	for _, item in earn(d) do
		got[item.id] = true
	end
	local want = { title_lv10 = true, title_lv25 = true, title_m10 = true, title_golden = true }
	for id in want do
		assert(got[id], "Títulos: falta " .. id)
	end
	for id in got do
		assert(want[id], "Títulos: sobra " .. id)
	end
	assert(#earn(d) == 0, "Títulos: se dan dos veces")
end

-- Multiplicador de las monedas por jugar: el VIP, el bonus de amigo (friends = amigos de Roblox en el servidor) y el
-- de Roblox Premium se suman, y «Monedas x2» lo dobla todo.
local function mult(vip: boolean, friends: number, boost: boolean, premium: boolean?): number
	local bonus = 1 + (if vip then Catalog.VIP_BONUS else 0) + (if friends > 0 then Catalog.FRIEND_BONUS else 0)
		+ (if premium then Catalog.PREMIUM_BONUS else 0)
	return if boost then bonus * 2 else bonus
end

-- Cargas de «Monedas x2» en el perfil d: "activate" gasta una y suma X2_SECONDS al tiempo activo (también si ya
-- corre); "buy" cambia X2_GEMS gemas por una carga. Devuelve si se hizo y, si no, por qué.
local function boostStep(d, action: string): (boolean, string?)
	if action == "activate" then
		if d.x2 <= 0 then
			return false, "No te quedan cargas de x2"
		end
		d.x2 -= 1
		d.boost += Catalog.X2_SECONDS
		return true, nil
	elseif action == "buy" then
		if d.gems < Catalog.X2_GEMS then
			return false, "Te faltan " .. (Catalog.X2_GEMS - d.gems) .. " gemas"
		end
		d.gems -= Catalog.X2_GEMS
		d.x2 += 1
		return true, nil
	end
	return false, nil
end

-- Autocomprobación en Studio: el VIP, el bonus de amigo y Premium se suman (uno o varios amigos dan lo mismo) y el
-- x2 lo dobla todo.
if RunService:IsStudio() then
	local function near(a: number, b: number): boolean
		return math.abs(a - b) < 1e-9
	end
	assert(near(mult(false, 0, false), 1), "Monedas: sin nada")
	assert(near(mult(false, 1, false), 1.1) and near(mult(false, 3, false), 1.1), "Monedas: con amigos")
	assert(near(mult(true, 0, false), 1.25), "Monedas: con VIP")
	assert(near(mult(true, 1, false), 1.35), "Monedas: con VIP y amigo")
	assert(near(mult(true, 1, true), 2.7), "Monedas: con VIP, amigo y x2")
	assert(near(mult(false, 0, false, true), 1.1), "Monedas: con Premium")
	assert(near(mult(true, 1, true, true), 2.9), "Monedas: con VIP, amigo, Premium y x2")
	-- cargas de x2: activar suma tiempo (también si ya corre) y comprar con gemas da una carga
	local d = { x2 = 1, boost = 60, gems = 30 }
	assert(boostStep(d, "activate") and d.x2 == 0 and d.boost == 60 + Catalog.X2_SECONDS, "x2: activar una carga")
	assert(not boostStep(d, "activate") and d.boost == 60 + Catalog.X2_SECONDS, "x2: activar sin cargas")
	assert(boostStep(d, "buy") and d.gems == 30 - Catalog.X2_GEMS and d.x2 == 1, "x2: comprar con gemas")
	local ok, message = boostStep(d, "buy")
	assert(not ok and d.gems == 30 - Catalog.X2_GEMS and d.x2 == 1 and message ~= nil, "x2: comprar sin gemas")
	assert(not boostStep(d, "otra"), "x2: acción que no existe")
end

-- Monedas y XP por jugar (las monedas con el VIP, el bonus de amigo, Premium y Monedas x2; la XP con el VIP).
-- Devuelve monedas dadas, XP dada y si subió de nivel. sku = de dónde salen, para la analítica (Etapa1, Partida…).
function Economy.reward(player: Player, coins: number, xp: number, sku: string): (number, number, boolean)
	local given, levelUp, balance, gemBalance, level = 0, false, 0, 0, 0
	local paid = { coins = 0, gems = 0 }
	local vip = Economy.hasPass(player, "vip")
	xp = Catalog.withVip(xp, vip)
	Profiles.update(player, function(d)
		refresh(player, d)
		local premium = player.MembershipType == Enum.MembershipType.Premium -- se lee cada vez: vale al hacerse Premium
		given = math.round(coins * mult(vip, player:GetAttribute("Friends") or 0, d.boost > 0, premium))
		d.coins += given
		d.week.coins += coins -- el ranking, sin multiplicar: ni el VIP, ni el x2, ni Premium, ni los amigos lo suben
		d.xp += xp
		while d.xp >= Catalog.xpToNext(d.level) do
			d.xp -= Catalog.xpToNext(d.level)
			d.level += 1
			levelUp = true
		end
		paid = settleLevels(d, vip)
		earn(d) -- títulos de nivel: los nombra el aviso de subir de nivel del cliente (TopBar)
		balance, gemBalance, level = d.coins, d.gems, d.level
	end)
	local gameplay = Enum.AnalyticsEconomyTransactionType.Gameplay
	Analytics.economy(player, true, "Monedas", given, balance - paid.coins, gameplay, sku)
	Analytics.economy(player, true, "Monedas", paid.coins, balance, gameplay, "SubirNivel")
	Analytics.economy(player, true, "Gemas", paid.gems, gemBalance, gameplay, "SubirNivel")
	if level >= 10 then
		Economy.badge(player, "level10")
	end
	if given > 0 then
		Economy.event(player, "coins", given)
	end
	return given, xp, levelUp
end

function Economy.stageWon(player: Player, stage: number, final: boolean): (number, number, boolean)
	local coins, xp, up = Economy.reward(player, Catalog.STAGE_COINS[stage] or 0, Catalog.STAGE_XP[stage] or 0, "Etapa" .. stage)
	local first = false
	Profiles.update(player, function(d)
		d.stats.stages += 1
		d.stats.wins += if final then 1 else 0
		first = d.stats.stages == 1
	end)
	if first then
		Analytics.onboarding(player, 5)
	end
	Economy.badge(player, "stage")
	Economy.event(player, "stage")
	if final then
		Economy.badge(player, "bingo")
		Economy.event(player, "win")
	end
	return coins, xp, up
end

function Economy.gamePlayed(player: Player, modeKey: string): (number, number, boolean)
	local coins, xp, up = Economy.reward(player, Catalog.PLAY_COINS, Catalog.PLAY_XP, "Partida")
	local games, all, gift = 0, false, false
	local year = Catalog.christmasYear()
	Profiles.update(player, function(d)
		d.stats.games += 1
		d.stats.modes[modeKey] = (d.stats.modes[modeKey] or 0) + 1
		games, all = d.stats.games, true
		for _, key in Bingo.ORDER do
			all = all and (d.stats.modes[key] or 0) > 0
		end
		-- en Navidad, cada partida cuenta para el cartón, el marcador y el título de Navidad (se quedan para siempre)
		if year then
			if d.xmas.year ~= year then
				d.xmas = { year = year, games = 0 }
			end
			d.xmas.games += 1
			for _, item in Catalog.ITEMS do
				if item.event == "xmas" and d.xmas.games >= Catalog.XMAS_GAMES and not d.owned[item.id] then
					d.owned[item.id] = true
					gift = true
				end
			end
		end
	end)
	if gift then
		notify(player, "¡Regalo de Navidad! Ya tienes el cartón, el marcador y el título de Navidad: póntelos en la TIENDA")
	end
	if games == 1 or games == 2 then
		Analytics.onboarding(player, if games == 1 then 4 else 6)
	end
	if all then
		Economy.badge(player, "modes")
	end
	Economy.event(player, "play")
	Economy.event(player, "play:" .. modeKey)
	return coins, xp, up
end

-- Gasta una pista (Lobbies la deja activa hasta el final de la partida). false si no le quedan.
function Economy.useHint(player: Player): boolean
	local ok, left = false, 0
	Profiles.update(player, function(d)
		if d.hint > 0 then
			d.hint -= 1
			ok, left = true, d.hint
		end
	end)
	if ok then
		Analytics.economy(player, false, "Lupas", 1, left, Enum.AnalyticsEconomyTransactionType.Gameplay, "Lupa")
	end
	return ok
end

-- «Monedas x2» desde el inventario o la tienda: action = "activate" (gasta una carga) o "buy" (una carga por gemas).
function Economy.boost(player: Player, action: string): (boolean, string?)
	local ok, message, gems = false, nil, 0
	Profiles.update(player, function(d)
		ok, message = boostStep(d, action)
		gems = d.gems
	end)
	if ok and action == "buy" then
		Analytics.economy(player, false, "Gemas", Catalog.X2_GEMS, gems, Enum.AnalyticsEconomyTransactionType.Shop, "MonedasX2")
	end
	return ok, message
end

function Economy.claimDaily(player: Player): (boolean, string?)
	local today, given, d = Catalog.day(), nil, nil
	Profiles.update(player, function(data)
		if data.daily.day == today then
			return
		end
		local streak = if data.daily.day == today - 1 then data.daily.streak % #Catalog.DAILY + 1 else 1
		data.daily = { day = today, streak = streak }
		local prize = Catalog.DAILY[streak]
		given = { coins = prize.coins or 0, gems = Catalog.withVip(prize.gems or 0, Economy.hasPass(player, "vip")) }
		data.coins += given.coins
		data.gems += given.gems
		d = data
	end)
	if given and d then
		local timed, sku = Enum.AnalyticsEconomyTransactionType.TimedReward, "Dia" .. d.daily.streak
		Analytics.economy(player, true, "Monedas", given.coins, d.coins, timed, sku)
		Analytics.economy(player, true, "Gemas", given.gems, d.gems, timed, sku)
	end
	return given ~= nil, if given then nil else "Ya la reclamaste hoy"
end

function Economy.claimMission(player: Player, index: number): (boolean, string?)
	local ok, titles = false, {}
	Profiles.update(player, function(d)
		local m = d.missions.list[index]
		local def = m and Catalog.missionById[m.id]
		if def and d.missions.day == Catalog.day() and not m.claimed and m.progress >= def.goal then
			local gems = Catalog.withVip(def.gems, Economy.hasPass(player, "vip"))
			m.claimed = true
			d.gems += gems
			d.stats.missions += 1 -- las de siempre: dan títulos (Catalog, earn = "missions")
			titles = earn(d)
			ok = true
			Analytics.economy(player, true, "Gemas", gems, d.gems, Enum.AnalyticsEconomyTransactionType.Gameplay, def.id)
		end
	end)
	titleNews(player, titles)
	return ok, if ok then nil else "Esa misión no está lista"
end

local function owns(player: Player, d, item): boolean
	return d.owned[item.id] == true or item.free == true or (item.vip == true and Economy.hasPass(player, "vip"))
end

function Economy.buy(player: Player, id: string): (boolean, string?)
	local item = Catalog.itemById[id]
	if not item or not (item.coins or item.gems) then
		return false, "Eso no se compra aquí"
	end
	local ok, message = false, nil
	Profiles.update(player, function(d)
		if owns(player, d, item) then
			message = "Ya lo tienes"
		elseif item.coins and d.coins < item.coins then
			message = "Te faltan " .. (item.coins - d.coins) .. " monedas"
		elseif item.gems and d.gems < item.gems then
			message = "Te faltan " .. (item.gems - d.gems) .. " gemas"
		else
			d.coins -= item.coins or 0
			d.gems -= item.gems or 0
			d.owned[id] = true
			d.equipped[item.kind] = id
			ok = true
			local shop = Enum.AnalyticsEconomyTransactionType.Shop
			Analytics.economy(player, false, "Monedas", item.coins or 0, d.coins, shop, id)
			Analytics.economy(player, false, "Gemas", item.gems or 0, d.gems, shop, id)
		end
	end)
	return ok, message
end

-- id = "" quita la mascota o, con kind = "title", el título (lo único que se puede llevar sin nada puesto).
function Economy.equip(player: Player, id: string, kind: string?): (boolean, string?)
	local item = Catalog.itemById[id]
	local ok = false
	Profiles.update(player, function(d)
		if id == "" then
			d.equipped[if kind == "title" then "title" else "pet"] = nil
			ok = true
		elseif item and owns(player, d, item) then
			d.equipped[item.kind] = id
			ok = true
		end
	end)
	return ok, if ok then nil else "Todavía no lo tienes"
end

-- Lobbies lo pone: con los cartones cambiados a mitad de partida, los de la partida cambian al momento.
local cardsHandler: ((Player, number) -> ())? = nil
function Economy.setCardsHandler(fn: (Player, number) -> ())
	cardsHandler = fn
end

function Economy.saveSettings(player: Player, s: any)
	if typeof(s) ~= "table" then
		return
	end
	local function volume(v, old)
		return if typeof(v) == "number" and v == v then math.clamp(v, 0, 1) else old
	end
	local cards = nil
	Profiles.update(player, function(d)
		d.settings.music = volume(s.music, d.settings.music)
		d.settings.sfx = volume(s.sfx, d.settings.sfx)
		if typeof(s.cards) == "number" and s.cards == s.cards then
			cards = math.clamp(math.floor(s.cards), 1, Bingo.MAX_CARDS)
			d.settings.cards = cards
		end
		if typeof(s.calm) == "boolean" then
			d.settings.calm = s.calm
		end
		if typeof(s.voice) == "boolean" then
			d.settings.voice = s.voice
		end
	end)
	if cards and cardsHandler then
		cardsHandler(player, cards)
	end
end

-- Cartones con los que juega en cada partida (los elige él, gratis).
function Economy.cardCount(player: Player): number
	local d = Profiles.get(player)
	local n = d and d.settings.cards
	return if typeof(n) == "number" then math.clamp(n, 1, Bingo.MAX_CARDS) else Bingo.DEFAULT_CARDS
end

-- Pases y productos de Robux --------------------------------------------------------------

local function setPass(player: Player, key: string)
	passes[player] = passes[player] or {}
	passes[player][key] = true
	Profiles.setExtra(player, "passes", passes[player])
	if key == "vip" then
		if passesChecked[player] then
			Profiles.update(player, function(d)
				refresh(player, d)
			end)
		end
		player:SetAttribute("Vip", true) -- la etiqueta VIP del cartel de la cabeza (Titles.client)
	end
end

local function grantProduct(player: Player, key: string)
	local product = Catalog.PRODUCTS[key]
	Profiles.update(player, function(d)
		if key == "coins2x" then
			d.x2 += Catalog.X2_CHARGES -- se activan cuando quiera (POTENCIADORES)
		elseif key == "hint3" then
			d.hint += Catalog.HINTS
			Analytics.economy(player, true, "Lupas", Catalog.HINTS, d.hint, Enum.AnalyticsEconomyTransactionType.IAP, key)
		elseif product.item then
			local item = Catalog.itemById[product.item]
			d.owned[item.id] = true
			d.equipped[item.kind] = item.id
		end
	end)
	notify(player, "¡Listo! Ya tienes " .. product.name)
end

local productKeyById = {}
for key, product in Catalog.PRODUCTS do
	if product.id ~= 0 then
		productKeyById[product.id] = key
	end
end

-- Se entrega una sola vez por compra (recibos guardados) y solo se confirma a Roblox cuando quedó guardado;
-- si no, Roblox lo reintenta más tarde.
MarketplaceService.ProcessReceipt = function(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local key = productKeyById[info.ProductId]
	if not player or not key or not Profiles.get(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local fresh = false
	Profiles.update(player, function(d)
		if not table.find(d.receipts, info.PurchaseId) then
			table.insert(d.receipts, info.PurchaseId)
			if #d.receipts > 50 then
				table.remove(d.receipts, 1)
			end
			fresh = true
		end
	end)
	if fresh then
		grantProduct(player, key)
	end
	if Profiles.save(player) or (RunService:IsStudio() and not Profiles.canSave(player)) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	if not purchased then
		return
	end
	for key, pass in Catalog.PASSES do
		if pass.id == passId then
			setPass(player, key)
			notify(player, "¡Ya tienes " .. pass.name .. "!")
		end
	end
end)

-- En Studio, lo que todavía no tiene id de Roblox se «compra» gratis para poder probarlo.
function Economy.simulate(player: Player, kind: string, key: string): boolean
	if not RunService:IsStudio() then
		return false
	end
	local pass, product = Catalog.PASSES[key], Catalog.PRODUCTS[key]
	if kind == "pass" and pass and pass.id == 0 then
		setPass(player, key)
		notify(player, "(Prueba en Studio) ¡Ya tienes " .. pass.name .. "!")
		return true
	elseif kind == "product" and product and product.id == 0 then
		grantProduct(player, key)
		return true
	end
	return false
end

local function onPlayer(player: Player)
	for key, pass in Catalog.PASSES do
		if pass.id ~= 0 then
			-- a veces la consulta a Roblox falla: se reintenta, para no dejar a quien pagó sin sus ventajas
			for attempt = 1, 3 do
				local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.id)
				if ok then
					if has then
						setPass(player, key)
					end
					break
				end
				task.wait(attempt * 2)
				if not player.Parent then
					return -- se fue mientras tanto
				end
			end
		end
	end
	passesChecked[player] = true
	Profiles.setExtra(player, "passes", passes[player] or {})
end
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
Players.PlayerRemoving:Connect(function(player)
	passes[player], passesChecked[player] = nil, nil
end)

-- Bonus de amigo: el atributo «Friends» de cada jugador dice cuántos amigos de Roblox suyos hay en el servidor
-- (Economy.reward da FRIEND_BONUS si hay alguno; el cliente lo enseña en POTENCIADORES).
local friendsOf: { [any]: { [any]: boolean } } = {}
local function countFriends(player)
	local n = 0
	for _ in friendsOf[player] or {} do
		n += 1
	end
	player:SetAttribute("Friends", n)
end
local function befriend(a, b)
	friendsOf[a] = friendsOf[a] or {}
	friendsOf[b] = friendsOf[b] or {}
	friendsOf[a][b], friendsOf[b][a] = true, true
	countFriends(a)
	countFriends(b)
end
local function forget(player)
	local mine = friendsOf[player] or {}
	friendsOf[player] = nil
	for other in mine do
		if friendsOf[other] then
			friendsOf[other][player] = nil
			countFriends(other)
		end
	end
end
-- Autocomprobación en Studio: dos amigos que entran se cuentan uno al otro, y al irse uno el otro deja de contarlo.
if RunService:IsStudio() then
	local function fake()
		return { SetAttribute = function(self, k, v)
			self[k] = v
		end }
	end
	local a, b, c = fake(), fake(), fake()
	befriend(a, b)
	befriend(a, c)
	befriend(a, b)
	assert(a.Friends == 2 and b.Friends == 1 and c.Friends == 1, "Amigos: al juntarse")
	forget(a)
	assert(b.Friends == 0 and c.Friends == 0 and friendsOf[a] == nil and next(friendsOf[b]) == nil, "Amigos: al irse uno")
	friendsOf = {}
end
local function findFriends(player: Player)
	player:SetAttribute("Friends", 0)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local ok, yes = pcall(player.IsFriendsWithAsync, player, other.UserId)
			if ok and yes and player.Parent and other.Parent then -- los dos siguen aquí tras la consulta
				befriend(player, other)
			end
		end
	end
end
Players.PlayerAdded:Connect(findFriends)
for _, player in Players:GetPlayers() do
	task.spawn(findFriends, player)
end
Players.PlayerRemoving:Connect(forget)

-- Al cargar el perfil: premios de nivel que falten y, ya sabiendo si es VIP, misiones del día y semana del ranking.
local function onLoaded(player: Player)
	-- antes de esperar a los pases: así ninguna subida llega antes que la puesta al día de un perfil de antes
	local paid, titles, coins, gems = nil, {}, 0, 0
	Profiles.update(player, function(d)
		paid = settleLevels(d, false) -- aún no se sabe si es VIP (solo paga perfiles de antes de los premios de nivel)
		titles = earn(d) -- p. ej. quien ya pasó del nivel 10 antes de que hubiera títulos
		coins, gems = d.coins, d.gems
	end)
	if paid and (paid.coins > 0 or paid.gems > 0 or #paid.items > 0 or #titles > 0) then
		local gameplay = Enum.AnalyticsEconomyTransactionType.Gameplay
		Analytics.economy(player, true, "Monedas", paid.coins, coins, gameplay, "SubirNivel")
		Analytics.economy(player, true, "Gemas", paid.gems, gems, gameplay, "SubirNivel")
		local parts = {}
		for _, item in paid.items do
			table.insert(parts, item.name)
		end
		for _, item in titles do
			table.insert(parts, "título «" .. item.name .. "»")
		end
		if paid.coins > 0 then
			table.insert(parts, "+" .. paid.coins .. " monedas")
		end
		if paid.gems > 0 then
			table.insert(parts, "+" .. paid.gems .. " gemas")
		end
		local where = if #paid.items > 0 or #titles > 0 then ". Ya están en la tienda." else "."
		notify(player, "Premios por tu nivel: " .. table.concat(parts, ", ") .. where)
	end
	local start = os.clock()
	while not passesChecked[player] and player.Parent and os.clock() - start < 10 do
		task.wait(0.1)
	end
	Profiles.update(player, function(d)
		refresh(player, d)
	end)
	-- insignias de lo que ya se había logrado antes de que existieran
	local d = Profiles.get(player)
	if d then
		if d.stats.stages > 0 then
			Economy.badge(player, "stage")
		end
		if d.stats.wins > 0 then
			Economy.badge(player, "bingo")
		end
		if d.level >= 10 then
			Economy.badge(player, "level10")
		end
	end
end
Profiles.Loaded:Connect(onLoaded)
for _, player in Players:GetPlayers() do
	if Profiles.get(player) then
		task.spawn(onLoaded, player)
	end
end

-- «Monedas x2» solo corre durante tus partidas: mientras tienes cartones en una que se juega (atributo Playing, lo
-- pone Lobbies); en la plaza, la tienda o entre partidas se queda quieto. A medianoche (UTC) salen las misiones
-- nuevas sin esperar a jugar.
task.spawn(function()
	while true do
		task.wait(10)
		local today, week = Catalog.day(), Catalog.week()
		for _, player in Players:GetPlayers() do
			local d = Profiles.get(player)
			local stale = passesChecked[player] and (d and (d.missions.day ~= today or d.week.id ~= week))
			local running = d and d.boost > 0 and player:GetAttribute("Playing") ~= nil
			if d and (running or stale) then
				Profiles.update(player, function(data)
					if running then
						data.boost = math.max(0, data.boost - 10)
					end
					if stale then
						refresh(player, data)
					end
				end)
			end
		end
	end
end)

-- Remotes ------------------------------------------------------------------------------

local lastCall: { [Player]: number } = {}
local function calm(player: Player): boolean -- evita que un cliente sature el servidor
	local t = os.clock()
	if t - (lastCall[player] or 0) < 0.2 then
		return false
	end
	lastCall[player] = t
	return true
end
Players.PlayerRemoving:Connect(function(player)
	lastCall[player] = nil
end)

Remotes.Buy.OnServerInvoke = function(player, id)
	if not calm(player) or typeof(id) ~= "string" then
		return false
	end
	return Economy.buy(player, id)
end
Remotes.Equip.OnServerInvoke = function(player, id, kind)
	if not calm(player) or typeof(id) ~= "string" or (kind ~= nil and typeof(kind) ~= "string") then
		return false
	end
	return Economy.equip(player, id, kind)
end
Remotes.ClaimMission.OnServerInvoke = function(player, index)
	if not calm(player) or typeof(index) ~= "number" then
		return false
	end
	return Economy.claimMission(player, index)
end
Remotes.ClaimDaily.OnServerInvoke = function(player)
	if not calm(player) then
		return false
	end
	return Economy.claimDaily(player)
end
Remotes.Boost.OnServerInvoke = function(player, action)
	if not calm(player) or (action ~= "activate" and action ~= "buy") then
		return false
	end
	return Economy.boost(player, action)
end
Remotes.SimulatePurchase.OnServerInvoke = function(player, kind, key)
	if not calm(player) or typeof(kind) ~= "string" or typeof(key) ~= "string" then
		return false
	end
	return Economy.simulate(player, kind, key)
end
-- AJUSTES llega con cada toque. Se aplica al momento; lo que llegue en los SETTINGS_GAP s siguientes se junta (lo
-- último de cada ajuste) y se aplica al acabar: un cliente no satura el servidor y un toque rápido no se pierde.
local SETTINGS_GAP = 0.25
local SETTING_KEYS = { "music", "sfx", "cards", "calm", "voice" }
local queuedSettings: { [Player]: { [string]: any } } = {}
Remotes.SaveSettings.OnServerEvent:Connect(function(player, s)
	if typeof(s) ~= "table" then
		return
	end
	local queued = queuedSettings[player]
	if queued then
		for _, k in SETTING_KEYS do
			if s[k] ~= nil then
				queued[k] = s[k]
			end
		end
		return
	end
	Economy.saveSettings(player, s)
	queuedSettings[player] = {}
	task.delay(SETTINGS_GAP, function()
		local rest = queuedSettings[player]
		queuedSettings[player] = nil
		if rest and next(rest) ~= nil and player.Parent then
			Economy.saveSettings(player, rest)
		end
	end)
end)
-- reason = "done" (lo terminó) o "skip" (lo saltó); step = hasta qué paso llegó. Solo cuenta la primera vez (repetirlo
-- desde AJUSTES no cambia nada, y un cliente que lo mande sin parar tampoco).
Remotes.TutorialDone.OnServerEvent:Connect(function(player, reason, step)
	local d = Profiles.get(player)
	if not d or d.tutorial then
		return
	end
	local first = false
	Profiles.update(player, function(data)
		first = not data.tutorial
		data.tutorial = true
	end)
	if first then
		local done = reason == "done"
		if done then
			Analytics.onboarding(player, 3)
		end
		local reached = if typeof(step) == "number" and step == step then math.clamp(math.floor(step), 0, 20) else 0
		Analytics.custom(player, "Tutorial", { if done then "Completado" else "Saltado", reached })
	end
end)

return Economy

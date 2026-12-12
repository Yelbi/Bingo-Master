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
-- monedas ya las pagó la regla de antes (50 por nivel). Sin el bono VIP. Devuelve lo que dio.
local function settleLevels(d): { coins: number, gems: number, items: { any } }
	local paid = { coins = 0, gems = 0, items = {} }
	local currency = d.levelReward ~= nil
	for level = (d.levelReward or 1) + 1, d.level do
		local r = Catalog.levelReward(level)
		local coins = if currency then r.coins else 0
		local gems = if currency then r.gems else r.gems - Catalog.LEVEL_GEMS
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

-- Monedas y XP por jugar (con el VIP y Monedas x2). Devuelve monedas dadas, XP y si subió de nivel.
-- sku = de dónde salen, para la analítica (Etapa1, Partida…).
function Economy.reward(player: Player, coins: number, xp: number, sku: string): (number, number, boolean)
	local given, levelUp, balance, gemBalance, level = 0, false, 0, 0, 0
	local paid = { coins = 0, gems = 0 }
	Profiles.update(player, function(d)
		refresh(player, d)
		local mult = 1 + (if Economy.hasPass(player, "vip") then Catalog.VIP_BONUS else 0)
		if d.boost > 0 then
			mult *= 2
		end
		given = math.round(coins * mult)
		d.coins += given
		d.week.coins += given
		d.xp += xp
		while d.xp >= Catalog.xpToNext(d.level) do
			d.xp -= Catalog.xpToNext(d.level)
			d.level += 1
			levelUp = true
		end
		paid = settleLevels(d)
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
		-- en Navidad, cada partida cuenta para el cartón y el marcador de Navidad (se quedan para siempre)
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
		notify(player, "¡Regalo de Navidad! Ya tienes el cartón y el marcador de Navidad: póntelos en la TIENDA")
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

function Economy.useWild(player: Player): boolean
	local ok, left = false, 0
	Profiles.update(player, function(d)
		if d.wild > 0 then
			d.wild -= 1
			ok, left = true, d.wild
		end
	end)
	if ok then
		Analytics.economy(player, false, "Comodines", 1, left, Enum.AnalyticsEconomyTransactionType.Gameplay, "Comodin")
	end
	return ok
end

function Economy.claimDaily(player: Player): (boolean, string?)
	local today, given, d = Catalog.day(), nil, nil
	Profiles.update(player, function(data)
		if data.daily.day == today then
			return
		end
		local streak = if data.daily.day == today - 1 then data.daily.streak % #Catalog.DAILY + 1 else 1
		data.daily = { day = today, streak = streak }
		given = Catalog.DAILY[streak]
		data.coins += given.coins or 0
		data.gems += given.gems or 0
		d = data
	end)
	if given and d then
		local timed, sku = Enum.AnalyticsEconomyTransactionType.TimedReward, "Dia" .. d.daily.streak
		Analytics.economy(player, true, "Monedas", given.coins or 0, d.coins, timed, sku)
		Analytics.economy(player, true, "Gemas", given.gems or 0, d.gems, timed, sku)
	end
	return given ~= nil, if given then nil else "Ya la reclamaste hoy"
end

function Economy.claimMission(player: Player, index: number): (boolean, string?)
	local ok = false
	Profiles.update(player, function(d)
		local m = d.missions.list[index]
		local def = m and Catalog.missionById[m.id]
		if def and d.missions.day == Catalog.day() and not m.claimed and m.progress >= def.goal then
			m.claimed = true
			d.gems += def.gems
			ok = true
			Analytics.economy(player, true, "Gemas", def.gems, d.gems, Enum.AnalyticsEconomyTransactionType.Gameplay, def.id)
		end
	end)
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

-- id = "" quita la mascota (es lo único que se puede llevar sin nada puesto).
function Economy.equip(player: Player, id: string): (boolean, string?)
	local item = Catalog.itemById[id]
	local ok = false
	Profiles.update(player, function(d)
		if id == "" then
			d.equipped.pet = nil
			ok = true
		elseif item and owns(player, d, item) then
			d.equipped[item.kind] = id
			ok = true
		end
	end)
	return ok, if ok then nil else "Todavía no lo tienes"
end

function Economy.saveSettings(player: Player, s: any)
	if typeof(s) ~= "table" then
		return
	end
	local function volume(v, old)
		return if typeof(v) == "number" and v == v then math.clamp(v, 0, 1) else old
	end
	Profiles.update(player, function(d)
		d.settings.music = volume(s.music, d.settings.music)
		d.settings.sfx = volume(s.sfx, d.settings.sfx)
		if typeof(s.cards) == "number" and s.cards == s.cards then
			d.settings.cards = math.clamp(math.floor(s.cards), 1, Bingo.MAX_CARDS)
		end
		if typeof(s.calm) == "boolean" then
			d.settings.calm = s.calm
		end
		if typeof(s.voice) == "boolean" then
			d.settings.voice = s.voice
		end
	end)
end

-- Cartones con los que juega en cada partida (los elige él, gratis).
function Economy.cardCount(player: Player): number
	local d = Profiles.get(player)
	local n = d and d.settings.cards
	return if typeof(n) == "number" then math.clamp(n, 1, Bingo.MAX_CARDS) else Bingo.DEFAULT_CARDS
end

-- Pases y productos de Robux --------------------------------------------------------------

local function vipTag(character: Model?)
	local head = character and character:WaitForChild("Head", 5)
	if not head or head:FindFirstChild("VipTag") then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "VipTag"
	gui.Size = UDim2.fromOffset(56, 22)
	gui.StudsOffset = Vector3.new(0, 2.4, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 90
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromHex("#FFC53D")
	label.TextColor3 = Color3.fromHex("#0B1026")
	label.Text = "VIP"
	label.TextScaled = true
	label.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	Instance.new("UICorner", label).CornerRadius = UDim.new(0, 6)
	label.Parent = gui
	gui.Parent = head
end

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
		if player.Character then
			task.spawn(vipTag, player.Character)
		end
	end
end

local function grantProduct(player: Player, key: string)
	local product = Catalog.PRODUCTS[key]
	Profiles.update(player, function(d)
		if key == "coins2x" then
			d.boost += Catalog.BOOST_SECONDS
		elseif key == "wild3" then
			d.wild += 3
			Analytics.economy(player, true, "Comodines", 3, d.wild, Enum.AnalyticsEconomyTransactionType.IAP, key)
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
	player.CharacterAdded:Connect(function(character)
		if Economy.hasPass(player, "vip") then
			vipTag(character)
		end
	end)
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

-- Al cargar el perfil: premios de nivel que falten y, ya sabiendo si es VIP, misiones del día y semana del ranking.
local function onLoaded(player: Player)
	-- antes de esperar a los pases: así ninguna subida llega antes que la puesta al día de un perfil de antes
	local paid, coins, gems = nil, 0, 0
	Profiles.update(player, function(d)
		paid = settleLevels(d)
		coins, gems = d.coins, d.gems
	end)
	if paid and (paid.coins > 0 or paid.gems > 0 or #paid.items > 0) then
		local gameplay = Enum.AnalyticsEconomyTransactionType.Gameplay
		Analytics.economy(player, true, "Monedas", paid.coins, coins, gameplay, "SubirNivel")
		Analytics.economy(player, true, "Gemas", paid.gems, gems, gameplay, "SubirNivel")
		local parts = {}
		for _, item in paid.items do
			table.insert(parts, item.name)
		end
		if paid.coins > 0 then
			table.insert(parts, "+" .. paid.coins .. " monedas")
		end
		if paid.gems > 0 then
			table.insert(parts, "+" .. paid.gems .. " gemas")
		end
		local where = if #paid.items > 0 then ". Los objetos ya están en la tienda." else "."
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

-- «Monedas x2» solo corre mientras juegas. A medianoche (UTC) salen las misiones nuevas sin esperar a jugar.
task.spawn(function()
	while true do
		task.wait(10)
		local today, week = Catalog.day(), Catalog.week()
		for _, player in Players:GetPlayers() do
			local d = Profiles.get(player)
			local stale = passesChecked[player] and (d and (d.missions.day ~= today or d.week.id ~= week))
			if d and (d.boost > 0 or stale) then
				Profiles.update(player, function(data)
					data.boost = math.max(0, data.boost - 10)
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
Remotes.Equip.OnServerInvoke = function(player, id)
	if not calm(player) or typeof(id) ~= "string" then
		return false
	end
	return Economy.equip(player, id)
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
Remotes.SimulatePurchase.OnServerInvoke = function(player, kind, key)
	if not calm(player) or typeof(kind) ~= "string" or typeof(key) ~= "string" then
		return false
	end
	return Economy.simulate(player, kind, key)
end
Remotes.SaveSettings.OnServerEvent:Connect(Economy.saveSettings)
-- reason = "done" (lo terminó) o "skip" (lo saltó); step = hasta qué paso llegó. Solo cuenta la primera vez.
Remotes.TutorialDone.OnServerEvent:Connect(function(player, reason, step)
	local first = false
	Profiles.update(player, function(d)
		first = not d.tutorial
		d.tutorial = true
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

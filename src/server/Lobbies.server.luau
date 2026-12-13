-- Lobbies siempre activos mientras tengan jugadores: partida → 3 etapas → ganadores → 30 s → siguiente.
-- Todo se decide aquí; el cliente solo muestra el estado y manda sus marcas al cantar.
--
-- Estado que ven los clientes (atributos de ReplicatedStorage.LobbyState.<lobby>):
--   Phase "idle" | "waiting" | "playing" | "results", NextAt (hora del servidor), Players,
--   GameId, Mode, Figures ("2,1,3": figura sorteada en cada etapa, 0 = la etapa no es de figura),
--   Stage (1-3), Drawn ("12,5,40"), Winners (JSON: {{{id, name}, …}, {…}, {…}}: quién ganó cada etapa),
--   NextMode (el modo de la próxima partida: se sortea al empezar la espera, para anunciarlo)
--   NextBall (hora del servidor de la próxima bola, mientras se juega), Interval (s entre bolas de esta partida),
--   Upcoming (la bola que saldrá después: el cantor de cada cliente prepara su voz antes),
--   Turbo (la partida va en turbo), VotesNormal y VotesTurbo (votos para la próxima partida),
--   Showcase (JSON {game, stage, ends, call, stageName, winners = {{id, name}}}: mientras se enseña a quien ganó),
--   Falta1 (cuántos tienen un cartón a 1 número de la etapa, contando lo que ya salió: lo enseñan las pantallas)
-- Los lobbies cerrados (Bingo.LOBBIES, open = false) tienen su carpeta pero nunca juegan ni dejan entrar.
-- Y en cada jugador: Lobby (clave), Cards (JSON: {game, mode, cards}), Travel (clave, mientras cruza un portal)
-- Vote ("normal" | "turbo": su voto para la próxima partida), Hint (id de la partida en la que usó una pista: hasta
-- que acaba, su cliente resalta el último número en sus cartones; ver Remotes.UseHint) y Playing (id de la partida
-- en la que tiene cartones, mientras se juega: solo entonces corre su «Monedas x2», ver Economy).
-- La partida la cobra quien juega: marcar un número (Remotes.Marked) o ganar una etapa. Quien no toca nada, no.
-- Cada jugador tiene en cada partida un montón de Bingo.MAX_CARDS cartones y juega los primeros que elija: cambiar
-- cuántos (Economy.saveSettings) vale al momento, también a mitad de partida, y quitar y volver a poner devuelve
-- los mismos. Completar la etapa 1 o 2 cuando ya la ganó otro da el premio de consolación (Remotes.LateClaim).
-- Al cantar una etapa, Remotes.Winner avisa a todo el lobby (con quién ganó, para ver su avatar) y ya no sale bola:
-- los demás tienen TIE_WINDOW s para cantarla también (empate). Luego el juego se para y se enseña a quienes la
-- ganaron (Showcase: la cámara de cada cliente va a ellos, Winners.client.luau); mientras, se puede reaccionar
-- (Remotes.React, con los dibujos de Bingo.REACTIONS): el servidor lo reparte a todos.
--
-- Turbo: en los lobbies de cada modo, mientras se espera, se vota NORMAL o TURBO; gana turbo solo si tiene
-- más votos (empate = normal). El lobby principal siempre juega normal.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Bingo = require(ReplicatedStorage.Shared.Bingo)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local World = require(script.Parent.World)
local Economy = require(script.Parent.Economy)
local Analytics = require(script.Parent.Analytics)
local Remotes = ReplicatedStorage.Remotes

local FIRST_WAIT = 15 -- s hasta la primera partida cuando alguien entra a un lobby vacío
local BETWEEN_GAMES = 30 -- s entre partidas, mientras se muestran los ganadores
local GRACE_TICKS = 5 -- turnos extra para cantar después de la última bola
local TIE_WINDOW = 5 -- s tras el primer canto de una etapa en los que otros aún la pueden cantar (empate)
local SHOW_SECONDS = 6 -- s que se enseña a quien ganó la etapa…
local SHOW_EXTRA = 3 -- …más estos por cada ganador más…
local SHOW_MAX = 12 -- …hasta este máximo
local REACT_GRACE = 2 -- s después de enseñarlos en los que aún se aceptan reacciones (las que iban de camino)
local REACT_GAP = 1 -- s entre dos reacciones de un mismo jugador

local now = function()
	return workspace:GetServerTimeNow()
end

local state = Instance.new("Folder")
state.Name = "LobbyState"
local lobbies = {}
for _, info in Bingo.LOBBIES do
	local folder = Instance.new("Folder")
	folder.Name = info.key
	folder:SetAttribute("Phase", "idle")
	folder:SetAttribute("Players", 0)
	folder.Parent = state
	lobbies[info.key] = { info = info, folder = folder, members = {}, game = nil, lastMode = nil, nextMode = nil, reactUntil = 0 }
end
state.Parent = ReplicatedStorage
local gameCount = 0 -- único entre lobbies: el cliente lo usa para saber si sus marcas siguen valiendo

local function lobbyOf(player: Player)
	local key = player:GetAttribute("Lobby")
	return if key then lobbies[key] else nil
end

local function countMembers(lobby): number
	local n = 0
	for _ in lobby.members do
		n += 1
	end
	return n
end

-- Los cartones de cada jugador se guardan por partida: salir y volver no cambia los cartones.
local function deal(lobby, player: Player)
	local g = lobby.game
	if not g then
		player:SetAttribute("Cards", nil)
		player:SetAttribute("Playing", nil)
		return
	end
	local cards = g.cards[player.UserId]
	if not cards then
		local pile = Bingo.deal(g.mode, Bingo.MAX_CARDS) -- en el británico, la tira entera: ningún número se repite
		g.piles[player.UserId] = pile
		cards = table.move(pile, 1, Economy.cardCount(player), 1, {})
		g.cards[player.UserId] = cards
		Analytics.gameStep(player, g.id, 1, g.mode.key)
	end
	player:SetAttribute("Cards", HttpService:JSONEncode({ game = g.id, mode = g.mode.key, cards = cards }))
	player:SetAttribute("Playing", g.id)
	if g.hints[player.UserId] then
		player:SetAttribute("Hint", g.id) -- vuelve a la partida en la que usó la pista (también tras salir del juego)
	end
end

local function publishWinners(lobby)
	local out = {}
	for s = 1, 3 do
		local list = {}
		for userId, name in lobby.game.winners[s] do
			table.insert(list, { id = userId, name = name })
		end
		table.sort(list, function(a, b)
			return a.name < b.name
		end)
		out[s] = list
	end
	lobby.folder:SetAttribute("Winners", HttpService:JSONEncode(out))
end

-- Cuenta los votos de quienes están en el lobby; devuelve normal, turbo.
local function countVotes(lobby): (number, number)
	local normal, turbo = 0, 0
	for player in lobby.members do
		local vote = player:GetAttribute("Vote")
		normal += if vote == "normal" then 1 else 0
		turbo += if vote == "turbo" then 1 else 0
	end
	lobby.folder:SetAttribute("VotesNormal", normal)
	lobby.folder:SetAttribute("VotesTurbo", turbo)
	return normal, turbo
end

local function leave(player: Player)
	local lobby = lobbyOf(player)
	player:SetAttribute("Vote", nil)
	player:SetAttribute("Playing", nil)
	if lobby then
		lobby.members[player] = nil
		lobby.folder:SetAttribute("Players", countMembers(lobby))
		countVotes(lobby)
	end
end

-- Cada modo tiene su mapa lejos de la plaza (más allá del radio de streaming): antes del salto se le manda al
-- cliente lo que hay alrededor de su sitio, para que no llegue a un hueco. La cortina tapa la espera.
local function preload(player: Player, spot: CFrame)
	pcall(player.RequestStreamAroundAsync, player, spot.Position, 2)
end

-- Ir a un lobby (o, si ya estás en él, volver a su entrada: para quien se pierde explorando).
local function joinNow(player: Player, key: string)
	local spot = World.spawnFor(key)
	preload(player, spot)
	if not player.Parent then
		return
	end
	if player:GetAttribute("Lobby") ~= key then
		leave(player)
		local lobby = lobbies[key]
		lobby.members[player] = true
		player:SetAttribute("Lobby", key)
		lobby.folder:SetAttribute("Players", countMembers(lobby))
		deal(lobby, player)
		Analytics.onboarding(player, 2)
	end
	World.place(player, spot)
end

-- Un viaje cada vez: dos a la vez (menú y portal, o dos toques seguidos) se pisaban el sitio de llegada.
local joining: { [Player]: boolean } = {}
local function join(player: Player, key: string): boolean
	if joining[player] then
		return false
	end
	joining[player] = true
	local ok, err = pcall(joinNow, player, key)
	joining[player] = nil
	if not ok then
		warn("Lobbies: no se pudo llevar a " .. player.Name .. " a " .. key .. ": " .. tostring(err))
	end
	return ok
end

-- Espera hasta la hora t; devuelve false si el lobby se queda vacío antes.
local function waitUntil(lobby, t: number): boolean
	while now() < t do
		if next(lobby.members) == nil then
			return false
		end
		task.wait(0.25)
	end
	return true
end

-- Cuántos del lobby están a 1 bola de la etapa en algún cartón (con lo que salió, lo hayan marcado o no).
local function countNear(lobby, g): number
	local count = 0
	for player in lobby.members do
		for _, card in g.cards[player.UserId] or {} do
			if Bingo.missing(g.mode, g.stage, g.figures[g.stage], card, g.called) == 1 then
				count += 1
				break
			end
		end
	end
	return count
end

-- El juego se para para enseñar a quienes ganaron la etapa: la cámara de todo el lobby va a cada uno
-- (Winners.client.luau) y se puede reaccionar. Mientras, ni salen bolas ni se canta.
local function showcase(lobby, g)
	g.showing = true
	local list = {}
	for userId, name in g.winners[g.stage] do
		table.insert(list, { id = userId, name = name })
	end
	table.sort(list, function(a, b)
		return a.name < b.name
	end)
	local seconds = math.min(SHOW_SECONDS + SHOW_EXTRA * (#list - 1), SHOW_MAX)
	lobby.reactUntil = os.clock() + seconds + REACT_GRACE
	lobby.folder:SetAttribute("Showcase", HttpService:JSONEncode({
		game = g.id, stage = g.stage, ends = now() + seconds, winners = list,
		call = Bingo.callText(g.mode, g.stage), stageName = Bingo.stageName(g.mode, g.stage, g.figures[g.stage]),
	}))
	waitUntil(lobby, now() + seconds)
	lobby.folder:SetAttribute("Showcase", nil)
	g.showing = false
end

-- La partida `id` se acabó: sus pistas también, y quien tenía cartones en ella deja de estar jugando.
local function release(id: number)
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Hint") == id then
			player:SetAttribute("Hint", nil)
		end
		if player:GetAttribute("Playing") == id then
			player:SetAttribute("Playing", nil)
		end
	end
end

local function playGame(lobby)
	local key = lobby.nextMode or lobby.info.mode or Bingo.randomMode(lobby.lastMode)
	lobby.nextMode = nil
	lobby.folder:SetAttribute("NextMode", nil)
	lobby.lastMode = key
	gameCount += 1
	local mode = Bingo.MODES[key]
	local g = {
		id = gameCount, mode = mode, cards = {}, called = {}, list = {},
		piles = {}, -- [UserId] = sus Bingo.MAX_CARDS cartones de esta partida; cards[UserId] son los primeros que juega
		late = {}, -- ["UserId:etapa"] = true: ya cobró el premio de consolación de esa etapa (Remotes.LateClaim)
		stage = 1, figures = Bingo.pickFigures(mode, Catalog.christmas()), winners = { {}, {}, {} },
		closeAt = nil :: number?, -- hora a la que se cierra la etapa que alguien ya cantó (ver Claim)
		showing = false, -- se está enseñando a quien ganó la etapa
		hints = {}, -- [UserId] = true: usó una pista en esta partida (Remotes.UseHint)
		active = {}, -- [UserId] = true: marcó algún número (Remotes.Marked); quien no toca nada no cobra la partida
		earned = {}, -- [UserId] = { coins, xp, levelUp }: para el resumen del final
	}
	lobby.game = g
	local f = lobby.folder
	local normal, turbo = countVotes(lobby)
	local fast = lobby.info.mode ~= nil and turbo > normal
	local interval = Bingo.intervalOf(mode, fast)
	for player in lobby.members do
		player:SetAttribute("Vote", nil) -- cada partida se vota de nuevo
	end
	countVotes(lobby)
	f:SetAttribute("Turbo", fast)
	f:SetAttribute("Interval", interval)
	f:SetAttribute("GameId", g.id)
	f:SetAttribute("Mode", key)
	f:SetAttribute("Figures", table.concat(g.figures, ","))
	f:SetAttribute("Stage", 1)
	f:SetAttribute("Drawn", "")
	f:SetAttribute("Falta1", 0)
	publishWinners(lobby)
	f:SetAttribute("Phase", "playing")
	for player in lobby.members do
		deal(lobby, player)
	end

	local order = Bingo.shuffledBalls(mode)
	f:SetAttribute("Upcoming", order[1])
	local nextBall, spare = 1, 0
	while next(lobby.members) ~= nil do
		local ballAt = now() + interval
		f:SetAttribute("NextBall", ballAt) -- para la cuenta atrás de la bola en los clientes
		-- hasta la bola siguiente o, si alguien canta antes, hasta que se cierre su etapa
		while now() < (g.closeAt or ballAt) and next(lobby.members) ~= nil do
			task.wait(0.1)
		end
		if g.closeAt then
			-- quien la cantó a tiempo ya entró: se enseña a los ganadores y se pasa a la etapa siguiente
			showcase(lobby, g)
			if g.stage == 3 then
				break
			end
			g.stage += 1
			g.closeAt = nil
			f:SetAttribute("Stage", g.stage)
			f:SetAttribute("Falta1", countNear(lobby, g))
		elseif nextBall <= #order then
			local n = order[nextBall]
			nextBall += 1
			g.called[n] = true
			table.insert(g.list, n)
			f:SetAttribute("Drawn", table.concat(g.list, ","))
			f:SetAttribute("Upcoming", order[nextBall])
			f:SetAttribute("Falta1", countNear(lobby, g))
		else
			spare += 1
			if spare > GRACE_TICKS then
				break
			end
		end
	end
	lobby.game = nil
	release(g.id) -- la pista dura hasta el final de su partida, y el x2 deja de correr
	f:SetAttribute("NextBall", nil)
	f:SetAttribute("Upcoming", nil)
	f:SetAttribute("Falta1", nil)
	f:SetAttribute("Phase", "results")
	-- quien jugó hasta el final (marcó algo o ganó una etapa) cobra la partida y ve su resumen
	for player in lobby.members do
		if g.cards[player.UserId] and (g.active[player.UserId] or g.earned[player.UserId]) then
			Analytics.gameStep(player, g.id, 2, key)
			local coins, xp, up = Economy.gamePlayed(player, key)
			local e = g.earned[player.UserId] or { coins = 0, xp = 0, levelUp = false }
			Remotes.Summary:FireClient(player, { game = g.id, coins = e.coins + coins, xp = e.xp + xp, levelUp = e.levelUp or up })
		end
	end
end

local function runLobby(lobby)
	local first = true
	while true do
		if next(lobby.members) == nil then
			lobby.folder:SetAttribute("Phase", "idle")
			lobby.folder:SetAttribute("NextMode", nil)
			first = true
			repeat
				task.wait(0.5)
			until next(lobby.members) ~= nil
		end
		local t = now() + (if first then FIRST_WAIT else BETWEEN_GAMES)
		-- el modo de la próxima se sortea ya: el panel de espera y las pantallas lo anuncian
		lobby.nextMode = lobby.info.mode or Bingo.randomMode(lobby.lastMode)
		lobby.folder:SetAttribute("NextMode", lobby.nextMode)
		lobby.folder:SetAttribute("NextAt", t)
		if first then
			lobby.folder:SetAttribute("Phase", "waiting")
		end
		if waitUntil(lobby, t) then
			local ok, err = pcall(playGame, lobby)
			if not ok then
				-- una partida con un fallo no puede dejar el lobby parado para siempre: se cierra y sigue la próxima
				warn("Lobbies: la partida de " .. lobby.info.key .. " falló: " .. tostring(err))
				if lobby.game then
					release(lobby.game.id)
				end
				lobby.game = nil
				lobby.folder:SetAttribute("NextBall", nil)
				lobby.folder:SetAttribute("Upcoming", nil)
				lobby.folder:SetAttribute("Showcase", nil)
				lobby.folder:SetAttribute("Falta1", nil)
				lobby.folder:SetAttribute("Phase", "results")
			end
			first = false
		end
	end
end

-- Elegir el lobby en el que ya estás te devuelve a su entrada.
Remotes.ChooseLobby.OnServerInvoke = function(player: Player, key: any): boolean
	if typeof(key) ~= "string" or not lobbies[key] or not lobbies[key].info.open then
		return false
	end
	return join(player, key)
end

-- Lo marcado en un cartón, de lo que manda el cliente (list = los números que marcó): solo cuenta lo que ya salió.
local function markedOn(g, card: { number }, list: any): { [number]: boolean }
	local has = {}
	if typeof(list) == "table" then
		for k = 1, math.min(#list, #card) do
			local n = list[k]
			if typeof(n) == "number" and g.called[n] then
				has[n] = true
			end
		end
	end
	return has
end

-- marks[i] = números que el jugador marcó en su cartón i. Solo cuentan los que ya salieron.
local lastClaim: { [Player]: number } = {}
Remotes.Claim.OnServerInvoke = function(player: Player, marks: any): (boolean, string?)
	local lobby = lobbyOf(player)
	local g = lobby and lobby.game
	if not g then
		return false, "No hay ninguna partida en juego"
	end
	if g.showing then
		return false, nil -- la etapa ya se cerró: se está enseñando a quien la ganó
	end
	if os.clock() - (lastClaim[player] or 0) < 0.4 then
		return false, nil
	end
	lastClaim[player] = os.clock()
	if g.winners[g.stage][player.UserId] then
		return true, nil
	end
	local cards = g.cards[player.UserId]
	if not cards or typeof(marks) ~= "table" then
		return false, nil
	end
	for i, card in cards do
		if Bingo.isComplete(g.mode, g.stage, g.figures[g.stage], card, markedOn(g, card, marks[i])) then
			local stage = g.stage
			g.winners[stage][player.UserId] = player.DisplayName
			if not g.closeAt then
				-- el primero: ya no sale bola, y los demás tienen TIE_WINDOW s para cantarla también
				g.closeAt = now() + TIE_WINDOW
				lobby.folder:SetAttribute("NextBall", nil)
			end
			publishWinners(lobby)
			local final = stage == #g.mode.stages
			local coins, xp, up = Economy.stageWon(player, stage, final)
			local e = g.earned[player.UserId] or { coins = 0, xp = 0, levelUp = false }
			g.earned[player.UserId] = { coins = e.coins + coins, xp = e.xp + xp, levelUp = e.levelUp or up }
			Remotes.Celebrate:FireClient(player, {
				stage = stage, final = final, call = Bingo.callText(g.mode, stage), coins = coins, xp = xp, levelUp = up,
			})
			local news = {
				game = g.id, userId = player.UserId, name = player.DisplayName, stage = stage, final = final,
				call = Bingo.callText(g.mode, stage), stageName = Bingo.stageName(g.mode, stage, g.figures[stage]),
			}
			for member in lobby.members do
				Remotes.Winner:FireClient(member, news)
			end
			return true, nil
		end
	end
	Analytics.custom(player, "CantoFallido", { g.mode.key, g.stage })
	return false, "Todavía no tienes " .. Bingo.stageName(g.mode, g.stage, g.figures[g.stage])
end

-- Premio de consolación: quien completa la etapa 1 o 2 cuando ya la ganó otro también cobra (Catalog.LATE_COINS),
-- una vez por etapa y partida. El cliente lo pide al completarla; marks, como en Claim. Devuelve las monedas dadas
-- y las etapas que se pagaron.
local lastLate: { [Player]: number } = {}
Remotes.LateClaim.OnServerInvoke = function(player: Player, marks: any): (number, { number })
	local lobby = lobbyOf(player)
	local g = lobby and lobby.game
	local cards = g and g.cards[player.UserId]
	if not cards or typeof(marks) ~= "table" or os.clock() - (lastLate[player] or 0) < 0.4 then
		return 0, {}
	end
	lastLate[player] = os.clock()
	local total, paid = 0, {}
	-- las etapas por debajo de la que se juega ya las ganó alguien
	for stage = 1, math.min(g.stage - 1, #Catalog.LATE_COINS) do
		local key = player.UserId .. ":" .. stage
		if not g.late[key] and not g.winners[stage][player.UserId] then
			for i, card in cards do
				if Bingo.isComplete(g.mode, stage, g.figures[stage], card, markedOn(g, card, marks[i])) then
					g.late[key] = true
					local coins = Economy.reward(player, Catalog.LATE_COINS[stage], 0, "Consolacion" .. stage)
					local e = g.earned[player.UserId] or { coins = 0, xp = 0, levelUp = false }
					g.earned[player.UserId] = { coins = e.coins + coins, xp = e.xp, levelUp = e.levelUp }
					total += coins
					table.insert(paid, stage)
					break
				end
			end
		end
	end
	return total, paid
end

-- Cambiar cuántos cartones juegas vale al momento: a mitad de partida se quitan o vuelven los de tu montón.
Economy.setCardsHandler(function(player: Player, count: number)
	local lobby = lobbyOf(player)
	local g = lobby and lobby.game
	local pile = g and g.piles[player.UserId]
	if pile and #g.cards[player.UserId] ~= count then
		g.cards[player.UserId] = table.move(pile, 1, count, 1, {})
		deal(lobby, player)
	end
end)

-- El cliente avisa con el primer número que marca en cada partida (gameId = su id): ya juega y la cobrará.
Remotes.Marked.OnServerEvent:Connect(function(player: Player, gameId: any)
	local lobby = lobbyOf(player)
	local g = lobby and lobby.game
	if g and g.id == gameId and g.cards[player.UserId] then
		g.active[player.UserId] = true
	end
end)

-- Reacción a quien ganó la etapa, mientras se le enseña (kind = posición en Bingo.REACTIONS): la ve todo el lobby.
local lastReact: { [Player]: number } = {}
Remotes.React.OnServerEvent:Connect(function(player: Player, kind: any)
	local lobby = lobbyOf(player)
	if not lobby or typeof(kind) ~= "number" or not Bingo.REACTIONS[kind] or os.clock() > lobby.reactUntil then
		return
	end
	if os.clock() - (lastReact[player] or 0) < REACT_GAP then
		return
	end
	lastReact[player] = os.clock()
	for member in lobby.members do
		Remotes.React:FireClient(member, { kind = kind, name = player.DisplayName, userId = player.UserId })
	end
	Analytics.custom(player, "Reaccion", { Bingo.REACTIONS[kind].name })
end)

-- Voto NORMAL o TURBO para la próxima partida (solo en los lobbies de un modo y mientras no se juega).
local lastVote: { [Player]: number } = {}
Remotes.Vote.OnServerEvent:Connect(function(player: Player, choice: any)
	local lobby = lobbyOf(player)
	if not lobby or not lobby.info.mode or lobby.game or (choice ~= "normal" and choice ~= "turbo") then
		return
	end
	if os.clock() - (lastVote[player] or 0) < 0.25 then
		return
	end
	lastVote[player] = os.clock()
	player:SetAttribute("Vote", choice)
	countVotes(lobby)
end)

-- Lupa (en el código, pista): desde que la usas hasta que acaba la partida, el número que acaba de salir se ilumina
-- en tus cartones si lo tienes (lo dibuja Hud.client con el atributo Hint). No marca nada: marcas tú. Una por
-- partida; se compran con Robux.
Remotes.UseHint.OnServerInvoke = function(player: Player): (boolean, string?)
	local lobby = lobbyOf(player)
	local g = lobby and lobby.game
	if not g or not g.cards[player.UserId] then
		return false, "La lupa se usa durante una partida"
	elseif g.hints[player.UserId] then
		return false, "Ya usas una lupa en esta partida"
	elseif not Economy.useHint(player) then
		return false, "No te quedan lupas"
	end
	g.hints[player.UserId] = true
	player:SetAttribute("Hint", g.id)
	return true, nil
end

-- Cruzar un portal del mundo es como elegir ese lobby en el menú.
-- El atributo Travel le pide al cliente su cortina; el salto espera a que tape la pantalla.
World.setPortalHandler(function(player, key)
	if lobbies[key] and lobbies[key].info.open and player:GetAttribute("Lobby") ~= key and not player:GetAttribute("Travel") then
		player:SetAttribute("Travel", key)
		task.wait(0.45)
		player:SetAttribute("Travel", nil)
		if player.Parent then
			join(player, key)
		end
	end
end)

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		local key = player:GetAttribute("Lobby")
		if key then
			character:WaitForChild("HumanoidRootPart")
			local spot = World.spawnFor(key)
			preload(player, spot)
			if player.Character == character and player:GetAttribute("Lobby") == key then
				task.defer(World.place, player, spot)
			end
		end
	end)
end
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	onPlayer(player)
end
Players.PlayerRemoving:Connect(function(player)
	leave(player)
	lastClaim[player], lastVote[player], joining[player], lastReact[player], lastLate[player] = nil, nil, nil, nil, nil
end)

for _, lobby in lobbies do
	if lobby.info.open then
		task.spawn(runLobby, lobby)
	end
end

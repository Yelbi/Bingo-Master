-- Analítica con AnalyticsService (Creator Hub → tu juego → Analítica). Solo envía desde el servidor del juego
-- publicado: en Studio las llamadas no hacen nada.
--
--   Economía: monedas, gemas y comodines que se ganan o se gastan, con el saldo después.
--   Bienvenida (una vez por jugador nuevo): 1 entra al juego, 2 entra a un lobby, 3 termina el tutorial,
--     4 juega su primera partida, 5 gana su primera etapa, 6 juega su segunda partida.
--   Embudo «Partida» (cada partida de cada jugador): 1 empieza con cartones, 2 la juega hasta el final.
--   Eventos: CantoFallido (cantó sin tener la etapa), Tutorial (completado o saltado), Reaccion (a un ganador).
-- Límites de Roblox: 10 monedas, 10 embudos y 100 nombres de evento; aquí van 3, 2 y 3.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")

local Profiles = require(script.Parent.Profiles)

local Analytics = {}

local FIELDS = {
	Enum.AnalyticsCustomFieldKeys.CustomField01.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField02.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField03.Name,
}
local ONBOARDING = {
	"Entra al juego", "Entra a un lobby", "Termina el tutorial",
	"Juega su primera partida", "Gana su primera etapa", "Juega su segunda partida",
}

local function fields(list: { any }?): { [string]: string }?
	if not list then
		return nil
	end
	local out = {}
	for i, v in list do
		out[FIELDS[i]] = tostring(v)
	end
	return out
end

local warned = false
local function send(method: string, ...)
	local ok, err = pcall((AnalyticsService :: any)[method], AnalyticsService, ...)
	if not ok and not warned then
		warned = true -- una vez basta: la analítica nunca debe parar el juego
		warn("Analítica: " .. method .. " falló: " .. tostring(err))
	end
end

-- source = true si lo gana, false si lo gasta; balance = lo que le queda después.
function Analytics.economy(player: Player, source: boolean, currency: string, amount: number, balance: number,
	kind: Enum.AnalyticsEconomyTransactionType, sku: string?)
	if amount > 0 then
		local flow = if source then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink
		send("LogEconomyEvent", player, flow, currency, amount, balance, kind.Name, sku)
	end
end

-- Pasos 1-3 solo para quien empieza sin partidas; los demás llegan solos cuando las estadísticas pasan de 0 a 1.
local fresh: { [Player]: boolean } = {}
local logged: { [Player]: { [number]: boolean } } = {}
function Analytics.onboarding(player: Player, step: number)
	if step <= 3 and not fresh[player] then
		return
	end
	local done = logged[player] or {}
	logged[player] = done
	if not done[step] then
		done[step] = true
		send("LogOnboardingFunnelStepEvent", player, step, ONBOARDING[step])
	end
end

-- step 1 = empieza la partida con cartones, 2 = la termina. Cada partida de cada jugador es una sesión del embudo.
function Analytics.gameStep(player: Player, gameId: number, step: number, mode: string)
	local session = game.JobId .. "-" .. gameId .. "-" .. player.UserId
	send("LogFunnelStepEvent", player, "Partida", session, step, if step == 1 then "Empieza" else "Termina", fields({ mode }))
end

function Analytics.custom(player: Player, name: string, list: { any }?)
	send("LogCustomEvent", player, name, 1, fields(list))
end

Profiles.Loaded:Connect(function(player, data)
	fresh[player] = data.stats.games == 0 and not data.tutorial
	Analytics.onboarding(player, 1)
end)
Players.PlayerRemoving:Connect(function(player)
	fresh[player], logged[player] = nil, nil
end)

return Analytics

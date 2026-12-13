-- Reglas del bingo: modos, lobbies, cartones y etapas.
-- Sin APIs de Roblox, para que el servidor, el cliente y las pruebas usen las mismas reglas.
-- Los cartones son listas fila a fila; 0 = casilla libre (5×5) o vacía (3×9), que siempre cuenta.
-- Modos: Americano (75 bolas), Británico (90), Lotería (36 cartas con dibujo) y Bingo 80 (4×4 por colores).

local Bingo = {}

local function range(a: number, b: number): { number }
	local t = {}
	for n = a, b do
		table.insert(t, n)
	end
	return t
end

local function shuffle<T>(t: { T }): { T }
	for i = #t, 2, -1 do
		local j = math.random(i)
		t[i], t[j] = t[j], t[i]
	end
	return t
end

local function take(t: { number }, k: number): { number }
	return table.move(t, 1, k, 1, {})
end

-- Filas siempre; columnas y diagonales solo en cartones cuadrados.
local function linesFor(rows: number, cols: number): { { number } }
	local lines = {}
	for r = 0, rows - 1 do
		local line = {}
		for c = 0, cols - 1 do
			table.insert(line, r * cols + c + 1)
		end
		table.insert(lines, line)
	end
	if rows == cols then
		local d1, d2 = {}, {}
		for c = 0, cols - 1 do
			local line = {}
			for r = 0, rows - 1 do
				table.insert(line, r * cols + c + 1)
			end
			table.insert(lines, line)
			table.insert(d1, c * cols + c + 1)
			table.insert(d2, c * cols + (cols - 1 - c) + 1)
		end
		table.insert(lines, d1)
		table.insert(lines, d2)
	end
	return lines
end

-- 5×5 de 75 bolas: B 1-15, I 16-30, N 31-45, G 46-60, O 61-75; centro libre.
local function card75(): { number }
	local cols = {}
	for c = 1, 5 do
		cols[c] = shuffle(range((c - 1) * 15 + 1, c * 15))
	end
	local cells = {}
	for r = 1, 5 do
		for c = 1, 5 do
			table.insert(cells, if r == 3 and c == 3 then 0 else cols[c][r])
		end
	end
	return cells
end

-- 4×4 de 80 bolas: cada columna de un color con su tramo (1-20, 21-40, 41-60, 61-80); sin casilla libre.
local function card80(): { number }
	local cols = {}
	for c = 1, 4 do
		cols[c] = shuffle(range((c - 1) * 20 + 1, c * 20))
	end
	local cells = {}
	for r = 1, 4 do
		for c = 1, 4 do
			table.insert(cells, cols[c][r])
		end
	end
	return cells
end
-- rojo, amarillo, azul y plata, como en el bingo de 80 bolas de siempre
Bingo.COLORS80 = { "#FF5A6E", "#FFC53D", "#2FB8FF", "#DFE4FF" }

-- Tira de 6 cartones de 90 bolas, como en el bingo inglés: entre los seis llevan los 90 números, cada uno una
-- sola vez. Cada cartón 3×9: 5 números por fila, de 1 a 3 por columna (ninguna vacía), ordenados de arriba abajo.
-- Columna 1 = 1-9, columna 2 = 10-19 … columna 9 = 80-90.
local SIZES90 = { 9, 10, 10, 10, 10, 10, 10, 10, 11 }

-- Filas de cada columna de un cartón (cnt[c] = cuántos números lleva la columna c; suman 15). Primero las
-- columnas de 3, luego las de 2 y las de 1, siempre en las filas con más hueco: así las filas van parejas
-- (nunca se llevan más de 1) y acaban con 5 cada una.
local function rowsFor(cnt: { number }): { { number } }
	local left, rows = { 5, 5, 5 }, {}
	local order = shuffle(range(1, 9))
	table.sort(order, function(a, b)
		return cnt[a] > cnt[b]
	end)
	for _, c in order do
		local rs = shuffle({ 1, 2, 3 })
		table.sort(rs, function(a, b)
			return left[a] > left[b]
		end)
		local chosen = take(rs, cnt[c])
		for _, r in chosen do
			left[r] -= 1
		end
		table.sort(chosen)
		rows[c] = chosen
	end
	return rows
end

local function strip90(): { { number } }
	-- 1) cuántos números lleva cada cartón en cada columna: uno de base y el resto, de uno en uno, al cartón
	-- al que más le falte para llegar a 15 (y que aún tenga sitio en esa columna)
	local counts
	repeat
		counts = {}
		local need = table.create(6, 6)
		for t = 1, 6 do
			counts[t] = table.create(9, 1)
		end
		local ok = true
		for c = 9, 1, -1 do
			for _ = 1, SIZES90[c] - 6 do
				local best, most = {}, 0
				for t = 1, 6 do
					if counts[t][c] < 3 and need[t] >= most and need[t] > 0 then
						if need[t] > most then
							best, most = {}, need[t]
						end
						table.insert(best, t)
					end
				end
				if #best == 0 then
					ok = false
					break
				end
				local t = best[math.random(#best)]
				counts[t][c] += 1
				need[t] -= 1
			end
			if not ok then
				break
			end
		end
	until ok
	-- 2) en qué filas va cada columna de cada cartón y 3) los números de cada columna, repartidos entre los seis
	local tickets, rowsOf = {}, {}
	for t = 1, 6 do
		tickets[t] = table.create(27, 0)
		rowsOf[t] = rowsFor(counts[t])
	end
	for c = 1, 9 do
		local lo = if c == 1 then 1 else (c - 1) * 10
		local nums = shuffle(range(lo, lo + SIZES90[c] - 1))
		local k = 0
		for t = 1, 6 do
			local mine = table.move(nums, k + 1, k + counts[t][c], 1, {})
			k += counts[t][c]
			table.sort(mine)
			for i, r in rowsOf[t][c] do
				tickets[t][(r - 1) * 9 + c] = mine[i]
			end
		end
	end
	return shuffle(tickets)
end

local function pickFrom(total: number, k: number): () -> { number }
	return function()
		return take(shuffle(range(1, total)), k)
	end
end

-- Patrones de la etapa 2 (índices fila a fila desde 1, sacados del diseño 2j). En el 5×5 la 13 es el centro libre.
-- xmas = solo sale en Navidad (Catalog.christmas): va siempre al final para que los números de figura no cambien.
local P5 = {
	{ name = "X", cells = { 1, 5, 7, 9, 13, 17, 19, 21, 25 } },
	{ name = "DIAMANTE", cells = { 3, 7, 9, 11, 13, 15, 17, 19, 23 } },
	{ name = "CORAZÓN", cells = { 2, 4, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 17, 18, 19, 23 } },
	{ name = "MARCO", cells = { 1, 2, 3, 4, 5, 6, 10, 11, 15, 16, 20, 21, 22, 23, 24, 25 } },
	{ name = "ÁRBOL", cells = { 3, 7, 8, 9, 11, 12, 13, 14, 15, 18, 22, 23, 24 }, xmas = true }, -- copa, tronco y maceta
}
local P4 = {
	{ name = "4 ESQUINAS", cells = { 1, 4, 13, 16 } },
	{ name = "CENTRO", cells = { 6, 7, 10, 11 } },
	{ name = "X", cells = { 1, 4, 6, 7, 10, 11, 13, 16 } },
	{ name = "MARCO", cells = { 1, 2, 3, 4, 5, 8, 9, 12, 13, 14, 15, 16 } },
	{ name = "ÁRBOL", cells = { 2, 3, 5, 6, 7, 8, 10, 11, 14, 15 }, xmas = true },
}

-- Etapas: "lines" (need líneas completas), "figure" (una figura de pool, sorteada en cada partida)
-- o "full" (todo el cartón). La última etapa de cada modo se canta con el grito del modo.
local function lines(need: number)
	return {
		kind = "lines", need = need,
		name = if need == 1 then "LÍNEA" else "DOS LÍNEAS",
		call = if need == 1 then "¡LÍNEA!" else "¡DOS LÍNEAS!",
	}
end
local function figure(label: string, pool)
	return { kind = "figure", label = label, pool = pool, call = "¡" .. label .. "!" }
end
local function full(name: string)
	return { kind = "full", name = name }
end

-- Mazo de Lotería: 36 cartas originales del diseño 2i (el número de bola es la posición).
Bingo.DECK = {
	"El Sol", "La Luna", "La Estrella", "El Corazón", "La Campana", "El Mundo",
	"El Pino", "El Pescado", "El Pájaro", "La Mano", "La Corona", "El Paraguas",
	"La Rosa", "La Araña", "El Reloj", "El Músico", "La Bandera", "El Ancla",
	"La Llave", "El Cohete", "El Diamante", "El Barco", "El Rayo", "La Gota",
	"El Castillo", "La Nube", "El Trofeo", "El Escudo", "El Helado", "El Pastel",
	"La Hoja", "El Fuego", "La Huella", "El Copo", "La Medalla", "El Foco",
}

-- El dibujo de cada carta, en el mismo orden que el mazo: en los cartones y en la bola sale el dibujo, no el nombre.
-- Son imágenes subidas a Roblox, dibujadas con assets/dibujos.py (La Corona es la misma que Ui.CROWN).
Bingo.ICONS = {}
for i, id in {
	83683984515158, 138674434293281, 129098623653278, 76026395195784, 93301521500489, 114425149594397,
	104083155129351, 71121971996295, 130091075308424, 76681446154028, 137777851381501, 75804705364001,
	125264256528994, 78186606406138, 71357500943010, 89645698741111, 120559384287933, 99939183333569,
	91434986164524, 82291876948952, 80592133658984, 140144609443362, 108023994675564, 126433913832351,
	104774002969552, 113439735437729, 109032722985465, 99664903841939, 136268604002437, 126335343849723,
	137980231507587, 124787708800362, 113326165258924, 136359697729593, 121486194297835, 107887216780017,
} do
	Bingo.ICONS[i] = "rbxassetid://" .. id
end
assert(#Bingo.ICONS == #Bingo.DECK, "un dibujo por carta")

-- Segundos entre bolas. Sin marcado automático hay que dar tiempo a buscar el número en todos los cartones:
-- INTERVAL en las partidas normales, salvo el modo que lleva el suyo (interval: el Británico, 5 s, que tiene 90 bolas
-- y cartones de 15 números); en los lobbies de cada modo se puede votar una partida TURBO.
Bingo.INTERVAL = 6
Bingo.TURBO_INTERVAL = 4
-- Cartones: cada jugador elige cuántos juega, gratis, de 1 a MAX_CARDS (se guarda en sus ajustes).
Bingo.MAX_CARDS = 6
Bingo.DEFAULT_CARDS = 4

Bingo.MODES = {
	americano = {
		key = "americano", name = "AMERICANO", sub = "75 BOLAS · CARTÓN 5×5", color = "#2FB8FF",
		balls = 75, rows = 5, cols = 5,
		generate = card75, lines = linesFor(5, 5), free = true, call = "¡BINGO!",
		stages = { lines(1), figure("PATRÓN", P5), full("CARTÓN LLENO") },
	},
	britanico = {
		key = "britanico", name = "BRITÁNICO", sub = "90 BOLAS · CARTÓN 3×9", color = "#FF2E88",
		balls = 90, rows = 3, cols = 9,
		generate = function()
			return strip90()[1]
		end,
		strip = strip90, lines = linesFor(3, 9), free = false, call = "¡BINGO!", interval = 5,
		stages = { lines(1), lines(2), full("CARTÓN LLENO") },
	},
	loteria = {
		key = "loteria", name = "LOTERÍA", sub = "36 CARTAS · TABLA 4×4", color = "#FF8A3D",
		balls = 36, rows = 4, cols = 4,
		generate = pickFrom(36, 16), lines = linesFor(4, 4), free = false, deck = true, call = "¡LOTERÍA!",
		stages = { lines(1), figure("PATRÓN", P4), full("TABLA LLENA") },
	},
	bingo80 = {
		key = "bingo80", name = "BINGO 80", sub = "80 BOLAS · CARTÓN 4×4", color = "#9B6BFF",
		balls = 80, rows = 4, cols = 4,
		generate = card80, lines = linesFor(4, 4), free = false, call = "¡BINGO!",
		stages = { lines(1), figure("FIGURA", P4), full("CARTÓN LLENO") },
	},
}
Bingo.ORDER = { "americano", "britanico", "loteria", "bingo80" }

-- Segundos entre bolas de una partida de `mode` (turbo = votaron TURBO).
function Bingo.intervalOf(mode, turbo: boolean?): number
	return if turbo then Bingo.TURBO_INTERVAL else mode.interval or Bingo.INTERVAL
end

-- Dónde se juega cada lobby: la plaza central y un mapa propio, decorado a su manera, para cada modo (ver World).
Bingo.PLACES = {
	principal = "PLAZA DE LA SUERTE", americano = "FERIA AMERICANA", britanico = "PASEO MARÍTIMO",
	loteria = "PLAZA MEXICANA", bingo80 = "LAGO DE LAS GLICINIAS",
}

-- Sitios de la plaza principal a los que se viaja desde la ventana LOBBIES (World.zoneSpot da dónde aparece cada uno).
Bingo.ZONES = {
	{ key = "plaza", name = "FUENTE", sub = "El centro de la plaza", color = "#FFC53D" },
	{ key = "parque", name = "PARQUE", sub = "Noria, tiovivo y columpios", color = "#7BC86C" },
	{ key = "picnic", name = "PICNIC", sub = "Mesas junto a los árboles", color = "#F28C6B" },
	{ key = "laberinto", name = "LABERINTO", sub = "¿Llegas al centro?", color = "#4CB27A" },
	{ key = "estanque", name = "ESTANQUE", sub = "Patos y piedras", color = "#6EC6E6" },
	{ key = "kiosco", name = "KIOSCO", sub = "Música en el jardín", color = "#E58FB5" },
	{ key = "campo", name = "CAMPO DE FÚTBOL", sub = "Mete un gol", color = "#5DBB63" },
	{ key = "salon", name = "SALÓN DORADO", sub = "Mesa VIP de lujo", color = "#E0B04A" },
	{ key = "teleferico", name = "TELEFÉRICO", sub = "Sube a la montaña", color = "#7FD3F7" },
	{ key = "cima", name = "CIMA NEVADA", sub = "Mirador y mesa VIP", color = "#DCEBFA" },
	{ key = "cueva", name = "CUEVA DE CRISTAL", sub = "Cristales y hoguera", color = "#B48CF0" },
	{ key = "lago", name = "LAGO", sub = "Barcas a la isla VIP", color = "#4FB3D9" },
}

-- El principal sortea el modo en cada partida; los demás juegan siempre el suyo.
-- Con pocos jugadores todos van al principal: los lobbies de cada modo siguen en la lista pero cerrados
-- (`open = false`: sin partidas, sin mapa ni portal). Para abrirlos, poner MODE_LOBBIES a true.
Bingo.MODE_LOBBIES = false
Bingo.LOBBIES = {
	{ key = "principal", name = "LOBBY PRINCIPAL", sub = "UN MODO AL AZAR EN CADA PARTIDA", color = "#FFC53D", mode = nil, place = Bingo.PLACES.principal, open = true },
}
for _, key in Bingo.ORDER do
	local m = Bingo.MODES[key]
	table.insert(Bingo.LOBBIES, { key = key, name = "LOBBY " .. m.name, sub = m.sub, color = m.color, mode = key, place = Bingo.PLACES[key], open = Bingo.MODE_LOBBIES })
end

function Bingo.randomMode(previous: string?): string
	local options = {}
	for _, key in Bingo.ORDER do
		if key ~= previous then
			table.insert(options, key)
		end
	end
	return options[math.random(#options)]
end

-- Figura sorteada para cada etapa de la partida (0 = esa etapa no es de figura). Las de Navidad solo con
-- `christmas` (el servidor le pasa Catalog.christmas()).
function Bingo.pickFigures(mode, christmas: boolean?): { number }
	local picks = {}
	for s, st in mode.stages do
		local n = if st.pool then #st.pool else 0
		while n > 1 and st.pool[n].xmas and not christmas do
			n -= 1
		end
		picks[s] = if n > 0 then math.random(n) else 0
	end
	return picks
end

-- { name, cells } de la figura de la etapa, o nil si la etapa no es de figura.
function Bingo.figureOf(mode, stage: number, figure: number?)
	local st = mode.stages[stage]
	return if st.kind == "figure" then st.pool[figure or 0] or st.pool[1] else nil
end

-- Los `count` cartones de un jugador para una partida. En el británico salen de una misma tira: ningún número
-- se repite entre sus cartones (con 6 están los 90).
function Bingo.deal(mode, count: number): { { number } }
	if mode.strip then
		return take(mode.strip(), count)
	end
	local cards = {}
	for i = 1, count do
		cards[i] = mode.generate()
	end
	return cards
end

function Bingo.shuffledBalls(mode): { number }
	return shuffle(range(1, mode.balls))
end

function Bingo.stageName(mode, stage: number, figure: number?): string
	local fig = Bingo.figureOf(mode, stage, figure)
	return if fig then mode.stages[stage].label .. " · " .. fig.name else mode.stages[stage].name
end

-- El dibujo de la carta en la Lotería (nil en los bingos de números).
function Bingo.ballIcon(mode, n: number): string?
	return if mode.deck then Bingo.ICONS[n] else nil
end

-- Lo que dice el botón de cantar en esa etapa.
function Bingo.callText(mode, stage: number): string
	return if stage == #mode.stages then mode.call else mode.stages[stage].call
end

local NAMES80 = { "ROJA", "AMARILLA", "AZUL", "PLATA" }
function Bingo.ballLabel(mode, n: number): string
	if mode.deck then
		return Bingo.DECK[n]
	elseif mode.balls == 75 then -- bingo de 75 bolas: letra B-I-N-G-O según la decena
		local c = (n - 1) // 15 + 1
		return string.sub("BINGO", c, c) .. "-" .. n
	elseif mode.balls == 80 then -- bingo de 80: la columna de su color
		return "COLUMNA " .. NAMES80[(n - 1) // 20 + 1]
	end
	return tostring(n)
end

-- Lo que dice en voz alta el cantor (Caller.client.luau): la letra y el número, el número o el nombre de la carta.
function Bingo.speech(mode, n: number): string
	if mode.deck then
		return Bingo.DECK[n]
	elseif mode.balls == 75 then
		local c = (n - 1) // 15 + 1
		return string.sub("BINGO", c, c) .. ", " .. n
	end
	return tostring(n)
end

-- Reacciones a quien canta una etapa: dibujos de la Lotería y el aplauso, que tiene el suyo (assets/dibujos.py).
Bingo.REACTIONS = {
	{ name = "corazon", image = Bingo.ICONS[4] }, { name = "estrella", image = Bingo.ICONS[3] }, { name = "trofeo", image = Bingo.ICONS[27] },
	{ name = "aplauso", image = "rbxassetid://75039910923807" }, { name = "fuego", image = Bingo.ICONS[32] },
}

-- Cuántas casillas le faltan al cartón para completar la etapa (0 = la completa). has[n] == true si el número n
-- cuenta (salió y está marcado); las casillas sin número no hacen falta.
-- figure = la figura sorteada para esa etapa (solo importa en las etapas de figura).
function Bingo.missing(mode, stage: number, figure: number?, card: { number }, has: { [number]: boolean }): number
	local function left(cells: { number }): number
		local n = 0
		for _, i in cells do
			if card[i] ~= 0 and not has[card[i]] then
				n += 1
			end
		end
		return n
	end
	local st = mode.stages[stage]
	if st.kind == "full" then
		return left(range(1, #card))
	elseif st.kind == "figure" then
		return left(Bingo.figureOf(mode, stage, figure).cells)
	end
	-- las `need` líneas más avanzadas (dos líneas solo se piden en el Británico, cuyas filas no comparten casillas)
	local per = {}
	for k, line in mode.lines do
		per[k] = left(line)
	end
	table.sort(per)
	local n = 0
	for k = 1, st.need do
		n += per[k]
	end
	return n
end

-- ¿El cartón completa la etapa? (mismos argumentos que Bingo.missing)
function Bingo.isComplete(mode, stage: number, figure: number?, card: { number }, has: { [number]: boolean }): boolean
	return Bingo.missing(mode, stage, figure, card, has) == 0
end

return Bingo

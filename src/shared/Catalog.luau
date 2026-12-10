-- Economía de Bingo Master: lo que se gana jugando, las misiones, la tienda y lo que se compra con Robux.
-- Sin apuestas: los cartones son gratis, nunca se apuesta nada y nada de pago es aleatorio.
--   Monedas: se ganan jugando (etapas y partidas) y compran lo básico de la tienda.
--   Gemas: se ganan con misiones y la racha diaria; compran lo mejor que no es de pago.
--   Robux: potenciadores, pases con ventajas y lo más exclusivo.

local Catalog = {}

Catalog.STAGE_COINS = { 25, 50, 100 } -- por ganar la etapa 1, 2 y 3
Catalog.STAGE_XP = { 20, 35, 60 }
Catalog.PLAY_COINS = 10 -- por jugar una partida hasta el final
Catalog.PLAY_XP = 15
Catalog.LEVEL_COINS = 50 -- premio por subir de nivel
Catalog.VIP_BONUS = 0.25 -- +25 % de monedas con el pase VIP
Catalog.BOOST_SECONDS = 30 * 60 -- «Monedas x2» dura 30 minutos de juego
Catalog.GOLDEN_COINS = 25 -- por cada bola dorada escondida en la plaza (una vez cada una)
Catalog.GOLDEN_BONUS = 200 -- por encontrarlas todas

function Catalog.xpToNext(level: number): number
	return 100 + (level - 1) * 50
end

-- Recompensa diaria: un día detrás de otro; si fallas un día, vuelve al primero.
Catalog.DAILY = {
	{ coins = 50 }, { coins = 75 }, { gems = 3 }, { coins = 100 },
	{ coins = 150 }, { gems = 5 }, { coins = 250, gems = 10 },
}

-- Misiones del día: salen MISSIONS_PER_DAY distintas (una más con VIP). event = lo que las hace avanzar.
Catalog.MISSIONS_PER_DAY = 3
Catalog.MISSIONS = {
	{ id = "play3", text = "Juega 3 partidas", event = "play", goal = 3, gems = 5 },
	{ id = "play6", text = "Juega 6 partidas", event = "play", goal = 6, gems = 10 },
	{ id = "stage1", text = "Gana una etapa", event = "stage", goal = 1, gems = 6 },
	{ id = "stage3", text = "Gana 3 etapas", event = "stage", goal = 3, gems = 12 },
	{ id = "bingo", text = "Gana la última etapa de una partida", event = "win", goal = 1, gems = 15 },
	{ id = "coins150", text = "Consigue 150 monedas jugando", event = "coins", goal = 150, gems = 8 },
	{ id = "bingo80", text = "Juega 2 partidas de Bingo 80", event = "play:bingo80", goal = 2, gems = 6 },
	{ id = "loteria", text = "Juega una partida de Lotería", event = "play:loteria", goal = 1, gems = 4 },
	{ id = "britanico", text = "Juega una partida de Británico", event = "play:britanico", goal = 1, gems = 4 },
	{ id = "americano", text = "Juega una partida de Americano", event = "play:americano", goal = 1, gems = 4 },
}

-- Tienda. Precio en coins o gems; vip = viene con el pase VIP; robux = clave de PRODUCTS; free = de inicio.
-- Marcadores (el sello de las casillas): stamp = su imagen (assets/dibujos.py), color = el de la tienda y el del
-- número encima; la galaxia gira despacio.
-- Cartones: panel = fondo del cartón, cell = casillas, ink = números, fx = efecto especial (Looks.dressCard).
Catalog.ITEMS = {
	{ id = "dauber_classic", kind = "dauber", name = "Clásico", color = "#FF2E88", stamp = 94717108647552, free = true },
	{ id = "dauber_lime", kind = "dauber", name = "Lima", color = "#B6FF3B", stamp = 103528319751510, coins = 300 },
	{ id = "dauber_sky", kind = "dauber", name = "Cielo", color = "#2FB8FF", stamp = 134394689418766, coins = 300 },
	{ id = "dauber_sun", kind = "dauber", name = "Sol", color = "#FF8A3D", stamp = 124137512170592, coins = 400 },
	{ id = "dauber_star", kind = "dauber", name = "Estrella", color = "#FFC53D", stamp = 113610126583624, coins = 900 },
	{ id = "dauber_heart", kind = "dauber", name = "Corazón", color = "#FF4F7B", stamp = 84290857744175, gems = 25 },
	{ id = "dauber_diamond", kind = "dauber", name = "Diamante", color = "#5FE3FF", stamp = 124686489987563, gems = 50 },
	{ id = "dauber_crown", kind = "dauber", name = "Corona", color = "#FFC53D", stamp = 129316907332961, vip = true },
	{ id = "dauber_galaxy", kind = "dauber", name = "Galaxia", color = "#9B6BFF", stamp = 79034800733401, spin = true, robux = "dauber_galaxy" },

	{ id = "card_night", kind = "card", name = "Noche", free = true, panel = "#1A2560", cell = "#FFFFFF", ink = "#0B1026" },
	{ id = "card_ocean", kind = "card", name = "Océano", coins = 500, panel = "#0D3B5E", cell = "#E8F8FF", ink = "#06263D" },
	{ id = "card_sunset", kind = "card", name = "Atardecer", coins = 500, panel = "#5C1E3A", cell = "#FFF1E6", ink = "#3D0F1F" },
	{ id = "card_forest", kind = "card", name = "Bosque", coins = 800, panel = "#173F2B", cell = "#EEFFF2", ink = "#0E2A1B" },
	{ id = "card_candy", kind = "card", name = "Caramelo", gems = 30, panel = "#5B2A6E", cell = "#FFE8F6", ink = "#3A1046" },
	{ id = "card_gold", kind = "card", name = "Oro", gems = 80, panel = "#4A3608", cell = "#FFF6D6", ink = "#2B1F00" },
	{ id = "card_vip", kind = "card", name = "Neón VIP", vip = true, panel = "#140B3A", cell = "#F3EDFF", ink = "#1B0B45" },
	{ id = "card_diamond", kind = "card", name = "Diamante", robux = "card_diamond", panel = "#0A3442", cell = "#E6FDFF", ink = "#03222D", fx = "diamond" },
}

-- Robux. id = el número que da Roblox al crear el pase o el producto; 0 = todavía no está creado
-- (en Studio se simula la compra para poder probarlo; en el juego publicado sale «Muy pronto»).
Catalog.PASSES = {
	vip = { id = 2117070334, name = "VIP", robux = 99, text = "+25 % de monedas, una misión diaria más, etiqueta VIP, marcador Corona, cartón Neón VIP, y las mesas VIP y el trono de la plaza." },
}
Catalog.PRODUCTS = {
	coins2x = { id = 3742215325, name = "Monedas x2", robux = 15, text = "El doble de monedas durante 30 minutos de juego." },
	wild3 = { id = 3742215387, name = "3 comodines", robux = 10, text = "Un comodín marca cualquier número de tu cartón (uno por partida)." },
	dauber_galaxy = { id = 3742215392, name = "Marcador Galaxia", robux = 25, item = "dauber_galaxy" },
	card_diamond = { id = 3742215394, name = "Cartón Diamante", robux = 35, item = "card_diamond" },
}

Catalog.itemById = {}
for _, item in Catalog.ITEMS do
	Catalog.itemById[item.id] = item
end
Catalog.missionById = {}
for _, m in Catalog.MISSIONS do
	Catalog.missionById[m.id] = m
end

-- Insignias de Roblox. id = el número que da Roblox al crearla; 0 = todavía no está creada (no se da).
-- Se dan en Economy.badge, una vez por jugador.
-- Creadas el 10/12/2026 con su icono (assets/dibujos.py, insignia-*.png); nombre y texto, los mismos que en Roblox.
Catalog.BADGES = {
	stage = { id = 4220778047998028, name = "Primera etapa", text = "Gana tu primera etapa en Bingo Master." },
	bingo = { id = 2209381147812027, name = "¡Bingo!", text = "Gana la última etapa de una partida: el cartón lleno (en la Lotería, la tabla llena)." },
	modes = { id = 3680133824944927, name = "Los 4 modos", text = "Juega una partida de cada modo: Americano, Británico, Lotería y Bingo 80." },
	golden = { id = 1216280711652038, name = "Bolas doradas", text = "Encuentra todas las bolas doradas de la semana en la plaza." },
	level10 = { id = 4191659905174643, name = "Nivel 10", text = "Llega al nivel 10 jugando al bingo." },
}

-- Navidad en la plaza (adornos y nieve): del 1 de diciembre al 6 de enero, Reyes incluido (fecha UTC).
function Catalog.christmas(t: number?): boolean
	local d = os.date("!*t", t or os.time())
	return d.month == 12 or (d.month == 1 and d.day <= 6)
end

-- Días desde 1970 (UTC) y semanas que empiezan el lunes (el 1/1/1970 fue jueves).
function Catalog.day(t: number?): number
	return (t or os.time()) // 86400
end
function Catalog.week(t: number?): number
	return (Catalog.day(t) + 3) // 7
end

return Catalog

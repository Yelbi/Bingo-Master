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
-- Subir de nivel: monedas (levelCoins) y LEVEL_GEMS cada vez; cada LEVEL_EVERY niveles hasta LEVEL_TOP, un objeto de
-- nivel (ITEMS con level); después, LEVEL_EXTRA_GEMS más cada LEVEL_EVERY niveles. Ver Catalog.levelReward.
Catalog.LEVEL_EVERY = 5
Catalog.LEVEL_TOP = 60
Catalog.LEVEL_GEMS = 3
Catalog.LEVEL_EXTRA_GEMS = 25
function Catalog.levelCoins(level: number): number
	return 25 * level
end
Catalog.VIP_BONUS = 0.25 -- con el pase VIP: +25 % de monedas al jugar (Economy.mult), de XP y de gemas (withVip)
-- XP o gemas con el bono VIP, si lo tiene.
function Catalog.withVip(n: number, vip: boolean): number
	return if vip then math.round(n * (1 + Catalog.VIP_BONUS)) else n
end
Catalog.FRIEND_BONUS = 0.1 -- +10 % si juega en tu servidor alguien que es tu amigo en Roblox (se suma al VIP)
Catalog.PREMIUM_BONUS = 0.1 -- +10 % con Roblox Premium (se suma al VIP y al bonus de amigo)
-- Potenciadores. «Monedas x2» se guarda en cargas de X2_SECONDS de juego que se activan cuando quieras: X2_CHARGES
-- con Robux o una por X2_GEMS gemas. Cada lupa (en el código, hint/pista) dura una partida: HINTS con Robux.
Catalog.X2_SECONDS = 15 * 60
Catalog.X2_CHARGES = 2
Catalog.X2_GEMS = 25
Catalog.HINTS = 3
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

-- Rangos de la tienda, de lo más sencillo a lo más exclusivo: cada objeto lleva rarity = una de estas claves.
-- Normal: el diseño básico. Raro: mejor diseño. Épico: mejor diseño y efectos (destellos, brillos, partículas) sin
-- moverse. Mítico: efectos y animación. Legendario: lo mejor de las dos cosas. (Lo comprueban Looks y PetLooks.)
Catalog.RARITIES = {
	{ key = "normal", name = "NORMAL", color = "#A9B4CC", hint = "El diseño básico" },
	{ key = "raro", name = "RARO", color = "#4FA8FF", hint = "Mejor diseño" },
	{ key = "epico", name = "ÉPICO", color = "#A66BFF", hint = "Con efectos especiales" },
	{ key = "mitico", name = "MÍTICO", color = "#FF6FA8", hint = "Con efectos y animación" },
	{ key = "legendario", name = "LEGENDARIO", color = "#FFC53D", hint = "Lo mejor de todo" },
}
Catalog.rarity = {}
for i, r in Catalog.RARITIES do
	r.index = i
	Catalog.rarity[r.key] = r
end

-- Tienda. Precio en coins o gems; vip = viene con el pase VIP; robux = clave de PRODUCTS; free = de inicio;
-- event = se gana jugando en un evento ("xmas": XMAS_GAMES partidas en Navidad), no se compra; new = sale con NUEVO;
-- level = se gana al llegar a ese nivel (Catalog.levelReward), no se compra.
-- rarity = su rango (Catalog.RARITIES); desc = la frase de la vista previa.
-- Marcadores (el sello de las casillas): stamp = su imagen (assets/dibujos.py), color = el de la tienda y el del
-- número encima; anim = su animación (Looks.stamp); la Supernova lleva además rays, la corona de rayos que gira.
-- Cartones: panel = fondo del cartón, cell = casillas, ink = números, corner = dibujo de la esquina, gem = color de
-- la gema, fx = efecto (Looks.dressCard).
-- Mascotas: 3D, flotan a tu lado y las ven todos (PetLooks); color = el de su tarjeta. Solo de adorno: no dan nada.
-- Títulos: name es el texto que se ve bajo tu nombre (sobre la cabeza, en la pausa de ganadores y en el ranking); su
-- aspecto lo da el rango (Looks.title). Se lleva uno o ninguno. Los que se ganan llevan earn = cómo ("level": llegar al
-- nivel goal; "missions": cumplir goal misiones; "golden": encontrar todas las bolas doradas de goal semanas), no se
-- compran y los da Economy.earnTitles.
Catalog.KIND_NAME = { dauber = "Marcador", card = "Cartón", pet = "Mascota", title = "Título" }
Catalog.ITEMS = {
	{ id = "dauber_classic", kind = "dauber", rarity = "normal", name = "Clásico", color = "#FF2E88", stamp = 94717108647552, free = true, desc = "Un punto de tinta rosa, el de siempre." },
	{ id = "dauber_lime", kind = "dauber", rarity = "normal", name = "Lima", color = "#B6FF3B", stamp = 103528319751510, coins = 150, desc = "Un punto de tinta verde lima." },
	{ id = "dauber_sky", kind = "dauber", rarity = "normal", name = "Cielo", color = "#2FB8FF", stamp = 134394689418766, coins = 150, desc = "Un punto de tinta azul cielo." },
	{ id = "dauber_sun", kind = "dauber", rarity = "normal", name = "Sol", color = "#FF8A3D", stamp = 124137512170592, coins = 200, desc = "Un punto de tinta naranja." },
	{ id = "dauber_mint", kind = "dauber", rarity = "normal", name = "Menta", color = "#3DDCB0", stamp = 76247688136609, coins = 200, desc = "Un punto de tinta verde menta." },
	{ id = "dauber_lilac", kind = "dauber", rarity = "normal", name = "Lavanda", color = "#B18CFF", stamp = 95133033268088, coins = 250, desc = "Un punto de tinta lavanda." },
	{ id = "dauber_cherry", kind = "dauber", rarity = "normal", name = "Cereza", color = "#E8384F", stamp = 134648001607265, coins = 250, desc = "Un punto de tinta rojo cereza." },
	{ id = "dauber_star", kind = "dauber", rarity = "raro", name = "Estrella", color = "#FFC53D", stamp = 79215854823019, coins = 700, desc = "Una estrella dorada." },
	{ id = "dauber_heart", kind = "dauber", rarity = "raro", name = "Corazón", color = "#FF4F7B", stamp = 117223549295310, coins = 800, desc = "Un corazón rojo." },
	{ id = "dauber_flower", kind = "dauber", rarity = "raro", name = "Flor", color = "#FF7EC4", stamp = 91580502552442, coins = 900, desc = "Una flor de cinco pétalos." },
	{ id = "dauber_clover", kind = "dauber", rarity = "raro", name = "Trébol", color = "#3CC46A", stamp = 105736048745675, coins = 1000, desc = "Un trébol de cuatro hojas, de la suerte." },
	{ id = "dauber_moon", kind = "dauber", rarity = "raro", name = "Luna", color = "#FFD84A", stamp = 76825742931792, coins = 1200, desc = "Una luna creciente con sus cráteres." },
	{ id = "dauber_bolt", kind = "dauber", rarity = "raro", name = "Rayo", color = "#FFC93A", stamp = 93291250424647, coins = 1400, desc = "Un rayo amarillo." },
	{ id = "dauber_paw", kind = "dauber", rarity = "raro", name = "Huella", color = "#C98B5E", stamp = 130590110768876, coins = 1500, desc = "La huella de un gatito." },
	{ id = "dauber_bubble", kind = "dauber", rarity = "epico", name = "Burbuja", color = "#9DE7FF", stamp = 132334758909376, anim = "bubble", coins = 3000, desc = "Una pompa de jabón con reflejos de arcoíris que brillan." },
	{ id = "dauber_diamond", kind = "dauber", rarity = "epico", name = "Diamante", color = "#5FE3FF", stamp = 114281084135107, anim = "glint", coins = 4500, desc = "Un diamante que suelta destellos." },
	{ id = "dauber_rainbow", kind = "dauber", rarity = "epico", name = "Arcoíris", color = "#FFE07A", stamp = 95481214249353, anim = "shine", coins = 6000, desc = "Un arcoíris sobre una nube, con un brillo que lo cruza." },
	{ id = "dauber_xmas", kind = "dauber", rarity = "epico", name = "Copo de Navidad", color = "#7FD8FF", stamp = 112789623320126, anim = "frost", event = "xmas", desc = "Un copo de nieve con destellos helados. Se gana jugando en Navidad." },
	{ id = "dauber_aurora", kind = "dauber", rarity = "mitico", name = "Aurora", color = "#3D7BD9", stamp = 87535587978011, anim = "aurora", gems = 80, new = true, desc = "Cintas de aurora boreal que se mecen entre estrellas que titilan." },
	{ id = "dauber_phoenix", kind = "dauber", rarity = "mitico", name = "Fénix", color = "#FF8A2A", stamp = 88729267565949, anim = "flame", gems = 110, new = true, desc = "Un fuego de tres llamas que late y suelta chispas." },
	{ id = "dauber_crystal", kind = "dauber", rarity = "mitico", name = "Cristal Estelar", color = "#FF9AD8", stamp = 133422522587113, anim = "crystal", gems = 150, new = true, desc = "Una estrella de cristal que gira despacio, con destellos en las puntas." },
	{ id = "dauber_crown", kind = "dauber", rarity = "legendario", name = "Corona", color = "#FFC53D", stamp = 131745123293294, anim = "crown", vip = true, desc = "Una corona dorada que se mece, con destellos en sus puntas y un brillo que la cruza. Viene con el VIP." },
	{ id = "dauber_galaxy", kind = "dauber", rarity = "legendario", name = "Galaxia", color = "#9B6BFF", stamp = 120790828071698, anim = "galaxy", robux = "dauber_galaxy", desc = "Una galaxia que gira despacio, con estrellas que titilan a su alrededor." },
	{ id = "dauber_supernova", kind = "dauber", rarity = "legendario", name = "Supernova", color = "#FFC53D", stamp = 124450041450286, rays = 82446267657459, anim = "supernova", robux = "dauber_supernova", new = true, desc = "Un sol dorado que late, con una corona de rayos que gira y chispas que le dan vueltas." },
	-- de nivel (se ganan subiendo de nivel; las imágenes de Task 4)
	{ id = "dauber_medal", kind = "dauber", rarity = "raro", name = "Medalla", color = "#FFB020", stamp = 84599096910790, level = 5, new = true, desc = "Una medalla de oro con su cinta azul." },
	{ id = "dauber_trophy", kind = "dauber", rarity = "epico", name = "Trofeo", color = "#FFC53D", stamp = 120644072254764, anim = "trophy", level = 20, new = true, desc = "Una copa de campeón con un brillo que la cruza y destellos." },
	{ id = "dauber_comet", kind = "dauber", rarity = "mitico", name = "Cometa", color = "#7FD8FF", stamp = 82278902081479, anim = "comet", level = 35, new = true, desc = "Un cometa que va y viene dejando una cola de chispas." },
	{ id = "dauber_master", kind = "dauber", rarity = "legendario", name = "Bola Maestra", color = "#FFC53D", stamp = 78188949540579, anim = "master", level = 50, new = true, desc = "Una bola de bingo de oro con laurel que se mece, una corona de estrellas que le da vueltas y un brillo que la cruza." },

	{ id = "card_night", kind = "card", rarity = "normal", name = "Noche", free = true, panel = "#1A2560", cell = "#FFFFFF", ink = "#0B1026", desc = "Azul noche, el de siempre." },
	{ id = "card_ocean", kind = "card", rarity = "normal", name = "Océano", coins = 250, panel = "#0D3B5E", cell = "#E8F8FF", ink = "#06263D", desc = "Azul océano." },
	{ id = "card_sunset", kind = "card", rarity = "normal", name = "Atardecer", coins = 250, panel = "#5C1E3A", cell = "#FFF1E6", ink = "#3D0F1F", desc = "Granate de atardecer." },
	{ id = "card_lavender", kind = "card", rarity = "normal", name = "Lavanda", coins = 300, panel = "#3A2A6E", cell = "#F4EEFF", ink = "#24124F", desc = "Violeta lavanda." },
	{ id = "card_coral", kind = "card", rarity = "normal", name = "Coral", coins = 300, panel = "#7A2E2E", cell = "#FFF1EB", ink = "#4A1616", desc = "Rojo coral." },
	{ id = "card_mint", kind = "card", rarity = "raro", name = "Menta", coins = 700, panel = "#0F4A44", cell = "#EAFFF9", ink = "#07302B", corner = 137980231507587, desc = "Verde menta, con una hoja en la esquina." },
	{ id = "card_forest", kind = "card", rarity = "raro", name = "Bosque", coins = 800, panel = "#173F2B", cell = "#EEFFF2", ink = "#0E2A1B", corner = 104083155129351, desc = "Verde bosque, con un pino en la esquina." },
	{ id = "card_sky", kind = "card", rarity = "raro", name = "Cielo", coins = 900, panel = "#1E5A9C", cell = "#EEF7FF", ink = "#0B2A4D", corner = 113439735437729, desc = "Azul cielo, con una nube en la esquina." },
	{ id = "card_cocoa", kind = "card", rarity = "raro", name = "Cacao", coins = 1000, panel = "#4A2C18", cell = "#FFF4E6", ink = "#2B180B", corner = 126335343849723, desc = "Marrón cacao, con un pastel en la esquina." },
	{ id = "card_candy", kind = "card", rarity = "raro", name = "Caramelo", coins = 1200, panel = "#5B2A6E", cell = "#FFE8F6", ink = "#3A1046", corner = 136268604002437, desc = "Violeta caramelo, con un helado en la esquina." },
	{ id = "card_midnight", kind = "card", rarity = "raro", name = "Medianoche", coins = 1400, panel = "#0B0F2B", cell = "#E9ECFF", ink = "#0B0F2B", corner = 138674434293281, fx = "stars", desc = "Cielo de medianoche, con la luna y estrellas." },
	{ id = "card_ruby", kind = "card", rarity = "epico", name = "Rubí", coins = 3000, panel = "#5A0F24", cell = "#FFE9EF", ink = "#3A0716", fx = "gem", gem = "#FF3D5E", desc = "Una gema roja en la esquina y un brillo que lo cruza despacio." },
	{ id = "card_emerald", kind = "card", rarity = "epico", name = "Esmeralda", coins = 3000, panel = "#0D4A2E", cell = "#E6FFF0", ink = "#052A18", fx = "gem", gem = "#2BD67B", desc = "Una gema verde en la esquina y un brillo que lo cruza despacio." },
	{ id = "card_gold", kind = "card", rarity = "epico", name = "Oro", coins = 5000, panel = "#4A3608", cell = "#FFF6D6", ink = "#2B1F00", fx = "gold", desc = "Un brillo que lo cruza y destellos dorados que titilan." },
	{ id = "card_xmas", kind = "card", rarity = "epico", name = "Navidad", event = "xmas", panel = "#8E1B2A", cell = "#FFF8F0", ink = "#3A0A10", corner = 104083155129351, fx = "xmas", desc = "Borde dorado, un pino y nieve que cae despacio. Se gana jugando en Navidad." },
	{ id = "card_aurora", kind = "card", rarity = "mitico", name = "Aurora Boreal", gems = 90, panel = "#0B1640", cell = "#EEF4FF", ink = "#0B1640", fx = "aurora", new = true, desc = "Luces de aurora que ondulan despacio y estrellas que titilan." },
	{ id = "card_sakura", kind = "card", rarity = "mitico", name = "Jardín de Cerezos", gems = 110, panel = "#A9466F", cell = "#FFF6F0", ink = "#5A1F3A", corner = 92156311676613, fx = "sakura", new = true, desc = "Rosa de cerezo, con flores en la esquina que se mecen y pétalos que caen." },
	{ id = "card_sea", kind = "card", rarity = "mitico", name = "Fondo del Mar", gems = 130, panel = "#06325A", cell = "#E8F7FF", ink = "#05213B", corner = 71121971996295, fx = "sea", new = true, desc = "Azul del fondo del mar, con rayos de luz, burbujas que suben y un pez." },
	{ id = "card_vip", kind = "card", rarity = "legendario", name = "Neón VIP", vip = true, panel = "#140B3A", cell = "#F3EDFF", ink = "#1B0B45", fx = "vip", desc = "Un borde de colores que gira despacio y destellos. Viene con el VIP." },
	{ id = "card_diamond", kind = "card", rarity = "legendario", name = "Diamante", robux = "card_diamond", panel = "#0A3442", cell = "#E6FDFF", ink = "#03222D", fx = "diamond", desc = "Cristal azul con un borde helado que gira, un brillo que lo cruza, una gema y destellos." },
	{ id = "card_royal", kind = "card", rarity = "legendario", name = "Corona Real", robux = "card_royal", panel = "#6E1230", cell = "#FFF4E0", ink = "#3A0716", corner = 137777851381501, fx = "royal", new = true, desc = "Granate y oro: un borde dorado que gira, la corona y polvo de oro que flota." },
	-- de nivel
	{ id = "card_fair", kind = "card", rarity = "raro", name = "Feria", panel = "#1F6E73", cell = "#FFF6E8", ink = "#123E41", corner = 137887387775218, level = 10, new = true, desc = "Verde azulado de feria, con la noria en la esquina." },
	{ id = "card_party", kind = "card", rarity = "epico", name = "Fiesta", panel = "#5E2AA0", cell = "#FFF0FB", ink = "#3A1260", corner = 126567273954336, fx = "party", level = 25, new = true, desc = "Morado de fiesta, con serpentinas en la esquina, destellos de colores y un brillo que lo cruza." },
	{ id = "card_fireworks", kind = "card", rarity = "mitico", name = "Fuegos Artificiales", panel = "#141A4A", cell = "#EEF1FF", ink = "#141A4A", fx = "fireworks", level = 40, new = true, desc = "Cielo de noche con luces que lo barren y cohetes que suben y estallan en colores suaves." },
	{ id = "card_cosmos", kind = "card", rarity = "legendario", name = "Cosmos", panel = "#1B0F3D", cell = "#F1ECFF", ink = "#1B0F3D", corner = 120278373325323, fx = "cosmos", level = 55, new = true, desc = "Una galaxia que gira detrás de las casillas, un planeta en la esquina, estrellas fugaces y un borde de colores que gira." },

	{ id = "pet_chick", kind = "pet", rarity = "normal", name = "Pollito", color = "#FFD84A", coins = 300, new = true, desc = "Un pollito amarillo que flota a tu lado." },
	{ id = "pet_mouse", kind = "pet", rarity = "normal", name = "Ratoncito", color = "#B9BFD0", coins = 400, new = true, desc = "Un ratoncito gris de orejas rosas." },
	{ id = "pet_fish", kind = "pet", rarity = "normal", name = "Pececito", color = "#FF8A3D", coins = 500, new = true, desc = "Un pececito naranja que nada en el aire." },
	{ id = "pet_kitten", kind = "pet", rarity = "raro", name = "Gatito", color = "#FFB36B", coins = 900, new = true, desc = "Un gatito con su collar y su cascabel." },
	{ id = "pet_puppy", kind = "pet", rarity = "raro", name = "Perrito", color = "#D9A06C", coins = 1200, new = true, desc = "Un perrito con la lengua fuera y su chapa." },
	{ id = "pet_bunny", kind = "pet", rarity = "raro", name = "Conejito", color = "#F4F0FF", coins = 1500, new = true, desc = "Un conejito con su zanahoria." },
	{ id = "pet_owl", kind = "pet", rarity = "epico", name = "Búho", color = "#A67C52", coins = 3000, new = true, desc = "Un búho de grandes ojos dorados, con destellos dorados a su alrededor." },
	{ id = "pet_bee", kind = "pet", rarity = "epico", name = "Abeja", color = "#FFD23F", coins = 4500, new = true, desc = "Una abeja redondita que suelta polen que brilla." },
	{ id = "pet_octopus", kind = "pet", rarity = "epico", name = "Pulpo", color = "#C77DFF", coins = 6000, new = true, desc = "Un pulpo morado con destellos que suben despacio a su alrededor." },
	{ id = "pet_dragon", kind = "pet", rarity = "mitico", name = "Dragón", color = "#3CC48A", gems = 80, new = true, desc = "Un dragón que aletea, mueve la cola y echa humo." },
	{ id = "pet_unicorn", kind = "pet", rarity = "mitico", name = "Unicornio", color = "#FFB8E6", gems = 110, new = true, desc = "Un unicornio con alas: aletea, mueve la cola y deja destellos de colores." },
	{ id = "pet_phoenix", kind = "pet", rarity = "mitico", name = "Fénix", color = "#FF8A2A", gems = 150, new = true, desc = "Un fénix de fuego: aletea, ondea la cola y suelta chispas." },
	{ id = "pet_ball", kind = "pet", rarity = "legendario", name = "Bolita Real", color = "#FF2E88", vip = true, new = true, desc = "Una bolita rosa con corona, destellos dorados y tres bolitas de colores que le dan vueltas dejando estela. Viene con el VIP." },
	{ id = "pet_whale", kind = "pet", rarity = "legendario", name = "Ballena Celeste", color = "#7FD0FF", robux = "pet_whale", new = true, desc = "Una ballena celeste que nada en el aire, echa un chorro de estrellas y deja una estela." },
	{ id = "pet_lion", kind = "pet", rarity = "legendario", name = "León Dorado", color = "#FFC53D", robux = "pet_lion", new = true, desc = "Un león dorado con corona, una capa roja que ondea, destellos y una estela dorada." },
	-- de nivel
	{ id = "pet_panda", kind = "pet", rarity = "raro", name = "Panda", color = "#E9EEF5", level = 15, new = true, desc = "Un osito panda con su brote de bambú." },
	{ id = "pet_penguin", kind = "pet", rarity = "epico", name = "Pingüino", color = "#6FB7FF", level = 30, new = true, desc = "Un pingüino con bufanda roja y copos que brillan a su alrededor." },
	{ id = "pet_fox", kind = "pet", rarity = "mitico", name = "Zorro Estelar", color = "#5A6CFF", level = 45, new = true, desc = "Un zorro azul noche que mueve su cola de estrellas y deja polvo de estrellas." },
	{ id = "pet_griffin", kind = "pet", rarity = "legendario", name = "Grifo Dorado", color = "#FFC53D", level = 60, new = true, desc = "Un grifo de oro que aletea y deja una estela de destellos." },

	{ id = "title_fan", kind = "title", rarity = "normal", name = "Amante del Bingo", coins = 200, new = true, desc = "Para quien no se pierde una partida." },
	{ id = "title_luck", kind = "title", rarity = "normal", name = "Buena Suerte", coins = 300, new = true, desc = "Un deseo para cada cartón." },
	{ id = "title_hunter", kind = "title", rarity = "normal", name = "Cazanúmeros", coins = 400, new = true, desc = "Siempre a la caza del número que falta." },
	{ id = "title_hawk", kind = "title", rarity = "raro", name = "Ojo de Halcón", coins = 900, new = true, desc = "No se le escapa ni una bola." },
	{ id = "title_quick", kind = "title", rarity = "raro", name = "Mano Rápida", coins = 1200, new = true, desc = "Marca antes de que la bola acabe de salir." },
	{ id = "title_pure", kind = "title", rarity = "raro", name = "Pura Suerte", coins = 1500, new = true, desc = "La suerte va siempre de su lado." },
	{ id = "title_star", kind = "title", rarity = "epico", name = "Estrella del Bingo", coins = 3000, new = true, desc = "Brilla en todas las mesas." },
	{ id = "title_clover", kind = "title", rarity = "epico", name = "Trébol de Oro", coins = 4000, new = true, desc = "Un trébol de cuatro hojas, de oro." },
	{ id = "title_streak", kind = "title", rarity = "epico", name = "Racha Imparable", coins = 5000, new = true, desc = "Cuando empieza a ganar, no hay quien le pare." },
	{ id = "title_soul", kind = "title", rarity = "mitico", name = "Alma de Bingo", gems = 80, new = true, desc = "El bingo le corre por las venas." },
	{ id = "title_cosmic", kind = "title", rarity = "mitico", name = "Fuerza Cósmica", gems = 110, new = true, desc = "Juega con la fuerza de las estrellas." },
	{ id = "title_dragon", kind = "title", rarity = "mitico", name = "Corazón de Dragón", gems = 150, new = true, desc = "Valentía y fuego en cada partida." },
	{ id = "title_vip", kind = "title", rarity = "legendario", name = "Realeza VIP", vip = true, new = true, desc = "El título de la realeza del bingo. Viene con el VIP." },
	{ id = "title_legend", kind = "title", rarity = "legendario", name = "Leyenda Viviente", robux = "title_legend", new = true, desc = "Todo el mundo conoce su nombre." },
	{ id = "title_majesty", kind = "title", rarity = "legendario", name = "Majestad del Bingo", robux = "title_majesty", new = true, desc = "Lleva la corona del bingo allá donde va." },
	-- se ganan
	{ id = "title_lv10", kind = "title", rarity = "raro", name = "Promesa del Bingo", earn = "level", goal = 10, new = true, desc = "Para quien llega al nivel 10." },
	{ id = "title_lv25", kind = "title", rarity = "epico", name = "Talento Puro", earn = "level", goal = 25, new = true, desc = "Para quien llega al nivel 25." },
	{ id = "title_lv50", kind = "title", rarity = "mitico", name = "Mente Maestra", earn = "level", goal = 50, new = true, desc = "Para quien llega al nivel 50." },
	{ id = "title_lv75", kind = "title", rarity = "legendario", name = "Gran Leyenda", earn = "level", goal = 75, new = true, desc = "Para quien llega al nivel 75." },
	{ id = "title_lv100", kind = "title", rarity = "legendario", name = "Leyenda Centenaria", earn = "level", goal = 100, new = true, desc = "Para quien llega al nivel 100." },
	{ id = "title_m10", kind = "title", rarity = "raro", name = "Paso Firme", earn = "missions", goal = 10, new = true, desc = "Para quien cumple 10 misiones." },
	{ id = "title_m50", kind = "title", rarity = "epico", name = "Misión Cumplida", earn = "missions", goal = 50, new = true, desc = "Para quien cumple 50 misiones." },
	{ id = "title_m150", kind = "title", rarity = "mitico", name = "Constancia de Oro", earn = "missions", goal = 150, new = true, desc = "Para quien cumple 150 misiones." },
	{ id = "title_xmas", kind = "title", rarity = "epico", name = "Espíritu Navideño", event = "xmas", new = true, desc = "El título de la Navidad. Se gana jugando en Navidad." },
	{ id = "title_golden", kind = "title", rarity = "mitico", name = "Cazatesoros", earn = "golden", goal = 1, new = true, desc = "Para quien encuentra todas las bolas doradas de una semana." },
}

-- Robux. id = el número que da Roblox al crear el pase o el producto; 0 = todavía no está creado
-- (en Studio se simula la compra para poder probarlo; en el juego publicado sale «Muy pronto»).
Catalog.PASSES = {
	vip = { id = 2117070334, name = "VIP", robux = 99, text = "+25 % de monedas y de XP al jugar y +25 % de gemas, una misión diaria más, etiqueta VIP, título Realeza VIP, marcador Corona, cartón Neón VIP, mascota Bolita Real, y las mesas VIP y el trono de la plaza." },
}
-- Servidor privado (lo vende Roblox; se activó por Open Cloud, privateServerPriceRobux). Si cambia allí el
-- precio, cámbialo aquí: solo se usa para el texto del botón.
Catalog.PRIVATE_SERVER_ROBUX = 25
Catalog.PRODUCTS = {
	coins2x = {
		id = 3742215325, name = "Monedas x2", robux = 15,
		text = Catalog.X2_CHARGES .. " cargas de " .. Catalog.X2_SECONDS // 60 .. " minutos de juego con el doble de monedas. Actívalas cuando quieras.",
	},
	hint3 = {
		id = 3742215387, name = Catalog.HINTS .. " lupas", robux = 10,
		text = "Cada lupa dura una partida: el número que acaba de salir se ilumina en tus cartones. Lo marcas tú.",
	},
	dauber_galaxy = { id = 3742215392, name = "Marcador Galaxia", robux = 25, item = "dauber_galaxy" },
	card_diamond = { id = 3742215394, name = "Cartón Diamante", robux = 35, item = "card_diamond" },
	dauber_supernova = { id = 3743631221, name = "Marcador Supernova", robux = 25, item = "dauber_supernova" },
	card_royal = { id = 3743631333, name = "Cartón Corona Real", robux = 35, item = "card_royal" },
	pet_whale = { id = 3743631344, name = "Mascota Ballena Celeste", robux = 49, item = "pet_whale" },
	pet_lion = { id = 3743631352, name = "Mascota León Dorado", robux = 49, item = "pet_lion" },
	title_legend = { id = 3744095343, name = "Título Leyenda Viviente", robux = 25, item = "title_legend" },
	title_majesty = { id = 3744095480, name = "Título Majestad del Bingo", robux = 25, item = "title_majesty" },
}

Catalog.itemById = {}
Catalog.itemByLevel = {}
Catalog.titleByLevel = {} -- títulos que se ganan al llegar a un nivel (earn = "level")
for _, item in Catalog.ITEMS do
	Catalog.itemById[item.id] = item
	if item.level then
		Catalog.itemByLevel[item.level] = item
	end
	if item.earn == "level" then
		Catalog.titleByLevel[item.goal] = item
	end
end

-- Cómo se gana lo que no se compra (la tienda y NIVELES lo dicen así).
function Catalog.earnText(item): string
	if item.earn == "level" or item.level then
		return "Se gana en el nivel " .. (item.goal or item.level)
	elseif item.earn == "missions" then
		return "Cumple " .. item.goal .. " misiones"
	elseif item.earn == "golden" then
		return "Junta las bolas doradas de una semana" -- corto: cabe en la tarjeta de la tienda
	elseif item.event then
		return "Juega " .. Catalog.XMAS_GAMES .. " partidas en Navidad"
	end
	return ""
end

-- Lo que da subir al nivel `level`: monedas, gemas y, cada LEVEL_EVERY niveles, su objeto (después de LEVEL_TOP, gemas
-- extra). Lo usan el servidor (Economy) y el aviso y la ventana NIVELES del cliente.
function Catalog.levelReward(level: number): { coins: number, gems: number, item: any? }
	local extra = if level > Catalog.LEVEL_TOP and level % Catalog.LEVEL_EVERY == 0 then Catalog.LEVEL_EXTRA_GEMS else 0
	return { coins = Catalog.levelCoins(level), gems = Catalog.LEVEL_GEMS + extra, item = Catalog.itemByLevel[level] }
end
Catalog.missionById = {}
for _, m in Catalog.MISSIONS do
	Catalog.missionById[m.id] = m
end

-- Comprobación al cargar: cada objeto con su rango; al menos 3 de cada rango en cada sección (sin contar los de
-- evento, los de nivel ni los que se ganan); normal, raro y épico con monedas, mítico con gemas, legendario con Robux o VIP; y precios que no se
-- cruzan entre rangos (el normal más caro cuesta menos que el raro más barato, y así).
do
	local EARN = { level = true, missions = true, golden = true }
	local count, low, high = {}, {}, {}
	for _, item in Catalog.ITEMS do
		local r = Catalog.rarity[item.rarity or ""]
		assert(r, "Catálogo: " .. item.id .. " no tiene rango")
		local key = item.kind .. ":" .. item.rarity
		local product = item.robux and Catalog.PRODUCTS[item.robux]
		if item.earn then
			assert(EARN[item.earn] and (item.goal or 0) > 0, "Catálogo: " .. item.id .. " no dice cómo se gana")
			assert(not (item.coins or item.gems or item.robux or item.vip or item.event or item.level), "Catálogo: " .. item.id .. " se gana y no se vende")
		elseif item.level then
			-- de nivel: lo comprueba el bloque de los premios de nivel
		elseif r.index <= 3 then
			assert(item.coins or item.event or (item.free and r.index == 1), "Catálogo: " .. item.id .. " se compra con monedas")
		elseif r.index == 4 then
			assert(item.gems, "Catálogo: " .. item.id .. " se compra con gemas")
		else
			assert(item.vip or (product and product.item == item.id), "Catálogo: " .. item.id .. " es de Robux o del VIP")
		end
		if not item.event and not item.level and not item.earn then
			count[key] = (count[key] or 0) + 1
			local price = item.coins or item.gems
			if price then
				low[key], high[key] = math.min(low[key] or math.huge, price), math.max(high[key] or 0, price)
			end
		end
	end
	for _, kind in { "dauber", "card", "pet", "title" } do
		for i, r in Catalog.RARITIES do
			local key = kind .. ":" .. r.key
			assert((count[key] or 0) >= 3, "Catálogo: faltan objetos " .. r.key .. " en " .. kind)
			if i <= 2 then
				local after = kind .. ":" .. Catalog.RARITIES[i + 1].key
				assert((high[key] or 0) < (low[after] or math.huge), "Catálogo: precios cruzados entre " .. key .. " y " .. after)
			end
		end
	end
	for key, product in Catalog.PRODUCTS do
		assert(not product.item or Catalog.itemById[product.item], "Catálogo: el producto " .. key .. " da un objeto que no existe")
	end
end

-- Premios de nivel: un objeto exclusivo (no se vende) cada LEVEL_EVERY niveles del 5 al LEVEL_TOP, que va marcador →
-- cartón → mascota y sube de rango cada tres (5–15 raros, 20–30 épicos, 35–45 míticos, 50–60 legendarios).
do
	local KINDS = { "dauber", "card", "pet" }
	local n = 0
	for level = Catalog.LEVEL_EVERY, Catalog.LEVEL_TOP, Catalog.LEVEL_EVERY do
		n += 1
		local item = Catalog.itemByLevel[level]
		assert(item, "Catálogo: falta el objeto del nivel " .. level)
		assert(item.kind == KINDS[(n - 1) % 3 + 1], "Catálogo: el objeto del nivel " .. level .. " no es " .. KINDS[(n - 1) % 3 + 1])
		assert(Catalog.rarity[item.rarity].index == 2 + (level - Catalog.LEVEL_EVERY) // (3 * Catalog.LEVEL_EVERY), "Catálogo: el objeto del nivel " .. level .. " no tiene el rango que toca")
		assert(not (item.coins or item.gems or item.robux or item.vip or item.event), "Catálogo: " .. item.id .. " es de nivel y no se vende")
	end
	local count = 0
	for _ in Catalog.itemByLevel do
		count += 1
	end
	assert(count == n, "Catálogo: hay objetos de nivel fuera del camino")
	local r2, r10, r52, r65 = Catalog.levelReward(2), Catalog.levelReward(10), Catalog.levelReward(52), Catalog.levelReward(65)
	assert(r2.coins == 50 and r2.gems == 3 and r2.item == nil, "Catálogo: premio del nivel 2")
	assert(r10.item ~= nil and r10.item.id == "card_fair", "Catálogo: premio del nivel 10")
	assert(r52.gems == 3 and r52.item == nil, "Catálogo: premio del nivel 52")
	assert(r65.gems == 28 and r65.item == nil, "Catálogo: premio del nivel 65")
	assert(Catalog.titleByLevel[10] and Catalog.titleByLevel[10].id == "title_lv10", "Catálogo: título del nivel 10")
end

-- El VIP da +VIP_BONUS de XP y de gemas (de todas: misiones, racha diaria y niveles), redondeado: ninguna fuente da
-- menos de 3 gemas, así que siempre suma al menos una.
assert(Catalog.withVip(3, true) == 4 and Catalog.withVip(5, true) == 6 and Catalog.withVip(10, true) == 13, "Catálogo: gemas con VIP")
assert(Catalog.withVip(15, true) == 19 and Catalog.withVip(20, true) == 25, "Catálogo: XP y gemas con VIP")
assert(Catalog.withVip(10, false) == 10 and Catalog.withVip(0, true) == 0, "Catálogo: sin VIP o sin nada")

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

-- Navidad en la plaza (adornos, nieve y la figura ÁRBOL): del 1 de diciembre al 6 de enero, Reyes incluido
-- (fecha UTC). christmasYear dice de qué año es (la de diciembre de 2026 y enero de 2027 es la 2026), o nil.
function Catalog.christmasYear(t: number?): number?
	local d = os.date("!*t", t or os.time())
	if d.month == 12 then
		return d.year
	elseif d.month == 1 and d.day <= 6 then
		return d.year - 1
	end
	return nil
end
function Catalog.christmas(t: number?): boolean
	return Catalog.christmasYear(t) ~= nil
end
Catalog.XMAS_GAMES = 10 -- partidas jugadas en Navidad para ganar el cartón y el marcador de Navidad (event = "xmas")

-- Días desde 1970 (UTC) y semanas que empiezan el lunes (el 1/1/1970 fue jueves).
function Catalog.day(t: number?): number
	return (t or os.time()) // 86400
end
function Catalog.week(t: number?): number
	return (Catalog.day(t) + 3) // 7
end

return Catalog

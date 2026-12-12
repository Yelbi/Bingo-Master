# Títulos, marcadores rehechos y potenciadores nuevos — diseño

Fecha: 12-12-2026. Cambia la regla «un premio cada 4 niveles» de
`docs/superpowers/specs/2026-12-12-niveles-y-mascotas-3d-design.md` (ahora cada 5). Lo usa el plan
`docs/superpowers/plans/2026-12-12-titulos-marcadores-potenciadores.md`.

Pedido del dueño (literal): «Quiero que cada 5 niveles es que se consiga la recompensa especial y que quiero que
incluyas una nueva seccion en la tienda llamada titulos donde aparecen algunos titulos que los usuarios pueden comprar
y otros que podran ganar subiendo de nivel o haciendo alguna misicion o evento. Despues de eso quiero que te centres
completamente en el diseño de los marcadores ya que los marcadores normales se ven bien pero a partir de los raros su
diseño se ve muy raro y con diseño algo pesimo y poco trabajado. Tambien quiero mejorar la seccion de los
pontenciadores y que estos se vean mejores y quiero que cambies el potenciador de 3 comodines por uno que te de pista
de donde el jugador debe de marcar, tambien el x2 en gemas, el inventario de potenciadores estara en el boton de
conseguir potenciadores y el bonus de amigo.»

Respuestas del dueño:
- Pista: «Sera como resaltar el ultimo numero y durara por una partida completa.»
- Dónde se ven los títulos: «Cabeza, ganadores y ranking».
- Títulos legendarios: «2 con Robux y 1 con VIP» (crear 2 productos de R$25, aprobado).
- Marcadores: «Formas mejoradas» (cada uno conserva su forma, redibujado con más detalle y un hueco claro para el número).

Orden pedido: niveles y títulos → marcadores → potenciadores.

## 1. Premio especial cada 5 niveles

- `LEVEL_EVERY = 5`, `LEVEL_TOP = 60`: los 12 objetos de nivel pasan a 5, 10 … 60 (raros 5–15, épicos 20–30,
  míticos 35–45, legendarios 50–60). Desde el 65, +25 gemas cada 5 niveles. Monedas y gemas por nivel, igual.
- Nadie pierde nada: lo que ya era tuyo sigue siéndolo (al llegar a su nivel nuevo no se da dos veces).

## 2. Títulos

Un título es un objeto más de la tienda (`kind = "title"`): se lleva uno o ninguno. Se ve bajo el nombre, sobre la
cabeza (lo ven todos), en la pausa de ganadores y en el RANKING. No da ventajas.

Aspecto por rango (como el resto de la tienda): normal, texto limpio; raro, placa con borde de su color; épico, texto
con degradado y destellos quietos; mítico, degradado que se mueve y destellos; legendario, oro con un brillo que lo
cruza, corona y destellos. MENOS EFECTOS quita los destellos.

Se compran (3 por rango): normal, raro y épico con monedas, mítico con gemas, legendario 2 con Robux (R$25) y 1 con
el VIP.

| Rango | Títulos (precio) |
|---|---|
| Normal | Amante del Bingo (200), Buena Suerte (300), Cazanúmeros (400) |
| Raro | Ojo de Halcón (900), Mano Rápida (1200), Pura Suerte (1500) |
| Épico | Estrella del Bingo (3000), Trébol de Oro (4000), Racha Imparable (5000) |
| Mítico | Alma de Bingo (80 gemas), Fuerza Cósmica (110), Corazón de Dragón (150) |
| Legendario | Leyenda Viviente (R$25), Majestad del Bingo (R$25), Realeza VIP (VIP) |

Se ganan (no se venden):
- Por nivel: 10 Promesa del Bingo (raro), 25 Talento Puro (épico), 50 Mente Maestra (mítico), 75 Gran Leyenda
  (legendario), 100 Leyenda Centenaria (legendario).
- Por misiones cumplidas (cuenta de siempre, desde hoy): 10 Paso Firme (raro), 50 Misión Cumplida (épico), 150
  Constancia de Oro (mítico).
- Por eventos: Espíritu Navideño (épico, 10 partidas en Navidad, con el cartón y el marcador de Navidad);
  Cazatesoros (mítico, encontrar todas las bolas doradas de una semana).

Nombres neutros (sin «campeón/campeona»): un título lo lleva cualquiera.

Dónde más: NIVELES enseña los títulos de nivel en el camino; MISIONES, cuántas llevas y el próximo título; el aviso de
subir de nivel nombra el título ganado.

## 3. Marcadores desde raro: formas mejoradas

Los normales no se tocan. Los 21 de raro hacia arriba conservan su forma (estrella, corazón, flor, trébol, luna, rayo,
huella, medalla; burbuja, diamante, arcoíris, copo, trofeo; aurora, fénix, cristal, cometa; corona, galaxia,
supernova, bola maestra) y se redibujan:
- mismo lenguaje que los normales (tinta brillante con borde más oscuro y brillo suave), formas más llenas y con más
  oficio (bisel interior, sombras, detalles pequeños);
- un hueco tranquilo en el centro para el número, que se lea en una casilla de móvil;
- más trabajo cuanto más alto el rango (raro: forma limpia y con volumen; épico: materiales — cristal, oro, hielo,
  pompa; mítico: capas y luz; legendario: lo más rico, oro, gemas, adornos);
- sus animaciones (Looks) siguen; se recolocan si el dibujo cambia de sitio.

## 4. Potenciadores

- **Pista** (sustituye a los 3 comodines; mismo producto, R$10, ahora «3 pistas»): una pista dura una partida. Desde
  que la usas hasta que acaba la partida, el número que acaba de salir se resalta en tus cartones si lo tienes. No
  marca nada: marcas tú. Los comodines que alguien tuviera pasan a ser pistas.
- **Monedas x2**: se guarda en cargas de 15 minutos que se activan cuando quieras. Con Robux (R$15) 2 cargas; con
  gemas, 1 carga por 25 gemas.
- **Bonus de amigo**: +10 % de monedas si en tu servidor juega alguien que es tu amigo en Roblox. Se suma al VIP y
  luego cuenta el x2.
- **Inventario**: el botón de la partida «CONSEGUIR COMODINES» pasa a «POTENCIADORES» y abre el inventario: pistas
  (USAR), cargas de x2 (ACTIVAR, y el tiempo que queda), el bonus de amigo (activo o no, INVITAR) y CONSEGUIR MÁS (la
  pestaña de la tienda). También se abre desde la tienda y desde el «x2» de la barra de arriba.
- **Tienda, POTENCIADORES**: tarjetas nuevas con dibujos propios.

## Reglas que siguen

Español y sin emojis; nada de neón; animaciones tranquilas; MENOS EFECTOS; sin pago aleatorio; Robux no compra monedas
ni gemas; sin automarcado ni desmarcar; los objetos y títulos ganados no se venden; mínimo 3 por rango en cada
sección; pruebas sin comprar y con el perfil de Studio guardado antes y restaurado después.

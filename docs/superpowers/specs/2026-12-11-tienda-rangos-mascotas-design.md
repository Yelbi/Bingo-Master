# Tienda con rangos y mascotas: diseño

Fecha: 11/12/2026. Pedido por el dueño del juego («Bingo Master», Roblox).

## Qué se quiere y por qué

La tienda tiene que tener más cosas que conseguir y una escalera clara de mejor a peor, para que siempre haya
algo nuevo por lo que jugar. Se añade una sección nueva, **MASCOTAS**, y cada objeto de **MARCADORES**,
**CARTONES** y **MASCOTAS** lleva un rango:

| Rango | Cómo se consigue | Cómo es |
|---|---|---|
| Normal | Monedas, lo más barato | Cosas simples |
| Raro | Monedas, algo más caro | Mejor diseño que el normal |
| Épico | Monedas, mucho más caro | Ya tiene animación |
| Mítico | Gemas | Lo mejor que se compra con gemas: diseño excelente y animación (al menos tan bueno como el épico) |
| Legendario | Solo Robux, o incluido en el VIP | Lo más exclusivo |

Mínimo 3 objetos de cada rango en cada una de esas tres secciones.

Las mascotas son 3D: flotan junto al personaje y las ven todos (lo eligió el dueño).

## Objetivos, no objetivos y lo que lo estropearía

- Objetivos: el rango se ve en la tienda de un vistazo, cada rango se nota mejor que el anterior, las mascotas
  lucen en la plaza y en las mesas, y nada pesa en móviles.
- No objetivos: rangos en POTENCIADORES o en el VIP (son consumibles y un pase); intercambiar objetos; subir de nivel
  las mascotas; mascotas que den monedas, gemas o ventajas en el bingo.
- Lo que lo estropearía aunque funcione:
  - Huevos o sobres sorpresa: nada de pago es aleatorio en este juego.
  - Mascotas que ayudan a ganar: sería pagar para ganar.
  - Neón, brillos fuertes o animaciones rápidas: el juego es tranquilo.
  - Que los cartones animados distraigan de los números.

## Restricciones

- Reglas del juego: sin apuestas ni nada aleatorio de pago; Robux nunca compra monedas ni gemas; sin emojis en la
  interfaz; animaciones tranquilas; la opción MENOS EFECTOS quita lo más llamativo.
- Los productos de Robux que se crean en Roblox no se pueden borrar: se crean solo con permiso del dueño. Mientras
  no existen, su `id` es 0: en Studio la compra se simula y en el juego publicado sale «Muy pronto».
- Las imágenes nuevas se dibujan con `assets/dibujos.py`, se copian a `~/Imágenes/bingo-master` y se suben como
  hasta ahora.
- Nadie juega todavía (0 visitas): se pueden cambiar precios y rangos de lo que ya existe. No se borra ningún `id`
  de objeto, porque los perfiles guardan los que tienen.

## Cómo se construye (enfoques)

1. **Elegido: mascotas hechas con piezas desde el código.** Cada mascota es una receta de piezas (bolas, cuñas,
   cilindros) en un módulo compartido, con el estilo del mundo. Cada cliente dibuja y mueve las mascotas de todos.
   Va en el repositorio y no hay que subir nada.
2. Mallas generadas o de Blender: más orgánicas, pero cada una se sube a Roblox, queda fuera del repositorio,
   el resultado varía y animarlas exige esqueleto. Descartado por eso.
3. Modelos gratis de la tienda de creadores: estilos que no casan, licencias dudosas y scripts ajenos. Descartado.

## Rangos

| Rango | Clave | Color de la etiqueta | Precio |
|---|---|---|---|
| NORMAL | `normal` | gris azulado `#A9B4CC` | 150–500 monedas |
| RARO | `raro` | azul `#4FA8FF` | 700–1.500 monedas |
| ÉPICO | `epico` | violeta `#A66BFF` | 3.000–6.000 monedas |
| MÍTICO | `mitico` | rosa `#FF6FA8` | 60–150 gemas |
| LEGENDARIO | `legendario` | oro `#FFC53D` | Robux o VIP |

Los objetos de inicio (marcador Clásico, cartón Noche) son normales y gratis. Los de evento (Navidad) llevan
rango (épico) pero se siguen ganando jugando, y no cuentan para el mínimo de 3.

Qué significa cada rango en el dibujo:
- Normal: un color o una forma sencilla, sin animación.
- Raro: forma o adorno con más detalle (un dibujo en la esquina del cartón, accesorios en la mascota), sin animación.
- Épico: una animación tranquila.
- Mítico: el diseño más trabajado y al menos dos animaciones; las mascotas, además, una estela suave.
- Legendario: como el mítico o mejor, y con un detalle único.

## Objetos

Precios: el punto de partida; el constructor los puede ajustar dentro del rango.

### MARCADORES (el sello de las casillas)

| Rango | Objeto | Precio | Estado | Diseño y animación |
|---|---|---|---|---|
| Normal | Clásico | gratis | ya existe | punto de tinta |
| Normal | Lima, Cielo | 150 | ya existe | punto de tinta |
| Normal | Sol, Menta | 200 | ya existe | punto de tinta |
| Normal | Lavanda, Cereza | 250 | ya existe | punto de tinta |
| Raro | Estrella | 700 | ya existe | estrella |
| Raro | Corazón | 800 | ya existe (antes 25 gemas) | corazón |
| Raro | Flor | 900 | ya existe | flor de cinco pétalos |
| Raro | Trébol | 1.000 | ya existe | trébol de cuatro hojas |
| Raro | Luna | 1.200 | ya existe | luna llena con cráteres |
| Raro | Rayo | 1.400 | ya existe (antes 20 gemas) | rayo |
| Raro | Huella | 1.500 | ya existe (antes 35 gemas) | huella |
| Épico | Burbuja | 3.000 | ya existe (antes 30 gemas) | se mece y flota un poco |
| Épico | Diamante | 4.500 | ya existe (antes 50 gemas) | latido suave y un destello que aparece y se apaga |
| Épico | Arcoíris | 6.000 | ya existe (antes 60 gemas) | latido suave y un brillo que lo cruza |
| Épico | Copo de Navidad | evento | ya existe | gira despacio |
| Mítico | Aurora | 80 gemas | nuevo dibujo | cintas de aurora (menta, turquesa, violeta) sobre azul noche; se mece y titilan destellos alrededor |
| Mítico | Fénix | 110 gemas | nuevo dibujo | pluma de fuego dorada y naranja; late como una llama y suben chispas |
| Mítico | Cristal Estelar | 150 gemas | nuevo dibujo | estrella de cristal facetada rosa y lila; gira despacio con destellos en las puntas |
| Legendario | Corona | VIP | ya existe | se añaden destellos que titilan |
| Legendario | Galaxia | R$25 | ya existe | gira (como ahora) |
| Legendario | Supernova | R$25 | nuevo (dos dibujos) | núcleo dorado que late y una corona de rayos que gira al revés; destellos que orbitan |

### CARTONES (el aspecto del cartón)

| Rango | Objeto | Precio | Estado | Diseño y animación |
|---|---|---|---|---|
| Normal | Noche | gratis | ya existe | colores lisos |
| Normal | Océano, Atardecer | 250 | ya existe | colores lisos |
| Normal | Lavanda, Coral | 300 | ya existe | colores lisos |
| Raro | Menta | 700 | ya existe | + dibujo de una hoja en la esquina y un borde interior fino |
| Raro | Bosque | 800 | ya existe | + pino en la esquina |
| Raro | Cielo | 900 | ya existe | + nube en la esquina |
| Raro | Cacao | 1.000 | ya existe | + pastel en la esquina |
| Raro | Caramelo | 1.200 | ya existe (antes 30 gemas) | + helado en la esquina |
| Raro | Medianoche | 1.400 | ya existe (antes 40 gemas) | + luna en la esquina y puntitos de estrellas fijos |
| Épico | Rubí | 3.000 | ya existe (antes 60 gemas) | gema roja en la esquina; un brillo lo cruza despacio |
| Épico | Esmeralda | 3.000 | ya existe (antes 60 gemas) | gema verde en la esquina; un brillo lo cruza despacio |
| Épico | Oro | 5.000 | ya existe (antes 80 gemas) | brillo que lo cruza y destellos dorados que titilan |
| Épico | Navidad | evento | ya existe | + nieve que cae despacio |
| Mítico | Aurora Boreal | 90 gemas | nuevo | azul noche con un degradado verde, turquesa y violeta que ondula despacio y estrellas que titilan |
| Mítico | Jardín de Cerezos | 110 gemas | nuevo | rosa empolvado a crema; flores en la esquina y pétalos que caen en diagonal |
| Mítico | Fondo del Mar | 130 gemas | nuevo | azul profundo; rayos de luz que se mueven, burbujas que suben y un pez en la esquina |
| Legendario | Neón VIP | VIP | ya existe | + borde con degradado que gira despacio y destellos |
| Legendario | Diamante | R$35 | ya existe | + destellos que titilan (ya tiene brillo y gema) |
| Legendario | Corona Real | R$35 | nuevo | granate y oro; borde dorado que gira despacio, corona en la esquina, polvo dorado que flota y un brillo que lo cruza |

Las animaciones van detrás de las casillas y no tocan los números.

### MASCOTAS (nuevas, 3D)

| Rango | Mascota | Precio | Diseño | Animación |
|---|---|---|---|---|
| Normal | Pollito | 300 | bola amarilla, pico naranja, alitas | ninguna (solo flota) |
| Normal | Ratoncito | 400 | gris, orejas redondas rosas por dentro, bigotes, cola fina | ninguna |
| Normal | Pececito | 500 | naranja, aleta de cola y aletas laterales | ninguna |
| Raro | Gatito | 900 | orejas con interior rosa, cola curvada, collar con cascabel | ninguna |
| Raro | Perrito | 1.200 | orejas caídas, hocico, lengua, collar con chapa | ninguna |
| Raro | Conejito | 1.500 | orejas largas, cola de algodón, mofletes, una zanahoria | ninguna |
| Épico | Búho | 3.000 | plumas en dos tonos, cejas, garras | aletea cada pocos segundos, parpadea y gira la cabeza |
| Épico | Abeja | 4.500 | cuerpo a rayas, antenas, alas translúcidas | alas que zumban, antenas que se mecen |
| Épico | Pulpo | 6.000 | ocho tentáculos, ventosas | los tentáculos ondulan en ola y parpadea |
| Mítico | Dragón | 80 gemas | cuernos, cresta, alas de membrana, escamas en el vientre | aletea, la cola se mece, a veces suelta una nubecita de humo; estela suave |
| Mítico | Unicornio | 110 gemas | con alas, cuerno en espiral, crin pastel | aletea, la crin ondea; estela de destellos |
| Mítico | Fénix | 150 gemas | plumas de fuego naranja y oro, cola larga | aletea, la cola ondea; caen chispas cálidas |
| Legendario | Bolita Real | VIP | una bola de bingo con cara y corona | tres bolitas de colores giran a su alrededor; destellos |
| Legendario | Ballena Celeste | R$49 | ballena azul cielo con barriga clara | nada en el aire, la cola bate, sale un chorrito de estrellas; estela de estrellas |
| Legendario | León Dorado | R$49 | melena dorada en capas, corona, capa roja | la capa ondea, la cola se mece; destellos dorados |

Cómo viven las mascotas en el juego:
- Tamaño de 1,5 a 2,5 studs. Flotan a un lado y un poco detrás del personaje, con un balanceo lento, y siguen sus
  movimientos con suavidad. Con el personaje sentado, flotan al lado del asiento.
- Ninguna choca ni tapa clics, cámara o rayos (sin colisión ni consultas).
- Solo se mueven y animan las que están a menos de ~150 studs de la cámara; las demás se esconden.
- Con MENOS EFECTOS se quitan las estelas y las chispas; el resto de la animación sigue.
- Sin nombre encima: ya está la etiqueta VIP.

## Tienda

- Pestañas: MARCADORES, CARTONES, MASCOTAS, POTENCIADORES, VIP.
- En las tres secciones con rangos, los objetos van agrupados por rango, de NORMAL a LEGENDARIO, con una cabecera
  por grupo («NORMAL · lo más sencillo», «LEGENDARIO · Robux o VIP»…), y por precio dentro de cada grupo.
- Cada tarjeta lleva la etiqueta del rango arriba a la izquierda (NUEVO pasa a la derecha) y el borde con el color del
  rango. Las épicas, míticas y legendarias tienen un brillo lento en la tarjeta.
- La vista previa es la de verdad: el sello o el cartón con su animación, y la mascota en 3D girando despacio.
- Botones como ahora: precio, USAR, EN USO, SOLO VIP o R$. Las mascotas tienen además QUITAR (ir sin mascota); de
  inicio no se lleva ninguna.
- NUEVO, solo en lo que entra con esta versión.
- La tarjeta del VIP nombra todo lo que incluye, con sus legendarios.

## Datos y servidor

- `Catalog.ITEMS`: cada objeto con `rarity`; las mascotas con `kind = "pet"`; los marcadores y cartones con su
  animación (campo nuevo, por ejemplo `anim`). `Catalog.RARITIES` da el orden, el nombre y el color de cada rango.
- `Catalog` comprueba al cargar (con `assert`): todos los objetos tienen rango; hay al menos 3 de cada rango en
  cada sección (sin contar los de evento); normales, raros y épicos van con monedas, míticos con gemas y legendarios
  con Robux o VIP; y los precios no se cruzan entre rangos (el normal más caro cuesta menos que el raro más barato,
  y así con los demás).
- Perfil: `equipped.pet` (sin clave = sin mascota). Comprar o recibir una mascota la pone.
- El servidor pone el atributo `Pet` en cada jugador (al cargar el perfil y al cambiarla); así todos los clientes saben
  qué mascota dibujar. `Remotes.Equip` con `""` en la sección de mascotas la quita.
- Productos de Robux con `item`: al comprarlos se dan y se ponen, como ahora.

## Comprobación

- Las comprobaciones del catálogo de arriba.
- En Play en Studio: cada mascota se construye sin errores y se ve bien de cerca; las animaciones son tranquilas;
  la mascota sigue al andar, al sentarse y en las atracciones; la tienda en ordenador y en el simulador de móvil;
  y el coste de dibujar unas 50 mascotas a la vez.
- Para ver un objeto sin comprarlo: cambiar el perfil local o el atributo `Pet` en el cliente (en las pruebas no se
  compra nada de la tienda).

## Lo que decide el constructor

Formas, colores y número de piezas de cada mascota; los tiempos de las animaciones (siempre tranquilas); los
precios exactos dentro de cada rango; el dibujo exacto de los sellos nuevos; cómo se reparte el trabajo en el
código.

## Decidido por el dueño (11/12/2026)

- Los 5 legendarios nuevos: Bolita Real, incluida en el VIP; Supernova (R$25), Corona Real (R$35), Ballena Celeste
  (R$49) y León Dorado (R$49), con Robux. Se crean esos 4 productos en Roblox (no se pueden borrar).
- Además, una vista previa para ver cada objeto antes de comprarlo (abajo).

## Vista previa (pedida por el dueño)

- Al tocar la imagen de un objeto de MARCADORES, CARTONES o MASCOTAS se abre la vista previa dentro de la tienda,
  encima de la lista. La imagen de cada tarjeta lleva un aviso pequeño «VER».
- A la izquierda, en grande y animado como en el juego:
  - Marcador: un cartón de 5×5 con el aspecto que llevas puesto y varias casillas selladas; cada pocos segundos
    se sella otra con la animación de la partida.
  - Cartón: un cartón de 5×5 con ese aspecto y todos sus efectos, con algunas casillas marcadas con tu marcador.
  - Mascota: tu personaje con la mascota al lado, con todas sus animaciones; gira despacio y se puede girar
    arrastrando. Sin personaje (todavía en el menú), solo la mascota.
- A la derecha: el rango, el nombre, una frase de cómo es y qué hace, y el mismo botón que la tarjeta (precio,
  USAR, EN USO, QUITAR, SOLO VIP o R$).
- Se cierra con × o tocando fuera; las flechas pasan al objeto anterior o siguiente de la misma sección
  (decisión del constructor: así se miran todos sin abrir y cerrar).

# Bingo Master

Juego de bingo para Roblox, en español, con traducción al inglés y al portugués. Los jugadores aparecen en una
plaza grande con mesas de bingo, atracciones y una tienda. Jugar es gratis, con 1 a 6 cartones.

Página del juego: https://www.roblox.com/games/109024114778782

## Reglas que el código respeta

- Sin apuestas ni compras al azar. Los Robux nunca compran monedas ni gemas: solo adornos (marcadores, cartones,
  mascotas, títulos) y comodidades (pase VIP, lupas, cargas de x2).
- Sin automarcado y sin desmarcar: cada jugador marca sus números. La lupa solo resalta.
- 4 modos: Americano (75 bolas), Británico (90, sin repetir), Lotería (36 cartas con dibujo) y Bingo 80
  (4×4 por colores). Cada partida tiene 3 etapas: una línea, una figura (dos líneas en el
  Británico) y cartón lleno.
- Una bola cada 7 segundos y 30 segundos entre partidas.

## Estructura

Rojo sincroniza estas carpetas con Studio (el mapa está en `default.project.json`):

| Carpeta | En Studio | Qué hay |
|---|---|---|
| `src/shared` | ReplicatedStorage.Shared | Reglas del bingo (`Bingo.luau`), catálogo y precios de la tienda (`Catalog.luau`), viajes de la plaza (`Rides.luau`) |
| `src/server` | ServerScriptService.Server | Partidas y lobbies, economía y compras, perfiles guardados, construcción de la plaza (`World.luau`), atracciones, ranking y analítica |
| `src/client` | StarterPlayer.StarterPlayerScripts.Client | Interfaz y efectos: cartones, tienda, niveles, misiones, cantor, mascotas, títulos |
| `src/first` | ReplicatedFirst | Pantalla de carga y logo |

Los RemoteEvents y RemoteFunctions están en ReplicatedStorage.Remotes, declarados en `default.project.json`.

El mapa no está guardado en el lugar: `World.luau` construye la plaza al arrancar el servidor. En Studio el lugar
solo tiene el terreno base.

Otras carpetas:

- `assets/`: dibujos del juego (`dibujos.py`), miniaturas de la página (`miniaturas.py`) y los PNG que generan.
- `project/`: prototipos HTML del diseño original. Solo de referencia; no se usan en el juego.
- `docs/superpowers/`: diseño y plan de cada tanda de cambios.

## Cómo trabajar

Hace falta Roblox Studio con el plugin de Rojo, y Rojo 7.7.

1. Ejecuta `rojo serve` en la carpeta del repositorio. En Linux con Vinegar, `./dev.sh` hace lo mismo y además
   arranca el puente MCP para Studio.
2. Abre el lugar del juego en Studio y pulsa **Connect** en el plugin de Rojo. Desde ahí, cada cambio en `src/`
   llega solo a Studio.
3. Pulsa **Play** para probar. Al arrancar corren autocomprobaciones (`RulesCheck.server.luau` y comprobaciones
   dentro de los módulos); si alguna falla, sale en rojo en la ventana Output.
4. Para publicar: **Archivo → Publicar en Roblox**.

En Studio los perfiles se guardan en un almacén aparte (`Perfiles_studio`), así las pruebas no tocan los datos de
los jugadores (`Perfiles_v1`).

## Dibujos

`python3 assets/dibujos.py` dibuja los iconos, sellos e insignias como SVG y los pasa a PNG de 256×256 en
`assets/iconos/`. Necesita `resvg`. Para subirlos a Roblox desde Studio con Vinegar, cópialos antes a
`~/Imágenes/bingo-master`, porque Studio solo ve esa carpeta y `~/Documentos`.

## Ramas

Se trabaja en `desarrollo`.

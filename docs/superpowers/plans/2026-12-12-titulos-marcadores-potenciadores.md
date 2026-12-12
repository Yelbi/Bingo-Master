# Títulos, marcadores rehechos y potenciadores nuevos — plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** premio especial cada 5 niveles; títulos en la tienda (comprados y ganados) que se ven sobre la cabeza, en la
pausa de ganadores y en el ranking; los 21 marcadores de raro a legendario redibujados; la pista en lugar del comodín,
Monedas x2 en cargas (Robux o gemas), bonus de amigo e inventario de potenciadores.

**Architecture:** `Catalog` sigue siendo la única fuente (niveles, títulos como `kind = "title"`, potenciadores). El
servidor (`Economy`, `Lobbies`, `Profiles`, `Ranking`) decide y guarda; el cliente enseña: `Looks.title` dibuja un
título según su rango y lo usan la tienda, `Titles.client` (sobre las cabezas), `Winners`, `Ranking`, `Levels` y
`Missions`. Los sellos se dibujan en `assets/dibujos.py`, se suben por Open Cloud y sus ids van a `Catalog`. Los
potenciadores tienen una ventana propia (`Boosts.client`) que abre el botón de la partida.

**Tech Stack:** Luau, Rojo, Studio MCP (execute_luau, Play, screen_capture), Open Cloud (imágenes y productos),
Python + resvg (assets/dibujos.py).

**Spec:** `docs/superpowers/specs/2026-12-12-titulos-marcadores-potenciadores-design.md`

## Global Constraints

- Textos en español, sin emojis; nada de neón ni brillo fuerte; animaciones tranquilas; MENOS EFECTOS quita destellos.
- Sin pago aleatorio; Robux nunca compra monedas ni gemas; lo ganado (nivel, misiones, eventos) no se vende.
- Mínimo 3 comprables por rango en cada sección; moneda por rango: normal/raro/épico monedas, mítico gemas, legendario Robux o VIP.
- Sin automarcado ni desmarcar: la pista solo resalta.
- Pruebas sin comprar; perfil de Studio copiado antes (clave `u11041892288_copia_titulos` + JSON local) y restaurado tras cada Play.
- Imágenes subidas desde `~/Imágenes/bingo-master` (ruta `Z:`). No guardar ni publicar el sitio. Commit solo si el dueño lo pide.
- Ediciones con anclas que existen una sola vez (nunca `replace('', …)`); nada de `require` de módulos del servidor desde execute_luau.

## Review Focus

- Perfil con comodines (`wild = 2`): al entrar tiene 2 pistas y ya no `wild`; perfil nuevo empieza con 0 de todo (Task 6).
- Pista usada a mitad de partida, salir y volver al mismo lobby: sigue activa; en otro lobby o en la partida siguiente, no (Task 6/7).
- Quitar el título y volver a ponerlo; título del VIP sin VIP no se puede poner; el atributo `Title` cambia para todos (Task 2).
- Jugador de nivel 30 que ya pasó el 10 y el 25: al entrar recibe sus dos títulos de nivel una vez, con aviso (Task 2).
- Móvil (750×381): la barra de 6 pestañas de la tienda, la ventana POTENCIADORES y los títulos sobre la cabeza caben (Task 3/7/8).

---

### Task 1: Catálogo — niveles cada 5 y títulos

**Files:** Modify `src/shared/Catalog.luau`.

**Interfaces — Produces:**
- `Catalog.LEVEL_EVERY = 5`, `Catalog.LEVEL_TOP = 60`; los 12 objetos de nivel en 5…60 (medalla 5, feria 10, panda 15, trofeo 20, fiesta 25, pingüino 30, cometa 35, fuegos 40, zorro 45, bola maestra 50, cosmos 55, grifo 60).
- `Catalog.KIND_NAME.title = "Título"`.
- Títulos en `Catalog.ITEMS` (`kind = "title"`, sin `color`): ids `title_fan`, `title_luck`, `title_hunter`, `title_hawk`, `title_quick`, `title_pure`, `title_star`, `title_clover`, `title_streak`, `title_soul`, `title_cosmic`, `title_dragon`, `title_legend` (robux), `title_majesty` (robux), `title_vip` (vip), `title_lv10`, `title_lv25`, `title_lv50`, `title_lv75`, `title_lv100`, `title_m10`, `title_m50`, `title_m150`, `title_xmas` (`event = "xmas"`), `title_golden`. Nombres y precios: los del spec.
- Ganados: `earn = "level" | "missions" | "golden"` y `goal = número`.
- `Catalog.titleByLevel: { [number]: Item }` (los de `earn = "level"`).
- `Catalog.earnText(item): string` → «Se gana en el nivel 10» / «Cumple 10 misiones» / «Encuentra todas las bolas doradas de una semana» / «Juega 10 partidas en Navidad».
- `Catalog.PRODUCTS.title_legend` y `title_majesty` (R$25, `id = 0` hasta Task 4).

- [ ] **Step 1: comprobaciones nuevas:** rango de nivel `2 + (level − LEVEL_EVERY) // (3 · LEVEL_EVERY)`; `levelReward(10).item.id == "card_fair"`; `levelReward(52)` 3 gemas sin objeto; `levelReward(65).gems == 28`; la sección `title` entra en «mínimo 3 por rango» y en precios sin cruzarse; un `earn` tiene tipo válido y `goal > 0` y no tiene precio; `titleByLevel[10].id == "title_lv10"`.
- [ ] **Step 2:** Edit, loadstring de Catalog. Expected: RED («Catálogo: …»).
- [ ] **Step 3:** cambiar constantes, niveles de los 12 objetos, añadir títulos, `titleByLevel`, `earnText`, productos.
- [ ] **Step 4:** Edit, loadstring. Expected: GREEN; 97 objetos.

### Task 2: Servidor — títulos

**Files:** Modify `src/server/Economy.luau`, `src/server/Profiles.luau`, `src/server/Ranking.server.luau`, `src/server/Attractions.server.luau`.

**Interfaces — Consumes:** Task 1. **Produces:**
- Perfil: `stats.missions` (misiones reclamadas, de siempre) y `stats.golden` (semanas con todas las bolas doradas); `equipped.title` (id o nil).
- `Economy.equip(player, id, kind?)`: `id == ""` quita lo de `kind` («pet» por defecto, o «title»). Remote `Equip(id, kind?)`.
- `Economy.earnTitles(player): { Item }` da los títulos ganados que falten (nivel, misiones, bolas doradas) y avisa de los de misiones y bolas.
- Atributo del jugador `Title` (id o nil), en `Profiles.publish`.
- `Profiles.titleOf(userId: number): string?` (en este servidor, el suyo; si no, leído del almacén con caché de 5 min).
- Ranking: cada entrada lleva `title`.

- [ ] **Step 1: autocomprobación en Studio** (Economy, al cargar): con un perfil falso de nivel 30, 12 misiones y 1 semana de oro, `earn(d)` da `title_lv10`, `title_lv25`, `title_m10`, `title_golden` y nada más; repetido no da nada.
- [ ] **Step 2:** Edit, loadstring de Economy con stubs. Expected: RED (no existe `earn`).
- [ ] **Step 3:** implementar; `claimMission` suma `stats.missions`; bolas doradas suma `stats.golden`; `onLoaded` y `reward` llaman a `earnTitles`; el regalo de Navidad nombra el título.
- [ ] **Step 4:** Edit, loadstring. Expected: GREEN. Play: comprar no (perfil de prueba con monedas), poner y quitar un título dado por Studio; atributo `Title` cambia.

### Task 3: Cliente — títulos

**Files:** Modify `src/client/Looks.luau`, `src/client/Shop.client.luau`, `src/client/Winners.client.luau`, `src/client/Ranking.client.luau`, `src/client/Levels.client.luau`, `src/client/Missions.client.luau`, `src/client/TopBar.client.luau`. Create `src/client/Titles.client.luau`.

**Interfaces — Consumes:** Task 1, Task 2 (`Title`, `Equip(id, kind)`, `entry.title`). **Produces:** `Looks.title(item, parent, height): Frame` (placa con el aspecto del rango; anima según rango; MENOS EFECTOS quita destellos); `Looks.check` comprueba también los títulos (épico efectos; mítico y legendario efectos y movimiento).

- [ ] **Step 1:** `Looks.check` con títulos. Edit loadstring de Looks. Expected: RED.
- [ ] **Step 2:** `Looks.title` y su tabla por rango. Expected: GREEN, check 0.
- [ ] **Step 3:** tienda: pestaña TÍTULOS, tarjetas, vista previa (cara, nombre y título), QUITAR; Titles.client (BillboardGui bajo el nombre); Winners, Ranking, NIVELES (filas de título, orden por nivel), MISIONES (fila de progreso), aviso de nivel.
- [ ] **Step 4:** Play escritorio y móvil: capturas de la pestaña, la vista previa, la cabeza, el ranking; barrido de textos cortados = 0.

### Task 4: Productos de Robux de los títulos

**Files:** Modify `assets/dibujos.py`, `src/shared/Catalog.luau`.

- [ ] **Step 1:** dibujar `producto-titulo-leyenda.png` y `producto-titulo-majestad.png` (512).
- [ ] **Step 2:** crear los 2 productos (Open Cloud, R$25, con descripción) y su icono. Expected: ids nuevos; GET devuelve precio 25 e icono.
- [ ] **Step 3:** poner los ids en `Catalog.PRODUCTS`; Edit loadstring GREEN.

### Task 5: Marcadores de raro a legendario

**Files:** Modify `assets/dibujos.py`, `src/shared/Catalog.luau`, `src/client/Looks.luau`.

- [ ] **Step 1:** hoja de muestra de los 22 dibujos (21 sellos + rayos de la Supernova) sobre casilla clara con «27» a 100 y 48 px.
- [ ] **Step 2:** redibujar en `dibujos.py` (forma de siempre, bisel, volumen, hueco para el número) e iterar con la hoja hasta que cada uno se lea a 48 px.
- [ ] **Step 3:** subir los 22 PNG; ids nuevos en `Catalog`; `mark` (color del número) donde el centro lo pida; posiciones de destellos en `Looks` si cambió el dibujo.
- [ ] **Step 4:** Edit loadstring de Catalog y Looks (check 0). Play: pestaña MARCADORES, vista previa de cada rango y un cartón en partida, escritorio y móvil.

### Task 6: Potenciadores — servidor

**Files:** Modify `src/shared/Catalog.luau`, `src/server/Economy.luau`, `src/server/Profiles.luau`, `src/server/Lobbies.server.luau`, `default.project.json`.

**Interfaces — Produces:**
- `Catalog.X2_SECONDS = 900`, `Catalog.X2_GEMS = 25`, `Catalog.X2_CHARGES = 2`, `Catalog.HINTS = 3`, `Catalog.FRIEND_BONUS = 0.1`; `PRODUCTS.hint3` (id 3742215387, «3 pistas») en lugar de `wild3`.
- Perfil: `hint` (pistas), `x2` (cargas sin usar), `boost` (segundos activos); `wild` pasa a `hint` al cargar.
- Remotes: `UseHint` (RemoteFunction, sin argumentos → ok, mensaje) en lugar de `UseWild`; `Boost` (RemoteFunction, `"activate"` | `"buy"` → ok, mensaje).
- Atributos del jugador: `Hint` = id de la partida con pista; `Friends` = amigos de Roblox en el servidor.
- `Economy.reward`: × (1 + VIP + amigo) y luego × 2 con `boost`.

- [ ] **Step 1: autocomprobación** (Economy, Studio): `mult(vip, friends, boost)` da 1, 1.1, 1.25, 1.35, 2.7 en sus casos; migración de `wild = 2` → `hint = 2` sin `wild`.
- [ ] **Step 2:** Edit loadstring. Expected: RED.
- [ ] **Step 3:** implementar; Lobbies sin comodín (reclamar, `countNear`); `g.hints`; quitar `Hint` al acabar.
- [ ] **Step 4:** Edit GREEN; PATCH del producto 3742215387 (nombre «3 pistas», descripción, icono nuevo) y descripción de 3742215325.

### Task 7: Potenciadores — cliente

**Files:** Modify `src/client/Hud.client.luau`, `src/client/Shop.client.luau`, `src/client/TopBar.client.luau`, `src/client/Ui.luau` (si hace falta un icono), `assets/dibujos.py`. Create `src/client/Boosts.client.luau`.

- [ ] **Step 1:** dibujos `potenciador-pista`, `potenciador-x2`, `potenciador-amigos` (256) y subida.
- [ ] **Step 2:** ventana POTENCIADORES (pistas USAR, x2 ACTIVAR y tiempo, amigo e INVITAR, CONSEGUIR MÁS); botón de la partida; «x2» de la barra abre la ventana.
- [ ] **Step 3:** resaltado de la pista en la casilla del último número (aro tranquilo; MENOS EFECTOS lo deja quieto).
- [ ] **Step 4:** tienda POTENCIADORES con tarjetas nuevas y acceso al inventario.
- [ ] **Step 5:** Play: usar una pista dada por Studio, ver el resaltado bola a bola; activar una carga; capturas escritorio y móvil; barrido de textos.

### Task 8: Comprobación final

- [ ] Compilar los scripts en Edit y comprobaciones (Catalog, Looks, PetLooks, Economy) a 0.
- [ ] Play escritorio + iPhone 17 Pro: tienda (6 pestañas), POTENCIADORES, NIVELES, MISIONES, RANKING, pausa de ganadores; consola sin errores nuestros.
- [ ] Restaurar el perfil de Studio y borrar la copia; quitar lo de prueba del Workspace.
- [ ] Memoria (reglas, página del juego con productos e iconos nuevos) e informe en español con decisiones y pendientes.

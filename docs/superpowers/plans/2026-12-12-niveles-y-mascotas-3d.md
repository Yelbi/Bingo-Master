# Premios por nivel, mascotas 3D y rangos nuevos — plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** monedas y gemas en cada nivel, un objeto exclusivo cada 4 niveles (12, del 4 al 48), las 15 mascotas rehechas con modelos 3D generados, y los rangos con su significado nuevo.

**Architecture:** `Catalog` es la única fuente de los premios (`levelReward`) que usan servidor y cliente. El servidor
los da al subir y pone al día los perfiles viejos al entrar. El cliente avisa (TopBar), enseña el camino (ventana
NIVELES) y los objetos de nivel salen en la tienda. Las mascotas pasan de recetas de bolas a mallas generadas: un
módulo de datos (`PetMeshes`) con ids de malla y textura, y `PetLooks` las monta con Part + SpecialMesh y anima sus
piezas según el rango.

**Tech Stack:** Luau, Rojo, Studio MCP (generate_mesh, execute_luau, Play), Open Cloud para imágenes, Python
(assets/dibujos.py) para los dibujos.

**Spec:** `docs/superpowers/specs/2026-12-12-niveles-y-mascotas-3d-design.md`

## Global Constraints

- Textos en español, sin emojis; nada de neón; animaciones tranquilas; MENOS EFECTOS quita partículas y estelas.
- Nada de pago aleatorio; Robux nunca compra monedas ni gemas; los objetos de nivel no se venden.
- Rangos: normal y raro sin efectos ni animación; épico con efectos y sin animación; mítico y legendario con las dos.
- Por nivel: 25 × nivel monedas y 3 gemas. Objetos en los niveles 4..48 cada 4; desde el 52, cada 4, 25 gemas extra.
- Pruebas sin comprar; el perfil de Studio se guarda antes y se restaura después.
- Imágenes subidas desde `~/Imágenes/bingo-master` (ruta `Z:`). No guardar ni publicar el sitio.
- Al final, commit en `desarrollo` y push (lo pidió el dueño).

## Review Focus

- Perfil viejo (sin `levelReward`) en nivel 13: recibe Medalla, Feria y Panda una vez, sin monedas de golpe; al volver a entrar no recibe nada más (Task 2).
- Una subida de varios niveles de golpe: cada nivel paga lo suyo y el aviso lo suma (Task 2, Task 3).
- Un objeto de nivel no se puede comprar (el servidor lo rechaza) y en la tienda dice NIVEL N; si es tuyo, USAR (Task 3).
- Malla que aún no ha cargado o id que falla: la mascota sale sin error; MENOS EFECTOS apaga sus efectos; 50 mascotas siguen siendo baratas (Task 5).
- Móvil: la ventana NIVELES cabe y sus textos caben (Task 7).

---

### Task 1: Catálogo — premios por nivel, 12 objetos de nivel y rangos nuevos

**Files:** Modify `src/shared/Catalog.luau`.

**Interfaces — Produces:**
- `Catalog.LEVEL_EVERY = 4`, `Catalog.LEVEL_TOP = 48`, `Catalog.LEVEL_GEMS = 3`, `Catalog.LEVEL_EXTRA_GEMS = 25`; se quita `Catalog.LEVEL_COINS`.
- `Catalog.levelCoins(level: number): number` → `25 * level`.
- `Catalog.itemByLevel: { [number]: Item }`.
- `Catalog.levelReward(level: number): { coins: number, gems: number, item: Item? }` (gemas = 3, más 25 si `level > 48` y múltiplo de 4).
- Objetos con `level = N` (sin precio). Ids: `dauber_medal` 4, `card_fair` 8, `pet_panda` 12, `dauber_trophy` 16, `card_party` 20, `pet_penguin` 24, `dauber_comet` 28, `card_fireworks` 32, `pet_fox` 36, `dauber_master` 40, `card_cosmos` 44, `pet_griffin` 48.
- `anim` de marcadores: `bubble` (Burbuja), `glint` (Diamante), `shine` (Arcoíris), `frost` (Copo), `crown` (Corona), `galaxy` (Galaxia), `trophy`, `comet`, `master`; siguen `aurora`, `flame`, `crystal`, `supernova`. `fx` de cartones nuevos: `party`, `fireworks`, `cosmos`.
- Pistas de rango: «El diseño básico», «Mejor diseño», «Con efectos especiales», «Con efectos y animación», «Lo mejor de todo».

- [ ] **Step 1: comprobaciones nuevas (al cargar):** 12 objetos de nivel en 4..48; el tipo sigue marcador, cartón, mascota; el rango es `2 + (level − 4) // 12`; `levelReward(2)` = 50 monedas, 3 gemas, sin objeto; `levelReward(8).item.id == "card_fair"`; `levelReward(52).gems == 28`; un objeto de nivel cuenta como forma válida de conseguir cualquier rango y no entra en el «mínimo 3 por rango» de la tienda.
- [ ] **Step 2:** Edit loadstring de Catalog. Expected: RED con «Catálogo: …» (faltan los objetos de nivel).
- [ ] **Step 3:** añadir constantes, funciones, los 12 objetos (imágenes provisionales de sellos y esquinas que ya existen; Task 4 las cambia), `anim` nuevos y pistas.
- [ ] **Step 4:** Edit loadstring + setfenv de Catalog. Expected: GREEN, 72 objetos.

### Task 2: Servidor — pagar cada nivel y poner al día los perfiles

**Files:** Modify `src/server/Economy.luau`.

**Interfaces — Consumes:** `Catalog.levelReward`, `Catalog.LEVEL_EVERY`. **Produces:** campo de perfil `levelReward: number?` (último nivel ya pagado; no va en la plantilla: nil = perfil de antes).

- [ ] **Step 1 (prueba, RED):** con el perfil de Studio guardado aparte, ponerlo en nivel 13 sin `levelReward` y con xp a 5 de subir; Play. Expected antes del cambio: no tiene `dauber_medal`.
- [ ] **Step 2:** `grantLevel(d, level, currency)`: monedas y gemas si `currency`, el objeto (owned) y las gemas extra; `d.levelReward = level`. En `Economy.reward`, cada subida llama a `grantLevel(d, L, true)` (sin el bono VIP) y lo apunta en Analytics («SubirNivel»). En `onLoaded`: nil → objetos y extras de los hitos ≤ nivel sin moneda; menor que el nivel → todo lo que falte. Aviso con `notify` si dio algo al entrar.
- [ ] **Step 3 (GREEN):** Play: tiene Medalla, Feria y Panda; monedas iguales; `levelReward = 13`. Jugar una partida con el bot hasta subir al 14: +350 monedas y +3 gemas. Reentrar: nada más. Restaurar el perfil.

### Task 3: Cliente — aviso, ventana NIVELES y objetos de nivel en la tienda

**Files:** Modify `src/client/TopBar.client.luau`, `src/client/Shop.client.luau`; Create `src/client/Levels.client.luau`.

**Interfaces — Consumes:** `Catalog.levelReward`, `Catalog.itemByLevel`, `Looks`, `PetLooks`. **Produces:** atributos de `PlayerGui.Shop`: `Tab` (ya existe) y `Preview` (id de objeto: abre su vista previa).

- [ ] **Step 1:** TopBar: al subir, un aviso «¡Nivel N! +X monedas · +Y gemas» (sumando si subió varios) y, si toca, otro «¡Premio de nivel: Marcador Medalla! Ya está en la tienda.». Botón transparente sobre la píldora del nivel que abre NIVELES.
- [ ] **Step 2:** Levels.client: ventana «NIVELES»: tu nivel, barra y «x / y XP», «Próximo premio: … en el nivel N», y 12 filas (nivel, dibujo pequeño, rango, tipo, nombre, estado CONSEGUIDO / SIGUIENTE / NIVEL N) y una última «Desde el nivel 52: +25 gemas cada 4 niveles». Tocar una fila abre la tienda con `Tab` y `Preview`.
- [ ] **Step 3:** Shop: objetos de nivel siempre visibles; botón «NIVEL N» apagado si no es tuyo; «Se gana en el nivel N» bajo el nombre; nota de la vista previa «Se gana al llegar al nivel N.»; `Preview` al abrir.
- [ ] **Step 4:** Play con el perfil de nivel 13: clic real en la píldora → NIVELES con 3 CONSEGUIDO y SIGUIENTE en el 16; clic en la fila del Trofeo → tienda en su vista previa; consola limpia.

### Task 4: Dibujos y efectos de marcadores y cartones

**Files:** Modify `assets/dibujos.py`, `src/client/Looks.luau`, `src/shared/Catalog.luau` (ids).

**Interfaces — Produces:** sellos `sello-medalla`, `sello-trofeo`, `sello-cometa`, `sello-bola-maestra`; esquinas `esquina-noria`, `esquina-serpentinas`, `esquina-planeta`. En Looks, cada `STAMP[anim]` y `CARD[fx]` declara `moves` y `effects`.

- [ ] **Step 1 (RED):** comprobación en Looks: marcadores y cartones normales y raros sin `anim`/`fx` que se muevan o brillen (salvo el decorado quieto de Medianoche); épicos con `effects` y sin `moves`; míticos y legendarios con los dos. Expected: falla con Burbuja (`sway` se mueve), Corona y Galaxia.
- [ ] **Step 2:** dibujar los 7 dibujos, `python3 assets/dibujos.py`, copiarlos a `~/Imágenes/bingo-master`, subirlos (Open Cloud, Image) y poner los ids en Catalog.
- [ ] **Step 3:** STAMP: `glint` y `shine` sin latido; nuevos `bubble`, `frost`, `crown` (se mece y titila), `galaxy` (gira y titilan estrellas), `trophy` (brillo que cruza y destellos), `comet` (va y viene con chispas que lo siguen), `master` (rayos que giran, late y chispas que dan vueltas); fuera `spin`, `sway`, `twinkle`. CARD: `diamond` con borde helado que gira; nuevos `party` (destellos y brillo), `fireworks` (cohetes que suben y estallan), `cosmos` (galaxia que gira, estrellas fugaces, borde que gira).
- [ ] **Step 4 (GREEN):** Edit loadstring; Play: Looks.check vacío y la comprobación de rangos pasa; capturas de los marcadores y cartones tocados.

### Task 5: Mascotas con modelos 3D generados

**Files:** Create `src/client/PetMeshes.luau`; Modify `src/client/PetLooks.luau`; Modify `src/shared/Catalog.luau` (frases).

**Interfaces — Produces:** `PetMeshes[id] = { parts = { { name: string, mesh: string, tex: string, meshSize: Vector3, size: Vector3, cf: CFrame } } }` (centrado y escalado, de frente hacia −Z). `PetLooks.build/pose/due/effects` no cambian de firma.

- [ ] **Step 1 (RED):** comprobación en PetLooks: cada mascota hecha de mallas (`PetMeshes`); normales y raras sin efectos ni grupos animados; épicas con efectos y sin grupos animados; míticas con efectos y un grupo animado; legendarias con partículas, estela y un grupo animado. Expected: falla con las recetas de bolas.
- [ ] **Step 2:** generar las 19 mascotas (async, en tandas) con el estilo común «cute chibi … pet, stylized toy figure, smooth rounded shapes, soft colors, big friendly eyes»; sin piezas las normales, raras y épicas; en piezas las míticas y legendarias (alas, cola, aletas, capa, corona); y una bolita de bingo suelta para la Bolita Real. Revisar cada una de frente; repetir las que salgan mal.
- [ ] **Step 3:** extraer con execute_luau a `PetMeshes.luau` (centrar, escalar a 2.3 studs, girar si mira hacia otro lado) y borrar los modelos del mapa.
- [ ] **Step 4:** PetLooks: `Recipe:mesh(part)`; recetas nuevas por rango (grupos con eje en el borde de cada pieza: alas aletean, colas se mecen, aletas reman, capa ondea, corona sube y baja, bolitas dan vueltas) y efectos (épicas: partículas suaves; míticas: partículas; legendarias: partículas y estela).
- [ ] **Step 5 (GREEN):** Edit: comprobación de PetLooks; capturas de las 19; Play: sigue, tienda y vista previa; MENOS EFECTOS; 50 mascotas < 3 ms.

### Task 6: Iconos de compra de la Ballena y el León

**Files:** `assets/renders/mascota-ballena.png`, `assets/renders/mascota-leon.png`, `assets/iconos/producto-ballena.png`, `assets/iconos/producto-leon.png`.

- [ ] **Step 1:** captura en verde, quitar el verde, `producto_mascota`, PATCH de los productos 3743631344 y 3743631352. Expected: 204 y el GET con el icono nuevo.

### Task 7: Pruebas finales, memoria y commit

- [ ] **Step 1:** Edit loadstring de todo lo cambiado; Play en ordenador y en el simulador de iPhone (NIVELES y tienda sin textos cortados); consola limpia.
- [ ] **Step 2:** memoria (reglas, página del juego, trucos), revisión final, commit y push a `origin desarrollo`.

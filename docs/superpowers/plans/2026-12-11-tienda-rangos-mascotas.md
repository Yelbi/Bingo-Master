# Tienda con rangos, mascotas y vista previa: plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** cada objeto de MARCADORES, CARTONES y MASCOTAS (sección nueva, 3D) lleva uno de 5 rangos, con al menos 3 por
rango y sección, animaciones según el rango y una vista previa antes de comprar.

**Architecture:** el catálogo compartido (`Catalog.luau`) da rango, precio y efecto de cada objeto y se comprueba solo
al cargar. Los efectos de sellos y cartones viven en `Looks.luau` (un bucle de animación para todos). Las mascotas son
recetas de piezas en un módulo de cliente (`PetLooks.luau`); cada cliente dibuja y mueve las de todos
(`Pets.client.luau`) a partir del atributo `Pet` que pone el servidor.

**Tech Stack:** Luau con Rojo; Roblox Studio por MCP para compilar y probar; `assets/dibujos.py` (SVG + resvg) para los
dibujos; Open Cloud para subir imágenes y crear los productos.

**Spec:** `docs/superpowers/specs/2026-12-11-tienda-rangos-mascotas-design.md`

## Global Constraints

- Rangos y precios: normal 150–500 monedas; raro 700–1.500; épico 3.000–6.000; mítico 60–150 gemas; legendario Robux o VIP.
- Legendarios nuevos: Bolita Real (VIP), Supernova R$25, Corona Real R$35, Ballena Celeste R$49, León Dorado R$49.
- Nada de pago aleatorio; las mascotas no dan ventajas; sin emojis en la interfaz; nada de neón ni brillos fuertes.
- Animaciones tranquilas, detrás de las casillas; MENOS EFECTOS (`settings.calm`) quita chispas, partículas y estelas.
- No se borra ningún `id` de objeto existente. NUEVO solo en lo que entra con esta versión.
- Imágenes: se dibujan con `assets/dibujos.py`, se copian a `~/Imágenes/bingo-master` y se suben con la ruta `Z:/home/yelbi/Imágenes/bingo-master/<archivo>.png`.
- En las pruebas no se compra nada de la tienda: se cambia el perfil local o el atributo `Pet` en el cliente.

## Review Focus

- Un perfil guardado con una mascota o un objeto que ya no existe: el cliente lo ignora, sin errores (Task 6, Task 7).
- La mascota de alguien que se teletransporta (viaje rápido, atracciones, cambio de lobby) aparece a su lado sin cruzar el mapa (Task 6).
- La tienda se vuelve a pintar con cada cambio del perfil: la vista previa abierta sigue abierta y su botón se pone al día (Task 8).
- Móvil (Ui.compact, 496 px de alto): caben las 5 pestañas, las tarjetas y la vista previa sin textos cortados (Task 9).
- Muchas mascotas a la vez: las lejanas se esconden y el tiempo por fotograma se mide con 50 (Task 6, Task 9).

---

### Task 1: Catálogo con rangos, objetos nuevos y mascotas

**Files:**
- Modify: `src/shared/Catalog.luau` (ITEMS, PASSES.vip.text, PRODUCTS, comprobaciones nuevas)

**Interfaces:**
- Produces:
  - `Catalog.RARITIES: { { key, name, color, hint } }` en orden normal, raro, epico, mitico, legendario; `Catalog.rarity[key] = { index, name, color, hint }`.
  - Campos de objeto: `rarity` (todos los de dauber, card y pet), `desc` (frase de la vista previa), `new` solo en los nuevos.
  - Marcadores: `anim` ∈ {nil, "spin", "sway", "glint", "shine", "twinkle", "aurora", "flame", "crystal", "supernova"}; Supernova lleva además `rays` (id del dibujo de los rayos).
  - Cartones: `fx` ∈ {nil, "stars", "gem", "gold", "xmas", "aurora", "sakura", "sea", "vip", "diamond", "royal"}, `corner` (imagen de la esquina), `gem` (color de la gema).
  - Mascotas: `kind = "pet"`, `color` (color de la tarjeta). Ids: pet_chick, pet_mouse, pet_fish, pet_kitten, pet_puppy, pet_bunny, pet_owl, pet_bee, pet_octopus, pet_dragon, pet_unicorn, pet_phoenix, pet_ball, pet_whale, pet_lion.
  - Nuevos: dauber_aurora, dauber_phoenix, dauber_crystal, dauber_supernova; card_aurora, card_sakura, card_sea, card_royal.
  - `Catalog.PRODUCTS`: dauber_supernova (25), card_royal (35), pet_whale (49), pet_lion (49), con `item` y `id = 0` hasta Task 4.

- [ ] **Step 1: comprobaciones al cargar** (asserts al final del módulo): todo objeto de dauber/card/pet tiene `rarity` válido; ≥ 3 por rango y sección sin contar `event`; normal/raro/épico con `coins` (o `free` en normal), mítico con `gems`, legendario con `vip` o `robux`; los `robux` apuntan a un producto cuyo `item` es ese objeto; en cada sección, el normal más caro < el raro más barato < el épico más barato.
- [ ] **Step 2: precios, rangos y objetos nuevos** según las tablas del diseño.
- [ ] **Step 3: compilar en Edit** (`loadstring` + `require` del módulo en Edit): sin error de assert.

### Task 2: Servidor: mascota puesta, quitarla y atributo `Pet`

**Files:**
- Modify: `src/server/Profiles.luau` (publish), `src/server/Economy.luau` (equip)

**Interfaces:**
- Produces: atributo de jugador `Pet` = `equipped.pet` o nil; `Remotes.Equip:InvokeServer("")` quita la mascota y devuelve true.
- Comprar o recibir una mascota la pone (ya lo hace `equipped[item.kind] = id`).

- [ ] **Step 1:** en `publish`, `player:SetAttribute("Pet", s.data.equipped.pet)`.
- [ ] **Step 2:** `Economy.equip(player, "")` → `d.equipped.pet = nil`, ok.
- [ ] **Step 3: Play:** desde Client, `Remotes.Equip:InvokeServer("")` devuelve true y `Pet` queda nil.

### Task 3: Dibujos nuevos

**Files:**
- Modify: `assets/dibujos.py` (sellos aurora, fénix, cristal, supernova-núcleo, supernova-rayos; `destello` blanco; `cerezo` con acabado; iconos de producto de Supernova y Corona Real)
- Modify: `src/shared/Catalog.luau` (`stamp`, `rays`, `corner`), `src/client/Looks.luau` (`SPARKLE`)

- [ ] **Step 1:** dibujar, generar la hoja de muestra y mirarla (centro claro para el número en los sellos).
- [ ] **Step 2:** copiar a `~/Imágenes/bingo-master`, subir como Image y esperar `Approved`; poner los ids.

### Task 4: Productos de Roblox

- [ ] **Step 1:** `POST /developer-products/v2/universes/10782513718/developer-products` (multipart: name, description, isForSale, price) para los 4; ids en `Catalog.PRODUCTS`.
- [ ] **Step 2:** iconos con `PATCH …/developer-products/{id}` (`imageFile`); descripción del pase VIP con la Bolita Real (`PATCH /game-passes/v1/universes/10782513718/game-passes/2117070334`).

### Task 5: Animaciones de sellos y cartones

**Files:**
- Modify: `src/client/Looks.luau`

**Interfaces:**
- Consumes: campos de Task 1.
- Produces: `Looks.stamp(item, parent, visible?) -> ImageLabel` (igual que ahora); `Looks.theme(item) -> theme` (panel, cell, ink, blank, fx, corner, gem, rarity); `Looks.card(profile)` usa `Looks.theme`; `Looks.dressCard(frame, theme, accent, radius)` con los efectos; `Looks.SPARKLE`.

- [ ] **Step 1: autocomprobación en Studio:** cada `anim` de los marcadores y cada `fx` de los cartones tienen su efecto.
- [ ] **Step 2:** un solo bucle (30 Hz) para todo lo animado; salta lo invisible y lo destruido; con `calm` esconde las partículas.
- [ ] **Step 3:** los hijos de un sello giran con él (medido en Studio): el núcleo de la Supernova se contrarrota.
- [ ] **Step 4: Play:** cartón y marcador míticos puestos en el perfil local, partida, captura: efectos detrás de las casillas y números legibles.

### Task 6: Mascotas 3D

**Files:**
- Create: `src/client/PetLooks.luau` (recetas, `build`, `pose`, `effects`)
- Create: `src/client/Pets.client.luau` (seguir a cada jugador)

**Interfaces:**
- Produces: `PetLooks.build(id: string): Rig?` (nil si no hay receta); `Rig = { model: Model, parts: {BasePart}, ... }`; `PetLooks.pose(rig, cf: CFrame, t: number, world: WorldRoot)`; `PetLooks.effects(rig, on: boolean)` (estelas y partículas).
- Piezas ancladas, sin colisión ni consultas ni toques. Tamaño 1,5–2,5 studs.

- [ ] **Step 1: autocomprobación en Studio:** cada mascota del catálogo tiene receta, se construye sin error y tiene ≤ 80 piezas.
- [ ] **Step 2:** seguir: a la derecha y algo detrás, balanceo lento, suavizado; sentado, junto al asiento; a más de 25 studs del sitio, aparece de golpe; a más de 150 de la cámara, se esconde.
- [ ] **Step 3: Play:** `Pet` local = cada mascota, captura de cerca; andar, sentarse, viaje rápido; 50 mascotas y su coste por fotograma.

### Task 7: Tienda por rangos y sección MASCOTAS

**Files:**
- Modify: `src/client/Shop.client.luau`

- [ ] **Step 1:** pestaña MASCOTAS; secciones por rango (cabecera + cuadrícula) ordenadas por precio; etiqueta del rango, NUEVO a la derecha, borde del color del rango, brillo lento en épico o más; mascota en un ViewportFrame que gira despacio; QUITAR en la mascota puesta.
- [ ] **Step 2:** tarjeta VIP con sus legendarios; `render` vacía la lista al cerrar la tienda.
- [ ] **Step 3: Play:** cada pestaña, contar tarjetas por sección y captura.

### Task 8: Vista previa

**Files:**
- Modify: `src/client/Shop.client.luau`

- [ ] **Step 1:** tocar la imagen («VER») abre el panel: escenario animado a la izquierda (cartón 5×5 con el sello, el cartón con su aspecto, o tu personaje con la mascota en 3D, que se puede girar), datos y botón a la derecha, flechas y VOLVER.
- [ ] **Step 2:** con un cambio de perfil, solo se rehace el botón.
- [ ] **Step 3: Play:** abrir un objeto de cada sección, pasar con las flechas, capturas.

### Task 9: Pruebas finales y memoria

- [ ] **Step 1:** compilar todo en Edit; Play en ordenador y en el simulador de iPhone; consola sin errores.
- [ ] **Step 2:** actualizar la memoria (reglas, página del juego con los ids nuevos, trucos medidos).

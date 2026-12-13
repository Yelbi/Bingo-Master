-- Autocomprobación de las reglas del bingo. Solo corre en Studio al pulsar Play;
-- si algo falla sale en rojo en la ventana Output.

if not game:GetService("RunService"):IsStudio() then
	return
end

local Bingo = require(game:GetService("ReplicatedStorage").Shared.Bingo)

local NUMBERS = { americano = 24, britanico = 15, loteria = 16, bingo80 = 16 }

local function setOf(card: { number }, cells: { number }?): { [number]: boolean }
	local has = {}
	for i, n in card do
		if cells == nil or table.find(cells, i) then
			has[n] = true
		end
	end
	return has
end

for _, key in Bingo.ORDER do
	local mode = Bingo.MODES[key]
	assert(mode.key == key and #mode.stages == 3, key .. ": tres etapas")
	for _ = 1, 300 do
		local card = mode.generate()
		assert(#card == mode.rows * mode.cols, key .. ": tamaño de cartón")
		local seen, count = {}, 0
		for i, n in card do
			if n ~= 0 then
				assert(n >= 1 and n <= mode.balls, key .. ": número fuera de rango")
				assert(not seen[n], key .. ": número repetido")
				seen[n] = true
				count += 1
			end
		end
		assert(count == NUMBERS[key], key .. ": cantidad de números")
		if mode.balls == 75 then
			assert(card[13] == 0, key .. ": centro libre")
			for i, n in card do
				local col = (i - 1) % 5
				assert(n == 0 or (n - 1) // 15 == col, key .. ": número en su columna B-I-N-G-O")
			end
		elseif mode.balls == 80 then
			for i, n in card do
				assert((n - 1) // 20 == (i - 1) % 4, key .. ": número en la columna de su color")
			end
		elseif key == "britanico" then
			for r = 0, 2 do
				local inRow = 0
				for c = 1, 9 do
					if card[r * 9 + c] ~= 0 then
						inRow += 1
					end
				end
				assert(inRow == 5, "británico: 5 números por fila")
			end
			for c = 1, 9 do
				local prev = 0
				for r = 0, 2 do
					local n = card[r * 9 + c]
					if n ~= 0 then
						local col = if n == 90 then 9 else n // 10 + 1
						assert(col == c, "británico: número en su columna")
						assert(n > prev, "británico: columna ordenada")
						prev = n
					end
				end
				assert(prev > 0, "británico: ninguna columna vacía")
			end
		end
	end

	local card = mode.generate()
	local prevBiggest = 0 -- casillas de la figura más grande de la etapa anterior
	for s, st in mode.stages do
		local name = key .. " etapa " .. s
		assert(type(Bingo.callText(mode, s)) == "string", name .. ": texto del botón")
		-- Con todo marcado se completa; sin marcas, no (con cualquier figura sorteada).
		for f = 1, if st.pool then #st.pool else 1 do
			assert(Bingo.isComplete(mode, s, f, card, setOf(card)), name .. ": con todo")
			assert(not Bingo.isComplete(mode, s, f, card, {}), name .. ": vacío")
			assert(type(Bingo.stageName(mode, s, f)) == "string", name .. ": nombre")
		end
		if st.kind == "figure" then
			local biggest = 0
			for f, fig in st.pool do
				local inside = {}
				for _, idx in fig.cells do
					assert(idx >= 1 and idx <= #card and not inside[idx], name .. ": casillas de " .. fig.name)
					inside[idx] = true
				end
				assert(#fig.cells > prevBiggest, name .. ": " .. fig.name .. " debe ser mayor que las de la etapa anterior")
				biggest = math.max(biggest, #fig.cells)
				assert(Bingo.isComplete(mode, s, f, card, setOf(card, fig.cells)), name .. ": figura " .. fig.name)
				-- Si falta una casilla con número, no vale.
				for _, idx in fig.cells do
					if card[idx] ~= 0 then
						local has = setOf(card, fig.cells)
						has[card[idx]] = nil
						assert(not Bingo.isComplete(mode, s, f, card, has), name .. ": figura " .. fig.name .. " incompleta")
						assert(Bingo.missing(mode, s, f, card, has) == 1, name .. ": a " .. fig.name .. " le falta 1")
						break
					end
				end
			end
			prevBiggest = biggest
		elseif st.kind == "lines" then
			local one = setOf(card, mode.lines[1])
			assert(Bingo.isComplete(mode, s, nil, card, one) == (st.need == 1), name .. ": una línea")
			local both = table.move(mode.lines[2], 1, #mode.lines[2], #mode.lines[1] + 1, table.clone(mode.lines[1]))
			assert(Bingo.isComplete(mode, s, nil, card, setOf(card, both)), name .. ": dos líneas")
			if st.need == 1 then -- a la primera línea le quitas un número: falta 1
				for _, idx in mode.lines[1] do
					if card[idx] ~= 0 then
						one[card[idx]] = nil
						assert(Bingo.missing(mode, s, nil, card, one) == 1, name .. ": línea a falta de 1")
						break
					end
				end
			end
		else
			assert(not Bingo.isComplete(mode, s, nil, card, setOf(card, mode.lines[1])), name .. ": una línea no llena el cartón")
			assert(Bingo.missing(mode, s, nil, card, {}) == NUMBERS[key], name .. ": sin marcas faltan todos los números")
		end
	end
end

-- Británico: los cartones de un jugador salen de una tira de 6 con los 90 números, cada uno una vez.
for _ = 1, 300 do
	local strip = Bingo.MODES.britanico.strip()
	assert(#strip == 6, "británico: tira de 6 cartones")
	local seen = {}
	for _, ticket in strip do
		for _, n in ticket do
			if n ~= 0 then
				assert(not seen[n], "británico: número repetido en la tira")
				seen[n] = true
			end
		end
	end
	for n = 1, 90 do
		assert(seen[n], "británico: falta el " .. n .. " en la tira")
	end
end
for count = 1, Bingo.MAX_CARDS do
	for _, key in Bingo.ORDER do
		local cards = Bingo.deal(Bingo.MODES[key], count)
		assert(#cards == count, key .. ": se reparten los cartones pedidos")
		if key == "britanico" then
			local seen = {}
			for _, card in cards do
				for _, n in card do
					assert(n == 0 or not seen[n], "británico: número repetido entre los cartones de un jugador")
					seen[n] = true
				end
			end
		end
	end
end

assert(#Bingo.MODES.americano.lines == 12 and #Bingo.MODES.loteria.lines == 10, "líneas 5×5 y 4×4")
assert(#Bingo.MODES.britanico.lines == 3, "líneas 3×9")
assert(#Bingo.LOBBIES == #Bingo.ORDER + 1, "un lobby por modo más el principal")
-- bolas cada 6 s (el Británico, 5) y nunca menos de 5; el turbo, más rápido que cualquiera
assert(Bingo.INTERVAL == 6 and Bingo.intervalOf(Bingo.MODES.britanico) == 5, "6 s entre bolas; el Británico, 5")
for _, key in Bingo.ORDER do
	local normal = Bingo.intervalOf(Bingo.MODES[key])
	assert(normal >= 5 and Bingo.intervalOf(Bingo.MODES[key], true) < normal, key .. ": intervalo normal y turbo")
end
-- Las figuras de Navidad solo salen en Navidad, y entonces también pueden salir.
for _, key in Bingo.ORDER do
	local mode = Bingo.MODES[key]
	local seenXmas = false
	for _ = 1, 200 do
		for s, f in Bingo.pickFigures(mode, false) do
			local st = mode.stages[s]
			assert(f == 0 or not st.pool[f].xmas, key .. ": figura de Navidad fuera de Navidad")
		end
		for s, f in Bingo.pickFigures(mode, true) do
			seenXmas = seenXmas or (f > 0 and mode.stages[s].pool[f].xmas == true)
		end
	end
	assert(seenXmas or key == "britanico", key .. ": en Navidad sale el árbol")
end
-- El premio de consolación (completar la etapa 1 o 2 cuando ya la ganó otro) es menor que el de ganarla.
local Catalog = require(game:GetService("ReplicatedStorage").Shared.Catalog)
assert(#Catalog.LATE_COINS == 2, "consolación: etapas 1 y 2")
for stage, coins in Catalog.LATE_COINS do
	assert(coins > 0 and coins < Catalog.STAGE_COINS[stage], "consolación de la etapa " .. stage .. ": menos que ganarla")
end
print("✔ Reglas del bingo: OK")

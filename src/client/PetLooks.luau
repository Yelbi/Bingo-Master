-- Mascotas en 3D: modelos hechos con el generador de Roblox (PetMeshes), montados con Part + SpecialMesh.
-- Cada receta pone sus piezas en grupos; un grupo se anima girando alrededor de su eje (alas, colas, aletas, capa,
-- corona) y cuelga de otro.
-- Las dibuja cada cliente: las de todos en el mundo (Pets.client) y las de la tienda y la ventana NIVELES (en un
-- ViewportFrame). Piezas ancladas y sin colisión, consultas ni toques: no tapan clics, cámara ni rayos.
-- Rangos: normales y raras solo flotan; épicas, además partículas; míticas, partículas y piezas que se mueven;
-- legendarias, además una estela (partículas y estelas fuera con MENOS EFECTOS: PetLooks.effects).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local PetMeshes = require(script.Parent.PetMeshes)

local PetLooks = {}

local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local TAU = 2 * math.pi
local hex = Color3.fromHex
local WHITE = Color3.new(1, 1, 1)
local SPARKLE = "rbxassetid://75389480418905" -- el destello de Looks.SPARKLE (sin require de Looks: así se prueba en Edit)
local EMBER = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

-- Movimientos, todos lentos.
local function wave(t: number, speed: number, amp: number, phase: number?): number
	return math.sin(t * speed + (phase or 0)) * amp
end
local function float(t: number): CFrame
	return CF(0, math.sin(t * 1.6) * 0.12, 0) * A(math.sin(t * 1.1) * 0.035, 0, math.sin(t * 1.3) * 0.045)
end

local function glitter(c1: Color3, c2: Color3, size: number, extra: { [string]: any }?): { [string]: any }
	local p: { [string]: any } = {
		Texture = SPARKLE, Color = ColorSequence.new(c1, c2), LightEmission = 0.2, Rate = 4,
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.25, size), NumberSequenceKeypoint.new(1, 0),
		}),
		Transparency = NumberSequence.new(0.1, 0.5), Lifetime = NumberRange.new(0.8, 1.3), Speed = NumberRange.new(0.2, 0.5),
		SpreadAngle = Vector2.new(180, 180), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60),
	}
	for k, v in extra or {} do
		p[k] = v
	end
	return p
end

local function trail(c1: Color3, c2: Color3, lifetime: number): { [string]: any }
	return {
		Color = ColorSequence.new(c1, c2), Transparency = NumberSequence.new(0.5, 1), Lifetime = lifetime,
		WidthScale = NumberSequence.new(1, 0.1), LightEmission = 0.1,
	}
end

type Part = { name: string, mesh: string, tex: string, meshSize: Vector3, size: Vector3, cf: CFrame }
type Spec = { part: Part, cf: CFrame, group: number, tint: Color3? }
type Group = { pivot: CFrame, inv: CFrame, parent: number, anim: ((number) -> CFrame)? }

-- Las piezas de la mascota `id` de PetMeshes, por nombre.
local function pieces(id: string): { [string]: Part }
	local out = {}
	for _, p in PetMeshes[id].parts do
		out[p.name] = p
	end
	return out
end

-- Punto del borde de la pieza: `side` va de -1 a 1 en cada eje de su caja (0, el centro).
local function edge(part: Part, side: Vector3): CFrame
	return part.cf * CF(part.size * side / 2)
end

local Recipe = {}
Recipe.__index = Recipe

-- La pieza `part` de PetMeshes en su sitio (o en `at`), teñida con `tint` si se da. Devuelve su número.
function Recipe:mesh(part: Part, at: CFrame?, tint: Color3?): number
	table.insert(self.specs, { part = part, cf = at or part.cf, group = self.at, tint = tint })
	return #self.specs
end

-- Grupo que gira con `anim(t)` alrededor de `pivot` (en la mascota en reposo), colgado de `parent` (por defecto,
-- el cuerpo). Las piezas que se añaden después van en él hasta `back()`.
function Recipe:group(pivot: CFrame, anim: ((number) -> CFrame)?, parent: number?): number
	table.insert(self.groups, { pivot = pivot, inv = pivot:Inverse(), parent = parent or 1, anim = anim })
	self.at = #self.groups
	return self.at
end
function Recipe:back()
	self.at = 1
end

-- Una pieza que se mueve: gira con `anim(t)` alrededor de `pivot`. Devuelve su número.
function Recipe:moving(part: Part, pivot: CFrame, anim: (number) -> CFrame): number
	self:group(pivot, anim)
	local i = self:mesh(part)
	self:back()
	return i
end

-- Alas o aletas que suben y bajan a la vez, cada una sobre su borde de dentro: `lift(t)` en radianes.
function Recipe:wings(left: Part, right: Part, lift: (number) -> number): (number, number)
	local made = {}
	for k, w in { left, right } do
		local side = if w.cf.X < 0 then -1 else 1
		made[k] = self:moving(w, edge(w, V(-side, 0, 0)), function(t)
			return A(0, 0, side * lift(t))
		end)
	end
	return made[1], made[2]
end

-- Partículas en la pieza `part`, desplazadas `at`: siempre (con su Rate) o, con `every`, `count` de golpe cada tanto.
function Recipe:particles(part: number, at: CFrame, props: { [string]: any }, every: number?, count: number?)
	table.insert(self.fxs, { part = part, at = at, props = props, every = every, count = count })
end
-- Estela entre dos puntos de la pieza `part`.
function Recipe:trail(part: number, a: CFrame, b: CFrame, props: { [string]: any })
	table.insert(self.fxs, { part = part, a = a, b = b, props = props })
end

local function recipe()
	return setmetatable({
		specs = {} :: { Spec },
		groups = { { pivot = CFrame.identity, inv = CFrame.identity, parent = 0, anim = float } } :: { Group },
		at = 1,
		fxs = {} :: { any },
	}, Recipe)
end

local RECIPES: { [string]: (any) -> () } = {}

------------------------------------------------------------------------------------------------------- NORMAL Y RARO

-- La malla entera, que flota.
for _, id in { "pet_chick", "pet_mouse", "pet_fish", "pet_kitten", "pet_puppy", "pet_bunny", "pet_panda" } do
	RECIPES[id] = function(r)
		r:mesh(PetMeshes[id].parts[1])
	end
end

---------------------------------------------------------------------------------------------------------------- ÉPICO

-- La malla entera, quieta, con sus partículas suaves.
for id, props in {
	pet_owl = glitter(hex("#FFE7A8"), WHITE, 0.24, { Rate = 2.5, Speed = NumberRange.new(0.3, 0.6) }), -- destellos dorados
	pet_bee = glitter(hex("#FFE27A"), hex("#FFF6C8"), 0.18, { Rate = 4, Acceleration = V(0, -0.5, 0) }), -- polen que brilla
	pet_octopus = glitter(hex("#E2C2FF"), hex("#BDEBFF"), 0.22, { -- destellos que suben despacio
		Rate = 3, EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(50, 50), Speed = NumberRange.new(0.5, 0.8),
	}),
	pet_penguin = glitter(WHITE, hex("#CFEFFF"), 0.26, { Rate = 3, Acceleration = V(0, -0.35, 0) }), -- copos que brillan
} do
	RECIPES[id] = function(r)
		r:particles(r:mesh(PetMeshes[id].parts[1]), CFrame.identity, props)
	end
end

--------------------------------------------------------------------------------------------------------------- MÍTICO

RECIPES.pet_dragon = function(r)
	local P = pieces("pet_dragon")
	local body = r:mesh(P.body)
	r:wings(P["left wing"], P["right wing"], function(t)
		return wave(t, 3.6, 0.32)
	end)
	r:moving(P.tail, edge(P.tail, V(0.6, 1, -1)), function(t)
		return A(0, wave(t, 1.6, 0.22), 0)
	end)
	-- a veces, una nubecita de humo por la nariz
	r:particles(body, CF(0, P.body.size.Y * 0.18, -P.body.size.Z * 0.5), {
		Texture = SMOKE, Color = ColorSequence.new(hex("#F4F4F4")), Rate = 0, EmissionDirection = Enum.NormalId.Front,
		Size = NumberSequence.new(0.2, 0.7), Transparency = NumberSequence.new(0.35, 1), Lifetime = NumberRange.new(1, 1.4),
		Speed = NumberRange.new(0.6, 1), SpreadAngle = Vector2.new(20, 20), Acceleration = V(0, 0.6, 0),
	}, 6, 4)
end

RECIPES.pet_unicorn = function(r)
	local P = pieces("pet_unicorn")
	local body = r:mesh(P.body)
	r:wings(P["left wing"], P["right wing"], function(t)
		return 0.1 + wave(t, 3.2, 0.3)
	end)
	r:moving(P.tail, edge(P.tail, V(0, 1, -1)), function(t)
		return A(0, wave(t, 1.3, 0.25), wave(t, 1.3, 0.08, 0.6))
	end)
	local PK, LI, MI = hex("#FFB8E6"), hex("#C9B3FF"), hex("#A8F0DC")
	r:particles(body, CF(0, 0, 0.3), glitter(PK, MI, 0.26, {
		Rate = 5, Speed = NumberRange.new(0, 0.15), Lifetime = NumberRange.new(1, 1.5),
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, PK), ColorSequenceKeypoint.new(0.5, LI), ColorSequenceKeypoint.new(1, MI) }),
	}))
end

RECIPES.pet_phoenix = function(r)
	local P = pieces("pet_phoenix")
	local body = r:mesh(P.body)
	r:wings(P["left wing"], P["right wing"], function(t)
		return wave(t, 3.4, 0.28)
	end)
	r:moving(P["tail plumes"], edge(P["tail plumes"], V(1, 1, -1)), function(t)
		return A(wave(t, 1.4, 0.08, 1), wave(t, 1.2, 0.2), 0)
	end)
	r:particles(body, CF(0, -0.2, 0.2), { -- chispas que suben y se apagan
		Texture = EMBER, Color = ColorSequence.new(hex("#FFD36B"), hex("#FF7A2A")), LightEmission = 0.3, Rate = 6,
		Size = NumberSequence.new(0.18, 0), Transparency = NumberSequence.new(0.1, 0.6), Lifetime = NumberRange.new(0.9, 1.4),
		Speed = NumberRange.new(0.3, 0.6), SpreadAngle = Vector2.new(60, 60), EmissionDirection = Enum.NormalId.Top,
		Acceleration = V(0, 0.6, 0),
	})
end

RECIPES.pet_fox = function(r)
	local P = pieces("pet_fox")
	r:mesh(P.body)
	local tail = r:moving(P.tail, edge(P.tail, V(1, -0.5, -0.4)), function(t)
		return A(0, wave(t, 1.5, 0.22), wave(t, 1.5, 0.05, 0.8))
	end)
	r:particles(tail, CFrame.identity, glitter(hex("#FFE58A"), WHITE, 0.22, { -- polvo de estrellas
		Rate = 4, Speed = NumberRange.new(0, 0.2), Acceleration = V(0, -0.4, 0), Lifetime = NumberRange.new(1, 1.4),
	}))
end

----------------------------------------------------------------------------------------------------------- LEGENDARIO

RECIPES.pet_ball = function(r)
	local P = pieces("pet_ball")
	local GD = hex("#FFD54A")
	local ball = r:mesh(P.ball, P.ball.cf * A(0, math.pi, 0)) -- la malla trae la cara mirando atrás (+Z)
	r:moving(P.crown, P.crown.cf, function(t)
		return CF(0, 0.05 + wave(t, 1.8, 0.05), 0) * A(0, 0, wave(t, 1.3, 0.07))
	end)
	-- tres bolitas de colores que le dan vueltas, cada una con su estela (quieta, dos a los lados de la cara y una detrás)
	local center, bolita = P.ball.cf, PetMeshes.bolita.parts[1]
	for k, color in { hex("#5BB8FF"), hex("#7EDC8A"), hex("#FFD45E") } do
		r:group(center, function(t)
			return A(0, t * 1.1 + k * TAU / 3 - math.pi / 2, 0) * CF(0, wave(t, 2, 0.1, k * 2), 0)
		end)
		local b = r:mesh(bolita, center * CF(1.45, 0, 0), color)
		r:back()
		r:trail(b, CF(0, 0.13, 0), CF(0, -0.13, 0), trail(color, WHITE, 0.4))
	end
	r:particles(ball, CFrame.identity, glitter(GD, WHITE, 0.3, {
		Rate = 3, Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
	}))
end

RECIPES.pet_whale = function(r)
	local P = pieces("pet_whale")
	local B = hex("#7FD0FF")
	local body = r:mesh(P.body)
	r:wings(P["left fin"], P["right fin"], function(t)
		return wave(t, 2.4, 0.25)
	end)
	local tail = r:moving(P.tail, edge(P.tail, V(0, 0, -1)), function(t)
		return A(wave(t, 1.8, 0.22), 0, 0)
	end)
	-- de vez en cuando, un chorro de estrellas por arriba
	r:particles(body, CF(0, P.body.size.Y * 0.45, -P.body.size.Z * 0.15), glitter(WHITE, hex("#FFE38A"), 0.3, {
		Rate = 0, EmissionDirection = Enum.NormalId.Top, Speed = NumberRange.new(2.5, 3.5), SpreadAngle = Vector2.new(15, 15),
		Acceleration = V(0, -3, 0), Lifetime = NumberRange.new(1, 1.3),
	}), 5, 10)
	r:particles(body, CFrame.identity, glitter(WHITE, hex("#BFE6FF"), 0.2, { Rate = 1.5 }))
	r:trail(tail, CF(-0.4, 0, 0), CF(0.4, 0, 0), trail(WHITE, B, 0.45))
end

RECIPES.pet_lion = function(r)
	local P = pieces("pet_lion")
	local GD = hex("#FFD54A")
	local body = r:mesh(P.body)
	r:moving(P.crown, P.crown.cf, function(t)
		return CF(0, 0.04 + wave(t, 2, 0.04), 0) * A(wave(t, 1.6, 0.05), 0, 0)
	end)
	r:moving(P.cape, edge(P.cape, V(0, 1, 0)), function(t) -- ondea hacia atrás, sin meterse en el cuerpo
		return A(-0.06 + wave(t, 1.7, 0.05), 0, wave(t, 1.2, 0.03))
	end)
	r:moving(P.tail, edge(P.tail, V(1, 0, 0)), function(t)
		return A(0, wave(t, 1.4, 0.25), 0)
	end)
	r:particles(body, CFrame.identity, glitter(GD, hex("#FFF1C2"), 0.26, {
		Rate = 3, Speed = NumberRange.new(0.2, 0.4), EmissionDirection = Enum.NormalId.Top,
	}))
	r:trail(body, CF(-0.4, -0.6, 0.6), CF(0.4, -0.6, 0.6), trail(GD, hex("#FFF1C2"), 0.45))
end

RECIPES.pet_griffin = function(r)
	local P = pieces("pet_griffin")
	local GD = hex("#FFD54A")
	local body = r:mesh(P.body)
	local wings = table.pack(r:wings(P["left wing"], P["right wing"], function(t)
		return wave(t, 3.2, 0.3)
	end))
	r:moving(P.tail, edge(P.tail, V(0.5, 0.5, -1)), function(t) -- se mueve desde donde sale del cuerpo
		return A(0, wave(t, 1.5, 0.3), 0)
	end)
	r:particles(body, CFrame.identity, glitter(GD, WHITE, 0.24, { Rate = 3 }))
	for k, w in { P["left wing"], P["right wing"] } do -- una estela de destellos en la punta de cada ala
		local tip = CF(w.size.X * (if w.cf.X < 0 then -0.4 else 0.4), w.size.Y * 0.3, 0)
		r:trail(wings[k], tip, tip * CF(0, -0.25, 0), trail(WHITE, GD, 0.4))
	end
end

-------------------------------------------------------------------------------------------------------------- MONTAJE

export type Rig = {
	id: string,
	model: Model,
	parts: { BasePart },
	rest: { CFrame },
	groupOf: { number },
	groups: { Group },
	world: { CFrame },
	cfs: { CFrame },
	effects: { Instance },
	bursts: { { emitter: ParticleEmitter, every: number, count: number, next: number? } },
	trails: { Trail },
	fxOn: boolean,
	last: Vector3?,
	due: number?,
}

-- Construye la mascota `id` (sin padre, en reposo); nil si no hay receta (un perfil viejo con algo que ya no existe).
-- Una malla que aún no ha cargado (o que falla) no se ve, sin errores.
function PetLooks.build(id: string): Rig?
	local make = RECIPES[id]
	if not make then
		return nil
	end
	local r = recipe()
	make(r)
	local model = Instance.new("Model")
	model.Name = id
	local parts, rest, groupOf = {}, {}, {}
	for i, s in r.specs do
		local p = Instance.new("Part")
		p.Name = s.part.name
		p.Size, p.CFrame = s.part.size, s.cf
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.FileMesh
		m.MeshId, m.TextureId = s.part.mesh, s.part.tex
		m.Scale = s.part.size / s.part.meshSize
		if s.tint then
			m.VertexColor = V(s.tint.R, s.tint.G, s.tint.B)
		end
		m.Parent = p
		p.Parent = model
		parts[i], rest[i], groupOf[i] = p, s.cf, s.group
	end
	local effects, bursts, trails = {}, {}, {}
	for _, f in r.fxs do
		local host = parts[f.part]
		if f.a then
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.CFrame, a1.CFrame = f.a, f.b
			a0.Parent, a1.Parent = host, host
			local tr = Instance.new("Trail")
			tr.Attachment0, tr.Attachment1, tr.FaceCamera = a0, a1, true
			for k, v in f.props do
				(tr :: any)[k] = v
			end
			tr.Parent = host
			table.insert(effects, tr)
			table.insert(trails, tr)
		else
			local at = Instance.new("Attachment")
			at.CFrame = f.at
			at.Parent = host
			local e = Instance.new("ParticleEmitter")
			for k, v in f.props do
				(e :: any)[k] = v
			end
			e.Parent = at
			if f.every then
				e.Rate = 0
				table.insert(bursts, { emitter = e, every = f.every, count = f.count, next = nil })
			else
				table.insert(effects, e)
			end
		end
	end
	return {
		id = id, model = model, parts = parts, rest = rest, groupOf = groupOf, groups = r.groups,
		world = table.create(#r.groups, CFrame.identity), cfs = table.create(#parts, CFrame.identity),
		effects = effects, bursts = bursts, trails = trails, fxOn = true, last = nil,
	}
end

-- Dónde va cada pieza con la mascota en `cf` en el instante `t` (deja el resultado en rig.cfs).
local function layout(rig: Rig, cf: CFrame, t: number)
	local groups, world = rig.groups, rig.world
	local root = groups[1]
	world[1] = if root.anim then cf * root.anim(t) else cf
	for i = 2, #groups do
		local g = groups[i]
		world[i] = if g.anim then world[g.parent] * g.pivot * g.anim(t) * g.inv else world[g.parent]
	end
	local cfs, groupOf = rig.cfs, rig.groupOf
	for i, c in rig.rest do
		cfs[i] = world[groupOf[i]] * c
	end
end

-- Pone la mascota en `cf` animada en el instante `t` (s; cada mascota con su desfase), dentro de `world`
-- (workspace o el WorldModel de un ViewportFrame).
function PetLooks.pose(rig: Rig, cf: CFrame, t: number, world: WorldRoot)
	layout(rig, cf, t)
	world:BulkMoveTo(rig.parts, rig.cfs, Enum.BulkMoveMode.FireCFrameChanged)
	local at = cf.Position
	if rig.last and (at - rig.last).Magnitude > 8 then
		for _, tr in rig.trails do
			tr:Clear() -- dio un salto (viaje rápido, atracción): la estela no cruza el mapa
		end
	end
	rig.last = at
	if rig.fxOn then
		for _, b in rig.bursts do
			if not b.next then
				b.next = t + b.every * math.random()
			elseif t >= b.next then
				b.next = t + b.every * (0.75 + 0.5 * math.random())
				b.emitter:Emit(b.count)
			end
		end
	end
end

-- ¿Toca mover ya esta mascota? Mover piezas es lo que cuesta (unos 3 µs cada una, medido con 50 mascotas):
-- cerca de la cámara, cada fotograma; a media distancia, 20 veces por segundo; lejos, 10.
function PetLooks.due(rig: Rig, now: number, distance: number): boolean
	if now < (rig.due or 0) then
		return false
	end
	rig.due = now + (if distance < 40 then 0 elseif distance < 90 then 1 / 20 else 1 / 10)
	return true
end

-- Estelas, chispas y destellos (MENOS EFECTOS los quita; la animación sigue).
function PetLooks.effects(rig: Rig, on: boolean)
	rig.fxOn = on
	for _, e in rig.effects do
		(e :: any).Enabled = on
	end
end

-- La mascota `id` en un ViewportFrame (sin padre, ocupa todo el suyo), de cara a la cámara y entera aunque gire, sin
-- efectos: un ViewportFrame no dibuja partículas ni estelas. Para la tienda y la ventana NIVELES.
function PetLooks.view(id: string): (ViewportFrame?, Rig?, WorldModel?)
	local rig = PetLooks.build(id)
	if not rig then
		return nil, nil, nil
	end
	PetLooks.effects(rig, false)
	local view = Instance.new("ViewportFrame")
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(170, 172, 190)
	view.LightColor = Color3.fromRGB(255, 246, 232)
	view.LightDirection = V(-0.5, -1, 0.8)
	local world = Instance.new("WorldModel")
	world.Parent = view
	rig.model.Parent = world
	PetLooks.pose(rig, CFrame.identity, 0, world)
	local box, extents = rig.model:GetBoundingBox()
	local away = math.max(extents.X, extents.Y, extents.Z) * 2.3
	local aim = V(0, box.Position.Y, 0)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.CFrame = CFrame.lookAt(aim + V(0, away * 0.3, -away), aim)
	camera.Parent = view
	view.CurrentCamera = camera
	return view, rig, world
end

-- Lo que no cumple su rango (Catalog.RARITIES); vacío si está todo bien. Todas hechas de mallas (PetMeshes);
-- normales y raras solo flotan; épicas, además partículas; míticas, partículas y piezas que se mueven; legendarias,
-- además una estela.
function PetLooks.check(items): { string }
	local bad = {}
	for _, item in items do
		local make = item.kind == "pet" and RECIPES[item.id]
		if make then
			local r = recipe()
			make(r)
			local meshes, moves, particles, trails = #r.specs > 0, false, false, false
			for i = 2, #r.groups do
				moves = moves or r.groups[i].anim ~= nil
			end
			for _, f in r.fxs do
				if f.a then
					trails = true
				else
					particles = true
				end
			end
			local rank = Catalog.rarity[item.rarity].index
			local ok = meshes and particles == (rank >= 3) and moves == (rank >= 4) and trails == (rank >= 5)
			if not ok then
				table.insert(bad, item.id .. " (" .. Catalog.rarity[item.rarity].name .. (if meshes then "" else ", sin mallas")
					.. (if moves then ", se mueve" else ", quieta") .. (if particles then ", partículas" else "") .. (if trails then ", estela)" else ")"))
			end
		end
	end
	return bad
end

-- Autocomprobación en Studio: cada mascota del catálogo tiene receta, se construye, cabe en 80 piezas, mide
-- lo de una mascota, cumple su rango y ninguna animación saca piezas de sitio.
if RunService:IsStudio() then
	local bad = PetLooks.check(Catalog.ITEMS)
	assert(#bad == 0, "PetLooks: " .. table.concat(bad, ", "))
	for _, item in Catalog.ITEMS do
		if item.kind == "pet" then
			local rig = PetLooks.build(item.id)
			assert(rig, "PetLooks: falta la receta de " .. item.id)
			assert(#rig.parts <= 80, "PetLooks: " .. item.id .. " tiene " .. #rig.parts .. " piezas (máximo 80)")
			local size = rig.model:GetExtentsSize()
			local big = math.max(size.X, size.Y, size.Z)
			assert(big >= 1.4 and big <= 3.2, "PetLooks: " .. item.id .. " mide " .. string.format("%.2f", big) .. " studs")
			for _, t in { 0, 1.7, 4.3, 7.9 } do
				layout(rig, CFrame.identity, t)
				for _, c in rig.cfs do
					local p = c.Position
					assert(p == p and p.Magnitude < 3, "PetLooks: " .. item.id .. " saca una pieza de sitio al animarse")
				end
			end
			rig.model:Destroy()
		end
	end
	for id in RECIPES do
		local item = Catalog.itemById[id]
		assert(item and item.kind == "pet", "PetLooks: receta de una mascota que no está en el catálogo: " .. id)
	end
end

return PetLooks

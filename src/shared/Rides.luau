-- Atracciones que se mueven con la hora del servidor, la misma en el servidor y en todos los clientes: la noria,
-- la barca del lago y el teleférico. Cada cabina es un Model con la etiqueta RideCar y sus datos en atributos
-- (los pone World.luau). Cada cliente la coloca en cada fotograma (Ambient.client.luau) y el servidor hace las
-- mismas cuentas para subir a la gente a la cabina que está en la parada y bajarla al llegar
-- (Attractions.server.luau).
--   Kind "wheel"    noria: Hub, Right, Up (Vector3), Radius, Speed (rad/s) y Angle (rad: la de esta cabina en t = 0)
--   Kind "shuttle"  ida y vuelta entre dos paradas: A y B (CFrame de la cabina parada en cada una), Travel (s de
--                   viaje), Dwell (s parada) y Phase (s de adelanto, para que dos cabinas vayan alternadas)

local Rides = {}
local TAU = 2 * math.pi

function Rides.now(): number
	return workspace:GetServerTimeNow()
end

function Rides.read(car: Instance)
	return {
		kind = car:GetAttribute("Kind"),
		hub = car:GetAttribute("Hub"), right = car:GetAttribute("Right"), up = car:GetAttribute("Up"),
		radius = car:GetAttribute("Radius"), speed = car:GetAttribute("Speed"), angle = car:GetAttribute("Angle"),
		a = car:GetAttribute("A"), b = car:GetAttribute("B"),
		travel = car:GetAttribute("Travel"), dwell = car:GetAttribute("Dwell"), phase = car:GetAttribute("Phase") or 0,
	}
end

-- Ángulo de la rueda en t. El resto va antes: con la hora entera (~1,8e9 s) el ángulo perdería precisión.
function Rides.turn(speed: number, t: number): number
	return (speed * t) % TAU
end

-- Punto de cuelgue de la cabina de la noria en t, con la cabina siempre derecha.
function Rides.wheel(c, t: number): CFrame
	local a = c.angle + Rides.turn(c.speed, t)
	return CFrame.fromMatrix(c.hub + (c.right * math.cos(a) + c.up * math.sin(a)) * c.radius, c.right, c.up)
end

-- Cuánto ha pasado la cabina de la noria por abajo (por el andén), en radianes de -π a π: negativo, aún no ha
-- llegado. Por el borde: × radio = studs.
function Rides.fromBottom(c, t: number): number
	local a = (c.angle + Rides.turn(c.speed, t)) % TAU
	return (a + 3 * math.pi / 2) % TAU - math.pi
end

-- Suave al arrancar y al frenar.
local function ease(k: number): number
	return k * k * (3 - 2 * k)
end

-- Ida y vuelta: espera `dwell` s en A, va a B en `travel` s, espera en B y vuelve. Devuelve dónde va la cabina,
-- la parada en la que está (1 = A, 2 = B; nil si va de camino) y los segundos que faltan para que salga (si
-- está parada) o para que llegue (si va de camino).
function Rides.shuttle(c, t: number): (CFrame, number?, number)
	local d, T = c.dwell, c.travel
	local cycle = 2 * (d + T)
	local p = (t + c.phase) % cycle
	if p < d then
		return c.a, 1, d - p
	elseif p < d + T then
		return c.a:Lerp(c.b, ease((p - d) / T)), nil, d + T - p
	elseif p < 2 * d + T then
		return c.b, 2, 2 * d + T - p
	end
	return c.b:Lerp(c.a, ease((p - 2 * d - T) / T)), nil, cycle - p
end

-- Segundos hasta que la cabina esté parada en `stop` (0 si ya lo está).
function Rides.untilStop(c, t: number, stop: number): number
	local d, T = c.dwell, c.travel
	local cycle = 2 * (d + T)
	local since = ((t + c.phase) % cycle - (if stop == 1 then 0 else d + T)) % cycle
	return if since < d then 0 else cycle - since
end

return Rides

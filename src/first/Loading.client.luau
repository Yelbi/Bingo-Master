-- Pantalla de carga: lo primero que ve el jugador mientras llega el mundo y se cargan los sonidos.
-- Va sola, sin los módulos del juego, porque se ejecuta antes de que lleguen (el logo vive aquí mismo, en Logo).
-- Al terminar pone el atributo local Loaded en el jugador (lo espera el tutorial).

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Logo = require(script.Parent:WaitForChild("Logo"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local started = os.clock()

local TITLE = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local BODY = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.Bold)
local TIPS = {
	"En el lobby Principal el modo cambia en cada partida.",
	"Las misiones diarias te dan gemas para lo mejor de la tienda.",
	"Ganas monedas en cada etapa: la línea, la figura y el cartón lleno.",
	"Siéntate en una mesa si quieres, pero no hace falta: juegas desde que llegas al lobby.",
	"Antes de cada partida eliges cuántos cartones juegas, de 1 a 6, gratis.",
	"Cada 5 niveles ganas un objeto exclusivo para tu colección.",
	"Con una lupa, el número que acaba de salir se ilumina en tus cartones durante toda la partida.",
	"Entra cada día para no perder tu racha de recompensas.",
}

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

-- Sibling, como el resto de pantallas: con el Global de Instance.new las caras y letras de las bolas del logo
-- quedaban debajo de la bola (ZIndex 2) y no se veían.
local gui = new("ScreenGui", {
	Name = "Carga", IgnoreGuiInset = true, DisplayOrder = 100, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local group = new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0 }, gui)
-- el degradado va en su propio fondo blanco: puesto en el CanvasGroup teñiría también el logo y los textos
local backdrop = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 0 }, group)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromHex("#16205A"), Color3.fromHex("#0B1026")) }, backdrop)
local holder = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(720, 440), BackgroundTransparency = 1 }, group)
local scale = new("UIScale", {}, holder)
local function fit()
	local v = camera.ViewportSize
	scale.Scale = if v.Y < 560 then math.min(v.X / 900, v.Y / 520) else math.min(v.X / 1280, v.Y / 720)
end
camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
fit()

local logo = Logo.new(holder, 0.92)
logo.AnchorPoint = Vector2.new(0.5, 0)
logo.Position = UDim2.fromOffset(360, -6)
Logo.enter(logo)
new("TextLabel", {
	Text = "TEMPORADA 1  ·  JARDÍN DE LA SUERTE", FontFace = TITLE, TextSize = 24, TextColor3 = Color3.fromHex("#8FD8FF"), BackgroundTransparency = 1,
	Position = UDim2.fromOffset(0, 214), Size = UDim2.fromOffset(720, 32),
}, holder)
local barBack = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(360, 284), Size = UDim2.fromOffset(460, 14), BackgroundColor3 = Color3.fromHex("#1A2560") }, holder)
new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, barBack)
local barFill = new("Frame", { Size = UDim2.fromScale(0.05, 1), BackgroundColor3 = Color3.fromHex("#B6FF3B") }, barBack)
new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, barFill)
local status = new("TextLabel", {
	Text = "Cargando el mundo…", FontFace = BODY, TextSize = 20, TextColor3 = Color3.fromHex("#AAB4DE"), BackgroundTransparency = 1,
	Position = UDim2.fromOffset(0, 314), Size = UDim2.fromOffset(720, 28),
}, holder)
new("TextLabel", {
	Text = "Consejo: " .. TIPS[math.random(#TIPS)], FontFace = BODY, TextSize = 18, TextColor3 = Color3.fromHex("#5A6699"), TextWrapped = true,
	BackgroundTransparency = 1, Position = UDim2.fromOffset(60, 370), Size = UDim2.fromOffset(600, 50),
}, holder)

gui.Parent = player:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()

local function progress(p: number)
	TweenService:Create(barFill, TweenInfo.new(0.3), { Size = UDim2.fromScale(math.clamp(p, 0.05, 1), 1) }):Play()
end

-- 1) el mundo y los scripts
if not game:IsLoaded() then
	game.Loaded:Wait()
end
progress(0.6)

-- 2) sonidos y música: los AudioPlayers que el módulo Audio del cliente cuelga de sus faders Efectos y Musica cargan
-- solos al crearse; se espera a que estén listos, como mucho 8 s
status.Text = "Preparando la música…"
local sounds = {}
for _, name in { "Efectos", "Musica" } do
	local group = SoundService:WaitForChild(name, 10)
	for _, s in if group then group:GetChildren() else {} do
		if s:IsA("AudioPlayer") then
			table.insert(sounds, s)
		end
	end
end
local function loaded(): boolean
	for _, s in sounds do
		if not s.IsReady then
			return false
		end
	end
	return true
end
local t0 = os.clock()
while not loaded() and os.clock() - t0 < 8 do
	progress(0.6 + 0.35 * (os.clock() - t0) / 8)
	task.wait(0.25)
end
progress(1)
status.Text = "¡Listo!"

-- que no sea un parpadeo
task.wait(math.max(0.4, 1.8 - (os.clock() - started)))
player:SetAttribute("Loaded", true)
TweenService:Create(group, TweenInfo.new(0.6), { GroupTransparency = 1 }):Play()
task.wait(0.65)
gui:Destroy()

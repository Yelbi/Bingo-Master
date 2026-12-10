-- Tutorial de 4 pasos: sale la primera vez que juegas (perfil.tutorial == false) y cuando lo pides en Ajustes
-- (atributo local ShowTutorial). Espera a que acabe la pantalla de carga (atributo local Loaded).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Ui)
local Audio = require(script.Parent.Audio)
local Looks = require(script.Parent.Looks)
local C, F = Ui.C, Ui.F

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local STEPS = {
	{
		title = "¡BIENVENIDO A BINGO MASTER!",
		text = "Elige un lobby en el menú o cruza un portal de la plaza. En el Principal cada partida trae un modo distinto; cada uno de los demás tiene su propio mapa y su modo.",
	},
	{
		title = "MARCA TUS NÚMEROS",
		text = "La bola que sale aparece a la izquierda. Si tienes ese número, tócalo en tu cartón: aquí no se marca solo. Antes de cada partida eliges cuántos cartones juegas, de 1 a 6.",
	},
	{
		title = "CANTA EN CADA ETAPA",
		text = "Cada partida tiene 3 etapas: línea, figura o cartón lleno, según el modo. Cuando completes la de ahora, pulsa el botón grande de la izquierda, bajo la bola. Si te equivocas, no pasa nada.",
	},
	{
		title = "MONEDAS, GEMAS Y MISIONES",
		text = "Ganas monedas jugando y ganando etapas, y gemas con las misiones diarias. Úsalas en la tienda para estrenar marcadores y cartones.",
	},
}

local gui, root = Ui.screen("Tutorial", player:WaitForChild("PlayerGui"))
gui.DisplayOrder = 50
gui.Enabled = false
Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.night, BackgroundTransparency = 0.35, ZIndex = 0, Parent = gui })
root.ZIndex = 1
local CW, CH = 700, 380
local card = Ui.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(CW, CH), Parent = root,
})
Ui.surface(card, C.lime, Color3.fromHex("#24337F"), Color3.fromHex("#0D133A"), 22)
Ui.shadow(card, 22, 1.4)
local art = Ui.new("Frame", { Position = UDim2.fromOffset(30, 50), Size = UDim2.fromOffset(190, 200), BackgroundTransparency = 1, Parent = card })
local title = Ui.label({ Text = "", TextSize = 30, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Position = UDim2.fromOffset(250, 44), Size = UDim2.fromOffset(420, 76), Parent = card })
local body = Ui.label({
	Text = "", FontFace = F.body, TextSize = 19, TextColor3 = C.sub, TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	Position = UDim2.fromOffset(250, 126), Size = UDim2.fromOffset(420, 150), Parent = card,
})
local dots = {}
for i = 1, #STEPS do
	dots[i] = Ui.new("Frame", { Position = UDim2.fromOffset(CW - 30 - (#STEPS - i + 1) * 22, 20), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = C.panel, Parent = card }, { Ui.round() })
end
local skip = Ui.button({
	Text = "SALTAR", TextSize = 18, TextColor3 = C.sub, BackgroundColor3 = C.panel,
	Position = UDim2.fromOffset(30, CH - 74), Size = UDim2.fromOffset(150, 48), Parent = card,
}, { Ui.corner(10) })
local nextBtn = Ui.button({
	Text = "", TextSize = 22, BackgroundColor3 = C.lime, AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromOffset(CW - 30, CH - 74), Size = UDim2.fromOffset(220, 48), Parent = card,
}, { Ui.corner(10) })

-- Dibujo de cada paso, hecho con las mismas piezas que el juego
local function drawArt(step: number)
	art:ClearAllChildren()
	if step == 1 then
		Ui.icon("trophy", 150, C.gold, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Parent = art })
	elseif step == 2 then
		local profile = Ui.profile()
		local theme, dauber = Looks.card(profile), Looks.dauber(profile)
		local cell = Ui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(130, 130), BackgroundColor3 = theme.cell, Parent = art,
		}, { Ui.corner(16) })
		Looks.stamp(dauber, cell)
		Ui.label({ Text = "27", FontFace = F.number, TextSize = 52, TextColor3 = Looks.markText(dauber, theme.ink), ZIndex = 2, Size = UDim2.fromScale(1, 1), Parent = cell })
	elseif step == 3 then
		Ui.label({
			Text = "¡LÍNEA!", TextSize = 40, TextColor3 = C.ink, BackgroundTransparency = 0, BackgroundColor3 = C.lime,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(190, 84), Parent = art,
		}, { Ui.corner(14) })
	else
		Ui.coin(84, { Position = UDim2.fromOffset(6, 40), Parent = art })
		Ui.gem(96, { Position = UDim2.fromOffset(90, 34), Parent = art })
	end
end

local step, running, shownOnce = 1, false, false
local function show()
	local s = STEPS[step]
	title.Text = s.title
	body.Text = s.text
	nextBtn.Text = if step == #STEPS then "¡A JUGAR!" else "SIGUIENTE"
	for i, dot in dots do
		dot.BackgroundColor3 = if i == step then C.lime else C.panel
	end
	drawArt(step)
	-- cada paso entra con un saltito y el texto aparece despacio
	Ui.pop(art, 0, 0.7)
	title.TextTransparency, body.TextTransparency = 1, 1
	Ui.tween(title, { TextTransparency = 0 }, 0.3)
	Ui.tween(body, { TextTransparency = 0 }, 0.45)
end

local function finish()
	running, shownOnce = false, true
	gui.Enabled = false
	player:SetAttribute("ShowTutorial", nil)
	Remotes.TutorialDone:FireServer()
end

local function maybeStart()
	if running or not player:GetAttribute("Loaded") then
		return
	end
	local profile = Ui.profile()
	local firstTime = profile ~= nil and profile.tutorial == false and not shownOnce
	if player:GetAttribute("ShowTutorial") or firstTime then
		running, step = true, 1
		show()
		gui.Enabled = true
		Audio.play("open")
	end
end

nextBtn.Activated:Connect(function()
	Audio.play("click")
	if step == #STEPS then
		finish()
	else
		step += 1
		show()
	end
end)
skip.Activated:Connect(function()
	Audio.play("click")
	finish()
end)

player:GetAttributeChangedSignal("Loaded"):Connect(maybeStart)
player:GetAttributeChangedSignal("ShowTutorial"):Connect(maybeStart)
Ui.onProfile(maybeStart)

-- El cantor: dice en voz alta cada bola que sale en tu lobby, con la voz en español de Roblox (texto a voz:
-- AudioTextToSpeech → Wire → AudioDeviceOutput). Se apaga en AJUSTES («CANTOR CON VOZ», settings.voice) y suena
-- con el volumen de los efectos.
-- Roblox deja generar unas 6 frases por minuto y jugador (1 + 6 × jugadores al minuto, para todo el juego), y las
-- bolas salen más deprisa (8 por minuto, 15 en turbo). Por eso cada frase se genera una sola vez y se guarda, y el
-- cupo es solo para la bola que saldrá después (atributo Upcoming del lobby): su frase se pide antes de que salga,
-- para que esté lista a tiempo aunque Roblox tarde en generarla.
-- Si no queda cupo para una bola, esa no se dice: la próxima vez que salga, sí. Con la caché vacía (las primeras
-- partidas de cada modo) se dicen unas 6 de cada 8 bolas (6 de cada 15 en turbo); luego, casi todas.
-- shortcut: frases generadas al jugar; para que no calle nunca, generarlas antes como audios del juego (Studio:
-- AssetService:CreateAssetAsync con un AudioTextToSpeech, beta) y reproducir esos.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Bingo = require(ReplicatedStorage.Shared.Bingo)
local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("LobbyState")

local VOICE = "101" -- español, voz masculina (lista de voces: create.roblox.com/docs/audio/objects)
local BUDGET = 6 -- frases nuevas por minuto: lo que Roblox da por jugador
local STALE = 2.5 -- s: si la frase de una bola llega más tarde, esa bola ya no se dice

local holder = Instance.new("Folder")
holder.Name = "Cantor"
holder.Parent = SoundService
local output = Instance.new("AudioDeviceOutput")
output.Parent = holder

local cache: { [string]: AudioTextToSpeech } = {}
local loading: { [string]: boolean } = {}
local asked: { number } = {} -- cuándo se pidió cada frase nueva (último minuto)
local saying = { text = "", at = 0 } -- la bola de ahora: si su frase llega enseguida, se dice al llegar

local function settings()
	local p = Ui.profile()
	return p and p.settings or {}
end

-- Cupo que queda en este minuto.
local function left(): number
	local now = os.clock()
	while asked[1] and now - asked[1] > 60 do
		table.remove(asked, 1)
	end
	return BUDGET - #asked
end

-- La frase ya generada (nil si no la hay, o si Roblox la descargó por falta de memoria y hay que pedirla otra vez).
local function ready(text: string): AudioTextToSpeech?
	local tts = cache[text]
	if tts and not tts.IsLoaded then
		cache[text] = nil
		tts:Destroy()
		return nil
	end
	return tts
end

local function play(tts: AudioTextToSpeech)
	for _, other in cache do
		if other ~= tts and other.IsPlaying then
			other:Pause() -- sale otra bola mientras decía la anterior
		end
	end
	tts.Volume = 1.3 * (if typeof(settings().sfx) == "number" then settings().sfx else 0.75)
	tts.TimePosition = 0
	tts:Play()
end

-- Pide la frase a Roblox, si no la tiene ya ni la está pidiendo y queda cupo. Al llegar, la dice si es la bola de
-- ahora.
local function fetch(text: string)
	if loading[text] or ready(text) or left() <= 0 then
		return
	end
	table.insert(asked, os.clock())
	loading[text] = true
	task.spawn(function()
		local tts = Instance.new("AudioTextToSpeech")
		tts.Text = text
		tts.VoiceId = VOICE
		tts.Parent = holder
		local wire = Instance.new("Wire")
		wire.SourceInstance = tts
		wire.TargetInstance = output
		wire.Parent = tts
		local ok, status = pcall(tts.LoadAsync, tts)
		loading[text] = nil
		if ok and status == Enum.AssetFetchStatus.Success then
			cache[text] = tts
			if saying.text == text and os.clock() - saying.at < STALE then
				play(tts)
			end
		else
			tts:Destroy()
		end
	end)
end

local function speak(text: string)
	saying.text, saying.at = text, os.clock()
	local tts = ready(text)
	if tts then
		play(tts)
	else
		fetch(text)
	end
end

-- Cada bola nueva de la partida de tu lobby (al entrar a mitad de partida no se cantan las que ya salieron).
local folder: Instance? = nil
local connection: RBXScriptConnection? = nil
local function bind()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	local key = player:GetAttribute("Lobby")
	folder = key and state:WaitForChild(key, 5)
	local f = folder
	if not f then
		return
	end
	local function drawn(): { string }
		local raw = f:GetAttribute("Drawn") or ""
		return if raw == "" then {} else string.split(raw, ",")
	end
	local count = #drawn()
	connection = f:GetAttributeChangedSignal("Drawn"):Connect(function()
		local list = drawn()
		local grew = #list > count
		count = #list
		local mode = Bingo.MODES[f:GetAttribute("Mode") or ""]
		local n = tonumber(list[#list])
		if grew and mode and n and f:GetAttribute("Phase") == "playing" and settings().voice ~= false then
			speak(Bingo.speech(mode, n))
		end
	end)
end
player:GetAttributeChangedSignal("Lobby"):Connect(bind)
bind()

-- Cada medio segundo, la frase de la bola siguiente (si no hay cupo, se vuelve a probar: el cupo se libera solo).
-- Precargar otras frases no ayuda: el cupo que gastaran le faltaría a las bolas que vienen.
while true do
	task.wait(0.5)
	local f = folder
	local mode = f and Bingo.MODES[f:GetAttribute("Mode") or ""]
	local upcoming = f and f:GetAttribute("Upcoming")
	if mode and typeof(upcoming) == "number" and settings().voice ~= false then
		fetch(Bingo.speech(mode, upcoming))
	end
end

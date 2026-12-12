-- El cantor: dice en voz alta cada bola que sale en tu lobby y, cuando alguien canta una etapa, lo que cantó
-- («¡LÍNEA!», «¡BINGO!»…), para que nadie se pierda que ya la cantaron. Se apaga en AJUSTES («CANTOR CON VOZ»,
-- settings.voice) y suena con el volumen de los efectos.
-- La voz es la de español de Roblox (VoiceId 101) grabada de antemano como audios del juego (Voces.luau), así que
-- suena siempre y enseguida. En el americano se dicen dos audios seguidos: la letra y el número («B», «12»).
-- Si un audio no carga (por ejemplo, si lo retirara la moderación), esa frase se genera al jugar con
-- AudioTextToSpeech, que Roblox limita a unas 6 frases nuevas por minuto y jugador: cada una se pide una sola vez.
-- Quien no tiene Roblox en español lo oye en su idioma: sus frases se generan todas así, con AutoLocalize (Roblox las
-- traduce y elige la voz de su idioma). Con el cupo, en su primera partida alguna bola se queda sin decir; las que ya
-- se dijeron suenan enseguida.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Bingo = require(ReplicatedStorage.Shared.Bingo)
local Ui = require(script.Parent.Ui)
local Voces = require(script.Parent.Voces)

local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("LobbyState")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local VOICE = "101" -- español, voz masculina: la misma con la que se grabaron los audios
local BUDGET = 6 -- frases generadas por minuto: lo que Roblox da por jugador
local STALE = 2.5 -- s: si la frase de una bola tarda más en estar lista, esa bola ya no se dice
local CALL_GAP = 1.2 -- s: dos cantos casi a la vez (empate) se oyen una sola vez

local holder = Instance.new("Folder")
holder.Name = "Cantor"
holder.Parent = SoundService
local output = Instance.new("AudioDeviceOutput")
output.Parent = holder

local function settings()
	local p = Ui.profile()
	return p and p.settings or {}
end

local function spanish(): boolean
	return string.sub(player.LocaleId, 1, 2) == "es"
end

local function volume(): number
	local sfx = settings().sfx
	return 1.3 * (if typeof(sfx) == "number" then sfx else 0.75)
end

local function connect(source: Instance)
	local wire = Instance.new("Wire")
	wire.SourceInstance = source
	wire.TargetInstance = output
	wire.Parent = source
end

-- Audios grabados: uno por frase; cada uno carga la primera vez que hace falta (la bola siguiente, antes de salir).
local recordings: { [string]: AudioPlayer } = {}
local function recorded(text: string): AudioPlayer?
	local id = Voces[text]
	if not id then
		return nil
	end
	local audio = recordings[text]
	if not audio then
		audio = Instance.new("AudioPlayer")
		audio.Asset = "rbxassetid://" .. id
		audio.Parent = holder
		connect(audio)
		recordings[text] = audio
	end
	return audio
end

-- Los audios de una frase («B, 12» son dos), o nil si alguna parte no está grabada (o si no juega en español).
local function prepare(text: string): { AudioPlayer }?
	if not spanish() then
		return nil
	end
	local list = {}
	for _, part in string.split(text, ", ") do
		local audio = recorded(part)
		if not audio then
			return nil
		end
		table.insert(list, audio)
	end
	return list
end

-- Frases generadas al jugar (solo las que no tienen audio grabado).
local cache: { [string]: AudioTextToSpeech } = {}
local loading: { [string]: boolean } = {}
local asked: { number } = {} -- cuándo se pidió cada frase nueva (último minuto)
local saying = { text = "", at = 0, turn = 0 } -- lo que se está diciendo: una frase nueva corta la anterior

local function stopAll()
	for _, audio in recordings do
		if audio.IsPlaying then
			audio:Stop()
		end
	end
	for _, tts in cache do
		if tts.IsPlaying then
			tts:Pause()
		end
	end
end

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

local function playGenerated(tts: AudioTextToSpeech)
	stopAll()
	tts.Volume = volume()
	tts.TimePosition = 0
	tts:Play()
end

-- Pide la frase a Roblox, si no la tiene ya ni la está pidiendo y queda cupo. Al llegar, la dice si aún toca.
local function fetch(text: string)
	if loading[text] or ready(text) or left() <= 0 then
		return
	end
	table.insert(asked, os.clock())
	loading[text] = true
	task.spawn(function()
		local tts = Instance.new("AudioTextToSpeech")
		tts.Text = if text == "6" then "seis" else text -- medido: «6» suelto no carga (Roblox lo rechaza); «seis», sí
		tts.VoiceId = VOICE
		tts.AutoLocalize = not spanish() -- en español, como los audios grabados; si no, traducida a su idioma
		tts.Parent = holder
		connect(tts)
		local ok, status = pcall(tts.LoadAsync, tts)
		loading[text] = nil
		if ok and status == Enum.AssetFetchStatus.Success then
			cache[text] = tts
			if saying.text == text and os.clock() - saying.at < STALE then
				playGenerated(tts)
			end
		else
			tts:Destroy()
		end
	end)
end

local function generated(text: string)
	local tts = ready(text)
	if tts then
		playGenerated(tts)
	else
		fetch(text)
	end
end

-- Dice la frase: con sus audios grabados, uno detrás de otro; si alguno no carga a tiempo, generada.
local function say(text: string)
	saying.turn += 1
	local turn = saying.turn
	saying.text, saying.at = text, os.clock()
	stopAll()
	local list = prepare(text)
	if not list then
		generated(text)
		return
	end
	task.spawn(function()
		for _, audio in list do
			while not audio.IsReady and os.clock() - saying.at < STALE and turn == saying.turn do
				task.wait(0.05)
			end
			if turn ~= saying.turn then
				return
			elseif not audio.IsReady then
				generated(text)
				return
			end
			local done = false
			local ended = audio.Ended:Connect(function()
				done = true
			end)
			audio.Volume = volume()
			audio.TimePosition = 0
			audio:Play()
			local limit = os.clock() + audio.TimeLength + 0.5
			while not done and turn == saying.turn and os.clock() < limit do
				task.wait()
			end
			ended:Disconnect()
		end
	end)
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
			say(Bingo.speech(mode, n))
		end
	end)
end
player:GetAttributeChangedSignal("Lobby"):Connect(bind)
bind()

-- Alguien de tu lobby cantó una etapa (también tú): se oye lo que cantó.
local lastCall = { text = "", at = 0 }
if spanish() then
	for _, mode in Bingo.MODES do
		for stage in mode.stages do
			recorded(Bingo.callText(mode, stage)) -- cargados desde el principio: suenan en cuanto alguien canta
		end
	end
end
Remotes.Winner.OnClientEvent:Connect(function(news)
	if typeof(news) ~= "table" or typeof(news.call) ~= "string" or settings().voice == false then
		return
	end
	if news.call == lastCall.text and os.clock() - lastCall.at < CALL_GAP then
		return
	end
	lastCall.text, lastCall.at = news.call, os.clock()
	say(news.call)
end)

-- Cada medio segundo se prepara la frase de la bola siguiente: su audio empieza a cargar (o, si no está grabada,
-- se pide a Roblox; si no queda cupo, se vuelve a probar: el cupo se libera solo).
while true do
	task.wait(0.5)
	local f = folder
	local mode = f and Bingo.MODES[f:GetAttribute("Mode") or ""]
	local upcoming = f and f:GetAttribute("Upcoming")
	if mode and typeof(upcoming) == "number" and settings().voice ~= false then
		local text = Bingo.speech(mode, upcoming)
		if not prepare(text) then
			fetch(text)
		end
	end
end

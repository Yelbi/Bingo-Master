-- El cantor: dice en voz alta cada bola que sale en tu lobby, con la voz en español de Roblox (texto a voz:
-- AudioTextToSpeech → Wire → AudioDeviceOutput). Se apaga en AJUSTES («CANTOR CON VOZ», settings.voice) y suena
-- con el volumen de los efectos.
-- Roblox limita las voces generadas a unas 6 por minuto y jugador: cada frase se genera una sola vez y se guarda
-- para las siguientes bolas iguales; si se pasa del cupo, esa bola no se dice (la siguiente vez que salga, sí).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Bingo = require(ReplicatedStorage.Shared.Bingo)
local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("LobbyState")

local VOICE = "101" -- español, voz masculina (lista de voces: create.roblox.com/docs/audio/objects)
local BUDGET = 5 -- frases nuevas por minuto (un poco menos que las 6 de Roblox, que lo cuenta para todo el juego)
local STALE = 3 -- s: una frase que tarda más en llegar ya no es la bola de ahora

local holder = Instance.new("Folder")
holder.Name = "Cantor"
holder.Parent = SoundService
local output = Instance.new("AudioDeviceOutput")
output.Parent = holder

local cache: { [string]: AudioTextToSpeech } = {}
local loading: { [string]: boolean } = {}
local asked: { number } = {} -- cuándo se pidió cada frase nueva (último minuto)
local latest = "" -- lo que hay que decir ahora

local function settings()
	local p = Ui.profile()
	return p and p.settings or {}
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

local function speak(text: string)
	latest = text
	local tts = cache[text]
	if tts and tts.IsLoaded then
		play(tts)
		return
	elseif tts then
		cache[text] = nil -- Roblox la descargó por falta de memoria: se pide otra vez
		tts:Destroy()
	end
	local now = os.clock()
	while asked[1] and now - asked[1] > 60 do
		table.remove(asked, 1)
	end
	if loading[text] or #asked >= BUDGET then
		return
	end
	table.insert(asked, now)
	loading[text] = true
	tts = Instance.new("AudioTextToSpeech")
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
		if latest == text and os.clock() - now < STALE then
			play(tts)
		end
	else
		tts:Destroy()
	end
end

-- Cada bola nueva de la partida de tu lobby (al entrar a mitad de partida no se cantan las que ya salieron).
local connection: RBXScriptConnection? = nil
local function bind()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	local key = player:GetAttribute("Lobby")
	local folder = key and state:WaitForChild(key, 5)
	if not folder then
		return
	end
	local function drawn(): { string }
		local raw = folder:GetAttribute("Drawn") or ""
		return if raw == "" then {} else string.split(raw, ",")
	end
	local count = #drawn()
	connection = folder:GetAttributeChangedSignal("Drawn"):Connect(function()
		local list = drawn()
		local grew = #list > count
		count = #list
		local mode = Bingo.MODES[folder:GetAttribute("Mode") or ""]
		local n = tonumber(list[#list])
		if grew and mode and n and folder:GetAttribute("Phase") == "playing" and settings().voice ~= false then
			task.spawn(speak, Bingo.speech(mode, n))
		end
	end)
end
player:GetAttributeChangedSignal("Lobby"):Connect(bind)
bind()

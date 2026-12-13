-- Sonidos y música. Todos son de Roblox o de su biblioteca con licencia (APM), así que valen en cualquier juego.
-- Con la Audio API: cada sonido es un AudioPlayer que va por un cable (Wire) a su fader, Efectos o Musica (con el
-- volumen de los ajustes del perfil), y de ahí a los altavoces (AudioDeviceOutput). Loading espera a que carguen.

local SoundService = game:GetService("SoundService")
local Ui = require(script.Parent.Ui)

local Audio = {}

local IDS = {
	click = 15675059323, -- Roblox_UI_Bright_Click
	mark = 15675032796, -- Roblox_UI_Small_Click
	pop = 15675055424, -- Roblox_UI_Cute_Pop: sale una bola
	win = 15675043410, -- Roblox_UI_Tonal_Stinger: ganas una etapa
	notify = 15675085146, -- Roblox_UI_Indicator
	error = 15675075163, -- Roblox_UI_Delete
	open = 15674975792, -- Roblox_UI_Whoosh_03
	bingo = 9038514384, -- APM «Halfway to Rio (sting b)»: ganas la partida
}
local MUSIC = 15675069601 -- Roblox_UI_Loop_Calm_Music

local output = Instance.new("AudioDeviceOutput")
output.Name = "Altavoces"
output.Parent = SoundService

local function connect(source: Instance, target: Instance)
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = source, target
	wire.Parent = source
end

local function fader(name: string): AudioFader
	local f = Instance.new("AudioFader")
	f.Name = name
	f.Parent = SoundService
	connect(f, output)
	return f
end
local effects, musicGroup = fader("Efectos"), fader("Musica")

local function audioPlayer(name: string, id: number, volume: number, group: AudioFader): AudioPlayer
	local audio = Instance.new("AudioPlayer")
	audio.Name = name
	audio.Asset = "rbxassetid://" .. id
	audio.Volume = volume
	audio.Parent = group
	connect(audio, group)
	return audio
end

local sounds = {}
for name, id in IDS do
	sounds[name] = audioPlayer(name, id, if name == "bingo" then 0.8 else 0.55, effects)
end
local music = audioPlayer("Musica", MUSIC, 0.35, musicGroup)
music.Looping = true

function Audio.play(name: string)
	local s = sounds[name]
	if s then
		s.TimePosition = 0 -- desde el principio, aunque aún estuviera sonando
		s:Play()
	end
end

Ui.onProfile(function(profile)
	local s = profile.settings or {}
	effects.Volume = s.sfx or 0.75
	musicGroup.Volume = s.music or 0.5
	if musicGroup.Volume > 0 and not music.IsPlaying then
		music:Play()
	elseif musicGroup.Volume == 0 and music.IsPlaying then
		music:Stop()
	end
end)

return Audio

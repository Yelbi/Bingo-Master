-- Sonidos y música. Todos son de Roblox o de su biblioteca con licencia (APM), así que valen en cualquier juego.
-- Los volúmenes salen de los ajustes del perfil.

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

local effects = Instance.new("SoundGroup")
effects.Name = "Efectos"
effects.Parent = SoundService
local musicGroup = Instance.new("SoundGroup")
musicGroup.Name = "Musica"
musicGroup.Parent = SoundService

local sounds = {}
Audio.ids = {}
for name, id in IDS do
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = "rbxassetid://" .. id
	s.Volume = if name == "bingo" then 0.8 else 0.55
	s.SoundGroup = effects
	s.Parent = effects
	sounds[name] = s
	table.insert(Audio.ids, s)
end
local music = Instance.new("Sound")
music.Name = "Musica"
music.SoundId = "rbxassetid://" .. MUSIC
music.Looped = true
music.Volume = 0.35
music.SoundGroup = musicGroup
music.Parent = musicGroup
table.insert(Audio.ids, music)

function Audio.play(name: string)
	local s = sounds[name]
	if s then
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

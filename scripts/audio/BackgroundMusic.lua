local BackgroundMusic = {}

local MUSIC_RESOURCE = "audio/sonican-sneaky-jazz-curious-loop-527153.mp3"

---@type Scene|nil
local scene_ = nil
---@type SoundSource|nil
local source_ = nil
---@type Sound|nil
local sound_ = nil
local volume_ = 0.65

local function ClampVolume(value)
    return math.max(0, math.min(1, tonumber(value) or 0.65))
end

function BackgroundMusic.Start(volume)
    volume_ = ClampVolume(volume)
    if source_ then
        source_.gain = volume_
        return true
    end

    sound_ = cache:GetResource("Sound", MUSIC_RESOURCE)
    if not sound_ then
        print("[BackgroundMusic] missing resource: " .. MUSIC_RESOURCE)
        return false
    end
    sound_.looped = true

    scene_ = Scene()
    local node = scene_:CreateChild("MainFlowBackgroundMusic")
    source_ = node:CreateComponent("SoundSource")
    source_.soundType = SOUND_MUSIC
    source_.gain = volume_
    source_:Play(sound_)
    print("[BackgroundMusic] main-flow music started")
    return true
end

function BackgroundMusic.SetVolume(volume)
    volume_ = ClampVolume(volume)
    if source_ then source_.gain = volume_ end
end

function BackgroundMusic.Stop()
    if source_ then source_:Stop() end
    source_ = nil
    sound_ = nil
    if scene_ then scene_:Dispose() end
    scene_ = nil
end

function BackgroundMusic.IsPlaying()
    return source_ ~= nil
end

return BackgroundMusic

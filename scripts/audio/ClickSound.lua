local ClickSound = {}

local SOUND_RESOURCE = "audio/mixkit-modern-technology-select-3124.wav"

---@type Scene|nil
local scene_ = nil
---@type SoundSource|nil
local source_ = nil
---@type Sound|nil
local sound_ = nil
local enabled_ = true
local lastPlayAt_ = -1

function ClickSound.Start(enabled)
    enabled_ = enabled ~= false
    if source_ then return true end
    sound_ = cache:GetResource("Sound", SOUND_RESOURCE)
    if not sound_ then
        print("[ClickSound] missing resource: " .. SOUND_RESOURCE)
        return false
    end
    scene_ = Scene()
    local node = scene_:CreateChild("GlobalClickSound")
    source_ = node:CreateComponent("SoundSource")
    source_.soundType = SOUND_EFFECT
    source_.gain = 0.65
    print("[ClickSound] ready")
    return true
end

function ClickSound.SetEnabled(enabled)
    enabled_ = enabled ~= false
    if not enabled_ and source_ then source_:Stop() end
end

function ClickSound.IsEnabled()
    return enabled_
end

function ClickSound.Play()
    if not enabled_ or not source_ or not sound_ then return false end
    local now = os.clock()
    if lastPlayAt_ >= 0 and now - lastPlayAt_ < 0.045 then return false end
    lastPlayAt_ = now
    source_:Play(sound_)
    return true
end

function ClickSound.Stop()
    if source_ then source_:Stop() end
    source_ = nil
    sound_ = nil
    if scene_ then scene_:Dispose() end
    scene_ = nil
    lastPlayAt_ = -1
end

return ClickSound

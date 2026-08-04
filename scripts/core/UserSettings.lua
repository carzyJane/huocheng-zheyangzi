local UserSettings = {}

local SETTINGS_FILE = "life_archive_settings.json"
local DEFAULT_MUSIC_VOLUME = 0.65
local DEFAULT_SOUND_ENABLED = true

local function ClampVolume(value)
    value = tonumber(value) or DEFAULT_MUSIC_VOLUME
    return math.max(0, math.min(1, value))
end

function UserSettings.Load()
    local settings = {
        musicVolume = DEFAULT_MUSIC_VOLUME,
        soundEnabled = DEFAULT_SOUND_ENABLED,
    }
    if not fileSystem:FileExists(SETTINGS_FILE) then return settings end

    local file = File(SETTINGS_FILE, FILE_READ)
    if not file:IsOpen() then
        print("[UserSettings] settings file cannot be opened")
        return settings
    end
    local raw = file:ReadString()
    file:Close()

    local ok, saved = pcall(cjson.decode, raw)
    if ok and type(saved) == "table" then
        settings.musicVolume = ClampVolume(saved.musicVolume)
        settings.soundEnabled = saved.soundEnabled ~= false
    else
        print("[UserSettings] invalid settings data; defaults restored")
    end
    return settings
end

function UserSettings.Save(settings)
    settings = settings or {}
    local data = {
        musicVolume = ClampVolume(settings.musicVolume),
        soundEnabled = settings.soundEnabled ~= false,
    }
    local ok, encoded = pcall(cjson.encode, data)
    if not ok then return false end

    local file = File(SETTINGS_FILE, FILE_WRITE)
    if not file:IsOpen() then return false end
    file:WriteString(encoded)
    file:Close()
    return true
end

function UserSettings.GetMusicVolume(settings)
    return ClampVolume(settings and settings.musicVolume)
end

function UserSettings.SetMusicVolume(settings, value)
    settings = settings or {}
    settings.musicVolume = ClampVolume(value)
    return settings.musicVolume
end

function UserSettings.GetSoundEnabled(settings)
    return not settings or settings.soundEnabled ~= false
end

function UserSettings.SetSoundEnabled(settings, enabled)
    settings = settings or {}
    settings.soundEnabled = enabled ~= false
    return settings.soundEnabled
end

return UserSettings

local SaveSystem = {}

local SAVE_VERSION = 1
local SAVE_FILE = "life_archive_save.json"

function SaveSystem.GetLastModifiedTime()
    if not fileSystem:FileExists(SAVE_FILE) then return nil end
    local modifiedAt = fileSystem:GetLastModifiedTime(SAVE_FILE)
    if not modifiedAt or modifiedAt <= 0 then return nil end
    return modifiedAt
end

function SaveSystem.Load()
    if not fileSystem:FileExists(SAVE_FILE) then
        print("[SaveSystem] no local save")
        return nil
    end

    local file = File(SAVE_FILE, FILE_READ)
    if not file:IsOpen() then
        print("[SaveSystem] save exists but cannot be opened")
        return nil
    end

    local raw = file:ReadString()
    file:Close()

    local ok, data = pcall(cjson.decode, raw)
    if not ok or type(data) ~= "table" then
        print("[SaveSystem] invalid save data")
        return nil
    end

    if data.saveVersion ~= SAVE_VERSION then
        print("[SaveSystem] unsupported save version: " .. tostring(data.saveVersion))
        return nil
    end

    print("[SaveSystem] save loaded")
    return data
end

function SaveSystem.Save(state)
    state.saveVersion = SAVE_VERSION

    local ok, encoded = pcall(cjson.encode, state)
    if not ok then
        print("[SaveSystem] encode failed")
        return false
    end

    local file = File(SAVE_FILE, FILE_WRITE)
    if not file:IsOpen() then
        print("[SaveSystem] cannot open save for writing")
        return false
    end

    file:WriteString(encoded)
    file:Close()
    print("[SaveSystem] save written")
    return true
end

function SaveSystem.Reset()
    local file = File(SAVE_FILE, FILE_WRITE)
    if not file:IsOpen() then
        print("[SaveSystem] cannot reset save")
        return false
    end
    file:WriteString(cjson.encode({ saveVersion = SAVE_VERSION }))
    file:Close()
    print("[SaveSystem] save reset")
    return true
end

return SaveSystem

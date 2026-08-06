local SaveSystem = {}
local ProgressDiagnostics = require("core.ProgressDiagnostics")

local SAVE_VERSION = 1
local LEGACY_SAVE_FILE = "life_archive_save.json"
local SLOT_COUNT = 3
local activeSlot_ = 1

SaveSystem.SlotCount = SLOT_COUNT

local function NormalizeSlot(slotId)
    slotId = math.floor(tonumber(slotId) or activeSlot_ or 1)
    if slotId < 1 or slotId > SLOT_COUNT then return nil end
    return slotId
end

local function SlotFile(slotId)
    return string.format("life_archive_save_%02d.json", slotId)
end

local function ReadFile(path, quiet)
    if not fileSystem:FileExists(path) then return nil end
    local file = File(path, FILE_READ)
    if not file:IsOpen() then
        if not quiet then print("[SaveSystem] save exists but cannot be opened: " .. path) end
        return nil
    end
    local raw = file:ReadString()
    file:Close()
    local ok, data = pcall(cjson.decode, raw)
    if not ok or type(data) ~= "table" or data.saveVersion ~= SAVE_VERSION
        or data.initialized ~= true then
        if not quiet then print("[SaveSystem] invalid save data: " .. path) end
        return nil
    end
    return data
end

local function WriteFile(path, state)
    state.saveVersion = SAVE_VERSION
    local ok, encoded = pcall(cjson.encode, state)
    if not ok then
        print("[SaveSystem] encode failed")
        return false
    end
    local file = File(path, FILE_WRITE)
    if not file:IsOpen() then
        print("[SaveSystem] cannot open save for writing: " .. path)
        return false
    end
    file:WriteString(encoded)
    file:Close()
    return true
end

local function EnsureLegacyMigrated()
    local firstSlotFile = SlotFile(1)
    if fileSystem:FileExists(firstSlotFile) then return end
    local legacy = ReadFile(LEGACY_SAVE_FILE, true)
    if not legacy then return end
    if WriteFile(firstSlotFile, legacy) then
        print("[SaveSystem] migrated legacy save into slot 01")
    end
end

function SaveSystem.SetActiveSlot(slotId)
    local normalized = NormalizeSlot(slotId)
    if not normalized then return false end
    activeSlot_ = normalized
    print(string.format("[SaveSystem] active slot set to %02d", normalized))
    return true
end

function SaveSystem.GetActiveSlot()
    return activeSlot_
end

function SaveSystem.GetLastModifiedTime(slotId)
    EnsureLegacyMigrated()
    local normalized = NormalizeSlot(slotId)
    if not normalized then return nil end
    local path = SlotFile(normalized)
    if not fileSystem:FileExists(path) then return nil end
    local modifiedAt = fileSystem:GetLastModifiedTime(path)
    if not modifiedAt or modifiedAt <= 0 then return nil end
    return modifiedAt
end

function SaveSystem.Load(slotId)
    EnsureLegacyMigrated()
    local normalized = NormalizeSlot(slotId)
    if not normalized then return nil end
    local data = ReadFile(SlotFile(normalized), false)
    if not data then
        print(string.format("[SaveSystem] no valid save in slot %02d", normalized))
        return nil
    end
    activeSlot_ = normalized
    print(string.format("[SaveSystem] slot %02d loaded", normalized))
    ProgressDiagnostics.Log(data, normalized)
    return data
end

function SaveSystem.Save(state, slotId)
    local normalized = NormalizeSlot(slotId)
    if not normalized then return false end
    if not WriteFile(SlotFile(normalized), state) then return false end
    activeSlot_ = normalized
    print(string.format("[SaveSystem] slot %02d written", normalized))
    return true
end

function SaveSystem.ListSlots()
    EnsureLegacyMigrated()
    local slots = {}
    for slotId = 1, SLOT_COUNT do
        local state = ReadFile(SlotFile(slotId), true)
        table.insert(slots, {
            id = slotId,
            name = string.format("存档 %02d", slotId),
            state = state,
            occupied = state ~= nil,
            modifiedAt = state and SaveSystem.GetLastModifiedTime(slotId) or nil,
        })
    end
    return slots
end

function SaveSystem.GetMostRecentSlot()
    local selected, latest = nil, -1
    for _, slot in ipairs(SaveSystem.ListSlots()) do
        if slot.occupied and (slot.modifiedAt or 0) > latest then
            selected, latest = slot.id, slot.modifiedAt or 0
        end
    end
    return selected
end

function SaveSystem.GetFirstEmptySlot()
    for _, slot in ipairs(SaveSystem.ListSlots()) do
        if not slot.occupied then return slot.id end
    end
    return nil
end

function SaveSystem.Reset(slotId)
    local normalized = NormalizeSlot(slotId)
    if not normalized then return false end
    local path = SlotFile(normalized)
    if fileSystem:FileExists(path) and not fileSystem:Delete(path) then
        print(string.format("[SaveSystem] cannot delete slot %02d", normalized))
        return false
    end
    -- Slot 01 may have originated from the legacy single-save file. Remove the
    -- migrated source as well, otherwise EnsureLegacyMigrated would recreate
    -- the just-deleted slot on the next title render.
    if normalized == 1 and fileSystem:FileExists(LEGACY_SAVE_FILE)
        and not fileSystem:Delete(LEGACY_SAVE_FILE) then
        print("[SaveSystem] cannot delete legacy save while clearing slot 01")
        return false
    end
    print(string.format("[SaveSystem] slot %02d deleted", normalized))
    return true
end

return SaveSystem

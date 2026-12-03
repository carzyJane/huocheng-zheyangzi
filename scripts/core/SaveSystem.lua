local SaveSystem = {}
local ProgressDiagnostics = require("core.ProgressDiagnostics")
local SaveCodec = require("core.SaveCodec")
local SaveSummary = require("core.SaveSummary")

local SAVE_VERSION = 1
local LEGACY_SAVE_FILE = "life_archive_save.json"
local SLOT_COUNT = 3
local TEMP_SUFFIX = ".tmp"
local BACKUP_SUFFIX = ".bak"
local ROLLBACK_SUFFIX = ".rollback"
local activeSlot_ = 1
---@type fun(path: string): integer|nil
local LastModifiedTime = nil

SaveSystem.SlotCount = SLOT_COUNT

local function NormalizeSlot(slotId)
    slotId = math.floor(tonumber(slotId) or activeSlot_ or 1)
    if slotId < 1 or slotId > SLOT_COUNT then return nil end
    return slotId
end

local function SlotFile(slotId)
    return string.format("life_archive_save_%02d.json", slotId)
end

local function SummaryFile(path)
    local stem = path:match("^(.*)%.json$") or path
    return stem .. ".summary.json"
end

local function DisposeFile(file)
    local ok, failure = pcall(function() file:Dispose() end)
    if not ok then print("[SaveSystem] file dispose failed: " .. tostring(failure)) end
end

local function DecodeSave(raw)
    if type(raw) ~= "string" or raw == "" then return nil, "empty file" end
    local decodeOk, data = pcall(cjson.decode, raw)
    if not decodeOk or type(data) ~= "table" then return nil, "JSON decode failed" end
    if data.saveVersion ~= SAVE_VERSION then return nil, "unsupported save version" end
    if data.initialized ~= true then return nil, "save is not initialized" end

    local restoreOk, restored, restoreFailure = pcall(SaveCodec.Restore, data)
    if not restoreOk then return nil, tostring(restored) end
    if not restored then
        return nil, tostring(restoreFailure or "persistence restore failed")
    end
    return restored, nil
end

local function ReadFile(path, quiet)
    if not fileSystem:FileExists(path) then return nil, "missing" end
    local file = File(path, FILE_READ)
    if not file:IsOpen() then
        DisposeFile(file)
        if not quiet then print("[SaveSystem] save exists but cannot be opened: " .. path) end
        return nil, "open failed"
    end

    local readOk, raw = pcall(function() return file:ReadString() end)
    DisposeFile(file)
    if not readOk then
        if not quiet then print("[SaveSystem] save read failed: " .. path) end
        return nil, tostring(raw)
    end

    local data, failure = DecodeSave(raw)
    if not data and not quiet then
        print(string.format("[SaveSystem] invalid save data: %s (%s)", path, tostring(failure)))
    end
    return data, failure
end

local function ReadSummaryFile(path, archiveModifiedAt)
    if not archiveModifiedAt or not fileSystem:FileExists(path) then return nil end
    local file = File(path, FILE_READ)
    if not file:IsOpen() then
        DisposeFile(file)
        return nil
    end
    local readOk, raw = pcall(function() return file:ReadString() end)
    DisposeFile(file)
    if not readOk or type(raw) ~= "string" then return nil end
    local decodeOk, summary = pcall(cjson.decode, raw)
    if not decodeOk
        or not SaveSummary.Validate(summary, archiveModifiedAt, SAVE_VERSION) then
        return nil
    end
    return summary
end

local function DeleteIfExists(path, quiet)
    if not fileSystem:FileExists(path) then return true end
    if fileSystem:Delete(path) then return true end
    if not quiet then print("[SaveSystem] cannot delete file: " .. path) end
    return false
end

local function WriteEncodedFile(path, encoded)
    local file = File(path, FILE_WRITE)
    if not file:IsOpen() then
        DisposeFile(file)
        print("[SaveSystem] cannot open save for writing: " .. path)
        return false
    end

    local callOk, writeOk = pcall(function()
        local written = file:WriteString(encoded)
        file:Flush()
        return written
    end)
    DisposeFile(file)
    if not callOk or writeOk ~= true then
        print(string.format(
            "[SaveSystem] write failed: %s (%s)",
            path,
            callOk and "incomplete write" or tostring(writeOk)
        ))
        return false
    end
    return true
end

-- Rename-over-existing is atomic on platforms that support it. The fallback
-- keeps the old destination in a rollback file until the validated source has
-- reached its final name.
local function ReplaceFile(sourcePath, destinationPath)
    local rollbackPath = destinationPath .. ROLLBACK_SUFFIX
    if fileSystem:Rename(sourcePath, destinationPath) then
        DeleteIfExists(rollbackPath, true)
        return true
    end
    if not fileSystem:FileExists(sourcePath) then return false end

    if not fileSystem:FileExists(destinationPath) then
        print(string.format(
            "[SaveSystem] cannot promote %s to %s",
            sourcePath,
            destinationPath
        ))
        return false
    end
    if not DeleteIfExists(rollbackPath, false) then return false end
    if not fileSystem:Rename(destinationPath, rollbackPath) then
        print("[SaveSystem] cannot stage previous file for replacement: " .. destinationPath)
        return false
    end
    if fileSystem:Rename(sourcePath, destinationPath) then
        DeleteIfExists(rollbackPath, true)
        return true
    end

    local restored = fileSystem:Rename(rollbackPath, destinationPath)
    if not restored then
        print("[SaveSystem] CRITICAL: failed to restore previous file: " .. destinationPath)
    end
    print("[SaveSystem] replacement failed: " .. destinationPath)
    return false
end

local function WriteSummaryFile(archivePath, state, archiveModifiedAt)
    archiveModifiedAt = archiveModifiedAt or LastModifiedTime(archivePath)
    if not archiveModifiedAt then return false end
    local summary, buildFailure = SaveSummary.Build(
        state,
        archiveModifiedAt,
        SAVE_VERSION
    )
    if not summary then
        print("[SaveSystem] summary build failed: " .. tostring(buildFailure))
        return false
    end
    local encodeOk, encoded = pcall(cjson.encode, summary)
    if not encodeOk or type(encoded) ~= "string" then
        print("[SaveSystem] summary encode failed: " .. tostring(encoded))
        return false
    end

    local summaryPath = SummaryFile(archivePath)
    local stagingPath = summaryPath .. TEMP_SUFFIX
    if not DeleteIfExists(stagingPath, false)
        or not WriteEncodedFile(stagingPath, encoded)
        or not ReadSummaryFile(stagingPath, archiveModifiedAt)
        or not ReplaceFile(stagingPath, summaryPath) then
        DeleteIfExists(stagingPath, true)
        print("[SaveSystem] summary write failed: " .. summaryPath)
        return false
    end
    return true
end

local function PreserveCurrentAsBackup(path)
    if not fileSystem:FileExists(path) then return true end
    if not ReadFile(path, true) then
        -- Never overwrite a known-good backup with a corrupt current file.
        return true
    end

    local backupPath = path .. BACKUP_SUFFIX
    local stagingPath = backupPath .. TEMP_SUFFIX
    if not DeleteIfExists(stagingPath, false) then return false end
    if not fileSystem:Copy(path, stagingPath) then
        print("[SaveSystem] cannot stage save backup: " .. path)
        return false
    end
    if not ReadFile(stagingPath, true) then
        DeleteIfExists(stagingPath, true)
        print("[SaveSystem] staged save backup did not validate: " .. path)
        return false
    end
    if not ReplaceFile(stagingPath, backupPath) then
        print("[SaveSystem] cannot update save backup: " .. backupPath)
        return false
    end
    return true
end

local function RestoreBackupToFinal(path)
    local backupPath = path .. BACKUP_SUFFIX
    local backupData = ReadFile(backupPath, true)
    if not backupData then return nil, nil end
    local backupModifiedAt = fileSystem:GetLastModifiedTime(backupPath)

    local stagingPath = path .. TEMP_SUFFIX
    if DeleteIfExists(stagingPath, false)
        and fileSystem:Copy(backupPath, stagingPath)
        and ReadFile(stagingPath, true)
        and DeleteIfExists(SummaryFile(path), false)
        and ReplaceFile(stagingPath, path)
        and ReadFile(path, true) then
        if backupModifiedAt and backupModifiedAt > 0 then
            fileSystem:SetLastModifiedTime(path, backupModifiedAt)
        end
        print("[SaveSystem] restored save from backup: " .. path)
        return backupData, path
    end

    DeleteIfExists(stagingPath, true)
    print("[SaveSystem] backup is valid but automatic repair failed: " .. path)
    return backupData, backupPath
end

local function ReadRecoverableFile(path, quiet)
    local data = ReadFile(path, true)
    if data then return data, path end

    local backupData, sourcePath = RestoreBackupToFinal(path)
    if backupData then return backupData, sourcePath end
    if not quiet then
        print("[SaveSystem] no valid current or backup save: " .. path)
    end
    return nil, nil
end

local function WriteAtomic(path, state)
    if type(state) ~= "table" or state.initialized ~= true then
        print("[SaveSystem] rejected uninitialized save state")
        return false
    end

    local codecOk, dto, codecFailure = pcall(SaveCodec.ToPersistence, state, SAVE_VERSION)
    if not codecOk then
        print("[SaveSystem] persistence conversion failed: " .. tostring(dto))
        return false
    end
    if not dto then
        print("[SaveSystem] persistence conversion failed: " .. tostring(codecFailure))
        return false
    end
    local encodeOk, encoded = pcall(cjson.encode, dto)
    if not encodeOk or type(encoded) ~= "string" then
        print("[SaveSystem] encode failed: " .. tostring(encoded))
        return false
    end

    local stagingPath = path .. TEMP_SUFFIX
    if not DeleteIfExists(stagingPath, false) then return false end
    if not WriteEncodedFile(stagingPath, encoded) then
        DeleteIfExists(stagingPath, true)
        return false
    end
    if not ReadFile(stagingPath, true) then
        DeleteIfExists(stagingPath, true)
        print("[SaveSystem] staged save did not pass validation: " .. path)
        return false
    end
    if not PreserveCurrentAsBackup(path) then
        DeleteIfExists(stagingPath, true)
        return false
    end
    -- Invalidate the rebuildable sidecar before replacing the archive. File
    -- timestamps may have one-second precision, so timestamp validation alone
    -- cannot distinguish two saves committed within the same second.
    if not DeleteIfExists(SummaryFile(path), false) then
        DeleteIfExists(stagingPath, true)
        return false
    end
    if not ReplaceFile(stagingPath, path) then return false end
    if not ReadFile(path, true) then
        print("[SaveSystem] promoted save failed final validation: " .. path)
        RestoreBackupToFinal(path)
        return false
    end
    if not WriteSummaryFile(path, state) then
        -- Summary files are rebuildable. The archive is already committed and
        -- must remain successful even if this optional fast path cannot update.
        print("[SaveSystem] archive committed without summary cache: " .. path)
    end
    return true
end

local function EnsureLegacyMigrated()
    local firstSlotFile = SlotFile(1)
    if fileSystem:FileExists(firstSlotFile) then
        local modifiedAt = fileSystem:GetLastModifiedTime(firstSlotFile)
        if ReadSummaryFile(SummaryFile(firstSlotFile), modifiedAt) then return end
        local existing, sourcePath = ReadRecoverableFile(firstSlotFile, true)
        if existing then
            WriteSummaryFile(firstSlotFile, existing, LastModifiedTime(sourcePath))
            return
        end
    elseif fileSystem:FileExists(firstSlotFile .. BACKUP_SUFFIX) then
        local recovered, sourcePath = RestoreBackupToFinal(firstSlotFile)
        if recovered then
            WriteSummaryFile(firstSlotFile, recovered, LastModifiedTime(sourcePath))
            return
        end
    end
    local legacy = ReadFile(LEGACY_SAVE_FILE, true)
    if not legacy then return end
    if WriteAtomic(firstSlotFile, legacy) then
        print("[SaveSystem] migrated legacy save into slot 01")
    end
end

LastModifiedTime = function(path)
    if not path or not fileSystem:FileExists(path) then return nil end
    local modifiedAt = fileSystem:GetLastModifiedTime(path)
    if not modifiedAt or modifiedAt <= 0 then return nil end
    return modifiedAt
end

local function ReadSlotListing(path)
    local archiveModifiedAt = LastModifiedTime(path)
    local summary = ReadSummaryFile(SummaryFile(path), archiveModifiedAt)
    if summary then return summary, path end

    local state, sourcePath = ReadRecoverableFile(path, true)
    if not state then return nil, nil end
    local sourceModifiedAt = LastModifiedTime(sourcePath)
    summary = SaveSummary.Build(state, sourceModifiedAt, SAVE_VERSION)
    if summary and not WriteSummaryFile(path, state, sourceModifiedAt) then
        print("[SaveSystem] listing summary will be rebuilt later: " .. path)
    end
    return summary, sourcePath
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
    local modifiedAt = LastModifiedTime(path)
    if modifiedAt then return modifiedAt end
    local _, sourcePath = RestoreBackupToFinal(path)
    return LastModifiedTime(sourcePath)
end

function SaveSystem.Load(slotId)
    EnsureLegacyMigrated()
    local normalized = NormalizeSlot(slotId)
    if not normalized then return nil end
    local path = SlotFile(normalized)
    local data, sourcePath = ReadRecoverableFile(path, false)
    if not data then
        print(string.format("[SaveSystem] no valid save in slot %02d", normalized))
        return nil
    end
    activeSlot_ = normalized
    local monthEngine = require("simulation.MonthEngine")
    monthEngine.RefreshRevisedContent(data)
    if type(data.preDeathCheckpoint) == "table" then
        monthEngine.RefreshRevisedContent(data.preDeathCheckpoint)
    end
    local sourceModifiedAt = LastModifiedTime(sourcePath)
    if not ReadSummaryFile(SummaryFile(path), sourceModifiedAt) then
        WriteSummaryFile(path, data, sourceModifiedAt)
    end
    print(string.format("[SaveSystem] slot %02d loaded", normalized))
    ProgressDiagnostics.Log(data, normalized)
    return data
end

function SaveSystem.Save(state, slotId)
    local normalized = NormalizeSlot(slotId)
    if not normalized then return false end
    if not WriteAtomic(SlotFile(normalized), state) then return false end
    activeSlot_ = normalized
    print(string.format("[SaveSystem] slot %02d written", normalized))
    return true
end

function SaveSystem.ListSlots()
    EnsureLegacyMigrated()
    local slots = {}
    for slotId = 1, SLOT_COUNT do
        local state, sourcePath = ReadSlotListing(SlotFile(slotId))
        table.insert(slots, {
            id = slotId,
            name = string.format("存档 %02d", slotId),
            state = state,
            occupied = state ~= nil,
            modifiedAt = state and LastModifiedTime(sourcePath) or nil,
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
    local summaryPath = SummaryFile(path)

    -- Delete recovery sources before the final file so an interrupted clear
    -- cannot make a backup resurrect a slot that the player just removed.
    local targets = {}
    if normalized == 1 then table.insert(targets, LEGACY_SAVE_FILE) end
    table.insert(targets, path .. TEMP_SUFFIX)
    table.insert(targets, path .. ROLLBACK_SUFFIX)
    table.insert(targets, path .. BACKUP_SUFFIX .. TEMP_SUFFIX)
    table.insert(targets, path .. BACKUP_SUFFIX .. ROLLBACK_SUFFIX)
    table.insert(targets, path .. BACKUP_SUFFIX)
    table.insert(targets, summaryPath .. TEMP_SUFFIX)
    table.insert(targets, summaryPath .. ROLLBACK_SUFFIX)
    table.insert(targets, summaryPath)
    table.insert(targets, path)
    for _, target in ipairs(targets) do
        if not DeleteIfExists(target, false) then
            print(string.format("[SaveSystem] cannot clear slot %02d", normalized))
            return false
        end
    end

    print(string.format("[SaveSystem] slot %02d deleted", normalized))
    return true
end

return SaveSystem

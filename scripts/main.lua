-- Minimal UrhoX 2D application scaffold.
-- Uses urhox-libs/UI so rendering, input, DPI scaling, and layout are handled
-- consistently across desktop and mobile devices.

local UI = require("urhox-libs/UI")

---@type table|nil
local uiRoot_ = nil

local clickCount_ = 0

local CONFIG = {
    Title = "Gym Maker",
}

function Start()
    graphics.windowTitle = CONFIG.Title

    UI.Init({
        theme = "default-dark",
        fonts = {
            {
                family = "sans",
                weights = {
                    normal = "Fonts/MiSans-Regular.ttf",
                },
            },
        },
        scale = UI.Scale.DEFAULT,
    })

    CreateUI()
    SubscribeToEvent("KeyDown", "HandleKeyDown")

    print("[GymMaker] Application started")
end

function Stop()
    UI.Shutdown()
    uiRoot_ = nil
    print("[GymMaker] Application stopped")
end

function CreateUI()
    uiRoot_ = UI.Panel {
        id = "appRoot",
        width = "100%",
        height = "100%",
        justifyContent = "center",
        alignItems = "center",
        padding = 24,
        backgroundColor = { 15, 23, 42, 255 },
        children = {
            UI.Panel {
                width = "100%",
                maxWidth = 420,
                padding = 28,
                gap = 14,
                alignItems = "center",
                backgroundColor = { 30, 41, 59, 255 },
                borderWidth = 1,
                borderColor = { 71, 85, 105, 255 },
                borderRadius = 18,
                children = {
                    UI.Label {
                        text = "Gym Maker",
                        fontSize = 28,
                        fontColor = { 248, 250, 252, 255 },
                        textAlign = "center",
                    },
                    UI.Label {
                        text = "Minimal framework is running",
                        fontSize = 15,
                        fontColor = { 148, 163, 184, 255 },
                        textAlign = "center",
                    },
                    UI.Label {
                        id = "counterLabel",
                        text = "Clicks: 0",
                        fontSize = 18,
                        fontColor = { 125, 211, 252, 255 },
                        marginTop = 8,
                    },
                    UI.Button {
                        text = "Test interaction",
                        variant = "primary",
                        marginTop = 4,
                        onClick = function(self)
                            IncrementCounter()
                        end,
                    },
                    UI.Label {
                        text = "Press Space to test with the keyboard",
                        fontSize = 12,
                        fontColor = { 100, 116, 139, 255 },
                        textAlign = "center",
                    },
                },
            },
        },
    }

    UI.SetRoot(uiRoot_)
end

function IncrementCounter()
    clickCount_ = clickCount_ + 1

    if not uiRoot_ then
        return
    end

    local counterLabel = uiRoot_:FindById("counterLabel")
    if counterLabel then
        counterLabel:SetText("Clicks: " .. tostring(clickCount_))
    end

    print("[GymMaker] Interaction count: " .. tostring(clickCount_))
end

---@param eventType string
---@param eventData KeyDownEventData
function HandleKeyDown(eventType, eventData)
    local key = eventData:GetInt("Key")
    if key == KEY_SPACE then
        IncrementCounter()
    end
end

local UI = require("urhox-libs/UI")
local App = require("App")
local GameUITheme = require("ui.GameUITheme")
local GameMeta = require("data.GameMeta")
local ClickSound = require("audio.ClickSound")

function Start()
    graphics.windowTitle = GameMeta.Name

    UI.Init({
        theme = GameUITheme,
        fonts = {
            {
                family = "sans",
                weights = {
                    normal = "fonts/fusion-pixel-12px-monospaced-sc-latin-400-normal.ttf",
                },
            },
        },
        scale = UI.Scale.DEFAULT,
    })

    math.randomseed(os.time())
    App.Start()
    SubscribeToEvent("Update", "HandleAppDeferredUpdate")
    SubscribeToEvent("MouseButtonDown", "HandleClickSoundMouseDown")
    SubscribeToEvent("TouchBegin", "HandleClickSoundTouchBegin")
    print("[活成这个样子] application started")
end

function HandleClickSoundMouseDown(eventType, eventData)
    if eventData:GetInt("Button") ~= MOUSEB_LEFT then return end
    PlayClickSoundAt(eventData:GetInt("X"), eventData:GetInt("Y"))
end

function HandleClickSoundTouchBegin(eventType, eventData)
    PlayClickSoundAt(eventData:GetInt("X"), eventData:GetInt("Y"))
end

function PlayClickSoundAt(x, y)
    local scale = UI.GetScale() or 1
    local widget = UI.FindWidgetAt(x / scale, y / scale)
    while widget do
        local props = widget.props or {}
        if props.onClick or props.onChange or props.cursor == "pointer" then
            ClickSound.Play()
            return
        end
        widget = widget.parent
    end
end

function HandleAppDeferredUpdate(eventType, eventData)
    App.Update()
end

function Stop()
    App.Stop()
    UI.Shutdown()
    print("[活成这个样子] application stopped")
end

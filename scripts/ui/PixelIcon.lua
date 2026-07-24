local UI = require("urhox-libs/UI")
local PixelIconData = require("data.PixelIconData")

local PixelIcon = {}

PixelIcon.Paths = PixelIconData

local function ChevronRotation(direction)
    if direction == "down" then return 90 end
    if direction == "left" then return 180 end
    if direction == "up" then return -90 end
    return 0
end

function PixelIcon.Build(path, size, props)
    props = props or {}
    props.width = props.width or size or 20
    props.height = props.height or size or 20
    props.flexShrink = props.flexShrink == nil and 0 or props.flexShrink
    props.backgroundImage = path
    props.backgroundFit = "contain"
    props.pointerEvents = props.pointerEvents or "none"
    return UI.Panel(props)
end

function PixelIcon.Chevron(direction, size, props)
    props = props or {}
    size = size or 16
    local color = props.color or { 69, 91, 82, 255 }
    local thickness = math.max(2, math.floor(size / 8))
    local segmentWidth = math.max(6, math.floor(size * 0.45))
    local panel = UI.Panel {
        width = props.width or size,
        height = props.height or size,
        flexShrink = props.flexShrink == nil and 0 or props.flexShrink,
        rotate = ChevronRotation(direction),
        transformOrigin = "center",
        pointerEvents = props.pointerEvents or "none",
        children = {
            UI.Panel {
                position = "absolute",
                left = math.floor(size * 0.28),
                top = math.floor(size * 0.24),
                width = segmentWidth,
                height = thickness,
                rotate = 45,
                transformOrigin = "center",
                backgroundColor = color,
                pointerEvents = "none",
            },
            UI.Panel {
                position = "absolute",
                left = math.floor(size * 0.28),
                top = math.floor(size * 0.62),
                width = segmentWidth,
                height = thickness,
                rotate = -45,
                transformOrigin = "center",
                backgroundColor = color,
                pointerEvents = "none",
            },
        },
    }
    function panel:SetDirection(nextDirection)
        self:SetStyle({ rotate = ChevronRotation(nextDirection) })
    end
    return panel
end

return PixelIcon

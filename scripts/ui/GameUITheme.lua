local CoreTheme = require("urhox-libs/UI/Core/Theme")
local BaseTheme = require("urhox-libs/UI/Theme/DefaultTaptap")
local Palette = require("ui.Theme")

return CoreTheme.ExtendTheme(BaseTheme, {
    colors = {
        primary = Palette.lineStrong,
        primaryHover = Palette.headerSecondary,
        primaryPressed = Palette.header,
        background = Palette.background,
        surface = Palette.surface,
        surfaceAlt = Palette.surfaceRaised,
        surfaceHover = Palette.surfaceRaised,
        text = Palette.text,
        textSecondary = Palette.muted,
        textMuted = Palette.muted,
        textPlaceholder = Palette.disabled,
        textInverse = Palette.textOnDark,
        border = Palette.line,
        borderStrong = Palette.lineStrong,
        borderFocus = Palette.lineStrong,
        divider = Palette.line,
        disabled = Palette.surfaceMuted,
        disabledBorder = Palette.line,
        disabledText = Palette.disabled,
    },
    componentDefaults = {
        borderRadius = 0,
    },
    components = {
        Dropdown = {
            borderWidth = 2,
            borderRadius = 0,
            triggerBgColor = Palette.surface,
            arrowColor = Palette.muted,
            hoverBorderColor = Palette.lineStrong,
            openBorderColor = Palette.lineStrong,
            popupBorderColor = Palette.lineStrong,
            itemHoverBgColor = Palette.surfaceRaised,
            itemHoverTextColor = Palette.text,
            itemSelectedColor = Palette.surfaceMuted,
            itemSelectedTextColor = Palette.text,
            itemHoverInset = 0,
            itemHoverRadius = 0,
            itemVerticalInset = 0,
        },
    },
})

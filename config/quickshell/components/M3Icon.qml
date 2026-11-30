import QtQuick
import "../theme"
import "../services"

// Ícones do sistema via Phosphor Icons Regular + overrides customizados do usuário
Text {
    id: root

    property string name: ""
    property int size: 16

    readonly property string customOverride: {
        const map = Settings.customSystemIcons;
        if (!map || !name) return "";
        return map[name] || "";
    }
    readonly property bool isImageOverride: customOverride.startsWith("/") || customOverride.startsWith("file://")

    readonly property var glyphMap: ({
        "wifi":              "\u{E4EA}", // ph-wifi-high
        "wifi_off":          "\u{E4F2}", // ph-wifi-slash
        "bluetooth":         "\u{E0DA}", // ph-bluetooth
        "bluetooth_off":     "\u{E0DE}", // ph-bluetooth-slash
        "volume_high":       "\u{E44A}", // ph-speaker-high
        "volume_medium":     "\u{E44C}", // ph-speaker-low
        "volume_low":        "\u{E44E}", // ph-speaker-none
        "volume_mute":       "\u{E45A}", // ph-speaker-slash
        "mic":               "\u{E326}", // ph-microphone
        "mic_off":           "\u{E328}", // ph-microphone-slash
        "brightness":        "\u{E472}", // ph-sun
        "bell":              "\u{E0CE}", // ph-bell
        "bell_off":          "\u{E0D4}", // ph-bell-slash
        "play":              "\u{E3D0}", // ph-play
        "pause":             "\u{E39E}", // ph-pause
        "prev":              "\u{E5A4}", // ph-skip-back
        "next":              "\u{E5A6}", // ph-skip-forward
        "music":             "\u{E340}", // ph-music-notes
        "search":            "\u{E30C}", // ph-magnifying-glass
        "close":             "\u{E4F6}", // ph-x
        "apps":              "\u{E464}", // ph-squares-four
        "overview":          "\u{E6D6}", // ph-layout
        "sliders":           "\u{E434}", // ph-sliders-horizontal
        "trash":             "\u{E4A6}", // ph-trash
        "battery":           "\u{E0C2}", // ph-battery-high
        "battery_charging":  "\u{E0BA}", // ph-battery-charging
        "battery_alert":     "\u{E0C8}", // ph-battery-warning
        "bluetooth_connect": "\u{E0DC}", // ph-bluetooth-connected
        "headphones":        "\u{E2A6}", // ph-headphones
        "download":          "\u{E20C}", // ph-download-simple
        "record":            "\u{E3EE}", // ph-record
        "stop":              "\u{E46C}", // ph-stop
        "folder":            "\u{E24A}", // ph-folder
        "open_external":     "\u{E5DE}", // ph-arrow-square-out
        "swap":              "\u{E0A0}", // ph-arrows-left-right
        "cpu":               "\u{E610}", // ph-cpu
        "ram":               "\u{E9C4}", // ph-memory
        "temp":              "\u{E5C6}", // ph-thermometer
        "calendar":          "\u{E10A}", // ph-calendar-blank
        "coffee":            "\u{E1C2}", // ph-coffee
        "nightlight":        "\u{E330}", // ph-moon
        "power_profile":     "\u{E628}", // ph-gauge
        "screenshot":        "\u{E10E}", // ph-camera
        "lock":              "\u{E2FA}", // ph-lock
        "sleep":             "\u{E58E}", // ph-moon-stars
        "reboot":            "\u{E036}", // ph-arrow-clockwise
        "power":             "\u{E3DA}", // ph-power
        "chevron_left":      "\u{E138}", // ph-caret-left
        "chevron_right":     "\u{E13A}", // ph-caret-right
        "monitor":           "\u{E32E}", // ph-monitor
        "pin":               "\u{E3E2}", // ph-push-pin
        "unpin":             "\u{E3E4}", // ph-push-pin-slash
        "plus":              "\u{E3D4}", // ph-plus
        "trash_can":         "\u{E4A8}", // ph-trash-simple
        "settings":          "\u{E270}", // ph-gear
        "palette":           "\u{E6C8}", // ph-palette
        "dock":              "\u{E5DA}", // ph-app-window
        "island":            "\u{E700}", // ph-pill
        "check":             "\u{E182}", // ph-check
        "clipboard":         "\u{E198}", // ph-clipboard-text
        "calculator":        "\u{E538}", // ph-calculator
        "bolt":              "\u{E2DE}", // ph-lightning
        "copy":              "\u{E1CA}", // ph-copy
        "terminal":          "\u{E47E}", // ph-terminal
        "image":             "\u{E2CA}", // ph-image
        "shuffle":           "\u{E422}", // ph-shuffle
        "refresh":           "\u{E094}", // ph-arrows-clockwise
        "logout":            "\u{E42A}", // ph-sign-out
        "arrow_right":       "\u{E06C}", // ph-arrow-right
        "user":              "\u{E4C2}"  // ph-user
    })

    text: isImageOverride ? "" : (customOverride !== "" ? customOverride : (glyphMap[name] || ""))
    font.family: Settings.systemIconFont || Tokens.fontIcon
    font.pixelSize: size
    color: Colors.onSurfaceColor
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering

    Image {
        visible: root.isImageOverride
        anchors.centerIn: parent
        width: root.size
        height: root.size
        source: root.isImageOverride
            ? (root.customOverride.startsWith("file://") ? root.customOverride : ("file://" + root.customOverride))
            : ""
        fillMode: Image.PreserveAspectFit
        smooth: true
        asynchronous: true
    }
}

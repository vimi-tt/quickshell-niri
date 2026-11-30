import QtQuick
import "../theme"

// Camada de estado Material 3 (hover 8%, pressed 12%, focus 12%)
Rectangle {
    id: root

    property bool hovered: false
    property bool pressed: false
    property bool focused: false
    property color stateColor: Colors.onSurfaceColor

    anchors.fill: parent
    radius: parent ? parent.radius : 0
    color: stateColor
    opacity: {
        if (pressed) return Tokens.statePressed;
        if (focused) return Tokens.stateFocus;
        if (hovered) return Tokens.stateHover;
        return 0.0;
    }

    Behavior on opacity {
        NumberAnimation { duration: Tokens.animInstant; easing.type: Easing.OutCubic }
    }
}

pragma Singleton
import QtQuick

QtObject {
    property string popupEffect: "slide"
    property real speed: 1
    function popupMs(base) { return popupEffect === "none" ? 0 : ms(base) }
    function zoom(progress) { return popupEffect === "zoom" ? 0.93 + 0.07 * progress : 1 }
    function slide(progress) { return popupEffect === "slide" ? 16 * (1 - progress) : 0 }
    function ms(base) { return Math.round(base * speed) }
}

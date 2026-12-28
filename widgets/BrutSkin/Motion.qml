pragma Singleton
import QtQuick

QtObject {
    property real speed: 1
    function ms(base) { return Math.round(base * speed) }
}

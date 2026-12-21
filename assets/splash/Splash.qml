import QtQuick 2.15

Rectangle {
    id: root
    color: "#0B0714"
    property int stage

    Image {
        id: logo
        source: "images/bubber.png"
        anchors.centerIn: parent
        width: 180
        height: 180
        fillMode: Image.PreserveAspectFit
        smooth: true
        SequentialAnimation on opacity {
            loops: Animation.Infinite
            running: true
            NumberAnimation { from: 0.65; to: 1.0; duration: 1000; easing.type: Easing.InOutQuad }
            NumberAnimation { from: 1.0; to: 0.65; duration: 1000; easing.type: Easing.InOutQuad }
        }
    }
}

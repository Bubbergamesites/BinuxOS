import QtQuick 2.0;
import calamares.slideshow 1.0;

Presentation {
    id: presentation

    Timer {
        interval: 7000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: presentation.goToNextSlide()
    }

    Slide {
        Rectangle { anchors.fill: parent; color: "#0B0714" }
        Image {
            id: logo1
            source: "binux-logo.png"
            width: 200; height: 200
            fillMode: Image.PreserveAspectFit
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -50
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: logo1.bottom
            anchors.topMargin: 24
            text: "Welcome to Binux"
            color: "#F2EBFF"
            font.pixelSize: 30
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 40
            text: "Installing. This may take a few minutes."
            color: "#A094BE"
            font.pixelSize: 16
        }
    }

    Slide {
        Rectangle { anchors.fill: parent; color: "#0B0714" }
        Image {
            id: logo2
            source: "binux-logo.png"
            width: 120; height: 120
            fillMode: Image.PreserveAspectFit
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -70
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: logo2.bottom
            anchors.topMargin: 24
            text: "Purple, black and a little glass"
            color: "#F2EBFF"
            font.pixelSize: 26
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: logo2.bottom
            anchors.topMargin: 72
            text: "Built on KDE Plasma. Say hi to Bubber."
            color: "#A770FF"
            font.pixelSize: 18
        }
    }
}

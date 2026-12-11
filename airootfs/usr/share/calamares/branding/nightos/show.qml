import QtQuick 2.0;
import calamares.slideshow 1.0;

Presentation
{
    id: presentation

    Timer {
        interval: 6000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: presentation.goToNextSlide()
    }

    Rectangle { anchors.fill: parent; color: "#14101f"; z: -1 }

    Slide {
        Image {
            id: logo
            source: "logo.svg"
            width: 160; height: 160
            sourceSize.width: 160; sourceSize.height: 160
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -50
        }
        Text {
            anchors.top: logo.bottom; anchors.topMargin: 24
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Welcome to NightOS"
            color: "#e6d9ff"; font.pixelSize: 28; font.bold: true
        }
        Text {
            anchors.top: logo.bottom; anchors.topMargin: 70
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Fast, gaming-ready Arch Linux with KDE Plasma."
            color: "#b9a8e6"; font.pixelSize: 16
        }
    }

    Slide {
        Text {
            anchors.centerIn: parent
            width: parent.width * 0.8
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: "#e6d9ff"; font.pixelSize: 18
            text: "<b>Built for speed</b><br/><br/>linux-zen kernel, compressed RAM swap, tuned memory and disk settings, and Btrfs with compression — out of the box."
        }
    }

    Slide {
        Text {
            anchors.centerIn: parent
            width: parent.width * 0.8
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: "#e6d9ff"; font.pixelSize: 18
            text: "<b>Ready to game</b><br/><br/>Steam, Lutris, Wine, Gamescope, GameMode and MangoHud are already installed.<br/>Tip: use <tt>gamemoderun mangohud %command%</tt> as a Steam launch option."
        }
    }

    function onActivate() { presentation.currentSlide = 0; }
    function onLeave() { }
}

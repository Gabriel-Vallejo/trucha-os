import QtQuick
import QtQuick.Particles
import Quickshell.Io
import qs.Modules.Plugins

// Pétalos que caen despacio y se mecen con el viento, en el acento del tema activo.
// Pocos y ligeros: los giros van en el hilo de render. Un tema puede apagarlos con "petals": false
// o cambiarlos por ceniza con "particles": "ash".
// Pensado para ocupar toda la pantalla con "clickThrough": true en la instancia.
DesktopPluginComponent {
    id: root

    // tema activo de Trucha OS! (trucha-theme); se recarga solo al cambiar
    property var theme: ({})
    FileView {
        path: "__HOME__/.config/trucha-os/current.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.theme = JSON.parse(text()); } catch (e) { root.theme = {}; }
        }
    }

    minWidth: 300
    minHeight: 300

    readonly property bool on: theme.petals ?? true
    readonly property color accent: theme.accent ?? "#e5383b"
    readonly property color accentBright: theme.accentBright ?? "#ff5a5f"
    readonly property bool ash: theme.particles === "ash"
    readonly property color ashColor: theme.ash ?? "#8a8580"

    opacity: on ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 800 } }

    ParticleSystem {
        id: sys
        anchors.fill: parent
        running: root.on
    }

    // nacen por encima del borde superior para que no aparezcan de golpe
    Emitter {
        system: sys
        x: -root.width * 0.15
        y: -30
        width: root.width * 1.1
        height: 10
        emitRate: root.ash ? 0.8 : 0.45
        lifeSpan: root.ash ? 110000 : 90000   // caen despacio: viven más para llegar abajo
        maximumEmitted: root.ash ? 88 : 40
        size: root.ash ? 3.5 : 13          // mismo rango que antes: 1.5–5 px ceniza, 9–17 px pétalos
        sizeVariation: root.ash ? 2 : 4
        velocity: AngleDirection {
            angle: 82
            angleVariation: 12
            magnitude: root.ash ? 16 : 20
            magnitudeVariation: 7
        }
    }

    // vaivén lateral y algo de viento hacia la derecha
    Wander {
        system: sys
        xVariance: 40
        pace: 25
        affectedParameter: Wander.Velocity
    }
    Gravity {
        system: sys
        angle: 15
        magnitude: 2
    }

    // ImageParticle se pinta entero en la GPU; con ItemParticle cada pétalo era un
    // objeto QML que la CPU movía en cada fotograma (≈20 % de CPU de DMS en reposo)
    ImageParticle {
        system: sys
        source: "petalo.svg"   // blanco: el color lo pone el tema
        color: root.ash ? root.ashColor : root.accent
        colorVariation: root.ash ? 0.05 : 0.12
        alpha: 0.65
        alphaVariation: 0.2
        rotation: 0
        rotationVariation: 180
        rotationVelocity: 0
        rotationVelocityVariation: 25   // ±25°/s: giro lento
        entryEffect: ImageParticle.Fade
    }
}

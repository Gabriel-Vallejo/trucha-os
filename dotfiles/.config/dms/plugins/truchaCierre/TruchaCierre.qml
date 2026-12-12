import QtQuick
import QtQuick.Particles
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Services
import qs.Modules.Plugins

// Al cerrar una ventana, ráfaga de pétalos donde estaba. Va en una capa aparte porque
// niri pinta su animación de cierre en el hueco de la ventana, y ese hueco se sale de
// pantalla en cuanto la vista se desplaza a la columna vecina.
PluginComponent {
    id: root

    property var theme: ({})
    FileView {
        path: "__HOME__/.config/trucha-os/current.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.theme = JSON.parse(text()); } catch (e) { root.theme = {}; }
        }
    }
    readonly property bool on: theme.petals ?? true
    readonly property color accent: theme.accent ?? "#e5383b"

    // niri solo da posición en pantalla a las flotantes; de las de mosaico da columna,
    // fila y tamaño, así que la posición se deduce (ver colocar() más abajo)
    property var ultimas: ({})        // id -> datos de la ventana en el último estado visto
    property var columnaPrevia: ({})  // workspace -> columna enfocada antes de la actual
    property var focoActual: ({})     // workspace -> columna enfocada ahora
    signal cerrada(var r)

    function datos(w, todas) {
        const l = w.layout;
        if (!l || !l.tile_size)
            return null;
        const ws = NiriService.workspaces[w.workspace_id];
        if (!ws || !ws.is_active)
            return null;          // en un escritorio que no se ve: sin ráfaga
        const r = { w: l.tile_size[0], h: l.tile_size[1], output: ws.output ?? "", ws: w.workspace_id };
        if (l.tile_pos_in_workspace_view) {
            r.x = l.tile_pos_in_workspace_view[0];
            r.y = l.tile_pos_in_workspace_view[1];
            return r;
        }
        const pos = l.pos_in_scrolling_layout;
        if (!pos)
            return null;
        r.col = pos[0];
        // altura: ventanas de encima en la misma columna, con sus huecos
        r.y = root.hueco;
        for (const o of todas) {
            const p2 = o.layout?.pos_in_scrolling_layout;
            if (o.workspace_id === w.workspace_id && p2 && p2[0] === pos[0] && p2[1] < pos[1])
                r.y += o.layout.tile_size[1] + root.hueco;
        }
        return r;
    }
    readonly property real hueco: 12   // gaps de niri (crimson.kdl)

    Connections {
        target: NiriService
        function onWindowsChanged() {
            const todas = NiriService.windows;
            const nuevas = {};
            for (const w of todas) {
                const r = datos(w, todas);
                if (!r)
                    continue;
                nuevas[w.id] = r;
                if (w.is_focused && r.col !== undefined && root.focoActual[r.ws] !== r.col) {
                    root.columnaPrevia[r.ws] = root.focoActual[r.ws];
                    root.focoActual[r.ws] = r.col;
                }
            }
            const vivas = new Set(todas.map(w => String(w.id)));
            for (const id in root.ultimas) {
                if (vivas.has(id) || !root.on)
                    continue;
                const r = root.ultimas[id];
                if (r.col !== undefined) {
                    // la columna cerrada frente a la que queda (o la que había antes)
                    let ref = root.focoActual[r.ws];
                    if (ref === r.col)
                        ref = root.columnaPrevia[r.ws];
                    r.lado = ref === undefined ? 0 : Math.sign(r.col - ref);
                }
                root.cerrada(r);
            }
            root.ultimas = nuevas;
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: capa
            required property var modelData
            screen: modelData
            visible: false
            color: "transparent"
            WlrLayershell.namespace: "dms:trucha-petalos"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            mask: Region {}   // no captura clics
            anchors { top: true; bottom: true; left: true; right: true }

            Connections {
                target: root
                function onCerrada(r) {
                    if (r.output && r.output !== capa.modelData.name)
                        return;
                    capa.visible = true;
                    sys.paused = false;
                    let x = r.x;
                    if (x === undefined) {
                        // shortcut: con center-focused-column "on-overflow" una columna ancha queda
                        // centrada y dos estrechas reparten la pantalla; si usas otra disposición, ajusta aquí
                        const W = capa.width;
                        if (r.w > W * 0.6 || !r.lado)
                            x = (W - r.w) / 2;
                        else
                            x = r.lado > 0 ? W / 2 + root.hueco / 2 : W / 2 - r.w - root.hueco / 2;
                    }
                    emisor.x = x; emisor.y = r.y;
                    emisor.width = r.w; emisor.height = r.h;
                    emisor.burst(Math.max(40, Math.min(180, Math.round(r.w * r.h / 9000))));
                    fin.restart();
                }
            }
            // apaga la capa cuando ya han caído todos
            Timer { id: fin; interval: 4200; onTriggered: { sys.paused = true; capa.visible = false; } }

            // en marcha pero en pausa: parado del todo, ImageParticle pierde el color
            ParticleSystem { id: sys; anchors.fill: parent; paused: true }
            Emitter {
                id: emisor
                system: sys
                enabled: false
                lifeSpan: 2800
                lifeSpanVariation: 700
                size: 15
                sizeVariation: 6
                velocity: AngleDirection { angle: 90; angleVariation: 70; magnitude: 70; magnitudeVariation: 60 }
            }
            Gravity { system: sys; angle: 95; magnitude: 110 }
            Wander { system: sys; xVariance: 50; pace: 60; affectedParameter: Wander.Velocity }
            ImageParticle {
                system: sys
                // el pétalo ya viene pintado del acento: el coloreado de ImageParticle
                // (color:) aquí no se aplicaba y salían blancos
                source: "data:image/svg+xml;utf8," + encodeURIComponent(
                    '<svg xmlns="http://www.w3.org/2000/svg" width="34" height="24" viewBox="0 0 34 24">'
                    + '<path d="M0 12 Q12 -6 29 0 L25 12 L29 24 Q12 30 0 12 Z" fill="' + root.accent + '"/></svg>')
                alpha: 0.9
                alphaVariation: 0.1
                rotationVariation: 180
                rotationVelocityVariation: 140
                entryEffect: ImageParticle.Fade
            }
        }
    }
}

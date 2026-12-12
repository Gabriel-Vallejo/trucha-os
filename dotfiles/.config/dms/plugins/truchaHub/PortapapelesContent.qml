pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets

// Portapapeles al estilo Noctalia: lista con filtro a la izquierda y vista
// previa grande a la derecha. Flechas para moverse, Intro copia y cierra,
// Supr borra, Ctrl+P fija.
FocusScope {
    id: root

    signal closeRequested

    property string filtro: ""
    property int actual: 0
    readonly property var entradas: {
        const todas = ClipboardService.pinnedEntries.concat(ClipboardService.unpinnedEntries);
        const f = filtro.trim().toLowerCase();
        return f === "" ? todas : todas.filter(e => (e.preview || "").toLowerCase().includes(f));
    }
    readonly property var sel: entradas[Math.min(actual, entradas.length - 1)] ?? null

    // texto completo / imagen de la entrada elegida (la lista solo trae un resumen)
    property string datos: ""
    property string datosMime: ""
    property var pedida: null

    function reset() {
        filtro = "";
        campo.text = "";
        actual = 0;
        campo.forceActiveFocus();
    }

    function cargar() {
        datos = "";
        datosMime = "";
        if (!sel)
            return;
        const id = sel.id;
        pedida = id;
        DMSService.sendRequest("clipboard.getEntry", { "id": id }, function (r) {
            if (root.pedida !== id || r.error || !r.result)
                return;
            root.datosMime = (r.result.mimeType ?? "").toString();
            const d = (r.result.data ?? "").toString();
            root.datos = root.datosMime.startsWith("image/") ? d : root.deBase64(d);
        });
    }
    onSelChanged: cargar()

    // el texto llega en base64; atob da bytes y esto los lee como UTF-8
    function deBase64(d) {
        try { return decodeURIComponent(escape(Qt.atob(d))); } catch (e) { try { return Qt.atob(d); } catch (e2) { return d; } }
    }

    function hace(ts) {
        const s = Math.max(0, (Date.now() - new Date(ts).getTime()) / 1000);
        if (s < 60) return "justo ahora";
        if (s < 3600) return "hace " + Math.floor(s / 60) + (s < 120 ? " minuto" : " minutos");
        if (s < 86400) return "hace " + Math.floor(s / 3600) + (s < 7200 ? " hora" : " horas");
        return "hace " + Math.floor(s / 86400) + (s < 172800 ? " día" : " días");
    }
    function tam(b) {
        if (b < 1024) return b + " B";
        if (b < 1048576) return (b / 1024).toFixed(1) + " KB";
        return (b / 1048576).toFixed(1) + " MB";
    }
    function meta(e) {
        const p = [hace(e.timestamp), tam(e.size || 0)];
        if (e.isImage) {
            const m = (e.preview || "").match(/(\d+x\d+)/);
            p.push((e.mimeType.split("/")[1] || "").toUpperCase());
            if (m) p.push(m[1]);
        }
        return p.join("  •  ");
    }

    function copiar() {
        if (sel) ClipboardService.copyEntry(sel, () => root.closeRequested());
    }
    function fijar() {
        if (!sel) return;
        if (sel.pinned) ClipboardService.unpinEntry(sel); else ClipboardService.pinEntry(sel);
    }
    function borrar() {
        if (!sel) return;
        DMSService.sendRequest("clipboard.deleteEntry", { "id": sel.id }, () => ClipboardService.refresh());
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Down) { actual = Math.min(actual + 1, entradas.length - 1); lista.positionViewAtIndex(actual, ListView.Contain); }
        else if (event.key === Qt.Key_Up) { actual = Math.max(actual - 1, 0); lista.positionViewAtIndex(actual, ListView.Contain); }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) copiar();
        else if (event.key === Qt.Key_Delete) borrar();
        else if (event.key === Qt.Key_P && (event.modifiers & Qt.ControlModifier)) fijar();
        else if (event.key === Qt.Key_Escape) closeRequested();
        else return;
        event.accepted = true;
    }

    component Boton: Rectangle {
        id: b
        property string icono
        property bool peligro: false
        property bool activo: false
        signal pulsado
        width: 40; height: 40
        radius: Theme.cornerRadius
        color: peligro ? Theme.error : activo ? Theme.primary : (ma.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)
        border.width: peligro ? 0 : 1
        border.color: Theme.outlineVariant
        DIcon {
            anchors.centerIn: parent
            name: b.icono
            size: 20
            color: b.peligro ? Theme.surfaceContainer : b.activo ? Theme.primaryText : Theme.surfaceText
        }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.pulsado() }
    }

    Row {
        anchors.fill: parent
        anchors.margins: Theme.spacingL * 1.5
        spacing: Theme.spacingL * 2

        // ── lista ──
        Column {
            id: izq
            width: parent.width * 0.38
            height: parent.height
            spacing: Theme.spacingM

            Item {
                width: parent.width; height: 40
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Portapapeles"
                    font.pixelSize: Theme.fontSizeXLarge
                    font.weight: Font.Bold
                    color: Theme.primary
                }
                Boton {
                    anchors.right: parent.right
                    icono: "delete"; peligro: true
                    onPulsado: ClipboardService.clearAll()
                }
            }

            DTextField {
                id: campo
                width: parent.width
                placeholderText: "Filtrar portapapeles..."
                onTextChanged: { root.filtro = text; root.actual = 0; }
                Keys.forwardTo: [root]
            }

            ListView {
                id: lista
                width: parent.width
                height: parent.height - 40 - campo.height - Theme.spacingM * 2
                clip: true
                spacing: Theme.spacingXS
                model: root.entradas
                delegate: Rectangle {
                    id: fila
                    required property var modelData
                    required property int index
                    readonly property bool elegida: index === root.actual
                    width: lista.width
                    height: 64
                    radius: Theme.cornerRadius
                    color: elegida ? Theme.withAlpha(Theme.primary, 0.22) : (fm.containsMouse ? Theme.surfaceContainerHigh : "transparent")
                    border.width: elegida ? 2 : 0
                    border.color: Theme.primary

                    DIcon {
                        id: mini
                        x: Theme.spacingM
                        anchors.verticalCenter: parent.verticalCenter
                        name: fila.modelData.isImage ? "image" : (fila.modelData.pinned ? "keep" : "description")
                        size: 26
                        color: Theme.primary
                    }
                    Column {
                        anchors.left: mini.right; anchors.leftMargin: Theme.spacingL
                        anchors.right: parent.right; anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        StyledText {
                            width: parent.width
                            text: fila.modelData.isImage ? "Imagen" : (fila.modelData.preview || "").replace(/\s+/g, " ")
                            elide: Text.ElideRight
                            wrapMode: Text.NoWrap
                            maximumLineCount: 1
                            font.pixelSize: Theme.fontSizeLarge
                            font.weight: Font.DemiBold
                            color: Theme.surfaceText
                        }
                        StyledText {
                            text: (fila.modelData.pinned ? "fijado  •  " : "") + root.hace(fila.modelData.timestamp) + "  •  " + root.tam(fila.modelData.size || 0)
                            font.pixelSize: Theme.fontSizeMedium
                            color: Theme.surfaceVariantText
                        }
                    }
                    MouseArea {
                        id: fm
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.actual = fila.index
                        onDoubleClicked: { root.actual = fila.index; root.copiar(); }
                    }
                }
                StyledText {
                    anchors.centerIn: parent
                    visible: lista.count === 0
                    text: root.filtro ? "Nada coincide" : "El historial está vacío"
                    color: Theme.surfaceVariantText
                }
            }
        }

        // ── vista previa ──
        Column {
            width: parent.width - izq.width - parent.spacing
            height: parent.height
            spacing: Theme.spacingM

            Item {
                id: cab
                width: parent.width; height: 64
                Column {
                    anchors.left: parent.left
                    anchors.right: botones.left; anchors.rightMargin: Theme.spacingM
                    StyledText {
                        width: parent.width
                        text: root.sel ? ("Entrada de " + (root.sel.isImage ? "Imagen" : "Texto") + " en el portapapeles") : "Portapapeles"
                        wrapMode: Text.WordWrap
                        font.pixelSize: Theme.fontSizeXLarge
                        font.weight: Font.Bold
                        color: Theme.primary
                    }
                    StyledText {
                        visible: !!root.sel
                        text: root.sel ? root.meta(root.sel) : ""
                        font.pixelSize: Theme.fontSizeMedium
                        color: Theme.surfaceVariantText
                    }
                }
                Row {
                    id: botones
                    anchors.right: parent.right
                    spacing: Theme.spacingS
                    Boton { icono: "content_copy"; onPulsado: root.copiar() }
                    Boton { icono: "keep"; activo: root.sel?.pinned ?? false; onPulsado: root.fijar() }
                    Boton { icono: "delete"; peligro: true; onPulsado: root.borrar() }
                    Boton { icono: "close"; onPulsado: root.closeRequested() }
                }
            }

            Rectangle {
                width: parent.width
                height: parent.height - cab.height - Theme.spacingM
                radius: Theme.cornerRadiusL
                color: Theme.surfaceContainer
                border.width: 1
                border.color: Theme.outlineVariant
                clip: true

                Image {
                    anchors.fill: parent
                    anchors.margins: Theme.spacingL * 2
                    visible: root.sel?.isImage ?? false
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    source: visible ? ClipboardService.imageDataUrl(root.datos, root.datosMime) : ""
                }
                Flickable {
                    anchors.fill: parent
                    anchors.margins: Theme.spacingL
                    visible: !(root.sel?.isImage ?? true)
                    contentHeight: texto.implicitHeight
                    clip: true
                    TextEdit {
                        id: texto
                        width: parent.width
                        readOnly: true
                        selectByMouse: true
                        wrapMode: TextEdit.WrapAnywhere
                        text: root.datos || (root.sel?.preview ?? "")
                        font.family: "monospace"
                        font.pixelSize: Theme.fontSizeMedium
                        color: Theme.surfaceText
                    }
                }
            }
        }
    }
}

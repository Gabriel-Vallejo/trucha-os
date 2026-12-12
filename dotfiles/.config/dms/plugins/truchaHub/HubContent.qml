pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.Common
import qs.Services
import qs.DCommon.Widgets

// Hub de inicio al estilo Noctalia: barra lateral, tarjeta de perfil,
// multimedia, reloj y tiempo, conmutadores rápidos e idioma del teclado.
FocusScope {
    id: root

    signal closeRequested
    property bool visibleNow: false

    // ── datos del sistema ──
    property string actividad: ""
    property string versiones: ""
    property string teclado: "es"
    property var ahora: new Date()

    function ipc(args) {
        Quickshell.execDetached(["dms", "ipc", "call"].concat(args));
    }
    function abrir(args) {
        closeRequested();
        ipc(args);
    }
    function ponerTeclado(codigo) {
        teclado = codigo;
        Quickshell.execDetached(["sh", "-c", "$HOME/.local/bin/trucha-teclado " + codigo]);
    }

    onVisibleNowChanged: if (visibleNow) { ahora = new Date(); procUptime.running = true; procTeclado.running = true; }

    Timer {
        interval: 30000; repeat: true; running: root.visibleNow
        onTriggered: { root.ahora = new Date(); procUptime.running = true; }
    }
    Process {
        id: procUptime
        command: ["cat", "/proc/uptime"]
        stdout: StdioCollector {
            onStreamFinished: {
                const s = Math.floor(parseFloat(text));
                const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60);
                root.actividad = (h > 0 ? h + (h === 1 ? " hora " : " horas ") : "") + m + (m === 1 ? " minuto" : " minutos");
            }
        }
    }
    Process {
        id: procVersiones
        running: true
        command: ["sh", "-c", "dms version 2>/dev/null | head -1; niri --version 2>/dev/null | head -1"]
        stdout: StdioCollector { onStreamFinished: root.versiones = text.trim() }
    }
    Process {
        id: procTeclado
        command: ["sh", "-c", "$HOME/.local/bin/trucha-teclado actual"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) root.teclado = text.trim() }
    }
    Ref { service: WeatherService; active: root.visibleNow }

    readonly property MprisPlayer jugador: MprisController.activePlayer
    readonly property string perfil: PowerProfileWatcher.available ? PowerProfileWatcher.profileSlug(PowerProfileWatcher.currentProfile) : ""

    // ── piezas ──
    component Tarjeta: Rectangle {
        radius: Theme.cornerRadiusL
        color: Theme.surfaceContainer
        border.width: 1
        border.color: Theme.outlineVariant
    }
    component Boton: Rectangle {
        id: b
        property string icono
        signal pulsado
        width: 44; height: 44
        radius: Theme.cornerRadius
        color: ma.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
        border.width: 1; border.color: Theme.outlineVariant
        DIcon { anchors.centerIn: parent; name: b.icono; size: 20; color: Theme.surfaceText }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.pulsado() }
    }
    component Interruptor: Rectangle {
        id: t
        property string icono
        property string texto
        property bool activo: false
        signal pulsado
        radius: Theme.cornerRadiusL
        color: activo ? Theme.primary : (tm.containsMouse ? Theme.surfaceContainerHigh : Theme.surfaceContainer)
        border.width: activo ? 0 : 1
        border.color: Theme.outlineVariant
        Column {
            anchors.centerIn: parent
            width: parent.width - Theme.spacingM * 2
            spacing: Theme.spacingS
            DIcon { anchors.horizontalCenter: parent.horizontalCenter; name: t.icono; size: 22; color: t.activo ? Theme.primaryText : Theme.surfaceText }
            StyledText {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: t.texto
                elide: Text.ElideRight
                font.pixelSize: Theme.fontSizeMedium
                color: t.activo ? Theme.primaryText : Theme.surfaceText
            }
        }
        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: t.pulsado() }
    }
    component Lateral: Rectangle {
        id: l
        property string icono
        property bool activo: false
        signal pulsado
        width: 48; height: 48
        radius: Theme.cornerRadius
        color: activo ? Theme.primary : (lm.containsMouse ? Theme.surfaceContainerHigh : "transparent")
        DIcon { anchors.centerIn: parent; name: l.icono; size: 24; color: l.activo ? Theme.primaryText : Theme.surfaceText }
        MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: l.pulsado() }
    }

    // ── barra lateral ──
    Tarjeta {
        id: lateral
        x: Theme.spacingL; y: Theme.spacingL
        width: 72; height: parent.height - Theme.spacingL * 2
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Theme.spacingM
            spacing: Theme.spacingS
            Lateral { icono: "home"; activo: true }
            Lateral { icono: "album"; onPulsado: root.abrir(["dash", "toggle", "media"]) }
            Lateral { icono: "tune"; onPulsado: root.abrir(["control-center", "toggle"]) }
            Lateral { icono: "wallpaper"; onPulsado: root.abrir(["dash", "toggle", "wallpaper"]) }
            Lateral { icono: "monitoring"; onPulsado: root.abrir(["processlist", "focusOrToggle"]) }
            Lateral { icono: "content_paste"; onPulsado: root.abrir(["truchaClip", "toggle"]) }
            Lateral { icono: "calendar_month"; onPulsado: root.abrir(["dash", "toggle", ""]) }
            Lateral { icono: "notifications"; onPulsado: root.abrir(["notifications", "toggle"]) }
        }
    }

    Column {
        id: cuerpo
        anchors.left: lateral.right; anchors.leftMargin: Theme.spacingL
        anchors.right: parent.right; anchors.rightMargin: Theme.spacingL
        y: Theme.spacingL
        height: parent.height - Theme.spacingL * 2
        spacing: Theme.spacingL

        // cabecera
        Item {
            width: parent.width; height: 44
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Inicio"; font.pixelSize: Theme.fontSizeXLarge; font.weight: Font.Bold; color: Theme.primary }
            Row {
                anchors.right: parent.right
                spacing: Theme.spacingS
                Boton { icono: "settings"; onPulsado: root.abrir(["settings", "focusOrToggle"]) }
                Boton { icono: "power_settings_new"; onPulsado: root.abrir(["powermenu", "toggle"]) }
                Boton { icono: "close"; onPulsado: root.closeRequested() }
            }
        }

        // perfil
        Tarjeta {
            id: tPerfil
            width: parent.width; height: 240
            clip: true
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.surfaceContainer }
                GradientStop { position: 1; color: Theme.withAlpha(Theme.primary, 0.25) }
            }
            Image {
                anchors.fill: parent
                source: SessionData.wallpaperPath && !SessionData.wallpaperPath.startsWith("#") ? "file://" + SessionData.wallpaperPath : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                opacity: 0.35
            }
            DCircularImage {
                id: avatar
                x: Theme.spacingL * 1.5
                anchors.verticalCenter: parent.verticalCenter
                width: 160; height: 160
                // la foto de la cuenta (AccountsService); UserInfoService.profilePicture viene vacío
                imageSource: PortalService.profileImageUrl || (UserInfoService.username ? "file:///var/lib/AccountsService/icons/" + UserInfoService.username : "")
                fallbackIcon: "material:person"
                ringWidth: 4
                ringColor: Theme.primary
            }
            Column {
                anchors.left: avatar.right; anchors.leftMargin: Theme.spacingL * 1.5
                anchors.right: parent.right; anchors.rightMargin: Theme.spacingL
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                StyledText { text: UserInfoService.fullName || UserInfoService.username; font.pixelSize: Theme.fontSizeXLarge + 4; font.weight: Font.Bold; color: Theme.surfaceText }
                StyledText { text: UserInfoService.username + "@" + UserInfoService.hostname; font.pixelSize: Theme.fontSizeLarge; color: Theme.surfaceVariantText }
                StyledText { visible: root.actividad !== ""; text: "Tiempo de actividad – " + root.actividad; font.pixelSize: Theme.fontSizeLarge; color: Theme.surfaceVariantText }
                StyledText { text: root.versiones; font.pixelSize: Theme.fontSizeLarge; color: Theme.surfaceVariantText }
            }
        }

        // multimedia + reloj | conmutadores
        Row {
            id: fila
            width: parent.width
            height: parent.height - 44 - tPerfil.height - tTeclado.height - Theme.spacingL * 3
            spacing: Theme.spacingL

            Column {
                width: (parent.width - parent.spacing) * 0.55
                height: parent.height
                spacing: Theme.spacingL

                Tarjeta {
                    width: parent.width; height: (parent.height - parent.spacing) * 0.55
                    Rectangle {
                        id: caratula
                        x: Theme.spacingL; anchors.verticalCenter: parent.verticalCenter
                        width: 88; height: 88; radius: 44
                        color: Theme.surfaceContainerHigh
                        clip: true
                        Image { anchors.fill: parent; source: root.jugador?.trackArtUrl ?? ""; fillMode: Image.PreserveAspectCrop; visible: status === Image.Ready }
                        DIcon { anchors.centerIn: parent; visible: !(root.jugador?.trackArtUrl); name: "album"; size: 56; color: Theme.surfaceVariantText }
                    }
                    Column {
                        anchors.left: caratula.right; anchors.leftMargin: Theme.spacingL
                        anchors.right: parent.right; anchors.rightMargin: Theme.spacingL
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingXS
                        StyledText { width: parent.width; elide: Text.ElideRight; text: root.jugador?.trackTitle || "No se está reproduciendo nada"; font.pixelSize: Theme.fontSizeLarge; color: Theme.surfaceText }
                        StyledText { width: parent.width; elide: Text.ElideRight; text: root.jugador ? (root.jugador.trackArtist || root.jugador.identity) : "Inactivo"; font.pixelSize: Theme.fontSizeMedium; color: Theme.surfaceVariantText }
                        Row {
                            visible: !!root.jugador
                            spacing: Theme.spacingS
                            Boton { icono: "skip_previous"; onPulsado: MprisController.previous() }
                            Boton { icono: root.jugador?.isPlaying ? "pause" : "play_arrow"; onPulsado: root.jugador.togglePlaying() }
                            Boton { icono: "skip_next"; onPulsado: MprisController.next() }
                        }
                    }
                }

                Tarjeta {
                    width: parent.width; height: (parent.height - parent.spacing) * 0.45
                    StyledText {
                        id: hora
                        x: Theme.spacingL * 1.5; anchors.verticalCenter: parent.verticalCenter
                        text: Qt.formatTime(root.ahora, "HH:mm")
                        font.pixelSize: 40; font.weight: Font.Bold
                        color: Theme.primary
                    }
                    Column {
                        anchors.left: hora.right; anchors.leftMargin: Theme.spacingL
                        anchors.right: parent.right; anchors.rightMargin: Theme.spacingM
                        anchors.verticalCenter: parent.verticalCenter
                        StyledText { width: parent.width; elide: Text.ElideRight; text: root.ahora.toLocaleDateString(Qt.locale("es_ES"), "dddd, dd/MM/yy"); font.pixelSize: Theme.fontSizeLarge; color: Theme.surfaceText }
                        Row {
                            spacing: Theme.spacingXS
                            DIcon { name: WeatherService.weather.available ? WeatherService.getWeatherIcon(WeatherService.weather.wCode) : "cloud"; size: 18; color: Theme.surfaceVariantText }
                            StyledText {
                                text: WeatherService.weather.available ? (Math.round(WeatherService.weather.temp) + "°C  " + WeatherService.weather.city) : "Ubicación no establecida"
                                font.pixelSize: Theme.fontSizeMedium; color: Theme.surfaceVariantText
                            }
                        }
                    }
                }
            }

            Grid {
                id: rejilla
                width: (parent.width - parent.spacing) * 0.45
                height: parent.height
                columns: 2
                spacing: Theme.spacingM
                readonly property real celdaW: (width - spacing) / 2
                readonly property real celdaH: (height - spacing * 2) / 3

                Interruptor {
                    width: rejilla.celdaW; height: rejilla.celdaH
                    icono: NetworkService.wifiEnabled ? "wifi" : "wifi_off"
                    texto: NetworkService.wifiConnected ? NetworkService.currentWifiSSID : "Wi-Fi"
                    activo: NetworkService.wifiEnabled
                    onPulsado: NetworkService.toggleWifiRadio()
                }
                Interruptor {
                    width: rejilla.celdaW; height: rejilla.celdaH
                    icono: "bluetooth"; texto: "Bluetooth"
                    activo: BluetoothService.adapter?.enabled ?? false
                    onPulsado: BluetoothService.toggleBluetooth()
                }
                Interruptor {
                    width: rejilla.celdaW; height: rejilla.celdaH
                    icono: "coffee"; texto: "Cafeína"
                    activo: SessionService.idleInhibited
                    onPulsado: SessionService.toggleIdleInhibit()
                }
                Interruptor {
                    width: rejilla.celdaW; height: rejilla.celdaH
                    icono: "bedtime"; texto: "Luz nocturna"
                    activo: NightModeService.nightModeEnabled
                    onPulsado: NightModeService.toggleNightMode()
                }
                Interruptor {
                    width: rejilla.celdaW; height: rejilla.celdaH
                    icono: SessionData.doNotDisturb ? "notifications_off" : "notifications"; texto: "No molestar"
                    activo: SessionData.doNotDisturb
                    onPulsado: SessionData.setDoNotDisturb(!SessionData.doNotDisturb)
                }
                Interruptor {
                    width: rejilla.celdaW; height: rejilla.celdaH
                    icono: root.perfil === "performance" ? "bolt" : root.perfil === "power-saver" ? "eco" : "balance"
                    texto: root.perfil === "performance" ? "Rendimiento" : root.perfil === "power-saver" ? "Ahorro" : "Equilibrado"
                    activo: root.perfil !== "" && root.perfil !== "balanced"
                    onPulsado: PowerProfileWatcher.cycleProfile()
                }
            }
        }

        // idioma del teclado
        Tarjeta {
            id: tTeclado
            width: parent.width; height: 72
            Row {
                x: Theme.spacingL; anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spacingM
                DIcon { anchors.verticalCenter: parent.verticalCenter; name: "keyboard"; size: 26; color: Theme.primary }
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Teclado"; font.pixelSize: Theme.fontSizeLarge; font.weight: Font.DemiBold; color: Theme.surfaceText }
            }
            Row {
                anchors.right: parent.right; anchors.rightMargin: Theme.spacingL
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spacingS
                Repeater {
                    model: [
                        { codigo: "es", texto: "Español" },
                        { codigo: "us", texto: "EE. UU." },
                        { codigo: "intl", texto: "EE. UU. intl (ñ con AltGr)" }
                    ]
                    delegate: Rectangle {
                        id: p
                        required property var modelData
                        readonly property bool activo: root.teclado === modelData.codigo
                        width: et.implicitWidth + Theme.spacingL * 2; height: 40
                        radius: 20
                        color: activo ? Theme.primary : (pm.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)
                        StyledText { id: et; anchors.centerIn: parent; text: p.modelData.texto; font.pixelSize: Theme.fontSizeMedium; color: p.activo ? Theme.primaryText : Theme.surfaceText }
                        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.ponerTeclado(p.modelData.codigo) }
                    }
                }
            }
        }
    }
}

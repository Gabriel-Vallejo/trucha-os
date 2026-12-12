import QtQuick
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Modals.Common
import qs.Modules.Plugins

// Dueño de las dos ventanas del hub. Se abren por IPC:
//   dms ipc call truchaHub toggle    (Super+A)
//   dms ipc call truchaClip toggle   (Super+V)
PluginComponent {
    id: root

    function toggleModal(modal) {
        if (modal.shouldBeVisible)
            modal.close();
        else {
            modal.open();
            modal.contentLoader?.item?.reset?.();
        }
    }

    DModal {
        id: clipModal
        layerNamespace: "dms:trucha-clip"
        visible: false
        keepContentLoaded: true
        modalWidth: Math.min(1080, screenWidth - Theme.spacingL * 4)
        modalHeight: Math.min(820, screenHeight - Theme.spacingL * 4)
        enableShadow: true
        onBackgroundClicked: close()
        onOpened: ClipboardService.refresh()

        Ref {
            service: ClipboardService
            active: clipModal.shouldBeVisible
        }

        content: Component {
            PortapapelesContent {
                onCloseRequested: clipModal.close()
            }
        }
    }

    DModal {
        id: hubModal
        layerNamespace: "dms:trucha-hub"
        visible: false
        keepContentLoaded: true
        modalWidth: Math.min(880, screenWidth - Theme.spacingL * 4)
        modalHeight: Math.min(780, screenHeight - Theme.spacingL * 4)
        enableShadow: true
        onBackgroundClicked: close()

        content: Component {
            HubContent {
                visibleNow: hubModal.shouldBeVisible
                onCloseRequested: hubModal.close()
            }
        }
    }

    IpcHandler {
        target: "truchaClip"
        function toggle(): string {
            root.toggleModal(clipModal);
            return "ok";
        }
    }

    IpcHandler {
        target: "truchaHub"
        function toggle(): string {
            root.toggleModal(hubModal);
            return "ok";
        }
    }
}

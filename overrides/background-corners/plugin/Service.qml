import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

Item {
  id: root

  property var shell: null
  property var manifest: null

  property real rounding: 0
  property real roundingPower: 2.0
  property real borderSize: 0
  property bool borderPartOfWindow: true
  property bool refreshPending: false

  readonly property real effectiveRadius: {
    if (rounding <= 0) return 0
    const p = Math.max(1.0, roundingPower)
    const base = rounding * (p / 2.0)
    if (!borderPartOfWindow && borderSize > 0) {
      const correction = borderSize * (Math.SQRT2 - 1.0) * Math.max(2.0 - p, 0.0)
      return Math.max(0, base + borderSize - correction)
    }
    return base
  }

  readonly property int cornerBoxSize: effectiveRadius > 0 ? Math.ceil(effectiveRadius) + 4 : 1

  function refresh() {
    if (hyprctlProc.running) {
      refreshPending = true
      return
    }
    hyprctlProc.running = true
  }

  function applyBatchOptionsJson(raw) {
    const chunks = String(raw || "").trim().split(/\n\s*\n/)
    for (let i = 0; i < chunks.length; i++) {
      const chunk = chunks[i].trim()
      if (!chunk) continue
      try {
        const json = JSON.parse(chunk)
        if (json.option === "decoration:rounding") {
          const r = Number(json.int)
          if (isFinite(r) && r >= 0) root.rounding = r
        } else if (json.option === "decoration:rounding_power") {
          const p = Number(json.float)
          if (isFinite(p) && p >= 1.0) root.roundingPower = p
        } else if (json.option === "general:border_size") {
          const b = Number(json.int)
          if (isFinite(b) && b >= 0) root.borderSize = b
        } else if (json.option === "decoration:border_part_of_window") {
          root.borderPartOfWindow = (json.bool !== undefined) ? !!json.bool : (json.int !== 0)
        }
      } catch (e) {
      }
    }
  }

  Process {
    id: hyprctlProc
    command: [
      "hyprctl", "-j", "--batch",
      "getoption decoration:rounding ; getoption decoration:rounding_power ; getoption general:border_size ; getoption decoration:border_part_of_window"
    ]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyBatchOptionsJson(text)
    }
    onExited: {
      if (root.refreshPending) {
        root.refreshPending = false
        running = true
      }
    }
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event && String(event.name) === "configreloaded") root.refresh()
    }
  }

  Component.onCompleted: refresh()

  Variants {
    model: Quickshell.screens

    Scope {
      id: screenScope
      required property var modelData

      Variants {
        model: [
          { atLeft: true,  atTop: true  },
          { atLeft: false, atTop: true  },
          { atLeft: true,  atTop: false },
          { atLeft: false, atTop: false }
        ]

        PanelWindow {
          id: cornerWindow
          required property var modelData

          screen: screenScope.modelData
          visible: root.effectiveRadius > 0
          color: "transparent"
          surfaceFormat.opaque: false

          anchors {
            left: modelData.atLeft
            right: !modelData.atLeft
            top: modelData.atTop
            bottom: !modelData.atTop
          }

          implicitWidth: root.cornerBoxSize
          implicitHeight: root.cornerBoxSize

          WlrLayershell.namespace: "cllpse-background-corners"
          WlrLayershell.layer: WlrLayer.Bottom
          WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
          exclusionMode: ExclusionMode.Ignore
          mask: Region {}

          ShaderEffect {
            anchors.fill: parent
            readonly property real dpr: cornerWindow.screen ? cornerWindow.screen.devicePixelRatio : 1.0
            readonly property real boxSize: width * dpr
            readonly property real radius: root.effectiveRadius * dpr
            readonly property real roundingPower: root.roundingPower
            readonly property real cornerX: cornerWindow.modelData.atLeft ? 0.0 : 1.0
            readonly property real cornerY: cornerWindow.modelData.atTop ? 0.0 : 1.0
            fragmentShader: Qt.resolvedUrl("corner.frag.qsb")
          }
        }
      }
    }
  }
}

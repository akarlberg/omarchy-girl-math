import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Girl Math: translates what she says into actual math. The bar shows a
// calculator; clicking it opens a keyboard panel with a list of calculators
// on the left and, on the right, the input, "her math" and the actual math.
// Up/Down picks a calculator, Enter moves between fields, Esc closes.
// Nothing runs in the background and nothing is saved.
Panel {
  id: root
  moduleName: "kalle.girl-math"
  ipcTarget: "kalle.girl-math"

  property int modeIndex: 0
  property var inputs: Model.initialInputs()

  readonly property var mode: Model.modeAt(modeIndex)
  readonly property var result: Model.compute(mode.id, inputs[mode.id])
  readonly property color contentForeground: bar ? bar.foreground : Commons.Color.foreground
  readonly property string contentFontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property color herColor: Commons.Color.urgent
  readonly property color realColor: Commons.Color.accent

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function open() {
    root.controller.show()
    Qt.callLater(root.focusField, 0)
  }

  function setMode(index) {
    root.modeIndex = Math.max(0, Math.min(Model.MODES.length - 1, index))
    var content = panel.loadedContent
    if (!content) return
    var values = root.inputs[root.mode.id]
    content.fieldA.text = values[0]
    content.fieldB.text = values.length > 1 ? values[1] : ""
    focusField(0)
  }

  function setInput(field, text) {
    var next = Object.assign({}, root.inputs)
    var values = next[root.mode.id].slice()
    values[field] = String(text).slice(0, Model.MAX_INPUT)
    next[root.mode.id] = values
    root.inputs = next
  }

  function focusField(field) {
    var content = panel.loadedContent
    if (!content) return
    var target = field === 1 && root.mode.fields.length > 1 ? content.fieldB : content.fieldA
    target.forceActiveFocus()
    target.selectAll()
  }

  // Shared keys for both fields.
  function fieldKey(event, field) {
    if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
      setMode(root.modeIndex + (event.key === Qt.Key_Up ? -1 : 1))
    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      focusField(root.mode.fields.length > 1 ? 1 - field : field)
    } else if (event.key === Qt.Key_Escape) {
      root.close()
    } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
      root.switchPanel(event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier) ? -1 : 1)
    } else {
      return
    }
    event.accepted = true
  }

  function locale() { return Qt.locale(Commons.I18n.formatLocale) }

  function money(v) {
    return Commons.I18n.formatNumber(v, Math.round(v * 100) % 100 === 0 ? 0 : 2)
  }

  function format(kind, v) {
    switch (kind) {
    case "money": return money(v)
    case "time":
      var t = new Date(2000, 0, 1, Math.floor(v.minutes / 60), v.minutes % 60)
      var s = t.toLocaleTimeString(locale(), Locale.ShortFormat)
      return v.dayOffset > 0 ? strings.t("nextDay").arg(s) : s
    case "minutes":
      if (v < 60) return strings.tn("minutes", v).arg(Commons.I18n.formatNumber(v))
      return strings.t("hoursMinutes").arg(Commons.I18n.formatNumber(Math.floor(v / 60))).arg(Commons.I18n.formatNumber(v % 60))
    case "days": return strings.tn("days", v).arg(Commons.I18n.formatNumber(v, v % 1 === 0 ? 0 : 1))
    case "percent": return strings.t("percent").arg(Commons.I18n.formatNumber(v))
    case "day": return locale().dayName(v, Locale.LongFormat)
    }
    return ""
  }

  function tagged(rows, her) {
    return rows.map(function(r) { return { label: r.label, kind: r.kind, value: r.value, her: her } })
  }

  // Rows beyond the headline pair, her side first.
  function details(r) {
    if (!r) return []
    return tagged(r.her.slice(1), true).concat(tagged(r.real.slice(1), false))
  }

  // Bars only make sense when both headline numbers measure the same thing.
  function comparable(r) {
    if (!r) return false
    var a = r.her[0], b = r.real[0]
    var kinds = ["money", "minutes", "days"]
    return kinds.indexOf(a.kind) >= 0 && kinds.indexOf(b.kind) >= 0 && (Math.abs(a.value) + Math.abs(b.value)) > 0
  }

  function share(r, her) {
    if (!comparable(r)) return 0
    var a = Math.abs(r.her[0].value), b = Math.abs(r.real[0].value)
    return (her ? a : b) / Math.max(a, b)
  }

  function quipText(q) {
    if (!q) return strings.t("invalid")
    var s = strings.t(q.key)
    for (var i = 0; i < q.args.length; i++) s = s.arg(format(q.args[i].kind, q.args[i].value))
    return s
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰪚"
    tooltipText: root.opened ? "" : strings.t("tooltip")
    onPressed: function(b) { root.toggle() }
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: root.contentForeground
    font.family: root.contentFontFamily
    font.pixelSize: Style.font.body
  }

  component SectionHeader: Label {
    font.pixelSize: Style.font.caption
    font.bold: true
    font.capitalization: Font.AllUppercase
    font.letterSpacing: 1.2
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent ? panel.loadedContent.fieldA : null
    contentWidth: panel.fittedContentWidth(Style.space(620))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: Item {
      id: content
      property alias fieldA: fieldA
      property alias fieldB: fieldB
      anchors.fill: parent
      implicitHeight: Math.max(sidebar.implicitHeight, main.implicitHeight)

      readonly property color faint: Qt.alpha(root.contentForeground, 0.06)
      readonly property color hairline: Qt.alpha(root.contentForeground, 0.12)

      // A detail line: a dot in her or the real color, the label, the value.
      // The weekend strip shows the days away and strikes out the ones she adds.
      Component {
        id: rowDelegate

        Item {
          id: resultRow
          required property var modelData
          readonly property color tone: modelData.her ? root.herColor : root.realColor
          readonly property bool isStrip: modelData.kind === "daylist"
          width: main.width
          height: Math.max(rowLabel.implicitHeight, isStrip ? strip.implicitHeight : rowValue.implicitHeight) + Style.space(6)

          Rectangle {
            id: dot
            anchors.left: resultRow.left
            anchors.leftMargin: Style.space(4)
            anchors.verticalCenter: resultRow.verticalCenter
            width: Style.space(6)
            height: width
            radius: width / 2
            color: resultRow.tone
          }

          Label {
            id: rowLabel
            anchors.left: dot.right
            anchors.leftMargin: Style.space(10)
            anchors.right: resultRow.isStrip ? strip.left : rowValue.left
            anchors.rightMargin: Style.space(8)
            anchors.verticalCenter: resultRow.verticalCenter
            text: strings.t(resultRow.modelData.label)
            elide: Text.ElideRight
            opacity: 0.75
          }

          Label {
            id: rowValue
            visible: !resultRow.isStrip
            anchors.right: resultRow.right
            anchors.rightMargin: Style.space(4)
            anchors.verticalCenter: resultRow.verticalCenter
            text: resultRow.isStrip ? "" : root.format(resultRow.modelData.kind, resultRow.modelData.value)
            color: resultRow.tone
            font.bold: true
          }

          Row {
            id: strip
            visible: resultRow.isStrip
            anchors.right: resultRow.right
            anchors.rightMargin: Style.space(4)
            anchors.verticalCenter: resultRow.verticalCenter
            spacing: Style.space(4)

            Repeater {
              model: resultRow.isStrip ? resultRow.modelData.value : []

              delegate: Rectangle {
                id: dayChip
                required property var modelData
                width: dayText.implicitWidth + Style.space(12)
                height: dayText.implicitHeight + Style.space(6)
                radius: Style.cornerRadius
                color: dayChip.modelData.claimed ? Qt.alpha(root.herColor, 0.10) : Qt.alpha(root.realColor, 0.20)
                border.width: 1
                border.color: dayChip.modelData.claimed ? Qt.alpha(root.herColor, 0.7) : Qt.alpha(root.realColor, 0.35)

                Label {
                  id: dayText
                  anchors.centerIn: dayChip
                  text: root.locale().dayName(dayChip.modelData.day, Locale.ShortFormat) + (dayChip.modelData.half ? " ½" : "")
                  color: dayChip.modelData.claimed ? root.herColor : root.contentForeground
                  font.strikeout: dayChip.modelData.claimed
                  font.bold: !dayChip.modelData.claimed
                  font.pixelSize: Style.font.bodySmall
                }
              }
            }
          }
        }
      }

      // ---- Sidebar: badge, title and the calculators.
      Column {
        id: sidebar
        anchors.left: parent.left
        anchors.top: parent.top
        width: Style.space(180)
        spacing: Style.space(2)

        Item {
          width: sidebar.width
          height: Math.max(badge.height, titleColumn.implicitHeight) + Style.space(14)

          Rectangle {
            id: badge
            anchors.left: parent.left
            anchors.top: parent.top
            width: Style.space(38)
            height: width
            radius: Style.cornerRadius
            gradient: Gradient {
              orientation: Gradient.Vertical
              GradientStop { position: 0; color: Qt.alpha(root.herColor, 0.28) }
              GradientStop { position: 1; color: Qt.alpha(root.realColor, 0.28) }
            }
            border.width: 1
            border.color: content.hairline

            Label {
              anchors.centerIn: parent
              text: "󰪚"
              font.pixelSize: Style.font.display
              color: root.contentForeground
            }
          }

          Column {
            id: titleColumn
            anchors.left: badge.right
            anchors.leftMargin: Style.space(10)
            anchors.right: parent.right
            anchors.verticalCenter: badge.verticalCenter
            spacing: Style.space(1)

            Label {
              text: strings.t("title")
              font.pixelSize: Style.font.heading
              font.bold: true
            }
            Label {
              width: parent.width
              text: strings.t("subtitle")
              elide: Text.ElideRight
              opacity: 0.5
              font.pixelSize: Style.font.caption
            }
          }
        }

        Repeater {
          model: Model.MODES
          delegate: Rectangle {
            id: modeRow
            required property var modelData
            required property int index
            readonly property bool current: root.modeIndex === index
            width: sidebar.width
            height: Style.spacing.popupRowHeight + Style.space(4)
            radius: Style.cornerRadius
            color: current ? Qt.alpha(root.realColor, 0.14) : (modeMouse.containsMouse ? Style.hoverFill : "transparent")

            Rectangle {
              visible: modeRow.current
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(3)
              height: parent.height * 0.55
              radius: width / 2
              color: root.realColor
            }

            Label {
              id: modeIcon
              anchors.left: parent.left
              anchors.leftMargin: Style.spacing.controlPaddingX + Style.space(2)
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(18)
              horizontalAlignment: Text.AlignHCenter
              text: modeRow.modelData.icon
              color: modeRow.current ? root.realColor : root.contentForeground
              opacity: modeRow.current ? 1 : 0.6
            }
            Label {
              anchors.left: modeIcon.right
              anchors.leftMargin: Style.space(8)
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              text: strings.t("mode." + modeRow.modelData.id)
              elide: Text.ElideRight
              font.bold: modeRow.current
              opacity: modeRow.current ? 1 : 0.7
            }
            MouseArea {
              id: modeMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.setMode(modeRow.index)
            }
          }
        }
      }

      Rectangle {
        id: divider
        anchors.left: sidebar.right
        anchors.leftMargin: Style.space(14)
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 1
        color: content.hairline
      }

      // ---- The calculator.
      Column {
        id: main
        anchors.left: divider.right
        anchors.leftMargin: Style.space(16)
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(8)

        SectionHeader {
          width: parent.width
          text: strings.t(root.mode.id + ".field") + (root.mode.fields.length > 1 ? "  ·  " + strings.t(root.mode.id + ".field2") : "")
          elide: Text.ElideRight
          opacity: 0.55
        }

        Row {
          width: parent.width
          spacing: Style.space(8)
          readonly property real half: (width - spacing) / 2

          TextField {
            id: fieldA
            width: fieldB.visible ? parent.half : parent.width
            text: root.inputs[root.mode.id][0]
            placeholderText: strings.t(root.mode.id + ".placeholder")
            foreground: root.contentForeground
            font.pixelSize: Style.font.title
            maximumLength: Model.MAX_INPUT
            onTextEdited: root.setInput(0, text)
            Keys.onPressed: function(event) { root.fieldKey(event, 0) }
          }
          TextField {
            id: fieldB
            visible: root.mode.fields.length > 1
            width: parent.half
            text: visible ? root.inputs[root.mode.id][1] : ""
            placeholderText: visible ? strings.t(root.mode.id + ".field2") : ""
            foreground: root.contentForeground
            font.pixelSize: Style.font.title
            maximumLength: Model.MAX_INPUT
            onTextEdited: root.setInput(1, text)
            Keys.onPressed: function(event) { root.fieldKey(event, 1) }
          }
        }

        // ---- Hero: her number, struck out, and what it really is.
        Rectangle {
          id: hero
          width: parent.width
          height: heroColumn.implicitHeight + Style.space(28)
          radius: Style.cornerRadius
          color: content.faint
          border.width: 1
          border.color: content.hairline

          Column {
            id: heroColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Style.space(14)
            spacing: Style.space(12)

            Label {
              visible: !root.result
              width: parent.width
              text: strings.t("invalid")
              color: root.herColor
              wrapMode: Text.Wrap
              font.pixelSize: Style.font.title
            }

            Item {
              visible: !!root.result
              width: parent.width
              height: Math.max(herSide.implicitHeight, realSide.implicitHeight)
              readonly property real side: (width - arrow.width - Style.space(16)) / 2

              Column {
                id: herSide
                anchors.left: parent.left
                width: parent.side
                spacing: Style.space(2)

                SectionHeader { text: strings.t("herMath"); color: root.herColor }
                Label {
                  width: parent.width
                  text: root.result ? root.format(root.result.her[0].kind, root.result.her[0].value) : ""
                  color: root.herColor
                  font.pixelSize: Style.font.display
                  font.bold: true
                  font.strikeout: true
                  fontSizeMode: Text.HorizontalFit
                  minimumPixelSize: Style.font.body
                  opacity: 0.85
                }
                Label {
                  width: parent.width
                  text: root.result ? strings.t(root.result.her[0].label) : ""
                  elide: Text.ElideRight
                  opacity: 0.55
                  font.pixelSize: Style.font.bodySmall
                }
              }

              Label {
                id: arrow
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                text: Commons.I18n.rightToLeft ? "󰁍" : "󰁔"
                font.pixelSize: Style.font.display
                opacity: 0.35
              }

              Column {
                id: realSide
                anchors.right: parent.right
                width: parent.side
                spacing: Style.space(2)

                SectionHeader { width: parent.width; horizontalAlignment: Text.AlignRight; text: strings.t("realMath"); color: root.realColor }
                Label {
                  width: parent.width
                  horizontalAlignment: Text.AlignRight
                  text: root.result ? root.format(root.result.real[0].kind, root.result.real[0].value) : ""
                  color: root.realColor
                  font.pixelSize: Style.font.display
                  font.bold: true
                  fontSizeMode: Text.HorizontalFit
                  minimumPixelSize: Style.font.body
                }
                Label {
                  width: parent.width
                  horizontalAlignment: Text.AlignRight
                  text: root.result ? strings.t(root.result.real[0].label) : ""
                  elide: Text.ElideRight
                  opacity: 0.55
                  font.pixelSize: Style.font.bodySmall
                }
              }
            }

            // The reality check: both numbers as bars on the same scale.
            Column {
              visible: root.comparable(root.result)
              width: parent.width
              spacing: Style.space(5)

              Repeater {
                model: [true, false]
                delegate: Rectangle {
                  id: track
                  required property bool modelData
                  width: parent.width
                  height: Style.space(6)
                  radius: height / 2
                  color: content.faint

                  Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.max(track.height, track.width * root.share(root.result, track.modelData))
                    radius: track.radius
                    color: track.modelData ? root.herColor : root.realColor
                    opacity: root.share(root.result, track.modelData) > 0 ? 1 : 0.25
                    Behavior on width {
                      NumberAnimation { duration: Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
                    }
                  }
                }
              }
            }
          }
        }

        // ---- The rest of the numbers.
        Column {
          visible: root.details(root.result).length > 0
          width: parent.width
          spacing: 0
          Repeater {
            model: root.details(root.result)
            delegate: rowDelegate
          }
        }

        // ---- The one-liner.
        Rectangle {
          visible: !!root.result
          width: parent.width
          height: quip.implicitHeight + Style.space(20)
          radius: Style.cornerRadius
          color: Qt.alpha(root.realColor, 0.08)

          Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.margins: Style.space(6)
            width: Style.space(3)
            radius: width / 2
            color: root.realColor
          }

          Label {
            id: quoteMark
            anchors.left: parent.left
            anchors.leftMargin: Style.space(16)
            anchors.top: parent.top
            anchors.topMargin: Style.space(9)
            text: "󰝗"
            color: root.realColor
            font.pixelSize: Style.font.title
          }

          Label {
            id: quip
            anchors.left: quoteMark.right
            anchors.leftMargin: Style.space(8)
            anchors.right: parent.right
            anchors.rightMargin: Style.space(12)
            anchors.verticalCenter: parent.verticalCenter
            text: root.quipText(root.result ? root.result.quip : null)
            wrapMode: Text.Wrap
            font.italic: true
            opacity: 0.85
          }
        }

        // ---- Keys and the fine print.
        Flow {
          width: parent.width
          spacing: Style.space(12)

          Repeater {
            model: [["↑↓", "key.mode"], ["Enter", "key.next"], ["Esc", "key.close"]]
            delegate: Row {
              id: keyHint
              required property var modelData
              spacing: Style.space(5)

              Rectangle {
                width: capText.implicitWidth + Style.space(10)
                height: capText.implicitHeight + Style.space(4)
                radius: Math.max(2, Style.cornerRadius / 2)
                color: content.faint
                border.width: 1
                border.color: content.hairline

                Label {
                  id: capText
                  anchors.centerIn: parent
                  text: keyHint.modelData[0]
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  opacity: 0.8
                }
              }
              Label {
                anchors.verticalCenter: parent.verticalCenter
                text: strings.t(keyHint.modelData[1])
                font.pixelSize: Style.font.caption
                opacity: 0.5
              }
            }
          }
        }

        Label {
          width: parent.width
          text: strings.t("disclaimer")
          wrapMode: Text.Wrap
          opacity: 0.35
          font.pixelSize: Style.font.caption
          font.italic: true
        }
      }
    }
  }
}

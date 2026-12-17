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
    font.letterSpacing: 1
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent ? panel.loadedContent.fieldA : null
    contentWidth: panel.fittedContentWidth(Style.space(580))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: Item {
      id: content
      property alias fieldA: fieldA
      property alias fieldB: fieldB
      anchors.fill: parent
      implicitHeight: Math.max(sidebar.implicitHeight, main.implicitHeight)

      // One "label ……… value" line of a result section. The weekend strip
      // shows the days away in the accent and the day she adds struck out.
      Component {
        id: rowDelegate

        Item {
          id: resultRow
          required property var modelData
          readonly property color tone: modelData.her ? root.herColor : root.realColor
          readonly property bool isStrip: modelData.kind === "daylist"
          width: main.width
          height: Math.max(rowLabel.implicitHeight, isStrip ? strip.implicitHeight : rowValue.implicitHeight)

          Label {
            id: rowLabel
            anchors.left: resultRow.left
            anchors.right: resultRow.isStrip ? strip.left : rowValue.left
            anchors.rightMargin: Style.space(8)
            anchors.verticalCenter: resultRow.verticalCenter
            text: strings.t(resultRow.modelData.label)
            elide: Text.ElideRight
            opacity: 0.8
          }

          Label {
            id: rowValue
            visible: !resultRow.isStrip
            anchors.right: resultRow.right
            anchors.verticalCenter: resultRow.verticalCenter
            text: resultRow.isStrip ? "" : root.format(resultRow.modelData.kind, resultRow.modelData.value)
            color: resultRow.tone
            font.bold: true
          }

          Row {
            id: strip
            visible: resultRow.isStrip
            anchors.right: resultRow.right
            anchors.verticalCenter: resultRow.verticalCenter
            spacing: Style.space(4)

            Repeater {
              model: resultRow.isStrip ? resultRow.modelData.value : []

              delegate: Rectangle {
                id: dayChip
                required property var modelData
                width: dayText.implicitWidth + Style.space(10)
                height: dayText.implicitHeight + Style.space(4)
                radius: Style.cornerRadius
                color: dayChip.modelData.claimed ? "transparent" : Qt.alpha(root.realColor, 0.18)
                border.width: dayChip.modelData.claimed ? 1 : 0
                border.color: root.herColor

                Label {
                  id: dayText
                  anchors.centerIn: dayChip
                  text: root.locale().dayName(dayChip.modelData.day, Locale.ShortFormat) + (dayChip.modelData.half ? " ½" : "")
                  color: dayChip.modelData.claimed ? root.herColor : root.contentForeground
                  font.strikeout: dayChip.modelData.claimed
                  font.pixelSize: Style.font.bodySmall
                }
              }
            }
          }
        }
      }

      // ---- Calculators.
      Column {
        id: sidebar
        anchors.left: parent.left
        anchors.top: parent.top
        width: Style.space(170)
        spacing: Style.space(2)

        Label {
          text: strings.t("title")
          font.pixelSize: Style.font.subtitle
          font.bold: true
          bottomPadding: Style.space(8)
        }

        Repeater {
          model: Model.MODES
          delegate: Rectangle {
            id: modeRow
            required property var modelData
            required property int index
            readonly property bool current: root.modeIndex === index
            width: sidebar.width
            height: Style.spacing.popupRowHeight
            radius: Style.cornerRadius
            color: current ? Style.selectedFill : (modeMouse.containsMouse ? Style.hoverFill : "transparent")

            Label {
              id: modeIcon
              anchors.left: parent.left
              anchors.leftMargin: Style.spacing.controlPaddingX
              anchors.verticalCenter: parent.verticalCenter
              text: modeRow.modelData.icon
              color: modeRow.current ? root.realColor : root.contentForeground
            }
            Label {
              anchors.left: modeIcon.right
              anchors.leftMargin: Style.space(8)
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              text: strings.t("mode." + modeRow.modelData.id)
              elide: Text.ElideRight
              opacity: modeRow.current ? 1 : 0.75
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

      // ---- The calculator.
      Column {
        id: main
        anchors.left: sidebar.right
        anchors.leftMargin: Style.space(16)
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(6)

        Label {
          text: strings.t(root.mode.id + ".field")
          width: parent.width
          wrapMode: Text.Wrap
          opacity: 0.8
        }
        TextField {
          id: fieldA
          width: parent.width
          text: root.inputs[root.mode.id][0]
          placeholderText: strings.t(root.mode.id + ".placeholder")
          foreground: root.contentForeground
          maximumLength: Model.MAX_INPUT
          onTextEdited: root.setInput(0, text)
          Keys.onPressed: function(event) { root.fieldKey(event, 0) }
        }

        Label {
          visible: root.mode.fields.length > 1
          text: visible ? strings.t(root.mode.id + ".field2") : ""
          opacity: 0.8
        }
        TextField {
          id: fieldB
          visible: root.mode.fields.length > 1
          width: parent.width
          text: visible ? root.inputs[root.mode.id][1] : ""
          placeholderText: visible ? strings.t(root.mode.id + ".placeholder2") : ""
          foreground: root.contentForeground
          maximumLength: Model.MAX_INPUT
          onTextEdited: root.setInput(1, text)
          Keys.onPressed: function(event) { root.fieldKey(event, 1) }
        }

        Item { width: 1; height: Style.space(4) }

        SectionHeader { visible: !!root.result; text: strings.t("herMath"); color: root.herColor }
        Repeater {
          model: root.result ? root.tagged(root.result.her, true) : []
          delegate: rowDelegate
        }

        Item { width: 1; height: Style.space(4); visible: !!root.result }

        SectionHeader { visible: !!root.result; text: strings.t("realMath"); color: root.realColor }
        Repeater {
          model: root.result ? root.tagged(root.result.real, false) : []
          delegate: rowDelegate
        }

        Item { width: 1; height: Style.space(4) }

        Label {
          width: parent.width
          text: root.quipText(root.result ? root.result.quip : null)
          wrapMode: Text.Wrap
          font.italic: true
          color: root.result ? root.contentForeground : root.herColor
          opacity: root.result ? 0.7 : 1
        }

        Item { width: 1; height: Style.space(6) }

        Label {
          width: parent.width
          text: strings.t("hint") + "\n" + strings.t("disclaimer")
          wrapMode: Text.Wrap
          opacity: 0.45
          font.pixelSize: Style.font.caption
        }
      }
    }
  }
}

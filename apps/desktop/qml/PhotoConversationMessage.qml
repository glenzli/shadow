pragma ComponentBehavior: Bound
pragma Translator: "PhotoConversation"

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: message
    required property string body
    property bool fromUser: false
    implicitHeight: row.implicitHeight

    function formattedReply(text) {
        // Only emit local formatting. A reply cannot add a link, image, or HTML resource.
        return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
            .replace(/^#{1,4}[ \t]+([^\r\n]+)$/gm, "<b>$1</b>")
            .replace(/\*\*([^*\r\n]+)\*\*/g, "<b>$1</b>")
            .replace(/^[*-][ \t]+/gm, "• ")
            .replace(/\r?\n/g, "<br>")
    }

    RowLayout {
        id: row
        anchors.right: parent.right
        width: message.fromUser ? Math.round(message.width * 0.88) : message.width
        spacing: 8

        Rectangle {
            visible: !message.fromUser
            Layout.alignment: Qt.AlignTop
            implicitWidth: 26
            implicitHeight: 26
            radius: Theme.controlRadius
            color: Theme.accentSurface
            ShadowIcon {
                anchors.centerIn: parent
                source: "qrc:/icons/ai-conversation.svg"
                size: 15
                color: Theme.accentSelectionText
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            Label {
                text: message.fromUser ? qsTr("You") : qsTr("AI")
                Layout.alignment: message.fromUser ? Qt.AlignRight : Qt.AlignLeft
                color: Theme.textMuted
                font.pixelSize: Theme.fontMeta
                font.weight: Font.DemiBold
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: bodyText.contentHeight + (message.fromUser ? 18 : 0)
                color: message.fromUser ? Theme.accentSurfaceQuiet : Theme.transparent
                border.color: message.fromUser ? Theme.border : Theme.transparent
                radius: 11

                TextEdit {
                    id: bodyText
                    anchors.fill: parent
                    anchors.margins: message.fromUser ? 9 : 0
                    text: message.fromUser ? message.body : message.formattedReply(message.body)
                    textFormat: message.fromUser ? TextEdit.PlainText : TextEdit.RichText
                    wrapMode: TextEdit.Wrap
                    readOnly: true
                    selectByMouse: true
                    activeFocusOnPress: true
                    color: Theme.textPrimary
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.selectionForeground
                    font.pixelSize: Theme.fontBody
                }
            }
        }
    }
}

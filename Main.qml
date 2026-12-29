import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtQuick.Dialogs

ApplicationWindow {
    id: win
    visible: true
    width: 390; height: 780
    title: "أمانتي"
    Material.theme: Material.Light
    Material.accent: "#640023"
    Material.primary: "#640023"
    LayoutMirroring.enabled: true
    LayoutMirroring.childrenInherit: true

    readonly property var types: ["وارد", "صادر", "شكوى"]
    readonly property var icons: ({ "وارد": "📥", "صادر": "📤", "شكوى": "📝" })
    property int editing: -1
    property url attached

    function clearForm() {
        editing = -1; attached = ""
        serial.text = ""; party.text = ""; subject.text = ""; place.text = ""; words.text = ""
        type.currentIndex = 0; status.currentIndex = 0
        date.text = Qt.formatDate(new Date(), "yyyy-MM-dd")
    }
    function edit(d) {
        clearForm()
        editing = d.index
        type.currentIndex = types.indexOf(d.type); status.currentIndex = status.model.indexOf(d.status)
        serial.text = d.serial; party.text = d.party || ""; date.text = d.date || ""
        subject.text = d.subject; place.text = d.place || ""; words.text = d.words || ""
        tabs.currentIndex = 1
    }
    function say(text) { message.text = text; info.open() }

    component Field: TextField {
        Layout.fillWidth: true
        inputMethodHints: Qt.ImhNoPredictiveText
    }
    component Wide: Button { Layout.fillWidth: true }

    header: ToolBar {
        Label { anchors.centerIn: parent; text: "📁 أمانتي"; color: "white"; font.pixelSize: 22 }
    }
    footer: TabBar {
        id: tabs
        TabButton { text: "🏠 الرئيسية" }
        TabButton { text: "➕ تسجيل" }
        TabButton { text: "🔎 السجل" }
    }

    StackLayout {
        anchors.fill: parent
        anchors.margins: 14
        currentIndex: tabs.currentIndex

        ColumnLayout {
            spacing: 10
            Label { text: "مرحبًا بكم في أمانتي"; font.pixelSize: 20; Layout.alignment: Qt.AlignHCenter }
            Repeater {
                model: win.types
                Pane {
                    required property string modelData
                    Layout.fillWidth: true
                    Material.elevation: 2
                    Label { text: win.icons[modelData] + " " + modelData + ": " + (store.revision, store.count(modelData)); font.pixelSize: 20 }
                }
            }
            Wide { text: "حفظ نسخة احتياطية"; onClicked: saveDialog.open() }
            Wide { text: "استعادة نسخة"; onClicked: openBackup.open() }
            Item { Layout.fillHeight: true }
        }

        ScrollView {
            id: scroll
            clip: true
            contentWidth: availableWidth
            ColumnLayout {
                width: scroll.availableWidth
                spacing: 8
                ComboBox { id: type; Layout.fillWidth: true; model: win.types }
                Field { id: serial; placeholderText: "الرقم الداخلي *" }
                Field { id: party; placeholderText: "الجهة المرسلة أو المرسل إليها" }
                Field { id: date; placeholderText: "التاريخ" }
                Field { id: subject; placeholderText: "الموضوع *" }
                ComboBox { id: status; Layout.fillWidth: true; model: ["قيد المعالجة", "في الانتظار", "مكتملة"] }
                Field { id: place; placeholderText: "مكان حفظ الأصل" }
                Field { id: words; placeholderText: "كلمات من الوثيقة (للبحث)" }
                Wide { text: win.attached.toString() ? "📎 تم اختيار ملف" : "📎 إرفاق ملف"; onClicked: pick.open() }
                Wide {
                    text: "💾 حفظ"
                    highlighted: true
                    onClicked: {
                        const error = store.save({ type: type.currentText, serial: serial.text, party: party.text, date: date.text,
                            subject: subject.text, status: status.currentText, place: place.text, words: words.text }, win.editing, win.attached)
                        if (error) { win.say(error) } else { win.clearForm(); win.say("تم الحفظ") }
                    }
                }
                Wide { text: "مسح الخانات"; onClicked: win.clearForm() }
            }
        }

        ColumnLayout {
            Field { id: query; placeholderText: "ابحث بأي كلمة..." }
            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true
                clip: true; spacing: 8
                model: (store.revision, store.search(query.text))
                delegate: Pane {
                    id: card
                    required property var modelData
                    width: ListView.view.width
                    Material.elevation: 2
                    ColumnLayout {
                        width: parent.width
                        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; font.bold: true; textFormat: Text.PlainText
                            text: win.icons[card.modelData.type] + " " + card.modelData.serial + " — " + card.modelData.subject }
                        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; textFormat: Text.PlainText
                            text: [card.modelData.party, card.modelData.date, card.modelData.status, card.modelData.fileName].filter(x => x).join(" • ") }
                        RowLayout {
                            Button { text: "تعديل"; onClicked: win.edit(card.modelData) }
                            Button { text: "حذف"; onClicked: { confirm.index = card.modelData.index; confirm.open() } }
                        }
                    }
                }
            }
        }
    }

    Dialog {
        id: info
        anchors.centerIn: parent
        standardButtons: Dialog.Ok
        Label { id: message }
    }
    Dialog {
        id: confirm
        property int index: -1
        anchors.centerIn: parent
        standardButtons: Dialog.Yes | Dialog.No
        Label { text: "هل تريد حذف هذا السجل؟" }
        onAccepted: { win.clearForm(); store.remove(index) }
    }
    FileDialog { id: pick; onAccepted: win.attached = selectedFile }
    FileDialog { id: saveDialog; fileMode: FileDialog.SaveFile; onAccepted: win.say(store.backup(selectedFile)) }
    FileDialog { id: openBackup; onAccepted: win.say(store.restore(selectedFile)) }
    Component.onCompleted: clearForm()
}

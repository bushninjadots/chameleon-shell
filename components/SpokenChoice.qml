import QtQuick

// SpokenChoice — says what is chosen to a screen reader. For panels where the arrow keys move a highlight and the keyboard
// stays in one place (the search field, the panel itself): a reader only follows the keyboard, so it would hear nothing.
// Bind `text` to the name of the chosen thing and `active` to the panel being open; without a reader this costs nothing.
Item {
    id: spoken
    property string text: ""
    property bool active: true
    visible: false
    Accessible.role: Accessible.StaticText      // never "ignored": Qt then loses what it says. Not visible, so a reader does not find it
    function say() { if (active && text !== "") spoken.Accessible.announce(text, Accessible.Assertive) }
    onTextChanged: say()
    onActiveChanged: say()
    Component.onCompleted: say()
}

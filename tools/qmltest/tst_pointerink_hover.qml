import QtQuick
import QtTest
import "../../components" as C

// PointerInkLayer is an overlay over whole panels (bars, popouts, Bento, SYS.CFG…). A HoverHandler on an item stacked
// over a panel starves every HoverHandler and MouseArea hover beneath it on Qt 6.12, so the layer watches from the
// window's root item instead. This checks the layer still sees the pointer (in its own coordinates, only inside its
// bounds) and the panel under it still gets hover. Run:
//   QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -import tools/qmltest/stub -input tools/qmltest/tst_pointerink_hover.qml

Item {
    id: top
    width: 400; height: 300
    Item {
        id: panel
        anchors.fill: parent
        HoverHandler { id: under; blocking: false }
        MouseArea { id: button; x: 100; y: 50; width: 150; height: 150; hoverEnabled: true }
    }
    // mounted the way BarPopoutChrome does: through a Loader stacked over the panel
    Loader { id: ld; x: 40; y: 20; width: 300; height: 240; z: 61; sourceComponent: C.PointerInkLayer {} }

    TestCase {
        name: "PointerInkHover"
        when: windowShown
        function sweep(x, y) { for (let i = 0; i < 8; i++) { mouseMove(top, x + i * 10, y + i * 5); wait(20) } }
        function test_layer_and_panel_both_hover() {
            sweep(120, 80)                                          // ends at (190, 115) in the window
            verify(ld.item.hovered, "layer sees the pointer")
            compare(ld.item.pointerPos.x, 150); compare(ld.item.pointerPos.y, 95)   // in the layer's coordinates
            verify(under.hovered, "panel HoverHandler under the layer")
            verify(button.containsMouse, "MouseArea hover under the layer")
        }
        function test_outside_bounds() {
            sweep(300, 240)                                         // ends at (370, 275): past the layer (to 340, 260), inside the window
            verify(!ld.item.hovered, "outside the layer is not 'hovered'")
            verify(under.hovered, "the panel still is")
        }
    }
}

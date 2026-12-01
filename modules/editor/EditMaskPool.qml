import QtQuick
import Quickshell

// EditMaskPool — static 36-slot Region pool so Quickshell masks cover all always-on notch grips & resize handles.
Region {
    id: pool
    required property var rects
    function rAt(i) { const a = rects || []; return i < a.length ? a[i] : ({ x: 0, y: 0, w: 0, h: 0 }) }

    Region { readonly property var r: pool.rAt(0);  x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(1);  x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(2);  x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(3);  x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(4);  x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(5);  x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(6);  x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(7);  x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(8);  x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(9);  x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(10); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(11); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(12); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(13); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(14); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(15); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(16); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(17); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(18); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(19); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(20); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(21); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(22); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(23); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(24); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(25); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(26); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(27); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(28); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(29); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(30); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(31); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(32); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(33); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(34); x: r.x; y: r.y; width: r.w; height: r.h }
    Region { readonly property var r: pool.rAt(35); x: r.x; y: r.y; width: r.w; height: r.h }
}

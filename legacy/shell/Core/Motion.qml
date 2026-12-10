pragma Singleton

import QtQuick
import Quickshell

// Corvantium motion language.
//
// Three speeds only: a snappy acknowledgement, a surface transition, and a
// deliberate spatial move. Everything uses decelerating curves so motion lands
// softly instead of stopping. When reduced motion is requested every duration
// collapses to zero, which keeps all state changes intact.
Scope {
    id: motion

    property bool reduced: Theme.reducedMotion

    readonly property int instant: reduced ? 0 : 90
    readonly property int quick: reduced ? 0 : 150
    readonly property int base: reduced ? 0 : 230
    readonly property int slow: reduced ? 0 : 340
    readonly property int spatial: reduced ? 0 : 460

    readonly property int outCurve: Easing.OutCubic
    readonly property int outQuint: Easing.OutQuint
    readonly property int inOutCurve: Easing.InOutCubic
    readonly property int settle: Easing.OutBack

    // Stagger used by lists so items arrive in sequence rather than together.
    readonly property int stagger: reduced ? 0 : 34

    function duration(baseValue) {
        return reduced ? 0 : baseValue;
    }
}

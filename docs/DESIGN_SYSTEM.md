# Design system
Use SF Pro and rounded numeric metrics, a quiet warm canvas, graphite text and restrained evergreen accents. Dark surfaces preserve board contrast. Ivory and ink silhouettes carry an opposing contour. Draw pieces with normalized vector paths and keep thin details secondary. Use SF Symbols for utility actions.

The board is the focal point. Rank and file order follow the solver. Mark selection with a frame, targets with dots or capture rings, and checks and escapes with separate shapes. Reserve motion for feedback, respect reduced motion and use labels alongside color. The watch favors a full-width board, Crown focus and scrollable details. Phone layouts use native navigation, scalable headings, generous margins and compact metrics. Review empty, failed, loading, solving and complete states in previews and on simulators.

## Components and states

| Component | Behavior |
| --- | --- |
| Daily meter | Numerator is solved runs today. The ring saturates at the goal while the number can exceed it. |
| Board | White starts at the bottom for White to move. Rotate the mapping through 180 degrees for Black. Pieces remain upright. |
| Selection | Yellow fill and dark inset frame. An empty target gets a dot and a capture gets a ring. The Crown cursor has a separate white border. |
| Explanation | Orange marks checker and king. A dotted ray connects them. Crosses mark adjacent squares. Tap one to identify guards or the occupying piece. |
| Feedback | A wrong move leaves the same position, shows text and permits another try. Successful play reveals notation and the explanation action. |
| Demo | A persistent exit control labels example history. Leaving demo restores the local bookmark and live attempt list. |

The reusable palette and piece paths live in [DesignSystem](../Packages/Sources/DesignSystem). [Icon.swift](../Scripts/Icon.swift) renders the same knight in the remaining arc of a training ring. The app icons in the asset catalogues are pre-rendered. SwiftUI previews cover loading, failures, empty progress, active play, checkmate, explanation, settings, trends and widget families. System controls take their language from the platform. App text follows the in-app language preference.

// Khung vát góc (trên-trái, dưới-phải) với viền neon chạy vòng
import QtQuick
import QtQuick.Shapes

Item {
    id: frame

    property real cut: 18
    property bool spinning: true
    property real angle: 0

    function outline(inset: real): var {
        const w = width, h = height;
        const c = cut + inset * 0.414; // giữ viền đều ở cạnh chéo
        return [
            Qt.point(c, inset),
            Qt.point(w - inset, inset),
            Qt.point(w - inset, h - c),
            Qt.point(w - c, h - inset),
            Qt.point(inset, h - inset),
            Qt.point(inset, c),
            Qt.point(c, inset)
        ];
    }

    NumberAnimation on angle {
        from: 360
        to: 0
        duration: 6000
        loops: Animation.Infinite
        running: frame.spinning
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: -1
            fillColor: Theme.glass

            PathPolyline {
                path: frame.outline(0)
            }
        }

        ShapePath {
            strokeWidth: -1
            fillRule: ShapePath.OddEvenFill
            fillGradient: ConicalGradient {
                centerX: frame.width / 2
                centerY: frame.height / 2
                angle: frame.angle

                GradientStop { position: 0.0; color: Theme.cyan }
                GradientStop { position: 0.25; color: Theme.border }
                GradientStop { position: 0.55; color: Theme.border }
                GradientStop { position: 0.75; color: Theme.accent2 }
                GradientStop { position: 0.9; color: Theme.border }
                GradientStop { position: 1.0; color: Theme.cyan }
            }

            PathMultiline {
                paths: [frame.outline(0), frame.outline(1.5)]
            }
        }
    }
}

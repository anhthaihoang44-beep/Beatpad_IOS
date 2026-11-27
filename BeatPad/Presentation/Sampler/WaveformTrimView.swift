import SwiftUI

struct WaveformTrimView: View {
    let samples: [Float]
    @Binding var startTrim: Float
    @Binding var endTrim: Float

    @State private var activeHandle: Int = 0 // -1 start, 1 end, 0 none

    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width)
            let height = geo.size.height
            let startX = CGFloat(startTrim) * width
            let endX = CGFloat(endTrim) * width

            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(AppTheme.backgroundDark)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.borderDark, lineWidth: 1))

                Canvas { context, size in
                    let sX = CGFloat(startTrim) * size.width
                    let eX = CGFloat(endTrim) * size.width
                    let midY = size.height / 2.0

                    // Highlighted selection region
                    context.fill(
                        Path(CGRect(x: sX, y: 0, width: max(0, eX - sX), height: size.height)),
                        with: .color(AppTheme.amberAccent.opacity(0.12))
                    )

                    if !samples.isEmpty {
                        let barCount = 70
                        let samplesPerBar = max(1, samples.count / barCount)
                        let barWidth = size.width / CGFloat(barCount)

                        for i in 0..<barCount {
                            let sIdx = i * samplesPerBar
                            var peak: Float = 0
                            for k in 0..<samplesPerBar where sIdx + k < samples.count {
                                peak = max(peak, abs(samples[sIdx + k]))
                            }
                            let barH = max(3.0, CGFloat(peak) * (size.height * 0.85))
                            let x = CGFloat(i) * barWidth + (barWidth * 0.2)
                            let fraction = Float(i) / Float(barCount)
                            let inTrim = fraction >= startTrim && fraction <= endTrim

                            var line = Path()
                            line.move(to: CGPoint(x: x, y: midY - barH / 2.0))
                            line.addLine(to: CGPoint(x: x, y: midY + barH / 2.0))
                            context.stroke(
                                line,
                                with: .color(inTrim ? AppTheme.amberAccent : Color(hex: "#4A4E5A")),
                                lineWidth: max(2.0, barWidth * 0.6)
                            )
                        }
                    }

                    // Start & End Handle Lines
                    for handleX in [sX, eX] {
                        var line = Path()
                        line.move(to: CGPoint(x: handleX, y: 0))
                        line.addLine(to: CGPoint(x: handleX, y: size.height))
                        context.stroke(line, with: .color(.white), lineWidth: 3)

                        let circleRect = CGRect(x: handleX - 6, y: midY - 6, width: 12, height: 12)
                        context.fill(Path(ellipseIn: circleRect), with: .color(AppTheme.amberAccent))
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let fraction = Float(min(1.0, max(0.0, value.location.x / width)))
                            if activeHandle == 0 {
                                let startDist = abs(value.startLocation.x - startX)
                                let endDist = abs(value.startLocation.x - endX)
                                activeHandle = startDist < endDist ? -1 : 1
                            }
                            if activeHandle < 0 {
                                startTrim = min(fraction, endTrim - 0.05)
                            } else {
                                endTrim = max(fraction, startTrim + 0.05)
                            }
                        }
                        .onEnded { _ in
                            activeHandle = 0
                        }
                )
            }
        }
        .frame(height: 110)
    }
}

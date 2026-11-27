import SwiftUI
import UIKit

/// Multi-touch UIKit overlay enabling concurrent multi-finger strikes on individual pads.
struct PadTouchTrigger: UIViewRepresentable {
    let onDown: () -> Void
    let onUp: () -> Void

    func makeUIView(context: Context) -> TouchPadUIView {
        let view = TouchPadUIView()
        view.isMultipleTouchEnabled = true
        view.backgroundColor = .clear
        view.onDown = onDown
        view.onUp = onUp
        return view
    }

    func updateUIView(_ uiView: TouchPadUIView, context: Context) {
        uiView.onDown = onDown
        uiView.onUp = onUp
    }

    final class TouchPadUIView: UIView {
        var onDown: (() -> Void)?
        var onUp: (() -> Void)?
        private var activeTouches = Set<UITouch>()

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            let wasEmpty = activeTouches.isEmpty
            activeTouches.formUnion(touches)
            if wasEmpty && !activeTouches.isEmpty {
                onDown?()
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            handleRelease(touches)
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            handleRelease(touches)
        }

        private func handleRelease(_ touches: Set<UITouch>) {
            activeTouches.subtract(touches)
            if activeTouches.isEmpty {
                onUp?()
            }
        }
    }
}

struct PadGridView: View {
    let pads: [PadInfo]
    let currentSide: PackSide
    let pressedPadIds: Set<Int>
    let activeLoops: Set<Int>
    let pendingLoops: Set<Int>
    let onPadDown: (Int) -> Void
    let onPadUp: (Int) -> Void

    var body: some View {
        VStack(spacing: 10) {
            ForEach(0..<AppConfig.gridRows, id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(0..<AppConfig.gridColumns, id: \.self) { col in
                        let index = row * AppConfig.gridColumns + col
                        if let pad = pads.first(where: { $0.index == index }) {
                            PadItemView(
                                pad: pad,
                                currentSide: currentSide,
                                isPressed: pressedPadIds.contains(index),
                                isActiveLoop: activeLoops.contains(index),
                                isPendingLoop: pendingLoops.contains(index),
                                onDown: { onPadDown(index) },
                                onUp: { onPadUp(index) }
                            )
                        } else {
                            Color.clear
                                .aspectRatio(1.0, contentMode: .fit)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }
}

struct PadItemView: View {
    let pad: PadInfo
    let currentSide: PackSide
    let isPressed: Bool
    let isActiveLoop: Bool
    let isPendingLoop: Bool
    let onDown: () -> Void
    let onUp: () -> Void

    @State private var pendingPulse = false

    var body: some View {
        let baseColor = pad.color
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 16)
                .fill(isPressed ? baseColor : baseColor.opacity(0.86))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(borderColor, lineWidth: borderWidth)
                        .opacity(isPendingLoop && pendingPulse ? 0.35 : 1.0)
                )
                .shadow(color: isPressed ? baseColor.opacity(0.65) : .clear, radius: isPressed ? 12 : 0)

            VStack(alignment: .leading) {
                HStack {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.white.opacity(0.75))
                            .frame(width: 6, height: 6)
                        if currentSide == .sideB {
                            Text("B")
                                .font(.system(size: 9, weight: .black))
                                .foregroundColor(.white.opacity(0.9))
                        }
                    }
                    Spacer()
                    if pad.mode == .loop {
                        Image(systemName: "infinity")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(isActiveLoop || isPendingLoop ? .white : .white.opacity(0.65))
                    }
                }
                Spacer()
                Text(pad.name)
                    .font(.system(size: 12, weight: .black))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Text(pad.family.rawValue)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.white.opacity(0.75))
            }
            .padding(10)

            PadTouchTrigger(onDown: onDown, onUp: onUp)
                .cornerRadius(16)
        }
        .aspectRatio(1.0, contentMode: .fit)
        .scaleEffect(isPressed ? 0.95 : 1.0)
        .animation(.easeOut(duration: 0.06), value: isPressed)
        .onAppear {
            if isPendingLoop { pendingPulse = true }
        }
        .onChange(of: isPendingLoop) { active in
            withAnimation(active ? .easeInOut(duration: 0.4).repeatForever(autoreverses: true) : .default) {
                pendingPulse = active
            }
        }
    }

    private var borderColor: Color {
        if isActiveLoop || isPendingLoop { return AppTheme.padActiveOutline }
        if isPressed { return .white.opacity(0.7) }
        return Color.black.opacity(0.25)
    }

    private var borderWidth: CGFloat {
        (isActiveLoop || isPendingLoop) ? 3 : (isPressed ? 2 : 1)
    }
}

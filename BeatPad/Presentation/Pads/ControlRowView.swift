import SwiftUI

struct ControlRowView: View {
    let currentBpm: Int
    let basePackBpm: Int
    let currentSide: PackSide
    let isMetronomeActive: Bool
    let isQuantizeEnabled: Bool
    let isRecording: Bool
    let recordingDurationMs: Int64
    let onBpmSelected: (Int) -> Void
    let onSideToggle: () -> Void
    let onMetronomeToggle: () -> Void
    let onQuantizeToggle: () -> Void
    let onRecordToggle: () -> Void
    let onLoopEditorClick: () -> Void

    @State private var isBpmExpanded = false
    @State private var pulseRecord = false

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isBpmExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "speedometer")
                            .font(.system(size: 12, weight: .semibold))
                        Text("\(currentBpm)")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundColor(isBpmExpanded ? AppTheme.amberAccent : AppTheme.textPrimary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(isBpmExpanded ? AppTheme.amberAccent.opacity(0.18) : AppTheme.controlTileDark)
                    .cornerRadius(8)
                }

                Button(action: onRecordToggle) {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(isRecording ? AppTheme.padRecordingRed : Color.red.opacity(0.85))
                            .frame(width: 10, height: 10)
                            .scaleEffect(isRecording && pulseRecord ? 1.3 : 1.0)
                            .animation(
                                isRecording ? .easeInOut(duration: 0.5).repeatForever(autoreverses: true) : .default,
                                value: pulseRecord
                            )
                        if isRecording {
                            Text(formattedDuration(recordingDurationMs))
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(AppTheme.padRecordingRed)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(isRecording ? AppTheme.padRecordingRed.opacity(0.2) : AppTheme.controlTileDark)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(isRecording ? AppTheme.padRecordingRed : AppTheme.borderDark, lineWidth: 1)
                    )
                    .cornerRadius(8)
                }
                .onChange(of: isRecording) { active in
                    pulseRecord = active
                }

                HStack(spacing: 2) {
                    sideButton(label: "A", isSelected: currentSide == .sideA) {
                        if currentSide != .sideA { onSideToggle() }
                    }
                    sideButton(label: "B", isSelected: currentSide == .sideB) {
                        if currentSide != .sideB { onSideToggle() }
                    }
                }
                .padding(2)
                .background(AppTheme.surfaceDark)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppTheme.borderDark, lineWidth: 1))
                .cornerRadius(8)

                Spacer(minLength: 2)

                Button(action: onLoopEditorClick) {
                    Text("LOOP")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(AppTheme.amberAccent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(AppTheme.controlTileDark)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppTheme.amberAccent.opacity(0.5), lineWidth: 1))
                        .cornerRadius(8)
                }

                Button(action: onQuantizeToggle) {
                    Text("SYNC")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(isQuantizeEnabled ? AppTheme.amberAccent : AppTheme.textSecondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 6)
                        .background(isQuantizeEnabled ? AppTheme.amberAccent.opacity(0.15) : AppTheme.controlTileDark)
                        .cornerRadius(8)
                }

                Button(action: onMetronomeToggle) {
                    Image(systemName: "metronome.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(isMetronomeActive ? AppTheme.backgroundDark : AppTheme.textSecondary)
                        .padding(6)
                        .background(isMetronomeActive ? AppTheme.amberAccent : AppTheme.controlTileDark)
                        .clipShape(Circle())
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(AppTheme.surfaceDark)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.borderDark, lineWidth: 1))
            .cornerRadius(12)

            if isBpmExpanded {
                BpmStripView(
                    basePackBpm: basePackBpm,
                    currentBpm: currentBpm,
                    onSelect: onBpmSelected
                )
            }
        }
        .padding(.horizontal, 10)
    }

    private func sideButton(label: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 11, weight: .black))
                .foregroundColor(isSelected ? AppTheme.backgroundDark : AppTheme.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(isSelected ? AppTheme.amberAccent : Color.clear)
                .cornerRadius(6)
        }
    }

    private func formattedDuration(_ ms: Int64) -> String {
        let totalSeconds = max(0, ms / 1000)
        return String(format: "%02d:%02d", totalSeconds / 60, totalSeconds % 60)
    }
}

struct BpmStripView: View {
    let basePackBpm: Int
    let currentBpm: Int
    let onSelect: (Int) -> Void

    var body: some View {
        let minBpm = max(40, basePackBpm - 20)
        let maxBpm = min(240, basePackBpm + 20)
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(minBpm...maxBpm, id: \.self) { bpm in
                        let isSelected = bpm == currentBpm
                        Button {
                            onSelect(bpm)
                        } label: {
                            Text("\(bpm)")
                                .font(.system(size: 11, weight: isSelected ? .black : .medium))
                                .foregroundColor(isSelected ? AppTheme.backgroundDark : AppTheme.textPrimary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(isSelected ? AppTheme.amberAccent : AppTheme.controlTileDark)
                                .cornerRadius(8)
                        }
                        .id(bpm)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            }
            .background(AppTheme.surfaceDark)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(AppTheme.borderDark, lineWidth: 1))
            .cornerRadius(10)
            .onAppear {
                proxy.scrollTo(currentBpm, anchor: .center)
            }
        }
    }
}

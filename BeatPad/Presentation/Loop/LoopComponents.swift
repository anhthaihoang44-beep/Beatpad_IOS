import SwiftUI

struct LoopStepGridView: View {
    let pads: [PadInfo]
    let pattern: LoopPattern
    let currentStep: Int
    let isPlaying: Bool
    let onStepToggle: (Int, Int) -> Void

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            HStack(alignment: .top, spacing: 0) {
                VStack(spacing: 4) {
                    Text("PAD")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(AppTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: 26)
                        .padding(.horizontal, 6)

                    ForEach(pads) { pad in
                        HStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(pad.color)
                                .frame(width: 4, height: 20)
                            Text("\(pad.index + 1). \(pad.name)")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(AppTheme.textPrimary)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 6)
                        .frame(height: 32)
                        .background(AppTheme.surfaceDark)
                        .cornerRadius(6)
                    }
                }
                .frame(width: 104)
                .padding(.leading, 8)

                ScrollView(.horizontal, showsIndicators: true) {
                    VStack(spacing: 4) {
                        HStack(spacing: 3) {
                            ForEach(0..<LoopPattern.stepCount, id: \.self) { step in
                                let isCurrent = isPlaying && currentStep == step
                                let isDownbeat = step % 4 == 0
                                Text("\(step + 1)")
                                    .font(.system(size: 10, weight: (isDownbeat || isCurrent) ? .bold : .regular))
                                    .foregroundColor(
                                        isCurrent ? AppTheme.backgroundDark : (isDownbeat ? AppTheme.textPrimary : AppTheme.textSecondary)
                                    )
                                    .frame(width: 36, height: 24)
                                    .background(
                                        isCurrent ? AppTheme.amberAccent : (isDownbeat ? AppTheme.controlTileDark : Color.clear)
                                    )
                                    .cornerRadius(4)
                            }
                        }
                        .frame(height: 26)

                        ForEach(pads) { pad in
                            HStack(spacing: 3) {
                                ForEach(0..<LoopPattern.stepCount, id: \.self) { step in
                                    let isActive = pattern.isStepActive(padIndex: pad.index, step: step)
                                    let isCurrent = isPlaying && currentStep == step
                                    let isDownbeat = step % 4 == 0
                                    Button {
                                        onStepToggle(pad.index, step)
                                    } label: {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 6)
                                                .fill(
                                                    isActive
                                                        ? pad.color
                                                        : (isDownbeat ? Color(hex: "#222630") : Color(hex: "#1A1C23"))
                                                )
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 6)
                                                        .stroke(
                                                            isCurrent ? Color.white : (isActive ? pad.color.opacity(0.8) : AppTheme.borderDark.opacity(isDownbeat ? 0.8 : 0.4)),
                                                            lineWidth: isCurrent ? 2 : 1
                                                        )
                                                )
                                            if isActive {
                                                Circle()
                                                    .fill(Color.white.opacity(0.85))
                                                    .frame(width: 6, height: 6)
                                            }
                                        }
                                        .frame(width: 36, height: 32)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 6)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

struct LoopControlBarView: View {
    let isPlaying: Bool
    let isMetronomeActive: Bool
    let swingPercent: Int
    let clearLabel: String
    let swingLabel: String
    let onPlayToggle: () -> Void
    let onClear: () -> Void
    let onMetronomeToggle: () -> Void
    let onSwingChange: (Int) -> Void

    var body: some View {
        HStack {
            Button(action: onPlayToggle) {
                HStack(spacing: 4) {
                    Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(isPlaying ? AppTheme.backgroundDark : AppTheme.amberAccent)
                    Text(isPlaying ? "STOP" : "PLAY")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(isPlaying ? AppTheme.backgroundDark : AppTheme.textPrimary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(isPlaying ? AppTheme.amberAccent : AppTheme.controlTileDark)
                .cornerRadius(8)
            }

            Spacer()

            Button(action: onClear) {
                HStack(spacing: 4) {
                    Image(systemName: "trash")
                        .font(.system(size: 12))
                    Text(clearLabel)
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundColor(AppTheme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(AppTheme.controlTileDark)
                .cornerRadius(8)
            }

            Spacer()

            Button(action: onMetronomeToggle) {
                Image(systemName: "metronome.fill")
                    .font(.system(size: 13))
                    .foregroundColor(isMetronomeActive ? AppTheme.backgroundDark : AppTheme.textSecondary)
                    .padding(8)
                    .background(isMetronomeActive ? AppTheme.amberAccent : AppTheme.controlTileDark)
                    .clipShape(Circle())
            }

            Spacer()

            Button {
                let next: Int
                switch swingPercent {
                case 0: next = 15
                case 15: next = 30
                case 30: next = 50
                default: next = 0
                }
                onSwingChange(next)
            } label: {
                Text("\(swingLabel): \(swingPercent)%")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(swingPercent > 0 ? AppTheme.amberAccent : AppTheme.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(swingPercent > 0 ? AppTheme.amberAccent.opacity(0.2) : AppTheme.controlTileDark)
                    .cornerRadius(8)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(AppTheme.surfaceDark)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.borderDark, lineWidth: 1))
        .cornerRadius(12)
    }
}

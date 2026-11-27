import SwiftUI

struct SaveRecordingSheet: View {
    let defaultName: String
    let durationMs: Int64
    let eventCount: Int
    let onSave: (String) -> Void
    let onDiscard: () -> Void

    @State private var trackName: String = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(AppTheme.padRecordingRed)
                        .frame(width: 12, height: 12)
                    Text(String(format: "Recorded %02d:%02d • %d pad hits", (durationMs / 1000) / 60, (durationMs / 1000) % 60, eventCount))
                        .font(.subheadline.bold())
                        .foregroundColor(AppTheme.amberAccent)
                    Spacer()
                }

                TextField("Track Name", text: $trackName)
                    .padding(12)
                    .background(AppTheme.controlTileDark)
                    .cornerRadius(10)
                    .foregroundColor(AppTheme.textPrimary)

                HStack(spacing: 12) {
                    Button(role: .destructive, action: onDiscard) {
                        Text("Discard")
                            .fontWeight(.bold)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(AppTheme.controlTileDark)
                            .cornerRadius(10)
                    }

                    Button {
                        onSave(trackName.isEmpty ? defaultName : trackName)
                    } label: {
                        Text("Save Track")
                            .fontWeight(.bold)
                            .foregroundColor(AppTheme.backgroundDark)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(AppTheme.amberAccent)
                            .cornerRadius(10)
                    }
                }
                Spacer()
            }
            .padding(20)
            .background(AppTheme.surfaceDark.ignoresSafeArea())
            .navigationTitle("Save Recording")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if trackName.isEmpty { trackName = defaultName }
            }
        }
        .presentationDetents([.height(250)])
    }
}

struct RenderingProgressOverlay: View {
    let progress: Float

    var body: some View {
        ZStack {
            Color.black.opacity(0.65).ignoresSafeArea()
            VStack(spacing: 14) {
                ProgressView(value: Double(progress))
                    .progressViewStyle(.linear)
                    .tint(AppTheme.amberAccent)
                Text("Mixing WAV Audio...")
                    .font(.headline.bold())
                    .foregroundColor(AppTheme.textPrimary)
                Text("\(Int(progress * 100))% • Clipping protection active")
                    .font(.caption)
                    .foregroundColor(AppTheme.textSecondary)
            }
            .padding(24)
            .frame(maxWidth: 300)
            .background(AppTheme.surfaceDark)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(AppTheme.borderDark, lineWidth: 1))
            .cornerRadius(16)
        }
    }
}

import SwiftUI

struct SettingsCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(AppTheme.textPrimary)
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.surfaceDark)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(AppTheme.borderDark, lineWidth: 1))
        .cornerRadius(14)
    }
}

struct AboutLicensesSheet: View {
    let language: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Text(L10n.string("about_title", language: language))
                        .font(.title3.bold())
                        .foregroundColor(AppTheme.textPrimary)

                    Text("BeatPad v\(AppConfig.appVersion) (Native iOS Swift)")
                        .font(.subheadline.bold())
                        .foregroundColor(AppTheme.amberAccent)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("LEGAL GUARDRAIL NOTICE")
                            .font(.caption.bold())
                            .foregroundColor(AppTheme.amberAccent)
                        Text("BeatPad is an original work replicating only functional and UX concepts of launchpads. Branding is controlled via AppConfig.appName = \"BeatPad\". All 98 audio samples are procedurally synthesized via DSP algorithms under the Creative Commons Zero (CC0 1.0 Universal) Public Domain license.")
                            .font(.caption)
                            .foregroundColor(AppTheme.textSecondary)

                        Text("CREATIVE COMMONS ZERO (CC0 1.0)")
                            .font(.caption.bold())
                            .foregroundColor(AppTheme.familySynth)
                        Text("You can copy, modify, distribute, and perform the work, even for commercial purposes, all without asking permission. Sound samples are 100% royalty-free.")
                            .font(.caption)
                            .foregroundColor(AppTheme.textSecondary)
                    }
                    .padding(14)
                    .background(AppTheme.backgroundDark)
                    .cornerRadius(12)

                    Button {
                        dismiss()
                    } label: {
                        Text(L10n.string("continue_btn", language: language))
                            .fontWeight(.bold)
                            .foregroundColor(AppTheme.backgroundDark)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(AppTheme.amberAccent)
                            .cornerRadius(10)
                    }
                }
                .padding(20)
            }
            .background(AppTheme.surfaceDark.ignoresSafeArea())
        }
        .presentationDetents([.medium])
    }
}

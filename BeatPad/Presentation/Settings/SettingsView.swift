import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @ObservedObject var viewModel: SettingsViewModel
    @ObservedObject var preferences: UserPreferencesRepository
    @Environment(\.dismiss) private var dismiss

    @State private var showAboutSheet = false
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var exportDoc = BackupZipDocument()

    var body: some View {
        ZStack {
            AppTheme.backgroundDark.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar

                ScrollView {
                    VStack(spacing: 16) {
                        latencyCard
                        playBehaviorCard
                        languageCard
                        backupRestoreCard
                        aboutCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .sheet(isPresented: $showAboutSheet) {
            AboutLicensesSheet(language: preferences.appLanguage)
        }
        .fileExporter(
            isPresented: $showExporter,
            document: exportDoc,
            contentType: .zip,
            defaultFilename: "BeatPad_Backup_\(Int(Date().timeIntervalSince1970))"
        ) { result in
            if case .failure(let error) = result {
                viewModel.statusMessage = "Export cancelled or failed: \(error.localizedDescription)"
            }
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.zip]
        ) { result in
            if case .success(let url) = result {
                viewModel.importBackup(from: url)
            }
        }
        .alert("Backup & Restore", isPresented: Binding(
            get: { viewModel.statusMessage != nil },
            set: { if !$0 { viewModel.statusMessage = nil } }
        )) {
            Button(L10n.string("continue_btn", language: preferences.appLanguage), role: .cancel) {
                viewModel.statusMessage = nil
            }
        } message: {
            Text(viewModel.statusMessage ?? "")
        }
    }

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(AppTheme.textPrimary)
                    .frame(width: 38, height: 38)
            }
            Text(L10n.string("settings_title", language: preferences.appLanguage))
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(AppTheme.textPrimary)
            Spacer()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
    }

    private var latencyCard: some View {
        SettingsCard(title: L10n.string("latency_calibration", language: preferences.appLanguage)) {
            Text(L10n.string("latency_desc", language: preferences.appLanguage))
                .font(.system(size: 12))
                .foregroundColor(AppTheme.textSecondary)

            HStack {
                Text("Offset: \(viewModel.latencyOffsetMs) ms")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(AppTheme.amberAccent)
                Spacer()
                Button {
                    viewModel.testAudioClick()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "speaker.wave.2.fill")
                        Text(L10n.string("test_click", language: preferences.appLanguage))
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(AppTheme.amberAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppTheme.amberAccent, lineWidth: 1))
                }
            }

            Slider(
                value: Binding(
                    get: { Double(viewModel.latencyOffsetMs) },
                    set: { viewModel.setLatencyOffsetMs(Int($0)) }
                ),
                in: -100...100,
                step: 5
            )
            .tint(AppTheme.amberAccent)
        }
    }

    private var playBehaviorCard: some View {
        SettingsCard(title: "Play Behavior") {
            Toggle(isOn: Binding(
                get: { viewModel.hapticsEnabled },
                set: { viewModel.setHapticsEnabled($0) }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.string("haptics_title", language: preferences.appLanguage))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(AppTheme.textPrimary)
                    Text(L10n.string("haptics_desc", language: preferences.appLanguage))
                        .font(.system(size: 11))
                        .foregroundColor(AppTheme.textSecondary)
                }
            }
            .tint(AppTheme.amberAccent)

            Toggle(isOn: Binding(
                get: { viewModel.quantizeDefault },
                set: { viewModel.setQuantizeDefault($0) }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Quantize Loops")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(AppTheme.textPrimary)
                    Text("Align loop triggers to master beat clock")
                        .font(.system(size: 11))
                        .foregroundColor(AppTheme.textSecondary)
                }
            }
            .tint(AppTheme.amberAccent)
        }
    }

    private var languageCard: some View {
        let langs: [(String, String)] = [("SYSTEM", "System"), ("en", "English"), ("vi", "Tiếng Việt")]
        return SettingsCard(title: L10n.string("language_title", language: preferences.appLanguage)) {
            HStack(spacing: 8) {
                ForEach(langs, id: \.0) { code, label in
                    let isSelected = viewModel.language == code
                    Button {
                        viewModel.setLanguage(code)
                    } label: {
                        Text(label)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(isSelected ? AppTheme.backgroundDark : AppTheme.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(isSelected ? AppTheme.amberAccent : AppTheme.controlTileDark)
                            .cornerRadius(8)
                    }
                }
            }
        }
    }

    private var backupRestoreCard: some View {
        SettingsCard(title: "Backup & Restore") {
            Text("Export all recorded tracks and custom pads into a single ZIP file, or restore from a backup.")
                .font(.system(size: 12))
                .foregroundColor(AppTheme.textSecondary)

            HStack(spacing: 10) {
                Button {
                    Task {
                        if let doc = await viewModel.buildExportDocument() {
                            exportDoc = doc
                            showExporter = true
                        }
                    }
                } label: {
                    Label("Export Backup", systemImage: "square.and.arrow.up")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(AppTheme.backgroundDark)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(AppTheme.amberAccent)
                        .cornerRadius(10)
                }
                .disabled(viewModel.isBackingUp || viewModel.isRestoring)

                Button {
                    showImporter = true
                } label: {
                    Label("Import Backup", systemImage: "arrow.down.doc")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(AppTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(AppTheme.borderDark, lineWidth: 1))
                }
                .disabled(viewModel.isBackingUp || viewModel.isRestoring)
            }

            if viewModel.isBackingUp || viewModel.isRestoring {
                HStack(spacing: 8) {
                    ProgressView().tint(AppTheme.amberAccent)
                    Text(viewModel.isBackingUp ? "Exporting backup..." : "Restoring backup...")
                        .font(.caption)
                        .foregroundColor(AppTheme.textSecondary)
                }
            }
        }
    }

    private var aboutCard: some View {
        SettingsCard(title: "About") {
            Button {
                showAboutSheet = true
            } label: {
                HStack {
                    Image(systemName: "info.circle.fill")
                        .foregroundColor(AppTheme.amberAccent)
                    Text(L10n.string("about_title", language: preferences.appLanguage))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(AppTheme.textPrimary)
                    Spacer()
                    Text("CC0 1.0 License ›")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(AppTheme.amberAccent)
                }
                .padding(.vertical, 4)
            }
        }
    }
}

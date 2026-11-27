import SwiftUI
import AVFoundation

struct SamplerSheetView: View {
    let onSampleAssigned: (SoundPack) -> Void

    @Environment(\.dismiss) private var dismiss
    @StateObject private var sampler = AudioRecordSampler()
    @ObservedObject private var preferences = UserPreferencesRepository.shared

    @State private var hasPermission = AVAudioSession.sharedInstance().recordPermission == .granted
    @State private var recordedSamples: [Float]?
    @State private var startTrim: Float = 0.0
    @State private var endTrim: Float = 1.0
    @State private var selectedPadIndex: Int = 0
    @State private var sampleName: String = "My Beatbox"
    @State private var selectedFamily: InstrumentFamily = .drums
    @State private var errorMessage: String?

    private let customPackManager = CustomPackManager()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if !hasPermission {
                        permissionView
                    } else {
                        recorderControls
                        if let samples = recordedSamples, !samples.isEmpty {
                            editorSection(samples: samples)
                        }
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundColor(AppTheme.missPink)
                    }
                }
                .padding(20)
            }
            .background(AppTheme.surfaceDark.ignoresSafeArea())
            .navigationTitle(L10n.string("mic_sampler_title", language: preferences.appLanguage))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.string("cancel", language: preferences.appLanguage)) {
                        if sampler.isRecording { sampler.stopRecording() }
                        dismiss()
                    }
                    .foregroundColor(AppTheme.textSecondary)
                }
            }
        }
        .onAppear {
            hasPermission = AVAudioSession.sharedInstance().recordPermission == .granted
        }
    }

    private var permissionView: some View {
        VStack(spacing: 14) {
            Text(L10n.string("mic_permission_needed", language: preferences.appLanguage))
                .font(.subheadline)
                .foregroundColor(AppTheme.textSecondary)
                .multilineTextAlignment(.center)

            Button {
                sampler.requestMicrophonePermission { granted in
                    hasPermission = granted
                    if !granted {
                        errorMessage = "Microphone access denied. Enable it in iOS Settings."
                    }
                }
            } label: {
                Text(L10n.string("grant_permission", language: preferences.appLanguage))
                    .fontWeight(.bold)
                    .foregroundColor(AppTheme.backgroundDark)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(AppTheme.amberAccent)
                    .cornerRadius(10)
            }
        }
        .padding(.vertical, 24)
    }

    private var recorderControls: some View {
        VStack(spacing: 10) {
            Button {
                if sampler.isRecording {
                    sampler.stopRecording()
                } else {
                    errorMessage = nil
                    sampler.startRecording { result in
                        switch result {
                        case .success(let samples):
                            recordedSamples = samples
                            startTrim = 0.0
                            endTrim = 1.0
                        case .failure(let error):
                            errorMessage = error.localizedDescription
                        }
                    }
                }
            } label: {
                Image(systemName: sampler.isRecording ? "stop.fill" : "mic.fill")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(AppTheme.backgroundDark)
                    .frame(width: 70, height: 70)
                    .background(sampler.isRecording ? AppTheme.padRecordingRed : AppTheme.amberAccent)
                    .clipShape(Circle())
            }

            Text(
                sampler.isRecording
                    ? "Recording... \(sampler.elapsedMs / 1000)s / 3s"
                    : "Tap Mic to record (max 3s)"
            )
            .font(.caption.bold())
            .foregroundColor(sampler.isRecording ? AppTheme.padRecordingRed : AppTheme.textSecondary)
        }
    }

    private func editorSection(samples: [Float]) -> some View {
        VStack(spacing: 14) {
            WaveformTrimView(samples: samples, startTrim: $startTrim, endTrim: $endTrim)

            Button {
                let sliced = AudioRecordSampler.sliceAudio(samples, startFraction: startTrim, endFraction: endTrim)
                sampler.playPreview(sliced)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "play.fill")
                    Text("Preview Trim")
                }
                .font(.caption.bold())
                .foregroundColor(AppTheme.amberAccent)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppTheme.amberAccent, lineWidth: 1))
            }

            TextField("Pad Name", text: $sampleName)
                .padding(10)
                .background(AppTheme.controlTileDark)
                .cornerRadius(8)
                .foregroundColor(AppTheme.textPrimary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(InstrumentFamily.selectableCases) { family in
                        let isSelected = selectedFamily == family
                        Button {
                            selectedFamily = family
                        } label: {
                            Text(family.rawValue)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(isSelected ? AppTheme.backgroundDark : family.color)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(isSelected ? family.color : AppTheme.controlTileDark)
                                .cornerRadius(6)
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.string("mic_assign_to", language: preferences.appLanguage))
                    .font(.caption.bold())
                    .foregroundColor(AppTheme.textSecondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(0..<AppConfig.numPads, id: \.self) { idx in
                            let isSelected = idx == selectedPadIndex
                            Button {
                                selectedPadIndex = idx
                            } label: {
                                Text("\(idx + 1)")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(isSelected ? AppTheme.backgroundDark : AppTheme.textPrimary)
                                    .frame(width: 34, height: 34)
                                    .background(isSelected ? AppTheme.amberAccent : AppTheme.controlTileDark)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6)
                                            .stroke(isSelected ? Color.white : AppTheme.borderDark, lineWidth: 1)
                                    )
                                    .cornerRadius(6)
                            }
                        }
                    }
                }
            }

            Button {
                assignSample(samples: samples)
            } label: {
                Text("Assign to Pad \(selectedPadIndex + 1)")
                    .fontWeight(.bold)
                    .foregroundColor(AppTheme.backgroundDark)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(AppTheme.amberAccent)
                    .cornerRadius(10)
            }
        }
    }

    private func assignSample(samples: [Float]) {
        let sliced = AudioRecordSampler.sliceAudio(samples, startFraction: startTrim, endFraction: endTrim)
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("temp_sample.wav")
        do {
            try AudioRecordSampler.saveToWavFile(samples: sliced, destinationURL: tempURL)
            let updatedPack = try customPackManager.assignSampleToPad(
                padIndex: selectedPadIndex,
                sampleFileURL: tempURL,
                padName: sampleName,
                family: selectedFamily
            )
            try? FileManager.default.removeItem(at: tempURL)
            onSampleAssigned(updatedPack)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

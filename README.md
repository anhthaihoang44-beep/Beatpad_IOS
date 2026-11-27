# BeatPad — Native iOS (Swift & SwiftUI)

**BeatPad for iOS** is a native SwiftUI + `AVAudioEngine` music beat-making and launchpad application built for iPhone and iPad with full feature parity with the Android Kotlin app (`../app/`).

---

## Features

- **Sound Pack Library (`LibraryView`)**: 8 bundled genre sound packs (**Neon Trap**, **Cyber EDM**, **Deep House**, **Cyber Dubstep**, **Future Bass**, **Lo-Fi Chill**, **Neuro Drum & Bass**, **Retro Electro**) plus custom **My Pads**, New Releases carousel, Genre carousels, and 8-second demo audio previews.
- **3×4 Multi-Touch Launchpad (`LaunchpadView`)**: Concurrent multi-finger pad triggers via UIKit `isMultipleTouchEnabled` overlay, Side A / Side B bank switching, expandable BPM ±20 tempo strip with varispeed scaling (`0.5x–2.0x`), bar-quantized loop sync (`SYNC`), metronome click, haptic feedback, and live performance recording (`REC`) with offline stereo WAV mixdown.
- **16-Step Loop Sequencer (`SequencerView`)**: 16 steps × 12 pads grid with sweeping playhead, swing groove (`0% / 15% / 30% / 50%`), metronome toggle, BPM adjustment, and 4-bar WAV track export.
- **Interactive Learn Mode (`LearnView`, `LessonArenaView`)**: 6 interactive lessons across Neon Trap and Deep House, `ALL / TRAP / HOUSE` filtering, `LISTEN` auto-play mode, `PLAY` real-time timing mode (`PERFECT!` ±60ms, `GOOD` ±120ms, `MISS`), latency offset compensation, pulsing next-pad target ring, upcoming hit dots, and persisted 0–3 star ratings.
- **My Tracks (`TracksView`)**: Persisted recordings list with RMS waveform thumbnails, live playback cursor, rename, delete, and native iOS share sheet (`UIActivityViewController`).
- **Mic Beatbox Sampler (`SamplerSheetView`)**: Up to 3-second microphone capture via `AVAudioRecorder`, silence trimming, peak normalization, interactive draggable waveform trim handles, audio preview, and assignment to any pad slot in **My Pads**.
- **Settings & ZIP Backup/Restore (`SettingsView`)**: Audio latency calibration (`-100ms..+100ms`) with click test, haptics toggle, default quantize toggle, dynamic English / Tiếng Việt / System language switcher, standard PKZIP backup export/import compatible with Android backups, and CC0 1.0 license info.

---

## Project Structure

```
ios_project/
 ├── BeatPad.xcodeproj/              # Xcode project with BeatPad & BeatPadTests targets
 ├── BeatPad/
 │    ├── App/                       # BeatPadApp entry point & AVAudioSession lifecycle
 │    ├── Core/
 │    │    ├── Audio/                # AudioEngine, MasterClock, Quantizer, StepTimingUtils, AudioRenderer, WavUtils, WaveformUtil, AudioRecordSampler
 │    │    ├── Data/                 # PackRepository, LessonRepository, TrackRepository, CustomPackManager, UserPreferencesRepository, ZipArchive, BackupRestoreManager
 │    │    └── Models/               # AppConfig, SoundPackModels, SequencerAndLessonModels
 │    ├── Presentation/
 │    │    ├── MainTabView.swift     # Root NavigationStack & 4-tab bar
 │    │    ├── LaunchpadView.swift   # Main 3x4 play deck
 │    │    ├── SequencerView.swift   # 16-step loop sequencer
 │    │    ├── Pads/                 # PadViewModel, PadComponents (multi-touch trigger, control row, save sheet)
 │    │    ├── Library/              # LibraryView, LibraryViewModel
 │    │    ├── Learn/                # LearnView, LearnViewModel, LessonArenaView, LessonArenaViewModel, LessonComponents
 │    │    ├── Tracks/               # TracksView, TracksViewModel
 │    │    ├── Sampler/              # SamplerSheetView, WaveformTrimView
 │    │    └── Settings/             # SettingsView, SettingsViewModel
 │    ├── packs/                     # 8 bundled pack JSON manifests + Trap Side A/B WAVs
 │    ├── lessons/                   # 6 interactive lesson JSON files
 │    ├── samples/                   # 98 royalty-free CC0 1.0 WAV samples
 │    ├── en.lproj/                  # English localization
 │    ├── vi.lproj/                  # Vietnamese localization
 │    └── Info.plist
 ├── BeatPadTests/                   # XCTest unit test suites
 └── .github/workflows/build-ios.yml # macOS Xcode build, test & IPA workflow
```

---

## Requirements & Building

- **macOS** 14.0+ with **Xcode** 15.0+ (Swift 5.9+, iOS 16.0+ deployment target)
- Open `BeatPad.xcodeproj` in Xcode, select an iPhone simulator or device, and press **Cmd + R** (or **Cmd + U** to run `BeatPadTests`).

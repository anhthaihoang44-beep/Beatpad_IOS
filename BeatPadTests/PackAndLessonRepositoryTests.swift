import XCTest
@testable import BeatPad

final class PackAndLessonRepositoryTests: XCTestCase {
    func testParseValidSoundPackManifest() throws {
        let jsonString = """
        {
          "id": "test_pack",
          "name": "Test Pack",
          "genre": "Trap",
          "bpm": 140,
          "key": "F Minor",
          "producer": "BeatPad Studio",
          "isNew": true,
          "pads": [
            {
              "index": 0,
              "name": "Kick 808",
              "family": "DRUMS",
              "color": "#FF8A3D",
              "mode": "ONE_SHOT",
              "file": "pad_0.wav",
              "fileB": "pad_0_b.wav"
            },
            {
              "index": 5,
              "name": "Sub 808",
              "family": "BASS",
              "color": "#FF4D8D",
              "mode": "LOOP",
              "file": "pad_4.wav",
              "fileB": "pad_4_b.wav"
            }
          ]
        }
        """

        let manifest = try JSONDecoder().decode(PackManifest.self, from: Data(jsonString.utf8))
        let domain = AssetPackRepository.mapManifestToDomain(manifest)

        XCTAssertEqual(domain.id, "test_pack")
        XCTAssertEqual(domain.bpm, 140)
        XCTAssertEqual(domain.pads.count, 2)
        XCTAssertEqual(domain.pads[0].fileA, "packs/test_pack/pad_0.wav")
        XCTAssertEqual(domain.pads[0].fileB, "packs/test_pack/pad_0_b.wav")
        XCTAssertEqual(domain.pads[1].mode, .loop)
    }

    func testZipArchiveRoundTrip() throws {
        let entries = [
            ZipArchiveEntry(name: "tracks_metadata.json", data: Data("[{\"id\":1,\"name\":\"Test Beat\"}]".utf8)),
            ZipArchiveEntry(name: "custom_packs/my_pads.json", data: Data("{\"id\":\"custom_my_pads\"}".utf8))
        ]
        let archiveData = ZipArchive.createArchive(entries: entries)
        XCTAssertFalse(archiveData.isEmpty)

        let extracted = try ZipArchive.extractEntries(from: archiveData)
        XCTAssertEqual(extracted.count, 2)
        XCTAssertEqual(extracted[0].name, "tracks_metadata.json")
        XCTAssertEqual(String(data: extracted[1].data, encoding: .utf8), "{\"id\":\"custom_my_pads\"}")
    }

    func testCustomPackManagerAssignSample() throws {
        let tempRoot = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let manager = CustomPackManager(rootDirectory: tempRoot)
        let sampleURL = tempRoot.appendingPathComponent("input.wav")
        try AudioRecordSampler.saveToWavFile(samples: [0.0, 0.5, -0.5], destinationURL: sampleURL)

        let updated = try manager.assignSampleToPad(
            padIndex: 2,
            sampleFileURL: sampleURL,
            padName: "Snare Mic",
            family: .drums
        )

        XCTAssertEqual(updated.pads[2].name, "Snare Mic")
        XCTAssertTrue(FileManager.default.fileExists(atPath: updated.pads[2].fileA))
    }
}

import Foundation
import Observation

struct TuneModel: Identifiable, Codable {
    let id: String
    var abcContent: String
    let dateAdded: Date
    var dateModified: Date?
    
    var effectiveDateModified: Date {
        dateModified ?? dateAdded
    }
    
    var transpose: Int = 0
    var tempo: Double = 120
    var whistleKey: WhistleKey = .D
    var selectedKey: String?
    
    var startMeasure: Int = 1
    var endMeasure: Int = 1
    
    var selectedTuneIndex: Int = 0
    
    var measureLoops: [MeasureLoop] = []
    var selectedLoopId: UUID?
    
    var title: String = "Unknown"
    var detectedKey: String?
    var originalKey: String?
    
    var tuneType: TuneType = .unknown
    var rating: Int = 0
    
    enum CodingKeys: String, CodingKey {
        case id
        case abcContent
        case dateAdded
        case dateModified
        case transpose
        case tempo
        case whistleKey
        case selectedKey
        case startMeasure
        case endMeasure
        case selectedTuneIndex
        case measureLoops
        case selectedLoopId
        case title
        case detectedKey
        case originalKey
        case tuneType
        case rating
    }
    
    init(
        id: String,
        abcContent: String,
        dateAdded: Date,
        dateModified: Date? = nil,
        transpose: Int = 0,
        tempo: Double = 120,
        whistleKey: WhistleKey = .D,
        selectedKey: String? = nil,
        startMeasure: Int = 1,
        endMeasure: Int = 1,
        selectedTuneIndex: Int = 0,
        measureLoops: [MeasureLoop] = [],
        selectedLoopId: UUID? = nil,
        title: String = "Unknown",
        detectedKey: String? = nil,
        originalKey: String? = nil,
        tuneType: TuneType = .unknown,
        rating: Int = 0
    ) {
        self.id = id
        self.abcContent = abcContent
        self.dateAdded = dateAdded
        self.dateModified = dateModified
        self.transpose = transpose
        self.tempo = tempo
        self.whistleKey = whistleKey
        self.selectedKey = selectedKey
        self.startMeasure = startMeasure
        self.endMeasure = endMeasure
        self.selectedTuneIndex = selectedTuneIndex
        self.measureLoops = measureLoops
        self.selectedLoopId = selectedLoopId
        self.title = title
        self.detectedKey = detectedKey
        self.originalKey = originalKey
        self.tuneType = tuneType
        self.rating = rating
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        id = try container.decode(String.self, forKey: .id)
        abcContent = try container.decode(String.self, forKey: .abcContent)
        dateAdded = try container.decode(Date.self, forKey: .dateAdded)
        dateModified = try container.decodeIfPresent(Date.self, forKey: .dateModified)
        
        transpose = try container.decodeIfPresent(Int.self, forKey: .transpose) ?? 0
        tempo = try container.decodeIfPresent(Double.self, forKey: .tempo) ?? 120
        whistleKey = try container.decodeIfPresent(WhistleKey.self, forKey: .whistleKey) ?? .D
        selectedKey = try container.decodeIfPresent(String.self, forKey: .selectedKey)
        
        startMeasure = try container.decodeIfPresent(Int.self, forKey: .startMeasure) ?? 1
        endMeasure = try container.decodeIfPresent(Int.self, forKey: .endMeasure) ?? 1
        selectedTuneIndex = try container.decodeIfPresent(Int.self, forKey: .selectedTuneIndex) ?? 0
        
        measureLoops = try container.decodeIfPresent([MeasureLoop].self, forKey: .measureLoops) ?? []
        selectedLoopId = try container.decodeIfPresent(UUID.self, forKey: .selectedLoopId)
        
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? "Unknown"
        detectedKey = try container.decodeIfPresent(String.self, forKey: .detectedKey)
        originalKey = try container.decodeIfPresent(String.self, forKey: .originalKey)
        
        tuneType = try container.decodeIfPresent(TuneType.self, forKey: .tuneType) ?? .unknown
        rating = try container.decodeIfPresent(Int.self, forKey: .rating) ?? 0
    }
}

@Observable
final class TuneStoreManager {
    private let cacheURL: URL
    var tunesCache: [TuneModel] = []
    var loadedTune: TuneModel?
    var isLoading = false
    
    init() {
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        cacheURL = documentsPath.appendingPathComponent("tunes_cache.json")
        tunesCache = fetchAllTunes()
    }
    
    
    
    func fetchAllTunes() -> [TuneModel] {
        if !tunesCache.isEmpty {
            return tunesCache
        }
        return loadTunes()
    }
    
    func getTune(by id: String) -> TuneModel? {
        return fetchAllTunes().first { $0.id == id }
    }
    
    func saveTune(_ tune: TuneModel) {
        var tunes = fetchAllTunes()
        var updatedTune = tune
        
        if let index = tunes.firstIndex(where: { $0.id == tune.id }) {
            updatedTune.dateModified = Date()
            tunes[index] = updatedTune
        } else {
            if updatedTune.dateModified == nil {
                updatedTune.dateModified = updatedTune.dateAdded
            }
            tunes.append(updatedTune)
        }
        saveTunes(tunes)
        tunesCache = tunes
    }
    
    func deleteTune(_ tuneId: String) {
        var tunes = fetchAllTunes()
        tunes.removeAll { $0.id == tuneId }
        saveTunes(tunes)
        tunesCache = tunes
    }
    
    func updateTune(_ tuneId: String, update: (inout TuneModel) -> Void) {
        guard var tune = getTune(by: tuneId) else { return }
        update(&tune)
        saveTune(tune)
    }
    
    func updateLoadedTune(_ update: (inout TuneModel) -> Void) {
        guard var tune = loadedTune else { return }
        update(&tune)
        loadedTune = tune
        saveTune(tune)
    }
    
    func searchTunes(query: String) -> [TuneModel] {
        let tunes = fetchAllTunes()
        guard !query.isEmpty else { return tunes }
        
        let lowerQuery = query.lowercased()
        return tunes.filter { tune in
            (tune.title.lowercased().contains(lowerQuery)) ||
            (tune.detectedKey?.lowercased().contains(lowerQuery) ?? false)
        }
    }
    
    func fetchTunes(limit: Int, offset: Int = 0) -> [TuneModel] {
        let allTunes = fetchAllTunes()
        guard offset < allTunes.count else { return [] }
        let endIndex = min(offset + limit, allTunes.count)
        return Array(allTunes[offset..<endIndex])
    }
    
    func count() -> Int {
        return fetchAllTunes().count
    }
    
    func invalidateCache() {
        tunesCache = []
    }
    
    func clearAll() {
        tunesCache = []
        saveTunes([])
    }
    
    func importFile(from url: URL) -> TuneModel? {
        let accessing = url.startAccessingSecurityScopedResource()
        defer {
            if accessing {
                url.stopAccessingSecurityScopedResource()
            }
        }
        
        guard let abcContent = try? String(contentsOf: url, encoding: .utf8) else {
            return nil
        }
        
        let metadata = ABCParser.extractMetadata(from: abcContent)
        let title = metadata["T"]?.isEmpty == false ? metadata["T"]! : url.deletingPathExtension().lastPathComponent
        let detectedKey = metadata["K"]?.isEmpty == false ? metadata["K"] : nil
        let originalKey = metadata["K"]?.isEmpty == false ? metadata["K"] : nil
        
        let now = Date()
        let tune = TuneModel(
            id: UUID().uuidString,
            abcContent: abcContent,
            dateAdded: now,
            dateModified: now,
            title: title,
            detectedKey: detectedKey,
            originalKey: originalKey
        )
        
        saveTune(tune)
        return tune
    }
    
    func loadTune(_ tune: TuneModel, into sequencer: MIDISequencer) {
        isLoading = true
        loadedTune = tune
        
        sequencer.stop()
        
        let savedWhistleKey = tune.whistleKey
        let savedTranspose = tune.transpose
        let savedSelectedKey = tune.selectedKey
        let savedLoops = tune.measureLoops
        let savedSelectedLoopId = tune.selectedLoopId
        
        sequencer.tempo = tune.tempo
        sequencer.startMeasure = tune.startMeasure
        sequencer.endMeasure = tune.endMeasure
        
        DispatchQueue.global(qos: .userInitiated).async {
            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("\(tune.id).abc")
            
            // Удаляем старый временный файл, если существует
            try? FileManager.default.removeItem(at: tempURL)
            
            do {
                try tune.abcContent.write(to: tempURL, atomically: true, encoding: .utf8)
                
                sequencer.loadABCFile(url: tempURL)
                sequencer.selectedTuneIndex = tune.selectedTuneIndex
                
                DispatchQueue.main.async {
                    if tune.measureLoops.isEmpty {
                        let totalMeasures = sequencer.totalMeasures
                        let beatsPerMeasure = sequencer.beatsPerMeasure
                        let defaultLoops = MeasureLoop.generateDefaultLoops(
                            totalMeasures: totalMeasures,
                            beatsPerMeasure: beatsPerMeasure
                        )
                        
                        var updatedTune = tune
                        updatedTune.measureLoops = defaultLoops
                        updatedTune.selectedLoopId = defaultLoops.first?.id
                        self.saveTune(updatedTune)
                        self.loadedTune = updatedTune
                        
                        if let selectedLoopId = updatedTune.selectedLoopId,
                           let selectedLoop = updatedTune.measureLoops.first(where: { $0.id == selectedLoopId }) {
                            sequencer.startMeasure = selectedLoop.startMeasure
                            sequencer.endMeasure = min(selectedLoop.endMeasure, sequencer.totalMeasures)
                        }
                    } else {
                        if let selectedLoopId = savedSelectedLoopId,
                           let selectedLoop = savedLoops.first(where: { $0.id == selectedLoopId }) {
                            sequencer.startMeasure = selectedLoop.startMeasure
                            sequencer.endMeasure = min(selectedLoop.endMeasure, sequencer.totalMeasures)
                        } else {
                            sequencer.startMeasure = tune.startMeasure
                            sequencer.endMeasure = tune.endMeasure
                        }
                    }
                    
                    sequencer.transpose = savedTranspose
                    
                    self.isLoading = false
                    
                    // Удаляем временный файл после использования
                    try? FileManager.default.removeItem(at: tempURL)
                }
            } catch {
                DispatchQueue.main.async {
                    self.isLoading = false
                    print("Failed to create temporary file: \(error)")
                }
                // Удаляем временный файл даже при ошибке
                try? FileManager.default.removeItem(at: tempURL)
            }
        }
    }
    
    private func loadTunes() -> [TuneModel] {
        guard FileManager.default.fileExists(atPath: cacheURL.path),
              let data = try? Data(contentsOf: cacheURL),
              var tunes = try? decodeTunes(from: data) else {
            print("📁 No saved tunes found, starting fresh")
            tunesCache = []
            return []
        }
        
        var needsMigration = false
        for i in 0..<tunes.count {
            if tunes[i].dateModified == nil {
                tunes[i].dateModified = tunes[i].dateAdded
                needsMigration = true
            }
        }
        
        if needsMigration {
            saveTunes(tunes)
            print("📁 Migrated \(tunes.count) tunes with new properties")
        }
        
        print("📁 Loaded \(tunes.count) tunes from storage")
        tunesCache = tunes
        return tunes
    }
    
    private func saveTunes(_ tunes: [TuneModel]) {
        guard let data = try? encodeTunes(tunes) else {
            print("❌ Failed to encode tunes")
            return
        }
        
        do {
            try data.write(to: cacheURL)
            print("💾 Saved \(tunes.count) tunes to storage")
        } catch {
            print("❌ Failed to save tunes: \(error)")
        }
    }
    
    private func encodeTunes(_ tunes: [TuneModel]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        return try encoder.encode(tunes)
    }
    
    private func decodeTunes(from data: Data) throws -> [TuneModel] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try decoder.decode([TuneModel].self, from: data)
    }
}

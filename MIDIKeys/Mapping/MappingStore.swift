import Foundation

// MARK: - MappingStore

/// Persists [MIDIMapping] as JSON to ~/Library/Application Support/MIDIKeys/mappings.json.
class MappingStore: ObservableObject {

    static let shared = MappingStore()

    @Published var mappings: [MIDIMapping] = []

    private let fileURL: URL

    private init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory,
                                                  in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("MIDIKeys", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir,
                                                 withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("mappings.json")
        load()
    }

    // MARK: - CRUD

    func add(_ mapping: MIDIMapping) {
        mappings.append(mapping)
        save()
    }

    func update(_ mapping: MIDIMapping) {
        guard let idx = mappings.firstIndex(where: { $0.id == mapping.id }) else { return }
        mappings[idx] = mapping
        save()
    }

    func delete(at offsets: IndexSet) {
        mappings.remove(atOffsets: offsets)
        save()
    }

    func delete(id: UUID) {
        mappings.removeAll { $0.id == id }
        save()
    }

    func toggleEnabled(id: UUID) {
        guard let idx = mappings.firstIndex(where: { $0.id == id }) else { return }
        mappings[idx].isEnabled.toggle()
        save()
    }

    func move(fromOffsets: IndexSet, toOffset: Int) {
        mappings.move(fromOffsets: fromOffsets, toOffset: toOffset)
        save()
    }

    // MARK: - Persistence

    private func save() {
        do {
            let data = try JSONEncoder().encode(mappings)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("[MappingStore] Save failed: \(error)")
        }
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        do {
            let data = try Data(contentsOf: fileURL)
            mappings = try JSONDecoder().decode([MIDIMapping].self, from: data)
            print("[MappingStore] Loaded \(mappings.count) mapping(s)")
        } catch {
            print("[MappingStore] Load failed: \(error)")
        }
    }

    // MARK: - Import / Export

    func exportURL() throws -> URL {
        let data = try JSONEncoder().encode(mappings)
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("MIDIKeys-mappings.json")
        try data.write(to: tmp, options: .atomic)
        return tmp
    }

    /// Returns the number of imported mappings, or throws on invalid JSON.
    @discardableResult
    func importFrom(url: URL) throws -> Int {
        let data = try Data(contentsOf: url)
        var imported = try JSONDecoder().decode([MIDIMapping].self, from: data)

        // Re-assign new UUIDs to avoid collisions
        for i in imported.indices { imported[i].id = UUID() }

        mappings.append(contentsOf: imported)
        save()
        return imported.count
    }
}

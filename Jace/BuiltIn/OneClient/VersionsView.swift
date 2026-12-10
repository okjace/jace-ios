import SwiftUI

/// Minecraft: Java Edition versions from Mojang's version list.
struct VersionsView: View {
    @State private var manifest: VersionManifest?
    @State private var problem: String?
    @State private var showSnapshots = false
    @State private var search = ""

    var body: some View {
        List {
            if let manifest {
                Section("Latest") {
                    VersionRow(version: manifest.version(manifest.latest.release), label: "Release")
                    if manifest.latest.snapshot != manifest.latest.release {
                        VersionRow(version: manifest.version(manifest.latest.snapshot), label: "Snapshot")
                    }
                }
                Section {
                    Toggle("Show snapshots and old versions", isOn: $showSnapshots)
                    ForEach(shown(manifest)) { VersionRow(version: $0, label: nil) }
                } header: {
                    Text(showSnapshots ? "All versions" : "Releases")
                }
            } else if let problem {
                Text(problem).foregroundStyle(.secondary)
            } else {
                HStack { Spacer(); ProgressView(); Spacer() }
            }

            Color.clear.frame(height: 24).listRowBackground(Color.clear)
        }
        .scrollContentBackground(.hidden)
        .background(OneClientBackdrop())
        .navigationTitle("Minecraft versions")
        .searchable(text: $search, prompt: "Version")
        .refreshable { await load() }
        .task { if manifest == nil { await load() } }
    }

    private func shown(_ manifest: VersionManifest) -> [VersionManifest.Version] {
        manifest.versions.filter { version in
            (showSnapshots || version.type == "release")
                && (search.isEmpty || version.id.localizedCaseInsensitiveContains(search))
        }
    }

    private func load() async {
        do {
            let url = URL(string: "https://piston-meta.mojang.com/mc/game/version_manifest_v2.json")!
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            manifest = try JSONDecoder().decode(VersionManifest.self, from: data)
            problem = nil
        } catch {
            if manifest == nil { problem = "Couldn't load the version list. Check your connection and pull to try again." }
        }
    }
}

struct VersionManifest: Decodable {
    struct Latest: Decodable { let release: String; let snapshot: String }
    struct Version: Decodable, Identifiable {
        let id: String
        let type: String
        let releaseTime: String

        var released: Date? { ISO8601DateFormatter().date(from: releaseTime) }

        var kind: String {
            switch type {
            case "release": return "Release"
            case "snapshot": return "Snapshot"
            case "old_beta": return "Beta"
            case "old_alpha": return "Alpha"
            default: return type.capitalized
            }
        }
    }

    let latest: Latest
    let versions: [Version]

    func version(_ id: String) -> Version? { versions.first { $0.id == id } }
}

private struct VersionRow: View {
    let version: VersionManifest.Version?
    let label: String?

    var body: some View {
        if let version {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(version.id).font(.body.weight(.medium).monospacedDigit())
                    if let released = version.released {
                        Text(released, format: .dateTime.day().month(.abbreviated).year())
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Text(label ?? version.kind)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background((version.type == "release" ? Color.green : Color.orange).opacity(0.2), in: Capsule())
            }
        }
    }
}

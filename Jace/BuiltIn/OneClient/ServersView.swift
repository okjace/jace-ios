import SwiftUI

/// Saved servers, each checked when the screen opens and on pull to refresh.
struct ServersView: View {
    @ObservedObject private var model = ServersModel.shared
    @State private var adding = false
    @State private var newAddress = ""

    var body: some View {
        List {
            ForEach(model.servers, id: \.self) { address in
                NavigationLink {
                    ServerDetailView(address: address, model: model)
                } label: {
                    ServerRow(address: address, result: model.results[address])
                }
            }
            .onDelete { model.remove(at: $0) }

            if model.servers.isEmpty {
                Text("Add a server to see if it's online, who's playing and which version it runs.")
                    .foregroundStyle(.secondary)
            }

            Color.clear.frame(height: 24).listRowBackground(Color.clear)
        }
        .scrollContentBackground(.hidden)
        .background(OneClientBackdrop())
        .navigationTitle("Servers")
        .refreshable { await model.refreshAll() }
        .task { await model.refreshAll() }
        .toolbar {
            Button { adding = true } label: { Image(systemName: "plus") }
                .accessibilityLabel("Add a server")
        }
        .alert("Add a server", isPresented: $adding) {
            TextField("play.example.com", text: $newAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            Button("Add") {
                let address = newAddress
                newAddress = ""
                Task { await model.add(address) }
            }
            Button("Cancel", role: .cancel) { newAddress = "" }
        } message: {
            Text("A Java Edition server address, with :port if it isn't 25565.")
        }
    }
}

enum PingResult {
    case checking
    case online(ServerPing.Status)
    case offline(String)
}

@MainActor
final class ServersModel: ObservableObject {
    static let shared = ServersModel()

    @Published private(set) var servers: [String]
    @Published private(set) var results: [String: PingResult] = [:]

    private init() {
        servers = OneClientStore.load("servers", as: [String].self) ?? []
    }

    func add(_ address: String) async {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard ServerPing.split(trimmed) != nil, !servers.contains(trimmed) else { return }
        servers.append(trimmed)
        OneClientStore.save(servers, "servers")
        await refresh(trimmed)
    }

    func removeAll() {
        servers = []
        results = [:]
        OneClientStore.save(servers, "servers")
    }

    func remove(at offsets: IndexSet) {
        servers.remove(atOffsets: offsets)
        OneClientStore.save(servers, "servers")
    }

    func refreshAll() async {
        await withTaskGroup(of: Void.self) { group in
            for address in servers {
                group.addTask { await self.refresh(address) }
            }
        }
    }

    func refresh(_ address: String) async {
        results[address] = .checking
        do {
            results[address] = .online(try await ServerPing.fetch(address))
        } catch {
            results[address] = .offline(error.localizedDescription)
        }
    }
}

private struct ServerIcon: View {
    let image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().interpolation(.none)
            } else {
                Image(systemName: "cube").font(.title3).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.secondary.opacity(0.15))
            }
        }
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

private struct ServerRow: View {
    let address: String
    let result: PingResult?

    var body: some View {
        HStack(spacing: 12) {
            if case .online(let status) = result {
                ServerIcon(image: status.icon)
            } else {
                ServerIcon(image: nil)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(address).font(.body.weight(.medium)).lineLimit(1)
                switch result {
                case .online(let status):
                    Text(status.motd.isEmpty ? status.version : status.motd)
                        .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                case .offline(let why):
                    Text(why).font(.caption).foregroundStyle(.red).lineLimit(2)
                case .checking, .none:
                    Text("Checking…").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if case .online(let status) = result {
                VStack(alignment: .trailing, spacing: 3) {
                    Text("\(status.online)/\(status.max)").font(.callout.monospacedDigit().weight(.semibold))
                    Text("\(status.latency) ms").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                }
            } else if case .checking = result {
                ProgressView()
            }
        }
        .padding(.vertical, 2)
    }
}

private struct ServerDetailView: View {
    let address: String
    @ObservedObject var model: ServersModel

    var body: some View {
        List {
            switch model.results[address] {
            case .online(let status):
                Section {
                    HStack(spacing: 14) {
                        ServerIcon(image: status.icon).scaleEffect(1.3).padding(6)
                        VStack(alignment: .leading, spacing: 4) {
                            Label("Online", systemImage: "circle.fill")
                                .font(.headline).foregroundStyle(.green)
                                .labelStyle(.titleAndIcon)
                            Text("\(status.latency) ms").foregroundStyle(.secondary)
                        }
                    }
                    if !status.motd.isEmpty { Text(status.motd) }
                }
                Section("Server") {
                    LabeledContent("Version", value: status.version.isEmpty ? "Unknown" : status.version)
                    LabeledContent("Players", value: "\(status.online) of \(status.max)")
                }
                if !status.sample.isEmpty {
                    Section("Some of the players online") {
                        ForEach(status.sample, id: \.self) { Text($0) }
                    }
                }
            case .offline(let why):
                Section {
                    Label("Offline", systemImage: "circle.fill").foregroundStyle(.red)
                    Text(why).foregroundStyle(.secondary)
                }
            case .checking, .none:
                HStack { Spacer(); ProgressView(); Spacer() }
            }

            Section {
                Button {
                    UIPasteboard.general.string = address
                } label: {
                    Label("Copy the address", systemImage: "doc.on.doc")
                }
            } footer: {
                Text("Paste it into Multiplayer, Add Server in Jace OneClient on your computer.")
            }
        }
        .navigationTitle(address)
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await model.refresh(address) }
    }
}

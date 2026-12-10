import SwiftUI

/// Look up a Minecraft player by name: their skin, ID and skin model, from Mojang.
struct PlayersView: View {
    @State private var query = ""
    @State private var recent: [String] = OneClientStore.load("players", as: [String].self) ?? []

    var body: some View {
        List {
            Section {
                HStack {
                    TextField("Minecraft name", text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .onSubmit(lookUp)
                    if !query.isEmpty {
                        Button("Look up", action: lookUp).fixedSize()
                    }
                }
            } footer: {
                Text("Java Edition names: 3 to 16 letters, numbers or underscores.")
            }

            if !recent.isEmpty {
                Section("Recent") {
                    ForEach(recent, id: \.self) { name in
                        NavigationLink(name) { PlayerDetailView(name: name, remember: remember) }
                    }
                    .onDelete { offsets in
                        recent.remove(atOffsets: offsets)
                        OneClientStore.save(recent, "players")
                    }
                }
            }

            Color.clear.frame(height: 24).listRowBackground(Color.clear)
        }
        .scrollContentBackground(.hidden)
        .background(OneClientBackdrop())
        .navigationTitle("Players")
        .navigationDestination(isPresented: $searching) {
            PlayerDetailView(name: cleaned, remember: remember)
        }
    }

    @State private var searching = false

    private var cleaned: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func lookUp() {
        if !cleaned.isEmpty { searching = true }
    }

    private func remember(_ name: String) {
        recent.removeAll { $0.caseInsensitiveCompare(name) == .orderedSame }
        recent.insert(name, at: 0)
        if recent.count > 20 { recent.removeLast(recent.count - 20) }
        OneClientStore.save(recent, "players")
    }
}

struct MinecraftPlayer {
    let id: String
    let name: String
    let skin: UIImage?
    let slim: Bool

    /// The ID with dashes, as servers and mods show it.
    var dashedID: String {
        guard id.count == 32 else { return id }
        var out = id
        for index in [20, 16, 12, 8] { out.insert("-", at: out.index(out.startIndex, offsetBy: index)) }
        return out
    }
}

enum MojangLookup {
    enum Failure: LocalizedError {
        case notFound, unavailable
        var errorDescription: String? {
            switch self {
            case .notFound: return "No Minecraft player has that name."
            case .unavailable: return "Mojang didn't answer. Try again in a moment."
            }
        }
    }

    static func player(named name: String) async throws -> MinecraftPlayer {
        guard name.range(of: "^[A-Za-z0-9_]{1,16}$", options: .regularExpression) != nil else { throw Failure.notFound }
        struct Found: Decodable { let id: String; let name: String }
        let found: Found = try await get("https://api.mojang.com/users/profiles/minecraft/\(name)")

        struct Profile: Decodable {
            struct Property: Decodable { let name: String; let value: String }
            let properties: [Property]
        }
        struct Textures: Decodable {
            struct Skin: Decodable {
                struct Metadata: Decodable { let model: String? }
                let url: String
                let metadata: Metadata?
            }
            struct TextureSet: Decodable { let SKIN: Skin? }
            let textures: TextureSet
        }

        var skin: UIImage?
        var slim = false
        if let profile: Profile = try? await get("https://sessionserver.mojang.com/session/minecraft/profile/\(found.id)"),
           let encoded = profile.properties.first(where: { $0.name == "textures" })?.value,
           let data = Data(base64Encoded: encoded),
           let textures = try? JSONDecoder().decode(Textures.self, from: data),
           let skinInfo = textures.textures.SKIN {
            slim = skinInfo.metadata?.model == "slim"
            let secure = skinInfo.url.replacingOccurrences(of: "http://", with: "https://")
            if let url = URL(string: secure), let (bytes, _) = try? await URLSession.shared.data(from: url) {
                skin = UIImage(data: bytes)
            }
        }
        return MinecraftPlayer(id: found.id, name: found.name, skin: skin, slim: slim)
    }

    private static func get<T: Decodable>(_ address: String) async throws -> T {
        guard let url = URL(string: address) else { throw Failure.notFound }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(from: url)
        } catch {
            throw Failure.unavailable
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 404 || status == 204 || data.isEmpty { throw Failure.notFound }
        guard status == 200, let value = try? JSONDecoder().decode(T.self, from: data) else { throw Failure.unavailable }
        return value
    }
}

/// One square of a skin texture (64×64), blown up without smoothing.
private struct SkinPart: View {
    let skin: UIImage
    let rect: CGRect

    var body: some View {
        if let cg = skin.cgImage, let part = cg.cropping(to: scaled(rect, cg)) {
            Image(decorative: part, scale: 1).resizable().interpolation(.none)
        } else {
            Color.clear
        }
    }

    /// Old 64×32 skins and HD skins use the same layout at another size.
    private func scaled(_ rect: CGRect, _ cg: CGImage) -> CGRect {
        let factor = CGFloat(cg.width) / 64
        return CGRect(x: rect.minX * factor, y: rect.minY * factor, width: rect.width * factor, height: rect.height * factor)
    }
}

/// The face with its hat layer.
struct SkinFace: View {
    let skin: UIImage

    var body: some View {
        ZStack {
            SkinPart(skin: skin, rect: CGRect(x: 8, y: 8, width: 8, height: 8))
            SkinPart(skin: skin, rect: CGRect(x: 40, y: 8, width: 8, height: 8))
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// A flat front view: head, body, arms and legs, with their outer layers where the skin has them.
struct SkinFront: View {
    let skin: UIImage
    let slim: Bool

    var body: some View {
        let arm: CGFloat = slim ? 3 : 4
        let hasLayers = (skin.cgImage?.height ?? 0) >= (skin.cgImage?.width ?? 1)
        GeometryReader { geometry in
            let unit = min(geometry.size.width / 16, geometry.size.height / 32)
            let left = (geometry.size.width - unit * 16) / 2
            ZStack(alignment: .topLeading) {
                part(8, 8, 8, 8, at: 4, 0, unit, left)                    // head
                part(20, 20, 8, 12, at: 4, 8, unit, left)                 // body
                part(44, 20, arm, 12, at: 4 - arm, 8, unit, left)         // right arm
                part(4, 20, 4, 12, at: 4, 20, unit, left)                 // right leg
                if hasLayers {
                    part(36, 52, arm, 12, at: 12, 8, unit, left)          // left arm
                    part(20, 52, 4, 12, at: 8, 20, unit, left)            // left leg
                    part(40, 8, 8, 8, at: 4, 0, unit, left)               // hat
                    part(20, 36, 8, 12, at: 4, 8, unit, left)             // jacket
                    part(44, 36, arm, 12, at: 4 - arm, 8, unit, left)     // right sleeve
                    part(52, 52, arm, 12, at: 12, 8, unit, left)          // left sleeve
                    part(4, 36, 4, 12, at: 4, 20, unit, left)             // right trouser
                    part(4, 52, 4, 12, at: 8, 20, unit, left)             // left trouser
                } else {
                    // old skins mirror the right arm and leg
                    part(44, 20, arm, 12, at: 12, 8, unit, left, mirrored: true)
                    part(4, 20, 4, 12, at: 8, 20, unit, left, mirrored: true)
                    part(40, 8, 8, 8, at: 4, 0, unit, left)
                }
            }
        }
        .aspectRatio(0.5, contentMode: .fit)
    }

    private func part(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
                      at px: CGFloat, _ py: CGFloat, _ unit: CGFloat, _ left: CGFloat,
                      mirrored: Bool = false) -> some View {
        SkinPart(skin: skin, rect: CGRect(x: x, y: y, width: w, height: h))
            .scaleEffect(x: mirrored ? -1 : 1, y: 1)
            .frame(width: w * unit, height: h * unit)
            .offset(x: left + px * unit, y: py * unit)
    }
}

private struct PlayerDetailView: View {
    let name: String
    let remember: (String) -> Void
    @State private var player: MinecraftPlayer?
    @State private var problem: String?

    var body: some View {
        List {
            if let player {
                Section {
                    HStack(alignment: .center, spacing: 20) {
                        if let skin = player.skin {
                            SkinFront(skin: skin, slim: player.slim).frame(height: 180)
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            if let skin = player.skin {
                                SkinFace(skin: skin).frame(width: 48, height: 48)
                                    .clipShape(RoundedRectangle(cornerRadius: 4))
                            }
                            Text(player.name).font(.title2.weight(.semibold))
                            Text(player.slim ? "Slim arms" : "Classic arms").foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 8)
                }
                Section {
                    LabeledContent("Player ID") {
                        Text(player.dashedID).font(.caption.monospaced()).textSelection(.enabled)
                    }
                    Button {
                        UIPasteboard.general.string = player.dashedID
                    } label: {
                        Label("Copy the player ID", systemImage: "doc.on.doc")
                    }
                    if let skin = player.skin {
                        ShareLink(item: Image(uiImage: skin), preview: SharePreview("\(player.name)'s skin", image: Image(uiImage: skin))) {
                            Label("Share the skin file", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            } else if let problem {
                Text(problem).foregroundStyle(.secondary)
            } else {
                HStack { Spacer(); ProgressView(); Spacer() }
            }
        }
        .navigationTitle(player?.name ?? name)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: name) {
            do {
                let found = try await MojangLookup.player(named: name)
                player = found
                remember(found.name)
            } catch {
                problem = error.localizedDescription
            }
        }
    }
}

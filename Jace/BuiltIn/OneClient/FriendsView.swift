import SwiftUI

/// Your Jace Social friends: who's online, what they're playing, requests, and chat.
struct FriendsView: View {
    @ObservedObject private var social = JaceSocialClient.shared
    @State private var adding = false
    @State private var newFriend = ""
    @State private var notice: String?
    @State private var filter = Filter.all

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", online = "Online", playing = "Playing"
        var id: String { rawValue }
    }

    var body: some View {
        ZStack {
            OneClientBackdrop()
            if social.isSignedIn {
                friendList
            } else {
                SignInCard()
                    .padding(20)
            }
        }
        .navigationTitle("Friends")
        .toolbar {
            if social.isSignedIn {
                Button { adding = true } label: { Image(systemName: "person.badge.plus") }
                    .accessibilityLabel("Add a friend")
            }
        }
        .task { await social.refresh() }
        .alert("Add a friend", isPresented: $adding) {
            TextField("Minecraft name or @handle", text: $newFriend)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Send request") {
                let name = newFriend.trimmingCharacters(in: .whitespacesAndNewlines)
                newFriend = ""
                guard !name.isEmpty else { return }
                Task {
                    do { notice = try await social.addFriend(name) } catch { notice = error.localizedDescription }
                }
            }
            Button("Cancel", role: .cancel) { newFriend = "" }
        } message: {
            Text("Works with Minecraft names even if they don't use Jace Social yet.")
        }
        .alert(notice ?? "", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private var shown: [JaceSocialClient.Person] {
        switch filter {
        case .all: return social.friends
        case .online: return social.friends.filter(\.isOnline)
        case .playing: return social.friends.filter(\.isPlaying)
        }
    }

    private var friendList: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("Show", selection: $filter) {
                    ForEach(Filter.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                if let problem = social.problem {
                    Text(problem).font(.callout).foregroundStyle(.white.opacity(0.8))
                        .frame(maxWidth: .infinity).padding(14).oneClientGlass(cornerRadius: 16, tint: .red)
                }

                if !social.incoming.isEmpty {
                    GlassSection(title: "Friend requests") {
                        ForEach(social.incoming) { person in
                            HStack {
                                PersonRow(person: person)
                                Button { Task { await social.respond(person, accept: true) } } label: {
                                    Image(systemName: "checkmark").frame(width: 34, height: 34)
                                }
                                .buttonStyle(.plain).oneClientGlassCapsule(tint: .green, interactive: true)
                                .accessibilityLabel("Accept")
                                Button { Task { await social.respond(person, accept: false) } } label: {
                                    Image(systemName: "xmark").frame(width: 34, height: 34)
                                }
                                .buttonStyle(.plain).oneClientGlassCapsule(interactive: true)
                                .accessibilityLabel("Decline")
                            }
                        }
                    }
                }

                GlassSection(title: filter == .all ? "Friends · \(social.friends.count)" : "\(filter.rawValue) · \(shown.count)") {
                    if shown.isEmpty {
                        Text(social.loaded ? emptyText : "Loading…")
                            .foregroundStyle(.white.opacity(0.7))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    ForEach(shown) { person in
                        NavigationLink { FriendDetailView(person: person) } label: {
                            HStack {
                                PersonRow(person: person)
                                if let unread = person.unread, unread > 0 {
                                    Text("\(unread)").font(.caption.bold()).foregroundStyle(.white)
                                        .padding(.horizontal, 8).padding(.vertical, 3)
                                        .background(Color.red, in: Capsule())
                                }
                                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.4))
                            }
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(role: .destructive) { Task { await social.remove(person) } } label: {
                                Label("Remove friend", systemImage: "person.badge.minus")
                            }
                        }
                    }
                }

                if !social.outgoing.isEmpty {
                    GlassSection(title: "Waiting for an answer") {
                        ForEach(social.outgoing) { person in
                            HStack {
                                PersonRow(person: person, detail: "Request sent")
                                Button("Cancel") { Task { await social.remove(person) } }
                                    .font(.callout).foregroundStyle(.white.opacity(0.8))
                            }
                        }
                    }
                }

                Color.clear.frame(height: 30)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .refreshable { await social.refresh() }
    }

    private var emptyText: String {
        switch filter {
        case .all: return "No friends yet. Tap + to add someone by their Minecraft name."
        case .online: return "Nobody's online right now."
        case .playing: return "Nobody's playing right now."
        }
    }
}

/// A titled group of rows on one glass card.
struct GlassSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title.uppercased()).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.6))
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .oneClientGlass()
    }
}

struct Avatar: View {
    let person: JaceSocialClient.Person
    var size: CGFloat = 42

    var body: some View {
        AsyncImage(url: person.avatar) { image in
            image.resizable().interpolation(.none).scaledToFill()
        } placeholder: {
            Text(String(person.name.prefix(1)).uppercased())
                .font(.system(size: size * 0.42, weight: .bold)).foregroundStyle(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.white.opacity(0.15))
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
        .overlay(alignment: .bottomTrailing) {
            Circle().fill(person.statusColor)
                .frame(width: size * 0.3, height: size * 0.3)
                .overlay(Circle().stroke(Color.black.opacity(0.6), lineWidth: 2))
                .offset(x: 3, y: 3)
        }
    }
}

struct PersonRow: View {
    let person: JaceSocialClient.Person
    var detail: String?

    var body: some View {
        HStack(spacing: 12) {
            Avatar(person: person)
            VStack(alignment: .leading, spacing: 2) {
                Text(person.name).font(.body.weight(.semibold)).foregroundStyle(.white).lineLimit(1)
                Text(detail ?? person.doing).font(.caption).foregroundStyle(.white.opacity(0.65)).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }
}

/// Sign in to Jace Social with your Jace account.
struct SignInCard: View {
    @ObservedObject private var social = JaceSocialClient.shared

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.2.fill").font(.system(size: 40)).foregroundStyle(.white)
            Text("See your friends").font(.title2.bold()).foregroundStyle(.white)
            Text("Sign in to Jace Social with your Jace account to see who's online, what they're playing, and chat. They're the same friends Jace OneClient shows on your computer.")
                .multilineTextAlignment(.center).font(.callout).foregroundStyle(.white.opacity(0.75))
            Button {
                social.signIn()
            } label: {
                HStack {
                    if social.isSigningIn { ProgressView().tint(.white) }
                    Text(social.isSigningIn ? "Waiting for Jace…" : "Sign in with Jace").font(.headline)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity).padding(.vertical, 14)
            }
            .buttonStyle(.plain)
            .oneClientGlassCapsule(tint: .green, interactive: true)
            if let problem = social.problem {
                Text(problem).font(.caption).foregroundStyle(.red.opacity(0.9)).multilineTextAlignment(.center)
            }
            Text("Your Jace Social account has to be linked to Jace. On the computer: Jace Social, Settings, Link Jace.")
                .font(.caption2).multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.5))
        }
        .padding(24)
        .oneClientGlass(cornerRadius: 28)
    }
}

/// A friend's profile and your chat with them.
struct FriendDetailView: View {
    let person: JaceSocialClient.Person
    @ObservedObject private var social = JaceSocialClient.shared
    @State private var messages: [JaceSocialClient.Message] = []
    @State private var draft = ""
    @State private var problem: String?
    @State private var sending = false

    var body: some View {
        ZStack {
            OneClientBackdrop()
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 14) {
                        profileCard
                        ForEach(messages) { message in
                            Bubble(message: message, mine: message.sender != person.uuid).id(message.id)
                        }
                        if let problem {
                            Text(problem).font(.caption).foregroundStyle(.white.opacity(0.7))
                        }
                        Color.clear.frame(height: 8).id("bottom")
                    }
                    .padding(.horizontal, 14)
                }
                .onChange(of: messages.count) { _ in
                    withAnimation { proxy.scrollTo("bottom", anchor: .bottom) }
                }
            }
        }
        .safeAreaInset(edge: .bottom) { composer }
        .navigationTitle(person.name)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: person.uuid) { await load() }
    }

    private var profileCard: some View {
        VStack(spacing: 10) {
            Avatar(person: person, size: 76)
            Text(person.name).font(.title3.bold()).foregroundStyle(.white)
            if let handle = person.handle { Text("@\(handle)").font(.callout).foregroundStyle(.white.opacity(0.6)) }
            Text(person.doing).font(.callout).foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 12).padding(.vertical, 6)
                .oneClientGlassCapsule(tint: person.statusColor)
            if let bio = person.bio, !bio.isEmpty {
                Text(bio).font(.callout).foregroundStyle(.white.opacity(0.75)).multilineTextAlignment(.center)
            }
            if let server = person.activity?.server, person.isPlaying, !server.isEmpty {
                Button {
                    UIPasteboard.general.string = server
                } label: {
                    Label("Copy \(server) to join them", systemImage: "doc.on.doc").font(.callout.weight(.medium))
                        .foregroundStyle(.white).padding(.horizontal, 14).padding(.vertical, 8)
                }
                .buttonStyle(.plain).oneClientGlassCapsule(interactive: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .oneClientGlass(cornerRadius: 26)
        .padding(.top, 8)
    }

    private var composer: some View {
        HStack(spacing: 10) {
            TextField("Message \(person.name)", text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .padding(.horizontal, 16).padding(.vertical, 11)
                .foregroundStyle(.white)
                .oneClientGlass(cornerRadius: 22)
            Button(action: send) {
                Image(systemName: sending ? "ellipsis" : "arrow.up")
                    .font(.system(size: 17, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .oneClientGlassCapsule(tint: .green, interactive: true)
            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || sending)
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 30) // above Jace's home bar
    }

    private func load() async {
        do {
            messages = try await social.messages(with: person)
            problem = messages.isEmpty ? "No messages yet. Say hi!" : nil
        } catch {
            problem = error.localizedDescription
        }
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        sending = true
        Task {
            defer { sending = false }
            do {
                let message = try await social.send(text, to: person)
                messages.append(message)
                draft = ""
                problem = nil
            } catch {
                problem = error.localizedDescription
            }
        }
    }
}

private struct Bubble: View {
    let message: JaceSocialClient.Message
    let mine: Bool

    var body: some View {
        HStack {
            if mine { Spacer(minLength: 50) }
            VStack(alignment: mine ? .trailing : .leading, spacing: 3) {
                Text(message.body ?? "Attachment").foregroundStyle(.white)
                Text(message.sent, style: .time).font(.caption2).foregroundStyle(.white.opacity(0.5))
            }
            .padding(.horizontal, 14).padding(.vertical, 9)
            .oneClientGlass(cornerRadius: 18, tint: mine ? .green : nil)
            if !mine { Spacer(minLength: 50) }
        }
    }
}

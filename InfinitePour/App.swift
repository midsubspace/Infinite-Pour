import SwiftUI

@main struct InfinitePourApp: App {
    var body: some Scene { WindowGroup { Home().preferredColorScheme(.dark).statusBarHidden(true) } }
}

struct Board: Codable, Equatable {
    var tubes: [[Int]]
    var won: Bool { tubes.allSatisfy { $0.isEmpty || ($0.count == 4 && Set($0).count == 1) } }
    func pour(_ a: Int, _ b: Int) -> Board? {
        guard a != b, let c = tubes[a].last, tubes[b].count < 4,
              tubes[b].last == nil || tubes[b].last == c else { return nil }
        var next = self
        while next.tubes[a].last == c && next.tubes[b].count < 4 {
            next.tubes[b].append(next.tubes[a].removeLast())
        }
        return next
    }
    static func generate(_ colors: Int, _ empty: Int) -> Board {
        let solved = Board(tubes: (0..<colors).map { Array(repeating: $0, count: 4) } + Array(repeating: [], count: empty))
        var board = solved
        // Every accepted reverse step has an exact legal forward inverse.
        for _ in 0..<(colors * 18) {
            var options: [Board] = []
            for a in board.tubes.indices {
                guard let c = board.tubes[a].last else { continue }
                let run = board.tubes[a].reversed().prefix { $0 == c }.count
                for b in board.tubes.indices where a != b && board.tubes[b].count < 4 {
                    for n in 1...min(run, 4 - board.tubes[b].count) {
                        var candidate = board
                        candidate.tubes[a].removeLast(n)
                        candidate.tubes[b].append(contentsOf: Array(repeating: c, count: n))
                        if candidate.pour(b, a) == board && !candidate.won { options.append(candidate) }
                    }
                }
            }
            if let next = options.randomElement() { board = next }
        }
        board.tubes.shuffle()
        return board
    }
}

struct Home: View {
    @AppStorage("campaignLevel") var level = 1
    @State var colors = 5
    @State var empty = 2
    @State var difficulty = 1
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Image(systemName: "drop.fill").font(.system(size: 72)).foregroundStyle(.cyan)
                    Text("Infinite Pour").font(.largeTitle.bold())
                    NavigationLink { Game(colors: min(3 + (level-1)/3, 20), empty: 2, campaign: true) } label: {
                        Text("Campaign • Level \(level)").frame(maxWidth: .infinity)
                    }.buttonStyle(.borderedProminent)
                    GroupBox("Free Play") {
                        Picker("Difficulty", selection: $difficulty) {
                            Text("Easy").tag(0); Text("Normal").tag(1); Text("Hard").tag(2); Text("Expert").tag(3)
                        }.pickerStyle(.segmented)
                        NavigationLink("Play") { Game(colors: [4,6,10,14][difficulty], empty: 2, campaign: false) }.padding()
                    }
                    GroupBox("Custom Mode") {
                        Stepper("Colors: \(colors)", value: $colors, in: 2...20)
                        Stepper("Empty bottles: \(empty)", value: $empty, in: 1...4)
                        NavigationLink("Create Puzzle") { Game(colors: colors, empty: empty, campaign: false) }.padding()
                    }
                    Text("Offline • No ads • No purchases").font(.footnote).foregroundStyle(.secondary)
                }.padding()
            }
        }
    }
}

struct Game: View {
    let colors: Int
    let empty: Int
    let campaign: Bool
    @AppStorage("campaignLevel") var level = 1
    @State private var board: Board
    @State private var initial: Board
    @State private var history: [Board] = []
    @State private var selected: Int?
    @State private var complete = false
    init(colors: Int, empty: Int, campaign: Bool) {
        self.colors = colors; self.empty = empty; self.campaign = campaign
        let b = Board.generate(colors, empty)
        _board = State(initialValue: b); _initial = State(initialValue: b)
    }
    var body: some View {
        VStack {
            Text("Moves: \(history.count)").font(.headline)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 58), spacing: 12)], spacing: 22) {
                    ForEach(board.tubes.indices, id: \.self) { i in
                        Button { tap(i) } label: {
                            VStack(spacing: 0) {
                                ForEach((0..<4).reversed(), id: \.self) { j in
                                    Rectangle().fill(j < board.tubes[i].count ? Color(hue: (Double(board.tubes[i][j]) * 0.61803398875).truncatingRemainder(dividingBy: 1), saturation: 0.75, brightness: 0.95) : Color.clear)
                                }
                            }.frame(width: 45, height: 116)
                             .background(.white.opacity(0.06))
                             .clipShape(RoundedRectangle(cornerRadius: 9))
                             .overlay(RoundedRectangle(cornerRadius: 9).stroke(selected == i ? Color.cyan : Color.gray, lineWidth: 2))
                             .offset(y: selected == i ? -8 : 0)
                        }.buttonStyle(.plain).padding(.top, 8)
                    }
                }.padding()
            }
            HStack {
                Button("Undo") { if let b = history.popLast() { board = b; selected = nil } }.disabled(history.isEmpty)
                Button("Restart") { board = initial; history = []; selected = nil }
            }.buttonStyle(.bordered)
            Text("Tap a bottle, then a destination.").font(.footnote)
        }.padding().navigationTitle(campaign ? "Level \(level)" : "Infinite Pour")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Puzzle Complete!", isPresented: $complete) {
            Button("Next Puzzle") {
                if campaign { level += 1 }
                let b = Board.generate(campaign ? min(3 + (level-1)/3,20) : colors, empty)
                board = b; initial = b; history = []; selected = nil
            }
        } message: { Text("Solved in \(history.count) moves.") }
    }
    func tap(_ i: Int) {
        guard !board.won else { complete = true; return }
        withAnimation(.easeInOut(duration: 0.2)) {
            if selected == i { selected = nil }
            else if let a = selected, let next = board.pour(a,i) {
                history.append(board); board = next; selected = nil
                if board.won { complete = true }
            } else { selected = board.tubes[i].isEmpty ? nil : i }
        }
    }
}

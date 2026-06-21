//
//  ContentView.swift
//  Memory match
//
//  Created by alien on 21.06.2026.
//

import SwiftUI

struct ContentView: View {
    @State private var selectedLevel: Int?
    @AppStorage("highestUnlockedLevel") private var highestUnlockedLevel = 1
    @State private var cards: [MemoryCard] = []
    @State private var selectedCardIDs: [MemoryCard.ID] = []
    @State private var moves = 0
    @State private var isCheckingMatch = false
    @State private var completedLevel: Int?

    private var activeLevel: Int {
        selectedLevel ?? highestUnlockedLevel
    }

    private var activeConfiguration: LevelConfiguration {
        LevelConfiguration(level: activeLevel)
    }

    private var matchesFound: Int {
        cards.filter(\.isMatched).count / 2
    }

    private var isGameComplete: Bool {
        !cards.isEmpty && cards.allSatisfy(\.isMatched)
    }

    var body: some View {
        ZStack {
            appBackground

            if let level = selectedLevel {
                gameScreen(level: level)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                levelScreen
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }

            if let completedLevel {
                LevelCompleteOverlay(level: completedLevel, moves: moves) {
                    startLevel(completedLevel + 1)
                } levelMenuAction: {
                    selectedLevel = nil
                    self.completedLevel = nil
                }
                .transition(.scale(scale: 0.86).combined(with: .opacity))
                .zIndex(2)
            }
        }
        .animation(.easeInOut(duration: 0.24), value: selectedLevel)
        .animation(.spring(response: 0.34, dampingFraction: 0.78), value: completedLevel)
    }

    private var appBackground: some View {
        LinearGradient(
            colors: [Color(red: 0.07, green: 0.10, blue: 0.16), Color(red: 0.17, green: 0.24, blue: 0.34)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }

    private var levelScreen: some View {
        GeometryReader { proxy in
            let isCompact = proxy.size.width < 430
            ScrollView {
                VStack(alignment: .leading, spacing: isCompact ? 16 : 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Memory Match")
                            .font(.system(size: isCompact ? 36 : 42, weight: .black, design: .rounded))
                            .foregroundStyle(.white)

                        Text("Choose a level. Every level is generated from its number, so the game keeps going.")
                            .font(isCompact ? .subheadline.weight(.semibold) : .headline)
                            .foregroundStyle(.white.opacity(0.72))
                    }

                    Button {
                        startLevel(highestUnlockedLevel)
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "play.fill")
                                .font(.title3.weight(.bold))

                            VStack(alignment: .leading, spacing: 3) {
                                Text("Continue")
                                    .font(.headline)
                                Text("Level \(highestUnlockedLevel)")
                                    .font(.subheadline)
                                    .opacity(0.74)
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.headline.weight(.bold))
                        }
                        .foregroundStyle(.white)
                        .padding(isCompact ? 14 : 18)
                        .background(Color(red: 0.12, green: 0.56, blue: 0.62), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: isCompact ? 118 : 142), spacing: 12)], spacing: 12) {
                        ForEach(visibleLevels, id: \.self) { level in
                            LevelTile(
                                level: level,
                                configuration: LevelConfiguration(level: level),
                                isLocked: level > highestUnlockedLevel
                            ) {
                                startLevel(level)
                            }
                        }
                    }
                }
                .padding(isCompact ? 14 : 20)
            }
        }
    }

    private var visibleLevels: [Int] {
        Array(1...(highestUnlockedLevel + 8))
    }

    private func gameScreen(level: Int) -> some View {
        GeometryReader { proxy in
            let isCompactHeight = proxy.size.height < 820
            let isNarrow = proxy.size.width < 430
            let outerPadding: CGFloat = isNarrow ? 12 : 18
            let spacing: CGFloat = isCompactHeight ? 10 : 16
            let columnCount = activeConfiguration.columnCount(forWidth: proxy.size.width, isCompactHeight: isCompactHeight)
            let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: columnCount)

            VStack(spacing: spacing) {
                gameTopBar(level: level, isCompact: isCompactHeight)
                scoreBoard(isCompact: isCompactHeight)
                gameBoard(columns: columns, isCompact: isCompactHeight)
                    .layoutPriority(1)
                gameActions(level: level, isCompact: isCompactHeight)
            }
            .padding(.horizontal, outerPadding)
            .padding(.top, isCompactHeight ? 4 : 12)
            .padding(.bottom, isCompactHeight ? 8 : 16)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
        }
    }

    private func gameTopBar(level: Int, isCompact: Bool) -> some View {
        HStack(spacing: 10) {
            Button {
                selectedLevel = nil
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline.weight(.bold))
                    .frame(width: isCompact ? 34 : 42, height: isCompact ? 34 : 42)
            }
            .buttonStyle(.bordered)
            .tint(.white)
            .disabled(isCheckingMatch)

            VStack(alignment: .leading, spacing: 0) {
                Text("Level \(level)")
                    .font(.system(size: isCompact ? 24 : 30, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text("\(activeConfiguration.pairCount) pairs")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.66))
            }

            Spacer()
        }
    }

    private func scoreBoard(isCompact: Bool) -> some View {
        HStack(spacing: 10) {
            ScoreTile(title: "Moves", value: "\(moves)", isCompact: isCompact)
            ScoreTile(title: "Pairs", value: "\(matchesFound)/\(activeConfiguration.pairCount)", isCompact: isCompact)
        }
    }

    private func gameBoard(columns: [GridItem], isCompact: Bool) -> some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(cards) { card in
                MemoryCardView(card: card, level: activeLevel, isCompact: isCompact)
                    .aspectRatio(isCompact ? 0.9 : 0.82, contentMode: .fit)
                    .onTapGesture {
                        choose(card)
                    }
                    .accessibilityLabel(card.accessibilityLabel)
            }
        }
        .padding(isCompact ? 8 : 10)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.14), lineWidth: 1)
        }
    }

    private func gameActions(level: Int, isCompact: Bool) -> some View {
        HStack(spacing: 10) {
            Button {
                restartLevel(level)
            } label: {
                Label("Restart", systemImage: "arrow.clockwise")
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, isCompact ? 9 : 12)
            }
            .buttonStyle(.borderedProminent)
            .tint(.white.opacity(0.18))
            .disabled(isCheckingMatch)

            Button {
                startLevel(level + 1)
            } label: {
                Label("Next", systemImage: "forward.fill")
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, isCompact ? 9 : 12)
            }
            .buttonStyle(.borderedProminent)
            .tint(.mint)
            .disabled(isCheckingMatch || !isGameComplete)
        }
        .font(isCompact ? .subheadline.weight(.bold) : .headline)
    }

    private func choose(_ card: MemoryCard) {
        guard !isCheckingMatch,
              completedLevel == nil,
              !card.isFaceUp,
              !card.isMatched,
              let chosenIndex = cards.firstIndex(where: { $0.id == card.id })
        else { return }

        withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
            cards[chosenIndex].isFaceUp = true
        }

        selectedCardIDs.append(card.id)

        if selectedCardIDs.count == 2 {
            moves += 1
            checkSelectedCards()
        }
    }

    private func checkSelectedCards() {
        guard selectedCardIDs.count == 2,
              let firstIndex = cards.firstIndex(where: { $0.id == selectedCardIDs[0] }),
              let secondIndex = cards.firstIndex(where: { $0.id == selectedCardIDs[1] })
        else { return }

        isCheckingMatch = true

        if cards[firstIndex].symbolName == cards[secondIndex].symbolName {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.68)) {
                cards[firstIndex].isMatched = true
                cards[secondIndex].isMatched = true
            }
            selectedCardIDs.removeAll()
            isCheckingMatch = false
            unlockNextLevelIfNeeded()
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) {
                guard firstIndex < cards.count, secondIndex < cards.count else { return }

                withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                    cards[firstIndex].isFaceUp = false
                    cards[secondIndex].isFaceUp = false
                }
                selectedCardIDs.removeAll()
                isCheckingMatch = false
            }
        }
    }

    private func startLevel(_ level: Int) {
        let normalizedLevel = max(1, level)
        withAnimation(.easeInOut(duration: 0.24)) {
            selectedLevel = normalizedLevel
            cards = MemoryCard.shuffledDeck(for: normalizedLevel)
            selectedCardIDs.removeAll()
            completedLevel = nil
            moves = 0
            isCheckingMatch = false
        }
    }

    private func restartLevel(_ level: Int) {
        withAnimation(.easeInOut(duration: 0.25)) {
            cards = MemoryCard.shuffledDeck(for: level)
            selectedCardIDs.removeAll()
            completedLevel = nil
            moves = 0
            isCheckingMatch = false
        }
    }

    private func unlockNextLevelIfNeeded() {
        guard isGameComplete, let selectedLevel else { return }
        highestUnlockedLevel = max(highestUnlockedLevel, selectedLevel + 1)
        completedLevel = selectedLevel
    }
}

private struct LevelConfiguration {
    let level: Int

    var pairCount: Int {
        min(6 + ((level - 1) / 2), 18)
    }

    func columnCount(forWidth width: CGFloat, isCompactHeight: Bool) -> Int {
        if width < 430 {
            switch pairCount {
            case 0...10: return 4
            case 11...15: return 5
            default: return 6
            }
        }

        if isCompactHeight {
            switch pairCount {
            case 0...8: return 4
            case 9...14: return 5
            default: return 6
            }
        }

        switch pairCount {
        case 0...6: return 3
        case 7...10: return 4
        default: return 6
        }
    }

    var difficultyName: String {
        switch pairCount {
        case 0...8: return "Easy"
        case 9...13: return "Medium"
        default: return "Hard"
        }
    }
}

private struct MemoryCard: Identifiable {
    let id = UUID()
    let symbolName: String
    var isFaceUp = false
    var isMatched = false

    var accessibilityLabel: String {
        if isMatched { return "Matched card" }
        if isFaceUp { return "Face up card showing \(symbolName)" }
        return "Face down card"
    }

    static func shuffledDeck(for level: Int) -> [MemoryCard] {
        let configuration = LevelConfiguration(level: level)
        let symbols = symbolPool.rotated(by: level * 5).prefix(configuration.pairCount)
        var generator = SeededRandomNumberGenerator(seed: UInt64(level) &* 1_103_515_245 &+ 12_345)

        return (symbols + symbols)
            .map { MemoryCard(symbolName: $0) }
            .shuffled(using: &generator)
    }

    private static let symbolPool = [
        "star.fill",
        "heart.fill",
        "bolt.fill",
        "moon.fill",
        "sun.max.fill",
        "flame.fill",
        "leaf.fill",
        "drop.fill",
        "sparkles",
        "cloud.fill",
        "snowflake",
        "hare.fill",
        "tortoise.fill",
        "ladybug.fill",
        "fish.fill",
        "bird.fill",
        "pawprint.fill",
        "gamecontroller.fill"
    ]
}

private struct SeededRandomNumberGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var result = state
        result = (result ^ (result >> 30)) &* 0xBF58_476D_1CE4_E5B9
        result = (result ^ (result >> 27)) &* 0x94D0_49BB_1331_11EB
        return result ^ (result >> 31)
    }
}

private struct LevelTile: View {
    let level: Int
    let configuration: LevelConfiguration
    let isLocked: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Level \(level)")
                        .font(.headline)
                    Spacer()
                    Image(systemName: isLocked ? "lock.fill" : "checkmark.circle.fill")
                        .foregroundStyle(isLocked ? .white.opacity(0.44) : .mint)
                }

                HStack(spacing: 8) {
                    Label("\(configuration.pairCount)", systemImage: "square.grid.2x2.fill")
                    Text(configuration.difficultyName)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.68))
            }
            .foregroundStyle(.white)
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
            .background(tileColor, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(.white.opacity(isLocked ? 0.08 : 0.18), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .disabled(isLocked)
        .opacity(isLocked ? 0.62 : 1)
    }

    private var tileColor: Color {
        isLocked ? .white.opacity(0.07) : Color(red: 0.18, green: 0.27, blue: 0.40).opacity(0.92)
    }
}

private struct MemoryCardView: View {
    let card: MemoryCard
    let level: Int
    let isCompact: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(cardBackground)
                .shadow(color: .black.opacity(card.isFaceUp ? 0.18 : 0.28), radius: isCompact ? 5 : 8, x: 0, y: isCompact ? 4 : 6)

            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(.white.opacity(card.isFaceUp ? 0.34 : 0.18), lineWidth: 1)

            if card.isFaceUp || card.isMatched {
                Image(systemName: card.symbolName)
                    .font(.system(size: isCompact ? 24 : 30, weight: .bold))
                    .minimumScaleFactor(0.65)
                    .foregroundStyle(.white)
                    .symbolEffect(.bounce, value: card.isMatched)
            } else {
                Image(systemName: "questionmark")
                    .font(.system(size: isCompact ? 23 : 28, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white.opacity(0.72))
            }
        }
        .scaleEffect(card.isMatched ? 0.94 : 1)
        .opacity(card.isMatched ? 0.72 : 1)
    }

    private var cardBackground: LinearGradient {
        if card.isFaceUp || card.isMatched {
            return LinearGradient(
                colors: faceUpColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }

        return LinearGradient(
            colors: [Color(red: 0.35, green: 0.22, blue: 0.62), Color(red: 0.14, green: 0.19, blue: 0.38)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var faceUpColors: [Color] {
        let palettes: [[Color]] = [
            [Color(red: 0.12, green: 0.61, blue: 0.72), Color(red: 0.47, green: 0.74, blue: 0.39)],
            [Color(red: 0.78, green: 0.32, blue: 0.31), Color(red: 0.93, green: 0.62, blue: 0.30)],
            [Color(red: 0.29, green: 0.48, blue: 0.86), Color(red: 0.62, green: 0.42, blue: 0.78)]
        ]

        return palettes[level % palettes.count]
    }
}

private struct ScoreTile: View {
    let title: String
    let value: String
    let isCompact: Bool

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: isCompact ? 24 : 28, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.64))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, isCompact ? 10 : 14)
        .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(.white.opacity(0.12), lineWidth: 1)
        }
    }
}

private struct LevelCompleteOverlay: View {
    let level: Int
    let moves: Int
    let nextAction: () -> Void
    let levelMenuAction: () -> Void

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black.opacity(0.46)
                    .ignoresSafeArea()

                ForEach(0..<14, id: \.self) { index in
                    Image(systemName: index.isMultiple(of: 2) ? "star.fill" : "sparkles")
                        .font(.system(size: CGFloat(16 + (index % 5) * 5), weight: .bold))
                        .foregroundStyle(index.isMultiple(of: 3) ? .mint : .yellow)
                        .position(
                            x: proxy.size.width * CGFloat((index * 37 % 90) + 5) / 100,
                            y: proxy.size.height * CGFloat((index * 29 % 76) + 10) / 100
                        )
                        .opacity(0.72)
                }

                VStack(spacing: 18) {
                    ZStack {
                        Circle()
                            .fill(.mint.opacity(0.22))
                            .frame(width: 88, height: 88)

                        Image(systemName: "trophy.fill")
                            .font(.system(size: 46, weight: .black))
                            .foregroundStyle(.yellow)
                            .symbolEffect(.bounce, options: .repeating, value: level)
                    }

                    VStack(spacing: 8) {
                        Text("Level Complete")
                            .font(.system(size: 34, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)

                        Text("Level \(level) finished in \(moves) moves")
                            .font(.headline)
                            .foregroundStyle(.white.opacity(0.76))
                            .multilineTextAlignment(.center)
                    }

                    HStack(spacing: 10) {
                        Button(action: levelMenuAction) {
                            Label("Levels", systemImage: "square.grid.2x2.fill")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.white.opacity(0.18))

                        Button(action: nextAction) {
                            Label("Next", systemImage: "forward.fill")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.mint)
                    }
                    .font(.headline)
                }
                .padding(22)
                .frame(maxWidth: min(proxy.size.width - 32, 430))
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .stroke(.white.opacity(0.18), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.28), radius: 26, x: 0, y: 18)
                .padding(.horizontal, 16)
            }
        }
    }
}

private extension Array {
    func rotated(by offset: Int) -> [Element] {
        guard !isEmpty else { return self }
        let normalizedOffset = ((offset % count) + count) % count
        return Array(self[normalizedOffset...]) + Array(self[..<normalizedOffset])
    }
}

#Preview {
    ContentView()
}

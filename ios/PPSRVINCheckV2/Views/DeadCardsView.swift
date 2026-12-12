import SwiftUI

/// The single Dead Cards list. The only actions are re-running a test.
struct DeadCardsView: View {
    let vm: AutomationViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    private var visible: [DeadCardEntry] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return vm.consolidatedDeadCards }
        let term = CardDigits.normalisedSearch(query)
        return vm.consolidatedDeadCards.filter { entry in
            let haystack = "\(entry.card.brand.rawValue) \(entry.card.displayNumber) \(entry.card.number)"
            return term.isEmpty || haystack.localizedStandardContains(term) || haystack.localizedStandardContains(query)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if vm.consolidatedDeadCards.isEmpty {
                    ContentUnavailableView(
                        "No Dead Cards",
                        systemImage: "xmark.shield",
                        description: Text("Cards that fail a test appear here. Re-run a test to send a passing card back to Working Cards.")
                    )
                } else if visible.isEmpty {
                    ContentUnavailableView.search(text: search)
                } else {
                    List(visible) { entry in
                        DeadCardRow(vm: vm, entry: entry)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Dead Cards")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: "Search dead cards")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct DeadCardRow: View {
    let vm: AutomationViewModel
    let entry: DeadCardEntry

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(entry.card.brand.rawValue) \(entry.card.displayNumber)")
                    .font(.subheadline.weight(.semibold))
                Text(entry.card.status == .testing
                     ? "Testing"
                     : entry.testedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            DeadCardRetestButtons(vm: vm, entry: entry)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
    }
}

/// Re-run controls only: PPSR, PayWay, BoatFacts, and Tokenise.
private struct DeadCardRetestButtons: View {
    let vm: AutomationViewModel
    let entry: DeadCardEntry

    var body: some View {
        HStack(spacing: 6) {
            retestIcon("PPSR", systemImage: "checkmark.shield") { run(.ppsr) }
            retestIcon("PayWay", systemImage: "creditcard") { run(.way) }
            retestIcon("BoatFacts", systemImage: "sailboat.fill") { run(.boatFacts) }
            retestIcon("Tokenise", systemImage: "lock.rectangle") { run(.tokenise) }
        }
    }

    private func retestIcon(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 28, height: 28)
        }
        .buttonStyle(.bordered)
        .disabled(vm.isBusyRunning || entry.card.status == .testing)
        .accessibilityLabel("Re-run \(title) on \(entry.card.brand.rawValue) \(entry.card.displayNumber)")
    }

    private func run(_ mode: CardRunMode) {
        let card: TestCard?
        if let live = vm.cards.first(where: { $0.id == entry.card.id }) {
            card = live
        } else if let removed = entry.removed {
            card = vm.restoreRemovedCardForRetest(removed)
        } else {
            card = nil
        }
        guard let card else { return }
        vm.noteDeadRetest(card)
        if mode == .tokenise {
            vm.tokeniseSingleCard(card)
        } else {
            vm.runSingleCard(card, mode: mode, amount: mode == .way ? vm.wayAmount : nil)
        }
    }
}

import SwiftUI

/// The single Dead Cards list. The only actions are re-running a test.
struct DeadCardsView: View {
    let vm: AutomationViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if vm.consolidatedDeadCards.isEmpty {
                    ContentUnavailableView(
                        "No Dead Cards",
                        systemImage: "xmark.shield",
                        description: Text("Cards that fail a test appear here. Re-run a test to send a passing card back to Working Cards.")
                    )
                } else {
                    List(vm.consolidatedDeadCards) { entry in
                        DeadCardRow(vm: vm, entry: entry)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Dead Cards")
            .navigationBarTitleDisplayMode(.inline)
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
                Text(entry.testedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            DeadCardRetestButtons(vm: vm, entry: entry)
        }
        .padding(.vertical, 4)
    }
}

/// Re-run controls only: PPSR, PayWay, BoatFacts, and Tokenise.
private struct DeadCardRetestButtons: View {
    let vm: AutomationViewModel
    let entry: DeadCardEntry

    var body: some View {
        HStack(spacing: 6) {
            if let live = liveCard {
                CardActionButtons(vm: vm, card: live)
                Button {
                    vm.tokeniseSingleCard(live)
                } label: {
                    Image(systemName: "lock.rectangle")
                        .font(.system(size: 11, weight: .semibold))
                }
                .disabled(vm.isBusyRunning)
                .accessibilityLabel("Re-run Tokenise")
            } else {
                retestButton("PPSR") { run(.ppsr) }
                retestButton("PayWay") { run(.way) }
                retestButton("BoatFacts") { run(.boatFacts) }
                retestButton("Tokenise") {
                    guard let card = vm.restoreRemovedCardForRetest(entry.removed ?? RemovedCard(card: entry.card, reason: .deadSweep)) else { return }
                    vm.tokeniseSingleCard(card)
                }
            }
        }
    }

    private var liveCard: TestCard? {
        vm.cards.first(where: { $0.id == entry.card.id })
    }

    private func retestButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.caption2.weight(.semibold))
            .disabled(vm.isBusyRunning)
    }

    private func run(_ mode: CardRunMode) {
        guard let removed = entry.removed,
              let card = vm.restoreRemovedCardForRetest(removed) else { return }
        vm.runSingleCard(card, mode: mode, amount: mode == .way ? vm.wayAmount : nil)
    }
}

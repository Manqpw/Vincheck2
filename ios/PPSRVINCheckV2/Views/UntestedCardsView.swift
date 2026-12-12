import SwiftUI

/// Second tab: cards that have not passed a non-tokenise test and are not dead.
struct UntestedCardsView: View {
    let vm: AutomationViewModel
    @State private var showDeadCards = false
    @State private var filter = CardFilterState()

    private var untested: [TestCard] {
        let workingIDs = Set(vm.workingCards.map(\.id))
        let deadIDs = Set(vm.deadCards.map(\.id))
        return vm.cards
            .filter { !workingIDs.contains($0.id) && !deadIDs.contains($0.id) }
            .sorted { $0.addedAt > $1.addedAt }
    }

    var body: some View {
        let visible = filter.apply(to: untested)
        VStack(spacing: 0) {
            HStack {
                Text("Untested Cards")
                    .font(.headline)
                Spacer()
                Button {
                    showDeadCards = true
                } label: {
                    Label("Dead Cards · \(vm.consolidatedDeadCards.count)", systemImage: "xmark.shield")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            if untested.isEmpty {
                ContentUnavailableView(
                    "No Untested Cards",
                    systemImage: "creditcard",
                    description: Text("New cards wait here until a test passes. Dead Cards opens from the button above.")
                )
            } else {
                CardFilterBar(
                    filter: $filter,
                    cards: untested,
                    visibleCount: visible.count,
                    exportCount: untested.count,
                    isExportOpen: false,
                    onExport: {}
                )
                List(visible) { card in
                    HStack {
                        NavigationLink(value: CardRoute(card.id)) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(card.brand.rawValue) \(card.displayNumber)")
                                    .font(.subheadline.weight(.semibold))
                                Text(card.status == .testing ? "Testing" : "Untested")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 0)
                        CardActionButtons(vm: vm, card: card)
                    }
                }
                .listStyle(.plain)
            }
        }
        .background(Color(.systemGroupedBackground))
        .sheet(isPresented: $showDeadCards) {
            DeadCardsView(vm: vm)
        }
        .onAppear { adoptPendingDeadList() }
        .onChange(of: vm.pendingDeadCardsList) { _, pending in
            if pending { adoptPendingDeadList() }
        }
        .onChange(of: vm.pendingStatusFilter) { _, status in
            guard status == .dead else { return }
            vm.pendingStatusFilter = nil
            showDeadCards = true
        }
    }

    private func adoptPendingDeadList() {
        guard vm.pendingDeadCardsList else { return }
        vm.pendingDeadCardsList = false
        showDeadCards = true
    }
}

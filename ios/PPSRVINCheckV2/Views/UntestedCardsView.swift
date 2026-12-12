import SwiftUI

/// Second tab: cards that have not passed a non-tokenise test and are not dead.
struct UntestedCardsView: View {
    let vm: AutomationViewModel
    @State private var showDeadCards = false
    @State private var showImportSheet = false
    @State private var showSpreadsheetImport = false
    @State private var filter = CardFilterState()
    @State private var selection = Set<String>()
    @State private var editMode: EditMode = .inactive
    @State private var showTestConfirmation = false
    @State private var showDeleteConfirmation = false

    private var untested: [TestCard] {
        let workingIDs = Set(vm.workingCards.map(\.id))
        let deadIDs = Set(vm.deadCards.map(\.id))
        return vm.cards
            .filter { !workingIDs.contains($0.id) && !deadIDs.contains($0.id) }
            .sorted { $0.addedAt > $1.addedAt }
    }

    var body: some View {
        let visible = filter.apply(to: untested)
        let selectedVisible = visible.filter { selection.contains($0.id) && $0.status != .testing }
        VStack(spacing: 0) {
            HStack {
                Text("\(untested.count) waiting")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    showDeadCards = true
                } label: {
                    Label("Dead Cards · \(vm.consolidatedDeadCards.count)", systemImage: "xmark.shield")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .accessibilityHint("Opens the Dead Cards list")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            if untested.isEmpty {
                ContentUnavailableView(
                    "No Untested Cards",
                    systemImage: "creditcard",
                    description: Text("New cards wait here until PPSR, BoatFacts, or PayWay passes. Dead Cards opens from the button above.")
                )
                Button("Paste Cards") { showImportSheet = true }
                    .buttonStyle(.borderedProminent)
                    .padding(.bottom, 8)
                Button("Import Spreadsheet") { showSpreadsheetImport = true }
                    .padding(.bottom, 16)
            } else {
                CardFilterBar(
                    filter: $filter,
                    cards: untested,
                    visibleCount: visible.count
                )
                if visible.isEmpty {
                    CardFilterEmptyState(filter: $filter)
                } else {
                    List(visible, selection: $selection) { card in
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
                            if !editMode.isEditing {
                                CardActionButtons(vm: vm, card: card)
                            }
                        }
                        .tag(card.id)
                    }
                    .listStyle(.plain)
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(editMode.isEditing ? "\(selection.count) Selected" : "Untested Cards")
        .environment(\.editMode, $editMode)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(editMode.isEditing ? "Done" : "Select") {
                    withAnimation(.snappy) {
                        editMode = editMode.isEditing ? .inactive : .active
                        if !editMode.isEditing { selection.removeAll() }
                    }
                }
                .fontWeight(editMode.isEditing ? .semibold : .regular)
            }
            if !editMode.isEditing {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            showSpreadsheetImport = true
                        } label: {
                            Label("Import Spreadsheet", systemImage: "tablecells")
                        }
                        Button {
                            showImportSheet = true
                        } label: {
                            Label("Paste Cards", systemImage: "text.alignleft")
                        }
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add cards")
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if editMode.isEditing && !selection.isEmpty {
                HStack(spacing: 10) {
                    Button {
                        showTestConfirmation = true
                    } label: {
                        Text(selectedVisible.isEmpty ? "Nothing left to launch" : "Launch \(selectedVisible.count)")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(vm.isBusyRunning || selectedVisible.isEmpty)

                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        Text("Delete")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.bordered)
                }
                .padding(.horizontal)
                .padding(.vertical, 10)
                .background(.bar)
            }
        }
        .confirmationDialog(
            selectedVisible.count == 1 ? "Test 1 card?" : "Test \(selectedVisible.count) cards?",
            isPresented: $showTestConfirmation,
            titleVisibility: .visible
        ) {
            Button("Launch \(selectedVisible.count)") {
                vm.testCards(ids: selectedVisible.map(\.id))
                selection.removeAll()
                editMode = .inactive
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Each card uses one paid search.")
        }
        .confirmationDialog(
            "Delete \(selection.count) card\(selection.count == 1 ? "" : "s")?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete \(selection.count)", role: .destructive) {
                vm.deleteCards(ids: selection)
                selection.removeAll()
                editMode = .inactive
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Deleted cards move to Dead Cards. A passing re-run returns them to Working Cards.")
        }
        .sheet(isPresented: $showDeadCards) {
            DeadCardsView(vm: vm)
        }
        .sheet(isPresented: $showImportSheet) {
            PasteCardsSheet(vm: vm, isPresented: $showImportSheet)
        }
        .sheet(isPresented: $showSpreadsheetImport) {
            SpreadsheetImportView(vm: vm, isPresented: $showSpreadsheetImport)
        }
        .onAppear {
            adoptPendingDeadList()
            adoptPendingFilter()
            if vm.pendingStatusFilter == .dead {
                vm.pendingStatusFilter = nil
                showDeadCards = true
            }
        }
        .onChange(of: vm.pendingDeadCardsList) { _, pending in
            if pending { adoptPendingDeadList() }
        }
        .onChange(of: vm.pendingCardFilter) { _, _ in adoptPendingFilter() }
        .onChange(of: vm.pendingStatusFilter) { _, status in
            guard status == .dead else { return }
            vm.pendingStatusFilter = nil
            showDeadCards = true
        }
        .publishesCardOrder(visible.map(\.id))
    }

    private func adoptPendingDeadList() {
        guard vm.pendingDeadCardsList else { return }
        vm.pendingDeadCardsList = false
        showDeadCards = true
    }

    private func adoptPendingFilter() {
        guard let pending = vm.pendingCardFilter else { return }
        filter = pending
        vm.pendingCardFilter = nil
    }
}

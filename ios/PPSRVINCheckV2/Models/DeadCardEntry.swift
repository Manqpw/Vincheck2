import Foundation

/// One row of the single Dead Cards list.
struct DeadCardEntry: Identifiable {
    let card: TestCard
    let removed: RemovedCard?
    let testedAt: Date

    var id: String { card.id }
}

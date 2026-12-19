import Foundation

/// Which action Entry's save performs for a draft.
enum EntrySaveRoute: Equatable {
    case update
    case createRecurring
    case add
}

/// Editing always updates. A holiday draft is always a plain add: holiday
/// expenses never become recurring rules. Otherwise a recurrence creates a rule.
func entrySaveRoute(for draft: TransactionDraft, isEditing: Bool) -> EntrySaveRoute {
    if isEditing { return .update }
    if draft.holiday != nil { return .add }
    return draft.recurrence != .none ? .createRecurring : .add
}

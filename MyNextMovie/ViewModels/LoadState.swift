import Foundation

/// Where a screen is with loading its data.
enum LoadState {
    case idle
    case loading
    case loaded
    case failed
}

/// Whether the error only means the loading task was cancelled, not that loading failed.
/// SwiftUI cancels `.task` when its view disappears and `.task(id:)` when the id changes.
/// Swift throws `CancellationError`, `URLSession` throws `URLError.cancelled`.
func isCancellation(_ error: Error) -> Bool {
    if error is CancellationError {
        return true
    }
    return (error as? URLError)?.code == .cancelled
}

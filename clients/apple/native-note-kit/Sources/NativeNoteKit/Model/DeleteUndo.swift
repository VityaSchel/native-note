import Foundation

public enum DeleteUndo {
	private final class Deleted {
		let kept: UUID

		init(_ kept: UUID) {
			self.kept = kept
		}
	}

	public static func delete(_ id: UUID, in model: AppModel, undoManager: UndoManager?) {
		let kept = model.keepForUndo(id)
		Task {
			guard await model.delete(id), let kept, let undoManager, model.phase == .unlocked else { return }
			undoManager.beginUndoGrouping()
			offerUndo(of: Deleted(kept), in: model, undoManager: undoManager)
			undoManager.endUndoGrouping()
		}
	}

	private static func deleteAgain(_ id: UUID, in model: AppModel, undoManager: UndoManager?) {
		let deleted = model.keepForUndo(id).map(Deleted.init)
		deleted.map { offerUndo(of: $0, in: model, undoManager: undoManager) }
		Task {
			guard await !model.delete(id), let deleted else { return }
			undoManager?.removeAllActions(withTarget: deleted)
		}
	}

	private static func offerUndo(of deleted: Deleted, in model: AppModel, undoManager: UndoManager?) {
		undoManager?.registerUndo(withTarget: deleted) { [weak undoManager, model] _ in
			MainActor.assumeIsolated {
				guard let restored = model.restore(deleted.kept) else { return }
				undoManager?.registerUndo(withTarget: model) { _ in
					MainActor.assumeIsolated { deleteAgain(restored, in: model, undoManager: undoManager) }
				}
				undoManager?.setActionName("Delete Note")
			}
		}
		undoManager?.setActionName("Delete Note")
	}
}

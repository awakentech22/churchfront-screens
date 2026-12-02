import Foundation

// Making, copying and removing overlays (props) from the Overlays panel. Each goes through
// Store.editShow, so Edit > Undo takes it back.

extension ShowConfig {
    /// A name no overlay has yet: "New Overlay", then "New Overlay 2", "New Overlay 3".
    func unusedOverlayName(_ base: String) -> String {
        let taken = Set(props.map(\.name))
        if !taken.contains(base) { return base }
        var n = 2
        while taken.contains("\(base) \(n)") { n += 1 }
        return "\(base) \(n)"
    }

    /// Adds an empty overlay, into the open collection when there is one, and returns its id.
    @discardableResult
    mutating func addOverlay(in collection: UUID? = nil) -> UUID {
        let p = Prop(name: unusedOverlayName("New Overlay"))
        props.append(p)
        if let c = propCollections.firstIndex(where: { $0.id == collection }) { propCollections[c].items.append(p.id) }
        return p.id
    }

    /// Copies an overlay just after the original, with its own ids, in the same collections.
    @discardableResult
    mutating func duplicateOverlay(_ id: UUID) -> UUID? {
        guard let i = props.firstIndex(where: { $0.id == id }) else { return nil }
        var copy = props[i]
        copy.id = UUID()
        copy.name = unusedOverlayName(props[i].name + " copy")
        // New element ids, so selecting a box in one overlay never selects it in the other.
        for e in copy.elements.indices { copy.elements[e].id = UUID() }
        props.insert(copy, at: i + 1)
        for c in propCollections.indices {
            if let at = propCollections[c].items.firstIndex(of: id) { propCollections[c].items.insert(copy.id, at: at + 1) }
        }
        return copy.id
    }

    /// Removes an overlay, its place in every collection and any timer's step that takes it down.
    /// Macros and slide actions that pointed at it are left alone: showing a missing overlay does nothing.
    mutating func deleteOverlay(_ id: UUID) {
        props.removeAll { $0.id == id }
        for c in propCollections.indices { propCollections[c].items.removeAll { $0 == id } }
        setOverlayClearTimer(id, timer: nil)
    }

    /// The countdown that takes this overlay down when it reaches zero, if one does. It is kept as an
    /// ordinary timer cue at 0:00, so the timer's own list of cues shows it too.
    func overlayClearTimer(_ id: UUID) -> UUID? {
        timers.first { t in t.kind != .elapsed && t.cues.contains { $0.at == 0 && $0.actions.contains(.hideProp(id)) } }?.id
    }

    /// Makes one countdown (or none) take this overlay down at zero, replacing any other that did.
    mutating func setOverlayClearTimer(_ id: UUID, timer: UUID?) {
        for t in timers.indices {
            for c in timers[t].cues.indices where timers[t].cues[c].at == 0 { timers[t].cues[c].actions.removeAll { $0 == .hideProp(id) } }
            timers[t].cues.removeAll { $0.at == 0 && $0.actions.isEmpty }
        }
        guard let timer, let t = timers.firstIndex(where: { $0.id == timer && $0.kind != .elapsed }) else { return }
        if let c = timers[t].cues.firstIndex(where: { $0.at == 0 }) {
            timers[t].cues[c].actions.append(.hideProp(id))
        } else {
            timers[t].cues.append(TimerCue(at: 0, actions: [.hideProp(id)]))
        }
    }
}

@MainActor
extension Store {
    /// Deletes an overlay, taking it off the screens first if it is showing.
    func deleteOverlay(_ id: UUID) {
        if Live.shared.props.contains(id) { Live.shared.props.remove(id) }
        editShow { $0.deleteOverlay(id) }
    }
}

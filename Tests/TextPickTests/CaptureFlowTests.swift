import Testing
@testable import TextPick

@Suite("Capture session state transitions")
struct CaptureFlowTests {
    @Test("A capture runs select → capture → recognize → idle")
    func happyPath() throws {
        var flow = CaptureFlow()
        let generationResult = flow.begin()
        let generation = try #require(generationResult)
        #expect(flow.phase == .selecting)

        let selected = flow.apply(.selectionFinished, generation: generation)
        #expect(selected && flow.phase == .capturing)
        let captured = flow.apply(.imageCaptured, generation: generation)
        #expect(captured && flow.phase == .recognizing)
        let recognized = flow.apply(.recognitionFinished, generation: generation)
        #expect(recognized && flow.phase == .idle)
        #expect(!flow.isBusy)
    }

    @Test("A second request while selecting does not stack another overlay")
    func noOverlappingSelections() throws {
        var flow = CaptureFlow()
        let firstResult = flow.begin()
        let first = try #require(firstResult)
        let second = flow.begin()
        #expect(second == nil)
        #expect(flow.generation == first)
        #expect(flow.phase == .selecting)
    }

    @Test("Cancelling a selection returns to idle")
    func cancelSelection() throws {
        var flow = CaptureFlow()
        let generationResult = flow.begin()
        let generation = try #require(generationResult)
        let cancelled = flow.apply(.selectionCancelled, generation: generation)
        #expect(cancelled && flow.phase == .idle)
    }

    @Test("A new capture supersedes recognition, and the old session's events are ignored")
    func supersedingRecognition() throws {
        var flow = CaptureFlow()
        let oldResult = flow.begin()
        let old = try #require(oldResult)
        flow.apply(.selectionFinished, generation: old)
        flow.apply(.imageCaptured, generation: old)

        let newResult = flow.begin()
        let new = try #require(newResult)
        #expect(new != old)
        #expect(flow.phase == .selecting)

        let staleAccepted = flow.apply(.recognitionFinished, generation: old)
        #expect(!staleAccepted)
        #expect(!flow.isCurrent(old))
        #expect(flow.isCurrent(new))
        #expect(flow.phase == .selecting)
    }

    @Test("Out-of-order events are rejected")
    func invalidTransitions() throws {
        var flow = CaptureFlow()
        let whileIdle = flow.apply(.selectionFinished, generation: flow.generation)
        #expect(!whileIdle)

        let generationResult = flow.begin()
        let generation = try #require(generationResult)
        let capturedEarly = flow.apply(.imageCaptured, generation: generation)
        let recognizedEarly = flow.apply(.recognitionFinished, generation: generation)
        #expect(!capturedEarly && !recognizedEarly)
        #expect(flow.phase == .selecting)
    }

    @Test("Failures and cancellation from any active phase return to idle", arguments: [
        CaptureEvent.failed, CaptureEvent.cancelled
    ])
    func failureRecovery(event: CaptureEvent) throws {
        for stepsBeforeFailure in 0...2 {
            var flow = CaptureFlow()
            let generationResult = flow.begin()
            let generation = try #require(generationResult)
            if stepsBeforeFailure >= 1 { flow.apply(.selectionFinished, generation: generation) }
            if stepsBeforeFailure >= 2 { flow.apply(.imageCaptured, generation: generation) }

            let accepted = flow.apply(event, generation: generation)
            #expect(accepted && flow.phase == .idle)
            let restarted = flow.begin()
            #expect(restarted != nil)
        }
    }
}

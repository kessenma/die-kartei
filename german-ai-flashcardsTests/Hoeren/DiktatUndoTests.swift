//
//  DiktatUndoTests.swift
//  german-ai-flashcardsTests
//
//  Kyle's bug (TestFlight 1.7 (10)): in Diktat's second try, Undo took back the first answer's
//  writing too. Each writing area now has its own undo stack: the iPad's Scribble field
//  (`DiktatTextView`) and the ink pads (`PencilCanvasView`, one per `PencilBoard` in `DiktatPads`).
//  The Pencil itself can't be driven on the simulator; these pin the stacks.
//

#if canImport(UIKit)
import PencilKit
import Testing
import UIKit
@testable import Die_Kartei

@MainActor
@Suite struct DiktatUndoTests {
    @Test func eachScribbleFieldUndoesOnlyItself() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 600, height: 600))
        let first = DiktatTextView(frame: CGRect(x: 0, y: 0, width: 600, height: 200))
        let second = DiktatTextView(frame: CGRect(x: 0, y: 300, width: 600, height: 200))
        window.addSubview(first)
        window.addSubview(second)
        let firstUndo = try #require(first.undoManager)
        let secondUndo = try #require(second.undoManager)
        #expect(firstUndo !== secondUndo)
        #expect(firstUndo !== window.undoManager)
        #expect(secondUndo !== window.undoManager)

        // Writing in the first field registers there only; undoing the second leaves it alone.
        firstUndo.registerUndo(withTarget: first) { $0.text = "" }
        first.text = "die Auschreibung"
        #expect(firstUndo.canUndo)
        #expect(!secondUndo.canUndo)
        secondUndo.registerUndo(withTarget: second) { $0.text = "" }
        second.text = "die Ausschreibung"
        secondUndo.undo()
        #expect(second.text.isEmpty)
        #expect(first.text == "die Auschreibung")
    }

    @Test func eachInkPadUndoesOnlyItself() throws {
        let pads = DiktatPads()
        #expect(pads.first !== pads.second)
        let first = PencilCanvasView(frame: CGRect(x: 0, y: 0, width: 400, height: 200))
        let second = PencilCanvasView(frame: CGRect(x: 0, y: 0, width: 400, height: 200))
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 800, height: 400))
        window.addSubview(first)
        window.addSubview(second)
        let firstUndo = try #require(first.undoManager)
        let secondUndo = try #require(second.undoManager)
        #expect(firstUndo !== secondUndo)

        let stroke = PKStroke(ink: PKInk(.pen, color: .black),
                              path: PKStrokePath(controlPoints: [
                                  PKStrokePoint(location: CGPoint(x: 10, y: 10), timeOffset: 0, size: CGSize(width: 3, height: 3),
                                                opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2),
                                  PKStrokePoint(location: CGPoint(x: 90, y: 40), timeOffset: 0.1, size: CGSize(width: 3, height: 3),
                                                opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2),
                              ], creationDate: Date()))
        first.replaceDrawing(PKDrawing(strokes: [stroke]))
        second.replaceDrawing(PKDrawing(strokes: [stroke, stroke]))
        #expect(firstUndo.canUndo && secondUndo.canUndo)
        // Undo in the second try's pad: the first answer's ink stays.
        secondUndo.undo()
        #expect(second.drawing.strokes.isEmpty)
        #expect(first.drawing.strokes.count == 1)
        #expect(!secondUndo.canUndo)
        #expect(firstUndo.canUndo)
    }
}
#endif

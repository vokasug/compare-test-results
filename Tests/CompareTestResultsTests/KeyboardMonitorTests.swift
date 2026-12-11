import AppKit
import Testing
@testable import CompareTestResults

@Suite
@MainActor
struct KeyboardMonitorTests {
    @Test
    func mapsPlainArrowKeys() {
        #expect(KeyboardMonitor.action(keyCode: 123, isSingle: false) == .previousFolder)
        #expect(KeyboardMonitor.action(keyCode: 124, isSingle: false) == .nextFolder)
        #expect(KeyboardMonitor.action(keyCode: 125, isSingle: false) == .nextFile)
        #expect(KeyboardMonitor.action(keyCode: 126, isSingle: false) == .previousFile)
    }

    @Test
    func escapeOnlyActsInSingleMode() {
        #expect(KeyboardMonitor.action(keyCode: 53, isSingle: true) == .exitSingle)
        #expect(KeyboardMonitor.action(keyCode: 53, isSingle: false) == nil)
    }

    @Test(arguments: [NSEvent.ModifierFlags.command, .option, .shift, .control])
    func modifiedArrowsAreNotIntercepted(modifier: NSEvent.ModifierFlags) {
        #expect(KeyboardMonitor.action(keyCode: 124, modifiers: modifier, isSingle: true) == nil)
    }

    @Test
    func unrelatedKeysPassThrough() {
        #expect(KeyboardMonitor.action(keyCode: 49, isSingle: true) == nil)
    }
}

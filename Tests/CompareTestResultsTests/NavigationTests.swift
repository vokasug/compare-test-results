import Testing
@testable import CompareTestResults

@Suite
struct NavigationTests {
    @Test
    func movesWithoutWrapping() {
        #expect(ComparisonNavigator.movedIndex(current: 0, delta: -1, count: 4) == 0)
        #expect(ComparisonNavigator.movedIndex(current: 0, delta: 1, count: 4) == 1)
        #expect(ComparisonNavigator.movedIndex(current: 3, delta: 1, count: 4) == 3)
        #expect(ComparisonNavigator.movedIndex(current: 3, delta: -1, count: 4) == 2)
    }

    @Test(arguments: 2...4)
    func supportsTwoThreeAndFourFolders(count: Int) {
        #expect(ComparisonNavigator.movedIndex(current: 0, delta: 1, count: count) == 1)
        #expect(ComparisonNavigator.movedIndex(current: count - 1, delta: 1, count: count) == count - 1)
    }

    @Test
    func invalidCurrentIndexUsesDirectionalEntryPoint() {
        #expect(ComparisonNavigator.movedIndex(current: nil, delta: 1, count: 3) == 0)
        #expect(ComparisonNavigator.movedIndex(current: nil, delta: -1, count: 3) == 2)
        #expect(ComparisonNavigator.movedIndex(current: 9, delta: 1, count: 3) == 0)
    }

    @Test
    func emptyCollectionIsNoOp() {
        #expect(ComparisonNavigator.movedIndex(current: nil, delta: 1, count: 0) == nil)
        #expect(ComparisonNavigator.movedIndex(current: 0, delta: 1, count: 0) == nil)
    }

    @Test
    func folderLettersAreStable() {
        #expect((0..<4).map(FolderPalette.letter(at:)) == ["A", "B", "C", "D"])
        #expect(FolderPalette.letter(at: 4) == "?")
    }
}

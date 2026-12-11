import Foundation

struct ComparisonNavigator {
    static func movedIndex(current: Int?, delta: Int, count: Int) -> Int? {
        guard count > 0, delta != 0 else { return nil }
        guard let current, current >= 0, current < count else {
            return delta > 0 ? 0 : count - 1
        }
        return min(max(current + delta, 0), count - 1)
    }
}

struct FolderPalette {
    static let letters = ["A", "B", "C", "D"]

    static func letter(at index: Int) -> String {
        guard letters.indices.contains(index) else { return "?" }
        return letters[index]
    }
}

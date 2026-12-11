import Foundation

enum RussianPlurals {
    static func files(_ count: Int) -> String {
        plural(count, one: "файл", few: "файла", many: "файлов")
    }

    static func folders(_ count: Int) -> String {
        plural(count, one: "папка", few: "папки", many: "папок")
    }

    static func plural(_ count: Int, one: String, few: String, many: String) -> String {
        let value = abs(count)
        let lastTwo = value % 100
        if (11...14).contains(lastTwo) { return many }
        switch value % 10 {
        case 1: return one
        case 2...4: return few
        default: return many
        }
    }
}

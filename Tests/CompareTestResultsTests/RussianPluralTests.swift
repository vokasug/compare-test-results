import Testing
@testable import CompareTestResults

@Suite
struct RussianPluralTests {
    @Test(arguments: [
        (0, "файлов"),
        (1, "файл"),
        (2, "файла"),
        (4, "файла"),
        (5, "файлов"),
        (11, "файлов"),
        (21, "файл"),
        (22, "файла"),
        (25, "файлов"),
        (111, "файлов")
    ])
    func fileForms(count: Int, expected: String) {
        #expect(RussianPlurals.files(count) == expected)
    }

    @Test
    func folderForms() {
        #expect(RussianPlurals.folders(1) == "папка")
        #expect(RussianPlurals.folders(2) == "папки")
        #expect(RussianPlurals.folders(4) == "папки")
        #expect(RussianPlurals.folders(5) == "папок")
    }
}

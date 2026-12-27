# PLAN.md — технический план Compare test results

Основа: [SPEC.md](SPEC.md). Реализация ведётся без внешних package-зависимостей и без обязательного Xcode IDE.

## 1. Архитектура

**Паттерн:** небольшой MVVM с одним `@MainActor`-хранилищем состояния и чистыми тестируемыми моделями/алгоритмами.

- **SwiftUI** — окно, sidebar, toolbar, меню, панели, пустые состояния, sheet настроек папок.
- **AppKit** — `NSOpenPanel`, responder chain, `NSEvent`, `NSWorkspace`, интеграция `WKWebView`.
- **WebKit** — отдельный живой `WKWebView` на каждую видимую существующую версию.
- **Foundation** — рекурсивное сканирование, метаданные файлов, `UserDefaults`.
- **Swift Testing / XCTest** — автоматические тесты без графического интерфейса.

Поток данных однонаправленный:

```text
FolderPicker ─┐
Keyboard ─────┼─> ComparisonStore ─> SwiftUI Views
File actions ─┘          │
                         ├─> FileSystemScanner ─> [ComparedFile]
                         └─> BrowserRepresentable ─> WKWebView
```

`ComparisonStore` — единственный источник истины для папок, списка файлов, выбранной версии и режима отображения. View не хранит собственной копии навигационного состояния.

## 2. Структура проекта

```text
Package.swift
SPEC.md
PLAN.md
README.md
Sources/
  CompareTestResults/
    CompareTestResultsApp.swift             # @main, WindowGroup, commands
    Models/
      FolderSource.swift          # папка A–D
      ComparedFile.swift          # файл и версии по folderID
      NavigationAction.swift      # чистые команды клавиатуры
    Services/
      FileSystemScanner.swift     # union рекурсивного сканирования
      FolderPicker.swift          # NSOpenPanel
      FolderPersistence.swift     # сохранение путей
      KeyboardMonitor.swift       # локальные keyDown-события
    State/
      ComparisonStore.swift       # состояние и все навигационные операции
    Views/
      RootView.swift              # NavigationSplitView
      FileSidebar.swift           # список, поиск, счётчик версий
      ComparisonView.swift        # HStack 1–4 колонок / одиночный режим
      PreviewPane.swift           # заголовок, рамка, пустые состояния
      BrowserView.swift           # NSViewRepresentable и WKWebView subclass
      FolderManagementView.swift  # управление набором папок
      StatusBar.swift             # текущий контекст и подсказки
Resources/
  AppIcon.svg                     # редактируемый исходник иконки
Scripts/
  build-app.sh                    # release build + .app + ad-hoc signature
  make-icon.swift                   # генерация iconset средствами AppKit
Tests/
  CompareTestResultsTests/
    FileSystemScannerTests.swift
    NavigationTests.swift
    StoreTests.swift
dist/
  Compare test results.app                    # результат сборки, не исходник
```

Фактическая структура может быть немного упрощена, если объединение маленьких типов уменьшает шаблонный код, но границы ответственности сохраняются.

## 3. Модели

### 3.1 FolderSource

```swift
struct FolderSource: Identifiable, Hashable, Sendable {
    let id: UUID
    let url: URL
    var name: String { url.lastPathComponent }
}
```

- URL нормализуется через `standardizedFileURL` для предотвращения дублей.
- Буква и цвет вычисляются по текущему индексу, а не хранятся в модели.
- Идентификатор остаётся стабильным при сканировании и перемещении папки.

### 3.2 FileVersion и ComparedFile

```swift
struct FileVersion: Hashable, Sendable {
    let url: URL
    let fileSize: Int64
    let modificationDate: Date?
}

struct ComparedFile: Identifiable, Hashable, Sendable {
    let relativePath: String       // id и ключ сопоставления
    let name: String
    let versions: [UUID: FileVersion]
}
```

Метаданные входят в ключ загрузки WebView: изменение размера/dates обновляет только изменённую версию.

### 3.3 Режим и навигация

```swift
enum PresentationMode { case comparison, single }
enum NavigationAction { case previousFolder, nextFolder, previousFile, nextFile, exitSingle }
```

Алгоритмы индексирования вынесены в чистый `ComparisonNavigator`:

- горизонталь: `min(max(index + delta, 0), folders.count - 1)`;
- вертикаль: то же по массиву видимых файлов;
- если текущий файл скрыт поиском, вертикальная навигация начинается с ближайшего видимого элемента;
- пустая версия не пропускается;
- навигация при пустом массиве — no-op.

## 4. Сканирование и жизненный цикл данных

1. `FileSystemScanner` запускается вне main actor через `Task.detached`.
2. Для каждой папки `FileManager.DirectoryEnumerator` рекурсивно перебирает regular files.
3. Пропускаются hidden files и package contents; symlink-зацикливание исключается стандартным enumerator без ручного следования каталогам-ссылкам.
4. Расширение проверяется через `url.pathExtension.lowercased()`.
5. Ключ — путь относительно `folder.url`, с `/` независимо от платформенного представления.
6. Результаты объединяются по `relativePath`; сортировка — `localizedStandardCompare`, затем стабильный tie-break по самой строке.
7. Возвращаются value types на main actor.
8. `scanGeneration` защищает от позднего completion устаревшей задачи после быстрой смены папок.
9. Выбранный `relativePath` сохраняется по возможности. Если файл исчез, выбирается элемент с минимальным сдвигом индекса.
10. `reloadSelected()` увеличивает только token выбранной папки; `reloadAll()` увеличивает все token и запускает новое сканирование.

Постоянный FSEvents-watcher в первой версии не добавляется: ручное обновление предсказуемо для анимированных документов и не создаёт лишних перезагрузок во время записи файлов.

## 5. WKWebView-мост

### 5.1 Создание

`BrowserView: NSViewRepresentable` создаёт subclass `PreviewWebView: WKWebView`.

Конфигурация:

- `WKWebpagePreferences.allowsContentJavaScript = true`;
- `allowsMagnification = true` для trackpad pinch;
- обычные независимые WebKit process/data store;
- `navigationDelegate` сообщает loading/error состояние;
- без изменения исходных файлов; после загрузки standalone SVG небольшой JavaScript вписывает его в viewport панели с сохранением пропорций.

### 5.2 Загрузка

```swift
webView.loadFileURL(version.url, allowingReadAccessTo: folder.url)
```

`updateNSView` вызывает загрузку только если изменился составной ключ:

```text
folderID + relativePath + fileSize + modificationDate + reloadToken
```

Это предотвращает циклические reload при каждом SwiftUI render.

### 5.3 Клики и события

- `PreviewWebView.mouseDown(with:)` сначала вызывает `onSelect`, затем обязательно `super.mouseDown(with:)`.
- `acceptsFirstResponder == true`.
- При смене выбранной папки стрелками хранилище запрашивает фокус у соответствующего WebView через слабый реестр `PreviewFocusRegistry`.
- Реестр содержит `weak` ссылки, не продлевает жизнь WebView и не создаёт retain cycle.
- Никаких прозрачных overlay поверх документа. Рамка выбора строится снаружи WebView.

### 5.4 Ошибки

Coordinator отслеживает `didStartProvisionalNavigation`, `didFinish`, `didFail*` и передаёт View только локальное состояние loading/error. Ошибка одной панели не меняет остальные.

## 6. Клавиатура и фокус

`KeyboardMonitor` устанавливает **локальный** монитор `.keyDown`; глобальный монитор и Accessibility permission не нужны.

Обработчик:

1. Игнорирует событие, если открыт `NSOpenPanel`, sheet/modal или native text editing responder.
2. Игнорирует любые стрелки с Command/Option/Shift/Control.
3. Преобразует keyCode `123/124/125/126` в left/right/down/up; keyCode `53` — Escape.
4. Передаёт action в `ComparisonStore`.
5. Возвращает `nil` только для реально обработанного события; остальные события возвращает системе.

`Esc` обрабатывается только в одиночном режиме. Команды меню `⌘R`, `⇧⌘R`, `⌘O`, `⇧⌘O`, `⌘↩` реализуются стандартными SwiftUI Commands и не дублируются монитором.

## 7. UI-композиция

### 7.1 RootView

- `NavigationSplitView(columnVisibility:)` с sidebar шириной примерно 230–320 pt.
- При `single` устанавливается `.detailOnly`, при возврате — `.all`.
- `navigationTitle` содержит текущий файл.
- Toolbar построена из стандартных Button/Menu с SF Symbols и accessibility labels.
- `.frame(minWidth:minHeight:)` и `.defaultSize` задают удобную стартовую геометрию.

### 7.2 Sidebar

- Заголовок «Файлы» и общий счётчик.
- `.searchable` с фильтрацией по `relativePath`.
- `List(selection:)` с иконкой по типу, двухстрочным label и badge `n/N`.
- Клик по строке меняет текущий файл во всех колонках, сохраняя выбранную папку.

### 7.3 ComparisonView

- `HStack(spacing: 10)` + равные `frame(maxWidth: .infinity, maxHeight: .infinity)`.
- Все папки остаются видимыми, включая отсутствующие версии.
- В одиночном режиме создаётся только панель выбранной папки; остальные WebView удаляются и освобождают ресурсы.
- Header остаётся видимым независимо от загрузки документа.
- Одиночный header дополнительно содержит «N из M» и previous/next controls.

### 7.4 Цвет и доступность

- Системный `Color.accentColor` для выбранной панели.
- Цветные badges папок дополняются буквами A/B/C/D.
- Dynamic Type на macOS и стандартные control sizes не блокируются фиксированными размерами текста.
- Все icon-only кнопки имеют `help` и accessibility label.
- Анимации выбора короткие и отключаются через `.animation(nil)` при Reduce Motion; само содержимое HTML контролируется его автором.

## 8. Управление папками и действия

- `⌘O`: `NSOpenPanel` с `allowsMultipleSelection = true`, принимаются только 2–4 каталога.
- `⇧⌘O` и toolbar Plus: добавление одной папки, если их меньше четырёх.
- Sheet «Папки» содержит список, полные пути, удаление, добавление и изменение порядка.
- `NSWorkspace.shared.open(url)` — открыть выбранную версию в приложении по умолчанию (обычно браузере).
- `NSWorkspace.shared.activateFileViewerSelecting([url])` — показать в Finder.
- Перед действием проверяется существование версии; недоступные кнопки disabled.

## 9. Сохранение и первый запуск

`FolderPersistence` хранит массив строк путей и признак уже выполненной настройки.

- Если сохранённого значения нет, список папок остаётся пустым: приложение не содержит демонстрационных или машинно-зависимых путей. Пользователь выбирает папки через `⌘O`.
- Недоступные сохранённые пути не отбрасываются молча: они попадают в список с ошибкой сканирования, чтобы пользователь понял причину пустоты.
- Путь выбранного файла можно восстановить, только если он присутствует после сканирования.
- Не используются security-scoped bookmarks без sandbox: текущий локальный `.app` запускается без App Sandbox. Если позднее включить sandbox, потребуется заменить persistence на security-scoped bookmarks.

## 10. Упаковка

`Scripts/build-app.sh`:

1. Проверяет `swift`, `iconutil` и macOS.
2. Выполняет `swift build -c release`.
3. Создаёт `dist/Compare test results.app/Contents/MacOS` и `Resources`.
4. Копирует executable, `Info.plist`, `AppIcon.icns`.
5. Заполняет `CFBundleIdentifier`, versions, `LSMinimumSystemVersion = 14.0`, category и Retina flags.
6. Выполняет ad-hoc `codesign --force --deep --sign -` для корректного локального запуска.
7. Печатает абсолютный путь готового приложения.

Иконка создаётся как простой геометрический символ двух соседних окон с акцентной рамкой. В `Resources` сохраняется редактируемый SVG, а build-артефакты генерируются в `dist`, не в исходники.

## 11. Тестирование

### 11.1 Автоматические unit/integration tests

**FileSystemScannerTests**

- объединение файлов двух/четырёх временных папок;
- `.html`, `.htm`, `.HTML`, `.svg`, `.png`, `.PNG`; игнорирование `.txt`, `.jpg`, hidden files;
- совпадение по вложенному относительному пути;
- два одинаковых basename в разных subdirectories не смешиваются;
- missing version формирует корректный `versions` dictionary;
- детерминированная сортировка;
- несуществующая папка возвращает ошибку без потери результатов остальных папок.

**NavigationTests**

- все четыре направления;
- границы без wrap;
- 2, 3 и 4 папки;
- одиночный и comparison используют один и тот же алгоритм;
- отсутствующая версия не пропускается;
- пустой список и отфильтрованный список.

**StoreTests**

- начальный выбор после сканирования;
- смена папки и файла;
- сохранение выбора после повторного сканирования;
- удаление/добавление/перестановка папок;
- запрет дублей и лимит 4;
- token перезагрузки только выбранной версии и всех версий;
- вход/выход из single с сохранением контекста.

### 11.2 Сборочные и ручные проверки

- `swift test` и `swift build -c release` завершаются без ошибок.
- Готовый `.app` запускается с папками, выбранными пользователем.
- Визуально проверяются Canvas HTML, SVG и PNG, light/dark, 2–4 колонки, отсутствующий файл, одиночный режим.
- Через macOS UI/keyboard события проверяются click selection и стрелки, если текущая сессия имеет необходимые системные разрешения.
- Проверяется, что процесс приложения остаётся активным и не содержит crash-loop.
- `codesign --verify --deep --strict` подтверждает целостность локального bundle.

## 12. Порядок выполнения

1. Создать package и чистые модели/scanner/navigation.
2. Написать и прогнать тесты моделей и алгоритмов.
3. Реализовать `ComparisonStore` и его тесты.
4. Реализовать WebView bridge и keyboard monitor.
5. Собрать SwiftUI layout и все состояния.
6. Добавить folder picker, меню, persistence и системные действия.
7. Создать иконку и packaging script; собрать `.app`.
8. Запустить приложение на локальных тестовых папках и провести приёмку.
9. Написать README с фактически реализованными возможностями и ограничениями.
10. Финально сверить реализацию с критериями SPEC и перечислить результаты проверок.

import Foundation

enum DockLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case simplifiedChinese = "zh-Hans"
    case englishUS = "en-US"
    case french = "fr"
    case german = "de"
    case spanish = "es"
    case japanese = "ja"
    case traditionalChinese = "zh-Hant"
    case korean = "ko"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .simplifiedChinese: "简体中文"
        case .englishUS: "English (US)"
        case .french: "Français"
        case .german: "Deutsch"
        case .spanish: "Español"
        case .japanese: "日本語"
        case .traditionalChinese: "繁體中文"
        case .korean: "한국어"
        }
    }
}

enum DockStrings {
    static func text(_ key: Key, language: DockLanguage) -> String {
        supplementalTranslations[language]?[key]
            ?? translations[language]?[key]
            ?? supplementalTranslations[.englishUS]?[key]
            ?? translations[.englishUS]?[key]
            ?? key.rawValue
    }

    static func missingKeys(for language: DockLanguage) -> [Key] {
        Key.allCases.filter {
            translations[language]?[$0] == nil && supplementalTranslations[language]?[$0] == nil
        }
    }

    enum Key: String, CaseIterable {
        case settingsTitle
        case version
        case position
        case dockEdge
        case left
        case right
        case bottom
        case size
        case dockLength
        case thickness
        case itemSpacing
        case resizeHelp
        case behavior
        case showWindowTitles
        case windowPreview
        case livePreview
        case captureWhenPinned
        case previewPanelSize
        case snapshotHelp
        case automaticallyHide
        case revealStrip
        case hideDelay
        case windowPinning
        case permissionHelp
        case inputMonitoring
        case accessibility
        case screenRecording
        case authorized
        case notAuthorized
        case request
        case openSettings
        case refreshStatus
        case savedWindows
        case restoreSavedWindows
        case savedWindowsHelp
        case clearSavedWindows
        case copyDiagnostics
        case language
        case dockMini
        case activateWindow
        case removeFromDock
        case tryAgain
        case appClosed
        case remove
        case chooseWindow
        case accessibilitySettings
        case addActiveWindow
        case noPinnedWindows
        case pinnedWindows
        case showDockPanel
        case checkPermissionRetry
        case settings
        case quit
        case loadingPreview
        case previewUnavailable
        case screenRecordingSettings
        case pinningOff
        case readyToPin
        case allowInputMonitoring
        case allowAccessibility
        case mouseMonitoringUnavailable
        case mouseMonitoringDisabled
        case windowNotPinned
        case windowNoLongerAvailable
        case windowAlreadyPinned
        case dropInsideDock
        case previewUnavailableStatus
        case permissionAuthorized
        case permissionNotAuthorized
        case capturingPreview
        case snapshotRequiresMacOS14
        case activeWindowAccessibilityRequired
        case noActiveAppWindow
        case alreadyPinned
        case activeWindowChanged
        case windowNotActivatable
        case windowNotVisible
        case windowNotVisibleStill
        case clearSavedWindowsTitle
        case clearSavedWindowsMessage
        case clearAll
        case cancel
        case noCurrentWindows
        case alreadyPinnedOrUnavailable
        case listWindowsFailed
        case copyDiagnosticsTitle
        case copyDiagnosticsMessage
        case copyDiagnosticsConfirm
        case unavailableWindow
        case activationAccessibilityRequired
        case restorePositionFailed
        case chooseWindowTitle
        case chooseWindowMessage
        case untitled
        case windowNumber
        case restoreSelectedWindow
        case permissionPromptHelp
        case permissionClientPath
        case processAuthorized
        case pinShortcut
        case automaticPreviewHeight
        case previewPanelHeight
        case previewOffHelp
        case disabled
        case recordShortcut
        case pressShortcut
        case shortcutConflict
        case shortcutUnavailable
        case settingsOpenFailed
        case promptNotShownHint
        case launchAtLogin
        case launchAtLoginApproval
        case launchAtLoginFailed
        case restartForPermissions
        case restartDockMini
        case generalSection
        case dockLayoutSection
        case previewSection
        case autoHideSection
        case permissionsSection
        case windowPinnedToast
    }

    private static let translations: [DockLanguage: [Key: String]] = [
        .englishUS: [
            .settingsTitle: "Dock Mini Settings", .version: "Version", .position: "Position", .dockEdge: "Dock edge", .left: "Left", .right: "Right", .bottom: "Bottom",
            .previewPanelSize: "Preview panel width",
            .size: "Size", .dockLength: "Dock length", .thickness: "Thickness", .itemSpacing: "Item spacing", .resizeHelp: "Drag the panel edges to resize; icons scale with panel thickness.",
            .behavior: "Behavior", .showWindowTitles: "Show window titles", .windowPreview: "Window preview", .livePreview: "Live preview", .captureWhenPinned: "Capture when pinned",
            .snapshotHelp: "A still image is captured when a window is pinned and kept in memory only. Screen Recording permission may be required. This mode requires macOS 14 or later.",
            .previewOffHelp: "Hovering a pinned item shows no preview. Clicking a pinned item still activates its window.",

            .automaticallyHide: "Automatically hide", .revealStrip: "Reveal strip", .hideDelay: "Hide delay", .windowPinning: "Window pinning",
            .permissionHelp: "If Dock Mini is missing from Input Monitoring, open Settings, click +, and add the packaged Dock Mini.app from Applications. Do not authorize the SwiftPM executable.", .inputMonitoring: "Input Monitoring", .accessibility: "Accessibility", .screenRecording: "Screen Recording",
            .authorized: "Authorized", .notAuthorized: "Not Authorized", .request: "Request", .openSettings: "Open Settings", .refreshStatus: "Refresh Status",
            .savedWindows: "Saved windows", .restoreSavedWindows: "Restore saved window entries on launch", .savedWindowsHelp: "Window identity and titles are not saved. Choose the exact window again after relaunch.",
            .clearSavedWindows: "Clear Saved Windows", .copyDiagnostics: "Copy Diagnostics…", .language: "Language", .dockMini: "Dock Mini", .activateWindow: "Activate window",
            .removeFromDock: "Remove from Dock Mini", .tryAgain: "Try Again", .appClosed: "App closed", .remove: "Remove", .chooseWindow: "Choose Window…", .accessibilitySettings: "Accessibility Settings…",
            .addActiveWindow: "Add Active Window", .noPinnedWindows: "No pinned windows", .pinnedWindows: "Pinned Windows", .showDockPanel: "Show Dock Panel", .checkPermissionRetry: "Check Permission & Retry",
            .settings: "Settings…", .quit: "Quit Dock Mini", .loadingPreview: "Loading Preview…", .previewUnavailable: "Preview Unavailable", .screenRecordingSettings: "Screen Recording Settings…",
            .pinningOff: "Window pinning is off", .readyToPin: "Ready to pin windows", .allowInputMonitoring: "Allow Dock Mini in Input Monitoring settings, then check permission and retry.",
            .allowAccessibility: "Allow Dock Mini in Accessibility settings, then check permission and retry.", .mouseMonitoringUnavailable: "Mouse monitoring could not start", .mouseMonitoringDisabled: "Mouse monitoring was disabled by macOS",
            .windowNotPinned: "Window not pinned. Dock Mini couldn't match the dragged window to an app window. Try dragging its title bar.", .windowNoLongerAvailable: "The dragged window changed or closed before drop. Try again.",
            .windowAlreadyPinned: "This window is already pinned.", .dropInsideDock: "Drop the window inside Dock Mini to pin it.", .previewUnavailableStatus: "Preview unavailable. Check Screen Recording settings or try another window.",
            .permissionAuthorized: "Authorized", .permissionNotAuthorized: "Not Authorized", .capturingPreview: "Capturing Preview…", .snapshotRequiresMacOS14: "Still previews require macOS 14 or later."
        ],
        .simplifiedChinese: [
            .settingsTitle: "Dock Mini 设置", .version: "版本", .position: "位置", .dockEdge: "面板边缘", .left: "左侧", .right: "右侧", .bottom: "底部", .previewPanelSize: "预览面板宽度", .size: "尺寸", .dockLength: "面板长度", .thickness: "面板厚度", .itemSpacing: "项目间距", .resizeHelp: "拖动面板边缘调整大小；图标会随面板厚度缩放。", .behavior: "行为", .showWindowTitles: "显示窗口标题", .windowPreview: "窗口预览", .livePreview: "实时预览", .captureWhenPinned: "固定时截图", .snapshotHelp: "固定窗口时截取静态图像，仅保留在内存中。可能需要屏幕录制权限。此模式需要 macOS 14 或更高版本。",
            .previewOffHelp: "悬停固定项时不显示预览，点击固定项仍会激活对应窗口。",
 .automaticallyHide: "自动隐藏", .revealStrip: "露出区域", .hideDelay: "隐藏延迟", .windowPinning: "固定窗口", .permissionHelp: "如果输入监控列表中没有 Dock Mini，请打开设置，点“+”，从“应用程序”添加已打包的 Dock Mini.app。不要选择 swift run 启动的可执行文件。", .inputMonitoring: "输入监控", .accessibility: "辅助功能", .screenRecording: "屏幕录制", .authorized: "已授权", .notAuthorized: "未授权", .request: "申请", .openSettings: "打开设置", .refreshStatus: "刷新状态", .savedWindows: "已保存窗口", .restoreSavedWindows: "启动时恢复已保存窗口", .savedWindowsHelp: "不会保存窗口身份和标题。重新启动后请重新选择准确窗口。", .clearSavedWindows: "清除已保存窗口", .copyDiagnostics: "复制诊断信息…", .language: "语言", .dockMini: "Dock Mini", .activateWindow: "激活窗口", .removeFromDock: "从 Dock Mini 移除", .tryAgain: "重试", .appClosed: "应用已关闭", .remove: "移除", .chooseWindow: "选择窗口…", .accessibilitySettings: "辅助功能设置…", .addActiveWindow: "添加当前窗口", .noPinnedWindows: "没有固定的窗口", .pinnedWindows: "已固定窗口", .showDockPanel: "显示 Dock 面板", .checkPermissionRetry: "检查权限并重试", .settings: "设置…", .quit: "退出 Dock Mini", .loadingPreview: "正在加载预览…", .previewUnavailable: "预览不可用", .screenRecordingSettings: "屏幕录制设置…", .pinningOff: "窗口固定已关闭", .readyToPin: "可以固定窗口", .allowInputMonitoring: "请在输入监控设置中允许 Dock Mini，然后检查权限并重试。", .allowAccessibility: "请在辅助功能设置中允许 Dock Mini，然后检查权限并重试。", .mouseMonitoringUnavailable: "无法启动鼠标监控", .mouseMonitoringDisabled: "鼠标监控已被 macOS 停用", .windowNotPinned: "未能固定窗口。Dock Mini 无法匹配拖动的窗口，请尝试拖动窗口标题栏。", .windowNoLongerAvailable: "窗口在放下前已更改或关闭，请重试。", .windowAlreadyPinned: "此窗口已固定。", .dropInsideDock: "请将窗口放入 Dock Mini 面板以固定。", .previewUnavailableStatus: "预览不可用。请检查屏幕录制设置或尝试其他窗口。", .permissionAuthorized: "已授权", .permissionNotAuthorized: "未授权", .capturingPreview: "正在截取预览…", .snapshotRequiresMacOS14: "静态预览需要 macOS 14 或更高版本。"
        ],
        .french: [
            .pinShortcut: "Raccourci pour épingler la fenêtre actuelle", .recordShortcut: "Enregistrer le raccourci", .pressShortcut: "Appuyez sur un raccourci…", .shortcutConflict: "Ce raccourci est déjà utilisé par une autre app.", .shortcutUnavailable: "Ce raccourci n’a pas pu être enregistré. Choisissez un autre raccourci ou redémarrez Dock Mini.", .automaticPreviewHeight: "Adapter automatiquement la hauteur à l’image", .previewPanelHeight: "Hauteur du panneau d’aperçu", .disabled: "Désactivé",
            .settingsTitle: "Réglages Dock Mini", .version: "Version", .position: "Position", .dockEdge: "Bord du dock", .left: "Gauche", .right: "Droite", .bottom: "Bas", .size: "Taille", .dockLength: "Longueur du dock", .thickness: "Épaisseur", .itemSpacing: "Espacement", .resizeHelp: "Faites glisser les bords pour redimensionner ; les icônes s’adaptent.", .behavior: "Comportement", .showWindowTitles: "Afficher les titres des fenêtres", .windowPreview: "Aperçu des fenêtres", .livePreview: "Aperçu en direct", .captureWhenPinned: "Capture à l’épinglage", .snapshotHelp: "Une image est capturée à l’épinglage et conservée en mémoire. L’autorisation d’enregistrement de l’écran peut être nécessaire (macOS 14 ou ultérieur).",
            .previewOffHelp: "Le survol d’un élément épinglé n’affiche aucun aperçu. Un clic sur un élément épinglé active toujours sa fenêtre.",
 .automaticallyHide: "Masquer automatiquement", .revealStrip: "Bande de révélation", .hideDelay: "Délai de masquage", .windowPinning: "Épinglage des fenêtres", .permissionHelp: "Demander lance l’autorisation système si disponible. Après un refus, utilisez Ouvrir les réglages.", .inputMonitoring: "Surveillance de la saisie", .accessibility: "Accessibilité", .screenRecording: "Enregistrement de l’écran", .authorized: "Autorisé", .notAuthorized: "Non autorisé", .request: "Demander", .openSettings: "Ouvrir les réglages", .refreshStatus: "Actualiser l’état", .savedWindows: "Fenêtres enregistrées", .restoreSavedWindows: "Restaurer au lancement", .savedWindowsHelp: "L’identité et les titres ne sont pas enregistrés. Choisissez à nouveau la fenêtre exacte après le redémarrage.", .clearSavedWindows: "Effacer les fenêtres", .copyDiagnostics: "Copier les diagnostics…", .language: "Langue", .dockMini: "Dock Mini", .activateWindow: "Activer la fenêtre", .removeFromDock: "Retirer de Dock Mini", .tryAgain: "Réessayer", .appClosed: "App fermée", .remove: "Retirer", .chooseWindow: "Choisir une fenêtre…", .accessibilitySettings: "Réglages Accessibilité…", .addActiveWindow: "Ajouter la fenêtre active", .noPinnedWindows: "Aucune fenêtre épinglée", .pinnedWindows: "Fenêtres épinglées", .showDockPanel: "Afficher le panneau", .checkPermissionRetry: "Vérifier et réessayer", .settings: "Réglages…", .quit: "Quitter Dock Mini", .loadingPreview: "Chargement de l’aperçu…", .previewUnavailable: "Aperçu indisponible", .screenRecordingSettings: "Réglages d’enregistrement…", .pinningOff: "Épinglage désactivé", .readyToPin: "Prêt à épingler", .allowInputMonitoring: "Autorisez Dock Mini dans Surveillance de la saisie, puis réessayez.", .allowAccessibility: "Autorisez Dock Mini dans Accessibilité, puis réessayez.", .mouseMonitoringUnavailable: "Impossible de démarrer la surveillance", .mouseMonitoringDisabled: "Surveillance désactivée par macOS", .windowNotPinned: "Fenêtre non épinglée. Faites glisser sa barre de titre.", .windowNoLongerAvailable: "La fenêtre a changé ou s’est fermée. Réessayez.", .windowAlreadyPinned: "Cette fenêtre est déjà épinglée.", .dropInsideDock: "Déposez la fenêtre dans Dock Mini pour l’épingler.", .previewUnavailableStatus: "Aperçu indisponible. Vérifiez l’enregistrement de l’écran ou essayez une autre fenêtre.", .permissionAuthorized: "Autorisé", .permissionNotAuthorized: "Non autorisé", .capturingPreview: "Capture de l’aperçu…", .snapshotRequiresMacOS14: "Les aperçus fixes nécessitent macOS 14 ou ultérieur."
        ],
        .german: [
            .pinShortcut: "Kurzbefehl zum Anheften des aktuellen Fensters", .recordShortcut: "Kurzbefehl aufnehmen", .pressShortcut: "Kurzbefehl drücken…", .shortcutConflict: "Dieser Kurzbefehl wird bereits von einer anderen App verwendet.", .shortcutUnavailable: "Dieser Kurzbefehl konnte nicht registriert werden. Wähle einen anderen Kurzbefehl oder starte Dock Mini neu.", .automaticPreviewHeight: "Vorschauhöhe automatisch an das Bild anpassen", .previewPanelHeight: "Höhe des Vorschaufensters", .disabled: "Aus",
            .settingsTitle: "Dock Mini Einstellungen", .version: "Version", .position: "Position", .dockEdge: "Dock-Kante", .left: "Links", .right: "Rechts", .bottom: "Unten", .size: "Größe", .dockLength: "Dock-Länge", .thickness: "Dicke", .itemSpacing: "Elementabstand", .resizeHelp: "Ziehe die Kanten zum Ändern der Größe; Symbole passen sich an.", .behavior: "Verhalten", .showWindowTitles: "Fenstertitel anzeigen", .windowPreview: "Fenstervorschau", .livePreview: "Live-Vorschau", .captureWhenPinned: "Beim Anheften aufnehmen", .snapshotHelp: "Beim Anheften wird ein Bild aufgenommen und nur im Speicher gehalten. Bildschirmaufnahme kann erforderlich sein (macOS 14 oder neuer).",
            .previewOffHelp: "Beim Überfahren eines angehefteten Elements wird keine Vorschau angezeigt. Ein Klick auf ein Element aktiviert weiterhin sein Fenster.",
 .automaticallyHide: "Automatisch ausblenden", .revealStrip: "Einblandleiste", .hideDelay: "Ausblendverzögerung", .windowPinning: "Fenster anheften", .permissionHelp: "Anfordern startet den Systemdialog, sofern verfügbar. Nach einer Ablehnung öffne die Einstellungen.", .inputMonitoring: "Eingabeüberwachung", .accessibility: "Bedienungshilfen", .screenRecording: "Bildschirmaufnahme", .authorized: "Autorisert", .notAuthorized: "Nicht autorisiert", .request: "Anfordern", .openSettings: "Einstellungen öffnen", .refreshStatus: "Status aktualisieren", .savedWindows: "Gespeicherte Fenster", .restoreSavedWindows: "Beim Start wiederherstellen", .savedWindowsHelp: "Fensteridentität und Titel werden nicht gespeichert. Wähle nach dem Neustart erneut das genaue Fenster.", .clearSavedWindows: "Gespeicherte Fenster löschen", .copyDiagnostics: "Diagnose kopieren…", .language: "Sprache", .dockMini: "Dock Mini", .activateWindow: "Fenster aktivieren", .removeFromDock: "Aus Dock Mini entfernen", .tryAgain: "Erneut versuchen", .appClosed: "App geschlossen", .remove: "Entfernen", .chooseWindow: "Fenster auswählen…", .accessibilitySettings: "Bedienungshilfen…", .addActiveWindow: "Aktives Fenster hinzufügen", .noPinnedWindows: "Keine angehefteten Fenster", .pinnedWindows: "Angeheftete Fenster", .showDockPanel: "Dock-Panel anzeigen", .checkPermissionRetry: "Berechtigung prüfen und erneut versuchen", .settings: "Einstellungen…", .quit: "Dock Mini beenden", .loadingPreview: "Vorschau wird geladen…", .previewUnavailable: "Vorschau nicht verfügbar", .screenRecordingSettings: "Bildschirmaufnahme-Einstellungen…", .pinningOff: "Anheften ist deaktiviert", .readyToPin: "Bereit zum Anheften", .allowInputMonitoring: "Erlaube Dock Mini in der Eingabeüberwachung und versuche es erneut.", .allowAccessibility: "Erlaube Dock Mini in den Bedienungshilfen und versuche es erneut.", .mouseMonitoringUnavailable: "Mausüberwachung konnte nicht starten", .mouseMonitoringDisabled: "Mausüberwachung wurde von macOS deaktiviert", .windowNotPinned: "Fenster nicht angeheftet. Ziehe die Titelleiste.", .windowNoLongerAvailable: "Das Fenster wurde geändert oder geschlossen. Erneut versuchen.", .windowAlreadyPinned: "Dieses Fenster ist bereits angeheftet.", .dropInsideDock: "Ziehe das Fenster zum Anheften in Dock Mini.", .previewUnavailableStatus: "Vorschau nicht verfügbar. Prüfe die Bildschirmaufnahme oder versuche ein anderes Fenster.", .permissionAuthorized: "Autorisiert", .permissionNotAuthorized: "Nicht autorisiert", .capturingPreview: "Vorschau wird aufgenommen…", .snapshotRequiresMacOS14: "Standbildvorschauen erfordern macOS 14 oder neuer."
        ],
        .spanish: [
            .pinShortcut: "Atajo para fijar la ventana actual", .recordShortcut: "Grabar atajo", .pressShortcut: "Pulsa un atajo…", .shortcutConflict: "Otra app ya está usando este atajo.", .shortcutUnavailable: "No se pudo registrar este atajo. Elige otro atajo o reinicia Dock Mini.", .automaticPreviewHeight: "Ajustar automáticamente la altura a la imagen", .previewPanelHeight: "Altura del panel de vista previa", .disabled: "Desactivado",
            .settingsTitle: "Ajustes de Dock Mini", .version: "Versión", .position: "Posición", .dockEdge: "Borde del dock", .left: "Izquierda", .right: "Derecha", .bottom: "Abajo", .size: "Tamaño", .dockLength: "Longitud del dock", .thickness: "Grosor", .itemSpacing: "Espaciado", .resizeHelp: "Arrastra los bordes para cambiar el tamaño; los iconos se adaptan.", .behavior: "Comportamiento", .showWindowTitles: "Mostrar títulos de ventanas", .windowPreview: "Vista previa", .livePreview: "Vista en directo", .captureWhenPinned: "Capturar al fijar", .snapshotHelp: "Se captura una imagen al fijar la ventana y solo se conserva en memoria. Puede requerir permiso de grabación de pantalla (macOS 14 o posterior).",
            .previewOffHelp: "Al pasar el cursor sobre un elemento fijado no se muestra ninguna vista previa. Al hacer clic en un elemento se sigue activando su ventana.",
 .automaticallyHide: "Ocultar automáticamente", .revealStrip: "Franja visible", .hideDelay: "Retardo de ocultación", .windowPinning: "Fijación de ventanas", .permissionHelp: "Solicitar abre el flujo del sistema cuando está disponible. Si se denegó el acceso, abre Ajustes.", .inputMonitoring: "Supervisión de entrada", .accessibility: "Accesibilidad", .screenRecording: "Grabación de pantalla", .authorized: "Autorizado", .notAuthorized: "No autorizado", .request: "Solicitar", .openSettings: "Abrir Ajustes", .refreshStatus: "Actualizar estado", .savedWindows: "Ventanas guardadas", .restoreSavedWindows: "Restaurar al iniciar", .savedWindowsHelp: "No se guarda la identidad ni el título. Vuelve a elegir la ventana exacta tras reiniciar.", .clearSavedWindows: "Borrar ventanas guardadas", .copyDiagnostics: "Copiar diagnóstico…", .language: "Idioma", .dockMini: "Dock Mini", .activateWindow: "Activar ventana", .removeFromDock: "Quitar de Dock Mini", .tryAgain: "Reintentar", .appClosed: "App cerrada", .remove: "Quitar", .chooseWindow: "Elegir ventana…", .accessibilitySettings: "Ajustes de accesibilidad…", .addActiveWindow: "Añadir ventana activa", .noPinnedWindows: "No hay ventanas fijadas", .pinnedWindows: "Ventanas fijadas", .showDockPanel: "Mostrar panel", .checkPermissionRetry: "Comprobar permiso y reintentar", .settings: "Ajustes…", .quit: "Salir de Dock Mini", .loadingPreview: "Cargando vista previa…", .previewUnavailable: "Vista previa no disponible", .screenRecordingSettings: "Ajustes de grabación…", .pinningOff: "Fijación desactivada", .readyToPin: "Listo para fijar ventanas", .allowInputMonitoring: "Permite Dock Mini en Supervisión de entrada y vuelve a intentarlo.", .allowAccessibility: "Permite Dock Mini en Accesibilidad y vuelve a intentarlo.", .mouseMonitoringUnavailable: "No se pudo iniciar la supervisión", .mouseMonitoringDisabled: "macOS desactivó la supervisión del ratón", .windowNotPinned: "Ventana no fijada. Arrastra su barra de título.", .windowNoLongerAvailable: "La ventana cambió o se cerró antes de soltarla. Inténtalo de nuevo.", .windowAlreadyPinned: "Esta ventana ya está fijada.", .dropInsideDock: "Suelta la ventana dentro de Dock Mini para fijarla.", .previewUnavailableStatus: "Vista previa no disponible. Comprueba Grabación de pantalla o prueba otra ventana.", .permissionAuthorized: "Autorizado", .permissionNotAuthorized: "No autorizado", .capturingPreview: "Capturando vista previa…", .snapshotRequiresMacOS14: "Las vistas fijas requieren macOS 14 o posterior."
        ],
        .japanese: [
            .pinShortcut: "現在のウィンドウを固定するショートカット", .recordShortcut: "ショートカットを記録", .pressShortcut: "ショートカットを押してください…", .shortcutConflict: "このショートカットは別のアプリで使用されています。", .shortcutUnavailable: "このショートカットを登録できませんでした。別のショートカットを選ぶか、Dock Mini を再起動してください。", .automaticPreviewHeight: "画像比率に合わせて高さを自動調整", .previewPanelHeight: "プレビューパネルの高さ", .disabled: "オフ",
            .settingsTitle: "Dock Mini 設定", .version: "バージョン", .position: "位置", .dockEdge: "ドックの端", .left: "左", .right: "右", .bottom: "下", .size: "サイズ", .dockLength: "ドックの長さ", .thickness: "厚さ", .itemSpacing: "項目の間隔", .resizeHelp: "パネルの端をドラッグしてサイズを変更します。アイコンは厚さに合わせて拡大縮小します。", .behavior: "動作", .showWindowTitles: "ウィンドウタイトルを表示", .windowPreview: "ウィンドウプレビュー", .livePreview: "ライブプレビュー", .captureWhenPinned: "固定時にキャプチャ", .snapshotHelp: "固定時に画像を取得し、メモリ内だけに保持します。画面収録の許可が必要な場合があります（macOS 14 以降）。",
            .previewOffHelp: "固定項目にカーソルを合わせてもプレビューは表示されません。固定項目をクリックするとウィンドウは引き続き前面に出ます。",
 .automaticallyHide: "自動的に隠す", .revealStrip: "表示部分", .hideDelay: "非表示までの時間", .windowPinning: "ウィンドウの固定", .permissionHelp: "申請するとシステムの許可画面を開きます。拒否済みの場合は「設定を開く」を使用してください。", .inputMonitoring: "入力監視", .accessibility: "アクセシビリティ", .screenRecording: "画面収録", .authorized: "許可済み", .notAuthorized: "未許可", .request: "申請", .openSettings: "設定を開く", .refreshStatus: "状態を更新", .savedWindows: "保存したウィンドウ", .restoreSavedWindows: "起動時に復元", .savedWindowsHelp: "ウィンドウの識別情報やタイトルは保存されません。再起動後に対象ウィンドウを選び直してください。", .clearSavedWindows: "保存したウィンドウを消去", .copyDiagnostics: "診断情報をコピー…", .language: "言語", .dockMini: "Dock Mini", .activateWindow: "ウィンドウをアクティブ化", .removeFromDock: "Dock Mini から削除", .tryAgain: "再試行", .appClosed: "アプリ終了", .remove: "削除", .chooseWindow: "ウィンドウを選択…", .accessibilitySettings: "アクセシビリティ設定…", .addActiveWindow: "アクティブなウィンドウを追加", .noPinnedWindows: "固定されたウィンドウはありません", .pinnedWindows: "固定したウィンドウ", .showDockPanel: "ドックパネルを表示", .checkPermissionRetry: "許可を確認して再試行", .settings: "設定…", .quit: "Dock Mini を終了", .loadingPreview: "プレビューを読み込み中…", .previewUnavailable: "プレビューを利用できません", .screenRecordingSettings: "画面収録の設定…", .pinningOff: "ウィンドウ固定はオフです", .readyToPin: "ウィンドウを固定できます", .allowInputMonitoring: "入力監視の設定で Dock Mini を許可してから再試行してください。", .allowAccessibility: "アクセシビリティ設定で Dock Mini を許可してから再試行してください。", .mouseMonitoringUnavailable: "マウス監視を開始できませんでした", .mouseMonitoringDisabled: "macOS によりマウス監視が無効になりました", .windowNotPinned: "ウィンドウを固定できませんでした。タイトルバーをドラッグしてください。", .windowNoLongerAvailable: "ドロップ前にウィンドウが変更または終了しました。再試行してください。", .windowAlreadyPinned: "このウィンドウはすでに固定されています。", .dropInsideDock: "Dock Mini 内にドロップしてウィンドウを固定してください。", .previewUnavailableStatus: "プレビューを利用できません。画面収録の設定を確認するか、別のウィンドウをお試しください。", .permissionAuthorized: "許可済み", .permissionNotAuthorized: "未許可", .capturingPreview: "プレビューをキャプチャ中…", .snapshotRequiresMacOS14: "静止画プレビューには macOS 14 以降が必要です。"
        ],
        .traditionalChinese: [
            .settingsTitle: "Dock Mini 設定", .version: "版本", .position: "位置", .dockEdge: "面板邊緣", .left: "左側", .right: "右側", .bottom: "底部",
            .previewPanelSize: "預覽面板寬度", .size: "尺寸", .dockLength: "面板長度", .thickness: "面板厚度", .itemSpacing: "項目間距", .resizeHelp: "拖曳面板邊緣調整大小；圖示會隨面板厚度縮放。",
            .behavior: "行為", .showWindowTitles: "顯示視窗標題", .windowPreview: "視窗預覽", .livePreview: "即時預覽", .captureWhenPinned: "固定時擷取",
            .snapshotHelp: "固定視窗時擷取靜態影像，僅保留在記憶體中。可能需要螢幕錄影權限。此模式需要 macOS 14 或以上版本。",
            .previewOffHelp: "懸停固定項時不顯示預覽，點擊固定項仍會啟動對應視窗。",

            .automaticallyHide: "自動隱藏", .revealStrip: "露出區域", .hideDelay: "隱藏延遲", .windowPinning: "固定視窗",
            .permissionHelp: "若輸入監控列表中沒有 Dock Mini，請開啟設定並加入已封裝的 Dock Mini.app。請勿授權 SwiftPM 執行檔。", .inputMonitoring: "輸入監控", .accessibility: "輔助使用", .screenRecording: "螢幕錄影",
            .authorized: "已授權", .notAuthorized: "未授權", .request: "申請", .openSettings: "開啟設定", .refreshStatus: "重新整理狀態", .savedWindows: "已儲存的視窗", .restoreSavedWindows: "啟動時還原已儲存視窗", .savedWindowsHelp: "不會儲存視窗識別資訊與標題。重新啟動後請重新選取視窗。", .clearSavedWindows: "清除已儲存視窗", .copyDiagnostics: "複製診斷資訊…", .language: "語言", .dockMini: "Dock Mini",
            .activateWindow: "啟用視窗", .removeFromDock: "從 Dock Mini 移除", .tryAgain: "重試", .appClosed: "應用程式已關閉", .remove: "移除", .chooseWindow: "選擇視窗…", .accessibilitySettings: "輔助使用設定…", .addActiveWindow: "加入目前視窗", .noPinnedWindows: "沒有已固定的視窗", .pinnedWindows: "已固定視窗", .showDockPanel: "顯示 Dock 面板", .checkPermissionRetry: "檢查權限並重試", .settings: "設定…", .quit: "結束 Dock Mini", .loadingPreview: "正在載入預覽…", .previewUnavailable: "預覽無法使用", .screenRecordingSettings: "螢幕錄影設定…",
            .pinningOff: "視窗固定已關閉", .readyToPin: "可以固定視窗", .allowInputMonitoring: "請在輸入監控設定中允許 Dock Mini，然後重試。", .allowAccessibility: "請在輔助使用設定中允許 Dock Mini，然後重試。", .mouseMonitoringUnavailable: "無法啟動滑鼠監控", .mouseMonitoringDisabled: "macOS 已停用滑鼠監控", .windowNotPinned: "無法固定視窗。請拖曳視窗標題列。", .windowNoLongerAvailable: "視窗在放開前已變更或關閉，請重試。", .windowAlreadyPinned: "此視窗已固定。", .dropInsideDock: "請將視窗拖入 Dock Mini 面板以固定。", .previewUnavailableStatus: "預覽無法使用。請檢查螢幕錄影設定或嘗試其他視窗。", .permissionAuthorized: "已授權", .permissionNotAuthorized: "未授權", .capturingPreview: "正在擷取預覽…", .snapshotRequiresMacOS14: "靜態預覽需要 macOS 14 或以上版本。",
            .activeWindowAccessibilityRequired: "加入目前視窗需要輔助使用權限。", .noActiveAppWindow: "沒有可固定的目前應用程式視窗。", .alreadyPinned: "此視窗已固定。", .activeWindowChanged: "目前視窗已變更，請重試。", .clearSavedWindowsTitle: "清除所有已儲存視窗？", .clearSavedWindowsMessage: "這會從此 Mac 移除 Dock Mini 項目與已儲存視窗。", .clearAll: "全部清除", .cancel: "取消", .noCurrentWindows: "找不到此應用程式的視窗，請開啟視窗後重試。", .alreadyPinnedOrUnavailable: "此視窗已固定或無法使用，請選擇其他視窗。", .listWindowsFailed: "無法列出應用程式視窗，請開啟視窗後重試。", .copyDiagnosticsTitle: "複製 Dock Mini 診斷資訊？", .copyDiagnosticsMessage: "報告包含 macOS 與應用程式版本及狀態數量，不包含視窗標題、應用程式識別碼或畫面內容。", .copyDiagnosticsConfirm: "複製診斷資訊", .unavailableWindow: "此視窗仍無法使用。請移除或重新固定。", .activationAccessibilityRequired: "啟用視窗需要輔助使用權限。", .restorePositionFailed: "視窗已固定，但 macOS 無法還原原始位置。", .chooseWindowTitle: "選擇要還原的視窗", .chooseWindowMessage: "請為此項目選取正確的目前視窗。Dock Mini 不會自動依標題配對。", .untitled: "未命名", .windowNumber: "視窗 %d", .restoreSelectedWindow: "還原所選視窗", .permissionPromptHelp: "Core Graphics 僅能回報目前處理程序是否已授權；macOS 沒有公開 API 可查詢列表。若未出現，請在設定中加入已封裝的 Dock Mini.app。", .permissionClientPath: "目前應用程式路徑", .processAuthorized: "目前處理程序已授權",
            .windowNotActivatable: "應用程式目前只提供前景視窗，無法直接啟動該視窗。已將應用程式切換到前景，請在其中切換到該視窗。",
            .windowNotVisible: "該視窗目前未顯示，無法預覽。應用程式切換到該視窗後即可再次預覽。", .windowNotVisibleStill: "該視窗目前未顯示，這裡顯示的是它最後的內容。",
            .pinShortcut: "固定目前視窗快捷鍵", .recordShortcut: "錄製快捷鍵", .pressShortcut: "按下快捷鍵…", .shortcutConflict: "此快捷鍵已被其他應用程式使用。", .shortcutUnavailable: "無法註冊此快捷鍵。請更換快捷鍵或重新啟動 Dock Mini。", .automaticPreviewHeight: "依預覽比例自動調整高度", .previewPanelHeight: "預覽面板高度", .disabled: "關閉"
        ],
        .korean: [
            .settingsTitle: "Dock Mini 설정", .version: "버전", .position: "위치", .dockEdge: "패널 가장자리", .left: "왼쪽", .right: "오른쪽", .bottom: "아래쪽",
            .previewPanelSize: "미리보기 패널 너비", .size: "크기", .dockLength: "패널 길이", .thickness: "두께", .itemSpacing: "항목 간격", .resizeHelp: "패널 가장자리를 드래그해 크기를 조절합니다. 아이콘은 두께에 맞춰 조정됩니다.",
            .behavior: "동작", .showWindowTitles: "윈도우 제목 표시", .windowPreview: "윈도우 미리보기", .livePreview: "실시간 미리보기", .captureWhenPinned: "고정할 때 캡처", .snapshotHelp: "윈도우를 고정할 때 정지 이미지를 캡처해 메모리에만 보관합니다. 화면 기록 권한이 필요할 수 있으며 macOS 14 이상이 필요합니다.",
            .previewOffHelp: "고정된 항목 위에 마우스를 올려도 미리보기가 표시되지 않습니다. 고정된 항목을 클릭하면 창이 계속 활성화됩니다.",

            .automaticallyHide: "자동으로 숨기기", .revealStrip: "표시 영역", .hideDelay: "숨김 지연", .windowPinning: "윈도우 고정", .permissionHelp: "입력 모니터링 목록에 Dock Mini가 없으면 설정에서 패키지 앱을 추가하세요. SwiftPM 실행 파일은 승인하지 마세요.", .inputMonitoring: "입력 모니터링", .accessibility: "손쉬운 사용", .screenRecording: "화면 기록",
            .authorized: "허용됨", .notAuthorized: "허용되지 않음", .request: "요청", .openSettings: "설정 열기", .refreshStatus: "상태 새로고침", .savedWindows: "저장된 윈도우", .restoreSavedWindows: "시작 시 저장된 윈도우 복원", .savedWindowsHelp: "윈도우 식별 정보와 제목은 저장되지 않습니다. 다시 시작한 뒤 윈도우를 다시 선택하세요.", .clearSavedWindows: "저장된 윈도우 지우기", .copyDiagnostics: "진단 정보 복사…", .language: "언어", .dockMini: "Dock Mini",
            .activateWindow: "윈도우 활성화", .removeFromDock: "Dock Mini에서 제거", .tryAgain: "다시 시도", .appClosed: "앱 종료됨", .remove: "제거", .chooseWindow: "윈도우 선택…", .accessibilitySettings: "손쉬운 사용 설정…", .addActiveWindow: "현재 윈도우 추가", .noPinnedWindows: "고정된 윈도우 없음", .pinnedWindows: "고정된 윈도우", .showDockPanel: "Dock 패널 표시", .checkPermissionRetry: "권한 확인 및 재시도", .settings: "설정…", .quit: "Dock Mini 종료", .loadingPreview: "미리보기 로드 중…", .previewUnavailable: "미리보기를 사용할 수 없음", .screenRecordingSettings: "화면 기록 설정…",
            .pinningOff: "윈도우 고정 꺼짐", .readyToPin: "윈도우를 고정할 수 있음", .allowInputMonitoring: "입력 모니터링 설정에서 Dock Mini를 허용한 후 다시 시도하세요.", .allowAccessibility: "손쉬운 사용 설정에서 Dock Mini를 허용한 후 다시 시도하세요.", .mouseMonitoringUnavailable: "마우스 모니터링을 시작할 수 없음", .mouseMonitoringDisabled: "macOS에서 마우스 모니터링을 비활성화함", .windowNotPinned: "윈도우를 고정하지 못했습니다. 제목 표시줄을 드래그하세요.", .windowNoLongerAvailable: "놓기 전에 윈도우가 변경되거나 닫혔습니다. 다시 시도하세요.", .windowAlreadyPinned: "이미 고정된 윈도우입니다.", .dropInsideDock: "윈도우를 Dock Mini 패널 안에 놓아 고정하세요.", .previewUnavailableStatus: "미리보기를 사용할 수 없습니다. 화면 기록 설정을 확인하거나 다른 윈도우를 시도하세요.", .permissionAuthorized: "허용됨", .permissionNotAuthorized: "허용되지 않음", .capturingPreview: "미리보기 캡처 중…", .snapshotRequiresMacOS14: "정지 미리보기에는 macOS 14 이상이 필요합니다.",
            .activeWindowAccessibilityRequired: "현재 윈도우를 추가하려면 손쉬운 사용 권한이 필요합니다.", .noActiveAppWindow: "고정할 현재 앱 윈도우가 없습니다.", .alreadyPinned: "이미 고정된 윈도우입니다.", .activeWindowChanged: "현재 윈도우가 변경되었습니다. 다시 시도하세요.", .clearSavedWindowsTitle: "저장된 윈도우를 모두 지울까요?", .clearSavedWindowsMessage: "이 Mac에서 Dock Mini 항목과 저장된 윈도우가 모두 제거됩니다.", .clearAll: "모두 지우기", .cancel: "취소", .noCurrentWindows: "현재 앱 윈도우를 찾을 수 없습니다. 앱을 열고 다시 시도하세요.", .alreadyPinnedOrUnavailable: "이미 고정되었거나 사용할 수 없는 윈도우입니다. 다른 윈도우를 선택하세요.", .listWindowsFailed: "앱 윈도우를 나열할 수 없습니다. 윈도우를 열고 다시 시도하세요.", .copyDiagnosticsTitle: "Dock Mini 진단 정보 복사", .copyDiagnosticsMessage: "보고서에는 macOS와 앱 버전 및 상태 수가 포함되며 윈도우 제목, 앱 식별자, 화면 내용은 포함되지 않습니다.", .copyDiagnosticsConfirm: "진단 정보 복사", .unavailableWindow: "윈도우를 사용할 수 없습니다. 제거하거나 다시 고정하세요.", .activationAccessibilityRequired: "윈도우를 활성화하려면 손쉬운 사용 권한이 필요합니다.", .restorePositionFailed: "윈도우를 고정했지만 macOS에서 원래 위치를 복원하지 못했습니다.", .chooseWindowTitle: "복원할 윈도우 선택", .chooseWindowMessage: "이 항목에 해당하는 현재 윈도우를 선택하세요. Dock Mini는 제목만으로 자동 연결하지 않습니다.", .untitled: "제목 없음", .windowNumber: "윈도우 %d", .restoreSelectedWindow: "선택한 윈도우 복원", .permissionPromptHelp: "Core Graphics는 현재 프로세스의 권한만 알려주며 macOS에는 목록을 확인하는 공개 API가 없습니다. 목록에 없다면 패키지된 Dock Mini.app을 추가하세요.", .permissionClientPath: "현재 앱 경로", .processAuthorized: "현재 프로세스 허용됨",
            .windowNotActivatable: "앱이 현재 전면 창만 제공하므로 이 창을 직접 활성화할 수 없습니다. 앱을 앞으로 가져왔으니 그 안에서 창을 전환하세요.",
            .windowNotVisible: "이 창은 지금 화면에 표시되지 않아 미리보기를 표시할 수 없습니다. 앱이 창을 앞으로 가져오면 다시 표시됩니다.", .windowNotVisibleStill: "이 창은 지금 화면에 표시되지 않습니다. 마지막 내용을 표시합니다.",
            .pinShortcut: "현재 윈도우 고정 단축키", .recordShortcut: "단축키 녹음", .pressShortcut: "단축키를 누르세요…", .shortcutConflict: "이 단축키는 다른 앱에서 사용 중입니다.", .shortcutUnavailable: "이 단축키를 등록할 수 없습니다. 다른 단축키를 선택하거나 Dock Mini를 다시 시작하세요.", .automaticPreviewHeight: "미리보기 비율에 맞춰 높이 자동 조정", .previewPanelHeight: "미리보기 패널 높이", .disabled: "끔"
        ]
    ]

    private static let supplementalTranslations: [DockLanguage: [Key: String]] = [
        .englishUS: [
            .generalSection: "General", .dockLayoutSection: "Dock Layout", .previewSection: "Preview",
            .autoHideSection: "Auto-Hide", .permissionsSection: "Permissions",
            .windowPinnedToast: "Pinned %@ — %@",
            .launchAtLogin: "Open at Login",
            .launchAtLoginApproval: "Allow Dock Mini in System Settings > General > Login Items to finish enabling this.",
            .launchAtLoginFailed: "Couldn’t change the login setting. Move Dock Mini to Applications and try again.",
            .restartForPermissions: "Some permissions take effect after Dock Mini restarts.",
            .restartDockMini: "Restart Dock Mini",
            .settingsOpenFailed: "System Settings couldn’t be opened. Open System Settings > Privacy & Security > %@ manually. If it still won’t open, a configuration profile or device management policy may restrict it.",
            .promptNotShownHint: "No prompt appeared? macOS may not show it again after an earlier choice. Use Open Settings to allow Dock Mini in %@.",
            .permissionPromptHelp: "Core Graphics can report access for this running process, but macOS provides no API to check whether Dock Mini appears in the Input Monitoring list. If it is missing, use Open Settings, click +, add the Dock Mini.app at the path below, enable it, then quit and reopen Dock Mini. Do not add the SwiftPM executable. The Request button alone may not add the app to the list.",
            .permissionClientPath: "Current app path",
            .processAuthorized: "Process authorized",
            .pinShortcut: "Pin current window shortcut",
            .recordShortcut: "Record Shortcut", .pressShortcut: "Press a shortcut…", .shortcutConflict: "This shortcut is already in use by another app.", .shortcutUnavailable: "This shortcut could not be registered. Choose another shortcut or restart Dock Mini.",
            .automaticPreviewHeight: "Automatically fit preview height to image ratio",
            .previewPanelHeight: "Preview panel height",
            .disabled: "Off",
            .activeWindowAccessibilityRequired: "Accessibility access is required to add the active window.",
            .noActiveAppWindow: "No active app window is available to pin.",
            .alreadyPinned: "This window is already pinned.",
            .activeWindowChanged: "The active window changed. Try again.",
            .windowNotActivatable: "The app exposes only its current window, so this one cannot be raised directly. The app was brought to the front — switch to the window there.",
            .windowNotVisible: "The window is not on screen right now, so it cannot be shown. It appears again when the app brings it forward.", .windowNotVisibleStill: "This window is not on screen right now, so this is its last content.",
            .clearSavedWindowsTitle: "Clear All Saved Windows?",
            .clearSavedWindowsMessage: "This removes all current Dock Mini items and saved window entries from this Mac.",
            .clearAll: "Clear All", .cancel: "Cancel",
            .noCurrentWindows: "No current windows were found for this app. Open the app and try again.",
            .alreadyPinnedOrUnavailable: "That window is already pinned or no longer available. Choose another window.",
            .listWindowsFailed: "Couldn't list current app windows. Open the app's windows and try again.",
            .copyDiagnosticsTitle: "Copy Dock Mini Diagnostics?",
            .copyDiagnosticsMessage: "The report contains macOS and app versions and counts of pinned-window states. It does not include window titles, app identifiers, screenshots, or captured content.",
            .copyDiagnosticsConfirm: "Copy Diagnostics",
            .unavailableWindow: "This window is still unavailable. Remove it or try pinning it again.",
            .activationAccessibilityRequired: "Accessibility access is required to activate windows.",
            .restorePositionFailed: "Pinned the window, but macOS couldn't restore its original position.",
            .chooseWindowTitle: "Choose the Window to Restore",
            .chooseWindowMessage: "Select the exact current window for this saved Dock Mini item. Dock Mini will not match by title automatically.",
            .untitled: "Untitled", .windowNumber: "Window %d", .restoreSelectedWindow: "Restore Selected Window"
        ],
        .simplifiedChinese: [
            .generalSection: "通用", .dockLayoutSection: "Dock 布局", .previewSection: "预览",
            .autoHideSection: "自动隐藏", .permissionsSection: "权限",
            .windowPinnedToast: "已固定 %@ — %@",
            .launchAtLogin: "开机时启动",
            .launchAtLoginApproval: "请在“系统设置 > 通用 > 登录项”中允许 Dock Mini，才能完成设置。",
            .launchAtLoginFailed: "无法更改开机启动设置。请将 Dock Mini 移到“应用程序”文件夹后重试。",
            .restartForPermissions: "部分权限需要重新启动 Dock Mini 后才会生效。",
            .restartDockMini: "重新启动 Dock Mini",
            .settingsOpenFailed: "无法打开系统设置。请手动前往“系统设置 > 隐私与安全性 > %@”。若仍无法打开，可能受描述文件或设备管理策略限制。",
            .promptNotShownHint: "没有出现授权提示？macOS 可能不会再次弹出提示。请点击“打开设置”，在“%@”中手动允许 Dock Mini。",
            .permissionPromptHelp: "Core Graphics 只能报告当前进程是否有权限；macOS 没有公开 API 可查询 Dock Mini 是否出现在输入监控列表中。如果列表里没有，请点“打开设置”，点击“+”添加下方路径对应的 Dock Mini.app 并启用，然后完全退出并重新打开 Dock Mini。不要添加 SwiftPM 可执行文件。“申请”按钮本身不一定会将应用加入列表。",
            .permissionClientPath: "当前应用路径",
            .processAuthorized: "当前进程已授权",
            .pinShortcut: "固定当前窗口快捷键",
            .recordShortcut: "录制快捷键", .pressShortcut: "按下快捷键…", .shortcutConflict: "此快捷键已被其他应用占用。", .shortcutUnavailable: "无法注册此快捷键。请更换快捷键或重新启动 Dock Mini。",
            .automaticPreviewHeight: "根据预览比例自动调整高度",
            .previewPanelHeight: "预览面板高度",
            .disabled: "关闭",
            .activeWindowAccessibilityRequired: "添加当前窗口需要辅助功能权限。",
            .noActiveAppWindow: "没有可固定的当前应用窗口。",
            .alreadyPinned: "此窗口已固定。",
            .activeWindowChanged: "当前窗口已变化，请重试。",
            .windowNotActivatable: "应用当前只提供前台窗口，无法直接激活该窗口。已将应用切换到前台，请在其中切换到该窗口。",
            .windowNotVisible: "该窗口当前未显示，无法预览。应用切换到该窗口后即可再次预览。", .windowNotVisibleStill: "该窗口当前未显示，这里显示的是它最后的内容。",
            .clearSavedWindowsTitle: "清除所有已保存窗口？",
            .clearSavedWindowsMessage: "这会从此 Mac 移除 Dock Mini 中的所有项目和已保存窗口。",
            .clearAll: "全部清除", .cancel: "取消",
            .noCurrentWindows: "未找到此应用的当前窗口。请打开应用后重试。",
            .alreadyPinnedOrUnavailable: "该窗口已固定或不再可用，请选择其他窗口。",
            .listWindowsFailed: "无法列出当前应用窗口。请打开应用窗口后重试。",
            .copyDiagnosticsTitle: "复制 Dock Mini 诊断信息？",
            .copyDiagnosticsMessage: "报告包含 macOS 和应用版本以及固定窗口状态数量，不包含窗口标题、应用标识、屏幕截图或捕获内容。",
            .copyDiagnosticsConfirm: "复制诊断信息",
            .unavailableWindow: "此窗口仍不可用。请移除它或重新固定。",
            .activationAccessibilityRequired: "激活窗口需要辅助功能权限。",
            .restorePositionFailed: "窗口已固定，但 macOS 无法恢复其原始位置。",
            .chooseWindowTitle: "选择要恢复的窗口",
            .chooseWindowMessage: "为此 Dock Mini 已保存项目选择准确的当前窗口。Dock Mini 不会自动按标题匹配。",
            .untitled: "未命名", .windowNumber: "窗口 %d", .restoreSelectedWindow: "恢复所选窗口"
        ],
        .french: [
            .generalSection: "Général", .dockLayoutSection: "Mise en page du Dock", .previewSection: "Aperçu",
            .autoHideSection: "Masquage automatique", .permissionsSection: "Autorisations",
            .windowPinnedToast: "Épinglé : %@ — %@",
            .launchAtLogin: "Ouvrir au lancement",
            .launchAtLoginApproval: "Autorisez Dock Mini dans Réglages Système > Général > Ouverture à la session pour terminer.",
            .launchAtLoginFailed: "Impossible de modifier ce réglage. Déplacez Dock Mini dans Applications, puis réessayez.",
            .restartForPermissions: "Certaines autorisations ne prennent effet qu’après un redémarrage de Dock Mini.",
            .restartDockMini: "Redémarrer Dock Mini",
            .settingsOpenFailed: "Impossible d’ouvrir Réglages Système. Ouvrez-le manuellement : Réglages Système > Confidentialité et sécurité > %@. Si cela persiste, un profil de configuration ou une stratégie de gestion peut le restreindre.",
            .promptNotShownHint: "Aucune demande affichée ? macOS peut ne pas la réafficher après un choix précédent. Utilisez Ouvrir les réglages pour autoriser Dock Mini dans « %@ ».",
            .permissionPromptHelp: "Core Graphics indique uniquement si le processus actuel a accès ; macOS ne fournit pas d’API publique pour vérifier la présence de Dock Mini dans la liste. S’il manque, ouvrez les réglages, cliquez sur +, ajoutez l’app Dock Mini.app du chemin ci-dessous, activez-la, puis quittez et relancez Dock Mini. Le bouton Demander ne l’ajoute pas forcément à la liste.",
            .permissionClientPath: "Chemin de l’app actuelle",
            .processAuthorized: "Processus autorisé",
            .pinShortcut: "Raccourci pour épingler la fenêtre actuelle", .recordShortcut: "Enregistrer le raccourci", .pressShortcut: "Appuyez sur un raccourci…", .shortcutConflict: "Ce raccourci est déjà utilisé par une autre app.", .shortcutUnavailable: "Ce raccourci n’a pas pu être enregistré. Choisissez un autre raccourci ou redémarrez Dock Mini.",
            .automaticPreviewHeight: "Adapter automatiquement la hauteur à l’image",
            .previewPanelHeight: "Hauteur du panneau d’aperçu",
            .disabled: "Désactivé",
            .previewPanelSize: "Largeur du panneau d’aperçu",
            .activeWindowAccessibilityRequired: "L’accès à l’accessibilité est requis pour ajouter la fenêtre active.",
            .noActiveAppWindow: "Aucune fenêtre active de l’app à épingler.",
            .alreadyPinned: "Cette fenêtre est déjà épinglée.",
            .activeWindowChanged: "La fenêtre active a changé. Réessayez.",
            .windowNotActivatable: "L’application ne propose que sa fenêtre au premier plan, cette fenêtre ne peut donc pas être activée directement. L’application a été ramenée au premier plan — basculez vers la fenêtre dans celle-ci.",
            .windowNotVisible: "La fenêtre n’est pas affichée à l’écran, elle ne peut pas être montrée. Elle réapparaît quand l’application l’affiche.", .windowNotVisibleStill: "Cette fenêtre n’est pas affichée à l’écran ; voici son dernier contenu.",
            .clearSavedWindowsTitle: "Effacer toutes les fenêtres enregistrées ?",
            .clearSavedWindowsMessage: "Tous les éléments Dock Mini et les fenêtres enregistrées seront supprimés de ce Mac.",
            .clearAll: "Tout effacer", .cancel: "Annuler",
            .noCurrentWindows: "Aucune fenêtre actuelle trouvée pour cette app. Ouvrez-la et réessayez.",
            .alreadyPinnedOrUnavailable: "Cette fenêtre est déjà épinglée ou indisponible. Choisissez-en une autre.",
            .listWindowsFailed: "Impossible de lister les fenêtres de l’app. Ouvrez-les et réessayez.",
            .copyDiagnosticsTitle: "Copier les diagnostics Dock Mini ?",
            .copyDiagnosticsMessage: "Le rapport contient les versions de macOS et de l’app ainsi que des nombres d’états. Il exclut les titres, identifiants d’app, captures et contenus.",
            .copyDiagnosticsConfirm: "Copier les diagnostics",
            .unavailableWindow: "Cette fenêtre est toujours indisponible. Supprimez-la ou épinglez-la à nouveau.",
            .activationAccessibilityRequired: "L’accès à l’accessibilité est requis pour activer les fenêtres.",
            .restorePositionFailed: "Fenêtre épinglée, mais macOS n’a pas pu restaurer sa position d’origine.",
            .chooseWindowTitle: "Choisir la fenêtre à restaurer",
            .chooseWindowMessage: "Sélectionnez la fenêtre actuelle exacte pour cet élément enregistré. Dock Mini ne la choisira pas par titre.",
            .untitled: "Sans titre", .windowNumber: "Fenêtre %d", .restoreSelectedWindow: "Restaurer la fenêtre choisie"
        ],
        .german: [
            .generalSection: "Allgemein", .dockLayoutSection: "Dock-Layout", .previewSection: "Vorschau",
            .autoHideSection: "Automatisch ausblenden", .permissionsSection: "Berechtigungen",
            .windowPinnedToast: "Angeheftet: %@ — %@",
            .launchAtLogin: "Beim Anmelden öffnen",
            .launchAtLoginApproval: "Erlaube Dock Mini unter Systemeinstellungen > Allgemein > Anmeldeobjekte, um dies abzuschließen.",
            .launchAtLoginFailed: "Die Anmeldeeinstellung konnte nicht geändert werden. Verschiebe Dock Mini in den Ordner „Programme“ und versuche es erneut.",
            .restartForPermissions: "Einige Berechtigungen werden erst nach einem Neustart von Dock Mini wirksam.",
            .restartDockMini: "Dock Mini neu starten",
            .settingsOpenFailed: "Systemeinstellungen konnten nicht geöffnet werden. Öffne sie manuell unter Systemeinstellungen > Datenschutz & Sicherheit > %@. Falls das weiterhin nicht klappt, kann ein Konfigurationsprofil oder eine Geräteverwaltung dies einschränken.",
            .promptNotShownHint: "Keine Anfrage sichtbar? macOS zeigt sie nach einer früheren Entscheidung möglicherweise nicht erneut. Öffne die Einstellungen und erlaube Dock Mini unter „%@“.",
            .permissionPromptHelp: "„Autorisiert“ bedeutet, dass Core Graphics dem aktuellen Prozess Zugriff meldet; macOS bietet keine öffentliche API, um den Listeneintrag zu prüfen. Falls Dock Mini fehlt, öffne die Einstellungen, klicke auf +, füge die unten angezeigte Dock Mini.app hinzu, aktiviere sie und starte Dock Mini neu. Autorisiere nicht die SwiftPM-Datei.",
            .permissionClientPath: "Pfad der aktuellen App",
            .processAuthorized: "Prozess autorisiert",
            .pinShortcut: "Kurzbefehl zum Anheften des aktuellen Fensters", .recordShortcut: "Kurzbefehl aufnehmen", .pressShortcut: "Kurzbefehl drücken…", .shortcutConflict: "Dieser Kurzbefehl wird bereits von einer anderen App verwendet.", .shortcutUnavailable: "Dieser Kurzbefehl konnte nicht registriert werden. Wähle einen anderen Kurzbefehl oder starte Dock Mini neu.",
            .automaticPreviewHeight: "Vorschauhöhe automatisch an das Bild anpassen",
            .previewPanelHeight: "Höhe des Vorschaufensters",
            .disabled: "Aus",
            .previewPanelSize: "Breite des Vorschaufensters",
            .activeWindowAccessibilityRequired: "Zum Hinzufügen des aktiven Fensters ist Bedienungshilfen-Zugriff erforderlich.",
            .noActiveAppWindow: "Kein aktives App-Fenster zum Anheften verfügbar.",
            .alreadyPinned: "Dieses Fenster ist bereits angeheftet.",
            .activeWindowChanged: "Das aktive Fenster wurde geändert. Bitte erneut versuchen.",
            .windowNotActivatable: "Die App bietet nur ihr aktuelles Vordergrundfenster an, dieses Fenster kann daher nicht direkt aktiviert werden. Die App wurde in den Vordergrund geholt — wechsle dort zum Fenster.",
            .windowNotVisible: "Das Fenster ist gerade nicht auf dem Bildschirm und kann nicht angezeigt werden. Es erscheint wieder, wenn die App es in den Vordergrund holt.", .windowNotVisibleStill: "Dieses Fenster ist gerade nicht auf dem Bildschirm; dies ist sein letzter Inhalt.",
            .clearSavedWindowsTitle: "Alle gespeicherten Fenster löschen?",
            .clearSavedWindowsMessage: "Dadurch werden alle Dock-Mini-Elemente und gespeicherten Fenster von diesem Mac entfernt.",
            .clearAll: "Alle löschen", .cancel: "Abbrechen",
            .noCurrentWindows: "Für diese App wurden keine aktuellen Fenster gefunden. Öffne die App und versuche es erneut.",
            .alreadyPinnedOrUnavailable: "Das Fenster ist bereits angeheftet oder nicht verfügbar. Wähle ein anderes.",
            .listWindowsFailed: "Die App-Fenster konnten nicht aufgelistet werden. Öffne die Fenster und versuche es erneut.",
            .copyDiagnosticsTitle: "Dock-Mini-Diagnose kopieren?",
            .copyDiagnosticsMessage: "Der Bericht enthält macOS- und App-Versionen sowie Statusanzahlen. Fenstertitel, App-Kennungen und Bildinhalte sind ausgeschlossen.",
            .copyDiagnosticsConfirm: "Diagnose kopieren",
            .unavailableWindow: "Dieses Fenster ist weiterhin nicht verfügbar. Entferne es oder hefte es erneut an.",
            .activationAccessibilityRequired: "Zum Aktivieren von Fenstern ist Bedienungshilfen-Zugriff erforderlich.",
            .restorePositionFailed: "Fenster angeheftet, aber macOS konnte die ursprüngliche Position nicht wiederherstellen.",
            .chooseWindowTitle: "Fenster zum Wiederherstellen auswählen",
            .chooseWindowMessage: "Wähle das genaue aktuelle Fenster für diesen Eintrag. Dock Mini gleicht nicht automatisch nach Titel ab.",
            .untitled: "Ohne Titel", .windowNumber: "Fenster %d", .restoreSelectedWindow: "Ausgewähltes Fenster wiederherstellen"
        ],
        .spanish: [
            .generalSection: "General", .dockLayoutSection: "Diseño del Dock", .previewSection: "Vista previa",
            .autoHideSection: "Ocultación automática", .permissionsSection: "Permisos",
            .windowPinnedToast: "Fijada: %@ — %@",
            .launchAtLogin: "Abrir al iniciar sesión",
            .launchAtLoginApproval: "Permite Dock Mini en Ajustes del Sistema > General > Elementos de inicio de sesión para completarlo.",
            .launchAtLoginFailed: "No se pudo cambiar la opción de inicio de sesión. Mueve Dock Mini a Aplicaciones e inténtalo de nuevo.",
            .restartForPermissions: "Algunos permisos se aplican después de reiniciar Dock Mini.",
            .restartDockMini: "Reiniciar Dock Mini",
            .settingsOpenFailed: "No se pudo abrir Ajustes del Sistema. Ábrelo manualmente: Ajustes del Sistema > Privacidad y seguridad > %@. Si sigue sin abrirse, puede deberse a un perfil de configuración o a una política de administración del dispositivo.",
            .promptNotShownHint: "¿No aparece la solicitud? macOS puede no volver a mostrarla tras una decisión anterior. Abre Ajustes y permite Dock Mini en «%@».",
            .permissionPromptHelp: "“Autorizado” significa que Core Graphics informa acceso para este proceso; macOS no ofrece una API pública para comprobar si aparece en la lista. Si Dock Mini no aparece, abre Ajustes, pulsa +, añade la Dock Mini.app indicada abajo, actívala y reinicia Dock Mini. No autorices el ejecutable de SwiftPM.",
            .permissionClientPath: "Ruta de la app actual",
            .processAuthorized: "Proceso autorizado",
            .pinShortcut: "Atajo para fijar la ventana actual", .recordShortcut: "Grabar atajo", .pressShortcut: "Pulsa un atajo…", .shortcutConflict: "Otra app ya está usando este atajo.", .shortcutUnavailable: "No se pudo registrar este atajo. Elige otro atajo o reinicia Dock Mini.",
            .automaticPreviewHeight: "Ajustar automáticamente la altura a la imagen",
            .previewPanelHeight: "Altura del panel de vista previa",
            .disabled: "Desactivado",
            .previewPanelSize: "Ancho del panel de vista previa",
            .activeWindowAccessibilityRequired: "Se requiere acceso de Accesibilidad para añadir la ventana activa.",
            .noActiveAppWindow: "No hay ninguna ventana activa de la app para fijar.",
            .alreadyPinned: "Esta ventana ya está fijada.",
            .activeWindowChanged: "La ventana activa ha cambiado. Inténtalo de nuevo.",
            .windowNotActivatable: "La aplicación solo expone su ventana actual, por lo que esta no se puede activar directamente. La aplicación se ha puesto al frente: cambia a la ventana desde allí.",
            .windowNotVisible: "La ventana no está en pantalla ahora, así que no se puede mostrar. Volverá a aparecer cuando la aplicación la muestre.", .windowNotVisibleStill: "Esta ventana no está en pantalla ahora; este es su último contenido.",
            .clearSavedWindowsTitle: "¿Eliminar todas las ventanas guardadas?",
            .clearSavedWindowsMessage: "Se eliminarán de este Mac todos los elementos de Dock Mini y las ventanas guardadas.",
            .clearAll: "Eliminar todo", .cancel: "Cancelar",
            .noCurrentWindows: "No se encontraron ventanas actuales de esta app. Ábrela e inténtalo de nuevo.",
            .alreadyPinnedOrUnavailable: "La ventana ya está fijada o no está disponible. Elige otra.",
            .listWindowsFailed: "No se pudieron enumerar las ventanas de la app. Ábrelas e inténtalo de nuevo.",
            .copyDiagnosticsTitle: "¿Copiar el diagnóstico de Dock Mini?",
            .copyDiagnosticsMessage: "El informe incluye versiones de macOS y de la app y recuentos de estados. No incluye títulos, identificadores, capturas ni contenido.",
            .copyDiagnosticsConfirm: "Copiar diagnóstico",
            .unavailableWindow: "Esta ventana sigue sin estar disponible. Elimínala o fíjala de nuevo.",
            .activationAccessibilityRequired: "Se requiere acceso de Accesibilidad para activar ventanas.",
            .restorePositionFailed: "Ventana fijada, pero macOS no pudo restaurar su posición original.",
            .chooseWindowTitle: "Elegir la ventana que se restaurará",
            .chooseWindowMessage: "Selecciona la ventana actual exacta para este elemento guardado. Dock Mini no la seleccionará por título.",
            .untitled: "Sin título", .windowNumber: "Ventana %d", .restoreSelectedWindow: "Restaurar ventana seleccionada"
        ],
        .japanese: [
            .generalSection: "一般", .dockLayoutSection: "Dock のレイアウト", .previewSection: "プレビュー",
            .autoHideSection: "自動的に隠す", .permissionsSection: "権限",
            .windowPinnedToast: "固定しました: %@ — %@",
            .launchAtLogin: "ログイン時に開く",
            .launchAtLoginApproval: "この設定を完了するには、システム設定 > 一般 > ログイン項目で Dock Mini を許可してください。",
            .launchAtLoginFailed: "ログイン時の設定を変更できませんでした。Dock Mini を「アプリケーション」フォルダに移動してから再試行してください。",
            .restartForPermissions: "一部の許可は Dock Mini を再起動した後に反映されます。",
            .restartDockMini: "Dock Mini を再起動",
            .settingsOpenFailed: "システム設定を開けませんでした。「システム設定 > プライバシーとセキュリティ > %@」から手動で開いてください。それでも開けない場合は、構成プロファイルや端末管理の制限が原因の可能性があります。",
            .promptNotShownHint: "許可のダイアログが表示されませんか？以前の選択により、macOS が再表示しない場合があります。「設定を開く」から「%@」で Dock Mini を手動で許可してください。",
            .permissionPromptHelp: "「許可済み」は Core Graphics が現在のプロセスのアクセスを報告している状態です。macOS にはリストへの表示を確認する公開 API がありません。Dock Mini が一覧にない場合は、「設定を開く」から「+」を押し、下に表示された Dock Mini.app を追加して有効にし、Dock Mini を終了して再起動してください。SwiftPM 実行ファイルは許可しないでください。",
            .permissionClientPath: "現在のアプリのパス",
            .processAuthorized: "現在のプロセスは許可済み",
            .pinShortcut: "現在のウィンドウを固定するショートカット", .recordShortcut: "ショートカットを記録", .pressShortcut: "ショートカットを押してください…", .shortcutConflict: "このショートカットは別のアプリで使用されています。", .shortcutUnavailable: "このショートカットを登録できませんでした。別のショートカットを選ぶか、Dock Mini を再起動してください。",
            .automaticPreviewHeight: "画像比率に合わせて高さを自動調整",
            .previewPanelHeight: "プレビューパネルの高さ",
            .disabled: "オフ",
            .previewPanelSize: "プレビューパネルの幅",
            .activeWindowAccessibilityRequired: "アクティブなウィンドウの追加にはアクセシビリティ許可が必要です。",
            .noActiveAppWindow: "固定できるアクティブなアプリウィンドウがありません。",
            .alreadyPinned: "このウィンドウはすでに固定されています。",
            .activeWindowChanged: "アクティブなウィンドウが変わりました。再試行してください。",
            .windowNotActivatable: "アプリは現在の前面ウィンドウしか公開しないため、このウィンドウを直接前面にはできません。アプリを前面に移動したので、そこでウィンドウを切り替えてください。",
            .windowNotVisible: "このウィンドウは現在画面に表示されていないため、プレビューできません。アプリが前面に表示すると再び表示されます。", .windowNotVisibleStill: "このウィンドウは現在画面に表示されていません。表示しているのは最後の内容です。",
            .clearSavedWindowsTitle: "保存したウィンドウをすべて消去しますか？",
            .clearSavedWindowsMessage: "この Mac から Dock Mini の項目と保存したウィンドウをすべて削除します。",
            .clearAll: "すべて消去", .cancel: "キャンセル",
            .noCurrentWindows: "このアプリの現在のウィンドウがありません。アプリを開いて再試行してください。",
            .alreadyPinnedOrUnavailable: "このウィンドウは固定済みか利用できません。別のウィンドウを選択してください。",
            .listWindowsFailed: "アプリのウィンドウを一覧表示できません。ウィンドウを開いて再試行してください。",
            .copyDiagnosticsTitle: "Dock Mini の診断情報をコピーしますか？",
            .copyDiagnosticsMessage: "レポートには macOS とアプリのバージョン、状態数のみが含まれます。タイトル、アプリ識別子、画像や内容は含まれません。",
            .copyDiagnosticsConfirm: "診断情報をコピー",
            .unavailableWindow: "このウィンドウは引き続き利用できません。削除するか、もう一度固定してください。",
            .activationAccessibilityRequired: "ウィンドウのアクティブ化にはアクセシビリティ許可が必要です。",
            .restorePositionFailed: "ウィンドウを固定しましたが、macOS は元の位置に戻せませんでした。",
            .chooseWindowTitle: "復元するウィンドウを選択",
            .chooseWindowMessage: "保存済み項目に対応する現在のウィンドウを選択してください。タイトルで自動照合はしません。",
            .untitled: "無題", .windowNumber: "ウィンドウ %d", .restoreSelectedWindow: "選択したウィンドウを復元"
        ],
        .traditionalChinese: [
            .generalSection: "一般", .dockLayoutSection: "Dock 版面", .previewSection: "預覽",
            .autoHideSection: "自動隱藏", .permissionsSection: "權限",
            .windowPinnedToast: "已固定 %@ — %@",
            .launchAtLogin: "開機時啟動",
            .launchAtLoginApproval: "請在「系統設定 > 一般 > 登入項目」中允許 Dock Mini，才能完成設定。",
            .launchAtLoginFailed: "無法變更開機啟動設定。請將 Dock Mini 移到「應用程式」資料夾後再試一次。",
            .restartForPermissions: "部分權限需要重新啟動 Dock Mini 後才會生效。",
            .restartDockMini: "重新啟動 Dock Mini",
            .settingsOpenFailed: "無法開啟系統設定。請手動前往「系統設定 > 隱私權與安全性 > %@」。若仍無法開啟，可能受描述檔或裝置管理政策限制。",
            .promptNotShownHint: "沒有出現授權提示？macOS 可能不會再次彈出提示。請點選「開啟設定」，在「%@」中手動允許 Dock Mini。"
        ],
        .korean: [
            .generalSection: "일반", .dockLayoutSection: "Dock 레이아웃", .previewSection: "미리보기",
            .autoHideSection: "자동 숨김", .permissionsSection: "권한",
            .windowPinnedToast: "고정됨: %@ — %@",
            .launchAtLogin: "로그인 시 열기",
            .launchAtLoginApproval: "이 설정을 완료하려면 시스템 설정 > 일반 > 로그인 항목에서 Dock Mini를 허용하세요.",
            .launchAtLoginFailed: "로그인 설정을 변경할 수 없습니다. Dock Mini를 응용 프로그램 폴더로 옮긴 뒤 다시 시도하세요.",
            .restartForPermissions: "일부 권한은 Dock Mini를 다시 시작한 후에 적용됩니다.",
            .restartDockMini: "Dock Mini 다시 시작",
            .settingsOpenFailed: "시스템 설정을 열 수 없습니다. 시스템 설정 > 개인정보 보호 및 보안 > %@에서 직접 열어 주세요. 계속 열리지 않으면 구성 프로파일이나 기기 관리 정책 때문일 수 있습니다.",
            .promptNotShownHint: "권한 요청 창이 나타나지 않나요? 이전 선택 때문에 macOS가 다시 표시하지 않을 수 있습니다. 설정 열기로 “%@”에서 Dock Mini를 직접 허용하세요."
        ]
    ]
}

export type LandingLocale = 'en' | 'zh-Hans' | 'zh-Hant' | 'fr' | 'de' | 'es' | 'ja' | 'ko'

interface LandingCard {
  icon: string
  title: string
  body: string
}

export interface LandingCopy {
  seoTitle: string
  seoDescription: string
  nav: { features: string; how: string; privacy: string; language: string; getStarted: string }
  hero: {
    eyebrow: string
    titleLead: string
    titleAccent: string
    body: string
    primary: string
    secondary: string
    chips: string[]
  }
  visual: {
    label: string
    dock: string
    browser: string
    notes: string
    preview: string
    previewTitle: string
    previewBody: string
    caption: string
  }
  media: {
    eyebrow: string
    title: string
    body: string
    videoTitle: string
    videoBody: string
    videoSlot: string
    imageTitle: string
    imageBody: string
    imageCaptions: string[]
    replaceHint: string
  }
  features: { eyebrow: string; title: string; items: LandingCard[] }
  uses: { eyebrow: string; title: string; items: LandingCard[] }
  how: { eyebrow: string; title: string; items: LandingCard[] }
  privacy: { eyebrow: string; title: string; body: string; items: string[] }
  compatibility: { title: string; items: string[]; note: string }
  theme: { label: string; light: string; system: string; dark: string }
  start: { eyebrow: string; title: string; body: string; note: string; button: string }
  footer: { tagline: string; top: string }
}

export const landingLocales: Array<{ value: LandingLocale; label: string }> = [
  { value: 'en', label: 'English' },
  { value: 'zh-Hans', label: '简体中文' },
  { value: 'zh-Hant', label: '繁體中文' },
  { value: 'fr', label: 'Français' },
  { value: 'de', label: 'Deutsch' },
  { value: 'es', label: 'Español' },
  { value: 'ja', label: '日本語' },
  { value: 'ko', label: '한국어' }
]

const localeValues = new Set<string>(landingLocales.map(({ value }) => value))

/// Maps one BCP 47 language tag to a supported locale, or null when unsupported.
/// Simplified vs. Traditional Chinese is decided by script or region subtags.
export function matchLocale(tag: string): LandingLocale | null {
  const value = tag.toLowerCase()
  if (value.startsWith('zh')) {
    return /hant|tw|hk|mo/.test(value) ? 'zh-Hant' : 'zh-Hans'
  }
  const language = value.split('-')[0]
  return localeValues.has(language) ? (language as LandingLocale) : null
}

/// Picks the first supported locale from candidate language tags, in preference
/// order; falls back to English when nothing matches.
export function detectLocale(candidates: readonly string[]): LandingLocale {
  for (const tag of candidates) {
    const match = matchLocale(tag)
    if (match) return match
  }
  return 'en'
}

export function isSupportedLocale(value: string | null): value is LandingLocale {
  return value !== null && localeValues.has(value)
}

export const landingCopy: Record<LandingLocale, LandingCopy> = {
  en: {
    seoTitle: 'Dock Mini — Keep important windows one pointer away',
    seoDescription: 'A small, native macOS window shelf. Pin individual windows to an edge, preview them on hover, and return to the exact window when you need it.',
    nav: { features: 'Features', how: 'How it works', privacy: 'Privacy', language: 'Language', getStarted: 'Get started' },
    hero: {
      eyebrow: 'A native window companion for macOS',
      titleLead: 'Your windows,',
      titleAccent: 'one pointer away.',
      body: 'Keep the windows you rely on close at hand—without another row of app shortcuts. Dock Mini pins a particular window, not just the app that opened it.',
      primary: 'See how it works',
      secondary: 'Explore features',
      chips: ['macOS 13+', 'Apple Silicon', 'Native SwiftUI + AppKit']
    },
    visual: {
      label: 'Interface illustration · not a product screenshot',
      dock: 'EDGE SHELF',
      browser: 'Research window',
      notes: 'Project notes',
      preview: 'HOVER PREVIEW',
      previewTitle: 'The exact window you pinned',
      previewBody: 'Hover to recognize it. Click to return.',
      caption: 'An always-near shelf for the windows you choose.'
    },
    media: {
      eyebrow: 'A closer look',
      title: 'See the workflow, not another app launcher.',
      body: 'These spaces are reserved for real Dock Mini footage and screenshots. Replace the placeholders with verified captures when they are ready.',
      videoTitle: 'Product walkthrough',
      videoBody: 'A short demo can show pinning, hover preview, and returning to a window.',
      videoSlot: 'Video placeholder',
      imageTitle: 'Screenshots',
      imageBody: 'Add genuine captures of the panel, preview, and settings.',
      imageCaptions: ['Edge panel', 'Window preview', 'Settings'],
      replaceHint: 'Reserved media slot · add a real image or video here'
    },
    features: {
      eyebrow: 'What it does',
      title: 'A shelf for windows, not shortcuts.',
      items: [
        { icon: 'i-lucide-panel-left', title: 'Lives at the screen edge', body: 'Choose the left, right, or bottom edge. Auto-hide keeps only a slim reveal strip visible until you need the shelf.' },
        { icon: 'i-lucide-app-window', title: 'Pins the exact window', body: 'Two windows from one app stay separate. Pin the document, chat, or workspace you actually want to return to.' },
        { icon: 'i-lucide-scan-eye', title: 'Preview before switching', body: 'Hover to see the selected window, then click to bring that same window forward—not just its app.' },
        { icon: 'i-lucide-move', title: 'Arranges around your work', body: 'Resize the panel, reorder pinned windows, and snap the shelf to the edge that suits your display.' },
        { icon: 'i-lucide-key-round', title: 'Quick ways back', body: 'Use the menu bar to show the panel or add the active window. An optional shortcut can pin it too.' },
        { icon: 'i-lucide-sliders-horizontal', title: 'Fits your workflow', body: 'Choose preview mode, panel size, language, and how the dock reveals and hides.' }
      ]
    },
    uses: {
      eyebrow: 'Made for real work',
      title: 'Keep context close while you switch tasks.',
      items: [
        { icon: 'i-lucide-book-open', title: 'Research beside writing', body: 'Keep a source or reference window close while drafting in another app.' },
        { icon: 'i-lucide-messages-square', title: 'Chats beside focused work', body: 'Pin a particular conversation window without keeping the whole app in front.' },
        { icon: 'i-lucide-terminal', title: 'Tools within reach', body: 'Keep a terminal, inspector, or project window one hover and click away.' }
      ]
    },
    how: {
      eyebrow: 'How it works',
      title: 'Pin. Preview. Return.',
      items: [
        { icon: 'i-lucide-mouse-pointer-2', title: 'Pin a window', body: 'Drag a supported window to Dock Mini, or use the menu-bar action or optional keyboard shortcut.' },
        { icon: 'i-lucide-eye', title: 'Recognize it', body: 'Hover over a pinned item to preview that window. Multiple windows from one app remain distinct.' },
        { icon: 'i-lucide-corner-up-left', title: 'Return to it', body: 'Click the item to bring the exact selected window back to the foreground.' }
      ]
    },
    privacy: {
      eyebrow: 'Designed with boundaries',
      title: 'Your windows stay yours.',
      body: 'Dock Mini works locally. Window previews are captured only for the preview experience; captured images are not uploaded or saved as files.',
      items: [
        'A pin represents a window instance, not a saved app shortcut.',
        'Preview capture is on demand; pin-time stills are held in memory and require macOS 14 or later.',
        'Protected or non-cooperating windows may not be available to control or capture.'
      ]
    },
    compatibility: {
      title: 'What to know before you start',
      items: ['macOS 13 or later', 'Apple Silicon (arm64)', 'Some features need Accessibility, Input Monitoring, or Screen Recording access'],
      note: 'Permissions are requested for the related feature. macOS may limit access to protected windows, and some permission changes require a restart.'
    },
    theme: { label: 'Theme', light: 'Light', system: 'System', dark: 'Dark' },
    start: {
      eyebrow: 'Native macOS app · Apple Silicon',
      title: 'Get Dock Mini for your Mac.',
      body: 'Dock Mini is a closed-source native app, currently in private testing. When the first public release ships, the packaged download will be available here.',
      note: 'A download link will be added here when a distributable release is published.',
      button: 'Back to top'
    },
    footer: { tagline: 'A small shelf for the windows that matter.', top: 'Back to top' }
  },
  'zh-Hans': {
    seoTitle: 'Dock Mini — 常用窗口，指针即达',
    seoDescription: '一款原生 macOS 窗口收纳架。将单个窗口固定在屏幕边缘，悬停预览，并快速返回准确窗口。',
    nav: { features: '特色功能', how: '使用方式', privacy: '隐私', language: '语言', getStarted: '开始使用' },
    hero: {
      eyebrow: 'macOS 原生窗口助手', titleLead: '常用窗口，', titleAccent: '指针即达。',
      body: '把常用窗口收在屏幕边缘，不必再多放一排应用快捷方式。Dock Mini 固定的是某个具体窗口，而不只是打开它的应用。',
      primary: '了解使用方式', secondary: '查看特色功能', chips: ['macOS 13+', 'Apple 芯片', '原生 SwiftUI + AppKit']
    },
    visual: { label: '界面示意 · 非产品截图', dock: '边缘收纳架', browser: '研究窗口', notes: '项目笔记', preview: '悬停预览', previewTitle: '你固定的那个窗口', previewBody: '悬停辨认，点击返回。', caption: '把你选择的窗口放在随手可及的位置。' },
    media: {
      eyebrow: '近距离了解', title: '展示真实工作流，而不只是另一个启动器。',
      body: '此处预留真实产品视频和截图位置。准备好后，可替换为经过验证的实际录屏和界面截图。',
      videoTitle: '产品演示', videoBody: '用短视频展示固定窗口、悬停预览和快速返回。', videoSlot: '视频占位区',
      imageTitle: '产品截图', imageBody: '可放置面板、窗口预览和设置界面的真实截图。', imageCaptions: ['边缘面板', '窗口预览', '设置界面'], replaceHint: '媒体预留位置 · 在此添加真实图片或视频'
    },
    features: {
      eyebrow: '它能做什么', title: '收纳的是窗口，不是快捷方式。',
      items: [
        { icon: 'i-lucide-panel-left', title: '贴近屏幕边缘', body: '可选左侧、右侧或底部。自动隐藏时仅露出窄窄的唤出区域。' },
        { icon: 'i-lucide-app-window', title: '固定准确窗口', body: '同一应用的多个窗口彼此独立。固定你要返回的文档、聊天或工作区。' },
        { icon: 'i-lucide-scan-eye', title: '切换前先预览', body: '悬停查看指定窗口，点击后返回同一个窗口，而不只是打开应用。' },
        { icon: 'i-lucide-move', title: '按习惯整理', body: '调整面板尺寸、拖动排序，并将收纳架吸附到适合的屏幕边缘。' },
        { icon: 'i-lucide-key-round', title: '快速返回', body: '从菜单栏显示面板或添加当前窗口，也可选用全局快捷键固定窗口。' },
        { icon: 'i-lucide-sliders-horizontal', title: '适配你的流程', body: '自选预览模式、面板大小、语言，以及 Dock 的唤出和隐藏方式。' }
      ]
    },
    uses: {
      eyebrow: '为日常工作设计', title: '切换任务时，把上下文留在手边。',
      items: [
        { icon: 'i-lucide-book-open', title: '研究与写作并行', body: '写作时将资料或参考窗口放在一旁，随时查看。' },
        { icon: 'i-lucide-messages-square', title: '专注工作时保留聊天', body: '固定某个对话窗口，无需让整个聊天应用一直置顶。' },
        { icon: 'i-lucide-terminal', title: '开发工具随手可用', body: '把终端、检查器或项目窗口放到悬停和点击即可返回的位置。' }
      ]
    },
    how: {
      eyebrow: '使用方式', title: '固定、预览、返回。',
      items: [
        { icon: 'i-lucide-mouse-pointer-2', title: '固定窗口', body: '将支持的窗口拖入 Dock Mini，也可通过菜单栏或可选快捷键添加。' },
        { icon: 'i-lucide-eye', title: '悬停辨认', body: '悬停在已固定项目上预览窗口。同一应用的多个窗口仍各自独立。' },
        { icon: 'i-lucide-corner-up-left', title: '点击返回', body: '点击项目，将准确的目标窗口带回前台。' }
      ]
    },
    privacy: {
      eyebrow: '明确的隐私边界', title: '窗口内容仍由你掌控。',
      body: 'Dock Mini 在本地运行。窗口捕获仅用于预览；捕获图像不会上传，也不会保存为文件。',
      items: ['固定项代表窗口实例，而不是保存的应用快捷方式。', '预览按需捕获；固定时静态截图仅保留在内存中，且需要 macOS 14 或更高版本。', '受保护或不配合的窗口可能无法控制或捕获。']
    },
    compatibility: {
      title: '开始前请了解',
      items: ['macOS 13 或更高版本', 'Apple 芯片（arm64）', '部分功能需要辅助功能、输入监控或屏幕录制权限'],
      note: '仅在使用相关功能时请求权限。macOS 可能限制受保护窗口的访问，部分权限变更需要重启应用。'
    },
    theme: { label: '主题', light: '浅色', system: '跟随系统', dark: '深色' },
    start: {
      eyebrow: '原生 macOS 应用 · Apple 芯片', title: '在你的 Mac 上使用 Dock Mini。',
      body: 'Dock Mini 是一款闭源原生应用，目前处于内部测试阶段。首个公开版本发布后，将在此提供打包好的下载。',
      note: '正式发布可下载版本后，将在此添加下载链接。', button: '返回顶部'
    },
    footer: { tagline: '把重要窗口收在手边。', top: '返回顶部' }
  },
  'zh-Hant': {
    seoTitle: 'Dock Mini — 常用視窗，指標即達',
    seoDescription: '原生 macOS 視窗收納架。將個別視窗固定在螢幕邊緣，懸停預覽，並快速返回正確視窗。',
    nav: { features: '特色功能', how: '使用方式', privacy: '隱私', language: '語言', getStarted: '開始使用' },
    hero: {
      eyebrow: 'macOS 原生視窗助手', titleLead: '常用視窗，', titleAccent: '指標即達。',
      body: '把常用視窗收在螢幕邊緣，不必再多放一排 App 捷徑。Dock Mini 固定的是某個特定視窗，而不只是開啟它的 App。',
      primary: '了解使用方式', secondary: '查看特色功能', chips: ['macOS 13+', 'Apple 晶片', '原生 SwiftUI + AppKit']
    },
    visual: { label: '介面示意 · 非產品截圖', dock: '邊緣收納架', browser: '研究視窗', notes: '專案筆記', preview: '懸停預覽', previewTitle: '你固定的那個視窗', previewBody: '懸停辨認，點擊返回。', caption: '把你選擇的視窗放在隨手可及的位置。' },
    media: {
      eyebrow: '近距離了解', title: '展示真實工作流程，而不只是另一個啟動器。',
      body: '此處預留真實產品影片和截圖位置。準備好後，可替換為經過驗證的實際錄影和介面截圖。',
      videoTitle: '產品導覽', videoBody: '以短片展示固定視窗、懸停預覽和快速返回。', videoSlot: '影片預留區',
      imageTitle: '產品截圖', imageBody: '可放置面板、視窗預覽和設定介面的真實截圖。', imageCaptions: ['邊緣面板', '視窗預覽', '設定介面'], replaceHint: '媒體預留位置 · 在此加入真實圖片或影片'
    },
    features: {
      eyebrow: '它能做什麼', title: '收納的是視窗，不是捷徑。',
      items: [
        { icon: 'i-lucide-panel-left', title: '貼近螢幕邊緣', body: '可選左側、右側或底部。自動隱藏時只露出窄窄的顯示區域。' },
        { icon: 'i-lucide-app-window', title: '固定正確視窗', body: '同一個 App 的多個視窗彼此獨立。固定你要返回的文件、聊天或工作區。' },
        { icon: 'i-lucide-scan-eye', title: '切換前先預覽', body: '懸停查看指定視窗，點擊後返回同一個視窗，而不只是開啟 App。' },
        { icon: 'i-lucide-move', title: '依照習慣整理', body: '調整面板尺寸、拖曳排序，並將收納架吸附到適合的螢幕邊緣。' },
        { icon: 'i-lucide-key-round', title: '快速返回', body: '從選單列顯示面板或加入目前視窗，也可使用選用的全域快捷鍵。' },
        { icon: 'i-lucide-sliders-horizontal', title: '配合你的流程', body: '自選預覽模式、面板大小、語言，以及 Dock 的顯示和隱藏方式。' }
      ]
    },
    uses: {
      eyebrow: '為日常工作設計', title: '切換任務時，讓上下文留在手邊。',
      items: [
        { icon: 'i-lucide-book-open', title: '研究與寫作並行', body: '寫作時將資料或參考視窗放在一旁，隨時查看。' },
        { icon: 'i-lucide-messages-square', title: '專注工作時保留聊天', body: '固定某個對話視窗，不必讓整個聊天 App 一直置頂。' },
        { icon: 'i-lucide-terminal', title: '開發工具隨手可用', body: '把終端機、檢查器或專案視窗放在懸停和點擊即可返回的位置。' }
      ]
    },
    how: {
      eyebrow: '使用方式', title: '固定、預覽、返回。',
      items: [
        { icon: 'i-lucide-mouse-pointer-2', title: '固定視窗', body: '將支援的視窗拖入 Dock Mini，也可透過選單列或選用快捷鍵加入。' },
        { icon: 'i-lucide-eye', title: '懸停辨認', body: '懸停在已固定項目上預覽視窗。同一個 App 的多個視窗仍各自獨立。' },
        { icon: 'i-lucide-corner-up-left', title: '點擊返回', body: '點擊項目，將正確的目標視窗帶回前景。' }
      ]
    },
    privacy: {
      eyebrow: '明確的隱私界線', title: '視窗內容仍由你掌控。',
      body: 'Dock Mini 在本機執行。視窗擷取僅用於預覽；擷取圖像不會上傳，也不會儲存為檔案。',
      items: ['固定項目代表視窗實例，而不是已儲存的 App 捷徑。', '預覽依需求擷取；固定時靜態截圖僅保留在記憶體，且需要 macOS 14 或更新版本。', '受保護或不配合的視窗可能無法控制或擷取。']
    },
    compatibility: {
      title: '開始前請先了解',
      items: ['macOS 13 或更新版本', 'Apple 晶片（arm64）', '部分功能需要輔助使用、輸入監控或螢幕錄影權限'],
      note: '僅在使用相關功能時請求權限。macOS 可能限制受保護視窗的存取，部分權限變更需要重新啟動 App。'
    },
    theme: { label: '主題', light: '淺色', system: '跟隨系統', dark: '深色' },
    start: {
      eyebrow: '原生 macOS App · Apple 晶片', title: '在你的 Mac 上使用 Dock Mini。',
      body: 'Dock Mini 是一款閉源原生 App，目前處於內部測試階段。首個公開版本發佈後，將在此提供封裝好的下載。',
      note: '正式發佈可下載版本後，將在此加入下載連結。', button: '回到頂端'
    },
    footer: { tagline: '把重要視窗收在手邊。', top: '回到頂端' }
  },
  fr: {
    seoTitle: 'Dock Mini — Vos fenêtres à portée de curseur',
    seoDescription: 'Une étagère de fenêtres native pour macOS. Épinglez une fenêtre au bord de l’écran, prévisualisez-la au survol et revenez-y en un clic.',
    nav: { features: 'Fonctions', how: 'Mode d’emploi', privacy: 'Confidentialité', language: 'Langue', getStarted: 'Commencer' },
    hero: {
      eyebrow: 'Un compagnon de fenêtres natif pour macOS', titleLead: 'Vos fenêtres,', titleAccent: 'à portée de curseur.',
      body: 'Gardez vos fenêtres importantes à proximité sans ajouter une rangée de raccourcis d’apps. Dock Mini épingle une fenêtre précise, pas seulement l’app qui l’a ouverte.',
      primary: 'Voir le fonctionnement', secondary: 'Découvrir les fonctions', chips: ['macOS 13+', 'Apple Silicon', 'SwiftUI + AppKit natifs']
    },
    visual: { label: 'Illustration de l’interface · pas une capture réelle', dock: 'ÉTAGÈRE DE BORD', browser: 'Fenêtre de recherche', notes: 'Notes du projet', preview: 'APERÇU AU SURVOL', previewTitle: 'La fenêtre que vous avez épinglée', previewBody: 'Survolez pour la reconnaître. Cliquez pour y revenir.', caption: 'Une étagère toujours proche pour les fenêtres de votre choix.' },
    media: {
      eyebrow: 'Un aperçu plus concret', title: 'Montrez le flux de travail, pas un autre lanceur.',
      body: 'Ces emplacements sont réservés aux vidéos et captures réelles de Dock Mini. Remplacez-les par des médias vérifiés lorsqu’ils seront prêts.',
      videoTitle: 'Présentation du produit', videoBody: 'Une courte démo peut montrer l’épinglage, l’aperçu au survol et le retour à une fenêtre.', videoSlot: 'Emplacement vidéo',
      imageTitle: 'Captures d’écran', imageBody: 'Ajoutez des captures réelles du panneau, de l’aperçu et des réglages.', imageCaptions: ['Panneau latéral', 'Aperçu de fenêtre', 'Réglages'], replaceHint: 'Emplacement réservé · ajoutez ici une image ou une vidéo réelle'
    },
    features: {
      eyebrow: 'Ce que l’app propose', title: 'Une étagère pour les fenêtres, pas les raccourcis.',
      items: [
        { icon: 'i-lucide-panel-left', title: 'Au bord de l’écran', body: 'Choisissez le bord gauche, droit ou inférieur. Le masquage automatique ne laisse qu’une fine bande de révélation.' },
        { icon: 'i-lucide-app-window', title: 'La fenêtre exacte', body: 'Les fenêtres d’une même app restent distinctes. Épinglez le document, la conversation ou l’espace à retrouver.' },
        { icon: 'i-lucide-scan-eye', title: 'Prévisualisez avant de basculer', body: 'Survolez pour voir la fenêtre choisie, puis cliquez pour faire revenir cette fenêtre précise.' },
        { icon: 'i-lucide-move', title: 'Organisez votre espace', body: 'Redimensionnez le panneau, réordonnez vos fenêtres et accrochez l’étagère au bord souhaité.' },
        { icon: 'i-lucide-key-round', title: 'Retour rapide', body: 'Affichez le panneau ou ajoutez la fenêtre active depuis la barre des menus. Un raccourci facultatif peut aussi l’épingler.' },
        { icon: 'i-lucide-sliders-horizontal', title: 'Adapté à votre flux', body: 'Choisissez le mode d’aperçu, la taille du panneau, la langue et le comportement de masquage.' }
      ]
    },
    uses: {
      eyebrow: 'Pour le travail au quotidien', title: 'Gardez le contexte à portée de main.',
      items: [
        { icon: 'i-lucide-book-open', title: 'Recherche et rédaction', body: 'Gardez une source ou une référence à côté de votre document.' },
        { icon: 'i-lucide-messages-square', title: 'Messages sans perdre le fil', body: 'Épinglez une conversation précise sans garder toute l’app au premier plan.' },
        { icon: 'i-lucide-terminal', title: 'Outils toujours proches', body: 'Gardez un terminal, un inspecteur ou un projet à un survol et un clic.' }
      ]
    },
    how: {
      eyebrow: 'Mode d’emploi', title: 'Épinglez. Prévisualisez. Revenez.',
      items: [
        { icon: 'i-lucide-mouse-pointer-2', title: 'Épinglez une fenêtre', body: 'Faites glisser une fenêtre prise en charge vers Dock Mini, ou utilisez la barre des menus ou le raccourci facultatif.' },
        { icon: 'i-lucide-eye', title: 'Identifiez-la', body: 'Survolez un élément épinglé pour prévisualiser sa fenêtre. Plusieurs fenêtres d’une app restent séparées.' },
        { icon: 'i-lucide-corner-up-left', title: 'Revenez-y', body: 'Cliquez sur l’élément pour ramener la fenêtre choisie au premier plan.' }
      ]
    },
    privacy: {
      eyebrow: 'Des limites claires', title: 'Vos fenêtres restent privées.',
      body: 'Dock Mini fonctionne localement. Les captures servent uniquement à l’aperçu ; elles ne sont ni envoyées ni enregistrées dans des fichiers.',
      items: ['Un élément épinglé représente une fenêtre, pas un raccourci d’app enregistré.', 'La capture est à la demande ; les images fixes prises à l’épinglage restent en mémoire et nécessitent macOS 14 ou ultérieur.', 'Les fenêtres protégées ou non coopératives peuvent être impossibles à contrôler ou capturer.']
    },
    compatibility: {
      title: 'À savoir avant de commencer',
      items: ['macOS 13 ou ultérieur', 'Apple Silicon (arm64)', 'Certaines fonctions nécessitent Accessibilité, Surveillance de la saisie ou Enregistrement de l’écran'],
      note: 'Les autorisations sont demandées avec la fonction concernée. macOS peut limiter l’accès aux fenêtres protégées ; certaines modifications nécessitent un redémarrage.'
    },
    theme: { label: 'Thème', light: 'Clair', system: 'Système', dark: 'Sombre' },
    start: {
      eyebrow: 'Application macOS native · Apple Silicon', title: 'Obtenez Dock Mini sur votre Mac.',
      body: 'Dock Mini est une application native à code fermé, actuellement en test interne. Dès la première version publique, le téléchargement packagé sera disponible ici.',
      note: 'Un lien de téléchargement sera ajouté ici lors de la publication d’une version distribuable.', button: 'Retour en haut'
    },
    footer: { tagline: 'Une petite étagère pour les fenêtres importantes.', top: 'Retour en haut' }
  },
  de: {
    seoTitle: 'Dock Mini — Fenster immer griffbereit',
    seoDescription: 'Ein natives macOS-Fensterregal. Einzelne Fenster am Bildschirmrand ablegen, per Hover ansehen und mit einem Klick genau dorthin zurückkehren.',
    nav: { features: 'Funktionen', how: 'So funktioniert’s', privacy: 'Datenschutz', language: 'Sprache', getStarted: 'Loslegen' },
    hero: {
      eyebrow: 'Ein nativer Fensterbegleiter für macOS', titleLead: 'Deine Fenster,', titleAccent: 'nur einen Zeiger entfernt.',
      body: 'Wichtige Fenster bleiben griffbereit – ohne eine weitere Reihe App-Kürzel. Dock Mini merkt sich ein bestimmtes Fenster, nicht nur die zugehörige App.',
      primary: 'So funktioniert’s', secondary: 'Funktionen ansehen', chips: ['macOS 13+', 'Apple Silicon', 'Natives SwiftUI + AppKit']
    },
    visual: { label: 'Interface-Illustration · kein Produktscreenshot', dock: 'FENSTERREGAL', browser: 'Recherchefenster', notes: 'Projektnotizen', preview: 'VORSCHAU BEIM HOVER', previewTitle: 'Das angeheftete Fenster', previewBody: 'Zum Erkennen hovern. Zum Zurückkehren klicken.', caption: 'Ein Regal für ausgewählte Fenster – immer in Reichweite.' },
    media: {
      eyebrow: 'Ein genauerer Blick', title: 'Der Arbeitsablauf statt eines weiteren App-Starters.',
      body: 'Diese Bereiche sind für echte Dock-Mini-Videos und Screenshots vorgesehen. Ersetze die Platzhalter durch geprüfte Aufnahmen, sobald sie verfügbar sind.',
      videoTitle: 'Produktvorstellung', videoBody: 'Ein kurzes Demo kann Anheften, Hover-Vorschau und Rückkehr zum Fenster zeigen.', videoSlot: 'Video-Platzhalter',
      imageTitle: 'Screenshots', imageBody: 'Hier passen echte Aufnahmen von Panel, Vorschau und Einstellungen.', imageCaptions: ['Seitenpanel', 'Fenstervorschau', 'Einstellungen'], replaceHint: 'Freier Medienplatz · hier ein echtes Bild oder Video einfügen'
    },
    features: {
      eyebrow: 'Funktionen', title: 'Ein Regal für Fenster, nicht für App-Kürzel.',
      items: [
        { icon: 'i-lucide-panel-left', title: 'Am Bildschirmrand', body: 'Links, rechts oder unten. Beim automatischen Ausblenden bleibt nur ein schmaler Streifen sichtbar.' },
        { icon: 'i-lucide-app-window', title: 'Das genaue Fenster', body: 'Mehrere Fenster einer App bleiben getrennt. Heftet das Dokument, den Chat oder den Arbeitsbereich an, den du brauchst.' },
        { icon: 'i-lucide-scan-eye', title: 'Vor dem Wechsel ansehen', body: 'Per Hover das ausgewählte Fenster prüfen und genau dieses Fenster mit einem Klick nach vorn holen.' },
        { icon: 'i-lucide-move', title: 'Passend anordnen', body: 'Panelgröße ändern, Fenster sortieren und das Regal am gewünschten Bildschirmrand einrasten lassen.' },
        { icon: 'i-lucide-key-round', title: 'Schnell zurück', body: 'Panel über die Menüleiste zeigen oder das aktive Fenster hinzufügen. Optional hilft ein Tastenkürzel.' },
        { icon: 'i-lucide-sliders-horizontal', title: 'Für deinen Ablauf', body: 'Vorschaumodus, Panelgröße, Sprache und Ein-/Ausblenden anpassen.' }
      ]
    },
    uses: {
      eyebrow: 'Für den Arbeitsalltag', title: 'Kontext behalten, auch beim Aufgabenwechsel.',
      items: [
        { icon: 'i-lucide-book-open', title: 'Recherche und Schreiben', body: 'Quelle oder Referenz neben dem Dokument griffbereit halten.' },
        { icon: 'i-lucide-messages-square', title: 'Chats neben konzentrierter Arbeit', body: 'Einzelne Unterhaltung anheften, ohne die ganze App im Vordergrund zu lassen.' },
        { icon: 'i-lucide-terminal', title: 'Werkzeuge in Reichweite', body: 'Terminal, Inspektor oder Projektfenster mit Hover und Klick zurückholen.' }
      ]
    },
    how: {
      eyebrow: 'So funktioniert’s', title: 'Anheften. Vorschauen. Zurückkehren.',
      items: [
        { icon: 'i-lucide-mouse-pointer-2', title: 'Fenster anheften', body: 'Unterstütztes Fenster auf Dock Mini ziehen oder Menüleistenaktion bzw. optionales Kürzel verwenden.' },
        { icon: 'i-lucide-eye', title: 'Erkennen', body: 'Angeheftetes Element hovern, um das Fenster zu sehen. Fenster derselben App bleiben getrennt.' },
        { icon: 'i-lucide-corner-up-left', title: 'Zurückkehren', body: 'Element anklicken, um genau dieses Fenster nach vorn zu holen.' }
      ]
    },
    privacy: {
      eyebrow: 'Klare Grenzen', title: 'Deine Fenster bleiben deine Sache.',
      body: 'Dock Mini läuft lokal. Fensteraufnahmen dienen nur der Vorschau; sie werden weder hochgeladen noch als Dateien gespeichert.',
      items: ['Ein Eintrag steht für ein Fenster, nicht für ein gespeichertes App-Kürzel.', 'Vorschauen werden bei Bedarf erfasst; Standbilder beim Anheften bleiben im Arbeitsspeicher und benötigen macOS 14 oder neuer.', 'Geschützte oder nicht kooperierende Fenster lassen sich möglicherweise nicht steuern oder erfassen.']
    },
    compatibility: {
      title: 'Wichtig vor dem Start',
      items: ['macOS 13 oder neuer', 'Apple Silicon (arm64)', 'Manche Funktionen brauchen Bedienungshilfen, Eingabeüberwachung oder Bildschirmaufnahme'],
      note: 'Berechtigungen werden für die jeweilige Funktion angefragt. macOS kann den Zugriff auf geschützte Fenster einschränken; manche Änderungen erfordern einen Neustart.'
    },
    theme: { label: 'Design', light: 'Hell', system: 'System', dark: 'Dunkel' },
    start: {
      eyebrow: 'Native macOS-App · Apple Silicon', title: 'Dock Mini für deinen Mac.',
      body: 'Dock Mini ist eine geschlossene native App, derzeit in interner Erprobung. Sobald die erste öffentliche Version erscheint, steht der paketierte Download hier bereit.',
      note: 'Ein Download-Link wird hier ergänzt, sobald eine veröffentlichte Version bereitsteht.', button: 'Nach oben'
    },
    footer: { tagline: 'Ein kleines Regal für wichtige Fenster.', top: 'Nach oben' }
  },
  es: {
    seoTitle: 'Dock Mini — Tus ventanas, a un puntero de distancia',
    seoDescription: 'Un estante de ventanas nativo para macOS. Fija ventanas individuales al borde, previsualízalas al pasar el cursor y vuelve a ellas con un clic.',
    nav: { features: 'Funciones', how: 'Cómo funciona', privacy: 'Privacidad', language: 'Idioma', getStarted: 'Empezar' },
    hero: {
      eyebrow: 'Un compañero de ventanas nativo para macOS', titleLead: 'Tus ventanas,', titleAccent: 'a un puntero de distancia.',
      body: 'Ten cerca las ventanas que necesitas sin añadir otra fila de accesos a apps. Dock Mini fija una ventana concreta, no solo la app que la abrió.',
      primary: 'Ver cómo funciona', secondary: 'Explorar funciones', chips: ['macOS 13+', 'Apple Silicon', 'SwiftUI + AppKit nativos']
    },
    visual: { label: 'Ilustración de interfaz · no es una captura real', dock: 'ESTANTE LATERAL', browser: 'Ventana de investigación', notes: 'Notas del proyecto', preview: 'VISTA AL PASAR', previewTitle: 'La ventana que fijaste', previewBody: 'Pasa el cursor para reconocerla. Haz clic para volver.', caption: 'Un estante siempre cerca para las ventanas que eliges.' },
    media: {
      eyebrow: 'Una mirada más cercana', title: 'Muestra el flujo de trabajo, no otro lanzador.',
      body: 'Estos espacios están reservados para vídeos y capturas reales de Dock Mini. Sustituye los marcadores con material verificado cuando esté listo.',
      videoTitle: 'Recorrido del producto', videoBody: 'Una breve demo puede mostrar cómo fijar, previsualizar y volver a una ventana.', videoSlot: 'Espacio para vídeo',
      imageTitle: 'Capturas de pantalla', imageBody: 'Añade capturas reales del panel, la vista previa y los ajustes.', imageCaptions: ['Panel lateral', 'Vista previa', 'Ajustes'], replaceHint: 'Espacio reservado · añade aquí una imagen o vídeo real'
    },
    features: {
      eyebrow: 'Qué ofrece', title: 'Un estante para ventanas, no para accesos directos.',
      items: [
        { icon: 'i-lucide-panel-left', title: 'En el borde de la pantalla', body: 'Elige el borde izquierdo, derecho o inferior. El auto-ocultamiento deja visible una franja estrecha.' },
        { icon: 'i-lucide-app-window', title: 'La ventana exacta', body: 'Las ventanas de una misma app se mantienen separadas. Fija el documento, chat o espacio al que quieres volver.' },
        { icon: 'i-lucide-scan-eye', title: 'Previsualiza antes de cambiar', body: 'Pasa el cursor para ver la ventana elegida y haz clic para traer esa misma ventana al frente.' },
        { icon: 'i-lucide-move', title: 'Organízalo a tu manera', body: 'Cambia el tamaño del panel, reordena ventanas y ajusta el estante al borde que prefieras.' },
        { icon: 'i-lucide-key-round', title: 'Vuelve rápidamente', body: 'Muestra el panel o añade la ventana activa desde la barra de menús. También puedes usar un atajo opcional.' },
        { icon: 'i-lucide-sliders-horizontal', title: 'Se adapta a tu flujo', body: 'Elige el modo de vista previa, el tamaño, el idioma y cómo se muestra u oculta el dock.' }
      ]
    },
    uses: {
      eyebrow: 'Para el trabajo diario', title: 'Mantén el contexto cerca al cambiar de tarea.',
      items: [
        { icon: 'i-lucide-book-open', title: 'Investiga mientras escribes', body: 'Deja una fuente o referencia a mano junto al documento.' },
        { icon: 'i-lucide-messages-square', title: 'Chats sin perder la concentración', body: 'Fija una conversación concreta sin mantener toda la app delante.' },
        { icon: 'i-lucide-terminal', title: 'Herramientas al alcance', body: 'Vuelve a un terminal, inspector o proyecto con un gesto y un clic.' }
      ]
    },
    how: {
      eyebrow: 'Cómo funciona', title: 'Fija. Previsualiza. Vuelve.',
      items: [
        { icon: 'i-lucide-mouse-pointer-2', title: 'Fija una ventana', body: 'Arrastra una ventana compatible hasta Dock Mini o usa la barra de menús o el atajo opcional.' },
        { icon: 'i-lucide-eye', title: 'Reconócela', body: 'Pasa el cursor por un elemento fijado para previsualizarlo. Las ventanas de una app siguen separadas.' },
        { icon: 'i-lucide-corner-up-left', title: 'Vuelve a ella', body: 'Haz clic en el elemento para traer la ventana exacta al frente.' }
      ]
    },
    privacy: {
      eyebrow: 'Límites claros', title: 'Tus ventanas siguen siendo tuyas.',
      body: 'Dock Mini funciona localmente. Las capturas se usan solo para la vista previa; no se suben ni se guardan como archivos.',
      items: ['Cada elemento representa una ventana, no un acceso guardado a una app.', 'La captura es bajo demanda; las imágenes fijas al fijar solo viven en memoria y requieren macOS 14 o posterior.', 'Puede que no se puedan controlar o capturar ventanas protegidas o no compatibles.']
    },
    compatibility: {
      title: 'Antes de empezar',
      items: ['macOS 13 o posterior', 'Apple Silicon (arm64)', 'Algunas funciones requieren Accesibilidad, Supervisión de entrada o Grabación de pantalla'],
      note: 'Los permisos se solicitan para la función correspondiente. macOS puede limitar el acceso a ventanas protegidas y algunos cambios requieren reiniciar.'
    },
    theme: { label: 'Tema', light: 'Claro', system: 'Sistema', dark: 'Oscuro' },
    start: {
      eyebrow: 'Aplicación nativa de macOS · Apple Silicon', title: 'Consigue Dock Mini en tu Mac.',
      body: 'Dock Mini es una aplicación nativa de código cerrado, actualmente en pruebas internas. Cuando llegue la primera versión pública, la descarga empaquetada estará disponible aquí.',
      note: 'Se añadirá aquí un enlace de descarga cuando haya una versión publicada.', button: 'Volver arriba'
    },
    footer: { tagline: 'Un pequeño estante para las ventanas importantes.', top: 'Volver arriba' }
  },
  ja: {
    seoTitle: 'Dock Mini — ウィンドウをすぐ手元に',
    seoDescription: 'macOS ネイティブのウィンドウシェルフ。個別のウィンドウを画面端に固定し、ホバーでプレビューして、クリックで正確なウィンドウに戻れます。',
    nav: { features: '特徴', how: '使い方', privacy: 'プライバシー', language: '言語', getStarted: 'はじめる' },
    hero: {
      eyebrow: 'macOS ネイティブのウィンドウコンパニオン', titleLead: 'ウィンドウを、', titleAccent: 'ポインタひとつで。',
      body: '大切なウィンドウを画面端に置き、アプリのショートカットを増やさずにすぐ呼び戻せます。Dock Mini が固定するのはアプリではなく、特定のウィンドウです。',
      primary: '使い方を見る', secondary: '特徴を見る', chips: ['macOS 13 以降', 'Apple Silicon', 'SwiftUI + AppKit ネイティブ']
    },
    visual: { label: '画面イラスト · 実際のスクリーンショットではありません', dock: '画面端のシェルフ', browser: 'リサーチウィンドウ', notes: 'プロジェクトメモ', preview: 'ホバープレビュー', previewTitle: '固定したウィンドウ', previewBody: 'ホバーして確認。クリックして戻る。', caption: '選んだウィンドウをいつでも近くに。' },
    media: {
      eyebrow: 'もう少し詳しく', title: 'ランチャーではなく、実際の使い方を紹介。',
      body: 'ここには Dock Mini の実際の動画とスクリーンショットを配置できます。準備ができたら検証済みの素材に差し替えてください。',
      videoTitle: '製品デモ', videoBody: 'ウィンドウの固定、ホバープレビュー、元のウィンドウへの復帰を短い動画で紹介できます。', videoSlot: '動画の配置スペース',
      imageTitle: 'スクリーンショット', imageBody: 'パネル、ウィンドウプレビュー、設定画面の実際の画像を追加できます。', imageCaptions: ['エッジパネル', 'ウィンドウプレビュー', '設定'], replaceHint: 'メディア用スペース · 実際の画像または動画を追加'
    },
    features: {
      eyebrow: 'できること', title: 'アプリではなく、ウィンドウを並べる。',
      items: [
        { icon: 'i-lucide-panel-left', title: '画面端に常駐', body: '左・右・下から選択。自動で隠すときは細い表示エリアだけを残します。' },
        { icon: 'i-lucide-app-window', title: '特定のウィンドウを固定', body: '同じアプリの複数ウィンドウも個別に扱えます。戻りたい書類やチャットを固定。' },
        { icon: 'i-lucide-scan-eye', title: '切り替える前に確認', body: 'ホバーで対象ウィンドウを確認し、クリックでそのウィンドウを前面に戻します。' },
        { icon: 'i-lucide-move', title: '作業に合わせて整理', body: 'パネルをリサイズし、項目を並べ替え、好きな画面端にスナップできます。' },
        { icon: 'i-lucide-key-round', title: 'すばやく呼び戻す', body: 'メニューバーからパネル表示や現在のウィンドウ追加ができます。任意のショートカットにも対応。' },
        { icon: 'i-lucide-sliders-horizontal', title: '使い方に合わせて設定', body: 'プレビューモード、サイズ、言語、自動表示・非表示を選べます。' }
      ]
    },
    uses: {
      eyebrow: '日々の作業に', title: 'タスクを切り替えても、文脈を手元に。',
      items: [
        { icon: 'i-lucide-book-open', title: '調べながら書く', body: '執筆中も資料や参考ウィンドウをすぐ確認できます。' },
        { icon: 'i-lucide-messages-square', title: '集中しながらチャット', body: 'アプリ全体を前面に置かず、特定の会話ウィンドウだけを固定。' },
        { icon: 'i-lucide-terminal', title: 'ツールをすぐ呼び出す', body: 'ターミナル、インスペクタ、プロジェクト画面をワンクリックで戻せます。' }
      ]
    },
    how: {
      eyebrow: '使い方', title: '固定、プレビュー、復帰。',
      items: [
        { icon: 'i-lucide-mouse-pointer-2', title: 'ウィンドウを固定', body: '対応ウィンドウを Dock Mini にドラッグするか、メニューバーや任意のショートカットを使います。' },
        { icon: 'i-lucide-eye', title: 'ホバーで確認', body: '固定した項目にホバーして内容を確認。同じアプリのウィンドウも個別に表示。' },
        { icon: 'i-lucide-corner-up-left', title: 'クリックして戻る', body: '項目をクリックすると、選んだウィンドウを前面に戻します。' }
      ]
    },
    privacy: {
      eyebrow: '明確なプライバシー境界', title: 'ウィンドウの内容は端末内に。',
      body: 'Dock Mini はローカルで動作します。プレビュー画像はプレビューのためだけに使い、アップロードもファイル保存もしません。',
      items: ['固定項目はアプリのショートカットではなく、ウィンドウのインスタンスを表します。', 'プレビューは必要なときだけ取得。固定時の静止画はメモリ内のみで、macOS 14 以降が必要です。', '保護されたウィンドウや非対応アプリは、操作またはキャプチャできない場合があります。']
    },
    compatibility: {
      title: '利用前にご確認ください',
      items: ['macOS 13 以降', 'Apple Silicon（arm64）', '機能によりアクセシビリティ、入力監視、画面収録の許可が必要'],
      note: '許可は該当機能を使うときに要求します。macOS は保護されたウィンドウへのアクセスを制限する場合があり、一部の変更には再起動が必要です。'
    },
    theme: { label: 'テーマ', light: 'ライト', system: 'システム', dark: 'ダーク' },
    start: {
      eyebrow: 'ネイティブ macOS アプリ · Apple Silicon', title: 'お使いの Mac で Dock Mini を。',
      body: 'Dock Mini はクローズドソースのネイティブアプリで、現在内部テスト中です。最初の公開版が提供開始されると、ここからパッケージをダウンロードできます。',
      note: '配布版の公開後、ここにダウンロードリンクを追加します。', button: 'トップへ戻る'
    },
    footer: { tagline: '大切なウィンドウを、すぐ手元に。', top: 'トップへ戻る' }
  },
  ko: {
    seoTitle: 'Dock Mini — 창을 한 번의 포인터로',
    seoDescription: 'macOS 네이티브 창 선반입니다. 개별 창을 화면 가장자리에 고정하고, 호버로 미리 본 뒤 정확한 창으로 돌아오세요.',
    nav: { features: '기능', how: '사용 방법', privacy: '개인정보', language: '언어', getStarted: '시작하기' },
    hero: {
      eyebrow: 'macOS 네이티브 창 도우미', titleLead: '자주 쓰는 창을,', titleAccent: '포인터 한 번으로.',
      body: '앱 바로 가기 줄을 하나 더 만들지 않고도 중요한 창을 가까이 두세요. Dock Mini는 앱이 아니라 특정 창을 고정합니다.',
      primary: '사용 방법 보기', secondary: '기능 살펴보기', chips: ['macOS 13+', 'Apple Silicon', '네이티브 SwiftUI + AppKit']
    },
    visual: { label: '인터페이스 일러스트 · 실제 스크린샷이 아닙니다', dock: '화면 가장자리 선반', browser: '리서치 창', notes: '프로젝트 노트', preview: '호버 미리보기', previewTitle: '고정한 바로 그 창', previewBody: '호버로 확인하고 클릭해 돌아오세요.', caption: '선택한 창을 언제든 가까이 두세요.' },
    media: {
      eyebrow: '더 자세히 보기', title: '또 다른 앱 런처가 아닌 실제 작업 흐름.',
      body: '이 영역은 Dock Mini의 실제 동영상과 스크린샷을 위한 자리입니다. 준비되면 검증된 캡처로 교체하세요.',
      videoTitle: '제품 둘러보기', videoBody: '창 고정, 호버 미리보기, 창으로 돌아가는 과정을 짧은 데모로 보여주세요.', videoSlot: '동영상 자리',
      imageTitle: '스크린샷', imageBody: '패널, 창 미리보기, 설정 화면의 실제 캡처를 추가하세요.', imageCaptions: ['가장자리 패널', '창 미리보기', '설정'], replaceHint: '미디어 자리 · 실제 이미지 또는 동영상을 추가하세요'
    },
    features: {
      eyebrow: '주요 기능', title: '앱 바로 가기가 아닌 창을 정리합니다.',
      items: [
        { icon: 'i-lucide-panel-left', title: '화면 가장자리에 배치', body: '왼쪽, 오른쪽, 아래쪽 중 선택하세요. 자동 숨김 시 얇은 표시 영역만 남습니다.' },
        { icon: 'i-lucide-app-window', title: '정확한 창 고정', body: '같은 앱의 여러 창도 각각 관리합니다. 다시 볼 문서, 대화, 작업 창을 고정하세요.' },
        { icon: 'i-lucide-scan-eye', title: '전환 전에 미리보기', body: '호버로 창을 확인한 다음 클릭해 바로 그 창을 앞으로 가져옵니다.' },
        { icon: 'i-lucide-move', title: '작업 방식에 맞게 정리', body: '패널 크기 조정, 창 순서 변경, 원하는 가장자리에 스냅을 지원합니다.' },
        { icon: 'i-lucide-key-round', title: '빠르게 돌아가기', body: '메뉴 막대에서 패널을 표시하거나 활성 창을 추가하세요. 선택형 단축키도 사용할 수 있습니다.' },
        { icon: 'i-lucide-sliders-horizontal', title: '워크플로에 맞춤 설정', body: '미리보기 모드, 패널 크기, 언어, 자동 표시 및 숨김을 조정하세요.' }
      ]
    },
    uses: {
      eyebrow: '일상적인 작업을 위해', title: '작업을 바꿔도 맥락은 가까이에.',
      items: [
        { icon: 'i-lucide-book-open', title: '조사하며 글쓰기', body: '문서를 작성하면서 자료나 참고 창을 바로 확인하세요.' },
        { icon: 'i-lucide-messages-square', title: '집중 작업 중에도 대화 유지', body: '앱 전체를 앞에 두지 않고 특정 대화 창만 고정하세요.' },
        { icon: 'i-lucide-terminal', title: '도구를 바로 사용', body: '터미널, 인스펙터, 프로젝트 창을 호버와 클릭으로 불러오세요.' }
      ]
    },
    how: {
      eyebrow: '사용 방법', title: '고정. 미리보기. 돌아가기.',
      items: [
        { icon: 'i-lucide-mouse-pointer-2', title: '창 고정', body: '지원되는 창을 Dock Mini로 드래그하거나 메뉴 막대 및 선택형 단축키를 사용하세요.' },
        { icon: 'i-lucide-eye', title: '호버로 확인', body: '고정 항목에 호버해 창을 미리 보세요. 같은 앱의 창도 각각 표시됩니다.' },
        { icon: 'i-lucide-corner-up-left', title: '클릭해 돌아가기', body: '항목을 클릭하면 정확한 창이 앞으로 옵니다.' }
      ]
    },
    privacy: {
      eyebrow: '명확한 개인정보 경계', title: '창 내용은 사용자 기기 안에.',
      body: 'Dock Mini는 로컬에서 동작합니다. 창 캡처는 미리보기에만 사용하며 업로드하거나 파일로 저장하지 않습니다.',
      items: ['고정 항목은 저장된 앱 바로 가기가 아니라 창 인스턴스를 나타냅니다.', '미리보기는 필요할 때만 캡처하며, 고정 시 스틸 이미지는 메모리에만 유지되고 macOS 14 이상이 필요합니다.', '보호된 창이나 협조하지 않는 앱은 제어하거나 캡처하지 못할 수 있습니다.']
    },
    compatibility: {
      title: '시작하기 전에 확인하세요',
      items: ['macOS 13 이상', 'Apple Silicon (arm64)', '일부 기능은 손쉬운 사용, 입력 모니터링 또는 화면 기록 권한이 필요합니다'],
      note: '관련 기능을 사용할 때 권한을 요청합니다. macOS는 보호된 창에 대한 접근을 제한할 수 있으며 일부 권한 변경은 재시작이 필요합니다.'
    },
    theme: { label: '테마', light: '라이트', system: '시스템', dark: '다크' },
    start: {
      eyebrow: '네이티브 macOS 앱 · Apple Silicon', title: '당신의 Mac에서 Dock Mini를.',
      body: 'Dock Mini는 클로즈드 소스 네이티브 앱으로, 현재 내부 테스트 중입니다. 첫 공개 버전이 출시되면 이곳에서 패키지를 다운로드할 수 있습니다.',
      note: '배포 버전이 공개되면 이곳에 다운로드 링크를 추가합니다.', button: '맨 위로'
    },
    footer: { tagline: '중요한 창을 가까이에 두세요.', top: '맨 위로' }
  }
}

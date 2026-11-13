# Dock Mini Icon Resources

最终抽象方案：一个窗口面板 + 一个横向圆角矩形 Dock。无应用图标、无窗口内容、无交通灯、无梯形透视。

- `Sources/DockMini-AppIcon.svg`：主图标 SVG 矢量源文件
- `DockMini-1024.png`：1024×1024 PNG
- `DockMini.icns`：macOS ICNS
- `DockMini.iconset/`：iconutil 标准图标尺寸
- `Assets.xcassets/AppIcon.appiconset/`：Xcode AppIcon
- `MenuBar/`：18pt / 36px 单色模板 SVG 与 PNG
- `Assets.xcassets/MenuBarIcon.imageset/`：Xcode 菜单栏图片集

Xcode 中将 Assets.xcassets 加入 macOS target，App Icon 选择 AppIcon。
菜单栏可用 `NSImage(named: "DockMini-Template")` 加载，并设置 `isTemplate = true`。

```swift
let image = NSImage(named: "DockMini-Template")
image?.isTemplate = true
statusItem.button?.image = image
```

在 macOS 上重建 ICNS：`iconutil -c icns DockMini.iconset -o DockMini.icns`

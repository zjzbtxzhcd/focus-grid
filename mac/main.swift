import AppKit
import WebKit

final class Panel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class WidgetView: WKWebView {
    // Accept one-click task changes while another app is in front.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class Grip: NSView {
    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
    }

    override func mouseDown(with event: NSEvent) {
        guard let panel = window, let widget = NSApp.delegate as? Widget else { return }
        panel.performDrag(with: event)
        widget.anchor = NSPoint(x: panel.frame.maxX, y: panel.frame.maxY)
        widget.defaults.set(NSStringFromPoint(widget.anchor), forKey: "corner")
    }
}

final class TaskInput: NSObject, NSTextFieldDelegate {
    let alert = NSAlert()
    let field = NSTextField()
    let menu: NSMenu
    let hint = NSTextField(wrappingLabelWithString: "按麦克风键、系统听写快捷键或 Typeless 快捷键输入。")

    init(name: String, menu: NSMenu) {
        self.menu = menu
        super.init()
        alert.messageText = "任务事项"
        alert.addButton(withTitle: "填入")
        alert.addButton(withTitle: "取消")
        field.delegate = self
        field.stringValue = name
        field.placeholderString = "输入任务事项"
        field.setAccessibilityLabel("任务事项")
        field.usesSingleLineMode = true
        field.lineBreakMode = .byClipping
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let row = NSStackView(views: [field])
        menu.update()
        if dictationIndex != nil {
            row.addArrangedSubview(NSButton(title: "开始听写", target: self, action: #selector(dictate)))
        }
        hint.textColor = .secondaryLabelColor
        hint.font = .systemFont(ofSize: 12)
        let stack = NSStackView(views: [row, hint])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.frame = NSRect(x: 0, y: 0, width: 340, height: 70)
        row.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        hint.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        alert.accessoryView = stack
        alert.window.initialFirstResponder = field
    }

    // Use the item supplied by macOS, without requesting microphone access.
    var dictationIndex: Int? {
        menu.items.firstIndex { item in
            !item.isHidden && ["开始听写", "開始聽寫", "Start Dictation"].contains { item.title.hasPrefix($0) }
        }
    }

    @objc func dictate() {
        alert.window.makeFirstResponder(field)
        menu.update()
        if let index = dictationIndex, menu.items[index].isEnabled {
            menu.performActionForItem(at: index)
        } else {
            hint.stringValue = "请按听写快捷键，或在系统设置的「键盘」中开启听写。"
        }
    }

    func controlTextDidChange(_ notification: Notification) {
        let tooLong = field.stringValue.utf16.count > 100
        alert.buttons[0].isEnabled = !tooLong
        hint.stringValue = tooLong ? "任务事项最多 100 个字符，请先缩短。" : "按麦克风键、系统听写快捷键或 Typeless 快捷键输入。"
    }
}

final class Widget: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKUIDelegate {
    let panel = Panel(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
    let defaults = UserDefaults.standard
    var web: WKWebView!
    var compact = true
    var anchor = NSPoint.zero
    let editMenu = NSMenu(title: "编辑")

    func applicationWillFinishLaunching(_ notification: Notification) {
        // AppKit routes editing shortcuts to the active web or native text field.
        let main = NSMenu()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "退出专注悬浮窗", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        main.addItem(NSMenuItem())
        main.items[0].submenu = appMenu
        editMenu.addItem(withTitle: "撤销", action: NSSelectorFromString("undo:"), keyEquivalent: "z")
        editMenu.addItem(withTitle: "重做", action: NSSelectorFromString("redo:"), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        main.addItem(NSMenuItem())
        main.items[1].submenu = editMenu
        NSApp.mainMenu = main
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.title = "专注悬浮窗"
        panel.isReleasedWhenClosed = false
        let area = NSScreen.main!.visibleFrame
        anchor = NSPoint(x: area.maxX - 24, y: area.maxY - 24)
        if let saved = defaults.string(forKey: "corner") {
            anchor = NSPointFromString(saved)
        }
        resize()
        let config = WKWebViewConfiguration()
        config.userContentController.add(self, name: "widget")
        let content = panel.contentView!
        web = WidgetView(frame: content.bounds, configuration: config)
        web.setValue(false, forKey: "drawsBackground")
        web.underPageBackgroundColor = .clear
        web.autoresizingMask = [.width,.height]
        web.uiDelegate = self
        content.addSubview(web)
        let handle = Grip(frame: NSRect(x: 0, y: content.bounds.height - 44, width: 30, height: 44))
        handle.autoresizingMask = [.minYMargin]
        handle.toolTip = "拖动悬浮窗"
        content.addSubview(handle)
        let page = Bundle.main.url(forResource: "index", withExtension: "html")!
        web.loadFileURL(page, allowingReadAccessTo: page)
        focusText()
    }

    func focusText() {
        guard panel.attachedSheet == nil else { return }
        if !NSApp.isActive { NSApp.activate(ignoringOtherApps: true) }
        if !panel.isKeyWindow { panel.makeKeyAndOrderFront(nil) }
        // WebKit's child view may already own an active IME composition.
        if let view = panel.firstResponder as? NSView, view.isDescendant(of: web) { return }
        panel.makeFirstResponder(web)
    }

    func showTaskInput(_ name: String) {
        let input = TaskInput(name: name, menu: editMenu)
        input.alert.beginSheetModal(for: panel) { response in
            self.focusText()
            let script = """
            if (!document.getElementById('editor').open) return;
            const field = document.getElementById('task-name');
            if (accepted) {
                field.value = text;
                field.dispatchEvent(new Event('input', {bubbles: true}));
            }
            field.focus();
            """
            self.web.callAsyncJavaScript(script, arguments: [
                "accepted": response == .alertFirstButtonReturn,
                "text": input.field.stringValue
            ], in: nil, in: .page)
        }
        input.alert.window.makeFirstResponder(input.field)
        input.field.selectText(nil)
    }

    func resize(animated: Bool = false) {
        let screen = NSScreen.screens.first { $0.frame.insetBy(dx: -1, dy: -1).contains(anchor) } ?? NSScreen.main!
        let area = screen.visibleFrame
        let size = NSSize(width: min(compact ? 318 : 570, area.width),
                          height: min(compact ? 44 : 460, area.height))
        let right = min(area.maxX, max(area.minX + size.width, anchor.x))
        let top = min(area.maxY, max(area.minY + size.height, anchor.y))
        let frame = NSRect(x: right-size.width, y: top-size.height, width: size.width, height: size.height)
        guard animated, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            panel.setFrame(frame, display: true)
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = compact ? 0.18 : 0.26
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 0.85, 0.24, 1)
            panel.animator().setFrame(frame, display: true)
        }
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) { resize() }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let command = message.body as? String else { return }
        switch command {
        case "focusText": focusText()
        case "systemInput":
            focusText()
            web.evaluateJavaScript("document.getElementById('editor').open ? document.getElementById('task-name').value : null") { value, _ in
                if let name = value as? String, self.panel.attachedSheet == nil {
                    self.showTaskInput(name)
                }
            }
        case "expand", "fold":
            guard compact != (command == "fold") else { return }
            if compact {
                anchor = NSPoint(x: panel.frame.maxX, y: panel.frame.maxY)
            }
            compact = command == "fold"
            resize(animated: true)
        case "paste":
            if let json = NSPasteboard.general.string(forType: .string), json.utf8.count < 500000 {
                web.callAsyncJavaScript("importBoard(text)", arguments: ["text":json], in: nil, in: .page)
            } else { web.evaluateJavaScript("importBoard('')") }
        case "quit": NSApp.terminate(nil)
        default: break
        }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = NSAlert()
        alert.messageText = message
        alert.addButton(withTitle: "确定")
        alert.addButton(withTitle: "取消")
        alert.beginSheetModal(for: panel) { completionHandler($0 == .alertFirstButtonReturn) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        panel.makeKeyAndOrderFront(nil)
        return true
    }
}
let app = NSApplication.shared
let widget = Widget()
app.delegate = widget
app.setActivationPolicy(.accessory)
app.run()

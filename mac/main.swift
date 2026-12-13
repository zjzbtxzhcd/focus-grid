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

final class Widget: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKUIDelegate {
    let panel = Panel(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
    let defaults = UserDefaults.standard
    var web: WKWebView!
    var compact = true
    var anchor = NSPoint.zero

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
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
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

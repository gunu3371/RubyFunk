// The widget extension's entry point. ONE extension target (bundle id io.github.gunu3371.rubyfunk.widgets,
// iOS only) hosts both the launcher widgets and the Live Activity UI. It links RubyFunkShared and
// NOTHING else — never RubyFunkKit (Rust staticlib + presentation layer would blow the widget
// process's ~30 MB budget).
//
// These files are NOT part of the SwiftPM package (Package.swift doesn't declare a RubyFunkWidgets
// target, so `swift build` ignores the directory). They compile only in the Xcode project's
// widget-extension target.

import SwiftUI
import WidgetKit

@main
struct RubyFunkWidgetBundle: WidgetBundle {
    var body: some Widget {
        HostsWidget()
        LibraryWidget()
        RubyFunkSessionLiveActivity()
    }
}

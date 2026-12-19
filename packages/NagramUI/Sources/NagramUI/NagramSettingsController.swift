import Cocoa
import TGUIKit
import SwiftSignalKit
import TelegramContext
import TelegramTheme
import TelegramUtils
import InputDataUI
import AlertsUI
import Localization
import LoomCore
import LoomTelegram
import LoomUI
import NagramCore
import TelegramCore

struct NagramLoomChoice {
    let id: String
    let title: String
    let checked: Bool
    let apply: () -> Void
}

enum NagramLoomRowKind {
    case toggle(on: Bool, action: () -> Void)
    case choice(value: String, choices: [NagramLoomChoice])
    case link(value: String?, action: () -> Void)
    case action(value: String?, color: String, action: () -> Void)
}

struct NagramLoomRow {
    let id: String
    let title: String
    let info: String?
    let enabled: Bool
    let kind: NagramLoomRowKind

    init(id: String, title: String, info: String? = nil, enabled: Bool = true, kind: NagramLoomRowKind) {
        self.id = id
        self.title = title
        self.info = info
        self.enabled = enabled
        self.kind = kind
    }

    var valueRecord: Value {
        var fields: [String: Value] = [
            "id": .string(id),
            "title": .string(title),
            "info": .string(info ?? ""),
            "enabled": .bool(enabled),
            "value": .string(""),
            "color": .string("text"),
            "on": .bool(false),
            "choices": .list([]),
        ]
        switch kind {
        case let .toggle(on, _):
            fields["kind"] = .string("toggle")
            fields["on"] = .bool(on)
        case let .choice(value, choices):
            fields["kind"] = .string("choice")
            fields["value"] = .string(value)
            fields["choices"] = .list(choices.map { choice in
                .record([
                    "id": .string(choice.id),
                    "title": .string(choice.title),
                    "checked": .bool(choice.checked),
                ])
            })
        case let .link(value, _):
            fields["kind"] = .string("link")
            fields["value"] = .string(value ?? "")
        case let .action(value, color, _):
            fields["kind"] = .string("action")
            fields["value"] = .string(value ?? "")
            fields["color"] = .string(color)
        }
        return .record(LoomRecord(fields))
    }
}

struct NagramLoomGroup {
    let id: String
    let header: String?
    let footer: String?
    let rows: [NagramLoomRow]

    var valueRecord: Value {
        .record([
            "id": .string(id),
            "header": .string(header ?? ""),
            "footer": .string(footer ?? ""),
            "rows": .list(rows.map(\.valueRecord)),
        ])
    }
}

final class NagramSettingsLoomStore {
    private var tapHandlers: [String: () -> Void] = [:]
    private var choiceHandlers: [String: [String: () -> Void]] = [:]

    func apply(_ groups: [NagramLoomGroup]) -> Value {
        var taps: [String: () -> Void] = [:]
        var choices: [String: [String: () -> Void]] = [:]
        for group in groups {
            for row in group.rows {
                switch row.kind {
                case let .toggle(_, action):
                    taps[row.id] = action
                case let .choice(_, items):
                    var map: [String: () -> Void] = [:]
                    for item in items {
                        map[item.id] = item.apply
                    }
                    choices[row.id] = map
                case let .link(_, action):
                    taps[row.id] = action
                case let .action(_, _, action):
                    taps[row.id] = action
                }
            }
        }
        tapHandlers = taps
        choiceHandlers = choices
        return .list(groups.map(\.valueRecord))
    }

    func tap(_ id: String) {
        tapHandlers[id]?()
    }

    func pick(_ id: String, choiceId: String) {
        choiceHandlers[id]?[choiceId]?()
    }
}

func makeNagramSettingsScreen(
    context: any AccountContextProtocol,
    title: String,
    groupsSignal: Signal<[NagramLoomGroup], NoError>,
    onLoad: ((ViewController) -> Void)? = nil
) -> ViewController {
    guard let environment = (context as? LoomUIContextProviding)?.loomUI else {
        return ViewController()
    }
    let libraries = LoomLibraries([LoomTelegramLibraries.nagram])
    let store = NagramSettingsLoomStore()
    libraries.implementSource("nagram.groups") { _, _, update in
        let disposable = (groupsSignal |> deliverOnMainQueue).start(next: { groups in
            update(store.apply(groups))
        })
        return { disposable.dispose() }
    }
    libraries.implementAction("nagram.tap") { args, _ in
        guard let id = args.first?.asString else { return }
        store.tap(id)
    }
    libraries.implementAction("nagram.pick") { args, _ in
        guard args.count >= 2, let id = args[0].asString, let choiceId = args[1].asString else { return }
        store.pick(id, choiceId: choiceId)
    }
    guard let controller = LoomScreens.make(
        .bundled(id: "nagram.settings", bundle: .module),
        environment: environment,
        account: context,
        title: title,
        libraries: libraries
    ) else {
        return ViewController()
    }
    onLoad?(controller)
    return controller
}

private final class Arguments {
    let context: any AccountContextProtocol
    let window: () -> Window
    let push: (ViewController) -> Void
    let changed: (Bool) -> Void

    init(context: any AccountContextProtocol, window: @escaping () -> Window, push: @escaping (ViewController) -> Void, changed: @escaping (Bool) -> Void) {
        self.context = context
        self.window = window
        self.push = push
        self.changed = changed
    }

    var actionContext: NagramActionContext {
        return NagramActionContext(context: context, window: window(), push: push)
    }
}

private func splitGroups(_ rows: [NagramRow]) -> [[NagramRow]] {
    var result: [[NagramRow]] = []
    var current: [NagramRow] = []
    for row in rows where row.isVisible {
        if case .header = row, !current.isEmpty {
            result.append(current)
            current = []
        }
        current.append(row)
        if case .footer = row {
            result.append(current)
            current = []
        }
    }
    if !current.isEmpty {
        result.append(current)
    }
    return result
}

private func valueTitle<T: Equatable>(_ choices: [NagramChoice<T>], _ value: T) -> String {
    return choices.first(where: { $0.value == value })?.title ?? "\(value)"
}

private func buildGroups(_ section: NagramSection, arguments: Arguments, isPremium: Bool) -> [NagramLoomGroup] {
    var result: [NagramLoomGroup] = []
    for (groupIndex, group) in splitGroups(section.rows()).enumerated() {
        var header: String?
        var footer: String?
        var items: [NagramLoomRow] = []
        for (rowIndex, row) in group.enumerated() {
            let restartSuffix = row.requiresRestart ? " · " + nagramString("lng_nagram_restart_required") : ""
            switch row {
            case let .header(text):
                header = text
            case let .footer(text):
                footer = text
            case let .toggle(option, _, info, _, enabled, premiumOnly):
                let isEnabled = (enabled?() ?? true) && (!premiumOnly || isPremium)
                let baseInfo = (premiumOnly && !isPremium) ? (info ?? nagramString("lng_nagram_premium_required")) : info
                let desc = baseInfo.map { $0 + restartSuffix } ?? (restartSuffix.isEmpty ? nil : nagramString("lng_nagram_restart_required"))
                let isOn = (!premiumOnly || isPremium) && option.value
                items.append(NagramLoomRow(id: option.key, title: row.title ?? "", info: desc, enabled: isEnabled, kind: .toggle(on: isOn, action: {
                    if premiumOnly && !arguments.context.isPremium {
                        return
                    }
                    option.set(!option.value)
                    arguments.changed(option.flags.contains(.requiresRestart))
                })))
            case let .choice(option, _, choices, info, _):
                let current = option.value
                let desc = info.map { $0 + restartSuffix } ?? (restartSuffix.isEmpty ? nil : nagramString("lng_nagram_restart_required"))
                let loomChoices = choices.enumerated().map { idx, choice in
                    NagramLoomChoice(id: "\(idx)", title: choice.title, checked: choice.value == current, apply: {
                        option.set(choice.value)
                        arguments.changed(option.flags.contains(.requiresRestart))
                    })
                }
                items.append(NagramLoomRow(id: option.key, title: row.title ?? "", info: desc, kind: .choice(value: valueTitle(choices, current), choices: loomChoices)))
            case let .stringChoice(option, _, choices, info, _):
                let current = option.value
                let loomChoices = choices.enumerated().map { idx, choice in
                    NagramLoomChoice(id: "\(idx)", title: choice.title, checked: choice.value == current, apply: {
                        option.set(choice.value)
                        arguments.changed(option.flags.contains(.requiresRestart))
                    })
                }
                items.append(NagramLoomRow(id: option.key, title: row.title ?? "", info: info, kind: .choice(value: valueTitle(choices, current), choices: loomChoices)))
            case let .text(option, _, placeholder, info, validate, _):
                let current = option.value
                let shown = current.isEmpty ? nagramString("lng_nagram_external_url_default") : current
                items.append(NagramLoomRow(id: option.key, title: row.title ?? "", info: info, kind: .link(value: shown, action: {
                    let controller = NagramTextInputController(context: arguments.context, title: row.title ?? "", value: option.value, placeholder: placeholder, validate: validate, save: { value in
                        option.set(value)
                        arguments.changed(option.flags.contains(.requiresRestart))
                    })
                    showModal(with: controller, for: arguments.window())
                })))
            case let .boundToggle(id, title, info, get, set, _):
                items.append(NagramLoomRow(id: id, title: title, info: info, kind: .toggle(on: get(), action: {
                    set(!get())
                    arguments.changed(false)
                })))
            case let .boundChoice(id, title, choices, get, set, _):
                let current = get()
                let loomChoices = choices.enumerated().map { idx, choice in
                    NagramLoomChoice(id: "\(idx)", title: choice.title, checked: choice.value == current, apply: {
                        set(choice.value)
                        arguments.changed(false)
                    })
                }
                items.append(NagramLoomRow(id: id, title: title, kind: .choice(value: valueTitle(choices, current), choices: loomChoices)))
            case let .boundText(id, title, placeholder, info, get, set, validate, limit, _):
                let current = get()
                let shown = current.isEmpty ? nagramString("lng_nagram_external_url_default") : current.replacingOccurrences(of: "\n", with: ", ")
                let truncated = shown.count > 40 ? String(shown.prefix(40)) + "…" : shown
                items.append(NagramLoomRow(id: id, title: title, info: info, kind: .link(value: truncated, action: {
                    let controller = NagramTextInputController(context: arguments.context, title: title, value: get(), placeholder: placeholder, validate: validate, multiline: true, limit: limit, save: { value in
                        set(value)
                        arguments.changed(false)
                    })
                    showModal(with: controller, for: arguments.window())
                })))
            case let .page(title, value, info, _, open):
                items.append(NagramLoomRow(id: "page_\(groupIndex)_\(rowIndex)", title: title, info: info, kind: .link(value: value?(), action: {
                    arguments.push(open(arguments.actionContext))
                })))
            case let .action(title, value, info, destructive, _, run):
                items.append(NagramLoomRow(id: "action_\(groupIndex)_\(rowIndex)", title: title, info: info, kind: .action(value: value?(), color: destructive ? "red" : "accent", action: {
                    run(arguments.actionContext)
                })))
            }
        }
        result.append(NagramLoomGroup(id: "g_\(groupIndex)", header: header, footer: footer, rows: items))
    }
    return result
}

public func NagramSettingsController(context: any AccountContextProtocol, section: NagramSection, highlight: String? = nil) -> ViewController {
    NagramSettings.shared.currentAccount = context.peerId.toInt64()
    var getController: (() -> ViewController?)? = nil
    let window: () -> Window = {
        return bestWindow(context, getController?())
    }
    let arguments = Arguments(context: context, window: window, push: { controller in
        nagramPush(controller, from: getController?(), context: context)
    }, changed: { requiresRestart in
        if requiresRestart {
            nagramAskRelaunch(window: window())
        }
    })
    let premiumSignal = context.engine.data.subscribe(TelegramEngine.EngineData.Item.Peer.Peer(id: context.peerId))
        |> map { $0?.isPremium ?? false }
        |> distinctUntilChanged
    let signal: Signal<[NagramLoomGroup], NoError> = combineLatest(NagramSettings.shared.revisions, languageSignal, premiumSignal) |> map { _, _, isPremium in
        return buildGroups(section, arguments: arguments, isPremium: isPremium)
    }
    let controller = makeNagramSettingsScreen(context: context, title: section.title, groupsSignal: signal)
    getController = { [weak controller] in
        return controller
    }
    return controller
}

public func nagramAskRelaunch(window: Window) {
    verifyAlert(for: window, header: nagramString("lng_nagram_settings"), information: nagramString("lng_nagram_restart_confirm"), ok: nagramString("lng_nagram_restart_now"), successHandler: { _ in
        nagramRelaunch()
    })
}

public func nagramRelaunch() {
    let path = Bundle.main.bundlePath
    let process = Process()
    process.launchPath = "/bin/sh"
    process.arguments = ["-c", "sleep 1; /usr/bin/open -n \"$0\"", path]
    process.launch()
    NSApp.terminate(nil)
}

func nagramPush(_ controller: ViewController, from source: ViewController?, context: any AccountContextProtocol) {
    if let navigation = source?.navigationController {
        navigation.push(controller)
    } else {
        context.bindings.rootNavigation().push(controller)
    }
}

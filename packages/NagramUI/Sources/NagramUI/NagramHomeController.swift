import Cocoa
import TGUIKit
import SwiftSignalKit
import TelegramContext
import TelegramTheme
import TelegramUtils
import InputDataUI
import NagramCore
import Localization

public var nagramAppVersion: String {
    let info = Bundle.main.infoDictionary
    return "\(info?["CFBundleShortVersionString"] ?? "1") (\(info?["CFBundleVersion"] ?? "0"))"
}

public let nagramSourceCodeUrl = "https://github.com/NextAlone/Nagram-macOS"

private func homeGroups(_ sections: [NagramSection], open: @escaping (NagramSection) -> Void) -> [NagramLoomGroup] {
    let sourceGroup = NagramLoomGroup(
        id: "source",
        header: nil,
        footer: nil,
        rows: [
            NagramLoomRow(id: "source", title: nagramString("lng_nagram_source_code"), kind: .action(value: nagramAppVersion, color: "accent", action: {
                if let url = URL(string: nagramSourceCodeUrl) {
                    NSWorkspace.shared.open(url)
                }
            })),
        ]
    )
    let visible = sections.filter { !$0.rows().isEmpty }
    let sectionRows = visible.map { section in
        NagramLoomRow(id: "section_\(section.id)", title: section.title, kind: .link(value: nil, action: {
            open(section)
        }))
    }
    let sectionsGroup = NagramLoomGroup(
        id: "sections",
        header: nil,
        footer: nagramString("lng_nagram_settings_note"),
        rows: sectionRows
    )
    return [sourceGroup, sectionsGroup]
}

public func NagramHomeController(context: any AccountContextProtocol) -> ViewController {
    let sections = nagramSections()
    var getController: (() -> ViewController?)? = nil
    let open: (NagramSection) -> Void = { section in
        nagramPush(NagramSettingsController(context: context, section: section), from: getController?(), context: context)
    }
    let signal: Signal<[NagramLoomGroup], NoError> = languageSignal |> map { _ in
        return homeGroups(sections, open: open)
    }
    let controller = makeNagramSettingsScreen(context: context, title: nagramString("lng_nagram_settings"), groupsSignal: signal)
    getController = { [weak controller] in
        return controller
    }
    return controller
}

public func NagramOpenSettingsLink(context: any AccountContextProtocol, sectionId: String?, row: String?) -> Bool {
    let sections = nagramSections()
    guard let sectionId = sectionId, !sectionId.isEmpty else {
        context.bindings.rootNavigation().push(NagramHomeController(context: context))
        return true
    }
    guard let section = sections.first(where: { $0.id == sectionId }) else {
        return false
    }
    let highlight = row.flatMap { row in
        section.rows().compactMap { $0.searchKey }.first(where: { $0 == "nagram.\(row)" || $0 == row })
    }
    context.bindings.rootNavigation().push(NagramSettingsController(context: context, section: section, highlight: highlight))
    return true
}

private let languageBinding = MetaDisposable()

public func nagramBindLanguage() {
    languageBinding.set(languageSignal.start(next: { language in
        nagramSetLanguageCodes([language.primaryLanguage.languageCode, language.languageCode])
    }))
}

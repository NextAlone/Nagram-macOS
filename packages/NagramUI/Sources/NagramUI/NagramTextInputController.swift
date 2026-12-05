import Cocoa
import TGUIKit
import SwiftSignalKit
import TelegramContext
import TelegramTheme
import InputDataUI
import LoomCore
import LoomTelegram
import LoomUI
import NagramCore

public func NagramTextInputController(
    context: any AccountContextProtocol,
    title: String,
    value: String,
    placeholder: String,
    validate: ((String) -> String?)?,
    multiline: Bool = false,
    secure: Bool = false,
    limit: Int32 = 1024,
    save: @escaping (String) -> Void
) -> ModalViewController {
    guard let environment = (context as? LoomUIContextProviding)?.loomUI else {
        return ModalViewController(frame: NSMakeRect(0, 0, 340, 200))
    }
    let errorValue = ValuePromise<String>("", ignoreRepeated: false)
    let libraries = LoomLibraries([LoomTelegramLibraries.nagram])
    var closeModal: (() -> Void)?

    libraries.implementSource("nagram.modalError") { _, _, update in
        let disposable = (errorValue.get() |> deliverOnMainQueue).start(next: { message in
            update(.string(message))
        })
        return { disposable.dispose() }
    }
    libraries.implementAction("nagram.submit") { args, _ in
        let raw = args.first?.asString ?? ""
        let text = multiline ? raw.trimmingCharacters(in: .whitespacesAndNewlines) : raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\n", with: " ")
        if let validate, let error = validate(text) {
            errorValue.set(error)
            return
        }
        save(text)
        closeModal?()
    }

    let modal = LoomScreens.make(
        .bundled(id: "nagram.textinput", bundle: .module),
        environment: environment,
        account: context,
        title: title,
        buttonTitle: nagramString("lng_nagram_text_save"),
        state: [
            "text": .string(value),
            "placeholder": .string(placeholder),
            "secure": .bool(secure),
            "limit": .int(Int(limit)),
        ],
        libraries: libraries
    ) as? ModalViewController ?? ModalViewController(frame: NSMakeRect(0, 0, 340, 200))
    closeModal = { [weak modal] in
        modal?.close()
    }
    return modal
}

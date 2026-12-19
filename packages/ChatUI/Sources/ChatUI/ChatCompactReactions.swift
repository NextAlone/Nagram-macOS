import Cocoa
import AlertsUI
import AppAnalytics
import ChatHistoryModel
import ChatModeTypes
import Localization
import MessageUtils
import Postbox
import PremiumUI
import StarsUI
import TelegramContext
import Reactions
import TelegramCore
import TelegramTheme
import TGUIKit
import NagramCore

protocol ChatReactionsRow: AnyObject {
    var reactionsLayout: ChatReactionsLayout? { get }
}

enum ChatCompactReactions {
    static func layout(_ message: Message, entry: ChatHistoryEntry, interaction chatInteraction: ChatInteraction, presentation: TelegramPresentationTheme,
                       isIncoming: Bool, isList: Bool, isOutOfBounds: Bool = false, stateOverlayTextColor: NSColor? = nil, canApply: @escaping () -> Bool) -> ChatReactionsLayout? {
        // MARK: NAGRAM
        if NagramOptions.hideReactions.value {
            return nil
        }
        if let peer = chatInteraction.peer {
            if peer.isUser || peer.isBot || peer.isSecretChat, NagramOptions.hidePrivateReactions.value {
                return nil
            }
            if peer.isGroup || peer.isSupergroup, NagramOptions.hideGroupReactions.value {
                return nil
            }
            if peer.isChannel, NagramOptions.hideChannelReactions.value {
                return nil
            }
        }
        let context = chatInteraction.interactionContext
        guard !message.isScheduledMessage,
              !chatInteraction.isLogInteraction, !entry.isFakeMessage, !chatInteraction.isPeerSavedMessages,
              let reactions = message.effectiveReactions(context.peerId, isTags: context.peerId == chatInteraction.peerId),
              !reactions.reactions.isEmpty, let available = context.reactions.available else { return nil }
        let currentTag: MessageReaction.Reaction?
        if case let .customTag(buffer, _) = chatInteraction.presentation.searchMode.tag {
            currentTag = ReactionsMessageAttribute.reactionFromMessageTag(tag: buffer)
        } else {
            currentTag = nil
        }
        let permission = ChatHistoryRowActions.reactionPermission(for: message, interaction: chatInteraction)
        let reactionMessageAction = ChatHistoryRowActions.reactionMessageAction(for: message.id, interaction: chatInteraction, canApplyReaction: { canApply() && permission() })
        let origin = message.containsSecretMedia ? Analytics.shared.unresolvedContext() : chatInteraction.captureAnalyticsContext(sourcePeerId: message.id.peerId)
        return ChatReactionsLayout(context: context, message: message, available: available, peerAllowed: chatInteraction.presentation.allowedReactions,
                                   savedMessageTags: entry.additionalData.savedMessageTags, engine: context.reactions, theme: presentation,
                                   renderType: isList ? .list : .bubble, currentTag: currentTag, isIncoming: isIncoming, isOutOfBounds: isOutOfBounds,
                                   hasWallpaper: presentation.hasWallpaper,
                                   stateOverlayTextColor: stateOverlayTextColor ?? (isList ? presentation.colors.grayText : presentation.chat.grayText(isIncoming, true)),
                                   canSendReactions: permission, sendStars: {
            reactionMessageAction { current in
                // MARK: NAGRAM
                if NagramOptions.shouldConfirmStarsReaction(isPremium: context.isPremium) {
                    verifyAlert(for: context.window, information: NagramOptions.confirmStarsReactionText(count: 1), successHandler: { _ in
                        context.reactions.sendStarsReaction(current.id, count: 1)
                    })
                    return
                }
                context.reactions.sendStarsReaction(current.id, count: 1)
            }
        }, openInfo: { peerId in
            ChatHistoryUIHooks.shared.pushReactionPeerInfoObserved(context.bindings.rootNavigation(), context, peerId, message.id, analyticsContext: origin)
        }, runEffect: { [weak chatInteraction] value, isLarge in
            chatInteraction?.runReactionEffect(value, message.id, isLarge)
        }, tagAction: { [weak chatInteraction] reaction in
            if !context.isPremium {
                let origin = Analytics.shared.captureContext(engine: context.engine, peerId: message.id.peerId, inherited: origin)
                let presentation = origin.beginPresentation()
                defer { presentation.end() }
                prem(with: PremiumBoardingController(context: context, source: .saved_tags, openFeatures: true, analyticsContext: origin), for: context.window)
            } else {
                chatInteraction?.setLocationTag(.customTag(ReactionsMessageAttribute.messageTag(reaction: reaction), nil))
            }
        }, starReact: {
            reactionMessageAction { current in
                if let controller = Star_ReactionsController(context: context, source: .message(.init(current))) {
                    showModal(with: controller, for: context.window)
                }
            }
        }, reactionsDisabled: { [weak chatInteraction] in
            chatInteraction?.showRestrictionToast(L.chat.sendReactionRestricted)
        }, analyticsContext: origin, isReadOnly: chatInteraction.mode == .preview)
    }
}

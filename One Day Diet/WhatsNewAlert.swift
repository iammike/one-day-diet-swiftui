//
//  WhatsNewAlert.swift
//  One Day Diet
//
//  Created by Michael Collins on 1/9/24.
//

import SwiftUI

struct WhatsNewAlert {
    private let currentVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown"

    static let items: [(emoji: String, text: String)] = [
        ("📱", "Turn your phone sideways: One Day Diet now works in landscape, with a wider list."),
        ("📖", "iPhone Duo support: One Day Diet fits both the cover screen and the open screen."),
        ("📅", "Use the arrows beside the date to change days, or tap the date to pick one."),
        ("👈👉", "Swipe left or right anywhere on the page to change days.")
    ]

    var versionTitle: String { "What's New in \(currentVersion)?" }

    func shouldShowAlert() -> Bool {
        let defaults = UserDefaults.standard
        let lastVersionPromptedForReview = defaults.string(forKey: UserDefaultsKeys.lastVersionPromptedForReview)

        if lastVersionPromptedForReview != currentVersion {
            defaults.set(currentVersion, forKey: UserDefaultsKeys.lastVersionPromptedForReview)
            return true
        }
        return false
    }
}

struct WhatsNewView: View {
    let title: String
    var dismissAction: () -> Void
    @State private var headerHeight: CGFloat = 0
    @State private var itemsHeight: CGFloat = 0

    var body: some View {
        // A plain header instead of a NavigationStack, so the view has a natural height and the sheet or
        // centered card can fit it rather than filling the screen. The header stays put and the items
        // scroll when they don't fit, such as at the largest text sizes.
        VStack(spacing: 0) {
            ZStack {
                Text(title)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 80)
                HStack {
                    Spacer()
                    Button("Done") { dismissAction() }
                        .fontWeight(.semibold)
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                }
            }
            .padding([.horizontal, .top])
            .padding(.bottom, 20)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(WhatsNewAlert.items, id: \.text) { item in
                        HStack(alignment: .top, spacing: 14) {
                            Text(item.emoji)
                                .font(.title2)
                                .frame(width: 56, alignment: .center)
                            Text(item.text)
                                .font(.body)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                .padding(.bottom, 24)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { itemsHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            // No taller than the items, so the card and sheet hug the content when it fits
            .frame(maxHeight: itemsHeight > 0 ? itemsHeight : nil)
        }
        .presentationDetents(itemsHeight > 0 ? [.height(headerHeight + itemsHeight)] : [.medium])
    }
}

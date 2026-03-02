//
//  CVTheme.swift
//  CareVia
//
//  Created by Marco Castro on 2/24/26.
//


import SwiftUI

enum CVTheme {
    static let primary = Color(red: 0.33, green: 0.70, blue: 0.91)
    static let primaryDark = Color(red: 0.24, green: 0.61, blue: 0.85)
    static let primaryDeep = Color(red: 0.12, green: 0.47, blue: 0.74)
    static let background = Color(red: 0.95, green: 0.97, blue: 1.0)
    static let backgroundAlt = Color(red: 0.91, green: 0.95, blue: 0.99)
    static let card = Color.white
    static let cardBlue = Color(red: 0.96, green: 0.985, blue: 1.0)
    static let border = Color(red: 0.75, green: 0.86, blue: 0.95)
    static let text = Color(red: 0.16, green: 0.20, blue: 0.25)
    static let secondaryText = Color(red: 0.45, green: 0.52, blue: 0.60)
    static let success = Color(red: 0.20, green: 0.64, blue: 0.44)
    static let warning = Color(red: 0.88, green: 0.35, blue: 0.35)

    static let pageGradient = LinearGradient(
        colors: [CVTheme.backgroundAlt, CVTheme.background, Color.white],
        startPoint: .top,
        endPoint: .bottom
    )

    static let heroGradient = LinearGradient(
        colors: [CVTheme.primary.opacity(0.34), CVTheme.primaryDark.opacity(0.22), Color.clear],
        startPoint: .top,
        endPoint: .bottom
    )
}

struct CVCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(16)
            .background(
                LinearGradient(
                    colors: [CVTheme.card, CVTheme.cardBlue],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(CVTheme.border.opacity(0.55), lineWidth: 1)
            )
            .shadow(color: CVTheme.primaryDark.opacity(0.12), radius: 14, x: 0, y: 9)
    }
}

struct CVPrimaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .foregroundStyle(.white)
            .background(
                LinearGradient(
                    colors: [CVTheme.primary, CVTheme.primaryDark, CVTheme.primaryDeep],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.white.opacity(0.35), lineWidth: 1)
            )
            .shadow(color: CVTheme.primaryDark.opacity(0.25), radius: 12, x: 0, y: 8)
        }
    }
}

struct CVSecondaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .foregroundStyle(CVTheme.primaryDeep)
                .background(CVTheme.cardBlue)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(CVTheme.border.opacity(0.9), lineWidth: 1.2)
                )
        }
    }
}

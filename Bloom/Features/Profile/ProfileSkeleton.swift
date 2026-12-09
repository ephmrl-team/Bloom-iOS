//
//  ProfileSkeleton.swift
//  Bloom
//

import SkulletX
import SwiftUI

/// Loading stand-in for the profile: the same header and card stack the real screen shows.
struct ProfileSkeleton: View {
    let isMe: Bool

    private static var cardStyle: SkeletonStyle {
        var style = SkeletonStyle()
        style.radius = Theme.radius.xl
        return style
    }

    private static var textStyle: SkeletonStyle {
        var style = SkeletonStyle()
        style.radius = 6
        return style
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.spacing.xxl) {
                header
                detailsCard
                linksCard
                if !isMe {
                    blockCard
                }
            }
            .padding(.horizontal, Theme.spacing.lg)
            .padding(.top, -Theme.profileHeader.avatarOverlap)
            .padding(.bottom, Theme.spacing.xxxl)
        }
        .scrollClipDisabled()
        .scrollIndicators(.hidden)
        .scrollEdgeEffectHidden(true, for: .all)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private var header: some View {
        VStack(spacing: Theme.spacing.xxl) {
            VStack(spacing: Theme.spacing.lg) {
                SkeletonBar(
                    width: Theme.profileHeader.avatarSize,
                    height: Theme.profileHeader.avatarSize,
                    style: Self.cardStyle,
                    isCircular: true
                )

                VStack(spacing: Theme.spacing.micro) {
                    SkeletonBar(
                        width: 150,
                        height: Theme.profileHeader.nameFontSize,
                        style: Self.textStyle
                    )
                    SkeletonBar(width: 190, height: 16, style: Self.textStyle)
                }
            }

            if !isMe {
                actions
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var actions: some View {
        HStack(spacing: 0) {
            ForEach(0 ..< 3, id: \.self) { _ in
                VStack(spacing: Theme.spacing.micro) {
                    SkeletonBar(
                        width: Theme.profileHeader.actionSize,
                        height: Theme.profileHeader.actionSize,
                        style: Self.cardStyle,
                        isCircular: true
                    )
                    SkeletonBar(width: 44, height: 14, style: Self.textStyle)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var detailsCard: some View {
        VStack(spacing: 0) {
            detailRow
            divider
            detailRow
        }
        .frame(maxWidth: .infinity)
        .background(Theme.colors.profileCard, in: cardShape)
    }

    private var detailRow: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.micro) {
            SkeletonBar(width: 70, height: 14, style: Self.textStyle)
            SkeletonBar(height: 17, style: Self.textStyle)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Theme.spacing.md)
        .padding(.horizontal, Theme.spacing.lg)
    }

    private var linksCard: some View {
        VStack(spacing: 0) {
            linkRow
            divider
            linkRow
        }
        .frame(maxWidth: .infinity)
        .background(Theme.colors.profileCard, in: cardShape)
    }

    private var linkRow: some View {
        HStack(spacing: 0) {
            SkeletonBar(width: 100, height: 17, style: Self.textStyle)
            Spacer(minLength: Theme.spacing.md)
            SkeletonBar(width: 80, height: 17, style: Self.textStyle)
        }
        .padding(.vertical, Theme.spacing.md)
        .padding(.horizontal, Theme.spacing.lg)
        .frame(minHeight: 52)
    }

    private var blockCard: some View {
        HStack(spacing: 0) {
            SkeletonBar(width: 100, height: 17, style: Self.textStyle)
            Spacer(minLength: Theme.spacing.md)
        }
        .padding(.vertical, Theme.spacing.md)
        .padding(.horizontal, Theme.spacing.lg)
        .frame(minHeight: 52)
        .background(Theme.colors.profileCard, in: cardShape)
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.colors.border)
            .frame(height: 1)
    }

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous)
    }
}

#Preview {
    ProfileSkeleton(isMe: false)
}

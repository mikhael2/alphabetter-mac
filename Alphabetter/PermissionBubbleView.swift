import AppKit
import SwiftUI

enum PermissionBubbleTailSide {
    case leading
    case trailing
    case none
}

struct PermissionBubbleShape: Shape {
    var tailSide: PermissionBubbleTailSide
    var cornerRadius: CGFloat = 16
    var tailWidth: CGFloat = 12
    var tailHeight: CGFloat = 22

    func path(in rect: CGRect) -> Path {
        let leadingInset = tailSide == .leading ? tailWidth : 0
        let trailingInset = tailSide == .trailing ? tailWidth : 0
        let box = CGRect(
            x: rect.minX + leadingInset,
            y: rect.minY,
            width: max(rect.width - leadingInset - trailingInset, cornerRadius * 2),
            height: max(rect.height, cornerRadius * 2)
        )
        let r = min(cornerRadius, min(box.width, box.height) / 2)
        let midY = min(max(box.midY, box.minY + r + tailHeight / 2), box.maxY - r - tailHeight / 2)

        var path = Path()
        path.move(to: CGPoint(x: box.minX + r, y: box.minY))
        path.addLine(to: CGPoint(x: box.maxX - r, y: box.minY))
        path.addArc(
            center: CGPoint(x: box.maxX - r, y: box.minY + r),
            radius: r,
            startAngle: .degrees(-90),
            endAngle: .degrees(0),
            clockwise: false
        )

        if tailSide == .trailing {
            path.addLine(to: CGPoint(x: box.maxX, y: midY - tailHeight / 2))
            path.addQuadCurve(
                to: CGPoint(x: rect.maxX, y: midY),
                control: CGPoint(x: box.maxX + tailWidth * 0.45, y: midY - tailHeight * 0.12)
            )
            path.addQuadCurve(
                to: CGPoint(x: box.maxX, y: midY + tailHeight / 2),
                control: CGPoint(x: box.maxX + tailWidth * 0.45, y: midY + tailHeight * 0.12)
            )
        }

        path.addLine(to: CGPoint(x: box.maxX, y: box.maxY - r))
        path.addArc(
            center: CGPoint(x: box.maxX - r, y: box.maxY - r),
            radius: r,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: box.minX + r, y: box.maxY))
        path.addArc(
            center: CGPoint(x: box.minX + r, y: box.maxY - r),
            radius: r,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )

        if tailSide == .leading {
            path.addLine(to: CGPoint(x: box.minX, y: midY + tailHeight / 2))
            path.addQuadCurve(
                to: CGPoint(x: rect.minX, y: midY),
                control: CGPoint(x: box.minX - tailWidth * 0.45, y: midY + tailHeight * 0.12)
            )
            path.addQuadCurve(
                to: CGPoint(x: box.minX, y: midY - tailHeight / 2),
                control: CGPoint(x: box.minX - tailWidth * 0.45, y: midY - tailHeight * 0.12)
            )
        }

        path.addLine(to: CGPoint(x: box.minX, y: box.minY + r))
        path.addArc(
            center: CGPoint(x: box.minX + r, y: box.minY + r),
            radius: r,
            startAngle: .degrees(180),
            endAngle: .degrees(270),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

struct PermissionBubbleView: View {
    let controller: PermissionGuideController

    private let bubbleWidth: CGFloat = 340
    private let tailWidth: CGFloat = 12

    var body: some View {
        let step = controller.currentStep
        let tailSide = controller.tailSide

        VStack(alignment: .leading, spacing: 10) {
            if controller.isShowingCompletion {
                completionContent
            } else {
                headerRow(step: step)
                instructionBlock(step: step)
                wireframePreview(for: step.kind)
                footerRow(step: step)
            }
        }
        .padding(14)
        .frame(width: bubbleWidth, alignment: .leading)
        .padding(.leading, tailSide == .leading ? tailWidth : 0)
        .padding(.trailing, tailSide == .trailing ? tailWidth : 0)
        .background {
            let shape = PermissionBubbleShape(tailSide: tailSide, tailWidth: tailWidth)
            shape
                .fill(.regularMaterial)
                .overlay {
                    shape.stroke(Color.primary.opacity(0.16), lineWidth: 1)
                }
        }
        .shadow(color: .black.opacity(0.28), radius: 14, y: 6)
        .padding(12)
    }

    private var completionContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 28, height: 28)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text("You're all set!")
                            .font(.system(size: 13, weight: .semibold))
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.green)
                    }
                    Text("Alphabetter is ready to use.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    controller.dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Close")
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 5) {
                    pill("Right ⌥")
                    Text("+")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    pill("Letter")
                    Text("Type & cycle IPA")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 5) {
                    pill("Right ⌥")
                    Text("+")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    pill("Space")
                    Text("Open palette")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.black.opacity(0.18))
                    .overlay {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75)
                    }
            }

            HStack {
                Spacer()
                Button("Done") {
                    controller.dismiss()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
    }

    private func headerRow(step: PermissionGuideStep) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 28, height: 28)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

            VStack(alignment: .leading, spacing: 1) {
                Text("Alphabetter Setup")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.primary)
                Text("Step \(controller.currentStepIndex + 1) of \(controller.steps.count)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                controller.dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Dismiss setup guide")
        }
    }

    @ViewBuilder
    private func instructionBlock(step: PermissionGuideStep) -> some View {
        switch step.kind {
        case .openProtectionPane:
            VStack(alignment: .leading, spacing: 6) {
                inlineLine("In", pill("System & App Protection Override"))
                inlineLine("Click", pill("+"), suffix: "and add Alphabetter.app")
            }

        case .chooseOverrideScope:
            VStack(alignment: .leading, spacing: 6) {
                inlineLine("Click", pill("Override System Protections"))
                Text("Allows typing IPA in any app.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

        case .confirmProtectionRows:
            VStack(alignment: .leading, spacing: 6) {
                inlineLine("Click", pill("OK", tint: .red), suffix: "in each section")
                inlineLine("Then click", pill("Allow System & App Protection Override", tint: .red))
                Text("macOS shows this generic warning for all keyboard utilities. Alphabetter stays 100% local.")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

        case .toggleAccessibility(let paneName):
            VStack(alignment: .leading, spacing: 6) {
                inlineLine("In", pill(paneName))
                inlineLine("Toggle", pill("Alphabetter"), suffix: "On (or add via +)")
            }

        case .toggleInputMonitoring:
            VStack(alignment: .leading, spacing: 6) {
                inlineLine("In", pill("Input Monitoring"))
                inlineLine("Toggle", pill("Alphabetter"), suffix: "On so Right Option is detected")
                Text("Click Quit & Reopen if macOS prompts you.")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func inlineLine(_ prefix: String, _ pillView: some View, suffix: String? = nil) -> some View {
        HStack(spacing: 5) {
            Text(prefix)
                .font(.system(size: 12.5, weight: .medium))
            pillView
            if let suffix {
                Text(suffix)
                    .font(.system(size: 12.5, weight: .medium))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func pill(_ title: String, tint: Color? = nil) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(tint ?? .primary)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill((tint ?? Color.primary).opacity(tint == nil ? 0.12 : 0.16))
                    .overlay {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .strokeBorder((tint ?? Color.primary).opacity(tint == nil ? 0.22 : 0.45), lineWidth: 0.75)
                    }
            }
    }

    @ViewBuilder
    private func wireframePreview(for kind: PermissionGuideStep.Kind) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Circle().fill(Color.red.opacity(0.85)).frame(width: 7, height: 7)
                Circle().fill(Color.yellow.opacity(0.85)).frame(width: 7, height: 7)
                Circle().fill(Color.green.opacity(0.85)).frame(width: 7, height: 7)
                Spacer()
            }

            switch kind {
            case .openProtectionPane:
                HStack(spacing: 8) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 16, height: 16)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    Text("Alphabetter.app")
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                    skeletonBar(width: 26, height: 10, cornerRadius: 5)
                }
                .padding(.vertical, 2)

                HStack(spacing: 6) {
                    Text("+")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.red)
                        .frame(width: 20, height: 16)
                        .background(highlightOutline(cornerRadius: 4))
                    Text("−")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 16)
                    Spacer()
                }

            case .chooseOverrideScope:
                skeletonBar(width: 210, height: 6)
                skeletonBar(width: 165, height: 6)
                HStack(spacing: 8) {
                    Text("Override System Protections")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(highlightOutline(cornerRadius: 5))
                    Text("Choose Apps")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(Color.primary.opacity(0.06))
                        )
                }
                .padding(.top, 2)

            case .confirmProtectionRows:
                ForEach(0..<3, id: \.self) { idx in
                    HStack(spacing: 8) {
                        skeletonBar(width: [175, 130, 155][idx], height: 5)
                        Spacer()
                        Text("Undo")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(Color.primary.opacity(0.09))
                            )
                    }
                }
                Text("Allow System & App Protection Override")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.red)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(highlightOutline(cornerRadius: 5))
                    .padding(.top, 2)

            case .toggleAccessibility, .toggleInputMonitoring:
                HStack(spacing: 8) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 18, height: 18)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    Text("Alphabetter")
                        .font(.system(size: 11.5, weight: .medium))
                    Spacer()
                    ZStack(alignment: .trailing) {
                        Capsule()
                            .fill(Color.accentColor)
                            .frame(width: 28, height: 16)
                        Circle()
                            .fill(.white)
                            .frame(width: 12, height: 12)
                            .padding(.trailing, 2)
                    }
                    .padding(2)
                    .background(highlightOutline(cornerRadius: 10))
                }
                .padding(.vertical, 2)
            }
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.black.opacity(0.18))
                .overlay {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75)
                }
        }
    }

    private func skeletonBar(width: CGFloat, height: CGFloat, cornerRadius: CGFloat = 3) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Color.primary.opacity(0.22))
            .frame(width: width, height: height)
    }

    private func highlightOutline(cornerRadius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Color.red.opacity(0.12))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.red.opacity(0.75), lineWidth: 1)
            }
    }

    private func footerRow(step: PermissionGuideStep) -> some View {
        HStack(spacing: 6) {
            Button(step.openButtonTitle) {
                controller.openSettings(for: step)
            }
            .controlSize(.small)

            Spacer()

            if controller.steps.count > 1 {
                Button {
                    controller.previousStep()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10, weight: .semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(controller.currentStepIndex == 0)

                Button {
                    controller.nextStep()
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(controller.currentStepIndex >= controller.steps.count - 1)
            }
        }
    }
}

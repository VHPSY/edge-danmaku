import CoreGraphics
import Foundation

struct ScheduledDanmakuItem: Equatable, Sendable {
    let segment: DisplaySegment
    let displayText: String
    let lane: Int
    let startTime: TimeInterval
    let duration: TimeInterval
    let estimatedWidth: CGFloat
}

enum TickerText {
    static func singleLine(_ text: String) -> String {
        text
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}

enum PlaybackDensity: String, CaseIterable, Sendable, Equatable {
    case calm
    case standard
    case dense

    var label: String {
        switch self {
        case .calm: "Calm"
        case .standard: "Standard"
        case .dense: "Dense"
        }
    }

    var symbolName: String {
        switch self {
        case .calm: "tortoise"
        case .standard: "gauge.medium"
        case .dense: "hare"
        }
    }

    var next: PlaybackDensity {
        switch self {
        case .calm: .standard
        case .standard: .dense
        case .dense: .calm
        }
    }
}

struct LaneSchedulerConfiguration: Sendable {
    var laneCount: Int
    var panelWidth: CGFloat
    var pointsPerSecond: CGFloat
    var horizontalSpacing: CGFloat
    var averageGlyphWidth: CGFloat
    var minDuration: TimeInterval
    var maxDuration: TimeInterval
    var minimumEstimatedWidth: CGFloat
    var minimumStartGapDuration: TimeInterval
    var tickerSeparator: String
    var targetChunkCharacters: Int
    var maximumChunkCharacters: Int

    static func `default`(panelWidth: CGFloat, laneCount: Int) -> LaneSchedulerConfiguration {
        forDensity(.standard, panelWidth: panelWidth, laneCount: laneCount)
    }

    static func forDensity(
        _ density: PlaybackDensity,
        panelWidth: CGFloat,
        laneCount: Int
    ) -> LaneSchedulerConfiguration {
        let clampedLanes = max(laneCount, 1)
        switch density {
        case .calm:
            return LaneSchedulerConfiguration(
                laneCount: clampedLanes,
                panelWidth: panelWidth,
                pointsPerSecond: 95,
                horizontalSpacing: 2,
                averageGlyphWidth: 12,
                minDuration: 2.5,
                maxDuration: 60.0,
                minimumEstimatedWidth: 36,
                minimumStartGapDuration: 0.05,
                tickerSeparator: " · ",
                targetChunkCharacters: 120,
                maximumChunkCharacters: 180
            )
        case .standard:
            return LaneSchedulerConfiguration(
                laneCount: clampedLanes,
                panelWidth: panelWidth,
                pointsPerSecond: 120,
                horizontalSpacing: 0,
                averageGlyphWidth: 12,
                minDuration: 2.0,
                maxDuration: 60.0,
                minimumEstimatedWidth: 28,
                minimumStartGapDuration: 0.04,
                tickerSeparator: " · ",
                targetChunkCharacters: 130,
                maximumChunkCharacters: 190
            )
        case .dense:
            return LaneSchedulerConfiguration(
                laneCount: clampedLanes,
                panelWidth: panelWidth,
                pointsPerSecond: 145,
                horizontalSpacing: 0,
                averageGlyphWidth: 12,
                minDuration: 1.6,
                maxDuration: 60.0,
                minimumEstimatedWidth: 24,
                minimumStartGapDuration: 0.03,
                tickerSeparator: " · ",
                targetChunkCharacters: 140,
                maximumChunkCharacters: 210
            )
        }
    }
}

struct LaneScheduler {
    private struct TickerChunk {
        let segment: DisplaySegment
        let displayText: String
    }

    func schedule(
        segments: [DisplaySegment],
        configuration: LaneSchedulerConfiguration
    ) -> [ScheduledDanmakuItem] {
        guard configuration.laneCount > 0, !segments.isEmpty else {
            return []
        }

        var laneAvailableTimes = Array(repeating: TimeInterval.zero, count: configuration.laneCount)
        var output: [ScheduledDanmakuItem] = []

        for chunk in tickerChunks(from: segments, configuration: configuration) {
            let lane = laneAvailableTimes.enumerated().min(by: { $0.element < $1.element })?.offset ?? 0
            let width = estimatedWidth(for: chunk.displayText, configuration: configuration)
            let travelDistance = configuration.panelWidth + width + 48
            let rawDuration = TimeInterval(travelDistance / configuration.pointsPerSecond)
            let duration = max(min(rawDuration, configuration.maxDuration), configuration.minDuration)
            let startTime = laneAvailableTimes[lane]

            output.append(
                ScheduledDanmakuItem(
                    segment: chunk.segment,
                    displayText: chunk.displayText,
                    lane: lane,
                    startTime: startTime,
                    duration: duration,
                    estimatedWidth: width
                )
            )

            let gapDuration = TimeInterval((width + configuration.horizontalSpacing) / configuration.pointsPerSecond)
            laneAvailableTimes[lane] = startTime + max(gapDuration, configuration.minimumStartGapDuration)
        }

        return output
    }

    private func tickerChunks(
        from segments: [DisplaySegment],
        configuration: LaneSchedulerConfiguration
    ) -> [TickerChunk] {
        let normalizedSegments = segments.compactMap { segment -> (segment: DisplaySegment, text: String)? in
            let text = TickerText.singleLine(segment.text)
            return text.isEmpty ? nil : (segment, text)
        }

        guard configuration.laneCount == 1 else {
            return normalizedSegments.map { TickerChunk(segment: $0.segment, displayText: $0.text) }
        }

        var chunks: [TickerChunk] = []
        var currentSegment: DisplaySegment?
        var currentTexts: [String] = []
        var currentLength = 0

        func flushCurrentChunk() {
            guard let currentSegment, !currentTexts.isEmpty else { return }
            chunks.append(
                TickerChunk(
                    segment: currentSegment,
                    displayText: currentTexts.joined(separator: configuration.tickerSeparator)
                )
            )
            selfReset()
        }

        func selfReset() {
            currentSegment = nil
            currentTexts.removeAll(keepingCapacity: true)
            currentLength = 0
        }

        for normalizedSegment in normalizedSegments {
            let text = normalizedSegment.text
            let separatorLength = currentTexts.isEmpty ? 0 : configuration.tickerSeparator.count
            let projectedLength = currentLength + separatorLength + text.count
            let shouldFlush = !currentTexts.isEmpty
                && (
                    projectedLength > configuration.maximumChunkCharacters
                        || projectedLength > configuration.targetChunkCharacters
                )

            if shouldFlush {
                flushCurrentChunk()
            }

            if currentTexts.isEmpty {
                currentSegment = normalizedSegment.segment
                currentLength = text.count
            } else {
                currentLength += configuration.tickerSeparator.count + text.count
            }
            currentTexts.append(text)
        }

        flushCurrentChunk()
        return chunks
    }

    private func estimatedWidth(
        for text: String,
        configuration: LaneSchedulerConfiguration
    ) -> CGFloat {
        let (cjkCount, asciiCount, otherCount) = characterBreakdown(for: text)
        let cjkWidth = CGFloat(cjkCount) * configuration.averageGlyphWidth
        let asciiWidth = CGFloat(asciiCount) * configuration.averageGlyphWidth * 0.55
        let otherWidth = CGFloat(otherCount) * configuration.averageGlyphWidth * 0.72
        return max(cjkWidth + asciiWidth + otherWidth + 16, configuration.minimumEstimatedWidth)
    }

    private func characterBreakdown(for text: String) -> (cjk: Int, ascii: Int, other: Int) {
        var cjk = 0
        var ascii = 0
        var other = 0
        for scalar in text.unicodeScalars {
            if scalar.value <= 0x7F {
                ascii += 1
            } else if isCJK(scalar) {
                cjk += 1
            } else {
                other += 1
            }
        }
        return (cjk, ascii, other)
    }

    private func isCJK(_ scalar: Unicode.Scalar) -> Bool {
        let value = scalar.value
        return (value >= 0x4E00 && value <= 0x9FFF)
            || (value >= 0x3400 && value <= 0x4DBF)
            || (value >= 0x2E80 && value <= 0x2EFF)
            || (value >= 0x3000 && value <= 0x303F)
            || (value >= 0x3040 && value <= 0x309F)
            || (value >= 0x30A0 && value <= 0x30FF)
            || (value >= 0x3200 && value <= 0x32FF)
            || (value >= 0xAC00 && value <= 0xD7AF)
            || (value >= 0xF900 && value <= 0xFAFF)
            || (value >= 0x20000 && value <= 0x2A6DF)
            || (value >= 0x2A700 && value <= 0x2B73F)
            || (value >= 0x2B740 && value <= 0x2B81F)
    }
}

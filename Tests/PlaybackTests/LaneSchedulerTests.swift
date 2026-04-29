import CoreGraphics
import Foundation
import Testing
@testable import EdgeDanmakuApp

struct LaneSchedulerTests {
    @Test
    func schedulerAssignsAllSegments() {
        let segments = [
            DisplaySegment(index: 0, text: "第一条"),
            DisplaySegment(index: 1, text: "第二条"),
            DisplaySegment(index: 2, text: "第三条")
        ]

        let scheduled = LaneScheduler().schedule(
            segments: segments,
            configuration: .default(panelWidth: 280, laneCount: 2)
        )

        #expect(scheduled.count == segments.count)
    }

    @Test
    func schedulerStaggersItemsOnSameLane() {
        let segments = [
            DisplaySegment(index: 0, text: String(repeating: "一", count: 80)),
            DisplaySegment(index: 1, text: String(repeating: "二", count: 80)),
            DisplaySegment(index: 2, text: String(repeating: "三", count: 80)),
            DisplaySegment(index: 3, text: String(repeating: "四", count: 80))
        ]

        let scheduled = LaneScheduler().schedule(
            segments: segments,
            configuration: .default(panelWidth: 320, laneCount: 1)
        )

        #expect(scheduled.count > 1)
        #expect(scheduled[1].startTime > scheduled[0].startTime)
    }

    @Test
    func schedulerUsesMultipleLanesWhenAvailable() {
        let segments = [
            DisplaySegment(index: 0, text: "第一条消息"),
            DisplaySegment(index: 1, text: "第二条消息"),
            DisplaySegment(index: 2, text: "第三条消息")
        ]

        let scheduled = LaneScheduler().schedule(
            segments: segments,
            configuration: .default(panelWidth: 320, laneCount: 3)
        )

        let usedLanes = Set(scheduled.map(\.lane))
        #expect(usedLanes.count >= 2)
    }

    @Test
    func mixedTextWidthEstimationIsNarrowerThanNaiveCount() {
        let scheduler = LaneScheduler()
        let englishText = "This is a moderately long English sentence."
        let chineseText = "这是一个中等长度的中文句子。"
        let equalLengthASCII = String(repeating: "A", count: chineseText.count)
        let equalLengthCJK = String(repeating: "中", count: chineseText.count)

        let config = LaneSchedulerConfiguration.default(panelWidth: 400, laneCount: 1)

        let englishScheduled = scheduler.schedule(
            segments: [DisplaySegment(index: 0, text: englishText)],
            configuration: config
        )
        let chineseScheduled = scheduler.schedule(
            segments: [DisplaySegment(index: 1, text: chineseText)],
            configuration: config
        )
        let equalLengthASCIIScheduled = scheduler.schedule(
            segments: [DisplaySegment(index: 2, text: equalLengthASCII)],
            configuration: config
        )
        let equalLengthCJKScheduled = scheduler.schedule(
            segments: [DisplaySegment(index: 3, text: equalLengthCJK)],
            configuration: config
        )

        let englishWidth = englishScheduled[0].estimatedWidth
        let chineseWidth = chineseScheduled[0].estimatedWidth
        let equalLengthASCIIWidth = equalLengthASCIIScheduled[0].estimatedWidth
        let equalLengthCJKWidth = equalLengthCJKScheduled[0].estimatedWidth

        // English should be narrower than if every char counted as full CJK width
        let naiveEnglishWidth = CGFloat(englishText.count) * config.averageGlyphWidth + 24
        #expect(englishWidth < naiveEnglishWidth)

        // Chinese should stay close to naive count since CJK chars are full width
        let naiveChineseWidth = CGFloat(chineseText.count) * config.averageGlyphWidth + 24
        #expect(chineseWidth <= naiveChineseWidth + 10)

        // ASCII should be narrower than full-width CJK when character counts are equal.
        #expect(equalLengthASCIIWidth < equalLengthCJKWidth)
    }

    @Test
    func durationRespectsMinAndMaxBounds() {
        let shortText = DisplaySegment(index: 0, text: "Hi")
        let longText = DisplaySegment(index: 1, text: String(repeating: "中", count: 400))

        let config = LaneSchedulerConfiguration(
            laneCount: 1,
            panelWidth: 300,
            pointsPerSecond: 200,
            horizontalSpacing: 28,
            averageGlyphWidth: 18,
            minDuration: 5.0,
            maxDuration: 10.0,
            minimumEstimatedWidth: 28,
            minimumStartGapDuration: 0.14,
            tickerSeparator: " · ",
            targetChunkCharacters: 130,
            maximumChunkCharacters: 190
        )

        let scheduled = LaneScheduler().schedule(
            segments: [shortText, longText],
            configuration: config
        )

        // Short text should be padded to minDuration
        #expect(scheduled[0].duration >= config.minDuration)

        // Long text should be clamped to maxDuration
        #expect(scheduled[1].duration <= config.maxDuration)
    }

    @Test
    func defaultConfigurationProvidesSensibleBounds() {
        let config = LaneSchedulerConfiguration.default(panelWidth: 500, laneCount: 2)
        #expect(config.pointsPerSecond == 120)
        #expect(config.minDuration == 2.0)
        #expect(config.maxDuration == 60.0)
        #expect(config.laneCount == 2)
        #expect(config.horizontalSpacing == 0)
        #expect(config.averageGlyphWidth == 12)
        #expect(config.minimumEstimatedWidth == 28)
        #expect(config.minimumStartGapDuration == 0.04)
        #expect(config.tickerSeparator == " · ")
        #expect(config.targetChunkCharacters == 130)
        #expect(config.maximumChunkCharacters == 190)
    }

    @Test
    func schedulerFallsBackToOneLaneWhenHeightIsTiny() {
        let segments = [
            DisplaySegment(index: 0, text: "A"),
            DisplaySegment(index: 1, text: "B"),
            DisplaySegment(index: 2, text: "C")
        ]

        let scheduled = LaneScheduler().schedule(
            segments: segments,
            configuration: .default(panelWidth: 200, laneCount: 0)
        )

        #expect(scheduled.count > 0)
        #expect(scheduled.count <= 3)
        let usedLanes = Set(scheduled.map(\.lane))
        #expect(usedLanes.count == 1)
    }

    @Test
    func multiLineSegmentNormalizesToSingleLine() {
        let segment = DisplaySegment(index: 0, text: "第一行\n第二行\t第三行")
        let scheduled = LaneScheduler().schedule(
            segments: [segment],
            configuration: .default(panelWidth: 400, laneCount: 1)
        )

        #expect(scheduled.count == 1)
        #expect(scheduled[0].displayText == "第一行 第二行 第三行")
        #expect(!scheduled[0].displayText.contains("\n"))
        #expect(!scheduled[0].displayText.contains("\r"))
        #expect(!scheduled[0].displayText.contains("\t"))
    }

    @Test
    func shortNewsTickerSegmentsPackIntoOneTape() {
        let segments = ["短讯", "快报", "新闻", "更新", "提醒", "继续", "下一条", "现场"]
            .enumerated()
            .map { DisplaySegment(index: $0.offset, text: $0.element) }

        let scheduled = LaneScheduler().schedule(
            segments: segments,
            configuration: .default(panelWidth: 400, laneCount: 1)
        )

        #expect(scheduled.count == 1)
        #expect(scheduled.count < segments.count)
        #expect(scheduled[0].displayText == "短讯 · 快报 · 新闻 · 更新 · 提醒 · 继续 · 下一条 · 现场")
    }

    @Test
    func packedTickerTextIsSingleLine() {
        let segments = [
            DisplaySegment(index: 0, text: "第一行\n第二行"),
            DisplaySegment(index: 1, text: "第三行\t第四行")
        ]

        let scheduled = LaneScheduler().schedule(
            segments: segments,
            configuration: .default(panelWidth: 400, laneCount: 1)
        )

        #expect(scheduled.count == 1)
        #expect(scheduled[0].displayText == "第一行 第二行 · 第三行 第四行")
        #expect(!scheduled[0].displayText.contains("\n"))
        #expect(!scheduled[0].displayText.contains("\t"))
        #expect(scheduled[0].displayText.contains(" · "))
    }

    @Test
    func shortTickerTextUsesCompactEstimatedWidth() {
        let config = LaneSchedulerConfiguration.default(panelWidth: 400, laneCount: 1)
        let scheduled = LaneScheduler().schedule(
            segments: [DisplaySegment(index: 0, text: "短")],
            configuration: config
        )

        #expect(scheduled[0].estimatedWidth == config.minimumEstimatedWidth)
        #expect(scheduled[0].estimatedWidth < 72)
    }

    @Test
    func packedTickerChunkDurationFollowsTravelDistance() {
        let config = LaneSchedulerConfiguration.default(panelWidth: 400, laneCount: 1)
        let scheduled = LaneScheduler().schedule(
            segments: [
                DisplaySegment(index: 0, text: "电视新闻简讯"),
                DisplaySegment(index: 1, text: "现场快报"),
                DisplaySegment(index: 2, text: "滚动更新")
            ],
            configuration: config
        )

        let expectedDuration = TimeInterval((config.panelWidth + scheduled[0].estimatedWidth + 48) / config.pointsPerSecond)

        #expect(scheduled.count == 1)
        #expect(abs(scheduled[0].duration - expectedDuration) < 0.0001)
        #expect(scheduled[0].duration < config.maxDuration)
    }

    @Test
    func crossChunkGapIsNearlyContinuous() {
        let config = LaneSchedulerConfiguration.default(panelWidth: 400, laneCount: 1)
        let segments = (0..<6).map { index in
            DisplaySegment(index: index, text: String(repeating: "新闻", count: 34))
        }

        let scheduled = LaneScheduler().schedule(
            segments: segments,
            configuration: config
        )

        #expect(scheduled.count > 1)
        let delta = scheduled[1].startTime - scheduled[0].startTime
        let expected = TimeInterval((scheduled[0].estimatedWidth + config.horizontalSpacing) / config.pointsPerSecond)

        #expect(config.horizontalSpacing == 0)
        #expect(delta < scheduled[0].duration)
        #expect(abs(delta - expected) < 0.0001)
    }

    @Test
    func singleLineHelperCollapsesRepeatedWhitespace() {
        #expect(TickerText.singleLine("a  b\tc\nd") == "a b c d")
        #expect(TickerText.singleLine("  leading") == "leading")
        #expect(TickerText.singleLine("trailing  ") == "trailing")
        #expect(TickerText.singleLine("  ") == "")
        #expect(TickerText.singleLine("") == "")
    }
}

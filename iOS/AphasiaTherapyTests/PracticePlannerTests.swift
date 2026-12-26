//
//  PracticePlannerTests.swift
//  AphasiaTherapyTests
//

import XCTest
@testable import AphasiaTherapy

final class PracticePlannerTests: XCTestCase {
    private var calendar = Calendar(identifier: .gregorian)
    private var start = Date()

    override func setUp() {
        calendar.timeZone = TimeZone(identifier: "Europe/Warsaw")!
        start = calendar.date(from: DateComponents(year: 2026, month: 3, day: 2, hour: 20))!
    }

    private func day(_ offset: Int, hour: Int = 9) -> Date {
        let date = calendar.date(byAdding: .day, value: offset, to: start)!
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: date)!
    }

    private func daysUntilDue(_ record: ItemRecord, from date: Date) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: record.due).day!
    }

    private func update(_ record: ItemRecord?, _ outcome: PracticeOutcome, on date: Date) -> ItemRecord {
        SpacedRepetition.updated(record, with: outcome, now: date, calendar: calendar)
    }

    // MARK: Spaced repetition

    func testIntervalsGrowWithEachUnaidedRecall() {
        var record = update(nil, .unaided, on: day(0))
        var gaps = [daysUntilDue(record, from: day(0))]
        var date = record.due
        for _ in 0..<3 {
            record = update(record, .unaided, on: date)
            gaps.append(daysUntilDue(record, from: date))
            date = record.due
        }
        XCTAssertEqual(gaps, [3, 7, 14, 14])
        XCTAssertTrue(record.isMastered)
    }

    func testAMissedWordComesBackTheSameDay() {
        let known = update(update(nil, .unaided, on: day(0)), .unaided, on: day(3))
        let missed = update(known, .missed, on: day(10))
        XCTAssertEqual(missed.box, 1)
        XCTAssertEqual(daysUntilDue(missed, from: day(10)), 0)
    }

    func testAWordThatNeededACueComesBackSoon() {
        XCTAssertEqual(daysUntilDue(update(nil, .cued, on: day(0)), from: day(0)), 1)
        let missed = update(nil, .missed, on: day(0))
        XCTAssertEqual(update(missed, .cued, on: day(0)).box, 2, "from missed to cued is progress")
        let known = ItemRecord(box: 5, due: day(0), lastSeen: day(-14))
        XCTAssertEqual(update(known, .cued, on: day(0)).box, 4)
    }

    func testRepeatingAWordTheSameDayDoesNotMakeItMastered() {
        var record = update(nil, .unaided, on: day(0))
        for _ in 0..<5 { record = update(record, .unaided, on: day(0)) }
        XCTAssertEqual(record.box, 3)
        XCTAssertFalse(record.isMastered)
    }

    /// Practice in the evening, then the next morning: less than 24 hours apart.
    func testDueDatesFollowTheCalendarNotTheClock() {
        let record = update(nil, .cued, on: day(0, hour: 21))
        XCTAssertLessThanOrEqual(record.due, day(1, hour: 7))
    }

    // MARK: Difficulty

    func testThreeRightAnswersInARowMoveANewPersonUp() {
        var skill = SkillState()
        for _ in 0..<3 { skill.add(.unaided, at: .beginner) }
        XCTAssertEqual(skill.level, .intermediate)
        for _ in 0..<3 { skill.add(.unaided, at: .intermediate) }
        XCTAssertEqual(skill.level, .advanced)
        for _ in 0..<20 { skill.add(.unaided, at: .advanced) }
        XCTAssertEqual(skill.level, .advanced)
    }

    func testAfterADifficultyMovingUpTakesMoreEvidence() {
        var skill = SkillState()
        skill.add(.cued, at: .beginner)
        for _ in 0..<3 { skill.add(.unaided, at: .beginner) }
        XCTAssertEqual(skill.level, .beginner)
        for _ in 0..<4 { skill.add(.unaided, at: .beginner) }
        XCTAssertEqual(skill.level, .intermediate)
    }

    func testMissingHalfMovesDown() {
        var skill = SkillState(level: .intermediate, recent: [], isPlacing: false)
        for outcome: PracticeOutcome in [.missed, .cued, .missed, .unaided, .missed, .cued] {
            skill.add(outcome, at: .intermediate)
        }
        XCTAssertEqual(skill.level, .beginner)
        for _ in 0..<10 { skill.add(.missed, at: .beginner) }
        XCTAssertEqual(skill.level, .beginner, "there is nothing easier")
    }

    func testResultsAtAnotherLevelDoNotCount() {
        var skill = SkillState()
        for _ in 0..<10 { skill.add(.missed, at: .advanced) }
        XCTAssertEqual(skill.level, .beginner)
        XCTAssertTrue(skill.recent.isEmpty)
    }

    // MARK: Daily session

    private func plan(_ profile: PracticeProfile, on date: Date, _ language: String = "pl") -> TherapySession {
        PracticePlanner.dailySession(language: language, profile: profile, now: date, calendar: calendar)
    }

    private func skillsAndConcepts(_ session: TherapySession) -> (skills: [SessionType?], concepts: [Substring?]) {
        (session.exercises.map(\.skill), session.exercises.map { $0.id.split(separator: "-").last })
    }

    func testTheFirstDayIsVariedAndEasy() {
        let session = plan(PracticeProfile(), on: day(0))
        XCTAssertEqual(session.exercises.count, PracticePlanner.sessionSize)
        XCTAssertEqual(session.language, "pl")
        XCTAssertEqual(session.name, "Codzienna praktyka")
        XCTAssertTrue(session.exercises.allSatisfy { $0.level == .beginner })
        XCTAssertEqual(Set(session.exercises.map(\.skill)).count, PracticePlanner.skills.count)
        XCTAssertTrue(session.exercises[0].isChoice, "starts with recognising rather than producing")
    }

    func testNoWordAppearsTwiceAndTasksAlternate() {
        for language in SampleContent.languages {
            let (skills, concepts) = skillsAndConcepts(plan(PracticeProfile(), on: day(0), language))
            XCTAssertEqual(Set(concepts).count, concepts.count, language)
            XCTAssertFalse(zip(skills, skills.dropFirst()).contains { $0 == $1 }, language)
        }
    }

    func testDifficultWordsComeBackAndKnownOnesRest() throws {
        var profile = PracticeProfile()
        let first = plan(profile, on: day(0)).exercises
        for (index, exercise) in first.enumerated() {
            profile.record(index < 3 ? .missed : .unaided, for: exercise, language: "pl", now: day(0), calendar: calendar)
        }
        let nextDay = plan(profile, on: day(1)).exercises.map(\.id)
        for exercise in first.prefix(3) { XCTAssertTrue(nextDay.contains(exercise.id), "\(exercise.id) was missed") }
        for exercise in first.dropFirst(3) { XCTAssertFalse(nextDay.contains(exercise.id), "\(exercise.id) was known") }
    }

    func testThereIsRoomForNewWordsHoweverMuchIsDue() {
        var profile = PracticeProfile()
        let pool = SampleContent.exercises(language: "en")
        for exercise in pool.prefix(30) {
            profile.record(.missed, for: exercise, language: "en", now: day(0), calendar: calendar)
        }
        let session = plan(profile, on: day(1), "en")
        XCTAssertEqual(session.exercises.count, PracticePlanner.sessionSize)
        let new = session.exercises.filter { profile.items[$0.id] == nil }
        XCTAssertEqual(new.count, PracticePlanner.sessionSize - PracticePlanner.maxReviews)
    }

    /// Someone who misses everything has five words to repeat every day, which leaves
    /// three new ones. Reading and sentences used to wait for more than two weeks.
    func testAllSkillsGetTheirTurnEvenWhenMuchIsDue() {
        var profile = PracticeProfile()
        var new: [SessionType: Int] = [:]
        for offset in 0..<5 {
            for exercise in plan(profile, on: day(offset)).exercises {
                if profile.items[exercise.id] == nil, let skill = exercise.skill { new[skill, default: 0] += 1 }
                profile.record(.missed, for: exercise, language: "pl", now: day(offset), calendar: calendar)
            }
        }
        XCTAssertEqual(Set(new.keys), Set(PracticePlanner.skills))
        XCTAssertLessThanOrEqual((new.values.max() ?? 0) - (new.values.min() ?? 0), 1, "\(new)")
    }

    func testThereIsAlwaysSomethingToPractice() {
        var profile = PracticeProfile()
        for exercise in SampleContent.exercises(language: "pl") {
            profile.items[exercise.id] = ItemRecord(box: 5, due: day(14), lastSeen: day(0))
        }
        XCTAssertEqual(plan(profile, on: day(1)).exercises.count, PracticePlanner.sessionSize)
    }

    func testAMonthOfPracticeMovesFromEasyToHard() {
        var profile = PracticeProfile()
        for offset in 0..<30 {
            let session = plan(profile, on: day(offset))
            XCTAssertEqual(session.exercises.count, PracticePlanner.sessionSize, "day \(offset)")
            for exercise in session.exercises {
                profile.record(.unaided, for: exercise, language: "pl", now: day(offset), calendar: calendar)
            }
        }
        XCTAssertEqual(profile.level(of: .wordNaming, language: "pl"), .advanced)
        XCTAssertGreaterThan(profile.masteredCount, 20)
        XCTAssertEqual(profile.level(of: .wordNaming, language: "en"), .beginner, "each language has its own level")
    }

    func testDailyPracticeIsDoneOnlyForThatDay() {
        var profile = PracticeProfile()
        XCTAssertFalse(profile.isDailyPracticeDone(now: day(0), calendar: calendar))
        profile.lastDailyPractice = day(0, hour: 23)
        XCTAssertTrue(profile.isDailyPracticeDone(now: day(0, hour: 8), calendar: calendar))
        XCTAssertFalse(profile.isDailyPracticeDone(now: day(1, hour: 0), calendar: calendar))
    }
}

import Foundation
import HealthKit

/// Ob dieses Build HealthKit nutzen darf. Ohne Entitlement (kostenlose Apple-ID per Sideloadly, auch TestFlight ohne
/// den Schlüssel) löst schon die Berechtigungsanfrage eine Ausnahme aus. Darum nur mit der Build-Einstellung
/// `FORMA_HEALTHKIT` (zusammen mit `Forma.healthkit.entitlements`, siehe reviews/healthkit-sideload.md) und, falls ein
/// Profil eingebettet ist, nur wenn es den Schlüssel enthält.
enum HealthKitAccess {
    nonisolated static var isEntitled: Bool {
        #if FORMA_HEALTHKIT
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url) else { return true } // TestFlight und App Store haben kein Profil im Paket
        return String(decoding: data, as: UTF8.self).contains("com.apple.developer.healthkit")
        #else
        return false
        #endif
    }
}

/// Ein Gewichtswert aus Apple Health (Waage oder manuell dort eingetragen).
struct WeightPoint: Equatable, Sendable {
    let date: Date
    let kg: Double
}

/// Zweite Datenquelle: füllt nur Reihen, die Google Health für einen Tag nicht geliefert hat.
enum HealthKitOverlay {
    /// Google ist Standard, Apple füllt Lücken. Für Gruppen in `appleFirst` gilt es umgekehrt.
    /// Training aus beiden Quellen wird zusammengeführt; dieselbe Einheit zählt nur einmal.
    static func fill(_ base: [DayMetrics], with extra: [DayMetrics], appleFirst: Set<MetricGroup> = []) -> [DayMetrics] {
        guard !extra.isEmpty else { return base }
        var byDate = Dictionary(base.map { ($0.date, $0) }, uniquingKeysWith: { _, last in last })
        func pick<T>(_ group: MetricGroup, _ google: T?, _ apple: T?) -> T? {
            appleFirst.contains(group) ? (apple ?? google) : (google ?? apple)
        }
        for add in extra {
            guard var day = byDate[add.date] else {
                byDate[add.date] = add
                continue
            }
            day.hrv = pick(.heart, day.hrv, add.hrv)
            day.restingHR = pick(.heart, day.restingHR, add.restingHR)
            day.respiratoryRate = pick(.heart, day.respiratoryRate, add.respiratoryRate)
            day.spo2 = pick(.heart, day.spo2, add.spo2)
            day.vo2max = pick(.body, day.vo2max, add.vo2max)
            day.skinTemperature = pick(.body, day.skinTemperature, add.skinTemperature)
            day.steps = pick(.activity, day.steps, add.steps)
            day.activeEnergy = pick(.activity, day.activeEnergy, add.activeEnergy)
            day.sleep = pick(.sleep, day.sleep, add.sleep)
            day.workouts = mergedWorkouts(day.workouts, add.workouts, appleFirst: appleFirst.contains(.activity))
            byDate[add.date] = day
        }
        return byDate.values.sorted { $0.date < $1.date }
    }

    /// Dieselbe Einheit aus zwei Quellen (z. B. Hevy über Apple Health und Google): gleiche Zeit, egal welche Art.
    static func mergedWorkouts(_ google: [WorkoutSummary], _ apple: [WorkoutSummary], appleFirst: Bool) -> [WorkoutSummary] {
        let (first, second) = appleFirst ? (apple, google) : (google, apple)
        var result = first
        for workout in second where !result.contains(where: { workout.isSameSession(as: $0) }) {
            result.append(workout)
        }
        return result.sorted { $0.start < $1.start }
    }
}

@MainActor
final class HealthKitSource {
    private let store = HKHealthStore()
    private var authorized = false
    /// Letzter Abfragefehler (nicht: fehlende Freigabe). `nil`, wenn der letzte Abruf glatt lief.
    private(set) var issue: String?
    private func failed(_ what: String, _ error: any Error) {
        issue = "Apple Health: \(what) nicht lesbar (\(error.localizedDescription))."
    }

    private static let quantities: [HKQuantityTypeIdentifier] = [
        .stepCount, .activeEnergyBurned, .restingHeartRate, .heartRateVariabilitySDNN,
        .respiratoryRate, .oxygenSaturation, .vo2Max, .appleSleepingWristTemperature, .bodyMass
    ]

    private var readTypes: Set<HKObjectType> {
        var types: Set<HKObjectType> = Set(Self.quantities.compactMap { HKObjectType.quantityType(forIdentifier: $0) as HKObjectType? })
        if let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) { types.insert(sleep) }
        types.insert(HKObjectType.workoutType())
        return types
    }

    /// Fragt die Berechtigung einmal an. `false`, wenn nicht verfügbar oder abgelehnt; wirft nie.
    func authorize() async -> Bool {
        guard HealthKitAccess.isEntitled else { return false }
        if authorized { return true }
        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
            authorized = true
        } catch {
            return false
        }
        return true
    }

    /// Tageswerte der letzten `days` Tage. Leer bei fehlender Berechtigung oder Fehlern.
    func load(days: Int, calendar: Calendar, now: Date = .now) async -> [DayMetrics] {
        guard await authorize(), let from = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: now)) else { return [] }
        issue = nil
        var byDay: [Date: DayMetrics] = [:]
        func update(_ day: Date, _ change: (inout DayMetrics) -> Void) {
            var value = byDay[day] ?? DayMetrics(date: day, civilDay: CivilDay(day, in: calendar))
            change(&value)
            byDay[day] = value
        }
        let sum = HKStatisticsOptions.cumulativeSum
        let average = HKStatisticsOptions.discreteAverage
        for (id, unit, options, apply) in Self.dailyReaders() {
            guard let type = HKQuantityType.quantityType(forIdentifier: id) else { continue }
            for (day, value) in await dailyValues(type, unit: unit, options: options == .sum ? sum : average,
                                                  from: from, until: now, calendar: calendar) {
                update(day) { apply(&$0, value) }
            }
        }
        for (day, night) in await sleepNights(from: from, until: now, calendar: calendar) {
            update(day) { $0.sleep = night }
        }
        for (day, sessions) in await workouts(from: from, until: now, calendar: calendar) {
            update(day) { $0.workouts = sessions }
        }
        return byDay.values.sorted { $0.date < $1.date }
    }

    /// Gewichtsmessungen der letzten `days` Tage, älteste zuerst. Leer ohne Berechtigung.
    func weights(days: Int, now: Date = .now) async -> [WeightPoint] {
        guard await authorize(), let type = HKQuantityType.quantityType(forIdentifier: .bodyMass) else { return [] }
        let from = now.addingTimeInterval(-Double(days) * 86_400)
        let predicate = HKQuery.predicateForSamples(withStart: from, end: now)
        let query = HKSampleQueryDescriptor(predicates: [.quantitySample(type: type, predicate: predicate)],
                                            sortDescriptors: [SortDescriptor(\.startDate)])
        let samples: [HKQuantitySample]
        do { samples = try await query.result(for: store) } catch { failed("Gewicht", error); return [] }
        return samples.map { WeightPoint(date: $0.startDate, kg: $0.quantity.doubleValue(for: .gramUnit(with: .kilo))) }
    }

    private enum Aggregation { case sum, average }

    private static func dailyReaders() -> [(HKQuantityTypeIdentifier, HKUnit, Aggregation, (inout DayMetrics, Double) -> Void)] {
        let perMinute = HKUnit.count().unitDivided(by: .minute())
        return [
            (.stepCount, .count(), .sum, { $0.steps = $1 }),
            (.activeEnergyBurned, .kilocalorie(), .sum, { $0.activeEnergy = $1 }),
            (.restingHeartRate, perMinute, .average, { $0.restingHR = $1 }),
            (.heartRateVariabilitySDNN, .secondUnit(with: .milli), .average, { $0.hrv = $1 }),
            (.respiratoryRate, perMinute, .average, { $0.respiratoryRate = $1 }),
            (.oxygenSaturation, .percent(), .average, { $0.spo2 = $1 * 100 }),
            (.vo2Max, HKUnit(from: "ml/kg*min"), .average, { $0.vo2max = $1 }),
            (.appleSleepingWristTemperature, .degreeCelsius(), .average, { $0.skinTemperature = $1 })
        ]
    }

    private func dailyValues(_ type: HKQuantityType, unit: HKUnit, options: HKStatisticsOptions,
                             from: Date, until: Date, calendar: Calendar) async -> [Date: Double] {
        let predicate = HKQuery.predicateForSamples(withStart: from, end: until)
        let query = HKStatisticsCollectionQueryDescriptor(
            predicate: HKSamplePredicate.quantitySample(type: type, predicate: predicate),
            options: options, anchorDate: from, intervalComponents: DateComponents(day: 1))
        let collection: HKStatisticsCollection
        do { collection = try await query.result(for: store) } catch { failed("Tageswerte", error); return [:] }
        var result: [Date: Double] = [:]
        collection.enumerateStatistics(from: from, to: until) { statistics, _ in
            let quantity = options == .cumulativeSum ? statistics.sumQuantity() : statistics.averageQuantity()
            if let value = quantity?.doubleValue(for: unit), value.isFinite {
                result[calendar.startOfDay(for: statistics.startDate)] = value
            }
        }
        return result
    }

    /// Schlafphasen zu Nächten bündeln (Lücke über zwei Stunden trennt), je Tag zählt die längste Nacht.
    private func sleepNights(from: Date, until: Date, calendar: Calendar) async -> [Date: SleepNight] {
        guard let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return [:] }
        let predicate = HKQuery.predicateForSamples(withStart: from, end: until)
        let query = HKSampleQueryDescriptor(predicates: [.categorySample(type: type, predicate: predicate)],
                                            sortDescriptors: [SortDescriptor(\.startDate)])
        let samples: [HKCategorySample]
        do { samples = try await query.result(for: store) } catch { failed("Schlaf", error); return [:] }
        let segments: [SleepNight.Segment] = samples.compactMap { sample in
            let stage: SleepNight.Stage
            switch HKCategoryValueSleepAnalysis(rawValue: sample.value) {
            case .asleepCore: stage = .core
            case .asleepDeep: stage = .deep
            case .asleepREM: stage = .rem
            case .asleepUnspecified: stage = .unspecified
            case .awake: stage = .awake
            default: return nil
            }
            return .init(stage: stage, start: sample.startDate, end: sample.endDate)
        }
        return Self.nights(from: segments, calendar: calendar)
    }

    nonisolated static func nights(from segments: [SleepNight.Segment], calendar: Calendar) -> [Date: SleepNight] {
        var clusters: [[SleepNight.Segment]] = []
        var latestEnd = Date.distantPast
        for segment in segments.sorted(by: { $0.start < $1.start }) {
            if segment.start.timeIntervalSince(latestEnd) > 2 * 3600 || clusters.isEmpty {
                clusters.append([segment])
            } else {
                clusters[clusters.count - 1].append(segment)
            }
            latestEnd = max(latestEnd, segment.end)
        }
        var result: [Date: SleepNight] = [:]
        for cluster in clusters {
            guard let start = cluster.map(\.start).min(), let end = cluster.map(\.end).max() else { continue }
            let night = SleepNight(start: start, end: end, segments: cluster)
            guard night.asleep > 0 else { continue }
            let day = calendar.startOfDay(for: end)
            if let old = result[day], old.asleep >= night.asleep { continue }
            result[day] = night
        }
        return result
    }

    private func workouts(from: Date, until: Date, calendar: Calendar) async -> [Date: [WorkoutSummary]] {
        let predicate = HKQuery.predicateForSamples(withStart: from, end: until)
        let query = HKSampleQueryDescriptor(predicates: [.workout(predicate)], sortDescriptors: [SortDescriptor(\.startDate)])
        let samples: [HKWorkout]
        do { samples = try await query.result(for: store) } catch { failed("Training", error); return [:] }
        var result: [Date: [WorkoutSummary]] = [:]
        for workout in samples {
            let strength = workout.workoutActivityType == .traditionalStrengthTraining
                || workout.workoutActivityType == .functionalStrengthTraining
            let energy = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned)
                .flatMap { workout.statistics(for: $0)?.sumQuantity()?.doubleValue(for: .kilocalorie()) }
            result[calendar.startOfDay(for: workout.startDate), default: []].append(
                WorkoutSummary(name: strength ? "Krafttraining" : "Training", start: workout.startDate,
                               duration: workout.duration, energy: energy, isStrength: strength))
        }
        return result
    }
}

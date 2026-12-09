import Foundation
import SwiftData

/// Imports routines from Hevy with the user's Hevy API key (Hevy Pro: hevy.com > Settings > Developer).
/// Hevy's CSV export has workouts only, so routines come from the API:
/// GET https://api.hevyapp.com/v1/routines?page=N&pageSize=10, header "api-key".
/// The key is used once and not saved.
///
/// Kept: routine title, exercise order, rest time, and each set's weight and reps.
/// Sets with a rep range use the low end. Skipped: notes, set type, RPE, supersets, folders.
/// Exercise names are matched like the CSV import (WorkoutImporter.exerciseID).
/// Routines whose name is already in the app are skipped.
enum HevyRoutineImporter {
    struct Result {
        var routines = 0
        var exercises = 0
        var duplicates = 0
        var unmatched: Set<String> = []

        var message: String {
            var lines: [String] = []
            if routines > 0 || duplicates == 0 {
                lines.append("Imported \(routines) routines, \(exercises) exercises.")
            }
            if duplicates > 0 { lines.append("Skipped \(duplicates) routines already in the app.") }
            if !unmatched.isEmpty {
                lines.append("Not found, skipped: " + unmatched.sorted().joined(separator: ", ") + ".")
            }
            return lines.joined(separator: "\n")
        }
    }

    enum ImportError: LocalizedError {
        case badKey, network(String)
        var errorDescription: String? {
            switch self {
            case .badKey: "Hevy did not accept this API key."
            case .network(let s): "Could not reach Hevy. \(s)"
            }
        }
    }

    // MARK: Hevy API types

    struct Page: Decodable {
        var page: Int
        var page_count: Int
        var routines: [HevyRoutine]
    }

    struct HevyRoutine: Decodable {
        var title: String
        var exercises: [HevyExercise]
    }

    struct HevyExercise: Decodable {
        var index: Int?
        var title: String
        var rest_seconds: FlexibleInt?
        var sets: [HevySet]
    }

    struct HevySet: Decodable {
        struct RepRange: Decodable { var start: Double?; var end: Double? }
        var index: Int?
        var type: String?
        var weight_kg: Double?
        var reps: Double?
        var rep_range: RepRange?
    }

    /// Hevy sends rest_seconds as a number or a string.
    struct FlexibleInt: Decodable {
        var value: Int?
        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let i = try? c.decode(Int.self) { value = i }
            else if let s = try? c.decode(String.self) { value = Int(s) }
            else { value = nil }
        }
    }

    // MARK: Fetch

    static func fetchRoutines(apiKey: String) async throws -> [HevyRoutine] {
        var all: [HevyRoutine] = []
        var page = 1
        var pageCount = 1
        repeat {
            var comps = URLComponents(string: "https://api.hevyapp.com/v1/routines")!
            comps.queryItems = [URLQueryItem(name: "page", value: String(page)),
                                URLQueryItem(name: "pageSize", value: "10")]
            var request = URLRequest(url: comps.url!)
            request.setValue(apiKey.trimmingCharacters(in: .whitespacesAndNewlines), forHTTPHeaderField: "api-key")
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            let data: Data, response: URLResponse
            do {
                (data, response) = try await URLSession.shared.data(for: request)
            } catch {
                throw ImportError.network(error.localizedDescription)
            }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 401 || status == 403 { throw ImportError.badKey }
            // Hevy answers 404 for a page past the end.
            if status == 404 { break }
            guard status == 200 else { throw ImportError.network("Error \(status).") }
            let decoded = try JSONDecoder().decode(Page.self, from: data)
            all += decoded.routines
            pageCount = decoded.page_count
            page += 1
        } while page <= pageCount
        return all
    }

    // MARK: Save

    static func save(_ routines: [HevyRoutine], into context: ModelContext) -> Result {
        var result = Result()
        let profileKg = ((try? context.fetch(FetchDescriptor<UserProfile>()))?.first?.weightUnit == .kg)
        var existing = Set(((try? context.fetch(FetchDescriptor<Routine>())) ?? []).map { $0.name.lowercased() })

        for hevy in routines {
            if existing.contains(hevy.title.lowercased()) {
                result.duplicates += 1
                continue
            }
            let routine = Routine(name: hevy.title)
            var order = 0
            let exercises = hevy.exercises.enumerated()
                .sorted { ($0.element.index ?? $0.offset) < ($1.element.index ?? $1.offset) }
                .map(\.element)
            for ex in exercises {
                guard let id = WorkoutImporter.exerciseID(for: ex.title) else {
                    result.unmatched.insert(ex.title)
                    continue
                }
                if order == 0 { context.insert(routine) }
                let item = RoutineExercise(exerciseID: id, order: order,
                                           restSeconds: ex.rest_seconds?.value ?? 90)
                item.routine = routine
                context.insert(item)
                let sets = ex.sets.enumerated()
                    .sorted { ($0.element.index ?? $0.offset) < ($1.element.index ?? $1.offset) }
                    .map(\.element)
                for (j, s) in sets.enumerated() {
                    let kg = s.weight_kg ?? 0
                    var weight = profileKg ? kg : kg * 2.20462
                    weight = (weight * 10).rounded() / 10
                    let reps = Int(s.reps ?? s.rep_range?.start ?? 0)
                    let rs = RoutineSet(order: j, weight: weight, reps: reps)
                    rs.routineExercise = item
                    context.insert(rs)
                }
                order += 1
                result.exercises += 1
            }
            if order > 0 {
                existing.insert(hevy.title.lowercased())
                result.routines += 1
            }
        }
        try? context.save()
        return result
    }
}

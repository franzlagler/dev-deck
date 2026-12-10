import Foundation
import Testing
@testable import DevDeckCore

/// Abstract preview of all classes in the class reference (ADR 0051): a diagram instead of a slide in the Theme.
@Suite("Class diagrams")
struct ClassesSchemaTests {
    @Test func eachClassNameOfTheCatalogHasASchema() {
        let names = Classes.catalog.map(\.name)
        #expect(names.count > 30)
        for name in names { #expect(Classes.schema(for: name) != nil, "\(name)") }
        #expect(Classes.schema(for: "exists-es-not") == nil)
    }

    @Test func areasLieWithinTheSlide() throws {
        for entry in Classes.catalog {
            let schema = try #require(Classes.schema(for: entry.name))
            #expect(!schema.areas.isEmpty, "\(entry.name)")
            for f in schema.areas {
                let x0 = min(f.x, f.x + f.width), x1 = max(f.x, f.x + f.width)
                let y0 = min(f.y, f.y + f.height), y1 = max(f.y, f.y + f.height)
                #expect(x0 >= -0.0001 && y0 >= -0.0001 && x1 <= 1.0001 && y1 <= 1.0001, "\(entry.name)")
                switch f.form {
                case .line, .arrow: #expect(f.width != 0 || f.height != 0, "\(entry.name)")
                default: #expect(f.width > 0 && f.height > 0, "\(entry.name)")
                }
            }
            // Every diagram highlights what the class does.
            #expect(schema.areas.contains { $0.kind.highlighted }, "\(entry.name)")
        }
    }

    @Test func columnsAreEqualOrInRatio() throws {
        func columns(_ name: String) throws -> [Double] {
            try #require(Classes.schema(for: name)).areas.filter { $0.kind == .emphasized }.map(\.width)
        }
        let equal = try columns("columns")
        #expect(equal.count == 2 && abs(equal[0] - equal[1]) < 0.01)
        let one = try columns("columns-2-1"), two = try columns("columns-1-2")
        #expect(one.count == 2 && one[0] > 2 * one[1] - 0.1)
        #expect(two.count == 2 && two[1] > 2 * two[0] - 0.1)
    }

    @Test func pushClassesSitAnTheCorrectPage() throws {
        func emphasized(_ name: String) throws -> ClassesSchema.Area {
            try #require(Classes.schema(for: name)).areas.first { $0.kind == .emphasized }!
        }
        let links = try emphasized("push-left"), center = try emphasized("push-center"), right = try emphasized("push-right"), bottom = try emphasized("push-bottom")
        #expect(links.x < center.x && center.x < right.x)
        #expect(abs(center.x - (1 - center.x - center.width)) < 0.01)
        #expect(bottom.y > 0.5 && bottom.y + bottom.height > 0.7)
        let target = try #require(Classes.schema(for: "push-bottom")).areas.first { $0.kind == .target }
        #expect(target != nil && target!.y > 0.5)
    }

    @Test func pushMiddleSitsInTheCenterBelowTheTitle() throws {
        let center = try #require(Classes.schema(for: "push-middle")).areas.first { $0.kind == .emphasized }!
        let titleBottom = 0.2
        let rest = (1 - titleBottom)
        // Equal space remains at the top and bottom, relative to the space below the title.
        #expect(abs((center.y - titleBottom) - (1 - center.y - center.height)) < 0.06 * rest)
    }

    @Test func sizesGrowWithTheStep() throws {
        let steps = SizeStep.allCases.map(\.className)
        let heights = try steps.map { name in try #require(Classes.schema(for: name)).areas.first { $0.kind == .emphasized }!.height }
        #expect(heights == heights.sorted() && Set(heights).count == heights.count)
    }

    @Test func buildingBlocksShowTheirStructure() throws {
        func number(_ name: String, _ kind: (ClassesSchema.Area) -> Bool) throws -> Int {
            try #require(Classes.schema(for: name)).areas.filter(kind).count
        }
        let box: (ClassesSchema.Area) -> Bool = { $0.kind == .box }
        let arrows: (ClassesSchema.Area) -> Bool = { $0.form == .arrow }
        // Flow: three boxes with arrows, group without; cycle with return path.
        #expect(try number("flow-horizontal", box) == 3 && number("flow-horizontal", arrows) == 2)
        #expect(try number("flow-vertical", box) == 3 && number("flow-vertical", arrows) == 2)
        #expect(try number("group-horizontal", box) == 3 && number("group-horizontal", arrows) == 0)
        #expect(try number("group-vertical", box) == 3 && number("group-vertical", arrows) == 0)
        #expect(try number("cycle", arrows) > 2)
        // Pyramid: levels get wider toward the bottom.
        let levels = try #require(Classes.schema(for: "pyramid")).areas.filter(box).sorted { $0.y < $1.y }.map(\.width)
        #expect(levels == levels.sorted() && Set(levels).count == levels.count)
        // Matrix: 2×2 cells; charts: donut from ring segments, bars as areas.
        #expect(try number("matrix", box) == 4)
        #expect(try number("chart-donut", { if case .ring = $0.form { true } else { false } }) == 3)
        #expect(try number("chart-bar", { $0.kind == .emphasized }) == 4)
    }

    @Test func calloutsHaveColorJeVariant() throws {
        let tone: [(String, ClassesSchema.Tone)] = [("callout-info", .info), ("callout-success", .success), ("callout-warning", .warning), ("callout-error", .error)]
        for (name, tone) in tone {
            let schema = try #require(Classes.schema(for: name))
            #expect(schema.areas.contains { $0.kind == .hint(tone) }, "\(name)")
            #expect(schema.areas.contains { $0.kind == .stripe(tone) }, "\(name)")
        }
    }

    @Test func invisibleAndMuted() throws {
        #expect(try #require(Classes.schema(for: "visually-hidden")).areas.contains { $0.kind == .invisible })
        #expect(try #require(Classes.schema(for: "muted")).areas.contains { $0.kind == .muted })
    }
}

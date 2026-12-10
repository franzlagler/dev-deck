import Foundation
import Testing
@testable import DevDeckCore

/// The rule catalog for users: groups, gapless numbers, kind of check, WCAG criteria (ADR 0032, 0033, 0034).
@Suite("RuleCatalog")
struct RuleInfoTests {
    private var catalog: [RuleInfo] { RuleCatalog.all }

    @Test func eachRuleIsDescribed() {
        for info in catalog {
            #expect(!info.title.isEmpty && !info.check.isEmpty && !info.fix.isEmpty, "\(info.identifier)")
        }
    }

    @Test func eachCheckRuleOfTheRulesStandsInCatalog() {
        #expect(Set(RuleID.allCases) == Set(Rules.standard.rules.map(\.id)))
        for id in RuleID.allCases { #expect(RuleCatalog.info(identifier: id.rawValue)?.id == id, "\(id.rawValue)") }
    }

    @Test func idsAreUnique() {
        #expect(Set(catalog.map(\.identifier)).count == catalog.count)
    }

    @Test func eachRuleHasASymbol() {
        for info in catalog { #expect(!info.symbol.isEmpty && info.symbol != "checklist", "\(info.identifier)") }
    }

    @Test func rulesToTheStructureTheAppStandNotOnThePage() {
        // The app still checks building blocks, slide type and motion, but they do not appear on the page (ADR 0038).
        let ids = catalog.map(\.identifier)
        #expect(!ids.contains(RuleID.buildingBlocks.rawValue) && !ids.contains(RuleID.slideType.rawValue))
        #expect(RuleID.buildingBlocks.info.title == "Use building blocks fittingly")
        #expect(!RuleCatalog.isListed(.buildingBlocks) && !RuleCatalog.isListed(.slideType))
        #expect(RuleCatalog.isListed(.textAlternative))
        #expect(RuleGroup.allCases.map(\.name) == ["Structure", "Images and media", "Color and contrast", "Language and links"])
        #expect(!ids.contains(RuleID.motion.rawValue) && !ids.contains("flashing"))
        #expect(RuleID.motion.info.title == "Motion")
    }

    @Test func groupsAreContiguous() {
        // All rules of a group stand together, in the order of the groups.
        let order = catalog.map(\.group).reduce(into: [RuleGroup]()) { if $0.last != $1 { $0.append($1) } }
        #expect(order == RuleGroup.allCases.filter { g in catalog.contains { $0.group == g } })
        #expect(Set(order).count == order.count)
        #expect(RuleGroup.allCases.allSatisfy { g in catalog.contains { $0.group == g } })
    }

    @Test func checkTypeFitsToStepsAndCheck() {
        for info in catalog {
            switch info.checkType {
            case .themselves: #expect(info.id == nil && info.steps.isEmpty, "\(info.identifier)")
            case .automatically, .partially: #expect(info.id != nil && !info.steps.isEmpty, "\(info.identifier)")
            }
        }
        #expect(catalog.contains { $0.checkType == .themselves })
        #expect(RuleCatalog.info(identifier: RuleID.textOnImage.rawValue)?.steps == [.toCheck])
        #expect(RuleCatalog.info(identifier: RuleID.textAlternative.rawValue)?.steps == [.violation])
        #expect(RuleCatalog.info(identifier: RuleID.paragraphs.rawValue)?.checkType == .partially)
    }

    @Test func criteriaWithNumberStepAndLink() {
        for info in catalog {
            for k in info.criteria {
                #expect(k.number.wholeMatch(of: /\d\.\d\.\d+/) != nil, "\(k.number)")
                #expect(["A", "AA", "AAA"].contains(k.step), "\(k.number)")
                #expect(k.url.scheme == "https" && k.url.host == "www.w3.org", "\(k.number)")
            }
        }
    }

    @Test func mappingToWCAG() {
        func numbers(_ id: RuleID) -> [String] { id.info.criteria.map(\.number) }
        #expect(numbers(.textAlternative) == ["1.1.1"])
        #expect(numbers(.slideTitle) == ["2.4.6", "1.3.1"])
        #expect(numbers(.readingOrder) == ["1.3.2"])
        #expect(RuleCatalog.info(identifier: "color-not-alone")?.criteria.map(\.number) == ["1.3.3", "1.4.1"])
        #expect(RuleID.slideType.info.criteria.isEmpty)
    }

    @Test func englishTexts() {
        for info in catalog {
            let de = Localization.$overwritten.withValue("de") { RuleCatalog.info(identifier: info.identifier)! }
            let en = Localization.$overwritten.withValue("en") { RuleCatalog.info(identifier: info.identifier)! }
            if info.id != .video { #expect(de.title != en.title, "Titel \(info.identifier)") }
            #expect(de.check != en.check, "check \(info.identifier)")
            #expect(de.fix != en.fix, "Behebung \(info.identifier)")
            for (d, e) in zip(de.criteria, en.criteria) { #expect(d.name != e.name, "Kriterium \(d.number)") }
        }
        for g in RuleGroup.allCases {
            let de = Localization.$overwritten.withValue("de") { g.name }
            let en = Localization.$overwritten.withValue("en") { g.name }
            #expect(de != en, "Gruppe \(g)")
        }
        for p in [CheckType.automatically, .partially, .themselves] {
            #expect(Localization.$overwritten.withValue("de") { p.name } != Localization.$overwritten.withValue("en") { p.name })
        }
    }
}

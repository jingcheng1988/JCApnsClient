import Testing
@testable import JCApnsClient

@Suite("CertificateType", .serialized)
struct CertificateTypeTests {

    // MARK: - suggestedEnvironment

    @Test("Development 建议 Sandbox")
    func developmentSuggestsSandbox() {
        #expect(CertificateType.development.suggestedEnvironment == .sandbox)
    }

    @Test("Production 建议 Production")
    func productionSuggestsProduction() {
        #expect(CertificateType.production.suggestedEnvironment == .production)
    }

    @Test("Universal 建议 Sandbox")
    func universalSuggestsSandbox() {
        #expect(CertificateType.universal.suggestedEnvironment == .sandbox)
    }

    @Test("Invalid 建议 Sandbox")
    func invalidSuggestsSandbox() {
        #expect(CertificateType.invalid.suggestedEnvironment == .sandbox)
    }

    // MARK: - canSwitchEnvironment

    @Test("Universal 可切换环境")
    func universalCanSwitch() {
        #expect(CertificateType.universal.canSwitchEnvironment == true)
    }

    @Test("Development 不可切换环境")
    func developmentCannotSwitch() {
        #expect(CertificateType.development.canSwitchEnvironment == false)
    }

    @Test("Production 不可切换环境")
    func productionCannotSwitch() {
        #expect(CertificateType.production.canSwitchEnvironment == false)
    }

    @Test("Invalid 不可切换环境")
    func invalidCannotSwitch() {
        #expect(CertificateType.invalid.canSwitchEnvironment == false)
    }
}

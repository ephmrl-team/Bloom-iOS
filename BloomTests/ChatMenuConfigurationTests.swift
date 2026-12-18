//
//  ChatMenuConfigurationTests.swift
//  Bloom
//

@testable import Bloom
import Testing

@Suite("Chat menu layout")
struct ChatMenuConfigurationTests {
    @Test("Delete divider adds its height and spacing to three-row menus")
    func deleteDividerHeight() {
        let configuration = ChatMenuConfiguration()
        let without = configuration.actionsSize(rows: 3, showsDeleteDivider: false)
        let with = configuration.actionsSize(rows: 3, showsDeleteDivider: true)
        let extra = configuration.dividerHeight + configuration.dividerSpacing * 2 + configuration.rowSpacing

        #expect(with.height - without.height == extra)
        #expect(with.width == configuration.menuWidth)
    }
}

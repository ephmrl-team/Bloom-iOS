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

        #expect(abs((with.height - without.height) - extra) < 0.001)
        #expect(with.width == configuration.menuWidth)
    }

    @Test("Delete opens a two-row submenu")
    func deleteSubmenuRows() {
        var actions = ChatMenuActions()
        actions.deleteForEveryone = {}
        actions.deleteForMe = {}
        #expect(actions.rows.contains(.delete))
        #expect(actions.deleteRows == [.deleteForEveryone, .deleteForMe])
    }
}

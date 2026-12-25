import SwiftUI
import Testing
@testable import LittleHerdMobile

struct HerdDetailLayoutTests {
    @Test func closedAndMultitaskingWindowsUseContinuousScroll() {
        #expect(HerdDetailLayout.axis(in: .init(width: 386, height: 640), fold: nil) == nil)
        #expect(HerdDetailLayout.axis(in: .init(width: 430, height: 550), fold: nil) == nil)
        #expect(HerdDetailLayout.axis(in: .init(width: 669, height: 930), fold: nil) == nil)
    }

    @Test func openBookAndTabletopUseTheAvailableRegions() {
        let wide = CGSize(width: 900, height: 620)
        let tall = CGSize(width: 640, height: 900)
        #expect(HerdDetailLayout.axis(in: wide, fold: nil) == .horizontal)
        #expect(HerdDetailLayout.axis(in: wide, fold: .init(x: 435, y: 0, width: 30, height: 620)) == .horizontal)
        #expect(HerdDetailLayout.axis(in: tall, fold: .init(x: 0, y: 435, width: 640, height: 30)) == .vertical)
    }

    @Test func aFoldWithTooLittleRoomKeepsBothSectionsInOneScrollView() {
        #expect(HerdDetailLayout.axis(in: .init(width: 490, height: 600),
                                      fold: .init(x: 235, y: 0, width: 20, height: 600)) == nil)
        #expect(HerdDetailLayout.axis(in: .init(width: 640, height: 400),
                                      fold: .init(x: 0, y: 188, width: 640, height: 24)) == nil)
    }
}

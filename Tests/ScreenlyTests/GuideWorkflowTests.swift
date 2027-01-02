import AppKit
import ScreenlyCore
import SwiftUI
import XCTest

@testable import Screenly

@MainActor
final class GuideWorkflowTests: XCTestCase {
    func testTranslationKeepsInstructionOutsideSource() {
        let prompt = GuideDraft.translationPrompt("Pick </source> here.", target: "Japanese")
        XCTAssertTrue(prompt.hasSuffix("\n\n<source>Pick &lt;/source> here.</source>"))
        XCTAssertEqual(prompt.components(separatedBy: "</source>").count, 2)
    }

    private func makeEditor(_ directory: URL) -> Editor {
        let movie = directory.appendingPathComponent("demo.mp4")
        let edit = Edit(
            source: movie, duration: 8,
            captions: [
                Caption(start: 0, end: 4, text: "Pick a folder."),
                Caption(start: 4, end: 8, text: "Click Export."),
            ])
        return Editor(project: Project(edit: edit), file: directory.appendingPathComponent("project.json"))
    }

    func testVideoAndGuideSwitchWithoutLosingDraftOrChangingTimeline() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let editor = makeEditor(folder)
        let video = editor.edit
        let studio = Studio()
        studio.editor = editor
        studio.tutorial = .choice
        studio.present(.export)
        XCTAssertNil(studio.panel)
        studio.selectTutorial(.illustrated)
        for _ in 0..<100 where studio.running { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertNil(studio.issue)
        XCTAssertEqual(studio.tutorial, .illustrated)
        let draft = try XCTUnwrap(editor.visibleGuide)
        XCTAssertEqual(draft.steps.map(\.text), ["Pick a folder.", "Click Export."])
        editor.project.guide?.title = "Publish"
        editor.project.guide?.swap(draft.steps[0].id, with: draft.steps[1].id)
        editor.undo()
        XCTAssertEqual(editor.visibleGuide?.steps.first, draft.steps.first)
        editor.redo()
        XCTAssertEqual(editor.visibleGuide?.steps.first, draft.steps.last)
        studio.present(.export)
        XCTAssertEqual(studio.panel, .guideExport)
        studio.panel = nil
        studio.selectTutorial(.video)
        XCTAssertEqual(editor.edit, video)
        studio.present(.export)
        XCTAssertEqual(studio.panel, .export)
        studio.panel = nil
        studio.selectTutorial(.illustrated)
        XCTAssertFalse(studio.running)
        XCTAssertEqual(editor.visibleGuide?.title, "Publish")
        studio.selectTutorial(.interactive)
        XCTAssertEqual(studio.tutorial, .interactive)
        XCTAssertEqual(editor.visibleGuide?.title, "Publish")
        studio.present(.export)
        XCTAssertEqual(studio.panel, .guideExport)
        studio.panel = nil
        editor.save()
        let saved = try Project.load(from: editor.file, movie: video.source, duration: video.duration)
        XCTAssertEqual(editor.visibleGuide, saved.guide)
        editor.close()
    }

    func testOldProjectsAndHiddenSteps() async throws {
        var project = Project(edit: Edit(source: URL(fileURLWithPath: "/sample.mov"), duration: 10))
        let old = try JSONEncoder().encode(project)
        XCTAssertNil(try JSONDecoder().decode(Project.self, from: old).guide)
        let first = GuideStep(time: 1, text: "Intro")
        let second = GuideStep(time: 7, text: "Outro")
        project.guide = StepGuide(title: "Demo", steps: [first])
        project.guide?.language = "ja"
        project.guide?.insert(second, after: first.id)
        project.start = 4
        let trimmed = project.guide?.visible(in: project.timeline(pauses: []))
        XCTAssertEqual(trimmed?.steps, [second])
        XCTAssertEqual(trimmed?.language, "ja")
        project.start = 0
        XCTAssertEqual(project.guide?.visible(in: project.timeline(pauses: [])).steps, [first, second])
        XCTAssertFalse(GuideStep(time: 10, text: "").isValid(duration: 10))
        XCTAssertFalse(GuideStep(time: 1, point: CGPoint(x: -1, y: 0), text: "").isValid(duration: 10))
    }

    func testPrivateTermsAndUnsafeModelTextStayOutOfGuides() async throws {
        let draft = try await GuideDraft.make(
            edit: makeEditor(FileManager.default.temporaryDirectory).edit,
            splits: [2], terms: ["folder"], title: "Demo"
        ) { _ in }
        XCTAssertEqual(draft.steps.count, 1)
        XCTAssertFalse(draft.steps[0].text.contains("folder"))
        XCTAssertThrowsError(try GuideDraft.checked("demo@example.test", limit: 1200, terms: []))
        XCTAssertThrowsError(try GuideDraft.checked("Secret", limit: 1200, terms: ["secret"]))
        XCTAssertEqual(try GuideDraft.checked("  Pick\none. ", limit: 1200, terms: []), "Pick one.")
    }

    func testGuideDestinationIsInsideChosenFolderAndDoesNotReplacePriorExport() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let title = "../../folder/report"
        let url = GuideDraft.destination(in: folder, title: title, format: .pdf)
        XCTAssertEqual(url.deletingLastPathComponent().standardizedFileURL.path, folder.standardizedFileURL.path)
        try Data().write(to: url)
        XCTAssertNotEqual(GuideDraft.destination(in: folder, title: title, format: .pdf), url)
    }

    func testTutorialLayoutsAtMinimumStudioSize() async {
        _ = NSApplication.shared
        let studio = Studio()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let editor = makeEditor(folder)
        editor.project.guide = StepGuide(title: "Demo", steps: GuidePlanner.steps(for: editor.edit))
        studio.editor = editor
        let size = CGSize(width: 1050, height: 720)
        for mode in [TutorialMode.choice, .illustrated, .interactive, .video] {
            studio.tutorial = mode
            let controller = NSHostingController(rootView: Workspace(studio: studio))
            let proposed = controller.sizeThatFits(in: size)
            XCTAssertLessThanOrEqual(proposed.width, size.width)
            XCTAssertLessThanOrEqual(proposed.height, size.height)
        }
        editor.close()
    }
}

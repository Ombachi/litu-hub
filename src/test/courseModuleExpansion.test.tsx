import { cleanup, fireEvent, render, screen } from "@testing-library/react";
import { MemoryRouter } from "react-router-dom";
import { afterEach, describe, expect, it, vi } from "vitest";
import CoursePage from "@/pages/CoursePage";

const fixture = vi.hoisted(() => ({ courseId: "course-1", modules: [] as any[] }));
vi.mock("react-router-dom", async (importOriginal) => ({
  ...await importOriginal<typeof import("react-router-dom")>(),
  useParams: () => ({ courseId: fixture.courseId }),
}));
vi.mock("@/hooks/useData", () => ({
  useCourse: () => ({ data: { id: fixture.courseId, title: "Mathematics", code: "MAT" } }),
  useModules: () => ({ data: fixture.modules }),
  useAssignments: () => ({ data: [] }),
  useQuizzes: () => ({ data: [] }),
  useDiscussions: () => ({ data: [] }),
  useMySubmissions: () => ({ data: [] }),
}));
vi.mock("@/hooks/useLessonCompletions", () => ({ useLessonCompletions: () => ({ data: [] }) }));
vi.mock("@/hooks/useRole", () => ({ useRole: () => ({ isCoach: true, role: "tutor", isStudent: false }) }));
vi.mock("@/hooks/useEngagement", () => ({ useEngagementTracker: vi.fn() }));
vi.mock("@/components/course/AnnouncementsTab", () => ({ default: () => null }));
vi.mock("@/components/course/ResourcesTab", () => ({ default: () => null }));
vi.mock("@/components/course/CourseProgressCard", () => ({ default: () => null }));

const modules = [
  { id: "module-1", title: "Module One", lessons: [{ id: "lesson-1", title: "Fractions", type: "reading" }] },
  { id: "module-2", title: "Module Two", lessons: [{ id: "lesson-2", title: "Algebra", type: "reading" }] },
];
const page = () => <MemoryRouter><CoursePage /></MemoryRouter>;
afterEach(cleanup);

describe("course module expansion", () => {
  it("keeps the first module collapsed across refreshed module data", () => {
    fixture.courseId = "course-1";
    fixture.modules = modules;
    const { rerender } = render(page());
    expect(screen.getByRole("link", { name: /Fractions/ })).toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: /Module One/ }));
    fixture.modules = [...modules];
    rerender(page());
    expect(screen.queryByRole("link", { name: /Fractions/ })).not.toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: /Module One/ }));
    expect(screen.getByRole("link", { name: /Fractions/ })).toBeInTheDocument();
  });

  it("allows the last open module to collapse without reopening module one", () => {
    fixture.courseId = "course-1";
    fixture.modules = modules;
    render(page());
    fireEvent.click(screen.getByRole("button", { name: /Module One/ }));
    fireEvent.click(screen.getByRole("button", { name: /Module Two/ }));
    expect(screen.getByRole("link", { name: /Algebra/ })).toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: /Module Two/ }));
    expect(screen.queryByRole("link", { name: /Algebra/ })).not.toBeInTheDocument();
    expect(screen.queryByRole("link", { name: /Fractions/ })).not.toBeInTheDocument();
  });

  it("opens the first module after loading and when navigating to a different course", () => {
    fixture.courseId = "course-1";
    fixture.modules = [];
    const { rerender } = render(page());
    fixture.modules = modules;
    rerender(page());
    expect(screen.getByRole("link", { name: /Fractions/ })).toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: /Module One/ }));
    fixture.courseId = "course-2";
    rerender(page());
    expect(screen.getByRole("link", { name: /Fractions/ })).toBeInTheDocument();
  });
});
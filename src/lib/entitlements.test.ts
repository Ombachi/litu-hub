import { describe, it, expect } from "vitest";
import { canUse, schoolAccess } from "./entitlements";
const now = new Date("2026-11-13T12:00:00Z");
describe("entitlements", () => {
  it("unpaid school cannot broadcast SMS", () => {
    expect(canUse("sms_broadcast", { subscriptionStatus: "canceled", now }).allowed).toBe(false);
  });
  it("paid plan with sms feature unlocks broadcast", () => {
    expect(canUse("sms_broadcast", { subscriptionStatus: "active", planFeatures: ["sms"], now }).allowed).toBe(true);
  });
  it("paid plan without sms feature stays locked", () => {
    expect(canUse("sms_broadcast", { subscriptionStatus: "active", planFeatures: [], now }).reason).toBe("plan_missing_feature");
  });
  it("past_due keeps access for 7 days then locks", () => {
    expect(schoolAccess({ subscriptionStatus: "past_due", periodEnd: "2026-11-10T12:00:00Z", now })).toEqual({ active: true, graceDaysLeft: 4 });
    expect(schoolAccess({ subscriptionStatus: "past_due", periodEnd: "2026-11-05T12:00:00Z", now }).active).toBe(false);
  });
  it("student with overdue fees cannot sit exams", () => {
    expect(canUse("exam_sitting", { subscriptionStatus: "active", isStudent: true, feeStatus: "overdue", now }).reason).toBe("fees_overdue");
    expect(canUse("exam_sitting", { subscriptionStatus: "active", isStudent: true, feeStatus: "partial", now }).allowed).toBe(true);
  });
});

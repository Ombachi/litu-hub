// Pure entitlement resolver: decides which paid features are unlocked from
// the school's subscription and (for students) their fee status.
// Advisory on the client — the server must enforce the same rules.
export type Feature = "sms_broadcast" | "exam_sitting" | "bulk_import" | "ai_tools" | "parent_payments";
export type SubscriptionStatus = "active" | "trialing" | "past_due" | "canceled" | "expired" | "none" | string;
export type StudentFeeStatus = "none" | "paid" | "partial" | "grace" | "overdue" | "blocked";

export const GRACE_DAYS = 7;
/** Features a plan must list in subscription_plans.features to unlock. */
export const PLAN_FEATURES: Partial<Record<Feature, string>> = {
  sms_broadcast: "sms", bulk_import: "bulk_import", ai_tools: "ai",
};

export type EntitlementInput = {
  subscriptionStatus?: SubscriptionStatus | null;
  periodEnd?: string | null;
  trialEndsAt?: string | null;
  planFeatures?: string[] | null;
  feeStatus?: StudentFeeStatus | null;
  isStudent?: boolean;
  now?: Date;
};
export type Decision = { allowed: boolean; reason?: "subscription_inactive" | "plan_missing_feature" | "fees_overdue"; graceDaysLeft?: number };

const DAY = 86_400_000;

export function schoolAccess(i: EntitlementInput): { active: boolean; graceDaysLeft?: number } {
  const now = (i.now ?? new Date()).getTime();
  const s = i.subscriptionStatus ?? "none";
  if (s === "active") {
    if (!i.periodEnd) return { active: true };
    const over = now - new Date(i.periodEnd).getTime();
    if (over <= 0) return { active: true };
    const left = GRACE_DAYS - Math.floor(over / DAY);
    return left > 0 ? { active: true, graceDaysLeft: left } : { active: false };
  }
  if (s === "trialing") return { active: !i.trialEndsAt || new Date(i.trialEndsAt).getTime() > now };
  if (s === "past_due" && i.periodEnd) {
    const left = GRACE_DAYS - Math.floor((now - new Date(i.periodEnd).getTime()) / DAY);
    return left > 0 ? { active: true, graceDaysLeft: left } : { active: false };
  }
  return { active: false };
}

export function canUse(feature: Feature, i: EntitlementInput): Decision {
  const school = schoolAccess(i);
  if (!school.active) return { allowed: false, reason: "subscription_inactive" };
  const required = PLAN_FEATURES[feature];
  if (required && i.subscriptionStatus !== "trialing" && !(i.planFeatures ?? []).includes(required))
    return { allowed: false, reason: "plan_missing_feature" };
  if (feature === "exam_sitting" && i.isStudent && (i.feeStatus === "overdue" || i.feeStatus === "blocked"))
    return { allowed: false, reason: "fees_overdue" };
  return { allowed: true, graceDaysLeft: school.graceDaysLeft };
}

import type { ReactNode } from "react";
import { Lock, Clock } from "lucide-react";
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert";
import { useEntitlements } from "@/hooks/useEntitlements";
import type { Feature } from "@/lib/entitlements";

const COPY = {
  subscription_inactive: ["School subscription inactive", "Renew your school's Litu Hub plan to unlock this feature."],
  plan_missing_feature: ["Not in your plan", "Upgrade your school's plan to use this feature."],
  fees_overdue: ["Fees overdue", "Clear your outstanding fee balance to sit exams. Contact the bursar if you've already paid."],
} as const;

export function FeatureGuard({ feature, children, fallback }: { feature: Feature; children: ReactNode; fallback?: ReactNode }) {
  const { loading, check } = useEntitlements();
  if (loading) return null;
  const d = check(feature);
  if (!d.allowed) {
    if (fallback !== undefined) return <>{fallback}</>;
    const [title, body] = COPY[d.reason!];
    return (
      <Alert variant="destructive">
        <Lock className="h-4 w-4" />
        <AlertTitle>{title}</AlertTitle>
        <AlertDescription>{body}</AlertDescription>
      </Alert>
    );
  }
  return (
    <>
      {d.graceDaysLeft && (
        <Alert className="mb-3">
          <Clock className="h-4 w-4" />
          <AlertTitle>Payment due</AlertTitle>
          <AlertDescription>Access ends in {d.graceDaysLeft} day(s) unless the subscription is renewed.</AlertDescription>
        </Alert>
      )}
      {children}
    </>
  );
}

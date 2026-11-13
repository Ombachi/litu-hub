import { useQuery } from "@tanstack/react-query";
import { supabase } from "@/integrations/supabase/client";
import { useMyInstitution } from "./useInstitution";
import { useMyFeeStatus } from "./useFees";
import { useRole } from "./useRole";
import { canUse, type Feature, type Decision } from "@/lib/entitlements";

/** Live paid-feature access for the signed-in user's school. */
export function useEntitlements() {
  const { data: inst } = useMyInstitution();
  const { isStudent, role } = useRole();
  const isPlatformAdmin = role === "platform_admin";
  const fee = useMyFeeStatus();
  const sub = useQuery({
    queryKey: ["entitlement-sub", inst?.id],
    enabled: !!inst?.id,
    staleTime: 60_000,
    queryFn: async () => {
      const { data, error } = await (supabase as any).from("institution_subscriptions")
        .select("status,current_period_end,trial_ends_at,subscription_plans(features)")
        .eq("institution_id", inst!.id).order("created_at", { ascending: false }).limit(1).maybeSingle();
      if (error) throw error;
      return data;
    },
  });
  const loading = sub.isLoading || fee.isLoading;
  const check = (feature: Feature): Decision => {
    if (isPlatformAdmin) return { allowed: true };
    // If billing data can't be read (e.g. backend offline) don't lock anyone out.
    if (sub.isError) return { allowed: true };
    const s = sub.data;
    const features = s?.subscription_plans?.features;
    return canUse(feature, {
      subscriptionStatus: s?.status ?? "none",
      periodEnd: s?.current_period_end,
      trialEndsAt: s?.trial_ends_at,
      planFeatures: Array.isArray(features) ? features : [],
      feeStatus: fee.data ?? null,
      isStudent,
    });
  };
  return { loading, check };
}

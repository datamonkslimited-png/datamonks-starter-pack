"use client";

import { useState } from "react";
import { useQuery, useMutation, useQueryClient } from "@tanstack/react-query";
import { billingApi } from "@/lib/api";
import { cn, formatCurrency, formatDate } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from "@/components/ui/card";
import { Badge } from "@/components/ui/badge";
import { Skeleton } from "@/components/ui/skeleton";
import { Separator } from "@/components/ui/separator";
import {
  CreditCard,
  Zap,
  Check,
  Smartphone,
  ArrowUpRight,
  Wallet,
  Calendar,
  Receipt,
  Loader2,
  Sparkles,
  MessageSquare,
  BarChart3,
  Plug,
} from "lucide-react";
import type { FeatureAddon, PaymentRecord, Subscription } from "@/types";

export default function BillingPage() {
  const queryClient = useQueryClient();
  const [processingPayment, setProcessingPayment] = useState(false);

  const { data, isLoading } = useQuery({
    queryKey: ["billing"],
    queryFn: async () => {
      const res = await billingApi.summary();
      return res.data.data;
    },
  });

  const toggleAddon = useMutation({
    mutationFn: ({ id, active }: { id: string; active: boolean }) => billingApi.toggleAddon(id, active),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ["billing"] }),
  });

  if (isLoading || !data) {
    return <BillingSkeleton />;
  }

  const { subscription, addons, nextInvoiceAmount, paymentHistory, aiUsagePercent } = data;

  return (
    <div>
      {/* Header */}
      <div className="mb-6">
        <h1 className="text-xl font-bold text-slate-900 dark:text-slate-100">Billing</h1>
        <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">
          Manage your subscription and payments
        </p>
      </div>

      <div className="space-y-6">
        {/* Current Plan */}
        <Card className="border-teal-200 bg-teal-50/50 dark:border-teal-800 dark:bg-teal-900/10">
          <CardContent className="p-6">
            <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
              <div>
                <div className="flex items-center gap-2">
                  <Sparkles className="h-5 w-5 text-teal-600" />
                  <h2 className="text-lg font-bold text-slate-900 dark:text-slate-100">
                    {subscription.plan.charAt(0).toUpperCase() + subscription.plan.slice(1)} Plan
                  </h2>
                  <Badge
                    variant={subscription.status === "active" ? "success" : "warning"}
                    className="text-[10px]"
                  >
                    {subscription.status}
                  </Badge>
                </div>
                <p className="mt-1 text-sm text-slate-600 dark:text-slate-400">
                  Next billing: {formatDate(subscription.currentPeriodEnd)}
                </p>
              </div>
              <Button className="bg-teal-600 hover:bg-teal-700">
                <ArrowUpRight className="mr-1.5 h-4 w-4" />
                Upgrade Plan
              </Button>
            </div>
          </CardContent>
        </Card>

        {/* AI Usage Meter */}
        <Card>
          <CardHeader>
            <div className="flex items-center gap-2">
              <Wallet className="h-5 w-5 text-teal-600" />
              <CardTitle className="text-base">AI Usage</CardTitle>
            </div>
            <CardDescription>Your AI budget consumption this period</CardDescription>
          </CardHeader>
          <CardContent>
            <div className="mb-2 flex items-center justify-between">
              <span className="text-sm text-slate-500">{aiUsagePercent}% used</span>
              <span className="text-sm font-medium">{formatCurrency(nextInvoiceAmount)}</span>
            </div>
            <div className="h-3 w-full overflow-hidden rounded-full bg-slate-200 dark:bg-slate-700">
              <div
                className={cn(
                  "h-full rounded-full transition-all",
                  aiUsagePercent > 80 ? "bg-amber-500" : "bg-teal-600"
                )}
                style={{ width: `${Math.min(aiUsagePercent, 100)}%` }}
              />
            </div>
          </CardContent>
        </Card>

        {/* Feature Add-ons */}
        <Card>
          <CardHeader>
            <div className="flex items-center gap-2">
              <Zap className="h-5 w-5 text-teal-600" />
              <CardTitle className="text-base">Feature Add-ons</CardTitle>
            </div>
            <CardDescription>Enable additional features for your business</CardDescription>
          </CardHeader>
          <CardContent>
            <div className="space-y-3">
              {addons.map((addon: FeatureAddon) => (
                <div
                  key={addon.id}
                  className={cn(
                    "flex items-center justify-between rounded-lg border p-3 transition-colors",
                    addon.isActive
                      ? "border-teal-200 bg-teal-50 dark:border-teal-800 dark:bg-teal-900/10"
                      : "border-slate-200 dark:border-slate-800"
                  )}
                >
                  <div className="flex items-start gap-3">
                    <div
                      className={cn(
                        "rounded-lg p-2",
                        addon.isActive
                          ? "bg-teal-100 dark:bg-teal-900/30"
                          : "bg-slate-100 dark:bg-slate-800"
                      )}
                    >
                      {addon.category === "ai" ? (
                        <Sparkles className="h-4 w-4" />
                      ) : addon.category === "messaging" ? (
                        <MessageSquare className="h-4 w-4" />
                      ) : addon.category === "analytics" ? (
                        <BarChart3 className="h-4 w-4" />
                      ) : (
                        <Plug className="h-4 w-4" />
                      )}
                    </div>
                    <div>
                      <div className="flex items-center gap-2">
                        <p className="text-sm font-medium">{addon.name}</p>
                        {addon.isActive && (
                          <Check className="h-3.5 w-3.5 text-emerald-500" />
                        )}
                      </div>
                      <p className="text-xs text-slate-500">{addon.description}</p>
                      <p className="mt-0.5 text-xs font-semibold text-slate-700 dark:text-slate-300">
                        {formatCurrency(addon.price)}/{addon.billingPeriod}
                      </p>
                    </div>
                  </div>
                  <label className="relative inline-flex cursor-pointer items-center">
                    <input
                      type="checkbox"
                      checked={addon.isActive}
                      onChange={(e) =>
                        toggleAddon.mutate({ id: addon.id, active: e.target.checked })
                      }
                      className="peer sr-only"
                      disabled={toggleAddon.isPending}
                    />
                    <div className="peer h-5 w-9 rounded-full bg-slate-200 after:absolute after:left-[2px] after:top-[2px] after:h-4 after:w-4 after:rounded-full after:bg-white after:transition-all peer-checked:bg-teal-600 peer-checked:after:translate-x-4 peer-focus:ring-2 peer-focus:ring-teal-500 dark:bg-slate-700" />
                  </label>
                </div>
              ))}
            </div>
          </CardContent>
        </Card>

        {/* M-Pesa Payment */}
        <Card>
          <CardHeader>
            <div className="flex items-center gap-2">
              <Smartphone className="h-5 w-5 text-teal-600" />
              <CardTitle className="text-base">Quick Top-up</CardTitle>
            </div>
            <CardDescription>Add credit via M-Pesa</CardDescription>
          </CardHeader>
          <CardContent>
            <div className="flex flex-col gap-3 sm:flex-row">
              <Button
                variant="outline"
                className="border-emerald-200 bg-emerald-50 text-emerald-700 hover:bg-emerald-100 dark:border-emerald-800 dark:bg-emerald-900/20 dark:text-emerald-400"
                onClick={() => setProcessingPayment(true)}
                isLoading={processingPayment}
              >
                <Smartphone className="mr-1.5 h-4 w-4" />
                Pay with M-Pesa
              </Button>
            </div>
            <p className="mt-3 text-xs text-slate-500">
              You will receive an STK push on your registered phone number to complete the payment.
            </p>
          </CardContent>
        </Card>

        {/* Payment History */}
        <Card>
          <CardHeader>
            <div className="flex items-center gap-2">
              <Receipt className="h-5 w-5 text-teal-600" />
              <CardTitle className="text-base">Payment History</CardTitle>
            </div>
          </CardHeader>
          <CardContent>
            {paymentHistory.length === 0 ? (
              <p className="py-4 text-center text-sm text-slate-500">No payments yet</p>
            ) : (
              <div className="space-y-2">
                {paymentHistory.map((payment: PaymentRecord) => (
                  <div
                    key={payment.id}
                    className="flex items-center justify-between rounded-lg border border-slate-100 p-3 dark:border-slate-800"
                  >
                    <div className="flex items-center gap-3">
                      <div
                        className={cn(
                          "rounded-full p-1.5",
                          payment.status === "success"
                            ? "bg-emerald-100 dark:bg-emerald-900/30"
                            : payment.status === "pending"
                            ? "bg-amber-100 dark:bg-amber-900/30"
                            : "bg-red-100 dark:bg-red-900/30"
                        )}
                      >
                        <Receipt
                          className={cn(
                            "h-3.5 w-3.5",
                            payment.status === "success"
                              ? "text-emerald-600"
                              : payment.status === "pending"
                              ? "text-amber-600"
                              : "text-red-600"
                          )}
                        />
                      </div>
                      <div>
                        <p className="text-sm font-medium">{payment.description}</p>
                        <p className="text-xs text-slate-500">{formatDate(payment.createdAt)}</p>
                      </div>
                    </div>
                    <div className="text-right">
                      <p className="text-sm font-semibold">{formatCurrency(payment.amount)}</p>
                      <Badge variant="outline" className="text-[10px]">
                        {payment.status}
                      </Badge>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </CardContent>
        </Card>
      </div>
    </div>
  );
}

function BillingSkeleton() {
  return (
    <div>
      <Skeleton className="mb-6 h-8 w-32" />
      <div className="space-y-4">
        {Array.from({ length: 5 }).map((_, i) => (
          <Skeleton key={i} className="h-40 rounded-xl" />
        ))}
      </div>
    </div>
  );
}

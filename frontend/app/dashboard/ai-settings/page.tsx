"use client";

import { useState, useEffect } from "react";
import { useQuery, useMutation, useQueryClient } from "@tanstack/react-query";
import { aiSettingsApi } from "@/lib/api";
import { cn } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from "@/components/ui/card";
import { Badge } from "@/components/ui/badge";
import { Skeleton } from "@/components/ui/skeleton";
import { Separator } from "@/components/ui/separator";
import {
  Bot,
  Save,
  Sparkles,
  Languages,
  Wallet,
  SlidersHorizontal,
  Check,
  Loader2,
  MessageSquare,
  Repeat,
  ShoppingBag,
  BrainCircuit,
} from "lucide-react";

export default function AISettingsPage() {
  const queryClient = useQueryClient();
  const [saved, setSaved] = useState(false);

  const { data, isLoading } = useQuery({
    queryKey: ["ai-settings"],
    queryFn: async () => {
      const res = await aiSettingsApi.get();
      return res.data.data;
    },
  });

  const updateSettings = useMutation({
    mutationFn: (settings: unknown) => aiSettingsApi.update(settings),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ["ai-settings"] });
      setSaved(true);
      setTimeout(() => setSaved(false), 3000);
    },
  });

  if (isLoading || !data) {
    return <SettingsSkeleton />;
  }

  const { personality, languages, budget, features, systemPrompt } = data;

  return (
    <div>
      {/* Header */}
      <div className="mb-6 flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h1 className="text-xl font-bold text-slate-900 dark:text-slate-100">AI Settings</h1>
          <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">
            Configure your AI assistant behavior and preferences
          </p>
        </div>
        <Button
          onClick={() => updateSettings.mutate(data)}
          isLoading={updateSettings.isPending}
          className="bg-teal-600 hover:bg-teal-700"
        >
          {saved ? (
            <>
              <Check className="mr-1.5 h-4 w-4" />
              Saved
            </>
          ) : (
            <>
              <Save className="mr-1.5 h-4 w-4" />
              Save Changes
            </>
          )}
        </Button>
      </div>

      <div className="space-y-6">
        {/* AI Personality */}
        <Card>
          <CardHeader>
            <div className="flex items-center gap-2">
              <Bot className="h-5 w-5 text-teal-600" />
              <CardTitle className="text-base">AI Personality</CardTitle>
            </div>
            <CardDescription>Customize how your AI assistant interacts with customers</CardDescription>
          </CardHeader>
          <CardContent className="space-y-4">
            <div>
              <label className="mb-1.5 block text-sm font-medium text-slate-700 dark:text-slate-300">
                AI Assistant Name
              </label>
              <Input defaultValue={personality.name} placeholder="e.g., Zuri" />
            </div>

            {/* Tone Slider */}
            <div>
              <div className="mb-1.5 flex items-center justify-between">
                <label className="text-sm font-medium text-slate-700 dark:text-slate-300">Tone</label>
                <span className="text-xs text-slate-500">
                  {personality.tone <= 33 ? "Formal" : personality.tone <= 66 ? "Balanced" : "Casual"}
                </span>
              </div>
              <input
                type="range"
                min="0"
                max="100"
                defaultValue={personality.tone}
                className="h-2 w-full cursor-pointer appearance-none rounded-lg bg-slate-200 accent-teal-600 dark:bg-slate-700"
              />
              <div className="mt-1 flex justify-between text-[10px] text-slate-400">
                <span>Formal</span>
                <span>Casual</span>
              </div>
            </div>

            {/* Strictness Slider */}
            <div>
              <div className="mb-1.5 flex items-center justify-between">
                <label className="text-sm font-medium text-slate-700 dark:text-slate-300">Strictness</label>
                <span className="text-xs text-slate-500">
                  {personality.strictness <= 33 ? "Lenient" : personality.strictness <= 66 ? "Moderate" : "Strict"}
                </span>
              </div>
              <input
                type="range"
                min="0"
                max="100"
                defaultValue={personality.strictness}
                className="h-2 w-full cursor-pointer appearance-none rounded-lg bg-slate-200 accent-teal-600 dark:bg-slate-700"
              />
              <div className="mt-1 flex justify-between text-[10px] text-slate-400">
                <span>Lenient</span>
                <span>Strict</span>
              </div>
            </div>

            <div className="grid gap-4 sm:grid-cols-2">
              <div>
                <label className="mb-1.5 block text-sm font-medium text-slate-700 dark:text-slate-300">
                  Greeting Message
                </label>
                <Input defaultValue={personality.greeting} placeholder="Hello! How can I help?" />
              </div>
              <div>
                <label className="mb-1.5 block text-sm font-medium text-slate-700 dark:text-slate-300">
                  Sign-off Message
                </label>
                <Input defaultValue={personality.signOff} placeholder="Have a great day!" />
              </div>
            </div>
          </CardContent>
        </Card>

        {/* Languages */}
        <Card>
          <CardHeader>
            <div className="flex items-center gap-2">
              <Languages className="h-5 w-5 text-teal-600" />
              <CardTitle className="text-base">Language Support</CardTitle>
            </div>
            <CardDescription>Enable languages for AI communication</CardDescription>
          </CardHeader>
          <CardContent>
            <div className="space-y-3">
              {languages.map((lang: { code: string; name: string; enabled: boolean; isDefault: boolean }) => (
                <div
                  key={lang.code}
                  className="flex items-center justify-between rounded-lg border border-slate-200 p-3 dark:border-slate-800"
                >
                  <div className="flex items-center gap-3">
                    <span className="text-lg">{lang.code === "en" ? "🇬🇧" : lang.code === "sw" ? "🇰🇪" : "🇰🇪"}</span>
                    <div>
                      <p className="text-sm font-medium">{lang.name}</p>
                      <p className="text-xs text-slate-500">{lang.code.toUpperCase()}</p>
                    </div>
                  </div>
                  <div className="flex items-center gap-3">
                    {lang.isDefault && (
                      <Badge variant="secondary" className="text-[10px]">Default</Badge>
                    )}
                    <label className="relative inline-flex cursor-pointer items-center">
                      <input
                        type="checkbox"
                        defaultChecked={lang.enabled}
                        className="peer sr-only"
                      />
                      <div className="peer h-5 w-9 rounded-full bg-slate-200 after:absolute after:left-[2px] after:top-[2px] after:h-4 after:w-4 after:rounded-full after:bg-white after:transition-all peer-checked:bg-teal-600 peer-checked:after:translate-x-4 peer-focus:ring-2 peer-focus:ring-teal-500 dark:bg-slate-700" />
                    </label>
                  </div>
                </div>
              ))}
            </div>
          </CardContent>
        </Card>

        {/* System Prompt */}
        <Card>
          <CardHeader>
            <div className="flex items-center gap-2">
              <Sparkles className="h-5 w-5 text-teal-600" />
              <CardTitle className="text-base">System Prompt</CardTitle>
            </div>
            <CardDescription>Edit the base instructions for your AI assistant</CardDescription>
          </CardHeader>
          <CardContent>
            <textarea
              defaultValue={systemPrompt}
              rows={8}
              className="w-full rounded-lg border border-slate-200 bg-slate-50 p-3 font-mono text-xs leading-relaxed text-slate-700 focus:outline-none focus:ring-1 focus:ring-teal-500 dark:border-slate-800 dark:bg-slate-900 dark:text-slate-300"
            />
            <p className="mt-2 text-[10px] text-slate-400">
              Changes to the system prompt will take effect immediately for new conversations.
            </p>
          </CardContent>
        </Card>

        {/* AI Budget */}
        <Card>
          <CardHeader>
            <div className="flex items-center gap-2">
              <Wallet className="h-5 w-5 text-teal-600" />
              <CardTitle className="text-base">AI Budget</CardTitle>
            </div>
            <CardDescription>Monitor and control your AI usage costs</CardDescription>
          </CardHeader>
          <CardContent>
            <div className="mb-3 flex items-center justify-between">
              <span className="text-sm text-slate-500 dark:text-slate-400">
                Used: <span className="font-semibold text-slate-900 dark:text-slate-100">KES {budget.used.toLocaleString()}</span>
              </span>
              <span className="text-sm text-slate-500 dark:text-slate-400">
                Allocated: <span className="font-semibold">KES {budget.allocated.toLocaleString()}</span>
              </span>
            </div>
            <div className="h-3 w-full overflow-hidden rounded-full bg-slate-200 dark:bg-slate-700">
              <div
                className={cn(
                  "h-full rounded-full transition-all",
                  budget.used / budget.allocated > 0.8 ? "bg-amber-500" : "bg-teal-600"
                )}
                style={{ width: `${Math.min((budget.used / budget.allocated) * 100, 100)}%` }}
              />
            </div>
            <p className="mt-2 text-xs text-slate-500">
              {budget.period.charAt(0).toUpperCase() + budget.period.slice(1)} budget resets on the 1st.
              Alert at {budget.alertThreshold}%.
            </p>
          </CardContent>
        </Card>

        {/* Feature Toggles */}
        <Card>
          <CardHeader>
            <div className="flex items-center gap-2">
              <SlidersHorizontal className="h-5 w-5 text-teal-600" />
              <CardTitle className="text-base">Feature Toggles</CardTitle>
            </div>
            <CardDescription>Enable or disable AI capabilities</CardDescription>
          </CardHeader>
          <CardContent>
            <div className="space-y-4">
              <FeatureToggle
                icon={MessageSquare}
                title="Auto-Reply"
                description="AI automatically responds to incoming messages"
                defaultChecked={features.autoReply}
              />
              <Separator />
              <FeatureToggle
                icon={Repeat}
                title="Follow-ups"
                description="AI sends follow-up messages to engaged customers"
                defaultChecked={features.followUps}
              />
              <Separator />
              <FeatureToggle
                icon={ShoppingBag}
                title="Recommendations"
                description="AI suggests products based on customer preferences"
                defaultChecked={features.recommendations}
              />
              <Separator />
              <FeatureToggle
                icon={BrainCircuit}
                title="Sentiment Analysis"
                description="AI analyzes customer sentiment in conversations"
                defaultChecked={features.sentimentAnalysis}
              />
            </div>
          </CardContent>
        </Card>
      </div>
    </div>
  );
}

function FeatureToggle({
  icon: Icon,
  title,
  description,
  defaultChecked,
}: {
  icon: React.ElementType;
  title: string;
  description: string;
  defaultChecked: boolean;
}) {
  return (
    <div className="flex items-center justify-between">
      <div className="flex items-start gap-3">
        <div className="rounded-lg bg-slate-100 p-2 dark:bg-slate-800">
          <Icon className="h-4 w-4 text-slate-600 dark:text-slate-400" />
        </div>
        <div>
          <p className="text-sm font-medium text-slate-900 dark:text-slate-100">{title}</p>
          <p className="text-xs text-slate-500 dark:text-slate-400">{description}</p>
        </div>
      </div>
      <label className="relative inline-flex cursor-pointer items-center">
        <input type="checkbox" defaultChecked={defaultChecked} className="peer sr-only" />
        <div className="peer h-5 w-9 rounded-full bg-slate-200 after:absolute after:left-[2px] after:top-[2px] after:h-4 after:w-4 after:rounded-full after:bg-white after:transition-all peer-checked:bg-teal-600 peer-checked:after:translate-x-4 peer-focus:ring-2 peer-focus:ring-teal-500 dark:bg-slate-700" />
      </label>
    </div>
  );
}

function SettingsSkeleton() {
  return (
    <div>
      <Skeleton className="mb-6 h-8 w-32" />
      <div className="space-y-4">
        {Array.from({ length: 5 }).map((_, i) => (
          <Skeleton key={i} className="h-48 rounded-xl" />
        ))}
      </div>
    </div>
  );
}

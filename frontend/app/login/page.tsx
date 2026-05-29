"use client";

import { useState, useEffect } from "react";
import { useRouter, useSearchParams } from "next/navigation";
import Link from "next/link";
import { cn } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from "@/components/ui/card";
import { Separator } from "@/components/ui/separator";
import { useAuth } from "@/hooks/use-auth";
import { authApi } from "@/lib/api";
import { Sparkles, Loader2, Mail, Phone, Lock, Eye, EyeOff } from "lucide-react";

export default function LoginPage() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const { login, isAuthenticated, hydrated } = useAuth();
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState("");
  const [loginMethod, setLoginMethod] = useState<"email" | "phone">("email");
  const [showPassword, setShowPassword] = useState(false);

  const [form, setForm] = useState({
    email: "",
    phone: "",
    password: "",
  });

  // Redirect if already authenticated
  useEffect(() => {
    if (hydrated && isAuthenticated) {
      const redirect = searchParams.get("redirect") || "/dashboard/inbox";
      router.replace(redirect);
    }
  }, [hydrated, isAuthenticated, router, searchParams]);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError("");
    setIsLoading(true);

    try {
      const credentials =
        loginMethod === "email"
          ? { email: form.email, password: form.password }
          : { phone: form.phone, password: form.password };

      const response = await authApi.login(credentials);
      const { user, tenant, tokens } = response.data.data;

      // Store auth data
      login(user, tenant, tokens);

      // Set cookies for middleware
      document.cookie = `datamonks-token=${tokens.accessToken}; path=/; max-age=${7 * 24 * 60 * 60}`;
      document.cookie = `datamonks-tenant=${tenant.id}; path=/; max-age=${7 * 24 * 60 * 60}`;
      if (user.branchId) {
        document.cookie = `datamonks-branch=${user.branchId}; path=/; max-age=${7 * 24 * 60 * 60}`;
      }

      const redirect = searchParams.get("redirect") || "/dashboard/inbox";
      router.replace(redirect);
    } catch (err: unknown) {
      const error = err as { response?: { data?: { error?: { message?: string } } } };
      setError(error.response?.data?.error?.message || "Invalid credentials. Please try again.");
    } finally {
      setIsLoading(false);
    }
  };

  if (!hydrated) {
    return (
      <div className="flex h-screen w-screen items-center justify-center">
        <Loader2 className="h-8 w-8 animate-spin text-teal-600" />
      </div>
    );
  }

  return (
    <div className="flex min-h-screen items-center justify-center bg-slate-50 px-4 py-8 dark:bg-slate-950">
      <div className="w-full max-w-sm">
        {/* Logo */}
        <div className="mb-8 flex flex-col items-center">
          <div className="flex h-14 w-14 items-center justify-center rounded-2xl bg-teal-600 shadow-lg shadow-teal-600/20">
            <Sparkles className="h-7 w-7 text-white" />
          </div>
          <h1 className="mt-4 text-2xl font-bold text-slate-900 dark:text-slate-100">
            DataMonks
          </h1>
          <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">
            AI Business Assistant
          </p>
        </div>

        {/* Login Card */}
        <Card className="border-0 shadow-xl shadow-slate-200/50 dark:shadow-none dark:border-slate-800">
          <CardHeader className="pb-3">
            <CardTitle className="text-lg">Welcome back</CardTitle>
            <CardDescription>Sign in to your account</CardDescription>
          </CardHeader>
          <CardContent>
            {/* Login Method Toggle */}
            <div className="mb-4 grid grid-cols-2 gap-1 rounded-lg bg-slate-100 p-1 dark:bg-slate-800">
              <button
                onClick={() => setLoginMethod("email")}
                className={cn(
                  "flex items-center justify-center gap-1.5 rounded-md py-2 text-xs font-medium transition-all",
                  loginMethod === "email"
                    ? "bg-white text-slate-900 shadow-sm dark:bg-slate-700 dark:text-slate-100"
                    : "text-slate-500 hover:text-slate-700 dark:text-slate-400"
                )}
              >
                <Mail className="h-3.5 w-3.5" />
                Email
              </button>
              <button
                onClick={() => setLoginMethod("phone")}
                className={cn(
                  "flex items-center justify-center gap-1.5 rounded-md py-2 text-xs font-medium transition-all",
                  loginMethod === "phone"
                    ? "bg-white text-slate-900 shadow-sm dark:bg-slate-700 dark:text-slate-100"
                    : "text-slate-500 hover:text-slate-700 dark:text-slate-400"
                )}
              >
                <Phone className="h-3.5 w-3.5" />
                Phone
              </button>
            </div>

            {/* Form */}
            <form onSubmit={handleSubmit} className="space-y-3">
              {loginMethod === "email" ? (
                <div className="relative">
                  <Mail className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
                  <Input
                    type="email"
                    placeholder="Enter your email"
                    value={form.email}
                    onChange={(e) => setForm({ ...form, email: e.target.value })}
                    className="pl-10"
                    required
                    autoComplete="email"
                  />
                </div>
              ) : (
                <div className="relative">
                  <Phone className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
                  <Input
                    type="tel"
                    placeholder="+254 712 345 678"
                    value={form.phone}
                    onChange={(e) => setForm({ ...form, phone: e.target.value })}
                    className="pl-10"
                    required
                    autoComplete="tel"
                  />
                </div>
              )}

              <div className="relative">
                <Lock className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
                <Input
                  type={showPassword ? "text" : "password"}
                  placeholder="Enter your password"
                  value={form.password}
                  onChange={(e) => setForm({ ...form, password: e.target.value })}
                  className="pl-10 pr-10"
                  required
                  autoComplete="current-password"
                />
                <button
                  type="button"
                  onClick={() => setShowPassword(!showPassword)}
                  className="absolute right-3 top-1/2 -translate-y-1/2 text-slate-400 hover:text-slate-600"
                >
                  {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                </button>
              </div>

              {error && (
                <p className="rounded-md bg-red-50 px-3 py-2 text-xs text-red-600 dark:bg-red-950/30 dark:text-red-400">
                  {error}
                </p>
              )}

              <Button type="submit" className="w-full bg-teal-600 hover:bg-teal-700" isLoading={isLoading}>
                Sign In
              </Button>
            </form>

            <div className="mt-4 flex items-center justify-between text-xs">
              <Link
                href="/forgot-password"
                className="text-teal-600 hover:underline dark:text-teal-400"
              >
                Forgot password?
              </Link>
              <Link
                href="/register"
                className="text-teal-600 hover:underline dark:text-teal-400"
              >
                Create account
              </Link>
            </div>

            <Separator className="my-4" />

            {/* M-Pesa hint */}
            <p className="text-center text-[10px] text-slate-400 dark:text-slate-500">
              Secure login powered by DataMonks. M-Pesa payments supported.
            </p>
          </CardContent>
        </Card>
      </div>
    </div>
  );
}

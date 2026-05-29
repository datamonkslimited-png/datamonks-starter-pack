"use client";

import * as React from "react";
import { ThemeProvider as NextThemesProvider } from "next-themes";
import { type ThemeProviderProps } from "next-themes";

export function ThemeProvider({ children, ...props }: ThemeProviderProps) {
  return <NextThemesProvider {...props}>{children}</NextThemesProvider>;
}

// Theme toggle hook for components
export function useTheme() {
  const { theme, setTheme, resolvedTheme } = useNextThemes();

  return {
    theme,
    setTheme,
    resolvedTheme,
    isDark: resolvedTheme === "dark",
    toggle: () => setTheme(resolvedTheme === "dark" ? "light" : "dark"),
  };
}

import { useTheme as useNextThemes } from "next-themes";

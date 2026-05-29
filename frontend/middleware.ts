import { NextResponse } from "next/server";
import type { NextRequest } from "next/server";

// Paths that don't require authentication
const publicPaths = ["/login", "/register", "/forgot-password", "/reset-password", "/api"];

// Paths that are always allowed
const staticPaths = ["/_next", "/favicon.ico", "/static"];

export function middleware(request: NextRequest) {
  const { pathname } = request.nextUrl;

  // Allow static files
  if (staticPaths.some((path) => pathname.startsWith(path))) {
    return NextResponse.next();
  }

  // Allow public paths
  if (publicPaths.some((path) => pathname === path || pathname.startsWith(path))) {
    // If user is already logged in and trying to access login, redirect to dashboard
    const token = request.cookies.get("datamonks-token")?.value;
    if (token && pathname === "/login") {
      return NextResponse.redirect(new URL("/dashboard/inbox", request.url));
    }
    return NextResponse.next();
  }

  // Check authentication for dashboard routes
  const token = request.cookies.get("datamonks-token")?.value;

  if (!token) {
    // Store the intended URL for redirect after login
    const loginUrl = new URL("/login", request.url);
    loginUrl.searchParams.set("redirect", pathname);
    return NextResponse.redirect(loginUrl);
  }

  // Add tenant context to headers for server components
  const tenantId = request.cookies.get("datamonks-tenant")?.value;
  const branchId = request.cookies.get("datamonks-branch")?.value;

  const requestHeaders = new Headers(request.headers);
  if (tenantId) {
    requestHeaders.set("x-tenant-id", tenantId);
  }
  if (branchId) {
    requestHeaders.set("x-branch-id", branchId);
  }

  return NextResponse.next({
    request: {
      headers: requestHeaders,
    },
  });
}

// Configure which paths the middleware runs on
export const config = {
  matcher: [
    /*
     * Match all request paths except for the ones starting with:
     * - _next/static (static files)
     * - _next/image (image optimization files)
     * - favicon.ico (favicon file)
     * - public folder
     */
    "/((?!_next/static|_next/image|favicon.ico|.*\\.(?:svg|png|jpg|jpeg|gif|webp)$).*)",
  ],
};

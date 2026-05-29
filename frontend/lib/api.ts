import axios, { AxiosError, AxiosInstance, InternalAxiosRequestConfig } from "axios";
import { useAuthStore } from "@/hooks/use-auth";

const API_BASE_URL = process.env.NEXT_PUBLIC_API_URL || "http://localhost:3001";

// Create axios instance
export const api: AxiosInstance = axios.create({
  baseURL: `${API_BASE_URL}/api`,
  timeout: 30000, // 30s timeout for slow connections
  headers: {
    "Content-Type": "application/json",
    Accept: "application/json",
  },
});

// Request interceptor - add auth token and tenant context
api.interceptors.request.use(
  (config: InternalAxiosRequestConfig) => {
    // Add JWT token
    const tokens = useAuthStore.getState().tokens;
    if (tokens?.accessToken) {
      config.headers.Authorization = `Bearer ${tokens.accessToken}`;
    }

    // Add tenant context header
    const tenantId = useAuthStore.getState().user?.tenantId;
    if (tenantId) {
      config.headers["x-tenant-id"] = tenantId;
    }

    // Add branch context if available
    const branchId = useAuthStore.getState().user?.branchId;
    if (branchId) {
      config.headers["x-branch-id"] = branchId;
    }

    return config;
  },
  (error) => Promise.reject(error)
);

// Response interceptor - handle errors and token refresh
api.interceptors.response.use(
  (response) => response,
  async (error: AxiosError) => {
    const originalRequest = error.config as InternalAxiosRequestConfig & { _retry?: boolean };

    // Handle 401 - try to refresh token
    if (error.response?.status === 401 && !originalRequest._retry) {
      originalRequest._retry = true;

      try {
        const refreshToken = useAuthStore.getState().tokens?.refreshToken;
        if (!refreshToken) {
          useAuthStore.getState().logout();
          if (typeof window !== "undefined") {
            window.location.href = "/login";
          }
          return Promise.reject(error);
        }

        const response = await axios.post(`${API_BASE_URL}/api/auth/refresh`, {
          refreshToken,
        });

        const { accessToken, refreshToken: newRefreshToken } = response.data.data;
        useAuthStore.getState().setTokens({
          accessToken,
          refreshToken: newRefreshToken,
          expiresAt: Date.now() + 3600 * 1000,
        });

        originalRequest.headers.Authorization = `Bearer ${accessToken}`;
        return api(originalRequest);
      } catch (refreshError) {
        useAuthStore.getState().logout();
        if (typeof window !== "undefined") {
          window.location.href = "/login";
        }
        return Promise.reject(refreshError);
      }
    }

    // Handle 403 - forbidden
    if (error.response?.status === 403) {
      console.error("Access forbidden:", error.response.data);
    }

    // Handle network errors (unstable internet)
    if (error.code === "ECONNABORTED" || error.code === "ERR_NETWORK") {
      console.error("Network error - check your connection");
    }

    return Promise.reject(error);
  }
);

// Auth API
export const authApi = {
  login: (credentials: { email?: string; phone?: string; password: string }) =>
    api.post("/auth/login", credentials),

  register: (data: {
    email: string;
    phone?: string;
    password: string;
    firstName: string;
    lastName: string;
    businessName: string;
  }) => api.post("/auth/register", data),

  logout: () => api.post("/auth/logout"),

  me: () => api.get("/auth/me"),

  forgotPassword: (email: string) => api.post("/auth/forgot-password", { email }),

  resetPassword: (token: string, password: string) =>
    api.post("/auth/reset-password", { token, password }),
};

// Conversation API
export const conversationApi = {
  list: (params?: {
    page?: number;
    limit?: number;
    channel?: string;
    status?: string;
    search?: string;
  }) => api.get("/conversations", { params }),

  getById: (id: string) => api.get(`/conversations/${id}`),

  getMessages: (conversationId: string, params?: { page?: number; limit?: number }) =>
    api.get(`/conversations/${conversationId}/messages`, { params }),

  sendMessage: (conversationId: string, content: string) =>
    api.post(`/conversations/${conversationId}/messages`, { content }),

  markAsRead: (conversationId: string) =>
    api.post(`/conversations/${conversationId}/read`),

  updateStatus: (conversationId: string, status: string) =>
    api.patch(`/conversations/${conversationId}/status`, { status }),

  assign: (conversationId: string, userId: string) =>
    api.post(`/conversations/${conversationId}/assign`, { userId }),
};

// Order API
export const orderApi = {
  list: (params?: {
    page?: number;
    limit?: number;
    status?: string;
    search?: string;
    startDate?: string;
    endDate?: string;
  }) => api.get("/orders", { params }),

  getById: (id: string) => api.get(`/orders/${id}`),

  updateStatus: (id: string, status: string) =>
    api.patch(`/orders/${id}/status`, { status }),

  create: (data: unknown) => api.post("/orders", data),
};

// Booking API
export const bookingApi = {
  list: (params?: {
    page?: number;
    limit?: number;
    status?: string;
    date?: string;
    serviceId?: string;
  }) => api.get("/bookings", { params }),

  getById: (id: string) => api.get(`/bookings/${id}`),

  create: (data: unknown) => api.post("/bookings", data),

  updateStatus: (id: string, status: string) =>
    api.patch(`/bookings/${id}/status`, { status }),

  getServices: () => api.get("/bookings/services"),
};

// Analytics API
export const analyticsApi = {
  summary: (params?: { period?: string; startDate?: string; endDate?: string }) =>
    api.get("/analytics/summary", { params }),

  revenue: (params?: { period?: string; days?: number }) =>
    api.get("/analytics/revenue", { params }),

  aiUsage: (params?: { period?: string }) => api.get("/analytics/ai-usage", { params }),

  channels: (params?: { period?: string }) => api.get("/analytics/channels", { params }),

  topProducts: (params?: { period?: string; limit?: number }) =>
    api.get("/analytics/top-products", { params }),
};

// AI Settings API
export const aiSettingsApi = {
  get: () => api.get("/ai-settings"),

  update: (data: unknown) => api.patch("/ai-settings", data),

  updatePersonality: (data: unknown) => api.patch("/ai-settings/personality", data),

  updateFeatures: (data: unknown) => api.patch("/ai-settings/features", data),

  updateBudget: (data: unknown) => api.patch("/ai-settings/budget", data),

  getQuickReplies: () => api.get("/ai-settings/quick-replies"),

  createQuickReply: (data: unknown) => api.post("/ai-settings/quick-replies", data),
};

// Billing API
export const billingApi = {
  summary: () => api.get("/billing/summary"),

  getAddons: () => api.get("/billing/addons"),

  toggleAddon: (addonId: string, active: boolean) =>
    api.patch(`/billing/addons/${addonId}`, { active }),

  getPaymentHistory: (params?: { page?: number; limit?: number }) =>
    api.get("/billing/payments", { params }),

  createPayment: (data: { amount: number; method: string; phoneNumber?: string }) =>
    api.post("/billing/payments", data),

  getPlans: () => api.get("/billing/plans"),

  upgrade: (planId: string) => api.post("/billing/upgrade", { planId }),
};

// Settings API
export const settingsApi = {
  getProfile: () => api.get("/settings/profile"),

  updateProfile: (data: unknown) => api.patch("/settings/profile", data),

  getBranches: () => api.get("/settings/branches"),

  createBranch: (data: unknown) => api.post("/settings/branches", data),

  updateBranch: (id: string, data: unknown) => api.patch(`/settings/branches/${id}`, data),

  getTeamMembers: () => api.get("/settings/team"),

  inviteTeamMember: (data: unknown) => api.post("/settings/team/invite", data),

  updateTeamMember: (id: string, data: unknown) =>
    api.patch(`/settings/team/${id}`, data),

  removeTeamMember: (id: string) => api.delete(`/settings/team/${id}`),
};

export default api;

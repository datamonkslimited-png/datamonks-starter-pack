// ===== AUTH TYPES =====

export interface User {
  id: string;
  email: string;
  phone?: string;
  firstName: string;
  lastName: string;
  avatar?: string;
  role: UserRole;
  tenantId: string;
  branchId?: string;
  createdAt: string;
  updatedAt: string;
}

export type UserRole = "owner" | "admin" | "manager" | "staff";

export interface Tenant {
  id: string;
  name: string;
  slug: string;
  logo?: string;
  plan: PlanTier;
  settings: TenantSettings;
  branches: Branch[];
  createdAt: string;
}

export type PlanTier = "free" | "starter" | "growth" | "enterprise";

export interface TenantSettings {
  currency: string;
  timezone: string;
  languages: string[];
  aiEnabled: boolean;
  autoReply: boolean;
  followUps: boolean;
  recommendations: boolean;
}

export interface Branch {
  id: string;
  name: string;
  address?: string;
  phone?: string;
  isMain: boolean;
  createdAt: string;
}

export interface LoginCredentials {
  email?: string;
  phone?: string;
  password: string;
}

export interface AuthTokens {
  accessToken: string;
  refreshToken: string;
  expiresAt: number;
}

// ===== CONVERSATION & MESSAGING TYPES =====

export type MessageChannel = "whatsapp" | "instagram" | "messenger" | "sms" | "web";

export type ConversationStatus = "active" | "resolved" | "archived" | "spam";

export type MessageSender = "customer" | "ai" | "human" | "system";

export type AIHandoffStatus = "ai" | "human" | "pending";

export interface Conversation {
  id: string;
  customer: Customer;
  channel: MessageChannel;
  status: ConversationStatus;
  handoffStatus: AIHandoffStatus;
  lastMessage?: Message;
  unreadCount: number;
  assignedTo?: string;
  tags: string[];
  createdAt: string;
  updatedAt: string;
}

export interface Customer {
  id: string;
  name: string;
  phone?: string;
  email?: string;
  avatar?: string;
  channelId: string;
  channel: MessageChannel;
  metadata?: Record<string, unknown>;
  createdAt: string;
}

export interface Message {
  id: string;
  conversationId: string;
  content: string;
  sender: MessageSender;
  senderName?: string;
  attachments?: Attachment[];
  quickReplyId?: string;
  createdAt: string;
  updatedAt: string;
}

export interface Attachment {
  id: string;
  type: "image" | "video" | "document" | "audio";
  url: string;
  name: string;
  size: number;
  mimeType: string;
}

export interface QuickReply {
  id: string;
  title: string;
  content: string;
  category: string;
  tenantId: string;
}

// ===== ORDER TYPES =====

export type OrderStatus = "pending" | "paid" | "processing" | "shipped" | "delivered" | "cancelled" | "refunded";

export type PaymentMethod = "mpesa" | "card" | "cash" | "bank_transfer";

export interface Order {
  id: string;
  orderNumber: string;
  customer: Customer;
  items: OrderItem[];
  subtotal: number;
  tax: number;
  discount: number;
  total: number;
  status: OrderStatus;
  paymentMethod: PaymentMethod;
  paymentStatus: "pending" | "paid" | "failed" | "refunded";
  deliveryAddress?: string;
  deliveryNotes?: string;
  assignedTo?: string;
  branchId?: string;
  createdAt: string;
  updatedAt: string;
}

export interface OrderItem {
  id: string;
  productId: string;
  productName: string;
  quantity: number;
  unitPrice: number;
  total: number;
  variant?: string;
}

// ===== BOOKING TYPES =====

export type BookingStatus = "pending" | "confirmed" | "completed" | "cancelled" | "no_show";

export interface Booking {
  id: string;
  customer: Customer;
  service: Service;
  staffId?: string;
  staffName?: string;
  branchId?: string;
  status: BookingStatus;
  startTime: string;
  endTime: string;
  notes?: string;
  createdAt: string;
  updatedAt: string;
}

export interface Service {
  id: string;
  name: string;
  duration: number;
  price: number;
  color: string;
  description?: string;
  tenantId: string;
}

// ===== PRODUCT TYPES =====

export interface Product {
  id: string;
  name: string;
  description?: string;
  price: number;
  cost?: number;
  sku?: string;
  category: string;
  image?: string;
  stock: number;
  isActive: boolean;
  tenantId: string;
  createdAt: string;
  updatedAt: string;
}

// ===== ANALYTICS TYPES =====

export interface DashboardKPIs {
  revenue: number;
  revenueChange: number;
  orders: number;
  ordersChange: number;
  conversations: number;
  conversationsChange: number;
  conversionRate: number;
  conversionRateChange: number;
}

export interface RevenueDataPoint {
  date: string;
  revenue: number;
  orders: number;
}

export interface AIUsageDataPoint {
  date: string;
  model: string;
  tokens: number;
  cost: number;
}

export interface ChannelBreakdown {
  channel: MessageChannel;
  conversations: number;
  conversions: number;
  revenue: number;
}

export interface TopProduct {
  productId: string;
  productName: string;
  quantity: number;
  revenue: number;
}

export interface AnalyticsSummary {
  kpis: DashboardKPIs;
  revenueChart: RevenueDataPoint[];
  aiUsage: AIUsageDataPoint[];
  channelBreakdown: ChannelBreakdown[];
  topProducts: TopProduct[];
}

// ===== AI SETTINGS TYPES =====

export interface AISettings {
  personality: AIPersonality;
  languages: SupportedLanguage[];
  budget: AIBudget;
  features: AIFeatures;
  systemPrompt: string;
  customPrompts: CustomPrompt[];
  tenantId: string;
  updatedAt: string;
}

export interface AIPersonality {
  name: string;
  tone: number;
  strictness: number;
  greeting: string;
  signOff: string;
}

export interface SupportedLanguage {
  code: string;
  name: string;
  enabled: boolean;
  isDefault: boolean;
}

export interface AIBudget {
  allocated: number;
  used: number;
  period: "monthly" | "daily";
  alertThreshold: number;
}

export interface AIFeatures {
  autoReply: boolean;
  followUps: boolean;
  recommendations: boolean;
  upselling: boolean;
  sentimentAnalysis: boolean;
  autoHandoff: boolean;
}

export interface CustomPrompt {
  id: string;
  name: string;
  trigger: string;
  content: string;
  isActive: boolean;
}

// ===== BILLING TYPES =====

export interface Subscription {
  id: string;
  plan: PlanTier;
  status: "active" | "trialing" | "past_due" | "cancelled";
  currentPeriodStart: string;
  currentPeriodEnd: string;
  cancelAtPeriodEnd: boolean;
  trialEndsAt?: string;
}

export interface FeatureAddon {
  id: string;
  name: string;
  description: string;
  price: number;
  billingPeriod: "monthly" | "yearly";
  isActive: boolean;
  category: "ai" | "messaging" | "analytics" | "integrations";
}

export interface PaymentRecord {
  id: string;
  amount: number;
  currency: string;
  method: PaymentMethod;
  status: "success" | "pending" | "failed";
  description: string;
  reference?: string;
  createdAt: string;
}

export interface BillingSummary {
  subscription: Subscription;
  addons: FeatureAddon[];
  nextInvoiceAmount: number;
  paymentHistory: PaymentRecord[];
  aiUsagePercent: number;
}

// ===== TEAM TYPES =====

export interface TeamMember {
  id: string;
  user: User;
  role: UserRole;
  branchId?: string;
  permissions: Permission[];
  isActive: boolean;
  joinedAt: string;
}

export type Permission =
  | "inbox:read"
  | "inbox:write"
  | "inbox:delete"
  | "orders:read"
  | "orders:write"
  | "orders:delete"
  | "bookings:read"
  | "bookings:write"
  | "bookings:delete"
  | "analytics:read"
  | "settings:read"
  | "settings:write"
  | "billing:read"
  | "billing:write"
  | "team:read"
  | "team:write"
  | "ai:read"
  | "ai:write";

// ===== SOCKET EVENT TYPES =====

export interface ServerToClientEvents {
  "message:new": (message: Message) => void;
  "message:updated": (message: Message) => void;
  "conversation:updated": (conversation: Conversation) => void;
  "conversation:typing": (data: { conversationId: string; userId: string }) => void;
  "order:updated": (order: Order) => void;
  "booking:updated": (booking: Booking) => void;
  "notification:new": (notification: Notification) => void;
  "ai:handoff": (data: { conversationId: string; status: AIHandoffStatus }) => void;
  "connect_error": (error: Error) => void;
}

export interface ClientToServerEvents {
  "message:send": (data: { conversationId: string; content: string }) => void;
  "message:typing": (data: { conversationId: string }) => void;
  "conversation:join": (conversationId: string) => void;
  "conversation:leave": (conversationId: string) => void;
  "conversation:read": (conversationId: string) => void;
  "ai:handoff": (data: { conversationId: string; status: AIHandoffStatus }) => void;
}

export interface Notification {
  id: string;
  title: string;
  body: string;
  type: "message" | "order" | "booking" | "system" | "alert";
  read: boolean;
  data?: Record<string, unknown>;
  createdAt: string;
}

// ===== API RESPONSE TYPES =====

export interface ApiResponse<T> {
  success: boolean;
  data: T;
  message?: string;
  meta?: PaginationMeta;
}

export interface PaginationMeta {
  page: number;
  limit: number;
  total: number;
  totalPages: number;
}

export interface ApiError {
  success: false;
  error: {
    code: string;
    message: string;
    details?: Record<string, string[]>;
  };
}

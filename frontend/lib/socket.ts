import { io, Socket } from "socket.io-client";
import { useAuthStore } from "@/hooks/use-auth";
import type { ServerToClientEvents, ClientToServerEvents } from "@/types";

const SOCKET_URL = process.env.NEXT_PUBLIC_SOCKET_URL || "http://localhost:3001";

let socket: Socket<ServerToClientEvents, ClientToServerEvents> | null = null;

export function getSocket(): Socket<ServerToClientEvents, ClientToServerEvents> | null {
  if (typeof window === "undefined") return null;
  return socket;
}

export function initSocket(): Socket<ServerToClientEvents, ClientToServerEvents> | null {
  if (typeof window === "undefined") return null;

  if (socket?.connected) {
    return socket;
  }

  const tokens = useAuthStore.getState().tokens;
  if (!tokens?.accessToken) {
    console.warn("No auth token available for socket connection");
    return null;
  }

  socket = io(SOCKET_URL, {
    auth: {
      token: tokens.accessToken,
    },
    transports: ["websocket", "polling"],
    reconnection: true,
    reconnectionAttempts: 10,
    reconnectionDelay: 1000,
    reconnectionDelayMax: 30000,
    randomizationFactor: 0.5,
    timeout: 20000,
    // Optimize for unstable internet
    upgrade: true,
    rememberUpgrade: true,
    // Force new connection for tenant context changes
    forceNew: false,
  });

  socket.on("connect", () => {
    console.log("Socket connected:", socket?.id);
  });

  socket.on("disconnect", (reason) => {
    console.log("Socket disconnected:", reason);

    // Reconnect on specific disconnect reasons
    if (reason === "io server disconnect") {
      // Server forced disconnect, need to reconnect manually
      const newTokens = useAuthStore.getState().tokens;
      if (newTokens?.accessToken) {
        socket?.connect();
      }
    }
  });

  socket.on("connect_error", (error) => {
    console.error("Socket connection error:", error.message);

    // If auth error, try refreshing token
    if (error.message.includes("auth")) {
      // Token might be expired, user will be redirected by API interceptor
    }
  });

  socket.on("reconnect", (attemptNumber) => {
    console.log("Socket reconnected after", attemptNumber, "attempts");
  });

  socket.on("reconnect_attempt", (attemptNumber) => {
    console.log("Socket reconnection attempt:", attemptNumber);
  });

  socket.on("reconnect_error", (error) => {
    console.error("Socket reconnection error:", error.message);
  });

  socket.on("reconnect_failed", () => {
    console.error("Socket reconnection failed after all attempts");
  });

  return socket;
}

export function disconnectSocket(): void {
  if (socket) {
    socket.disconnect();
    socket = null;
  }
}

export function reconnectSocket(): void {
  disconnectSocket();
  initSocket();
}

// Typed socket event emitters
export function emitSendMessage(conversationId: string, content: string): void {
  socket?.emit("message:send", { conversationId, content });
}

export function emitTyping(conversationId: string): void {
  socket?.emit("message:typing", { conversationId });
}

export function emitJoinConversation(conversationId: string): void {
  socket?.emit("conversation:join", conversationId);
}

export function emitLeaveConversation(conversationId: string): void {
  socket?.emit("conversation:leave", conversationId);
}

export function emitMarkAsRead(conversationId: string): void {
  socket?.emit("conversation:read", conversationId);
}

export function emitAIHandoff(conversationId: string, status: "ai" | "human" | "pending"): void {
  socket?.emit("ai:handoff", { conversationId, status });
}

// Socket connection status
export function isSocketConnected(): boolean {
  return socket?.connected ?? false;
}

// Get socket ID
export function getSocketId(): string | undefined {
  return socket?.id;
}

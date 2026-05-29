"use client";

import { useQuery, useMutation, useQueryClient } from "@tanstack/react-query";
import { useCallback, useEffect } from "react";
import { conversationApi } from "@/lib/api";
import { useSocket } from "@/hooks/use-socket";
import type { Conversation, Message } from "@/types";

const CONVERSATIONS_KEY = "conversations";
const MESSAGES_KEY = "messages";

interface UseConversationsOptions {
  status?: string;
  channel?: string;
  search?: string;
  page?: number;
  limit?: number;
}

export function useConversations(options: UseConversationsOptions = {}) {
  const queryClient = useQueryClient();
  const { listen } = useSocket();

  const { data, isLoading, error, refetch } = useQuery({
    queryKey: [CONVERSATIONS_KEY, options],
    queryFn: async () => {
      const response = await conversationApi.list(options);
      return response.data;
    },
    refetchInterval: 30000, // Fallback polling every 30s for unreliable websockets
    staleTime: 10000,
  });

  // Listen for real-time conversation updates
  useEffect(() => {
    const unsub = listen("conversation:updated", (updated: Conversation) => {
      queryClient.setQueryData([CONVERSATIONS_KEY, options], (old: unknown) => {
        if (!old || typeof old !== "object" || !("data" in old)) return old;
        const oldData = old as { data: Conversation[] };
        return {
          ...oldData,
          data: oldData.data.map((c: Conversation) =>
            c.id === updated.id ? { ...c, ...updated } : c
          ),
        };
      });
    });

    return unsub;
  }, [listen, queryClient, options]);

  // Listen for new messages to update conversation list
  useEffect(() => {
    const unsub = listen("message:new", (message: Message) => {
      queryClient.invalidateQueries({ queryKey: [CONVERSATIONS_KEY, options] });
    });

    return unsub;
  }, [listen, queryClient, options]);

  const markAsRead = useMutation({
    mutationFn: (conversationId: string) => conversationApi.markAsRead(conversationId),
    onSuccess: (_, conversationId) => {
      queryClient.setQueryData([CONVERSATIONS_KEY, options], (old: unknown) => {
        if (!old || typeof old !== "object" || !("data" in old)) return old;
        const oldData = old as { data: Conversation[] };
        return {
          ...oldData,
          data: oldData.data.map((c: Conversation) =>
            c.id === conversationId ? { ...c, unreadCount: 0 } : c
          ),
        };
      });
    },
  });

  const updateStatus = useMutation({
    mutationFn: ({ id, status }: { id: string; status: string }) =>
      conversationApi.updateStatus(id, status),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: [CONVERSATIONS_KEY] });
    },
  });

  return {
    conversations: data?.data ?? [],
    meta: data?.meta,
    isLoading,
    error,
    refetch,
    markAsRead: markAsRead.mutate,
    updateStatus: updateStatus.mutate,
  };
}

export function useConversationMessages(conversationId: string | null) {
  const queryClient = useQueryClient();
  const { listen, emit } = useSocket();

  const { data, isLoading, error, refetch } = useQuery({
    queryKey: [MESSAGES_KEY, conversationId],
    queryFn: async () => {
      if (!conversationId) return { data: [] };
      const response = await conversationApi.getMessages(conversationId);
      return response.data;
    },
    enabled: !!conversationId,
    staleTime: 5000,
  });

  // Join conversation room when active
  useEffect(() => {
    if (!conversationId) return;

    emit("conversation:join", conversationId);

    return () => {
      emit("conversation:leave", conversationId);
    };
  }, [conversationId, emit]);

  // Listen for real-time messages
  useEffect(() => {
    if (!conversationId) return () => {};

    const unsub = listen("message:new", (message: Message) => {
      if (message.conversationId !== conversationId) return;

      queryClient.setQueryData([MESSAGES_KEY, conversationId], (old: unknown) => {
        if (!old || typeof old !== "object" || !("data" in old)) return old;
        const oldData = old as { data: Message[] };
        return {
          ...oldData,
          data: [...oldData.data, message],
        };
      });
    });

    return unsub;
  }, [listen, conversationId, queryClient]);

  const sendMessage = useMutation({
    mutationFn: (content: string) => {
      if (!conversationId) throw new Error("No conversation selected");
      return conversationApi.sendMessage(conversationId, content);
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: [MESSAGES_KEY, conversationId] });
    },
  });

  const sendSocketMessage = useCallback(
    (content: string) => {
      if (!conversationId) return;
      emit("message:send", { conversationId, content });
    },
    [conversationId, emit]
  );

  return {
    messages: data?.data ?? [],
    isLoading,
    error,
    refetch,
    sendMessage: sendMessage.mutate,
    sendSocketMessage,
  };
}

export function useConversationDetail(conversationId: string | null) {
  const { data, isLoading, error } = useQuery({
    queryKey: [CONVERSATIONS_KEY, "detail", conversationId],
    queryFn: async () => {
      if (!conversationId) return null;
      const response = await conversationApi.getById(conversationId);
      return response.data;
    },
    enabled: !!conversationId,
    staleTime: 30000,
  });

  return {
    conversation: data?.data ?? null,
    isLoading,
    error,
  };
}

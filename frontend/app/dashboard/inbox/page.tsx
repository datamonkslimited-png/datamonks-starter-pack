"use client";

import { useState, useCallback } from "react";
import { useSearchParams } from "next/navigation";
import { useConversations } from "@/hooks/use-conversations";
import { ConversationList } from "@/components/conversation-list";
import { ChatView } from "@/components/chat-view";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import type { Conversation } from "@/types";
import { cn } from "@/lib/utils";
import { Loader2, MessageSquare } from "lucide-react";

export default function InboxPage() {
  const searchParams = useSearchParams();
  const initialStatus = searchParams.get("status") || undefined;
  const [selectedConv, setSelectedConv] = useState<Conversation | null>(null);
  const [showMobileChat, setShowMobileChat] = useState(false);

  const { conversations, isLoading, markAsRead } = useConversations({
    status: initialStatus,
    limit: 50,
  });

  const totalUnread = conversations.reduce((sum, c) => sum + c.unreadCount, 0);

  const handleSelect = useCallback(
    (conv: Conversation) => {
      setSelectedConv(conv);
      setShowMobileChat(true);
      if (conv.unreadCount > 0) {
        markAsRead(conv.id);
      }
    },
    [markAsRead]
  );

  const handleBack = useCallback(() => {
    setShowMobileChat(false);
    setSelectedConv(null);
  }, []);

  return (
    <div className="flex h-[calc(100vh-8rem)] flex-col lg:h-[calc(100vh-6.5rem)]">
      {/* Header */}
      <div className="mb-4 flex items-center justify-between">
        <div className="flex items-center gap-3">
          <h1 className="text-xl font-bold text-slate-900 dark:text-slate-100">
            Inbox
          </h1>
          {totalUnread > 0 && (
            <Badge variant="default" className="bg-teal-600">
              {totalUnread} new
            </Badge>
          )}
        </div>
        <div className="flex items-center gap-2">
          <Button variant="outline" size="sm" className="hidden sm:flex">
            <MessageSquare className="mr-1.5 h-3.5 w-3.5" />
            All Messages
          </Button>
        </div>
      </div>

      {/* Split Pane */}
      <div className="flex flex-1 overflow-hidden rounded-xl border border-slate-200 bg-white shadow-sm dark:border-slate-800 dark:bg-slate-950">
        {/* Conversation List - Hidden on mobile when chat is open */}
        <div
          className={cn(
            "w-full lg:w-80 xl:w-96 lg:border-r lg:border-slate-200 dark:lg:border-slate-800",
            showMobileChat && "hidden lg:block"
          )}
        >
          <ConversationList
            conversations={conversations}
            selectedId={selectedConv?.id || null}
            onSelect={handleSelect}
            isLoading={isLoading}
          />
        </div>

        {/* Chat View */}
        <div
          className={cn(
            "hidden flex-1 lg:block",
            showMobileChat && "block"
          )}
        >
          {selectedConv ? (
            <ChatView
              conversation={selectedConv}
              onBack={handleBack}
              isMobile={showMobileChat}
            />
          ) : (
            <EmptyState />
          )}
        </div>
      </div>
    </div>
  );
}

function EmptyState() {
  return (
    <div className="flex h-full flex-col items-center justify-center p-8 text-center">
      <div className="flex h-16 w-16 items-center justify-center rounded-2xl bg-slate-100 dark:bg-slate-800">
        <MessageSquare className="h-8 w-8 text-slate-400" />
      </div>
      <h3 className="mt-4 text-sm font-medium text-slate-900 dark:text-slate-100">
        Select a conversation
      </h3>
      <p className="mt-1 max-w-xs text-xs text-slate-500 dark:text-slate-400">
        Choose a conversation from the list to start messaging or let AI handle it automatically.
      </p>
    </div>
  );
}

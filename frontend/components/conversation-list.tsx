"use client";

import { useState } from "react";
import { cn } from "@/lib/utils";
import { formatDate, truncateText } from "@/lib/utils";
import { Input } from "@/components/ui/input";
import { Badge } from "@/components/ui/badge";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { ScrollArea } from "@/components/ui/scroll-area";
import { Skeleton } from "@/components/ui/skeleton";
import { Search, MessageCircle, Instagram, Facebook, MessageSquare, Globe } from "lucide-react";
import type { Conversation, MessageChannel } from "@/types";

interface ConversationListProps {
  conversations: Conversation[];
  selectedId: string | null;
  onSelect: (conversation: Conversation) => void;
  isLoading?: boolean;
}

const channelIcons: Record<MessageChannel, React.ElementType> = {
  whatsapp: MessageCircle,
  instagram: Instagram,
  messenger: Facebook,
  sms: MessageSquare,
  web: Globe,
};

const channelColors: Record<MessageChannel, string> = {
  whatsapp: "bg-emerald-500",
  instagram: "bg-pink-500",
  messenger: "bg-sky-500",
  sms: "bg-amber-500",
  web: "bg-slate-500",
};

export function ConversationList({
  conversations,
  selectedId,
  onSelect,
  isLoading,
}: ConversationListProps) {
  const [search, setSearch] = useState("");
  const [channelFilter, setChannelFilter] = useState<string>("all");

  const filtered = conversations.filter((conv) => {
    const matchesSearch =
      !search ||
      conv.customer.name.toLowerCase().includes(search.toLowerCase()) ||
      conv.lastMessage?.content.toLowerCase().includes(search.toLowerCase());
    const matchesChannel = channelFilter === "all" || conv.channel === channelFilter;
    return matchesSearch && matchesChannel;
  });

  if (isLoading) {
    return (
      <div className="flex h-full flex-col">
        <div className="border-b border-slate-200 p-3 dark:border-slate-800">
          <Skeleton className="h-9 w-full" />
        </div>
        <div className="flex-1 space-y-2 p-3">
          {Array.from({ length: 6 }).map((_, i) => (
            <div key={i} className="flex items-center gap-3 rounded-lg p-2">
              <Skeleton className="h-10 w-10 rounded-full" />
              <div className="flex-1 space-y-2">
                <Skeleton className="h-4 w-3/4" />
                <Skeleton className="h-3 w-1/2" />
              </div>
            </div>
          ))}
        </div>
      </div>
    );
  }

  return (
    <div className="flex h-full flex-col">
      {/* Search */}
      <div className="border-b border-slate-200 p-3 dark:border-slate-800">
        <div className="relative">
          <Search className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
          <Input
            placeholder="Search conversations..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="pl-9 text-sm"
          />
        </div>
        {/* Channel Filters */}
        <div className="mt-2 flex gap-1 overflow-x-auto pb-1 scrollbar-none">
          {(["all", "whatsapp", "instagram", "messenger", "sms"] as const).map((ch) => (
            <button
              key={ch}
              onClick={() => setChannelFilter(ch)}
              className={cn(
                "shrink-0 rounded-full px-2.5 py-0.5 text-xs font-medium transition-colors",
                channelFilter === ch
                  ? "bg-teal-100 text-teal-700 dark:bg-teal-900/30 dark:text-teal-400"
                  : "bg-slate-100 text-slate-600 hover:bg-slate-200 dark:bg-slate-800 dark:text-slate-400 dark:hover:bg-slate-700"
              )}
            >
              {ch === "all" ? "All" : ch.charAt(0).toUpperCase() + ch.slice(1)}
            </button>
          ))}
        </div>
      </div>

      {/* Conversations */}
      <ScrollArea className="flex-1">
        <div className="divide-y divide-slate-100 dark:divide-slate-800">
          {filtered.length === 0 ? (
            <div className="flex flex-col items-center justify-center py-12 text-center">
              <MessageCircle className="mb-2 h-8 w-8 text-slate-300 dark:text-slate-700" />
              <p className="text-sm text-slate-500 dark:text-slate-400">No conversations found</p>
            </div>
          ) : (
            filtered.map((conv) => {
              const ChannelIcon = channelIcons[conv.channel];
              const isSelected = conv.id === selectedId;

              return (
                <button
                  key={conv.id}
                  onClick={() => onSelect(conv)}
                  className={cn(
                    "flex w-full items-start gap-3 p-3 text-left transition-colors hover:bg-slate-50 dark:hover:bg-slate-800/50",
                    isSelected && "bg-teal-50 hover:bg-teal-50 dark:bg-teal-900/20 dark:hover:bg-teal-900/20"
                  )}
                >
                  {/* Avatar with channel indicator */}
                  <div className="relative">
                    <Avatar className="h-10 w-10">
                      <AvatarImage src={conv.customer.avatar} />
                      <AvatarFallback name={conv.customer.name} />
                    </Avatar>
                    <span
                      className={cn(
                        "absolute -bottom-0.5 -right-0.5 flex h-4 w-4 items-center justify-center rounded-full ring-2 ring-white dark:ring-slate-950",
                        channelColors[conv.channel]
                      )}
                    >
                      <ChannelIcon className="h-2.5 w-2.5 text-white" />
                    </span>
                  </div>

                  {/* Content */}
                  <div className="min-w-0 flex-1">
                    <div className="flex items-center justify-between gap-2">
                      <span
                        className={cn(
                          "truncate text-sm font-medium",
                          isSelected
                            ? "text-teal-900 dark:text-teal-100"
                            : "text-slate-900 dark:text-slate-100"
                        )}
                      >
                        {conv.customer.name}
                      </span>
                      {conv.lastMessage && (
                        <span className="shrink-0 text-xs text-slate-400 dark:text-slate-500">
                          {formatDate(conv.lastMessage.createdAt)}
                        </span>
                      )}
                    </div>
                    <p className="mt-0.5 truncate text-xs text-slate-500 dark:text-slate-400">
                      {conv.lastMessage
                        ? truncateText(conv.lastMessage.content, 40)
                        : "No messages yet"}
                    </p>
                    <div className="mt-1 flex items-center gap-2">
                      {conv.handoffStatus === "human" && (
                        <Badge variant="outline" className="h-4 px-1 text-[10px]">
                          Human
                        </Badge>
                      )}
                      {conv.handoffStatus === "ai" && (
                        <Badge variant="secondary" className="h-4 px-1 text-[10px]">
                          AI
                        </Badge>
                      )}
                      {conv.unreadCount > 0 && (
                        <span className="flex h-4 min-w-[1rem] items-center justify-center rounded-full bg-teal-600 px-1 text-[10px] font-bold text-white">
                          {conv.unreadCount}
                        </span>
                      )}
                    </div>
                  </div>
                </button>
              );
            })
          )}
        </div>
      </ScrollArea>
    </div>
  );
}

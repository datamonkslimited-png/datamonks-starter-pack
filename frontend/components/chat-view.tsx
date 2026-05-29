"use client";

import { useState, useRef, useEffect, useCallback } from "react";
import { cn, formatDateTime, getInitials } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Badge } from "@/components/ui/badge";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { ScrollArea } from "@/components/ui/scroll-area";
import { Skeleton } from "@/components/ui/skeleton";
import {
  Send,
  Bot,
  User,
  ArrowLeft,
  Phone,
  Mail,
  Tag,
  Sparkles,
  Hand,
  Loader2,
  MessageCircle,
  Instagram,
  Facebook,
  MessageSquare,
} from "lucide-react";
import { useConversationMessages } from "@/hooks/use-conversations";
import { useSocket } from "@/hooks/use-socket";
import type { Conversation, Message, MessageSender } from "@/types";

interface ChatViewProps {
  conversation: Conversation;
  onBack?: () => void;
  isMobile?: boolean;
}

const senderConfig: Record<
  MessageSender,
  { icon: React.ElementType; label: string; className: string }
> = {
  customer: { icon: User, label: "Customer", className: "bg-slate-100 text-slate-900 dark:bg-slate-800 dark:text-slate-100" },
  ai: { icon: Bot, label: "AI Assistant", className: "bg-teal-100 text-teal-800 dark:bg-teal-900/30 dark:text-teal-400" },
  human: { icon: User, label: "You", className: "bg-sky-100 text-sky-800 dark:bg-sky-900/30 dark:text-sky-400" },
  system: { icon: Sparkles, label: "System", className: "bg-amber-100 text-amber-800 dark:bg-amber-900/30 dark:text-amber-400" },
};

const channelIcons = {
  whatsapp: MessageCircle,
  instagram: Instagram,
  messenger: Facebook,
  sms: MessageSquare,
  web: MessageSquare,
};

export function ChatView({ conversation, onBack, isMobile }: ChatViewProps) {
  const [inputValue, setInputValue] = useState("");
  const [isAIEnabled, setIsAIEnabled] = useState(conversation.handoffStatus === "ai");
  const scrollRef = useRef<HTMLDivElement>(null);
  const inputRef = useRef<HTMLInputElement>(null);
  const { emit } = useSocket();

  const {
    messages,
    isLoading,
    sendMessage,
    sendSocketMessage,
  } = useConversationMessages(conversation.id);

  // Auto-scroll to bottom on new messages
  useEffect(() => {
    if (scrollRef.current) {
      const scrollContainer = scrollRef.current;
      scrollContainer.scrollTop = scrollContainer.scrollHeight;
    }
  }, [messages.length]);

  // Focus input on desktop
  useEffect(() => {
    if (!isMobile && inputRef.current) {
      inputRef.current.focus();
    }
  }, [conversation.id, isMobile]);

  const handleSend = useCallback(() => {
    if (!inputValue.trim()) return;

    if (isAIEnabled) {
      // Send via Socket.IO for real-time
      sendSocketMessage(inputValue.trim());
    } else {
      // Send via REST API
      sendMessage(inputValue.trim());
    }

    setInputValue("");
  }, [inputValue, isAIEnabled, sendSocketMessage, sendMessage]);

  const handleKeyDown = (e: React.KeyboardEvent) => {
    if (e.key === "Enter" && !e.shiftKey) {
      e.preventDefault();
      handleSend();
    }
  };

  const handleToggleAI = () => {
    const newStatus = isAIEnabled ? "human" : "ai";
    setIsAIEnabled(!isAIEnabled);
    emit("ai:handoff", { conversationId: conversation.id, status: newStatus as "ai" | "human" });
  };

  const ChannelIcon = channelIcons[conversation.channel] || MessageCircle;

  return (
    <div className="flex h-full flex-col">
      {/* Chat Header */}
      <div className="flex items-center justify-between border-b border-slate-200 px-4 py-3 dark:border-slate-800">
        <div className="flex items-center gap-3">
          {isMobile && (
            <Button variant="ghost" size="icon-sm" onClick={onBack} className="mr-1">
              <ArrowLeft className="h-5 w-5" />
            </Button>
          )}
          <Avatar className="h-10 w-10">
            <AvatarImage src={conversation.customer.avatar} />
            <AvatarFallback name={conversation.customer.name} />
          </Avatar>
          <div>
            <div className="flex items-center gap-2">
              <h3 className="text-sm font-semibold text-slate-900 dark:text-slate-100">
                {conversation.customer.name}
              </h3>
              <span className="flex h-5 items-center gap-1 rounded-full bg-slate-100 px-1.5 text-[10px] dark:bg-slate-800">
                <ChannelIcon className="h-3 w-3" />
                {conversation.channel}
              </span>
            </div>
            <div className="flex items-center gap-2 text-xs text-slate-500 dark:text-slate-400">
              {conversation.customer.phone && (
                <span className="flex items-center gap-1">
                  <Phone className="h-3 w-3" />
                  {conversation.customer.phone}
                </span>
              )}
            </div>
          </div>
        </div>

        {/* AI Toggle */}
        <div className="flex items-center gap-2">
          <Button
            variant={isAIEnabled ? "default" : "outline"}
            size="sm"
            onClick={handleToggleAI}
            className={cn(
              "gap-1.5 text-xs",
              isAIEnabled
                ? "bg-teal-600 hover:bg-teal-700"
                : "border-slate-300 text-slate-600 dark:border-slate-700"
            )}
          >
            {isAIEnabled ? (
              <>
                <Bot className="h-3.5 w-3.5" />
                AI On
              </>
            ) : (
              <>
                <Hand className="h-3.5 w-3.5" />
                Manual
              </>
            )}
          </Button>
        </div>
      </div>

      {/* Messages */}
      <ScrollArea className="flex-1" ref={scrollRef as never}>
        <div className="space-y-3 p-4">
          {isLoading ? (
            <div className="space-y-4">
              {Array.from({ length: 4 }).map((_, i) => (
                <div key={i} className={cn("flex gap-2", i % 2 === 1 && "flex-row-reverse")}>
                  <Skeleton className="h-8 w-8 rounded-full" />
                  <Skeleton className={cn("h-12 w-48 rounded-lg", i % 2 === 1 && "w-40")} />
                </div>
              ))}
            </div>
          ) : messages.length === 0 ? (
            <div className="flex flex-col items-center justify-center py-16 text-center">
              <MessageCircle className="mb-3 h-10 w-10 text-slate-300 dark:text-slate-700" />
              <p className="text-sm font-medium text-slate-500 dark:text-slate-400">
                No messages yet
              </p>
              <p className="mt-1 text-xs text-slate-400 dark:text-slate-500">
                Start the conversation or let AI handle it
              </p>
            </div>
          ) : (
            messages.map((message: Message) => {
              const config = senderConfig[message.sender];
              const Icon = config.icon;
              const isCustomer = message.sender === "customer";

              return (
                <div
                  key={message.id}
                  className={cn("flex gap-2", !isCustomer && "flex-row-reverse")}
                >
                  <div
                    className={cn(
                      "flex h-7 w-7 shrink-0 items-center justify-center rounded-full",
                      config.className
                    )}
                  >
                    <Icon className="h-3.5 w-3.5" />
                  </div>
                  <div
                    className={cn(
                      "max-w-[75%] rounded-2xl px-3.5 py-2.5 sm:max-w-[65%]",
                      isCustomer
                        ? "rounded-tl-sm bg-slate-100 text-slate-900 dark:bg-slate-800 dark:text-slate-100"
                        : message.sender === "ai"
                        ? "rounded-tr-sm bg-teal-50 text-teal-900 dark:bg-teal-900/20 dark:text-teal-100"
                        : "rounded-tr-sm bg-sky-50 text-sky-900 dark:bg-sky-900/20 dark:text-sky-100"
                    )}
                  >
                    <p className="text-sm leading-relaxed">{message.content}</p>
                    <span className="mt-1 block text-[10px] opacity-60">
                      {formatDateTime(message.createdAt)}
                    </span>
                  </div>
                </div>
              );
            })
          )}
        </div>
      </ScrollArea>

      {/* Input */}
      <div className="border-t border-slate-200 p-3 dark:border-slate-800">
        <div className="flex items-center gap-2">
          <Input
            ref={inputRef}
            value={inputValue}
            onChange={(e) => setInputValue(e.target.value)}
            onKeyDown={handleKeyDown}
            placeholder={
              isAIEnabled
                ? "Type a message or AI will respond..."
                : "Type your message..."
            }
            className="flex-1"
          />
          <Button
            size="icon"
            onClick={handleSend}
            disabled={!inputValue.trim()}
            className="shrink-0 bg-teal-600 hover:bg-teal-700"
          >
            <Send className="h-4 w-4" />
          </Button>
        </div>
        {isAIEnabled && (
          <p className="mt-1 flex items-center gap-1 text-[10px] text-teal-600 dark:text-teal-400">
            <Sparkles className="h-3 w-3" />
            AI is monitoring this conversation
          </p>
        )}
      </div>
    </div>
  );
}

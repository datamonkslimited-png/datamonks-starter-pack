"use client";

import { useEffect, useRef, useCallback, useState } from "react";
import { initSocket, disconnectSocket, getSocket } from "@/lib/socket";
import { useAuthStore } from "@/hooks/use-auth";
import type { ServerToClientEvents } from "@/types";

export function useSocket() {
  const [isConnected, setIsConnected] = useState(false);
  const [transport, setTransport] = useState<string>("N/A");
  const isAuthenticated = useAuthStore((s) => s.isAuthenticated);
  const initRef = useRef(false);

  useEffect(() => {
    if (!isAuthenticated || initRef.current) return;

    initRef.current = true;
    const socket = initSocket();

    if (socket) {
      const onConnect = () => {
        setIsConnected(true);
        setTransport(socket.io.engine.transport.name);
      };

      const onDisconnect = () => {
        setIsConnected(false);
        setTransport("N/A");
      };

      const onUpgrade = (transportName: string) => {
        setTransport(transportName);
      };

      socket.on("connect", onConnect);
      socket.on("disconnect", onDisconnect);

      if (socket.connected) {
        onConnect();
      }

      if (socket.io.engine) {
        socket.io.engine.on("upgrade", onUpgrade);
      }

      return () => {
        socket.off("connect", onConnect);
        socket.off("disconnect", onDisconnect);
        if (socket.io.engine) {
          socket.io.engine.off("upgrade", onUpgrade);
        }
      };
    }
  }, [isAuthenticated]);

  useEffect(() => {
    return () => {
      if (!isAuthenticated) {
        disconnectSocket();
        initRef.current = false;
      }
    };
  }, [isAuthenticated]);

  const listen = useCallback(
    <K extends keyof ServerToClientEvents>(
      event: K,
      handler: ServerToClientEvents[K]
    ) => {
      const socket = getSocket();
      if (!socket) return () => {};

      socket.on(event, handler as never);
      return () => {
        socket.off(event, handler as never);
      };
    },
    []
  );

  const emit = useCallback(<K extends keyof import("@/types").ClientToServerEvents>(
    event: K,
    ...args: Parameters<import("@/types").ClientToServerEvents[K]>
  ) => {
    const socket = getSocket();
    if (!socket) return;
    socket.emit(event, ...(args as never));
  }, []);

  return {
    isConnected,
    transport,
    listen,
    emit,
    socket: getSocket(),
  };
}

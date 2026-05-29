"use client";

import { useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { orderApi } from "@/lib/api";
import { cn, formatCurrency, formatDate, getStatusColor, truncateText } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Badge } from "@/components/ui/badge";
import { Card, CardContent } from "@/components/ui/card";
import { Tabs, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { Skeleton } from "@/components/ui/skeleton";
import { ScrollArea } from "@/components/ui/scroll-area";
import {
  ShoppingCart,
  Search,
  ChevronDown,
  ChevronUp,
  Package,
  User,
  Calendar,
  CreditCard,
  CheckCircle,
  XCircle,
  Truck,
} from "lucide-react";
import type { Order, OrderStatus } from "@/types";

const statusFilters: { value: string; label: string }[] = [
  { value: "all", label: "All" },
  { value: "pending", label: "Pending" },
  { value: "paid", label: "Paid" },
  { value: "processing", label: "Processing" },
  { value: "shipped", label: "Shipped" },
  { value: "delivered", label: "Delivered" },
  { value: "cancelled", label: "Cancelled" },
];

export default function OrdersPage() {
  const [status, setStatus] = useState("all");
  const [search, setSearch] = useState("");
  const [expandedOrder, setExpandedOrder] = useState<string | null>(null);

  const { data, isLoading } = useQuery({
    queryKey: ["orders", { status, search }],
    queryFn: async () => {
      const res = await orderApi.list({
        status: status === "all" ? undefined : status,
        search: search || undefined,
        limit: 50,
      });
      return res.data;
    },
  });

  const orders: Order[] = data?.data ?? [];

  const toggleExpand = (id: string) => {
    setExpandedOrder(expandedOrder === id ? null : id);
  };

  const getStatusIcon = (s: OrderStatus) => {
    switch (s) {
      case "delivered":
        return <CheckCircle className="h-4 w-4" />;
      case "shipped":
        return <Truck className="h-4 w-4" />;
      case "cancelled":
        return <XCircle className="h-4 w-4" />;
      default:
        return <Package className="h-4 w-4" />;
    }
  };

  return (
    <div>
      {/* Header */}
      <div className="mb-6 flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h1 className="text-xl font-bold text-slate-900 dark:text-slate-100">Orders</h1>
          <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">
            Manage and track customer orders
          </p>
        </div>
        <div className="relative w-full sm:w-64">
          <Search className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
          <Input
            placeholder="Search orders..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="pl-10"
          />
        </div>
      </div>

      {/* Status Filters */}
      <div className="mb-4 overflow-x-auto">
        <div className="flex gap-1 pb-2">
          {statusFilters.map((f) => (
            <button
              key={f.value}
              onClick={() => setStatus(f.value)}
              className={cn(
                "shrink-0 rounded-lg px-3 py-1.5 text-xs font-medium transition-colors",
                status === f.value
                  ? "bg-teal-600 text-white"
                  : "bg-white text-slate-600 hover:bg-slate-100 dark:bg-slate-900 dark:text-slate-400 dark:hover:bg-slate-800"
              )}
            >
              {f.label}
            </button>
          ))}
        </div>
      </div>

      {/* Orders List */}
      {isLoading ? (
        <div className="space-y-3">
          {Array.from({ length: 5 }).map((_, i) => (
            <Skeleton key={i} className="h-20 w-full rounded-xl" />
          ))}
        </div>
      ) : orders.length === 0 ? (
        <EmptyState />
      ) : (
        <div className="space-y-3">
          {orders.map((order) => (
            <OrderCard
              key={order.id}
              order={order}
              isExpanded={expandedOrder === order.id}
              onToggle={() => toggleExpand(order.id)}
            />
          ))}
        </div>
      )}
    </div>
  );
}

function OrderCard({
  order,
  isExpanded,
  onToggle,
}: {
  order: Order;
  isExpanded: boolean;
  onToggle: () => void;
}) {
  return (
    <Card className="overflow-hidden transition-shadow hover:shadow-md">
      <CardContent className="p-0">
        {/* Summary Row */}
        <button
          onClick={onToggle}
          className="flex w-full items-center gap-4 p-4 text-left transition-colors hover:bg-slate-50 dark:hover:bg-slate-800/50"
        >
          <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg bg-slate-100 dark:bg-slate-800">
            <ShoppingCart className="h-5 w-5 text-slate-500" />
          </div>

          <div className="min-w-0 flex-1">
            <div className="flex items-center gap-2">
              <span className="text-sm font-semibold text-slate-900 dark:text-slate-100">
                {order.orderNumber}
              </span>
              <Badge variant="outline" className={cn("text-[10px]", getStatusColor(order.status))}>
                {order.status}
              </Badge>
            </div>
            <div className="mt-0.5 flex items-center gap-2 text-xs text-slate-500 dark:text-slate-400">
              <User className="h-3 w-3" />
              <span className="truncate">{order.customer.name}</span>
              <span>•</span>
              <Calendar className="h-3 w-3" />
              <span>{formatDate(order.createdAt)}</span>
            </div>
          </div>

          <div className="shrink-0 text-right">
            <p className="text-sm font-bold text-slate-900 dark:text-slate-100">
              {formatCurrency(order.total)}
            </p>
            <p className="text-xs text-slate-500">{order.items.length} items</p>
          </div>

          {isExpanded ? (
            <ChevronUp className="h-4 w-4 shrink-0 text-slate-400" />
          ) : (
            <ChevronDown className="h-4 w-4 shrink-0 text-slate-400" />
          )}
        </button>

        {/* Expanded Details */}
        {isExpanded && (
          <div className="border-t border-slate-100 px-4 py-4 dark:border-slate-800">
            {/* Items */}
            <div className="mb-4">
              <h4 className="mb-2 text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400">
                Order Items
              </h4>
              <div className="space-y-2">
                {order.items.map((item) => (
                  <div
                    key={item.id}
                    className="flex items-center justify-between rounded-md bg-slate-50 px-3 py-2 dark:bg-slate-900"
                  >
                    <div>
                      <p className="text-sm font-medium text-slate-900 dark:text-slate-100">
                        {item.productName}
                      </p>
                      {item.variant && (
                        <p className="text-xs text-slate-500">{item.variant}</p>
                      )}
                    </div>
                    <div className="text-right">
                      <p className="text-sm text-slate-700 dark:text-slate-300">
                        {item.quantity} x {formatCurrency(item.unitPrice)}
                      </p>
                      <p className="text-xs font-medium text-slate-900 dark:text-slate-100">
                        {formatCurrency(item.total)}
                      </p>
                    </div>
                  </div>
                ))}
              </div>
            </div>

            {/* Order Summary */}
            <div className="mb-4 rounded-md bg-slate-50 p-3 dark:bg-slate-900">
              <div className="flex justify-between text-sm">
                <span className="text-slate-500">Subtotal</span>
                <span>{formatCurrency(order.subtotal)}</span>
              </div>
              <div className="mt-1 flex justify-between text-sm">
                <span className="text-slate-500">Tax</span>
                <span>{formatCurrency(order.tax)}</span>
              </div>
              {order.discount > 0 && (
                <div className="mt-1 flex justify-between text-sm">
                  <span className="text-slate-500">Discount</span>
                  <span className="text-emerald-600">-{formatCurrency(order.discount)}</span>
                </div>
              )}
              <div className="mt-2 flex justify-between border-t border-slate-200 pt-2 text-sm font-bold dark:border-slate-700">
                <span>Total</span>
                <span>{formatCurrency(order.total)}</span>
              </div>
            </div>

            {/* Actions */}
            <div className="flex flex-wrap gap-2">
              {order.status === "pending" && (
                <>
                  <Button size="sm" className="bg-teal-600 hover:bg-teal-700">
                    <CheckCircle className="mr-1.5 h-3.5 w-3.5" />
                    Confirm
                  </Button>
                  <Button size="sm" variant="outline" className="text-red-600">
                    <XCircle className="mr-1.5 h-3.5 w-3.5" />
                    Cancel
                  </Button>
                </>
              )}
              {order.status === "processing" && (
                <Button size="sm" variant="outline">
                  <Truck className="mr-1.5 h-3.5 w-3.5" />
                  Mark Shipped
                </Button>
              )}
              {order.status === "shipped" && (
                <Button size="sm" className="bg-emerald-600 hover:bg-emerald-700">
                  <CheckCircle className="mr-1.5 h-3.5 w-3.5" />
                  Mark Delivered
                </Button>
              )}
            </div>
          </div>
        )}
      </CardContent>
    </Card>
  );
}

function EmptyState() {
  return (
    <div className="flex flex-col items-center justify-center py-16 text-center">
      <div className="flex h-16 w-16 items-center justify-center rounded-2xl bg-slate-100 dark:bg-slate-800">
        <ShoppingCart className="h-8 w-8 text-slate-400" />
      </div>
      <h3 className="mt-4 text-sm font-medium text-slate-900 dark:text-slate-100">
        No orders found
      </h3>
      <p className="mt-1 text-xs text-slate-500 dark:text-slate-400">
        Orders will appear here when customers make purchases.
      </p>
    </div>
  );
}

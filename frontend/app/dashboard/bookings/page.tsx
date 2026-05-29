"use client";

import { useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { bookingApi } from "@/lib/api";
import { format, startOfWeek, addDays, isSameDay, parseISO } from "date-fns";
import { cn, formatDate, getStatusColor, truncateText } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Card, CardContent } from "@/components/ui/card";
import { Skeleton } from "@/components/ui/skeleton";
import { Calendar, ChevronLeft, ChevronRight, Clock, User, Scissors } from "lucide-react";
import type { Booking, BookingStatus } from "@/types";

export default function BookingsPage() {
  const [currentDate, setCurrentDate] = useState(new Date());
  const [viewMode, setViewMode] = useState<"day" | "week">("week");

  const { data, isLoading } = useQuery({
    queryKey: ["bookings", { date: format(currentDate, "yyyy-MM-dd") }],
    queryFn: async () => {
      const res = await bookingApi.list({
        date: format(currentDate, "yyyy-MM-dd"),
        limit: 100,
      });
      return res.data;
    },
  });

  const bookings: Booking[] = data?.data ?? [];

  // Generate week days
  const weekStart = startOfWeek(currentDate, { weekStartsOn: 1 });
  const weekDays = Array.from({ length: 7 }, (_, i) => addDays(weekStart, i));

  // Filter bookings for selected day or week
  const visibleBookings =
    viewMode === "day"
      ? bookings.filter((b) => isSameDay(parseISO(b.startTime), currentDate))
      : bookings.filter((b) =>
          weekDays.some((d) => isSameDay(parseISO(b.startTime), d))
        );

  const navigateDate = (direction: "prev" | "next") => {
    const delta = viewMode === "day" ? 1 : 7;
    setCurrentDate((prev) => addDays(prev, direction === "prev" ? -delta : delta));
  };

  const timeSlots = Array.from({ length: 12 }, (_, i) => `${8 + i}:00`);

  return (
    <div>
      {/* Header */}
      <div className="mb-6 flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h1 className="text-xl font-bold text-slate-900 dark:text-slate-100">Bookings</h1>
          <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">
            Manage appointments and reservations
          </p>
        </div>
        <div className="flex items-center gap-2">
          <div className="flex rounded-lg border border-slate-200 dark:border-slate-800">
            <button
              onClick={() => setViewMode("day")}
              className={cn(
                "px-3 py-1.5 text-xs font-medium transition-colors",
                viewMode === "day"
                  ? "bg-teal-600 text-white"
                  : "bg-white text-slate-600 hover:bg-slate-100 dark:bg-slate-900 dark:text-slate-400"
              )}
            >
              Day
            </button>
            <button
              onClick={() => setViewMode("week")}
              className={cn(
                "px-3 py-1.5 text-xs font-medium transition-colors",
                viewMode === "week"
                  ? "bg-teal-600 text-white"
                  : "bg-white text-slate-600 hover:bg-slate-100 dark:bg-slate-900 dark:text-slate-400"
              )}
            >
              Week
            </button>
          </div>
          <Button variant="outline" size="icon-sm" onClick={() => navigateDate("prev")}>
            <ChevronLeft className="h-4 w-4" />
          </Button>
          <span className="min-w-[120px] text-center text-sm font-medium">
            {viewMode === "day"
              ? format(currentDate, "MMM d, yyyy")
              : `${format(weekStart, "MMM d")} - ${format(addDays(weekStart, 6), "MMM d")}`}
          </span>
          <Button variant="outline" size="icon-sm" onClick={() => navigateDate("next")}>
            <ChevronRight className="h-4 w-4" />
          </Button>
        </div>
      </div>

      {/* Week Calendar Strip */}
      <div className="mb-4 grid grid-cols-7 gap-1 rounded-xl border border-slate-200 bg-white p-2 dark:border-slate-800 dark:bg-slate-950">
        {weekDays.map((day) => {
          const isSelected = isSameDay(day, currentDate);
          const dayBookings = bookings.filter((b) =>
            isSameDay(parseISO(b.startTime), day)
          );
          return (
            <button
              key={day.toISOString()}
              onClick={() => {
                setCurrentDate(day);
                setViewMode("day");
              }}
              className={cn(
                "flex flex-col items-center rounded-lg py-2 transition-colors",
                isSelected
                  ? "bg-teal-600 text-white"
                  : "hover:bg-slate-100 dark:hover:bg-slate-800"
              )}
            >
              <span className="text-[10px] font-medium uppercase">
                {format(day, "EEE")}
              </span>
              <span className="mt-0.5 text-lg font-bold">{format(day, "d")}</span>
              {dayBookings.length > 0 && (
                <span
                  className={cn(
                    "mt-0.5 h-1.5 w-1.5 rounded-full",
                    isSelected ? "bg-white" : "bg-teal-500"
                  )}
                />
              )}
            </button>
          );
        })}
      </div>

      {/* Bookings List */}
      {isLoading ? (
        <div className="space-y-3">
          {Array.from({ length: 4 }).map((_, i) => (
            <Skeleton key={i} className="h-20 w-full rounded-xl" />
          ))}
        </div>
      ) : visibleBookings.length === 0 ? (
        <EmptyState />
      ) : (
        <div className="space-y-2">
          {visibleBookings
            .sort((a, b) => new Date(a.startTime).getTime() - new Date(b.startTime).getTime())
            .map((booking) => (
              <BookingCard key={booking.id} booking={booking} />
            ))}
        </div>
      )}
    </div>
  );
}

function BookingCard({ booking }: { booking: Booking }) {
  const start = parseISO(booking.startTime);
  const end = parseISO(booking.endTime);

  return (
    <Card className="overflow-hidden transition-shadow hover:shadow-md">
      <CardContent className="p-4">
        <div className="flex items-start gap-3">
          {/* Time Column */}
          <div className="flex shrink-0 flex-col items-center rounded-lg bg-slate-100 px-3 py-2 dark:bg-slate-800">
            <Clock className="mb-1 h-4 w-4 text-slate-500" />
            <span className="text-xs font-semibold">{format(start, "HH:mm")}</span>
            <span className="text-[10px] text-slate-500">{format(end, "HH:mm")}</span>
          </div>

          {/* Details */}
          <div className="min-w-0 flex-1">
            <div className="flex items-center gap-2">
              <h3 className="text-sm font-semibold text-slate-900 dark:text-slate-100">
                {booking.service.name}
              </h3>
              <Badge className={cn("text-[10px]", getStatusColor(booking.status))}>
                {booking.status}
              </Badge>
            </div>
            <div className="mt-1 flex items-center gap-3 text-xs text-slate-500 dark:text-slate-400">
              <span className="flex items-center gap-1">
                <User className="h-3 w-3" />
                {booking.customer.name}
              </span>
              {booking.staffName && (
                <span className="flex items-center gap-1">
                  <Scissors className="h-3 w-3" />
                  {booking.staffName}
                </span>
              )}
            </div>
            {booking.notes && (
              <p className="mt-1 text-xs text-slate-400">{truncateText(booking.notes, 60)}</p>
            )}
          </div>

          {/* Price */}
          <div className="shrink-0 text-right">
            <p className="text-sm font-bold text-slate-900 dark:text-slate-100">
              KES {booking.service.price.toLocaleString()}
            </p>
          </div>
        </div>
      </CardContent>
    </Card>
  );
}

function EmptyState() {
  return (
    <div className="flex flex-col items-center justify-center py-16 text-center">
      <div className="flex h-16 w-16 items-center justify-center rounded-2xl bg-slate-100 dark:bg-slate-800">
        <Calendar className="h-8 w-8 text-slate-400" />
      </div>
      <h3 className="mt-4 text-sm font-medium text-slate-900 dark:text-slate-100">
        No bookings
      </h3>
      <p className="mt-1 text-xs text-slate-500 dark:text-slate-400">
        Appointments will appear here when customers make bookings.
      </p>
    </div>
  );
}

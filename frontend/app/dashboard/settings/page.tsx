"use client";

import { useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { settingsApi } from "@/lib/api";
import { cn, getInitials } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from "@/components/ui/card";
import { Avatar, AvatarFallback, AvatarImage } from "@/components/ui/avatar";
import { Badge } from "@/components/ui/badge";
import { Skeleton } from "@/components/ui/skeleton";
import { Separator } from "@/components/ui/separator";
import {
  Settings as SettingsIcon,
  Building2,
  Users,
  MapPin,
  Phone,
  Mail,
  Globe,
  Plus,
  Crown,
  UserCircle,
  Shield,
} from "lucide-react";

export default function SettingsPage() {
  const { data: profileData, isLoading: profileLoading } = useQuery({
    queryKey: ["settings", "profile"],
    queryFn: async () => {
      const res = await settingsApi.getProfile();
      return res.data.data;
    },
  });

  const { data: branchesData } = useQuery({
    queryKey: ["settings", "branches"],
    queryFn: async () => {
      const res = await settingsApi.getBranches();
      return res.data.data;
    },
  });

  const { data: teamData } = useQuery({
    queryKey: ["settings", "team"],
    queryFn: async () => {
      const res = await settingsApi.getTeamMembers();
      return res.data.data;
    },
  });

  const profile = profileData;
  const branches = branchesData?.branches ?? [];
  const team = teamData?.members ?? [];

  return (
    <div>
      {/* Header */}
      <div className="mb-6">
        <h1 className="text-xl font-bold text-slate-900 dark:text-slate-100">Settings</h1>
        <p className="mt-1 text-sm text-slate-500 dark:text-slate-400">
          Manage your business profile, branches, and team
        </p>
      </div>

      <div className="space-y-6">
        {/* Business Profile */}
        <Card>
          <CardHeader>
            <div className="flex items-center gap-2">
              <Building2 className="h-5 w-5 text-teal-600" />
              <CardTitle className="text-base">Business Profile</CardTitle>
            </div>
            <CardDescription>Your business information and preferences</CardDescription>
          </CardHeader>
          <CardContent className="space-y-4">
            {profileLoading ? (
              <Skeleton className="h-20 w-full" />
            ) : (
              <>
                <div className="flex items-center gap-4">
                  <div className="flex h-16 w-16 items-center justify-center rounded-xl bg-teal-600 text-xl font-bold text-white">
                    {profile?.name?.charAt(0) || "B"}
                  </div>
                  <div>
                    <h3 className="text-lg font-semibold">{profile?.name || "Your Business"}</h3>
                    <p className="text-sm text-slate-500">{profile?.email || ""}</p>
                  </div>
                </div>

                <Separator />

                <div className="grid gap-4 sm:grid-cols-2">
                  <div>
                    <label className="mb-1.5 block text-sm font-medium text-slate-700 dark:text-slate-300">
                      Business Name
                    </label>
                    <Input defaultValue={profile?.name} />
                  </div>
                  <div>
                    <label className="mb-1.5 block text-sm font-medium text-slate-700 dark:text-slate-300">
                      Email
                    </label>
                    <Input type="email" defaultValue={profile?.email} />
                  </div>
                  <div>
                    <label className="mb-1.5 block text-sm font-medium text-slate-700 dark:text-slate-300">
                      Phone
                    </label>
                    <Input defaultValue={profile?.phone} placeholder="+254..." />
                  </div>
                  <div>
                    <label className="mb-1.5 block text-sm font-medium text-slate-700 dark:text-slate-300">
                      Currency
                    </label>
                    <Input defaultValue={profile?.currency || "KES"} />
                  </div>
                </div>

                <div className="flex justify-end">
                  <Button className="bg-teal-600 hover:bg-teal-700">Save Changes</Button>
                </div>
              </>
            )}
          </CardContent>
        </Card>

        {/* Branches */}
        <Card>
          <CardHeader>
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-2">
                <MapPin className="h-5 w-5 text-teal-600" />
                <CardTitle className="text-base">Branches</CardTitle>
              </div>
              <Button size="sm" variant="outline">
                <Plus className="mr-1 h-3.5 w-3.5" />
                Add Branch
              </Button>
            </div>
            <CardDescription>Manage your business locations</CardDescription>
          </CardHeader>
          <CardContent>
            {branches.length === 0 ? (
              <EmptyState icon={MapPin} message="No branches added yet" />
            ) : (
              <div className="space-y-3">
                {branches.map((branch: { id: string; name: string; address?: string; phone?: string; isMain: boolean }) => (
                  <div
                    key={branch.id}
                    className="flex items-center justify-between rounded-lg border border-slate-200 p-3 dark:border-slate-800"
                  >
                    <div>
                      <div className="flex items-center gap-2">
                        <p className="text-sm font-medium">{branch.name}</p>
                        {branch.isMain && (
                          <Badge variant="secondary" className="text-[10px]">
                            Main
                          </Badge>
                        )}
                      </div>
                      {branch.address && (
                        <p className="mt-0.5 text-xs text-slate-500">{branch.address}</p>
                      )}
                    </div>
                    <Button variant="ghost" size="sm">
                      Edit
                    </Button>
                  </div>
                ))}
              </div>
            )}
          </CardContent>
        </Card>

        {/* Team Members */}
        <Card>
          <CardHeader>
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-2">
                <Users className="h-5 w-5 text-teal-600" />
                <CardTitle className="text-base">Team Members</CardTitle>
              </div>
              <Button size="sm" variant="outline">
                <Plus className="mr-1 h-3.5 w-3.5" />
                Invite
              </Button>
            </div>
            <CardDescription>Manage access and permissions</CardDescription>
          </CardHeader>
          <CardContent>
            {team.length === 0 ? (
              <EmptyState icon={Users} message="No team members yet" />
            ) : (
              <div className="space-y-3">
                {team.map((member: { id: string; user: { firstName: string; lastName: string; email: string; avatar?: string; role: string }; role: string; isActive: boolean }) => (
                  <div
                    key={member.id}
                    className="flex items-center justify-between rounded-lg border border-slate-200 p-3 dark:border-slate-800"
                  >
                    <div className="flex items-center gap-3">
                      <Avatar className="h-9 w-9">
                        <AvatarImage src={member.user.avatar} />
                        <AvatarFallback
                          name={`${member.user.firstName} ${member.user.lastName}`}
                        />
                      </Avatar>
                      <div>
                        <p className="text-sm font-medium">
                          {member.user.firstName} {member.user.lastName}
                        </p>
                        <p className="text-xs text-slate-500">{member.user.email}</p>
                      </div>
                    </div>
                    <div className="flex items-center gap-2">
                      <Badge variant="outline" className="text-[10px] capitalize">
                        {member.role}
                      </Badge>
                      <div
                        className={cn(
                          "h-2 w-2 rounded-full",
                          member.isActive ? "bg-emerald-500" : "bg-slate-300"
                        )}
                      />
                    </div>
                  </div>
                ))}
              </div>
            )}
          </CardContent>
        </Card>
      </div>
    </div>
  );
}

function EmptyState({ icon: Icon, message }: { icon: React.ElementType; message: string }) {
  return (
    <div className="flex flex-col items-center py-8 text-center">
      <Icon className="mb-2 h-8 w-8 text-slate-300 dark:text-slate-700" />
      <p className="text-sm text-slate-500 dark:text-slate-400">{message}</p>
    </div>
  );
}

"use server";

import { revalidatePath } from "next/cache";
import { requireAdmin } from "@/lib/auth";
import { createClient } from "@/lib/supabase/server";

export async function updateUserTitle(userId: string, title: string) {
  await requireAdmin();

  const supabase = await createClient();
  await supabase
    .from("profiles")
    .update({ title: title.trim() || null })
    .eq("id", userId);

  revalidatePath("/admin/users");
}

export type UserAccountOperation =
  | "approve"
  | "reject"
  | "grant_admin"
  | "revoke_admin"
  | "archive"
  | "restore";

export async function manageUserAccount(userId: string, operation: UserAccountOperation) {
  const admin = await requireAdmin();
  if (userId === admin.id) {
    return { error: "본인 계정의 상태나 관리자 권한은 변경할 수 없습니다." };
  }

  const supabase = await createClient();
  const { error } = await supabase.rpc("manage_user_account", {
    p_user_id: userId,
    p_operation: operation,
  });
  if (error) {
    return {
      error: error.code === "P0001"
        ? error.message
        : error.code === "PGRST202"
          ? "사용자 관리 DB 업데이트가 필요합니다."
          : "사용자 정보를 변경하지 못했습니다. 잠시 후 다시 시도하세요.",
    };
  }

  revalidatePath("/admin/users");
  revalidatePath("/permits");
  return { error: null };
}

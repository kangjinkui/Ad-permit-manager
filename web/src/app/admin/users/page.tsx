import { requireAdmin } from "@/lib/auth";
import { createClient } from "@/lib/supabase/server";
import { updateUserTitle } from "./actions";
import { UserAccountActions } from "./user-account-actions";

type StatusFilter = "all" | "pending" | "active" | "rejected" | "archived";

type UsersPageProps = {
  searchParams?: Promise<Record<string, string | string[] | undefined>>;
};

const statusLabels: Record<string, string> = {
  pending: "대기",
  active: "활성",
  rejected: "비활성/거절",
};

const roleLabels: Record<string, string> = {
  staff: "일반",
  admin: "관리자",
};

export default async function UsersPage({ searchParams }: UsersPageProps) {
  const admin = await requireAdmin();

  const params = (await searchParams) ?? {};
  const filterRaw = Array.isArray(params.status)
    ? params.status[0]
    : params.status;
  const filter: StatusFilter =
    filterRaw === "pending" ||
    filterRaw === "active" ||
    filterRaw === "rejected" ||
    filterRaw === "archived"
      ? filterRaw
      : "all";

  const supabase = await createClient();
  let query = supabase
    .from("profiles")
    .select("id, name, email, role, status, title, created_at, archived_at")
    .order("created_at", { ascending: false });

  if (filter === "archived") {
    query = query.not("archived_at", "is", null);
  } else {
    query = query.is("archived_at", null);
    if (filter !== "all") query = query.eq("status", filter);
  }

  const { data: users, error } = await query;

  const filterTabs: { value: StatusFilter; label: string }[] = [
    { value: "all", label: "전체" },
    { value: "pending", label: "승인 대기" },
    { value: "active", label: "활성" },
    { value: "rejected", label: "비활성/거절" },
    { value: "archived", label: "보관함" },
  ];

  return (
    <main className="mx-auto max-w-6xl px-6 py-10">
      <div className="mb-8">
        <h1 className="text-3xl font-semibold tracking-tight text-slate-950">
          사용자 관리
        </h1>
        <p className="mt-2 text-sm text-slate-500">
          계정 승인, 관리자 권한 변경, 보관 및 복원을 관리합니다.
        </p>
      </div>

      {/* 필터 탭 */}
      <div className="mb-6 flex flex-wrap gap-2">
        {filterTabs.map((tab) => (
          <a
            key={tab.value}
            href={
              tab.value === "all"
                ? "/admin/users"
                : `/admin/users?status=${tab.value}`
            }
            aria-current={filter === tab.value ? "page" : undefined}
            className={[
              "rounded-2xl px-4 py-2 text-sm font-medium transition",
              filter === tab.value
                ? "bg-sky-600 text-white"
                : "bg-slate-100 text-slate-700 hover:bg-slate-200",
            ].join(" ")}
          >
            {tab.label}
          </a>
        ))}
      </div>

      {filter === "archived" ? (
        <p className="mb-4 text-sm text-slate-600">
          보관된 계정은 비활성 상태로 복원한 뒤 재승인할 수 있습니다.
        </p>
      ) : null}
      {/* 사용자 테이블 */}
      <div className="panel overflow-x-auto p-0">
        <table className="w-full text-sm">
          <thead className="border-b border-slate-100 bg-slate-50">
            <tr>
              <th className="px-5 py-3 text-left font-semibold text-slate-600">
                이름
              </th>
              <th className="px-5 py-3 text-left font-semibold text-slate-600">
                직급
              </th>
              <th className="px-5 py-3 text-left font-semibold text-slate-600">
                이메일
              </th>
              <th className="px-5 py-3 text-left font-semibold text-slate-600">
                역할
              </th>
              <th className="px-5 py-3 text-left font-semibold text-slate-600">
                상태
              </th>
              <th className="px-5 py-3 text-left font-semibold text-slate-600">
                가입일
              </th>
              <th className="px-5 py-3 text-left font-semibold text-slate-600">
                액션
              </th>
            </tr>
          </thead>
          <tbody className="divide-y divide-slate-100">
            {error ? (
              <tr>
                <td colSpan={7} role="alert" className="px-5 py-8 text-center text-rose-700">
                  {error.code === "42703" || error.code === "PGRST204"
                    ? "사용자 관리 DB 업데이트가 필요합니다. 14_migration_user_management.sql을 적용해 주세요."
                    : "사용자 목록을 불러오지 못했습니다. 잠시 후 다시 시도하세요."}
                </td>
              </tr>
            ) : !users || users.length === 0 ? (
              <tr>
                <td
                  colSpan={7}
                  className="px-5 py-8 text-center text-slate-400"
                >
                  해당하는 사용자가 없습니다.
                </td>
              </tr>
            ) : (
              users.map((user) => (
                <tr key={user.id} className="hover:bg-slate-50">
                  <td className="px-5 py-4 font-medium text-slate-900">
                    {user.name}
                  </td>
                  <td className="px-5 py-4">
                    <form
                      action={async (formData: FormData) => {
                        "use server";
                        await updateUserTitle(
                          user.id,
                          formData.get("title") as string ?? ""
                        );
                      }}
                      className="flex items-center gap-1"
                    >
                      <input
                        name="title"
                        defaultValue={user.title ?? ""}
                        placeholder="직급 입력"
                        className="w-24 rounded-lg border border-slate-200 px-2 py-1 text-sm text-slate-700 focus:border-sky-400 focus:outline-none"
                      />
                      <button
                        type="submit"
                        className="rounded-lg bg-slate-100 px-2 py-1 text-xs font-medium text-slate-600 hover:bg-slate-200"
                      >
                        저장
                      </button>
                    </form>
                  </td>
                  <td className="px-5 py-4 text-slate-600">{user.email}</td>
                  <td className="px-5 py-4">
                    <span
                      className={[
                        "inline-block rounded-full px-2.5 py-0.5 text-xs font-medium",
                        user.role === "admin"
                          ? "bg-purple-100 text-purple-700"
                          : "bg-slate-100 text-slate-600",
                      ].join(" ")}
                    >
                      {roleLabels[user.role] ?? user.role}
                    </span>
                  </td>
                  <td className="px-5 py-4">
                    <span
                      className={[
                        "inline-block rounded-full px-2.5 py-0.5 text-xs font-medium",
                        user.archived_at
                          ? "bg-slate-200 text-slate-600"
                          : user.status === "active"
                            ? "bg-emerald-100 text-emerald-700"
                            : user.status === "pending"
                              ? "bg-amber-100 text-amber-700"
                              : "bg-rose-100 text-rose-700",
                      ].join(" ")}
                    >
                      {user.archived_at ? "보관됨" : statusLabels[user.status] ?? user.status}
                    </span>
                  </td>
                  <td className="px-5 py-4 text-slate-500">
                    {new Date(user.created_at).toLocaleDateString("ko-KR", { timeZone: "Asia/Seoul" })}
                  </td>
                  <td className="px-5 py-4">
                    <UserAccountActions
                      userId={user.id}
                      name={user.name}
                      status={user.status}
                      role={user.role}
                      archived={Boolean(user.archived_at)}
                      isSelf={user.id === admin.id}
                    />
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>
    </main>
  );
}

"use client";

import { useState, useTransition } from "react";
import type { Profile } from "@/lib/auth";
import { manageUserAccount, type UserAccountOperation } from "./actions";

type Props = {
  userId: string;
  name: string;
  status: Profile["status"];
  role: Profile["role"];
  archived: boolean;
  isSelf: boolean;
};

type AccountControl = {
  operation: UserAccountOperation;
  label: string;
  confirmMessage?: string;
  emphasis?: "primary" | "danger";
};

export function UserAccountActions({ userId, name, status, role, archived, isSelf }: Props) {
  const [pending, startTransition] = useTransition();
  const [error, setError] = useState("");

  if (isSelf) return <span className="text-xs text-slate-500">내 계정</span>;

  const controls: AccountControl[] = [];
  if (archived) {
    controls.push({
      operation: "restore",
      label: "복원",
      emphasis: "primary",
      confirmMessage: `${name} 계정을 비활성 상태로 복원할까요?`,
    });
  } else {
    if (status !== "active") {
      controls.push({
        operation: "approve",
        label: status === "pending" ? "승인" : "재승인",
        emphasis: "primary",
      });
    }
    if (status !== "rejected") {
      controls.push({
        operation: "reject",
        label: status === "pending" ? "거절" : "비활성화",
      });
    }
    if (role === "admin") {
      controls.push({
        operation: "revoke_admin",
        label: "관리자 해제",
        confirmMessage: `${name}님의 관리자 권한을 해제할까요?`,
      });
    } else if (status === "active") {
      controls.push({
        operation: "grant_admin",
        label: "관리자 부여",
        confirmMessage: `${name}님에게 사용자 관리 권한을 부여할까요?`,
      });
    }
    controls.push({
      operation: "archive",
      label: "보관",
      emphasis: "danger",
      confirmMessage: `${name} 계정을 보관할까요?\n계정 이용이 중지되고 일반 목록에서 숨겨집니다. 기존 업무 기록은 보존됩니다.${role === "admin" ? "\n관리자 권한도 해제됩니다." : ""}`,
    });
  }

  function handleAction(control: AccountControl) {
    if (control.confirmMessage && !window.confirm(control.confirmMessage)) return;
    setError("");
    startTransition(async () => {
      try {
        const result = await manageUserAccount(userId, control.operation);
        if (result.error) setError(result.error);
      } catch {
        setError("요청을 처리하지 못했습니다. 다시 시도해 주세요.");
      }
    });
  }

  return (
    <div className="flex flex-col gap-2">
      <div className="flex flex-wrap gap-2">
        {controls.map((control) => (
          <button
            key={control.operation}
            type="button"
            disabled={pending}
            onClick={() => handleAction(control)}
            className={`whitespace-nowrap rounded-xl px-3 py-1.5 text-xs font-medium disabled:cursor-not-allowed disabled:opacity-50 ${
              control.emphasis === "primary"
                ? "bg-emerald-600 text-white hover:bg-emerald-700"
                : control.emphasis === "danger"
                  ? "border border-rose-200 text-rose-700 hover:bg-rose-50"
                  : "border border-slate-200 text-slate-600 hover:bg-slate-100"
            }`}
          >
            {control.label}
          </button>
        ))}
      </div>
      {pending ? <p role="status" className="text-xs text-slate-500">처리 중…</p> : null}
      {error ? <p role="alert" className="text-xs text-rose-700">{error}</p> : null}
    </div>
  );
}

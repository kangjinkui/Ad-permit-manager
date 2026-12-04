import Link from "next/link";
import { getPermits, getStaffList, getStaffProgress, type PermitFilters } from "@/lib/permits";
import { StaffProgressBoard } from "@/components/staff-progress-board";
import { PermitsFilter } from "@/components/permits-filter";
import { PermitsTableClient } from "@/components/permits-table-client";

type Props = {
  searchParams?: PermitFilters;
  canDelete?: boolean;
};

export async function PermitsTable({ searchParams = {}, canDelete = false }: Props) {
  const [permits, staffList, staffProgress] = await Promise.all([
    getPermits(searchParams),
    getStaffList(),
    getStaffProgress(),
  ]);

  const exportParams = new URLSearchParams(
    Object.entries(searchParams).filter((entry): entry is [string, string] => Boolean(entry[1])),
  ).toString();
  const exportHref = `/api/permits/export${exportParams ? `?${exportParams}` : ""}`;

  return (
    <div className="panel">
      <StaffProgressBoard progress={staffProgress} activeStaffName={searchParams.staffName} />

      <div className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <p className="eyebrow">Shared Records</p>
          <h2 className="mt-2 text-3xl font-semibold tracking-tight text-slate-950">
            허가/신고 목록
          </h2>
          <p className="mt-3 text-sm leading-7 text-slate-600">
            로그인한 담당자 전원이 실시간으로 공유하는 목록입니다.
          </p>
        </div>

        <div className="flex flex-wrap gap-2 text-sm">
          <span className="rounded-full bg-slate-100 px-3 py-2 text-slate-700">
            총 {permits.length}건
          </span>
          <Link
            href="/permits/upload"
            className="rounded-full border border-slate-200 bg-white px-3 py-2 font-medium text-slate-700 hover:bg-slate-50"
          >
            엑셀 일괄 업로드
          </Link>
          <a
            href={exportHref}
            download
            className="rounded-full bg-emerald-600 px-3 py-2 font-medium text-white hover:bg-emerald-700"
          >
            엑셀 다운로드
          </a>
        </div>
      </div>

      <div className="mt-6">
        <PermitsFilter defaultValues={searchParams} staffList={staffList} />
      </div>

      <PermitsTableClient permits={permits} canDelete={canDelete} />
    </div>
  );
}

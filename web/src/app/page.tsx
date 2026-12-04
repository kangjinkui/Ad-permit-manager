import type { Metadata } from "next";
import Link from "next/link";
import styles from "./page.module.css";

export const metadata: Metadata = {
  title: "광고물 허가·신고 관리 시스템",
  description: "강남구청 광고물 허가·신고 관리 시스템",
};

export default function Home() {
  return (
    <main className={styles.home}>
      <section className={styles.card} aria-labelledby="home-title">
        <header className={styles.header}>
          <h1 id="home-title" className={styles.title}>
            광고물 허가·신고
            <br />
            관리 시스템
          </h1>
        </header>
        <nav className={styles.actions} aria-label="시스템 메뉴">
          <Link href="/permits" className={`${styles.action} ${styles.primary}`}>
            허가/신고 목록 보기
            <span aria-hidden="true">→</span>
          </Link>
          <Link href="/login" className={`${styles.action} ${styles.secondary}`}>
            로그인 화면 보기
            <span aria-hidden="true">→</span>
          </Link>
        </nav>
      </section>
    </main>
  );
}

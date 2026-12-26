import type { ReactNode } from "react";

export function CenteredPage({ title, children }: { title: string; children: ReactNode }) {
  return (
    <main className="mx-auto flex min-h-dvh max-w-[40rem] flex-col items-center justify-center gap-4 px-4 text-center">
      <h1 className="text-3xl font-semibold text-balance">{title}</h1>
      {children}
    </main>
  );
}

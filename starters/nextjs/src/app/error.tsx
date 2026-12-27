"use client";

import { useEffect } from "react";
import { CenteredPage } from "@/components/centered-page";
import { Button } from "@/components/ui/button";

export default function ErrorPage({ error, retry }: { error: unknown; retry: () => void }) {
  useEffect(() => {
    console.error(error);
    // An error with a digest happened on the server, which reports it itself.
    const onServer = error instanceof Error && "digest" in error;
    if (process.env.NEXT_PUBLIC_SENTRY_DSN && !onServer) {
      void import("@/lib/browser-errors").then(({ captureException }) => captureException(error));
    }
  }, [error]);

  return (
    <CenteredPage title="Something went wrong">
      <Button size="lg" onClick={retry}>
        Try again
      </Button>
    </CenteredPage>
  );
}

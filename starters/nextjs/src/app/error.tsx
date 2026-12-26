"use client";

import { useEffect } from "react";
import { CenteredPage } from "@/components/centered-page";
import { Button } from "@/components/ui/button";

export default function ErrorPage({ error, retry }: { error: unknown; retry: () => void }) {
  useEffect(() => {
    console.error(error);
  }, [error]);

  return (
    <CenteredPage title="Something went wrong">
      <Button size="lg" onClick={retry}>
        Try again
      </Button>
    </CenteredPage>
  );
}

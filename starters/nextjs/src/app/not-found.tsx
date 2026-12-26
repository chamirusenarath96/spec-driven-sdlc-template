import Link from "next/link";
import { CenteredPage } from "@/components/centered-page";
import { buttonVariants } from "@/components/ui/button";

export default function NotFound() {
  return (
    <CenteredPage title="Page not found">
      <Link className={buttonVariants({ size: "lg" })} href="/">
        Go to the start page
      </Link>
    </CenteredPage>
  );
}

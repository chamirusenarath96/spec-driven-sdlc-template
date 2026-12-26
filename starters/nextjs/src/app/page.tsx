import { CenteredPage } from "@/components/centered-page";
import { buttonVariants } from "@/components/ui/button";

const docs = "https://github.com/chamirusenarath96/spec-driven-sdlc-template/tree/main/docs";

export default function Home() {
  return (
    <CenteredPage title="Your app is running">
      <p className="text-muted-foreground">
        Replace this page in <code className="font-mono">src/app/page.tsx</code>.
      </p>
      <a className={buttonVariants({ size: "lg" })} href={docs}>
        Read the docs
      </a>
    </CenteredPage>
  );
}

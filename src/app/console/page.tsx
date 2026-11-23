import type { Metadata } from "next";
import Container from "@/components/ui/Container";

/**
 * k3media.in/console/ → the staff attendance console.
 * This site is a static export on GitHub Pages, which cannot run the console's server code,
 * so the console is hosted separately (Vercel) and this page only forwards to it.
 */
const CONSOLE_URL = "https://console.k3media.in/login";

export const metadata: Metadata = {
  title: "K3 Console",
  robots: { index: false, follow: false },
};

export default function ConsoleRedirect() {
  return (
    <main className="flex min-h-[70dvh] items-center pt-28">
      {/* React hoists this into <head>: instant redirect without JavaScript */}
      <meta httpEquiv="refresh" content={`0; url=${CONSOLE_URL}`} />
      <Container>
        <p className="font-mono text-xs uppercase tracking-[0.18em] text-accent-deep">K3 Console</p>
        <h1 className="mt-4 font-display text-[clamp(2rem,5vw,4rem)] font-semibold leading-[1] tracking-[-0.03em]">
          Opening the staff console…
        </h1>
        <p className="mt-6 text-lg text-muted">
          If nothing happens, <a className="underline underline-offset-4" href={CONSOLE_URL}>open the console here</a>.
        </p>
      </Container>
    </main>
  );
}

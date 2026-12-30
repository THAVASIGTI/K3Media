#!/usr/bin/env bash
# Builds the Le Thia Cares website (a separate Next.js project) as a static demo
# served from k3media.in/demo/lethiacares/, and copies it into public/demo/lethiacares.
#
# The lethiacares project itself is never modified: it is copied to a scratch folder, given a
# static-export config with a /demo/lethiacares base path, and built there.
#
# Usage: scripts/build-lethiacares-demo.sh [path-to-lethiacares]   (default /home/tmt/pysys/k3_lethiacares)
set -euo pipefail

SRC="${1:-/home/tmt/pysys/k3_lethiacares}"
BASE="/demo/lethiacares"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$ROOT/public$BASE"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# Fails loudly if the source changed so much that an edit below no longer applies.
need() { grep -qF -- "$2" "$WORK/$1" || { echo "✗ $1 no longer contains: $2 (update this script)" >&2; exit 1; }; }

echo "→ Copying $SRC"
rsync -a --exclude node_modules --exclude .next --exclude out --exclude .git \
  --exclude .claude --exclude archive-old-photos --exclude docs --exclude '*.tsbuildinfo' \
  "$SRC/" "$WORK/"
# Hard links: instant and no extra disk (Turbopack refuses a symlinked node_modules).
cp -al "$SRC/node_modules" "$WORK/node_modules"

echo "→ Static export config (base path $BASE)"
cat > "$WORK/next.config.ts" <<EOF
import type { NextConfig } from "next";

// Demo build for k3media.in$BASE: static files only, so no server redirects or image optimisation.
const config: NextConfig = {
  output: "export",
  basePath: "$BASE",
  trailingSlash: true,
  images: { unoptimized: true },
  turbopack: { root: __dirname },
};
export default config;
EOF
# These only work at a domain's root, and the demo must not be indexed anyway.
rm -f "$WORK/src/app/robots.ts" "$WORK/src/app/sitemap.ts"

echo "→ Prefixing public paths"
# next/image and plain forms don't add the base path to hand-written paths.
need src/components/Photo.tsx 'src={`/${dir}/'
need src/components/Reviews.tsx 'src={`/team/'
need src/components/BookingBar.tsx 'action="/appointment"'
need src/app/layout.tsx '"/share.png"'
sed -i "s#src={\`/\${dir}/#src={\`$BASE/\${dir}/#" "$WORK/src/components/Photo.tsx"
sed -i "s#src={\`/team/#src={\`$BASE/team/#" "$WORK/src/components/Reviews.tsx"
sed -i "s#action=\"/appointment\"#action=\"$BASE/appointment/\"#" "$WORK/src/components/BookingBar.tsx"
sed -i "s#\"/share.png\"#\"https://k3media.in$BASE/share.png\"#" "$WORK/src/app/layout.tsx"
grep -rl 'src="/logo' "$WORK/src" | xargs -r sed -i "s#src=\"/logo#src=\"$BASE/logo#g"

# trailingSlash makes usePathname return "/journey/"; the header compares it with "/journey".
need src/components/Header.tsx 'const path = usePathname();'
sed -i 's#const path = usePathname();#const path = usePathname().replace(/(.)\\/$/, "$1");#' "$WORK/src/components/Header.tsx"

# The appointment page reads ?concern=&clinic=&treatment= on the server; a static page reads them in the browser.
need src/app/appointment/page.tsx 'await searchParams'
need src/app/appointment/page.tsx '<WhatsAppForm key='
cat > "$WORK/src/components/VisitForm.tsx" <<'EOF'
"use client";
import { useSearchParams } from "next/navigation";
import { WhatsAppForm } from "@/components/WhatsAppForm";
export function VisitForm() {
  const q = useSearchParams();
  const [concern, clinic, treatment] = ["concern", "clinic", "treatment"].map((k) => q.get(k) ?? undefined);
  return <WhatsAppForm key={`${concern}-${clinic}-${treatment}`} kind="visit" concern={concern} clinic={clinic} treatment={treatment} />;
}
EOF
sed -i -E \
  -e 's#^export default async function Page\(.*#export default function Page() {#' \
  -e '/await searchParams;$/d' -e '/^  const one = /d' \
  -e 's#<WhatsAppForm key=.*/>#<Suspense fallback={<WhatsAppForm kind="visit" />}><VisitForm /></Suspense>#' \
  -e '1i import { Suspense } from "react";\nimport { VisitForm } from "@/components/VisitForm";' \
  "$WORK/src/app/appointment/page.tsx"

echo "→ Building"
(cd "$WORK" && npx next build)

echo "→ Copying output to public$BASE"
rm -rf "$DEST"
mkdir -p "$DEST"
rsync -a "$WORK/out/" "$DEST/"
# Demo copy of a client's site: keep it out of search results (no duplicate of their domain).
find "$DEST" -name "*.html" -exec sed -i 's#<head>#<head><meta name="robots" content="noindex, nofollow"/>#' {} +
du -sh "$DEST"
echo "✓ Demo ready at $BASE/"

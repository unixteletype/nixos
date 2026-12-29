set -eu
root="${1:-.}"
test -f "$root/app/page.tsx"
test -f "$root/app/layout.tsx"
test -f "$root/app/api/health/route.ts"
test -f "$root/next.config.ts"
test -f "$root/tsconfig.json"
bad=$(find "$root" \( -name node_modules -o -name .next -o -name .git -o -name result -o -name '.worktrees' \) -prune -o -type f \( -name '*.js' -o -name '*.jsx' -o -name '*.mjs' -o -name '*.cjs' \) -print)
if [ -n "$bad" ]; then
  printf 'Use TypeScript, not JavaScript source:\n%s\n' "$bad" >&2
  exit 1
fi

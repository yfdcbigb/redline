#!/usr/bin/env bash
# Builds .tools/gno.exe from the v1.8.1 checkout at $GNOROOT with two
# one-line Windows fixes applied through `go build -overlay` (the checkout
# itself is not modified):
#   1. gnovm/pkg/packages/load_matches.go: filepath.ToSlash on the modcache
#      relative path (else: bad pkg path "gno.land\p\...").
#   2. gnovm/cmd/gno/common.go: fileExists must not deref a nil FileInfo when
#      os.Stat fails with a non-NotExist error (else: nil pointer instead of
#      the real type-check error).
# Plus one added file: test/lint deps resolve from $GNOROOT/examples.
set -euo pipefail
cd "$(dirname "$0")/.."
G="$(cygpath -u "$GNOROOT")"
O=.tools/overlay
mkdir -p "$O"
sed 's|pkgPath, err := filepath.Rel(modCachePath, pkg.Dir)|pkgPath, err := filepath.Rel(modCachePath, pkg.Dir)\n\t\tpkgPath = filepath.ToSlash(pkgPath) // redline overlay|' \
  "$G/gnovm/pkg/packages/load_matches.go" > "$O/load_matches.go"
sed 's|return !os.IsNotExist(err) \&\& !info.IsDir()|return err == nil \&\& !info.IsDir() // redline overlay|' \
  "$G/gnovm/cmd/gno/common.go" > "$O/common.go"
cat > "$O/zz_redline_fetcher.go" <<'GO'
package main

import "github.com/gnolang/gno/gnovm/pkg/packages/pkgdownload/examplespkgfetcher"

func init() { testPackageFetcher = examplespkgfetcher.New("") }
GO
GW="$(cygpath -w "$G")"; OW="$(cygpath -w "$PWD/$O")"
python - "$GW" "$OW" <<'PY'
import json, sys
g, o = sys.argv[1], sys.argv[2]
json.dump({"Replace": {
  g + r"\gnovm\pkg\packages\load_matches.go": o + r"\load_matches.go",
  g + r"\gnovm\cmd\gno\common.go": o + r"\common.go",
  g + r"\gnovm\cmd\gno\zz_redline_fetcher.go": o + r"\zz_redline_fetcher.go",
}}, open(".tools/overlay.json", "w"), indent=1)
PY
(cd "$G" && go build -overlay "$(cygpath -w "$OLDPWD")\.tools\overlay.json" -o "$(cygpath -w "$OLDPWD")\.tools\gno.exe" ./gnovm/cmd/gno)
echo "built .tools/gno.exe"

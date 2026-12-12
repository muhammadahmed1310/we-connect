# frozen_string_literal: true

# Fail the deploy if frontend assets were not compiled into this release.
# Root cause we are guarding against: publishing a raw git tree without
# `assets:precompile` → importmap points at missing application.js → Bootstrap
# never loads → Actions / Add Filters break on every page.

namespace :deploy do
  desc 'Abort if this release has an uncompiled or broken asset manifest'
  task :verify_assets do
    on roles(:app) do
      within release_path do
        out = capture(:bash, '-lc', %Q{
          set -e
          manifest="#{release_path}/config/manifest.json"
          assets_root="#{release_path}/public/assets"
          if [ ! -f "$manifest" ]; then
            echo "MISSING_MANIFEST"
            exit 0
          fi
          python3 - "$manifest" "$assets_root" <<'PY'
import json, sys
from pathlib import Path

manifest_path = Path(sys.argv[1])
assets_root = Path(sys.argv[2])
data = json.loads(manifest_path.read_text())
assets = data.get("assets") or {}

required = [
    "application.js",
    "controllers/application.js",
    "controllers/filters_controller.js",
    "controllers/bulk_action_controller.js",
    "main.css",
]

missing_keys = [k for k in required if not str(assets.get(k) or "").strip()]
if missing_keys:
    print("UNCOMPILED:" + ",".join(missing_keys))
    raise SystemExit(0)

missing_files = []
for logical in required:
    digest = assets[logical]
    path = assets_root / digest
    if not path.is_file():
        missing_files.append(str(path))

if missing_files:
    print("MISSING_FILES:" + "|".join(missing_files))
    raise SystemExit(0)

print("OK")
PY
        }).strip

        case out
        when 'OK'
          info '[verify_assets] Critical digested assets present for this release.'
        when /^UNCOMPILED:(.*)/
          abort <<~MSG
            [verify_assets] Asset manifest looks uncompiled/incomplete.
            Missing logical assets: #{$1}
            Always deploy with Capistrano (`bin/deploy`) so assets:precompile runs.
            Do not publish a raw git archive / manual symlink release.
          MSG
        when /^MISSING_FILES:(.*)/
          abort <<~MSG
            [verify_assets] Manifest points at digested files that are not on disk:
            #{$1.split('|').map { |p| "  - #{p}" }.join("\n")}
            Re-run assets:precompile before publishing this release.
          MSG
        when 'MISSING_MANIFEST'
          abort '[verify_assets] config/manifest.json is missing from the release.'
        else
          abort "[verify_assets] Unexpected verification result: #{out.inspect}"
        end
      end
    end
  end

  desc 'HTTP-check that application.js resolves after restart (rollback on failure)'
  task :verify_frontend_http do
    on roles(:app) do
      ok = capture(:bash, '-lc', <<~BASH).strip
        set -e
        for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
          if curl -fsS --max-time 5 http://127.0.0.1:3000/users/sign_in >/tmp/wehub-signin.html 2>/dev/null; then
            break
          fi
          sleep 1
        done
        if [ ! -s /tmp/wehub-signin.html ]; then
          echo "FAIL:app-not-responding"
          exit 0
        fi
        app=$(python3 - <<'PY'
import re
html=open("/tmp/wehub-signin.html").read()
m=re.search(r'"application":\\s*"([^"]+)"', html)
print(m.group(1) if m else "")
PY
        )
        if [ -z "$app" ]; then
          echo "FAIL:no-application-pin"
          exit 0
        fi
        code=$(curl -sS -o /dev/null -w '%{http_code}' --max-time 20 "http://127.0.0.1:3000$app" || true)
        if [ "$code" = "200" ]; then
          echo "OK:$app"
        else
          echo "FAIL:$code:$app"
        fi
      BASH

      if ok.start_with?('OK:')
        info "[verify_frontend_http] #{ok}"
      else
        error "[verify_frontend_http] Frontend check failed: #{ok}"
        error 'Rolling back to previous release…'
        begin
          Rake::Task['deploy:rollback'].reenable
          invoke 'deploy:rollback'
        rescue StandardError => e
          error "Automatic rollback failed (#{e.class}: #{e.message})."
          error 'Manually: ln -sfn /var/www/wehub/releases/<previous> /var/www/wehub/current && systemctl --user restart wehub_puma_staging'
        end
        abort 'Deploy aborted: application.js not serving (Actions/Add Filters would break).'
      end
    end
  end
end

# Before flipping `current`, stop any release that skipped / failed asset compile.
before 'deploy:publishing', 'deploy:verify_assets'

# After go-live + restart, confirm the browser can load application.js.
after 'deploy:finished', 'deploy:verify_frontend_http'

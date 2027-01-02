#!/usr/bin/env bash
# Only the named fork may receive a commit. Never push to the fetch URL.
set -euo pipefail
[[ "$GITHUB_REPOSITORY" == Sherlock1379/OpenWrtAction && "$GITHUB_REF" == refs/heads/main ]]
[[ "$(git remote get-url --push origin)" =~ ^https://github\.com/Sherlock1379/OpenWrtAction(\.git)?$ ]]
git fetch --no-tags https://github.com/smallprogram/OpenWrtAction.git refs/heads/main
up=$(git rev-parse FETCH_HEAD)
echo "Upstream main: $up" >> "$GITHUB_STEP_SUMMARY"
if git merge-base --is-ancestor "$up" HEAD; then
    echo 'changed=false' >> "$GITHUB_OUTPUT"
    exit 0
fi

git config user.name 'github-actions[bot]'
git config user.email '41898282+github-actions[bot]@users.noreply.github.com'
# Preserve the fork's workflows. Keep a report if their upstream versions change.
base=$(git merge-base HEAD "$up")
git diff --name-only "$base" "$up" -- .github/workflows >> "$GITHUB_STEP_SUMMARY"
git merge --no-ff --no-commit "$up" || git rev-parse --verify MERGE_HEAD >/dev/null
git restore --source=HEAD --staged --worktree -- .github git_log custom \
    config/openwrt_config/X86.config config/immortalwrt_config/X86.config docs/README.md
# Never revive platform files removed from this fork.
git rm -rqf --ignore-unmatch -- config/lede_config config/seed/lede_config diy_script/lean_diy \
    diy_script/lede_dependence git_log/lede platform_lean.sh tmp/disable_config/lean \
    tmp/disable_feeds_config/lean.feeds.conf.default tmp/disable_workflow/2026-04-19/test_lean.yml
if [[ -n "$(git ls-files -u)" ]]; then
    git diff --name-only --diff-filter=U | tee -a "$GITHUB_STEP_SUMMARY"
    echo "::error::Resolve upstream conflicts before building. No changes pushed."
    exit 1
fi
# Import the original catalog as data. Do not run newly fetched scripts with write credentials.
git show HEAD:custom/policy.py > "$RUNNER_TEMP/check-catalog.py"
cmp "$RUNNER_TEMP/check-catalog.py" custom/policy.py
git show "$up:docs/README.md" > "$RUNNER_TEMP/upstream.md"
python3 custom/policy.py import-catalog --file "$RUNNER_TEMP/upstream.md"
python3 custom/policy.py generate
grep -Fxq 'source_code_platforms=(openwrt immortalwrt)' compile_script/platforms.sh
grep -Fxq 'openwrt_platforms=(X86)' compile_script/platforms.sh
grep -Fxq 'immortalwrt_platforms=(X86)' compile_script/platforms.sh
git add -- docs/README.md custom/review.md config/openwrt_config/X86.config config/immortalwrt_config/X86.config
git commit -m "Sync upstream $up and apply X86 policy"
git push origin HEAD:refs/heads/main
echo 'changed=true' >> "$GITHUB_OUTPUT"

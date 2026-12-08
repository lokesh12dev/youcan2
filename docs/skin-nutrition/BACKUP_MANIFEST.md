# Local recovery checkpoints

Initial: `~/YouCan-recovery/20261207T232702-initial`. Its `SHA256SUMS` verified every checkpoint file. The recovery script cloned the bundle into a separate directory, applied binary-aware staged and unstaged patches, extracted untracked source, and compared the result to the working copy. The active checkout was not reset.

Final source checkpoint: the latest sealed `*-final` directory under `~/YouCan-recovery`; verify its `SHA256SUMS` before use. Its evidence directory contains the final analyzer run (`No issues found`), the full test log (1,359 passed, 3 skipped), the focused Skin log (22 passed), the cross-feature focused log (63 passed), the iOS verification log, the WebAssembly build log, the ARM64 APK build log, the bundle audit JSON, build artifact hashes, media reconciliation, four iPhone 17 screenshots, and the desktop web capture.

Each checkpoint includes the branch and commit, history, status, tracked asset path inventory, Git bundle, binary patches, untracked source archive, and `RECOVER.md`. The model schema is preserved in source. Signing material, ignored SDK configuration, build caches, user profiles, and raw research media are excluded. Logs and captures are stored locally alongside the checkpoints.

Recover only into a new directory. Verify `shasum -a 256 -c SHA256SUMS`, clone `main.bundle` with `git clone -b main`, apply nonempty `staged.patch` using `git apply --index`, apply nonempty `unstaged.patch` using `git apply`, then extract `untracked.tar.gz` in the clone. Recreate ignored machine-specific configuration using local SDKs and secure signing storage.

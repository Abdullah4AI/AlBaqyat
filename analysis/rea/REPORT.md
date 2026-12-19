# REA installation and static Baqyat inspection

Completed 2026-10-29 against `/Applications/Baqyat2.app/Wrapper/Baqyat2.app`.

REA **6.8.0** is installed locally and callable with:

```sh
/Users/abdullahalrashoudi/Documents/Codex/2026-10-29/task/.tools/rea-cli --version
```

The wrapper selects the task-local Node **v24.22.2** and keeps REA's Swift helper module cache under `.tools/cache/rea-swift`. Existing system Node v26.10.0 does not satisfy this REA version's declared engine range. No global executable, MCP registration, agent skill registration, system security permission or optional reverse-engineering engine was installed/changed. Frida is absent.

## Acquisition and verification

- Official registry `https://registry.npmjs.org/rea-agents/latest` reported version 6.8.0 and repository `git+https://github.com/morluto/rea.git`. Metadata is saved in `rea-npm-latest.json`.
- REA tarball came from `https://registry.npmjs.org/rea-agents/-/rea-agents-6.8.0.tgz`; its SHA512 was checked against registry integrity. No signature-verification claim is made.
- Node came from `https://nodejs.org/dist/v24.22.2/node-v24.22.2-darwin-arm64.tar.gz`; its SHA256 was checked against the official release SHASUMS256.txt.
- Published package manifest and prepare script were read before installation. Dependency resolution used empty task-local npm configs, the official registry, and a task-local cache. All resolved HTTP dependency origins were registry.npmjs.org.
- `npm ci` installed 149 packages with `--omit=optional --ignore-scripts --no-audit --no-fund`. REA's version and help commands passed. Lockfile: `.tools/rea/package-lock.json`.
- Plans/logs: `installation-plan.json`, `resolved-dependency-plan.json`, `dependency-plan.log`, `install.log`.

## Verified findings

| Finding | Evidence |
| --- | --- |
| Inventory complete within container scope: 200 regular files, 74 directories; 265 graph nodes, 274 occurrences; zero integrity contradictions | `artifact-summary.json`, full `artifact-evidence.json`; inventory `ev_196caa338d00e8d8ebfe53a1c6de2f2e777504b6b3c6561266097a99d1307ac3` |
| Shallow iOS application layout, main executable Baqyat2, nine packaged frameworks plus a nested resource bundle | `apple-graph-evidence.json`, `ev_a695c8ceacc668663f74043ab5af12971952b867c6110a867839939b8e2cda64` |
| Bundle identifier com.arabia-it.Azkar; displayed version 4.0 (1); iPhone/iPad device families; portrait-only orientation on both; UIRequiresFullScreen=true | `plist-evidence-verified.json`, `ev_3b57d765d1486255c64c392ceef97d12d0f4fd85eef42cba25d9a40c9ae5c023` |
| Executable arm64; Mach-O build metadata minimum iOS 9.0 / SDK 11.1; Info.plist separately says MinimumOSVersion 27.0. These values disagree and should not be used to infer a single original build environment | `macho-evidence.json`, `plist-evidence-verified.json` |
| LC_ENCRYPTION_INFO_64 declares cryptid=1, cryptoff=49152, cryptsize=4096. No decryption, runtime dumping, signature alteration or native-code reconstruction performed | `macho-evidence.json`, `ev_a1450ddc77244a19dfababc51b84ebf5868f2c02239881d44f4d79daff4ef612` |
| One compiled asset catalog, 137 metadata records. No rendition image extraction | `assets-evidence.json`, `ev_c5c0d44c6d50bda0d77973e22020297c3322d93b5cb139100593bfb7543ad25d` |
| Authored UI resources indicate dhikr reading and source/virtue/ruling/sharing screens, search/categories, achievements, tasbeeh counter, and settings for font, size, tashkeel, night reading and language | `ui-summary-excluding-konooz.json`, derived from both Interface Builder evidence files |
| All 200 original regular-file SHA256 values still match the initial REA inventory after analysis | `integrity-after-analysis.json` |

## UI evidence scope

`interface-evidence.json` decoded the first 64 documents; the CLI has a hard maximum of 64. Increasing to 128 was rejected before analysis (`interface-expanded-evidence.json`).

To cover the omitted resources, an analysis-only non-runnable bundle was made under `selected-resources.app`, containing Info.plist and the previously omitted SecondCircle, Sebha, Settings and categoryview resources. It contains no executable and excludes Konooz. `selected-resource-provenance.json` records every copied file's original path and SHA256. `interface-selected-evidence.json` contains its 16 decoded documents.

The combined summary excludes the requested الكنوز feature and Konooz references in the shared search labels. Raw inventory/evidence still truthfully describes the original app. Static labels can be placeholders; decoded class names and connections do not prove runtime behavior. REA leaves private embedded archive fields and some hierarchy/geometry unsupported. Asset-to-interface joins remain partial. No pixel-perfect or complete functional recovery is claimed.

## Sandbox recovery and remaining limitations

The first plist call failed because Swift's default module cache was outside writable roots. The supported `REA_DARWIN_MODULE_CACHE_PATH` override now points into `.tools`. A second call reached `/usr/bin/file` but the sandbox blocked process-table supervision (EPERM). Its reported PID 44450 was confirmed absent using an approved read-only `ps` check. Subsequent static native-utility calls succeeded through per-command approval; no permanent security settings changed. Failed-call logs are preserved rather than overwritten.

There is no remaining installation blocker. Pure artifact inventory/projection works in the sandbox. REA's macOS native-utility commands require approved process supervision in this execution environment. Native code inside declared encrypted ranges remains unavailable and is outside this task's allowed analysis path.

For the rebuild, use fresh adaptive layouts rather than carrying forward the observed portrait/full-screen restrictions. Preserve reading selection, scroll/page position and counter state when width/orientation changes; support compact navigation externally and a sidebar/detail layout internally. Use logical leading/trailing layout, Arabic Dynamic Type and VoiceOver semantics. Device testing, actual fold transitions, audio behavior and full content correctness remain separate implementation validation work.

Only static local inspections were requested and run. The original application was not launched or modified by this REA work, its user-data container was not accessed, and no target binaries were uploaded.

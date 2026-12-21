# dwy-ai-experience

A public source monorepo for shared libraries and development tools, with public npm/PyPI packages, organized by foundation area and tooling responsibility.

[中文](README.md) · [Documentation](docs/README.md) · [Repository layout](docs/repository-layout.md) · [Source and package distribution](docs/private-distribution.md)

## Layout

| Path | Package / purpose |
| --- | --- |
| `tools/dwy-cli/` | `create-dwy`: CLI, project scaffolding, and AI configuration sync |
| `tools/dwy-cli/templates/ai-tools/` | Distributable skills, rules, hooks, and hook manifests |
| `tools/dwy-cli/templates/project/` | Project scaffolding templates |
| `foundations/backend-py/src/dwyeapi/` | `dwyeapi`: FastAPI infrastructure |
| `foundations/backend-py/src/dwyeapi/device/` | `dwyeapi[device]`: device identity |
| `foundations/backend-py/src/dwyeapi/auth/` | `dwyeapi[auth]`: application authentication and separate admin sessions |
| `foundations/web/eui/` | `@dwydev/eui`: Vue components |
| `foundations/web/playground/` | Documentation and component demos |
| `foundations/apple/` | AppleAppKit: iOS/macOS frameworks, authentication, tests, and templates |
| `ci/`, `scripts/`, `.github/` | Shared validation and build/release tooling |

Apple and Flutter use `foundations/apple/playground/` and `foundations/flutter/playground/` as their Playground documentation entry points. Runnable examples remain under `foundations/apple/Examples/` and `foundations/flutter/examples/`.

The root `Package.swift` provides the remote SwiftPM entry point; implementation and tests live under `foundations/apple/`. The root `package.json`, `pnpm-workspace.yaml`, and `pnpm-lock.yaml` manage the CLI and frontend packages. Python packages use uv separately.

The root `.claude/` and `.agents/` configure development of this repository; distributable AI templates belong to `tools/dwy-cli/templates/ai-tools/`.

## Development

Use the Node version in `.node-version` and the pnpm version declared in the root `package.json`. Run from the repository root:

```bash
pnpm install --frozen-lockfile
uv sync --project ci --frozen

pnpm build:frontend
pnpm --dir foundations/web/playground dev
node tools/dwy-cli/bin/index.js --help
```

The locked Python development environment under `ci/` references the local EAPI, application authentication, and device fingerprint packages.

## Validation

```bash
uv run --project ci --frozen pytest foundations/backend-py/tests foundations/backend-py/src/dwyeapi/auth/tests scripts/tests -q -o asyncio_mode=auto
pnpm --dir foundations/web/eui test
pnpm --dir tools/dwy-cli test
swift test
```

Apple validation requires a full Xcode installation. For local Node 26 Vitest/jsdom Web Storage compatibility, see [docs/private-distribution.md](docs/private-distribution.md).

## Integration and distribution

- Authentication overview: [docs/auth.md](docs/auth.md).
- EUI integration/design and Tasks guides: [docs/README.md](docs/README.md).
- Apple frameworks and examples: [foundations/apple/README.md](foundations/apple/README.md).
- Public source and package installation: [docs/private-distribution.md](docs/private-distribution.md).

GitHub source is public; npm/PyPI packages are public and available for anyone to install. Package tags trigger `.github/workflows/publish-*.yml` using OIDC. `dwy upgrade` updates from public npm, and bundled CLI templates do not require repository access. SwiftPM continues to use semantic tags in the same Git repository. Cross-package CI and optional GitHub snapshots remain in `.github/workflows/private-release.yml`.

Historical migration, release, and consumer verification evidence lives in [docs/archive/README.md](docs/archive/README.md); it is not the current integration guide.

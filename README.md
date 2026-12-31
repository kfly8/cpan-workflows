# cpan-workflows

Reusable workflows of GitHub Actions, shared by the CPAN modules of [kfly8](https://metacpan.org/author/KFLY) written with
[Minilla](https://metacpan.org/pod/Minilla). They test a module, and publish it when a pull request gets merged.

| Workflow | |
| --- | --- |
| [`test.yml`](.github/workflows/test.yml) | Tests on Perl 5.24 to 5.44, and builds the distribution as a release would ([`dist.yml`](.github/workflows/dist.yml)) |
| [`mutation.yml`](.github/workflows/mutation.yml) | Shows which lines of a pull request the tests run, but do not check, with [Test2::Mutation](https://metacpan.org/pod/Test2::Mutation) |
| [`tagpr.yml`](.github/workflows/tagpr.yml) | Keeps a pull request open with the next release, thanks to [tagpr](https://github.com/Songmu/tagpr) and `minil prepare` |
| [`release.yml`](.github/workflows/release.yml) | Builds and attests the archive ([`build.yml`](.github/workflows/build.yml)), uploads it to PAUSE, then creates the release on GitHub |

## Release a module

1. Each pull request describes what the users will notice under `{{$NEXT}}` in `Changes`.
2. tagpr keeps a pull request open: the new version, `Changes` and `META.json`. Approve its CI, on its page.
3. The next version is a patch: v1.0.1 after v1.0.0. For another one, give the label `tagpr:minor` or `tagpr:major` to this
   pull request, then run the workflow `tagpr` again.
4. Merge it. This cannot be undone: PAUSE does not accept the same version twice.

When a job fails, run it again from its page.

Anybody can check where an archive comes from:

```sh
gh attestation verify kura-v1.0.0.tar.gz --repo kfly8/kura \
    --signer-workflow kfly8/cpan-workflows/.github/workflows/build.yml
```

## Use them in a module

Replace `<commit>` by the full SHA of a release of this repository. Dependabot updates it.

`.github/workflows/test.yml`

```yaml
name: test
on:
  push:
    branches: [main]
  pull_request:
  workflow_call: # by release.yml
permissions:
  contents: read
jobs:
  test:
    uses: kfly8/cpan-workflows/.github/workflows/test.yml@<commit> # v1.0.0
```

A module with its own tests can call `dist.yml` instead of `test.yml`.

`.github/workflows/mutation.yml`

```yaml
name: mutation
on:
  pull_request:
    types: [opened, reopened, synchronize, ready_for_review]
    paths: ["lib/**.pm"]
permissions:
  contents: read
concurrency:
  group: mutation-${{ github.ref }}
  cancel-in-progress: true
jobs:
  mutation:
    uses: kfly8/cpan-workflows/.github/workflows/mutation.yml@<commit> # v1.4.0
```

It only looks at the lines of `lib` that the pull request changes, and shows the mutants that survive next to them and in the
summary of the job, with [test2-mutation-action](https://github.com/kfly8/test2-mutation-action). They are not a failure, as
some do no harm. It starts when the pull request is no draft anymore. Do not make this check a required one: it does not run
for a pull request without a module. When `test.yml` gets `modules` or `integration-modules`, give all of them as `modules` here, or
the lines that only these tests run are "not reached".

`.github/workflows/tagpr.yml`

```yaml
name: tagpr
on:
  push:
    branches: [main]
  workflow_dispatch: # after having changed the labels of the pull request
permissions: {}
# One after the other, and all of them: only the run of its merge commit creates the tag
concurrency:
  group: tagpr
  queue: max
jobs:
  tagpr:
    permissions:
      actions: write
      contents: write
      issues: read
      pull-requests: write
    uses: kfly8/cpan-workflows/.github/workflows/tagpr.yml@<commit> # v1.0.0
```

`.github/workflows/release.yml`

```yaml
name: release
on:
  workflow_dispatch: # by tagpr.yml, on the tag
permissions: {}
concurrency:
  group: release-${{ github.ref }}
jobs:
  test:
    permissions:
      contents: read
    uses: ./.github/workflows/test.yml
  release:
    needs: test
    permissions:
      attestations: write
      contents: write
      id-token: write
    uses: kfly8/cpan-workflows/.github/workflows/release.yml@<commit> # v1.0.0
    secrets:
      PAUSE_TOKEN: ${{ secrets.PAUSE_TOKEN }}
```

`.tagpr`

```ini
[tagpr]
    releaseBranch = main
    command = minil prepare "$TAGPR_NEXT_VERSION"
    changelog = false
    versionFile = lib/My/Module.pm
    vPrefix = true
    release = false
```

And in `minil.toml`, `do_not_upload_to_cpan = true` under `[release]`.

Then, in the settings of the repository:

- Actions: allow GitHub Actions to create pull requests, and require actions to be pinned to a full-length commit SHA.
- Environments: `pause`, restricted to the tags `v*`, with the secret `PAUSE_TOKEN`: see below.

### The token of PAUSE

All the modules share one token, as PAUSE cannot restrict it to a module. It expires after 180 days at most. To replace it:

1. [Create a token](https://pause.perl.org/pause/authenquery?ACTION=new_token). PAUSE shows it only once.
2. Run `sh author/set-token.sh`, which asks for it, and stores it in the environment `pause` of each repository listed by
   [`author/modules.txt`](author/modules.txt). It requires the [GitHub CLI](https://cli.github.com/).
3. Once it has printed `ok` for all of them, revoke the previous token, from the list of tokens of PAUSE.

### From versions such as 0.10

tagpr only knows versions such as v1.2.3. For CPAN, 0.10 is v0.100.0, and v0.11.0 is older than it. Before the first release:

- write `v0.100.0` instead of `0.10` in the module and in `META.json`, as `minil prepare` refuses to change the format;
- add the tag `v0.100.0` to the commit of 0.10.

The next version is then v0.100.1, or v1.0.0 with the label `tagpr:major`. [`check-version.pl`](author/check-version.pl) refuses
the ones CPAN would see as older.

## What is locked

- Actions: by the SHA of their commit. Only `setup-caravan` uses another one, `actions/cache`, by its SHA too.
- Minilla and its dependencies. They build what gets published, and `tagpr.yml` runs them next to a token which can push tags,
  so they have to be trusted. [`minilla/`](minilla) has a `cpanfile`, and the versions and checksums of all that it needs.
  After having changed the `cpanfile`, run [`caravan install`](https://github.com/miyagawa/caravan) there with Perl 5.42.
  It skips releases younger than three days.
  Each week, [`audit.yml`](.github/workflows/audit.yml) looks for known vulnerabilities in these versions. When it fails, run
  `caravan audit --fix` there, with `--cooldown-exempt <module>` if the fix is that young. If there is no fix and it does not
  matter here, tell why in [`caravan.toml`](minilla/caravan.toml), with a date to look at it again.
- Caravan, where it installs Minilla: by its checksum, in [`caravan.sh`](author/caravan.sh).
- The dependencies of the tests are not, on purpose: they have to fail when a new version of a dependency breaks the module, as
  it would for the users. The tests also take the latest Caravan. These jobs can only read the repository.

To release this repository, create a release on GitHub with the next tag. Each module gets a pull request of Dependabot.

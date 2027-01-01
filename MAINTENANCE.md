# sevenx-recipes — maintenance reference

## How Symfony Flex picks a recipe slot

When `composer require` installs or updates a package, Symfony Flex queries this
repo's `index.json`, looks up the package's registered recipe versions, and runs
the following resolution to decide which directory to serve:

1. **Branch-alias substitution** — if the installed version starts with `dev-` *and*
   the package's `composer.json` has a matching `extra.branch-alias` entry, the
   alias replaces the raw version string (e.g. `dev-5.x-LB` → `1.4.x-dev`).
2. **Normalisation** — the regex `/^dev-|^v|\.x-dev$|-dev$/` is stripped, then the
   result is collapsed to `MAJOR.MINOR` (e.g. `1.4.x-dev` → `1.4`).
3. **Slot selection** — registered recipe versions are iterated in **descending**
   order; the first one that is `<=` the normalised version wins.

---

## Package: `se7enxweb/exponential-platform-dxp`

### Branch-alias map (in `exponential-platform-dxp/composer.json` per branch)

| Package repo branch | Composer require version | branch-alias            | Flex normalises to | Recipe slot |
|---------------------|--------------------------|-------------------------|--------------------|-------------|
| `4.6`               | `dev-4.6`                | `1.0.x-dev`             | `1.0`              | **`1.0`**   |
| `4.6.x-LB`         | `dev-4.6.x-LB`           | `1.2.x-dev`             | `1.2`              | **`1.2`**   |
| `5.x` (was `master`) | `5.x-dev`               | none (numeric branch)   | `5.9999999`        | **`5.1`**   |
| `5.0`               | `5.0.x-dev`              | none (numeric branch)   | `5.0`              | **`5.0`**   |
| `6.0`               | `6.0.x-dev`              | none (numeric branch)   | `6.0`              | **`6.0`**   |
| `5.x-LB`           | `dev-5.x-LB`             | `1.4.x-dev`             | `1.4`              | **`1.4`**   |
| `6.x-LB`           | `dev-6.x-LB`             | `1.5.x-dev`             | `1.5`              | **`1.5`**   |

> The `4.6.x-dev` slot is what a project requiring `"se7enxweb/exponential-platform-dxp": "4.6.x-dev"`
> gets, which is how `exponential-platform-v4x-dxp-skeleton` installs: a numeric branch (`4.6`)
> has no `dev-` version, so its branch alias does not apply and Flex normalises `4.6.x-dev` to
> `4.6`, which selects this slot. It ships the **4.6** frontend build (the encore files and
> security configuration of the Ibexa 4.6 recipe, Encore 3, webpack pinned to 5.106.2 because
> later webpack 5 releases removed what Encore 3 copyFiles needs). The other slots ship the 5.0
> frontend build (`@ibexa/frontend-config` v5) with Encore 6, which works with current webpack 5.
>
> The `4.6` slot is a copy of `4.6.x-dev` for released 4.6 versions of the metapackage: a tag such
> as `v4.6.33.1` normalises to `4.6`, and without a `4.6` slot the highest slot at or below it would
> be `1.5` (the 6.x Legacy Bridge slot). Keep `4.6` and `4.6.x-dev` in step.
>
> The `2.5` and `3.3` slots exist so that the eZ Platform 2.5 and 3.3 lines of the metapackage
> (tags `v2.5.32.N`, `v3.3.44.N`, normalised to `2.5` and `3.3`) do not fall through to `1.5`, the
> 6.x Legacy Bridge slot, whose Ibexa 6 bundles do not exist in those stacks. They are deliberately
> empty (manifest only): the projects on those lines (Exponential Platform Nexus 1.0/1.1, Platform
> Legacy 3.x) commit their own configuration, as they did when they required `se7enxweb/oss`, which
> has no recipe.
>
> The `5.x` branch (renamed from `master`) is numeric, so its branch alias does not apply either:
> Flex normalises `5.x-dev` to `5.9999999` and takes the highest slot at or below it, `5.1`.
> `5.1` is a copy of `1.3` (DXP 5.x, no Legacy Bridge), so a `5.x-dev` project gets exactly what a
> `dev-master` project got from `1.3`. Keep `1.3`, `5.0` and `5.1` in step. `6.0.x-dev` selects `6.0`.
>
> The `5.0` slot is a copy of `5.1` for the `5.0` branch of the package, which Flex normalises to `5.0`. That branch has no
> Legacy Bridge either. Do not delete either slot.
>
> One setting is not in the `5.0` slot: `ibexa.orm.hide_platform_tables`, which keeps the tables of the platform out of
> the commands of Doctrine. The `5.0` branch of the package installs a core without this setting, and a project would
> stop with "Unrecognized option". The other slots need `se7enxweb/exponential-platform-dxp-core` from 4.6.33.10, 5.1.7
> or 6.0.0.9 on.

### Recipe slot → what it contains

| Slot        | Stack variant                                      | Directory                                         |
|-------------|----------------------------------------------------|---------------------------------------------------|
| `1.0`       | Ibexa DXP 4.6 — pure (no Legacy Bridge)            | `se7enxweb/exponential-platform-dxp/1.0/`         |
| `1.2`       | Ibexa DXP 4.6 + eZ Publish Legacy Bridge           | `se7enxweb/exponential-platform-dxp/1.2/`         |
| `1.3`       | Ibexa DXP 5.x — pure (no Legacy Bridge)            | `se7enxweb/exponential-platform-dxp/1.3/`         |
| `1.4`       | Ibexa DXP 5.x + eZ Publish Legacy Bridge ← **you are here** | `se7enxweb/exponential-platform-dxp/1.4/` |
| `1.5`       | DXP 6.0 + Legacy Bridge 6.x: the `6.0` slot plus the legacy files, bundles and scripts of `1.4` | `se7enxweb/exponential-platform-dxp/1.5/` |
| `4.6.x-dev` | Ibexa DXP 4.6 (4.6 frontend build; v4x skeleton)    | `se7enxweb/exponential-platform-dxp/4.6.x-dev/`  |
| `2.5`       | eZ Platform 2.5 line (`v2.5.x.y`): manifest only, no files or bundles | `se7enxweb/exponential-platform-dxp/2.5/` |
| `3.3`       | eZ Platform 3.3 line (`v3.3.x.y`): manifest only, no files or bundles | `se7enxweb/exponential-platform-dxp/3.3/` |
| `5.0`       | Ibexa DXP 5.x — pure (copy of `5.1`, for the `5.0` branch) | `se7enxweb/exponential-platform-dxp/5.0/`         |
| `5.1`       | Ibexa DXP 5.x — pure (copy of `1.3`, for the `5.x` branch) | `se7enxweb/exponential-platform-dxp/5.1/`  |
| `6.0`       | Ibexa DXP 6.0 — upstream `ibexa/oss` 6.0 recipe, Symfony 8 | `se7enxweb/exponential-platform-dxp/6.0/`  |

### Stale / unregistered directories (do not use)

The following directory exists on disk, with its compiled
`se7enxweb.exponential-platform-dxp.4.6.x-LB-dev.json`, but is **not registered**
in `index.json` and is therefore never served by Flex. It is superseded by `1.2`.
Changes that apply to every slot are still made in it, so it does not drift.

- `se7enxweb/exponential-platform-dxp/4.6.x-LB-dev/` — superseded by `1.2`

`5.x-LB-dev/`, `dev-5.x-LB/` and `dev-master/` were removed together with their
compiled JSON files.

---

## What Flex actually downloads

Flex never reads the slot directories. For a selected slot it downloads the
compiled file named by `recipe_template` in `index.json`, for example
`se7enxweb.exponential-platform-dxp.1.4.json` from the repository root on
`master`. That file holds, under `manifests.<package>`:

- `manifest` — the slot's `manifest.json`, parsed;
- `files` — every regular, non-empty file of the slot (plus `manifest.json`
  itself), base64-encoded in `contents`, with an `executable` flag. Symbolic
  links and `.gitkeep` placeholders are left out; links that a project needs are
  created by the slot's `bin/install-legacy-links`;
- `ref` — the commit the file was last rebuilt on. Flex records it in a
  project's `symfony.lock` and reports a recipe update when the served `ref`
  differs, so it changes on every rebuild that changes content.

**A change to a slot directory reaches nobody until it is compiled into that
JSON file.** Editing only the slot directory changes nothing for Flex clients.

Flex copies recipe files only when the recipe is installed (or when a project
runs `composer recipes:update`). Projects that already installed a recipe keep
their copies of its files and must apply a fix to their own files themselves.

## Workflow: updating a recipe file

1. Identify which **stack variant** the change belongs to (see table above).
   A fix that applies to every stack is made in every slot directory.
2. Edit the file inside the corresponding **slot directory**.
3. Compile the slot into its served JSON file, from the repository root. Do this
   for every change, not only when files were added or removed:
   ```bash
   bin/build-recipe-manifest se7enxweb/exponential-platform-dxp 1.4
   ```
   The tool (Python 3) re-encodes the slot's files and manifest, sets `ref` to
   the current `HEAD` commit (the commit the rebuild is made on; pass
   `--ref <sha>` to choose another), and only rewrites the file when its
   content changed. It refuses to touch a compiled file it cannot re-serialise
   byte for byte, so the diff of a rebuild shows only real changes: the changed
   files' `contents` lines and the `ref` line.
4. Check that every slot matches its compiled file (writes nothing, exits 1 on a
   difference):
   ```bash
   for s in 1.0 1.2 1.3 1.4 4.6.x-dev 4.6.x-LB-dev 5.0; do
       bin/build-recipe-manifest se7enxweb/exponential-platform-dxp $s --check
   done
   ```
5. Commit the slot change and the rebuilt JSON together, push to `master`.
   A release is tagged `v1.3.N` (the next number after
   `git tag -l --sort=version:refname | tail -1`; never re-use or move a tag) and
   gets a GitHub release. Flex itself reads `master`, not the tags.

### Example: updating a translation for v5 + Legacy Bridge

The live site is `/var/www/vhosts/alpha.se7enx.com/doc/site.v5.platform.alpha.se7enx.com`
and its `composer.json` requires `"se7enxweb/exponential-platform-dxp": "dev-5.x-LB"`.

→ Edit `se7enxweb/exponential-platform-dxp/1.4/translations/<file>.xlf`

---

## Package: `se7enxweb/layouts-ibexa`

The package replaces `netgen/layouts-ibexa` and has the same bundle class. When a project changes from
one to the other, Flex installs the recipe of the new package first and undoes the recipe of the removed
one afterwards, which takes the shared bundle out of `config/bundles.php`. Every page is then an error 500.
The slot `1.4` therefore names the bundle twice: in `bundles` for a new project, and in `add-lines`, which
Flex runs last, for a project that had the other package. `add-lines` does nothing when the line is there.
Its `content` has to stay exactly as Flex writes the line. `add-lines` needs Flex 2, which PHP 8.1 has.

---

## Package: `se7enxweb/behat`

Slot `6.0` is for behat 6.0. Its test settings are PHP files (`behat_ibexa_oss.php` and so on); 4.6 and 5.0 have
YAML files of the same names, so those versions keep their own slots. No slot has a
route for GraphiQL: lines 4.6 and 5 register that bundle for `dev` only, and line 6 does not install it.

The contributed recipe of `friends-of-behat/symfony-extension` runs first and registers that bundle for `test` only.
Flex does not add an environment to a bundle that is registered already, so `bundles` alone would leave it out of
`behat`, and no scenario starts ("references class Behat\Mink\Session but no such service exists"). All slots
therefore also name the bundle in `add-lines`, which Flex runs last. The line then stands twice in
`config/bundles.php`; the second one counts, and Flex writes them as one the next time it changes the file. The
`content` has to stay exactly as Flex writes the line.

The tests run in the environment `behat`. The kernel of line 4.6 and 5 accepts every environment. The kernel of
line 6 (`se7enxweb/synergy`, slot `8.0`) accepts only the names in `getAllowedEnvs()`, and `behat` is one of them.
A project created before that keeps its own `src/Kernel.php`: its owner adds `behat` to the list by hand. The recipe
never changes that file; it prints a reminder. `composer recipes:update` does not bring a change made within a slot:
`index.json` has no address for older versions of a recipe, so Flex says that the project has the latest version.

Slot `6.0` also brings `.env.behat`, because `.env` of a new project has an empty `APP_SECRET` and only `.env.dev`
gets a value. Flex adds a marked block with a generated `APP_SECRET` to the file. The values are for tests only. The
file is meant to be committed with the project, like `.env.dev`; values that must stay private belong in
`.env.behat.local`, which `.gitignore` leaves out. A project that already has a `.env.behat` keeps its content: Flex
adds the block at the end, so the value in the block wins, and the owner may delete the block.

A project with the recipe of slot `5.0` that moves to behat 6.0: `composer recipes:update se7enxweb/behat` removes the
GraphiQL route and adds `.env.behat`, but it neither generates the secret nor adds `behat` to the bundle line. Both
have to be added by hand, or with `composer recipes:install se7enxweb/behat --force --reset` afterwards. That command
puts back every file of the recipe, so own changes in them are lost: commit first and compare with `git diff`.

---

## Adding a new recipe slot

1. Create the directory, e.g. `se7enxweb/exponential-platform-dxp/1.5/`.
2. Add the version string to the `recipes` array in `index.json`:
   ```json
   "se7enxweb/exponential-platform-dxp": ["1.0","1.2","1.3","1.4","1.5","4.6.x-dev","5.0","5.1","6.0"]
   ```
3. Add a matching `branch-alias` entry in the **package repo's** `composer.json`
   on the relevant branch so Flex normalises to the new slot number.
4. Generate the compiled JSON (`bin/build-recipe-manifest <package> <slot>`
   creates it when it does not exist yet) and commit everything together.

---

## Live sites → recipe slot quick-reference

| Site path                                                    | composer.json version | Recipe slot |
|--------------------------------------------------------------|-----------------------|-------------|
| `site.v5.platform.alpha.se7enx.com`                         | `dev-5.x-LB`          | `1.4`       |

---

## Package: `se7enxweb/synergy`

7x Synergy replaces `symfony/symfony` and every Symfony component and bundle, so Flex never installs
those packages and never runs their recipes. Slot `8.0` carries the recipes those packages would have
brought, from symfony/recipes (including the AGENTS.md of framework-bundle 8.2): console 5.3, framework-bundle, routing, property-info, validator,
security-bundle, security-csrf, twig-bundle, translation, mailer, messenger, debug-bundle and
web-profiler-bundle 8.2, and uid 7.0. Their bundles, files, environment variables, gitignore entries
and composer scripts are merged; the recipes' own conflict, alias and docker-compose entries are left
out. Synergy 8.x versions (8.1.x-dev to 8.3.x-dev) all normalise to slot 8.0.

Slots `7.4` and `5.4` are built the same way for the 7x Synergy 7.4 line (Exponential Platform DXP 5,
skeleton `5.x`) and the 5.4 line (the DXP 4.6 lines): for every package above, the symfony/recipes slot
Flex would have picked for that package at Symfony 7.4 or 5.4. Slot `7.4` takes console 5.3,
framework-bundle, routing and security-bundle 7.4, property-info and web-profiler-bundle 7.3, validator
and uid 7.0, twig-bundle 6.4, translation 6.3, messenger 6.0, debug-bundle 5.3 and mailer 4.3 (there is
no security-csrf recipe below 8.2). Slot `5.4` takes console, routing, validator, security-bundle,
translation, debug-bundle and web-profiler-bundle 5.3, framework-bundle, twig-bundle and messenger 5.4
and mailer 4.3 (property-info, security-csrf and uid have no recipe at or below 5.4). Both carry
`config/packages/synergy.yaml` of slot `8.0`, and their `symfony-cmd` composer scripts run as
`bin/console` PHP scripts, because Synergy replaces symfony/console. Synergy 7.4.x selects `7.4`,
Synergy 5.4.x selects `5.4`.

Flex drops a recipe version when a locked package matches a `recipe-conflicts` entry of an endpoint index,
but it looks packages up by name only. On Synergy `symfony/framework-bundle` is never a locked package, so
the upstream conflicts on it never apply: a Synergy 7.4 project got webpack-encore-bundle recipe 2.3, which
is written for FrameworkBundle 8.2 (its `asset:` key fails to load on 7.4). `index.json` therefore carries,
for every upstream recipe conflict on a package Synergy replaces, the same constraint on
`se7enxweb/synergy` (Synergy versions follow the Symfony versions). Conflicts on other packages
(symfony/flex, doctrine/*, phpunit ...) stay with the upstream index. Refresh the list from the
`recipe-conflicts` of https://raw.githubusercontent.com/symfony/recipes/flex/main/index.json when upstream
adds conflicts.

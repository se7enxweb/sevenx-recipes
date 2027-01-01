# Keeping the Platform and kernel libraries in step

The Exponential 6 kernel has its own custom tag library (content.ini, templates for web, e-mail, feeds and print,
the legacy Online Editor and the admin4 editor). The Platform library is separate and owns its definitions; neither
side reads the other's configuration at runtime. Tooling keeps the two consistent.

## 1. The manifest (kernel side)

```bash
./console exp:customtag:export --labels --output=share/customtags/manifest.json
```

writes every library tag of the kernel as JSON: id, family, since, inline, typed attributes, nesting, aliases,
outputs and the translated labels. The output has no timestamp, so the same library gives the same bytes; the
kernel's tests fail when `share/customtags/manifest.json` is out of date. The bundle keeps a copy in
`tests/fixtures/kernel-manifest.json`.

## 2. Drafts (Platform side)

```bash
bin/console exponential:custom-tags:draft --manifest=manifest.json --output=var/custom-tags-drafts
```

writes, for every kernel tag the Platform library does not have yet, the library yaml (per family), a starting
Twig template and the XLIFF labels in English and the languages named by `--locales` (`--locales=de=ger-DE`: bundle
locale = kernel locale of the manifest; without it, a shipped language whose kernel locale is unambiguous). These
are drafts: review them, then move them into the library. Trusted tags (raw HTML) are never drafted; a kernel script
the bundle does not ship (`Resources/public/js`) is left out of the definition.

The templates follow the content rules of the kernel library: values escaped, addresses through
`exp_custom_tag_url()`, select values as classes only when they are one of the options, translated labels, and for
a tag with `consent` the consent facade, which loads nothing from the provider before the reader chose to.

## 3. Labels, texts, scripts, style sheets and consent providers (one command)

```bash
bin/exponential-custom-tags exponential:custom-tags:sync --kernel=../exponential
bin/exponential-custom-tags exponential:custom-tags:sync --kernel=../exponential --locales=fr=fre-FR,pt_BR=por-BR
```

reads a checkout of the kernel (no installation needed) and rewrites, in the bundle's own Resources:

- `translations/custom_tags.en.xliff` (every library key with its English text) and, for every language the bundle
  ships and those named by `--locales` (`fr=fre-FR` names the kernel locale when it is not found by the catalogue's
  language), the table `translations/custom_tags.<locale>.exptable`: the label, description, attribute and option
  texts of the library, from the kernel's `share/translations-customtags/<locale>/translation.ts` with
  `share/translations/<locale>/translation.ts` as its fallback, context `content/customtags`, finished messages
  only (the lookup of `./console exp:customtag:export --labels`). A text without a translation stays English.
- `translations/custom_tags_texts.en.xliff` and `custom_tags_texts.<locale>.exptable`: the texts the ported
  templates write (every `exp_custom_tag_text('...')` in the bundle's templates and the media scripts' labels), from
  the contexts `design/standard/content/datatype/customtag` and `content/customtags`.
- `public/js/*.js` and `public/css/{layout,media,commerce,data}.css`: the kernel library's scripts
  (`design/standard/javascript/customtags`) and family style sheets (`design/standard/stylesheets/customtags`),
  copied unchanged, so the ported templates and the kernel's behavior stay in step. A file the kernel no longer has
  is reported, never removed; `--no-assets` leaves them alone. The bundle's own `customtags.css` is never touched.
- `public/icons/custom-tags.svg`: the symbol of every icon a library tag names, from the kernel's icon set
  (`share/icons/bootstrap-icons`, Bootstrap Icons, MIT; its license text is copied next to the file). The family
  symbols in the same file are the bundle's own and stay. `--no-assets` leaves the file alone too.
- `config/consent-providers.yaml`: the kernel's consent provider table and its allowed frame hosts
  (`[CustomTagSettings] ConsentFrameHosts[]`); `--no-providers` leaves it alone.

The languages shipped are those of the kernel's catalogues that Platform's locale conversion serves
(see [the library](library.md#languages)); to add one, name it with `--locales` once: the kernel locale of every
table is kept in `config/translation-locales.yaml`, so later runs without `--locales` write the same languages.

The output has no timestamp: the same kernel gives the same bytes, so run it again whenever the kernel's catalogues
or providers change.

## 4. Parity (both sides, in CI)

```bash
bin/console exponential:custom-tags:parity --manifest=manifest.json          # Platform
./console exp:customtag:parity --against=platform-library.json               # kernel
```

The same rules on both sides: the same tag ids and aliases, the same inline flag, the same attribute names,
compatible types (text and textarea are the same), the same options and required flags; on the Platform side also
every label in every shipped language, and every script and family style sheet of a kernel tag linked by the
Platform tag and shipped in `Resources/public` (a new kernel script is reported until the sync copied it and the
library links it). Each tag is reported as PASS, FAIL or SKIP; the exit code is 1 when any tag
differs. `platform-library.json` is the output of `bin/console exponential:custom-tags:list --json`.

A tag that differs on purpose is listed in `src/Resources/config/parity-exceptions.yaml` with a reason:

```yaml
exceptions:
    raw_html: 'trusted in the kernel: raw HTML is not offered on Platform'
```

## Releases

Every Platform line release comes out before the kernel release that brings the kernel library (6.0.15). No
Platform release requires that kernel version: Platform Legacy and Nexus keep a kernel constraint that already
allows it, and the Platform library works without it.

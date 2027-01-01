# The library: tags, attributes, templates and your own tags

## A tag definition

The library lives in `src/Resources/config/library/<family>.yaml`. Your own tags go in the same format into any
file or directory named in `library_paths`.

```yaml
tags:
    callout:
        label: Callout
        description: 'A highlighted note that draws attention to a tip, a warning or other information.'
        family: layout
        since: 6.0.15
        in_default_set: true
        contains: block
        attributes:
            variant:
                type: select
                default: info
                options: [info, tip, warning, danger, success]
                label: Kind
            title:
                type: text
                max: 120
                label: Heading
```

| Key | Meaning |
| --- | --- |
| `label`, `description` | English texts; translations come from `custom_tags.<locale>.xliff`. |
| `family` | layout, text, media, data, commerce, marketing or your own. |
| `icon` | The toolbar icon: the name of a symbol in `Resources/public/icons/custom-tags.svg`. Without one, or with a name the file does not hold, the tag gets the icon of its family. |
| `since` | The library release the tag arrived in (the same number as in the kernel library). |
| `inline` | `true` for a tag inside a paragraph. |
| `in_default_set` | Offered by `tag_set: default`. |
| `aliases` | Other names stored content may use; exact and case-sensitive. |
| `attribute_aliases` | Old attribute names, mapped to the attribute (`Name: title`). |
| `contains` | `any`, `block`, `inline`, `text` (text only, no tags) or `none`: what may be inside. |
| `allowed_children` | Only these tags may be inside. |
| `interactive`, `javascript` | The tag needs a script from `Resources/public/js` (loaded once per page). |
| `consent`, `schema_type` | Consent facade kind (`video`, `embed`, `frame`, `map`, `route`, `street_view`, `weather`) and schema.org type, for third-party tags. |
| `template` | Another template than `@ibexadesign/custom_tags/<id>.html.twig`. |

`align` and `class` are reserved attribute names.

### Attribute types

| Type | Stored on Platform as | Checked |
| --- | --- | --- |
| `text`, `textarea` | string | `min`/`max` characters, `pattern` |
| `number` | number | `min`, `max`, `pattern` |
| `url` | link | allowed `schemes` (default https, http, mailto, tel; case-insensitive), no protocol-relative addresses, no control characters; `ezlocation://` and `ezcontent://` internal links |
| `color` | choice | one of `color_tokens` (or `options`) |
| `select` | choice | one of `options` |
| `boolean` | boolean | true or false |
| `node`, `image` | number | a location id |
| `date` | string | `YYYY-MM-DD` (time optional) |

Every attribute can be `required` and have a `default` and a `label`; a select or color can name the English label
of a value in `option_labels` (`info: Information`; without it the value in words). Platform's own rich text only checks that a
required value is not empty; the bundle's validator checks the rest and names the tag and the line in its message.

## Templates

Each tag renders with `themes/standard/custom_tags/<id>.html.twig`. A design overrides it at
`templates/themes/<theme>/custom_tags/<id>.html.twig`. A template receives `name` (the stored name), `params` (the
values) and `content` (the rendered inner content) and uses these helpers:

| Helper | What it gives |
| --- | --- |
| `exp_custom_tag_params(name, params)` | The values by attribute name, attribute aliases resolved, defaults filled in. |
| `exp_custom_tag_assets(id)` | The shared style sheet, the tag's family style sheet and its scripts, each once per page. |
| `exp_custom_tag_label(id)` | The tag's label in the current language. |
| `exp_custom_tag_id(id)` | A page-unique element id (for `aria-labelledby`). |
| `exp_custom_tag_video(url, start)` | The consent facade of a YouTube or Vimeo address, or null. |
| `exp_custom_tag_consent(name, params)` | The consent facade of a third-party tag (`frame`, `link`, `provider_name`), or null when the content cannot be shown. |
| `exp_custom_tag_attribute_label(name, attribute)` | An attribute's label in the current language. |
| `exp_custom_tag_choice_label(name, attribute, value)` | The label of a select or color value in the current language. |
| `exp_custom_tag_url(value)` | An address safe for `href`: http, https, mailto, tel, a site path, or a location link when the router can build it; `''` for anything else (`javascript:`, `data:`, protocol-relative). |

The templates ported from the kernel (below) read the values the way the kernel's templates read `$customtag`:

| Helper | What it gives |
| --- | --- |
| `exp_custom_tag(name, params)` | `attr` (printable values: a safe address, a class-safe color, `1` or empty for a boolean, the ISO date), `value` (typed: number, boolean, location id, `{iso, timestamp}` for a date; the default for an empty or invalid value), `id` and `label`. |
| `exp_custom_tag_text(text, params)` | A text of the kernel's tag templates in the current language (domain `custom_tags_texts`, the English text is the id). |
| `exp_custom_tag_date(timestamp, format)` | A date as the kernel writes it (`shortdate`, `date`, `shortdatetime`, `datetime`, `custom` with `%Y`-style letters). |
| `exp_custom_tag_time(month, day, year)` | A timestamp (the kernel's `makedate`); without arguments the current time. |
| `exp_custom_tag_media(kind, parameters)` | An `image`, `images`, a `file` or `files` of the repository by location id (below). |
| `exp_custom_tag_size(bytes)` | A file size as the kernel writes it: `1.00 MB`, `512 B` (binary prefixes, two decimals in the current language). |
| `exp_custom_tag_media_labels()` | The `data-exp-l-*` attributes with the translated button labels the media scripts use. |
| `exp_custom_tag_jsonld(name, tag, content)` | The schema.org JSON-LD element of a tag that declares a schema type (data, not a script). |

Rules every template follows: the root element carries `class="exp-tag exp-tag-<id>" data-exp-tag="<id>"`; values
are escaped by Twig, only `content` is written raw; no inline styles (colors, radius and spacing come from the
`--exp-tag-*` tokens of `customtags.css`, in light and dark mode); third-party content loads nothing until the reader
chooses to.

### Third-party tags (consent)

A tag with `consent` renders the consent facade: a notice, a button (shown by `exp-consent-facade.js`) and a link
to the provider's page that works without JavaScript. The page loads nothing from the provider; the frame address
is only in a `data-` attribute until the reader presses the button. `exp_custom_tag_consent()` builds the frame and
the link from the tag's values (`embed`: the provider named by the `provider` attribute, from
`Resources/config/consent-providers.yaml`) and gives null unless the frame is https and on an allowed host: the
kernel library's hosts, shipped in the same file, and your own in `consent_frame_hosts`:

```yaml
exponential_platform_custom_tags:
    consent_frame_hosts: [video.example.org]   # a self-hosted PeerTube, a frame tag's intranet page ...
```

## Tags with the kernel's look and behavior

200 tags render with the kernel's own markup, ported from its templates to Twig: the 98 tags that have a script in
the kernel (accordion, tabs, countdowns, calculators, carousels, galleries, players, data tables, copy buttons and the
rest), the item tags those use (`tab_panel`, `content_option`, `step`, `scrollytelling_step`), 70 tags whose meaning
lies in their elements (`<wbr>` and the soft hyphen of `word_break`, `<abbr>`, `<kbd>`, `<mark>`, `<q>`,
`<del>`/`<ins>`, `<ruby>`, `<details>`, `<dfn>`, `<sub>`/`<sup>` and so on) and 28 tags that show images and files
of the repository (`figure`, `file_attachment` and `file_list` with a download link, type and size, `pdf_viewer`,
`responsive_picture`, `image_mosaic`, the podcast and audio tags and the rest). The markup,
classes, ids and data and aria attributes are the kernel's, so its scripts and style sheets work unchanged; the
tests compare every one of them with the kernel's rendering.

- **Scripts** are the kernel's files (`Resources/public/js`, copied unchanged by `exponential:custom-tags:sync`,
  with their license headers), vanilla JavaScript loaded with `defer`, once per page, only by the tags that need
  them. They only enhance: every tag reads well without JavaScript, keyboard and screen reader support is the
  kernel's, and motion follows `prefers-reduced-motion`.
- **Style sheets**: `customtags.css` is the shared one (tokens with light and dark values, the generic tag styles);
  each tag also links the kernel's style sheet of its family (`layout.css`, `media.css`, `commerce.css`,
  `data.css`). They follow the design's `--exp-color-*` tokens and dark mode (`prefers-color-scheme`,
  `html[data-theme="dark"]`). Switch them off with `stylesheets: false`.
- **No inline script or style**: the templates work under a strict Content Security Policy. The only script elements
  are the linked files and JSON-LD data (`type="application/ld+json"`). Third-party content loads nothing before
  consent.
- **Media tags** (galleries, carousels, players, comparisons, downloads) read images and files by location id
  through `Media\MediaResolver`, which uses the repository's location, content and image variation services of
  whichever Platform generation runs (wired by the bundle); only locations the reader may see are shown. Without a
  repository a media tag shows its empty state. A project can give its own resolver (any object with
  `fetch(kind, parameters)`) through `CustomTagsExtension::setMediaResolver()`.
- `data_table` builds its table from the `data` attribute; a `source` address is offered as a link, not fetched.
- The texts of these templates (button labels, notices) come from the kernel's catalogues like the labels.

## The tags of this release

The library has the 1,003 tags of the Exponential kernel library (layout 252, media 251, commerce 250, data 250),
with the same ids, aliases, attributes, options and English, German labels; `bin/console exponential:custom-tags:list`
lists them, and the kernel's reference (`doc/eng-us/reference/custom-tags/<family>/<id>.md`) describes each one.

`callout`, `collapsible_section` and `video_player` have templates written for the Platform, and 200 tags the
kernel's (above). The others use the templates the draft generator writes: the shared root markup, a heading, the values as a description list with
translated labels, select and boolean values as classes (`exp-tag-<id>--<attribute>-<value>`), the inner content,
and for the 162 third-party tags the consent facade. They follow the same rules (escaped values, safe addresses,
nothing loaded before consent) but not the kernel's look and scripts for each tag: a design that wants those
overrides the template.

## Your own tags

1. Write the definition into a file in one of your `library_paths`, for example
   `config/custom_tags/my_tags.yaml`.
2. Add the template `templates/themes/standard/custom_tags/<id>.html.twig`.
3. Add the labels to `translations/custom_tags.<locale>.xliff` (or `.yaml`; keys:
   `ibexa_richtext.custom_tags.<id>.label`, `.description`, `.attributes.<attribute>.label`,
   `.attributes.<attribute>.choices.<value>.label`; `ezrichtext.custom_tags.` on 2.x, 3.x and 4.x).
4. Clear the cache. `bin/console exponential:custom-tags:list` shows the tag.

## Languages

The labels and template texts come in English and in Albanian, Arabic, Bosnian, Catalan, Chinese (simplified `zh`, traditional `zh_TW`), Croatian, Czech, Danish, Dutch, Esperanto, Finnish, French, German, Greek, Hebrew, Hindi, Hungarian, Igbo, Indonesian, Italian, Japanese, Korean, Macedonian, Norwegian, Persian, Polish, Portuguese (`pt`, Brazilian `pt_BR`), Russian, Serbian, Slovak, Spanish (`es`, Mexican `es_MX`), Swedish, Turkish, Ukrainian and Vietnamese: the languages of the kernel's catalogues that Platform's locale conversion serves (`ibexa.locale.conversion_map`). A regional variant falls back to its language (`fr_CA` to `fr`), and anything without a translation to English.

English is the keyed catalogue `custom_tags.en.xliff`. Every other language is a compact table,
`custom_tags.<locale>.exptable` (and `custom_tags_texts.<locale>.exptable`): a JSON object of English text =>
translation, which the bundle's translation loader expands to the library keys. One label text is translated once,
however many tags use it, so a language takes about 170 KB instead of 2.3 MB as keyed XLIFF; the 155 kernel
languages as keyed XLIFF would have made the package over 350 MB. Your own translations in the project's
`translations/` (XLIFF or YAML, the usual keys) take precedence over the bundle's.

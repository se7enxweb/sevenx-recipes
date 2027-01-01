# Die Bibliothek: Tags, Attribute, Templates und eigene Tags

## Eine Tag-Definition

Die Bibliothek liegt in `src/Resources/config/library/<familie>.yaml`. Eigene Tags kommen im selben Format in jede
Datei oder jedes Verzeichnis aus `library_paths`.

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

| Schlüssel | Bedeutung |
| --- | --- |
| `label`, `description` | Englische Texte; Übersetzungen kommen aus `custom_tags.<locale>.xliff`. |
| `family` | layout, text, media, data, commerce, marketing oder eine eigene. |
| `icon` | Das Symbol in der Werkzeugleiste: der Name eines Symbols in `Resources/public/icons/custom-tags.svg`. Ohne Angabe oder bei einem Namen, den die Datei nicht enthält, bekommt der Tag das Symbol seiner Familie. |
| `since` | Die Bibliotheksversion, mit der der Tag kam (dieselbe Nummer wie in der Kernel-Bibliothek). |
| `inline` | `true` für einen Tag innerhalb eines Absatzes. |
| `in_default_set` | Wird mit `tag_set: default` angeboten. |
| `aliases` | Andere Namen, unter denen Inhalte gespeichert sein können; exakt, Groß-/Kleinschreibung zählt. |
| `attribute_aliases` | Alte Attributnamen, dem Attribut zugeordnet (`Name: title`). |
| `contains` | `any`, `block`, `inline` oder `none`: was darin stehen darf. |
| `allowed_children` | Nur diese Tags dürfen darin stehen. |
| `interactive`, `javascript` | Der Tag braucht ein Skript aus `Resources/public/js` (einmal pro Seite geladen). |
| `consent`, `schema_type` | Art der Einwilligungsfassade und schema.org-Typ für Tags mit Drittinhalten. |
| `template` | Ein anderes Template als `@ibexadesign/custom_tags/<id>.html.twig`. |

`align` und `class` sind reservierte Attributnamen.

### Attributtypen

| Typ | Auf der Plattform gespeichert als | Geprüft |
| --- | --- | --- |
| `text`, `textarea` | string | `min`/`max` Zeichen, `pattern` |
| `number` | number | `min`, `max`, `pattern` |
| `url` | link | erlaubte `schemes` (Standard https, http, mailto, tel; ohne Rücksicht auf Groß-/Kleinschreibung), keine protokollrelativen Adressen, keine Steuerzeichen; interne Links `ezlocation://` und `ezcontent://` |
| `color` | choice | eines der `color_tokens` (oder `options`) |
| `select` | choice | eine der `options` |
| `boolean` | boolean | true oder false |
| `node`, `image` | number | eine Location-ID |
| `date` | string | `JJJJ-MM-TT` (Uhrzeit optional) |

Jedes Attribut kann `required` sein und einen `default` und ein `label` haben. Der Rich Text der Plattform prüft nur,
ob ein Pflichtwert nicht leer ist; der Validator des Bundles prüft den Rest und nennt Tag und Zeile in der Meldung.

## Templates

Jeder Tag wird mit `themes/standard/custom_tags/<id>.html.twig` dargestellt. Ein Design überschreibt es unter
`templates/themes/<theme>/custom_tags/<id>.html.twig`. Ein Template erhält `name` (der gespeicherte Name), `params`
(die Werte) und `content` (der dargestellte Inhalt) und nutzt diese Helfer:

| Helfer | Liefert |
| --- | --- |
| `exp_custom_tag_params(name, params)` | Die Werte nach Attributnamen, Attribut-Aliase aufgelöst, Standardwerte ergänzt. |
| `exp_custom_tag_assets(id)` | Das gemeinsame Stylesheet, das Familien-Stylesheet des Tags und seine Skripte, jedes einmal pro Seite. |
| `exp_custom_tag_label(id)` | Die Beschriftung des Tags in der aktuellen Sprache. |
| `exp_custom_tag_id(id)` | Eine auf der Seite eindeutige Element-ID (für `aria-labelledby`). |
| `exp_custom_tag_video(url, start)` | Die Einwilligungsfassade einer YouTube- oder Vimeo-Adresse, oder null. |
| `exp_custom_tag_consent(name, params)` | Die Einwilligungsfassade eines Drittanbieter-Tags (`frame`, `link`, `provider_name`), oder null, wenn der Inhalt nicht gezeigt werden kann. |
| `exp_custom_tag_attribute_label(name, attribut)` | Die Beschriftung eines Attributs in der aktuellen Sprache. |
| `exp_custom_tag_choice_label(name, attribut, wert)` | Die Beschriftung eines Auswahl- oder Farbwerts in der aktuellen Sprache. |
| `exp_custom_tag_url(wert)` | Eine für `href` sichere Adresse: http, https, mailto, tel, ein Pfad der Site oder ein Location-Link, wenn der Router ihn bauen kann; `''` für alles andere (`javascript:`, `data:`, protokollrelativ). |

Die aus dem Kernel portierten Templates (unten) lesen die Werte so, wie die Templates des Kernels `$customtag` lesen:

| Helfer | Liefert |
| --- | --- |
| `exp_custom_tag(name, params)` | `attr` (ausgabefertige Werte: sichere Adresse, klassentaugliche Farbe, `1` oder leer für einen Wahrheitswert, das ISO-Datum), `value` (typisiert: Zahl, Wahrheitswert, Location-ID, `{iso, timestamp}` für ein Datum; der Standardwert für einen leeren oder ungültigen Wert), `id` und `label`. |
| `exp_custom_tag_text(text, params)` | Ein Text der Tag-Templates des Kernels in der aktuellen Sprache (Domain `custom_tags_texts`, der englische Text ist die ID). |
| `exp_custom_tag_date(zeitstempel, format)` | Ein Datum, wie der Kernel es schreibt (`shortdate`, `date`, `shortdatetime`, `datetime`, `custom` mit Buchstaben wie `%Y`). |
| `exp_custom_tag_time(monat, tag, jahr)` | Ein Zeitstempel (`makedate` des Kernels); ohne Argumente die aktuelle Zeit. |
| `exp_custom_tag_media(art, parameter)` | Ein Bild (`image`), Bilder (`images`), eine Datei (`file`) oder Dateien (`files`) des Repositorys nach Location-ID (unten). |
| `exp_custom_tag_size(bytes)` | Eine Dateigröße wie im Kernel: `1,00 MB`, `512 B` (binäre Präfixe, zwei Nachkommastellen in der aktuellen Sprache). |
| `exp_custom_tag_media_labels()` | Die `data-exp-l-*`-Attribute mit den übersetzten Schaltflächentexten der Medienskripte. |
| `exp_custom_tag_jsonld(name, tag, content)` | Das schema.org-JSON-LD-Element eines Tags mit Schema-Typ (Daten, kein Skript). |

Regeln für jedes Template: Das Wurzelelement trägt `class="exp-tag exp-tag-<id>" data-exp-tag="<id>"`; Werte maskiert
Twig, nur `content` wird roh ausgegeben; keine Inline-Styles (Farben, Radius und Abstände kommen aus den
`--exp-tag-*`-Tokens von `customtags.css`, hell und dunkel); Drittinhalte laden nichts, bevor der Leser es möchte.

## Tags mit Aussehen und Verhalten des Kernels

200 Tags werden mit dem Markup des Kernels dargestellt, aus seinen Templates nach Twig portiert: die 98 Tags, die im
Kernel ein Skript haben (Akkordeon, Reiter, Countdowns, Rechner, Karussells, Galerien, Player, Datentabellen,
Kopier-Schaltflächen und die übrigen), die Element-Tags, die diese nutzen (`tab_panel`, `content_option`, `step`,
`scrollytelling_step`), 70 Tags, deren Bedeutung in ihren Elementen liegt (`<wbr>` und der weiche Trennstrich von
`word_break`, `<abbr>`, `<kbd>`, `<mark>`, `<q>`, `<del>`/`<ins>`, `<ruby>`, `<details>`, `<dfn>`, `<sub>`/`<sup>`
und weitere), und 28 Tags, die Bilder und Dateien des Repositorys zeigen (`figure`, `file_attachment` und `file_list`
mit Download-Link, Typ und Größe, `pdf_viewer`, `responsive_picture`, `image_mosaic`, die Podcast- und Audio-Tags und
die übrigen). Markup, Klassen, IDs sowie data- und aria-Attribute sind die des Kernels, daher laufen
seine Skripte und Stylesheets unverändert; die Tests vergleichen jeden dieser Tags mit der Darstellung des Kernels.

- **Skripte** sind die Dateien des Kernels (`Resources/public/js`, von `exponential:custom-tags:sync` unverändert mit
  ihren Lizenzköpfen kopiert), reines JavaScript, mit `defer` einmal pro Seite geladen und nur von den Tags, die sie
  brauchen. Sie ergänzen nur: Jeder Tag ist ohne JavaScript lesbar, Tastatur- und Screenreader-Unterstützung sind die
  des Kernels, Bewegung folgt `prefers-reduced-motion`.
- **Stylesheets**: `customtags.css` ist das gemeinsame (Tokens mit hellen und dunklen Werten, die allgemeinen
  Tag-Stile); jeder Tag bindet zusätzlich das Stylesheet seiner Familie aus dem Kernel ein (`layout.css`,
  `media.css`, `commerce.css`, `data.css`). Sie folgen den `--exp-color-*`-Tokens des Designs und dem dunklen Modus
  (`prefers-color-scheme`, `html[data-theme="dark"]`). Abschalten mit `stylesheets: false`.
- **Kein Inline-Skript, kein Inline-Style**: Die Templates funktionieren unter einer strikten Content Security Policy.
  Die einzigen Skript-Elemente sind die eingebundenen Dateien und JSON-LD-Daten (`type="application/ld+json"`).
  Drittinhalte laden vor der Einwilligung nichts.
- **Medien-Tags** (Galerien, Karussells, Player, Vergleiche, Downloads) lesen Bilder und Dateien nach Location-ID über
  `Media\MediaResolver`, der die Location-, Content- und Bildvarianten-Dienste des Repositorys der laufenden
  Plattformgeneration nutzt (vom Bundle verdrahtet); gezeigt werden nur Locations, die der Leser sehen darf. Ohne
  Repository zeigt ein Medien-Tag seinen leeren Zustand. Ein Projekt kann einen eigenen Resolver übergeben (jedes
  Objekt mit `fetch(art, parameter)`) über `CustomTagsExtension::setMediaResolver()`.
- `data_table` baut die Tabelle aus dem Attribut `data`; eine `source`-Adresse wird als Link angeboten, nicht abgerufen.
- Die Texte dieser Templates (Schaltflächen, Hinweise) kommen wie die Beschriftungen aus den Katalogen des Kernels.

## Die Tags dieser Version

Die Bibliothek enthält die 1.003 Tags der Kernel-Bibliothek (layout 252, media 251, commerce 250, data 250) mit
denselben IDs, Aliasen, Attributen, Optionen und Beschriftungen; `bin/console exponential:custom-tags:list` listet sie.
`callout`, `collapsible_section` und `video_player` haben eigens für die Plattform geschriebene Templates, 200 Tags die
des Kernels (oben); die übrigen nutzen die Templates des Entwurfsgenerators mit denselben Regeln (maskierte Werte,
sichere Adressen, nichts vor der Einwilligung geladen).

## Eigene Tags

1. Die Definition in eine Datei aus `library_paths` schreiben, etwa `config/custom_tags/meine_tags.yaml`.
2. Das Template `templates/themes/standard/custom_tags/<id>.html.twig` anlegen.
3. Die Beschriftungen in `translations/custom_tags.<locale>.xliff` (oder `.yaml`) eintragen (Schlüssel:
   `ibexa_richtext.custom_tags.<id>.label`, `.description`, `.attributes.<attribut>.label`,
   `.attributes.<attribut>.choices.<wert>.label`; `ezrichtext.custom_tags.` in 2.x, 3.x und 4.x).
4. Cache leeren. `bin/console exponential:custom-tags:list` zeigt den Tag.

## Sprachen

Beschriftungen und Template-Texte gibt es auf Englisch und auf Albanisch, Arabisch, Bosnisch, Chinesisch (vereinfacht `zh`, traditionell `zh_TW`), Dänisch, Deutsch, Esperanto, Finnisch, Französisch, Griechisch, Hebräisch, Hindi, Igbo, Indonesisch, Italienisch, Japanisch, Katalanisch, Koreanisch, Kroatisch, Mazedonisch, Niederländisch, Norwegisch, Persisch, Polnisch, Portugiesisch (`pt`, brasilianisch `pt_BR`), Russisch, Schwedisch, Serbisch, Slowakisch, Spanisch (`es`, mexikanisch `es_MX`), Tschechisch, Türkisch, Ukrainisch, Ungarisch und Vietnamesisch: die Sprachen der Kernel-Kataloge, die die Locale-Umsetzung der Plattform bedient (`ibexa.locale.conversion_map`). Eine regionale Variante fällt auf ihre Sprache zurück (`fr_CA` auf `fr`), alles Unübersetzte auf Englisch.

Englisch ist der Katalog mit Schlüsseln `custom_tags.en.xliff`. Jede andere Sprache ist eine kompakte Tabelle,
`custom_tags.<locale>.exptable` (und `custom_tags_texts.<locale>.exptable`): ein JSON-Objekt englischer Text =>
Übersetzung, das der Übersetzungs-Loader des Bundles zu den Schlüsseln der Bibliothek erweitert. Ein
Beschriftungstext wird einmal übersetzt, gleich wie viele Tags ihn nutzen; so braucht eine Sprache etwa 170 KB statt
2,3 MB als XLIFF mit Schlüsseln, und die 155 Sprachen des Kernels als XLIFF hätten das Paket über 350 MB groß gemacht.
Eigene Übersetzungen im `translations/` des Projekts (XLIFF oder YAML, die üblichen Schlüssel) haben Vorrang.

# Plattform- und Kernel-Bibliothek im Gleichschritt halten

Der Exponential-6-Kernel hat eine eigene Custom-Tag-Bibliothek (content.ini, Templates für Web, E-Mail, Feeds und
Druck, der klassische Online-Editor und der admin4-Editor). Die Plattform-Bibliothek ist davon getrennt und besitzt
ihre eigenen Definitionen; keine Seite liest zur Laufzeit die Konfiguration der anderen. Werkzeuge halten beide
konsistent.

## 1. Das Manifest (Kernel)

```bash
./console exp:customtag:export --labels --output=share/customtags/manifest.json
```

schreibt jeden Bibliothekstag des Kernels als JSON: ID, Familie, since, inline, typisierte Attribute,
Verschachtelung, Aliase, Ausgaben und die übersetzten Beschriftungen. Die Ausgabe hat keinen Zeitstempel, dieselbe
Bibliothek ergibt dieselben Bytes; die Tests des Kernels schlagen fehl, wenn `share/customtags/manifest.json` veraltet
ist. Das Bundle hält eine Kopie in `tests/fixtures/kernel-manifest.json`.

## 2. Entwürfe (Plattform)

```bash
bin/console exponential:custom-tags:draft --manifest=manifest.json --output=var/custom-tags-drafts
```

schreibt für jeden Kernel-Tag, den die Plattform-Bibliothek noch nicht hat, das Bibliotheks-YAML (pro Familie), ein
Start-Template in Twig und die XLIFF-Beschriftungen jeder Sprache aus dem Manifest. Das sind Entwürfe: prüfen, dann in
die Bibliothek übernehmen. Vertrauenswürdige Tags (rohes HTML) werden nie entworfen.

## 3. Beschriftungen, Texte, Skripte, Stylesheets und Einwilligungsanbieter (ein Befehl)

```bash
bin/exponential-custom-tags exponential:custom-tags:sync --kernel=../exponential
bin/exponential-custom-tags exponential:custom-tags:sync --kernel=../exponential --locales=fr=fre-FR,pt_BR=por-BR
```

liest einen Checkout des Kernels (keine Installation nötig) und schreibt in die Resources des Bundles:

- `translations/custom_tags.en.xliff` (jeder Schlüssel der Bibliothek mit seinem englischen Text) und für jede
  mitgelieferte und jede mit `--locales` genannte Sprache (`fr=fre-FR` nennt die Kernel-Locale, wenn sie nicht über
  die Sprache des Katalogs gefunden wird) die Tabelle `translations/custom_tags.<locale>.exptable`: die Texte der
  Beschriftungen, Beschreibungen, Attribute und Optionen aus `share/translations-customtags/<locale>/translation.ts`
  des Kernels mit `share/translations/<locale>/translation.ts` als Rückfall, Kontext `content/customtags`, nur fertige
  Übersetzungen (die Suche von `./console exp:customtag:export --labels`). Unübersetztes bleibt englisch.
- `translations/custom_tags_texts.en.xliff` und `custom_tags_texts.<locale>.exptable`: die Texte der portierten
  Templates (jedes `exp_custom_tag_text('...')` in den Templates des Bundles und die Beschriftungen der
  Medienskripte), aus den Kontexten `design/standard/content/datatype/customtag` und `content/customtags`.
- `public/js/*.js` und `public/css/{layout,media,commerce,data}.css`: die Skripte (`design/standard/javascript/
  customtags`) und Familien-Stylesheets (`design/standard/stylesheets/customtags`) der Kernel-Bibliothek, unverändert
  kopiert, damit portierte Templates und das Verhalten des Kernels im Gleichschritt bleiben. Eine Datei, die der Kernel
  nicht mehr hat, wird gemeldet, nie gelöscht; `--no-assets` lässt sie unberührt. Das eigene `customtags.css` des
  Bundles wird nie verändert.
- `public/icons/custom-tags.svg`: das Symbol zu jedem `icon`, das ein Tag der Bibliothek nennt, aus dem Symbolsatz des
  Kernels (`share/icons/bootstrap-icons`, Bootstrap Icons, MIT; der Lizenztext wird neben die Datei kopiert). Die
  Familiensymbole in derselben Datei gehören dem Bundle und bleiben. `--no-assets` lässt auch diese Datei unberührt.
- `config/consent-providers.yaml`: die Tabelle der Einwilligungsanbieter des Kernels und seine erlaubten Frame-Hosts
  (`[CustomTagSettings] ConsentFrameHosts[]`); `--no-providers` lässt sie unberührt.

Mitgeliefert werden die Sprachen der Kernel-Kataloge, die die Locale-Umsetzung der Plattform bedient (siehe
[Bibliothek](bibliothek.md#sprachen)); eine weitere Sprache einmal mit `--locales` nennen: die Kernel-Locale jeder
Tabelle steht in `config/translation-locales.yaml`, spätere Läufe ohne `--locales` schreiben dieselben Sprachen.
Die Ausgabe hat keinen Zeitstempel: derselbe Kernel ergibt dieselben Bytes.

## 4. Parität (beide Seiten, in der CI)

```bash
bin/console exponential:custom-tags:parity --manifest=manifest.json          # Plattform
./console exp:customtag:parity --against=platform-library.json               # Kernel
```

Auf beiden Seiten gelten dieselben Regeln: dieselben Tag-IDs und Aliase, dasselbe inline, dieselben Attributnamen,
verträgliche Typen (text und textarea gelten als gleich), dieselben Optionen und Pflichtangaben; auf der Plattform
außerdem jede Beschriftung in jeder mitgelieferten Sprache sowie jedes Skript und Familien-Stylesheet eines
Kernel-Tags, das der Plattform-Tag einbindet und das in `Resources/public` liegt (ein neues Kernel-Skript wird
gemeldet, bis der Sync es kopiert und die Bibliothek es einbindet). Jeder Tag wird als PASS, FAIL oder SKIP gemeldet; der
Exit-Code ist 1, wenn ein Tag abweicht. `platform-library.json` ist die Ausgabe von
`bin/console exponential:custom-tags:list --json`.

Ein absichtlich abweichender Tag steht mit Begründung in `src/Resources/config/parity-exceptions.yaml`:

```yaml
exceptions:
    raw_html: 'trusted in the kernel: raw HTML is not offered on Platform'
```

## Veröffentlichungen

Jede Version einer Plattformlinie erscheint vor der Kernel-Version, die die Kernel-Bibliothek bringt (6.0.15). Keine
Plattformversion verlangt diese Kernel-Version: Platform Legacy und Nexus behalten eine Kernel-Bedingung, die sie
bereits erlaubt, und die Plattform-Bibliothek funktioniert ohne sie.

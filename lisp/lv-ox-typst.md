# `lv-ox-typst.el` — Org-mode to Typst Exporter

`lv-ox-typst.el` is a custom Emacs Org-mode export backend that compiles Org documents into [Typst](https://typst.app/) markup (`.typ`) and optionally compiles them directly into PDFs via the Typst CLI.

---

## Table of Contents

1. [Installation & Setup](#installation--setup)
2. [Exporting Documents](#exporting-documents)
3. [Customization Variables (`defcustom`)](#customization-variables-defcustom)
4. [Document-Level Options (`#+TYPST_*`)](#document-level-options-typst_)
   - [`#+TYPST_OPTIONS:`](#typst_options)
   - [`#+TYPST_HEADLINE_OFFSET:`](#typst_headline_offset)
   - [`#+TYPST_TEMPLATE:`](#typst_template)
   - [`#+TYPST_PREAMBLE:`](#typst_preamble)
5. [Element Attributes (`#+ATTR_TYPST:`)](#element-attributes-attr_typst)
   - [Images & Figures](#images--figures)
   - [Tables](#tables)
6. [Supported Org Syntax & Mapping](#supported-org-syntax--mapping)
   - [Text Formatting & Structure](#text-formatting--structure)
   - [Headings, Links & Cross-References](#headings-links--cross-references)
   - [Special Blocks & Raw Typst](#special-blocks--raw-typst)
   - [Mathematics](#mathematics)
   - [Citations (`org-cite`)](#citations-org-cite)
   - [Keyboard Shortcuts (`kbd` Macro)](#keyboard-shortcuts-kbd-macro)
7. [Complete Example](#complete-example)

---

## Installation & Setup

### Prerequisites

- **Emacs** with Org-mode (`ox` and `cl-lib`).
- **Typst CLI** installed and available in your `PATH` (required for direct PDF export).

### Configuration

Place `lv-ox-typst.el` in your Emacs `load-path` and require it in your configuration:

```elisp
(add-to-list 'load-path "/path/to/directory")
(require 'lv-ox-typst)
```

---

## Exporting Documents

Once loaded, `lv-ox-typst` registers a **Typst** menu under the standard Org export dispatcher (`C-c C-e t`):

| Keybinding | Command | Description |
| :--- | :--- | :--- |
| `C-c C-e t T` | `org-typst-export-as-typst` | Export to a temporary buffer (`*Org TYPST Export*`). |
| `C-c C-e t t` | `org-typst-export-to-typst` | Export to a `.typ` file alongside the Org file. |
| `C-c C-e t p` | `org-typst-export-to-pdf` | Export to `.typ` and compile it to a `.pdf` file. |
| `C-c C-e t o` | *(Dispatcher lambda)* | Export to `.pdf` and immediately open the resulting file. |

---

## Customization Variables (`defcustom`)

You can configure global defaults via `M-x customize-group RET org-export-typst RET` or in your Emacs init file:

| Variable | Default Value | Description |
| :--- | :--- | :--- |
| `org-typst-headline-offset` | `0` | Integer offset added to Org headline levels when generating Typst `=` headings. |
| `org-typst-template-file` | `nil` | Default path to an external `.typ` template file defining a `project` function. |
| `org-typst-preamble` | `""` | Default Typst code inserted before the document contents. |
| `org-typst-kbd-format` | `"#box(...)"` | Format string (`%s` placeholder) used to render keyboard keycaps. |
| `org-typst-language-mapping` | `'(("elisp" . "lisp"))` | Alist mapping Org source block languages to Typst `raw` syntax-highlighting identifiers. |
| `org-typst-process` | `"typst c \"%s\""` | Shell command template used to compile a `.typ` file to PDF. |

---

## Document-Level Options (`#+TYPST_*`)

Control per-file Typst settings directly in the header of your `.org` file.

### `#+TYPST_OPTIONS:`

Configure package imports and `#set page(...)` rules without writing boilerplate Typst code. Multiple `#+TYPST_OPTIONS:` lines in the same file are automatically merged.

#### Package Imports (`:import`)

Imports Typst packages at the very top of the generated `.typ` file. Packages starting with `preview/` are automatically prefixed with `@`.

- **Wildcard import (`: *`):**
  ```org
  #+TYPST_OPTIONS: :import preview/note-me:0.6
  ```
  Generates:
  ```typst
  #import "@preview/note-me:0.6": *
  ```

- **Selective symbol import:**
  You can specify symbols using parentheses or a trailing colon:
  ```org
  #+TYPST_OPTIONS: :import preview/note-me:0.6(note-me, tip)
  #+TYPST_OPTIONS: :import @preview/cetz:0.3.2:canvas,draw
  ```
  Generates:
  ```typst
  #import "@preview/note-me:0.6": note-me, tip
  #import "@preview/cetz:0.3.2": canvas,draw
  ```

- **Multiple imports on one line:**
  ```org
  #+TYPST_OPTIONS: :import preview/note-me:0.6 preview/codly:1.2.0
  ```

#### Page Setup (`:paper`, `:margin`, `:columns`, `:flipped`)

Configures the generated `#set page(...)` directive (ignored when `#+TYPST_TEMPLATE:` is used, as templates manage their own page layout):

| Option Key | Example Values | Generated Typst Argument |
| :--- | :--- | :--- |
| `:paper` | `a4` *(default)*, `a5`, `us-letter` | `paper: "a5"` |
| `:margin` | `2cm`, `(x: 2cm, y: 2.5cm)`, `auto` | `margin: (x: 2cm, y: 2.5cm)` |
| `:columns` | `2` | `columns: 2` |
| `:flipped` | `true`, `false` | `flipped: true` |

**Example:**
```org
#+TYPST_OPTIONS: :paper a5 :margin (x: 1.5cm, y: 2cm) :columns 2
```
Generates:
```typst
#set page(paper: "a5", margin: (x: 1.5cm, y: 2cm), columns: 2)
```

---

### `#+TYPST_HEADLINE_OFFSET:`

Adjusts the heading depth of all exported headlines (useful when combining subtrees or matching template conventions):

```org
#+TYPST_HEADLINE_OFFSET: 1
```
With an offset of `1`, a top-level `* Heading` exports as `== Heading`.

---

### `#+TYPST_TEMPLATE:`

Points to an external `.typ` file that defines a `project` show-rule function:

```org
#+TYPST_TEMPLATE: ./templates/report.typ
```

When set, the exporter omits the default `#set document(...)` and `#set page(...)` directives and instead emits:

```typst
#import "templates/report.typ": project
#show: project.with(title: "Document Title", author: "Author Name")
```

---

### `#+TYPST_PREAMBLE:`

Inserts arbitrary raw Typst rules (such as `#set text(...)` or custom `#show` rules) before the document body. Multiple `#+TYPST_PREAMBLE:` lines are concatenated:

```org
#+TYPST_PREAMBLE: #set text(font: "Libertinus Serif", size: 11pt)
#+TYPST_PREAMBLE: #set par(justify: true)
```

---

## Element Attributes (`#+ATTR_TYPST:`)

Attach Typst-specific parameters to images and tables using `#+ATTR_TYPST:`.

### Images & Figures

Supported on inline image links (`[[file:image.png]]`):

| Attribute | Example Values | Description |
| :--- | :--- | :--- |
| `:width` | `80%`, `10cm`, `auto` | Sets `width` on `image(...)`. |
| `:height` | `5cm`, `auto` | Sets `height` on `image(...)`. |
| `:fit` | `contain`, `cover`, `stretch` | Sets `fit` mode on `image(...)`. |
| `:alt` | `"Diagram description"` | Alternative text (falls back to link description). |
| `:placement` | `auto`, `top`, `bottom`, `none` | Wraps the image in `#figure(..., placement: ...)` for floating placement. |

**Example:**
```org
#+CAPTION: System architecture overview
#+NAME: fig:arch
#+ATTR_TYPST: :width 85% :placement top
[[file:diagrams/architecture.svg]]
```

---

### Tables

Supported on standard Org tables and `table.el` tables:

| Attribute | Example Values | Description |
| :--- | :--- | :--- |
| `:columns` | `(1fr, 2fr, auto)` or `1fr 2fr auto` | Column sizing specification for `#table(...)`. Defaults to `(auto, auto, ...)`. |
| `:align` | `(left, center, right)` or `left center right` | Column alignment specification. |
| `:stroke` | `none`, `0.5pt + gray` | Border stroke styling for the table. |
| `:placement` | `auto`, `top`, `bottom` | Floating placement when wrapped in `#figure(...)`. |

> **Note on Table Headers:** Any row immediately followed by an Org horizontal rule (`|---+---|`) is automatically exported inside Typst's `table.header(...)` so headers repeat across page breaks.

**Example:**
```org
#+CAPTION: Quarterly results
#+NAME: tbl:results
#+ATTR_TYPST: :columns (2fr, 1fr, 1fr) :align left right right :stroke 0.5pt
| Region | Q1 | Q2 |
|--------+----+----|
| North  | 42 | 58 |
| South  | 37 | 61 |
```

---

## Supported Org Syntax & Mapping

### Text Formatting & Structure

| Org Syntax | Typst Output |
| :--- | :--- |
| `*bold*` | `*bold*` |
| `/italic/` | `_italic_` |
| `_underline_` | `#underline[underline]` |
| `+strikethrough+` | `#strike[strikethrough]` |
| `~code~` / `=verbatim=` | `` `code` `` |
| `H_{2}O` / `x^{2}` | `H#sub[2]O` / `x#super[2]` |
| `\\` (line break) | `#linebreak()` |
| `-----` (horizontal rule) | `#line(length: 100%)` |
| `#+BEGIN_QUOTE` | `#quote[...]` |
| `#+BEGIN_CENTER` | `#align(center)[...]` |
| `#+BEGIN_SRC lang` | ```` ```lang ... ``` ```` |
| `[fn:1]` / `[fn::inline]` | `#footnote[...]` |

### Headings, Links & Cross-References

- **Headings & Labels:** Headlines automatically receive Typst labels (`<label>`) derived from their `:CUSTOM_ID:` property, `#+NAME:`, or internal Org reference ID.
- **Internal Links:**
  - `[[#custom-id]]` or `[[*Heading]]` without description $\rightarrow$ `@custom-id` (Typst native cross-reference).
  - `[[#custom-id][see section]]` with description $\rightarrow$ `#link(<custom-id>)[see section]`.
- **External Links:**
  - `[[https://typst.app]]` $\rightarrow$ `#link("https://typst.app")`.
  - `[[https://typst.app][Typst]]` $\rightarrow$ `#link("https://typst.app")[Typst]`.

### Special Blocks & Raw Typst

- **Special Blocks:** Any `#+BEGIN_NAME ... #+END_NAME` block is converted into a Typst function call `#name[...]`. This pairs directly with imported packages:
  ```org
  #+TYPST_OPTIONS: :import preview/note-me:0.6

  #+BEGIN_NOTE
  This renders using the `note` function from `note-me`!
  #+END_NOTE
  ```
- **Raw Typst Pass-Through:**
  - Block: `#+BEGIN_EXPORT typst ... #+END_EXPORT`
  - Inline snippet: `@@typst:#v(1em)@@`

### Mathematics

When `:with-latex` is enabled (the Org default), inline math (`$...$`, `\(...\)`) and display math (`$$...$$`, `\[...\]`, `\begin{equation}...\end{equation}`) are automatically translated to Typst `$ ... $` syntax, including:
- Greek letters (`\alpha`, `\Omega`, etc.)
- Fractions (`\frac{a}{b}` $\rightarrow$ `frac(a, b)`) and roots (`\sqrt[n]{x}` $\rightarrow$ `root(n, x)`)
- Relations and operators (`\leq`, `\neq`, `\rightarrow`, `\sum`, `\int`, `\infty`, etc.)
- Text inside math (`\text{...}` $\rightarrow$ `"..."`)

### Citations (`org-cite`)

`lv-ox-typst` registers an `org-cite` export processor, org-cite-register-processor. So, even citations should work as expected.

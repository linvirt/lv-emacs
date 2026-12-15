;;; lv-ox-typst.el --- Typst Backend for Org Export Engine -*- lexical-binding: t; -*-

;;; Commentary:
;; My implementation of ox-typst
;; Code is based on https://github.com/jmpunkt/ox-typst

;;; Code:
(require 'ox)
(require 'cl-lib)
(require 'oc nil t)

(defgroup org-export-typst nil
  "Options for exporting Org files to Typst."
  :group 'org-export)

(defcustom org-typst-headline-offset 0
  "Offset added to Org headline levels for Typst `=' headings."
  :type 'integer)

(defcustom org-typst-template-file nil
  "Optional path to a Typst template file used during export."
  :type '(choice (const :tag "None" nil) file))

(defcustom org-typst-preamble ""
  "Optional Typst code inserted before document contents."
  :type 'string)

(defcustom org-typst-kbd-format
  "#box(inset: (x: 4pt, y: 1.5pt), outset: (y: 1pt), radius: 2pt, stroke: 0.5pt + luma(150), fill: luma(245), text(size: 0.85em)[%s])"
  "Format string used to render keyboard keys in Typst.
The `%s' placeholder is replaced with the key label."
  :type 'string)

(defcustom org-typst-language-mapping '(("elisp" . "lisp"))
  "Map Org source block language tags to Typst `raw' language names."
  :type '(alist :key-type (string :tag "Org language")
                :value-type (string :tag "Typst language")))

(defcustom org-typst-process "typst c %s %s"
  "Format string for the command to compile a Typst file into a PDF.
The first `%s' is replaced with the quoted input `.typ' path and
the second `%s' with the quoted output `.pdf' path."
  :type 'string)

(org-export-define-backend 'typst
  ;; 1. TRANS-ALIST (vertaaltabel van Org-elementen naar functies)
  '((bold . org-typst-bold)
    (center-block . org-typst-center-block)
    (code . org-typst-verbatim)
    (example-block . org-typst-src-block)
    (export-block . org-typst-export-block)
    (export-snippet . org-typst-export-snippet)
    (footnote-definition . org-typst-footnote-definition)
    (footnote-reference . org-typst-footnote-reference)
    (headline . org-typst-headline)
    (horizontal-rule . org-typst-horizontal-rule)
    (italic . org-typst-italic)
    (item . org-typst-item)
    (latex-environment . org-typst-latex-environment)
    (latex-fragment . org-typst-latex-fragment)
    (line-break . org-typst-line-break)
    (link . org-typst-link)
    (paragraph . org-typst-paragraph)
    (plain-list . org-typst-plain-list)
    (plain-text . org-typst-plain-text)
    (quote-block . org-typst-quote-block)
    (section . org-typst-section)
    (special-block . org-typst-special-block)
    (src-block . org-typst-src-block)
    (strike-through . org-typst-strike-through)
    (subscript . org-typst-subscript)
    (superscript . org-typst-superscript)
    (table . org-typst-table)
    (table-cell . org-typst-table-cell)
    (table-row . org-typst-table-row)
    (template . org-typst-template)
    (underline . org-typst-underline)
    (verbatim . org-typst-verbatim))

  ;; 2. OPT-ALIST
;; 2. OPT-ALIST
  :options-alist
  '((:typst-headline-offset
     "TYPST_HEADLINE_OFFSET" nil org-typst-headline-offset)
    (:typst-template
     "TYPST_TEMPLATE" nil org-typst-template-file)
    (:typst-preamble
     "TYPST_PREAMBLE" nil org-typst-preamble newline)
    (:typst-options
     "TYPST_OPTIONS" nil nil newline))

  ;; 3. MENU-ENTRY
  :menu-entry
  '(?t "Export to Typst"
       ((?T "To temporary buffer"
            (lambda (a s v b)
              (org-typst-export-as-typst a s v)))
        (?t "To file"
            (lambda (a s v b)
              (org-typst-export-to-typst a s v)))
        (?p "To PDF file"
            (lambda (a s v b)
              (org-typst-export-to-pdf a s v)))
        (?o "To PDF file and open"
            (lambda (a s v b)
              (org-open-file
               (org-typst-export-to-pdf a s v))))))

  ;; 4. FILTERS-ALIST
  :filters-alist
  '((:filter-parse-tree
     org-typst-resolve-kbd-snippets)))

(defun org-typst--escape (text)
  "Escape special Typst characters in plain TEXT."
  (replace-regexp-in-string
   "[#*_`$@<>\\]" "\\\\\\&" text))

(defun org-typst--escape-string (text)
  "Escape quotes and backslashes for a Typst string literal."
  (replace-regexp-in-string "[\"\\\\]" "\\\\\\&" (or text "")))

(defun org-typst--sanitize-label (raw)
  "Convert RAW identifier string into a valid Typst label identifier."
  (let* ((str (format "%s" (or raw "")))
         (cleaned (replace-regexp-in-string "[^[:alnum:]_:-]" "-" (downcase str)))
         (collapsed (replace-regexp-in-string "-+" "-" cleaned))
         (trimmed (replace-regexp-in-string "^-+\\|-+$" "" collapsed)))
    (if (string-empty-p trimmed) "ref" trimmed)))

(defun org-typst--element-label (element info)
  "INFO: Return a Typst label string `<...>` for ELEMENT, or nil if none."
  (let ((custom-id (org-element-property :CUSTOM_ID element))
        (name (org-element-property :NAME element)))
    (cond
     ((org-string-nw-p custom-id)
      (format "<%s>" (org-typst--sanitize-label custom-id)))
     ((org-string-nw-p name)
      (format "<%s>" (org-typst--sanitize-label name)))
     ((eq (org-element-type element) 'headline)
      (format "<%s>" (org-typst--sanitize-label
                      (org-export-get-reference element info))))
     (t nil))))

(defun org-typst--target-label-name (element info)
  "INFO: Return the bare Typst label name (without `<` and `>`) for ELEMENT."
  (let ((custom-id (org-element-property :CUSTOM_ID element))
        (name (org-element-property :NAME element)))
    (cond
     ((org-string-nw-p custom-id)
      (org-typst--sanitize-label custom-id))
     ((org-string-nw-p name)
      (org-typst--sanitize-label name))
     (t
      (org-typst--sanitize-label
       (org-export-get-reference element info))))))

(defun org-typst--attr-plist (link parent)
  "Read `#+ATTR_TYPST:` attributes from PARENT or LINK as a plist."
  (let ((from-parent (org-export-read-attribute :attr_typst parent))
        (from-link (org-export-read-attribute :attr_typst link)))
    (cl-loop for (k v) on from-link by #'cddr
             do (setq from-parent (plist-put from-parent k v)))
    from-parent))

(defun org-typst--format-typst-value (val)
  "Format VAL (string or symbol) as a Typst literal."
  (let ((s (string-trim (format "%s" (or val "")))))
    (cond
     ((string-empty-p s) nil)
     ((or (and (string-prefix-p "(" s) (string-suffix-p ")" s))
          (string-match-p "\\`[a-zA-Z0-9_.]+(" s))
      s)
     ((string-match-p "\\`[0-9]+\\(\\.[0-9]+\\)?\\(pt\\|mm\\|cm\\|in\\|em\\|rem\\|%\\|fr\\)\\'" s)
      s)
     ((member s '("true" "false" "auto" "none" "top" "bottom" "center" "left" "right"
                  "start" "end" "stretch" "contain" "cover"))
      s)
     ((string-match-p "\\`[0-9]+\\(\\.[0-9]+\\)?\\'" s)
      s)
     (t
      (format "\"%s\"" (org-typst--escape s))))))

(defun org-typst--format-typst-list-or-value (val ncols)
  "NCOLS: Format VAL for Typst multi-item parameters like `columns' or `align'."
  (let* ((s (string-trim (format "%s" (or val "")))))
    (cond
     ((string-empty-p s) nil)
     ((and (string-prefix-p "(" s) (string-suffix-p ")" s))
      s)
     ((string-match-p "\\`[a-zA-Z0-9_.]+(" s)
      s)
     ((string-match-p "[ \t]+" s)
      (let* ((parts (split-string s "[ \t]+" t))
             (formatted (delq nil (mapcar #'org-typst--format-typst-value parts))))
        (when formatted
          (format "(%s)" (mapconcat #'identity formatted ", ")))))
     ((and (> ncols 1) (string-match-p "\\`[0-9]+\\'" s))
      (format "(%s)" (mapconcat #'identity (make-list (string-to-number s) "auto") ", ")))
     (t
      (org-typst--format-typst-value s)))))

(defun org-typst--format-datetime (date-str)
  "Convert DATE-STR into a Typst `datetime(...)' expression, or nil if unsupported.
Recognizes `auto', `none', raw `datetime(...)', and ISO `YYYY-MM-DD' prefixes
(such as Org timestamps `<2026-12-14 Mon>' or `[2026-12-14]')."
  (let ((s (string-trim (or date-str ""))))
    (cond
     ((string-empty-p s) nil)
     ((member s '("auto" "none")) s)
     ((string-prefix-p "datetime(" s) s)
     ((string-match "\\([0-9]\\{4\\}\\)-\\([0-9]\\{2\\}\\)-\\([0-9]\\{2\\}\\)" s)
      (format "datetime(year: %d, month: %d, day: %d)"
              (string-to-number (match-string 1 s))
              (string-to-number (match-string 2 s))
              (string-to-number (match-string 3 s))))
     (t nil))))

(defun org-typst--map-language (lang)
  "Map Org source block language LANG via `org-typst-language-mapping'."
  (if (and lang (not (string-empty-p lang)))
      (or (cdr (assoc-string lang org-typst-language-mapping t))
          lang)
    ""))

(defun org-typst--image-args (img-path desc attrs)
  "Build argument string for Typst `image(...)` from IMG-PATH, DESC, and ATTRS."
  (let* ((width (or (plist-get attrs :width)
                    (plist-get attrs :org-typst-width)))
         (height (plist-get attrs :height))
         (fit (plist-get attrs :fit))
         (alt (or (plist-get attrs :alt)
                  (and (org-string-nw-p desc) desc)))
         (args (list (format "\"%s\"" img-path))))
    (when width
      (let ((w-val (org-typst--format-typst-value width)))
        (when w-val
          (push (format "width: %s" w-val) args))))
    (when height
      (let ((h-val (org-typst--format-typst-value height)))
        (when h-val
          (push (format "height: %s" h-val) args))))
    (when fit
      (let ((f-val (org-typst--format-typst-value fit)))
        (when f-val
          (push (format "fit: %s" f-val) args))))
    (when alt
      (let ((a-val (org-typst--format-typst-value alt)))
        (when a-val
          (push (format "alt: %s" a-val) args))))
    (mapconcat #'identity (nreverse args) ", ")))

(defun org-typst-plain-text (text _info)
  "Transcode plain TEXT into Typst."
  (org-typst--escape text))

(defun org-typst-bold (_bold contents _info)
  "CONTENTS: Transcode BOLD to Typst `*...*`."
  (format "*%s*" contents))

(defun org-typst-italic (_italic contents _info)
  "CONTENTS: Transcode ITALIC to Typst `_..._`."
  (format "_%s_" contents))

(defun org-typst-underline (_underline contents _info)
  "Transcode UNDERLINE to Typst `#underline[...]`."
  (format "#underline[%s]" (or contents "")))

(defun org-typst-strike-through (_strike-through contents _info)
  "Transcode STRIKE-THROUGH to Typst `#strike[...]`."
  (format "#strike[%s]" (or contents "")))

(defun org-typst-subscript (_subscript contents _info)
  "Transcode SUBSCRIPT to Typst `#sub[...]`."
  (format "#sub[%s]" (or contents "")))

(defun org-typst-superscript (_superscript contents _info)
  "Transcode SUPERSCRIPT to Typst `#super[...]`."
  (format "#super[%s]" (or contents "")))

(defun org-typst-line-break (_line-break _contents _info)
  "Transcode LINE-BREAK to Typst `#linebreak()`."
  "#linebreak()\n")

(defun org-typst-horizontal-rule (_horizontal-rule _contents _info)
  "Transcode HORIZONTAL-RULE to Typst `#line(length: 100%)`."
  "#line(length: 100%)\n\n")

(defun org-typst-center-block (center-block contents info)
  "Transcode CENTER-BLOCK to Typst `#align(center)[...]`."
  (let ((label (org-typst--element-label center-block info)))
    (format "#align(center)[\n%s\n]%s\n\n"
            (org-trim (or contents ""))
            (if label (concat " " label) ""))))

(defun org-typst-verbatim (verbatim _contents _info)
  "Transcode VERBATIM or CODE to Typst raw inline text."
  (format "`%s`" (org-element-property :value verbatim)))

(defun org-typst-headline (headline contents info)
  "CONTENTS: Transcode HEADLINE into Typst `=' headings with an optional label."
  (let* ((rel-level (or (org-export-get-relative-level headline info) 1))
         (raw-offset (plist-get info :typst-headline-offset))
         (offset (cond
                  ((integerp raw-offset) raw-offset)
                  ((stringp raw-offset) (string-to-number raw-offset))
                  (t 0)))
         (level (max 1 (+ rel-level offset)))
         (prefix (make-string level ?=))
         (title (org-export-data (org-element-property :title headline) info))
         (label (org-typst--element-label headline info)))
    (concat prefix " " title
            (when label (concat " " label))
            "\n\n"
            (or contents ""))))

(defun org-typst-section (_section contents _info)
  "CONTENTS: Transcode SECTION."
  (or contents ""))

(defun org-typst-paragraph (_paragraph contents _info)
  "CONTENTS: Transcode PARAGRAPH."
  (concat (org-trim (or contents "")) "\n\n"))

(defun org-typst-plain-list (_plain-list contents _info)
  "CONTENTS: Transcode PLAIN-LIST."
  (concat (or contents "") "\n"))

(defun org-typst-item (item contents _info)
  "CONTENTS: Transcode list ITEM for unordered and ordered lists."
  (let* ((parent (org-element-parent item))
         (ordered (eq (org-element-type parent) 'plain-list))
         (is-num (and ordered (eq (org-element-property :type parent) 'ordered)))
         (marker (if is-num "+ " "- "))
         (body (org-trim (or contents "")))
         (indented (replace-regexp-in-string "\n" "\n  " body)))
    (concat marker indented "\n")))

(defun org-typst-quote-block (_quote-block contents _info)
  "CONTENTS: Transcode QUOTE-BLOCK to Typst `#quote[...]`."
  (format "#quote[\n%s\n]\n\n" (org-trim (or contents ""))))

(defun org-typst-special-block (special-block contents info)
  "Transcode SPECIAL-BLOCK (`#+BEGIN_TYPE ... #+END_TYPE`) to Typst `#type[...]`."
  (let* ((raw-type (downcase (or (org-element-property :type special-block) "block")))
         (fn-name (let ((s (replace-regexp-in-string "[^[:alnum:]_]" "_" raw-type)))
                    (if (string-empty-p s) "block" s)))
         (label (org-typst--element-label special-block info))
         (body (org-trim (or contents ""))))
    (format "#%s[\n%s\n]%s\n\n"
            fn-name
            body
            (if label (concat " " label) ""))))

(defun org-typst-src-block (src-block _contents info)
  "INFO: Transcode SRC-BLOCK or EXAMPLE-BLOCK to a Typst raw block."
  (let* ((raw-lang (org-element-property :language src-block))
         (lang (org-typst--map-language raw-lang))
         (code (org-export-format-code-default src-block info)))
    (format "```%s\n%s```\n\n" lang code)))

(defun org-typst-export-block (export-block _contents _info)
  "EXPORT-BLOCK: Pass through `#+BEGIN_EXPORT typst` blocks verbatim."
  (when (string= (upcase (or (org-element-property :type export-block) "")) "TYPST")
    (concat (org-element-property :value export-block) "\n")))

(defconst org-typst--math-symbol-alist
  '(;; Greek lowercase
    ("alpha" . "alpha")
    ("beta" . "beta")
    ("gamma" . "gamma")
    ("delta" . "delta")
    ("epsilon" . "epsilon")
    ("varepsilon" . "epsilon")
    ("zeta" . "zeta")
    ("eta" . "eta")
    ("theta" . "theta")
    ("vartheta" . "theta")
    ("iota" . "iota")
    ("kappa" . "kappa")
    ("lambda" . "lambda")
    ("mu" . "mu")
    ("nu" . "nu")
    ("xi" . "xi")
    ("pi" . "pi")
    ("varpi" . "pi")
    ("rho" . "rho")
    ("varrho" . "rho")
    ("sigma" . "sigma")
    ("varsigma" . "sigma")
    ("tau" . "tau")
    ("upsilon" . "upsilon")
    ("phi" . "phi")
    ("varphi" . "phi")
    ("chi" . "chi")
    ("psi" . "psi")
    ("omega" . "omega")
    ;; Greek uppercase
    ("Gamma" . "Gamma")
    ("Delta" . "Delta")
    ("Theta" . "Theta")
    ("Lambda" . "Lambda")
    ("Xi" . "Xi")
    ("Pi" . "Pi")
    ("Sigma" . "Sigma")
    ("Upsilon" . "Upsilon")
    ("Phi" . "Phi")
    ("Psi" . "Psi")
    ("Omega" . "Omega")
    ;; Operators & relations
    ("cdot" . "dot")
    ("times" . "times")
    ("div" . "div")
    ("pm" . "plus.minus")
    ("mp" . "minus.plus")
    ("leq" . "<=")
    ("le" . "<=")
    ("geq" . ">=")
    ("ge" . ">=")
    ("neq" . "!=")
    ("ne" . "!=")
    ("approx" . "approx")
    ("equiv" . "equiv")
    ("sim" . "tilde.op")
    ("propto" . "prop")
    ("in" . "in")
    ("notin" . "in.not")
    ("subset" . "subset")
    ("supset" . "supset")
    ("cup" . "union")
    ("cap" . "sect")
    ("to" . "->")
    ("rightarrow" . "->")
    ("leftarrow" . "<-")
    ("Rightarrow" . "=>")
    ("Leftarrow" . "<=")
    ("leftrightarrow" . "<->")
    ("Leftrightarrow" . "<=>")
    ("infty" . "infinity")
    ("partial" . "partial")
    ("nabla" . "nabla")
    ("sum" . "sum")
    ("prod" . "product")
    ("int" . "integral")
    ;; Functions
    ("sin" . "sin")
    ("cos" . "cos")
    ("tan" . "tan")
    ("sec" . "sec")
    ("csc" . "csc")
    ("cot" . "cot")
    ("arcsin" . "arcsin")
    ("arccos" . "arccos")
    ("arctan" . "arctan")
    ("sinh" . "sinh")
    ("cosh" . "cosh")
    ("tanh" . "tanh")
    ("log" . "log")
    ("ln" . "ln")
    ("exp" . "exp")
    ("lim" . "lim")
    ("max" . "max")
    ("min" . "min"))
  "Alist mapping LaTeX math command names (without leading backslash) to Typst math.")

(defun org-typst--translate-math (expr)
  "Translate common LaTeX math constructs in EXPR to Typst math syntax."
  (let ((s (org-trim expr)))
    ;; Remove common LaTeX spacing/sizing commands
    (setq s (replace-regexp-in-string "\\\\[,:;!]" " " s))
    (setq s (replace-regexp-in-string "\\\\\\(left\\|right\\|big\\|Big\\|bigg\\|Bigg\\)\\b" "" s))
    ;; \text{...} or \mathrm{...} -> "..."
    (while (string-match "\\\\\\(text\\|mathrm\\|operatorname\\){\\([^{}]+\\)}" s)
      (setq s (replace-match (format "\"%s\"" (match-string 2 s)) t t s)))
    ;; \frac{num}{den} -> frac(num, den)
    (while (string-match "\\\\frac{\\([^{}]+\\)}{\\([^{}]+\\)}" s)
      (setq s (replace-match (format "frac(%s, %s)"
                                     (match-string 1 s)
                                     (match-string 2 s))
                             t t s)))
    ;; \sqrt[n]{x} -> root(n, x)
    (while (string-match "\\\\sqrt\\[\\([^]]+\\)\\]{\\([^{}]+\\)}" s)
      (setq s (replace-match (format "root(%s, %s)"
                                     (match-string 1 s)
                                     (match-string 2 s))
                             t t s)))
    ;; \sqrt{x} -> sqrt(x)
    (while (string-match "\\\\sqrt{\\([^{}]+\\)}" s)
      (setq s (replace-match (format "sqrt(%s)" (match-string 1 s)) t t s)))
    ;; Translate known \command names via `org-typst--math-symbol-alist'
    (setq s (replace-regexp-in-string
             "\\\\\\([a-zA-Z]+\\)"
             (lambda (m)
               (let* ((cmd (match-string 1 m))
                      (mapped (cdr (assoc cmd org-typst--math-symbol-alist))))
                 (or mapped cmd)))
             s))
    ;; Convert LaTeX grouping braces `{...}` into Typst grouping `(...)`
    (setq s (replace-regexp-in-string "{" "(" s))
    (setq s (replace-regexp-in-string "}" ")" s))
    ;; Normalize multiple spaces while preserving newlines
    (setq s (replace-regexp-in-string "[ \t]+" " " s))
    (org-trim s)))

(defun org-typst--strip-math-delimiters (expr)
  "Strip common Org/LaTeX math delimiters around EXPR."
  (let ((s (org-trim expr)))
    (cond
     ((and (string-prefix-p "\\(" s) (string-suffix-p "\\)" s))
      (org-trim (substring s 2 -2)))
     ((and (string-prefix-p "\\[" s) (string-suffix-p "\\]" s))
      (org-trim (substring s 2 -2)))
     ((and (string-prefix-p "$$" s) (string-suffix-p "$$" s) (> (length s) 4))
      (org-trim (substring s 2 -2)))
     ((and (string-prefix-p "$" s) (string-suffix-p "$" s) (> (length s) 2))
      (org-trim (substring s 1 -1)))
     (t s))))

(defun org-typst-latex-fragment (latex-fragment _contents info)
  "INFO: Transcode inline math LATEX-FRAGMENT to Typst `$ ... $`."
  (when (plist-get info :with-latex)
    (let* ((stripped (org-typst--strip-math-delimiters
                      (org-element-property :value latex-fragment)))
           (body (org-typst--translate-math stripped)))
      (format "$ %s $" body))))

(defun org-typst-latex-environment (latex-environment _contents info)
  "INFO: Transcode display math LATEX-ENVIRONMENT to Typst block `$ ... $`."
  (when (plist-get info :with-latex)
    (let* ((raw (org-remove-indentation
                 (org-element-property :value latex-environment)))
           (stripped (org-typst--strip-math-delimiters raw))
           (cleaned (replace-regexp-in-string
                     "\\`[ \t]*\\\\begin{[^}]+}[ \t]*\n?\\|\n?[ \t]*\\\\end{[^}]+}[ \t]*\\'"
                     ""
                     stripped))
           (body (org-typst--translate-math cleaned)))
      (format "$ %s $\n\n" body))))

(defun org-typst-footnote-reference (footnote-reference _contents info)
  "Transcode FOOTNOTE-REFERENCE (including inline footnotes) to Typst `#footnote[...]`."
  (let* ((inline-def (org-element-property :inline-definition footnote-reference))
         (def (or inline-def
                  (org-export-get-footnote-definition footnote-reference info)))
         (rendered (cond
                    (inline-def (org-export-data inline-def info))
                    (def (org-export-data def info)))))
    (when (org-string-nw-p rendered)
      (let ((cleaned (replace-regexp-in-string "\n+\\'" "" (org-trim rendered))))
        (format "#footnote[%s]" cleaned)))))

(defun org-typst-footnote-definition (_footnote-definition _contents _info)
  "Ignore standalone FOOTNOTE-DEFINITION nodes; rendered inline."
  nil)

(defun org-typst--image-path (link)
  "Resolve filesystem or relative path for inline image LINK."
  (let ((type (org-element-property :type link))
        (raw-path (org-element-property :path link)))
    (cond
     ((string= type "file")
      (if (file-name-absolute-p raw-path)
          (expand-file-name raw-path)
        raw-path))
     (t (concat type ":" raw-path)))))

(defun org-typst--internal-link (link desc info)
  "DESC: Transcode internal Org LINK (`custom-id`, `id`, `fuzzy`) to Typst."
  (let* ((type (org-element-property :type link))
         (dest (if (string= type "fuzzy")
                   (org-export-resolve-fuzzy-link link info)
                 (org-export-resolve-id-link link info))))
    (pcase (org-element-type dest)
      (`plain-text
       (if (org-string-nw-p desc)
           (format "#link(\"%s\")[%s]" dest desc)
         (format "#link(\"%s\")" dest)))
      ((guard dest)
       (let ((label-name (org-typst--target-label-name dest info)))
         (if (org-string-nw-p desc)
             (format "#link(<%s>)[%s]" label-name desc)
           (format "@%s" label-name))))
      (_
       (if (org-string-nw-p desc)
           desc
         (org-element-property :raw-link link))))))

(defun org-typst-link (link desc info)
  "DESC: Transcode LINK (including inline images and internal links) to Typst."
  (let ((type (org-element-property :type link)))
    (cond
     ((member type '("custom-id" "id" "fuzzy"))
      (org-typst--internal-link link desc info))
     ((org-export-inline-image-p link '(("png" . "png")
                                        ("jpg" . "jpg")
                                        ("jpeg" . "jpeg")
                                        ("gif" . "gif")
                                        ("svg" . "svg")))
      (let* ((img-path (org-typst--image-path link))
             (parent (org-export-get-parent-element link))
             (attrs (org-typst--attr-plist link parent))
             (img-call (format "image(%s)" (org-typst--image-args img-path desc attrs)))
             (caption (org-export-data (org-export-get-caption parent) info))
             (label (or (org-typst--element-label parent info)
                        (org-typst--element-label link info)))
             (placement (plist-get attrs :placement))
             (placement-arg (when placement
                              (let ((p-val (org-typst--format-typst-value placement)))
                                (when p-val (format ", placement: %s," p-val))))))
        (if (org-string-nw-p caption)
            (format "#figure(\n  %s,%s\n  caption: [%s],\n)%s\n\n"
                    img-call
                    (or placement-arg "")
                    caption
                    (if label (concat " " label) ""))
          (if placement-arg
              (format "#figure(\n  %s,%s\n)%s\n\n"
                      img-call
                      placement-arg
                      (if label (concat " " label) ""))
            (format "%s%s\n\n"
                    img-call
                    (if label (concat " " label) ""))))))
     (t
      (let* ((raw-path (org-element-property :path link))
             (url (if (string= type "file") raw-path (concat type ":" raw-path))))
        (if (org-string-nw-p desc)
            (format "#link(\"%s\")[%s]" url desc)
          (format "#link(\"%s\")" url)))))))

(defun org-typst--table-el-p (table)
  "Return non-nil if TABLE is a `table.el' table."
  (eq (org-element-property :type table) 'table.el))

(defun org-typst--parse-table-el-rows (raw)
  "Convert RAW `table.el' ASCII grid string into a list of rows.
Each element in the returned list is either `hline' or a list of cell strings."
  (let* ((lines (split-string (or raw "") "\n" t))
         (result '())
         (current-row nil))
    (dolist (line lines)
      (let ((trimmed (string-trim line)))
        (cond
         ((string-match-p "\\`\\+[+=:-]+\\+\\'" trimmed)
          (when current-row
            (push (mapcar #'string-trim current-row) result)
            (setq current-row nil))
          (push 'hline result))
         ((string-match-p "\\`|.*|\\'" trimmed)
          (let* ((inner (substring trimmed 1 -1))
                 (cells (split-string inner "|")))
            (if (null current-row)
                (setq current-row (mapcar #'string-trim cells))
              (setq current-row
                    (cl-mapcar (lambda (prev next)
                                 (let ((n (string-trim next)))
                                   (cond
                                    ((string-empty-p prev) n)
                                    ((string-empty-p n) prev)
                                    (t (concat prev "\n" n)))))
                               current-row
                               cells))))))))
    (when current-row
      (push (mapcar #'string-trim current-row) result))
    (nreverse result)))

(defun org-typst--transcode-table-el (table info)
  "Transcode `table.el' TABLE into Typst `#table(...)' using INFO."
  (let* ((raw (or (org-element-property :value table) ""))
         (parsed (org-typst--parse-table-el-rows raw))
         (data-rows (cl-remove 'hline parsed))
         (ncols (apply #'max 1 (mapcar #'length data-rows)))
         (has-header (and (>= (length parsed) 3)
                          (eq (nth 0 parsed) 'hline)
                          (listp (nth 1 parsed))
                          (eq (nth 2 parsed) 'hline)))
         (header-row (when has-header (nth 1 parsed)))
         (body-rows (if has-header
                        (cl-remove 'hline (nthcdr 3 parsed))
                      data-rows))
         (render-cell (lambda (text)
                        (format "[%s]"
                                (org-trim
                                 (org-export-string-as text 'typst t info)))))
         (header-str (when header-row
                       (format "  table.header(%s),\n"
                               (mapconcat render-cell header-row ", "))))
         (body-str (mapconcat
                    (lambda (row)
                      (let ((padded (append row (make-list (max 0 (- ncols (length row))) ""))))
                        (format "  %s,\n" (mapconcat render-cell padded ", "))))
                    body-rows
                    ""))
         (contents (concat (or header-str "") body-str)))
    (if (null data-rows)
        (let ((label (org-typst--element-label table info)))
          (format "```\n%s\n```%s\n\n"
                  (string-trim-right raw)
                  (if label (concat " " label) "")))
      (org-typst--wrap-table-output table ncols contents info))))

(defun org-typst--table-ncols (table)
  "Return the number of columns in Org TABLE."
  (let ((max-cols 1))
    (org-element-map table 'table-row
                     (lambda (row)
                       (when (eq (org-element-property :type row) 'standard)
                         (let ((cols (length (org-element-contents row))))
                           (when (> cols max-cols)
                             (setq max-cols cols))))))
    max-cols))

(defun org-typst-table-cell (_table-cell contents _info)
  "CONTENTS: Transcode TABLE-CELL to a Typst content block `[...]`."
  (format "[%s]" (org-trim (or contents ""))))

(defun org-typst--table-row-header-p (table-row)
  "Return non-nil if TABLE-ROW is an Org table header row.

A standard row immediately followed by an Org horizontal table
rule is considered a header row."
  (let* ((parent (org-element-parent table-row))
         (rows (org-element-contents parent))
         (pos (cl-position table-row rows :test #'eq))
         (next-row (and pos (nth (1+ pos) rows))))
    (and next-row
         (eq (org-element-type next-row) 'table-row)
         (eq (org-element-property :type next-row) 'rule))))

(defun org-typst-table-row (table-row contents info)
  "Transcode TABLE-ROW to Typst, skipping horizontal rules.

When TABLE-ROW is immediately followed by a horizontal rule,
render it using Typst's `table.header'.  CONTENTS contains the
already-transcoded cells and INFO is the Org export environment."
  (unless (eq (org-element-property :type table-row) 'rule)
    (if (org-typst--table-row-header-p table-row)
        (format "  table.header(%s),\n"
                (mapconcat
                 (lambda (cell)
                   (org-typst-table-cell
                    cell
                    (org-export-data
                     (org-element-contents cell)
                     info)
                    info))
                 (org-element-contents table-row)
                 ", "))
      (format "  %s,\n"
              (org-trim (or contents ""))))))

(defun org-typst--wrap-table-output (table ncols contents info)
  "Wrap transcoded TABLE body CONTENTS with NCOLS into `#table(...)' / `#figure(...)'."
  (let* ((attrs (org-export-read-attribute :attr_typst table))
         (cols-attr (plist-get attrs :columns))
         (align-attr (plist-get attrs :align))
         (stroke-attr (plist-get attrs :stroke))
         (placement-attr (plist-get attrs :placement))
         (cols-spec (or (and cols-attr
                             (org-typst--format-typst-list-or-value
                              cols-attr ncols))
                        (format "(%s)"
                                (mapconcat
                                 #'identity
                                 (make-list ncols "auto")
                                 ", "))))
         (align-arg
          (when align-attr
            (let ((a-val
                   (org-typst--format-typst-list-or-value
                    align-attr ncols)))
              (when a-val
                (format "\n  align: %s," a-val)))))
         (stroke-arg
          (when stroke-attr
            (let ((s-val
                   (org-typst--format-typst-value stroke-attr)))
              (when s-val
                (format "\n  stroke: %s," s-val)))))
         (placement-arg
          (when placement-attr
            (let ((p-val
                   (org-typst--format-typst-value placement-attr)))
              (when p-val
                (format "\n  placement: %s," p-val)))))
         (caption
          (org-export-data
           (org-export-get-caption table)
           info))
         (label (org-typst--element-label table info))
         (body (org-trim (or contents "")))
         (tbl-code
          (format "#table(\n  columns: %s,%s%s\n%s\n)"
                  cols-spec
                  (or align-arg "")
                  (or stroke-arg "")
                  body)))
    (if (org-string-nw-p caption)
        (format "#figure(\n  %s,%s\n  caption: [%s],\n)%s\n\n"
                (replace-regexp-in-string "\n" "\n  " tbl-code)
                (or placement-arg "")
                caption
                (if label (concat " " label) ""))
      (if placement-arg
          (format "#figure(\n  %s,%s\n)%s\n\n"
                  (replace-regexp-in-string "\n" "\n  " tbl-code)
                  placement-arg
                  (if label (concat " " label) ""))
        (concat tbl-code
                (if label (concat " " label) "")
                "\n\n")))))

(defun org-typst-table (table contents info)
  "CONTENTS: Transcode TABLE element to Typst `#table(...)`, honoring `#+ATTR_TYPST:`."
  (if (org-typst--table-el-p table)
      (org-typst--transcode-table-el table info)
    (org-typst--wrap-table-output
     table
     (org-typst--table-ncols table)
     contents
     info)))

(defun org-typst--template-import-path (template-file info)
  "INFO: Compute a relative or clean path to TEMPLATE-FILE from the output target."
  (let* ((input-file (plist-get info :input-file))
         (base-dir (if input-file
                       (file-name-directory (expand-file-name input-file))
                     default-directory))
         (abs-template (if (file-name-absolute-p template-file)
                           (expand-file-name template-file)
                         (expand-file-name template-file base-dir))))
    (file-relative-name abs-template base-dir)))

(defun org-typst--split-top-level-tokens (text)
  "Split TEXT on whitespace outside parentheses and double quotes."
  (let ((len (length text))
        (i 0)
        (depth 0)
        (in-quote nil)
        (escaped nil)
        (buf "")
        (tokens nil))
    (while (< i len)
      (let ((ch (aref text i)))
        (cond
         (escaped
          (setq buf (concat buf (char-to-string ch))
                escaped nil))
         ((and in-quote (eq ch ?\\))
          (setq buf (concat buf (char-to-string ch))
                escaped t))
         ((eq ch ?\")
          (setq in-quote (not in-quote)
                buf (concat buf (char-to-string ch))))
         (in-quote
          (setq buf (concat buf (char-to-string ch))))
         ((eq ch ?\()
          (setq depth (1+ depth)
                buf (concat buf (char-to-string ch))))
         ((eq ch ?\))
          (setq depth (max 0 (1- depth))
                buf (concat buf (char-to-string ch))))
         ((and (= depth 0) (memq ch '(?\s ?\t ?\n ?\r)))
          (unless (string-empty-p buf)
            (push buf tokens)
            (setq buf "")))
         (t
          (setq buf (concat buf (char-to-string ch))))))
      (setq i (1+ i)))
    (unless (string-empty-p buf)
      (push buf tokens))
    (nreverse tokens)))

(defun org-typst--parse-options-plist (raw-options)
  "Parse RAW-OPTIONS into a plist of option lists.
Repeated options such as :import are accumulated."
  (let* ((text (cond
                ((listp raw-options)
                 (mapconcat #'identity raw-options " "))
                ((stringp raw-options) raw-options)
                (t "")))
         (tokens (org-typst--split-top-level-tokens text))
         (plist nil)
         (current-key nil)
         (current-vals nil))
    (cl-labels
        ((flush-option ()
           (when current-key
             (setq plist
                   (plist-put
                    plist
                    current-key
                    (append
                     (plist-get plist current-key)
                     (nreverse current-vals)))))))
      (dolist (tok tokens)
        (if (string-prefix-p ":" tok)
            (progn
              (flush-option)
              (setq current-key (intern (downcase tok))
                    current-vals nil))
          (when current-key
            (push tok current-vals))))
      (flush-option))
    plist))

(defun org-typst--normalize-package-spec (spec)
  "Normalize package SPEC like `preview/note-me:0.6' to `@preview/note-me:0.6'."
  (let ((s (string-trim (or spec ""))))
    (cond
     ((string-prefix-p "@" s) s)
     ((string-prefix-p "preview/" s) (concat "@" s))
     (t s))))

(defun org-typst--format-import-spec (raw-spec)
  "Format RAW-SPEC into a Typst `#import' line.
Supports `preview/note-me:0.6.0', `@preview/note-me:0.6.0',
`preview/note-me:0.6.0(note-me, tip)', and `preview/note-me:0.6.0:note-me,tip'."
  (let ((s (string-trim (or raw-spec ""))))
    (unless (string-empty-p s)
      (let (pkg-part syms-part)
        (cond
         ((string-match "\\`\\([^(]+\\)(\\([^)]*\\))\\'" s)
          (setq pkg-part (match-string 1 s)
                syms-part (match-string 2 s)))
         ((string-match "\\`\\([^:]+:[^:]+\\):\\(.+\\)\\'" s)
          (setq pkg-part (match-string 1 s)
                syms-part (match-string 2 s)))
         (t
          (setq pkg-part s
                syms-part "*")))
        (let* ((pkg (org-typst--normalize-package-spec pkg-part))
               (syms (let ((trimmed (string-trim (or syms-part ""))))
                       (if (string-empty-p trimmed) "*" trimmed))))
          (format "#import \"%s\": %s"
                  (org-typst--escape-string pkg)
                  syms))))))
(defun org-typst--format-options-header (raw-options)
  "Convert RAW-OPTIONS plist into Typst `#import' and `#set page(...)' lines."
  (let* ((plist (org-typst--parse-options-plist raw-options))
         (imports (plist-get plist :import))
         (paper (car (last (plist-get plist :paper))))
         (margin (car (last (plist-get plist :margin))))
         (columns (car (last (plist-get plist :columns))))
         (flipped (car (last (plist-get plist :flipped))))
         (import-lines
          (when imports
            (mapconcat #'org-typst--format-import-spec imports "\n")))
         (page-args
          (delq nil
                (list
                 (let ((p (or paper "a4")))
                   (when (org-string-nw-p p)
                     (format "paper: %s" (org-typst--format-typst-value p))))
                 (when margin
                   (let ((m (org-typst--format-typst-value margin)))
                     (when m (format "margin: %s" m))))
                 (when columns
                   (let ((c (org-typst--format-typst-value columns)))
                     (when c (format "columns: %s" c))))
                 (when flipped
                   (let ((f (org-typst--format-typst-value flipped)))
                     (when f (format "flipped: %s" f)))))))
         (page-line
          (when page-args
            (format "#set page(%s)" (mapconcat #'identity page-args ", ")))))
    (list :imports import-lines :page page-line)))

(defun org-typst-template (contents info)
  "INFO: Wrap document CONTENTS with Typst metadata, preamble, or template."
  (let* ((title (and (plist-get info :with-title)
                     (org-export-data (plist-get info :title) info)))
         (author (and (plist-get info :with-author)
                      (org-export-data (plist-get info :author) info)))
         (raw-date (and (plist-get info :with-date)
                        (org-export-data (org-export-get-date info) info)))
         (typst-date (org-typst--format-datetime raw-date))
         (toc (plist-get info :with-toc))
         (template-file (plist-get info :typst-template))
         (preamble (plist-get info :typst-preamble))
         (opt-header (org-typst--format-options-header
                      (plist-get info :typst-options)))
         (options-imports (plist-get opt-header :imports))
         (page-setup (plist-get opt-header :page))
         (doc-args (delq nil
                         (list
                          (when (org-string-nw-p title)
                            (format "title: \"%s\"" (org-typst--escape title)))
                          (when (org-string-nw-p author)
                            (format "author: \"%s\"" (org-typst--escape author)))
                          (when typst-date
                            (format "date: %s" typst-date)))))
         (meta (concat
                (when doc-args
                  (format "#set document(%s)\n" (mapconcat #'identity doc-args ", ")))
                (when (org-string-nw-p page-setup)
                  (concat page-setup "\n"))))
         (outline (cond
                   ((integerp toc) (format "#outline(depth: %d)\n\n" toc))
                   (toc "#outline()\n\n")
                   (t ""))))
    (if (org-string-nw-p template-file)
        (let* ((rel-path (org-typst--template-import-path template-file info))
               (title-arg (if (org-string-nw-p title)
                              (format "title: \"%s\"" (org-typst--escape title))
                            "title: none"))
               (author-arg (if (org-string-nw-p author)
                               (format "author: \"%s\"" (org-typst--escape author))
                             "author: none")))
          (concat
           (when (org-string-nw-p options-imports)
             (concat options-imports "\n"))
           (format "#import \"%s\": project\n" rel-path)
           (when (org-string-nw-p preamble)
             (concat (org-trim preamble) "\n\n"))
           (format "#show: project.with(%s, %s)\n\n" title-arg author-arg)
           outline
           contents))
      (concat
       (when (org-string-nw-p options-imports)
         (concat options-imports "\n"))
       meta
       (when (org-string-nw-p preamble)
         (concat "\n" (org-trim preamble) "\n"))
       "\n"
       outline
       contents))))

(defun org-typst--format-kbd (label)
  "Format LABEL as a Typst keycap using `org-typst-kbd-format'."
  (let* ((clean (string-trim (replace-regexp-in-string "&#8595;" "↓"
                             (replace-regexp-in-string "&#8593;" "↑"
                               (replace-regexp-in-string "&#8592;" "←"
                                 (replace-regexp-in-string "&#8594;" "→"
                                   (or label "")))))))
         (escaped (org-typst--escape clean)))
    (format org-typst-kbd-format escaped)))

(defun org-typst--decode-entities (str)
  "Decode basic HTML/XML entities used in kbd macros."
  (let ((s (or str "")))
    (setq s (replace-regexp-in-string "&#8595;" "↓" s))
    (setq s (replace-regexp-in-string "&#8593;" "↑" s))
    (setq s (replace-regexp-in-string "&#8592;" "←" s))
    (setq s (replace-regexp-in-string "&*&#8594;" "→" s))
    (string-trim s)))

(defun org-typst--snippet-to-kbd (snippet)
  "If SNIPPET looks like a kbd macro snippet, return its key label, else nil."
  (let ((backend (downcase (or (org-element-property :back-end snippet) "")))
        (val (string-trim (or (org-element-property :value snippet) ""))))
    (cond
     ((and (string= backend "html")
           (string-match "<kbd>\\(.*?\\)</kbd>" val))
      (org-typst--decode-entities (match-string 1 val)))
     ((string= backend "latex")
      (cond
       ((string-match "\\\\keystroke{\\(.*?\\)}" val)
        (org-typst--decode-entities (match-string 1 val)))
       ((string-match "\\\\Tab\\b" val) "TAB")
       ((string-match "\\\\Alt\\b" val) "Alt")
       ((string-match "\\\\Enter\\b" val) "Enter")
       ((string-match "\\\\Esc\\b" val) "Esc")
       ((string-match "\\\\Ctrl\\b" val) "Ctrl")
       ((string-match "\\\\DArrow\\b" val) "↓")
       ((string-match "\\\\UArrow\\b" val) "↑")
       ((string-match "\\\\LArrow\\b" val) "←")
       ((string-match "\\\\RArrow\\b" val) "→")
       (t nil)))
     ((and (string= backend "odt")
           (string-match "text:style-name=[\"']kbd[\"'][^>]*>\\(.*?\\)</text:span>" val))
      (org-typst--decode-entities (match-string 1 val)))
     (t nil))))

(defun org-typst-export-snippet (export-snippet _contents _info)
  "Transcode EXPORT-SNIPPET to Typst, recognizing kbd snippets across backends."
  (let ((backend (downcase (or (org-element-property :back-end export-snippet) "")))
        (val (or (org-element-property :value export-snippet) ""))
        (kbd-label (org-typst--snippet-to-kbd export-snippet)))
    (cond
     (kbd-label
      (org-typst--format-kbd kbd-label))
     ((string= backend "typst")
      val)
     (t ""))))

(defun org-typst-resolve-kbd-snippets (tree _backend _info)
  "Replace kbd export-snippets in TREE with plain-text Typst kbd calls."
  (org-element-map tree 'export-snippet
    (lambda (snippet)
      (when-let* ((label (org-typst--snippet-to-kbd snippet)))
        (let ((typst-code (org-typst--format-kbd label)))
          (org-element-put-property snippet :back-end "typst")
          (org-element-put-property snippet :value typst-code)))))
  tree)

;; Citation support (`org-cite')
(defun org-typst--cite-form (style)
  "Map Org citation STYLE string to Typst `cite(form: ...)' value."
  (pcase style
    ("text" "prose")
    ("author" "author")
    ("noauthor" "year")
    ("nocite" "none")
    (_ "normal")))

(defun org-typst-export-bibliography (_keys files style properties _backend _com)
  "Export bibliography FILES to Typst `#bibliography(...)`."
  (let* ((title (plist-get properties :title))
         (quoted-files (mapcar (lambda (f)
                                 (format "\"%s\"" (org-typst--escape f)))
                               files))
         (args (delq nil
                     (list
                      (when (org-string-nw-p style)
                        (format "style: \"%s\"" (org-typst--escape style)))
                      (when (org-string-nw-p title)
                        (format "title: [%s]" (org-typst--escape title)))))))
    (format "#bibliography(%s, %s)"
            (mapconcat #'identity quoted-files ", ")
            (if args (concat (mapconcat #'identity args ", ") ", ") ""))))

(defun org-typst-export-citation (citation style _ _info)
  "Export CITATION with STYLE to Typst `#cite(...)` calls."
  (mapconcat
   (lambda (ref)
     (let* ((key (org-element-property :key ref))
            (suffix (org-element-property :suffix ref))
            (sup-text (when suffix
                        (org-trim (org-export-data suffix _info))))
            (form (when (car style)
                    (org-typst--cite-form (car style)))))
       (format "#cite(<%s>%s%s)"
               (org-typst--sanitize-label key)
               (if (org-string-nw-p sup-text)
                   (format ", supplement: [%s]" sup-text)
                 "")
               (if form
                   (format ", form: \"%s\"" form)
                 ""))))
   (org-cite-get-references citation)
   " "))

(when (fboundp 'org-cite-register-processor)
  (org-cite-register-processor 'typst
    :export-bibliography #'org-typst-export-bibliography
    :export-citation #'org-typst-export-citation))

;;;###autoload
(defun org-typst-export-as-typst (&optional async subtreep visible-only)
  "ASYNC: Export current buffer to a Typst buffer."
  (interactive)
  (org-export-to-buffer 'typst "*Org TYPST Export*"
                        async subtreep visible-only nil nil #'fundamental-mode))

;;;###autoload
(defun org-typst-export-to-typst (&optional async subtreep visible-only)
  "ASYNC: Export current buffer to a `.typ` file."
  (interactive)
  (let ((outfile (org-export-output-file-name ".typ" subtreep)))
    (org-export-to-file 'typst outfile async subtreep visible-only)))

;;;###autoload
(defun org-typst-compile (typst-file)
  "Compile TYPST-FILE to a PDF using `org-typst-process' and return the PDF path."
  (let* ((abs-file (expand-file-name typst-file))
         (pdf-file (concat (file-name-sans-extension abs-file) ".pdf"))
         (cmd (format org-typst-process
                      (shell-quote-argument abs-file)
                      (shell-quote-argument pdf-file))))
    (org-compile-file abs-file (list cmd) "pdf")
    pdf-file))

;;;###autoload

;;;###autoload
(defun org-typst-export-to-pdf (&optional async subtreep visible-only)
  "ASYNC: Export current buffer to `.typ` and compile it to PDF."
  (interactive)
  (let ((outfile (org-export-output-file-name ".typ" subtreep)))
    (org-export-to-file 'typst outfile async subtreep visible-only
                        nil nil #'org-typst-compile)))

(provide 'lv-ox-typst)
;;; lv-ox-typst.el ends here

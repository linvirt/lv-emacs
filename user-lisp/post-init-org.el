;;; post-init-org.el --- Authoring documents -*- lexical-binding: t; -*-
;;;
;;; LV-Emacs --- Org Mode, LaTeX Export & Custom Shell Prompts
;;;
;;; Commentary:
;; Configuration for Org mode authoring, LuaLaTeX/Minted export, custom
;; export macros, org-modern styling, and automatic shell prompt injection.

;;; Code:

;; --- Compile-time dependencies
(eval-when-compile
  (require 'org)
  (require 'ox)
  (require 'ox-latex))

;; --- Runtime dependencies

(require 'org-element)
(require 'org-element-ast)

;; --- Core Org & LaTeX Export Configuration ---
(use-package org
  :defer t
  :init
  (with-eval-after-load 'ox-latex
    ;; Register custom LaTeX document classes for books and articles
    (add-to-list 'org-latex-classes
                 '("koma-book"
                   "\\documentclass{scrbook}"
                   ("\\chapter{%s}" . "\\chapter{%s}")
                   ("\\section{%s}" . "\\section*{%s}")
                   ("\\subsection{%s}" . "\\subsection*{%s}")
                   ("\\paragraph{%s}" . "\\paragraph*{%s}")))
    (add-to-list 'org-latex-classes
                 '("scrbook"
                   "\\documentclass{scrbook}"
                   ("\\part{%s}" . "\\part{%s}")
                   ("\\chapter{%s}" . "\\chapter{%s}")
                   ("\\section{%s}" . "\\section*{%s}")
                   ("\\subsection{%s}" . "\\subsection*{%s}")
                   ("\\paragraph{%s}" . "\\paragraph*{%s}")))
    (add-to-list 'org-latex-classes
                 '("memoir"
                   "\\documentclass{memoir}"
                   ("\\chapter{%s}" . "\\chapter*{%s}")
                   ("\\section{%s}" . "\\section*{%s}")
                   ("\\subsection{%s}" . "\\subsection*{%s}")
                   ("\\subsubsection{%s}" . "\\subsubsection*{%s}")))
    (add-to-list 'org-latex-classes
                 '("elegantbook"
                   "\\documentclass{elegantbook}"
                   ("\\chapter{%s}" . "\\chapter{%s}")
                   ("\\section{%s}" . "\\section*{%s}")
                   ("\\subsection{%s}" . "\\subsection*{%s}")
                   ("\\paragraph{%s}" . "\\paragraph*{%s}"))))

  (with-eval-after-load 'ox-beamer
    ;; Register Beamer presentation class and disable automatic hyperref if desired
    (add-to-list 'org-latex-classes
                 '("beamer"
                   "\\documentclass[presentation]{beamer}"
                   ("\\section{%s}" . "\\section*{%s}")
                   ("\\subsection{%s}" . "\\subsection*{%s}")
                   ("\\subsubsection{%s}" . "\\subsubsection*{%s}")))
    (customize-set-value 'org-latex-with-hyperref nil))
  :config
  ;; LaTeX compiler and minted syntax highlighting setup
  (setq org-latex-src-block-backend 'minted
        org-latex-compiler "lualatex"
        org-latex-pdf-process '("lualatex --shell-escape %f"
                                "lualatex --shell-escape %f"
                                "lualatex --shell-escape %f"))

  ;; Source blocks, fontification, and editing ergonomics
  (setq org-src-fontify-natively t
        org-src-tab-acts-natively t
        org-src-preserve-indentation t
        org-src-content-indentation 0
        org-src-window-setup 'current-window
        org-fontify-done-headline t
        org-fontify-quote-and-verse-blocks t
        org-fontify-whole-heading-line t
        org-hide-leading-stars t
        org-hide-emphasis-markers t
        org-pretty-entities t
        org-return-follows-link t
        org-auto-align-tags nil
        org-tags-column 0
        org-special-ctrl-a/e t
        org-insert-heading-respect-content t
        org-highlight-latex-and-related '(native)
        org-use-sub-superscripts "{}"
        org-confirm-babel-evaluate t)

    ;; --- Org Babel & Source Block Editing ---

    ;; Enable execution for Bash and LilyPond.
    ;; YAML is intentionally editing-only.
    (org-babel-do-load-languages
     'org-babel-load-languages
     '((shell . t)
       (lilypond . t)))

    ;; Use Tree-sitter major modes when editing source blocks.
    (dolist (entry '(("bash"    . bash-ts)
                     ("sh"      . bash-ts)
                     ("shell"   . bash-ts)
                     ("yaml"    . yaml-ts)
                     ("lilypond" . lv-lilypond-ts)))
      (setf (alist-get (car entry)
                       org-src-lang-modes
                       nil nil #'equal)
            (cdr entry)))

  ;; Global export macros for keyboard keys across HTML, LaTeX, and ODT
  (setq org-export-global-macros
        '(("kbd"    . "@@html:<kbd>$1</kbd>@@ @@latex:\\keystroke{$1}@@ @@odt:<text:span text:style-name=\"kbd\">$1</text:span>@@")
          ("kbdt"   . "@@html:<kbd>TAB</kbd>@@ @@latex:\\Tab@@ @@odt:<text:span text:style-name=\"kbd\">TAB</text:span>@@")
          ("kbda"   . "@@html:<kbd>Alt</kbd>@@ @@latex:\\Alt@@ @@odt:<text:span text:style-name=\"kbd\">ALT</text:span>@@")
          ("kbde"   . "@@html:<kbd>Enter</kbd>@@ @@latex:\\Enter@@ @@odt:<text:span text:style-name=\"kbd\">ENTER</text:span>@@")
          ("kbdc"   . "@@html:<kbd>Esc</kbd>@@ @@latex:\\Esc@@ @@odt:<text:span text:style-name=\"kbd\">ESC</text:span>@@")
          ("kbdr"   . "@@html:<kbd>Ctrl</kbd>@@ @@latex:\\Ctrl@@ @@odt:<text:span text:style-name=\"kbd\">CTRL</text:span>@@")
          ("kbdad"  . "@@html:<kbd>&#8595;</kbd>@@ @@latex:\\DArrow@@ @@odt:<text:span text:style-name=\"kbd\">↓</text:span>@@")
          ("kbdau"  . "@@html:<kbd>&#8593;</kbd>@@ @@latex:\\UArrow@@ @@odt:<text:span text:style-name=\"kbd\">↑</text:span>@@")
          ("kbdal"  . "@@html:<kbd>&#8592;</kbd>@@ @@latex:\\LArrow@@ @@odt:<text:span text:style-name=\"kbd\">←</text:span>@@")
          ("kbdar"  . "@@html:<kbd>&#8594;</kbd>@@ @@latex:\\RArrow@@ @@odt:<text:span text:style-name=\"kbd\">→</text:span>@@")))
  :hook
  (org-mode . auto-fill-mode)
  (org-mode . (lambda () (display-line-numbers-mode 0))))

;; --- Additional Export & Visual Packages ---
(use-package ox-pandoc
  :ensure t
  :defer t)

(use-package org-tempo
  :ensure nil
  :after org)

(use-package org-modern
  :ensure t
  :defer t
  :hook ((org-mode . org-modern-mode)
         (org-agenda-finalize . org-modern-agenda))
  :config
  (setq org-modern-hide-stars t
        org-modern-table t
        org-modern-keyword t
        org-modern-todo t
        org-modern-tag t
        org-modern-priority t
        org-auto-align-tags nil
        org-tags-column 0
        org-fold-catch-invisible-edits 'show-and-error
        org-special-ctrl-a/e t
        org-insert-heading-respect-content t))

(use-package htmlize
  :ensure t
  :defer t)

;; --- Automatic Shell Prompt Injection on Export ---
(defcustom my/org-export-sh-prompt "$ "
  "Default prompt string prepended to shell commands during export."
  :type 'string
  :group 'org-export)

(defcustom my/org-export-sh-prompt-default t
  "Whether to prepend shell prompts by default unless `:prompt no' is set."
  :type 'boolean
  :group 'org-export)

(defun my/org-export--sh-prompt-enabled-p (src-block)
  "Return non-nil if SRC-BLOCK should receive a shell prompt on export."
  (let* ((params (org-element-property :parameters src-block))
         (val (when (and params
                         (string-match ":prompt[ \t]+\\([^ \t\n]+\\)" params))
                (downcase (match-string 1 params)))))
    (cond
     ((member val '("no" "nil" "false" "0" "off")) nil)
     ((member val '("yes" "t" "true" "1" "on")) t)
     (t my/org-export-sh-prompt-default))))

(defun my/org-export--add-prompt-to-lines (text prompt)
  "Prepend PROMPT to command lines in TEXT, respecting line continuations."
  (let* ((lines (split-string text "\n" nil))
         (prev-continued nil)
         (result '()))
    (dolist (line lines)
      (let* ((trimmed (string-trim-right line))
             (blank-p (string-blank-p line))
             (cont-next (and (not blank-p)
                             (string-suffix-p "\\" trimmed))))
        (push (cond
               (blank-p line)
               (prev-continued line)
               (t (concat prompt line)))
              result)
        (setq prev-continued cont-next)))
    (string-join (nreverse result) "\n")))

(defun my/org-export--src-block-body-range (src-block)
  "Return cons cell `(BEG . END)' covering the body lines of SRC-BLOCK."
  (save-excursion
    (goto-char (org-element-property :begin src-block))
    (forward-line 1)
    (let ((beg (point))
          (end-block (org-element-property :end src-block)))
      (goto-char (min (point-max) end-block))
      (while (and (> (point) beg)
                  (not (looking-at-p "^[ \t]*#\\+end_src\\b")))
        (forward-line -1))
      (cons beg (point)))))

(defun my/org-export-sh-prompt-before-parsing (backend)
  "Inject shell prompts into shell/sh/bash source blocks for BACKEND."
  (when (memq backend '(html latex ascii))
    (let* ((tree (org-element-parse-buffer))
           (edits '()))
      (org-element-map tree 'src-block
        (lambda (src)
          (let ((lang (org-element-property :language src))
                (val (org-element-property :value src)))
            (when (and (member lang '("shell" "sh" "bash"))
                       val
                       (my/org-export--sh-prompt-enabled-p src))
              (pcase-let* ((`(,beg . ,end) (my/org-export--src-block-body-range src))
                           (updated (my/org-export--add-prompt-to-lines
                                     val my/org-export-sh-prompt)))
                (push (list beg end updated) edits))))))
      (dolist (edit (sort edits (lambda (a b) (> (car a) (car b)))))
        (pcase-let ((`(,beg ,end ,updated) edit))
          (save-excursion
            (goto-char beg)
            (delete-region beg end)
            (insert updated)))))))

(with-eval-after-load 'ox
  (add-hook 'org-export-before-parsing-functions
            #'my/org-export-sh-prompt-before-parsing))

(use-package lv-ox-typst
  :load-path "lisp"
  :after org)

(provide 'post-init-org)
;;; post-init-org.el ends here

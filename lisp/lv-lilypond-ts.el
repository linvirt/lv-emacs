;;; lv-lilypond-ts.el --- Tree-sitter LilyPond mode -*- lexical-binding: t; -*-

;;; Commentary:
;; Tree-sitter based major mode for LilyPond.
;; Part of lv-emacs.

;;; Code:

(require 'treesit)
(require 'lv-lilypond-compile)

;;; Grammar and customization

(defconst lv-lilypond-ts-grammar-source
  '(lilypond
    "https://github.com/nwhetsell/tree-sitter-lilypond"
    "main"
    "lilypond/src")
  "Tree-sitter grammar source for LilyPond.")

(add-to-list 'treesit-language-source-alist
             lv-lilypond-ts-grammar-source)

(defgroup lv-lilypond nil
  "LilyPond editing support."
  :group 'languages
  :prefix "lv-lilypond-")

(defcustom lv-lilypond-ts-indent-offset 2
  "Number of spaces used for LilyPond indentation."
  :type 'integer
  :safe #'integerp
  :group 'lv-lilypond)

;;; Syntax and font-lock

(defvar lv-lilypond-ts-mode-syntax-table
  (let ((table (make-syntax-table)))
    ;; LilyPond line comments starting with %.
    (modify-syntax-entry ?% "<" table)
    (modify-syntax-entry ?\n ">" table)

    ;; Double-quoted strings.
    (modify-syntax-entry ?\" "\"" table)

    ;; Braces for music and block groupings.
    (modify-syntax-entry ?{ "(}" table)
    (modify-syntax-entry ?} "){" table)

    table)
  "Syntax table for `lv-lilypond-ts-mode'.")

(defconst lv-lilypond-ts--note-regexp
  (rx string-start
      (or "c" "d" "e" "f" "g" "a" "b"
          "cis" "dis" "eis" "fis" "gis" "ais" "bis"
          "ces" "des" "es" "fes" "ges" "as" "bes")
      string-end)
  "Regexp matching Dutch LilyPond note names.")

(defun lv-lilypond-ts--note-p (node)
  "Return non-nil if NODE looks like a LilyPond note symbol."
  (when-let* ((parent (and node (treesit-node-parent node))))
    (and (string= (treesit-node-type node) "symbol")
         ;; Exclude variable names on the left-hand side of assignments.
         (not (string= (treesit-node-type parent) "assignment_lhs"))
         (string-match-p lv-lilypond-ts--note-regexp
                         (treesit-node-text node t)))))

(defun lv-lilypond-ts--fontify-note (node override start end &rest _)
  "Fontify NODE as a note when appropriate.
OVERRIDE, START, and END are supplied by Tree-sitter."
  (when (and (lv-lilypond-ts--note-p node)
             (< (treesit-node-start node) end)
             (> (treesit-node-end node) start))
    (treesit-fontify-with-override
     (treesit-node-start node)
     (treesit-node-end node)
     'font-lock-builtin-face
     override)))

(defvar lv-lilypond-ts-font-lock-settings
  (treesit-font-lock-rules
   :language 'lilypond
   :feature 'comment
   '((comment) @font-lock-comment-face)

   :language 'lilypond
   :feature 'command
   '((escaped_word) @font-lock-keyword-face)

   :language 'lilypond
   :feature 'string
   '((string) @font-lock-string-face)

   :language 'lilypond
   :feature 'number
   '((unsigned_integer) @font-lock-constant-face)

   :language 'lilypond
   :feature 'variable
   '((assignment_lhs
      (symbol) @font-lock-variable-name-face))

   :language 'lilypond
   :feature 'note
   '((symbol) @lv-lilypond-ts--fontify-note))
  "Tree-sitter font-lock rules for LilyPond.")

;;; Indentation

(defvar lv-lilypond-ts--indent-rules
  `((lilypond
     ((node-is "}") parent-bol 0)
     ((parent-is "expression_block")
      parent-bol lv-lilypond-ts-indent-offset)
     ((parent-is "lilypond_program")
      column-0 0)
     (no-node parent-bol 0)))
  "Tree-sitter indentation rules for LilyPond.")

;;; Commands and major mode

;;;###autoload
(defun lv-lilypond-ts-install-grammar ()
  "Install the LilyPond Tree-sitter grammar."
  (interactive)
  (require 'treesit)
  (add-to-list 'treesit-language-source-alist
               lv-lilypond-ts-grammar-source)
  (treesit-install-language-grammar 'lilypond))

;;;###autoload
(define-derived-mode lv-lilypond-ts-mode prog-mode "LilyPond[TS]"
  "Major mode for editing LilyPond files using Tree-sitter."
  :syntax-table lv-lilypond-ts-mode-syntax-table

  (unless (treesit-ready-p 'lilypond)
    (error "LilyPond Tree-sitter grammar is not available"))

  ;; Create the LilyPond Tree-sitter parser.
  (treesit-parser-create 'lilypond)

  ;; Configure comment handling.
  (setq-local comment-start "% ")
  (setq-local comment-start-skip "%+\\s-*")
  (setq-local comment-end "")

  ;; Configure Tree-sitter font-lock.
  (setq-local treesit-font-lock-settings
              lv-lilypond-ts-font-lock-settings)
  (setq-local treesit-font-lock-feature-list
              '((comment command string number variable note)))

  ;; Configure Tree-sitter indentation.
  (setq-local treesit-simple-indent-rules
              lv-lilypond-ts--indent-rules)

  ;; Finalize Tree-sitter major mode setup.
  (treesit-major-mode-setup))

(provide 'lv-lilypond-ts)

;;; lv-lilypond-ts.el ends here

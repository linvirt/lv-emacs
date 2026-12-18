;;; lv-lilypond-context.el --- LilyPond completion context -*- lexical-binding: t; -*-

;;; Commentary:
;; Detect completion contexts for LilyPond grobs, properties, and subproperties.
;;
;; This module does not provide completion candidates.
;; It only determines what should be completed at point.
;;
;; Supported forms for \override and \revert:
;;
;;   \override Grob
;;   \override Context.Grob
;;   \override Grob.property
;;   \override Grob.property.subproperty
;;   \override Context.Grob.property[.subproperty...]

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'treesit)
(require 'lv-lilypond-internals)

(defgroup lv-lilypond-context nil
  "Context detection for LilyPond completion."
  :group 'languages
  :prefix "lv-lilypond-context-")

(defconst lv-lilypond-context--command-regexp
  "\\\\\\(override\\|revert\\)\\_>"
  "Regexp matching supported LilyPond property commands.")

(defconst lv-lilypond-context--identifier-regexp
  "\\`[A-Za-z][A-Za-z0-9_-]*\\'"
  "Regexp matching a valid LilyPond identifier component.")

;;; Path parsing and validation

(defun lv-lilypond-context--path-components (path)
  "Split LilyPond PATH into its dot-separated components."
  (split-string path "\\." nil))

(defun lv-lilypond-context--valid-identifier-p (str)
  "Return non-nil if STR is a valid LilyPond identifier component."
  (and (stringp str)
       (string-match-p lv-lilypond-context--identifier-regexp str)))

(defun lv-lilypond-context--valid-path-p (path &optional allow-trailing-dot)
  "Return non-nil if PATH is a syntactically valid LilyPond path.
When ALLOW-TRAILING-DOT is non-nil, the final component may be empty
\(for example while typing `Staff.TimeSignature.')."
  (unless (string-empty-p path)
    (let* ((components (lv-lilypond-context--path-components path))
           (head (if allow-trailing-dot (butlast components) components))
           (last-comp (car (last components))))
      (and (cl-every #'lv-lilypond-context--valid-identifier-p head)
           (or (not allow-trailing-dot)
               (string-empty-p last-comp)
               (lv-lilypond-context--valid-identifier-p last-comp))))))

(defun lv-lilypond-context--parse-path (command path start end)
  "Parse LilyPond COMMAND and property PATH.
START and END delimit the completion prefix.

Return a plist describing the completion context, or nil."
  (let* ((components (lv-lilypond-context--path-components path))
         (count (length components))
         (prefix (car (last components)))
         (contexts (lv-lilypond-internals-contexts))
         (first (car components)))
    ;; Distinguish contexts from grobs by checking known LilyPond context names.
    (pcase count
      ;; \override Tim
      (1
       (list :kind 'grob
             :command command
             :context nil
             :grob nil
             :prefix prefix
             :start start
             :end end))

      ;; \override Staff.Tim or \override TimeSignature.den
      (2
       (if (member first contexts)
           (list :kind 'grob
                 :command command
                 :context first
                 :grob nil
                 :prefix prefix
                 :start start
                 :end end)
         (list :kind 'grob-property
               :command command
               :context nil
               :grob first
               :prefix prefix
               :start start
               :end end)))

      ;; \override Staff.TimeSignature.den or \override NoteHead.details.sub
      ((pred (<= 3))
       (if (member first contexts)
           (list :kind 'grob-property
                 :command command
                 :context first
                 :grob (cadr components)
                 :prefix prefix
                 :start start
                 :end end)
         (list :kind 'grob-property
               :command command
               :context nil
               :grob first
               :prefix prefix
               :start start
               :end end)))

      (_ nil))))

;;; Completion prefix context

(defun lv-lilypond-context-at-point ()
  "Return LilyPond grob or property completion context at point.

The result is a plist containing:

  :kind     Completion kind (`grob' or `grob-property').
  :command  LilyPond command string (\"override\" or \"revert\").
  :context  Optional LilyPond context name.
  :grob     Optional grob name.
  :prefix   Text being completed.
  :start    Beginning of completion prefix.
  :end      End of completion prefix.

Return nil outside supported expressions."
  (save-excursion
    (let ((end (point))
          (case-fold-search nil))
      ;; Walk back over the full dotted path to inspect its structure.
      (skip-chars-backward "A-Za-z0-9_.-")

      (let* ((path-start (point))
             (path (buffer-substring-no-properties path-start end))
             (prefix-start
              (save-excursion
                (goto-char end)
                (skip-chars-backward "A-Za-z0-9_-")
                (point))))
        ;; Allow horizontal whitespace between the command and the path.
        (skip-chars-backward " \t")

        (when (looking-back
               lv-lilypond-context--command-regexp
               (line-beginning-position))
          (let ((command (match-string-no-properties 1)))
            (when (lv-lilypond-context--valid-path-p path t)
              (lv-lilypond-context--parse-path
               command
               path
               prefix-start
               end))))))))

;;; Property expression context

(defun lv-lilypond-context--property-end (path-start path-end)
  "Return the end position of the property expression starting at PATH-START.

Include the assigned Scheme value when a `lilypond' tree-sitter parser is
available and an `embedded_scheme' sibling follows `assignment_lhs'.
Otherwise return PATH-END."
  (let ((end path-end))
    (when (treesit-parser-list nil 'lilypond)
      (let ((node (treesit-node-at path-start 'lilypond t)))
        ;; Ascend from the identifier node to the enclosing assignment_lhs.
        (while (and node
                    (not (string= (treesit-node-type node)
                                  "assignment_lhs")))
          (setq node (treesit-node-parent node)))

        (when-let* ((parent (and node (treesit-node-parent node)))
                    (node-end (treesit-node-end node)))
          ;; Stop at the first embedded_scheme sibling after assignment_lhs.
          (cl-dotimes (i (treesit-node-child-count parent))
            (when-let* ((child (treesit-node-child parent i)))
              (when (and (string= (treesit-node-type child)
                                  "embedded_scheme")
                         (>= (treesit-node-start child) node-end))
                (setq end (treesit-node-end child))
                (cl-return)))))))
    end))

(defun lv-lilypond-context-property-at-point ()
  "Return the complete LilyPond grob property context at point.

Recognize property expressions following `\\override' and
`\\revert', including positions inside the property name or
within an assigned value.

Return a plist containing:

  :command   The LilyPond command string (\"override\" or \"revert\").
  :context   Optional LilyPond context.
  :grob      The grob name.
  :property  The complete property name.

Return nil when no supported property expression is found."
  (save-excursion
    (let ((original-point (point))
          (case-fold-search nil)
          (result nil))
      ;; Search backward a few lines to handle multi-line property assignments.
      (when (re-search-backward
             lv-lilypond-context--command-regexp
             (line-beginning-position -4)
             t)
        (let ((command (match-string-no-properties 1))
              (command-end (match-end 0)))
          (goto-char command-end)
          (skip-chars-forward " \t")

          (let ((path-start (point)))
            (skip-chars-forward "A-Za-z0-9_.-")

            (let* ((path-end (point))
                   (path (buffer-substring-no-properties path-start path-end)))
              (when (and (lv-lilypond-context--valid-path-p path nil)
                         (<= path-start original-point)
                         (<= original-point
                             (lv-lilypond-context--property-end
                              path-start path-end)))
                (let* ((components (lv-lilypond-context--path-components path))
                       (count (length components))
                       (contexts (lv-lilypond-internals-contexts))
                       (context nil)
                       (grob nil)
                       (property nil))
                  (when (>= count 2)
                    (if (member (car components) contexts)
                        ;; Context.Grob.property[.subproperty...]
                        (when (>= count 3)
                          (setq context (car components)
                                grob (cadr components)
                                property (mapconcat #'identity
                                                    (cddr components)
                                                    ".")))
                      ;; Grob.property[.subproperty...]
                      (setq grob (car components)
                            property (mapconcat #'identity
                                                (cdr components)
                                                "."))))

                  (when (and grob property)
                    (setq result
                          (list :command command
                                :context context
                                :grob grob
                                :property property)))))))))
      result)))

(provide 'lv-lilypond-context)

;;; lv-lilypond-context.el ends here

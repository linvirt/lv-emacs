;;; lv-lilypond-completion.el --- LilyPond completion at point -*- lexical-binding: t; -*-

;;; Commentary:
;; Complete LilyPond commands, grobs, grob properties, and subproperties
;; using the locally installed GNU Info manual and LilyPond internals.
;; Works alongside Tempel; no static list of commands is maintained.

;;; Code:

(require 'treesit)
(require 'lv-lilypond-doc)
(require 'lv-lilypond-context)
(require 'lv-lilypond-internals)

(defgroup lv-lilypond-completion nil
  "LilyPond completion from local documentation and internals."
  :group 'lv-lilypond
  :prefix "lv-lilypond-completion-")

;;; Helpers and predicates

(defun lv-lilypond-completion--inside-comment-or-string-p (pos)
  "Return non-nil if POS is inside a LilyPond comment or string."
  (let ((ppss (syntax-ppss pos)))
    (or (nth 3 ppss)
        (nth 4 ppss)
        (when (and (treesit-parser-list nil 'lilypond)
                   (< pos (point-max)))
          (let ((node (treesit-node-at pos 'lilypond)))
            (while (and node
                        (not (member (treesit-node-type node)
                                     '("comment" "string"))))
              (setq node (treesit-node-parent node)))
            node)))))

(defun lv-lilypond-completion--parent-property (start)
  "Return the property component immediately preceding START, or nil."
  (save-excursion
    (goto-char start)
    (let ((limit (line-beginning-position))
          (target (point)))
      (when (and (re-search-backward
                  "\\.\\([A-Za-z][A-Za-z0-9_-]*\\)\\."
                  limit t)
                 (= (match-end 0) target))
        (match-string-no-properties 1)))))

(defun lv-lilypond-completion--make-annotator (label)
  "Return an annotation function that appends LABEL to candidates."
  (lambda (_candidate)
    (concat " [" label "]")))

;;; Completion tables

(defun lv-lilypond-completion--command-table (string predicate action)
  "Complete STRING against LilyPond commands using PREDICATE and ACTION."
  (if (eq action 'metadata)
      '(metadata (category . lilypond-command))
    (complete-with-action action (lv-lilypond-doc-commands)
                          string predicate)))

(defun lv-lilypond-completion--grob-table (string predicate action)
  "Complete STRING against LilyPond grob names using PREDICATE and ACTION."
  (if (eq action 'metadata)
      '(metadata (category . lilypond-grob))
    (complete-with-action action (lv-lilypond-internals-grobs)
                          string predicate)))

(defun lv-lilypond-completion--property-table (grob)
  "Return a completion table for properties of GROB."
  (let ((properties (mapcar (lambda (entry) (plist-get entry :name))
                            (lv-lilypond-internals-grob-properties grob))))
    (lambda (string predicate action)
      (if (eq action 'metadata)
          '(metadata (category . lilypond-property))
        (complete-with-action action properties string predicate)))))

(defun lv-lilypond-completion--subproperty-table (entries)
  "Return a completion table for subproperty ENTRIES."
  (let ((subproperties (mapcar (lambda (entry) (plist-get entry :name))
                               entries)))
    (lambda (string predicate action)
      (if (eq action 'metadata)
          '(metadata (category . lilypond-subproperty))
        (complete-with-action action subproperties string predicate)))))

;;; Completion-at-point functions
(defun lv-lilypond-completion--context-capf ()
  "Return completion-at-point data for grobs and grob properties.
Return nil if point is not in a supported grob or property context."
  (when-let* ((context (lv-lilypond-context-at-point))
              (start (plist-get context :start))
              (end (plist-get context :end))
              (kind (plist-get context :kind)))
    (pcase kind
      ('grob
       (list start end
             #'lv-lilypond-completion--grob-table
             :annotation-function
             (lv-lilypond-completion--make-annotator "Grob")
             :exclusive 'no))

      ('grob-property
       (when-let* ((grob (plist-get context :grob)))
         (or
          ;; Try subproperty completion first.
          (when-let* ((parent
                       (lv-lilypond-completion--parent-property start))
                      (subentries
                       (when (equal parent "details")
                         (lv-lilypond-internals-grob-subproperties
                          grob parent))))
            (list start end
                  (lv-lilypond-completion--subproperty-table subentries)
                  :annotation-function
                  (lv-lilypond-completion--make-annotator "Subproperty")
                  :exclusive 'no))

          ;; Fall back to ordinary property completion.
          (list start end
                (lv-lilypond-completion--property-table grob)
                :annotation-function
                (lv-lilypond-completion--make-annotator "Property")
                :exclusive 'no)))))))


(defun lv-lilypond-completion--command-capf (end)
  "Return completion-at-point data for LilyPond commands ending at END.
Return nil if point is not immediately after a backslash command prefix."
  (save-excursion
    (goto-char end)
    (skip-chars-backward "A-Za-z0-9_-")
    (when (and (> (point) (point-min))
               (eq (char-before) ?\\))
      (list (1- (point)) end
            #'lv-lilypond-completion--command-table
            :annotation-function (lv-lilypond-completion--make-annotator "LilyPond")
            :exclusive 'no))))

;;;###autoload
(defun lv-lilypond-completion-at-point ()
  "Complete LilyPond commands, grobs, grob properties, and subproperties at point."
  (let ((end (point)))
    (save-excursion
      (when (and (derived-mode-p 'lv-lilypond-ts-mode)
                 (not (lv-lilypond-completion--inside-comment-or-string-p
                       (max (point-min) (1- end)))))
        (goto-char end)
        ;; Try grob/property context completion first, then fall back to commands.
        (or (lv-lilypond-completion--context-capf)
            (lv-lilypond-completion--command-capf end))))))

;;;###autoload
(defun lv-lilypond-completion-setup ()
  "Enable LilyPond completion in the current buffer.
Add it after early CAPFs such as Tempel, preserving their priority."
  (add-hook 'completion-at-point-functions
            #'lv-lilypond-completion-at-point 10 t))

(provide 'lv-lilypond-completion)

;;; lv-lilypond-completion.el ends here

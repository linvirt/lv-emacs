;;; lv-lilypond-completion.el --- LilyPond command completion -*- lexical-binding: t; -*-

;;; Commentary:
;; Complete LilyPond commands from the locally installed GNU Info manual.
;; Works alongside Tempel; no static list of commands is maintained.

;;; Code:

(require 'completion)
(require 'treesit)
(require 'lv-lilypond-doc)
(require 'lv-lilypond-context)
(require 'lv-lilypond-internals)

(defgroup lv-lilypond-completion nil
  "LilyPond completion from local documentation."
  :group 'lv-lilypond)

(defun lv-lilypond-completion--inside-comment-or-string-p (pos)
  "Return non-nil if POS is inside a LilyPond comment or string."
  (or (nth 3 (syntax-ppss pos))
      (nth 4 (syntax-ppss pos))
      (when (and (treesit-parser-list nil 'lilypond)
                 (< pos (point-max)))
        (let ((node (treesit-node-at pos 'lilypond)))
          (while (and node
                      (not (member (treesit-node-type node)
                                   '("comment" "string"))))
            (setq node (treesit-node-parent node)))
          node))))

(defun lv-lilypond-completion--annotation (_candidate)
  "Return a short annotation for a LilyPond command candidate."
  " [LilyPond]")

(defun lv-lilypond-completion--table (string predicate action)
  "Complete STRING using the Info index with PREDICATE and ACTION."
  (if (eq action 'metadata)
      '(metadata (category . lilypond-command))
    (complete-with-action action (lv-lilypond-doc-commands)
                          string predicate)))

(defun lv-lilypond-completion--grob-table
    (string predicate action)
  "Complete STRING with grob names using PREDICATE and ACTION."
  (if (eq action 'metadata)
      '(metadata (category . lilypond-grob))
    (complete-with-action
     action
     (lv-lilypond-internals-grobs)
     string predicate)))


(defun lv-lilypond-completion--property-table (grob)
  "Return a completion table for properties of GROB."
  (let ((properties
         (mapcar
          (lambda (entry)
            (plist-get entry :name))
          (lv-lilypond-internals-grob-properties grob))))

    (lambda (string predicate action)
      (if (eq action 'metadata)
          '(metadata (category . lilypond-property))
        (complete-with-action
         action properties string predicate)))))

(defun lv-lilypond-completion--subproperty-table (grob property)
  "Return a completion table for subproperties of PROPERTY in GROB."
  (let ((subproperties
         (mapcar
          (lambda (entry)
            (plist-get entry :name))
          (lv-lilypond-internals-grob-subproperties
           grob property))))

    (lambda (string predicate action)
      (if (eq action 'metadata)
          '(metadata (category . lilypond-subproperty))
        (complete-with-action
         action subproperties string predicate)))))

(defun lv-lilypond-completion--parent-property (start)
  "Return the property component immediately preceding START."
  (save-excursion
    (goto-char start)
    (when (looking-back
           "\\.\\([A-Za-z][A-Za-z0-9_-]*\\)\\."
           (line-beginning-position))
      (match-string-no-properties 1))))

(defun lv-lilypond-completion--context-capf ()
  "Return completion data for grobs and grob properties."
  (let ((context (lv-lilypond-context-at-point)))
    (when context
      (let ((start (plist-get context :start))
            (end (plist-get context :end))
            (kind (plist-get context :kind))
            (grob (plist-get context :grob)))

        (pcase kind
          ('grob
           (list
            start end
            #'lv-lilypond-completion--grob-table
            :annotation-function
            #'lv-lilypond-completion--annotation
            :exclusive 'no))

          ('grob-property
           (when grob
             (let* ((parent
                     (lv-lilypond-completion--parent-property start))
                    (subproperties
                     (when (and parent
                                (equal parent "details"))
                       (lv-lilypond-internals-grob-subproperties
                        grob parent)))
                    (table
                     (if subproperties
                         (lv-lilypond-completion--subproperty-table
                          grob parent)
                       (lv-lilypond-completion--property-table
                        grob))))

               (list
                start end table
                :annotation-function
                #'lv-lilypond-completion--annotation
                :exclusive 'no)))))))))

;;;###autoload
(defun lv-lilypond-completion-at-point ()
  "Complete LilyPond commands, grobs and grob properties at point."
  (let ((end (point)))
    (save-excursion
      (when (and
             (derived-mode-p 'lv-lilypond-ts-mode)
             (not
              (lv-lilypond-completion--inside-comment-or-string-p
               (max (point-min) (1- end)))))

        (goto-char end)

        (or
         ;; First try grob/property context completion.
         (lv-lilypond-completion--context-capf)

         ;; Otherwise retain existing command completion.
         (progn
           (goto-char end)
           (skip-chars-backward "A-Za-z0-9_-")

           (when (and (> (point) (point-min))
                      (eq (char-before) ?\\))
             (let ((start (1- (point))))
               (list
                start end
                #'lv-lilypond-completion--table
                :annotation-function
                #'lv-lilypond-completion--annotation
                :exclusive 'no)))))))))

;;;###autoload
(defun lv-lilypond-completion-setup ()
  "Enable LilyPond completion in the current buffer.
Add it after early CAPFs such as Tempel, preserving their priority."
  (add-hook 'completion-at-point-functions
            #'lv-lilypond-completion-at-point 10 t))

(provide 'lv-lilypond-completion)

;;; lv-lilypond-completion.el ends here

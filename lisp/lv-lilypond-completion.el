;;; lv-lilypond-completion.el --- LilyPond command completion -*- lexical-binding: t; -*-

;;; Commentary:
;; Complete LilyPond commands from the locally installed GNU Info manual.
;; Works alongside Tempel; no static list of commands is maintained.

;;; Code:

(require 'completion)
(require 'treesit)
(require 'lv-lilypond-doc)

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

;;;###autoload
(defun lv-lilypond-completion-at-point ()
  "Complete a backslash-prefixed LilyPond command at point."
  (let ((end (point)))
    (save-excursion
      (when (and
             (derived-mode-p 'lv-lilypond-ts-mode)
             (not
              (lv-lilypond-completion--inside-comment-or-string-p
               (max (point-min) (1- end)))))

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
             :exclusive 'no)))))))

;;;###autoload
(defun lv-lilypond-completion-setup ()
  "Enable LilyPond completion in the current buffer.
Add it after early CAPFs such as Tempel, preserving their priority."
  (add-hook 'completion-at-point-functions
            #'lv-lilypond-completion-at-point 10 t))

(provide 'lv-lilypond-completion)

;;; lv-lilypond-completion.el ends here

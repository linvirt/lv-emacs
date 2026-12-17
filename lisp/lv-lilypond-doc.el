;;; lv-lilypond-doc.el --- Local LilyPond Info documentation -*- lexical-binding: t; -*-

;;; Commentary:
;; Read LilyPond commands, documentation locations, and Eldoc descriptions
;; directly from local GNU Info manuals.
;; No static command list or network connection is required.

;;; Code:

(require 'info)
(require 'cl-lib)
(require 'subr-x)
(require 'eldoc)
(require 'treesit)
(require 'lv-lilypond-context)
(require 'lv-lilypond-internals)

;; Dynamically bound by Info's completion machinery.
(defvar Info-complete-menu-buffer)
(defvar Info-complete-nodes)

;;; Customization

(defgroup lv-lilypond-doc nil
  "Local LilyPond documentation integration."
  :group 'languages
  :prefix "lv-lilypond-doc-")

(defcustom lv-lilypond-doc-info-file "lilypond-notation"
  "GNU Info manual containing the LilyPond command index."
  :type 'string
  :group 'lv-lilypond-doc)

;;; Internal variables

(defvar lv-lilypond-doc--commands-cache nil
  "Cached unique command names from the Info index.")

(defvar lv-lilypond-doc--cache-file nil
  "Resolved Info file corresponding to `lv-lilypond-doc--commands-cache'.")

(defvar lv-lilypond-doc--eldoc-cache (make-hash-table :test #'equal)
  "Hash table caching formatted Eldoc descriptions per command.")

;;; Internal helpers — Info index

(defun lv-lilypond-doc--with-index (function)
  "Call FUNCTION in a temporary Info buffer at the first index node.
FUNCTION is called with no arguments; it may inspect the Info buffer."
  (with-temp-buffer
    (Info-mode)
    (Info-find-node lv-lilypond-doc-info-file "Top")
    (let ((nodes (Info-index-nodes)))
      (unless nodes
        (user-error "No index in LilyPond Info manual %s"
                    lv-lilypond-doc-info-file))
      (Info-goto-node (car nodes))
      (funcall function))))

(defun lv-lilypond-doc--base-command (entry)
  "Return canonical LilyPond command from Info index ENTRY, or nil."
  (let ((name (replace-regexp-in-string " <[0-9]+>\\'" "" entry)))
    (when (string-match-p "\\`\\\\[[:alpha:]][[:alnum:]_-]*\\'" name)
      name)))

;;; Internal helpers — Eldoc & Tree-sitter

(defun lv-lilypond-doc--command-at-point ()
  "Return the LilyPond command at point using Tree-sitter, or nil."
  (when (and (derived-mode-p 'lv-lilypond-ts-mode)
             (treesit-parser-list nil 'lilypond))
    (let ((node (treesit-node-at (point) 'lilypond)))
      (when (and node
                 (string= (treesit-node-type node) "escaped_word"))
        (treesit-node-text node t)))))

(defun lv-lilypond-doc--extract-description (command node)
  "Extract raw documentation text for COMMAND from Info NODE."
  (with-temp-buffer
    (Info-mode)
    (Info-find-node lv-lilypond-doc-info-file node)
    (goto-char (point-min))
    (let ((pattern (concat "^‘" (regexp-quote command) "’")))
      (when (re-search-forward pattern nil t)
        (beginning-of-line)
        (let ((start (point)))
          (forward-line 1)
          ;; Stop at the next function definition or end of node.
          (if (re-search-forward "^‘\\\\" nil t)
              (beginning-of-line)
            (goto-char (point-max)))
          (string-trim
           (buffer-substring-no-properties start (point))))))))

(defun lv-lilypond-doc--find-description (command)
  "Find detailed documentation for LilyPond COMMAND."
  (cl-loop
   for location in (lv-lilypond-doc-lookup command)
   for node = (plist-get location :node)
   for description =
   (lv-lilypond-doc--format-description
    (lv-lilypond-doc--extract-description command node))
   when (and description
             (not (string-empty-p description)))
   return description))

(defun lv-lilypond-doc--format-description (description)
  "Format DESCRIPTION for display in Eldoc.
Removes image placeholders and indented LilyPond example blocks."
  (when description
    (let ((lines (split-string description "\n"))
          (result nil)
          (in-example nil))
      (dolist (line lines)
        (cond
         ;; Skip image placeholders.
         ((string-match-p "^\\[\\[image of music\\]\\]" line))
         ;; Detect start of indented LilyPond examples.
         ((string-match-p "^[ ]\\{8,\\}\\\\markup" line)
          (setq in-example t))
         ;; Skip lines belonging to an example block until closing brace.
         (in-example
          (when (string-match-p "^[ ]*}" line)
            (setq in-example nil)))
         ;; Keep ordinary documentation lines.
         (t
          (push line result))))
      (string-trim
       (mapconcat #'identity (nreverse result) "\n")))))

(defun lv-lilypond-doc--eldoc-description (command)
  "Return cached or freshly extracted documentation for COMMAND."
  (let ((cached
         (gethash command
                  lv-lilypond-doc--eldoc-cache
                  'not-found)))
    (if (not (eq cached 'not-found))
        cached
      (let ((description
             (or
              (lv-lilypond-doc--find-description command)
              (when-let* ((location
                           (car (lv-lilypond-doc-lookup command))))
                (format "%s: %s"
                        command
                        (plist-get location :node))))))

        (puthash command description
                 lv-lilypond-doc--eldoc-cache)
        description))))

;;; Public API & Commands

(defun lv-lilypond-doc-clear-cache ()
  "Clear cached LilyPond command lists and Eldoc descriptions."
  (interactive)
  (setq lv-lilypond-doc--commands-cache nil
        lv-lilypond-doc--cache-file nil)
  (clrhash lv-lilypond-doc--eldoc-cache))

(defun lv-lilypond-doc-commands (&optional refresh)
  "Return unique LilyPond commands found in the local Info index.
With REFRESH non-nil, rebuild the cache."
  (when refresh
    (lv-lilypond-doc-clear-cache))
  (or lv-lilypond-doc--commands-cache
      (lv-lilypond-doc--with-index
       (lambda ()
         (let* ((file Info-current-file)
                (Info-complete-menu-buffer (current-buffer))
                (Info-complete-nodes (Info-index-nodes))
                (entries (all-completions "\\" #'Info-complete-menu-item))
                (names (delq nil (mapcar #'lv-lilypond-doc--base-command
                                         entries))))
           (setq lv-lilypond-doc--cache-file file
                 lv-lilypond-doc--commands-cache
                 (sort (delete-dups names) #'string-lessp)))))))

(defun lv-lilypond-doc-lookup (command)
  "Return documentation locations for LilyPond COMMAND.
Each location is a plist containing :file, :node, :line and :entry."
  (unless (stringp command)
    (signal 'wrong-type-argument (list 'stringp command)))
  (lv-lilypond-doc--with-index
   (lambda ()
     (let ((nodes (Info-index-nodes))
           (file Info-current-file)
           (pattern
            (concat
             "^\\* +\\("
             (regexp-quote command)
             "\\(?: <[0-9]+>\\)?\\):[ \t]+"
             "\\([^\n]+\\)\\."
             "\\(?:[ \t\n]+(line +\\([0-9]+\\))\\)?"))
           found)
       (dolist (index-node nodes)
         (Info-goto-node index-node)
         (save-excursion
           (goto-char (point-min))
           (while (re-search-forward pattern nil t)
             (push
              (list
               :file file
               :node (match-string-no-properties 2)
               :line (when (match-beginning 3)
                       (string-to-number (match-string 3)))
               :entry (match-string-no-properties 1))
              found))))
       (nreverse found)))))

;;;###autoload
(defun lv-lilypond-doc-open (command)
  "Open the Info documentation for LilyPond COMMAND.
Interactively, offer commands from the local Info index."
  (interactive
   (list (completing-read "LilyPond command: "
                          (lv-lilypond-doc-commands) nil t)))
  (let ((location (car (lv-lilypond-doc-lookup command))))
    (unless location
      (user-error "No LilyPond Info entry for %s" command))
    (info (format "(%s)%s"
                  lv-lilypond-doc-info-file
                  (plist-get location :node)))
    (let ((line (plist-get location :line)))
      (when (and (integerp line) (> line 0))
        (goto-char (point-min))
        (forward-line (1- line))))))

(defun lv-lilypond-doc--grob-property-description (context)
  "Return Eldoc documentation for grob property CONTEXT.

Support both ordinary grob properties and nested subproperties.
Property metadata is obtained from the local LilyPond Internals
Reference."

  (when (or (eq (plist-get context :kind) 'grob-property)
            (plist-get context :property))

    (let* ((grob (plist-get context :grob))
           (property (or (plist-get context :property)
                         (plist-get context :prefix)))
           (components (split-string property "\\." t)))

      (if (= (length components) 1)

          ;; Ordinary grob property.
          (when-let* ((metadata
                       (lv-lilypond-internals-grob-property
                        grob property)))
            (format
             "%s.%s\nType: %s\nDefault: %s\n\n%s"
             grob
             property
             (or (plist-get metadata :type) "unknown")
             (or (plist-get metadata :default) "unknown")
             (or (plist-get metadata :description) "")))

        ;; Nested grob subproperty.
        (let* ((parent (car components))
               (subproperty (cadr components))
               (entries
                (lv-lilypond-internals-grob-subproperties
                 grob parent))
               (metadata
                (cl-find-if
                 (lambda (entry)
                   (equal (plist-get entry :name)
                          subproperty))
                 entries)))

          (when metadata
            (format
             "%s.%s.%s\n\n%s"
             grob
             parent
             subproperty
             (or (plist-get metadata :description) ""))))))))

(defun lv-lilypond-doc-eldoc (callback &rest _ignored)
  "Provide LilyPond documentation at point through CALLBACK."
  (let ((description
         (or
          ;; First try grob-property documentation.
	  (when-let* ((context (lv-lilypond-context-property-at-point)))
            (lv-lilypond-doc--grob-property-description context))

          ;; Fall back to existing command documentation.
          (when-let* ((command (lv-lilypond-doc--command-at-point)))
            (lv-lilypond-doc--eldoc-description command)))))

    (when description
      (funcall callback description)
      t)))

;;;###autoload
(defun lv-lilypond-doc-eldoc-setup ()
  "Enable LilyPond Eldoc in the current buffer."
  (add-hook 'eldoc-documentation-functions
            #'lv-lilypond-doc-eldoc 0 t)
  (eldoc-mode 1))

(provide 'lv-lilypond-doc)

;;; lv-lilypond-doc.el ends here

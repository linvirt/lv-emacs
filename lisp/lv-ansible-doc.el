;;; lv-ansible-doc.el --- Modern viewer for Ansible documentation -*- lexical-binding: t; -*-

;;; Commentary:
;; Interactive viewer for `ansible-doc' output in Emacs with completion,
;; clickable module links (FQCN and short names), keyboard navigation between
;; links, back-navigation history, cache refreshing, and Eldoc integration.

;;; Code:

(require 'cl-lib)
(require 'json)
(require 'ansi-color)
(require 'button)
(require 'subr-x)
(require 'treesit)

;;; Customization & Faces

(defgroup lv-ansible-doc nil
  "Modern viewer for Ansible documentation."
  :group 'tools
  :prefix "lv-ansible-doc-")

(defcustom lv-ansible-doc-command "ansible-doc"
  "Path or command name for the `ansible-doc' executable."
  :type 'string
  :group 'lv-ansible-doc)

(defface lv-ansible-doc-link
  '((t :inherit link :underline t))
  "Face used for clickable Ansible module references."
  :group 'lv-ansible-doc)

;;; Internal State & Caches

(defvar lv-ansible-doc--module-cache nil
  "Cached alist of (FQCN . DESCRIPTION) pairs for Ansible modules.")

(defvar lv-ansible-doc--short-name-index nil
  "Cached hash table mapping short module names to lists of matching FQCNs.")

(defvar lv-ansible-doc--description-cache
  (make-hash-table :test #'equal)
  "Hash table caching short descriptions per module FQCN.")

(defvar lv-ansible-doc--pending
  (make-hash-table :test #'equal)
  "Hash table tracking modules currently being fetched asynchronously.")

(defvar-local lv-ansible-doc--current-module nil
  "Currently displayed Ansible module in this buffer.")

(defvar-local lv-ansible-doc--history nil
  "Stack of previously viewed modules in this buffer.")

(defconst lv-ansible-doc--fqcn-regexp
  "\\<\\([a-z0-9_]+\\.[a-z0-9_]+\\.[a-z0-9_]+\\)\\>"
  "Regular expression matching an Ansible Fully Qualified Collection Name (FQCN).")

(defconst lv-ansible-doc--short-name-regexp
  "\\<\\([a-z][a-z0-9_]*\\)\\>"
  "Regular expression matching a candidate short Ansible module name.")

;;; Module Discovery & Resolution

(defun lv-ansible-doc--rebuild-short-name-index (modules)
  "Build and cache a short-name lookup table from MODULES."
  (let ((index (make-hash-table :test #'equal)))
    (dolist (entry modules)
      (let* ((fqcn (car entry))
             (parts (split-string fqcn "\\."))
             (short-name (car (last parts))))
        (when (and short-name (not (string-empty-p short-name)))
          (puthash short-name
                   (cons fqcn (gethash short-name index))
                   index))))
    (maphash (lambda (k v)
               (puthash k (nreverse v) index))
             index)
    (setq lv-ansible-doc--short-name-index index)))

(defun lv-ansible-doc--list-modules (&optional force-refresh)
  "Return an alist of (FQCN . DESCRIPTION), caching the result.
When FORCE-REFRESH is non-nil, rebuild the cache from `ansible-doc'."
  (when force-refresh
    (setq lv-ansible-doc--module-cache nil
          lv-ansible-doc--short-name-index nil))
  (or lv-ansible-doc--module-cache
      (let ((parsed
             (setq lv-ansible-doc--module-cache
                   (delq nil
                         (mapcar
                          (lambda (line)
                            (when (string-match
                                   "\\`\\([^[:space:]]+\\)[[:space:]]+\\(.+\\)\\'"
                                   line)
                              (cons (match-string 1 line)
                                    (match-string 2 line))))
                          (process-lines
                           lv-ansible-doc-command
                           "-t" "module" "-l"))))))
        (lv-ansible-doc--rebuild-short-name-index parsed)
        parsed)))

(defun lv-ansible-doc--short-name-matches (short-name)
  "Return all cached FQCNs whose module leaf name equals SHORT-NAME."
  (lv-ansible-doc--list-modules)
  (gethash short-name lv-ansible-doc--short-name-index))

(defun lv-ansible-doc--resolve-target (name)
  "Resolve NAME (an FQCN or short module name) to a target FQCN or nil."
  (cond
   ((string-match-p "\\." name)
    name)
   (t
    (let ((matches (lv-ansible-doc--short-name-matches name)))
      (pcase (length matches)
        (0 nil)
        (1 (car matches))
        (_ (completing-read
            (format "Multiple modules match '%s': " name)
            matches nil t)))))))

(defun lv-ansible-doc--module-annotation (module)
  "Return completion annotation for MODULE."
  (let ((description
         (or (gethash module lv-ansible-doc--description-cache)
             (cdr (assoc module lv-ansible-doc--module-cache)))))
    (when description
      (concat "  " description))))

(defun lv-ansible-doc--read-module ()
  "Prompt interactively for an Ansible module name with annotations."
  (let* ((alist (lv-ansible-doc--list-modules))
         (modules (mapcar #'car alist)))
    (completing-read
     "Ansible module: "
     (lambda (string pred action)
       (if (eq action 'metadata)
           `(metadata
             (annotation-function . lv-ansible-doc--module-annotation))
         (complete-with-action action modules string pred))))))

;;; Tree-sitter Module Detection

(defun lv-ansible-doc--yaml-pair-at-point ()
  "Return the YAML mapping pair whose key contains point."
  (when (and (derived-mode-p 'yaml-ts-mode)
             (treesit-ready-p 'yaml))
    (let ((node (treesit-node-at (point) 'yaml))
          (pos (point))
          result)
      (while (and node (not result))
        (when (member (treesit-node-type node)
                      '("block_mapping_pair" "flow_pair"))
          (let ((key (treesit-node-child-by-field-name
                      node "key")))
            (when (and key
                       (<= (treesit-node-start key) pos)
                       (<= pos (treesit-node-end key)))
              (setq result node))))
        (setq node (treesit-node-parent node)))
      result)))

(defun lv-ansible-doc--module-at-point ()
  "Return an Ansible module name at point, or nil.

Only recognise module names appearing as YAML mapping keys.
The current buffer must use `yaml-ts-mode'."
  (when-let*
      ((pair (lv-ansible-doc--yaml-pair-at-point))
       (key (treesit-node-child-by-field-name pair "key"))
       (name (string-trim (treesit-node-text key t))))
    (when (string-match-p
           "\\`[[:alpha:]_][[:alnum:]_.]*\\'"
           name)
      name)))

;;; JSON Parsing & Asynchronous Description Fetch

(defun lv-ansible-doc--parse-json-description (module)
  "Extract MODULE's short description from JSON in the current buffer."
  (save-excursion
    (goto-char (point-min))
    (skip-chars-forward " \t\n\r")
    (unless (eq (char-after) ?{)
      (error "Ansible output does not begin with a JSON object"))
    (let* ((data (json-parse-buffer
                  :object-type 'hash-table
                  :array-type 'list))
           (entry (gethash module data))
           (doc (and (hash-table-p entry)
                     (gethash "doc" entry)))
           (description (and (hash-table-p doc)
                             (gethash "short_description" doc))))
      (unless (and (stringp description)
                   (not (string-empty-p description)))
        (error "No short description found for %s" module))
      description)))

(defun lv-ansible-doc--fetch-description (module)
  "Asynchronously retrieve MODULE's short description via `ansible-doc --json'."
  (unless (or (gethash module lv-ansible-doc--description-cache)
              (gethash module lv-ansible-doc--pending))
    (puthash module t lv-ansible-doc--pending)
    (let ((out-buffer (generate-new-buffer " *ansible-doc-json*"))
          (err-buffer (generate-new-buffer " *ansible-doc-errors*"))
          (source-buffer (current-buffer)))
      (condition-case err
          (make-process
           :name "lv-ansible-doc-json"
           :buffer out-buffer
           :stderr err-buffer
           :command (list lv-ansible-doc-command "-t" "module" "--json" module)
           :noquery t
           :sentinel
           (lambda (process _event)
             (when (memq (process-status process) '(exit signal))
               (remhash module lv-ansible-doc--pending)
               (unwind-protect
                   (when (and (eq (process-status process) 'exit)
                              (zerop (process-exit-status process))
                              (buffer-live-p out-buffer))
                     (with-current-buffer out-buffer
                       (condition-case parse-err
                           (when-let* ((description
                                        (lv-ansible-doc--parse-json-description module)))
                             (puthash module description
                                      lv-ansible-doc--description-cache)
                             ;; Refresh Eldoc only if the originating buffer still
                             ;; points to the same module.
                             (when (buffer-live-p source-buffer)
                               (with-current-buffer source-buffer
                                 (when (and (bound-and-true-p eldoc-mode)
                                            (equal (lv-ansible-doc--module-at-point)
                                                   module))
                                   (eldoc-print-current-symbol-info)))))
                         (error
                          (display-warning
                           'lv-ansible-doc
                           (format "Failed to parse documentation for %s: %s"
                                   module
                                   (error-message-string parse-err))
                           :warning)))))
                 (dolist (buf (list out-buffer err-buffer))
                   (when (buffer-live-p buf)
                     (kill-buffer buf)))))))
        (error
         (remhash module lv-ansible-doc--pending)
         (dolist (buf (list out-buffer err-buffer))
           (when (buffer-live-p buf)
             (kill-buffer buf)))
         (message "Ansible documentation request failed: %s"
                  (error-message-string err)))))))

;;; Buffer Formatting & Linkification

(defun lv-ansible-doc--colorize ()
  "Apply ANSI color sequences in the current buffer."
  (let ((inhibit-read-only t))
    (ansi-color-apply-on-region (point-min) (point-max))))

(defun lv-ansible-doc--in-header-line-p (pos)
  "Return non-nil if POS lies on the initial `Running:' line."
  (save-excursion
    (goto-char pos)
    (and (= (line-number-at-pos) 1)
         (progn
           (beginning-of-line)
           (looking-at-p "Running:")))))

(defun lv-ansible-doc--make-module-button (start end module-ref)
  "Turn region from START to END into a clickable button for MODULE-REF."
  (make-text-button
   start end
   'ansible-module-ref module-ref
   'action #'lv-ansible-doc--open-link
   'follow-link t
   'face 'lv-ansible-doc-link
   'help-echo (format "Open docs for %s (RET or click)" module-ref)))

(defun lv-ansible-doc--linkify ()
  "Turn FQCNs and known short module names into interactive buttons."
  (let ((inhibit-read-only t))
    ;; Ensure the short-name index is populated once before scanning the buffer.
    (lv-ansible-doc--list-modules)
    ;; First linkify full FQCNs (namespace.collection.module).
    (save-excursion
      (goto-char (point-min))
      (while (re-search-forward lv-ansible-doc--fqcn-regexp nil t)
        (let ((start (match-beginning 1))
              (end (match-end 1))
              (fqcn (match-string-no-properties 1)))
          (unless (lv-ansible-doc--in-header-line-p start)
            (lv-ansible-doc--make-module-button start end fqcn)))))
    ;; Next linkify known short module names not already inside a button.
    (save-excursion
      (goto-char (point-min))
      (while (re-search-forward lv-ansible-doc--short-name-regexp nil t)
        (let ((start (match-beginning 1))
              (end (match-end 1))
              (short-name (match-string-no-properties 1)))
          (when (and (not (lv-ansible-doc--in-header-line-p start))
                     (not (button-at start))
                     (gethash short-name lv-ansible-doc--short-name-index))
            (lv-ansible-doc--make-module-button start end short-name)))))))

(defun lv-ansible-doc--open-link (button)
  "Open documentation for the module reference stored on BUTTON."
  (when-let* ((raw-target (button-get button 'ansible-module-ref))
              (target (lv-ansible-doc--resolve-target raw-target)))
    (lv-ansible-doc target)))

;;; Major Mode & History Navigation

(defvar-keymap lv-ansible-doc-mode-map
  :doc "Keymap for `lv-ansible-doc-mode'."
  :parent special-mode-map
  "n" #'forward-button
  "p" #'backward-button
  "l" #'lv-ansible-doc-back
  "[" #'lv-ansible-doc-back
  "g" #'lv-ansible-doc-refresh)

(define-derived-mode lv-ansible-doc-mode special-mode "Ansible-Doc"
  "Major mode for viewing Ansible documentation."
  :keymap lv-ansible-doc-mode-map
  (setq buffer-read-only t)
  (setq truncate-lines nil))

(defun lv-ansible-doc-back ()
  "Return to the previously viewed Ansible module in history."
  (interactive)
  (if-let* ((prev (pop lv-ansible-doc--history)))
      (lv-ansible-doc prev t)
    (user-error "No previous Ansible module in history")))

(defun lv-ansible-doc-refresh ()
  "Reload documentation for the currently displayed Ansible module."
  (interactive)
  (unless lv-ansible-doc--current-module
    (user-error "No Ansible module displayed in this buffer"))
  (lv-ansible-doc lv-ansible-doc--current-module t))

;;; Eldoc Integration

(defun lv-ansible-doc-eldoc (callback &rest _ignored)
  "Provide Ansible module documentation through Eldoc via CALLBACK."
  (when-let* ((name (lv-ansible-doc--module-at-point))
              (modules (lv-ansible-doc--list-modules))
              (module
               (if (string-match-p "\\." name)
                   (and (assoc name modules) name)
                 (let ((matches (lv-ansible-doc--short-name-matches name)))
                   (when (= (length matches) 1)
                     (car matches))))))
    (if-let* ((description (gethash module lv-ansible-doc--description-cache)))
        (progn
          (funcall callback
                   (format "%s: %s" module description)
                   :thing module
                   :face 'font-lock-doc-face)
          t)
      (lv-ansible-doc--fetch-description module)
      nil)))

;;;###autoload
(defun lv-ansible-doc-eldoc-setup ()
  "Enable Ansible module documentation through Eldoc in the current buffer."
  (when (executable-find lv-ansible-doc-command)
    (add-hook 'eldoc-documentation-functions #'lv-ansible-doc-eldoc nil t)
    (eldoc-mode 1)))

;;; Interactive Commands

;;;###autoload
(defun lv-ansible-doc-refresh-cache ()
  "Clear and rebuild cached Ansible module lists and descriptions."
  (interactive)
  (clrhash lv-ansible-doc--description-cache)
  (clrhash lv-ansible-doc--pending)
  (let ((modules (lv-ansible-doc--list-modules t)))
    (message "Ansible module cache refreshed (%d modules)" (length modules))))

;;;###autoload
(defun lv-ansible-doc (module &optional no-record)
  "Show documentation for MODULE in a dedicated buffer.
When NO-RECORD is non-nil, do not push the previous module onto history."
  (interactive (list (lv-ansible-doc--read-module)))
  (let* ((buf (get-buffer-create "*Ansible Doc*"))
         (cmd (list "env" "PAGER=cat" "ANSIBLE_NOCOLOR=0" "ANSIBLE_FORCE_COLOR=1"
                    lv-ansible-doc-command module)))
    (with-current-buffer buf
      (when-let* ((existing-proc (get-buffer-process buf)))
        (set-process-sentinel existing-proc nil)
        (delete-process existing-proc))
      (let ((prev-module lv-ansible-doc--current-module)
            (prev-history lv-ansible-doc--history)
            (inhibit-read-only t))
        (lv-ansible-doc-mode)
        (setq lv-ansible-doc--history prev-history)
        (when (and (not no-record)
                   prev-module
                   (not (string= prev-module module)))
          (push prev-module lv-ansible-doc--history))
        (setq lv-ansible-doc--current-module module)
        (erase-buffer)
        (insert (format "Running: %s %s\n\n"
                        lv-ansible-doc-command module)))
      (display-buffer buf))
    (make-process
     :name "lv-ansible-doc"
     :buffer buf
     :command cmd
     :sentinel
     (lambda (proc _event)
       (when (memq (process-status proc) '(exit signal))
         (when-let* ((pbuf (process-buffer proc)))
           (when (buffer-live-p pbuf)
             (with-current-buffer pbuf
               (lv-ansible-doc--colorize)
               (lv-ansible-doc--linkify)
               (unless (and (eq (process-status proc) 'exit)
                            (zerop (process-exit-status proc)))
                 (let ((inhibit-read-only t))
                   (goto-char (point-max))
                   (insert (format "\nDocumentation command exited with status %s.\n"
                                   (process-exit-status proc)))))
               (goto-char (point-min))))))))))

;;;###autoload
(defun lv-ansible-doc-at-point ()
  "Display Ansible documentation for the module at point.
If no module is found, prompt for one interactively."
  (interactive)
  (let* ((name (lv-ansible-doc--module-at-point))
         (module (and name
                      (lv-ansible-doc--resolve-target name))))
    (if module
        (lv-ansible-doc module)
      (call-interactively #'lv-ansible-doc))))

(provide 'lv-ansible-doc)
